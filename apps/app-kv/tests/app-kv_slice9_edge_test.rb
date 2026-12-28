test "slice9: malformed store states fail closed instead of raising"
    import AppKv
    set path to "tests/.app_kv_slice9_states.wal"
    if files.exists(path) then
        files.delete(path)
    end
    set state to AppKv.open_store(path).state
    set partial to {path: path}
    set bad_states to [5, nothing, "state", {}, partial, AppKv.empty_state(5), AppKv.empty_state("   ")]
    for each bad_state in bad_states
        expect AppKv.synchronize_state(bad_state).ok to be no
        expect AppKv.put(bad_state, "a", "1").ok to be no
        expect AppKv.delete(bad_state, "a").ok to be no
        expect AppKv.get(bad_state, "a").ok to be no
        expect AppKv.key_exists(bad_state, "a") to be no
        expect AppKv.key_list(bad_state) to be []
        expect AppKv.entry_list(bad_state) to be []
        expect AppKv.scan(bad_state, "") to be []
        expect AppKv.write_batch(bad_state, []).ok to be no
        expect AppKv.append_value(bad_state, "a", "1").ok to be no
        expect AppKv.rename_key(bad_state, "a", "b").ok to be no
        expect AppKv.make_snapshot(bad_state, 0).ok to be no
        expect AppKv.snapshot(bad_state).ok to be no
        expect AppKv.snapshot_at(bad_state, 0).ok to be no
        expect AppKv.version_list(bad_state, "a") to be []
        expect AppKv.begin_transaction(bad_state).ok to be no
        expect AppKv.compact(bad_state).ok to be no
        expect AppKv.stats(bad_state).ok to be no
        expect AppKv.close_store(bad_state).ok to be no
        expect AppKv.backup(bad_state, "tests/.app_kv_slice9_bad.bak").ok to be no
        expect AppKv.rollback(bad_state).ok to be no
        expect AppKv.commit(bad_state).ok to be no
    end
    expect files.exists("tests/.app_kv_slice9_bad.bak") to be no
    expect AppKv.synchronize_state(state).ok to be yes
    expect AppKv.stats(state).ok to be yes
    expect AppKv.close_store(state).ok to be yes
    if files.exists(path) then
        files.delete(path)
    end
end
test "slice9: malformed snapshots and transactions fail closed"
    import AppKv
    set path to "tests/.app_kv_slice9_views.wal"
    if files.exists(path) then
        files.delete(path)
    end
    set state to AppKv.open_store(path).state
    set state to AppKv.put(state, "a", "1").state
    set tx to AppKv.begin_transaction(state).tx
    set snap to AppKv.snapshot(state).snapshot
    set bad_values to [5, nothing, "view", {}]
    for each bad_value in bad_values
        expect AppKv.snapshot_get(bad_value, "a").ok to be no
        expect AppKv.snapshot_has(bad_value, "a") to be no
        expect AppKv.snapshot_key_list(bad_value) to be []
        expect AppKv.snapshot_entry_list(bad_value) to be []
        expect AppKv.snapshot_scan(bad_value, "") to be []
        expect AppKv.snapshot_stats(bad_value).ok to be no
        expect AppKv.tx_get(bad_value, "a").ok to be no
        expect AppKv.tx_has(bad_value, "a") to be no
        expect AppKv.tx_keys(bad_value) to be []
        expect AppKv.tx_entries(bad_value) to be []
        expect AppKv.tx_scan(bad_value, "") to be []
        expect AppKv.tx_put(bad_value, "a", "2").ok to be no
        expect AppKv.tx_delete(bad_value, "a").ok to be no
        expect AppKv.tx_append(bad_value, "a", "2").ok to be no
        expect AppKv.tx_rename(bad_value, "a", "b").ok to be no
        expect AppKv.tx_effective(bad_value, "a").found to be no
        expect AppKv.check_conflicts(bad_value, state).conflict to be yes
    end
    expect AppKv.make_snapshot(state, "one").ok to be no
    expect AppKv.make_snapshot(state, 1.5).ok to be no
    expect AppKv.snapshot_at(state, "one").ok to be no
    expect AppKv.snapshot_at(state, 1.5).ok to be no
    expect AppKv.check_conflicts(tx, 5).conflict to be yes
    expect AppKv.check_conflicts(tx, state).conflict to be no
    expect AppKv.snapshot_get(snap, "a").value to be "1"
    expect AppKv.tx_get(tx, "a").value to be "1"
    files.delete(path)
