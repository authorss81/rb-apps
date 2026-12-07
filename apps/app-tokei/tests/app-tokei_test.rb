test "tokei: language lookup recognises extensions case insensitively"
    import tokei_core
    expect tokei_core.language_for_extension("rs").name to be "Rust"
    expect tokei_core.language_for_extension("RS").name to be "Rust"
    expect tokei_core.language_for_extension("py").name to be "Python"
    expect tokei_core.language_for_extension("ts").name to be "TypeScript"
    expect tokei_core.language_for_extension("cpp").name to be "C++"
    expect tokei_core.language_for_extension("rb").name to be "Redblue"
    expect tokei_core.language_for_extension("unknown") is nothing to be yes
    expect tokei_core.language_for_extension("") is nothing to be yes
    expect tokei_core.language_for_extension(nothing) is nothing to be yes
end
test "tokei: filename lookup handles extensionless project files"
    import tokei_core
    expect tokei_core.language_for_filename("Makefile").name to be "Makefile"
    expect tokei_core.language_for_filename("Dockerfile").name to be "Dockerfile"
    expect tokei_core.language_for_filename("CMakeLists.txt").name to be "CMake"
    expect tokei_core.language_for_filename("Gemfile").name to be "Ruby"
    expect tokei_core.language_for_filename("Makefile.old") is nothing to be yes
end
test "tokei: language_for_path prefers names then extensions"
    import tokei_core
    expect tokei_core.language_for_path("Makefile").name to be "Makefile"
    expect tokei_core.language_for_path("src/main.rs").name to be "Rust"
    expect tokei_core.language_for_path("scripts/build.sh").name to be "Shell"
    expect tokei_core.language_for_path("README.unknown") is nothing to be yes
end
test "tokei: language definitions have unique extensions"
    import tokei_core
    set seen to []
    for each language in tokei_core.language_definitions()
        expect length(language.name) > 0 to be yes
        for each extension in language.extensions
            expect contains(seen, text.lowercase(extension)) to be no
            set seen to push(seen, text.lowercase(extension))
        end
    end
    expect length(seen) > 40 to be yes
end
test "tokei: source_lines drops one trailing newline but keeps interior blanks"
    import tokei_core
    expect tokei_core.source_lines("") to be []
    expect tokei_core.source_lines("a") to be ["a"]
    expect tokei_core.source_lines("a\n") to be ["a"]
    expect tokei_core.source_lines("a\n\n") to be ["a", ""]
    expect tokei_core.source_lines("a\nb\n") to be ["a", "b"]
end
test "tokei: a UTF-8 byte order mark is ignored"
    import tokei_core
    set rust to tokei_core.language_for_extension("rs")
    set counts to tokei_core.count_source(bytes.text([239, 187, 191]) + "// comment\nfn main() {}\n", rust)
    expect counts.lines to be 2
    expect counts.code to be 1
    expect counts.comments to be 1
end
test "tokei: count_source separates code comments and blanks"
    import tokei_core
    set rust to tokei_core.language_for_extension("rs")
    set counts to tokei_core.count_source("// comment\nfn main() {\n\n    let x = 1;\n}\n", rust)
    expect counts.lines to be 5
    expect counts.code to be 3
    expect counts.comments to be 1
    expect counts.blanks to be 1
end
test "tokei: leading whitespace does not stop line comments"
    import tokei_core
    set python to tokei_core.language_for_extension("py")
    set counts to tokei_core.count_source("    # indented comment\n\nvalue = 1\n", python)
    expect counts.lines to be 3
    expect counts.code to be 1
    expect counts.comments to be 1
    expect counts.blanks to be 1
end
test "tokei: lines with code and a comment count as code"
    import tokei_core
    set rust to tokei_core.language_for_extension("rs")
    set counts to tokei_core.count_source("let x = 1; // trailing\n/* only comment */\nlet y = 2;\n", rust)
    expect counts.code to be 2
    expect counts.comments to be 1
    expect counts.blanks to be 0
end
test "tokei: single line block comments count as comments"
    import tokei_core
    set css to tokei_core.language_for_extension("css")
    set counts to tokei_core.count_source("/* reset */\nbody { color: red; }\n", css)
    expect counts.code to be 1
    expect counts.comments to be 1
end
test "tokei: multiline block comments span lines and can end with code"
    import tokei_core
    set rust to tokei_core.language_for_extension("rs")
    set counts to tokei_core.count_source("/*\n * comment\n */ let x = 1;\nlet y = 2;\n", rust)
    expect counts.lines to be 4
    expect counts.comments to be 2
    expect counts.code to be 2
    expect counts.blanks to be 0
end
test "tokei: unclosed block comments continue to the end of the file"
    import tokei_core
    set rust to tokei_core.language_for_extension("rs")
    set counts to tokei_core.count_source("let x = 1;\n/* start\nstill comment\n", rust)
    expect counts.code to be 1
    expect counts.comments to be 2
end
test "tokei: nested block comments are tracked for Haskell"
    import tokei_core
    set haskell to tokei_core.language_for_extension("hs")
    set counts to tokei_core.count_source("{- outer\n{- inner -}\nstill outer -}\nmain = pure ()\n", haskell)
    expect counts.comments to be 3
    expect counts.code to be 1
end
test "tokei: non nested block comments close at the first marker"
    import tokei_core
    set javascript to tokei_core.language_for_extension("js")
    set counts to tokei_core.count_source("/* outer\n/* inner */\nmain();\n", javascript)
    expect counts.comments to be 2
    expect counts.code to be 1
end
test "tokei: comment markers inside strings are not comments"
    import tokei_core
    set rust to tokei_core.language_for_extension("rs")
    set counts to tokei_core.count_source("let url = \"http://example.com\";\nlet block = \"/* nope */\";\n", rust)
    expect counts.code to be 2
    expect counts.comments to be 0
end
test "tokei: escaped quotes stay inside string literals"
    import tokei_core
    set rust to tokei_core.language_for_extension("rs")
    set counts to tokei_core.count_source("let quote = \"a \\\" // still string\";\n", rust)
    expect counts.code to be 1
    expect counts.comments to be 0
end
test "tokei: html comments use the right delimiters"
    import tokei_core
    set html to tokei_core.language_for_extension("html")
    set counts to tokei_core.count_source("<!--\ncomment\n-->\n<p>hi</p>\n", html)
    expect counts.comments to be 3
    expect counts.code to be 1
end
test "tokei: Vue supports both html and css block comments"
    import tokei_core
    set vue to tokei_core.language_for_extension("vue")
    set counts to tokei_core.count_source("<!-- html -->\n/* css */\nconst x = 1;\n", vue)
    expect counts.comments to be 2
    expect counts.code to be 1
end
test "tokei: Ruby block comments use begin and end markers"
    import tokei_core
    set ruby to tokei_core.language_for_filename("Gemfile")
    set counts to tokei_core.count_source("=begin\nnotes\n=end\ngem \"x\"\n", ruby)
    expect counts.comments to be 3
    expect counts.code to be 1
