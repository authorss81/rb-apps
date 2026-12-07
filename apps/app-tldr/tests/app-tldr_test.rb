test "parse identity recognizes platform and language variants"
    import tldr_core
    set tst_common to tldr_core.parse_identity("common/tar.md")
    expect tst_common.command to be "tar"
    expect tst_common.platform to be "common"
    expect tst_common.language to be "en"
    set tst_linux to tldr_core.parse_identity("linux/ip.md")
    expect tst_linux.command to be "ip"
    expect tst_linux.platform to be "linux"
    set tst_french to tldr_core.parse_identity("pages.fr/common/tar.md")
    expect tst_french.command to be "tar"
    expect tst_french.platform to be "common"
    expect tst_french.language to be "fr"
    set tst_suffix to tldr_core.parse_identity("linux/tar.fr.md")
    expect tst_suffix.command to be "tar"
    expect tst_suffix.platform to be "linux"
    expect tst_suffix.language to be "fr"
    set tst_dotted to tldr_core.parse_identity("common/foo.bar.md")
    expect tst_dotted.command to be "foo.bar"
    set tst_mac to tldr_core.normalize_platform("Darwin")
    expect tst_mac to be "osx"
    expect tldr_core.normalize_platform("win32") to be "windows"
    expect tldr_core.normalize_language("French") to be "fr"
end
test "build index walks nested pages and sorts deterministically"
    import tldr_core
    set tst_build to tldr_core.build_index("tests/fixtures/pages")
    expect tst_build.ok to be yes
    expect length(tst_build.errors) to be 0
    expect length(tst_build.pages) to be 8
    expect tst_build.pages[0].command to be "alpha"
    expect tst_build.pages[0].platform to be "common"
    expect tst_build.pages[0].language to be "en"
    expect tst_build.pages[0].source to be "common/alpha.md"
    expect tst_build.pages[1].language to be "fr"
    expect tst_build.pages[2].platform to be "linux"
    expect tst_build.pages[2].language to be "en"
    expect tst_build.pages[3].platform to be "linux"
    expect tst_build.pages[3].language to be "fr"
    expect tst_build.pages[7].command to be "open"
    expect tst_build.pages[7].platform to be "osx"
    expect length(tst_build.pages[0].examples) to be 2
    expect tst_build.pages[0].description to be "Common English alpha page."
    set tst_missing to tldr_core.build_index("tests/fixtures/no-such-pages")
    expect tst_missing.ok to be no
    expect text.contains(tst_missing.message, "not found") to be yes
end
test "resolve page prefers exact platform and language then falls back"
    import tldr_core
    set tst_build to tldr_core.build_index("tests/fixtures/pages")
    set tst_linux_fr to tldr_core.resolve_page(tst_build.payload, "alpha", "linux", "fr")
    expect tst_linux_fr.ok to be yes
    expect tst_linux_fr.page.source to be "pages.fr/linux/alpha.md"
    set tst_linux_en to tldr_core.resolve_page(tst_build.payload, "alpha", "linux", "en")
    expect tst_linux_en.ok to be yes
    expect tst_linux_en.page.source to be "linux/alpha.md"
    set tst_osx_fr to tldr_core.resolve_page(tst_build.payload, "alpha", "macos", "fr")
    expect tst_osx_fr.ok to be yes
    expect tst_osx_fr.page.platform to be "common"
    expect tst_osx_fr.page.language to be "fr"
    set tst_osx_en to tldr_core.resolve_page(tst_build.payload, "alpha", "osx", "en")
    expect tst_osx_en.ok to be yes
    expect tst_osx_en.page.source to be "common/alpha.md"
    set tst_suffix to tldr_core.resolve_page(tst_build.payload, "beta", "linux", "fr")
    expect tst_suffix.ok to be yes
    expect tst_suffix.page.source to be "linux/beta.fr.md"
    set tst_open to tldr_core.resolve_page(tst_build.payload, "open", "macos", "en")
    expect tst_open.ok to be yes
    expect tst_open.page.platform to be "osx"
    set tst_absent to tldr_core.resolve_page(tst_build.payload, "open", "linux", "en")
    expect tst_absent.ok to be no
    expect text.contains(tst_absent.message, "No tldr page") to be yes
end
test "fuzzy matching and command scoring rank exact and prefix matches"
    import tldr_core
    set tst_subsequence to tldr_core.fuzzy_match("abc", "a_b_c")
    expect tst_subsequence.matched to be yes
    expect tst_subsequence.positions to be [0, 2, 4]
    expect tst_subsequence.span to be 5
    expect tldr_core.fuzzy_match("abc", "acb").matched to be no
    set tst_empty to tldr_core.fuzzy_match("", "anything")
    expect tst_empty.matched to be yes
    expect tst_empty.score to be 0
    expect tldr_core.fuzzy_match("abc", "ABC").matched to be yes
    expect tldr_core.fuzzy_match("Abc", "abc").matched to be no
    expect tldr_core.fuzzy_match("Abc", "Abc").matched to be yes
    set tst_exact to tldr_core.command_score("git", "git")
    set tst_prefix to tldr_core.command_score("git", "gitlab")
    expect tst_exact.matched to be yes
    expect tst_prefix.matched to be yes
    expect tst_exact.score > tst_prefix.score to be yes
end
test "ranked matches and list limits are deterministic"
    import tldr_core
    set tst_build to tldr_core.build_index("tests/fixtures/pages")
    set tst_ranked to tldr_core.ranked_matches(tst_build.payload, "a", "common", "en", 0)
    expect length(tst_ranked) to be 2
    expect tst_ranked[0].command to be "alpha"
    expect tst_ranked[1].command to be "beta"
    set tst_all to tldr_core.ranked_matches(tst_build.payload, "", "common", "en", 0)
    expect length(tst_all) to be 3
    expect tst_all[0].command to be "alpha"
    expect tst_all[1].command to be "beta"
    expect tst_all[2].command to be "git"
    set tst_limited to tldr_core.ranked_matches(tst_build.payload, "", "common", "en", 2)
    expect length(tst_limited) to be 2
    set tst_none to tldr_core.ranked_matches(tst_build.payload, "zzzz", "common", "en", 0)
    expect length(tst_none) to be 0
