// app-bat tests: helpers, environment and terminal detection, colour profiles,
// themes and ANSI fallbacks, language detection, line ranges, the LCS diff
// gutter, the app-git baseline reader, highlighters, sanitising, rendering,
// binary checks, argument parsing, and the CLI entry point.
test "bat: text helpers slice clamp and membership"
    import app_bat_core
    expect app_bat_core.bat_text(nothing) to be ""
    expect app_bat_core.bat_text(7) to be "7"
    expect app_bat_core.bat_is_blank(" \t\n") to be yes
    expect app_bat_core.bat_is_blank("x") to be no
    expect app_bat_core.bat_is_blank(5) to be yes
    expect app_bat_core.bat_slice("abcdef", 2, 3) to be "cde"
    expect app_bat_core.bat_slice("abc", -1, 2) to be "ab"
    expect app_bat_core.bat_slice("abc", 5, 2) to be ""
    expect app_bat_core.bat_slice("abc", 0, 99) to be "abc"
    expect app_bat_core.bat_clamp(5, 1, 3) to be 3
    expect app_bat_core.bat_clamp(-5, 1, 3) to be 1
    expect app_bat_core.bat_clamp(2, 1, 3) to be 2
    expect app_bat_core.bat_contains([1, 2, 3], 2) to be yes
    expect app_bat_core.bat_contains([], 1) to be no
    expect app_bat_core.bat_contains_ci(["FROM", "Run"], "from") to be yes
    expect app_bat_core.bat_contains_ci(["FROM"], "nope") to be no
    expect app_bat_core.bat_drop_last([1, 2, 3]) to be [1, 2]
    expect app_bat_core.bat_drop_last([]) to be []
    expect app_bat_core.bat_repeat_space(3) to be "   "
    expect app_bat_core.bat_repeat_space(0) to be ""
end
test "bat: prefix and character classifiers"
    import app_bat_core
    expect app_bat_core.bat_starts_at("abc", 0, "ab") to be yes
    expect app_bat_core.bat_starts_at("abc", 1, "bc") to be yes
    expect app_bat_core.bat_starts_at("abc", 0, "") to be no
    expect app_bat_core.bat_starts_at("abc", 5, "a") to be no
    expect app_bat_core.bat_is_digit("0") to be yes
    expect app_bat_core.bat_is_digit("a") to be no
    expect app_bat_core.bat_is_digit("12") to be no
    expect app_bat_core.bat_is_ident_start("_") to be yes
    expect app_bat_core.bat_is_ident_start("1") to be no
    expect app_bat_core.bat_is_ident_char("9") to be yes
    expect app_bat_core.bat_is_ident_char("-") to be no
    expect app_bat_core.bat_is_operator("+") to be yes
    expect app_bat_core.bat_is_operator("a") to be no
    expect app_bat_core.bat_is_punctuation("(") to be yes
    expect app_bat_core.bat_is_punctuation("+") to be no
end
test "bat: environment and octal helpers"
    import app_bat_core
    expect is_text(app_bat_core.bat_read_env("PATH")) to be yes
    expect app_bat_core.bat_read_env("BAT_TEST_UNSET_KEY_039") to be ""
    set env to app_bat_core.bat_env()
    expect is_text(env.term) to be yes
    expect is_text(env.colorterm) to be yes
    expect is_text(env.no_color) to be yes
    expect app_bat_core.bat_parse_octal("10") to be 8
    expect app_bat_core.bat_parse_octal("0100002") to be 32770
    expect app_bat_core.bat_parse_octal("") to be nothing
    expect app_bat_core.bat_parse_octal("08") to be nothing
    expect app_bat_core.bat_parse_octal("abc") to be nothing
end
test "bat: tty detection parses fdinfo flags"
    import app_bat_core
    expect app_bat_core.bat_fdinfo_is_tty("pos:\t0\nflags:\t0100002\n") to be yes
    expect app_bat_core.bat_fdinfo_is_tty("pos:\t0\nflags:\t0100001\n") to be no
    expect app_bat_core.bat_fdinfo_is_tty("pos:\t0\n") to be no
    expect app_bat_core.bat_fdinfo_is_tty(5) to be no
    expect app_bat_core.bat_resolve_tty("yes") to be yes
    expect app_bat_core.bat_resolve_tty("no") to be no
    set detected to app_bat_core.bat_stdout_is_tty()
    expect detected is yes or detected is no to be yes
end
test "bat: colour profiles and paging modes"
    import app_bat_core
    set env to {term: "xterm-256color", colorterm: "", colorfgbg: "", bat_theme: "", no_color: "", force_color: "", home: ""}
    expect app_bat_core.bat_color_profile("never", env, yes) to be "none"
    expect app_bat_core.bat_color_profile("always", env, no) to be "ansi256"
    expect app_bat_core.bat_color_profile("16", env, yes) to be "ansi16"
    expect app_bat_core.bat_color_profile("256", env, no) to be "ansi256"
    expect app_bat_core.bat_color_profile("truecolor", env, no) to be "truecolor"
    expect app_bat_core.bat_color_profile("auto", env, yes) to be "ansi256"
    expect app_bat_core.bat_color_profile("auto", env, no) to be "none"
    set true_env to {term: "xterm-256color", colorterm: "truecolor", colorfgbg: "", bat_theme: "", no_color: "", force_color: "", home: ""}
    expect app_bat_core.bat_color_profile("auto", true_env, yes) to be "truecolor"
    set plain_env to {term: "xterm-256color", colorterm: "", colorfgbg: "", bat_theme: "", no_color: "1", force_color: "", home: ""}
    expect app_bat_core.bat_color_profile("auto", plain_env, yes) to be "none"
    expect app_bat_core.bat_paging_enabled("always", no) to be yes
    expect app_bat_core.bat_paging_enabled("never", yes) to be no
    expect app_bat_core.bat_paging_enabled("auto", yes) to be yes
    expect app_bat_core.bat_paging_enabled("auto", no) to be no
end
test "bat: rgb styles and ansi fallbacks"
    import app_bat_core
    set rgb to app_bat_core.bat_rgb(1, 2, 3)
    expect rgb.r to be 1
    expect rgb.g to be 2
    expect rgb.b to be 3
    expect rgb.bold to be no
    set styled to app_bat_core.bat_style(4, 5, 6, yes, no, yes, no)
    expect styled.r to be 4
    expect styled.bold to be yes
    expect styled.italic to be yes
    set bold to app_bat_core.bat_style_bold(app_bat_core.bat_rgb(7, 8, 9))
    expect bold.bold to be yes
    expect bold.r to be 7
    set red to {r: 255, g: 0, b: 0, bold: no, dim: no, italic: no, underline: no}
    expect app_bat_core.bat_ansi(red, "none") to be ""
    expect app_bat_core.bat_ansi(red, "ansi16") to be "\u001b[91m"
    expect app_bat_core.bat_ansi(red, "ansi256") to be "\u001b[38;5;196m"
    expect app_bat_core.bat_ansi(red, "truecolor") to be "\u001b[38;2;255;0;0m"
    set dim to {r: 0, g: 0, b: 0, bold: no, dim: yes, italic: no, underline: no}
    expect app_bat_core.bat_ansi(dim, "truecolor") to be "\u001b[38;2;0;0;0;2m"
    expect app_bat_core.bat_rgb_cube(0) to be 0
    expect app_bat_core.bat_rgb_cube(255) to be 5
end
test "bat: theme names detection and palette mapping"
    import app_bat_core
    expect length(app_bat_core.bat_theme_names()) to be 8
    expect app_bat_core.bat_known_theme("monokai") to be yes
    expect app_bat_core.bat_known_theme("nope") to be no
    set env to {term: "xterm-256color", colorterm: "", colorfgbg: "", bat_theme: "", no_color: "", force_color: "", home: ""}
    expect app_bat_core.bat_detect_theme(env) to be "ansi-dark"
    set light_env to {term: "xterm-256color", colorterm: "", colorfgbg: "0;15", bat_theme: "", no_color: "", force_color: "", home: ""}
    expect app_bat_core.bat_detect_theme(light_env) to be "ansi-light"
    set named_env to {term: "xterm-256color", colorterm: "", colorfgbg: "", bat_theme: "DRACULA", no_color: "", force_color: "", home: ""}
    expect app_bat_core.bat_detect_theme(named_env) to be "dracula"
    expect app_bat_core.bat_resolve_theme("auto", named_env) to be "dracula"
    expect app_bat_core.bat_resolve_theme("bogus", env) to be "ansi-dark"
    expect app_bat_core.bat_resolve_theme("github", env) to be "github"
    set theme to app_bat_core.bat_theme_palette("monokai")
    expect app_bat_core.bat_theme_style(theme, "keyword").r to be 249
    expect app_bat_core.bat_theme_style(theme, "keyword").bold to be yes
    expect app_bat_core.bat_theme_style(theme, "constant").r to be 174
    expect app_bat_core.bat_theme_style(theme, "muted").r to be 117
    expect app_bat_core.bat_theme_style(theme, "bogus").r to be 248
    expect app_bat_core.bat_theme_palette("github").keyword.r to be app_bat_core.bat_theme_palette("github-light").keyword.r
