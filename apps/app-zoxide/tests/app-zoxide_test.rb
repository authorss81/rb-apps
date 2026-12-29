test "frecency scoring rewards frequency and recency"
    import app_zoxide_core
    expect app_zoxide_core.zx_test_os_provider_default(to_text(path.resolve("tests"))) to be yes
    set now to 100000
    set old to {path: "/old", rank: 100, last_accessed: now - 36000}
    set recent to {path: "/recent", rank: 20, last_accessed: now}
    set frequent to {path: "/frequent", rank: 50, last_accessed: now - 7200}
    set future to {path: "/future", rank: 4, last_accessed: now + 5000}
    expect app_zoxide_core.frecency(old, now) > 9.9 to be yes
    expect app_zoxide_core.frecency(old, now) < 10.1 to be yes
    expect app_zoxide_core.frecency(recent, now) > app_zoxide_core.frecency(old, now) to be yes
    expect app_zoxide_core.frecency(frequent, now) > app_zoxide_core.frecency(recent, now) to be yes
    expect app_zoxide_core.frecency(future, now) to be 4
end
test "visiting directories increments rank and refreshes recency"
    import app_zoxide_core
    expect app_zoxide_core.zx_test_os_provider_default(to_text(path.resolve("tests"))) to be yes
    set db to app_zoxide_core.zx_empty_db(0)
    set first to app_zoxide_core.add_visit(db, "/work/a/", 1000, {})
    expect first.ok to be yes
    expect first.excluded to be no
    expect first.entry.path to be "/work/a"
    expect first.entry.rank to be 1
    expect first.entry.last_accessed to be 1000
    set second to app_zoxide_core.add_visit(first.db, "/work/a", 2000, {})
    expect second.entry.rank to be 2
    expect second.entry.last_accessed to be 2000
    set third to app_zoxide_core.add_visit(second.db, "/work/a", 3000, {increment: 5})
    expect third.entry.rank to be 7
    set other to app_zoxide_core.add_visit(third.db, "/work/b", 3000, {})
    expect length(other.db.entries) to be 2
    expect app_zoxide_core.add_visit(other.db, "", 3000, {}).ok to be no
end
test "query resolves partial words and ranks by score"
    import app_zoxide_core
    expect app_zoxide_core.zx_test_os_provider_default(to_text(path.resolve("tests"))) to be yes
    set now to 100000
    set db to {format: "app-zoxide-db", version: 1, updated: now, entries: [{path: "/work/old", rank: 100, last_accessed: now - 36000}, {path: "/work/recent", rank: 2, last_accessed: now}, {path: "/home/recent", rank: 3, last_accessed: now}]}
    set recent to app_zoxide_core.query_entries(db, "RECENT", now, {})
    expect length(recent) to be 2
    expect recent[0].path to be "/home/recent"
    expect recent[1].path to be "/work/recent"
    set all to app_zoxide_core.query_entries(db, "", now, {})
    expect all[0].path to be "/work/old"
    set resolved to app_zoxide_core.resolve_query(db, "work/rec", now, {})
    expect resolved to be "/work/recent"
    expect app_zoxide_core.resolve_query(db, "missing", now, {}) to be nothing
    set limited to app_zoxide_core.query_entries(db, "", now, {limit: 1})
    expect length(limited) to be 1
end
test "exclusion patterns filter adds and queries"
    import app_zoxide_core
    expect app_zoxide_core.zx_test_os_provider_default(to_text(path.resolve("tests"))) to be yes
    set now to 5000
    set patterns to ["/tmp/*", "/work"]
    expect app_zoxide_core.is_excluded("/tmp/scratch", patterns) to be yes
    expect app_zoxide_core.is_excluded("/work/repo", patterns) to be yes
    expect app_zoxide_core.is_excluded("/home/user", patterns) to be no
    expect app_zoxide_core.glob_match("/a/b/c", "/a/*/c") to be yes
    expect app_zoxide_core.glob_match("/a/b/c", "/a/*/d") to be no
    expect app_zoxide_core.glob_match("/a/b", "/a/?") to be yes
    set db to {format: "app-zoxide-db", version: 1, updated: 0, entries: [{path: "/tmp/x", rank: 9, last_accessed: now}, {path: "/work/x", rank: 9, last_accessed: now}, {path: "/home/x", rank: 1, last_accessed: now}]}
    set matches to app_zoxide_core.query_entries(db, "", now, {exclusions: patterns})
    expect length(matches) to be 1
    expect matches[0].path to be "/home/x"
    set skipped to app_zoxide_core.add_visit(app_zoxide_core.zx_empty_db(0), "/tmp/skip", now, {exclusions: patterns})
    expect skipped.ok to be yes
    expect skipped.excluded to be yes
    expect length(skipped.db.entries) to be 0
end
test "database format round trips and detects checksum tampering"
    import app_zoxide_core
    expect app_zoxide_core.zx_test_os_provider_default(to_text(path.resolve("tests"))) to be yes
    set now to 1000
    set db to {format: "app-zoxide-db", version: 1, updated: now, entries: [{path: "/a", rank: 2, last_accessed: now}, {path: "/b", rank: 1, last_accessed: now}]}
    set rendered to app_zoxide_core.format_database(db)
    expect text.starts_with(rendered, "app-zoxide-db 1 ") to be yes
    set parsed to app_zoxide_core.parse_database(rendered, now)
    expect parsed.ok to be yes
    expect parsed.legacy to be no
    expect length(parsed.db.entries) to be 2
    expect parsed.db.entries[0].path to be "/a"
    set marker to text.index_of(rendered, "\n")
    set body to text.slice(rendered, marker + 1, length(rendered) - marker - 1)
    set tampered to "app-zoxide-db 1 " + "0000000000000000000000000000000000000000000000000000000000000000" + "\n" + body
    set broken to app_zoxide_core.parse_database(tampered, now)
    expect broken.ok to be no
    expect broken.corrupt to be yes
    expect broken.db is nothing to be yes
end
test "legacy zoxide databases are migrated and backed up"
    import app_zoxide_core
    expect app_zoxide_core.zx_test_os_provider_default(to_text(path.resolve("tests"))) to be yes
    set path to app_zoxide_core.zx_home_dir() + "/.zoxide_legacy.db"
    if files.exists(path) then
        files.delete(path)
    end
    if files.exists(path + ".bak") then
        files.delete(path + ".bak")
    end
    files.write(path, "/legacy/one|4|1000\n/legacy/two|1|900\n")
    set opened to app_zoxide_core.open_database(path, {now: 2000})
    expect opened.ok to be yes
    expect opened.legacy to be yes
    expect opened.migrated to be yes
    expect opened.source to be "legacy"
    expect length(opened.db.entries) to be 2
    expect files.exists(path + ".bak") to be yes
    expect text.starts_with(files.read(path), "app-zoxide-db 1 ") to be yes
    set reloaded to app_zoxide_core.load_database(path)
    expect reloaded.ok to be yes
    expect reloaded.legacy to be no
    expect length(reloaded.db.entries) to be 2
    files.delete(path)
    files.delete(path + ".bak")
end
test "corrupt databases are quarantined and rebuilt"
    import app_zoxide_core
    expect app_zoxide_core.zx_test_os_provider_default(to_text(path.resolve("tests"))) to be yes
    set path to app_zoxide_core.zx_home_dir() + "/.zoxide_corrupt.db"
    if files.exists(path) then
        files.delete(path)
    end
    if files.exists(path + ".bak") then
        files.delete(path + ".bak")
    end
    files.write(path, "not a database\n!!!\n")
    set opened to app_zoxide_core.open_database(path, {now: 1000})
    expect opened.ok to be yes
    expect opened.corrupt to be yes
    expect opened.recovered to be no
    expect opened.source to be "empty"
    expect length(opened.db.entries) to be 0
    expect opened.quarantine is not "" to be yes
    expect files.exists(opened.quarantine) to be yes
    expect text.contains(files.read(opened.quarantine), "not a database") to be yes
    set rebuilt to app_zoxide_core.load_database(path)
    expect rebuilt.ok to be yes
    expect rebuilt.corrupt to be no
    expect length(rebuilt.db.entries) to be 0
    files.delete(path)
    files.delete(opened.quarantine)
    if files.exists(path + ".bak") then
        files.delete(path + ".bak")
    end
end
test "corrupt native databases are quarantined without salvaging unverified payload"
    import app_zoxide_core
    expect app_zoxide_core.zx_test_os_provider_default(to_text(path.resolve("tests"))) to be yes
    set path to app_zoxide_core.zx_home_dir() + "/.zoxide_salvage.db"
    if files.exists(path) then
        files.delete(path)
    end
    if files.exists(path + ".bak") then
        files.delete(path + ".bak")
    end
    set db to {format: "app-zoxide-db", version: 1, updated: 1000, entries: [{path: "/salvage/a", rank: 3, last_accessed: 1000}, {path: "/salvage/b", rank: 2, last_accessed: 1000}]}
    set rendered to app_zoxide_core.format_database(db)
    set marker to text.index_of(rendered, "\n")
    set body to text.slice(rendered, marker + 1, length(rendered) - marker - 1)
    files.write(path, "app-zoxide-db 1 " + "0000000000000000000000000000000000000000000000000000000000000000" + "\n" + body)
    set opened to app_zoxide_core.open_database(path, {now: 2000})
    expect opened.ok to be yes
    expect opened.corrupt to be yes
    expect opened.recovered to be no
    expect opened.source to be "empty"
    expect length(opened.db.entries) to be 0
    expect opened.quarantine is not "" to be yes
    expect files.exists(opened.quarantine) to be yes
    set rebuilt to app_zoxide_core.load_database(path)
    expect rebuilt.ok to be yes
    expect length(rebuilt.db.entries) to be 0
    files.delete(path)
    files.delete(opened.quarantine)
end
test "a valid backup restores after corruption"
    import app_zoxide_core
    expect app_zoxide_core.zx_test_os_provider_default(to_text(path.resolve("tests"))) to be yes
    set path to app_zoxide_core.zx_home_dir() + "/.zoxide_backup.db"
    if files.exists(path) then
        files.delete(path)
    end
    if files.exists(path + ".bak") then
        files.delete(path + ".bak")
    end
    set db1 to {format: "app-zoxide-db", version: 1, updated: 1000, entries: [{path: "/backup/a", rank: 1, last_accessed: 1000}]}
    set db2 to {format: "app-zoxide-db", version: 1, updated: 2000, entries: [{path: "/backup/a", rank: 2, last_accessed: 2000}]}
    set save1 to app_zoxide_core.save_database(db1, path, {merge: no, now: 1000})
    expect save1.ok to be yes
    set save2 to app_zoxide_core.save_database(db2, path, {merge: no, now: 2000})
    expect save2.ok to be yes
    expect files.exists(path + ".bak") to be yes
    files.write(path, "completely broken")
    set opened to app_zoxide_core.open_database(path, {now: 3000})
    expect opened.ok to be yes
    expect opened.corrupt to be yes
    expect opened.recovered to be yes
    expect opened.source to be "backup"
    expect length(opened.db.entries) to be 1
    expect opened.db.entries[0].path to be "/backup/a"
    expect opened.db.entries[0].rank to be 1
    files.delete(path)
    files.delete(path + ".bak")
    if opened.quarantine is not "" then
        if files.exists(opened.quarantine) then
            files.delete(opened.quarantine)
        end
    end
end
test "concurrent saves merge paths and concurrent increments"
    import app_zoxide_core
    expect app_zoxide_core.zx_test_os_provider_default(to_text(path.resolve("tests"))) to be yes
    set path to app_zoxide_core.zx_home_dir() + "/.zoxide_concurrent.db"
    if files.exists(path) then
        files.delete(path)
    end
    if files.exists(path + ".bak") then
        files.delete(path + ".bak")
    end
    set db_a to {format: "app-zoxide-db", version: 1, updated: 1000, entries: [{path: "/con/a", rank: 1, last_accessed: 1000}]}
    set db_b to {format: "app-zoxide-db", version: 1, updated: 1000, entries: [{path: "/con/b", rank: 1, last_accessed: 1000}]}
    set saved_a to app_zoxide_core.save_database(db_a, path, {merge: no, now: 1000})
    expect saved_a.ok to be yes
    set saved_b to app_zoxide_core.save_database(db_b, path, {merge: yes, now: 1000})
    expect saved_b.ok to be yes
    set merged to app_zoxide_core.load_database(path)
    expect length(merged.db.entries) to be 2
    set same_path to app_zoxide_core.zx_home_dir() + "/.zoxide_concurrent_same.db"
    if files.exists(same_path) then
        files.delete(same_path)
    end
    if files.exists(same_path + ".bak") then
        files.delete(same_path + ".bak")
    end
    set base to {format: "app-zoxide-db", version: 1, updated: 1000, entries: [{path: "/same", rank: 1, last_accessed: 1000}]}
    set base_saved to app_zoxide_core.save_database(base, same_path, {merge: no, now: 1000})
    expect base_saved.ok to be yes
    set left to app_zoxide_core.add_visit(base, "/same", 1100, {}).db
    set right to app_zoxide_core.add_visit(base, "/same", 1200, {}).db
    expect app_zoxide_core.save_database(left, same_path, {base: base, merge: yes, now: 1100}).ok to be yes
    expect app_zoxide_core.save_database(right, same_path, {base: base, merge: yes, now: 1200}).ok to be yes
    set final_state to app_zoxide_core.load_database(same_path)
    expect final_state.db.entries[0].rank to be 3
    expect final_state.db.entries[0].last_accessed to be 1200
    files.delete(path)
    files.delete(path + ".bak")
    files.delete(same_path)
    files.delete(same_path + ".bak")
end
test "persistent add remove and import export round trip"
    import app_zoxide_core
    expect app_zoxide_core.zx_test_os_provider_default(to_text(path.resolve("tests"))) to be yes
    set path to app_zoxide_core.zx_home_dir() + "/.zoxide_persist.db"
    set legacy to app_zoxide_core.zx_home_dir() + "/.zoxide_import_legacy.txt"
    set exported to app_zoxide_core.zx_home_dir() + "/.zoxide_export.txt"
    if files.exists(path) then
        files.delete(path)
    end
    if files.exists(path + ".bak") then
        files.delete(path + ".bak")
    end
    set a to app_zoxide_core.add_persistent("/persist/a", {db: path, now: 1000})
    set b to app_zoxide_core.add_persistent("/persist/b", {db: path, now: 1000})
    expect a.ok to be yes
    expect b.ok to be yes
    set removed to app_zoxide_core.remove_persistent("/persist/a", {db: path, now: 2000})
    expect removed.ok to be yes
    expect removed.removed to be yes
    expect length(app_zoxide_core.load_database(path).db.entries) to be 1
    expect app_zoxide_core.remove_persistent("/persist/missing", {db: path, now: 2000}).removed to be no
    files.write(legacy, "/persist/c|3|1500\n/persist/b|2|1500\n")
    set imported to app_zoxide_core.import_database(legacy, {db: path, now: 2000})
    expect imported.ok to be yes
    expect imported.imported to be 2
    set loaded to app_zoxide_core.load_database(path)
    expect length(loaded.db.entries) to be 2
    expect app_zoxide_core.zx_find_entry(loaded.db.entries, "/persist/b").rank to be 3
    set did_export to app_zoxide_core.export_database(loaded.db, exported, {})
    expect did_export.ok to be yes
    set text_out to files.read(exported)
    expect text.contains(text_out, "/persist/c|3|1500") to be yes
    files.delete(path)
    files.delete(path + ".bak")
    files.delete(legacy)
    files.delete(exported)