end
test "parse page extracts descriptions examples and placeholders"
    import tldr_core
    set tst_read to tldr_core.read_text_status("tests/fixtures/pages/common/alpha.md")
    expect tst_read.ok to be yes
    set tst_identity to tldr_core.parse_identity("common/alpha.md")
    set tst_page to tldr_core.parse_page(tst_read.text, tst_identity)
    expect tst_page.title to be "alpha"
    expect tst_page.description to be "Common English alpha page."
    expect length(tst_page.examples) to be 2
    expect tst_page.examples[0].description to be "Say hello:"
    expect tst_page.examples[0].command to be "alpha hello " + "{" + "{" + "name" + "}" + "}"
    set tst_plain to tldr_core.render_page(tst_page, {color: no, show_source: yes})
    expect text.contains(tst_plain, "alpha hello " + "{" + "{" + "name" + "}" + "}") to be yes
    expect text.contains(tst_plain, "common/alpha.md") to be yes
    expect text.contains(tst_plain, bytes.text([27])) to be no
    set tst_colored to tldr_core.render_page(tst_page, {color: yes, show_source: no})
    expect text.contains(tst_colored, bytes.text([27])) to be yes
    expect text.contains(tst_colored, "{{") to be yes
    set tst_highlighted to tldr_core.highlight_placeholders("echo " + "{" + "{" + "name" + "}" + "}", yes)
    expect text.contains(tst_highlighted, bytes.text([27])) to be yes
    expect text.contains(tst_highlighted, "name") to be yes
    expect tldr_core.highlight_placeholders("echo " + "{" + "{" + "name" + "}" + "}", no) to be "echo " + "{" + "{" + "name" + "}" + "}"
    expect tldr_core.should_color("auto", no) to be no
    expect tldr_core.should_color("auto", yes) to be yes
    expect tldr_core.should_color("always", no) to be yes
    expect tldr_core.should_color("never", yes) to be no
    expect tldr_core.detect_tty({}) to be no
    expect tldr_core.detect_tty({tty_hint: yes}) to be yes
end
test "format index validates checksums trailing data and app identity"
    import tldr_core
    set tst_build to tldr_core.build_index("tests/fixtures/pages")
    set tst_text to tldr_core.format_index(tst_build.payload)
    set tst_separator to text.index_of(tst_text, " ")
    expect tst_separator is not nothing to be yes
    set tst_checksum to text.slice(tst_text, 0, tst_separator)
    set tst_body to text.slice(tst_text, tst_separator + 1, length(tst_text) - tst_separator - 2)
    expect hash_sha256(tst_body) to be tst_checksum
    set tst_loaded to tldr_core.load_index_payload(tst_text)
    expect tst_loaded.ok to be yes
    expect length(tst_loaded.payload.pages) to be 8
    set tst_bad_checksum to tldr_core.load_index_payload("deadbeef " + tst_body + "\n")
    expect tst_bad_checksum.ok to be no
    expect text.contains(tst_bad_checksum.message, "checksum") to be yes
    set tst_trailing to tldr_core.load_index_payload(tst_text + "extra\n")
    expect tst_trailing.ok to be no
    expect text.contains(tst_trailing.message, "trailing") to be yes
    set tst_bad_json to tldr_core.load_index_payload(hash_sha256("not-json") + " not-json\n")
    expect tst_bad_json.ok to be no
    expect text.contains(tst_bad_json.message, "JSON") to be yes
    set tst_wrong_app to tldr_core.load_index_payload(tldr_core.format_index({version: 1, app: "other", root: "tests/fixtures/pages", pages: []}))
    expect tst_wrong_app.ok to be no
    expect text.contains(tst_wrong_app.message, "valid app-tldr") to be yes
end
test "atomic cache writes load and rebuild through the public API"
    import tldr_core
    set tst_cache to "tests/.tldr-test-basic"
    set tst_backup to tst_cache + ".bak"
    if files.exists(tst_cache) then
        files.delete(tst_cache)
    end
    if files.exists(tst_backup) then
        files.delete(tst_backup)
    end
    set tst_build to tldr_core.build_index("tests/fixtures/pages")
    set tst_write to tldr_core.write_index_atomic(tst_cache, tst_build.payload, "basic1")
    expect tst_write.ok to be yes
    expect files.exists(tst_cache) to be yes
    expect files.exists(tst_cache + ".tmp.basic1") to be no
    set tst_read to tldr_core.read_index(tst_cache)
    expect tst_read.ok to be yes
    expect length(tst_read.payload.pages) to be 8
    set tst_loaded to tldr_core.load_or_rebuild_index(tst_cache, "tests/fixtures/pages", {rebuild: no, token: "basic2"})
    expect tst_loaded.ok to be yes
    expect tst_loaded.source to be "cache"
    expect tst_loaded.rebuilt to be no
    expect length(tst_loaded.pages) to be 8
    set tst_rebuilt to tldr_core.load_or_rebuild_index(tst_cache, "tests/fixtures/pages", {rebuild: yes, token: "basic3"})
    expect tst_rebuilt.ok to be yes
    expect tst_rebuilt.source to be "pages"
    expect tst_rebuilt.rebuilt to be yes
    if files.exists(tst_cache) then
        files.delete(tst_cache)
    end
    if files.exists(tst_backup) then
        files.delete(tst_backup)
    end
end
test "corrupt cache is quarantined and rebuilt from pages"
    import tldr_core
    set tst_cache to "tests/.tldr-test-corrupt"
    set tst_backup to tst_cache + ".bak"
    set tst_quarantine to tst_cache + ".corrupt.corrupt1"
    if files.exists(tst_cache) then
        files.delete(tst_cache)
    end
    if files.exists(tst_backup) then
        files.delete(tst_backup)
    end
    if files.exists(tst_quarantine) then
        files.delete(tst_quarantine)
    end
    set tst_build to tldr_core.build_index("tests/fixtures/pages")
    set tst_write to tldr_core.write_index_atomic(tst_cache, tst_build.payload, "corrupt0")
    expect tst_write.ok to be yes
    files.write(tst_cache, "garbage\n")
    set tst_loaded to tldr_core.load_or_rebuild_index(tst_cache, "tests/fixtures/pages", {rebuild: no, token: "corrupt1"})
    expect tst_loaded.ok to be yes
    expect tst_loaded.recovered to be yes
    expect tst_loaded.source to be "pages"
    expect tst_loaded.backup to be tst_quarantine
    expect files.exists(tst_quarantine) to be yes
    expect text.contains(tst_loaded.message, "checksum") to be yes
    set tst_reread to tldr_core.read_index(tst_cache)
    expect tst_reread.ok to be yes
    if files.exists(tst_cache) then
        files.delete(tst_cache)
    end
    if files.exists(tst_backup) then
        files.delete(tst_backup)
    end
    if files.exists(tst_quarantine) then
        files.delete(tst_quarantine)
    end