end
test "bat: language detection by name filename extension and shebang"
    import app_bat_core
    expect length(app_bat_core.bat_languages()) >= 20 to be yes
    expect app_bat_core.bat_language_by_name("Python").name to be "Python"
    expect app_bat_core.bat_language_by_name("py").name to be "Python"
    expect app_bat_core.bat_language_by_name("cpp").name to be "C++"
    expect app_bat_core.bat_language_by_name("golang").name to be "Go"
    expect app_bat_core.bat_language_by_name("nope") to be nothing
    expect app_bat_core.bat_language_for_filename("Dockerfile").name to be "Dockerfile"
    expect app_bat_core.bat_language_for_filename("Makefile").name to be "Makefile"
    expect app_bat_core.bat_language_for_filename("notes.unknown") to be nothing
    expect app_bat_core.bat_language_for_extension("py").name to be "Python"
    expect app_bat_core.bat_language_for_extension(".py").name to be "Python"
    expect app_bat_core.bat_language_for_extension("js").name to be "JavaScript"
    expect app_bat_core.bat_language_for_extension("") to be nothing
    expect app_bat_core.bat_language_from_shebang("#!/usr/bin/env python3").name to be "Python"
    expect app_bat_core.bat_language_from_shebang("#!/bin/bash").name to be "Shell"
    expect app_bat_core.bat_language_from_shebang("#!/usr/bin/env node").name to be "JavaScript"
    expect app_bat_core.bat_language_from_shebang("plain text") to be nothing
    expect app_bat_core.bat_language_for_path("script", "#!/bin/sh").name to be "Shell"
    expect app_bat_core.bat_language_for_path("script.py", "#!/bin/bash").name to be "Python"
    expect app_bat_core.bat_language_for_path("README.md", "").name to be "Markdown"
    expect app_bat_core.bat_language_for_path("data.unknown", "").name to be "Plain Text"
    expect app_bat_core.bat_key_language(app_bat_core.bat_language_by_name("JSON")) to be yes
    expect app_bat_core.bat_key_language(app_bat_core.bat_language_by_name("Python")) to be no
end
test "bat: positive integers and line ranges"
    import app_bat_core
    expect app_bat_core.bat_positive_int("7") to be 7
    expect app_bat_core.bat_positive_int("+3") to be 3
    expect app_bat_core.bat_positive_int("0") to be nothing
    expect app_bat_core.bat_positive_int("-1") to be nothing
    expect app_bat_core.bat_positive_int("x") to be nothing
    expect app_bat_core.bat_positive_int("") to be nothing
    set huge to ""
    set huge_index to 0
    while huge_index < 400
        set huge to huge + "9"
        set huge_index to huge_index + 1
    end
    expect app_bat_core.bat_positive_int(huge) > 1000000 to be yes
    expect app_bat_core.bat_parse_range(huge).ok to be yes
    expect app_bat_core.bat_parse_range("1:" + huge).ok to be yes
    set one to app_bat_core.bat_parse_range("4")
    expect one.ok to be yes
    expect one.start to be 4
    expect one.finish to be 4
    set span to app_bat_core.bat_parse_range("2:5")
    expect span.start to be 2
    expect span.finish to be 5
    set open_left to app_bat_core.bat_parse_range(":3")
    expect open_left.start to be 1
    expect open_left.finish to be 3
    set open_right to app_bat_core.bat_parse_range("6:")
    expect open_right.start to be 6
    expect open_right.finish > 1000000 to be yes
    expect app_bat_core.bat_parse_range("").ok to be no
    expect app_bat_core.bat_parse_range("x:3").ok to be no
    expect app_bat_core.bat_parse_range("5:2").ok to be no
    expect app_bat_core.bat_parse_range("3:x").ok to be no
end
test "bat: range merging and line selection"
    import app_bat_core
    expect app_bat_core.bat_merge_ranges([]) to be []
    set merged to app_bat_core.bat_merge_ranges([{start: 5, finish: 5}, {start: 2, finish: 3}, {start: 2, finish: 3}])
    expect merged to be [{start: 2, finish: 3}, {start: 5, finish: 5}]
    set adjacent to app_bat_core.bat_merge_ranges([{start: 1, finish: 2}, {start: 3, finish: 5}])
    expect adjacent to be [{start: 1, finish: 5}]
    expect app_bat_core.bat_merge_ranges([{start: 1, finish: 2}, {start: 4, finish: 5}]) to be [{start: 1, finish: 2}, {start: 4, finish: 5}]
    expect app_bat_core.bat_in_ranges(9, []) to be yes
    expect app_bat_core.bat_in_ranges(3, [{start: 1, finish: 2}]) to be no
    expect app_bat_core.bat_in_ranges(2, [{start: 1, finish: 2}]) to be yes
    set lines to ["a", "b", "c", "d"]
    set all to app_bat_core.bat_select_lines(lines, [])
    expect length(all) to be 4
    expect all[2].number to be 3
    expect all[2].text to be "c"
    set some to app_bat_core.bat_select_lines(lines, [{start: 2, finish: 3}])
    expect length(some) to be 2
    expect some[0].number to be 2
    expect some[1].text to be "c"
end
test "bat: split lines handles trailing blanks and newlines"
    import app_bat_core
    expect app_bat_core.bat_split_lines("") to be []
    expect app_bat_core.bat_split_lines("a\n") to be ["a"]
    expect app_bat_core.bat_split_lines("a\r\nb\r\n") to be ["a", "b"]
    expect app_bat_core.bat_split_lines("a\n\nb") to be ["a", "", "b"]
    expect app_bat_core.bat_split_lines("a\rb") to be ["a", "b"]
end
test "bat: diff gutter covers same modified added and deleted lines"
    import app_bat_core
    set same to app_bat_core.bat_diff_gutter(["a", "b"], ["a", "b"])
    expect same.ok to be yes
    expect same.statuses to be ["same", "same"]
    expect same.removed to be [0, 0]
    expect same.added to be 0
    expect same.modified to be 0
    expect same.removed_count to be 0
    set changed to app_bat_core.bat_diff_gutter(["a", "b", "c"], ["a", "B", "c", "d"])
    expect changed.statuses to be ["same", "modified", "same", "added"]
    expect changed.removed to be [0, 0, 0, 0]
    expect changed.added to be 1
    expect changed.modified to be 1
    set deleted to app_bat_core.bat_diff_gutter(["a", "x", "y", "b"], ["a", "b"])
    expect deleted.statuses to be ["same", "same"]
    expect deleted.removed to be [0, 2]
    expect deleted.removed_after to be 0
    expect deleted.removed_count to be 2
    set deleted_end to app_bat_core.bat_diff_gutter(["a", "b", "x"], ["a", "b"])
    expect deleted_end.removed_after to be 1
    expect deleted_end.removed_count to be 1
    set added_start to app_bat_core.bat_diff_gutter(["a"], ["x", "a"])
    expect added_start.statuses to be ["added", "same"]
    expect added_start.added to be 1
    set all_gone to app_bat_core.bat_diff_gutter(["a", "b"], [])
    expect all_gone.statuses to be []
    expect all_gone.removed_after to be 2
    set all_new to app_bat_core.bat_diff_gutter([], ["a", "b"])
    expect all_new.statuses to be ["added", "added"]
    expect all_new.added to be 2
    set replaced to app_bat_core.bat_diff_gutter(["a", "b"], ["x", "y"])
    expect replaced.statuses to be ["modified", "modified"]
    expect replaced.modified to be 2
    expect app_bat_core.bat_diff_gutter("nope", []).ok to be no
end
test "bat: gutter marks and styles"
    import app_bat_core
    expect app_bat_core.bat_gutter_mark("added", 0) to be "+"
    expect app_bat_core.bat_gutter_mark("modified", 0) to be "~"
    expect app_bat_core.bat_gutter_mark("same", 0) to be " "
    expect app_bat_core.bat_gutter_mark("same", 3) to be "-"
    expect app_bat_core.bat_gutter_mark("added", 1) to be "+"
    expect app_bat_core.bat_gutter_style("added") to be "added"
    expect app_bat_core.bat_gutter_style("modified") to be "modified"
    expect app_bat_core.bat_gutter_style("same") to be "muted"
    expect app_bat_core.bat_gutter_style("bogus") to be "muted"
