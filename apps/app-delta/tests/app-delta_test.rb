test "delta: text, padding and line splitting helpers"
    import app_delta_util
    import app_delta_diff
    import app_delta_render
    import app_delta_cli
    expect app_delta_util.du_text(nothing) to be ""
    expect app_delta_util.du_text(7) to be "7"
    expect app_delta_util.du_min(3, 5) to be 3
    expect app_delta_util.du_max(3, 5) to be 5
    expect app_delta_util.du_slice("abcdef", 2, 3) to be "cde"
    expect app_delta_util.du_slice("abc", -1, 2) to be "ab"
    expect app_delta_util.du_slice("abc", 9, 2) to be ""
    expect app_delta_util.du_clamp(9, 1, 3) to be 3
    expect app_delta_util.du_contains([1, 2], 2) to be yes
    expect app_delta_util.du_contains_ci(["FROM"], "from") to be yes
    expect app_delta_util.du_drop_last([1, 2, 3]) to be [1, 2]
    expect app_delta_util.du_pad_left("7", 3) to be "  7"
    expect app_delta_util.du_pad_right("7", 3) to be "7  "
    expect app_delta_util.du_fit_text("abcdef", 4) to be "abc~"
    expect app_delta_util.du_fit_text("abc", 4) to be "abc"
    expect app_delta_util.du_repeat_space(3) to be "   "
    expect app_delta_util.du_split_lines("") to be []
    expect app_delta_util.du_split_lines("a\n") to be ["a"]
    expect app_delta_util.du_split_lines("a\r\nb\r\n") to be ["a", "b"]
    expect app_delta_util.du_split_lines("a\rb") to be ["a", "b"]
    expect app_delta_util.du_split_lines("a\n\nb") to be ["a", "", "b"]
    expect app_delta_util.du_expand_tabs("a\tb", 4) to be "a   b"
    expect app_delta_util.du_sanitize("a\u0000b") to be "a?b"
    expect app_delta_util.du_is_blank(" \t") to be yes
    expect app_delta_util.du_is_blank("x") to be no
end

test "delta: integer, digit and membership helpers"
    import app_delta_util
    import app_delta_diff
    import app_delta_render
    import app_delta_cli
    expect app_delta_util.du_is_digit("7") to be yes
    expect app_delta_util.du_is_digit("x") to be no
    expect app_delta_util.du_digit_value("0007") to be 7
    expect app_delta_util.du_digit_value("7x") to be nothing
    expect app_delta_util.du_positive_int("7") to be 7
    expect app_delta_util.du_positive_int("+3") to be 3
    expect app_delta_util.du_positive_int("0") to be nothing
    expect app_delta_util.du_positive_int("-2") to be nothing
    expect app_delta_util.du_integer("-12") to be -12
    expect app_delta_util.du_integer("+12") to be 12
    expect app_delta_util.du_integer("x") to be nothing
    expect app_delta_util.du_is_ident_start("_") to be yes
    expect app_delta_util.du_is_ident_char("9") to be yes
    expect app_delta_util.du_is_operator("+") to be yes
    expect app_delta_util.du_is_punctuation("(") to be yes
end

test "delta: terminal tty colour profiles and theme selection"
    import app_delta_util
    import app_delta_diff
    import app_delta_render
    import app_delta_cli
    expect app_delta_util.du_parse_octal("10") to be 8
    expect app_delta_util.du_parse_octal("08") to be nothing
    expect app_delta_util.du_fdinfo_is_tty("pos:\t0\nflags:\t0100002\n") to be yes
    expect app_delta_util.du_fdinfo_is_tty("pos:\t0\nflags:\t0100001\n") to be no
    expect app_delta_util.du_resolve_tty("yes") to be yes
    expect app_delta_util.du_resolve_tty("no") to be no
    set env to {term: "xterm-256color", colorterm: "", colorfgbg: "", bat_theme: "", delta_theme: "", no_color: "", force_color: "", columns: "", home: ""}
    expect app_delta_util.du_color_profile("never", env, yes) to be "none"
    expect app_delta_util.du_color_profile("always", env, no) to be "ansi256"
    expect app_delta_util.du_color_profile("16", env, yes) to be "ansi16"
    expect app_delta_util.du_color_profile("256", env, no) to be "ansi256"
    expect app_delta_util.du_color_profile("truecolor", env, no) to be "truecolor"
    expect app_delta_util.du_color_profile("auto", env, no) to be "none"
    set true_env to {term: "xterm-256color", colorterm: "truecolor", colorfgbg: "", bat_theme: "", delta_theme: "", no_color: "", force_color: "", columns: "", home: ""}
    expect app_delta_util.du_color_profile("auto", true_env, yes) to be "truecolor"
    set light_env to {term: "xterm-256color", colorterm: "", colorfgbg: "0;15", bat_theme: "", delta_theme: "", no_color: "", force_color: "", columns: "", home: ""}
    expect app_delta_util.du_detect_theme(light_env) to be "ansi-light"
    set named_env to {term: "xterm-256color", colorterm: "", colorfgbg: "", bat_theme: "", delta_theme: "DRACULA", no_color: "", force_color: "", columns: "", home: ""}
    expect app_delta_util.du_resolve_theme("auto", named_env) to be "dracula"
    expect app_delta_util.du_resolve_theme("bogus", env) to be "ansi-dark"
    expect length(app_delta_util.du_theme_names()) to be 8
    expect app_delta_util.du_known_theme("monokai") to be yes
    expect app_delta_util.du_known_theme("nope") to be no
    expect app_delta_util.du_paging_enabled("always", no) to be yes
    expect app_delta_util.du_paging_enabled("never", yes) to be no
    expect app_delta_util.du_paging_enabled("auto", no) to be no
end

test "delta: ANSI fallbacks and theme palettes"
    import app_delta_util
    import app_delta_diff
    import app_delta_render
    import app_delta_cli
    set red to {r: 255, g: 0, b: 0, bold: no, dim: no, italic: no, underline: no}
    expect app_delta_util.du_ansi(red, "none") to be ""
    expect app_delta_util.du_ansi(red, "ansi16") to be "\u001b[91m"
    expect app_delta_util.du_ansi(red, "ansi256") to be "\u001b[38;5;196m"
    expect app_delta_util.du_ansi(red, "truecolor") to be "\u001b[38;2;255;0;0m"
    set monokai to app_delta_util.du_theme_palette("monokai")
    expect app_delta_util.du_theme_style(monokai, "keyword").r to be 249
    expect app_delta_util.du_theme_style(monokai, "keyword").bold to be yes
    expect app_delta_util.du_theme_style(monokai, "added").r to be 166
    expect app_delta_util.du_theme_style(monokai, "removed").r to be 249
    expect app_delta_util.du_theme_palette("github-light").keyword.r to be app_delta_util.du_theme_palette("github").keyword.r
