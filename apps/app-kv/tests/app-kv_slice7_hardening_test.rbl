test "slice7: write_batch validates operations and preserves state on failure"
    import AppKv
    set path to "tests/.app_kv_slice7_batch.wal"
    if files.exists(path) then
        files.delete(path)
    end
    set state to AppKv.open_store(path).state
    set state to AppKv.put(state, "a", "1").state
    set before to files.read(path)

    set not_list to AppKv.write_batch(state, "nope")
    expect not_list.ok to be no
    expect not_list.applied to be 0
    expect contains(not_list.message, "not a list") to be yes
    set bad_key to AppKv.write_batch(state, [{op: "put", key: "", value: "x"}])
    expect bad_key.ok to be no
    expect bad_key.applied to be 0
    set bad_value to AppKv.write_batch(state, [{op: "put", key: "b", value: 5}])
    expect bad_value.ok to be no
    set unknown to AppKv.write_batch(state, [{op: "move", key: "a"}])
    expect unknown.ok to be no
    set not_record to AppKv.write_batch(state, [5])
    expect not_record.ok to be no
    expect files.read(path) to be before

    set empty to AppKv.write_batch(state, [])
    expect empty.ok to be yes
    expect empty.applied to be 0
    expect empty.state.next_seq to be state.next_seq
    expect files.read(path) to be before

    set written to AppKv.write_batch(state, [{op: "put", key: "b", value: "2"}, {op: "delete", key: "a"}])
    expect written.ok to be yes
    expect written.applied to be 2
    expect written.state.next_seq to be state.next_seq + 1
    expect written.state.records to be state.records + 1
    expect AppKv.get(written.state, "b").value to be "2"
    expect AppKv.key_exists(written.state, "a") to be no
    set reopened to AppKv.open_store(path)
    expect reopened.ok to be yes
    expect reopened.repaired to be no
    expect AppKv.get(reopened.state, "b").value to be "2"
    expect AppKv.key_exists(reopened.state, "a") to be no
    files.delete(path)
end
test "slice7: append_line and wal_terminated handle missing files and failures"
    import AppKv
    set path to "tests/.app_kv_slice7_append.wal"
    if files.exists(path) then
        files.delete(path)
    end
    expect AppKv.wal_terminated(path) to be yes
    files.write(path, "")
    expect AppKv.wal_terminated(path) to be yes
    files.write(path, "one\n")
    expect AppKv.wal_terminated(path) to be yes
    files.write(path, "one")
    expect AppKv.wal_terminated(path) to be no
    expect AppKv.wal_terminated(5) to be yes

    files.write(path, "")
    set first to AppKv.append_line(path, "hello\n")
    expect first.ok to be yes
    expect files.read(path) to be "hello\n"
    expect AppKv.wal_terminated(path) to be yes
    set second to AppKv.append_line(path, "tail")
    expect second.ok to be yes
    expect files.read(path) to be "hello\ntail"
    expect AppKv.wal_terminated(path) to be no
    set bad_path to AppKv.append_line(5, "x\n")
    expect bad_path.ok to be no
    set directory to AppKv.append_line("tests", "x\n")
    expect directory.ok to be no
    files.delete(path)
end
test "slice7: remove_file_quiet and unique_temp_path are safe for bad inputs"
    import AppKv
    set missing to "tests/.app_kv_slice7_missing.tmp"
    if files.exists(missing) then
        files.delete(missing)
    end
    expect AppKv.remove_file_quiet(missing) to be nothing
    expect files.exists(missing) to be no
    files.write(missing, "sentinel")
    expect AppKv.remove_file_quiet(missing) to be nothing
    expect files.exists(missing) to be no

    expect AppKv.unique_temp_path(5, "tag") to be ""
    expect AppKv.unique_temp_path("   ", "tag") to be ""
    set base to "tests/.app_kv_slice7_temp"
    set candidate to AppKv.unique_temp_path(base, "tag")
    expect is_text(candidate) to be yes
    expect starts_with(candidate, base + ".tag.") to be yes
    expect files.exists(candidate) to be no
    files.write(candidate, "temporary")
    expect files.exists(candidate) to be yes
    set next_candidate to AppKv.unique_temp_path(base, "tag")
    expect is_text(next_candidate) to be yes
    expect next_candidate is not candidate to be yes
    expect files.exists(next_candidate) to be no
    files.delete(candidate)