end
test "bat: app-git text store baseline reader"
    import app_bat_core
    set root to "tests/fixtures/gitdir"
    set blob to {type: "blob", content: "old\n"}
    set tree to {type: "tree", entries: [{name: "a.txt", id: "b1", mode: "100644"}]}
    set commit to {type: "commit", tree: "t1", parents: [], author: {name: "a", email: "a", time: 0}, committer: {name: "a", email: "a", time: 0}, message: "m"}
    files.write(root + "/.app-git-objects", "b1 " + json.stringify(blob) + "\n" + "t1 " + json.stringify(tree) + "\n" + "c1 " + json.stringify(commit) + "\n")
    files.write(root + "/.app-git-head", "refs/heads/main\n")
    files.write(root + "/.app-git-refs", json.stringify([{name: "refs/heads/main", id: "c1"}]))
    files.write(root + "/a.txt", "new\n")
    set paths to app_bat_core.bat_appgit_paths(root)
    expect text.ends_with(paths.objects, ".app-git-objects") to be yes
    expect app_bat_core.bat_appgit_object(root, "b1").content to be "old\n"
    expect app_bat_core.bat_appgit_object(root, "missing") to be nothing
    expect app_bat_core.bat_appgit_head_id(root) to be "c1"
    expect app_bat_core.bat_relative_to(root, root + "/a.txt") to be "a.txt"
    expect app_bat_core.bat_appgit_lookup(root, "t1", ["a.txt"], 0) to be "old\n"
    expect app_bat_core.bat_appgit_lookup(root, "t1", ["missing"], 0) to be nothing
    set baseline to app_bat_core.bat_appgit_baseline(root, root + "/a.txt")
    expect baseline.ok to be yes
    expect baseline.content to be "old\n"
    set found to app_bat_core.bat_find_git_root(root + "/a.txt")
    expect found.ok to be yes
    expect found.kind to be "app-git"
    set opts to app_bat_core.bat_default_options()
    set loaded to app_bat_core.bat_load_baseline(root + "/a.txt", opts)
    expect loaded.ok to be yes
    expect loaded.source to be "app-git"
    expect loaded.content to be "old\n"
    set base_path to "tests/.bat_base.txt"
    files.write(base_path, "older\n")
    set base_opts to app_bat_core.bat_default_options()
    set base_opts.diff_base to base_path
    set from_base to app_bat_core.bat_load_baseline(root + "/a.txt", base_opts)
    expect from_base.ok to be yes
    expect from_base.source to be "diff-base"
    expect from_base.content to be "older\n"
    set no_git to app_bat_core.bat_default_options()
    set no_git.git to no
    expect app_bat_core.bat_load_baseline(root + "/a.txt", no_git).ok to be no
    expect app_bat_core.bat_load_baseline("-", opts).ok to be no
    set missing_base to app_bat_core.bat_default_options()
    set missing_base.diff_base to "tests/.bat_missing_base.txt"
    expect app_bat_core.bat_load_baseline(root + "/a.txt", missing_base).ok to be no
    files.delete(root + "/.app-git-objects")
    files.delete(root + "/.app-git-head")
    files.delete(root + "/.app-git-refs")
    files.delete(root + "/a.txt")
    files.delete(base_path)
end
test "bat: standard git is reported as a core limitation"
    import app_bat_core
    set root to "tests/fixtures/gitdir"
    set path to root + "/plain.txt"
    files.write(root + "/.git", "gitdir: elsewhere\n")
    files.write(path, "hello\n")
    set found to app_bat_core.bat_find_git_root(path)
    expect found.ok to be yes
    expect found.kind to be "git"
    set opts to app_bat_core.bat_default_options()
    set loaded to app_bat_core.bat_load_baseline(path, opts)
    expect loaded.ok to be no
    expect loaded.source to be "git"
    expect text.contains(loaded.message, "zlib") to be yes
    files.delete(root + "/.git")
    files.delete(path)
end
test "bat: generic highlighter tokenises common constructs"
    import app_bat_core
    set py to app_bat_core.bat_language_by_name("Python")
    set state to app_bat_core.bat_initial_highlight_state()
    set comment to app_bat_core.bat_highlight_line("# hi", py, state)
    expect length(comment.tokens) to be 1
    expect comment.tokens[0].style to be "comment"
    set assign to app_bat_core.bat_highlight_line("x = 42", py, state)
    expect length(assign.tokens) to be 5
    expect assign.tokens[0].text to be "x"
    expect assign.tokens[0].style to be "variable"
    expect assign.tokens[2].style to be "operator"
    expect assign.tokens[4].style to be "number"
    set text_line to app_bat_core.bat_highlight_line("s = \"hi\"", py, state)
    expect text_line.tokens[4].style to be "string"
    expect text_line.tokens[4].text to be "\"hi\""
    set constants to app_bat_core.bat_highlight_line("True and None", py, state)
    expect constants.tokens[0].style to be "constant"
    expect constants.tokens[2].style to be "keyword"
    expect constants.tokens[4].style to be "constant"
    set call to app_bat_core.bat_highlight_line("def foo(x):", py, state)
    expect call.tokens[0].style to be "keyword"
    expect call.tokens[2].style to be "function"
    set plain to app_bat_core.bat_highlight_line("plain", nothing, state)
    expect plain.tokens[0].style to be "plain"
end
test "bat: block comments and strings carry state across lines"
    import app_bat_core
    set c to app_bat_core.bat_language_by_name("C")
    set state to app_bat_core.bat_initial_highlight_state()
    set first to app_bat_core.bat_highlight_line("/* start", c, state)
    expect first.tokens[0].style to be "comment"
    expect first.state.block.open to be "/*"
    set second to app_bat_core.bat_highlight_line("still */ int x;", c, first.state)
    expect second.tokens[0].style to be "comment"
    expect second.tokens[2].style to be "type"
    expect second.state.block to be nothing
    set py to app_bat_core.bat_language_by_name("Python")
    set open_string to app_bat_core.bat_highlight_line("x = \"\"\"start", py, state)
    expect open_string.state.quote to be "\"\"\""
    set close_string to app_bat_core.bat_highlight_line("end\"\"\"", py, open_string.state)
    expect close_string.tokens[0].style to be "string"
    expect close_string.state.quote to be nothing
    set line_comment to app_bat_core.bat_highlight_line("// /* not a block", c, state)
    expect length(line_comment.tokens) to be 1
    expect line_comment.tokens[0].style to be "comment"
    expect line_comment.state.block to be nothing
end
test "bat: markdown and tag highlighters"
    import app_bat_core
    set markdown to app_bat_core.bat_language_by_name("Markdown")
    set state to app_bat_core.bat_initial_highlight_state()
    set heading to app_bat_core.bat_highlight_line("# Title", markdown, state)
    expect heading.tokens[0].style to be "heading"
    set code to app_bat_core.bat_highlight_line("`code`", markdown, state)
    expect code.tokens[0].style to be "code"
    expect app_bat_core.bat_markdown_heading("### x") to be yes
    expect app_bat_core.bat_markdown_heading("####### x") to be no
    expect app_bat_core.bat_markdown_heading("plain") to be no
    set html to app_bat_core.bat_language_by_name("HTML")
    set tag to app_bat_core.bat_highlight_line("<div class=\"x\">hi</div>", html, state)
    expect tag.tokens[1].style to be "tag"
    expect tag.tokens[1].text to be "div"
    expect tag.tokens[3].style to be "attribute"
    expect tag.tokens[5].style to be "string"
end
test "bat: sanitising and tab expansion"
    import app_bat_core
    expect app_bat_core.bat_sanitize("normal") to be "normal"
    expect app_bat_core.bat_sanitize("a\u0000b") to be "a?b"
    expect app_bat_core.bat_sanitize("\u007f") to be "?"
    expect app_bat_core.bat_sanitize("\u009b") to be "?"
    expect app_bat_core.bat_sanitize("\u200b") to be "?"
    expect text.contains(app_bat_core.bat_sanitize("\u001b[31mred"), "\u001b") to be no
    expect text.contains(app_bat_core.bat_sanitize("a\u202eb"), "\u202e") to be no
    expect app_bat_core.bat_unsafe_codepoint(65) to be no
    expect app_bat_core.bat_unsafe_codepoint(127) to be yes
    expect app_bat_core.bat_unsafe_codepoint(8203) to be yes
    expect app_bat_core.bat_unsafe_codepoint("x") to be yes
    expect app_bat_core.bat_expand_tabs("a\tb", 4) to be "a   b"
    expect app_bat_core.bat_expand_tabs("\tx", 4) to be "    x"
    expect app_bat_core.bat_expand_tabs("a\tb", 0) to be "a b"
    expect length(app_bat_core.bat_expand_tabs("a\tb", 99)) to be 17