end

test "delta: language detection and syntax highlighting"
    import app_delta_util
    import app_delta_diff
    import app_delta_render
    import app_delta_cli
    expect app_delta_util.du_language_by_name("py").name to be "Python"
    expect app_delta_util.du_language_for_filename("Dockerfile").name to be "Dockerfile"
    expect app_delta_util.du_language_for_filename("Makefile").name to be "Makefile"
    expect app_delta_util.du_language_for_extension(".rb").name to be "Redblue"
    expect app_delta_util.du_language_from_shebang("#!/usr/bin/env python3").name to be "Python"
    expect app_delta_util.du_language_for_path("notes.unknown", "").name to be "Plain Text"
    set py to app_delta_util.du_language_by_name("Python")
    set state to app_delta_util.du_initial_highlight_state()
    set comment to app_delta_util.du_highlight_line("# hi", py, state)
    expect comment.tokens[0].style to be "comment"
    set assign to app_delta_util.du_highlight_line("x = 42", py, state)
    expect assign.tokens[0].style to be "variable"
    expect assign.tokens[2].style to be "operator"
    expect assign.tokens[4].style to be "number"
    set keyword to app_delta_util.du_highlight_line("return True", py, state)
    expect keyword.tokens[0].style to be "keyword"
    expect keyword.tokens[2].style to be "constant"
end

test "delta: parse a git unified diff with line numbers"
    import app_delta_util
    import app_delta_diff
    import app_delta_render
    import app_delta_cli
    set sample to "diff --git a/app.py b/app.py\nindex 111..222 100644\n--- a/app.py\n+++ b/app.py\n@@ -1,4 +1,5 @@ section\n def greet(name):\n-    print(\"hello \" + name)\n+    print(\"hi \" + name)\n+    return True\n # comment\n"
    set parsed to app_delta_diff.dd_parse_diff(sample)
    expect parsed.ok to be yes
    expect parsed.crlf to be no
    expect length(parsed.files) to be 1
    set file to parsed.files[0]
    expect file.old_path to be "app.py"
    expect file.new_path to be "app.py"
    expect file.status to be "modified"
    expect file.adds to be 2
    expect file.dels to be 1
    expect file.old_max to be 4
    expect file.new_max to be 5
    expect length(file.hunks) to be 1
    set hunk to file.hunks[0]
    expect hunk.old_start to be 1
    expect hunk.old_count to be 4
    expect hunk.new_start to be 1
    expect hunk.new_count to be 5
    expect hunk.section to be "section"
    expect length(hunk.lines) to be 5
    expect hunk.lines[0].kind to be "context"
    expect hunk.lines[0].old_num to be 1
    expect hunk.lines[0].new_num to be 1
    expect hunk.lines[1].kind to be "del"
    expect hunk.lines[1].old_num to be 2
    expect hunk.lines[1].new_num to be nothing
    expect hunk.lines[2].kind to be "add"
    expect hunk.lines[2].old_num to be nothing
    expect hunk.lines[2].new_num to be 2
    expect hunk.lines[4].kind to be "context"
    expect hunk.lines[4].old_num to be 3
    expect hunk.lines[4].new_num to be 4
end

test "delta: parse multiple files, renames, binaries and deletions"
    import app_delta_util
    import app_delta_diff
    import app_delta_render
    import app_delta_cli
    set sample to "diff --git a/old.txt b/new.txt\nsimilarity index 80%\nrename from old.txt\nrename to new.txt\n--- a/old.txt\n+++ b/new.txt\n@@ -1,2 +1,2 @@\n keep\n-old\n+new\ndiff --git a/logo.png b/logo.png\nindex 111..222 100644\nBinary files a/logo.png and b/logo.png differ\ndiff --git a/gone.txt b/gone.txt\ndeleted file mode 100644\n--- a/gone.txt\n+++ /dev/null\n@@ -1 +0,0 @@\n-bye\n"
    set parsed to app_delta_diff.dd_parse_diff(sample)
    expect parsed.ok to be yes
    expect length(parsed.files) to be 3
    set renamed to parsed.files[0]
    expect renamed.status to be "renamed"
    expect renamed.display to be "old.txt -> new.txt"
    expect renamed.similarity to be "80%"
    expect renamed.adds to be 1
    expect renamed.dels to be 1
    set binary to parsed.files[1]
    expect binary.is_binary to be yes
    expect binary.status to be "binary"
    expect text.contains(binary.binary_message, "Binary files") to be yes
    expect length(binary.hunks) to be 0
    set deleted to parsed.files[2]
    expect deleted.status to be "deleted"
    expect deleted.display to be "gone.txt"
    expect deleted.adds to be 0
    expect deleted.dels to be 1
end

test "delta: parse plain diffs, CRLF input and no-newline markers"
    import app_delta_util
    import app_delta_diff
    import app_delta_render
    import app_delta_cli
    set plain to "--- one.txt\t2020-01-01\n+++ one.txt\t2020-01-02\n@@ -1 +1 @@\n-a\n+b\n--- two.txt\t2020-01-01\n+++ two.txt\t2020-01-02\n@@ -1 +1 @@\n-c\n+d\n"
    set plain_parsed to app_delta_diff.dd_parse_diff(plain)
    expect plain_parsed.ok to be yes
    expect length(plain_parsed.files) to be 2
    expect plain_parsed.files[0].new_path to be "one.txt"
    expect plain_parsed.files[1].new_path to be "two.txt"
    set crlf to "diff --git a/x.txt b/x.txt\r\n--- a/x.txt\r\n+++ b/x.txt\r\n@@ -1 +1 @@\r\n-old\r\n+new\r\n"
    set crlf_parsed to app_delta_diff.dd_parse_diff(crlf)
    expect crlf_parsed.ok to be yes
    expect crlf_parsed.crlf to be yes
    expect crlf_parsed.files[0].crlf to be yes
    expect crlf_parsed.files[0].hunks[0].lines[0].text to be "old"
    set no_newline to "--- a.txt\n+++ b.txt\n@@ -1 +1 @@\n-old\n+new\n\\ No newline at end of file\n"
    set marker_parsed to app_delta_diff.dd_parse_diff(no_newline)
    set marker_file to marker_parsed.files[0]
    set marker_hunk to marker_file.hunks[0]
    expect marker_hunk.lines[length(marker_hunk.lines) - 1].kind to be "no_newline"
    expect text.contains(marker_hunk.lines[length(marker_hunk.lines) - 1].text, "No newline") to be yes
