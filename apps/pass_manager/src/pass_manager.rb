module PassManager
    constant APP_NAME to "pass_manager"
    constant APP_VERSION to "0.2.0"
    constant VAULT_VERSION to 1
    constant DEFAULT_ITERATIONS to 4096
    constant DEFAULT_VAULT_PATH to ".pass_manager.vault.json"
    constant LOCK_SUFFIX to ".lock"
    constant LOCK_STALE_SECONDS to 300
    constant BACKUP_SUFFIX to ".bak"
    constant MAX_ITERATIONS to 4096
    constant MAX_INTEGER to 9007199254740991
    constant MAX_PASSWORD_LENGTH to 4096
    constant MAX_TOKEN_CHARS to 1048576
    constant MIN_TOKEN_BYTES to 48
    constant MAX_ENTRIES to 100000
    to xor_byte(xb_a, xb_b)
        set xb_result to 0
        set xb_bit to 1
        set xb_i to 0
        while xb_i < 8
            set xb_abit to xb_a % 2
            set xb_bbit to xb_b % 2
            if xb_abit is not xb_bbit then
                set xb_result to xb_result + xb_bit
            end
            set xb_a to floor(xb_a / 2)
            set xb_b to floor(xb_b / 2)
            set xb_bit to xb_bit * 2
            set xb_i to xb_i + 1
        end
        give back xb_result
    end
    to xor_bytes(xs_left, xs_right)
        set xs_out to []
        set xs_i to 0
        while xs_i < length(xs_left)
            append("xs_out", xor_byte(xs_left[xs_i], xs_right[xs_i]))
            set xs_i to xs_i + 1
        end
        give back xs_out
    end
    to equal_bytes(eq_left, eq_right)
        if length(eq_left) is not length(eq_right) then
            give back no
        end
        set eq_difference to 0
        set eq_i to 0
        while eq_i < length(eq_left)
            if eq_left[eq_i] is not eq_right[eq_i] then
                set eq_difference to eq_difference + 1
            end
            set eq_i to eq_i + 1
        end
        give back eq_difference is 0
    end
    to is_not_empty(value)
        give back value is not ""
    end
    to is_blank_text(value)
        if not is_text(value) then
            give back yes
        end
        give back trim(value) is ""
    end
    to is_hex_text(value)
        if not is_text(value) then
            give back no
        end
        set iht_index to 0
        while iht_index < length(value)
            set iht_char to text.slice(value, iht_index, 1)
            if contains("0123456789abcdefABCDEF", iht_char) is no then
                give back no
            end
            set iht_index to iht_index + 1
        end
        give back yes
    end
    to char_has_control(ch_value)
        if not is_text(ch_value) then
            give back no
        end
        for each ch_byte in bytes.from_text(ch_value)
            if ch_byte < 32 then
                give back yes
            end
            if ch_byte is 127 then
                give back yes
            end
        end
        if ch_value is bytes.text([226, 128, 168]) then
            give back yes
        end
        if ch_value is bytes.text([226, 128, 169]) then
            give back yes
        end
        give back no
    end
    to has_control_text(value)
        if not is_text(value) then
            give back no
        end
        set hc_index to 0
        while hc_index < length(value)
            if char_has_control(text.slice(value, hc_index, 1)) is yes then
                give back yes
            end
            set hc_index to hc_index + 1
        end
        give back no
    end
    to sanitize_text(value)
        if not is_text(value) then
            give back to_text(value)
        end
        set st_out to ""
        set st_index to 0
        while st_index < length(value)
            set st_char to text.slice(value, st_index, 1)
            if char_has_control(st_char) is yes then
                set st_out to st_out + "?"
            else
                set st_out to st_out + st_char
            end
            set st_index to st_index + 1
        end
        give back st_out
    end
    to is_base64_text(value)
        if not is_text(value) then
            give back no
        end
        set ib_clean to trim(value)
        if length(ib_clean) is 0 then
            give back no
        end
        if length(ib_clean) % 4 is not 0 then
            give back no
        end
        set ib_padding to 0
        set ib_index to 0
        while ib_index < length(ib_clean)
            set ib_char to text.slice(ib_clean, ib_index, 1)
            if ib_char is "=" then
                set ib_padding to ib_padding + 1
                if ib_padding > 2 then
                    give back no
                end
                if ib_index < length(ib_clean) - 2 then
                    give back no
                end
            else
                if ib_padding > 0 then
                    give back no
                end
                if contains("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/", ib_char) is no then
                    give back no
                end
            end
            set ib_index to ib_index + 1
        end
        give back yes
    end
    to token_status(value, minimum, maximum)
        if not is_text(value) then
            give back {ok: no, bytes: [], error: "token must be text"}
        end
        set ts_clean to trim(value)
        if length(ts_clean) > maximum then
            give back {ok: no, bytes: [], error: "token is too large"}
        end
        if is_base64_text(ts_clean) is no then
            give back {ok: no, bytes: [], error: "token is not valid base64"}
        end
        set ts_bytes to []
        try
            set ts_bytes to base64.decode(ts_clean)
        catch error
            give back {ok: no, bytes: [], error: "token is not valid base64"}
        end
        if length(ts_bytes) < minimum then
            give back {ok: no, bytes: [], error: "token is too short"}
        end
        give back {ok: yes, bytes: ts_bytes, error: ""}
    end
    to canonical_entries(entries)
        set ce_out to []
        for each ce_entry in entries
            append("ce_out", {label: ce_entry.label, blob: ce_entry.blob})
        end
        give back ce_out
    end
    to vault_integrity_value(version, salt, iterations, check, entries)
        set vi_body to json.stringify({version: version, salt: salt, iterations: iterations, check: check, entries: canonical_entries(entries)})
        give back "sha256:" + hash.sha256(vi_body)
    end
    to entry_shape_error(entry)
        if not is_record(entry) then
            give back "entry must be an object"
        end
        if not is_text(entry.name) then
            give back "entry name is required"
        end
        if trim(entry.name) is "" then
            give back "entry name is required"
        end
        if has_control_text(entry.name) is yes then
            give back "entry name must not contain control characters"
        end
        if "username" is in keys(entry) then
            if not is_text(entry.username) then
                give back "entry username must be text"
            end
        end
        if "password" is in keys(entry) then
            if not is_text(entry.password) then
                give back "entry password must be text"
            end
        end
        if "notes" is in keys(entry) then
            if not is_text(entry.notes) then
                give back "entry notes must be text"
            end
        end
        give back ""
    end
    to vault_shape(raw)
        if not is_record(raw) then
            give back {ok: no, kind: "schema", error: "vault must be a JSON object", vault: nothing}
        end
        if not is_number(raw.version) then
            give back {ok: no, kind: "schema", error: "vault version is required", vault: nothing}
        end
        if floor(raw.version) is not raw.version then
            give back {ok: no, kind: "schema", error: "vault version must be a whole number", vault: nothing}
        end
        if raw.version < 1 then
            give back {ok: no, kind: "schema", error: "vault version must be positive", vault: nothing}
        end
        if raw.version > VAULT_VERSION then
            give back {ok: no, kind: "version", error: "unsupported vault version " + to_text(math.floor(raw.version)), vault: nothing}
        end
        if not is_text(raw.salt) then
            give back {ok: no, kind: "schema", error: "vault salt is required", vault: nothing}
        end
        if length(raw.salt) is not 32 or is_hex_text(raw.salt) is no then
            give back {ok: no, kind: "schema", error: "vault salt must be 32 hexadecimal characters", vault: nothing}
        end
        if not is_number(raw.iterations) then
            give back {ok: no, kind: "schema", error: "vault iterations is required", vault: nothing}
        end
        if floor(raw.iterations) is not raw.iterations then
            give back {ok: no, kind: "schema", error: "vault iterations must be a whole number", vault: nothing}
        end
        if raw.iterations < 1 or raw.iterations > MAX_ITERATIONS then
            give back {ok: no, kind: "schema", error: "vault iterations is out of range", vault: nothing}
        end
        if not is_text(raw.check) then
            give back {ok: no, kind: "schema", error: "vault check token is required", vault: nothing}
        end
        if trim(raw.check) is "" then
            give back {ok: no, kind: "schema", error: "vault check token is required", vault: nothing}
        end
        set vs_check to token_status(raw.check, MIN_TOKEN_BYTES, MAX_TOKEN_CHARS)
        if vs_check.ok is no then
            give back {ok: no, kind: "schema", error: "vault check token " + vs_check.error, vault: nothing}
        end
        if not is_list(raw.entries) then
            give back {ok: no, kind: "schema", error: "vault entries must be a list", vault: nothing}
        end
        if length(raw.entries) > MAX_ENTRIES then
            give back {ok: no, kind: "schema", error: "vault has too many entries", vault: nothing}
        end
        set vs_labels to []
        set vs_entries to []
        set vs_index to 0
        for each vs_entry in raw.entries
            if not is_record(vs_entry) then
                give back {ok: no, kind: "schema", error: "entry " + to_text(vs_index) + ": entry must be an object", vault: nothing}
            end
            if not is_text(vs_entry.label) then
                give back {ok: no, kind: "schema", error: "entry " + to_text(vs_index) + ": label is required", vault: nothing}
            end
            if trim(vs_entry.label) is "" then
                give back {ok: no, kind: "schema", error: "entry " + to_text(vs_index) + ": label is required", vault: nothing}
            end
            if has_control_text(vs_entry.label) is yes then
                give back {ok: no, kind: "schema", error: "entry " + to_text(vs_index) + ": label must not contain control characters", vault: nothing}
            end
            if vs_entry.label is in vs_labels then
                give back {ok: no, kind: "schema", error: "duplicate entry label: " + sanitize_text(vs_entry.label), vault: nothing}
            end
            if not is_text(vs_entry.blob) then
                give back {ok: no, kind: "schema", error: "entry " + to_text(vs_index) + ": blob is required", vault: nothing}
            end
            if trim(vs_entry.blob) is "" then
                give back {ok: no, kind: "schema", error: "entry " + to_text(vs_index) + ": blob is required", vault: nothing}
            end
            set vs_blob to token_status(vs_entry.blob, MIN_TOKEN_BYTES, MAX_TOKEN_CHARS)
            if vs_blob.ok is no then
                give back {ok: no, kind: "schema", error: "entry " + to_text(vs_index) + ": blob " + vs_blob.error, vault: nothing}
            end
            set vs_labels to push(vs_labels, vs_entry.label)
            append("vs_entries", {label: vs_entry.label, blob: vs_entry.blob})
            set vs_index to vs_index + 1
        end
        set vs_vault to {version: raw.version, salt: raw.salt, iterations: raw.iterations, check: raw.check, entries: vs_entries}
        if "integrity" is in keys(raw) then
            if not is_text(raw.integrity) then
                give back {ok: no, kind: "integrity", error: "vault integrity value must be text", vault: nothing}
            end
            set vs_expected to vault_integrity_value(raw.version, raw.salt, raw.iterations, raw.check, vs_entries)
            if lowercase(raw.integrity) is not lowercase(vs_expected) then
                give back {ok: no, kind: "integrity", error: "vault integrity check failed", vault: nothing}
            end
        end
        give back {ok: yes, kind: "", error: "", vault: vs_vault}
    end
    to byte_slice(bs_items, bs_start, bs_count)
        set bs_out to []
        set bs_i to bs_start
        set bs_stop to bs_start + bs_count
        while bs_i < bs_stop
            append("bs_out", bs_items[bs_i])
            set bs_i to bs_i + 1
        end
        give back bs_out
    end
    to hmac_pads(hp_key)
        set hp_k to hp_key
        if length(hp_k) > 64 then
            set hp_k to hex.decode(hash.sha256(hp_k))
        end
        while length(hp_k) < 64
            append("hp_k", 0)
        end
        set hp_ipad to []
        set hp_opad to []
        set hp_i to 0
        while hp_i < 64
            append("hp_ipad", xor_byte(hp_k[hp_i], 54))
            append("hp_opad", xor_byte(hp_k[hp_i], 92))
            set hp_i to hp_i + 1
        end
        give back {ipad: hp_ipad, opad: hp_opad}
    end
    to hmac_prepared(hp_pads, hp_message)
        set hp_inner to hex.decode(hash.sha256(chain(hp_pads.ipad, hp_message)))
        give back hex.decode(hash.sha256(chain(hp_pads.opad, hp_inner)))
    end
    to hmac_bytes(hm_key, hm_message)
        give back hmac_prepared(hmac_pads(hm_key), hm_message)
    end
    to hmac_hex(hh_key, hh_message)
        give back hex.encode(hmac_bytes(hh_key, hh_message))
    end
    to hmac_text(ht_key, ht_message)
        give back hmac_hex(bytes.from_text(ht_key), bytes.from_text(ht_message))
    end
    to counter_bytes(cb_counter)
        give back [floor(cb_counter / 16777216) % 256, floor(cb_counter / 65536) % 256, floor(cb_counter / 256) % 256, cb_counter % 256]
    end
    to xor_keystream(xk_key, xk_nonce, xk_data)
        set xk_out to []
        set xk_label to bytes.from_text("pass_manager:stream:")
        set xk_counter to 0
        set xk_offset to 0
        while xk_offset < length(xk_data)
            set xk_block to hmac_bytes(xk_key, chain(xk_label, xk_nonce, counter_bytes(xk_counter)))
            set xk_i to 0
            while xk_i < length(xk_block) and xk_offset < length(xk_data)
                append("xk_out", xor_byte(xk_data[xk_offset], xk_block[xk_i]))
                set xk_offset to xk_offset + 1
                set xk_i to xk_i + 1
            end
            set xk_counter to xk_counter + 1
        end
        give back xk_out
    end
    to auth_tag(at_key, at_nonce, at_ciphertext)
        set at_label to bytes.from_text("pass_manager:tag:")
        give back hmac_bytes(at_key, chain(at_label, at_nonce, at_ciphertext))
    end
    to seal_with_nonce(sn_key_hex, sn_plaintext, sn_nonce_hex)
        set sn_key to hex.decode(sn_key_hex)
        set sn_nonce to hex.decode(sn_nonce_hex)
        set sn_ciphertext to xor_keystream(sn_key, sn_nonce, bytes.from_text(sn_plaintext))
        set sn_tag to auth_tag(sn_key, sn_nonce, sn_ciphertext)
        give back base64.encode(chain(sn_nonce, sn_ciphertext, sn_tag))
    end
    to random_bytes(count)
        if not is_number(count) then
            give back []
        end
        set rb_count to floor(count)
        if rb_count < 0 then
            give back []
        end
        set rb_out to []
        while length(rb_out) < rb_count
            set rb_hex to text.replace(uuid.generate(), "-", "")
            set rb_raw to hex.decode(rb_hex)
            set rb_i to 0
            while rb_i < length(rb_raw) and length(rb_out) < rb_count
                append("rb_out", rb_raw[rb_i])
                set rb_i to rb_i + 1
            end
        end
        give back rb_out
    end
    to random_hex(count)
        give back hex.encode(random_bytes(count))
    end
    to fresh_nonce()
        give back random_bytes(16)
    end
    to seal(se_key_hex, se_plaintext)
        give back seal_with_nonce(se_key_hex, se_plaintext, hex.encode(fresh_nonce()))
    end
    to open(op_key_hex, op_token)
        set op_key to []
        try
            set op_key to hex.decode(op_key_hex)
        catch op_key_error
            give back {ok: no, error: op_key_error}
        end
        set op_raw to []
        try
            set op_raw to base64.decode(op_token)
        catch op_token_error
            give back {ok: no, error: op_token_error}
        end
        if length(op_raw) < 48 then
            give back {ok: no, error: "token is too short"}
        end
        set op_nonce to byte_slice(op_raw, 0, 16)
        set op_ciphertext to byte_slice(op_raw, 16, length(op_raw) - 48)
        set op_tag to byte_slice(op_raw, length(op_raw) - 32, 32)
        set op_expected to auth_tag(op_key, op_nonce, op_ciphertext)
        if not equal_bytes(op_tag, op_expected) then
            give back {ok: no, error: "authentication failed"}
        end
        give back {ok: yes, value: bytes.text(xor_keystream(op_key, op_nonce, op_ciphertext))}
    end
    to verify_token(vt_key_hex, vt_token)
        give back open(vt_key_hex, vt_token).ok
    end
    to derive_key(dk_password, dk_salt_hex, dk_iterations)
        set dk_password_bytes to bytes.from_text(dk_password)
        set dk_rounds to floor(dk_iterations)
        if dk_rounds < 1 then
            set dk_rounds to 1
        end
        if dk_rounds > MAX_ITERATIONS then
            give back ""
        end
        set dk_pads to hmac_pads(dk_password_bytes)
        set dk_block to chain(hex.decode(dk_salt_hex), [0, 0, 0, 1])
        set dk_u to hmac_prepared(dk_pads, dk_block)
        set dk_result to dk_u
        set dk_i to 1
        while dk_i < dk_rounds
            set dk_u to hmac_prepared(dk_pads, dk_u)
            set dk_result to xor_bytes(dk_result, dk_u)
            set dk_i to dk_i + 1
        end
        give back hex.encode(dk_result)
    end
    to copy_vault(cv_vault)
        set cv_entries to []
        for each cv_entry in cv_vault.entries
            append("cv_entries", {label: cv_entry.label, blob: cv_entry.blob})
        end
        give back {version: cv_vault.version, salt: cv_vault.salt, iterations: cv_vault.iterations, check: cv_vault.check, entries: cv_entries}
    end
    to new_vault_with_salt(nv_password, nv_salt_hex, nv_iterations)
        set nv_key to derive_key(nv_password, nv_salt_hex, nv_iterations)
        set nv_check to seal_with_nonce(nv_key, "pass_manager:vault:v1", hex.encode(fresh_nonce()))
        give back {version: 1, salt: nv_salt_hex, iterations: nv_iterations, check: nv_check, entries: []}
    end
    to new_vault(nw_password)
        give back new_vault_with_salt(nw_password, hex.encode(fresh_nonce()), DEFAULT_ITERATIONS)
    end
    to check_vault(ck_vault, ck_password)
        set ck_shape to vault_shape(ck_vault)
        if ck_shape.ok is no then
            give back {ok: no, error: "invalid vault: " + ck_shape.error}
        end
        set ck_key to derive_key(ck_password, ck_shape.vault.salt, ck_shape.vault.iterations)
        set ck_opened to open(ck_key, ck_shape.vault.check)
        if ck_opened.ok is no then
            give back {ok: no, error: "wrong master password or corrupted vault"}
        end
        if ck_opened.value is not "pass_manager:vault:v1" then
            give back {ok: no, error: "vault check failed"}
        end
        give back {ok: yes, key: ck_key}
    end
    to vault_has(vh_vault, vh_name)
        if not is_record(vh_vault) then
            give back no
        end
        if not is_list(vh_vault.entries) then
            give back no
        end
        for each vh_entry in vh_vault.entries
            if is_record(vh_entry) then
                if vh_entry.label is vh_name then
                    give back yes
                end
            end
        end
        give back no
    end
    to vault_add(va_vault, va_password, va_entry)
        set va_checked to check_vault(va_vault, va_password)
        if va_checked.ok is no then
            give back va_checked
        end
        set va_problem to entry_shape_error(va_entry)
        if va_problem is not "" then
            give back {ok: no, error: va_problem}
        end
        if vault_has(va_vault, va_entry.name) then
            give back {ok: no, error: "entry already exists: " + sanitize_text(va_entry.name)}
        end
        set va_updated to copy_vault(va_vault)
        set va_entries to []
        for each va_item in va_updated.entries
            append("va_entries", va_item)
        end
        append("va_entries", {label: va_entry.name, blob: seal(va_checked.key, json.stringify(va_entry))})
        set va_updated.entries to va_entries
        give back {ok: yes, vault: va_updated, entry: va_entry}
    end
    to vault_get(vg_vault, vg_password, vg_name)
        set vg_checked to check_vault(vg_vault, vg_password)
        if vg_checked.ok is no then
            give back vg_checked
        end
        for each vg_entry in vg_vault.entries
            if vg_entry.label is vg_name then
                set vg_opened to open(vg_checked.key, vg_entry.blob)
                if vg_opened.ok is no then
                    give back {ok: no, error: "entry is corrupted: " + sanitize_text(vg_name)}
                end
                give back {ok: yes, entry: json.parse(vg_opened.value)}
            end
        end
        give back {ok: no, error: "entry not found: " + sanitize_text(vg_name)}
    end
    to vault_remove(vr_vault, vr_password, vr_name)
        set vr_checked to check_vault(vr_vault, vr_password)
        if vr_checked.ok is no then
            give back vr_checked
        end
        set vr_entries to []
        set vr_removed to no
        for each vr_entry in vr_vault.entries
            if vr_entry.label is vr_name then
                set vr_removed to yes
            else
                append("vr_entries", vr_entry)
            end
        end
        if vr_removed is no then
            give back {ok: no, error: "entry not found: " + sanitize_text(vr_name)}
        end
        set vr_updated to copy_vault(vr_vault)
        set vr_updated.entries to vr_entries
        give back {ok: yes, vault: vr_updated}
    end
    to vault_list(vl_vault, vl_password)
        set vl_checked to check_vault(vl_vault, vl_password)
        if vl_checked.ok is no then
            give back vl_checked
        end
        set vl_entries to []
        for each vl_item in vl_vault.entries
            set vl_opened to open(vl_checked.key, vl_item.blob)
            if vl_opened.ok is no then
                give back {ok: no, error: "entry is corrupted: " + sanitize_text(vl_item.label)}
            end
            append("vl_entries", json.parse(vl_opened.value))
        end
        give back {ok: yes, entries: sort(vl_entries, "name")}
    end
    to vault_rename(vrn_vault, vrn_password, vrn_old_name, vrn_new_name)
        set vrn_checked to check_vault(vrn_vault, vrn_password)
        if vrn_checked.ok is no then
            give back vrn_checked
        end
        if is_blank_text(vrn_old_name) then
            give back {ok: no, error: "entry name is required"}
        end
        if is_blank_text(vrn_new_name) then
            give back {ok: no, error: "new entry name is required"}
        end
        if vrn_old_name is not vrn_new_name and vault_has(vrn_vault, vrn_new_name) then
            give back {ok: no, error: "entry already exists: " + sanitize_text(vrn_new_name)}
        end
        set vrn_entries to []
        set vrn_found to no
        set vrn_renamed to nothing
        for each vrn_item in vrn_vault.entries
            if vrn_item.label is vrn_old_name then
                set vrn_opened to open(vrn_checked.key, vrn_item.blob)
                if vrn_opened.ok is no then
                    give back {ok: no, error: "entry is corrupted: " + sanitize_text(vrn_item.label)}
                end
                set vrn_entry to json.parse(vrn_opened.value)
                set vrn_entry.name to vrn_new_name
                set vrn_problem to entry_shape_error(vrn_entry)
                if vrn_problem is not "" then
                    give back {ok: no, error: vrn_problem}
                end
                set vrn_renamed to vrn_entry
                append("vrn_entries", {label: vrn_new_name, blob: seal(vrn_checked.key, json.stringify(vrn_entry))})
                set vrn_found to yes
            else
                append("vrn_entries", vrn_item)
            end
        end
        if vrn_found is no then
            give back {ok: no, error: "entry not found: " + sanitize_text(vrn_old_name)}
        end
        set vrn_updated to copy_vault(vrn_vault)
        set vrn_updated.entries to vrn_entries
        give back {ok: yes, vault: vrn_updated, entry: vrn_renamed}
    end
    to vault_update(vu_vault, vu_password, vu_name, vu_fields)
        set vu_checked to check_vault(vu_vault, vu_password)
        if vu_checked.ok is no then
            give back vu_checked
        end
        if is_blank_text(vu_name) then
            give back {ok: no, error: "entry name is required"}
        end
        if not is_record(vu_fields) then
            give back {ok: no, error: "entry updates must be an object"}
        end
        set vu_entries to []
        set vu_found to no
        set vu_updated_entry to nothing
        for each vu_item in vu_vault.entries
            if vu_item.label is vu_name then
                set vu_opened to open(vu_checked.key, vu_item.blob)
                if vu_opened.ok is no then
                    give back {ok: no, error: "entry is corrupted: " + sanitize_text(vu_item.label)}
                end
                set vu_entry to json.parse(vu_opened.value)
                if "username" is in keys(vu_fields) then
                    if not is_text(vu_fields.username) then
                        give back {ok: no, error: "entry username must be text"}
                    end
                    set vu_entry.username to vu_fields.username
                end
                if "password" is in keys(vu_fields) then
                    if not is_text(vu_fields.password) then
                        give back {ok: no, error: "entry password must be text"}
                    end
                    set vu_entry.password to vu_fields.password
                end
                if "notes" is in keys(vu_fields) then
                    if not is_text(vu_fields.notes) then
                        give back {ok: no, error: "entry notes must be text"}
                    end
                    set vu_entry.notes to vu_fields.notes
                end
                set vu_problem to entry_shape_error(vu_entry)
                if vu_problem is not "" then
                    give back {ok: no, error: vu_problem}
                end
                set vu_updated_entry to vu_entry
                append("vu_entries", {label: vu_item.label, blob: seal(vu_checked.key, json.stringify(vu_entry))})
                set vu_found to yes
            else
                append("vu_entries", vu_item)
            end
        end
        if vu_found is no then
            give back {ok: no, error: "entry not found: " + sanitize_text(vu_name)}
        end
        set vu_updated to copy_vault(vu_vault)
        set vu_updated.entries to vu_entries
        give back {ok: yes, vault: vu_updated, entry: vu_updated_entry}
    end
    to vault_stats(vs_vault, vs_password)
        set vs_listed to vault_list(vs_vault, vs_password)
        if vs_listed.ok is no then
            give back vs_listed
        end
        give back {ok: yes, count: length(vs_listed.entries), entries: vs_listed.entries}
    end
    to vault_export(ve_vault, ve_password)
        set ve_listed to vault_list(ve_vault, ve_password)
        if ve_listed.ok is no then
            give back ve_listed
        end
        give back {ok: yes, entries: ve_listed.entries, count: length(ve_listed.entries)}
    end
    to vault_change_password(vp_vault, vp_old_password, vp_new_password)
        set vp_checked to check_vault(vp_vault, vp_old_password)
        if vp_checked.ok is no then
            give back vp_checked
        end
        set vp_new_salt to hex.encode(fresh_nonce())
        set vp_new_key to derive_key(vp_new_password, vp_new_salt, vp_vault.iterations)
        set vp_entries to []
        for each vp_item in vp_vault.entries
            set vp_opened to open(vp_checked.key, vp_item.blob)
            if vp_opened.ok is no then
                give back {ok: no, error: "entry is corrupted: " + sanitize_text(vp_item.label)}
            end
            append("vp_entries", {label: vp_item.label, blob: seal(vp_new_key, vp_opened.value)})
        end
        set vp_check to seal_with_nonce(vp_new_key, "pass_manager:vault:v1", hex.encode(fresh_nonce()))
        give back {ok: yes, vault: {version: 1, salt: vp_new_salt, iterations: vp_vault.iterations, check: vp_check, entries: vp_entries}}
    end
    to numeric_or(value, fallback)
        if is_number(value) then
            give back value
        end
        set no_parsed to fallback
        try
            set no_parsed to to_number(value)
        catch error
            set no_parsed to fallback
        end
        give back no_parsed
    end
    to read_text_status(path)
        set rts_result to {ok: no, text: "", message: ""}
        try
            set rts_result to {ok: yes, text: files.read(path), message: ""}
        catch error of Error problem
            set rts_result to {ok: no, text: "", message: to_text(problem.message)}
        end
        give back rts_result
    end
    to proc_root_path(root)
        set prp_clean to "/proc"
        if is_text(root) then
            set prp_clean to trim(root)
            if prp_clean is "" then
                set prp_clean to "/proc"
            end
        end
        while length(prp_clean) > 1 and text.ends_with(prp_clean, "/")
            set prp_clean to text.slice(prp_clean, 0, length(prp_clean) - 1)
        end
        give back prp_clean
    end
    to proc_file(root, name)
        set pf_base to proc_root_path(root)
        if pf_base is "/" then
            give back "/" + name
        end
        give back pf_base + "/" + name
    end
    to current_pid()
        set cp_read to read_text_status(proc_file("/proc", "self/stat"))
        if cp_read.ok is yes then
            set cp_words to filter(text.split(cp_read.text, " "), is_not_empty)
            if length(cp_words) > 0 then
                set cp_pid to numeric_or(cp_words[0], 0)
                if cp_pid > 0 then
                    give back cp_pid
                end
            end
        end
        give back 0
    end
    to pid_alive(pid, root)
        set pa_number to numeric_or(pid, 0)
        if pa_number <= 0 then
            give back no
        end
        give back files.exists(proc_file(root, to_text(math.floor(pa_number))))
    end
    to path_is_directory(path)
        if not is_text(path) then
            give back no
        end
        if files.exists(path) is no then
            give back no
        end
        try
            path.list(path)
            give back yes
        catch error
            give back no
        end
    end
    to path_is_special_device(path)
        if not is_text(path) then
            give back no
        end
        set psd_resolved to to_text(path.normalize(path))
        try
            set psd_resolved to to_text(path.resolve(path))
        catch error
            set psd_resolved to to_text(path.normalize(path))
        end
        if psd_resolved is "/dev" or starts_with(psd_resolved, "/dev/") then
            give back yes
        end
        if psd_resolved is "/proc" or starts_with(psd_resolved, "/proc/") then
            give back yes
        end
        if psd_resolved is "/sys" or starts_with(psd_resolved, "/sys/") then
            give back yes
        end
        give back no
    end
    to remove_file_quiet(path)
        if not is_text(path) then
            give back nothing
        end
        if trim(path) is "" then
            give back nothing
        end
        if files.exists(path) is no then
            give back nothing
        end
        try
            files.delete(path)
        catch error
            give back nothing
        end
        give back nothing
    end
    to unique_temp_path(path, suffix)
        set utp_now to time.now()
        set utp_pid to current_pid()
        set utp_base to path + suffix + "." + to_text(utp_pid) + "." + to_text(utp_now.seconds) + "." + to_text(utp_now.nanoseconds)
        set utp_candidate to utp_base
        set utp_attempt to 0
        while files.exists(utp_candidate) and utp_attempt < 100
            set utp_attempt to utp_attempt + 1
            set utp_candidate to utp_base + "-" + to_text(utp_attempt)
        end
        if files.exists(utp_candidate) then
            give back nothing
        end
        give back utp_candidate
    end
    to unique_quarantine_path(path)
        set uqp_now to time.now()
        set uqp_base to path + ".corrupt." + to_text(uqp_now.seconds) + "-" + to_text(uqp_now.nanoseconds)
        set uqp_candidate to uqp_base
        set uqp_attempt to 0
        while files.exists(uqp_candidate) and uqp_attempt < 100
            set uqp_attempt to uqp_attempt + 1
            set uqp_candidate to uqp_base + "-" + to_text(uqp_attempt)
        end
        if files.exists(uqp_candidate) then
            give back ""
        end
        give back uqp_candidate
    end
    to write_text_atomic(path, text)
        if is_blank_text(path) then
            give back {ok: no, path: "", error: "no vault path given"}
        end
        if path_is_special_device(path) is yes then
            give back {ok: no, path: "", error: "cannot write " + path + ": path is not a regular file"}
        end
        set wta_temporary to unique_temp_path(path, ".tmp")
        if wta_temporary is nothing then
            give back {ok: no, path: "", error: "cannot write " + path + ": no unique temporary path available"}
        end
        try
            files.write(wta_temporary, text)
            files.rename(wta_temporary, path)
        catch error of Error problem
            remove_file_quiet(wta_temporary)
            give back {ok: no, path: "", error: "cannot write " + path + ": " + to_text(problem.message)}
        end
        give back {ok: yes, path: path, error: ""}
    end
    to save_vault(sv_vault, sv_path)
        set sv_shape to vault_shape(sv_vault)
        if sv_shape.ok is no then
            give back {ok: no, error: "cannot save vault: " + sv_shape.error}
        end
        set sv_out to {version: sv_shape.vault.version, salt: sv_shape.vault.salt, iterations: sv_shape.vault.iterations, check: sv_shape.vault.check, entries: sv_shape.vault.entries}
        set sv_out.integrity to vault_integrity_value(sv_out.version, sv_out.salt, sv_out.iterations, sv_out.check, sv_out.entries)
        set sv_written to write_text_atomic(sv_path, json.stringify(sv_out))
        if sv_written.ok is no then
            give back {ok: no, error: sv_written.error}
        end
        give back {ok: yes, path: sv_path}
    end
    to backup_vault_file(path)
        if is_blank_text(path) then
            give back {ok: no, path: "", error: "no vault path given"}
        end
        if files.exists(path) is no then
            give back {ok: yes, path: "", error: ""}
        end
        if path_is_directory(path) is yes then
            give back {ok: no, path: "", error: "cannot back up vault: path is a directory"}
        end
        if path_is_special_device(path) is yes then
            give back {ok: no, path: "", error: "cannot back up vault: path is not a regular file"}
        end
        set bvf_read to read_text_status(path)
        if bvf_read.ok is no then
            give back {ok: no, path: "", error: "cannot back up vault: " + bvf_read.message}
        end
        set bvf_destination to path + BACKUP_SUFFIX
        set bvf_written to write_text_atomic(bvf_destination, bvf_read.text)
        if bvf_written.ok is no then
            give back {ok: no, path: "", error: bvf_written.error}
        end
        give back {ok: yes, path: bvf_destination, error: ""}
    end
    to copy_vault_file(source, destination)
        if is_blank_text(source) then
            give back {ok: no, path: "", error: "no vault path given"}
        end
        if is_blank_text(destination) then
            give back {ok: no, path: "", error: "no backup path given"}
        end
        if files.exists(source) is no then
            give back {ok: no, path: "", error: "vault not found: " + source}
        end
        if path_is_directory(source) is yes then
            give back {ok: no, path: "", error: "cannot back up vault: path is a directory"}
        end
        if path_is_special_device(source) is yes then
            give back {ok: no, path: "", error: "cannot back up vault: path is not a regular file"}
        end
        set cvf_read to read_text_status(source)
        if cvf_read.ok is no then
            give back {ok: no, path: "", error: "cannot back up vault: " + cvf_read.message}
        end
        set cvf_written to write_text_atomic(destination, cvf_read.text)
        if cvf_written.ok is no then
            give back {ok: no, path: "", error: cvf_written.error}
        end
        give back {ok: yes, path: destination, error: ""}
    end
    to save_vault_with_backup(vault, path)
        set svwb_backup to backup_vault_file(path)
        if svwb_backup.ok is no then
            give back {ok: no, error: svwb_backup.error, path: "", backup: ""}
        end
        set svwb_saved to save_vault(vault, path)
        if svwb_saved.ok is no then
            give back {ok: no, error: svwb_saved.error, path: "", backup: svwb_backup.path}
        end
        give back {ok: yes, path: path, backup: svwb_backup.path}
    end
    to quarantine_vault(path)
        if is_blank_text(path) then
            give back ""
        end
        if files.exists(path) is no then
            give back ""
        end
        if path_is_directory(path) is yes then
            give back ""
        end
        if path_is_special_device(path) is yes then
            give back ""
        end
        set qv_backup to unique_quarantine_path(path)
        if qv_backup is "" then
            give back ""
        end
        try
            files.rename(path, qv_backup)
        catch error
            give back ""
        end
        give back qv_backup
    end
    to load_vault(lv_path)
        if is_blank_text(lv_path) then
            give back {ok: no, kind: "missing", vault: nothing, error: "no vault path given"}
        end
        if files.exists(lv_path) is no then
            give back {ok: no, kind: "missing", vault: nothing, error: "vault not found: " + lv_path}
        end
        if path_is_directory(lv_path) is yes then
            give back {ok: no, kind: "io", vault: nothing, error: "cannot read vault: path is a directory"}
        end
        if path_is_special_device(lv_path) is yes then
            give back {ok: no, kind: "io", vault: nothing, error: "cannot read vault: path is not a regular file"}
        end
        set lv_read to read_text_status(lv_path)
        if lv_read.ok is no then
            give back {ok: no, kind: "io", vault: nothing, error: "cannot read vault: " + lv_read.message}
        end
        set lv_text to lv_read.text
        set lv_bom to bytes.text([239, 187, 191])
        if starts_with(lv_text, lv_bom) then
            set lv_text to text.slice(lv_text, 1, length(lv_text) - 1)
        end
        if trim(lv_text) is "" then
            give back {ok: no, kind: "parse", vault: nothing, error: "vault is empty: " + lv_path}
        end
        set lv_raw to nothing
        try
            set lv_raw to json.parse(lv_text)
        catch error of Error problem
            give back {ok: no, kind: "parse", vault: nothing, error: "cannot read vault: " + to_text(problem.message)}
        end
        set lv_shape to vault_shape(lv_raw)
        if lv_shape.ok is no then
            give back {ok: no, kind: lv_shape.kind, vault: nothing, error: "cannot read vault: " + lv_shape.error}
        end
        give back {ok: yes, kind: "", vault: lv_shape.vault, error: ""}
    end
    to load_vault_with_recovery(path)
        set lvwr_primary to load_vault(path)
        if lvwr_primary.ok is yes then
            give back {ok: yes, vault: lvwr_primary.vault, recovered: no, source: "primary", quarantine: "", backup: "", message: ""}
        end
        if lvwr_primary.kind is not "parse" and lvwr_primary.kind is not "schema" and lvwr_primary.kind is not "integrity" then
            give back {ok: no, vault: nothing, recovered: no, source: "", quarantine: "", backup: path + BACKUP_SUFFIX, message: lvwr_primary.error}
        end
        set lvwr_quarantine to quarantine_vault(path)
        if lvwr_quarantine is "" then
            give back {ok: no, vault: nothing, recovered: no, source: "", quarantine: "", backup: path + BACKUP_SUFFIX, message: lvwr_primary.error + " (cannot quarantine the corrupt vault)"}
        end
        set lvwr_backup_path to path + BACKUP_SUFFIX
        set lvwr_backup to load_vault(lvwr_backup_path)
        if lvwr_backup.ok is yes then
            set lvwr_restored to save_vault(lvwr_backup.vault, path)
            if lvwr_restored.ok is yes then
                give back {ok: yes, vault: lvwr_backup.vault, recovered: yes, source: "backup", quarantine: lvwr_quarantine, backup: lvwr_backup_path, message: "recovered from backup"}
            end
            give back {ok: no, vault: nothing, recovered: no, source: "backup", quarantine: lvwr_quarantine, backup: lvwr_backup_path, message: "recovered a backup but cannot restore the vault: " + lvwr_restored.error}
        end
        give back {ok: no, vault: nothing, recovered: no, source: "", quarantine: lvwr_quarantine, backup: lvwr_backup_path, message: lvwr_primary.error}
    end
    to vault_auth_error(va_vault, va_password)
        set va_checked to check_vault(va_vault, va_password)
        if va_checked.ok is no then
            give back va_checked.error
        end
        for each va_item in va_vault.entries
            set va_opened to open(va_checked.key, va_item.blob)
            if va_opened.ok is no then
                give back "entry is corrupted: " + sanitize_text(va_item.label)
            end
        end
        give back ""
    end
    to load_vault_with_recovery_auth(path, password)
        set lva_primary to load_vault(path)
        set lva_primary_error to ""
        set lva_recoverable to no
        if lva_primary.ok is yes then
            set lva_primary_error to vault_auth_error(lva_primary.vault, password)
            if lva_primary_error is "" then
                give back {ok: yes, vault: lva_primary.vault, recovered: no, source: "primary", quarantine: "", backup: "", message: ""}
            end
            set lva_recoverable to yes
        else
            set lva_primary_error to lva_primary.error
            if lva_primary.kind is "parse" or lva_primary.kind is "schema" or lva_primary.kind is "integrity" then
                set lva_recoverable to yes
            end
        end
        set lva_backup_path to path + BACKUP_SUFFIX
        if lva_recoverable is no then
            give back {ok: no, vault: nothing, recovered: no, source: "", quarantine: "", backup: lva_backup_path, message: lva_primary_error}
        end
        set lva_backup to load_vault(lva_backup_path)
        if lva_backup.ok is no then
            give back {ok: no, vault: nothing, recovered: no, source: "", quarantine: "", backup: lva_backup_path, message: lva_primary_error}
        end
        set lva_backup_error to vault_auth_error(lva_backup.vault, password)
        if lva_backup_error is not "" then
            give back {ok: no, vault: nothing, recovered: no, source: "", quarantine: "", backup: lva_backup_path, message: lva_primary_error + " (backup is not valid for this password)"}
        end
        set lva_quarantine to quarantine_vault(path)
        if lva_quarantine is "" then
            give back {ok: no, vault: nothing, recovered: no, source: "", quarantine: "", backup: lva_backup_path, message: lva_primary_error + " (cannot quarantine the corrupt vault)"}
        end
        set lva_restored to save_vault(lva_backup.vault, path)
        if lva_restored.ok is no then
            give back {ok: no, vault: nothing, recovered: no, source: "backup", quarantine: lva_quarantine, backup: lva_backup_path, message: "recovered a backup but cannot restore the vault: " + lva_restored.error}
        end
        give back {ok: yes, vault: lva_backup.vault, recovered: yes, source: "backup", quarantine: lva_quarantine, backup: lva_backup_path, message: "recovered from backup"}
    end
    to default_lock_path(vault_path)
        if not is_text(vault_path) then
            give back ""
        end
        if trim(vault_path) is "" then
            give back ""
        end
        give back vault_path + LOCK_SUFFIX
    end
    to new_session(pid)
        give back to_text(pid) + "-" + to_text(time.now().seconds)
    end
    to lock_payload(pid, session)
        set lp_now to time.now().seconds
        give back {pid: pid, session: session, epoch: lp_now, started_at: time.format(lp_now, "%Y-%m-%d %H:%M:%S"), app: APP_NAME, version: APP_VERSION}
    end
    to read_lock(path)
        set rl_read to read_text_status(path)
        if rl_read.ok is no then
            give back {ok: no, owner: nothing, message: rl_read.message}
        end
        set rl_owner to nothing
        try
            set rl_owner to json.parse(trim(rl_read.text))
        catch error
            give back {ok: no, owner: nothing, message: "lock is not valid JSON"}
        end
        if not is_record(rl_owner) then
            give back {ok: no, owner: nothing, message: "lock payload is not an object"}
        end
        give back {ok: yes, owner: rl_owner, message: ""}
    end
    to lock_epoch_recent(value, now)
        set ler_epoch to numeric_or(value, 0)
        if ler_epoch <= 0 then
            give back no
        end
        if ler_epoch > now + LOCK_STALE_SECONDS then
            give back no
        end
        if now - ler_epoch <= LOCK_STALE_SECONDS then
            give back yes
        end
        give back no
    end
    to lock_stale(path, root)
        set ls_current to read_lock(path)
        if ls_current.ok is no then
            give back yes
        end
        set ls_owner_pid to numeric_or(ls_current.owner.pid, 0)
        if ls_owner_pid > 0 then
            if pid_alive(ls_owner_pid, root) is yes then
                give back no
            end
            give back yes
        end
        set ls_epoch to numeric_or(ls_current.owner.epoch, 0)
        if lock_epoch_recent(ls_epoch, time.now().seconds) is yes then
            give back no
        end
        give back yes
    end
    to acquire_lock(path, pid, session, root)
        if is_blank_text(path) then
            give back {ok: no, acquired: no, stale: no, owner: nothing, message: "no lock path given"}
        end
        set al_stale to no
        if files.exists(path) is yes then
            set al_current to read_lock(path)
            if al_current.ok is yes then
                set al_owner_pid to numeric_or(al_current.owner.pid, 0)
                if al_owner_pid > 0 then
                    if al_owner_pid is not pid then
                        if pid_alive(al_owner_pid, root) is yes then
                            give back {ok: no, acquired: no, stale: no, owner: al_current.owner, message: "another pass_manager command is already using " + path + " (pid " + to_text(al_owner_pid) + ")"}
                        end
                        set al_stale to yes
                    end
                else
                    if lock_stale(path, root) is no then
                        give back {ok: no, acquired: no, stale: no, owner: al_current.owner, message: "vault lock " + path + " is held by an unknown process"}
                    end
                    set al_stale to yes
                end
            else
                set al_stale to yes
            end
        end
        set al_payload to lock_payload(pid, session)
        set al_temporary to unique_temp_path(path, ".tmp")
        if al_temporary is nothing then
            give back {ok: no, acquired: no, stale: al_stale, owner: al_payload, message: "cannot write lock " + path + ": no unique temporary path available"}
        end
        try
            files.write(al_temporary, json.stringify(al_payload) + "\n")
            files.rename(al_temporary, path)
        catch error of Error problem
            remove_file_quiet(al_temporary)
            give back {ok: no, acquired: no, stale: al_stale, owner: al_payload, message: "cannot write lock " + path + ": " + to_text(problem.message)}
        end
        give back {ok: yes, acquired: yes, stale: al_stale, owner: al_payload, message: ""}
    end
    to release_lock(path, pid)
        if is_blank_text(path) then
            give back {ok: no, message: "no lock path given"}
        end
        if files.exists(path) is no then
            give back {ok: yes, message: ""}
        end
        set rel_current to read_lock(path)
        if rel_current.ok is yes then
            set rel_owner_pid to numeric_or(rel_current.owner.pid, 0)
            if rel_owner_pid > 0 and rel_owner_pid is not pid then
                give back {ok: no, message: "lock is owned by pid " + to_text(rel_owner_pid)}
            end
        end
        try
            files.delete(path)
        catch error of Error problem
            give back {ok: no, message: "cannot remove lock " + path + ": " + to_text(problem.message)}
        end
        give back {ok: yes, message: ""}
    end
    to drbg_seed_text(seed)
        if is_text(seed) then
            give back seed
        end
        if is_number(seed) then
            give back "n:" + to_text(seed)
        end
        give back "t:" + to_text(seed)
    end
    to normalize_seed(ns_seed)
        give back drbg_seed_text(ns_seed)
    end
    to zero_pad(zp_value, zp_width)
        set zp_out to to_text(zp_value)
        while length(zp_out) < zp_width
            set zp_out to "0" + zp_out
        end
        give back zp_out
    end
    to drbg_new(seed)
        set dn_seed to drbg_seed_text(seed)
        set dn_key to hmac_bytes(bytes.from_text("pass_manager:drbg:v2"), bytes.from_text(dn_seed))
        give back {key: dn_key, seed: dn_seed, counter: 0, pool: []}
    end
    to drbg_fill(drbg_state)
        set df_message to chain(bytes.from_text("pass_manager:drbg:block:"), bytes.from_text(drbg_state.seed), counter_bytes(drbg_state.counter))
        set df_block to hmac_bytes(drbg_state.key, df_message)
        give back {key: drbg_state.key, seed: drbg_state.seed, counter: drbg_state.counter + 1, pool: chain(drbg_state.pool, df_block)}
    end
    to drbg_u32(drbg_state)
        set du_state to drbg_state
        while length(du_state.pool) < 4
            set du_state to drbg_fill(du_state)
        end
        set du_bytes to take(du_state.pool, 4)
        set du_value to du_bytes[0] * 16777216 + du_bytes[1] * 65536 + du_bytes[2] * 256 + du_bytes[3]
        set du_state.pool to skip(du_state.pool, 4)
        give back {value: du_value, state: du_state}
    end
    to random_index(ri_state, ri_bound)
        if ri_bound <= 1 then
            give back {value: 0, state: ri_state}
        end
        set ri_limit to floor(4294967296 / ri_bound) * ri_bound
        set ri_step to drbg_u32(ri_state)
        while ri_step.value >= ri_limit
            set ri_step to drbg_u32(ri_step.state)
        end
        give back {value: ri_step.value % ri_bound, state: ri_step.state}
    end
    to text_chars(tc_value)
        set tc_out to []
        set tc_i to 0
        while tc_i < length(tc_value)
            append("tc_out", text.slice(tc_value, tc_i, 1))
            set tc_i to tc_i + 1
        end
        give back tc_out
    end
    to default_options()
        give back {lowercase: yes, uppercase: yes, digits: yes, symbols: yes}
    end
    to enabled_sets(es_options)
        set es_sets to []
        if es_options.lowercase is yes then
            append("es_sets", "abcdefghijklmnopqrstuvwxyz")
        end
        if es_options.uppercase is yes then
            append("es_sets", "ABCDEFGHIJKLMNOPQRSTUVWXYZ")
        end
        if es_options.digits is yes then
            append("es_sets", "0123456789")
        end
        if es_options.symbols is yes then
            append("es_sets", "!@#$%^&*()-_=+[]{};:,.<>?")
        end
        give back es_sets
    end
    to list_with(lw_items, lw_index, lw_value)
        set lw_out to []
        set lw_i to 0
        while lw_i < length(lw_items)
            if lw_i is lw_index then
                append("lw_out", lw_value)
            else
                append("lw_out", lw_items[lw_i])
            end
            set lw_i to lw_i + 1
        end
        give back lw_out
    end
    to shuffle_list(sh_items, sh_state)
        set sh_wrapped to []
        set sh_current to sh_state
        set sh_i to 0
        while sh_i < length(sh_items)
            set sh_step to drbg_u32(sh_current)
            set sh_current to sh_step.state
            append("sh_wrapped", {item: sh_items[sh_i], sort_key: zero_pad(sh_step.value, 10) + ":" + zero_pad(sh_i, 10)})
            set sh_i to sh_i + 1
        end
        set sh_ordered to sort(sh_wrapped, "sort_key")
        set sh_out to []
        for each sh_entry in sh_ordered
            append("sh_out", sh_entry.item)
        end
        give back {items: sh_out, state: sh_current}
    end
    to generate_password_with_options(gp_length, gp_options, gp_seed)
        if not is_number(gp_length) then
            give back {ok: no, error: "length must be a whole number"}
        end
        if floor(gp_length) is not gp_length then
            give back {ok: no, error: "length must be a whole number"}
        end
        if gp_length < 0 then
            give back {ok: no, error: "length must not be negative"}
        end
        if gp_length > MAX_PASSWORD_LENGTH then
            give back {ok: no, error: "length must not exceed " + to_text(MAX_PASSWORD_LENGTH)}
        end
        set gp_seed_value to gp_seed
        if gp_seed_value is nothing then
            set gp_seed_value to random_hex(32)
        end
        set gp_state to drbg_new(gp_seed_value)
        if gp_length is 0 then
            give back {ok: yes, password: "", state: gp_state.counter}
        end
        set gp_sets to enabled_sets(gp_options)
        if length(gp_sets) is 0 then
            give back {ok: no, error: "at least one character class must be enabled"}
        end
        set gp_pool to ""
        for each gp_charset in gp_sets
            set gp_pool to gp_pool + gp_charset
        end
        set gp_pool_chars to text_chars(gp_pool)
        set gp_chars to []
        while length(gp_chars) < gp_length
            set gp_step to random_index(gp_state, length(gp_pool_chars))
            append("gp_chars", gp_pool_chars[gp_step.value])
            set gp_state to gp_step.state
        end
        set gp_required to length(gp_sets)
        if gp_required > gp_length then
            set gp_required to gp_length
        end
        set gp_used_positions to []
        set gp_i to 0
        while gp_i < gp_required
            set gp_set_chars to text_chars(gp_sets[gp_i])
            set gp_position to random_index(gp_state, gp_length)
            set gp_state to gp_position.state
            set gp_attempts to 0
            while gp_position.value is in gp_used_positions and gp_attempts < gp_length
                set gp_position to random_index(gp_state, gp_length)
                set gp_state to gp_position.state
                set gp_attempts to gp_attempts + 1
            end
            set gp_choice to random_index(gp_state, length(gp_set_chars))
            set gp_state to gp_choice.state
            set gp_chars to list_with(gp_chars, gp_position.value, gp_set_chars[gp_choice.value])
            set gp_used_positions to push(gp_used_positions, gp_position.value)
            set gp_i to gp_i + 1
        end
        set gp_shuffled to shuffle_list(gp_chars, gp_state)
        give back {ok: yes, password: join(gp_shuffled.items, ""), state: gp_shuffled.state.counter}
    end
    to generate_password(gw_length, gw_seed)
        give back generate_password_with_options(gw_length, default_options(), gw_seed)
    end
    to parse_integer_range(text_value, minimum, maximum)
        if not is_text(text_value) then
            give back {ok: no, value: 0, message: "expected a whole number"}
        end
        set pir_clean to trim(text_value)
        if pir_clean is "" then
            give back {ok: no, value: 0, message: "expected a whole number"}
        end
        set pir_length to length(pir_clean)
        set pir_start to 0
        if text.slice(pir_clean, 0, 1) is "-" then
            set pir_start to 1
            if pir_length is 1 then
                give back {ok: no, value: 0, message: "expected a whole number"}
            end
        end
        set pir_index to pir_start
        while pir_index < pir_length
            set pir_char to text.slice(pir_clean, pir_index, 1)
            if contains("0123456789", pir_char) is no then
                give back {ok: no, value: 0, message: "expected a whole number"}
            end
            set pir_index to pir_index + 1
        end
        set pir_value to 0
        try
            set pir_value to to_number(pir_clean)
        catch error
            give back {ok: no, value: 0, message: "expected a whole number"}
        end
        if floor(pir_value) is not pir_value then
            give back {ok: no, value: 0, message: "expected a whole number"}
        end
        if pir_value < minimum or pir_value > maximum then
            give back {ok: no, value: 0, message: "number is out of range"}
        end
        give back {ok: yes, value: pir_value, message: ""}
    end
    to cli_password(options)
        if options.password is nothing then
            give back {ok: no, value: "", message: "master password is required (use --password)"}
        end
        if not is_text(options.password) then
            give back {ok: no, value: "", message: "master password must be text"}
        end
        if trim(options.password) is "" then
            give back {ok: no, value: "", message: "master password must not be empty"}
        end
        give back {ok: yes, value: options.password, message: ""}
    end
    to require_argument(arguments, index, label)
        if index >= length(arguments) then
            give back {ok: no, value: "", message: label + " is required."}
        end
        if trim(arguments[index]) is "" then
            give back {ok: no, value: "", message: label + " is required."}
        end
        give back {ok: yes, value: arguments[index], message: ""}
    end
    to reject_option_tokens(arguments, start, command)
        set rot_index to start
        while rot_index < length(arguments)
            set rot_token to arguments[rot_index]
            if starts_with(rot_token, "-") and rot_token is not "-" then
                give back "unknown option for " + command + ": " + rot_token
            end
            set rot_index to rot_index + 1
        end
        give back ""
    end
    to usage()
        give back "pass_manager - encrypted vault manager with a password generator\n\nUsage:\n  rb run src/pass_manager.rb [--file VAULT] [--password MASTER] <command> [options]\n\nCommands:\n  init                                Create a new vault (requires --password)\n  check                               Verify the master password\n  add NAME [USERNAME] [SECRET]        Add an entry (or use --username/--secret/--notes)\n  get NAME                            Show one entry\n  list                                List entry names\n  remove NAME                         Delete an entry\n  rename OLD NEW                      Rename an entry\n  update NAME [--username U] [--secret S] [--notes N]\n                                      Update selected entry fields\n  passwd [OLD] [NEW]                  Change the master password\n  stats                               Show the entry count\n  export                              Print all decrypted entries as JSON\n  generate LENGTH [SEED]              Generate a password\n  backup [FILE]                       Copy the vault to FILE or VAULT.bak\n  recover                             Restore VAULT.bak if the vault is corrupt\n  version                             Show the version\n  help                                Show this help\n\nGlobal options:\n  --file VAULT | -f VAULT            Use VAULT instead of .pass_manager.vault.json\n  --password MASTER | -p MASTER      Master password\n  --new-password NEW                 New master password for passwd\n  --json                             Machine-readable output for get/list/stats/export\n  --quiet | -q                       Suppress normal output\n  --no-lock                          Skip the cooperative vault lock\n  --dry-run                          Validate a mutation without saving the vault\n  --force                            Replace an existing vault on init\n  --iterations N                     PBKDF2-style rounds for init (default 4096, max 4096)\n  --seed N                           Deterministic seed for generate\n  --length N                         Alternate way to set generate length\n  --notes TEXT                       Entry notes\n  --username USER | -u USER          Entry username\n  --secret SECRET                    Entry password\n  --no-lowercase                     Disable lowercase characters in generate\n  --no-uppercase                     Disable uppercase characters in generate\n  --no-digits                        Disable digits in generate\n  --no-symbols                       Disable symbols in generate\n  --                                 End option parsing for literal dash arguments\n\nVault writes are atomic and guarded by a cooperative lock file, and the previous\nvault is kept as VAULT.bak for recovery. The default vault is\n.pass_manager.vault.json."
    end
    to command_error(vault, message)
        give back {ok: no, vault: vault, output: "", changed: no, warnings: [], message: message}
    end
    to command_success(vault, output, changed)
        give back {ok: yes, vault: vault, output: output, changed: changed, warnings: [], message: ""}
    end
    to format_entry(entry)
        set fe_lines to ["name: " + sanitize_text(entry.name)]
        if "username" is in keys(entry) then
            if is_text(entry.username) then
                append("fe_lines", "username: " + sanitize_text(entry.username))
            end
        end
        if "password" is in keys(entry) then
            if is_text(entry.password) then
                append("fe_lines", "password: " + sanitize_text(entry.password))
            end
        end
        if "notes" is in keys(entry) then
            if is_text(entry.notes) then
                append("fe_lines", "notes: " + sanitize_text(entry.notes))
            end
        end
        give back join(fe_lines, "\n")
    end
    to entry_names(entries)
        set en_names to []
        for each en_entry in entries
            append("en_names", sanitize_text(en_entry.name))
        end
        give back en_names
    end
    to parse_add_args(arguments, options)
        set paa_name to require_argument(arguments, 1, "entry name")
        if paa_name.ok is no then
            give back {ok: no, entry: nothing, message: paa_name.message}
        end
        if length(arguments) > 4 then
            give back {ok: no, entry: nothing, message: "too many arguments for add"}
        end
        if options.literal is no then
            set paa_option_error to reject_option_tokens(arguments, 2, "add")
            if paa_option_error is not "" then
                give back {ok: no, entry: nothing, message: paa_option_error}
            end
        end
        set paa_username to ""
        if options.username is not nothing then
            set paa_username to options.username
        else if length(arguments) > 2 then
            set paa_username to arguments[2]
        end
        set paa_secret to ""
        if options.secret is not nothing then
            set paa_secret to options.secret
        else if length(arguments) > 3 then
            set paa_secret to arguments[3]
        end
        set paa_notes to ""
        if options.notes is not nothing then
            set paa_notes to options.notes
        end
        set paa_entry to {name: paa_name.value, username: paa_username, password: paa_secret, notes: paa_notes}
        set paa_problem to entry_shape_error(paa_entry)
        if paa_problem is not "" then
            give back {ok: no, entry: nothing, message: paa_problem}
        end
        give back {ok: yes, entry: paa_entry, message: ""}
    end
    to parse_update_args(arguments, options)
        set pua_name to require_argument(arguments, 1, "entry name")
        if pua_name.ok is no then
            give back {ok: no, name: "", fields: nothing, message: pua_name.message}
        end
        if length(arguments) > 2 then
            give back {ok: no, name: "", fields: nothing, message: "update takes only a name; use --username, --secret, or --notes"}
        end
        set pua_fields to {}
        if options.username is not nothing then
            set pua_fields.username to options.username
        end
        if options.secret is not nothing then
            set pua_fields.password to options.secret
        end
        if options.notes is not nothing then
            set pua_fields.notes to options.notes
        end
        if length(keys(pua_fields)) is 0 then
            give back {ok: no, name: "", fields: nothing, message: "nothing to update (use --username, --secret, or --notes)"}
        end
        give back {ok: yes, name: pua_name.value, fields: pua_fields, message: ""}
    end
    to handle_init(path, arguments, options)
        if length(arguments) > 1 then
            give back command_error(nothing, "init takes no arguments")
        end
        set hi_password to cli_password(options)
        if hi_password.ok is no then
            give back command_error(nothing, hi_password.message)
        end
        if files.exists(path) is yes and options.force is no then
            give back command_error(nothing, "vault already exists: " + path)
        end
        set hi_iterations to DEFAULT_ITERATIONS
        if options.iterations is not nothing then
            set hi_iterations to options.iterations
        end
        set hi_vault to new_vault_with_salt(hi_password.value, hex.encode(fresh_nonce()), hi_iterations)
        if options.dry_run is yes then
            give back command_success(hi_vault, "Would create vault: " + path, no)
        end
        set hi_saved to nothing
        if options.force is yes then
            set hi_saved to save_vault_with_backup(hi_vault, path)
        else
            set hi_saved to save_vault(hi_vault, path)
        end
        if hi_saved.ok is no then
            give back command_error(nothing, hi_saved.error)
        end
        give back command_success(hi_vault, "Created vault: " + path, yes)
    end
    to handle_generate(arguments, options)
        if length(arguments) > 3 then
            give back command_error(nothing, "too many arguments for generate")
        end
        set hg_length_token to nothing
        if length(arguments) > 1 then
            set hg_length_token to arguments[1]
        else if options.length is not nothing then
            set hg_length_token to to_text(options.length)
        end
        if hg_length_token is nothing then
            give back command_error(nothing, "password length is required")
        end
        set hg_length to parse_integer_range(hg_length_token, 0, MAX_PASSWORD_LENGTH)
        if hg_length.ok is no then
            give back command_error(nothing, "password length must be a whole number from 0 to " + to_text(MAX_PASSWORD_LENGTH))
        end
        set hg_seed to nothing
        if options.seed is not nothing then
            set hg_seed to options.seed
        else if length(arguments) > 2 then
            set hg_seed_parsed to parse_integer_range(arguments[2], - MAX_INTEGER, MAX_INTEGER)
            if hg_seed_parsed.ok is no then
                give back command_error(nothing, "seed must be a whole number")
            end
            set hg_seed to hg_seed_parsed.value
        end
        if hg_seed is nothing then
            set hg_seed to random_hex(32)
        end
        set hg_options to {lowercase: options.lowercase, uppercase: options.uppercase, digits: options.digits, symbols: options.symbols}
        set hg_generated to generate_password_with_options(hg_length.value, hg_options, hg_seed)
        if hg_generated.ok is no then
            give back command_error(nothing, hg_generated.error)
        end
        if options.json is yes then
            give back command_success(nothing, json.stringify({password: hg_generated.password, state: hg_generated.state}), no)
        end
        give back command_success(nothing, hg_generated.password, no)
    end
    to handle_backup(path, arguments, options)
        if length(arguments) > 2 then
            give back command_error(nothing, "too many arguments for backup")
        end
        set hb_result to nothing
        if length(arguments) > 1 then
            set hb_result to copy_vault_file(path, arguments[1])
        else
            set hb_result to backup_vault_file(path)
        end
        if hb_result.ok is no then
            give back command_error(nothing, hb_result.error)
        end
        if hb_result.path is "" then
            give back command_error(nothing, "vault not found: " + path)
        end
        give back command_success(nothing, "Backup saved to " + hb_result.path, no)
    end
    to handle_recover(path, arguments, options)
        if length(arguments) > 1 then
            give back command_error(nothing, "recover takes no arguments")
        end
        if options.dry_run is yes then
            set hr_primary to load_vault(path)
            if hr_primary.ok is yes then
                give back command_success(hr_primary.vault, "Vault is intact.", no)
            end
            if hr_primary.kind is "parse" or hr_primary.kind is "schema" or hr_primary.kind is "integrity" then
                give back command_success(nothing, "Would quarantine corrupt vault: " + path, no)
            end
            give back command_error(nothing, hr_primary.error)
        end
        set hr_loaded to load_vault_with_recovery(path)
        if options.password is not nothing then
            if is_text(options.password) then
                if trim(options.password) is not "" then
                    set hr_loaded to load_vault_with_recovery_auth(path, options.password)
                end
            end
        end
        if hr_loaded.ok is no then
            set hr_message to hr_loaded.message
            if hr_loaded.quarantine is not "" then
                set hr_message to hr_message + " (corrupt vault saved to " + hr_loaded.quarantine + ")"
            end
            give back command_error(nothing, hr_message)
        end
        if hr_loaded.recovered is yes then
            set hr_output to "Recovered vault from backup to " + path
            if hr_loaded.quarantine is not "" then
                set hr_output to hr_output + " (corrupt vault saved to " + hr_loaded.quarantine + ")"
            end
            give back command_success(hr_loaded.vault, hr_output, yes)
        end
        give back command_success(hr_loaded.vault, "Vault is intact.", no)
    end
    to dispatch_loaded(vault, path, arguments, now, options)
        if length(arguments) is 0 then
            give back command_success(vault, usage(), no)
        end
        set dl_command to arguments[0]
        if dl_command is "help" or dl_command is "--help" or dl_command is "-h" then
            give back command_success(vault, usage(), no)
        end
        if dl_command is "version" or dl_command is "--version" then
            give back command_success(vault, APP_NAME + " " + APP_VERSION, no)
        end
        set dl_password to cli_password(options)
        if dl_password.ok is no then
            give back command_error(vault, dl_password.message)
        end
        if dl_command is "check" or dl_command is "verify" then
            if length(arguments) > 1 then
                give back command_error(vault, "check takes no arguments")
            end
            set dl_checked to check_vault(vault, dl_password.value)
            if dl_checked.ok is no then
                give back command_error(vault, dl_checked.error)
            end
            give back command_success(vault, "Vault is valid.", no)
        end
        if dl_command is "add" then
            set dl_added_args to parse_add_args(arguments, options)
            if dl_added_args.ok is no then
                give back command_error(vault, dl_added_args.message)
            end
            set dl_added to vault_add(vault, dl_password.value, dl_added_args.entry)
            if dl_added.ok is no then
                give back command_error(vault, dl_added.error)
            end
            set dl_output to "Added entry: " + sanitize_text(dl_added_args.entry.name)
            if options.json is yes then
                set dl_output to json.stringify({ok: yes, name: dl_added_args.entry.name, entries: length(dl_added.vault.entries)})
            end
            give back command_success(dl_added.vault, dl_output, yes)
        end
        if dl_command is "get" or dl_command is "show" then
            if length(arguments) > 2 then
                give back command_error(vault, "get takes one entry name")
            end
            set dl_get_name to require_argument(arguments, 1, "entry name")
            if dl_get_name.ok is no then
                give back command_error(vault, dl_get_name.message)
            end
            set dl_got to vault_get(vault, dl_password.value, dl_get_name.value)
            if dl_got.ok is no then
                give back command_error(vault, dl_got.error)
            end
            if options.json is yes then
                give back command_success(vault, json.stringify(dl_got.entry), no)
            end
            give back command_success(vault, format_entry(dl_got.entry), no)
        end
        if dl_command is "list" or dl_command is "ls" then
            if length(arguments) > 1 then
                give back command_error(vault, "list takes no arguments")
            end
            set dl_listed to vault_list(vault, dl_password.value)
            if dl_listed.ok is no then
                give back command_error(vault, dl_listed.error)
            end
            if options.json is yes then
                give back command_success(vault, json.stringify(dl_listed.entries), no)
            end
            give back command_success(vault, join(entry_names(dl_listed.entries), "\n"), no)
        end
        if dl_command is "remove" or dl_command is "rm" then
            if length(arguments) > 2 then
                give back command_error(vault, "remove takes one entry name")
            end
            set dl_remove_name to require_argument(arguments, 1, "entry name")
            if dl_remove_name.ok is no then
                give back command_error(vault, dl_remove_name.message)
            end
            set dl_removed to vault_remove(vault, dl_password.value, dl_remove_name.value)
            if dl_removed.ok is no then
                give back command_error(vault, dl_removed.error)
            end
            set dl_output to "Removed entry: " + sanitize_text(dl_remove_name.value)
            if options.json is yes then
                set dl_output to json.stringify({ok: yes, name: dl_remove_name.value, entries: length(dl_removed.vault.entries)})
            end
            give back command_success(dl_removed.vault, dl_output, yes)
        end
        if dl_command is "rename" or dl_command is "mv" then
            if length(arguments) is not 3 then
                give back command_error(vault, "rename needs an old and a new entry name")
            end
            set dl_renamed to vault_rename(vault, dl_password.value, arguments[1], arguments[2])
            if dl_renamed.ok is no then
                give back command_error(vault, dl_renamed.error)
            end
            set dl_output to "Renamed entry: " + sanitize_text(arguments[1]) + " -> " + sanitize_text(arguments[2])
            if options.json is yes then
                set dl_output to json.stringify({ok: yes, old: arguments[1], new: arguments[2]})
            end
            give back command_success(dl_renamed.vault, dl_output, yes)
        end
        if dl_command is "update" or dl_command is "edit" then
            set dl_update_args to parse_update_args(arguments, options)
            if dl_update_args.ok is no then
                give back command_error(vault, dl_update_args.message)
            end
            set dl_updated to vault_update(vault, dl_password.value, dl_update_args.name, dl_update_args.fields)
            if dl_updated.ok is no then
                give back command_error(vault, dl_updated.error)
            end
            set dl_output to "Updated entry: " + sanitize_text(dl_update_args.name)
            if options.json is yes then
                set dl_output to json.stringify(dl_updated.entry)
            end
            give back command_success(dl_updated.vault, dl_output, yes)
        end
        if dl_command is "passwd" or dl_command is "change-password" then
            if length(arguments) > 3 then
                give back command_error(vault, "too many arguments for passwd")
            end
            set dl_old_password to options.password
            if dl_old_password is nothing then
                if length(arguments) > 1 then
                    set dl_old_password to arguments[1]
                end
            end
            set dl_new_password to options.new_password
            if dl_new_password is nothing then
                if options.password is not nothing then
                    if length(arguments) > 1 then
                        set dl_new_password to arguments[1]
                    end
                else if length(arguments) > 2 then
                    set dl_new_password to arguments[2]
                end
            end
            if dl_new_password is nothing then
                give back command_error(vault, "new master password is required (use --new-password)")
            end
            if not is_text(dl_new_password) or trim(dl_new_password) is "" then
                give back command_error(vault, "new master password must not be empty")
            end
            set dl_changed to vault_change_password(vault, dl_old_password, dl_new_password)
            if dl_changed.ok is no then
                give back command_error(vault, dl_changed.error)
            end
            if options.json is yes then
                give back command_success(dl_changed.vault, json.stringify({ok: yes, changed: yes}), yes)
            end
            give back command_success(dl_changed.vault, "Master password changed.", yes)
        end
        if dl_command is "stats" then
            if length(arguments) > 1 then
                give back command_error(vault, "stats takes no arguments")
            end
            set dl_stats to vault_stats(vault, dl_password.value)
            if dl_stats.ok is no then
                give back command_error(vault, dl_stats.error)
            end
            if options.json is yes then
                give back command_success(vault, json.stringify({count: dl_stats.count}), no)
            end
            give back command_success(vault, "Entries: " + to_text(dl_stats.count), no)
        end
        if dl_command is "export" then
            if length(arguments) > 1 then
                give back command_error(vault, "export takes no arguments")
            end
            set dl_exported to vault_export(vault, dl_password.value)
            if dl_exported.ok is no then
                give back command_error(vault, dl_exported.error)
            end
            give back command_success(vault, json.stringify(dl_exported.entries), no)
        end
        give back command_error(vault, "unknown command: " + dl_command + "\n\n" + usage())
    end
    to default_cli_options()
        give back {file: nothing, password: nothing, new_password: nothing, json: no, quiet: no, lock: yes, dry_run: no, force: no, literal: no, iterations: nothing, seed: nothing, length: nothing, notes: nothing, username: nothing, secret: nothing, lowercase: yes, uppercase: yes, digits: yes, symbols: yes}
    end
    to parse_cli_options(arguments)
        set pco_options to default_cli_options()
        set pco_rest to []
        set pco_index to 0
        while pco_index < length(arguments)
            set pco_token to arguments[pco_index]
            if pco_token is "--file" or pco_token is "-f" then
                if pco_index + 1 >= length(arguments) then
                    give back {ok: no, options: pco_options, args: pco_rest, message: "--file needs a path."}
                end
                set pco_options.file to arguments[pco_index + 1]
                set pco_index to pco_index + 2
            else if starts_with(pco_token, "--file=") then
                set pco_options.file to text.slice(pco_token, 7, length(pco_token) - 7)
                set pco_index to pco_index + 1
            else if pco_token is "--password" or pco_token is "-p" then
                if pco_index + 1 >= length(arguments) then
                    give back {ok: no, options: pco_options, args: pco_rest, message: "--password needs a value."}
                end
                set pco_options.password to arguments[pco_index + 1]
                set pco_index to pco_index + 2
            else if starts_with(pco_token, "--password=") then
                set pco_options.password to text.slice(pco_token, 11, length(pco_token) - 11)
                set pco_index to pco_index + 1
            else if pco_token is "--new-password" or pco_token is "--new" then
                if pco_index + 1 >= length(arguments) then
                    give back {ok: no, options: pco_options, args: pco_rest, message: "--new-password needs a value."}
                end
                set pco_options.new_password to arguments[pco_index + 1]
                set pco_index to pco_index + 2
            else if starts_with(pco_token, "--new-password=") then
                set pco_options.new_password to text.slice(pco_token, 15, length(pco_token) - 15)
                set pco_index to pco_index + 1
            else if pco_token is "--iterations" then
                if pco_index + 1 >= length(arguments) then
                    give back {ok: no, options: pco_options, args: pco_rest, message: "--iterations needs a value."}
                end
                set pco_iterations to parse_integer_range(arguments[pco_index + 1], 1, MAX_ITERATIONS)
                if pco_iterations.ok is no then
                    give back {ok: no, options: pco_options, args: pco_rest, message: "--iterations must be a whole number from 1 to " + to_text(MAX_ITERATIONS)}
                end
                set pco_options.iterations to pco_iterations.value
                set pco_index to pco_index + 2
            else if starts_with(pco_token, "--iterations=") then
                set pco_iterations to parse_integer_range(text.slice(pco_token, 13, length(pco_token) - 13), 1, MAX_ITERATIONS)
                if pco_iterations.ok is no then
                    give back {ok: no, options: pco_options, args: pco_rest, message: "--iterations must be a whole number from 1 to " + to_text(MAX_ITERATIONS)}
                end
                set pco_options.iterations to pco_iterations.value
                set pco_index to pco_index + 1
            else if pco_token is "--seed" then
                if pco_index + 1 >= length(arguments) then
                    give back {ok: no, options: pco_options, args: pco_rest, message: "--seed needs a value."}
                end
                set pco_seed to parse_integer_range(arguments[pco_index + 1], - MAX_INTEGER, MAX_INTEGER)
                if pco_seed.ok is no then
                    give back {ok: no, options: pco_options, args: pco_rest, message: "--seed must be a whole number"}
                end
                set pco_options.seed to pco_seed.value
                set pco_index to pco_index + 2
            else if starts_with(pco_token, "--seed=") then
                set pco_seed to parse_integer_range(text.slice(pco_token, 7, length(pco_token) - 7), - MAX_INTEGER, MAX_INTEGER)
                if pco_seed.ok is no then
                    give back {ok: no, options: pco_options, args: pco_rest, message: "--seed must be a whole number"}
                end
                set pco_options.seed to pco_seed.value
                set pco_index to pco_index + 1
            else if pco_token is "--length" or pco_token is "-l" then
                if pco_index + 1 >= length(arguments) then
                    give back {ok: no, options: pco_options, args: pco_rest, message: "--length needs a value."}
                end
                set pco_length to parse_integer_range(arguments[pco_index + 1], 0, MAX_PASSWORD_LENGTH)
                if pco_length.ok is no then
                    give back {ok: no, options: pco_options, args: pco_rest, message: "--length must be a whole number from 0 to " + to_text(MAX_PASSWORD_LENGTH)}
                end
                set pco_options.length to pco_length.value
                set pco_index to pco_index + 2
            else if starts_with(pco_token, "--length=") then
                set pco_length to parse_integer_range(text.slice(pco_token, 9, length(pco_token) - 9), 0, MAX_PASSWORD_LENGTH)
                if pco_length.ok is no then
                    give back {ok: no, options: pco_options, args: pco_rest, message: "--length must be a whole number from 0 to " + to_text(MAX_PASSWORD_LENGTH)}
                end
                set pco_options.length to pco_length.value
                set pco_index to pco_index + 1
            else if pco_token is "--notes" then
                if pco_index + 1 >= length(arguments) then
                    give back {ok: no, options: pco_options, args: pco_rest, message: "--notes needs a value."}
                end
                set pco_options.notes to arguments[pco_index + 1]
                set pco_index to pco_index + 2
            else if starts_with(pco_token, "--notes=") then
                set pco_options.notes to text.slice(pco_token, 8, length(pco_token) - 8)
                set pco_index to pco_index + 1
            else if pco_token is "--username" or pco_token is "-u" then
                if pco_index + 1 >= length(arguments) then
                    give back {ok: no, options: pco_options, args: pco_rest, message: "--username needs a value."}
                end
                set pco_options.username to arguments[pco_index + 1]
                set pco_index to pco_index + 2
            else if starts_with(pco_token, "--username=") then
                set pco_options.username to text.slice(pco_token, 11, length(pco_token) - 11)
                set pco_index to pco_index + 1
            else if pco_token is "--secret" or pco_token is "--entry-password" then
                if pco_index + 1 >= length(arguments) then
                    give back {ok: no, options: pco_options, args: pco_rest, message: "--secret needs a value."}
                end
                set pco_options.secret to arguments[pco_index + 1]
                set pco_index to pco_index + 2
            else if starts_with(pco_token, "--secret=") then
                set pco_options.secret to text.slice(pco_token, 9, length(pco_token) - 9)
                set pco_index to pco_index + 1
            else if pco_token is "--json" then
                set pco_options.json to yes
                set pco_index to pco_index + 1
            else if pco_token is "--quiet" or pco_token is "-q" then
                set pco_options.quiet to yes
                set pco_index to pco_index + 1
            else if pco_token is "--no-lock" then
                set pco_options.lock to no
                set pco_index to pco_index + 1
            else if pco_token is "--dry-run" then
                set pco_options.dry_run to yes
                set pco_index to pco_index + 1
            else if pco_token is "--force" then
                set pco_options.force to yes
                set pco_index to pco_index + 1
            else if pco_token is "--no-lowercase" then
                set pco_options.lowercase to no
                set pco_index to pco_index + 1
            else if pco_token is "--no-uppercase" then
                set pco_options.uppercase to no
                set pco_index to pco_index + 1
            else if pco_token is "--no-digits" then
                set pco_options.digits to no
                set pco_index to pco_index + 1
            else if pco_token is "--no-symbols" then
                set pco_options.symbols to no
                set pco_index to pco_index + 1
            else if pco_token is "--" then
                set pco_options.literal to yes
                set pco_rest to chain(pco_rest, skip(arguments, pco_index + 1))
                set pco_index to length(arguments)
            else
                set pco_rest to push(pco_rest, pco_token)
                set pco_index to pco_index + 1
            end
        end
        give back {ok: yes, options: pco_options, args: pco_rest, message: ""}
    end
    to run_command_locked(path, arguments, now, options)
        set rcl_command to "help"
        if length(arguments) > 0 then
            set rcl_command to arguments[0]
        end
        if rcl_command is "help" or rcl_command is "--help" or rcl_command is "-h" then
            give back command_success(nothing, usage(), no)
        end
        if rcl_command is "version" or rcl_command is "--version" then
            give back command_success(nothing, APP_NAME + " " + APP_VERSION, no)
        end
        if rcl_command is "generate" then
            give back handle_generate(arguments, options)
        end
        if rcl_command is "init" then
            give back handle_init(path, arguments, options)
        end
        if rcl_command is "backup" then
            give back handle_backup(path, arguments, options)
        end
        if rcl_command is "recover" then
            give back handle_recover(path, arguments, options)
        end
        set rcl_loaded to load_vault_with_recovery(path)
        if rcl_loaded.ok is no then
            set rcl_message to rcl_loaded.message
            if rcl_loaded.quarantine is not "" then
                set rcl_message to rcl_message + " (corrupt vault saved to " + rcl_loaded.quarantine + ")"
            end
            give back {ok: no, vault: nothing, output: "", changed: no, warnings: [], message: rcl_message}
        end
        set rcl_warnings to []
        if rcl_loaded.recovered is yes then
            set rcl_warning to "Recovered from a corrupt vault using " + rcl_loaded.backup + "."
            if rcl_loaded.quarantine is not "" then
                set rcl_warning to rcl_warning + " Corrupt vault saved to " + rcl_loaded.quarantine + "."
            end
            set rcl_warnings to push(rcl_warnings, rcl_warning)
        end
        set rcl_result to dispatch_loaded(rcl_loaded.vault, path, arguments, now, options)
        if rcl_result.ok is yes and rcl_result.changed is yes and options.dry_run is no then
            set rcl_saved to save_vault_with_backup(rcl_result.vault, path)
            if rcl_saved.ok is no then
                give back {ok: no, vault: rcl_result.vault, output: rcl_result.output, changed: yes, warnings: rcl_warnings, message: rcl_saved.error}
            end
        end
        set rcl_result.warnings to chain(rcl_warnings, rcl_result.warnings)
        give back rcl_result
    end
    to run_command_with_options(path, arguments, now, options)
        if is_blank_text(path) then
            give back {ok: no, vault: nothing, output: "", changed: no, warnings: [], message: "no vault path given"}
        end
        set rcw_lock_path to default_lock_path(path)
        set rcw_pid to current_pid()
        set rcw_use_lock to options.lock
        set rcw_command to ""
        if length(arguments) > 0 then
            set rcw_command to arguments[0]
        end
        if rcw_command is "help" or rcw_command is "--help" or rcw_command is "-h" then
            set rcw_use_lock to no
        end
        if rcw_command is "version" or rcw_command is "--version" then
            set rcw_use_lock to no
        end
        if rcw_command is "generate" then
            set rcw_use_lock to no
        end
        if rcw_use_lock is yes then
            set rcw_acquired to acquire_lock(rcw_lock_path, rcw_pid, new_session(rcw_pid), "/proc")
            if rcw_acquired.ok is no then
                give back {ok: no, vault: nothing, output: "", changed: no, warnings: [], message: rcw_acquired.message}
            end
        end
        set rcw_result to nothing
        try
            set rcw_result to run_command_locked(path, arguments, now, options)
        catch error of Error problem
            if rcw_use_lock is yes then
                release_lock(rcw_lock_path, rcw_pid)
            end
            give back {ok: no, vault: nothing, output: "", changed: no, warnings: [], message: "command failed: " + to_text(problem.message)}
        end
        if rcw_use_lock is yes then
            set rcw_released to release_lock(rcw_lock_path, rcw_pid)
            if rcw_released.ok is no then
                set rcw_result.warnings to push(rcw_result.warnings, rcw_released.message)
            end
        end
        give back rcw_result
    end
    to run_command(path, arguments, now)
        set rc_parsed to parse_cli_options(arguments)
        if rc_parsed.ok is no then
            give back {ok: no, vault: nothing, output: "", changed: no, warnings: [], message: rc_parsed.message}
        end
        set rc_path to path
        if rc_parsed.options.file is not nothing then
            set rc_path to rc_parsed.options.file
        end
        give back run_command_with_options(rc_path, rc_parsed.args, now, rc_parsed.options)
    end
    to main(arguments)
        set mn_parsed to parse_cli_options(arguments)
        if mn_parsed.ok is no then
            console.error("Error: " + mn_parsed.message)
            give back nothing
        end
        set mn_path to DEFAULT_VAULT_PATH
        if mn_parsed.options.file is not nothing then
            set mn_path to mn_parsed.options.file
        end
        set mn_result to run_command_with_options(mn_path, mn_parsed.args, time.now().seconds, mn_parsed.options)
        if mn_result.ok is yes then
            if mn_result.output is not "" and mn_parsed.options.quiet is no then
                say mn_result.output
            end
            if mn_parsed.options.quiet is no then
                for each mn_warning in mn_result.warnings
                    console.error("Warning: " + mn_warning)
                end
            end
        else
            console.error("Error: " + mn_result.message)
            for each mn_warning in mn_result.warnings
                console.error("Warning: " + mn_warning)
            end
        end
        give back nothing
    end
    export all
end
PassManager.main(sys.argv())
