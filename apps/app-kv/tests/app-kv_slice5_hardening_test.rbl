test "slice5: lock payloads process ids sessions and close_store are validated"
    import AppKv
    set pid to AppKv.current_pid("/proc")
    expect pid > 0 to be yes
    expect AppKv.default_path() to be ".app-kv.wal"
    expect AppKv.default_lock_path("   ") to be ""
    expect AppKv.default_lock_path("data.wal") to be "data.wal.lock"
    expect AppKv.pid_alive(pid, "/proc") to be yes
    expect AppKv.pid_alive(0, "/proc") to be no
    expect AppKv.pid_alive(pid, "tests/.app_kv_no_such_proc_root") to be no
    set session to AppKv.new_session(pid)
    expect is_text(session) to be yes
    expect trim(session) is not "" to be yes
    set payload to AppKv.lock_payload(pid, session)
    expect AppKv.lock_valid(payload) to be yes
    expect payload.pid to be pid
    expect payload.session to be session
    expect payload.beats to be 0
    expect AppKv.lock_valid({pid: pid, session: "s", beats: 1.5}) to be no
    expect AppKv.lock_valid({pid: pid, session: "s", heartbeat: 1.5}) to be no
    expect AppKv.lock_valid({pid: pid, session: "s", started_epoch: -1}) to be no
    expect AppKv.lock_valid({pid: pid, session: "s", started_epoch: 1.5}) to be no
    expect AppKv.lock_valid({pid: pid, session: "s", started_epoch: "now"}) to be no
    expect AppKv.lock_valid({pid: pid, session: "s", version: 5}) to be no
    expect AppKv.lock_valid({pid: pid, session: "s", version: ""}) to be yes
    set state to AppKv.empty_state("tests/.app_kv_slice5_close.wal")
    set closed to AppKv.close_store(state)
    expect closed.ok to be yes
    expect closed.state.path to be state.path
    if files.exists("tests/.app_kv_slice5_close.wal") then
        files.delete("tests/.app_kv_slice5_close.wal")
    end
