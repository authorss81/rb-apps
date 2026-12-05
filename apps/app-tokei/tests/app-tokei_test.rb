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
    set path to "tests/.tokei_binary.rs"
    files.write(path, "let a = 1;" + bytes.text([0]) + "binary")
    set counts to tokei_core.count_file(path, rust)
    expect counts.ok to be no
    expect counts.skipped to be yes
    expect counts.lines to be 0
    files.delete(path)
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
test "tokei: render_report omits the file table by default"
    import tokei_core
    set report to tokei_core.build_report(["tests/fixtures/sample"], tokei_core.default_options())
    set screen to tokei_core.render_report(report, tokei_core.default_options())
    expect text.contains(screen, "main.rs") to be no
    expect text.contains(screen, "Language") to be yes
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
    set report to tokei_core.build_report(["tests/fixtures/sample/nested/lib.py"], options)
    expect report.totals.files to be 1
    set ignored to tokei_core.build_report(["tests/fixtures/named/Makefile"], options)
    expect ignored.totals.files to be 1
    expect ignored.languages[0].name to be "Makefile"
end
test "tokei: explicit files bypass hidden and ignore filters"
    import tokei_core
    set report to tokei_core.build_report(["tests/fixtures/sample/.hidden.rs"], tokei_core.default_options())
    expect report.totals.files to be 1
    expect report.totals.lines to be 2
    expect report.totals.comments to be 1
    expect report.totals.code to be 1
end