end

test "delta: reject empty and non-diff input"
    import app_delta_util
    import app_delta_diff
    import app_delta_render
    import app_delta_cli
    expect app_delta_diff.dd_parse_diff("").ok to be no
    expect app_delta_diff.dd_parse_diff("just some prose\n").ok to be no
    set parsed to app_delta_diff.dd_parse_diff("prose\n")
    expect text.contains(parsed.message, "unified diff") to be yes
end

test "delta: word level spans isolate changed text"
    import app_delta_util
    import app_delta_diff
    import app_delta_render
    import app_delta_cli
    set changed to app_delta_diff.dd_word_spans("abc", "axc")
    expect changed.old.start to be 1
    expect changed.old.finish to be 2
    expect changed.new.start to be 1
    expect changed.new.finish to be 2
    set inserted to app_delta_diff.dd_word_spans("hello world", "hello brave world")
    expect inserted.old.start to be 6
    expect inserted.old.finish to be 6
    expect inserted.new.start to be 6
    expect inserted.new.finish to be 12
    expect app_delta_diff.dd_word_spans("same", "same") to be nothing
end

test "delta: unified rendering keeps hunk headers and both line numbers"
    import app_delta_util
    import app_delta_diff
    import app_delta_render
    import app_delta_cli
    set sample to "diff --git a/app.py b/app.py\n--- a/app.py\n+++ b/app.py\n@@ -1,4 +1,5 @@ section\n def greet(name):\n-    print(\"hello \" + name)\n+    print(\"hi \" + name)\n+    return True\n # comment\n"
    set parsed to app_delta_diff.dd_parse_diff(sample)
    set options to app_delta_cli.dc_default_options()
    set options.mode to "unified"
    set theme to app_delta_util.du_theme_palette("ansi-dark")
    set lines to app_delta_render.dr_unified_lines(parsed.files, options, theme, "none")
    set joined to text.join(lines, "\n")
    expect text.contains(joined, "=== app.py ===") to be yes
    expect text.contains(joined, "@@ -1,4 +1,5 @@ section") to be yes
    expect text.contains(joined, "1 1   def greet(name):") to be yes
    expect text.contains(joined, "2   -     print(\"hello \" + name)") to be yes
    expect text.contains(joined, "  2 +     print(\"hi \" + name)") to be yes
    expect text.contains(joined, "3 4   # comment") to be yes
    expect text.contains(joined, "\u001b[") to be no
end

test "delta: side by side rendering pairs changes and keeps semantics"
    import app_delta_util
    import app_delta_diff
    import app_delta_render
    import app_delta_cli
    set sample to "diff --git a/app.py b/app.py\n--- a/app.py\n+++ b/app.py\n@@ -1,4 +1,5 @@ section\n def greet(name):\n-    print(\"hello \" + name)\n+    print(\"hi \" + name)\n+    return True\n # comment\n"
    set parsed to app_delta_diff.dd_parse_diff(sample)
    set options to app_delta_cli.dc_default_options()
    set options.mode to "side"
    set options.width to 90
    set theme to app_delta_util.du_theme_palette("ansi-dark")
    set lines to app_delta_render.dr_side_lines(parsed.files, options, theme, "none")
    set joined to text.join(lines, "\n")
    expect text.contains(joined, "@@ -1,4 +1,5 @@ section") to be yes
    expect text.contains(joined, "1 def greet(name):") to be yes
    expect text.contains(joined, "| 1 def greet(name):") to be yes
    expect text.contains(joined, "2     print(\"hello \" + name)") to be yes
    expect text.contains(joined, "| 2     print(\"hi \" + name)") to be yes
    expect text.contains(joined, "| 3     return True") to be yes
    expect text.contains(joined, "3 # comment") to be yes
    expect text.contains(joined, "| 4 # comment") to be yes
    expect app_delta_diff.dd_count_hunks(parsed.files) to be 1
end

test "delta: ANSI highlighting applies to added and removed lines"
    import app_delta_util
    import app_delta_diff
    import app_delta_render
    import app_delta_cli
    set sample to "diff --git a/app.py b/app.py\n--- a/app.py\n+++ b/app.py\n@@ -1,2 +1,2 @@\n def greet(name):\n-    print(\"hello \" + name)\n+    print(\"hi \" + name)\n"
    set options to app_delta_cli.dc_default_options()
    set options.mode to "unified"
    set options.color to "always"
    set options.theme to "monokai"
    set env to {term: "xterm-256color", colorterm: "truecolor", colorfgbg: "", bat_theme: "", delta_theme: "", no_color: "", force_color: "", columns: "", home: ""}
    set result to app_delta_cli.dc_process(sample, options, env, yes)
    expect result.ok to be yes
    expect text.contains(result.output, "\u001b[") to be yes
    expect result.profile to be "truecolor"
    set github_options to app_delta_cli.dc_default_options()
    set github_options.mode to "unified"
    set github_options.color to "always"
    set github_options.theme to "github"
    set github_result to app_delta_cli.dc_process(sample, github_options, env, yes)
    expect github_result.output is not result.output to be yes
end

test "delta: raw mode preserves bytes and never leaks ANSI"
    import app_delta_util
    import app_delta_diff
    import app_delta_render
    import app_delta_cli
    set sample to "diff --git a/x.txt b/x.txt\r\n--- a/x.txt\r\n+++ b/x.txt\r\n@@ -1 +1 @@\r\n-old\r\n+new\r\n"
    set options to app_delta_cli.dc_default_options()
    set options.raw to yes
    set options.color to "always"
    set env to {term: "xterm-256color", colorterm: "truecolor", colorfgbg: "", bat_theme: "", delta_theme: "", no_color: "", force_color: "", columns: "", home: ""}
    set result to app_delta_cli.dc_process(sample, options, env, yes)
    expect result.ok to be yes
    expect result.output to be sample
    expect text.contains(result.output, "\u001b[") to be no
    expect text.contains(result.output, "\r\n") to be yes
end