end
test "slice5: deterministic helper functions handle malformed and boundary inputs"
    import AppKv
    expect AppKv.value_or(5, 9) to be 5
    expect AppKv.value_or("five", 9) to be 9
    expect AppKv.field_or({a: 1}, "a", 9) to be 1
    expect AppKv.field_or({a: nothing}, "a", 9) to be 9
    expect AppKv.field_or({a: 1}, "b", 9) to be 9
    expect AppKv.field_or("not a record", "a", 9) to be 9
    expect AppKv.is_key(" spaced ") to be yes
    expect AppKv.is_key("   ") to be no
    expect AppKv.is_key(5) to be no
    expect AppKv.list_contains(["a", "b"], "b") to be yes
    expect AppKv.list_contains(["a", "b"], "c") to be no
    expect AppKv.list_add_unique(["a"], "a") to be ["a"]
    expect AppKv.list_add_unique(["a"], "b") to be ["a", "b"]
    expect AppKv.write_keys([{key: "a"}, {key: "b"}, {key: "a"}]) to be ["a", "b"]
    expect AppKv.normalize_path("a/./b/../c") to be "a/c"
    expect AppKv.normalize_path(5) to be ""
    expect AppKv.paths_alias("a/./b", "a/b") to be yes
    expect AppKv.paths_alias("a", "b") to be no
    expect AppKv.strip_bom("\uFEFFhello") to be "hello"
    expect AppKv.strip_bom(5) to be ""
    expect AppKv.normalize_line("abc\r") to be "abc"
    expect AppKv.normalize_line(5) to be ""
    expect AppKv.format_entry({key: "a", value: "1"}) to be "a = 1"
    set split to AppKv.split_header("header\nbody")
    expect split.header_text to be "header"
    expect split.body to be "body"
    set no_split to AppKv.split_header("header")
    expect no_split.header_text to be "header"
    expect no_split.body to be ""

    set entries to AppKv.empty_entries()
    expect length(entries.entries) to be 0
    set entries to AppKv.put_entry(entries, "b", "2")
    set entries to AppKv.put_entry(entries, "a", "1")
    expect AppKv.lookup(entries, "a").found to be yes
    expect AppKv.lookup(entries, "a").value to be "1"
    expect AppKv.lookup(entries, "z").found to be no
    expect AppKv.sorted_keys(entries) to be ["a", "b"]
    expect AppKv.sorted_entries(entries)[0].key to be "a"
    expect AppKv.sorted_entries(entries)[1].value to be "2"
    expect AppKv.delete_entry(entries, "a").entries[0][0] to be "b"
    set applied to AppKv.apply_op(entries, {op: "delete", key: "a"})
    expect AppKv.lookup(applied, "a").found to be no
    set batch to {op: "batch", seq: 1, ops: [{op: "put", key: "c", value: "3"}, {op: "delete", key: "b"}]}
    set batched to AppKv.apply_record(entries, batch)
    expect AppKv.lookup(batched, "b").found to be no
    expect AppKv.lookup(batched, "c").value to be "3"

    set versions to AppKv.empty_versions()
    expect length(versions.entries) to be 0
    set versions to AppKv.version_add(versions, "a", {seq: 1, op: "put", value: "1"})
    set versions to AppKv.versions_apply_op(versions, {op: "delete", key: "a"}, 2)
    expect length(AppKv.versions_of(versions, "a")) to be 2
    expect AppKv.latest_seq(versions, "a") to be 2
    expect AppKv.latest_seq(versions, "missing") to be 0
    expect AppKv.entries_at(versions, 1).entries[0][1] to be "1"
    expect length(AppKv.entries_at(versions, 2).entries) to be 0
    expect length(AppKv.entries_at(versions, 0).entries) to be 0

    expect AppKv.record_valid({v: 1, op: "put", seq: 1, key: "a", value: "1", gen: 0}).ok to be yes
    expect AppKv.record_valid({v: 1, op: "put", seq: 1, key: "", value: "1"}).ok to be no
    expect AppKv.record_valid({v: 1, op: "batch", seq: 1, ops: [{op: "wat"}]}).ok to be no
    expect AppKv.op_valid(nothing).ok to be no
    expect AppKv.op_valid({op: "put", key: "a", value: "1"}).ok to be yes
    expect AppKv.op_valid({op: "delete", key: "a"}).ok to be yes
    expect AppKv.op_valid({op: "move", key: "a"}).ok to be no
    expect AppKv.ops_valid("not a list").ok to be no
    expect AppKv.ops_valid([{op: "delete", key: "a"}]).ok to be yes

    set state to AppKv.empty_state("tests/.app_kv_slice5_helpers.wal")
    set snapshot_result to AppKv.make_snapshot(state, 0)
    expect snapshot_result.ok to be yes
    expect snapshot_result.snapshot.seq to be 0
    expect AppKv.snapshot_key_list(snapshot_result.snapshot) to be []
    expect AppKv.snapshot_entry_list(snapshot_result.snapshot) to be []
    expect AppKv.snapshot_stats(snapshot_result.snapshot).keys to be 0
    set header to AppKv.backup_header(state, "body")
    expect header.format to be "app-kv-backup"
    expect header.body_sha256 to be hash_sha256("body")
    set failure to AppKv.backup_failure("broken")
    expect failure.ok to be no
    expect failure.message to be "broken"
    expect length(failure.records) to be 0
    set bad_command to AppKv.command_error("bad")
    expect bad_command.ok to be no
    expect bad_command.changed to be no
    set good_command to AppKv.command_success("ok", yes)
    expect good_command.ok to be yes
    expect good_command.changed to be yes
    expect AppKv.validate_command_arguments("put", ["a", "1"]).ok to be yes
    expect AppKv.validate_command_arguments("put", ["a"]).ok to be no
    expect AppKv.validate_command_arguments("rename", ["a"]).ok to be no
    expect AppKv.validate_command_arguments("wat", []).ok to be no
    set parsed_txn to AppKv.parse_txn_args(["--put", "a", "1", "--delete", "b"])
    expect parsed_txn.ok to be yes
    expect length(parsed_txn.ops) to be 2
    expect AppKv.parse_txn_args(["--put", "a"]).ok to be no
    expect AppKv.parse_txn_args(["--delete"]).ok to be no
    expect AppKv.parse_txn_args(["--wat"]).ok to be no
    expect AppKv.parse_lock_age("5").value to be 5
    expect AppKv.parse_lock_age("-1").ok to be no
    expect AppKv.parse_lock_age("1.5").ok to be no
    expect AppKv.parse_lock_age("soon").ok to be no