end
test "bat: token and prefix rendering"
    import app_bat_core
    set theme to app_bat_core.bat_theme_palette("ansi-dark")
    set tokens to [{text: "a", style: "keyword"}, {text: " ", style: "plain"}]
    expect app_bat_core.bat_render_tokens(tokens, theme, "none") to be "a "
    expect text.contains(app_bat_core.bat_render_tokens([{text: "a", style: "keyword"}], theme, "ansi16"), "\u001b[") to be yes
    set numbers to app_bat_core.bat_default_options()
    set numbers.style_number to yes
    expect app_bat_core.bat_prefix(7, numbers, "same", 0, 3, theme, "none") to be "  7 "
    set changes to app_bat_core.bat_default_options()
    set changes.style_changes to yes
    expect app_bat_core.bat_prefix(7, changes, "added", 0, 3, theme, "none") to be "+ "
    expect app_bat_core.bat_prefix(7, changes, "modified", 0, 3, theme, "none") to be "~ "
    expect app_bat_core.bat_prefix(7, changes, "same", 2, 3, theme, "none") to be "- "
    set both to app_bat_core.bat_default_options()
    set both.style_changes to yes
    set both.style_number to yes
    expect app_bat_core.bat_prefix(7, both, "added", 0, 3, theme, "none") to be "+   7 "
end
test "bat: render file applies numbers ranges and gutter marks"
    import app_bat_core
    set file to {ok: yes, path: "x.py", content: "one\ntwo\nthree\nfour\n", lines: ["one", "two", "three", "four"], size: 24, binary: no, too_large: no, message: ""}
    set theme to app_bat_core.bat_theme_palette("ansi-dark")
    set no_base to {ok: no, content: "", message: ""}
    set plain to app_bat_core.bat_default_options()
    set plain_render to app_bat_core.bat_render_file(file, plain, app_bat_core.bat_language_for_path("x.py", ""), theme, "none", no_base)
    expect plain_render.ok to be yes
    expect plain_render.count to be 4
    expect plain_render.lines to be ["one", "two", "three", "four"]
    set numbered to app_bat_core.bat_default_options()
    set numbered.style_number to yes
    set numbered_render to app_bat_core.bat_render_file(file, numbered, app_bat_core.bat_language_for_path("x.py", ""), theme, "none", no_base)
    expect numbered_render.lines[0] to be "  1 one"
    expect numbered_render.lines[3] to be "  4 four"
    set ranged to app_bat_core.bat_default_options()
    set ranged to app_bat_core.bat_add_range(ranged, "2:3")
    set ranged_render to app_bat_core.bat_render_file(file, ranged, app_bat_core.bat_language_for_path("x.py", ""), theme, "none", no_base)
    expect ranged_render.count to be 2
    expect ranged_render.lines to be ["two", "three"]
    set unsorted to app_bat_core.bat_default_options()
    set unsorted to app_bat_core.bat_add_range(unsorted, "4:4")
    set unsorted to app_bat_core.bat_add_range(unsorted, "1:1")
    set unsorted_render to app_bat_core.bat_render_file(file, unsorted, app_bat_core.bat_language_for_path("x.py", ""), theme, "none", no_base)
    expect unsorted_render.lines to be ["one", "four"]
    set changed to app_bat_core.bat_default_options()
    set changed.style_changes to yes
    set baseline to {ok: yes, content: "one\nTWO\nthree\n", source: "x", message: ""}
    set changed_render to app_bat_core.bat_render_file(file, changed, app_bat_core.bat_language_for_path("x.py", ""), theme, "none", baseline)
    expect changed_render.lines to be ["  one", "~ two", "  three", "+ four"]
    set highlighted to app_bat_core.bat_default_options()
    set highlighted.highlight_lines to [2]
    set highlighted_render to app_bat_core.bat_render_file(file, highlighted, app_bat_core.bat_language_for_path("x.py", ""), theme, "ansi16", no_base)
    expect text.contains(highlighted_render.lines[1], "\u001b[7m") to be yes
end
test "bat: pager splits lines into pages"
    import app_bat_core
    expect app_bat_core.bat_pages([], 2) to be []
    set pages to app_bat_core.bat_pages(["a", "b", "c", "d", "e"], 2)
    expect length(pages) to be 3
    expect pages[0] to be ["a", "b"]
    expect pages[1] to be ["c", "d"]
    expect pages[2] to be ["e"]
    expect length(app_bat_core.bat_pages(["a"], 0)) to be 1
end
test "bat: binary checks detect nul controls and magic headers"
    import app_bat_core
    set nul to app_bat_core.bat_binary_check("a\u0000b")
    expect nul.binary to be yes
    expect nul.size to be 3
    expect nul.reason to be "NUL byte"
    set controls to app_bat_core.bat_binary_check("\u0001\u0002\u0003\u0004hello")
    expect controls.binary to be yes
    expect controls.reason to be "control characters"
    set text to app_bat_core.bat_binary_check("hello\nworld\n")
    expect text.binary to be no
    expect text.size to be 12
    expect app_bat_core.bat_magic_kind("%PDF-1.4") to be "PDF"
    expect app_bat_core.bat_magic_kind("GIF89a") to be "GIF"
    expect app_bat_core.bat_magic_kind("\u007fELF") to be "ELF"
    expect app_bat_core.bat_magic_kind("PK\u0003\u0004") to be "ZIP"
    expect app_bat_core.bat_magic_kind("hello") to be ""
    set bmp to "BM" + "\u0004\u0000\u0000\u0000" + "\u0000\u0000\u0000\u0000" + "\u0000\u0000\u0000\u0000" + "\u0028\u0000\u0000\u0000"
    expect app_bat_core.bat_magic_kind(bmp) to be "BMP"
    expect app_bat_core.bat_magic_kind("BMW maintenance notes") to be ""
    expect app_bat_core.bat_magic_kind("BM\u0001\u0002\u0003\u0004\u0005\u0006\u0007") to be ""
    expect app_bat_core.bat_magic_kind("BZh9") to be "bzip2"
    expect app_bat_core.bat_magic_kind("BZh plans") to be ""
    expect app_bat_core.bat_magic_kind("BZh0") to be ""
    expect app_bat_core.bat_binary_check("PK\u0003\u0004").reason to be "ZIP"
    expect app_bat_core.bat_binary_check("PK\u0003\u0004\u0000").reason to be "ZIP"
    expect app_bat_core.bat_binary_check("BMW maintenance notes").binary to be no
    set summary to app_bat_core.bat_binary_summary("x.bin", {size: 3, reason: "NUL byte"})
    expect text.contains(summary, "Binary file x.bin") to be yes
    expect text.contains(summary, "NUL byte") to be yes
    expect text.contains(summary, "--force-text") to be yes
end
test "bat: load input handles text binary missing and size limits"
    import app_bat_core
    set opts to app_bat_core.bat_default_options()
    set text_path to "tests/.bat_text.txt"
    files.write(text_path, "line1\nline2\n")
    set loaded to app_bat_core.bat_load_input(text_path, opts)
    expect loaded.ok to be yes
    expect loaded.size to be 12
    expect loaded.lines to be ["line1", "line2"]
    expect loaded.binary to be no
    set bin_path to "tests/.bat_binary.bin"
    files.write(bin_path, "a\u0000b")
    set binary to app_bat_core.bat_load_input(bin_path, opts)
    expect binary.ok to be no
    expect binary.binary to be yes
    expect text.contains(binary.message, "NUL byte") to be yes
    set forced_opts to app_bat_core.bat_default_options()
    set forced_opts.force_text to yes
    set forced to app_bat_core.bat_load_input(bin_path, forced_opts)
    expect forced.ok to be yes
    expect length(forced.content) to be 3
    set small_opts to app_bat_core.bat_default_options()
    set small_opts.max_bytes to 3
    set large to app_bat_core.bat_load_input(text_path, small_opts)
    expect large.ok to be no
    expect large.too_large to be yes
    expect text.contains(large.message, "byte limit") to be yes
    set missing to app_bat_core.bat_load_input("tests/.bat_missing.txt", opts)
    expect missing.ok to be no
    expect text.contains(missing.message, "no such file") to be yes
    files.delete(text_path)
    files.delete(bin_path)
