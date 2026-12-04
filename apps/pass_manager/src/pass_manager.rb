module PassManager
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
        set eq_i to 0
        while eq_i < length(eq_left)
            if eq_left[eq_i] is not eq_right[eq_i] then
                give back no
            end
            set eq_i to eq_i + 1
        end
        give back yes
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
    to hmac_bytes(hm_key, hm_message)
        set hm_k to hm_key
        if length(hm_k) > 64 then
            set hm_k to hex.decode(hash.sha256(hm_k))
        end
        while length(hm_k) < 64
            append("hm_k", 0)
        end
        set hm_ipad to []
        set hm_opad to []
        set hm_i to 0
        while hm_i < 64
            append("hm_ipad", xor_byte(hm_k[hm_i], 54))
            append("hm_opad", xor_byte(hm_k[hm_i], 92))
            set hm_i to hm_i + 1
        end
        set hm_inner to hex.decode(hash.sha256(chain(hm_ipad, hm_message)))
        give back hex.decode(hash.sha256(chain(hm_opad, hm_inner)))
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
    to fresh_nonce()
        set fn_raw to bytes.from_text(uuid.generate())
        give back byte_slice(fn_raw, 0, 16)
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
        set dk_block to chain(hex.decode(dk_salt_hex), [0, 0, 0, 1])
        set dk_u to hmac_bytes(dk_password_bytes, dk_block)
        set dk_result to dk_u
        set dk_rounds to floor(dk_iterations)
        if dk_rounds < 1 then
            set dk_rounds to 1
        end
        set dk_i to 1
        while dk_i < dk_rounds
            set dk_u to hmac_bytes(dk_password_bytes, dk_u)
            set dk_result to xor_bytes(dk_result, dk_u)
            set dk_i to dk_i + 1
        end
        give back hex.encode(dk_result)
    end
    to copy_vault(cv_vault)
        set cv_entries to []
        for each cv_entry in cv_vault.entries
            append("cv_entries", cv_entry)
        end
        give back {version: cv_vault.version, salt: cv_vault.salt, iterations: cv_vault.iterations, check: cv_vault.check, entries: cv_entries}
    end
    to new_vault_with_salt(nv_password, nv_salt_hex, nv_iterations)
        set nv_key to derive_key(nv_password, nv_salt_hex, nv_iterations)
        set nv_check to seal_with_nonce(nv_key, "pass_manager:vault:v1", "00112233445566778899aabbccddeeff")
        give back {version: 1, salt: nv_salt_hex, iterations: nv_iterations, check: nv_check, entries: []}
    end
    to new_vault(nw_password)
        give back new_vault_with_salt(nw_password, hex.encode(fresh_nonce()), 128)
    end
    to check_vault(ck_vault, ck_password)
        set ck_key to derive_key(ck_password, ck_vault.salt, ck_vault.iterations)
        set ck_opened to open(ck_key, ck_vault.check)
        if ck_opened.ok is no then
            give back {ok: no, error: "wrong master password or corrupted vault"}
        end
        if ck_opened.value is not "pass_manager:vault:v1" then
            give back {ok: no, error: "vault check failed"}
        end
        give back {ok: yes, key: ck_key}
    end
    to vault_has(vh_vault, vh_name)
        for each vh_entry in vh_vault.entries
            if vh_entry.label is vh_name then
                give back yes
            end
        end
        give back no
    end
    to vault_add(va_vault, va_password, va_entry)
        set va_checked to check_vault(va_vault, va_password)
        if va_checked.ok is no then
            give back va_checked
        end
        if vault_has(va_vault, va_entry.name) then
            give back {ok: no, error: "entry already exists: " + va_entry.name}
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
                    give back {ok: no, error: "entry is corrupted: " + vg_name}
                end
                give back {ok: yes, entry: json.parse(vg_opened.value)}
            end
        end
        give back {ok: no, error: "entry not found: " + vg_name}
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
            give back {ok: no, error: "entry not found: " + vr_name}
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
                give back {ok: no, error: "entry is corrupted: " + vl_item.label}
            end
            append("vl_entries", json.parse(vl_opened.value))
        end
        give back {ok: yes, entries: sort(vl_entries, "name")}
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
                give back {ok: no, error: "entry is corrupted: " + vp_item.label}
            end
            append("vp_entries", {label: vp_item.label, blob: seal(vp_new_key, vp_opened.value)})
        end
        set vp_check to seal_with_nonce(vp_new_key, "pass_manager:vault:v1", "00112233445566778899aabbccddeeff")
        give back {ok: yes, vault: {version: 1, salt: vp_new_salt, iterations: vp_vault.iterations, check: vp_check, entries: vp_entries}}
    end
    to save_vault(sv_vault, sv_path)
        try
            files.write(sv_path, json.stringify(sv_vault))
            give back {ok: yes, path: sv_path}
        catch sv_error
            give back {ok: no, error: sv_error}
        end
    end
    to load_vault(lv_path)
        if files.exists(lv_path) is no then
            give back {ok: no, error: "vault not found: " + lv_path}
        end
        try
            give back {ok: yes, vault: json.parse(files.read(lv_path))}
        catch lv_error
            give back {ok: no, error: lv_error}
        end
    end
    to normalize_seed(ns_seed)
        set ns_value to floor(ns_seed)
        if ns_value < 1 then
            set ns_value to 1
        end
        if ns_value >= 2147483647 then
            set ns_value to ns_value % 2147483646 + 1
        end
        give back ns_value
    end
    to next_random(nr_state)
        set nr_value to nr_state * 48271 % 2147483647
        give back {value: nr_value, state: nr_value}
    end
    to random_index(ri_state, ri_bound)
        set ri_step to next_random(ri_state)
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
        set sh_copy to []
        for each sh_item in sh_items
            append("sh_copy", sh_item)
        end
        set sh_i to length(sh_copy) - 1
        while sh_i > 0
            set sh_step to random_index(sh_state, sh_i + 1)
            set sh_state to sh_step.state
            set sh_temporary to sh_copy[sh_i]
            set sh_copy to list_with(sh_copy, sh_i, sh_copy[sh_step.value])
            set sh_copy to list_with(sh_copy, sh_step.value, sh_temporary)
            set sh_i to sh_i - 1
        end
        give back {items: sh_copy, state: sh_state}
    end
    to generate_password_with_options(gp_length, gp_options, gp_seed)
        if gp_length < 0 then
            give back {ok: no, error: "length must not be negative"}
        end
        set gp_state to normalize_seed(gp_seed)
        if gp_length is 0 then
            give back {ok: yes, password: "", state: gp_state}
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
        set gp_required to length(gp_sets)
        if gp_required > gp_length then
            set gp_required to gp_length
        end
        set gp_i to 0
        while gp_i < gp_required
            set gp_set_chars to text_chars(gp_sets[gp_i])
            set gp_step to random_index(gp_state, length(gp_set_chars))
            append("gp_chars", gp_set_chars[gp_step.value])
            set gp_state to gp_step.state
            set gp_i to gp_i + 1
        end
        while length(gp_chars) < gp_length
            set gp_step to random_index(gp_state, length(gp_pool_chars))
            append("gp_chars", gp_pool_chars[gp_step.value])
            set gp_state to gp_step.state
        end
        set gp_shuffled to shuffle_list(gp_chars, gp_state)
        give back {ok: yes, password: join(gp_shuffled.items, ""), state: gp_shuffled.state}
    end
    to generate_password(gw_length, gw_seed)
        give back generate_password_with_options(gw_length, default_options(), gw_seed)
    end
    export all
end
