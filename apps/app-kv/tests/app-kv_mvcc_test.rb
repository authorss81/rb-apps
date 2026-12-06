test "mvcc snapshots keep a stable view across later writes"
    import AppKv
    set path to "tests/.app_kv_mvcc_snapshot.wal"
    if files.exists(path) then
        files.delete(path)
    end
    set state to AppKv.open_store(path).state
    set state to AppKv.put(state, "a", "1").state
    set state to AppKv.put(state, "b", "2").state
    set captured to AppKv.snapshot(state)
    expect captured.ok to be yes
    expect captured.snapshot.seq to be 2
    expect length(captured.snapshot.entries.entries) to be 2
    expect AppKv.snapshot_get(captured.snapshot, "a").value to be "1"
    expect AppKv.snapshot_has(captured.snapshot, "b") to be yes
    set state to AppKv.put(state, "a", "3").state
    set state to AppKv.delete(state, "b").state
    set state to AppKv.put(state, "c", "4").state
    expect captured.snapshot.seq to be 2
    expect AppKv.snapshot_get(captured.snapshot, "a").value to be "1"
    expect AppKv.snapshot_get(captured.snapshot, "b").value to be "2"
    expect AppKv.snapshot_has(captured.snapshot, "c") to be no
    expect AppKv.snapshot_key_list(captured.snapshot) to be ["a", "b"]
    expect length(AppKv.snapshot_scan(captured.snapshot, "")) to be 2
    expect length(AppKv.snapshot_scan(captured.snapshot, "a")) to be 1
    expect AppKv.snapshot_scan(captured.snapshot, "z") to be []
    expect AppKv.snapshot_scan(captured.snapshot, 5) to be []
    expect AppKv.snapshot_scan(captured.snapshot, nothing) to be []
    expect AppKv.snapshot_scan(captured.snapshot, ["a"]) to be []
    expect length(AppKv.snapshot_entry_list(captured.snapshot)) to be 2
    expect AppKv.snapshot_stats(captured.snapshot).keys to be 2
    expect AppKv.get(state, "a").value to be "3"
    expect AppKv.key_exists(state, "b") to be no
    expect AppKv.get(state, "c").value to be "4"
    set reopened to AppKv.open_store(path).state
    set at_two to AppKv.snapshot_at(reopened, 2)
    expect at_two.ok to be yes
    expect AppKv.snapshot_get(at_two.snapshot, "a").value to be "1"
    expect AppKv.snapshot_get(at_two.snapshot, "b").value to be "2"
    expect AppKv.snapshot_has(at_two.snapshot, "c") to be no
    set at_three to AppKv.snapshot_at(reopened, 3)
    expect AppKv.snapshot_get(at_three.snapshot, "a").value to be "3"
    expect AppKv.snapshot_has(at_three.snapshot, "b") to be yes
    set at_four to AppKv.snapshot_at(reopened, 4)
    expect AppKv.snapshot_has(at_four.snapshot, "b") to be no
    expect AppKv.snapshot_has(at_four.snapshot, "c") to be no
    set at_five to AppKv.snapshot_at(reopened, 5)
    expect AppKv.snapshot_get(at_five.snapshot, "c").value to be "4"
    set at_zero to AppKv.snapshot_at(reopened, 0)
    expect length(at_zero.snapshot.entries.entries) to be 0
    set at_negative to AppKv.snapshot_at(reopened, -5)
    expect at_negative.ok to be yes
    expect at_negative.snapshot.seq to be 0
    expect length(at_negative.snapshot.entries.entries) to be 0
    set at_future to AppKv.snapshot_at(reopened, 99)
    expect at_future.snapshot.seq to be 5
    expect AppKv.snapshot_at(reopened, 1.5).ok to be no
    expect AppKv.snapshot_at(reopened, "two").ok to be no
    expect AppKv.snapshot_get(captured.snapshot, "").ok to be no
    expect AppKv.snapshot_has(captured.snapshot, "") to be no
    files.delete(path)
