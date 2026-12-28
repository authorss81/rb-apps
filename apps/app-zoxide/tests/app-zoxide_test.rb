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
    expect broken.db is nothing to be yes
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
test "corrupt native databases are quarantined without salvaging unverified payload"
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

test "numeric validation rejects invalid timestamps scores indexes and entries"
    import app_zoxide_core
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
    for each bad_now in ["nan", "inf", "1.5", "-1", "10000000000000000"]
        expect length(app_zoxide_core.zx_parse_args(["--now", bad_now]).errors) > 0 to be yes
    end
    for each bad_score in ["0", "1.5", "nan", "1000000000001"]
        expect length(app_zoxide_core.zx_parse_args(["--score", bad_score]).errors) > 0 to be yes
    end
    for each bad_pick in ["-1", "1.5", "nan", "100001"]
        expect length(app_zoxide_core.zx_parse_args(["--pick", bad_pick]).errors) > 0 to be yes
    end
    set valid to app_zoxide_core.zx_parse_args(["--now", "1000", "--score", "2", "--pick", "0", "query"])
    expect length(valid.errors) to be 0
    set direct to app_zoxide_core.zx_run_cli({command: "query", db: "tests/.zx_adv_num.db", now: 1.5, errors: [], args: []})
    expect direct.ok to be no
    expect direct.exit_code to be 2
    expect text.contains(direct.message, "invalid --now") to be yes
    set bad_direct to app_zoxide_core.zx_run_cli({command: "query", db: "tests/.zx_adv_num.db", now: "nan", errors: [], args: []})
    expect bad_direct.ok to be no
    set invalid_index to app_zoxide_core.interactive_select({entries: [{path: "/num/a", rank: 1, last_accessed: 1000}]}, "", nothing, 1000, {pick_index: "bad"})
    expect invalid_index.ok to be no
    expect invalid_index.message to be "invalid selection index"
end
test "locks sanitize tokens use exclusive creation recover stale locks and verify ownership"
    import app_zoxide_core
    set path to "tests/.zx_adv_lock.db"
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
    expect text.contains(app_zoxide_core.zx_effective_token("../evil"), "..") to be no
    expect text.contains(app_zoxide_core.zx_effective_token("../evil"), "/") to be no
    files.write(path + ".lock", json.stringify({pid: 99999999, token: "stale", created: floor(time.now().seconds)}))
    set recovered to app_zoxide_core.save_database(db2, path, {merge: yes, token: "fresh-token", now: 2000})
    expect recovered.ok to be yes
    expect files.exists(path + ".lock") to be no
    set live_pid to app_zoxide_core.zx_current_pid()
    files.write(path + ".lock", json.stringify({pid: live_pid, token: "held-token", created: floor(time.now().seconds)}))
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
    set bs to bytes.text([92])
    set nl to bytes.text([10])
    set exported to "tests/.zx_adv_export.txt"
    set target to "tests/.zx_adv_roundtrip.db"
    set bad_legacy to "tests/.zx_adv_badlegacy.txt"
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
    set db to {format: "app-zoxide-db", version: 1, updated: 1000, entries: [{path: odd_path, rank: 1, last_accessed: 1000}, {path: "/pipe|path", rank: 2, last_accessed: 1000}, {path: "/line" + nl + "break", rank: 3, last_accessed: 1000}, {path: "#hash/path", rank: 4, last_accessed: 1000}, {path: "/bs" + bs + "slash", rank: 5, last_accessed: 1000}]}
    set did_export to app_zoxide_core.export_database(db, exported, {})
    expect did_export.ok to be yes
    set raw to files.read(exported)
    expect text.contains(raw, bs + "|") to be yes
    expect text.contains(raw, bs + "n") to be yes
    expect text.contains(raw, bs + "#") to be yes
    expect text.contains(raw, bs + bs) to be yes
    expect length(text.split(raw, nl)) to be 5
    set imported to app_zoxide_core.import_database(exported, {db: target, now: 2000})
    expect imported.ok to be yes
    expect imported.imported to be 5
    set loaded to app_zoxide_core.load_database(target)
    expect loaded.ok to be yes
    expect length(loaded.db.entries) to be 5
    for each original in db.entries
        set found to app_zoxide_core.zx_find_entry(loaded.db.entries, original.path)
        expect found is not nothing to be yes
        expect found.rank to be original.rank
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
    set empty to app_zoxide_core.zx_empty_db(0)
    expect app_zoxide_core.save_database(empty, "tests", {merge: no, now: 1000}).ok to be no
    expect app_zoxide_core.save_database(empty, "tests/modules", {merge: no, now: 1000}).ok to be no
    expect app_zoxide_core.save_database(empty, "/dev/null", {merge: no, now: 1000}).ok to be no
    expect app_zoxide_core.load_database("tests").ok to be no
    expect app_zoxide_core.load_database("tests/modules").ok to be no
    expect app_zoxide_core.load_database("/dev/null").ok to be no
    expect app_zoxide_core.export_database(empty, "tests", {}).ok to be no
    expect app_zoxide_core.export_database(empty, "tests/modules", {}).ok to be no
    expect app_zoxide_core.open_database("tests", {now: 1000}).ok to be no
    expect app_zoxide_core.open_database("tests/modules", {now: 1000}).ok to be no
    expect app_zoxide_core.add_visit(empty, "/work" + bytes.text([0]) + "x", 1000, {}).ok to be no
    expect app_zoxide_core.zx_sensitive_path("/proc/self/stat") to be yes
    expect app_zoxide_core.zx_sensitive_path("/sys/kernel") to be yes