end
test "interactive picker navigates filters accepts and cancels"
    import app_zoxide_core
    expect app_zoxide_core.zx_test_os_provider_default(to_text(path.resolve("tests"))) to be yes
    set now to 1000
    set db to {format: "app-zoxide-db", version: 1, updated: now, entries: [{path: "/pick/a", rank: 1, last_accessed: now}, {path: "/pick/b", rank: 2, last_accessed: now}, {path: "/pick/c", rank: 3, last_accessed: now}]}
    set state to app_zoxide_core.zx_picker_new(db.entries, "", now)
    expect length(state.filtered) to be 3
    expect state.filtered[0].path to be "/pick/c"
    set state to app_zoxide_core.zx_picker_apply(state, "down")
    expect state.cursor to be 1
    set state to app_zoxide_core.zx_picker_apply(state, "end")
    expect state.cursor to be 2
    set state to app_zoxide_core.zx_picker_apply(state, "enter")
    expect state.done to be yes
    expect state.selected to be "/pick/a"
    set cancelled to app_zoxide_core.zx_picker_new(db.entries, "", now)
    set cancelled to app_zoxide_core.zx_picker_apply(cancelled, "esc")
    expect cancelled.cancelled to be yes
    set cancelled to app_zoxide_core.zx_picker_apply(cancelled, "down")
    expect cancelled.cursor to be 0
    set empty to app_zoxide_core.zx_picker_new(db.entries, "", now)
    set empty to app_zoxide_core.zx_picker_apply(empty, "")
    expect empty.cancelled to be yes
    set typed to app_zoxide_core.zx_picker_new(db.entries, "", now)
    set typed to app_zoxide_core.zx_picker_apply(typed, "pick/b")
    expect length(typed.filtered) to be 1
    expect typed.filtered[0].path to be "/pick/b"
    set typed to app_zoxide_core.zx_picker_apply(typed, "backspace")
    expect typed.query to be "pick/"
    set typed to app_zoxide_core.zx_picker_apply(typed, "ctrl-u")
    expect typed.query to be ""
    expect length(typed.filtered) to be 3
end
test "interactive selection supports keys and direct indexes"
    import app_zoxide_core
    expect app_zoxide_core.zx_test_os_provider_default(to_text(path.resolve("tests"))) to be yes
    set now to 1000
    set db to {format: "app-zoxide-db", version: 1, updated: now, entries: [{path: "/sel/a", rank: 1, last_accessed: now}, {path: "/sel/b", rank: 2, last_accessed: now}, {path: "/sel/c", rank: 3, last_accessed: now}]}
    set by_keys to app_zoxide_core.interactive_select(db, "", ["down", "enter"], now, {})
    expect by_keys.ok to be yes
    expect by_keys.selected to be "/sel/b"
    set by_index to app_zoxide_core.interactive_select(db, "", nothing, now, {pick_index: 2})
    expect by_index.ok to be yes
    expect by_index.selected to be "/sel/a"
    set filtered to app_zoxide_core.interactive_select(db, "b", ["enter"], now, {})
    expect filtered.ok to be yes
    expect filtered.selected to be "/sel/b"
    set excluded to app_zoxide_core.interactive_select(db, "", ["enter"], now, {exclusions: ["/sel/*"]})
    expect excluded.ok to be no
    expect excluded.message to be "no matching directory"
    set out_of_range to app_zoxide_core.interactive_select(db, "", nothing, now, {pick_index: 99})
    expect out_of_range.ok to be no
    expect out_of_range.message to be "selection index is out of range"
end
test "shell hooks for bash zsh and fish include exclusions"
    import app_zoxide_core
    expect app_zoxide_core.zx_test_os_provider_default(to_text(path.resolve("tests"))) to be yes
    set dl to bytes.text([36])
    set lb to bytes.text([123])
    set rb to bytes.text([125])
    for each shell_name in ["bash", "zsh", "fish"]
        set built to app_zoxide_core.build_shell_hook(shell_name, {exclusions: ["/tmp/*", "/var/cache"]})
        expect built.ok to be yes
        expect built.shell to be shell_name
        expect text.contains(built.script, "app-zoxide shell integration for " + shell_name) to be yes
        expect text.contains(built.script, "__zoxide_hook") to be yes
        expect text.contains(built.script, "--exclude") to be yes
        expect text.contains(built.script, "/tmp/*") to be yes
        expect text.contains(built.script, "/var/cache") to be yes
        expect text.contains(built.script, "@@ZX") to be no
        expect text.contains(built.script, "command 'zoxide' --db '") to be yes
        expect text.contains(built.script, "add --exclude") to be yes
        if shell_name is "fish" then
            expect text.contains(built.script, "function __zoxide_hook --on-event fish_prompt") to be yes
            expect text.contains(built.script, "-- " + dl + "PWD >/dev/null 2>&1") to be yes
            expect text.contains(built.script, "cd -- " + dl + "result") to be yes
            expect text.contains(built.script, "if test -n \"" + dl + "result\"") to be yes
            expect text.contains(built.script, "function z") to be yes
            expect text.contains(built.script, "function zi") to be yes
        else
            expect text.contains(built.script, "return " + dl + "ret") to be yes
            expect text.contains(built.script, "-- \"" + dl + lb + "PWD" + rb + "\" >/dev/null 2>&1") to be yes
            expect text.contains(built.script, "cd -- \"" + dl + "result\" || return " + dl + "?") to be yes
            expect text.contains(built.script, "z() {") to be yes
            expect text.contains(built.script, "zi() {") to be yes
            if shell_name is "bash" then
                expect text.contains(built.script, "case \":" + dl + lb + "PROMPT_COMMAND:-" + rb + ":\" in") to be yes
                expect text.contains(built.script, "[ -n \"" + dl + "result\" ] && cd -- \"" + dl + "result\"") to be yes
            else
                expect text.contains(built.script, "autoload -Uz add-zsh-hook") to be yes
                expect text.contains(built.script, "add-zsh-hook precmd __zoxide_hook") to be yes
                expect text.contains(built.script, "[[ -n \"" + dl + "result\" ]] && cd -- \"" + dl + "result\"") to be yes
            end
        end
    end
    set quoted to app_zoxide_core.build_shell_hook("bash", {exclusions: ["/tmp/it's"]})
    expect quoted.ok to be yes
    expect text.contains(quoted.script, "'\\''") to be yes
    expect app_zoxide_core.build_shell_hook("powershell", {}).ok to be no
end
test "cli option parser handles the full surface and errors"
    import app_zoxide_core
    expect app_zoxide_core.zx_test_os_provider_default(to_text(path.resolve("tests"))) to be yes
    set options to app_zoxide_core.zx_parse_args(["--db", "x.db", "--now", "1000", "--exclude", "/tmp/*", "--exclude-file", "pats", "--score", "4", "--keys", "down,enter", "--pick", "1", "--list", "--json", "query", "alpha"])
    expect options.db to be "x.db"
    expect options.now to be 1000
    expect length(options.exclusions) to be 1
    expect length(options.exclude_files) to be 1
    expect options.score to be 4
    expect options.keys to be ["down", "enter"]
    expect options.pick_index to be 1
    expect options.list to be yes
    expect options.json to be yes
    expect options.command to be "query"
    expect options.args to be ["alpha"]
    expect length(app_zoxide_core.zx_parse_args(["--exclude"]).errors) to be 1
    expect length(app_zoxide_core.zx_parse_args(["--db"]).errors) to be 1
    expect length(app_zoxide_core.zx_parse_args(["--now"]).errors) to be 1
    expect length(app_zoxide_core.zx_parse_args(["--bogus"]).errors) to be 1
    expect app_zoxide_core.zx_parse_args(["z", "foo"]).command to be "z"
    expect app_zoxide_core.zx_parse_args(["--theme=dark"]).errors[0] to be "Unknown option: --theme=dark"
end
test "cli adds queries lists exports and removes with exclusions"
    import app_zoxide_core
    expect app_zoxide_core.zx_test_os_provider_default(to_text(path.resolve("tests"))) to be yes
    set path to app_zoxide_core.zx_home_dir() + "/.zoxide_cli.db"
    set exported to app_zoxide_core.zx_home_dir() + "/.zoxide_cli_export.txt"
    if files.exists(path) then
        files.delete(path)
    end
    if files.exists(path + ".bak") then
        files.delete(path + ".bak")
    end
    expect app_zoxide_core.main(["--db", path, "--now", "1000", "add", "/cli/alpha"]).ok to be yes
    expect app_zoxide_core.main(["--db", path, "--now", "2000", "add", "/cli/alpha"]).ok to be yes
    expect app_zoxide_core.main(["--db", path, "--now", "2000", "add", "/cli/beta"]).ok to be yes
    set query to app_zoxide_core.main(["--db", path, "--now", "2000", "query", "alp"])
    expect query.ok to be yes
    expect query.output to be "/cli/alpha"
    set listed to app_zoxide_core.main(["--db", path, "--now", "2000", "--list", "query"])
    expect text.contains(listed.output, "/cli/alpha") to be yes
    expect text.contains(listed.output, "/cli/beta") to be yes
    set json_out to app_zoxide_core.main(["--db", path, "--now", "2000", "--json", "query", "alp"])
    expect text.contains(json_out.output, "\"path\"") to be yes
    set missing to app_zoxide_core.main(["--db", path, "--now", "2000", "query", "nomatch"])
    expect missing.ok to be no
    expect missing.exit_code to be 1
    set picked to app_zoxide_core.main(["--db", path, "--now", "2000", "--keys", "down,enter", "zi"])
    expect picked.ok to be yes
    expect text.contains(picked.output, "/cli/") to be yes
    set excluded to app_zoxide_core.main(["--db", path, "--now", "2000", "--exclude", "/tmp/*", "--json", "add", "/tmp/skip"])
    expect excluded.ok to be yes
    set after_skip to app_zoxide_core.main(["--db", path, "--now", "2000", "--list", "query", "tmp"])
    expect after_skip.output to be ""
    set removed to app_zoxide_core.main(["--db", path, "--now", "3000", "remove", "/cli/alpha"])
    expect removed.ok to be yes
    set after_remove to app_zoxide_core.main(["--db", path, "--now", "3000", "query", "alpha"])
    expect after_remove.ok to be no
    set did_export to app_zoxide_core.main(["--db", path, "--now", "3000", "export", exported])
    expect did_export.ok to be yes
    expect text.contains(files.read(exported), "/cli/beta|1|2000") to be yes
    set init to app_zoxide_core.main(["init", "bash"])
    expect init.ok to be yes
    expect text.contains(init.output, "app-zoxide shell integration for bash") to be yes
    files.delete(path)
    files.delete(path + ".bak")
    files.delete(exported)
end
test "cli doctor reports recovery and rebuilds normalized data"
    import app_zoxide_core
    expect app_zoxide_core.zx_test_os_provider_default(to_text(path.resolve("tests"))) to be yes
    set path to app_zoxide_core.zx_home_dir() + "/.zoxide_doctor.db"
    if files.exists(path) then
        files.delete(path)
    end
    if files.exists(path + ".bak") then
        files.delete(path + ".bak")
    end
    files.write(path, "/doctor/a|2|1000\n")
    set report to app_zoxide_core.main(["--db", path, "--now", "2000", "--json", "doctor"])
    expect report.ok to be yes
    set opened to app_zoxide_core.open_database(path, {now: 2000})
    expect text.contains(report.output, "\"migrated\": true") to be yes
    expect opened.legacy to be no
    expect length(opened.db.entries) to be 1
    set rebuilt to app_zoxide_core.main(["--db", path, "--now", "2000", "--rebuild", "doctor"])
    expect rebuilt.ok to be yes
    expect text.contains(rebuilt.output, "Entries: 1") to be yes
    files.delete(path)
    files.delete(path + ".bak")
end

test "numeric validation rejects invalid timestamps scores indexes and entries"
    import app_zoxide_core
    expect app_zoxide_core.zx_test_os_provider_default(to_text(path.resolve("tests"))) to be yes
    set db to app_zoxide_core.zx_empty_db(0)
    expect app_zoxide_core.add_visit(db, "/num/a", 1000, {}).ok to be yes
    expect app_zoxide_core.add_visit(db, "/num/a", "not-a-number", {}).ok to be no
    expect app_zoxide_core.add_visit(db, "/num/a", 1000.5, {}).ok to be no
    expect app_zoxide_core.add_visit(db, "/num/a", -1, {}).ok to be no
    expect app_zoxide_core.add_visit(db, "/num/a", 1000, {increment: 0}).ok to be no
    expect app_zoxide_core.add_visit(db, "/num/a", 1000, {increment: 1.5}).ok to be no
    expect app_zoxide_core.add_visit(db, "/num/a", 1000, {increment: 1000000000001}).ok to be no
    expect app_zoxide_core.zx_normalize_entry({path: "/num/b", rank: 1.5, last_accessed: 1000}) is nothing to be yes
    expect app_zoxide_core.zx_normalize_entry({path: "/num/b", rank: 1, last_accessed: 1.5}) is nothing to be yes
    for each bad_now in ["nan", "inf", "1.5", "-1", "10000000000000000", "1e3", "0x10", "+5", "1_000", " 5", ""]
        expect length(app_zoxide_core.zx_parse_args(["--now", bad_now]).errors) > 0 to be yes
        expect length(app_zoxide_core.zx_parse_args(["--now=" + bad_now]).errors) > 0 to be yes
    end
    for each bad_score in ["0", "1.5", "nan", "1000000000001", "1e3", "0x10", "+5", "2_0"]
        expect length(app_zoxide_core.zx_parse_args(["--score", bad_score]).errors) > 0 to be yes
        expect length(app_zoxide_core.zx_parse_args(["--score=" + bad_score]).errors) > 0 to be yes
    end
    for each bad_pick in ["-1", "1.5", "nan", "100001", "1e3", "0x10", "+1"]
        expect length(app_zoxide_core.zx_parse_args(["--pick", bad_pick]).errors) > 0 to be yes
        expect length(app_zoxide_core.zx_parse_args(["--pick=" + bad_pick]).errors) > 0 to be yes
    end
    expect app_zoxide_core.zx_normalize_entry({path: "/num/e", rank: "1e3", last_accessed: 1000}) is nothing to be yes
    expect app_zoxide_core.zx_normalize_entry({path: "/num/x", rank: "0x10", last_accessed: 1000}) is nothing to be yes
    expect app_zoxide_core.zx_normalize_entry({path: "/num/p", rank: 1, last_accessed: "+5"}) is nothing to be yes
    expect app_zoxide_core.zx_normalize_entry({path: "/num/t", rank: 1, last_accessed: " 5"}) is nothing to be yes
    expect app_zoxide_core.zx_int_value("1e3") is nothing to be yes
    expect app_zoxide_core.zx_int_value("0x10") is nothing to be yes
    expect app_zoxide_core.zx_int_value("+5") is nothing to be yes
    expect app_zoxide_core.zx_int_value("42") to be 42
    set valid to app_zoxide_core.zx_parse_args(["--now", "1000", "--score", "2", "--pick", "0", "query"])
    expect length(valid.errors) to be 0
    set direct to app_zoxide_core.zx_run_cli({command: "query", db: app_zoxide_core.zx_home_dir() + "/.zx_adv_num.db", now: 1.5, errors: [], args: []})
    expect direct.ok to be no
    expect direct.exit_code to be 2
    expect text.contains(direct.message, "invalid --now") to be yes
    set bad_direct to app_zoxide_core.zx_run_cli({command: "query", db: app_zoxide_core.zx_home_dir() + "/.zx_adv_num.db", now: "nan", errors: [], args: []})
    expect bad_direct.ok to be no
    set invalid_index to app_zoxide_core.interactive_select({entries: [{path: "/num/a", rank: 1, last_accessed: 1000}]}, "", nothing, 1000, {pick_index: "bad"})
    expect invalid_index.ok to be no
    expect invalid_index.message to be "invalid selection index"
