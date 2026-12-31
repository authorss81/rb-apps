// app-yq: command-line shell and reusable library API.
//
// The CLI accepts jq-style expressions over YAML, JSON and XML documents,
// supports multi-document streams, and can rewrite files in place through a
// same-directory temporary file followed by an atomic rename. The temporary
// file is seeded by copying the original file so the original permissions are
// preserved even though Redblue exposes no chmod API.
import yq_engine
import yq_yaml
import yq_xml
import jq_core

module YqCli
    constant YC_APP_NAME to "app-yq"
    constant YC_APP_VERSION to "0.1.0"
    constant YC_MAX_INPUT_CHARS to 16777216
    constant YC_MAX_INPUT_BYTES to 16777216
    constant YC_MAX_TOTAL_INPUT_CHARS to 33554432
    constant YC_MAX_TOTAL_INPUT_BYTES to 33554432
    constant YC_MAX_INPUT_FILES to 256
    constant YC_MAX_DOCUMENTS to 10000
    constant YC_MAX_VALUES to 100000
    constant YC_MAX_OUTPUT_BYTES to 33554432
    constant YC_MAX_TOTAL_OUTPUT_BYTES to 33554432
    constant YC_MAX_TOTAL_VALUES to 100000

    to yc_empty_result()
        give back {ok: yes, output: "", has_output: no, values: [], docs: [], errors: [], status: 0, exit_status: 0, expression: "", mutated: no, inplace: no, files: [], options: {}, message: ""}
    end

    to yc_default_options()
        give back {inplace: no, output_format: "", input_format: "", backup: no, backup_suffix: ".bak", merge: no, overwrite: no, exit_status: no, slurp: no, null_input: no, raw_output: no, compact: no, no_doc_separators: no, strict: yes, atomic: yes, help: no, version: no, expression: "", files: [], positionals: [], errors: [], indent: 2, max_input_chars: YC_MAX_INPUT_CHARS, max_input_bytes: YC_MAX_INPUT_BYTES, max_total_input_chars: YC_MAX_TOTAL_INPUT_CHARS, max_total_input_bytes: YC_MAX_TOTAL_INPUT_BYTES, max_input_files: YC_MAX_INPUT_FILES, max_documents: YC_MAX_DOCUMENTS, max_output_bytes: YC_MAX_OUTPUT_BYTES, max_total_output_bytes: YC_MAX_TOTAL_OUTPUT_BYTES, max_total_values: YC_MAX_TOTAL_VALUES}
    end

    to yc_write_safety_status()
        // Honest capability report for in-place writes. Redblue exposes no
        // fsync/fdatasync, chmod, lstat mode/uid/gid metadata, ACL/xattr or
        // SELinux label access, or descriptor-relative filesystem calls, so
        // durability depends on OS writeback, replacement publishes a fresh
        // inode whose ownership/ACLs/xattrs/labels cannot be preserved, and
        // the final check-to-syscall window remains. Mode preservation relies
        // only on files.copy from the pinned verified source into the
        // exclusive temp file and must not be mistaken for full metadata
        // preservation.
        give back {ok: yes, atomic_temp_rename: yes, unique_exclusive_temp: yes, symlink_and_nonregular_rejected: yes, stale_content_revalidation: yes, backup_transactional_rollback: yes, mode_seeded_by_copy: yes, fsync_available: no, chmod_available: no, mode_metadata_available: no, ownership_metadata_available: no, ownership_preserved: no, acl_preservation_available: no, xattr_preservation_available: no, selinux_label_preservation_available: no, metadata_fail_closed_available: no, durable_to_power_loss: no, residual_toctou_window: yes, core_blockers: ["no fsync/fdatasync", "no chmod or lstat mode/uid metadata", "no descriptor-relative openat/renameat/unlinkat"], metadata_blockers: ["no lstat/chown/fchown uid and gid metadata", "no xattr, ACL, or SELinux label read/write APIs", "no fail-closed ownership/metadata preservation check before rename"], message: ""}
    end

    to yc_safe_limit(ysl_value, ysl_max)
        if not is_number(ysl_value) then
            give back ysl_max
        end
        try
            if ysl_value is not ysl_value then
                give back ysl_max
            end
            if ysl_value < 1 then
                give back ysl_max
            end
            if ysl_value > ysl_max then
                give back ysl_max
            end
            set ysl_int to math.floor(ysl_value)
            if ysl_int is not ysl_value then
                give back ysl_max
            end
            give back ysl_int
        catch error
            give back ysl_max
        end
    end

    to yc_norm_format(yf_value)
        import yq_engine
        give back yq_engine.ye_normalize_format(yf_value)
    end

    to yc_set_indent(si_options, si_value, si_source)
        import yq_cli
        if not is_text(si_value) or si_value is "" or length(si_value) > 2 then
            set si_options.errors to push(si_options.errors, "invalid indent value '" + to_text(si_value) + "'")
            give back si_options
        end
        set si_i to 0
        while si_i < length(si_value)
            if text.contains("0123456789", text.slice(si_value, si_i, 1)) is no then
                set si_options.errors to push(si_options.errors, "invalid indent value '" + si_value + "'")
                give back si_options
            end
            set si_i to si_i + 1
        end
        set si_num to nothing
        try
            set si_num to to_number(si_value)
        catch error
            set si_num to nothing
        end
        if not is_number(si_num) or si_num < 0 or si_num > 64 then
            set si_options.errors to push(si_options.errors, "indent must be between 0 and 64")
            give back si_options
        end
        set si_options.indent to math.floor(si_num)
        give back si_options
    end

    to yc_backup_suffix_error(bse_suffix)
        import yq_yaml
        if not is_text(bse_suffix) or bse_suffix is "" then
            give back "backup suffix must be a non-empty string"
        end
        if length(bse_suffix) > 128 then
            give back "backup suffix is too long"
        end
        if text.starts_with(bse_suffix, ".yq.tmp") or bse_suffix is "." or bse_suffix is ".." then
            give back "backup suffix collides with temporary file names"
        end
        if text.contains(bse_suffix, "/") or text.contains(bse_suffix, "\\") then
            give back "backup suffix must not contain path separators"
        end
        set bse_bytes to nothing
        try
            set bse_bytes to bytes.from_text(bse_suffix)
        catch error
            give back "backup suffix is not valid text"
        end
        if is_list(bse_bytes) then
            for each bse_byte in bse_bytes
                if bse_byte < 32 or bse_byte is 127 then
                    give back "backup suffix must not contain control characters"
                end
            end
        end
        set bse_unicode_error to yq_yaml.yy_text_validation_error(bse_suffix, no)
        if bse_unicode_error is not "" then
            give back "backup suffix must not contain control characters or Unicode format/noncharacter characters"
        end
        give back ""
    end

    to yc_input_limit_message(ilm_text, ilm_source, ilm_options)
        import yq_cli
        import yq_engine
        import jq_core
        set ilm_utf8 to jq_core.jq_utf8_error(ilm_text, "input")
        if ilm_utf8 is not "" then
            set ilm_utf8_prefix to "input '" + ilm_source + "'"
            if ilm_source is "<stdin>" then
                set ilm_utf8_prefix to "standard input"
            end
            give back ilm_utf8_prefix + " is not valid UTF-8"
        end
        set ilm_max_chars to YC_MAX_INPUT_CHARS
        set ilm_max_bytes to YC_MAX_INPUT_BYTES
        if is_record(ilm_options) then
            if yq_engine.ye_has_key(ilm_options, "max_input_chars") then
                set ilm_max_chars to yq_cli.yc_safe_limit(ilm_options.max_input_chars, YC_MAX_INPUT_CHARS)
            end
            if yq_engine.ye_has_key(ilm_options, "max_input_bytes") then
                set ilm_max_bytes to yq_cli.yc_safe_limit(ilm_options.max_input_bytes, YC_MAX_INPUT_BYTES)
            end
        end
        set ilm_prefix to "input '" + ilm_source + "'"
        if ilm_source is "<stdin>" then
            set ilm_prefix to "standard input"
        end
        if length(ilm_text) > ilm_max_chars then
            give back ilm_prefix + " is larger than " + to_text(ilm_max_chars) + " characters"
        end
        set ilm_bytes to jq_core.jq_utf8_byte_length(ilm_text)
        if ilm_bytes < 0 then
            give back ilm_prefix + " is not valid UTF-8"
        end
        if ilm_bytes > ilm_max_bytes then
            give back ilm_prefix + " is larger than " + to_text(ilm_max_bytes) + " bytes"
        end
        give back ""
    end

    to yc_read_file_bounded(rfb_path, rfb_options)
        import yq_cli
        import jq_core
        set rfb_max_bytes to YC_MAX_INPUT_BYTES
        if is_record(rfb_options) then
            if is_number(rfb_options.max_input_bytes) then
                set rfb_max_bytes to yq_cli.yc_safe_limit(rfb_options.max_input_bytes, YC_MAX_INPUT_BYTES)
            end
        end
        set rfb_read to jq_core.jq_read_regular_file_bounded(rfb_path, rfb_max_bytes)
        if rfb_read.ok is no then
            give back {ok: no, text: "", message: rfb_read.message}
        end
        set rfb_msg to yq_cli.yc_input_limit_message(rfb_read.text, rfb_path, rfb_options)
        if rfb_msg is not "" then
            give back {ok: no, text: "", message: rfb_msg}
        end
        give back {ok: yes, text: rfb_read.text, message: ""}
    end

    to yc_stream_path_regular(stp_handle)
        import yq_cli
        import jq_core
        set stp_path to ""
        try
            if is_record(stp_handle) and is_text(stp_handle.path) then
                set stp_path to stp_handle.path
            end
        catch error
            set stp_path to ""
        end
        if stp_path is "" then
            give back ""
        end
        if stp_path is "/dev/stdin" or stp_path is "/dev/fd/0" or stp_path is "/proc/self/fd/0" then
            // A redirected regular file remains exact and stat-bounded even
            // though the handle was opened through the stdin alias. Pipes and
            // FIFOs cannot be resolved to a regular path and use the line
            // fallback below.
            set stp_real to jq_core.jq_path_realpath(stp_path)
            if not is_text(stp_real) or stp_real is "" then
                give back ""
            end
            set stp_path to stp_real
        end
        set stp_stat to jq_core.jq_path_lstat(stp_path)
        if is_record(stp_stat) and stp_stat.kind is "file" and stp_stat.is_symlink is no then
            give back stp_path
        end
        give back ""
    end

    to yc_read_stream_limits(rsh_handle, rsh_max_chars, rsh_max_bytes)
        import yq_cli
        import jq_core
        if rsh_handle is nothing then
            give back {ok: no, text: "", message: "cannot read standard input: no stream handle"}
        end
        // Delegate to the handle-pinned reader: regular handles are read
        // through the caller's own /proc/self/fd/N descriptor with metadata
        // and identity revalidation; non-regular handles stream through the
        // already-open handle with incremental caps (never reopening the path).
        give back jq_core.jq_read_stream_exact_limits(rsh_handle, rsh_max_chars, rsh_max_bytes)
    end

    to yc_read_stdin_limits(rsl_max_chars, rsl_max_bytes)
        import yq_cli
        set rsl_handle to nothing
        try
            set rsl_handle to files.open_lines("/dev/stdin")
        catch error of Error rsl_open_error
            give back {ok: no, text: "", message: "cannot read standard input: " + rsl_open_error.message}
        end
        if rsl_handle is nothing then
            give back {ok: no, text: "", message: "cannot read standard input: no stream handle"}
        end
        set rsl_result to yq_cli.yc_read_stream_limits(rsl_handle, rsl_max_chars, rsl_max_bytes)
        try
            files.close(rsl_handle)
        catch error
        end
        give back rsl_result
    end

    to yc_read_stdin_bounded()
        give back yq_cli.yc_read_stdin_limits(YC_MAX_INPUT_CHARS, YC_MAX_INPUT_BYTES)
    end

    to yc_slice_from(f4_values, f4_start)
        set f4_out to []
        set f4_i to f4_start
        while f4_i < length(f4_values)
            set f4_out to push(f4_out, f4_values[f4_i])
            set f4_i to f4_i + 1
        end
        give back f4_out
    end

    to yc_trim_right(f5_text)
        // Renderers append exactly one record-terminating newline. Strip only
        // that newline so raw string values ending in "\n" or "\r" survive
        // intact instead of losing every intentional trailing newline.
        if not is_text(f5_text) or length(f5_text) is 0 then
            give back ""
        end
        if text.slice(f5_text, length(f5_text) - 1, 1) is "\n" then
            give back text.slice(f5_text, 0, length(f5_text) - 1)
        end
        give back f5_text
    end

    to yc_set_output_format(f6_options, f6_value, f6_source)
        import yq_cli
        set f6_fmt to yq_cli.yc_norm_format(f6_value)
        if f6_fmt is "" then
            set f6_options.errors to push(f6_options.errors, "unknown output format '" + to_text(f6_value) + "'")
        else
            set f6_options.output_format to f6_fmt
        end
        give back f6_options
    end

    to yc_set_input_format(f7_options, f7_value)
        import yq_cli
        set f7_fmt to yq_cli.yc_norm_format(f7_value)
        if f7_fmt is "" then
            set f7_options.errors to push(f7_options.errors, "unknown input format '" + to_text(f7_value) + "'")
        else
            set f7_options.input_format to f7_fmt
        end
        give back f7_options
    end

    to yc_apply_short_bundle(f8_options, f8_argument)
        import yq_cli
        set f8_i to 1
        set f8_go to yes
        while f8_i < length(f8_argument) and f8_go is yes
            set f8_ch to text.slice(f8_argument, f8_i, 1)
            if f8_ch is "i" then
                set f8_options.inplace to yes
            else if f8_ch is "r" then
                set f8_options.raw_output to yes
            else if f8_ch is "c" then
                set f8_options.compact to yes
            else if f8_ch is "e" then
                set f8_options.exit_status to yes
            else if f8_ch is "n" then
                set f8_options.null_input to yes
            else if f8_ch is "s" then
                set f8_options.slurp to yes
            else if f8_ch is "N" then
                set f8_options.no_doc_separators to yes
            else if f8_ch is "P" then
                set f8_dummy to yes
            else if f8_ch is "j" then
                set f8_options to yq_cli.yc_set_output_format(f8_options, "json", "-j")
            else if f8_ch is "y" then
                set f8_options to yq_cli.yc_set_output_format(f8_options, "yaml", "-y")
            else if f8_ch is "x" then
                set f8_options to yq_cli.yc_set_output_format(f8_options, "xml", "-x")
            else if f8_ch is "h" then
                set f8_options.help to yes
            else if f8_ch is "V" then
                set f8_options.version to yes
            else if f8_ch is "o" or f8_ch is "I" then
                set f8_rest to text.slice(f8_argument, f8_i + 1, length(f8_argument) - f8_i - 1)
                if f8_rest is "" then
                    set f8_options.errors to push(f8_options.errors, "option '-" + f8_ch + "' requires a value")
                else if f8_ch is "o" then
                    set f8_options to yq_cli.yc_set_output_format(f8_options, f8_rest, "-o")
                else
                    set f8_options to yq_cli.yc_set_indent(f8_options, f8_rest, "-" + f8_ch)
                end
                set f8_go to no
            else
                set f8_options.errors to push(f8_options.errors, "unknown option '-" + f8_ch + "'")
            end
            set f8_i to f8_i + 1
        end
        give back f8_options
    end

    to yc_parse_args(f9_arguments)
        import yq_cli
        set f9_options to yq_cli.yc_default_options()
        set f9_i to 0
        set f9_end to no
        while f9_i < length(f9_arguments)
            set f9_arg to f9_arguments[f9_i]
            if f9_end is yes then
                set f9_options.positionals to push(f9_options.positionals, f9_arg)
            else if f9_arg is "--" then
                set f9_end to yes
            else if f9_arg is "eval" and length(f9_options.positionals) is 0 then
                set f9_dummy2 to yes
            else if f9_arg is "-" then
                set f9_options.positionals to push(f9_options.positionals, f9_arg)
            else if text.starts_with(f9_arg, "--") then
                set f9_name to f9_arg
                set f9_value to nothing
                set f9_eq to text.index_of(f9_arg, "=")
                if f9_eq is not nothing then
                    set f9_name to text.slice(f9_arg, 0, f9_eq)
                    set f9_value to text.slice(f9_arg, f9_eq + 1, length(f9_arg) - f9_eq - 1)
                end
                if f9_value is not nothing and (f9_name is "--inplace" or f9_name is "--in-place" or f9_name is "--write-in-place" or f9_name is "--merge" or f9_name is "--overwrite" or f9_name is "--backup" or f9_name is "--no-backup" or f9_name is "--to-json" or f9_name is "--tojson" or f9_name is "--to-yaml" or f9_name is "--toyaml" or f9_name is "--to-xml" or f9_name is "--toxml" or f9_name is "--yaml-output" or f9_name is "--json-output" or f9_name is "--xml-output" or f9_name is "--exit-status" or f9_name is "--raw-output" or f9_name is "--compact-output" or f9_name is "--null-input" or f9_name is "--slurp" or f9_name is "--no-doc-separators" or f9_name is "--no-document-separators" or f9_name is "--doc-separators" or f9_name is "--document-separators" or f9_name is "--strict" or f9_name is "--no-strict" or f9_name is "--atomic" or f9_name is "--no-atomic" or f9_name is "--pretty-print" or f9_name is "--prettyPrint" or f9_name is "--help" or f9_name is "--version") then
                    set f9_options.errors to push(f9_options.errors, "option '" + f9_name + "' does not take a value")
                else if f9_name is "--inplace" or f9_name is "--in-place" or f9_name is "--write-in-place" then
                    set f9_options.inplace to yes
                else if f9_name is "--output-format" or f9_name is "--output" then
                    if f9_value is nothing then
                        if f9_i + 1 >= length(f9_arguments) then
                            set f9_options.errors to push(f9_options.errors, "option '" + f9_name + "' requires a value")
                        else
                            set f9_i to f9_i + 1
                            set f9_value to f9_arguments[f9_i]
                        end
                    end
                    if f9_value is not nothing then
                        set f9_options to yq_cli.yc_set_output_format(f9_options, f9_value, f9_name)
                    end
                else if f9_name is "--input-format" or f9_name is "--from-format" then
                    if f9_value is nothing then
                        if f9_i + 1 >= length(f9_arguments) then
                            set f9_options.errors to push(f9_options.errors, "option '" + f9_name + "' requires a value")
                        else
                            set f9_i to f9_i + 1
                            set f9_value to f9_arguments[f9_i]
                        end
                    end
                    if f9_value is not nothing then
                        set f9_options to yq_cli.yc_set_input_format(f9_options, f9_value)
                    end
                else if f9_name is "--to-json" or f9_name is "--tojson" then
                    set f9_options to yq_cli.yc_set_output_format(f9_options, "json", f9_name)
                else if f9_name is "--to-yaml" or f9_name is "--toyaml" then
                    set f9_options to yq_cli.yc_set_output_format(f9_options, "yaml", f9_name)
                else if f9_name is "--to-xml" or f9_name is "--toxml" then
                    set f9_options to yq_cli.yc_set_output_format(f9_options, "xml", f9_name)
                else if f9_name is "--yaml-output" then
                    set f9_options to yq_cli.yc_set_output_format(f9_options, "yaml", f9_name)
                else if f9_name is "--json-output" then
                    set f9_options to yq_cli.yc_set_output_format(f9_options, "json", f9_name)
                else if f9_name is "--xml-output" then
                    set f9_options to yq_cli.yc_set_output_format(f9_options, "xml", f9_name)
                else if f9_name is "--merge" then
                    set f9_options.merge to yes
                else if f9_name is "--overwrite" then
                    set f9_options.overwrite to yes
                else if f9_name is "--backup" then
                    set f9_options.backup to yes
                else if f9_name is "--no-backup" then
                    set f9_options.backup to no
                else if f9_name is "--backup-suffix" then
                    if f9_value is nothing then
                        if f9_i + 1 >= length(f9_arguments) then
                            set f9_options.errors to push(f9_options.errors, "option '--backup-suffix' requires a value")
                        else
                            set f9_i to f9_i + 1
                            set f9_value to f9_arguments[f9_i]
                        end
                    end
                    if f9_value is not nothing then
                        set f9_bse to yq_cli.yc_backup_suffix_error(f9_value)
                        if f9_bse is not "" then
                            set f9_options.errors to push(f9_options.errors, f9_bse)
                        else
                            set f9_options.backup_suffix to f9_value
                        end
                    end
                else if f9_name is "--exit-status" then
                    set f9_options.exit_status to yes
                else if f9_name is "--raw-output" then
                    set f9_options.raw_output to yes
                else if f9_name is "--compact-output" then
                    set f9_options.compact to yes
                else if f9_name is "--null-input" then
                    set f9_options.null_input to yes
                else if f9_name is "--slurp" then
                    set f9_options.slurp to yes
                else if f9_name is "--no-doc-separators" or f9_name is "--no-document-separators" then
                    set f9_options.no_doc_separators to yes
                else if f9_name is "--doc-separators" or f9_name is "--document-separators" then
                    set f9_options.no_doc_separators to no
                else if f9_name is "--strict" then
                    set f9_options.strict to yes
                else if f9_name is "--no-strict" then
                    set f9_options.strict to no
                else if f9_name is "--atomic" then
                    set f9_options.atomic to yes
                else if f9_name is "--no-atomic" then
                    set f9_options.atomic to no
                else if f9_name is "--pretty-print" or f9_name is "--prettyPrint" then
                    set f9_dummy3 to yes
                else if f9_name is "--indent" then
                    if f9_value is nothing then
                        if f9_i + 1 >= length(f9_arguments) then
                            set f9_options.errors to push(f9_options.errors, "option '--indent' requires a value")
                        else
                            set f9_i to f9_i + 1
                            set f9_value to f9_arguments[f9_i]
                        end
                    end
                    if f9_value is not nothing then
                        set f9_options to yq_cli.yc_set_indent(f9_options, f9_value, f9_name)
                    end
                else if f9_name is "--help" then
                    set f9_options.help to yes
                else if f9_name is "--version" then
                    set f9_options.version to yes
                else
                    set f9_options.errors to push(f9_options.errors, "unknown option '" + f9_name + "'")
                end
            else if f9_arg is "-o" or f9_arg is "-I" then
                if f9_i + 1 >= length(f9_arguments) then
                    set f9_options.errors to push(f9_options.errors, "option '" + f9_arg + "' requires a value")
                else
                    set f9_i to f9_i + 1
                    set f9_value2 to f9_arguments[f9_i]
                    if f9_arg is "-o" then
                        set f9_options to yq_cli.yc_set_output_format(f9_options, f9_value2, "-o")
                    else
                        set f9_options to yq_cli.yc_set_indent(f9_options, f9_value2, f9_arg)
                    end
                end
            else if text.starts_with(f9_arg, "-o=") then
                set f9_options to yq_cli.yc_set_output_format(f9_options, text.slice(f9_arg, 3, length(f9_arg) - 3), "-o")
            else if text.starts_with(f9_arg, "-I=") then
                set f9_options to yq_cli.yc_set_indent(f9_options, text.slice(f9_arg, 3, length(f9_arg) - 3), "-I=")
            else if text.starts_with(f9_arg, "-") and length(f9_arg) > 1 then
                set f9_options to yq_cli.yc_apply_short_bundle(f9_options, f9_arg)
            else
                set f9_options.positionals to push(f9_options.positionals, f9_arg)
            end
            set f9_i to f9_i + 1
        end
        if length(f9_options.positionals) > 0 then
            set f9_options.expression to f9_options.positionals[0]
            set f9_options.files to yq_cli.yc_slice_from(f9_options.positionals, 1)
        end
        give back f9_options
    end

    to yc_help_text(yh_marker)
        give back YC_APP_NAME + " " + YC_APP_VERSION + " - query and edit YAML, JSON and XML documents\n\nUsage:\n  rb run src/app-yq.rb [options] EXPRESSION [FILE ...]\n\nOptions:\n  -i, --inplace              rewrite each FILE in place\n      --atomic               use a temp file and atomic rename (default)\n      --no-atomic            rewrite FILE directly in place\n  -o, --output-format FORMAT output yaml, json or xml\n      --input-format FORMAT  parse input as yaml, json or xml\n  -j, --json-output          shorthand for --output-format json\n  -y, --yaml-output          shorthand for --output-format yaml\n  -x, --xml-output           shorthand for --output-format xml\n      --merge                recursively merge input documents\n      --overwrite            let later input documents replace earlier values\n      --backup               keep FILE.bak before an in-place rewrite\n      --backup-suffix SUFFIX set the backup suffix (default .bak)\n  -r, --raw-output           write text results without quoting\n  -s, --slurp                evaluate one array holding every input document\n  -n, --null-input           evaluate once with null instead of reading input\n  -e, --exit-status          report 1 for false/null, 4 for no results, 5 for errors\n  -N, --no-doc-separators    omit --- separators between YAML documents\n  -h, --help                 show this help\n  -V, --version              show the version\n\nExpressions support jq path navigation, pipes, commas, constructors, select,\nmap, reduce, arithmetic and comparisons. Assignment (=, |=, +=, -=, *=, /=,\n//=) and del(...) update documents. A FILE of '-' reads standard input; with no\nFILE the tool reads standard input."
    end

    to yc_version_text(yv_marker)
        give back YC_APP_NAME + " " + YC_APP_VERSION
    end

    to yc_needs_stdin(yn_arguments)
        import yq_cli
        set yn_options to yq_cli.yc_parse_args(yn_arguments)
        if yn_options.help is yes or yn_options.version is yes then
            give back no
        end
        if length(yn_options.errors) > 0 or yn_options.expression is "" then
            give back no
        end
        if yn_options.null_input is yes then
            give back no
        end
        if length(yn_options.files) is 0 then
            give back yes
        end
        for each yn_file in yn_options.files
            if yn_file is "-" then
                give back yes
            end
        end
        give back no
    end

    to yc_text_bytes(tb_text)
        import jq_core
        try
            give back jq_core.jq_text_bytes(tb_text)
        catch error
            give back length(tb_text)
        end
    end

    to yc_collect_inputs(f13_files, f13_stdin, f13_options)
        import yq_cli
        set f13_inputs to []
        set f13_errors to []
        set f13_max_total_chars to YC_MAX_TOTAL_INPUT_CHARS
        set f13_max_total_bytes to YC_MAX_TOTAL_INPUT_BYTES
        set f13_max_files to YC_MAX_INPUT_FILES
        if is_record(f13_options) then
            if is_number(f13_options.max_total_input_chars) then
                set f13_max_total_chars to yq_cli.yc_safe_limit(f13_options.max_total_input_chars, YC_MAX_TOTAL_INPUT_CHARS)
            end
            if is_number(f13_options.max_total_input_bytes) then
                set f13_max_total_bytes to yq_cli.yc_safe_limit(f13_options.max_total_input_bytes, YC_MAX_TOTAL_INPUT_BYTES)
            end
            if is_number(f13_options.max_input_files) then
                set f13_max_files to yq_cli.yc_safe_limit(f13_options.max_input_files, YC_MAX_INPUT_FILES)
            end
        end
        set f13_total_chars to 0
        set f13_total_bytes to 0
        set f13_total_failed to no
        if length(f13_files) is 0 then
            set f13_msg to yq_cli.yc_input_limit_message(f13_stdin, "<stdin>", f13_options)
            if f13_msg is not "" then
                set f13_errors to push(f13_errors, {message: f13_msg, line: 1, column: 1, source: "<stdin>", index: 0})
            else
                set f13_in_chars to length(f13_stdin)
                set f13_in_bytes to yq_cli.yc_text_bytes(f13_stdin)
                if f13_in_chars > f13_max_total_chars then
                    set f13_errors to push(f13_errors, {message: "total input is larger than " + to_text(f13_max_total_chars) + " characters", line: 1, column: 1, source: "<stdin>", index: 0})
                else if f13_in_bytes > f13_max_total_bytes then
                    set f13_errors to push(f13_errors, {message: "total input is larger than " + to_text(f13_max_total_bytes) + " bytes", line: 1, column: 1, source: "<stdin>", index: 0})
                else
                    set f13_inputs to push(f13_inputs, {name: "<stdin>", text: f13_stdin})
                end
            end
        else
            if length(f13_files) > f13_max_files then
                set f13_errors to push(f13_errors, {message: "too many input files: " + to_text(length(f13_files)) + " exceeds " + to_text(f13_max_files), line: 1, column: 1, source: "<args>", index: 0})
                set f13_total_failed to yes
            end
            for each f13_file in f13_files
                if f13_total_failed is no then
                    set f13_source to f13_file
                    if f13_file is "-" then
                        set f13_source to "<stdin>"
                    end
                    set f13_text to ""
                    set f13_have to no
                    if f13_file is "-" then
                        set f13_msg2 to yq_cli.yc_input_limit_message(f13_stdin, "<stdin>", f13_options)
                        if f13_msg2 is not "" then
                            set f13_errors to push(f13_errors, {message: f13_msg2, line: 1, column: 1, source: "<stdin>", index: length(f13_errors)})
                        else
                            set f13_text to f13_stdin
                            set f13_have to yes
                        end
                    else
                        set f13_read to yq_cli.yc_read_file_bounded(f13_file, f13_options)
                        if f13_read.ok is no then
                            set f13_errors to push(f13_errors, {message: f13_read.message, line: 1, column: 1, source: f13_file, index: length(f13_errors)})
                        else
                            set f13_text to f13_read.text
                            set f13_have to yes
                        end
                    end
                    if f13_have is yes then
                        set f13_in_chars to length(f13_text)
                        set f13_in_bytes to yq_cli.yc_text_bytes(f13_text)
                        if f13_total_chars + f13_in_chars > f13_max_total_chars then
                            set f13_errors to push(f13_errors, {message: "total input is larger than " + to_text(f13_max_total_chars) + " characters", line: 1, column: 1, source: f13_source, index: length(f13_errors)})
                            set f13_total_failed to yes
                        else if f13_total_bytes + f13_in_bytes > f13_max_total_bytes then
                            set f13_errors to push(f13_errors, {message: "total input is larger than " + to_text(f13_max_total_bytes) + " bytes", line: 1, column: 1, source: f13_source, index: length(f13_errors)})
                            set f13_total_failed to yes
                        else
                            set f13_total_chars to f13_total_chars + f13_in_chars
                            set f13_total_bytes to f13_total_bytes + f13_in_bytes
                            set f13_inputs to push(f13_inputs, {name: f13_source, text: f13_text})
                        end
                    end
                end
            end
        end
        give back {inputs: f13_inputs, errors: f13_errors}
    end

    to yc_format_error(ye_error)
        import yq_engine
        set ye_location to ""
        if is_record(ye_error) then
            if yq_engine.ye_has_key(ye_error, "line") and yq_engine.ye_has_key(ye_error, "column") then
                set ye_location to " (line " + to_text(ye_error.line) + ", column " + to_text(ye_error.column) + ")"
            end
            if yq_engine.ye_has_key(ye_error, "source") and ye_error.source is not "" and ye_error.source is not "<filter>" then
                give back ye_error.message + " in " + ye_error.source + ye_location
            end
            give back ye_error.message + ye_location
        end
        give back to_text(ye_error)
    end

    to yc_run_docs(f15_expression, f15_docs, f15_options)
        import yq_cli
        import yq_engine
        import jq_core
        set f15_finite to jq_core.jq_finite_error(f15_docs)
        if f15_finite is not "" then
            give back {ok: no, values: [], errors: [{message: "input " + f15_finite, line: 1, column: 1, source: "<input>", index: 0}], mutated: no}
        end
        set f15_max_docs to YC_MAX_DOCUMENTS
        if is_record(f15_options) and is_number(f15_options.max_documents) then
            set f15_max_docs to yq_cli.yc_safe_limit(f15_options.max_documents, YC_MAX_DOCUMENTS)
        end
        if length(f15_docs) > f15_max_docs then
            give back {ok: no, values: [], errors: [{message: "input stream exceeds " + to_text(f15_max_docs) + " documents", line: 1, column: 1, source: "<input>", index: 0}], mutated: no}
        end
        set f15_work to f15_docs
        if f15_options.slurp is yes then
            set f15_work to [f15_docs]
        end
        if f15_options.merge is yes and length(f15_work) > 1 then
            set f15_work to yq_engine.ye_merge_documents(f15_work, yes)
        else if f15_options.overwrite is yes and length(f15_work) > 1 then
            set f15_work to yq_engine.ye_merge_documents(f15_work, no)
        end
        set f15_values to []
        set f15_errors to []
        set f15_mutated to no
        set f15_i to 0
        while f15_i < length(f15_work)
            set f15_one to yq_engine.ye_eval_expression(f15_expression, f15_work[f15_i])
            if f15_one.ok is no then
                set f15_errors to push(f15_errors, {message: f15_one.message, line: f15_one.line, column: f15_one.column, source: "<filter>", index: length(f15_errors)})
            else
                set f15_out_finite to jq_core.jq_finite_error(f15_one.values)
                if f15_out_finite is not "" then
                    set f15_errors to push(f15_errors, {message: f15_out_finite, line: 1, column: 1, source: "<filter>", index: length(f15_errors)})
                    set f15_i to length(f15_work)
                else if length(f15_values) + length(f15_one.values) > YC_MAX_VALUES then
                    set f15_errors to push(f15_errors, {message: "evaluation produced more than " + to_text(YC_MAX_VALUES) + " values", line: 1, column: 1, source: "<filter>", index: length(f15_errors)})
                    set f15_i to length(f15_work)
                else
                    set f15_values to chain(f15_values, f15_one.values)
                    if f15_one.mutated is yes then
                        set f15_mutated to yes
                    end
                end
            end
            set f15_i to f15_i + 1
        end
        give back {ok: length(f15_errors) is 0, values: f15_values, errors: f15_errors, mutated: f15_mutated}
    end

    to yc_render(f16_values, f16_format, f16_options)
        import yq_cli
        import yq_engine
        import jq_core
        set f16_finite to jq_core.jq_finite_error(f16_values)
        if f16_finite is not "" then
            give back {ok: no, output: "", errors: [{message: f16_finite, line: 1, column: 1, source: "<output>", index: 0}]}
        end
        set f16_rendered to yq_engine.ye_render_values(f16_values, f16_format, f16_options)
        if f16_rendered.ok is no then
            give back {ok: no, output: "", errors: [{message: f16_rendered.message, line: 1, column: 1, source: "<output>", index: 0}]}
        end
        give back {ok: yes, output: yq_cli.yc_trim_right(f16_rendered.output), errors: []}
    end

    to yc_choose_output_format(f17_options, f17_inputs, f17_fallback)
        import yq_engine
        if f17_options.output_format is not "" then
            give back f17_options.output_format
        end
        if length(f17_inputs) > 0 then
            if f17_options.input_format is not "" then
                give back f17_options.input_format
            end
            give back yq_engine.ye_detect_format(f17_inputs[0].name, f17_inputs[0].text)
        end
        if f17_fallback is not "" then
            give back f17_fallback
        end
        give back "yaml"
    end

    to yc_backup_path_collides(bpc_backup, bpc_inputs)
        import yq_cli
        import jq_core
        for each bpc_input in bpc_inputs
            if is_record(bpc_input) then
                if is_text(bpc_input.name) and bpc_input.name is not "<stdin>" then
                    if bpc_input.name is bpc_backup then
                        give back yes
                    end
                    // Use lstat-backed records rather than exists() so a
                    // dangling symlink or special file at the backup path is
                    // still treated as an occupied collision slot.
                    set bpc_backup_stat to jq_core.jq_path_lstat(bpc_backup)
                    set bpc_input_stat to jq_core.jq_path_lstat(bpc_input.name)
                    if is_record(bpc_backup_stat) and is_record(bpc_input_stat) then
                        set bpc_same to no
                        try
                            if path.same_file(bpc_backup, bpc_input.name) is yes then
                                set bpc_same to yes
                            end
                        catch error
                            set bpc_same to no
                        end
                        if bpc_same is yes then
                            give back yes
                        end
                    end
                end
            end
        end
        give back no
    end

    to yc_list_has(ycl_items, ycl_want)
        for each ycl_item in ycl_items
            if ycl_item is ycl_want then
                give back yes
            end
        end
        give back no
    end

    to yc_target_open(tw_path)
        import yq_cli
        import jq_core
        if not is_text(tw_path) or tw_path is "" then
            give back {ok: no, anchor: nothing, anchored: "", name: "", size: 0, message: "cannot write an unnamed file"}
        end
        set tw_parent_obj to path.parent(tw_path)
        set tw_parent to "."
        if tw_parent_obj is not nothing then
            set tw_parent to to_text(tw_parent_obj)
        end
        set tw_name_obj to path.filename(tw_path)
        if tw_name_obj is nothing then
            give back {ok: no, anchor: nothing, anchored: "", name: "", size: 0, message: "cannot stat '" + tw_path + "': path has no file name"}
        end
        set tw_name to to_text(tw_name_obj)
        if tw_name is "" or tw_name is "." or tw_name is ".." then
            give back {ok: no, anchor: nothing, anchored: "", name: "", size: 0, message: "cannot stat '" + tw_path + "': path has no file name"}
        end
        set tw_anchor to jq_core.jq_anchor_open(tw_parent)
        if tw_anchor.ok is no then
            give back {ok: no, anchor: nothing, anchored: "", name: "", size: 0, message: "cannot stat '" + tw_path + "': " + tw_anchor.message}
        end
        set tw_anchored to tw_anchor.fd_path + "/" + tw_name
        set tw_pre to jq_core.jq_path_lstat(tw_anchored)
        if not is_record(tw_pre) then
            jq_core.jq_anchor_close(tw_anchor)
            give back {ok: no, anchor: nothing, anchored: "", name: "", size: 0, message: "cannot stat '" + tw_path + "': file does not exist"}
        end
        set tw_orig to jq_core.jq_path_lstat(tw_path)
        if not is_record(tw_orig) then
            jq_core.jq_anchor_close(tw_anchor)
            give back {ok: no, anchor: nothing, anchored: "", name: "", size: 0, message: "cannot stat '" + tw_path + "': file does not exist"}
        end
        if tw_pre.is_symlink is yes or tw_pre.kind is "symlink" or tw_pre.kind is not "file" or tw_orig.is_symlink is yes or tw_orig.kind is "symlink" or tw_orig.kind is not "file" then
            jq_core.jq_anchor_close(tw_anchor)
            give back {ok: no, anchor: nothing, anchored: "", name: "", size: 0, message: "cannot write '" + tw_path + "': refusing symlink or non-regular file"}
        end
        if jq_core.jq_path_same_file(tw_path, tw_anchored) is no then
            jq_core.jq_anchor_close(tw_anchor)
            give back {ok: no, anchor: nothing, anchored: "", name: "", size: 0, message: "cannot write '" + tw_path + "': file identity changed before write"}
        end
        give back {ok: yes, anchor: tw_anchor, anchored: tw_anchored, name: tw_name, size: tw_pre.size, message: ""}
    end

    to yc_target_close(tc_target)
        import jq_core
        if is_record(tc_target) and tc_target.ok is yes and is_record(tc_target.anchor) then
            jq_core.jq_anchor_close(tc_target.anchor)
        end
        give back nothing
    end

    to yc_anchored_exists(ae_path)
        import yq_cli
        import jq_core
        if not is_text(ae_path) or ae_path is "" then
            give back no
        end
        if is_record(jq_core.jq_path_lstat(ae_path)) then
            give back yes
        end
        set ae_exists to no
        try
            if files.exists(ae_path) then
                set ae_exists to yes
            end
        catch error
            set ae_exists to no
        end
        give back ae_exists
    end

    to yc_anchored_delete_pinned(ade_path, ade_pin)
        import yq_cli
        import jq_core
        if not is_text(ade_path) or ade_path is "" then
            give back no
        end
        set ade_pinned to no
        set ade_use to nothing
        if is_record(ade_pin) then
            try
                if ade_pin.ok is yes and is_text(ade_pin.fd_path) and ade_pin.fd_path is not "" then
                    set ade_use to ade_pin
                    set ade_pinned to yes
                end
            catch error
                set ade_pinned to no
                set ade_use to nothing
            end
        end
        if ade_pinned is no then
            set ade_use to jq_core.jq_pinned_open(ade_path)
            if ade_use.ok is no then
                give back no
            end
        end
        set ade_ok to no
        try
            set ade_stat to jq_core.jq_path_lstat(ade_path)
            if jq_core.jq_path_regular(ade_stat) is yes and jq_core.jq_path_same_file(ade_path, ade_use.fd_path) is yes then
                // Revalidate the pinned inode immediately before the
                // path-based unlink. Core exposes no descriptor-relative
                // unlinkat/inode-conditional delete (YQ-001/YQ-003), so a swap
                // between this final check and files.delete remains residual.
                files.delete(ade_path)
                set ade_ok to yes
            end
        catch error
            set ade_ok to no
        end
        if ade_pinned is no then
            jq_core.jq_pinned_close(ade_use)
        end
        give back ade_ok
    end

    to yc_anchored_delete(ade_path)
        import yq_cli
        give back yq_cli.yc_anchored_delete_pinned(ade_path, nothing)
    end

    to yc_write_restore(wr_target, wr_original)
        import yq_cli
        give back yq_cli.yc_write_restore_checked(wr_target, wr_original, nothing)
    end

    to yc_write_restore_checked(wr_target, wr_original, wr_expected_pin)
        import yq_cli
        import jq_core
        if not is_record(wr_target) or wr_target.ok is not yes then
            give back no
        end
        if not is_text(wr_target.anchored) or wr_target.anchored is "" then
            give back no
        end
        set wr_has_expected to no
        if is_record(wr_expected_pin) then
            try
                if is_text(wr_expected_pin.fd_path) and wr_expected_pin.fd_path is not "" then
                    set wr_has_expected to yes
                end
            catch error
                set wr_has_expected to no
            end
        end
        set wr_pin to jq_core.jq_pinned_open(wr_target.anchored)
        if wr_pin.ok is no then
            give back no
        end
        set wr_ok to no
        try
            set wr_valid to no
            if jq_core.jq_path_regular(jq_core.jq_path_lstat(wr_target.anchored)) is yes and jq_core.jq_path_same_file(wr_target.anchored, wr_pin.fd_path) is yes then
                if wr_has_expected is no then
                    set wr_valid to yes
                else if jq_core.jq_path_same_file(wr_pin.fd_path, wr_expected_pin.fd_path) is yes and jq_core.jq_path_same_file(wr_target.anchored, wr_expected_pin.fd_path) is yes then
                    set wr_valid to yes
                end
            end
            if wr_valid is yes then
                files.write(wr_pin.fd_path, wr_original)
                set wr_after_ok to no
                if jq_core.jq_path_regular(jq_core.jq_path_lstat(wr_target.anchored)) is yes and jq_core.jq_path_same_file(wr_target.anchored, wr_pin.fd_path) is yes then
                    if wr_has_expected is no then
                        set wr_after_ok to yes
                    else if jq_core.jq_path_same_file(wr_pin.fd_path, wr_expected_pin.fd_path) is yes and jq_core.jq_path_same_file(wr_target.anchored, wr_expected_pin.fd_path) is yes then
                        set wr_after_ok to yes
                    end
                end
                if wr_after_ok is yes then
                    set wr_ok to yes
                end
            end
        catch error of Error wr_problem
            set wr_ok to no
        end
        jq_core.jq_pinned_close(wr_pin)
        give back wr_ok
    end

    to yc_write_abort_ex(wa_target, wa_source, wa_tmp, wa_tmp_pin, wa_backup_created, wa_backup_path, wa_backup_pin, wa_keep_backup, wa_message)
        import yq_cli
        import jq_core
        set wa_tmp_ok to no
        if is_text(wa_tmp) and wa_tmp is not "" then
            if is_record(wa_tmp_pin) then
                set wa_tmp_ok to yq_cli.yc_anchored_delete_pinned(wa_tmp, wa_tmp_pin)
            else
                set wa_tmp_ok to yq_cli.yc_anchored_delete(wa_tmp)
            end
        end
        if is_record(wa_tmp_pin) then
            jq_core.jq_pinned_close(wa_tmp_pin)
        end
        if is_record(wa_backup_pin) then
            if wa_backup_created is yes and is_text(wa_backup_path) and wa_backup_path is not "" and wa_keep_backup is no then
                yq_cli.yc_anchored_delete_pinned(wa_backup_path, wa_backup_pin)
            end
            jq_core.jq_pinned_close(wa_backup_pin)
        else if wa_backup_created is yes and is_text(wa_backup_path) and wa_backup_path is not "" then
            if wa_keep_backup is no then
                yq_cli.yc_anchored_delete(wa_backup_path)
            end
        end
        if wa_backup_created is yes and is_text(wa_backup_path) and wa_backup_path is not "" and wa_keep_backup is yes then
            set wa_message to wa_message + " (backup preserved at '" + wa_backup_path + "')"
        end
        if is_record(wa_source) then
            jq_core.jq_pinned_close(wa_source)
        end
        yq_cli.yc_target_close(wa_target)
        if wa_keep_backup is yes and wa_backup_created is yes and is_text(wa_backup_path) and wa_backup_path is not "" then
            give back {ok: no, changed: no, backup_created: yes, backup_path: wa_backup_path, message: wa_message}
        end
        give back {ok: no, changed: no, backup_created: no, backup_path: "", message: wa_message}
    end

    to yc_write_abort(wa_target, wa_source, wa_tmp, wa_backup_created, wa_backup_path, wa_message)
        import yq_cli
        give back yq_cli.yc_write_abort_ex(wa_target, wa_source, wa_tmp, nothing, wa_backup_created, wa_backup_path, nothing, no, wa_message)
    end

    to yc_temp_prepare(tp_source, tp_path, tp_content)
        import yq_cli
        import jq_core
        set tp_pin to jq_core.jq_pinned_open(tp_path)
        if tp_pin.ok is no then
            give back {ok: no, pin: nothing, message: tp_pin.message}
        end
        set tp_stat to jq_core.jq_path_lstat(tp_path)
        if jq_core.jq_path_regular(tp_stat) is no or jq_core.jq_path_same_file(tp_path, tp_pin.fd_path) is no then
            jq_core.jq_pinned_close(tp_pin)
            give back {ok: no, pin: nothing, message: "temporary file changed identity"}
        end
        set tp_error to ""
        try
            files.copy(tp_source.fd_path, tp_pin.fd_path)
            files.write(tp_pin.fd_path, tp_content)
        catch error of Error tp_problem
            set tp_error to tp_problem.message
        end
        if tp_error is not "" then
            jq_core.jq_pinned_close(tp_pin)
            give back {ok: no, pin: nothing, message: "temporary file write failed: " + tp_error}
        end
        set tp_stat to jq_core.jq_path_lstat(tp_path)
        if jq_core.jq_path_regular(tp_stat) is no or jq_core.jq_path_same_file(tp_path, tp_pin.fd_path) is no then
            jq_core.jq_pinned_close(tp_pin)
            give back {ok: no, pin: nothing, message: "temporary file is not a regular file"}
        end
        if is_number(tp_stat.size) and tp_stat.size is not jq_core.jq_text_bytes(tp_content) then
            jq_core.jq_pinned_close(tp_pin)
            give back {ok: no, pin: nothing, message: "temporary file size mismatch"}
        end
        give back {ok: yes, pin: tp_pin, message: ""}
    end

    to yc_commit_verify_temp(tv_path, tv_pin, tv_content)
        import yq_cli
        import jq_core
        if not is_text(tv_path) or tv_path is "" then
            give back {ok: no, message: "temporary file path is invalid"}
        end
        if not is_record(tv_pin) or tv_pin.ok is not yes or not is_text(tv_pin.fd_path) or tv_pin.fd_path is "" then
            give back {ok: no, message: "temporary file pin is invalid"}
        end
        set tv_stat to jq_core.jq_path_lstat(tv_path)
        if jq_core.jq_path_regular(tv_stat) is no then
            give back {ok: no, message: "temporary file changed to a symlink or non-regular file before commit"}
        end
        if jq_core.jq_path_same_file(tv_path, tv_pin.fd_path) is no then
            give back {ok: no, message: "temporary file changed identity before commit"}
        end
        set tv_fd_real to jq_core.jq_path_realpath(tv_pin.fd_path)
        if not is_text(tv_fd_real) or tv_fd_real is "" or tv_fd_real is not tv_pin.real then
            give back {ok: no, message: "temporary file descriptor identity changed before commit"}
        end
        set tv_fd_stat to jq_core.jq_path_lstat(tv_fd_real)
        if jq_core.jq_path_regular(tv_fd_stat) is no or jq_core.jq_path_same_file(tv_pin.fd_path, tv_fd_real) is no then
            give back {ok: no, message: "temporary file descriptor is no longer regular"}
        end
        if not is_number(tv_stat.size) or tv_stat.size is not jq_core.jq_text_bytes(tv_content) then
            give back {ok: no, message: "temporary file size changed before commit"}
        end
        set tv_text to nothing
        try
            set tv_text to files.read(tv_pin.fd_path)
        catch error of Error tv_problem
            give back {ok: no, message: "cannot verify temporary file before commit: " + tv_problem.message}
        end
        if not is_text(tv_text) then
            give back {ok: no, message: "cannot verify temporary file before commit: read did not return text"}
        end
        set tv_post to jq_core.jq_path_lstat(tv_path)
        if jq_core.jq_path_regular(tv_post) is no or jq_core.jq_path_same_file(tv_path, tv_pin.fd_path) is no then
            give back {ok: no, message: "temporary file changed identity during pre-commit verification"}
        end
        if not is_number(tv_post.size) or tv_post.size is not jq_core.jq_text_bytes(tv_content) then
            give back {ok: no, message: "temporary file size changed during pre-commit verification"}
        end
        if tv_text is not tv_content then
            give back {ok: no, message: "temporary file content changed before commit"}
        end
        give back {ok: yes, message: ""}
    end

    to yc_pinned_read_text(yp_pin)
        import yq_cli
        import jq_core
        if not is_record(yp_pin) or yp_pin.ok is not yes or not is_text(yp_pin.fd_path) then
            give back {ok: no, text: "", message: "pinned file handle is invalid"}
        end
        if not is_number(yp_pin.size) or yp_pin.size < 0 or yp_pin.size > YC_MAX_INPUT_BYTES then
            give back {ok: no, text: "", message: "file is larger than " + to_text(YC_MAX_INPUT_BYTES) + " bytes"}
        end
        set yp_pre_real to jq_core.jq_path_realpath(yp_pin.fd_path)
        if yp_pre_real is nothing or yp_pre_real is not yp_pin.real then
            give back {ok: no, text: "", message: "file identity changed before read"}
        end
        set yp_pre to jq_core.jq_path_lstat(yp_pre_real)
        if jq_core.jq_path_regular(yp_pre) is no or not is_number(yp_pre.size) or yp_pre.size < 0 then
            give back {ok: no, text: "", message: "file is not a regular file"}
        end
        if yp_pre.size > YC_MAX_INPUT_BYTES then
            give back {ok: no, text: "", message: "file is larger than " + to_text(YC_MAX_INPUT_BYTES) + " bytes"}
        end
        set yp_pre_size to yp_pre.size
        set yp_text to nothing
        try
            set yp_text to files.read(yp_pin.fd_path)
        catch error of Error yp_problem
            give back {ok: no, text: "", message: yp_problem.message}
        end
        if not is_text(yp_text) then
            give back {ok: no, text: "", message: "read did not return text"}
        end
        if length(yp_text) > YC_MAX_INPUT_CHARS then
            give back {ok: no, text: "", message: "file is larger than " + to_text(YC_MAX_INPUT_CHARS) + " characters"}
        end
        set yp_bytes to jq_core.jq_text_bytes(yp_text)
        if yp_bytes < 0 then
            give back {ok: no, text: "", message: "file is not valid UTF-8"}
        end
        if yp_bytes > YC_MAX_INPUT_BYTES then
            give back {ok: no, text: "", message: "file is larger than " + to_text(YC_MAX_INPUT_BYTES) + " bytes"}
        end
        set yp_fd_real to jq_core.jq_path_realpath(yp_pin.fd_path)
        if yp_fd_real is nothing or yp_fd_real is not yp_pin.real or jq_core.jq_path_same_file(yp_pin.fd_path, yp_pin.real) is no then
            give back {ok: no, text: "", message: "file identity changed during read"}
        end
        set yp_post to jq_core.jq_path_lstat(yp_fd_real)
        if jq_core.jq_path_regular(yp_post) is no or yp_post.size is not yp_pre_size or yp_bytes is not yp_pre_size then
            give back {ok: no, text: "", message: "file size or kind changed during read"}
        end
        give back {ok: yes, text: yp_text, message: ""}
    end

    to yc_write_inplace(yw_path, yw_original, yw_content, yw_options)
        import yq_cli
        give back yq_cli.yc_write_inplace_ex(yw_path, yw_original, yw_content, yw_options, no)
    end

    to yc_write_inplace_tracked(yw_path, yw_original, yw_content, yw_options)
        import yq_cli
        give back yq_cli.yc_write_inplace_ex(yw_path, yw_original, yw_content, yw_options, yes)
    end

    to yc_write_inplace_ex(yw_path, yw_original, yw_content, yw_options, yw_track_identity)
        import yq_cli
        import jq_core
        if yw_content is yw_original then
            give back {ok: yes, changed: no, backup_created: no, backup_path: "", backup_pin: nothing, identity_pin: nothing, identity_fd_path: "", message: ""}
        end
        if is_text(yw_path) is no or yw_path is "" then
            give back {ok: no, changed: no, backup_created: no, backup_path: "", message: "cannot write an unnamed file"}
        end
        set yw_target to yq_cli.yc_target_open(yw_path)
        if yw_target.ok is no then
            give back {ok: no, changed: no, backup_created: no, backup_path: "", message: yw_target.message}
        end
        set yw_backup to ""
        set yw_anchored_backup to ""
        if is_record(yw_options) and yw_options.backup is yes then
            set yw_bse to yq_cli.yc_backup_suffix_error(yw_options.backup_suffix)
            if yw_bse is not "" then
                yq_cli.yc_target_close(yw_target)
                give back {ok: no, changed: no, backup_created: no, backup_path: "", message: "cannot write '" + yw_path + "': " + yw_bse}
            end
            set yw_backup to yw_path + yw_options.backup_suffix
            if yw_backup is yw_path then
                yq_cli.yc_target_close(yw_target)
                give back {ok: no, changed: no, backup_created: no, backup_path: "", message: "cannot write '" + yw_path + "': invalid backup suffix"}
            end
            set yw_backup_name to yw_target.name + yw_options.backup_suffix
            set yw_anchored_backup to yw_target.anchor.fd_path + "/" + yw_backup_name
            if yq_cli.yc_anchored_exists(yw_anchored_backup) is yes then
                yq_cli.yc_target_close(yw_target)
                give back {ok: no, changed: no, backup_created: no, backup_path: "", message: "cannot write '" + yw_path + "': backup path '" + yw_backup + "' already exists"}
            end
        end
        set yw_source to jq_core.jq_pinned_open(yw_target.anchored)
        if yw_source.ok is no then
            yq_cli.yc_target_close(yw_target)
            give back {ok: no, changed: no, backup_created: no, backup_path: "", message: "cannot write '" + yw_path + "': " + yw_source.message}
        end
        if is_number(yw_target.size) and yw_source.size is not yw_target.size then
            jq_core.jq_pinned_close(yw_source)
            yq_cli.yc_target_close(yw_target)
            give back {ok: no, changed: no, backup_created: no, backup_path: "", message: "cannot write '" + yw_path + "': file size changed before write"}
        end
        if jq_core.jq_path_same_file(yw_path, yw_source.fd_path) is no then
            jq_core.jq_pinned_close(yw_source)
            yq_cli.yc_target_close(yw_target)
            give back {ok: no, changed: no, backup_created: no, backup_path: "", message: "cannot write '" + yw_path + "': file identity changed before write"}
        end
        set yw_initial_read to yq_cli.yc_pinned_read_text(yw_source)
        if yw_initial_read.ok is no or yw_initial_read.text is not yw_original then
            jq_core.jq_pinned_close(yw_source)
            yq_cli.yc_target_close(yw_target)
            set yw_stale_msg to "cannot write '" + yw_path + "': file content changed since it was read"
            if yw_initial_read.ok is no then
                set yw_stale_msg to yw_stale_msg + " (" + yw_initial_read.message + ")"
            end
            give back {ok: no, changed: no, backup_created: no, backup_path: "", message: yw_stale_msg}
        end
        set yw_atomic to yes
        if is_record(yw_options) and yw_options.atomic is no then
            set yw_atomic to no
        end
        set yw_tmp_path to ""
        set yw_tmp_pin to nothing
        set yw_backup_created to no
        set yw_backup_pin to nothing
        set yw_committed to no
        set yw_maybe_mutated to no
        set yw_token to text.replace(to_text(uuid.generate()), "-", "")
        set yw_attempt to 0
        try
            if yw_atomic is yes then
                while yw_tmp_path is "" and yw_attempt < 32
                    set yw_cand_name to yw_target.name + ".yq.tmp." + yw_token + "." + to_text(yw_attempt)
                    set yw_cand_path to yw_target.anchor.fd_path + "/" + yw_cand_name
                    if files.create_exclusive(yw_cand_path, "") is yes then
                        set yw_tmp_path to yw_cand_path
                    end
                    set yw_attempt to yw_attempt + 1
                end
                if yw_tmp_path is "" then
                    give back yq_cli.yc_write_abort_ex(yw_target, yw_source, "", nothing, no, "", nothing, no, "cannot create a temporary file next to '" + yw_path + "'")
                end
                if yw_anchored_backup is not "" and yw_anchored_backup is yw_tmp_path then
                    give back yq_cli.yc_write_abort_ex(yw_target, yw_source, yw_tmp_path, nothing, no, "", nothing, no, "cannot write '" + yw_path + "': backup path collides with temporary file")
                end
                set yw_temp to yq_cli.yc_temp_prepare(yw_source, yw_tmp_path, yw_content)
                if yw_temp.ok is no then
                    give back yq_cli.yc_write_abort_ex(yw_target, yw_source, yw_tmp_path, yw_temp.pin, no, "", nothing, no, "cannot write '" + yw_path + "': " + yw_temp.message)
                end
                set yw_tmp_pin to yw_temp.pin
            end
            if yw_anchored_backup is not "" then
                if yq_cli.yc_anchored_exists(yw_anchored_backup) is yes then
                    give back yq_cli.yc_write_abort_ex(yw_target, yw_source, yw_tmp_path, yw_tmp_pin, no, "", nothing, no, "cannot write '" + yw_path + "': backup path '" + yw_backup + "' already exists")
                end
                set yw_created to no
                if files.create_exclusive(yw_anchored_backup, "") is yes then
                    set yw_created to yes
                end
                if yw_created is no then
                    give back yq_cli.yc_write_abort_ex(yw_target, yw_source, yw_tmp_path, yw_tmp_pin, no, "", nothing, no, "cannot write '" + yw_path + "': backup path '" + yw_backup + "' already exists")
                end
                set yw_backup_created to yes
                set yw_backup_pin to jq_core.jq_pinned_open(yw_anchored_backup)
                if yw_backup_pin.ok is no then
                    give back yq_cli.yc_write_abort_ex(yw_target, yw_source, yw_tmp_path, yw_tmp_pin, yes, yw_anchored_backup, yw_backup_pin, no, "cannot create a backup file for '" + yw_path + "'")
                end
                set yw_backup_stat to jq_core.jq_path_lstat(yw_anchored_backup)
                if jq_core.jq_path_regular(yw_backup_stat) is no or jq_core.jq_path_same_file(yw_anchored_backup, yw_backup_pin.fd_path) is no then
                    give back yq_cli.yc_write_abort_ex(yw_target, yw_source, yw_tmp_path, yw_tmp_pin, yes, yw_anchored_backup, yw_backup_pin, no, "cannot create a backup file for '" + yw_path + "'")
                end
                // Seed the backup's mode from the pinned source, then write the
                // exact originally-read bytes so a concurrent modification can
                // never be captured as the backup snapshot.
                files.copy(yw_source.fd_path, yw_backup_pin.fd_path)
                files.write(yw_backup_pin.fd_path, yw_original)
                set yw_backup_stat to jq_core.jq_path_lstat(yw_anchored_backup)
                if jq_core.jq_path_regular(yw_backup_stat) is no or jq_core.jq_path_same_file(yw_anchored_backup, yw_backup_pin.fd_path) is no or yw_backup_stat.size is not jq_core.jq_text_bytes(yw_original) then
                    give back yq_cli.yc_write_abort_ex(yw_target, yw_source, yw_tmp_path, yw_tmp_pin, yes, yw_anchored_backup, yw_backup_pin, no, "cannot create a backup file for '" + yw_path + "'")
                end
                set yw_backup_read to yq_cli.yc_pinned_read_text(yw_backup_pin)
                if yw_backup_read.ok is no or yw_backup_read.text is not yw_original then
                    give back yq_cli.yc_write_abort_ex(yw_target, yw_source, yw_tmp_path, yw_tmp_pin, yes, yw_anchored_backup, yw_backup_pin, no, "cannot create a backup file for '" + yw_path + "': backup content mismatch")
                end
                // Keep yw_backup_pin open through commit/abort so cleanup
                // deletes only the exact backup inode created here.
            end
            if yw_atomic is yes then
                set yw_leaf_pre to jq_core.jq_path_lstat(yw_target.anchored)
                if jq_core.jq_path_regular(yw_leaf_pre) is no or jq_core.jq_path_same_file(yw_target.anchored, yw_source.fd_path) is no then
                    give back yq_cli.yc_write_abort_ex(yw_target, yw_source, yw_tmp_path, yw_tmp_pin, yw_backup_created, yw_anchored_backup, yw_backup_pin, no, "cannot write '" + yw_path + "': target changed identity before commit")
                end
                set yw_orig_pre to jq_core.jq_path_lstat(yw_path)
                if jq_core.jq_path_regular(yw_orig_pre) is no or jq_core.jq_path_same_file(yw_path, yw_target.anchored) is no then
                    give back yq_cli.yc_write_abort_ex(yw_target, yw_source, yw_tmp_path, yw_tmp_pin, yw_backup_created, yw_anchored_backup, yw_backup_pin, no, "cannot write '" + yw_path + "': target path changed identity before commit")
                end
                if is_record(yw_tmp_pin) and (jq_core.jq_path_same_file(yw_tmp_path, yw_tmp_pin.fd_path) is no) then
                    give back yq_cli.yc_write_abort_ex(yw_target, yw_source, yw_tmp_path, yw_tmp_pin, yw_backup_created, yw_anchored_backup, yw_backup_pin, no, "cannot write '" + yw_path + "': temporary file changed identity before commit")
                end
                set yw_commit_read to yq_cli.yc_pinned_read_text(yw_source)
                if yw_commit_read.ok is no or yw_commit_read.text is not yw_original then
                    give back yq_cli.yc_write_abort_ex(yw_target, yw_source, yw_tmp_path, yw_tmp_pin, yw_backup_created, yw_anchored_backup, yw_backup_pin, no, "cannot write '" + yw_path + "': file content changed before commit")
                end
                set yw_commit_leaf to jq_core.jq_path_lstat(yw_target.anchored)
                set yw_commit_orig to jq_core.jq_path_lstat(yw_path)
                if jq_core.jq_path_regular(yw_commit_leaf) is no or jq_core.jq_path_same_file(yw_target.anchored, yw_source.fd_path) is no or jq_core.jq_path_regular(yw_commit_orig) is no or jq_core.jq_path_same_file(yw_path, yw_target.anchored) is no then
                    give back yq_cli.yc_write_abort_ex(yw_target, yw_source, yw_tmp_path, yw_tmp_pin, yw_backup_created, yw_anchored_backup, yw_backup_pin, no, "cannot write '" + yw_path + "': target changed identity before commit")
                end
                if not is_record(yw_tmp_pin) then
                    give back yq_cli.yc_write_abort_ex(yw_target, yw_source, yw_tmp_path, yw_tmp_pin, yw_backup_created, yw_anchored_backup, yw_backup_pin, no, "cannot write '" + yw_path + "': temporary file pin is missing before commit")
                end
                set yw_temp_check to yq_cli.yc_commit_verify_temp(yw_tmp_path, yw_tmp_pin, yw_content)
                if yw_temp_check.ok is no then
                    give back yq_cli.yc_write_abort_ex(yw_target, yw_source, yw_tmp_path, yw_tmp_pin, yw_backup_created, yw_anchored_backup, yw_backup_pin, no, "cannot write '" + yw_path + "': " + yw_temp_check.message)
                end
                // Residual core limit: files.rename resolves the pinned /proc
                // descriptor paths again and core exposes no descriptor-
                // relative renameat, so a swap in the tiny window after this
                // final identity check remains documented in YQ-001/YQ-003.
                files.rename(yw_tmp_path, yw_target.anchored)
                set yw_tmp_path to ""
                set yw_committed to yes
                // Keep the committed inode pinned until the batch outcome is
                // known; rollback verifies this identity before restoring.
                set yw_done_stat to jq_core.jq_path_lstat(yw_target.anchored)
                set yw_done_orig to jq_core.jq_path_lstat(yw_path)
                if jq_core.jq_path_regular(yw_done_stat) is no or jq_core.jq_path_regular(yw_done_orig) is no or jq_core.jq_path_same_file(yw_path, yw_target.anchored) is no then
                    set yw_restore_ok to yq_cli.yc_write_restore_checked(yw_target, yw_original, yw_tmp_pin)
                    set yw_commit_msg to "cannot write '" + yw_path + "': target changed identity during commit"
                    if yw_restore_ok is no then
                        set yw_commit_msg to yw_commit_msg + " (restore failed)"
                    end
                    give back yq_cli.yc_write_abort_ex(yw_target, yw_source, "", yw_tmp_pin, yw_backup_created, yw_anchored_backup, yw_backup_pin, yw_restore_ok is no, yw_commit_msg)
                end
            else
                set yw_leaf_pre to jq_core.jq_path_lstat(yw_target.anchored)
                if jq_core.jq_path_regular(yw_leaf_pre) is no or jq_core.jq_path_same_file(yw_target.anchored, yw_source.fd_path) is no then
                    give back yq_cli.yc_write_abort_ex(yw_target, yw_source, "", yw_tmp_pin, yw_backup_created, yw_anchored_backup, yw_backup_pin, no, "cannot write '" + yw_path + "': target changed identity before write")
                end
                set yw_direct_read to yq_cli.yc_pinned_read_text(yw_source)
                if yw_direct_read.ok is no or yw_direct_read.text is not yw_original then
                    give back yq_cli.yc_write_abort_ex(yw_target, yw_source, "", yw_tmp_pin, yw_backup_created, yw_anchored_backup, yw_backup_pin, no, "cannot write '" + yw_path + "': file content changed before write")
                end
                set yw_direct_leaf to jq_core.jq_path_lstat(yw_target.anchored)
                set yw_direct_orig_pre to jq_core.jq_path_lstat(yw_path)
                if jq_core.jq_path_regular(yw_direct_leaf) is no or jq_core.jq_path_same_file(yw_target.anchored, yw_source.fd_path) is no or jq_core.jq_path_regular(yw_direct_orig_pre) is no or jq_core.jq_path_same_file(yw_path, yw_target.anchored) is no then
                    give back yq_cli.yc_write_abort_ex(yw_target, yw_source, "", yw_tmp_pin, yw_backup_created, yw_anchored_backup, yw_backup_pin, no, "cannot write '" + yw_path + "': target changed identity before write")
                end
                set yw_maybe_mutated to yes
                files.write(yw_source.fd_path, yw_content)
                set yw_direct_stat to jq_core.jq_path_lstat(yw_target.anchored)
                set yw_direct_orig to jq_core.jq_path_lstat(yw_path)
                if jq_core.jq_path_regular(yw_direct_stat) is no or jq_core.jq_path_regular(yw_direct_orig) is no or jq_core.jq_path_same_file(yw_target.anchored, yw_source.fd_path) is no or jq_core.jq_path_same_file(yw_path, yw_target.anchored) is no then
                    set yw_restore_ok to yq_cli.yc_write_restore_checked(yw_target, yw_original, yw_source)
                    set yw_direct_msg to "cannot write '" + yw_path + "': target changed identity during write"
                    if yw_restore_ok is no then
                        set yw_direct_msg to yw_direct_msg + " (restore failed)"
                    end
                    give back yq_cli.yc_write_abort_ex(yw_target, yw_source, "", yw_tmp_pin, yw_backup_created, yw_anchored_backup, yw_backup_pin, yw_restore_ok is no, yw_direct_msg)
                end
            end
        catch error of Error yw_problem
            set yw_keep_backup to no
            set yw_restore_ok to no
            if yw_committed is yes then
                set yw_restore_ok to yq_cli.yc_write_restore_checked(yw_target, yw_original, yw_tmp_pin)
            else if yw_maybe_mutated is yes and yw_atomic is no then
                try
                    if jq_core.jq_path_regular(jq_core.jq_path_lstat(yw_target.anchored)) is yes and jq_core.jq_path_same_file(yw_target.anchored, yw_source.fd_path) is yes then
                        files.write(yw_source.fd_path, yw_original)
                        if jq_core.jq_path_regular(jq_core.jq_path_lstat(yw_target.anchored)) is yes and jq_core.jq_path_same_file(yw_target.anchored, yw_source.fd_path) is yes then
                            set yw_restore_ok to yes
                        end
                    end
                catch restore_error
                    set yw_restore_ok to no
                end
            else
                set yw_restore_ok to yes
            end
            if yw_restore_ok is no then
                set yw_keep_backup to yes
            end
            set yw_catch_msg to "cannot write '" + yw_path + "': " + yw_problem.message
            if yw_restore_ok is no then
                set yw_catch_msg to yw_catch_msg + " (restore failed)"
            end
            give back yq_cli.yc_write_abort_ex(yw_target, yw_source, yw_tmp_path, yw_tmp_pin, yw_backup_created, yw_anchored_backup, yw_backup_pin, yw_keep_backup, yw_catch_msg)
        end
        set yw_identity_pin to nothing
        set yw_identity_fd to ""
        if yw_track_identity is yes then
            if is_record(yw_tmp_pin) then
                set yw_identity_pin to yw_tmp_pin
                set yw_identity_fd to yw_tmp_pin.fd_path
                set yw_tmp_pin to nothing
            else if is_record(yw_source) then
                set yw_identity_pin to yw_source
                set yw_identity_fd to yw_source.fd_path
                set yw_source to nothing
            end
        end
        if is_record(yw_tmp_pin) then
            jq_core.jq_pinned_close(yw_tmp_pin)
        end
        if is_record(yw_source) then
            jq_core.jq_pinned_close(yw_source)
        end
        yq_cli.yc_target_close(yw_target)
        if yw_backup_created is no then
            set yw_backup_pin to nothing
        else if yw_track_identity is no then
            jq_core.jq_pinned_close(yw_backup_pin)
            set yw_backup_pin to nothing
        end
        give back {ok: yes, changed: yes, backup_created: yw_backup_created, backup_path: yw_backup, backup_pin: yw_backup_pin, identity_pin: yw_identity_pin, identity_fd_path: yw_identity_fd, message: ""}
    end

    to yc_write_identity_release(identity_pin)
        import jq_core
        if is_record(identity_pin) then
            jq_core.jq_pinned_close(identity_pin)
        end
        give back nothing
    end

    to yc_rollback_committed(rc_done)
        import yq_cli
        import jq_core
        set rc_errors to []
        for each rc_old in rc_done
            set rc_restore_ok to no
            set rc_identity to nothing
            try
                if is_record(rc_old.identity_pin) then
                    set rc_identity to rc_old.identity_pin
                end
            catch error
                set rc_identity to nothing
            end
            set rc_identity_fd to ""
            if is_record(rc_identity) then
                try
                    if is_text(rc_identity.fd_path) then
                        set rc_identity_fd to rc_identity.fd_path
                    end
                catch error
                    set rc_identity_fd to ""
                end
            end
            set rc_backup_pin to nothing
            try
                if is_record(rc_old.backup_pin) then
                    set rc_backup_pin to rc_old.backup_pin
                end
            catch error
                set rc_backup_pin to nothing
            end
            // Restore only when the path still names the exact inode pinned at
            // commit. A swapped replacement is left untouched and the backup
            // is preserved for manual recovery.
            if rc_identity_fd is not "" then
                set rc_target to yq_cli.yc_target_open(rc_old.name)
                if rc_target.ok is yes then
                    if jq_core.jq_path_same_file(rc_target.anchored, rc_identity_fd) is yes then
                        set rc_restore_ok to yq_cli.yc_write_restore_checked(rc_target, rc_old.original, rc_identity)
                    end
                    yq_cli.yc_target_close(rc_target)
                end
            end
            yq_cli.yc_write_identity_release(rc_identity)
            if rc_restore_ok is yes then
                if rc_old.backup_created is yes and rc_old.backup_path is not "" then
                    set rc_bak_target to yq_cli.yc_target_open(rc_old.backup_path)
                    if rc_bak_target.ok is yes then
                        if is_record(rc_backup_pin) then
                            yq_cli.yc_anchored_delete_pinned(rc_bak_target.anchored, rc_backup_pin)
                        else
                            yq_cli.yc_anchored_delete(rc_bak_target.anchored)
                        end
                        yq_cli.yc_target_close(rc_bak_target)
                    end
                end
            else
                set rc_message to "rollback failed for '" + to_text(rc_old.name) + "'"
                if rc_old.backup_created is yes and rc_old.backup_path is not "" then
                    set rc_message to rc_message + "; backup preserved at '" + to_text(rc_old.backup_path) + "'"
                end
                set rc_errors to push(rc_errors, {message: rc_message, line: 1, column: 1, source: to_text(rc_old.name), index: length(rc_errors)})
            end
            yq_cli.yc_write_identity_release(rc_backup_pin)
        end
        give back rc_errors
    end

    to yc_run_inplace(yi_expression, yi_inputs, yi_options)
        import yq_cli
        import yq_engine
        import jq_core
        set yi_result to yq_cli.yc_empty_result()
        set yi_result.options to yi_options
        set yi_result.expression to yi_expression
        set yi_result.inplace to yes
        set yi_result.files to yi_options.files
        set yi_values to []
        set yi_errors to []
        set yi_mutated to no
        set yi_plans to []
        set yi_max_total_values to YC_MAX_TOTAL_VALUES
        set yi_max_total_output_bytes to YC_MAX_TOTAL_OUTPUT_BYTES
        if is_record(yi_options) then
            if yq_engine.ye_has_key(yi_options, "max_total_values") then
                set yi_max_total_values to yq_cli.yc_safe_limit(yi_options.max_total_values, YC_MAX_TOTAL_VALUES)
            end
            if yq_engine.ye_has_key(yi_options, "max_total_output_bytes") then
                set yi_max_total_output_bytes to yq_cli.yc_safe_limit(yi_options.max_total_output_bytes, YC_MAX_TOTAL_OUTPUT_BYTES)
            end
        end
        set yi_total_values to 0
        set yi_total_output_bytes to 0
        set yi_i to 0
        while yi_i < length(yi_inputs)
            set yi_input to yi_inputs[yi_i]
            set yi_parsed to yq_engine.ye_parse_text(yi_input.text, yi_options.input_format, yi_input.name)
            if yi_parsed.ok is no then
                set yi_errors to chain(yi_errors, yi_parsed.errors)
            else
                set yi_format to yi_options.output_format
                if yi_format is "" then
                    set yi_format to yi_parsed.format
                end
                set yi_run to yq_cli.yc_run_docs(yi_expression, yi_parsed.docs, yi_options)
                if yi_run.ok is no then
                    set yi_errors to chain(yi_errors, yi_run.errors)
                else if yi_total_values + length(yi_run.values) > yi_max_total_values then
                    set yi_errors to push(yi_errors, {message: "in-place evaluation produced more than " + to_text(yi_max_total_values) + " values across inputs", line: 1, column: 1, source: to_text(yi_input.name), index: length(yi_errors)})
                    set yi_i to length(yi_inputs)
                else
                    set yi_total_values to yi_total_values + length(yi_run.values)
                    set yi_usable to yes
                    if length(yi_run.values) is 0 then
                        set yi_errors to push(yi_errors, {message: "query produced no values for '" + to_text(yi_input.name) + "'; refusing in-place rewrite", line: 1, column: 1, source: to_text(yi_input.name), index: length(yi_errors)})
                        set yi_usable to no
                    else if yq_engine.ye_is_pure_path(yi_expression) is yes then
                        set yi_all_nothing to yes
                        for each yi_v in yi_run.values
                            if yi_v is not nothing then
                                set yi_all_nothing to no
                            end
                        end
                        if yi_all_nothing is yes then
                            set yi_errors to push(yi_errors, {message: "missing path: " + yi_expression + " in '" + to_text(yi_input.name) + "'", line: 1, column: 1, source: to_text(yi_input.name), index: length(yi_errors)})
                            set yi_usable to no
                        end
                    end
                    if yi_usable is yes then
                        set yi_render to yq_cli.yc_render(yi_run.values, yi_format, yi_options)
                        if yi_render.ok is no then
                            set yi_errors to chain(yi_errors, yi_render.errors)
                        else if yi_render.output is "" then
                            set yi_errors to push(yi_errors, {message: "query produced empty output for '" + to_text(yi_input.name) + "'; refusing in-place rewrite", line: 1, column: 1, source: to_text(yi_input.name), index: length(yi_errors)})
                        else
                            set yi_content to yi_render.output
                            if text.ends_with(yi_content, "\n") is no then
                                set yi_content to yi_content + "\n"
                            end
                            set yi_content_bytes to yq_cli.yc_text_bytes(yi_content)
                            if yi_content_bytes < 0 or yi_total_output_bytes + yi_content_bytes > yi_max_total_output_bytes then
                                set yi_errors to push(yi_errors, {message: "in-place rendered output exceeds " + to_text(yi_max_total_output_bytes) + " bytes across inputs", line: 1, column: 1, source: to_text(yi_input.name), index: length(yi_errors)})
                                set yi_i to length(yi_inputs)
                            else
                                set yi_total_output_bytes to yi_total_output_bytes + yi_content_bytes
                                set yi_plans to push(yi_plans, {name: yi_input.name, original: yi_input.text, content: yi_content})
                            end
                        end
                    end
                end
            end
            set yi_i to yi_i + 1
        end
        // Preflight every planned write and backup before touching any file.
        if length(yi_errors) is 0 then
            set yi_seen_backups to []
            set yi_seen_targets to []
            set yi_p to 0
            while yi_p < length(yi_plans)
                set yi_plan to yi_plans[yi_p]
                if yi_plan.content is not yi_plan.original then
                    if is_text(yi_plan.name) is no or yi_plan.name is "" then
                        set yi_errors to push(yi_errors, {message: "cannot write an unnamed file", line: 1, column: 1, source: "", index: length(yi_errors)})
                    else
                        set yi_target to yq_cli.yc_target_open(yi_plan.name)
                        if yi_target.ok is no then
                            set yi_errors to push(yi_errors, {message: yi_target.message, line: 1, column: 1, source: yi_plan.name, index: length(yi_errors)})
                        else
                            // Validate backup destinations first so existing
                            // duplicate-backup diagnostics are preserved, then
                            // reject duplicate/aliased write targets before any
                            // mutation. Canonical realpaths and same_file catch
                            // ./, symlink-free alias, and hard-link aliases.
                            if yi_options.backup is yes then
                                set yi_bse to yq_cli.yc_backup_suffix_error(yi_options.backup_suffix)
                                if yi_bse is not "" then
                                    set yi_errors to push(yi_errors, {message: "cannot write '" + yi_plan.name + "': " + yi_bse, line: 1, column: 1, source: yi_plan.name, index: length(yi_errors)})
                                else
                                    set yi_backup to yi_plan.name + yi_options.backup_suffix
                                    if yi_backup is yi_plan.name then
                                        set yi_errors to push(yi_errors, {message: "cannot write '" + yi_plan.name + "': invalid backup suffix", line: 1, column: 1, source: yi_plan.name, index: length(yi_errors)})
                                    else if yq_cli.yc_backup_path_collides(yi_backup, yi_inputs) is yes then
                                        set yi_errors to push(yi_errors, {message: "cannot write '" + yi_plan.name + "': backup path '" + yi_backup + "' collides with an input file", line: 1, column: 1, source: yi_plan.name, index: length(yi_errors)})
                                    else if yq_cli.yc_anchored_exists(yi_target.anchor.fd_path + "/" + yi_target.name + yi_options.backup_suffix) is yes then
                                        set yi_errors to push(yi_errors, {message: "cannot write '" + yi_plan.name + "': backup path '" + yi_backup + "' already exists", line: 1, column: 1, source: yi_plan.name, index: length(yi_errors)})
                                    else if yq_cli.yc_list_has(yi_seen_backups, yi_backup) is yes then
                                        set yi_errors to push(yi_errors, {message: "cannot write '" + yi_plan.name + "': duplicate backup path '" + yi_backup + "'", line: 1, column: 1, source: yi_plan.name, index: length(yi_errors)})
                                    else
                                        set yi_seen_backups to push(yi_seen_backups, yi_backup)
                                    end
                                end
                            end
                            set yi_plan_real to jq_core.jq_path_realpath(yi_plan.name)
                            set yi_dup_target to no
                            for each yi_seen_t in yi_seen_targets
                                if yi_plan.name is yi_seen_t.name then
                                    set yi_dup_target to yes
                                else if is_text(yi_plan_real) and yi_plan_real is yi_seen_t.real then
                                    set yi_dup_target to yes
                                else if jq_core.jq_path_same_file(yi_plan.name, yi_seen_t.name) is yes then
                                    set yi_dup_target to yes
                                end
                            end
                            if yi_dup_target is yes then
                                set yi_errors to push(yi_errors, {message: "cannot write '" + yi_plan.name + "': duplicate in-place target path", line: 1, column: 1, source: yi_plan.name, index: length(yi_errors)})
                            else
                                set yi_seen_targets to push(yi_seen_targets, {name: yi_plan.name, real: yi_plan_real})
                            end
                            yq_cli.yc_target_close(yi_target)
                        end
                    end
                end
                set yi_p to yi_p + 1
            end
        end
        if length(yi_errors) is 0 then
            set yi_done to []
            set yi_w to 0
            while yi_w < length(yi_plans)
                set yi_plan2 to yi_plans[yi_w]
                if yi_plan2.content is not yi_plan2.original then
                    set yi_write to yq_cli.yc_write_inplace_tracked(yi_plan2.name, yi_plan2.original, yi_plan2.content, yi_options)
                    if yi_write.ok is no then
                        set yi_errors to push(yi_errors, {message: yi_write.message, line: 1, column: 1, source: yi_plan2.name, index: length(yi_errors)})
                        // Roll back every file already committed in this batch.
                        // yc_write_inplace already restored the failing file and
                        // removed only a backup it created itself; a pre-existing
                        // backup path is never deleted here. Backups for files
                        // whose restore fails are retained for manual recovery.
                        set yi_rollback_errors to yq_cli.yc_rollback_committed(yi_done)
                        if length(yi_rollback_errors) is 0 then
                            set yi_mutated to no
                        end
                        set yi_errors to chain(yi_errors, yi_rollback_errors)
                        set yi_w to length(yi_plans)
                    else
                        if yi_write.changed is yes then
                            set yi_mutated to yes
                            set yi_done to push(yi_done, {name: yi_plan2.name, original: yi_plan2.original, backup_created: yi_write.backup_created, backup_path: yi_write.backup_path, backup_pin: yi_write.backup_pin, identity_pin: yi_write.identity_pin, identity_fd_path: yi_write.identity_fd_path})
                        end
                        set yi_w to yi_w + 1
                    end
                else
                    set yi_w to yi_w + 1
                end
            end
            for each yi_finished in yi_done
                yq_cli.yc_write_identity_release(yi_finished.identity_pin)
                try
                    yq_cli.yc_write_identity_release(yi_finished.backup_pin)
                catch error
                end
            end
        end
        set yi_result.errors to yi_errors
        set yi_result.mutated to yi_mutated
        if length(yi_errors) > 0 then
            set yi_result.ok to no
            set yi_result.status to 5
            set yi_result.exit_status to 5
            set yi_result.message to yi_errors[0].message
        end
        give back yi_result
    end

    to yc_run_command(f20_arguments, f20_stdin)
        import yq_cli
        import yq_engine
        if not is_text(f20_stdin) then
            set f20_stdin to ""
        end
        set f20_options to yq_cli.yc_parse_args(f20_arguments)
        set f20_result to yq_cli.yc_empty_result()
        set f20_result.options to f20_options
        if f20_options.help is yes then
            set f20_result.output to yq_cli.yc_help_text(0)
            set f20_result.has_output to yes
            give back f20_result
        end
        if f20_options.version is yes then
            set f20_result.output to yq_cli.yc_version_text(0)
            set f20_result.has_output to yes
            give back f20_result
        end
        if length(f20_options.errors) > 0 then
            set f20_errors to []
            for each f20_message in f20_options.errors
                set f20_errors to push(f20_errors, {message: f20_message, line: 1, column: 1, source: "<options>", index: length(f20_errors)})
            end
            set f20_result.ok to no
            set f20_result.status to 2
            set f20_result.exit_status to 2
            set f20_result.errors to f20_errors
            set f20_result.message to f20_options.errors[0]
            give back f20_result
        end
        if f20_options.expression is "" then
            set f20_result.ok to no
            set f20_result.status to 2
            set f20_result.exit_status to 2
            set f20_result.errors to [{message: "missing expression", line: 1, column: 1, source: "<options>", index: 0}]
            set f20_result.message to "missing expression"
            give back f20_result
        end
        if f20_options.inplace is yes then
            if length(f20_options.files) is 0 then
                set f20_result.ok to no
                set f20_result.status to 2
                set f20_result.exit_status to 2
                set f20_result.errors to [{message: "--inplace requires at least one file", line: 1, column: 1, source: "<options>", index: 0}]
                set f20_result.message to "--inplace requires at least one file"
                give back f20_result
            end
            if f20_options.null_input is yes then
                set f20_result.ok to no
                set f20_result.status to 2
                set f20_result.exit_status to 2
                set f20_result.errors to [{message: "--inplace cannot be combined with --null-input", line: 1, column: 1, source: "<options>", index: 0}]
                set f20_result.message to "--inplace cannot be combined with --null-input"
                give back f20_result
            end
            for each f20_file in f20_options.files
                if f20_file is "-" then
                    set f20_result.ok to no
                    set f20_result.status to 2
                    set f20_result.exit_status to 2
                    set f20_result.errors to [{message: "--inplace cannot rewrite standard input", line: 1, column: 1, source: "<options>", index: 0}]
                    set f20_result.message to "--inplace cannot rewrite standard input"
                    give back f20_result
                end
            end
        end
        set f20_result.expression to f20_options.expression
        set f20_inputs to {inputs: [], errors: []}
        if f20_options.null_input is no then
            set f20_inputs to yq_cli.yc_collect_inputs(f20_options.files, f20_stdin, f20_options)
        end
        set f20_collected to f20_inputs.inputs
        set f20_input_errors to f20_inputs.errors
        if f20_options.inplace is yes then
            // In-place mode is all-or-nothing: refuse before planning or
            // touching any file when any input failed collection.
            if length(f20_input_errors) > 0 then
                set f20_inplace_abort to yq_cli.yc_empty_result()
                set f20_inplace_abort.options to f20_options
                set f20_inplace_abort.expression to f20_options.expression
                set f20_inplace_abort.inplace to yes
                set f20_inplace_abort.files to f20_options.files
                set f20_inplace_abort.errors to f20_input_errors
                set f20_inplace_abort.ok to no
                set f20_inplace_abort.status to 5
                set f20_inplace_abort.exit_status to 5
                set f20_inplace_abort.message to f20_input_errors[0].message
                give back f20_inplace_abort
            end
            set f20_inplace to yq_cli.yc_run_inplace(f20_options.expression, f20_collected, f20_options)
            give back f20_inplace
        end
        set f20_docs to []
        set f20_errors to chain([], f20_input_errors)
        set f20_any_mutated to no
        set f20_max_docs to YC_MAX_DOCUMENTS
        if is_number(f20_options.max_documents) then
            set f20_max_docs to yq_cli.yc_safe_limit(f20_options.max_documents, YC_MAX_DOCUMENTS)
        end
        set f20_i to 0
        set f20_docs_full to no
        while f20_i < length(f20_collected)
            if f20_docs_full is no then
                set f20_parsed to yq_engine.ye_parse_text(f20_collected[f20_i].text, f20_options.input_format, f20_collected[f20_i].name)
                if f20_parsed.ok is no then
                    set f20_errors to chain(f20_errors, f20_parsed.errors)
                else if length(f20_docs) + length(f20_parsed.docs) > f20_max_docs then
                    set f20_errors to push(f20_errors, {message: "input stream exceeds " + to_text(f20_max_docs) + " documents", line: 1, column: 1, source: f20_collected[f20_i].name, index: length(f20_errors)})
                    set f20_docs_full to yes
                else
                    set f20_docs to chain(f20_docs, f20_parsed.docs)
                end
            end
            set f20_i to f20_i + 1
        end
        if f20_options.null_input is yes then
            set f20_docs to [nothing]
        end
        set f20_format to "yaml"
        if f20_options.null_input is no then
            set f20_format to yq_cli.yc_choose_output_format(f20_options, f20_collected, f20_options.input_format)
        else if f20_options.output_format is not "" then
            set f20_format to f20_options.output_format
        end
        set f20_values to []
        if length(f20_docs) > 0 then
            set f20_run to yq_cli.yc_run_docs(f20_options.expression, f20_docs, f20_options)
            set f20_values to f20_run.values
            set f20_errors to chain(f20_errors, f20_run.errors)
            if f20_run.mutated is yes then
                set f20_any_mutated to yes
            end
        end
        set f20_rendered to yq_cli.yc_render(f20_values, f20_format, f20_options)
        set f20_result.values to f20_values
        set f20_result.mutated to f20_any_mutated
        if f20_rendered.ok is yes then
            set f20_result.output to f20_rendered.output
            set f20_result.has_output to f20_rendered.output is not ""
        else
            set f20_errors to chain(f20_errors, f20_rendered.errors)
        end
        set f20_result.errors to f20_errors
        if length(f20_errors) > 0 then
            set f20_result.ok to no
            set f20_result.status to 5
            set f20_result.exit_status to 5
            set f20_result.message to f20_errors[0].message
        else
            set f20_missing to no
            if yq_engine.ye_is_pure_path(f20_options.expression) is yes then
                if length(f20_values) is 0 then
                    set f20_missing to yes
                else
                    set f20_all_nothing to yes
                    for each f20_v in f20_values
                        if f20_v is not nothing then
                            set f20_all_nothing to no
                        end
                    end
                    if f20_all_nothing is yes then
                        set f20_missing to yes
                    end
                end
            end
            if f20_missing is yes then
                set f20_result.errors to [{message: "missing path: " + f20_options.expression, line: 1, column: 1, source: "<filter>", index: 0}]
                set f20_result.ok to no
                set f20_result.status to 1
                set f20_result.exit_status to 1
                set f20_result.message to "missing path: " + f20_options.expression
            else if f20_options.exit_status is yes then
                if length(f20_values) is 0 then
                    set f20_result.status to 4
                else
                    set f20_last to f20_values[length(f20_values) - 1]
                    if f20_last is nothing or f20_last is no then
                        set f20_result.status to 1
                    else
                        set f20_result.status to 0
                    end
                end
                set f20_result.exit_status to f20_result.status
            end
        end
        give back f20_result
    end

    to yq_run_text(yr_expression, yr_text, yr_format, yr_options)
        import yq_cli
        import yq_engine
        if yr_options is nothing then
            set yr_options to yq_cli.yc_default_options()
        end
        set yr_parsed to yq_engine.ye_parse_text(yr_text, yr_format, "<text>")
        if yr_parsed.ok is no then
            set yr_result to yq_cli.yc_empty_result()
            set yr_result.ok to no
            set yr_result.errors to yr_parsed.errors
            set yr_result.message to yr_parsed.message
            give back yr_result
        end
        set yr_run to yq_cli.yc_run_docs(yr_expression, yr_parsed.docs, yr_options)
        set yr_result to yq_cli.yc_empty_result()
        set yr_result.values to yr_run.values
        set yr_result.errors to yr_run.errors
        set yr_result.mutated to yr_run.mutated
        set yr_fmt to yr_options.output_format
        if yr_fmt is "" then
            set yr_fmt to yr_parsed.format
        end
        set yr_render to yq_cli.yc_render(yr_run.values, yr_fmt, yr_options)
        if yr_render.ok is yes then
            set yr_result.output to yr_render.output
            set yr_result.has_output to yr_render.output is not ""
        else
            set yr_result.errors to chain(yr_result.errors, yr_render.errors)
        end
        if length(yr_result.errors) > 0 then
            set yr_result.ok to no
            set yr_result.message to yr_result.errors[0].message
        end
        give back yr_result
    end

    to yq_run_document(yr_expression, yr_value, yr_format, yr_options)
        import yq_cli
        if yr_options is nothing then
            set yr_options to yq_cli.yc_default_options()
        end
        set yr_result to yq_cli.yc_run_docs(yr_expression, [yr_value], yr_options)
        give back yr_result
    end

    to main(mc_arguments)
        import yq_cli
        set mc_stdin to ""
        set mc_read_error to ""
        if yq_cli.yc_needs_stdin(mc_arguments) is yes then
            set mc_stdin_res to yq_cli.yc_read_stdin_bounded()
            if mc_stdin_res.ok is yes then
                set mc_stdin to mc_stdin_res.text
            else
                set mc_read_error to mc_stdin_res.message
            end
        end
        set mc_result to yq_cli.yc_empty_result()
        if mc_read_error is not "" then
            set mc_result.ok to no
            set mc_result.status to 5
            set mc_result.exit_status to 5
            set mc_result.message to mc_read_error
            set mc_result.errors to [{message: mc_read_error, line: 1, column: 1, source: "<stdin>", index: 0}]
        else
            set mc_result to yq_cli.yc_run_command(mc_arguments, mc_stdin)
        end
        if mc_result.has_output is yes then
            say mc_result.output
        end
        for each mc_error in mc_result.errors
            console.error(YC_APP_NAME + ": " + yq_cli.yc_format_error(mc_error))
        end
        give back mc_result
    end

    export all
end