end
test "open database reports migration recovery and doctor rebuild persistence failures"
    import app_zoxide_core
    set bs to bytes.text([92])
    set legacy to "tests/.zx_adv_mig.db"
    set corrupt to "tests/.zx_adv_rec.db"
    set doctor_db to "tests/.zx_adv_doc.db"
    for each cleanup_path in [legacy, legacy + ".bak", legacy + ".lock", corrupt, corrupt + ".bak", corrupt + ".lock", doctor_db, doctor_db + ".bak", doctor_db + ".lock"]
        if files.exists(cleanup_path) then
            files.delete(cleanup_path)
        end
    end
    set live_pid to app_zoxide_core.zx_current_pid()
    set live_payload to json.stringify({pid: live_pid, token: "held-token", created: floor(time.now().seconds)})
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
    set hook to app_zoxide_core.build_shell_hook("bash", {exclusions: ["/tmp/*", "$(touch /tmp/pwn)"]})
    expect hook.ok to be yes
    expect text.contains(hook.script, "--db '") to be yes
    expect text.contains(hook.script, ".zoxide.db'") to be yes
    expect text.contains(hook.script, "'zoxide'") to be yes
    expect text.contains(hook.script, "--exclude '$(touch /tmp/pwn)'") to be yes
    for each bad_command in ["zoxide; rm -rf /", "zoxide $(id)", "zoxide`id`", "zoxide --flag", "zoxide" + bytes.text([10]) + "id", ""]
        expect app_zoxide_core.build_shell_hook("bash", {command: bad_command}).ok to be no
    end
    set explicit to app_zoxide_core.build_shell_hook("fish", {db: "tests/.zx_adv_hook.db", command: "my-zoxide"})
    expect explicit.ok to be yes
    expect text.contains(explicit.script, "'my-zoxide'") to be yes
    expect text.contains(explicit.script, "--db '") to be yes
    expect text.contains(explicit.script, "/tests/.zx_adv_hook.db'") to be yes
    set fish_quote to app_zoxide_core.zx_shell_quote("it's" + bytes.text([92]) + "x", "fish")
    expect text.contains(fish_quote, "\\'") to be yes
    expect text.contains(fish_quote, bytes.text([92]) + bytes.text([92])) to be yes
    expect app_zoxide_core.build_shell_hook("bash", {db: "/dev/null"}).ok to be no
    set init to app_zoxide_core.main(["--db", "tests/.zx_adv_hook.db", "--command", "my-zoxide", "init", "zsh"])
    expect init.ok to be yes
    expect text.contains(init.output, "'my-zoxide'") to be yes
    expect text.contains(init.output, "--db '") to be yes
    expect text.contains(init.output, "/tests/.zx_adv_hook.db'") to be yes
    set bad_init to app_zoxide_core.main(["--command", "zoxide;id", "init", "bash"])
    expect bad_init.ok to be no
    expect bad_init.exit_code to be 2
    expect text.contains(bad_init.message, "unsafe") to be yes
end
test "exclusions are bounded and reject unsafe regex and symlink files"
    import app_zoxide_core
    set many_file to "tests/.zx_adv_many_excludes.txt"
    if files.exists(many_file) then
        files.delete(many_file)
    end
    expect app_zoxide_core.zx_regex_pattern_safe("(a+)+$") to be no
    expect app_zoxide_core.zx_regex_pattern_safe("a++") to be no
    expect app_zoxide_core.zx_regex_pattern_safe("(a){1,2}") to be yes
    expect app_zoxide_core.zx_regex_pattern_safe("^/work$") to be yes
    expect app_zoxide_core.is_excluded("/work/safe", ["(a+)+$"]) to be no
    expect app_zoxide_core.is_excluded("/work/safe", ["^/work"]) to be yes
    set symlink_result to app_zoxide_core.zx_load_exclusions({exclude_files: ["tests/modules"]})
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
