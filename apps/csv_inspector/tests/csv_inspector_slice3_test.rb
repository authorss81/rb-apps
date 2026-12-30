test "slice3: snapshot save normalizes cells and ragged rows before load"
    import CsvInspector
    import uuid
    set prefix to "csv_inspector_slice3_norm_" + text.replace(uuid.generate(), "-", "")
    for each name in path.list("tests")
        if starts_with(name, prefix) then
            files.delete(path.join("tests", name))
        end
    end
    set path to "tests/" + prefix + ".json"
    set table to {headers: ["a", ""], rows: [[1], [2, 3, 4]]}
    set saved to CsvInspector.save_snapshot_unkeyed(path, table, {})
    expect saved.ok to be yes
    set loaded to CsvInspector.load_snapshot_unkeyed(path)
    expect loaded.ok to be yes
    expect loaded.table.headers to be ["a", "column_2", "column_3"]
    expect loaded.table.rows[0] to be ["1", "", ""]
    expect loaded.table.rows[1] to be ["2", "3", "4"]
    for each name in path.list("tests")
        if starts_with(name, prefix) then
            files.delete(path.join("tests", name))
        end
    end
end

test "slice3: snapshot validation rejects malformed shapes and widths"
    import CsvInspector
    import uuid
    set path to "tests/csv_inspector_slice3_shape_" + text.replace(uuid.generate(), "-", "") + ".json"
    if files.exists(path) then
        files.delete(path)
    end
    set bad_tables to [
        {headers: ["a", "b"], rows: [["1"]]},
        {headers: ["a"], rows: [["1", "2"]]},
        {headers: ["a"], rows: [[1]]},
        {headers: [1], rows: [["1"]]},
        {headers: [""], rows: [["1"]]}
    ]
    for each bad_table in bad_tables
        set payload to {version: 1, app: "csv_inspector", table: bad_table}
        files.write(path, CsvInspector.format_snapshot_unkeyed(payload))
        set loaded to CsvInspector.load_snapshot_unkeyed(path)
        expect loaded.ok to be no
        expect contains(loaded.message, "valid") to be yes
    end
    set good_table to {headers: ["a"], rows: [["1"]]}
    set good_payload to {version: 1, app: "csv_inspector", source_hash: hash_sha256(json.stringify(good_table)), table: good_table}
    files.write(path, CsvInspector.format_snapshot_unkeyed(good_payload))
    expect CsvInspector.load_snapshot_unkeyed(path).ok to be yes
    files.delete(path)
end

test "slice3: saving over a corrupt main keeps the last known good backup"
    import CsvInspector
    import uuid
    set prefix to "csv_inspector_slice3_backup_guard_" + text.replace(uuid.generate(), "-", "")
    for each name in path.list("tests")
        if starts_with(name, prefix) then
            files.delete(path.join("tests", name))
        end
    end
    set path to "tests/" + prefix + ".json"
    set first to CsvInspector.parse("a\n1\n")
    set second to CsvInspector.parse("a\n2\n")
    set third to CsvInspector.parse("a\n3\n")
    expect CsvInspector.save_snapshot_unkeyed(path, first, {}).ok to be yes
    expect CsvInspector.save_snapshot_unkeyed(path, second, {}).ok to be yes
    set corrupt to "0000000000000000000000000000000000000000000000000000000000000000 {\"app\": \"csv_inspector\", \"table\": {}}\n"
    files.write(path, corrupt)
    expect CsvInspector.save_snapshot_unkeyed(path, third, {}).ok to be yes
    expect CsvInspector.load_snapshot_unkeyed(path).table.rows[0] to be ["3"]
    set backup to CsvInspector.load_snapshot_unkeyed(path + ".bak")
    expect backup.ok to be yes
    expect backup.table.rows[0] to be ["1"]
    for each name in path.list("tests")
        if starts_with(name, prefix) then
            files.delete(path.join("tests", name))
        end
    end
end

