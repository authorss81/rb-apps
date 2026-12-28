test "slice3: version and global option parsing are complete"
    import AppKv
    expect AppKv.version() to be "0.1.0"
    set version_result to AppKv.run_command("tests/.app_kv_slice3_version.wal", ["version"])
    expect version_result.ok to be yes
    expect version_result.output to be "0.1.0"
    expect AppKv.run_command("tests/.app_kv_slice3_version.wal", ["--version"]).output to be "0.1.0"
    expect files.exists("tests/.app_kv_slice3_version.wal") to be no

    set equal to AppKv.parse_store_args(["--db=a.wal", "--lock=l.lock", "--lock-stale-age=30", "get", "k"])
    expect equal.ok to be yes
    expect equal.path to be "a.wal"
    expect equal.lock to be "l.lock"
    expect equal.lock_stale_age to be 30
    expect equal.args to be ["get", "k"]

    set short to AppKv.parse_store_args(["-f=b.wal", "--no-lock", "put", "a", "1"])
    expect short.ok to be yes
    expect short.path to be "b.wal"
    expect short.lock to be nothing
    expect short.args to be ["put", "a", "1"]

    set plain to AppKv.parse_store_args(["--db", "c.wal", "--lock", "c.lock", "keys"])
    expect plain.path to be "c.wal"
    expect plain.lock to be "c.lock"
    expect plain.args to be ["keys"]

    set missing_lock to AppKv.parse_store_args(["--lock"])
    expect missing_lock.ok to be no
    expect missing_lock.message to be "--lock needs a path."
    set empty_lock to AppKv.parse_store_args(["--lock=", "keys"])
    expect empty_lock.ok to be no
    expect empty_lock.message to be "--lock needs a path."
    set bad_age to AppKv.parse_store_args(["--lock-stale-age=1.5", "keys"])
    expect bad_age.ok to be no
    expect contains(bad_age.message, "whole non-negative") to be yes
    set negative_age to AppKv.parse_store_args(["--lock-stale-age=-1", "keys"])
    expect negative_age.ok to be no
    set text_age to AppKv.parse_store_args(["--lock-stale-age=soon", "keys"])
    expect text_age.ok to be no

    set defaults to AppKv.parse_store_args(["get", "a"])
    expect defaults.ok to be yes
    expect defaults.path to be AppKv.default_path()
    expect defaults.lock to be nothing
    expect defaults.args to be ["get", "a"]
end
test "slice3: BOM and CRLF WALs are normalized during recovery"
    import AppKv
    set bom_path to "tests/.app_kv_slice3_bom.wal"
    set crlf_path to "tests/.app_kv_slice3_crlf.wal"
    if files.exists(bom_path) then
        files.delete(bom_path)
    end
    if files.exists(crlf_path) then
        files.delete(crlf_path)
    end
    set bom_record to AppKv.format_record({v: 1, op: "put", seq: 1, key: "bom", value: "ok", gen: 0})
    files.write(bom_path, "\uFEFF" + bom_record)
    set bom_opened to AppKv.open_store(bom_path)
    expect bom_opened.ok to be yes
    expect bom_opened.repaired to be yes
    expect bom_opened.records to be 1
    expect AppKv.get(bom_opened.state, "bom").value to be "ok"
    expect starts_with(files.read(bom_path), "\uFEFF") to be no
    expect files.read(bom_path) to be bom_record

    set first to trim(AppKv.format_record({v: 1, op: "put", seq: 1, key: "a", value: "1", gen: 0}))
    set second to trim(AppKv.format_record({v: 1, op: "put", seq: 2, key: "b", value: "2", gen: 0}))
    files.write(crlf_path, first + "\r\n" + second + "\r\n")
    set crlf_check to AppKv.check_store(crlf_path)
    expect crlf_check.ok to be yes
    expect crlf_check.records to be 2
    expect crlf_check.normalized to be yes
    expect crlf_check.needs_repair to be yes
    set crlf_opened to AppKv.open_store(crlf_path)
    expect crlf_opened.ok to be yes
    expect crlf_opened.repaired to be yes
    expect AppKv.get(crlf_opened.state, "a").value to be "1"
    expect AppKv.get(crlf_opened.state, "b").value to be "2"
    expect files.read(crlf_path) to be first + "\n" + second + "\n"
    files.delete(bom_path)
    files.delete(crlf_path)
