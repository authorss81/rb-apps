test "slice8: CLI versions renders history and command aliases stay complete"
    import AppKv
    set path to "tests/.app_kv_slice8_cli.wal"
    set backup_path to "tests/.app_kv_slice8_cli.bak"
    if files.exists(path) then
        files.delete(path)
    end
    if files.exists(backup_path) then
        files.delete(backup_path)
    end
    expect AppKv.run_command(path, ["set", "a", "1"]).ok to be yes
    expect AppKv.run_command(path, ["put", "a", "2"]).ok to be yes
    expect AppKv.run_command(path, ["delete", "a"]).ok to be yes
    expect AppKv.run_command(path, ["put", "b", "3"]).ok to be yes

    set versions to AppKv.run_command(path, ["versions", "a"])
    expect versions.ok to be yes
    expect versions.output to be "1 put 1\n2 put 2\n3 delete"
    expect versions.changed to be no
    expect AppKv.run_command(path, ["versions"]).ok to be no
    expect AppKv.run_command(path, ["versions", "missing"]).output to be "No versions."
    expect AppKv.run_command(path, ["get-at", "b", "4"]).output to be "3"
    expect AppKv.run_command(path, ["getat", "missing", "4"]).ok to be no

    expect AppKv.run_command(path, ["txn", "--put", "onlykey"]).ok to be no
    expect contains(AppKv.run_command(path, ["txn", "--put", "onlykey"]).message, "needs a key and a value") to be yes
    expect AppKv.run_command(path, ["transaction", "--delete"]).ok to be no
    expect contains(AppKv.run_command(path, ["txn", "--bogus", "x"]).message, "Unknown transaction option") to be yes
    set committed to AppKv.run_command(path, ["transaction", "--put", "c", "4", "--delete", "b"])
    expect committed.ok to be yes
    expect committed.output to be "Committed 2 operation(s)."
    expect AppKv.run_command(path, ["exists", "c"]).output to be "yes"

    set created to AppKv.run_command(path, ["backup", backup_path])
    expect created.ok to be yes
    expect contains(created.output, "records to") to be yes
    set info to AppKv.run_command(path, ["inspect-backup", backup_path])
    expect info.ok to be yes
    expect contains(info.output, "records:") to be yes
    expect contains(info.output, "checksum:") to be yes
    expect AppKv.run_command(path, ["verify"]).ok to be yes
    expect contains(AppKv.run_command(path, ["check"]).output, "needs_repair: no") to be yes
    files.delete(path)
    files.delete(backup_path)
end
test "slice8: snapshot and transaction helpers reject invalid boundaries"
    import AppKv
    set path to "tests/.app_kv_slice8_tx.wal"
    if files.exists(path) then
        files.delete(path)
    end
    set state to AppKv.open_store(path).state
    set state to AppKv.put(state, "a", "1").state
    set state to AppKv.put(state, "b", "2").state

    expect AppKv.snapshot_at(state, "nope").ok to be no
    expect AppKv.snapshot_at(state, 1.5).ok to be no
    set low to AppKv.snapshot_at(state, -7)
    expect low.ok to be yes
    expect low.snapshot.seq to be 0
    expect length(low.snapshot.entries.entries) to be 0
    set high to AppKv.snapshot_at(state, 999)
    expect high.ok to be yes
    expect high.snapshot.seq to be 2
    expect AppKv.snapshot_get(high.snapshot, "").ok to be no
    expect AppKv.snapshot_has(high.snapshot, "") to be no
    expect AppKv.snapshot_get(high.snapshot, "missing").found to be no
    expect AppKv.snapshot_scan(high.snapshot, 5) to be []
    expect length(AppKv.snapshot_scan(high.snapshot, "")) to be 2
    expect AppKv.snapshot_key_list(high.snapshot) to be ["a", "b"]
    expect AppKv.snapshot_entry_list(high.snapshot)[1].value to be "2"
    set summary to AppKv.snapshot_stats(high.snapshot)
    expect summary.ok to be yes
    expect summary.keys to be 2
    expect summary.path to be path
    expect summary.created >= 0 to be yes
    set made to AppKv.make_snapshot(state, 0)
    expect made.ok to be yes
    expect length(made.snapshot.entries.entries) to be 0

    set tx to AppKv.begin_transaction(state).tx
    expect AppKv.tx_get(tx, "").ok to be no
    expect AppKv.tx_has(tx, "") to be no
    expect AppKv.tx_scan(tx, 5) to be []
    expect AppKv.tx_keys(tx) to be ["a", "b"]
    expect AppKv.tx_entries(tx)[0].key to be "a"
    expect AppKv.tx_put(tx, "a", 5).ok to be no
    expect AppKv.tx_delete(tx, "").ok to be no
    expect AppKv.tx_append(tx, "", "x").ok to be no
    expect AppKv.tx_append(tx, "a", 5).ok to be no
    set appended to AppKv.tx_append(tx, "missing", "x")
    expect appended.ok to be yes
    expect appended.existed to be no
    expect AppKv.tx_effective(appended.tx, "missing").value to be "x"
    set renamed to AppKv.tx_rename(appended.tx, "missing", "renamed")
    expect renamed.ok to be yes
    expect renamed.existed to be yes
    set same to AppKv.tx_rename(renamed.tx, "renamed", "renamed")
    expect same.ok to be yes
    expect same.tx.ops is renamed.tx.ops to be yes
    expect AppKv.tx_rename(tx, "a", "").ok to be no
    expect AppKv.tx_rename(tx, "missing", "x").ok to be no
    set deleted to AppKv.tx_delete(tx, "a")
    expect AppKv.tx_rename(deleted.tx, "a", "z").ok to be no
    set rolled to AppKv.rollback(tx)
    expect rolled.ok to be yes
    expect rolled.state.path to be path
    set empty_commit to AppKv.commit(tx)
    expect empty_commit.ok to be yes
    expect empty_commit.applied to be 0
    expect empty_commit.conflict to be no
    expect empty_commit.state.next_seq to be state.next_seq
    files.delete(path)