end
test "locks sanitize tokens use exclusive creation recover stale locks and verify ownership"
    import app_zoxide_core
    expect app_zoxide_core.zx_test_os_provider_default(to_text(path.resolve("tests"))) to be yes
    set path to app_zoxide_core.zx_home_dir() + "/.zx_adv_lock.db"
    set db1 to {format: "app-zoxide-db", version: 1, updated: 1000, entries: [{path: "/lock/a", rank: 1, last_accessed: 1000}]}
    set db2 to {format: "app-zoxide-db", version: 1, updated: 2000, entries: [{path: "/lock/a", rank: 2, last_accessed: 2000}]}
    for each cleanup_path in [path, path + ".bak", path + ".lock"]
        if files.exists(cleanup_path) then
            files.delete(cleanup_path)
        end
    end
    set saved to app_zoxide_core.save_database(db1, path, {merge: no, token: "../../escape/../evil", now: 1000})
    expect saved.ok to be yes
    expect files.exists(path) to be yes
    expect files.exists(path + ".lock") to be no
    expect app_zoxide_core.zx_sanitize_token("../evil") to be ""
    expect app_zoxide_core.zx_sanitize_token("a/b") to be ""
    expect app_zoxide_core.zx_sanitize_token("good-token_1.2") to be "good-token_1.2"
    expect app_zoxide_core.zx_sanitize_token("good-token\n") to be ""
    expect app_zoxide_core.zx_sanitize_token("good-token\r\n") to be ""
    expect app_zoxide_core.zx_sanitize_token("good-token\t") to be ""
    expect app_zoxide_core.zx_sanitize_token("good-token ") to be ""
    expect app_zoxide_core.zx_sanitize_token("good-token" + bytes.text([127])) to be ""
    expect app_zoxide_core.zx_sanitize_token("ok\nbad") to be ""
    expect text.contains(app_zoxide_core.zx_effective_token("../evil"), "..") to be no
    expect text.contains(app_zoxide_core.zx_effective_token("../evil"), "/") to be no
    files.write(path + ".lock", json.stringify({pid: 99999999, token: "stale", created: app_zoxide_core.zx_lock_now_seconds()}))
    set recovered to app_zoxide_core.save_database(db2, path, {merge: yes, token: "fresh-token", now: 2000})
    expect recovered.ok to be yes
    expect files.exists(path + ".lock") to be no
    set live_pid to app_zoxide_core.zx_current_pid()
    files.write(path + ".lock", json.stringify({pid: live_pid, token: "held-token", created: app_zoxide_core.zx_lock_now_seconds()}))
    set blocked to app_zoxide_core.save_database(db2, path, {merge: yes, token: "blocked", now: 3000})
    expect blocked.ok to be no
    expect text.contains(blocked.message, "locked") to be yes
    expect files.exists(path + ".lock") to be yes
    expect text.contains(files.read(path + ".lock"), "held-token") to be yes
    app_zoxide_core.zx_release_lock({ok: yes, path: path + ".lock", token: "wrong-token"})
    expect files.exists(path + ".lock") to be yes
    app_zoxide_core.zx_release_lock({ok: yes, path: path + ".lock", token: "held-token"})
    expect files.exists(path + ".lock") to be no
    for each cleanup_path in [path, path + ".bak", path + ".lock"]
        if files.exists(cleanup_path) then
            files.delete(cleanup_path)
        end
    end
end
test "paths preserve spaces and backslashes and legacy export round trips special text"
    import app_zoxide_core
    expect app_zoxide_core.zx_test_os_provider_default(to_text(path.resolve("tests"))) to be yes
    set bs to bytes.text([92])
    set nl to bytes.text([10])
    set exported to app_zoxide_core.zx_home_dir() + "/.zx_adv_export.txt"
    set target to app_zoxide_core.zx_home_dir() + "/.zx_adv_roundtrip.db"
    set bad_legacy to app_zoxide_core.zx_home_dir() + "/.zx_adv_badlegacy.txt"
    for each cleanup_path in [exported, target, target + ".bak", bad_legacy]
        if files.exists(cleanup_path) then
            files.delete(cleanup_path)
        end
    end
    set odd_path to "/work/space dir" + bs + "tail"
    set empty to app_zoxide_core.zx_empty_db(0)
    set visit to app_zoxide_core.add_visit(empty, odd_path, 1000, {})
    expect visit.ok to be yes
    expect visit.entry.path to be odd_path
    expect app_zoxide_core.add_visit(empty, "relative/path", 1000, {}).ok to be no
    set literal_bs_n to "/literal" + bs + "npath"
    set newline_path to "/line" + nl + "break"
    set cr_path to "/line" + bytes.text([13]) + "break"
    expect app_zoxide_core.zx_normalize_entry({path: newline_path, rank: 1, last_accessed: 1000}) is nothing to be yes
    expect app_zoxide_core.zx_normalize_entry({path: cr_path, rank: 1, last_accessed: 1000}) is nothing to be yes
    expect app_zoxide_core.add_visit(empty, newline_path, 1000, {}).ok to be no
    expect app_zoxide_core.add_visit(empty, cr_path, 1000, {}).ok to be no
    expect text.contains(app_zoxide_core.zx_legacy_escape_path("#hash/path"), bs + "#") to be yes
    set db to {format: "app-zoxide-db", version: 1, updated: 1000, entries: [{path: odd_path, rank: 1, last_accessed: 1000}, {path: "/pipe|path", rank: 2, last_accessed: 1000}, {path: newline_path, rank: 3, last_accessed: 1000}, {path: "/#hash/path", rank: 4, last_accessed: 1000}, {path: "/bs" + bs + "slash", rank: 5, last_accessed: 1000}, {path: literal_bs_n, rank: 6, last_accessed: 1000}]}
    set did_export to app_zoxide_core.export_database(db, exported, {})
    expect did_export.ok to be yes
    set raw to files.read(exported)
    expect text.contains(raw, bs + "|") to be yes
    expect text.contains(raw, "/#hash/path") to be yes
    expect text.contains(raw, bs + bs) to be yes
    expect text.contains(raw, bs + bs + "n") to be yes
    expect length(text.split(raw, nl)) to be 5
    set imported to app_zoxide_core.import_database(exported, {db: target, now: 2000})
    expect imported.ok to be yes
    expect imported.imported to be 5
    set loaded to app_zoxide_core.load_database(target)
    expect loaded.ok to be yes
    expect length(loaded.db.entries) to be 5
    expect app_zoxide_core.zx_find_entry(loaded.db.entries, literal_bs_n) is not nothing to be yes
    expect app_zoxide_core.zx_find_entry(loaded.db.entries, newline_path) is nothing to be yes
    for each original in db.entries
        if original.path is not newline_path then
            set found to app_zoxide_core.zx_find_entry(loaded.db.entries, original.path)
            expect found is not nothing to be yes
            expect found.rank to be original.rank
        end
    end
    files.write(bad_legacy, "/good|1|1000\nbad-line\n")
    set partial to app_zoxide_core.load_database(bad_legacy)
    expect partial.ok to be no
    expect partial.corrupt to be yes
    expect partial.db is nothing to be yes
    files.write(bad_legacy, "/bad" + bs + "q|1|1000\n")
    set bad_escape to app_zoxide_core.load_database(bad_legacy)
    expect bad_escape.ok to be no
    expect bad_escape.corrupt to be yes
    for each cleanup_path in [exported, target, target + ".bak", bad_legacy]
        if files.exists(cleanup_path) then
            files.delete(cleanup_path)
        end
    end
end
test "database and export paths reject symlinks directories and sensitive targets"
    import app_zoxide_core
    expect app_zoxide_core.zx_test_os_provider_default(to_text(path.resolve("tests"))) to be yes
    set empty to app_zoxide_core.zx_empty_db(0)
    set home to app_zoxide_core.zx_home_dir()
    set symlink_path to home + "/.zx_adv_symlink_target"
    set provider to app_zoxide_core.zx_test_os_provider_get()
    set provider.symlinks to [symlink_path]
    expect app_zoxide_core.zx_test_os_provider_set(provider) to be yes
    expect app_zoxide_core.zx_lstat_safe(symlink_path).is_symlink to be yes
    expect app_zoxide_core.save_database(empty, "tests", {merge: no, now: 1000}).ok to be no
    expect app_zoxide_core.save_database(empty, symlink_path, {merge: no, now: 1000}).ok to be no
    expect app_zoxide_core.save_database(empty, "/dev/null", {merge: no, now: 1000}).ok to be no
    expect app_zoxide_core.load_database("tests").ok to be no
    expect app_zoxide_core.load_database(symlink_path).ok to be no
    expect app_zoxide_core.load_database("/dev/null").ok to be no
    expect app_zoxide_core.export_database(empty, "tests", {}).ok to be no
    expect app_zoxide_core.export_database(empty, symlink_path, {}).ok to be no
    expect app_zoxide_core.open_database("tests", {now: 1000}).ok to be no
    expect app_zoxide_core.open_database(symlink_path, {now: 1000}).ok to be no
    expect app_zoxide_core.add_visit(empty, "/work" + bytes.text([0]) + "x", 1000, {}).ok to be no
    expect app_zoxide_core.zx_sensitive_path("/proc/self/stat") to be yes
    expect app_zoxide_core.zx_sensitive_path("/sys/kernel") to be yes
end
test "open database reports migration recovery and doctor rebuild persistence failures"
    import app_zoxide_core
    expect app_zoxide_core.zx_test_os_provider_default(to_text(path.resolve("tests"))) to be yes
    set bs to bytes.text([92])
    set legacy to app_zoxide_core.zx_home_dir() + "/.zx_adv_mig.db"
    set corrupt to app_zoxide_core.zx_home_dir() + "/.zx_adv_rec.db"
    set doctor_db to app_zoxide_core.zx_home_dir() + "/.zx_adv_doc.db"
    for each cleanup_path in [legacy, legacy + ".bak", legacy + ".lock", corrupt, corrupt + ".bak", corrupt + ".lock", doctor_db, doctor_db + ".bak", doctor_db + ".lock"]
        if files.exists(cleanup_path) then
            files.delete(cleanup_path)
        end
    end
    set live_pid to app_zoxide_core.zx_current_pid()
    set live_payload to json.stringify({pid: live_pid, token: "held-token", created: app_zoxide_core.zx_lock_now_seconds()})
    files.write(legacy, "/mig/a|1|1000\n")
    files.write(legacy + ".lock", live_payload)
    set opened to app_zoxide_core.open_database(legacy, {now: 2000})
    expect opened.ok to be no
    expect opened.migrated to be no
    expect text.contains(opened.message, "cannot migrate legacy database") to be yes
    files.delete(legacy + ".lock")
    files.delete(legacy)
    files.write(corrupt, "completely broken")
    files.write(corrupt + ".bak", "/rec/a|1|1000\n")
    files.write(corrupt + ".lock", live_payload)
    set restored to app_zoxide_core.open_database(corrupt, {now: 2000, token: "../bad"})
    expect restored.ok to be no
    expect restored.corrupt to be yes
    expect restored.source to be "backup"
    expect text.contains(restored.message, "cannot restore database backup") to be yes
    expect restored.quarantine is not "" to be yes
    if files.exists(corrupt + ".lock") then
        files.delete(corrupt + ".lock")
    end
    if files.exists(corrupt) then
        files.delete(corrupt)
    end
    if files.exists(corrupt + ".bak") then
        files.delete(corrupt + ".bak")
    end
    if restored.quarantine is not "" then
        if files.exists(restored.quarantine) then
            files.delete(restored.quarantine)
        end
    end
    set saved to app_zoxide_core.save_database(app_zoxide_core.zx_empty_db(0), doctor_db, {merge: no, now: 1000})
    expect saved.ok to be yes
    files.write(doctor_db + ".lock", live_payload)
    set doc to app_zoxide_core.main(["--db", doctor_db, "--now", "2000", "--rebuild", "--json", "doctor"])
    expect doc.ok to be no
    expect doc.exit_code to be 3
    expect text.contains(doc.message, "cannot rebuild database") to be yes
    expect doc.output to be ""
    for each cleanup_path in [doctor_db, doctor_db + ".bak", doctor_db + ".lock"]
        if files.exists(cleanup_path) then
            files.delete(cleanup_path)
        end
    end
end
test "picker state is immutable and handles graphemes malformed keys and line mode"
    import app_zoxide_core
    expect app_zoxide_core.zx_test_os_provider_default(to_text(path.resolve("tests"))) to be yes
    set now to 1000
    set entries to [{path: "/p/alpha", rank: 1, last_accessed: now}, {path: "/p/beta", rank: 3, last_accessed: now}, {path: "/p/cafe", rank: 2, last_accessed: now}]
    set state to app_zoxide_core.zx_picker_new(entries, "", now)
    expect state.filtered[0].path to be "/p/beta"
    set moved to app_zoxide_core.zx_picker_apply(state, "down")
    expect moved.cursor to be 1
    expect state.cursor to be 0
    set typed to app_zoxide_core.zx_picker_apply(state, "p/al")
    expect typed.query to be "p/al"
    expect state.query to be ""
    expect length(state.filtered) to be 3
    set combining to bytes.text([204, 129])
    set grapheme to app_zoxide_core.zx_picker_apply(state, "e" + combining)
    expect grapheme.query to be "e" + combining
    set grapheme to app_zoxide_core.zx_picker_apply(grapheme, "backspace")
    expect grapheme.query to be ""
    set family to bytes.text([240, 159, 145, 168, 226, 128, 141, 240, 159, 145, 169, 226, 128, 141, 240, 159, 145, 167])
    set grapheme to app_zoxide_core.zx_picker_apply(state, family)
    expect length(grapheme.query) > 1 to be yes
    set grapheme to app_zoxide_core.zx_picker_apply(grapheme, "backspace")
    expect grapheme.query to be ""
    set flag to bytes.text([240, 159, 135, 186, 240, 159, 135, 184])
    set grapheme to app_zoxide_core.zx_picker_apply(state, flag)
    set grapheme to app_zoxide_core.zx_picker_apply(grapheme, "backspace")
    expect grapheme.query to be ""
    set malformed to app_zoxide_core.zx_picker_apply(state, 123)
    expect malformed.query to be ""
    expect text.contains(malformed.message, "invalid picker input") to be yes
    set control to app_zoxide_core.zx_picker_apply(state, bytes.text([1]))
    expect control.query to be ""
    expect text.contains(control.message, "control") to be yes
    set long_key to ""
    set i to 0
    while i < 3000
        set long_key to long_key + "a"
        set i to i + 1
    end
    set oversized to app_zoxide_core.zx_picker_apply(state, long_key)
    expect oversized.query to be ""
    expect text.contains(oversized.message, "too long") to be yes
    set raw_escape to app_zoxide_core.zx_picker_apply(state, bytes.text([27]))
    expect raw_escape.cancelled to be yes
    set blank_line to app_zoxide_core.zx_picker_line_step(state, "", no)
    expect blank_line.done to be yes
    expect blank_line.selected to be "/p/beta"
    set eof_step to app_zoxide_core.zx_picker_line_step(state, "", yes)
    expect eof_step.cancelled to be yes
    expect eof_step.done to be no
    set cancel_step to app_zoxide_core.zx_picker_line_step(state, "esc", no)
    expect cancel_step.cancelled to be yes
    set down_step to app_zoxide_core.zx_picker_line_step(state, "down", no)
    expect down_step.cursor to be 1
    set accept_step to app_zoxide_core.zx_picker_line_step(down_step, "", no)
    expect accept_step.done to be yes
    expect accept_step.selected to be "/p/cafe"
    set filter_step to app_zoxide_core.zx_picker_line_step(state, "p/al", no)
    expect filter_step.query to be "p/al"
    expect length(filter_step.filtered) to be 1
    expect filter_step.filtered[0].path to be "/p/alpha"
    set esc_char_step to app_zoxide_core.zx_picker_line_step(state, bytes.text([27]), no)
    expect esc_char_step.cancelled to be yes
end
test "shell hooks validate quote commands and bind absolute databases"
    import app_zoxide_core
    expect app_zoxide_core.zx_test_os_provider_default(to_text(path.resolve("tests"))) to be yes
    set hook to app_zoxide_core.build_shell_hook("bash", {exclusions: ["/tmp/*", "$(touch /tmp/pwn)"]})
    expect hook.ok to be yes
    expect text.contains(hook.script, "--db '") to be yes
    expect text.contains(hook.script, ".zoxide.db'") to be yes
    expect text.contains(hook.script, "'zoxide'") to be yes
    expect text.contains(hook.script, "--exclude '$(touch /tmp/pwn)'") to be yes
    for each bad_command in ["zoxide; rm -rf /", "zoxide $(id)", "zoxide`id`", "zoxide --flag", "zoxide" + bytes.text([10]) + "id", ""]
        expect app_zoxide_core.build_shell_hook("bash", {command: bad_command}).ok to be no
    end
    set explicit to app_zoxide_core.build_shell_hook("fish", {db: app_zoxide_core.zx_home_dir() + "/.zx_adv_hook.db", command: "my-zoxide"})
    expect explicit.ok to be yes
    expect text.contains(explicit.script, "'my-zoxide'") to be yes
    expect text.contains(explicit.script, "--db '") to be yes
    expect text.contains(explicit.script, app_zoxide_core.zx_home_dir() + "/.zx_adv_hook.db'") to be yes
    set fish_quote to app_zoxide_core.zx_shell_quote("it's" + bytes.text([92]) + "x", "fish")
    expect text.contains(fish_quote, "\\'") to be yes
    expect text.contains(fish_quote, bytes.text([92]) + bytes.text([92])) to be yes
    expect app_zoxide_core.build_shell_hook("bash", {db: "/dev/null"}).ok to be no
    set init to app_zoxide_core.main(["--db", app_zoxide_core.zx_home_dir() + "/.zx_adv_hook.db", "--command", "my-zoxide", "init", "zsh"])
    expect init.ok to be yes
    expect text.contains(init.output, "'my-zoxide'") to be yes
    expect text.contains(init.output, "--db '") to be yes
    expect text.contains(init.output, app_zoxide_core.zx_home_dir() + "/.zx_adv_hook.db'") to be yes
    set bad_init to app_zoxide_core.main(["--command", "zoxide;id", "init", "bash"])
    expect bad_init.ok to be no
    expect bad_init.exit_code to be 2
    expect text.contains(bad_init.message, "unsafe") to be yes
    set quote_db to app_zoxide_core.build_shell_hook("bash", {db: app_zoxide_core.zx_home_dir() + "/.zx_adv_hook.db", exclusions: ["/tmp/'quoted'; touch /tmp/pwn"]})
    expect quote_db.ok to be yes
    set sq to bytes.text([39])
    set bs to bytes.text([92])
    expect text.contains(quote_db.script, sq + bs + sq + sq) to be yes
    expect text.contains(quote_db.script, "touch /tmp/pwn") to be yes
    set ctrl_hook to app_zoxide_core.build_shell_hook("bash", {exclusions: ["/tmp/ok" + bytes.text([27])]})
    expect ctrl_hook.ok to be yes
    expect text.contains(ctrl_hook.script, bytes.text([27])) to be no