test "delta: navigation moves across hunks and files and quits cleanly"
    import app_delta_util
    import app_delta_diff
    import app_delta_render
    import app_delta_cli
    set sample to "diff --git a/a.py b/a.py\n--- a/a.py\n+++ b/a.py\n@@ -1 +1 @@\n-a\n+b\n@@ -10 +10 @@\n-c\n+d\ndiff --git a/b.py b/b.py\n--- a/b.py\n+++ b/b.py\n@@ -1 +1 @@\n-e\n+f\n"
    set parsed to app_delta_diff.dd_parse_diff(sample)
    set state to app_delta_diff.dd_first_position(parsed.files)
    expect state.file to be 0
    expect state.hunk to be 0
    set state to app_delta_diff.dd_next_hunk(state, parsed.files)
    expect state.file to be 0
    expect state.hunk to be 1
    set state to app_delta_diff.dd_next_hunk(state, parsed.files)
    expect state.file to be 1
    expect state.hunk to be 0
    set state to app_delta_diff.dd_prev_hunk(state, parsed.files)
    expect state.file to be 0
    expect state.hunk to be 1
    set state to app_delta_diff.dd_next_file(state, parsed.files)
    expect state.file to be 1
    set state to app_delta_diff.dd_prev_file(state, parsed.files)
    expect state.file to be 0
    set applied to app_delta_diff.dd_apply_key(state, "j", parsed.files)
    expect applied.status to be "ok"
    expect applied.state.hunk to be 1
    set quit to app_delta_diff.dd_apply_key(state, "q", parsed.files)
    expect quit.status to be "quit"
    expect quit.state.quit to be yes
    set start to app_delta_diff.dd_apply_key(state, "g", parsed.files)
    expect start.state.hunk to be 0
    set finish to app_delta_diff.dd_apply_key(state, "G", parsed.files)
    expect finish.state.file to be 1
    set unknown to app_delta_diff.dd_apply_key(state, "z", parsed.files)
    expect unknown.status to be "unknown"
    expect text.contains(app_delta_diff.dd_position_label(state, parsed.files), "file 1/2") to be yes
end

test "delta: pagination windows and hunk offsets"
    import app_delta_util
    import app_delta_diff
    import app_delta_render
    import app_delta_cli
    set pages to app_delta_render.dr_pages(["a", "b", "c", "d", "e"], 2)
    expect length(pages) to be 3
    expect length(pages[0]) to be 2
    expect length(pages[2]) to be 1
    set window to app_delta_render.dr_window(["a", "b", "c", "d"], 1, 2)
    expect window to be ["b", "c"]
    set sample to "diff --git a/a.py b/a.py\n--- a/a.py\n+++ b/a.py\n@@ -1 +1 @@\n-a\n+b\n@@ -10 +10 @@\n-c\n+d\n"
    set parsed to app_delta_diff.dd_parse_diff(sample)
    set options to app_delta_cli.dc_default_options()
    set options.mode to "unified"
    set theme to app_delta_util.du_theme_palette("ansi-dark")
    set lines to app_delta_render.dr_render(parsed.files, options, theme, "none")
    set offsets to app_delta_render.dr_hunk_offsets(parsed.files, lines)
    expect length(offsets) to be 2
    expect offsets[0].file to be 0
    expect offsets[1].hunk to be 1
    expect offsets[0].index < offsets[1].index to be yes
    expect text.contains(lines[offsets[0].index], "@@ -1") to be yes
end

test "delta: command line parser accepts layouts themes and viewer positions"
    import app_delta_util
    import app_delta_diff
    import app_delta_render
    import app_delta_cli
    set options to app_delta_cli.dc_parse_args(["--side-by-side", "--width", "90", "--theme", "monokai", "--color", "never", "--paging=never", "--raw", "--file", "2", "--hunk", "3", "tests/input.diff"])
    expect options.mode to be "side"
    expect options.width to be 90
    expect options.theme to be "monokai"
    expect options.color to be "never"
    expect options.paging to be "never"
    expect options.raw to be yes
    expect options.file_index to be 1
    expect options.hunk_index to be 2
    expect options.paths to be ["tests/input.diff"]
    expect length(options.errors) to be 0
    set unified to app_delta_cli.dc_parse_args(["--unified", "--mode", "auto"])
    expect unified.mode to be "auto"
    set bad to app_delta_cli.dc_parse_args(["--bogus"])
    expect length(bad.errors) > 0 to be yes
    set bad_theme to app_delta_cli.dc_parse_args(["--theme", "nope"])
    expect length(bad_theme.errors) > 0 to be yes
    set bad_width to app_delta_cli.dc_parse_args(["--width", "0"])
    expect length(bad_width.errors) > 0 to be yes
end

test "delta: help version and theme listing exit successfully"
    import app_delta_util
    import app_delta_diff
    import app_delta_render
    import app_delta_cli
    set help to app_delta_cli.dc_main(["--help"])
    expect help.ok to be yes
    expect help.status to be 0
    set version to app_delta_cli.dc_main(["--version"])
    expect version.ok to be yes
    expect version.status to be 0
    set themes to app_delta_cli.dc_main(["--list-themes"])
    expect themes.ok to be yes
    expect themes.status to be 0
    set invalid to app_delta_cli.dc_main(["--bogus"])
    expect invalid.ok to be no
    expect invalid.status to be 2
end

test "delta: main reads a diff file and reports missing inputs"
    import app_delta_util
    import app_delta_diff
    import app_delta_render
    import app_delta_cli
    set path to "tests/.delta_main_sample.diff"
    set missing to "tests/.delta_main_missing.diff"
    if files.exists(path) then
        files.delete(path)
    end
    files.write(path, "diff --git a/x.txt b/x.txt\n--- a/x.txt\n+++ b/x.txt\n@@ -1 +1 @@\n-old\n+new\n")
    set good to app_delta_cli.dc_main(["--unified", "--color=never", "--paging=never", path])
    expect good.ok to be yes
    expect good.status to be 0
    set raw to app_delta_cli.dc_main(["--raw", path])
    expect raw.ok to be yes
    expect raw.status to be 0
    set gone to app_delta_cli.dc_main(["--unified", "--paging=never", missing])
    expect gone.ok to be no
    expect gone.status to be 1
    files.delete(path)
end

test "delta: main rejects non-diff and binary input files"
    import app_delta_util
    import app_delta_diff
    import app_delta_render
    import app_delta_cli
    set prose to "tests/.delta_main_prose.txt"
    set binary to "tests/.delta_main_binary.bin"
    files.write(prose, "not a diff\n")
    files.write(binary, "a\u0000b")
    set prose_run to app_delta_cli.dc_main(["--paging=never", prose])
    expect prose_run.ok to be no
    expect prose_run.status to be 1
    set binary_run to app_delta_cli.dc_main(["--paging=never", binary])
    expect binary_run.ok to be no
    expect binary_run.status to be 1
    files.delete(prose)
    files.delete(binary)
end