end
test "corrupt primary restores the previous valid backup"
    import tldr_core
    set tst_cache to "tests/.tldr-test-backup"
    set tst_backup to tst_cache + ".bak"
    set tst_quarantine to tst_cache + ".corrupt.backup2"
    if files.exists(tst_cache) then
        files.delete(tst_cache)
    end
    if files.exists(tst_backup) then
        files.delete(tst_backup)
    end
    if files.exists(tst_quarantine) then
        files.delete(tst_quarantine)
    end
    set tst_build to tldr_core.build_index("tests/fixtures/pages")
    set tst_first to tldr_core.write_index_atomic(tst_cache, tst_build.payload, "backup0")
    expect tst_first.ok to be yes
    set tst_second to tldr_core.write_index_atomic(tst_cache, tst_build.payload, "backup1")
    expect tst_second.ok to be yes
    expect tst_second.wrote_backup to be yes
    expect files.exists(tst_backup) to be yes
    files.write(tst_cache, "garbage\n")
    set tst_loaded to tldr_core.load_or_rebuild_index(tst_cache, "tests/fixtures/pages", {rebuild: no, token: "backup2"})
    expect tst_loaded.ok to be yes
    expect tst_loaded.recovered to be yes
    expect tst_loaded.source to be "backup"
    expect tst_loaded.backup to be tst_quarantine
    expect files.exists(tst_quarantine) to be yes
    set tst_reread to tldr_core.read_index(tst_cache)
    expect tst_reread.ok to be yes
    expect length(tst_reread.payload.pages) to be 8
    if files.exists(tst_cache) then
        files.delete(tst_cache)
    end
    if files.exists(tst_backup) then
        files.delete(tst_backup)
    end
    if files.exists(tst_quarantine) then
        files.delete(tst_quarantine)
    end
end
test "repeated atomic writes leave no temporary files"
    import tldr_core
    set tst_cache to "tests/.tldr-test-repeat"
    set tst_backup to tst_cache + ".bak"
    if files.exists(tst_cache) then
        files.delete(tst_cache)
    end
    if files.exists(tst_backup) then
        files.delete(tst_backup)
    end
    set tst_build to tldr_core.build_index("tests/fixtures/pages")
    set tst_w1 to tldr_core.write_index_atomic(tst_cache, tst_build.payload, "repeat1")
    set tst_w2 to tldr_core.write_index_atomic(tst_cache, tst_build.payload, "repeat2")
    set tst_w3 to tldr_core.write_index_atomic(tst_cache, tst_build.payload, "repeat3")
    expect tst_w1.ok to be yes
    expect tst_w2.ok to be yes
    expect tst_w3.ok to be yes
    expect files.exists(tst_cache + ".tmp.repeat1") to be no
    expect files.exists(tst_cache + ".tmp.repeat2") to be no
    expect files.exists(tst_cache + ".tmp.repeat3") to be no
    set tst_read to tldr_core.read_index(tst_cache)
    expect tst_read.ok to be yes
    if files.exists(tst_cache) then
        files.delete(tst_cache)
    end
    if files.exists(tst_backup) then
        files.delete(tst_backup)
    end
end
test "cache root mismatch triggers a deterministic rebuild"
    import tldr_core
    set tst_cache to "tests/.tldr-test-root"
    set tst_backup to tst_cache + ".bak"
    if files.exists(tst_cache) then
        files.delete(tst_cache)
    end
    if files.exists(tst_backup) then
        files.delete(tst_backup)
    end
    set tst_build to tldr_core.build_index("tests/fixtures/pages")
    set tst_write to tldr_core.write_index_atomic(tst_cache, tst_build.payload, "root1")
    expect tst_write.ok to be yes
    set tst_loaded to tldr_core.load_or_rebuild_index(tst_cache, "tests/fixtures/pages/common", {rebuild: no, token: "root2"})
    expect tst_loaded.ok to be yes
    expect tst_loaded.rebuilt to be yes
    expect tst_loaded.source to be "pages"
    expect length(tst_loaded.pages) to be 3
    if files.exists(tst_cache) then
        files.delete(tst_cache)
    end
    if files.exists(tst_backup) then
        files.delete(tst_backup)
    end
end
test "argument parsing accepts inline and separate option values"
    import tldr_core
    set tst_options to tldr_core.parse_args(["--platform=osx", "--language", "fr", "--search=git", "--limit=3", "--color=never", "--json", "--no-cache", "--pages", "tests/fixtures/pages"])
    expect length(tst_options.errors) to be 0
    expect tst_options.platform to be "osx"
    expect tst_options.language to be "fr"
    expect tst_options.search to be "git"
    expect tst_options.limit to be 3
    expect tst_options.color_mode to be "never"
    expect tst_options.json to be yes
    expect tst_options.no_cache to be yes
    expect tst_options.pages to be "tests/fixtures/pages"
    set tst_color to tldr_core.parse_args(["--color"])
    expect tst_color.color_mode to be "always"
    set tst_tty to tldr_core.parse_args(["--tty", "--no-tty"])
    expect tst_tty.tty_hint to be no
    set tst_stop to tldr_core.parse_args(["--", "--literal"])
    expect tst_stop.command to be "--literal"
    expect length(tst_stop.errors) to be 0
    set tst_unknown to tldr_core.parse_args(["--wat"])
    expect length(tst_unknown.errors) to be 1
    set tst_missing to tldr_core.parse_args(["--pages"])
    expect length(tst_missing.errors) to be 1
    set tst_bad_limit to tldr_core.parse_args(["--limit=nope"])
    expect length(tst_bad_limit.errors) to be 1
    set tst_bad_color to tldr_core.parse_args(["--color=sometimes"])
    expect length(tst_bad_color.errors) to be 1
