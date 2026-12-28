test "hardening: malformed compaction epochs are rejected as corrupt records"
    import AppKv
    set path to "tests/.app_kv_hardening_gen.wal"
    if files.exists(path) then
        files.delete(path)
    end
    set bad_gens to ["bogus", -1, 2.5]
    for each bad_gen in bad_gens
        files.write(path, AppKv.format_record({v: 1, op: "put", seq: 1, key: "a", value: "1", gen: bad_gen}))
        set checked to AppKv.check_store(path)
        expect checked.ok to be yes
        expect checked.records to be 0
        expect checked.dropped to be 1
        expect checked.needs_repair to be yes
        set opened to AppKv.open_store(path)
        expect opened.ok to be yes
        expect opened.repaired to be yes
        expect opened.records to be 0
        expect opened.dropped to be 1
        expect AppKv.key_exists(opened.state, "a") to be no
        expect files.read(path) to be ""
    end

    files.write(path, AppKv.format_record({v: 1, op: "put", seq: 1, key: "a", value: "1"}))
    set absent to AppKv.check_store(path)
    expect absent.needs_repair to be no
    expect absent.records to be 1
    files.write(path, AppKv.format_record({v: 1, op: "put", seq: 1, key: "a", value: "1", gen: nothing}))
    set nullable to AppKv.check_store(path)
    expect nullable.needs_repair to be no
    expect nullable.records to be 1

    set first to AppKv.format_record({v: 1, op: "put", seq: 1, key: "a", value: "1", gen: 0})
    set bad_tail to AppKv.format_record({v: 1, op: "put", seq: 2, key: "b", value: "2", gen: -9})
    files.write(path, first + bad_tail)
    set partial to AppKv.open_store(path)
    expect partial.repaired to be yes
    expect partial.dropped to be 1
    expect AppKv.get(partial.state, "a").value to be "1"
    expect AppKv.key_exists(partial.state, "b") to be no
    expect files.read(path) to be first
    files.delete(path)
end
test "hardening: backup and restore reject internal temporary path collisions"
    import AppKv
    set path to "tests/.app_kv_hardening_alias.wal"
    set backup_path to "tests/.app_kv_hardening_alias.bak"
    set restore_path to "tests/.app_kv_hardening_alias_restore.wal"
    if files.exists(path) then
        files.delete(path)
    end
    if files.exists(backup_path) then
        files.delete(backup_path)
    end
    if files.exists(restore_path) then
        files.delete(restore_path)
    end
    if files.exists(path + ".tmp") then
        files.delete(path + ".tmp")
    end
    if files.exists(path + ".compact") then
        files.delete(path + ".compact")
    end
    set state to AppKv.open_store(path).state
    set state to AppKv.put(state, "a", "1").state
    set live_text to files.read(path)
    set temp_backup to AppKv.backup(state, path + ".tmp")
    expect temp_backup.ok to be no
    expect contains(temp_backup.message, "differ") to be yes
    set compact_backup to AppKv.backup(state, path + ".compact")
    expect compact_backup.ok to be no
    expect AppKv.backup(state, "./" + path + ".tmp").ok to be no
    expect files.exists(path + ".tmp") to be no
    expect files.exists(path + ".compact") to be no
    expect files.read(path) to be live_text

    expect AppKv.backup(state, backup_path).ok to be yes
    expect AppKv.restore(backup_path, backup_path).ok to be no
    expect AppKv.restore(path + ".tmp", path).ok to be no
    expect AppKv.restore(path + ".compact", path).ok to be no
    expect files.read(path) to be live_text
    set restored to AppKv.restore(backup_path, restore_path)
    expect restored.ok to be yes
    expect AppKv.get(restored.state, "a").value to be "1"
    files.delete(path)
    files.delete(backup_path)
    files.delete(restore_path)