end
test "exclusions are bounded and reject unsafe regex and symlink files"
    import app_zoxide_core
    expect app_zoxide_core.zx_test_os_provider_default(to_text(path.resolve("tests"))) to be yes
    set many_file to app_zoxide_core.zx_home_dir() + "/.zx_adv_many_excludes.txt"
    if files.exists(many_file) then
        files.delete(many_file)
    end
    expect app_zoxide_core.zx_regex_pattern_safe("(a+)+$") to be no
    expect app_zoxide_core.zx_regex_pattern_safe("a++") to be no
    expect app_zoxide_core.zx_regex_pattern_safe("(a){1,2}") to be yes
    expect app_zoxide_core.zx_regex_pattern_safe("^/work$") to be yes
    expect app_zoxide_core.is_excluded("/work/safe", ["(a+)+$"]) to be no
    expect app_zoxide_core.is_excluded("/work/safe", ["^/work"]) to be yes
    set symlink_path to app_zoxide_core.zx_home_dir() + "/.zx_adv_exclude_symlink"
    set provider to app_zoxide_core.zx_test_os_provider_get()
    set provider.symlinks to [symlink_path]
    expect app_zoxide_core.zx_test_os_provider_set(provider) to be yes
    set symlink_result to app_zoxide_core.zx_load_exclusions({exclude_files: [symlink_path]})
    expect length(symlink_result.errors) > 0 to be yes
    set directory_result to app_zoxide_core.zx_load_exclusions({exclude_files: ["tests"]})
    expect length(directory_result.errors) > 0 to be yes
    set long_pattern to ""
    set i to 0
    while i < 4100
        set long_pattern to long_pattern + "a"
        set i to i + 1
    end
    set long_result to app_zoxide_core.zx_load_exclusions({exclusions: [long_pattern]})
    expect length(long_result.errors) > 0 to be yes
    set many_content to ""
    set i to 0
    while i < 10001
        set many_content to many_content + "pattern" + to_text(i) + "\n"
        set i to i + 1
    end
    files.write(many_file, many_content)
    set many_result to app_zoxide_core.zx_load_exclusions({exclude_files: [many_file]})
    expect length(many_result.errors) > 0 to be yes
    files.delete(many_file)
    expect text.starts_with(app_zoxide_core.zx_default_db_path(), "/") to be yes
    expect app_zoxide_core.zx_default_db_path() is not ".zoxide.db" to be yes
    expect text.starts_with(app_zoxide_core.zx_parse_args([]).db, "/") to be yes
end
test "database authentication is keyed strict and rejects unchecksummed payloads"
    import app_zoxide_core
    expect app_zoxide_core.zx_test_os_provider_default(to_text(path.resolve("tests"))) to be yes
    set now to 1000
    set key1 to app_zoxide_core.zx_integrity_key()
    set key2 to app_zoxide_core.zx_integrity_key()
    expect app_zoxide_core.zx_byte_length(key1) >= 32 to be yes
    expect key1 is key2 to be yes
    set key_path to app_zoxide_core.zx_integrity_key_path()
    expect text.starts_with(key_path, "/") to be yes
    set key_stat to app_zoxide_core.zx_lstat_safe(key_path)
    expect key_stat is not nothing to be yes
    expect key_stat.kind to be "file"
    expect key_stat.is_symlink to be no
    expect app_zoxide_core.zx_private_state_path_trusted(key_path) to be yes
    expect app_zoxide_core.zx_private_state_path_trusted("/tmp/.zoxide.key") to be no
    expect app_zoxide_core.zx_private_state_path_trusted("/dev/shm/.zoxide.key") to be no
    set symlink_path to app_zoxide_core.zx_home_dir() + "/.zx_auth_symlink"
    set provider to app_zoxide_core.zx_test_os_provider_get()
    set provider.symlinks to [symlink_path]
    expect app_zoxide_core.zx_test_os_provider_set(provider) to be yes
    set symlink_stat to app_zoxide_core.zx_lstat_safe(symlink_path)
    expect symlink_stat.is_symlink to be yes
    expect app_zoxide_core.zx_stat_private_ok(symlink_stat, yes) to be no
    expect app_zoxide_core.zx_stat_private_ok(app_zoxide_core.zx_lstat_safe("tests"), yes) to be no
    expect app_zoxide_core.zx_stat_private_ok({kind: "file", is_symlink: no, mode: 420}, yes) to be no
    set my_uid to app_zoxide_core.zx_int_value(app_zoxide_core.zx_current_uid())
    expect app_zoxide_core.zx_stat_private_ok({kind: "file", is_symlink: no}, yes) to be no
    expect app_zoxide_core.zx_stat_private_ok({kind: "file", is_symlink: no, mode: 384}, yes) to be no
    expect app_zoxide_core.zx_stat_private_ok({kind: "file", is_symlink: no, mode: 384, uid: my_uid}, yes) to be yes
    expect app_zoxide_core.zx_stat_private_ok({kind: "file", is_symlink: no, mode: 384, uid: 999999}, yes) to be no
    expect app_zoxide_core.zx_stat_private_ok({kind: "file", is_symlink: no, uid: 999999}, yes) to be no
    expect app_zoxide_core.zx_creation_permissions_ok() to be yes
    expect app_zoxide_core.zx_umask_blocks_group_other_write("002") to be no
    expect app_zoxide_core.zx_umask_blocks_group_other_write("022") to be yes
    expect app_zoxide_core.zx_umask_blocks_group_other_write("077") to be yes
    expect app_zoxide_core.zx_umask_blocks_group_other_write("nonsense") to be no
    set db to {format: "app-zoxide-db", version: 1, updated: now, entries: [{path: "/auth/a", rank: 2, last_accessed: now}]}
    set rendered to app_zoxide_core.format_database(db)
    set marker to text.index_of(rendered, "\n")
    set header to text.slice(rendered, 0, marker)
    set body to text.slice(rendered, marker + 1, length(rendered) - marker - 1)
    expect app_zoxide_core.parse_database(rendered, now).ok to be yes
    expect text.contains(header, hash.sha256(body)) to be no
    set unkeyed to "app-zoxide-db 1 " + hash.sha256(body) + "\n" + body
    set forged to app_zoxide_core.parse_database(unkeyed, now)
    expect forged.ok to be no
    expect forged.corrupt to be yes
    set wrong_version to "app-zoxide-db 2 " + text.slice(header, length("app-zoxide-db 1 "), length(header) - length("app-zoxide-db 1 ")) + "\n" + body
    set version_result to app_zoxide_core.parse_database(wrong_version, now)
    expect version_result.ok to be no
    expect text.contains(version_result.message, "unsupported database version") to be yes
    set stripped to app_zoxide_core.parse_database(body, now)
    expect stripped.ok to be no
    expect stripped.corrupt to be yes
    expect text.contains(stripped.message, "unchecksummed JSON") to be yes
    set array_json to app_zoxide_core.parse_database("[{\"path\":\"/auth/a\",\"rank\":1,\"last_accessed\":1}]", now)
    expect array_json.ok to be no
    expect array_json.corrupt to be yes
    set tampered_body to text.replace(body, "/auth/a", "/auth/b")
    set tampered to "app-zoxide-db 1 " + text.slice(header, length("app-zoxide-db 1 "), 64) + "\n" + tampered_body
    expect app_zoxide_core.parse_database(tampered, now).ok to be no
    set legacy to app_zoxide_core.parse_database("/auth/legacy|3|900\n", now)
    expect legacy.ok to be yes
    expect legacy.legacy to be yes
    if files.exists(key_path) then
        files.delete(key_path)
    end
end
test "terminal control input is rejected and all output is sanitized"
    import app_zoxide_core
    expect app_zoxide_core.zx_test_os_provider_default(to_text(path.resolve("tests"))) to be yes
    set now to 1000
    set esc to bytes.text([27])
    set c1 to bytes.text([194, 133])
    set db to {format: "app-zoxide-db", version: 1, updated: now, entries: [{path: "/safe/place", rank: 1, last_accessed: now}]}
    expect app_zoxide_core.add_visit(db, "/bad" + esc + "[31m", now, {}).ok to be no
    expect app_zoxide_core.add_visit(db, "/bad" + c1, now, {}).ok to be no
    expect app_zoxide_core.zx_normalize_entry({path: "/bad" + esc, rank: 1, last_accessed: now}) is nothing to be yes
    expect app_zoxide_core.zx_normalize_entry({path: "/bad" + c1, rank: 1, last_accessed: now}) is nothing to be yes
    expect app_zoxide_core.zx_text_has_control("ok" + c1) to be yes
    expect app_zoxide_core.zx_contains_control_char("ok" + c1) to be yes
    set bad_legacy to app_zoxide_core.parse_database("/bad" + esc + "x|1|1000\n", now)
    expect bad_legacy.ok to be no
    expect bad_legacy.corrupt to be yes
    set sanitized to app_zoxide_core.zx_sanitize_output("a" + esc + "[31m" + c1 + "\nb\tc")
    expect text.contains(sanitized, esc) to be no
    expect text.contains(sanitized, c1) to be no
    expect text.contains(sanitized, "\\e[31m") to be yes
    expect text.contains(sanitized, "a") to be yes
    set msg to app_zoxide_core.zx_sanitize_message("m" + esc + c1 + "\n")
    expect text.contains(msg, esc) to be no
    expect text.contains(msg, c1) to be no
    set no_esc_matches to app_zoxide_core.query_entries(db, "/safe" + esc, now, {})
    set no_c1_matches to app_zoxide_core.query_entries(db, "/safe" + c1, now, {})
    expect length(no_esc_matches) to be 0
    expect length(no_c1_matches) to be 0
    set state to app_zoxide_core.zx_picker_new(db.entries, "", now)
    set c1_key to app_zoxide_core.zx_picker_apply(state, c1)
    expect c1_key.query to be ""
    expect text.contains(c1_key.message, "control") to be yes
    set line_c1 to app_zoxide_core.zx_picker_line_step(state, "x" + c1, no)
    expect line_c1.query to be ""
    expect text.contains(line_c1.message, "control") to be yes
    set cli_db to app_zoxide_core.zx_home_dir() + "/.zx_adv_sanitize.db"
    if files.exists(cli_db) then
        files.delete(cli_db)
    end
    if files.exists(cli_db + ".bak") then
        files.delete(cli_db + ".bak")
    end
    set added to app_zoxide_core.main(["--db", cli_db, "--now", "1000", "add", "/safe/place"])
    expect added.ok to be yes
    set no_match to app_zoxide_core.main(["--db", cli_db, "--now", "1000", "query", "missing" + esc])
    expect no_match.ok to be no
    expect text.contains(no_match.message, esc) to be no
    expect text.contains(no_match.output, esc) to be no
    if files.exists(cli_db) then
        files.delete(cli_db)
    end
    if files.exists(cli_db + ".bak") then
        files.delete(cli_db + ".bak")
    end
end
test "picker case semantics query input and malformed states"
    import app_zoxide_core
    expect app_zoxide_core.zx_test_os_provider_default(to_text(path.resolve("tests"))) to be yes
    set now to 1000
    set entries to [{path: "/p/jay", rank: 3, last_accessed: now}, {path: "/p/kite", rank: 2, last_accessed: now}, {path: "/p/go", rank: 1, last_accessed: now}]
    set state to app_zoxide_core.zx_picker_new(entries, "", now)
    expect state.filtered[0].path to be "/p/jay"
    set moved to app_zoxide_core.zx_picker_apply(state, "j")
    expect moved.cursor to be 1
    set moved to app_zoxide_core.zx_picker_apply(moved, "k")
    expect moved.cursor to be 0
    set moved to app_zoxide_core.zx_picker_apply(moved, "j")
    set moved to app_zoxide_core.zx_picker_apply(moved, "g")
    expect moved.cursor to be 0
    set upper_j to app_zoxide_core.zx_picker_apply(state, "J")
    expect upper_j.query to be "J"
    expect upper_j.cursor to be 0
    set upper_k to app_zoxide_core.zx_picker_apply(state, "K")
    expect upper_k.query to be "K"
    set upper_g to app_zoxide_core.zx_picker_apply(state, "G")
    expect upper_g.query to be "G"
    set q_typed to app_zoxide_core.zx_picker_apply(state, "q")
    expect q_typed.query to be "q"
    expect q_typed.cancelled to be no
    set named_cancel to app_zoxide_core.zx_picker_apply(state, "Ctrl-C")
    expect named_cancel.cancelled to be yes
    set upper_cancel to app_zoxide_core.zx_picker_apply(state, "ESC")
    expect upper_cancel.cancelled to be yes
    set q_line to app_zoxide_core.zx_picker_line_step(state, "q", no)
    expect q_line.query to be "q"
    expect q_line.cancelled to be no
    set long_query to ""
    set i to 0
    while i < 2048
        set long_query to long_query + "a"
        set i to i + 1
    end
    set full_state to app_zoxide_core.zx_picker_apply(state, long_query)
    expect app_zoxide_core.zx_byte_length(full_state.query) to be 2048
    set overflow to app_zoxide_core.zx_picker_apply(full_state, "b")
    expect text.contains(overflow.message, "too long") to be yes
    expect app_zoxide_core.zx_byte_length(overflow.query) to be 2048
    set overflow_line to app_zoxide_core.zx_picker_line_step(full_state, "b", no)
    expect text.contains(overflow_line.message, "too long") to be yes
    set bad_init to app_zoxide_core.zx_picker_new(entries, "a" + bytes.text([27]), now)
    expect bad_init.query to be ""
    expect text.contains(bad_init.message, "control") to be yes
    set long_init to app_zoxide_core.zx_picker_new(entries, long_query + "z", now)
    expect long_init.query to be ""
    expect text.contains(long_init.message, "too long") to be yes
    set malformed to app_zoxide_core.zx_picker_new([nothing, 5, {path: 7}, {path: "/p/ok", rank: 1, last_accessed: now}], "", now)
    expect length(malformed.entries) to be 1
    expect malformed.entries[0].path to be "/p/ok"
    set bad_state to app_zoxide_core.zx_picker_apply({entries: "bad", filtered: "bad", query: "x" + bytes.text([27]), cursor: 99}, "a")
    expect bad_state.query is not nothing to be yes
    set many_keys to []
    set i to 0
    while i < 10001
        set many_keys to push(many_keys, "enter")
        set i to i + 1
    end
    set key_limited to app_zoxide_core.zx_picker_apply_keys(state, many_keys)
    expect text.contains(key_limited.message, "too many picker keys") to be yes
