test "fuzzy matching finds subsequences and reports positions"
    import app_fzf_core
    set result to app_fzf_core.fz_fuzzy_match("abc", "a_b_c")
    expect result.matched to be yes
    expect result.positions to be [0, 2, 4]
    expect result.span to be 5
    set missing to app_fzf_core.fz_fuzzy_match("abc", "acb")
    expect missing.matched to be no
    set empty to app_fzf_core.fz_fuzzy_match("", "anything")
    expect empty.matched to be yes
    expect empty.score to be 0
end
test "fuzzy matching is case-insensitive until the query has uppercase"
    import app_fzf_core
    expect app_fzf_core.fz_fuzzy_match("abc", "ABC").matched to be yes
    expect app_fzf_core.fz_fuzzy_match("Abc", "abc").matched to be no
    expect app_fzf_core.fz_fuzzy_match("Abc", "Abc").matched to be yes
end
test "consecutive and boundary matches score above scattered matches"
    import app_fzf_core
    set tight to app_fzf_core.fz_fuzzy_match("app", "app.rb")
    set loose to app_fzf_core.fz_fuzzy_match("app", "a_p_p.rb")
    expect tight.matched to be yes
    expect loose.matched to be yes
    expect tight.score > loose.score to be yes
    set boundary to app_fzf_core.fz_fuzzy_match("rb", "app.rb")
    expect boundary.score > 0 to be yes
end
test "query parser splits terms and understands negation exact prefix and suffix"
    import app_fzf_core
    set parsed to app_fzf_core.fz_parse_query("foo !bar 'baz' ^src main$")
    expect length(parsed.terms) to be 5
    expect parsed.terms[0].text to be "foo"
    expect parsed.terms[0].mode to be "fuzzy"
    expect parsed.terms[1].negate to be yes
    expect parsed.terms[1].text to be "bar"
    expect parsed.terms[2].mode to be "exact"
    expect parsed.terms[2].text to be "baz"
    expect parsed.terms[3].mode to be "prefix"
    expect parsed.terms[4].mode to be "suffix"
    expect length(app_fzf_core.fz_parse_query("   ").terms) to be 0
end
test "filter applies positive and negative terms and keeps stable order"
    import app_fzf_core
    set items to ["src/app.rb", "src/app_test.rb", "test/app.rb", "docs/app.md"]
    set result to app_fzf_core.fz_filter(items, "app ^src !docs")
    expect length(result) to be 2
    expect result[0].item to be "src/app.rb"
    expect result[1].item to be "src/app_test.rb"
    set exact to app_fzf_core.fz_filter(items, "'app.rb")
    expect length(exact) to be 2
    set equal to app_fzf_core.fz_filter(items, "^docs/app.md$")
    expect length(equal) to be 1
    expect equal[0].item to be "docs/app.md"
end
test "highlight wraps only matched positions"
    import app_fzf_core
    set plain to app_fzf_core.fz_highlight("abc", [1], no)
    expect plain to be "abc"
    set colored to app_fzf_core.fz_highlight("abc", [1], yes)
    expect text.contains(colored, bytes.text([27]) + "[1;33m") to be yes
    expect text.contains(colored, bytes.text([27]) + "[0m") to be yes
    expect text.contains(colored, "b") to be yes
end
test "preview reads files with line numbers and a start line"
    import app_fzf_core
    set path to "tests/app_fzf_preview.txt"
    files.write(path, "alpha\nbeta\ngamma\ndelta\n")
    set options to {preview: yes, preview_lines: 2, preview_width: 30, preview_offset: 0, preview_numbers: yes}
    set preview to app_fzf_core.fz_render_preview(path, options)
    expect text.contains(preview, "alpha") to be yes
    expect text.contains(preview, "beta") to be yes
    expect text.contains(preview, "gamma") to be no
    set at_line to app_fzf_core.fz_render_preview(path + ":3", options)
    expect text.contains(at_line, "gamma") to be yes
    expect text.contains(at_line, "delta") to be yes
    set missing to app_fzf_core.fz_render_preview("no-such-file", options)
    expect text.contains(missing, "no-such-file") to be yes
    files.delete(path)
end
test "preview lists directories and supports text previews"
    import app_fzf_core
    set options to {preview: yes, preview_lines: 20, preview_width: 40, preview_offset: 0, preview_numbers: yes}
    set listing to app_fzf_core.fz_render_preview("tests", options)
    expect text.contains(listing, "app-fzf_test.rb") to be yes
    set textual to app_fzf_core.fz_render_preview("one\ntwo\nthree", options)
    expect text.contains(textual, "one") to be yes
    expect text.contains(textual, "two") to be yes
