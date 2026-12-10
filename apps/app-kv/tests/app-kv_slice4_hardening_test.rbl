test "slice4: restore rejects target colliding with backup temp or compact paths"
    import AppKv
    set db to "tests/.app_kv_slice4_restore.wal"
    set backup_path to "tests/.app_kv_slice4_restore.bak"
    set target to "tests/.app_kv_slice4_restore_target.wal"
    if files.exists(db) then
        files.delete(db)
    end
    if files.exists(backup_path) then
        files.delete(backup_path)
    end
    if files.exists(target) then
        files.delete(target)
    end
    set state to AppKv.open_store(db).state
    set state to AppKv.put(state, "k", "v").state
    expect AppKv.backup(state, backup_path).ok to be yes
    expect AppKv.restore(backup_path, backup_path + ".tmp").ok to be no
    expect AppKv.restore(backup_path, backup_path + ".compact").ok to be no
    expect AppKv.restore(backup_path, "./" + backup_path + ".tmp").ok to be no
    set restored to AppKv.restore(backup_path, target)
    expect restored.ok to be yes
    expect AppKv.get(restored.state, "k").value to be "v"
    files.delete(db)
    files.delete(backup_path)
    files.delete(target)
end
test "slice4: read-only locked commands do not create or require lock ownership"
    import AppKv
    set db to "tests/.app_kv_slice4_lockro.wal"
    set lock_path to db + ".lock"
    if files.exists(db) then
        files.delete(db)
    end
    if files.exists(lock_path) then
        files.delete(lock_path)
    end
    set help_result to AppKv.run_command_locked(db, ["help"], lock_path, 0)
    expect help_result.ok to be yes
    expect files.exists(lock_path) to be no
    set version_result to AppKv.run_command_locked(db, ["version"], lock_path, 0)
    expect version_result.ok to be yes
    expect files.exists(lock_path) to be no
    set check_result to AppKv.run_command_locked(db, ["check"], lock_path, 0)
    expect check_result.ok to be yes
    expect contains(check_result.output, "needs_repair: no") to be yes
    expect files.exists(lock_path) to be no
    set info_result to AppKv.run_command_locked(db, ["lock-info"], lock_path, 0)
    expect info_result.ok to be yes
    expect contains(info_result.output, "locked: no") to be yes
    expect files.exists(lock_path) to be no
    set backup to "tests/.app_kv_slice4_lockro.bak"
    if files.exists(backup) then
        files.delete(backup)
    end
    set state to AppKv.open_store(db).state
    set state to AppKv.put(state, "a", "1").state
    expect AppKv.backup(state, backup).ok to be yes
    set backup_info to AppKv.run_command_locked(db, ["backup-info", backup], lock_path, 0)
    expect backup_info.ok to be yes
    expect contains(backup_info.output, "records: 1") to be yes
    expect files.exists(lock_path) to be no
    files.delete(db)
    files.delete(backup)
end
test "slice4: locked mutating command acquires and releases session lease"
    import AppKv
    set db to "tests/.app_kv_slice4_lockwrite.wal"
    set lock_path to db + ".lock"
    if files.exists(db) then
        files.delete(db)
    end
    if files.exists(lock_path) then
        files.delete(lock_path)
    end
    set put_result to AppKv.run_command_locked(db, ["put", "name", "ada"], lock_path, 0)
    expect put_result.ok to be yes
    expect files.exists(lock_path) to be no
    set get_result to AppKv.run_command_locked(db, ["get", "name"], lock_path, 0)
    expect get_result.ok to be yes
    expect get_result.output to be "ada"
    expect files.exists(lock_path) to be no
    expect AppKv.run_command_locked(db, ["put", "name", "grace"], db, 0).ok to be no
    files.delete(db)
