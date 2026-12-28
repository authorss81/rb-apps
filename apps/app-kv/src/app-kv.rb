import sys
module AppKv
    constant FORMAT_VERSION to 1
    constant DEFAULT_PATH to ".app-kv.wal"
    constant BACKUP_FORMAT to "app-kv-backup"
    constant OP_PUT to "put"
    constant OP_DELETE to "delete"
    constant OP_BATCH to "batch"
    constant APP_NAME to "app-kv"
    constant APP_VERSION to "0.1.0"
    constant LOCK_SUFFIX to ".lock"
    constant MAX_SAFE_INTEGER to 9007199254740991
    constant MAX_CLOCK_SKEW_SECONDS to 0
    constant MAX_LOCK_PID to 2147483647
    constant MAX_LOCK_BEATS to 1000000000
    constant MAX_LOCK_BYTES to 65536
    constant MAX_KEY_LENGTH to 1024
    constant MAX_VALUE_LENGTH to 65536
    constant MAX_BATCH_OPS to 4096
    constant MAX_BATCH_TOTAL_BYTES to 1048576
    constant MAX_RECORD_BYTES to 1048576
    constant MAX_WAL_RECORDS to 262144
    constant MAX_WAL_BYTES to 67108864
    constant MAX_BACKUP_BYTES to 67108864
    constant HMAC_ENV_NAME to "APP_KV_HMAC_KEY"
    to is_finite_number(ifn_value)
        if not is_number(ifn_value) then
            give back no
        end
        if ifn_value != ifn_value then
            give back no
        end
        if ifn_value > MAX_SAFE_INTEGER or ifn_value < -MAX_SAFE_INTEGER then
            give back no
        end
        give back yes
    end
    to is_whole_number(iwn_value)
        if not is_finite_number(iwn_value) then
            give back no
        end
        give back floor(iwn_value) is iwn_value
    end
    to value_or(vo_value, vo_fallback)
        if is_number(vo_value) then
            give back vo_value
        end
        give back vo_fallback
    end
    to field_or(fo_record, fo_name, fo_fallback)
        if not is_record(fo_record) then
            give back fo_fallback
        end
        for each fo_key in keys(fo_record)
            if fo_key is fo_name then
                set fo_found to collections.field(fo_record, fo_key)
                if fo_found is not nothing then
                    give back fo_found
                end
                give back fo_fallback
            end
        end
        give back fo_fallback
    end
    to is_key(ik_key)
        if not is_text(ik_key) then
            give back no
        end
        if trim(ik_key) is "" then
            give back no
        end
        if length(ik_key) > MAX_KEY_LENGTH then
            give back no
        end
        if regex.is_match(ik_key, "[\u0000-\u001F\u007F]") then
            give back no
        end
        give back yes
    end
    to is_value(iv_value)
        if not is_text(iv_value) then
            give back no
        end
        if length(iv_value) > MAX_VALUE_LENGTH then
            give back no
        end
        give back yes
    end
    to escape_output(eo_text)
        if not is_text(eo_text) then
            give back ""
        end
        set eo_out to text.replace(eo_text, "\\", "\\\\")
        set eo_out to text.replace(eo_out, "\n", "\\n")
        set eo_out to text.replace(eo_out, "\r", "\\r")
        set eo_out to text.replace(eo_out, "\t", "\\t")
        set eo_out to text.replace(eo_out, "\u0000", "\\0")
        set eo_controls to [["\u0001", "\\u0001"], ["\u0002", "\\u0002"], ["\u0003", "\\u0003"], ["\u0004", "\\u0004"], ["\u0005", "\\u0005"], ["\u0006", "\\u0006"], ["\u0007", "\\u0007"], ["\u0008", "\\u0008"], ["\u000B", "\\u000B"], ["\u000C", "\\u000C"], ["\u000E", "\\u000E"], ["\u000F", "\\u000F"], ["\u0010", "\\u0010"], ["\u0011", "\\u0011"], ["\u0012", "\\u0012"], ["\u0013", "\\u0013"], ["\u0014", "\\u0014"], ["\u0015", "\\u0015"], ["\u0016", "\\u0016"], ["\u0017", "\\u0017"], ["\u0018", "\\u0018"], ["\u0019", "\\u0019"], ["\u001A", "\\u001A"], ["\u001B", "\\u001B"], ["\u001C", "\\u001C"], ["\u001D", "\\u001D"], ["\u001E", "\\u001E"], ["\u001F", "\\u001F"], ["\u007F", "\\u007F"]]
        for each eo_pair in eo_controls
            set eo_out to text.replace(eo_out, eo_pair[0], eo_pair[1])
        end
        give back eo_out
    end
    to op_valid(ov_op)
        if not is_record(ov_op) then
            give back {ok: no, message: "operation is not an object"}
        end
        if not is_text(ov_op.op) then
            give back {ok: no, message: "operation has no op field"}
        end
        if ov_op.op is OP_PUT then
            if not is_key(ov_op.key) then
                give back {ok: no, message: "put operation has an invalid key"}
            end
            if not is_value(ov_op.value) then
                give back {ok: no, message: "put operation has an invalid value"}
            end
            give back {ok: yes, message: ""}
        end
        if ov_op.op is OP_DELETE then
            if not is_key(ov_op.key) then
                give back {ok: no, message: "delete operation has an invalid key"}
            end
            give back {ok: yes, message: ""}
        end
        give back {ok: no, message: "unknown operation: " + to_text(ov_op.op)}
    end
    to ops_valid(os_ops)
        if not is_list(os_ops) then
            give back {ok: no, message: "batch operations are not a list"}
        end
        if length(os_ops) > MAX_BATCH_OPS then
            give back {ok: no, message: "batch has too many operations (max " + to_text(MAX_BATCH_OPS) + ")"}
        end
        set os_value_bytes to 0
        for each os_op in os_ops
            set os_checked to op_valid(os_op)
            if os_checked.ok is no then
                give back os_checked
            end
            if os_op.op is OP_PUT then
                set os_value_bytes to os_value_bytes + length(bytes.from_text(os_op.value))
                if os_value_bytes > MAX_BATCH_TOTAL_BYTES then
                    give back {ok: no, message: "batch total value size is too large (max " + to_text(MAX_BATCH_TOTAL_BYTES) + " bytes)"}
                end
            end
        end
        give back {ok: yes, message: ""}
    end
    to record_valid(rv_record)
        if not is_record(rv_record) then
            give back {ok: no, message: "record is not an object"}
        end
        set rv_v to field_or(rv_record, "v", nothing)
        if not is_whole_number(rv_v) then
            give back {ok: no, message: "record has no format version"}
        end
        if rv_v is not FORMAT_VERSION then
            give back {ok: no, message: "unsupported format version: " + to_text(rv_v)}
        end
        set rv_seq to field_or(rv_record, "seq", nothing)
        if not is_whole_number(rv_seq) then
            give back {ok: no, message: "record has no sequence number"}
        end
        if rv_seq < 1 then
            give back {ok: no, message: "record sequence must be positive"}
        end
        if rv_seq >= MAX_SAFE_INTEGER then
            give back {ok: no, message: "record sequence is out of range"}
        end
        set rv_gen to field_or(rv_record, "gen", nothing)
        if rv_gen is not nothing then
            if not is_finite_number(rv_gen) then
                give back {ok: no, message: "record compaction epoch must be a number"}
            end
            if rv_gen < 0 then
                give back {ok: no, message: "record compaction epoch must not be negative"}
            end
            if floor(rv_gen) is not rv_gen then
                give back {ok: no, message: "record compaction epoch must be a whole number"}
            end
            if rv_gen > MAX_SAFE_INTEGER then
                give back {ok: no, message: "record compaction epoch is out of range"}
            end
        end
        set rv_op to field_or(rv_record, "op", nothing)
        if not is_text(rv_op) then
            give back {ok: no, message: "record has no operation"}
        end
        if rv_op is OP_PUT then
            if not is_key(field_or(rv_record, "key", nothing)) then
                give back {ok: no, message: "put record has an invalid key"}
            end
            if not is_value(field_or(rv_record, "value", nothing)) then
                give back {ok: no, message: "put record has an invalid value"}
            end
            give back {ok: yes, message: ""}
        end
        if rv_op is OP_DELETE then
            if not is_key(field_or(rv_record, "key", nothing)) then
                give back {ok: no, message: "delete record has an invalid key"}
            end
            give back {ok: yes, message: ""}
        end
        if rv_op is OP_BATCH then
            give back ops_valid(field_or(rv_record, "ops", nothing))
        end
        give back {ok: no, message: "unknown record operation: " + to_text(rv_op)}
    end
    to current_pid(cp_root)
        set cp_text to ""
        try
            set cp_text to files.read(cp_root + "/self/stat")
        catch error of Error cp_problem
            give back 0
        end
        if starts_with(cp_text, "\uFEFF") then
            set cp_text to text.slice(cp_text, 1, length(cp_text) - 1)
        end
        set cp_text to trim(cp_text)
        set cp_prefix to ""
        set cp_open to text.index_of(cp_text, "(")
        if cp_open is not nothing and cp_open > 0 then
            set cp_prefix to trim(text.slice(cp_text, 0, cp_open))
        else
            set cp_space to text.index_of(cp_text, " ")
            if cp_space is nothing then
                give back 0
            end
            set cp_prefix to trim(text.slice(cp_text, 0, cp_space))
        end
        if cp_prefix is "" then
            give back 0
        end
        set cp_value to 0
        try
            set cp_value to to_number(cp_prefix)
        catch error of Error cp_error
            give back 0
        end
        if not is_whole_number(cp_value) then
            give back 0
        end
        if cp_value <= 0 or cp_value > MAX_LOCK_PID then
            give back 0
        end
        give back cp_value
    end
    to unique_temp_path(utp_base, utp_tag)
        if not is_text(utp_base) then
            give back ""
        end
        if trim(utp_base) is "" then
            give back ""
        end
        set utp_now to time.now()
        set utp_seed to to_text(current_pid("/proc")) + "." + to_text(utp_now.seconds) + "." + to_text(utp_now.nanoseconds)
        set utp_counter to 0
        set utp_candidate to utp_base + "." + to_text(utp_tag) + "." + utp_seed
        while files.exists(utp_candidate) and utp_counter < 100
            set utp_counter to utp_counter + 1
            set utp_candidate to utp_base + "." + to_text(utp_tag) + "." + utp_seed + "." + to_text(utp_counter)
        end
        if files.exists(utp_candidate) then
            give back ""
        end
        give back utp_candidate
    end
    to remove_file_quiet(rfq_path)
        if not is_text(rfq_path) then
            give back nothing
        end
        if trim(rfq_path) is "" then
            give back nothing
        end
        if files.exists(rfq_path) then
            try
                files.delete(rfq_path)
            catch error
                give back nothing
            end
        end
        give back nothing
    end
    to xor_byte(xb_a, xb_b)
        set xb_left_a to xb_a
        set xb_left_b to xb_b
        set xb_result to 0
        set xb_bit to 1
        while xb_bit <= 128
            set xb_bit_a to xb_left_a % 2
            set xb_bit_b to xb_left_b % 2
            if xb_bit_a is not xb_bit_b then
                set xb_result to xb_result + xb_bit
            end
            set xb_left_a to floor(xb_left_a / 2)
            set xb_left_b to floor(xb_left_b / 2)
            set xb_bit to xb_bit * 2
        end
        give back xb_result
    end
    to hmac_sha256_hex(hm_key, hm_message)
        set hm_block to 64
        set hm_key_bytes to bytes.from_text(hm_key)
        if length(hm_key_bytes) > hm_block then
            set hm_key_bytes to hex.decode(hash.sha256(hm_key_bytes))
        end
        set hm_i to 0
        set hm_ipad to []
        set hm_opad to []
        while hm_i < hm_block
            set hm_byte to 0
            if hm_i < length(hm_key_bytes) then
                set hm_byte to hm_key_bytes[hm_i]
            end
            set hm_ipad to push(hm_ipad, xor_byte(hm_byte, 54))
            set hm_opad to push(hm_opad, xor_byte(hm_byte, 92))
            set hm_i to hm_i + 1
        end
        set hm_msg_bytes to bytes.from_text(hm_message)
        set hm_j to 0
        while hm_j < length(hm_msg_bytes)
            set hm_ipad to push(hm_ipad, hm_msg_bytes[hm_j])
            set hm_j to hm_j + 1
        end
        set hm_inner_bytes to hex.decode(hash.sha256(hm_ipad))
        set hm_k to 0
        while hm_k < length(hm_inner_bytes)
            set hm_opad to push(hm_opad, hm_inner_bytes[hm_k])
            set hm_k to hm_k + 1
        end
        give back hash.sha256(hm_opad)
    end
    to process_env(pe_name)
        if not is_text(pe_name) or pe_name is "" then
            give back ""
        end
        set pe_raw to ""
        try
            set pe_raw to files.read("/proc/self/environ")
        catch error
            give back ""
        end
        for each pe_entry in text.split(pe_raw, "\u0000")
            if starts_with(pe_entry, pe_name + "=") then
                set pe_value to text.slice(pe_entry, length(pe_name) + 1, length(pe_entry) - length(pe_name) - 1)
                if text.index_of(pe_value, "\u0000") is nothing then
                    give back pe_value
                end
                give back ""
            end
        end
        give back ""
    end
    to integrity_key()
        set ik_value to process_env(HMAC_ENV_NAME)
        if not is_text(ik_value) then
            give back ""
        end
        give back ik_value
    end
    to checksum_text(cst_text)
        if not is_text(cst_text) then
            give back ""
        end
        set cst_key to integrity_key()
        if cst_key is not "" then
            give back hmac_sha256_hex(cst_key, "app-kv:v1:" + cst_text)
        end
        give back hash_sha256(cst_text)
    end
    to constant_time_equal(cte_left, cte_right)
        if not is_text(cte_left) or not is_text(cte_right) then
            give back no
        end
        set cte_left_len to length(cte_left)
        set cte_right_len to length(cte_right)
        set cte_limit to cte_left_len
        if cte_right_len > cte_limit then
            set cte_limit to cte_right_len
        end
        set cte_diff to 0
        if cte_left_len is not cte_right_len then
            set cte_diff to 1
        end
        set cte_i to 0
        while cte_i < cte_limit
            set cte_lch to ""
            if cte_i < cte_left_len then
                set cte_lch to text.slice(cte_left, cte_i, 1)
            end
            set cte_rch to ""
            if cte_i < cte_right_len then
                set cte_rch to text.slice(cte_right, cte_i, 1)
            end
            if cte_lch is not cte_rch then
                set cte_diff to 1
            end
            set cte_i to cte_i + 1
        end
        give back cte_diff is 0
    end
    to safe_lstat(slst_path)
        if not is_text(slst_path) then
            give back nothing
        end
        if trim(slst_path) is "" then
            give back nothing
        end
        try
            set slst_meta to path.lstat(slst_path)
            if is_record(slst_meta) then
                give back slst_meta
            end
        catch error
        end
        give back nothing
    end
    to regular_file_meta(rfm_meta)
        if not is_record(rfm_meta) then
            give back no
        end
        if field_or(rfm_meta, "is_symlink", no) is yes then
            give back no
        end
        if field_or(rfm_meta, "kind", "") is not "file" then
            give back no
        end
        give back yes
    end
    to canonical_path_for_alias(cpa_path)
        if not is_text(cpa_path) or trim(cpa_path) is "" then
            give back ""
        end
        try
            if files.exists(cpa_path) then
                give back to_text(path.realpath(cpa_path))
            end
        catch error
        end
        set cpa_norm to normalize_path(cpa_path)
        if cpa_norm is "" or cpa_norm is "." then
            try
                give back to_text(path.realpath(".")) + "/."
            catch error
                give back ""
            end
        end
        set cpa_slash to text.last_index_of(cpa_norm, "/")
        set cpa_parent to "."
        set cpa_base to cpa_norm
        if cpa_slash is not nothing then
            if cpa_slash is 0 then
                set cpa_parent to "/"
            else
                set cpa_parent to text.slice(cpa_norm, 0, cpa_slash)
            end
            set cpa_base to text.slice(cpa_norm, cpa_slash + 1, length(cpa_norm) - cpa_slash - 1)
        end
        try
            set cpa_real_parent to to_text(path.realpath(cpa_parent))
            if cpa_real_parent is "/" then
                give back "/" + cpa_base
            end
            give back cpa_real_parent + "/" + cpa_base
        catch error
            give back ""
        end
    end
    to path_has_symlink_parent(phsp_path)
        if not is_text(phsp_path) or trim(phsp_path) is "" then
            give back no
        end
        set phsp_value to text.replace(phsp_path, "\\", "/")
        set phsp_absolute to starts_with(phsp_value, "/")
        set phsp_tokens to []
        for each phsp_part in text.split(phsp_value, "/")
            if phsp_part is not "" and phsp_part is not "." then
                set phsp_tokens to push(phsp_tokens, phsp_part)
            end
        end
        if length(phsp_tokens) <= 1 then
            give back no
        end
        set phsp_prefix to ""
        if phsp_absolute is yes then
            set phsp_prefix to "/"
        end
        set phsp_index to 0
        while phsp_index < length(phsp_tokens) - 1
            set phsp_part to phsp_tokens[phsp_index]
            if phsp_prefix is "" then
                set phsp_prefix to phsp_part
            else if phsp_prefix is "/" then
                set phsp_prefix to "/" + phsp_part
            else
                set phsp_prefix to phsp_prefix + "/" + phsp_part
            end
            set phsp_meta to safe_lstat(phsp_prefix)
            if phsp_meta is nothing then
                give back no
            end
            if field_or(phsp_meta, "is_symlink", no) is yes then
                give back yes
            end
            set phsp_index to phsp_index + 1
        end
        give back no
    end
    to path_has_symlink_component(phsc_path)
        if not is_text(phsc_path) or trim(phsc_path) is "" then
            give back no
        end
        set phsc_value to text.replace(phsc_path, "\\", "/")
        set phsc_absolute to starts_with(phsc_value, "/")
        set phsc_parts to text.split(phsc_value, "/")
        set phsc_prefix to ""
        if phsc_absolute is yes then
            set phsc_prefix to "/"
        end
        set phsc_seen to 0
        for each phsc_part in phsc_parts
            if phsc_part is "" or phsc_part is "." then
                // skip
            else
                if phsc_prefix is "" then
                    set phsc_prefix to phsc_part
                else if phsc_prefix is "/" then
                    set phsc_prefix to "/" + phsc_part
                else
                    set phsc_prefix to phsc_prefix + "/" + phsc_part
                end
                set phsc_meta to safe_lstat(phsc_prefix)
                if phsc_meta is nothing then
                    give back no
                end
                if field_or(phsc_meta, "is_symlink", no) is yes then
                    give back yes
                end
                set phsc_seen to phsc_seen + 1
            end
        end
        give back no
    end
    to reject_symlink_target(rst_path)
        if not is_text(rst_path) or trim(rst_path) is "" then
            give back no
        end
        if path_has_symlink_component(rst_path) then
            give back no
        end
        set rst_meta to safe_lstat(rst_path)
        if rst_meta is nothing then
            give back yes
        end
        if field_or(rst_meta, "is_symlink", no) is yes then
            give back no
        end
        give back yes
    end
    to write_atomic_file(waf_path, waf_content, waf_tag)
        if not is_text(waf_path) then
            give back {ok: no, message: "invalid path"}
        end
        if trim(waf_path) is "" then
            give back {ok: no, message: "invalid path"}
        end
        if not is_text(waf_content) then
            give back {ok: no, message: "content must be text"}
        end
        if not reject_symlink_target(waf_path) then
            give back {ok: no, message: "refusing to replace symlink " + waf_path}
        end
        set waf_temp to ""
        set waf_attempt to 0
        set waf_created to no
        while waf_created is no and waf_attempt < 32
            set waf_attempt to waf_attempt + 1
            set waf_candidate to unique_temp_path(waf_path, waf_tag)
            if waf_candidate is "" then
                give back {ok: no, message: "cannot choose temporary path for " + waf_path}
            end
            try
                set waf_created to files.create_exclusive(waf_candidate, waf_content)
            catch error
                set waf_created to no
            end
            if waf_created is yes then
                set waf_temp to waf_candidate
            end
        end
        if waf_created is no or waf_temp is "" then
            give back {ok: no, message: "cannot create exclusive temporary file for " + waf_path}
        end
        if not regular_file_meta(safe_lstat(waf_temp)) then
            remove_file_quiet(waf_temp)
            give back {ok: no, message: "temporary path is not a regular file: " + waf_temp}
        end
        try
            if files.read(waf_temp) is not waf_content then
                remove_file_quiet(waf_temp)
                give back {ok: no, message: "temporary file readback mismatch"}
            end
        catch error
            remove_file_quiet(waf_temp)
            give back {ok: no, message: "cannot verify temporary file"}
        end
        try
            files.rename(waf_temp, waf_path)
        catch error of Error waf_problem
            remove_file_quiet(waf_temp)
            give back {ok: no, message: waf_problem.message}
        end
        give back {ok: yes, message: ""}
    end
    to default_path()
        give back DEFAULT_PATH
    end
    to version()
        give back APP_VERSION
    end
    to strip_bom(sbm_text)
        if not is_text(sbm_text) then
            give back ""
        end
        if starts_with(sbm_text, "\uFEFF") then
            give back text.slice(sbm_text, 1, length(sbm_text) - 1)
        end
        give back sbm_text
    end
    to normalize_line(nml_line)
        if not is_text(nml_line) then
            give back ""
        end
        if ends_with(nml_line, "\r") then
            give back text.slice(nml_line, 0, length(nml_line) - 1)
        end
        give back nml_line
    end
    to new_session(ns_pid)
        set ns_now to time.now()
        give back to_text(ns_pid) + "-" + to_text(ns_now.seconds) + "-" + to_text(ns_now.nanoseconds)
    end
    to empty_entries()
        give back collections.defaultdict(nothing)
    end
    to empty_versions()
        give back collections.defaultdict(nothing)
    end
    to empty_state(es_path)
        give back {path: es_path, entries: empty_entries(), versions: empty_versions(), history: [], next_seq: 1, records: 0, repaired: no, dropped: 0, recovered: no, epoch: 0}
    end
    to list_contains(lc_list, lc_value)
        if not is_list(lc_list) then
            give back no
        end
        for each lc_item in lc_list
            if lc_item is lc_value then
                give back yes
            end
        end
        give back no
    end
    to list_add_unique(lau_list, lau_value)
        if not is_list(lau_list) then
            give back [lau_value]
        end
        if list_contains(lau_list, lau_value) then
            give back lau_list
        end
        give back push(lau_list, lau_value)
    end
    to write_keys(wk_ops)
        set wk_keys to []
        if not is_list(wk_ops) then
            give back wk_keys
        end
        for each wk_op in wk_ops
            if is_record(wk_op) then
                set wk_key to field_or(wk_op, "key", nothing)
                if is_key(wk_key) then
                    set wk_keys to list_add_unique(wk_keys, wk_key)
                end
            end
        end
        give back wk_keys
    end
    to normalize_path(np_path)
        if not is_text(np_path) then
            give back ""
        end
        set np_value to text.replace(np_path, "\\", "/")
        set np_absolute to starts_with(np_value, "/")
        set np_parts to text.split(np_value, "/")
        set np_stack to []
        for each np_part in np_parts
            if np_part is not "" and np_part is not "." then
                if np_part is ".." then
                    if length(np_stack) > 0 then
                        if np_stack[length(np_stack) - 1] is not ".." then
                            set np_stack to take(np_stack, length(np_stack) - 1)
                        else if np_absolute is no then
                            set np_stack to push(np_stack, np_part)
                        end
                    else if np_absolute is no then
                        set np_stack to push(np_stack, np_part)
                    end
                else
                    set np_stack to push(np_stack, np_part)
                end
            end
        end
        if np_absolute is yes then
            give back "/" + join(np_stack, "/")
        end
        if length(np_stack) is 0 then
            give back "."
        end
        give back join(np_stack, "/")
    end
    to paths_alias(pa_left, pa_right)
        if not is_text(pa_left) or not is_text(pa_right) then
            give back no
        end
        if normalize_path(pa_left) is normalize_path(pa_right) then
            give back yes
        end
        try
            if files.exists(pa_left) and files.exists(pa_right) then
                if path.same_file(pa_left, pa_right) is yes then
                    give back yes
                end
            end
        catch error
        end
        set pa_left_canon to canonical_path_for_alias(pa_left)
        set pa_right_canon to canonical_path_for_alias(pa_right)
        if pa_left_canon is not "" and pa_right_canon is not "" then
            give back pa_left_canon is pa_right_canon
        end
        give back no
    end
    to entries_shape_ok(esok_entries)
        if not is_record(esok_entries) then
            give back no
        end
        set esok_list to field_or(esok_entries, "entries", nothing)
        if not is_list(esok_list) then
            give back no
        end
        for each esok_pair in esok_list
            if not is_list(esok_pair) then
                give back no
            end
            if length(esok_pair) is not 2 then
                give back no
            end
            if not is_key(esok_pair[0]) then
                give back no
            end
            if not is_value(esok_pair[1]) then
                give back no
            end
        end
        give back yes
    end
    to valid_store_state(vs_state)
        if not is_record(vs_state) then
            give back no
        end
        if not is_text(field_or(vs_state, "path", nothing)) then
            give back no
        end
        if trim(field_or(vs_state, "path", nothing)) is "" then
            give back no
        end
        set vs_seq to field_or(vs_state, "next_seq", nothing)
        if not is_whole_number(vs_seq) then
            give back no
        end
        if vs_seq < 1 or vs_seq > MAX_SAFE_INTEGER then
            give back no
        end
        set vs_entries to field_or(vs_state, "entries", nothing)
        if not entries_shape_ok(vs_entries) then
            give back no
        end
        set vs_versions to field_or(vs_state, "versions", nothing)
        if not is_record(vs_versions) then
            give back no
        end
        if not is_list(field_or(vs_versions, "entries", nothing)) then
            give back no
        end
        for each vs_vpair in vs_versions.entries
            if not is_list(vs_vpair) then
                give back no
            end
            if length(vs_vpair) is not 2 then
                give back no
            end
            if not is_key(vs_vpair[0]) then
                give back no
            end
            if not is_list(vs_vpair[1]) then
                give back no
            end
            for each vs_ver in vs_vpair[1]
                if not is_record(vs_ver) then
                    give back no
                end
                if not is_whole_number(field_or(vs_ver, "seq", nothing)) then
                    give back no
                end
                if field_or(vs_ver, "seq", 0) < 1 then
                    give back no
                end
                if field_or(vs_ver, "seq", 0) >= MAX_SAFE_INTEGER then
                    give back no
                end
                set vs_vop to field_or(vs_ver, "op", nothing)
                if vs_vop is not OP_PUT and vs_vop is not OP_DELETE then
                    give back no
                end
                if vs_vop is OP_PUT then
                    if not is_value(field_or(vs_ver, "value", nothing)) then
                        give back no
                    end
                end
            end
        end
        set vs_history to field_or(vs_state, "history", nothing)
        if not is_list(vs_history) then
            give back no
        end
        set vs_last_seq to 0
        for each vs_record in vs_history
            if record_valid(vs_record).ok is no then
                give back no
            end
            set vs_rec_seq to field_or(vs_record, "seq", 0)
            if vs_rec_seq <= vs_last_seq then
                give back no
            end
            set vs_last_seq to vs_rec_seq
        end
        if vs_last_seq + 1 is not vs_seq then
            give back no
        end
        set vs_epoch to field_or(vs_state, "epoch", 0)
        if not is_whole_number(vs_epoch) then
            give back no
        end
        if vs_epoch < 0 or vs_epoch > MAX_SAFE_INTEGER then
            give back no
        end
        set vs_records to field_or(vs_state, "records", 0)
        if not is_whole_number(vs_records) then
            give back no
        end
        if vs_records < 0 or vs_records > MAX_SAFE_INTEGER then
            give back no
        end
        set vs_dropped to field_or(vs_state, "dropped", 0)
        if not is_whole_number(vs_dropped) then
            give back no
        end
        if vs_dropped < 0 or vs_dropped > MAX_SAFE_INTEGER then
            give back no
        end
        set vs_repaired to field_or(vs_state, "repaired", no)
        if vs_repaired is not yes and vs_repaired is not no then
            give back no
        end
        set vs_recovered to field_or(vs_state, "recovered", no)
        if vs_recovered is not yes and vs_recovered is not no then
            give back no
        end
        give back yes
    end
    to valid_snapshot(vs_snapshot)
        if not is_record(vs_snapshot) then
            give back no
        end
        set vs_seq to field_or(vs_snapshot, "seq", nothing)
        if not is_whole_number(vs_seq) then
            give back no
        end
        if vs_seq < 0 or vs_seq > MAX_SAFE_INTEGER then
            give back no
        end
        if not entries_shape_ok(field_or(vs_snapshot, "entries", nothing)) then
            give back no
        end
        set vs_epoch to field_or(vs_snapshot, "epoch", 0)
        if not is_whole_number(vs_epoch) then
            give back no
        end
        if vs_epoch < 0 or vs_epoch > MAX_SAFE_INTEGER then
            give back no
        end
        set vs_created to field_or(vs_snapshot, "created", 0)
        if not is_whole_number(vs_created) then
            give back no
        end
        if vs_created < 0 or vs_created > MAX_SAFE_INTEGER then
            give back no
        end
        set vs_path to field_or(vs_snapshot, "path", "")
        if not is_text(vs_path) then
            give back no
        end
        give back yes
    end
    to valid_transaction(vt_tx)
        if not is_record(vt_tx) then
            give back no
        end
        if not valid_snapshot(field_or(vt_tx, "snapshot", nothing)) then
            give back no
        end
        set vt_ops to field_or(vt_tx, "ops", nothing)
        if not is_list(vt_ops) then
            give back no
        end
        for each vt_op in vt_ops
            if not is_record(vt_op) then
                give back no
            end
            if not is_text(field_or(vt_op, "op", nothing)) then
                give back no
            end
            if not is_key(field_or(vt_op, "key", nothing)) then
                give back no
            end
            if field_or(vt_op, "op", nothing) is OP_PUT then
                if not is_value(field_or(vt_op, "value", nothing)) then
                    give back no
                end
            else if field_or(vt_op, "op", nothing) is not OP_DELETE then
                give back no
            end
        end
        if not valid_store_state(field_or(vt_tx, "state", nothing)) then
            give back no
        end
        set vt_read_seq to field_or(vt_tx, "read_seq", 0)
        if not is_whole_number(vt_read_seq) then
            give back no
        end
        if vt_read_seq < 0 or vt_read_seq > MAX_SAFE_INTEGER then
            give back no
        end
        set vt_epoch to field_or(vt_tx, "epoch", 0)
        if not is_whole_number(vt_epoch) then
            give back no
        end
        if vt_epoch < 0 or vt_epoch > MAX_SAFE_INTEGER then
            give back no
        end
        give back yes
    end
    to valid_transaction_view(vtv_tx)
        if not valid_transaction(vtv_tx) then
            give back no
        end
        if not valid_snapshot(vtv_tx.snapshot) then
            give back no
        end
        give back yes
    end
    to lookup(lu_entries, lu_key)
        if not is_record(lu_entries) then
            give back {found: no, value: nothing}
        end
        set lu_list to field_or(lu_entries, "entries", nothing)
        if not is_list(lu_list) then
            give back {found: no, value: nothing}
        end
        for each lu_pair in lu_list
            if lu_pair[0] is lu_key then
                give back {found: yes, value: lu_pair[1]}
            end
        end
        give back {found: no, value: nothing}
    end
    to put_entry(pe_entries, pe_key, pe_value)
        if not is_record(pe_entries) then
            give back empty_entries()
        end
        give back collections.put(pe_entries, pe_key, pe_value)
    end
    to versions_of(vo_versions, vo_key)
        set vo_found to lookup(vo_versions, vo_key)
        if vo_found.found is yes then
            give back vo_found.value
        end
        give back []
    end
    to version_add(va_versions, va_key, va_version)
        if not is_record(va_versions) then
            give back empty_versions()
        end
        give back collections.put(va_versions, va_key, push(versions_of(va_versions, va_key), va_version))
    end
    to versions_apply_op(vao_versions, vao_op, vao_seq)
        if not is_record(vao_op) then
            give back vao_versions
        end
        if not is_key(field_or(vao_op, "key", nothing)) then
            give back vao_versions
        end
        if vao_op.op is OP_PUT then
            if not is_text(field_or(vao_op, "value", nothing)) then
                give back vao_versions
            end
            give back version_add(vao_versions, vao_op.key, {seq: vao_seq, op: OP_PUT, value: vao_op.value})
        end
        if vao_op.op is OP_DELETE then
            give back version_add(vao_versions, vao_op.key, {seq: vao_seq, op: OP_DELETE, value: nothing})
        end
        give back vao_versions
    end
    to versions_apply_record(var_versions, var_record)
        if not is_record(var_record) then
            give back var_versions
        end
        if var_record.op is OP_PUT then
            give back version_add(var_versions, var_record.key, {seq: var_record.seq, op: OP_PUT, value: var_record.value})
        end
        if var_record.op is OP_DELETE then
            give back version_add(var_versions, var_record.key, {seq: var_record.seq, op: OP_DELETE, value: nothing})
        end
        set var_updated to var_versions
        if not is_list(field_or(var_record, "ops", nothing)) then
            give back var_updated
        end
        for each var_op in var_record.ops
            set var_updated to versions_apply_op(var_updated, var_op, var_record.seq)
        end
        give back var_updated
    end
    to latest_seq(ls_versions, ls_key)
        set ls_list to versions_of(ls_versions, ls_key)
        if length(ls_list) is 0 then
            give back 0
        end
        give back ls_list[length(ls_list) - 1].seq
    end
    to entries_at(ea_versions, ea_seq)
        set ea_entries to empty_entries()
        if not is_record(ea_versions) then
            give back ea_entries
        end
        set ea_list to field_or(ea_versions, "entries", nothing)
        if not is_list(ea_list) then
            give back ea_entries
        end
        if not is_number(ea_seq) then
            give back ea_entries
        end
        if ea_seq < 1 then
            give back ea_entries
        end
        for each ea_pair in ea_list
            set ea_chosen to nothing
            for each ea_version in ea_pair[1]
                if ea_version.seq <= ea_seq then
                    set ea_chosen to ea_version
                end
            end
            if ea_chosen is not nothing then
                if ea_chosen.op is OP_PUT then
                    set ea_entries to put_entry(ea_entries, ea_pair[0], ea_chosen.value)
                end
            end
        end
        give back ea_entries
    end
    to delete_entry(de_entries, de_key)
        set de_kept to empty_entries()
        if not is_record(de_entries) then
            give back de_kept
        end
        set de_list to field_or(de_entries, "entries", nothing)
        if not is_list(de_list) then
            give back de_kept
        end
        for each de_pair in de_list
            if de_pair[0] is not de_key then
                set de_kept to collections.put(de_kept, de_pair[0], de_pair[1])
            end
        end
        give back de_kept
    end
    to sorted_keys(sk_entries)
        set sk_result to []
        if not is_record(sk_entries) then
            give back sk_result
        end
        set sk_list to field_or(sk_entries, "entries", nothing)
        if not is_list(sk_list) then
            give back sk_result
        end
        for each sk_pair in sk_list
            set sk_result to push(sk_result, sk_pair[0])
        end
        give back sort(sk_result)
    end
    to sorted_entries(se_entries)
        set se_result to []
        if not is_record(se_entries) then
            give back se_result
        end
        set se_list to field_or(se_entries, "entries", nothing)
        if not is_list(se_list) then
            give back se_result
        end
        for each se_pair in se_list
            set se_result to push(se_result, {key: se_pair[0], value: se_pair[1]})
        end
        give back sort(se_result, "key")
    end
    to apply_op(ao_entries, ao_op)
        if not is_record(ao_entries) then
            give back empty_entries()
        end
        if not is_record(ao_op) then
            give back ao_entries
        end
        if not is_key(field_or(ao_op, "key", nothing)) then
            give back ao_entries
        end
        if ao_op.op is OP_PUT then
            if not is_text(field_or(ao_op, "value", nothing)) then
                give back ao_entries
            end
            give back put_entry(ao_entries, ao_op.key, ao_op.value)
        end
        if ao_op.op is OP_DELETE then
            give back delete_entry(ao_entries, ao_op.key)
        end
        give back ao_entries
    end
    to apply_record(ar_entries, ar_record)
        if not is_record(ar_entries) then
            give back empty_entries()
        end
        if not is_record(ar_record) then
            give back ar_entries
        end
        if ar_record.op is OP_PUT then
            give back put_entry(ar_entries, ar_record.key, ar_record.value)
        end
        if ar_record.op is OP_DELETE then
            give back delete_entry(ar_entries, ar_record.key)
        end
        set ar_updated to ar_entries
        if not is_list(field_or(ar_record, "ops", nothing)) then
            give back ar_updated
        end
        for each ar_op in ar_record.ops
            set ar_updated to apply_op(ar_updated, ar_op)
        end
        give back ar_updated
    end
    to json_has_duplicate_keys(jhd_text)
        if not is_text(jhd_text) then
            give back yes
        end
        set jhd_i to 0
        set jhd_len to length(jhd_text)
        set jhd_stack to []
        set jhd_next_object to 0
        set jhd_seen to []
        while jhd_i < jhd_len
            set jhd_ch to text.slice(jhd_text, jhd_i, 1)
            if jhd_ch is "{" then
                set jhd_next_object to jhd_next_object + 1
                set jhd_stack to push(jhd_stack, jhd_next_object)
                set jhd_i to jhd_i + 1
            else if jhd_ch is "[" then
                set jhd_stack to push(jhd_stack, 0)
                set jhd_i to jhd_i + 1
            else if jhd_ch is "}" or jhd_ch is "]" then
                if length(jhd_stack) > 0 then
                    set jhd_stack to take(jhd_stack, length(jhd_stack) - 1)
                end
                set jhd_i to jhd_i + 1
            else if jhd_ch is "\"" then
                set jhd_start to jhd_i
                set jhd_i to jhd_i + 1
                set jhd_done to no
                while jhd_i < jhd_len and jhd_done is no
                    set jhd_ich to text.slice(jhd_text, jhd_i, 1)
                    if jhd_ich is "\\" then
                        set jhd_i to jhd_i + 2
                    else if jhd_ich is "\"" then
                        set jhd_i to jhd_i + 1
                        set jhd_done to yes
                    else
                        set jhd_i to jhd_i + 1
                    end
                end
                set jhd_token to text.slice(jhd_text, jhd_start, jhd_i - jhd_start)
                set jhd_look to jhd_i
                while jhd_look < jhd_len
                    set jhd_lch to text.slice(jhd_text, jhd_look, 1)
                    if jhd_lch is " " or jhd_lch is "\n" or jhd_lch is "\r" or jhd_lch is "\t" then
                        set jhd_look to jhd_look + 1
                    else
                        break
                    end
                end
                if jhd_look < jhd_len then
                    if text.slice(jhd_text, jhd_look, 1) is ":" then
                        if length(jhd_stack) > 0 then
                            set jhd_top to jhd_stack[length(jhd_stack) - 1]
                            if jhd_top > 0 then
                                set jhd_decoded to jhd_token
                                try
                                    set jhd_decoded to to_text(json.parse(jhd_token))
                                catch error
                                end
                                set jhd_marker to to_text(jhd_top) + "\u0000" + jhd_decoded
                                if list_contains(jhd_seen, jhd_marker) then
                                    give back yes
                                end
                                set jhd_seen to push(jhd_seen, jhd_marker)
                            end
                        end
                    end
                end
            else
                set jhd_i to jhd_i + 1
            end
        end
        give back no
    end
    to format_record(fr_record)
        set fr_payload to json.stringify(fr_record)
        give back checksum_text(fr_payload) + " " + fr_payload + "\n"
    end
    to parse_record_line(pl_line)
        if not is_text(pl_line) then
            give back {ok: no, record: nothing, message: "record line is not text"}
        end
        if trim(pl_line) is "" then
            give back {ok: no, record: nothing, message: "blank line"}
        end
        if length(bytes.from_text(pl_line)) > MAX_RECORD_BYTES then
            give back {ok: no, record: nothing, message: "record line is too large"}
        end
        set pl_separator to text.index_of(pl_line, " ")
        if pl_separator is nothing then
            give back {ok: no, record: nothing, message: "record has no checksum separator"}
        end
        if pl_separator is 0 then
            give back {ok: no, record: nothing, message: "record has an empty checksum"}
        end
        set pl_checksum to text.slice(pl_line, 0, pl_separator)
        set pl_payload to text.slice(pl_line, pl_separator + 1, length(pl_line) - pl_separator - 1)
        if length(pl_checksum) is not 64 then
            give back {ok: no, record: nothing, message: "record checksum has an invalid length"}
        end
        if constant_time_equal(checksum_text(pl_payload), pl_checksum) is no then
            give back {ok: no, record: nothing, message: "record checksum does not match"}
        end
        if json_has_duplicate_keys(pl_payload) is yes then
            give back {ok: no, record: nothing, message: "record has duplicate JSON fields"}
        end
        set pl_record to nothing
        try
            set pl_record to json.parse(pl_payload)
        catch error
            give back {ok: no, record: nothing, message: "record is not valid JSON"}
        end
        set pl_checked to record_valid(pl_record)
        if pl_checked.ok is no then
            give back {ok: no, record: nothing, message: pl_checked.message}
        end
        give back {ok: yes, record: pl_record, message: ""}
    end
    to append_line(al_path, al_line)
        if not is_text(al_path) or not is_text(al_line) then
            give back {ok: no, message: "invalid append arguments"}
        end
        set al_line_bytes to length(bytes.from_text(al_line))
        if al_line_bytes > MAX_RECORD_BYTES then
            give back {ok: no, message: "record line is too large"}
        end
        if path_has_symlink_component(al_path) then
            give back {ok: no, message: "refusing to append through symlink " + al_path}
        end
        set al_meta to safe_lstat(al_path)
        set al_size to 0
        if al_meta is not nothing then
            if not regular_file_meta(al_meta) then
                give back {ok: no, message: "store path is not a regular file"}
            end
            set al_size to field_or(al_meta, "size", 0)
            if is_number(al_size) and al_size + al_line_bytes > MAX_WAL_BYTES then
                give back {ok: no, message: "WAL is too large (max " + to_text(MAX_WAL_BYTES) + " bytes)"}
            end
        end
        try
            files.append(al_path, al_line)
            give back {ok: yes, message: ""}
        catch error of Error al_problem
            give back {ok: no, message: al_problem.message}
        end
    end
    to rewrite_wal(rw_path, rw_lines)
        if not is_text(rw_path) then
            give back {ok: no, message: "Store path must be text."}
        end
        if trim(rw_path) is "" then
            give back {ok: no, message: "Store path must not be empty."}
        end
        if not is_list(rw_lines) then
            give back {ok: no, message: "WAL lines must be a list."}
        end
        set rw_content to ""
        if length(rw_lines) > MAX_WAL_RECORDS then
            give back {ok: no, message: "WAL has too many records."}
        end
        if length(rw_lines) > 0 then
            set rw_content to join(rw_lines, "\n") + "\n"
        end
        if length(bytes.from_text(rw_content)) > MAX_WAL_BYTES then
            give back {ok: no, message: "WAL content is too large."}
        end
        set rw_written to write_atomic_file(rw_path, rw_content, "wal")
        if rw_written.ok is no then
            give back {ok: no, message: rw_written.message}
        end
        give back {ok: yes, message: ""}
    end
    to wal_terminated(wt_path)
        try
            set wt_text to files.read(wt_path)
            if wt_text is "" then
                give back yes
            end
            give back ends_with(wt_text, "\n")
        catch error of Error wt_problem
            give back yes
        end
    end
    to load_store(op_path, op_allow_repair)
        if not is_text(op_path) then
            give back {ok: no, state: empty_state(""), repaired: no, dropped: 0, records: 0, needs_repair: no, message: "Store path must be text."}
        end
        if trim(op_path) is "" then
            give back {ok: no, state: empty_state(op_path), repaired: no, dropped: 0, records: 0, needs_repair: no, message: "Store path must not be empty."}
        end
        set op_state to empty_state(op_path)
        if path_has_symlink_parent(op_path) then
            give back {ok: no, state: op_state, repaired: no, dropped: 0, records: 0, needs_repair: no, message: "Cannot read store: path contains a symlink"}
        end
        set op_meta to safe_lstat(op_path)
        if op_meta is nothing then
            if files.exists(op_path) then
                give back {ok: no, state: op_state, repaired: no, dropped: 0, records: 0, needs_repair: no, message: "Cannot read store: path is not accessible"}
            end
            give back {ok: yes, state: op_state, repaired: no, dropped: 0, records: 0, needs_repair: no, message: ""}
        end
        if not regular_file_meta(op_meta) then
            give back {ok: no, state: op_state, repaired: no, dropped: 0, records: 0, needs_repair: no, message: "Cannot read store: path is not a regular file"}
        end
        set op_size to field_or(op_meta, "size", 0)
        if is_number(op_size) and op_size > MAX_WAL_BYTES then
            give back {ok: no, state: op_state, repaired: no, dropped: 0, records: 0, needs_repair: no, message: "Cannot read store: WAL is too large (max " + to_text(MAX_WAL_BYTES) + " bytes)"}
        end
        set op_raw to ""
        try
            set op_raw to files.read(op_path)
        catch error of Error op_problem
            give back {ok: no, state: op_state, repaired: no, dropped: 0, records: 0, needs_repair: no, message: "Cannot read store: " + op_problem.message}
        end
        if length(bytes.from_text(op_raw)) > MAX_WAL_BYTES then
            give back {ok: no, state: op_state, repaired: no, dropped: 0, records: 0, needs_repair: no, message: "Cannot read store: WAL is too large (max " + to_text(MAX_WAL_BYTES) + " bytes)"}
        end
        set op_text to strip_bom(op_raw)
        set op_normalized to no
        if op_text is not op_raw then
            set op_normalized to yes
        end
        set op_lines to text.split(op_text, "\n")
        if length(op_lines) > MAX_WAL_RECORDS + 1 then
            give back {ok: no, state: op_state, repaired: no, dropped: 0, records: 0, needs_repair: no, message: "Cannot read store: WAL has too many lines."}
        end
        set op_entries to empty_entries()
        set op_versions to empty_versions()
        set op_history to []
        set op_valid_lines to []
        set op_last_seq to 0
        set op_records to 0
        set op_dropped to 0
        set op_broken to no
        set op_epoch to 0
        for each op_line in op_lines
            set op_clean_line to normalize_line(op_line)
            if op_clean_line is not op_line then
                set op_normalized to yes
            end
            if trim(op_clean_line) is not "" then
                set op_parsed to parse_record_line(op_clean_line)
                if op_parsed.ok is no then
                    set op_broken to yes
                    set op_dropped to op_dropped + 1
                else if op_parsed.record.seq <= op_last_seq then
                    set op_broken to yes
                    set op_dropped to op_dropped + 1
                else if integrity_key() is not "" and op_parsed.record.seq is not op_last_seq + 1 then
                    set op_broken to yes
                    set op_dropped to op_dropped + 1
                else
                    set op_entries to apply_record(op_entries, op_parsed.record)
                    set op_versions to versions_apply_record(op_versions, op_parsed.record)
                    set op_history to push(op_history, op_parsed.record)
                    if is_number(op_parsed.record.gen) then
                        if op_parsed.record.gen > op_epoch then
                            set op_epoch to op_parsed.record.gen
                        end
                    end
                    set op_valid_lines to push(op_valid_lines, op_clean_line)
                    set op_records to op_records + 1
                    set op_last_seq to op_parsed.record.seq
                end
            end
        end
        set op_expected to op_last_seq + 1
        set op_needs_repair to no
        if op_broken is yes then
            set op_needs_repair to yes
        end
        if op_normalized is yes then
            set op_needs_repair to yes
        end
        if op_broken is no and op_normalized is no then
            if op_raw is not "" then
                if ends_with(op_raw, "\n") is no then
                    set op_needs_repair to yes
                end
            end
        end
        set op_repaired to no
        if op_needs_repair is yes and op_allow_repair is yes then
            set op_rewritten to rewrite_wal(op_path, op_valid_lines)
            if op_rewritten.ok is no then
                give back {ok: no, state: op_state, repaired: no, dropped: op_dropped, records: op_records, needs_repair: yes, message: "Cannot repair store: " + op_rewritten.message}
            end
            set op_repaired to yes
        end
        set op_state to {path: op_path, entries: op_entries, versions: op_versions, history: op_history, next_seq: op_expected, records: op_records, repaired: op_repaired, dropped: op_dropped, recovered: op_records > 0, epoch: op_epoch}
        give back {ok: yes, state: op_state, repaired: op_repaired, dropped: op_dropped, records: op_records, needs_repair: op_needs_repair, message: ""}
    end
    to open_store(op_path)
        give back load_store(op_path, yes)
    end
    to open_store_readonly(op_path)
        give back load_store(op_path, no)
    end
    to check_store(ck_path)
        if not is_text(ck_path) then
            give back {ok: no, path: ck_path, exists: no, records: 0, next_seq: 1, dropped: 0, epoch: 0, keys: 0, bytes: 0, terminated: yes, normalized: no, needs_repair: no, message: "Store path must be text."}
        end
        if trim(ck_path) is "" then
            give back {ok: no, path: ck_path, exists: no, records: 0, next_seq: 1, dropped: 0, epoch: 0, keys: 0, bytes: 0, terminated: yes, normalized: no, needs_repair: no, message: "Store path must not be empty."}
        end
        if path_has_symlink_parent(ck_path) then
            give back {ok: no, path: ck_path, exists: yes, records: 0, next_seq: 1, dropped: 0, epoch: 0, keys: 0, bytes: 0, terminated: yes, normalized: no, needs_repair: no, message: "Cannot read store: path contains a symlink"}
        end
        set ck_meta to safe_lstat(ck_path)
        if ck_meta is nothing then
            if files.exists(ck_path) then
                give back {ok: no, path: ck_path, exists: yes, records: 0, next_seq: 1, dropped: 0, epoch: 0, keys: 0, bytes: 0, terminated: yes, normalized: no, needs_repair: no, message: "Cannot read store: path is not accessible"}
            end
            give back {ok: yes, path: ck_path, exists: no, records: 0, next_seq: 1, dropped: 0, epoch: 0, keys: 0, bytes: 0, terminated: yes, normalized: no, needs_repair: no, message: ""}
        end
        if not regular_file_meta(ck_meta) then
            give back {ok: no, path: ck_path, exists: yes, records: 0, next_seq: 1, dropped: 0, epoch: 0, keys: 0, bytes: 0, terminated: yes, normalized: no, needs_repair: no, message: "Cannot read store: path is not a regular file"}
        end
        set ck_size to field_or(ck_meta, "size", 0)
        if is_number(ck_size) and ck_size > MAX_WAL_BYTES then
            give back {ok: no, path: ck_path, exists: yes, records: 0, next_seq: 1, dropped: 0, epoch: 0, keys: 0, bytes: 0, terminated: yes, normalized: no, needs_repair: no, message: "Cannot read store: WAL is too large (max " + to_text(MAX_WAL_BYTES) + " bytes)"}
        end
        set ck_raw to ""
        try
            set ck_raw to files.read(ck_path)
        catch error of Error ck_problem
            give back {ok: no, path: ck_path, exists: yes, records: 0, next_seq: 1, dropped: 0, epoch: 0, keys: 0, bytes: 0, terminated: yes, normalized: no, needs_repair: no, message: "Cannot read store: " + ck_problem.message}
        end
        if length(bytes.from_text(ck_raw)) > MAX_WAL_BYTES then
            give back {ok: no, path: ck_path, exists: yes, records: 0, next_seq: 1, dropped: 0, epoch: 0, keys: 0, bytes: 0, terminated: yes, normalized: no, needs_repair: no, message: "Cannot read store: WAL is too large (max " + to_text(MAX_WAL_BYTES) + " bytes)"}
        end
        set ck_text to strip_bom(ck_raw)
        set ck_normalized to no
        if ck_text is not ck_raw then
            set ck_normalized to yes
        end
        set ck_terminated to yes
        if ck_text is not "" then
            if ends_with(ck_text, "\n") is no then
                set ck_terminated to no
            end
        end
        set ck_lines to text.split(ck_text, "\n")
        if length(ck_lines) > MAX_WAL_RECORDS + 1 then
            give back {ok: no, path: ck_path, exists: yes, records: 0, next_seq: 1, dropped: 0, epoch: 0, keys: 0, bytes: 0, terminated: yes, normalized: no, needs_repair: no, message: "Cannot read store: WAL has too many lines."}
        end
        set ck_entries to empty_entries()
        set ck_last_seq to 0
        set ck_records to 0
        set ck_dropped to 0
        set ck_broken to no
        set ck_epoch to 0
        for each ck_line in ck_lines
            set ck_clean_line to normalize_line(ck_line)
            if ck_clean_line is not ck_line then
                set ck_normalized to yes
            end
            if trim(ck_clean_line) is not "" then
                set ck_parsed to parse_record_line(ck_clean_line)
                if ck_parsed.ok is no then
                    set ck_broken to yes
                    set ck_dropped to ck_dropped + 1
                else if ck_parsed.record.seq <= ck_last_seq then
                    set ck_broken to yes
                    set ck_dropped to ck_dropped + 1
                else if integrity_key() is not "" and ck_parsed.record.seq is not ck_last_seq + 1 then
                    set ck_broken to yes
                    set ck_dropped to ck_dropped + 1
                else
                    set ck_entries to apply_record(ck_entries, ck_parsed.record)
                    if is_number(ck_parsed.record.gen) then
                        if ck_parsed.record.gen > ck_epoch then
                            set ck_epoch to ck_parsed.record.gen
                        end
                    end
                    set ck_records to ck_records + 1
                    set ck_last_seq to ck_parsed.record.seq
                end
            end
        end
        set ck_expected to ck_last_seq + 1
        set ck_needs_repair to no
        if ck_broken is yes then
            set ck_needs_repair to yes
        end
        if ck_normalized is yes then
            set ck_needs_repair to yes
        end
        if ck_terminated is no then
            set ck_needs_repair to yes
        end
        give back {ok: yes, path: ck_path, exists: yes, records: ck_records, next_seq: ck_expected, dropped: ck_dropped, epoch: ck_epoch, keys: length(ck_entries.entries), bytes: length(ck_raw), terminated: ck_terminated, normalized: ck_normalized, needs_repair: ck_needs_repair, message: ""}
    end
    to same_history(sh_left, sh_right)
        if not is_list(sh_left) then
            give back no
        end
        if not is_list(sh_right) then
            give back no
        end
        if length(sh_left) is not length(sh_right) then
            give back no
        end
        set sh_index to 0
        while sh_index < length(sh_left)
            if json.stringify(sh_left[sh_index]) is not json.stringify(sh_right[sh_index]) then
                give back no
            end
            set sh_index to sh_index + 1
        end
        give back yes
    end
    to synchronize_state(sy_state)
        if not is_record(sy_state) then
            give back {ok: no, state: sy_state, reconciled: no, message: "Store state is not valid."}
        end
        if not valid_store_state(sy_state) then
            give back {ok: no, state: sy_state, reconciled: no, message: "State must be a valid store record."}
        end
        if not is_text(sy_state.path) then
            give back {ok: no, state: sy_state, reconciled: no, message: "Store path must be text."}
        end
        if trim(sy_state.path) is "" then
            give back {ok: no, state: sy_state, reconciled: no, message: "Store path must not be empty."}
        end
        set sy_opened to open_store(sy_state.path)
        if sy_opened.ok is no then
            give back {ok: no, state: sy_state, reconciled: no, message: sy_opened.message}
        end
        if sy_opened.state.next_seq is sy_state.next_seq then
            if sy_opened.state.epoch is sy_state.epoch then
                if same_history(sy_opened.state.history, sy_state.history) is yes then
                    give back {ok: yes, state: sy_state, reconciled: no, message: ""}
                end
            end
        end
        give back {ok: yes, state: sy_opened.state, reconciled: yes, message: ""}
    end
    to put(pu_state, pu_key, pu_value)
        if not valid_store_state(pu_state) then
            give back {ok: no, state: pu_state, message: "State must be a valid store record."}
        end
        if not is_key(pu_key) then
            give back {ok: no, state: pu_state, message: "Key must be non-empty text."}
        end
        if not is_text(pu_value) then
            give back {ok: no, state: pu_state, message: "Value must be text."}
        end
        if not is_value(pu_value) then
            give back {ok: no, state: pu_state, message: "Value is too large."}
        end
        set pu_synced to synchronize_state(pu_state)
        if pu_synced.ok is no then
            give back {ok: no, state: pu_state, message: "Cannot append to store: " + pu_synced.message}
        end
        set pu_state to pu_synced.state
        if pu_state.next_seq >= MAX_SAFE_INTEGER then
            give back {ok: no, state: pu_state, message: "Store sequence space is exhausted."}
        end
        set pu_record to {v: FORMAT_VERSION, op: OP_PUT, seq: pu_state.next_seq, key: pu_key, value: pu_value, gen: pu_state.epoch}
        set pu_appended to append_line(pu_state.path, format_record(pu_record))
        if pu_appended.ok is no then
            give back {ok: no, state: pu_state, message: "Cannot append to store: " + pu_appended.message}
        end
        set pu_next_state to {path: pu_state.path, entries: put_entry(pu_state.entries, pu_key, pu_value), versions: versions_apply_record(pu_state.versions, pu_record), history: push(pu_state.history, pu_record), next_seq: pu_state.next_seq + 1, records: pu_state.records + 1, repaired: pu_state.repaired, dropped: pu_state.dropped, recovered: pu_state.recovered, epoch: pu_state.epoch}
        give back {ok: yes, state: pu_next_state, message: ""}
    end
    to delete(dl_state, dl_key)
        if not valid_store_state(dl_state) then
            give back {ok: no, state: dl_state, existed: no, message: "State must be a valid store record."}
        end
        if not is_key(dl_key) then
            give back {ok: no, state: dl_state, existed: no, message: "Key must be non-empty text."}
        end
        set dl_synced to synchronize_state(dl_state)
        if dl_synced.ok is no then
            give back {ok: no, state: dl_state, existed: no, message: "Cannot append to store: " + dl_synced.message}
        end
        set dl_state to dl_synced.state
        if dl_state.next_seq >= MAX_SAFE_INTEGER then
            give back {ok: no, state: dl_state, existed: no, message: "Store sequence space is exhausted."}
        end
        set dl_existing to lookup(dl_state.entries, dl_key)
        set dl_record to {v: FORMAT_VERSION, op: OP_DELETE, seq: dl_state.next_seq, key: dl_key, gen: dl_state.epoch}
        set dl_appended to append_line(dl_state.path, format_record(dl_record))
        if dl_appended.ok is no then
            give back {ok: no, state: dl_state, existed: dl_existing.found, message: "Cannot append to store: " + dl_appended.message}
        end
        set dl_next_state to {path: dl_state.path, entries: delete_entry(dl_state.entries, dl_key), versions: versions_apply_record(dl_state.versions, dl_record), history: push(dl_state.history, dl_record), next_seq: dl_state.next_seq + 1, records: dl_state.records + 1, repaired: dl_state.repaired, dropped: dl_state.dropped, recovered: dl_state.recovered, epoch: dl_state.epoch}
        give back {ok: yes, state: dl_next_state, existed: dl_existing.found, message: ""}
    end
    to get(gt_state, gt_key)
        if not valid_store_state(gt_state) then
            give back {ok: no, found: no, value: nothing, message: "State must be a valid store record."}
        end
        if not is_key(gt_key) then
            give back {ok: no, found: no, value: nothing, message: "Key must be non-empty text."}
        end
        set gt_existing to lookup(gt_state.entries, gt_key)
        give back {ok: yes, found: gt_existing.found, value: gt_existing.value, message: ""}
    end
    to key_exists(ke_state, ke_key)
        if not valid_store_state(ke_state) then
            give back no
        end
        if not is_key(ke_key) then
            give back no
        end
        give back lookup(ke_state.entries, ke_key).found
    end
    to key_list(kl_state)
        if not valid_store_state(kl_state) then
            give back []
        end
        give back sorted_keys(kl_state.entries)
    end
    to entry_list(el_state)
        if not valid_store_state(el_state) then
            give back []
        end
        give back sorted_entries(el_state.entries)
    end
    to scan(sc_state, sc_prefix)
        if not valid_store_state(sc_state) then
            give back []
        end
        if not is_text(sc_prefix) then
            give back []
        end
        set sc_result to []
        for each sc_entry in sorted_entries(sc_state.entries)
            if starts_with(sc_entry.key, sc_prefix) then
                set sc_result to push(sc_result, sc_entry)
            end
        end
        give back sc_result
    end
    to write_batch(wb_state, wb_ops)
        if not valid_store_state(wb_state) then
            give back {ok: no, state: wb_state, applied: 0, message: "State must be a valid store record."}
        end
        set wb_checked to ops_valid(wb_ops)
        if wb_checked.ok is no then
            give back {ok: no, state: wb_state, applied: 0, message: wb_checked.message}
        end
        if not is_record(wb_state) then
            give back {ok: no, state: wb_state, applied: 0, message: "Store state is not valid."}
        end
        if length(wb_ops) is 0 then
            give back {ok: yes, state: wb_state, applied: 0, message: ""}
        end
        set wb_synced to synchronize_state(wb_state)
        if wb_synced.ok is no then
            give back {ok: no, state: wb_state, applied: 0, message: "Cannot append to store: " + wb_synced.message}
        end
        set wb_state to wb_synced.state
        if wb_state.next_seq >= MAX_SAFE_INTEGER then
            give back {ok: no, state: wb_state, applied: 0, message: "Store sequence space is exhausted."}
        end
        set wb_record to {v: FORMAT_VERSION, op: OP_BATCH, seq: wb_state.next_seq, ops: wb_ops, gen: wb_state.epoch}
        set wb_line to format_record(wb_record)
        if length(bytes.from_text(wb_line)) > MAX_RECORD_BYTES then
            give back {ok: no, state: wb_state, applied: 0, message: "batch record is too large"}
        end
        set wb_appended to append_line(wb_state.path, wb_line)
        if wb_appended.ok is no then
            give back {ok: no, state: wb_state, applied: 0, message: "Cannot append to store: " + wb_appended.message}
        end
        set wb_next_state to {path: wb_state.path, entries: apply_record(wb_state.entries, wb_record), versions: versions_apply_record(wb_state.versions, wb_record), history: push(wb_state.history, wb_record), next_seq: wb_state.next_seq + 1, records: wb_state.records + 1, repaired: wb_state.repaired, dropped: wb_state.dropped, recovered: wb_state.recovered, epoch: wb_state.epoch}
        give back {ok: yes, state: wb_next_state, applied: length(wb_ops), message: ""}
    end
    to append_value(av_state, av_key, av_suffix)
        if not valid_store_state(av_state) then
            give back {ok: no, state: av_state, existed: no, value: nothing, message: "State must be a valid store record."}
        end
        if not is_key(av_key) then
            give back {ok: no, state: av_state, existed: no, value: nothing, message: "Key must be non-empty text."}
        end
        if not is_text(av_suffix) then
            give back {ok: no, state: av_state, existed: no, value: nothing, message: "Value must be text."}
        end
        if length(av_suffix) > MAX_VALUE_LENGTH then
            give back {ok: no, state: av_state, existed: no, value: nothing, message: "Value is too large."}
        end
        set av_synced to synchronize_state(av_state)
        if av_synced.ok is no then
            give back {ok: no, state: av_state, existed: no, value: nothing, message: "Cannot append to store: " + av_synced.message}
        end
        set av_state to av_synced.state
        set av_existing to lookup(av_state.entries, av_key)
        set av_base to ""
        if av_existing.found is yes then
            set av_base to av_existing.value
        end
        set av_combined to av_base + av_suffix
        set av_put to put(av_state, av_key, av_combined)
        if av_put.ok is no then
            give back {ok: no, state: av_state, existed: av_existing.found, value: nothing, message: av_put.message}
        end
        give back {ok: yes, state: av_put.state, existed: av_existing.found, value: av_combined, message: ""}
    end
    to rename_key(rk_state, rk_old, rk_new)
        if not valid_store_state(rk_state) then
            give back {ok: no, state: rk_state, existed: no, message: "State must be a valid store record."}
        end
        if not is_key(rk_old) then
            give back {ok: no, state: rk_state, existed: no, message: "Key must be non-empty text."}
        end
        if not is_key(rk_new) then
            give back {ok: no, state: rk_state, existed: no, message: "New key must be non-empty text."}
        end
        set rk_synced to synchronize_state(rk_state)
        if rk_synced.ok is no then
            give back {ok: no, state: rk_state, existed: no, message: "Cannot append to store: " + rk_synced.message}
        end
        set rk_state to rk_synced.state
        set rk_existing to lookup(rk_state.entries, rk_old)
        if rk_existing.found is no then
            give back {ok: no, state: rk_state, existed: no, message: "Key not found: " + rk_old + "."}
        end
        if rk_old is rk_new then
            give back {ok: yes, state: rk_state, existed: yes, message: ""}
        end
        set rk_ops to [{op: OP_PUT, key: rk_new, value: rk_existing.value}, {op: OP_DELETE, key: rk_old}]
        set rk_written to write_batch(rk_state, rk_ops)
        if rk_written.ok is no then
            give back {ok: no, state: rk_state, existed: yes, message: rk_written.message}
        end
        give back {ok: yes, state: rk_written.state, existed: yes, message: ""}
    end
    to make_snapshot(ms_state, ms_seq)
        if not valid_store_state(ms_state) then
            give back {ok: no, snapshot: nothing, message: "State must be a valid store record."}
        end
        if not is_whole_number(ms_seq) then
            give back {ok: no, snapshot: nothing, message: "Snapshot sequence must be a whole number."}
        end
        if ms_seq < 0 then
            give back {ok: no, snapshot: nothing, message: "Snapshot sequence must not be negative."}
        end
        set ms_entries to entries_at(ms_state.versions, ms_seq)
        give back {ok: yes, snapshot: {seq: ms_seq, epoch: ms_state.epoch, entries: ms_entries, path: ms_state.path, created: time.now().seconds}, message: ""}
    end
    to snapshot(sn_state)
        if not valid_store_state(sn_state) then
            give back {ok: no, snapshot: nothing, message: "State must be a valid store record."}
        end
        give back make_snapshot(sn_state, sn_state.next_seq - 1)
    end
    to snapshot_at(sa_state, sa_seq)
        if not valid_store_state(sa_state) then
            give back {ok: no, snapshot: nothing, message: "State must be a valid store record."}
        end
        if not is_whole_number(sa_seq) then
            give back {ok: no, snapshot: nothing, message: "Snapshot sequence must be a whole number."}
        end
        set sa_clean to sa_seq
        if sa_clean < 0 then
            set sa_clean to 0
        end
        if sa_clean > sa_state.next_seq - 1 then
            set sa_clean to sa_state.next_seq - 1
        end
        give back make_snapshot(sa_state, sa_clean)
    end
    to snapshot_get(sg_snapshot, sg_key)
        if not valid_snapshot(sg_snapshot) then
            give back {ok: no, found: no, value: nothing, message: "Snapshot must be a valid snapshot record."}
        end
        if not is_key(sg_key) then
            give back {ok: no, found: no, value: nothing, message: "Key must be non-empty text."}
        end
        set sg_existing to lookup(sg_snapshot.entries, sg_key)
        give back {ok: yes, found: sg_existing.found, value: sg_existing.value, message: ""}
    end
    to snapshot_has(sh_snapshot, sh_key)
        if not valid_snapshot(sh_snapshot) then
            give back no
        end
        if not is_key(sh_key) then
            give back no
        end
        give back lookup(sh_snapshot.entries, sh_key).found
    end
    to snapshot_key_list(sk_snapshot)
        if not valid_snapshot(sk_snapshot) then
            give back []
        end
        give back sorted_keys(sk_snapshot.entries)
    end
    to snapshot_entry_list(se_snapshot)
        if not valid_snapshot(se_snapshot) then
            give back []
        end
        give back sorted_entries(se_snapshot.entries)
    end
    to snapshot_scan(ss_snapshot, ss_prefix)
        if not valid_snapshot(ss_snapshot) then
            give back []
        end
        if not is_text(ss_prefix) then
            give back []
        end
        set ss_result to []
        for each ss_entry in sorted_entries(ss_snapshot.entries)
            if starts_with(ss_entry.key, ss_prefix) then
                set ss_result to push(ss_result, ss_entry)
            end
        end
        give back ss_result
    end
    to snapshot_stats(sst_snapshot)
        if not valid_snapshot(sst_snapshot) then
            give back {ok: no, seq: 0, epoch: 0, keys: 0, path: "", created: 0, message: "Snapshot must be a valid snapshot record."}
        end
        give back {ok: yes, seq: sst_snapshot.seq, epoch: sst_snapshot.epoch, keys: length(sst_snapshot.entries.entries), path: sst_snapshot.path, created: sst_snapshot.created, message: ""}
    end
    to version_list(vl_state, vl_key)
        if not valid_store_state(vl_state) then
            give back []
        end
        if not is_key(vl_key) then
            give back []
        end
        give back versions_of(vl_state.versions, vl_key)
    end
    to begin_transaction(bt_state)
        if not valid_store_state(bt_state) then
            give back {ok: no, tx: nothing, message: "State must be a valid store record."}
        end
        set bt_seq to bt_state.next_seq - 1
        set bt_snapshot to {seq: bt_seq, epoch: bt_state.epoch, entries: entries_at(bt_state.versions, bt_seq), path: bt_state.path, created: time.now().seconds}
        give back {ok: yes, tx: {state: bt_state, ops: [], snapshot: bt_snapshot, read_seq: bt_seq, epoch: bt_state.epoch}, message: ""}
    end
    to tx_view_entries(tve_tx)
        set tve_entries to empty_entries()
        for each tve_pair in tve_tx.snapshot.entries.entries
            set tve_entries to put_entry(tve_entries, tve_pair[0], tve_pair[1])
        end
        for each tve_op in tve_tx.ops
            if tve_op.op is OP_PUT then
                set tve_entries to put_entry(tve_entries, tve_op.key, tve_op.value)
            else if tve_op.op is OP_DELETE then
                set tve_entries to delete_entry(tve_entries, tve_op.key)
            end
        end
        give back tve_entries
    end
    to tx_get(tg_tx, tg_key)
        if not valid_transaction_view(tg_tx) then
            give back {ok: no, found: no, value: nothing, message: "Transaction must be a valid transaction record."}
        end
        if not is_key(tg_key) then
            give back {ok: no, found: no, value: nothing, message: "Key must be non-empty text."}
        end
        set tg_existing to lookup(tx_view_entries(tg_tx), tg_key)
        give back {ok: yes, found: tg_existing.found, value: tg_existing.value, message: ""}
    end
    to tx_has(th_tx, th_key)
        if not valid_transaction_view(th_tx) then
            give back no
        end
        if not is_key(th_key) then
            give back no
        end
        give back lookup(tx_view_entries(th_tx), th_key).found
    end
    to tx_keys(tk_tx)
        if not valid_transaction_view(tk_tx) then
            give back []
        end
        give back sorted_keys(tx_view_entries(tk_tx))
    end
    to tx_entries(te_tx)
        if not valid_transaction_view(te_tx) then
            give back []
        end
        give back sorted_entries(tx_view_entries(te_tx))
    end
    to tx_scan(ts_tx, ts_prefix)
        if not valid_transaction_view(ts_tx) then
            give back []
        end
        if not is_text(ts_prefix) then
            give back []
        end
        set ts_result to []
        for each ts_entry in sorted_entries(tx_view_entries(ts_tx))
            if starts_with(ts_entry.key, ts_prefix) then
                set ts_result to push(ts_result, ts_entry)
            end
        end
        give back ts_result
    end
    to tx_put(tp_tx, tp_key, tp_value)
        if not valid_transaction(tp_tx) then
            give back {ok: no, tx: tp_tx, message: "Transaction must be a valid transaction record."}
        end
        if not is_key(tp_key) then
            give back {ok: no, tx: tp_tx, message: "Key must be non-empty text."}
        end
        if not is_text(tp_value) then
            give back {ok: no, tx: tp_tx, message: "Value must be text."}
        end
        if not is_value(tp_value) then
            give back {ok: no, tx: tp_tx, message: "Value is too large."}
        end
        set tp_op to {op: OP_PUT, key: tp_key, value: tp_value}
        give back {ok: yes, tx: {state: tp_tx.state, ops: push(tp_tx.ops, tp_op), snapshot: tp_tx.snapshot, read_seq: tp_tx.read_seq, epoch: tp_tx.epoch}, message: ""}
    end
    to tx_delete(td_tx, td_key)
        if not valid_transaction(td_tx) then
            give back {ok: no, tx: td_tx, message: "Transaction must be a valid transaction record."}
        end
        if not is_key(td_key) then
            give back {ok: no, tx: td_tx, message: "Key must be non-empty text."}
        end
        set td_op to {op: OP_DELETE, key: td_key}
        give back {ok: yes, tx: {state: td_tx.state, ops: push(td_tx.ops, td_op), snapshot: td_tx.snapshot, read_seq: td_tx.read_seq, epoch: td_tx.epoch}, message: ""}
    end
    to tx_effective(txeff_tx, txeff_key)
        if not valid_transaction_view(txeff_tx) then
            give back {found: no, value: nothing}
        end
        set txeff_found to lookup(txeff_tx.snapshot.entries, txeff_key)
        set txeff_exists to txeff_found.found
        set txeff_value to txeff_found.value
        for each txeff_op in txeff_tx.ops
            if txeff_op.key is txeff_key then
                if txeff_op.op is OP_PUT then
                    set txeff_exists to yes
                    set txeff_value to txeff_op.value
                else
                    set txeff_exists to no
                    set txeff_value to nothing
                end
            end
        end
        give back {found: txeff_exists, value: txeff_value}
    end
    to tx_append(ta_tx, ta_key, ta_suffix)
        if not valid_transaction(ta_tx) then
            give back {ok: no, tx: ta_tx, existed: no, message: "Transaction must be a valid transaction record."}
        end
        if not is_key(ta_key) then
            give back {ok: no, tx: ta_tx, existed: no, message: "Key must be non-empty text."}
        end
        if not is_text(ta_suffix) then
            give back {ok: no, tx: ta_tx, existed: no, message: "Value must be text."}
        end
        if length(ta_suffix) > MAX_VALUE_LENGTH then
            give back {ok: no, tx: ta_tx, existed: no, message: "Value is too large."}
        end
        set ta_existing to tx_effective(ta_tx, ta_key)
        set ta_base to ""
        if ta_existing.found is yes then
            set ta_base to ta_existing.value
        end
        set ta_added to tx_put(ta_tx, ta_key, ta_base + ta_suffix)
        give back {ok: ta_added.ok, tx: ta_added.tx, existed: ta_existing.found, message: ta_added.message}
    end
    to tx_rename(tr_tx, tr_old, tr_new)
        if not valid_transaction(tr_tx) then
            give back {ok: no, tx: tr_tx, existed: no, message: "Transaction must be a valid transaction record."}
        end
        if not is_key(tr_old) then
            give back {ok: no, tx: tr_tx, existed: no, message: "Key must be non-empty text."}
        end
        if not is_key(tr_new) then
            give back {ok: no, tx: tr_tx, existed: no, message: "New key must be non-empty text."}
        end
        set tr_existing to tx_effective(tr_tx, tr_old)
        if tr_existing.found is no then
            give back {ok: no, tx: tr_tx, existed: no, message: "Key not found: " + tr_old + "."}
        end
        if tr_old is tr_new then
            give back {ok: yes, tx: tr_tx, existed: yes, message: ""}
        end
        set tr_deleted to tx_delete(tr_tx, tr_old)
        set tr_added to tx_put(tr_deleted.tx, tr_new, tr_existing.value)
        give back {ok: tr_added.ok, tx: tr_added.tx, existed: yes, message: tr_added.message}
    end
    to check_conflicts(cc_tx, cc_current)
        if not valid_transaction(cc_tx) then
            give back {conflict: yes, message: "Transaction must be a valid transaction record."}
        end
        if not valid_store_state(cc_current) then
            give back {conflict: yes, message: "Current state must be a valid store record."}
        end
        if cc_tx.epoch is not cc_current.epoch then
            give back {conflict: yes, message: "Store was compacted after the transaction began."}
        end
        if cc_current.next_seq - 1 < cc_tx.read_seq then
            give back {conflict: yes, message: "Store was reset or truncated after the transaction began."}
        end
        if is_record(cc_tx.state) then
            set cc_known to field_or(cc_tx.state, "history", nothing)
            if is_list(cc_known) and is_list(cc_current.history) then
                set cc_compare to cc_tx.read_seq
                if cc_compare < 0 then
                    set cc_compare to 0
                end
                if length(cc_known) < cc_compare then
                    set cc_compare to length(cc_known)
                end
                if length(cc_current.history) < cc_compare then
                    set cc_compare to length(cc_current.history)
                end
                if same_history(take(cc_current.history, cc_compare), take(cc_known, cc_compare)) is no then
                    give back {conflict: yes, message: "Store history changed after the transaction began."}
                end
            end
        end
        for each cc_key in write_keys(cc_tx.ops)
            if latest_seq(cc_current.versions, cc_key) > cc_tx.read_seq then
                give back {conflict: yes, message: "Write conflict on key '" + cc_key + "'."}
            end
        end
        give back {conflict: no, message: ""}
    end
    to commit_apply(ca_state, ca_ops)
        if not valid_store_state(ca_state) then
            give back {ok: no, state: ca_state, applied: 0, message: "State must be a valid store record."}
        end
        set ca_checked to ops_valid(ca_ops)
        if ca_checked.ok is no then
            give back {ok: no, state: ca_state, applied: 0, message: ca_checked.message}
        end
        set ca_synced to synchronize_state(ca_state)
        if ca_synced.ok is no then
            give back {ok: no, state: ca_state, applied: 0, message: "Cannot append to store: " + ca_synced.message}
        end
        set ca_state to ca_synced.state
        if ca_state.next_seq >= MAX_SAFE_INTEGER then
            give back {ok: no, state: ca_state, applied: 0, message: "Store sequence space is exhausted."}
        end
        set ca_record to {v: FORMAT_VERSION, op: OP_BATCH, seq: ca_state.next_seq, ops: ca_ops, gen: ca_state.epoch}
        set ca_line to format_record(ca_record)
        if length(bytes.from_text(ca_line)) > MAX_RECORD_BYTES then
            give back {ok: no, state: ca_state, applied: 0, message: "batch record is too large"}
        end
        set ca_appended to append_line(ca_state.path, ca_line)
        if ca_appended.ok is no then
            give back {ok: no, state: ca_state, applied: 0, message: "Cannot append to store: " + ca_appended.message}
        end
        set ca_next_state to {path: ca_state.path, entries: apply_record(ca_state.entries, ca_record), versions: versions_apply_record(ca_state.versions, ca_record), history: push(ca_state.history, ca_record), next_seq: ca_state.next_seq + 1, records: ca_state.records + 1, repaired: ca_state.repaired, dropped: ca_state.dropped, recovered: ca_state.recovered, epoch: ca_state.epoch}
        give back {ok: yes, state: ca_next_state, applied: length(ca_ops), message: ""}
    end
    to commit(cm_tx)
        if not valid_transaction(cm_tx) then
            give back {ok: no, state: cm_tx, applied: 0, conflict: no, message: "Transaction must be a valid transaction record."}
        end
        if length(cm_tx.ops) is 0 then
            give back {ok: yes, state: cm_tx.state, applied: 0, conflict: no, message: ""}
        end
        set cm_ops_checked to ops_valid(cm_tx.ops)
        if cm_ops_checked.ok is no then
            give back {ok: no, state: cm_tx.state, applied: 0, conflict: no, message: cm_ops_checked.message}
        end
        set cm_opened to open_store(cm_tx.state.path)
        if cm_opened.ok is no then
            give back {ok: no, state: cm_tx.state, applied: 0, conflict: no, message: cm_opened.message}
        end
        set cm_current to cm_opened.state
        set cm_checked to check_conflicts(cm_tx, cm_current)
        if cm_checked.conflict is yes then
            give back {ok: no, state: cm_current, applied: 0, conflict: yes, message: cm_checked.message}
        end
        set cm_synced to synchronize_state(cm_current)
        if cm_synced.ok is no then
            give back {ok: no, state: cm_current, applied: 0, conflict: no, message: "Cannot append to store: " + cm_synced.message}
        end
        set cm_current to cm_synced.state
        set cm_rechecked to check_conflicts(cm_tx, cm_current)
        if cm_rechecked.conflict is yes then
            give back {ok: no, state: cm_current, applied: 0, conflict: yes, message: cm_rechecked.message}
        end
        if cm_current.next_seq >= MAX_SAFE_INTEGER then
            give back {ok: no, state: cm_current, applied: 0, conflict: no, message: "Store sequence space is exhausted."}
        end
        set cm_record to {v: FORMAT_VERSION, op: OP_BATCH, seq: cm_current.next_seq, ops: cm_tx.ops, gen: cm_current.epoch}
        set cm_line to format_record(cm_record)
        if length(bytes.from_text(cm_line)) > MAX_RECORD_BYTES then
            give back {ok: no, state: cm_current, applied: 0, conflict: no, message: "batch record is too large"}
        end
        set cm_appended to append_line(cm_current.path, cm_line)
        if cm_appended.ok is no then
            give back {ok: no, state: cm_current, applied: 0, conflict: no, message: "Cannot append to store: " + cm_appended.message}
        end
        set cm_next_state to {path: cm_current.path, entries: apply_record(cm_current.entries, cm_record), versions: versions_apply_record(cm_current.versions, cm_record), history: push(cm_current.history, cm_record), next_seq: cm_current.next_seq + 1, records: cm_current.records + 1, repaired: cm_current.repaired, dropped: cm_current.dropped, recovered: cm_current.recovered, epoch: cm_current.epoch}
        give back {ok: yes, state: cm_next_state, applied: length(cm_tx.ops), conflict: no, message: ""}
    end
    to rollback(rb_tx)
        if not valid_transaction(rb_tx) then
            give back {ok: no, state: rb_tx, message: "Transaction must be a valid transaction record."}
        end
        if not is_record(rb_tx) then
            give back {ok: no, state: rb_tx, message: "Transaction is not valid."}
        end
        give back {ok: yes, state: field_or(rb_tx, "state", rb_tx), message: ""}
    end
    to compact(cp_state)
        if not is_record(cp_state) then
            give back {ok: no, state: cp_state, before_records: 0, after_records: 0, message: "Cannot compact store: Store state is not valid."}
        end
        if not valid_store_state(cp_state) then
            give back {ok: no, state: cp_state, before_records: 0, after_records: 0, message: "Cannot compact store: State must be a valid store record."}
        end
        if not is_text(cp_state.path) then
            give back {ok: no, state: cp_state, before_records: cp_state.records, after_records: cp_state.records, message: "Cannot compact store: Store path must be text."}
        end
        if trim(cp_state.path) is "" then
            give back {ok: no, state: cp_state, before_records: cp_state.records, after_records: cp_state.records, message: "Cannot compact store: Store path must not be empty."}
        end
        set cp_synced to synchronize_state(cp_state)
        if cp_synced.ok is yes then
            set cp_state to cp_synced.state
        end
        if cp_state.epoch >= MAX_SAFE_INTEGER then
            give back {ok: no, state: cp_state, before_records: cp_state.records, after_records: cp_state.records, message: "Cannot compact store: compaction epoch is exhausted."}
        end
        set cp_before to cp_state.records
        set cp_ops to []
        for each cp_entry in sorted_entries(cp_state.entries)
            set cp_ops to push(cp_ops, {op: OP_PUT, key: cp_entry.key, value: cp_entry.value})
        end
        set cp_epoch to 0
        set cp_content to ""
        set cp_after to 0
        set cp_next_seq to 1
        set cp_versions to empty_versions()
        set cp_history to []
        if length(cp_ops) > MAX_BATCH_OPS then
            give back {ok: no, state: cp_state, before_records: cp_before, after_records: cp_before, message: "Cannot compact store: too many keys for a single compaction record."}
        end
        if length(cp_ops) > 0 then
            set cp_epoch to cp_state.epoch + 1
            set cp_record to {v: FORMAT_VERSION, op: OP_BATCH, seq: 1, ops: cp_ops, gen: cp_epoch}
            set cp_content to format_record(cp_record)
            set cp_after to 1
            set cp_next_seq to 2
            set cp_versions to versions_apply_record(cp_versions, cp_record)
            set cp_history to [cp_record]
        else if length(cp_state.history) > 0 or cp_state.epoch > 0 then
            set cp_epoch to cp_state.epoch + 1
            set cp_record to {v: FORMAT_VERSION, op: OP_BATCH, seq: 1, ops: [], gen: cp_epoch}
            set cp_content to format_record(cp_record)
            set cp_after to 1
            set cp_next_seq to 2
            set cp_history to [cp_record]
        end
        set cp_written to write_atomic_file(cp_state.path, cp_content, "compact")
        if cp_written.ok is no then
            give back {ok: no, state: cp_state, before_records: cp_before, after_records: cp_before, message: "Cannot compact store: " + cp_written.message}
        end
        set cp_next_state to {path: cp_state.path, entries: cp_state.entries, versions: cp_versions, history: cp_history, next_seq: cp_next_seq, records: cp_after, repaired: no, dropped: 0, recovered: cp_state.recovered, epoch: cp_epoch}
        give back {ok: yes, state: cp_next_state, before_records: cp_before, after_records: cp_after, message: ""}
    end
    to stats(st_state)
        if not valid_store_state(st_state) then
            give back {ok: no, keys: 0, records: 0, next_seq: 0, epoch: 0, repaired: no, dropped: 0, recovered: no, path: "", bytes: 0, message: "State must be a valid store record."}
        end
        if not is_record(st_state) then
            give back {ok: no, keys: 0, records: 0, next_seq: 0, epoch: 0, repaired: no, dropped: 0, recovered: no, path: nothing, bytes: 0, message: "Store state is not valid."}
        end
        set st_path to field_or(st_state, "path", nothing)
        if not is_text(st_path) then
            give back {ok: no, keys: 0, records: 0, next_seq: 0, epoch: 0, repaired: no, dropped: 0, recovered: no, path: st_path, bytes: 0, message: "Store path must be text."}
        end
        set st_entries to field_or(st_state, "entries", empty_entries())
        set st_keys to 0
        if is_record(st_entries) then
            if is_list(st_entries.entries) then
                set st_keys to length(st_entries.entries)
            end
        end
        set st_bytes to 0
        if files.exists(st_path) then
            try
                set st_bytes to length(files.read(st_path))
            catch error of Error st_problem
                set st_bytes to 0
            end
        end
        give back {ok: yes, keys: st_keys, records: value_or(field_or(st_state, "records", 0), 0), next_seq: value_or(field_or(st_state, "next_seq", 0), 0), epoch: value_or(field_or(st_state, "epoch", 0), 0), repaired: field_or(st_state, "repaired", no), dropped: value_or(field_or(st_state, "dropped", 0), 0), recovered: field_or(st_state, "recovered", no), path: st_path, bytes: st_bytes, message: ""}
    end
    to close_store(cs_state)
        if not valid_store_state(cs_state) then
            give back {ok: no, state: cs_state, message: "State must be a valid store record."}
        end
        give back {ok: yes, state: cs_state, message: ""}
    end
    to lock_payload(lp_pid, lp_session)
        set lp_now to time.now().seconds
        give back {pid: lp_pid, session: lp_session, app: APP_NAME, version: APP_VERSION, started_epoch: lp_now, heartbeat: lp_now, beats: 0}
    end
    to lock_valid(lv_owner)
        if not is_record(lv_owner) then
            give back no
        end
        set lv_pid to field_or(lv_owner, "pid", nothing)
        if not is_whole_number(lv_pid) then
            give back no
        end
        if lv_pid <= 0 then
            give back no
        end
        if lv_pid > MAX_LOCK_PID then
            give back no
        end
        set lv_session to field_or(lv_owner, "session", nothing)
        if not is_text(lv_session) then
            give back no
        end
        if trim(lv_session) is "" then
            give back no
        end
        if length(lv_session) > 4096 then
            give back no
        end
        if regex.is_match(lv_session, "[\u0000-\u001F\u007F]") then
            give back no
        end
        set lv_app to field_or(lv_owner, "app", APP_NAME)
        if not is_text(lv_app) then
            give back no
        end
        if lv_app is not "" and lv_app is not APP_NAME then
            give back no
        end
        set lv_beats to field_or(lv_owner, "beats", 0)
        if not is_whole_number(lv_beats) then
            give back no
        end
        if lv_beats < 0 then
            give back no
        end
        if lv_beats > MAX_LOCK_BEATS then
            give back no
        end
        set lv_heartbeat to field_or(lv_owner, "heartbeat", 0)
        if not is_whole_number(lv_heartbeat) then
            give back no
        end
        if lv_heartbeat < 0 then
            give back no
        end
        if lv_heartbeat > time.now().seconds + MAX_CLOCK_SKEW_SECONDS then
            give back no
        end
        set lv_started to field_or(lv_owner, "started_epoch", 0)
        if not is_whole_number(lv_started) then
            give back no
        end
        if lv_started < 0 then
            give back no
        end
        if lv_started > time.now().seconds + MAX_CLOCK_SKEW_SECONDS then
            give back no
        end
        set lv_version to field_or(lv_owner, "version", "")
        if not is_text(lv_version) then
            give back no
        end
        give back yes
    end
    to read_lock(rl_path)
        if not is_text(rl_path) then
            give back {ok: no, owner: nothing, message: "no lock path given"}
        end
        if trim(rl_path) is "" then
            give back {ok: no, owner: nothing, message: "no lock path given"}
        end
        if path_has_symlink_parent(rl_path) then
            give back {ok: no, owner: nothing, message: "lock path contains a symlink: " + rl_path}
        end
        set rl_meta to safe_lstat(rl_path)
        if rl_meta is nothing then
            if files.exists(rl_path) then
                give back {ok: no, owner: nothing, message: "lock is not accessible: " + rl_path}
            end
            give back {ok: no, owner: nothing, message: "lock not found: " + rl_path}
        end
        if not regular_file_meta(rl_meta) then
            give back {ok: no, owner: nothing, message: "lock is not a regular file: " + rl_path}
        end
        set rl_size to field_or(rl_meta, "size", 0)
        if is_number(rl_size) and rl_size > MAX_LOCK_BYTES then
            give back {ok: no, owner: nothing, message: "lock file is too large: " + rl_path}
        end
        set rl_text to ""
        try
            set rl_text to files.read(rl_path)
        catch error of Error rl_problem
            give back {ok: no, owner: nothing, message: "cannot read lock " + rl_path + ": " + rl_problem.message}
        end
        if length(bytes.from_text(rl_text)) > MAX_LOCK_BYTES then
            give back {ok: no, owner: nothing, message: "lock file is too large: " + rl_path}
        end
        set rl_trimmed to text.trim(strip_bom(rl_text))
        if json_has_duplicate_keys(rl_trimmed) is yes then
            give back {ok: no, owner: nothing, message: "lock has duplicate JSON fields"}
        end
        set rl_owner to nothing
        try
            set rl_owner to json.parse(rl_trimmed)
        catch error of Error rl_parse_problem
            give back {ok: no, owner: nothing, message: "lock is not valid JSON"}
        end
        if not is_record(rl_owner) then
            give back {ok: no, owner: nothing, message: "lock payload is not an object"}
        end
        if lock_valid(rl_owner) is no then
            give back {ok: no, owner: nothing, message: "lock payload is invalid"}
        end
        give back {ok: yes, owner: rl_owner, message: ""}
    end
    to pid_alive(pa_pid, pa_root)
        if not is_whole_number(pa_pid) then
            give back no
        end
        if pa_pid <= 0 then
            give back no
        end
        if pa_pid > MAX_LOCK_PID then
            give back no
        end
        if not is_text(pa_root) then
            give back no
        end
        if trim(pa_root) is "" then
            give back no
        end
        give back files.exists(pa_root + "/" + to_text(pa_pid))
    end
    to lock_status(ls_path, ls_root)
        if not is_text(ls_path) then
            give back {ok: no, path: ls_path, locked: no, stale: no, owner: nothing, message: "no lock path given"}
        end
        if trim(ls_path) is "" then
            give back {ok: no, path: ls_path, locked: no, stale: no, owner: nothing, message: "no lock path given"}
        end
        if files.exists(ls_path) is no then
            give back {ok: yes, path: ls_path, locked: no, stale: no, owner: nothing, message: ""}
        end
        set ls_read to read_lock(ls_path)
        if ls_read.ok is no then
            give back {ok: yes, path: ls_path, locked: yes, stale: yes, owner: nothing, message: ls_read.message}
        end
        set ls_pid to field_or(ls_read.owner, "pid", 0)
        if pid_alive(ls_pid, ls_root) is yes then
            give back {ok: yes, path: ls_path, locked: yes, stale: no, owner: ls_read.owner, message: ""}
        end
        give back {ok: yes, path: ls_path, locked: yes, stale: yes, owner: ls_read.owner, message: ""}
    end
    to lock_heartbeat_stale(lhs_owner, lhs_max_age)
        if not is_number(lhs_max_age) or lhs_max_age <= 0 then
            give back no
        end
        set lhs_hb to field_or(lhs_owner, "heartbeat", nothing)
        if not is_whole_number(lhs_hb) then
            give back no
        end
        set lhs_now to time.now().seconds
        if lhs_hb <= lhs_now and lhs_now - lhs_hb > lhs_max_age then
            give back yes
        end
        give back no
    end
    to lock_reclaimable(lr_path, lr_root, lr_max_age)
        set lr_read to read_lock(lr_path)
        if lr_read.ok is no then
            if files.exists(lr_path) then
                set lr_meta to safe_lstat(lr_path)
                if lr_meta is nothing then
                    give back no
                end
                if not regular_file_meta(lr_meta) then
                    give back no
                end
                set lr_size to field_or(lr_meta, "size", 0)
                if is_number(lr_size) and lr_size > MAX_LOCK_BYTES then
                    give back no
                end
                give back yes
            end
            give back no
        end
        set lr_pid to field_or(lr_read.owner, "pid", 0)
        if pid_alive(lr_pid, lr_root) is no then
            give back yes
        end
        if lock_heartbeat_stale(lr_read.owner, lr_max_age) is yes then
            give back yes
        end
        give back no
    end
    to reclaim_lock(rcl_path, rcl_payload, rcl_root, rcl_max_age)
        set rcl_guard to rcl_path + ".reclaim"
        if files.exists(rcl_guard) then
            set rcl_guard_read to read_lock(rcl_guard)
            if rcl_guard_read.ok is yes then
                if pid_alive(field_or(rcl_guard_read.owner, "pid", 0), rcl_root) is no then
                    remove_file_quiet(rcl_guard)
                end
            end
        end
        set rcl_guard_created to no
        try
            set rcl_guard_created to files.create_exclusive(rcl_guard, rcl_payload)
        catch error
            set rcl_guard_created to no
        end
        if rcl_guard_created is no then
            give back no
        end
        if lock_reclaimable(rcl_path, rcl_root, rcl_max_age) is no then
            remove_file_quiet(rcl_guard)
            give back no
        end
        set rcl_before to ""
        try
            set rcl_before to files.read(rcl_path)
        catch error
            remove_file_quiet(rcl_guard)
            give back no
        end
        set rcl_tomb to unique_temp_path(rcl_path, "stale")
        if rcl_tomb is "" then
            remove_file_quiet(rcl_guard)
            give back no
        end
        try
            files.rename(rcl_path, rcl_tomb)
        catch error
            remove_file_quiet(rcl_guard)
            give back no
        end
        set rcl_tomb_read to read_lock(rcl_tomb)
        if rcl_tomb_read.ok is yes then
            if lock_reclaimable(rcl_tomb, rcl_root, rcl_max_age) is no then
                try
                    files.rename(rcl_tomb, rcl_path)
                catch error
                end
                remove_file_quiet(rcl_guard)
                give back no
            end
        else
            set rcl_after to ""
            try
                set rcl_after to files.read(rcl_tomb)
            catch error
                set rcl_after to "\u0000-sentinel"
            end
            if rcl_after is not rcl_before then
                try
                    files.rename(rcl_tomb, rcl_path)
                catch error
                end
                remove_file_quiet(rcl_guard)
                give back no
            end
        end
        set rcl_created to no
        try
            set rcl_created to files.create_exclusive(rcl_path, rcl_payload)
        catch error
            set rcl_created to no
        end
        remove_file_quiet(rcl_tomb)
        remove_file_quiet(rcl_guard)
        give back rcl_created
    end
    to acquire_lock_internal(ali_path, ali_pid, ali_session, ali_root, ali_max_age)
        if not is_text(ali_path) then
            give back {ok: no, acquired: no, stale: no, owner: nothing, message: "no lock path given"}
        end
        if trim(ali_path) is "" then
            give back {ok: no, acquired: no, stale: no, owner: nothing, message: "no lock path given"}
        end
        if path_has_symlink_component(ali_path) then
            give back {ok: no, acquired: no, stale: no, owner: nothing, message: "lock path contains a symlink: " + ali_path}
        end
        if not is_whole_number(ali_pid) then
            give back {ok: no, acquired: no, stale: no, owner: nothing, message: "lock pid must be a whole number"}
        end
        if ali_pid <= 0 then
            give back {ok: no, acquired: no, stale: no, owner: nothing, message: "lock pid must be a whole number"}
        end
        if not is_text(ali_session) then
            give back {ok: no, acquired: no, stale: no, owner: nothing, message: "lock session must be text"}
        end
        if trim(ali_session) is "" then
            give back {ok: no, acquired: no, stale: no, owner: nothing, message: "lock session must not be empty"}
        end
        if not is_whole_number(ali_max_age) then
            give back {ok: no, acquired: no, stale: no, owner: nothing, message: "lock stale age must be a whole non-negative number"}
        end
        if ali_max_age < 0 then
            give back {ok: no, acquired: no, stale: no, owner: nothing, message: "lock stale age must be a whole non-negative number"}
        end
        set ali_payload to lock_payload(ali_pid, ali_session)
        set ali_payload_text to json.stringify(ali_payload) + "\n"
        set ali_stale to no
        if files.exists(ali_path) is yes then
            set ali_current to read_lock(ali_path)
            if ali_current.ok is yes then
                set ali_owner_pid to value_or(field_or(ali_current.owner, "pid", 0), 0)
                if ali_owner_pid is ali_pid then
                    if field_or(ali_current.owner, "session", "") is ali_session then
                        set ali_replaced to write_atomic_file(ali_path, ali_payload_text, "lock")
                        if ali_replaced.ok is no then
                            give back {ok: no, acquired: no, stale: no, owner: ali_current.owner, message: "cannot write lock " + ali_path + ": " + ali_replaced.message}
                        end
                        give back {ok: yes, acquired: yes, stale: no, owner: ali_payload, message: ""}
                    end
                    if lock_heartbeat_stale(ali_current.owner, ali_max_age) is no then
                        give back {ok: no, acquired: no, stale: no, owner: ali_current.owner, message: "another app-kv writer holds the lock (pid " + to_text(ali_owner_pid) + ")"}
                    end
                end
            end
            if lock_reclaimable(ali_path, ali_root, ali_max_age) is no then
                set ali_holder to nothing
                if ali_current.ok is yes then
                    set ali_holder to ali_current.owner
                end
                set ali_holder_pid to value_or(field_or(ali_holder, "pid", 0), 0)
                give back {ok: no, acquired: no, stale: no, owner: ali_holder, message: "another app-kv writer holds the lock (pid " + to_text(ali_holder_pid) + ")"}
            end
            set ali_stale to yes
            set ali_reclaimed to reclaim_lock(ali_path, ali_payload_text, ali_root, ali_max_age)
            if ali_reclaimed is no then
                give back {ok: no, acquired: no, stale: yes, owner: nothing, message: "another app-kv writer is reclaiming the lock"}
            end
            give back {ok: yes, acquired: yes, stale: yes, owner: ali_payload, message: ""}
        end
        if files.exists(ali_path + ".reclaim") is yes then
            give back {ok: no, acquired: no, stale: no, owner: nothing, message: "another app-kv writer is reclaiming the lock"}
        end
        set ali_created to no
        try
            set ali_created to files.create_exclusive(ali_path, ali_payload_text)
        catch error
            set ali_created to no
        end
        if ali_created is no then
            set ali_retry to read_lock(ali_path)
            give back {ok: no, acquired: no, stale: no, owner: ali_retry.owner, message: "another app-kv writer holds the lock"}
        end
        set ali_verified to read_lock(ali_path)
        if ali_verified.ok is yes then
            if field_or(ali_verified.owner, "pid", 0) is ali_pid then
                if field_or(ali_verified.owner, "session", "") is ali_session then
                    give back {ok: yes, acquired: yes, stale: ali_stale, owner: ali_payload, message: ""}
                end
            end
        end
        remove_file_quiet(ali_path)
        give back {ok: no, acquired: no, stale: ali_stale, owner: ali_payload, message: "cannot verify lock " + ali_path}
    end
    to acquire_lock(al_path, al_pid, al_session, al_root)
        give back acquire_lock_internal(al_path, al_pid, al_session, al_root, 0)
    end
    to acquire_lock_aged(ala_path, ala_pid, ala_session, ala_root, ala_max_age)
        give back acquire_lock_internal(ala_path, ala_pid, ala_session, ala_root, ala_max_age)
    end
    to release_lock_checked(rc_path, rc_pid, rc_session, rc_need_session)
        if not is_text(rc_path) then
            give back {ok: no, released: no, message: "no lock path given"}
        end
        if trim(rc_path) is "" then
            give back {ok: no, released: no, message: "no lock path given"}
        end
        if path_has_symlink_component(rc_path) then
            give back {ok: no, released: no, message: "lock path contains a symlink: " + rc_path}
        end
        if not is_whole_number(rc_pid) then
            give back {ok: no, released: no, message: "lock pid must be a whole number"}
        end
        if rc_pid <= 0 then
            give back {ok: no, released: no, message: "lock pid must be a whole number"}
        end
        if rc_need_session is yes then
            if not is_text(rc_session) then
                give back {ok: no, released: no, message: "lock session must not be empty"}
            end
            if trim(rc_session) is "" then
                give back {ok: no, released: no, message: "lock session must not be empty"}
            end
        end
        set rc_meta to safe_lstat(rc_path)
        if rc_meta is nothing then
            if files.exists(rc_path) is no then
                give back {ok: yes, released: no, message: ""}
            end
        end
        if files.exists(rc_path) is no then
            give back {ok: no, released: no, message: "lock is not accessible: " + rc_path}
        end
        set rc_current to read_lock(rc_path)
        if rc_current.ok is no then
            give back {ok: no, released: no, message: "lock is not valid: " + rc_current.message}
        end
        set rc_owner_pid to value_or(field_or(rc_current.owner, "pid", 0), 0)
        set rc_owner_session to to_text(field_or(rc_current.owner, "session", ""))
        if rc_owner_pid is not rc_pid then
            give back {ok: no, released: no, message: "lock is owned by pid " + to_text(rc_owner_pid)}
        end
        if rc_need_session is yes and rc_owner_session is not rc_session then
            give back {ok: no, released: no, message: "lock is owned by another session"}
        end
        set rc_tomb to unique_temp_path(rc_path, "release")
        if rc_tomb is "" then
            give back {ok: no, released: no, message: "cannot choose lock release path for " + rc_path}
        end
        try
            files.rename(rc_path, rc_tomb)
        catch error of Error rc_problem
            give back {ok: no, released: no, message: "cannot remove lock " + rc_path + ": " + rc_problem.message}
        end
        set rc_detached to read_lock(rc_tomb)
        set rc_match to no
        if rc_detached.ok is yes then
            if field_or(rc_detached.owner, "pid", 0) is rc_pid then
                if rc_need_session is no or field_or(rc_detached.owner, "session", "") is rc_session then
                    set rc_match to yes
                end
            end
        end
        if rc_match is no then
            set rc_restore_text to ""
            try
                set rc_restore_text to files.read(rc_tomb)
            catch error
                set rc_restore_text to ""
            end
            remove_file_quiet(rc_tomb)
            if rc_restore_text is not "" and files.exists(rc_path) is no then
                try
                    files.create_exclusive(rc_path, rc_restore_text)
                catch error
                end
            end
            give back {ok: no, released: no, message: "lock changed during release"}
        end
        try
            files.delete(rc_tomb)
        catch error of Error rc_delete_problem
            give back {ok: no, released: no, message: "cannot remove lock " + rc_path + ": " + rc_delete_problem.message}
        end
        give back {ok: yes, released: yes, message: ""}
    end
    to release_lock_session(rls_path, rls_pid, rls_session)
        if not is_text(rls_session) then
            give back {ok: no, released: no, message: "lock session must not be empty"}
        end
        if trim(rls_session) is "" then
            give back {ok: no, released: no, message: "lock session must not be empty"}
        end
        give back release_lock_checked(rls_path, rls_pid, rls_session, yes)
    end
    to heartbeat_lock(hb_path, hb_pid, hb_session)
        if not is_text(hb_path) then
            give back {ok: no, refreshed: no, owner: nothing, message: "no lock path given"}
        end
        if trim(hb_path) is "" then
            give back {ok: no, refreshed: no, owner: nothing, message: "no lock path given"}
        end
        if path_has_symlink_component(hb_path) then
            give back {ok: no, refreshed: no, owner: nothing, message: "lock path contains a symlink: " + hb_path}
        end
        if not is_whole_number(hb_pid) then
            give back {ok: no, refreshed: no, owner: nothing, message: "lock pid must be a whole number"}
        end
        if hb_pid <= 0 then
            give back {ok: no, refreshed: no, owner: nothing, message: "lock pid must be a whole number"}
        end
        if not is_text(hb_session) then
            give back {ok: no, refreshed: no, owner: nothing, message: "lock session must not be empty"}
        end
        if trim(hb_session) is "" then
            give back {ok: no, refreshed: no, owner: nothing, message: "lock session must not be empty"}
        end
        if files.exists(hb_path) is no then
            give back {ok: yes, refreshed: no, owner: nothing, message: ""}
        end
        set hb_current to read_lock(hb_path)
        if hb_current.ok is no then
            give back {ok: no, refreshed: no, owner: nothing, message: "lock is not valid: " + hb_current.message}
        end
        set hb_owner_pid to value_or(field_or(hb_current.owner, "pid", 0), 0)
        set hb_owner_session to to_text(field_or(hb_current.owner, "session", ""))
        if hb_owner_pid is not hb_pid or hb_owner_session is not hb_session then
            give back {ok: no, refreshed: no, owner: hb_current.owner, message: "lock is owned by another session"}
        end
        set hb_now to time.now().seconds
        set hb_beats to value_or(field_or(hb_current.owner, "beats", 0), 0)
        if hb_beats >= MAX_LOCK_BEATS then
            give back {ok: no, refreshed: no, owner: hb_current.owner, message: "lock heartbeat counter is exhausted"}
        end
        set hb_next to {pid: hb_pid, session: hb_session, app: field_or(hb_current.owner, "app", APP_NAME), version: field_or(hb_current.owner, "version", APP_VERSION), started_epoch: field_or(hb_current.owner, "started_epoch", hb_now), heartbeat: hb_now, beats: hb_beats + 1}
        set hb_written to write_atomic_file(hb_path, json.stringify(hb_next) + "\n", "lock")
        if hb_written.ok is no then
            give back {ok: no, refreshed: no, owner: hb_current.owner, message: "cannot write lock " + hb_path + ": " + hb_written.message}
        end
        give back {ok: yes, refreshed: yes, owner: hb_next, message: ""}
    end
    to release_lock(rl_path, rl_pid)
        give back release_lock_checked(rl_path, rl_pid, "", no)
    end
    to default_lock_path(dlp_db)
        if not is_text(dlp_db) then
            give back ""
        end
        if trim(dlp_db) is "" then
            give back ""
        end
        give back dlp_db + LOCK_SUFFIX
    end
    to split_header(sh_text)
        if not is_text(sh_text) then
            give back {header_text: "", body: ""}
        end
        set sh_index to text.index_of(sh_text, "\n")
        if sh_index is nothing then
            give back {header_text: sh_text, body: ""}
        end
        give back {header_text: text.slice(sh_text, 0, sh_index), body: text.slice(sh_text, sh_index + 1, length(sh_text) - sh_index - 1)}
    end
    to backup_header(bh_state, bh_body)
        if not is_text(bh_body) then
            set bh_body to ""
        end
        if not is_record(bh_state) then
            set bh_state to empty_state("")
        end
        set bh_history to field_or(bh_state, "history", [])
        if not is_list(bh_history) then
            set bh_history to []
        end
        set bh_entries to field_or(bh_state, "entries", empty_entries())
        set bh_keys to 0
        if is_record(bh_entries) then
            if is_list(field_or(bh_entries, "entries", nothing)) then
                set bh_keys to length(bh_entries.entries)
            end
        end
        set bh_seq to value_or(field_or(bh_state, "next_seq", 1), 1) - 1
        set bh_gapped to no
        set bh_expected to 1
        for each bh_record in bh_history
            if not is_record(bh_record) then
                set bh_gapped to yes
            end
            if is_record(bh_record) then
                set bh_rec_seq to field_or(bh_record, "seq", 0)
                if not is_whole_number(bh_rec_seq) then
                    set bh_gapped to yes
                else if bh_rec_seq is not bh_expected then
                    set bh_gapped to yes
                    set bh_expected to bh_rec_seq + 1
                else
                    set bh_expected to bh_expected + 1
                end
            end
        end
        give back {format: BACKUP_FORMAT, v: FORMAT_VERSION, source: field_or(bh_state, "path", ""), seq: bh_seq, records: length(bh_history), keys: bh_keys, created: time.now().seconds, body_sha256: checksum_text(bh_body), gapped: bh_gapped}
    end
    to backup_manifest_payload(bmp_header)
        give back {format: field_or(bmp_header, "format", ""), v: field_or(bmp_header, "v", 0), source: field_or(bmp_header, "source", ""), seq: field_or(bmp_header, "seq", 0), records: field_or(bmp_header, "records", 0), keys: field_or(bmp_header, "keys", 0), created: field_or(bmp_header, "created", 0), body_sha256: field_or(bmp_header, "body_sha256", ""), gapped: field_or(bmp_header, "gapped", no)}
    end
    to backup_manifest_mac(bmm_header)
        give back checksum_text("manifest:" + json.stringify(backup_manifest_payload(bmm_header)))
    end
    to backup(bk_state, bk_path)
        if not valid_store_state(bk_state) then
            give back {ok: no, backup_path: bk_path, seq: 0, records: 0, keys: 0, bytes: 0, checksum: "", message: "State must be a valid store record."}
        end
        if not is_text(bk_path) then
            give back {ok: no, backup_path: bk_path, seq: 0, records: 0, keys: 0, bytes: 0, checksum: "", message: "Backup path must be text."}
        end
        if trim(bk_path) is "" then
            give back {ok: no, backup_path: bk_path, seq: 0, records: 0, keys: 0, bytes: 0, checksum: "", message: "Backup path must not be empty."}
        end
        if not is_record(bk_state) then
            give back {ok: no, backup_path: bk_path, seq: 0, records: 0, keys: 0, bytes: 0, checksum: "", message: "Store state is not valid."}
        end
        set bk_synced to synchronize_state(bk_state)
        if bk_synced.ok is no then
            give back {ok: no, backup_path: bk_path, seq: 0, records: 0, keys: 0, bytes: 0, checksum: "", message: "Cannot synchronize store for backup: " + bk_synced.message}
        end
        set bk_state to bk_synced.state
        set bk_source to field_or(bk_state, "path", nothing)
        set bk_history to field_or(bk_state, "history", nothing)
        set bk_entries to field_or(bk_state, "entries", nothing)
        if not is_text(bk_source) or not is_list(bk_history) or not is_record(bk_entries) then
            give back {ok: no, backup_path: bk_path, seq: 0, records: 0, keys: 0, bytes: 0, checksum: "", message: "Store state is not valid."}
        end
        if paths_alias(bk_path, bk_source) or paths_alias(bk_path, bk_source + ".tmp") or paths_alias(bk_path, bk_source + ".compact") or paths_alias(bk_path + ".tmp", bk_source) or paths_alias(bk_path + ".tmp", bk_source + ".compact") then
            give back {ok: no, backup_path: bk_path, seq: 0, records: 0, keys: 0, bytes: 0, checksum: "", message: "Backup path must differ from the live store path."}
        end
        set bk_body to ""
        for each bk_record in bk_history
            set bk_body to bk_body + format_record(bk_record)
        end
        set bk_header to backup_header(bk_state, bk_body)
        if integrity_key() is not "" then
            set bk_header to {format: bk_header.format, v: bk_header.v, source: bk_header.source, seq: bk_header.seq, records: bk_header.records, keys: bk_header.keys, created: bk_header.created, body_sha256: bk_header.body_sha256, gapped: bk_header.gapped, manifest_mac: backup_manifest_mac(bk_header)}
        end
        set bk_content to json.stringify(bk_header) + "\n" + bk_body
        if length(bytes.from_text(bk_content)) > MAX_BACKUP_BYTES then
            give back {ok: no, backup_path: bk_path, seq: 0, records: 0, keys: 0, bytes: 0, checksum: "", message: "Backup is too large (max " + to_text(MAX_BACKUP_BYTES) + " bytes)."}
        end
        set bk_written to write_atomic_file(bk_path, bk_content, "backup")
        if bk_written.ok is no then
            give back {ok: no, backup_path: bk_path, seq: 0, records: 0, keys: 0, bytes: 0, checksum: "", message: "Cannot write backup: " + bk_written.message}
        end
        give back {ok: yes, backup_path: bk_path, seq: bk_header.seq, records: bk_header.records, keys: bk_header.keys, bytes: length(bk_content), checksum: bk_header.body_sha256, message: ""}
    end
    to backup_failure(bf_message)
        give back {ok: no, header: nothing, records: [], lines: [], entries: empty_entries(), versions: empty_versions(), message: bf_message}
    end
    to read_backup(rb_path)
        if not is_text(rb_path) then
            give back backup_failure("Backup path must be text.")
        end
        if trim(rb_path) is "" then
            give back backup_failure("Backup path must not be empty.")
        end
        if path_has_symlink_parent(rb_path) then
            give back backup_failure("Cannot read backup: path contains a symlink")
        end
        set rb_meta to safe_lstat(rb_path)
        if rb_meta is nothing then
            if files.exists(rb_path) then
                give back backup_failure("Cannot read backup: path is not accessible")
            end
            give back backup_failure("Backup not found: " + rb_path)
        end
        if not regular_file_meta(rb_meta) then
            give back backup_failure("Cannot read backup: path is not a regular file")
        end
        set rb_size to field_or(rb_meta, "size", 0)
        if is_number(rb_size) and rb_size > MAX_BACKUP_BYTES then
            give back backup_failure("Cannot read backup: backup is too large (max " + to_text(MAX_BACKUP_BYTES) + " bytes)")
        end
        set rb_text to ""
        try
            set rb_text to files.read(rb_path)
        catch error of Error rb_problem
            give back backup_failure("Cannot read backup: " + rb_problem.message)
        end
        if length(bytes.from_text(rb_text)) > MAX_BACKUP_BYTES then
            give back backup_failure("Cannot read backup: backup is too large (max " + to_text(MAX_BACKUP_BYTES) + " bytes)")
        end
        set rb_text to strip_bom(rb_text)
        set rb_split to split_header(rb_text)
        if trim(rb_split.header_text) is "" then
            give back backup_failure("Backup has no manifest.")
        end
        set rb_header_text to text.trim(rb_split.header_text)
        if json_has_duplicate_keys(rb_header_text) is yes then
            give back backup_failure("Backup manifest has duplicate JSON fields.")
        end
        set rb_header to nothing
        try
            set rb_header to json.parse(rb_header_text)
        catch error of Error rb_parse_error
            give back backup_failure("Backup manifest is not valid JSON.")
        end
        if not is_record(rb_header) then
            give back backup_failure("Backup manifest is not an object.")
        end
        if rb_header.format is not BACKUP_FORMAT then
            give back backup_failure("Backup manifest has an unknown format.")
        end
        if rb_header.v is not FORMAT_VERSION then
            give back backup_failure("Backup manifest has an unsupported version.")
        end
        if not is_whole_number(rb_header.seq) then
            give back backup_failure("Backup manifest sequence must be a non-negative whole number.")
        end
        if not is_whole_number(rb_header.records) then
            give back backup_failure("Backup manifest record count must be a non-negative whole number.")
        end
        if not is_whole_number(rb_header.keys) then
            give back backup_failure("Backup manifest key count must be a non-negative whole number.")
        end
        if not is_text(rb_header.body_sha256) then
            give back backup_failure("Backup manifest has no body checksum.")
        end
        if length(rb_header.body_sha256) is not 64 then
            give back backup_failure("Backup manifest body checksum has an invalid length.")
        end
        if not is_text(field_or(rb_header, "source", nothing)) then
            give back backup_failure("Backup manifest has no source.")
        end
        set rb_created to field_or(rb_header, "created", nothing)
        if not is_whole_number(rb_created) then
            give back backup_failure("Backup manifest creation time must be a non-negative whole number.")
        end
        if rb_created < 0 then
            give back backup_failure("Backup manifest creation time must be a non-negative whole number.")
        end
        if rb_header.seq < 0 then
            give back backup_failure("Backup manifest sequence must be a non-negative whole number.")
        end
        if rb_header.records < 0 then
            give back backup_failure("Backup manifest record count must be a non-negative whole number.")
        end
        if rb_header.keys < 0 then
            give back backup_failure("Backup manifest key count must be a non-negative whole number.")
        end
        set rb_gapped to field_or(rb_header, "gapped", no)
        if rb_gapped is not yes and rb_gapped is not no then
            give back backup_failure("Backup manifest gapped flag must be yes or no.")
        end
        if integrity_key() is not "" then
            if not is_text(field_or(rb_header, "manifest_mac", nothing)) then
                give back backup_failure("Backup manifest is not authenticated.")
            end
            if constant_time_equal(backup_manifest_mac(rb_header), rb_header.manifest_mac) is no then
                give back backup_failure("Backup manifest authentication does not match.")
            end
        end
        if constant_time_equal(checksum_text(rb_split.body), rb_header.body_sha256) is no then
            give back backup_failure("Backup body checksum does not match its manifest.")
        end
        set rb_entries to empty_entries()
        set rb_versions to empty_versions()
        set rb_records to []
        set rb_lines to []
        set rb_expected to 1
        set rb_last_seq to 0
        if rb_split.body is not "" then
            for each rb_line in text.split(rb_split.body, "\n")
                set rb_clean_line to normalize_line(rb_line)
                if trim(rb_clean_line) is not "" then
                    set rb_parsed to parse_record_line(rb_clean_line)
                    if rb_parsed.ok is no then
                        give back backup_failure("Backup record is invalid: " + rb_parsed.message)
                    end
                    if rb_gapped is yes then
                        if rb_parsed.record.seq <= rb_last_seq then
                            give back backup_failure("Backup sequence gap is not increasing at " + to_text(rb_parsed.record.seq) + ".")
                        end
                    else
                        if rb_parsed.record.seq is not rb_expected then
                            give back backup_failure("Backup sequence gap at " + to_text(rb_expected) + ".")
                        end
                    end
                    set rb_entries to apply_record(rb_entries, rb_parsed.record)
                    set rb_versions to versions_apply_record(rb_versions, rb_parsed.record)
                    set rb_records to push(rb_records, rb_parsed.record)
                    set rb_lines to push(rb_lines, rb_clean_line)
                    set rb_last_seq to rb_parsed.record.seq
                    set rb_expected to rb_last_seq + 1
                end
            end
        end
        if length(rb_records) is not rb_header.records then
            give back backup_failure("Backup record count does not match its manifest.")
        end
        if length(rb_entries.entries) is not rb_header.keys then
            give back backup_failure("Backup key count does not match its manifest.")
        end
        if rb_header.seq is not rb_last_seq then
            give back backup_failure("Backup sequence does not match its manifest.")
        end
        give back {ok: yes, header: rb_header, records: rb_records, lines: rb_lines, entries: rb_entries, versions: rb_versions, message: ""}
    end
    to backup_info(bi_path)
        set bi_read to read_backup(bi_path)
        if bi_read.ok is no then
            give back {ok: no, path: bi_path, seq: 0, records: 0, keys: 0, created: 0, checksum: "", source: "", message: bi_read.message}
        end
        give back {ok: yes, path: bi_path, seq: bi_read.header.seq, records: bi_read.header.records, keys: bi_read.header.keys, created: bi_read.header.created, checksum: bi_read.header.body_sha256, source: bi_read.header.source, message: ""}
    end
    to restore(rs_path, rs_target)
        if not is_text(rs_path) then
            give back {ok: no, state: empty_state(""), restored: no, seq: 0, records: 0, keys: 0, message: "Restore source must be text."}
        end
        if trim(rs_path) is "" then
            give back {ok: no, state: empty_state(rs_target), restored: no, seq: 0, records: 0, keys: 0, message: "Restore source must not be empty."}
        end
        if not is_text(rs_target) then
            give back {ok: no, state: empty_state(""), restored: no, seq: 0, records: 0, keys: 0, message: "Restore target must be text."}
        end
        if trim(rs_target) is "" then
            give back {ok: no, state: empty_state(rs_target), restored: no, seq: 0, records: 0, keys: 0, message: "Restore target must not be empty."}
        end
        if not is_text(rs_path) then
            give back {ok: no, state: empty_state(rs_target), restored: no, seq: 0, records: 0, keys: 0, message: "Backup path must be text."}
        end
        if trim(rs_path) is "" then
            give back {ok: no, state: empty_state(rs_target), restored: no, seq: 0, records: 0, keys: 0, message: "Backup path must not be empty."}
        end
        if paths_alias(rs_path, rs_target) or paths_alias(rs_path, rs_target + ".tmp") or paths_alias(rs_path, rs_target + ".compact") or paths_alias(rs_target, rs_path + ".tmp") or paths_alias(rs_target, rs_path + ".compact") then
            give back {ok: no, state: empty_state(rs_target), restored: no, seq: 0, records: 0, keys: 0, message: "Restore target must differ from the backup path."}
        end
        if not reject_symlink_target(rs_target) then
            give back {ok: no, state: empty_state(rs_target), restored: no, seq: 0, records: 0, keys: 0, message: "Cannot restore backup: refusing to replace symlink " + rs_target}
        end
        set rs_read to read_backup(rs_path)
        if rs_read.ok is no then
            give back {ok: no, state: empty_state(rs_target), restored: no, seq: 0, records: 0, keys: 0, message: rs_read.message}
        end
        set rs_temp to unique_temp_path(rs_target, "restore")
        if rs_temp is "" then
            give back {ok: no, state: empty_state(rs_target), restored: no, seq: 0, records: 0, keys: 0, message: "Cannot restore backup: cannot choose temporary path."}
        end
        set rs_rewritten to rewrite_wal(rs_temp, rs_read.lines)
        if rs_rewritten.ok is no then
            remove_file_quiet(rs_temp)
            give back {ok: no, state: empty_state(rs_target), restored: no, seq: 0, records: 0, keys: 0, message: "Cannot restore backup: " + rs_rewritten.message}
        end
        set rs_opened to open_store(rs_temp)
        if rs_opened.ok is no then
            remove_file_quiet(rs_temp)
            give back {ok: no, state: empty_state(rs_target), restored: no, seq: 0, records: 0, keys: 0, message: "Cannot open restored store: " + rs_opened.message}
        end
        set rs_content to ""
        try
            set rs_content to files.read(rs_temp)
        catch error of Error rs_read_problem
            remove_file_quiet(rs_temp)
            give back {ok: no, state: empty_state(rs_target), restored: no, seq: 0, records: 0, keys: 0, message: "Cannot restore backup: " + rs_read_problem.message}
        end
        remove_file_quiet(rs_temp)
        set rs_committed to write_atomic_file(rs_target, rs_content, "restore")
        if rs_committed.ok is no then
            give back {ok: no, state: empty_state(rs_target), restored: no, seq: 0, records: 0, keys: 0, message: "Cannot restore backup: " + rs_committed.message}
        end
        set rs_state to {path: rs_target, entries: rs_opened.state.entries, versions: rs_opened.state.versions, history: rs_opened.state.history, next_seq: rs_opened.state.next_seq, records: rs_opened.state.records, repaired: rs_opened.state.repaired, dropped: rs_opened.state.dropped, recovered: rs_opened.state.recovered, epoch: rs_opened.state.epoch}
        give back {ok: yes, state: rs_state, restored: yes, seq: rs_read.header.seq, records: rs_read.header.records, keys: rs_read.header.keys, message: ""}
    end
    to format_entry(fe_entry)
        if not is_record(fe_entry) then
            give back ""
        end
        set fe_key to field_or(fe_entry, "key", nothing)
        set fe_value to field_or(fe_entry, "value", nothing)
        if not is_text(fe_key) or not is_text(fe_value) then
            give back ""
        end
        give back escape_output(fe_key) + " = " + escape_output(fe_value)
    end
    to usage()
        give back "app-kv - embedded ACID key-value store with an append-only WAL\n\nUsage:\n  rb run src/app-kv.rb [--db PATH] [--lock PATH] <command> [options]\n\nGlobal options:\n  --db PATH, -f PATH        Select the store WAL (also --db=PATH, -f=PATH)\n  --lock PATH               Cooperative writer lease (also --lock=PATH)\n  --lock-stale-age SECONDS  Reclaim a heartbeat lease older than SECONDS\n  --no-lock                 Disable the writer lease\n\nCommands:\n  put KEY VALUE...            Store a value (alias: set)\n  append KEY VALUE...         Append text to a value, creating it if needed\n  get KEY                     Print a value\n  getat KEY SEQ               Print a key as of a committed sequence\n  delete KEY                  Delete a key\n  rename OLD NEW              Atomically move a value (alias: move)\n  has KEY                     Print yes or no (alias: exists)\n  keys [PREFIX]               List keys, optionally by prefix\n  list [PREFIX]               List key = value entries\n  scan PREFIX                 List entries under a prefix\n  count [PREFIX]              Print the number of matching keys\n  versions KEY                Show the MVCC versions of a key\n  snapshot                    Show the current MVCC snapshot\n  stats                       Show store statistics (alias: info)\n  check                       Validate the WAL without repairing it\n  compact                     Rewrite the WAL with only live keys\n  recover                     Open the store and report recovery\n  backup PATH                 Write a consistent online backup\n  backup-info PATH            Validate and describe a backup\n  restore PATH                Restore a backup into the configured store\n  lock-info [PATH]            Show the cooperative writer lease state\n  version                     Print the app-kv version\n  txn [--put KEY VALUE]... [--delete KEY]...\n                              Commit a batch atomically\n  help                        Show this help\n\nThe default store is .app-kv.wal. Every mutation is appended to the WAL\nbefore it is applied in memory, and every record carries a SHA-256 checksum.\nTorn or corrupt tails are dropped and repaired on open. BOM and CRLF line\nendings are normalized while replaying. MVCC snapshots read a consistent\ncommitted view, and backups are validated by a manifest checksum."
    end
    to command_error(ce_message)
        give back {ok: no, output: "", message: ce_message, changed: no}
    end
    to command_success(csu_output, csu_changed)
        give back {ok: yes, output: csu_output, message: "", changed: csu_changed}
    end
    to finalize_locked_result(flr_command, flr_release)
        if not is_record(flr_command) then
            give back flr_command
        end
        if field_or(flr_command, "ok", no) is not yes then
            give back flr_command
        end
        if is_record(flr_release) and field_or(flr_release, "ok", no) is yes then
            give back flr_command
        end
        set flr_detail to ""
        if is_record(flr_release) then
            set flr_detail to to_text(field_or(flr_release, "message", ""))
        end
        set flr_warning to "Command succeeded, but the writer lease could not be released"
        if flr_detail is not "" then
            set flr_warning to flr_warning + ": " + flr_detail
        end
        give back {ok: yes, output: field_or(flr_command, "output", ""), message: flr_warning, changed: field_or(flr_command, "changed", no)}
    end
    to command_exit_code(cec_result)
        if is_record(cec_result) and field_or(cec_result, "ok", no) is yes then
            give back 0
        end
        give back 1
    end
    to parse_txn_args(pt_arguments)
        set pt_ops to []
        set pt_index to 0
        if not is_list(pt_arguments) then
            give back {ok: no, ops: [], message: "Transaction arguments must be a list."}
        end
        while pt_index < length(pt_arguments)
            set pt_token to pt_arguments[pt_index]
            if not is_text(pt_token) then
                give back {ok: no, ops: [], message: "Unknown transaction option: " + to_text(pt_token)}
            end
            if pt_token is "--put" then
                if pt_index + 2 >= length(pt_arguments) then
                    give back {ok: no, ops: [], message: "--put needs a key and a value."}
                end
                if not is_key(pt_arguments[pt_index + 1]) or not is_text(pt_arguments[pt_index + 2]) then
                    give back {ok: no, ops: [], message: "--put needs a non-empty key and a text value."}
                end
                set pt_ops to push(pt_ops, {op: OP_PUT, key: pt_arguments[pt_index + 1], value: pt_arguments[pt_index + 2]})
                set pt_index to pt_index + 3
            else if pt_token is "--delete" then
                if pt_index + 1 >= length(pt_arguments) then
                    give back {ok: no, ops: [], message: "--delete needs a key."}
                end
                if not is_key(pt_arguments[pt_index + 1]) then
                    give back {ok: no, ops: [], message: "--delete needs a non-empty key."}
                end
                set pt_ops to push(pt_ops, {op: OP_DELETE, key: pt_arguments[pt_index + 1]})
                set pt_index to pt_index + 2
            else
                give back {ok: no, ops: [], message: "Unknown transaction option: " + pt_token}
            end
        end
        give back {ok: yes, ops: pt_ops, message: ""}
    end
    to validate_command_arguments(vc_command, vc_rest)
        if not is_text(vc_command) then
            give back {ok: no, message: "Unknown command '" + to_text(vc_command) + "'. Try 'help'."}
        end
        if not is_list(vc_rest) then
            give back {ok: no, message: "Command arguments must be a list."}
        end
        if not list_contains(["put", "set", "append", "get", "delete", "del", "remove", "rename", "move", "has", "exists", "keys", "list", "scan", "count", "stats", "info", "recover", "compact", "txn", "transaction", "getat", "get-at", "versions", "snapshot", "backup"], vc_command) then
            give back {ok: no, message: "Unknown command '" + vc_command + "'. Try 'help'."}
        end
        if vc_command is "put" or vc_command is "set" then
            if length(vc_rest) < 2 then
                give back {ok: no, message: "put needs a key and a value."}
            end
        end
        if vc_command is "append" then
            if length(vc_rest) < 2 then
                give back {ok: no, message: "append needs a key and a value."}
            end
        end
        if vc_command is "rename" or vc_command is "move" then
            if length(vc_rest) < 2 then
                give back {ok: no, message: "rename needs an old key and a new key."}
            end
        end
        if vc_command is "get" then
            if length(vc_rest) < 1 then
                give back {ok: no, message: "get needs a key."}
            end
        end
        if vc_command is "delete" or vc_command is "del" or vc_command is "remove" then
            if length(vc_rest) < 1 then
                give back {ok: no, message: "delete needs a key."}
            end
        end
        if vc_command is "has" or vc_command is "exists" then
            if length(vc_rest) < 1 then
                give back {ok: no, message: "has needs a key."}
            end
        end
        if vc_command is "scan" then
            if length(vc_rest) < 1 then
                give back {ok: no, message: "scan needs a prefix."}
            end
        end
        if vc_command is "txn" or vc_command is "transaction" then
            set vc_parsed to parse_txn_args(vc_rest)
            if vc_parsed.ok is no then
                give back {ok: no, message: vc_parsed.message}
            end
        end
        if vc_command is "getat" or vc_command is "get-at" then
            if length(vc_rest) < 2 then
                give back {ok: no, message: "getat needs a key and a sequence."}
            end
            try
                set vc_seq to to_number(vc_rest[1])
            catch error
                give back {ok: no, message: "Sequence must be a number."}
            end
            if floor(vc_seq) is not vc_seq then
                give back {ok: no, message: "Sequence must be a whole number."}
            end
        end
        if vc_command is "versions" then
            if length(vc_rest) < 1 then
                give back {ok: no, message: "versions needs a key."}
            end
        end
        if vc_command is "backup" then
            if length(vc_rest) < 1 then
                give back {ok: no, message: "backup needs a path."}
            end
        end
        give back {ok: yes, message: ""}
    end
    to run_command(rc_path, rc_arguments)
        if not is_list(rc_arguments) then
            give back command_error("Arguments must be a list.")
        end
        if length(rc_arguments) is 0 then
            give back command_error("No command. Try 'help'.")
        end
        if not is_text(rc_arguments[0]) then
            give back command_error("Command must be text.")
        end
        set rc_command to lowercase(rc_arguments[0])
        set rc_rest to skip(rc_arguments, 1)
        if rc_command is "help" or rc_command is "--help" or rc_command is "-h" then
            give back command_success(usage(), no)
        end
        if rc_command is "version" or rc_command is "--version" or rc_command is "-v" then
            give back command_success(version(), no)
        end
        if rc_command is "check" or rc_command is "verify" then
            set rc_check to check_store(rc_path)
            if rc_check.ok is no then
                give back command_error(rc_check.message)
            end
            set rc_lines to ["path: " + rc_check.path, "exists: " + to_text(rc_check.exists), "records: " + to_text(rc_check.records), "keys: " + to_text(rc_check.keys), "next_seq: " + to_text(rc_check.next_seq), "epoch: " + to_text(rc_check.epoch), "dropped: " + to_text(rc_check.dropped), "bytes: " + to_text(rc_check.bytes), "terminated: " + to_text(rc_check.terminated), "normalized: " + to_text(rc_check.normalized), "needs_repair: " + to_text(rc_check.needs_repair)]
            give back command_success(join(rc_lines, "\n"), rc_check.needs_repair)
        end
        if rc_command is "lock-info" or rc_command is "lock" then
            set rc_lock_path to default_lock_path(rc_path)
            if length(rc_rest) > 0 then
                set rc_lock_path to rc_rest[0]
            end
            set rc_lock_state to lock_status(rc_lock_path, "/proc")
            if rc_lock_state.ok is no then
                give back command_error(rc_lock_state.message)
            end
            set rc_lines to ["path: " + rc_lock_state.path, "locked: " + to_text(rc_lock_state.locked), "stale: " + to_text(rc_lock_state.stale)]
            if rc_lock_state.owner is not nothing then
                set rc_lines to push(rc_lines, "pid: " + to_text(field_or(rc_lock_state.owner, "pid", 0)))
                set rc_lines to push(rc_lines, "session: " + to_text(field_or(rc_lock_state.owner, "session", "")))
            end
            give back command_success(join(rc_lines, "\n"), no)
        end
        if rc_command is "backup-info" or rc_command is "inspect-backup" then
            if length(rc_rest) < 1 then
                give back command_error("backup-info needs a path.")
            end
            set rc_info to backup_info(rc_rest[0])
            if rc_info.ok is no then
                give back command_error(rc_info.message)
            end
            set rc_lines to ["path: " + rc_info.path, "seq: " + to_text(rc_info.seq), "records: " + to_text(rc_info.records), "keys: " + to_text(rc_info.keys), "created: " + to_text(rc_info.created), "checksum: " + rc_info.checksum]
            give back command_success(join(rc_lines, "\n"), no)
        end
        if rc_command is "restore" then
            if length(rc_rest) < 1 then
                give back command_error("restore needs a path.")
            end
            if length(rc_rest) > 1 then
                give back command_error("restore accepts exactly one path.")
            end
            set rc_result to restore(rc_rest[0], rc_path)
            if rc_result.ok is no then
                give back command_error(rc_result.message)
            end
            give back command_success("Restored " + to_text(rc_result.records) + " records into " + rc_path + ".", yes)
        end
        set rc_valid to validate_command_arguments(rc_command, rc_rest)
        if rc_valid.ok is no then
            give back command_error(rc_valid.message)
        end
        set rc_readonly to no
        if list_contains(["get", "has", "exists", "count", "keys", "scan", "list", "stats", "info", "versions", "snapshot", "getat", "get-at"], rc_command) then
            set rc_readonly to yes
        end
        set rc_opened to nothing
        if rc_readonly is yes then
            set rc_opened to open_store_readonly(rc_path)
        else
            set rc_opened to open_store(rc_path)
        end
        if rc_opened.ok is no then
            give back command_error(rc_opened.message)
        end
        set rc_state to rc_opened.state
        if rc_command is "put" or rc_command is "set" then
            if length(rc_rest) < 2 then
                give back command_error("put needs a key and a value.")
            end
            set rc_key to rc_rest[0]
            set rc_value to join(skip(rc_rest, 1), " ")
            set rc_result to put(rc_state, rc_key, rc_value)
            if rc_result.ok is no then
                give back command_error(rc_result.message)
            end
            give back command_success("Stored " + rc_key + ".", yes)
        end
        if rc_command is "append" then
            if length(rc_rest) < 2 then
                give back command_error("append needs a key and a value.")
            end
            set rc_key to rc_rest[0]
            set rc_value to join(skip(rc_rest, 1), " ")
            set rc_result to append_value(rc_state, rc_key, rc_value)
            if rc_result.ok is no then
                give back command_error(rc_result.message)
            end
            give back command_success("Appended to " + rc_key + ".", yes)
        end
        if rc_command is "rename" or rc_command is "move" then
            if length(rc_rest) < 2 then
                give back command_error("rename needs an old key and a new key.")
            end
            set rc_result to rename_key(rc_state, rc_rest[0], rc_rest[1])
            if rc_result.ok is no then
                give back command_error(rc_result.message)
            end
            give back command_success("Renamed " + rc_rest[0] + " to " + rc_rest[1] + ".", yes)
        end
        if rc_command is "get" then
            if length(rc_rest) < 1 then
                give back command_error("get needs a key.")
            end
            set rc_result to get(rc_state, rc_rest[0])
            if rc_result.ok is no then
                give back command_error(rc_result.message)
            end
            if rc_result.found is no then
                give back command_error("Key not found: " + rc_rest[0] + ".")
            end
            give back command_success(rc_result.value, no)
        end
        if rc_command is "delete" or rc_command is "del" or rc_command is "remove" then
            if length(rc_rest) < 1 then
                give back command_error("delete needs a key.")
            end
            set rc_result to delete(rc_state, rc_rest[0])
            if rc_result.ok is no then
                give back command_error(rc_result.message)
            end
            if rc_result.existed is no then
                give back command_success("Key not found: " + rc_rest[0] + ".", no)
            end
            give back command_success("Deleted " + rc_rest[0] + ".", yes)
        end
        if rc_command is "has" or rc_command is "exists" then
            if length(rc_rest) < 1 then
                give back command_error("has needs a key.")
            end
            give back command_success(to_text(key_exists(rc_state, rc_rest[0])), no)
        end
        if rc_command is "count" then
            set rc_prefix to ""
            if length(rc_rest) > 0 then
                set rc_prefix to rc_rest[0]
            end
            give back command_success(to_text(length(scan(rc_state, rc_prefix))), no)
        end
        if rc_command is "keys" then
            set rc_prefix to ""
            if length(rc_rest) > 0 then
                set rc_prefix to rc_rest[0]
            end
            set rc_found to scan(rc_state, rc_prefix)
            if length(rc_found) is 0 then
                give back command_success("No keys.", no)
            end
            set rc_names to []
            for each rc_entry in rc_found
                set rc_names to push(rc_names, escape_output(rc_entry.key))
            end
            give back command_success(join(rc_names, "\n"), no)
        end
        if rc_command is "scan" then
            if length(rc_rest) < 1 then
                give back command_error("scan needs a prefix.")
            end
            set rc_found to scan(rc_state, rc_rest[0])
            if length(rc_found) is 0 then
                give back command_success("No entries.", no)
            end
            set rc_lines to []
            for each rc_entry in rc_found
                set rc_lines to push(rc_lines, format_entry(rc_entry))
            end
            give back command_success(join(rc_lines, "\n"), no)
        end
        if rc_command is "list" then
            set rc_prefix to ""
            if length(rc_rest) > 0 then
                set rc_prefix to rc_rest[0]
            end
            set rc_found to scan(rc_state, rc_prefix)
            if length(rc_found) is 0 then
                give back command_success("No entries.", no)
            end
            set rc_lines to []
            for each rc_entry in rc_found
                set rc_lines to push(rc_lines, format_entry(rc_entry))
            end
            give back command_success(join(rc_lines, "\n"), no)
        end
        if rc_command is "stats" or rc_command is "info" then
            set rc_summary to stats(rc_state)
            set rc_lines to ["keys: " + to_text(rc_summary.keys), "records: " + to_text(rc_summary.records), "next_seq: " + to_text(rc_summary.next_seq), "epoch: " + to_text(rc_summary.epoch), "bytes: " + to_text(rc_summary.bytes), "repaired: " + to_text(rc_summary.repaired), "dropped: " + to_text(rc_summary.dropped), "recovered: " + to_text(rc_summary.recovered)]
            give back command_success(join(rc_lines, "\n"), no)
        end
        if rc_command is "recover" then
            set rc_lines to ["records: " + to_text(rc_opened.records), "repaired: " + to_text(rc_opened.repaired), "dropped: " + to_text(rc_opened.dropped)]
            give back command_success(join(rc_lines, "\n"), rc_opened.repaired)
        end
        if rc_command is "compact" then
            set rc_result to compact(rc_state)
            if rc_result.ok is no then
                give back command_error(rc_result.message)
            end
            give back command_success("Compacted " + to_text(rc_result.before_records) + " records to " + to_text(rc_result.after_records) + ".", yes)
        end
        if rc_command is "txn" or rc_command is "transaction" then
            set rc_parsed to parse_txn_args(rc_rest)
            if rc_parsed.ok is no then
                give back command_error(rc_parsed.message)
            end
            set rc_tx_result to begin_transaction(rc_state)
            if rc_tx_result.ok is no then
                give back command_error(rc_tx_result.message)
            end
            set rc_tx to rc_tx_result.tx
            for each rc_op in rc_parsed.ops
                if rc_op.op is OP_PUT then
                    set rc_added to tx_put(rc_tx, rc_op.key, rc_op.value)
                else
                    set rc_added to tx_delete(rc_tx, rc_op.key)
                end
                if rc_added.ok is no then
                    give back command_error(rc_added.message)
                end
                set rc_tx to rc_added.tx
            end
            set rc_committed to commit(rc_tx)
            if rc_committed.ok is no then
                give back command_error(rc_committed.message)
            end
            give back command_success("Committed " + to_text(rc_committed.applied) + " operation(s).", rc_committed.applied > 0)
        end
        if rc_command is "getat" or rc_command is "get-at" then
            if length(rc_rest) < 2 then
                give back command_error("getat needs a key and a sequence.")
            end
            set rc_seq to 0
            try
                set rc_seq to to_number(rc_rest[1])
            catch error of Error rc_seq_problem
                give back command_error("Sequence must be a number.")
            end
            set rc_snap_result to snapshot_at(rc_state, rc_seq)
            if rc_snap_result.ok is no then
                give back command_error(rc_snap_result.message)
            end
            set rc_result to snapshot_get(rc_snap_result.snapshot, rc_rest[0])
            if rc_result.ok is no then
                give back command_error(rc_result.message)
            end
            if rc_result.found is no then
                give back command_error("Key not found at sequence " + to_text(rc_snap_result.snapshot.seq) + ": " + rc_rest[0] + ".")
            end
            give back command_success(rc_result.value, no)
        end
        if rc_command is "versions" then
            if length(rc_rest) < 1 then
                give back command_error("versions needs a key.")
            end
            set rc_versions to version_list(rc_state, rc_rest[0])
            if length(rc_versions) is 0 then
                give back command_success("No versions.", no)
            end
            set rc_lines to []
            for each rc_version in rc_versions
                if rc_version.op is OP_PUT then
                    set rc_lines to push(rc_lines, to_text(rc_version.seq) + " " + rc_version.op + " " + escape_output(rc_version.value))
                else
                    set rc_lines to push(rc_lines, to_text(rc_version.seq) + " " + rc_version.op)
                end
            end
            give back command_success(join(rc_lines, "\n"), no)
        end
        if rc_command is "snapshot" then
            set rc_snap_result to snapshot(rc_state)
            if rc_snap_result.ok is no then
                give back command_error(rc_snap_result.message)
            end
            set rc_snap to rc_snap_result.snapshot
            set rc_lines to ["seq: " + to_text(rc_snap.seq), "epoch: " + to_text(rc_snap.epoch), "keys: " + to_text(length(rc_snap.entries.entries))]
            give back command_success(join(rc_lines, "\n"), no)
        end
        if rc_command is "backup" then
            if length(rc_rest) < 1 then
                give back command_error("backup needs a path.")
            end
            set rc_result to backup(rc_state, rc_rest[0])
            if rc_result.ok is no then
                give back command_error(rc_result.message)
            end
            give back command_success("Backed up " + to_text(rc_result.records) + " records to " + rc_result.backup_path + ".", no)
        end
        give back command_error("Unknown command '" + rc_command + "'. Try 'help'.")
    end
    to parse_lock_age(pla_text)
        set pla_age to 0
        try
            set pla_age to to_number(pla_text)
        catch error of Error pla_problem
            give back {ok: no, value: 0, message: "Lock stale age must be a whole non-negative number."}
        end
        if not is_whole_number(pla_age) then
            give back {ok: no, value: 0, message: "Lock stale age must be a whole non-negative number."}
        end
        if pla_age < 0 then
            give back {ok: no, value: 0, message: "Lock stale age must be a whole non-negative number."}
        end
        give back {ok: yes, value: pla_age, message: ""}
    end
    to parse_store_args(psa_arguments)
        set psa_path to default_path()
        set psa_lock to nothing
        set psa_lock_age to 0
        set psa_index to 0
        if not is_list(psa_arguments) then
            give back {ok: no, path: psa_path, args: [], lock: psa_lock, lock_stale_age: psa_lock_age, message: "Arguments must be a list."}
        end
        while psa_index < length(psa_arguments)
            set psa_token to psa_arguments[psa_index]
            if not is_text(psa_token) then
                give back {ok: no, path: psa_path, args: skip(psa_arguments, psa_index), lock: psa_lock, lock_stale_age: psa_lock_age, message: "Arguments must be text."}
            end
            if psa_token is "--db" or psa_token is "-f" then
                if psa_index + 1 >= length(psa_arguments) then
                    give back {ok: no, path: psa_path, args: skip(psa_arguments, psa_index), lock: psa_lock, lock_stale_age: psa_lock_age, message: "--db needs a path."}
                end
                set psa_path to psa_arguments[psa_index + 1]
                if not is_text(psa_path) then
                    give back {ok: no, path: psa_path, args: skip(psa_arguments, psa_index), lock: psa_lock, lock_stale_age: psa_lock_age, message: "--db needs a path."}
                end
                if trim(psa_path) is "" then
                    give back {ok: no, path: psa_path, args: skip(psa_arguments, psa_index), lock: psa_lock, lock_stale_age: psa_lock_age, message: "--db needs a path."}
                end
                set psa_index to psa_index + 2
            else if starts_with(psa_token, "--db=") then
                set psa_path to text.slice(psa_token, length("--db="), length(psa_token) - length("--db="))
                if trim(psa_path) is "" then
                    give back {ok: no, path: psa_path, args: skip(psa_arguments, psa_index), lock: psa_lock, lock_stale_age: psa_lock_age, message: "--db needs a path."}
                end
                set psa_index to psa_index + 1
            else if starts_with(psa_token, "-f=") then
                set psa_path to text.slice(psa_token, length("-f="), length(psa_token) - length("-f="))
                if trim(psa_path) is "" then
                    give back {ok: no, path: psa_path, args: skip(psa_arguments, psa_index), lock: psa_lock, lock_stale_age: psa_lock_age, message: "--db needs a path."}
                end
                set psa_index to psa_index + 1
            else if psa_token is "--lock" then
                if psa_index + 1 >= length(psa_arguments) then
                    give back {ok: no, path: psa_path, args: skip(psa_arguments, psa_index), lock: psa_lock, lock_stale_age: psa_lock_age, message: "--lock needs a path."}
                end
                set psa_lock to psa_arguments[psa_index + 1]
                if not is_text(psa_lock) then
                    give back {ok: no, path: psa_path, args: skip(psa_arguments, psa_index), lock: psa_lock, lock_stale_age: psa_lock_age, message: "--lock needs a path."}
                end
                if trim(psa_lock) is "" then
                    give back {ok: no, path: psa_path, args: skip(psa_arguments, psa_index), lock: psa_lock, lock_stale_age: psa_lock_age, message: "--lock needs a path."}
                end
                set psa_index to psa_index + 2
            else if starts_with(psa_token, "--lock=") then
                set psa_lock to text.slice(psa_token, length("--lock="), length(psa_token) - length("--lock="))
                if trim(psa_lock) is "" then
                    give back {ok: no, path: psa_path, args: skip(psa_arguments, psa_index), lock: psa_lock, lock_stale_age: psa_lock_age, message: "--lock needs a path."}
                end
                set psa_index to psa_index + 1
            else if psa_token is "--lock-stale-age" then
                if psa_index + 1 >= length(psa_arguments) then
                    give back {ok: no, path: psa_path, args: skip(psa_arguments, psa_index), lock: psa_lock, lock_stale_age: psa_lock_age, message: "--lock-stale-age needs a value."}
                end
                set psa_parsed_age to parse_lock_age(psa_arguments[psa_index + 1])
                if psa_parsed_age.ok is no then
                    give back {ok: no, path: psa_path, args: skip(psa_arguments, psa_index), lock: psa_lock, lock_stale_age: psa_lock_age, message: psa_parsed_age.message}
                end
                set psa_lock_age to psa_parsed_age.value
                set psa_index to psa_index + 2
            else if starts_with(psa_token, "--lock-stale-age=") then
                set psa_parsed_age to parse_lock_age(text.slice(psa_token, length("--lock-stale-age="), length(psa_token) - length("--lock-stale-age=")))
                if psa_parsed_age.ok is no then
                    give back {ok: no, path: psa_path, args: skip(psa_arguments, psa_index), lock: psa_lock, lock_stale_age: psa_lock_age, message: psa_parsed_age.message}
                end
                set psa_lock_age to psa_parsed_age.value
                set psa_index to psa_index + 1
            else if psa_token is "--no-lock" then
                set psa_lock to nothing
                set psa_index to psa_index + 1
            else
                give back {ok: yes, path: psa_path, args: skip(psa_arguments, psa_index), lock: psa_lock, lock_stale_age: psa_lock_age, message: ""}
            end
        end
        give back {ok: yes, path: psa_path, args: [], lock: psa_lock, lock_stale_age: psa_lock_age, message: ""}
    end
    to run_command_locked(rcl_path, rcl_arguments, rcl_lock, rcl_stale_age)
        if not is_list(rcl_arguments) then
            give back command_error("Arguments must be a list.")
        end
        if rcl_lock is nothing then
            give back run_command(rcl_path, rcl_arguments)
        end
        if not is_text(rcl_lock) then
            give back command_error("Lock path must be text.")
        end
        if trim(rcl_lock) is "" then
            give back command_error("Lock path must not be empty.")
        end
        if paths_alias(rcl_lock, rcl_path) then
            give back command_error("Lock path must differ from the store path.")
        end
        if length(rcl_arguments) > 0 then
            set rcl_command to lowercase(rcl_arguments[0])
            if rcl_command is "help" or rcl_command is "--help" or rcl_command is "-h" or rcl_command is "version" or rcl_command is "--version" or rcl_command is "-v" or rcl_command is "check" or rcl_command is "verify" or rcl_command is "lock-info" or rcl_command is "lock" or rcl_command is "backup-info" or rcl_command is "inspect-backup" then
                give back run_command(rcl_path, rcl_arguments)
            end
        end
        set rcl_pid to current_pid("/proc")
        if rcl_pid <= 0 then
            give back command_error("Cannot determine the process id for the writer lease.")
        end
        set rcl_session to new_session(rcl_pid)
        set rcl_acquired to acquire_lock_aged(rcl_lock, rcl_pid, rcl_session, "/proc", rcl_stale_age)
        if rcl_acquired.ok is no or rcl_acquired.acquired is no then
            give back command_error(rcl_acquired.message)
        end
        set rcl_result to run_command(rcl_path, rcl_arguments)
        set rcl_released to release_lock_session(rcl_lock, rcl_pid, rcl_session)
        give back finalize_locked_result(rcl_result, rcl_released)
    end
    to main_result(mn_arguments)
        set mn_parsed to parse_store_args(mn_arguments)
        if mn_parsed.ok is no then
            console.error("Error: " + mn_parsed.message)
            give back {ok: no, exit_code: 1, output: "", message: mn_parsed.message, result: nothing}
        end
        set mn_result to run_command_locked(mn_parsed.path, mn_parsed.args, mn_parsed.lock, mn_parsed.lock_stale_age)
        if mn_result.ok is yes then
            if mn_result.output is not "" then
                say mn_result.output
            end
            give back {ok: yes, exit_code: 0, output: mn_result.output, message: "", result: mn_result}
        end
        console.error("Error: " + mn_result.message)
        give back {ok: no, exit_code: 1, output: mn_result.output, message: mn_result.message, result: mn_result}
    end
    to main(mn_arguments)
        set mn_outcome to main_result(mn_arguments)
        give back nothing
    end
    export all
end
set app_kv_cli_result to AppKv.main_result(sys.argv())
if app_kv_cli_result.ok is not yes then
    sys.exit(app_kv_cli_result.exit_code)
end