end
test "hardening: delete append and rename edge cases keep sequences consistent"
    import AppKv
    set path to "tests/.app_kv_hardening_ops.wal"
    if files.exists(path) then
        files.delete(path)
    end
    set state to AppKv.open_store(path).state
    set missing to AppKv.delete(state, "absent")
    expect missing.ok to be yes
    expect missing.existed to be no
    expect missing.state.next_seq to be 2
    expect AppKv.key_exists(missing.state, "absent") to be no

    set created to AppKv.append_value(missing.state, "log", "")
    expect created.ok to be yes
    expect created.existed to be no
    expect created.value to be ""
    set appended to AppKv.append_value(created.state, "log", "x")
    expect appended.existed to be yes
    expect appended.value to be "x"
    set unchanged to AppKv.append_value(appended.state, "log", "")
    expect unchanged.value to be "x"

    set with_target to AppKv.put(unchanged.state, "target", "old").state
    set renamed to AppKv.rename_key(with_target, "log", "target")
    expect renamed.ok to be yes
    expect renamed.state.records to be with_target.records + 1
    expect AppKv.get(renamed.state, "target").value to be "x"
    expect AppKv.key_exists(renamed.state, "log") to be no
    set same to AppKv.rename_key(renamed.state, "target", "target")
    expect same.ok to be yes
    expect same.state.next_seq to be renamed.state.next_seq

    expect AppKv.put(renamed.state, "", "value").ok to be no
    expect AppKv.put(renamed.state, "   ", "value").ok to be no
    expect AppKv.put(renamed.state, 5, "value").ok to be no
    expect AppKv.put(renamed.state, "key", 5).ok to be no
    expect AppKv.delete(renamed.state, "").ok to be no
    set unicode to AppKv.put(renamed.state, "héllo", "wörld").state
    set spaced to AppKv.put(unicode, " spaced key ", "kept").state
    set reopened to AppKv.open_store(path)
    expect AppKv.get(reopened.state, "target").value to be "x"
    expect AppKv.get(reopened.state, "héllo").value to be "wörld"
    expect AppKv.get(reopened.state, " spaced key ").value to be "kept"
    files.delete(path)
end
test "hardening: snapshot and version boundaries are clamped and validated"
    import AppKv
    set path to "tests/.app_kv_hardening_snapshot.wal"
    if files.exists(path) then
        files.delete(path)
    end
    set state to AppKv.open_store(path).state
    set state to AppKv.put(state, "k", "old").state
    set tx to AppKv.begin_transaction(state).tx
    set tx to AppKv.tx_put(tx, "k", "new1").tx
    set tx to AppKv.tx_put(tx, "k", "new2").tx
    set tx to AppKv.tx_put(tx, "other", "v").tx
    set committed to AppKv.commit(tx)
    expect committed.ok to be yes
    expect committed.applied to be 3
    set state to committed.state
    expect length(AppKv.version_list(state, "k")) to be 3
    expect AppKv.version_list(state, "") to be []

    set at_one to AppKv.snapshot_at(state, 1)
    expect at_one.ok to be yes
    expect at_one.snapshot.seq to be 1
    expect AppKv.snapshot_get(at_one.snapshot, "k").value to be "old"
    expect AppKv.snapshot_has(at_one.snapshot, "other") to be no
    set at_two to AppKv.snapshot_at(state, 2)
    expect at_two.snapshot.seq to be 2
    expect AppKv.snapshot_get(at_two.snapshot, "k").value to be "new2"
    expect AppKv.snapshot_get(at_two.snapshot, "other").value to be "v"
    set at_zero to AppKv.snapshot_at(state, 0)
    expect at_zero.snapshot.seq to be 0
    expect length(at_zero.snapshot.entries.entries) to be 0
    expect AppKv.snapshot_at(state, -5).snapshot.seq to be 0
    expect AppKv.snapshot_at(state, 999).snapshot.seq to be 2
    expect AppKv.snapshot_at(state, 1.5).ok to be no
    expect AppKv.snapshot_at(state, "one").ok to be no
    expect AppKv.snapshot_scan(at_two.snapshot, 5) to be []
    expect AppKv.snapshot_get(at_two.snapshot, "").ok to be no
    expect AppKv.snapshot_has(at_two.snapshot, "") to be no
    set summary to AppKv.snapshot_stats(at_two.snapshot)
    expect summary.ok to be yes
    expect summary.keys to be 2
    files.delete(path)