end
test "bat: option defaults and mutators"
    import app_bat_core
    set opts to app_bat_core.bat_default_options()
    expect opts.help to be no
    expect opts.theme to be "auto"
    expect opts.color to be "auto"
    expect opts.paging to be "auto"
    expect opts.tabs to be 4
    expect opts.rows to be 24
    expect opts.binary to be "summary"
    expect opts.git to be yes
    expect opts.style_number to be no
    expect opts.ranges to be []
    expect opts.errors to be []
    set opts to app_bat_core.bat_add_range(opts, "5,2:3")
    expect length(opts.ranges) to be 2
    set opts to app_bat_core.bat_add_range(opts, "bad:x")
    expect length(opts.errors) to be 1
    set opts to app_bat_core.bat_add_highlight(opts, "7")
    expect opts.highlight_lines to be [7]
    set opts to app_bat_core.bat_add_highlight(opts, "x")
    expect length(opts.errors) to be 2
    set styled to app_bat_core.bat_apply_style(app_bat_core.bat_default_options(), "full")
    expect styled.style_number to be yes
    expect styled.style_changes to be yes
    expect styled.style_header to be yes
    expect styled.style_explicit to be yes
    set plain_style to app_bat_core.bat_apply_style(app_bat_core.bat_default_options(), "none")
    expect plain_style.style_number to be no
    set auto_style to app_bat_core.bat_apply_style(app_bat_core.bat_default_options(), "auto")
    expect auto_style.style_explicit to be no
    set partial to app_bat_core.bat_apply_style(app_bat_core.bat_default_options(), "numbers,grid,header")
    expect partial.style_number to be yes
    expect partial.style_changes to be yes
    expect partial.style_header to be yes
    set bad_style to app_bat_core.bat_apply_style(app_bat_core.bat_default_options(), "nope")
    expect length(bad_style.errors) to be 1
    set tty_opts to app_bat_core.bat_apply_tty_defaults(app_bat_core.bat_default_options(), yes)
    expect tty_opts.style_number to be yes
    expect tty_opts.style_changes to be yes
    expect tty_opts.style_header to be yes
    set pipe_opts to app_bat_core.bat_apply_tty_defaults(app_bat_core.bat_default_options(), no)
    expect pipe_opts.style_number to be no
    expect pipe_opts.style_changes to be no
    expect pipe_opts.style_header to be no
    set explicit_opts to app_bat_core.bat_default_options()
    set explicit_opts.style_explicit to yes
    set explicit_opts.style_number to yes
    set explicit_opts to app_bat_core.bat_apply_tty_defaults(explicit_opts, no)
    expect explicit_opts.style_number to be yes
end
test "bat: argument parser accepts every documented flag"
    import app_bat_core
    set opts to app_bat_core.bat_parse_args(["-n", "--style=full", "--color=truecolor", "--paging=never", "-l", "python", "-r", "1,3:4", "-H", "2", "--tabs", "2", "--rows=10", "--binary", "text", "--max-bytes=1000", "--no-git", "--diff-base", "x.txt", "--no-tty", "--force-text", "--", "-weird.txt", "a.py"])
    expect length(opts.errors) to be 0
    expect opts.paths to be ["-weird.txt", "a.py"]
    expect opts.language to be "python"
    expect opts.ranges to be [{start: 1, finish: 1}, {start: 3, finish: 4}]
    expect opts.highlight_lines to be [2]
    expect opts.color to be "truecolor"
    expect opts.paging to be "never"
    expect opts.tabs to be 2
    expect opts.rows to be 10
    expect opts.binary to be "text"
    expect opts.max_bytes to be 1000
    expect opts.git to be no
    expect opts.diff_base to be "x.txt"
    expect opts.tty to be "no"
    expect opts.force_text to be yes
    expect opts.style_number to be yes
    expect opts.style_changes to be yes
    expect opts.style_header to be yes
    set plain to app_bat_core.bat_parse_args(["-p"])
    expect plain.plain to be yes
    expect plain.color to be "never"
    expect plain.paging to be "never"
    expect plain.style_number to be no
    expect plain.style_explicit to be yes
    set git to app_bat_core.bat_parse_args(["--git", "--tty"])
    expect git.git to be yes
    expect git.tty to be "yes"
    set help to app_bat_core.bat_parse_args(["--help", "--version", "--list-languages", "--list-themes"])
    expect help.help to be yes
    expect help.version to be yes
    expect help.list_languages to be yes
    expect help.list_themes to be yes
end
test "bat: argument parser reports invalid values"
    import app_bat_core
    set huge to ""
    set huge_index to 0
    while huge_index < 400
        set huge to huge + "9"
        set huge_index to huge_index + 1
    end
    expect text.contains(app_bat_core.bat_parse_args(["--bogus"]).errors[0], "unknown option") to be yes
    expect text.contains(app_bat_core.bat_parse_args(["--tabs", "0"]).errors[0], "1-16") to be yes
    expect text.contains(app_bat_core.bat_parse_args(["--tabs=17"]).errors[0], "1-16") to be yes
    expect text.contains(app_bat_core.bat_parse_args(["--tabs"]).errors[0], "needs a value") to be yes
    expect text.contains(app_bat_core.bat_parse_args(["--rows", "x"]).errors[0], "positive") to be yes
    expect text.contains(app_bat_core.bat_parse_args(["--color=weird"]).errors[0], "invalid color") to be yes
    expect text.contains(app_bat_core.bat_parse_args(["--paging=weird"]).errors[0], "invalid paging") to be yes
    expect text.contains(app_bat_core.bat_parse_args(["--binary=weird"]).errors[0], "invalid binary") to be yes
    expect text.contains(app_bat_core.bat_parse_args(["--theme=nope"]).errors[0], "unknown theme") to be yes
    expect text.contains(app_bat_core.bat_parse_args(["-l", "nope"]).errors[0], "unknown language") to be yes
    expect text.contains(app_bat_core.bat_parse_args(["--style", "nope"]).errors[0], "unknown style") to be yes
    expect text.contains(app_bat_core.bat_parse_args(["--diff-base"]).errors[0], "needs a value") to be yes
    expect text.contains(app_bat_core.bat_parse_args(["--max-bytes", "0"]).errors[0], "positive") to be yes
    set ansi_range to app_bat_core.bat_parse_args(["-r", "\u001b[31m4"])
    expect ansi_range.errors[0] is not nothing to be yes
    expect text.contains(ansi_range.errors[0], "\u001b") to be no
    set ansi_color to app_bat_core.bat_parse_args(["--color=\u001b[31mweird"])
    expect text.contains(ansi_color.errors[0], "invalid color") to be yes
    expect text.contains(ansi_color.errors[0], "\u001b") to be no
    set huge_tabs to app_bat_core.bat_parse_args(["--tabs", huge])
    expect text.contains(huge_tabs.errors[0], "1-16") to be yes
    set huge_rows to app_bat_core.bat_parse_args(["--rows", huge])
    expect length(huge_rows.errors) to be 0
    set huge_bytes to app_bat_core.bat_parse_args(["--max-bytes", huge])
    expect length(huge_bytes.errors) to be 0
end
test "bat: help text documents the interface"
    import app_bat_core
    set help to app_bat_core.bat_help_text()
    expect length(help) > 500 to be yes
    expect text.contains(help, "app-bat") to be yes
    expect text.contains(help, "Usage:") to be yes
    expect text.contains(help, "--theme") to be yes
    expect text.contains(help, "--line-range") to be yes
    expect text.contains(help, "--diff-base") to be yes
    expect text.contains(help, "--force-text") to be yes
end
test "bat: main handles help version lists errors and files"
    import app_bat_core
    set version to app_bat_core.bat_main(["--version"])
    expect version.ok to be yes
    expect version.status to be 0
    set themes to app_bat_core.bat_main(["--list-themes"])
    expect themes.ok to be yes
    set languages to app_bat_core.bat_main(["--list-languages"])
    expect languages.ok to be yes
    set bad to app_bat_core.bat_main(["--bogus"])
    expect bad.ok to be no
    expect bad.status to be 2
    expect text.contains(bad.message, "invalid command line") to be yes
    set missing to app_bat_core.bat_main(["tests/.bat_missing_main.txt"])
    expect missing.ok to be no
    expect missing.status to be 1
    set path to "tests/.bat_main.txt"
    files.write(path, "hello\n")
    set rendered to app_bat_core.bat_main(["-p", path])
    expect rendered.ok to be yes
    expect rendered.status to be 0
    files.delete(path)