end
test "slice3: check_store reports integrity without modifying the WAL"
    import AppKv
    set path to "tests/.app_kv_slice3_check.wal"
    if files.exists(path) then
        files.delete(path)
    end
    set missing to AppKv.check_store(path)
    expect missing.ok to be yes
    expect missing.exists to be no
    expect missing.records to be 0
    expect missing.needs_repair to be no
    expect AppKv.check_store(5).ok to be no
    expect AppKv.check_store("").ok to be no
    expect AppKv.check_store("   ").ok to be no

    set state to AppKv.open_store(path).state
    set state to AppKv.put(state, "a", "1").state
    set state to AppKv.put(state, "b", "2").state
    set clean to AppKv.check_store(path)
    expect clean.ok to be yes
    expect clean.exists to be yes
    expect clean.records to be 2
    expect clean.keys to be 2
    expect clean.next_seq to be 3
    expect clean.terminated to be yes
    expect clean.needs_repair to be no
    expect clean.bytes > 0 to be yes

    files.append(path, "garbage that is not a record\n")
    set corrupt_text to files.read(path)
    set corrupt to AppKv.check_store(path)
    expect corrupt.ok to be yes
    expect corrupt.records to be 2
    expect corrupt.dropped to be 1
    expect corrupt.needs_repair to be yes
    expect files.read(path) to be corrupt_text
    set cli to AppKv.run_command(path, ["check"])
    expect cli.ok to be yes
    expect cli.changed to be yes
    expect contains(cli.output, "needs_repair: yes") to be yes
    expect files.read(path) to be corrupt_text
    set repaired to AppKv.open_store(path)
    expect repaired.repaired to be yes
    expect AppKv.get(repaired.state, "a").value to be "1"
    expect AppKv.check_store(path).needs_repair to be no
    files.delete(path)
end
test "slice3: append rename count and CLI completeness"
    import AppKv
    set path to "tests/.app_kv_slice3_ops.wal"
    if files.exists(path) then
        files.delete(path)
    end
    set state to AppKv.open_store(path).state
    set created to AppKv.append_value(state, "log", "a")
    expect created.ok to be yes
    expect created.existed to be no
    expect created.value to be "a"
    set appended to AppKv.append_value(created.state, "log", "bc")
    expect appended.ok to be yes
    expect appended.existed to be yes
    expect appended.value to be "abc"
    expect AppKv.append_value(appended.state, "", "x").ok to be no
    expect AppKv.append_value(appended.state, "log", 5).ok to be no

    set renamed to AppKv.rename_key(appended.state, "log", "journal")
    expect renamed.ok to be yes
    expect renamed.existed to be yes
    expect AppKv.key_exists(renamed.state, "log") to be no
    expect AppKv.get(renamed.state, "journal").value to be "abc"
    set missing_rename to AppKv.rename_key(renamed.state, "absent", "x")
    expect missing_rename.ok to be no
    expect missing_rename.existed to be no
    set same_name to AppKv.rename_key(renamed.state, "journal", "journal")
    expect same_name.ok to be yes
    expect same_name.state.next_seq to be renamed.state.next_seq
    set with_target to AppKv.put(renamed.state, "target", "old").state
    set overwritten to AppKv.rename_key(with_target, "journal", "target")
    expect overwritten.ok to be yes
    expect AppKv.get(overwritten.state, "target").value to be "abc"
    expect AppKv.key_exists(overwritten.state, "journal") to be no

    expect AppKv.run_command(path, ["set", "s", "1"]).output to be "Stored s."
    expect AppKv.run_command(path, ["append", "s", "2"]).output to be "Appended to s."
    expect AppKv.run_command(path, ["get", "s"]).output to be "12"
    expect AppKv.run_command(path, ["exists", "s"]).output to be "yes"
    expect AppKv.run_command(path, ["count"]).output to be "2"
    expect AppKv.run_command(path, ["count", "tar"]).output to be "1"
    expect AppKv.run_command(path, ["rename", "s", "t"]).ok to be yes
    expect AppKv.run_command(path, ["get", "t"]).output to be "12"
    expect AppKv.run_command(path, ["get", "s"]).ok to be no
    expect AppKv.run_command(path, ["move", "t", "u"]).ok to be yes
    expect contains(AppKv.run_command(path, ["info"]).output, "bytes:") to be yes
    expect contains(AppKv.run_command(path, ["stats"]).output, "keys: 2") to be yes
    expect AppKv.run_command(path, ["append"]).ok to be no
    expect AppKv.run_command(path, ["rename", "only-one"]).ok to be no
    expect AppKv.run_command(path, ["rename", "absent", "x"]).ok to be no
    set summary to AppKv.stats(AppKv.open_store(path).state)
    expect summary.bytes > 0 to be yes
    files.delete(path)