end
test "slice7: synchronize_state rebases when history diverges at the same sequence"
    import AppKv
    set path to "tests/.app_kv_slice7_sync.wal"
    if files.exists(path) then
        files.delete(path)
    end
    set stale to AppKv.open_store(path).state
    set stale to AppKv.put(stale, "a", "1").state
    set stale to AppKv.put(stale, "b", "2").state
    expect stale.next_seq to be 3
    set first to AppKv.format_record({v: 1, op: "put", seq: 1, key: "x", value: "9", gen: 0})
    set second to AppKv.format_record({v: 1, op: "put", seq: 2, key: "y", value: "8", gen: 0})
    files.write(path, first + second)

    set synced to AppKv.synchronize_state(stale)
    expect synced.ok to be yes
    expect synced.reconciled to be yes
    expect synced.state.next_seq to be 3
    expect AppKv.get(synced.state, "x").value to be "9"
    expect AppKv.key_exists(synced.state, "a") to be no

    set written to AppKv.put(stale, "c", "3")
    expect written.ok to be yes
    expect written.state.next_seq to be 4
    expect AppKv.get(written.state, "x").value to be "9"
    expect AppKv.get(written.state, "y").value to be "8"
    expect AppKv.get(written.state, "c").value to be "3"
    expect AppKv.key_exists(written.state, "a") to be no
    set reopened to AppKv.open_store(path)
    expect reopened.ok to be yes
    expect reopened.repaired to be no
    expect AppKv.get(reopened.state, "x").value to be "9"
    expect AppKv.get(reopened.state, "c").value to be "3"
    expect AppKv.key_exists(reopened.state, "a") to be no

    set stable to AppKv.synchronize_state(written.state)
    expect stable.ok to be yes
    expect stable.reconciled to be no
    expect stable.state.next_seq to be written.state.next_seq
    expect AppKv.synchronize_state(AppKv.empty_state(5)).ok to be no
    expect AppKv.synchronize_state(AppKv.empty_state("   ")).ok to be no
    expect AppKv.same_history([], []) to be yes
    expect AppKv.same_history([{key: "a"}], [{key: "a"}]) to be yes
    expect AppKv.same_history([{key: "a"}], [{key: "b"}]) to be no
    expect AppKv.same_history([{key: "a"}], []) to be no
    expect AppKv.same_history("not a list", []) to be no
    files.delete(path)
end
test "slice7: versions_apply_record handles puts deletes and batch history"
    import AppKv
    set versions to AppKv.empty_versions()
    set versions to AppKv.versions_apply_record(versions, {v: 1, op: "put", seq: 1, key: "k", value: "one", gen: 0})
    expect length(AppKv.versions_of(versions, "k")) to be 1
    expect AppKv.versions_of(versions, "k")[0].value to be "one"
    set versions to AppKv.versions_apply_record(versions, {v: 1, op: "delete", seq: 2, key: "k", gen: 0})
    expect length(AppKv.versions_of(versions, "k")) to be 2
    expect AppKv.versions_of(versions, "k")[1].op to be "delete"
    expect AppKv.versions_of(versions, "k")[1].value to be nothing
    set batch to {v: 1, op: "batch", seq: 3, ops: [{op: "put", key: "k", value: "three"}, {op: "put", key: "b", value: "two"}], gen: 0}
    set versions to AppKv.versions_apply_record(versions, batch)
    expect length(AppKv.versions_of(versions, "k")) to be 3
    expect AppKv.versions_of(versions, "k")[2].seq to be 3
    expect AppKv.versions_of(versions, "k")[2].value to be "three"
    expect length(AppKv.versions_of(versions, "b")) to be 1
    expect AppKv.versions_of(versions, "b")[0].seq to be 3
    expect AppKv.entries_at(versions, 1).entries[0][1] to be "one"
    expect length(AppKv.entries_at(versions, 2).entries) to be 0
    expect AppKv.entries_at(versions, 3).entries[0][1] to be "three"