end
test "byte limits malformed database shapes and bounded regex and export"
    import app_zoxide_core
    expect app_zoxide_core.zx_test_os_provider_default(to_text(path.resolve("tests"))) to be yes
    set now to 1000
    set mb to bytes.text([195, 169])
    set multibyte to mb
    while length(multibyte) < 2100
        set multibyte to multibyte + multibyte
    end
    set multibyte to text.slice(multibyte, 0, 2100)
    expect length(multibyte) < 4096 to be yes
    expect app_zoxide_core.zx_byte_length(multibyte) > 4096 to be yes
    set long_path to "/" + multibyte
    expect app_zoxide_core.zx_normalize_path(long_path, {}) to be ""
    set empty to app_zoxide_core.zx_empty_db(now)
    expect app_zoxide_core.add_visit(empty, long_path, now, {}).ok to be no
    set long_ex to app_zoxide_core.zx_load_exclusions({exclusions: [multibyte]})
    expect length(long_ex.errors) > 0 to be yes
    set huge_query to ""
    set i to 0
    while i < 5000
        set huge_query to huge_query + "a"
        set i to i + 1
    end
    set db to {format: "app-zoxide-db", version: 1, updated: now, entries: [{path: "/work/a", rank: 1, last_accessed: now}]}
    set no_huge to app_zoxide_core.query_entries(db, huge_query, now, {})
    set no_multibyte to app_zoxide_core.query_entries(db, multibyte, now, {})
    expect length(no_huge) to be 0
    expect length(no_multibyte) to be 0
    set ob to "{"
    set cb to "}"
    set exact17 to "a" + ob + "17" + cb
    set range17 to "a" + ob + "1,17" + cb
    set too_many to "a" + ob + "1,2" + cb + "b" + ob + "3,4" + cb + "c" + ob + "5,6" + cb
    set safe_range to "a" + ob + "1,2" + cb + "b+"
    expect app_zoxide_core.zx_regex_pattern_safe(exact17) to be no
    expect app_zoxide_core.zx_regex_pattern_safe(range17) to be no
    expect app_zoxide_core.zx_regex_pattern_safe(too_many) to be no
    expect app_zoxide_core.zx_regex_pattern_safe("a+b+") to be yes
    expect app_zoxide_core.zx_regex_pattern_safe(safe_range) to be yes
    expect app_zoxide_core.zx_regex_pattern_safe("(a|aa)+$") to be no
    expect app_zoxide_core.is_excluded("/work/aaaa", ["a+*"]) to be no
    expect app_zoxide_core.is_excluded("/work/aaaa", ["a+"]) to be yes
    expect app_zoxide_core.is_excluded("/work/xyz", ["^/work"]) to be yes
    expect app_zoxide_core.zx_glob_match("/a/b/c", "/a/*/c") to be yes
    expect app_zoxide_core.zx_glob_match("/a" + multibyte, "/a*") to be no
    set no_db to app_zoxide_core.query_entries(nothing, "x", now, {})
    set no_entries to app_zoxide_core.query_entries({entries: "bad"}, "x", now, {})
    expect length(no_db) to be 0
    expect length(no_entries) to be 0
    set mixed to {entries: [nothing, 4, {path: 7}, {path: "/ok", rank: 1, last_accessed: now}, {path: "/bad", rank: "no"}, {path: "/neg", rank: -5, last_accessed: -10}]}
    set mixed_matches to app_zoxide_core.query_entries(mixed, "", now, {})
    expect length(mixed_matches) to be 2
    expect app_zoxide_core.add_visit({entries: "notalist"}, "/shape/a", now, {}).ok to be yes
    set norm_mixed to app_zoxide_core.zx_normalize_db({entries: [nothing, {path: "/x", rank: 1, last_accessed: 1}]}, now)
    expect length(norm_mixed.entries) to be 1
    expect app_zoxide_core.zx_frecency(nothing, now) to be 0
    expect app_zoxide_core.zx_before_entry(nothing, "bad", now) to be no
    set sel_bad to app_zoxide_core.interactive_select({entries: [nothing, {path: "/p/ok", rank: 1, last_accessed: now}]}, "", ["enter"], now, {})
    expect sel_bad.ok to be yes
    expect sel_bad.selected to be "/p/ok"
    set base to "a"
    while length(base) < 4096
        set base to base + base
    end
    set big_path to "/" + text.slice(base, 0, 4094)
    set export_path to app_zoxide_core.zx_home_dir() + "/.zx_adv_huge_export.txt"
    if files.exists(export_path) then
        files.delete(export_path)
    end
    set too_big to app_zoxide_core.export_database({entries: [{path: big_path, rank: 1, last_accessed: now}]}, export_path, {max_bytes: 128})
    expect too_big.ok to be no
    expect text.contains(too_big.message, "too large") to be yes
    expect files.exists(export_path) to be no
    set clamped_export to app_zoxide_core.export_database({entries: [{path: "/ok", rank: 1, last_accessed: now}]}, export_path, {max_bytes: 999999999})
    expect clamped_export.ok to be yes
    if files.exists(export_path) then
        files.delete(export_path)
    end
    set long_line to "/legacy/" + base + base + base + base + base + "|1|1000\n"
    set legacy_cap to app_zoxide_core.parse_database(long_line, now)
    expect legacy_cap.ok to be no
    expect legacy_cap.corrupt to be yes
end

test "integrity path policy enforces private modes owner uid and trusted parent"
    import app_zoxide_core
    expect app_zoxide_core.zx_test_os_provider_default(to_text(path.resolve("tests"))) to be yes
    set my_uid to app_zoxide_core.zx_int_value(app_zoxide_core.zx_current_uid())
    expect app_zoxide_core.zx_stat_private_ok({kind: "file", is_symlink: no}, yes) to be no
    expect app_zoxide_core.zx_stat_private_ok({kind: "file", is_symlink: no, mode: 384}, yes) to be no
    expect app_zoxide_core.zx_stat_private_ok({kind: "file", is_symlink: no, mode: 384, uid: my_uid}, yes) to be yes
    expect app_zoxide_core.zx_stat_private_ok({kind: "file", is_symlink: no, mode: 420, uid: my_uid}, yes) to be no
    expect app_zoxide_core.zx_stat_private_ok({kind: "file", is_symlink: no, mode: 416, uid: my_uid}, yes) to be no
    expect app_zoxide_core.zx_stat_private_ok({kind: "file", is_symlink: no, mode: 384, uid: 999999}, yes) to be no
    expect app_zoxide_core.zx_directory_trusted_nonwritable({kind: "directory", is_symlink: no}, yes) to be no
    expect app_zoxide_core.zx_directory_trusted_nonwritable({kind: "directory", is_symlink: no, mode: 493}, yes) to be no
    expect app_zoxide_core.zx_directory_trusted_nonwritable({kind: "directory", is_symlink: no, mode: 493, uid: my_uid}, yes) to be yes
    expect app_zoxide_core.zx_directory_trusted_nonwritable({kind: "directory", is_symlink: no, mode: 511, uid: my_uid}, yes) to be no
    expect app_zoxide_core.zx_directory_trusted_nonwritable({kind: "directory", is_symlink: no, mode: 509, uid: my_uid}, yes) to be no
    expect app_zoxide_core.zx_directory_trusted_nonwritable({kind: "directory", is_symlink: no, mode: 493, uid: 999999}, yes) to be no
    expect app_zoxide_core.zx_parent_path_trusted("/.zoxide.key") to be no
    expect app_zoxide_core.zx_parent_path_trusted("/etc/zoxide.key") to be no
    expect app_zoxide_core.zx_stat_private_for_path(app_zoxide_core.zx_integrity_key_path(), {kind: "file", is_symlink: no}) to be no
    expect app_zoxide_core.zx_private_state_path_trusted(app_zoxide_core.zx_integrity_key_path()) to be yes
end

test "unicode format bidi and line separator controls are rejected and sanitized"
    import app_zoxide_core
    expect app_zoxide_core.zx_test_os_provider_default(to_text(path.resolve("tests"))) to be yes
    set now to 1000
    set rlo to bytes.text([226, 128, 174])
    set lri to bytes.text([226, 129, 166])
    set ls to bytes.text([226, 128, 168])
    set zwsp to bytes.text([226, 128, 139])
    set bidi to bytes.text([226, 128, 174])
    expect app_zoxide_core.zx_cp_is_control(8238) to be yes
    expect app_zoxide_core.zx_cp_is_control(8294) to be yes
    expect app_zoxide_core.zx_cp_is_control(8232) to be yes
    expect app_zoxide_core.zx_cp_is_control(8203) to be yes
    expect app_zoxide_core.zx_text_has_path_control("/safe" + rlo) to be yes
    expect app_zoxide_core.zx_text_has_control("/safe" + lri) to be yes
    expect app_zoxide_core.zx_normalize_entry({path: "/safe" + rlo, rank: 1, last_accessed: now}) is nothing to be yes
    expect app_zoxide_core.zx_normalize_entry({path: "/safe" + lri, rank: 1, last_accessed: now}) is nothing to be yes
    expect app_zoxide_core.add_visit(app_zoxide_core.zx_empty_db(now), "/safe" + ls, now, {}).ok to be no
    expect app_zoxide_core.add_visit(app_zoxide_core.zx_empty_db(now), "/safe" + zwsp, now, {}).ok to be no
    set db to {entries: [{path: "/safe" + bidi, rank: 1, last_accessed: now}, {path: "/ok/path", rank: 1, last_accessed: now}]}
    expect length(app_zoxide_core.query_entries(db, "", now, {})) to be 1
    set sanitized to app_zoxide_core.zx_sanitize_output("a" + rlo + "b" + lri + "c" + ls + "d")
    expect text.contains(sanitized, rlo) to be no
    expect text.contains(sanitized, lri) to be no
    expect text.contains(sanitized, ls) to be no
    expect text.contains(sanitized, "?") to be yes
    set picker to app_zoxide_core.zx_picker_new(db.entries, "/ok" + rlo, now)
    expect picker.query to be ""
    expect text.contains(picker.message, "control") to be yes
    set picker_ok to app_zoxide_core.zx_picker_new(db.entries, "/ok", now)
    set key_bidi to app_zoxide_core.zx_picker_apply(picker_ok, rlo)
    expect key_bidi.query to be "/ok"
    expect text.contains(key_bidi.message, "control") to be yes
end

test "exclusion budgets and grouped regexes are bounded and fail closed"
    import app_zoxide_core
    expect app_zoxide_core.zx_test_os_provider_default(to_text(path.resolve("tests"))) to be yes
    set now to 1000
    expect app_zoxide_core.zx_regex_match_safe("/var/foo", "^(/tmp|/var)/") to be yes
    expect app_zoxide_core.zx_regex_match_safe("/home/foo", "^(/tmp|/var)/") to be no
    expect app_zoxide_core.is_excluded("/var/foo", ["^(/tmp|/var)/"]) to be yes
    expect app_zoxide_core.is_excluded("/tmp/foo", ["^(/tmp|/var)/"]) to be yes
    expect app_zoxide_core.is_excluded("/home/foo", ["^(/tmp|/var)/"]) to be no
    expect app_zoxide_core.is_excluded("/aaaa", ["(a){1,2}$"]) to be yes
    expect app_zoxide_core.is_excluded("/safe", ["(a+)+$"]) to be no
    set patterns to []
    set i to 0
    while i < 100
        set patterns to push(patterns, "/nomatch" + to_text(i) + "/*")
        set i to i + 1
    end
    set entries to []
    set i to 0
    while i < 220
        set entries to push(entries, {path: "/work/item" + to_text(i), rank: 1, last_accessed: now})
        set i to i + 1
    end
    set db to {entries: entries}
    set bounded to app_zoxide_core.query_entries(db, "", now, {exclusions: patterns})
    expect length(bounded) to be 0
    set small_db to {entries: [{path: "/work/one", rank: 1, last_accessed: now}, {path: "/work/two", rank: 1, last_accessed: now}]}
    set small_patterns to ["/nomatch/*", "/also-nomatch/*"]
    expect length(app_zoxide_core.query_entries(small_db, "", now, {exclusions: small_patterns})) to be 2
    set long_path to "/"
    set i to 0
    while i < 2500
        set long_path to long_path + "a"
        set i to i + 1
    end
    set long_entries to []
    set i to 0
    while i < 80
        set long_entries to push(long_entries, {path: long_path, rank: 1, last_accessed: now})
        set i to i + 1
    end
    set step_bounded to app_zoxide_core.query_entries({entries: long_entries}, "", now, {exclusions: ["a*z"]})
    expect length(step_bounded) to be 0
    set capped_patterns to []
    set i to 0
    while i < 2050
        set capped_patterns to push(capped_patterns, "/nomatch-pattern")
        set i to i + 1
    end
    expect length(app_zoxide_core.query_entries(small_db, "", now, {exclusions: capped_patterns})) to be 0
end

test "legacy newline and CR paths cannot inject extra CLI output records"
    import app_zoxide_core
    expect app_zoxide_core.zx_test_os_provider_default(to_text(path.resolve("tests"))) to be yes
    set bs to bytes.text([92])
    set nl to bytes.text([10])
    set cr to bytes.text([13])
    set legacy_file to app_zoxide_core.zx_home_dir() + "/.zx_adv_inject_legacy.txt"
    set db_path to app_zoxide_core.zx_home_dir() + "/.zx_adv_inject.db"
    for each cleanup_path in [legacy_file, db_path, db_path + ".bak"]
        if files.exists(cleanup_path) then
            files.delete(cleanup_path)
        end
    end
    // Real raw LF and CR line breaks are rejected, and escaped legacy
    // newline/CR sequences must not re-introduce raw controls into stored paths.
    for each injected_line in ["/safe" + nl + "injected|1|1000" + nl + "/other|2|1000" + nl, "/safe" + cr + "injected|1|1000" + nl + "/other|2|1000" + nl, "/safe" + bs + "ninjected|1|1000" + nl + "/other|2|1000" + nl, "/safe" + bs + "rinjected|1|1000" + nl + "/other|2|1000" + nl]
        files.write(legacy_file, injected_line)
        set imported to app_zoxide_core.import_database(legacy_file, {db: db_path, now: 2000})
        expect imported.ok to be no
        if files.exists(db_path) then
            set listed_bad to app_zoxide_core.main(["--db", db_path, "--now", "3000", "list"])
            expect text.contains(listed_bad.output, "injected") to be no
        end
    end
    // Literal backslash-n remains distinguishable from a real newline.
    files.write(legacy_file, "/safe" + bs + bs + "ninjected|1|1000" + nl + "/other|2|1000" + nl)
    set imported_literal to app_zoxide_core.import_database(legacy_file, {db: db_path, now: 2000})
    expect imported_literal.ok to be yes
    expect imported_literal.imported to be 2
    set listed to app_zoxide_core.main(["--db", db_path, "--now", "3000", "list"])
    expect listed.ok to be yes
    expect length(text.split(listed.output, nl)) to be 2
    expect text.contains(listed.output, "safe" + bs + "ninjected") to be yes
    set queried to app_zoxide_core.main(["--db", db_path, "--now", "3000", "query", "safe"])
    expect queried.ok to be yes
    expect length(text.split(queried.output, nl)) to be 1
    expect queried.output to be "/safe" + bs + "ninjected"
    set direct to app_zoxide_core.zx_sanitize_output("one" + nl + "two")
    expect length(text.split(direct, nl)) to be 1
    expect text.contains(direct, bs + "n") to be yes
    for each cleanup_path in [legacy_file, db_path, db_path + ".bak"]
        if files.exists(cleanup_path) then
            files.delete(cleanup_path)
        end
    end
end