end
test "tokei: JSON files have no comment syntax"
    import tokei_core
    set json_language to tokei_core.language_for_extension("json")
    set counts to tokei_core.count_source("{\n  \"url\": \"http://x\"\n}\n", json_language)
    expect counts.code to be 3
    expect counts.comments to be 0
end
test "tokei: shell shebang lines are comments"
    import tokei_core
    set shell to tokei_core.language_for_extension("sh")
    set counts to tokei_core.count_source("#!/bin/sh\n# script\necho hi\n", shell)
    expect counts.comments to be 2
    expect counts.code to be 1
end
test "tokei: python triple quoted text is still code"
    import tokei_core
    set python to tokei_core.language_for_extension("py")
    set counts to tokei_core.count_source("def f():\n    \"\"\"doc\"\"\"\n    return 1\n", python)
    expect counts.code to be 3
    expect counts.comments to be 0
end
test "tokei: multi-line python triple quoted strings hide comment markers"
    import tokei_core
    set python to tokei_core.language_for_extension("py")
    set counts to tokei_core.count_source("\"\"\"\n# not a comment\n/* also not a comment */\n\"\"\"\nvalue = 1\n", python)
    expect counts.lines to be 5
    expect counts.code to be 5
    expect counts.comments to be 0
    expect counts.blanks to be 0
    set single to tokei_core.count_source("'''\n# not a comment\n'''\n", python)
    expect single.code to be 3
    expect single.comments to be 0
    set raw to tokei_core.count_source("r\"\"\"\n# not a comment\n\"\"\"\n", python)
    expect raw.code to be 3
    expect raw.comments to be 0
    set formatted to tokei_core.count_source("f\"\"\"\n# not a comment\n\"\"\"\n", python)
    expect formatted.code to be 3
    expect formatted.comments to be 0
end
test "tokei: multi-line template literals hide comment markers"
    import tokei_core
    set javascript to tokei_core.language_for_extension("js")
    set counts to tokei_core.count_source("const text = `\n// not a comment\n/* not a block */\n`;\nlet x = 1;\n", javascript)
    expect counts.code to be 5
    expect counts.comments to be 0
    expect counts.blanks to be 0
end
test "tokei: multi-line raw strings hide comment markers"
    import tokei_core
    set rust to tokei_core.language_for_extension("rs")
    set raw to tokei_core.count_source("let text = r#\"\n// not a comment\n/* not a block */\n\"#;\nlet x = 1;\n", rust)
    expect raw.code to be 5
    expect raw.comments to be 0
    set cpp to tokei_core.language_for_extension("cpp")
    set cpp_raw to tokei_core.count_source("auto text = R\"tag(\n// not a comment\n)tag\";\nint x = 1;\n", cpp)
    expect cpp_raw.code to be 4
    expect cpp_raw.comments to be 0
end
test "tokei: escaped quotes and unterminated strings keep their state"
    import tokei_core
    set rust to tokei_core.language_for_extension("rs")
    set continued to tokei_core.count_source("let text = \"first \\\n// still string\";\nlet x = 1;\n", rust)
    expect continued.code to be 3
    expect continued.comments to be 0
    set open to tokei_core.count_source("let text = \"\"\"\n// still string\n", rust)
    expect open.code to be 2
    expect open.comments to be 0
end
test "tokei: rust lifetimes are not string openers"
    import tokei_core
    set rust to tokei_core.language_for_extension("rs")
    set counts to tokei_core.count_source("fn first<'a>(s: &'a str) -> &'a str {\n    // comment\n    s\n}\n", rust)
    expect counts.lines to be 4
    expect counts.code to be 3
    expect counts.comments to be 1
end
test "tokei: rust char literals close on the same line"
    import tokei_core
    set rust to tokei_core.language_for_extension("rs")
    set counts to tokei_core.count_source("let a = 'x';\nlet b = '\\'';\nlet c = '\\n';\n// comment\n", rust)
    expect counts.code to be 3
    expect counts.comments to be 1
end
test "tokei: unterminated single-line strings do not hide the next line"
    import tokei_core
    set rust to tokei_core.language_for_extension("rs")
    set counts to tokei_core.count_source("let s = \"unterminated\n// real comment\nlet t = 1;\n", rust)
    expect counts.code to be 2
    expect counts.comments to be 1
end
test "tokei: apostrophes in markup and prose are not string delimiters"
    import tokei_core
    set html to tokei_core.language_for_extension("html")
    set html_counts to tokei_core.count_source("<p>It's fine</p>\n<!-- comment -->\n", html)
    expect html_counts.code to be 1
    expect html_counts.comments to be 1
    set markdown to tokei_core.language_for_extension("md")
    set markdown_counts to tokei_core.count_source("It's fine\n<!-- comment -->\n", markdown)
    expect markdown_counts.code to be 1
    expect markdown_counts.comments to be 1
    set text to tokei_core.language_for_extension("txt")
    set text_counts to tokei_core.count_source("It's fine\n", text)
    expect text_counts.code to be 1
    expect text_counts.comments to be 0
end
test "tokei: haskell ocaml and lisp primes are not string openers"
    import tokei_core
    set haskell to tokei_core.language_for_extension("hs")
    set haskell_counts to tokei_core.count_source("foo' x = 1\n-- comment\n", haskell)
    expect haskell_counts.code to be 1
    expect haskell_counts.comments to be 1
    set ocaml to tokei_core.language_for_extension("ml")
    set ocaml_counts to tokei_core.count_source("let id (x : 'a) = x\n(* comment *)\n", ocaml)
    expect ocaml_counts.code to be 1
    expect ocaml_counts.comments to be 1
    set lisp to tokei_core.language_for_extension("lisp")
    set lisp_counts to tokei_core.count_source("'(a b)\n; comment\n", lisp)
    expect lisp_counts.code to be 1
    expect lisp_counts.comments to be 1
end
test "tokei: single quoted strings still hide comments in scripting languages"
    import tokei_core
    set python to tokei_core.language_for_extension("py")
    set counts to tokei_core.count_source("url = 'http://example.com' # trailing\n", python)
    expect counts.code to be 1
    expect counts.comments to be 0
end
test "tokei: CRLF line endings and blank whitespace are handled"
    import tokei_core
    set rust to tokei_core.language_for_extension("rs")
    set counts to tokei_core.count_source("let x = 1;\r\n\t\r\n// done\r\n", rust)
    expect counts.lines to be 3
    expect counts.code to be 1
    expect counts.comments to be 1
    expect counts.blanks to be 1
end
test "tokei: count_file reads a real file"
    import tokei_core
    set rust to tokei_core.language_for_extension("rs")
    set counts to tokei_core.count_file("tests/fixtures/sample/main.rs", rust)
    expect counts.ok to be yes
    expect counts.skipped to be no
    expect counts.language to be "Rust"
    expect counts.lines to be 11
    expect counts.code to be 5
    expect counts.comments to be 5
    expect counts.blanks to be 1