end
test "slice3: transaction append rename and reset detection"
    import AppKv
    set path to "tests/.app_kv_slice3_txn.wal"
    if files.exists(path) then
        files.delete(path)
    end
    set state to AppKv.open_store(path).state
    set state to AppKv.put(state, "k", "a").state
    set state to AppKv.put(state, "other", "x").state
    set tx to AppKv.begin_transaction(state).tx
    set tx to AppKv.tx_append(tx, "k", "b").tx
    set tx to AppKv.tx_append(tx, "new", "1").tx
    set tx to AppKv.tx_rename(tx, "other", "moved").tx
    expect AppKv.tx_rename(tx, "absent", "x").ok to be no
    set committed to AppKv.commit(tx)
    expect committed.ok to be yes
    expect committed.conflict to be no
    expect committed.applied to be 4
    expect AppKv.get(committed.state, "k").value to be "ab"
    expect AppKv.get(committed.state, "new").value to be "1"
    expect AppKv.key_exists(committed.state, "other") to be no
    expect AppKv.get(committed.state, "moved").value to be "x"

    set reset_tx to AppKv.begin_transaction(committed.state).tx
    set reset_tx to AppKv.tx_put(reset_tx, "late", "value").tx
    files.delete(path)
    set fresh to AppKv.open_store(path).state
    set fresh to AppKv.put(fresh, "fresh", "1").state
    set rejected to AppKv.commit(reset_tx)
    expect rejected.ok to be no
    expect rejected.conflict to be yes
    expect contains(rejected.message, "reset") to be yes
    set reopened to AppKv.open_store(path).state
    expect AppKv.get(reopened, "fresh").value to be "1"
    expect AppKv.key_exists(reopened, "late") to be no
    files.delete(path)