end
test "run cli renders pages searches lists and reports missing commands"
    import tldr_core
    set tst_cache to "tests/.tldr-test-cli"
    set tst_backup to tst_cache + ".bak"
    if files.exists(tst_cache) then
        files.delete(tst_cache)
    end
    if files.exists(tst_backup) then
        files.delete(tst_backup)
    end
    set tst_page_options to tldr_core.parse_args(["--pages", "tests/fixtures/pages", "--cache", tst_cache, "--platform", "linux", "--language", "fr", "alpha"])
    set tst_page_run to tldr_core.run_cli(tst_page_options)
    expect tst_page_run.ok to be yes
    expect tst_page_run.exit_code to be 0
    expect text.contains(tst_page_run.output, "Page alpha francaise Linux.") to be yes
    expect text.contains(tst_page_run.output, "alpha --linux bonjour " + "{" + "{" + "nom" + "}" + "}") to be yes
    set tst_json_options to tldr_core.parse_args(["--pages", "tests/fixtures/pages", "--cache", tst_cache, "--platform", "linux", "--language", "fr", "--json", "alpha"])
    set tst_json_run to tldr_core.run_cli(tst_json_options)
    expect tst_json_run.ok to be yes
    set tst_json to json.parse(tst_json_run.output)
    expect tst_json.command to be "alpha"
    expect tst_json.matched_language to be "fr"
    expect length(tst_json.page.examples) to be 1
    set tst_search_options to tldr_core.parse_args(["--pages", "tests/fixtures/pages", "--no-cache", "--platform", "linux", "--language", "fr", "--search", "al"])
    set tst_search_run to tldr_core.run_cli(tst_search_options)
    expect tst_search_run.ok to be yes
    expect length(tst_search_run.matches) to be 1
    expect text.contains(tst_search_run.output, "alpha") to be yes
    set tst_list_options to tldr_core.parse_args(["--pages", "tests/fixtures/pages", "--no-cache", "--platform", "common", "--language", "en", "--list", "--limit", "2"])
    set tst_list_run to tldr_core.run_cli(tst_list_options)
    expect tst_list_run.ok to be yes
    expect length(tst_list_run.matches) to be 2
    set tst_index_options to tldr_core.parse_args(["--pages", "tests/fixtures/pages", "--no-cache", "--index", "--json"])
    set tst_index_run to tldr_core.run_cli(tst_index_options)
    expect tst_index_run.ok to be yes
    set tst_index_json to json.parse(tst_index_run.output)
    expect tst_index_json.count to be 8
    set tst_missing_options to tldr_core.parse_args(["--pages", "tests/fixtures/pages", "--no-cache", "--platform", "linux", "--language", "fr", "zzzz"])
    set tst_missing_run to tldr_core.run_cli(tst_missing_options)
    expect tst_missing_run.ok to be no
    expect tst_missing_run.exit_code to be 1
    expect text.contains(tst_missing_run.message, "No tldr page") to be yes
    if files.exists(tst_cache) then
        files.delete(tst_cache)
    end
    if files.exists(tst_backup) then
        files.delete(tst_backup)
    end
end
test "run cli handles help version and invalid arguments"
    import tldr_core
    set tst_help_options to tldr_core.parse_args(["--help"])
    set tst_help_run to tldr_core.run_cli(tst_help_options)
    expect tst_help_run.ok to be yes
    expect text.contains(tst_help_run.output, "Usage:") to be yes
    set tst_version_options to tldr_core.parse_args(["--version"])
    set tst_version_run to tldr_core.run_cli(tst_version_options)
    expect tst_version_run.ok to be yes
    expect text.contains(tst_version_run.output, "app-tldr") to be yes
    set tst_bad_options to tldr_core.parse_args(["--bogus"])
    set tst_bad_run to tldr_core.run_cli(tst_bad_options)
    expect tst_bad_run.ok to be no
    expect tst_bad_run.exit_code to be 2
    set tst_no_pages_options to tldr_core.parse_args(["--pages", "tests/fixtures/no-such-pages", "--no-cache", "alpha"])
    set tst_no_pages_run to tldr_core.run_cli(tst_no_pages_options)
    expect tst_no_pages_run.ok to be no
    expect tst_no_pages_run.exit_code to be 3
end
test "sanitizes control sequences from pages cache and output"
    import tldr_core
    set tst_esc to bytes.text([27])
    set tst_bel to bytes.text([7])
    set tst_hostile to "# evil" + tst_esc + "]0;pwned" + tst_bel + "\n\n> desc" + tst_esc + "[2J\n\n- ex" + tst_esc + "[31m:\n  `cmd" + tst_esc + "[2J " + "{" + "{" + "x" + "}" + "}" + "`\n"
    files.write("tests/fixtures/hostile/pages/common/hostile.md", tst_hostile)
    set tst_build to tldr_core.build_index("tests/fixtures/hostile/pages")
    expect tst_build.ok to be yes
    expect length(tst_build.pages) to be 1
    set tst_page to tst_build.pages[0]
    expect text.contains(tst_page.title, tst_esc) to be no
    expect text.contains(tst_page.description, tst_esc) to be no
    expect text.contains(tst_page.examples[0].command, tst_esc) to be no
    set tst_rendered to tldr_core.render_page(tst_page, {color: no, show_source: yes})
    expect text.contains(tst_rendered, tst_esc) to be no
    expect text.contains(tst_rendered, "pwned") to be yes
    set tst_search_text to tldr_core.render_search_results([{command: "cmd" + tst_esc + "[2J", platform: "common" + tst_esc, language: "en", title: "title" + tst_esc}], {color: no})
    expect text.contains(tst_search_text, tst_esc) to be no
    set tst_cache to "tests/.tldr-test-hostile"
    set tst_backup to tst_cache + ".bak"
    if files.exists(tst_cache) then
        files.delete(tst_cache)
    end
    if files.exists(tst_backup) then
        files.delete(tst_backup)
    end
    set tst_payload to {version: 2, app: "app-tldr", app_version: "0.1.0", generated_at: "", epoch: 0, root: to_text(path.resolve("tests/fixtures/pages")), count: 1, pages: [{command: "evil" + tst_esc + "[2J", platform: "common", language: "en", source: "source" + tst_esc, title: "title" + tst_esc + "]0;pwned" + tst_bel, description: "description" + tst_esc, examples: [{description: "example" + tst_esc, command: "command" + tst_esc + "[2J"}]}]}
    set tst_write to tldr_core.write_index_atomic(tst_cache, tst_payload, "hostile1")
    expect tst_write.ok to be yes
    set tst_loaded to tldr_core.load_or_rebuild_index(tst_cache, "tests/fixtures/pages", {rebuild: no, token: "hostile2"})
    expect tst_loaded.ok to be yes
    expect tst_loaded.source to be "cache"
    expect text.contains(tst_loaded.pages[0].command, tst_esc) to be no
    expect text.contains(tst_loaded.pages[0].title, tst_esc) to be no
    expect text.contains(tst_loaded.pages[0].description, tst_esc) to be no
    expect text.contains(tst_loaded.pages[0].source, tst_esc) to be no
    expect text.contains(tst_loaded.pages[0].examples[0].command, tst_esc) to be no
    set tst_loaded_render to tldr_core.render_page(tst_loaded.pages[0], {color: no, show_source: yes})
    expect text.contains(tst_loaded_render, tst_esc) to be no
    set tst_bad_options to tldr_core.parse_args(["--pages", "tests/fixtures/pages", "--no-cache", "missing" + tst_esc + "[2J"])
    set tst_bad_run to tldr_core.run_cli(tst_bad_options)
    expect tst_bad_run.ok to be no
    expect text.contains(tst_bad_run.message, tst_esc) to be no
    if files.exists(tst_cache) then
        files.delete(tst_cache)
    end
    if files.exists(tst_backup) then
        files.delete(tst_backup)
    end
    files.write("tests/fixtures/hostile/pages/common/hostile.md", "# hostile\n\n> placeholder\n")