end
test "tokei: count_file reports unreadable paths"
    import tokei_core
    set rust to tokei_core.language_for_extension("rs")
    set counts to tokei_core.count_file("tests/fixtures/sample/does-not-exist.rs", rust)
    expect counts.ok to be no
    expect counts.skipped to be no
    expect text.contains(counts.message, "cannot read") to be yes
end
test "tokei: count_file skips binary files"
    import tokei_core
    set rust to tokei_core.language_for_extension("rs")
    set counts to tokei_core.count_file("tests/fixtures/binary/blob.rs", rust)
    expect counts.ok to be no
    expect counts.skipped to be yes
    expect counts.lines to be 0
end
test "tokei: whole-file reads enforce a post-read size limit"
    import tokei_core
    expect tokei_core.max_file_bytes(0) > 0 to be yes
    expect tokei_core.exceeds_read_limit("1234", 4) to be no
    expect tokei_core.exceeds_read_limit("12345", 4) to be yes
    expect tokei_core.exceeds_read_limit("", 4) to be no
    expect tokei_core.exceeds_read_limit("12345", 0) to be no
end
test "tokei: real read path rejects files over the byte cap"
    import tokei_core
    set rust to tokei_core.language_for_extension("rs")
    set path to "tests/fixtures/tmp-oversized.rs"
    set chunk to tokei_core.repeat_text("x", 1024)
    set content to ""
    set index to 0
    while index < 8193
        set content to content + chunk
        set index to index + 1
    end
    files.write(path, content)
    set counts to tokei_core.count_file(path, rust)
    files.delete(path)
    expect counts.ok to be no
    expect counts.skipped to be no
    expect text.contains(counts.message, "read limit") to be yes
end
test "tokei: shadow comparison enforces read limits and a frame budget"
    import tokei_core
    set path to "tests/fixtures/tmp-shadow-limit.rs"
    files.write(path, "12345")
    expect tokei_core.same_entry_with_limit(path, path, 0, {remaining: 10}, 4) to be no
    expect tokei_core.same_entry_with_limit(path, path, 0, {remaining: 10}, 5) to be yes
    files.delete(path)
    expect tokei_core.same_entry_budget("tests/fixtures/shadow/modules", "tests/fixtures/shadow/modules", 0, {remaining: 0}) to be no
    expect tokei_core.same_entry_budget("tests/fixtures/shadow/modules", "tests/fixtures/shadow/modules", 0, {remaining: 10}) to be yes
end
test "tokei: walker stops at a total directory budget"
    import tokei_core
    set walked to tokei_core.walk_directory_budget("tests/fixtures/sample", tokei_core.default_options(), [], [], 1)
    expect length(walked.errors) to be 1
    expect text.contains(walked.errors[0].message, "directory budget") to be yes
    expect length(walked.files) > 0 to be yes
end
test "tokei: collect_files walks recursively and skips hidden and ignored dirs"
    import tokei_core
    set collected to tokei_core.collect_files(["tests/fixtures/sample"], tokei_core.default_options())
    expect length(collected.errors) to be 0
    expect length(collected.files) to be 3
    expect contains(collected.files, "tests/fixtures/sample/main.rs") to be yes
    expect contains(collected.files, "tests/fixtures/sample/nested/lib.py") to be yes
    expect contains(collected.files, "tests/fixtures/sample/nested/script.js") to be yes
    expect contains(collected.files, "tests/fixtures/sample/.hidden.rs") to be no
    expect contains(collected.files, "tests/fixtures/sample/node_modules/skip.rs") to be no
end
test "tokei: shadowed module directories are not counted twice"
    import tokei_core
    expect tokei_core.same_names(["a", "b"], ["b", "a"]) to be yes
    expect tokei_core.same_names(["a"], ["a", "b"]) to be no
    expect tokei_core.same_names(["a"], ["b"]) to be no
    expect tokei_core.is_shadowed_source_dir("modules", "modules") to be yes
    expect tokei_core.is_shadowed_source_dir("tests/fixtures/sample", "sample") to be no
end
test "tokei: matching module names with different content are not shadowed"
    import tokei_core
    expect tokei_core.is_shadowed_source_dir("tests/fixtures/shadow/modules", "modules") to be no
    set collected to tokei_core.collect_files(["tests/fixtures/shadow"], tokei_core.default_options())
    expect length(collected.errors) to be 0
    expect length(collected.files) to be 2
    expect contains(collected.files, "tests/fixtures/shadow/modules/a.rs") to be yes
    expect contains(collected.files, "tests/fixtures/shadow/src/modules/a.rs") to be yes
end
test "tokei: walker detects alias cycles through ancestor listing signatures"
    import tokei_core
    set options to tokei_core.default_options()
    set options.hidden to yes
    set walked to tokei_core.walk_directory_budget("tests/fixtures/.cycle", options, [], [], 100)
    set found to no
    for each problem in walked.errors
        if text.contains(problem.message, "directory cycle") is yes then
            set found to yes
        end
    end
    expect found to be yes
    expect contains(walked.files, "tests/fixtures/.cycle/root.rs") to be yes
    expect contains(walked.files, "tests/fixtures/.cycle/dir/back/root.rs") to be no
end
test "tokei: build_report totals the sample fixture"
    import tokei_core
    set report to tokei_core.build_report(["tests/fixtures/sample"], tokei_core.default_options())
    expect report.totals.files to be 3
    expect report.totals.lines to be 24
    expect report.totals.code to be 10
    expect report.totals.comments to be 11
    expect report.totals.blanks to be 3
    expect length(report.languages) to be 3
    expect report.languages[0].name to be "Rust"
    expect report.languages[0].code to be 5
    expect report.languages[1].name to be "Python"
    expect report.languages[1].code to be 3
    expect report.languages[2].name to be "JavaScript"
    expect report.languages[2].code to be 2
end
test "tokei: hidden files can be included explicitly"
    import tokei_core
    set options to tokei_core.default_options()
    set options.hidden to yes
    set report to tokei_core.build_report(["tests/fixtures/sample"], options)
    expect report.totals.files to be 4
    expect report.totals.lines to be 26
    expect report.totals.code to be 11
    expect report.totals.comments to be 12
    expect report.totals.blanks to be 3
end
test "tokei: default ignored directories can be included"
    import tokei_core
    set options to tokei_core.default_options()
    set options.use_ignore to no
    set report to tokei_core.build_report(["tests/fixtures/sample"], options)
    expect report.totals.files to be 4
    expect report.totals.lines to be 27
    expect report.totals.code to be 12
    expect report.totals.comments to be 12
    expect report.totals.blanks to be 3
end
test "tokei: hidden and ignored files can both be included"
    import tokei_core
    set options to tokei_core.default_options()
    set options.hidden to yes
    set options.use_ignore to no
    set report to tokei_core.build_report(["tests/fixtures/sample"], options)
    expect report.totals.files to be 5
    expect report.totals.lines to be 29
    expect report.totals.code to be 13
    expect report.totals.comments to be 13
    expect report.totals.blanks to be 3