end
test "hardening: WAL integrity handles BOM-only duplicate sequences and bad versions"
    import AppKv
    set path to "tests/.app_kv_hardening_wal.wal"
    if files.exists(path) then
        files.delete(path)
    end
    files.write(path, "\uFEFF")
    set bom_check to AppKv.check_store(path)
    expect bom_check.ok to be yes
    expect bom_check.records to be 0
    expect bom_check.normalized to be yes
    expect bom_check.needs_repair to be yes
    expect AppKv.check_store(path).needs_repair to be yes
    expect files.read(path) to be "\uFEFF"
    set bom_opened to AppKv.open_store(path)
    expect bom_opened.repaired to be yes
    expect bom_opened.records to be 0
    expect files.read(path) to be ""

    set first to AppKv.format_record({v: 1, op: "put", seq: 1, key: "a", value: "1", gen: 0})
    set duplicate to AppKv.format_record({v: 1, op: "put", seq: 1, key: "b", value: "2", gen: 0})
    files.write(path, first + duplicate)
    set dup_check to AppKv.check_store(path)
    expect dup_check.records to be 1
    expect dup_check.dropped to be 1
    expect dup_check.needs_repair to be yes
    set dup_opened to AppKv.open_store(path)
    expect AppKv.get(dup_opened.state, "a").value to be "1"
    expect AppKv.key_exists(dup_opened.state, "b") to be no

    set unsupported to AppKv.format_record({v: 2, op: "put", seq: 1, key: "a", value: "1", gen: 0})
    files.write(path, unsupported)
    expect AppKv.check_store(path).dropped to be 1
    set zero to AppKv.format_record({v: 1, op: "put", seq: 0, key: "a", value: "1", gen: 0})
    files.write(path, zero)
    expect AppKv.check_store(path).dropped to be 1
    set empty to AppKv.format_record({v: 1, op: "put", seq: 1, key: "a", value: "1", gen: 0})
    files.write(path, "")
    set empty_check to AppKv.check_store(path)
    expect empty_check.exists to be yes
    expect empty_check.records to be 0
    expect empty_check.needs_repair to be no
    expect AppKv.open_store(path).repaired to be no
    files.write(path, "\n")
    set newline_check to AppKv.check_store(path)
    expect newline_check.records to be 0
    expect newline_check.terminated to be yes
    expect newline_check.needs_repair to be no
    expect AppKv.open_store(path).repaired to be no
    files.delete(path)
end
test "hardening: CLI covers read-only commands malformed arguments and aliases"
    import AppKv
    set path to "tests/.app_kv_hardening_cli.wal"
    if files.exists(path) then
        files.delete(path)
    end
    expect AppKv.run_command(path, []).ok to be no
    expect contains(AppKv.run_command(path, ["help"]).output, "app-kv") to be yes
    expect AppKv.run_command(path, ["--help"]).output to be AppKv.usage()
    expect AppKv.run_command(path, ["-h"]).ok to be yes
    expect AppKv.run_command(path, ["-v"]).output to be AppKv.version()
    set check to AppKv.run_command(path, ["check"])
    expect check.ok to be yes
    expect contains(check.output, "exists: no") to be yes
    expect contains(check.output, "needs_repair: no") to be yes
    expect contains(AppKv.run_command(path, ["lock-info"]).output, "locked: no") to be yes
    expect AppKv.run_command(path, ["backup-info"]).ok to be no
    expect AppKv.run_command(path, ["backup-info", "tests/.hardening_missing.bak"]).ok to be no
    expect AppKv.run_command(path, ["restore"]).ok to be no
    expect AppKv.run_command(path, ["restore", "tests/.hardening_missing.bak"]).ok to be no
    expect contains(AppKv.run_command(path, ["recover"]).output, "records: 0") to be yes
    expect AppKv.run_command(path, ["getat", "a", "x"]).ok to be no
    expect contains(AppKv.run_command(path, ["getat", "a", "x"]).message, "number") to be yes
    expect contains(AppKv.run_command(path, ["getat", "a", "1.5"]).message, "whole") to be yes
    expect contains(AppKv.run_command(path, ["getat", "a", "-2"]).message, "sequence 0") to be yes
    expect AppKv.run_command(path, ["versions", ""]).output to be "No versions."
    expect AppKv.run_command(path, ["keys", "zzz"]).output to be "No keys."
    expect AppKv.run_command(path, ["scan", "zzz"]).output to be "No entries."
    expect AppKv.run_command(path, ["list", "zzz"]).output to be "No entries."
    expect AppKv.run_command(path, ["count", "zzz"]).output to be "0"
    expect AppKv.run_command(path, ["compact"]).output to be "Compacted 0 records to 0."

    expect AppKv.run_command(path, ["set", "s", "one"]).output to be "Stored s."
    expect AppKv.run_command(path, ["exists", "s"]).output to be "yes"
    expect AppKv.run_command(path, ["del", "absent"]).output to be "Key not found: absent."
    expect AppKv.run_command(path, ["remove", "s"]).output to be "Deleted s."
    expect AppKv.run_command(path, ["put", "a", "1"]).output to be "Stored a."
    expect AppKv.run_command(path, ["move", "a", "b"]).output to be "Renamed a to b."
    expect contains(AppKv.run_command(path, ["info"]).output, "bytes:") to be yes
    expect AppKv.run_command(path, ["wat"]).ok to be no
    files.delete(path)