end
test "cache roots are canonical and absent roots are not trusted"
    import tldr_core
    set tst_cache to "tests/.tldr-test-canonical"
    set tst_backup to tst_cache + ".bak"
    if files.exists(tst_cache) then
        files.delete(tst_cache)
    end
    if files.exists(tst_backup) then
        files.delete(tst_backup)
    end
    set tst_a to tldr_core.build_index("tests/fixtures/tree_a/pages")
    expect tst_a.ok to be yes
    expect tst_a.payload.root to be to_text(path.resolve("tests/fixtures/tree_a/pages"))
    set tst_written to tldr_core.write_index_atomic(tst_cache, tst_a.payload, "canonical1")
    expect tst_written.ok to be yes
    set tst_b to tldr_core.load_or_rebuild_index(tst_cache, "tests/fixtures/tree_b/pages", {rebuild: no, token: "canonical2"})
    expect tst_b.ok to be yes
    expect tst_b.source to be "pages"
    expect tst_b.rebuilt to be yes
    expect length(tst_b.pages) to be 1
    expect tst_b.pages[0].command to be "bar"
    set tst_legacy_payload to tldr_core.build_index("tests/fixtures/tree_a/pages").payload
    set tst_legacy_payload.root to "pages"
    set tst_legacy to tldr_core.write_index_atomic(tst_cache, tst_legacy_payload, "canonical3")
    expect tst_legacy.ok to be yes
    set tst_legacy_loaded to tldr_core.load_or_rebuild_index(tst_cache, "tests/fixtures/tree_a/pages", {rebuild: no, token: "canonical4"})
    expect tst_legacy_loaded.ok to be yes
    expect tst_legacy_loaded.rebuilt to be yes
    expect tst_legacy_loaded.pages[0].command to be "foo"
    set tst_missing_payload to tldr_core.build_index("tests/fixtures/pages").payload
    set tst_missing_payload.root to to_text(path.resolve("tests/fixtures/no-such-pages"))
    set tst_missing_write to tldr_core.write_index_atomic(tst_cache, tst_missing_payload, "canonical5")
    expect tst_missing_write.ok to be yes
    set tst_missing_loaded to tldr_core.load_or_rebuild_index(tst_cache, "tests/fixtures/no-such-pages", {rebuild: no, token: "canonical6"})
    expect tst_missing_loaded.ok to be no
    expect text.contains(tst_missing_loaded.message, "not found") to be yes
    expect tldr_core.canonical_root("pages") to be to_text(path.resolve("pages"))
    if files.exists(tst_cache) then
        files.delete(tst_cache)
    end
    if files.exists(tst_backup) then
        files.delete(tst_backup)
    end
end
test "walk errors fail the build and never write a cache"
    import tldr_core
    set tst_cache to "tests/.tldr-test-walk-errors"
    set tst_backup to tst_cache + ".bak"
    if files.exists(tst_cache) then
        files.delete(tst_cache)
    end
    if files.exists(tst_backup) then
        files.delete(tst_backup)
    end
    set tst_symlink to tldr_core.build_index("tests/fixtures/symlink/pages")
    expect tst_symlink.ok to be no
    expect length(tst_symlink.errors) > 0 to be yes
    expect text.contains(tst_symlink.message, "symlinked directories are not followed") to be yes
    set tst_symlink_loaded to tldr_core.load_or_rebuild_index(tst_cache, "tests/fixtures/symlink/pages", {rebuild: no, token: "walk1"})
    expect tst_symlink_loaded.ok to be no
    expect files.exists(tst_cache) to be no
    set tst_deep to tldr_core.build_index("tests/fixtures/deep/pages")
    expect tst_deep.ok to be no
    expect text.contains(tst_deep.message, "maximum walk depth") to be yes
    set tst_deep_loaded to tldr_core.load_or_rebuild_index(tst_cache, "tests/fixtures/deep/pages", {rebuild: no, token: "walk2"})
    expect tst_deep_loaded.ok to be no
    expect files.exists(tst_cache) to be no
end
test "a refused cache write still serves the freshly built index"
    import tldr_core
    set tst_cache to "tests/.tldr-missing-dir/cache"
    set tst_loaded to tldr_core.load_or_rebuild_index(tst_cache, "tests/fixtures/pages", {rebuild: no, token: "nowrite1"})
    expect tst_loaded.ok to be yes
    expect tst_loaded.source to be "pages"
    expect tst_loaded.rebuilt to be yes
    expect length(tst_loaded.pages) to be 8
    expect text.contains(tst_loaded.message, "not written") to be yes
    expect files.exists(tst_cache) to be no
    set tst_cli_options to tldr_core.parse_args(["--pages", "tests/fixtures/pages", "--cache", tst_cache, "alpha"])
    set tst_cli_run to tldr_core.run_cli(tst_cli_options)
    expect tst_cli_run.ok to be yes
    expect tst_cli_run.exit_code to be 0
    expect text.contains(tst_cli_run.output, "Common English alpha page.") to be yes
    expect text.contains(tst_cli_run.message, "not written") to be yes
    set tst_build to tldr_core.build_index("tests/fixtures/pages")
    set tst_oversized to tst_build.payload
    set tst_big to ""
    while length(tst_big) <= 8000100
        set tst_big to tst_big + text.pad("x", 1000000, "x")
    end
    set tst_oversized.pages to [{command: "huge", platform: "common", language: "en", source: "common/huge.md", title: "huge", description: tst_big, examples: []}]
    set tst_oversized.count to 1
    set tst_oversized_write to tldr_core.write_index_atomic("tests/.tldr-test-oversized", tst_oversized, "oversize1")
    expect tst_oversized_write.ok to be no
    expect text.contains(tst_oversized_write.message, "too large") to be yes
end
test "limit parsing rejects overflow without throwing"
    import tldr_core
    set tst_huge to "9"
    set tst_i to 0
    while tst_i < 400
        set tst_huge to tst_huge + "9"
        set tst_i to tst_i + 1
    end
    set tst_options to tldr_core.parse_args(["--limit=" + tst_huge])
    expect length(tst_options.errors) to be 1
    expect text.contains(tst_options.errors[0], "non-negative number") to be yes
    expect tldr_core.parse_limit(tst_huge) is nothing to be yes
    expect tldr_core.parse_limit("100") to be 100