test "delta: binary and CRLF diffs render without crashes or mangled text"
    import app_delta_util
    import app_delta_diff
    import app_delta_render
    import app_delta_cli
    set binary to "diff --git a/logo.png b/logo.png\nindex 111..222 100644\nBinary files a/logo.png and b/logo.png differ\n"
    set binary_options to app_delta_cli.dc_default_options()
    set binary_options.mode to "unified"
    set env to {term: "dumb", colorterm: "", colorfgbg: "", bat_theme: "", delta_theme: "", no_color: "", force_color: "", columns: "", home: ""}
    set binary_result to app_delta_cli.dc_process(binary, binary_options, env, no)
    expect binary_result.ok to be yes
    expect text.contains(binary_result.output, "Binary files") to be yes
    expect binary_result.files[0].is_binary to be yes
    set crlf to "diff --git a/x.txt b/x.txt\r\n--- a/x.txt\r\n+++ b/x.txt\r\n@@ -1 +1 @@\r\n-old\r\n+new\r\n"
    set crlf_options to app_delta_cli.dc_default_options()
    set crlf_options.mode to "unified"
    set crlf_result to app_delta_cli.dc_process(crlf, crlf_options, env, no)
    expect crlf_result.ok to be yes
    expect crlf_result.crlf to be yes
    expect text.contains(crlf_result.output, "CRLF") to be yes
    expect text.contains(crlf_result.output, "\r") to be no
end

test "delta: side by side output stays within the requested width for every row"
    import app_delta_util
    import app_delta_diff
    import app_delta_render
    import app_delta_cli
    set sample to "diff --git a/a.txt b/a.txt\n--- a/a.txt\n+++ b/a.txt\n@@ -1 +1 @@\n-" + "abcdefghijklmnopqrstuvwxyzabcdefghijklmnopqrstuvwxyz" + "\n+" + "abcdefghijklmnopqrstuvwxyzabcdefghijklmnopqrstuvwxyZ" + "\n"
    set parsed to app_delta_diff.dd_parse_diff(sample)
    set options to app_delta_cli.dc_default_options()
    set options.mode to "side"
    set options.width to 40
    set theme to app_delta_util.du_theme_palette("ansi-dark")
    set lines to app_delta_render.dr_side_lines(parsed.files, options, theme, "none")
    set joined to text.join(lines, "\n")
    expect text.contains(joined, "~") to be yes
    set too_wide to no
    for each rendered_line in lines
        if app_delta_util.du_display_width(rendered_line) > options.width then
            set too_wide to yes
        end
    end
    expect too_wide to be no
    expect text.contains(joined, " | ") to be yes
end

test "delta: wide gutters fit side by side and narrow layouts degrade to unified"
    import app_delta_util
    import app_delta_diff
    import app_delta_render
    import app_delta_cli
    set gutters to "diff --git a/a.txt b/a.txt\n--- a/a.txt\n+++ b/a.txt\n@@ -123,1 +456,1 @@\n-old\n+new\n"
    set parsed to app_delta_diff.dd_parse_diff(gutters)
    set options to app_delta_cli.dc_default_options()
    set options.mode to "side"
    set options.width to 30
    set theme to app_delta_util.du_theme_palette("ansi-dark")
    set lines to app_delta_render.dr_side_lines(parsed.files, options, theme, "none")
    set joined to text.join(lines, "\n")
    expect text.contains(joined, " | ") to be yes
    set too_wide to no
    for each rendered_line in lines
        if app_delta_util.du_display_width(rendered_line) > options.width then
            set too_wide to yes
        end
    end
    expect too_wide to be no
    set huge to "diff --git a/a.txt b/a.txt\n--- a/a.txt\n+++ b/a.txt\n@@ -123456789,1 +123456789,1 @@\n-old\n+new\n"
    set huge_parsed to app_delta_diff.dd_parse_diff(huge)
    set narrow_options to app_delta_cli.dc_default_options()
    set narrow_options.mode to "side"
    set narrow_options.width to 20
    set narrow_lines to app_delta_render.dr_side_lines(huge_parsed.files, narrow_options, theme, "none")
    set narrow_joined to text.join(narrow_lines, "\n")
    expect text.contains(narrow_joined, "123456789           - ") to be yes
    expect text.contains(narrow_joined, "          123456789 + ") to be yes
    expect text.contains(narrow_joined, " | +") to be no
    expect text.contains(narrow_joined, "@@ -123456789") to be yes
end

test "delta: parser keeps --- and +++ hunk content from becoming file headers"
    import app_delta_util
    import app_delta_diff
    import app_delta_render
    import app_delta_cli
    set plain to "--- a/x.txt\n+++ b/x.txt\n@@ -1,2 +1,2 @@\n--- old text\n+++ new text\n context\n"
    set parsed to app_delta_diff.dd_parse_diff(plain)
    expect parsed.ok to be yes
    expect length(parsed.files) to be 1
    expect parsed.files[0].old_path to be "x.txt"
    expect parsed.files[0].new_path to be "x.txt"
    expect length(parsed.files[0].hunks) to be 1
    expect length(parsed.files[0].hunks[0].lines) to be 3
    expect parsed.files[0].hunks[0].lines[0].kind to be "del"
    expect parsed.files[0].hunks[0].lines[0].text to be "-- old text"
    expect parsed.files[0].hunks[0].lines[1].kind to be "add"
    expect parsed.files[0].hunks[0].lines[1].text to be "++ new text"
    set git to "diff --git a/x.txt b/x.txt\n--- a/x.txt\n+++ b/x.txt\n@@ -1,2 +1,2 @@\n--- old text\n+++ new text\n context\n"
    set git_parsed to app_delta_diff.dd_parse_diff(git)
    expect length(git_parsed.files) to be 1
    expect git_parsed.files[0].old_path to be "x.txt"
    expect git_parsed.files[0].new_path to be "x.txt"
    expect length(git_parsed.files[0].hunks[0].lines) to be 3
end

test "delta: hunk offsets ignore content that contains a hunk marker"
    import app_delta_util
    import app_delta_diff
    import app_delta_render
    import app_delta_cli
    set sample to "diff --git a/a.txt b/a.txt\n--- a/a.txt\n+++ b/a.txt\n@@ -1,2 +1,2 @@\n-old \"@@ -9\"\n+new \"@@ -9\"\n context\n@@ -10,1 +10,1 @@\n-c\n+d\n"
    set parsed to app_delta_diff.dd_parse_diff(sample)
    set options to app_delta_cli.dc_default_options()
    set options.mode to "unified"
    set theme to app_delta_util.du_theme_palette("ansi-dark")
    set lines to app_delta_render.dr_unified_lines(parsed.files, options, theme, "none")
    set offsets to app_delta_render.dr_hunk_offsets(parsed.files, lines)
    expect length(offsets) to be 2
    expect text.starts_with(app_delta_util.du_strip_ansi(lines[offsets[0].index]), "@@ -1,2") to be yes
    expect text.starts_with(app_delta_util.du_strip_ansi(lines[offsets[1].index]), "@@ -10,1") to be yes
    set colored to app_delta_render.dr_unified_lines(parsed.files, options, theme, "truecolor")
    set colored_offsets to app_delta_render.dr_hunk_offsets(parsed.files, colored)
    expect text.starts_with(app_delta_util.du_strip_ansi(colored[colored_offsets[1].index]), "@@ -10,1") to be yes