end
test "slice9: record and operation validation rejects every malformed shape"
    import AppKv
    expect AppKv.record_valid(nothing).ok to be no
    expect AppKv.record_valid({v: 1, op: "put", seq: 1.5, key: "a", value: "1"}).ok to be no
    expect AppKv.record_valid({v: 1, op: "put", seq: 0, key: "a", value: "1"}).ok to be no
    expect AppKv.record_valid({v: 1, op: "put", seq: "1", key: "a", value: "1"}).ok to be no
    expect AppKv.record_valid({op: "put", seq: 1, key: "a", value: "1"}).ok to be no
    expect AppKv.record_valid({v: 2, op: "put", seq: 1, key: "a", value: "1"}).ok to be no
    expect AppKv.record_valid({v: 1, seq: 1, key: "a", value: "1"}).ok to be no
    expect AppKv.record_valid({v: 1, op: "delete", seq: 1, key: "a"}).ok to be yes
    expect AppKv.record_valid({v: 1, op: "delete", seq: 1, key: " "}).ok to be no
    expect AppKv.record_valid({v: 1, op: "put", seq: 1, key: "a"}).ok to be no
    expect AppKv.record_valid({v: 1, op: "put", seq: 1, key: "a", value: 5}).ok to be no
    expect AppKv.record_valid({v: 1, op: "batch", seq: 1}).ok to be no
    expect AppKv.record_valid({v: 1, op: "batch", seq: 1, ops: [{op: "put", key: "a", value: "1"}]}).ok to be yes
    expect AppKv.op_valid({}).ok to be no
    expect AppKv.op_valid({op: "delete"}).ok to be no
    expect AppKv.op_valid({op: "put", key: " ", value: "1"}).ok to be no
    expect AppKv.op_valid({op: "put", key: "a"}).ok to be no
    expect AppKv.ops_valid({}).ok to be no
    expect AppKv.ops_valid(nothing).ok to be no

    expect AppKv.parse_record_line("").ok to be no
    expect AppKv.parse_record_line("   ").ok to be no
    expect AppKv.parse_record_line("checksum-only").ok to be no
    expect AppKv.parse_record_line(" checksum payload").ok to be no
    expect AppKv.parse_record_line(hash_sha256("not json") + " not json").ok to be no
    set invalid_record to json.stringify({v: 1, op: "put", seq: 0, key: "a", value: "1"})
    expect AppKv.parse_record_line(hash_sha256(invalid_record) + " " + invalid_record).ok to be no
    set good_record to json.stringify({v: 1, op: "put", seq: 1, key: "a", value: "1"})
    expect AppKv.parse_record_line(hash_sha256(good_record) + " " + good_record).ok to be yes
    expect AppKv.parse_record_line(hash_sha256(good_record) + " " + good_record + "tamper").ok to be no
end
test "slice9: CLI rejects blank identifiers and unreadable store paths"
    import AppKv
    set path to "tests/.app_kv_slice9_cli.wal"
    if files.exists(path) then
        files.delete(path)
    end
    expect AppKv.run_command(path, []).ok to be no
    expect AppKv.run_command(path, ["wat"]).ok to be no
    expect AppKv.run_command(path, ["backup-info"]).ok to be no
    expect AppKv.run_command(path, ["restore"]).ok to be no
    expect AppKv.run_command(path, ["help"]).ok to be yes
    expect AppKv.run_command(path, ["--help"]).ok to be yes
    expect AppKv.run_command(path, ["-h"]).ok to be yes
    expect AppKv.run_command(path, ["-v"]).output to be "0.1.0"
    expect AppKv.run_command(path, ["has", "   "]).output to be "no"
    expect AppKv.run_command(path, ["get", ""]).ok to be no
    expect AppKv.run_command(path, ["put", "", "value"]).ok to be no
    expect AppKv.run_command(path, ["append", "", "value"]).ok to be no
    expect AppKv.run_command(path, ["delete", ""]).ok to be no
    expect AppKv.run_command(path, ["rename", "", "b"]).ok to be no
    expect AppKv.run_command(path, ["rename", "a", ""]).ok to be no
    set unreadable to AppKv.run_command("tests", ["check"])
    expect unreadable.ok to be no
    expect contains(unreadable.message, "Cannot read store") to be yes
    expect files.exists(path) to be no

    expect AppKv.parse_store_args(["--db"]).ok to be no
    expect AppKv.parse_store_args(["-f"]).ok to be no
    expect AppKv.parse_store_args(["--db=", "keys"]).ok to be no
    expect AppKv.parse_store_args(["-f=", "keys"]).ok to be no
    expect AppKv.parse_store_args(["--lock-stale-age"]).ok to be no
    expect AppKv.parse_lock_age("").ok to be no
    set unknown to AppKv.parse_store_args(["--bogus", "get", "a"])
    expect unknown.ok to be yes
    expect unknown.args to be ["--bogus", "get", "a"]
    set repeated to AppKv.parse_store_args(["--no-lock", "--no-lock", "keys"])
    expect repeated.ok to be yes
    expect repeated.lock to be nothing