end
test "tokei: extensionless Makefile and Dockerfile are detected"
    import tokei_core
    set report to tokei_core.build_report(["tests/fixtures/named"], tokei_core.default_options())
    expect report.totals.files to be 2
    expect report.totals.lines to be 7
    expect report.totals.code to be 4
    expect report.totals.comments to be 2
    expect report.totals.blanks to be 1
    expect length(report.languages) to be 2
    set names to []
    for each language in report.languages
        set names to push(names, language.name)
    end
    expect contains(names, "Makefile") to be yes
    expect contains(names, "Dockerfile") to be yes
end
test "tokei: language filters keep only requested languages"
    import tokei_core
    set options to tokei_core.default_options()
    set options.languages to ["rust"]
    set report to tokei_core.build_report(["tests/fixtures/sample"], options)
    expect report.totals.files to be 1
    expect report.totals.lines to be 11
    expect report.totals.code to be 5
    expect report.totals.comments to be 5
    expect length(report.languages) to be 1
    expect report.languages[0].name to be "Rust"
end
test "tokei: excludes skip matching names and paths"
    import tokei_core
    set options to tokei_core.default_options()
    set options.excludes to ["nested"]
    set report to tokei_core.build_report(["tests/fixtures/sample"], options)
    expect report.totals.files to be 1
    expect report.totals.lines to be 11
end
test "tokei: missing targets are reported without failing"
    import tokei_core
    set report to tokei_core.build_report(["tests/fixtures/not-there"], tokei_core.default_options())
    expect report.totals.files to be 0
    expect report.totals.lines to be 0
    expect report.languages to be []
    expect length(report.errors) to be 1
    expect text.contains(report.errors[0].message, "no such file") to be yes
end
test "tokei: sorting changes language order"
    import tokei_core
    set options to tokei_core.default_options()
    set by_name to tokei_core.build_report(["tests/fixtures/sample"], options)
    set options.sort_field to "name"
    set options.sort_desc to no
    set named to tokei_core.build_report(["tests/fixtures/sample"], options)
    expect by_name.languages[0].name to be "Rust"
    expect named.languages[0].name to be "JavaScript"
    expect named.languages[1].name to be "Python"
    expect named.languages[2].name to be "Rust"
end
test "tokei: ascending sort orders by line count"
    import tokei_core
    set options to tokei_core.default_options()
    set options.sort_field to "lines"
    set options.sort_desc to no
    set report to tokei_core.build_report(["tests/fixtures/sample"], options)
    expect report.languages[0].name to be "JavaScript"
    expect report.languages[1].name to be "Python"
    expect report.languages[2].name to be "Rust"
end
test "tokei: summarize_languages groups file records"
    import tokei_core
    set files to [{path: "a", language: "Rust", lines: 10, code: 8, comments: 1, blanks: 1}, {path: "b", language: "Python", lines: 5, code: 3, comments: 1, blanks: 1}, {path: "c", language: "Rust", lines: 2, code: 1, comments: 0, blanks: 1}]
    set summaries to tokei_core.summarize_languages(files)
    expect length(summaries) to be 2
    expect summaries[0].name to be "Rust"
    expect summaries[0].files to be 2
    expect summaries[0].lines to be 12
    expect summaries[0].code to be 9
    expect summaries[0].comments to be 1
    expect summaries[0].blanks to be 2
    expect summaries[1].name to be "Python"
end
test "tokei: totals add every file record"
    import tokei_core
    set files to [{path: "a", language: "Rust", lines: 10, code: 8, comments: 1, blanks: 1}, {path: "b", language: "Python", lines: 5, code: 3, comments: 1, blanks: 1}]
    set totals to tokei_core.total_files_impl(files)
    expect totals.files to be 2
    expect totals.lines to be 15
    expect totals.code to be 11
    expect totals.comments to be 2
    expect totals.blanks to be 2
end
test "tokei: render_summary shows the language table and total"
    import tokei_core
    set report to tokei_core.build_report(["tests/fixtures/sample"], tokei_core.default_options())
    set screen to tokei_core.render_summary(report)
    expect text.contains(screen, "Language") to be yes
    expect text.contains(screen, "Files") to be yes
    expect text.contains(screen, "Comments") to be yes
    expect text.contains(screen, "Rust") to be yes
    expect text.contains(screen, "Python") to be yes
    expect text.contains(screen, "Total") to be yes
    expect text.contains(screen, "24") to be yes
    expect text.contains(screen, "10") to be yes
end
test "tokei: render_files shows one row per source file"
    import tokei_core
    set report to tokei_core.build_report(["tests/fixtures/sample"], tokei_core.default_options())
    set options to tokei_core.default_options()
    set options.files to yes
    set screen to tokei_core.render_report(report, options)
    expect text.contains(screen, "File") to be yes
    expect text.contains(screen, "tests/fixtures/sample/main.rs") to be yes
    expect text.contains(screen, "tests/fixtures/sample/nested/lib.py") to be yes
    expect text.contains(screen, "Total") to be yes
end
test "tokei: wide numeric columns are never truncated or concatenated"
    import tokei_core
    expect tokei_core.pad_left("1234567", 6) to be "1234567"
    expect length(tokei_core.pad_left("7", 3)) to be 3
    set report to {files: [{path: "huge.rs", language: "Rust", lines: 1234567, code: 1234567, comments: 12, blanks: 1}], languages: [{name: "Rust", files: 1234567, lines: 1234567, code: 1234567, comments: 12, blanks: 1}], totals: {files: 1234567, lines: 1234567, code: 1234567, comments: 12, blanks: 1}}
    set file_screen to tokei_core.render_files(report)
    expect text.contains(file_screen, "1234567") to be yes
    expect text.contains(file_screen, "12345671234567") to be no
    set summary_screen to tokei_core.render_summary(report)
    expect text.contains(summary_screen, "1234567") to be yes
    expect text.contains(summary_screen, "12345671234567") to be no
end
test "tokei: render_report omits the file table by default"
    import tokei_core
    set report to tokei_core.build_report(["tests/fixtures/sample"], tokei_core.default_options())
    set screen to tokei_core.render_report(report, tokei_core.default_options())
    expect text.contains(screen, "main.rs") to be no
    expect text.contains(screen, "Language") to be yes
end
test "tokei: sanitize_display replaces control characters and respects the limit"
    import tokei_core
    set esc to bytes.text([27])
    expect tokei_core.sanitize_display("plain", 20) to be "plain"
    expect tokei_core.sanitize_display(esc + "[31m" + bytes.text([10]) + "x", 20) to be "?[31m?x"
    expect tokei_core.sanitize_display(bytes.text([9, 13, 127]), 10) to be "???"
    expect tokei_core.sanitize_display("abcdef", 3) to be "abc"
    expect tokei_core.sanitize_display("abc", 0) to be "abc"