end

test "delta: invalid mode keeps earlier command line errors and -- ends options"
    import app_delta_util
    import app_delta_diff
    import app_delta_render
    import app_delta_cli
    set bad to app_delta_cli.dc_parse_args(["--bogus", "--mode", "bogus"])
    expect length(bad.errors) to be 2
    expect text.contains(bad.errors[0], "unknown option") to be yes
    expect text.contains(bad.errors[1], "unknown layout") to be yes
    set ended to app_delta_cli.dc_parse_args(["--", "--weird.diff"])
    expect ended.paths to be ["--weird.diff"]
    expect length(ended.errors) to be 0
end

test "delta: COLUMNS is used only when width is not explicit"
    import app_delta_util
    import app_delta_diff
    import app_delta_render
    import app_delta_cli
    set sample to "diff --git a/x.txt b/x.txt\n--- a/x.txt\n+++ b/x.txt\n@@ -1 +1 @@\n-old\n+new\n"
    set env to {term: "dumb", colorterm: "", colorfgbg: "", bat_theme: "", delta_theme: "", no_color: "", force_color: "", columns: "55", home: ""}
    set options to app_delta_cli.dc_default_options()
    set options.mode to "unified"
    set result to app_delta_cli.dc_process(sample, options, env, no)
    expect result.ok to be yes
    expect result.width to be 55
    set updated_options to app_delta_cli.dc_apply_env_width(options, env)
    expect updated_options.width to be 55
    set explicit to app_delta_cli.dc_default_options()
    set explicit.mode to "unified"
    set explicit.width to 90
    set explicit.width_explicit to yes
    set explicit_result to app_delta_cli.dc_process(sample, explicit, env, no)
    expect explicit_result.ok to be yes
    expect explicit_result.width to be 90
    set tiny_env to {term: "dumb", colorterm: "", colorfgbg: "", bat_theme: "", delta_theme: "", no_color: "", force_color: "", columns: "5", home: ""}
    set tiny to app_delta_cli.dc_default_options()
    set tiny.mode to "unified"
    set tiny_result to app_delta_cli.dc_process(sample, tiny, tiny_env, no)
    expect tiny_result.ok to be yes
    expect tiny_result.width to be 20
end

test "delta: max bytes rejects oversized files and special paths load safely"
    import app_delta_util
    import app_delta_diff
    import app_delta_render
    import app_delta_cli
    set path to "tests/.delta_max.diff"
    if files.exists(path) then
        files.delete(path)
    end
    files.write(path, "diff --git a/x.txt b/x.txt\n--- a/x.txt\n+++ b/x.txt\n@@ -1 +1 @@\n-old\n+new\n")
    set options to app_delta_cli.dc_default_options()
    set options.max_bytes to 10
    set loaded to app_delta_cli.dc_load_input(path, options)
    expect loaded.ok to be no
    expect text.contains(loaded.message, "byte limit") to be yes
    set run to app_delta_cli.dc_main(["--max-bytes", "10", "--paging=never", path])
    expect run.ok to be no
    expect run.status to be 1
    set null_options to app_delta_cli.dc_default_options()
    set null_loaded to app_delta_cli.dc_load_input("/dev/null", null_options)
    expect null_loaded.ok to be yes
    expect null_loaded.size to be 0
    files.delete(path)
end

test "delta: rendered file and hunk metadata is terminal safe"
    import app_delta_util
    import app_delta_diff
    import app_delta_render
    import app_delta_cli
    set sample to "diff --git a/x.txt b/x.txt\n--- a/x\u001b[31m.txt\n+++ b/x\u001b[31m.txt\n@@ -1 +1 @@ bad\u001b[31m\n-a\n+b\n"
    set options to app_delta_cli.dc_default_options()
    set options.mode to "unified"
    set options.color to "never"
    set env to {term: "dumb", colorterm: "", colorfgbg: "", bat_theme: "", delta_theme: "", no_color: "", force_color: "", columns: "", home: ""}
    set result to app_delta_cli.dc_process(sample, options, env, no)
    expect result.ok to be yes
    expect text.contains(result.output, "\u001b[") to be no
    expect text.contains(result.output, "x?[31m.txt") to be yes
    expect text.contains(result.output, "bad?[31m") to be yes
    set binary to "diff --git a/logo.png b/logo.png\nBinary files a/logo.png and b/logo.png differ \u001b[31m\n"
    set binary_options to app_delta_cli.dc_default_options()
    set binary_options.mode to "unified"
    set binary_options.color to "never"
    set binary_result to app_delta_cli.dc_process(binary, binary_options, env, no)
    expect binary_result.ok to be yes
    expect text.contains(binary_result.output, "\u001b[") to be no
    expect text.contains(binary_result.output, "differ ?[31m") to be yes
end

test "delta: raw mode preserves trailing newlines and embedded escapes"
    import app_delta_util
    import app_delta_diff
    import app_delta_render
    import app_delta_cli
    set sample to "diff --git a/x.txt b/x.txt\r\n--- a/x.txt\r\n+++ b/x.txt\r\n@@ -1 +1 @@\r\n-old\r\n+new\r\n\u001b[31mraw\r\n\r\n"
    set options to app_delta_cli.dc_default_options()
    set options.raw to yes
    set env to {term: "xterm-256color", colorterm: "truecolor", colorfgbg: "", bat_theme: "", delta_theme: "", no_color: "", force_color: "", columns: "", home: ""}
    set result to app_delta_cli.dc_process(sample, options, env, yes)
    expect result.ok to be yes
    expect result.output to be sample
    expect text.contains(result.output, "\u001b[31m") to be yes
    expect text.ends_with(result.output, "\r\n\r\n") to be yes
end

