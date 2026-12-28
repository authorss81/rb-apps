import collections

module PassManager
    constant APP_NAME to "pass_manager"
    constant APP_VERSION to "0.3.0"
    constant VAULT_VERSION to 1
    constant DEFAULT_ITERATIONS to 4096
    constant DEFAULT_VAULT_PATH to ".pass_manager.vault.json"
    constant LOCK_SUFFIX to ".lock"
    constant LOCK_STALE_SECONDS to 300
    constant BACKUP_SUFFIX to ".bak"
    constant MAX_ITERATIONS to 4096
    constant MAX_INTEGER to 9007199254740991
    constant MAX_PASSWORD_LENGTH to 4096
    constant MAX_PASSWORD_STRENGTH_CHARS to 65536
    constant MAX_TOKEN_CHARS to 524288
    constant MIN_TOKEN_BYTES to 48
    constant MAX_ENTRIES to 10000
    constant MAX_IMPORT_ENTRIES to 10000
    constant MAX_LABEL_CHARS to 1024
    constant MAX_ENTRY_FIELD_CHARS to 65536
    constant MAX_MASTER_PASSWORD_CHARS to 4096
    constant MAX_VAULT_CHARS to 8388608
    constant MAX_SEAL_PLAINTEXT_CHARS to 393168
    constant MAX_VAULT_TOTAL_TOKEN_CHARS to 4194304
    constant MAX_SEARCH_CHARS to 4096
    constant MAX_PASSWORD_FILE_CHARS to 4098
    constant MAX_LOCK_CHARS to 65536
    constant MAX_LOCK_PID to 4194304
    constant MAX_SESSION_CHARS to 256
    constant MAX_JSON_DEPTH to 64
    constant MAX_JSON_NODES to 600000
    constant MAX_LOCK_JSON_DEPTH to 24
    constant MAX_LOCK_JSON_NODES to 4096
    constant MAX_ENTRY_JSON_DEPTH to 32
    constant MAX_ENTRY_JSON_NODES to 65536
    constant SYMBOL_CHARS to "!@#$%^&*()-_=+[]{};:,.<>?"
    constant AMBIGUOUS_CHARS to "0Oo1lI"
    constant WEAK_BITS to 60
    constant STRONG_BITS to 80
    to is_finite_number(value)
        if not is_number(value) then
            give back no
        end
        if value is not value then
            give back no
        end
        if value > MAX_INTEGER or value < - MAX_INTEGER then
            give back no
        end
        give back yes
    end
    to is_finite_integer(value)
        if is_finite_number(value) is no then
            give back no
        end
        give back floor(value) is value
    end
    to text_byte_length(value)
        if not is_text(value) then
            give back 0
        end
        give back length(bytes.from_text(value))
    end
    to text_too_long(value, maximum)
        if not is_text(value) then
            give back yes
        end
        if length(value) > maximum then
            give back yes
        end
        give back text_byte_length(value) > maximum
    end
    to clone_value(value)
        if is_record(value) or is_list(value) then
            try
                give back json.parse(json.stringify(value))
            catch error
                give back value
            end
        end
        give back value
    end
    to clone_vault_entry(entry)
        if not is_record(entry) then
            give back entry
        end
        give back {label: entry.label, blob: entry.blob}
    end
    to clone_vault_entries(entries)
        set cve_out to []
        if not is_list(entries) then
            give back cve_out
        end
        for each cve_entry in entries
            append("cve_out", clone_vault_entry(cve_entry))
        end
        give back cve_out
    end
    to valid_byte_value(vbv_value)
        if is_finite_integer(vbv_value) is no then
            give back no
        end
        if vbv_value < 0 or vbv_value > 255 then
            give back no
        end
        give back yes
    end
    to valid_byte_list(vbl_items)
        if not is_list(vbl_items) then
            give back no
        end
        try
            hex.encode(vbl_items)
        catch error
            give back no
        end
        give back yes
    end
    to json_within_budget(jb_text, jb_depth_limit, jb_nodes_limit)
        if not is_text(jb_text) then
            give back no
        end
        if is_finite_integer(jb_depth_limit) is no or is_finite_integer(jb_nodes_limit) is no then
            give back no
        end
        if jb_depth_limit <= 0 or jb_nodes_limit <= 0 then
            give back no
        end
        if length(jb_text) > jb_nodes_limit * 16 + 1024 then
            give back no
        end
        set jb_bytes to []
        try
            set jb_bytes to bytes.from_text(jb_text)
        catch error
            give back no
        end
        set jb_total to length(jb_bytes)
        set jb_i to 0
        set jb_depth to 0
        set jb_nodes to 0
        set jb_in_string to no
        set jb_escaped to no
        while jb_i < jb_total
            set jb_ch to jb_bytes[jb_i]
            if jb_in_string is yes then
                if jb_escaped is yes then
                    set jb_escaped to no
                else if jb_ch is 92 then
                    set jb_escaped to yes
                else if jb_ch is 34 then
                    set jb_in_string to no
                end
            else
                if jb_ch is 34 then
                    set jb_in_string to yes
                    set jb_nodes to jb_nodes + 1
                    if jb_nodes > jb_nodes_limit then
                        give back no
                    end
                else if jb_ch is 123 or jb_ch is 91 then
                    set jb_depth to jb_depth + 1
                    if jb_depth > jb_depth_limit then
                        give back no
                    end
                    set jb_nodes to jb_nodes + 1
                    if jb_nodes > jb_nodes_limit then
                        give back no
                    end
                else if jb_ch is 125 or jb_ch is 93 then
                    set jb_depth to jb_depth - 1
                    if jb_depth < 0 then
                        give back no
                    end
                else if jb_ch is 44 or jb_ch is 58 then
                    set jb_nodes to jb_nodes + 1
                    if jb_nodes > jb_nodes_limit then
                        give back no
                    end
                end
            end
            set jb_i to jb_i + 1
        end
        if jb_in_string is yes or jb_depth is not 0 then
            give back no
        end
        give back yes
    end
    to xor_byte(xb_a, xb_b)
        if valid_byte_value(xb_a) is no or valid_byte_value(xb_b) is no then
            give back -1
        end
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
        if not is_list(xs_left) or not is_list(xs_right) then
            give back {ok: no, bytes: [], error: "xor inputs must be byte lists"}
        end
        if length(xs_left) is not length(xs_right) then
            give back {ok: no, bytes: [], error: "xor inputs must have equal length"}
        end
        set xs_out to []
        set xs_i to 0
        while xs_i < length(xs_left)
            set xs_a to xs_left[xs_i]
            set xs_b to xs_right[xs_i]
            if is_finite_integer(xs_a) is no or is_finite_integer(xs_b) is no then
                give back {ok: no, bytes: [], error: "xor inputs must contain whole bytes"}
            end
            if xs_a < 0 or xs_a > 255 or xs_b < 0 or xs_b > 255 then
                give back {ok: no, bytes: [], error: "xor inputs must contain bytes from 0 to 255"}
            end
            append("xs_out", xor_byte(xs_a, xs_b))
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
    to control_sequence_length(csl_bytes, csl_index)
        if csl_index < 0 or csl_index >= length(csl_bytes) then
            give back 0
        end
        set csl_byte to csl_bytes[csl_index]
        if csl_byte < 32 or csl_byte is 127 then
            give back 1
        end
        if csl_byte is 194 and csl_index + 1 < length(csl_bytes) then
            set csl_next to csl_bytes[csl_index + 1]
            if csl_next >= 128 and csl_next <= 159 then
                give back 2
            end
            if csl_next is 173 then
                give back 2
            end
        end
        if csl_byte is 226 and csl_index + 2 < length(csl_bytes) then
            set csl_mid to csl_bytes[csl_index + 1]
            set csl_last to csl_bytes[csl_index + 2]
            if csl_mid is 128 then
                if csl_last is 139 or csl_last is 140 or csl_last is 141 or csl_last is 142 or csl_last is 143 or csl_last is 168 or csl_last is 169 then
                    give back 3
                end
                if csl_last >= 170 and csl_last <= 174 then
                    give back 3
                end
            end
            if csl_mid is 129 and csl_last >= 160 and csl_last <= 175 then
                give back 3
            end
        end
        if csl_byte is 239 and csl_index + 2 < length(csl_bytes) then
            if csl_bytes[csl_index + 1] is 187 and csl_bytes[csl_index + 2] is 191 then
                give back 3
            end
        end
        if csl_byte is 216 and csl_index + 1 < length(csl_bytes) then
            if csl_bytes[csl_index + 1] is 156 then
                give back 2
            end
            if csl_bytes[csl_index + 1] >= 128 and csl_bytes[csl_index + 1] <= 133 then
                give back 2
            end
        end
        if csl_byte is 225 and csl_index + 2 < length(csl_bytes) then
            if csl_bytes[csl_index + 1] is 160 and csl_bytes[csl_index + 2] >= 139 and csl_bytes[csl_index + 2] <= 142 then
                give back 3
            end
        end
        if csl_byte is 219 and csl_index + 1 < length(csl_bytes) then
            if csl_bytes[csl_index + 1] is 157 then
                give back 2
            end
        end
        if csl_byte is 220 and csl_index + 1 < length(csl_bytes) then
            if csl_bytes[csl_index + 1] is 143 then
                give back 2
            end
        end
        if csl_byte is 224 and csl_index + 2 < length(csl_bytes) then
            if csl_bytes[csl_index + 1] is 162 and csl_bytes[csl_index + 2] >= 144 and csl_bytes[csl_index + 2] <= 145 then
                give back 3
            end
            if csl_bytes[csl_index + 1] is 163 and csl_bytes[csl_index + 2] is 162 then
                give back 3
            end
        end
        if csl_byte is 226 and csl_index + 2 < length(csl_bytes) then
            if csl_bytes[csl_index + 1] is 128 and csl_bytes[csl_index + 2] >= 168 and csl_bytes[csl_index + 2] <= 169 then
                give back 3
            end
            if csl_bytes[csl_index + 1] is 129 and csl_bytes[csl_index + 2] >= 160 and csl_bytes[csl_index + 2] <= 169 then
                give back 3
            end
        end
        if csl_byte is 239 and csl_index + 2 < length(csl_bytes) then
            if csl_bytes[csl_index + 1] is 187 and csl_bytes[csl_index + 2] is 191 then
                give back 3
            end
            if csl_bytes[csl_index + 1] is 191 and csl_bytes[csl_index + 2] >= 185 and csl_bytes[csl_index + 2] <= 187 then
                give back 3
            end
        end
        give back 0
    end
    to char_has_control(ch_value)
        if not is_text(ch_value) then
            give back no
        end
        set ch_bytes to bytes.from_text(ch_value)
        set ch_index to 0
        while ch_index < length(ch_bytes)
            if control_sequence_length(ch_bytes, ch_index) is not 0 then
                give back yes
            end
            set ch_index to ch_index + 1
        end
        give back no
    end
    to has_control_text(value)
        if not is_text(value) then
            give back no
        end
        set hc_bytes to bytes.from_text(value)
        set hc_index to 0
        while hc_index < length(hc_bytes)
            if control_sequence_length(hc_bytes, hc_index) is not 0 then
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
        set st_bytes to bytes.from_text(value)
        set st_out to []
        set st_index to 0
        while st_index < length(st_bytes)
            set st_skip to control_sequence_length(st_bytes, st_index)
            if st_skip is 0 then
                append("st_out", st_bytes[st_index])
                set st_index to st_index + 1
            else
                append("st_out", 63)
                set st_index to st_index + st_skip
            end
        end
        give back bytes.text(st_out)
    end
    to sanitize_display_text(value)
        if not is_text(value) then
            give back to_text(value)
        end
        set sdt_bytes to bytes.from_text(value)
        set sdt_out to []
        set sdt_index to 0
        while sdt_index < length(sdt_bytes)
            set sdt_skip to control_sequence_length(sdt_bytes, sdt_index)
            if sdt_skip is 0 then
                append("sdt_out", sdt_bytes[sdt_index])
                set sdt_index to sdt_index + 1
            else
                append("sdt_out", 63)
                set sdt_index to sdt_index + sdt_skip
            end
        end
        give back bytes.text(sdt_out)
    end
    to sanitize_multiline_text(value)
        if not is_text(value) then
            give back to_text(value)
        end
        set smt_lines to []
        for each smt_line in text.split(value, "\n")
            append("smt_lines", sanitize_display_text(smt_line))
        end
        give back join(smt_lines, "\n")
    end
    to is_base64_byte(ibb)
        if ibb >= 65 and ibb <= 90 then
            give back yes
        end
        if ibb >= 97 and ibb <= 122 then
            give back yes
        end
        if ibb >= 48 and ibb <= 57 then
            give back yes
        end
        if ibb is 43 or ibb is 47 then
            give back yes
        end
        give back no
    end
    to is_base64_text(value)
        if not is_text(value) then
            give back no
        end
        if value is not trim(value) then
            give back no
        end
        set ib_clean to value
        set ib_bytes to bytes.from_text(ib_clean)
        set ib_length to length(ib_bytes)
        if ib_length is 0 then
            give back no
        end
        if ib_length % 4 is not 0 then
            give back no
        end
        set ib_padding to 0
        set ib_index to 0
        while ib_index < ib_length
            set ib_char to ib_bytes[ib_index]
            if ib_char is 61 then
                set ib_padding to ib_padding + 1
                if ib_padding > 2 then
                    give back no
                end
                if ib_index < ib_length - 2 then
                    give back no
                end
            else
                if ib_padding > 0 then
                    give back no
                end
                if is_base64_byte(ib_char) is no then
                    give back no
                end
            end
            set ib_index to ib_index + 1
        end
        give back yes
    end
    to token_status(value, minimum, maximum)
        if is_finite_integer(minimum) is no or is_finite_integer(maximum) is no then
            give back {ok: no, bytes: [], error: "token limit is invalid"}
        end
        if minimum < 0 or maximum < 0 or maximum < minimum then
            give back {ok: no, bytes: [], error: "token limit is invalid"}
        end
        if not is_text(value) then
            give back {ok: no, bytes: [], error: "token must be text"}
        end
        if length(value) > maximum then
            give back {ok: no, bytes: [], error: "token is too large"}
        end
        set ts_clean to trim(value)
        if ts_clean is not value then
            give back {ok: no, bytes: [], error: "token is not canonical base64"}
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
        if base64.encode(ts_bytes) is not ts_clean then
            give back {ok: no, bytes: [], error: "token is not canonical base64"}
        end
        if length(ts_bytes) < minimum then
            give back {ok: no, bytes: [], error: "token is too short"}
        end
        give back {ok: yes, bytes: ts_bytes, error: ""}
    end
    to hmac_pads(hp_key)
        if valid_byte_list(hp_key) is no then
            give back {ok: no, ipad: [], opad: [], error: "key must be a byte list"}
        end
        set hp_k to []
        if length(hp_key) > 64 then
            set hp_k to hex.decode(hash.sha256(hp_key))
        else
            set hp_copy_i to 0
            while hp_copy_i < length(hp_key)
                append("hp_k", hp_key[hp_copy_i])
                set hp_copy_i to hp_copy_i + 1
            end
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
        give back {ok: yes, ipad: hp_ipad, opad: hp_opad, error: ""}
    end
    to hmac_prepared(hp_pads, hp_message)
        if not is_record(hp_pads) then
            give back []
        end
        if not is_list(hp_pads.ipad) or not is_list(hp_pads.opad) then
            give back []
        end
        if valid_byte_list(hp_pads.ipad) is no or valid_byte_list(hp_pads.opad) is no then
            give back []
        end
        if valid_byte_list(hp_message) is no then
            give back []
        end
        set hp_inner to hex.decode(hash.sha256(chain(hp_pads.ipad, hp_message)))
        give back hex.decode(hash.sha256(chain(hp_pads.opad, hp_inner)))
    end
    to hmac_bytes(hm_key, hm_message)
        set hm_pads to hmac_pads(hm_key)
        if hm_pads.ok is no then
            give back []
        end
        give back hmac_prepared(hm_pads, hm_message)
    end
    to hmac_hex(hh_key, hh_message)
        set hh_bytes to hmac_bytes(hh_key, hh_message)
        if length(hh_bytes) is not 32 then
            give back ""
        end
        give back hex.encode(hh_bytes)
    end
    to hmac_text(ht_key, ht_message)
        give back hmac_hex(bytes.from_text(ht_key), bytes.from_text(ht_message))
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
        give back "hmac-sha256:" + hmac_hex(bytes.from_text(check), bytes.from_text(vi_body))
    end
    to vault_integrity_value_gen(version, salt, iterations, check, generation, entries)
        set vig_body to json.stringify({version: version, salt: salt, iterations: iterations, check: check, generation: generation, entries: canonical_entries(entries)})
        give back "hmac-sha256:" + hmac_hex(bytes.from_text(check), bytes.from_text(vig_body))
    end
    to vault_mac_body(vault)
        if not is_record(vault) then
            give back ""
        end
        set vmb_body to {version: vault.version, salt: vault.salt, iterations: vault.iterations, check: vault.check}
        if "generation" is in keys(vault) then
            set vmb_body.generation to vault.generation
        end
        set vmb_body.entries to canonical_entries(vault.entries)
        set vmb_body.integrity to vault.integrity
        give back json.stringify(vmb_body)
    end
    to vault_mac_value(vault, key_hex)
        if not is_record(vault) then
            give back ""
        end
        if not is_text(key_hex) or length(key_hex) is not 64 or is_hex_text(key_hex) is no then
            give back ""
        end
        set vmv_key to hex.decode(key_hex)
        set vmv_body to vault_mac_body(vault)
        if vmv_body is "" then
            give back ""
        end
        give back "hmac-sha256:" + hmac_hex(vmv_key, bytes.from_text(vmv_body))
    end
    to vault_with_mac(vault, key_hex)
        set vwm_out to clone_value(vault)
        set vwm_mac to vault_mac_value(vwm_out, key_hex)
        if vwm_mac is "" then
            give back vwm_out
        end
        set vwm_out.mac to vwm_mac
        give back vwm_out
    end
    to vault_generation_of(vault)
        if is_record(vault) is no then
            give back 0
        end
        if "generation" is in keys(vault) is no then
            give back 0
        end
        if is_finite_integer(vault.generation) is no or vault.generation < 0 then
            give back 0
        end
        give back vault.generation
    end
    to entry_unknown_field(entry)
        if not is_record(entry) then
            give back ""
        end
        for each euf_key in keys(entry)
            if euf_key is not "name" and euf_key is not "username" and euf_key is not "password" and euf_key is not "notes" and euf_key is not "url" then
                give back to_text(euf_key)
            end
        end
        give back ""
    end
    to entry_shape_error(entry)
        if not is_record(entry) then
            give back "entry must be an object"
        end
        set es_unknown to entry_unknown_field(entry)
        if es_unknown is not "" then
            give back "entry contains an unknown field: " + sanitize_text(es_unknown)
        end
        if not is_text(entry.name) then
            give back "entry name is required"
        end
        if trim(entry.name) is "" then
            give back "entry name is required"
        end
        if text_too_long(entry.name, MAX_LABEL_CHARS) is yes then
            give back "entry name is too long"
        end
        if has_control_text(entry.name) is yes then
            give back "entry name must not contain control characters"
        end
        if "username" is in keys(entry) then
            if not is_text(entry.username) then
                give back "entry username must be text"
            end
            if text_too_long(entry.username, MAX_ENTRY_FIELD_CHARS) is yes then
                give back "entry username is too long"
            end
            if has_control_text(entry.username) is yes then
                give back "entry username must not contain control characters"
            end
        end
        if "password" is in keys(entry) then
            if not is_text(entry.password) then
                give back "entry password must be text"
            end
            if text_too_long(entry.password, MAX_ENTRY_FIELD_CHARS) is yes then
                give back "entry password is too long"
            end
            if has_control_text(entry.password) is yes then
                give back "entry password must not contain control characters"
            end
        end
        if "notes" is in keys(entry) then
            if not is_text(entry.notes) then
                give back "entry notes must be text"
            end
            if text_too_long(entry.notes, MAX_ENTRY_FIELD_CHARS) is yes then
                give back "entry notes is too long"
            end
            if has_control_text(entry.notes) is yes then
                give back "entry notes must not contain control characters"
            end
        end
        if "url" is in keys(entry) then
            if not is_text(entry.url) then
                give back "entry url must be text"
            end
            if text_too_long(entry.url, MAX_ENTRY_FIELD_CHARS) is yes then
                give back "entry url is too long"
            end
            if has_control_text(entry.url) is yes then
                give back "entry url must not contain control characters"
            end
        end
        give back ""
    end
    to vault_shape(raw)
        if not is_record(raw) then
            give back {ok: no, kind: "schema", error: "vault must be a JSON object", vault: nothing}
        end
        for each vs_unknown_key in keys(raw)
            if vs_unknown_key is not "version" and vs_unknown_key is not "salt" and vs_unknown_key is not "iterations" and vs_unknown_key is not "check" and vs_unknown_key is not "entries" and vs_unknown_key is not "integrity" then
                give back {ok: no, kind: "schema", error: "vault contains an unknown field: " + sanitize_text(to_text(vs_unknown_key)), vault: nothing}
            end
        end
        if not is_number(raw.version) then
            give back {ok: no, kind: "schema", error: "vault version is required", vault: nothing}
        end
        if is_finite_integer(raw.version) is no then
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
        if is_finite_integer(raw.iterations) is no then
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
        if length(raw.check) > MAX_VAULT_TOTAL_TOKEN_CHARS then
            give back {ok: no, kind: "schema", error: "vault exceeds aggregate token size limit", vault: nothing}
        end
        set vs_token_chars to length(raw.check)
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
        set vs_preflight_chars to length(raw.check)
        for each vs_preflight_entry in raw.entries
            if is_record(vs_preflight_entry) then
                if is_text(vs_preflight_entry.label) then
                    set vs_preflight_chars to vs_preflight_chars + text_byte_length(vs_preflight_entry.label)
                end
                if is_text(vs_preflight_entry.blob) then
                    set vs_preflight_chars to vs_preflight_chars + length(vs_preflight_entry.blob)
                end
            end
            set vs_preflight_chars to vs_preflight_chars + 64
            if vs_preflight_chars > MAX_VAULT_TOTAL_TOKEN_CHARS then
                give back {ok: no, kind: "schema", error: "vault exceeds aggregate token size limit", vault: nothing}
            end
        end
        set vs_labels to []
        set vs_entries to []
        set vs_index to 0
        for each vs_entry in raw.entries
            if not is_record(vs_entry) then
                give back {ok: no, kind: "schema", error: "entry " + to_text(vs_index) + ": entry must be an object", vault: nothing}
            end
            for each vs_entry_key in keys(vs_entry)
                if vs_entry_key is not "label" and vs_entry_key is not "blob" then
                    give back {ok: no, kind: "schema", error: "entry " + to_text(vs_index) + ": unknown field " + sanitize_text(to_text(vs_entry_key)), vault: nothing}
                end
            end
            if not is_text(vs_entry.label) then
                give back {ok: no, kind: "schema", error: "entry " + to_text(vs_index) + ": label is required", vault: nothing}
            end
            if trim(vs_entry.label) is "" then
                give back {ok: no, kind: "schema", error: "entry " + to_text(vs_index) + ": label is required", vault: nothing}
            end
            if text_too_long(vs_entry.label, MAX_LABEL_CHARS) is yes then
                give back {ok: no, kind: "schema", error: "entry " + to_text(vs_index) + ": label is too long", vault: nothing}
            end
            if has_control_text(vs_entry.label) is yes then
                give back {ok: no, kind: "schema", error: "entry " + to_text(vs_index) + ": label must not contain control characters", vault: nothing}
            end
            if not is_text(vs_entry.blob) then
                give back {ok: no, kind: "schema", error: "entry " + to_text(vs_index) + ": blob is required", vault: nothing}
            end
            if trim(vs_entry.blob) is "" then
                give back {ok: no, kind: "schema", error: "entry " + to_text(vs_index) + ": blob is required", vault: nothing}
            end
            if length(vs_entry.blob) > MAX_TOKEN_CHARS then
                give back {ok: no, kind: "schema", error: "entry " + to_text(vs_index) + ": blob token is too large", vault: nothing}
            end
            set vs_token_chars to vs_token_chars + length(vs_entry.blob) + text_byte_length(vs_entry.label) + 64
            if vs_token_chars > MAX_VAULT_TOTAL_TOKEN_CHARS then
                give back {ok: no, kind: "schema", error: "vault exceeds aggregate token size limit", vault: nothing}
            end
            set vs_blob to token_status(vs_entry.blob, MIN_TOKEN_BYTES, MAX_TOKEN_CHARS)
            if vs_blob.ok is no then
                give back {ok: no, kind: "schema", error: "entry " + to_text(vs_index) + ": blob " + vs_blob.error, vault: nothing}
            end
            set vs_labels to push(vs_labels, vs_entry.label)
            append("vs_entries", {label: vs_entry.label, blob: vs_entry.blob})
            set vs_index to vs_index + 1
        end
        set vs_sorted_labels to sort(vs_labels)
        set vs_label_index to 1
        while vs_label_index < length(vs_sorted_labels)
            if vs_sorted_labels[vs_label_index] is vs_sorted_labels[vs_label_index - 1] then
                give back {ok: no, kind: "schema", error: "duplicate entry label: " + sanitize_text(vs_sorted_labels[vs_label_index]), vault: nothing}
            end
            set vs_label_index to vs_label_index + 1
        end
        if not ("integrity" is in keys(raw)) then
            give back {ok: no, kind: "integrity", error: "vault integrity value is required", vault: nothing}
        end
        if not is_text(raw.integrity) then
            give back {ok: no, kind: "integrity", error: "vault integrity value must be text", vault: nothing}
        end
        set vs_expected to vault_integrity_value(raw.version, raw.salt, raw.iterations, raw.check, vs_entries)
        if lowercase(raw.integrity) is not lowercase(vs_expected) then
            give back {ok: no, kind: "integrity", error: "vault integrity check failed", vault: nothing}
        end
        set vs_vault to {version: raw.version, salt: raw.salt, iterations: raw.iterations, check: raw.check, entries: vs_entries, integrity: vs_expected}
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
        if not is_text(sn_key_hex) or length(sn_key_hex) is not 64 or is_hex_text(sn_key_hex) is no then
            give back {ok: no, error: "sealing key must be 64 hexadecimal characters"}
        end
        if not is_text(sn_nonce_hex) or length(sn_nonce_hex) is not 32 or is_hex_text(sn_nonce_hex) is no then
            give back {ok: no, error: "nonce must be 32 hexadecimal characters"}
        end
        if not is_text(sn_plaintext) then
            give back {ok: no, error: "plaintext must be text"}
        end
        if text_too_long(sn_plaintext, MAX_SEAL_PLAINTEXT_CHARS) is yes then
            give back {ok: no, error: "plaintext is too large"}
        end
        set sn_key to hex.decode(sn_key_hex)
        set sn_nonce to hex.decode(sn_nonce_hex)
        set sn_ciphertext to xor_keystream(sn_key, sn_nonce, bytes.from_text(sn_plaintext))
        set sn_tag to auth_tag(sn_key, sn_nonce, sn_ciphertext)
        give back base64.encode(chain(sn_nonce, sn_ciphertext, sn_tag))
    end
    to random_bytes(count)
        if is_finite_integer(count) is no then
            give back []
        end
        set rb_count to floor(count)
        if rb_count < 0 or rb_count > MAX_TOKEN_CHARS then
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
        if not is_text(op_key_hex) then
            give back {ok: no, error: "opening key must be text"}
        end
        if length(op_key_hex) is not 64 or is_hex_text(op_key_hex) is no then
            give back {ok: no, error: "opening key must be 64 hexadecimal characters"}
        end
        set op_key to hex.decode(op_key_hex)
        set op_status to token_status(op_token, MIN_TOKEN_BYTES, MAX_TOKEN_CHARS)
        if op_status.ok is no then
            give back {ok: no, error: op_status.error}
        end
        set op_raw to op_status.bytes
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
        if not is_text(dk_password) then
            give back ""
        end
        if trim(dk_password) is "" then
            give back ""
        end
        if text_too_long(dk_password, MAX_MASTER_PASSWORD_CHARS) is yes then
            give back ""
        end
        if not is_text(dk_salt_hex) then
            give back ""
        end
        if length(dk_salt_hex) is not 32 or is_hex_text(dk_salt_hex) is no then
            give back ""
        end
        if is_finite_integer(dk_iterations) is no then
            give back ""
        end
        set dk_rounds to floor(dk_iterations)
        if dk_rounds < 1 then
            give back ""
        end
        if dk_rounds > MAX_ITERATIONS then
            give back ""
        end
        set dk_password_bytes to bytes.from_text(dk_password)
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
    to resealed_integrity(rv_vault, rv_entries)
        set rv_cloned to clone_vault_entries(rv_entries)
        set rv_out to {version: rv_vault.version, salt: rv_vault.salt, iterations: rv_vault.iterations, check: rv_vault.check, entries: rv_cloned}
        set rv_out.integrity to vault_integrity_value(rv_out.version, rv_out.salt, rv_out.iterations, rv_out.check, rv_cloned)
        give back rv_out
    end
    to copy_vault(cv_vault)
        give back resealed_integrity(cv_vault, cv_vault.entries)
    end
    to new_vault_with_salt(nv_password, nv_salt_hex, nv_iterations)
        if not is_text(nv_password) then
            give back nothing
        end
        if text_too_long(nv_password, MAX_MASTER_PASSWORD_CHARS) is yes then
            give back nothing
        end
        if trim(nv_password) is "" then
            give back nothing
        end
        if not is_text(nv_salt_hex) then
            give back nothing
        end
        if length(nv_salt_hex) is not 32 or is_hex_text(nv_salt_hex) is no then
            give back nothing
        end
        if is_finite_integer(nv_iterations) is no then
            give back nothing
        end
        if nv_iterations < 1 or nv_iterations > MAX_ITERATIONS then
            give back nothing
        end
        set nv_key to derive_key(nv_password, nv_salt_hex, nv_iterations)
        set nv_check to seal_with_nonce(nv_key, "pass_manager:vault:v1", hex.encode(fresh_nonce()))
        set nv_base to {version: 1, salt: nv_salt_hex, iterations: nv_iterations, check: nv_check, entries: []}
        give back resealed_integrity(nv_base, [])
    end
    to new_vault(nw_password)
        give back new_vault_with_salt(nw_password, hex.encode(fresh_nonce()), DEFAULT_ITERATIONS)
    end
    to check_vault(ck_vault, ck_password)
        if not is_text(ck_password) then
            give back {ok: no, error: "master password must be text"}
        end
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
    to parse_entry_blob(key_hex, blob, label)
        set peb_opened to open(key_hex, blob)
        if peb_opened.ok is no then
            give back {ok: no, error: "entry is corrupted: " + sanitize_text(label)}
        end
        set peb_entry to nothing
        try
            set peb_entry to json.parse(peb_opened.value)
        catch error
            give back {ok: no, error: "entry is corrupted: " + sanitize_text(label)}
        end
        if not is_record(peb_entry) then
            give back {ok: no, error: "entry is corrupted: " + sanitize_text(label)}
        end
        set peb_problem to entry_shape_error(peb_entry)
        if peb_problem is not "" then
            give back {ok: no, error: "entry is corrupted: " + sanitize_text(label)}
        end
        if peb_entry.name is not label then
            give back {ok: no, error: "entry label does not match its contents: " + sanitize_text(label)}
        end
        set peb_clean to {name: peb_entry.name, username: "", password: "", notes: ""}
        if "username" is in keys(peb_entry) then
            set peb_clean.username to peb_entry.username
        end
        if "password" is in keys(peb_entry) then
            set peb_clean.password to peb_entry.password
        end
        if "notes" is in keys(peb_entry) then
            set peb_clean.notes to peb_entry.notes
        end
        if "url" is in keys(peb_entry) then
            set peb_clean.url to peb_entry.url
        end
        give back {ok: yes, entry: peb_clean}
    end
    to entries_parse_error(key_hex, entries)
        for each epe_item in entries
            set epe_parsed to parse_entry_blob(key_hex, epe_item.blob, epe_item.label)
            if epe_parsed.ok is no then
                give back epe_parsed.error
            end
        end
        give back ""
    end
    to vault_add(va_vault, va_password, va_entry)
        set va_checked to check_vault(va_vault, va_password)
        if va_checked.ok is no then
            give back va_checked
        end
        set va_entries_error to entries_parse_error(va_checked.key, va_vault.entries)
        if va_entries_error is not "" then
            give back {ok: no, error: va_entries_error}
        end
        set va_problem to entry_shape_error(va_entry)
        if va_problem is not "" then
            give back {ok: no, error: va_problem}
        end
        if vault_has(va_vault, va_entry.name) then
            give back {ok: no, error: "entry already exists: " + sanitize_text(va_entry.name)}
        end
        if length(va_vault.entries) >= MAX_ENTRIES then
            give back {ok: no, error: "vault has too many entries"}
        end
        set va_updated to copy_vault(va_vault)
        set va_entries to []
        for each va_item in va_updated.entries
            append("va_entries", va_item)
        end
        append("va_entries", {label: va_entry.name, blob: seal(va_checked.key, json.stringify(va_entry))})
        set va_updated to resealed_integrity(va_vault, va_entries)
        give back {ok: yes, vault: va_updated, entry: clone_value(va_entry)}
    end
    to vault_get(vg_vault, vg_password, vg_name)
        set vg_checked to check_vault(vg_vault, vg_password)
        if vg_checked.ok is no then
            give back vg_checked
        end
        for each vg_entry in vg_vault.entries
            if vg_entry.label is vg_name then
                set vg_parsed to parse_entry_blob(vg_checked.key, vg_entry.blob, vg_entry.label)
                if vg_parsed.ok is no then
                    give back vg_parsed
                end
                give back vg_parsed
            end
        end
        give back {ok: no, error: "entry not found: " + sanitize_text(vg_name)}
    end
    to vault_remove(vr_vault, vr_password, vr_name)
        set vr_checked to check_vault(vr_vault, vr_password)
        if vr_checked.ok is no then
            give back vr_checked
        end
        set vr_entries_error to entries_parse_error(vr_checked.key, vr_vault.entries)
        if vr_entries_error is not "" then
            give back {ok: no, error: vr_entries_error}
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
        set vr_updated to resealed_integrity(vr_vault, vr_entries)
        give back {ok: yes, vault: vr_updated}
    end
    to entry_summary(entry)
        set es_summary to {name: sanitize_text(entry.name)}
        if "username" is in keys(entry) then
            if is_text(entry.username) then
                set es_summary.username to sanitize_text(entry.username)
            end
        end
        if "url" is in keys(entry) then
            if is_text(entry.url) then
                set es_summary.url to sanitize_text(entry.url)
            end
        end
        give back es_summary
    end
    to vault_full_entries(vf_vault, vf_password)
        set vf_checked to check_vault(vf_vault, vf_password)
        if vf_checked.ok is no then
            give back vf_checked
        end
        set vf_entries to []
        for each vf_item in vf_vault.entries
            set vf_parsed to parse_entry_blob(vf_checked.key, vf_item.blob, vf_item.label)
            if vf_parsed.ok is no then
                give back vf_parsed
            end
            append("vf_entries", vf_parsed.entry)
        end
        give back {ok: yes, entries: sort(vf_entries, "name")}
    end
    to vault_list(vl_vault, vl_password)
        set vl_full to vault_full_entries(vl_vault, vl_password)
        if vl_full.ok is no then
            give back vl_full
        end
        set vl_summaries to []
        for each vl_entry in vl_full.entries
            append("vl_summaries", entry_summary(vl_entry))
        end
        give back {ok: yes, entries: vl_summaries}
    end
    to vault_reveal(vr_vault, vr_password, vr_name)
        set vr_got to vault_get(vr_vault, vr_password, vr_name)
        if vr_got.ok is no then
            give back vr_got
        end
        give back {ok: yes, entry: clone_value(vr_got.entry)}
    end
    to vault_rename(vrn_vault, vrn_password, vrn_old_name, vrn_new_name)
        set vrn_checked to check_vault(vrn_vault, vrn_password)
        if vrn_checked.ok is no then
            give back vrn_checked
        end
        set vrn_entries_error to entries_parse_error(vrn_checked.key, vrn_vault.entries)
        if vrn_entries_error is not "" then
            give back {ok: no, error: vrn_entries_error}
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
                set vrn_parsed to parse_entry_blob(vrn_checked.key, vrn_item.blob, vrn_item.label)
                if vrn_parsed.ok is no then
                    give back vrn_parsed
                end
                set vrn_entry to vrn_parsed.entry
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
        set vrn_updated to resealed_integrity(vrn_vault, vrn_entries)
        give back {ok: yes, vault: vrn_updated, entry: clone_value(vrn_renamed)}
    end
    to vault_update(vu_vault, vu_password, vu_name, vu_fields)
        set vu_checked to check_vault(vu_vault, vu_password)
        if vu_checked.ok is no then
            give back vu_checked
        end
        set vu_entries_error to entries_parse_error(vu_checked.key, vu_vault.entries)
        if vu_entries_error is not "" then
            give back {ok: no, error: vu_entries_error}
        end
        if is_blank_text(vu_name) then
            give back {ok: no, error: "entry name is required"}
        end
        if not is_record(vu_fields) then
            give back {ok: no, error: "entry updates must be an object"}
        end
        for each vu_field_key in keys(vu_fields)
            if vu_field_key is not "username" and vu_field_key is not "password" and vu_field_key is not "notes" and vu_field_key is not "url" then
                give back {ok: no, error: "unsupported field: " + sanitize_text(to_text(vu_field_key))}
            end
        end
        set vu_entries to []
        set vu_found to no
        set vu_updated_entry to nothing
        for each vu_item in vu_vault.entries
            if vu_item.label is vu_name then
                set vu_parsed to parse_entry_blob(vu_checked.key, vu_item.blob, vu_item.label)
                if vu_parsed.ok is no then
                    give back vu_parsed
                end
                set vu_entry to vu_parsed.entry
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
                if "url" is in keys(vu_fields) then
                    if not is_text(vu_fields.url) then
                        give back {ok: no, error: "entry url must be text"}
                    end
                    set vu_entry.url to vu_fields.url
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
        set vu_updated to resealed_integrity(vu_vault, vu_entries)
        give back {ok: yes, vault: vu_updated, entry: clone_value(vu_updated_entry)}
    end
    to vault_stats(vs_vault, vs_password)
        set vs_listed to vault_list(vs_vault, vs_password)
        if vs_listed.ok is no then
            give back vs_listed
        end
        give back {ok: yes, count: length(vs_listed.entries), entries: vs_listed.entries}
    end
    to vault_export(ve_vault, ve_password)
        set ve_full to vault_full_entries(ve_vault, ve_password)
        if ve_full.ok is no then
            give back ve_full
        end
        set ve_entries to clone_value(ve_full.entries)
        give back {ok: yes, entries: ve_entries, count: length(ve_entries)}
    end
    to list_with(lw_items, lw_index, lw_value)
        set lw_out to []
        set lw_i to 0
        while lw_i < length(lw_items)
            if lw_i is lw_index then
                append("lw_out", clone_value(lw_value))
            else
                append("lw_out", clone_value(lw_items[lw_i]))
            end
            set lw_i to lw_i + 1
        end
        give back lw_out
    end
    to entry_matches_search(entry, needle)
        if not is_record(entry) then
            give back no
        end
        if contains(lowercase(entry.name), needle) is yes then
            give back yes
        end
        if "username" is in keys(entry) then
            if is_text(entry.username) then
                if contains(lowercase(entry.username), needle) is yes then
                    give back yes
                end
            end
        end
        if "notes" is in keys(entry) then
            if is_text(entry.notes) then
                if contains(lowercase(entry.notes), needle) is yes then
                    give back yes
                end
            end
        end
        if "url" is in keys(entry) then
            if is_text(entry.url) then
                if contains(lowercase(entry.url), needle) is yes then
                    give back yes
                end
            end
        end
        give back no
    end
    to vault_search(search_vault, search_password, query)
        if not is_text(query) then
            give back {ok: no, error: "search query is required"}
        end
        if text_too_long(query, MAX_SEARCH_CHARS) is yes then
            give back {ok: no, error: "search query is too long"}
        end
        set vs_needle to lowercase(trim(query))
        if vs_needle is "" then
            give back {ok: no, error: "search query is required"}
        end
        set vs_listed to vault_full_entries(search_vault, search_password)
        if vs_listed.ok is no then
            give back vs_listed
        end
        set vs_matches to []
        for each vs_entry in vs_listed.entries
            if entry_matches_search(vs_entry, vs_needle) is yes then
                append("vs_matches", entry_summary(vs_entry))
            end
        end
        give back {ok: yes, entries: vs_matches, count: length(vs_matches)}
    end
    to password_class_counts(value)
        if not is_text(value) then
            give back {ok: no, error: "password must be text", lowercase: no, uppercase: no, digits: no, symbols: no, other: no, other_count: 0}
        end
        if text_too_long(value, MAX_PASSWORD_STRENGTH_CHARS) is yes then
            give back {ok: no, error: "password is too long", lowercase: no, uppercase: no, digits: no, symbols: no, other: no, other_count: 0}
        end
        set pcc_lower to no
        set pcc_upper to no
        set pcc_digit to no
        set pcc_symbol to no
        set pcc_other to no
        set pcc_other_map to collections.defaultdict(no)
        set pcc_other_count to 0
        set pcc_index to 0
        while pcc_index < length(value)
            set pcc_char to text.slice(value, pcc_index, 1)
            if contains("abcdefghijklmnopqrstuvwxyz", pcc_char) then
                set pcc_lower to yes
            else if contains("ABCDEFGHIJKLMNOPQRSTUVWXYZ", pcc_char) then
                set pcc_upper to yes
            else if contains("0123456789", pcc_char) then
                set pcc_digit to yes
            else if contains(SYMBOL_CHARS, pcc_char) then
                set pcc_symbol to yes
            else
                set pcc_other to yes
                if collections.get(pcc_other_map, pcc_char).value is no then
                    set pcc_other_map to collections.put(pcc_other_map, pcc_char, yes)
                    set pcc_other_count to pcc_other_count + 1
                end
            end
            set pcc_index to pcc_index + 1
        end
        give back {ok: yes, error: "", lowercase: pcc_lower, uppercase: pcc_upper, digits: pcc_digit, symbols: pcc_symbol, other: pcc_other, other_count: pcc_other_count}
    end
    to password_pool_size(counts)
        if not is_record(counts) then
            give back {ok: no, error: "password class counts must be an object"}
        end
        set pps_size to 0
        set pps_keys to keys(counts)
        if "lowercase" is in pps_keys and counts.lowercase is yes then
            set pps_size to pps_size + 26
        end
        if "uppercase" is in pps_keys and counts.uppercase is yes then
            set pps_size to pps_size + 26
        end
        if "digits" is in pps_keys and counts.digits is yes then
            set pps_size to pps_size + 10
        end
        if "symbols" is in pps_keys and counts.symbols is yes then
            set pps_size to pps_size + length(SYMBOL_CHARS)
        end
        if "other" is in pps_keys and counts.other is yes then
            set pps_other_count to 1
            if "other_count" is in pps_keys then
                if is_finite_integer(counts.other_count) is no then
                    give back {ok: no, error: "other character count must be a whole number"}
                end
                if counts.other_count > 0 then
                    set pps_other_count to floor(counts.other_count)
                else
                    set pps_other_count to 1
                end
            end
            set pps_size to pps_size + pps_other_count
        end
        give back pps_size
    end
    to password_bits_per_char(pool)
        if is_finite_number(pool) is no then
            give back 0
        end
        if pool < 2 then
            give back 0
        end
        set pbc_value to math.log(pool) / math.log(2)
        if is_finite_number(pbc_value) is no then
            give back 0
        end
        give back pbc_value
    end
    to pool_bits(pool)
        give back password_bits_per_char(pool)
    end
    to password_strength(value)
        if not is_text(value) then
            give back {ok: no, error: "password must be text"}
        end
        if text_too_long(value, MAX_PASSWORD_STRENGTH_CHARS) is yes then
            give back {ok: no, error: "password is too long"}
        end
        set ps_classes to password_class_counts(value)
        if ps_classes.ok is no then
            give back ps_classes
        end
        set ps_pool to password_pool_size(ps_classes)
        if not is_number(ps_pool) then
            give back {ok: no, error: "cannot compute password pool"}
        end
        set ps_bits to 0
        if ps_pool >= 2 then
            set ps_bits to floor(length(value) * password_bits_per_char(ps_pool))
        end
        set ps_label to "very weak"
        if length(value) is 0 then
            set ps_label to "empty"
        else if ps_bits >= STRONG_BITS then
            set ps_label to "very strong"
        else if ps_bits >= WEAK_BITS then
            set ps_label to "strong"
        else if ps_bits >= 36 then
            set ps_label to "moderate"
        else if ps_bits >= 28 then
            set ps_label to "weak"
        end
        set ps_weak to no
        if ps_bits < WEAK_BITS or length(value) < 8 then
            set ps_weak to yes
        end
        give back {ok: yes, length: length(value), pool: ps_pool, bits: ps_bits, classes: ps_classes, label: ps_label, weak: ps_weak}
    end
    to vault_audit(audit_vault, audit_password)
        set va_exported to vault_export(audit_vault, audit_password)
        if va_exported.ok is no then
            give back va_exported
        end
        set va_pairs to []
        set va_weak to []
        for each va_entry in va_exported.entries
            set va_secret to ""
            if "password" is in keys(va_entry) then
                if is_text(va_entry.password) then
                    set va_secret to va_entry.password
                end
            end
            set va_strength to password_strength(va_secret)
            if va_strength.weak is yes then
                append("va_weak", {name: sanitize_text(va_entry.name), bits: va_strength.bits, label: va_strength.label})
            end
            if va_secret is not "" then
                append("va_pairs", {key: hash.sha256(va_secret), name: sanitize_text(va_entry.name)})
            end
        end
        set va_pairs to sort(va_pairs, "key")
        set va_groups to []
        for each va_pair in va_pairs
            if length(va_groups) is 0 then
                append("va_groups", {key: va_pair.key, names: [va_pair.name]})
            else
                set va_group_index to length(va_groups) - 1
                if va_groups[va_group_index].key is va_pair.key then
                    set va_names to push(va_groups[va_group_index].names, va_pair.name)
                    set va_groups to list_with(va_groups, va_group_index, {key: va_pair.key, names: va_names})
                else
                    append("va_groups", {key: va_pair.key, names: [va_pair.name]})
                end
            end
        end
        set va_reused to []
        for each va_group in va_groups
            if length(va_group.names) > 1 then
                append("va_reused", {names: va_group.names, count: length(va_group.names)})
            end
        end
        give back {ok: yes, total: length(va_exported.entries), weak: va_weak, reused: va_reused, weak_count: length(va_weak), reused_count: length(va_reused)}
    end
    to vault_duplicate(dup_vault, dup_password, source_name, target_name)
        if is_blank_text(source_name) then
            give back {ok: no, error: "entry name is required"}
        end
        if is_blank_text(target_name) then
            give back {ok: no, error: "new entry name is required"}
        end
        set dup_checked to check_vault(dup_vault, dup_password)
        if dup_checked.ok is no then
            give back dup_checked
        end
        if length(dup_vault.entries) >= MAX_ENTRIES then
            give back {ok: no, error: "vault has too many entries"}
        end
        set dup_entries_error to entries_parse_error(dup_checked.key, dup_vault.entries)
        if dup_entries_error is not "" then
            give back {ok: no, error: dup_entries_error}
        end
        if vault_has(dup_vault, target_name) then
            give back {ok: no, error: "entry already exists: " + sanitize_text(target_name)}
        end
        set dup_found to no
        set dup_entry to nothing
        for each dup_item in dup_vault.entries
            if dup_item.label is source_name then
                set dup_parsed to parse_entry_blob(dup_checked.key, dup_item.blob, dup_item.label)
                if dup_parsed.ok is no then
                    give back dup_parsed
                end
                set dup_entry to dup_parsed.entry
                set dup_found to yes
            end
        end
        if dup_found is no then
            give back {ok: no, error: "entry not found: " + sanitize_text(source_name)}
        end
        set dup_entry.name to target_name
        set dup_problem to entry_shape_error(dup_entry)
        if dup_problem is not "" then
            give back {ok: no, error: dup_problem}
        end
        set dup_entries to []
        for each dup_item in dup_vault.entries
            append("dup_entries", dup_item)
        end
        append("dup_entries", {label: target_name, blob: seal(dup_checked.key, json.stringify(dup_entry))})
        set dup_updated to resealed_integrity(dup_vault, dup_entries)
        give back {ok: yes, vault: dup_updated, entry: clone_value(dup_entry)}
    end
    to normalize_entry(raw)
        if not is_record(raw) then
            give back {ok: no, entry: nothing, error: "entry must be an object"}
        end
        set ni_unknown to entry_unknown_field(raw)
        if ni_unknown is not "" then
            give back {ok: no, entry: nothing, error: "entry contains an unknown field: " + sanitize_text(ni_unknown)}
        end
        if not ("name" is in keys(raw)) then
            give back {ok: no, entry: nothing, error: "entry name is required"}
        end
        set ni_entry to {name: raw.name, username: "", password: "", notes: ""}
        if "username" is in keys(raw) then
            set ni_entry.username to raw.username
        end
        if "password" is in keys(raw) then
            set ni_entry.password to raw.password
        end
        if "notes" is in keys(raw) then
            set ni_entry.notes to raw.notes
        end
        if "url" is in keys(raw) then
            set ni_entry.url to raw.url
        end
        set ni_problem to entry_shape_error(ni_entry)
        if ni_problem is not "" then
            give back {ok: no, entry: nothing, error: ni_problem}
        end
        give back {ok: yes, entry: ni_entry, error: ""}
    end
    to list_label_index(items, label)
        set lli_index to 0
        while lli_index < length(items)
            if items[lli_index].label is label then
                give back lli_index
            end
            set lli_index to lli_index + 1
        end
        give back -1
    end
    to vault_import(vault, password, imports, overwrite)
        if overwrite is not yes and overwrite is not no then
            give back {ok: no, error: "overwrite must be a boolean"}
        end
        if not is_list(imports) then
            give back {ok: no, error: "import must be a list of entries"}
        end
        if length(imports) > MAX_IMPORT_ENTRIES then
            give back {ok: no, error: "import has too many entries"}
        end
        set vim_checked to check_vault(vault, password)
        if vim_checked.ok is no then
            give back vim_checked
        end
        set vim_entries_error to entries_parse_error(vim_checked.key, vault.entries)
        if vim_entries_error is not "" then
            give back {ok: no, error: vim_entries_error}
        end
        set vim_normalized to []
        set vim_seen to collections.defaultdict(no)
        set vim_index to 0
        for each vim_raw in imports
            set vim_norm to normalize_entry(vim_raw)
            if vim_norm.ok is no then
                give back {ok: no, error: "import entry " + to_text(vim_index) + ": " + vim_norm.error}
            end
            if collections.get(vim_seen, vim_norm.entry.name).value is yes then
                give back {ok: no, error: "import has duplicate entry: " + sanitize_text(vim_norm.entry.name)}
            end
            set vim_seen to collections.put(vim_seen, vim_norm.entry.name, yes)
            append("vim_normalized", vim_norm.entry)
            set vim_index to vim_index + 1
        end
        set vim_entries to []
        set vim_label_index to collections.defaultdict(-1)
        set vim_pos to 0
        while vim_pos < length(vault.entries)
            append("vim_entries", vault.entries[vim_pos])
            set vim_label_index to collections.put(vim_label_index, vault.entries[vim_pos].label, vim_pos)
            set vim_pos to vim_pos + 1
        end
        set vim_added to 0
        set vim_updated to 0
        for each vim_entry in vim_normalized
            set vim_slot to collections.get(vim_label_index, vim_entry.name).value
            if vim_slot >= 0 then
                if overwrite is no then
                    give back {ok: no, error: "entry already exists: " + sanitize_text(vim_entry.name)}
                end
                set vim_sealed to {label: vim_entry.name, blob: seal(vim_checked.key, json.stringify(vim_entry))}
                set vim_entries to list_with(vim_entries, vim_slot, vim_sealed)
                set vim_updated to vim_updated + 1
            else
                if length(vim_entries) >= MAX_ENTRIES then
                    give back {ok: no, error: "vault has too many entries"}
                end
                set vim_sealed to {label: vim_entry.name, blob: seal(vim_checked.key, json.stringify(vim_entry))}
                append("vim_entries", vim_sealed)
                set vim_label_index to collections.put(vim_label_index, vim_entry.name, length(vim_entries) - 1)
                set vim_added to vim_added + 1
            end
        end
        if length(vim_entries) > MAX_ENTRIES then
            give back {ok: no, error: "vault has too many entries"}
        end
        set vim_changed to resealed_integrity(vault, vim_entries)
        give back {ok: yes, vault: vim_changed, added: vim_added, updated: vim_updated}
    end
    to vault_change_password(vp_vault, vp_old_password, vp_new_password)
        if not is_text(vp_new_password) then
            give back {ok: no, error: "new master password must be text"}
        end
        if trim(vp_new_password) is "" then
            give back {ok: no, error: "new master password must not be empty"}
        end
        if text_too_long(vp_new_password, MAX_MASTER_PASSWORD_CHARS) is yes then
            give back {ok: no, error: "new master password must not exceed " + to_text(MAX_MASTER_PASSWORD_CHARS) + " bytes"}
        end
        set vp_checked to check_vault(vp_vault, vp_old_password)
        if vp_checked.ok is no then
            give back vp_checked
        end
        set vp_new_salt to hex.encode(fresh_nonce())
        set vp_new_key to derive_key(vp_new_password, vp_new_salt, vp_vault.iterations)
        set vp_entries to []
        for each vp_item in vp_vault.entries
            set vp_parsed to parse_entry_blob(vp_checked.key, vp_item.blob, vp_item.label)
            if vp_parsed.ok is no then
                give back vp_parsed
            end
            append("vp_entries", {label: vp_item.label, blob: seal(vp_new_key, json.stringify(vp_parsed.entry))})
        end
        set vp_check to seal_with_nonce(vp_new_key, "pass_manager:vault:v1", hex.encode(fresh_nonce()))
        set vp_base to {version: 1, salt: vp_new_salt, iterations: vp_vault.iterations, check: vp_check, entries: vp_entries}
        give back {ok: yes, vault: resealed_integrity(vp_base, vp_entries)}
    end
    to numeric_or(value, fallback)
        if is_finite_number(value) is yes then
            give back value
        end
        set no_parsed to fallback
        try
            set no_parsed to to_number(value)
        catch error
            set no_parsed to fallback
        end
        if is_finite_number(no_parsed) is no then
            give back fallback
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
    to path_has_symlink_parent(path)
        if not is_text(path) or trim(path) is "" then
            give back no
        end
        set php_parent to path.parent(path)
        set php_guard to 0
        while php_parent is not nothing and php_guard < 256
            set php_guard to php_guard + 1
            set php_text to to_text(php_parent)
            if php_text is "" or php_text is "." then
                give back no
            end
            if files.exists(php_text) is yes then
                try
                    set php_meta to path.lstat(php_text)
                    if is_record(php_meta) then
                        if php_meta.is_symlink is yes then
                            give back yes
                        end
                    end
                catch error
                end
                try
                    set php_lexical to to_text(path.resolve(php_text))
                    set php_real to to_text(path.realpath(php_text))
                    if php_lexical is not php_real then
                        give back yes
                    end
                catch error
                end
            end
            set php_next to path.parent(php_text)
            if php_next is nothing then
                give back no
            end
            set php_next_text to to_text(php_next)
            if php_next_text is php_text then
                give back no
            end
            set php_parent to php_next
        end
        give back no
    end
    to path_has_symlink_component(path)
        if not is_text(path) or trim(path) is "" then
            give back no
        end
        if files.exists(path) is yes then
            try
                set phc_meta to path.lstat(path)
                if is_record(phc_meta) then
                    if phc_meta.is_symlink is yes then
                        give back yes
                    end
                end
            catch error
            end
        end
        give back path_has_symlink_parent(path)
    end
    to file_precheck(path, maximum)
        if is_blank_text(path) then
            give back {ok: no, category: "blank", message: "no path given"}
        end
        if files.exists(path) is no then
            if path_has_symlink_parent(path) is yes then
                give back {ok: no, category: "not_regular", message: "path has a symlink in a parent directory"}
            end
            give back {ok: no, category: "missing", message: "file not found"}
        end
        if path_has_symlink_parent(path) is yes then
            give back {ok: no, category: "not_regular", message: "path has a symlink in a parent directory"}
        end
        set fp_meta to nothing
        try
            set fp_meta to path.lstat(path)
        catch error of Error problem
            give back {ok: no, category: "io", message: to_text(problem.message)}
        end
        if not is_record(fp_meta) then
            give back {ok: no, category: "io", message: "cannot inspect file metadata"}
        end
        if fp_meta.is_symlink is yes then
            give back {ok: no, category: "not_regular", message: "path is not a regular file (symlink refused)"}
        end
        if not is_text(fp_meta.kind) then
            give back {ok: no, category: "io", message: "cannot determine file type"}
        end
        if fp_meta.kind is "directory" then
            give back {ok: no, category: "directory", message: "path is a directory"}
        end
        if fp_meta.kind is not "file" then
            give back {ok: no, category: "not_regular", message: "path is not a regular file"}
        end
        if is_number(maximum) then
            if is_number(fp_meta.size) is no then
                give back {ok: no, category: "io", message: "cannot determine file size"}
            end
            if fp_meta.size < 0 then
                give back {ok: no, category: "io", message: "invalid file size"}
            end
            if fp_meta.size > maximum then
                give back {ok: no, category: "too_large", message: "file is too large"}
            end
        end
        if path_is_directory(path) is yes then
            give back {ok: no, category: "directory", message: "path is a directory"}
        end
        if path_is_special_device(path) is yes then
            give back {ok: no, category: "not_regular", message: "path is not a regular file"}
        end
        give back {ok: yes, category: "", message: "", size: fp_meta.size}
    end
    to resolve_real_quiet(path)
        try
            set rrq_value to to_text(path.realpath(path))
            if is_text(rrq_value) and rrq_value is not "" then
                give back rrq_value
            end
        catch error
        end
        give back ""
    end
    to read_text_bounded(path, maximum)
        set rtb_pre to file_precheck(path, maximum)
        if rtb_pre.ok is no then
            give back {ok: no, text: "", category: rtb_pre.category, message: rtb_pre.message}
        end
        set rtb_pre_real to resolve_real_quiet(path)
        if rtb_pre_real is "" then
            give back {ok: no, text: "", category: "io", message: "cannot resolve file path"}
        end
        set rtb_text to ""
        try
            set rtb_text to files.read(path)
        catch error of Error problem
            give back {ok: no, text: "", category: "io", message: to_text(problem.message)}
        end
        set rtb_post_real to resolve_real_quiet(path)
        if rtb_post_real is not rtb_pre_real then
            give back {ok: no, text: "", category: "io", message: "file changed while reading"}
        end
        set rtb_post to file_precheck(path, maximum)
        if rtb_post.ok is no then
            give back {ok: no, text: "", category: "io", message: "file changed while reading"}
        end
        if is_number(rtb_pre.size) and is_number(rtb_post.size) then
            if rtb_pre.size is not rtb_post.size then
                give back {ok: no, text: "", category: "io", message: "file changed while reading"}
            end
        end
        if is_number(maximum) then
            if length(rtb_text) > maximum or length(bytes.from_text(rtb_text)) > maximum then
                give back {ok: no, text: "", category: "too_large", message: "file is too large"}
            end
        end
        give back {ok: yes, text: rtb_text, category: "", message: ""}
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
        if not is_text(path) or trim(path) is "" then
            give back no
        end
        if path_has_symlink_component(path) is yes then
            give back no
        end
        if files.exists(path) is no then
            give back no
        end
        try
            set pid_meta to path.lstat(path)
            if is_record(pid_meta) then
                if pid_meta.is_symlink is yes then
                    give back no
                end
                if is_text(pid_meta.kind) then
                    give back pid_meta.kind is "directory"
                end
            end
        catch error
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
    to same_path(left, right)
        if not is_text(left) or not is_text(right) then
            give back no
        end
        set sp_left to to_text(path.normalize(left))
        set sp_right to to_text(path.normalize(right))
        try
            set sp_left to to_text(path.resolve(left))
            set sp_right to to_text(path.resolve(right))
        catch error
            set sp_left to to_text(path.normalize(left))
            set sp_right to to_text(path.normalize(right))
        end
        give back sp_left is sp_right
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
        if path_has_symlink_parent(path) is yes then
            give back {ok: no, path: "", error: "cannot write " + path + ": parent path is a symlink"}
        end
        if files.exists(path) is yes then
            set wta_meta to nothing
            try
                set wta_meta to path.lstat(path)
            catch error
                give back {ok: no, path: "", error: "cannot write " + path + ": cannot inspect destination"}
            end
            if is_record(wta_meta) then
                if wta_meta.is_symlink is yes then
                    give back {ok: no, path: "", error: "cannot write " + path + ": destination is a symlink"}
                end
                if is_text(wta_meta.kind) and wta_meta.kind is not "file" then
                    give back {ok: no, path: "", error: "cannot write " + path + ": destination is not a regular file"}
                end
            end
        end
        set wta_temporary to unique_temp_path(path, ".tmp")
        if wta_temporary is nothing then
            give back {ok: no, path: "", error: "cannot write " + path + ": no unique temporary path available"}
        end
        set wta_created to no
        try
            set wta_created to files.create_exclusive(wta_temporary, text)
        catch error of Error problem
            remove_file_quiet(wta_temporary)
            give back {ok: no, path: "", error: "cannot write " + path + ": " + to_text(problem.message)}
        end
        if wta_created is not yes then
            remove_file_quiet(wta_temporary)
            give back {ok: no, path: "", error: "cannot write " + path + ": cannot create temporary file"}
        end
        try
            if path_has_symlink_parent(path) is yes then
                remove_file_quiet(wta_temporary)
                give back {ok: no, path: "", error: "cannot write " + path + ": parent path is a symlink"}
            end
            if files.exists(path) is yes then
                set wta_recheck to path.lstat(path)
                if is_record(wta_recheck) then
                    if wta_recheck.is_symlink is yes then
                        remove_file_quiet(wta_temporary)
                        give back {ok: no, path: "", error: "cannot write " + path + ": destination is a symlink"}
                    end
                end
            end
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
        set bvf_read to read_text_bounded(path, MAX_VAULT_CHARS)
        if bvf_read.ok is no then
            give back {ok: no, path: "", error: "cannot back up vault: " + bvf_read.message}
        end
        set bvf_destination to path + BACKUP_SUFFIX
        if same_path(path, bvf_destination) is yes then
            give back {ok: no, path: "", error: "cannot back up vault: backup path is the vault path"}
        end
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
        if same_path(source, destination) is yes then
            give back {ok: no, path: "", error: "cannot copy vault: source and destination are the same path"}
        end
        set cvf_read to read_text_bounded(source, MAX_VAULT_CHARS)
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
        if path_has_symlink_parent(path) is yes then
            give back ""
        end
        set qv_meta to nothing
        try
            set qv_meta to path.lstat(path)
        catch error
            set qv_meta to nothing
        end
        if is_record(qv_meta) then
            if qv_meta.is_symlink is yes then
                give back ""
            end
            if is_text(qv_meta.kind) and qv_meta.kind is not "file" then
                give back ""
            end
        end
        set qv_backup to unique_quarantine_path(path)
        if qv_backup is "" then
            give back ""
        end
        // Reserve the predictable quarantine name exclusively before the
        // rename so a racing writer cannot claim or redirect the destination.
        set qv_reserved to no
        try
            set qv_reserved to files.create_exclusive(qv_backup, "")
        catch error
            set qv_reserved to no
        end
        if qv_reserved is not yes then
            give back ""
        end
        try
            files.rename(path, qv_backup)
        catch error
            remove_file_quiet(qv_backup)
            give back ""
        end
        give back qv_backup
    end
    to load_vault_limited(lvv_path, lvv_maximum)
        if is_blank_text(lvv_path) then
            give back {ok: no, kind: "missing", vault: nothing, error: "no vault path given"}
        end
        set lvv_limit to lvv_maximum
        if not is_number(lvv_limit) or lvv_limit > MAX_VAULT_CHARS then
            set lvv_limit to MAX_VAULT_CHARS
        end
        if files.exists(lvv_path) is no then
            give back {ok: no, kind: "missing", vault: nothing, error: "vault not found: " + lvv_path}
        end
        if path_is_directory(lvv_path) is yes then
            give back {ok: no, kind: "io", vault: nothing, error: "cannot read vault: path is a directory"}
        end
        if path_is_special_device(lvv_path) is yes then
            give back {ok: no, kind: "io", vault: nothing, error: "cannot read vault: path is not a regular file"}
        end
        set lvv_read to read_text_bounded(lvv_path, lvv_limit)
        if lvv_read.ok is no then
            if lvv_read.category is "too_large" then
                give back {ok: no, kind: "schema", vault: nothing, error: "vault file is too large: " + lvv_path}
            end
            give back {ok: no, kind: "io", vault: nothing, error: "cannot read vault: " + lvv_read.message}
        end
        set lvv_text to lvv_read.text
        set lvv_bom to bytes.text([239, 187, 191])
        if starts_with(lvv_text, lvv_bom) then
            set lvv_text to text.slice(lvv_text, 1, length(lvv_text) - 1)
        end
        if length(lvv_text) > MAX_VAULT_CHARS or length(bytes.from_text(lvv_text)) > MAX_VAULT_CHARS then
            give back {ok: no, kind: "schema", vault: nothing, error: "vault file is too large: " + lvv_path}
        end
        if trim(lvv_text) is "" then
            give back {ok: no, kind: "parse", vault: nothing, error: "vault is empty: " + lvv_path}
        end
        set lvv_raw to nothing
        try
            set lvv_raw to json.parse(lvv_text)
        catch error of Error problem
            give back {ok: no, kind: "parse", vault: nothing, error: "cannot read vault: " + to_text(problem.message)}
        end
        set lvv_shape to vault_shape(lvv_raw)
        if lvv_shape.ok is no then
            give back {ok: no, kind: lvv_shape.kind, vault: nothing, error: "cannot read vault: " + lvv_shape.error}
        end
        give back {ok: yes, kind: "", vault: lvv_shape.vault, error: ""}
    end
    to load_vault(lv_path)
        give back load_vault_limited(lv_path, MAX_VAULT_CHARS)
    end
    to load_vault_with_recovery(path)
        set lvwr_primary to load_vault(path)
        if lvwr_primary.ok is yes then
            give back {ok: yes, vault: lvwr_primary.vault, recovered: no, source: "primary", quarantine: "", backup: "", message: ""}
        end
        if lvwr_primary.kind is not "parse" and lvwr_primary.kind is not "schema" and lvwr_primary.kind is not "integrity" then
            give back {ok: no, vault: nothing, recovered: no, source: "", quarantine: "", backup: path + BACKUP_SUFFIX, message: lvwr_primary.error}
        end
        set lvwr_backup_path to path + BACKUP_SUFFIX
        set lvwr_backup to load_vault(lvwr_backup_path)
        if lvwr_backup.ok is no then
            give back {ok: no, vault: nothing, recovered: no, source: "", quarantine: "", backup: lvwr_backup_path, message: lvwr_primary.error}
        end
        set lvwr_quarantine to quarantine_vault(path)
        if lvwr_quarantine is "" then
            give back {ok: no, vault: nothing, recovered: no, source: "", quarantine: "", backup: lvwr_backup_path, message: lvwr_primary.error + " (cannot quarantine the corrupt vault)"}
        end
        set lvwr_restored to save_vault(lvwr_backup.vault, path)
        if lvwr_restored.ok is yes then
            give back {ok: yes, vault: lvwr_backup.vault, recovered: yes, source: "backup", quarantine: lvwr_quarantine, backup: lvwr_backup_path, message: "recovered from backup"}
        end
        try
            files.rename(lvwr_quarantine, path)
        catch error
        end
        give back {ok: no, vault: nothing, recovered: no, source: "backup", quarantine: "", backup: lvwr_backup_path, message: "recovered a backup but cannot restore the vault: " + lvwr_restored.error}
    end
    to vault_auth_status(vas_vault, vas_password)
        set vas_checked to check_vault(vas_vault, vas_password)
        if vas_checked.ok is no then
            give back {ok: no, key: "", error: vas_checked.error, kind: "password"}
        end
        for each vas_item in vas_vault.entries
            set vas_parsed to parse_entry_blob(vas_checked.key, vas_item.blob, vas_item.label)
            if vas_parsed.ok is no then
                give back {ok: no, key: "", error: vas_parsed.error, kind: "entry"}
            end
        end
        give back {ok: yes, key: vas_checked.key, error: "", kind: ""}
    end
    to vault_auth_error(va_vault, va_password)
        give back vault_auth_status(va_vault, va_password).error
    end
    to load_vault_with_recovery_auth(path, password)
        set lva_primary to load_vault(path)
        set lva_primary_error to ""
        set lva_recoverable to no
        set lva_backup_path to path + BACKUP_SUFFIX
        if lva_primary.ok is yes then
            set lva_auth to vault_auth_status(lva_primary.vault, password)
            if lva_auth.ok is yes then
                give back {ok: yes, vault: lva_primary.vault, recovered: no, source: "primary", quarantine: "", backup: "", message: ""}
            end
            set lva_primary_error to lva_auth.error
            if lva_auth.kind is "password" then
                give back {ok: no, vault: nothing, recovered: no, source: "", quarantine: "", backup: lva_backup_path, message: lva_primary_error}
            end
            set lva_recoverable to yes
        else
            set lva_primary_error to lva_primary.error
            if lva_primary.kind is "parse" or lva_primary.kind is "schema" or lva_primary.kind is "integrity" then
                set lva_recoverable to yes
            end
        end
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
    to restore_vault_file(source, destination, password)
        if is_blank_text(source) then
            give back {ok: no, path: "", error: "no backup path given"}
        end
        if is_blank_text(destination) then
            give back {ok: no, path: "", error: "no vault path given"}
        end
        if files.exists(source) is no then
            give back {ok: no, path: "", error: "backup not found: " + source}
        end
        if same_path(source, destination) is yes then
            give back {ok: no, path: "", error: "cannot restore: backup and vault paths are the same"}
        end
        if password is nothing then
            give back {ok: no, path: "", error: "cannot restore: master password is required"}
        end
        if not is_text(password) then
            give back {ok: no, path: "", error: "cannot restore: master password must be text"}
        end
        if trim(password) is "" then
            give back {ok: no, path: "", error: "cannot restore: master password must not be empty"}
        end
        if text_too_long(password, MAX_MASTER_PASSWORD_CHARS) is yes then
            give back {ok: no, path: "", error: "cannot restore: master password is too long"}
        end
        set rvf_loaded to load_vault(source)
        if rvf_loaded.ok is no then
            give back {ok: no, path: "", error: "cannot restore: " + rvf_loaded.error}
        end
        set rvf_auth to vault_auth_error(rvf_loaded.vault, password)
        if rvf_auth is not "" then
            give back {ok: no, path: "", error: "cannot restore: " + rvf_auth}
        end
        set rvf_saved to save_vault(rvf_loaded.vault, destination)
        if rvf_saved.ok is no then
            give back {ok: no, path: "", error: rvf_saved.error}
        end
        give back {ok: yes, path: destination, error: ""}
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
        if is_blank_text(path) then
            give back {ok: no, owner: nothing, message: "no lock path given"}
        end
        if path_has_symlink_component(path) is yes then
            give back {ok: no, owner: nothing, message: "lock path is a symlink or has a symlink parent"}
        end
        if files.exists(path) is yes then
            if path_is_directory(path) is yes then
                give back {ok: no, owner: nothing, message: "lock path is a directory"}
            end
            if path_is_special_device(path) is yes then
                give back {ok: no, owner: nothing, message: "lock path is not a regular file"}
            end
        end
        set rl_read to read_text_bounded(path, MAX_LOCK_CHARS)
        if rl_read.ok is no then
            set rl_message to rl_read.message
            if rl_read.category is "too_large" then
                set rl_message to "lock file is too large"
            end
            give back {ok: no, owner: nothing, message: rl_message}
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
    to lock_status(path, root)
        if is_blank_text(path) then
            give back {held: no, stale: no, owner: nothing, message: "no lock path given"}
        end
        if files.exists(path) is no then
            give back {held: no, stale: no, owner: nothing, message: ""}
        end
        set lstat_current to read_lock(path)
        if lstat_current.ok is no then
            give back {held: no, stale: yes, owner: nothing, message: lstat_current.message}
        end
        if lock_stale(path, root) is yes then
            give back {held: no, stale: yes, owner: lstat_current.owner, message: ""}
        end
        give back {held: yes, stale: no, owner: lstat_current.owner, message: ""}
    end
    to lock_verify_acquired(path, session, payload, was_stale)
        set lva_verified to read_lock(path)
        if lva_verified.ok is no then
            give back {ok: no, acquired: no, stale: was_stale, owner: payload, message: "cannot verify lock " + path + ": " + lva_verified.message}
        end
        set lva_session to ""
        if is_record(lva_verified.owner) then
            if is_text(lva_verified.owner.session) then
                set lva_session to lva_verified.owner.session
            end
        end
        if lva_session is not session then
            give back {ok: no, acquired: no, stale: was_stale, owner: lva_verified.owner, message: "another pass_manager command is already using " + path}
        end
        give back {ok: yes, acquired: yes, stale: was_stale, owner: payload, message: ""}
    end
    to acquire_lock(path, pid, session, root)
        if is_blank_text(path) then
            give back {ok: no, acquired: no, stale: no, owner: nothing, message: "no lock path given"}
        end
        if path_is_directory(path) is yes then
            give back {ok: no, acquired: no, stale: no, owner: nothing, message: "cannot write lock " + path + ": path is a directory"}
        end
        if path_is_special_device(path) is yes then
            give back {ok: no, acquired: no, stale: no, owner: nothing, message: "cannot write lock " + path + ": path is not a regular file"}
        end
        if path_has_symlink_parent(path) is yes then
            give back {ok: no, acquired: no, stale: no, owner: nothing, message: "cannot write lock " + path + ": parent path is a symlink"}
        end
        if files.exists(path) is yes then
            set al_existing_meta to nothing
            try
                set al_existing_meta to path.lstat(path)
            catch error
                set al_existing_meta to nothing
            end
            if is_record(al_existing_meta) then
                if al_existing_meta.is_symlink is yes then
                    give back {ok: no, acquired: no, stale: no, owner: nothing, message: "cannot write lock " + path + ": lock path is a symlink"}
                end
                if is_text(al_existing_meta.kind) and al_existing_meta.kind is not "file" then
                    give back {ok: no, acquired: no, stale: no, owner: nothing, message: "cannot write lock " + path + ": lock path is not a regular file"}
                end
            end
        end
        set al_payload to lock_payload(pid, session)
        set al_stale to no
        set al_attempt to 0
        while al_attempt < 4
            set al_attempt to al_attempt + 1
            set al_created to no
            try
                set al_created to files.create_exclusive(path, json.stringify(al_payload) + "\n")
            catch error of Error problem
                if files.exists(path) is no then
                    give back {ok: no, acquired: no, stale: al_stale, owner: al_payload, message: "cannot write lock " + path + ": " + to_text(problem.message)}
                end
            end
            if al_created is yes then
                give back lock_verify_acquired(path, session, al_payload, al_stale)
            end
            if files.exists(path) is no then
                give back {ok: no, acquired: no, stale: al_stale, owner: al_payload, message: "cannot write lock " + path + ": lock path is missing"}
            end
            set al_current to read_lock(path)
            set al_blocked_message to ""
            if al_current.ok is yes then
                set al_owner_pid to numeric_or(al_current.owner.pid, 0)
                if al_owner_pid > 0 then
                    if pid_alive(al_owner_pid, root) is yes then
                        set al_blocked_message to "another pass_manager command is already using " + path + " (pid " + to_text(al_owner_pid) + ")"
                    else
                        set al_stale to yes
                    end
                else
                    if lock_stale(path, root) is no then
                        set al_blocked_message to "vault lock " + path + " is held by an unknown process"
                    else
                        set al_stale to yes
                    end
                end
            else
                set al_stale to yes
            end
            if al_blocked_message is not "" then
                give back {ok: no, acquired: no, stale: no, owner: al_current.owner, message: al_blocked_message}
            end
            // Serialize stale-lock reclamation with an exclusive guard file so two
            // concurrent reclaimers cannot delete each other's fresh lock.
            set al_guard_path to path + ".reclaim"
            set al_guard_ok to no
            try
                set al_guard_ok to files.create_exclusive(al_guard_path, session + "\n")
            catch error
                set al_guard_ok to no
            end
            if al_guard_ok is no then
                // A crashed reclaimer may leave a stale guard; recover it only
                // when its owner is dead or its metadata is malformed/old.
                set al_guard_stale to yes
                if files.exists(al_guard_path) is yes then
                    set al_guard_read to read_lock(al_guard_path)
                    if al_guard_read.ok is yes then
                        set al_guard_pid to numeric_or(al_guard_read.owner.pid, 0)
                        if al_guard_pid > 0 then
                            if pid_alive(al_guard_pid, root) is yes then
                                set al_guard_stale to no
                            end
                        else
                            set al_guard_epoch to numeric_or(al_guard_read.owner.epoch, 0)
                            if lock_epoch_recent(al_guard_epoch, time.now().seconds) is yes then
                                set al_guard_stale to no
                            end
                        end
                    end
                end
                if al_guard_stale is yes then
                    remove_file_quiet(al_guard_path)
                else
                    give back {ok: no, acquired: no, stale: no, owner: al_payload, message: "another pass_manager command is currently reclaiming " + path}
                end
            else
                set al_reread to read_lock(path)
                set al_reread_fresh to no
                if al_reread.ok is yes then
                    set al_reread_pid to numeric_or(al_reread.owner.pid, 0)
                    if al_reread_pid > 0 and pid_alive(al_reread_pid, root) is yes then
                        set al_reread_fresh to yes
                    end
                    if al_reread_pid <= 0 and lock_stale(path, root) is no then
                        set al_reread_fresh to yes
                    end
                end
                if al_reread_fresh is yes then
                    remove_file_quiet(al_guard_path)
                    give back {ok: no, acquired: no, stale: no, owner: al_reread.owner, message: "another pass_manager command is already using " + path}
                end
                set al_delete_ok to yes
                try
                    files.delete(path)
                catch error
                    set al_delete_ok to no
                end
                if al_delete_ok is no then
                    remove_file_quiet(al_guard_path)
                    give back {ok: no, acquired: no, stale: al_stale, owner: al_payload, message: "cannot remove stale lock " + path}
                end
                set al_reclaimed to no
                try
                    set al_reclaimed to files.create_exclusive(path, json.stringify(al_payload) + "\n")
                catch error
                    set al_reclaimed to no
                end
                remove_file_quiet(al_guard_path)
                if al_reclaimed is yes then
                    give back lock_verify_acquired(path, session, al_payload, al_stale)
                end
            end
        end
        give back {ok: no, acquired: no, stale: al_stale, owner: al_payload, message: "cannot acquire lock " + path + ": concurrent lock contention"}
    end
    to release_lock(path, pid)
        if is_blank_text(path) then
            give back {ok: no, message: "no lock path given"}
        end
        if files.exists(path) is no then
            give back {ok: yes, message: ""}
        end
        if path_has_symlink_component(path) is yes then
            give back {ok: no, message: "cannot remove lock " + path + ": path is a symlink"}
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
        if is_finite_number(ri_bound) is no then
            give back {value: 0, state: ri_state}
        end
        if ri_bound <= 1 then
            give back {value: 0, state: ri_state}
        end
        if ri_bound > 4294967296 then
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
        give back {lowercase: yes, uppercase: yes, digits: yes, symbols: yes, ambiguous: yes}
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
            append("es_sets", SYMBOL_CHARS)
        end
        set es_allow_ambiguous to yes
        if "ambiguous" is in keys(es_options) then
            if es_options.ambiguous is no then
                set es_allow_ambiguous to no
            end
        end
        if es_allow_ambiguous is no then
            set es_filtered to []
            for each es_set in es_sets
                set es_clean to ""
                for each es_char in text_chars(es_set)
                    if contains(AMBIGUOUS_CHARS, es_char) is no then
                        set es_clean to es_clean + es_char
                    end
                end
                append("es_filtered", es_clean)
            end
            set es_sets to es_filtered
        end
        give back es_sets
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
        if is_finite_integer(gp_length) is no then
            give back {ok: no, error: "length must be a whole number"}
        end
        if gp_length < 1 then
            give back {ok: no, error: "length must be at least 1"}
        end
        if gp_length > MAX_PASSWORD_LENGTH then
            give back {ok: no, error: "length must not exceed " + to_text(MAX_PASSWORD_LENGTH)}
        end
        if not is_record(gp_options) then
            give back {ok: no, error: "generator options must be an object"}
        end
        set gp_seed_value to gp_seed
        if gp_seed_value is nothing then
            set gp_seed_value to random_hex(32)
        end
        set gp_state to drbg_new(gp_seed_value)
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
        set gp_available to []
        set gp_available_index to 0
        while gp_available_index < gp_length
            append("gp_available", gp_available_index)
            set gp_available_index to gp_available_index + 1
        end
        set gp_i to 0
        while gp_i < gp_required
            set gp_set_chars to text_chars(gp_sets[gp_i])
            set gp_position to random_index(gp_state, length(gp_available))
            set gp_state to gp_position.state
            set gp_slot to gp_available[gp_position.value]
            set gp_available to chain(take(gp_available, gp_position.value), skip(gp_available, gp_position.value + 1))
            set gp_choice to random_index(gp_state, length(gp_set_chars))
            set gp_state to gp_choice.state
            set gp_chars to list_with(gp_chars, gp_slot, gp_set_chars[gp_choice.value])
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
        set pir_bytes to bytes.from_text(pir_clean)
        set pir_length to length(pir_bytes)
        set pir_start to 0
        if pir_bytes[0] is 45 then
            set pir_start to 1
            if pir_length is 1 then
                give back {ok: no, value: 0, message: "expected a whole number"}
            end
        end
        set pir_index to pir_start
        while pir_index < pir_length
            set pir_byte to pir_bytes[pir_index]
            if pir_byte < 48 or pir_byte > 57 then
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
    to strip_line_endings(value)
        if not is_text(value) then
            give back value
        end
        set sle_bytes to bytes.from_text(value)
        set sle_end to length(sle_bytes)
        while sle_end > 0
            set sle_byte to sle_bytes[sle_end - 1]
            if sle_byte is 10 or sle_byte is 13 then
                set sle_end to sle_end - 1
            else
                give back bytes.text(byte_slice(sle_bytes, 0, sle_end))
            end
        end
        give back ""
    end
    to read_password_file(path, label)
        if is_blank_text(path) then
            give back {ok: no, value: "", message: label + " file path is required"}
        end
        if files.exists(path) is no then
            give back {ok: no, value: "", message: "cannot read " + label + " file: file not found"}
        end
        if path_is_directory(path) is yes then
            give back {ok: no, value: "", message: "cannot read " + label + " file: path is a directory"}
        end
        if path_is_special_device(path) is yes then
            give back {ok: no, value: "", message: "cannot read " + label + " file: path is not a regular file"}
        end
        set rpf_read to read_text_bounded(path, MAX_PASSWORD_FILE_CHARS)
        if rpf_read.ok is no then
            if rpf_read.category is "too_large" then
                give back {ok: no, value: "", message: label + " file is too large"}
            end
            give back {ok: no, value: "", message: "cannot read " + label + " file: " + rpf_read.message}
        end
        set rpf_value to strip_line_endings(rpf_read.text)
        if trim(rpf_value) is "" then
            give back {ok: no, value: "", message: label + " file must not be empty"}
        end
        give back {ok: yes, value: rpf_value, message: ""}
    end
    to apply_password_files(options)
        if options.password is not nothing and options.password_file is not nothing then
            give back {ok: no, options: options, message: "use only one of --password and --password-file"}
        end
        if options.new_password is not nothing and options.new_password_file is not nothing then
            give back {ok: no, options: options, message: "use only one of --new-password and --new-password-file"}
        end
        if options.password is nothing and options.password_file is not nothing then
            set apf_password to read_password_file(options.password_file, "master password")
            if apf_password.ok is no then
                give back {ok: no, options: options, message: apf_password.message}
            end
            set options.password to apf_password.value
        end
        if options.new_password is nothing and options.new_password_file is not nothing then
            set apf_new to read_password_file(options.new_password_file, "new master password")
            if apf_new.ok is no then
                give back {ok: no, options: options, message: apf_new.message}
            end
            set options.new_password to apf_new.value
        end
        give back {ok: yes, options: options, message: ""}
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
        if text_too_long(options.password, MAX_MASTER_PASSWORD_CHARS) is yes then
            give back {ok: no, value: "", message: "master password must not exceed " + to_text(MAX_MASTER_PASSWORD_CHARS) + " bytes"}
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
        give back "pass_manager - encrypted vault manager with a password generator\n\nUsage:\n  rb run src/pass_manager.rb [--file VAULT] [--password MASTER] <command> [options]\n\nCommands:\n  init                                Create a new vault (requires --password)\n  check                               Verify the master password\n  add NAME [USERNAME] [SECRET]        Add an entry (or use --username/--secret/--notes/--url)\n  import FILE [--force]               Merge entries from a JSON list into the vault\n  get NAME                            Show one entry\n  list                                List entry names\n  search TEXT                         Search names, usernames, and notes\n  duplicate OLD NEW                   Copy an entry under a new name\n  remove NAME                         Delete an entry\n  rename OLD NEW                      Rename an entry\n  update NAME [--username U] [--secret S] [--notes N] [--url URL]\n                                      Update selected entry fields\n  passwd [OLD] [NEW]                  Change the master password\n  stats                               Show the entry count\n  audit                               Report weak and reused passwords\n  export                              Print all decrypted entries as JSON\n  generate LENGTH [SEED]              Generate a password\n  info                                Show vault metadata and backup/lock state\n  backup [FILE]                       Copy the vault to FILE or VAULT.bak\n  recover                             Restore VAULT.bak if the vault is missing or corrupt\n  restore [FILE] [--force]            Restore FILE or VAULT.bak over the vault\n  version                             Show the version\n  help                                Show this help\n\nGlobal options:\n  --file VAULT | -f VAULT            Use VAULT instead of .pass_manager.vault.json\n  --password MASTER | -p MASTER      Master password\n  --password-file FILE               Read the master password from FILE\n  --new-password NEW                 New master password for passwd\n  --new-password-file FILE           Read the new master password from FILE\n  --json                             Machine-readable output for get/list/search/stats/audit/export/info/import\n  --quiet | -q                       Suppress normal output\n  --no-lock                          Skip the cooperative vault lock\n  --dry-run                          Validate a mutation without saving the vault\n  --force                            Replace an existing vault on init, overwrite imported entries, or restore over a valid vault\n  --iterations N                     PBKDF2-style rounds for init (default 4096, max 4096)\n  --seed N                           Deterministic seed for generate\n  --length N                         Alternate way to set generate length\n  --notes TEXT                       Entry notes\n  --url URL                          Entry URL\n  --username USER | -u USER          Entry username\n  --secret SECRET                    Entry password\n  --no-lowercase                     Disable lowercase characters in generate\n  --no-uppercase                     Disable uppercase characters in generate\n  --no-digits                        Disable digits in generate\n  --no-symbols                       Disable symbols in generate\n  --no-ambiguous                     Exclude look-alike characters (0Oo1lI) in generate\n  --                                 End option parsing for literal dash arguments\n\nVault writes are atomic and guarded by a cooperative lock file, and the previous\nvault is kept as VAULT.bak for recovery. The default vault is\n.pass_manager.vault.json."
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
        if "url" is in keys(entry) then
            if is_text(entry.url) then
                append("fe_lines", "url: " + sanitize_text(entry.url))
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
    to entry_summaries(entries)
        set ess_summaries to []
        for each ess_entry in entries
            append("ess_summaries", entry_summary(ess_entry))
        end
        give back ess_summaries
    end
    to entry_without_password(entry)
        set ewp_entry to {name: sanitize_text(entry.name)}
        if "username" is in keys(entry) then
            if is_text(entry.username) then
                set ewp_entry.username to sanitize_text(entry.username)
            end
        end
        if "notes" is in keys(entry) then
            if is_text(entry.notes) then
                set ewp_entry.notes to sanitize_text(entry.notes)
            end
        end
        if "url" is in keys(entry) then
            if is_text(entry.url) then
                set ewp_entry.url to sanitize_text(entry.url)
            end
        end
        give back ewp_entry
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
        if options.url is not nothing then
            set paa_entry.url to options.url
        end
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
        if options.url is not nothing then
            set pua_fields.url to options.url
        end
        if length(keys(pua_fields)) is 0 then
            give back {ok: no, name: "", fields: nothing, message: "nothing to update (use --username, --secret, --notes, or --url)"}
        end
        give back {ok: yes, name: pua_name.value, fields: pua_fields, message: ""}
    end
    to vault_info(path, root)
        set vi_info to {path: path, exists: no, version: nothing, iterations: nothing, entries: nothing, backup: no, lock: no, lock_owner: nothing, error: ""}
        if files.exists(path) is no then
            set vi_info.error to "vault not found"
            if files.exists(path + BACKUP_SUFFIX) is yes then
                set vi_info.backup to yes
            end
            give back vi_info
        end
        set vi_info.exists to yes
        set vi_loaded to load_vault(path)
        if vi_loaded.ok is yes then
            set vi_info.version to vi_loaded.vault.version
            set vi_info.iterations to vi_loaded.vault.iterations
            set vi_info.entries to length(vi_loaded.vault.entries)
        else
            set vi_info.error to vi_loaded.error
        end
        if files.exists(path + BACKUP_SUFFIX) is yes then
            set vi_info.backup to yes
        end
        set vi_lock to lock_status(default_lock_path(path), root)
        if vi_lock.held is yes then
            set vi_info.lock to yes
            set vi_info.lock_owner to vi_lock.owner
        end
        give back vi_info
    end
    to format_vault_info(info)
        set fvi_lines to ["Path: " + sanitize_text(info.path)]
        if info.exists is no then
            append("fvi_lines", "Status: missing")
        else
            append("fvi_lines", "Status: present")
            if info.error is not "" then
                append("fvi_lines", "Problem: " + sanitize_text(info.error))
            else
                append("fvi_lines", "Version: " + to_text(info.version))
                append("fvi_lines", "Iterations: " + to_text(info.iterations))
                append("fvi_lines", "Entries: " + to_text(info.entries))
            end
        end
        if info.backup is yes then
            append("fvi_lines", "Backup: present")
        else
            append("fvi_lines", "Backup: absent")
        end
        if info.lock is yes then
            set fvi_owner to ""
            if is_record(info.lock_owner) then
                if is_number(info.lock_owner.pid) then
                    set fvi_owner to to_text(math.floor(info.lock_owner.pid))
                end
            end
            if fvi_owner is "" then
                append("fvi_lines", "Lock: held")
            else
                append("fvi_lines", "Lock: held by pid " + fvi_owner)
            end
        else
            append("fvi_lines", "Lock: free")
        end
        give back join(fvi_lines, "\n")
    end
    to read_import_text(path)
        if is_blank_text(path) then
            give back {ok: no, text: "", message: "import file path is required"}
        end
        if files.exists(path) is no then
            give back {ok: no, text: "", message: "import file not found: " + path}
        end
        if path_is_directory(path) is yes then
            give back {ok: no, text: "", message: "cannot read import file: path is a directory"}
        end
        if path_is_special_device(path) is yes then
            give back {ok: no, text: "", message: "cannot read import file: path is not a regular file"}
        end
        set rit_read to read_text_bounded(path, MAX_VAULT_CHARS)
        if rit_read.ok is no then
            if rit_read.category is "too_large" then
                give back {ok: no, text: "", message: "import file is too large: " + path}
            end
            give back {ok: no, text: "", message: "cannot read import file: " + rit_read.message}
        end
        set rit_text to rit_read.text
        set rit_bom to bytes.text([239, 187, 191])
        if starts_with(rit_text, rit_bom) then
            set rit_text to text.slice(rit_text, 1, length(rit_text) - 1)
        end
        give back {ok: yes, text: rit_text, message: ""}
    end
    to handle_info(path, arguments, options)
        if length(arguments) > 1 then
            give back command_error(nothing, "info takes no arguments")
        end
        set hi_info to vault_info(path, "/proc")
        if options.json is yes then
            give back command_success(nothing, json.stringify(hi_info), no)
        end
        give back command_success(nothing, format_vault_info(hi_info), no)
    end
    to handle_import(vault, arguments, options)
        if length(arguments) > 2 then
            give back command_error(nothing, "import takes a single file argument")
        end
        set hi_name to require_argument(arguments, 1, "import file")
        if hi_name.ok is no then
            give back command_error(nothing, hi_name.message)
        end
        if options.literal is no then
            set hi_option_error to reject_option_tokens(arguments, 2, "import")
            if hi_option_error is not "" then
                give back command_error(nothing, hi_option_error)
            end
        end
        set hi_password to cli_password(options)
        if hi_password.ok is no then
            give back command_error(nothing, hi_password.message)
        end
        set hi_read to read_import_text(hi_name.value)
        if hi_read.ok is no then
            give back command_error(nothing, hi_read.message)
        end
        set hi_raw to nothing
        try
            set hi_raw to json.parse(hi_read.text)
        catch error of Error problem
            give back command_error(nothing, "cannot import: " + to_text(problem.message))
        end
        if not is_list(hi_raw) then
            give back command_error(nothing, "cannot import: file must contain a JSON list of entries")
        end
        set hi_imported to vault_import(vault, hi_password.value, hi_raw, options.force)
        if hi_imported.ok is no then
            give back command_error(nothing, hi_imported.error)
        end
        set hi_output to "Imported " + to_text(length(hi_raw)) + " entries (" + to_text(hi_imported.added) + " new, " + to_text(hi_imported.updated) + " updated)"
        if options.dry_run is yes then
            set hi_output to "Would import " + to_text(length(hi_raw)) + " entries (" + to_text(hi_imported.added) + " new, " + to_text(hi_imported.updated) + " updated)"
        end
        if options.json is yes then
            set hi_output to json.stringify({ok: yes, added: hi_imported.added, updated: hi_imported.updated, total: length(hi_imported.vault.entries)})
        end
        set hi_changed to no
        if hi_imported.added + hi_imported.updated > 0 then
            set hi_changed to yes
        end
        give back command_success(hi_imported.vault, hi_output, hi_changed)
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
        if hi_vault is nothing then
            give back command_error(nothing, "invalid vault parameters")
        end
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
        set hg_length to parse_integer_range(hg_length_token, 1, MAX_PASSWORD_LENGTH)
        if hg_length.ok is no then
            give back command_error(nothing, "password length must be a whole number from 1 to " + to_text(MAX_PASSWORD_LENGTH))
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
        set hg_options to {lowercase: options.lowercase, uppercase: options.uppercase, digits: options.digits, symbols: options.symbols, ambiguous: options.ambiguous}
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
        if options.dry_run is yes then
            set hb_source to path
            set hb_destination to path + BACKUP_SUFFIX
            if length(arguments) > 1 then
                set hb_destination to arguments[1]
            end
            if files.exists(hb_source) is no then
                give back command_error(nothing, "vault not found: " + hb_source)
            end
            if path_is_directory(hb_source) is yes then
                give back command_error(nothing, "cannot back up vault: path is a directory")
            end
            if path_is_special_device(hb_source) is yes then
                give back command_error(nothing, "cannot back up vault: path is not a regular file")
            end
            if same_path(hb_source, hb_destination) is yes then
                give back command_error(nothing, "cannot copy vault: source and destination are the same path")
            end
            give back command_success(nothing, "Would back up " + hb_source + " to " + hb_destination, no)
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
        if options.password is nothing then
            give back command_error(nothing, "recover: master password is required")
        end
        if not is_text(options.password) then
            give back command_error(nothing, "recover: master password must be text")
        end
        if trim(options.password) is "" then
            give back command_error(nothing, "recover: master password must not be empty")
        end
        if options.dry_run is yes then
            set hr_primary to load_vault(path)
            if hr_primary.ok is yes then
                give back command_success(hr_primary.vault, "Vault is intact.", no)
            end
            if hr_primary.kind is "parse" or hr_primary.kind is "schema" or hr_primary.kind is "integrity" then
                give back command_success(nothing, "Would quarantine corrupt vault: " + path, no)
            end
            if hr_primary.kind is "missing" then
                if files.exists(path + BACKUP_SUFFIX) is yes then
                    give back command_success(nothing, "Would restore missing vault from " + path + BACKUP_SUFFIX, no)
                end
            end
            give back command_error(nothing, hr_primary.error)
        end
        if files.exists(path) is no then
            if files.exists(path + BACKUP_SUFFIX) is yes then
                set hr_restored to restore_vault_file(path + BACKUP_SUFFIX, path, options.password)
                if hr_restored.ok is no then
                    give back command_error(nothing, hr_restored.error)
                end
                give back command_success(nothing, "Recovered vault from backup to " + path, yes)
            end
        end
        if options.password is not nothing then
            set hr_loaded to load_vault_with_recovery_auth(path, options.password)
        else
            set hr_loaded to load_vault_with_recovery(path)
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
    to handle_restore(path, arguments, options)
        if length(arguments) > 2 then
            give back command_error(nothing, "too many arguments for restore")
        end
        set hres_source to path + BACKUP_SUFFIX
        if length(arguments) > 1 then
            set hres_source to arguments[1]
        end
        set hres_primary to load_vault(path)
        if hres_primary.ok is yes and options.force is no then
            give back command_error(nothing, "vault is intact: " + path + " (use --force to restore over it)")
        end
        if options.dry_run is yes then
            if same_path(hres_source, path) is yes then
                give back command_error(nothing, "cannot restore: backup and vault paths are the same")
            end
            set hres_loaded to load_vault(hres_source)
            if hres_loaded.ok is no then
                give back command_error(nothing, "cannot restore: " + hres_loaded.error)
            end
            if options.password is nothing then
                give back command_error(nothing, "cannot restore: master password is required")
            end
            if not is_text(options.password) then
                give back command_error(nothing, "cannot restore: master password must be text")
            end
            if trim(options.password) is "" then
                give back command_error(nothing, "cannot restore: master password must not be empty")
            end
            set hres_auth to vault_auth_error(hres_loaded.vault, options.password)
            if hres_auth is not "" then
                give back command_error(nothing, "cannot restore: " + hres_auth)
            end
            give back command_success(hres_loaded.vault, "Would restore vault from " + hres_source + " to " + path, no)
        end
        set hres_result to restore_vault_file(hres_source, path, options.password)
        if hres_result.ok is no then
            give back command_error(nothing, hres_result.error)
        end
        give back command_success(nothing, "Restored vault from " + hres_source + " to " + path, yes)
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
        if dl_command is "import" then
            give back handle_import(vault, arguments, options)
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
        if dl_command is "duplicate" or dl_command is "copy" or dl_command is "clone" then
            if length(arguments) is not 3 then
                give back command_error(vault, "duplicate needs a source and a target entry name")
            end
            if options.literal is no then
                set dl_dup_option_error to reject_option_tokens(arguments, 1, "duplicate")
                if dl_dup_option_error is not "" then
                    give back command_error(vault, dl_dup_option_error)
                end
            end
            set dl_duplicated to vault_duplicate(vault, dl_password.value, arguments[1], arguments[2])
            if dl_duplicated.ok is no then
                give back command_error(vault, dl_duplicated.error)
            end
            set dl_output to "Duplicated entry: " + sanitize_text(arguments[1]) + " -> " + sanitize_text(arguments[2])
            if options.json is yes then
                set dl_output to json.stringify({ok: yes, source: arguments[1], name: arguments[2]})
            end
            give back command_success(dl_duplicated.vault, dl_output, yes)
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
                give back command_success(vault, json.stringify(entry_summaries(dl_listed.entries)), no)
            end
            give back command_success(vault, join(entry_names(dl_listed.entries), "\n"), no)
        end
        if dl_command is "search" or dl_command is "find" then
            if length(arguments) < 2 then
                give back command_error(vault, "search needs some text")
            end
            if options.literal is no then
                set dl_search_option_error to reject_option_tokens(arguments, 1, "search")
                if dl_search_option_error is not "" then
                    give back command_error(vault, dl_search_option_error)
                end
            end
            set dl_query to trim(join(skip(arguments, 1), " "))
            if dl_query is "" then
                give back command_error(vault, "search needs some text")
            end
            set dl_searched to vault_search(vault, dl_password.value, dl_query)
            if dl_searched.ok is no then
                give back command_error(vault, dl_searched.error)
            end
            if options.json is yes then
                give back command_success(vault, json.stringify(entry_summaries(dl_searched.entries)), no)
            end
            give back command_success(vault, join(entry_names(dl_searched.entries), "\n"), no)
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
                set dl_output to json.stringify(entry_without_password(dl_updated.entry))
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
        if dl_command is "audit" then
            if length(arguments) > 1 then
                give back command_error(vault, "audit takes no arguments")
            end
            set dl_audit to vault_audit(vault, dl_password.value)
            if dl_audit.ok is no then
                give back command_error(vault, dl_audit.error)
            end
            if options.json is yes then
                give back command_success(vault, json.stringify({total: dl_audit.total, weak_count: dl_audit.weak_count, reused_count: dl_audit.reused_count, weak: dl_audit.weak, reused: dl_audit.reused}), no)
            end
            set dl_audit_output to "Audit: " + to_text(dl_audit.total) + " entries, " + to_text(dl_audit.weak_count) + " weak, " + to_text(dl_audit.reused_count) + " reused groups"
            if dl_audit.weak_count > 0 then
                set dl_audit_output to dl_audit_output + "\nWeak passwords:"
                for each dl_weak in dl_audit.weak
                    set dl_audit_output to dl_audit_output + "\n  " + dl_weak.name + " (" + to_text(dl_weak.bits) + " bits, " + dl_weak.label + ")"
                end
            end
            if dl_audit.reused_count > 0 then
                set dl_audit_output to dl_audit_output + "\nReused passwords:"
                for each dl_group in dl_audit.reused
                    set dl_audit_output to dl_audit_output + "\n  " + join(dl_group.names, ", ")
                end
            end
            give back command_success(vault, dl_audit_output, no)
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
        give back {file: nothing, password: nothing, password_file: nothing, new_password: nothing, new_password_file: nothing, json: no, quiet: no, lock: yes, dry_run: no, force: no, literal: no, iterations: nothing, seed: nothing, length: nothing, notes: nothing, username: nothing, secret: nothing, url: nothing, lowercase: yes, uppercase: yes, digits: yes, symbols: yes, ambiguous: yes}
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
            else if pco_token is "--password-file" then
                if pco_index + 1 >= length(arguments) then
                    give back {ok: no, options: pco_options, args: pco_rest, message: "--password-file needs a path."}
                end
                set pco_options.password_file to arguments[pco_index + 1]
                set pco_index to pco_index + 2
            else if starts_with(pco_token, "--password-file=") then
                set pco_options.password_file to text.slice(pco_token, 16, length(pco_token) - 16)
                set pco_index to pco_index + 1
            else if pco_token is "--new-password-file" then
                if pco_index + 1 >= length(arguments) then
                    give back {ok: no, options: pco_options, args: pco_rest, message: "--new-password-file needs a path."}
                end
                set pco_options.new_password_file to arguments[pco_index + 1]
                set pco_index to pco_index + 2
            else if starts_with(pco_token, "--new-password-file=") then
                set pco_options.new_password_file to text.slice(pco_token, 20, length(pco_token) - 20)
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
                set pco_length to parse_integer_range(arguments[pco_index + 1], 1, MAX_PASSWORD_LENGTH)
                if pco_length.ok is no then
                    give back {ok: no, options: pco_options, args: pco_rest, message: "--length must be a whole number from 1 to " + to_text(MAX_PASSWORD_LENGTH)}
                end
                set pco_options.length to pco_length.value
                set pco_index to pco_index + 2
            else if starts_with(pco_token, "--length=") then
                set pco_length to parse_integer_range(text.slice(pco_token, 9, length(pco_token) - 9), 1, MAX_PASSWORD_LENGTH)
                if pco_length.ok is no then
                    give back {ok: no, options: pco_options, args: pco_rest, message: "--length must be a whole number from 1 to " + to_text(MAX_PASSWORD_LENGTH)}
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
            else if pco_token is "--url" then
                if pco_index + 1 >= length(arguments) then
                    give back {ok: no, options: pco_options, args: pco_rest, message: "--url needs a value."}
                end
                set pco_options.url to arguments[pco_index + 1]
                set pco_index to pco_index + 2
            else if starts_with(pco_token, "--url=") then
                set pco_options.url to text.slice(pco_token, 6, length(pco_token) - 6)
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
            else if pco_token is "--no-ambiguous" then
                set pco_options.ambiguous to no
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
        if rcl_command is "restore" then
            give back handle_restore(path, arguments, options)
        end
        if rcl_command is "info" then
            give back handle_info(path, arguments, options)
        end
        if options.password is nothing then
            set rcl_primary to load_vault(path)
            if rcl_primary.ok is yes then
                set rcl_loaded to {ok: yes, vault: rcl_primary.vault, recovered: no, source: "primary", quarantine: "", backup: "", message: ""}
            else
                set rcl_loaded to {ok: no, vault: nothing, recovered: no, source: "", quarantine: "", backup: path + BACKUP_SUFFIX, message: rcl_primary.error}
            end
        else
            set rcl_loaded to load_vault_with_recovery_auth(path, options.password)
        end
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
            if options.lock is yes then
                if "lock_session" is in keys(options) then
                    set rcl_pre_lock to read_lock(default_lock_path(path))
                    set rcl_pre_session to ""
                    if rcl_pre_lock.ok is yes then
                        if is_record(rcl_pre_lock.owner) then
                            if is_text(rcl_pre_lock.owner.session) then
                                set rcl_pre_session to rcl_pre_lock.owner.session
                            end
                        end
                    end
                    if rcl_pre_session is not options.lock_session then
                        give back {ok: no, vault: rcl_result.vault, output: rcl_result.output, changed: no, warnings: rcl_warnings, message: "lock was lost before save completed"}
                    end
                end
            end
            set rcl_saved to save_vault_with_backup(rcl_result.vault, path)
            if rcl_saved.ok is no then
                give back {ok: no, vault: rcl_result.vault, output: rcl_result.output, changed: no, warnings: rcl_warnings, message: rcl_saved.error}
            end
            if options.lock is yes then
                if "lock_session" is in keys(options) then
                    set rcl_lock_now to read_lock(default_lock_path(path))
                    if rcl_lock_now.ok is no then
                        give back {ok: no, vault: rcl_result.vault, output: rcl_result.output, changed: yes, warnings: rcl_warnings, message: "lock was lost before save completed"}
                    end
                    set rcl_lock_session to ""
                    if is_record(rcl_lock_now.owner) then
                        if is_text(rcl_lock_now.owner.session) then
                            set rcl_lock_session to rcl_lock_now.owner.session
                        end
                    end
                    if rcl_lock_session is not options.lock_session then
                        give back {ok: no, vault: rcl_result.vault, output: rcl_result.output, changed: yes, warnings: rcl_warnings, message: "lock was lost before save completed"}
                    end
                end
            end
        end
        set rcl_result.warnings to chain(rcl_warnings, rcl_result.warnings)
        give back rcl_result
    end
    to run_command_with_options(path, arguments, now, options)
        if is_blank_text(path) then
            give back {ok: no, vault: nothing, output: "", changed: no, warnings: [], message: "no vault path given"}
        end
        set rcw_files to apply_password_files(options)
        if rcw_files.ok is no then
            give back {ok: no, vault: nothing, output: "", changed: no, warnings: [], message: rcw_files.message}
        end
        set options to rcw_files.options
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
        if rcw_command is "info" then
            set rcw_use_lock to no
        end
        set rcw_session to new_session(rcw_pid)
        if rcw_use_lock is yes then
            set rcw_acquired to acquire_lock(rcw_lock_path, rcw_pid, rcw_session, "/proc")
            if rcw_acquired.ok is no then
                give back {ok: no, vault: nothing, output: "", changed: no, warnings: [], message: rcw_acquired.message}
            end
            set options.lock_session to rcw_session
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
            console.error("Error: " + sanitize_text(mn_parsed.message))
            give back nothing
        end
        set mn_path to DEFAULT_VAULT_PATH
        if mn_parsed.options.file is not nothing then
            set mn_path to mn_parsed.options.file
        end
        set mn_result to run_command_with_options(mn_path, mn_parsed.args, time.now().seconds, mn_parsed.options)
        if mn_result.ok is yes then
            if mn_result.output is not "" and mn_parsed.options.quiet is no then
                say sanitize_multiline_text(mn_result.output)
            end
            if mn_parsed.options.quiet is no then
                for each mn_warning in mn_result.warnings
                    console.error("Warning: " + sanitize_text(mn_warning))
                end
            end
        else
            console.error("Error: " + sanitize_text(mn_result.message))
            for each mn_warning in mn_result.warnings
                console.error("Warning: " + sanitize_text(mn_warning))
            end
        end
        give back nothing
    end
    export all
end
PassManager.main(sys.argv())