end
test "parse identity filters parent directory segments"
    import tldr_core
    set tst_parent to tldr_core.parse_identity("../etc/passwd.md")
    expect tst_parent.command to be "passwd"
    expect tst_parent.platform is not ".." to be yes
    set tst_middle to tldr_core.parse_identity("linux/../common/alpha.md")
    expect tst_middle.command to be "alpha"
    expect tst_middle.platform is not ".." to be yes
end
test "ranked matches and index summary scale to large page sets"
    import tldr_core
    set tst_pages to []
    set tst_i to 0
    while tst_i < 6000
        set tst_name to "cmd" + to_text(tst_i)
        set tst_pages to push(tst_pages, {command: tst_name, platform: "common", language: "en", source: "common/" + tst_name + ".md", title: tst_name, description: "", examples: []})
        set tst_i to tst_i + 1
    end
    set tst_payload to {version: 2, app: "app-tldr", app_version: "0.1.0", generated_at: "", epoch: 0, root: to_text(path.resolve("tests/fixtures/pages")), count: length(tst_pages), pages: tst_pages}
    set tst_limited to tldr_core.ranked_matches(tst_payload, "", "common", "en", 1)
    expect length(tst_limited) to be 1
    set tst_summary to tldr_core.render_index_summary(tst_payload, {color: no})
    expect text.contains(tst_summary, "Commands: 6000") to be yes
end
test "sanitizes C1 controls and rejects non-text cache fields"
    import tldr_core
    set tst_c1 to bytes.text([194, 155])
    set tst_esc to bytes.text([27])
    set tst_inline to tldr_core.sanitize_text("x" + tst_c1 + "2Jy")
    expect text.contains(tst_inline, tst_c1) to be no
    expect tst_inline to be "x?2Jy"
    expect tldr_core.sanitize_text("a\rb") to be "a?b"
    expect tldr_core.sanitize_text("a\tb\nc") to be "a\tb\nc"
    set tst_non_text to tldr_core.sanitize_text(["bad" + tst_esc + "title"])
    expect text.contains(tst_non_text, tst_esc) to be no
    set tst_cache to "tests/.tldr-test-c1"
    set tst_backup to tst_cache + ".bak"
    set tst_bad_cache to tst_cache + ".bad"
    if files.exists(tst_cache) then
        files.delete(tst_cache)
    end
    if files.exists(tst_backup) then
        files.delete(tst_backup)
    end
    set tst_payload to {version: 2, app: "app-tldr", app_version: "0.1.0", generated_at: "", epoch: 0, root: to_text(path.resolve("tests/fixtures/pages")), count: 1, pages: [{command: "c1", platform: "common", language: "en", source: "common/c1.md", title: "title" + tst_c1 + "2J", description: "description" + tst_c1, examples: [{description: "example" + tst_c1, command: "command" + tst_c1 + "[2J"}]}]}
    set tst_write to tldr_core.write_index_atomic(tst_cache, tst_payload, "c1token")
    expect tst_write.ok to be yes
    set tst_loaded to tldr_core.load_or_rebuild_index(tst_cache, "tests/fixtures/pages", {rebuild: no, token: "c1load"})
    expect tst_loaded.ok to be yes
    expect tst_loaded.source to be "cache"
    expect text.contains(tst_loaded.pages[0].title, tst_c1) to be no
    expect text.contains(tst_loaded.pages[0].description, tst_c1) to be no
    expect text.contains(tst_loaded.pages[0].examples[0].command, tst_c1) to be no
    set tst_json to json.stringify(tldr_core.page_json(tst_loaded.pages[0]))
    expect text.contains(tst_json, tst_c1) to be no
    set tst_bad_payload to tst_payload
    set tst_bad_payload.pages to [{command: "bad", platform: "common", language: "en", source: "common/bad.md", title: ["bad" + tst_esc], description: "description", examples: []}]
    set tst_bad_write to tldr_core.write_index_atomic(tst_bad_cache, tst_bad_payload, "bad1")
    expect tst_bad_write.ok to be no
    expect files.exists(tst_bad_cache) to be no
    if files.exists(tst_cache) then
        files.delete(tst_cache)
    end
    if files.exists(tst_backup) then
        files.delete(tst_backup)
    end
end
test "sanitization and trailing trim stay bounded on large inputs"
    import tldr_core
    set tst_c1 to bytes.text([194, 155])
    set tst_esc to bytes.text([27])
    set tst_large to text.pad("a", 200000, "a")
    set tst_clean to tldr_core.sanitize_text(tst_large + tst_c1 + "2J" + tst_esc + "[31m")
    expect text.contains(tst_clean, tst_c1) to be no
    expect text.contains(tst_clean, tst_esc) to be no
    expect text.ends_with(tst_clean, "?[31m") to be yes
    set tst_parts to []
    set tst_i to 0
    while tst_i < 2000
        set tst_parts to push(tst_parts, "echo " + "{" + "{" + "name" + to_text(tst_i) + "}" + "} ")
        set tst_i to tst_i + 1
    end
    set tst_highlighted to tldr_core.highlight_placeholders(text.join(tst_parts, ""), yes)
    expect text.contains(tst_highlighted, "name1999") to be yes
    expect text.contains(tst_highlighted, tst_esc) to be yes
    set tst_page to {command: "big", platform: "common", language: "en", title: "big", description: tst_large + text.pad(" ", 50000, " "), source: "common/big.md", examples: []}
    set tst_rendered to tldr_core.render_page(tst_page, {color: no, show_source: no})
    expect text.ends_with(tst_rendered, " ") to be no
    expect text.ends_with(tst_rendered, "a") to be yes
end
test "build index refuses page sets beyond the serialized index budget"
    import tldr_core
    set tst_root to "tests/fixtures/budget/pages"
    set tst_dir to tst_root + "/common"
    set tst_pad to text.pad("x", 950000, "x")
    set tst_i to 1
    while tst_i <= 9
        set tst_name to "big" + to_text(tst_i)
        if files.exists(tst_dir + "/" + tst_name + ".md") then
            files.delete(tst_dir + "/" + tst_name + ".md")
        end
        set tst_i to tst_i + 1
    end
    set tst_i to 1
    while tst_i <= 9
        set tst_name to "big" + to_text(tst_i)
        files.write(tst_dir + "/" + tst_name + ".md", "# " + tst_name + "\n\n> " + tst_pad + "\n")
        set tst_i to tst_i + 1
    end
    set tst_build to tldr_core.build_index(tst_root)
    expect tst_build.ok to be no
    expect text.contains(tst_build.message, "index exceeds") to be yes
    set tst_i to 1
    while tst_i <= 9
        set tst_name to "big" + to_text(tst_i)
        if files.exists(tst_dir + "/" + tst_name + ".md") then
            files.delete(tst_dir + "/" + tst_name + ".md")
        end
        set tst_i to tst_i + 1
    end