end
test "selection toggles select-all and clear with ordered output"
    import app_fzf_core
    set state to app_fzf_core.fz_initial_state(["alpha", "beta", "gamma"], {multi: yes}, [])
    set state to app_fzf_core.fz_apply_key(state, "tab")
    expect app_fzf_core.fz_selection_count(state) to be 1
    expect app_fzf_core.fz_selected_items(state) to be ["alpha"]
    set state to app_fzf_core.fz_apply_key(state, "down")
    set state to app_fzf_core.fz_apply_key(state, "tab")
    expect app_fzf_core.fz_selected_items(state) to be ["alpha", "beta"]
    set state to app_fzf_core.fz_apply_key(state, "tab")
    expect app_fzf_core.fz_selected_items(state) to be ["alpha"]
    set state to app_fzf_core.fz_apply_key(state, "ctrl-a")
    expect app_fzf_core.fz_selection_count(state) to be 3
    set state to app_fzf_core.fz_apply_key(state, "ctrl-d")
    expect app_fzf_core.fz_selection_count(state) to be 0
end
test "key handling edits the query and clamps navigation"
    import app_fzf_core
    set state to app_fzf_core.fz_initial_state(["alpha", "beta", "gamma"], {multi: yes}, [])
    set state to app_fzf_core.fz_apply_key(state, "b")
    expect state.query to be "b"
    set state to app_fzf_core.fz_apply_key(state, "e")
    expect state.query to be "be"
    set state to app_fzf_core.fz_apply_key(state, "backspace")
    expect state.query to be "b"
    set state to app_fzf_core.fz_apply_key(state, "ctrl-u")
    expect state.query to be ""
    set state to app_fzf_core.fz_apply_key(state, "down")
    expect state.cursor to be 1
    set state to app_fzf_core.fz_apply_key(state, "end")
    expect state.cursor to be 2
    set state to app_fzf_core.fz_apply_key(state, "down")
    expect state.cursor to be 2
end
test "bindings parse expand placeholders and execute shell commands"
    import app_fzf_core
    set binding to app_fzf_core.fz_parse_binding("ctrl-y:execute(echo {+})")
    expect binding.ok to be yes
    expect binding.key to be "ctrl-y"
    expect binding.action to be "execute"
    expect binding.command to be "echo {+}"
    set state to app_fzf_core.fz_initial_state(["alpha", "beta"], {multi: yes}, [])
    set state to app_fzf_core.fz_apply_key(state, "tab")
    set state to app_fzf_core.fz_apply_key(state, "down")
    set state to app_fzf_core.fz_apply_key(state, "tab")
    set state.bindings to [binding]
    set state to app_fzf_core.fz_apply_key(state, "ctrl-y")
    expect state.action to be "execute"
    expect text.contains(state.command, "'alpha' 'beta'") to be yes
    expect app_fzf_core.fz_final_output(state) to be state.command
end
test "cli filters input files and prints query and matches"
    import app_fzf_core
    set path to "tests/app_fzf_cli.txt"
    files.write(path, "src/app.rb\nsrc/app_test.rb\ndocs/app.md\n")
    set result to app_fzf_core.fz_run(["--filter", "app ^src !test", "--input", path])
    expect result.ok to be yes
    expect result.output to be "src/app.rb"
    set query to app_fzf_core.fz_run(["--filter", "app", "--print-query", "--input", path])
    expect text.starts_with(query.output, "app\n") to be yes
    set help to app_fzf_core.fz_run(["--help"])
    expect help.ok to be yes
    expect text.contains(help.output, "app-fzf") to be yes
    set version to app_fzf_core.fz_run(["--version"])
    expect version.output to be "app-fzf 0.1.0"
    set missing to app_fzf_core.fz_run(["--filter", "x"])
    expect missing.ok to be no
    files.delete(path)
end
test "rendering includes query cursor selection and preview"
    import app_fzf_core
    set options to {multi: yes, preview: yes, width: 90, height: 14, header: "demo"}
    set state to app_fzf_core.fz_initial_state(["alpha", "beta", "gamma"], options, [])
    set state to app_fzf_core.fz_apply_key(state, "tab")
    set screen to app_fzf_core.fz_render(state)
    expect text.contains(screen, "demo") to be yes
    expect text.contains(screen, "[x] alpha") to be yes
    expect text.contains(screen, "> ") to be yes
    for each line in text.split(screen, "\n")
        expect length(line) <= 90 to be yes
    end
    set state.show_help to yes
    set help_screen to app_fzf_core.fz_render(state)
    expect text.contains(help_screen, "Keys:") to be yes