end
test "tokei: sanitize_display replaces unicode control bidi and separator characters"
    import tokei_core
    set rlo to bytes.text([226, 128, 174])
    set lri to bytes.text([226, 129, 166])
    set rli to bytes.text([226, 129, 167])
    set fsi to bytes.text([226, 129, 168])
    set pdi to bytes.text([226, 129, 169])
    set line_sep to bytes.text([226, 128, 168])
    set para_sep to bytes.text([226, 128, 169])
    set nel to bytes.text([194, 133])
    set csi to bytes.text([194, 155])
    set zwsp to bytes.text([226, 128, 139])
    set shy to bytes.text([194, 173])
    expect tokei_core.sanitize_display("a" + rlo + "b", 0) to be "a?b"
    expect tokei_core.sanitize_display(nel + csi, 0) to be "??"
    expect tokei_core.sanitize_display(line_sep + para_sep, 0) to be "??"
    expect tokei_core.sanitize_display(lri + rli + fsi + pdi, 0) to be "????"
    expect tokei_core.sanitize_display(zwsp + shy, 0) to be "??"
end
test "tokei: json output sanitizes hostile file names and errors"
    import tokei_core
    set rlo to bytes.text([226, 128, 174])
    set line_sep to bytes.text([226, 128, 168])
    set report to {files: [{path: "safe" + rlo + "name.rs", language: "Rust", lines: 1, code: 1, comments: 0, blanks: 0}], languages: [], totals: {files: 1, lines: 1, code: 1, comments: 0, blanks: 0}, errors: [{path: "bad" + line_sep + "path", message: "oops" + rlo}]}
    set options to tokei_core.default_options()
    set options.files to yes
    set encoded to json.stringify(tokei_core.report_to_json(report, options))
    expect text.contains(encoded, rlo) to be no
    expect text.contains(encoded, line_sep) to be no
    expect text.contains(encoded, "safe?name.rs") to be yes
    expect text.contains(encoded, "bad?path") to be yes
    expect text.contains(encoded, "oops?") to be yes
end
test "tokei: file rows sanitize hostile ANSI and newline filenames"
    import tokei_core
    set esc to bytes.text([27])
    set nl to bytes.text([10])
    set hostile to "safe" + esc + "[31m" + nl + "injected.rs"
    set report to {files: [{path: hostile, language: "Rust", lines: 1, code: 1, comments: 0, blanks: 0}]}
    set screen to tokei_core.render_files(report)
    expect text.contains(screen, esc) to be no
    expect text.contains(screen, "safe?[31m?injected.rs") to be yes
    expect length(text.split(screen, "\n")) to be 5
end
test "tokei: large synthetic file sets are summarised deterministically"
    import tokei_core
    set records to []
    set index to 0
    while index < 1200
        set name to "Rust"
        if index % 3 is 0 then
            set name to "Python"
        end
        if index % 5 is 0 then
            set name to "JavaScript"
        end
        set records to push(records, {path: "file-" + to_text(index), language: name, lines: 4, code: 2, comments: 1, blanks: 1})
        set index to index + 1
    end
    set totals to tokei_core.total_files_impl(records)
    expect totals.files to be 1200
    expect totals.lines to be 4800
    expect totals.code to be 2400
    expect totals.comments to be 1200
    expect totals.blanks to be 1200
    set repeated_totals to tokei_core.total_files_impl(records)
    expect json.stringify(repeated_totals) to be json.stringify(totals)
    set summaries to tokei_core.summarize_languages(records)
    expect length(summaries) to be 3
    set repeated_summaries to tokei_core.summarize_languages(records)
    expect json.stringify(repeated_summaries) to be json.stringify(summaries)
    set summary_total to 0
    for each summary in summaries
        set summary_total to summary_total + summary.files
    end
    expect summary_total to be 1200
end
test "tokei: report_to_json serialises languages and totals"
    import tokei_core
    set report to tokei_core.build_report(["tests/fixtures/sample"], tokei_core.default_options())
    set parsed to json.parse(json.stringify(tokei_core.report_to_json(report, tokei_core.default_options())))
    expect parsed.totals.files to be 3
    expect parsed.totals.lines to be 24
    expect parsed.totals.code to be 10
    expect length(parsed.languages) to be 3
    expect parsed.languages[0].name to be "Rust"
    expect parsed.languages[0].code to be 5
    expect parsed.errors to be []
end
test "tokei: report_to_json includes files on request"
    import tokei_core
    set report to tokei_core.build_report(["tests/fixtures/sample"], tokei_core.default_options())
    set options to tokei_core.default_options()
    set options.files to yes
    set parsed to json.parse(json.stringify(tokei_core.report_to_json(report, options)))
    expect length(parsed.files) to be 3
    expect parsed.files[0].path to be "tests/fixtures/sample/main.rs"
    expect parsed.files[0].language to be "Rust"
end
test "tokei: parse_args returns safe defaults"
    import tokei_core
    set options to tokei_core.parse_args([])
    expect options.json to be no
    expect options.files to be no
    expect options.hidden to be no
    expect options.use_ignore to be yes
    expect options.help to be no
    expect options.version to be no
    expect options.sort_field to be "code"
    expect options.sort_desc to be yes
    expect options.languages to be []
    expect options.excludes to be []
    expect options.targets to be ["."]
end
test "tokei: parse_args reads output flags and targets"
    import tokei_core
    set options to tokei_core.parse_args(["--json", "--files", "--hidden", "--no-ignore", "src", "tests"])
    expect options.json to be yes
    expect options.files to be yes
    expect options.hidden to be yes
    expect options.use_ignore to be no
    expect options.targets to be ["src", "tests"]
end
test "tokei: parse_args validates sort fields and direction"
    import tokei_core
    set options to tokei_core.parse_args(["--sort=lines"])
    expect options.sort_field to be "lines"
    expect options.sort_desc to be yes
    set named to tokei_core.parse_args(["--sort=name"])
    expect named.sort_field to be "name"
    expect named.sort_desc to be no
    set ascending to tokei_core.parse_args(["--sort=code", "--asc"])
    expect ascending.sort_desc to be no
    set descending to tokei_core.parse_args(["--asc", "--desc"])
    expect descending.sort_desc to be yes
    set invalid to tokei_core.parse_args(["--sort=bogus"])
    expect invalid.sort_field to be "code"
end
test "tokei: parse_args reads language and exclude lists"
    import tokei_core
    set options to tokei_core.parse_args(["--languages=Rust,python", "-l", "Go", "--exclude=vendor,node_modules", "-e", "dist"])
    expect options.languages to be ["rust", "python", "go"]
    expect options.excludes to be ["vendor", "node_modules", "dist"]
end
test "tokei: parse_args supports a target separator"
    import tokei_core
    set options to tokei_core.parse_args(["--json", "--", "--not-a-flag", "src"])
    expect options.json to be yes
    expect options.targets to be ["--not-a-flag", "src"]
end
test "tokei: help and version text describe the CLI"
    import tokei_core
    set help to tokei_core.help_text(0)
    expect text.contains(help, "app-tokei") to be yes
    expect text.contains(help, "--json") to be yes
    expect text.contains(help, "--languages") to be yes
    expect text.contains(help, "recursively") to be yes
    expect text.contains(help, tokei_core.version_text(0)) to be yes
    expect tokei_core.version_text(0) to be "app-tokei 0.1.0"
    set version_options to tokei_core.parse_args(["--version"])
    expect version_options.version to be yes
    set short_version to tokei_core.parse_args(["-V"])
    expect short_version.version to be yes