end
test "slice9: lease helpers recover corrupt locks and reject invalid identifiers"
    import AppKv
    set path to "tests/.app_kv_slice9_lease.wal"
    set lock_path to path + ".lock"
    if files.exists(path) then
        files.delete(path)
    end
    if files.exists(lock_path) then
        files.delete(lock_path)
    end
    set pid to AppKv.current_pid("/proc")
    expect AppKv.default_lock_path(5) to be ""
    expect AppKv.default_lock_path(nothing) to be ""
    expect AppKv.pid_alive(-1, "/proc") to be no
    expect AppKv.pid_alive(1.5, "/proc") to be no
    expect AppKv.pid_alive("pid", "/proc") to be no
    expect AppKv.read_lock(5).ok to be no
    expect AppKv.read_lock("   ").ok to be no
    expect AppKv.read_lock("tests/.app_kv_slice9_missing.lock").ok to be no
    expect AppKv.lock_status(5, "/proc").ok to be no
    expect AppKv.lock_status("tests/.app_kv_slice9_missing.lock", "/proc").locked to be no

    files.write(lock_path, "this is not json\n")
    set broken to AppKv.lock_status(lock_path, "/proc")
    expect broken.ok to be yes
    expect broken.locked to be yes
    expect broken.stale to be yes
    expect broken.owner is nothing to be yes
    set reclaimed to AppKv.acquire_lock_aged(lock_path, pid, "recovery-session", "/proc", 0)
    expect reclaimed.ok to be yes
    expect reclaimed.acquired to be yes
    expect reclaimed.stale to be yes
    expect AppKv.read_lock(lock_path).owner.session to be "recovery-session"
    expect AppKv.heartbeat_lock(lock_path, pid, "other-session").ok to be no
    expect AppKv.release_lock(lock_path, pid + 1).ok to be no
    expect files.exists(lock_path) to be yes
    expect AppKv.release_lock_session(lock_path, pid, "recovery-session").ok to be yes
    expect files.exists(lock_path) to be no

    files.write(lock_path, "still not json\n")
    expect AppKv.heartbeat_lock(lock_path, pid, "session").ok to be no
    expect AppKv.release_lock_session(lock_path, pid, "session").ok to be no
    expect files.exists(lock_path) to be yes
    expect AppKv.release_lock(lock_path, pid).ok to be no
    expect files.exists(lock_path) to be yes
    files.delete(lock_path)
    if files.exists(path) then
        files.delete(path)
    end
end
test "slice9: path helpers and manifest helpers handle boundary inputs"
    import AppKv
    expect AppKv.value_or(nothing, 7) to be 7
    expect AppKv.value_or(-2, 0) to be -2
    expect AppKv.normalize_path("/../..") to be "/"
    expect AppKv.normalize_path("./") to be "."
    expect AppKv.normalize_path("a\\b\\..\\c") to be "a/c"
    expect AppKv.paths_alias(5, "x") to be no
    expect AppKv.paths_alias(nothing, ".") to be no
    expect AppKv.strip_bom("\uFEFF") to be ""
    expect AppKv.normalize_line("\r") to be ""
    expect AppKv.format_entry({key: "héllo", value: "wörld"}) to be "héllo = wörld"
    set state to AppKv.empty_state("tests/.app_kv_slice9_header.wal")
    set header to AppKv.backup_header(state, "")
    expect header.body_sha256 to be hash_sha256("")
    expect header.records to be 0
    expect header.keys to be 0
    set failure to AppKv.backup_failure("broken")
    expect failure.ok to be no
    expect failure.records to be []
    expect length(failure.entries.entries) to be 0
    expect length(failure.versions.entries) to be 0
    set command to AppKv.command_error("bad")
    expect command.ok to be no
    expect command.output to be ""
    expect command.changed to be no
    set success to AppKv.command_success("", no)
    expect success.ok to be yes
    expect success.output to be ""
    expect success.changed to be no
end