end
test "bat: BOM stripping, empty files and extended binary magic"
    import app_bat_core
    expect app_bat_core.bat_strip_bom("\uFEFFhello") to be "hello"
    expect app_bat_core.bat_strip_bom("\uFEFF") to be ""
    expect app_bat_core.bat_strip_bom("hello") to be "hello"
    expect app_bat_core.bat_strip_bom(5) to be "5"
    expect app_bat_core.bat_magic_kind("\u00ff\u00d8\u00ff\u00e0") to be ""
    expect app_bat_core.bat_magic_kind("BM\u0000\u0000") to be ""
    expect app_bat_core.bat_magic_kind("II*\u0000") to be "TIFF"
    expect app_bat_core.bat_magic_kind("MM\u0000*") to be "TIFF"
    expect app_bat_core.bat_magic_kind("RIFF\u0000\u0000\u0000\u0000WEBP") to be "WebP"
    expect app_bat_core.bat_magic_kind("SQLite format 3\u0000") to be "SQLite"
    expect app_bat_core.bat_magic_kind("BZh9") to be "bzip2"
    expect app_bat_core.bat_magic_kind("BZh plans") to be ""
    expect app_bat_core.bat_magic_kind("\u00fd7zXZ\u0000") to be ""
    expect app_bat_core.bat_magic_kind("7z\u00bc\u00af\u001c") to be ""
    expect app_bat_core.bat_magic_kind("\u00cf\u00fa\u00ed\u00fe") to be ""
    expect app_bat_core.bat_magic_kind("\u00ca\u00fe\u00ba\u00be") to be ""
    expect app_bat_core.bat_magic_kind("\u00d0\u00cf\u0011\u00e0") to be ""
    set empty_file to {ok: yes, path: "empty.txt", content: "", lines: [], size: 0, binary: no, too_large: no, message: ""}
    set theme to app_bat_core.bat_theme_palette("ansi-dark")
    set no_base to {ok: no, content: "", message: ""}
    set opts to app_bat_core.bat_default_options()
    set empty_render to app_bat_core.bat_render_file(empty_file, opts, app_bat_core.bat_language_for_path("empty.txt", ""), theme, "none", no_base)
    expect empty_render.count to be 0
    expect empty_render.lines to be []
    set outside to app_bat_core.bat_default_options()
    set outside to app_bat_core.bat_add_range(outside, "5:9")
    set outside_render to app_bat_core.bat_render_file({ok: yes, path: "x.txt", content: "one\n", lines: ["one"], size: 4, binary: no, too_large: no, message: ""}, outside, app_bat_core.bat_language_for_path("x.txt", ""), theme, "none", no_base)
    expect outside_render.count to be 0
    expect outside_render.lines to be []
end
test "bat: diff fallback classifies additions and removals conservatively"
    import app_bat_core
    set all_new to app_bat_core.bat_diff_fallback([], ["a", "b"])
    expect all_new.ok to be no
    expect all_new.statuses to be ["added", "added"]
    expect all_new.added to be 2
    expect all_new.modified to be 0
    expect all_new.removed_count to be 0
    expect all_new.removed_after to be 0
    set all_gone to app_bat_core.bat_diff_fallback(["a", "b"], [])
    expect all_gone.statuses to be []
    expect all_gone.added to be 0
    expect all_gone.removed_count to be 2
    expect all_gone.removed_after to be 2
    set both to app_bat_core.bat_diff_fallback(["a", "b"], ["x", "y", "z"])
    expect both.statuses to be ["modified", "modified", "modified"]
    expect both.modified to be 3
    expect both.removed_count to be 2
    expect both.removed_after to be 0
end
test "bat: load input strips BOM and reports invalid UTF-8"
    import app_bat_core
    set opts to app_bat_core.bat_default_options()
    set bom_path to "tests/.bat_bom.txt"
    files.write(bom_path, "\uFEFF# title\nbody\n")
    set bom to app_bat_core.bat_load_input(bom_path, opts)
    expect bom.ok to be yes
    expect bom.content to be "# title\nbody\n"
    expect bom.lines to be ["# title", "body"]
    expect bom.size to be 16
    set bad_path to "tests/.bat_invalid_utf8.bin"
    bytes.write(bad_path, [255, 254, 65])
    set bad to app_bat_core.bat_load_input(bad_path, opts)
    expect bad.ok to be no
    expect bad.binary to be yes
    expect text.contains(bad.message, "UTF-8") to be yes
    set forced_opts to app_bat_core.bat_default_options()
    set forced_opts.force_text to yes
    set forced to app_bat_core.bat_load_input(bad_path, forced_opts)
    expect forced.ok to be no
    files.delete(bom_path)
    files.delete(bad_path)
end
test "bat: baseline errors cover outside repos missing HEAD and malformed stores"
    import app_bat_core
    set root to "tests/fixtures/gitdir"
    if files.exists(root + "/.app-git-objects") then
        files.delete(root + "/.app-git-objects")
    end
    if files.exists(root + "/.app-git-head") then
        files.delete(root + "/.app-git-head")
    end
    if files.exists(root + "/.app-git-refs") then
        files.delete(root + "/.app-git-refs")
    end
    set outside to app_bat_core.bat_appgit_baseline(root, "tests/.bat_outside.txt")
    expect outside.ok to be no
    expect text.contains(outside.message, "outside") to be yes
    set no_head to app_bat_core.bat_appgit_baseline(root, root + "/tracked.txt")
    expect no_head.ok to be no
    expect text.contains(no_head.message, "HEAD") to be yes
    files.write(root + "/.app-git-objects", "bad not-json\n")
    files.write(root + "/.app-git-head", "refs/heads/main\n")
    files.write(root + "/.app-git-refs", "[]")
    expect app_bat_core.bat_appgit_object(root, "bad") to be nothing
    expect app_bat_core.bat_appgit_head_id(root) to be nothing
    set malformed to app_bat_core.bat_load_baseline(root + "/tracked.txt", app_bat_core.bat_default_options())
    expect malformed.ok to be no
    files.delete(root + "/.app-git-objects")
    files.delete(root + "/.app-git-head")
    files.delete(root + "/.app-git-refs")
end
test "bat: color mode accepts a separated value and leaves files alone"
    import app_bat_core
    set separated to app_bat_core.bat_parse_args(["--color", "never", "file.txt"])
    expect length(separated.errors) to be 0
    expect separated.color to be "never"
    expect separated.paths to be ["file.txt"]
    set fallback to app_bat_core.bat_parse_args(["--color", "file.txt"])
    expect length(fallback.errors) to be 0
    expect fallback.color to be "always"
    expect fallback.paths to be ["file.txt"]
    set attached to app_bat_core.bat_parse_args(["--color=256", "--paging", "never"])
    expect attached.color to be "256"
    expect attached.paging to be "never"
end
test "bat: multiple files keep processing after a missing path"
    import app_bat_core
    set good_path to "tests/.bat_multi_good.txt"
    files.write(good_path, "kept\n")
    set result to app_bat_core.bat_main(["-p", good_path, "tests/.bat_multi_missing.txt", good_path])
    expect result.ok to be no
    expect result.status to be 1
    files.delete(good_path)
end
test "bat: tabs survive sanitising and render as spaces"
    import app_bat_core
    expect app_bat_core.bat_unsafe_codepoint(9) to be no
    expect app_bat_core.bat_unsafe_codepoint(10) to be yes
    expect app_bat_core.bat_unsafe_codepoint(13) to be yes
    expect app_bat_core.bat_unsafe_codepoint(11) to be yes
    expect app_bat_core.bat_sanitize("a\tb") to be "a\tb"
    expect app_bat_core.bat_sanitize("a\nb") to be "a?b"
    set file to {ok: yes, path: "tabs.txt", content: "a\tb\nx\ty\n", lines: ["a\tb", "x\ty"], size: 8, binary: no, too_large: no, message: ""}
    set theme to app_bat_core.bat_theme_palette("ansi-dark")
    set no_base to {ok: no, content: "", message: ""}
    set opts to app_bat_core.bat_default_options()
    set render to app_bat_core.bat_render_file(file, opts, app_bat_core.bat_language_for_path("tabs.txt", ""), theme, "none", no_base)
    expect render.lines[0] to be "a   b"
    expect render.lines[1] to be "x   y"
    set narrow to app_bat_core.bat_default_options()
    set narrow.tabs to 2
    set narrow_render to app_bat_core.bat_render_file(file, narrow, app_bat_core.bat_language_for_path("tabs.txt", ""), theme, "none", no_base)
    expect narrow_render.lines[0] to be "a b"
end
test "bat: force colour and malformed colourfgbg are handled safely"
    import app_bat_core
    set forced_env to {term: "xterm-256color", colorterm: "", colorfgbg: "", bat_theme: "", no_color: "", force_color: "1", home: ""}
    expect app_bat_core.bat_color_profile("auto", forced_env, no) to be "ansi256"
    set blocked_env to {term: "xterm-256color", colorterm: "", colorfgbg: "", bat_theme: "", no_color: "1", force_color: "1", home: ""}
    expect app_bat_core.bat_color_profile("auto", blocked_env, no) to be "none"
    set empty_bg to {term: "xterm-256color", colorterm: "", colorfgbg: "0;", bat_theme: "", no_color: "", force_color: "", home: ""}
    expect app_bat_core.bat_detect_theme(empty_bg) to be "ansi-dark"
    set word_bg to {term: "xterm-256color", colorterm: "", colorfgbg: "0;default", bat_theme: "", no_color: "", force_color: "", home: ""}
    expect app_bat_core.bat_detect_theme(word_bg) to be "ansi-dark"
    set light_bg to {term: "xterm-256color", colorterm: "", colorfgbg: "0;15", bat_theme: "", no_color: "", force_color: "", home: ""}
    expect app_bat_core.bat_detect_theme(light_bg) to be "ansi-light"
    set huge_bg_text to ""
    set huge_bg_index to 0
    while huge_bg_index < 400
        set huge_bg_text to huge_bg_text + "7"
        set huge_bg_index to huge_bg_index + 1
    end
    set huge_bg to {term: "xterm-256color", colorterm: "", colorfgbg: "0;" + huge_bg_text, bat_theme: "", no_color: "", force_color: "", home: ""}
    expect app_bat_core.bat_detect_theme(huge_bg) to be "ansi-light"