end
test "slice8: transactions detect a same-length replacement of the WAL"
    import AppKv
    set path to "tests/.app_kv_slice8_replaced.wal"
    if files.exists(path) then
        files.delete(path)
    end
    set state to AppKv.open_store(path).state
    set state to AppKv.put(state, "a", "1").state
    set state to AppKv.put(state, "b", "2").state
    set tx to AppKv.begin_transaction(state).tx
    set tx to AppKv.tx_put(tx, "c", "3").tx

    set replacement to AppKv.format_record({v: 1, op: "put", seq: 1, key: "x", value: "9", gen: 0}) + AppKv.format_record({v: 1, op: "put", seq: 2, key: "y", value: "8", gen: 0})
    files.write(path, replacement)
    set committed to AppKv.commit(tx)
    expect committed.ok to be no
    expect committed.conflict to be yes
    expect contains(committed.message, "history changed") to be yes
    expect files.read(path) to be replacement
    set reopened to AppKv.open_store(path)
    expect reopened.ok to be yes
    expect reopened.records to be 2
    expect AppKv.get(reopened.state, "x").value to be "9"
    expect AppKv.get(reopened.state, "y").value to be "8"
    expect AppKv.key_exists(reopened.state, "c") to be no
    files.delete(path)
end
test "slice8: lease heartbeat and release failure paths are validated"
    import AppKv
    set path to "tests/.app_kv_slice8_lock.wal"
    set lock_path to path + ".lock"
    if files.exists(path) then
        files.delete(path)
    end
    if files.exists(lock_path) then
        files.delete(lock_path)
    end
    set pid to AppKv.current_pid("/proc")
    expect pid > 0 to be yes

    expect AppKv.heartbeat_lock(5, pid, "s").ok to be no
    expect AppKv.heartbeat_lock("", pid, "s").ok to be no
    expect AppKv.heartbeat_lock(lock_path, 0, "s").ok to be no
    expect AppKv.heartbeat_lock(lock_path, 1.5, "s").ok to be no
    expect AppKv.heartbeat_lock(lock_path, pid, "").ok to be no
    set missing to AppKv.heartbeat_lock(lock_path, pid, "s")
    expect missing.ok to be yes
    expect missing.refreshed to be no
    expect missing.owner to be nothing

    set session to AppKv.new_session(pid)
    set acquired to AppKv.acquire_lock(lock_path, pid, session, "/proc")
    expect acquired.ok to be yes
    expect acquired.acquired to be yes
    expect acquired.stale to be no
    set wrong to AppKv.heartbeat_lock(lock_path, pid, "other-session")
    expect wrong.ok to be no
    expect wrong.refreshed to be no
    set beats to AppKv.read_lock(lock_path).owner.beats
    set refreshed to AppKv.heartbeat_lock(lock_path, pid, session)
    expect refreshed.ok to be yes
    expect refreshed.refreshed to be yes
    expect refreshed.owner.beats to be beats + 1

    expect AppKv.release_lock_session(lock_path, 0, session).ok to be no
    expect AppKv.release_lock_session(lock_path, 1.5, session).ok to be no
    expect AppKv.release_lock_session(lock_path, pid, "").ok to be no
    set foreign to AppKv.release_lock_session(lock_path, pid, "other-session")
    expect foreign.ok to be no
    expect foreign.released to be no
    expect files.exists(lock_path) to be yes
    set released to AppKv.release_lock_session(lock_path, pid, session)
    expect released.ok to be yes
    expect released.released to be yes
    expect files.exists(lock_path) to be no
    set again to AppKv.release_lock_session(lock_path, pid, session)
    expect again.ok to be yes
    expect again.released to be no

    expect AppKv.acquire_lock_aged(lock_path, pid, session, "/proc", -1).ok to be no
    expect AppKv.acquire_lock_aged(lock_path, pid, session, "/proc", 1.5).ok to be no
    expect AppKv.acquire_lock_aged(lock_path, pid, session, "/proc", "x").ok to be no
    files.write(lock_path, "garbage\n")
    set malformed to AppKv.lock_status(lock_path, "/proc")
    expect malformed.ok to be yes
    expect malformed.locked to be yes
    expect malformed.stale to be yes
    expect malformed.owner to be nothing
    files.delete(lock_path)
    if files.exists(path) then
        files.delete(path)
    end