end
test "query parser handles escapes negation only and trailing space"
    import app_fzf_core
    set only to app_fzf_core.fz_parse_query("!   ")
    expect length(only.terms) to be 0
    set negated to app_fzf_core.fz_parse_query("-foo")
    expect negated.terms[0].negate to be yes
    expect negated.terms[0].text to be "foo"
    set spaced to app_fzf_core.fz_parse_query("'two words' \"other words\"")
    expect spaced.terms[0].text to be "two words"
    expect spaced.terms[0].mode to be "exact"
    expect spaced.terms[1].text to be "other words"
    set escaped to app_fzf_core.fz_parse_query("foo\\ bar")
    expect escaped.terms[0].text to be "foo bar"
    set trailing to app_fzf_core.fz_parse_query("foo   ")
    expect length(trailing.terms) to be 1
    expect trailing.terms[0].text to be "foo"
end
test "sorting honors score length index and explicit modes"
    import app_fzf_core
    set items to ["bbb", "a", "cc"]
    set by_index to app_fzf_core.fz_filter(items, "")
    expect by_index[0].item to be "bbb"
    expect by_index[2].item to be "cc"
    set by_score to app_fzf_core.fz_resort(by_index, "score")
    expect by_score[0].item to be "a"
    expect by_score[1].item to be "cc"
    expect by_score[2].item to be "bbb"
    set reverse to app_fzf_core.fz_resort(by_score, "reverse")
    expect reverse[0].item to be "bbb"
    expect reverse[2].item to be "a"
    set restored to app_fzf_core.fz_resort(reverse, "index")
    expect restored[0].item to be "bbb"
    expect restored[2].item to be "cc"
end
test "single selection replaces previous item"
    import app_fzf_core
    set state to app_fzf_core.fz_initial_state(["alpha", "beta"], {multi: no}, [])
    set state to app_fzf_core.fz_apply_key(state, "tab")
    expect app_fzf_core.fz_selected_items(state) to be ["alpha"]
    set state to app_fzf_core.fz_apply_key(state, "down")
    set state to app_fzf_core.fz_apply_key(state, "tab")
    expect app_fzf_core.fz_selected_items(state) to be ["beta"]
end
test "state toggles preview help sort scroll and word deletion"
    import app_fzf_core
    set state to app_fzf_core.fz_initial_state(["alpha", "beta"], {multi: yes}, [])
    set state to app_fzf_core.fz_apply_key(state, "ctrl-r")
    expect state.sort_mode to be "index"
    set state to app_fzf_core.fz_apply_key(state, "ctrl-r")
    expect state.sort_mode to be "reverse"
    set state to app_fzf_core.fz_apply_key(state, "ctrl-r")
    expect state.sort_mode to be "score"
    set state to app_fzf_core.fz_apply_key(state, "?")
    expect state.show_help to be yes
    set state to app_fzf_core.fz_apply_key(state, "?")
    expect state.show_help to be no
    set state to app_fzf_core.fz_apply_key(state, "ctrl-/")
    expect state.preview to be no
    set state to app_fzf_core.fz_apply_key(state, "ctrl-/")
    expect state.preview to be yes
    set state to app_fzf_core.fz_apply_key(state, "ctrl-e")
    expect state.preview_offset to be 1
    set state to app_fzf_core.fz_apply_key(state, "ctrl-y")
    expect state.preview_offset to be 0
    set state to app_fzf_core.fz_apply_key(state, "ab c")
    expect state.query to be "ab c"
    set state to app_fzf_core.fz_apply_key(state, "ctrl-w")
    expect state.query to be "ab"
    set state to app_fzf_core.fz_apply_key(state, "ctrl-u")
    expect state.query to be ""
    set state to app_fzf_core.fz_apply_key(state, "ctrl-q")
    expect text.contains(state.message, "Unknown key") to be yes