test "delta: no newline note aligns with the unified content gutter"
    import app_delta_util
    import app_delta_diff
    import app_delta_render
    import app_delta_cli
    set sample to "--- a.txt\n+++ b.txt\n@@ -1 +1 @@\n-old\n+new\n\\ No newline at end of file\n"
    set parsed to app_delta_diff.dd_parse_diff(sample)
    set options to app_delta_cli.dc_default_options()
    set options.mode to "unified"
    set theme to app_delta_util.du_theme_palette("ansi-dark")
    set lines to app_delta_render.dr_unified_lines(parsed.files, options, theme, "none")
    set note to nothing
    for each rendered_line in lines
        if text.contains(rendered_line, "No newline") then
            set note to rendered_line
        end
    end
    expect note is not nothing to be yes
    expect text.starts_with(note, app_delta_util.du_repeat_space(6) + "\\") to be yes
end

test "delta: width fitting counts wide and combining characters as terminal columns"
    import app_delta_util
    import app_delta_diff
    import app_delta_render
    import app_delta_cli
    expect app_delta_util.du_display_width("中") to be 2
    expect app_delta_util.du_display_width("e\u0301") to be 1
    expect app_delta_util.du_fit_text("中中中", 5) to be "中中~"
    set sample to "diff --git a/a.txt b/a.txt\n--- a/a.txt\n+++ b/a.txt\n@@ -1 +1 @@\n-中中中中中中中中中中\n+中中中中中中中中中中\n"
    set parsed to app_delta_diff.dd_parse_diff(sample)
    set options to app_delta_cli.dc_default_options()
    set options.mode to "side"
    set options.width to 40
    set theme to app_delta_util.du_theme_palette("ansi-dark")
    set lines to app_delta_render.dr_side_lines(parsed.files, options, theme, "none")
    set too_wide to no
    for each rendered_line in lines
        if app_delta_util.du_display_width(rendered_line) > options.width then
            set too_wide to yes
        end
    end
    expect too_wide to be no
end

test "delta: viewer and pager treat EOF and blank input as quit"
    import app_delta_util
    import app_delta_diff
    import app_delta_render
    import app_delta_cli
    set sample to "diff --git a/a.py b/a.py\n--- a/a.py\n+++ b/a.py\n@@ -1 +1 @@\n-a\n+b\n@@ -10 +10 @@\n-c\n+d\n"
    set parsed to app_delta_diff.dd_parse_diff(sample)
    set state to app_delta_diff.dd_first_position(parsed.files)
    set eof to app_delta_diff.dd_apply_key(state, "", parsed.files)
    expect eof.status to be "quit"
    expect eof.state.quit to be yes
    expect app_delta_render.dr_pager_should_quit("") to be yes
    expect app_delta_render.dr_pager_should_quit(" q ") to be yes
    expect app_delta_render.dr_pager_should_quit(" ") to be no
end

test "delta: no-highlight disables token colours but keeps structural styling"
    import app_delta_util
    import app_delta_diff
    import app_delta_render
    import app_delta_cli
    set sample to "diff --git a/app.py b/app.py\n--- a/app.py\n+++ b/app.py\n@@ -1 +1 @@\n-    return True\n+    def greet(name):\n"
    set env to {term: "xterm-256color", colorterm: "truecolor", colorfgbg: "", bat_theme: "", delta_theme: "", no_color: "", force_color: "", columns: "", home: ""}
    set highlighted to app_delta_cli.dc_default_options()
    set highlighted.mode to "unified"
    set highlighted.color to "always"
    set highlighted.theme to "github"
    set highlighted_result to app_delta_cli.dc_process(sample, highlighted, env, yes)
    expect highlighted_result.ok to be yes
    expect text.contains(highlighted_result.output, "\u001b[38;2;207;34;46;1m") to be yes
    set plain to app_delta_cli.dc_default_options()
    set plain.mode to "unified"
    set plain.color to "always"
    set plain.theme to "github"
    set plain.highlight to no
    set plain_result to app_delta_cli.dc_process(sample, plain, env, yes)
    expect plain_result.ok to be yes
    expect text.contains(plain_result.output, "\u001b[38;2;207;34;46;1m") to be no
    expect text.contains(plain_result.output, "\u001b[38;2;5;80;174;1m") to be yes
    expect text.contains(plain_result.output, "def greet(name):") to be yes
    expect text.contains(plain_result.output, "\u001b[") to be yes
end

test "delta: mixed git and plain file sections stay separate"
    import app_delta_util
    import app_delta_diff
    import app_delta_render
    import app_delta_cli
    set sample to "diff --git a/x.txt b/x.txt\n--- a/x.txt\n+++ b/x.txt\n@@ -1 +1 @@\n-old\n+new\n--- /dev/null\n+++ b/added.txt\n@@ -0,0 +1,2 @@\n+one\n+two\n"
    set parsed to app_delta_diff.dd_parse_diff(sample)
    expect parsed.ok to be yes
    expect length(parsed.files) to be 2
    expect parsed.files[0].new_path to be "x.txt"
    expect parsed.files[0].adds to be 1
    expect parsed.files[0].dels to be 1
    expect length(parsed.files[0].hunks) to be 1
    expect parsed.files[1].status to be "added"
    expect parsed.files[1].new_path to be "added.txt"
    expect parsed.files[1].adds to be 2
    expect parsed.files[1].dels to be 0
    expect length(parsed.files[1].hunks) to be 1
end

test "delta: git binary patches and rename only sections render headers"
    import app_delta_util
    import app_delta_diff
    import app_delta_render
    import app_delta_cli
    set sample to "diff --git a/logo.png b/logo.png\nnew file mode 100644\nGIT binary patch\nliteral 5\nMcmZ?wbhEHb\n\ndiff --git a/old.txt b/new.txt\nsimilarity index 90%\nrename from old.txt\nrename to new.txt\n"
    set options to app_delta_cli.dc_default_options()
    set options.mode to "unified"
    set options.color to "never"
    set env to {term: "dumb", colorterm: "", colorfgbg: "", bat_theme: "", delta_theme: "", no_color: "", force_color: "", columns: "", home: ""}
    set result to app_delta_cli.dc_process(sample, options, env, no)
    expect result.ok to be yes
    expect length(result.files) to be 2
    expect result.files[0].status to be "added"
    expect result.files[0].is_binary to be yes
    expect text.contains(result.output, "GIT binary patch") to be yes
    expect text.contains(result.output, "binary") to be yes
    expect result.files[1].status to be "renamed"
    expect text.contains(result.output, "old.txt -> new.txt") to be yes
    expect text.contains(result.output, "similarity 90%") to be yes
    expect text.contains(result.output, "\u001b[") to be no
end