end
test "slice3: cooperative writer lease blocks concurrent writers and reclaims stale owners"
    import AppKv
    set path to "tests/.app_kv_slice3_lock.wal"
    set lock_path to "tests/.app_kv_slice3_lock.wal.lock"
    if files.exists(path) then
        files.delete(path)
    end
    if files.exists(lock_path) then
        files.delete(lock_path)
    end
    set pid to AppKv.current_pid("/proc")
    expect pid > 0 to be yes
    expect AppKv.default_lock_path(path) to be lock_path
    expect AppKv.lock_valid({pid: 0, session: "s"}) to be no
    expect AppKv.lock_valid({pid: pid, session: ""}) to be no
    expect AppKv.lock_valid({pid: pid, session: "s"}) to be yes

    set acquired to AppKv.acquire_lock(lock_path, pid, "session-a", "/proc")
    expect acquired.ok to be yes
    expect acquired.acquired to be yes
    expect acquired.stale to be no
    expect files.exists(lock_path) to be yes
    set reentrant to AppKv.acquire_lock(lock_path, pid, "session-b", "/proc")
    expect reentrant.ok to be no
    expect reentrant.acquired to be no
    set reentrant_same to AppKv.acquire_lock(lock_path, pid, "session-a", "/proc")
    expect reentrant_same.ok to be yes
    set status to AppKv.lock_status(lock_path, "/proc")
    expect status.ok to be yes
    expect status.locked to be yes
    expect status.stale to be no
    expect status.owner.pid to be pid
    expect status.owner.session to be "session-a"

    if files.exists("/proc/1") and pid is not 1 then
        set blocked to AppKv.acquire_lock(lock_path, 1, "other", "/proc")
        expect blocked.ok to be no
        expect blocked.acquired to be no
        expect contains(blocked.message, "holds the lock") to be yes
    end
    set wrong_release to AppKv.release_lock_session(lock_path, 1, "other")
    expect wrong_release.ok to be no
    set released to AppKv.release_lock_session(lock_path, pid, "session-a")
    expect released.ok to be yes
    expect released.released to be yes
    expect files.exists(lock_path) to be no

    set stale_payload to {pid: 999999, session: "dead", app: "app-kv", version: "0.1.0", started_epoch: 0, heartbeat: 0, beats: 0}
    files.write(lock_path, json.stringify(stale_payload) + "\n")
    set stale_status to AppKv.lock_status(lock_path, "/proc")
    expect stale_status.locked to be yes
    expect stale_status.stale to be yes
    set reclaimed to AppKv.acquire_lock(lock_path, pid, "new-session", "/proc")
    expect reclaimed.ok to be yes
    expect reclaimed.stale to be yes
    expect AppKv.release_lock_session(lock_path, pid, "new-session").ok to be yes

    files.write(lock_path, "not json\n")
    set invalid_status to AppKv.lock_status(lock_path, "/proc")
    expect invalid_status.locked to be yes
    expect invalid_status.stale to be yes
    set invalid_reclaimed to AppKv.acquire_lock(lock_path, pid, "third", "/proc")
    expect invalid_reclaimed.ok to be yes
    expect AppKv.release_lock_session(lock_path, pid, "third").ok to be yes
    if files.exists(lock_path) then
        files.delete(lock_path)
    end

    set locked_command to AppKv.run_command_locked(path, ["put", "a", "1"], lock_path, 0)
    expect locked_command.ok to be yes
    expect files.exists(lock_path) to be no
    set holder to {pid: 1, session: "holder", app: "app-kv", version: "0.1.0", started_epoch: 0, heartbeat: 0, beats: 0}
    if files.exists("/proc/1") and pid is not 1 then
        files.write(lock_path, json.stringify(holder) + "\n")
        set blocked_command to AppKv.run_command_locked(path, ["put", "b", "2"], lock_path, 0)
        expect blocked_command.ok to be no
        expect AppKv.get(AppKv.open_store(path).state, "b").found to be no
        set reclaimed_command to AppKv.run_command_locked(path, ["put", "c", "3"], lock_path, 1)
        expect reclaimed_command.ok to be yes
        expect files.exists(lock_path) to be no
        expect AppKv.get(AppKv.open_store(path).state, "c").value to be "3"
    end
    set alias_command to AppKv.run_command_locked(path, ["put", "d", "4"], path, 0)
    expect alias_command.ok to be no
    expect AppKv.get(AppKv.open_store(path).state, "d").found to be no
    set info to AppKv.run_command(path, ["lock-info", lock_path])
    expect info.ok to be yes
    expect contains(info.output, "locked: no") to be yes
    files.delete(path)