end
test "binding normalization parsing and validation"
    import app_fzf_core
    expect app_fzf_core.fz_normalize_key(" Control-Y ") to be "ctrl-y"
    expect app_fzf_core.fz_normalize_key("RETURN") to be "enter"
    expect app_fzf_core.fz_normalize_key("shift-tab") to be "btab"
    expect app_fzf_core.fz_normalize_key("PageDown") to be "pgdn"
    expect app_fzf_core.fz_normalize_key("Delete") to be "del"
    expect app_fzf_core.fz_normalize_key("spacebar") to be "space"
    expect app_fzf_core.fz_normalize_key("c-x") to be "ctrl-x"
    expect app_fzf_core.fz_normalize_key("Escape") to be "esc"
    expect app_fzf_core.fz_parse_binding("").ok to be no
    expect app_fzf_core.fz_parse_binding("ctrl-y:").ok to be no
    expect app_fzf_core.fz_parse_binding(":execute(x)").ok to be no
    expect app_fzf_core.fz_parse_binding("ctrl-y:nope(x)").ok to be no
    set bare to app_fzf_core.fz_parse_binding("ctrl-y:execute")
    expect bare.ok to be yes
    expect bare.command to be ""
    set parsed to app_fzf_core.fz_parse_bindings(["ctrl-y:execute(echo hi)", "bad"])
    expect length(parsed.bindings) to be 1
    expect length(parsed.errors) to be 1
    expect app_fzf_core.fz_binding_for(parsed.bindings, "CTRL-Y").key to be "ctrl-y"
end
test "template expansion covers every documented placeholder"
    import app_fzf_core
    set state to app_fzf_core.fz_initial_state(["alpha", "beta"], {multi: yes}, [])
    set state to app_fzf_core.fz_apply_key(state, "tab")
    set state to app_fzf_core.fz_apply_key(state, "down")
    set state to app_fzf_core.fz_apply_key(state, "tab")
    set state.query to "app"
    set template to app_fzf_core.fz_ph("+") + "|" + app_fzf_core.fz_ph("+r") + "|" + app_fzf_core.fz_ph("r") + "|" + app_fzf_core.fz_ph("") + "|" + app_fzf_core.fz_ph("q") + "|" + app_fzf_core.fz_ph("qr") + "|" + app_fzf_core.fz_ph("n") + "|" + app_fzf_core.fz_ph("index") + "|" + app_fzf_core.fz_ph("0") + "|" + app_fzf_core.fz_ph("1") + "|" + app_fzf_core.fz_ph("2") + "|" + app_fzf_core.fz_ph("9")
    set expanded to app_fzf_core.fz_expand_template(template, state)
    expect text.contains(expanded, "'alpha' 'beta'") to be yes
    expect text.contains(expanded, "alpha beta") to be yes
    expect text.contains(expanded, "|beta|") to be yes
    expect text.contains(expanded, "|'beta'|") to be yes
    expect text.contains(expanded, "|'app'|") to be yes
    expect text.contains(expanded, "|app|") to be yes
    expect text.contains(expanded, "|2|") to be yes
    expect text.contains(expanded, "|1|") to be yes
    expect text.contains(expanded, "|'alpha'|") to be yes
    expect text.contains(expanded, "|'beta'|") to be yes
    set quoted to app_fzf_core.fz_shell_quote("it's")
    expect text.starts_with(quoted, "'") to be yes
    expect text.ends_with(quoted, "'") to be yes
    expect text.contains(quoted, "'\\''") to be yes
end
test "preview options control line count offset and numbering"
    import app_fzf_core
    set path to "tests/app_fzf_preview_options.txt"
    files.write(path, "one\ntwo\nthree\nfour\nfive\n")
    set options to {preview: yes, preview_lines: 2, preview_width: 30, preview_offset: 2, preview_numbers: yes}
    set preview to app_fzf_core.fz_build_preview(path, options)
    expect length(preview) to be 2
    expect text.contains(preview[0], "three") to be yes
    expect text.contains(preview[1], "four") to be yes
    expect text.contains(preview[0], "3") to be yes
    set state_options to {multi: yes, preview: yes, width: 90, height: 20, preview_lines: 2, preview_offset: 2}
    set state to app_fzf_core.fz_initial_state([path], state_options, [])
    set screen to app_fzf_core.fz_render(state)
    expect text.contains(screen, "three") to be yes
    expect text.contains(screen, "five") to be no
    set no_numbers to {preview: yes, preview_lines: 2, preview_width: 30, preview_offset: 0, preview_numbers: no}
    set unnumbered to app_fzf_core.fz_build_preview(path, no_numbers)
    expect text.contains(unnumbered[0], "one") to be yes
    files.delete(path)
