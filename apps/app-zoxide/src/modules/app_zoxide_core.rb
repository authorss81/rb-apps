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
    constant MAX_EXCLUDE_PATTERNS to 2048
    constant MAX_EXCLUDE_PATTERN to 4096
    constant MAX_LEGACY_LINES to 200000
    constant MAX_REGEX_PATTERN to 512
    constant MAX_REGEX_QUANTIFIER to 16
    constant MAX_REGEX_QUANTIFIERS to 2
    constant MAX_REGEX_NFA_STATES to 16384
    constant MAX_GLOB_STEPS to 200000
    constant MAX_EXCLUSION_BUDGET_STEPS to 500000
    constant MAX_EXCLUSION_BUDGET_BYTES to 2097152
    constant MAX_EXCLUSION_PAIRS to 20000
    constant MAX_QUERY_BYTES to 4096
    constant MAX_PATH_LENGTH to 4096
    constant MAX_PICKER_KEY_LENGTH to 2048
    constant MAX_PICKER_QUERY_LENGTH to 2048
    constant MAX_PICKER_KEYS to 10000
    constant MAX_PICKER_WORK_STEPS to 2000000
    constant MAX_DECIMAL_INTEGER_DIGITS to 32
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

    // Test-only, in-process OS provider seam. Production leaves this as
    // nothing, so every permission/ownership/liveness decision is made from
    // real path.lstat and /proc metadata and fails closed when absent.
    set zx_test_os_provider to nothing

    to zx_test_seam_active_argv(zx_tsa_argv)
        // The metadata seam is compiled into this module but can only be
        // activated when this process was launched as `rb test ...`. The
        // executable itself and the test subcommand must be the first tokens
        // of /proc/self/cmdline; user arguments cannot opt into it.
        if not is_list(zx_tsa_argv) or length(zx_tsa_argv) < 2 then
            give back no
        end
        set zx_tsa_exe to zx_text_or(zx_tsa_argv[0], "")
        set zx_tsa_cmd to zx_text_or(zx_tsa_argv[1], "")
        if zx_tsa_cmd is not "test" then
            give back no
        end
        if zx_tsa_exe is not "rb" and text.ends_with(zx_tsa_exe, "/rb") is no then
            give back no
        end
        give back yes
    end
    to zx_test_seam_active()
        set zx_tsa_raw to ""
        try
            set zx_tsa_raw to files.read("/proc/self/cmdline")
        catch zx_tsa_problem
            give back no
        end
        if not is_text(zx_tsa_raw) or zx_byte_length(zx_tsa_raw) > 65536 then
            give back no
        end
        set zx_tsa_argv to []
        for each zx_tsa_part in text.split(zx_tsa_raw, NUL_BYTE)
            if zx_tsa_part is not "" then
                set zx_tsa_argv to push(zx_tsa_argv, zx_tsa_part)
            end
        end
        give back zx_test_seam_active_argv(zx_tsa_argv)
    end
    to zx_test_os_provider_get()
        if zx_test_seam_active() is no then
            give back nothing
        end
        give back zx_test_os_provider
    end
    to zx_test_os_provider_set(provider)
        if zx_test_seam_active() is no then
            give back no
        end
        if provider is nothing then
            set zx_test_os_provider to nothing
            give back yes
        end
        if not is_record(provider) then
            give back no
        end
        set zx_test_os_provider to provider
        give back yes
    end
    to zx_test_os_provider_default(root)
        if zx_test_seam_active() is no then
            give back no
        end
        if not is_text(root) or root is "" or text.starts_with(root, "/") is no or zx_text_has_control(root) or text.contains(root, NUL_BYTE) then
            give back no
        end
        set zx_test_os_provider to {
            root: root,
            home: root,
            uid: 1001,
            file_mode: 384,
            dir_mode: 448,
            umask: "0077",
            current_pid: 4242,
            current_start: 700,
            now: 5000,
            pids: {},
            symlinks: [],
            directories: []
        }
        give back yes
    end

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
    to zx_strict_decimal_integer_text(zx_sdi_value)
        if not is_text(zx_sdi_value) then
            give back no
        end
        set zx_sdi_clean to zx_sdi_value
        if zx_sdi_clean is "" or length(zx_sdi_clean) > MAX_DECIMAL_INTEGER_DIGITS then
            give back no
        end
        set zx_sdi_i to 0
        if zx_char_at(zx_sdi_clean, 0) is "-" then
            if length(zx_sdi_clean) <= 1 then
                give back no
            end
            set zx_sdi_i to 1
        end
        while zx_sdi_i < length(zx_sdi_clean)
            if text.index_of("0123456789", zx_char_at(zx_sdi_clean, zx_sdi_i)) is nothing then
                give back no
            end
            set zx_sdi_i to zx_sdi_i + 1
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
            if zx_strict_decimal_integer_text(zx_no_value) is no then
                give back zx_no_fallback
            end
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
        if zx_cc_cp < 0 or zx_cc_cp > 1114111 then
            give back yes
        end
        if zx_cc_cp < 32 or zx_cc_cp is 127 then
            give back yes
        end
        if zx_cc_cp >= 128 and zx_cc_cp <= 159 then
            give back yes
        end
        // Complete deterministic Unicode Cc/Cf/Zl/Zp/noncharacter/surrogate
        // ranges (Unicode 16.0): format controls, bidi overrides/isolates,
        // zero-width characters, tag characters, and line/paragraph separators.
        if zx_cc_cp >= 55296 and zx_cc_cp <= 57343 then
            give back yes
        end
        if zx_cc_cp >= 64976 and zx_cc_cp <= 65007 then
            give back yes
        end
        // Noncharacters at the end of every Unicode plane (U+nFFFE/U+nFFFF).
        if zx_cc_cp % 65536 >= 65534 then
            give back yes
        end
        if zx_cc_cp is 173 or zx_cc_cp is 1564 or zx_cc_cp is 1757 or zx_cc_cp is 1807 or zx_cc_cp is 6158 then
            give back yes
        end
        if zx_cc_cp >= 1536 and zx_cc_cp <= 1541 then
            give back yes
        end
        if zx_cc_cp >= 2192 and zx_cc_cp <= 2193 then
            give back yes
        end
        if zx_cc_cp is 2274 then
            give back yes
        end
        if zx_cc_cp >= 8203 and zx_cc_cp <= 8204 then
            give back yes
        end
        // U+200D ZERO WIDTH JOINER is intentionally permitted so emoji and
        // other joined grapheme clusters survive picker/query sanitization.
        if zx_cc_cp >= 8206 and zx_cc_cp <= 8207 then
            give back yes
        end
        if zx_cc_cp >= 8232 and zx_cc_cp <= 8238 then
            give back yes
        end
        if zx_cc_cp >= 8288 and zx_cc_cp <= 8292 then
            give back yes
        end
        if zx_cc_cp >= 8294 and zx_cc_cp <= 8303 then
            give back yes
        end
        if zx_cc_cp is 65279 then
            give back yes
        end
        if zx_cc_cp >= 65529 and zx_cc_cp <= 65535 then
            give back yes
        end
        if zx_cc_cp is 69821 or zx_cc_cp is 69837 then
            give back yes
        end
        if zx_cc_cp >= 78896 and zx_cc_cp <= 78911 then
            give back yes
        end
        if zx_cc_cp >= 113824 and zx_cc_cp <= 113827 then
            give back yes
        end
        if zx_cc_cp >= 119155 and zx_cc_cp <= 119162 then
            give back yes
        end
        if zx_cc_cp is 917505 then
            give back yes
        end
        if zx_cc_cp >= 917536 and zx_cc_cp <= 917631 then
            give back yes
        end
        give back no
    end
    to zx_read_bounded_text(zx_rbt_path, zx_rbt_limit)
        // Stream through open_lines/next_line with an aggregate byte cap so
        // callers never allocate an unbounded proc/environment payload first.
        if not is_text(zx_rbt_path) or zx_rbt_path is "" or not is_number(zx_rbt_limit) or zx_rbt_limit < 0 then
            give back ""
        end
        set zx_rbt_meta to zx_lstat_safe(zx_rbt_path)
        if zx_rbt_meta is nothing then
            give back ""
        end
        if zx_get(zx_rbt_meta, "is_symlink", no) is yes or zx_get(zx_rbt_meta, "kind", "") is not "file" then
            give back ""
        end
        set zx_rbt_size to zx_get(zx_rbt_meta, "size", nothing)
        if is_number(zx_rbt_size) and zx_rbt_size > zx_rbt_limit then
            give back ""
        end
        set zx_rbt_handle to nothing
        try
            set zx_rbt_handle to files.open_lines(zx_rbt_path)
        catch zx_rbt_open_problem
            set zx_rbt_handle to nothing
        end
        if zx_rbt_handle is nothing then
            give back ""
        end
        set zx_rbt_lines to []
        set zx_rbt_bytes to 0
        set zx_rbt_failed to no
        set zx_rbt_keep to yes
        while zx_rbt_keep is yes
            set zx_rbt_line to nothing
            try
                set zx_rbt_line to files.next_line(zx_rbt_handle)
            catch zx_rbt_problem
                set zx_rbt_failed to yes
                set zx_rbt_keep to no
            end
            if zx_rbt_failed is no then
                if zx_rbt_line is nothing then
                    set zx_rbt_keep to no
                else if is_text(zx_rbt_line) is no then
                    set zx_rbt_failed to yes
                    set zx_rbt_keep to no
                else
                    set zx_rbt_line_bytes to zx_byte_length(zx_rbt_line)
                    if length(zx_rbt_lines) > 0 then
                        set zx_rbt_bytes to zx_rbt_bytes + 1
                    end
                    set zx_rbt_bytes to zx_rbt_bytes + zx_rbt_line_bytes
                    if zx_rbt_bytes > zx_rbt_limit then
                        set zx_rbt_failed to yes
                        set zx_rbt_keep to no
                    else
                        set zx_rbt_lines to push(zx_rbt_lines, zx_rbt_line)
                    end
                end
            end
        end
        try
            files.close(zx_rbt_handle)
        catch zx_rbt_close_problem
        end
        if zx_rbt_failed is yes then
            give back ""
        end
        give back text.join(zx_rbt_lines, "\n")
    end
    to zx_read_proc_field(zx_rpf_path, zx_rpf_label)
        set zx_rpf_text to zx_read_bounded_text(zx_rpf_path, 65536)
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
    to zx_parse_proc_uid_text(zx_ppu_text)
        if not is_text(zx_ppu_text) or zx_byte_length(zx_ppu_text) > 65536 then
            give back ""
        end
        for each zx_ppu_line in text.split(zx_ppu_text, "\n")
            set zx_ppu_trimmed to text.trim(zx_ppu_line)
            if text.starts_with(zx_ppu_trimmed, "Uid:") then
                set zx_ppu_rest to text.trim(text.slice(zx_ppu_trimmed, 4, length(zx_ppu_trimmed) - 4))
                if zx_ppu_rest is "" then
                    give back ""
                end
                set zx_ppu_norm to text.replace(zx_ppu_rest, "\t", " ")
                set zx_ppu_fields to []
                for each zx_ppu_part in text.split(zx_ppu_norm, " ")
                    set zx_ppu_clean to text.trim(zx_ppu_part)
                    if zx_ppu_clean is not "" then
                        set zx_ppu_fields to push(zx_ppu_fields, zx_ppu_clean)
                    end
                end
                // Linux /proc/self/status Uid has exactly four integer fields.
                if length(zx_ppu_fields) is not 4 then
                    give back ""
                end
                for each zx_ppu_field in zx_ppu_fields
                    if length(zx_ppu_field) is 0 or length(zx_ppu_field) > 10 then
                        give back ""
                    end
                    set zx_ppu_i to 0
                    while zx_ppu_i < length(zx_ppu_field)
                        if text.index_of("0123456789", zx_char_at(zx_ppu_field, zx_ppu_i)) is nothing then
                            give back ""
                        end
                        set zx_ppu_i to zx_ppu_i + 1
                    end
                end
                set zx_ppu_num to zx_int_in_range(zx_ppu_fields[0], 0, 4294967295)
                if zx_ppu_num is nothing then
                    give back ""
                end
                give back to_text(zx_ppu_num)
            end
        end
        give back ""
    end
    to zx_current_uid()
        if is_record(zx_test_os_provider) then
            set zx_cu_provider to zx_int_in_range(zx_get(zx_test_os_provider, "uid", nothing), 0, 4294967295)
            if zx_cu_provider is not nothing then
                give back to_text(zx_cu_provider)
            end
        end
        set zx_cu_line to zx_read_proc_field("/proc/self/status", "Uid")
        give back zx_parse_proc_uid_text(zx_cu_line)
    end
    to zx_stat_private_ok(zx_spo_stat, zx_spo_required)
        if zx_spo_required is no then
            give back yes
        end
        if not is_record(zx_spo_stat) then
            give back no
        end
        if zx_get(zx_spo_stat, "is_symlink", no) is yes or zx_get(zx_spo_stat, "kind", "") is not "file" then
            give back no
        end
        set zx_spo_mode to zx_get(zx_spo_stat, "mode", nothing)
        if not is_number(zx_spo_mode) then
            give back no
        end
        if zx_finite_number(zx_spo_mode) is no or floor(zx_spo_mode) is not zx_spo_mode then
            give back no
        end
        if floor(zx_spo_mode) % 512 is not 384 then
            give back no
        end
        set zx_spo_uid to zx_get(zx_spo_stat, "uid", nothing)
        if zx_spo_uid is nothing then
            give back no
        end
        set zx_spo_my_uid to zx_int_value(zx_current_uid())
        set zx_spo_file_uid to zx_int_value(zx_spo_uid)
        if zx_spo_my_uid is nothing or zx_spo_file_uid is nothing then
            give back no
        end
        if zx_spo_my_uid is not zx_spo_file_uid then
            give back no
        end
        give back yes
    end
    to zx_stat_private_compatible(zx_spc_stat)
        // Strict metadata check: missing or partial mode/uid always fails
        // closed; lexical paths are never accepted as a substitute.
        give back zx_stat_private_ok(zx_spc_stat, yes)
    end
    to zx_directory_trusted_nonwritable(zx_dtn_stat)
        if not is_record(zx_dtn_stat) then
            give back no
        end
        if zx_get(zx_dtn_stat, "is_symlink", no) is yes or zx_get(zx_dtn_stat, "kind", "") is not "directory" then
            give back no
        end
        set zx_dtn_mode to zx_get(zx_dtn_stat, "mode", nothing)
        set zx_dtn_uid to zx_get(zx_dtn_stat, "uid", nothing)
        if not is_number(zx_dtn_mode) or zx_dtn_uid is nothing then
            give back no
        end
        if zx_finite_number(zx_dtn_mode) is no or floor(zx_dtn_mode) is not zx_dtn_mode then
            give back no
        end
        set zx_dtn_my_uid to zx_int_value(zx_current_uid())
        set zx_dtn_dir_uid to zx_int_value(zx_dtn_uid)
        if zx_dtn_my_uid is nothing or zx_dtn_dir_uid is nothing or zx_dtn_my_uid is not zx_dtn_dir_uid then
            give back no
        end
        // Reject group/other writable parents; common 0755/0711 HOME modes
        // are trusted because state files themselves must be 0600.
        if floor(zx_dtn_mode / 16) % 2 > 0 then
            give back no
        end
        if floor(zx_dtn_mode / 2) % 2 > 0 then
            give back no
        end
        give back yes
    end
    to zx_directory_trusted_compatible(zx_dtc_stat)
        // Strict metadata check: missing or partial mode/uid fails closed.
        give back zx_directory_trusted_nonwritable(zx_dtc_stat)
    end
    to zx_path_under_root(zx_pur_path, zx_pur_root)
        if not is_text(zx_pur_path) or not is_text(zx_pur_root) then
            give back no
        end
        if zx_pur_path is "" or zx_pur_root is "" or zx_pur_root is "/" then
            give back no
        end
        if text.starts_with(zx_pur_path, "/") is no or text.starts_with(zx_pur_root, "/") is no then
            give back no
        end
        if zx_pur_path is zx_pur_root then
            give back yes
        end
        if text.starts_with(zx_pur_path, zx_pur_root + "/") then
            give back yes
        end
        give back no
    end
    to zx_utf8_decode_bytes(zx_udb_bytes, zx_udb_start)
        if not is_list(zx_udb_bytes) or zx_udb_start < 0 or zx_udb_start >= length(zx_udb_bytes) then
            give back {ok: no, cp: -1, next: zx_udb_start, message: "truncated UTF-8 sequence"}
        end
        set zx_udb_b0 to zx_int_in_range(zx_udb_bytes[zx_udb_start], 0, 255)
        if zx_udb_b0 is nothing then
            give back {ok: no, cp: -1, next: zx_udb_start, message: "invalid UTF-8 byte"}
        end
        if zx_udb_b0 < 128 then
            give back {ok: yes, cp: zx_udb_b0, next: zx_udb_start + 1, message: ""}
        end
        set zx_udb_need to 0
        if zx_udb_b0 >= 194 and zx_udb_b0 <= 223 then
            set zx_udb_need to 2
        else if zx_udb_b0 >= 224 and zx_udb_b0 <= 239 then
            set zx_udb_need to 3
        else if zx_udb_b0 >= 240 and zx_udb_b0 <= 244 then
            set zx_udb_need to 4
        else
            give back {ok: no, cp: -1, next: zx_udb_start, message: "invalid UTF-8 leading byte"}
        end
        if zx_udb_start + zx_udb_need > length(zx_udb_bytes) then
            give back {ok: no, cp: -1, next: zx_udb_start, message: "truncated UTF-8 sequence"}
        end
        set zx_udb_b1 to zx_int_in_range(zx_udb_bytes[zx_udb_start + 1], 0, 255)
        if zx_udb_b1 is nothing or zx_udb_b1 < 128 or zx_udb_b1 > 191 then
            give back {ok: no, cp: -1, next: zx_udb_start, message: "invalid UTF-8 continuation byte"}
        end
        if zx_udb_need is 2 then
            set zx_udb_cp to (zx_udb_b0 - 192) * 64 + (zx_udb_b1 - 128)
            if zx_udb_cp < 128 then
                give back {ok: no, cp: -1, next: zx_udb_start, message: "overlong UTF-8 sequence"}
            end
            give back {ok: yes, cp: zx_udb_cp, next: zx_udb_start + 2, message: ""}
        end
        set zx_udb_b2 to zx_int_in_range(zx_udb_bytes[zx_udb_start + 2], 0, 255)
        if zx_udb_b2 is nothing or zx_udb_b2 < 128 or zx_udb_b2 > 191 then
            give back {ok: no, cp: -1, next: zx_udb_start, message: "invalid UTF-8 continuation byte"}
        end
        if zx_udb_need is 3 then
            set zx_udb_cp to (zx_udb_b0 - 224) * 4096 + (zx_udb_b1 - 128) * 64 + (zx_udb_b2 - 128)
            if zx_udb_cp < 2048 then
                give back {ok: no, cp: -1, next: zx_udb_start, message: "overlong UTF-8 sequence"}
            end
            if zx_udb_cp >= 55296 and zx_udb_cp <= 57343 then
                give back {ok: no, cp: -1, next: zx_udb_start, message: "UTF-8 surrogate codepoint"}
            end
            give back {ok: yes, cp: zx_udb_cp, next: zx_udb_start + 3, message: ""}
        end
        set zx_udb_b3 to zx_int_in_range(zx_udb_bytes[zx_udb_start + 3], 0, 255)
        if zx_udb_b3 is nothing or zx_udb_b3 < 128 or zx_udb_b3 > 191 then
            give back {ok: no, cp: -1, next: zx_udb_start, message: "invalid UTF-8 continuation byte"}
        end
        set zx_udb_cp to (zx_udb_b0 - 240) * 262144 + (zx_udb_b1 - 128) * 4096 + (zx_udb_b2 - 128) * 64 + (zx_udb_b3 - 128)
        if zx_udb_cp < 65536 then
            give back {ok: no, cp: -1, next: zx_udb_start, message: "overlong UTF-8 sequence"}
        end
        if zx_udb_cp > 1114111 then
            give back {ok: no, cp: -1, next: zx_udb_start, message: "UTF-8 codepoint is out of range"}
        end
        give back {ok: yes, cp: zx_udb_cp, next: zx_udb_start + 4, message: ""}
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
        set zx_ucp_decoded to zx_utf8_decode_bytes(zx_ucp_bytes, 0)
        if zx_ucp_decoded.ok is no or zx_ucp_decoded.next is not length(zx_ucp_bytes) then
            give back -1
        end
        give back zx_ucp_decoded.cp
    end
    to zx_truncate_utf8_bytes(zx_tub_value, zx_tub_limit)
        set zx_tub_text to zx_text_or(zx_tub_value, "")
        if not is_text(zx_tub_text) then
            give back ""
        end
        if zx_tub_limit <= 0 then
            give back ""
        end
        set zx_tub_bytes to []
        try
            set zx_tub_bytes to bytes.from_text(zx_tub_text)
        catch zx_tub_problem
            give back ""
        end
        if length(zx_tub_bytes) <= zx_tub_limit then
            give back zx_tub_text
        end
        set zx_tub_out to ""
        set zx_tub_used to 0
        set zx_tub_i to 0
        while zx_tub_i < length(zx_tub_text)
            set zx_tub_ch to zx_char_at(zx_tub_text, zx_tub_i)
            set zx_tub_ch_bytes to []
            try
                set zx_tub_ch_bytes to bytes.from_text(zx_tub_ch)
            catch zx_tub_ch_problem
                break
            end
            if zx_tub_used + length(zx_tub_ch_bytes) > zx_tub_limit then
                break
            end
            set zx_tub_out to zx_tub_out + zx_tub_ch
            set zx_tub_used to zx_tub_used + length(zx_tub_ch_bytes)
            set zx_tub_i to zx_tub_i + 1
        end
        give back zx_tub_out
    end
    to zx_text_has_path_control(zx_tpc_value)
        if not is_text(zx_tpc_value) then
            give back yes
        end
        set zx_tpc_i to 0
        while zx_tpc_i < length(zx_tpc_value)
            set zx_tpc_cp to zx_utf8_cp_at(zx_tpc_value, zx_tpc_i)
            if zx_cp_is_control(zx_tpc_cp) then
                give back yes
            end
            set zx_tpc_i to zx_tpc_i + 1
        end
        give back no
    end
    to zx_text_has_legacy_path_control(zx_tlc_value)
        if not is_text(zx_tlc_value) then
            give back yes
        end
        set zx_tlc_i to 0
        while zx_tlc_i < length(zx_tlc_value)
            set zx_tlc_cp to zx_utf8_cp_at(zx_tlc_value, zx_tlc_i)
            // Legacy exports escape LF/CR; preserve LF compatibility while
            // rejecting every other terminal control character.
            if zx_cp_is_control(zx_tlc_cp) and zx_tlc_cp is not 10 and zx_tlc_cp is not 13 then
                give back yes
            end
            set zx_tlc_i to zx_tlc_i + 1
        end
        give back no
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
    to zx_utf8_codepoint(zx_uc_ch)
        if not is_text(zx_uc_ch) then
            give back -1
        end
        set zx_uc_bytes to []
        try
            set zx_uc_bytes to bytes.from_text(zx_uc_ch)
        catch zx_uc_problem
            give back -1
        end
        if length(zx_uc_bytes) is 0 then
            give back -1
        end
        set zx_uc_decoded to zx_utf8_decode_bytes(zx_uc_bytes, 0)
        if zx_uc_decoded.ok is no or zx_uc_decoded.next is not length(zx_uc_bytes) then
            give back -1
        end
        give back zx_uc_decoded.cp
    end
    to zx_contains_control_char(zx_ccc_text)
        if not is_text(zx_ccc_text) then
            give back yes
        end
        set zx_ccc_i to 0
        while zx_ccc_i < length(zx_ccc_text)
            set zx_ccc_cp to zx_utf8_codepoint(zx_char_at(zx_ccc_text, zx_ccc_i))
            if zx_ccc_cp < 0 or zx_cp_is_control(zx_ccc_cp) then
                give back yes
            end
            set zx_ccc_i to zx_ccc_i + 1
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
        set zx_sm_text to zx_truncate_utf8_bytes(zx_sm_text, 4096)
        set zx_sm_safe to zx_terminal_safe(zx_sm_text)
        if zx_byte_length(zx_sm_safe) > 4096 then
            set zx_sm_safe to zx_truncate_utf8_bytes(zx_sm_safe, 4096)
        end
        give back zx_sm_safe
    end
    to zx_format_path_record(zx_fpr_path)
        // One path per line protocol: escape record separators and all
        // terminal/Unicode format controls so stored paths cannot inject lines.
        give back zx_terminal_safe(zx_text_or(zx_fpr_path, ""))
    end
    to zx_sanitize_output(zx_so_value)
        set zx_so_text to zx_text_or(zx_so_value, "")
        set zx_so_parts to []
        set zx_so_i to 0
        while zx_so_i < length(zx_so_text)
            set zx_so_ch to zx_char_at(zx_so_text, zx_so_i)
            set zx_so_cp to zx_utf8_cp_at(zx_so_text, zx_so_i)
            if zx_so_cp is 10 then
                set zx_so_parts to push(zx_so_parts, "\\n")
            else if zx_so_cp is 9 then
                set zx_so_parts to push(zx_so_parts, bytes.text([9]))
            else if zx_cp_is_control(zx_so_cp) then
                if zx_so_cp is 13 then
                    set zx_so_parts to push(zx_so_parts, "\\r")
                else if zx_so_cp is 27 then
                    set zx_so_parts to push(zx_so_parts, "\\e")
                else
                    set zx_so_parts to push(zx_so_parts, "?")
                end
            else
                set zx_so_parts to push(zx_so_parts, zx_so_ch)
            end
            set zx_so_i to zx_so_i + 1
        end
        give back text.join(zx_so_parts, "")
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
        if text.contains(zx_st_value, NUL_BYTE) or zx_text_has_control(zx_st_value) then
            give back ""
        end
        if text.trim(zx_st_value) is not zx_st_value then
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
    to zx_os_list_has_text(zx_olht_list, zx_olht_value)
        if not is_list(zx_olht_list) or not is_text(zx_olht_value) then
            give back no
        end
        for each zx_olht_item in zx_olht_list
            if zx_olht_item is zx_olht_value then
                give back yes
            end
        end
        give back no
    end
    to zx_os_provider_apply_metadata(zx_opam_path, zx_opam_stat)
        if not is_record(zx_test_os_provider) then
            give back zx_opam_stat
        end
        if zx_os_list_has_text(zx_get(zx_test_os_provider, "symlinks", []), zx_opam_path) is yes then
            give back {kind: "symlink", is_symlink: yes, size: 0}
        end
        set zx_opam_uid to zx_get(zx_test_os_provider, "uid", nothing)
        if zx_os_list_has_text(zx_get(zx_test_os_provider, "directories", []), zx_opam_path) is yes then
            set zx_opam_dmode to zx_get(zx_test_os_provider, "dir_mode", nothing)
            if zx_os_list_has_text(zx_get(zx_test_os_provider, "writable_directories", []), zx_opam_path) is yes then
                set zx_opam_dmode to 511
            end
            if zx_opam_uid is not nothing and is_number(zx_opam_dmode) then
                give back {kind: "directory", is_symlink: no, size: 0, mode: zx_opam_dmode, uid: zx_opam_uid}
            end
        end
        if not is_record(zx_opam_stat) then
            give back zx_opam_stat
        end
        if zx_get(zx_opam_stat, "kind", "") is "symlink" or zx_get(zx_opam_stat, "is_symlink", no) is yes then
            give back zx_opam_stat
        end
        set zx_opam_root to zx_get(zx_test_os_provider, "root", "")
        if not is_text(zx_opam_root) or zx_opam_root is "" then
            give back zx_opam_stat
        end
        if zx_opam_path is not zx_opam_root and text.starts_with(zx_opam_path, zx_opam_root + "/") is no then
            give back zx_opam_stat
        end
        set zx_opam_kind to zx_get(zx_opam_stat, "kind", "")
        set zx_opam_mode to nothing
        if zx_opam_kind is "file" then
            set zx_opam_mode to zx_get(zx_test_os_provider, "file_mode", nothing)
        else if zx_opam_kind is "directory" then
            set zx_opam_mode to zx_get(zx_test_os_provider, "dir_mode", nothing)
        else
            give back zx_opam_stat
        end
        if zx_opam_mode is nothing or zx_opam_uid is nothing then
            give back zx_opam_stat
        end
        give back {kind: zx_opam_kind, is_symlink: zx_get(zx_opam_stat, "is_symlink", no), size: zx_get(zx_opam_stat, "size", 0), mode: zx_opam_mode, uid: zx_opam_uid}
    end
    to zx_lstat_safe(zx_ls_path)
        if not is_text(zx_ls_path) or zx_ls_path is "" then
            give back nothing
        end
        set zx_ls_stat to nothing
        try
            set zx_ls_maybe to path.lstat(zx_ls_path)
            if is_record(zx_ls_maybe) then
                set zx_ls_stat to zx_ls_maybe
            end
        catch zx_ls_problem
            set zx_ls_stat to nothing
        end
        give back zx_os_provider_apply_metadata(zx_ls_path, zx_ls_stat)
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
    to zx_current_pid()
        if is_record(zx_test_os_provider) then
            set zx_cp_provider to zx_int_in_range(zx_get(zx_test_os_provider, "current_pid", nothing), 1, MAX_SAFE_INTEGER)
            if zx_cp_provider is not nothing then
                give back zx_cp_provider
            end
            give back 0
        end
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
    to zx_os_provider_pid_entry(zx_oppe_pid)
        if not is_record(zx_test_os_provider) then
            give back nothing
        end
        set zx_oppe_pids to zx_get(zx_test_os_provider, "pids", {})
        if is_record(zx_oppe_pids) then
            for each zx_oppe_key in keys(zx_oppe_pids)
                if zx_oppe_key is to_text(zx_oppe_pid) then
                    set zx_oppe_value to zx_get(zx_oppe_pids, zx_oppe_key, nothing)
                    if is_record(zx_oppe_value) then
                        give back zx_oppe_value
                    end
                end
            end
        end
        set zx_oppe_current to zx_int_in_range(zx_get(zx_test_os_provider, "current_pid", nothing), 1, MAX_SAFE_INTEGER)
        if zx_oppe_current is not nothing and zx_oppe_current is zx_oppe_pid then
            give back {alive: yes, started: zx_get(zx_test_os_provider, "current_start", nothing)}
        end
        give back {alive: no, started: nothing}
    end
    to zx_proc_start_time(zx_pst_pid)
        set zx_pst_num to zx_int_in_range(zx_pst_pid, 1, MAX_SAFE_INTEGER)
        if zx_pst_num is nothing then
            give back nothing
        end
        if is_record(zx_test_os_provider) then
            set zx_pst_entry to zx_os_provider_pid_entry(zx_pst_num)
            if not is_record(zx_pst_entry) or zx_get(zx_pst_entry, "alive", no) is no then
                give back nothing
            end
            give back zx_int_in_range(zx_get(zx_pst_entry, "started", nothing), 0, MAX_SAFE_INTEGER)
        end
        set zx_pst_text to ""
        try
            set zx_pst_text to files.read("/proc/" + to_text(zx_pst_num) + "/stat")
        catch zx_pst_problem
            give back nothing
        end
        if zx_byte_length(zx_pst_text) > 65536 then
            give back nothing
        end
        set zx_pst_last to -1
        set zx_pst_i to 0
        while zx_pst_i < length(zx_pst_text)
            if zx_char_at(zx_pst_text, zx_pst_i) is ")" then
                set zx_pst_last to zx_pst_i
            end
            set zx_pst_i to zx_pst_i + 1
        end
        if zx_pst_last < 0 or zx_pst_last + 1 >= length(zx_pst_text) then
            give back nothing
        end
        set zx_pst_rest to text.trim(text.slice(zx_pst_text, zx_pst_last + 1, length(zx_pst_text) - zx_pst_last - 1))
        set zx_pst_fields to []
        for each zx_pst_field in text.split(zx_pst_rest, " ")
            if text.trim(zx_pst_field) is not "" then
                set zx_pst_fields to push(zx_pst_fields, text.trim(zx_pst_field))
            end
        end
        if length(zx_pst_fields) <= 19 then
            give back nothing
        end
        return zx_int_in_range(zx_pst_fields[19], 0, MAX_SAFE_INTEGER)
    end
    to zx_proc_umask_text()
        if is_record(zx_test_os_provider) then
            set zx_pum_provider to zx_get(zx_test_os_provider, "umask", "")
            if is_text(zx_pum_provider) then
                give back zx_pum_provider
            end
            give back ""
        end
        set zx_pum_line to zx_read_proc_field("/proc/self/status", "Umask")
        if not is_text(zx_pum_line) then
            give back ""
        end
        if text.starts_with(zx_pum_line, "Umask:") is no then
            give back ""
        end
        set zx_pum_value to text.trim(text.slice(zx_pum_line, 6, length(zx_pum_line) - 6))
        if length(zx_pum_value) < 3 or length(zx_pum_value) > 4 then
            give back ""
        end
        try
            if regex.is_match(zx_pum_value, "^[0-7]{3,4}$") is no then
                give back ""
            end
        catch zx_pum_problem
            give back ""
        end
        give back zx_pum_value
    end
    to zx_parse_umask_value(zx_puv_text)
        if not is_text(zx_puv_text) then
            give back nothing
        end
        set zx_puv_clean to text.trim(zx_puv_text)
        if length(zx_puv_clean) < 3 or length(zx_puv_clean) > 4 then
            give back nothing
        end
        set zx_puv_value to 0
        set zx_puv_i to 0
        while zx_puv_i < length(zx_puv_clean)
            set zx_puv_digit to text.index_of("01234567", zx_char_at(zx_puv_clean, zx_puv_i))
            if zx_puv_digit is nothing then
                give back nothing
            end
            set zx_puv_value to zx_puv_value * 8 + zx_puv_digit
            set zx_puv_i to zx_puv_i + 1
        end
        give back zx_puv_value
    end
    to zx_umask_blocks_group_other_write(zx_ubg_text)
        set zx_ubg_value to zx_parse_umask_value(zx_ubg_text)
        if zx_ubg_value is nothing then
            give back no
        end
        set zx_ubg_group_write to floor(zx_ubg_value / 16) % 2
        set zx_ubg_other_write to floor(zx_ubg_value / 2) % 2
        if zx_ubg_group_write is 1 and zx_ubg_other_write is 1 then
            give back yes
        end
        give back no
    end
    to zx_creation_permissions_ok()
        return zx_umask_blocks_group_other_write(zx_proc_umask_text())
    end
    to zx_pid_alive(zx_pa_pid)
        if not is_number(zx_pa_pid) then
            give back yes
        end
        set zx_pa_int to zx_int_value(zx_pa_pid)
        if zx_pa_int is nothing or zx_pa_int <= 0 then
            give back yes
        end
        if is_record(zx_test_os_provider) then
            set zx_pa_entry to zx_os_provider_pid_entry(zx_pa_int)
            if is_record(zx_pa_entry) and zx_get(zx_pa_entry, "alive", no) is yes then
                give back yes
            end
            give back no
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
    to zx_parse_home_env_text(zx_peh_text)
        if not is_text(zx_peh_text) or zx_byte_length(zx_peh_text) > 1048576 then
            give back ""
        end
        set zx_peh_home to ""
        for each zx_peh_entry in text.split(zx_peh_text, NUL_BYTE)
            set zx_peh_sep to text.index_of(zx_peh_entry, "=")
            if zx_peh_sep is not nothing then
                set zx_peh_key to text.slice(zx_peh_entry, 0, zx_peh_sep)
                if zx_peh_key is "HOME" then
                    set zx_peh_home to text.slice(zx_peh_entry, zx_peh_sep + 1, length(zx_peh_entry) - zx_peh_sep - 1)
                end
            end
        end
        // Validate the raw HOME value exactly as stored. Trimming would rewrite
        // a legitimate path with surrounding spaces or hide control chars.
        if zx_peh_home is "" or text.starts_with(zx_peh_home, "/") is no or zx_text_has_control(zx_peh_home) then
            give back ""
        end
        if text.contains(zx_peh_home, NUL_BYTE) then
            give back ""
        end
        return zx_lexical_abs(zx_peh_home)
    end
    to zx_os_home_candidate()
        if is_record(zx_test_os_provider) then
            set zx_ohc_home to zx_get(zx_test_os_provider, "home", "")
            if not is_text(zx_ohc_home) or zx_ohc_home is "" or text.starts_with(zx_ohc_home, "/") is no or zx_text_has_control(zx_ohc_home) or text.contains(zx_ohc_home, NUL_BYTE) then
                give back ""
            end
            give back zx_lexical_abs(zx_ohc_home)
        end
        set zx_ohc_env to zx_read_bounded_text("/proc/self/environ", 1048576)
        if zx_byte_length(zx_ohc_env) > 1048576 then
            give back ""
        end
        give back zx_parse_home_env_text(zx_ohc_env)
    end
    to zx_home_dir()
        // HOME is only accepted after its real directory metadata proves a
        // non-shared, current-user-owned directory that group/other cannot
        // write. A metadata-less lstat fails closed.
        set zx_hd_home to zx_os_home_candidate()
        if zx_hd_home is not "" and zx_hd_home is not "/" then
            set zx_hd_stat to zx_lstat_safe(zx_hd_home)
            if zx_hd_stat is not nothing and zx_directory_trusted_nonwritable(zx_hd_stat) is yes then
                give back zx_hd_home
            end
        end
        set zx_hd_runtime to zx_user_runtime_root()
        if zx_hd_runtime is not "" then
            give back zx_hd_runtime
        end
        give back ""
    end
    to zx_user_runtime_root()
        // The exact platform per-user runtime root is accepted only with
        // verified current-uid ownership and no group/other permissions.
        set zx_urr_uid to zx_current_uid()
        if zx_urr_uid is "" then
            give back ""
        end
        set zx_urr_root to "/run/user/" + zx_urr_uid
        set zx_urr_meta to zx_lstat_safe(zx_urr_root)
        if zx_urr_meta is nothing or zx_directory_trusted_nonwritable(zx_urr_meta) is no then
            give back ""
        end
        set zx_urr_mode to zx_get(zx_urr_meta, "mode", nothing)
        if not is_number(zx_urr_mode) or floor(zx_urr_mode) is not zx_urr_mode then
            give back ""
        end
        if floor(zx_urr_mode) % 64 is not 0 then
            give back ""
        end
        give back zx_urr_root
    end
    to zx_runtime_root_exact(zx_rre_path)
        if not is_text(zx_rre_path) or zx_rre_path is "" then
            give back no
        end
        set zx_rre_uid to zx_current_uid()
        if zx_rre_uid is "" then
            give back no
        end
        set zx_rre_expect to zx_lexical_abs("/run/user/" + zx_rre_uid)
        set zx_rre_abs to zx_lexical_abs(zx_rre_path)
        if zx_rre_expect is "" or zx_rre_abs is "" or zx_rre_expect is not zx_rre_abs then
            give back no
        end
        set zx_rre_meta to zx_lstat_safe(zx_rre_abs)
        if zx_rre_meta is nothing or zx_directory_trusted_nonwritable(zx_rre_meta) is no then
            give back no
        end
        set zx_rre_mode to zx_get(zx_rre_meta, "mode", nothing)
        if not is_number(zx_rre_mode) or floor(zx_rre_mode) is not zx_rre_mode then
            give back no
        end
        if floor(zx_rre_mode) % 64 is not 0 then
            give back no
        end
        give back yes
    end
    to zx_trusted_state_root_for(zx_tsr_path)
        if not is_text(zx_tsr_path) or zx_tsr_path is "" then
            give back ""
        end
        if text.contains(zx_tsr_path, NUL_BYTE) or zx_text_has_control(zx_tsr_path) then
            give back ""
        end
        set zx_tsr_abs to zx_lexical_abs(zx_tsr_path)
        if zx_tsr_abs is "" or zx_tsr_abs is "/" then
            give back ""
        end
        for each zx_tsr_bad in ["/tmp", "/var/tmp", "/dev/shm", "/run/shm", "/srv", "/opt", "/mnt", "/media", "/etc", "/usr", "/bin", "/sbin", "/lib", "/lib64", "/boot", "/sys", "/proc", "/dev", "/var"]
            if zx_path_under_root(zx_tsr_abs, zx_tsr_bad) is yes then
                give back ""
            end
        end
        set zx_tsr_uid to zx_current_uid()
        if zx_path_under_root(zx_tsr_abs, "/root") is yes and zx_tsr_uid is not "0" then
            give back ""
        end
        if zx_path_under_root(zx_tsr_abs, "/run/user") is yes then
            if zx_tsr_uid is "" then
                give back ""
            end
            set zx_tsr_runtime to "/run/user/" + zx_tsr_uid
            if zx_path_under_root(zx_tsr_abs, zx_tsr_runtime) is no then
                give back ""
            end
            if zx_runtime_root_exact(zx_tsr_runtime) is no then
                give back ""
            end
            return zx_tsr_runtime
        end
        set zx_tsr_home to zx_home_dir()
        if zx_tsr_home is not "" and zx_path_under_root(zx_tsr_abs, zx_tsr_home) is yes then
            return zx_tsr_home
        end
        give back ""
    end
    to zx_state_root_trusted(zx_srt_path)
        give back zx_trusted_state_root_for(zx_srt_path) is not ""
    end
    to zx_ancestors_trusted_from_root(zx_atf_path, zx_atf_root)
        if not is_text(zx_atf_path) or not is_text(zx_atf_root) or zx_atf_root is "" or zx_atf_root is "/" then
            give back no
        end
        set zx_atf_abs to zx_lexical_abs(zx_atf_path)
        set zx_atf_root_abs to zx_lexical_abs(zx_atf_root)
        if zx_atf_abs is "" or zx_atf_root_abs is "" or zx_path_under_root(zx_atf_abs, zx_atf_root_abs) is no then
            give back no
        end
        // Validate the exact trusted root itself and every directory component
        // down to the immediate parent. Missing intermediates, symlinks, wrong
        // ownership, or group/other-writable directories all fail closed.
        set zx_atf_root_stat to zx_lstat_safe(zx_atf_root_abs)
        if zx_atf_root_stat is nothing or zx_directory_trusted_nonwritable(zx_atf_root_stat) is no then
            give back no
        end
        set zx_atf_rel to ""
        if zx_atf_abs is not zx_atf_root_abs then
            set zx_atf_rel to text.slice(zx_atf_abs, length(zx_atf_root_abs) + 1, length(zx_atf_abs) - length(zx_atf_root_abs) - 1)
        end
        set zx_atf_parts to []
        if zx_atf_rel is not "" then
            set zx_atf_parts to text.split(zx_atf_rel, "/")
        end
        // The final component is the state leaf (or candidate leaf); validate
        // every component before it. If the caller already passed a parent
        // directory path, the loop validates all of its components too below.
        set zx_atf_prefix to zx_atf_root_abs
        set zx_atf_count to length(zx_atf_parts)
        set zx_atf_i to 0
        while zx_atf_i < zx_atf_count - 1
            if zx_atf_parts[zx_atf_i] is not "" then
                set zx_atf_prefix to zx_atf_prefix + "/" + zx_atf_parts[zx_atf_i]
                set zx_atf_meta to zx_lstat_safe(zx_atf_prefix)
                if zx_atf_meta is nothing or zx_directory_trusted_nonwritable(zx_atf_meta) is no then
                    give back no
                end
            end
            set zx_atf_i to zx_atf_i + 1
        end
        give back yes
    end
    to zx_per_user_root_exact(zx_pure_path)
        if not is_text(zx_pure_path) or zx_pure_path is "" then
            give back no
        end
        set zx_pure_abs to zx_lexical_abs(zx_pure_path)
        if zx_pure_abs is "" or zx_pure_abs is "/" then
            give back no
        end
        set zx_pure_home to zx_home_dir()
        if zx_pure_home is not "" and zx_pure_abs is zx_lexical_abs(zx_pure_home) then
            give back yes
        end
        set zx_pure_uid to zx_current_uid()
        if zx_pure_uid is not "" then
            if zx_runtime_root_exact("/run/user/" + zx_pure_uid) is yes and zx_pure_abs is zx_lexical_abs("/run/user/" + zx_pure_uid) then
                give back yes
            end
        end
        give back no
    end
    to zx_per_user_path_with(zx_puw_home, zx_puw_uid, zx_puw_name)
        if not is_text(zx_puw_name) or zx_puw_name is "" or text.contains(zx_puw_name, "/") or text.contains(zx_puw_name, NUL_BYTE) or zx_text_has_control(zx_puw_name) or zx_puw_name is "." or zx_puw_name is ".." then
            give back ""
        end
        if is_text(zx_puw_home) and zx_puw_home is not "" then
            set zx_puw_home_abs to zx_lexical_abs(zx_puw_home)
            if zx_puw_home_abs is not "" and zx_puw_home_abs is not "/" then
                return zx_lexical_abs(zx_puw_home_abs + "/" + zx_puw_name)
            end
        end
        set zx_puw_runtime to zx_user_runtime_root()
        if zx_puw_runtime is "" then
            give back ""
        end
        return zx_lexical_abs(zx_puw_runtime + "/" + zx_puw_name)
    end
    to zx_per_user_path(zx_pup_name)
        give back zx_per_user_path_with(zx_home_dir(), zx_current_uid(), zx_pup_name)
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
    to zx_parent_path_trusted(zx_ppt_path)
        if not is_text(zx_ppt_path) or zx_ppt_path is "" then
            give back no
        end
        if text.contains(zx_ppt_path, NUL_BYTE) or zx_text_has_control(zx_ppt_path) or zx_byte_length(zx_ppt_path) > MAX_PATH_LENGTH then
            give back no
        end
        set zx_ppt_abs to zx_lexical_abs(zx_ppt_path)
        if zx_ppt_abs is "" or zx_ppt_abs is "/" then
            give back no
        end
        if zx_sensitive_path(zx_ppt_abs) is yes then
            give back no
        end
        if zx_path_has_symlink_component(zx_ppt_abs) is yes then
            give back no
        end
        set zx_ppt_raw to path.parent(zx_ppt_abs)
        if zx_ppt_raw is nothing then
            give back no
        end
        set zx_ppt_parent to to_text(zx_ppt_raw)
        if zx_ppt_parent is "" or zx_ppt_parent is zx_ppt_abs then
            give back no
        end
        set zx_ppt_root to zx_trusted_state_root_for(zx_ppt_parent)
        if zx_ppt_root is "" then
            give back no
        end
        if zx_path_under_root(zx_ppt_parent, zx_ppt_root) is no then
            give back no
        end
        // Walk every ancestor from the exact trusted root through the
        // immediate parent; each must be a real, trusted, non-writable dir.
        set zx_ppt_root_stat to zx_lstat_safe(zx_ppt_root)
        if zx_ppt_root_stat is nothing or zx_directory_trusted_nonwritable(zx_ppt_root_stat) is no then
            give back no
        end
        set zx_ppt_rel to ""
        if zx_ppt_parent is not zx_ppt_root then
            set zx_ppt_rel to text.slice(zx_ppt_parent, length(zx_ppt_root) + 1, length(zx_ppt_parent) - length(zx_ppt_root) - 1)
        end
        set zx_ppt_prefix to zx_ppt_root
        if zx_ppt_rel is not "" then
            for each zx_ppt_part in text.split(zx_ppt_rel, "/")
                if zx_ppt_part is not "" then
                    set zx_ppt_prefix to zx_ppt_prefix + "/" + zx_ppt_part
                    set zx_ppt_meta to zx_lstat_safe(zx_ppt_prefix)
                    if zx_ppt_meta is nothing or zx_directory_trusted_nonwritable(zx_ppt_meta) is no then
                        give back no
                    end
                end
            end
        end
        set zx_ppt_stat to zx_lstat_safe(zx_ppt_parent)
        if zx_ppt_stat is nothing or zx_ppt_prefix is not zx_ppt_parent then
            give back no
        end
        give back zx_directory_trusted_nonwritable(zx_ppt_stat)
    end
    to zx_private_state_path_trusted(zx_psp_path)
        if not is_text(zx_psp_path) or zx_psp_path is "" then
            give back no
        end
        if text.contains(zx_psp_path, NUL_BYTE) or zx_text_has_control(zx_psp_path) then
            give back no
        end
        set zx_psp_abs to zx_lexical_abs(zx_psp_path)
        if zx_psp_abs is "" then
            give back no
        end
        for each zx_psp_prefix in ["/tmp", "/var/tmp", "/dev/shm", "/run/shm"]
            if zx_psp_abs is zx_psp_prefix or text.starts_with(zx_psp_abs, zx_psp_prefix + "/") then
                give back no
            end
        end
        if zx_sensitive_path(zx_psp_abs) is yes then
            give back no
        end
        if zx_path_has_symlink_component(zx_psp_abs) is yes then
            give back no
        end
        if zx_state_root_trusted(zx_psp_abs) is no then
            give back no
        end
        if zx_parent_is_directory(zx_psp_abs) is no then
            give back no
        end
        if zx_parent_path_trusted(zx_psp_abs) is no then
            give back no
        end
        give back yes
    end
    to zx_stat_private_for_path(zx_spfp_path, zx_spfp_stat)
        // Strict metadata-only policy: absent or partial mode/uid always
        // fails closed, regardless of the lexical path.
        if not is_record(zx_spfp_stat) then
            give back no
        end
        give back zx_stat_private_ok(zx_spfp_stat, yes)
    end
    to zx_private_status_ok(zx_pso_path, zx_pso_status)
        if not is_record(zx_pso_status) then
            give back no
        end
        if zx_get(zx_pso_status, "exists", no) is no or zx_get(zx_pso_status, "ok", no) is no then
            give back no
        end
        set zx_pso_stat to zx_get(zx_pso_status, "stat", nothing)
        if not is_record(zx_pso_stat) then
            give back no
        end
        if zx_stat_private_for_path(zx_pso_path, zx_pso_stat) is no then
            give back no
        end
        give back yes
    end
    to zx_stage_private_copy(zx_spc_path, zx_spc_text)
        // Build a complete staging file with exclusive creation so the
        // destination is never visible as an empty/malformed state file.
        if not is_text(zx_spc_path) or zx_spc_path is "" or not is_text(zx_spc_text) then
            give back no
        end
        if zx_byte_length(zx_spc_path) > MAX_PATH_LENGTH then
            give back no
        end
        if zx_private_state_path_trusted(zx_spc_path) is no then
            give back no
        end
        set zx_spc_created to no
        try
            if files.create_exclusive(zx_spc_path, "", 384) is yes then
                set zx_spc_created to yes
            end
        catch zx_spc_problem
            set zx_spc_created to no
        end
        if zx_spc_created is no then
            give back no
        end
        set zx_spc_pre to zx_regular_file_status(zx_spc_path)
        if zx_spc_pre.exists is no or zx_spc_pre.ok is no or zx_number_or(zx_get(zx_spc_pre, "stat", {}).size, -1) is not 0 then
            zx_remove_quiet(zx_spc_path)
            give back no
        end
        if zx_private_status_ok(zx_spc_path, zx_spc_pre) is no then
            zx_remove_quiet(zx_spc_path)
            give back no
        end
        try
            files.write(zx_spc_path, zx_spc_text)
        catch zx_spc_write_problem
            zx_remove_quiet(zx_spc_path)
            give back no
        end
        set zx_spc_post to zx_regular_file_status(zx_spc_path)
        if zx_spc_post.exists is no or zx_spc_post.ok is no or zx_number_or(zx_get(zx_spc_post, "stat", {}).size, -1) is not zx_byte_length(zx_spc_text) then
            zx_remove_quiet(zx_spc_path)
            give back no
        end
        if zx_private_status_ok(zx_spc_path, zx_spc_post) is no then
            zx_remove_quiet(zx_spc_path)
            give back no
        end
        give back yes
    end
    to zx_create_private_file(zx_cpf_path, zx_cpf_text)
        if not is_text(zx_cpf_path) or zx_cpf_path is "" or not is_text(zx_cpf_text) then
            give back no
        end
        if zx_byte_length(zx_cpf_path) > MAX_PATH_LENGTH then
            give back no
        end
        if zx_private_state_path_trusted(zx_cpf_path) is no then
            give back no
        end
        if zx_lstat_safe(zx_cpf_path) is not nothing then
            give back no
        end
        set zx_cpf_stage to zx_cpf_path + ".stage." + zx_effective_token("")
        if zx_byte_length(zx_cpf_stage) > MAX_PATH_LENGTH or zx_lstat_safe(zx_cpf_stage) is not nothing then
            give back no
        end
        if zx_stage_private_copy(zx_cpf_stage, zx_cpf_text) is no then
            zx_remove_quiet(zx_cpf_stage)
            give back no
        end
        // Reserve the target name exclusively so a raced creator can never
        // be overwritten by our rename.
        set zx_cpf_reserved to no
        try
            if files.create_exclusive(zx_cpf_path, "", 384) is yes then
                set zx_cpf_reserved to yes
            end
        catch zx_cpf_reserve_problem
            set zx_cpf_reserved to no
        end
        if zx_cpf_reserved is no then
            zx_remove_quiet(zx_cpf_stage)
            give back no
        end
        set zx_cpf_res to zx_regular_file_status(zx_cpf_path)
        if zx_cpf_res.exists is no or zx_cpf_res.ok is no or zx_number_or(zx_get(zx_cpf_res, "stat", {}).size, -1) is not 0 or zx_private_status_ok(zx_cpf_path, zx_cpf_res) is no then
            zx_remove_quiet(zx_cpf_stage)
            zx_remove_quiet(zx_cpf_path)
            give back no
        end
        set zx_cpf_renamed to no
        try
            files.rename(zx_cpf_stage, zx_cpf_path)
            set zx_cpf_renamed to yes
        catch zx_cpf_rename_problem
            set zx_cpf_renamed to no
        end
        if zx_cpf_renamed is no then
            zx_remove_quiet(zx_cpf_stage)
            zx_remove_quiet(zx_cpf_path)
            give back no
        end
        set zx_cpf_post to zx_regular_file_status(zx_cpf_path)
        if zx_cpf_post.exists is no or zx_cpf_post.ok is no or zx_number_or(zx_get(zx_cpf_post, "stat", {}).size, -1) is not zx_byte_length(zx_cpf_text) or zx_private_status_ok(zx_cpf_path, zx_cpf_post) is no then
            zx_remove_quiet(zx_cpf_path)
            give back no
        end
        give back yes
    end
    to zx_repair_private_file(zx_rpv_path, zx_rpv_text)
        if not is_text(zx_rpv_path) or zx_rpv_path is "" or not is_text(zx_rpv_text) then
            give back no
        end
        if zx_byte_length(zx_rpv_path) > MAX_PATH_LENGTH then
            give back no
        end
        if zx_private_state_path_trusted(zx_rpv_path) is no then
            give back no
        end
        set zx_rpv_tmp to zx_rpv_path + ".private." + zx_effective_token("")
        if zx_byte_length(zx_rpv_tmp) > MAX_PATH_LENGTH then
            give back no
        end
        if zx_lstat_safe(zx_rpv_tmp) is not nothing then
            give back no
        end
        if zx_stage_private_copy(zx_rpv_tmp, zx_rpv_text) is no then
            return no
        end
        set zx_rpv_renamed to no
        try
            files.rename(zx_rpv_tmp, zx_rpv_path)
            set zx_rpv_renamed to yes
        catch zx_rpv_rename_problem
            zx_remove_quiet(zx_rpv_tmp)
            set zx_rpv_renamed to no
        end
        if zx_rpv_renamed is no then
            give back no
        end
        set zx_rpv_post to zx_regular_file_status(zx_rpv_path)
        if zx_rpv_post.exists is no or zx_rpv_post.ok is no or zx_number_or(zx_get(zx_rpv_post, "stat", {}).size, -1) is not zx_byte_length(zx_rpv_text) or zx_private_status_ok(zx_rpv_path, zx_rpv_post) is no then
            zx_remove_quiet(zx_rpv_path)
            give back no
        end
        give back yes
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
        set zx_ar_before to zx_fd_names_for_path(zx_ar_real)
        if zx_ar_before is nothing then
            give back {ok: no, text: "", path: zx_ar_path, message: "cannot verify opened file"}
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
        set zx_ar_after to zx_fd_names_for_path(zx_ar_real)
        if zx_ar_after is nothing then
            try
                files.close(zx_ar_handle)
            catch zx_ar_close_problem
            end
            give back {ok: no, text: "", path: zx_ar_path, message: "cannot verify opened file"}
        end
        set zx_ar_matches to []
        for each zx_ar_fd_name in zx_ar_after
            set zx_ar_preexisting to no
            for each zx_ar_old in zx_ar_before
                if zx_ar_old is zx_ar_fd_name then
                    set zx_ar_preexisting to yes
                    break
                end
            end
            if zx_ar_preexisting is no then
                set zx_ar_matches to push(zx_ar_matches, zx_ar_fd_name)
            end
        end
        // Only a descriptor that appeared between the two snapshots can be
        // the handle just opened. Ignore pre-existing descriptors that point
        // to the same path and fail closed if the new descriptor is ambiguous.
        if length(zx_ar_matches) is not 1 then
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
    to zx_lock_normalize_raw(zx_lnr_text)
        // Match the line-joined text produced by the bounded line reader so
        // pinned-fd reads and path reads compare identical logical bytes.
        if not is_text(zx_lnr_text) then
            give back ""
        end
        if text.ends_with(zx_lnr_text, "\n") then
            give back text.slice(zx_lnr_text, 0, length(zx_lnr_text) - 1)
        end
        give back zx_lnr_text
    end
    to zx_lock_read(zx_lr_path)
        set zx_lr_status to zx_regular_file_status(zx_lr_path)
        if zx_lr_status.exists is no then
            give back {ok: no, owner: nothing, raw: "", message: "cannot read lock file"}
        end
        if zx_lr_status.ok is no then
            give back {ok: no, owner: nothing, raw: "", message: zx_lr_status.message}
        end
        if zx_stat_private_for_path(zx_lr_path, zx_lr_status.stat) is no then
            give back {ok: no, owner: nothing, raw: "", message: "lock file permissions are not private"}
        end
        set zx_lr_read to zx_read_bounded_regular_file(zx_lr_path, MAX_LOCK_BYTES)
        if zx_lr_read.ok is no then
            give back {ok: no, owner: nothing, raw: "", message: zx_lr_read.message}
        end
        set zx_lr_raw to zx_lr_read.text
        if zx_byte_length(zx_lr_raw) > MAX_LOCK_BYTES then
            give back {ok: no, owner: nothing, raw: "", message: "lock file is too large"}
        end
        set zx_lr_owner to nothing
        try
            set zx_lr_owner to json.parse(text.trim(zx_lr_raw))
        catch zx_lr_problem
            give back {ok: no, owner: nothing, raw: zx_lr_raw, incomplete: yes, message: "lock file is not valid JSON"}
        end
        if not is_record(zx_lr_owner) then
            give back {ok: no, owner: nothing, raw: zx_lr_raw, incomplete: yes, message: "lock payload is not an object"}
        end
        set zx_lr_pid to zx_int_value(zx_get(zx_lr_owner, "pid", nothing))
        set zx_lr_token to zx_sanitize_token(zx_get(zx_lr_owner, "token", ""))
        if zx_lr_pid is nothing or zx_lr_pid <= 0 or zx_lr_token is "" then
            give back {ok: no, owner: nothing, raw: zx_lr_raw, incomplete: yes, message: "lock payload is invalid"}
        end
        give back {ok: yes, owner: zx_lr_owner, raw: zx_lr_raw, incomplete: no, message: ""}
    end
    to zx_lock_now_seconds()
        if is_record(zx_test_os_provider) then
            set zx_lns_provider to zx_int_in_range(zx_get(zx_test_os_provider, "now", nothing), 0, MAX_SAFE_INTEGER)
            if zx_lns_provider is not nothing then
                give back zx_lns_provider
            end
        end
        set zx_lns_now to 0
        try
            set zx_lns_now to floor(time.now().seconds)
        catch zx_lns_problem
            set zx_lns_now to 0
        end
        if zx_lns_now < 0 then
            set zx_lns_now to 0
        end
        give back zx_lns_now
    end
    to zx_lock_payload(zx_lp_token)
        set zx_lp_pid to zx_current_pid()
        if zx_lp_pid <= 0 then
            give back ""
        end
        set zx_lp_started to zx_proc_start_time(zx_lp_pid)
        if zx_lp_started is nothing then
            give back ""
        end
        set zx_lp_created to zx_lock_now_seconds()
        give back json.stringify({pid: zx_lp_pid, token: zx_lp_token, started: zx_lp_started, created: zx_lp_created}) + "\n"
    end
    to zx_lock_owner_stale_eval(zx_lose_owner, zx_lose_alive, zx_lose_current_start)
        if not is_record(zx_lose_owner) then
            give back no
        end
        set zx_lose_pid to zx_int_value(zx_get(zx_lose_owner, "pid", 0))
        if zx_lose_pid is nothing or zx_lose_pid <= 0 then
            give back no
        end
        if zx_lose_alive is no then
            give back yes
        end
        // A live PID is never reclaimed by wall-clock age or lease expiry:
        // clock jumps and slow operations must not let two writers overlap.
        set zx_lose_started to zx_int_in_range(zx_get(zx_lose_owner, "started", nothing), 0, MAX_SAFE_INTEGER)
        set zx_lose_current to zx_int_in_range(zx_lose_current_start, 0, MAX_SAFE_INTEGER)
        if zx_lose_started is nothing or zx_lose_current is nothing then
            // Cannot prove identity of a live owner: fail closed.
            give back no
        end
        if zx_lose_current is not zx_lose_started then
            // The PID was reused by a different process.
            give back yes
        end
        give back no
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
        set zx_los_current to zx_proc_start_time(zx_los_pid)
        give back zx_lock_owner_stale_eval(zx_los_owner, yes, zx_los_current)
    end
    to zx_lock_is_stale(zx_lis_path)
        set zx_lis_read to zx_lock_read(zx_lis_path)
        if zx_lis_read.ok is no then
            // Empty or crash-truncated locks are recoverable stale state;
            // unreadable/oversized paths still fail closed.
            if zx_get(zx_lis_read, "incomplete", no) is yes then
                give back yes
            end
            give back no
        end
        give back zx_lock_owner_stale(zx_lis_read.owner)
    end
    to zx_claim_create(zx_cc_path, zx_cc_token)
        if not is_text(zx_cc_path) or zx_cc_path is "" then
            give back {ok: no, message: "claim path is invalid"}
        end
        if zx_private_state_path_trusted(zx_cc_path) is no then
            give back {ok: no, message: "claim path is not in a private state directory"}
        end
        set zx_cc_payload to zx_lock_payload(zx_cc_token)
        if zx_cc_payload is "" then
            give back {ok: no, message: "cannot build complete claim payload"}
        end
        set zx_cc_created to no
        if zx_create_private_file(zx_cc_path, zx_cc_payload) is yes then
            set zx_cc_created to yes
        end
        if zx_cc_created is yes then
            set zx_cc_meta to zx_lstat_safe(zx_cc_path)
            if zx_cc_meta is nothing or zx_stat_private_for_path(zx_cc_path, zx_cc_meta) is no then
                zx_remove_quiet(zx_cc_path)
                give back {ok: no, message: "claim file permissions are not private"}
            end
            give back {ok: yes, message: ""}
        end
        give back {ok: no, message: "claim already exists"}
    end
    to zx_lock_restore_detached(zx_lrd_claim, zx_lrd_live)
        if not is_text(zx_lrd_claim) or zx_lrd_claim is "" or not is_text(zx_lrd_live) or zx_lrd_live is "" then
            give back no
        end
        if zx_lstat_safe(zx_lrd_claim) is nothing then
            give back no
        end
        if zx_lstat_safe(zx_lrd_live) is not nothing then
            give back no
        end
        try
            files.rename(zx_lrd_claim, zx_lrd_live)
            give back yes
        catch zx_lrd_problem
            give back no
        end
    end
    to zx_lock_raw_is_stale(zx_lris_raw)
        set zx_lris_parsed to zx_lock_parse_raw(zx_lris_raw)
        if zx_get(zx_lris_parsed, "incomplete", no) is yes then
            give back yes
        end
        if zx_lris_parsed.ok is yes and zx_lock_owner_stale(zx_lris_parsed.owner) is yes then
            give back yes
        end
        give back no
    end
    to zx_reap_stale_claim(zx_rsc_path)
        set zx_rsc_anchor to zx_lock_raw_anchor_open(zx_rsc_path)
        if zx_rsc_anchor.ok is no then
            give back no
        end
        if zx_lock_raw_is_stale(zx_rsc_anchor.raw) is no then
            try
                files.close(zx_rsc_anchor.handle)
            catch zx_rsc_close_problem
            end
            give back no
        end
        set zx_rsc_tomb to zx_rsc_path + ".reap." + hash.sha256(zx_unique_token())
        set zx_rsc_renamed to no
        try
            files.rename(zx_rsc_path, zx_rsc_tomb)
            set zx_rsc_renamed to yes
        catch zx_rsc_problem
            set zx_rsc_renamed to no
        end
        if zx_rsc_renamed is no then
            try
                files.close(zx_rsc_anchor.handle)
            catch zx_rsc_close_problem
            end
            give back no
        end
        // The detached entry is ours only when it is the exact inode opened
        // above, still carries the same raw bytes, and is still stale.
        set zx_rsc_ours to no
        try
            if path.same_file(zx_rsc_anchor.fd_path, zx_rsc_tomb) is yes then
                set zx_rsc_tomb_read to zx_lock_read(zx_rsc_tomb)
                if zx_get(zx_rsc_tomb_read, "raw", "") is zx_rsc_anchor.raw and zx_lock_raw_is_stale(zx_rsc_anchor.raw) is yes then
                    set zx_rsc_ours to yes
                end
            end
        catch zx_rsc_verify_problem
            set zx_rsc_ours to no
        end
        if zx_rsc_ours is yes then
            zx_remove_quiet(zx_rsc_tomb)
            try
                files.close(zx_rsc_anchor.handle)
            catch zx_rsc_close_problem
            end
            give back yes
        end
        // A fresher claim raced into the path: restore the exact inode when
        // possible and otherwise preserve it under its unique tomb name.
        zx_lock_restore_detached(zx_rsc_tomb, zx_rsc_path)
        try
            files.close(zx_rsc_anchor.handle)
        catch zx_rsc_close_problem
        end
        give back no
    end
    to zx_lock_parse_raw(zx_lpr_raw)
        if not is_text(zx_lpr_raw) then
            give back {ok: no, owner: nothing, raw: "", message: "lock file is not text"}
        end
        if zx_byte_length(zx_lpr_raw) > MAX_LOCK_BYTES then
            give back {ok: no, owner: nothing, raw: zx_lpr_raw, message: "lock file is too large"}
        end
        set zx_lpr_owner to nothing
        try
            set zx_lpr_owner to json.parse(text.trim(zx_lpr_raw))
        catch zx_lpr_problem
            give back {ok: no, owner: nothing, raw: zx_lpr_raw, incomplete: yes, message: "lock file is not valid JSON"}
        end
        if not is_record(zx_lpr_owner) then
            give back {ok: no, owner: nothing, raw: zx_lpr_raw, incomplete: yes, message: "lock payload is not an object"}
        end
        set zx_lpr_pid to zx_int_value(zx_get(zx_lpr_owner, "pid", nothing))
        set zx_lpr_token to zx_sanitize_token(zx_get(zx_lpr_owner, "token", ""))
        if zx_lpr_pid is nothing or zx_lpr_pid <= 0 or zx_lpr_token is "" then
            give back {ok: no, owner: nothing, raw: zx_lpr_raw, incomplete: yes, message: "lock payload is invalid"}
        end
        give back {ok: yes, owner: zx_lpr_owner, raw: zx_lpr_raw, incomplete: no, message: ""}
    end
    to zx_fd_names_for_path(zx_fnp_path)
        // Return the decimal names of currently open descriptors whose
        // /proc/self/fd link resolves to the exact path. The directory
        // descriptor used to list /proc/self/fd points at the proc directory,
        // so it is naturally excluded and fd-number reuse cannot confuse the
        // comparison before/after opening a file.
        set zx_fnp_out to []
        try
            set zx_fnp_list to path.list("/proc/self/fd")
            for each zx_fnp_entry in zx_fnp_list
                set zx_fnp_name to zx_text_or(zx_fnp_entry, "")
                if zx_fnp_name is not "" then
                    set zx_fnp_link to ""
                    try
                        set zx_fnp_link to to_text(path.readlink("/proc/self/fd/" + zx_fnp_name))
                    catch zx_fnp_link_problem
                        set zx_fnp_link to ""
                    end
                    if zx_fnp_link is zx_fnp_path then
                        set zx_fnp_out to push(zx_fnp_out, zx_fnp_name)
                    end
                end
            end
        catch zx_fnp_problem
            give back nothing
        end
        give back zx_fnp_out
    end
    to zx_lock_raw_anchor_open(zx_lrao_path)
        // Open and pin the lock inode through /proc/self/fd so ownership checks,
        // renames and removals refer to one descriptor identity instead of a
        // path that can be replaced between unrelated syscalls.
        set zx_lrao_result to {ok: no, handle: nothing, fd_path: "", raw: "", message: "cannot anchor lock file"}
        set zx_lrao_status to zx_regular_file_status(zx_lrao_path)
        if zx_lrao_status.ok is no then
            set zx_lrao_result.message to zx_lrao_status.message
            give back zx_lrao_result
        end
        set zx_lrao_size to zx_number_or(zx_get(zx_lrao_status, "stat", {}).size, -1)
        if zx_lrao_size < 0 or zx_lrao_size > MAX_LOCK_BYTES then
            set zx_lrao_result.message to "lock file is not a bounded regular file"
            give back zx_lrao_result
        end
        if zx_stat_private_for_path(zx_lrao_path, zx_lrao_status.stat) is no then
            set zx_lrao_result.message to "lock file permissions are not private"
            give back zx_lrao_result
        end
        set zx_lrao_real to ""
        try
            set zx_lrao_real to to_text(path.realpath(zx_lrao_path))
        catch zx_lrao_real_problem
            set zx_lrao_real to ""
        end
        if zx_lrao_real is "" or zx_lrao_real is not zx_lrao_path then
            set zx_lrao_result.message to "lock path changed before open"
            give back zx_lrao_result
        end
        set zx_lrao_before to zx_fd_names_for_path(zx_lrao_real)
        if zx_lrao_before is nothing then
            set zx_lrao_result.message to "cannot verify opened lock file"
            give back zx_lrao_result
        end
        set zx_lrao_handle to nothing
        try
            set zx_lrao_handle to files.open_lines(zx_lrao_path)
        catch zx_lrao_open_problem
            set zx_lrao_handle to nothing
        end
        if zx_lrao_handle is nothing then
            set zx_lrao_result.message to "cannot open lock file"
            give back zx_lrao_result
        end
        set zx_lrao_after to zx_fd_names_for_path(zx_lrao_real)
        if zx_lrao_after is nothing then
            try
                files.close(zx_lrao_handle)
            catch zx_lrao_close_problem
            end
            set zx_lrao_result.message to "cannot verify opened lock file"
            give back zx_lrao_result
        end
        set zx_lrao_fd_name to ""
        set zx_lrao_matches to 0
        for each zx_lrao_cand_name in zx_lrao_after
            set zx_lrao_preexisting to no
            for each zx_lrao_old_name in zx_lrao_before
                if zx_lrao_old_name is zx_lrao_cand_name then
                    set zx_lrao_preexisting to yes
                    break
                end
            end
            if zx_lrao_preexisting is no then
                set zx_lrao_cand_path to "/proc/self/fd/" + zx_lrao_cand_name
                set zx_lrao_cand_match to no
                try
                    if path.same_file(zx_lrao_cand_path, zx_lrao_real) is yes then
                        set zx_lrao_cand_match to yes
                    end
                catch zx_lrao_match_problem
                end
                if zx_lrao_cand_match is yes then
                    set zx_lrao_matches to zx_lrao_matches + 1
                    if zx_lrao_fd_name is "" then
                        set zx_lrao_fd_name to zx_lrao_cand_name
                    end
                end
            end
        end
        if zx_lrao_matches is not 1 or zx_lrao_fd_name is "" then
            try
                files.close(zx_lrao_handle)
            catch zx_lrao_close_problem
            end
            set zx_lrao_result.message to "cannot verify opened lock file"
            give back zx_lrao_result
        end
        set zx_lrao_fd_path to "/proc/self/fd/" + zx_lrao_fd_name
        set zx_lrao_raw to ""
        try
            set zx_lrao_raw to files.read(zx_lrao_fd_path)
        catch zx_lrao_read_problem
            set zx_lrao_raw to ""
        end
        if zx_byte_length(zx_lrao_raw) > MAX_LOCK_BYTES + 1 then
            try
                files.close(zx_lrao_handle)
            catch zx_lrao_close_problem
            end
            set zx_lrao_result.message to "lock file is too large"
            give back zx_lrao_result
        end
        set zx_lrao_raw to zx_lock_normalize_raw(zx_lrao_raw)
        if zx_byte_length(zx_lrao_raw) > MAX_LOCK_BYTES then
            try
                files.close(zx_lrao_handle)
            catch zx_lrao_close_problem
            end
            set zx_lrao_result.message to "lock file is too large"
            give back zx_lrao_result
        end
        set zx_lrao_result.ok to yes
        set zx_lrao_result.handle to zx_lrao_handle
        set zx_lrao_result.fd_path to zx_lrao_fd_path
        set zx_lrao_result.raw to zx_lrao_raw
        set zx_lrao_result.message to ""
        give back zx_lrao_result
    end
    to zx_lock_anchor_open(zx_lao_path)
        set zx_lao_anchor to zx_lock_raw_anchor_open(zx_lao_path)
        if zx_lao_anchor.ok is no then
            give back {ok: no, handle: nothing, fd_path: zx_get(zx_lao_anchor, "fd_path", ""), raw: zx_get(zx_lao_anchor, "raw", ""), owner: nothing, incomplete: no, message: zx_get(zx_lao_anchor, "message", "cannot anchor lock file")}
        end
        set zx_lao_parsed to zx_lock_parse_raw(zx_lao_anchor.raw)
        if zx_lao_parsed.ok is no then
            try
                files.close(zx_lao_anchor.handle)
            catch zx_lao_close_problem
            end
            give back {ok: no, handle: nothing, fd_path: zx_lao_anchor.fd_path, raw: zx_lao_anchor.raw, owner: nothing, incomplete: zx_get(zx_lao_parsed, "incomplete", no), message: zx_lao_parsed.message}
        end
        give back {ok: yes, handle: zx_lao_anchor.handle, fd_path: zx_lao_anchor.fd_path, raw: zx_lao_anchor.raw, owner: zx_lao_parsed.owner, incomplete: no, message: ""}
    end
    to zx_lock_compare_remove(zx_lcr_path, zx_lcr_token)
        if not is_text(zx_lcr_path) or zx_lcr_path is "" or not is_text(zx_lcr_token) or zx_lcr_token is "" then
            give back no
        end
        set zx_lcr_anchor to zx_lock_anchor_open(zx_lcr_path)
        if zx_lcr_anchor.ok is no then
            give back no
        end
        if zx_get(zx_lcr_anchor.owner, "token", "") is not zx_lcr_token then
            try
                files.close(zx_lcr_anchor.handle)
            catch zx_lcr_close_problem
            end
            give back no
        end
        // Revalidate that the live path still resolves to the pinned inode and
        // unchanged bytes before detaching it.
        set zx_lcr_still_ours to no
        try
            if path.same_file(zx_lcr_anchor.fd_path, zx_lcr_path) is yes then
                set zx_lcr_current to zx_lock_read(zx_lcr_path)
                if zx_lcr_current.ok is yes and zx_get(zx_lcr_current, "raw", "") is zx_lcr_anchor.raw and zx_get(zx_lcr_current.owner, "token", "") is zx_lcr_token then
                    set zx_lcr_still_ours to yes
                end
            end
        catch zx_lcr_recheck_problem
            set zx_lcr_still_ours to no
        end
        if zx_lcr_still_ours is no then
            try
                files.close(zx_lcr_anchor.handle)
            catch zx_lcr_close_problem
            end
            give back no
        end
        set zx_lcr_claim to zx_lcr_path + ".release." + hash.sha256(zx_lcr_token + ":" + zx_unique_token())
        set zx_lcr_renamed to no
        try
            files.rename(zx_lcr_path, zx_lcr_claim)
            set zx_lcr_renamed to yes
        catch zx_lcr_rename_problem
            set zx_lcr_renamed to no
        end
        if zx_lcr_renamed is no then
            try
                files.close(zx_lcr_anchor.handle)
            catch zx_lcr_close_problem
            end
            give back no
        end
        // Post-rename identity check: delete only the exact pinned inode with
        // unchanged owner bytes. A raced replacement is restored/preserved.
        set zx_lcr_ours to no
        try
            if path.same_file(zx_lcr_anchor.fd_path, zx_lcr_claim) is yes then
                set zx_lcr_claim_read to zx_lock_read(zx_lcr_claim)
                if zx_lcr_claim_read.ok is yes and zx_get(zx_lcr_claim_read, "raw", "") is zx_lcr_anchor.raw and zx_get(zx_lcr_claim_read.owner, "token", "") is zx_lcr_token then
                    set zx_lcr_ours to yes
                end
            end
        catch zx_lcr_verify_problem
            set zx_lcr_ours to no
        end
        if zx_lcr_ours is yes then
            zx_remove_quiet(zx_lcr_claim)
            try
                files.close(zx_lcr_anchor.handle)
            catch zx_lcr_close_problem
            end
            give back yes
        end
        zx_lock_restore_detached(zx_lcr_claim, zx_lcr_path)
        try
            files.close(zx_lcr_anchor.handle)
        catch zx_lcr_close_problem
        end
        give back no
    end
    to zx_lock_gate_path(zx_lgp_path)
        give back zx_lgp_path + ".releasing"
    end
    to zx_lock_gate_acquire(zx_lga_path, zx_lga_token)
        set zx_lga_gate to zx_lock_gate_path(zx_lga_path)
        if zx_private_state_path_trusted(zx_lga_gate) is no then
            give back {ok: no, path: zx_lga_gate, token: ""}
        end
        set zx_lga_try to 0
        while zx_lga_try < LOCK_ATTEMPTS
            set zx_lga_claim to zx_claim_create(zx_lga_gate, zx_lga_token)
            if zx_lga_claim.ok is yes then
                give back {ok: yes, path: zx_lga_gate, token: zx_lga_token}
            end
            if zx_lstat_safe(zx_lga_gate) is not nothing then
                if zx_reap_stale_claim(zx_lga_gate) is yes then
                    set zx_lga_claim to zx_claim_create(zx_lga_gate, zx_lga_token)
                    if zx_lga_claim.ok is yes then
                        give back {ok: yes, path: zx_lga_gate, token: zx_lga_token}
                    end
                end
            end
            set zx_lga_try to zx_lga_try + 1
            if zx_lga_try < LOCK_ATTEMPTS then
                time.sleep(LOCK_SLEEP_SECONDS)
            end
        end
        give back {ok: no, path: zx_lga_gate, token: ""}
    end
    to zx_lock_gate_release(zx_lgr_gate)
        if not is_record(zx_lgr_gate) or zx_get(zx_lgr_gate, "ok", no) is no then
            give back nothing
        end
        set zx_lgr_path to zx_get(zx_lgr_gate, "path", "")
        set zx_lgr_token to zx_sanitize_token(zx_get(zx_lgr_gate, "token", ""))
        if not is_text(zx_lgr_path) or zx_lgr_path is "" or zx_lgr_token is "" then
            give back nothing
        end
        zx_lock_compare_remove(zx_lgr_path, zx_lgr_token)
        give back nothing
    end
    to zx_lock_gate_wait_clear(zx_lgw_path)
        set zx_lgw_gate to zx_lock_gate_path(zx_lgw_path)
        if zx_lstat_safe(zx_lgw_gate) is nothing then
            give back yes
        end
        if zx_reap_stale_claim(zx_lgw_gate) is yes then
            give back yes
        end
        give back no
    end
    to zx_acquire_lock_hooked(zx_al_path, zx_al_token, zx_al_hooks)
        if not is_text(zx_al_path) or zx_al_path is "" then
            give back {ok: no, path: "", token: "", message: "lock path is required"}
        end
        if zx_private_state_path_trusted(zx_al_path) is no then
            give back {ok: no, path: zx_al_path, token: "", message: "lock path is not in a private state directory"}
        end
        if zx_creation_permissions_ok() is no then
            give back {ok: no, path: zx_al_path, token: "", message: "unsafe process umask permits group or other writes"}
        end
        set zx_al_safe_token to zx_sanitize_token(zx_al_token)
        if zx_al_safe_token is "" then
            set zx_al_safe_token to zx_unique_token()
        end
        set zx_al_try to 0
        while zx_al_try < LOCK_ATTEMPTS
            if zx_lock_gate_wait_clear(zx_al_path) is yes then
                set zx_al_stat to zx_lstat_safe(zx_al_path)
                if zx_al_stat is nothing then
                    set zx_al_payload to zx_lock_payload(zx_al_safe_token)
                    if zx_al_payload is "" then
                        give back {ok: no, path: zx_al_path, token: zx_al_safe_token, message: "cannot build complete lock payload"}
                    end
                    set zx_al_created to no
                    if zx_create_private_file(zx_al_path, zx_al_payload) is yes then
                        set zx_al_created to yes
                    end
                    if zx_al_created is yes then
                        // Verify our exclusive creation still contains our token
                        // before ever deleting it; a raced replacement is never
                        // removed blindly.
                        set zx_al_anchor to zx_lock_anchor_open(zx_al_path)
                        set zx_al_verify to {ok: no, owner: nothing, raw: "", message: "cannot verify lock file"}
                        if zx_al_anchor.ok is yes then
                            set zx_al_verify to zx_lock_parse_raw(zx_al_anchor.raw)
                            try
                                files.close(zx_al_anchor.handle)
                            catch zx_al_close_problem
                            end
                        end
                        if zx_al_verify.ok is yes and zx_get(zx_al_verify.owner, "token", "") is zx_al_safe_token then
                            set zx_al_meta to zx_lstat_safe(zx_al_path)
                            if zx_al_meta is nothing or zx_stat_private_for_path(zx_al_path, zx_al_meta) is no then
                                zx_lock_compare_remove(zx_al_path, zx_al_safe_token)
                                give back {ok: no, path: zx_al_path, token: zx_al_safe_token, message: "lock file permissions are not private"}
                            end
                            give back {ok: yes, path: zx_al_path, token: zx_al_safe_token, message: ""}
                        end
                        // Only remove the path if it still carries our token.
                        if zx_al_verify.ok is yes and zx_get(zx_al_verify.owner, "token", "") is not zx_al_safe_token then
                            give back {ok: no, path: zx_al_path, token: zx_al_safe_token, message: "lock path was replaced while acquiring"}
                        end
                        zx_lock_compare_remove(zx_al_path, zx_al_safe_token)
                        give back {ok: no, path: zx_al_path, token: zx_al_safe_token, message: "cannot verify lock file"}
                    end
                    set zx_al_stat to zx_lstat_safe(zx_al_path)
                    if zx_al_stat is nothing then
                        give back {ok: no, path: zx_al_path, token: zx_al_safe_token, message: "cannot create lock file"}
                    end
                end
                if zx_get(zx_al_stat, "kind", "") is not "file" or zx_get(zx_al_stat, "is_symlink", no) is yes then
                    give back {ok: no, path: zx_al_path, token: zx_al_safe_token, message: "lock path is not a regular file"}
                end
                if zx_stat_private_for_path(zx_al_path, zx_al_stat) is no then
                    give back {ok: no, path: zx_al_path, token: zx_al_safe_token, message: "lock file permissions are not private"}
                end
                set zx_al_read to zx_lock_read(zx_al_path)
                set zx_al_reclaimable to no
                if zx_al_read.ok is yes and zx_lock_owner_stale(zx_al_read.owner) is yes then
                    set zx_al_reclaimable to yes
                end
                if zx_get(zx_al_read, "incomplete", no) is yes then
                    set zx_al_reclaimable to yes
                end
                if zx_al_reclaimable is yes then
                    // Deterministic per-payload claim prevents two processes from
                    // stealing the same stale lock or clobbering a fresh lock.
                    set zx_al_hook_claim to zx_get(zx_al_hooks, "replace_before_claim", "")
                    if is_text(zx_al_hook_claim) and zx_al_hook_claim is not "" then
                        try
                            files.write(zx_al_path, zx_al_hook_claim)
                        catch zx_al_hook_problem
                        end
                    end
                    set zx_al_claim to zx_al_path + ".stale." + hash.sha256(zx_al_read.raw)
                    set zx_al_claim_token to zx_effective_token("claim-" + zx_al_safe_token)
                    set zx_al_claimed to no
                    set zx_al_claim_attempt to zx_claim_create(zx_al_claim, zx_al_claim_token)
                    if zx_al_claim_attempt.ok is yes then
                        set zx_al_claimed to yes
                    else if zx_lstat_safe(zx_al_claim) is not nothing then
                        if zx_reap_stale_claim(zx_al_claim) is yes then
                            set zx_al_claim_attempt to zx_claim_create(zx_al_claim, zx_al_claim_token)
                            if zx_al_claim_attempt.ok is yes then
                                set zx_al_claimed to yes
                            end
                        end
                    end
                    if zx_al_claimed is yes then
                        set zx_al_recheck to zx_lock_read(zx_al_path)
                        set zx_al_recheck_stale to no
                        if zx_al_recheck.ok is yes and zx_lock_owner_stale(zx_al_recheck.owner) is yes then
                            set zx_al_recheck_stale to yes
                        end
                        if zx_get(zx_al_recheck, "incomplete", no) is yes then
                            set zx_al_recheck_stale to yes
                        end
                        set zx_al_removed to no
                        if zx_al_recheck_stale is yes and zx_get(zx_al_recheck, "raw", "") is zx_al_read.raw then
                            set zx_al_stale_anchor to zx_lock_raw_anchor_open(zx_al_path)
                            if zx_al_stale_anchor.ok is yes and zx_get(zx_al_stale_anchor, "raw", "") is zx_al_read.raw then
                                set zx_al_hook_steal to zx_get(zx_al_hooks, "replace_before_steal_rename", "")
                                if is_text(zx_al_hook_steal) and zx_al_hook_steal is not "" then
                                    try
                                        files.write(zx_al_path, zx_al_hook_steal)
                                    catch zx_al_hook_steal_problem
                                    end
                                end
                                set zx_al_steal_ready to no
                                try
                                    if path.same_file(zx_al_stale_anchor.fd_path, zx_al_path) is yes then
                                        set zx_al_fd_raw to zx_lock_normalize_raw(files.read(zx_al_stale_anchor.fd_path))
                                        if zx_al_fd_raw is zx_al_read.raw then
                                            set zx_al_steal_ready to yes
                                        end
                                    end
                                catch zx_al_steal_check_problem
                                    set zx_al_steal_ready to no
                                end
                                if zx_al_steal_ready is yes then
                                    set zx_al_tomb to zx_al_path + ".steal." + hash.sha256(zx_al_safe_token + ":" + zx_unique_token())
                                    set zx_al_renamed to no
                                    try
                                        files.rename(zx_al_path, zx_al_tomb)
                                        set zx_al_renamed to yes
                                    catch zx_al_delete_problem
                                        set zx_al_renamed to no
                                    end
                                    if zx_al_renamed is yes then
                                        set zx_al_tomb_ours to no
                                        try
                                            if path.same_file(zx_al_stale_anchor.fd_path, zx_al_tomb) is yes then
                                                set zx_al_tomb_read to zx_lock_read(zx_al_tomb)
                                                if zx_get(zx_al_tomb_read, "raw", "") is zx_al_read.raw then
                                                    set zx_al_tomb_ours to yes
                                                end
                                            end
                                        catch zx_al_tomb_check_problem
                                            set zx_al_tomb_ours to no
                                        end
                                        if zx_al_tomb_ours is yes then
                                            zx_remove_quiet(zx_al_tomb)
                                            set zx_al_removed to yes
                                        else
                                            // A fresh replacement was detached: restore the
                                            // exact inode without deleting it.
                                            zx_lock_restore_detached(zx_al_tomb, zx_al_path)
                                            set zx_al_removed to no
                                        end
                                    end
                                end
                                try
                                    files.close(zx_al_stale_anchor.handle)
                                catch zx_al_stale_close_problem
                                end
                                if zx_al_steal_ready is no then
                                    set zx_al_try to LOCK_ATTEMPTS
                                end
                            end
                            zx_lock_compare_remove(zx_al_claim, zx_al_claim_token)
                            if zx_al_removed is no then
                                set zx_al_try to LOCK_ATTEMPTS
                            end
                        else
                            zx_lock_compare_remove(zx_al_claim, zx_al_claim_token)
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
    to zx_acquire_lock(zx_al_path, zx_al_token)
        give back zx_acquire_lock_hooked(zx_al_path, zx_al_token, {})
    end
    to zx_release_lock_hooked(zx_rl_lock, zx_rl_hooks)
        if not is_record(zx_rl_lock) or zx_get(zx_rl_lock, "ok", no) is no then
            give back nothing
        end
        set zx_rl_path to zx_get(zx_rl_lock, "path", "")
        if not is_text(zx_rl_path) or zx_rl_path is "" then
            give back nothing
        end
        set zx_rl_token to zx_sanitize_token(zx_get(zx_rl_lock, "token", ""))
        if zx_rl_token is "" then
            give back nothing
        end
        // Coordinate release with acquisition through a separately owned
        // gate. Both gate release and lock release use pinned-inode
        // compare-and-remove, so a raced replacement is restored/preserved.
        set zx_rl_gate_token to zx_effective_token("gate-" + zx_rl_token)
        set zx_rl_gate to zx_lock_gate_acquire(zx_rl_path, zx_rl_gate_token)
        if zx_rl_gate.ok is no then
            give back nothing
        end
        set zx_rl_anchor to zx_lock_anchor_open(zx_rl_path)
        if zx_rl_anchor.ok is no then
            zx_lock_gate_release(zx_rl_gate)
            give back nothing
        end
        set zx_rl_owned to no
        if zx_get(zx_rl_anchor.owner, "token", "") is zx_rl_token then
            set zx_rl_owned to yes
        end
        try
            files.close(zx_rl_anchor.handle)
        catch zx_rl_close_problem
        end
        if zx_rl_owned is no then
            zx_lock_gate_release(zx_rl_gate)
            give back nothing
        end
        set zx_rl_hook_replace to zx_get(zx_rl_hooks, "replace_before_release_rename", "")
        if is_text(zx_rl_hook_replace) and zx_rl_hook_replace is not "" then
            try
                files.write(zx_rl_path, zx_rl_hook_replace)
            catch zx_rl_hook_problem
            end
        end
        zx_lock_compare_remove(zx_rl_path, zx_rl_token)
        zx_lock_gate_release(zx_rl_gate)
        give back nothing
    end
    to zx_release_lock(zx_rl_lock)
        give back zx_release_lock_hooked(zx_rl_lock, {})
    end
    to zx_default_db_path()
        give back zx_per_user_path(DEFAULT_DB)
    end
    to zx_integrity_key_path()
        give back zx_per_user_path(".zoxide.key")
    end
    to zx_integrity_key_file_text(zx_ikft_raw)
        if not is_text(zx_ikft_raw) then
            give back ""
        end
        if text.ends_with(zx_ikft_raw, "\r\n") then
            give back text.slice(zx_ikft_raw, 0, length(zx_ikft_raw) - 2)
        end
        if text.ends_with(zx_ikft_raw, "\n") then
            give back text.slice(zx_ikft_raw, 0, length(zx_ikft_raw) - 1)
        end
        give back zx_ikft_raw
    end
    to zx_integrity_key_valid(zx_ikv_value)
        if not is_text(zx_ikv_value) then
            give back no
        end
        if zx_byte_length(zx_ikv_value) < 32 or zx_byte_length(zx_ikv_value) > 1024 then
            give back no
        end
        if zx_text_has_control(zx_ikv_value) then
            give back no
        end
        if text.trim(zx_ikv_value) is not zx_ikv_value then
            give back no
        end
        set zx_ikv_i to 0
        while zx_ikv_i < length(zx_ikv_value)
            set zx_ikv_ch to zx_char_at(zx_ikv_value, zx_ikv_i)
            if text.index_of("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789._~+/=-", zx_ikv_ch) is nothing then
                give back no
            end
            set zx_ikv_i to zx_ikv_i + 1
        end
        give back yes
    end
    to zx_integrity_key_status_at(zx_iksa_path)
        if not is_text(zx_iksa_path) or zx_iksa_path is "" then
            give back {ok: no, key: "", state: "untrusted", message: "integrity key path is invalid"}
        end
        if zx_private_state_path_trusted(zx_iksa_path) is no then
            give back {ok: no, key: "", state: "untrusted", message: "integrity key path is not in a private state directory"}
        end
        if zx_creation_permissions_ok() is no then
            give back {ok: no, key: "", state: "untrusted", message: "unsafe process umask permits group or other writes"}
        end
        set zx_iksa_meta to zx_lstat_safe(zx_iksa_path)
        if zx_iksa_meta is not nothing and zx_stat_private_for_path(zx_iksa_path, zx_iksa_meta) is no then
            give back {ok: no, key: "", state: "untrusted", message: "integrity key permissions are not private"}
        end
        if zx_parent_path_trusted(zx_iksa_path) is no then
            give back {ok: no, key: "", state: "untrusted", message: "integrity key parent is not trusted"}
        end
        set zx_iksa_read to zx_read_bounded_regular_file(zx_iksa_path, 2048)
        if zx_iksa_read.ok is yes then
            set zx_iksa_existing to zx_integrity_key_file_text(zx_iksa_read.text)
            if zx_integrity_key_valid(zx_iksa_existing) is yes then
                give back {ok: yes, key: zx_iksa_existing, state: "ok", message: ""}
            end
            if zx_byte_length(zx_iksa_read.text) is 0 or text.trim(zx_iksa_read.text) is "" then
                give back {ok: no, key: "", state: "incomplete", message: "integrity key file is incomplete"}
            end
            // An existing malformed key fails closed; never replace it silently.
            give back {ok: no, key: "", state: "malformed", message: "integrity key file is malformed"}
        end
        if zx_get(zx_iksa_read, "missing", no) is yes then
            give back {ok: no, key: "", state: "missing", message: "integrity key is missing"}
        end
        give back {ok: no, key: "", state: "error", message: "cannot read integrity key: " + zx_text_or(zx_get(zx_iksa_read, "message", ""), "unreadable")}
    end
    to zx_integrity_key_at(zx_ika_path)
        if not is_text(zx_ika_path) or zx_ika_path is "" then
            give back ""
        end
        set zx_ika_status to zx_integrity_key_status_at(zx_ika_path)
        if zx_ika_status.ok is yes then
            give back zx_ika_status.key
        end
        if zx_ika_status.state is not "missing" and zx_ika_status.state is not "incomplete" then
            give back ""
        end
        // Serialize creation and incomplete-key recovery so two processes can
        // never delete each other's freshly created valid key.
        set zx_ika_lock_token to zx_effective_token("key-" + hash.sha256(zx_ika_path) + "-" + uuid.generate())
        set zx_ika_lock to zx_acquire_lock(zx_ika_path + LOCK_SUFFIX, zx_ika_lock_token)
        if zx_ika_lock.ok is no then
            give back ""
        end
        set zx_ika_recheck to zx_integrity_key_status_at(zx_ika_path)
        if zx_ika_recheck.ok is yes then
            zx_release_lock(zx_ika_lock)
            give back zx_ika_recheck.key
        end
        if zx_ika_recheck.state is not "missing" and zx_ika_recheck.state is not "incomplete" then
            zx_release_lock(zx_ika_lock)
            give back ""
        end
        if zx_ika_recheck.state is "incomplete" then
            // Detach the incomplete path to a unique tombstone and inspect the
            // detached bytes before deleting anything. If a concurrent writer
            // completed a valid key, restore or adopt it instead of dropping it.
            set zx_ika_tomb to zx_ika_path + ".incomplete." + hash.sha256(zx_ika_lock.token + ":" + zx_unique_token())
            if zx_ika_tomb is zx_ika_path or zx_lstat_safe(zx_ika_tomb) is not nothing then
                zx_release_lock(zx_ika_lock)
                give back ""
            end
            set zx_ika_renamed to no
            try
                files.rename(zx_ika_path, zx_ika_tomb)
                set zx_ika_renamed to yes
            catch zx_ika_rename_problem
                set zx_ika_renamed to no
            end
            if zx_ika_renamed is no then
                zx_release_lock(zx_ika_lock)
                give back ""
            end
            set zx_ika_tomb_read to zx_read_bounded_regular_file(zx_ika_tomb, 2048)
            set zx_ika_tomb_value to ""
            if zx_ika_tomb_read.ok is yes then
                set zx_ika_tomb_value to zx_integrity_key_file_text(zx_ika_tomb_read.text)
            end
            if zx_integrity_key_valid(zx_ika_tomb_value) is yes then
                if zx_lstat_safe(zx_ika_path) is nothing then
                    if zx_create_private_file(zx_ika_path, zx_ika_tomb_value + "\n") is yes then
                        zx_remove_quiet(zx_ika_tomb)
                        zx_release_lock(zx_ika_lock)
                        give back zx_ika_tomb_value
                    end
                end
                set zx_ika_after_tomb to zx_integrity_key_status_at(zx_ika_path)
                if zx_ika_after_tomb.ok is yes then
                    zx_remove_quiet(zx_ika_tomb)
                    zx_release_lock(zx_ika_lock)
                    give back zx_ika_after_tomb.key
                end
                // Preserve an unrecovered valid key rather than deleting it.
                zx_release_lock(zx_ika_lock)
                give back ""
            end
            // Detached bytes are still empty/incomplete: safe to discard.
            zx_remove_quiet(zx_ika_tomb)
            set zx_ika_after_detach to zx_integrity_key_status_at(zx_ika_path)
            if zx_ika_after_detach.ok is yes then
                zx_release_lock(zx_ika_lock)
                give back zx_ika_after_detach.key
            end
            if zx_ika_after_detach.state is not "missing" then
                zx_release_lock(zx_ika_lock)
                give back ""
            end
        end
        set zx_ika_generated to hash.sha256(uuid.generate() + ":" + to_text(time.now().seconds) + ":" + to_text(zx_current_pid()) + ":" + zx_unique_token())
        if zx_create_private_file(zx_ika_path, zx_ika_generated + "\n") is yes then
            set zx_ika_created_meta to zx_lstat_safe(zx_ika_path)
            if zx_ika_created_meta is nothing or zx_stat_private_for_path(zx_ika_path, zx_ika_created_meta) is no then
                // Only remove the file when it still contains our generated key.
                set zx_ika_own_read to zx_read_bounded_regular_file(zx_ika_path, 2048)
                if zx_ika_own_read.ok is yes and zx_integrity_key_file_text(zx_ika_own_read.text) is zx_ika_generated then
                    zx_remove_quiet(zx_ika_path)
                end
                zx_release_lock(zx_ika_lock)
                give back ""
            end
            set zx_ika_verify to zx_read_bounded_regular_file(zx_ika_path, 2048)
            if zx_ika_verify.ok is yes and zx_integrity_key_file_text(zx_ika_verify.text) is zx_ika_generated then
                zx_release_lock(zx_ika_lock)
                give back zx_ika_generated
            end
            // Never delete an unknown replacement; adopt a valid key if one appeared.
            set zx_ika_after_verify to zx_integrity_key_status_at(zx_ika_path)
            zx_release_lock(zx_ika_lock)
            if zx_ika_after_verify.ok is yes then
                give back zx_ika_after_verify.key
            end
            give back ""
        end
        set zx_ika_after_create to zx_integrity_key_status_at(zx_ika_path)
        zx_release_lock(zx_ika_lock)
        if zx_ika_after_create.ok is yes then
            give back zx_ika_after_create.key
        end
        give back ""
    end
    to zx_integrity_key()
        give back zx_integrity_key_at(zx_integrity_key_path())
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
    to zx_strict_byte(zx_sb_value)
        if is_number(zx_sb_value) is no then
            give back nothing
        end
        if zx_finite_number(zx_sb_value) is no then
            give back nothing
        end
        set zx_sb_int to zx_int_in_range(zx_sb_value, 0, 255)
        if zx_sb_int is nothing then
            give back nothing
        end
        give back zx_sb_int
    end
    to zx_hmac_sha256_bytes(zx_hb_key, zx_hb_message)
        if not is_list(zx_hb_key) or not is_list(zx_hb_message) then
            give back ""
        end
        set zx_hb_k to []
        for each zx_hb_kb in zx_hb_key
            set zx_hb_byte to zx_strict_byte(zx_hb_kb)
            if zx_hb_byte is nothing then
                give back ""
            end
            set zx_hb_k to push(zx_hb_k, zx_hb_byte)
        end
        set zx_hb_m to []
        for each zx_hb_mb in zx_hb_message
            set zx_hb_byte to zx_strict_byte(zx_hb_mb)
            if zx_hb_byte is nothing then
                give back ""
            end
            set zx_hb_m to push(zx_hb_m, zx_hb_byte)
        end
        if length(zx_hb_k) > 64 then
            try
                set zx_hb_k to hex.decode(hash.sha256(zx_hb_k))
            catch zx_hb_key_problem
                give back ""
            end
            if not is_list(zx_hb_k) or length(zx_hb_k) is not 32 then
                give back ""
            end
            set zx_hb_valid to yes
            for each zx_hb_hash_byte in zx_hb_k
                if is_number(zx_hb_hash_byte) is no or zx_finite_number(zx_hb_hash_byte) is no or zx_int_in_range(zx_hb_hash_byte, 0, 255) is nothing then
                    set zx_hb_valid to no
                end
            end
            if zx_hb_valid is no then
                give back ""
            end
        end
        while length(zx_hb_k) < 64
            set zx_hb_k to push(zx_hb_k, 0)
        end
        set zx_hb_inner to []
        set zx_hb_outer to []
        set zx_hb_i to 0
        while zx_hb_i < 64
            set zx_hb_inner to push(zx_hb_inner, zx_xor_byte(zx_hb_k[zx_hb_i], 54))
            set zx_hb_outer to push(zx_hb_outer, zx_xor_byte(zx_hb_k[zx_hb_i], 92))
            set zx_hb_i to zx_hb_i + 1
        end
        for each zx_hb_mb in zx_hb_m
            set zx_hb_inner to push(zx_hb_inner, zx_hb_mb)
        end
        set zx_hb_inner_hash to []
        try
            set zx_hb_inner_hash to hex.decode(hash.sha256(zx_hb_inner))
        catch zx_hb_inner_problem
            give back ""
        end
        if not is_list(zx_hb_inner_hash) or length(zx_hb_inner_hash) is not 32 then
            give back ""
        end
        for each zx_hb_inner_byte in zx_hb_inner_hash
            if is_number(zx_hb_inner_byte) is no or zx_finite_number(zx_hb_inner_byte) is no or zx_int_in_range(zx_hb_inner_byte, 0, 255) is nothing then
                give back ""
            end
        end
        set zx_hb_k2 to 0
        while zx_hb_k2 < length(zx_hb_inner_hash)
            set zx_hb_outer to push(zx_hb_outer, zx_hb_inner_hash[zx_hb_k2])
            set zx_hb_k2 to zx_hb_k2 + 1
        end
        set zx_hb_digest to ""
        try
            set zx_hb_digest to hash.sha256(zx_hb_outer)
        catch zx_hb_outer_problem
            give back ""
        end
        if not is_text(zx_hb_digest) or length(zx_hb_digest) is not 64 then
            give back ""
        end
        give back zx_hb_digest
    end
    to zx_hmac_sha256(zx_hm_key_text, zx_hm_message_text)
        if not is_text(zx_hm_key_text) or not is_text(zx_hm_message_text) then
            give back ""
        end
        set zx_hm_key to []
        set zx_hm_msg to []
        try
            set zx_hm_key to bytes.from_text(zx_hm_key_text)
            set zx_hm_msg to bytes.from_text(zx_hm_message_text)
        catch zx_hm_problem
            give back ""
        end
        if not is_list(zx_hm_key) or not is_list(zx_hm_msg) then
            give back ""
        end
        give back zx_hmac_sha256_bytes(zx_hm_key, zx_hm_msg)
    end
    to zx_db_checksum_with_key(zx_dck_body, zx_dck_key)
        if not is_text(zx_dck_key) or zx_dck_key is "" then
            give back ""
        end
        give back zx_hmac_sha256(zx_dck_key, INTEGRITY_DOMAIN + zx_dck_body)
    end
    to zx_db_checksum(zx_dc_body)
        set zx_dc_key to zx_integrity_key()
        if zx_dc_key is "" then
            give back ""
        end
        give back zx_db_checksum_with_key(zx_dc_body, zx_dc_key)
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
        if zx_np_value is "" or text.contains(zx_np_value, NUL_BYTE) or zx_byte_length(zx_np_value) > MAX_PATH_LENGTH or zx_text_has_path_control(zx_np_value) is yes then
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
    to zx_work_budget_new(zx_wbn_steps, zx_wbn_bytes)
        give back {steps: 0, bytes: 0, max_steps: zx_wbn_steps, max_bytes: zx_wbn_bytes, exhausted: no}
    end
    to zx_budget_step_copy(zx_bsc_budget)
        if not is_record(zx_bsc_budget) then
            give back {ok: no, budget: zx_work_budget_new(0, 0)}
        end
        set zx_bsc_b to zx_bsc_budget
        if zx_get(zx_bsc_b, "exhausted", no) is yes then
            give back {ok: no, budget: zx_bsc_b}
        end
        set zx_bsc_next to zx_get(zx_bsc_b, "steps", 0) + 1
        set zx_bsc_b.steps to zx_bsc_next
        if zx_bsc_next > zx_get(zx_bsc_b, "max_steps", MAX_EXCLUSION_BUDGET_STEPS) then
            set zx_bsc_b.exhausted to yes
            give back {ok: no, budget: zx_bsc_b}
        end
        give back {ok: yes, budget: zx_bsc_b}
    end
    to zx_budget_bytes_copy(zx_bbc_budget, zx_bbc_amount)
        if not is_record(zx_bbc_budget) then
            give back {ok: no, budget: zx_work_budget_new(0, 0)}
        end
        set zx_bbc_b to zx_bbc_budget
        if zx_get(zx_bbc_b, "exhausted", no) is yes then
            give back {ok: no, budget: zx_bbc_b}
        end
        set zx_bbc_next to zx_get(zx_bbc_b, "bytes", 0) + zx_bbc_amount
        set zx_bbc_b.bytes to zx_bbc_next
        if zx_bbc_next > zx_get(zx_bbc_b, "max_bytes", MAX_EXCLUSION_BUDGET_BYTES) then
            set zx_bbc_b.exhausted to yes
            give back {ok: no, budget: zx_bbc_b}
        end
        give back {ok: yes, budget: zx_bbc_b}
    end
    to zx_budget_steps_copy(zx_bsc_budget, zx_bsc_amount)
        if not is_record(zx_bsc_budget) then
            give back {ok: no, budget: zx_work_budget_new(0, 0)}
        end
        set zx_bsc_b to zx_bsc_budget
        if zx_get(zx_bsc_b, "exhausted", no) is yes then
            give back {ok: no, budget: zx_bsc_b}
        end
        set zx_bsc_next to zx_get(zx_bsc_b, "steps", 0) + zx_bsc_amount
        set zx_bsc_b.steps to zx_bsc_next
        if zx_bsc_next > zx_get(zx_bsc_b, "max_steps", MAX_EXCLUSION_BUDGET_STEPS) then
            set zx_bsc_b.exhausted to yes
            give back {ok: no, budget: zx_bsc_b}
        end
        give back {ok: yes, budget: zx_bsc_b}
    end
    to zx_glob_match_budget(zx_gmb_value, zx_gmb_pattern, zx_gmb_budget)
        set zx_gmb_b to zx_gmb_budget
        set zx_gmb_v to to_text(zx_gmb_value)
        set zx_gmb_p to to_text(zx_gmb_pattern)
        if zx_byte_length(zx_gmb_p) > MAX_EXCLUDE_PATTERN or zx_byte_length(zx_gmb_v) > MAX_PATH_LENGTH then
            give back {match: no, budget: zx_gmb_b}
        end
        set zx_gmb_byte_res to zx_budget_bytes_copy(zx_gmb_b, zx_byte_length(zx_gmb_v) + zx_byte_length(zx_gmb_p) + 32)
        set zx_gmb_b to zx_gmb_byte_res.budget
        if zx_gmb_byte_res.ok is no then
            give back {match: no, budget: zx_gmb_b}
        end
        set zx_gmb_vi to 0
        set zx_gmb_pi to 0
        set zx_gmb_star to -1
        set zx_gmb_match to 0
        set zx_gmb_steps to 0
        while zx_gmb_vi < length(zx_gmb_v)
            set zx_gmb_steps to zx_gmb_steps + 1
            set zx_gmb_take to zx_budget_step_copy(zx_gmb_b)
            set zx_gmb_b to zx_gmb_take.budget
            if zx_gmb_steps > MAX_GLOB_STEPS or zx_gmb_take.ok is no then
                give back {match: no, budget: zx_gmb_b}
            end
            set zx_gmb_hit to no
            if zx_gmb_pi < length(zx_gmb_p) then
                set zx_gmb_pc to zx_char_at(zx_gmb_p, zx_gmb_pi)
                if zx_gmb_pc is "*" then
                    set zx_gmb_star to zx_gmb_pi
                    set zx_gmb_match to zx_gmb_vi
                    set zx_gmb_pi to zx_gmb_pi + 1
                    set zx_gmb_hit to yes
                else if zx_gmb_pc is "?" or zx_gmb_pc is zx_char_at(zx_gmb_v, zx_gmb_vi) then
                    set zx_gmb_vi to zx_gmb_vi + 1
                    set zx_gmb_pi to zx_gmb_pi + 1
                    set zx_gmb_hit to yes
                end
            end
            if zx_gmb_hit is no then
                if zx_gmb_star >= 0 then
                    set zx_gmb_steps to zx_gmb_steps + 1
                    set zx_gmb_take2 to zx_budget_step_copy(zx_gmb_b)
                    set zx_gmb_b to zx_gmb_take2.budget
                    if zx_gmb_steps > MAX_GLOB_STEPS or zx_gmb_take2.ok is no then
                        give back {match: no, budget: zx_gmb_b}
                    end
                    set zx_gmb_match to zx_gmb_match + 1
                    if zx_gmb_match > length(zx_gmb_v) then
                        give back {match: no, budget: zx_gmb_b}
                    end
                    set zx_gmb_vi to zx_gmb_match
                    set zx_gmb_pi to zx_gmb_star + 1
                else
                    give back {match: no, budget: zx_gmb_b}
                end
            end
        end
        while zx_gmb_pi < length(zx_gmb_p) and zx_char_at(zx_gmb_p, zx_gmb_pi) is "*"
            set zx_gmb_pi to zx_gmb_pi + 1
        end
        give back {match: zx_gmb_pi is length(zx_gmb_p), budget: zx_gmb_b}
    end
    to zx_glob_match(zx_gm_value, zx_gm_pattern)
        set zx_gm_budget to zx_work_budget_new(MAX_GLOB_STEPS, MAX_SAFE_INTEGER)
        set zx_gm_result to zx_glob_match_budget(zx_gm_value, zx_gm_pattern, zx_gm_budget)
        give back zx_gm_result.match
    end
    to zx_rx_char_at_state(zx_rxcs_state)
        if zx_rxcs_state.pos < 0 or zx_rxcs_state.pos >= zx_rxcs_state.length then
            give back ""
        end
        give back zx_char_at(zx_rxcs_state.pattern, zx_rxcs_state.pos)
    end
    to zx_rx_parse_bound(zx_rxpb_text)
        if not is_text(zx_rxpb_text) or zx_rxpb_text is "" or length(zx_rxpb_text) > 2 then
            give back nothing
        end
        set zx_rxpb_i to 0
        while zx_rxpb_i < length(zx_rxpb_text)
            if text.index_of("0123456789", zx_char_at(zx_rxpb_text, zx_rxpb_i)) is nothing then
                give back nothing
            end
            set zx_rxpb_i to zx_rxpb_i + 1
        end
        give back zx_int_in_range(zx_rxpb_text, 0, MAX_REGEX_QUANTIFIER)
    end
    to zx_rx_parse_quant(zx_rxpq_state)
        set zx_rxpq_st to zx_rxpq_state
        set zx_rxpq_ch to zx_rx_char_at_state(zx_rxpq_st)
        if zx_rxpq_ch is "*" then
            set zx_rxpq_st.pos to zx_rxpq_st.pos + 1
            give back {ok: yes, state: zx_rxpq_st, min: 0, max: -1, message: ""}
        end
        if zx_rxpq_ch is "+" then
            set zx_rxpq_st.pos to zx_rxpq_st.pos + 1
            give back {ok: yes, state: zx_rxpq_st, min: 1, max: -1, message: ""}
        end
        if zx_rxpq_ch is "?" then
            set zx_rxpq_st.pos to zx_rxpq_st.pos + 1
            give back {ok: yes, state: zx_rxpq_st, min: 0, max: 1, message: ""}
        end
        if zx_rxpq_ch is "{" then
            set zx_rxpq_j to zx_rxpq_st.pos + 1
            set zx_rxpq_body to ""
            set zx_rxpq_closed to no
            while zx_rxpq_j < zx_rxpq_st.length and zx_rxpq_j - zx_rxpq_st.pos <= 8
                set zx_rxpq_c to zx_char_at(zx_rxpq_st.pattern, zx_rxpq_j)
                if zx_rxpq_c is "}" then
                    set zx_rxpq_closed to yes
                    break
                end
                if text.index_of("0123456789,", zx_rxpq_c) is nothing then
                    give back {ok: no, state: zx_rxpq_st, min: 0, max: 0, message: "invalid quantifier"}
                end
                set zx_rxpq_body to zx_rxpq_body + zx_rxpq_c
                set zx_rxpq_j to zx_rxpq_j + 1
            end
            if zx_rxpq_closed is no or zx_rxpq_body is "" then
                give back {ok: no, state: zx_rxpq_st, min: 0, max: 0, message: "invalid quantifier"}
            end
            set zx_rxpq_parts to text.split(zx_rxpq_body, ",")
            if length(zx_rxpq_parts) > 2 or length(zx_rxpq_parts[0]) is 0 then
                give back {ok: no, state: zx_rxpq_st, min: 0, max: 0, message: "invalid quantifier"}
            end
            set zx_rxpq_min to zx_rx_parse_bound(zx_rxpq_parts[0])
            if zx_rxpq_min is nothing then
                give back {ok: no, state: zx_rxpq_st, min: 0, max: 0, message: "invalid quantifier"}
            end
            set zx_rxpq_max to zx_rxpq_min
            if length(zx_rxpq_parts) is 2 then
                if zx_rxpq_parts[1] is "" then
                    // Unbounded upper limit: compilation emits a bounded star
                    // loop around the minimum number of required copies.
                    set zx_rxpq_max to -1
                else
                    set zx_rxpq_max to zx_rx_parse_bound(zx_rxpq_parts[1])
                end
            end
            if zx_rxpq_max is nothing then
                give back {ok: no, state: zx_rxpq_st, min: 0, max: 0, message: "invalid quantifier"}
            end
            if zx_rxpq_max is not -1 then
                if zx_rxpq_max < zx_rxpq_min or zx_rxpq_max > MAX_REGEX_QUANTIFIER then
                    give back {ok: no, state: zx_rxpq_st, min: 0, max: 0, message: "invalid quantifier"}
                end
            end
            set zx_rxpq_st.pos to zx_rxpq_j + 1
            give back {ok: yes, state: zx_rxpq_st, min: zx_rxpq_min, max: zx_rxpq_max, message: ""}
        end
        give back {ok: no, state: zx_rxpq_st, min: 0, max: 0, message: "missing quantifier"}
    end
    to zx_rx_parse_escape_node(zx_rxpe_pattern, zx_rxpe_pos)
        if zx_rxpe_pos + 1 >= length(zx_rxpe_pattern) then
            give back {ok: no, pos: zx_rxpe_pos, node: nothing, message: "trailing escape"}
        end
        set zx_rxpe_code to zx_char_at(zx_rxpe_pattern, zx_rxpe_pos + 1)
        if text.index_of("0123456789", zx_rxpe_code) is not nothing then
            give back {ok: no, pos: zx_rxpe_pos, node: nothing, message: "backreferences are not supported"}
        end
        if zx_rxpe_code is "A" then
            give back {ok: yes, pos: zx_rxpe_pos + 2, node: {kind: "anchor_start"}, message: ""}
        end
        if zx_rxpe_code is "Z" then
            give back {ok: yes, pos: zx_rxpe_pos + 2, node: {kind: "anchor_end"}, message: ""}
        end
        if zx_rxpe_code is "b" then
            give back {ok: yes, pos: zx_rxpe_pos + 2, node: {kind: "anchor_boundary"}, message: ""}
        end
        if zx_rxpe_code is "B" then
            give back {ok: yes, pos: zx_rxpe_pos + 2, node: {kind: "anchor_nonboundary"}, message: ""}
        end
        if text.index_of("dDwWsS", zx_rxpe_code) is not nothing then
            give back {ok: yes, pos: zx_rxpe_pos + 2, node: {kind: "escape", code: zx_rxpe_code}, message: ""}
        end
        if text.index_of("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ", zx_rxpe_code) is not nothing then
            give back {ok: no, pos: zx_rxpe_pos, node: nothing, message: "unsupported escape"}
        end
        give back {ok: yes, pos: zx_rxpe_pos + 2, node: {kind: "literal", ch: zx_rxpe_code}, message: ""}
    end
    to zx_rx_parse_class_node(zx_rxpc_pattern, zx_rxpc_pos)
        set zx_rxpc_j to zx_rxpc_pos + 1
        set zx_rxpc_closed to no
        while zx_rxpc_j < length(zx_rxpc_pattern)
            set zx_rxpc_cc to zx_char_at(zx_rxpc_pattern, zx_rxpc_j)
            if zx_rxpc_cc is BACKSLASH_TEXT then
                if zx_rxpc_j + 1 >= length(zx_rxpc_pattern) then
                    break
                end
                set zx_rxpc_j to zx_rxpc_j + 2
            else if zx_rxpc_cc is "]" then
                set zx_rxpc_closed to yes
                break
            else
                set zx_rxpc_j to zx_rxpc_j + 1
            end
        end
        if zx_rxpc_closed is no or zx_rxpc_j <= zx_rxpc_pos + 1 then
            give back {ok: no, pos: zx_rxpc_pos, node: nothing, message: "unterminated character class"}
        end
        set zx_rxpc_raw to text.slice(zx_rxpc_pattern, zx_rxpc_pos, zx_rxpc_j - zx_rxpc_pos + 1)
        set zx_rxpc_inner to text.slice(zx_rxpc_raw, 1, length(zx_rxpc_raw) - 2)
        if zx_rxpc_inner is "" or zx_rxpc_inner is "^" then
            give back {ok: no, pos: zx_rxpc_pos, node: nothing, message: "empty character class"}
        end
        give back {ok: yes, pos: zx_rxpc_j + 1, node: {kind: "class", raw: zx_rxpc_raw}, message: ""}
    end
    to zx_rx_parse_pattern(zx_rxpp_pattern)
        if not is_text(zx_rxpp_pattern) or zx_rxpp_pattern is "" then
            give back {ok: no, branches: []}
        end
        if zx_byte_length(zx_rxpp_pattern) > MAX_REGEX_PATTERN then
            give back {ok: no, branches: []}
        end
        if zx_text_has_path_control(zx_rxpp_pattern) is yes then
            give back {ok: no, branches: []}
        end
        set zx_rxpp_len to length(zx_rxpp_pattern)
        set zx_rxpp_pos to 0
        set zx_rxpp_depth to 0
        set zx_rxpp_quants to 0
        set zx_rxpp_frames to collections.defaultdict(nothing)
        set zx_rxpp_frames to collections.put(zx_rxpp_frames, 0, {branches: [], current: [], complex: no, open_pos: -1})
        while zx_rxpp_pos < zx_rxpp_len
            set zx_rxpp_ctx to collections.get(zx_rxpp_frames, zx_rxpp_depth).value
            set zx_rxpp_ch to zx_char_at(zx_rxpp_pattern, zx_rxpp_pos)
            if zx_rxpp_ch is "|" then
                if length(zx_rxpp_ctx.current) is 0 then
                    give back {ok: no, branches: []}
                end
                set zx_rxpp_ctx.branches to push(zx_rxpp_ctx.branches, zx_rxpp_ctx.current)
                set zx_rxpp_ctx.current to []
                set zx_rxpp_ctx.complex to yes
                set zx_rxpp_frames to collections.put(zx_rxpp_frames, zx_rxpp_depth, zx_rxpp_ctx)
                set zx_rxpp_pos to zx_rxpp_pos + 1
            else if zx_rxpp_ch is "(" then
                if zx_rxpp_pos + 1 < zx_rxpp_len and zx_char_at(zx_rxpp_pattern, zx_rxpp_pos + 1) is "?" then
                    give back {ok: no, branches: []}
                end
                set zx_rxpp_depth to zx_rxpp_depth + 1
                if zx_rxpp_depth > 32 then
                    give back {ok: no, branches: []}
                end
                set zx_rxpp_frames to collections.put(zx_rxpp_frames, zx_rxpp_depth, {branches: [], current: [], complex: no, open_pos: zx_rxpp_pos})
                set zx_rxpp_pos to zx_rxpp_pos + 1
            else if zx_rxpp_ch is ")" then
                if zx_rxpp_depth <= 0 or length(zx_rxpp_ctx.current) is 0 then
                    give back {ok: no, branches: []}
                end
                set zx_rxpp_child_branches to push(zx_rxpp_ctx.branches, zx_rxpp_ctx.current)
                set zx_rxpp_node to {kind: "group", branches: zx_rxpp_child_branches, complex: zx_rxpp_ctx.complex}
                set zx_rxpp_depth to zx_rxpp_depth - 1
                set zx_rxpp_pos to zx_rxpp_pos + 1
                set zx_rxpp_parent to collections.get(zx_rxpp_frames, zx_rxpp_depth).value
                if zx_rxpp_pos < zx_rxpp_len then
                    set zx_rxpp_nextc to zx_char_at(zx_rxpp_pattern, zx_rxpp_pos)
                    if text.index_of("*+?{", zx_rxpp_nextc) is not nothing then
                        if zx_rxpp_node.complex is yes then
                            give back {ok: no, branches: []}
                        end
                        set zx_rxpp_qres to zx_rx_parse_quant({pattern: zx_rxpp_pattern, length: zx_rxpp_len, pos: zx_rxpp_pos})
                        if zx_rxpp_qres.ok is no then
                            give back {ok: no, branches: []}
                        end
                        set zx_rxpp_pos to zx_rxpp_qres.state.pos
                        set zx_rxpp_quants to zx_rxpp_quants + 1
                        if zx_rxpp_quants > MAX_REGEX_QUANTIFIERS then
                            give back {ok: no, branches: []}
                        end
                        if zx_rxpp_pos < zx_rxpp_len then
                            if text.index_of("*+?{", zx_char_at(zx_rxpp_pattern, zx_rxpp_pos)) is not nothing then
                                give back {ok: no, branches: []}
                            end
                        end
                        set zx_rxpp_node to {kind: "repeat", child: zx_rxpp_node, min: zx_rxpp_qres.min, max: zx_rxpp_qres.max}
                        set zx_rxpp_parent.complex to yes
                    end
                end
                if zx_rxpp_node.kind is "group" and zx_rxpp_node.complex is yes then
                    set zx_rxpp_parent.complex to yes
                end
                set zx_rxpp_parent.current to push(zx_rxpp_parent.current, zx_rxpp_node)
                set zx_rxpp_frames to collections.put(zx_rxpp_frames, zx_rxpp_depth, zx_rxpp_parent)
            else if zx_rxpp_ch is "*" or zx_rxpp_ch is "+" or zx_rxpp_ch is "?" or zx_rxpp_ch is "{" or zx_rxpp_ch is "}" or zx_rxpp_ch is "]" then
                give back {ok: no, branches: []}
            else
                set zx_rxpp_node to nothing
                set zx_rxpp_pos_next to zx_rxpp_pos + 1
                if zx_rxpp_ch is "^" then
                    set zx_rxpp_node to {kind: "anchor_start"}
                else if zx_rxpp_ch is "$" then
                    set zx_rxpp_node to {kind: "anchor_end"}
                else if zx_rxpp_ch is "." then
                    set zx_rxpp_node to {kind: "any"}
                else if zx_rxpp_ch is "[" then
                    set zx_rxpp_cres to zx_rx_parse_class_node(zx_rxpp_pattern, zx_rxpp_pos)
                    if zx_rxpp_cres.ok is no then
                        give back {ok: no, branches: []}
                    end
                    set zx_rxpp_node to zx_rxpp_cres.node
                    set zx_rxpp_pos_next to zx_rxpp_cres.pos
                else if zx_rxpp_ch is BACKSLASH_TEXT then
                    set zx_rxpp_eres to zx_rx_parse_escape_node(zx_rxpp_pattern, zx_rxpp_pos)
                    if zx_rxpp_eres.ok is no then
                        give back {ok: no, branches: []}
                    end
                    set zx_rxpp_node to zx_rxpp_eres.node
                    set zx_rxpp_pos_next to zx_rxpp_eres.pos
                else
                    set zx_rxpp_node to {kind: "literal", ch: zx_rxpp_ch}
                end
                set zx_rxpp_pos to zx_rxpp_pos_next
                if zx_rxpp_pos < zx_rxpp_len then
                    set zx_rxpp_nextc to zx_char_at(zx_rxpp_pattern, zx_rxpp_pos)
                    if text.index_of("*+?{", zx_rxpp_nextc) is not nothing then
                        if zx_rxpp_node.kind is "anchor_start" or zx_rxpp_node.kind is "anchor_end" or zx_rxpp_node.kind is "anchor_boundary" or zx_rxpp_node.kind is "anchor_nonboundary" then
                            give back {ok: no, branches: []}
                        end
                        set zx_rxpp_qres to zx_rx_parse_quant({pattern: zx_rxpp_pattern, length: zx_rxpp_len, pos: zx_rxpp_pos})
                        if zx_rxpp_qres.ok is no then
                            give back {ok: no, branches: []}
                        end
                        set zx_rxpp_pos to zx_rxpp_qres.state.pos
                        set zx_rxpp_quants to zx_rxpp_quants + 1
                        if zx_rxpp_quants > MAX_REGEX_QUANTIFIERS then
                            give back {ok: no, branches: []}
                        end
                        if zx_rxpp_pos < zx_rxpp_len then
                            if text.index_of("*+?{", zx_char_at(zx_rxpp_pattern, zx_rxpp_pos)) is not nothing then
                                give back {ok: no, branches: []}
                            end
                        end
                        set zx_rxpp_node to {kind: "repeat", child: zx_rxpp_node, min: zx_rxpp_qres.min, max: zx_rxpp_qres.max}
                        set zx_rxpp_ctx.complex to yes
                    end
                end
                set zx_rxpp_ctx.current to push(zx_rxpp_ctx.current, zx_rxpp_node)
                set zx_rxpp_frames to collections.put(zx_rxpp_frames, zx_rxpp_depth, zx_rxpp_ctx)
            end
        end
        if zx_rxpp_depth is not 0 then
            give back {ok: no, branches: []}
        end
        set zx_rxpp_root to collections.get(zx_rxpp_frames, 0).value
        if length(zx_rxpp_root.current) is 0 then
            give back {ok: no, branches: []}
        end
        set zx_rxpp_branches to push(zx_rxpp_root.branches, zx_rxpp_root.current)
        give back {ok: yes, branches: zx_rxpp_branches}
    end
    to zx_nfa_put(zx_np_states, zx_np_states_count, zx_np_state)
        // states are stored in a dictionary keyed by integer id so records can
        // be patched without relying on mutable list element assignment.
        give back {states: collections.put(zx_np_states, zx_np_states_count, zx_np_state), id: zx_np_states_count, count: zx_np_states_count + 1}
    end
    to zx_nfa_patch(zx_npat_states, zx_npat_outs, zx_npat_target)
        set zx_npat_s to zx_npat_states
        for each zx_npat_out in zx_npat_outs
            if is_record(zx_npat_out) then
                set zx_npat_id to zx_get(zx_npat_out, "id", nothing)
                if is_number(zx_npat_id) then
                    set zx_npat_state to collections.get(zx_npat_s, zx_npat_id).value
                    if is_record(zx_npat_state) then
                        set zx_npat_state.next to zx_npat_target
                        set zx_npat_s to collections.put(zx_npat_s, zx_npat_id, zx_npat_state)
                    end
                end
            end
        end
        give back zx_npat_s
    end
    to zx_rx_compile_with_budget(zx_rxcb_pattern, zx_rxcb_budget)
        set zx_rxcb_b to zx_rxcb_budget
        if not is_text(zx_rxcb_pattern) then
            give back {ok: no, states: collections.defaultdict(nothing), start: -1, prefix: "", anchored: no, budget: zx_rxcb_b}
        end
        // Charge parse/compile cost before touching the pattern so malformed
        // or oversized expressions consume shared aggregate budget too.
        set zx_rxcb_pre to zx_budget_steps_copy(zx_rxcb_b, length(zx_rxcb_pattern) * 16 + 32)
        set zx_rxcb_b to zx_rxcb_pre.budget
        if zx_rxcb_pre.ok is no then
            give back {ok: no, states: collections.defaultdict(nothing), start: -1, prefix: "", anchored: no, budget: zx_rxcb_b}
        end
        set zx_rxcb_pbytes to zx_budget_bytes_copy(zx_rxcb_b, zx_byte_length(zx_rxcb_pattern) + 32)
        set zx_rxcb_b to zx_rxcb_pbytes.budget
        if zx_rxcb_pbytes.ok is no then
            give back {ok: no, states: collections.defaultdict(nothing), start: -1, prefix: "", anchored: no, budget: zx_rxcb_b}
        end
        set zx_rxcb_parsed to zx_rx_parse_pattern(zx_rxcb_pattern)
        if zx_rxcb_parsed.ok is no then
            give back {ok: no, states: collections.defaultdict(nothing), start: -1, prefix: "", anchored: no, budget: zx_rxcb_b}
        end
        set zx_rxcb_states to collections.defaultdict(nothing)
        set zx_rxcb_state_count to 0
        set zx_rxcb_fstack to collections.defaultdict(nothing)
        set zx_rxcb_sp to 0
        set zx_rxcb_tasks to collections.defaultdict(nothing)
        set zx_rxcb_tsp to 0
        set zx_rxcb_tasks to collections.put(zx_rxcb_tasks, 0, {op: "branches", branches: zx_rxcb_parsed.branches})
        set zx_rxcb_tsp to 1
        set zx_rxcb_failed to no
        while zx_rxcb_tsp > 0 and zx_rxcb_failed is no
            set zx_rxcb_tsp to zx_rxcb_tsp - 1
            set zx_rxcb_task to collections.get(zx_rxcb_tasks, zx_rxcb_tsp).value
            set zx_rxcb_op to zx_get(zx_rxcb_task, "op", "")
            if zx_rxcb_op is "branches" then
                set zx_rxcb_brs to zx_rxcb_task.branches
                if length(zx_rxcb_brs) is 0 then
                    set zx_rxcb_failed to yes
                else
                    if length(zx_rxcb_brs) > 1 then
                        set zx_rxcb_tasks to collections.put(zx_rxcb_tasks, zx_rxcb_tsp, {op: "post_alt", count: length(zx_rxcb_brs)})
                        set zx_rxcb_tsp to zx_rxcb_tsp + 1
                    end
                    set zx_rxcb_bi to length(zx_rxcb_brs) - 1
                    while zx_rxcb_bi >= 0
                        set zx_rxcb_tasks to collections.put(zx_rxcb_tasks, zx_rxcb_tsp, {op: "branch", nodes: zx_rxcb_brs[zx_rxcb_bi]})
                        set zx_rxcb_tsp to zx_rxcb_tsp + 1
                        set zx_rxcb_bi to zx_rxcb_bi - 1
                    end
                end
            else if zx_rxcb_op is "branch" then
                set zx_rxcb_nodes to zx_rxcb_task.nodes
                if length(zx_rxcb_nodes) is 0 then
                    set zx_rxcb_failed to yes
                else
                    if length(zx_rxcb_nodes) > 1 then
                        set zx_rxcb_tasks to collections.put(zx_rxcb_tasks, zx_rxcb_tsp, {op: "post_cat", count: length(zx_rxcb_nodes)})
                        set zx_rxcb_tsp to zx_rxcb_tsp + 1
                    end
                    set zx_rxcb_ni to length(zx_rxcb_nodes) - 1
                    while zx_rxcb_ni >= 0
                        set zx_rxcb_tasks to collections.put(zx_rxcb_tasks, zx_rxcb_tsp, {op: "node", node: zx_rxcb_nodes[zx_rxcb_ni]})
                        set zx_rxcb_tsp to zx_rxcb_tsp + 1
                        set zx_rxcb_ni to zx_rxcb_ni - 1
                    end
                end
            else if zx_rxcb_op is "node" then
                set zx_rxcb_node to zx_rxcb_task.node
                set zx_rxcb_kind to zx_rxcb_node.kind
                if zx_rxcb_kind is "group" then
                    set zx_rxcb_tasks to collections.put(zx_rxcb_tasks, zx_rxcb_tsp, {op: "branches", branches: zx_rxcb_node.branches})
                    set zx_rxcb_tsp to zx_rxcb_tsp + 1
                else if zx_rxcb_kind is "repeat" then
                    set zx_rxcb_min to zx_rxcb_node.min
                    set zx_rxcb_max to zx_rxcb_node.max
                    set zx_rxcb_child to zx_rxcb_node.child
                    if zx_rxcb_max >= 0 then
                        if zx_rxcb_max is 0 then
                            set zx_rxcb_tasks to collections.put(zx_rxcb_tasks, zx_rxcb_tsp, {op: "post_empty"})
                            set zx_rxcb_tsp to zx_rxcb_tsp + 1
                        else
                            if zx_rxcb_max > 1 then
                                set zx_rxcb_tasks to collections.put(zx_rxcb_tasks, zx_rxcb_tsp, {op: "post_cat", count: zx_rxcb_max})
                                set zx_rxcb_tsp to zx_rxcb_tsp + 1
                            end
                            set zx_rxcb_opt_count to zx_rxcb_max - zx_rxcb_min
                            set zx_rxcb_oi to 0
                            while zx_rxcb_oi < zx_rxcb_opt_count
                                set zx_rxcb_tasks to collections.put(zx_rxcb_tasks, zx_rxcb_tsp, {op: "post_optional"})
                                set zx_rxcb_tsp to zx_rxcb_tsp + 1
                                set zx_rxcb_tasks to collections.put(zx_rxcb_tasks, zx_rxcb_tsp, {op: "node", node: zx_rxcb_child})
                                set zx_rxcb_tsp to zx_rxcb_tsp + 1
                                set zx_rxcb_oi to zx_rxcb_oi + 1
                            end
                            set zx_rxcb_mi to 0
                            while zx_rxcb_mi < zx_rxcb_min
                                set zx_rxcb_tasks to collections.put(zx_rxcb_tasks, zx_rxcb_tsp, {op: "node", node: zx_rxcb_child})
                                set zx_rxcb_tsp to zx_rxcb_tsp + 1
                                set zx_rxcb_mi to zx_rxcb_mi + 1
                            end
                        end
                    else
                        set zx_rxcb_pieces to zx_rxcb_min + 1
                        if zx_rxcb_pieces > 1 then
                            set zx_rxcb_tasks to collections.put(zx_rxcb_tasks, zx_rxcb_tsp, {op: "post_cat", count: zx_rxcb_pieces})
                            set zx_rxcb_tsp to zx_rxcb_tsp + 1
                        end
                        set zx_rxcb_tasks to collections.put(zx_rxcb_tasks, zx_rxcb_tsp, {op: "post_star"})
                        set zx_rxcb_tsp to zx_rxcb_tsp + 1
                        set zx_rxcb_tasks to collections.put(zx_rxcb_tasks, zx_rxcb_tsp, {op: "node", node: zx_rxcb_child})
                        set zx_rxcb_tsp to zx_rxcb_tsp + 1
                        set zx_rxcb_mi to 0
                        while zx_rxcb_mi < zx_rxcb_min
                            set zx_rxcb_tasks to collections.put(zx_rxcb_tasks, zx_rxcb_tsp, {op: "node", node: zx_rxcb_child})
                            set zx_rxcb_tsp to zx_rxcb_tsp + 1
                            set zx_rxcb_mi to zx_rxcb_mi + 1
                        end
                    end
                else
                    set zx_rxcb_state to {kind: zx_rxcb_kind, next: -1}
                    if zx_rxcb_kind is "literal" then
                        set zx_rxcb_state.ch to zx_rxcb_node.ch
                    else if zx_rxcb_kind is "class" then
                        set zx_rxcb_state.raw to zx_rxcb_node.raw
                    else if zx_rxcb_kind is "escape" then
                        set zx_rxcb_state.code to zx_rxcb_node.code
                    end
                    set zx_rxcb_put to zx_nfa_put(zx_rxcb_states, zx_rxcb_state_count, zx_rxcb_state)
                    set zx_rxcb_states to zx_rxcb_put.states
                    set zx_rxcb_state_count to zx_rxcb_put.count
                    if zx_rxcb_state_count > MAX_REGEX_NFA_STATES then
                        set zx_rxcb_failed to yes
                    else
                        set zx_rxcb_fstack to collections.put(zx_rxcb_fstack, zx_rxcb_sp, {start: zx_rxcb_put.id, outs: [{id: zx_rxcb_put.id}]})
                        set zx_rxcb_sp to zx_rxcb_sp + 1
                    end
                end
            else if zx_rxcb_op is "post_cat" then
                set zx_rxcb_count to zx_rxcb_task.count
                if zx_rxcb_count > 1 then
                    if zx_rxcb_sp < zx_rxcb_count then
                        set zx_rxcb_failed to yes
                    else
                        set zx_rxcb_base to zx_rxcb_sp - zx_rxcb_count
                        set zx_rxcb_fi to 0
                        while zx_rxcb_fi < zx_rxcb_count - 1
                            set zx_rxcb_fa to collections.get(zx_rxcb_fstack, zx_rxcb_base + zx_rxcb_fi).value
                            set zx_rxcb_fb to collections.get(zx_rxcb_fstack, zx_rxcb_base + zx_rxcb_fi + 1).value
                            set zx_rxcb_states to zx_nfa_patch(zx_rxcb_states, zx_rxcb_fa.outs, zx_rxcb_fb.start)
                            set zx_rxcb_fi to zx_rxcb_fi + 1
                        end
                        set zx_rxcb_f_first to collections.get(zx_rxcb_fstack, zx_rxcb_base).value
                        set zx_rxcb_f_last to collections.get(zx_rxcb_fstack, zx_rxcb_base + zx_rxcb_count - 1).value
                        set zx_rxcb_sp to zx_rxcb_base
                        set zx_rxcb_fstack to collections.put(zx_rxcb_fstack, zx_rxcb_sp, {start: zx_rxcb_f_first.start, outs: zx_rxcb_f_last.outs})
                        set zx_rxcb_sp to zx_rxcb_sp + 1
                    end
                end
            else if zx_rxcb_op is "post_alt" then
                set zx_rxcb_count to zx_rxcb_task.count
                if zx_rxcb_sp < zx_rxcb_count or zx_rxcb_count < 1 then
                    set zx_rxcb_failed to yes
                else
                    set zx_rxcb_base to zx_rxcb_sp - zx_rxcb_count
                    set zx_rxcb_exit_put to zx_nfa_put(zx_rxcb_states, zx_rxcb_state_count, {kind: "epsilon", next: -1})
                    set zx_rxcb_states to zx_rxcb_exit_put.states
                    set zx_rxcb_state_count to zx_rxcb_exit_put.count
                    set zx_rxcb_targets to []
                    set zx_rxcb_fi to 0
                    while zx_rxcb_fi < zx_rxcb_count
                        set zx_rxcb_fa to collections.get(zx_rxcb_fstack, zx_rxcb_base + zx_rxcb_fi).value
                        set zx_rxcb_targets to push(zx_rxcb_targets, zx_rxcb_fa.start)
                        set zx_rxcb_states to zx_nfa_patch(zx_rxcb_states, zx_rxcb_fa.outs, zx_rxcb_exit_put.id)
                        set zx_rxcb_fi to zx_rxcb_fi + 1
                    end
                    set zx_rxcb_alt_put to zx_nfa_put(zx_rxcb_states, zx_rxcb_state_count, {kind: "split", targets: zx_rxcb_targets})
                    set zx_rxcb_states to zx_rxcb_alt_put.states
                    set zx_rxcb_state_count to zx_rxcb_alt_put.count
                    set zx_rxcb_sp to zx_rxcb_base
                    set zx_rxcb_fstack to collections.put(zx_rxcb_fstack, zx_rxcb_sp, {start: zx_rxcb_alt_put.id, outs: [{id: zx_rxcb_exit_put.id}]})
                    set zx_rxcb_sp to zx_rxcb_sp + 1
                    if zx_rxcb_state_count > MAX_REGEX_NFA_STATES then
                        set zx_rxcb_failed to yes
                    end
                end
            else if zx_rxcb_op is "post_optional" or zx_rxcb_op is "post_star" then
                if zx_rxcb_sp < 1 then
                    set zx_rxcb_failed to yes
                else
                    set zx_rxcb_sp to zx_rxcb_sp - 1
                    set zx_rxcb_fa to collections.get(zx_rxcb_fstack, zx_rxcb_sp).value
                    set zx_rxcb_exit_put to zx_nfa_put(zx_rxcb_states, zx_rxcb_state_count, {kind: "epsilon", next: -1})
                    set zx_rxcb_states to zx_rxcb_exit_put.states
                    set zx_rxcb_state_count to zx_rxcb_exit_put.count
                    set zx_rxcb_split_put to zx_nfa_put(zx_rxcb_states, zx_rxcb_state_count, {kind: "split", targets: [zx_rxcb_fa.start, zx_rxcb_exit_put.id]})
                    set zx_rxcb_states to zx_rxcb_split_put.states
                    set zx_rxcb_state_count to zx_rxcb_split_put.count
                    if zx_rxcb_op is "post_star" then
                        // Both a completed iteration and the skip path reach the
                        // split: it either repeats the child or exits. Optional
                        // skips directly to exit and only falls through on match.
                        set zx_rxcb_states to zx_nfa_patch(zx_rxcb_states, zx_rxcb_fa.outs, zx_rxcb_split_put.id)
                    else
                        set zx_rxcb_states to zx_nfa_patch(zx_rxcb_states, zx_rxcb_fa.outs, zx_rxcb_exit_put.id)
                    end
                    set zx_rxcb_fstack to collections.put(zx_rxcb_fstack, zx_rxcb_sp, {start: zx_rxcb_split_put.id, outs: [{id: zx_rxcb_exit_put.id}]})
                    set zx_rxcb_sp to zx_rxcb_sp + 1
                    if zx_rxcb_state_count > MAX_REGEX_NFA_STATES then
                        set zx_rxcb_failed to yes
                    end
                end
            else if zx_rxcb_op is "post_empty" then
                set zx_rxcb_empty_put to zx_nfa_put(zx_rxcb_states, zx_rxcb_state_count, {kind: "epsilon", next: -1})
                set zx_rxcb_states to zx_rxcb_empty_put.states
                set zx_rxcb_state_count to zx_rxcb_empty_put.count
                set zx_rxcb_fstack to collections.put(zx_rxcb_fstack, zx_rxcb_sp, {start: zx_rxcb_empty_put.id, outs: [{id: zx_rxcb_empty_put.id}]})
                set zx_rxcb_sp to zx_rxcb_sp + 1
            end
        end
        if zx_rxcb_failed is yes or zx_rxcb_sp is not 1 then
            give back {ok: no, states: collections.defaultdict(nothing), start: -1, prefix: "", anchored: no, budget: zx_rxcb_b}
        end
        set zx_rxcb_root to collections.get(zx_rxcb_fstack, 0).value
        set zx_rxcb_match_put to zx_nfa_put(zx_rxcb_states, zx_rxcb_state_count, {kind: "match", next: -1})
        set zx_rxcb_states to zx_rxcb_match_put.states
        set zx_rxcb_state_count to zx_rxcb_match_put.count
        set zx_rxcb_states to zx_nfa_patch(zx_rxcb_states, zx_rxcb_root.outs, zx_rxcb_match_put.id)
        set zx_rxcb_prefix to ""
        if length(zx_rxcb_parsed.branches) is 1 then
            for each zx_rxcb_node in zx_rxcb_parsed.branches[0]
                if zx_rxcb_node.kind is "literal" then
                    set zx_rxcb_prefix to zx_rxcb_prefix + zx_rxcb_node.ch
                else
                    break
                end
            end
        end
        set zx_rxcb_anchored to yes
        for each zx_rxcb_br in zx_rxcb_parsed.branches
            if length(zx_rxcb_br) is 0 then
                set zx_rxcb_anchored to no
            else if zx_rxcb_br[0].kind is not "anchor_start" then
                set zx_rxcb_anchored to no
            end
        end
        set zx_rxcb_cost to zx_budget_steps_copy(zx_rxcb_b, zx_rxcb_state_count)
        set zx_rxcb_b to zx_rxcb_cost.budget
        if zx_rxcb_cost.ok is no then
            give back {ok: no, states: collections.defaultdict(nothing), start: -1, prefix: "", anchored: no, budget: zx_rxcb_b}
        end
        give back {ok: yes, states: zx_rxcb_states, start: zx_rxcb_root.start, prefix: zx_rxcb_prefix, anchored: zx_rxcb_anchored, budget: zx_rxcb_b}
    end
    to zx_regex_pattern_safe_budget(zx_rspb_pattern, zx_rspb_budget)
        set zx_rspb_b to zx_rspb_budget
        if not is_text(zx_rspb_pattern) then
            give back {safe: no, budget: zx_rspb_b}
        end
        set zx_rspb_compiled to zx_rx_compile_with_budget(zx_rspb_pattern, zx_rspb_b)
        give back {safe: zx_rspb_compiled.ok, budget: zx_rspb_compiled.budget}
    end
    to zx_regex_pattern_safe(zx_rs_pattern)
        set zx_rs_budget to zx_work_budget_new(MAX_EXCLUSION_BUDGET_STEPS, MAX_EXCLUSION_BUDGET_BYTES)
        set zx_rs_safe to zx_regex_pattern_safe_budget(zx_rs_pattern, zx_rs_budget)
        give back zx_rs_safe.safe
    end
    to zx_is_word_char(zx_iwc_ch)
        if not is_text(zx_iwc_ch) or zx_iwc_ch is "" then
            give back no
        end
        if text.index_of("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_", zx_iwc_ch) is not nothing then
            give back yes
        end
        give back no
    end
    to zx_rx_escape_match(zx_rxem_code, zx_rxem_ch)
        if not is_text(zx_rxem_ch) or zx_rxem_ch is "" then
            give back no
        end
        set zx_rxem_hit to no
        if zx_rxem_code is "d" or zx_rxem_code is "D" then
            if text.index_of("0123456789", zx_rxem_ch) is not nothing then
                set zx_rxem_hit to yes
            end
            if zx_rxem_code is "D" then
                give back zx_rxem_hit is no
            end
            give back zx_rxem_hit
        end
        if zx_rxem_code is "w" or zx_rxem_code is "W" then
            if text.index_of("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_", zx_rxem_ch) is not nothing then
                set zx_rxem_hit to yes
            end
            if zx_rxem_code is "W" then
                give back zx_rxem_hit is no
            end
            give back zx_rxem_hit
        end
        if zx_rxem_code is "s" or zx_rxem_code is "S" then
            if zx_rxem_ch is " " or zx_rxem_ch is NEWLINE_TEXT or zx_rxem_ch is CR_TEXT or zx_rxem_ch is bytes.text([9]) then
                set zx_rxem_hit to yes
            end
            if zx_rxem_code is "S" then
                give back zx_rxem_hit is no
            end
            give back zx_rxem_hit
        end
        give back no
    end
    to zx_regex_class_match_budget(zx_rcmb_class, zx_rcmb_ch, zx_rcmb_ci)
        if not is_text(zx_rcmb_class) or not is_text(zx_rcmb_ch) or zx_rcmb_ch is "" or length(zx_rcmb_class) < 3 then
            give back no
        end
        if text.starts_with(zx_rcmb_class, "[") is no or text.ends_with(zx_rcmb_class, "]") is no then
            give back no
        end
        set zx_rcmb_inner to text.slice(zx_rcmb_class, 1, length(zx_rcmb_class) - 2)
        set zx_rcmb_negate to no
        if text.starts_with(zx_rcmb_inner, "^") then
            set zx_rcmb_negate to yes
            set zx_rcmb_inner to text.slice(zx_rcmb_inner, 1, length(zx_rcmb_inner) - 1)
        end
        if zx_rcmb_inner is "" then
            give back no
        end
        set zx_rcmb_hit to no
        set zx_rcmb_i to 0
        while zx_rcmb_i < length(zx_rcmb_inner)
            set zx_rcmb_c to zx_char_at(zx_rcmb_inner, zx_rcmb_i)
            if zx_rcmb_c is BACKSLASH_TEXT then
                if zx_rcmb_i + 1 >= length(zx_rcmb_inner) then
                    give back no
                end
                set zx_rcmb_code to zx_char_at(zx_rcmb_inner, zx_rcmb_i + 1)
                if text.index_of("dDwWsS", zx_rcmb_code) is not nothing then
                    if zx_rx_escape_match(zx_rcmb_code, zx_rcmb_ch) is yes then
                        set zx_rcmb_hit to yes
                    end
                else
                    if zx_rcmb_ch is zx_rcmb_code then
                        set zx_rcmb_hit to yes
                    else if zx_rcmb_ci is yes and text.lowercase(zx_rcmb_ch) is text.lowercase(zx_rcmb_code) then
                        set zx_rcmb_hit to yes
                    end
                end
                set zx_rcmb_i to zx_rcmb_i + 2
            else if zx_rcmb_i + 2 < length(zx_rcmb_inner) and zx_char_at(zx_rcmb_inner, zx_rcmb_i + 1) is "-" then
                set zx_rcmb_hi to zx_char_at(zx_rcmb_inner, zx_rcmb_i + 2)
                set zx_rcmb_cp to zx_utf8_codepoint(zx_rcmb_ch)
                set zx_rcmb_lo_cp to zx_utf8_codepoint(zx_rcmb_c)
                set zx_rcmb_hi_cp to zx_utf8_codepoint(zx_rcmb_hi)
                set zx_rcmb_in_range to no
                if zx_rcmb_cp >= zx_rcmb_lo_cp and zx_rcmb_cp <= zx_rcmb_hi_cp then
                    set zx_rcmb_in_range to yes
                end
                if zx_rcmb_ci is yes and zx_rcmb_in_range is no then
                    set zx_rcmb_lcp to zx_utf8_codepoint(text.lowercase(zx_rcmb_ch))
                    set zx_rcmb_lo_lcp to zx_utf8_codepoint(text.lowercase(zx_rcmb_c))
                    set zx_rcmb_hi_lcp to zx_utf8_codepoint(text.lowercase(zx_rcmb_hi))
                    if zx_rcmb_lcp >= zx_rcmb_lo_lcp and zx_rcmb_lcp <= zx_rcmb_hi_lcp then
                        set zx_rcmb_in_range to yes
                    end
                end
                if zx_rcmb_in_range is yes then
                    set zx_rcmb_hit to yes
                end
                set zx_rcmb_i to zx_rcmb_i + 3
            else
                if zx_rcmb_ch is zx_rcmb_c then
                    set zx_rcmb_hit to yes
                else if zx_rcmb_ci is yes and text.lowercase(zx_rcmb_ch) is text.lowercase(zx_rcmb_c) then
                    set zx_rcmb_hit to yes
                end
                set zx_rcmb_i to zx_rcmb_i + 1
            end
        end
        if zx_rcmb_negate is yes then
            give back zx_rcmb_hit is no
        end
        give back zx_rcmb_hit
    end
    to zx_regex_class_match(zx_rcm_class, zx_rcm_ch)
        give back zx_regex_class_match_budget(zx_rcm_class, zx_rcm_ch, no)
    end
    to zx_rx_epsilon_closure_budget(zx_rxec_states, zx_rxec_active, zx_rxec_pos, zx_rxec_tlen, zx_rxec_text, zx_rxec_budget)
        set zx_rxec_b to zx_rxec_budget
        set zx_rxec_seen to collections.defaultdict(no)
        set zx_rxec_queue to zx_rxec_active
        set zx_rxec_qidx to 0
        set zx_rxec_out to []
        set zx_rxec_matched to no
        while zx_rxec_qidx < length(zx_rxec_queue)
            if zx_get(zx_rxec_b, "exhausted", no) is yes then
                break
            end
            set zx_rxec_id to zx_rxec_queue[zx_rxec_qidx]
            set zx_rxec_qidx to zx_rxec_qidx + 1
            if is_number(zx_rxec_id) and collections.get(zx_rxec_seen, zx_rxec_id).value is not yes then
                set zx_rxec_seen to collections.put(zx_rxec_seen, zx_rxec_id, yes)
                set zx_rxec_st to zx_budget_steps_copy(zx_rxec_b, 4)
                set zx_rxec_b to zx_rxec_st.budget
                if zx_rxec_st.ok is no then
                    break
                end
                set zx_rxec_node to collections.get(zx_rxec_states, zx_rxec_id).value
                if is_record(zx_rxec_node) then
                    set zx_rxec_kind to zx_get(zx_rxec_node, "kind", "")
                    if zx_rxec_kind is "epsilon" then
                        set zx_rxec_nxt to zx_get(zx_rxec_node, "next", -1)
                        if is_number(zx_rxec_nxt) and zx_rxec_nxt >= 0 then
                            set zx_rxec_queue to push(zx_rxec_queue, zx_rxec_nxt)
                        end
                    else if zx_rxec_kind is "split" then
                        set zx_rxec_targets to zx_get(zx_rxec_node, "targets", [])
                        if is_list(zx_rxec_targets) then
                            for each zx_rxec_t in zx_rxec_targets
                                set zx_rxec_queue to push(zx_rxec_queue, zx_rxec_t)
                            end
                        end
                    else if zx_rxec_kind is "anchor_start" then
                        if zx_rxec_pos is 0 then
                            set zx_rxec_nxt to zx_get(zx_rxec_node, "next", -1)
                            if is_number(zx_rxec_nxt) and zx_rxec_nxt >= 0 then
                                set zx_rxec_queue to push(zx_rxec_queue, zx_rxec_nxt)
                            end
                        end
                    else if zx_rxec_kind is "anchor_end" then
                        if zx_rxec_pos is zx_rxec_tlen then
                            set zx_rxec_nxt to zx_get(zx_rxec_node, "next", -1)
                            if is_number(zx_rxec_nxt) and zx_rxec_nxt >= 0 then
                                set zx_rxec_queue to push(zx_rxec_queue, zx_rxec_nxt)
                            end
                        end
                    else if zx_rxec_kind is "anchor_boundary" or zx_rxec_kind is "anchor_nonboundary" then
                        set zx_rxec_prev to ""
                        if zx_rxec_pos > 0 then
                            set zx_rxec_prev to zx_char_at(zx_rxec_text, zx_rxec_pos - 1)
                        end
                        set zx_rxec_next to ""
                        if zx_rxec_pos < zx_rxec_tlen then
                            set zx_rxec_next to zx_char_at(zx_rxec_text, zx_rxec_pos)
                        end
                        set zx_rxec_pw to zx_is_word_char(zx_rxec_prev)
                        set zx_rxec_nw to zx_is_word_char(zx_rxec_next)
                        set zx_rxec_boundary to zx_rxec_pw is not zx_rxec_nw
                        set zx_rxec_pass to no
                        if zx_rxec_kind is "anchor_boundary" and zx_rxec_boundary is yes then
                            set zx_rxec_pass to yes
                        end
                        if zx_rxec_kind is "anchor_nonboundary" and zx_rxec_boundary is no then
                            set zx_rxec_pass to yes
                        end
                        if zx_rxec_pass is yes then
                            set zx_rxec_nxt to zx_get(zx_rxec_node, "next", -1)
                            if is_number(zx_rxec_nxt) and zx_rxec_nxt >= 0 then
                                set zx_rxec_queue to push(zx_rxec_queue, zx_rxec_nxt)
                            end
                        end
                    else if zx_rxec_kind is "match" then
                        set zx_rxec_matched to yes
                    else
                        set zx_rxec_out to push(zx_rxec_out, zx_rxec_id)
                    end
                end
            end
        end
        give back {active: zx_rxec_out, matched: zx_rxec_matched, budget: zx_rxec_b}
    end
    to zx_rx_search_compiled_ci(zx_rxsc_states, zx_rxsc_start, zx_rxsc_text, zx_rxsc_budget, zx_rxsc_anchored, zx_rxsc_ci)
        set zx_rxsc_b to zx_rxsc_budget
        set zx_rxsc_tlen to length(zx_rxsc_text)
        set zx_rxsc_pos to 0
        set zx_rxsc_active to []
        set zx_rxsc_found to no
        while zx_rxsc_pos <= zx_rxsc_tlen
            if zx_get(zx_rxsc_b, "exhausted", no) is yes then
                break
            end
            set zx_rxsc_seeds to zx_rxsc_active
            if zx_rxsc_pos is 0 or (zx_rxsc_anchored is no and zx_rxsc_pos > 0) then
                set zx_rxsc_seeds to push(zx_rxsc_seeds, zx_rxsc_start)
            end
            if length(zx_rxsc_seeds) is 0 then
                break
            end
            set zx_rxsc_cl to zx_rx_epsilon_closure_budget(zx_rxsc_states, zx_rxsc_seeds, zx_rxsc_pos, zx_rxsc_tlen, zx_rxsc_text, zx_rxsc_b)
            set zx_rxsc_b to zx_rxsc_cl.budget
            if zx_get(zx_rxsc_b, "exhausted", no) is yes then
                break
            end
            if zx_rxsc_cl.matched is yes then
                set zx_rxsc_found to yes
                break
            end
            if zx_rxsc_pos is zx_rxsc_tlen then
                break
            end
            set zx_rxsc_ch to zx_char_at(zx_rxsc_text, zx_rxsc_pos)
            set zx_rxsc_next to []
            for each zx_rxsc_id in zx_rxsc_cl.active
                set zx_rxsc_stp to zx_budget_steps_copy(zx_rxsc_b, 4)
                set zx_rxsc_b to zx_rxsc_stp.budget
                if zx_rxsc_stp.ok is no then
                    break
                end
                set zx_rxsc_node to collections.get(zx_rxsc_states, zx_rxsc_id).value
                if is_record(zx_rxsc_node) then
                    set zx_rxsc_kind to zx_get(zx_rxsc_node, "kind", "")
                    set zx_rxsc_hit to no
                    if zx_rxsc_kind is "literal" then
                        set zx_rxsc_lit to zx_get(zx_rxsc_node, "ch", "")
                        if zx_rxsc_ch is zx_rxsc_lit then
                            set zx_rxsc_hit to yes
                        else if zx_rxsc_ci is yes and text.lowercase(zx_rxsc_ch) is text.lowercase(zx_rxsc_lit) then
                            set zx_rxsc_hit to yes
                        end
                    else if zx_rxsc_kind is "any" then
                        set zx_rxsc_hit to yes
                    else if zx_rxsc_kind is "class" then
                        if zx_regex_class_match_budget(zx_get(zx_rxsc_node, "raw", ""), zx_rxsc_ch, zx_rxsc_ci) is yes then
                            set zx_rxsc_hit to yes
                        end
                    else if zx_rxsc_kind is "escape" then
                        if zx_rx_escape_match(zx_get(zx_rxsc_node, "code", ""), zx_rxsc_ch) is yes then
                            set zx_rxsc_hit to yes
                        end
                    end
                    if zx_rxsc_hit is yes then
                        set zx_rxsc_nxt to zx_get(zx_rxsc_node, "next", -1)
                        if is_number(zx_rxsc_nxt) and zx_rxsc_nxt >= 0 then
                            set zx_rxsc_next to push(zx_rxsc_next, zx_rxsc_nxt)
                        end
                    end
                end
            end
            set zx_rxsc_pos to zx_rxsc_pos + 1
            set zx_rxsc_active to zx_rxsc_next
        end
        give back {matched: zx_rxsc_found, budget: zx_rxsc_b}
    end
    to zx_rx_search_compiled(zx_rxsc_states, zx_rxsc_start, zx_rxsc_text, zx_rxsc_budget, zx_rxsc_anchored)
        give back zx_rx_search_compiled_ci(zx_rxsc_states, zx_rxsc_start, zx_rxsc_text, zx_rxsc_budget, zx_rxsc_anchored, no)
    end
    to zx_rx_seed_positions(zx_rxsp_text, zx_rxsp_compiled)
        set zx_rxsp_tlen to length(zx_rxsp_text)
        if zx_rxsp_compiled.anchored is yes then
            give back [0]
        end
        set zx_rxsp_prefix to zx_rxsp_compiled.prefix
        if zx_rxsp_prefix is not "" then
            set zx_rxsp_seeds to []
            set zx_rxsp_remaining to zx_rxsp_text
            set zx_rxsp_offset to 0
            while length(zx_rxsp_remaining) > 0
                set zx_rxsp_idx to text.index_of(zx_rxsp_remaining, zx_rxsp_prefix)
                if zx_rxsp_idx is nothing then
                    break
                end
                set zx_rxsp_actual to zx_rxsp_offset + zx_rxsp_idx
                set zx_rxsp_seeds to push(zx_rxsp_seeds, zx_rxsp_actual)
                set zx_rxsp_step to zx_rxsp_idx + 1
                if zx_rxsp_step >= length(zx_rxsp_remaining) then
                    break
                end
                set zx_rxsp_remaining to text.slice(zx_rxsp_remaining, zx_rxsp_step, length(zx_rxsp_remaining) - zx_rxsp_step)
                set zx_rxsp_offset to zx_rxsp_actual + 1
            end
            give back zx_rxsp_seeds
        end
        set zx_rxsp_seeds to []
        set zx_rxsp_i to 0
        while zx_rxsp_i <= zx_rxsp_tlen
            set zx_rxsp_seeds to push(zx_rxsp_seeds, zx_rxsp_i)
            set zx_rxsp_i to zx_rxsp_i + 1
        end
        give back zx_rxsp_seeds
    end
    to zx_regex_match_budget_ci(zx_rmbc_text, zx_rmbc_pattern, zx_rmbc_budget, zx_rmbc_ci)
        set zx_rmbc_b to zx_rmbc_budget
        if not is_text(zx_rmbc_text) or not is_text(zx_rmbc_pattern) then
            give back {match: no, ok: no, budget: zx_rmbc_b}
        end
        if zx_byte_length(zx_rmbc_text) > MAX_PATH_LENGTH then
            give back {match: no, ok: no, budget: zx_rmbc_b}
        end
        set zx_rmbc_bytes to zx_budget_bytes_copy(zx_rmbc_b, zx_byte_length(zx_rmbc_text) + zx_byte_length(zx_rmbc_pattern) + 64)
        set zx_rmbc_b to zx_rmbc_bytes.budget
        if zx_rmbc_bytes.ok is no then
            give back {match: no, ok: no, budget: zx_rmbc_b}
        end
        set zx_rmbc_estimate to (length(zx_rmbc_text) + 1) + length(zx_rmbc_pattern) * 16 + 32
        if zx_rmbc_estimate < 8 then
            set zx_rmbc_estimate to 8
        end
        set zx_rmbc_steps to zx_budget_steps_copy(zx_rmbc_b, zx_rmbc_estimate)
        set zx_rmbc_b to zx_rmbc_steps.budget
        if zx_rmbc_steps.ok is no then
            give back {match: no, ok: no, budget: zx_rmbc_b}
        end
        set zx_rmbc_compiled to zx_rx_compile_with_budget(zx_rmbc_pattern, zx_rmbc_b)
        set zx_rmbc_b to zx_rmbc_compiled.budget
        if zx_rmbc_compiled.ok is no then
            give back {match: no, ok: no, budget: zx_rmbc_b}
        end
        set zx_rmbc_run to zx_rx_search_compiled_ci(zx_rmbc_compiled.states, zx_rmbc_compiled.start, zx_rmbc_text, zx_rmbc_b, zx_rmbc_compiled.anchored, zx_rmbc_ci)
        set zx_rmbc_b to zx_rmbc_run.budget
        give back {match: zx_rmbc_run.matched, ok: yes, budget: zx_rmbc_b}
    end
    to zx_regex_match_budget(zx_rmb_text, zx_rmb_pattern, zx_rmb_budget)
        give back zx_regex_match_budget_ci(zx_rmb_text, zx_rmb_pattern, zx_rmb_budget, no)
    end
    to zx_regex_match_safe(zx_rms_text, zx_rms_pattern)
        set zx_rms_budget to zx_work_budget_new(MAX_GLOB_STEPS, MAX_SAFE_INTEGER)
        set zx_rms_result to zx_regex_match_budget(zx_rms_text, zx_rms_pattern, zx_rms_budget)
        give back zx_rms_result.match
    end
    to zx_regex_match_ci_safe(zx_rmcis_text, zx_rmcis_pattern)
        set zx_rmcis_budget to zx_work_budget_new(MAX_GLOB_STEPS, MAX_SAFE_INTEGER)
        set zx_rmcis_result to zx_regex_match_budget_ci(zx_rmcis_text, zx_rmcis_pattern, zx_rmcis_budget, yes)
        give back zx_rmcis_result.match
    end
    to zx_prepare_exclusions_budget(zx_peb_patterns, zx_peb_budget)
        set zx_peb_out to []
        set zx_peb_b to zx_peb_budget
        if not is_list(zx_peb_patterns) then
            give back {prepared: zx_peb_out, budget: zx_peb_b}
        end
        set zx_peb_i to 0
        for each zx_peb_raw in zx_peb_patterns
            if zx_get(zx_peb_b, "exhausted", no) is yes then
                break
            end
            if zx_peb_i >= MAX_EXCLUDE_PATTERNS then
                set zx_peb_b.exhausted to yes
                break
            end
            set zx_peb_pat to text.trim(zx_text_or(zx_peb_raw, ""))
            if zx_peb_pat is not "" and zx_byte_length(zx_peb_pat) <= MAX_EXCLUDE_PATTERN and text.contains(zx_peb_pat, NUL_BYTE) is no and zx_text_has_control(zx_peb_pat) is no then
                set zx_peb_bres to zx_budget_bytes_copy(zx_peb_b, zx_byte_length(zx_peb_pat) + 32)
                set zx_peb_b to zx_peb_bres.budget
                if zx_peb_bres.ok is no then
                    break
                end
                set zx_peb_safe to zx_regex_pattern_safe_budget(zx_peb_pat, zx_peb_b)
                set zx_peb_b to zx_peb_safe.budget
                if zx_get(zx_peb_b, "exhausted", no) is yes then
                    break
                end
                set zx_peb_regex to no
                if zx_peb_safe.safe is yes then
                    set zx_peb_regex to yes
                end
                set zx_peb_out to push(zx_peb_out, {pattern: zx_peb_pat, regex: zx_peb_regex})
            end
            set zx_peb_i to zx_peb_i + 1
        end
        give back {prepared: zx_peb_out, budget: zx_peb_b}
    end
    to zx_prepare_exclusions(zx_pe_patterns)
        set zx_pe_budget to zx_work_budget_new(MAX_EXCLUSION_BUDGET_STEPS, MAX_EXCLUSION_BUDGET_BYTES)
        set zx_pe_result to zx_prepare_exclusions_budget(zx_pe_patterns, zx_pe_budget)
        give back zx_pe_result.prepared
    end
    to zx_excluded_prepared_budget(zx_epb_path, zx_epb_prepared, zx_epb_budget)
        set zx_epb_b to zx_epb_budget
        set zx_epb_clean to zx_text_or(zx_epb_path, "")
        if zx_epb_clean is "" then
            give back {excluded: no, budget: zx_epb_b}
        end
        if not is_list(zx_epb_prepared) then
            give back {excluded: no, budget: zx_epb_b}
        end
        if zx_get(zx_epb_b, "exhausted", no) is yes then
            give back {excluded: yes, budget: zx_epb_b}
        end
        for each zx_epb_item in zx_epb_prepared
            if zx_get(zx_epb_b, "exhausted", no) is yes then
                give back {excluded: yes, budget: zx_epb_b}
            end
            if is_record(zx_epb_item) then
                set zx_epb_pat to zx_get(zx_epb_item, "pattern", "")
                if zx_epb_pat is not "" then
                    set zx_epb_bres to zx_budget_bytes_copy(zx_epb_b, zx_byte_length(zx_epb_clean) + zx_byte_length(zx_epb_pat) + 64)
                    set zx_epb_b to zx_epb_bres.budget
                    if zx_epb_bres.ok is no then
                        give back {excluded: yes, budget: zx_epb_b}
                    end
                    set zx_epb_sres to zx_budget_step_copy(zx_epb_b)
                    set zx_epb_b to zx_epb_sres.budget
                    if zx_epb_sres.ok is no then
                        give back {excluded: yes, budget: zx_epb_b}
                    end
                    if text.contains(zx_epb_clean, zx_epb_pat) then
                        give back {excluded: yes, budget: zx_epb_b}
                    end
                    set zx_epb_glob_res to zx_glob_match_budget(zx_epb_clean, zx_epb_pat, zx_epb_b)
                    set zx_epb_b to zx_epb_glob_res.budget
                    if zx_epb_glob_res.match is yes then
                        give back {excluded: yes, budget: zx_epb_b}
                    end
                    if zx_get(zx_epb_item, "regex", no) is yes then
                        set zx_epb_regex_res to zx_regex_match_budget(zx_epb_clean, zx_epb_pat, zx_epb_b)
                        set zx_epb_b to zx_epb_regex_res.budget
                        if zx_epb_regex_res.match is yes then
                            give back {excluded: yes, budget: zx_epb_b}
                        end
                    end
                    if zx_get(zx_epb_b, "exhausted", no) is yes then
                        give back {excluded: yes, budget: zx_epb_b}
                    end
                end
            end
        end
        give back {excluded: no, budget: zx_epb_b}
    end
    to zx_excluded_prepared(zx_ep_path, zx_ep_prepared)
        set zx_ep_budget to zx_work_budget_new(MAX_EXCLUSION_BUDGET_STEPS, MAX_EXCLUSION_BUDGET_BYTES)
        set zx_ep_result to zx_excluded_prepared_budget(zx_ep_path, zx_ep_prepared, zx_ep_budget)
        give back zx_ep_result.excluded
    end
    to zx_excluded(zx_ex_path, zx_ex_patterns)
        set zx_ex_budget to zx_work_budget_new(MAX_EXCLUSION_BUDGET_STEPS, MAX_EXCLUSION_BUDGET_BYTES)
        set zx_ex_prep to zx_prepare_exclusions_budget(zx_ex_patterns, zx_ex_budget)
        set zx_ex_budget to zx_ex_prep.budget
        set zx_ex_result to zx_excluded_prepared_budget(zx_ex_path, zx_ex_prep.prepared, zx_ex_budget)
        give back zx_ex_result.excluded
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
        if zx_ne_p is "" or text.contains(zx_ne_p, NUL_BYTE) or zx_byte_length(zx_ne_p) > MAX_PATH_LENGTH then
            give back nothing
        end
        if zx_text_has_path_control(zx_ne_p) is yes then
            give back nothing
        end
        // Database paths are absolute and already normalized so a stored
        // entry can never become a relative or traversal cd target.
        set zx_ne_norm to zx_normalize_path(zx_ne_p, {})
        if zx_ne_norm is "" or zx_ne_norm is not zx_ne_p then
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
    to zx_text_less(zx_tl_left, zx_tl_right)
        set zx_tl_lbytes to []
        set zx_tl_rbytes to []
        try
            set zx_tl_lbytes to bytes.from_text(zx_text_or(zx_tl_left, ""))
            set zx_tl_rbytes to bytes.from_text(zx_text_or(zx_tl_right, ""))
        catch zx_tl_problem
            give back no
        end
        set zx_tl_i to 0
        while zx_tl_i < length(zx_tl_lbytes) and zx_tl_i < length(zx_tl_rbytes)
            set zx_tl_lb to zx_int_in_range(zx_tl_lbytes[zx_tl_i], 0, 255)
            set zx_tl_rb to zx_int_in_range(zx_tl_rbytes[zx_tl_i], 0, 255)
            if zx_tl_lb is nothing or zx_tl_rb is nothing then
                give back no
            end
            if zx_tl_lb < zx_tl_rb then
                give back yes
            end
            if zx_tl_lb > zx_tl_rb then
                give back no
            end
            set zx_tl_i to zx_tl_i + 1
        end
        if length(zx_tl_lbytes) < length(zx_tl_rbytes) then
            give back yes
        end
        give back no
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
        set zx_be_llast to zx_get(zx_record_or(zx_be_left), "last_accessed", 0)
        set zx_be_rlast to zx_get(zx_record_or(zx_be_right), "last_accessed", 0)
        if zx_be_llast is nothing then
            set zx_be_llast to 0
        end
        if zx_be_rlast is nothing then
            set zx_be_rlast to 0
        end
        set zx_be_laccess to zx_non_negative(zx_be_llast)
        set zx_be_raccess to zx_non_negative(zx_be_rlast)
        if zx_be_laccess > zx_be_raccess then
            give back yes
        end
        if zx_be_laccess < zx_be_raccess then
            give back no
        end
        set zx_be_lrank to zx_non_negative(zx_get(zx_record_or(zx_be_left), "rank", 0))
        set zx_be_rrank to zx_non_negative(zx_get(zx_record_or(zx_be_right), "rank", 0))
        if zx_be_lrank > zx_be_rrank then
            give back yes
        end
        if zx_be_lrank < zx_be_rrank then
            give back no
        end
        set zx_be_lpath to zx_text_or(zx_get(zx_record_or(zx_be_left), "path", ""), "")
        set zx_be_rpath to zx_text_or(zx_get(zx_record_or(zx_be_right), "path", ""), "")
        if zx_text_less(zx_be_lpath, zx_be_rpath) is yes then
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
    to zx_query_is_invalid(zx_qi_query)
        if is_list(zx_qi_query) then
            if length(zx_qi_query) > MAX_QUERY_BYTES + 1 then
                give back yes
            end
            set zx_qi_total to 0
            set zx_qi_count to 0
            for each zx_qi_item in zx_qi_query
                if not is_text(zx_qi_item) then
                    give back yes
                end
                if zx_qi_count > 0 then
                    set zx_qi_total to zx_qi_total + 1
                end
                set zx_qi_total to zx_qi_total + zx_byte_length(zx_qi_item)
                set zx_qi_count to zx_qi_count + 1
                if zx_qi_total > MAX_QUERY_BYTES or zx_text_has_control(zx_qi_item) then
                    give back yes
                end
            end
            give back no
        end
        if not is_text(zx_qi_query) then
            give back yes
        end
        if zx_byte_length(zx_qi_query) > MAX_QUERY_BYTES or zx_text_has_control(zx_qi_query) then
            give back yes
        end
        give back no
    end
    to zx_query_words(zx_qw_query)
        set zx_qw_text to ""
        if is_list(zx_qw_query) then
            if length(zx_qw_query) > MAX_QUERY_BYTES + 1 then
                give back []
            end
            set zx_qw_used to 0
            set zx_qw_count to 0
            for each zx_qw_item in zx_qw_query
                if not is_text(zx_qw_item) then
                    give back []
                end
                set zx_qw_item_len to zx_byte_length(zx_qw_item)
                if zx_qw_count > 0 then
                    set zx_qw_used to zx_qw_used + 1
                end
                set zx_qw_used to zx_qw_used + zx_qw_item_len
                if zx_qw_used > MAX_QUERY_BYTES then
                    give back []
                end
                if zx_qw_text is "" then
                    set zx_qw_text to zx_qw_item
                else
                    set zx_qw_text to zx_qw_text + " " + zx_qw_item
                end
                set zx_qw_count to zx_qw_count + 1
            end
        else
            set zx_qw_text to zx_text_or(zx_qw_query, "")
        end
        if zx_byte_length(zx_qw_text) > MAX_QUERY_BYTES then
            give back []
        end
        if zx_text_has_control(zx_qw_text) then
            give back []
        end
        set zx_qw_text to text.trim(zx_qw_text)
        if zx_qw_text is "" then
            give back []
        end
        set zx_qw_out to []
        for each zx_qw_part in text.split(zx_qw_text, " ")
            set zx_qw_word to text.trim(zx_qw_part)
            if zx_qw_word is not "" then
                set zx_qw_out to push(zx_qw_out, zx_qw_word)
            end
        end
        give back zx_qw_out
    end
    to zx_query_term_is_regex(zx_qtir_term)
        if not is_text(zx_qtir_term) then
            give back no
        end
        if text.contains(zx_qtir_term, BACKSLASH_TEXT) then
            give back yes
        end
        for each zx_qtir_meta in ["^", "$", ".", "*", "+", "?", "(", ")", "[", "]", "{", "}", "|"]
            if text.contains(zx_qtir_term, zx_qtir_meta) then
                give back yes
            end
        end
        give back no
    end
    to zx_matches_path_budget(zx_mpb_path, zx_mpb_words, zx_mpb_budget)
        set zx_mpb_b to zx_mpb_budget
        if not is_text(zx_mpb_path) or not is_list(zx_mpb_words) then
            give back {match: no, budget: zx_mpb_b}
        end
        set zx_mpb_hay to text.lowercase(zx_mpb_path)
        set zx_mpb_ok to yes
        for each zx_mpb_word in zx_mpb_words
            if zx_get(zx_mpb_b, "exhausted", no) is yes then
                set zx_mpb_ok to no
                break
            end
            if not is_text(zx_mpb_word) then
                set zx_mpb_ok to no
                break
            end
            set zx_mpb_breq to zx_budget_bytes_copy(zx_mpb_b, zx_byte_length(zx_mpb_path) + zx_byte_length(zx_mpb_word) + 64)
            set zx_mpb_b to zx_mpb_breq.budget
            if zx_mpb_breq.ok is no then
                set zx_mpb_ok to no
                break
            end
            set zx_mpb_sreq to zx_budget_step_copy(zx_mpb_b)
            set zx_mpb_b to zx_mpb_sreq.budget
            if zx_mpb_sreq.ok is no then
                set zx_mpb_ok to no
                break
            end
            if zx_query_term_is_regex(zx_mpb_word) is yes then
                set zx_mpb_rres to zx_regex_match_budget_ci(zx_mpb_path, zx_mpb_word, zx_mpb_b, yes)
                set zx_mpb_b to zx_mpb_rres.budget
                if zx_mpb_rres.ok is no or zx_get(zx_mpb_b, "exhausted", no) is yes or zx_mpb_rres.match is no then
                    set zx_mpb_ok to no
                    break
                end
            else
                if text.contains(zx_mpb_hay, text.lowercase(zx_mpb_word)) is no then
                    set zx_mpb_ok to no
                    break
                end
            end
        end
        if zx_get(zx_mpb_b, "exhausted", no) is yes then
            set zx_mpb_ok to no
        end
        give back {match: zx_mpb_ok, budget: zx_mpb_b}
    end
    to zx_matches_path(zx_mp_path, zx_mp_words)
        set zx_mp_budget to zx_work_budget_new(MAX_EXCLUSION_BUDGET_STEPS, MAX_EXCLUSION_BUDGET_BYTES)
        set zx_mp_result to zx_matches_path_budget(zx_mp_path, zx_mp_words, zx_mp_budget)
        give back zx_mp_result.match
    end
    to zx_query_entries(zx_qe_db, zx_qe_query, zx_qe_now, zx_qe_options)
        set zx_qe_opts to zx_record_or(zx_qe_options)
        if not is_record(zx_qe_db) then
            give back []
        end
        set zx_qe_raw_entries to zx_get(zx_qe_db, "entries", nothing)
        if not is_list(zx_qe_raw_entries) then
            give back []
        end
        set zx_qe_now_i to zx_int_in_range(zx_get(zx_qe_opts, "now", zx_qe_now), 0, MAX_SAFE_INTEGER)
        if zx_qe_now_i is nothing then
            set zx_qe_now_i to zx_int_in_range(zx_qe_now, 0, MAX_SAFE_INTEGER)
        end
        if zx_qe_now_i is nothing then
            give back []
        end
        set zx_qe_patterns to zx_list_or(zx_get(zx_qe_opts, "exclusions", []))
        set zx_qe_budget to zx_work_budget_new(MAX_EXCLUSION_BUDGET_STEPS, MAX_EXCLUSION_BUDGET_BYTES)
        set zx_qe_prep_res to zx_prepare_exclusions_budget(zx_qe_patterns, zx_qe_budget)
        set zx_qe_budget to zx_qe_prep_res.budget
        set zx_qe_prepared to zx_qe_prep_res.prepared
        set zx_qe_raw_count to length(zx_qe_raw_entries)
        if zx_qe_raw_count > MAX_ENTRIES then
            set zx_qe_raw_count to MAX_ENTRIES
        end
        if length(zx_qe_prepared) > 0 and zx_qe_raw_count * length(zx_qe_prepared) > MAX_EXCLUSION_PAIRS then
            give back []
        end
        set zx_qe_include to zx_get(zx_qe_opts, "include_excluded", no)
        if zx_query_is_invalid(zx_qe_query) is yes then
            give back []
        end
        set zx_qe_words to zx_query_words(zx_qe_query)
        set zx_qe_entries to []
        set zx_qe_count to 0
        for each zx_qe_raw in zx_qe_raw_entries
            if zx_qe_count >= MAX_ENTRIES or zx_get(zx_qe_budget, "exhausted", no) is yes then
                break
            end
            set zx_qe_entry to zx_normalize_entry(zx_qe_raw)
            if zx_qe_entry is not nothing then
                set zx_qe_count to zx_qe_count + 1
                set zx_qe_ok to yes
                if zx_qe_include is no then
                    set zx_qe_ex_res to zx_excluded_prepared_budget(zx_qe_entry.path, zx_qe_prepared, zx_qe_budget)
                    set zx_qe_budget to zx_qe_ex_res.budget
                    if zx_qe_ex_res.excluded is yes then
                        set zx_qe_ok to no
                    end
                end
                if zx_get(zx_qe_budget, "exhausted", no) is yes then
                    give back []
                end
                if zx_qe_ok is yes then
                    set zx_qe_match_res to zx_matches_path_budget(zx_qe_entry.path, zx_qe_words, zx_qe_budget)
                    set zx_qe_budget to zx_qe_match_res.budget
                    if zx_get(zx_qe_budget, "exhausted", no) is yes then
                        give back []
                    end
                    if zx_qe_match_res.match is yes then
                        set zx_qe_entries to push(zx_qe_entries, zx_qe_entry)
                    end
                end
            end
        end
        if zx_get(zx_qe_budget, "exhausted", no) is yes then
            give back []
        end
        set zx_qe_sorted to zx_sort_entries(zx_qe_entries, zx_qe_now_i)
        set zx_qe_out to []
        for each zx_qe_ranked in zx_qe_sorted
            set zx_qe_out to push(zx_qe_out, {path: zx_qe_ranked.path, rank: zx_qe_ranked.rank, last_accessed: zx_qe_ranked.last_accessed, score: zx_frecency(zx_qe_ranked, zx_qe_now_i)})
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
        // Count line breaks before splitting so a newline flood cannot force
        // millions of temporary strings to be allocated.
        if text.count(zx_pl_text, NEWLINE_TEXT) + 1 > MAX_LEGACY_LINES then
            give back {ok: no, corrupt: yes, legacy: yes, db: nothing, invalid_lines: 0, message: "legacy database has too many lines"}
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
            if zx_byte_length(zx_pl_line) > MAX_LEGACY_LINE_BYTES then
                set zx_pl_invalid to zx_pl_invalid + 1
            else if zx_pl_line is "" or text.trim(zx_pl_line) is "" then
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
    to zx_parse_database_at_key(zx_pdb_text, zx_pdb_now, zx_pdb_key_path)
        if not is_text(zx_pdb_text) then
            give back {ok: no, corrupt: yes, legacy: no, db: nothing, invalid_lines: 0, message: "database is not text"}
        end
        if zx_byte_length(zx_pdb_text) > MAX_DB_BYTES then
            give back {ok: no, corrupt: yes, legacy: no, db: nothing, invalid_lines: 0, message: "database is too large"}
        end
        set zx_pdb_clean to text.trim(zx_pdb_text)
        if zx_pdb_clean is "" then
            // An existing empty/whitespace-only file is a truncated or
            // overwritten database, never a valid empty database. Only a
            // genuinely missing file initializes empty state.
            give back {ok: no, corrupt: yes, legacy: no, db: nothing, invalid_lines: 0, message: "database is empty or incomplete"}
        end
        // Inspect only the first line; do not split the whole payload before
        // format detection (prevents duplicate allocation on newline floods).
        set zx_pdb_nl to text.index_of(zx_pdb_text, "\n")
        set zx_pdb_first to zx_pdb_text
        if zx_pdb_nl is not nothing then
            set zx_pdb_first to text.slice(zx_pdb_text, 0, zx_pdb_nl)
        end
        set zx_pdb_header to text.trim(zx_pdb_first)
        if text.starts_with(zx_pdb_header, DB_FORMAT) then
            if length(zx_pdb_header) is not length(DB_FORMAT) + 1 + length(to_text(DB_VERSION)) + 1 + 64 then
                give back {ok: no, corrupt: yes, legacy: no, db: nothing, invalid_lines: 0, message: "database header is malformed"}
            end
            if zx_pdb_nl is nothing then
                give back {ok: no, corrupt: yes, legacy: no, db: nothing, invalid_lines: 0, message: "database body is missing"}
            end
            set zx_pdb_body to text.trim(text.slice(zx_pdb_text, zx_pdb_nl + 1, length(zx_pdb_text) - zx_pdb_nl - 1))
            set zx_pdb_rest to text.slice(zx_pdb_header, length(DB_FORMAT) + 1, length(zx_pdb_header) - length(DB_FORMAT) - 1)
            set zx_pdb_gap to text.index_of(zx_pdb_rest, " ")
            if zx_pdb_gap is nothing or zx_pdb_gap <= 0 then
                give back {ok: no, corrupt: yes, legacy: no, db: nothing, invalid_lines: 0, message: "database header is malformed"}
            end
            set zx_pdb_version to text.slice(zx_pdb_rest, 0, zx_pdb_gap)
            set zx_pdb_checksum to text.slice(zx_pdb_rest, zx_pdb_gap + 1, length(zx_pdb_rest) - zx_pdb_gap - 1)
            if text.contains(zx_pdb_checksum, " ") or text.contains(zx_pdb_version, " ") then
                give back {ok: no, corrupt: yes, legacy: no, db: nothing, invalid_lines: 0, message: "database header is malformed"}
            end
            set zx_pdb_hex_ok to yes
            set zx_pdb_hi to 0
            while zx_pdb_hi < length(zx_pdb_checksum)
                if text.contains("0123456789abcdef", zx_char_at(zx_pdb_checksum, zx_pdb_hi)) is no then
                    set zx_pdb_hex_ok to no
                    break
                end
                set zx_pdb_hi to zx_pdb_hi + 1
            end
            if zx_pdb_hex_ok is no or length(zx_pdb_checksum) is not 64 then
                give back {ok: no, corrupt: yes, legacy: no, db: nothing, invalid_lines: 0, message: "database header is malformed"}
            end
            if zx_pdb_version is not to_text(DB_VERSION) then
                give back {ok: no, corrupt: yes, legacy: no, db: nothing, invalid_lines: 0, message: "unsupported database version: " + zx_pdb_version}
            end
            // Authenticate only with the existing key. Missing or transiently
            // unreadable key state is a key error, never database corruption.
            set zx_pdb_key_status to zx_integrity_key_status_at(zx_pdb_key_path)
            if zx_pdb_key_status.ok is no then
                give back {ok: no, corrupt: no, key_error: yes, legacy: no, db: nothing, invalid_lines: 0, message: "database authentication key unavailable: " + zx_pdb_key_status.message}
            end
            set zx_pdb_expected to zx_db_checksum_with_key(zx_pdb_body, zx_pdb_key_status.key)
            if zx_pdb_expected is "" then
                give back {ok: no, corrupt: no, key_error: yes, legacy: no, db: nothing, invalid_lines: 0, message: "database authentication key failed"}
            end
            if zx_constant_time_equal(zx_pdb_expected, zx_pdb_checksum) is no then
                // Never trust or expose payload bytes from a checksum mismatch.
                give back {ok: no, corrupt: yes, legacy: no, db: nothing, invalid_lines: 0, message: "database authentication failed"}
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
            give back {ok: yes, corrupt: no, legacy: no, db: zx_pdb_db, invalid_lines: 0, message: ""}
        end
        if text.starts_with(zx_pdb_clean, "{") or text.starts_with(zx_pdb_clean, "[") then
            give back {ok: no, corrupt: yes, legacy: no, db: nothing, invalid_lines: 0, message: "unchecksummed JSON database rejected"}
        end
        give back zx_parse_legacy_db(zx_pdb_text, zx_pdb_now)
    end
    to zx_parse_database(zx_pdb_text, zx_pdb_now)
        give back zx_parse_database_at_key(zx_pdb_text, zx_pdb_now, zx_integrity_key_path())
    end
    to zx_format_database_with_key(zx_fwk_db, zx_fwk_key)
        set zx_fwk_norm to zx_normalize_db(zx_fwk_db, 0)
        set zx_fwk_body to json.stringify({format: DB_FORMAT, version: DB_VERSION, updated: zx_fwk_norm.updated, entries: zx_fwk_norm.entries})
        set zx_fwk_checksum to zx_db_checksum_with_key(zx_fwk_body, zx_fwk_key)
        give back DB_FORMAT + " " + to_text(DB_VERSION) + " " + zx_fwk_checksum + "\n" + zx_fwk_body + "\n"
    end
    to zx_format_database(zx_fd_db)
        set zx_fd_norm to zx_normalize_db(zx_fd_db, 0)
        set zx_fd_body to json.stringify({format: DB_FORMAT, version: DB_VERSION, updated: zx_fd_norm.updated, entries: zx_fd_norm.entries})
        set zx_fd_checksum to zx_db_checksum(zx_fd_body)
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
        if zx_private_state_path_trusted(zx_ld_path) is no then
            give back {ok: no, missing: no, corrupt: no, invalid_path: yes, legacy: no, db: nothing, path: zx_ld_path, raw: "", message: "database path is not in a private per-user state directory"}
        end
        set zx_ld_meta to zx_lstat_safe(zx_ld_path)
        if zx_ld_meta is not nothing and zx_stat_private_for_path(zx_ld_path, zx_ld_meta) is no then
            give back {ok: no, missing: no, corrupt: no, invalid_path: yes, legacy: no, db: nothing, path: zx_ld_path, raw: "", message: "database file permissions are not private"}
        end
        set zx_ld_read to zx_read_bounded_regular_file(zx_ld_path, MAX_DB_BYTES)
        set zx_ld_path_used to zx_get(zx_ld_read, "path", zx_ld_path)
        if zx_get(zx_ld_read, "missing", no) is yes then
            give back {ok: no, missing: yes, corrupt: no, invalid_path: no, legacy: no, db: nothing, path: zx_ld_path_used, raw: "", message: "database not found"}
        end
        if zx_ld_read.ok is no then
            set zx_ld_is_invalid to no
            if zx_get(zx_ld_read, "invalid_path", no) is yes then
                set zx_ld_is_invalid to yes
            end
            set zx_ld_msg to zx_text_or(zx_get(zx_ld_read, "message", ""), "cannot read database")
            if text.contains(zx_ld_msg, "cannot be a symlink") or text.contains(zx_ld_msg, "not a regular") or text.contains(zx_ld_msg, "device or virtual") or text.contains(zx_ld_msg, "symlink components") or text.contains(zx_ld_msg, "path is too long") or text.contains(zx_ld_msg, "control characters") then
                set zx_ld_is_invalid to yes
            end
            give back {ok: no, missing: no, corrupt: zx_ld_is_invalid is no, invalid_path: zx_ld_is_invalid, legacy: no, db: nothing, path: zx_ld_path_used, raw: "", message: zx_ld_msg}
        end
        set zx_ld_text to zx_ld_read.text
        if zx_byte_length(zx_ld_text) > MAX_DB_BYTES then
            give back {ok: no, missing: no, corrupt: yes, invalid_path: no, legacy: no, db: nothing, path: zx_ld_path_used, raw: "", message: "database is too large"}
        end
        set zx_ld_parsed to zx_parse_database(zx_ld_text, 0)
        set zx_ld_parsed.path to zx_ld_path_used
        set zx_ld_parsed.raw to zx_ld_text
        set zx_ld_parsed.missing to no
        set zx_ld_parsed.invalid_path to no
        give back zx_ld_parsed
    end
    to zx_write_text_atomic(zx_wa_path, zx_wa_text, zx_wa_token)
        if not is_text(zx_wa_text) then
            give back {ok: no, path: zx_text_or(zx_wa_path, ""), message: "file content must be text"}
        end
        if zx_creation_permissions_ok() is no then
            give back {ok: no, path: zx_text_or(zx_wa_path, ""), message: "unsafe process umask permits group or other writes"}
        end
        set zx_wa_target to zx_resolve_target_path(zx_wa_path)
        if zx_wa_target.ok is no then
            give back {ok: no, path: zx_text_or(zx_wa_path, ""), message: zx_wa_target.message}
        end
        set zx_wa_path to zx_wa_target.path
        if zx_private_state_path_trusted(zx_wa_path) is no then
            give back {ok: no, path: zx_wa_path, message: "path is not in a private per-user state directory"}
        end
        if zx_path_has_symlink_component(zx_wa_path) is yes then
            give back {ok: no, path: zx_wa_path, message: "path cannot contain symlink components"}
        end
        if zx_wa_target.exists is yes then
            if zx_stat_private_for_path(zx_wa_path, zx_wa_target.stat) is no then
                give back {ok: no, path: zx_wa_path, message: "existing file permissions are not private"}
            end
        end
        set zx_wa_token to zx_effective_token(zx_wa_token)
        set zx_wa_temp to zx_wa_path + ".tmp." + zx_wa_token
        if zx_lstat_safe(zx_wa_temp) is not nothing then
            give back {ok: no, path: zx_wa_path, message: "temporary file already exists: " + zx_wa_temp}
        end
        set zx_wa_created to no
        if zx_create_private_file(zx_wa_temp, zx_wa_text) is yes then
            set zx_wa_created to yes
        end
        if zx_wa_created is no then
            give back {ok: no, path: zx_wa_path, message: "cannot create temporary file for " + zx_wa_path}
        end
        set zx_wa_temp_status to zx_regular_file_status(zx_wa_temp)
        if zx_wa_temp_status.ok is no or zx_get(zx_wa_temp_status, "exists", no) is no then
            zx_remove_quiet(zx_wa_temp)
            give back {ok: no, path: zx_wa_path, message: "temporary file is not a regular file"}
        end
        if zx_stat_private_for_path(zx_wa_temp, zx_get(zx_wa_temp_status, "stat", nothing)) is no then
            zx_remove_quiet(zx_wa_temp)
            give back {ok: no, path: zx_wa_path, message: "temporary file permissions are not private"}
        end
        // Re-anchor immediately before rename: reject any parent symlink swap
        // or target replacement introduced while the temp file was staged.
        set zx_wa_recheck to zx_resolve_target_path(zx_wa_path)
        if zx_wa_recheck.ok is no or zx_wa_recheck.path is not zx_wa_path then
            zx_remove_quiet(zx_wa_temp)
            give back {ok: no, path: zx_wa_path, message: "path changed while writing"}
        end
        if zx_path_has_symlink_component(zx_wa_path) is yes then
            zx_remove_quiet(zx_wa_temp)
            give back {ok: no, path: zx_wa_path, message: "path changed while writing"}
        end
        set zx_wa_temp_recheck to zx_regular_file_status(zx_wa_temp)
        if zx_wa_temp_recheck.ok is no or zx_wa_temp_recheck.exists is no then
            zx_remove_quiet(zx_wa_temp)
            give back {ok: no, path: zx_wa_path, message: "temporary file changed while writing"}
        end
        if zx_stat_private_for_path(zx_wa_temp, zx_get(zx_wa_temp_recheck, "stat", nothing)) is no then
            zx_remove_quiet(zx_wa_temp)
            give back {ok: no, path: zx_wa_path, message: "temporary file permissions changed"}
        end
        try
            files.rename(zx_wa_temp, zx_wa_path)
        catch error of Error zx_wa_rename_problem
            zx_remove_quiet(zx_wa_temp)
            give back {ok: no, path: zx_wa_path, message: "cannot replace " + zx_wa_path + ": " + zx_wa_rename_problem.message}
        end
        set zx_wa_final to zx_regular_file_status(zx_wa_path)
        if zx_wa_final.ok is no or zx_wa_final.exists is no then
            give back {ok: no, path: zx_wa_path, message: "written file is not a regular file"}
        end
        if zx_stat_private_for_path(zx_wa_path, zx_get(zx_wa_final, "stat", nothing)) is no then
            give back {ok: no, path: zx_wa_path, message: "written file permissions are not private"}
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
        if zx_get(zx_si_loaded, "key_error", no) is yes then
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
        if zx_integrity_key() is "" then
            give back {ok: no, path: zx_si_path, bytes: 0, checksum: "", backup: "", merged: zx_si_merged, message: "integrity key is unavailable"}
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
        give back {ok: yes, path: zx_si_path, bytes: zx_byte_length(zx_si_text), checksum: zx_db_checksum(zx_si_body), backup: zx_si_backup, wrote_backup: zx_si_wrote_backup, merged: zx_si_merged, message: ""}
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
        if zx_private_state_path_trusted(zx_qu_path) is no then
            give back ""
        end
        set zx_qu_target_info to zx_resolve_target_path(zx_qu_path)
        if zx_qu_target_info.ok is no or zx_qu_target_info.exists is no then
            give back ""
        end
        set zx_qu_path to zx_qu_target_info.path
        if zx_stat_private_for_path(zx_qu_path, zx_qu_target_info.stat) is no then
            give back ""
        end
        if is_text(zx_qu_raw) and zx_qu_raw is not "" then
            set zx_qu_now_read to zx_read_bounded_regular_file(zx_qu_path, MAX_DB_BYTES)
            if zx_qu_now_read.ok is no or zx_qu_now_read.text is not zx_qu_raw then
                give back ""
            end
        end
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
                set zx_qu_bounded to zx_read_bounded_regular_file(zx_qu_path, MAX_DB_BYTES)
                if zx_qu_bounded.ok is no then
                    give back ""
                end
                set zx_qu_copy_text to zx_qu_bounded.text
            end
            try
                if zx_create_private_file(zx_qu_target, zx_qu_copy_text) is no then
                    give back ""
                end
                set zx_qu_meta to zx_lstat_safe(zx_qu_target)
                if zx_qu_meta is nothing or zx_stat_private_for_path(zx_qu_target, zx_qu_meta) is no then
                    zx_remove_quiet(zx_qu_target)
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
    to zx_open_save_locked(zx_osl_db, zx_osl_path, zx_osl_opts, zx_osl_token, zx_osl_now, zx_osl_recheck)
        set zx_osl_lock to zx_acquire_lock(zx_osl_path + LOCK_SUFFIX, zx_osl_token)
        if zx_osl_lock.ok is no then
            give back {ok: no, locked: yes, result: nothing, current: nothing, message: zx_osl_lock.message}
        end
        if zx_osl_recheck is yes then
            set zx_osl_load to zx_load_database(zx_osl_path)
            if zx_osl_load.ok is yes and zx_get(zx_osl_load, "corrupt", yes) is no and zx_get(zx_osl_load, "legacy", yes) is no then
                zx_release_lock(zx_osl_lock)
                give back {ok: yes, locked: no, result: nothing, current: zx_osl_load.db, message: ""}
            end
        end
        set zx_osl_result to zx_save_database_inner(zx_osl_db, zx_osl_path, zx_osl_opts, zx_osl_lock.token, zx_osl_now)
        zx_release_lock(zx_osl_lock)
        give back {ok: zx_osl_result.ok, locked: no, result: zx_osl_result, current: nothing, message: zx_osl_result.message}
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
        if zx_get(zx_op_loaded, "key_error", no) is yes then
            // Key loss/unavailability must never quarantine valid keyed data.
            give back {ok: no, missing: no, corrupt: no, recovered: no, legacy: no, migrated: no, db: nothing, path: zx_op_path, quarantine: "", backup: "", source: "key", message: zx_op_loaded.message, saved: nothing, key_error: yes}
        end
        if zx_op_loaded.ok is yes then
            if zx_op_loaded.legacy is yes and zx_get(zx_op_opts, "migrate", yes) is not no then
                set zx_op_locked to zx_open_save_locked(zx_op_loaded.db, zx_op_path, {merge: no, backup: yes, token: zx_op_token, now: zx_op_now}, zx_op_token, zx_op_now, yes)
                if zx_op_locked.ok is no then
                    set zx_op_saved to zx_get(zx_op_locked, "result", nothing)
                    set zx_op_backup to ""
                    if is_record(zx_op_saved) then
                        set zx_op_backup to zx_get(zx_op_saved, "backup", "")
                    end
                    give back {ok: no, missing: no, corrupt: no, recovered: no, legacy: yes, migrated: no, db: zx_op_loaded.db, path: zx_op_path, quarantine: "", backup: zx_op_backup, source: "legacy", message: "cannot migrate legacy database: " + zx_op_locked.message, saved: zx_op_saved}
                end
                if zx_op_locked.current is not nothing then
                    give back {ok: yes, missing: no, corrupt: no, recovered: no, legacy: no, migrated: no, db: zx_op_locked.current, path: zx_op_path, quarantine: "", backup: "", source: "database", message: "", saved: nothing}
                end
                set zx_op_saved to zx_op_locked.result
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
            set zx_op_locked to zx_open_save_locked(zx_op_backup_loaded.db, zx_op_path, {merge: no, backup: no, token: zx_op_token, now: zx_op_now}, zx_op_token, zx_op_now, yes)
            set zx_op_saved to zx_get(zx_op_locked, "result", nothing)
            if zx_op_locked.ok is no then
                give back {ok: no, missing: no, corrupt: yes, recovered: no, legacy: zx_op_backup_loaded.legacy, migrated: no, db: zx_op_backup_loaded.db, path: zx_op_path, quarantine: zx_op_quarantine, backup: zx_op_backup_path, source: "backup", message: "cannot restore database backup: " + zx_op_locked.message, saved: zx_op_saved}
            end
            if zx_op_locked.current is not nothing then
                give back {ok: yes, missing: no, corrupt: yes, recovered: yes, legacy: no, migrated: no, db: zx_op_locked.current, path: zx_op_path, quarantine: zx_op_quarantine, backup: zx_op_backup_path, source: "database", message: "concurrent valid database retained after: " + zx_op_loaded.message, saved: nothing}
            end
            give back {ok: yes, missing: no, corrupt: yes, recovered: yes, legacy: zx_op_backup_loaded.legacy, migrated: no, db: zx_op_backup_loaded.db, path: zx_op_path, quarantine: zx_op_quarantine, backup: zx_op_backup_path, source: "backup", message: "restored database backup after: " + zx_op_loaded.message, saved: zx_op_saved}
        end
        // Unverified or unparseable payloads are quarantined, never salvaged.
        set zx_op_empty to zx_empty_db(zx_op_now)
        set zx_op_locked to zx_open_save_locked(zx_op_empty, zx_op_path, {merge: no, backup: no, token: zx_op_token, now: zx_op_now}, zx_op_token, zx_op_now, yes)
        set zx_op_saved to zx_get(zx_op_locked, "result", nothing)
        if zx_op_locked.ok is no then
            give back {ok: no, missing: no, corrupt: yes, recovered: no, legacy: no, migrated: no, db: zx_op_empty, path: zx_op_path, quarantine: zx_op_quarantine, backup: "", source: "empty", message: "cannot rebuild database: " + zx_op_locked.message, saved: zx_op_saved}
        end
        if zx_op_locked.current is not nothing then
            give back {ok: yes, missing: no, corrupt: yes, recovered: yes, legacy: no, migrated: no, db: zx_op_locked.current, path: zx_op_path, quarantine: zx_op_quarantine, backup: "", source: "database", message: "concurrent valid database retained after: " + zx_op_loaded.message, saved: nothing}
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
        set zx_xd_limit to zx_int_in_range(zx_get(zx_xd_opts, "max_bytes", MAX_EXPORT_BYTES), 1, MAX_EXPORT_BYTES)
        if zx_xd_limit is nothing then
            set zx_xd_limit to MAX_EXPORT_BYTES
        end
        set zx_xd_db_norm to zx_normalize_db(zx_xd_db, 0)
        set zx_xd_lines to []
        set zx_xd_total to 0
        for each zx_xd_entry in zx_xd_db_norm.entries
            set zx_xd_line to zx_legacy_escape_path(zx_xd_entry.path) + LEGACY_SEPARATOR + to_text(zx_xd_entry.rank) + LEGACY_SEPARATOR + to_text(zx_xd_entry.last_accessed)
            set zx_xd_added to zx_byte_length(zx_xd_line)
            if length(zx_xd_lines) > 0 then
                set zx_xd_added to zx_xd_added + 1
            end
            if zx_xd_total + zx_xd_added > zx_xd_limit then
                give back {ok: no, path: zx_xd_file, bytes: 0, message: "export is too large"}
            end
            set zx_xd_total to zx_xd_total + zx_xd_added
            set zx_xd_lines to push(zx_xd_lines, zx_xd_line)
        end
        set zx_xd_text to text.join(zx_xd_lines, "\n")
        if zx_byte_length(zx_xd_text) > zx_xd_limit then
            give back {ok: no, path: zx_xd_file, bytes: 0, message: "export is too large"}
        end
        set zx_xd_write to zx_write_text_atomic(zx_xd_file, zx_xd_text, zx_xd_token)
        if zx_xd_write.ok is no then
            give back {ok: no, path: zx_xd_write.path, bytes: 0, message: zx_xd_write.message}
        end
        give back {ok: yes, path: zx_xd_write.path, bytes: zx_byte_length(zx_xd_text), message: ""}
    end

    // ---- Interactive picker ----------------------------------------------
    to zx_picker_copy_cost(zx_pcc_entry)
        if not is_record(zx_pcc_entry) then
            give back 2
        end
        set zx_pcc_path to zx_get(zx_pcc_entry, "path", nothing)
        if not is_text(zx_pcc_path) or zx_pcc_path is "" then
            give back 2
        end
        set zx_pcc_bytes to zx_byte_length(zx_pcc_path)
        if zx_pcc_bytes > MAX_PATH_LENGTH then
            give back 2
        end
        // Charge validation/normalization plus the copied record fields.
        give back 1 + zx_pcc_bytes * 2
    end
    to zx_picker_matches_cost(zx_pmc_entry, zx_pmc_query_bytes, zx_pmc_words)
        if not is_record(zx_pmc_entry) then
            give back 2
        end
        set zx_pmc_path to zx_get(zx_pmc_entry, "path", nothing)
        if not is_text(zx_pmc_path) or zx_pmc_path is "" then
            give back 2
        end
        set zx_pmc_bytes to zx_byte_length(zx_pmc_path)
        if zx_pmc_bytes > MAX_PATH_LENGTH then
            give back 2
        end
        set zx_pmc_wc to 0
        if is_list(zx_pmc_words) then
            set zx_pmc_wc to length(zx_pmc_words)
        end
        set zx_pmc_qb to 0
        if is_number(zx_pmc_query_bytes) then
            if zx_pmc_query_bytes > 0 then
                set zx_pmc_qb to floor(zx_pmc_query_bytes)
            end
        end
        // Lowercasing scans the full path once, and each query word scans it
        // again; query bytes are charged per word by contains matching.
        give back 1 + zx_pmc_bytes * (1 + zx_pmc_wc) + zx_pmc_qb * zx_pmc_wc
    end
    to zx_picker_sort_cost(zx_psc_entries)
        set zx_psc_count to length(zx_psc_entries)
        if zx_psc_count <= 1 then
            if zx_psc_count is 1 then
                set zx_psc_only to zx_psc_entries[0]
                set zx_psc_only_path to zx_get(zx_psc_only, "path", "")
                if is_text(zx_psc_only_path) then
                    give back 8 + zx_byte_length(zx_psc_only_path)
                end
                give back 8
            end
            give back 0
        end
        set zx_psc_factor to 0
        set zx_psc_n to zx_psc_count
        while zx_psc_n > 1
            set zx_psc_n to floor((zx_psc_n + 1) / 2)
            set zx_psc_factor to zx_psc_factor + 1
        end
        if zx_psc_factor < 1 then
            set zx_psc_factor to 1
        end
        set zx_psc_base to 0
        for each zx_psc_entry in zx_psc_entries
            set zx_psc_bytes to 0
            if is_record(zx_psc_entry) then
                set zx_psc_path to zx_get(zx_psc_entry, "path", "")
                if is_text(zx_psc_path) then
                    set zx_psc_bytes to zx_byte_length(zx_psc_path)
                    if zx_psc_bytes > MAX_PATH_LENGTH then
                        set zx_psc_bytes to MAX_PATH_LENGTH
                    end
                end
            end
            set zx_psc_base to zx_psc_base + 8 + zx_psc_bytes
        end
        give back zx_psc_base * zx_psc_factor
    end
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
        // Programmatic callers must not bypass normalized path invariants.
        set zx_pce_norm to zx_normalize_path(zx_pce_path, {})
        if zx_pce_norm is "" or zx_pce_norm is not zx_pce_path then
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
        // Read-only lists are shared; picker operations replace list fields
        // rather than mutating them, so per-key state clones stay O(1).
        set zx_pcs_entries to zx_list_or(zx_get(zx_pcs_src, "entries", []))
        set zx_pcs_filtered to zx_list_or(zx_get(zx_pcs_src, "filtered", []))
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
        set zx_pcs_work to zx_int_in_range(zx_get(zx_pcs_src, "work_remaining", MAX_PICKER_WORK_STEPS), 0, MAX_PICKER_WORK_STEPS)
        if zx_pcs_work is nothing then
            set zx_pcs_work to MAX_PICKER_WORK_STEPS
        end
        give back {entries: zx_pcs_entries, filtered: zx_pcs_filtered, query: zx_pcs_query, cursor: zx_pcs_cursor, now: zx_pcs_now, selected: zx_pcs_selected, done: zx_get(zx_pcs_src, "done", no) is yes, cancelled: zx_get(zx_pcs_src, "cancelled", no) is yes, message: zx_text_or(zx_get(zx_pcs_src, "message", ""), ""), work_remaining: zx_pcs_work}
    end
    to zx_picker_budget_exceeded(zx_pbe_state)
        set zx_pbe_state.filtered to []
        set zx_pbe_state.cursor to 0
        set zx_pbe_state.selected to nothing
        set zx_pbe_state.work_remaining to 0
        set zx_pbe_state.message to "picker work budget exceeded"
        give back zx_pbe_state
    end
    to zx_picker_entry_within_cap(zx_pewc_seen)
        if not is_number(zx_pewc_seen) or zx_pewc_seen < 0 then
            give back no
        end
        give back zx_pewc_seen < MAX_ENTRIES
    end
    to zx_picker_refilter(zx_pr_state)
        set zx_pr_state to zx_picker_clone_state(zx_pr_state)
        if zx_query_is_invalid(zx_pr_state.query) is yes then
            set zx_pr_state.filtered to []
            set zx_pr_state.cursor to 0
            set zx_pr_state.selected to nothing
            set zx_pr_state.message to "picker query is invalid"
            give back zx_pr_state
        end
        set zx_pr_budget to zx_pr_state.work_remaining
        if zx_pr_budget <= 0 then
            give back zx_picker_budget_exceeded(zx_pr_state)
        end
        set zx_pr_query_cost to 4 + zx_byte_length(zx_pr_state.query)
        if zx_pr_query_cost > zx_pr_budget then
            give back zx_picker_budget_exceeded(zx_pr_state)
        end
        set zx_pr_budget to zx_pr_budget - zx_pr_query_cost
        set zx_pr_words to zx_query_words(zx_pr_state.query)
        set zx_pr_matched to []
        set zx_pr_seen to 0
        for each zx_pr_entry in zx_pr_state.entries
            if zx_picker_entry_within_cap(zx_pr_seen) is no or zx_pr_budget <= 0 then
                give back zx_picker_budget_exceeded(zx_pr_state)
            end
            set zx_pr_entry_cost to zx_picker_matches_cost(zx_pr_entry, zx_byte_length(zx_pr_state.query), zx_pr_words)
            if zx_pr_entry_cost > zx_pr_budget then
                give back zx_picker_budget_exceeded(zx_pr_state)
            end
            set zx_pr_budget to zx_pr_budget - zx_pr_entry_cost
            set zx_pr_seen to zx_pr_seen + 1
            if is_record(zx_pr_entry) then
                set zx_pr_path to zx_get(zx_pr_entry, "path", nothing)
                if is_text(zx_pr_path) and zx_matches_path(zx_pr_path, zx_pr_words) then
                    set zx_pr_matched to push(zx_pr_matched, zx_pr_entry)
                end
            end
        end
        set zx_pr_sort_cost to zx_picker_sort_cost(zx_pr_matched)
        if zx_pr_sort_cost > zx_pr_budget then
            give back zx_picker_budget_exceeded(zx_pr_state)
        end
        set zx_pr_budget to zx_pr_budget - zx_pr_sort_cost
        set zx_pr_sorted to zx_sort_entries(zx_pr_matched, zx_pr_state.now)
        set zx_pr_filtered to []
        for each zx_pr_entry in zx_pr_sorted
            set zx_pr_copy_cost to zx_picker_copy_cost(zx_pr_entry)
            if zx_pr_copy_cost > zx_pr_budget then
                give back zx_picker_budget_exceeded(zx_pr_state)
            end
            set zx_pr_budget to zx_pr_budget - zx_pr_copy_cost
            set zx_pr_copy to zx_picker_copy_entry(zx_pr_entry)
            if zx_pr_copy is not nothing then
                set zx_pr_filtered to push(zx_pr_filtered, zx_pr_copy)
            end
        end
        set zx_pr_state.filtered to zx_pr_filtered
        set zx_pr_state.cursor to 0
        set zx_pr_state.work_remaining to zx_pr_budget
        if length(zx_pr_filtered) is 0 then
            set zx_pr_state.selected to nothing
        end
        give back zx_pr_state
    end
    to zx_picker_new(zx_pn_entries, zx_pn_query, zx_pn_now)
        set zx_pn_now_i to zx_int_in_range(zx_pn_now, 0, MAX_SAFE_INTEGER)
        if zx_pn_now_i is nothing then
            set zx_pn_now_i to 0
        end
        set zx_pn_query_clean to zx_text_or(zx_pn_query, "")
        set zx_pn_message to ""
        if zx_byte_length(zx_pn_query_clean) > MAX_PICKER_QUERY_LENGTH then
            set zx_pn_query_clean to ""
            set zx_pn_message to "picker query is too long"
        end
        if zx_contains_control_char(zx_pn_query_clean) then
            set zx_pn_query_clean to ""
            set zx_pn_message to "picker query contains control characters"
        end
        set zx_pn_work to MAX_PICKER_WORK_STEPS
        set zx_pn_clean_entries to []
        set zx_pn_seen to 0
        for each zx_pn_entry in zx_list_or(zx_pn_entries)
            if zx_picker_entry_within_cap(zx_pn_seen) is no then
                break
            end
            set zx_pn_copy_cost to zx_picker_copy_cost(zx_pn_entry)
            if zx_pn_copy_cost > zx_pn_work then
                set zx_pn_exhausted to {entries: zx_pn_clean_entries, filtered: [], query: zx_pn_query_clean, cursor: 0, now: zx_pn_now_i, selected: nothing, done: no, cancelled: no, message: "picker work budget exceeded", work_remaining: 0}
                give back zx_pn_exhausted
            end
            set zx_pn_work to zx_pn_work - zx_pn_copy_cost
            set zx_pn_seen to zx_pn_seen + 1
            set zx_pn_copy to zx_picker_copy_entry(zx_pn_entry)
            if zx_pn_copy is not nothing then
                set zx_pn_clean_entries to push(zx_pn_clean_entries, zx_pn_copy)
            end
        end
        set zx_pn_state to {entries: zx_pn_clean_entries, filtered: [], query: zx_pn_query_clean, cursor: 0, now: zx_pn_now_i, selected: nothing, done: no, cancelled: no, message: zx_pn_message, work_remaining: zx_pn_work}
        set zx_pn_state to zx_picker_refilter(zx_pn_state)
        if zx_pn_state.message is "" then
            set zx_pn_state.message to zx_pn_message
        end
        give back zx_pn_state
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
    to zx_picker_apply(zx_pa_state, zx_pa_key)
        set zx_pa_state to zx_picker_clone_state(zx_pa_state)
        if zx_pa_state.done is yes or zx_pa_state.cancelled is yes then
            give back zx_pa_state
        end
        if zx_pa_state.work_remaining <= 0 then
            set zx_pa_state.message to "picker work budget exceeded"
            give back zx_pa_state
        end
        if not is_text(zx_pa_key) then
            set zx_pa_state.message to "invalid picker input"
            give back zx_pa_state
        end
        if zx_byte_length(zx_pa_key) > MAX_PICKER_KEY_LENGTH then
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
                // Normalize raw line endings to the textual enter key without
                // recursing into this module function (module functions cannot
                // call themselves or forward-defined functions).
                set zx_pa_key to "enter"
            else
                set zx_pa_state.message to "unsupported control key"
                give back zx_pa_state
            end
        end
        set zx_pa_trimmed to text.trim(zx_pa_key)
        set zx_pa_name to text.lowercase(zx_pa_trimmed)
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
        if zx_pa_trimmed is "esc" or zx_pa_name is "esc" or zx_pa_name is "escape" or zx_pa_name is "ctrl-c" or zx_pa_name is "abort" or zx_pa_name is "cancel" then
            set zx_pa_state.cancelled to yes
            set zx_pa_state.message to "selection cancelled"
            give back zx_pa_state
        end
        // Named navigation keys are case-insensitive; single-letter nav keys
        // are lowercase only so uppercase J/K/G can be typed into the query.
        if zx_pa_trimmed is "j" or zx_pa_name is "down" or zx_pa_name is "ctrl-n" then
            if zx_pa_state.cursor + 1 < length(zx_pa_state.filtered) then
                set zx_pa_state.cursor to zx_pa_state.cursor + 1
            end
            set zx_pa_state.message to ""
            give back zx_pa_state
        end
        if zx_pa_trimmed is "k" or zx_pa_name is "up" or zx_pa_name is "ctrl-p" then
            if zx_pa_state.cursor > 0 then
                set zx_pa_state.cursor to zx_pa_state.cursor - 1
            end
            set zx_pa_state.message to ""
            give back zx_pa_state
        end
        if zx_pa_trimmed is "g" or zx_pa_name is "home" then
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
        if zx_byte_length(zx_pa_state.query) + zx_byte_length(zx_pa_key) > MAX_PICKER_QUERY_LENGTH then
            set zx_pa_state.message to "picker query is too long"
            give back zx_pa_state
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
        set zx_pk_count to 0
        for each zx_pk_key in zx_pk_keys
            if zx_pk_count >= MAX_PICKER_KEYS then
                set zx_pk_out.message to "too many picker keys"
                break
            end
            if zx_get(zx_pk_out, "work_remaining", MAX_PICKER_WORK_STEPS) <= 0 then
                break
            end
            if zx_pk_out.done is no and zx_pk_out.cancelled is no then
                set zx_pk_out to zx_picker_apply(zx_pk_out, zx_pk_key)
            end
            set zx_pk_count to zx_pk_count + 1
        end
        give back zx_pk_out
    end
    to zx_interactive_select(zx_is_db, zx_is_query, zx_is_keys, zx_is_now, zx_is_options)
        set zx_is_opts to zx_record_or(zx_is_options)
        set zx_is_patterns to zx_list_or(zx_get(zx_is_opts, "exclusions", []))
        set zx_is_budget to zx_work_budget_new(MAX_EXCLUSION_BUDGET_STEPS, MAX_EXCLUSION_BUDGET_BYTES)
        set zx_is_prep_res to zx_prepare_exclusions_budget(zx_is_patterns, zx_is_budget)
        set zx_is_budget to zx_is_prep_res.budget
        set zx_is_prepared to zx_is_prep_res.prepared
        set zx_is_raw_entries to zx_list_or(zx_get(zx_is_db, "entries", []))
        set zx_is_raw_count to length(zx_is_raw_entries)
        if zx_is_raw_count > MAX_ENTRIES then
            set zx_is_raw_count to MAX_ENTRIES
        end
        if length(zx_is_prepared) > 0 and zx_is_raw_count * length(zx_is_prepared) > MAX_EXCLUSION_PAIRS then
            set zx_is_entries to []
            set zx_is_state to zx_picker_new([], zx_is_query, zx_is_now)
            set zx_is_state.message to "exclusion work budget exceeded"
            give back {ok: no, selected: nothing, cancelled: no, query: zx_is_state.query, matches: [], state: zx_is_state, message: zx_is_state.message}
        end
        set zx_is_entries to []
        if is_record(zx_is_db) then
            set zx_is_count to 0
            for each zx_is_raw in zx_is_raw_entries
                if zx_is_count >= MAX_ENTRIES or zx_get(zx_is_budget, "exhausted", no) is yes then
                    break
                end
                set zx_is_entry to zx_normalize_entry(zx_is_raw)
                if zx_is_entry is not nothing then
                    set zx_is_count to zx_is_count + 1
                    set zx_is_ex_res to zx_excluded_prepared_budget(zx_is_entry.path, zx_is_prepared, zx_is_budget)
                    set zx_is_budget to zx_is_ex_res.budget
                    if zx_is_ex_res.excluded is no then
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
        if zx_byte_length(zx_lls_line) > MAX_PICKER_KEY_LENGTH then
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
        if zx_byte_length(zx_lls_out.query) + zx_byte_length(zx_lls_line) > MAX_PICKER_QUERY_LENGTH then
            set zx_lls_out.message to "picker query is too long"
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
            console.error(zx_sanitize_message(zx_lm_marker + to_text(zx_lm_i + 1) + " " + zx_lm_entry.path))
            set zx_lm_i to zx_lm_i + 1
        end
        set zx_lm_inputs to 0
        set zx_lm_bytes to 0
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
            if zx_lm_eof is no then
                set zx_lm_bytes to zx_lm_bytes + zx_byte_length(zx_lm_line) + 1
                if zx_lm_bytes > MAX_LINE_MODE_BYTES then
                    set zx_lm_state.cancelled to yes
                    set zx_lm_state.message to "picker input is too large"
                    break
                end
            end
            set zx_lm_state to zx_picker_line_step(zx_lm_state, zx_lm_line, zx_lm_eof)
            set zx_lm_inputs to zx_lm_inputs + 1
            if zx_lm_state.done is no and zx_lm_state.cancelled is no then
                console.error(zx_sanitize_message("query: " + zx_lm_state.query + " (" + to_text(length(zx_lm_state.filtered)) + " matches)"))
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
        if zx_byte_length(zx_hc_value) is 0 or zx_byte_length(zx_hc_value) > 256 then
            give back ""
        end
        if text.starts_with(zx_hc_value, "-") then
            give back ""
        end
        if zx_text_has_control(zx_hc_value) then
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
                    if zx_byte_length(zx_he_pattern) <= MAX_EXCLUDE_PATTERN and zx_text_has_control(zx_he_pattern) is no then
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
        set zx_ht_lines to [APP_NAME + " " + APP_VERSION + " - frecency-ranked directory jumper", "", "Usage:", "  rb run src/app-zoxide.rb [options] add [DIRECTORY]", "  rb run src/app-zoxide.rb [options] query [KEYWORDS...]", "  rb run src/app-zoxide.rb [options] zi [KEYWORDS...]", "  rb run src/app-zoxide.rb [options] remove [DIRECTORY]", "  rb run src/app-zoxide.rb [options] init [bash|zsh|fish]", "  rb run src/app-zoxide.rb [options] import FILE", "  rb run src/app-zoxide.rb [options] export FILE", "  rb run src/app-zoxide.rb [options] list [KEYWORDS...]", "  rb run src/app-zoxide.rb [options] doctor", "", "Options:", "  --db FILE            database path (default ~/.zoxide.db or per-user runtime fallback)", "  --now SECONDS        injected clock for deterministic runs", "  --exclude PATTERN    exclude a path glob or regular expression (repeatable)", "  --exclude-file FILE  read exclusion patterns from FILE", "  --score N            rank increment for add (default 1)", "  --keys LIST          comma or space separated picker keys for zi", "  --pick N             select the Nth filtered match non-interactively", "  --list, -l           list every matching path instead of only the best", "  --json               print machine-readable JSON", "  --no-merge           replace the database instead of merging on save", "  --rebuild            rewrite a normalized database during doctor", "  --shell NAME         shell for init/hook (bash, zsh, fish)", "  --command NAME       executable used in generated shell hooks (default zoxide)", "  --help, -h           show this help", "  --version, -V        show the version", "", "Commands default to query when omitted. z and zi are accepted aliases.", "The database is authenticated with keyed HMAC-SHA-256 and written through a unique temporary file", "plus atomic rename. Legacy path|rank|timestamp databases are backed up and migrated;", "corrupt databases are quarantined and rebuilt from verified backups only."]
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
            else if zx_byte_length(zx_le_inline) > MAX_EXCLUDE_PATTERN then
                set zx_le_errors to push(zx_le_errors, "exclusion pattern is too long")
            else if text.contains(zx_le_inline, NUL_BYTE) then
                set zx_le_errors to push(zx_le_errors, "exclusion pattern contains NUL")
            else if zx_text_has_control(zx_le_inline) then
                set zx_le_errors to push(zx_le_errors, "exclusion pattern contains control characters")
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
                            if zx_byte_length(zx_le_line) > MAX_EXCLUDE_PATTERN then
                                set zx_le_errors to push(zx_le_errors, "exclusion pattern in file is too long")
                                break
                            end
                            if zx_text_has_control(zx_le_line) then
                                set zx_le_errors to push(zx_le_errors, "exclusion pattern in file contains control characters")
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
                set zx_rc_paths to push(zx_rc_paths, zx_format_path_record(zx_rc_match.path))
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
                    set zx_rc_paths to push(zx_rc_paths, zx_format_path_record(zx_rc_match.path))
                end
                give back {ok: yes, output: text.join(zx_rc_paths, "\n"), exit_code: 0, message: zx_rc_opened.message}
            end
            if length(zx_rc_matches) is 0 then
                give back {ok: no, output: "", exit_code: 1, message: "no directory matches '" + zx_sanitize_output(text.trim(zx_rc_query)) + "'"}
            end
            if zx_get(zx_rc_o, "json", no) is yes then
                give back {ok: yes, output: json.stringify(zx_json_entries([zx_rc_matches[0]])), exit_code: 0, message: zx_rc_opened.message}
            end
            give back {ok: yes, output: zx_format_path_record(zx_rc_matches[0].path), exit_code: 0, message: zx_rc_opened.message}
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
                    give back {ok: no, output: "", exit_code: 1, message: "no directory matches '" + zx_sanitize_output(text.trim(zx_rc_query)) + "'"}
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
            give back {ok: yes, output: zx_format_path_record(zx_rc_selected.selected), exit_code: 0, message: zx_rc_opened.message}
        end
        give back {ok: no, output: "", exit_code: 2, message: "unknown command: " + zx_rc_command}
    end
    to zx_main(zx_mn_argv)
        set zx_mn_options to zx_parse_args(zx_mn_argv)
        set zx_mn_result to zx_run_cli(zx_mn_options)
        set zx_mn_raw_output to zx_get(zx_mn_result, "output", "")
        set zx_mn_output_lines to []
        for each zx_mn_line in text.split(zx_mn_raw_output, bytes.text([10]))
            set zx_mn_output_lines to push(zx_mn_output_lines, zx_sanitize_output(zx_mn_line))
        end
        set zx_mn_output to text.join(zx_mn_output_lines, bytes.text([10]))
        set zx_mn_message to zx_sanitize_message(zx_get(zx_mn_result, "message", ""))
        set zx_mn_result.output to zx_mn_output
        set zx_mn_result.message to zx_mn_message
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
    to zx_exit_status(zx_es_result)
        if is_record(zx_es_result) is no then
            give back 1
        end
        if zx_get(zx_es_result, "ok", no) is yes then
            give back 0
        end
        set zx_es_raw to zx_get(zx_es_result, "exit_code", 1)
        if is_number(zx_es_raw) is no then
            give back 1
        end
        set zx_es_code to nothing
        try
            set zx_es_code to floor(zx_es_raw)
        catch zx_es_problem
            give back 1
        end
        if zx_es_code is not zx_es_raw or zx_es_code < 1 or zx_es_code > 255 then
            give back 1
        end
        give back zx_es_code
    end

    to zx_entrypoint_argv(zx_ep_argv)
        set zx_ep_result to zx_main(zx_ep_argv)
        give back {result: zx_ep_result, exit_code: zx_exit_status(zx_ep_result)}
    end

    // ---- Friendly public wrappers ----------------------------------------
    to entrypoint(zx_p1)
        give back zx_entrypoint_argv(zx_p1)
    end
    to exit_status(zx_p1)
        give back zx_exit_status(zx_p1)
    end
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