test "slice3: no-backup keeps an existing backup instead of rotating it"
    import CsvInspector
    import uuid
    set prefix to "csv_inspector_slice3_no_backup_" + text.replace(uuid.generate(), "-", "")
    for each name in path.list("tests")
        if starts_with(name, prefix) then
            files.delete(path.join("tests", name))
        end
    end
    set path to "tests/" + prefix + ".json"
    expect CsvInspector.save_snapshot_unkeyed(path, CsvInspector.parse("a\n1\n"), {}).ok to be yes
    expect CsvInspector.save_snapshot_unkeyed(path, CsvInspector.parse("a\n2\n"), {}).ok to be yes
    set backup_before to files.read(path + ".bak")
    expect CsvInspector.save_snapshot_unkeyed(path, CsvInspector.parse("a\n3\n"), {backup: no}).ok to be yes
    expect CsvInspector.load_snapshot_unkeyed(path).table.rows[0] to be ["3"]
    expect files.read(path + ".bak") to be backup_before
    expect CsvInspector.load_snapshot_unkeyed(path + ".bak").table.rows[0] to be ["1"]
    expect CsvInspector.backup_wanted({no_backup: yes}) to be no
    expect CsvInspector.backup_wanted({no_backup: no}) to be yes
    expect CsvInspector.backup_wanted(nothing) to be yes
    for each name in path.list("tests")
        if starts_with(name, prefix) then
            files.delete(path.join("tests", name))
        end
    end
end

test "slice3: quarantine names stay unique when the base path is occupied"
    import CsvInspector
    import uuid
    set prefix to "csv_inspector_slice3_quarantine_" + text.replace(uuid.generate(), "-", "")
    for each name in path.list("tests")
        if starts_with(name, prefix) then
            files.delete(path.join("tests", name))
        end
    end
    set base to "tests/" + prefix + ".corrupt"
    set first to CsvInspector.unique_quarantine_path(base)
    expect first to be base
    files.write(first, "")
    set second to CsvInspector.unique_quarantine_path(base)
    expect second is not first to be yes
    expect starts_with(second, base) to be yes
    files.write(second, "")
    set third to CsvInspector.unique_quarantine_path(base)
    expect third is not first to be yes
    expect third is not second to be yes
    files.write(third, "")
    set path to "tests/" + prefix + ".json"
    files.write(path, CsvInspector.format_snapshot_unkeyed({version: 1, app: "csv_inspector", table: {headers: [], rows: []}}))
    set moved to CsvInspector.quarantine_snapshot(path)
    expect moved is not "" to be yes
    expect files.exists(path) to be no
    expect files.exists(moved) to be yes
    files.write(path, CsvInspector.format_snapshot_unkeyed({version: 1, app: "csv_inspector", table: {headers: [], rows: []}}))
    set moved_again to CsvInspector.quarantine_snapshot(path)
    expect moved_again is not "" to be yes
    expect moved_again is not moved to be yes
    for each name in path.list("tests")
        if starts_with(name, prefix) then
            files.delete(path.join("tests", name))
        end
    end
end

test "slice3: failed snapshot and lock writes clean up temporary files"
    import CsvInspector
    import uuid
    set fixture to "tests/fixtures/symlink-temp"
    for each name in path.list("tests/fixtures")
        if starts_with(name, "symlink-temp.write.") or starts_with(name, "symlink-temp.backup.") or starts_with(name, "symlink-temp.lock.") then
            files.delete(path.join("tests/fixtures", name))
        end
    end
    set saved to CsvInspector.save_snapshot_unkeyed(fixture, CsvInspector.parse("a\n1\n"), {})
    expect saved.ok to be no
    expect contains(saved.message, "cannot write snapshot") to be yes
    set acquired to CsvInspector.acquire_lock(fixture, CsvInspector.current_pid(), "session", "/proc")
    expect acquired.ok to be no
    expect acquired.acquired to be no
    set leftovers to []
    for each name in path.list("tests/fixtures")
        if starts_with(name, "symlink-temp.write.") or starts_with(name, "symlink-temp.backup.") or starts_with(name, "symlink-temp.lock.") then
            append("leftovers", name)
        end
    end
    expect leftovers to be []
    expect files.exists(fixture) to be yes
    for each name in path.list("tests/fixtures")
        if starts_with(name, "symlink-temp.write.") or starts_with(name, "symlink-temp.backup.") or starts_with(name, "symlink-temp.lock.") then
            files.delete(path.join("tests/fixtures", name))
        end
    end
end