end
test "transactions read a stable snapshot and reject write conflicts"
    import AppKv
    set path to "tests/.app_kv_mvcc_txn.wal"
    if files.exists(path) then
        files.delete(path)
    end
    set state to AppKv.open_store(path).state
    set state to AppKv.put(state, "counter", "1").state
    set state to AppKv.put(state, "other", "x").state
    set tx to AppKv.begin_transaction(state).tx
    expect tx.read_seq to be 2
    expect AppKv.tx_get(tx, "counter").value to be "1"
    expect AppKv.tx_has(tx, "other") to be yes
    expect AppKv.tx_keys(tx) to be ["counter", "other"]
    expect length(AppKv.tx_entries(tx)) to be 2
    expect length(AppKv.tx_scan(tx, "")) to be 2
    expect length(AppKv.tx_scan(tx, "coun")) to be 1
    expect AppKv.tx_scan(tx, "missing") to be []
    expect AppKv.tx_scan(tx, 5) to be []
    expect AppKv.tx_scan(tx, nothing) to be []
    expect AppKv.tx_scan(tx, ["counter"]) to be []
    set competing to AppKv.open_store(path).state
    set competing to AppKv.put(competing, "counter", "2").state
    expect AppKv.tx_get(tx, "counter").value to be "1"
    set tx to AppKv.tx_put(tx, "counter", "tx").tx
    set rejected to AppKv.commit(tx)
    expect rejected.ok to be no
    expect rejected.conflict to be yes
    expect rejected.applied to be 0
    expect contains(rejected.message, "conflict") to be yes
    set current to AppKv.open_store(path).state
    expect AppKv.get(current, "counter").value to be "2"
    set first to AppKv.begin_transaction(current).tx
    set concurrent to AppKv.open_store(path).state
    set concurrent to AppKv.put(concurrent, "concurrent", "yes").state
    set first to AppKv.tx_put(first, "separate", "ok").tx
    set accepted to AppKv.commit(first)
    expect accepted.ok to be yes
    expect accepted.conflict to be no
    expect accepted.applied to be 1
    expect AppKv.get(accepted.state, "concurrent").value to be "yes"
    expect AppKv.get(accepted.state, "separate").value to be "ok"
    expect AppKv.get(accepted.state, "counter").value to be "2"
    set reopened to AppKv.open_store(path).state
    expect AppKv.get(reopened, "concurrent").value to be "yes"
    expect AppKv.get(reopened, "separate").value to be "ok"
    expect AppKv.get(reopened, "counter").value to be "2"
    files.delete(path)
end
test "transactions expose versions and a read-only commit is a no-op"
    import AppKv
    set path to "tests/.app_kv_mvcc_versions.wal"
    if files.exists(path) then
        files.delete(path)
    end
    set state to AppKv.open_store(path).state
    set state to AppKv.put(state, "k", "one").state
    set state to AppKv.put(state, "k", "two").state
    set state to AppKv.delete(state, "k").state
    set versions to AppKv.version_list(state, "k")
    expect length(versions) to be 3
    expect versions[0].seq to be 1
    expect versions[0].op to be "put"
    expect versions[0].value to be "one"
    expect versions[1].value to be "two"
    expect versions[2].op to be "delete"
    expect AppKv.version_list(state, "missing") to be []
    expect AppKv.version_list(state, "") to be []
    set tx to AppKv.begin_transaction(state).tx
    set read_only to AppKv.commit(tx)
    expect read_only.ok to be yes
    expect read_only.applied to be 0
    expect AppKv.key_exists(read_only.state, "k") to be no
    files.delete(path)