end
test "slice5: rewrite backup and compact remove temporary files after rename failures"
    import AppKv
    set directory to "tests"
    set temporary_paths to ["tests.tmp", "tests.compact"]
    for each temporary in temporary_paths
        if files.exists(temporary) then
            files.delete(temporary)
        end
    end
    set path to "tests/.app_kv_slice5_cleanup.wal"
    if files.exists(path) then
        files.delete(path)
    end
    set state to AppKv.open_store(path).state
    set state to AppKv.put(state, "a", "1").state
    set failed_backup to AppKv.backup(state, directory)
    expect failed_backup.ok to be no
    expect contains(failed_backup.message, "Cannot write backup") to be yes
    expect files.exists("tests.tmp") to be no
    expect files.exists(directory) to be yes
    set failed_rewrite to AppKv.rewrite_wal(directory, ["a record"])
    expect failed_rewrite.ok to be no
    expect files.exists("tests.tmp") to be no
    expect files.exists(directory) to be yes
    set failed_compact to AppKv.compact(AppKv.empty_state(directory))
    expect failed_compact.ok to be no
    expect contains(failed_compact.message, "Cannot compact store") to be yes
    expect files.exists("tests.compact") to be no
    expect files.exists(directory) to be yes
    files.delete(path)
end
test "slice5: backup manifests reject invalid creation times counts and sequences"
    import AppKv
    set path to "tests/.app_kv_slice5_manifest.wal"
    set backup_path to "tests/.app_kv_slice5_manifest.bak"
    if files.exists(path) then
        files.delete(path)
    end
    if files.exists(backup_path) then
        files.delete(backup_path)
    end
    set body to AppKv.format_record({v: 1, op: "put", seq: 1, key: "a", value: "1", gen: 0})
    set valid to {format: "app-kv-backup", v: 1, source: path, seq: 1, records: 1, keys: 1, created: 0, body_sha256: hash_sha256(body)}
    files.write(backup_path, json.stringify(valid) + "\n" + body)
    expect AppKv.read_backup(backup_path).ok to be yes
    set bad_creations to [-1, 1.5, "now", nothing]
    for each bad_created in bad_creations
        set header to {format: "app-kv-backup", v: 1, source: path, seq: 1, records: 1, keys: 1, created: bad_created, body_sha256: hash_sha256(body)}
        files.write(backup_path, json.stringify(header) + "\n" + body)
        set read to AppKv.read_backup(backup_path)
        expect read.ok to be no
        expect contains(read.message, "creation time") to be yes
    end
    set negative_seq to {format: "app-kv-backup", v: 1, source: path, seq: -1, records: 1, keys: 1, created: 0, body_sha256: hash_sha256(body)}
    files.write(backup_path, json.stringify(negative_seq) + "\n" + body)
    expect contains(AppKv.read_backup(backup_path).message, "sequence") to be yes
    set negative_records to {format: "app-kv-backup", v: 1, source: path, seq: 1, records: -1, keys: 1, created: 0, body_sha256: hash_sha256(body)}
    files.write(backup_path, json.stringify(negative_records) + "\n" + body)
    expect contains(AppKv.read_backup(backup_path).message, "record count") to be yes
    set negative_keys to {format: "app-kv-backup", v: 1, source: path, seq: 1, records: 1, keys: -1, created: 0, body_sha256: hash_sha256(body)}
    files.write(backup_path, json.stringify(negative_keys) + "\n" + body)
    expect contains(AppKv.read_backup(backup_path).message, "key count") to be yes
    files.delete(backup_path)