test "slice3: lock wait times out on a live owner and reclaims a stale one"
    import CsvInspector
    import uuid
    set lock_path to "tests/csv_inspector_slice3_wait_" + text.replace(uuid.generate(), "-", "") + ".lock"
    if files.exists(lock_path) then
        files.delete(lock_path)
    end
    set pid to CsvInspector.current_pid()
    expect pid > 0 to be yes
    set first to CsvInspector.acquire_lock(lock_path, pid, "owner", "/proc")
    expect first.acquired to be yes
    set waited to CsvInspector.acquire_lock_wait(lock_path, pid + 1, "waiter", "/proc", 0.06, 0.01)
    expect waited.acquired to be no
    expect contains(waited.message, "already running") to be yes
    expect contains(waited.message, "waited") to be yes
    expect CsvInspector.release_lock(lock_path, pid).ok to be yes
    set stale_owner to CsvInspector.acquire_lock(lock_path, 999999999, "dead", "/proc")
    expect stale_owner.acquired to be yes
    set reclaimed to CsvInspector.acquire_lock_wait(lock_path, pid, "live", "/proc", 0.06, 0.01)
    expect reclaimed.acquired to be yes
    expect reclaimed.stale to be yes
    expect CsvInspector.release_lock(lock_path, pid).ok to be yes
    expect CsvInspector.acquire_lock_wait(lock_path, pid, "live", "/proc", 0, 0.01).acquired to be yes
    expect CsvInspector.release_lock(lock_path, pid).ok to be yes
    if files.exists(lock_path) then
        files.delete(lock_path)
    end
end

test "slice3: cli exposes lock timeout poll no-backup and asc"
    import CsvInspector
    import uuid
    set parsed to CsvInspector.parse_arguments(["x.csv", "--no-backup", "--lock-timeout", "0.2", "--lock-poll=0.01", "--asc"])
    expect parsed.error is nothing to be yes
    expect parsed.options.no_backup to be yes
    expect parsed.options.lock_timeout to be 0.2
    expect parsed.options.lock_poll to be 0.01
    expect parsed.options.descending to be no
    set negated to CsvInspector.parse_arguments(["x.csv", "--lock-timeout=-1", "--lock-poll=-2", "--backup"])
    expect negated.options.lock_timeout to be 0
    expect negated.options.lock_poll to be 0.05
    expect negated.options.no_backup to be no
    expect CsvInspector.parse_arguments(["x.csv", "--lock-timeout"]).error to be "--lock-timeout needs a number."
    expect CsvInspector.parse_arguments(["x.csv", "--lock-poll"]).error to be "--lock-poll needs a number."
    set help to CsvInspector.usage()
    expect contains(help, "--lock-timeout") to be yes
    expect contains(help, "--lock-poll") to be yes
    expect contains(help, "--no-backup") to be yes
    expect contains(help, "--asc") to be yes
end

test "slice3: run_cli records options in snapshots and honors lock waiting"
    import CsvInspector
    import uuid
    set prefix to "csv_inspector_slice3_cli_" + text.replace(uuid.generate(), "-", "")
    for each name in path.list("tests")
        if starts_with(name, prefix) then
            files.delete(path.join("tests", name))
        end
    end
    set csv_path to "tests/" + prefix + ".csv"
    set snapshot_path to "tests/" + prefix + ".json"
    files.write(csv_path, "name,age\nAlice,30\nBob,25\n")
    set saved to CsvInspector.run_cli(["--allow-unkeyed-snapshot", csv_path, "--sort", "age", "--desc", "--save", snapshot_path, "--count"])
    expect saved.ok to be yes
    expect saved.output to be "2"
    set payload to CsvInspector.load_snapshot_unkeyed(snapshot_path).payload
    expect payload.options.sort_column to be "age"
    expect payload.options.descending to be yes
    expect payload.options.count_only to be yes
    expect payload.options.output to be "text"
    expect CsvInspector.run_cli(["--allow-unkeyed-snapshot", csv_path, "--save", snapshot_path]).ok to be yes
    set backup_before to files.read(snapshot_path + ".bak")
    expect CsvInspector.run_cli(["--allow-unkeyed-snapshot", csv_path, "--save", snapshot_path, "--no-backup"]).ok to be yes
    expect files.read(snapshot_path + ".bak") to be backup_before
    set lock_path to snapshot_path + ".lock"
    files.write(lock_path, json.stringify({pid: 1, session: "other", app: "csv_inspector", version: "0.3.0"}) + "\n")
    set blocked to CsvInspector.run_cli(["--allow-unkeyed-snapshot", csv_path, "--save", snapshot_path, "--lock", lock_path, "--lock-timeout", "0.03", "--lock-poll", "0.01", "--count"])
    expect blocked.ok to be no
    expect contains(blocked.message, "already running") to be yes
    if files.exists(lock_path) then
        files.delete(lock_path)
    end
    set unlocked to CsvInspector.run_cli(["--allow-unkeyed-snapshot", csv_path, "--save", snapshot_path, "--lock-timeout", "0.03", "--lock-poll", "0.01", "--count"])
    expect unlocked.ok to be yes
    expect files.exists(snapshot_path + ".lock") to be no
    for each name in path.list("tests")
        if starts_with(name, prefix) then
            files.delete(path.join("tests", name))
        end
    end
end