end
test "file helpers handle CRLF empty files and file line suffixes"
    import app_fzf_core
    set path to "tests/app_fzf_lines.txt"
    files.write(path, "alpha\r\nbeta\r\n")
    expect app_fzf_core.fz_read_lines(path) to be ["alpha", "beta"]
    files.write(path, "")
    expect app_fzf_core.fz_read_lines(path) to be []
    files.delete(path)
    set with_line to app_fzf_core.fz_split_file_line("src/app.rb:42")
    expect with_line.has_line to be yes
    expect with_line.path to be "src/app.rb"
    expect with_line.line to be 42
    set without_line to app_fzf_core.fz_split_file_line("src/app.rb")
    expect without_line.has_line to be no
    expect without_line.path to be "src/app.rb"
    set not_number to app_fzf_core.fz_split_file_line("src/app.rb:abc")
    expect not_number.has_line to be no
    expect app_fzf_core.fz_fit("abcdef", 3) to be "abc"
    expect app_fzf_core.fz_fit("a", 3) to be "a  "
    expect app_fzf_core.fz_fit_right("a", 3) to be "  a"
    expect app_fzf_core.fz_fit("abc", 0) to be ""
end
test "cli parses the full option surface and rejects bad values"
    import app_fzf_core
    set options to app_fzf_core.fz_parse_args(["--input=a.txt", "--query", "needle", "--filter", "x", "--bind", "ctrl-y:execute(echo hi)", "--no-multi", "--no-preview", "--preview-lines", "4", "--preview-offset", "2", "--header", "H", "--prompt", "P", "--width", "80", "--height", "20", "--color", "--print-query", "--print0", "--select-all", "--output", "out.txt", "--", "-literal"])
    expect options.input to be "a.txt"
    expect options.query to be "needle"
    expect options.filter to be "x"
    expect length(options.bind) to be 1
    expect options.multi to be no
    expect options.preview to be no
    expect options.preview_lines to be 4
    expect options.preview_offset to be 2
    expect options.header to be "H"
    expect options.prompt to be "P"
    expect options.width to be 80
    expect options.height to be 20
    expect options.color to be yes
    expect options.print_query to be yes
    expect options.print0 to be yes
    expect options.select_all to be yes
    expect options.output_file to be "out.txt"
    expect options.files to be ["-literal"]
    expect app_fzf_core.fz_parse_args(["--input"]).error to be "--input needs a value."
    expect app_fzf_core.fz_parse_args(["--bogus"]).error to be "Unknown option: --bogus"
    expect app_fzf_core.fz_parse_args(["--width", "10"]).error to be "--width needs a number of at least 20."
    expect app_fzf_core.fz_parse_args(["--height", "4"]).error to be "--height needs a number of at least 5."
    expect app_fzf_core.fz_parse_args(["--preview-lines", "-1"]).error to be "--preview-lines needs a non-negative number."
end
test "cli writes output files and supports nul separated results"
    import app_fzf_core
    set input to "tests/app_fzf_output_input.txt"
    set output to "tests/app_fzf_output.txt"
    files.write(input, "src/app.rb\nsrc/app_test.rb\ndocs/app.md\n")
    set result to app_fzf_core.fz_run(["--filter", "app", "--input", input, "--output", output])
    expect result.ok to be yes
    expect files.read(output) to be result.output
    set nul to app_fzf_core.fz_run(["--filter", "app", "--input", input, "--print0"])
    expect text.contains(nul.output, bytes.text([0])) to be yes
    set query to app_fzf_core.fz_run(["--filter", "app", "--input", input, "--print-query"])
    expect text.starts_with(query.output, "app\n") to be yes
    set missing to app_fzf_core.fz_run(["--filter", "app", "--input", "tests/no-such-input.txt"])
    expect missing.ok to be no
    expect text.contains(missing.message, "Cannot read") to be yes
    files.delete(input)
    files.delete(output)
end
test "render can hide preview and use custom header and prompt"
    import app_fzf_core
    set options to {multi: no, preview: no, width: 40, height: 12, header: "custom", prompt: "find> ", color: yes}
    set state to app_fzf_core.fz_initial_state(["alpha", "beta"], options, [])
    set screen to app_fzf_core.fz_render(state)
    expect text.contains(screen, "custom") to be yes
    expect text.contains(screen, "find> ") to be yes
    expect text.contains(screen, " | ") to be no
    for each line in text.split(screen, "\n")
        expect length(line) <= 40 to be yes
    end