end
test "slice8: WAL persistence edge cases and restore safety"
    import AppKv
    set path to "tests/.app_kv_slice8_persist.wal"
    set backup_path to "tests/.app_kv_slice8_persist.bak"
    set target to "tests/.app_kv_slice8_persist_target.wal"
    if files.exists(path) then
        files.delete(path)
    end
    if files.exists(backup_path) then
        files.delete(backup_path)
    end
    if files.exists(target) then
        files.delete(target)
    end

    set first to AppKv.format_record({v: 1, op: "put", seq: 1, key: "a", value: "1", gen: 0})
    set second to AppKv.format_record({v: 1, op: "put", seq: 2, key: "b", value: "2", gen: 0})
    files.write(path, first + "\n" + second)
    set blanked to AppKv.open_store(path)
    expect blanked.ok to be yes
    expect blanked.repaired to be no
    expect blanked.records to be 2
    expect AppKv.get(blanked.state, "b").value to be "2"
    files.write(path, first + first)
    set checked to AppKv.check_store(path)
    expect checked.ok to be yes
    expect checked.records to be 1
    expect checked.dropped to be 1
    expect checked.needs_repair to be yes
    set before to files.read(path)
    expect AppKv.check_store(path).needs_repair to be yes
    expect files.read(path) to be before
    set repaired to AppKv.open_store(path)
    expect repaired.ok to be yes
    expect repaired.repaired to be yes
    expect repaired.records to be 1
    expect files.read(path) to be first

    set state to AppKv.open_store(path).state
    set state to AppKv.put(state, "k", "v").state
    set created to AppKv.backup(state, backup_path)
    expect created.ok to be yes
    set target_state to AppKv.open_store(target).state
    set target_state to AppKv.put(target_state, "keep", "me").state
    expect AppKv.restore("tests/.app_kv_slice8_missing.bak", target).ok to be no
    expect AppKv.get(AppKv.open_store(target).state, "keep").value to be "me"
    expect AppKv.restore(5, target).ok to be no
    expect AppKv.restore(backup_path, 5).ok to be no
    expect AppKv.restore(backup_path, "").ok to be no
    set restored to AppKv.restore(backup_path, target)
    expect restored.ok to be yes
    expect AppKv.get(restored.state, "k").value to be "v"
    expect AppKv.key_exists(restored.state, "keep") to be no
    files.delete(path)
    files.delete(backup_path)
    files.delete(target)
end
test "slice8: helper boundaries cover paths headers and backup inputs"
    import AppKv
    expect AppKv.same_history([], []) to be yes
    expect AppKv.same_history(nothing, []) to be no
    expect AppKv.same_history([1], nothing) to be no
    expect AppKv.same_history([1], [1, 2]) to be no
    expect AppKv.same_history([{a: 1}], [{a: 1}]) to be yes
    expect AppKv.same_history([{a: 1}], [{a: 2}]) to be no
    expect AppKv.normalize_path("") to be "."
    expect AppKv.normalize_path("/a//b/../c/") to be "/a/c"
    expect AppKv.normalize_path("../../x") to be "../../x"
    expect AppKv.paths_alias("a/", "./a") to be yes
    expect AppKv.paths_alias("/a/../b", "b") to be no
    set split to AppKv.split_header("\nbody")
    expect split.header_text to be ""
    expect split.body to be "body"
    set empty_split to AppKv.split_header("")
    expect empty_split.header_text to be ""
    expect empty_split.body to be ""
    expect AppKv.format_entry({key: "", value: ""}) to be " = "

    set empty to AppKv.empty_state("tests/.app_kv_slice8_header.wal")
    set header to AppKv.backup_header(empty, "")
    expect header.format to be "app-kv-backup"
    expect header.v to be 1
    expect header.seq to be 0
    expect header.records to be 0
    expect header.keys to be 0
    expect header.source to be "tests/.app_kv_slice8_header.wal"
    expect header.created >= 0 to be yes
    expect header.body_sha256 to be hash_sha256("")

    expect AppKv.read_backup(5).ok to be no
    expect AppKv.read_backup("").ok to be no
    expect AppKv.read_backup("tests/.app_kv_slice8_missing.bak").ok to be no
    expect AppKv.backup_info(5).ok to be no
    expect AppKv.backup_info("").ok to be no
    expect AppKv.backup(empty, 5).ok to be no
    expect AppKv.backup(empty, "").ok to be no
end