end
test "hardening: writer lease rejects malformed payloads and invalid paths"
    import AppKv
    set path to "tests/.app_kv_hardening_lock.wal"
    set lock_path to path + ".lock"
    if files.exists(path) then
        files.delete(path)
    end
    if files.exists(lock_path) then
        files.delete(lock_path)
    end
    set pid to AppKv.current_pid("/proc")
    expect pid > 0 to be yes
    expect AppKv.lock_valid(nothing) to be no
    expect AppKv.lock_valid({pid: pid, session: "s", beats: -1}) to be no
    expect AppKv.lock_valid({pid: pid, session: "s", heartbeat: "x"}) to be no
    expect AppKv.lock_valid({pid: pid, session: "s", app: "other"}) to be no
    expect AppKv.lock_valid({pid: pid, session: "s", app: ""}) to be yes
    expect AppKv.read_lock(5).ok to be no
    expect AppKv.read_lock("").ok to be no
    expect AppKv.read_lock(lock_path).ok to be no
    expect AppKv.lock_status(5, "/proc").ok to be no
    expect AppKv.lock_status("", "/proc").ok to be no
    expect AppKv.default_lock_path("") to be ""
    expect AppKv.default_lock_path(5) to be ""
    expect AppKv.acquire_lock("", pid, "s", "/proc").ok to be no
    expect AppKv.acquire_lock(lock_path, 0, "s", "/proc").ok to be no
    expect AppKv.acquire_lock(lock_path, 1.5, "s", "/proc").ok to be no
    expect AppKv.acquire_lock(lock_path, pid, "", "/proc").ok to be no
    expect files.exists(lock_path) to be no

    expect AppKv.release_lock(lock_path, pid).ok to be yes
    set foreign to {pid: 999999, session: "other", app: "app-kv", version: "0.1.0", started_epoch: 0, heartbeat: 0, beats: 0}
    files.write(lock_path, json.stringify(foreign) + "\n")
    expect AppKv.release_lock(lock_path, pid).ok to be no
    expect files.exists(lock_path) to be yes
    files.write(lock_path, "not json\n")
    expect AppKv.release_lock(lock_path, pid).ok to be no
    expect files.exists(lock_path) to be yes
    files.delete(lock_path)
    if files.exists(path) then
        files.delete(path)
    end
end
test "hardening: transaction conflicts cover delete and rename write sets"
    import AppKv
    set path to "tests/.app_kv_hardening_conflict.wal"
    if files.exists(path) then
        files.delete(path)
    end
    set base to AppKv.open_store(path).state
    set base to AppKv.put(base, "a", "1").state
    set base to AppKv.put(base, "b", "2").state

    set stale_put to AppKv.begin_transaction(base).tx
    set stale_put to AppKv.tx_put(stale_put, "a", "mine").tx
    set stale_delete to AppKv.begin_transaction(base).tx
    set stale_delete to AppKv.tx_delete(stale_delete, "a").tx
    set stale_rename to AppKv.begin_transaction(base).tx
    set stale_rename to AppKv.tx_rename(stale_rename, "b", "c").tx

    set advanced to AppKv.put(base, "a", "changed").state
    expect AppKv.get(advanced, "a").value to be "changed"
    set put_conflict to AppKv.commit(stale_put)
    expect put_conflict.ok to be no
    expect put_conflict.conflict to be yes
    expect contains(put_conflict.message, "Write conflict") to be yes
    set delete_conflict to AppKv.commit(stale_delete)
    expect delete_conflict.ok to be no
    expect delete_conflict.conflict to be yes
    set advanced to AppKv.put(advanced, "c", "external").state
    set rename_conflict to AppKv.commit(stale_rename)
    expect rename_conflict.ok to be no
    expect rename_conflict.conflict to be yes
    expect contains(rename_conflict.message, "c") to be yes
    expect AppKv.get(AppKv.open_store(path).state, "a").value to be "changed"
    expect AppKv.get(AppKv.open_store(path).state, "c").value to be "external"

    set fresh to AppKv.begin_transaction(advanced).tx
    set fresh to AppKv.tx_put(fresh, "b", "updated").tx
    set fresh_commit to AppKv.commit(fresh)
    expect fresh_commit.ok to be yes
    expect fresh_commit.conflict to be no
    expect AppKv.get(fresh_commit.state, "b").value to be "updated"
    files.delete(path)
end