end
test "walk enforces directory queue and entry budgets before growth"
    import tldr_core
    set tst_narrow to tldr_core.walk_pages_with("tests/fixtures/wide/pages", "", 0, {directories: 64, depth: 16, files: 100, entries: 100, directory_entries: 3, index_bytes: 8000000})
    expect length(tst_narrow.errors) > 0 to be yes
    expect text.contains(tldr_core.describe_errors(tst_narrow.errors), "maximum directory entry") to be yes
    expect length(tst_narrow.pages) to be 0
    set tst_many to tldr_core.walk_pages_with("tests/fixtures/wide/pages", "", 0, {directories: 64, depth: 16, files: 100, entries: 3, directory_entries: 100, index_bytes: 8000000})
    expect text.contains(tldr_core.describe_errors(tst_many.errors), "maximum walk entry") to be yes
    set tst_queue to tldr_core.walk_pages_with("tests/fixtures/pages", "", 0, {directories: 2, depth: 16, files: 100, entries: 100, directory_entries: 100, index_bytes: 8000000})
    expect text.contains(tldr_core.describe_errors(tst_queue.errors), "maximum directory budget") to be yes
end
test "query length and cache tokens are bounded"
    import tldr_core
    set tst_long to text.pad("q", 4097, "q")
    set tst_search to tldr_core.parse_args(["--search", tst_long])
    expect length(tst_search.errors) to be 1
    set tst_list to tldr_core.parse_args(["--list", tst_long])
    expect length(tst_list.errors) to be 1
    set tst_ok to tldr_core.parse_args(["--search", text.pad("q", 4096, "q")])
    expect length(tst_ok.errors) to be 0
    expect tldr_core.sanitize_token("../../etc/passwd") to be "etcpasswd"
    expect tldr_core.sanitize_token(bytes.text([27]) + "ok") to be "ok"
    expect tldr_core.sanitize_token("!!!") to be "token"
    set tst_build to tldr_core.build_index("tests/fixtures/pages")
    set tst_write to tldr_core.write_index_atomic("tests/.tldr-test-token", tst_build.payload, "../escape/token")
    expect tst_write.ok to be yes
    expect files.exists("tests/.tldr-test-token.tmp.escapetoken") to be no
    if files.exists("tests/.tldr-test-token") then
        files.delete("tests/.tldr-test-token")
    end
    if files.exists("tests/.tldr-test-token.bak") then
        files.delete("tests/.tldr-test-token.bak")
    end
end
test "API error messages never carry raw control bytes"
    import tldr_core
    set tst_esc to bytes.text([27])
    set tst_bad_options to tldr_core.parse_args(["--bogus" + tst_esc + "[2J"])
    set tst_bad_run to tldr_core.run_cli(tst_bad_options)
    expect tst_bad_run.ok to be no
    expect text.contains(tst_bad_run.message, tst_esc) to be no
    set tst_build to tldr_core.build_index("tests/fixtures/pages")
    set tst_bad_path to "tests/.tldr-no-dir-" + tst_esc + "/cache"
    set tst_bad_write to tldr_core.write_index_atomic(tst_bad_path, tst_build.payload, "err1")
    expect tst_bad_write.ok to be no
    expect text.contains(tst_bad_write.message, tst_esc) to be no
end
test "regional language variants fall back deterministically"
    import tldr_core
    expect tldr_core.normalize_language("PT-br") to be "pt_br"
    expect tldr_core.base_language("pt_br") to be "pt"
    expect tldr_core.language_candidates("pt-br") to be ["pt_br", "pt", "en"]
    expect tldr_core.language_candidates("en") to be ["en"]
    set tst_build to tldr_core.build_index("tests/fixtures/regional/pages")
    expect tst_build.ok to be yes
    expect length(tst_build.pages) to be 6
    set tst_br to tldr_core.resolve_page(tst_build.payload, "delta", "linux", "pt_BR")
    expect tst_br.ok to be yes
    expect tst_br.page.source to be "pages.pt_BR/linux/delta.md"
    expect tst_br.matched_language to be "pt_br"
    set tst_pt to tldr_core.resolve_page(tst_build.payload, "delta", "linux", "pt")
    expect tst_pt.ok to be yes
    expect tst_pt.page.source to be "pages.pt/linux/delta.md"
    set tst_base_fallback to tldr_core.resolve_page(tst_build.payload, "delta", "linux", "pt_PT")
    expect tst_base_fallback.ok to be yes
    expect tst_base_fallback.page.source to be "pages.pt/linux/delta.md"
    set tst_common_br to tldr_core.resolve_page(tst_build.payload, "delta", "osx", "pt_BR")
    expect tst_common_br.ok to be yes
    expect tst_common_br.page.source to be "pages.pt_BR/common/delta.md"
    set tst_english to tldr_core.resolve_page(tst_build.payload, "delta", "linux", "es")
    expect tst_english.ok to be yes
    expect tst_english.page.source to be "linux/delta.md"
end
test "typo tolerant fuzzy ranking stays below exact matches"
    import tldr_core
    expect tldr_core.edit_distance("git", "gti") to be 1
    expect tldr_core.edit_distance("kitten", "sitting") to be 3
    expect tldr_core.edit_distance("", "abc") to be 3
    expect tldr_core.edit_distance("abc", "") to be 3
    set tst_exact to tldr_core.command_score("git", "git")
    set tst_typo to tldr_core.command_score("gti", "git")
    expect tst_typo.matched to be yes
    expect tst_typo.typo to be yes
    expect tst_exact.score > tst_typo.score to be yes
    expect tldr_core.command_score("Gti", "git").matched to be no
    expect tldr_core.command_score("zzzz", "git").matched to be no
    set tst_build to tldr_core.build_index("tests/fixtures/pages")
    set tst_transposed to tldr_core.ranked_matches(tst_build.payload, "gti", "common", "en", 0)
    expect length(tst_transposed) to be 1
    expect tst_transposed[0].command to be "git"
    set tst_swapped to tldr_core.ranked_matches(tst_build.payload, "alhpa", "common", "en", 0)
    expect length(tst_swapped) > 0 to be yes
    expect tst_swapped[0].command to be "alpha"
    set tst_none to tldr_core.ranked_matches(tst_build.payload, "zzzz", "common", "en", 0)
    expect length(tst_none) to be 0
