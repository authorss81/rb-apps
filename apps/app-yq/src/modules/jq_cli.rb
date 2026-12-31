// app-jq: reusable library API and jq-compatible command-line shell.
//
// The JSON scanner, filter parser, and evaluator live in jq_core, jq_filter and
// jq_eval. This module wires them together so callers can evaluate one value,
// a concatenated JSON stream, or a byte buffer, and so the CLI can reproduce
// jq's --slurp, --raw-output and --exit-status behaviour.
import jq_core
import jq_filter
import jq_eval

module JqCli
    constant CLI_APP_NAME to "app-jq"
    constant CLI_APP_VERSION to "0.1.0"
    constant CLI_MAX_INPUT_CHARS to 16777216
    constant CLI_MAX_INPUT_BYTES to 16777216
    constant CLI_MAX_RAW_RECORDS to 1000000
    constant CLI_MAX_TOTAL_INPUT_CHARS to 33554432
    constant CLI_MAX_TOTAL_INPUT_BYTES to 33554432
    constant CLI_MAX_INPUT_FILES to 256
    constant CLI_MAX_OUTPUT_BYTES to 33554432
    constant CLI_MAX_TOTAL_OUTPUT_BYTES to 33554432
    constant CLI_MAX_TOTAL_VALUES to 100000

    to cli_empty_result()
        give back {ok: yes, output: "", has_output: no, values: [], lines: [], errors: [], status: 0, exit_status: 0, records: [], options: {}, message: ""}
    end

    to cli_slice_from(csf_values, csf_start)
        set csf_out to []
        set csf_i to csf_start
        while csf_i < length(csf_values)
            set csf_out to push(csf_out, csf_values[csf_i])
            set csf_i to csf_i + 1
        end
        give back csf_out
    end

    to cli_drop_last(cdl_values)
        set cdl_out to []
        set cdl_i to 0
        while cdl_i < length(cdl_values) - 1
            set cdl_out to push(cdl_out, cdl_values[cdl_i])
            set cdl_i to cdl_i + 1
        end
        give back cdl_out
    end

    to cli_default_options()
        give back {slurp: no, raw_output: no, compact: no, exit_status: no, raw_input: no, null_input: no, help: no, version: no, filter: "", files: [], positionals: [], errors: [], max_input_chars: CLI_MAX_INPUT_CHARS, max_input_bytes: CLI_MAX_INPUT_BYTES, max_raw_records: CLI_MAX_RAW_RECORDS, max_total_input_chars: CLI_MAX_TOTAL_INPUT_CHARS, max_total_input_bytes: CLI_MAX_TOTAL_INPUT_BYTES, max_input_files: CLI_MAX_INPUT_FILES, max_output_bytes: CLI_MAX_OUTPUT_BYTES, max_total_output_bytes: CLI_MAX_TOTAL_OUTPUT_BYTES, max_total_values: CLI_MAX_TOTAL_VALUES}
    end

    to cli_safe_limit(csl_value, csl_max)
        if not is_number(csl_value) then
            give back csl_max
        end
        try
            if csl_value is not csl_value then
                give back csl_max
            end
            if csl_value < 1 then
                give back csl_max
            end
            if csl_value > csl_max then
                give back csl_max
            end
            set csl_int to math.floor(csl_value)
            if csl_int is not csl_value then
                give back csl_max
            end
            give back csl_int
        catch error
            give back csl_max
        end
    end

    to cli_max_input_chars(cmics_options)
        import jq_cli
        if not is_record(cmics_options) then
            give back CLI_MAX_INPUT_CHARS
        end
        set cmics_value to cmics_options.max_input_chars
        give back jq_cli.cli_safe_limit(cmics_value, CLI_MAX_INPUT_CHARS)
    end

    to cli_max_input_bytes(cmibs_options)
        import jq_cli
        if not is_record(cmibs_options) then
            give back CLI_MAX_INPUT_BYTES
        end
        set cmibs_value to cmibs_options.max_input_bytes
        give back jq_cli.cli_safe_limit(cmibs_value, CLI_MAX_INPUT_BYTES)
    end

    to cli_max_output_bytes(cmob_options)
        import jq_cli
        if not is_record(cmob_options) then
            give back CLI_MAX_OUTPUT_BYTES
        end
        give back jq_cli.cli_safe_limit(cmob_options.max_output_bytes, CLI_MAX_OUTPUT_BYTES)
    end

    to cli_max_total_output_bytes(cmto_options)
        import jq_cli
        if not is_record(cmto_options) then
            give back CLI_MAX_TOTAL_OUTPUT_BYTES
        end
        give back jq_cli.cli_safe_limit(cmto_options.max_total_output_bytes, CLI_MAX_TOTAL_OUTPUT_BYTES)
    end

    to cli_max_total_values(cmtv_options)
        import jq_cli
        if not is_record(cmtv_options) then
            give back CLI_MAX_TOTAL_VALUES
        end
        give back jq_cli.cli_safe_limit(cmtv_options.max_total_values, CLI_MAX_TOTAL_VALUES)
    end

    to cli_input_limit_error(cile_text, cile_source, cile_options)
        import jq_cli
        import jq_core
        set cile_utf8 to jq_core.jq_utf8_error(cile_text, "input")
        if cile_utf8 is not "" then
            give back {message: cile_utf8, offset: 0, line: 1, column: 1, source: cile_source, index: 0}
        end
        set cile_max_chars to jq_cli.cli_max_input_chars(cile_options)
        if length(cile_text) > cile_max_chars then
            give back {message: "input is larger than " + to_text(cile_max_chars) + " characters", offset: 0, line: 1, column: 1, source: cile_source, index: 0}
        end
        set cile_max_bytes to jq_cli.cli_max_input_bytes(cile_options)
        set cile_bytes to jq_core.jq_utf8_byte_length(cile_text)
        if cile_bytes < 0 then
            give back {message: "input is not valid UTF-8", offset: 0, line: 1, column: 1, source: cile_source, index: 0}
        end
        if cile_bytes > cile_max_bytes then
            give back {message: "input is larger than " + to_text(cile_max_bytes) + " bytes", offset: 0, line: 1, column: 1, source: cile_source, index: 0}
        end
        give back nothing
    end

    to cli_read_file_bounded(crfb_path, crfb_options)
        import jq_cli
        import jq_core
        set crfb_max_bytes to jq_cli.cli_max_input_bytes(crfb_options)
        set crfb_read to jq_core.jq_read_regular_file_bounded(crfb_path, crfb_max_bytes)
        if crfb_read.ok is no then
            give back {ok: no, text: "", message: crfb_read.message}
        end
        set crfb_err to jq_cli.cli_input_limit_error(crfb_read.text, crfb_path, crfb_options)
        if crfb_err is not nothing then
            give back {ok: no, text: "", message: crfb_err.message}
        end
        give back {ok: yes, text: crfb_read.text, message: ""}
    end

    to cli_apply_short_bundle(cab_options, cab_argument)
        import jq_cli
        set cab_i to 1
        while cab_i < length(cab_argument)
            set cab_char to text.slice(cab_argument, cab_i, 1)
            if cab_char is "s" then
                set cab_options.slurp to yes
            else if cab_char is "r" then
                set cab_options.raw_output to yes
            else if cab_char is "c" then
                set cab_options.compact to yes
            else if cab_char is "e" then
                set cab_options.exit_status to yes
            else if cab_char is "R" then
                set cab_options.raw_input to yes
            else if cab_char is "n" then
                set cab_options.null_input to yes
            else if cab_char is "h" then
                set cab_options.help to yes
            else if cab_char is "V" or cab_char is "v" then
                set cab_options.version to yes
            else
                set cab_options.errors to push(cab_options.errors, "unknown option '-" + cab_char + "'")
            end
            set cab_i to cab_i + 1
        end
        give back cab_options
    end

    to cli_parse_args(cpa_arguments)
        import jq_cli
        set cpa_options to jq_cli.cli_default_options()
        set cpa_i to 0
        set cpa_end to no
        while cpa_i < length(cpa_arguments)
            set cpa_arg to cpa_arguments[cpa_i]
            if cpa_end is yes then
                set cpa_options.positionals to push(cpa_options.positionals, cpa_arg)
            else if cpa_arg is "--" then
                set cpa_end to yes
            else if cpa_arg is "--slurp" then
                set cpa_options.slurp to yes
            else if cpa_arg is "--raw-output" then
                set cpa_options.raw_output to yes
            else if cpa_arg is "--compact-output" then
                set cpa_options.compact to yes
            else if cpa_arg is "--exit-status" then
                set cpa_options.exit_status to yes
            else if cpa_arg is "--raw-input" then
                set cpa_options.raw_input to yes
            else if cpa_arg is "--null-input" then
                set cpa_options.null_input to yes
            else if cpa_arg is "--help" then
                set cpa_options.help to yes
            else if cpa_arg is "--version" then
                set cpa_options.version to yes
            else if cpa_arg is "-" then
                set cpa_options.positionals to push(cpa_options.positionals, cpa_arg)
            else if text.starts_with(cpa_arg, "--") then
                set cpa_options.errors to push(cpa_options.errors, "unknown option '" + cpa_arg + "'")
            else if text.starts_with(cpa_arg, "-") and length(cpa_arg) > 1 then
                set cpa_options to jq_cli.cli_apply_short_bundle(cpa_options, cpa_arg)
            else
                set cpa_options.positionals to push(cpa_options.positionals, cpa_arg)
            end
            set cpa_i to cpa_i + 1
        end
        if length(cpa_options.positionals) > 0 then
            set cpa_options.filter to cpa_options.positionals[0]
            set cpa_options.files to jq_cli.cli_slice_from(cpa_options.positionals, 1)
        end
        give back cpa_options
    end

    to cli_help_text(cht_marker)
        give back CLI_APP_NAME + " " + CLI_APP_VERSION + " - streaming jq-compatible JSON query engine\n\nUsage:\n  rb run src/app-jq.rb [options] FILTER [FILE ...]\n\nOptions:\n  -s, --slurp           read the whole stream into one array before filtering\n  -r, --raw-output      write string results without JSON quotes\n  -c, --compact-output  accepted for compatibility; output is compact by default\n  -e, --exit-status     report jq-style status for the last result\n  -R, --raw-input       read each input line as a JSON string\n  -n, --null-input      run the filter once with null input\n  -h, --help            show this help\n  -V, --version         show the version\n\nFilters support path navigation, array/object constructors, pipes, commas,\nmap/select, reduce, variables, if/then/else, try/catch, arithmetic,\ncomparisons, and the standard jq builtins implemented by this engine.\n\nA FILE of '-' reads standard input. Without FILE, input is read from standard\ninput. Every JSON value in the stream is evaluated independently, so one bad\nNDJSON record does not discard the records around it."
    end

    to cli_version_text(cvt_marker)
        give back CLI_APP_NAME + " " + CLI_APP_VERSION
    end

    to cli_render_values(crv_values, crv_options)
        import jq_cli
        import jq_core
        if not is_list(crv_values) then
            give back {ok: no, lines: [], output: "", has_output: no, message: "values must be a list"}
        end
        set crv_finite to jq_core.jq_finite_error(crv_values)
        if crv_finite is not "" then
            give back {ok: no, lines: [], output: "", has_output: no, message: crv_finite}
        end
        set crv_max_values to jq_cli.cli_max_total_values(crv_options)
        if length(crv_values) > crv_max_values then
            give back {ok: no, lines: [], output: "", has_output: no, message: "output exceeds " + to_text(crv_max_values) + " values"}
        end
        set crv_max_output to jq_cli.cli_max_output_bytes(crv_options)
        set crv_max_total to jq_cli.cli_max_total_output_bytes(crv_options)
        set crv_lines to []
        set crv_used to 0
        set crv_i to 0
        while crv_i < length(crv_values)
            set crv_value to crv_values[crv_i]
            set crv_line to ""
            if crv_options.raw_output is yes and is_text(crv_value) then
                set crv_line to crv_value
            else
                set crv_line to json.stringify(crv_value)
            end
            set crv_line_bytes to jq_core.jq_text_bytes(crv_line)
            if crv_line_bytes < 0 then
                give back {ok: no, lines: [], output: "", has_output: no, message: "output is not valid UTF-8"}
            end
            if crv_line_bytes + 1 > crv_max_output then
                give back {ok: no, lines: [], output: "", has_output: no, message: "output exceeds " + to_text(crv_max_output) + " bytes"}
            end
            set crv_used to crv_used + crv_line_bytes + 1
            if crv_used > crv_max_total then
                give back {ok: no, lines: [], output: "", has_output: no, message: "total output exceeds " + to_text(crv_max_total) + " bytes"}
            end
            set crv_lines to push(crv_lines, crv_line)
            set crv_i to crv_i + 1
        end
        give back {ok: yes, lines: crv_lines, output: text.join(crv_lines, "\n"), has_output: length(crv_lines) > 0, message: ""}
    end

    to cli_eval_ast(cea_ast, cea_filter, cea_value, cea_source, cea_index)
        import jq_cli
        import jq_core
        import jq_eval
        set cea_eval to jq_eval.evaluate(cea_ast, cea_value)
        if cea_eval.ok is no then
            set cea_location to jq_core.jq_error_at(cea_filter, cea_eval.offset, cea_eval.message)
            give back {ok: no, values: [], error: {message: cea_location.message, offset: cea_location.offset, line: cea_location.line, column: cea_location.column, source: cea_source, index: cea_index}}
        end
        give back {ok: yes, values: cea_eval.values, error: nothing}
    end

    to cli_ingest_text(cit_text, cit_source, cit_options)
        import jq_cli
        import jq_core
        set cit_records to []
        set cit_errors to []
        if cit_options.raw_input is yes then
            set cit_max_chars to jq_cli.cli_safe_limit(cit_options.max_input_chars, CLI_MAX_INPUT_CHARS)
            if length(cit_text) > cit_max_chars then
                set cit_errors to push(cit_errors, {message: "raw input is larger than " + to_text(cit_max_chars) + " characters", offset: 0, line: 1, column: 1, source: cit_source, index: 0})
                give back {records: cit_records, errors: cit_errors}
            end
            set cit_utf8_error to jq_core.jq_utf8_error(cit_text, "raw input")
            if cit_utf8_error is not "" then
                set cit_errors to push(cit_errors, {message: cit_utf8_error, offset: 0, line: 1, column: 1, source: cit_source, index: 0})
                give back {records: cit_records, errors: cit_errors}
            end
            set cit_max_bytes to jq_cli.cli_safe_limit(cit_options.max_input_bytes, CLI_MAX_INPUT_BYTES)
            set cit_bytes to jq_core.jq_utf8_byte_length(cit_text)
            if cit_bytes < 0 then
                set cit_errors to push(cit_errors, {message: "raw input is not valid UTF-8", offset: 0, line: 1, column: 1, source: cit_source, index: 0})
                give back {records: cit_records, errors: cit_errors}
            end
            if cit_bytes > cit_max_bytes then
                set cit_errors to push(cit_errors, {message: "raw input is larger than " + to_text(cit_max_bytes) + " bytes", offset: 0, line: 1, column: 1, source: cit_source, index: 0})
                give back {records: cit_records, errors: cit_errors}
            end
            // Empty raw input has zero lines (jq -R emits no records), while a
            // single newline is one empty line. CR/LF are preserved verbatim
            // because jq -R strips only the terminating '\n'; callers that
            // want CRLF normalization must do it explicitly.
            if cit_text is not "" then
                set cit_max_records to jq_cli.cli_safe_limit(cit_options.max_raw_records, CLI_MAX_RAW_RECORDS)
                set cit_newlines to text.count(cit_text, "\n")
                set cit_records_count to cit_newlines + 1
                if cit_newlines > 0 and text.ends_with(cit_text, "\n") then
                    set cit_records_count to cit_newlines
                end
                if cit_records_count > cit_max_records then
                    set cit_errors to push(cit_errors, {message: "raw input has more than " + to_text(cit_max_records) + " records", offset: 0, line: 1, column: 1, source: cit_source, index: 0})
                    give back {records: cit_records, errors: cit_errors}
                end
                set cit_lines to text.split(cit_text, "\n")
                if text.ends_with(cit_text, "\n") and length(cit_lines) > 0 then
                    set cit_lines to jq_core.jq_drop_last(cit_lines)
                end
                set cit_offset to 0
                set cit_index to 0
                while cit_index < length(cit_lines)
                    set cit_line to cit_lines[cit_index]
                    set cit_line_bytes to jq_core.jq_utf8_byte_length(cit_line)
                    set cit_records to push(cit_records, {ok: yes, value: cit_line, index: cit_index, start: cit_offset, finish: cit_offset + cit_line_bytes, line: cit_index + 1, column: 1, message: "", source: cit_source})
                    set cit_offset to cit_offset + cit_line_bytes + 1
                    set cit_index to cit_index + 1
                end
            end
        else
            set cit_limit_error to jq_cli.cli_input_limit_error(cit_text, cit_source, cit_options)
            if cit_limit_error is not nothing then
                set cit_errors to push(cit_errors, cit_limit_error)
                give back {records: cit_records, errors: cit_errors}
            end
            set cit_parsed to jq_core.jq_parse_stream(cit_text)
            for each cit_record in cit_parsed.records
                set cit_records to push(cit_records, {ok: cit_record.ok, value: cit_record.value, index: cit_record.index, start: cit_record.start, finish: cit_record.finish, line: cit_record.line, column: cit_record.column, message: cit_record.message, source: cit_source})
            end
            for each cit_problem in cit_parsed.errors
                set cit_errors to push(cit_errors, {message: cit_problem.message, offset: cit_problem.offset, line: cit_problem.line, column: cit_problem.column, source: cit_source, index: length(cit_errors)})
            end
        end
        give back {records: cit_records, errors: cit_errors}
    end

    to cli_ingest_texts(cits_texts, cits_options)
        import jq_cli
        import jq_core
        set cits_records to []
        set cits_errors to []
        set cits_max_chars to CLI_MAX_TOTAL_INPUT_CHARS
        set cits_max_bytes to CLI_MAX_TOTAL_INPUT_BYTES
        set cits_max_files to CLI_MAX_INPUT_FILES
        if is_record(cits_options) then
            set cits_max_chars to jq_cli.cli_safe_limit(cits_options.max_total_input_chars, CLI_MAX_TOTAL_INPUT_CHARS)
            set cits_max_bytes to jq_cli.cli_safe_limit(cits_options.max_total_input_bytes, CLI_MAX_TOTAL_INPUT_BYTES)
            set cits_max_files to jq_cli.cli_safe_limit(cits_options.max_input_files, CLI_MAX_INPUT_FILES)
        end
        if length(cits_texts) > cits_max_files then
            set cits_errors to push(cits_errors, {message: "too many input files: " + to_text(length(cits_texts)) + " exceeds " + to_text(cits_max_files), offset: 0, line: 1, column: 1, source: "<args>", index: 0})
            give back {records: cits_records, errors: cits_errors}
        end
        set cits_total_chars to 0
        set cits_total_bytes to 0
        for each cits_input in cits_texts
            if length(cits_errors) is 0 then
                set cits_in_chars to length(cits_input.text)
                set cits_in_bytes to jq_core.jq_text_bytes(cits_input.text)
                if cits_in_bytes < 0 then
                    set cits_errors to push(cits_errors, {message: "input is not valid UTF-8", offset: 0, line: 1, column: 1, source: cits_input.name, index: length(cits_errors)})
                else if cits_total_chars + cits_in_chars > cits_max_chars then
                    set cits_errors to push(cits_errors, {message: "total input is larger than " + to_text(cits_max_chars) + " characters", offset: 0, line: 1, column: 1, source: cits_input.name, index: length(cits_errors)})
                else if cits_total_bytes + cits_in_bytes > cits_max_bytes then
                    set cits_errors to push(cits_errors, {message: "total input is larger than " + to_text(cits_max_bytes) + " bytes", offset: 0, line: 1, column: 1, source: cits_input.name, index: length(cits_errors)})
                else
                    set cits_total_chars to cits_total_chars + cits_in_chars
                    set cits_total_bytes to cits_total_bytes + cits_in_bytes
                    set cits_ingested to jq_cli.cli_ingest_text(cits_input.text, cits_input.name, cits_options)
                    set cits_records to chain(cits_records, cits_ingested.records)
                    set cits_errors to chain(cits_errors, cits_ingested.errors)
                end
            end
        end
        give back {records: cits_records, errors: cits_errors}
    end

    to cli_run_texts(crt_filter, crt_texts, crt_options)
        import jq_cli
        import jq_core
        import jq_filter
        set crt_result to jq_cli.cli_empty_result()
        set crt_result.options to crt_options
        set crt_compiled to jq_filter.jq_parse_filter(crt_filter)
        if crt_compiled.ok is no then
            set crt_location to jq_core.jq_error_at(crt_filter, crt_compiled.offset, crt_compiled.message)
            set crt_result.ok to no
            set crt_result.status to 3
            set crt_result.exit_status to 3
            set crt_result.errors to [{message: crt_location.message, offset: crt_location.offset, line: crt_location.line, column: crt_location.column, source: "<filter>", index: 0}]
            set crt_result.message to crt_location.message
            give back crt_result
        end
        set crt_ast to crt_compiled.ast
        set crt_values to []
        set crt_errors to []
        set crt_records to []
        set crt_max_values to jq_cli.cli_max_total_values(crt_options)
        if crt_options.null_input is yes then
            set crt_one to jq_cli.cli_eval_ast(crt_ast, crt_filter, nothing, "<null>", 0)
            if crt_one.ok is yes then
                if length(crt_values) + length(crt_one.values) > crt_max_values then
                    set crt_errors to push(crt_errors, {message: "evaluation produced more than " + to_text(crt_max_values) + " values across the stream", offset: 0, line: 1, column: 1, source: "<null>", index: length(crt_errors)})
                else
                    set crt_values to chain(crt_values, crt_one.values)
                end
            else
                set crt_errors to push(crt_errors, crt_one.error)
            end
            set crt_records to [{ok: yes, value: nothing, index: 0, start: 0, finish: 0, line: 1, column: 1, message: "", source: "<null>"}]
        else
            set crt_ingested to jq_cli.cli_ingest_texts(crt_texts, crt_options)
            set crt_records to crt_ingested.records
            set crt_errors to chain(crt_errors, crt_ingested.errors)
            if crt_options.slurp is yes then
                set crt_slurped to []
                for each crt_record in crt_records
                    if crt_record.ok is yes then
                        set crt_slurped to push(crt_slurped, crt_record.value)
                    end
                end
                set crt_one to jq_cli.cli_eval_ast(crt_ast, crt_filter, crt_slurped, "<slurp>", 0)
                if crt_one.ok is yes then
                    if length(crt_values) + length(crt_one.values) > crt_max_values then
                        set crt_errors to push(crt_errors, {message: "evaluation produced more than " + to_text(crt_max_values) + " values across the stream", offset: 0, line: 1, column: 1, source: "<slurp>", index: length(crt_errors)})
                    else
                        set crt_values to chain(crt_values, crt_one.values)
                    end
                else
                    set crt_errors to push(crt_errors, crt_one.error)
                end
            else
                set crt_i to 0
                set crt_stop to no
                while crt_i < length(crt_records) and crt_stop is no
                    set crt_record to crt_records[crt_i]
                    if crt_record.ok is yes then
                        set crt_one to jq_cli.cli_eval_ast(crt_ast, crt_filter, crt_record.value, crt_record.source, crt_record.index)
                        if crt_one.ok is yes then
                            if length(crt_values) + length(crt_one.values) > crt_max_values then
                                set crt_errors to push(crt_errors, {message: "evaluation produced more than " + to_text(crt_max_values) + " values across the stream", offset: 0, line: 1, column: 1, source: crt_record.source, index: length(crt_errors)})
                                set crt_stop to yes
                            else
                                set crt_values to chain(crt_values, crt_one.values)
                            end
                        else
                            set crt_errors to push(crt_errors, crt_one.error)
                        end
                    end
                    set crt_i to crt_i + 1
                end
            end
        end
        set crt_rendered to jq_cli.cli_render_values(crt_values, crt_options)
        set crt_result.values to crt_values
        if crt_rendered.ok is yes then
            set crt_result.lines to crt_rendered.lines
            set crt_result.output to crt_rendered.output
            set crt_result.has_output to crt_rendered.has_output
        else
            set crt_result.lines to []
            set crt_result.output to ""
            set crt_result.has_output to no
            set crt_errors to push(crt_errors, {message: crt_rendered.message, offset: 0, line: 1, column: 1, source: "<output>", index: length(crt_errors)})
        end
        set crt_result.errors to crt_errors
        set crt_result.records to crt_records
        if length(crt_errors) > 0 then
            set crt_result.ok to no
            set crt_result.status to 5
            set crt_result.exit_status to 5
            set crt_result.message to crt_errors[0].message
        else if crt_options.exit_status is yes then
            if length(crt_values) is 0 then
                set crt_result.status to 4
            else
                set crt_last to crt_values[length(crt_values) - 1]
                if crt_last is nothing or crt_last is no then
                    set crt_result.status to 1
                else
                    set crt_result.status to 0
                end
            end
            set crt_result.exit_status to crt_result.status
        else
            set crt_result.status to 0
            set crt_result.exit_status to 0
        end
        give back crt_result
    end

    to cli_collect_inputs(cci_files, cci_stdin, cci_options)
        import jq_cli
        import jq_core
        set cci_texts to []
        set cci_errors to []
        set cci_max_chars to CLI_MAX_TOTAL_INPUT_CHARS
        set cci_max_bytes to CLI_MAX_TOTAL_INPUT_BYTES
        set cci_max_files to CLI_MAX_INPUT_FILES
        if is_record(cci_options) then
            set cci_max_chars to jq_cli.cli_safe_limit(cci_options.max_total_input_chars, CLI_MAX_TOTAL_INPUT_CHARS)
            set cci_max_bytes to jq_cli.cli_safe_limit(cci_options.max_total_input_bytes, CLI_MAX_TOTAL_INPUT_BYTES)
            set cci_max_files to jq_cli.cli_safe_limit(cci_options.max_input_files, CLI_MAX_INPUT_FILES)
        end
        if length(cci_files) > cci_max_files then
            set cci_errors to push(cci_errors, {message: "too many input files: " + to_text(length(cci_files)) + " exceeds " + to_text(cci_max_files), offset: 0, line: 1, column: 1, source: "<args>", index: 0})
            give back {texts: cci_texts, errors: cci_errors}
        end
        set cci_total_chars to 0
        set cci_total_bytes to 0
        if length(cci_files) is 0 then
            set cci_stdin_error to jq_cli.cli_input_limit_error(cci_stdin, "<stdin>", cci_options)
            if cci_stdin_error is not nothing then
                set cci_stdin_error.index to length(cci_errors)
                set cci_errors to push(cci_errors, cci_stdin_error)
            else
                set cci_in_bytes to jq_core.jq_text_bytes(cci_stdin)
                if cci_in_bytes < 0 then
                    set cci_errors to push(cci_errors, {message: "input is not valid UTF-8", offset: 0, line: 1, column: 1, source: "<stdin>", index: 0})
                else if length(cci_stdin) > cci_max_chars then
                    set cci_errors to push(cci_errors, {message: "total input is larger than " + to_text(cci_max_chars) + " characters", offset: 0, line: 1, column: 1, source: "<stdin>", index: 0})
                else if cci_in_bytes > cci_max_bytes then
                    set cci_errors to push(cci_errors, {message: "total input is larger than " + to_text(cci_max_bytes) + " bytes", offset: 0, line: 1, column: 1, source: "<stdin>", index: 0})
                else
                    set cci_texts to push(cci_texts, {name: "<stdin>", text: cci_stdin})
                end
            end
        else
            for each cci_file in cci_files
                if length(cci_errors) is 0 then
                    set cci_name to cci_file
                    if cci_file is "-" then
                        set cci_name to "<stdin>"
                    end
                    set cci_text_candidate to ""
                    set cci_have to no
                    if cci_file is "-" then
                        set cci_dash_error to jq_cli.cli_input_limit_error(cci_stdin, "<stdin>", cci_options)
                        if cci_dash_error is not nothing then
                            set cci_dash_error.index to length(cci_errors)
                            set cci_errors to push(cci_errors, cci_dash_error)
                        else
                            set cci_text_candidate to cci_stdin
                            set cci_have to yes
                        end
                    else
                        set cci_read to jq_cli.cli_read_file_bounded(cci_file, cci_options)
                        if cci_read.ok is no then
                            set cci_errors to push(cci_errors, {message: cci_read.message, offset: 0, line: 1, column: 1, source: cci_file, index: length(cci_errors)})
                        else
                            set cci_text_candidate to cci_read.text
                            set cci_have to yes
                        end
                    end
                    if cci_have is yes then
                        set cci_in_chars to length(cci_text_candidate)
                        set cci_in_bytes to jq_core.jq_text_bytes(cci_text_candidate)
                        if cci_in_bytes < 0 then
                            set cci_errors to push(cci_errors, {message: "input is not valid UTF-8", offset: 0, line: 1, column: 1, source: cci_name, index: length(cci_errors)})
                        else if cci_total_chars + cci_in_chars > cci_max_chars then
                            set cci_errors to push(cci_errors, {message: "total input is larger than " + to_text(cci_max_chars) + " characters", offset: 0, line: 1, column: 1, source: cci_name, index: length(cci_errors)})
                        else if cci_total_bytes + cci_in_bytes > cci_max_bytes then
                            set cci_errors to push(cci_errors, {message: "total input is larger than " + to_text(cci_max_bytes) + " bytes", offset: 0, line: 1, column: 1, source: cci_name, index: length(cci_errors)})
                        else
                            set cci_total_chars to cci_total_chars + cci_in_chars
                            set cci_total_bytes to cci_total_bytes + cci_in_bytes
                            set cci_texts to push(cci_texts, {name: cci_name, text: cci_text_candidate})
                        end
                    end
                end
            end
        end
        give back {texts: cci_texts, errors: cci_errors}
    end

    to cli_needs_stdin(cns_arguments)
        import jq_cli
        set cns_options to jq_cli.cli_parse_args(cns_arguments)
        if cns_options.help is yes or cns_options.version is yes then
            give back no
        end
        if length(cns_options.errors) > 0 or cns_options.filter is "" then
            give back no
        end
        if cns_options.null_input is yes then
            give back no
        end
        if length(cns_options.files) is 0 then
            give back yes
        end
        for each cns_file in cns_options.files
            if cns_file is "-" then
                give back yes
            end
        end
        give back no
    end

    to cli_run_command(crc_arguments, crc_stdin)
        import jq_cli
        if not is_text(crc_stdin) then
            set crc_stdin to ""
        end
        set crc_options to jq_cli.cli_parse_args(crc_arguments)
        set crc_result to jq_cli.cli_empty_result()
        set crc_result.options to crc_options
        if crc_options.help is yes then
            set crc_result.output to jq_cli.cli_help_text(0)
            set crc_result.has_output to yes
            give back crc_result
        end
        if crc_options.version is yes then
            set crc_result.output to jq_cli.cli_version_text(0)
            set crc_result.has_output to yes
            give back crc_result
        end
        if length(crc_options.errors) > 0 then
            set crc_errors to []
            for each crc_message in crc_options.errors
                set crc_errors to push(crc_errors, {message: crc_message, offset: 0, line: 1, column: 1, source: "<options>", index: length(crc_errors)})
            end
            set crc_result.ok to no
            set crc_result.status to 2
            set crc_result.exit_status to 2
            set crc_result.errors to crc_errors
            set crc_result.message to crc_options.errors[0]
            give back crc_result
        end
        if crc_options.filter is "" then
            set crc_result.ok to no
            set crc_result.status to 2
            set crc_result.exit_status to 2
            set crc_result.errors to [{message: "missing filter expression", offset: 0, line: 1, column: 1, source: "<options>", index: 0}]
            set crc_result.message to "missing filter expression"
            give back crc_result
        end
        set crc_inputs to {texts: [], errors: []}
        if crc_options.null_input is no then
            set crc_inputs to jq_cli.cli_collect_inputs(crc_options.files, crc_stdin, crc_options)
        end
        set crc_run to jq_cli.cli_run_texts(crc_options.filter, crc_inputs.texts, crc_options)
        if length(crc_inputs.errors) > 0 then
            set crc_run.errors to chain(crc_run.errors, crc_inputs.errors)
            set crc_run.ok to no
            set crc_run.status to 5
            set crc_run.exit_status to 5
            set crc_run.message to crc_inputs.errors[0].message
        end
        give back crc_run
    end

    to cli_run_bytes(crb_filter, crb_raw, crb_options)
        import jq_cli
        import jq_core
        if crb_options is nothing then
            set crb_options to jq_cli.cli_default_options()
        end
        set crb_result to jq_cli.cli_empty_result()
        set crb_result.options to crb_options
        set crb_max_bytes to jq_cli.cli_max_input_bytes(crb_options)
        if is_list(crb_raw) and length(crb_raw) > crb_max_bytes then
            set crb_message to "byte input is larger than " + to_text(crb_max_bytes) + " bytes"
            set crb_result.ok to no
            set crb_result.status to 5
            set crb_result.exit_status to 5
            set crb_result.errors to [{message: crb_message, offset: 0, line: 1, column: 1, source: "<bytes>", index: 0}]
            set crb_result.message to crb_message
            give back crb_result
        end
        set crb_parsed to jq_core.jq_parse_bytes(crb_raw)
        if crb_parsed.ok is no then
            set crb_result.ok to no
            set crb_result.status to 5
            set crb_result.exit_status to 5
            set crb_result.errors to [{message: crb_parsed.message, offset: crb_parsed.offset, line: 1, column: 1, source: "<bytes>", index: 0}]
            set crb_result.message to crb_parsed.message
            give back crb_result
        end
        give back jq_cli.cli_run_texts(crb_filter, [{name: "<bytes>", text: crb_parsed.text}], crb_options)
    end

    to run_filter(rf_filter, rf_input)
        import jq_cli
        import jq_core
        import jq_filter
        import jq_eval
        set rf_finite to jq_core.jq_finite_error(rf_input)
        if rf_finite is not "" then
            give back {ok: no, values: [], message: rf_finite, offset: 0, line: 1, column: 1}
        end
        set rf_compiled to jq_filter.jq_parse_filter(rf_filter)
        if rf_compiled.ok is no then
            set rf_compiled_location to jq_core.jq_error_at(rf_filter, rf_compiled.offset, rf_compiled.message)
            give back {ok: no, values: [], message: rf_compiled_location.message, offset: rf_compiled_location.offset, line: rf_compiled_location.line, column: rf_compiled_location.column}
        end
        set rf_evaluated to jq_eval.evaluate(rf_compiled.ast, rf_input)
        if rf_evaluated.ok is no then
            set rf_eval_location to jq_core.jq_error_at(rf_filter, rf_evaluated.offset, rf_evaluated.message)
            give back {ok: no, values: [], message: rf_eval_location.message, offset: rf_eval_location.offset, line: rf_eval_location.line, column: rf_eval_location.column}
        end
        give back rf_evaluated
    end

    to run_json(rj_filter, rj_text)
        import jq_cli
        import jq_core
        set rj_parsed to jq_core.jq_parse_json(rj_text)
        if rj_parsed.ok is no then
            give back {ok: no, values: [], message: rj_parsed.message, offset: rj_parsed.offset}
        end
        give back jq_cli.run_filter(rj_filter, rj_parsed.value)
    end

    to run_stream(rs_filter, rs_text)
        import jq_cli
        give back jq_cli.cli_run_texts(rs_filter, [{name: "<stream>", text: rs_text}], jq_cli.cli_default_options())
    end

    to cli_read_stream_limits(crs_handle, crs_max_chars, crs_max_bytes)
        import jq_cli
        import jq_core
        if crs_handle is nothing then
            give back {ok: no, text: "", message: "cannot read standard input: no stream handle"}
        end
        // Delegate to the handle-pinned reader (see YQ-002): regular handles
        // read through their own pinned descriptor with pre/post identity
        // checks; non-regular handles use the already-open handle directly.
        give back jq_core.jq_read_stream_exact_limits(crs_handle, crs_max_chars, crs_max_bytes)
    end

    to cli_read_stdin_limits(crsl_max_chars, crsl_max_bytes)
        import jq_cli
        set crsl_handle to nothing
        try
            set crsl_handle to files.open_lines("/dev/stdin")
        catch error of Error crsl_open_error
            give back {ok: no, text: "", message: "cannot read standard input: " + crsl_open_error.message}
        end
        if crsl_handle is nothing then
            give back {ok: no, text: "", message: "cannot read standard input: no stream handle"}
        end
        set crsl_result to jq_cli.cli_read_stream_limits(crsl_handle, crsl_max_chars, crsl_max_bytes)
        try
            files.close(crsl_handle)
        catch error
        end
        give back crsl_result
    end

    to cli_read_stdin_bounded()
        give back jq_cli.cli_read_stdin_limits(CLI_MAX_INPUT_CHARS, CLI_MAX_INPUT_BYTES)
    end

    to main(mna_arguments)
        import jq_cli
        set mna_stdin to ""
        set mna_read_error to ""
        if jq_cli.cli_needs_stdin(mna_arguments) is yes then
            set mna_stdin_res to jq_cli.cli_read_stdin_bounded()
            if mna_stdin_res.ok is yes then
                set mna_stdin to mna_stdin_res.text
            else
                set mna_read_error to mna_stdin_res.message
            end
        end
        set mna_result to jq_cli.cli_empty_result()
        if mna_read_error is not "" then
            set mna_result.ok to no
            set mna_result.status to 5
            set mna_result.exit_status to 5
            set mna_result.message to mna_read_error
            set mna_result.errors to [{message: mna_read_error, offset: 0, line: 1, column: 1, source: "<stdin>", index: 0}]
        else
            set mna_result to jq_cli.cli_run_command(mna_arguments, mna_stdin)
        end
        if mna_result.has_output is yes then
            say mna_result.output
        end
        for each mna_error in mna_result.errors
            console.error(CLI_APP_NAME + ": " + mna_error.message)
        end
        give back mna_result
    end

    export all
end