test "delta: no-highlight also disables token colours in side by side mode"
    import app_delta_util
    import app_delta_diff
    import app_delta_render
    import app_delta_cli
    set sample to "diff --git a/app.py b/app.py\n--- a/app.py\n+++ b/app.py\n@@ -1 +1 @@\n-    return True\n+    def greet(name):\n"
    set env to {term: "xterm-256color", colorterm: "truecolor", colorfgbg: "", bat_theme: "", delta_theme: "", no_color: "", force_color: "", columns: "", home: ""}
    set plain to app_delta_cli.dc_default_options()
    set plain.mode to "side"
    set plain.width to 90
    set plain.color to "always"
    set plain.theme to "github"
    set plain.highlight to no
    set plain_result to app_delta_cli.dc_process(sample, plain, env, yes)
    expect plain_result.ok to be yes
    expect text.contains(plain_result.output, "\u001b[38;2;207;34;46;1m") to be no
    expect text.contains(plain_result.output, "def greet(name):") to be yes
    expect text.contains(plain_result.output, " | ") to be yes
    expect text.contains(plain_result.output, "\u001b[") to be yes
end

test "delta: adjacent added sections split even when both start at dev null"
    import app_delta_util
    import app_delta_diff
    import app_delta_render
    import app_delta_cli
    set sample to "diff --git a/a.txt b/a.txt\nnew file mode 100644\n--- /dev/null\n+++ b/a.txt\n@@ -0,0 +1 @@\n+a\n--- /dev/null\n+++ b/b.txt\n@@ -0,0 +1 @@\n+b\n"
    set parsed to app_delta_diff.dd_parse_diff(sample)
    expect parsed.ok to be yes
    expect length(parsed.files) to be 2
    expect parsed.files[0].status to be "added"
    expect parsed.files[0].new_path to be "a.txt"
    expect parsed.files[0].adds to be 1
    expect parsed.files[1].status to be "added"
    expect parsed.files[1].new_path to be "b.txt"
    expect parsed.files[1].adds to be 1
end

test "delta: paths under a and b directories keep their real directories"
    import app_delta_util
    import app_delta_diff
    import app_delta_render
    import app_delta_cli
    set sample to "diff --git a/a/foo.txt b/a/foo.txt\n--- a/a/foo.txt\n+++ b/a/foo.txt\n@@ -1 +1 @@\n-old\n+new\ndiff --git a/a/new.txt b/a/new.txt\nnew file mode 100644\n--- /dev/null\n+++ b/a/new.txt\n@@ -0,0 +1 @@\n+one\ndiff --git a/a/old.txt b/b/new.txt\nsimilarity index 100%\nrename from a/old.txt\nrename to b/new.txt\n"
    set parsed to app_delta_diff.dd_parse_diff(sample)
    expect parsed.ok to be yes
    expect length(parsed.files) to be 3
    expect parsed.files[0].old_path to be "a/foo.txt"
    expect parsed.files[0].new_path to be "a/foo.txt"
    expect parsed.files[0].status to be "modified"
    expect parsed.files[0].adds to be 1
    expect parsed.files[1].status to be "added"
    expect parsed.files[1].new_path to be "a/new.txt"
    expect length(parsed.files[1].hunks) to be 1
    expect parsed.files[2].status to be "renamed"
    expect parsed.files[2].old_path to be "a/old.txt"
    expect parsed.files[2].new_path to be "b/new.txt"
    expect parsed.files[2].display to be "a/old.txt -> b/new.txt"
end

test "delta: git header paths containing b slash segments stay on one file"
    import app_delta_util
    import app_delta_diff
    import app_delta_render
    import app_delta_cli
    set sample to "diff --git a/foo b/bar.txt b/foo b/bar.txt\n--- a/foo b/bar.txt\n+++ b/foo b/bar.txt\n@@ -1 +1 @@\n-old\n+new\n"
    set parsed to app_delta_diff.dd_parse_diff(sample)
    expect parsed.ok to be yes
    expect length(parsed.files) to be 1
    expect parsed.files[0].old_path to be "foo b/bar.txt"
    expect parsed.files[0].new_path to be "foo b/bar.txt"
    expect parsed.files[0].adds to be 1
    expect parsed.files[0].dels to be 1
    expect length(parsed.files[0].hunks) to be 1
end

test "delta: quoted and spaced rename metadata is unquoted for display"
    import app_delta_util
    import app_delta_diff
    import app_delta_render
    import app_delta_cli
    set sample to "diff --git \"a/old name.txt\" \"b/new name.txt\"\nsimilarity index 100%\nrename from \"old name.txt\"\nrename to \"new name.txt\"\n"
    set parsed to app_delta_diff.dd_parse_diff(sample)
    expect parsed.ok to be yes
    expect length(parsed.files) to be 1
    set file to parsed.files[0]
    expect file.status to be "renamed"
    expect file.rename_from to be "old name.txt"
    expect file.rename_to to be "new name.txt"
    expect file.display to be "old name.txt -> new name.txt"
    set options to app_delta_cli.dc_default_options()
    set options.mode to "unified"
    set options.color to "never"
    set env to {term: "dumb", colorterm: "", colorfgbg: "", bat_theme: "", delta_theme: "", no_color: "", force_color: "", columns: "", home: ""}
    set result to app_delta_cli.dc_process(sample, options, env, no)
    expect text.contains(result.output, "renamed from old name.txt to new name.txt") to be yes
    expect text.contains(result.output, "\"") to be no
end

test "delta: optional color and paging values do not consume file paths"
    import app_delta_util
    import app_delta_diff
    import app_delta_render
    import app_delta_cli
    set options to app_delta_cli.dc_parse_args(["--paging", "changes.diff", "--color", "other.diff"])
    expect options.paging to be "auto"
    expect options.color to be "auto"
    expect options.paths to be ["changes.diff", "other.diff"]
    expect length(options.errors) to be 0
    set explicit to app_delta_cli.dc_parse_args(["--paging=always", "--color=256", "changes.diff"])
    expect explicit.paging to be "always"
    expect explicit.color to be "256"
    expect explicit.paths to be ["changes.diff"]
    expect length(explicit.errors) to be 0
    set invalid to app_delta_cli.dc_parse_args(["--paging=bogus", "--color=bogus"])
    expect length(invalid.errors) to be 2
end

test "delta: tab stops follow terminal columns for wide and combining characters"
    import app_delta_util
    import app_delta_diff
    import app_delta_render
    import app_delta_cli
    expect app_delta_util.du_expand_tabs("中\tb", 4) to be "中  b"
    expect app_delta_util.du_expand_tabs("e\u0301\tb", 4) to be "e\u0301   b"
    expect app_delta_util.du_display_width(app_delta_util.du_expand_tabs("中\tb", 4)) to be 5
end
