import app_delta_util
import app_delta_diff
import app_delta_render
import app_delta_stream

module AppDeltaCli

    to dc_default_options()
        give back {help: no, version: no, list_themes: no, raw: no, mode: "auto", width: 100, width_explicit: no, theme: "auto", color: "auto", paging: "auto", rows: 24, tabs: 4, highlight: yes, line_numbers: "both", stream: "auto", file_index: 0, hunk_index: 0, paths: [], tty: "auto", max_bytes: 67108864, errors: []}
    end

    to dc_set_mode(options, value)
        set sm_mode to text.lowercase(text.trim(app_delta_util.du_text(value)))
        if sm_mode is "side" or sm_mode is "side-by-side" or sm_mode is "sbs" then
            set options.mode to "side"
        else if sm_mode is "unified" or sm_mode is "normal" then
            set options.mode to "unified"
        else if sm_mode is "auto" then
            set options.mode to "auto"
        else
            set options.errors to push(options.errors, "unknown layout: " + app_delta_util.du_sanitize(sm_mode))
        end
        give back options
    end

    to dc_apply_env_width(options, env)
        if options.width_explicit is yes then
            give back options
        end
        set ew_columns to app_delta_util.du_positive_int(env.columns)
        if ew_columns is not nothing then
            set options.width to app_delta_util.du_clamp(ew_columns, 20, 400)
        end
        give back options
    end

    to dc_parse_args(arguments)
        set pa_options to dc_default_options()
        set pa_index to 0
        set pa_end_options to no
        while pa_index < length(arguments)
            set pa_argument to app_delta_util.du_text(arguments[pa_index])
            if pa_end_options is yes then
                set pa_options.paths to push(pa_options.paths, pa_argument)
                set pa_index to pa_index + 1
            else if pa_argument is "--" then
                set pa_end_options to yes
                set pa_index to pa_index + 1
            else if pa_argument is "-h" or pa_argument is "--help" then
                set pa_options.help to yes
                set pa_index to pa_index + 1
            else if pa_argument is "-V" or pa_argument is "--version" then
                set pa_options.version to yes
                set pa_index to pa_index + 1
            else if pa_argument is "--list-themes" then
                set pa_options.list_themes to yes
                set pa_index to pa_index + 1
            else if pa_argument is "-s" or pa_argument is "--side-by-side" or pa_argument is "--sbs" then
                set pa_options.mode to "side"
                set pa_index to pa_index + 1
            else if pa_argument is "-u" or pa_argument is "--unified" then
                set pa_options.mode to "unified"
                set pa_index to pa_index + 1
            else if pa_argument is "--mode" then
                if pa_index + 1 >= length(arguments) then
                    set pa_options.errors to push(pa_options.errors, "--mode needs side, unified or auto")
                    set pa_index to pa_index + 1
                else
                    set pa_options to dc_set_mode(pa_options, arguments[pa_index + 1])
                    set pa_index to pa_index + 2
                end
            else if text.starts_with(pa_argument, "--mode=") then
                set pa_options to dc_set_mode(pa_options, text.slice(pa_argument, 7, length(pa_argument) - 7))
                set pa_index to pa_index + 1
            else if pa_argument is "--raw" or pa_argument is "--raw-diff" then
                set pa_options.raw to yes
                set pa_options.color to "never"
                set pa_options.paging to "never"
                set pa_index to pa_index + 1
            else if pa_argument is "--no-highlight" or pa_argument is "--plain" then
                set pa_options.highlight to no
                set pa_index to pa_index + 1
            else if pa_argument is "--highlight" then
                set pa_options.highlight to yes
                set pa_index to pa_index + 1
            else if pa_argument is "--width" then
                if pa_index + 1 >= length(arguments) then
                    set pa_options.errors to push(pa_options.errors, "--width needs a number")
                    set pa_index to pa_index + 1
                else
                    set pa_width to app_delta_util.du_positive_int(arguments[pa_index + 1])
                    if pa_width is nothing then
                        set pa_options.errors to push(pa_options.errors, "--width needs a positive number")
                    else
                        set pa_options.width to app_delta_util.du_clamp(pa_width, 20, 400)
                        set pa_options.width_explicit to yes
                    end
                    set pa_index to pa_index + 2
                end
            else if text.starts_with(pa_argument, "--width=") then
                set pa_width to app_delta_util.du_positive_int(text.slice(pa_argument, 8, length(pa_argument) - 8))
                if pa_width is nothing then
                    set pa_options.errors to push(pa_options.errors, "--width needs a positive number")
                else
                    set pa_options.width to app_delta_util.du_clamp(pa_width, 20, 400)
                    set pa_options.width_explicit to yes
                end
                set pa_index to pa_index + 1
            else if pa_argument is "--rows" then
                if pa_index + 1 >= length(arguments) then
                    set pa_options.errors to push(pa_options.errors, "--rows needs a number")
                    set pa_index to pa_index + 1
                else
                    set pa_rows to app_delta_util.du_positive_int(arguments[pa_index + 1])
                    if pa_rows is nothing then
                        set pa_options.errors to push(pa_options.errors, "--rows needs a positive number")
                    else
                        set pa_options.rows to pa_rows
                    end
                    set pa_index to pa_index + 2
                end
            else if text.starts_with(pa_argument, "--rows=") then
                set pa_rows to app_delta_util.du_positive_int(text.slice(pa_argument, 7, length(pa_argument) - 7))
                if pa_rows is nothing then
                    set pa_options.errors to push(pa_options.errors, "--rows needs a positive number")
                else
                    set pa_options.rows to pa_rows
                end
                set pa_index to pa_index + 1
            else if pa_argument is "--tabs" then
                if pa_index + 1 >= length(arguments) then
                    set pa_options.errors to push(pa_options.errors, "--tabs needs a number")
                    set pa_index to pa_index + 1
                else
                    set pa_tabs to app_delta_util.du_positive_int(arguments[pa_index + 1])
                    if pa_tabs is nothing or pa_tabs > 16 then
                        set pa_options.errors to push(pa_options.errors, "--tabs must be 1-" + to_text(16))
                    else
                        set pa_options.tabs to pa_tabs
                    end
                    set pa_index to pa_index + 2
                end
            else if text.starts_with(pa_argument, "--tabs=") then
                set pa_tabs to app_delta_util.du_positive_int(text.slice(pa_argument, 7, length(pa_argument) - 7))
                if pa_tabs is nothing or pa_tabs > 16 then
                    set pa_options.errors to push(pa_options.errors, "--tabs must be 1-" + to_text(16))
                else
                    set pa_options.tabs to pa_tabs
                end
                set pa_index to pa_index + 1
            else if pa_argument is "--file" then
                if pa_index + 1 >= length(arguments) then
                    set pa_options.errors to push(pa_options.errors, "--file needs a number")
                    set pa_index to pa_index + 1
                else
                    set pa_file to app_delta_util.du_positive_int(arguments[pa_index + 1])
                    if pa_file is nothing then
                        set pa_options.errors to push(pa_options.errors, "--file needs a positive number")
                    else
                        set pa_options.file_index to pa_file - 1
                    end
                    set pa_index to pa_index + 2
                end
            else if text.starts_with(pa_argument, "--file=") then
                set pa_file to app_delta_util.du_positive_int(text.slice(pa_argument, 7, length(pa_argument) - 7))
                if pa_file is nothing then
                    set pa_options.errors to push(pa_options.errors, "--file needs a positive number")
                else
                    set pa_options.file_index to pa_file - 1
                end
                set pa_index to pa_index + 1
            else if pa_argument is "--hunk" then
                if pa_index + 1 >= length(arguments) then
                    set pa_options.errors to push(pa_options.errors, "--hunk needs a number")
                    set pa_index to pa_index + 1
                else
                    set pa_hunk to app_delta_util.du_positive_int(arguments[pa_index + 1])
                    if pa_hunk is nothing then
                        set pa_options.errors to push(pa_options.errors, "--hunk needs a positive number")
                    else
                        set pa_options.hunk_index to pa_hunk - 1
                    end
                    set pa_index to pa_index + 2
                end
            else if text.starts_with(pa_argument, "--hunk=") then
                set pa_hunk to app_delta_util.du_positive_int(text.slice(pa_argument, 7, length(pa_argument) - 7))
                if pa_hunk is nothing then
                    set pa_options.errors to push(pa_options.errors, "--hunk needs a positive number")
                else
                    set pa_options.hunk_index to pa_hunk - 1
                end
                set pa_index to pa_index + 1
            else if pa_argument is "--theme" then
                if pa_index + 1 >= length(arguments) then
                    set pa_options.errors to push(pa_options.errors, "--theme needs a value")
                    set pa_index to pa_index + 1
                else
                    set pa_options.theme to arguments[pa_index + 1]
                    set pa_index to pa_index + 2
                end
            else if text.starts_with(pa_argument, "--theme=") then
                set pa_options.theme to text.slice(pa_argument, 8, length(pa_argument) - 8)
                set pa_index to pa_index + 1
            else if pa_argument is "--color" then
                if pa_index + 1 < length(arguments) then
                    set pc_mode to text.lowercase(text.trim(app_delta_util.du_text(arguments[pa_index + 1])))
                    if pc_mode is "auto" or pc_mode is "always" or pc_mode is "never" or pc_mode is "16" or pc_mode is "256" or pc_mode is "truecolor" then
                        set pa_options.color to pc_mode
                        set pa_index to pa_index + 2
                    else
                        set pa_options.color to "auto"
                        set pa_index to pa_index + 1
                    end
                else
                    set pa_options.color to "auto"
                    set pa_index to pa_index + 1
                end
            else if text.starts_with(pa_argument, "--color=") then
                set pa_options.color to text.lowercase(text.slice(pa_argument, 8, length(pa_argument) - 8))
                set pa_index to pa_index + 1
            else if pa_argument is "--paging" then
                if pa_index + 1 < length(arguments) then
                    set pp_mode to text.lowercase(text.trim(app_delta_util.du_text(arguments[pa_index + 1])))
                    if pp_mode is "auto" or pp_mode is "always" or pp_mode is "never" then
                        set pa_options.paging to pp_mode
                        set pa_index to pa_index + 2
                    else
                        set pa_options.paging to "auto"
                        set pa_index to pa_index + 1
                    end
                else
                    set pa_options.paging to "auto"
                    set pa_index to pa_index + 1
                end
            else if text.starts_with(pa_argument, "--paging=") then
                set pa_options.paging to text.lowercase(text.slice(pa_argument, 9, length(pa_argument) - 9))
                set pa_index to pa_index + 1
            else if pa_argument is "--no-line-numbers" or pa_argument is "--no-numbers" then
                set pa_options.line_numbers to "none"
                set pa_index to pa_index + 1
            else if pa_argument is "--line-numbers" or pa_argument is "--numbers" then
                if pa_index + 1 < length(arguments) then
                    set pn_mode to text.lowercase(text.trim(app_delta_util.du_text(arguments[pa_index + 1])))
                    if pn_mode is "both" or pn_mode is "all" or pn_mode is "old" or pn_mode is "new" or pn_mode is "none" or pn_mode is "off" then
                        set pa_options.line_numbers to pn_mode
                        set pa_index to pa_index + 2
                    else
                        set pa_options.line_numbers to "both"
                        set pa_index to pa_index + 1
                    end
                else
                    set pa_options.line_numbers to "both"
                    set pa_index to pa_index + 1
                end
            else if text.starts_with(pa_argument, "--line-numbers=") then
                set pa_options.line_numbers to text.lowercase(text.slice(pa_argument, 15, length(pa_argument) - 15))
                set pa_index to pa_index + 1
            else if text.starts_with(pa_argument, "--numbers=") then
                set pa_options.line_numbers to text.lowercase(text.slice(pa_argument, 10, length(pa_argument) - 10))
                set pa_index to pa_index + 1
            else if pa_argument is "--stream" then
                set pa_options.stream to "always"
                set pa_index to pa_index + 1
            else if pa_argument is "--no-stream" then
                set pa_options.stream to "never"
                set pa_index to pa_index + 1
            else if text.starts_with(pa_argument, "--stream=") then
                set pa_options.stream to text.lowercase(text.slice(pa_argument, 9, length(pa_argument) - 9))
                set pa_index to pa_index + 1
            else if pa_argument is "--max-bytes" then
                if pa_index + 1 >= length(arguments) then
                    set pa_options.errors to push(pa_options.errors, "--max-bytes needs a number")
                    set pa_index to pa_index + 1
                else
                    set pa_max to app_delta_util.du_positive_int(arguments[pa_index + 1])
                    if pa_max is nothing then
                        set pa_options.errors to push(pa_options.errors, "--max-bytes needs a positive number")
                    else
                        set pa_options.max_bytes to pa_max
                    end
                    set pa_index to pa_index + 2
                end
            else if text.starts_with(pa_argument, "--max-bytes=") then
                set pa_max to app_delta_util.du_positive_int(text.slice(pa_argument, 12, length(pa_argument) - 12))
                if pa_max is nothing then
                    set pa_options.errors to push(pa_options.errors, "--max-bytes needs a positive number")
                else
                    set pa_options.max_bytes to pa_max
                end
                set pa_index to pa_index + 1
            else if pa_argument is "--tty" then
                set pa_options.tty to "yes"
                set pa_index to pa_index + 1
            else if pa_argument is "--no-tty" then
                set pa_options.tty to "no"
                set pa_index to pa_index + 1
            else if text.starts_with(pa_argument, "-") and pa_argument is not "-" then
                set pa_options.errors to push(pa_options.errors, "unknown option: " + app_delta_util.du_sanitize(pa_argument))
                set pa_index to pa_index + 1
            else
                set pa_options.paths to push(pa_options.paths, pa_argument)
                set pa_index to pa_index + 1
            end
        end
        if pa_options.color is not "auto" and pa_options.color is not "always" and pa_options.color is not "never" and pa_options.color is not "16" and pa_options.color is not "256" and pa_options.color is not "truecolor" then
            set pa_options.errors to push(pa_options.errors, "invalid color mode: " + app_delta_util.du_sanitize(pa_options.color))
        end
        if pa_options.paging is not "auto" and pa_options.paging is not "always" and pa_options.paging is not "never" then
            set pa_options.errors to push(pa_options.errors, "invalid paging mode: " + app_delta_util.du_sanitize(pa_options.paging))
        end
        if pa_options.line_numbers is not "both" and pa_options.line_numbers is not "old" and pa_options.line_numbers is not "new" and pa_options.line_numbers is not "none" and pa_options.line_numbers is not "all" and pa_options.line_numbers is not "off" then
            set pa_options.errors to push(pa_options.errors, "invalid line-number mode: " + app_delta_util.du_sanitize(pa_options.line_numbers))
        end
        if pa_options.stream is not "auto" and pa_options.stream is not "always" and pa_options.stream is not "never" then
            set pa_options.errors to push(pa_options.errors, "invalid stream mode: " + app_delta_util.du_sanitize(pa_options.stream))
        end
        if pa_options.theme is not nothing and text.lowercase(text.trim(app_delta_util.du_text(pa_options.theme))) is not "auto" then
            if app_delta_util.du_known_theme(text.lowercase(text.trim(app_delta_util.du_text(pa_options.theme)))) is no then
                set pa_options.errors to push(pa_options.errors, "unknown theme: " + app_delta_util.du_sanitize(app_delta_util.du_text(pa_options.theme)))
            end
        end
        give back pa_options
    end

    to dc_help_text()
        give back "app-delta" + " " + "1.0.0" + " - side-by-side git diff pager with syntax highlighting\n\nUsage:\n  git diff | rb run src/app-delta.rb [options]\n  rb run src/app-delta.rb [options] DIFF_FILE\n\nOptions:\n  -s, --side-by-side          render two columns (default on a wide terminal)\n  -u, --unified               render a single unified column\n      --mode LAYOUT           auto, side or unified\n      --width N               total output width (default 100 or COLUMNS)\n      --theme NAME            auto (default), ansi-dark, ansi-light, monokai,\n                              dracula, solarized-dark, solarized-light, github,\n                              github-light\n      --color[=MODE]          auto, always, never, 16, 256 or truecolor\n      --paging[=MODE]         auto, always or never\n      --rows N                viewer rows per page (default 24)\n      --tabs N                expand tabs to N columns (default 4, max 16)\n      --raw                   print the input diff byte-for-byte for piping\n      --no-highlight          disable syntax highlighting\n      --line-numbers[=MODE]   both (default), old, new or none\n      --no-line-numbers       hide both line-number gutters\n      --stream[=MODE]         auto, always or never; bounded diff streaming\n      --file N                start at file N (1-based, interactive viewer)\n      --hunk N                start at hunk N (1-based, interactive viewer)\n      --max-bytes N           refuse inputs larger than N bytes\n      --tty, --no-tty         override terminal detection\n      --list-themes           print supported themes\n  -h, --help                  show this help\n  -V, --version               show the version\n\nKeys in the interactive viewer:\n  j/n/]   next hunk        k/p/[   previous hunk\n  f       next file        b       previous file\n  g/G     first/last hunk  space   next page\n  q       quit (blank line or EOF also quits)\n\nRaw mode writes the input byte-for-byte, preserves CRLF and trailing newlines,\nand adds no ANSI escapes of its own; escape sequences already present in the\ninput are preserved. When stdout is not a terminal the app prints plain unified\noutput unless a layout is explicitly requested. See README.md and\ndocs/ledger/app-delta.md."
    end

    to dc_load_input(file_path, options)
        if file_path is not "-" then
            if files.exists(file_path) is no then
                give back {ok: no, path: file_path, content: "", raw: "", size: 0, crlf: no, message: "no such file: " + app_delta_util.du_sanitize(file_path)}
            end
        end
        set li_content to ""
        try
            if file_path is "-" then
                set li_content to files.read("/dev/stdin")
            else
                set li_content to files.read(file_path)
            end
        catch error of Error li_problem
            set li_problem_text to text.lowercase(app_delta_util.du_text(li_problem.message))
            if text.contains(li_problem_text, "utf-8") or text.contains(li_problem_text, "utf8") then
                give back {ok: no, path: file_path, content: "", raw: "", size: 0, crlf: no, message: "input " + app_delta_util.du_sanitize(file_path) + " is not valid UTF-8 and cannot be paged"}
            end
            give back {ok: no, path: file_path, content: "", raw: "", size: 0, crlf: no, message: "cannot read " + app_delta_util.du_sanitize(file_path) + ": " + app_delta_util.du_sanitize(li_problem.message)}
        end
        set li_check to app_delta_util.du_binary_check(li_content)
        if options.max_bytes > 0 and li_check.size > options.max_bytes then
            give back {ok: no, path: file_path, content: "", raw: "", size: li_check.size, crlf: no, message: "input " + app_delta_util.du_sanitize(file_path) + " is " + to_text(li_check.size) + " bytes, above the " + to_text(options.max_bytes) + " byte limit"}
        end
        if li_check.binary is yes then
            give back {ok: no, path: file_path, content: "", raw: "", size: li_check.size, crlf: no, message: "input " + app_delta_util.du_sanitize(file_path) + " looks binary (" + li_check.reason + "); pipe a textual unified diff instead"}
        end
        give back {ok: yes, path: file_path, content: li_content, raw: li_content, size: li_check.size, crlf: text.contains(li_content, "\r\n"), message: ""}
    end

    to dc_resolve_mode(options, tty)
        if options.mode is "side" then
            give back "side"
        end
        if options.mode is "unified" then
            give back "unified"
        end
        if tty is yes and options.width >= 80 then
            give back "side"
        end
        give back "unified"
    end

    to dc_process(content, options, env, tty)
        if options.raw is yes then
            give back {ok: yes, output: content, files: [], status: 0, message: "", profile: "none", theme: nothing, mode: "raw", width: options.width, crlf: text.contains(content, "\r\n")}
        end
        set pr_options to dc_apply_env_width(options, env)
        set pr_profile to app_delta_util.du_color_profile(pr_options.color, env, tty)
        set pr_theme_name to app_delta_util.du_resolve_theme(pr_options.theme, env)
        set pr_theme to app_delta_util.du_theme_palette(pr_theme_name)
        set pr_mode to dc_resolve_mode(pr_options, tty)
        set pr_parsed to app_delta_diff.dd_parse_diff(content)
        if pr_parsed.ok is no then
            give back {ok: no, output: "", files: [], status: 1, message: pr_parsed.message, profile: pr_profile, theme: pr_theme, mode: pr_mode, width: pr_options.width, crlf: pr_parsed.crlf}
        end
        set pr_options.mode to pr_mode
        set pr_lines to app_delta_render.dr_render(pr_parsed.files, pr_options, pr_theme, pr_profile)
        set pr_output to ""
        if length(pr_lines) > 0 then
            set pr_output to text.join(pr_lines, "\n") + "\n"
        end
        give back {ok: yes, output: pr_output, files: pr_parsed.files, status: 0, message: "", profile: pr_profile, theme: pr_theme, mode: pr_mode, width: pr_options.width, crlf: pr_parsed.crlf}
    end

    to dc_stream_process(lines, options, env, tty)
        set sp_options to dc_apply_env_width(options, env)
        set sp_profile to app_delta_util.du_color_profile(sp_options.color, env, tty)
        set sp_theme_name to app_delta_util.du_resolve_theme(sp_options.theme, env)
        set sp_theme to app_delta_util.du_theme_palette(sp_theme_name)
        set sp_mode to dc_resolve_mode(sp_options, tty)
        set sp_options.mode to sp_mode
        set sp_state to app_delta_stream.ds_new(sp_options, sp_theme, sp_profile)
        set sp_lines to []
        for each sp_line in lines
            set sp_feed to app_delta_stream.ds_feed(sp_state, sp_line)
            set sp_state to sp_feed.state
            for each sp_text in sp_feed.lines
                append("sp_lines", sp_text)
            end
            if sp_options.max_bytes > 0 and sp_state.bytes > sp_options.max_bytes then
                give back {ok: no, output: "", lines: sp_lines, state: sp_state, report: app_delta_stream.ds_report(sp_state), status: 1, message: "input is above the " + to_text(sp_options.max_bytes) + " byte limit", profile: sp_profile, theme: sp_theme, mode: sp_mode, width: sp_options.width}
            end
        end
        set sp_finish to app_delta_stream.ds_finish(sp_state)
        set sp_state to sp_finish.state
        for each sp_tail in sp_finish.lines
            append("sp_lines", sp_tail)
        end
        set sp_output to ""
        if length(sp_lines) > 0 then
            set sp_output to text.join(sp_lines, "\n") + "\n"
        end
        give back {ok: yes, output: sp_output, lines: sp_lines, state: sp_state, report: app_delta_stream.ds_report(sp_state), status: 0, message: "", profile: sp_profile, theme: sp_theme, mode: sp_mode, width: sp_options.width}
    end

    to dc_stream_print(lines)
        for each sp_line in lines
            print(sp_line + "\n")
        end
        give back nothing
    end

    to dc_stream_run(paths, options, env, tty)
        set sr_options to dc_apply_env_width(options, env)
        set sr_profile to app_delta_util.du_color_profile(sr_options.color, env, tty)
        set sr_theme_name to app_delta_util.du_resolve_theme(sr_options.theme, env)
        set sr_theme to app_delta_util.du_theme_palette(sr_theme_name)
        set sr_mode to dc_resolve_mode(sr_options, tty)
        set sr_options.mode to sr_mode
        set sr_state to app_delta_stream.ds_new(sr_options, sr_theme, sr_profile)
        for each sr_path in paths
            if sr_path is not "-" and files.exists(sr_path) is no then
                give back {ok: no, status: 1, message: "no such file: " + app_delta_util.du_sanitize(sr_path), report: app_delta_stream.ds_report(sr_state)}
            end
            set sr_lines to []
            if sr_path is "-" then
                set sr_blank_run to 0
                set sr_done to no
                while sr_done is no
                    set sr_raw to ""
                    set sr_read_ok to yes
                    try
                        set sr_raw to input()
                    catch error
                        set sr_read_ok to no
                    end
                    if sr_read_ok is no then
                        set sr_done to yes
                    else if sr_raw is "" then
                        set sr_blank_run to sr_blank_run + 1
                        if sr_blank_run >= 4096 then
                            set sr_done to yes
                        end
                    else
                        set sr_flush to 0
                        while sr_flush < sr_blank_run
                            append("sr_lines", "")
                            set sr_flush to sr_flush + 1
                        end
                        set sr_blank_run to 0
                        append("sr_lines", sr_raw)
                    end
                end
            else
                set sr_lines to files.lines(sr_path)
            end
            for each sr_line in sr_lines
                set sr_feed to app_delta_stream.ds_feed(sr_state, sr_line)
                set sr_state to sr_feed.state
                dc_stream_print(sr_feed.lines)
                if sr_options.max_bytes > 0 and sr_state.bytes > sr_options.max_bytes then
                    give back {ok: no, status: 1, message: "input " + app_delta_util.du_sanitize(sr_path) + " is above the " + to_text(sr_options.max_bytes) + " byte limit", report: app_delta_stream.ds_report(sr_state)}
                end
            end
        end
        set sr_finish to app_delta_stream.ds_finish(sr_state)
        set sr_state to sr_finish.state
        dc_stream_print(sr_finish.lines)
        give back {ok: yes, status: 0, message: "", report: app_delta_stream.ds_report(sr_state)}
    end

    to dc_main(arguments)
        set mn_env to app_delta_util.du_env()
        set mn_options to dc_parse_args(arguments)
        if mn_options.help is yes then
            say dc_help_text()
            give back {ok: yes, status: 0, message: ""}
        end
        if mn_options.version is yes then
            say "app-delta" + " " + "1.0.0"
            give back {ok: yes, status: 0, message: ""}
        end
        if mn_options.list_themes is yes then
            for each mn_theme_name in app_delta_util.du_theme_names()
                say mn_theme_name
            end
            give back {ok: yes, status: 0, message: ""}
        end
        if length(mn_options.errors) > 0 then
            for each mn_problem in mn_options.errors
                console.error("Error: " + app_delta_util.du_sanitize(mn_problem))
            end
            console.error("Try '" + "app-delta" + " --help' for usage.")
            give back {ok: no, status: 2, message: "invalid command line"}
        end
        set mn_tty to app_delta_util.du_resolve_tty(mn_options.tty)
        set mn_paths to mn_options.paths
        if length(mn_paths) is 0 then
            set mn_paths to ["-"]
        end
        if mn_options.raw is no then
            set mn_stream_run to no
            if mn_options.stream is "always" then
                set mn_stream_run to yes
            else if mn_options.stream is "auto" and length(mn_paths) is 1 and mn_paths[0] is "-" then
                set mn_stream_run to yes
            end
            if mn_stream_run is yes then
                set mn_streamed to dc_stream_run(mn_paths, mn_options, mn_env, mn_tty)
                if mn_streamed.ok is no then
                    console.error("Error: " + app_delta_util.du_sanitize(mn_streamed.message))
                    give back {ok: no, status: 1, message: mn_streamed.message}
                end
                give back {ok: yes, status: 0, message: ""}
            end
        end
        set mn_content to ""
        set mn_had_error to no
        set mn_error_message to ""
        for each mn_path in mn_paths
            set mn_loaded to dc_load_input(mn_path, mn_options)
            if mn_loaded.ok is no then
                console.error("Error: " + app_delta_util.du_sanitize(mn_loaded.message))
                set mn_had_error to yes
                set mn_error_message to mn_loaded.message
            else
                if mn_options.raw is no and mn_content is not "" then
                    if text.ends_with(mn_content, "\n") is no then
                        set mn_content to mn_content + "\n"
                    end
                end
                set mn_content to mn_content + mn_loaded.content
            end
        end
        if mn_had_error is yes then
            give back {ok: no, status: 1, message: mn_error_message}
        end
        set mn_result to dc_process(mn_content, mn_options, mn_env, mn_tty)
        if mn_result.ok is no then
            console.error("Error: " + app_delta_util.du_sanitize(mn_result.message))
            give back {ok: no, status: 1, message: mn_result.message}
        end
        set mn_paging to app_delta_util.du_paging_enabled(mn_options.paging, mn_tty)
        if mn_options.raw is yes then
            print mn_result.output
        else if mn_paging is yes and length(mn_result.files) > 0 then
            set mn_options.mode to mn_result.mode
            app_delta_render.dr_run_viewer(mn_result.files, mn_options, mn_result.theme, mn_result.profile)
        else if mn_result.output is not "" then
            print mn_result.output
        end
        give back {ok: yes, status: 0, message: ""}
    end

    export all
end
