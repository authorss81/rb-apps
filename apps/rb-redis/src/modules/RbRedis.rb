module RbRedis
    constant SERVER_NAME to "rb-redis"
    constant SERVER_VERSION to "0.2.0"
    constant CRLF to "\r\n"
    constant MAX_ARGUMENTS to 1024
    constant DEFAULT_MAX_INPUT to 1048576
    constant DEFAULT_MAX_AGGREGATE_INPUT to 67108864
    constant DEFAULT_MAX_CLIENTS to 10000
    constant DEFAULT_IDLE_TIMEOUT to 300
    constant DEFAULT_MAX_OUTPUT to 67108864
    constant MAX_STRING_SIZE to 536870912
    constant DEFAULT_MAX_VALUE_SIZE to 1048576
    constant DEFAULT_MAX_COMMANDS to 256
    constant MAX_INLINE_LENGTH to 1048576
    constant DEFAULT_MAX_KEYS to 10000
    constant DEFAULT_MAX_STORE_BYTES to 67108864
    constant DEFAULT_MAX_QUEUED to 256
    constant DEFAULT_MAX_WATCH_KEYS to 1024
    constant MAX_ARRAY_ITEMS to 10000
    constant DEFAULT_MAX_AOF_BYTES to 67108864
    constant MAX_SECRET_BYTES to 4096
    constant MAX_GLOB_BYTES to 1048576
    constant MAX_GLOB_STEPS to 200000
    constant MAX_GLOB_BRACKET_CHARS to 4096
    constant MAX_DIGEST_HEX_LENGTH to 64
    constant INT64_MAX_DIGITS to "9223372036854775807"
    constant INT64_MIN_MAG to "9223372036854775808"
    constant MAX_SAFE_INTEGER_DIGITS to "9007199254740991"
    constant MAX_SNAPSHOT_BYTES to 4194304
    constant MAX_SNAPSHOT_ENTRIES to 10000
    constant MAX_VERSION_ENTRIES to 10000
    constant MAX_VERSION_BYTES to 4194304
    constant MAX_QUEUE_BYTES to 1048576
    constant SNAPSHOT_FORMAT to "rb-redis-snapshot"
    constant SNAPSHOT_VERSION to 1
    constant BACKUP_SUFFIX to ".bak"
    constant TEMP_SUFFIX to ".tmp"
    constant SNAPSHOT_HMAC_DOMAIN to "rb-redis-snapshot-v1:hmac-sha256-v1:"
    constant SNAPSHOT_KEYED_DOMAIN to "rb-redis-snapshot-v1:keyed-sha256-v1:"
    constant MAX_JSON_DEPTH to 32
    constant MAX_JSON_KEYS to 40000
    constant MAX_SYNC_BACKGROUND_ENTRIES to 250000
    constant MAX_CLIENT_METADATA_BYTES to 4096
    constant MAX_WATCH_KEY_BYTES to 4096
    constant MAX_WATCH_BYTES to 1048576
    constant REDACTED_SECRET to "******"
    constant BINARY_UNSUPPORTED_MESSAGE to "binary payloads are not supported: rb-redis stores UTF-8 text only (REDIS-004)"
    to char_code(chc_value)
        if not is_text(chc_value) then
            give back -1
        end
        if length(chc_value) is 0 then
            give back -1
        end
        set chc_bytes to bytes_from_text(chc_value)
        give back chc_bytes[0]
    end
    to utf8_char_ord(uoc_value)
        if not is_text(uoc_value) then
            give back nothing
        end
        if length(uoc_value) is not 1 then
            give back nothing
        end
        set uoc_bytes to []
        try
            set uoc_bytes to bytes_from_text(uoc_value)
        catch error
            give back nothing
        end
        set uoc_len to length(uoc_bytes)
        if uoc_len < 1 or uoc_len > 4 then
            give back nothing
        end
        set uoc_b0 to uoc_bytes[0]
        if uoc_len is 1 then
            if uoc_b0 >= 128 then
                give back nothing
            end
            give back uoc_b0
        end
        set uoc_ord to 0
        set uoc_min to 0
        if uoc_len is 2 then
            if uoc_b0 < 194 or uoc_b0 > 223 then
                give back nothing
            end
            set uoc_ord to uoc_b0 - 192
            set uoc_min to 128
        else if uoc_len is 3 then
            if uoc_b0 < 224 or uoc_b0 > 239 then
                give back nothing
            end
            set uoc_ord to uoc_b0 - 224
            set uoc_min to 2048
        else
            if uoc_b0 < 240 or uoc_b0 > 244 then
                give back nothing
            end
            set uoc_ord to uoc_b0 - 240
            set uoc_min to 65536
        end
        set uoc_i to 1
        while uoc_i < uoc_len
            set uoc_b to uoc_bytes[uoc_i]
            if uoc_b < 128 or uoc_b > 191 then
                give back nothing
            end
            set uoc_ord to uoc_ord * 64 + (uoc_b - 128)
            set uoc_i to uoc_i + 1
        end
        if uoc_ord < uoc_min then
            give back nothing
        end
        if uoc_ord >= 55296 and uoc_ord <= 57343 then
            give back nothing
        end
        if uoc_ord > 1114111 then
            give back nothing
        end
        give back uoc_ord
    end
    to codepoint_at(cpa_value, cpa_index)
        if not is_text(cpa_value) then
            give back nothing
        end
        if cpa_index < 0 or cpa_index >= length(cpa_value) then
            give back nothing
        end
        give back utf8_char_ord(char_at(cpa_value, cpa_index))
    end
    to slice_safe(ssl_value, ssl_start, ssl_count)
        if not is_text(ssl_value) then
            give back ""
        end
        set ssl_start_ok to ssl_start
        if ssl_start_ok < 0 then
            set ssl_start_ok to 0
        end
        if ssl_start_ok > length(ssl_value) then
            set ssl_start_ok to length(ssl_value)
        end
        set ssl_count_ok to ssl_count
        if ssl_count_ok < 0 then
            set ssl_count_ok to 0
        end
        set ssl_stop to ssl_start_ok + ssl_count_ok
        if ssl_stop > length(ssl_value) then
            set ssl_stop to length(ssl_value)
        end
        if ssl_stop < ssl_start_ok then
            set ssl_stop to ssl_start_ok
        end
        give back text.slice(ssl_value, ssl_start_ok, ssl_stop - ssl_start_ok)
    end
    to char_at(cat_value, cat_index)
        if not is_text(cat_value) then
            give back ""
        end
        if cat_index < 0 or cat_index >= length(cat_value) then
            give back ""
        end
        give back text.slice(cat_value, cat_index, 1)
    end
    to byte_length(byl_value)
        if not is_text(byl_value) then
            give back 0
        end
        give back length(bytes_from_text(byl_value))
    end
    to take_bytes(tkb_value, tkb_count)
        if not is_text(tkb_value) then
            give back ""
        end
        set tkb_bytes to bytes_from_text(tkb_value)
        set tkb_size to tkb_count
        if tkb_size < 0 then
            set tkb_size to 0
        end
        if tkb_size > length(tkb_bytes) then
            set tkb_size to length(tkb_bytes)
        end
        give back bytes_text(take(tkb_bytes, tkb_size))
    end
    to take_text_bytes(ttb_value, ttb_limit)
        if not is_text(ttb_value) then
            give back ""
        end
        set ttb_size to ttb_limit
        if ttb_size < 0 then
            set ttb_size to 0
        end
        if byte_length(ttb_value) <= ttb_size then
            give back ttb_value
        end
        set ttb_safe to 0
        set ttb_seen to 0
        set ttb_i to 0
        while ttb_i < length(ttb_value)
            set ttb_seen to ttb_seen + byte_length(char_at(ttb_value, ttb_i))
            if ttb_seen > ttb_size then
                break
            end
            set ttb_safe to ttb_seen
            set ttb_i to ttb_i + 1
        end
        give back take_bytes(ttb_value, ttb_safe)
    end
    to char_index_for_bytes(cib_value, cib_target)
        if not is_text(cib_value) then
            give back 0
        end
        set cib_limit to cib_target
        if cib_limit < 0 then
            set cib_limit to 0
        end
        set cib_seen to 0
        set cib_i to 0
        while cib_i < length(cib_value)
            if cib_seen >= cib_limit then
                break
            end
            set cib_seen to cib_seen + byte_length(char_at(cib_value, cib_i))
            set cib_i to cib_i + 1
        end
        give back cib_i
    end
    to char_index_for_bytes_exact_at(cib_raw, cib_start, cib_target)
        if not is_text(cib_raw) then
            give back {ok: no, index: cib_start, need_more: no}
        end
        set cib_limit to cib_target
        if cib_limit < 0 then
            give back {ok: no, index: cib_start, need_more: no}
        end
        set cib_from to cib_start
        if cib_from < 0 then
            set cib_from to 0
        end
        if cib_from > length(cib_raw) then
            set cib_from to length(cib_raw)
        end
        set cib_seen to 0
        set cib_i to cib_from
        while cib_i < length(cib_raw)
            if cib_seen is cib_limit then
                give back {ok: yes, index: cib_i, need_more: no}
            end
            if cib_seen > cib_limit then
                give back {ok: no, index: cib_i, need_more: no}
            end
            set cib_seen to cib_seen + byte_length(char_at(cib_raw, cib_i))
            set cib_i to cib_i + 1
        end
        if cib_seen is cib_limit then
            give back {ok: yes, index: cib_i, need_more: no}
        end
        // Overshooting the declared byte length splits a UTF-8 character at
        // the end of the buffer. More input can never repair that, so report
        // a hard framing error immediately instead of pinning the connection.
        if cib_seen > cib_limit then
            give back {ok: no, index: cib_i, need_more: no}
        end
        give back {ok: no, index: cib_i, need_more: yes}
    end
    to text_is_utf8(tiu_value)
        if not is_text(tiu_value) then
            give back no
        end
        set tiu_ok to no
        try
            if bytes_text(bytes_from_text(tiu_value)) is tiu_value then
                set tiu_ok to yes
            end
        catch error
            set tiu_ok to no
        end
        give back tiu_ok
    end
    to bytes_text_safe(bts_value)
        if not is_list(bts_value) then
            give back {ok: no, text: "", message: "value is not a byte list"}
        end
        set bts_text to ""
        try
            set bts_text to bytes_text(bts_value)
        catch error of Error bts_problem
            give back {ok: no, text: "", message: "value is not valid UTF-8: " + bts_problem.message}
        end
        give back {ok: yes, text: bts_text, message: ""}
    end
    to path_is_safe_lexical(pth_value)
        if not is_text(pth_value) then
            give back no
        end
        if trim(pth_value) is "" then
            give back no
        end
        if byte_length(pth_value) > 4096 then
            give back no
        end
        if starts_with(pth_value, "/") or starts_with(pth_value, "~") then
            give back no
        end
        if contains(pth_value, "\\") then
            give back no
        end
        set pth_i to 0
        while pth_i < length(pth_value)
            set pth_code to codepoint_at(pth_value, pth_i)
            if pth_code is nothing then
                give back no
            end
            if pth_code < 32 or (pth_code >= 127 and pth_code <= 159) then
                give back no
            end
            if pth_code is 8232 or pth_code is 8233 then
                give back no
            end
            if pth_code >= 8234 and pth_code <= 8238 then
                give back no
            end
            if pth_code >= 8294 and pth_code <= 8297 then
                give back no
            end
            set pth_i to pth_i + 1
        end
        if pth_value is "." or pth_value is ".." then
            give back no
        end
        for each pth_part in split(pth_value, "/")
            if pth_part is "" or pth_part is "." or pth_part is ".." then
                give back no
            end
        end
        give back yes
    end
    to path_is_symlink(pis_path)
        if not is_text(pis_path) then
            give back yes
        end
        if trim(pis_path) is "" then
            give back yes
        end
        set pis_exists to yes
        try
            set pis_exists to files.exists(pis_path)
        catch error of Error pis_exists_error
            give back yes
        end
        try
            set pis_meta to files.lstat(pis_path)
            if is_record(pis_meta) then
                if pis_meta.is_symlink is yes then
                    give back yes
                end
                if is_text(pis_meta.type) then
                    if lowercase(pis_meta.type) is "symlink" or lowercase(pis_meta.type) is "link" then
                        give back yes
                    end
                end
                if is_text(pis_meta.kind) then
                    if lowercase(pis_meta.kind) is "symlink" or lowercase(pis_meta.kind) is "link" then
                        give back yes
                    end
                end
                if is_text(pis_meta.file_type) then
                    if lowercase(pis_meta.file_type) is "symlink" or lowercase(pis_meta.file_type) is "link" then
                        give back yes
                    end
                end
            end
        catch error of Error pis_meta_error
            if contains(lowercase(pis_meta_error.message), "no function") is no then
                if pis_exists is yes then
                    give back yes
                end
            end
        end
        try
            set pis_real to files.realpath(pis_path)
            if is_text(pis_real) and trim(pis_real) is not "" then
                set pis_lexical to to_text(path.resolve(pis_path))
                if pis_real is not pis_lexical then
                    give back yes
                end
            end
        catch error of Error pis_real_error
            if contains(lowercase(pis_real_error.message), "no function") is no then
                if pis_exists is yes then
                    give back yes
                end
            end
        end
        if pis_exists is no then
            set pis_missing_parent to path.parent(pis_path)
            if pis_missing_parent is nothing then
                set pis_missing_parent to "."
            end
            try
                set pis_missing_list to path.list(to_text(pis_missing_parent))
            catch error of Error pis_missing_error
                if starts_with(lowercase(pis_missing_error.message), "failed to list") is yes then
                    if contains(lowercase(pis_missing_error.message), "no such file") is yes then
                        give back no
                    end
                end
                give back yes
            end
            give back no
        end
        try
            set pis_is_dir to files.exists(pis_path + "/")
        catch error of Error pis_dir_error
            give back yes
        end
        if pis_is_dir is no then
            set pis_file_parent to path.parent(pis_path)
            if pis_file_parent is nothing then
                set pis_file_parent to "."
            end
            try
                set pis_file_list to path.list(to_text(pis_file_parent))
            catch error of Error pis_file_probe_error
                give back yes
            end
            give back no
        end
        try
            set pis_name to path.filename(pis_path)
            set pis_parent to path.parent(pis_path)
            if pis_name is nothing then
                give back yes
            end
            if pis_parent is nothing then
                set pis_parent to "."
            end
            set pis_link_names to path.list(pis_path + "/..")
            set pis_real_names to path.list(to_text(pis_parent))
            if join(pis_link_names, "\n") is not join(pis_real_names, "\n") then
                give back yes
            end
            if files.exists(pis_path + "/../" + to_text(pis_name)) is no then
                give back yes
            end
        catch error of Error pis_probe_error
            give back yes
        end
        give back no
    end
    to path_has_symlink_component(phs_path)
        if not is_text(phs_path) then
            give back yes
        end
        set phs_prefix to ""
        if starts_with(phs_path, "/") then
            set phs_prefix to "/"
        end
        for each phs_part in split(phs_path, "/")
            if phs_part is not "" and phs_part is not "." then
                if phs_prefix is "" then
                    set phs_prefix to phs_part
                else if phs_prefix is "/" then
                    set phs_prefix to "/" + phs_part
                else
                    set phs_prefix to phs_prefix + "/" + phs_part
                end
                if path_is_symlink(phs_prefix) is yes then
                    give back yes
                end
            end
        end
        give back no
    end
    to path_canonical_best_effort(pcb_path)
        if not is_text(pcb_path) then
            give back {ok: no, path: "", message: "path must be text"}
        end
        if path_has_symlink_component(pcb_path) is yes then
            give back {ok: no, path: "", message: "path must not traverse symlink components"}
        end
        // Prefer realpath when the leaf exists so canonical containment is
        // checked against the filesystem view. New output files (snapshot,
        // AOF, backup) legitimately do not exist yet, so a missing-leaf
        // realpath error falls back to lexical resolution after every
        // existing prefix has been checked for symlinks above.
        try
            set pcb_paths to path.realpath(pcb_path)
            if is_text(pcb_paths) and pcb_paths is not "" then
                give back {ok: yes, path: pcb_paths, message: ""}
            end
        catch error of Error pcb_paths_error
            set pcb_error_text to lowercase(to_text(pcb_paths_error.message))
            set pcb_is_missing to contains(pcb_error_text, "no such file") is yes or contains(pcb_error_text, "failed to resolve") is yes or contains(pcb_error_text, "not found") is yes
            set pcb_is_unsupported to contains(pcb_error_text, "no function") is yes
            if pcb_is_missing is no and pcb_is_unsupported is no then
                give back {ok: no, path: "", message: "cannot canonicalize path: " + to_text(pcb_paths_error.message)}
            end
        end
        try
            set pcb_resolved to to_text(path.resolve(pcb_path))
            if pcb_resolved is "" then
                give back {ok: no, path: "", message: "cannot resolve path"}
            end
            give back {ok: yes, path: pcb_resolved, message: ""}
        catch error of Error pcb_resolve_problem
            give back {ok: no, path: "", message: "cannot resolve path: " + to_text(pcb_resolve_problem.message)}
        end
    end
    to path_resolve_under(prs_base, prs_path)
        if path_is_safe_lexical(prs_path) is no then
            give back {ok: no, resolved: "", message: "path must be a safe relative path without traversal segments"}
        end
        if path_has_symlink_component(prs_path) is yes then
            give back {ok: no, resolved: "", message: "path must not traverse symlink components"}
        end
        if is_text(prs_base) and trim(prs_base) is not "" then
            if prs_base is not "." then
                if path_is_safe_lexical(prs_base) is no then
                    give back {ok: no, resolved: "", message: "base path must be a safe relative path"}
                end
            end
            if path_has_symlink_component(prs_base) is yes then
                give back {ok: no, resolved: "", message: "base path must not traverse symlink components"}
            end
        end
        set prs_root_text to "."
        if is_text(prs_base) then
            if trim(prs_base) is not "" then
                set prs_root_text to prs_base
            end
        end
        set prs_root to ""
        set prs_target to ""
        try
            set prs_root to to_text(path.resolve(prs_root_text))
            set prs_target to to_text(path.resolve(prs_root_text + "/" + prs_path))
        catch error of Error prs_resolve_problem
            give back {ok: no, resolved: "", message: "cannot resolve path: " + prs_resolve_problem.message}
        end
        set prs_prefix to prs_root + "/"
        if starts_with(prs_target, prs_prefix) is no then
            give back {ok: no, resolved: prs_target, message: "path escapes the configured base directory"}
        end
        set prs_canon_root to path_canonical_best_effort(prs_root_text)
        set prs_canon_target to path_canonical_best_effort(prs_root_text + "/" + prs_path)
        if prs_canon_root.ok is no or prs_canon_target.ok is no then
            set prs_canon_message to prs_canon_root.message + "/" + prs_canon_target.message
            give back {ok: no, resolved: prs_target, message: "cannot verify canonical containment: " + prs_canon_message}
        end
        set prs_canon_prefix to prs_canon_root.path + "/"
        if starts_with(prs_canon_target.path, prs_canon_prefix) is no then
            give back {ok: no, resolved: prs_canon_target.path, message: "path escapes the configured base directory after canonicalization"}
        end
        give back {ok: yes, resolved: prs_target, message: ""}
    end
    to path_is_safe(pth_value)
        if path_is_safe_lexical(pth_value) is no then
            give back no
        end
        set pth_check to path_resolve_under(".", pth_value)
        give back pth_check.ok
    end
    to path_safety_message(pth_value)
        if path_is_safe(pth_value) is yes then
            give back ""
        end
        set pth_safety to path_resolve_under(".", pth_value)
        if pth_safety.ok is no then
            if pth_safety.message is not "" then
                give back pth_safety.message
            end
        end
        give back "path must resolve under the configured base directory"
    end
    to path_target_ok(pto_server, pto_path)
        set pto_base to "."
        if is_record(pto_server) then
            if is_text(pto_server.persistence_base) then
                if trim(pto_server.persistence_base) is not "" then
                    set pto_base to pto_server.persistence_base
                end
            end
        end
        give back path_resolve_under(pto_base, pto_path)
    end
    to path_target_message(ptm_value)
        give back "unsafe persistence path: " + path_safety_message(ptm_value)
    end
    to hex_digit_value(hdv_char)
        set hdv_lower to lowercase(hdv_char)
        set hdv_nibble to hex_nibble(hdv_lower)
        if hdv_nibble is not nothing then
            give back hdv_nibble
        end
        if hdv_lower is "a" then
            give back 10
        end
        if hdv_lower is "b" then
            give back 11
        end
        if hdv_lower is "c" then
            give back 12
        end
        if hdv_lower is "d" then
            give back 13
        end
        if hdv_lower is "e" then
            give back 14
        end
        if hdv_lower is "f" then
            give back 15
        end
        give back nothing
    end
    to hex_nibble(hxn_char)
        if hxn_char is "0" then
            give back 0
        end
        if hxn_char is "1" then
            give back 1
        end
        if hxn_char is "2" then
            give back 2
        end
        if hxn_char is "3" then
            give back 3
        end
        if hxn_char is "4" then
            give back 4
        end
        if hxn_char is "5" then
            give back 5
        end
        if hxn_char is "6" then
            give back 6
        end
        if hxn_char is "7" then
            give back 7
        end
        if hxn_char is "8" then
            give back 8
        end
        if hxn_char is "9" then
            give back 9
        end
        give back nothing
    end
    to is_hex_text(iht_value, iht_exact_length)
        if not is_text(iht_value) then
            give back no
        end
        set iht_length to length(iht_value)
        if iht_exact_length > 0 then
            if iht_length is not iht_exact_length then
                give back no
            end
        end
        if iht_length % 2 is not 0 then
            give back no
        end
        set iht_i to 0
        while iht_i < iht_length
            set iht_char to lowercase(char_at(iht_value, iht_i))
            set iht_digit to hex_nibble(iht_char)
            if iht_digit is nothing then
                if iht_char is "a" or iht_char is "b" or iht_char is "c" or iht_char is "d" or iht_char is "e" or iht_char is "f" then
                    set iht_digit to 10
                end
            end
            if iht_digit is nothing then
                give back no
            end
            set iht_i to iht_i + 1
        end
        give back yes
    end
    to normalize_secret(nsc_value)
        if nsc_value is nothing then
            give back nothing
        end
        if not is_text(nsc_value) then
            give back nsc_value
        end
        if trim(nsc_value) is "" then
            give back nothing
        end
        give back nsc_value
    end
    to constant_time_equal(cte_a, cte_b)
        if not is_text(cte_a) or not is_text(cte_b) then
            give back no
        end
        if length(cte_a) is 0 or length(cte_b) is 0 then
            give back no
        end
        set cte_bytes_a to []
        set cte_bytes_b to []
        try
            set cte_bytes_a to bytes_from_text(cte_a)
            set cte_bytes_b to bytes_from_text(cte_b)
        catch error of Error cte_problem
            give back no
        end
        set cte_len_a to length(cte_bytes_a)
        set cte_len_b to length(cte_bytes_b)
        if cte_len_a > MAX_GLOB_BYTES or cte_len_b > MAX_GLOB_BYTES then
            give back no
        end
        // Reduce both values to fixed-size SHA-256 digests so the comparison
        // loop always runs a constant number of steps regardless of input length.
        // Decode the hexadecimal digest so all 256 bits are compared, not just
        // the first 32 ASCII characters of the digest text.
        try
            set cte_digest_a to hex.decode(hash_sha256(cte_a))
            set cte_digest_b to hex.decode(hash_sha256(cte_b))
        catch error of Error cte_digest_problem
            give back no
        end
        if length(cte_digest_a) is not 32 or length(cte_digest_b) is not 32 then
            give back no
        end
        set cte_diff to 0
        if cte_len_a is not cte_len_b then
            set cte_diff to 1
        end
        set cte_i to 0
        while cte_i < 32
            set cte_delta to cte_digest_a[cte_i] - cte_digest_b[cte_i]
            set cte_diff to cte_diff + cte_delta * cte_delta
            set cte_i to cte_i + 1
        end
        if cte_diff is 0 then
            give back yes
        end
        give back no
    end
    to strip_cr(stc_line)
        if not is_text(stc_line) then
            give back ""
        end
        if ends_with(stc_line, "\r") then
            give back slice_safe(stc_line, 0, length(stc_line) - 1)
        end
        give back stc_line
    end
    to is_digit_char(idc_value)
        if not is_text(idc_value) then
            give back no
        end
        if length(idc_value) is not 1 then
            give back no
        end
        set idc_code to char_code(idc_value)
        if idc_code >= 48 and idc_code <= 57 then
            give back yes
        end
        give back no
    end
    to normalize_digits(ndg_value)
        if not is_text(ndg_value) then
            give back "0"
        end
        set ndg_i to 0
        while ndg_i < length(ndg_value) and char_at(ndg_value, ndg_i) is "0"
            set ndg_i to ndg_i + 1
        end
        if ndg_i >= length(ndg_value) then
            give back "0"
        end
        give back slice_safe(ndg_value, ndg_i, length(ndg_value) - ndg_i)
    end
    to compare_digits(cdg_a, cdg_b)
        set cdg_a_norm to normalize_digits(cdg_a)
        set cdg_b_norm to normalize_digits(cdg_b)
        if length(cdg_a_norm) < length(cdg_b_norm) then
            give back -1
        end
        if length(cdg_a_norm) > length(cdg_b_norm) then
            give back 1
        end
        set cdg_i to 0
        while cdg_i < length(cdg_a_norm)
            set cdg_a_code to char_code(char_at(cdg_a_norm, cdg_i))
            set cdg_b_code to char_code(char_at(cdg_b_norm, cdg_i))
            if cdg_a_code < cdg_b_code then
                give back -1
            end
            if cdg_a_code > cdg_b_code then
                give back 1
            end
            set cdg_i to cdg_i + 1
        end
        give back 0
    end
    to add_digits(add_a, add_b)
        set add_a_norm to normalize_digits(add_a)
        set add_b_norm to normalize_digits(add_b)
        set add_i to length(add_a_norm) - 1
        set add_j to length(add_b_norm) - 1
        set add_carry to 0
        set add_out to ""
        while add_i >= 0 or add_j >= 0 or add_carry > 0
            set add_sum to add_carry
            if add_i >= 0 then
                set add_sum to add_sum + char_code(char_at(add_a_norm, add_i)) - 48
                set add_i to add_i - 1
            end
            if add_j >= 0 then
                set add_sum to add_sum + char_code(char_at(add_b_norm, add_j)) - 48
                set add_j to add_j - 1
            end
            set add_carry to floor(add_sum / 10)
            set add_digit to add_sum - add_carry * 10
            set add_out to to_text(add_digit) + add_out
        end
        give back normalize_digits(add_out)
    end
    to subtract_digits(sub_a, sub_b)
        set sub_a_norm to normalize_digits(sub_a)
        set sub_b_norm to normalize_digits(sub_b)
        set sub_i to length(sub_a_norm) - 1
        set sub_j to length(sub_b_norm) - 1
        set sub_borrow to 0
        set sub_out to ""
        while sub_i >= 0
            set sub_digit to char_code(char_at(sub_a_norm, sub_i)) - 48 - sub_borrow
            if sub_j >= 0 then
                set sub_digit to sub_digit - (char_code(char_at(sub_b_norm, sub_j)) - 48)
                set sub_j to sub_j - 1
            end
            if sub_digit < 0 then
                set sub_digit to sub_digit + 10
                set sub_borrow to 1
            else
                set sub_borrow to 0
            end
            set sub_out to to_text(sub_digit) + sub_out
            set sub_i to sub_i - 1
        end
        give back normalize_digits(sub_out)
    end
    to signed_add(sad_current, sad_delta)
        set sad_cur_negative to no
        set sad_cur_digits to normalize_digits(sad_current)
        if starts_with(sad_current, "-") then
            set sad_cur_negative to yes
            set sad_cur_digits to normalize_digits(slice_safe(sad_current, 1, length(sad_current) - 1))
        end
        set sad_delta_negative to no
        set sad_delta_digits to normalize_digits(sad_delta)
        if starts_with(sad_delta, "-") then
            set sad_delta_negative to yes
            set sad_delta_digits to normalize_digits(slice_safe(sad_delta, 1, length(sad_delta) - 1))
        end
        set sad_result_negative to no
        set sad_magnitude to "0"
        if sad_cur_negative is sad_delta_negative then
            set sad_magnitude to add_digits(sad_cur_digits, sad_delta_digits)
            set sad_result_negative to sad_cur_negative
        else
            set sad_compare to compare_digits(sad_cur_digits, sad_delta_digits)
            if sad_compare is 0 then
                set sad_magnitude to "0"
                set sad_result_negative to no
            else if sad_compare > 0 then
                set sad_magnitude to subtract_digits(sad_cur_digits, sad_delta_digits)
                set sad_result_negative to sad_cur_negative
            else
                set sad_magnitude to subtract_digits(sad_delta_digits, sad_cur_digits)
                set sad_result_negative to sad_delta_negative
            end
        end
        set sad_magnitude to normalize_digits(sad_magnitude)
        set sad_overflow to no
        if sad_result_negative is yes then
            if compare_digits(sad_magnitude, INT64_MIN_MAG) > 0 then
                set sad_overflow to yes
            end
        else
            if compare_digits(sad_magnitude, INT64_MAX_DIGITS) > 0 then
                set sad_overflow to yes
            end
        end
        if sad_overflow is yes then
            give back {overflow: yes, text: "0"}
        end
        if sad_magnitude is "0" then
            give back {overflow: no, text: "0"}
        end
        if sad_result_negative is yes then
            give back {overflow: no, text: "-" + sad_magnitude}
        end
        give back {overflow: no, text: sad_magnitude}
    end
    to parse_int_text(pit_text)
        if not is_text(pit_text) then
            give back nothing
        end
        set pit_length to length(pit_text)
        if pit_length is 0 then
            give back nothing
        end
        set pit_index to 0
        set pit_negative to no
        if char_at(pit_text, 0) is "-" or char_at(pit_text, 0) is "+" then
            if char_at(pit_text, 0) is "-" then
                set pit_negative to yes
            end
            set pit_index to 1
            if pit_index >= pit_length then
                give back nothing
            end
        end
        set pit_first to char_at(pit_text, pit_index)
        if is_digit_char(pit_first) is no then
            give back nothing
        end
        if pit_first is "0" then
            if pit_length is not pit_index + 1 then
                give back nothing
            end
            // Redis clients treat "-0" and "+0" as the integer zero.
            give back "0"
        end
        set pit_scan to pit_index
        while pit_scan < pit_length
            if is_digit_char(char_at(pit_text, pit_scan)) is no then
                give back nothing
            end
            set pit_scan to pit_scan + 1
        end
        set pit_digits to slice_safe(pit_text, pit_index, pit_length - pit_index)
        if pit_negative is yes then
            give back "-" + pit_digits
        end
        give back pit_digits
    end
    to in_int64_range(iir_value)
        if iir_value is "0" then
            give back yes
        end
        if starts_with(iir_value, "-") then
            if compare_digits(slice_safe(iir_value, 1, length(iir_value) - 1), INT64_MIN_MAG) <= 0 then
                give back yes
            end
            give back no
        end
        if compare_digits(iir_value, INT64_MAX_DIGITS) <= 0 then
            give back yes
        end
        give back no
    end
    to parse_int64_text(pi6_text)
        set pi6_canonical to parse_int_text(pi6_text)
        if pi6_canonical is nothing then
            give back nothing
        end
        if in_int64_range(pi6_canonical) is no then
            give back nothing
        end
        give back pi6_canonical
    end
    to negate_int_text(nit_text)
        if nit_text is "0" then
            give back "0"
        end
        if starts_with(nit_text, "-") then
            give back slice_safe(nit_text, 1, length(nit_text) - 1)
        end
        give back "-" + nit_text
    end
    to in_safe_int_range(isr_value)
        if isr_value is "0" then
            give back yes
        end
        if starts_with(isr_value, "-") then
            if compare_digits(slice_safe(isr_value, 1, length(isr_value) - 1), MAX_SAFE_INTEGER_DIGITS) <= 0 then
                give back yes
            end
            give back no
        end
        if compare_digits(isr_value, MAX_SAFE_INTEGER_DIGITS) <= 0 then
            give back yes
        end
        give back no
    end
    to parse_int(pni_text)
        set pni_canonical to parse_int64_text(pni_text)
        if pni_canonical is nothing then
            give back nothing
        end
        if in_safe_int_range(pni_canonical) is no then
            give back nothing
        end
        set pni_value to nothing
        try
            set pni_value to to_number(pni_canonical)
        catch error
            give back nothing
        end
        if pni_value is nothing then
            give back nothing
        end
        if floor(pni_value) is not pni_value then
            give back nothing
        end
        give back pni_value
    end
    to int_text_positive(itp_text)
        if not is_text(itp_text) or itp_text is "0" then
            give back no
        end
        if starts_with(itp_text, "-") then
            give back no
        end
        give back yes
    end
    to decimal_from_value(dec_value)
        if is_text(dec_value) then
            give back parse_int64_text(dec_value)
        end
        if is_number(dec_value) then
            if not is_whole_number(dec_value) then
                give back nothing
            end
            if dec_value > 9007199254740991 then
                give back nothing
            end
            if dec_value < -9007199254740991 then
                give back nothing
            end
            give back to_text(floor(dec_value))
        end
        give back nothing
    end
    to multiply_decimal_small(mds_text, mds_factor)
        if not is_text(mds_text) or not is_number(mds_factor) then
            give back "0"
        end
        set mds_negative to no
        set mds_mag to mds_text
        if starts_with(mds_mag, "-") then
            set mds_negative to yes
            set mds_mag to slice_safe(mds_mag, 1, length(mds_mag) - 1)
        end
        set mds_mag to normalize_digits(mds_mag)
        if mds_mag is "0" then
            give back "0"
        end
        set mds_i to length(mds_mag) - 1
        set mds_carry to 0
        set mds_out to ""
        while mds_i >= 0 or mds_carry > 0
            set mds_sum to mds_carry
            if mds_i >= 0 then
                set mds_sum to mds_sum + (char_code(char_at(mds_mag, mds_i)) - 48) * mds_factor
                set mds_i to mds_i - 1
            end
            set mds_carry to floor(mds_sum / 10)
            set mds_digit to mds_sum - mds_carry * 10
            set mds_out to to_text(mds_digit) + mds_out
        end
        set mds_out to normalize_digits(mds_out)
        if mds_negative is yes and mds_out is not "0" then
            give back "-" + mds_out
        end
        give back mds_out
    end
    to compare_signed_int_text(cst_a, cst_b)
        set cst_ac to parse_int64_text(cst_a)
        set cst_bc to parse_int64_text(cst_b)
        if cst_ac is nothing or cst_bc is nothing then
            give back 0
        end
        set cst_aneg to starts_with(cst_ac, "-")
        set cst_bneg to starts_with(cst_bc, "-")
        set cst_amag to cst_ac
        set cst_bmag to cst_bc
        if cst_aneg is yes then
            set cst_amag to slice_safe(cst_ac, 1, length(cst_ac) - 1)
        end
        if cst_bneg is yes then
            set cst_bmag to slice_safe(cst_bc, 1, length(cst_bc) - 1)
        end
        if cst_aneg is yes and cst_bneg is no then
            if cst_amag is "0" and cst_bmag is "0" then
                give back 0
            end
            give back -1
        end
        if cst_aneg is no and cst_bneg is yes then
            if cst_amag is "0" and cst_bmag is "0" then
                give back 0
            end
            give back 1
        end
        set cst_cmp to compare_digits(cst_amag, cst_bmag)
        if cst_aneg is yes then
            give back -cst_cmp
        end
        give back cst_cmp
    end
    to is_finite_safe_whole(ifw_value)
        if not is_number(ifw_value) then
            give back no
        end
        try
            set ifw_floor to floor(ifw_value)
            if ifw_floor is not ifw_value then
                give back no
            end
            if ifw_value < -9007199254740991 or ifw_value > 9007199254740991 then
                give back no
            end
        catch error
            give back no
        end
        give back yes
    end
    to is_whole_number(iwn_value)
        give back is_finite_safe_whole(iwn_value)
    end
    to divide_decimal_small(dvs_text, dvs_divisor)
        if not is_text(dvs_text) or not is_number(dvs_divisor) then
            give back nothing
        end
        if is_finite_safe_whole(dvs_divisor) is no then
            give back nothing
        end
        if dvs_divisor <= 0 then
            give back nothing
        end
        set dvs_norm to normalize_digits(dvs_text)
        if dvs_norm is "0" then
            give back "0"
        end
        set dvs_rem to 0
        set dvs_out to ""
        set dvs_i to 0
        while dvs_i < length(dvs_norm)
            set dvs_rem to dvs_rem * 10 + (char_code(char_at(dvs_norm, dvs_i)) - 48)
            set dvs_qdigit to floor(dvs_rem / dvs_divisor)
            set dvs_rem to dvs_rem - dvs_qdigit * dvs_divisor
            if dvs_out is not "" or dvs_qdigit is not 0 then
                set dvs_out to dvs_out + to_text(dvs_qdigit)
            end
            set dvs_i to dvs_i + 1
        end
        if dvs_out is "" then
            give back "0"
        end
        give back dvs_out
    end
    to deadline_from_mode(dlm_mode, dlm_value, dlm_now_millis)
        set dlm_canonical to decimal_from_value(dlm_value)
        set dlm_now_text to decimal_from_value(dlm_now_millis)
        if dlm_canonical is nothing or dlm_now_text is nothing then
            give back {ok: no, text: "0", message: "invalid deadline value"}
        end
        set dlm_base to "0"
        set dlm_scaled to dlm_canonical
        if dlm_mode is "EX" then
            set dlm_base to dlm_now_text
            set dlm_scaled to multiply_decimal_small(dlm_canonical, 1000)
        else if dlm_mode is "PX" then
            set dlm_base to dlm_now_text
        else if dlm_mode is "EXAT" then
            set dlm_scaled to multiply_decimal_small(dlm_canonical, 1000)
        else if dlm_mode is "PXAT" then
            set dlm_base to "0"
        else
            give back {ok: no, text: "0", message: "invalid deadline mode"}
        end
        set dlm_added to signed_add(dlm_base, dlm_scaled)
        if dlm_added.overflow is yes then
            give back {ok: no, text: "0", message: "deadline overflow"}
        end
        give back {ok: yes, text: dlm_added.text, message: ""}
    end
    to deadline_store_value(dsv_text)
        if not is_text(dsv_text) then
            give back 0
        end
        if in_int64_range(dsv_text) is no then
            give back 0
        end
        set dsv_mag to dsv_text
        if starts_with(dsv_mag, "-") then
            set dsv_mag to slice_safe(dsv_mag, 1, length(dsv_mag) - 1)
        end
        if compare_digits(dsv_mag, MAX_SAFE_INTEGER_DIGITS) <= 0 then
            try
                give back to_number(dsv_text)
            catch error
                give back dsv_text
            end
        end
        give back dsv_text
    end
    to deadline_to_text(dlt_value)
        if is_text(dlt_value) then
            give back parse_int64_text(dlt_value)
        end
        give back decimal_from_value(dlt_value)
    end
    to deadline_valid(dlv_value)
        if deadline_to_text(dlv_value) is nothing then
            give back no
        end
        give back yes
    end
    to deadline_compare_values(dcv_a, dcv_b)
        set dcv_at to deadline_to_text(dcv_a)
        set dcv_bt to deadline_to_text(dcv_b)
        if dcv_at is nothing or dcv_bt is nothing then
            give back 0
        end
        give back compare_signed_int_text(dcv_at, dcv_bt)
    end
    to deadline_is_expired(die_at, die_now_millis)
        set die_at_text to deadline_to_text(die_at)
        set die_now_text to decimal_from_value(die_now_millis)
        if die_at_text is nothing or die_now_text is nothing then
            give back yes
        end
        if compare_signed_int_text(die_at_text, die_now_text) <= 0 then
            give back yes
        end
        give back no
    end
    to find_line_end(fle_raw, fle_start)
        if not is_text(fle_raw) then
            give back nothing
        end
        set fle_from to fle_start
        if fle_from < 0 then
            set fle_from to 0
        end
        set fle_i to fle_from
        while fle_i < length(fle_raw)
            if char_at(fle_raw, fle_i) is "\n" then
                give back fle_i
            end
            set fle_i to fle_i + 1
        end
        give back nothing
    end
    to read_line(rdl_raw, rdl_start)
        set rdl_end to find_line_end(rdl_raw, rdl_start)
        if rdl_end is nothing then
            give back {found: no, line: "", next: length(rdl_raw)}
        end
        set rdl_line to strip_cr(slice_safe(rdl_raw, rdl_start, rdl_end - rdl_start))
        give back {found: yes, line: rdl_line, next: rdl_end + 1}
    end
    to read_crlf_line(rcr_raw, rcr_start)
        if not is_text(rcr_raw) then
            give back {found: no, need_more: yes, line: "", next: rcr_start, message: "payload is not text"}
        end
        set rcr_from to rcr_start
        if rcr_from < 0 then
            set rcr_from to 0
        end
        if rcr_from > length(rcr_raw) then
            set rcr_from to length(rcr_raw)
        end
        set rcr_i to rcr_from
        while rcr_i < length(rcr_raw)
            if char_at(rcr_raw, rcr_i) is "\n" then
                if rcr_i <= rcr_from then
                    give back {found: no, need_more: no, line: "", next: rcr_from, message: "line must end with CRLF"}
                end
                if char_at(rcr_raw, rcr_i - 1) is not "\r" then
                    give back {found: no, need_more: no, line: "", next: rcr_from, message: "line must end with CRLF"}
                end
                give back {found: yes, need_more: no, line: slice_safe(rcr_raw, rcr_from, rcr_i - 1 - rcr_from), next: rcr_i + 1, message: ""}
            end
            set rcr_i to rcr_i + 1
        end
        give back {found: no, need_more: yes, line: "", next: length(rcr_raw), message: "incomplete line"}
    end
    to tokenize_inline(tki_line)
        set tki_tokens to []
        set tki_chars to []
        set tki_have to no
        set tki_quote to ""
        set tki_escape to no
        set tki_i to 0
        while tki_i < length(tki_line)
            set tki_ch to char_at(tki_line, tki_i)
            if tki_escape is yes then
                if tki_ch is "n" then
                    set tki_chars to push(tki_chars, "\n")
                else if tki_ch is "r" then
                    set tki_chars to push(tki_chars, "\r")
                else if tki_ch is "t" then
                    set tki_chars to push(tki_chars, "\t")
                else
                    set tki_chars to push(tki_chars, tki_ch)
                end
                set tki_escape to no
            else if tki_ch is "\\" and tki_quote is not "" then
                set tki_escape to yes
            else if tki_quote is not "" then
                if tki_ch is tki_quote then
                    set tki_quote to ""
                else
                    set tki_chars to push(tki_chars, tki_ch)
                end
            else if tki_ch is "\"" or tki_ch is "'" then
                set tki_quote to tki_ch
                set tki_have to yes
            else if tki_ch is " " or tki_ch is "\t" then
                if tki_have is yes then
                    if length(tki_tokens) >= MAX_ARGUMENTS then
                        give back {ok: no, tokens: [], message: "too many arguments"}
                    end
                    set tki_tokens to push(tki_tokens, join(tki_chars, ""))
                    set tki_chars to []
                    set tki_have to no
                end
            else
                set tki_chars to push(tki_chars, tki_ch)
                set tki_have to yes
            end
            if length(tki_chars) > MAX_INLINE_LENGTH then
                give back {ok: no, tokens: [], message: "inline token is too long"}
            end
            set tki_i to tki_i + 1
        end
        if tki_quote is not "" or tki_escape is yes then
            give back {ok: no, tokens: [], message: "unbalanced quotes in request"}
        end
        if tki_have is yes then
            if length(tki_tokens) >= MAX_ARGUMENTS then
                give back {ok: no, tokens: [], message: "too many arguments"}
            end
            set tki_tokens to push(tki_tokens, join(tki_chars, ""))
        end
        give back {ok: yes, tokens: tki_tokens, message: ""}
    end
    to encode_simple(ens_value)
        give back "+" + to_text(ens_value) + CRLF
    end
    to truncate_text_bytes(ttb_value, ttb_limit)
        if not is_text(ttb_value) then
            set ttb_value to to_text(ttb_value)
        end
        if not is_number(ttb_limit) or ttb_limit <= 0 then
            give back ""
        end
        if byte_length(ttb_value) <= ttb_limit then
            give back ttb_value
        end
        set ttb_out to []
        set ttb_used to 0
        set ttb_i to 0
        set ttb_len to length(ttb_value)
        while ttb_i < ttb_len
            set ttb_ch to char_at(ttb_value, ttb_i)
            set ttb_ch_bytes to byte_length(ttb_ch)
            if ttb_used + ttb_ch_bytes > ttb_limit then
                break
            end
            set ttb_out to push(ttb_out, ttb_ch)
            set ttb_used to ttb_used + ttb_ch_bytes
            set ttb_i to ttb_i + 1
        end
        give back join(ttb_out, "")
    end
    to sanitize_error_text_limit(setl_value, setl_limit)
        if not is_text(setl_value) then
            set setl_value to to_text(setl_value)
        end
        if not is_number(setl_limit) or setl_limit < 0 then
            set setl_limit to 0
        end
        set set_chars to []
        set set_len to length(setl_value)
        set set_truncated to no
        set set_budget to setl_limit
        // Cap by encoded byte length, not code-point count, so multibyte
        // client-controlled text (for example unknown CONFIG keys) cannot
        // expand the wire error beyond the intended cap.
        if byte_length(setl_value) > setl_limit then
            set set_truncated to yes
            set set_budget to setl_limit - 3
            if set_budget < 0 then
                set set_budget to 0
            end
        end
        set set_used to 0
        set set_i to 0
        while set_i < set_len
            set set_ch to char_at(setl_value, set_i)
            set set_code to char_code(set_ch)
            set set_out to set_ch
            if set_code < 32 or set_code is 127 then
                set set_out to " "
            end
            set set_out_bytes to byte_length(set_out)
            if set_used + set_out_bytes > set_budget then
                break
            end
            set set_chars to push(set_chars, set_out)
            set set_used to set_used + set_out_bytes
            set set_i to set_i + 1
        end
        if set_truncated is yes then
            if set_used + 3 <= setl_limit then
                set set_chars to push(set_chars, "...")
            end
        end
        give back join(set_chars, "")
    end
    to sanitize_error_text(set_value)
        give back sanitize_error_text_limit(set_value, MAX_INLINE_LENGTH)
    end
    to encode_error(ene_message)
        give back "-ERR " + sanitize_error_text(ene_message) + CRLF
    end
    to encode_integer(eni_value)
        if is_text(eni_value) then
            give back ":" + eni_value + CRLF
        end
        give back ":" + to_text(eni_value) + CRLF
    end
    to encode_bulk(enb_value)
        if enb_value is nothing then
            give back "$-1" + CRLF
        end
        set enb_text to to_text(enb_value)
        give back "$" + to_text(byte_length(enb_text)) + CRLF + enb_text + CRLF
    end
    to encode_array_for(eaf_server, eaf_values)
        if eaf_values is nothing then
            give back "*-1" + CRLF
        end
        if not is_list(eaf_values) then
            give back "*-1" + CRLF
        end
        set eaf_count to length(eaf_values)
        if eaf_count > MAX_ARRAY_ITEMS then
            give back encode_error("array response exceeds maximum number of items")
        end
        set eaf_limit to DEFAULT_MAX_OUTPUT
        if is_record(eaf_server) then
            if is_number(eaf_server.max_output) then
                if eaf_server.max_output > 0 and eaf_server.max_output < eaf_limit then
                    set eaf_limit to eaf_server.max_output
                end
            end
        end
        set eaf_output to "*" + to_text(eaf_count) + CRLF
        set eaf_parts to [eaf_output]
        set eaf_out_bytes to byte_length(eaf_output)
        if eaf_out_bytes > eaf_limit then
            give back encode_error("array response exceeds maximum output size")
        end
        for each eaf_value in eaf_values
            set eaf_item_bytes to 5
            if eaf_value is not nothing then
                set eaf_text to to_text(eaf_value)
                set eaf_value_bytes to byte_length(eaf_text)
                set eaf_item_bytes to 1 + byte_length(to_text(eaf_value_bytes)) + 2 + eaf_value_bytes + 2
            end
            if eaf_out_bytes + eaf_item_bytes > eaf_limit then
                give back encode_error("array response exceeds maximum output size")
            end
            set eaf_parts to push(eaf_parts, encode_bulk(eaf_value))
            set eaf_out_bytes to eaf_out_bytes + eaf_item_bytes
        end
        give back join(eaf_parts, "")
    end
    to encode_array(ena_values)
        give back encode_array_for(nothing, ena_values)
    end
    to encode_command(enc_arguments)
        if not is_list(enc_arguments) then
            give back ""
        end
        set enc_parts to ["*" + to_text(length(enc_arguments)) + CRLF]
        for each enc_argument in enc_arguments
            set enc_parts to push(enc_parts, encode_bulk(arg_text(enc_argument)))
        end
        give back join(enc_parts, "")
    end
    to command_specs()
        give back [{name: "ping", arity: -1, flags: ["fast"]}, {name: "echo", arity: 2, flags: ["fast"]}, {name: "auth", arity: -2, flags: ["fast"]}, {name: "set", arity: -3, flags: ["write", "denyoom"]}, {name: "setex", arity: 4, flags: ["write", "denyoom"]}, {name: "psetex", arity: 4, flags: ["write", "denyoom"]}, {name: "get", arity: 2, flags: ["readonly", "fast"]}, {name: "getset", arity: 3, flags: ["write", "denyoom", "fast"]}, {name: "getdel", arity: 2, flags: ["write", "fast"]}, {name: "setnx", arity: 3, flags: ["write", "denyoom", "fast"]}, {name: "del", arity: -2, flags: ["write"]}, {name: "exists", arity: -2, flags: ["readonly", "fast"]}, {name: "incr", arity: 2, flags: ["write", "denyoom", "fast"]}, {name: "decr", arity: 2, flags: ["write", "denyoom", "fast"]}, {name: "incrby", arity: 3, flags: ["write", "denyoom", "fast"]}, {name: "decrby", arity: 3, flags: ["write", "denyoom", "fast"]}, {name: "append", arity: 3, flags: ["write", "denyoom", "fast"]}, {name: "strlen", arity: 2, flags: ["readonly", "fast"]}, {name: "keys", arity: 2, flags: ["readonly"]}, {name: "mget", arity: -2, flags: ["readonly", "fast"]}, {name: "mset", arity: -3, flags: ["write", "denyoom"]}, {name: "dbsize", arity: 1, flags: ["readonly", "fast"]}, {name: "flushdb", arity: -1, flags: ["write"]}, {name: "flushall", arity: -1, flags: ["write"]}, {name: "type", arity: 2, flags: ["readonly", "fast"]}, {name: "select", arity: 2, flags: ["loading", "fast"]}, {name: "client", arity: -2, flags: ["admin"]}, {name: "command", arity: -1, flags: ["loading", "stale"]}, {name: "config", arity: -2, flags: ["admin", "loading", "stale"]}, {name: "info", arity: -1, flags: ["loading", "stale"]}, {name: "save", arity: -1, flags: ["admin", "write"]}, {name: "bgsave", arity: -1, flags: ["admin", "write"]}, {name: "lastsave", arity: 1, flags: ["admin", "fast"]}, {name: "bgrewriteaof", arity: -1, flags: ["admin", "write"]}, {name: "multi", arity: 1, flags: ["fast"]}, {name: "exec", arity: 1, flags: ["slow"]}, {name: "discard", arity: 1, flags: ["fast"]}, {name: "watch", arity: -2, flags: ["fast"]}, {name: "unwatch", arity: 1, flags: ["fast"]}, {name: "getex", arity: -2, flags: ["write", "fast"]}, {name: "rename", arity: 3, flags: ["write"]}, {name: "renamenx", arity: 3, flags: ["write", "fast"]}, {name: "copy", arity: -3, flags: ["write"]}, {name: "touch", arity: -2, flags: ["readonly", "fast"]}, {name: "unlink", arity: -2, flags: ["write"]}, {name: "randomkey", arity: 1, flags: ["readonly", "fast"]}, {name: "scan", arity: -2, flags: ["readonly"]}, {name: "getrange", arity: 4, flags: ["readonly"]}, {name: "setrange", arity: 4, flags: ["write", "denyoom"]}, {name: "substr", arity: 4, flags: ["readonly"]}, {name: "expire", arity: -3, flags: ["write", "fast"]}, {name: "pexpire", arity: -3, flags: ["write", "fast"]}, {name: "expireat", arity: -3, flags: ["write", "fast"]}, {name: "pexpireat", arity: -3, flags: ["write", "fast"]}, {name: "ttl", arity: 2, flags: ["readonly", "fast"]}, {name: "pttl", arity: 2, flags: ["readonly", "fast"]}, {name: "persist", arity: 2, flags: ["write", "fast"]}, {name: "expiretime", arity: 2, flags: ["readonly", "fast"]}, {name: "pexpiretime", arity: 2, flags: ["readonly", "fast"]}, {name: "quit", arity: 1, flags: ["fast"]}]
    end
    to command_spec_find(csf_name)
        set csf_lower to lowercase(csf_name)
        for each csf_spec in command_specs()
            if csf_spec.name is csf_lower then
                give back csf_spec
            end
        end
        give back nothing
    end
    to command_spec_info(csi_spec)
        set csi_info to "*3" + CRLF
        set csi_info to csi_info + encode_bulk(csi_spec.name)
        set csi_info to csi_info + encode_integer(csi_spec.arity)
        set csi_info to csi_info + encode_array(csi_spec.flags)
        give back csi_info
    end
    to command_spec_docs(csd_spec)
        give back encode_array([csd_spec.name + " command"])
    end
    to command_keys(ck_command)
        if not is_list(ck_command) or length(ck_command) is 0 then
            give back nothing
        end
        set ck_name to uppercase(arg_text(ck_command[0]))
        if ck_name is "DEL" or ck_name is "UNLINK" or ck_name is "EXISTS" or ck_name is "MGET" or ck_name is "TOUCH" or ck_name is "WATCH" then
            set ck_keys to []
            set ck_i to 1
            while ck_i < length(ck_command)
                set ck_keys to push(ck_keys, arg_text(ck_command[ck_i]))
                set ck_i to ck_i + 1
            end
            give back ck_keys
        end
        if ck_name is "MSET" then
            set ck_keys to []
            set ck_i to 1
            while ck_i < length(ck_command)
                set ck_keys to push(ck_keys, arg_text(ck_command[ck_i]))
                set ck_i to ck_i + 2
            end
            give back ck_keys
        end
        if ck_name is "RENAME" or ck_name is "RENAMENX" or ck_name is "COPY" then
            if length(ck_command) < 3 then
                give back []
            end
            give back [arg_text(ck_command[1]), arg_text(ck_command[2])]
        end
        if ck_name is "GET" or ck_name is "SET" or ck_name is "SETEX" or ck_name is "PSETEX" or ck_name is "GETSET" or ck_name is "GETDEL" or ck_name is "SETNX" or ck_name is "INCR" or ck_name is "DECR" or ck_name is "INCRBY" or ck_name is "DECRBY" or ck_name is "APPEND" or ck_name is "STRLEN" or ck_name is "TYPE" or ck_name is "GETEX" or ck_name is "GETRANGE" or ck_name is "SUBSTR" or ck_name is "SETRANGE" or ck_name is "EXPIRE" or ck_name is "PEXPIRE" or ck_name is "EXPIREAT" or ck_name is "PEXPIREAT" or ck_name is "TTL" or ck_name is "PTTL" or ck_name is "PERSIST" or ck_name is "EXPIRETIME" or ck_name is "PEXPIRETIME" then
            if length(ck_command) < 2 then
                give back []
            end
            give back [arg_text(ck_command[1])]
        end
        if ck_name is "PING" or ck_name is "ECHO" or ck_name is "AUTH" or ck_name is "KEYS" or ck_name is "DBSIZE" or ck_name is "FLUSHDB" or ck_name is "FLUSHALL" or ck_name is "RANDOMKEY" or ck_name is "SCAN" or ck_name is "SELECT" or ck_name is "CLIENT" or ck_name is "COMMAND" or ck_name is "CONFIG" or ck_name is "INFO" or ck_name is "SAVE" or ck_name is "BGSAVE" or ck_name is "LASTSAVE" or ck_name is "BGREWRITEAOF" or ck_name is "MULTI" or ck_name is "EXEC" or ck_name is "DISCARD" or ck_name is "UNWATCH" or ck_name is "QUIT" then
            give back []
        end
        give back nothing
    end
    to parse_resp_element(pre_raw, pre_offset)
        if not is_text(pre_raw) then
            give back {ok: no, need_more: no, next: pre_offset, value: nothing, message: "payload is not text"}
        end
        if pre_offset < 0 or pre_offset >= length(pre_raw) then
            give back {ok: no, need_more: yes, next: pre_offset, value: nothing, message: "incomplete element"}
        end
        set pre_type to char_at(pre_raw, pre_offset)
        set pre_line_result to read_crlf_line(pre_raw, pre_offset)
        if pre_line_result.found is no then
            if pre_line_result.need_more is yes then
                give back {ok: no, need_more: yes, next: pre_offset, value: nothing, message: "incomplete element header"}
            end
            give back {ok: no, need_more: no, next: pre_offset, value: nothing, message: pre_line_result.message}
        end
        set pre_line to pre_line_result.line
        set pre_next to pre_line_result.next
        if pre_type is "$" or pre_type is "=" then
            set pre_length to parse_int(slice_safe(pre_line, 1, length(pre_line) - 1))
            if pre_length is nothing then
                give back {ok: no, need_more: no, next: pre_next, value: nothing, message: "invalid bulk length"}
            end
            if pre_length < -1 then
                give back {ok: no, need_more: no, next: pre_next, value: nothing, message: "invalid bulk length"}
            end
            if pre_length is -1 then
                give back {ok: yes, need_more: no, next: pre_next, value: nothing, message: ""}
            end
            if pre_length > MAX_STRING_SIZE then
                give back {ok: no, need_more: no, next: pre_next, value: nothing, message: "bulk length exceeds maximum allowed size"}
            end
            set pre_span to char_index_for_bytes_exact_at(pre_raw, pre_next, pre_length)
            if pre_span.need_more is yes then
                give back {ok: no, need_more: yes, next: pre_offset, value: nothing, message: "incomplete bulk payload"}
            end
            if pre_span.ok is no then
                give back {ok: no, need_more: no, next: pre_next, value: nothing, message: "invalid bulk payload"}
            end
            set pre_char_index to pre_span.index
            set pre_value to slice_safe(pre_raw, pre_next, pre_char_index - pre_next)
            set pre_after to pre_char_index
            if pre_after >= length(pre_raw) then
                give back {ok: no, need_more: yes, next: pre_offset, value: nothing, message: "incomplete bulk terminator"}
            end
            if char_at(pre_raw, pre_after) is not "\r" then
                give back {ok: no, need_more: no, next: pre_after, value: nothing, message: "invalid bulk terminator"}
            end
            if pre_after + 2 > length(pre_raw) then
                give back {ok: no, need_more: yes, next: pre_offset, value: nothing, message: "incomplete bulk terminator"}
            end
            if slice_safe(pre_raw, pre_after, 2) is not CRLF then
                give back {ok: no, need_more: no, next: pre_after, value: nothing, message: "invalid bulk terminator"}
            end
            give back {ok: yes, need_more: no, next: pre_after + 2, value: pre_value, message: ""}
        end
        if pre_type is "+" then
            give back {ok: yes, need_more: no, next: pre_next, value: slice_safe(pre_line, 1, length(pre_line) - 1), message: ""}
        end
        if pre_type is ":" then
            set pre_integer to parse_int64_text(slice_safe(pre_line, 1, length(pre_line) - 1))
            if pre_integer is nothing then
                give back {ok: no, need_more: no, next: pre_next, value: nothing, message: "invalid integer"}
            end
            give back {ok: yes, need_more: no, next: pre_next, value: pre_integer, message: ""}
        end
        if pre_type is "-" then
            give back {ok: yes, need_more: no, next: pre_next, value: slice_safe(pre_line, 1, length(pre_line) - 1), message: ""}
        end
        if pre_type is "*" then
            give back {ok: no, need_more: no, next: pre_next, value: nothing, message: "nested arrays are not supported"}
        end
        give back {ok: no, need_more: no, next: pre_next, value: nothing, message: "unknown RESP type"}
    end
    to parse_array_command_at(pac_raw, pac_start)
        set pac_head to read_crlf_line(pac_raw, pac_start)
        if pac_head.found is no then
            if pac_head.need_more is yes then
                give back {ok: no, need_more: yes, next: pac_start, command: [], message: "incomplete array header"}
            end
            give back {ok: no, need_more: no, next: pac_start, command: [], message: pac_head.message}
        end
        set pac_count to parse_int(slice_safe(pac_head.line, 1, length(pac_head.line) - 1))
        if pac_count is nothing then
            give back {ok: no, need_more: no, next: pac_start, command: [], message: "invalid array length"}
        end
        if pac_count > MAX_ARGUMENTS then
            give back {ok: no, need_more: no, next: pac_start, command: [], message: "too many arguments"}
        end
        if pac_count < -1 then
            give back {ok: no, need_more: no, next: pac_start, command: [], message: "invalid array length"}
        end
        if pac_count is -1 then
            give back {ok: yes, need_more: no, next: pac_head.next, command: [], message: ""}
        end
        set pac_offset to pac_head.next
        set pac_command to []
        set pac_i to 0
        while pac_i < pac_count
            set pac_element to parse_resp_element(pac_raw, pac_offset)
            if pac_element.need_more is yes then
                give back {ok: no, need_more: yes, next: pac_start, command: [], message: pac_element.message}
            end
            if pac_element.ok is no then
                give back {ok: no, need_more: no, next: pac_element.next, command: [], message: pac_element.message}
            end
            set pac_command to push(pac_command, pac_element.value)
            set pac_offset to pac_element.next
            set pac_i to pac_i + 1
        end
        give back {ok: yes, need_more: no, next: pac_offset, command: pac_command, message: ""}
    end
    to parse_array_command(pac_raw)
        set pac_at to parse_array_command_at(pac_raw, 0)
        if pac_at.ok is yes then
            give back {ok: yes, need_more: no, consumed: pac_at.next, command: pac_at.command, message: ""}
        end
        give back {ok: no, need_more: pac_at.need_more, consumed: pac_at.next, command: [], message: pac_at.message}
    end
    to parse_inline_command_at(pic_raw, pic_start)
        set pic_line to read_line(pic_raw, pic_start)
        if pic_line.found is no then
            give back {ok: no, need_more: yes, next: pic_start, command: [], message: "incomplete inline command"}
        end
        if trim(pic_line.line) is "" then
            give back {ok: yes, need_more: no, next: pic_line.next, command: [], message: ""}
        end
        if byte_length(pic_line.line) > MAX_INLINE_LENGTH then
            give back {ok: no, need_more: no, next: pic_line.next, command: [], message: "inline command is too long"}
        end
        set pic_tokenized to tokenize_inline(pic_line.line)
        if pic_tokenized.ok is no then
            give back {ok: no, need_more: no, next: pic_line.next, command: [], message: pic_tokenized.message}
        end
        set pic_command to pic_tokenized.tokens
        if length(pic_command) > MAX_ARGUMENTS then
            give back {ok: no, need_more: no, next: pic_line.next, command: [], message: "too many arguments"}
        end
        give back {ok: yes, need_more: no, next: pic_line.next, command: pic_command, message: ""}
    end
    to parse_inline_command(pic_raw)
        set pic_at to parse_inline_command_at(pic_raw, 0)
        if pic_at.ok is yes then
            give back {ok: yes, need_more: no, consumed: pic_at.next, command: pic_at.command, message: ""}
        end
        give back {ok: no, need_more: pic_at.need_more, consumed: pic_at.next, command: [], message: pic_at.message}
    end
    to parse_command_at(pcm_raw, pcm_start)
        if not is_text(pcm_raw) then
            give back {ok: no, need_more: no, next: pcm_start, command: [], message: "command is not text"}
        end
        if length(pcm_raw) is 0 then
            give back {ok: no, need_more: yes, next: pcm_start, command: [], message: "empty buffer"}
        end
        if pcm_start < 0 then
            set pcm_start to 0
        end
        if pcm_start >= length(pcm_raw) then
            give back {ok: no, need_more: yes, next: pcm_start, command: [], message: "empty buffer"}
        end
        set pcm_lead to char_at(pcm_raw, pcm_start)
        if pcm_lead is "*" then
            give back parse_array_command_at(pcm_raw, pcm_start)
        end
        if pcm_lead is "$" or pcm_lead is "=" or pcm_lead is "+" or pcm_lead is "-" or pcm_lead is ":" or pcm_lead is "#" or pcm_lead is "," or pcm_lead is "(" or pcm_lead is "!" or pcm_lead is "%" or pcm_lead is "~" or pcm_lead is ">" or pcm_lead is "|" or pcm_lead is "_" then
            give back {ok: no, need_more: no, next: pcm_start, command: [], message: "unexpected RESP type at start of command"}
        end
        give back parse_inline_command_at(pcm_raw, pcm_start)
    end
    to parse_command(pcm_raw)
        set pcm_at to parse_command_at(pcm_raw, 0)
        if pcm_at.ok is yes then
            give back {ok: yes, need_more: no, consumed: pcm_at.next, command: pcm_at.command, message: ""}
        end
        give back {ok: no, need_more: pcm_at.need_more, consumed: pcm_at.next, command: [], message: pcm_at.message}
    end
    to command_has_null(chc_command)
        if not is_list(chc_command) then
            give back no
        end
        for each chc_arg in chc_command
            if chc_arg is nothing then
                give back yes
            end
        end
        give back no
    end
    to declared_bulk_limit_exceeded(dbl_raw, dbl_limit)
        give back declared_bulk_limit_exceeded_at(dbl_raw, 0, dbl_limit)
    end
    to declared_bulk_limit_exceeded_at(dbl_raw, dbl_start, dbl_limit)
        if not is_text(dbl_raw) or not is_number(dbl_limit) or dbl_limit <= 0 then
            give back no
        end
        if length(dbl_raw) is 0 or dbl_start >= length(dbl_raw) or char_at(dbl_raw, dbl_start) is not "*" then
            give back no
        end
        set dbl_head to read_crlf_line(dbl_raw, dbl_start)
        if dbl_head.found is no then
            give back no
        end
        set dbl_count to parse_int(slice_safe(dbl_head.line, 1, length(dbl_head.line) - 1))
        if dbl_count is nothing or dbl_count < 1 or dbl_count > MAX_ARGUMENTS then
            give back no
        end
        set dbl_offset to dbl_head.next
        set dbl_i to 0
        while dbl_i < dbl_count and dbl_offset < length(dbl_raw)
            set dbl_type to char_at(dbl_raw, dbl_offset)
            set dbl_line to read_crlf_line(dbl_raw, dbl_offset)
            if dbl_line.found is no then
                give back no
            end
            if dbl_type is "$" or dbl_type is "=" then
                set dbl_len to parse_int(slice_safe(dbl_line.line, 1, length(dbl_line.line) - 1))
                if dbl_len is nothing then
                    give back no
                end
                if dbl_len > dbl_limit then
                    give back yes
                end
                if dbl_len < 0 or dbl_len > MAX_STRING_SIZE then
                    give back no
                end
                set dbl_span to char_index_for_bytes_exact_at(dbl_raw, dbl_line.next, dbl_len)
                if dbl_span.need_more is yes or dbl_span.ok is no then
                    give back no
                end
                set dbl_offset to dbl_span.index
                if dbl_offset + 2 > length(dbl_raw) then
                    give back no
                end
                set dbl_offset to dbl_offset + 2
            else
                set dbl_offset to dbl_line.next
            end
            set dbl_i to dbl_i + 1
        end
        give back no
    end
    to parse_command_frame(pcm_raw, pcm_require_array)
        set pcm_frame to parse_command(pcm_raw)
        if pcm_frame.ok is no then
            give back pcm_frame
        end
        if pcm_require_array is yes then
            if not is_text(pcm_raw) or length(pcm_raw) is 0 then
                give back {ok: no, need_more: no, consumed: 0, command: [], message: "command is not a RESP array"}
            end
            if char_at(pcm_raw, 0) is not "*" then
                give back {ok: no, need_more: no, consumed: pcm_frame.consumed, command: [], message: "AOF/replay requires RESP array frames"}
            end
        end
        if command_has_null(pcm_frame.command) is yes then
            give back {ok: no, need_more: no, consumed: pcm_frame.consumed, command: [], message: "null bulk string is not allowed in append-only command"}
        end
        give back pcm_frame
    end
    to random_index_from_entropy(rie_count, rie_entropy)
        if not is_number(rie_count) or not is_number(rie_entropy) then
            give back nothing
        end
        if rie_count <= 0 or rie_count > 9007199254740992 then
            give back nothing
        end
        set rie_limit to 9007199254740992 - (9007199254740992 % rie_count)
        if rie_entropy < 0 or rie_entropy >= rie_limit then
            give back nothing
        end
        give back floor(rie_entropy) % rie_count
    end
    to random_choice(rch_entries)
        set rch_live_nonce to 0
        try
            set rch_live_nonce to floor(random() * 9007199254740992)
        catch error
            set rch_live_nonce to 0
        end
        give back random_choice_with_nonce(rch_entries, rch_live_nonce)
    end
    // Deterministic nonce-derived index selection for RANDOMKEY and tests.
    // This is not a cryptographic RNG and must not be used for secrets or tokens.
    to random_choice_with_nonce(rch_entries, rch_nonce)
        if not is_list(rch_entries) then
            give back nothing
        end
        if length(rch_entries) is 0 then
            give back nothing
        end
        set rch_count to length(rch_entries)
        if rch_count <= 0 or rch_count > 9007199254740992 then
            give back nothing
        end
        set rch_limit to 9007199254740992 - (9007199254740992 % rch_count)
        set rch_counter to 0
        while rch_counter < 64
            set rch_seed to "rb-redis-random:v2:" + to_text(rch_nonce) + ":" + to_text(rch_counter) + ":" + to_text(rch_count)
            set rch_digest to hash_sha256(rch_seed)
            set rch_total to 0
            set rch_j to 0
            while rch_j < 13
                set rch_code to char_code(char_at(rch_digest, rch_j))
                if rch_code >= 48 and rch_code <= 57 then
                    set rch_digit to rch_code - 48
                else if rch_code >= 97 and rch_code <= 102 then
                    set rch_digit to rch_code - 87
                else if rch_code >= 65 and rch_code <= 70 then
                    set rch_digit to rch_code - 55
                else
                    set rch_digit to 0
                end
                set rch_total to rch_total * 16 + rch_digit
                set rch_j to rch_j + 1
            end
            set rch_code to char_code(char_at(rch_digest, 13))
            if rch_code >= 48 and rch_code <= 57 then
                set rch_digit to rch_code - 48
            else if rch_code >= 97 and rch_code <= 102 then
                set rch_digit to rch_code - 87
            else if rch_code >= 65 and rch_code <= 70 then
                set rch_digit to rch_code - 55
            else
                set rch_digit to 0
            end
            set rch_total to rch_total * 2 + (rch_digit % 2)
            set rch_index to random_index_from_entropy(rch_count, rch_total)
            if rch_index is not nothing then
                give back rch_entries[rch_index]
            end
            set rch_counter to rch_counter + 1
        end
        give back nothing
    end
    to arg_text(art_value)
        if is_text(art_value) then
            give back art_value
        end
        if art_value is nothing then
            give back ""
        end
        give back to_text(art_value)
    end
    to store_set(sts_entries, sts_key, sts_value)
        set sts_result to []
        set sts_done to no
        if is_list(sts_entries) then
            for each sts_entry in sts_entries
                if sts_entry.key is sts_key then
                    if sts_done is no then
                        set sts_result to push(sts_result, {key: sts_key, value: sts_value})
                        set sts_done to yes
                    end
                else
                    set sts_result to push(sts_result, sts_entry)
                end
            end
        end
        if sts_done is no then
            set sts_result to push(sts_result, {key: sts_key, value: sts_value})
        end
        give back sts_result
    end
    to store_delete(std_entries, std_key)
        set std_result to []
        set std_existed to no
        if is_list(std_entries) then
            for each std_entry in std_entries
                if std_entry.key is std_key then
                    set std_existed to yes
                else
                    set std_result to push(std_result, std_entry)
                end
            end
        end
        give back {entries: std_result, existed: std_existed}
    end
    to store_list_get(slg_entries, slg_key)
        if not is_list(slg_entries) then
            give back {found: no, value: nothing}
        end
        for each slg_entry in slg_entries
            if slg_entry.key is slg_key then
                give back {found: yes, value: slg_entry.value}
            end
        end
        give back {found: no, value: nothing}
    end
    to store_index_build(sib_entries)
        set sib_index to collections.defaultdict(nothing)
        if is_list(sib_entries) then
            for each sib_entry in sib_entries
                if is_record(sib_entry) and is_text(sib_entry.key) then
                    set sib_index to collections.put(sib_index, sib_entry.key, sib_entry.value)
                end
            end
        end
        give back sib_index
    end
    to store_measure_bytes(smb_entries)
        set smb_total to 0
        if not is_list(smb_entries) then
            give back 0
        end
        for each smb_entry in smb_entries
            set smb_total to smb_total + byte_length(arg_text(smb_entry.key))
            set smb_total to smb_total + byte_length(arg_text(smb_entry.value))
        end
        give back smb_total
    end
    to store_index_sync(sis_server)
        if not is_record(sis_server) then
            give back sis_server
        end
        set sis_server.store_index to store_index_build(sis_server.store)
        set sis_server.store_index_count to length(sis_server.store)
        set sis_server.store_bytes to store_measure_bytes(sis_server.store)
        set sis_server.store_bytes_count to length(sis_server.store)
        give back sis_server
    end
    to server_store_get(ssg_server, ssg_key)
        if not is_record(ssg_server) then
            give back {found: no, value: nothing}
        end
        if not is_record(ssg_server.store_index) or not is_number(ssg_server.store_index_count) or length(ssg_server.store) is not ssg_server.store_index_count then
            set ssg_server to store_index_sync(ssg_server)
        end
        set ssg_hit to collections.get(ssg_server.store_index, ssg_key)
        if ssg_hit.value is not nothing then
            give back {found: yes, value: ssg_hit.value}
        end
        set ssg_fallback to store_list_get(ssg_server.store, ssg_key)
        if ssg_fallback.found is yes then
            set ssg_server.store_index to collections.put(ssg_server.store_index, ssg_key, ssg_fallback.value)
        end
        give back ssg_fallback
    end
    to store_get(stg_entries, stg_key)
        if is_record(stg_entries) then
            give back server_store_get(stg_entries, stg_key)
        end
        give back store_list_get(stg_entries, stg_key)
    end
    to server_store_set(sss_server, sss_key, sss_value)
        if not is_record(sss_server) then
            give back sss_server
        end
        set sss_old to store_get(sss_server, sss_key)
        if not is_record(sss_server.store_index) or not is_number(sss_server.store_index_count) or length(sss_server.store) is not sss_server.store_index_count then
            set sss_server to store_index_sync(sss_server)
        end
        set sss_cache_ok to no
        if is_number(sss_server.store_bytes) and is_number(sss_server.store_bytes_count) then
            if sss_server.store_bytes_count is length(sss_server.store) and sss_server.store_bytes >= 0 then
                set sss_cache_ok to yes
            end
        end
        set sss_server.store to store_set(sss_server.store, sss_key, sss_value)
        set sss_server.store_index to collections.put(sss_server.store_index, sss_key, sss_value)
        set sss_server.store_index_count to length(sss_server.store)
        if sss_cache_ok is yes then
            if sss_old.found is yes then
                set sss_server.store_bytes to sss_server.store_bytes - byte_length(arg_text(sss_old.value))
            else
                set sss_server.store_bytes to sss_server.store_bytes + byte_length(arg_text(sss_key))
            end
            set sss_server.store_bytes to sss_server.store_bytes + byte_length(arg_text(sss_value))
            if sss_server.store_bytes < 0 then
                set sss_server.store_bytes to store_measure_bytes(sss_server.store)
            end
        else
            set sss_server.store_bytes to store_measure_bytes(sss_server.store)
        end
        set sss_server.store_bytes_count to length(sss_server.store)
        give back sss_server
    end
    to server_store_delete(ssd_server, ssd_key)
        if not is_record(ssd_server) then
            give back {server: ssd_server, existed: no}
        end
        set ssd_old to store_get(ssd_server, ssd_key)
        set ssd_deleted to store_delete(ssd_server.store, ssd_key)
        set ssd_server.store to ssd_deleted.entries
        if is_record(ssd_server.store_index) then
            set ssd_server.store_index to collections.put(ssd_server.store_index, ssd_key, nothing)
            set ssd_server.store_index_count to length(ssd_server.store)
        else
            set ssd_server to store_index_sync(ssd_server)
        end
        set ssd_server.store_bytes to store_measure_bytes(ssd_server.store)
        set ssd_server.store_bytes_count to length(ssd_server.store)
        give back {server: ssd_server, existed: ssd_deleted.existed}
    end
    to expires_sync(exy_server)
        if not is_record(exy_server) then
            give back exy_server
        end
        set exy_index to collections.defaultdict(nothing)
        set exy_min to nothing
        set exy_min_text to nothing
        if is_list(exy_server.expires) then
            for each exy_entry in exy_server.expires
                if is_record(exy_entry) and is_text(exy_entry.key) then
                    set exy_index to collections.put(exy_index, exy_entry.key, exy_entry.at)
                    if deadline_valid(exy_entry.at) is yes then
                        set exy_at_text to deadline_to_text(exy_entry.at)
                        if exy_at_text is not nothing then
                            if exy_min_text is nothing then
                                set exy_min_text to exy_at_text
                                set exy_min to exy_entry.at
                            else if compare_signed_int_text(exy_at_text, exy_min_text) < 0 then
                                set exy_min_text to exy_at_text
                                set exy_min to exy_entry.at
                            end
                        end
                    end
                end
            end
        end
        set exy_server.expires_index to exy_index
        set exy_server.expires_index_count to length(exy_server.expires)
        set exy_server.expires_min to exy_min
        give back exy_server
    end
    to expires_index_ready(exr_server)
        if not is_record(exr_server) then
            give back no
        end
        if not is_record(exr_server.expires_index) then
            give back no
        end
        if not is_number(exr_server.expires_index_count) then
            give back no
        end
        if not is_list(exr_server.expires) then
            give back no
        end
        if length(exr_server.expires) is not exr_server.expires_index_count then
            give back no
        end
        give back yes
    end
    to store_cached_bytes(scb_server)
        if is_record(scb_server) then
            if is_number(scb_server.store_bytes) and is_number(scb_server.store_bytes_count) then
                if is_list(scb_server.store) then
                    if length(scb_server.store) is scb_server.store_bytes_count and scb_server.store_bytes >= 0 then
                        give back scb_server.store_bytes
                    end
                end
            end
            give back store_measure_bytes(scb_server.store)
        end
        give back 0
    end
    to now_millis(nwm_server)
        if not is_record(nwm_server) then
            give back 0
        end
        if not is_number(nwm_server.clock) then
            give back 0
        end
        if not is_whole_number(nwm_server.clock) then
            give back 0
        end
        if nwm_server.clock <= 0 then
            give back 0
        end
        if nwm_server.clock > 9007199254740 then
            give back 9007199254740991
        end
        give back nwm_server.clock * 1000
    end
    to expire_index(exi_server, exi_key)
        if not is_record(exi_server) or not is_list(exi_server.expires) then
            give back nothing
        end
        set exi_i to 0
        while exi_i < length(exi_server.expires)
            set exi_entry to exi_server.expires[exi_i]
            if is_record(exi_entry) and exi_entry.key is exi_key then
                give back exi_i
            end
            set exi_i to exi_i + 1
        end
        give back nothing
    end
    to expire_at(exa_server, exa_key)
        if expires_index_ready(exa_server) is yes then
            set exa_hit to collections.get(exa_server.expires_index, exa_key)
            if exa_hit.value is nothing then
                give back nothing
            end
            if deadline_valid(exa_hit.value) is no then
                give back nothing
            end
            give back exa_hit.value
        end
        set exa_i to expire_index(exa_server, exa_key)
        if exa_i is nothing then
            give back nothing
        end
        set exa_entry to exa_server.expires[exa_i]
        if deadline_valid(exa_entry.at) is no then
            give back nothing
        end
        give back exa_entry.at
    end
    to expire_set(exs_server, exs_key, exs_at)
        set exs_list to []
        set exs_done to no
        if is_list(exs_server.expires) then
            for each exs_entry in exs_server.expires
                if is_record(exs_entry) and exs_entry.key is exs_key then
                    if exs_done is no then
                        set exs_list to push(exs_list, {key: exs_key, at: exs_at})
                        set exs_done to yes
                    end
                else
                    set exs_list to push(exs_list, exs_entry)
                end
            end
        end
        if exs_done is no then
            set exs_list to push(exs_list, {key: exs_key, at: exs_at})
        end
        set exs_server.expires to exs_list
        if is_record(exs_server.expires_index) then
            set exs_server.expires_index to collections.put(exs_server.expires_index, exs_key, exs_at)
            set exs_server.expires_index_count to length(exs_list)
            set exs_min to exs_server.expires_min
            set exs_min_text to nothing
            if deadline_valid(exs_min) is yes then
                set exs_min_text to deadline_to_text(exs_min)
            end
            set exs_at_text to deadline_to_text(exs_at)
            if deadline_valid(exs_at) is yes and exs_at_text is not nothing then
                if exs_min_text is nothing then
                    set exs_server.expires_min to exs_at
                else if compare_signed_int_text(exs_at_text, exs_min_text) < 0 then
                    set exs_server.expires_min to exs_at
                end
            end
        else
            set exs_server to expires_sync(exs_server)
        end
        give back exs_server
    end
    to expire_delete(exd_server, exd_key)
        set exd_list to []
        if is_list(exd_server.expires) then
            for each exd_entry in exd_server.expires
                if not is_record(exd_entry) or exd_entry.key is not exd_key then
                    set exd_list to push(exd_list, exd_entry)
                end
            end
        end
        set exd_server.expires to exd_list
        if is_record(exd_server.expires_index) then
            set exd_server.expires_index to collections.put(exd_server.expires_index, exd_key, nothing)
            set exd_server.expires_index_count to length(exd_list)
        else
            set exd_server to expires_sync(exd_server)
        end
        give back exd_server
    end
    to key_expired(kex_server, kex_key)
        set kex_at to expire_at(kex_server, kex_key)
        if kex_at is nothing then
            give back no
        end
        if deadline_is_expired(kex_at, now_millis(kex_server)) is yes then
            give back yes
        end
        give back no
    end
    to purge_expired(pge_server)
        if not is_record(pge_server) then
            give back pge_server
        end
        if not is_list(pge_server.expires) then
            set pge_server.expires to []
            set pge_server.expires_min to nothing
            give back pge_server
        end
        if length(pge_server.expires) is 0 then
            set pge_server.expires_min to nothing
            give back pge_server
        end
        set pge_now to now_millis(pge_server)
        if deadline_valid(pge_server.expires_min) is yes then
            if deadline_is_expired(pge_server.expires_min, pge_now) is no then
                give back pge_server
            end
        end
        set pge_keep to []
        set pge_changed to no
        set pge_min to nothing
        set pge_min_text to nothing
        for each pge_entry in pge_server.expires
            set pge_drop to no
            if not is_record(pge_entry) or not is_text(pge_entry.key) or deadline_valid(pge_entry.at) is no then
                set pge_drop to yes
            else if deadline_is_expired(pge_entry.at, pge_now) is yes then
                set pge_deleted to server_store_delete(pge_server, pge_entry.key)
                set pge_server to pge_deleted.server
                if pge_deleted.existed is yes then
                    set pge_versions to []
                    set pge_vdone to no
                    if is_list(pge_server.versions) then
                        for each pge_vitem in pge_server.versions
                            if pge_vitem.key is pge_entry.key then
                                if pge_vdone is no then
                                    set pge_vnext to 1
                                    if is_number(pge_vitem.version) then
                                        set pge_vnext to pge_vitem.version + 1
                                    end
                                    set pge_versions to push(pge_versions, {key: pge_entry.key, version: pge_vnext})
                                    set pge_vdone to yes
                                end
                            else
                                set pge_versions to push(pge_versions, pge_vitem)
                            end
                        end
                    end
                    if pge_vdone is no then
                        set pge_versions to push(pge_versions, {key: pge_entry.key, version: 1})
                    end
                    set pge_server.versions to pge_versions
                    set pge_server.dirty to pge_server.dirty + 1
                end
                set pge_drop to yes
            else if store_get(pge_server, pge_entry.key).found is no then
                set pge_drop to yes
            end
            if pge_drop is yes then
                set pge_changed to yes
            else
                set pge_keep to push(pge_keep, pge_entry)
                set pge_at_text to deadline_to_text(pge_entry.at)
                if pge_at_text is not nothing then
                    if pge_min_text is nothing then
                        set pge_min_text to pge_at_text
                        set pge_min to pge_entry.at
                    else if compare_signed_int_text(pge_at_text, pge_min_text) < 0 then
                        set pge_min_text to pge_at_text
                        set pge_min to pge_entry.at
                    end
                end
            end
        end
        if pge_changed is yes then
            set pge_server.expires to pge_keep
            set pge_server to expires_sync(pge_server)
        else
            set pge_server.expires_min to pge_min
        end
        give back pge_server
    end
    to expiry_deadline(edl_mode, edl_value, edl_now)
        set edl_result to deadline_from_mode(edl_mode, edl_value, edl_now)
        if edl_result.ok is no then
            give back nothing
        end
        give back deadline_store_value(edl_result.text)
    end
    to deadline_in_int64(dli_at)
        if is_text(dli_at) then
            if parse_int64_text(dli_at) is nothing then
                give back no
            end
            give back yes
        end
        if not is_number(dli_at) then
            give back no
        end
        if not is_whole_number(dli_at) then
            give back no
        end
        if dli_at > 9007199254740991 then
            give back no
        end
        if dli_at < -9007199254740991 then
            give back no
        end
        give back yes
    end
    to expire_apply(exa_server, exa_key, exa_at, exa_mode)
        set exa_found to store_get(exa_server, exa_key)
        if exa_found.found is no then
            give back {server: exa_server, response: encode_integer(0)}
        end
        set exa_current to expire_at(exa_server, exa_key)
        set exa_ok to yes
        if exa_mode is "NX" then
            if exa_current is not nothing then
                set exa_ok to no
            end
        else if exa_mode is "XX" then
            if exa_current is nothing then
                set exa_ok to no
            end
        else if exa_mode is "GT" then
            if exa_current is nothing then
                set exa_ok to no
            else if deadline_compare_values(exa_at, exa_current) <= 0 then
                set exa_ok to no
            end
        else if exa_mode is "LT" then
            if exa_current is nothing then
                set exa_ok to yes
            else if deadline_compare_values(exa_at, exa_current) >= 0 then
                set exa_ok to no
            end
        end
        if exa_ok is no then
            give back {server: exa_server, response: encode_integer(0)}
        end
        if deadline_is_expired(exa_at, now_millis(exa_server)) is yes then
            set exa_deleted to server_store_delete(exa_server, exa_key)
            set exa_server to exa_deleted.server
            if exa_deleted.existed is yes then
                set exa_server to touch_key(exa_server, exa_key)
            end
            set exa_server to expire_delete(exa_server, exa_key)
        else
            set exa_server to expire_set(exa_server, exa_key, exa_at)
            set exa_server to touch_key(exa_server, exa_key)
        end
        give back {server: exa_server, response: encode_integer(1)}
    end
    to bracket_parse_atom(bpa_pattern, bpa_index, bpa_plen)
        if bpa_index < 0 or bpa_index >= bpa_plen then
            give back {ok: no, char: "", next: bpa_index, ord: nothing}
        end
        set bpa_char to char_at(bpa_pattern, bpa_index)
        set bpa_next to bpa_index + 1
        if bpa_char is "\\" then
            if bpa_next >= bpa_plen then
                give back {ok: no, char: "", next: bpa_plen, ord: nothing}
            end
            set bpa_char to char_at(bpa_pattern, bpa_next)
            set bpa_next to bpa_next + 1
        end
        give back {ok: yes, char: bpa_char, next: bpa_next, ord: utf8_char_ord(bpa_char)}
    end
    to bracket_match_budgeted(brm_pattern, brm_start, brm_char, brm_budget)
        set brm_steps to 0
        set brm_limit to MAX_GLOB_STEPS
        if is_number(brm_budget) then
            if brm_budget < 0 then
                set brm_limit to 0
            else if brm_budget < brm_limit then
                set brm_limit to floor(brm_budget)
            end
        end
        if brm_limit <= 0 then
            give back {matched: no, next: brm_start, invalid: no, steps: 0, exhausted: yes}
        end
        set brm_plen to length(brm_pattern)
        if brm_start < 0 or brm_start >= brm_plen then
            give back {matched: no, next: brm_start, invalid: yes, steps: 0, exhausted: no}
        end
        if char_at(brm_pattern, brm_start) is not "[" then
            give back {matched: no, next: brm_start, invalid: yes, steps: 0, exhausted: no}
        end
        set brm_i to brm_start + 1
        set brm_negate to no
        if brm_i < brm_plen then
            set brm_neg to char_at(brm_pattern, brm_i)
            if brm_neg is "^" or brm_neg is "!" then
                set brm_negate to yes
                set brm_i to brm_i + 1
            end
        end
        set brm_found to no
        set brm_closed to no
        set brm_members to 0
        set brm_target_ord to utf8_char_ord(brm_char)
        set brm_guard to 0
        while brm_i < brm_plen and brm_guard < MAX_GLOB_BRACKET_CHARS
            set brm_guard to brm_guard + 1
            set brm_steps to brm_steps + 1
            if brm_steps > brm_limit then
                give back {matched: no, next: brm_start, invalid: no, steps: brm_steps, exhausted: yes}
            end
            set brm_c to char_at(brm_pattern, brm_i)
            if brm_c is "]" and brm_members > 0 then
                set brm_closed to yes
                set brm_i to brm_i + 1
                break
            end
            set brm_atom to bracket_parse_atom(brm_pattern, brm_i, brm_plen)
            if brm_atom.ok is no then
                give back {matched: no, next: brm_plen, invalid: yes, steps: brm_steps, exhausted: no}
            end
            set brm_atom_end to brm_atom.next
            set brm_range_end to nothing
            set brm_has_dash to no
            if brm_atom_end < brm_plen then
                if char_at(brm_pattern, brm_atom_end) is "-" then
                    set brm_has_dash to yes
                end
            end
            if brm_has_dash is yes then
                set brm_range_ok to no
                if brm_atom_end + 1 < brm_plen then
                    if char_at(brm_pattern, brm_atom_end + 1) is not "]" then
                        set brm_range_ok to yes
                    end
                end
                if brm_range_ok is yes then
                    set brm_high to bracket_parse_atom(brm_pattern, brm_atom_end + 1, brm_plen)
                    if brm_high.ok is yes then
                        set brm_range_end to brm_high.next
                        set brm_low_ord to brm_atom.ord
                        set brm_high_ord to brm_high.ord
                        if brm_low_ord is not nothing and brm_high_ord is not nothing and brm_target_ord is not nothing then
                            if brm_low_ord > brm_high_ord then
                                set brm_swap to brm_low_ord
                                set brm_low_ord to brm_high_ord
                                set brm_high_ord to brm_swap
                            end
                            if brm_target_ord >= brm_low_ord and brm_target_ord <= brm_high_ord then
                                set brm_found to yes
                            end
                        end
                        set brm_members to brm_members + 1
                        set brm_i to brm_range_end
                        skip
                    end
                end
            end
            if brm_atom.char is brm_char then
                set brm_found to yes
            end
            set brm_members to brm_members + 1
            set brm_i to brm_atom_end
        end
        if brm_closed is no then
            give back {matched: no, next: brm_plen, invalid: yes, steps: brm_steps, exhausted: no}
        end
        if brm_members is 0 then
            give back {matched: no, next: brm_i, invalid: yes, steps: brm_steps, exhausted: no}
        end
        if brm_negate is yes then
            set brm_found to not brm_found
        end
        give back {matched: brm_found, next: brm_i, invalid: no, steps: brm_steps, exhausted: no}
    end
    to bracket_match(brm_pattern, brm_start, brm_char)
        set brm_result to bracket_match_budgeted(brm_pattern, brm_start, brm_char, MAX_GLOB_STEPS)
        give back {matched: brm_result.matched, next: brm_result.next, invalid: brm_result.invalid}
    end
    to glob_match_budgeted(glm_pattern, glm_text, glm_budget)
        if not is_text(glm_pattern) or not is_text(glm_text) then
            give back {matched: no, steps: 0, exhausted: no}
        end
        if byte_length(glm_pattern) > MAX_GLOB_BYTES or byte_length(glm_text) > MAX_GLOB_BYTES then
            give back {matched: no, steps: 0, exhausted: yes}
        end
        set glm_limit to MAX_GLOB_STEPS
        if is_number(glm_budget) then
            if glm_budget < 0 then
                set glm_limit to 0
            else if glm_budget < glm_limit then
                set glm_limit to floor(glm_budget)
            end
        end
        set glm_p to 0
        set glm_t to 0
        set glm_star to nothing
        set glm_mark to 0
        set glm_plen to length(glm_pattern)
        set glm_tlen to length(glm_text)
        set glm_steps to 0
        while glm_t < glm_tlen
            set glm_steps to glm_steps + 1
            if glm_steps > glm_limit then
                give back {matched: no, steps: glm_steps, exhausted: yes}
            end
            set glm_matched to no
            set glm_advance to 1
            if glm_p < glm_plen then
                set glm_char to char_at(glm_pattern, glm_p)
                if glm_char is "*" then
                    while glm_p < glm_plen
                        if char_at(glm_pattern, glm_p) is not "*" then
                            break
                        end
                        set glm_steps to glm_steps + 1
                        if glm_steps > glm_limit then
                            give back {matched: no, steps: glm_steps, exhausted: yes}
                        end
                        set glm_p to glm_p + 1
                    end
                    if glm_p >= glm_plen then
                        give back {matched: yes, steps: glm_steps, exhausted: no}
                    end
                    set glm_star to glm_p - 1
                    set glm_mark to glm_t
                    skip
                else if glm_char is "?" then
                    set glm_matched to yes
                else if glm_char is "[" then
                    set glm_bracket_budget to glm_limit - glm_steps
                    if glm_bracket_budget < 0 then
                        set glm_bracket_budget to 0
                    end
                    set glm_class to bracket_match_budgeted(glm_pattern, glm_p, char_at(glm_text, glm_t), glm_bracket_budget)
                    set glm_steps to glm_steps + glm_class.steps
                    if glm_class.exhausted is yes or glm_steps > glm_limit then
                        give back {matched: no, steps: glm_steps, exhausted: yes}
                    end
                    if glm_class.invalid is yes then
                        give back {matched: no, steps: glm_steps, exhausted: no}
                    end
                    set glm_matched to glm_class.matched
                    set glm_advance to glm_class.next - glm_p
                    if glm_advance < 1 then
                        set glm_advance to 1
                    end
                else if glm_char is "\\" then
                    if glm_p + 1 >= glm_plen then
                        give back {matched: no, steps: glm_steps, exhausted: no}
                    end
                    set glm_p to glm_p + 1
                    if char_at(glm_pattern, glm_p) is char_at(glm_text, glm_t) then
                        set glm_matched to yes
                    end
                else
                    if glm_char is char_at(glm_text, glm_t) then
                        set glm_matched to yes
                    end
                end
            end
            if glm_matched is yes then
                set glm_p to glm_p + glm_advance
                set glm_t to glm_t + 1
            else if glm_star is not nothing then
                set glm_p to glm_star + 1
                set glm_mark to glm_mark + 1
                set glm_t to glm_mark
            else
                give back {matched: no, steps: glm_steps, exhausted: no}
            end
        end
        while glm_p < glm_plen
            if char_at(glm_pattern, glm_p) is not "*" then
                break
            end
            set glm_steps to glm_steps + 1
            if glm_steps > glm_limit then
                give back {matched: no, steps: glm_steps, exhausted: yes}
            end
            set glm_p to glm_p + 1
        end
        if glm_p is glm_plen then
            give back {matched: yes, steps: glm_steps, exhausted: no}
        end
        give back {matched: no, steps: glm_steps, exhausted: no}
    end
    to glob_match(glm_pattern, glm_text)
        set glm_result to glob_match_budgeted(glm_pattern, glm_text, MAX_GLOB_STEPS)
        give back glm_result.matched
    end
    to version_get(vgt_server, vgt_key)
        if not is_record(vgt_server) or not is_list(vgt_server.versions) then
            give back 0
        end
        for each vgt_entry in vgt_server.versions
            if vgt_entry.key is vgt_key then
                if is_number(vgt_entry.version) then
                    give back vgt_entry.version
                end
                give back 0
            end
        end
        give back 0
    end
    to version_present(vpr_server, vpr_key)
        if not is_record(vpr_server) or not is_list(vpr_server.versions) then
            give back no
        end
        for each vpr_entry in vpr_server.versions
            if vpr_entry.key is vpr_key then
                give back yes
            end
        end
        give back no
    end
    to version_epoch(vpe_server)
        if not is_record(vpe_server) then
            give back 0
        end
        if is_number(vpe_server.version_epoch) then
            give back vpe_server.version_epoch
        end
        give back 0
    end
    to version_set(vst_server, vst_key, vst_version)
        set vst_versions to []
        set vst_done to no
        if is_list(vst_server.versions) then
            for each vst_entry in vst_server.versions
                if vst_entry.key is vst_key then
                    if vst_done is no then
                        set vst_versions to push(vst_versions, {key: vst_key, version: vst_version})
                        set vst_done to yes
                    end
                else
                    set vst_versions to push(vst_versions, vst_entry)
                end
            end
        end
        if vst_done is no then
            set vst_versions to push(vst_versions, {key: vst_key, version: vst_version})
        end
        set vst_total_bytes to 0
        set vst_start to length(vst_versions)
        set vst_kept to 0
        while vst_start > 0
            set vst_candidate to vst_versions[vst_start - 1]
            set vst_candidate_bytes to byte_length(arg_text(vst_candidate.key)) + 32
            if vst_kept >= MAX_VERSION_ENTRIES then
                break
            end
            if vst_kept > 0 and vst_total_bytes + vst_candidate_bytes > MAX_VERSION_BYTES then
                break
            end
            set vst_total_bytes to vst_total_bytes + vst_candidate_bytes
            set vst_kept to vst_kept + 1
            set vst_start to vst_start - 1
        end
        if vst_start > 0 then
            set vst_versions to skip(vst_versions, vst_start)
            // Record that at least one version entry was evicted so WATCH can
            // fail closed instead of silently missing a write/eviction cycle.
            set vst_server.version_epoch to version_epoch(vst_server) + 1
        end
        set vst_server.versions to vst_versions
        give back vst_server
    end
    to touch_key(tch_server, tch_key)
        set tch_version to version_get(tch_server, tch_key) + 1
        set tch_server to version_set(tch_server, tch_key, tch_version)
        set tch_server.dirty to tch_server.dirty + 1
        give back tch_server
    end
    to store_write_result(stw_server, stw_key, stw_value)
        if not is_record(stw_server) then
            give back {ok: no, server: stw_server, message: "server is not an object"}
        end
        if not is_number(stw_server.store_bytes) or not is_number(stw_server.store_bytes_count) or length(stw_server.store) is not stw_server.store_bytes_count then
            set stw_server to store_index_sync(stw_server)
        end
        set stw_capacity to store_can_write(stw_server, stw_key, stw_value)
        if stw_capacity.ok is no then
            set stw_server to bump_stat(stw_server, "errors", 1)
            give back {ok: no, server: stw_server, message: stw_capacity.message}
        end
        set stw_server to server_store_set(stw_server, stw_key, stw_value)
        set stw_server to touch_key(stw_server, stw_key)
        give back {ok: yes, server: stw_server, message: ""}
    end
    to store_write(stw_server, stw_key, stw_value)
        set stw_result to store_write_result(stw_server, stw_key, stw_value)
        give back stw_result.server
    end
    to bump_stat(bst_server, bst_name, bst_amount)
        set bst_stats to bst_server.stats
        if bst_name is "accepted" then
            set bst_stats.accepted to bst_stats.accepted + bst_amount
        else if bst_name is "closed" then
            set bst_stats.closed to bst_stats.closed + bst_amount
        else if bst_name is "commands" then
            set bst_stats.commands to bst_stats.commands + bst_amount
        else if bst_name is "errors" then
            set bst_stats.errors to bst_stats.errors + bst_amount
        else if bst_name is "bytes_in" then
            set bst_stats.bytes_in to bst_stats.bytes_in + bst_amount
        else if bst_name is "bytes_out" then
            set bst_stats.bytes_out to bst_stats.bytes_out + bst_amount
        else if bst_name is "rejected" then
            set bst_stats.rejected to bst_stats.rejected + bst_amount
        else if bst_name is "events" then
            set bst_stats.events to bst_stats.events + bst_amount
        else if bst_name is "ticks" then
            set bst_stats.ticks to bst_stats.ticks + bst_amount
        else if bst_name is "idle_closed" then
            set bst_stats.idle_closed to bst_stats.idle_closed + bst_amount
        else if bst_name is "shutdowns" then
            set bst_stats.shutdowns to bst_stats.shutdowns + bst_amount
        else if bst_name is "reads" then
            set bst_stats.reads to bst_stats.reads + bst_amount
        else if bst_name is "writes" then
            set bst_stats.writes to bst_stats.writes + bst_amount
        else if bst_name is "partial_writes" then
            set bst_stats.partial_writes to bst_stats.partial_writes + bst_amount
        else if bst_name is "listener_accepts" then
            set bst_stats.listener_accepts to bst_stats.listener_accepts + bst_amount
        else if bst_name is "listener_rejects" then
            set bst_stats.listener_rejects to bst_stats.listener_rejects + bst_amount
        else if bst_name is "rounds" then
            set bst_stats.rounds to bst_stats.rounds + bst_amount
        else if bst_name is "saves" then
            set bst_stats.saves to bst_stats.saves + bst_amount
        else if bst_name is "loads" then
            set bst_stats.loads to bst_stats.loads + bst_amount
        else if bst_name is "aof_appends" then
            set bst_stats.aof_appends to bst_stats.aof_appends + bst_amount
        else if bst_name is "aof_replayed" then
            set bst_stats.aof_replayed to bst_stats.aof_replayed + bst_amount
        else if bst_name is "aof_recovered" then
            set bst_stats.aof_recovered to bst_stats.aof_recovered + bst_amount
        else if bst_name is "transactions" then
            set bst_stats.transactions to bst_stats.transactions + bst_amount
        else if bst_name is "watch_conflicts" then
            set bst_stats.watch_conflicts to bst_stats.watch_conflicts + bst_amount
        end
        set bst_server.stats to bst_stats
        give back bst_server
    end
    to empty_stats()
        give back {accepted: 0, closed: 0, commands: 0, errors: 0, bytes_in: 0, bytes_out: 0, rejected: 0, events: 0, ticks: 0, idle_closed: 0, shutdowns: 0, reads: 0, writes: 0, partial_writes: 0, listener_accepts: 0, listener_rejects: 0, rounds: 0, saves: 0, loads: 0, aof_appends: 0, aof_replayed: 0, aof_recovered: 0, transactions: 0, watch_conflicts: 0}
    end
    to bounded_limit(rbl_value, rbl_fallback, rbl_upper)
        if is_whole_number(rbl_value) then
            if rbl_value > 0 and rbl_value <= rbl_upper then
                give back floor(rbl_value)
            end
        end
        give back rbl_fallback
    end
    to key_limit(kli_server)
        if not is_record(kli_server) then
            give back DEFAULT_MAX_KEYS
        end
        give back bounded_limit(kli_server.max_keys, DEFAULT_MAX_KEYS, 1000000)
    end
    to store_byte_limit(sbl_server)
        if not is_record(sbl_server) then
            give back DEFAULT_MAX_STORE_BYTES
        end
        give back bounded_limit(sbl_server.max_store_bytes, DEFAULT_MAX_STORE_BYTES, 536870912)
    end
    to queue_limit(qli_server)
        if not is_record(qli_server) then
            give back DEFAULT_MAX_QUEUED
        end
        give back bounded_limit(qli_server.max_queued, DEFAULT_MAX_QUEUED, 100000)
    end
    to command_queued_bytes(cqb_command)
        set cqb_total to 0
        if not is_list(cqb_command) then
            give back 0
        end
        for each cqb_arg in cqb_command
            set cqb_total to cqb_total + byte_length(arg_text(cqb_arg)) + 16
        end
        give back cqb_total
    end
    to client_queued_bytes(clb_client)
        set clb_total to 0
        if not is_record(clb_client) then
            give back 0
        end
        if not is_list(clb_client.queued) then
            give back 0
        end
        for each clb_command in clb_client.queued
            set clb_total to clb_total + command_queued_bytes(clb_command)
        end
        give back clb_total
    end
    to watch_limit(wli_server)
        if not is_record(wli_server) then
            give back DEFAULT_MAX_WATCH_KEYS
        end
        give back bounded_limit(wli_server.max_watched, DEFAULT_MAX_WATCH_KEYS, 1000000)
    end
    to watched_bytes(wby_watched)
        set wby_total to 0
        if not is_list(wby_watched) then
            give back 0
        end
        for each wby_entry in wby_watched
            if is_record(wby_entry) and is_text(wby_entry.key) then
                set wby_total to wby_total + byte_length(wby_entry.key)
            end
        end
        give back wby_total
    end
    to aof_byte_limit(abl_server)
        if not is_record(abl_server) then
            give back DEFAULT_MAX_AOF_BYTES
        end
        give back bounded_limit(abl_server.max_aof_bytes, DEFAULT_MAX_AOF_BYTES, 536870912)
    end
    to store_total_bytes(stb_server)
        set stb_total to 0
        if not is_record(stb_server) or not is_list(stb_server.store) then
            give back 0
        end
        for each stb_entry in stb_server.store
            set stb_total to stb_total + byte_length(arg_text(stb_entry.key))
            set stb_total to stb_total + byte_length(arg_text(stb_entry.value))
        end
        give back stb_total
    end
    to store_can_write_size(scs_server, scs_key, scs_value_len)
        if not is_record(scs_server) then
            give back {ok: no, message: "server is not an object"}
        end
        set scs_found to store_get(scs_server, scs_key)
        set scs_keys to length(scs_server.store)
        if scs_found.found is no then
            set scs_keys to scs_keys + 1
        end
        if scs_keys > key_limit(scs_server) then
            give back {ok: no, message: "maximum number of keys reached"}
        end
        set scs_old_bytes to 0
        if scs_found.found is yes then
            set scs_old_bytes to byte_length(arg_text(scs_found.value))
        end
        set scs_bytes to store_cached_bytes(scs_server) - scs_old_bytes + scs_value_len
        if scs_found.found is no then
            set scs_bytes to scs_bytes + byte_length(arg_text(scs_key))
        end
        if scs_bytes > store_byte_limit(scs_server) then
            give back {ok: no, message: "store byte limit exceeded"}
        end
        give back {ok: yes, message: ""}
    end
    to store_can_write(scw_server, scw_key, scw_value)
        give back store_can_write_size(scw_server, scw_key, byte_length(arg_text(scw_value)))
    end
    to new_server(nsv_marker)
        give back {store: [], store_index: collections.defaultdict(nothing), store_index_count: 0, store_bytes: 0, store_bytes_count: 0, clients: [], listeners: [], versions: [], version_epoch: 0, expires: [], expires_index: collections.defaultdict(nothing), expires_index_count: 0, expires_min: nothing, next_client: 1, next_listener: 1, max_input: DEFAULT_MAX_INPUT, max_aggregate_input: DEFAULT_MAX_AGGREGATE_INPUT, max_output: DEFAULT_MAX_OUTPUT, max_clients: DEFAULT_MAX_CLIENTS, idle_timeout: DEFAULT_IDLE_TIMEOUT, clock: 0, shutting_down: no, version: SERVER_VERSION, persistence_path: nothing, aof_path: nothing, aof_bytes_path: nothing, aof_bytes: 0, aof_auto: no, last_saved: 0, last_load: 0, dirty: 0, max_value_size: DEFAULT_MAX_VALUE_SIZE, auth_password: nothing, snapshot_key: nothing, persistence_base: ".", max_keys: DEFAULT_MAX_KEYS, max_store_bytes: DEFAULT_MAX_STORE_BYTES, max_queued: DEFAULT_MAX_QUEUED, max_watched: DEFAULT_MAX_WATCH_KEYS, max_aof_bytes: DEFAULT_MAX_AOF_BYTES, stats: empty_stats(), random_calls: 0}
    end
    to configure_server(cfs_server, cfs_options)
        if not is_record(cfs_server) then
            give back {ok: no, server: cfs_server, message: "server is not an object"}
        end
        if not is_record(cfs_options) then
            give back {ok: no, server: cfs_server, message: "options are not an object"}
        end
        set cfs_max_input to cfs_server.max_input
        set cfs_max_output to cfs_server.max_output
        set cfs_max_clients to cfs_server.max_clients
        set cfs_max_aggregate_input to cfs_server.max_aggregate_input
        set cfs_idle_timeout to cfs_server.idle_timeout
        if cfs_options.max_input is not nothing then
            if not is_whole_number(cfs_options.max_input) then
                give back {ok: no, server: cfs_server, message: "max_input must be a non-negative integer"}
            end
            if cfs_options.max_input < 0 or cfs_options.max_input > 134217728 then
                give back {ok: no, server: cfs_server, message: "max_input must be a non-negative integer within bounds"}
            end
            set cfs_max_input to cfs_options.max_input
        end
        if cfs_options.max_output is not nothing then
            if not is_whole_number(cfs_options.max_output) then
                give back {ok: no, server: cfs_server, message: "max_output must be a non-negative integer"}
            end
            if cfs_options.max_output < 0 or cfs_options.max_output > 134217728 then
                give back {ok: no, server: cfs_server, message: "max_output must be a non-negative integer within bounds"}
            end
            set cfs_max_output to cfs_options.max_output
        end
        if cfs_options.max_aggregate_input is not nothing then
            if not is_whole_number(cfs_options.max_aggregate_input) then
                give back {ok: no, server: cfs_server, message: "max_aggregate_input must be a non-negative integer"}
            end
            if cfs_options.max_aggregate_input < 0 or cfs_options.max_aggregate_input > 1073741824 then
                give back {ok: no, server: cfs_server, message: "max_aggregate_input must be a non-negative integer within bounds"}
            end
            set cfs_max_aggregate_input to cfs_options.max_aggregate_input
        end
        if cfs_options.max_clients is not nothing then
            if not is_whole_number(cfs_options.max_clients) then
                give back {ok: no, server: cfs_server, message: "max_clients must be a non-negative integer"}
            end
            if cfs_options.max_clients < 0 or cfs_options.max_clients > 100000 then
                give back {ok: no, server: cfs_server, message: "max_clients must be a non-negative integer within bounds"}
            end
            set cfs_max_clients to cfs_options.max_clients
        end
        if cfs_options.idle_timeout is not nothing then
            if not is_whole_number(cfs_options.idle_timeout) then
                give back {ok: no, server: cfs_server, message: "idle_timeout must be a non-negative integer"}
            end
            if cfs_options.idle_timeout < 0 or cfs_options.idle_timeout > 86400 then
                give back {ok: no, server: cfs_server, message: "idle_timeout must be a non-negative integer within bounds"}
            end
            set cfs_idle_timeout to cfs_options.idle_timeout
        end
        if cfs_options.max_value_size is not nothing then
            if not is_whole_number(cfs_options.max_value_size) or cfs_options.max_value_size <= 0 or cfs_options.max_value_size > MAX_STRING_SIZE then
                give back {ok: no, server: cfs_server, message: "max_value_size must be a positive integer within the string limit"}
            end
            set cfs_server.max_value_size to cfs_options.max_value_size
        end
        if cfs_options.auth_password is not nothing then
            if not is_text(cfs_options.auth_password) then
                give back {ok: no, server: cfs_server, message: "auth_password must be text"}
            end
            if trim(cfs_options.auth_password) is "" then
                give back {ok: no, server: cfs_server, message: "auth_password must not be empty or whitespace-only"}
            end
            if byte_length(cfs_options.auth_password) > MAX_SECRET_BYTES then
                give back {ok: no, server: cfs_server, message: "auth_password is too long"}
            end
            set cfs_server.auth_password to cfs_options.auth_password
        end
        if cfs_options.requirepass is not nothing then
            if not is_text(cfs_options.requirepass) then
                give back {ok: no, server: cfs_server, message: "requirepass must be text"}
            end
            if trim(cfs_options.requirepass) is "" then
                give back {ok: no, server: cfs_server, message: "requirepass must not be empty or whitespace-only"}
            end
            if byte_length(cfs_options.requirepass) > MAX_SECRET_BYTES then
                give back {ok: no, server: cfs_server, message: "requirepass is too long"}
            end
            set cfs_server.auth_password to cfs_options.requirepass
        end
        if cfs_options.max_keys is not nothing then
            if not is_whole_number(cfs_options.max_keys) or cfs_options.max_keys <= 0 or cfs_options.max_keys > 1000000 then
                give back {ok: no, server: cfs_server, message: "max_keys must be a positive integer within bounds"}
            end
            set cfs_server.max_keys to cfs_options.max_keys
        end
        if cfs_options.max_store_bytes is not nothing then
            if not is_whole_number(cfs_options.max_store_bytes) or cfs_options.max_store_bytes <= 0 or cfs_options.max_store_bytes > 536870912 then
                give back {ok: no, server: cfs_server, message: "max_store_bytes must be a positive integer within bounds"}
            end
            set cfs_server.max_store_bytes to cfs_options.max_store_bytes
        end
        if cfs_options.max_queued is not nothing then
            if not is_whole_number(cfs_options.max_queued) or cfs_options.max_queued <= 0 or cfs_options.max_queued > 100000 then
                give back {ok: no, server: cfs_server, message: "max_queued must be a positive integer within bounds"}
            end
            set cfs_server.max_queued to cfs_options.max_queued
        end
        if cfs_options.max_watched is not nothing then
            if not is_whole_number(cfs_options.max_watched) or cfs_options.max_watched <= 0 or cfs_options.max_watched > 1000000 then
                give back {ok: no, server: cfs_server, message: "max_watched must be a positive integer within bounds"}
            end
            set cfs_server.max_watched to cfs_options.max_watched
        end
        if cfs_options.max_aof_bytes is not nothing then
            if not is_whole_number(cfs_options.max_aof_bytes) or cfs_options.max_aof_bytes <= 0 or cfs_options.max_aof_bytes > 536870912 then
                give back {ok: no, server: cfs_server, message: "max_aof_bytes must be a positive integer within bounds"}
            end
            set cfs_server.max_aof_bytes to cfs_options.max_aof_bytes
        end
        if cfs_options.persistence_base is not nothing then
            if not is_text(cfs_options.persistence_base) or trim(cfs_options.persistence_base) is "" then
                give back {ok: no, server: cfs_server, message: "persistence_base must be text"}
            end
            if path_is_safe(cfs_options.persistence_base) is no then
                give back {ok: no, server: cfs_server, message: "unsafe persistence_base: " + path_safety_message(cfs_options.persistence_base)}
            end
            set cfs_server.persistence_base to cfs_options.persistence_base
        end
        if cfs_options.snapshot_key is not nothing then
            if not is_text(cfs_options.snapshot_key) then
                give back {ok: no, server: cfs_server, message: "snapshot_key must be text"}
            end
            if trim(cfs_options.snapshot_key) is "" then
                give back {ok: no, server: cfs_server, message: "snapshot_key must not be empty or whitespace-only"}
            end
            if byte_length(cfs_options.snapshot_key) > MAX_SECRET_BYTES then
                give back {ok: no, server: cfs_server, message: "snapshot_key is too long"}
            end
            set cfs_server.snapshot_key to cfs_options.snapshot_key
        end
        set cfs_server.max_input to cfs_max_input
        set cfs_server.max_aggregate_input to cfs_max_aggregate_input
        set cfs_server.max_output to cfs_max_output
        set cfs_server.max_clients to cfs_max_clients
        set cfs_server.idle_timeout to cfs_idle_timeout
        give back {ok: yes, server: cfs_server, message: ""}
    end
    to client_index(cli_server, cli_id)
        if not is_record(cli_server) or not is_list(cli_server.clients) then
            give back nothing
        end
        set cli_i to 0
        while cli_i < length(cli_server.clients)
            if cli_server.clients[cli_i].id is cli_id then
                give back cli_i
            end
            set cli_i to cli_i + 1
        end
        give back nothing
    end
    to client_find(clf_server, clf_id)
        set clf_index to client_index(clf_server, clf_id)
        if clf_index is nothing then
            give back nothing
        end
        give back clf_server.clients[clf_index]
    end
    to replace_client(rpc_server, rpc_id, rpc_client)
        set rpc_clients to []
        if is_list(rpc_server.clients) then
            for each rpc_entry in rpc_server.clients
                if rpc_entry.id is rpc_id then
                    set rpc_clients to push(rpc_clients, rpc_client)
                else
                    set rpc_clients to push(rpc_clients, rpc_entry)
                end
            end
        end
        set rpc_server.clients to rpc_clients
        give back rpc_server
    end
    to accept_client(acc_server, acc_id)
        set acc_client_id to acc_id
        set acc_auto to no
        if acc_client_id is nothing then
            set acc_client_id to acc_server.next_client
            set acc_auto to yes
        end
        if not is_whole_number(acc_client_id) then
            give back {ok: no, server: acc_server, client: nothing, message: "client id must be an integer"}
        end
        if acc_client_id < 1 then
            give back {ok: no, server: acc_server, client: nothing, message: "client id must be a positive integer"}
        end
        if client_index(acc_server, acc_client_id) is not nothing then
            give back {ok: no, server: acc_server, client: nothing, message: "client " + to_text(acc_client_id) + " is already connected"}
        end
        if acc_server.shutting_down is yes then
            set acc_server to bump_stat(acc_server, "rejected", 1)
            give back {ok: no, server: acc_server, client: nothing, message: "server is shutting down"}
        end
        if is_number(acc_server.max_clients) then
            if acc_server.max_clients > 0 then
                if length(acc_server.clients) >= acc_server.max_clients then
                    set acc_server to bump_stat(acc_server, "rejected", 1)
                    give back {ok: no, server: acc_server, client: nothing, message: "maximum number of clients reached"}
                end
            end
        end
        set acc_client to {id: acc_client_id, input: "", output: "", requests: 0, bytes_in: 0, bytes_out: 0, name: "", peer: "", listener: nothing, lib_name: "", lib_ver: "", created: acc_server.clock, last_active: acc_server.clock, closing: no, multi: no, queued: [], watched: [], authenticated: no}
        set acc_clients to acc_server.clients
        set acc_clients to push(acc_clients, acc_client)
        set acc_server.clients to acc_clients
        set acc_server to bump_stat(acc_server, "accepted", 1)
        if acc_auto is yes then
            set acc_server.next_client to acc_client_id + 1
        else if acc_client_id >= acc_server.next_client then
            set acc_server.next_client to acc_client_id + 1
        end
        give back {ok: yes, server: acc_server, client: acc_client, message: ""}
    end
    to close_client(cls_server, cls_id)
        set cls_client to client_find(cls_server, cls_id)
        if cls_client is nothing then
            give back {ok: no, server: cls_server, client: nothing, message: "client " + to_text(cls_id) + " is not connected"}
        end
        set cls_clients to []
        for each cls_entry in cls_server.clients
            if cls_entry.id is not cls_id then
                set cls_clients to push(cls_clients, cls_entry)
            end
        end
        set cls_server.clients to cls_clients
        set cls_server to bump_stat(cls_server, "closed", 1)
        give back {ok: yes, server: cls_server, client: cls_client, message: ""}
    end
    to take_output(tko_server, tko_id)
        set tko_client to client_find(tko_server, tko_id)
        if tko_client is nothing then
            give back {ok: no, server: tko_server, data: "", message: "client " + to_text(tko_id) + " is not connected"}
        end
        set tko_data to tko_client.output
        set tko_client.output to ""
        if tko_data is not "" then
            set tko_server to bump_stat(tko_server, "bytes_out", byte_length(tko_data))
            set tko_client.bytes_out to tko_client.bytes_out + byte_length(tko_data)
        end
        if tko_client.closing is yes then
            set tko_closed to close_client(tko_server, tko_id)
            give back {ok: yes, server: tko_closed.server, data: tko_data, message: ""}
        end
        set tko_server to replace_client(tko_server, tko_id, tko_client)
        give back {ok: yes, server: tko_server, data: tko_data, message: ""}
    end
    to collect_output(clo_server)
        set clo_chunks to []
        set clo_clients to []
        set clo_closed_count to 0
        if not is_list(clo_server.clients) then
            give back {server: clo_server, chunks: clo_chunks}
        end
        for each clo_client in clo_server.clients
            set clo_data to clo_client.output
            if clo_data is not "" then
                set clo_chunks to push(clo_chunks, {id: clo_client.id, data: clo_data})
                set clo_server to bump_stat(clo_server, "bytes_out", byte_length(clo_data))
                set clo_client.output to ""
                set clo_client.bytes_out to clo_client.bytes_out + byte_length(clo_data)
            end
            if clo_client.closing is yes then
                set clo_closed_count to clo_closed_count + 1
            else
                set clo_clients to push(clo_clients, clo_client)
            end
        end
        set clo_server.clients to clo_clients
        set clo_server to bump_stat(clo_server, "closed", clo_closed_count)
        give back {server: clo_server, chunks: clo_chunks}
    end
    to client_line(cln_server, cln_client)
        set cln_age to cln_server.clock - cln_client.created
        if cln_age < 0 then
            set cln_age to 0
        end
        set cln_idle to cln_server.clock - cln_client.last_active
        if cln_idle < 0 then
            set cln_idle to 0
        end
        set cln_flags to "N"
        if cln_client.closing is yes then
            set cln_flags to "C"
        end
        set cln_line to "id=" + to_text(cln_client.id)
        set cln_line to cln_line + " name=" + cln_client.name
        set cln_line to cln_line + " addr=" + cln_client.peer
        set cln_line to cln_line + " requests=" + to_text(cln_client.requests)
        set cln_line to cln_line + " bytes_in=" + to_text(cln_client.bytes_in)
        set cln_line to cln_line + " bytes_out=" + to_text(cln_client.bytes_out)
        set cln_line to cln_line + " age=" + to_text(cln_age)
        set cln_line to cln_line + " idle=" + to_text(cln_idle)
        set cln_line to cln_line + " flags=" + cln_flags
        if is_text(cln_client.lib_name) and cln_client.lib_name is not "" then
            set cln_line to cln_line + " lib-name=" + cln_client.lib_name
        end
        if is_text(cln_client.lib_ver) and cln_client.lib_ver is not "" then
            set cln_line to cln_line + " lib-ver=" + cln_client.lib_ver
        end
        give back cln_line
    end
    to request_close(rcq_server, rcq_id)
        set rcq_client to client_find(rcq_server, rcq_id)
        if rcq_client is nothing then
            give back {ok: no, server: rcq_server, client: nothing, message: "client " + to_text(rcq_id) + " is not connected"}
        end
        set rcq_client.closing to yes
        set rcq_server to replace_client(rcq_server, rcq_id, rcq_client)
        give back {ok: yes, server: rcq_server, client: rcq_client, message: ""}
    end
    to shutdown_server(sdn_server)
        set sdn_server.shutting_down to yes
        set sdn_clients to []
        set sdn_count to 0
        for each sdn_client in sdn_server.clients
            if sdn_client.closing is no then
                set sdn_client.closing to yes
                set sdn_count to sdn_count + 1
            end
            set sdn_clients to push(sdn_clients, sdn_client)
        end
        set sdn_server.clients to sdn_clients
        set sdn_listeners to []
        if is_list(sdn_server.listeners) then
            for each sdn_listener in sdn_server.listeners
                set sdn_listener.state to "closed"
                set sdn_listener.queue to []
                set sdn_listeners to push(sdn_listeners, sdn_listener)
            end
        end
        set sdn_server.listeners to sdn_listeners
        set sdn_server to bump_stat(sdn_server, "shutdowns", 1)
        give back {ok: yes, server: sdn_server, closed: sdn_count, message: ""}
    end
    to reap_idle_clients(rip_server)
        if not is_number(rip_server.idle_timeout) then
            give back {server: rip_server, closed: 0}
        end
        if rip_server.idle_timeout <= 0 then
            give back {server: rip_server, closed: 0}
        end
        set rip_clients to []
        set rip_closed to 0
        for each rip_client in rip_server.clients
            if rip_client.closing is yes then
                set rip_clients to push(rip_clients, rip_client)
            else if rip_server.clock - rip_client.last_active >= rip_server.idle_timeout then
                set rip_client.closing to yes
                set rip_closed to rip_closed + 1
                set rip_clients to push(rip_clients, rip_client)
            else
                set rip_clients to push(rip_clients, rip_client)
            end
        end
        set rip_server.clients to rip_clients
        set rip_server to bump_stat(rip_server, "idle_closed", rip_closed)
        give back {server: rip_server, closed: rip_closed}
    end
    to effective_output_limit(eol_server)
        // max_output <= 0 or missing must never disable enforcement entirely;
        // fall back to the conservative inline bound instead of unlimited.
        if is_record(eol_server) then
            if is_number(eol_server.max_output) then
                if eol_server.max_output > 0 then
                    give back eol_server.max_output
                end
            end
        end
        give back MAX_INLINE_LENGTH
    end
    to enforce_output_limit(eol_server, eol_id)
        set eol_client to client_find(eol_server, eol_id)
        if eol_client is nothing then
            give back {server: eol_server, exceeded: no}
        end
        if eol_client.closing is yes then
            give back {server: eol_server, exceeded: no}
        end
        set eol_limit to effective_output_limit(eol_server)
        if byte_length(eol_client.output) <= eol_limit then
            give back {server: eol_server, exceeded: no}
        end
        set eol_client.output to eol_client.output + encode_error("Protocol error: output buffer limit exceeded")
        set eol_client.closing to yes
        set eol_server to replace_client(eol_server, eol_id, eol_client)
        set eol_server to bump_stat(eol_server, "errors", 1)
        give back {server: eol_server, exceeded: yes}
    end
    to cap_output_buffer(cob_server, cob_output)
        if not is_text(cob_output) then
            give back {server: cob_server, output: cob_output, exceeded: no}
        end
        set cob_limit to effective_output_limit(cob_server)
        if byte_length(cob_output) <= cob_limit then
            give back {server: cob_server, output: cob_output, exceeded: no}
        end
        set cob_server to bump_stat(cob_server, "errors", 1)
        give back {server: cob_server, output: cob_output + encode_error("Protocol error: output buffer limit exceeded"), exceeded: yes}
    end
    to apply_delta(apd_server, apd_key, apd_delta)
        set apd_current to "0"
        set apd_found to store_get(apd_server, apd_key)
        if apd_found.found is yes then
            set apd_parsed to parse_int64_text(apd_found.value)
            if apd_parsed is nothing then
                give back {server: apd_server, response: encode_error("value is not an integer or out of range")}
            end
            set apd_current to apd_parsed
        end
        set apd_sum to signed_add(apd_current, apd_delta)
        if apd_sum.overflow is yes then
            give back {server: apd_server, response: encode_error("increment or decrement would overflow")}
        end
        set apd_write to store_write_result(apd_server, apd_key, apd_sum.text)
        if apd_write.ok is no then
            give back {server: apd_write.server, response: encode_error(apd_write.message)}
        end
        give back {server: apd_write.server, response: encode_integer(apd_sum.text)}
    end
    to watched_conflicts(wcf_server, wcf_watched)
        if not is_list(wcf_watched) then
            give back no
        end
        set wcf_epoch to version_epoch(wcf_server)
        for each wcf_entry in wcf_watched
            if not is_record(wcf_entry) or not is_text(wcf_entry.key) then
                give back yes
            end
            set wcf_present to version_present(wcf_server, wcf_entry.key)
            if wcf_present is yes then
                if version_get(wcf_server, wcf_entry.key) is not wcf_entry.version then
                    give back yes
                end
            else
                // The key may have been written and its version evicted. Fail
                // closed whenever the watched generation is no longer visible.
                if wcf_entry.present is yes then
                    give back yes
                end
                if is_number(wcf_entry.epoch) then
                    if wcf_entry.epoch is not wcf_epoch then
                        give back yes
                    end
                else if wcf_epoch is not 0 then
                    give back yes
                end
            end
        end
        give back no
    end
    to clear_transaction(ctr_server, ctr_id)
        set ctr_client to client_find(ctr_server, ctr_id)
        if ctr_client is nothing then
            give back ctr_server
        end
        set ctr_client.multi to no
        set ctr_client.queued to []
        set ctr_client.watched to []
        give back replace_client(ctr_server, ctr_id, ctr_client)
    end
    to auth_configured(acf_server)
        if not is_record(acf_server) then
            give back no
        end
        if not is_text(acf_server.auth_password) then
            give back no
        end
        give back yes
    end
    to command_requires_auth(cra_name)
        if cra_name is "AUTH" or cra_name is "QUIT" then
            give back no
        end
        give back yes
    end
    to command_is_admin(cia_name)
        if cia_name is "CONFIG" or cia_name is "SAVE" or cia_name is "BGSAVE" or cia_name is "BGREWRITEAOF" then
            give back yes
        end
        if cia_name is "FLUSHALL" or cia_name is "FLUSHDB" or cia_name is "SHUTDOWN" or cia_name is "DEBUG" then
            give back yes
        end
        give back no
    end
    to peer_is_loopback(pil_peer)
        if not is_text(pil_peer) or trim(pil_peer) is "" then
            // In-process/embedding transports have no network peer address.
            give back yes
        end
        set pil_lower to lowercase(trim(pil_peer))
        if starts_with(pil_lower, "127.") or starts_with(pil_lower, "::1") or starts_with(pil_lower, "[::1]") then
            give back yes
        end
        if starts_with(pil_lower, "::ffff:127.") or starts_with(pil_lower, "localhost") or starts_with(pil_lower, "/") then
            give back yes
        end
        if starts_with(pil_lower, "unix:") or starts_with(pil_lower, "unix/") then
            give back yes
        end
        give back no
    end
    to protected_mode_denied(pmd_server, pmd_client, pmd_name)
        // Redis protected mode: when no password is configured, refuse
        // administrative mutations from non-loopback peers.
        if command_is_admin(pmd_name) is no then
            give back no
        end
        if auth_configured(pmd_server) is yes then
            give back no
        end
        if pmd_client is nothing then
            give back no
        end
        if peer_is_loopback(pmd_client.peer) is yes then
            give back no
        end
        give back yes
    end
    to max_value_limit(mvl_server)
        set mvl_limit to DEFAULT_MAX_VALUE_SIZE
        if is_record(mvl_server) and is_whole_number(mvl_server.max_value_size) and mvl_server.max_value_size > 0 then
            if mvl_server.max_value_size <= MAX_STRING_SIZE then
                set mvl_limit to floor(mvl_server.max_value_size)
            end
        end
        give back mvl_limit
    end
    to value_within_limit(vwl_server, vwl_value)
        if byte_length(vwl_value) > max_value_limit(vwl_server) then
            give back no
        end
        give back yes
    end
    to clone_value(clv_value)
        if not is_record(clv_value) and not is_list(clv_value) then
            give back clv_value
        end
        try
            give back json.parse(json.stringify(clv_value))
        catch error
            give back clv_value
        end
    end
    to mutation_state(msv_server)
        // Capture every mutable field an EXEC can change before AOF logging.
        // aof_path is deliberately restored only after any rollback attempt so
        // the rollback code can still detect and surface a path that a queued
        // CONFIG SET changed mid-transaction.
        give back {
            store: msv_server.store,
            versions: msv_server.versions,
            expires: msv_server.expires,
            dirty: msv_server.dirty,
            last_saved: msv_server.last_saved,
            clock: msv_server.clock,
            clients: clone_value(msv_server.clients),
            listeners: clone_value(msv_server.listeners),
            stats: clone_value(msv_server.stats),
            next_client: msv_server.next_client,
            next_listener: msv_server.next_listener,
            version_epoch: msv_server.version_epoch,
            shutting_down: msv_server.shutting_down,
            max_input: msv_server.max_input,
            max_output: msv_server.max_output,
            max_clients: msv_server.max_clients,
            idle_timeout: msv_server.idle_timeout,
            max_value_size: msv_server.max_value_size,
            auth_password: msv_server.auth_password,
            snapshot_key: msv_server.snapshot_key,
            persistence_base: msv_server.persistence_base,
            persistence_path: msv_server.persistence_path,
            aof_path: msv_server.aof_path,
            aof_auto: msv_server.aof_auto,
            max_keys: msv_server.max_keys,
            max_store_bytes: msv_server.max_store_bytes,
            max_queued: msv_server.max_queued,
            max_watched: msv_server.max_watched,
            max_aof_bytes: msv_server.max_aof_bytes,
            aof_bytes: msv_server.aof_bytes,
            aof_bytes_path: msv_server.aof_bytes_path
        }
    end
    to restore_mutation_state(rms_server, rms_state)
        set rms_server.store to rms_state.store
        set rms_server.versions to rms_state.versions
        set rms_server.expires to rms_state.expires
        set rms_server.dirty to rms_state.dirty
        set rms_server.last_saved to rms_state.last_saved
        set rms_server.clock to rms_state.clock
        set rms_server.clients to clone_value(rms_state.clients)
        set rms_server.listeners to clone_value(rms_state.listeners)
        set rms_server.stats to clone_value(rms_state.stats)
        set rms_server.next_client to rms_state.next_client
        set rms_server.next_listener to rms_state.next_listener
        set rms_server.version_epoch to rms_state.version_epoch
        set rms_server.shutting_down to rms_state.shutting_down
        set rms_server.max_input to rms_state.max_input
        set rms_server.max_output to rms_state.max_output
        set rms_server.max_clients to rms_state.max_clients
        set rms_server.idle_timeout to rms_state.idle_timeout
        set rms_server.max_value_size to rms_state.max_value_size
        set rms_server.auth_password to rms_state.auth_password
        set rms_server.snapshot_key to rms_state.snapshot_key
        set rms_server.persistence_base to rms_state.persistence_base
        set rms_server.persistence_path to rms_state.persistence_path
        set rms_server.aof_auto to rms_state.aof_auto
        set rms_server.max_keys to rms_state.max_keys
        set rms_server.max_store_bytes to rms_state.max_store_bytes
        set rms_server.max_queued to rms_state.max_queued
        set rms_server.max_watched to rms_state.max_watched
        set rms_server.max_aof_bytes to rms_state.max_aof_bytes
        set rms_server.aof_bytes to rms_state.aof_bytes
        set rms_server.aof_bytes_path to rms_state.aof_bytes_path
        set rms_server to store_index_sync(rms_server)
        set rms_server to expires_sync(rms_server)
        give back rms_server
    end
    to restore_aof_path_state(ras_server, ras_state)
        set ras_server.aof_path to ras_state.aof_path
        set ras_server.aof_bytes_path to ras_state.aof_bytes_path
        set ras_server.aof_bytes to ras_state.aof_bytes
        give back ras_server
    end
    to config_names()
        give back ["appendfilename", "appendonly", "dbfilename", "max-aof-bytes", "max-aggregate-input-bytes", "max-input-bytes", "max-keys", "max-output-bytes", "max-queued", "max-store-bytes", "max-value-size", "max-watched", "maxclients", "persistence-base", "requirepass", "timeout"]
    end
    to config_bool(value)
        if not is_text(value) then
            give back nothing
        end
        set cfg_lower to lowercase(trim(value))
        if cfg_lower is "yes" or cfg_lower is "true" or cfg_lower is "1" or cfg_lower is "on" then
            give back yes
        end
        if cfg_lower is "no" or cfg_lower is "false" or cfg_lower is "0" or cfg_lower is "off" then
            give back no
        end
        give back nothing
    end
    to config_get(cfg_server, cfg_name)
        if not is_record(cfg_server) then
            give back nothing
        end
        set cfg_key to lowercase(cfg_name)
        if cfg_key is "requirepass" then
            if is_text(cfg_server.auth_password) then
                // Never echo the shared secret to a client or --print-config.
                // There is no independent admin ACL, so returning the value
                // would hand every authenticated client the password itself.
                give back REDACTED_SECRET
            end
            give back ""
        end
        if cfg_key is "timeout" then
            give back to_text(cfg_server.idle_timeout)
        end
        if cfg_key is "maxclients" then
            give back to_text(cfg_server.max_clients)
        end
        if cfg_key is "max-input-bytes" then
            give back to_text(cfg_server.max_input)
        end
        if cfg_key is "max-aggregate-input-bytes" then
            give back to_text(cfg_server.max_aggregate_input)
        end
        if cfg_key is "max-output-bytes" then
            give back to_text(cfg_server.max_output)
        end
        if cfg_key is "max-value-size" then
            give back to_text(max_value_limit(cfg_server))
        end
        if cfg_key is "max-keys" then
            give back to_text(key_limit(cfg_server))
        end
        if cfg_key is "max-store-bytes" then
            give back to_text(store_byte_limit(cfg_server))
        end
        if cfg_key is "max-queued" then
            give back to_text(queue_limit(cfg_server))
        end
        if cfg_key is "max-watched" then
            give back to_text(watch_limit(cfg_server))
        end
        if cfg_key is "max-aof-bytes" then
            give back to_text(aof_byte_limit(cfg_server))
        end
        if cfg_key is "persistence-base" then
            if is_text(cfg_server.persistence_base) then
                give back cfg_server.persistence_base
            end
            give back "."
        end
        if cfg_key is "appendonly" then
            if cfg_server.aof_auto is yes then
                give back "yes"
            end
            give back "no"
        end
        if cfg_key is "appendfilename" then
            if is_text(cfg_server.aof_path) then
                give back cfg_server.aof_path
            end
            give back ""
        end
        if cfg_key is "dbfilename" then
            if is_text(cfg_server.persistence_path) then
                give back cfg_server.persistence_path
            end
            give back ""
        end
        give back nothing
    end
    to config_entries_budgeted(cfg_server, cfg_pattern, cfg_budget)
        set cfg_matches to []
        if not is_text(cfg_pattern) then
            give back {ok: yes, entries: cfg_matches, message: ""}
        end
        set cfg_remaining to MAX_GLOB_STEPS
        if is_number(cfg_budget) then
            if cfg_budget < 0 then
                set cfg_remaining to 0
            else if cfg_budget < cfg_remaining then
                set cfg_remaining to floor(cfg_budget)
            end
        end
        for each cfg_name in sort(config_names())
            if cfg_remaining <= 0 then
                give back {ok: no, entries: [], message: "glob pattern exceeds step budget"}
            end
            set cfg_result to glob_match_budgeted(cfg_pattern, cfg_name, cfg_remaining)
            set cfg_remaining to cfg_remaining - cfg_result.steps
            if cfg_result.exhausted is yes then
                give back {ok: no, entries: [], message: "glob pattern exceeds step budget"}
            end
            if cfg_result.matched is yes then
                set cfg_value to config_get(cfg_server, cfg_name)
                if cfg_value is not nothing then
                    set cfg_matches to push(cfg_matches, {name: cfg_name, value: cfg_value})
                end
            end
        end
        give back {ok: yes, entries: cfg_matches, message: ""}
    end
    to config_entries(cfg_server, cfg_pattern)
        give back config_entries_budgeted(cfg_server, cfg_pattern, MAX_GLOB_STEPS).entries
    end
    to config_snapshot(cfg_server)
        give back {aof_auto: cfg_server.aof_auto, aof_path: cfg_server.aof_path, aof_bytes_path: cfg_server.aof_bytes_path, aof_bytes: cfg_server.aof_bytes, persistence_path: cfg_server.persistence_path, auth_password: cfg_server.auth_password, max_keys: cfg_server.max_keys, max_store_bytes: cfg_server.max_store_bytes, max_queued: cfg_server.max_queued, max_watched: cfg_server.max_watched, max_aof_bytes: cfg_server.max_aof_bytes, persistence_base: cfg_server.persistence_base, max_value_size: cfg_server.max_value_size, idle_timeout: cfg_server.idle_timeout, max_clients: cfg_server.max_clients, max_input: cfg_server.max_input, max_output: cfg_server.max_output}
    end
    to config_restore(cfg_server, cfg_state)
        set cfg_server.aof_auto to cfg_state.aof_auto
        set cfg_server.aof_path to cfg_state.aof_path
        set cfg_server.aof_bytes_path to cfg_state.aof_bytes_path
        set cfg_server.aof_bytes to cfg_state.aof_bytes
        set cfg_server.persistence_path to cfg_state.persistence_path
        set cfg_server.auth_password to cfg_state.auth_password
        set cfg_server.max_keys to cfg_state.max_keys
        set cfg_server.max_store_bytes to cfg_state.max_store_bytes
        set cfg_server.max_queued to cfg_state.max_queued
        set cfg_server.max_watched to cfg_state.max_watched
        set cfg_server.max_aof_bytes to cfg_state.max_aof_bytes
        set cfg_server.persistence_base to cfg_state.persistence_base
        set cfg_server.max_value_size to cfg_state.max_value_size
        set cfg_server.idle_timeout to cfg_state.idle_timeout
        set cfg_server.max_clients to cfg_state.max_clients
        set cfg_server.max_input to cfg_state.max_input
        set cfg_server.max_output to cfg_state.max_output
        give back cfg_server
    end
    to config_set(cfg_server, cfg_name, cfg_value)
        if not is_record(cfg_server) then
            give back {ok: no, server: cfg_server, message: "server is not an object"}
        end
        set cfg_key to lowercase(cfg_name)
        if cfg_key is "appendonly" then
            set cfg_flag to config_bool(cfg_value)
            if cfg_flag is nothing then
                give back {ok: no, server: cfg_server, message: "appendonly must be yes or no"}
            end
            if cfg_flag is yes then
                if not is_text(cfg_server.aof_path) then
                    give back {ok: no, server: cfg_server, message: "appendonly requires an append-only file path"}
                end
                if trim(cfg_server.aof_path) is "" then
                    give back {ok: no, server: cfg_server, message: "appendonly requires an append-only file path"}
                end
                if path_is_safe(cfg_server.aof_path) is no then
                    give back {ok: no, server: cfg_server, message: "appendonly requires a safe append-only file path"}
                end
                if path_target_ok(cfg_server, cfg_server.aof_path).ok is no then
                    give back {ok: no, server: cfg_server, message: "appendonly requires a path under the configured base directory"}
                end
            end
            set cfg_server.aof_auto to cfg_flag
            give back {ok: yes, server: cfg_server, message: ""}
        end
        if cfg_key is "appendfilename" then
            if not is_text(cfg_value) then
                give back {ok: no, server: cfg_server, message: "appendfilename must not be empty"}
            end
            if trim(cfg_value) is "" then
                give back {ok: no, server: cfg_server, message: "appendfilename must not be empty"}
            end
            if path_is_safe(cfg_value) is no then
                give back {ok: no, server: cfg_server, message: "unsafe appendfilename: " + path_safety_message(cfg_value)}
            end
            set cfg_path_target to path_target_ok(cfg_server, cfg_value)
            if cfg_path_target.ok is no then
                give back {ok: no, server: cfg_server, message: "unsafe appendfilename: " + cfg_path_target.message}
            end
            set cfg_server.aof_path to cfg_value
            set cfg_server.aof_bytes_path to nothing
            set cfg_server.aof_bytes to 0
            give back {ok: yes, server: cfg_server, message: ""}
        end
        if cfg_key is "dbfilename" then
            if not is_text(cfg_value) then
                give back {ok: no, server: cfg_server, message: "dbfilename must not be empty"}
            end
            if trim(cfg_value) is "" then
                give back {ok: no, server: cfg_server, message: "dbfilename must not be empty"}
            end
            if path_is_safe(cfg_value) is no then
                give back {ok: no, server: cfg_server, message: "unsafe dbfilename: " + path_safety_message(cfg_value)}
            end
            set cfg_path_target to path_target_ok(cfg_server, cfg_value)
            if cfg_path_target.ok is no then
                give back {ok: no, server: cfg_server, message: "unsafe dbfilename: " + cfg_path_target.message}
            end
            set cfg_server.persistence_path to cfg_value
            give back {ok: yes, server: cfg_server, message: ""}
        end
        if cfg_key is "requirepass" then
            if not is_text(cfg_value) then
                give back {ok: no, server: cfg_server, message: "requirepass must be text"}
            end
            if trim(cfg_value) is "" then
                give back {ok: no, server: cfg_server, message: "requirepass must not be empty or whitespace-only"}
            end
            if byte_length(cfg_value) > MAX_SECRET_BYTES then
                give back {ok: no, server: cfg_server, message: "requirepass is too long"}
            end
            set cfg_server.auth_password to cfg_value
            give back {ok: yes, server: cfg_server, message: ""}
        end
        if cfg_key is "max-keys" or cfg_key is "max-store-bytes" or cfg_key is "max-queued" or cfg_key is "max-watched" or cfg_key is "max-aof-bytes" then
            set cfg_number to parse_int(cfg_value)
            if cfg_number is nothing then
                give back {ok: no, server: cfg_server, message: cfg_key + " must be a positive integer"}
            end
            set cfg_upper to 1000000
            if cfg_key is "max-store-bytes" or cfg_key is "max-aof-bytes" then
                set cfg_upper to 536870912
            end
            if cfg_key is "max-queued" then
                set cfg_upper to 100000
            end
            if cfg_number <= 0 or cfg_number > cfg_upper then
                give back {ok: no, server: cfg_server, message: cfg_key + " must be a positive integer within bounds"}
            end
            if cfg_key is "max-keys" then
                set cfg_server.max_keys to cfg_number
            else if cfg_key is "max-store-bytes" then
                set cfg_server.max_store_bytes to cfg_number
            else if cfg_key is "max-queued" then
                set cfg_server.max_queued to cfg_number
            else if cfg_key is "max-watched" then
                set cfg_server.max_watched to cfg_number
            else
                set cfg_server.max_aof_bytes to cfg_number
            end
            give back {ok: yes, server: cfg_server, message: ""}
        end
        if cfg_key is "persistence-base" then
            if not is_text(cfg_value) or trim(cfg_value) is "" then
                give back {ok: no, server: cfg_server, message: "persistence-base must be text"}
            end
            if path_is_safe(cfg_value) is no then
                give back {ok: no, server: cfg_server, message: "unsafe persistence-base: " + path_safety_message(cfg_value)}
            end
            set cfg_server.persistence_base to cfg_value
            give back {ok: yes, server: cfg_server, message: ""}
        end
        if cfg_key is "max-value-size" then
            set cfg_number to parse_int(cfg_value)
            if cfg_number is nothing then
                give back {ok: no, server: cfg_server, message: "max-value-size must be a positive integer"}
            end
            if cfg_number <= 0 or cfg_number > MAX_STRING_SIZE then
                give back {ok: no, server: cfg_server, message: "max-value-size must be a positive integer within the string limit"}
            end
            set cfg_server.max_value_size to cfg_number
            give back {ok: yes, server: cfg_server, message: ""}
        end
        if cfg_key is "timeout" or cfg_key is "maxclients" or cfg_key is "max-input-bytes" or cfg_key is "max-output-bytes" or cfg_key is "max-aggregate-input-bytes" then
            set cfg_number to parse_int(cfg_value)
            if cfg_number is nothing then
                give back {ok: no, server: cfg_server, message: cfg_key + " must be a non-negative integer"}
            end
            set cfg_upper to 134217728
            if cfg_key is "timeout" then
                set cfg_upper to 86400
            end
            if cfg_key is "maxclients" then
                set cfg_upper to 100000
            end
            if cfg_key is "max-aggregate-input-bytes" then
                set cfg_upper to 1073741824
            end
            if cfg_number < 0 or cfg_number > cfg_upper then
                give back {ok: no, server: cfg_server, message: cfg_key + " must be a non-negative integer within bounds"}
            end
            if cfg_key is "timeout" then
                set cfg_server.idle_timeout to cfg_number
            else if cfg_key is "maxclients" then
                set cfg_server.max_clients to cfg_number
            else if cfg_key is "max-input-bytes" then
                set cfg_server.max_input to cfg_number
            else if cfg_key is "max-aggregate-input-bytes" then
                set cfg_server.max_aggregate_input to cfg_number
            else
                set cfg_server.max_output to cfg_number
            end
            give back {ok: yes, server: cfg_server, message: ""}
        end
        give back {ok: no, server: cfg_server, message: "unknown configuration parameter: " + truncate_text_bytes(cfg_key, 128)}
    end
    to ensure_safe_target(est_path, est_label)
        if path_is_safe(est_path) is no then
            give back {ok: no, message: "unsafe " + est_label + " path: " + path_safety_message(est_path)}
        end
        if path_is_symlink(est_path) is yes or path_has_symlink_component(est_path) is yes then
            give back {ok: no, message: "unsafe " + est_label + " path: refuses symlink target"}
        end
        set est_probe to path_exists_safe(est_path)
        if est_probe.ok is yes and est_probe.exists is yes then
            try
                set est_meta to files.lstat(est_path)
                if meta_link_count(est_meta) > 1 then
                    give back {ok: no, message: "unsafe " + est_label + " path: refuses hard-linked target"}
                end
            catch error of Error est_meta_problem
                if contains(lowercase(est_meta_problem.message), "no function") is no then
                    give back {ok: no, message: "unsafe " + est_label + " path: cannot inspect target: " + est_meta_problem.message}
                end
            end
        end
        set est_tmp to est_path + TEMP_SUFFIX
        if path_is_symlink(est_tmp) is yes then
            give back {ok: no, message: "unsafe " + est_label + " path: refuses symlink temp target"}
        end
        give back {ok: yes, message: ""}
    end
    to temp_path_for(tpf_path, tpf_nonce)
        set tpf_suffix to TEMP_SUFFIX
        if is_text(tpf_nonce) and tpf_nonce is not "" then
            set tpf_suffix to TEMP_SUFFIX + "." + tpf_nonce
        end
        give back tpf_path + tpf_suffix
    end
    to temp_path_unique(tpu_path, tpu_kind, tpu_payload)
        set tpu_payload_text to ""
        if is_text(tpu_payload) then
            set tpu_payload_text to tpu_payload
        end
        set tpu_entropy to to_text(random())
        try
            set tpu_now to time.now()
            set tpu_entropy to tpu_entropy + ":" + to_text(tpu_now.seconds) + ":" + to_text(tpu_now.nanoseconds)
        catch error
            set tpu_entropy to tpu_entropy + ":" + to_text(random())
        end
        set tpu_i to 0
        while tpu_i < 64
            set tpu_seed to to_text(tpu_i) + "\n" + tpu_kind + "\n" + to_text(length(tpu_payload_text)) + "\n" + tpu_entropy + "\n" + tpu_payload_text
            set tpu_digest to hash_sha256(tpu_seed)
            set tpu_candidate to tpu_path + TEMP_SUFFIX + "." + tpu_kind + "." + slice_safe(tpu_digest, 0, 24)
            if path_is_symlink(tpu_candidate) is yes or path_has_symlink_component(tpu_candidate) is yes then
                give back {ok: no, path: "", message: "refuses symlink temporary target"}
            end
            set tpu_taken to yes
            try
                set tpu_taken to files.exists(tpu_candidate)
            catch error
                set tpu_taken to yes
            end
            if tpu_taken is no then
                give back {ok: yes, path: tpu_candidate, message: ""}
            end
            set tpu_i to tpu_i + 1
        end
        give back {ok: no, path: "", message: "cannot allocate a unique temporary path"}
    end
    to remove_quiet(rqm_path)
        if not is_text(rqm_path) then
            give back no
        end
        try
            if files.exists(rqm_path) is yes then
                files.delete(rqm_path)
            end
        catch error of Error rqm_problem
            give back no
        end
        give back yes
    end
    to remove_checked(rmc_path)
        if not is_text(rmc_path) then
            give back {ok: no, message: "path must be text"}
        end
        if path_is_symlink(rmc_path) is yes or path_has_symlink_component(rmc_path) is yes then
            give back {ok: no, message: "refuses to remove symlink target"}
        end
        try
            if files.exists(rmc_path) is yes then
                if path_is_symlink(rmc_path) is yes then
                    give back {ok: no, message: "refuses to remove symlink target"}
                end
                files.delete(rmc_path)
            end
        catch error of Error rmc_problem
            give back {ok: no, message: rmc_problem.message}
        end
        if path_is_symlink(rmc_path) is yes then
            give back {ok: no, message: "refuses to remove symlink target"}
        end
        give back {ok: yes, message: ""}
    end
    to persistence_io_capabilities()
        // Core exposes no O_NOFOLLOW/openat/exclusive-create primitives
        // (REDIS-005, REDIS-007). Persistence paths are therefore treated as
        // non-adversarial at the filesystem level and every observable
        // containment, symlink, size, and content check fails closed.
        give back {ok: yes, atomic_nofollow: no, message: "persistence I/O is not descriptor-atomic: core lacks O_NOFOLLOW/openat (REDIS-005)"}
    end
    to path_exists_safe(pex_path)
        if not is_text(pex_path) or trim(pex_path) is "" then
            give back {ok: yes, exists: no, message: ""}
        end
        set pex_exists to no
        try
            set pex_exists to files.exists(pex_path)
        catch error of Error pex_problem
            give back {ok: no, exists: no, message: "cannot probe path: " + pex_problem.message}
        end
        if pex_exists is yes then
            give back {ok: yes, exists: yes, message: ""}
        end
        give back {ok: yes, exists: no, message: ""}
    end
    to meta_link_count(mlc_meta)
        if not is_record(mlc_meta) then
            give back 1
        end
        if is_number(mlc_meta.nlink) then
            if mlc_meta.nlink > 1 then
                give back mlc_meta.nlink
            end
        end
        if is_number(mlc_meta.links) then
            if mlc_meta.links > 1 then
                give back mlc_meta.links
            end
        end
        if is_number(mlc_meta.link_count) then
            if mlc_meta.link_count > 1 then
                give back mlc_meta.link_count
            end
        end
        if is_number(mlc_meta.hard_links) then
            if mlc_meta.hard_links > 1 then
                give back mlc_meta.hard_links
            end
        end
        give back 1
    end
    to read_file_capped(rfc_path, rfc_limit, rfc_label)
        if path_is_symlink(rfc_path) is yes or path_has_symlink_component(rfc_path) is yes then
            give back {ok: no, existed: yes, text: "", message: "refuses to read symlink " + rfc_label}
        end
        set rfc_probe to path_exists_safe(rfc_path)
        if rfc_probe.ok is no then
            give back {ok: no, existed: no, text: "", message: "cannot read " + rfc_label + ": " + rfc_probe.message}
        end
        if rfc_probe.exists is no then
            give back {ok: yes, existed: no, text: "", message: ""}
        end
        set rfc_initial_size to -1
        try
            set rfc_meta to files.lstat(rfc_path)
            if is_record(rfc_meta) and is_number(rfc_meta.size) then
                if rfc_meta.size < 0 then
                    give back {ok: no, existed: yes, text: "", message: rfc_label + " has an invalid size"}
                end
                if rfc_meta.size > rfc_limit then
                    give back {ok: no, existed: yes, text: "", message: rfc_label + " exceeds maximum size"}
                end
                set rfc_initial_size to rfc_meta.size
            end
            if meta_link_count(rfc_meta) > 1 then
                give back {ok: no, existed: yes, text: "", message: "refuses to read hard-linked " + rfc_label}
            end
        catch error of Error rfc_meta_error
            if contains(lowercase(rfc_meta_error.message), "no function") is no then
                give back {ok: no, existed: yes, text: "", message: "cannot inspect " + rfc_label + ": " + rfc_meta_error.message}
            end
        end
        set rfc_text to ""
        try
            set rfc_text to files.read(rfc_path)
        catch error of Error rfc_problem
            if contains(lowercase(rfc_problem.message), "utf") is yes or contains(lowercase(rfc_problem.message), "valid string") is yes then
                give back {ok: no, existed: yes, text: "", message: "cannot read " + rfc_label + ": " + BINARY_UNSUPPORTED_MESSAGE}
            end
            give back {ok: no, existed: yes, text: "", message: "cannot read " + rfc_label + ": " + rfc_problem.message}
        end
        if byte_length(rfc_text) > rfc_limit then
            give back {ok: no, existed: yes, text: "", message: rfc_label + " exceeds maximum size"}
        end
        // Re-inspect after the full read: detects a file that grew, was
        // replaced, or gained a hard link between lstat and read.
        try
            set rfc_post_meta to files.lstat(rfc_path)
            if meta_link_count(rfc_post_meta) > 1 then
                give back {ok: no, existed: yes, text: "", message: "refuses to read hard-linked " + rfc_label}
            end
            if rfc_initial_size >= 0 and is_record(rfc_post_meta) and is_number(rfc_post_meta.size) then
                if rfc_post_meta.size is not rfc_initial_size then
                    give back {ok: no, existed: yes, text: "", message: rfc_label + " changed while reading"}
                end
                if rfc_post_meta.size is not byte_length(rfc_text) then
                    give back {ok: no, existed: yes, text: "", message: rfc_label + " changed while reading"}
                end
            end
        catch error of Error rfc_post_error
            if contains(lowercase(rfc_post_error.message), "no function") is no then
                give back {ok: no, existed: yes, text: "", message: "cannot re-inspect " + rfc_label + ": " + rfc_post_error.message}
            end
        end
        if text_is_utf8(rfc_text) is no then
            give back {ok: no, existed: yes, text: "", message: "cannot read " + rfc_label + ": " + BINARY_UNSUPPORTED_MESSAGE}
        end
        if path_is_symlink(rfc_path) is yes then
            give back {ok: no, existed: yes, text: "", message: "refuses to read symlink " + rfc_label}
        end
        give back {ok: yes, existed: yes, text: rfc_text, message: ""}
    end
    to verify_file_text(vft_path, vft_expected, vft_label)
        set vft_read to read_file_capped(vft_path, byte_length(vft_expected) + 1, vft_label)
        if vft_read.ok is no then
            give back {ok: no, message: "cannot verify " + vft_label + " write: " + vft_read.message}
        end
        if vft_read.existed is no then
            give back {ok: no, message: "cannot verify " + vft_label + " write: file is missing"}
        end
        if vft_read.text is not vft_expected then
            give back {ok: no, message: "cannot verify " + vft_label + " write: content mismatch"}
        end
        give back {ok: yes, message: ""}
    end
    to write_file_atomic(wfa_path, wfa_text, wfa_label)
        set wfa_safe to ensure_safe_target(wfa_path, wfa_label)
        if wfa_safe.ok is no then
            give back {ok: no, message: wfa_safe.message}
        end
        set wfa_payload to ""
        if is_text(wfa_text) then
            set wfa_payload to wfa_text
        end
        set wfa_temp_choice to temp_path_unique(wfa_path, "atomic", wfa_payload)
        if wfa_temp_choice.ok is no then
            give back {ok: no, message: "unsafe " + wfa_label + " temp path: " + wfa_temp_choice.message}
        end
        set wfa_temporary to wfa_temp_choice.path
        try
            if path_is_symlink(wfa_path) is yes or path_has_symlink_component(wfa_path) is yes then
                give back {ok: no, message: "unsafe " + wfa_label + " path: refuses symlink target"}
            end
            if path_is_symlink(wfa_temporary) is yes or path_has_symlink_component(wfa_temporary) is yes then
                give back {ok: no, message: "unsafe " + wfa_label + " temp path: refuses symlink target"}
            end
            set wfa_temp_probe to path_exists_safe(wfa_temporary)
            if wfa_temp_probe.ok is no then
                give back {ok: no, message: "unsafe " + wfa_label + " temp path: " + wfa_temp_probe.message}
            end
            if wfa_temp_probe.exists is yes then
                give back {ok: no, message: "unsafe " + wfa_label + " temp path: refuses pre-existing target"}
            end
            files.write(wfa_temporary, wfa_text)
            set wfa_verified to verify_file_text(wfa_temporary, wfa_payload, wfa_label)
            if wfa_verified.ok is no then
                remove_quiet(wfa_temporary)
                give back wfa_verified
            end
            if path_is_symlink(wfa_temporary) is yes or path_has_symlink_component(wfa_temporary) is yes then
                remove_quiet(wfa_temporary)
                give back {ok: no, message: "unsafe " + wfa_label + " temp path: refuses symlink target"}
            end
            if path_is_symlink(wfa_path) is yes or path_has_symlink_component(wfa_path) is yes then
                remove_quiet(wfa_temporary)
                give back {ok: no, message: "unsafe " + wfa_label + " path: refuses symlink target"}
            end
            files.rename(wfa_temporary, wfa_path)
            set wfa_final_verified to verify_file_text(wfa_path, wfa_payload, wfa_label)
            if wfa_final_verified.ok is no then
                give back wfa_final_verified
            end
        catch error of Error wfa_problem
            remove_quiet(wfa_temporary)
            give back {ok: no, message: "cannot write " + wfa_label + ": " + wfa_problem.message}
        end
        give back {ok: yes, message: ""}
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
    to hmac_sha256(hmc_key, hmc_message)
        set hmc_block to 64
        set hmc_key_bytes to bytes_from_text(hmc_key)
        if length(hmc_key_bytes) > hmc_block then
            set hmc_key_bytes to hex.decode(hash.sha256(hmc_key_bytes))
        end
        set hmc_i to 0
        set hmc_ipad to []
        set hmc_opad to []
        while hmc_i < hmc_block
            set hmc_byte to 0
            if hmc_i < length(hmc_key_bytes) then
                set hmc_byte to hmc_key_bytes[hmc_i]
            end
            set hmc_ipad to push(hmc_ipad, xor_byte(hmc_byte, 54))
            set hmc_opad to push(hmc_opad, xor_byte(hmc_byte, 92))
            set hmc_i to hmc_i + 1
        end
        set hmc_msg_bytes to bytes_from_text(hmc_message)
        set hmc_j to 0
        while hmc_j < length(hmc_msg_bytes)
            set hmc_ipad to push(hmc_ipad, hmc_msg_bytes[hmc_j])
            set hmc_j to hmc_j + 1
        end
        set hmc_inner_hex to hash.sha256(hmc_ipad)
        set hmc_inner_bytes to hex.decode(hmc_inner_hex)
        set hmc_k to 0
        while hmc_k < length(hmc_inner_bytes)
            set hmc_opad to push(hmc_opad, hmc_inner_bytes[hmc_k])
            set hmc_k to hmc_k + 1
        end
        give back hash.sha256(hmc_opad)
    end
    to snapshot_mac(snm_key, snm_body)
        give back hmac_sha256(snm_key, SNAPSHOT_HMAC_DOMAIN + snm_body)
    end
    to snapshot_mac_mode(smm_key, smm_integrity, smm_body)
        set smm_domain to SNAPSHOT_KEYED_DOMAIN
        if smm_integrity is "hmac-sha256-v1" then
            set smm_domain to SNAPSHOT_HMAC_DOMAIN
        end
        give back hmac_sha256(smm_key, smm_domain + smm_body)
    end
    to json_compact(jc_text)
        if not is_text(jc_text) then
            give back ""
        end
        set jc_out to ""
        set jc_in_string to no
        set jc_escape to no
        set jc_i to 0
        while jc_i < length(jc_text)
            set jc_ch to char_at(jc_text, jc_i)
            if jc_in_string is yes then
                set jc_out to jc_out + jc_ch
                if jc_escape is yes then
                    set jc_escape to no
                else if jc_ch is "\\" then
                    set jc_escape to yes
                else if jc_ch is "\"" then
                    set jc_in_string to no
                end
            else
                if jc_ch is "\"" then
                    set jc_in_string to yes
                    set jc_out to jc_out + jc_ch
                else if jc_ch is " " or jc_ch is "\n" or jc_ch is "\t" or jc_ch is "\r" then
                    set jc_out to jc_out
                else
                    set jc_out to jc_out + jc_ch
                end
            end
            set jc_i to jc_i + 1
        end
        give back jc_out
    end
    to snapshot_encode(sne_server)
        if not is_record(sne_server) then
            give back {ok: no, text: "", entries: 0, message: "server is not an object"}
        end
        set sne_entries to []
        set sne_expires to []
        if is_list(sne_server.store) then
            for each sne_entry in sne_server.store
                if key_expired(sne_server, sne_entry.key) is no then
                    set sne_entries to push(sne_entries, {key: arg_text(sne_entry.key), value: arg_text(sne_entry.value)})
                    set sne_expiry to expire_at(sne_server, sne_entry.key)
                    if sne_expiry is not nothing then
                        set sne_expires to push(sne_expires, {key: arg_text(sne_entry.key), at: sne_expiry})
                    end
                end
            end
        end
        set sne_integrity to ""
        set sne_keyed to no
        set sne_profile to ""
        if is_text(sne_server.snapshot_key) then
            if trim(sne_server.snapshot_key) is "" then
                give back {ok: no, text: "", entries: 0, message: "snapshot_key must not be empty or whitespace-only"}
            end
            set sne_integrity to "hmac-sha256-v1"
            set sne_profile to "keyed-sha256-v1"
            set sne_keyed to yes
        end
        set sne_payload to {format: SNAPSHOT_FORMAT, version: SNAPSHOT_VERSION, server_version: SERVER_VERSION, clock: sne_server.clock, saved_at: sne_server.clock, integrity: sne_integrity, integrity_profile: sne_profile, entries: sne_entries, expires: sne_expires}
        set sne_text to json_compact(json.stringify(sne_payload))
        set sne_checksum to hash_sha256(sne_text)
        if sne_keyed is yes then
            set sne_checksum to snapshot_mac_mode(sne_server.snapshot_key, "hmac-sha256-v1", sne_text)
        end
        give back {ok: yes, text: sne_checksum + " " + sne_text + "\n", entries: length(sne_entries), payload: sne_payload, message: ""}
    end
    to json_structure_ok(jso_text)
        if not is_text(jso_text) then
            give back {ok: no, message: "snapshot payload is not text"}
        end
        set jso_depth to 0
        set jso_keys to 0
        set jso_in_string to no
        set jso_escape to no
        set jso_string_start to -1
        set jso_i to 0
        while jso_i < length(jso_text)
            set jso_ch to char_at(jso_text, jso_i)
            if jso_in_string is yes then
                if jso_escape is yes then
                    set jso_escape to no
                else if jso_ch is "\\" then
                    set jso_escape to yes
                else if jso_ch is "\"" then
                    set jso_in_string to no
                    set jso_j to jso_i + 1
                    set jso_probe_done to no
                    while jso_j < length(jso_text) and jso_probe_done is no
                        set jso_next to char_at(jso_text, jso_j)
                        if jso_next is " " or jso_next is "\t" or jso_next is "\n" or jso_next is "\r" then
                            set jso_j to jso_j + 1
                        else
                            set jso_probe_done to yes
                        end
                    end
                    if jso_j < length(jso_text) then
                        if char_at(jso_text, jso_j) is ":" then
                            set jso_keys to jso_keys + 1
                            if jso_keys > MAX_JSON_KEYS then
                                give back {ok: no, message: "snapshot payload has too many keys"}
                            end
                            set jso_name to slice_safe(jso_text, jso_string_start + 1, jso_i - jso_string_start - 1)
                            set jso_lname to lowercase(jso_name)
                            if jso_lname is "__proto__" or jso_lname is "constructor" or jso_lname is "prototype" then
                                give back {ok: no, message: "snapshot payload contains a forbidden key"}
                            end
                            if length(jso_lname) > 64 then
                                give back {ok: no, message: "snapshot payload contains an oversized key name"}
                            end
                        end
                    end
                end
            else
                if jso_ch is "\"" then
                    set jso_in_string to yes
                    set jso_escape to no
                    set jso_string_start to jso_i
                else if jso_ch is "{" or jso_ch is "[" then
                    set jso_depth to jso_depth + 1
                    if jso_depth > MAX_JSON_DEPTH then
                        give back {ok: no, message: "snapshot payload is nested too deeply"}
                    end
                else if jso_ch is "}" or jso_ch is "]" then
                    set jso_depth to jso_depth - 1
                    if jso_depth < 0 then
                        give back {ok: no, message: "snapshot payload is not balanced"}
                    end
                end
            end
            set jso_i to jso_i + 1
        end
        if jso_in_string is yes then
            give back {ok: no, message: "snapshot payload has an unterminated string"}
        end
        if jso_depth is not 0 then
            give back {ok: no, message: "snapshot payload is not balanced"}
        end
        give back {ok: yes, message: ""}
    end
    to snapshot_decode_keyed(snd_text, snd_key)
        if not is_text(snd_text) then
            give back {ok: no, store: [], clock: 0, entries: 0, duplicates: 0, skipped: 0, message: "snapshot is not text"}
        end
        if is_text(snd_key) then
            if trim(snd_key) is "" then
                give back {ok: no, store: [], clock: 0, entries: 0, duplicates: 0, skipped: 0, message: "snapshot key must not be empty or whitespace-only"}
            end
        end
        if byte_length(snd_text) > MAX_SNAPSHOT_BYTES then
            give back {ok: no, store: [], clock: 0, entries: 0, duplicates: 0, skipped: 0, message: "snapshot exceeds maximum size"}
        end
        set snd_clean to trim(snd_text)
        if snd_clean is "" then
            give back {ok: no, store: [], clock: 0, entries: 0, duplicates: 0, skipped: 0, message: "snapshot is empty"}
        end
        set snd_separator to text.index_of(snd_clean, " ")
        if snd_separator is nothing then
            give back {ok: no, store: [], clock: 0, entries: 0, duplicates: 0, skipped: 0, message: "snapshot is missing its checksum"}
        end
        if snd_separator is not 64 then
            give back {ok: no, store: [], clock: 0, entries: 0, duplicates: 0, skipped: 0, message: "snapshot checksum must be 64 hexadecimal characters"}
        end
        set snd_checksum to slice_safe(snd_clean, 0, 64)
        if is_hex_text(snd_checksum, MAX_DIGEST_HEX_LENGTH) is no then
            give back {ok: no, store: [], clock: 0, entries: 0, duplicates: 0, skipped: 0, message: "snapshot checksum must be 64 hexadecimal characters"}
        end
        set snd_body to slice_safe(snd_clean, 65, length(snd_clean) - 65)
        if is_text(snd_key) then
            if byte_length(snd_key) > MAX_SECRET_BYTES then
                give back {ok: no, store: [], clock: 0, entries: 0, duplicates: 0, skipped: 0, message: "snapshot key is too long"}
            end
        end
        set snd_checksum_lower to lowercase(snd_checksum)
        set snd_has_key to no
        if is_text(snd_key) then
            if trim(snd_key) is not "" then
                set snd_has_key to yes
            end
        end
        // Parse the payload first and trust only the parsed top-level
        // "integrity" field. A raw substring scan over the body can be spoofed
        // by stored entry values that happen to contain the marker text and
        // would permanently brick otherwise valid snapshots.
        set snd_struct to json_structure_ok(snd_body)
        set snd_payload to nothing
        set snd_json_ok to no
        if snd_struct.ok is yes then
            try
                set snd_payload to json.parse(snd_body)
                set snd_json_ok to yes
            catch error of Error snd_problem
                set snd_json_ok to no
            end
        end
        if snd_json_ok is no or not is_record(snd_payload) then
            // Verify the checksum before surfacing payload shape errors so a
            // tampered body still reports a checksum mismatch.
            set snd_pre_verified to no
            if snd_has_key is yes then
                if constant_time_equal(lowercase(snapshot_mac_mode(snd_key, "hmac-sha256-v1", snd_body)), snd_checksum_lower) is yes then
                    set snd_pre_verified to yes
                end
                if constant_time_equal(lowercase(snapshot_mac_mode(snd_key, "keyed-sha256-v1", snd_body)), snd_checksum_lower) is yes then
                    set snd_pre_verified to yes
                end
            end
            if snd_pre_verified is no then
                set snd_sha_candidate to hash_sha256(snd_body)
                if constant_time_equal(snd_sha_candidate, snd_checksum_lower) is yes then
                    if snd_has_key is yes then
                        give back {ok: no, store: [], clock: 0, entries: 0, duplicates: 0, skipped: 0, message: "snapshot is unkeyed and cannot be loaded with a key"}
                    end
                else
                    give back {ok: no, store: [], clock: 0, entries: 0, duplicates: 0, skipped: 0, message: "snapshot checksum mismatch"}
                end
            end
            if snd_struct.ok is no then
                give back {ok: no, store: [], clock: 0, entries: 0, duplicates: 0, skipped: 0, message: "snapshot payload is not valid JSON: " + snd_struct.message}
            end
            if snd_json_ok is no then
                give back {ok: no, store: [], clock: 0, entries: 0, duplicates: 0, skipped: 0, message: "snapshot payload is not valid JSON"}
            end
            give back {ok: no, store: [], clock: 0, entries: 0, duplicates: 0, skipped: 0, message: "snapshot payload is not an object"}
        end
        set snd_integrity to ""
        set snd_integrity_raw to snd_payload.integrity
        if snd_integrity_raw is not nothing then
            if not is_text(snd_integrity_raw) then
                give back {ok: no, store: [], clock: 0, entries: 0, duplicates: 0, skipped: 0, message: "snapshot has a malformed integrity mode"}
            end
            set snd_integrity to lowercase(snd_integrity_raw)
        end
        if snd_integrity is "keyed-sha256-v1" then
            if not is_text(snd_key) then
                give back {ok: no, store: [], clock: 0, entries: 0, duplicates: 0, skipped: 0, message: "snapshot requires a key"}
            end
            if trim(snd_key) is "" then
                give back {ok: no, store: [], clock: 0, entries: 0, duplicates: 0, skipped: 0, message: "snapshot requires a key"}
            end
            if byte_length(snd_key) > MAX_SECRET_BYTES then
                give back {ok: no, store: [], clock: 0, entries: 0, duplicates: 0, skipped: 0, message: "snapshot key is too long"}
            end
            set snd_actual to snapshot_mac_mode(snd_key, "keyed-sha256-v1", snd_body)
            set snd_matched to constant_time_equal(lowercase(snd_actual), lowercase(snd_checksum))
            if snd_matched is no then
                give back {ok: no, store: [], clock: 0, entries: 0, duplicates: 0, skipped: 0, message: "snapshot checksum mismatch"}
            end
        else if snd_integrity is "hmac-sha256-v1" then
            if not is_text(snd_key) then
                give back {ok: no, store: [], clock: 0, entries: 0, duplicates: 0, skipped: 0, message: "snapshot requires a key"}
            end
            if trim(snd_key) is "" then
                give back {ok: no, store: [], clock: 0, entries: 0, duplicates: 0, skipped: 0, message: "snapshot requires a key"}
            end
            if byte_length(snd_key) > MAX_SECRET_BYTES then
                give back {ok: no, store: [], clock: 0, entries: 0, duplicates: 0, skipped: 0, message: "snapshot key is too long"}
            end
            set snd_actual to snapshot_mac_mode(snd_key, "hmac-sha256-v1", snd_body)
            set snd_matched to constant_time_equal(lowercase(snd_actual), lowercase(snd_checksum))
            if snd_matched is no then
                give back {ok: no, store: [], clock: 0, entries: 0, duplicates: 0, skipped: 0, message: "snapshot checksum mismatch"}
            end
        else if snd_integrity is "" or snd_integrity is "sha256" then
            set snd_actual to hash_sha256(snd_body)
            if constant_time_equal(lowercase(snd_actual), snd_checksum_lower) is no then
                give back {ok: no, store: [], clock: 0, entries: 0, duplicates: 0, skipped: 0, message: "snapshot checksum mismatch"}
            end
            if is_text(snd_key) then
                if trim(snd_key) is not "" then
                    give back {ok: no, store: [], clock: 0, entries: 0, duplicates: 0, skipped: 0, message: "snapshot is unkeyed and cannot be loaded with a key"}
                end
            end
        else
            give back {ok: no, store: [], clock: 0, entries: 0, duplicates: 0, skipped: 0, message: "unknown snapshot integrity mode"}
        end
        if snd_payload.format is not SNAPSHOT_FORMAT then
            give back {ok: no, store: [], clock: 0, entries: 0, duplicates: 0, skipped: 0, message: "unknown snapshot format"}
        end
        if snd_payload.version is not SNAPSHOT_VERSION then
            give back {ok: no, store: [], clock: 0, entries: 0, duplicates: 0, skipped: 0, message: "unsupported snapshot version"}
        end
        if not is_list(snd_payload.entries) then
            give back {ok: no, store: [], clock: 0, entries: 0, duplicates: 0, skipped: 0, message: "snapshot entries are not a list"}
        end
        if length(snd_payload.entries) > MAX_SNAPSHOT_ENTRIES then
            give back {ok: no, store: [], clock: 0, entries: 0, duplicates: 0, skipped: 0, message: "snapshot has too many entries"}
        end
        if is_list(snd_payload.expires) then
            if length(snd_payload.expires) > MAX_SNAPSHOT_ENTRIES then
                give back {ok: no, store: [], clock: 0, entries: 0, duplicates: 0, skipped: 0, message: "snapshot has too many expiry entries"}
            end
        end
        set snd_store to []
        set snd_duplicates to 0
        set snd_skipped to 0
        for each snd_entry in snd_payload.entries
            if not is_record(snd_entry) then
                set snd_skipped to snd_skipped + 1
            else if not is_text(snd_entry.key) or not is_text(snd_entry.value) then
                set snd_skipped to snd_skipped + 1
            else
                if store_get(snd_store, snd_entry.key).found is yes then
                    set snd_duplicates to snd_duplicates + 1
                end
                set snd_store to store_set(snd_store, snd_entry.key, snd_entry.value)
            end
        end
        set snd_expire_holder to {expires: []}
        if is_list(snd_payload.expires) then
            for each snd_expiry in snd_payload.expires
                if is_record(snd_expiry) and is_text(snd_expiry.key) and deadline_valid(snd_expiry.at) is yes then
                    set snd_exp_text to deadline_to_text(snd_expiry.at)
                    if snd_exp_text is not nothing and starts_with(snd_exp_text, "-") is no then
                        if store_get(snd_store, snd_expiry.key).found is yes then
                            set snd_expire_holder to expire_set(snd_expire_holder, snd_expiry.key, deadline_store_value(snd_exp_text))
                        end
                    end
                end
            end
        end
        set snd_clock to 0
        if snd_payload.clock is not nothing then
            if not is_number(snd_payload.clock) or not is_whole_number(snd_payload.clock) then
                give back {ok: no, store: [], clock: 0, entries: 0, duplicates: 0, skipped: 0, message: "snapshot clock is not a valid integer"}
            end
            if snd_payload.clock < 0 or snd_payload.clock > 9007199254740991 then
                give back {ok: no, store: [], clock: 0, entries: 0, duplicates: 0, skipped: 0, message: "snapshot clock is out of range"}
            end
            set snd_clock to floor(snd_payload.clock)
        end
        if snd_payload.saved_at is not nothing then
            if not is_number(snd_payload.saved_at) or not is_whole_number(snd_payload.saved_at) then
                give back {ok: no, store: [], clock: 0, entries: 0, duplicates: 0, skipped: 0, message: "snapshot saved_at is not a valid integer"}
            end
            if snd_payload.saved_at < 0 or snd_payload.saved_at > 9007199254740991 then
                give back {ok: no, store: [], clock: 0, entries: 0, duplicates: 0, skipped: 0, message: "snapshot saved_at is out of range"}
            end
            if floor(snd_payload.saved_at) > snd_clock then
                give back {ok: no, store: [], clock: 0, entries: 0, duplicates: 0, skipped: 0, message: "snapshot saved_at exceeds snapshot clock"}
            end
        end
        give back {ok: yes, store: snd_store, clock: snd_clock, expires: snd_expire_holder.expires, entries: length(snd_store), duplicates: snd_duplicates, skipped: snd_skipped, message: ""}
    end
    to snapshot_decode(snd_text)
        give back snapshot_decode_keyed(snd_text, nothing)
    end
    to save_snapshot(sav_server, sav_path)
        if not is_record(sav_server) then
            give back {ok: no, server: sav_server, path: sav_path, backup: "", bytes: 0, entries: 0, message: "server is not an object"}
        end
        if not is_text(sav_path) then
            give back {ok: no, server: sav_server, path: sav_path, backup: "", bytes: 0, entries: 0, message: "snapshot path must not be empty"}
        end
        if trim(sav_path) is "" then
            give back {ok: no, server: sav_server, path: sav_path, backup: "", bytes: 0, entries: 0, message: "snapshot path must not be empty"}
        end
        if path_is_safe(sav_path) is no then
            give back {ok: no, server: sav_server, path: sav_path, backup: "", bytes: 0, entries: 0, message: "unsafe snapshot path: " + path_safety_message(sav_path)}
        end
        set sav_target to path_target_ok(sav_server, sav_path)
        if sav_target.ok is no then
            give back {ok: no, server: sav_server, path: sav_path, backup: "", bytes: 0, entries: 0, message: "unsafe snapshot path: " + sav_target.message}
        end
        set sav_safe to ensure_safe_target(sav_path, "snapshot")
        if sav_safe.ok is no then
            give back {ok: no, server: sav_server, path: sav_path, backup: "", bytes: 0, entries: 0, message: sav_safe.message}
        end
        set sav_backup to sav_path + BACKUP_SUFFIX
        set sav_backup_safe to ensure_safe_target(sav_backup, "snapshot backup")
        if sav_backup_safe.ok is no then
            give back {ok: no, server: sav_server, path: sav_path, backup: "", bytes: 0, entries: 0, message: sav_backup_safe.message}
        end
        set sav_server to purge_expired(sav_server)
        set sav_encoded to snapshot_encode(sav_server)
        if sav_encoded.ok is no then
            give back {ok: no, server: sav_server, path: sav_path, backup: "", bytes: 0, entries: 0, message: sav_encoded.message}
        end
        if byte_length(sav_encoded.text) > MAX_SNAPSHOT_BYTES then
            give back {ok: no, server: sav_server, path: sav_path, backup: "", bytes: 0, entries: 0, message: "snapshot exceeds maximum size"}
        end
        set sav_temp_choice to temp_path_unique(sav_path, "snapshot", sav_encoded.text)
        if sav_temp_choice.ok is no then
            give back {ok: no, server: sav_server, path: sav_path, backup: "", bytes: 0, entries: 0, message: "unsafe snapshot temp path: " + sav_temp_choice.message}
        end
        set sav_temporary to sav_temp_choice.path
        set sav_backup_temp_choice to temp_path_unique(sav_backup, "snapshot-backup", sav_encoded.text)
        if sav_backup_temp_choice.ok is no then
            remove_quiet(sav_temporary)
            give back {ok: no, server: sav_server, path: sav_path, backup: "", bytes: 0, entries: 0, message: "unsafe snapshot backup temp path: " + sav_backup_temp_choice.message}
        end
        set sav_backup_temporary to sav_backup_temp_choice.path
        try
            set sav_probe to path_exists_safe(sav_path)
            if sav_probe.ok is no then
                remove_quiet(sav_temporary)
                remove_quiet(sav_backup_temporary)
                give back {ok: no, server: sav_server, path: sav_path, backup: "", bytes: 0, entries: 0, message: "cannot probe snapshot: " + sav_probe.message}
            end
            if sav_probe.exists is yes then
                if path_is_symlink(sav_path) is yes or path_has_symlink_component(sav_path) is yes then
                    remove_quiet(sav_temporary)
                    remove_quiet(sav_backup_temporary)
                    give back {ok: no, server: sav_server, path: sav_path, backup: "", bytes: 0, entries: 0, message: "unsafe snapshot path: refuses symlink target"}
                end
                set sav_current_read to read_file_capped(sav_path, MAX_SNAPSHOT_BYTES, "snapshot")
                if sav_current_read.ok is no then
                    remove_quiet(sav_temporary)
                    remove_quiet(sav_backup_temporary)
                    give back {ok: no, server: sav_server, path: sav_path, backup: "", bytes: 0, entries: 0, message: sav_current_read.message}
                end
                set sav_current to sav_current_read.text
                files.write(sav_backup_temporary, sav_current)
                if path_is_symlink(sav_backup_temporary) is yes or path_has_symlink_component(sav_backup_temporary) is yes then
                    remove_quiet(sav_temporary)
                    remove_quiet(sav_backup_temporary)
                    give back {ok: no, server: sav_server, path: sav_path, backup: "", bytes: 0, entries: 0, message: "unsafe snapshot backup temp path: refuses symlink target"}
                end
                if path_is_symlink(sav_backup) is yes or path_has_symlink_component(sav_backup) is yes then
                    remove_quiet(sav_temporary)
                    remove_quiet(sav_backup_temporary)
                    give back {ok: no, server: sav_server, path: sav_path, backup: "", bytes: 0, entries: 0, message: "unsafe snapshot backup path: refuses symlink target"}
                end
                files.rename(sav_backup_temporary, sav_backup)
            else
                files.write(sav_backup_temporary, sav_encoded.text)
                if path_is_symlink(sav_backup_temporary) is yes or path_has_symlink_component(sav_backup_temporary) is yes then
                    remove_quiet(sav_temporary)
                    remove_quiet(sav_backup_temporary)
                    give back {ok: no, server: sav_server, path: sav_path, backup: "", bytes: 0, entries: 0, message: "unsafe snapshot backup temp path: refuses symlink target"}
                end
                if path_is_symlink(sav_backup) is yes or path_has_symlink_component(sav_backup) is yes then
                    remove_quiet(sav_temporary)
                    remove_quiet(sav_backup_temporary)
                    give back {ok: no, server: sav_server, path: sav_path, backup: "", bytes: 0, entries: 0, message: "unsafe snapshot backup path: refuses symlink target"}
                end
                files.rename(sav_backup_temporary, sav_backup)
            end
            if path_is_symlink(sav_temporary) is yes or path_has_symlink_component(sav_temporary) is yes then
                remove_quiet(sav_temporary)
                remove_quiet(sav_backup_temporary)
                give back {ok: no, server: sav_server, path: sav_path, backup: "", bytes: 0, entries: 0, message: "unsafe snapshot temp path: refuses symlink target"}
            end
            files.write(sav_temporary, sav_encoded.text)
            if path_is_symlink(sav_temporary) is yes or path_has_symlink_component(sav_temporary) is yes then
                remove_quiet(sav_temporary)
                give back {ok: no, server: sav_server, path: sav_path, backup: "", bytes: 0, entries: 0, message: "unsafe snapshot temp path: refuses symlink target"}
            end
            if path_is_symlink(sav_path) is yes or path_has_symlink_component(sav_path) is yes then
                remove_quiet(sav_temporary)
                give back {ok: no, server: sav_server, path: sav_path, backup: "", bytes: 0, entries: 0, message: "unsafe snapshot path: refuses symlink target"}
            end
            files.rename(sav_temporary, sav_path)
            set sav_verified to verify_file_text(sav_path, sav_encoded.text, "snapshot")
            if sav_verified.ok is no then
                give back {ok: no, server: sav_server, path: sav_path, backup: "", bytes: 0, entries: 0, message: sav_verified.message}
            end
        catch error of Error sav_problem
            remove_quiet(sav_temporary)
            remove_quiet(sav_backup_temporary)
            give back {ok: no, server: sav_server, path: sav_path, backup: "", bytes: 0, entries: 0, message: "cannot save snapshot: " + sav_problem.message}
        end
        set sav_server.persistence_path to sav_path
        set sav_server.last_saved to sav_server.clock
        set sav_server.dirty to 0
        set sav_server to bump_stat(sav_server, "saves", 1)
        give back {ok: yes, server: sav_server, path: sav_path, backup: sav_backup, bytes: byte_length(sav_encoded.text), entries: sav_encoded.entries, message: ""}
    end
    to load_snapshot(loa_server, loa_path)
        if not is_record(loa_server) then
            give back {ok: no, server: loa_server, path: loa_path, entries: 0, recovered: no, message: "server is not an object"}
        end
        if not is_text(loa_path) then
            give back {ok: no, server: loa_server, path: loa_path, entries: 0, recovered: no, message: "snapshot path must not be empty"}
        end
        if trim(loa_path) is "" then
            give back {ok: no, server: loa_server, path: loa_path, entries: 0, recovered: no, message: "snapshot path must not be empty"}
        end
        if path_is_safe(loa_path) is no then
            give back {ok: no, server: loa_server, path: loa_path, entries: 0, recovered: no, message: "unsafe snapshot path: " + path_safety_message(loa_path)}
        end
        set loa_target to path_target_ok(loa_server, loa_path)
        if loa_target.ok is no then
            give back {ok: no, server: loa_server, path: loa_path, entries: 0, recovered: no, message: "unsafe snapshot path: " + loa_target.message}
        end
        set loa_backup_path to loa_path + BACKUP_SUFFIX
        set loa_probe_main to path_exists_safe(loa_path)
        if loa_probe_main.ok is no then
            give back {ok: no, server: loa_server, path: loa_path, entries: 0, recovered: no, message: "cannot read snapshot: " + loa_probe_main.message}
        end
        set loa_probe_backup to path_exists_safe(loa_backup_path)
        if loa_probe_backup.ok is no then
            give back {ok: no, server: loa_server, path: loa_path, entries: 0, recovered: no, message: "cannot read snapshot: " + loa_probe_backup.message}
        end
        set loa_candidates to []
        if loa_probe_main.exists is yes then
            set loa_candidates to push(loa_candidates, loa_path)
        end
        if loa_probe_backup.exists is yes then
            set loa_candidates to push(loa_candidates, loa_backup_path)
        end
        if length(loa_candidates) is 0 then
            give back {ok: no, server: loa_server, path: loa_path, entries: 0, recovered: no, message: "snapshot not found: " + loa_path}
        end
        set loa_last_error to ""
        set loa_recovered to no
        for each loa_candidate in loa_candidates
            set loa_read to read_file_capped(loa_candidate, MAX_SNAPSHOT_BYTES, "snapshot")
            set loa_text to loa_read.text
            set loa_read_ok to loa_read.ok
            if loa_read.ok is no then
                set loa_last_error to loa_read.message
            end
            if loa_read_ok is yes then
                set loa_key to nothing
                if is_text(loa_server.snapshot_key) then
                    if trim(loa_server.snapshot_key) is not "" then
                        set loa_key to loa_server.snapshot_key
                    end
                end
                set loa_decoded to snapshot_decode_keyed(loa_text, loa_key)
                if loa_decoded.ok is yes then
                    if loa_decoded.entries > key_limit(loa_server) then
                        set loa_last_error to "snapshot exceeds the configured key limit"
                    else if store_total_bytes({store: loa_decoded.store}) > store_byte_limit(loa_server) then
                        set loa_last_error to "snapshot exceeds the configured store byte limit"
                    else
                        set loa_value_ok to yes
                        for each loa_entry in loa_decoded.store
                            if value_within_limit(loa_server, arg_text(loa_entry.value)) is no then
                                set loa_value_ok to no
                            end
                        end
                        if loa_value_ok is no then
                            set loa_last_error to "snapshot contains a value that exceeds the configured value limit"
                        else
                            set loa_server.store to loa_decoded.store
                    set loa_server to store_index_sync(loa_server)
                    set loa_versions to []
                    for each loa_entry in loa_decoded.store
                        set loa_versions to push(loa_versions, {key: loa_entry.key, version: 1})
                    end
                    set loa_server.versions to loa_versions
                    if is_list(loa_decoded.expires) then
                        set loa_server.expires to loa_decoded.expires
                    else
                        set loa_server.expires to []
                    end
                    set loa_server to expires_sync(loa_server)
                    if loa_decoded.clock > loa_server.clock then
                        set loa_server.clock to loa_decoded.clock
                    end
                    set loa_server.persistence_path to loa_path
                    set loa_server.last_saved to loa_decoded.clock
                    set loa_server.last_load to loa_server.clock
                    set loa_server.dirty to 0
                    if loa_candidate is not loa_path then
                        set loa_recovered to yes
                    end
                    set loa_server to bump_stat(loa_server, "loads", 1)
                    give back {ok: yes, server: loa_server, path: loa_path, entries: loa_decoded.entries, duplicates: loa_decoded.duplicates, skipped: loa_decoded.skipped, recovered: loa_recovered, message: ""}
                        end
                    end
                else
                    set loa_last_error to loa_decoded.message
                end
            end
        end
        give back {ok: no, server: loa_server, path: loa_path, entries: 0, recovered: no, message: loa_last_error}
    end
    to aof_cache_load(acl_server)
        if not is_record(acl_server) then
            give back {ok: no, server: acl_server, message: "server is not an object"}
        end
        if is_text(acl_server.aof_path) and trim(acl_server.aof_path) is not "" then
            if acl_server.aof_bytes_path is acl_server.aof_path and is_number(acl_server.aof_bytes) and acl_server.aof_bytes >= 0 then
                give back {ok: yes, server: acl_server, message: ""}
            end
            set acl_total to 0
            set acl_probe to path_exists_safe(acl_server.aof_path)
            if acl_probe.ok is no then
                give back {ok: no, server: acl_server, message: "cannot probe append-only file: " + acl_probe.message}
            end
            if acl_probe.exists is yes then
                set acl_read to read_file_capped(acl_server.aof_path, aof_byte_limit(acl_server), "append-only file")
                if acl_read.ok is no then
                    give back {ok: no, server: acl_server, message: acl_read.message}
                end
                set acl_total to byte_length(acl_read.text)
            end
            set acl_server.aof_bytes_path to acl_server.aof_path
            set acl_server.aof_bytes to acl_total
        end
        give back {ok: yes, server: acl_server, message: ""}
    end
    to aof_append_limited(aof_path, aof_command, aof_limit)
        if not is_text(aof_path) then
            give back {ok: no, path: aof_path, bytes: 0, message: "append-only file path must not be empty"}
        end
        if trim(aof_path) is "" then
            give back {ok: no, path: aof_path, bytes: 0, message: "append-only file path must not be empty"}
        end
        if path_is_safe(aof_path) is no then
            give back {ok: no, path: aof_path, bytes: 0, message: "unsafe append-only file path: " + path_safety_message(aof_path)}
        end
        set aof_eff_limit to DEFAULT_MAX_AOF_BYTES
        if is_whole_number(aof_limit) then
            if aof_limit > 0 then
                set aof_eff_limit to floor(aof_limit)
            end
        end
        set aof_append_safe to ensure_safe_target(aof_path, "append-only file")
        if aof_append_safe.ok is no then
            give back {ok: no, path: aof_path, bytes: 0, message: aof_append_safe.message}
        end
        if not is_list(aof_command) or length(aof_command) is 0 then
            give back {ok: no, path: aof_path, bytes: 0, message: "append-only command must be a non-empty list"}
        end
        set aof_encoded to encode_command(aof_command)
        if aof_encoded is "" then
            give back {ok: no, path: aof_path, bytes: 0, message: "cannot encode append-only command"}
        end
        set aof_existing_bytes to 0
        set aof_original to ""
        set aof_probe to path_exists_safe(aof_path)
        if aof_probe.ok is no then
            give back {ok: no, path: aof_path, bytes: 0, message: "cannot probe append-only file: " + aof_probe.message}
        end
        if aof_probe.exists is yes then
            set aof_meta_ok to no
            try
                set aof_meta to files.lstat(aof_path)
                if is_record(aof_meta) and is_number(aof_meta.size) then
                    if aof_meta.size < 0 then
                        give back {ok: no, path: aof_path, bytes: 0, message: "append-only file size is invalid"}
                    end
                    set aof_existing_bytes to aof_meta.size
                    set aof_meta_ok to yes
                end
            catch error
                set aof_meta_ok to no
            end
            set aof_read to read_file_capped(aof_path, aof_eff_limit, "append-only file")
            if aof_read.ok is no then
                give back {ok: no, path: aof_path, bytes: 0, message: aof_read.message}
            end
            set aof_original to aof_read.text
            set aof_existing_bytes to byte_length(aof_original)
        end
        set aof_encoded_bytes to byte_length(aof_encoded)
        if aof_existing_bytes + aof_encoded_bytes > aof_eff_limit then
            give back {ok: no, path: aof_path, bytes: 0, message: "append-only file exceeds maximum size"}
        end
        set aof_expected to aof_original + aof_encoded
        try
            if path_is_symlink(aof_path) is yes or path_has_symlink_component(aof_path) is yes then
                give back {ok: no, path: aof_path, bytes: 0, message: "unsafe append-only file path: refuses symlink target"}
            end
            files.append(aof_path, aof_encoded)
            if path_is_symlink(aof_path) is yes or path_has_symlink_component(aof_path) is yes then
                set aof_append_error to "unsafe append-only file path: refuses symlink target"
            else
                set aof_after to read_file_capped(aof_path, aof_eff_limit, "append-only file")
                if aof_after.ok is no then
                    set aof_append_error to "cannot verify append-only append: " + aof_after.message
                else if aof_after.text is not aof_expected then
                    set aof_append_error to "append-only append verification failed: content mismatch"
                else
                    set aof_append_error to ""
                end
            end
            if aof_append_error is not "" then
                set aof_rollback_ok to yes
                if aof_probe.exists is yes then
                    set aof_rollback to write_file_atomic(aof_path, aof_original, "append-only rollback")
                    if aof_rollback.ok is no then
                        set aof_rollback_ok to no
                        set aof_append_error to aof_append_error + "; rollback failed: " + aof_rollback.message
                    end
                else
                    set aof_rollback to remove_checked(aof_path)
                    if aof_rollback.ok is no then
                        set aof_rollback_ok to no
                        set aof_append_error to aof_append_error + "; rollback failed: " + aof_rollback.message
                    end
                end
                give back {ok: no, path: aof_path, bytes: 0, message: aof_append_error}
            end
        catch error of Error aof_append_problem
            set aof_append_error to "cannot append append-only file: " + aof_append_problem.message
            if aof_probe.exists is yes then
                set aof_rollback to write_file_atomic(aof_path, aof_original, "append-only rollback")
                if aof_rollback.ok is no then
                    set aof_append_error to aof_append_error + "; rollback failed: " + aof_rollback.message
                end
            else
                set aof_rollback to remove_checked(aof_path)
                if aof_rollback.ok is no then
                    set aof_append_error to aof_append_error + "; rollback failed: " + aof_rollback.message
                end
            end
            give back {ok: no, path: aof_path, bytes: 0, message: aof_append_error}
        end
        give back {ok: yes, path: aof_path, bytes: aof_encoded_bytes, message: ""}
    end
    to aof_append(aof_path, aof_command)
        give back aof_append_limited(aof_path, aof_command, DEFAULT_MAX_AOF_BYTES)
    end
    to aof_rewrite(aof_server, aof_path)
        if not is_record(aof_server) then
            give back {ok: no, server: aof_server, path: aof_path, commands: 0, bytes: 0, message: "server is not an object"}
        end
        if not is_text(aof_path) then
            give back {ok: no, server: aof_server, path: aof_path, commands: 0, bytes: 0, message: "append-only file path must not be empty"}
        end
        if trim(aof_path) is "" then
            give back {ok: no, server: aof_server, path: aof_path, commands: 0, bytes: 0, message: "append-only file path must not be empty"}
        end
        if path_is_safe(aof_path) is no then
            give back {ok: no, server: aof_server, path: aof_path, commands: 0, bytes: 0, message: "unsafe append-only file path: " + path_safety_message(aof_path)}
        end
        set aof_target to path_target_ok(aof_server, aof_path)
        if aof_target.ok is no then
            give back {ok: no, server: aof_server, path: aof_path, commands: 0, bytes: 0, message: "unsafe append-only file path: " + aof_target.message}
        end
        set aof_safe to ensure_safe_target(aof_path, "append-only file")
        if aof_safe.ok is no then
            give back {ok: no, server: aof_server, path: aof_path, commands: 0, bytes: 0, message: aof_safe.message}
        end
        set aof_server to purge_expired(aof_server)
        set aof_chunks to []
        set aof_total to 0
        set aof_limit to aof_byte_limit(aof_server)
        set aof_count to 0
        if is_list(aof_server.store) then
            for each aof_entry in aof_server.store
                set aof_chunk to encode_command(["SET", arg_text(aof_entry.key), arg_text(aof_entry.value)])
                set aof_chunks to push(aof_chunks, aof_chunk)
                set aof_total to aof_total + byte_length(aof_chunk)
                set aof_count to aof_count + 1
                set aof_deadline to expire_at(aof_server, aof_entry.key)
                if aof_deadline is not nothing then
                    set aof_chunk to encode_command(["PEXPIREAT", arg_text(aof_entry.key), to_text(aof_deadline)])
                    set aof_chunks to push(aof_chunks, aof_chunk)
                    set aof_total to aof_total + byte_length(aof_chunk)
                    set aof_count to aof_count + 1
                end
                if aof_total > aof_limit then
                    give back {ok: no, server: aof_server, path: aof_path, commands: 0, bytes: 0, message: "append-only file exceeds maximum size"}
                end
            end
        end
        if aof_total > aof_limit then
            give back {ok: no, server: aof_server, path: aof_path, commands: 0, bytes: 0, message: "append-only file exceeds maximum size"}
        end
        set aof_content to join(aof_chunks, "")
        set aof_temp_choice to temp_path_unique(aof_path, "rewrite", aof_content)
        if aof_temp_choice.ok is no then
            give back {ok: no, server: aof_server, path: aof_path, commands: 0, bytes: 0, message: "unsafe append-only file temp path: " + aof_temp_choice.message}
        end
        set aof_temporary to aof_temp_choice.path
        try
            if path_is_symlink(aof_temporary) is yes or path_has_symlink_component(aof_temporary) is yes then
                give back {ok: no, server: aof_server, path: aof_path, commands: 0, bytes: 0, message: "unsafe append-only file temp path: refuses symlink target"}
            end
            files.write(aof_temporary, aof_content)
            set aof_temp_verified to verify_file_text(aof_temporary, aof_content, "append-only rewrite")
            if aof_temp_verified.ok is no then
                remove_quiet(aof_temporary)
                give back {ok: no, server: aof_server, path: aof_path, commands: 0, bytes: 0, message: aof_temp_verified.message}
            end
            if path_is_symlink(aof_path) is yes or path_has_symlink_component(aof_path) is yes then
                remove_quiet(aof_temporary)
                give back {ok: no, server: aof_server, path: aof_path, commands: 0, bytes: 0, message: "unsafe append-only file path: refuses symlink target"}
            end
            files.rename(aof_temporary, aof_path)
            set aof_verified to verify_file_text(aof_path, aof_content, "append-only rewrite")
            if aof_verified.ok is no then
                give back {ok: no, server: aof_server, path: aof_path, commands: 0, bytes: 0, message: aof_verified.message}
            end
        catch error of Error aof_problem
            remove_quiet(aof_temporary)
            give back {ok: no, server: aof_server, path: aof_path, commands: 0, bytes: 0, message: "cannot rewrite append-only file: " + aof_problem.message}
        end
        set aof_server.aof_path to aof_path
        set aof_server.aof_bytes_path to aof_path
        set aof_server.aof_bytes to byte_length(aof_content)
        set aof_server to bump_stat(aof_server, "aof_appends", aof_count)
        give back {ok: yes, server: aof_server, path: aof_path, commands: aof_count, bytes: byte_length(aof_content), message: ""}
    end
    to aof_clock_millis(acm_clock)
        set acm_text to decimal_from_value(acm_clock)
        if acm_text is nothing then
            give back nothing
        end
        give back multiply_decimal_small(acm_text, 1000)
    end
    to aof_deadline_relative(adr_mode, adr_value_text, adr_now)
        set adr_value to parse_int64_text(arg_text(adr_value_text))
        set adr_now_text to decimal_from_value(adr_now)
        if adr_value is nothing or adr_now_text is nothing then
            give back {ok: no, text: "0", message: "invalid deadline value"}
        end
        if adr_mode is "EX" then
            set adr_added to signed_add(adr_now_text, adr_value)
            if adr_added.overflow is yes then
                give back {ok: no, text: "0", message: "deadline overflow"}
            end
            give back {ok: yes, text: adr_added.text, message: ""}
        end
        if adr_mode is "PX" then
            set adr_now_ms to aof_clock_millis(adr_now)
            if adr_now_ms is nothing then
                give back {ok: no, text: "0", message: "invalid clock value"}
            end
            give back deadline_from_mode("PX", adr_value, adr_now_ms)
        end
        give back {ok: no, text: "0", message: "invalid deadline mode"}
    end
    to aof_rewrite_expiry_options(aro_command, aro_start, aro_now)
        set aro_out to []
        if not is_list(aro_command) then
            give back aro_out
        end
        set aro_i to 0
        while aro_i < length(aro_command)
            set aro_arg to aro_command[aro_i]
            set aro_opt to uppercase(arg_text(aro_arg))
            if aro_i >= aro_start and (aro_opt is "EX" or aro_opt is "PX") then
                if aro_i + 1 < length(aro_command) then
                    set aro_exp_text to arg_text(aro_command[aro_i + 1])
                    set aro_number to parse_int64_text(aro_exp_text)
                    if aro_number is not nothing then
                        set aro_mode to "EX"
                        set aro_target to "EXAT"
                        if aro_opt is "PX" then
                            set aro_mode to "PX"
                            set aro_target to "PXAT"
                        end
                        set aro_built to aof_deadline_relative(aro_mode, aro_exp_text, aro_now)
                        if aro_built.ok is yes then
                            set aro_out to push(aro_out, aro_target)
                            set aro_out to push(aro_out, aro_built.text)
                            set aro_i to aro_i + 2
                            skip
                        end
                    end
                end
            end
            set aro_out to push(aro_out, aro_arg)
            set aro_i to aro_i + 1
        end
        give back aro_out
    end
    to aof_normalize_write(anw_now, anw_command)
        if not is_list(anw_command) or length(anw_command) is 0 then
            give back anw_command
        end
        set anw_name to uppercase(arg_text(anw_command[0]))
        if anw_name is "SETEX" or anw_name is "PSETEX" then
            if length(anw_command) is not 4 then
                give back anw_command
            end
            set anw_exp_text to arg_text(anw_command[2])
            set anw_expire to parse_int64_text(anw_exp_text)
            if anw_expire is nothing then
                give back anw_command
            end
            if int_text_positive(anw_expire) is no then
                give back anw_command
            end
            set anw_mode to "EX"
            set anw_header to "EXAT"
            if anw_name is "PSETEX" then
                set anw_mode to "PX"
                set anw_header to "PXAT"
            end
            set anw_built to aof_deadline_relative(anw_mode, anw_exp_text, anw_now)
            if anw_built.ok is no then
                give back anw_command
            end
            give back ["SET", anw_command[1], anw_command[3], anw_header, anw_built.text]
        end
        if anw_name is "EXPIRE" or anw_name is "PEXPIRE" then
            if length(anw_command) < 3 then
                give back anw_command
            end
            set anw_exp_text to arg_text(anw_command[2])
            set anw_expire to parse_int64_text(anw_exp_text)
            if anw_expire is nothing then
                give back anw_command
            end
            set anw_mode to "EX"
            set anw_header to "EXPIREAT"
            if anw_name is "PEXPIRE" then
                set anw_mode to "PX"
                set anw_header to "PEXPIREAT"
            end
            set anw_built to aof_deadline_relative(anw_mode, anw_exp_text, anw_now)
            if anw_built.ok is no then
                give back anw_command
            end
            set anw_out to [anw_header, anw_command[1], anw_built.text]
            set anw_i to 3
            while anw_i < length(anw_command)
                set anw_out to push(anw_out, anw_command[anw_i])
                set anw_i to anw_i + 1
            end
            give back anw_out
        end
        if anw_name is "SET" then
            give back aof_rewrite_expiry_options(anw_command, 3, anw_now)
        end
        if anw_name is "GETEX" then
            give back aof_rewrite_expiry_options(anw_command, 2, anw_now)
        end
        give back anw_command
    end
    to command_is_write(cmd_name)
        set ciw_spec to command_spec_find(arg_text(cmd_name))
        if ciw_spec is nothing then
            give back no
        end
        set ciw_write to no
        set ciw_admin to no
        if is_list(ciw_spec.flags) then
            for each ciw_flag in ciw_spec.flags
                if ciw_flag is "write" then
                    set ciw_write to yes
                end
                if ciw_flag is "admin" then
                    set ciw_admin to yes
                end
            end
        end
        if ciw_write is yes and ciw_admin is no then
            give back yes
        end
        give back no
    end
    to aof_log_command(log_server, log_command)
        if not is_record(log_server) then
            give back {ok: no, server: log_server, appended: 0, message: "server is not an object"}
        end
        if log_server.aof_auto is not yes then
            give back {ok: yes, server: log_server, appended: 0, message: ""}
        end
        if not is_list(log_command) or length(log_command) is 0 then
            give back {ok: yes, server: log_server, appended: 0, message: ""}
        end
        if command_is_write(log_command[0]) is no then
            give back {ok: yes, server: log_server, appended: 0, message: ""}
        end
        if not is_text(log_server.aof_path) then
            set log_server to bump_stat(log_server, "errors", 1)
            give back {ok: no, server: log_server, appended: 0, message: "append-only file path is not configured"}
        end
        if trim(log_server.aof_path) is "" then
            set log_server to bump_stat(log_server, "errors", 1)
            give back {ok: no, server: log_server, appended: 0, message: "append-only file path is not configured"}
        end
        set log_durable to aof_normalize_write(log_server.clock, log_command)
        set log_encoded to encode_command(log_durable)
        set log_cache to aof_cache_load(log_server)
        set log_server to log_cache.server
        if log_cache.ok is no then
            set log_server to bump_stat(log_server, "errors", 1)
            give back {ok: no, server: log_server, appended: 0, message: log_cache.message}
        end
        if log_server.aof_bytes + byte_length(log_encoded) > aof_byte_limit(log_server) then
            set log_server to bump_stat(log_server, "errors", 1)
            give back {ok: no, server: log_server, appended: 0, message: "append-only file exceeds maximum size"}
        end
        set log_result to aof_append_limited(log_server.aof_path, log_durable, aof_byte_limit(log_server))
        if log_result.ok is no then
            set log_server to bump_stat(log_server, "errors", 1)
            give back {ok: no, server: log_server, appended: 0, message: log_result.message}
        end
        set log_server.aof_bytes to log_server.aof_bytes + log_result.bytes
        set log_server.aof_bytes_path to log_server.aof_path
        set log_server to bump_stat(log_server, "aof_appends", 1)
        give back {ok: yes, server: log_server, appended: 1, message: ""}
    end
    to snapshot_verify_keyed(svp_path, svp_key)
        if not is_text(svp_path) then
            give back {ok: no, path: svp_path, entries: 0, clock: 0, duplicates: 0, skipped: 0, message: "snapshot path must not be empty"}
        end
        if trim(svp_path) is "" then
            give back {ok: no, path: svp_path, entries: 0, clock: 0, duplicates: 0, skipped: 0, message: "snapshot path must not be empty"}
        end
        if path_is_safe(svp_path) is no then
            give back {ok: no, path: svp_path, entries: 0, clock: 0, duplicates: 0, skipped: 0, message: "unsafe snapshot path: " + path_safety_message(svp_path)}
        end
        set svp_probe to path_exists_safe(svp_path)
        if svp_probe.ok is no then
            give back {ok: no, path: svp_path, entries: 0, clock: 0, duplicates: 0, skipped: 0, message: "cannot probe snapshot: " + svp_probe.message}
        end
        if svp_probe.exists is no then
            give back {ok: no, path: svp_path, entries: 0, clock: 0, duplicates: 0, skipped: 0, message: "snapshot not found: " + svp_path}
        end
        set svp_read to read_file_capped(svp_path, MAX_SNAPSHOT_BYTES, "snapshot")
        if svp_read.ok is no then
            give back {ok: no, path: svp_path, entries: 0, clock: 0, duplicates: 0, skipped: 0, message: svp_read.message}
        end
        set svp_text to svp_read.text
        set svp_decoded to snapshot_decode_keyed(svp_text, svp_key)
        give back {ok: svp_decoded.ok, path: svp_path, entries: svp_decoded.entries, clock: svp_decoded.clock, duplicates: svp_decoded.duplicates, skipped: svp_decoded.skipped, message: svp_decoded.message}
    end
    to snapshot_verify(svp_path)
        give back snapshot_verify_keyed(svp_path, nothing)
    end
    to aof_verify(vfy_path)
        if not is_text(vfy_path) then
            give back {ok: no, path: vfy_path, frames: 0, bytes: 0, valid_bytes: 0, truncated: no, invalid: no, message: "append-only file path must not be empty"}
        end
        if trim(vfy_path) is "" then
            give back {ok: no, path: vfy_path, frames: 0, bytes: 0, valid_bytes: 0, truncated: no, invalid: no, message: "append-only file path must not be empty"}
        end
        if path_is_safe(vfy_path) is no then
            give back {ok: no, path: vfy_path, frames: 0, bytes: 0, valid_bytes: 0, truncated: no, invalid: no, message: "unsafe append-only file path: " + path_safety_message(vfy_path)}
        end
        set vfy_probe to path_exists_safe(vfy_path)
        if vfy_probe.ok is no then
            give back {ok: no, path: vfy_path, frames: 0, bytes: 0, valid_bytes: 0, truncated: no, invalid: no, message: "cannot probe append-only file: " + vfy_probe.message}
        end
        if vfy_probe.exists is no then
            give back {ok: no, path: vfy_path, frames: 0, bytes: 0, valid_bytes: 0, truncated: no, invalid: no, message: "append-only file not found: " + vfy_path}
        end
        set vfy_read to read_file_capped(vfy_path, DEFAULT_MAX_AOF_BYTES, "append-only file")
        if vfy_read.ok is no then
            give back {ok: no, path: vfy_path, frames: 0, bytes: 0, valid_bytes: 0, truncated: no, invalid: no, message: vfy_read.message}
        end
        set vfy_text to vfy_read.text
        set vfy_offset to 0
        set vfy_valid_chars to 0
        set vfy_frames to 0
        set vfy_truncated to no
        set vfy_invalid to no
        set vfy_message to ""
        while vfy_offset < length(vfy_text)
            set vfy_skipping to yes
            set vfy_skipped to no
            while vfy_skipping is yes and vfy_offset < length(vfy_text)
                set vfy_lead to char_at(vfy_text, vfy_offset)
                if vfy_lead is "\r" or vfy_lead is "\n" or vfy_lead is " " or vfy_lead is "\t" then
                    set vfy_offset to vfy_offset + 1
                    set vfy_skipped to yes
                else
                    set vfy_skipping to no
                end
            end
            if vfy_offset >= length(vfy_text) then
                if vfy_skipped is yes then
                    set vfy_truncated to yes
                    set vfy_message to "truncated append-only tail"
                end
                break
            end
            set vfy_is_array to no
            if char_at(vfy_text, vfy_offset) is "*" then
                set vfy_is_array to yes
            end
            if vfy_is_array is no then
                set vfy_invalid to yes
                set vfy_message to "AOF/replay requires RESP array frames"
                break
            end
            set vfy_parsed to parse_command_at(vfy_text, vfy_offset)
            if vfy_parsed.need_more is yes then
                set vfy_truncated to yes
                set vfy_message to "truncated append-only tail"
                break
            end
            if vfy_parsed.ok is no then
                set vfy_invalid to yes
                set vfy_message to "invalid append-only command: " + vfy_parsed.message
                break
            end
            if vfy_parsed.next <= vfy_offset then
                break
            end
            set vfy_offset to vfy_parsed.next
            if command_has_null(vfy_parsed.command) is yes then
                set vfy_invalid to yes
                set vfy_message to "invalid append-only command: null bulk string is not allowed in append-only command"
                break
            end
            set vfy_name to ""
            if length(vfy_parsed.command) > 0 then
                set vfy_name to uppercase(arg_text(vfy_parsed.command[0]))
            end
            if vfy_name is "" or command_is_write(vfy_name) is no then
                set vfy_invalid to yes
                if vfy_is_array is yes then
                    set vfy_message to "non-write or unsupported command in append-only file"
                else
                    set vfy_message to "AOF/replay requires RESP array frames; non-write or unsupported inline command"
                end
                break
            end
            set vfy_valid_chars to vfy_offset
            if length(vfy_parsed.command) > 0 then
                set vfy_frames to vfy_frames + 1
            end
        end
        set vfy_valid to byte_length(slice_safe(vfy_text, 0, vfy_valid_chars))
        give back {ok: vfy_invalid is no, path: vfy_path, frames: vfy_frames, bytes: byte_length(vfy_text), valid_bytes: vfy_valid, truncated: vfy_truncated, invalid: vfy_invalid, message: vfy_message}
    end
    to aof_repair(rpr_path)
        if not is_text(rpr_path) then
            give back {ok: no, path: rpr_path, repaired: no, frames: 0, bytes: 0, dropped: 0, backup: "", message: "append-only file path must not be empty"}
        end
        if trim(rpr_path) is "" then
            give back {ok: no, path: rpr_path, repaired: no, frames: 0, bytes: 0, dropped: 0, backup: "", message: "append-only file path must not be empty"}
        end
        if path_is_safe(rpr_path) is no then
            give back {ok: no, path: rpr_path, repaired: no, frames: 0, bytes: 0, dropped: 0, backup: "", message: "unsafe append-only file path: " + path_safety_message(rpr_path)}
        end
        set rpr_safe to ensure_safe_target(rpr_path, "append-only file")
        if rpr_safe.ok is no then
            give back {ok: no, path: rpr_path, repaired: no, frames: 0, bytes: 0, dropped: 0, backup: "", message: rpr_safe.message}
        end
        set rpr_verified to aof_verify(rpr_path)
        if rpr_verified.invalid is not yes and rpr_verified.truncated is not yes then
            give back {ok: rpr_verified.ok, path: rpr_path, repaired: no, frames: rpr_verified.frames, bytes: rpr_verified.bytes, dropped: 0, backup: "", message: rpr_verified.message}
        end
        set rpr_probe to path_exists_safe(rpr_path)
        if rpr_probe.ok is no then
            give back {ok: no, path: rpr_path, repaired: no, frames: 0, bytes: 0, dropped: 0, backup: "", message: "cannot probe append-only file: " + rpr_probe.message}
        end
        if rpr_probe.exists is no then
            give back {ok: no, path: rpr_path, repaired: no, frames: 0, bytes: 0, dropped: 0, backup: "", message: rpr_verified.message}
        end
        set rpr_read to read_file_capped(rpr_path, DEFAULT_MAX_AOF_BYTES, "append-only file")
        if rpr_read.ok is no then
            give back {ok: no, path: rpr_path, repaired: no, frames: 0, bytes: 0, dropped: 0, backup: "", message: rpr_read.message}
        end
        set rpr_text to rpr_read.text
        set rpr_prefix to take_bytes(rpr_text, rpr_verified.valid_bytes)
        set rpr_backup to rpr_path + BACKUP_SUFFIX
        set rpr_backup_safe to ensure_safe_target(rpr_backup, "append-only backup")
        if rpr_backup_safe.ok is no then
            give back {ok: no, path: rpr_path, repaired: no, frames: 0, bytes: 0, dropped: 0, backup: "", message: rpr_backup_safe.message}
        end
        set rpr_temp_choice to temp_path_unique(rpr_path, "repair", rpr_prefix)
        if rpr_temp_choice.ok is no then
            give back {ok: no, path: rpr_path, repaired: no, frames: 0, bytes: 0, dropped: 0, backup: "", message: "unsafe append-only file temp path: " + rpr_temp_choice.message}
        end
        set rpr_temporary to rpr_temp_choice.path
        set rpr_backup_temp_choice to temp_path_unique(rpr_backup, "repair-backup", rpr_text)
        if rpr_backup_temp_choice.ok is no then
            remove_quiet(rpr_temporary)
            give back {ok: no, path: rpr_path, repaired: no, frames: 0, bytes: 0, dropped: 0, backup: "", message: "unsafe append-only backup temp path: " + rpr_backup_temp_choice.message}
        end
        set rpr_backup_temporary to rpr_backup_temp_choice.path
        if path_is_symlink(rpr_temporary) is yes or path_has_symlink_component(rpr_temporary) is yes or path_is_symlink(rpr_backup_temporary) is yes or path_has_symlink_component(rpr_backup_temporary) is yes then
            remove_quiet(rpr_temporary)
            remove_quiet(rpr_backup_temporary)
            give back {ok: no, path: rpr_path, repaired: no, frames: 0, bytes: 0, dropped: 0, backup: "", message: "unsafe append-only file temp path: refuses symlink target"}
        end
        try
            files.write(rpr_backup_temporary, rpr_text)
            if path_is_symlink(rpr_backup) is yes or path_has_symlink_component(rpr_backup) is yes then
                remove_quiet(rpr_temporary)
                remove_quiet(rpr_backup_temporary)
                give back {ok: no, path: rpr_path, repaired: no, frames: 0, bytes: 0, dropped: 0, backup: "", message: "unsafe append-only backup path: refuses symlink target"}
            end
            files.rename(rpr_backup_temporary, rpr_backup)
            files.write(rpr_temporary, rpr_prefix)
            set rpr_temp_verified to verify_file_text(rpr_temporary, rpr_prefix, "append-only repair")
            if rpr_temp_verified.ok is no then
                remove_quiet(rpr_temporary)
                give back {ok: no, path: rpr_path, repaired: no, frames: 0, bytes: 0, dropped: 0, backup: "", message: rpr_temp_verified.message}
            end
            if path_is_symlink(rpr_temporary) is yes or path_has_symlink_component(rpr_temporary) is yes then
                remove_quiet(rpr_temporary)
                give back {ok: no, path: rpr_path, repaired: no, frames: 0, bytes: 0, dropped: 0, backup: "", message: "unsafe append-only file temp path: refuses symlink target"}
            end
            if path_is_symlink(rpr_path) is yes or path_has_symlink_component(rpr_path) is yes then
                remove_quiet(rpr_temporary)
                give back {ok: no, path: rpr_path, repaired: no, frames: 0, bytes: 0, dropped: 0, backup: "", message: "unsafe append-only file path: refuses symlink target"}
            end
            files.rename(rpr_temporary, rpr_path)
            set rpr_verified_after to verify_file_text(rpr_path, rpr_prefix, "append-only repair")
            if rpr_verified_after.ok is no then
                give back {ok: no, path: rpr_path, repaired: no, frames: 0, bytes: 0, dropped: 0, backup: "", message: rpr_verified_after.message}
            end
        catch error of Error rpr_write_problem
            remove_quiet(rpr_temporary)
            remove_quiet(rpr_backup_temporary)
            give back {ok: no, path: rpr_path, repaired: no, frames: 0, bytes: 0, dropped: 0, backup: "", message: "cannot repair append-only file: " + rpr_write_problem.message}
        end
        give back {ok: yes, path: rpr_path, repaired: yes, frames: rpr_verified.frames, bytes: byte_length(rpr_prefix), dropped: byte_length(rpr_text) - byte_length(rpr_prefix), backup: rpr_backup, message: ""}
    end
    to execute_command(exc_server, exc_id, exc_command)
        set exc_no to {server: exc_server, response: "", close: no}
        if not is_list(exc_command) or length(exc_command) is 0 then
            give back exc_no
        end
        if command_has_null(exc_command) is yes then
            give back {server: exc_server, response: encode_error("null bulk strings are not allowed in commands"), close: no}
        end
        set exc_server to purge_expired(exc_server)
        set exc_name to uppercase(arg_text(exc_command[0]))
        set exc_client to client_find(exc_server, exc_id)
        if exc_name is "AUTH" then
            if length(exc_command) < 2 or length(exc_command) > 3 then
                give back {server: exc_server, response: encode_error("wrong number of arguments for 'auth' command"), close: no}
            end
            if exc_client is nothing then
                give back {server: exc_server, response: encode_error("client is not connected"), close: no}
            end
            if auth_configured(exc_server) is no then
                give back {server: exc_server, response: encode_error("AUTH called without any password configured"), close: no}
            end
            if length(exc_command) is 3 then
                if lowercase(arg_text(exc_command[1])) is not "default" then
                    set exc_client.authenticated to no
                    set exc_server to replace_client(exc_server, exc_id, exc_client)
                    give back {server: exc_server, response: encode_error("WRONGPASS invalid username-password pair"), close: no}
                end
            end
            set exc_auth_value to arg_text(exc_command[length(exc_command) - 1])
            if constant_time_equal(exc_auth_value, exc_server.auth_password) is yes then
                set exc_client.authenticated to yes
                set exc_server to replace_client(exc_server, exc_id, exc_client)
                give back {server: exc_server, response: encode_simple("OK"), close: no}
            end
            set exc_client.authenticated to no
            set exc_server to replace_client(exc_server, exc_id, exc_client)
            give back {server: exc_server, response: encode_error("WRONGPASS invalid username-password pair"), close: no}
        end
        if command_is_admin(exc_name) is yes and auth_configured(exc_server) is yes then
            set exc_admin_denied to no
            if exc_client is nothing then
                set exc_admin_denied to yes
            else if exc_client.authenticated is not yes then
                set exc_admin_denied to yes
            end
            if exc_admin_denied is yes then
                set exc_server to bump_stat(exc_server, "errors", 1)
                give back {server: exc_server, response: "-NOAUTH Authentication required." + CRLF, close: no}
            end
        end
        if auth_configured(exc_server) is yes and command_requires_auth(exc_name) is yes then
            set exc_denied to no
            if exc_client is nothing then
                set exc_denied to yes
            else if exc_client.authenticated is not yes then
                set exc_denied to yes
            end
            if exc_denied is yes then
                give back {server: exc_server, response: "-NOAUTH Authentication required." + CRLF, close: no}
            end
        end
        if protected_mode_denied(exc_server, exc_client, exc_name) is yes then
            set exc_server to bump_stat(exc_server, "errors", 1)
            give back {server: exc_server, response: encode_error("DENIED protected mode: admin command '" + lowercase(exc_name) + "' requires a loopback peer or a configured password"), close: no}
        end
        if exc_name is "MULTI" then
            if length(exc_command) is not 1 then
                give back {server: exc_server, response: encode_error("wrong number of arguments for 'multi' command"), close: no}
            end
            if exc_client is nothing then
                give back {server: exc_server, response: encode_error("client is not connected"), close: no}
            end
            if exc_client.multi is yes then
                give back {server: exc_server, response: encode_error("MULTI calls can not be nested"), close: no}
            end
            set exc_client.multi to yes
            set exc_client.queued to []
            set exc_server to replace_client(exc_server, exc_id, exc_client)
            give back {server: exc_server, response: encode_simple("OK"), close: no}
        end
        if exc_name is "EXEC" then
            if length(exc_command) is not 1 then
                give back {server: exc_server, response: encode_error("wrong number of arguments for 'exec' command"), close: no}
            end
            if exc_client is nothing then
                give back {server: exc_server, response: encode_error("client is not connected"), close: no}
            end
            if exc_client.multi is no then
                give back {server: exc_server, response: encode_error("EXEC without MULTI"), close: no}
            end
            set exc_queued to exc_client.queued
            set exc_watched to exc_client.watched
            set exc_server to clear_transaction(exc_server, exc_id)
            if watched_conflicts(exc_server, exc_watched) is yes then
                set exc_server to bump_stat(exc_server, "watch_conflicts", 1)
                give back {server: exc_server, response: "*-1" + CRLF, close: no}
            end
            set exc_txn_state to mutation_state(exc_server)
            set exc_txn_aof_existed to no
            set exc_txn_aof_before to ""
            set exc_txn_aof_error to ""
            if exc_server.aof_auto is yes and is_text(exc_server.aof_path) then
                set exc_txn_path_check to path_target_ok(exc_server, exc_server.aof_path)
                if exc_txn_path_check.ok is no then
                    set exc_txn_aof_error to exc_txn_path_check.message
                else
                    set exc_txn_read to read_file_capped(exc_server.aof_path, aof_byte_limit(exc_server), "append-only file")
                    if exc_txn_read.ok is no then
                        set exc_txn_aof_error to exc_txn_read.message
                    else
                        set exc_txn_aof_existed to exc_txn_read.existed
                        set exc_txn_aof_before to exc_txn_read.text
                    end
                end
            end
            if exc_txn_aof_error is not "" then
                give back {server: exc_server, response: encode_error("append-only persistence failed: " + exc_txn_aof_error), close: no}
            end
            set exc_out to "*" + to_text(length(exc_queued)) + CRLF
            set exc_close to no
            set exc_abort to nothing
            for each exc_queued_command in exc_queued
                set exc_server to purge_expired(exc_server)
                set exc_inner_before to exc_server.dirty
                set exc_queue_name to uppercase(arg_text(exc_queued_command[0]))
                set exc_queue_client to client_find(exc_server, exc_id)
                set exc_queue_blocked to no
                if auth_configured(exc_server) is yes and command_requires_auth(exc_queue_name) is yes then
                    if exc_queue_client is nothing then
                        set exc_queue_blocked to yes
                    else if exc_queue_client.authenticated is not yes then
                        set exc_queue_blocked to yes
                    end
                end
                if exc_queue_blocked is yes then
                    set exc_inner to {server: exc_server, response: "-NOAUTH Authentication required." + CRLF, close: no}
                else
                    set exc_inner to execute_command_direct(exc_server, exc_id, exc_queued_command)
                end
                set exc_server to exc_inner.server
                set exc_out to exc_out + exc_inner.response
                if starts_with(exc_inner.response, "-") is no and exc_server.dirty > exc_inner_before then
                    set exc_logged to aof_log_command(exc_server, exc_queued_command)
                    set exc_server to exc_logged.server
                    if exc_logged.ok is no then
                        set exc_abort to exc_logged
                        break
                    end
                end
                if exc_inner.close is yes then
                    set exc_close to yes
                end
            end
            if exc_abort is not nothing then
                set exc_server to restore_mutation_state(exc_server, exc_txn_state)
                set exc_rollback_error to ""
                if exc_server.aof_auto is yes and is_text(exc_server.aof_path) then
                    set exc_rollback_path to path_target_ok(exc_server, exc_server.aof_path)
                    if exc_rollback_path.ok is no then
                        set exc_rollback_error to exc_rollback_path.message
                    else if exc_txn_aof_existed is yes then
                        set exc_rollback_write to write_file_atomic(exc_server.aof_path, exc_txn_aof_before, "append-only rollback")
                        if exc_rollback_write.ok is no then
                            set exc_rollback_error to exc_rollback_write.message
                        end
                    else
                        set exc_rollback_remove to remove_checked(exc_server.aof_path)
                        if exc_rollback_remove.ok is no then
                            set exc_rollback_error to "cannot remove append-only file: " + exc_rollback_remove.message
                        end
                    end
                end
                set exc_server to restore_aof_path_state(exc_server, exc_txn_state)
                set exc_server.aof_bytes_path to nothing
                set exc_server.aof_bytes to 0
                if exc_rollback_error is not "" then
                    set exc_server to bump_stat(exc_server, "errors", 1)
                    set exc_server.shutting_down to yes
                    give back {server: exc_server, response: encode_error("append-only rollback failed; server fail-closed: " + exc_rollback_error), close: yes}
                end
                give back {server: exc_server, response: encode_error("append-only persistence failed: " + exc_abort.message), close: exc_close}
            end
            set exc_server to bump_stat(exc_server, "transactions", 1)
            give back {server: exc_server, response: exc_out, close: exc_close}
        end
        if exc_name is "DISCARD" then
            if length(exc_command) is not 1 then
                give back {server: exc_server, response: encode_error("wrong number of arguments for 'discard' command"), close: no}
            end
            if exc_client is nothing then
                give back {server: exc_server, response: encode_error("client is not connected"), close: no}
            end
            if exc_client.multi is no then
                give back {server: exc_server, response: encode_error("DISCARD without MULTI"), close: no}
            end
            set exc_server to clear_transaction(exc_server, exc_id)
            give back {server: exc_server, response: encode_simple("OK"), close: no}
        end
        if exc_name is "WATCH" then
            if length(exc_command) < 2 then
                give back {server: exc_server, response: encode_error("wrong number of arguments for 'watch' command"), close: no}
            end
            if exc_client is nothing then
                give back {server: exc_server, response: encode_error("client is not connected"), close: no}
            end
            if exc_client.multi is yes then
                give back {server: exc_server, response: encode_error("WATCH inside MULTI is not allowed"), close: no}
            end
            set exc_watched to exc_client.watched
            set exc_watch_i to 1
            while exc_watch_i < length(exc_command)
                set exc_watch_key to arg_text(exc_command[exc_watch_i])
                set exc_watch_seen to no
                for each exc_watch_entry in exc_watched
                    if exc_watch_entry.key is exc_watch_key then
                        set exc_watch_seen to yes
                    end
                end
                if exc_watch_seen is no then
                    if length(exc_watched) >= watch_limit(exc_server) then
                        give back {server: exc_server, response: encode_error("too many watched keys"), close: no}
                    end
                    if byte_length(exc_watch_key) > MAX_WATCH_KEY_BYTES then
                        give back {server: exc_server, response: encode_error("watched key is too large"), close: no}
                    end
                    if watched_bytes(exc_watched) + byte_length(exc_watch_key) > MAX_WATCH_BYTES then
                        give back {server: exc_server, response: encode_error("too many watched key bytes"), close: no}
                    end
                    set exc_watched to push(exc_watched, {key: exc_watch_key, version: version_get(exc_server, exc_watch_key), present: version_present(exc_server, exc_watch_key), epoch: version_epoch(exc_server)})
                end
                set exc_watch_i to exc_watch_i + 1
            end
            set exc_client.watched to exc_watched
            set exc_server to replace_client(exc_server, exc_id, exc_client)
            give back {server: exc_server, response: encode_simple("OK"), close: no}
        end
        if exc_name is "UNWATCH" then
            if length(exc_command) is not 1 then
                give back {server: exc_server, response: encode_error("wrong number of arguments for 'unwatch' command"), close: no}
            end
            if exc_client is not nothing then
                set exc_client.watched to []
                set exc_server to replace_client(exc_server, exc_id, exc_client)
            end
            give back {server: exc_server, response: encode_simple("OK"), close: no}
        end
        if exc_client is not nothing and exc_client.multi is yes then
            set exc_queue_upper to uppercase(arg_text(exc_command[0]))
            if exc_queue_upper is "SAVE" or exc_queue_upper is "BGSAVE" or exc_queue_upper is "BGREWRITEAOF" then
                give back {server: exc_server, response: encode_error("command '" + lowercase(exc_queue_upper) + "' is not allowed inside MULTI"), close: no}
            end
            if length(exc_client.queued) >= queue_limit(exc_server) then
                give back {server: exc_server, response: encode_error("transaction queue is full"), close: no}
            end
            set exc_queue_new_bytes to command_queued_bytes(exc_command)
            if client_queued_bytes(exc_client) + exc_queue_new_bytes > MAX_QUEUE_BYTES then
                give back {server: exc_server, response: encode_error("transaction queue byte limit exceeded"), close: no}
            end
            set exc_client.queued to push(exc_client.queued, exc_command)
            set exc_server to replace_client(exc_server, exc_id, exc_client)
            give back {server: exc_server, response: encode_simple("QUEUED"), close: no}
        end
        set exc_server to purge_expired(exc_server)
        set exc_direct_state to mutation_state(exc_server)
        set exc_direct_before to exc_server.dirty
        set exc_direct to execute_command_direct(exc_server, exc_id, exc_command)
        set exc_server to exc_direct.server
        if starts_with(exc_direct.response, "-") is no and exc_server.dirty > exc_direct_before then
            set exc_logged to aof_log_command(exc_server, exc_command)
            set exc_server to exc_logged.server
            if exc_logged.ok is no then
                set exc_server to restore_mutation_state(exc_server, exc_direct_state)
                give back {server: exc_server, response: encode_error("append-only persistence failed: " + exc_logged.message), close: exc_direct.close}
            end
        end
        give back {server: exc_server, response: exc_direct.response, close: exc_direct.close}
    end
    to command_capacity_error(cce_server, cce_name, cce_command)
        if not is_list(cce_command) then
            give back ""
        end
        if cce_name is "SET" or cce_name is "GETSET" or cce_name is "SETNX" then
            if length(cce_command) >= 3 then
                set cce_check to store_can_write(cce_server, arg_text(cce_command[1]), arg_text(cce_command[2]))
                give back cce_check.message
            end
        end
        if cce_name is "SETEX" or cce_name is "PSETEX" then
            if length(cce_command) >= 4 then
                set cce_check to store_can_write(cce_server, arg_text(cce_command[1]), arg_text(cce_command[3]))
                give back cce_check.message
            end
        end
        if cce_name is "MSET" then
            set cce_i to 1
            while cce_i + 1 < length(cce_command)
                set cce_check to store_can_write(cce_server, arg_text(cce_command[cce_i]), arg_text(cce_command[cce_i + 1]))
                if cce_check.ok is no then
                    give back cce_check.message
                end
                set cce_i to cce_i + 2
            end
        end
        if cce_name is "RENAME" or cce_name is "RENAMENX" or cce_name is "COPY" then
            if length(cce_command) >= 3 then
                set cce_src to arg_text(cce_command[1])
                set cce_dst to arg_text(cce_command[2])
                if cce_src is not cce_dst then
                    set cce_found to store_get(cce_server, cce_src)
                    if cce_found.found is yes then
                        set cce_dst_found to store_get(cce_server, cce_dst)
                        if cce_dst_found.found is no then
                            set cce_check to store_can_write(cce_server, cce_dst, cce_found.value)
                            if cce_check.ok is no then
                                give back cce_check.message
                            end
                        else if cce_name is "COPY" then
                            set cce_replace to no
                            set cce_opt_i to 3
                            while cce_opt_i < length(cce_command)
                                if uppercase(arg_text(cce_command[cce_opt_i])) is "REPLACE" then
                                    set cce_replace to yes
                                end
                                set cce_opt_i to cce_opt_i + 1
                            end
                            if cce_replace is yes then
                                set cce_check to store_can_write(cce_server, cce_dst, cce_found.value)
                                if cce_check.ok is no then
                                    give back cce_check.message
                                end
                            end
                        else if cce_name is "RENAME" then
                            set cce_check to store_can_write(cce_server, cce_dst, cce_found.value)
                            if cce_check.ok is no then
                                give back cce_check.message
                            end
                        end
                    end
                end
            end
        end
        give back ""
    end
    to execute_command_direct(exc_server, exc_id, exc_command)
        set exc_no to {server: exc_server, response: "", close: no}
        if not is_list(exc_command) or length(exc_command) is 0 then
            give back exc_no
        end
        set exc_server to purge_expired(exc_server)
        set exc_name to uppercase(arg_text(exc_command[0]))
        set exc_capacity_error to command_capacity_error(exc_server, exc_name, exc_command)
        if exc_capacity_error is not "" then
            give back {server: exc_server, response: encode_error(exc_capacity_error), close: no}
        end
        if exc_name is "PING" then
            if length(exc_command) is 1 then
                give back {server: exc_server, response: encode_simple("PONG"), close: no}
            end
            if length(exc_command) is 2 then
                give back {server: exc_server, response: encode_bulk(arg_text(exc_command[1])), close: no}
            end
            give back {server: exc_server, response: encode_error("wrong number of arguments for 'ping' command"), close: no}
        end
        if exc_name is "ECHO" then
            if length(exc_command) is not 2 then
                give back {server: exc_server, response: encode_error("wrong number of arguments for 'echo' command"), close: no}
            end
            give back {server: exc_server, response: encode_bulk(arg_text(exc_command[1])), close: no}
        end
        if exc_name is "SET" then
            if length(exc_command) < 3 then
                give back {server: exc_server, response: encode_error("wrong number of arguments for 'set' command"), close: no}
            end
            set exc_set_key to arg_text(exc_command[1])
            set exc_set_value to arg_text(exc_command[2])
            set exc_set_nx to no
            set exc_set_xx to no
            set exc_set_get to no
            set exc_set_keepttl to no
            set exc_set_expire to ""
            set exc_set_expire_value to 0
            set exc_set_i to 3
            while exc_set_i < length(exc_command)
                set exc_set_opt to uppercase(arg_text(exc_command[exc_set_i]))
                if exc_set_opt is "NX" then
                    if exc_set_xx is yes then
                        give back {server: exc_server, response: encode_error("syntax error"), close: no}
                    end
                    set exc_set_nx to yes
                    set exc_set_i to exc_set_i + 1
                else if exc_set_opt is "XX" then
                    if exc_set_nx is yes then
                        give back {server: exc_server, response: encode_error("syntax error"), close: no}
                    end
                    set exc_set_xx to yes
                    set exc_set_i to exc_set_i + 1
                else if exc_set_opt is "GET" then
                    set exc_set_get to yes
                    set exc_set_i to exc_set_i + 1
                else if exc_set_opt is "KEEPTTL" then
                    if exc_set_expire is not "" then
                        give back {server: exc_server, response: encode_error("syntax error"), close: no}
                    end
                    set exc_set_keepttl to yes
                    set exc_set_i to exc_set_i + 1
                else if exc_set_opt is "EX" or exc_set_opt is "PX" or exc_set_opt is "EXAT" or exc_set_opt is "PXAT" then
                    if exc_set_expire is not "" or exc_set_keepttl is yes then
                        give back {server: exc_server, response: encode_error("syntax error"), close: no}
                    end
                    if exc_set_i + 1 >= length(exc_command) then
                        give back {server: exc_server, response: encode_error("syntax error"), close: no}
                    end
                    set exc_set_number to parse_int64_text(arg_text(exc_command[exc_set_i + 1]))
                    if exc_set_number is nothing then
                        give back {server: exc_server, response: encode_error("invalid expire time in 'set' command"), close: no}
                    end
                    if int_text_positive(exc_set_number) is no then
                        give back {server: exc_server, response: encode_error("invalid expire time in 'set' command"), close: no}
                    end
                    set exc_set_probe to expiry_deadline(exc_set_opt, exc_set_number, now_millis(exc_server))
                    if deadline_in_int64(exc_set_probe) is no then
                        give back {server: exc_server, response: encode_error("invalid expire time in 'set' command"), close: no}
                    end
                    set exc_set_expire to exc_set_opt
                    set exc_set_expire_value to exc_set_number
                    set exc_set_i to exc_set_i + 2
                else
                    give back {server: exc_server, response: encode_error("syntax error"), close: no}
                end
            end
            set exc_set_found to store_get(exc_server, exc_set_key)
            set exc_set_blocked to no
            if exc_set_nx is yes and exc_set_found.found is yes then
                set exc_set_blocked to yes
            end
            if exc_set_xx is yes and exc_set_found.found is no then
                set exc_set_blocked to yes
            end
            if exc_set_blocked is yes then
                if exc_set_get is yes and exc_set_found.found is yes then
                    give back {server: exc_server, response: encode_bulk(exc_set_found.value), close: no}
                end
                give back {server: exc_server, response: encode_bulk(nothing), close: no}
            end
            if value_within_limit(exc_server, exc_set_value) is no then
                give back {server: exc_server, response: encode_error("string exceeds maximum allowed size"), close: no}
            end
            set exc_set_old to nothing
            if exc_set_found.found is yes then
                set exc_set_old to exc_set_found.value
            end
            set exc_set_state to mutation_state(exc_server)
            set exc_set_write to store_write_result(exc_server, exc_set_key, exc_set_value)
            if exc_set_write.ok is no then
                give back {server: exc_set_write.server, response: encode_error(exc_set_write.message), close: no}
            end
            set exc_server to exc_set_write.server
            if exc_set_expire is "" and exc_set_keepttl is no then
                set exc_server to expire_delete(exc_server, exc_set_key)
            end
            if exc_set_expire is not "" then
                set exc_set_at to expiry_deadline(exc_set_expire, exc_set_expire_value, now_millis(exc_server))
                if exc_set_at is nothing then
                    set exc_server to restore_mutation_state(exc_server, exc_set_state)
                    give back {server: exc_server, response: encode_error("invalid expire time in 'set' command"), close: no}
                end
                set exc_server to expire_set(exc_server, exc_set_key, exc_set_at)
                set exc_server to purge_expired(exc_server)
            end
            if exc_set_get is yes then
                if exc_set_old is nothing then
                    give back {server: exc_server, response: encode_bulk(nothing), close: no}
                end
                give back {server: exc_server, response: encode_bulk(exc_set_old), close: no}
            end
            give back {server: exc_server, response: encode_simple("OK"), close: no}
        end
        if exc_name is "SETEX" or exc_name is "PSETEX" then
            if length(exc_command) is not 4 then
                give back {server: exc_server, response: encode_error("wrong number of arguments for '" + lowercase(exc_name) + "' command"), close: no}
            end
            set exc_setex_seconds to parse_int64_text(arg_text(exc_command[2]))
            if exc_setex_seconds is nothing then
                give back {server: exc_server, response: encode_error("invalid expire time in '" + lowercase(exc_name) + "' command"), close: no}
            end
            if int_text_positive(exc_setex_seconds) is no then
                give back {server: exc_server, response: encode_error("invalid expire time in '" + lowercase(exc_name) + "' command"), close: no}
            end
            set exc_setex_key to arg_text(exc_command[1])
            set exc_setex_mode to "EX"
            if exc_name is "PSETEX" then
                set exc_setex_mode to "PX"
            end
            set exc_setex_at to expiry_deadline(exc_setex_mode, exc_setex_seconds, now_millis(exc_server))
            if deadline_in_int64(exc_setex_at) is no then
                give back {server: exc_server, response: encode_error("invalid expire time in '" + lowercase(exc_name) + "' command"), close: no}
            end
            if value_within_limit(exc_server, arg_text(exc_command[3])) is no then
                give back {server: exc_server, response: encode_error("string exceeds maximum allowed size"), close: no}
            end
            set exc_setex_state to mutation_state(exc_server)
            set exc_setex_write to store_write_result(exc_server, exc_setex_key, arg_text(exc_command[3]))
            if exc_setex_write.ok is no then
                give back {server: exc_setex_write.server, response: encode_error(exc_setex_write.message), close: no}
            end
            set exc_server to exc_setex_write.server
            set exc_server to expire_set(exc_server, exc_setex_key, exc_setex_at)
            set exc_server to purge_expired(exc_server)
            give back {server: exc_server, response: encode_simple("OK"), close: no}
        end
        if exc_name is "GET" then
            if length(exc_command) is not 2 then
                give back {server: exc_server, response: encode_error("wrong number of arguments for 'get' command"), close: no}
            end
            set exc_found to store_get(exc_server, arg_text(exc_command[1]))
            if exc_found.found is no then
                give back {server: exc_server, response: encode_bulk(nothing), close: no}
            end
            give back {server: exc_server, response: encode_bulk(exc_found.value), close: no}
        end
        if exc_name is "GETEX" then
            if length(exc_command) < 2 then
                give back {server: exc_server, response: encode_error("wrong number of arguments for 'getex' command"), close: no}
            end
            set exc_getex_key to arg_text(exc_command[1])
            set exc_getex_mode to ""
            set exc_getex_value to 0
            set exc_getex_i to 2
            while exc_getex_i < length(exc_command)
                set exc_getex_opt to uppercase(arg_text(exc_command[exc_getex_i]))
                if exc_getex_opt is "PERSIST" then
                    if exc_getex_mode is not "" then
                        give back {server: exc_server, response: encode_error("syntax error"), close: no}
                    end
                    set exc_getex_mode to "PERSIST"
                    set exc_getex_i to exc_getex_i + 1
                else if exc_getex_opt is "EX" or exc_getex_opt is "PX" or exc_getex_opt is "EXAT" or exc_getex_opt is "PXAT" then
                    if exc_getex_mode is not "" then
                        give back {server: exc_server, response: encode_error("syntax error"), close: no}
                    end
                    if exc_getex_i + 1 >= length(exc_command) then
                        give back {server: exc_server, response: encode_error("syntax error"), close: no}
                    end
                    set exc_getex_number to parse_int64_text(arg_text(exc_command[exc_getex_i + 1]))
                    if exc_getex_number is nothing then
                        give back {server: exc_server, response: encode_error("invalid expire time in 'getex' command"), close: no}
                    end
                    if int_text_positive(exc_getex_number) is no then
                        give back {server: exc_server, response: encode_error("invalid expire time in 'getex' command"), close: no}
                    end
                    set exc_getex_probe to expiry_deadline(exc_getex_opt, exc_getex_number, now_millis(exc_server))
                    if deadline_in_int64(exc_getex_probe) is no then
                        give back {server: exc_server, response: encode_error("invalid expire time in 'getex' command"), close: no}
                    end
                    set exc_getex_mode to exc_getex_opt
                    set exc_getex_value to exc_getex_number
                    set exc_getex_i to exc_getex_i + 2
                else
                    give back {server: exc_server, response: encode_error("syntax error"), close: no}
                end
            end
            set exc_getex_found to store_get(exc_server, exc_getex_key)
            if exc_getex_found.found is no then
                give back {server: exc_server, response: encode_bulk(nothing), close: no}
            end
            if exc_getex_mode is "PERSIST" then
                if expire_at(exc_server, exc_getex_key) is not nothing then
                    set exc_server to expire_delete(exc_server, exc_getex_key)
                    set exc_server to touch_key(exc_server, exc_getex_key)
                end
            else if exc_getex_mode is not "" then
                set exc_getex_at to expiry_deadline(exc_getex_mode, exc_getex_value, now_millis(exc_server))
                set exc_server to expire_set(exc_server, exc_getex_key, exc_getex_at)
                set exc_server to touch_key(exc_server, exc_getex_key)
                set exc_server to purge_expired(exc_server)
            end
            give back {server: exc_server, response: encode_bulk(exc_getex_found.value), close: no}
        end
        if exc_name is "GETSET" then
            if length(exc_command) is not 3 then
                give back {server: exc_server, response: encode_error("wrong number of arguments for 'getset' command"), close: no}
            end
            if value_within_limit(exc_server, arg_text(exc_command[2])) is no then
                give back {server: exc_server, response: encode_error("string exceeds maximum allowed size"), close: no}
            end
            set exc_getset_found to store_get(exc_server, arg_text(exc_command[1]))
            set exc_getset_write to store_write_result(exc_server, arg_text(exc_command[1]), arg_text(exc_command[2]))
            if exc_getset_write.ok is no then
                give back {server: exc_getset_write.server, response: encode_error(exc_getset_write.message), close: no}
            end
            set exc_server to exc_getset_write.server
            set exc_server to expire_delete(exc_server, arg_text(exc_command[1]))
            if exc_getset_found.found is no then
                give back {server: exc_server, response: encode_bulk(nothing), close: no}
            end
            give back {server: exc_server, response: encode_bulk(exc_getset_found.value), close: no}
        end
        if exc_name is "GETDEL" then
            if length(exc_command) is not 2 then
                give back {server: exc_server, response: encode_error("wrong number of arguments for 'getdel' command"), close: no}
            end
            set exc_getdel_found to store_get(exc_server, arg_text(exc_command[1]))
            if exc_getdel_found.found is no then
                give back {server: exc_server, response: encode_bulk(nothing), close: no}
            end
            set exc_getdel_deleted to server_store_delete(exc_server, arg_text(exc_command[1]))
            set exc_server to exc_getdel_deleted.server
            set exc_server to touch_key(exc_server, arg_text(exc_command[1]))
            set exc_server to expire_delete(exc_server, arg_text(exc_command[1]))
            give back {server: exc_server, response: encode_bulk(exc_getdel_found.value), close: no}
        end
        if exc_name is "SETNX" then
            if length(exc_command) is not 3 then
                give back {server: exc_server, response: encode_error("wrong number of arguments for 'setnx' command"), close: no}
            end
            if value_within_limit(exc_server, arg_text(exc_command[2])) is no then
                give back {server: exc_server, response: encode_error("string exceeds maximum allowed size"), close: no}
            end
            set exc_setnx_found to store_get(exc_server, arg_text(exc_command[1]))
            if exc_setnx_found.found is yes then
                give back {server: exc_server, response: encode_integer(0), close: no}
            end
            set exc_setnx_write to store_write_result(exc_server, arg_text(exc_command[1]), arg_text(exc_command[2]))
            if exc_setnx_write.ok is no then
                give back {server: exc_setnx_write.server, response: encode_error(exc_setnx_write.message), close: no}
            end
            set exc_server to exc_setnx_write.server
            give back {server: exc_server, response: encode_integer(1), close: no}
        end
        if exc_name is "DEL" or exc_name is "UNLINK" then
            if length(exc_command) < 2 then
                give back {server: exc_server, response: encode_error("wrong number of arguments for '" + lowercase(exc_name) + "' command"), close: no}
            end
            set exc_removed to 0
            set exc_i to 1
            while exc_i < length(exc_command)
                set exc_deleted to server_store_delete(exc_server, arg_text(exc_command[exc_i]))
                set exc_server to exc_deleted.server
                if exc_deleted.existed is yes then
                    set exc_removed to exc_removed + 1
                    set exc_server to touch_key(exc_server, arg_text(exc_command[exc_i]))
                end
                set exc_server to expire_delete(exc_server, arg_text(exc_command[exc_i]))
                set exc_i to exc_i + 1
            end
            give back {server: exc_server, response: encode_integer(exc_removed), close: no}
        end
        if exc_name is "EXISTS" then
            if length(exc_command) < 2 then
                give back {server: exc_server, response: encode_error("wrong number of arguments for 'exists' command"), close: no}
            end
            set exc_exists_count to 0
            set exc_ei to 1
            while exc_ei < length(exc_command)
                set exc_exists_found to store_get(exc_server, arg_text(exc_command[exc_ei]))
                if exc_exists_found.found is yes then
                    set exc_exists_count to exc_exists_count + 1
                end
                set exc_ei to exc_ei + 1
            end
            give back {server: exc_server, response: encode_integer(exc_exists_count), close: no}
        end
        if exc_name is "INCR" then
            if length(exc_command) is not 2 then
                give back {server: exc_server, response: encode_error("wrong number of arguments for 'incr' command"), close: no}
            end
            set exc_incr to apply_delta(exc_server, arg_text(exc_command[1]), "1")
            give back {server: exc_incr.server, response: exc_incr.response, close: no}
        end
        if exc_name is "DECR" then
            if length(exc_command) is not 2 then
                give back {server: exc_server, response: encode_error("wrong number of arguments for 'decr' command"), close: no}
            end
            set exc_decr to apply_delta(exc_server, arg_text(exc_command[1]), "-1")
            give back {server: exc_decr.server, response: exc_decr.response, close: no}
        end
        if exc_name is "INCRBY" or exc_name is "DECRBY" then
            if length(exc_command) is not 3 then
                give back {server: exc_server, response: encode_error("wrong number of arguments for '" + lowercase(exc_name) + "' command"), close: no}
            end
            set exc_by to parse_int64_text(arg_text(exc_command[2]))
            if exc_by is nothing then
                give back {server: exc_server, response: encode_error("value is not an integer or out of range"), close: no}
            end
            if exc_name is "DECRBY" then
                if exc_by is "-9223372036854775808" then
                    give back {server: exc_server, response: encode_error("decrement would overflow"), close: no}
                end
                set exc_by to negate_int_text(exc_by)
            end
            set exc_by_result to apply_delta(exc_server, arg_text(exc_command[1]), exc_by)
            give back {server: exc_by_result.server, response: exc_by_result.response, close: no}
        end
        if exc_name is "APPEND" then
            if length(exc_command) is not 3 then
                give back {server: exc_server, response: encode_error("wrong number of arguments for 'append' command"), close: no}
            end
            set exc_append_value to ""
            set exc_append_found to store_get(exc_server, arg_text(exc_command[1]))
            if exc_append_found.found is yes then
                set exc_append_value to arg_text(exc_append_found.value)
            end
            set exc_append_value to exc_append_value + arg_text(exc_command[2])
            if value_within_limit(exc_server, exc_append_value) is no then
                give back {server: exc_server, response: encode_error("string exceeds maximum allowed size"), close: no}
            end
            set exc_append_write to store_write_result(exc_server, arg_text(exc_command[1]), exc_append_value)
            if exc_append_write.ok is no then
                give back {server: exc_append_write.server, response: encode_error(exc_append_write.message), close: no}
            end
            set exc_server to exc_append_write.server
            give back {server: exc_server, response: encode_integer(byte_length(exc_append_value)), close: no}
        end
        if exc_name is "STRLEN" then
            if length(exc_command) is not 2 then
                give back {server: exc_server, response: encode_error("wrong number of arguments for 'strlen' command"), close: no}
            end
            set exc_strlen_value to ""
            set exc_strlen_found to store_get(exc_server, arg_text(exc_command[1]))
            if exc_strlen_found.found is yes then
                set exc_strlen_value to arg_text(exc_strlen_found.value)
            end
            give back {server: exc_server, response: encode_integer(byte_length(exc_strlen_value)), close: no}
        end
        if exc_name is "KEYS" then
            if length(exc_command) is not 2 then
                give back {server: exc_server, response: encode_error("wrong number of arguments for 'keys' command"), close: no}
            end
            set exc_pattern to arg_text(exc_command[1])
            set exc_matches to []
            set exc_keys_bytes to 0
            set exc_glob_remaining to MAX_GLOB_STEPS
            for each exc_entry in exc_server.store
                if exc_glob_remaining <= 0 then
                    give back {server: exc_server, response: encode_error("glob pattern exceeds step budget"), close: no}
                end
                set exc_glob_result to glob_match_budgeted(exc_pattern, exc_entry.key, exc_glob_remaining)
                set exc_glob_remaining to exc_glob_remaining - exc_glob_result.steps
                if exc_glob_result.exhausted is yes then
                    give back {server: exc_server, response: encode_error("glob pattern exceeds step budget"), close: no}
                end
                if exc_glob_result.matched is yes then
                    set exc_matches to push(exc_matches, exc_entry.key)
                    set exc_keys_bytes to exc_keys_bytes + byte_length(arg_text(exc_entry.key)) + 32
                    if length(exc_matches) > MAX_ARRAY_ITEMS or exc_keys_bytes > MAX_GLOB_BYTES * 4 then
                        give back {server: exc_server, response: encode_error("too many matching keys"), close: no}
                    end
                end
            end
            give back {server: exc_server, response: encode_array_for(exc_server, sort(exc_matches)), close: no}
        end
        if exc_name is "MGET" then
            if length(exc_command) < 2 then
                give back {server: exc_server, response: encode_error("wrong number of arguments for 'mget' command"), close: no}
            end
            set exc_mget_values to []
            set exc_mi to 1
            while exc_mi < length(exc_command)
                set exc_mget_found to store_get(exc_server, arg_text(exc_command[exc_mi]))
                if exc_mget_found.found is yes then
                    set exc_mget_values to push(exc_mget_values, exc_mget_found.value)
                else
                    set exc_mget_values to push(exc_mget_values, nothing)
                end
                set exc_mi to exc_mi + 1
            end
            give back {server: exc_server, response: encode_array_for(exc_server, exc_mget_values), close: no}
        end
        if exc_name is "MSET" then
            if length(exc_command) < 3 or (length(exc_command) - 1) % 2 is not 0 then
                give back {server: exc_server, response: encode_error("wrong number of arguments for 'mset' command"), close: no}
            end
            set exc_ms_validate to 1
            while exc_ms_validate < length(exc_command)
                if value_within_limit(exc_server, arg_text(exc_command[exc_ms_validate + 1])) is no then
                    give back {server: exc_server, response: encode_error("string exceeds maximum allowed size"), close: no}
                end
                set exc_ms_validate to exc_ms_validate + 2
            end
            set exc_mset_state to mutation_state(exc_server)
            set exc_msi to 1
            while exc_msi < length(exc_command)
                set exc_mset_write to store_write_result(exc_server, arg_text(exc_command[exc_msi]), arg_text(exc_command[exc_msi + 1]))
                if exc_mset_write.ok is no then
                    set exc_server to restore_mutation_state(exc_server, exc_mset_state)
                    give back {server: exc_server, response: encode_error(exc_mset_write.message), close: no}
                end
                set exc_server to exc_mset_write.server
                set exc_server to expire_delete(exc_server, arg_text(exc_command[exc_msi]))
                set exc_msi to exc_msi + 2
            end
            give back {server: exc_server, response: encode_simple("OK"), close: no}
        end
        if exc_name is "DBSIZE" then
            if length(exc_command) is not 1 then
                give back {server: exc_server, response: encode_error("wrong number of arguments for 'dbsize' command"), close: no}
            end
            give back {server: exc_server, response: encode_integer(length(exc_server.store)), close: no}
        end
        if exc_name is "FLUSHDB" or exc_name is "FLUSHALL" then
            if length(exc_command) is not 1 then
                give back {server: exc_server, response: encode_error("wrong number of arguments for '" + lowercase(exc_name) + "' command"), close: no}
            end
            for each exc_flush_entry in exc_server.store
                set exc_server to touch_key(exc_server, exc_flush_entry.key)
            end
            set exc_server.store to []
            set exc_server.expires to []
            set exc_server to store_index_sync(exc_server)
            set exc_server to expires_sync(exc_server)
            give back {server: exc_server, response: encode_simple("OK"), close: no}
        end
        if exc_name is "TYPE" then
            if length(exc_command) is not 2 then
                give back {server: exc_server, response: encode_error("wrong number of arguments for 'type' command"), close: no}
            end
            set exc_type_found to store_get(exc_server, arg_text(exc_command[1]))
            if exc_type_found.found is yes then
                give back {server: exc_server, response: encode_simple("string"), close: no}
            end
            give back {server: exc_server, response: encode_simple("none"), close: no}
        end
        if exc_name is "RENAME" or exc_name is "RENAMENX" then
            if length(exc_command) is not 3 then
                give back {server: exc_server, response: encode_error("wrong number of arguments for '" + lowercase(exc_name) + "' command"), close: no}
            end
            set exc_ren_src to arg_text(exc_command[1])
            set exc_ren_dst to arg_text(exc_command[2])
            set exc_ren_found to store_get(exc_server, exc_ren_src)
            if exc_ren_found.found is no then
                give back {server: exc_server, response: encode_error("no such key"), close: no}
            end
            if exc_ren_src is exc_ren_dst then
                if exc_name is "RENAME" then
                    give back {server: exc_server, response: encode_simple("OK"), close: no}
                end
                give back {server: exc_server, response: encode_integer(0), close: no}
            end
            if exc_name is "RENAMENX" then
                if store_get(exc_server, exc_ren_dst).found is yes then
                    give back {server: exc_server, response: encode_integer(0), close: no}
                end
            end
            set exc_ren_value to exc_ren_found.value
            set exc_ren_at to expire_at(exc_server, exc_ren_src)
            set exc_ren_state to mutation_state(exc_server)
            set exc_ren_src_deleted to server_store_delete(exc_server, exc_ren_src)
            set exc_server to exc_ren_src_deleted.server
            set exc_server to touch_key(exc_server, exc_ren_src)
            set exc_ren_dst_deleted to server_store_delete(exc_server, exc_ren_dst)
            set exc_server to exc_ren_dst_deleted.server
            set exc_server to expire_delete(exc_server, exc_ren_src)
            set exc_server to expire_delete(exc_server, exc_ren_dst)
            set exc_ren_write to store_write_result(exc_server, exc_ren_dst, exc_ren_value)
            if exc_ren_write.ok is no then
                set exc_server to restore_mutation_state(exc_server, exc_ren_state)
                give back {server: exc_server, response: encode_error(exc_ren_write.message), close: no}
            end
            set exc_server to exc_ren_write.server
            if exc_ren_at is not nothing then
                set exc_server to expire_set(exc_server, exc_ren_dst, exc_ren_at)
            end
            if exc_name is "RENAME" then
                give back {server: exc_server, response: encode_simple("OK"), close: no}
            end
            give back {server: exc_server, response: encode_integer(1), close: no}
        end
        if exc_name is "COPY" then
            if length(exc_command) < 3 then
                give back {server: exc_server, response: encode_error("wrong number of arguments for 'copy' command"), close: no}
            end
            set exc_copy_src to arg_text(exc_command[1])
            set exc_copy_dst to arg_text(exc_command[2])
            set exc_copy_replace to no
            set exc_copy_i to 3
            while exc_copy_i < length(exc_command)
                set exc_copy_opt to uppercase(arg_text(exc_command[exc_copy_i]))
                if exc_copy_opt is "REPLACE" then
                    set exc_copy_replace to yes
                    set exc_copy_i to exc_copy_i + 1
                else if exc_copy_opt is "DB" then
                    if exc_copy_i + 1 >= length(exc_command) then
                        give back {server: exc_server, response: encode_error("syntax error"), close: no}
                    end
                    set exc_copy_db to parse_int(arg_text(exc_command[exc_copy_i + 1]))
                    if exc_copy_db is nothing then
                        give back {server: exc_server, response: encode_error("value is not an integer or out of range"), close: no}
                    end
                    if exc_copy_db is not 0 then
                        give back {server: exc_server, response: encode_error("DB index is out of range"), close: no}
                    end
                    set exc_copy_i to exc_copy_i + 2
                else
                    give back {server: exc_server, response: encode_error("syntax error"), close: no}
                end
            end
            if exc_copy_src is exc_copy_dst then
                give back {server: exc_server, response: encode_error("source and destination objects are the same"), close: no}
            end
            set exc_copy_found to store_get(exc_server, exc_copy_src)
            if exc_copy_found.found is no then
                give back {server: exc_server, response: encode_integer(0), close: no}
            end
            if store_get(exc_server, exc_copy_dst).found is yes and exc_copy_replace is no then
                give back {server: exc_server, response: encode_integer(0), close: no}
            end
            set exc_copy_at to expire_at(exc_server, exc_copy_src)
            set exc_copy_state to mutation_state(exc_server)
            set exc_copy_deleted to server_store_delete(exc_server, exc_copy_dst)
            set exc_server to exc_copy_deleted.server
            set exc_server to expire_delete(exc_server, exc_copy_dst)
            set exc_copy_write to store_write_result(exc_server, exc_copy_dst, exc_copy_found.value)
            if exc_copy_write.ok is no then
                set exc_server to restore_mutation_state(exc_server, exc_copy_state)
                give back {server: exc_server, response: encode_error(exc_copy_write.message), close: no}
            end
            set exc_server to exc_copy_write.server
            if exc_copy_at is not nothing then
                set exc_server to expire_set(exc_server, exc_copy_dst, exc_copy_at)
            end
            give back {server: exc_server, response: encode_integer(1), close: no}
        end
        if exc_name is "TOUCH" then
            if length(exc_command) < 2 then
                give back {server: exc_server, response: encode_error("wrong number of arguments for 'touch' command"), close: no}
            end
            set exc_touch_count to 0
            set exc_touch_i to 1
            while exc_touch_i < length(exc_command)
                if store_get(exc_server, arg_text(exc_command[exc_touch_i])).found is yes then
                    set exc_touch_count to exc_touch_count + 1
                end
                set exc_touch_i to exc_touch_i + 1
            end
            give back {server: exc_server, response: encode_integer(exc_touch_count), close: no}
        end
        if exc_name is "RANDOMKEY" then
            if length(exc_command) is not 1 then
                give back {server: exc_server, response: encode_error("wrong number of arguments for 'randomkey' command"), close: no}
            end
            if not is_list(exc_server.store) or length(exc_server.store) is 0 then
                give back {server: exc_server, response: encode_bulk(nothing), close: no}
            end
            set exc_random_nonce to exc_server.dirty + exc_server.clock * 7919 + exc_server.stats.commands * 104729 + exc_server.random_calls * 130363
            set exc_server.random_calls to exc_server.random_calls + 1
            set exc_random_entry to random_choice_with_nonce(exc_server.store, exc_random_nonce)
            if exc_random_entry is nothing then
                set exc_random_entry to exc_server.store[0]
            end
            give back {server: exc_server, response: encode_bulk(exc_random_entry.key), close: no}
        end
        if exc_name is "SCAN" then
            if length(exc_command) < 2 then
                give back {server: exc_server, response: encode_error("wrong number of arguments for 'scan' command"), close: no}
            end
            set exc_scan_cursor to parse_int(arg_text(exc_command[1]))
            if exc_scan_cursor is nothing then
                give back {server: exc_server, response: encode_error("invalid cursor"), close: no}
            end
            if exc_scan_cursor < 0 then
                give back {server: exc_server, response: encode_error("invalid cursor"), close: no}
            end
            set exc_scan_pattern to "*"
            set exc_scan_count to 10
            set exc_scan_type to ""
            set exc_scan_i to 2
            while exc_scan_i < length(exc_command)
                set exc_scan_opt to uppercase(arg_text(exc_command[exc_scan_i]))
                if exc_scan_opt is "MATCH" then
                    if exc_scan_i + 1 >= length(exc_command) then
                        give back {server: exc_server, response: encode_error("syntax error"), close: no}
                    end
                    set exc_scan_pattern to arg_text(exc_command[exc_scan_i + 1])
                    set exc_scan_i to exc_scan_i + 2
                else if exc_scan_opt is "COUNT" then
                    if exc_scan_i + 1 >= length(exc_command) then
                        give back {server: exc_server, response: encode_error("syntax error"), close: no}
                    end
                    set exc_scan_count_value to parse_int(arg_text(exc_command[exc_scan_i + 1]))
                    if exc_scan_count_value is nothing then
                        give back {server: exc_server, response: encode_error("syntax error"), close: no}
                    end
                    if exc_scan_count_value <= 0 then
                        give back {server: exc_server, response: encode_error("syntax error"), close: no}
                    end
                    if exc_scan_count_value > MAX_ARRAY_ITEMS then
                        give back {server: exc_server, response: encode_error("scan count exceeds limit"), close: no}
                    end
                    set exc_scan_count to exc_scan_count_value
                    set exc_scan_i to exc_scan_i + 2
                else if exc_scan_opt is "TYPE" then
                    if exc_scan_i + 1 >= length(exc_command) then
                        give back {server: exc_server, response: encode_error("syntax error"), close: no}
                    end
                    set exc_scan_type to lowercase(arg_text(exc_command[exc_scan_i + 1]))
                    set exc_scan_i to exc_scan_i + 2
                else
                    give back {server: exc_server, response: encode_error("syntax error"), close: no}
                end
            end
            set exc_scan_matches to []
            set exc_scan_glob_remaining to MAX_GLOB_STEPS
            if is_list(exc_server.store) then
                for each exc_scan_entry in exc_server.store
                    if exc_scan_glob_remaining <= 0 then
                        give back {server: exc_server, response: encode_error("glob pattern exceeds step budget"), close: no}
                    end
                    set exc_scan_glob_result to glob_match_budgeted(exc_scan_pattern, exc_scan_entry.key, exc_scan_glob_remaining)
                    set exc_scan_glob_remaining to exc_scan_glob_remaining - exc_scan_glob_result.steps
                    if exc_scan_glob_result.exhausted is yes then
                        give back {server: exc_server, response: encode_error("glob pattern exceeds step budget"), close: no}
                    end
                    if exc_scan_glob_result.matched is yes then
                        if exc_scan_type is "" or exc_scan_type is "string" then
                            set exc_scan_matches to push(exc_scan_matches, exc_scan_entry.key)
                        end
                    end
                end
            end
            set exc_scan_matches to sort(exc_scan_matches)
            set exc_scan_total to length(exc_scan_matches)
            set exc_scan_next to 0
            set exc_scan_page to []
            if exc_scan_cursor < exc_scan_total then
                set exc_scan_page to take(skip(exc_scan_matches, exc_scan_cursor), exc_scan_count)
                set exc_scan_next to exc_scan_cursor + length(exc_scan_page)
                if exc_scan_next >= exc_scan_total then
                    set exc_scan_next to 0
                end
            end
            give back {server: exc_server, response: "*2" + CRLF + encode_bulk(to_text(exc_scan_next)) + encode_array_for(exc_server, exc_scan_page), close: no}
        end
        if exc_name is "GETRANGE" or exc_name is "SUBSTR" then
            if length(exc_command) is not 4 then
                give back {server: exc_server, response: encode_error("wrong number of arguments for '" + lowercase(exc_name) + "' command"), close: no}
            end
            set exc_range_found to store_get(exc_server, arg_text(exc_command[1]))
            set exc_range_value to ""
            if exc_range_found.found is yes then
                set exc_range_value to arg_text(exc_range_found.value)
            end
            set exc_range_start to parse_int(arg_text(exc_command[2]))
            set exc_range_end to parse_int(arg_text(exc_command[3]))
            if exc_range_start is nothing or exc_range_end is nothing then
                give back {server: exc_server, response: encode_error("value is not an integer or out of range"), close: no}
            end
            set exc_range_bytes to bytes_from_text(exc_range_value)
            set exc_range_size to length(exc_range_bytes)
            set exc_range_empty to no
            if exc_range_start < 0 then
                set exc_range_start to exc_range_size + exc_range_start
            end
            if exc_range_end < 0 then
                set exc_range_end to exc_range_size + exc_range_end
            end
            if exc_range_start < 0 then
                set exc_range_start to 0
            end
            if exc_range_size is 0 or exc_range_start >= exc_range_size or exc_range_end < 0 or exc_range_start > exc_range_end then
                set exc_range_empty to yes
            end
            if exc_range_end >= exc_range_size then
                set exc_range_end to exc_range_size - 1
            end
            if exc_range_empty is yes then
                give back {server: exc_server, response: encode_bulk(""), close: no}
            end
            set exc_range_selected to take(skip(exc_range_bytes, exc_range_start), exc_range_end - exc_range_start + 1)
            set exc_range_text to bytes_text_safe(exc_range_selected)
            if exc_range_text.ok is no then
                give back {server: exc_server, response: encode_error("range does not align with valid UTF-8"), close: no}
            end
            give back {server: exc_server, response: encode_bulk(exc_range_text.text), close: no}
        end
        if exc_name is "SETRANGE" then
            if length(exc_command) is not 4 then
                give back {server: exc_server, response: encode_error("wrong number of arguments for 'setrange' command"), close: no}
            end
            set exc_setrange_key to arg_text(exc_command[1])
            set exc_setrange_offset to parse_int(arg_text(exc_command[2]))
            if exc_setrange_offset is nothing then
                give back {server: exc_server, response: encode_error("offset is out of range"), close: no}
            end
            if exc_setrange_offset < 0 then
                give back {server: exc_server, response: encode_error("offset is out of range"), close: no}
            end
            set exc_setrange_found to store_get(exc_server, exc_setrange_key)
            set exc_setrange_existing to ""
            if exc_setrange_found.found is yes then
                set exc_setrange_existing to arg_text(exc_setrange_found.value)
            end
            set exc_setrange_value_text to arg_text(exc_command[3])
            set exc_setrange_existing_bytes to bytes_from_text(exc_setrange_existing)
            set exc_setrange_value_bytes to bytes_from_text(exc_setrange_value_text)
            set exc_setrange_size to exc_setrange_offset + length(exc_setrange_value_bytes)
            if length(exc_setrange_value_bytes) is 0 then
                give back {server: exc_server, response: encode_integer(length(exc_setrange_existing_bytes)), close: no}
            end
            set exc_setrange_final_len to exc_setrange_size
            if length(exc_setrange_existing_bytes) > exc_setrange_final_len then
                set exc_setrange_final_len to length(exc_setrange_existing_bytes)
            end
            if exc_setrange_final_len > max_value_limit(exc_server) then
                give back {server: exc_server, response: encode_error("string exceeds maximum allowed size"), close: no}
            end
            set exc_setrange_existing_len to length(exc_setrange_existing_bytes)
            set exc_setrange_prefix_len to exc_setrange_offset
            if exc_setrange_prefix_len > exc_setrange_existing_len then
                set exc_setrange_prefix_len to exc_setrange_existing_len
            end
            set exc_setrange_prefix_bytes to take(exc_setrange_existing_bytes, exc_setrange_prefix_len)
            set exc_setrange_prefix to bytes_text_safe(exc_setrange_prefix_bytes)
            if exc_setrange_prefix.ok is no then
                give back {server: exc_server, response: encode_error("range does not align with valid UTF-8"), close: no}
            end
            set exc_setrange_tail to ""
            set exc_setrange_tail_start to exc_setrange_offset + length(exc_setrange_value_bytes)
            if exc_setrange_tail_start < exc_setrange_existing_len then
                set exc_setrange_tail_bytes to skip(exc_setrange_existing_bytes, exc_setrange_tail_start)
                set exc_setrange_tail_text to bytes_text_safe(exc_setrange_tail_bytes)
                if exc_setrange_tail_text.ok is no then
                    give back {server: exc_server, response: encode_error("range does not align with valid UTF-8"), close: no}
                end
                set exc_setrange_tail to exc_setrange_tail_text.text
            end
            set exc_setrange_pad_len to exc_setrange_offset - exc_setrange_prefix_len
            set exc_setrange_capacity to store_can_write_size(exc_server, exc_setrange_key, exc_setrange_final_len)
            if exc_setrange_capacity.ok is no then
                give back {server: exc_server, response: encode_error(exc_setrange_capacity.message), close: no}
            end
            set exc_setrange_new to exc_setrange_prefix.text
            if exc_setrange_pad_len > 0 then
                set exc_setrange_new to text.pad(exc_setrange_new, length(exc_setrange_prefix.text) + exc_setrange_pad_len, bytes_text([0]))
            end
            set exc_setrange_new to exc_setrange_new + exc_setrange_value_text + exc_setrange_tail
            set exc_setrange_write to store_write_result(exc_server, exc_setrange_key, exc_setrange_new)
            if exc_setrange_write.ok is no then
                give back {server: exc_setrange_write.server, response: encode_error(exc_setrange_write.message), close: no}
            end
            set exc_server to exc_setrange_write.server
            give back {server: exc_server, response: encode_integer(byte_length(exc_setrange_new)), close: no}
        end
        if exc_name is "EXPIRE" or exc_name is "PEXPIRE" or exc_name is "EXPIREAT" or exc_name is "PEXPIREAT" then
            if length(exc_command) < 3 or length(exc_command) > 4 then
                give back {server: exc_server, response: encode_error("wrong number of arguments for '" + lowercase(exc_name) + "' command"), close: no}
            end
            set exc_exp_key to arg_text(exc_command[1])
            set exc_exp_text to parse_int64_text(arg_text(exc_command[2]))
            if exc_exp_text is nothing then
                give back {server: exc_server, response: encode_error("value is not an integer or out of range"), close: no}
            end
            set exc_exp_mode to ""
            if length(exc_command) is 4 then
                set exc_exp_mode to uppercase(arg_text(exc_command[3]))
                if exc_exp_mode is not "NX" and exc_exp_mode is not "XX" and exc_exp_mode is not "GT" and exc_exp_mode is not "LT" then
                    give back {server: exc_server, response: encode_error("Unsupported option " + exc_exp_mode), close: no}
                end
            end
            set exc_exp_now to now_millis(exc_server)
            set exc_exp_deadline_mode to "PXAT"
            if exc_name is "EXPIRE" then
                set exc_exp_deadline_mode to "EX"
            else if exc_name is "PEXPIRE" then
                set exc_exp_deadline_mode to "PX"
            else if exc_name is "EXPIREAT" then
                set exc_exp_deadline_mode to "EXAT"
            end
            set exc_exp_built to deadline_from_mode(exc_exp_deadline_mode, exc_exp_text, exc_exp_now)
            if exc_exp_built.ok is no then
                give back {server: exc_server, response: encode_error("invalid expire time in '" + lowercase(exc_name) + "' command"), close: no}
            end
            if parse_int64_text(exc_exp_built.text) is nothing then
                give back {server: exc_server, response: encode_error("invalid expire time in '" + lowercase(exc_name) + "' command"), close: no}
            end
            set exc_exp_at to deadline_store_value(exc_exp_built.text)
            set exc_exp_result to expire_apply(exc_server, exc_exp_key, exc_exp_at, exc_exp_mode)
            give back {server: exc_exp_result.server, response: exc_exp_result.response, close: no}
        end
        if exc_name is "TTL" or exc_name is "PTTL" or exc_name is "EXPIRETIME" or exc_name is "PEXPIRETIME" then
            if length(exc_command) is not 2 then
                give back {server: exc_server, response: encode_error("wrong number of arguments for '" + lowercase(exc_name) + "' command"), close: no}
            end
            set exc_ttl_key to arg_text(exc_command[1])
            if store_get(exc_server, exc_ttl_key).found is no then
                give back {server: exc_server, response: encode_integer(-2), close: no}
            end
            set exc_ttl_at to expire_at(exc_server, exc_ttl_key)
            if exc_ttl_at is nothing then
                give back {server: exc_server, response: encode_integer(-1), close: no}
            end
            set exc_ttl_now to now_millis(exc_server)
            if deadline_is_expired(exc_ttl_at, exc_ttl_now) is yes then
                set exc_ttl_deleted to server_store_delete(exc_server, exc_ttl_key)
                set exc_server to exc_ttl_deleted.server
                if exc_ttl_deleted.existed is yes then
                    set exc_server to touch_key(exc_server, exc_ttl_key)
                end
                set exc_server to expire_delete(exc_server, exc_ttl_key)
                give back {server: exc_server, response: encode_integer(-2), close: no}
            end
            set exc_ttl_at_text to deadline_to_text(exc_ttl_at)
            set exc_ttl_now_text to decimal_from_value(exc_ttl_now)
            if exc_ttl_at_text is nothing or exc_ttl_now_text is nothing then
                give back {server: exc_server, response: encode_integer(-1), close: no}
            end
            set exc_ttl_delta_text to signed_add(exc_ttl_at_text, negate_int_text(exc_ttl_now_text)).text
            if exc_name is "EXPIRETIME" then
                if starts_with(exc_ttl_at_text, "-") then
                    give back {server: exc_server, response: encode_integer(-1), close: no}
                end
                set exc_ttl_seconds_text to divide_decimal_small(exc_ttl_at_text, 1000)
                give back {server: exc_server, response: encode_integer(exc_ttl_seconds_text), close: no}
            end
            if exc_name is "PEXPIRETIME" then
                if starts_with(exc_ttl_at_text, "-") then
                    give back {server: exc_server, response: encode_integer(-1), close: no}
                end
                give back {server: exc_server, response: encode_integer(exc_ttl_at_text), close: no}
            end
            if exc_name is "TTL" then
                if starts_with(exc_ttl_delta_text, "-") then
                    set exc_ttl_delta_text to "0"
                end
                set exc_ttl_rounded to signed_add(exc_ttl_delta_text, "500")
                if exc_ttl_rounded.overflow is yes then
                    give back {server: exc_server, response: encode_integer("9223372036854775807"), close: no}
                end
                set exc_ttl_seconds_text to divide_decimal_small(exc_ttl_rounded.text, 1000)
                give back {server: exc_server, response: encode_integer(exc_ttl_seconds_text), close: no}
            end
            if starts_with(exc_ttl_delta_text, "-") then
                set exc_ttl_delta_text to "0"
            end
            give back {server: exc_server, response: encode_integer(exc_ttl_delta_text), close: no}
        end
        if exc_name is "PERSIST" then
            if length(exc_command) is not 2 then
                give back {server: exc_server, response: encode_error("wrong number of arguments for 'persist' command"), close: no}
            end
            if store_get(exc_server, arg_text(exc_command[1])).found is no then
                give back {server: exc_server, response: encode_integer(0), close: no}
            end
            if expire_at(exc_server, arg_text(exc_command[1])) is nothing then
                give back {server: exc_server, response: encode_integer(0), close: no}
            end
            set exc_server to expire_delete(exc_server, arg_text(exc_command[1]))
            set exc_server to touch_key(exc_server, arg_text(exc_command[1]))
            give back {server: exc_server, response: encode_integer(1), close: no}
        end
        if exc_name is "SELECT" then
            if length(exc_command) is not 2 then
                give back {server: exc_server, response: encode_error("wrong number of arguments for 'select' command"), close: no}
            end
            if arg_text(exc_command[1]) is "0" then
                give back {server: exc_server, response: encode_simple("OK"), close: no}
            end
            give back {server: exc_server, response: encode_error("DB index is out of range"), close: no}
        end
        if exc_name is "CLIENT" then
            if length(exc_command) < 2 then
                give back {server: exc_server, response: encode_error("wrong number of arguments for 'client' command"), close: no}
            end
            set exc_client_command to uppercase(arg_text(exc_command[1]))
            set exc_client to client_find(exc_server, exc_id)
            if exc_client_command is "ID" then
                give back {server: exc_server, response: encode_integer(exc_id), close: no}
            end
            if exc_client_command is "GETNAME" then
                if exc_client is nothing then
                    give back {server: exc_server, response: encode_bulk(nothing), close: no}
                end
                if exc_client.name is "" then
                    give back {server: exc_server, response: encode_bulk(nothing), close: no}
                end
                give back {server: exc_server, response: encode_bulk(exc_client.name), close: no}
            end
            if exc_client_command is "SETNAME" then
                if length(exc_command) is not 3 then
                    give back {server: exc_server, response: encode_error("wrong number of arguments for 'client setname' command"), close: no}
                end
                if exc_client is nothing then
                    give back {server: exc_server, response: encode_error("client is not connected"), close: no}
                end
                set exc_client_name to arg_text(exc_command[2])
                if byte_length(exc_client_name) > MAX_CLIENT_METADATA_BYTES then
                    give back {server: exc_server, response: encode_error("Client name is too long"), close: no}
                end
                set exc_client_name_i to 0
                while exc_client_name_i < length(exc_client_name)
                    set exc_client_name_code to char_code(char_at(exc_client_name, exc_client_name_i))
                    if exc_client_name_code < 33 or exc_client_name_code > 126 then
                        give back {server: exc_server, response: encode_error("Client names cannot contain spaces, newlines or special characters."), close: no}
                    end
                    set exc_client_name_i to exc_client_name_i + 1
                end
                set exc_client.name to exc_client_name
                set exc_server to replace_client(exc_server, exc_id, exc_client)
                give back {server: exc_server, response: encode_simple("OK"), close: no}
            end
            if exc_client_command is "SETINFO" then
                if length(exc_command) is not 4 then
                    give back {server: exc_server, response: encode_error("wrong number of arguments for 'client setinfo' command"), close: no}
                end
                if exc_client is nothing then
                    give back {server: exc_server, response: encode_error("client is not connected"), close: no}
                end
                set exc_info_kind to uppercase(arg_text(exc_command[2]))
                if exc_info_kind is not "LIB-NAME" and exc_info_kind is not "LIB-VER" then
                    give back {server: exc_server, response: encode_error("unknown subcommand for 'client setinfo' command"), close: no}
                end
                set exc_info_value to arg_text(exc_command[3])
                if byte_length(exc_info_value) > MAX_CLIENT_METADATA_BYTES then
                    give back {server: exc_server, response: encode_error("Client info value is too long"), close: no}
                end
                set exc_info_i to 0
                while exc_info_i < length(exc_info_value)
                    set exc_info_code to char_code(char_at(exc_info_value, exc_info_i))
                    if exc_info_code < 33 or exc_info_code > 126 then
                        give back {server: exc_server, response: encode_error("Client info values cannot contain spaces, newlines or special characters."), close: no}
                    end
                    set exc_info_i to exc_info_i + 1
                end
                if exc_info_kind is "LIB-NAME" then
                    set exc_client.lib_name to exc_info_value
                else
                    set exc_client.lib_ver to exc_info_value
                end
                set exc_server to replace_client(exc_server, exc_id, exc_client)
                give back {server: exc_server, response: encode_simple("OK"), close: no}
            end
            if exc_client_command is "LIST" then
                set exc_lines to []
                for each exc_peer in exc_server.clients
                    set exc_lines to push(exc_lines, client_line(exc_server, exc_peer))
                end
                give back {server: exc_server, response: encode_bulk(join(exc_lines, CRLF) + CRLF), close: no}
            end
            if exc_client_command is "INFO" then
                if exc_client is nothing then
                    give back {server: exc_server, response: encode_bulk(""), close: no}
                end
                give back {server: exc_server, response: encode_bulk(client_line(exc_server, exc_client) + CRLF), close: no}
            end
            if exc_client_command is "KILL" then
                if length(exc_command) < 3 then
                    give back {server: exc_server, response: encode_error("wrong number of arguments for 'client kill' command"), close: no}
                end
                set exc_kill_token to uppercase(arg_text(exc_command[2]))
                if exc_kill_token is "ADDR" or exc_kill_token is "LADDR" or exc_kill_token is "TYPE" or exc_kill_token is "USER" or exc_kill_token is "SKIPME" then
                    give back {server: exc_server, response: encode_error("unsupported CLIENT KILL filter: " + exc_kill_token), close: no}
                end
                set exc_kill_index to 2
                if exc_kill_token is "ID" then
                    set exc_kill_index to 3
                end
                if length(exc_command) <= exc_kill_index then
                    give back {server: exc_server, response: encode_error("wrong number of arguments for 'client kill' command"), close: no}
                end
                set exc_kill_id to parse_int(arg_text(exc_command[exc_kill_index]))
                if exc_kill_id is nothing then
                    give back {server: exc_server, response: encode_error("value is not an integer or out of range"), close: no}
                end
                set exc_kill_target to client_find(exc_server, exc_kill_id)
                if exc_kill_target is nothing then
                    give back {server: exc_server, response: encode_integer(0), close: no}
                end
                set exc_kill_target.closing to yes
                set exc_server to replace_client(exc_server, exc_kill_id, exc_kill_target)
                if exc_kill_id is exc_id then
                    give back {server: exc_server, response: encode_integer(1), close: yes}
                end
                give back {server: exc_server, response: encode_integer(1), close: no}
            end
            give back {server: exc_server, response: encode_error("unknown subcommand for 'client' command"), close: no}
        end
        if exc_name is "COMMAND" then
            set exc_command_sub to ""
            if length(exc_command) >= 2 then
                set exc_command_sub to uppercase(arg_text(exc_command[1]))
            end
            if exc_command_sub is "" then
                set exc_command_out to "*" + to_text(length(command_specs())) + CRLF
                for each exc_command_spec in command_specs()
                    set exc_command_out to exc_command_out + command_spec_info(exc_command_spec)
                end
                give back {server: exc_server, response: exc_command_out, close: no}
            end
            if exc_command_sub is "COUNT" then
                if length(exc_command) is not 2 then
                    give back {server: exc_server, response: encode_error("wrong number of arguments for 'command count' command"), close: no}
                end
                give back {server: exc_server, response: encode_integer(length(command_specs())), close: no}
            end
            if exc_command_sub is "GETKEYS" then
                if length(exc_command) < 3 then
                    give back {server: exc_server, response: encode_error("wrong number of arguments for 'command getkeys' command"), close: no}
                end
                set exc_getkeys to command_keys(skip(exc_command, 2))
                if exc_getkeys is nothing then
                    give back {server: exc_server, response: encode_error("invalid command specified"), close: no}
                end
                give back {server: exc_server, response: encode_array(exc_getkeys), close: no}
            end
            if exc_command_sub is "INFO" then
                set exc_command_names to skip(exc_command, 2)
                set exc_command_out to "*" + to_text(length(exc_command_names)) + CRLF
                for each exc_command_name in exc_command_names
                    set exc_command_spec to command_spec_find(arg_text(exc_command_name))
                    if exc_command_spec is nothing then
                        set exc_command_out to exc_command_out + "*-1" + CRLF
                    else
                        set exc_command_out to exc_command_out + command_spec_info(exc_command_spec)
                    end
                end
                give back {server: exc_server, response: exc_command_out, close: no}
            end
            if exc_command_sub is "DOCS" then
                set exc_command_names to skip(exc_command, 2)
                if length(exc_command_names) is 0 then
                    set exc_command_names to command_specs()
                end
                set exc_command_out to "*" + to_text(length(exc_command_names) * 2) + CRLF
                for each exc_command_name in exc_command_names
                    if is_record(exc_command_name) then
                        set exc_command_spec to exc_command_name
                        set exc_command_out to exc_command_out + encode_bulk(exc_command_spec.name)
                        set exc_command_out to exc_command_out + command_spec_docs(exc_command_spec)
                    else
                        set exc_command_spec to command_spec_find(arg_text(exc_command_name))
                        if exc_command_spec is nothing then
                            set exc_command_out to exc_command_out + encode_bulk(arg_text(exc_command_name))
                            set exc_command_out to exc_command_out + "*-1" + CRLF
                        else
                            set exc_command_out to exc_command_out + encode_bulk(exc_command_spec.name)
                            set exc_command_out to exc_command_out + command_spec_docs(exc_command_spec)
                        end
                    end
                end
                give back {server: exc_server, response: exc_command_out, close: no}
            end
            give back {server: exc_server, response: encode_error("unknown subcommand for 'command' command"), close: no}
        end
        if exc_name is "CONFIG" then
            if length(exc_command) < 2 then
                give back {server: exc_server, response: encode_error("wrong number of arguments for 'config' command"), close: no}
            end
            set exc_config_sub to uppercase(arg_text(exc_command[1]))
            if exc_config_sub is "GET" then
                if length(exc_command) < 3 then
                    give back {server: exc_server, response: encode_error("wrong number of arguments for 'config get' command"), close: no}
                end
                set exc_config_values to []
                set exc_config_glob_remaining to MAX_GLOB_STEPS
                set exc_config_i to 2
                while exc_config_i < length(exc_command)
                    set exc_config_entries to config_entries_budgeted(exc_server, arg_text(exc_command[exc_config_i]), exc_config_glob_remaining)
                    if exc_config_entries.ok is no then
                        give back {server: exc_server, response: encode_error(exc_config_entries.message), close: no}
                    end
                    for each exc_config_entry in exc_config_entries.entries
                        set exc_config_values to push(exc_config_values, exc_config_entry.name)
                        set exc_config_values to push(exc_config_values, exc_config_entry.value)
                    end
                    set exc_config_i to exc_config_i + 1
                end
                give back {server: exc_server, response: encode_array(exc_config_values), close: no}
            end
            if exc_config_sub is "SET" then
                if length(exc_command) < 4 or (length(exc_command) - 2) % 2 is not 0 then
                    give back {server: exc_server, response: encode_error("wrong number of arguments for 'config set' command"), close: no}
                end
                set exc_config_state to config_snapshot(exc_server)
                set exc_config_i to 2
                while exc_config_i < length(exc_command)
                    set exc_config_set to config_set(exc_server, arg_text(exc_command[exc_config_i]), arg_text(exc_command[exc_config_i + 1]))
                    if exc_config_set.ok is no then
                        set exc_server to config_restore(exc_server, exc_config_state)
                        give back {server: exc_server, response: encode_error(exc_config_set.message), close: no}
                    end
                    set exc_server to exc_config_set.server
                    set exc_config_i to exc_config_i + 2
                end
                give back {server: exc_server, response: encode_simple("OK"), close: no}
            end
            if exc_config_sub is "RESETSTAT" then
                if length(exc_command) is not 2 then
                    give back {server: exc_server, response: encode_error("wrong number of arguments for 'config resetstat' command"), close: no}
                end
                set exc_server.stats to empty_stats()
                give back {server: exc_server, response: encode_simple("OK"), close: no}
            end
            give back {server: exc_server, response: encode_error("unknown subcommand for 'config' command"), close: no}
        end
        if exc_name is "INFO" then
            set exc_info_lines to ["# Server", "redis_version:7.0.0", "rb_redis_version:" + SERVER_VERSION, "# Clients", "connected_clients:" + to_text(length(exc_server.clients)), "maxclients:" + to_text(exc_server.max_clients), "# Stats", "total_connections_received:" + to_text(exc_server.stats.accepted), "rejected_connections:" + to_text(exc_server.stats.rejected), "total_commands_processed:" + to_text(exc_server.stats.commands), "total_events_processed:" + to_text(exc_server.stats.events), "total_ticks_processed:" + to_text(exc_server.stats.ticks), "idle_clients_closed:" + to_text(exc_server.stats.idle_closed), "server_shutdowns:" + to_text(exc_server.stats.shutdowns), "total_net_input_bytes:" + to_text(exc_server.stats.bytes_in), "total_net_output_bytes:" + to_text(exc_server.stats.bytes_out), "listener_accepts:" + to_text(exc_server.stats.listener_accepts), "listener_rejects:" + to_text(exc_server.stats.listener_rejects), "read_events:" + to_text(exc_server.stats.reads), "write_events:" + to_text(exc_server.stats.writes), "partial_writes:" + to_text(exc_server.stats.partial_writes), "loop_rounds:" + to_text(exc_server.stats.rounds), "# Persistence", "loading:0", "rdb_last_save_time:" + to_text(exc_server.last_saved), "rdb_changes_since_last_save:" + to_text(exc_server.dirty), "rdb_bgsave_in_progress:0", "bgsave_sync:1", "aof_rewrite_in_progress:0", "aof_rewrite_sync:1", "rdb_saves:" + to_text(exc_server.stats.saves), "rdb_loads:" + to_text(exc_server.stats.loads), "aof_appends:" + to_text(exc_server.stats.aof_appends), "aof_replayed:" + to_text(exc_server.stats.aof_replayed), "aof_recovered:" + to_text(exc_server.stats.aof_recovered), "# Transactions", "executed_transactions:" + to_text(exc_server.stats.transactions), "watch_conflicts:" + to_text(exc_server.stats.watch_conflicts), "# Listeners", "registered_listeners:" + to_text(length(exc_server.listeners)), "# Keyspace", "db0:keys=" + to_text(length(exc_server.store)) + ",expires=" + to_text(length(exc_server.expires)) + ",avg_ttl=0"]
            give back {server: exc_server, response: encode_bulk(join(exc_info_lines, CRLF) + CRLF), close: no}
        end
        if exc_name is "SAVE" or exc_name is "BGSAVE" then
            if length(exc_command) > 2 then
                give back {server: exc_server, response: encode_error("wrong number of arguments for '" + lowercase(exc_name) + "' command"), close: no}
            end
            set exc_save_path to exc_server.persistence_path
            if length(exc_command) is 2 then
                set exc_save_path to arg_text(exc_command[1])
            end
            if not is_text(exc_save_path) then
                give back {server: exc_server, response: encode_error("persistence path is not configured"), close: no}
            end
            if trim(exc_save_path) is "" then
                give back {server: exc_server, response: encode_error("persistence path is not configured"), close: no}
            end
            if is_list(exc_server.store) and length(exc_server.store) > MAX_SYNC_BACKGROUND_ENTRIES then
                give back {server: exc_server, response: encode_error("synchronous save refused: store exceeds " + to_text(MAX_SYNC_BACKGROUND_ENTRIES) + " entries"), close: no}
            end
            set exc_saved to save_snapshot(exc_server, exc_save_path)
            if exc_saved.ok is no then
                give back {server: exc_saved.server, response: encode_error("snapshot save failed: " + exc_saved.message), close: no}
            end
            if exc_name is "BGSAVE" then
                give back {server: exc_saved.server, response: encode_simple("Background saving started"), close: no}
            end
            give back {server: exc_saved.server, response: encode_simple("OK"), close: no}
        end
        if exc_name is "LASTSAVE" then
            if length(exc_command) is not 1 then
                give back {server: exc_server, response: encode_error("wrong number of arguments for 'lastsave' command"), close: no}
            end
            give back {server: exc_server, response: encode_integer(exc_server.last_saved), close: no}
        end
        if exc_name is "BGREWRITEAOF" then
            if length(exc_command) > 2 then
                give back {server: exc_server, response: encode_error("wrong number of arguments for 'bgrewriteaof' command"), close: no}
            end
            set exc_aof_path to exc_server.aof_path
            if length(exc_command) is 2 then
                set exc_aof_path to arg_text(exc_command[1])
            end
            if not is_text(exc_aof_path) then
                give back {server: exc_server, response: encode_error("append-only file path is not configured"), close: no}
            end
            if trim(exc_aof_path) is "" then
                give back {server: exc_server, response: encode_error("append-only file path is not configured"), close: no}
            end
            if is_list(exc_server.store) and length(exc_server.store) > MAX_SYNC_BACKGROUND_ENTRIES then
                give back {server: exc_server, response: encode_error("synchronous AOF rewrite refused: store exceeds " + to_text(MAX_SYNC_BACKGROUND_ENTRIES) + " entries"), close: no}
            end
            set exc_aof_rewritten to aof_rewrite(exc_server, exc_aof_path)
            if exc_aof_rewritten.ok is no then
                give back {server: exc_aof_rewritten.server, response: encode_error("append-only rewrite failed: " + exc_aof_rewritten.message), close: no}
            end
            give back {server: exc_aof_rewritten.server, response: encode_simple("Background append only file rewriting started"), close: no}
        end
        if exc_name is "QUIT" then
            give back {server: exc_server, response: encode_simple("OK"), close: yes}
        end
        give back {server: exc_server, response: encode_error("unknown command '" + lowercase(exc_name) + "'"), close: no}
    end
    to drain_client(drc_server, drc_id)
        set drc_client to client_find(drc_server, drc_id)
        if drc_client is nothing then
            give back {ok: no, server: drc_server, executed: 0, errors: ["client is not connected"], message: "client is not connected"}
        end
        set drc_buffer to drc_client.input
        set drc_output to drc_client.output
        set drc_executed to 0
        set drc_errors to []
        set drc_closing to drc_client.closing
        set drc_steps to 0
        set drc_offset to 0
        while drc_offset < length(drc_buffer) and drc_closing is no and drc_steps < DEFAULT_MAX_COMMANDS
            set drc_steps to drc_steps + 1
            if declared_bulk_limit_exceeded_at(drc_buffer, drc_offset, drc_server.max_input) is yes then
                set drc_output to drc_output + encode_error("Protocol error: command exceeds maximum input size")
                set drc_errors to push(drc_errors, "Protocol error: command exceeds maximum input size")
                set drc_server to bump_stat(drc_server, "errors", 1)
                set drc_offset to length(drc_buffer)
                set drc_closing to yes
                break
            end
            set drc_parsed to parse_command_at(drc_buffer, drc_offset)
            if drc_parsed.need_more is yes then
                break
            end
            if drc_parsed.ok is no then
                set drc_output to drc_output + encode_error("Protocol error: " + drc_parsed.message)
                set drc_errors to push(drc_errors, "Protocol error: " + drc_parsed.message)
                set drc_server to bump_stat(drc_server, "errors", 1)
                set drc_offset to length(drc_buffer)
                set drc_closing to yes
                break
            end
            if drc_parsed.next <= drc_offset then
                break
            end
            set drc_offset to drc_parsed.next
            if length(drc_parsed.command) > 0 then
                set drc_result to execute_command(drc_server, drc_id, drc_parsed.command)
                set drc_server to drc_result.server
                if drc_result.response is not "" then
                    set drc_output to drc_output + drc_result.response
                end
                set drc_executed to drc_executed + 1
                set drc_server to bump_stat(drc_server, "commands", 1)
                if drc_result.close is yes then
                    set drc_closing to yes
                end
                set drc_capped to cap_output_buffer(drc_server, drc_output)
                set drc_server to drc_capped.server
                set drc_output to drc_capped.output
                if drc_capped.exceeded is yes then
                    set drc_closing to yes
                    set drc_errors to push(drc_errors, "output buffer limit exceeded")
                    break
                end
            end
        end
        set drc_buffer to slice_safe(drc_buffer, drc_offset, length(drc_buffer) - drc_offset)
        set drc_final to client_find(drc_server, drc_id)
        if drc_final is not nothing then
            set drc_final.input to drc_buffer
            set drc_final.output to drc_output
            set drc_final.closing to drc_closing
            set drc_final.requests to drc_final.requests + drc_executed
            set drc_server to replace_client(drc_server, drc_id, drc_final)
        end
        give back {ok: yes, server: drc_server, executed: drc_executed, errors: drc_errors, message: ""}
    end
    to aggregate_input_bytes(aib_server)
        set aib_total to 0
        if is_record(aib_server) and is_list(aib_server.clients) then
            for each aib_client in aib_server.clients
                if is_record(aib_client) and is_text(aib_client.input) then
                    set aib_total to aib_total + byte_length(aib_client.input)
                end
            end
        end
        give back aib_total
    end
    to feed_client(fdc_server, fdc_id, fdc_data)
        if not is_text(fdc_data) then
            give back {ok: no, server: fdc_server, executed: 0, errors: ["data is not text"], message: "data is not text"}
        end
        if text_is_utf8(fdc_data) is no then
            give back {ok: no, server: fdc_server, executed: 0, errors: [BINARY_UNSUPPORTED_MESSAGE], message: BINARY_UNSUPPORTED_MESSAGE}
        end
        set fdc_client to client_find(fdc_server, fdc_id)
        if fdc_client is nothing then
            give back {ok: no, server: fdc_server, executed: 0, errors: ["client is not connected"], message: "client " + to_text(fdc_id) + " is not connected"}
        end
        if fdc_client.closing is yes then
            give back {ok: no, server: fdc_server, executed: 0, errors: ["connection is closing"], message: "client " + to_text(fdc_id) + " is closing"}
        end
        if is_number(fdc_server.max_input) and fdc_server.max_input > 0 and byte_length(fdc_client.input) + byte_length(fdc_data) > fdc_server.max_input then
            set fdc_client.output to fdc_client.output + encode_error("Protocol error: input buffer limit exceeded")
            set fdc_client.input to ""
            set fdc_client.bytes_in to fdc_client.bytes_in + byte_length(fdc_data)
            set fdc_client.last_active to fdc_server.clock
            set fdc_client.closing to yes
            set fdc_server to bump_stat(fdc_server, "bytes_in", byte_length(fdc_data))
            set fdc_server to bump_stat(fdc_server, "errors", 1)
            set fdc_server to replace_client(fdc_server, fdc_id, fdc_client)
            give back {ok: yes, server: fdc_server, executed: 0, errors: ["input buffer limit exceeded"], message: ""}
        end
        if is_number(fdc_server.max_aggregate_input) and fdc_server.max_aggregate_input > 0 then
            if aggregate_input_bytes(fdc_server) + byte_length(fdc_data) > fdc_server.max_aggregate_input then
                set fdc_client.output to fdc_client.output + encode_error("Protocol error: aggregate input buffer limit exceeded")
                set fdc_client.input to ""
                set fdc_client.bytes_in to fdc_client.bytes_in + byte_length(fdc_data)
                set fdc_client.last_active to fdc_server.clock
                set fdc_client.closing to yes
                set fdc_server to bump_stat(fdc_server, "bytes_in", byte_length(fdc_data))
                set fdc_server to bump_stat(fdc_server, "errors", 1)
                set fdc_server to replace_client(fdc_server, fdc_id, fdc_client)
                give back {ok: yes, server: fdc_server, executed: 0, errors: ["aggregate input buffer limit exceeded"], message: ""}
            end
        end
        set fdc_client.input to fdc_client.input + fdc_data
        set fdc_client.bytes_in to fdc_client.bytes_in + byte_length(fdc_data)
        set fdc_client.last_active to fdc_server.clock
        set fdc_server to bump_stat(fdc_server, "bytes_in", byte_length(fdc_data))
        set fdc_server to replace_client(fdc_server, fdc_id, fdc_client)
        set fdc_result to drain_client(fdc_server, fdc_id)
        set fdc_server to fdc_result.server
        set fdc_final to client_find(fdc_server, fdc_id)
        if fdc_final is not nothing then
            set fdc_limited to enforce_output_limit(fdc_server, fdc_id)
            set fdc_server to fdc_limited.server
            if fdc_limited.exceeded is yes then
                set fdc_result.errors to push(fdc_result.errors, "output buffer limit exceeded")
            end
        end
        give back {ok: yes, server: fdc_server, executed: fdc_result.executed, errors: fdc_result.errors, message: ""}
    end
    to dispatch_event(dse_server, dse_event)
        if not is_record(dse_event) then
            give back {ok: no, server: dse_server, executed: 0, errors: ["event is not an object"], message: "event is not an object"}
        end
        set dse_server to bump_stat(dse_server, "events", 1)
        if not is_text(dse_event.kind) then
            give back {ok: no, server: dse_server, executed: 0, errors: ["event has no kind"], message: "event has no kind"}
        end
        if dse_event.now is not nothing then
            if not is_number(dse_event.now) or not is_whole_number(dse_event.now) or dse_event.now < 0 or dse_event.now > 9007199254740991 then
                give back {ok: no, server: dse_server, executed: 0, errors: ["event clock must be a non-negative whole number"], message: "event clock must be a non-negative whole number"}
            end
            set dse_server.clock to dse_event.now
        end
        set dse_kind to lowercase(dse_event.kind)
        if dse_kind is "accept" then
            set dse_accepted to accept_client(dse_server, dse_event.client)
            give back {ok: dse_accepted.ok, server: dse_accepted.server, executed: 0, errors: [], message: dse_accepted.message}
        end
        if dse_kind is "data" then
            set dse_fed to feed_client(dse_server, dse_event.client, dse_event.data)
            give back {ok: dse_fed.ok, server: dse_fed.server, executed: dse_fed.executed, errors: dse_fed.errors, message: dse_fed.message}
        end
        if dse_kind is "close" then
            set dse_closed to close_client(dse_server, dse_event.client)
            give back {ok: dse_closed.ok, server: dse_closed.server, executed: 0, errors: [], message: dse_closed.message}
        end
        if dse_kind is "eof" or dse_kind is "half_close" then
            set dse_eof to request_close(dse_server, dse_event.client)
            give back {ok: dse_eof.ok, server: dse_eof.server, executed: 0, errors: [], message: dse_eof.message}
        end
        if dse_kind is "tick" or dse_kind is "idle" then
            set dse_server to bump_stat(dse_server, "ticks", 1)
            set dse_reap to reap_idle_clients(dse_server)
            give back {ok: yes, server: dse_reap.server, executed: 0, errors: [], message: ""}
        end
        if dse_kind is "shutdown" then
            set dse_shutdown to shutdown_server(dse_server)
            give back {ok: yes, server: dse_shutdown.server, executed: 0, errors: [], message: dse_shutdown.message}
        end
        give back {ok: no, server: dse_server, executed: 0, errors: ["unknown event kind: " + dse_kind], message: "unknown event kind: " + dse_kind}
    end
    to run_events(rne_server, rne_events)
        set rne_server_state to rne_server
        set rne_transcript to []
        set rne_errors to []
        set rne_processed to 0
        if not is_list(rne_events) then
            give back {ok: no, server: rne_server_state, processed: 0, transcript: [], errors: ["events are not a list"], message: "events are not a list"}
        end
        for each rne_event in rne_events
            set rne_result to dispatch_event(rne_server_state, rne_event)
            set rne_server_state to rne_result.server
            set rne_processed to rne_processed + 1
            set rne_step_errors to []
            if rne_result.ok is no and length(rne_result.errors) is 0 then
                set rne_step_errors to push(rne_step_errors, rne_result.message)
            end
            for each rne_problem in rne_result.errors
                set rne_step_errors to push(rne_step_errors, rne_problem)
            end
            for each rne_problem in rne_step_errors
                set rne_errors to push(rne_errors, "step " + to_text(rne_processed) + ": " + rne_problem)
            end
            set rne_collected to collect_output(rne_server_state)
            set rne_server_state to rne_collected.server
            for each rne_chunk in rne_collected.chunks
                set rne_transcript to push(rne_transcript, {step: rne_processed, client: rne_chunk.id, data: rne_chunk.data})
            end
        end
        set rne_message to ""
        if length(rne_errors) > 0 then
            set rne_message to join(rne_errors, "; ")
        end
        give back {ok: length(rne_errors) is 0, server: rne_server_state, processed: rne_processed, transcript: rne_transcript, errors: rne_errors, message: rne_message}
    end
    to execute_text(ext_server, ext_id, ext_data)
        if client_find(ext_server, ext_id) is nothing then
            set ext_accepted to accept_client(ext_server, ext_id)
            if ext_accepted.ok is no then
                give back {ok: no, server: ext_accepted.server, response: "", executed: 0, errors: [ext_accepted.message], message: ext_accepted.message}
            end
            set ext_server to ext_accepted.server
        end
        set ext_fed to feed_client(ext_server, ext_id, ext_data)
        if ext_fed.ok is no then
            give back {ok: no, server: ext_fed.server, response: "", executed: 0, errors: ext_fed.errors, message: ext_fed.message}
        end
        set ext_taken to take_output(ext_fed.server, ext_id)
        if length(ext_fed.errors) > 0 then
            give back {ok: no, server: ext_taken.server, response: ext_taken.data, executed: ext_fed.executed, errors: ext_fed.errors, message: join(ext_fed.errors, "; ")}
        end
        give back {ok: yes, server: ext_taken.server, response: ext_taken.data, executed: ext_fed.executed, errors: ext_fed.errors, message: ""}
    end
    to aof_replay(aof_server, aof_path)
        if not is_record(aof_server) then
            give back {ok: no, server: aof_server, path: aof_path, applied: 0, errors: ["server is not an object"], recovered: no, message: "server is not an object"}
        end
        set aof_initial_state to mutation_state(aof_server)
        if not is_text(aof_path) then
            give back {ok: no, server: aof_server, path: aof_path, applied: 0, errors: ["append-only file path must not be empty"], recovered: no, message: "append-only file path must not be empty"}
        end
        if trim(aof_path) is "" then
            give back {ok: no, server: aof_server, path: aof_path, applied: 0, errors: ["append-only file path must not be empty"], recovered: no, message: "append-only file path must not be empty"}
        end
        set aof_target to path_target_ok(aof_server, aof_path)
        if aof_target.ok is no then
            set aof_unsafe_message to "unsafe append-only file path: " + aof_target.message
            give back {ok: no, server: aof_server, path: aof_path, applied: 0, errors: [aof_unsafe_message], recovered: no, message: aof_unsafe_message}
        end
        if path_is_safe(aof_path) is no then
            set aof_unsafe_message to "unsafe append-only file path: " + path_safety_message(aof_path)
            give back {ok: no, server: aof_server, path: aof_path, applied: 0, errors: [aof_unsafe_message], recovered: no, message: aof_unsafe_message}
        end
        set aof_probe to path_exists_safe(aof_path)
        if aof_probe.ok is no then
            set aof_probe_message to "cannot probe append-only file: " + aof_probe.message
            give back {ok: no, server: aof_server, path: aof_path, applied: 0, errors: [aof_probe_message], recovered: no, message: aof_probe_message}
        end
        if aof_probe.exists is no then
            set aof_server.aof_path to aof_path
            set aof_server.aof_bytes_path to aof_path
            set aof_server.aof_bytes to 0
            give back {ok: yes, server: aof_server, path: aof_path, applied: 0, errors: [], recovered: no, message: ""}
        end
        set aof_read to read_file_capped(aof_path, aof_byte_limit(aof_server), "append-only file")
        if aof_read.ok is no then
            give back {ok: no, server: aof_server, path: aof_path, applied: 0, errors: [aof_read.message], recovered: no, message: aof_read.message}
        end
        set aof_text to aof_read.text
        set aof_offset to 0
        set aof_applied to 0
        set aof_errors to []
        set aof_recovered to no
        set aof_hard_error to no
        while aof_offset < length(aof_text)
            set aof_skipping to yes
            set aof_skipped to no
            while aof_skipping is yes and aof_offset < length(aof_text)
                set aof_lead to char_at(aof_text, aof_offset)
                if aof_lead is "\r" or aof_lead is "\n" or aof_lead is " " or aof_lead is "\t" then
                    set aof_offset to aof_offset + 1
                    set aof_skipped to yes
                else
                    set aof_skipping to no
                end
            end
            if aof_offset >= length(aof_text) then
                if aof_skipped is yes then
                    set aof_recovered to yes
                    set aof_errors to push(aof_errors, "truncated append-only command ignored")
                end
                break
            end
            set aof_is_array to no
            if char_at(aof_text, aof_offset) is "*" then
                set aof_is_array to yes
            end
            if aof_is_array is no then
                set aof_recovered to yes
                set aof_hard_error to yes
                set aof_errors to push(aof_errors, "invalid append-only command: AOF/replay requires RESP array frames")
                break
            end
            set aof_parsed to parse_command_at(aof_text, aof_offset)
            if aof_parsed.need_more is yes then
                if aof_offset < length(aof_text) then
                    set aof_recovered to yes
                    set aof_errors to push(aof_errors, "truncated append-only command ignored")
                end
                break
            end
            if aof_parsed.ok is no then
                set aof_recovered to yes
                set aof_hard_error to yes
                set aof_errors to push(aof_errors, "invalid append-only command: " + aof_parsed.message)
                break
            end
            if aof_parsed.next <= aof_offset then
                break
            end
            set aof_offset to aof_parsed.next
            if command_has_null(aof_parsed.command) is yes then
                set aof_recovered to yes
                set aof_hard_error to yes
                set aof_errors to push(aof_errors, "invalid append-only command: null bulk string is not allowed in append-only command")
                break
            end
            if length(aof_parsed.command) > 0 then
                set aof_name to uppercase(arg_text(aof_parsed.command[0]))
                if command_is_write(aof_name) is no then
                    set aof_recovered to yes
                    set aof_hard_error to yes
                    set aof_errors to push(aof_errors, "non-write command in append-only file: " + lowercase(aof_name))
                    break
                end
                set aof_before to aof_server.dirty
                set aof_result to execute_command_direct(aof_server, 0, aof_parsed.command)
                set aof_server to aof_result.server
                set aof_error to no
                if is_text(aof_result.response) then
                    if starts_with(aof_result.response, "-") then
                        set aof_error to yes
                    end
                end
                if aof_error is yes or aof_server.dirty <= aof_before then
                    set aof_recovered to yes
                    set aof_hard_error to yes
                    set aof_errors to push(aof_errors, "append-only command rejected during replay: " + lowercase(aof_name))
                    break
                end
                set aof_applied to aof_applied + 1
            end
        end
        set aof_message to ""
        if length(aof_errors) > 0 then
            set aof_message to join(aof_errors, "; ")
        end
        if aof_hard_error is yes then
            if aof_applied is 0 then
                set aof_server to restore_mutation_state(aof_server, aof_initial_state)
                set aof_server to restore_aof_path_state(aof_server, aof_initial_state)
            else
                // Preserve already-parsed prefix frames for compatibility but
                // refuse to serve a partially replayed state.
                set aof_shutdown to shutdown_server(aof_server)
                set aof_server to aof_shutdown.server
            end
            give back {ok: no, server: aof_server, path: aof_path, applied: aof_applied, errors: aof_errors, recovered: aof_recovered, message: aof_message}
        end
        set aof_server.aof_path to aof_path
        set aof_server.aof_bytes_path to aof_path
        set aof_server.aof_bytes to byte_length(aof_text)
        set aof_server to bump_stat(aof_server, "aof_replayed", aof_applied)
        if aof_recovered is yes then
            set aof_server to bump_stat(aof_server, "aof_recovered", 1)
        end
        give back {ok: aof_hard_error is no, server: aof_server, path: aof_path, applied: aof_applied, errors: aof_errors, recovered: aof_recovered, message: aof_message}
    end
    to new_listener(nwl_port, nwl_options)
        set nwl_host to "127.0.0.1"
        set nwl_backlog to 128
        set nwl_max to 0
        set nwl_name to ""
        if is_record(nwl_options) then
            if is_text(nwl_options.host) then
                set nwl_host to nwl_options.host
            end
            if is_whole_number(nwl_options.backlog) then
                if nwl_options.backlog >= 0 then
                    set nwl_backlog to nwl_options.backlog
                end
            end
            if is_whole_number(nwl_options.max_connections) then
                if nwl_options.max_connections >= 0 then
                    set nwl_max to nwl_options.max_connections
                end
            end
            if is_text(nwl_options.name) then
                set nwl_name to nwl_options.name
            end
        end
        give back {id: 0, host: nwl_host, port: nwl_port, backlog: nwl_backlog, max_connections: nwl_max, name: nwl_name, state: "listening", queue: [], accepted: 0, rejected: 0, bound_at: 0}
    end
    to listener_find(lsf_server, lsf_id)
        if not is_record(lsf_server) or not is_list(lsf_server.listeners) then
            give back nothing
        end
        set lsf_i to 0
        while lsf_i < length(lsf_server.listeners)
            if lsf_server.listeners[lsf_i].id is lsf_id then
                give back lsf_server.listeners[lsf_i]
            end
            set lsf_i to lsf_i + 1
        end
        give back nothing
    end
    to listener_active_count(lac_server, lac_listener_id)
        set lac_count to 0
        if not is_record(lac_server) or not is_list(lac_server.clients) then
            give back 0
        end
        for each lac_client in lac_server.clients
            if lac_client.listener is lac_listener_id and lac_client.closing is no then
                set lac_count to lac_count + 1
            end
        end
        give back lac_count
    end
    to listener_replace(lrp_server, lrp_id, lrp_listener)
        set lrp_listeners to []
        if is_list(lrp_server.listeners) then
            for each lrp_entry in lrp_server.listeners
                if lrp_entry.id is lrp_id then
                    set lrp_listeners to push(lrp_listeners, lrp_listener)
                else
                    set lrp_listeners to push(lrp_listeners, lrp_entry)
                end
            end
        end
        set lrp_server.listeners to lrp_listeners
        give back lrp_server
    end
    to listener_line(lln_listener)
        set lln_line to "id=" + to_text(lln_listener.id)
        set lln_line to lln_line + " name=" + lln_listener.name
        set lln_line to lln_line + " addr=" + lln_listener.host + ":" + to_text(lln_listener.port)
        set lln_line to lln_line + " state=" + lln_listener.state
        set lln_line to lln_line + " queued=" + to_text(length(lln_listener.queue))
        set lln_line to lln_line + " backlog=" + to_text(lln_listener.backlog)
        set lln_line to lln_line + " accepted=" + to_text(lln_listener.accepted)
        set lln_line to lln_line + " rejected=" + to_text(lln_listener.rejected)
        give back lln_line
    end
    to listener_options_valid(lov_options)
        if not is_record(lov_options) then
            give back {ok: yes, message: ""}
        end
        if lov_options.host is not nothing and not is_text(lov_options.host) then
            give back {ok: no, message: "listener host must be text"}
        end
        if lov_options.name is not nothing and not is_text(lov_options.name) then
            give back {ok: no, message: "listener name must be text"}
        end
        if lov_options.backlog is not nothing then
            if not is_whole_number(lov_options.backlog) then
                give back {ok: no, message: "listener backlog must be a non-negative integer"}
            end
            if lov_options.backlog < 0 then
                give back {ok: no, message: "listener backlog must be a non-negative integer"}
            end
        end
        if lov_options.max_connections is not nothing then
            if not is_whole_number(lov_options.max_connections) then
                give back {ok: no, message: "listener max_connections must be a non-negative integer"}
            end
            if lov_options.max_connections < 0 then
                give back {ok: no, message: "listener max_connections must be a non-negative integer"}
            end
        end
        give back {ok: yes, message: ""}
    end
    to bind_listener(bnd_server, bnd_port, bnd_options)
        if not is_record(bnd_server) then
            give back {ok: no, supported: no, blocked_by_core: no, server: bnd_server, listener: nothing, message: "server is not an object"}
        end
        if bnd_server.shutting_down is yes then
            give back {ok: no, supported: no, blocked_by_core: no, server: bnd_server, listener: nothing, message: "server is shutting down"}
        end
        if not is_whole_number(bnd_port) then
            give back {ok: no, supported: no, blocked_by_core: no, server: bnd_server, listener: nothing, message: "port must be an integer"}
        end
        if bnd_port < 0 or bnd_port > 65535 then
            give back {ok: no, supported: no, blocked_by_core: no, server: bnd_server, listener: nothing, message: "port must be between 0 and 65535"}
        end
        set bnd_valid to listener_options_valid(bnd_options)
        if bnd_valid.ok is no then
            give back {ok: no, supported: no, blocked_by_core: no, server: bnd_server, listener: nothing, message: bnd_valid.message}
        end
        if is_list(bnd_server.listeners) then
            for each bnd_existing in bnd_server.listeners
                if bnd_existing.port is bnd_port and bnd_existing.state is "listening" then
                    give back {ok: no, supported: no, blocked_by_core: no, server: bnd_server, listener: nothing, message: "port " + to_text(bnd_port) + " is already bound"}
                end
            end
        end
        set bnd_listener to new_listener(bnd_port, bnd_options)
        set bnd_id to bnd_server.next_listener
        if not is_whole_number(bnd_id) then
            set bnd_id to length(bnd_server.listeners) + 1
        else if bnd_id < 1 then
            set bnd_id to length(bnd_server.listeners) + 1
        end
        set bnd_listener.id to bnd_id
        set bnd_listener.bound_at to bnd_server.clock
        set bnd_server.listeners to push(bnd_server.listeners, bnd_listener)
        set bnd_server.next_listener to bnd_id + 1
        give back {ok: yes, supported: no, blocked_by_core: yes, server: bnd_server, listener: bnd_listener, message: "virtual listener registered; real TCP bind and accept are blocked by core (REDIS-001)"}
    end
    to close_listener(cll_server, cll_id)
        set cll_listener to listener_find(cll_server, cll_id)
        if cll_listener is nothing then
            give back {ok: no, server: cll_server, listener: nothing, message: "listener " + to_text(cll_id) + " is not registered"}
        end
        set cll_listener.state to "closed"
        set cll_listener.queue to []
        set cll_server to listener_replace(cll_server, cll_id, cll_listener)
        give back {ok: yes, server: cll_server, listener: cll_listener, message: ""}
    end
    to accept_connection(acc_server, acc_id, acc_peer, acc_listener_id)
        set acc_result to accept_client(acc_server, acc_id)
        if acc_result.ok is no then
            give back acc_result
        end
        set acc_client to acc_result.client
        if is_text(acc_peer) then
            set acc_client.peer to acc_peer
        end
        set acc_client.listener to acc_listener_id
        set acc_result.server to replace_client(acc_result.server, acc_client.id, acc_client)
        give back acc_result
    end
    to enqueue_connection(enq_server, enq_listener_id, enq_peer)
        if not is_record(enq_server) then
            give back {ok: no, server: enq_server, listener: nothing, entry: nothing, message: "server is not an object"}
        end
        set enq_listener to listener_find(enq_server, enq_listener_id)
        if enq_listener is nothing then
            give back {ok: no, server: enq_server, listener: nothing, entry: nothing, message: "listener " + to_text(enq_listener_id) + " is not registered"}
        end
        if enq_listener.state is not "listening" then
            set enq_listener.rejected to enq_listener.rejected + 1
            set enq_server to bump_stat(enq_server, "listener_rejects", 1)
            set enq_server to listener_replace(enq_server, enq_listener_id, enq_listener)
            give back {ok: no, server: enq_server, listener: enq_listener, entry: nothing, message: "listener is not accepting connections"}
        end
        if enq_server.shutting_down is yes then
            set enq_listener.rejected to enq_listener.rejected + 1
            set enq_server to bump_stat(enq_server, "listener_rejects", 1)
            set enq_server to listener_replace(enq_server, enq_listener_id, enq_listener)
            give back {ok: no, server: enq_server, listener: enq_listener, entry: nothing, message: "server is shutting down"}
        end
        if is_number(enq_listener.backlog) then
            if enq_listener.backlog > 0 then
                if length(enq_listener.queue) >= enq_listener.backlog then
                    set enq_listener.rejected to enq_listener.rejected + 1
                    set enq_server to bump_stat(enq_server, "listener_rejects", 1)
                    set enq_server to listener_replace(enq_server, enq_listener_id, enq_listener)
                    give back {ok: no, server: enq_server, listener: enq_listener, entry: nothing, message: "listener backlog is full"}
                end
            end
        end
        set enq_entry to {peer: arg_text(enq_peer), queued: enq_server.clock}
        set enq_listener.queue to push(enq_listener.queue, enq_entry)
        set enq_server to listener_replace(enq_server, enq_listener_id, enq_listener)
        give back {ok: yes, server: enq_server, listener: enq_listener, entry: enq_entry, message: ""}
    end
    to accept_pending(acp_server, acp_listener_id)
        if not is_record(acp_server) then
            give back {ok: no, server: acp_server, listener: nothing, accepted: [], errors: ["server is not an object"], message: "server is not an object"}
        end
        set acp_listener to listener_find(acp_server, acp_listener_id)
        if acp_listener is nothing then
            give back {ok: no, server: acp_server, listener: nothing, accepted: [], errors: ["listener is not registered"], message: "listener " + to_text(acp_listener_id) + " is not registered"}
        end
        if acp_server.shutting_down is yes then
            give back {ok: no, server: acp_server, listener: acp_listener, accepted: [], errors: ["server is shutting down"], message: "server is shutting down"}
        end
        if acp_listener.state is not "listening" then
            give back {ok: no, server: acp_server, listener: acp_listener, accepted: [], errors: ["listener is not listening"], message: "listener is not accepting connections"}
        end
        set acp_queue to acp_listener.queue
        set acp_accepted to []
        set acp_errors to []
        while length(acp_queue) > 0
            if acp_server.shutting_down is yes then
                set acp_errors to push(acp_errors, "server is shutting down")
                break
            end
            if is_number(acp_server.max_clients) then
                if acp_server.max_clients > 0 then
                    if length(acp_server.clients) >= acp_server.max_clients then
                        set acp_errors to push(acp_errors, "maximum number of clients reached")
                        break
                    end
                end
            end
            if is_number(acp_listener.max_connections) then
                if acp_listener.max_connections > 0 then
                    if listener_active_count(acp_server, acp_listener.id) >= acp_listener.max_connections then
                        set acp_errors to push(acp_errors, "listener connection limit reached")
                        break
                    end
                end
            end
            set acp_entry to acp_queue[0]
            set acp_queue to skip(acp_queue, 1)
            set acp_result to accept_connection(acp_server, nothing, acp_entry.peer, acp_listener.id)
            set acp_server to acp_result.server
            if acp_result.ok is no then
                set acp_errors to push(acp_errors, acp_result.message)
                break
            end
            set acp_listener.accepted to acp_listener.accepted + 1
            set acp_accepted to push(acp_accepted, acp_result.client.id)
            set acp_server to bump_stat(acp_server, "listener_accepts", 1)
        end
        set acp_listener.queue to acp_queue
        set acp_server to listener_replace(acp_server, acp_listener.id, acp_listener)
        set acp_message to ""
        if length(acp_errors) > 0 then
            set acp_message to join(acp_errors, "; ")
        end
        give back {ok: length(acp_errors) is 0, server: acp_server, listener: acp_listener, accepted: acp_accepted, errors: acp_errors, message: acp_message}
    end
    to readiness(rdn_server)
        set rdn_readers to []
        set rdn_writers to []
        set rdn_closing to []
        set rdn_listeners to []
        if not is_record(rdn_server) then
            give back {readers: rdn_readers, writers: rdn_writers, closing: rdn_closing, listeners: rdn_listeners}
        end
        if is_list(rdn_server.clients) then
            for each rdn_client in rdn_server.clients
                if rdn_client.closing is yes then
                    set rdn_closing to push(rdn_closing, rdn_client.id)
                    if is_text(rdn_client.output) then
                        if length(rdn_client.output) > 0 then
                            set rdn_writers to push(rdn_writers, rdn_client.id)
                        end
                    end
                else
                    if is_text(rdn_client.input) then
                        if length(rdn_client.input) > 0 then
                            set rdn_readers to push(rdn_readers, rdn_client.id)
                        end
                    end
                    if is_text(rdn_client.output) then
                        if length(rdn_client.output) > 0 then
                            set rdn_writers to push(rdn_writers, rdn_client.id)
                        end
                    end
                end
            end
        end
        if is_list(rdn_server.listeners) then
            for each rdn_listener in rdn_server.listeners
                if rdn_listener.state is "listening" and length(rdn_listener.queue) > 0 then
                    set rdn_listeners to push(rdn_listeners, rdn_listener.id)
                end
            end
        end
        give back {readers: rdn_readers, writers: rdn_writers, closing: rdn_closing, listeners: rdn_listeners}
    end
    to drain_client_budget(dcb_server, dcb_id, dcb_max)
        set dcb_client to client_find(dcb_server, dcb_id)
        if dcb_client is nothing then
            give back {ok: no, server: dcb_server, executed: 0, errors: ["client is not connected"], message: "client is not connected"}
        end
        set dcb_buffer to dcb_client.input
        set dcb_output to dcb_client.output
        set dcb_executed to 0
        set dcb_errors to []
        set dcb_closing to dcb_client.closing
        set dcb_limit to 0
        if is_whole_number(dcb_max) then
            if dcb_max > 0 then
                set dcb_limit to dcb_max
            end
        end
        while length(dcb_buffer) > 0 and dcb_closing is no
            if dcb_limit > 0 and dcb_executed >= dcb_limit then
                break
            end
            set dcb_parsed to parse_command(dcb_buffer)
            if dcb_parsed.need_more is yes then
                break
            end
            if dcb_parsed.ok is no then
                set dcb_output to dcb_output + encode_error("Protocol error: " + dcb_parsed.message)
                set dcb_errors to push(dcb_errors, "Protocol error: " + dcb_parsed.message)
                set dcb_server to bump_stat(dcb_server, "errors", 1)
                set dcb_buffer to ""
                break
            end
            set dcb_consumed to dcb_parsed.consumed
            if dcb_consumed <= 0 then
                break
            end
            set dcb_buffer to slice_safe(dcb_buffer, dcb_consumed, length(dcb_buffer) - dcb_consumed)
            if length(dcb_parsed.command) > 0 then
                set dcb_result to execute_command(dcb_server, dcb_id, dcb_parsed.command)
                set dcb_server to dcb_result.server
                if dcb_result.response is not "" then
                    set dcb_output to dcb_output + dcb_result.response
                end
                set dcb_executed to dcb_executed + 1
                set dcb_server to bump_stat(dcb_server, "commands", 1)
                if dcb_result.close is yes then
                    set dcb_closing to yes
                end
                set dcb_capped to cap_output_buffer(dcb_server, dcb_output)
                set dcb_server to dcb_capped.server
                set dcb_output to dcb_capped.output
                if dcb_capped.exceeded is yes then
                    set dcb_closing to yes
                    set dcb_errors to push(dcb_errors, "output buffer limit exceeded")
                    break
                end
            end
        end
        set dcb_final to client_find(dcb_server, dcb_id)
        if dcb_final is not nothing then
            set dcb_final.input to dcb_buffer
            set dcb_final.output to dcb_output
            set dcb_final.closing to dcb_closing
            set dcb_final.requests to dcb_final.requests + dcb_executed
            set dcb_server to replace_client(dcb_server, dcb_id, dcb_final)
        end
        give back {ok: yes, server: dcb_server, executed: dcb_executed, errors: dcb_errors, message: ""}
    end
    to take_output_chunk(toc_server, toc_id, toc_limit)
        set toc_client to client_find(toc_server, toc_id)
        if toc_client is nothing then
            give back {ok: no, server: toc_server, data: "", remaining: 0, closed: no, message: "client " + to_text(toc_id) + " is not connected"}
        end
        set toc_data to toc_client.output
        set toc_taken to toc_data
        set toc_limit_ok to no
        if is_whole_number(toc_limit) then
            if toc_limit >= 0 then
                set toc_limit_ok to yes
            end
        end
        if toc_limit_ok is yes then
            if byte_length(toc_data) > toc_limit then
                set toc_taken to take_text_bytes(toc_data, toc_limit)
                set toc_client.output to slice_safe(toc_data, length(toc_taken), length(toc_data) - length(toc_taken))
                if toc_taken is not "" then
                    set toc_server to bump_stat(toc_server, "partial_writes", 1)
                end
            else
                set toc_client.output to ""
            end
        else
            set toc_client.output to ""
        end
        if toc_taken is not "" then
            set toc_server to bump_stat(toc_server, "bytes_out", byte_length(toc_taken))
            set toc_server to bump_stat(toc_server, "writes", 1)
            set toc_client.bytes_out to toc_client.bytes_out + byte_length(toc_taken)
        end
        if toc_client.closing is yes and toc_client.output is "" then
            set toc_closed to close_client(toc_server, toc_id)
            give back {ok: yes, server: toc_closed.server, data: toc_taken, remaining: 0, closed: yes, message: ""}
        end
        set toc_server to replace_client(toc_server, toc_id, toc_client)
        give back {ok: yes, server: toc_server, data: toc_taken, remaining: byte_length(toc_client.output), closed: no, message: ""}
    end
    to service_once(svo_server, svo_options)
        if not is_record(svo_server) then
            give back {ok: no, server: svo_server, accepted: [], transcript: [], errors: ["server is not an object"], executed: 0, busy: no, message: "server is not an object"}
        end
        set svo_max_commands to 64
        set svo_max_write to 65536
        if is_record(svo_options) then
            if is_whole_number(svo_options.max_commands) then
                if svo_options.max_commands > 0 then
                    set svo_max_commands to svo_options.max_commands
                end
            end
            if is_whole_number(svo_options.max_write_bytes) then
                if svo_options.max_write_bytes >= 0 then
                    set svo_max_write to svo_options.max_write_bytes
                end
            end
            if svo_options.now is not nothing then
                if not is_whole_number(svo_options.now) or svo_options.now < 0 or svo_options.now > 9007199254740991 then
                    give back {ok: no, server: svo_server, accepted: [], transcript: [], errors: ["event clock must be a non-negative whole number"], executed: 0, busy: no, message: "event clock must be a non-negative whole number"}
                end
                set svo_server.clock to svo_options.now
            end
        end
        set svo_server_state to svo_server
        set svo_accepted to []
        set svo_transcript to []
        set svo_errors to []
        set svo_executed to 0
        set svo_ready_before to readiness(svo_server_state)
        for each svo_listener_id in svo_ready_before.listeners
            set svo_ap to accept_pending(svo_server_state, svo_listener_id)
            set svo_server_state to svo_ap.server
            for each svo_client_id in svo_ap.accepted
                set svo_accepted to push(svo_accepted, svo_client_id)
            end
            for each svo_problem in svo_ap.errors
                set svo_errors to push(svo_errors, svo_problem)
            end
        end
        set svo_readers to readiness(svo_server_state).readers
        for each svo_reader_id in svo_readers
            if client_find(svo_server_state, svo_reader_id) is not nothing then
                set svo_drained to drain_client_budget(svo_server_state, svo_reader_id, svo_max_commands)
                set svo_server_state to svo_drained.server
                set svo_executed to svo_executed + svo_drained.executed
                set svo_server_state to bump_stat(svo_server_state, "reads", 1)
                for each svo_problem in svo_drained.errors
                    set svo_errors to push(svo_errors, svo_problem)
                end
                set svo_limited to enforce_output_limit(svo_server_state, svo_reader_id)
                set svo_server_state to svo_limited.server
                if svo_limited.exceeded is yes then
                    set svo_errors to push(svo_errors, "output buffer limit exceeded")
                end
            end
        end
        set svo_writers to readiness(svo_server_state).writers
        for each svo_writer_id in svo_writers
            set svo_chunk to take_output_chunk(svo_server_state, svo_writer_id, svo_max_write)
            set svo_server_state to svo_chunk.server
            if svo_chunk.data is not "" then
                set svo_transcript to push(svo_transcript, {client: svo_writer_id, data: svo_chunk.data})
            end
        end
        set svo_closing to readiness(svo_server_state).closing
        for each svo_closing_id in svo_closing
            set svo_closing_client to client_find(svo_server_state, svo_closing_id)
            if svo_closing_client is not nothing then
                if svo_closing_client.output is "" then
                    set svo_closed to close_client(svo_server_state, svo_closing_id)
                    set svo_server_state to svo_closed.server
                end
            end
        end
        set svo_server_state to bump_stat(svo_server_state, "rounds", 1)
        set svo_after to readiness(svo_server_state)
        set svo_busy to no
        if length(svo_after.readers) > 0 or length(svo_after.writers) > 0 or length(svo_after.listeners) > 0 then
            set svo_busy to yes
        end
        set svo_message to ""
        if length(svo_errors) > 0 then
            set svo_message to join(svo_errors, "; ")
        end
        give back {ok: length(svo_errors) is 0, server: svo_server_state, accepted: svo_accepted, transcript: svo_transcript, errors: svo_errors, executed: svo_executed, busy: svo_busy, message: svo_message}
    end
    to run_loop(rlp_server, rlp_options)
        set rlp_max_rounds to 100
        if is_record(rlp_options) then
            if is_whole_number(rlp_options.max_rounds) then
                if rlp_options.max_rounds > 0 then
                    set rlp_max_rounds to rlp_options.max_rounds
                end
            end
        end
        set rlp_state to rlp_server
        set rlp_rounds to 0
        set rlp_accepted to []
        set rlp_transcript to []
        set rlp_errors to []
        while rlp_rounds < rlp_max_rounds
            set rlp_step to service_once(rlp_state, rlp_options)
            set rlp_state to rlp_step.server
            set rlp_rounds to rlp_rounds + 1
            for each rlp_client_id in rlp_step.accepted
                set rlp_accepted to push(rlp_accepted, rlp_client_id)
            end
            for each rlp_chunk in rlp_step.transcript
                set rlp_transcript to push(rlp_transcript, rlp_chunk)
            end
            for each rlp_problem in rlp_step.errors
                set rlp_errors to push(rlp_errors, rlp_problem)
            end
            if rlp_step.busy is no then
                break
            end
            if length(rlp_step.accepted) is 0 and length(rlp_step.transcript) is 0 and rlp_step.executed is 0 then
                break
            end
        end
        set rlp_after to readiness(rlp_state)
        set rlp_busy to no
        if length(rlp_after.readers) > 0 or length(rlp_after.writers) > 0 or length(rlp_after.listeners) > 0 then
            set rlp_busy to yes
        end
        set rlp_truncated to no
        if rlp_busy is yes and rlp_rounds >= rlp_max_rounds then
            set rlp_truncated to yes
            set rlp_errors to push(rlp_errors, "max_rounds exhausted with pending work")
        end
        set rlp_message to ""
        if length(rlp_errors) > 0 then
            set rlp_message to join(rlp_errors, "; ")
        end
        give back {ok: length(rlp_errors) is 0, server: rlp_state, rounds: rlp_rounds, accepted: rlp_accepted, transcript: rlp_transcript, errors: rlp_errors, busy: rlp_busy, truncated: rlp_truncated, message: rlp_message}
    end
    to listener_supported(lsu_marker)
        give back {ok: yes, supported: no, message: "Redblue v0.8.0 exposes no TCP bind, listen, or accept API"}
    end
    to listen(lst_port)
        give back {ok: no, supported: no, blocked_by_core: yes, listener: nothing, port: lst_port, message: "TCP listener API is unavailable in Redblue v0.8.0; drive the event loop with accept/data/close events recorded as REDIS-001"}
    end
    to usage(usg_marker)
        set usg_lines to [SERVER_NAME + " - RESP2 key-value server with a deterministic multi-client event loop", "", "Usage:", "  rb run src/rb-redis.rbl --events FILE [--save FILE]", "  rb run src/rb-redis.rbl --command TEXT [--save FILE]", "  rb run src/rb-redis.rbl --command-file FILE [--save FILE]", "  rb run src/rb-redis.rbl --listen PORT", "  rb run src/rb-redis.rbl --print-config", "  rb run src/rb-redis.rbl --verify-aof FILE", "  rb run src/rb-redis.rbl --repair-aof FILE", "  rb run src/rb-redis.rbl --verify-snapshot FILE", "  rb run src/rb-redis.rbl --version", "  rb run src/rb-redis.rbl --help", "", "Modes:", "  --events FILE    run a JSON list of accept/data/close events", "  --command TEXT   run one command for client 1 and print the RESP reply", "  --command-file FILE  run every command in FILE for client 1 and print the RESP replies", "  --listen PORT    report the core TCP listener limitation", "  --print-config   print effective limits and persistence paths", "  --verify-aof FILE     validate every frame in an append-only file", "  --repair-aof FILE     keep the valid prefix and save the original as FILE.bak", "  --verify-snapshot FILE validate a snapshot checksum and payload", "  --version        print the server name and version", "  --help           show this help", "", "Persistence and limits (may appear before the mode or after its arguments):", "  --load FILE      load a checksummed snapshot before running", "  --snapshot FILE  alias for --load", "  --save FILE      save a checksummed snapshot after running", "  --aof FILE       replay FILE first, then append command mode writes to it", "  --appendonly YN  yes enables automatic AOF logging of accepted writes (needs --aof)", "  --max-input N    set the per-client input buffer limit", "  --max-output N   set the per-client output buffer limit", "  --max-clients N  set the connection admission limit", "  --idle-timeout N reap clients idle for N logical clock units", "  --now N          set the initial logical clock", "", "Events are objects such as {\"kind\":\"accept\",\"client\":1},", "{\"kind\":\"data\",\"client\":1,\"data\":\"PING\\r\\n\"}, and", "{\"kind\":\"close\",\"client\":1}. See README.md for the wire format."]
        give back join(usg_lines, "\n")
    end
    to read_file_text(rft_path)
        set rft_text to ""
        try
            set rft_text to files.read(rft_path)
        catch error of Error rft_problem
            give back {ok: no, text: "", message: rft_problem.message}
        end
        give back {ok: yes, text: rft_text, message: ""}
    end
    to cli_option_kind(cok_argument)
        if not is_text(cok_argument) then
            give back ""
        end
        if cok_argument is "--load" or cok_argument is "--snapshot" then
            give back "load"
        end
        if cok_argument is "--save" then
            give back "save"
        end
        if cok_argument is "--aof" then
            give back "aof"
        end
        if cok_argument is "--appendonly" or cok_argument is "--aof-auto" then
            give back "appendonly"
        end
        if cok_argument is "--max-input" then
            give back "max_input"
        end
        if cok_argument is "--max-output" then
            give back "max_output"
        end
        if cok_argument is "--max-clients" then
            give back "max_clients"
        end
        if cok_argument is "--idle-timeout" then
            give back "idle_timeout"
        end
        if cok_argument is "--max-value-size" then
            give back "max_value_size"
        end
        if cok_argument is "--requirepass" or cok_argument is "--auth-password" then
            give back "requirepass"
        end
        if cok_argument is "--snapshot-key" then
            give back "snapshot_key"
        end
        if cok_argument is "--now" then
            give back "now"
        end
        give back ""
    end
    to cli_option_apply(coa_state, coa_kind, coa_value)
        if coa_kind is "load" then
            if path_is_safe(coa_value) is no then
                give back {ok: no, state: coa_state, message: "--load requires a safe relative path"}
            end
            set coa_state.load_path to coa_value
            give back {ok: yes, state: coa_state, message: ""}
        end
        if coa_kind is "save" then
            if path_is_safe(coa_value) is no then
                give back {ok: no, state: coa_state, message: "--save requires a safe relative path"}
            end
            set coa_state.save_path to coa_value
            give back {ok: yes, state: coa_state, message: ""}
        end
        if coa_kind is "aof" then
            if path_is_safe(coa_value) is no then
                give back {ok: no, state: coa_state, message: "--aof requires a safe relative path"}
            end
            set coa_state.aof_path to coa_value
            give back {ok: yes, state: coa_state, message: ""}
        end
        if coa_kind is "appendonly" then
            set coa_flag to config_bool(coa_value)
            if coa_flag is nothing then
                give back {ok: no, state: coa_state, message: "--appendonly needs yes or no"}
            end
            set coa_state.appendonly to coa_flag
            give back {ok: yes, state: coa_state, message: ""}
        end
        if coa_kind is "requirepass" then
            if not is_text(coa_value) then
                give back {ok: no, state: coa_state, message: "--requirepass needs text"}
            end
            if trim(coa_value) is "" then
                give back {ok: no, state: coa_state, message: "--requirepass must not be empty or whitespace-only"}
            end
            set coa_options to coa_state.options
            set coa_options.requirepass to coa_value
            set coa_state.options to coa_options
            give back {ok: yes, state: coa_state, message: ""}
        end
        if coa_kind is "snapshot_key" then
            if not is_text(coa_value) then
                give back {ok: no, state: coa_state, message: "--snapshot-key needs text"}
            end
            if trim(coa_value) is "" then
                give back {ok: no, state: coa_state, message: "--snapshot-key must not be empty or whitespace-only"}
            end
            set coa_options to coa_state.options
            set coa_options.snapshot_key to coa_value
            set coa_state.options to coa_options
            give back {ok: yes, state: coa_state, message: ""}
        end
        set coa_number to parse_int(coa_value)
        if coa_number is nothing then
            give back {ok: no, state: coa_state, message: "--" + coa_kind + " needs a non-negative integer"}
        end
        if coa_number < 0 then
            give back {ok: no, state: coa_state, message: "--" + coa_kind + " needs a non-negative integer"}
        end
        if coa_kind is "now" then
            set coa_state.now to coa_number
            give back {ok: yes, state: coa_state, message: ""}
        end
        set coa_options to coa_state.options
        if coa_kind is "max_input" then
            set coa_options.max_input to coa_number
        else if coa_kind is "max_output" then
            set coa_options.max_output to coa_number
        else if coa_kind is "max_clients" then
            set coa_options.max_clients to coa_number
        else if coa_kind is "idle_timeout" then
            set coa_options.idle_timeout to coa_number
        else if coa_kind is "max_value_size" then
            set coa_options.max_value_size to coa_number
        end
        set coa_state.options to coa_options
        give back {ok: yes, state: coa_state, message: ""}
    end
    to cli_consume_options(cco_arguments, cco_index, cco_state)
        set cco_i to cco_index
        while cco_i < length(cco_arguments)
            set cco_kind to cli_option_kind(cco_arguments[cco_i])
            if cco_kind is "" then
                break
            end
            if cco_i + 1 >= length(cco_arguments) then
                give back {ok: no, index: cco_i, state: cco_state, message: cco_arguments[cco_i] + " needs a value"}
            end
            set cco_applied to cli_option_apply(cco_state, cco_kind, cco_arguments[cco_i + 1])
            if cco_applied.ok is no then
                give back {ok: no, index: cco_i, state: cco_state, message: cco_applied.message}
            end
            set cco_state to cco_applied.state
            set cco_i to cco_i + 2
        end
        give back {ok: yes, index: cco_i, state: cco_state, message: ""}
    end
    to cli_build_server(clb_state)
        set clb_server to new_server(0)
        set clb_configured to configure_server(clb_server, clb_state.options)
        if clb_configured.ok is no then
            give back {ok: no, server: clb_server, message: clb_configured.message}
        end
        set clb_server to clb_configured.server
        if clb_state.now is not nothing then
            set clb_server.clock to clb_state.now
        end
        if clb_state.load_path is not nothing then
            set clb_loaded to load_snapshot(clb_server, clb_state.load_path)
            if clb_loaded.ok is no then
                give back {ok: no, server: clb_server, message: "cannot load snapshot: " + clb_loaded.message}
            end
            set clb_server to clb_loaded.server
        end
        if clb_state.aof_path is not nothing then
            set clb_replayed to aof_replay(clb_server, clb_state.aof_path)
            if clb_replayed.ok is no then
                give back {ok: no, server: clb_server, message: "cannot replay append-only file: " + clb_replayed.message}
            end
            set clb_server to clb_replayed.server
        end
        if clb_state.appendonly is yes and clb_state.aof_path is nothing then
            give back {ok: no, server: clb_server, message: "--appendonly requires --aof FILE"}
        end
        if clb_state.aof_path is not nothing then
            set clb_server.aof_path to clb_state.aof_path
            set clb_server.aof_bytes_path to nothing
            set clb_server.aof_bytes to 0
            if clb_state.appendonly is not no then
                set clb_server.aof_auto to yes
            end
        end
        give back {ok: yes, server: clb_server, message: ""}
    end
    to cli_config_text(cct_server)
        set cct_lines to []
        for each cct_entry in config_entries(cct_server, "*")
            set cct_lines to push(cct_lines, cct_entry.name + "=" + cct_entry.value)
        end
        give back join(cct_lines, "\n")
    end
    to aof_commands_from_chunk_mode(acf_chunk, acf_mode)
        // Fail closed on malformed or truncated streams: strict mode refuses
        // to execute a partial prefix, while explicit repair mode reports the
        // prefix together with an error marker and the truncation offset.
        set acf_mode_name to "strict"
        if is_text(acf_mode) and lowercase(acf_mode) is "repair" then
            set acf_mode_name to "repair"
        end
        if not is_list(acf_chunk) or length(acf_chunk) is 0 then
            give back {ok: yes, commands: [], consumed: 0, complete: yes, truncated: no, message: ""}
        end
        if length(acf_chunk) > 1 then
            give back {ok: yes, commands: [acf_chunk], consumed: length(acf_chunk), complete: yes, truncated: no, message: ""}
        end
        set acf_commands to []
        set acf_source to arg_text(acf_chunk[0])
        set acf_source_len to length(acf_source)
        set acf_text to acf_source + "\n"
        set acf_buffer to acf_text
        set acf_offset to 0
        set acf_partial to no
        set acf_problem to ""
        while length(acf_buffer) > 0
            set acf_parsed to parse_command(acf_buffer)
            if acf_parsed.ok is no or acf_parsed.need_more is yes then
                set acf_partial to yes
                if acf_parsed.message is nothing or acf_parsed.message is "" then
                    set acf_problem to "truncated or incomplete command stream"
                else
                    set acf_problem to acf_parsed.message
                end
                break
            end
            if acf_parsed.consumed <= 0 then
                set acf_partial to yes
                set acf_problem to "command parser made no progress"
                break
            end
            set acf_buffer to slice_safe(acf_buffer, acf_parsed.consumed, length(acf_buffer) - acf_parsed.consumed)
            set acf_offset to acf_offset + acf_parsed.consumed
            if length(acf_parsed.command) > 0 then
                set acf_commands to push(acf_commands, acf_parsed.command)
            end
        end
        if acf_offset > acf_source_len then
            set acf_offset to acf_source_len
        end
        if acf_partial is no then
            give back {ok: yes, commands: acf_commands, consumed: acf_offset, complete: yes, truncated: no, message: ""}
        end
        if acf_mode_name is "repair" then
            give back {ok: yes, commands: acf_commands, consumed: acf_offset, complete: no, truncated: yes, message: "truncated command stream at offset " + to_text(acf_offset) + ": " + acf_problem}
        end
        give back {ok: no, commands: [], consumed: acf_offset, complete: no, truncated: yes, message: "malformed command stream at offset " + to_text(acf_offset) + ": " + acf_problem}
    end
    to aof_commands_from_chunk(acf_chunk)
        give back aof_commands_from_chunk_mode(acf_chunk, "strict")
    end
    to aof_commands_from_chunk_repair(acf_chunk)
        give back aof_commands_from_chunk_mode(acf_chunk, "repair")
    end
    to run_command(rmc_arguments)
        if not is_list(rmc_arguments) then
            give back {ok: no, output: "", message: "arguments must be a list", server: nothing, transcript: []}
        end
        if length(rmc_arguments) is 0 then
            give back {ok: yes, output: usage(0), message: "", server: nothing, transcript: []}
        end
        set rmc_first_raw to rmc_arguments[0]
        if rmc_first_raw is "help" or rmc_first_raw is "--help" or rmc_first_raw is "-h" then
            give back {ok: yes, output: usage(0), message: "", server: nothing, transcript: []}
        end
        if rmc_first_raw is "version" or rmc_first_raw is "--version" or rmc_first_raw is "-v" then
            give back {ok: yes, output: SERVER_NAME + " " + SERVER_VERSION, message: "", server: nothing, transcript: []}
        end
        set rmc_state to {options: {max_input: nothing, max_output: nothing, max_clients: nothing, idle_timeout: nothing, max_value_size: nothing, requirepass: nothing, snapshot_key: nothing}, load_path: nothing, save_path: nothing, aof_path: nothing, appendonly: nothing, now: nothing}
        set rmc_prefix to cli_consume_options(rmc_arguments, 0, rmc_state)
        if rmc_prefix.ok is no then
            give back {ok: no, output: "", message: rmc_prefix.message, server: nothing, transcript: []}
        end
        set rmc_state to rmc_prefix.state
        set rmc_i to rmc_prefix.index
        if rmc_i >= length(rmc_arguments) then
            give back {ok: no, output: "", message: "missing mode: use --command, --events, or --listen", server: nothing, transcript: []}
        end
        set rmc_first to rmc_arguments[rmc_i]
        if rmc_first is "help" or rmc_first is "--help" or rmc_first is "-h" then
            give back {ok: yes, output: usage(0), message: "", server: nothing, transcript: []}
        end
        if rmc_first is "version" or rmc_first is "--version" or rmc_first is "-v" then
            give back {ok: yes, output: SERVER_NAME + " " + SERVER_VERSION, message: "", server: nothing, transcript: []}
        end
        if rmc_first is "--print-config" or rmc_first is "print-config" then
            set rpc_server to new_server(0)
            set rpc_configured to configure_server(rpc_server, rmc_state.options)
            if rpc_configured.ok is no then
                give back {ok: no, output: "", message: rpc_configured.message, server: rmc_state, transcript: []}
            end
            set rpc_server to rpc_configured.server
            if rmc_state.now is not nothing then
                set rpc_server.clock to rmc_state.now
            end
            if rmc_state.aof_path is not nothing then
                set rpc_server.aof_path to rmc_state.aof_path
                set rpc_server.aof_bytes_path to nothing
                set rpc_server.aof_bytes to 0
                if rmc_state.appendonly is not no then
                    set rpc_server.aof_auto to yes
                end
            end
            give back {ok: yes, output: cli_config_text(rpc_server), message: "", server: rpc_server, transcript: []}
        end
        if rmc_first is "--verify-aof" or rmc_first is "verify-aof" then
            if rmc_i + 1 >= length(rmc_arguments) then
                give back {ok: no, output: "", message: rmc_first + " needs a file", server: nothing, transcript: []}
            end
            set rva_result to aof_verify(rmc_arguments[rmc_i + 1])
            set rva_output to "path=" + to_text(rva_result.path) + " frames=" + to_text(rva_result.frames) + " bytes=" + to_text(rva_result.bytes) + " valid_bytes=" + to_text(rva_result.valid_bytes) + " truncated=" + to_text(rva_result.truncated) + " invalid=" + to_text(rva_result.invalid)
            if rva_result.message is not "" then
                set rva_output to rva_output + " message=" + rva_result.message
            end
            give back {ok: rva_result.ok, output: rva_output, message: rva_result.message, server: nothing, transcript: [], verification: rva_result}
        end
        if rmc_first is "--repair-aof" or rmc_first is "repair-aof" then
            if rmc_i + 1 >= length(rmc_arguments) then
                give back {ok: no, output: "", message: rmc_first + " needs a file", server: nothing, transcript: []}
            end
            set rpa_result to aof_repair(rmc_arguments[rmc_i + 1])
            set rpa_output to "path=" + to_text(rpa_result.path) + " repaired=" + to_text(rpa_result.repaired) + " frames=" + to_text(rpa_result.frames) + " bytes=" + to_text(rpa_result.bytes) + " dropped=" + to_text(rpa_result.dropped)
            if rpa_result.backup is not "" then
                set rpa_output to rpa_output + " backup=" + rpa_result.backup
            end
            if rpa_result.message is not "" then
                set rpa_output to rpa_output + " message=" + rpa_result.message
            end
            give back {ok: rpa_result.ok, output: rpa_output, message: rpa_result.message, server: nothing, transcript: [], repair: rpa_result}
        end
        if rmc_first is "--verify-snapshot" or rmc_first is "verify-snapshot" then
            if rmc_i + 1 >= length(rmc_arguments) then
                give back {ok: no, output: "", message: rmc_first + " needs a file", server: nothing, transcript: []}
            end
            set rvs_key to nothing
            if is_text(rmc_state.options.snapshot_key) then
                if trim(rmc_state.options.snapshot_key) is not "" then
                    set rvs_key to rmc_state.options.snapshot_key
                end
            end
            set rvs_result to snapshot_verify_keyed(rmc_arguments[rmc_i + 1], rvs_key)
            set rvs_output to "path=" + to_text(rvs_result.path) + " entries=" + to_text(rvs_result.entries) + " clock=" + to_text(rvs_result.clock) + " duplicates=" + to_text(rvs_result.duplicates) + " skipped=" + to_text(rvs_result.skipped)
            if rvs_result.message is not "" then
                set rvs_output to rvs_output + " message=" + rvs_result.message
            end
            give back {ok: rvs_result.ok, output: rvs_output, message: rvs_result.message, server: nothing, transcript: [], verification: rvs_result}
        end
        if rmc_first is "--command-file" or rmc_first is "command-file" then
            if rmc_i + 1 >= length(rmc_arguments) then
                give back {ok: no, output: "", message: rmc_first + " needs a file", server: nothing, transcript: []}
            end
            set rcf_path to rmc_arguments[rmc_i + 1]
            set rcf_trailing to cli_consume_options(rmc_arguments, rmc_i + 2, rmc_state)
            if rcf_trailing.ok is no then
                give back {ok: no, output: "", message: rcf_trailing.message, server: nothing, transcript: []}
            end
            set rmc_state to rcf_trailing.state
            if rcf_trailing.index < length(rmc_arguments) then
                give back {ok: no, output: "", message: "unexpected argument: " + rmc_arguments[rcf_trailing.index], server: nothing, transcript: []}
            end
            set rcf_probe to path_exists_safe(rcf_path)
            if rcf_probe.ok is no then
                give back {ok: no, output: "", message: "cannot probe command file: " + rcf_probe.message, server: nothing, transcript: []}
            end
            if rcf_probe.exists is no then
                give back {ok: no, output: "", message: "command file not found: " + rcf_path, server: nothing, transcript: []}
            end
            set rcf_read to read_file_text(rcf_path)
            if rcf_read.ok is no then
                give back {ok: no, output: "", message: "cannot read " + rcf_path + ": " + rcf_read.message, server: nothing, transcript: []}
            end
            set rcf_payload to rcf_read.text
            if ends_with(rcf_payload, "\n") is no then
                set rcf_payload to rcf_payload + "\n"
            end
            set rcf_built to cli_build_server(rmc_state)
            if rcf_built.ok is no then
                give back {ok: no, output: "", message: rcf_built.message, server: rcf_built.server, transcript: []}
            end
            set rcf_server to rcf_built.server
            set rcf_accepted to accept_client(rcf_server, 1)
            if rcf_accepted.ok is no then
                give back {ok: no, output: "", message: rcf_accepted.message, server: rcf_accepted.server, transcript: []}
            end
            set rcf_server to rcf_accepted.server
            set rcf_aof_before to rcf_server.stats.aof_appends
            set rcf_ran to execute_text(rcf_server, 1, rcf_payload)
            set rcf_aof_written to rcf_ran.server.stats.aof_appends - rcf_aof_before
            if rcf_ran.ok is yes and rmc_state.save_path is not nothing then
                set rcf_saved to save_snapshot(rcf_ran.server, rmc_state.save_path)
                if rcf_saved.ok is no then
                    give back {ok: no, output: rcf_ran.response, message: rcf_saved.message, server: rcf_saved.server, transcript: []}
                end
                set rcf_ran.server to rcf_saved.server
            end
            give back {ok: rcf_ran.ok, output: rcf_ran.response, message: rcf_ran.message, server: rcf_ran.server, transcript: [], aof_appended: rcf_aof_written}
        end
        if rmc_first is "--listen" or rmc_first is "listen" then
            if rmc_i + 1 >= length(rmc_arguments) then
                give back {ok: no, output: "", message: "--listen needs a port", server: nothing, transcript: []}
            end
            set rmc_port to parse_int(rmc_arguments[rmc_i + 1])
            if rmc_port is nothing then
                give back {ok: no, output: "", message: "invalid port: " + rmc_arguments[rmc_i + 1], server: nothing, transcript: []}
            end
            if rmc_port < 0 or rmc_port > 65535 then
                give back {ok: no, output: "", message: "port must be between 0 and 65535", server: nothing, transcript: []}
            end
            set rmc_listen to listen(rmc_port)
            give back {ok: no, output: "", message: rmc_listen.message, server: nothing, transcript: [], blocked_by_core: yes}
        end
        if rmc_first is "--command" or rmc_first is "command" then
            set rmc_chunks to []
            set rmc_current to []
            set rmc_j to rmc_i + 1
            while rmc_j < length(rmc_arguments)
                set rmc_argument to rmc_arguments[rmc_j]
                set rmc_kind to cli_option_kind(rmc_argument)
                if rmc_argument is "--command" then
                    if length(rmc_current) > 0 then
                        set rmc_chunks to push(rmc_chunks, rmc_current)
                    end
                    set rmc_current to []
                    set rmc_j to rmc_j + 1
                else if rmc_kind is not "" then
                    if rmc_j + 1 >= length(rmc_arguments) then
                        give back {ok: no, output: "", message: rmc_argument + " needs a value", server: nothing, transcript: []}
                    end
                    set rmc_applied to cli_option_apply(rmc_state, rmc_kind, rmc_arguments[rmc_j + 1])
                    if rmc_applied.ok is no then
                        give back {ok: no, output: "", message: rmc_applied.message, server: nothing, transcript: []}
                    end
                    set rmc_state to rmc_applied.state
                    set rmc_j to rmc_j + 2
                else
                    set rmc_current to push(rmc_current, rmc_argument)
                    set rmc_j to rmc_j + 1
                end
            end
            if length(rmc_current) > 0 then
                set rmc_chunks to push(rmc_chunks, rmc_current)
            end
            if length(rmc_chunks) is 0 then
                give back {ok: no, output: "", message: "--command needs command text", server: nothing, transcript: []}
            end
            set rmc_built to cli_build_server(rmc_state)
            if rmc_built.ok is no then
                give back {ok: no, output: "", message: rmc_built.message, server: rmc_built.server, transcript: []}
            end
            set rmc_server to rmc_built.server
            set rmc_accepted to accept_client(rmc_server, 1)
            if rmc_accepted.ok is no then
                give back {ok: no, output: "", message: rmc_accepted.message, server: rmc_accepted.server, transcript: []}
            end
            set rmc_server to rmc_accepted.server
            set rmc_payload to ""
            for each rmc_chunk in rmc_chunks
                if length(rmc_chunk) is 1 then
                    set rmc_payload to rmc_payload + arg_text(rmc_chunk[0]) + "\n"
                else
                    set rmc_payload to rmc_payload + encode_command(rmc_chunk)
                end
            end
            set rmc_aof_before to rmc_server.stats.aof_appends
            set rmc_ran to execute_text(rmc_server, 1, rmc_payload)
            set rmc_aof_written to rmc_ran.server.stats.aof_appends - rmc_aof_before
            if rmc_ran.ok is yes and rmc_state.save_path is not nothing then
                set rmc_saved to save_snapshot(rmc_ran.server, rmc_state.save_path)
                if rmc_saved.ok is no then
                    give back {ok: no, output: rmc_ran.response, message: rmc_saved.message, server: rmc_saved.server, transcript: []}
                end
                set rmc_ran.server to rmc_saved.server
            end
            give back {ok: rmc_ran.ok, output: rmc_ran.response, message: rmc_ran.message, server: rmc_ran.server, transcript: [], aof_appended: rmc_aof_written}
        end
        if rmc_first is "--events" or rmc_first is "events" or rmc_first is "--script" or rmc_first is "script" then
            if rmc_i + 1 >= length(rmc_arguments) then
                give back {ok: no, output: "", message: rmc_first + " needs a file", server: nothing, transcript: []}
            end
            set rmc_path to rmc_arguments[rmc_i + 1]
            set rmc_trailing to cli_consume_options(rmc_arguments, rmc_i + 2, rmc_state)
            if rmc_trailing.ok is no then
                give back {ok: no, output: "", message: rmc_trailing.message, server: nothing, transcript: []}
            end
            set rmc_state to rmc_trailing.state
            if rmc_trailing.index < length(rmc_arguments) then
                give back {ok: no, output: "", message: "unexpected argument: " + rmc_arguments[rmc_trailing.index], server: nothing, transcript: []}
            end
            set rmc_probe to path_exists_safe(rmc_path)
            if rmc_probe.ok is no then
                give back {ok: no, output: "", message: "cannot probe event file: " + rmc_probe.message, server: nothing, transcript: []}
            end
            if rmc_probe.exists is no then
                give back {ok: no, output: "", message: "event file not found: " + rmc_path, server: nothing, transcript: []}
            end
            set rmc_read to read_file_text(rmc_path)
            if rmc_read.ok is no then
                give back {ok: no, output: "", message: "cannot read " + rmc_path + ": " + rmc_read.message, server: nothing, transcript: []}
            end
            set rmc_events to nothing
            try
                set rmc_events to json.parse(rmc_read.text)
            catch error of Error rmc_problem
                give back {ok: no, output: "", message: "invalid event JSON: " + rmc_problem.message, server: nothing, transcript: []}
            end
            if not is_list(rmc_events) then
                give back {ok: no, output: "", message: "event file must contain a JSON list", server: nothing, transcript: []}
            end
            set rmc_built to cli_build_server(rmc_state)
            if rmc_built.ok is no then
                give back {ok: no, output: "", message: rmc_built.message, server: rmc_built.server, transcript: []}
            end
            set rmc_run to run_events(rmc_built.server, rmc_events)
            set rmc_output to ""
            for each rmc_chunk in rmc_run.transcript
                set rmc_output to rmc_output + rmc_chunk.data
            end
            set rmc_run_server to rmc_run.server
            set rmc_aof_written to rmc_run.server.stats.aof_appends - rmc_built.server.stats.aof_appends
            if rmc_state.save_path is not nothing then
                set rmc_saved to save_snapshot(rmc_run_server, rmc_state.save_path)
                if rmc_saved.ok is no then
                    give back {ok: no, output: rmc_output, message: rmc_saved.message, server: rmc_saved.server, transcript: rmc_run.transcript, errors: rmc_run.errors}
                end
                set rmc_run_server to rmc_saved.server
            end
            give back {ok: rmc_run.ok, output: rmc_output, message: rmc_run.message, server: rmc_run_server, transcript: rmc_run.transcript, errors: rmc_run.errors, aof_appended: rmc_aof_written}
        end
        give back {ok: no, output: "", message: "unknown option: " + rmc_first + ". Try --help.", server: nothing, transcript: []}
    end
    to main(mnr_arguments)
        set mnr_result to run_command(mnr_arguments)
        if mnr_result.output is not "" then
            say mnr_result.output
        end
        if mnr_result.ok is no then
            set mnr_message to "Error: " + mnr_result.message
            if mnr_result.message is "" then
                set mnr_message to "Error: command failed"
            end
            console.error(mnr_message)
        end
    end
    export all
end