end
test "tokei: split helpers trim and deduplicate"
    import tokei_core
    expect tokei_core.split_list(" a, b ,,a ") to be ["a", "b"]
    expect tokei_core.split_language_list("Rust, rust , PYTHON") to be ["rust", "python"]
    expect tokei_core.append_list(["a"], ["b", "a"]) to be ["a", "b"]
end
test "tokei: field_value exposes numeric and name fields"
    import tokei_core
    set record to {name: "Rust", files: 1, lines: 2, code: 3, comments: 4, blanks: 5}
    expect tokei_core.field_value(record, "files") to be 1
    expect tokei_core.field_value(record, "lines") to be 2
    expect tokei_core.field_value(record, "code") to be 3
    expect tokei_core.field_value(record, "comments") to be 4
    expect tokei_core.field_value(record, "blanks") to be 5
    expect tokei_core.field_value(record, "name") to be "Rust"
    expect tokei_core.field_value(record, "unknown") to be 3
end
test "tokei: sort_languages handles descending name order"
    import tokei_core
    set records to [{name: "Alpha", files: 1, lines: 1, code: 1, comments: 0, blanks: 0}, {name: "Beta", files: 1, lines: 2, code: 2, comments: 0, blanks: 0}]
    set ascending to tokei_core.sort_languages(records, "name", no)
    expect ascending[0].name to be "Alpha"
    set descending to tokei_core.sort_languages(records, "name", yes)
    expect descending[0].name to be "Beta"
end
test "tokei: unknown extensions are ignored in reports"
    import tokei_core
    set options to tokei_core.default_options()
    set ignored to tokei_core.build_report(["tests/fixtures/mixed/notes.unknown"], options)
    expect ignored.totals.files to be 0
    expect ignored.totals.lines to be 0
    expect ignored.languages to be []
    expect ignored.errors to be []
    set known to tokei_core.build_report(["tests/fixtures/sample/nested/lib.py"], options)
    expect known.totals.files to be 1
end
test "tokei: explicit files bypass hidden and ignore filters"
    import tokei_core
    set report to tokei_core.build_report(["tests/fixtures/sample/.hidden.rs"], tokei_core.default_options())
    expect report.totals.files to be 1
    expect report.totals.lines to be 2
    expect report.totals.comments to be 1
    expect report.totals.code to be 1
end
test "tokei: filename lookup is case insensitive"
    import tokei_core
    expect tokei_core.language_for_filename("DOCKERFILE").name to be "Dockerfile"
    expect tokei_core.language_for_filename("MAKEFILE").name to be "Makefile"
    expect tokei_core.language_for_filename("ContainerFile").name to be "Dockerfile"
    expect tokei_core.language_for_filename("CMakeLists.txt").name to be "CMake"
    expect tokei_core.language_for_filename("cmakelists.txt").name to be "CMake"
    expect tokei_core.language_for_filename("Makefile.old") is nothing to be yes
    expect tokei_core.language_for_filename(nothing) is nothing to be yes
end
test "tokei: newer language extensions resolve"
    import tokei_core
    set cases to [["sol", "Solidity"], ["f90", "Fortran"], ["adb", "Ada"], ["vhd", "VHDL"], ["sv", "Verilog"], ["tex", "TeX"], ["elm", "Elm"], ["purs", "PureScript"], ["d", "D"], ["wat", "WebAssembly"], ["rkt", "Racket"], ["gd", "GDScript"], ["cu", "CUDA"], ["glsl", "GLSL"], ["hlsl", "HLSL"], ["vala", "Vala"], ["pas", "Pascal"], ["pro", "Prolog"], ["tcl", "Tcl"], ["awk", "Awk"], ["bat", "Batch"], ["pyx", "Cython"]]
    for each case in cases
        expect tokei_core.language_for_extension(case[0]).name to be case[1]
    end
end
test "tokei: language filters accept names extensions and aliases"
    import tokei_core
    set rust to tokei_core.language_for_extension("rs")
    expect tokei_core.language_matches(rust, "Rust") to be yes
    expect tokei_core.language_matches(rust, "rust") to be yes
    expect tokei_core.language_matches(rust, "rs") to be yes
    expect tokei_core.language_matches(rust, "RS") to be yes
    expect tokei_core.language_matches(rust, "python") to be no
    set csharp to tokei_core.language_for_extension("cs")
    expect tokei_core.language_matches(csharp, "csharp") to be yes
    expect tokei_core.language_matches(csharp, "cs") to be yes
    set cpp to tokei_core.language_for_extension("cpp")
    expect tokei_core.language_matches(cpp, "c++") to be yes
    expect tokei_core.language_matches(cpp, "cpp") to be yes
    expect tokei_core.language_matches(cpp, "cplusplus") to be yes
    set go to tokei_core.language_for_extension("go")
    expect tokei_core.language_matches(go, "golang") to be yes
    set wasm to tokei_core.language_for_extension("wat")
    expect tokei_core.language_matches(wasm, "wasm") to be yes
end
test "tokei: language filters match whole names only"
    import tokei_core
    set c to tokei_core.language_for_extension("c")
    set cpp to tokei_core.language_for_extension("cpp")
    set css to tokei_core.language_for_extension("css")
    expect tokei_core.language_matches(c, "c") to be yes
    expect tokei_core.language_matches(cpp, "c") to be no
    expect tokei_core.language_matches(css, "c") to be no
end
test "tokei: extension language filters keep only requested languages"
    import tokei_core
    set options to tokei_core.default_options()
    set options.languages to ["rs"]
    set report to tokei_core.build_report(["tests/fixtures/sample"], options)
    expect report.totals.files to be 1
    expect report.totals.lines to be 11
    expect length(report.languages) to be 1
    expect report.languages[0].name to be "Rust"
    set options.languages to ["JS"]
    set javascript to tokei_core.build_report(["tests/fixtures/sample"], options)
    expect javascript.totals.files to be 1
    expect javascript.languages[0].name to be "JavaScript"
end
test "tokei: newer language comment syntaxes are counted"
    import tokei_core
    set fortran to tokei_core.language_for_extension("f90")
    set fortran_counts to tokei_core.count_source("! note\nprogram x\nend program\n", fortran)
    expect fortran_counts.comments to be 1
    expect fortran_counts.code to be 2
    set elm to tokei_core.language_for_extension("elm")
    set elm_counts to tokei_core.count_source("{- outer\n{- inner -}\n-}\nmain = 1\n", elm)
    expect elm_counts.comments to be 3
    expect elm_counts.code to be 1
    set tex to tokei_core.language_for_extension("tex")
    set tex_counts to tokei_core.count_source("% note\nplain tex line\n", tex)
    expect tex_counts.comments to be 1
    expect tex_counts.code to be 1
    set wasm to tokei_core.language_for_extension("wat")
    set wasm_counts to tokei_core.count_source("(;\ncomment\n;)\n(module)\n", wasm)
    expect wasm_counts.comments to be 3
    expect wasm_counts.code to be 1
