test "frecency scoring rewards frequency and recency"
    import app_zoxide_core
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
    expect broken.db is not nothing to be yes
    expect length(broken.db.entries) to be 2
end
test "legacy zoxide databases are migrated and backed up"
    import app_zoxide_core
    set path to "tests/.zoxide_legacy.db"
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
    set path to "tests/.zoxide_corrupt.db"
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
test "corrupt native databases salvage valid entries"
    import app_zoxide_core
    set path to "tests/.zoxide_salvage.db"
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
    expect opened.recovered to be yes
    expect opened.source to be "salvage"
    expect length(opened.db.entries) to be 2
    expect opened.quarantine is not "" to be yes
    files.delete(path)
    files.delete(opened.quarantine)
end
test "a valid backup restores after corruption"
    import app_zoxide_core
    set path to "tests/.zoxide_backup.db"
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
    set path to "tests/.zoxide_concurrent.db"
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
    set same_path to "tests/.zoxide_concurrent_same.db"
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
    set path to "tests/.zoxide_persist.db"
    set legacy to "tests/.zoxide_import_legacy.txt"
    set exported to "tests/.zoxide_export.txt"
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
        if shell_name is "fish" then
            expect text.contains(built.script, "function z") to be yes
            expect text.contains(built.script, "function zi") to be yes
        else
            expect text.contains(built.script, "z() {") to be yes
            expect text.contains(built.script, "zi() {") to be yes
        end
    end
    set quoted to app_zoxide_core.build_shell_hook("bash", {exclusions: ["/tmp/it's"]})
    expect quoted.ok to be yes
    expect text.contains(quoted.script, "'\\''") to be yes
    expect app_zoxide_core.build_shell_hook("powershell", {}).ok to be no
end
test "cli option parser handles the full surface and errors"
    import app_zoxide_core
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
    set path to "tests/.zoxide_cli.db"
    set exported to "tests/.zoxide_cli_export.txt"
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
    set path to "tests/.zoxide_doctor.db"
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