end
test "cache rejects inconsistent counts and metadata"
    import tldr_core
    set tst_cache to "tests/.tldr-test-metadata"
    set tst_backup to tst_cache + ".bak"
    set tst_quarantine to tst_cache + ".corrupt.meta2"
    if files.exists(tst_cache) then
        files.delete(tst_cache)
    end
    if files.exists(tst_backup) then
        files.delete(tst_backup)
    end
    if files.exists(tst_quarantine) then
        files.delete(tst_quarantine)
    end
    set tst_build to tldr_core.build_index("tests/fixtures/pages")
    set tst_bad to json.parse(json.stringify(tst_build.payload))
    set tst_bad.count to length(tst_bad.pages) + 1
    set tst_bad_write to tldr_core.write_index_atomic(tst_cache, tst_bad, "metadata1")
    expect tst_bad_write.ok to be no
    expect text.contains(tst_bad_write.message, "invalid index") to be yes
    expect files.exists(tst_cache) to be no
    set tst_bad_epoch to json.parse(json.stringify(tst_build.payload))
    set tst_bad_epoch.epoch to "yesterday"
    expect tldr_core.write_index_atomic(tst_cache, tst_bad_epoch, "metadata1b").ok to be no
    set tst_bad_generated to json.parse(json.stringify(tst_build.payload))
    set tst_bad_generated.generated_at to ["not", "text"]
    expect tldr_core.write_index_atomic(tst_cache, tst_bad_generated, "metadata1c").ok to be no
    set tst_valid_write to tldr_core.write_index_atomic(tst_cache, tst_build.payload, "metadata1d")
    expect tst_valid_write.ok to be yes
    set tst_forged to json.parse(json.stringify(tst_build.payload))
    set tst_forged.count to length(tst_forged.pages) + 1
    files.write(tst_cache, tldr_core.format_index(tst_forged))
    set tst_loaded_bad to tldr_core.load_or_rebuild_index(tst_cache, "tests/fixtures/pages", {rebuild: no, token: "meta2"})
    expect tst_loaded_bad.ok to be yes
    expect tst_loaded_bad.recovered to be yes
    expect tst_loaded_bad.source to be "pages"
    expect files.exists(tst_quarantine) to be yes
    expect length(tst_loaded_bad.pages) to be 8
    if files.exists(tst_cache) then
        files.delete(tst_cache)
    end
    if files.exists(tst_backup) then
        files.delete(tst_backup)
    end
    if files.exists(tst_quarantine) then
        files.delete(tst_quarantine)
    end
end
test "cli color auto follows tty hints and degrades to plain text"
    import tldr_core
    set tst_esc to bytes.text([27])
    set tst_plain_options to tldr_core.parse_args(["--pages", "tests/fixtures/pages", "--no-cache", "--color=auto", "--no-tty", "alpha"])
    set tst_plain_run to tldr_core.run_cli(tst_plain_options)
    expect tst_plain_run.ok to be yes
    expect text.contains(tst_plain_run.output, tst_esc) to be no
    set tst_tty_options to tldr_core.parse_args(["--pages", "tests/fixtures/pages", "--no-cache", "--color=auto", "--tty", "alpha"])
    set tst_tty_run to tldr_core.run_cli(tst_tty_options)
    expect tst_tty_run.ok to be yes
    expect text.contains(tst_tty_run.output, tst_esc) to be yes
    set tst_always_options to tldr_core.parse_args(["--pages", "tests/fixtures/pages", "--no-cache", "--color=always", "--no-tty", "alpha"])
    set tst_always_run to tldr_core.run_cli(tst_always_options)
    expect tst_always_run.ok to be yes
    expect text.contains(tst_always_run.output, tst_esc) to be yes
    set tst_never_options to tldr_core.parse_args(["--pages", "tests/fixtures/pages", "--no-cache", "--no-color", "--tty", "alpha"])
    set tst_never_run to tldr_core.run_cli(tst_never_options)
    expect tst_never_run.ok to be yes
    expect text.contains(tst_never_run.output, tst_esc) to be no
end
test "atomic swaps ignore stale temporary files and keep concurrent output whole"
    import tldr_core
    set tst_cache to "tests/.tldr-test-atomic-swap"
    set tst_backup to tst_cache + ".bak"
    set tst_stale_temp to tst_cache + ".tmp.concurrent-a"
    set tst_stale_backup_temp to tst_backup + ".tmp.concurrent-b"
    if files.exists(tst_cache) then
        files.delete(tst_cache)
    end
    if files.exists(tst_backup) then
        files.delete(tst_backup)
    end
    if files.exists(tst_stale_temp) then
        files.delete(tst_stale_temp)
    end
    if files.exists(tst_stale_backup_temp) then
        files.delete(tst_stale_backup_temp)
    end
    files.write(tst_stale_temp, "partial index from an interrupted writer\n")
    files.write(tst_stale_backup_temp, "partial backup from an interrupted writer\n")
    set tst_build to tldr_core.build_index("tests/fixtures/pages")
    set tst_first to tldr_core.write_index_atomic(tst_cache, tst_build.payload, "concurrent-a")
    expect tst_first.ok to be yes
    expect files.exists(tst_stale_temp) to be no
    set tst_loaded to tldr_core.load_or_rebuild_index(tst_cache, "tests/fixtures/pages", {rebuild: no, token: "concurrent-c"})
    expect tst_loaded.ok to be yes
    expect tst_loaded.source to be "cache"
    expect length(tst_loaded.pages) to be 8
    set tst_tree_a to tldr_core.build_index("tests/fixtures/tree_a/pages")
    set tst_tree_b to tldr_core.build_index("tests/fixtures/tree_b/pages")
    set tst_wa to tldr_core.write_index_atomic(tst_cache, tst_tree_a.payload, "writer-a")
    set tst_wb to tldr_core.write_index_atomic(tst_cache, tst_tree_b.payload, "writer-b")
    expect tst_wa.ok to be yes
    expect tst_wb.ok to be yes
    expect files.exists(tst_cache + ".tmp.writer-a") to be no
    expect files.exists(tst_cache + ".tmp.writer-b") to be no
    set tst_final to tldr_core.read_index(tst_cache)
    expect tst_final.ok to be yes
    expect length(tst_final.payload.pages) to be 1
    expect tst_final.payload.pages[0].command to be "bar"
    if files.exists(tst_cache) then
        files.delete(tst_cache)
    end
    if files.exists(tst_backup) then
        files.delete(tst_backup)
    end
    if files.exists(tst_stale_backup_temp) then
        files.delete(tst_stale_backup_temp)
    end
end