end
test "slice5: global option parsing rejects empty attached and separated store paths"
    import AppKv
    set attached to AppKv.parse_store_args(["--db=", "keys"])
    expect attached.ok to be no
    expect attached.message to be "--db needs a path."
    set attached_short to AppKv.parse_store_args(["-f=", "keys"])
    expect attached_short.ok to be no
    expect attached_short.message to be "--db needs a path."
    set blank_attached to AppKv.parse_store_args(["--db=   ", "keys"])
    expect blank_attached.ok to be no
    set separated to AppKv.parse_store_args(["--db", "", "keys"])
    expect separated.ok to be no
    expect separated.message to be "--db needs a path."
    set blank_separated to AppKv.parse_store_args(["-f", "   ", "keys"])
    expect blank_separated.ok to be no
    set valid to AppKv.parse_store_args(["--db=data.wal", "keys"])
    expect valid.ok to be yes
    expect valid.path to be "data.wal"
end
test "slice5: aged lease acquisition and CLI aliases are complete"
    import AppKv
    set path to "tests/.app_kv_slice5_alias.wal"
    set lock_path to path + ".lock"
    set backup_path to "tests/.app_kv_slice5_alias.bak"
    for each cleanup_path in [path, lock_path, backup_path]
        if files.exists(cleanup_path) then
            files.delete(cleanup_path)
        end
    end
    set pid to AppKv.current_pid("/proc")
    set acquired to AppKv.acquire_lock_aged(lock_path, pid, "aged-session", "/proc", 0)
    expect acquired.ok to be yes
    expect acquired.acquired to be yes
    expect AppKv.release_lock_session(lock_path, pid, "aged-session").ok to be yes
    set dead_owner to {pid: 999999, session: "dead", app: "app-kv", version: "0.1.0", started_epoch: 0, heartbeat: 0, beats: 0}
    files.write(lock_path, json.stringify(dead_owner) + "\n")
    set reclaimed to AppKv.acquire_lock_aged(lock_path, pid, "reclaimer", "/proc", 0)
    expect reclaimed.ok to be yes
    expect reclaimed.stale to be yes
    expect AppKv.release_lock_session(lock_path, pid, "reclaimer").ok to be yes
    set state to AppKv.open_store(path).state
    set state to AppKv.put(state, "a", "1").state
    expect AppKv.backup(state, backup_path).ok to be yes
    set verify to AppKv.run_command(path, ["verify"])
    expect verify.ok to be yes
    expect contains(verify.output, "needs_repair: no") to be yes
    set inspected to AppKv.run_command(path, ["inspect-backup", backup_path])
    expect inspected.ok to be yes
    expect contains(inspected.output, "records: 1") to be yes
    set lock_info to AppKv.run_command(path, ["lock", lock_path])
    expect lock_info.ok to be yes
    expect contains(lock_info.output, "locked: no") to be yes
    set transaction to AppKv.run_command(path, ["transaction", "--put", "b", "2", "--delete", "a"])
    expect transaction.ok to be yes
    expect transaction.output to be "Committed 2 operation(s)."
    expect AppKv.run_command(path, ["get", "b"]).output to be "2"
    expect AppKv.run_command(path, ["get", "a"]).ok to be no
    expect AppKv.run_command(path, ["count", "b"]).output to be "1"
    files.delete(path)
    files.delete(backup_path)
end