end
test "compaction preserves MVCC visibility and invalidates older transactions"
    import AppKv
    set path to "tests/.app_kv_mvcc_compact.wal"
    if files.exists(path) then
        files.delete(path)
    end
    set state to AppKv.open_store(path).state
    set state to AppKv.put(state, "a", "1").state
    set state to AppKv.put(state, "b", "2").state
    set state to AppKv.put(state, "a", "3").state
    set state to AppKv.delete(state, "b").state
    set before to AppKv.snapshot_at(state, 2)
    expect AppKv.snapshot_get(before.snapshot, "a").value to be "1"
    expect AppKv.snapshot_has(before.snapshot, "b") to be yes
    set old_tx to AppKv.begin_transaction(state).tx
    set old_tx to AppKv.tx_put(old_tx, "c", "late").tx
    set compacted to AppKv.compact(state)
    expect compacted.ok to be yes
    expect compacted.state.epoch to be 1
    expect compacted.state.next_seq to be 2
    expect length(AppKv.version_list(compacted.state, "a")) to be 1
    expect AppKv.version_list(compacted.state, "a")[0].seq to be 1
    expect AppKv.version_list(compacted.state, "a")[0].value to be "3"
    expect AppKv.version_list(compacted.state, "b") to be []
    set current_snapshot to AppKv.snapshot(compacted.state)
    expect current_snapshot.snapshot.seq to be 1
    expect AppKv.snapshot_get(current_snapshot.snapshot, "a").value to be "3"
    expect AppKv.snapshot_has(current_snapshot.snapshot, "b") to be no
    set early to AppKv.snapshot_at(compacted.state, 0)
    expect length(early.snapshot.entries.entries) to be 0
    expect AppKv.snapshot_get(before.snapshot, "a").value to be "1"
    set rejected to AppKv.commit(old_tx)
    expect rejected.ok to be no
    expect rejected.conflict to be yes
    expect contains(rejected.message, "compacted") to be yes
    expect AppKv.key_exists(AppKv.open_store(path).state, "c") to be no
    set reopened to AppKv.open_store(path).state
    expect reopened.epoch to be 1
    set fresh_tx to AppKv.begin_transaction(reopened).tx
    set fresh_tx to AppKv.tx_put(fresh_tx, "d", "4").tx
    set accepted to AppKv.commit(fresh_tx)
    expect accepted.ok to be yes
    expect AppKv.get(accepted.state, "a").value to be "3"
    expect AppKv.get(accepted.state, "d").value to be "4"
    set final to AppKv.open_store(path).state
    expect final.epoch to be 1
    expect AppKv.get(final, "d").value to be "4"
    files.delete(path)
end
test "compacting an empty store keeps the persisted epoch usable"
    import AppKv
    set path to "tests/.app_kv_mvcc_empty_compact.wal"
    if files.exists(path) then
        files.delete(path)
    end
    set state to AppKv.open_store(path).state
    set state to AppKv.put(state, "a", "1").state
    set first_compaction to AppKv.compact(state)
    expect first_compaction.state.epoch to be 1
    set state to AppKv.delete(first_compaction.state, "a").state
    set old_tx to AppKv.begin_transaction(state).tx
    set old_tx to AppKv.tx_put(old_tx, "late", "value").tx
    set emptied to AppKv.compact(state)
    expect emptied.ok to be yes
    expect emptied.after_records to be 1
    expect emptied.state.epoch to be 2
    expect length(emptied.state.entries.entries) to be 0
    expect length(files.lines(path)) to be 1
    set reopened to AppKv.open_store(path).state
    expect reopened.epoch to be 2
    expect length(reopened.entries.entries) to be 0
    set rejected to AppKv.commit(old_tx)
    expect rejected.ok to be no
    expect rejected.conflict to be yes
    set fresh_tx to AppKv.begin_transaction(emptied.state).tx
    set fresh_tx to AppKv.tx_put(fresh_tx, "b", "2").tx
    set accepted to AppKv.commit(fresh_tx)
    expect accepted.ok to be yes
    expect AppKv.get(accepted.state, "b").value to be "2"
    expect AppKv.key_exists(accepted.state, "late") to be no
    set final to AppKv.open_store(path).state
    expect AppKv.get(final, "b").value to be "2"
    files.delete(path)
end