end
test "selection all and output prefer selected items"
    import app_fzf_core
    set state to app_fzf_core.fz_initial_state(["alpha", "beta", "gamma"], {multi: yes}, [])
    set state to app_fzf_core.fz_select_all(state)
    expect app_fzf_core.fz_selection_count(state) to be 3
    expect app_fzf_core.fz_output_items(state) to be ["alpha", "beta", "gamma"]
    set state to app_fzf_core.fz_apply_key(state, "ctrl-d")
    expect app_fzf_core.fz_output_items(state) to be ["alpha"]
    set state to app_fzf_core.fz_apply_key(state, "down")
    expect app_fzf_core.fz_output_items(state) to be ["beta"]
    set accepted to app_fzf_core.fz_accept(state)
    expect accepted.accepted to be yes
    expect accepted.output to be "beta"
    expect app_fzf_core.fz_final_output(accepted) to be "beta"
    set accepted.print0 to yes
    expect app_fzf_core.fz_final_output(accepted) to be "beta"
end
test "render respects configured height with help and preview combinations"
    import app_fzf_core
    set items to ["alpha", "beta", "gamma", "delta", "epsilon", "zeta", "eta", "theta", "iota"]
    for each h in [5, 6, 8, 14, 24]
        for each preview in [yes, no]
            for each help in [yes, no]
                set options to {multi: yes, preview: preview, width: 100, height: h, preview_lines: 12}
                set state to app_fzf_core.fz_initial_state(items, options, [])
                set state.show_help to help
                set screen to app_fzf_core.fz_render(state)
                expect length(text.split(screen, "\n")) <= h to be yes
            end
        end
    end
end
test "color rendering preserves visible width and preview column alignment"
    import app_fzf_core
    set options to {multi: yes, preview: yes, width: 100, height: 10, color: yes}
    set state to app_fzf_core.fz_initial_state(["alpha", "beta", "gamma"], options, [])
    set state to app_fzf_core.fz_set_query(state, "a")
    set screen to app_fzf_core.fz_render(state)
    for each line in text.split(screen, "\n")
        set visible to text.replace(line, bytes.text([27]) + "[1;33m", "")
        set visible to text.replace(visible, bytes.text([27]) + "[0m", "")
        expect length(visible) to be 100
        set bar to text.index_of(visible, " | ")
        if bar is not nothing then
            expect bar to be 45
        end
    end
end
test "blank candidates stay distinct from no selection"
    import app_fzf_core
    set state to app_fzf_core.fz_initial_state(["", "alpha"], {multi: yes}, [])
    expect app_fzf_core.fz_output_items(state) to be [""]
    expect app_fzf_core.fz_expand_template(app_fzf_core.fz_ph("n"), state) to be "1"
    set state to app_fzf_core.fz_apply_key(state, "tab")
    expect app_fzf_core.fz_selection_count(state) to be 1
    expect app_fzf_core.fz_output_items(state) to be [""]
    set path to "tests/app_fzf_blank_line.txt"
    files.write(path, "\n")
    expect app_fzf_core.fz_read_lines(path) to be [""]
    files.delete(path)
    set empty to app_fzf_core.fz_initial_state([], {multi: yes}, [])
    expect app_fzf_core.fz_current_result(empty) to be nothing
    expect app_fzf_core.fz_output_items(empty) to be []
end
test "duplicate candidates select independently by result index"
    import app_fzf_core
    set state to app_fzf_core.fz_initial_state(["dup", "dup", "other"], {multi: yes}, [])
    set state to app_fzf_core.fz_apply_key(state, "tab")
    expect app_fzf_core.fz_selection_count(state) to be 1
    expect app_fzf_core.fz_output_items(state) to be ["dup"]
    set state to app_fzf_core.fz_apply_key(state, "down")
    expect app_fzf_core.fz_selection_count(state) to be 1
    set state to app_fzf_core.fz_apply_key(state, "tab")
    expect app_fzf_core.fz_selection_count(state) to be 2
    expect app_fzf_core.fz_output_items(state) to be ["dup", "dup"]
    set state to app_fzf_core.fz_apply_key(state, "tab")
    expect app_fzf_core.fz_selection_count(state) to be 1
    set all to app_fzf_core.fz_initial_state(["dup", "dup"], {multi: yes}, [])
    set all to app_fzf_core.fz_select_all(all)
    expect app_fzf_core.fz_selection_count(all) to be 2
    expect app_fzf_core.fz_output_items(all) to be ["dup", "dup"]