test "HMAC key validation handles long keys malformed key files and safe digest paths"
    import app_zoxide_core
    expect app_zoxide_core.zx_test_os_provider_default(to_text(path.resolve("tests"))) to be yes
    set a31 to ""
    set a32 to ""
    set a65 to ""
    set a1024 to ""
    set i to 0
    while i < 1024
        set a1024 to a1024 + "a"
        if i < 31 then
            set a31 to a31 + "a"
        end
        if i < 32 then
            set a32 to a32 + "a"
        end
        if i < 65 then
            set a65 to a65 + "a"
        end
        set i to i + 1
    end
    set a1025 to a1024 + "a"
    set utf8_unit to bytes.text([195, 169])
    set utf8_20 to ""
    set i to 0
    while i < 20
        set utf8_20 to utf8_20 + utf8_unit
        set i to i + 1
    end
    expect app_zoxide_core.zx_integrity_key_valid("a") to be no
    expect app_zoxide_core.zx_integrity_key_valid(a31) to be no
    expect app_zoxide_core.zx_integrity_key_valid(a32) to be yes
    expect app_zoxide_core.zx_integrity_key_valid(a65) to be yes
    expect app_zoxide_core.zx_integrity_key_valid(a1024) to be yes
    expect app_zoxide_core.zx_integrity_key_valid(a1025) to be no
    expect app_zoxide_core.zx_integrity_key_valid(a32 + "\n" + "b") to be no
    expect app_zoxide_core.zx_integrity_key_valid(a32 + " ") to be no
    expect app_zoxide_core.zx_integrity_key_valid(a31 + "!") to be no
    expect app_zoxide_core.zx_integrity_key_valid(utf8_20) to be no
    // RFC 4231 HMAC-SHA-256 test vectors (cases 1, 2, 4, 6, 7).
    set rfc1_key to []
    set i to 0
    while i < 20
        set rfc1_key to push(rfc1_key, 11)
        set i to i + 1
    end
    expect app_zoxide_core.zx_hmac_sha256_bytes(rfc1_key, bytes.from_text("Hi There")) to be "b0344c61d8db38535ca8afceaf0bf12b881dc200c9833da726e9376c2e32cff7"
    expect app_zoxide_core.zx_hmac_sha256(bytes.text(rfc1_key), "Hi There") to be "b0344c61d8db38535ca8afceaf0bf12b881dc200c9833da726e9376c2e32cff7"
    expect app_zoxide_core.zx_hmac_sha256("Jefe", "what do ya want for nothing?") to be "5bdcc146bf60754e6a042426089575c75a003f089d2739839dec58b964ec3843"
    set rfc4_key to []
    set i to 1
    while i <= 25
        set rfc4_key to push(rfc4_key, i)
        set i to i + 1
    end
    set rfc4_msg to []
    set i to 0
    while i < 50
        set rfc4_msg to push(rfc4_msg, 205)
        set i to i + 1
    end
    expect app_zoxide_core.zx_hmac_sha256_bytes(rfc4_key, rfc4_msg) to be "82558a389a443c0ea4cc819899f2083a85f0faa3e578f8077a2e3ff46729665b"
    set rfc6_key to []
    set i to 0
    while i < 131
        set rfc6_key to push(rfc6_key, 170)
        set i to i + 1
    end
    expect app_zoxide_core.zx_hmac_sha256_bytes(rfc6_key, bytes.from_text("Test Using Larger Than Block-Size Key - Hash Key First")) to be "60e431591ee0b67f0d8a26aacbf5b77f8e0bc6213728c5140546040f0ee37f54"
    expect app_zoxide_core.zx_hmac_sha256_bytes(rfc6_key, bytes.from_text("This is a test using a larger than block-size key and a larger than block-size data. The key needs to be hashed before being used by the HMAC algorithm.")) to be "9b09ffa71b942fcb27635fbcd5b0e944bfdc63644f0713938a7f51535c3a35e2"
    for each key_len in [32, 64, 65, 128, 1024]
        set material to ""
        set i to 0
        while i < key_len
            set material to material + "a"
            set i to i + 1
        end
        set digest to app_zoxide_core.zx_hmac_sha256(material, "message")
        expect length(digest) to be 64
        set j to 0
        while j < 64
            expect text.index_of("0123456789abcdef", app_zoxide_core.zx_char_at(digest, j)) is not nothing to be yes
            set j to j + 1
        end
    end
    // Isolate key-file mutation tests from the live default key path.
    set key_path to app_zoxide_core.zx_home_dir() + "/.zx_adv_key_iso"
    if files.exists(key_path) then
        files.delete(key_path)
    end
    set key_65 to ""
    set i to 0
    while i < 65
        set key_65 to key_65 + "c"
        set i to i + 1
    end
    set key_128 to ""
    set key_1024 to ""
    set i to 0
    while i < 1024
        if i < 128 then
            set key_128 to key_128 + "d"
        end
        set key_1024 to key_1024 + "e"
        set i to i + 1
    end
    for each valid_key in [key_65, key_128, key_1024]
        files.write(key_path, valid_key + "\n")
        expect app_zoxide_core.zx_integrity_key_at(key_path) to be valid_key
    end
    set k32 to ""
    set i to 0
    while i < 32
        set k32 to k32 + "k"
        set i to i + 1
    end
    set k1025 to ""
    set i to 0
    while i < 1025
        set k1025 to k1025 + "k"
        set i to i + 1
    end
    for each malformed_key in ["short", k32 + "\n" + "bad" + "\n", k32 + " ", utf8_20, k1025]
        files.write(key_path, malformed_key + "\n")
        expect app_zoxide_core.zx_integrity_key_at(key_path) to be ""
    end
    // A zero-byte crash-interrupted key file is recoverable rather than bricking state.
    files.write(key_path, "")
    set recovered_key to app_zoxide_core.zx_integrity_key_at(key_path)
    expect app_zoxide_core.zx_integrity_key_valid(recovered_key) to be yes
    expect app_zoxide_core.zx_integrity_key_at(key_path) to be recovered_key
    // Missing key creation is atomic and stable across reads.
    files.delete(key_path)
    set created_key to app_zoxide_core.zx_integrity_key_at(key_path)
    expect app_zoxide_core.zx_integrity_key_valid(created_key) to be yes
    expect app_zoxide_core.zx_integrity_key_at(key_path) to be created_key
    if files.exists(key_path) then
        files.delete(key_path)
    end
    expect app_zoxide_core.zx_integrity_key() is not "" to be yes
    // Exported HMAC byte API rejects malformed bytes instead of aliasing.
    expect app_zoxide_core.zx_hmac_sha256_bytes([-1], []) to be ""
    expect app_zoxide_core.zx_hmac_sha256_bytes([256], []) to be ""
    expect app_zoxide_core.zx_hmac_sha256_bytes([1.5], []) to be ""
    expect app_zoxide_core.zx_hmac_sha256_bytes([65], ["a"]) to be ""
    expect app_zoxide_core.zx_hmac_sha256_bytes(["65"], [1]) to be ""
    expect app_zoxide_core.zx_hmac_sha256_bytes([0], [-1]) to be ""
    expect app_zoxide_core.zx_hmac_sha256_bytes([0], [256]) to be ""
    expect app_zoxide_core.zx_hmac_sha256_bytes([0], [2.5]) to be ""
    expect app_zoxide_core.zx_hmac_sha256_bytes([nothing], [0]) to be ""
    expect app_zoxide_core.zx_hmac_sha256_bytes({}, [0]) to be ""
    expect app_zoxide_core.zx_hmac_sha256_bytes([0], "message") to be ""
    expect app_zoxide_core.zx_hmac_sha256_bytes([[65]], []) to be ""
    expect app_zoxide_core.zx_hmac_sha256_bytes([0], [{byte: 65}]) to be ""
    expect app_zoxide_core.zx_hmac_sha256_bytes([10000000000000000], []) to be ""
    set huge_key to []
    set i to 0
    while i < 65
        set huge_key to push(huge_key, 170)
        set i to i + 1
    end
    expect length(app_zoxide_core.zx_hmac_sha256_bytes(huge_key, [0])) to be 64
    set bad_long_key to push(huge_key, 256)
    expect app_zoxide_core.zx_hmac_sha256_bytes(bad_long_key, [0]) to be ""
    set default_key to app_zoxide_core.zx_integrity_key_path()
    if files.exists(default_key) then
        files.delete(default_key)
    end
end
test "private file creation requires verified metadata and repairs existing files"
    import app_zoxide_core
    expect app_zoxide_core.zx_test_os_provider_default(to_text(path.resolve("tests"))) to be yes
    set home to app_zoxide_core.zx_home_dir()
    set path to home + "/.zx_adv_private_prime.txt"
    set repair_path to home + "/.zx_adv_private_repair.txt"
    set bad_path to home + "/.zx_adv_private_bad.txt"
    for each cleanup_path in [path, repair_path, bad_path]
        if files.exists(cleanup_path) then
            files.delete(cleanup_path)
        end
    end
    expect app_zoxide_core.zx_create_private_file(path, "secret-one") to be yes
    expect files.read(path) to be "secret-one"
    expect app_zoxide_core.zx_create_private_file(path, "overwrite") to be no
    expect files.read(path) to be "secret-one"
    files.write(repair_path, "pre-existing")
    expect app_zoxide_core.zx_repair_private_file(repair_path, "pre-existing") to be yes
    expect files.read(repair_path) to be "pre-existing"
    set st_before to app_zoxide_core.zx_lstat_safe(repair_path)
    expect st_before.mode to be 384
    expect app_zoxide_core.zx_stat_private_for_path(repair_path, st_before) to be yes
    expect app_zoxide_core.zx_stat_private_for_path("/tmp/.zoxide.key", {kind: "file", is_symlink: no}) to be no
    expect app_zoxide_core.zx_stat_private_for_path("/srv/.zoxide.key", {kind: "file", is_symlink: no}) to be no
    expect app_zoxide_core.zx_stat_private_for_path(app_zoxide_core.zx_integrity_key_path(), {kind: "file", is_symlink: no, mode: 420}) to be no
    // Simulated world-readable metadata must fail closed for create and repair.
    set provider to app_zoxide_core.zx_test_os_provider_get()
    set provider.file_mode to 420
    expect app_zoxide_core.zx_test_os_provider_set(provider) to be yes
    expect app_zoxide_core.zx_create_private_file(bad_path, "unsafe") to be no
    expect files.exists(bad_path) to be no
    expect app_zoxide_core.zx_repair_private_file(repair_path, "changed") to be no
    expect files.read(repair_path) to be "pre-existing"
    // Untrusted parent directory metadata also fails closed.
    set provider.file_mode to 384
    set provider.dir_mode to 511
    expect app_zoxide_core.zx_test_os_provider_set(provider) to be yes
    expect app_zoxide_core.zx_create_private_file(bad_path, "unsafe") to be no
    expect files.exists(bad_path) to be no
    // Absent metadata provider fails closed instead of trusting lexical HOME.
    expect app_zoxide_core.zx_test_os_provider_set(nothing) to be yes
    expect app_zoxide_core.zx_create_private_file(bad_path, "no-metadata") to be no
    expect files.exists(bad_path) to be no
    expect app_zoxide_core.zx_repair_private_file(repair_path, "no-metadata") to be no
    expect files.read(repair_path) to be "pre-existing"
    for each cleanup_path in [path, repair_path, bad_path]
        if files.exists(cleanup_path) then
            files.delete(cleanup_path)
        end
    end
end
test "picker key and entry worst-case work is bounded by a deterministic budget"
    import app_zoxide_core
    expect app_zoxide_core.zx_test_os_provider_default(to_text(path.resolve("tests"))) to be yes
    set now to 1000
    set entries to []
    set i to 0
    while i < 400
        set entries to push(entries, {path: "/work/alpha/item" + to_text(i), rank: i + 1, last_accessed: now})
        set i to i + 1
    end
    set keys to []
    set i to 0
    while i < 2000
        set keys to push(keys, "a")
        set i to i + 1
    end
    set state to app_zoxide_core.zx_picker_new(entries, "", now)
    expect state.work_remaining < 2000000 to be yes
    expect state.work_remaining > 1500000 to be yes
    set bounded to app_zoxide_core.zx_picker_apply_keys(state, keys)
    expect text.contains(bounded.message, "work budget") to be yes
    expect bounded.work_remaining to be 0
    expect length(bounded.filtered) to be 0
    set small to app_zoxide_core.zx_picker_new([{path: "/small/a", rank: 1, last_accessed: now}, {path: "/other/b", rank: 2, last_accessed: now}], "", now)
    set small_done to app_zoxide_core.zx_picker_apply_keys(small, ["a", "enter"])
    expect small_done.done to be yes
    expect small_done.selected to be "/small/a"
end
test "entrypoint exit status mapping fails closed and matches CLI results"
    import app_zoxide_core
    expect app_zoxide_core.zx_test_os_provider_default(to_text(path.resolve("tests"))) to be yes
    expect app_zoxide_core.zx_exit_status({ok: yes, exit_code: 0}) to be 0
    expect app_zoxide_core.zx_exit_status({ok: no, exit_code: 2}) to be 2
    expect app_zoxide_core.zx_exit_status({ok: no, exit_code: 3}) to be 3
    expect app_zoxide_core.zx_exit_status({ok: no, exit_code: 1}) to be 1
    expect app_zoxide_core.zx_exit_status({ok: no, exit_code: 0}) to be 1
    expect app_zoxide_core.zx_exit_status({ok: no, exit_code: 1.5}) to be 1
    expect app_zoxide_core.zx_exit_status({ok: no, exit_code: 256}) to be 1
    expect app_zoxide_core.zx_exit_status({ok: no, exit_code: -2}) to be 1
    expect app_zoxide_core.zx_exit_status({ok: no, exit_code: "2"}) to be 1
    expect app_zoxide_core.zx_exit_status({ok: no}) to be 1
    expect app_zoxide_core.zx_exit_status(nothing) to be 1
    set bad_cmd to app_zoxide_core.main(["--definitely-not-an-option"])
    expect bad_cmd.ok to be no
    expect app_zoxide_core.zx_exit_status(bad_cmd) to be 2
    set missing_query to app_zoxide_core.main(["--now", "1000", "query", "no-such-directory"])
    expect missing_query.ok to be no
    expect app_zoxide_core.zx_exit_status(missing_query) to be 1
end

test "uid parser handles tabs malformed fields and missing proc status safely"
    import app_zoxide_core
    expect app_zoxide_core.zx_test_os_provider_default(to_text(path.resolve("tests"))) to be yes
    expect app_zoxide_core.zx_parse_proc_uid_text("Name:\tapp\nUid:\t1001\t1001\t1001\t1001\nGid:\t1001\t1001\t1001\t1001\n") to be "1001"
    expect app_zoxide_core.zx_parse_proc_uid_text("Uid:\t0\t0\t0\t0\n") to be "0"
    expect app_zoxide_core.zx_parse_proc_uid_text("Uid: 1234 1234 1234 1234") to be "1234"
    expect app_zoxide_core.zx_parse_proc_uid_text("Uid:\t") to be ""
    expect app_zoxide_core.zx_parse_proc_uid_text("Uid:\t1001\t1001\t1001") to be ""
    expect app_zoxide_core.zx_parse_proc_uid_text("Uid:\ta\tb\tc\td") to be ""
    expect app_zoxide_core.zx_parse_proc_uid_text("Uid:\t-1\t0\t0\t0") to be ""
    expect app_zoxide_core.zx_parse_proc_uid_text("Uid:\t99999999999\t0\t0\t0") to be ""
    expect app_zoxide_core.zx_parse_proc_uid_text("Uid:\t1001\t1001\t1001\t1001\textra") to be ""
    expect app_zoxide_core.zx_parse_proc_uid_text("Name:\tapp\n") to be ""
    expect app_zoxide_core.zx_parse_proc_uid_text("") to be ""
    expect app_zoxide_core.zx_parse_proc_uid_text(nothing) to be ""
    expect app_zoxide_core.zx_current_uid() to be "1001"
    set provider to app_zoxide_core.zx_test_os_provider_get()
    set provider.uid to 4321
    expect app_zoxide_core.zx_test_os_provider_set(provider) to be yes
    expect app_zoxide_core.zx_current_uid() to be "4321"
end