end
test "bat: oversized files fail the run with a non-zero status"
    import app_bat_core
    set path to "tests/.bat_too_large.txt"
    files.write(path, "hello\n")
    set result to app_bat_core.bat_main(["-p", "--max-bytes", "3", path])
    expect result.ok to be no
    expect result.status to be 1
    files.delete(path)
end
test "bat: baseline caps, depth guard and root paths"
    import app_bat_core
    set root to "tests/fixtures/gitdir"
    for each harden_path in [root + "/.app-git-objects", root + "/.app-git-head", root + "/.app-git-refs", root + "/harden.txt", "tests/.bat_harden_base.txt"]
        if files.exists(harden_path) then
            files.delete(harden_path)
        end
    end
    set blob to {type: "blob", content: "old\n"}
    set tree to {type: "tree", entries: [{name: "harden.txt", id: "b1", mode: "100644"}]}
    set commit to {type: "commit", tree: "t1", parents: [], author: {name: "a", email: "a", time: 0}, committer: {name: "a", email: "a", time: 0}, message: "m"}
    files.write(root + "/.app-git-objects", "b1 " + json.stringify(blob) + "\n" + "t1 " + json.stringify(tree) + "\n" + "c1 " + json.stringify(commit) + "\n")
    files.write(root + "/.app-git-head", "refs/heads/main\n")
    files.write(root + "/.app-git-refs", json.stringify([{name: "refs/heads/main", id: "c1"}]))
    files.write(root + "/harden.txt", "new\n")
    expect app_bat_core.bat_relative_to("/", "/tmp") to be "tmp"
    expect app_bat_core.bat_relative_to("/", "/") to be ""
    expect app_bat_core.bat_appgit_lookup(root, "b1", ["harden.txt"], 63) to be "old\n"
    expect app_bat_core.bat_appgit_lookup(root, "t1", ["harden.txt"], 64) to be nothing
    expect app_bat_core.bat_appgit_object_limited(root, "b1", 3) to be nothing
    expect app_bat_core.bat_appgit_head_id_limited(root, 3) to be nothing
    expect app_bat_core.bat_appgit_baseline_limited(root, root + "/harden.txt", 3).ok to be no
    set opts to app_bat_core.bat_default_options()
    set opts.style_changes to yes
    set opts.max_bytes to 3
    expect app_bat_core.bat_needs_baseline(opts) to be yes
    set plain to app_bat_core.bat_default_options()
    expect app_bat_core.bat_needs_baseline(plain) to be no
    set capped to app_bat_core.bat_load_baseline(root + "/harden.txt", opts)
    expect capped.ok to be no
    files.write("tests/.bat_harden_base.txt", "older\n")
    set base_opts to app_bat_core.bat_default_options()
    set base_opts.diff_base to "tests/.bat_harden_base.txt"
    set base_opts.max_bytes to 3
    set base_capped to app_bat_core.bat_load_baseline(root + "/harden.txt", base_opts)
    expect base_capped.ok to be no
    expect text.contains(base_capped.message, "above") to be yes
    set still_ok to app_bat_core.bat_main(["-p", root + "/harden.txt"])
    expect still_ok.ok to be yes
    for each cleanup_path in [root + "/.app-git-objects", root + "/.app-git-head", root + "/.app-git-refs", root + "/harden.txt", "tests/.bat_harden_base.txt"]
        if files.exists(cleanup_path) then
            files.delete(cleanup_path)
        end
    end
end
test "bat: git store rejects malformed refs and tree entries"
    import app_bat_core
    set root to "tests/fixtures/gitdir"
    for each malformed_path in [root + "/.app-git-objects", root + "/.app-git-head", root + "/.app-git-refs", root + "/ok.txt"]
        if files.exists(malformed_path) then
            files.delete(malformed_path)
        end
    end
    files.write(root + "/.app-git-head", "refs/heads/main\n")
    files.write(root + "/.app-git-refs", json.stringify(["bad", {name: "refs/heads/main"}, {name: "refs/heads/main", id: 5}]))
    expect app_bat_core.bat_appgit_head_id(root) to be nothing
    set blob to {type: "blob", content: "ok\n"}
    set tree to {type: "tree", entries: ["bad", {name: "x", id: 7}, {name: "ok.txt", id: "b1", mode: "100644"}]}
    set commit to {type: "commit", tree: "t1", parents: [], author: {name: "a", email: "a", time: 0}, committer: {name: "a", email: "a", time: 0}, message: "m"}
    files.write(root + "/.app-git-objects", "b1 " + json.stringify(blob) + "\n" + "t1 " + json.stringify(tree) + "\n" + "c1 " + json.stringify(commit) + "\n")
    files.write(root + "/.app-git-refs", json.stringify([{name: "refs/heads/main", id: "c1"}]))
    expect app_bat_core.bat_appgit_head_id(root) to be "c1"
    expect app_bat_core.bat_appgit_lookup(root, "t1", ["bad"], 0) to be nothing
    expect app_bat_core.bat_appgit_lookup(root, "t1", ["x"], 0) to be nothing
    expect app_bat_core.bat_appgit_lookup(root, "t1", ["ok.txt"], 0) to be "ok\n"
    expect app_bat_core.bat_appgit_lookup(root, 5, ["ok.txt"], 0) to be nothing
    expect app_bat_core.bat_appgit_lookup(root, "t1", "ok.txt", 0) to be nothing
    files.write(root + "/ok.txt", "ok\n")
    set baseline to app_bat_core.bat_appgit_baseline(root, root + "/ok.txt")
    expect baseline.ok to be yes
    expect baseline.content to be "ok\n"
    files.write(root + "/.app-git-objects", "t1 " + json.stringify({type: "tree", entries: []}) + "\n" + "c1 " + json.stringify({type: "commit", tree: 9, parents: [], author: {name: "a", email: "a", time: 0}, committer: {name: "a", email: "a", time: 0}, message: "m"}) + "\n")
    set bad_commit to app_bat_core.bat_appgit_baseline(root, root + "/ok.txt")
    expect bad_commit.ok to be no
    files.delete(root + "/.app-git-objects")
    files.delete(root + "/.app-git-head")
    files.delete(root + "/.app-git-refs")
    files.delete(root + "/ok.txt")
end
test "bat: terminal modes normalise case and dumb terminals fall back"
    import app_bat_core
    expect app_bat_core.bat_resolve_tty("YES") to be yes
    expect app_bat_core.bat_resolve_tty(" false ") to be no
    set detected to app_bat_core.bat_resolve_tty("auto")
    expect detected is yes or detected is no to be yes
    set env to {term: "xterm-256color", colorterm: "", colorfgbg: "", bat_theme: "", no_color: "", force_color: "", home: ""}
    expect app_bat_core.bat_color_profile(" ALWAYS ", env, no) to be "ansi256"
    expect app_bat_core.bat_color_profile("AUTO", env, no) to be "none"
    expect app_bat_core.bat_color_profile("24bit", env, no) to be "truecolor"
    expect app_bat_core.bat_paging_enabled(" Always ", no) to be yes
    expect app_bat_core.bat_paging_enabled("NEVER", yes) to be no
    set dumb to {term: "dumb", colorterm: "", colorfgbg: "", bat_theme: "", no_color: "", force_color: "", home: ""}
    expect app_bat_core.bat_color_profile("auto", dumb, yes) to be "none"
    set forced_dumb to {term: "dumb", colorterm: "", colorfgbg: "", bat_theme: "", no_color: "", force_color: "1", home: ""}
    expect app_bat_core.bat_color_profile("auto", forced_dumb, yes) to be "ansi16"