end
test "unknown bare bindings are rejected"
    import app_fzf_core
    set bare to app_fzf_core.fz_parse_binding("ctrl-y:nope")
    expect bare.ok to be no
    expect text.contains(bare.error, "Unknown binding action") to be yes
    set known to app_fzf_core.fz_parse_binding("ctrl-y:execute")
    expect known.ok to be yes
    set parsed to app_fzf_core.fz_parse_bindings(["ctrl-y:nope"])
    expect length(parsed.errors) to be 1
end
test "filter mode accepts stdin marker candidates"
    import app_fzf_core
    set options to app_fzf_core.fz_parse_args(["--filter", "app ^src !test", "--input", "-"])
    set options.stdin_text to "src/app.rb\nsrc/app_test.rb\ndocs/app.md\n"
    set loaded to app_fzf_core.fz_load_candidates(options)
    expect loaded.ok to be yes
    expect loaded.candidates to be ["src/app.rb", "src/app_test.rb", "docs/app.md"]
    set filtered to app_fzf_core.fz_filter_output(loaded.candidates, options.filter, no, no)
    expect filtered.ok to be yes
    expect filtered.output to be "src/app.rb"
    set interactive to app_fzf_core.fz_run(["--input", "-"])
    expect interactive.ok to be no
    expect text.contains(interactive.message, "stdin") to be yes
end
test "exact empty query matches only blank candidates"
    import app_fzf_core
    set parsed to app_fzf_core.fz_parse_query("^$")
    expect length(parsed.terms) to be 1
    expect parsed.terms[0].mode to be "equal"
    expect parsed.terms[0].text to be ""
    set result to app_fzf_core.fz_filter(["", "alpha", ""], "^$")
    expect length(result) to be 2
    expect result[0].item to be ""
    expect result[1].item to be ""
end
test "apply keys helper processes a sequence in order"
    import app_fzf_core
    set state to app_fzf_core.fz_initial_state(["alpha", "beta"], {multi: yes}, [])
    set state to app_fzf_core.fz_apply_keys(state, ["tab", "down", "tab"])
    expect app_fzf_core.fz_selection_count(state) to be 2
    expect app_fzf_core.fz_output_items(state) to be ["alpha", "beta"]
end
test "empty and eof key input aborts the interactive state"
    import app_fzf_core
    set state to app_fzf_core.fz_initial_state(["alpha", "beta"], {multi: yes}, [])
    set state to app_fzf_core.fz_apply_keys(state, ["down", ""])
    expect state.running to be no
    expect state.action to be "abort"
    expect state.cursor to be 1
    set direct to app_fzf_core.fz_initial_state(["alpha"], {multi: yes}, [])
    set direct to app_fzf_core.fz_apply_key(direct, "")
    expect direct.running to be no
    expect direct.action to be "abort"
    set spaces to app_fzf_core.fz_initial_state(["alpha"], {multi: yes}, [])
    set spaces to app_fzf_core.fz_apply_key(spaces, "   ")
    expect spaces.running to be no
    expect spaces.action to be "abort"
end
test "set query keeps input order for empty and negative-only queries"
    import app_fzf_core
    set items to ["zzz", "a", "mm", "bb"]
    set state to app_fzf_core.fz_initial_state(items, {multi: yes}, [])
    set empty to app_fzf_core.fz_set_query(state, "")
    expect empty.filtered[0].item to be "zzz"
    expect empty.filtered[1].item to be "a"
    expect empty.filtered[2].item to be "mm"
    expect empty.filtered[3].item to be "bb"
    set negative to app_fzf_core.fz_set_query(state, "!q")
    expect negative.filtered[0].item to be "zzz"
    expect negative.filtered[1].item to be "a"
    expect negative.filtered[2].item to be "mm"
    expect negative.filtered[3].item to be "bb"
    set dash to app_fzf_core.fz_set_query(state, "-q")
    expect dash.filtered[0].item to be "zzz"
    expect dash.filtered[3].item to be "bb"