test "private path policy fails closed without metadata and rejects shared roots"
    import app_zoxide_core
    expect app_zoxide_core.zx_test_os_provider_default(to_text(path.resolve("tests"))) to be yes
    set my_uid to app_zoxide_core.zx_int_value(app_zoxide_core.zx_current_uid())
    expect app_zoxide_core.zx_stat_private_compatible({kind: "file", is_symlink: no}) to be no
    expect app_zoxide_core.zx_stat_private_compatible({kind: "file", is_symlink: no, mode: 384}) to be no
    expect app_zoxide_core.zx_stat_private_compatible({kind: "file", is_symlink: no, uid: my_uid}) to be no
    expect app_zoxide_core.zx_stat_private_compatible({kind: "file", is_symlink: no, mode: 384, uid: my_uid}) to be yes
    expect app_zoxide_core.zx_stat_private_compatible({kind: "file", is_symlink: no, mode: 420, uid: my_uid}) to be no
    expect app_zoxide_core.zx_directory_trusted_compatible({kind: "directory", is_symlink: no}) to be no
    expect app_zoxide_core.zx_directory_trusted_compatible({kind: "directory", is_symlink: no, mode: 493}) to be no
    expect app_zoxide_core.zx_directory_trusted_compatible({kind: "directory", is_symlink: no, uid: my_uid}) to be no
    expect app_zoxide_core.zx_directory_trusted_compatible({kind: "directory", is_symlink: no, mode: 493, uid: my_uid}) to be yes
    expect app_zoxide_core.zx_directory_trusted_compatible({kind: "directory", is_symlink: no, mode: 511, uid: my_uid}) to be no
    for each bad_path in ["/tmp/.zoxide.db", "/var/tmp/.zoxide.db", "/dev/shm/.zoxide.db", "/srv/.zoxide.db", "/opt/zoxide/.zoxide.db", "/mnt/share/.zoxide.db", "/media/usb/.zoxide.db", "/home/someone/.zoxide.db", "/root/.zoxide.db", "/etc/zoxide.db", "/proc/self/.zoxide.db", "/sys/zoxide.db", "/dev/null"]
        expect app_zoxide_core.zx_private_state_path_trusted(bad_path) to be no
        expect app_zoxide_core.zx_parent_path_trusted(bad_path) to be no
    end
    expect app_zoxide_core.zx_stat_private_for_path("/tmp/.zoxide.key", {kind: "file", is_symlink: no}) to be no
    expect app_zoxide_core.zx_stat_private_for_path("/srv/.zoxide.key", {kind: "file", is_symlink: no}) to be no
    set key_path to app_zoxide_core.zx_integrity_key_path()
    set home to app_zoxide_core.zx_home_dir()
    expect app_zoxide_core.zx_stat_private_for_path(key_path, {kind: "file", is_symlink: no}) to be no
    expect app_zoxide_core.zx_stat_private_for_path(key_path, {kind: "file", is_symlink: no, mode: 384, uid: 1001}) to be yes
    expect app_zoxide_core.zx_stat_private_for_path(key_path, {kind: "file", is_symlink: yes, mode: 384, uid: 1001}) to be no
    expect app_zoxide_core.zx_stat_private_for_path(key_path, {kind: "directory", is_symlink: no, mode: 384, uid: 1001}) to be no
    expect app_zoxide_core.zx_state_root_trusted(home) to be yes
    set runtime_root to "/run/user/" + app_zoxide_core.zx_current_uid()
    expect app_zoxide_core.zx_state_root_trusted(runtime_root) to be no
    set provider to app_zoxide_core.zx_test_os_provider_get()
    set provider.directories to [runtime_root]
    expect app_zoxide_core.zx_test_os_provider_set(provider) to be yes
    expect app_zoxide_core.zx_state_root_trusted(runtime_root) to be yes
    expect app_zoxide_core.zx_state_root_trusted("/srv/share") to be no
    expect app_zoxide_core.zx_test_os_provider_set(nothing) to be yes
    expect app_zoxide_core.zx_home_dir() to be ""
    expect app_zoxide_core.zx_state_root_trusted(home) to be no
    expect app_zoxide_core.zx_parent_path_trusted(home + "/.zoxide.db") to be no
    expect app_zoxide_core.zx_private_state_path_trusted(key_path) to be no
end

test "complete unicode control range is rejected while grapheme joins stay usable"
    import app_zoxide_core
    expect app_zoxide_core.zx_test_os_provider_default(to_text(path.resolve("tests"))) to be yes
    set now to 1000
    set control_cps to [1536, 1537, 1541, 1564, 1757, 1807, 2192, 2193, 2274, 6158, 8203, 8204, 8206, 8207, 8232, 8238, 8288, 8292, 8294, 8303, 64976, 65007, 65279, 65529, 65534, 65535, 69821, 69837, 78896, 78911, 113824, 113827, 119155, 119162, 917505, 917536, 917631]
    for each cp in control_cps
        expect app_zoxide_core.zx_cp_is_control(cp) to be yes
    end
    expect app_zoxide_core.zx_cp_is_control(8205) to be no
    set control_bytes to [[216, 128], [216, 133], [219, 157], [220, 143], [224, 162, 144], [224, 162, 145], [224, 163, 162], [225, 160, 142], [240, 145, 130, 189], [240, 145, 131, 141], [240, 147, 144, 176], [240, 155, 178, 160], [240, 157, 133, 179], [243, 160, 128, 129], [243, 160, 128, 160], [239, 183, 144], [239, 191, 190], [239, 191, 185]]
    for each raw in control_bytes
        set ch to bytes.text(raw)
        expect app_zoxide_core.zx_text_has_control("/safe" + ch) to be yes
        expect app_zoxide_core.zx_text_has_path_control("/safe" + ch) to be yes
        expect app_zoxide_core.zx_normalize_entry({path: "/safe" + ch, rank: 1, last_accessed: now}) is nothing to be yes
        set cleaned to app_zoxide_core.zx_sanitize_output("a" + ch + "b")
        expect text.contains(cleaned, ch) to be no
        expect text.contains(cleaned, "?") to be yes
    end
    set zwj to bytes.text([226, 128, 141])
    set family to bytes.text([240, 159, 145, 168, 226, 128, 141, 240, 159, 145, 169])
    expect app_zoxide_core.zx_text_has_control("/emoji/" + family) to be no
    set state to app_zoxide_core.zx_picker_new([{path: "/p/family" + family, rank: 1, last_accessed: now}], "", now)
    set typed to app_zoxide_core.zx_picker_apply(state, family)
    expect typed.query is family to be yes
end

test "adversarial regex constructs are rejected and pure matcher is bounded"
    import app_zoxide_core
    expect app_zoxide_core.zx_test_os_provider_default(to_text(path.resolve("tests"))) to be yes
    set bs to bytes.text([92])
    set ob to "{"
    set cb to "}"
    set unsafe_patterns to ["(?=a)", "(?!a)", "(?<=a)", "(?<!a)", "(?:a)", "(?i:a)", "(?<name>a)", "(a)" + bs + "1", bs + "1", "a" + ob + "1,2" + cb + ob + "3" + cb, "(a+)+$", "(a|aa)+$", "((a+))+$", "a**", "a++", "a+*", "*a", "(", ")", "[", "]", "}", "a" + ob + "1,17" + cb, "a" + ob + "17" + cb, "a" + ob + "1,2" + cb + "b" + ob + "3,4" + cb + "c" + ob + "5,6" + cb, ""]
    for each pat in unsafe_patterns
        expect app_zoxide_core.zx_regex_pattern_safe(pat) to be no
    end
    set deep to ""
    set i to 0
    while i < 40
        set deep to deep + "("
        set i to i + 1
    end
    set deep to deep + "a"
    set i to 0
    while i < 40
        set deep to deep + ")"
        set i to i + 1
    end
    expect app_zoxide_core.zx_regex_pattern_safe(deep) to be no
    expect app_zoxide_core.zx_regex_match_safe("/work/123", "/work/" + bs + "d+") to be yes
    expect app_zoxide_core.zx_regex_match_safe("/work/abc", "/work/" + bs + "d+") to be no
    expect app_zoxide_core.zx_regex_match_safe("abc123", "c[0-9]+$") to be yes
    expect app_zoxide_core.zx_regex_match_safe("/a/b", "/a.b") to be yes
    expect app_zoxide_core.zx_regex_match_safe("ba", "^a") to be no
    expect app_zoxide_core.zx_regex_match_safe("ba", "a$") to be yes
    expect app_zoxide_core.zx_regex_match_safe("aaab", "a?b") to be yes
    expect app_zoxide_core.zx_regex_match_safe("ab", "a*b") to be yes
    expect app_zoxide_core.zx_regex_match_safe("b", "a*b") to be yes
    expect app_zoxide_core.zx_regex_match_safe("aaa", "^a+$") to be yes
    expect app_zoxide_core.zx_regex_match_safe("/x/ABC123", "[A-Z][0-9]" + ob + "3" + cb) to be yes
    expect app_zoxide_core.zx_regex_match_safe("/x/abc123", "[A-Z][0-9]" + ob + "3" + cb) to be no
    expect app_zoxide_core.zx_regex_match_safe("baaa", "(a)" + ob + "1,2" + cb + "$") to be yes
    expect app_zoxide_core.zx_regex_match_safe("baaaa", "^(a)" + ob + "1,2" + cb + "$") to be no
    set long_path to "/"
    set i to 0
    while i < 1200
        set long_path to long_path + "a"
        set i to i + 1
    end
    expect app_zoxide_core.zx_excluded(long_path, ["a*z"]) to be no
    expect app_zoxide_core.zx_excluded("/work/safe", ["(?=a)", "a+*", "(a+)+$"]) to be no
end

test "lock race simulations verify stale claim takeover tombstone restores and pid reuse"
    import app_zoxide_core
    expect app_zoxide_core.zx_test_os_provider_default(to_text(path.resolve("tests"))) to be yes
    set lock_payload to app_zoxide_core.zx_lock_payload("payload-token")
    expect text.contains(lock_payload, "\"pid\"") to be yes
    expect text.contains(lock_payload, "\"token\"") to be yes
    expect text.contains(lock_payload, "\"started\"") to be yes
    expect text.contains(lock_payload, "\"created\"") to be yes
    expect text.contains(lock_payload, "payload-token") to be yes
    set lock_path to app_zoxide_core.zx_home_dir() + "/.zx_race.lock"
    set claim_path to app_zoxide_core.zx_home_dir() + "/.zx_race.claim"
    for each cleanup_path in [lock_path, claim_path]
        if files.exists(cleanup_path) then
            files.delete(cleanup_path)
        end
    end
    set fresh_created to app_zoxide_core.zx_lock_now_seconds()
    expect app_zoxide_core.zx_lock_owner_stale_eval({pid: 123, started: 500, created: fresh_created}, yes, 500) to be no
    expect app_zoxide_core.zx_lock_owner_stale_eval({pid: 123, started: 500, created: fresh_created}, yes, 501) to be yes
    expect app_zoxide_core.zx_lock_owner_stale_eval({pid: 123, started: 500, created: fresh_created}, no, nothing) to be yes
    expect app_zoxide_core.zx_lock_owner_stale_eval({pid: 123}, yes, 501) to be no
    // Lease age never overrides a proven live PID and start-time match.
    expect app_zoxide_core.zx_lock_owner_stale_eval({pid: 123, started: 500, created: fresh_created - 1000}, yes, 500) to be no
    expect app_zoxide_core.zx_lock_owner_stale_eval({pid: 123, started: 500, created: fresh_created + 999999}, yes, 500) to be no
    expect app_zoxide_core.zx_lock_owner_stale_eval({pid: 1, started: 1, created: fresh_created - 1000}, yes, 1) to be no
    expect app_zoxide_core.zx_lock_owner_stale_eval({pid: 1, started: 1, created: fresh_created}, yes, 1) to be no
    expect app_zoxide_core.zx_lock_owner_stale_eval({pid: 1, started: 1, created: fresh_created + 3600}, yes, 1) to be no
    expect app_zoxide_core.zx_lock_owner_stale_eval({pid: 0, started: 1, created: fresh_created}, yes, 2) to be no
    expect app_zoxide_core.zx_lock_owner_stale_eval(nothing, no, nothing) to be no
    expect app_zoxide_core.zx_claim_create(claim_path, "claim-one").ok to be yes
    expect app_zoxide_core.zx_claim_create(claim_path, "claim-two").ok to be no
    files.write(claim_path, json.stringify({pid: 99999999, token: "dead-claim", created: 1000}))
    expect app_zoxide_core.zx_reap_stale_claim(claim_path) to be yes
    expect files.exists(claim_path) to be no
    files.write(claim_path, json.stringify({pid: app_zoxide_core.zx_current_pid(), token: "live-claim", created: floor(time.now().seconds)}))
    expect app_zoxide_core.zx_reap_stale_claim(claim_path) to be no
    expect files.exists(claim_path) to be yes
    files.delete(claim_path)
    set stale_raw to json.stringify({pid: 99999999, token: "stale-token", created: 1000})
    set fresh_claim to json.stringify({pid: app_zoxide_core.zx_current_pid(), token: "fresh-claim", created: app_zoxide_core.zx_lock_now_seconds()})
    files.write(lock_path, stale_raw)
    set claim_race to app_zoxide_core.zx_acquire_lock_hooked(lock_path, "racer", {replace_before_claim: fresh_claim})
    expect claim_race.ok to be no
    expect files.exists(lock_path) to be yes
    expect text.contains(files.read(lock_path), "fresh-claim") to be yes
    files.delete(lock_path)
    set fresh_steal to json.stringify({pid: app_zoxide_core.zx_current_pid(), token: "fresh-steal", created: app_zoxide_core.zx_lock_now_seconds()})
    files.write(lock_path, stale_raw)
    set steal_race to app_zoxide_core.zx_acquire_lock_hooked(lock_path, "stealer", {replace_before_steal_rename: fresh_steal})
    expect steal_race.ok to be no
    expect files.exists(lock_path) to be yes
    expect text.contains(files.read(lock_path), "fresh-steal") to be yes
    files.delete(lock_path)
    set held to app_zoxide_core.zx_acquire_lock_hooked(lock_path, "orig-token", {})
    expect held.ok to be yes
    set fresh_release to json.stringify({pid: app_zoxide_core.zx_current_pid(), token: "fresh-release", created: app_zoxide_core.zx_lock_now_seconds()})
    app_zoxide_core.zx_release_lock_hooked(held, {replace_before_release_rename: fresh_release})
    expect files.exists(lock_path) to be yes
    expect text.contains(files.read(lock_path), "fresh-release") to be yes
    files.delete(lock_path)
end

test "newline floods key loss and incomplete lock recovery are bounded and fail safely"
    import app_zoxide_core
    expect app_zoxide_core.zx_test_os_provider_default(to_text(path.resolve("tests"))) to be yes
    set now to 1000
    set flood to "\n"
    set i to 0
    while i < 18
        set flood to flood + flood
        set i to i + 1
    end
    set flood_lines to app_zoxide_core.parse_database(flood + "/legacy/a|1|1000\n", now)
    expect flood_lines.ok to be no
    expect flood_lines.corrupt to be yes
    expect text.contains(flood_lines.message, "too many lines") to be yes
    set flood_legacy to app_zoxide_core.zx_parse_legacy_db(flood, now)
    expect flood_legacy.ok to be no
    expect text.contains(flood_legacy.message, "too many lines") to be yes

    set key_path to app_zoxide_core.zx_home_dir() + "/.zx_adv_missing_key"
    if files.exists(key_path) then
        files.delete(key_path)
    end
    set known_key to "0123456789abcdef0123456789abcdef"
    set other_key to "fedcba9876543210fedcba9876543210"
    set db_text to app_zoxide_core.zx_format_database_with_key({format: "app-zoxide-db", version: 1, updated: now, entries: [{path: "/key/a", rank: 1, last_accessed: now}]}, known_key)
    set missing_key_result to app_zoxide_core.zx_parse_database_at_key(db_text, now, key_path)
    expect missing_key_result.ok to be no
    expect missing_key_result.corrupt to be no
    expect missing_key_result.key_error to be yes
    files.write(key_path, "short\n")
    set malformed_key_result to app_zoxide_core.zx_parse_database_at_key(db_text, now, key_path)
    expect malformed_key_result.ok to be no
    expect malformed_key_result.corrupt to be no
    expect malformed_key_result.key_error to be yes
    files.write(key_path, other_key + "\n")
    set wrong_key_result to app_zoxide_core.zx_parse_database_at_key(db_text, now, key_path)
    expect wrong_key_result.ok to be no
    expect wrong_key_result.corrupt to be yes
    expect wrong_key_result.key_error is not yes to be yes
    files.write(key_path, known_key + "\n")
    set good_key_result to app_zoxide_core.zx_parse_database_at_key(db_text, now, key_path)
    expect good_key_result.ok to be yes
    if files.exists(key_path) then
        files.delete(key_path)
    end

    set lock_path to app_zoxide_core.zx_home_dir() + "/.zx_adv_incomplete_lock"
    set claim_path to lock_path + ".claim"
    for each cleanup_path in [lock_path, claim_path]
        if files.exists(cleanup_path) then
            files.delete(cleanup_path)
        end
    end
    files.write(lock_path, "")
    expect app_zoxide_core.zx_lock_is_stale(lock_path) to be yes
    set recovered_lock to app_zoxide_core.zx_acquire_lock(lock_path, "recover-token")
    expect recovered_lock.ok to be yes
    expect recovered_lock.token to be "recover-token"
    app_zoxide_core.zx_release_lock(recovered_lock)
    expect files.exists(lock_path) to be no
    files.write(lock_path, "{truncated")
    expect app_zoxide_core.zx_lock_is_stale(lock_path) to be yes
    set recovered_two to app_zoxide_core.zx_acquire_lock(lock_path, "recover-two")
    expect recovered_two.ok to be yes
    app_zoxide_core.zx_release_lock(recovered_two)
    expect files.exists(lock_path) to be no
    files.write(claim_path, "")
    expect app_zoxide_core.zx_reap_stale_claim(claim_path) to be yes
    expect files.exists(claim_path) to be no
    for each cleanup_path in [lock_path, claim_path]
        if files.exists(cleanup_path) then
            files.delete(cleanup_path)
        end
    end
end