end
test "tokei: legacy CR-only and mixed newlines are normalised"
    import tokei_core
    expect tokei_core.source_lines("a\rb\r") to be ["a", "b"]
    expect tokei_core.source_lines("a\r\nb\nc") to be ["a", "b", "c"]
    expect tokei_core.source_lines("a\r\nb\rc") to be ["a", "b", "c"]
    expect tokei_core.source_lines("a\rb\r\nc\nd") to be ["a", "b", "c", "d"]
    set python to tokei_core.language_for_extension("py")
    set counts to tokei_core.count_source("value = 1\r# note\r\r", python)
    expect counts.lines to be 3
    expect counts.code to be 1
    expect counts.comments to be 1
    expect counts.blanks to be 1
    set mixed to tokei_core.count_source("value = 1\r\n# note\rpass\r\n", python)
    expect mixed.lines to be 3
    expect mixed.code to be 2
    expect mixed.comments to be 1
end
test "tokei: unicode whitespace lines are blank"
    import tokei_core
    set rust to tokei_core.language_for_extension("rs")
    set nbsp to bytes.text([194, 160])
    set ideographic to bytes.text([227, 128, 128])
    set counts to tokei_core.count_source("fn main() {}\n" + nbsp + "\n" + ideographic + "\n" + nbsp + ideographic + "\n", rust)
    expect counts.lines to be 4
    expect counts.code to be 1
    expect counts.comments to be 0
    expect counts.blanks to be 3
end
test "tokei: common tool and dependency directories are ignored"
    import tokei_core
    set options to tokei_core.default_options()
    expect tokei_core.is_ignored_name(".venv", options) to be yes
    expect tokei_core.is_ignored_name("venv", options) to be yes
    expect tokei_core.is_ignored_name(".idea", options) to be yes
    expect tokei_core.is_ignored_name(".next", options) to be yes
    expect tokei_core.is_ignored_name("bower_components", options) to be yes
    expect tokei_core.is_ignored_name("src", options) to be no
    set open to tokei_core.default_options()
    set open.use_ignore to no
    expect tokei_core.is_ignored_name(".venv", open) to be no
end
test "tokei: duplicate targets and paths are counted once"
    import tokei_core
    set report to tokei_core.build_report(["tests/fixtures/sample", "tests/fixtures/sample/", "tests/fixtures/sample/main.rs"], tokei_core.default_options())
    expect report.totals.files to be 3
    expect report.totals.lines to be 24
    expect length(tokei_core.deduplicate_files(["a", "a", "./a"])) to be 1
end
test "tokei: large path sets are deduplicated without quadratic scans"
    import tokei_core
    set paths to []
    set index to 0
    while index < 2000
        set paths to push(paths, "tree/branch-" + to_text(index % 50) + "/file-" + to_text(index) + ".rs")
        set index to index + 1
    end
    set unique to tokei_core.sorted_unique(paths)
    expect length(unique) to be 2000
    expect unique[0] to be "tree/branch-0/file-0.rs"
    expect contains(unique, "tree/branch-49/file-1999.rs") to be yes
    expect tokei_core.sorted_unique(["b", "a", "b", "a"]) to be ["a", "b"]
    set ordered to []
    for each name in ["b", "a", "c", "a"]
        set ordered to tokei_core.sorted_add(ordered, name)
    end
    expect ordered to be ["a", "b", "c"]
    expect tokei_core.sorted_contains(ordered, "b") to be yes
    expect tokei_core.sorted_contains(ordered, "z") to be no
    set doubled to paths
    set index to 0
    while index < 1000
        set doubled to push(doubled, paths[index])
        set index to index + 1
    end
    set deduped to tokei_core.deduplicate_files(doubled)
    expect length(deduped) to be 2000
    expect contains(deduped, "tree/branch-49/file-1999.rs") to be yes
end
test "tokei: unknown extensions in a directory do not abort the report"
    import tokei_core
    set report to tokei_core.build_report(["tests/fixtures/mixed"], tokei_core.default_options())
    expect report.totals.files to be 1
    expect report.totals.lines to be 2
    expect report.languages[0].name to be "Rust"
    expect report.errors to be []
end
test "tokei: module alias does not hide the real source directory"
    import tokei_core
    set collected to tokei_core.collect_files(["."], tokei_core.default_options())
    expect collected.errors to be []
    expect contains(collected.files, "./src/modules/tokei_core.rb") to be yes
    expect contains(collected.files, "./src/app-tokei.rb") to be yes
    expect contains(collected.files, "./modules/tokei_core.rb") to be no
end
test "tokei: run_command reports help and version without scanning"
    import tokei_core
    set help to tokei_core.run_command(["--help"])
    expect help.ok to be yes
    expect help.help to be yes
    expect help.version to be no
    expect text.contains(help.output, "app-tokei") to be yes
    expect text.contains(help.output, "Usage") to be yes
    expect text.contains(help.output, "--output") to be yes
    set version to tokei_core.run_command(["--version"])
    expect version.ok to be yes
    expect version.version to be yes
    expect version.output to be "app-tokei 0.1.0"
    set short_version to tokei_core.run_command(["-v"])
    expect short_version.ok to be yes
    expect short_version.version to be yes
    expect short_version.output to be "app-tokei 0.1.0"
end
test "tokei: run_command builds reports and JSON output"
    import tokei_core
    set result to tokei_core.run_command(["--json", "tests/fixtures/sample"])
    expect result.ok to be yes
    expect result.report.totals.files to be 3
    expect result.report.totals.lines to be 24
    set parsed to json.parse(result.output)
    expect parsed.totals.files to be 3
    expect parsed.totals.code to be 10
    expect length(parsed.languages) to be 3
    set text_result to tokei_core.run_command(["tests/fixtures/sample"])
    expect text_result.ok to be yes
    expect text.contains(text_result.output, "Language") to be yes
    expect text.contains(text_result.output, "Total") to be yes
end
test "tokei: run_command reports missing targets as a failed result"
    import tokei_core
    set result to tokei_core.run_command(["tests/fixtures/not-there"])
    expect result.ok to be no
    expect result.report.totals.files to be 0
    expect length(result.errors) to be 1
    expect text.contains(result.errors[0].message, "no such file") to be yes
end
test "tokei: output format aliases select JSON and text deterministically"
    import tokei_core
    set json_alias to tokei_core.parse_args(["--output=json"])
    expect json_alias.json to be yes
    expect json_alias.errors to be []
    set spaced to tokei_core.parse_args(["--output", "json"])
    expect spaced.json to be yes
    set short_output to tokei_core.parse_args(["-o", "text"])
    expect short_output.json to be no
    set text_after_json to tokei_core.parse_args(["--json", "--output=text"])
    expect text_after_json.json to be no
    set json_after_text to tokei_core.parse_args(["--output=text", "--json"])
    expect json_after_text.json to be yes
    set short_json to tokei_core.parse_args(["-j"])
    expect short_json.json to be yes
    set invalid to tokei_core.parse_args(["--output=yaml"])
    expect length(invalid.errors) to be 1
    expect text.contains(invalid.errors[0], "unknown output format") to be yes
    set missing to tokei_core.parse_args(["--output"])
    expect length(missing.errors) to be 1
    set failed to tokei_core.run_command(["--output=yaml", "tests/fixtures/sample"])
    expect failed.ok to be no
    expect failed.output to be ""
    expect length(failed.errors) to be 1
    expect failed.errors[0].path to be "options"