end
test "double quoted terms stay fuzzy while single quotes stay exact"
    import app_fzf_core
    set parsed to app_fzf_core.fz_parse_query("\"ac\"")
    expect parsed.terms[0].text to be "ac"
    expect parsed.terms[0].mode to be "fuzzy"
    expect length(app_fzf_core.fz_filter(["a_b_c"], "\"ac\"")) to be 1
    set single to app_fzf_core.fz_parse_query("'ac'")
    expect single.terms[0].mode to be "exact"
    expect length(app_fzf_core.fz_filter(["a_b_c"], "'ac'")) to be 0
    expect length(app_fzf_core.fz_filter(["a_b_c"], "'a_b'")) to be 1
    set spaced to app_fzf_core.fz_parse_query("\"two words\"")
    expect spaced.terms[0].text to be "two words"
    expect spaced.terms[0].mode to be "fuzzy"
end
test "output persistence skips aborts and reports write failures"
    import app_fzf_core
    set path to "tests/app_fzf_persist.txt"
    set fresh to "tests/app_fzf_persist_new.txt"
    if files.exists(fresh) then
        files.delete(fresh)
    end
    files.write(path, "old")
    set state to app_fzf_core.fz_initial_state(["alpha", "beta"], {multi: yes}, [])
    set aborted to app_fzf_core.fz_apply_key(state, "q")
    set abort_options to app_fzf_core.fz_parse_args(["--output", path])
    set aborted_persist to app_fzf_core.fz_persist_output(aborted, abort_options)
    expect aborted_persist.ok to be yes
    expect aborted_persist.wrote to be no
    expect files.read(path) to be "old"
    set fresh_options to app_fzf_core.fz_parse_args(["--output", fresh])
    set fresh_persist to app_fzf_core.fz_persist_output(aborted, fresh_options)
    expect fresh_persist.ok to be yes
    expect files.exists(fresh) to be no
    set accepted to app_fzf_core.fz_accept(state)
    set written to app_fzf_core.fz_persist_output(accepted, abort_options)
    expect written.ok to be yes
    expect written.wrote to be yes
    expect files.read(path) to be "alpha"
    files.delete(path)
    set bad_options to app_fzf_core.fz_parse_args(["--output", "tests/no_such_dir/app_fzf_out.txt"])
    set failed to app_fzf_core.fz_persist_output(accepted, bad_options)
    expect failed.ok to be no
    expect text.contains(failed.message, "Cannot write") to be yes
end
test "cli rejects unbounded numeric layout options"
    import app_fzf_core
    expect app_fzf_core.fz_parse_uint("999999999999999999999") is not nothing to be yes
    expect app_fzf_core.fz_parse_uint("12x") to be nothing
    expect app_fzf_core.fz_parse_args(["--width", "999999999999999999999"]).error is not nothing to be yes
    expect app_fzf_core.fz_parse_args(["--height", "999999999999999999999"]).error is not nothing to be yes
    expect app_fzf_core.fz_parse_args(["--preview-lines", "999999999999999999999"]).error is not nothing to be yes
    expect text.contains(app_fzf_core.fz_parse_args(["--width", "10001"]).error, "at most") to be yes
    expect text.contains(app_fzf_core.fz_parse_args(["--height", "10001"]).error, "at most") to be yes
    expect text.contains(app_fzf_core.fz_parse_args(["--preview-lines", "10001"]).error, "at most") to be yes
    expect app_fzf_core.fz_parse_args(["--width", "10000"]).error to be nothing
end
test "preview honors numbering flag and reports end markers"
    import app_fzf_core
    set path to "tests/app_fzf_preview_flags.txt"
    files.write(path, "one\ntwo\nthree\n")
    set options to {preview: yes, preview_lines: 2, preview_width: 30, preview_offset: 0, preview_numbers: no}
    set built to app_fzf_core.fz_build_preview(path, options)
    expect text.starts_with(built[0], "one") to be yes
    set state_options to {multi: yes, preview: yes, width: 90, height: 20, preview_lines: 2, preview_numbers: no}
    set state to app_fzf_core.fz_initial_state([path], state_options, [])
    set screen to app_fzf_core.fz_render(state)
    expect text.contains(screen, "| one") to be yes
    expect text.contains(screen, "| 1  one") to be no
    set end_dir_options to {preview: yes, preview_lines: 5, preview_width: 40, preview_offset: 999, preview_numbers: yes}
    set end_dir to app_fzf_core.fz_build_preview("tests", end_dir_options)
    expect end_dir[0] to be "(end of directory)"
    set end_text_options to {preview: yes, preview_lines: 5, preview_width: 40, preview_offset: 999, preview_numbers: yes}
    set end_text to app_fzf_core.fz_build_preview("one\ntwo", end_text_options)
    expect end_text[0] to be "(end of preview)"
    files.delete(path)
end