test "picker enforces normalized absolute bounded path invariants"
    import app_zoxide_core
    expect app_zoxide_core.zx_test_os_provider_default(to_text(path.resolve("tests"))) to be yes
    set now to 1000
    set overlong to "/"
    set i to 0
    while i < 4100
        set overlong to overlong + "a"
        set i to i + 1
    end
    expect app_zoxide_core.zx_picker_copy_entry({path: "relative/path", rank: 1, last_accessed: now}) is nothing to be yes
    expect app_zoxide_core.zx_picker_copy_entry({path: "/bad" + bytes.text([0]) + "x", rank: 1, last_accessed: now}) is nothing to be yes
    expect app_zoxide_core.zx_picker_copy_entry({path: "/bad" + bytes.text([27]) + "x", rank: 1, last_accessed: now}) is nothing to be yes
    expect app_zoxide_core.zx_picker_copy_entry({path: "/work/../escape", rank: 1, last_accessed: now}) is nothing to be yes
    expect app_zoxide_core.zx_picker_copy_entry({path: overlong, rank: 1, last_accessed: now}) is nothing to be yes
    set state to app_zoxide_core.zx_picker_new([{path: "/ok/path", rank: 1, last_accessed: now}, {path: "relative", rank: 2, last_accessed: now}, {path: "/work/../escape", rank: 3, last_accessed: now}], "", now)
    expect length(state.entries) to be 1
    expect state.entries[0].path to be "/ok/path"
    expect state.filtered[0].path to be "/ok/path"
end

test "integrity key creation locks contention and recovers incomplete keys safely"
    import app_zoxide_core
    expect app_zoxide_core.zx_test_os_provider_default(to_text(path.resolve("tests"))) to be yes
    set key_path to app_zoxide_core.zx_home_dir() + "/.zx_key_lock_target"
    set lock_path to key_path + ".lock"
    for each cleanup_path in [key_path, lock_path]
        if files.exists(cleanup_path) then
            files.delete(cleanup_path)
        end
    end
    files.write(key_path, "")
    files.write(lock_path, app_zoxide_core.zx_lock_payload("foreign-key-holder"))
    set blocked to app_zoxide_core.zx_integrity_key_at(key_path)
    expect blocked to be ""
    expect files.exists(lock_path) to be yes
    expect files.read(key_path) to be ""
    expect text.contains(files.read(lock_path), "foreign-key-holder") to be yes
    set stale_key_lock_raw to json.stringify({pid: 99999999, token: "stale-key-holder", created: app_zoxide_core.zx_lock_now_seconds() - 1000})
    set stale_claim_path to lock_path + ".stale." + hash.sha256(stale_key_lock_raw)
    files.write(lock_path, stale_key_lock_raw)
    set recovered to app_zoxide_core.zx_integrity_key_at(key_path)
    expect app_zoxide_core.zx_integrity_key_valid(recovered) to be yes
    expect files.exists(lock_path) to be no
    expect files.exists(stale_claim_path) to be no
    expect app_zoxide_core.zx_integrity_key_at(key_path) to be recovered
    files.write(lock_path, app_zoxide_core.zx_lock_payload("another-holder"))
    expect app_zoxide_core.zx_integrity_key_at(key_path) to be recovered
    expect files.exists(lock_path) to be yes
    files.delete(lock_path)
    files.write(key_path, "bad-key\n")
    expect app_zoxide_core.zx_integrity_key_at(key_path) to be ""
    expect files.read(key_path) to be "bad-key\n"
    expect files.exists(lock_path) to be no
    for each cleanup_path in [key_path, lock_path]
        if files.exists(cleanup_path) then
            files.delete(cleanup_path)
        end
    end
end

test "relative and traversal paths are rejected from legacy imports and keyed payloads"
    import app_zoxide_core
    expect app_zoxide_core.zx_test_os_provider_default(to_text(path.resolve("tests"))) to be yes
    set now to 1000
    expect app_zoxide_core.zx_normalize_entry({path: "relative/path", rank: 1, last_accessed: now}) is nothing to be yes
    expect app_zoxide_core.zx_normalize_entry({path: "./local", rank: 1, last_accessed: now}) is nothing to be yes
    expect app_zoxide_core.zx_normalize_entry({path: "/work/../escape", rank: 1, last_accessed: now}) is nothing to be yes
    expect app_zoxide_core.add_visit(app_zoxide_core.zx_empty_db(now), "relative/path", now, {}).ok to be no
    set parsed_rel to app_zoxide_core.zx_parse_legacy_db("relative/path|1|1000\n", now)
    expect parsed_rel.ok to be no
    expect parsed_rel.corrupt to be yes
    expect parsed_rel.invalid_lines to be 1
    set parsed_mixed to app_zoxide_core.zx_parse_legacy_db("relative/path|1|1000\n/abs/path|2|1000\n", now)
    expect parsed_mixed.ok to be no
    expect parsed_mixed.invalid_lines to be 1
    set key_path to app_zoxide_core.zx_home_dir() + "/.zx_rel_key"
    if files.exists(key_path) then
        files.delete(key_path)
    end
    set key to "0123456789abcdef0123456789abcdef"
    files.write(key_path, key + "\n")
    set body to "{\"format\":\"app-zoxide-db\",\"version\":1,\"updated\":1000,\"entries\":[{\"path\":\"relative/path\",\"rank\":1,\"last_accessed\":1000},{\"path\":\"/abs/path\",\"rank\":2,\"last_accessed\":1000}]}"
    set payload to "app-zoxide-db 1 " + app_zoxide_core.zx_db_checksum_with_key(body, key) + "\n" + body + "\n"
    set parsed to app_zoxide_core.zx_parse_database_at_key(payload, now, key_path)
    expect parsed.ok to be yes
    expect length(parsed.db.entries) to be 1
    expect parsed.db.entries[0].path to be "/abs/path"
    set queried to app_zoxide_core.query_entries(parsed.db, "", now, {})
    expect length(queried) to be 1
    expect queried[0].path to be "/abs/path"
    files.delete(key_path)
    set legacy_file to app_zoxide_core.zx_home_dir() + "/.zx_rel_legacy.txt"
    set db_path to app_zoxide_core.zx_home_dir() + "/.zx_rel_import.db"
    for each cleanup_path in [legacy_file, db_path, db_path + ".bak", db_path + ".lock"]
        if files.exists(cleanup_path) then
            files.delete(cleanup_path)
        end
    end
    files.write(legacy_file, "relative/path|1|1000\n")
    set imported to app_zoxide_core.import_database(legacy_file, {db: db_path, now: 2000})
    expect imported.ok to be no
    expect files.exists(db_path) to be no
    for each cleanup_path in [legacy_file, db_path, db_path + ".bak", db_path + ".lock"]
        if files.exists(cleanup_path) then
            files.delete(cleanup_path)
        end
    end
end

test "regex exclusion compilation shares aggregate work budget and fails closed"
    import app_zoxide_core
    expect app_zoxide_core.zx_test_os_provider_default(to_text(path.resolve("tests"))) to be yes
    set now to 1000
    set literal to ""
    set i to 0
    while i < 200
        set literal to literal + "x"
        set i to i + 1
    end
    set patterns to []
    set i to 0
    while i < 20
        set patterns to push(patterns, "/nomatch" + to_text(i) + "/" + literal)
        set i to i + 1
    end
    set prep to app_zoxide_core.zx_prepare_exclusions_budget(patterns, app_zoxide_core.zx_work_budget_new(20000, 2097152))
    expect prep.budget.exhausted to be yes
    expect length(prep.prepared) < 20 to be yes
    set many_patterns to []
    set i to 0
    while i < 200
        set many_patterns to push(many_patterns, "/none" + to_text(i) + "/" + literal)
        set i to i + 1
    end
    set db to {entries: [{path: "/work/safe", rank: 1, last_accessed: now}]}
    expect length(app_zoxide_core.query_entries(db, "", now, {exclusions: many_patterns})) to be 0
end

test "picker cap and worst-case work accounting cover copies matches and sorting"
    import app_zoxide_core
    expect app_zoxide_core.zx_test_os_provider_default(to_text(path.resolve("tests"))) to be yes
    set now to 1000
    expect app_zoxide_core.zx_picker_entry_within_cap(0) to be yes
    expect app_zoxide_core.zx_picker_entry_within_cap(99999) to be yes
    expect app_zoxide_core.zx_picker_entry_within_cap(100000) to be no
    expect app_zoxide_core.zx_picker_entry_within_cap(-1) to be no
    set long_path to "/"
    set i to 0
    while i < 500
        set long_path to long_path + "a"
        set i to i + 1
    end
    set entry to {path: long_path, rank: 1, last_accessed: now}
    expect app_zoxide_core.zx_picker_copy_cost(entry) >= 1000 to be yes
    expect app_zoxide_core.zx_picker_matches_cost(entry, 20, ["a", "b", "c", "d"]) > app_zoxide_core.zx_picker_matches_cost(entry, 0, []) to be yes
    expect app_zoxide_core.zx_picker_sort_cost([entry]) > 500 to be yes
    set many to []
    set i to 0
    while i < 400
        set many to push(many, entry)
        set i to i + 1
    end
    expect app_zoxide_core.zx_picker_sort_cost(many) > app_zoxide_core.zx_picker_sort_cost([entry]) to be yes
    set state to app_zoxide_core.zx_picker_new(many, "", now)
    expect state.message to be "picker work budget exceeded"
    expect state.work_remaining to be 0
    expect length(state.filtered) to be 0
end

test "entrypoint wrapper delegates to CLI and source wiring uses validated exit code"
    import app_zoxide_core
    expect app_zoxide_core.zx_test_os_provider_default(to_text(path.resolve("tests"))) to be yes
    set version_entry to app_zoxide_core.zx_entrypoint_argv(["--version"])
    expect version_entry.exit_code to be 0
    expect version_entry.result.ok to be yes
    expect text.contains(version_entry.result.output, "app-zoxide") to be yes
    set alias_entry to app_zoxide_core.entrypoint(["--version"])
    expect alias_entry.exit_code to be 0
    set bad_entry to app_zoxide_core.zx_entrypoint_argv(["--definitely-invalid"])
    expect bad_entry.exit_code to be 2
    expect bad_entry.result.ok to be no
    set db_path to app_zoxide_core.zx_home_dir() + "/.zx_entrypoint.db"
    for each cleanup_path in [db_path, db_path + ".bak", db_path + ".lock"]
        if files.exists(cleanup_path) then
            files.delete(cleanup_path)
        end
    end
    set missing_entry to app_zoxide_core.zx_entrypoint_argv(["--db", db_path, "--now", "1000", "query", "missing"])
    expect missing_entry.exit_code to be 1
    expect missing_entry.result.ok to be no
    set source to files.read("src/app-zoxide.rb")
    expect text.contains(source, "app_zoxide_core.entrypoint(sys.argv())") to be yes
    expect text.contains(source, "sys.exit(zx_entry.exit_code)") to be yes
    for each cleanup_path in [db_path, db_path + ".bak", db_path + ".lock"]
        if files.exists(cleanup_path) then
            files.delete(cleanup_path)
        end
    end
end

test "metadata-less paths fail closed and parent trust is limited to exact per-user roots"
    import app_zoxide_core
    expect app_zoxide_core.zx_test_os_provider_default(to_text(path.resolve("tests"))) to be yes
    set home to app_zoxide_core.zx_home_dir()
    set uid to app_zoxide_core.zx_current_uid()
    set runtime_root to "/run/user/" + uid
    set provider to app_zoxide_core.zx_test_os_provider_get()
    set provider.directories to [runtime_root]
    expect app_zoxide_core.zx_test_os_provider_set(provider) to be yes
    expect app_zoxide_core.zx_per_user_root_exact(home) to be yes
    expect app_zoxide_core.zx_per_user_root_exact(home + "/nested") to be no
    expect app_zoxide_core.zx_per_user_root_exact(runtime_root) to be yes
    expect app_zoxide_core.zx_per_user_root_exact(runtime_root + "/nested") to be no
    expect app_zoxide_core.zx_parent_path_trusted(home + "/.zoxide.probe") to be yes
    expect app_zoxide_core.zx_stat_private_for_path(home + "/.zoxide.probe", {kind: "file", is_symlink: no}) to be no
    expect app_zoxide_core.zx_stat_private_for_path(home + "/.zoxide.probe", {kind: "file", is_symlink: no, mode: 384, uid: 1001}) to be yes
    set repair_path to home + "/.zx_repair_fail_closed"
    if files.exists(repair_path) then
        files.delete(repair_path)
    end
    // No provider means no proven parent metadata: both repair and trust fail.
    expect app_zoxide_core.zx_test_os_provider_set(nothing) to be yes
    expect app_zoxide_core.zx_home_dir() to be ""
    expect app_zoxide_core.zx_parent_path_trusted(home + "/.zx_repair_fail_closed") to be no
    expect app_zoxide_core.zx_repair_private_file(repair_path, "new") to be no
    expect files.exists(repair_path) to be no
    expect app_zoxide_core.zx_per_user_root_exact(home) to be no
    expect app_zoxide_core.zx_per_user_root_exact(runtime_root) to be no
end

test "query terms preserve regex escapes and fold case only during matching"
    import app_zoxide_core
    expect app_zoxide_core.zx_test_os_provider_default(to_text(path.resolve("tests"))) to be yes
    set now to 1000
    set bs to bytes.text([92])
    set db to {format: "app-zoxide-db", version: 1, updated: now, entries: [
        {path: "/work/123", rank: 1, last_accessed: now},
        {path: "/work/abc", rank: 1, last_accessed: now},
        {path: "/work/MixedCase", rank: 1, last_accessed: now},
        {path: "/work/a-b", rank: 1, last_accessed: now}
    ]}
    // Plain terms remain case-insensitive and preserve their original spelling.
    expect app_zoxide_core.zx_query_words("RECENT Work") to be ["RECENT", "Work"]
    expect length(app_zoxide_core.query_entries(db, "MIXEDCASE", now, {})) to be 1
    expect app_zoxide_core.query_entries(db, "MIXEDCASE", now, {})[0].path to be "/work/MixedCase"
    // \D must not be folded into \d, and must match non-digits only.
    set d_matches to app_zoxide_core.query_entries(db, "/work/" + bs + "D+$", now, {})
    expect length(d_matches) to be 3
    for each entry in d_matches
        expect entry.path is "/work/123" to be no
    end
    set d_only to app_zoxide_core.query_entries(db, "/work/" + bs + "d+$", now, {})
    expect length(d_only) to be 1
    expect d_only[0].path to be "/work/123"
    // \S, \W, \B and \A/\Z retain their escape meaning while literals fold.
    expect length(app_zoxide_core.query_entries(db, "^/work/" + bs + "S+$", now, {})) to be 4
    set nonword_after_a to app_zoxide_core.query_entries(db, "^/work/a" + bs + "W", now, {})
    expect length(nonword_after_a) to be 1
    expect nonword_after_a[0].path to be "/work/a-b"
    expect length(app_zoxide_core.query_entries(db, "o" + bs + "B", now, {})) to be 4
    expect length(app_zoxide_core.query_entries(db, bs + "A/work/abc" + bs + "Z", now, {})) to be 1
    expect length(app_zoxide_core.query_entries(db, bs + "Awork", now, {})) to be 0
    // Mixed-case character classes and literals match case-insensitively.
    expect length(app_zoxide_core.query_entries(db, "/work/[a-z]+", now, {})) to be 3
    expect length(app_zoxide_core.query_entries(db, "/work/[A-Z][a-z]+case", now, {})) to be 1
    expect length(app_zoxide_core.query_entries(db, "/work/" + bs + "D*Mixed", now, {})) to be 1
end
test "oversized query lists are rejected before concatenation grows without bound"
    import app_zoxide_core
    expect app_zoxide_core.zx_test_os_provider_default(to_text(path.resolve("tests"))) to be yes
    set now to 1000
    set db to {format: "app-zoxide-db", version: 1, updated: now, entries: [{path: "/work/a", rank: 1, last_accessed: now}]}
    set words to []
    set i to 0
    while i < 3000
        set words to push(words, "a")
        set i to i + 1
    end
    expect app_zoxide_core.zx_query_words(words) to be []
    expect length(app_zoxide_core.query_entries(db, words, now, {})) to be 0
    set empties to []
    set i to 0
    while i < 5000
        set empties to push(empties, "")
        set i to i + 1
    end
    expect app_zoxide_core.zx_query_words(empties) to be []
    expect length(app_zoxide_core.query_entries(db, empties, now, {})) to be 0
end