end
test "slice4: CLI rejects malformed args and preserves store on validation errors"
    import AppKv
    set db to "tests/.app_kv_slice4_cli.wal"
    if files.exists(db) then
        files.delete(db)
    end
    set opened to AppKv.open_store(db)
    set state to AppKv.put(opened.state, "k", "v").state
    set before to files.read(db)
    expect AppKv.run_command(db, ["put", "k"]).ok to be no
    expect AppKv.run_command(db, ["append", "k"]).ok to be no
    expect AppKv.run_command(db, ["rename", "k"]).ok to be no
    expect AppKv.run_command(db, ["get"]).ok to be no
    expect AppKv.run_command(db, ["delete"]).ok to be no
    expect AppKv.run_command(db, ["has"]).ok to be no
    expect AppKv.run_command(db, ["scan"]).ok to be no
    expect AppKv.run_command(db, ["getat", "k"]).ok to be no
    expect AppKv.run_command(db, ["getat", "k", "nope"]).ok to be no
    expect AppKv.run_command(db, ["getat", "k", "1.2"]).ok to be no
    expect AppKv.run_command(db, ["versions"]).ok to be no
    expect AppKv.run_command(db, ["backup"]).ok to be no
    expect AppKv.run_command(db, ["txn", "--put", "k"]).ok to be no
    expect AppKv.run_command(db, ["txn", "--delete"]).ok to be no
    expect AppKv.run_command(db, ["txn", "--wat", "k"]).ok to be no
    expect files.read(db) to be before
    set reopened to AppKv.open_store(db)
    expect reopened.ok to be yes
    expect reopened.repaired to be no
    expect AppKv.get(reopened.state, "k").value to be "v"
    files.delete(db)
end
test "slice4: parse_store_args validates lock age and db/lock flags"
    import AppKv
    set parsed to AppKv.parse_store_args(["--db", "x.wal", "--lock", "x.lock", "--lock-stale-age", "5", "put", "a", "b"])
    expect parsed.ok to be yes
    expect parsed.path to be "x.wal"
    expect parsed.lock to be "x.lock"
    expect parsed.lock_stale_age to be 5
    expect parsed.args[0] to be "put"
    set bad_age to AppKv.parse_store_args(["--lock-stale-age", "-1", "put"])
    expect bad_age.ok to be no
    set bad_age2 to AppKv.parse_store_args(["--lock-stale-age=1.5", "put"])
    expect bad_age2.ok to be no
    set missing_db to AppKv.parse_store_args(["--db"])
    expect missing_db.ok to be no
    set missing_lock to AppKv.parse_store_args(["--lock"])
    expect missing_lock.ok to be no
    set empty_lock to AppKv.parse_store_args(["--lock=", "put"])
    expect empty_lock.ok to be no
    set no_lock to AppKv.parse_store_args(["--db=one.wal", "--lock=one.lock", "--no-lock", "keys"])
    expect no_lock.ok to be yes
    expect no_lock.lock to be nothing
    expect no_lock.args[0] to be "keys"
end
test "slice4: compact rewrites live state preserves epoch conflicts and handles corrupt input"
    import AppKv
    set db to "tests/.app_kv_slice4_compact.wal"
    if files.exists(db) then
        files.delete(db)
    end
    set state to AppKv.open_store(db).state
    set state to AppKv.put(state, "k", "v1").state
    set state to AppKv.put(state, "k", "v2").state
    set state to AppKv.put(state, "other", "x").state
    set stale_tx to AppKv.begin_transaction(state).tx
    set stale_tx to AppKv.tx_put(stale_tx, "other", "y").tx
    set compacted to AppKv.compact(state)
    expect compacted.ok to be yes
    expect compacted.before_records to be 3
    expect compacted.after_records to be 1
    set state to compacted.state
    expect AppKv.get(state, "k").value to be "v2"
    expect AppKv.get(state, "other").value to be "x"
    set snap to AppKv.snapshot(state).snapshot
    expect snap.seq to be 1
    expect snap.epoch to be 1
    expect AppKv.snapshot_get(snap, "k").value to be "v2"
    set old to AppKv.snapshot_at(state, 0)
    expect old.ok to be yes
    expect old.snapshot.seq to be 0
    expect AppKv.snapshot_get(old.snapshot, "k").found to be no
    set conflict to AppKv.commit(stale_tx)
    expect conflict.ok to be no
    expect conflict.conflict to be yes
    expect contains(conflict.message, "compacted") to be yes
    set versions to AppKv.version_list(state, "k")
    expect length(versions) to be 1
    expect versions[0].seq to be 1
    expect versions[0].value to be "v2"
    set reopened to AppKv.open_store(db)
    expect reopened.ok to be yes
    expect reopened.state.epoch to be 1
    expect AppKv.get(reopened.state, "other").value to be "x"
    files.delete(db)

    set bad to "tests/.app_kv_slice4_bad.wal"
    if files.exists(bad) then
        files.delete(bad)
    end
    files.write(bad, "not-a-record\n")
    set checked to AppKv.check_store(bad)
    expect checked.ok to be yes
    expect checked.needs_repair to be yes
    expect checked.dropped to be 1
    set repaired to AppKv.open_store(bad)
    expect repaired.ok to be yes
    expect repaired.repaired to be yes
    expect repaired.records to be 0
    files.delete(bad)
end
