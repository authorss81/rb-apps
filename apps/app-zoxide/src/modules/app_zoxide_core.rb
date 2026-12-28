// app-zoxide core: a frecency-ranked directory jumper. It stores directory
// visits in a checksummed database, ranks matches by frequency and recency,
// resolves partial queries, provides a line-oriented interactive picker, and
// generates bash/zsh/fish hooks. Legacy zoxide "path|rank|timestamp" files are
// migrated automatically; corrupt files are quarantined and rebuilt.
module AppZoxide
    constant APP_NAME to "app-zoxide"
    constant APP_VERSION to "0.1.0"
    constant DB_FORMAT to "app-zoxide-db"
    constant DB_VERSION to 1
    constant DEFAULT_DB to ".zoxide.db"
    constant BACKUP_SUFFIX to ".bak"
    constant CORRUPT_SUFFIX to ".corrupt."
    constant MAX_DB_BYTES to 16777216
    constant MAX_ENTRIES to 100000
    constant MAX_RANK to 1000000000000
    constant MAX_SEARCH_RESULTS to 100000
    constant HOUR_SECONDS to 3600
    constant DEFAULT_SCORE_INCREMENT to 1
    constant DEFAULT_HOOK_COMMAND to "zoxide"
    constant LEGACY_SEPARATOR to "|"
    constant DOLLAR_MARKER to "@@ZXDOLLAR@@"
    constant SHELL_BASH to "bash"
    constant SHELL_ZSH to "zsh"
    constant SHELL_FISH to "fish"
    constant MAX_SAFE_INTEGER to 9007199254740991
    constant MAX_TOKEN_LENGTH to 128
    constant MAX_EXCLUDE_BYTES to 1048576
    constant MAX_EXCLUDE_PATTERNS to 10000
    constant MAX_EXCLUDE_PATTERN to 4096
    constant MAX_LEGACY_LINES to 200000
    constant MAX_REGEX_PATTERN to 512
    constant MAX_PATH_LENGTH to 4096
    constant MAX_PICKER_KEY_LENGTH to 2048
    constant MAX_PICKER_QUERY_LENGTH to 2048
    constant MAX_PICKER_KEYS to 10000
    constant MAX_LINE_MODE_INPUTS to 512
    constant MAX_LINE_MODE_BYTES to 65536
    constant MAX_LEGACY_LINE_BYTES to 16384
    constant MAX_EXPORT_BYTES to 16777216
    constant MAX_LOCK_BYTES to 4096
    constant INTEGRITY_DOMAIN to "app-zoxide-db:v1:"
    constant LOCK_SUFFIX to ".lock"
    constant LOCK_ATTEMPTS to 25
    constant LOCK_SLEEP_SECONDS to 0.01
    constant NUL_BYTE to bytes.text([0])
    constant BACKSLASH_TEXT to bytes.text([92])
    constant NEWLINE_TEXT to bytes.text([10])
    constant CR_TEXT to bytes.text([13])

    // ---- Small record and text helpers -----------------------------------
    to zx_record_or(zx_ro_value)
        if is_record(zx_ro_value) then
            give back zx_ro_value
        end
        give back {}
    end
    to zx_get(zx_g_value, zx_g_name, zx_g_fallback)
        if not is_record(zx_g_value) then
            give back zx_g_fallback
        end
        for each zx_g_key in keys(zx_g_value)
            if zx_g_key is zx_g_name then
                set zx_g_found to collections.field(zx_g_value, zx_g_key)
                if zx_g_found is not nothing then
                    give back zx_g_found
                end
                give back zx_g_fallback
            end
        end
        give back zx_g_fallback
    end
    to zx_list_or(zx_lo_value)
        if is_list(zx_lo_value) then
            give back zx_lo_value
        end
        give back []
    end
    to zx_text_or(zx_to_value, zx_to_fallback)
        if is_text(zx_to_value) then
            give back zx_to_value
        end
        if is_number(zx_to_value) then
            give back to_text(zx_to_value)
        end
        give back zx_to_fallback
    end
    to zx_finite_number(zx_fn_value)
        if is_number(zx_fn_value) is no then
            give back no
        end
        try
            if zx_fn_value is not zx_fn_value then
                give back no
            end
            set zx_fn_diff to zx_fn_value - zx_fn_value
            if is_number(zx_fn_diff) is no or zx_fn_diff is not 0 then
                give back no
            end
        catch zx_fn_problem
            give back no
        end
        if zx_fn_value > MAX_SAFE_INTEGER or zx_fn_value < 0 - MAX_SAFE_INTEGER then
            give back no
        end
        give back yes
    end
    to zx_number_or(zx_no_value, zx_no_fallback)
        if is_number(zx_no_value) then
            if zx_finite_number(zx_no_value) is yes then
                give back zx_no_value
            end
            give back zx_no_fallback
        end
        if is_text(zx_no_value) then
            set zx_no_clean to text.trim(zx_no_value)
            if zx_no_clean is not "" then
                set zx_no_parsed to nothing
                try
                    set zx_no_parsed to to_number(zx_no_clean)
                catch error
                    give back zx_no_fallback
                end
                if is_number(zx_no_parsed) and zx_finite_number(zx_no_parsed) is yes then
                    give back zx_no_parsed
                end
            end
        end
        give back zx_no_fallback
    end
    to zx_int_value(zx_iv_value)
        set zx_iv_num to zx_number_or(zx_iv_value, nothing)
        if is_number(zx_iv_num) is no then
            give back nothing
        end
        set zx_iv_floor to nothing
        try
            set zx_iv_floor to floor(zx_iv_num)
        catch zx_iv_problem
            give back nothing
        end
        if is_number(zx_iv_floor) is no or zx_finite_number(zx_iv_floor) is no then
            give back nothing
        end
        if zx_iv_floor is not zx_iv_num then
            give back nothing
        end
        give back zx_iv_floor
    end
    to zx_int_or(zx_io_value, zx_io_fallback)
        set zx_io_parsed to zx_int_value(zx_io_value)
        if zx_io_parsed is nothing then
            give back zx_io_fallback
        end
        give back zx_io_parsed
    end
    to zx_non_negative(zx_nn_value)
        set zx_nn_parsed to zx_int_value(zx_nn_value)
        if zx_nn_parsed is nothing then
            give back 0
        end
        if zx_nn_parsed < 0 then
            give back 0
        end
        if zx_nn_parsed > MAX_SAFE_INTEGER then
            give back MAX_SAFE_INTEGER
        end
        give back zx_nn_parsed
    end
    to zx_int_in_range(zx_ir_value, zx_ir_min, zx_ir_max)
        set zx_ir_parsed to zx_int_value(zx_ir_value)
        if zx_ir_parsed is nothing then
            give back nothing
        end
        if zx_ir_parsed < zx_ir_min or zx_ir_parsed > zx_ir_max then
            give back nothing
        end
        give back zx_ir_parsed
    end
    to zx_max_num(zx_mx_left, zx_mx_right)
        if zx_mx_left > zx_mx_right then
            give back zx_mx_left
        end
        give back zx_mx_right
    end
    to zx_byte_length(zx_bl_value)
        if not is_text(zx_bl_value) then
            set zx_bl_value to to_text(zx_bl_value)
        end
        give back length(bytes.from_text(zx_bl_value))
    end
    to zx_split_lines(zx_sl_value)
        if not is_text(zx_sl_value) then
            give back []
        end
        if zx_sl_value is "" then
            give back []
        end
        give back text.split(zx_sl_value, "\n")
    end
    to zx_char_at(zx_ca_value, zx_ca_index)
        if zx_ca_index < 0 or zx_ca_index >= length(zx_ca_value) then
            give back ""
        end
        give back text.slice(zx_ca_value, zx_ca_index, 1)
    end
    to zx_cp_is_control(zx_cc_cp)
        if not is_number(zx_cc_cp) then
            give back yes
        end
        if zx_cc_cp < 32 or zx_cc_cp is 127 then
            give back yes
        end
        if zx_cc_cp >= 128 and zx_cc_cp <= 159 then
            give back yes
        end
        give back no
    end
    to zx_utf8_cp_at(zx_ucp_text, zx_ucp_index)
        set zx_ucp_ch to zx_char_at(zx_ucp_text, zx_ucp_index)
        set zx_ucp_bytes to []
        try
            set zx_ucp_bytes to bytes.from_text(zx_ucp_ch)
        catch zx_ucp_problem
            give back -1
        end
        if length(zx_ucp_bytes) is 0 then
            give back -1
        end
        set zx_ucp_b0 to zx_ucp_bytes[0]
        if zx_ucp_b0 < 128 then
            give back zx_ucp_b0
        end
        if zx_ucp_b0 >= 240 and length(zx_ucp_bytes) >= 4 then
            give back (zx_ucp_b0 - 240) * 262144 + (zx_ucp_bytes[1] - 128) * 4096 + (zx_ucp_bytes[2] - 128) * 64 + (zx_ucp_bytes[3] - 128)
        end
        if zx_ucp_b0 >= 224 and length(zx_ucp_bytes) >= 3 then
            give back (zx_ucp_b0 - 224) * 4096 + (zx_ucp_bytes[1] - 128) * 64 + (zx_ucp_bytes[2] - 128)
        end
        if zx_ucp_b0 >= 192 and length(zx_ucp_bytes) >= 2 then
            give back (zx_ucp_b0 - 192) * 64 + (zx_ucp_bytes[1] - 128)
        end
        give back zx_ucp_b0
    end
    to zx_text_has_control(zx_thc_value)
        if not is_text(zx_thc_value) then
            give back yes
        end
        set zx_thc_i to 0
        while zx_thc_i < length(zx_thc_value)
            set zx_thc_cp to zx_utf8_cp_at(zx_thc_value, zx_thc_i)
            if zx_cp_is_control(zx_thc_cp) then
                give back yes
            end
            set zx_thc_i to zx_thc_i + 1
        end
        give back no
    end
    to zx_terminal_safe(zx_ts_value)
        set zx_ts_text to zx_text_or(zx_ts_value, "")
        if zx_text_has_control(zx_ts_text) is no then
            give back zx_ts_text
        end
        set zx_ts_parts to []
        set zx_ts_i to 0
        while zx_ts_i < length(zx_ts_text)
            set zx_ts_cp to zx_utf8_cp_at(zx_ts_text, zx_ts_i)
            if zx_cp_is_control(zx_ts_cp) then
                if zx_ts_cp is 10 then
                    set zx_ts_parts to push(zx_ts_parts, "\\n")
                else if zx_ts_cp is 13 then
                    set zx_ts_parts to push(zx_ts_parts, "\\r")
                else if zx_ts_cp is 27 then
                    set zx_ts_parts to push(zx_ts_parts, "\\e")
                else
                    set zx_ts_parts to push(zx_ts_parts, "?")
                end
            else
                set zx_ts_parts to push(zx_ts_parts, zx_char_at(zx_ts_text, zx_ts_i))
            end
            set zx_ts_i to zx_ts_i + 1
        end
        give back text.join(zx_ts_parts, "")
    end
    to zx_sanitize_message(zx_sm_value)
        set zx_sm_text to zx_text_or(zx_sm_value, "")
        if zx_byte_length(zx_sm_text) > 4096 then
            set zx_sm_text to text.slice(zx_sm_text, 0, 4096)
        end
        give back zx_terminal_safe(zx_sm_text)
    end
    to zx_unique_token()
        give back to_text(floor(time.now().seconds)) + "-" + uuid.generate()
    end
    to zx_sanitize_token(zx_st_value)
        if not is_text(zx_st_value) then
            give back ""
        end
        if length(zx_st_value) is 0 or length(zx_st_value) > MAX_TOKEN_LENGTH then
            give back ""
        end
        if zx_st_value is "." or zx_st_value is ".." then
            give back ""
        end
        if text.contains(zx_st_value, "..") or text.contains(zx_st_value, "/") or text.contains(zx_st_value, BACKSLASH_TEXT) then
            give back ""
        end
        if text.contains(zx_st_value, NUL_BYTE) then
            give back ""
        end
        try
            if regex.is_match(zx_st_value, "^[A-Za-z0-9._-]+$") is no then
                give back ""
            end
        catch zx_st_problem
            give back ""
        end
        give back zx_st_value
    end
    to zx_effective_token(zx_et_value)
        set zx_et_token to zx_sanitize_token(zx_et_value)
        if zx_et_token is "" then
            set zx_et_token to zx_unique_token()
        end
        give back zx_et_token
    end
    to zx_lstat_safe(zx_ls_path)
        if not is_text(zx_ls_path) or zx_ls_path is "" then
            give back nothing
        end
        try
            set zx_ls_stat to path.lstat(zx_ls_path)
            if is_record(zx_ls_stat) then
                give back zx_ls_stat
            end
        catch zx_ls_problem
        end
        give back nothing
    end
    to zx_regular_file_status(zx_rf_path)
        set zx_rf_stat to zx_lstat_safe(zx_rf_path)
        if zx_rf_stat is nothing then
            give back {exists: no, ok: yes, message: ""}
        end
        if zx_get(zx_rf_stat, "is_symlink", no) is yes or zx_get(zx_rf_stat, "kind", "") is "symlink" then
            give back {exists: yes, ok: no, message: "path cannot be a symlink"}
        end
        if zx_get(zx_rf_stat, "kind", "") is not "file" then
            give back {exists: yes, ok: no, message: "path is not a regular file"}
        end
        give back {exists: yes, ok: yes, stat: zx_rf_stat, message: ""}
    end
    to zx_canonical_path(zx_cp_value)
        if not is_text(zx_cp_value) or zx_cp_value is "" then
            give back ""
        end
        if text.contains(zx_cp_value, NUL_BYTE) then
            give back ""
        end
        set zx_cp_abs to ""
        try
            set zx_cp_abs to to_text(path.resolve(zx_cp_value))
        catch zx_cp_problem
            give back ""
        end
        if zx_cp_abs is "" then
            give back ""
        end
        set zx_cp_probe to zx_cp_abs
        set zx_cp_suffix to ""
        set zx_cp_guard to 0
        while zx_cp_guard < 64
            if zx_lstat_safe(zx_cp_probe) is not nothing then
                break
            end
            set zx_cp_parent_raw to path.parent(zx_cp_probe)
            if zx_cp_parent_raw is nothing then
                break
            end
            set zx_cp_parent to to_text(zx_cp_parent_raw)
            if zx_cp_parent is "" or zx_cp_parent is zx_cp_probe then
                break
            end
            set zx_cp_name_raw to path.filename(zx_cp_probe)
            set zx_cp_name to ""
            if zx_cp_name_raw is not nothing then
                set zx_cp_name to to_text(zx_cp_name_raw)
            end
            if zx_cp_suffix is "" then
                set zx_cp_suffix to "/" + zx_cp_name
            else
                set zx_cp_suffix to "/" + zx_cp_name + zx_cp_suffix
            end
            set zx_cp_probe to zx_cp_parent
            set zx_cp_guard to zx_cp_guard + 1
        end
        set zx_cp_resolved to zx_cp_abs
        if zx_lstat_safe(zx_cp_probe) is not nothing then
            set zx_cp_real to ""
            try
                set zx_cp_real to to_text(path.realpath(zx_cp_probe))
            catch zx_cp_real_problem
                set zx_cp_real to ""
            end
            if zx_cp_real is not "" then
                if zx_cp_suffix is "" then
                    set zx_cp_resolved to zx_cp_real
                else if zx_cp_real is "/" then
                    set zx_cp_resolved to zx_cp_suffix
                else
                    set zx_cp_resolved to zx_cp_real + zx_cp_suffix
                end
            end
        end
        give back zx_cp_resolved
    end
    to zx_lexical_abs(zx_la_value)
        if not is_text(zx_la_value) or zx_la_value is "" then
            give back ""
        end
        if text.contains(zx_la_value, NUL_BYTE) then
            give back ""
        end
        set zx_la_abs to ""
        try
            set zx_la_abs to to_text(path.resolve(zx_la_value))
        catch zx_la_problem
            give back ""
        end
        if zx_la_abs is "" or text.starts_with(zx_la_abs, "/") is no then
            give back ""
        end
        give back zx_la_abs
    end
    to zx_parent_is_directory(zx_pd_path)
        set zx_pd_raw to path.parent(zx_pd_path)
        if zx_pd_raw is nothing then
            give back no
        end
        set zx_pd_parent to to_text(zx_pd_raw)
        if zx_pd_parent is "" or zx_pd_parent is zx_pd_path then
            give back no
        end
        set zx_pd_stat to zx_lstat_safe(zx_pd_parent)
        if zx_pd_stat is nothing then
            give back no
        end
        if zx_get(zx_pd_stat, "is_symlink", no) is yes or zx_get(zx_pd_stat, "kind", "") is "symlink" then
            give back no
        end
        if zx_get(zx_pd_stat, "kind", "") is "directory" then
            give back yes
        end
        give back no
    end
    to zx_path_has_symlink_component(zx_psc_path)
        if not is_text(zx_psc_path) or zx_psc_path is "" then
            give back yes
        end
        set zx_psc_abs to zx_lexical_abs(zx_psc_path)
        if zx_psc_abs is "" then
            give back yes
        end
        set zx_psc_prefix to ""
        for each zx_psc_part in text.split(zx_psc_abs, "/")
            if zx_psc_part is not "" then
                set zx_psc_prefix to zx_psc_prefix + "/" + zx_psc_part
                set zx_psc_meta to zx_lstat_safe(zx_psc_prefix)
                if zx_psc_meta is not nothing then
                    if zx_get(zx_psc_meta, "is_symlink", no) is yes or zx_get(zx_psc_meta, "kind", "") is "symlink" then
                        give back yes
                    end
                end
            end
        end
        give back no
    end
    to zx_resolve_target_path(zx_rt_value)
        if not is_text(zx_rt_value) or zx_rt_value is "" then
            give back {ok: no, path: "", exists: no, stat: nothing, message: "path must be non-empty text"}
        end
        if text.contains(zx_rt_value, NUL_BYTE) then
            give back {ok: no, path: "", exists: no, stat: nothing, message: "path contains a NUL byte"}
        end
        if zx_text_has_control(zx_rt_value) then
            give back {ok: no, path: "", exists: no, stat: nothing, message: "path contains terminal control characters"}
        end
        if zx_byte_length(zx_rt_value) > MAX_PATH_LENGTH then
            give back {ok: no, path: "", exists: no, stat: nothing, message: "path is too long"}
        end
        set zx_rt_lex to zx_lexical_abs(zx_rt_value)
        if zx_rt_lex is "" then
            give back {ok: no, path: "", exists: no, stat: nothing, message: "path is invalid"}
        end
        if zx_sensitive_path(zx_rt_lex) is yes then
            give back {ok: no, path: zx_rt_lex, exists: no, stat: nothing, message: "path cannot be a device or virtual file"}
        end
        if zx_path_has_symlink_component(zx_rt_lex) is yes then
            give back {ok: no, path: zx_rt_lex, exists: no, stat: nothing, message: "path cannot contain symlink components"}
        end
        set zx_rt_lex_stat to zx_lstat_safe(zx_rt_lex)
        if zx_rt_lex_stat is not nothing then
            if zx_get(zx_rt_lex_stat, "is_symlink", no) is yes or zx_get(zx_rt_lex_stat, "kind", "") is "symlink" then
                give back {ok: no, path: zx_rt_lex, exists: yes, stat: zx_rt_lex_stat, message: "path cannot be a symlink"}
            end
        end
        set zx_rt_canon to zx_canonical_path(zx_rt_lex)
        if zx_rt_canon is "" then
            give back {ok: no, path: zx_rt_lex, exists: no, stat: nothing, message: "path is invalid"}
        end
        if zx_sensitive_path(zx_rt_canon) is yes then
            give back {ok: no, path: zx_rt_canon, exists: no, stat: nothing, message: "path cannot be a device or virtual file"}
        end
        set zx_rt_stat to zx_lstat_safe(zx_rt_canon)
        if zx_rt_stat is not nothing then
            if zx_get(zx_rt_stat, "is_symlink", no) is yes or zx_get(zx_rt_stat, "kind", "") is "symlink" then
                give back {ok: no, path: zx_rt_canon, exists: yes, stat: zx_rt_stat, message: "path cannot be a symlink"}
            end
            if zx_get(zx_rt_stat, "kind", "") is not "file" then
                give back {ok: no, path: zx_rt_canon, exists: yes, stat: zx_rt_stat, message: "path is not a regular file"}
            end
            give back {ok: yes, path: zx_rt_canon, exists: yes, stat: zx_rt_stat, message: ""}
        end
        // For a not-yet-existing target, require an existing real parent.
        set zx_rt_parent_raw to path.parent(zx_rt_canon)
        if zx_rt_parent_raw is nothing then
            give back {ok: no, path: zx_rt_canon, exists: no, stat: nothing, message: "parent directory is missing"}
        end
        set zx_rt_parent to to_text(zx_rt_parent_raw)
        if zx_rt_parent is "" or zx_rt_parent is zx_rt_canon then
            give back {ok: no, path: zx_rt_canon, exists: no, stat: nothing, message: "parent directory is missing"}
        end
        set zx_rt_pstat to zx_lstat_safe(zx_rt_parent)
        if zx_rt_pstat is nothing or zx_get(zx_rt_pstat, "kind", "") is not "directory" or zx_get(zx_rt_pstat, "is_symlink", no) is yes then
            give back {ok: no, path: zx_rt_canon, exists: no, stat: nothing, message: "parent directory is missing or invalid"}
        end
        give back {ok: yes, path: zx_rt_canon, exists: no, stat: nothing, message: ""}
    end
    to zx_sensitive_path(zx_sp_value)
        if not is_text(zx_sp_value) then
            give back yes
        end
        if zx_sp_value is "" or text.trim(zx_sp_value) is "" then
            give back yes
        end
        if text.contains(zx_sp_value, NUL_BYTE) then
            give back yes
        end
        if zx_text_has_control(zx_sp_value) then
            give back yes
        end
        if zx_byte_length(zx_sp_value) > MAX_PATH_LENGTH then
            give back yes
        end
        set zx_sp_canon to zx_canonical_path(zx_sp_value)
        if zx_sp_canon is "" then
            give back yes
        end
        for each zx_sp_prefix in ["/dev", "/proc", "/sys"]
            if zx_sp_canon is zx_sp_prefix or text.starts_with(zx_sp_canon, zx_sp_prefix + "/") then
                give back yes
            end
        end
        give back no
    end
    to zx_current_pid()
        set zx_cp_pid to 0
        try
            set zx_cp_text to files.read("/proc/self/stat")
            set zx_cp_space to text.index_of(zx_cp_text, " ")
            if zx_cp_space is not nothing then
                set zx_cp_pid to zx_int_or(text.slice(zx_cp_text, 0, zx_cp_space), 0)
            end
        catch zx_cp_problem
            set zx_cp_pid to 0
        end
        if zx_cp_pid <= 0 then
            give back 1
        end
        give back zx_cp_pid
    end
    to zx_pid_alive(zx_pa_pid)
        if not is_number(zx_pa_pid) then
            give back yes
        end
        set zx_pa_int to zx_int_value(zx_pa_pid)
        if zx_pa_int is nothing or zx_pa_int <= 0 then
            give back yes
        end
        if files.exists("/proc/self/stat") is no then
            // Cannot probe liveness without procfs: fail closed so live locks
            // are never stolen as stale.
            give back yes
        end
        if files.exists("/proc/" + to_text(zx_pa_int) + "/stat") then
            give back yes
        end
        give back no
    end
    to zx_read_proc_field(zx_rpf_path, zx_rpf_label)
        set zx_rpf_text to ""
        try
            set zx_rpf_text to files.read(zx_rpf_path)
        catch zx_rpf_problem
            give back ""
        end
        if zx_byte_length(zx_rpf_text) > 65536 then
            give back ""
        end
        for each zx_rpf_line in text.split(zx_rpf_text, "\n")
            if text.starts_with(zx_rpf_line, zx_rpf_label + ":") or text.starts_with(zx_rpf_line, zx_rpf_label + "=") then
                give back zx_rpf_line
            end
        end
        give back zx_rpf_text
    end
    to zx_home_dir()
        set zx_hd_home to ""
        try
            set zx_hd_env to files.read("/proc/self/environ")
            if zx_byte_length(zx_hd_env) > 1048576 then
                set zx_hd_env to ""
            end
            for each zx_hd_entry in text.split(zx_hd_env, NUL_BYTE)
                set zx_hd_sep to text.index_of(zx_hd_entry, "=")
                if zx_hd_sep is not nothing then
                    set zx_hd_key to text.slice(zx_hd_entry, 0, zx_hd_sep)
                    if zx_hd_key is "HOME" then
                        set zx_hd_home to text.slice(zx_hd_entry, zx_hd_sep + 1, length(zx_hd_entry) - zx_hd_sep - 1)
                    end
                end
            end
        catch zx_hd_problem
            set zx_hd_home to ""
        end
        set zx_hd_home to text.trim(zx_hd_home)
        if zx_hd_home is "" or text.starts_with(zx_hd_home, "/") is no or zx_text_has_control(zx_hd_home) then
            give back ""
        end
        if zx_hd_home is "/" then
            give back ""
        end
        return zx_lexical_abs(zx_hd_home)
    end
    to zx_current_uid()
        set zx_cu_uid to "0"
        set zx_cu_status to zx_read_proc_field("/proc/self/status", "Uid")
        if zx_cu_status is not "" and text.starts_with(zx_cu_status, "Uid:") then
            for each zx_cu_part in text.split(text.slice(zx_cu_status, 4, length(zx_cu_status) - 4), " ")
                set zx_cu_clean to text.trim(zx_cu_part)
                if zx_cu_clean is not "" then
                    set zx_cu_uid to zx_cu_clean
                    break
                end
            end
        end
        set zx_cu_num to zx_int_in_range(zx_cu_uid, 0, MAX_SAFE_INTEGER)
        if zx_cu_num is nothing then
            give back "0"
        end
        give back to_text(zx_cu_num)
    end
    to zx_per_user_path(zx_pup_name)
        set zx_pup_home to zx_home_dir()
        if zx_pup_home is not "" then
            return zx_lexical_abs(zx_pup_home + "/" + zx_pup_name)
        end
        return zx_lexical_abs("/tmp/.app-zoxide-" + zx_current_uid() + "-" + zx_pup_name)
    end
    to zx_remove_quiet(zx_rq_path)
        if not is_text(zx_rq_path) or text.trim(zx_rq_path) is "" then
            give back nothing
        end
        if zx_lstat_safe(zx_rq_path) is nothing then
            give back nothing
        end
        try
            files.delete(zx_rq_path)
        catch zx_rq_problem
        end
        give back nothing
    end
    to zx_read_anchored_regular(zx_ar_path, zx_ar_limit)
        set zx_ar_meta to zx_regular_file_status(zx_ar_path)
        if zx_ar_meta.exists is no then
            give back {ok: no, text: "", path: zx_ar_path, missing: yes, message: "file not found: " + zx_ar_path}
        end
        if zx_ar_meta.ok is no then
            give back {ok: no, text: "", path: zx_ar_path, message: zx_ar_meta.message}
        end
        set zx_ar_pre_size to zx_number_or(zx_get(zx_ar_meta.stat, "size", -1), -1)
        if zx_ar_pre_size < 0 then
            give back {ok: no, text: "", path: zx_ar_path, message: "path is not a regular file"}
        end
        if zx_ar_pre_size > zx_ar_limit then
            give back {ok: no, text: "", path: zx_ar_path, too_large: yes, message: "file is too large"}
        end
        set zx_ar_real to ""
        try
            set zx_ar_real to to_text(path.realpath(zx_ar_path))
        catch zx_ar_real_problem
            set zx_ar_real to ""
        end
        if zx_ar_real is "" or zx_ar_real is not zx_ar_path then
            give back {ok: no, text: "", path: zx_ar_path, message: "path changed while opening"}
        end
        set zx_ar_before_count to 0
        set zx_ar_fd_list to []
        try
            set zx_ar_fd_list to path.list("/proc/self/fd")
        catch zx_ar_fd_problem
            give back {ok: no, text: "", path: zx_ar_path, message: "cannot verify opened file"}
        end
        for each zx_ar_old_fd in zx_ar_fd_list
            try
                if to_text(path.readlink("/proc/self/fd/" + zx_text_or(zx_ar_old_fd, ""))) is zx_ar_real then
                    set zx_ar_before_count to zx_ar_before_count + 1
                end
            catch zx_ar_old_problem
            end
        end
        set zx_ar_pre to zx_regular_file_status(zx_ar_path)
        if zx_ar_pre.ok is no or zx_number_or(zx_get(zx_ar_pre, "stat", {}).size, -1) > zx_ar_limit then
            give back {ok: no, text: "", path: zx_ar_path, message: "path is not a regular file"}
        end
        set zx_ar_handle to nothing
        try
            set zx_ar_handle to files.open_lines(zx_ar_path)
        catch zx_ar_open_problem
            set zx_ar_handle to nothing
        end
        if zx_ar_handle is nothing then
            give back {ok: no, text: "", path: zx_ar_path, message: "cannot read file"}
        end
        set zx_ar_after to []
        try
            set zx_ar_after to path.list("/proc/self/fd")
        catch zx_ar_after_problem
            try
                files.close(zx_ar_handle)
            catch zx_ar_close_problem
            end
            give back {ok: no, text: "", path: zx_ar_path, message: "cannot verify opened file"}
        end
        set zx_ar_matches to []
        for each zx_ar_fd in zx_ar_after
            set zx_ar_fd_name to zx_text_or(zx_ar_fd, "")
            if zx_ar_fd_name is not "" then
                try
                    set zx_ar_link to to_text(path.readlink("/proc/self/fd/" + zx_ar_fd_name))
                    if zx_ar_link is zx_ar_real then
                        set zx_ar_matches to push(zx_ar_matches, zx_ar_fd_name)
                    end
                catch zx_ar_link_problem
                end
            end
        end
        if length(zx_ar_matches) is not zx_ar_before_count + 1 then
            try
                files.close(zx_ar_handle)
            catch zx_ar_close_problem
            end
            give back {ok: no, text: "", path: zx_ar_path, message: "cannot verify opened file"}
        end
        set zx_ar_fd_path to "/proc/self/fd/" + zx_ar_matches[0]
        set zx_ar_post_open to zx_regular_file_status(zx_ar_path)
        if zx_ar_post_open.ok is no then
            try
                files.close(zx_ar_handle)
            catch zx_ar_close_problem
            end
            give back {ok: no, text: "", path: zx_ar_path, message: "path changed while opening"}
        end
        set zx_ar_post_size to zx_number_or(zx_get(zx_ar_post_open, "stat", {}).size, -1)
        if zx_ar_post_size > zx_ar_limit then
            try
                files.close(zx_ar_handle)
            catch zx_ar_close_problem
            end
            give back {ok: no, text: "", path: zx_ar_path, too_large: yes, message: "file is too large"}
        end
        set zx_ar_same to no
        try
            if path.same_file(zx_ar_fd_path, zx_ar_path) is yes then
                set zx_ar_same to yes
            end
        catch zx_ar_same_problem
            set zx_ar_same to no
        end
        if zx_ar_same is no then
            try
                files.close(zx_ar_handle)
            catch zx_ar_close_problem
            end
            give back {ok: no, text: "", path: zx_ar_path, message: "path changed while opening"}
        end
        set zx_ar_stream to nothing
        try
            set zx_ar_stream to files.open_lines(zx_ar_fd_path)
        catch zx_ar_stream_problem
            set zx_ar_stream to nothing
        end
        if zx_ar_stream is nothing then
            try
                files.close(zx_ar_handle)
            catch zx_ar_close_problem
            end
            give back {ok: no, text: "", path: zx_ar_path, message: "cannot read file"}
        end
        set zx_ar_lines to []
        set zx_ar_bytes to 0
        set zx_ar_failed to ""
        set zx_ar_keep to yes
        while zx_ar_keep is yes
            set zx_ar_line to nothing
            try
                set zx_ar_line to files.next_line(zx_ar_stream)
            catch zx_ar_next_problem
                set zx_ar_failed to "read"
                set zx_ar_keep to no
            end
            if zx_ar_failed is "" then
                if zx_ar_line is nothing then
                    set zx_ar_keep to no
                else if is_text(zx_ar_line) is no then
                    set zx_ar_failed to "read"
                    set zx_ar_keep to no
                else
                    set zx_ar_line_bytes to zx_byte_length(zx_ar_line)
                    if length(zx_ar_lines) > 0 then
                        set zx_ar_bytes to zx_ar_bytes + 1
                    end
                    set zx_ar_bytes to zx_ar_bytes + zx_ar_line_bytes
                    if zx_ar_bytes > zx_ar_limit then
                        set zx_ar_failed to "too_large"
                        set zx_ar_keep to no
                    else
                        set zx_ar_lines to push(zx_ar_lines, zx_ar_line)
                    end
                end
            end
        end
        set zx_ar_post_read to zx_regular_file_status(zx_ar_path)
        set zx_ar_identity_ok to yes
        if zx_ar_post_read.ok is no then
            set zx_ar_identity_ok to no
        else if zx_number_or(zx_get(zx_ar_post_read, "stat", {}).size, -1) is not zx_ar_pre_size then
            set zx_ar_identity_ok to no
        end
        try
            if path.same_file(zx_ar_fd_path, zx_ar_path) is no then
                set zx_ar_identity_ok to no
            end
        catch zx_ar_verify_problem
            set zx_ar_identity_ok to no
        end
        try
            files.close(zx_ar_stream)
        catch zx_ar_close_problem
        end
        try
            files.close(zx_ar_handle)
        catch zx_ar_close_problem
        end
        if zx_ar_failed is "too_large" then
            give back {ok: no, text: "", path: zx_ar_path, too_large: yes, message: "file is too large"}
        end
        if zx_ar_failed is not "" then
            give back {ok: no, text: "", path: zx_ar_path, message: "cannot read file"}
        end
        if zx_ar_identity_ok is no then
            give back {ok: no, text: "", path: zx_ar_path, message: "file changed while reading"}
        end
        set zx_ar_text to text.join(zx_ar_lines, "\n")
        if zx_byte_length(zx_ar_text) > zx_ar_limit then
            give back {ok: no, text: "", path: zx_ar_path, too_large: yes, message: "file is too large"}
        end
        give back {ok: yes, text: zx_ar_text, path: zx_ar_path, message: ""}
    end
    to zx_read_bounded_regular_file(zx_rb_path, zx_rb_limit)
        if not is_text(zx_rb_path) or zx_rb_path is "" then
            give back {ok: no, text: "", path: "", invalid_path: yes, message: "file path must be text"}
        end
        set zx_rb_target to zx_resolve_target_path(zx_rb_path)
        if zx_rb_target.ok is no then
            give back {ok: no, text: "", path: zx_get(zx_rb_target, "path", ""), invalid_path: yes, message: zx_rb_target.message}
        end
        if zx_rb_target.exists is no then
            give back {ok: no, text: "", path: zx_rb_target.path, missing: yes, message: "file not found: " + zx_rb_target.path}
        end
        return zx_read_anchored_regular(zx_rb_target.path, zx_rb_limit)
    end

    // ---- Paths, exclusions and shell quoting -----------------------------
    to zx_lock_read(zx_lr_path)
        set zx_lr_status to zx_regular_file_status(zx_lr_path)
        if zx_lr_status.exists is no then
            give back {ok: no, owner: nothing, message: "cannot read lock file"}
        end
        if zx_lr_status.ok is no then
            give back {ok: no, owner: nothing, message: zx_lr_status.message}
        end
        set zx_lr_read to zx_read_bounded_regular_file(zx_lr_path, MAX_LOCK_BYTES)
        if zx_lr_read.ok is no then
            give back {ok: no, owner: nothing, message: zx_lr_read.message}
        end
        set zx_lr_raw to zx_lr_read.text
        if zx_byte_length(zx_lr_raw) > MAX_LOCK_BYTES then
            give back {ok: no, owner: nothing, message: "lock file is too large"}
        end
        set zx_lr_owner to nothing
        try
            set zx_lr_owner to json.parse(text.trim(zx_lr_raw))
        catch zx_lr_problem
            give back {ok: no, owner: nothing, message: "lock file is not valid JSON"}
        end
        if not is_record(zx_lr_owner) then
            give back {ok: no, owner: nothing, message: "lock payload is not an object"}
        end
        set zx_lr_pid to zx_int_value(zx_get(zx_lr_owner, "pid", nothing))
        set zx_lr_token to zx_sanitize_token(zx_get(zx_lr_owner, "token", ""))
        if zx_lr_pid is nothing or zx_lr_pid <= 0 or zx_lr_token is "" then
            give back {ok: no, owner: nothing, message: "lock payload is invalid"}
        end
        give back {ok: yes, owner: zx_lr_owner, message: ""}
    end
    to zx_lock_owner_stale(zx_los_owner)
        if not is_record(zx_los_owner) then
            give back no
        end
        set zx_los_pid to zx_int_value(zx_get(zx_los_owner, "pid", 0))
        if zx_los_pid is nothing or zx_los_pid <= 0 then
            give back no
        end
        if zx_pid_alive(zx_los_pid) is no then
            give back yes
        end
        give back no
    end
    to zx_lock_is_stale(zx_lis_path)
        set zx_lis_read to zx_lock_read(zx_lis_path)
        if zx_lis_read.ok is no then
            // Malformed/unreadable locks fail closed instead of being stolen.
            give back no
        end
        give back zx_lock_owner_stale(zx_lis_read.owner)
    end
    to zx_acquire_lock(zx_al_path, zx_al_token)
        if not is_text(zx_al_path) or zx_al_path is "" then
            give back {ok: no, path: "", token: "", message: "lock path is required"}
        end
        set zx_al_safe_token to zx_sanitize_token(zx_al_token)
        if zx_al_safe_token is "" then
            set zx_al_safe_token to zx_unique_token()
        end
        set zx_al_try to 0
        while zx_al_try < LOCK_ATTEMPTS
            set zx_al_stat to zx_lstat_safe(zx_al_path)
            if zx_al_stat is nothing then
                set zx_al_payload to json.stringify({pid: zx_current_pid(), token: zx_al_safe_token, created: floor(time.now().seconds)}) + "\n"
                set zx_al_created to no
                try
                    if files.create_exclusive(zx_al_path, zx_al_payload) is yes then
                        set zx_al_created to yes
                    end
                catch zx_al_problem
                    set zx_al_created to no
                end
                if zx_al_created is yes then
                    give back {ok: yes, path: zx_al_path, token: zx_al_safe_token, message: ""}
                end
                set zx_al_stat to zx_lstat_safe(zx_al_path)
                if zx_al_stat is nothing then
                    give back {ok: no, path: zx_al_path, token: zx_al_safe_token, message: "cannot create lock file"}
                end
            end
            if zx_get(zx_al_stat, "kind", "") is not "file" or zx_get(zx_al_stat, "is_symlink", no) is yes then
                give back {ok: no, path: zx_al_path, token: zx_al_safe_token, message: "lock path is not a regular file"}
            end
            if zx_lock_is_stale(zx_al_path) is yes then
                // Atomically capture the stale lock by rename, then re-verify
                // before deleting so a fresh replacement lock is restored.
                set zx_al_claim to zx_al_path + ".stale." + zx_al_safe_token
                if zx_lstat_safe(zx_al_claim) is nothing then
                    set zx_al_renamed to no
                    try
                        files.rename(zx_al_path, zx_al_claim)
                        set zx_al_renamed to yes
                    catch zx_al_rename_problem
                        set zx_al_renamed to no
                    end
                    if zx_al_renamed is yes then
                        set zx_al_check to zx_lock_read(zx_al_claim)
                        if zx_al_check.ok is yes and zx_lock_owner_stale(zx_al_check.owner) is yes then
                            zx_remove_quiet(zx_al_claim)
                        else
                            if zx_lstat_safe(zx_al_path) is nothing then
                                try
                                    files.rename(zx_al_claim, zx_al_path)
                                catch zx_al_restore_problem
                                    zx_remove_quiet(zx_al_claim)
                                end
                            else
                                zx_remove_quiet(zx_al_claim)
                            end
                        end
                    end
                end
            end
            set zx_al_try to zx_al_try + 1
            if zx_al_try < LOCK_ATTEMPTS then
                time.sleep(LOCK_SLEEP_SECONDS)
            end
        end
        give back {ok: no, path: zx_al_path, token: zx_al_safe_token, message: "database is locked by another process"}
    end
    to zx_release_lock(zx_rl_lock)
        if not is_record(zx_rl_lock) or zx_get(zx_rl_lock, "ok", no) is no then
            give back nothing
        end
        set zx_rl_path to zx_get(zx_rl_lock, "path", "")
        if not is_text(zx_rl_path) or zx_rl_path is "" then
            give back nothing
        end
        set zx_rl_token to zx_get(zx_rl_lock, "token", "")
        set zx_rl_read to zx_lock_read(zx_rl_path)
        if zx_rl_read.ok is no then
            // Never delete malformed or unreadable locks.
            give back nothing
        end
        if zx_get(zx_rl_read.owner, "token", "") is not zx_rl_token then
            give back nothing
        end
        set zx_rl_claim to zx_rl_path + ".release." + zx_sanitize_token(zx_rl_token)
        if zx_sanitize_token(zx_rl_token) is "" or zx_lstat_safe(zx_rl_claim) is not nothing then
            give back nothing
        end
        set zx_rl_renamed to no
        try
            files.rename(zx_rl_path, zx_rl_claim)
            set zx_rl_renamed to yes
        catch zx_rl_rename_problem
            set zx_rl_renamed to no
        end
        if zx_rl_renamed is no then
            give back nothing
        end
        set zx_rl_check to zx_lock_read(zx_rl_claim)
        if zx_rl_check.ok is yes and zx_get(zx_rl_check.owner, "token", "") is zx_rl_token then
            zx_remove_quiet(zx_rl_claim)
        else
            if zx_lstat_safe(zx_rl_path) is nothing then
                try
                    files.rename(zx_rl_claim, zx_rl_path)
                catch zx_rl_restore_problem
                    zx_remove_quiet(zx_rl_claim)
                end
            else
                zx_remove_quiet(zx_rl_claim)
            end
        end
        give back nothing
    end
    to zx_default_db_path()
        give back zx_per_user_path(DEFAULT_DB)
    end
    to zx_integrity_key_path()
        give back zx_per_user_path(".zoxide.key")
    end
    to zx_integrity_key()
        set zx_ik_path to zx_integrity_key_path()
        set zx_ik_read to zx_read_bounded_regular_file(zx_ik_path, 1024)
        if zx_ik_read.ok is yes then
            set zx_ik_existing to text.trim(zx_ik_read.text)
            if length(zx_ik_existing) >= 32 and zx_byte_length(zx_ik_existing) <= 1024 and zx_text_has_control(zx_ik_existing) is no then
                give back zx_ik_existing
            end
        end
        set zx_ik_generated to hash.sha256(uuid.generate() + ":" + to_text(time.now().seconds) + ":" + to_text(zx_current_pid()) + ":" + zx_unique_token())
        set zx_ik_created to no
        try
            if files.create_exclusive(zx_ik_path, zx_ik_generated + "\n") is yes then
                set zx_ik_created to yes
            end
        catch zx_ik_problem
            set zx_ik_created to no
        end
        set zx_ik_after to zx_read_bounded_regular_file(zx_ik_path, 1024)
        if zx_ik_after.ok is yes then
            set zx_ik_value to text.trim(zx_ik_after.text)
            if length(zx_ik_value) >= 32 and zx_byte_length(zx_ik_value) <= 1024 and zx_text_has_control(zx_ik_value) is no then
                give back zx_ik_value
            end
        end
        // Fail-closed fallback key when the per-user key file is unavailable.
        give back hash.sha256("app-zoxide-fallback-v1:" + zx_home_dir() + ":" + zx_current_uid())
    end
    to zx_xor_byte(zx_xb_left, zx_xb_right)
        set zx_xb_a to floor(zx_xb_left) % 256
        set zx_xb_b to floor(zx_xb_right) % 256
        set zx_xb_result to 0
        set zx_xb_place to 1
        while zx_xb_a > 0 or zx_xb_b > 0
            set zx_xb_a_bit to zx_xb_a % 2
            set zx_xb_b_bit to zx_xb_b % 2
            if zx_xb_a_bit is not zx_xb_b_bit then
                set zx_xb_result to zx_xb_result + zx_xb_place
            end
            set zx_xb_a to floor(zx_xb_a / 2)
            set zx_xb_b to floor(zx_xb_b / 2)
            set zx_xb_place to zx_xb_place * 2
        end
        give back zx_xb_result
    end
    to zx_hmac_sha256(zx_hm_key_text, zx_hm_message_text)
        set zx_hm_key to []
        try
            set zx_hm_key to bytes.from_text(zx_hm_key_text)
        catch zx_hm_problem
            set zx_hm_key to []
        end
        if length(zx_hm_key) > 64 then
            set zx_hm_key to hex.decode(hash.sha256(zx_hm_key))
        end
        while length(zx_hm_key) < 64
            set zx_hm_key to push(zx_hm_key, 0)
        end
        set zx_hm_inner to []
        set zx_hm_outer to []
        set zx_hm_i to 0
        while zx_hm_i < 64
            set zx_hm_inner to push(zx_hm_inner, zx_xor_byte(zx_hm_key[zx_hm_i], 54))
            set zx_hm_outer to push(zx_hm_outer, zx_xor_byte(zx_hm_key[zx_hm_i], 92))
            set zx_hm_i to zx_hm_i + 1
        end
        set zx_hm_msg to bytes.from_text(zx_hm_message_text)
        set zx_hm_j to 0
        while zx_hm_j < length(zx_hm_msg)
            set zx_hm_inner to push(zx_hm_inner, zx_hm_msg[zx_hm_j])
            set zx_hm_j to zx_hm_j + 1
        end
        set zx_hm_inner_hash to hex.decode(hash.sha256(zx_hm_inner))
        set zx_hm_k to 0
        while zx_hm_k < length(zx_hm_inner_hash)
            set zx_hm_outer to push(zx_hm_outer, zx_hm_inner_hash[zx_hm_k])
            set zx_hm_k to zx_hm_k + 1
        end
        give back hash.sha256(zx_hm_outer)
    end
    to zx_db_checksum(zx_dc_body)
        give back zx_hmac_sha256(zx_integrity_key(), INTEGRITY_DOMAIN + zx_dc_body)
    end
    to zx_constant_time_equal(zx_cte_left, zx_cte_right)
        if not is_text(zx_cte_left) or not is_text(zx_cte_right) then
            give back no
        end
        if length(zx_cte_left) is not 64 or length(zx_cte_right) is not 64 then
            give back no
        end
        set zx_cte_a to []
        set zx_cte_b to []
        try
            set zx_cte_a to hex.decode(zx_cte_left)
            set zx_cte_b to hex.decode(zx_cte_right)
        catch zx_cte_problem
            give back no
        end
        if length(zx_cte_a) is not 32 or length(zx_cte_b) is not 32 then
            give back no
        end
        set zx_cte_diff to 0
        set zx_cte_i to 0
        while zx_cte_i < 32
            set zx_cte_delta to zx_cte_a[zx_cte_i] - zx_cte_b[zx_cte_i]
            set zx_cte_diff to zx_cte_diff + zx_cte_delta * zx_cte_delta
            set zx_cte_i to zx_cte_i + 1
        end
        if zx_cte_diff is 0 then
            give back yes
        end
        give back no
    end
    to zx_normalize_path(zx_np_value, zx_np_options)
        set zx_np_opts to zx_record_or(zx_np_options)
        if not is_text(zx_np_value) then
            give back ""
        end
        if zx_np_value is "" or text.contains(zx_np_value, NUL_BYTE) or length(zx_np_value) > MAX_PATH_LENGTH then
            give back ""
        end
        set zx_np_clean to zx_np_value
        set zx_np_clean to to_text(path.normalize(zx_np_clean))
        if zx_np_clean is "" then
            give back ""
        end
        if zx_get(zx_np_opts, "resolve", no) is yes then
            try
                set zx_np_clean to to_text(path.resolve(zx_np_clean))
            catch zx_np_problem
                give back ""
            end
        end
        if text.starts_with(zx_np_clean, "/") is no then
            give back ""
        end
        give back zx_np_clean
    end
    to zx_option_db_path(zx_od_options)
        set zx_od_opts to zx_record_or(zx_od_options)
        for each zx_od_name in ["db_path", "database", "db", "path"]
            set zx_od_value to zx_get(zx_od_opts, zx_od_name, nothing)
            if zx_od_value is not nothing and is_text(zx_od_value) then
                if zx_od_value is not "" then
                    give back zx_od_value
                end
            end
        end
        give back zx_default_db_path()
    end
    to zx_glob_match(zx_gm_value, zx_gm_pattern)
        set zx_gm_v to to_text(zx_gm_value)
        set zx_gm_p to to_text(zx_gm_pattern)
        set zx_gm_vi to 0
        set zx_gm_pi to 0
        set zx_gm_star to -1
        set zx_gm_match to 0
        while zx_gm_vi < length(zx_gm_v)
            set zx_gm_hit to no
            if zx_gm_pi < length(zx_gm_p) then
                set zx_gm_pc to zx_char_at(zx_gm_p, zx_gm_pi)
                if zx_gm_pc is "*" then
                    set zx_gm_star to zx_gm_pi
                    set zx_gm_match to zx_gm_vi
                    set zx_gm_pi to zx_gm_pi + 1
                    set zx_gm_hit to yes
                else if zx_gm_pc is "?" or zx_gm_pc is zx_char_at(zx_gm_v, zx_gm_vi) then
                    set zx_gm_vi to zx_gm_vi + 1
                    set zx_gm_pi to zx_gm_pi + 1
                    set zx_gm_hit to yes
                end
            end
            if zx_gm_hit is no then
                if zx_gm_star >= 0 then
                    set zx_gm_match to zx_gm_match + 1
                    set zx_gm_vi to zx_gm_match
                    set zx_gm_pi to zx_gm_star + 1
                else
                    give back no
                end
            end
        end
        while zx_gm_pi < length(zx_gm_p) and zx_char_at(zx_gm_p, zx_gm_pi) is "*"
            set zx_gm_pi to zx_gm_pi + 1
        end
        give back zx_gm_pi is length(zx_gm_p)
    end
    to zx_regex_pattern_safe(zx_rs_pattern)
        if not is_text(zx_rs_pattern) then
            give back no
        end
        if zx_byte_length(zx_rs_pattern) > MAX_REGEX_PATTERN then
            give back no
        end
        set zx_rs_depth to 1
        set zx_rs_prev_quant to no
        set zx_rs_prev_atom to ""
        set zx_rs_prev_atom_quant to no
        set zx_rs_quant_map to collections.defaultdict(no)
        set zx_rs_alt_map to collections.defaultdict(no)
        set zx_rs_quant_map to collections.put(zx_rs_quant_map, 1, no)
        set zx_rs_alt_map to collections.put(zx_rs_alt_map, 1, no)
        set zx_rs_i to 0
        while zx_rs_i < length(zx_rs_pattern)
            set zx_rs_ch to zx_char_at(zx_rs_pattern, zx_rs_i)
            if zx_rs_ch is BACKSLASH_TEXT then
                if zx_rs_i + 1 >= length(zx_rs_pattern) then
                    give back no
                end
                set zx_rs_atom to "\\" + zx_char_at(zx_rs_pattern, zx_rs_i + 1)
                if zx_rs_atom is zx_rs_prev_atom and zx_rs_prev_atom_quant is yes then
                    give back no
                end
                set zx_rs_prev_atom to zx_rs_atom
                set zx_rs_prev_atom_quant to no
                set zx_rs_prev_quant to no
                set zx_rs_i to zx_rs_i + 1
            else if zx_rs_ch is "[" then
                set zx_rs_j to zx_rs_i + 1
                set zx_rs_closed to no
                while zx_rs_j < length(zx_rs_pattern)
                    set zx_rs_cc to zx_char_at(zx_rs_pattern, zx_rs_j)
                    if zx_rs_cc is BACKSLASH_TEXT then
                        set zx_rs_j to zx_rs_j + 1
                    else if zx_rs_cc is "]" then
                        set zx_rs_closed to yes
                        break
                    end
                    set zx_rs_j to zx_rs_j + 1
                end
                if zx_rs_closed is no then
                    give back no
                end
                if zx_rs_prev_atom is "class" and zx_rs_prev_atom_quant is yes then
                    give back no
                end
                set zx_rs_prev_atom to "class"
                set zx_rs_prev_atom_quant to no
                set zx_rs_prev_quant to no
                set zx_rs_i to zx_rs_j
            else if zx_rs_ch is "(" then
                set zx_rs_depth to zx_rs_depth + 1
                if zx_rs_depth > 32 then
                    give back no
                end
                set zx_rs_quant_map to collections.put(zx_rs_quant_map, zx_rs_depth, no)
                set zx_rs_alt_map to collections.put(zx_rs_alt_map, zx_rs_depth, no)
                set zx_rs_prev_quant to no
                set zx_rs_prev_atom to "("
                set zx_rs_prev_atom_quant to no
            else if zx_rs_ch is ")" then
                if zx_rs_depth <= 1 then
                    give back no
                end
                set zx_rs_has_quant to collections.get(zx_rs_quant_map, zx_rs_depth).value
                set zx_rs_has_alt to collections.get(zx_rs_alt_map, zx_rs_depth).value
                set zx_rs_next to zx_char_at(zx_rs_pattern, zx_rs_i + 1)
                if zx_rs_has_quant is yes or zx_rs_has_alt is yes then
                    if zx_rs_next is "*" or zx_rs_next is "+" or zx_rs_next is "?" or zx_rs_next is "{" then
                        give back no
                    end
                end
                set zx_rs_depth to zx_rs_depth - 1
                if zx_rs_has_quant is yes or zx_rs_has_alt is yes then
                    set zx_rs_quant_map to collections.put(zx_rs_quant_map, zx_rs_depth, yes)
                    set zx_rs_alt_map to collections.put(zx_rs_alt_map, zx_rs_depth, yes)
                end
                set zx_rs_prev_quant to no
                set zx_rs_prev_atom to ")"
                set zx_rs_prev_atom_quant to no
            else if zx_rs_ch is "|" then
                if zx_rs_depth > 0 then
                    set zx_rs_alt_map to collections.put(zx_rs_alt_map, zx_rs_depth, yes)
                end
                set zx_rs_prev_quant to no
                set zx_rs_prev_atom to "|"
                set zx_rs_prev_atom_quant to no
            else if zx_rs_ch is "{" then
                if zx_rs_prev_quant is yes or zx_rs_prev_atom is "" or zx_rs_prev_atom is "(" or zx_rs_prev_atom is "|" then
                    give back no
                end
                set zx_rs_rest to zx_char_at(zx_rs_pattern, zx_rs_i + 1)
                set zx_rs_j to zx_rs_i + 1
                set zx_rs_closed to no
                while zx_rs_j < length(zx_rs_pattern) and zx_rs_j - zx_rs_i <= 8
                    set zx_rs_bc to zx_char_at(zx_rs_pattern, zx_rs_j)
                    if zx_rs_bc is "}" then
                        set zx_rs_closed to yes
                        break
                    end
                    if text.index_of("0123456789,", zx_rs_bc) is nothing then
                        give back no
                    end
                    set zx_rs_j to zx_rs_j + 1
                end
                if zx_rs_closed is no then
                    give back no
                end
                if zx_rs_depth > 0 then
                    set zx_rs_quant_map to collections.put(zx_rs_quant_map, zx_rs_depth, yes)
                end
                set zx_rs_prev_quant to yes
                set zx_rs_prev_atom_quant to yes
                set zx_rs_i to zx_rs_j
            else if zx_rs_ch is "*" or zx_rs_ch is "+" or zx_rs_ch is "?" then
                if zx_rs_prev_quant is yes or zx_rs_prev_atom is "" or zx_rs_prev_atom is "(" or zx_rs_prev_atom is "|" then
                    give back no
                end
                if zx_rs_depth > 0 then
                    set zx_rs_quant_map to collections.put(zx_rs_quant_map, zx_rs_depth, yes)
                end
                set zx_rs_prev_quant to yes
                set zx_rs_prev_atom_quant to yes
            else
                if zx_rs_ch is zx_rs_prev_atom and zx_rs_prev_atom_quant is yes then
                    give back no
                end
                set zx_rs_prev_atom to zx_rs_ch
                set zx_rs_prev_atom_quant to no
                set zx_rs_prev_quant to no
            end
            set zx_rs_i to zx_rs_i + 1
        end
        if zx_rs_depth is not 1 then
            give back no
        end
        give back yes
    end
    to zx_prepare_exclusions(zx_pe_patterns)
        set zx_pe_out to []
        if not is_list(zx_pe_patterns) then
            give back zx_pe_out
        end
        set zx_pe_i to 0
        for each zx_pe_raw in zx_pe_patterns
            if zx_pe_i >= MAX_EXCLUDE_PATTERNS then
                break
            end
            set zx_pe_pat to text.trim(zx_text_or(zx_pe_raw, ""))
            if zx_pe_pat is not "" and zx_byte_length(zx_pe_pat) <= MAX_EXCLUDE_PATTERN and text.contains(zx_pe_pat, NUL_BYTE) is no and zx_text_has_control(zx_pe_pat) is no then
                set zx_pe_regex to no
                if zx_regex_pattern_safe(zx_pe_pat) is yes then
                    set zx_pe_regex to yes
                end
                set zx_pe_out to push(zx_pe_out, {pattern: zx_pe_pat, regex: zx_pe_regex})
                set zx_pe_i to zx_pe_i + 1
            end
        end
        give back zx_pe_out
    end
    to zx_excluded_prepared(zx_ep_path, zx_ep_prepared)
        set zx_ep_clean to zx_text_or(zx_ep_path, "")
        if zx_ep_clean is "" then
            give back no
        end
        if not is_list(zx_ep_prepared) then
            give back no
        end
        for each zx_ep_item in zx_ep_prepared
            if is_record(zx_ep_item) then
                set zx_ep_pat to zx_get(zx_ep_item, "pattern", "")
                if zx_ep_pat is not "" then
                    if text.contains(zx_ep_clean, zx_ep_pat) then
                        give back yes
                    end
                    if zx_glob_match(zx_ep_clean, zx_ep_pat) then
                        give back yes
                    end
                    if zx_get(zx_ep_item, "regex", no) is yes then
                        set zx_ep_regex to no
                        try
                            if regex.is_match(zx_ep_clean, zx_ep_pat) then
                                set zx_ep_regex to yes
                            end
                        catch error
                            set zx_ep_regex to no
                        end
                        if zx_ep_regex is yes then
                            give back yes
                        end
                    end
                end
            end
        end
        give back no
    end
    to zx_excluded(zx_ex_path, zx_ex_patterns)
        give back zx_excluded_prepared(zx_ex_path, zx_prepare_exclusions(zx_ex_patterns))
    end
    to zx_shell_quote(zx_sq_value, zx_sq_shell)
        set zx_sq_v to zx_text_or(zx_sq_value, "")
        if zx_sq_shell is SHELL_FISH then
            set zx_sq_v to text.replace(zx_sq_v, "\\", "\\\\")
            set zx_sq_v to text.replace(zx_sq_v, "'", "\\'")
        else
            set zx_sq_v to text.replace(zx_sq_v, "'", "'\\''")
        end
        give back "'" + zx_sq_v + "'"
    end

    // ---- Frecency entries and database normalization ---------------------
    to zx_normalize_entry(zx_ne_value)
        if not is_record(zx_ne_value) then
            give back nothing
        end
        set zx_ne_path to zx_get(zx_ne_value, "path", nothing)
        if not is_text(zx_ne_path) then
            give back nothing
        end
        set zx_ne_p to zx_ne_path
        if zx_ne_p is "" or text.contains(zx_ne_p, NUL_BYTE) or length(zx_ne_p) > MAX_PATH_LENGTH then
            give back nothing
        end
        set zx_ne_rank_raw to zx_get(zx_ne_value, "rank", 0)
        set zx_ne_rank_int to zx_int_value(zx_ne_rank_raw)
        if zx_ne_rank_int is nothing then
            give back nothing
        end
        set zx_ne_rank to zx_ne_rank_int
        if zx_ne_rank < 0 then
            set zx_ne_rank to 0
        end
        if zx_ne_rank > MAX_RANK then
            set zx_ne_rank to MAX_RANK
        end
        set zx_ne_last_raw to zx_get(zx_ne_value, "last_accessed", nothing)
        if zx_ne_last_raw is nothing then
            set zx_ne_last_raw to zx_get(zx_ne_value, "timestamp", 0)
        end
        set zx_ne_last_int to zx_int_value(zx_ne_last_raw)
        if zx_ne_last_int is nothing then
            give back nothing
        end
        set zx_ne_last to zx_ne_last_int
        if zx_ne_last < 0 then
            set zx_ne_last to 0
        end
        if zx_ne_last > MAX_SAFE_INTEGER then
            set zx_ne_last to MAX_SAFE_INTEGER
        end
        give back {path: zx_ne_p, rank: zx_ne_rank, last_accessed: zx_ne_last}
    end
    to zx_find_entry(zx_fe_entries, zx_fe_path)
        if not is_list(zx_fe_entries) then
            give back nothing
        end
        for each zx_fe_entry in zx_fe_entries
            if is_record(zx_fe_entry) then
                if zx_get(zx_fe_entry, "path", "") is zx_fe_path then
                    give back zx_fe_entry
                end
            end
        end
        give back nothing
    end
    to zx_replace_entry(zx_re_entries, zx_re_entry)
        set zx_re_out to []
        set zx_re_path to zx_get(zx_re_entry, "path", "")
        for each zx_re_current in zx_re_entries
            if zx_get(zx_re_current, "path", "") is zx_re_path then
                set zx_re_out to push(zx_re_out, zx_re_entry)
            else
                set zx_re_out to push(zx_re_out, zx_re_current)
            end
        end
        give back zx_re_out
    end
    to zx_remove_entry(zx_rm_entries, zx_rm_path)
        set zx_rm_out to []
        for each zx_rm_current in zx_rm_entries
            if zx_get(zx_rm_current, "path", "") is not zx_rm_path then
                set zx_rm_out to push(zx_rm_out, zx_rm_current)
            end
        end
        give back zx_rm_out
    end
    to zx_merge_entry(zx_me_left, zx_me_right, zx_me_mode)
        set zx_me_rank to zx_me_left.rank
        if zx_me_mode is "sum" then
            set zx_me_rank to zx_me_left.rank + zx_me_right.rank
        else
            set zx_me_rank to zx_max_num(zx_me_left.rank, zx_me_right.rank)
        end
        if zx_me_rank > MAX_RANK then
            set zx_me_rank to MAX_RANK
        end
        give back {path: zx_me_left.path, rank: zx_me_rank, last_accessed: zx_max_num(zx_me_left.last_accessed, zx_me_right.last_accessed)}
    end
    to zx_upsert_entry(zx_ue_entries, zx_ue_entry, zx_ue_mode)
        set zx_ue_out to []
        set zx_ue_found to no
        for each zx_ue_current in zx_ue_entries
            if zx_get(zx_ue_current, "path", "") is zx_ue_entry.path then
                set zx_ue_out to push(zx_ue_out, zx_merge_entry(zx_ue_current, zx_ue_entry, zx_ue_mode))
                set zx_ue_found to yes
            else
                set zx_ue_out to push(zx_ue_out, zx_ue_current)
            end
        end
        if zx_ue_found is no then
            set zx_ue_out to push(zx_ue_out, zx_ue_entry)
        end
        give back zx_ue_out
    end
    to zx_normalize_db(zx_nd_value, zx_nd_fallback_now)
        set zx_nd_raw to []
        if is_record(zx_nd_value) then
            set zx_nd_raw to zx_list_or(zx_get(zx_nd_value, "entries", []))
        else if is_list(zx_nd_value) then
            set zx_nd_raw to zx_nd_value
        end
        // Hash-map accumulation keeps normalization O(n) before the final
        // O(n log n) path sort instead of quadratic repeated upserts.
        set zx_nd_map to collections.defaultdict(nothing)
        for each zx_nd_item in zx_nd_raw
            set zx_nd_entry to zx_normalize_entry(zx_nd_item)
            if zx_nd_entry is not nothing then
                set zx_nd_existing to collections.get(zx_nd_map, zx_nd_entry.path).value
                if zx_nd_existing is nothing then
                    set zx_nd_map to collections.put(zx_nd_map, zx_nd_entry.path, zx_nd_entry)
                else
                    set zx_nd_merged to zx_merge_entry(zx_nd_existing, zx_nd_entry, "sum")
                    set zx_nd_map to collections.put(zx_nd_map, zx_nd_entry.path, zx_nd_merged)
                end
            end
        end
        set zx_nd_entries to []
        for each zx_nd_pair in zx_nd_map.entries
            set zx_nd_entries to push(zx_nd_entries, zx_nd_pair[1])
        end
        set zx_nd_entries to sort(zx_nd_entries, "path")
        if length(zx_nd_entries) > MAX_ENTRIES then
            set zx_nd_trimmed to []
            set zx_nd_i to 0
            while zx_nd_i < MAX_ENTRIES
                set zx_nd_trimmed to push(zx_nd_trimmed, zx_nd_entries[zx_nd_i])
                set zx_nd_i to zx_nd_i + 1
            end
            set zx_nd_entries to zx_nd_trimmed
        end
        set zx_nd_updated to zx_non_negative(zx_nd_fallback_now)
        for each zx_nd_entry in zx_nd_entries
            if zx_nd_entry.last_accessed > zx_nd_updated then
                set zx_nd_updated to zx_nd_entry.last_accessed
            end
        end
        give back {format: DB_FORMAT, version: DB_VERSION, updated: zx_nd_updated, entries: zx_nd_entries}
    end
    to zx_empty_db(zx_ed_now)
        give back {format: DB_FORMAT, version: DB_VERSION, updated: zx_non_negative(zx_ed_now), entries: []}
    end

    // ---- Frecency scoring, matching and ranking --------------------------
    to zx_frecency(zx_fr_entry, zx_fr_now)
        if not is_record(zx_fr_entry) then
            give back 0
        end
        set zx_fr_rank to zx_non_negative(zx_get(zx_fr_entry, "rank", 0))
        if zx_fr_rank > MAX_RANK then
            set zx_fr_rank to MAX_RANK
        end
        if zx_fr_rank is 0 then
            give back 0
        end
        set zx_fr_last to zx_non_negative(zx_get(zx_fr_entry, "last_accessed", 0))
        set zx_fr_age to zx_non_negative(zx_fr_now) - zx_fr_last
        if zx_fr_age < 0 then
            set zx_fr_age to 0
        end
        if zx_fr_age < HOUR_SECONDS then
            give back zx_fr_rank
        end
        give back zx_fr_rank / (zx_fr_age / HOUR_SECONDS)
    end
    to zx_before_entry(zx_be_left, zx_be_right, zx_be_now)
        set zx_be_lscore to zx_frecency(zx_be_left, zx_be_now)
        set zx_be_rscore to zx_frecency(zx_be_right, zx_be_now)
        if zx_be_lscore > zx_be_rscore then
            give back yes
        end
        if zx_be_lscore < zx_be_rscore then
            give back no
        end
        if zx_be_left.last_accessed > zx_be_right.last_accessed then
            give back yes
        end
        if zx_be_left.last_accessed < zx_be_right.last_accessed then
            give back no
        end
        if zx_be_left.rank > zx_be_right.rank then
            give back yes
        end
        give back no
    end
    to zx_merge_sorted_entries(zx_ms_left, zx_ms_right, zx_ms_now)
        set zx_ms_out to []
        set zx_ms_i to 0
        set zx_ms_j to 0
        while zx_ms_i < length(zx_ms_left) and zx_ms_j < length(zx_ms_right)
            if zx_before_entry(zx_ms_right[zx_ms_j], zx_ms_left[zx_ms_i], zx_ms_now) is yes then
                set zx_ms_out to push(zx_ms_out, zx_ms_right[zx_ms_j])
                set zx_ms_j to zx_ms_j + 1
            else
                set zx_ms_out to push(zx_ms_out, zx_ms_left[zx_ms_i])
                set zx_ms_i to zx_ms_i + 1
            end
        end
        while zx_ms_i < length(zx_ms_left)
            set zx_ms_out to push(zx_ms_out, zx_ms_left[zx_ms_i])
            set zx_ms_i to zx_ms_i + 1
        end
        while zx_ms_j < length(zx_ms_right)
            set zx_ms_out to push(zx_ms_out, zx_ms_right[zx_ms_j])
            set zx_ms_j to zx_ms_j + 1
        end
        give back zx_ms_out
    end
    to zx_sort_entries(zx_se_entries, zx_se_now)
        set zx_se_input to []
        if is_list(zx_se_entries) then
            for each zx_se_item in zx_se_entries
                set zx_se_input to push(zx_se_input, zx_se_item)
            end
        end
        set zx_se_base to sort(zx_se_input, "path")
        set zx_se_width to 1
        while zx_se_width < length(zx_se_base)
            set zx_se_next to []
            set zx_se_start to 0
            while zx_se_start < length(zx_se_base)
                set zx_se_mid to zx_se_start + zx_se_width
                if zx_se_mid > length(zx_se_base) then
                    set zx_se_mid to length(zx_se_base)
                end
                set zx_se_end to zx_se_start + zx_se_width * 2
                if zx_se_end > length(zx_se_base) then
                    set zx_se_end to length(zx_se_base)
                end
                set zx_se_i to zx_se_start
                set zx_se_j to zx_se_mid
                while zx_se_i < zx_se_mid and zx_se_j < zx_se_end
                    if zx_before_entry(zx_se_base[zx_se_j], zx_se_base[zx_se_i], zx_se_now) is yes then
                        set zx_se_next to push(zx_se_next, zx_se_base[zx_se_j])
                        set zx_se_j to zx_se_j + 1
                    else
                        set zx_se_next to push(zx_se_next, zx_se_base[zx_se_i])
                        set zx_se_i to zx_se_i + 1
                    end
                end
                while zx_se_i < zx_se_mid
                    set zx_se_next to push(zx_se_next, zx_se_base[zx_se_i])
                    set zx_se_i to zx_se_i + 1
                end
                while zx_se_j < zx_se_end
                    set zx_se_next to push(zx_se_next, zx_se_base[zx_se_j])
                    set zx_se_j to zx_se_j + 1
                end
                set zx_se_start to zx_se_end
            end
            set zx_se_base to zx_se_next
            set zx_se_width to zx_se_width * 2
        end
        give back zx_se_base
    end
    to zx_query_words(zx_qw_query)
        set zx_qw_text to ""
        if is_list(zx_qw_query) then
            set zx_qw_text to text.join(zx_qw_query, " ")
        else
            set zx_qw_text to zx_text_or(zx_qw_query, "")
        end
        set zx_qw_text to text.trim(zx_qw_text)
        if zx_qw_text is "" then
            give back []
        end
        set zx_qw_out to []
        for each zx_qw_part in text.split(zx_qw_text, " ")
            set zx_qw_word to text.trim(zx_qw_part)
            if zx_qw_word is not "" then
                set zx_qw_out to push(zx_qw_out, text.lowercase(zx_qw_word))
            end
        end
        give back zx_qw_out
    end
    to zx_matches_path(zx_mp_path, zx_mp_words)
        set zx_mp_hay to text.lowercase(zx_mp_path)
        for each zx_mp_word in zx_mp_words
            if text.contains(zx_mp_hay, zx_mp_word) is no then
                give back no
            end
        end
        give back yes
    end
    to zx_query_entries(zx_qe_db, zx_qe_query, zx_qe_now, zx_qe_options)
        set zx_qe_opts to zx_record_or(zx_qe_options)
        set zx_qe_patterns to zx_list_or(zx_get(zx_qe_opts, "exclusions", []))
        set zx_qe_include to zx_get(zx_qe_opts, "include_excluded", no)
        set zx_qe_words to zx_query_words(zx_qe_query)
        set zx_qe_entries to []
        for each zx_qe_entry in zx_qe_db.entries
            set zx_qe_ok to yes
            if zx_qe_include is no and zx_excluded(zx_qe_entry.path, zx_qe_patterns) is yes then
                set zx_qe_ok to no
            end
            if zx_qe_ok is yes and zx_matches_path(zx_qe_entry.path, zx_qe_words) is yes then
                set zx_qe_entries to push(zx_qe_entries, zx_qe_entry)
            end
        end
        set zx_qe_sorted to zx_sort_entries(zx_qe_entries, zx_qe_now)
        set zx_qe_out to []
        for each zx_qe_ranked in zx_qe_sorted
            set zx_qe_out to push(zx_qe_out, {path: zx_qe_ranked.path, rank: zx_qe_ranked.rank, last_accessed: zx_qe_ranked.last_accessed, score: zx_frecency(zx_qe_ranked, zx_qe_now)})
        end
        set zx_qe_limit to zx_int_or(zx_get(zx_qe_opts, "limit", 0), 0)
        if zx_qe_limit > 0 and length(zx_qe_out) > zx_qe_limit then
            set zx_qe_limited to []
            set zx_qe_i to 0
            while zx_qe_i < zx_qe_limit
                set zx_qe_limited to push(zx_qe_limited, zx_qe_out[zx_qe_i])
                set zx_qe_i to zx_qe_i + 1
            end
            set zx_qe_out to zx_qe_limited
        end
        give back zx_qe_out
    end
    to zx_resolve_query(zx_rq_db, zx_rq_query, zx_rq_now, zx_rq_options)
        set zx_rq_matches to zx_query_entries(zx_rq_db, zx_rq_query, zx_rq_now, zx_rq_options)
        if length(zx_rq_matches) is 0 then
            give back nothing
        end
        give back zx_rq_matches[0].path
    end

    // ---- Database parsing, formatting, loading, saving -------------------
    to zx_payload_to_db(zx_pd_payload, zx_pd_now)
        if is_record(zx_pd_payload) then
            if zx_get(zx_pd_payload, "format", "") is not "" then
                if zx_get(zx_pd_payload, "format", "") is not DB_FORMAT then
                    give back nothing
                end
            end
            give back zx_normalize_db(zx_pd_payload, zx_pd_now)
        end
        if is_list(zx_pd_payload) then
            give back zx_normalize_db(zx_pd_payload, zx_pd_now)
        end
        give back nothing
    end
    to zx_legacy_escape_path(zx_le_path)
        set zx_le_out to ""
        set zx_le_i to 0
        while zx_le_i < length(zx_le_path)
            set zx_le_ch to zx_char_at(zx_le_path, zx_le_i)
            if zx_le_ch is BACKSLASH_TEXT then
                set zx_le_out to zx_le_out + BACKSLASH_TEXT + BACKSLASH_TEXT
            else if zx_le_ch is NEWLINE_TEXT then
                set zx_le_out to zx_le_out + BACKSLASH_TEXT + "n"
            else if zx_le_ch is CR_TEXT then
                set zx_le_out to zx_le_out + BACKSLASH_TEXT + "r"
            else if zx_le_ch is LEGACY_SEPARATOR then
                set zx_le_out to zx_le_out + BACKSLASH_TEXT + LEGACY_SEPARATOR
            else if zx_le_i is 0 and zx_le_ch is "#" then
                set zx_le_out to zx_le_out + BACKSLASH_TEXT + "#"
            else
                set zx_le_out to zx_le_out + zx_le_ch
            end
            set zx_le_i to zx_le_i + 1
        end
        give back zx_le_out
    end
    to zx_legacy_parse_line(zx_lp_line)
        set zx_lp_fields to []
        set zx_lp_cur to ""
        set zx_lp_escaped to no
        set zx_lp_ok to yes
        set zx_lp_i to 0
        while zx_lp_i < length(zx_lp_line)
            set zx_lp_ch to zx_char_at(zx_lp_line, zx_lp_i)
            if zx_lp_escaped is yes then
                if zx_lp_ch is BACKSLASH_TEXT then
                    set zx_lp_cur to zx_lp_cur + BACKSLASH_TEXT
                else if zx_lp_ch is "n" then
                    set zx_lp_cur to zx_lp_cur + NEWLINE_TEXT
                else if zx_lp_ch is "r" then
                    set zx_lp_cur to zx_lp_cur + CR_TEXT
                else if zx_lp_ch is LEGACY_SEPARATOR then
                    set zx_lp_cur to zx_lp_cur + LEGACY_SEPARATOR
                else if zx_lp_ch is "#" then
                    set zx_lp_cur to zx_lp_cur + "#"
                else
                    set zx_lp_ok to no
                end
                set zx_lp_escaped to no
            else if zx_lp_ch is BACKSLASH_TEXT then
                set zx_lp_escaped to yes
            else if zx_lp_ch is LEGACY_SEPARATOR then
                set zx_lp_fields to push(zx_lp_fields, zx_lp_cur)
                set zx_lp_cur to ""
            else
                set zx_lp_cur to zx_lp_cur + zx_lp_ch
            end
            if zx_lp_ok is no then
                break
            end
            set zx_lp_i to zx_lp_i + 1
        end
        if zx_lp_ok is yes and zx_lp_escaped is yes then
            set zx_lp_ok to no
        end
        if zx_lp_ok is yes then
            set zx_lp_fields to push(zx_lp_fields, zx_lp_cur)
        end
        give back {ok: zx_lp_ok, fields: zx_lp_fields}
    end
    to zx_parse_legacy_db(zx_pl_text, zx_pl_now)
        if not is_text(zx_pl_text) then
            give back {ok: no, corrupt: yes, legacy: yes, db: nothing, invalid_lines: 0, message: "legacy database is not text"}
        end
        if zx_byte_length(zx_pl_text) > MAX_DB_BYTES then
            give back {ok: no, corrupt: yes, legacy: yes, db: nothing, invalid_lines: 0, message: "legacy database is too large"}
        end
        set zx_pl_lines to zx_split_lines(zx_pl_text)
        if length(zx_pl_lines) > MAX_LEGACY_LINES then
            give back {ok: no, corrupt: yes, legacy: yes, db: nothing, invalid_lines: 0, message: "legacy database has too many lines"}
        end
        set zx_pl_entries to []
        set zx_pl_invalid to 0
        for each zx_pl_raw in zx_pl_lines
            set zx_pl_line to zx_pl_raw
            if text.ends_with(zx_pl_line, CR_TEXT) then
                set zx_pl_line to text.slice(zx_pl_line, 0, length(zx_pl_line) - 1)
            end
            if zx_pl_line is "" or text.trim(zx_pl_line) is "" then
                // Ignore blank lines without trimming stored paths.
            else if text.starts_with(zx_pl_line, "#") then
                // Legacy comments are ignored only when unescaped at column 0.
            else
                set zx_pl_parsed to zx_legacy_parse_line(zx_pl_line)
                set zx_pl_valid to no
                if zx_pl_parsed.ok is yes and length(zx_pl_parsed.fields) is 3 then
                    set zx_pl_path to zx_pl_parsed.fields[0]
                    set zx_pl_rank_n to zx_int_in_range(zx_pl_parsed.fields[1], 0, MAX_RANK)
                    set zx_pl_last_n to zx_int_in_range(zx_pl_parsed.fields[2], 0, MAX_SAFE_INTEGER)
                    if zx_pl_path is not "" and text.contains(zx_pl_path, NUL_BYTE) is no and zx_pl_rank_n is not nothing and zx_pl_last_n is not nothing then
                        set zx_pl_entry to zx_normalize_entry({path: zx_pl_path, rank: zx_pl_rank_n, last_accessed: zx_pl_last_n})
                        if zx_pl_entry is not nothing then
                            set zx_pl_entries to push(zx_pl_entries, zx_pl_entry)
                            set zx_pl_valid to yes
                        end
                    end
                end
                if zx_pl_valid is no then
                    set zx_pl_invalid to zx_pl_invalid + 1
                end
            end
        end
        if zx_pl_invalid > 0 then
            give back {ok: no, corrupt: yes, legacy: yes, db: nothing, invalid_lines: zx_pl_invalid, message: "legacy database contains invalid lines"}
        end
        if length(zx_pl_entries) > MAX_ENTRIES then
            give back {ok: no, corrupt: yes, legacy: yes, db: nothing, invalid_lines: 0, message: "legacy database has too many entries"}
        end
        give back {ok: yes, corrupt: no, legacy: yes, db: zx_normalize_db(zx_pl_entries, zx_pl_now), invalid_lines: 0, message: ""}
    end
    to zx_parse_database(zx_pdb_text, zx_pdb_now)
        if not is_text(zx_pdb_text) then
            give back {ok: no, corrupt: yes, legacy: no, db: nothing, invalid_lines: 0, message: "database is not text"}
        end
        if zx_byte_length(zx_pdb_text) > MAX_DB_BYTES then
            give back {ok: no, corrupt: yes, legacy: no, db: nothing, invalid_lines: 0, message: "database is too large"}
        end
        set zx_pdb_clean to text.trim(zx_pdb_text)
        if zx_pdb_clean is "" then
            give back {ok: yes, corrupt: no, legacy: no, db: zx_empty_db(zx_pdb_now), invalid_lines: 0, message: ""}
        end
        set zx_pdb_lines to zx_split_lines(zx_pdb_text)
        set zx_pdb_header to text.trim(zx_pdb_lines[0])
        if text.starts_with(zx_pdb_header, DB_FORMAT) then
            if regex.is_match(zx_pdb_header, "^app-zoxide-db [0-9]+ [0-9a-f]+$") is no then
                give back {ok: no, corrupt: yes, legacy: no, db: nothing, invalid_lines: 0, message: "database header is malformed"}
            end
            set zx_pdb_nl to text.index_of(zx_pdb_text, "\n")
            if zx_pdb_nl is nothing then
                give back {ok: no, corrupt: yes, legacy: no, db: nothing, invalid_lines: 0, message: "database body is missing"}
            end
            set zx_pdb_body to text.trim(text.slice(zx_pdb_text, zx_pdb_nl + 1, length(zx_pdb_text) - zx_pdb_nl - 1))
            set zx_pdb_rest to text.slice(zx_pdb_header, length(DB_FORMAT) + 1, length(zx_pdb_header) - length(DB_FORMAT) - 1)
            set zx_pdb_gap to text.index_of(zx_pdb_rest, " ")
            set zx_pdb_version to text.slice(zx_pdb_rest, 0, zx_pdb_gap)
            set zx_pdb_checksum to text.slice(zx_pdb_rest, zx_pdb_gap + 1, length(zx_pdb_rest) - zx_pdb_gap - 1)
            if hash.sha256(zx_pdb_body) is not zx_pdb_checksum then
                // Never trust or expose payload bytes from a checksum mismatch.
                give back {ok: no, corrupt: yes, legacy: no, db: nothing, invalid_lines: 0, message: "database checksum does not match"}
            end
            set zx_pdb_payload to nothing
            try
                set zx_pdb_payload to json.parse(zx_pdb_body)
            catch error
                set zx_pdb_payload to nothing
            end
            set zx_pdb_db to nothing
            if zx_pdb_payload is not nothing then
                set zx_pdb_db to zx_payload_to_db(zx_pdb_payload, zx_pdb_now)
            end
            if zx_pdb_db is nothing then
                give back {ok: no, corrupt: yes, legacy: no, db: nothing, invalid_lines: 0, message: "database payload is invalid"}
            end
            if zx_pdb_version is not to_text(DB_VERSION) then
                set zx_pdb_db to zx_normalize_db(zx_pdb_db, zx_pdb_now)
            end
            give back {ok: yes, corrupt: no, legacy: no, db: zx_pdb_db, invalid_lines: 0, message: ""}
        end
        if text.starts_with(zx_pdb_clean, "{") or text.starts_with(zx_pdb_clean, "[") then
            set zx_pdb_payload to nothing
            try
                set zx_pdb_payload to json.parse(zx_pdb_clean)
            catch error
                set zx_pdb_payload to nothing
            end
            if zx_pdb_payload is not nothing then
                set zx_pdb_db to zx_payload_to_db(zx_pdb_payload, zx_pdb_now)
                if zx_pdb_db is not nothing then
                    give back {ok: yes, corrupt: no, legacy: yes, db: zx_pdb_db, invalid_lines: 0, message: ""}
                end
            end
            give back {ok: no, corrupt: yes, legacy: no, db: nothing, invalid_lines: 0, message: "database JSON is invalid"}
        end
        give back zx_parse_legacy_db(zx_pdb_text, zx_pdb_now)
    end
    to zx_format_database(zx_fd_db)
        set zx_fd_norm to zx_normalize_db(zx_fd_db, 0)
        set zx_fd_body to json.stringify({format: DB_FORMAT, version: DB_VERSION, updated: zx_fd_norm.updated, entries: zx_fd_norm.entries})
        set zx_fd_checksum to hash.sha256(zx_fd_body)
        give back DB_FORMAT + " " + to_text(DB_VERSION) + " " + zx_fd_checksum + "\n" + zx_fd_body + "\n"
    end
    to zx_format_legacy_database(zx_fl_db)
        set zx_fl_norm to zx_normalize_db(zx_fl_db, 0)
        set zx_fl_lines to []
        for each zx_fl_entry in zx_fl_norm.entries
            set zx_fl_lines to push(zx_fl_lines, zx_legacy_escape_path(zx_fl_entry.path) + LEGACY_SEPARATOR + to_text(zx_fl_entry.rank) + LEGACY_SEPARATOR + to_text(zx_fl_entry.last_accessed))
        end
        give back text.join(zx_fl_lines, "\n")
    end
    to zx_load_database(zx_ld_path)
        if not is_text(zx_ld_path) or zx_ld_path is "" then
            give back {ok: no, missing: no, corrupt: no, invalid_path: yes, legacy: no, db: nothing, path: "", raw: "", message: "database path must be text"}
        end
        set zx_ld_target to zx_resolve_target_path(zx_ld_path)
        if zx_ld_target.ok is no then
            give back {ok: no, missing: no, corrupt: no, invalid_path: yes, legacy: no, db: nothing, path: zx_ld_target.path, raw: "", message: zx_ld_target.message}
        end
        set zx_ld_path to zx_ld_target.path
        if zx_ld_target.exists is no then
            give back {ok: no, missing: yes, corrupt: no, invalid_path: no, legacy: no, db: nothing, path: zx_ld_path, raw: "", message: "database not found"}
        end
        set zx_ld_size to zx_number_or(zx_get(zx_ld_target.stat, "size", 0), 0)
        if zx_ld_size > MAX_DB_BYTES then
            give back {ok: no, missing: no, corrupt: yes, invalid_path: no, legacy: no, db: nothing, path: zx_ld_path, raw: "", message: "database is too large"}
        end
        set zx_ld_text to ""
        try
            set zx_ld_text to files.read(zx_ld_path)
        catch error of Error zx_ld_problem
            give back {ok: no, missing: no, corrupt: yes, invalid_path: no, legacy: no, db: nothing, path: zx_ld_path, raw: "", message: "cannot read database: " + zx_ld_problem.message}
        end
        if zx_byte_length(zx_ld_text) > MAX_DB_BYTES then
            give back {ok: no, missing: no, corrupt: yes, invalid_path: no, legacy: no, db: nothing, path: zx_ld_path, raw: "", message: "database is too large"}
        end
        set zx_ld_parsed to zx_parse_database(zx_ld_text, 0)
        set zx_ld_parsed.path to zx_ld_path
        set zx_ld_parsed.raw to zx_ld_text
        set zx_ld_parsed.missing to no
        set zx_ld_parsed.invalid_path to no
        give back zx_ld_parsed
    end
    to zx_write_text_atomic(zx_wa_path, zx_wa_text, zx_wa_token)
        if not is_text(zx_wa_text) then
            give back {ok: no, path: zx_text_or(zx_wa_path, ""), message: "file content must be text"}
        end
        set zx_wa_target to zx_resolve_target_path(zx_wa_path)
        if zx_wa_target.ok is no then
            give back {ok: no, path: zx_text_or(zx_wa_path, ""), message: zx_wa_target.message}
        end
        set zx_wa_path to zx_wa_target.path
        set zx_wa_token to zx_effective_token(zx_wa_token)
        set zx_wa_temp to zx_wa_path + ".tmp." + zx_wa_token
        if zx_lstat_safe(zx_wa_temp) is not nothing then
            give back {ok: no, path: zx_wa_path, message: "temporary file already exists: " + zx_wa_temp}
        end
        set zx_wa_created to no
        try
            if files.create_exclusive(zx_wa_temp, zx_wa_text) is yes then
                set zx_wa_created to yes
            end
        catch error of Error zx_wa_write_problem
            zx_remove_quiet(zx_wa_temp)
            give back {ok: no, path: zx_wa_path, message: "cannot write " + zx_wa_path + ": " + zx_wa_write_problem.message}
        end
        if zx_wa_created is no then
            give back {ok: no, path: zx_wa_path, message: "cannot create temporary file for " + zx_wa_path}
        end
        try
            files.rename(zx_wa_temp, zx_wa_path)
        catch error of Error zx_wa_rename_problem
            zx_remove_quiet(zx_wa_temp)
            give back {ok: no, path: zx_wa_path, message: "cannot replace " + zx_wa_path + ": " + zx_wa_rename_problem.message}
        end
        give back {ok: yes, path: zx_wa_path, message: ""}
    end
    to zx_merge_databases(zx_md_disk, zx_md_incoming, zx_md_base, zx_md_deletions)
        set zx_md_map to collections.defaultdict(nothing)
        for each zx_md_disk_entry in zx_md_disk.entries
            set zx_md_norm to zx_normalize_entry(zx_md_disk_entry)
            if zx_md_norm is not nothing then
                set zx_md_map to collections.put(zx_md_map, zx_md_norm.path, zx_md_norm)
            end
        end
        set zx_md_base_map to collections.defaultdict(nothing)
        set zx_md_has_base to is_record(zx_md_base)
        if zx_md_has_base is yes then
            for each zx_md_base_entry in zx_md_base.entries
                set zx_md_base_norm to zx_normalize_entry(zx_md_base_entry)
                if zx_md_base_norm is not nothing then
                    set zx_md_base_map to collections.put(zx_md_base_map, zx_md_base_norm.path, zx_md_base_norm)
                end
            end
        end
        for each zx_md_incoming_entry in zx_md_incoming.entries
            set zx_md_inc to zx_normalize_entry(zx_md_incoming_entry)
            if zx_md_inc is not nothing then
                set zx_md_existing to collections.get(zx_md_map, zx_md_inc.path).value
                if zx_md_existing is nothing then
                    set zx_md_map to collections.put(zx_md_map, zx_md_inc.path, zx_md_inc)
                else
                    set zx_md_new_rank to zx_md_existing.rank
                    if zx_md_has_base is yes then
                        set zx_md_base_entry to collections.get(zx_md_base_map, zx_md_inc.path).value
                        if zx_md_base_entry is nothing then
                            set zx_md_new_rank to zx_md_existing.rank + zx_md_inc.rank
                        else
                            set zx_md_new_rank to zx_md_existing.rank + (zx_md_inc.rank - zx_md_base_entry.rank)
                        end
                    else
                        set zx_md_new_rank to zx_max_num(zx_md_existing.rank, zx_md_inc.rank)
                    end
                    if zx_md_new_rank < 0 then
                        set zx_md_new_rank to 0
                    end
                    if zx_md_new_rank > MAX_RANK then
                        set zx_md_new_rank to MAX_RANK
                    end
                    set zx_md_new_last to zx_max_num(zx_md_existing.last_accessed, zx_md_inc.last_accessed)
                    set zx_md_merged to {path: zx_md_inc.path, rank: zx_md_new_rank, last_accessed: zx_md_new_last}
                    set zx_md_map to collections.put(zx_md_map, zx_md_inc.path, zx_md_merged)
                end
            end
        end
        set zx_md_deleted_map to collections.defaultdict(no)
        for each zx_md_deleted in zx_md_deletions
            if is_text(zx_md_deleted) then
                set zx_md_deleted_map to collections.put(zx_md_deleted_map, zx_md_deleted, yes)
            end
        end
        set zx_md_out to []
        for each zx_md_pair in zx_md_map.entries
            if collections.get(zx_md_deleted_map, zx_md_pair[0]).value is not yes then
                set zx_md_out to push(zx_md_out, zx_md_pair[1])
            end
        end
        give back zx_normalize_db(zx_md_out, 0)
    end
    to zx_save_database_inner(zx_si_db, zx_si_path, zx_si_opts, zx_si_token, zx_si_now)
        set zx_si_incoming to zx_normalize_db(zx_si_db, zx_si_now)
        set zx_si_current to nothing
        set zx_si_current_text to ""
        set zx_si_existed to no
        set zx_si_loaded to zx_load_database(zx_si_path)
        if zx_si_loaded.invalid_path is yes then
            give back {ok: no, path: zx_si_path, bytes: 0, checksum: "", backup: "", merged: no, message: zx_si_loaded.message}
        end
        if zx_si_loaded.missing is no then
            set zx_si_existed to yes
            if zx_si_loaded.db is not nothing then
                set zx_si_current to zx_si_loaded.db
            end
            if is_text(zx_get(zx_si_loaded, "raw", "")) then
                set zx_si_current_text to zx_get(zx_si_loaded, "raw", "")
            end
        end
        set zx_si_result to zx_si_incoming
        set zx_si_merged to no
        if zx_get(zx_si_opts, "merge", yes) is not no and zx_si_current is not nothing then
            set zx_si_result to zx_merge_databases(zx_si_current, zx_si_incoming, zx_get(zx_si_opts, "base", nothing), zx_list_or(zx_get(zx_si_opts, "deletions", [])))
            set zx_si_merged to yes
        end
        set zx_si_backup to zx_si_path + BACKUP_SUFFIX
        set zx_si_wrote_backup to no
        if zx_get(zx_si_opts, "backup", yes) is not no and zx_si_existed is yes and zx_si_current_text is not "" and zx_si_loaded.ok is yes then
            set zx_si_backup_write to zx_write_text_atomic(zx_si_backup, zx_si_current_text, zx_si_token)
            if zx_si_backup_write.ok is no then
                give back {ok: no, path: zx_si_path, bytes: 0, checksum: "", backup: "", merged: zx_si_merged, message: "cannot write database backup: " + zx_si_backup_write.message}
            end
            set zx_si_wrote_backup to yes
        end
        set zx_si_text to zx_format_database(zx_si_result)
        if zx_byte_length(zx_si_text) > MAX_DB_BYTES then
            give back {ok: no, path: zx_si_path, bytes: 0, checksum: "", backup: "", merged: zx_si_merged, message: "database is too large to write"}
        end
        set zx_si_write to zx_write_text_atomic(zx_si_path, zx_si_text, zx_si_token)
        if zx_si_write.ok is no then
            give back {ok: no, path: zx_si_path, bytes: 0, checksum: "", backup: "", merged: zx_si_merged, message: zx_si_write.message}
        end
        set zx_si_body to json.stringify({format: DB_FORMAT, version: DB_VERSION, updated: zx_si_result.updated, entries: zx_si_result.entries})
        give back {ok: yes, path: zx_si_path, bytes: zx_byte_length(zx_si_text), checksum: hash.sha256(zx_si_body), backup: zx_si_backup, wrote_backup: zx_si_wrote_backup, merged: zx_si_merged, message: ""}
    end
    to zx_save_database(zx_sd_db, zx_sd_path, zx_sd_options)
        set zx_sd_opts to zx_record_or(zx_sd_options)
        if not is_text(zx_sd_path) or zx_sd_path is "" then
            give back {ok: no, path: "", bytes: 0, checksum: "", backup: "", merged: no, message: "database path must be text"}
        end
        set zx_sd_now to zx_int_in_range(zx_get(zx_sd_opts, "now", 0), 0, MAX_SAFE_INTEGER)
        if zx_sd_now is nothing then
            give back {ok: no, path: zx_sd_path, bytes: 0, checksum: "", backup: "", merged: no, message: "invalid database timestamp"}
        end
        set zx_sd_target to zx_resolve_target_path(zx_sd_path)
        if zx_sd_target.ok is no then
            give back {ok: no, path: zx_text_or(zx_sd_path, ""), bytes: 0, checksum: "", backup: "", merged: no, message: zx_sd_target.message}
        end
        set zx_sd_path to zx_sd_target.path
        set zx_sd_token to zx_effective_token(zx_text_or(zx_get(zx_sd_opts, "token", ""), ""))
        set zx_sd_lock_path to zx_sd_path + LOCK_SUFFIX
        set zx_sd_lock to zx_acquire_lock(zx_sd_lock_path, zx_sd_token)
        if zx_sd_lock.ok is no then
            give back {ok: no, path: zx_sd_path, bytes: 0, checksum: "", backup: "", merged: no, message: zx_sd_lock.message}
        end
        set zx_sd_result to zx_save_database_inner(zx_sd_db, zx_sd_path, zx_sd_opts, zx_sd_lock.token, zx_sd_now)
        zx_release_lock(zx_sd_lock)
        give back zx_sd_result
    end
    to zx_quarantine(zx_qu_path, zx_qu_raw, zx_qu_token)
        set zx_qu_target_info to zx_resolve_target_path(zx_qu_path)
        if zx_qu_target_info.ok is no or zx_qu_target_info.exists is no then
            give back ""
        end
        set zx_qu_path to zx_qu_target_info.path
        set zx_qu_token to zx_effective_token(zx_qu_token)
        set zx_qu_target to zx_qu_path + CORRUPT_SUFFIX + zx_qu_token
        if zx_lstat_safe(zx_qu_target) is not nothing then
            set zx_qu_target to zx_qu_path + CORRUPT_SUFFIX + zx_unique_token()
        end
        try
            files.rename(zx_qu_path, zx_qu_target)
            give back zx_qu_target
        catch zx_qu_rename_problem
            set zx_qu_copy_text to zx_qu_raw
            if not is_text(zx_qu_copy_text) then
                try
                    set zx_qu_copy_text to files.read(zx_qu_path)
                catch zx_qu_read_problem
                    give back ""
                end
            end
            try
                if files.create_exclusive(zx_qu_target, zx_qu_copy_text) is no then
                    give back ""
                end
                zx_remove_quiet(zx_qu_path)
                give back zx_qu_target
            catch zx_qu_copy_problem
                zx_remove_quiet(zx_qu_target)
                give back ""
            end
        end
    end
    to zx_open_database(zx_op_path, zx_op_options)
        set zx_op_opts to zx_record_or(zx_op_options)
        if not is_text(zx_op_path) or zx_op_path is "" then
            set zx_op_path to zx_option_db_path(zx_op_opts)
        end
        set zx_op_token to zx_effective_token(zx_text_or(zx_get(zx_op_opts, "token", ""), ""))
        set zx_op_now to zx_int_in_range(zx_get(zx_op_opts, "now", 0), 0, MAX_SAFE_INTEGER)
        if zx_op_now is nothing then
            give back {ok: no, missing: no, corrupt: no, recovered: no, legacy: no, migrated: no, db: nothing, path: zx_op_path, quarantine: "", backup: "", source: "error", message: "invalid database timestamp", saved: nothing}
        end
        set zx_op_loaded to zx_load_database(zx_op_path)
        set zx_op_path to zx_get(zx_op_loaded, "path", zx_op_path)
        if zx_get(zx_op_loaded, "invalid_path", no) is yes then
            give back {ok: no, missing: no, corrupt: no, recovered: no, legacy: no, migrated: no, db: nothing, path: zx_op_path, quarantine: "", backup: "", source: "error", message: zx_op_loaded.message, saved: nothing}
        end
        if zx_op_loaded.ok is yes then
            if zx_op_loaded.legacy is yes and zx_get(zx_op_opts, "migrate", yes) is not no then
                set zx_op_saved to zx_save_database(zx_op_loaded.db, zx_op_path, {merge: no, backup: yes, token: zx_op_token, now: zx_op_now})
                if zx_op_saved.ok is no then
                    give back {ok: no, missing: no, corrupt: no, recovered: no, legacy: yes, migrated: no, db: zx_op_loaded.db, path: zx_op_path, quarantine: "", backup: zx_get(zx_op_saved, "backup", ""), source: "legacy", message: "cannot migrate legacy database: " + zx_op_saved.message, saved: zx_op_saved}
                end
                give back {ok: yes, missing: no, corrupt: no, recovered: no, legacy: yes, migrated: yes, db: zx_op_loaded.db, path: zx_op_path, quarantine: "", backup: zx_op_saved.backup, source: "legacy", message: zx_op_loaded.message, saved: zx_op_saved}
            end
            give back {ok: yes, missing: no, corrupt: no, recovered: no, legacy: zx_op_loaded.legacy, migrated: no, db: zx_op_loaded.db, path: zx_op_path, quarantine: "", backup: "", source: "database", message: zx_op_loaded.message, saved: nothing}
        end
        if zx_op_loaded.missing is yes then
            give back {ok: yes, missing: yes, corrupt: no, recovered: no, legacy: no, migrated: no, db: zx_empty_db(zx_op_now), path: zx_op_path, quarantine: "", backup: "", source: "empty", message: "", saved: nothing}
        end
        set zx_op_quarantine to zx_quarantine(zx_op_path, zx_get(zx_op_loaded, "raw", ""), zx_op_token)
        if zx_op_quarantine is "" then
            give back {ok: no, missing: no, corrupt: yes, recovered: no, legacy: no, migrated: no, db: nothing, path: zx_op_path, quarantine: "", backup: "", source: "corrupt", message: "cannot quarantine corrupt database: " + zx_op_loaded.message, saved: nothing}
        end
        set zx_op_backup_path to zx_op_path + BACKUP_SUFFIX
        set zx_op_backup_loaded to zx_load_database(zx_op_backup_path)
        if zx_get(zx_op_backup_loaded, "invalid_path", no) is no and zx_op_backup_loaded.ok is yes then
            set zx_op_saved to zx_save_database(zx_op_backup_loaded.db, zx_op_path, {merge: no, backup: no, token: zx_op_token, now: zx_op_now})
            if zx_op_saved.ok is no then
                give back {ok: no, missing: no, corrupt: yes, recovered: no, legacy: zx_op_backup_loaded.legacy, migrated: no, db: zx_op_backup_loaded.db, path: zx_op_path, quarantine: zx_op_quarantine, backup: zx_op_backup_path, source: "backup", message: "cannot restore database backup: " + zx_op_saved.message, saved: zx_op_saved}
            end
            give back {ok: yes, missing: no, corrupt: yes, recovered: yes, legacy: zx_op_backup_loaded.legacy, migrated: no, db: zx_op_backup_loaded.db, path: zx_op_path, quarantine: zx_op_quarantine, backup: zx_op_backup_path, source: "backup", message: "restored database backup after: " + zx_op_loaded.message, saved: zx_op_saved}
        end
        // Unverified or unparseable payloads are quarantined, never salvaged.
        set zx_op_empty to zx_empty_db(zx_op_now)
        set zx_op_saved to zx_save_database(zx_op_empty, zx_op_path, {merge: no, backup: no, token: zx_op_token, now: zx_op_now})
        if zx_op_saved.ok is no then
            give back {ok: no, missing: no, corrupt: yes, recovered: no, legacy: no, migrated: no, db: zx_op_empty, path: zx_op_path, quarantine: zx_op_quarantine, backup: "", source: "empty", message: "cannot rebuild database: " + zx_op_saved.message, saved: zx_op_saved}
        end
        give back {ok: yes, missing: no, corrupt: yes, recovered: no, legacy: no, migrated: no, db: zx_op_empty, path: zx_op_path, quarantine: zx_op_quarantine, backup: "", source: "empty", message: "quarantined corrupt database after: " + zx_op_loaded.message, saved: zx_op_saved}
    end

    // ---- Visits and persistent updates -----------------------------------
    to zx_add_visit(zx_av_db, zx_av_path, zx_av_now, zx_av_options)
        set zx_av_opts to zx_record_or(zx_av_options)
        set zx_av_now_i to zx_int_in_range(zx_av_now, 0, MAX_SAFE_INTEGER)
        if zx_av_now_i is nothing then
            give back {ok: no, excluded: no, db: zx_normalize_db(zx_av_db, 0), entry: nothing, score: 0, message: "invalid visit timestamp"}
        end
        set zx_av_norm to zx_normalize_db(zx_av_db, zx_av_now_i)
        set zx_av_clean to zx_normalize_path(zx_av_path, zx_av_opts)
        if zx_av_clean is "" then
            give back {ok: no, excluded: no, db: zx_av_norm, entry: nothing, score: 0, message: "absolute directory path is required"}
        end
        set zx_av_patterns to zx_list_or(zx_get(zx_av_opts, "exclusions", []))
        if zx_excluded(zx_av_clean, zx_av_patterns) then
            give back {ok: yes, excluded: yes, db: zx_av_norm, entry: nothing, score: 0, message: "directory is excluded"}
        end
        set zx_av_now to zx_av_now_i
        set zx_av_increment to zx_int_in_range(zx_get(zx_av_opts, "increment", DEFAULT_SCORE_INCREMENT), 1, MAX_RANK)
        if zx_av_increment is nothing then
            give back {ok: no, excluded: no, db: zx_av_norm, entry: nothing, score: 0, message: "invalid score increment"}
        end
        set zx_av_existing to zx_find_entry(zx_av_norm.entries, zx_av_clean)
        set zx_av_entries to zx_av_norm.entries
        if zx_av_existing is nothing then
            set zx_av_entries to zx_upsert_entry(zx_av_entries, {path: zx_av_clean, rank: zx_av_increment, last_accessed: zx_av_now}, "max")
        else
            set zx_av_entries to zx_upsert_entry(zx_av_entries, {path: zx_av_clean, rank: zx_av_existing.rank + zx_av_increment, last_accessed: zx_av_now}, "max")
        end
        set zx_av_newdb to zx_normalize_db({format: DB_FORMAT, version: DB_VERSION, updated: zx_av_now, entries: zx_av_entries}, zx_av_now)
        set zx_av_entry to zx_find_entry(zx_av_newdb.entries, zx_av_clean)
        give back {ok: yes, excluded: no, db: zx_av_newdb, entry: zx_av_entry, score: zx_frecency(zx_av_entry, zx_av_now), message: ""}
    end
    to zx_add_persistent(zx_ap_path, zx_ap_options)
        set zx_ap_opts to zx_record_or(zx_ap_options)
        set zx_ap_db_path to zx_option_db_path(zx_ap_opts)
        set zx_ap_now to zx_int_in_range(zx_get(zx_ap_opts, "now", 0), 0, MAX_SAFE_INTEGER)
        if zx_ap_now is nothing then
            give back {ok: no, excluded: no, db: nothing, entry: nothing, score: 0, saved: nothing, message: "invalid visit timestamp"}
        end
        set zx_ap_token to zx_effective_token(zx_text_or(zx_get(zx_ap_opts, "token", ""), ""))
        set zx_ap_opened to zx_open_database(zx_ap_db_path, {now: zx_ap_now, token: zx_ap_token, migrate: yes})
        if zx_ap_opened.ok is no then
            give back {ok: no, excluded: no, db: nothing, entry: nothing, score: 0, saved: nothing, message: zx_ap_opened.message}
        end
        set zx_ap_base to zx_ap_opened.db
        set zx_ap_added to zx_add_visit(zx_ap_base, zx_ap_path, zx_ap_now, zx_ap_opts)
        if zx_ap_added.ok is no then
            give back {ok: no, excluded: no, db: zx_ap_base, entry: nothing, score: 0, saved: nothing, message: zx_ap_added.message}
        end
        if zx_ap_added.excluded is yes then
            give back {ok: yes, excluded: yes, db: zx_ap_base, entry: nothing, score: 0, saved: nothing, message: zx_ap_added.message}
        end
        set zx_ap_saved to zx_save_database(zx_ap_added.db, zx_ap_db_path, {merge: yes, base: zx_ap_base, token: zx_ap_token, now: zx_ap_now, backup: yes})
        if zx_ap_saved.ok is no then
            give back {ok: no, excluded: no, db: zx_ap_added.db, entry: zx_ap_added.entry, score: zx_ap_added.score, saved: zx_ap_saved, message: zx_ap_saved.message}
        end
        give back {ok: yes, excluded: no, db: zx_ap_added.db, entry: zx_ap_added.entry, score: zx_ap_added.score, saved: zx_ap_saved, message: zx_ap_opened.message}
    end
    to zx_remove_persistent(zx_rp_path, zx_rp_options)
        set zx_rp_opts to zx_record_or(zx_rp_options)
        set zx_rp_db_path to zx_option_db_path(zx_rp_opts)
        set zx_rp_now to zx_int_in_range(zx_get(zx_rp_opts, "now", 0), 0, MAX_SAFE_INTEGER)
        if zx_rp_now is nothing then
            give back {ok: no, removed: no, db: nothing, saved: nothing, message: "invalid visit timestamp"}
        end
        set zx_rp_token to zx_effective_token(zx_text_or(zx_get(zx_rp_opts, "token", ""), ""))
        set zx_rp_clean to zx_normalize_path(zx_rp_path, zx_rp_opts)
        if zx_rp_clean is "" then
            give back {ok: no, removed: no, db: nothing, saved: nothing, message: "absolute directory path is required"}
        end
        set zx_rp_opened to zx_open_database(zx_rp_db_path, {now: zx_rp_now, token: zx_rp_token, migrate: yes})
        if zx_rp_opened.ok is no then
            give back {ok: no, removed: no, db: nothing, saved: nothing, message: zx_rp_opened.message}
        end
        set zx_rp_base to zx_rp_opened.db
        set zx_rp_existing to zx_find_entry(zx_rp_base.entries, zx_rp_clean)
        if zx_rp_existing is nothing then
            give back {ok: yes, removed: no, db: zx_rp_base, saved: nothing, message: "directory is not in the database"}
        end
        set zx_rp_entries to zx_remove_entry(zx_rp_base.entries, zx_rp_clean)
        set zx_rp_newdb to zx_normalize_db({format: DB_FORMAT, version: DB_VERSION, updated: zx_rp_now, entries: zx_rp_entries}, zx_rp_now)
        set zx_rp_saved to zx_save_database(zx_rp_newdb, zx_rp_db_path, {merge: yes, base: zx_rp_base, deletions: [zx_rp_clean], token: zx_rp_token, now: zx_rp_now, backup: yes})
        if zx_rp_saved.ok is no then
            give back {ok: no, removed: no, db: zx_rp_newdb, saved: zx_rp_saved, message: zx_rp_saved.message}
        end
        give back {ok: yes, removed: yes, db: zx_rp_newdb, saved: zx_rp_saved, message: ""}
    end
    to zx_import_database(zx_id_file, zx_id_options)
        set zx_id_opts to zx_record_or(zx_id_options)
        set zx_id_db_path to zx_option_db_path(zx_id_opts)
        set zx_id_now to zx_int_in_range(zx_get(zx_id_opts, "now", 0), 0, MAX_SAFE_INTEGER)
        if zx_id_now is nothing then
            give back {ok: no, imported: 0, db: nothing, saved: nothing, message: "invalid import timestamp"}
        end
        set zx_id_token to zx_effective_token(zx_text_or(zx_get(zx_id_opts, "token", ""), ""))
        set zx_id_loaded to zx_load_database(zx_id_file)
        if zx_id_loaded.db is nothing then
            give back {ok: no, imported: 0, db: nothing, saved: nothing, message: zx_id_loaded.message}
        end
        set zx_id_opened to zx_open_database(zx_id_db_path, {now: zx_id_now, token: zx_id_token, migrate: yes})
        if zx_id_opened.ok is no then
            give back {ok: no, imported: 0, db: nothing, saved: nothing, message: zx_id_opened.message}
        end
        set zx_id_current to zx_id_opened.db
        set zx_id_entries to zx_id_current.entries
        for each zx_id_entry in zx_id_loaded.db.entries
            set zx_id_entries to push(zx_id_entries, zx_id_entry)
        end
        set zx_id_imported to length(zx_id_loaded.db.entries)
        set zx_id_newdb to zx_normalize_db({format: DB_FORMAT, version: DB_VERSION, updated: zx_id_now, entries: zx_id_entries}, zx_id_now)
        set zx_id_saved to zx_save_database(zx_id_newdb, zx_id_db_path, {merge: yes, base: zx_id_current, token: zx_id_token, now: zx_id_now, backup: yes})
        if zx_id_saved.ok is no then
            give back {ok: no, imported: zx_id_imported, db: zx_id_newdb, saved: zx_id_saved, message: zx_id_saved.message}
        end
        give back {ok: yes, imported: zx_id_imported, db: zx_id_newdb, saved: zx_id_saved, message: zx_id_loaded.message}
    end
    to zx_export_database(zx_xd_db, zx_xd_file, zx_xd_options)
        set zx_xd_opts to zx_record_or(zx_xd_options)
        if not is_text(zx_xd_file) or zx_xd_file is "" then
            give back {ok: no, path: "", bytes: 0, message: "export path must be text"}
        end
        set zx_xd_token to zx_effective_token(zx_text_or(zx_get(zx_xd_opts, "token", ""), ""))
        set zx_xd_text to zx_format_legacy_database(zx_xd_db)
        set zx_xd_write to zx_write_text_atomic(zx_xd_file, zx_xd_text, zx_xd_token)
        if zx_xd_write.ok is no then
            give back {ok: no, path: zx_xd_write.path, bytes: 0, message: zx_xd_write.message}
        end
        give back {ok: yes, path: zx_xd_write.path, bytes: zx_byte_length(zx_xd_text), message: ""}
    end

    // ---- Interactive picker ----------------------------------------------
    to zx_picker_copy_entry(zx_pce_entry)
        if not is_record(zx_pce_entry) then
            give back nothing
        end
        if not is_text(zx_get(zx_pce_entry, "path", nothing)) then
            give back nothing
        end
        set zx_pce_path to zx_get(zx_pce_entry, "path", "")
        if zx_pce_path is "" then
            give back nothing
        end
        set zx_pce_rank to zx_int_in_range(zx_get(zx_pce_entry, "rank", 0), 0, MAX_RANK)
        if zx_pce_rank is nothing then
            set zx_pce_rank to 0
        end
        set zx_pce_last to zx_int_in_range(zx_get(zx_pce_entry, "last_accessed", 0), 0, MAX_SAFE_INTEGER)
        if zx_pce_last is nothing then
            set zx_pce_last to 0
        end
        give back {path: zx_pce_path, rank: zx_pce_rank, last_accessed: zx_pce_last}
    end
    to zx_picker_clone_state(zx_pcs_state)
        set zx_pcs_src to zx_record_or(zx_pcs_state)
        set zx_pcs_entries to []
        for each zx_pcs_entry in zx_list_or(zx_get(zx_pcs_src, "entries", []))
            set zx_pcs_copy to zx_picker_copy_entry(zx_pcs_entry)
            if zx_pcs_copy is not nothing then
                set zx_pcs_entries to push(zx_pcs_entries, zx_pcs_copy)
            end
        end
        set zx_pcs_filtered to []
        for each zx_pcs_entry in zx_list_or(zx_get(zx_pcs_src, "filtered", []))
            set zx_pcs_copy to zx_picker_copy_entry(zx_pcs_entry)
            if zx_pcs_copy is not nothing then
                set zx_pcs_filtered to push(zx_pcs_filtered, zx_pcs_copy)
            end
        end
        set zx_pcs_query to zx_text_or(zx_get(zx_pcs_src, "query", ""), "")
        set zx_pcs_cursor to zx_int_in_range(zx_get(zx_pcs_src, "cursor", 0), 0, MAX_ENTRIES)
        if zx_pcs_cursor is nothing then
            set zx_pcs_cursor to 0
        end
        if zx_pcs_cursor > length(zx_pcs_filtered) then
            set zx_pcs_cursor to 0
        end
        set zx_pcs_now to zx_int_in_range(zx_get(zx_pcs_src, "now", 0), 0, MAX_SAFE_INTEGER)
        if zx_pcs_now is nothing then
            set zx_pcs_now to 0
        end
        set zx_pcs_selected to zx_get(zx_pcs_src, "selected", nothing)
        if not is_text(zx_pcs_selected) then
            set zx_pcs_selected to nothing
        end
        give back {entries: zx_pcs_entries, filtered: zx_pcs_filtered, query: zx_pcs_query, cursor: zx_pcs_cursor, now: zx_pcs_now, selected: zx_pcs_selected, done: zx_get(zx_pcs_src, "done", no) is yes, cancelled: zx_get(zx_pcs_src, "cancelled", no) is yes, message: zx_text_or(zx_get(zx_pcs_src, "message", ""), "")}
    end
    to zx_picker_refilter(zx_pr_state)
        set zx_pr_state to zx_picker_clone_state(zx_pr_state)
        set zx_pr_words to zx_query_words(zx_pr_state.query)
        set zx_pr_matched to []
        for each zx_pr_entry in zx_pr_state.entries
            if zx_matches_path(zx_pr_entry.path, zx_pr_words) then
                set zx_pr_matched to push(zx_pr_matched, zx_pr_entry)
            end
        end
        set zx_pr_sorted to zx_sort_entries(zx_pr_matched, zx_pr_state.now)
        set zx_pr_filtered to []
        for each zx_pr_entry in zx_pr_sorted
            set zx_pr_copy to zx_picker_copy_entry(zx_pr_entry)
            if zx_pr_copy is not nothing then
                set zx_pr_filtered to push(zx_pr_filtered, zx_pr_copy)
            end
        end
        set zx_pr_state.filtered to zx_pr_filtered
        set zx_pr_state.cursor to 0
        if length(zx_pr_filtered) is 0 then
            set zx_pr_state.selected to nothing
        end
        give back zx_pr_state
    end
    to zx_picker_new(zx_pn_entries, zx_pn_query, zx_pn_now)
        set zx_pn_clean_entries to []
        for each zx_pn_entry in zx_list_or(zx_pn_entries)
            set zx_pn_copy to zx_picker_copy_entry(zx_pn_entry)
            if zx_pn_copy is not nothing then
                set zx_pn_clean_entries to push(zx_pn_clean_entries, zx_pn_copy)
            end
        end
        set zx_pn_now_i to zx_int_in_range(zx_pn_now, 0, MAX_SAFE_INTEGER)
        if zx_pn_now_i is nothing then
            set zx_pn_now_i to 0
        end
        set zx_pn_state to {entries: zx_pn_clean_entries, filtered: [], query: zx_text_or(zx_pn_query, ""), cursor: 0, now: zx_pn_now_i, selected: nothing, done: no, cancelled: no, message: ""}
        give back zx_picker_refilter(zx_pn_state)
    end
    to zx_picker_current(zx_pc_state)
        if not is_record(zx_pc_state) then
            give back nothing
        end
        set zx_pc_filtered to zx_list_or(zx_get(zx_pc_state, "filtered", []))
        if length(zx_pc_filtered) is 0 then
            give back nothing
        end
        set zx_pc_cursor to zx_int_in_range(zx_get(zx_pc_state, "cursor", 0), 0, MAX_ENTRIES)
        if zx_pc_cursor is nothing or zx_pc_cursor < 0 or zx_pc_cursor >= length(zx_pc_filtered) then
            give back nothing
        end
        give back zx_picker_copy_entry(zx_pc_filtered[zx_pc_cursor])
    end
    to zx_utf8_codepoint(zx_uc_ch)
        set zx_uc_bytes to bytes.from_text(zx_uc_ch)
        if length(zx_uc_bytes) is 0 then
            give back -1
        end
        set zx_uc_b0 to zx_uc_bytes[0]
        if zx_uc_b0 < 128 then
            give back zx_uc_b0
        end
        if zx_uc_b0 >= 240 and length(zx_uc_bytes) >= 4 then
            give back (zx_uc_b0 - 240) * 262144 + (zx_uc_bytes[1] - 128) * 4096 + (zx_uc_bytes[2] - 128) * 64 + (zx_uc_bytes[3] - 128)
        end
        if zx_uc_b0 >= 224 and length(zx_uc_bytes) >= 3 then
            give back (zx_uc_b0 - 224) * 4096 + (zx_uc_bytes[1] - 128) * 64 + (zx_uc_bytes[2] - 128)
        end
        if zx_uc_b0 >= 192 and length(zx_uc_bytes) >= 2 then
            give back (zx_uc_b0 - 192) * 64 + (zx_uc_bytes[1] - 128)
        end
        give back zx_uc_b0
    end
    to zx_codepoint_is_combining(zx_cc_cp)
        if zx_cc_cp >= 768 and zx_cc_cp <= 879 then
            give back yes
        end
        if zx_cc_cp >= 6832 and zx_cc_cp <= 6911 then
            give back yes
        end
        if zx_cc_cp >= 7616 and zx_cc_cp <= 7679 then
            give back yes
        end
        if zx_cc_cp >= 8400 and zx_cc_cp <= 8447 then
            give back yes
        end
        if zx_cc_cp >= 65024 and zx_cc_cp <= 65039 then
            give back yes
        end
        if zx_cc_cp >= 65056 and zx_cc_cp <= 65071 then
            give back yes
        end
        if zx_cc_cp >= 118784 and zx_cc_cp <= 119039 then
            give back yes
        end
        if zx_cc_cp >= 917760 and zx_cc_cp <= 917999 then
            give back yes
        end
        if zx_cc_cp is 12441 or zx_cc_cp is 12442 then
            give back yes
        end
        give back no
    end
    to zx_codepoint_is_emoji_modifier(zx_cem_cp)
        if zx_cem_cp >= 127995 and zx_cem_cp <= 127999 then
            give back yes
        end
        give back no
    end
    to zx_codepoint_is_regional_indicator(zx_cri_cp)
        if zx_cri_cp >= 127462 and zx_cri_cp <= 127487 then
            give back yes
        end
        give back no
    end
    to zx_prev_grapheme_index(zx_pgi_text)
        if not is_text(zx_pgi_text) or zx_pgi_text is "" then
            give back 0
        end
        set zx_pgi_start to length(zx_pgi_text) - 1
        while zx_pgi_start > 0
            set zx_pgi_cp to zx_utf8_codepoint(zx_char_at(zx_pgi_text, zx_pgi_start))
            if zx_codepoint_is_combining(zx_pgi_cp) then
                set zx_pgi_start to zx_pgi_start - 1
            else if zx_pgi_cp is 8205 then
                set zx_pgi_start to zx_pgi_start - 1
            else if zx_codepoint_is_emoji_modifier(zx_pgi_cp) then
                set zx_pgi_start to zx_pgi_start - 1
            else
                set zx_pgi_prev_cp to zx_utf8_codepoint(zx_char_at(zx_pgi_text, zx_pgi_start - 1))
                if zx_pgi_prev_cp is 8205 then
                    set zx_pgi_start to zx_pgi_start - 2
                    if zx_pgi_start < 0 then
                        set zx_pgi_start to 0
                    end
                else if zx_codepoint_is_regional_indicator(zx_pgi_cp) and zx_codepoint_is_regional_indicator(zx_pgi_prev_cp) then
                    set zx_pgi_start to zx_pgi_start - 1
                else if zx_pgi_cp is 10 and zx_pgi_prev_cp is 13 then
                    set zx_pgi_start to zx_pgi_start - 1
                else
                    break
                end
            end
        end
        give back zx_pgi_start
    end
    to zx_contains_control_char(zx_ccc_text)
        if not is_text(zx_ccc_text) then
            give back yes
        end
        set zx_ccc_i to 0
        while zx_ccc_i < length(zx_ccc_text)
            set zx_ccc_cp to zx_utf8_codepoint(zx_char_at(zx_ccc_text, zx_ccc_i))
            if zx_ccc_cp >= 0 and (zx_ccc_cp < 32 or zx_ccc_cp is 127) then
                give back yes
            end
            set zx_ccc_i to zx_ccc_i + 1
        end
        give back no
    end
    to zx_picker_apply(zx_pa_state, zx_pa_key)
        set zx_pa_state to zx_picker_clone_state(zx_pa_state)
        if zx_pa_state.done is yes or zx_pa_state.cancelled is yes then
            give back zx_pa_state
        end
        if not is_text(zx_pa_key) then
            set zx_pa_state.message to "invalid picker input"
            give back zx_pa_state
        end
        if length(zx_pa_key) > MAX_PICKER_KEY_LENGTH then
            set zx_pa_state.message to "picker input is too long"
            give back zx_pa_state
        end
        // Handle raw control characters without polluting the filter query.
        if zx_contains_control_char(zx_pa_key) then
            set zx_pa_cp to zx_utf8_codepoint(zx_char_at(zx_pa_key, 0))
            if zx_pa_cp is 27 or zx_pa_cp is 3 or zx_pa_cp is 4 then
                set zx_pa_state.cancelled to yes
                set zx_pa_state.message to "selection cancelled"
                give back zx_pa_state
            end
            if zx_pa_cp is 8 or zx_pa_cp is 127 then
                if length(zx_pa_state.query) > 0 then
                    set zx_pa_cut to zx_prev_grapheme_index(zx_pa_state.query)
                    set zx_pa_state.query to text.slice(zx_pa_state.query, 0, zx_pa_cut)
                end
                set zx_pa_state.message to ""
                give back zx_picker_refilter(zx_pa_state)
            end
            if zx_pa_cp is 21 then
                set zx_pa_state.query to ""
                set zx_pa_state.message to ""
                give back zx_picker_refilter(zx_pa_state)
            end
            if zx_pa_cp is 10 or zx_pa_cp is 13 then
                give back zx_picker_apply(zx_pa_state, "enter")
            end
            set zx_pa_state.message to "unsupported control key"
            give back zx_pa_state
        end
        set zx_pa_name to text.lowercase(text.trim(zx_pa_key))
        if zx_pa_key is "" then
            set zx_pa_state.cancelled to yes
            set zx_pa_state.message to "selection cancelled"
            give back zx_pa_state
        end
        if zx_pa_name is "enter" or zx_pa_name is "return" or zx_pa_name is "accept" or zx_pa_name is "tab" then
            set zx_pa_current to zx_picker_current(zx_pa_state)
            if zx_pa_current is nothing then
                set zx_pa_state.message to "no matching directory"
            else
                set zx_pa_state.selected to zx_pa_current.path
                set zx_pa_state.done to yes
                set zx_pa_state.message to ""
            end
            give back zx_pa_state
        end
        if zx_pa_name is "esc" or zx_pa_name is "escape" or zx_pa_name is "ctrl-c" or zx_pa_name is "q" or zx_pa_name is "abort" or zx_pa_name is "cancel" then
            set zx_pa_state.cancelled to yes
            set zx_pa_state.message to "selection cancelled"
            give back zx_pa_state
        end
        if zx_pa_name is "down" or zx_pa_name is "ctrl-n" or (zx_pa_name is "j" and text.lowercase(zx_pa_key) is "j") then
            if zx_pa_state.cursor + 1 < length(zx_pa_state.filtered) then
                set zx_pa_state.cursor to zx_pa_state.cursor + 1
            end
            set zx_pa_state.message to ""
            give back zx_pa_state
        end
        if zx_pa_name is "up" or zx_pa_name is "ctrl-p" or (zx_pa_name is "k" and text.lowercase(zx_pa_key) is "k") then
            if zx_pa_state.cursor > 0 then
                set zx_pa_state.cursor to zx_pa_state.cursor - 1
            end
            set zx_pa_state.message to ""
            give back zx_pa_state
        end
        if zx_pa_name is "home" or (zx_pa_name is "g" and text.lowercase(zx_pa_key) is "g") then
            set zx_pa_state.cursor to 0
            set zx_pa_state.message to ""
            give back zx_pa_state
        end
        if zx_pa_name is "end" then
            if length(zx_pa_state.filtered) > 0 then
                set zx_pa_state.cursor to length(zx_pa_state.filtered) - 1
            end
            set zx_pa_state.message to ""
            give back zx_pa_state
        end
        if zx_pa_name is "backspace" or zx_pa_name is "ctrl-h" then
            if length(zx_pa_state.query) > 0 then
                set zx_pa_cut to zx_prev_grapheme_index(zx_pa_state.query)
                set zx_pa_state.query to text.slice(zx_pa_state.query, 0, zx_pa_cut)
            end
            set zx_pa_state.message to ""
            give back zx_picker_refilter(zx_pa_state)
        end
        if zx_pa_name is "ctrl-u" or zx_pa_name is "clear" then
            set zx_pa_state.query to ""
            set zx_pa_state.message to ""
            give back zx_picker_refilter(zx_pa_state)
        end
        set zx_pa_state.query to zx_pa_state.query + zx_pa_key
        set zx_pa_state.message to ""
        give back zx_picker_refilter(zx_pa_state)
    end
    to zx_picker_apply_keys(zx_pk_state, zx_pk_keys)
        set zx_pk_out to zx_picker_clone_state(zx_pk_state)
        if not is_list(zx_pk_keys) then
            set zx_pk_out.message to "picker keys must be a list"
            give back zx_pk_out
        end
        for each zx_pk_key in zx_pk_keys
            if zx_pk_out.done is no and zx_pk_out.cancelled is no then
                set zx_pk_out to zx_picker_apply(zx_pk_out, zx_pk_key)
            end
        end
        give back zx_pk_out
    end
    to zx_interactive_select(zx_is_db, zx_is_query, zx_is_keys, zx_is_now, zx_is_options)
        set zx_is_opts to zx_record_or(zx_is_options)
        set zx_is_patterns to zx_list_or(zx_get(zx_is_opts, "exclusions", []))
        set zx_is_entries to []
        if is_record(zx_is_db) then
            for each zx_is_entry in zx_list_or(zx_get(zx_is_db, "entries", []))
                if is_record(zx_is_entry) and is_text(zx_get(zx_is_entry, "path", nothing)) then
                    if zx_excluded(zx_get(zx_is_entry, "path", ""), zx_is_patterns) is no then
                        set zx_is_entries to push(zx_is_entries, zx_is_entry)
                    end
                end
            end
        end
        set zx_is_state to zx_picker_new(zx_is_entries, zx_is_query, zx_is_now)
        if is_list(zx_is_keys) then
            set zx_is_state to zx_picker_apply_keys(zx_is_state, zx_is_keys)
        end
        set zx_is_pick to -1
        set zx_is_pick_raw to zx_get(zx_is_opts, "pick_index", nothing)
        if zx_is_pick_raw is not nothing then
            set zx_is_pick_i to zx_int_in_range(zx_is_pick_raw, 0, MAX_ENTRIES)
            if zx_is_pick_i is nothing then
                set zx_is_state.message to "invalid selection index"
                set zx_is_state.cancelled to yes
                give back {ok: no, selected: nothing, cancelled: yes, query: zx_is_state.query, matches: zx_is_state.filtered, state: zx_is_state, message: zx_is_state.message}
            end
            set zx_is_pick to zx_is_pick_i
        end
        if zx_is_pick >= 0 and zx_is_state.done is no and zx_is_state.cancelled is no then
            if zx_is_pick < length(zx_is_state.filtered) then
                set zx_is_state.selected to zx_is_state.filtered[zx_is_pick].path
                set zx_is_state.done to yes
            else
                set zx_is_state.message to "selection index is out of range"
            end
        end
        set zx_is_ok to zx_is_state.selected is not nothing
        if zx_is_state.cancelled is yes then
            set zx_is_ok to no
        end
        give back {ok: zx_is_ok, selected: zx_is_state.selected, cancelled: zx_is_state.cancelled, query: zx_is_state.query, matches: zx_is_state.filtered, state: zx_is_state, message: zx_is_state.message}
    end
    to zx_picker_line_step(zx_lls_state, zx_lls_line, zx_lls_eof)
        set zx_lls_out to zx_picker_clone_state(zx_lls_state)
        if zx_lls_eof is yes then
            set zx_lls_out.cancelled to yes
            set zx_lls_out.message to "input closed"
            give back zx_lls_out
        end
        if not is_text(zx_lls_line) then
            set zx_lls_out.message to "invalid line input"
            give back zx_lls_out
        end
        if length(zx_lls_line) > MAX_PICKER_KEY_LENGTH then
            set zx_lls_out.message to "picker input is too long"
            give back zx_lls_out
        end
        set zx_lls_trimmed to text.trim(zx_lls_line)
        set zx_lls_lower to text.lowercase(zx_lls_trimmed)
        if zx_lls_trimmed is "" or zx_lls_lower is "enter" or zx_lls_lower is "return" then
            // Blank line / Enter accepts the currently highlighted match.
            give back zx_picker_apply(zx_lls_out, "enter")
        end
        if zx_lls_lower is "esc" or zx_lls_lower is "escape" or zx_lls_lower is "cancel" or zx_lls_lower is "/cancel" or zx_lls_lower is "ctrl-c" then
            set zx_lls_out.cancelled to yes
            set zx_lls_out.message to "selection cancelled"
            give back zx_lls_out
        end
        if zx_lls_lower is "up" or zx_lls_lower is "down" or zx_lls_lower is "home" or zx_lls_lower is "end" or zx_lls_lower is "backspace" or zx_lls_lower is "ctrl-u" or zx_lls_lower is "clear" then
            give back zx_picker_apply(zx_lls_out, zx_lls_lower)
        end
        if text.starts_with(zx_lls_line, bytes.text([27])) then
            set zx_lls_out.cancelled to yes
            set zx_lls_out.message to "selection cancelled"
            give back zx_lls_out
        end
        if zx_contains_control_char(zx_lls_line) then
            set zx_lls_out.message to "unsupported control input"
            give back zx_lls_out
        end
        set zx_lls_out.query to zx_lls_out.query + zx_lls_line
        set zx_lls_out.message to ""
        give back zx_picker_refilter(zx_lls_out)
    end
    to zx_picker_line_mode(zx_lm_state)
        set zx_lm_state to zx_picker_clone_state(zx_lm_state)
        console.error("Select a directory (type to filter, blank/enter accepts, esc/cancel cancels):")
        set zx_lm_i to 0
        while zx_lm_i < length(zx_lm_state.filtered) and zx_lm_i < 30
            set zx_lm_entry to zx_lm_state.filtered[zx_lm_i]
            set zx_lm_marker to "  "
            if zx_lm_i is zx_lm_state.cursor then
                set zx_lm_marker to "> "
            end
            console.error(zx_lm_marker + to_text(zx_lm_i + 1) + " " + zx_lm_entry.path)
            set zx_lm_i to zx_lm_i + 1
        end
        set zx_lm_inputs to 0
        set zx_lm_handle to nothing
        try
            set zx_lm_handle to files.open_lines("/dev/stdin")
        catch zx_lm_open_error
            set zx_lm_handle to nothing
        end
        while zx_lm_state.done is no and zx_lm_state.cancelled is no and zx_lm_inputs < MAX_LINE_MODE_INPUTS
            set zx_lm_line to ""
            set zx_lm_eof to no
            if zx_lm_handle is nothing then
                set zx_lm_eof to yes
            else
                try
                    set zx_lm_raw_line to files.next_line(zx_lm_handle)
                    if zx_lm_raw_line is nothing then
                        set zx_lm_eof to yes
                    else if is_text(zx_lm_raw_line) then
                        set zx_lm_line to zx_lm_raw_line
                        if text.ends_with(zx_lm_line, CR_TEXT) then
                            set zx_lm_line to text.slice(zx_lm_line, 0, length(zx_lm_line) - 1)
                        end
                    else
                        set zx_lm_eof to yes
                    end
                catch zx_lm_error
                    set zx_lm_eof to yes
                end
            end
            set zx_lm_state to zx_picker_line_step(zx_lm_state, zx_lm_line, zx_lm_eof)
            set zx_lm_inputs to zx_lm_inputs + 1
            if zx_lm_state.done is no and zx_lm_state.cancelled is no then
                console.error("query: " + zx_lm_state.query + " (" + to_text(length(zx_lm_state.filtered)) + " matches)")
            end
        end
        if zx_lm_handle is not nothing then
            try
                files.close(zx_lm_handle)
            catch zx_lm_close_error
            end
        end
        if zx_lm_state.done is no and zx_lm_state.cancelled is no then
            set zx_lm_state.cancelled to yes
            set zx_lm_state.message to "too many picker inputs"
        end
        give back zx_lm_state
    end

    // ---- Shell integration ------------------------------------------------
    to zx_normalize_shell(zx_ns_value)
        set zx_ns_clean to text.lowercase(text.trim(zx_text_or(zx_ns_value, "")))
        if zx_ns_clean is "sh" then
            set zx_ns_clean to SHELL_BASH
        end
        if zx_ns_clean is "auto" or zx_ns_clean is "" then
            set zx_ns_clean to SHELL_BASH
        end
        if zx_ns_clean is SHELL_BASH or zx_ns_clean is SHELL_ZSH or zx_ns_clean is SHELL_FISH then
            give back zx_ns_clean
        end
        give back ""
    end
    to zx_safe_hook_command(zx_hc_value)
        if not is_text(zx_hc_value) then
            give back ""
        end
        if length(zx_hc_value) is 0 or length(zx_hc_value) > 256 then
            give back ""
        end
        if text.starts_with(zx_hc_value, "-") then
            give back ""
        end
        if text.contains(zx_hc_value, NUL_BYTE) or text.contains(zx_hc_value, "\n") or text.contains(zx_hc_value, "\r") then
            give back ""
        end
        try
            if regex.is_match(zx_hc_value, "^[A-Za-z0-9_./+-]+$") is no then
                give back ""
            end
        catch zx_hc_problem
            give back ""
        end
        give back zx_hc_value
    end
    to zx_hook_exclude_args(zx_he_patterns, zx_he_shell)
        set zx_he_args to ""
        if is_list(zx_he_patterns) then
            set zx_he_count to 0
            for each zx_he_pattern in zx_he_patterns
                if zx_he_count >= MAX_EXCLUDE_PATTERNS then
                    break
                end
                if is_text(zx_he_pattern) then
                    if length(zx_he_pattern) > MAX_EXCLUDE_PATTERN then
                        break
                    end
                    if text.contains(zx_he_pattern, NUL_BYTE) is no then
                        set zx_he_args to zx_he_args + " --exclude " + zx_shell_quote(zx_he_pattern, zx_he_shell)
                        set zx_he_count to zx_he_count + 1
                    end
                end
            end
        end
        give back zx_he_args
    end
    to zx_build_shell_hook(zx_bh_shell, zx_bh_options)
        set zx_bh_opts to zx_record_or(zx_bh_options)
        set zx_bh_shell_in to zx_text_or(zx_bh_shell, "")
        set zx_bh_shell to zx_normalize_shell(zx_bh_shell)
        if zx_bh_shell is "" then
            give back {ok: no, shell: zx_bh_shell_in, script: "", message: "unsupported shell; choose bash, zsh or fish"}
        end
        set zx_bh_command_raw to zx_get(zx_bh_opts, "command", DEFAULT_HOOK_COMMAND)
        if zx_bh_command_raw is nothing then
            set zx_bh_command_raw to DEFAULT_HOOK_COMMAND
        end
        if not is_text(zx_bh_command_raw) then
            give back {ok: no, shell: zx_bh_shell, script: "", message: "hook command must be text"}
        end
        set zx_bh_command to zx_safe_hook_command(text.trim(zx_bh_command_raw))
        if zx_bh_command is "" then
            give back {ok: no, shell: zx_bh_shell, script: "", message: "hook command contains unsafe characters"}
        end
        set zx_bh_db_raw to zx_get(zx_bh_opts, "db", nothing)
        if zx_bh_db_raw is nothing then
            set zx_bh_db_raw to zx_get(zx_bh_opts, "db_path", nothing)
        end
        set zx_bh_db to ""
        if is_text(zx_bh_db_raw) and zx_bh_db_raw is not "" then
            set zx_bh_db_target to zx_resolve_target_path(zx_bh_db_raw)
            if zx_bh_db_target.ok is no then
                give back {ok: no, shell: zx_bh_shell, script: "", message: "invalid hook database path: " + zx_bh_db_target.message}
            end
            set zx_bh_db to zx_bh_db_target.path
        else if zx_bh_db_raw is not nothing and zx_bh_db_raw is not "" then
            give back {ok: no, shell: zx_bh_shell, script: "", message: "hook database path must be text"}
        else
            set zx_bh_db to zx_default_db_path()
        end
        if zx_bh_db is "" or text.starts_with(zx_bh_db, "/") is no then
            give back {ok: no, shell: zx_bh_shell, script: "", message: "hook database path must be absolute"}
        end
        set zx_bh_prefix to "command " + zx_shell_quote(zx_bh_command, zx_bh_shell) + " --db " + zx_shell_quote(zx_bh_db, zx_bh_shell)
        set zx_bh_patterns to zx_list_or(zx_get(zx_bh_opts, "exclusions", zx_get(zx_bh_opts, "exclude", [])))
        set zx_bh_args to zx_hook_exclude_args(zx_bh_patterns, zx_bh_shell)
        set zx_bh_lines to []
        if zx_bh_shell is SHELL_BASH then
            set zx_bh_lines to push(zx_bh_lines, "# app-zoxide shell integration for bash")
            set zx_bh_lines to push(zx_bh_lines, "# Add this to ~/.bashrc and restart the shell.")
            set zx_bh_lines to push(zx_bh_lines, "__zoxide_hook() @@ZXLBRACE@@")
            set zx_bh_lines to push(zx_bh_lines, "    local ret=@@ZXDOLLAR@@?")
            set zx_bh_lines to push(zx_bh_lines, "    " + zx_bh_prefix + " add" + zx_bh_args + " -- \"@@ZXDOLLAR@@@@ZXLBRACE@@PWD@@ZXRBRACE@@\" >/dev/null 2>&1")
            set zx_bh_lines to push(zx_bh_lines, "    return @@ZXDOLLAR@@ret")
            set zx_bh_lines to push(zx_bh_lines, "@@ZXRBRACE@@")
            set zx_bh_lines to push(zx_bh_lines, "case \":@@ZXDOLLAR@@@@ZXLBRACE@@PROMPT_COMMAND:-@@ZXRBRACE@@:\" in")
            set zx_bh_lines to push(zx_bh_lines, "    *\":__zoxide_hook:\"*) ;;")
            set zx_bh_lines to push(zx_bh_lines, "    *) PROMPT_COMMAND=\"__zoxide_hook@@ZXDOLLAR@@@@ZXLBRACE@@PROMPT_COMMAND:+;@@ZXDOLLAR@@PROMPT_COMMAND@@ZXRBRACE@@\" ;;")
            set zx_bh_lines to push(zx_bh_lines, "esac")
            set zx_bh_lines to push(zx_bh_lines, "z() @@ZXLBRACE@@")
            set zx_bh_lines to push(zx_bh_lines, "    local result")
            set zx_bh_lines to push(zx_bh_lines, "    result=\"@@ZXDOLLAR@@(" + zx_bh_prefix + " query -- \"@@ZXDOLLAR@@@\")\" || return @@ZXDOLLAR@@?")
            set zx_bh_lines to push(zx_bh_lines, "    cd -- \"@@ZXDOLLAR@@result\" || return @@ZXDOLLAR@@?")
            set zx_bh_lines to push(zx_bh_lines, "@@ZXRBRACE@@")
            set zx_bh_lines to push(zx_bh_lines, "zi() @@ZXLBRACE@@")
            set zx_bh_lines to push(zx_bh_lines, "    local result")
            set zx_bh_lines to push(zx_bh_lines, "    result=\"@@ZXDOLLAR@@(" + zx_bh_prefix + " zi -- \"@@ZXDOLLAR@@@\")\" || return @@ZXDOLLAR@@?")
            set zx_bh_lines to push(zx_bh_lines, "    [ -n \"@@ZXDOLLAR@@result\" ] && cd -- \"@@ZXDOLLAR@@result\"")
            set zx_bh_lines to push(zx_bh_lines, "@@ZXRBRACE@@")
        else if zx_bh_shell is SHELL_ZSH then
            set zx_bh_lines to push(zx_bh_lines, "# app-zoxide shell integration for zsh")
            set zx_bh_lines to push(zx_bh_lines, "# Add this to ~/.zshrc and restart the shell.")
            set zx_bh_lines to push(zx_bh_lines, "__zoxide_hook() @@ZXLBRACE@@")
            set zx_bh_lines to push(zx_bh_lines, "    local ret=@@ZXDOLLAR@@?")
            set zx_bh_lines to push(zx_bh_lines, "    " + zx_bh_prefix + " add" + zx_bh_args + " -- \"@@ZXDOLLAR@@@@ZXLBRACE@@PWD@@ZXRBRACE@@\" >/dev/null 2>&1")
            set zx_bh_lines to push(zx_bh_lines, "    return @@ZXDOLLAR@@ret")
            set zx_bh_lines to push(zx_bh_lines, "@@ZXRBRACE@@")
            set zx_bh_lines to push(zx_bh_lines, "autoload -Uz add-zsh-hook")
            set zx_bh_lines to push(zx_bh_lines, "add-zsh-hook precmd __zoxide_hook")
            set zx_bh_lines to push(zx_bh_lines, "z() @@ZXLBRACE@@")
            set zx_bh_lines to push(zx_bh_lines, "    local result")
            set zx_bh_lines to push(zx_bh_lines, "    result=\"@@ZXDOLLAR@@(" + zx_bh_prefix + " query -- \"@@ZXDOLLAR@@@\")\" || return @@ZXDOLLAR@@?")
            set zx_bh_lines to push(zx_bh_lines, "    cd -- \"@@ZXDOLLAR@@result\" || return @@ZXDOLLAR@@?")
            set zx_bh_lines to push(zx_bh_lines, "@@ZXRBRACE@@")
            set zx_bh_lines to push(zx_bh_lines, "zi() @@ZXLBRACE@@")
            set zx_bh_lines to push(zx_bh_lines, "    local result")
            set zx_bh_lines to push(zx_bh_lines, "    result=\"@@ZXDOLLAR@@(" + zx_bh_prefix + " zi -- \"@@ZXDOLLAR@@@\")\" || return @@ZXDOLLAR@@?")
            set zx_bh_lines to push(zx_bh_lines, "    [[ -n \"@@ZXDOLLAR@@result\" ]] && cd -- \"@@ZXDOLLAR@@result\"")
            set zx_bh_lines to push(zx_bh_lines, "@@ZXRBRACE@@")
        else
            set zx_bh_lines to push(zx_bh_lines, "# app-zoxide shell integration for fish")
            set zx_bh_lines to push(zx_bh_lines, "# Add this to ~/.config/fish/config.fish and restart the shell.")
            set zx_bh_lines to push(zx_bh_lines, "function __zoxide_hook --on-event fish_prompt")
            set zx_bh_lines to push(zx_bh_lines, "    " + zx_bh_prefix + " add" + zx_bh_args + " -- @@ZXDOLLAR@@PWD >/dev/null 2>&1")
            set zx_bh_lines to push(zx_bh_lines, "end")
            set zx_bh_lines to push(zx_bh_lines, "function z")
            set zx_bh_lines to push(zx_bh_lines, "    set -l result (" + zx_bh_prefix + " query -- @@ZXDOLLAR@@argv)")
            set zx_bh_lines to push(zx_bh_lines, "    or return @@ZXDOLLAR@@status")
            set zx_bh_lines to push(zx_bh_lines, "    cd -- @@ZXDOLLAR@@result")
            set zx_bh_lines to push(zx_bh_lines, "end")
            set zx_bh_lines to push(zx_bh_lines, "function zi")
            set zx_bh_lines to push(zx_bh_lines, "    set -l result (" + zx_bh_prefix + " zi -- @@ZXDOLLAR@@argv)")
            set zx_bh_lines to push(zx_bh_lines, "    or return @@ZXDOLLAR@@status")
            set zx_bh_lines to push(zx_bh_lines, "    if test -n \"@@ZXDOLLAR@@result\"")
            set zx_bh_lines to push(zx_bh_lines, "        cd -- @@ZXDOLLAR@@result")
            set zx_bh_lines to push(zx_bh_lines, "    end")
            set zx_bh_lines to push(zx_bh_lines, "end")
        end
        set zx_bh_script to text.replace(text.join(zx_bh_lines, "\n"), DOLLAR_MARKER, bytes.text([36]))
        set zx_bh_script to text.replace(zx_bh_script, "@@ZXLBRACE@@", bytes.text([123]))
        set zx_bh_script to text.replace(zx_bh_script, "@@ZXRBRACE@@", bytes.text([125]))
        give back {ok: yes, shell: zx_bh_shell, script: zx_bh_script, message: "", db: zx_bh_db, command: zx_bh_command}
    end
    to zx_shell_hook(zx_sh_shell, zx_sh_options)
        set zx_sh_built to zx_build_shell_hook(zx_sh_shell, zx_sh_options)
        give back zx_sh_built.script
    end

    // ---- CLI parsing and commands ----------------------------------------
    to zx_help_text()
        set zx_ht_lines to [APP_NAME + " " + APP_VERSION + " - frecency-ranked directory jumper", "", "Usage:", "  rb run src/app-zoxide.rb [options] add [DIRECTORY]", "  rb run src/app-zoxide.rb [options] query [KEYWORDS...]", "  rb run src/app-zoxide.rb [options] zi [KEYWORDS...]", "  rb run src/app-zoxide.rb [options] remove [DIRECTORY]", "  rb run src/app-zoxide.rb [options] init [bash|zsh|fish]", "  rb run src/app-zoxide.rb [options] import FILE", "  rb run src/app-zoxide.rb [options] export FILE", "  rb run src/app-zoxide.rb [options] list [KEYWORDS...]", "  rb run src/app-zoxide.rb [options] doctor", "", "Options:", "  --db FILE            database path (default ~/.zoxide.db or /tmp fallback)", "  --now SECONDS        injected clock for deterministic runs", "  --exclude PATTERN    exclude a path glob or regular expression (repeatable)", "  --exclude-file FILE  read exclusion patterns from FILE", "  --score N            rank increment for add (default 1)", "  --keys LIST          comma or space separated picker keys for zi", "  --pick N             select the Nth filtered match non-interactively", "  --list, -l           list every matching path instead of only the best", "  --json               print machine-readable JSON", "  --no-merge           replace the database instead of merging on save", "  --rebuild            rewrite a normalized database during doctor", "  --shell NAME         shell for init/hook (bash, zsh, fish)", "  --command NAME       executable used in generated shell hooks (default zoxide)", "  --help, -h           show this help", "  --version, -V        show the version", "", "Commands default to query when omitted. z and zi are accepted aliases.", "The database is checksummed and written through a unique temporary file plus", "atomic rename. Legacy path|rank|timestamp databases are backed up and migrated;", "corrupt databases are quarantined and rebuilt from recoverable entries."]
        give back text.join(zx_ht_lines, "\n")
    end
    to zx_is_command(zx_ic_value)
        for each zx_ic_name in ["add", "query", "z", "zi", "interactive", "remove", "rm", "init", "hook", "import", "export", "list", "ls", "doctor", "help", "version"]
            if zx_ic_value is zx_ic_name then
                give back yes
            end
        end
        give back no
    end
    to zx_split_keys(zx_sk_value)
        set zx_sk_clean to text.replace(zx_text_or(zx_sk_value, ""), ",", " ")
        set zx_sk_out to []
        for each zx_sk_part in text.split(zx_sk_clean, " ")
            set zx_sk_key to text.trim(zx_sk_part)
            if zx_sk_key is not "" then
                set zx_sk_out to push(zx_sk_out, zx_sk_key)
            end
        end
        give back zx_sk_out
    end
    to zx_parse_args(zx_par_argv)
        set zx_par_o to {command: "", args: [], db: zx_default_db_path(), now: nothing, exclusions: [], exclude_files: [], keys: nothing, pick_index: nothing, list: no, json: no, help: no, version: no, shell: nothing, hook_command: nothing, merge: yes, score: DEFAULT_SCORE_INCREMENT, rebuild: no, errors: []}
        set zx_par_i to 0
        set zx_par_stop to no
        set zx_par_size to length(zx_par_argv)
        while zx_par_i < zx_par_size
            set zx_par_arg to to_text(zx_par_argv[zx_par_i])
            if zx_par_stop is yes then
                set zx_par_o.args to push(zx_par_o.args, zx_par_arg)
            else if zx_par_arg is "--" then
                set zx_par_stop to yes
            else if zx_par_arg is "--help" or zx_par_arg is "-h" then
                set zx_par_o.help to yes
            else if zx_par_arg is "--version" or zx_par_arg is "-V" then
                set zx_par_o.version to yes
            else if zx_par_arg is "--json" then
                set zx_par_o.json to yes
            else if zx_par_arg is "--list" or zx_par_arg is "-l" then
                set zx_par_o.list to yes
            else if zx_par_arg is "--rebuild" then
                set zx_par_o.rebuild to yes
            else if zx_par_arg is "--no-merge" then
                set zx_par_o.merge to no
            else if zx_par_arg is "--exclude" or zx_par_arg is "-x" then
                set zx_par_i to zx_par_i + 1
                if zx_par_i >= zx_par_size then
                    set zx_par_o.errors to push(zx_par_o.errors, zx_par_arg + " needs a value")
                else
                    set zx_par_o.exclusions to push(zx_par_o.exclusions, to_text(zx_par_argv[zx_par_i]))
                end
            else if text.starts_with(zx_par_arg, "--exclude=") then
                set zx_par_o.exclusions to push(zx_par_o.exclusions, text.slice(zx_par_arg, 10, length(zx_par_arg) - 10))
            else if zx_par_arg is "--exclude-file" then
                set zx_par_i to zx_par_i + 1
                if zx_par_i >= zx_par_size then
                    set zx_par_o.errors to push(zx_par_o.errors, zx_par_arg + " needs a value")
                else
                    set zx_par_o.exclude_files to push(zx_par_o.exclude_files, to_text(zx_par_argv[zx_par_i]))
                end
            else if text.starts_with(zx_par_arg, "--exclude-file=") then
                set zx_par_o.exclude_files to push(zx_par_o.exclude_files, text.slice(zx_par_arg, 15, length(zx_par_arg) - 15))
            else if zx_par_arg is "--db" or zx_par_arg is "--database" then
                set zx_par_i to zx_par_i + 1
                if zx_par_i >= zx_par_size then
                    set zx_par_o.errors to push(zx_par_o.errors, zx_par_arg + " needs a value")
                else
                    set zx_par_o.db to to_text(zx_par_argv[zx_par_i])
                end
            else if text.starts_with(zx_par_arg, "--db=") then
                set zx_par_o.db to text.slice(zx_par_arg, 5, length(zx_par_arg) - 5)
            else if text.starts_with(zx_par_arg, "--database=") then
                set zx_par_o.db to text.slice(zx_par_arg, 11, length(zx_par_arg) - 11)
            else if zx_par_arg is "--now" then
                set zx_par_i to zx_par_i + 1
                if zx_par_i >= zx_par_size then
                    set zx_par_o.errors to push(zx_par_o.errors, zx_par_arg + " needs a value")
                else
                    set zx_par_now_val to zx_int_in_range(to_text(zx_par_argv[zx_par_i]), 0, MAX_SAFE_INTEGER)
                    if zx_par_now_val is nothing then
                        set zx_par_o.errors to push(zx_par_o.errors, "--now expects a non-negative integer")
                    else
                        set zx_par_o.now to zx_par_now_val
                    end
                end
            else if text.starts_with(zx_par_arg, "--now=") then
                set zx_par_now_val to zx_int_in_range(text.slice(zx_par_arg, 6, length(zx_par_arg) - 6), 0, MAX_SAFE_INTEGER)
                if zx_par_now_val is nothing then
                    set zx_par_o.errors to push(zx_par_o.errors, "--now expects a non-negative integer")
                else
                    set zx_par_o.now to zx_par_now_val
                end
            else if zx_par_arg is "--keys" or zx_par_arg is "--key" then
                set zx_par_i to zx_par_i + 1
                if zx_par_i >= zx_par_size then
                    set zx_par_o.errors to push(zx_par_o.errors, zx_par_arg + " needs a value")
                else
                    set zx_par_o.keys to zx_split_keys(to_text(zx_par_argv[zx_par_i]))
                end
            else if text.starts_with(zx_par_arg, "--keys=") then
                set zx_par_o.keys to zx_split_keys(text.slice(zx_par_arg, 7, length(zx_par_arg) - 7))
            else if zx_par_arg is "--pick" or zx_par_arg is "--index" or zx_par_arg is "--select" then
                set zx_par_i to zx_par_i + 1
                if zx_par_i >= zx_par_size then
                    set zx_par_o.errors to push(zx_par_o.errors, zx_par_arg + " needs a value")
                else
                    set zx_par_pick_val to zx_int_in_range(to_text(zx_par_argv[zx_par_i]), 0, MAX_ENTRIES)
                    if zx_par_pick_val is nothing then
                        set zx_par_o.errors to push(zx_par_o.errors, "--pick expects a non-negative integer")
                    else
                        set zx_par_o.pick_index to zx_par_pick_val
                    end
                end
            else if text.starts_with(zx_par_arg, "--pick=") then
                set zx_par_pick_val to zx_int_in_range(text.slice(zx_par_arg, 7, length(zx_par_arg) - 7), 0, MAX_ENTRIES)
                if zx_par_pick_val is nothing then
                    set zx_par_o.errors to push(zx_par_o.errors, "--pick expects a non-negative integer")
                else
                    set zx_par_o.pick_index to zx_par_pick_val
                end
            else if zx_par_arg is "--score" then
                set zx_par_i to zx_par_i + 1
                if zx_par_i >= zx_par_size then
                    set zx_par_o.errors to push(zx_par_o.errors, zx_par_arg + " needs a value")
                else
                    set zx_par_score_val to zx_int_in_range(to_text(zx_par_argv[zx_par_i]), 1, MAX_RANK)
                    if zx_par_score_val is nothing then
                        set zx_par_o.errors to push(zx_par_o.errors, "--score expects a positive integer")
                    else
                        set zx_par_o.score to zx_par_score_val
                    end
                end
            else if text.starts_with(zx_par_arg, "--score=") then
                set zx_par_score_val to zx_int_in_range(text.slice(zx_par_arg, 8, length(zx_par_arg) - 8), 1, MAX_RANK)
                if zx_par_score_val is nothing then
                    set zx_par_o.errors to push(zx_par_o.errors, "--score expects a positive integer")
                else
                    set zx_par_o.score to zx_par_score_val
                end
            else if zx_par_arg is "--command" then
                set zx_par_i to zx_par_i + 1
                if zx_par_i >= zx_par_size then
                    set zx_par_o.errors to push(zx_par_o.errors, zx_par_arg + " needs a value")
                else
                    set zx_par_o.hook_command to to_text(zx_par_argv[zx_par_i])
                end
            else if text.starts_with(zx_par_arg, "--command=") then
                set zx_par_o.hook_command to text.slice(zx_par_arg, 10, length(zx_par_arg) - 10)
            else if zx_par_arg is "--shell" then
                set zx_par_i to zx_par_i + 1
                if zx_par_i >= zx_par_size then
                    set zx_par_o.errors to push(zx_par_o.errors, zx_par_arg + " needs a value")
                else
                    set zx_par_o.shell to to_text(zx_par_argv[zx_par_i])
                end
            else if text.starts_with(zx_par_arg, "--shell=") then
                set zx_par_o.shell to text.slice(zx_par_arg, 8, length(zx_par_arg) - 8)
            else if zx_par_o.command is "" and zx_is_command(zx_par_arg) then
                set zx_par_o.command to zx_par_arg
            else if zx_par_o.command is "" and text.starts_with(zx_par_arg, "-") then
                set zx_par_o.errors to push(zx_par_o.errors, "Unknown option: " + zx_par_arg)
            else
                set zx_par_o.args to push(zx_par_o.args, zx_par_arg)
            end
            set zx_par_i to zx_par_i + 1
        end
        give back zx_par_o
    end
    to zx_load_exclusions(zx_le_options)
        set zx_le_opts to zx_record_or(zx_le_options)
        set zx_le_out to []
        set zx_le_errors to []
        for each zx_le_inline in zx_list_or(zx_get(zx_le_opts, "exclusions", []))
            if not is_text(zx_le_inline) then
                set zx_le_errors to push(zx_le_errors, "exclusion pattern must be text")
            else if length(zx_le_inline) > MAX_EXCLUDE_PATTERN then
                set zx_le_errors to push(zx_le_errors, "exclusion pattern is too long")
            else if text.contains(zx_le_inline, NUL_BYTE) then
                set zx_le_errors to push(zx_le_errors, "exclusion pattern contains NUL")
            else if text.trim(zx_le_inline) is not "" then
                set zx_le_out to push(zx_le_out, zx_le_inline)
            end
            if length(zx_le_out) > MAX_EXCLUDE_PATTERNS then
                set zx_le_errors to push(zx_le_errors, "too many exclusion patterns")
                break
            end
        end
        for each zx_le_file in zx_list_or(zx_get(zx_le_opts, "exclude_files", []))
            if not is_text(zx_le_file) or zx_le_file is "" then
                set zx_le_errors to push(zx_le_errors, "exclude file path must be text")
            else
                set zx_le_read to zx_read_bounded_regular_file(zx_le_file, MAX_EXCLUDE_BYTES)
                if zx_le_read.ok is no then
                    if zx_get(zx_le_read, "missing", no) is yes then
                        set zx_le_errors to push(zx_le_errors, "exclude file not found: " + zx_le_file)
                    else
                        set zx_le_errors to push(zx_le_errors, "cannot read exclude file " + zx_le_file + ": " + zx_le_read.message)
                    end
                else
                    for each zx_le_raw in zx_split_lines(zx_le_read.text)
                        set zx_le_line to zx_le_raw
                        if text.ends_with(zx_le_line, CR_TEXT) then
                            set zx_le_line to text.slice(zx_le_line, 0, length(zx_le_line) - 1)
                        end
                        set zx_le_line to text.trim(zx_le_line)
                        if zx_le_line is not "" and text.starts_with(zx_le_line, "#") is no then
                            if length(zx_le_line) > MAX_EXCLUDE_PATTERN then
                                set zx_le_errors to push(zx_le_errors, "exclusion pattern in file is too long")
                                break
                            end
                            if length(zx_le_out) >= MAX_EXCLUDE_PATTERNS then
                                set zx_le_errors to push(zx_le_errors, "too many exclusion patterns")
                                break
                            end
                            set zx_le_out to push(zx_le_out, zx_le_line)
                        end
                    end
                end
            end
            if length(zx_le_errors) > 0 then
                break
            end
        end
        give back {exclusions: zx_le_out, errors: zx_le_errors}
    end
    to zx_json_entries(zx_je_entries)
        set zx_je_out to []
        for each zx_je_entry in zx_je_entries
            set zx_je_out to push(zx_je_out, {path: zx_je_entry.path, rank: zx_je_entry.rank, last_accessed: zx_je_entry.last_accessed, score: zx_je_entry.score})
        end
        give back zx_je_out
    end
    to zx_run_cli(zx_rc_options)
        set zx_rc_o to zx_record_or(zx_rc_options)
        if zx_get(zx_rc_o, "help", no) is yes then
            give back {ok: yes, output: zx_help_text(), exit_code: 0, message: ""}
        end
        if zx_get(zx_rc_o, "version", no) is yes then
            give back {ok: yes, output: APP_NAME + " " + APP_VERSION, exit_code: 0, message: ""}
        end
        if length(zx_get(zx_rc_o, "errors", [])) > 0 then
            give back {ok: no, output: "", exit_code: 2, message: text.join(zx_get(zx_rc_o, "errors", []), "; ")}
        end
        set zx_rc_now to zx_get(zx_rc_o, "now", nothing)
        if zx_rc_now is nothing then
            set zx_rc_now to floor(time.now().seconds)
        end
        set zx_rc_now_i to zx_int_in_range(zx_rc_now, 0, MAX_SAFE_INTEGER)
        if zx_rc_now_i is nothing then
            give back {ok: no, output: "", exit_code: 2, message: "invalid --now value; expected a non-negative integer"}
        end
        set zx_rc_now to zx_rc_now_i
        set zx_rc_ex to zx_load_exclusions(zx_rc_o)
        if length(zx_rc_ex.errors) > 0 then
            give back {ok: no, output: "", exit_code: 2, message: text.join(zx_rc_ex.errors, "; ")}
        end
        set zx_rc_exclusions to zx_rc_ex.exclusions
        set zx_rc_db_path to zx_get(zx_rc_o, "db", nothing)
        if not is_text(zx_rc_db_path) or zx_rc_db_path is "" then
            set zx_rc_db_path to zx_default_db_path()
        end
        set zx_rc_token to zx_unique_token()
        set zx_rc_command to zx_get(zx_rc_o, "command", "")
        set zx_rc_args to zx_list_or(zx_get(zx_rc_o, "args", []))
        if zx_rc_command is "" and zx_get(zx_rc_o, "shell", nothing) is not nothing then
            set zx_rc_command to "init"
        end
        if zx_rc_command is "" then
            set zx_rc_command to "query"
        end
        if zx_rc_command is "z" then
            set zx_rc_command to "query"
        end
        if zx_rc_command is "rm" then
            set zx_rc_command to "remove"
        end
        if zx_rc_command is "ls" then
            set zx_rc_command to "list"
        end
        if zx_rc_command is "interactive" then
            set zx_rc_command to "zi"
        end
        if zx_rc_command is "hook" then
            set zx_rc_command to "init"
        end
        if zx_rc_command is "help" then
            give back {ok: yes, output: zx_help_text(), exit_code: 0, message: ""}
        end
        if zx_rc_command is "version" then
            give back {ok: yes, output: APP_NAME + " " + APP_VERSION, exit_code: 0, message: ""}
        end
        if zx_rc_command is "init" then
            set zx_rc_shell to zx_get(zx_rc_o, "shell", nothing)
            if zx_rc_shell is nothing and length(zx_rc_args) > 0 then
                set zx_rc_shell to zx_rc_args[0]
            end
            if zx_rc_shell is nothing then
                set zx_rc_shell to SHELL_BASH
            end
            set zx_rc_hook_command to zx_get(zx_rc_o, "hook_command", nothing)
            if zx_rc_hook_command is nothing then
                set zx_rc_hook_command to DEFAULT_HOOK_COMMAND
            end
            set zx_rc_built to zx_build_shell_hook(zx_rc_shell, {exclusions: zx_rc_exclusions, command: zx_rc_hook_command, db: zx_rc_db_path})
            if zx_rc_built.ok is no then
                give back {ok: no, output: "", exit_code: 2, message: zx_rc_built.message}
            end
            give back {ok: yes, output: zx_rc_built.script, exit_code: 0, message: ""}
        end
        if zx_rc_command is "add" then
            set zx_rc_target to to_text(path.resolve("."))
            if length(zx_rc_args) > 0 then
                set zx_rc_target to zx_text_or(zx_rc_args[0], zx_rc_target)
            end
            set zx_rc_added to zx_add_persistent(zx_rc_target, {db: zx_rc_db_path, now: zx_rc_now, token: zx_rc_token, exclusions: zx_rc_exclusions, increment: zx_get(zx_rc_o, "score", DEFAULT_SCORE_INCREMENT), resolve: yes})
            if zx_rc_added.ok is no then
                give back {ok: no, output: "", exit_code: 3, message: zx_rc_added.message}
            end
            if zx_rc_added.excluded is yes then
                give back {ok: yes, output: "", exit_code: 0, message: zx_rc_added.message}
            end
            if zx_get(zx_rc_o, "json", no) is yes then
                give back {ok: yes, output: json.stringify({path: zx_rc_added.entry.path, rank: zx_rc_added.entry.rank, last_accessed: zx_rc_added.entry.last_accessed, score: zx_rc_added.score}), exit_code: 0, message: zx_rc_added.message}
            end
            give back {ok: yes, output: "", exit_code: 0, message: zx_rc_added.message}
        end
        if zx_rc_command is "remove" then
            set zx_rc_target to to_text(path.resolve("."))
            if length(zx_rc_args) > 0 then
                set zx_rc_target to zx_text_or(zx_rc_args[0], zx_rc_target)
            end
            set zx_rc_removed to zx_remove_persistent(zx_rc_target, {db: zx_rc_db_path, now: zx_rc_now, token: zx_rc_token, resolve: yes})
            if zx_rc_removed.ok is no then
                give back {ok: no, output: "", exit_code: 3, message: zx_rc_removed.message}
            end
            if zx_get(zx_rc_o, "json", no) is yes then
                give back {ok: yes, output: json.stringify({path: zx_rc_target, removed: zx_rc_removed.removed, count: length(zx_rc_removed.db.entries)}), exit_code: 0, message: zx_rc_removed.message}
            end
            give back {ok: yes, output: "", exit_code: 0, message: zx_rc_removed.message}
        end
        if zx_rc_command is "import" then
            if length(zx_rc_args) < 1 then
                give back {ok: no, output: "", exit_code: 2, message: "import needs a file"}
            end
            set zx_rc_imported to zx_import_database(zx_rc_args[0], {db: zx_rc_db_path, now: zx_rc_now, token: zx_rc_token})
            if zx_rc_imported.ok is no then
                give back {ok: no, output: "", exit_code: 3, message: zx_rc_imported.message}
            end
            if zx_get(zx_rc_o, "json", no) is yes then
                give back {ok: yes, output: json.stringify({imported: zx_rc_imported.imported, path: zx_rc_db_path, message: zx_rc_imported.message}), exit_code: 0, message: zx_rc_imported.message}
            end
            give back {ok: yes, output: "Imported " + to_text(zx_rc_imported.imported) + " entries.", exit_code: 0, message: zx_rc_imported.message}
        end
        if zx_rc_command is "export" then
            if length(zx_rc_args) < 1 then
                give back {ok: no, output: "", exit_code: 2, message: "export needs a file"}
            end
            set zx_rc_opened to zx_open_database(zx_rc_db_path, {now: zx_rc_now, token: zx_rc_token, migrate: yes})
            if zx_rc_opened.ok is no then
                give back {ok: no, output: "", exit_code: 3, message: zx_rc_opened.message}
            end
            set zx_rc_exported to zx_export_database(zx_rc_opened.db, zx_rc_args[0], {token: zx_rc_token})
            if zx_rc_exported.ok is no then
                give back {ok: no, output: "", exit_code: 3, message: zx_rc_exported.message}
            end
            give back {ok: yes, output: "Exported " + to_text(length(zx_rc_opened.db.entries)) + " entries.", exit_code: 0, message: ""}
        end
        if zx_rc_command is "doctor" then
            set zx_rc_opened to zx_open_database(zx_rc_db_path, {now: zx_rc_now, token: zx_rc_token, migrate: yes})
            if zx_rc_opened.ok is no then
                give back {ok: no, output: "", exit_code: 3, message: zx_rc_opened.message}
            end
            set zx_rc_saved to nothing
            set zx_rc_rebuilt to no
            if zx_get(zx_rc_o, "rebuild", no) is yes then
                set zx_rc_saved to zx_save_database(zx_rc_opened.db, zx_rc_opened.path, {merge: no, backup: yes, token: zx_rc_token, now: zx_rc_now})
                if zx_rc_saved.ok is no then
                    give back {ok: no, output: "", exit_code: 3, message: "cannot rebuild database: " + zx_rc_saved.message}
                end
                set zx_rc_rebuilt to yes
            end
            set zx_rc_report to {path: zx_rc_opened.path, entries: length(zx_rc_opened.db.entries), missing: zx_rc_opened.missing, corrupt: zx_rc_opened.corrupt, recovered: zx_rc_opened.recovered, legacy: zx_rc_opened.legacy, migrated: zx_rc_opened.migrated, rebuilt: zx_rc_rebuilt, source: zx_rc_opened.source, quarantine: zx_rc_opened.quarantine, message: zx_rc_opened.message}
            if zx_get(zx_rc_o, "json", no) is yes then
                give back {ok: yes, output: json.stringify(zx_rc_report), exit_code: 0, message: zx_rc_opened.message}
            end
            give back {ok: yes, output: "Database: " + zx_rc_opened.path + "\nEntries: " + to_text(length(zx_rc_opened.db.entries)) + "\nSource: " + zx_rc_opened.source + "\nCorrupt: " + to_text(zx_rc_opened.corrupt) + "\nRecovered: " + to_text(zx_rc_opened.recovered) + "\nLegacy migrated: " + to_text(zx_rc_opened.migrated) + "\nRebuilt: " + to_text(zx_rc_rebuilt), exit_code: 0, message: zx_rc_opened.message}
        end
        if zx_rc_command is "list" then
            set zx_rc_opened to zx_open_database(zx_rc_db_path, {now: zx_rc_now, token: zx_rc_token, migrate: yes})
            if zx_rc_opened.ok is no then
                give back {ok: no, output: "", exit_code: 3, message: zx_rc_opened.message}
            end
            set zx_rc_query to text.join(zx_rc_args, " ")
            set zx_rc_matches to zx_query_entries(zx_rc_opened.db, zx_rc_query, zx_rc_now, {exclusions: zx_rc_exclusions, limit: MAX_SEARCH_RESULTS})
            if zx_get(zx_rc_o, "json", no) is yes then
                give back {ok: yes, output: json.stringify(zx_json_entries(zx_rc_matches)), exit_code: 0, message: zx_rc_opened.message}
            end
            set zx_rc_paths to []
            for each zx_rc_match in zx_rc_matches
                set zx_rc_paths to push(zx_rc_paths, zx_rc_match.path)
            end
            give back {ok: yes, output: text.join(zx_rc_paths, "\n"), exit_code: 0, message: zx_rc_opened.message}
        end
        if zx_rc_command is "query" then
            set zx_rc_opened to zx_open_database(zx_rc_db_path, {now: zx_rc_now, token: zx_rc_token, migrate: yes})
            if zx_rc_opened.ok is no then
                give back {ok: no, output: "", exit_code: 3, message: zx_rc_opened.message}
            end
            set zx_rc_query to text.join(zx_rc_args, " ")
            set zx_rc_matches to zx_query_entries(zx_rc_opened.db, zx_rc_query, zx_rc_now, {exclusions: zx_rc_exclusions, limit: MAX_SEARCH_RESULTS})
            if zx_get(zx_rc_o, "list", no) is yes then
                if zx_get(zx_rc_o, "json", no) is yes then
                    give back {ok: yes, output: json.stringify(zx_json_entries(zx_rc_matches)), exit_code: 0, message: zx_rc_opened.message}
                end
                set zx_rc_paths to []
                for each zx_rc_match in zx_rc_matches
                    set zx_rc_paths to push(zx_rc_paths, zx_rc_match.path)
                end
                give back {ok: yes, output: text.join(zx_rc_paths, "\n"), exit_code: 0, message: zx_rc_opened.message}
            end
            if length(zx_rc_matches) is 0 then
                give back {ok: no, output: "", exit_code: 1, message: "no directory matches '" + text.trim(zx_rc_query) + "'"}
            end
            if zx_get(zx_rc_o, "json", no) is yes then
                give back {ok: yes, output: json.stringify(zx_json_entries([zx_rc_matches[0]])), exit_code: 0, message: zx_rc_opened.message}
            end
            give back {ok: yes, output: zx_rc_matches[0].path, exit_code: 0, message: zx_rc_opened.message}
        end
        if zx_rc_command is "zi" then
            set zx_rc_opened to zx_open_database(zx_rc_db_path, {now: zx_rc_now, token: zx_rc_token, migrate: yes})
            if zx_rc_opened.ok is no then
                give back {ok: no, output: "", exit_code: 3, message: zx_rc_opened.message}
            end
            set zx_rc_query to text.join(zx_rc_args, " ")
            set zx_rc_keys to zx_get(zx_rc_o, "keys", nothing)
            set zx_rc_pick to zx_get(zx_rc_o, "pick_index", nothing)
            set zx_rc_selected to zx_interactive_select(zx_rc_opened.db, zx_rc_query, zx_rc_keys, zx_rc_now, {exclusions: zx_rc_exclusions, pick_index: zx_rc_pick})
            if zx_rc_keys is nothing and zx_rc_pick is nothing then
                if length(zx_rc_selected.matches) is 0 then
                    give back {ok: no, output: "", exit_code: 1, message: "no directory matches '" + text.trim(zx_rc_query) + "'"}
                end
                set zx_rc_state to zx_picker_line_mode(zx_rc_selected.state)
                set zx_rc_selected to {ok: zx_rc_state.selected is not nothing, selected: zx_rc_state.selected, cancelled: zx_rc_state.cancelled, query: zx_rc_state.query, matches: zx_rc_state.filtered, state: zx_rc_state, message: zx_rc_state.message}
            end
            if zx_rc_selected.ok is no then
                give back {ok: no, output: "", exit_code: 1, message: zx_rc_selected.message}
            end
            if zx_get(zx_rc_o, "json", no) is yes then
                give back {ok: yes, output: json.stringify({path: zx_rc_selected.selected, query: zx_rc_selected.query}), exit_code: 0, message: zx_rc_opened.message}
            end
            give back {ok: yes, output: zx_rc_selected.selected, exit_code: 0, message: zx_rc_opened.message}
        end
        give back {ok: no, output: "", exit_code: 2, message: "unknown command: " + zx_rc_command}
    end
    to zx_main(zx_mn_argv)
        set zx_mn_options to zx_parse_args(zx_mn_argv)
        set zx_mn_result to zx_run_cli(zx_mn_options)
        if zx_mn_result.output is not "" then
            say zx_mn_result.output
        end
        if zx_mn_result.ok is no and zx_mn_result.message is not "" then
            console.error("Error: " + zx_mn_result.message)
        else if zx_mn_result.ok is yes and zx_mn_result.message is not "" then
            console.error("Warning: " + zx_mn_result.message)
        end
        give back zx_mn_result
    end

    // ---- Friendly public wrappers ----------------------------------------
    to add_visit(zx_p1, zx_p2, zx_p3, zx_p4)
        give back zx_add_visit(zx_p1, zx_p2, zx_p3, zx_p4)
    end
    to add_persistent(zx_p1, zx_p2)
        give back zx_add_persistent(zx_p1, zx_p2)
    end
    to remove_persistent(zx_p1, zx_p2)
        give back zx_remove_persistent(zx_p1, zx_p2)
    end
    to frecency(zx_p1, zx_p2)
        give back zx_frecency(zx_p1, zx_p2)
    end
    to query_entries(zx_p1, zx_p2, zx_p3, zx_p4)
        give back zx_query_entries(zx_p1, zx_p2, zx_p3, zx_p4)
    end
    to resolve_query(zx_p1, zx_p2, zx_p3, zx_p4)
        give back zx_resolve_query(zx_p1, zx_p2, zx_p3, zx_p4)
    end
    to interactive_select(zx_p1, zx_p2, zx_p3, zx_p4, zx_p5)
        give back zx_interactive_select(zx_p1, zx_p2, zx_p3, zx_p4, zx_p5)
    end
    to shell_hook(zx_p1, zx_p2)
        give back zx_shell_hook(zx_p1, zx_p2)
    end
    to build_shell_hook(zx_p1, zx_p2)
        give back zx_build_shell_hook(zx_p1, zx_p2)
    end
    to is_excluded(zx_p1, zx_p2)
        give back zx_excluded(zx_p1, zx_p2)
    end
    to glob_match(zx_p1, zx_p2)
        give back zx_glob_match(zx_p1, zx_p2)
    end
    to format_database(zx_p1)
        give back zx_format_database(zx_p1)
    end
    to parse_database(zx_p1, zx_p2)
        give back zx_parse_database(zx_p1, zx_p2)
    end
    to load_database(zx_p1)
        give back zx_load_database(zx_p1)
    end
    to save_database(zx_p1, zx_p2, zx_p3)
        give back zx_save_database(zx_p1, zx_p2, zx_p3)
    end
    to open_database(zx_p1, zx_p2)
        give back zx_open_database(zx_p1, zx_p2)
    end
    to import_database(zx_p1, zx_p2)
        give back zx_import_database(zx_p1, zx_p2)
    end
    to export_database(zx_p1, zx_p2, zx_p3)
        give back zx_export_database(zx_p1, zx_p2, zx_p3)
    end
    to main(zx_p1)
        give back zx_main(zx_p1)
    end
    export all
end