end
test "slice7: tx_effective and check_conflicts cover pending and external writes"
    import AppKv
    set path to "tests/.app_kv_slice7_conflicts.wal"
    if files.exists(path) then
        files.delete(path)
    end
    set state to AppKv.open_store(path).state
    set state to AppKv.put(state, "a", "1").state
    set state to AppKv.put(state, "b", "2").state

    set tx to AppKv.begin_transaction(state).tx
    expect AppKv.tx_effective(tx, "a").found to be yes
    expect AppKv.tx_effective(tx, "a").value to be "1"
    expect AppKv.tx_effective(tx, "missing").found to be no
    set tx to AppKv.tx_put(tx, "a", "2").tx
    set tx to AppKv.tx_delete(tx, "b").tx
    set tx to AppKv.tx_put(tx, "c", "3").tx
    expect AppKv.tx_effective(tx, "a").value to be "2"
    expect AppKv.tx_effective(tx, "b").found to be no
    expect AppKv.tx_effective(tx, "b").value to be nothing
    expect AppKv.tx_effective(tx, "c").value to be "3"
    expect AppKv.check_conflicts(tx, state).conflict to be no

    set external to AppKv.put(state, "a", "external").state
    set write_conflict to AppKv.check_conflicts(tx, external)
    expect write_conflict.conflict to be yes
    expect contains(write_conflict.message, "a") to be yes

    set compacted to {path: path, entries: state.entries, versions: state.versions, history: state.history, next_seq: state.next_seq, records: state.records, repaired: no, dropped: 0, recovered: no, epoch: tx.epoch + 1}
    set epoch_conflict to AppKv.check_conflicts(tx, compacted)
    expect epoch_conflict.conflict to be yes
    expect contains(epoch_conflict.message, "compacted") to be yes

    set reset to AppKv.empty_state(path)
    set reset_conflict to AppKv.check_conflicts(tx, reset)
    expect reset_conflict.conflict to be yes
    expect contains(reset_conflict.message, "reset") to be yes

    set other to AppKv.begin_transaction(state).tx
    set other to AppKv.tx_put(other, "c", "3").tx
    expect AppKv.check_conflicts(other, external).conflict to be no
    files.delete(path)
end
test "slice7: acquire_lock_internal validates arguments and detects a live owner"
    import AppKv
    set path to "tests/.app_kv_slice7_lock.wal"
    set lock_path to path + ".lock"
    if files.exists(path) then
        files.delete(path)
    end
    if files.exists(lock_path) then
        files.delete(lock_path)
    end
    set pid to AppKv.current_pid("/proc")
    expect AppKv.acquire_lock_internal(5, pid, "s", "/proc", 0).ok to be no
    expect AppKv.acquire_lock_internal("", pid, "s", "/proc", 0).ok to be no
    expect AppKv.acquire_lock_internal(lock_path, 0, "s", "/proc", 0).ok to be no
    expect AppKv.acquire_lock_internal(lock_path, 1.5, "s", "/proc", 0).ok to be no
    expect AppKv.acquire_lock_internal(lock_path, pid, "", "/proc", 0).ok to be no
    expect AppKv.acquire_lock_internal(lock_path, pid, "s", "/proc", "soon").ok to be no
    expect AppKv.acquire_lock_internal(lock_path, pid, "s", "/proc", -1).ok to be no
    expect AppKv.acquire_lock_internal(lock_path, pid, "s", "/proc", 1.5).ok to be no
    expect files.exists(lock_path) to be no

    set acquired to AppKv.acquire_lock_internal(lock_path, pid, "direct-session", "/proc", 0)
    expect acquired.ok to be yes
    expect acquired.acquired to be yes
    expect acquired.stale to be no
    expect files.exists(lock_path) to be yes
    set owner to AppKv.read_lock(lock_path)
    expect owner.ok to be yes
    expect owner.owner.session to be "direct-session"
    set blocked to AppKv.acquire_lock_internal(lock_path, pid + 1, "other-session", "/proc", 0)
    expect blocked.ok to be no
    expect blocked.acquired to be no
    expect contains(blocked.message, "another app-kv writer") to be yes
    expect AppKv.release_lock_session(lock_path, pid, "direct-session").ok to be yes
    expect files.exists(lock_path) to be no
    if files.exists(path) then
        files.delete(path)
    end
end
test "slice7: main reports commands and failures without raising"
    import AppKv
    set path to "tests/.app_kv_slice7_main.wal"
    if files.exists(path) then
        files.delete(path)
    end
    expect AppKv.main([]) to be nothing
    expect AppKv.main(["version"]) to be nothing
    expect AppKv.main(["--db", path, "put", "k", "v"]) to be nothing
    set opened to AppKv.open_store(path)
    expect opened.ok to be yes
    expect AppKv.get(opened.state, "k").value to be "v"
    expect AppKv.main(["--db", path, "get", "missing"]) to be nothing
    expect AppKv.main(["--db=" + path, "--lock", path, "put", "k", "v"]) to be nothing
    if files.exists(path) then
        files.delete(path)
    end
end
