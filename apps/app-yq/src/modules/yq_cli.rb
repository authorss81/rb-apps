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

module YqCli
    constant YC_APP_NAME to "app-yq"
    constant YC_APP_VERSION to "0.1.0"
    constant YC_MAX_INPUT_CHARS to 16777216
    constant YC_MAX_INPUT_BYTES to 16777216

    to yc_empty_result()
        give back {ok: yes, output: "", has_output: no, values: [], docs: [], errors: [], status: 0, exit_status: 0, expression: "", mutated: no, inplace: no, files: [], options: {}, message: ""}
    end

    to yc_default_options()
        give back {inplace: no, output_format: "", input_format: "", backup: no, backup_suffix: ".bak", merge: no, overwrite: no, exit_status: no, slurp: no, null_input: no, raw_output: no, compact: no, no_doc_separators: no, strict: yes, atomic: yes, help: no, version: no, expression: "", files: [], positionals: [], errors: [], indent: 2, max_input_chars: YC_MAX_INPUT_CHARS}
    end

    to yc_norm_format(yf_value)
        import yq_engine
        give back yq_engine.ye_normalize_format(yf_value)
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
        set f5_stop to length(f5_text)
        while f5_stop > 0
            set f5_ch to text.slice(f5_text, f5_stop - 1, 1)
            if f5_ch is "\n" or f5_ch is "\r" then
                set f5_stop to f5_stop - 1
            else
                break
            end
        end
        give back text.slice(f5_text, 0, f5_stop)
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
                    set f8_options.indent to to_number(f8_rest)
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
                if f9_name is "--inplace" or f9_name is "--in-place" or f9_name is "--write-in-place" then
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
                        set f9_options.backup_suffix to f9_value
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
                        set f9_options.indent to to_number(f9_value)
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
                        set f9_options.indent to to_number(f9_value2)
                    end
                end
            else if text.starts_with(f9_arg, "-o=") then
                set f9_options to yq_cli.yc_set_output_format(f9_options, text.slice(f9_arg, 3, length(f9_arg) - 3), "-o")
            else if text.starts_with(f9_arg, "-I=") then
                set f9_options.indent to to_number(text.slice(f9_arg, 3, length(f9_arg) - 3))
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
        give back YC_APP_NAME + " " + YC_APP_VERSION + " - query and edit YAML, JSON and XML documents\n\nUsage:\n  rb run src/app-yq.rb [options] EXPRESSION [FILE ...]\n\nOptions:\n  -i, --inplace              rewrite each FILE in place through an atomic rename\n  -o, --output-format FORMAT output yaml, json or xml\n      --input-format FORMAT  parse input as yaml, json or xml\n  -j, --json-output          shorthand for --output-format json\n  -y, --yaml-output          shorthand for --output-format yaml\n  -x, --xml-output           shorthand for --output-format xml\n      --merge                recursively merge input documents\n      --overwrite            let later input documents replace earlier values\n      --backup               keep FILE.bak before an in-place rewrite\n      --backup-suffix SUFFIX set the backup suffix (default .bak)\n  -r, --raw-output           write text results without quoting\n  -s, --slurp                evaluate one array holding every input document\n  -n, --null-input           evaluate once with null instead of reading input\n  -e, --exit-status          report 1 for false/null, 4 for no results, 5 for errors\n  -N, --no-doc-separators    omit --- separators between YAML documents\n  -h, --help                 show this help\n  -V, --version              show the version\n\nExpressions support jq path navigation, pipes, commas, constructors, select,\nmap, reduce, arithmetic and comparisons. Assignment (=, |=, +=, -=, *=, /=,\n//=) and del(...) update documents. A FILE of '-' reads standard input; with no\nFILE the tool reads standard input."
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

    to yc_collect_inputs(f13_files, f13_stdin, f13_options)
        import yq_cli
        set f13_inputs to []
        set f13_errors to []
        if length(f13_files) is 0 then
            if length(f13_stdin) > f13_options.max_input_chars then
                set f13_errors to push(f13_errors, {message: "standard input is larger than " + to_text(f13_options.max_input_chars) + " characters", line: 1, column: 1, source: "<stdin>", index: 0})
            else
                set f13_inputs to push(f13_inputs, {name: "<stdin>", text: f13_stdin})
            end
        else
            for each f13_file in f13_files
                if f13_file is "-" then
                    if length(f13_stdin) > f13_options.max_input_chars then
                        set f13_errors to push(f13_errors, {message: "standard input is larger than " + to_text(f13_options.max_input_chars) + " characters", line: 1, column: 1, source: "<stdin>", index: length(f13_errors)})
                    else
                        set f13_inputs to push(f13_inputs, {name: "<stdin>", text: f13_stdin})
                    end
                else
                    set f13_content to nothing
                    try
                        set f13_content to files.read(f13_file)
                    catch error of Error f13_problem
                        set f13_errors to push(f13_errors, {message: "cannot read '" + f13_file + "': " + f13_problem.message, line: 1, column: 1, source: f13_file, index: length(f13_errors)})
                    end
                    if f13_content is not nothing then
                        if length(f13_content) > f13_options.max_input_chars then
                            set f13_errors to push(f13_errors, {message: "input '" + f13_file + "' is larger than " + to_text(f13_options.max_input_chars) + " characters", line: 1, column: 1, source: f13_file, index: length(f13_errors)})
                        else
                            set f13_inputs to push(f13_inputs, {name: f13_file, text: f13_content})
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
                set f15_values to chain(f15_values, f15_one.values)
                if f15_one.mutated is yes then
                    set f15_mutated to yes
                end
            end
            set f15_i to f15_i + 1
        end
        give back {ok: length(f15_errors) is 0, values: f15_values, errors: f15_errors, mutated: f15_mutated}
    end

    to yc_render(f16_values, f16_format, f16_options)
        import yq_cli
        import yq_engine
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

    to yc_write_inplace(yw_path, yw_original, yw_content, yw_options)
        import yq_cli
        if yw_content is yw_original then
            give back {ok: yes, changed: no, message: ""}
        end
        set yw_tmp to yw_path + ".yq.tmp"
        set yw_counter to 0
        while files.exists(yw_tmp) and yw_counter < 100
            set yw_tmp to yw_path + ".yq.tmp." + to_text(yw_counter)
            set yw_counter to yw_counter + 1
        end
        if files.exists(yw_tmp) then
            give back {ok: no, changed: no, message: "cannot find an unused temporary path next to '" + yw_path + "'"}
        end
        try
            if files.exists(yw_path) then
                files.copy(yw_path, yw_tmp)
            else
                files.write(yw_tmp, "")
            end
            files.write(yw_tmp, yw_content)
            if yw_options.backup is yes then
                set yw_backup to yw_path + yw_options.backup_suffix
                if files.exists(yw_backup) then
                    files.delete(yw_backup)
                end
                files.copy(yw_path, yw_backup)
            end
            files.rename(yw_tmp, yw_path)
        catch error of Error yw_problem
            if files.exists(yw_tmp) then
                files.delete(yw_tmp)
            end
            give back {ok: no, changed: no, message: "cannot write '" + yw_path + "': " + yw_problem.message}
        end
        give back {ok: yes, changed: yes, message: ""}
    end

    to yc_run_inplace(yi_expression, yi_inputs, yi_options)
        import yq_cli
        import yq_engine
        set yi_result to yq_cli.yc_empty_result()
        set yi_result.options to yi_options
        set yi_result.expression to yi_expression
        set yi_result.inplace to yes
        set yi_result.files to yi_options.files
        set yi_values to []
        set yi_errors to []
        set yi_mutated to no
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
                else
                    set yi_render to yq_cli.yc_render(yi_run.values, yi_format, yi_options)
                    if yi_render.ok is no then
                        set yi_errors to chain(yi_errors, yi_render.errors)
                    else
                        set yi_content to yi_render.output
                        if yi_content is not "" then
                            if text.ends_with(yi_content, "\n") is no then
                                set yi_content to yi_content + "\n"
                            end
                        end
                        set yi_write to yq_cli.yc_write_inplace(yi_input.name, yi_input.text, yi_content, yi_options)
                        if yi_write.ok is no then
                            set yi_errors to push(yi_errors, {message: yi_write.message, line: 1, column: 1, source: yi_input.name, index: length(yi_errors)})
                        else if yi_write.changed is yes then
                            set yi_mutated to yes
                        end
                    end
                end
            end
            set yi_i to yi_i + 1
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
            set f20_inplace to yq_cli.yc_run_inplace(f20_options.expression, f20_collected, f20_options)
            set f20_inplace.errors to chain(f20_inplace.errors, f20_input_errors)
            if length(f20_input_errors) > 0 then
                set f20_inplace.ok to no
                set f20_inplace.status to 5
                set f20_inplace.exit_status to 5
                set f20_inplace.message to f20_input_errors[0].message
            end
            give back f20_inplace
        end
        set f20_docs to []
        set f20_errors to chain([], f20_input_errors)
        set f20_any_mutated to no
        set f20_i to 0
        while f20_i < length(f20_collected)
            set f20_parsed to yq_engine.ye_parse_text(f20_collected[f20_i].text, f20_options.input_format, f20_collected[f20_i].name)
            if f20_parsed.ok is no then
                set f20_errors to chain(f20_errors, f20_parsed.errors)
            else
                set f20_docs to chain(f20_docs, f20_parsed.docs)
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
        if yr_render.ok is no and yr_fmt is "xml" then
            set yr_render to yq_cli.yc_render(yr_run.values, "yaml", yr_options)
        end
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
            try
                set mc_stdin to files.read("/dev/stdin")
            catch error of Error mc_problem
                set mc_read_error to "cannot read standard input: " + mc_problem.message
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