end
test "tokei: sort accepts spaced and alias forms"
    import tokei_core
    set spaced to tokei_core.parse_args(["--sort", "lines"])
    expect spaced.sort_field to be "lines"
    expect spaced.sort_desc to be yes
    expect spaced.errors to be []
    set named to tokei_core.parse_args(["--sort-by", "name"])
    expect named.sort_field to be "name"
    expect named.sort_desc to be no
    set aliased to tokei_core.parse_args(["--sort-by=blanks"])
    expect aliased.sort_field to be "blanks"
    expect aliased.sort_desc to be yes
    set missing to tokei_core.parse_args(["--sort"])
    expect length(missing.errors) to be 1
    set invalid to tokei_core.parse_args(["--sort=bogus"])
    expect invalid.sort_field to be "code"
    expect length(invalid.errors) to be 1
    set filtered to tokei_core.run_command(["--sort", "name", "--json", "tests/fixtures/sample"])
    expect filtered.ok to be yes
    set parsed to json.parse(filtered.output)
    expect parsed.languages[0].name to be "JavaScript"
    expect parsed.languages[1].name to be "Python"
    expect parsed.languages[2].name to be "Rust"
end
test "tokei: type alias filters by language extension"
    import tokei_core
    set options to tokei_core.parse_args(["--type", "rs"])
    expect options.languages to be ["rs"]
    expect options.errors to be []
    set typed to tokei_core.parse_args(["-t", "py"])
    expect typed.languages to be ["py"]
    set result to tokei_core.run_command(["--type", "rs", "--json", "tests/fixtures/sample"])
    expect result.ok to be yes
    expect result.report.totals.files to be 1
    expect result.report.languages[0].name to be "Rust"
end
test "tokei: missing option values are reported instead of silently ignored"
    import tokei_core
    set languages to tokei_core.parse_args(["--languages"])
    expect length(languages.errors) to be 1
    expect text.contains(languages.errors[0], "requires a language list") to be yes
    set exclude to tokei_core.parse_args(["--exclude"])
    expect length(exclude.errors) to be 1
    expect text.contains(exclude.errors[0], "requires an exclude list") to be yes
    set sort to tokei_core.parse_args(["--sort-by"])
    expect length(sort.errors) to be 1
    expect text.contains(sort.errors[0], "requires a sort field") to be yes
    set failed to tokei_core.run_command(["--languages"])
    expect failed.ok to be no
    expect failed.report is nothing to be yes
    expect length(failed.errors) to be 1
    expect failed.errors[0].path to be "options"
end
test "tokei: per-language totals add up to the report total"
    import tokei_core
    set report to tokei_core.build_report(["tests/fixtures/sample"], tokei_core.default_options())
    set files_total to 0
    set lines_total to 0
    set code_total to 0
    set comments_total to 0
    set blanks_total to 0
    for each language in report.languages
        set files_total to files_total + language.files
        set lines_total to lines_total + language.lines
        set code_total to code_total + language.code
        set comments_total to comments_total + language.comments
        set blanks_total to blanks_total + language.blanks
        expect language.lines to be language.code + language.comments + language.blanks
    end
    expect files_total to be report.totals.files
    expect lines_total to be report.totals.lines
    expect code_total to be report.totals.code
    expect comments_total to be report.totals.comments
    expect blanks_total to be report.totals.blanks
    set payload to tokei_core.report_to_json(report, tokei_core.default_options())
    expect payload.files is nothing to be yes
    set file_options to tokei_core.default_options()
    set file_options.files to yes
    set file_payload to tokei_core.report_to_json(report, file_options)
    expect length(file_payload.files) to be report.totals.files
end
test "tokei: same-shaped ancestor and descendant directories are not cycles"
    import tokei_core
    set walked to tokei_core.walk_directory_budget("tests/fixtures/shape/root", tokei_core.default_options(), [], [], 100)
    set cycles to 0
    for each problem in walked.errors
        if text.contains(problem.message, "cycle") is yes then
            set cycles to cycles + 1
        end
    end
    expect cycles to be 0
    expect contains(walked.files, "tests/fixtures/shape/root/src/src/real.rs") to be yes
    expect contains(walked.files, "tests/fixtures/shape/root/src/tests/keep.rs") to be yes
    expect contains(walked.files, "tests/fixtures/shape/root/tests/keep.rs") to be yes
end
test "tokei: javascript regex literals hide comment markers"
    import tokei_core
    set javascript to tokei_core.language_for_extension("js")
    set counts to tokei_core.count_source("let re = /[/*]/;\nlet x = 1;\n// real comment\nlet y = 2;\n", javascript)
    expect counts.lines to be 4
    expect counts.code to be 3
    expect counts.comments to be 1
    expect counts.blanks to be 0
    set division to tokei_core.count_source("let x = a / b;\n// trailing\n", javascript)
    expect division.code to be 1
    expect division.comments to be 1
    set escaped to tokei_core.count_source("let re = /a\\/\\/b/;\n// note\n", javascript)
    expect escaped.code to be 1
    expect escaped.comments to be 1
end
test "tokei: unknown options are reported instead of ignored"
    import tokei_core
    set options to tokei_core.parse_args(["--hiden"])
    expect length(options.errors) to be 1
    expect text.contains(options.errors[0], "unknown option") to be yes
    expect text.contains(options.errors[0], "--hiden") to be yes
    set failed to tokei_core.run_command(["--hiden", "tests/fixtures/sample"])
    expect failed.ok to be no
    expect failed.output to be ""
    expect length(failed.errors) to be 1
    expect failed.errors[0].path to be "options"
end
test "tokei: hex and unicode character literals are validated"
    import tokei_core
    expect tokei_core.char_literal_open("'\\x41'", 0) is nothing to be no
    expect tokei_core.char_literal_open("'" + "\\" + "u" + "{" + "41" + "}" + "'", 0) is nothing to be no
    expect tokei_core.char_literal_open("'\\u0041'", 0) is nothing to be no
    expect tokei_core.char_literal_open("'\\n'", 0) is nothing to be no
    expect tokei_core.char_literal_open("'a'", 0) is nothing to be no
    expect tokei_core.char_literal_open("'ab'", 0) is nothing to be yes
end
test "tokei: large path sets deduplicate without cubic accumulation"
    import tokei_core
    set paths to []
    set index to 0
    while index < 4000
        set paths to push(paths, "tree/branch-" + to_text(index % 80) + "/file-" + to_text(index) + ".rs")
        set index to index + 1
    end
    set deduped to tokei_core.deduplicate_files(paths)
    expect length(deduped) to be 4000
    expect contains(deduped, "tree/branch-79/file-3999.rs") to be yes
    set unique to tokei_core.sorted_unique(paths)
    expect length(unique) to be 4000
end