end
test "bat: shebang detection covers modern interpreters"
    import app_bat_core
    expect app_bat_core.bat_language_from_shebang("#!/bin/dash").name to be "Shell"
    expect app_bat_core.bat_language_from_shebang("#!/usr/bin/env ash").name to be "Shell"
    expect app_bat_core.bat_language_from_shebang("#!/usr/bin/env csh").name to be "Shell"
    expect app_bat_core.bat_language_from_shebang("#!/usr/bin/env ts-node").name to be "TypeScript"
    expect app_bat_core.bat_language_from_shebang("#!/usr/bin/env tsx").name to be "TypeScript"
    expect app_bat_core.bat_language_from_shebang("#!/usr/bin/env runhaskell").name to be "Haskell"
    expect app_bat_core.bat_language_from_shebang("#!/usr/bin/env node").name to be "JavaScript"
    expect app_bat_core.bat_language_from_shebang("#!/usr/bin/env fish").name to be "Shell"
    expect app_bat_core.bat_language_from_shebang("#!/usr/bin/env python3.11").name to be "Python"
    expect app_bat_core.bat_language_from_shebang("#!/usr/bin/env -S bash -eu").name to be "Shell"
    expect app_bat_core.bat_language_from_shebang("#!/usr/bin/env node --hash-seed=1").name to be "JavaScript"
    expect app_bat_core.bat_language_from_shebang("#!/usr/bin/perl -MHash::Util").name to be "Perl"
    expect app_bat_core.bat_language_from_shebang("#!/bin/bash --nonsense-ash").name to be "Shell"
end
test "bat: paging option accepts optional and separated values"
    import app_bat_core
    set bare to app_bat_core.bat_parse_args(["--paging"])
    expect length(bare.errors) to be 0
    expect bare.paging to be "always"
    set recognised to app_bat_core.bat_parse_args(["--paging", "AUTO"])
    expect length(recognised.errors) to be 0
    expect recognised.paging to be "auto"
    set path to app_bat_core.bat_parse_args(["--paging", "file.txt"])
    expect length(path.errors) to be 0
    expect path.paging to be "always"
    expect path.paths to be ["file.txt"]
    set flag to app_bat_core.bat_parse_args(["--paging", "--no-tty", "file.txt"])
    expect length(flag.errors) to be 0
    expect flag.paging to be "always"
    expect flag.tty to be "no"
    expect flag.paths to be ["file.txt"]
    set stdin_mode to app_bat_core.bat_parse_args(["--paging", "-"])
    expect length(stdin_mode.errors) to be 0
    expect stdin_mode.paths to be ["-"]
    set typo to app_bat_core.bat_parse_args(["--paging", "weird"])
    expect length(typo.errors) to be 1
    expect text.contains(typo.errors[0], "invalid paging") to be yes
    expect text.contains(app_bat_core.bat_parse_args(["--paging=weird"]).errors[0], "invalid paging") to be yes
end
test "bat: tokenizers stay linear on long single-line input"
    import app_bat_core
    set js_parts to []
    set js_blocks to 4000
    set js_index to 0
    while js_index < js_blocks
        append("js_parts", "/*a*/")
        set js_index to js_index + 1
    end
    set js_line to text.join(js_parts, "")
    set js_result to app_bat_core.bat_highlight_line(js_line, app_bat_core.bat_language_by_name("JavaScript"), app_bat_core.bat_initial_highlight_state())
    expect length(js_result.tokens) to be js_blocks
    set md_parts to []
    set md_links to 3000
    set md_index to 0
    while md_index < md_links
        append("md_parts", "[x](y)")
        set md_index to md_index + 1
    end
    set md_line to text.join(md_parts, "")
    set md_result to app_bat_core.bat_highlight_line(md_line, app_bat_core.bat_language_by_name("Markdown"), app_bat_core.bat_initial_highlight_state())
    expect length(md_result.tokens) to be md_links
    set html_parts to []
    set html_blocks to 3000
    set html_index to 0
    while html_index < html_blocks
        append("html_parts", "<!--a-->")
        set html_index to html_index + 1
    end
    set html_line to text.join(html_parts, "")
    set html_result to app_bat_core.bat_highlight_line(html_line, app_bat_core.bat_language_by_name("HTML"), app_bat_core.bat_initial_highlight_state())
    expect length(html_result.tokens) to be html_blocks
    set entity_parts to []
    set entity_count to 3000
    set entity_index to 0
    while entity_index < entity_count
        append("entity_parts", "&amp;")
        set entity_index to entity_index + 1
    end
    set entity_line to text.join(entity_parts, "")
    set entity_result to app_bat_core.bat_highlight_line(entity_line, app_bat_core.bat_language_by_name("XML"), app_bat_core.bat_initial_highlight_state())
    expect length(entity_result.tokens) to be entity_count
    set lone_brackets to []
    set lone_count to 8000
    set lone_index to 0
    while lone_index < lone_count
        append("lone_brackets", "[")
        set lone_index to lone_index + 1
    end
    set bracket_result to app_bat_core.bat_highlight_line(text.join(lone_brackets, ""), app_bat_core.bat_language_by_name("Markdown"), app_bat_core.bat_initial_highlight_state())
    expect length(bracket_result.tokens) to be lone_count
    set lone_ampersands to []
    set amp_index to 0
    while amp_index < lone_count
        append("lone_ampersands", "&")
        set amp_index to amp_index + 1
    end
    set amp_result to app_bat_core.bat_highlight_line(text.join(lone_ampersands, ""), app_bat_core.bat_language_by_name("XML"), app_bat_core.bat_initial_highlight_state())
    expect length(amp_result.tokens) to be lone_count
    set triple_parts to []
    set triple_count to 3000
    set triple_index to 0
    while triple_index < triple_count
        append("triple_parts", "\"\"\"a\"\"\"")
        set triple_index to triple_index + 1
    end
    set triple_result to app_bat_core.bat_highlight_line(text.join(triple_parts, ""), app_bat_core.bat_language_by_name("Python"), app_bat_core.bat_initial_highlight_state())
    expect length(triple_result.tokens) to be triple_count
end
test "bat: explicit diff-base failures set error status"
    import app_bat_core
    set path to "tests/.bat_diffbase_input.txt"
    set missing_base to "tests/.bat_diffbase_missing.txt"
    set big_base to "tests/.bat_diffbase_big.txt"
    set good_base to "tests/.bat_diffbase_good.txt"
    for each diff_path in [path, missing_base, big_base, good_base]
        if files.exists(diff_path) then
            files.delete(diff_path)
        end
    end
    files.write(path, "n\n")
    set missing to app_bat_core.bat_main(["-p", "--style", "changes", "--diff-base", missing_base, path])
    expect missing.ok to be no
    expect missing.status to be 1
    files.write(big_base, "older line\n")
    set capped to app_bat_core.bat_main(["-p", "--style", "changes", "--max-bytes", "3", "--diff-base", big_base, path])
    expect capped.ok to be no
    expect capped.status to be 1
    files.write(good_base, "old\n")
    set good to app_bat_core.bat_main(["-p", "--style", "changes", "--diff-base", good_base, path])
    expect good.ok to be yes
    expect good.status to be 0
    for each cleanup_diff in [path, missing_base, big_base, good_base]
        if files.exists(cleanup_diff) then
            files.delete(cleanup_diff)
        end
    end
end
test "bat: invalid UTF-8 with explicit text mode fails the run"
    import app_bat_core
    set path to "tests/.bat_invalid_policy.bin"
    bytes.write(path, [255, 254, 65])
    set summary to app_bat_core.bat_main(["-p", path])
    expect summary.ok to be yes
    expect summary.status to be 0
    set text_mode to app_bat_core.bat_main(["-p", "--binary", "text", path])
    expect text_mode.ok to be no
    expect text_mode.status to be 1
    set forced to app_bat_core.bat_main(["-p", "--force-text", path])
    expect forced.ok to be no
    expect forced.status to be 1
    files.delete(path)
end
test "bat: extended ASCII-safe binary magic headers"
    import app_bat_core
    expect app_bat_core.bat_magic_kind("Rar!\u001a\u0007\u0000") to be "RAR"
    expect app_bat_core.bat_magic_kind("Rar! text") to be ""
    set reported to app_bat_core.bat_binary_check("Rar!\u001a\u0007\u0000")
    expect reported.binary to be yes
    expect reported.reason to be "RAR"
end
test "bat: binary policy and unreadable directories set status"
    import app_bat_core
    set path to "tests/.bat_policy.bin"
    files.write(path, "a\u0000b")
    set summary to app_bat_core.bat_main(["-p", path])
    expect summary.ok to be yes
    expect summary.status to be 0
    set refused to app_bat_core.bat_main(["-p", "--binary", "refuse", path])
    expect refused.ok to be no
    expect refused.status to be 1
    set text_mode to app_bat_core.bat_main(["-p", "--binary", "text", path])
    expect text_mode.ok to be yes
    expect text_mode.status to be 0
    set directory to app_bat_core.bat_load_input("tests/fixtures", app_bat_core.bat_default_options())
    expect directory.ok to be no
    expect directory.binary to be no
    files.delete(path)
end