end
test "slice3: backup validation tolerates a BOM and rejects incomplete manifests"
    import AppKv
    set path to "tests/.app_kv_slice3_backup.wal"
    set backup_path to "tests/.app_kv_slice3_backup.bak"
    set restore_path to "tests/.app_kv_slice3_backup_restore.wal"
    set bad_path to "tests/.app_kv_slice3_backup_bad.bak"
    if files.exists(path) then
        files.delete(path)
    end
    if files.exists(backup_path) then
        files.delete(backup_path)
    end
    if files.exists(restore_path) then
        files.delete(restore_path)
    end
    if files.exists(bad_path) then
        files.delete(bad_path)
    end
    set state to AppKv.open_store(path).state
    set state to AppKv.put(state, "a", "1").state
    expect AppKv.backup(state, backup_path).ok to be yes
    set original to files.read(backup_path)
    files.write(backup_path, "\uFEFF" + original)
    set info to AppKv.backup_info(backup_path)
    expect info.ok to be yes
    expect info.seq to be 1
    expect info.keys to be 1
    set restored to AppKv.restore(backup_path, restore_path)
    expect restored.ok to be yes
    expect AppKv.get(restored.state, "a").value to be "1"

    set line to trim(AppKv.format_record({v: 1, op: "put", seq: 1, key: "a", value: "1", gen: 0}))
    set body to line + "\n"
    set no_source to {format: "app-kv-backup", v: 1, seq: 1, records: 1, keys: 1, created: 0, body_sha256: hash_sha256(body)}
    files.write(bad_path, json.stringify(no_source) + "\n" + body)
    set no_source_read to AppKv.read_backup(bad_path)
    expect no_source_read.ok to be no
    expect contains(no_source_read.message, "source") to be yes

    set no_created to {format: "app-kv-backup", v: 1, source: path, seq: 1, records: 1, keys: 1, body_sha256: hash_sha256(body)}
    files.write(bad_path, json.stringify(no_created) + "\n" + body)
    set no_created_read to AppKv.read_backup(bad_path)
    expect no_created_read.ok to be no
    expect contains(no_created_read.message, "creation time") to be yes

    set fractional to {format: "app-kv-backup", v: 1, source: path, seq: 1, records: 1.5, keys: 1, created: 0, body_sha256: hash_sha256(body)}
    files.write(bad_path, json.stringify(fractional) + "\n" + body)
    set fractional_read to AppKv.read_backup(bad_path)
    expect fractional_read.ok to be no
    expect contains(fractional_read.message, "whole number") to be yes

    files.write(restore_path, "sentinel\n")
    set failed_restore to AppKv.restore(bad_path, restore_path)
    expect failed_restore.ok to be no
    expect files.read(restore_path) to be "sentinel\n"
    files.delete(path)
    files.delete(backup_path)
    files.delete(restore_path)
    files.delete(bad_path)
end
test "slice3: directory and missing-parent paths fail without partial writes"
    import AppKv
    set missing_parent to "tests/.app_kv_slice3_missing_parent"
    set path to missing_parent + "/store.wal"
    if files.exists(path) then
        files.delete(path)
    end
    set directory_open to AppKv.open_store("tests")
    expect directory_open.ok to be no
    expect contains(directory_open.message, "Cannot read store") to be yes
    set directory_check to AppKv.check_store("tests")
    expect directory_check.ok to be no
    expect contains(directory_check.message, "Cannot read store") to be yes
    expect files.exists(missing_parent) to be no
    set state to AppKv.open_store(path).state
    set failed_put to AppKv.put(state, "a", "1")
    expect failed_put.ok to be no
    expect contains(failed_put.message, "Cannot append") to be yes
    set failed_compact to AppKv.compact(state)
    expect failed_compact.ok to be no
    expect contains(failed_compact.message, "Cannot compact") to be yes
    expect files.exists(path) to be no
    expect files.exists(path + ".compact") to be no
    expect files.exists(missing_parent) to be no
end
