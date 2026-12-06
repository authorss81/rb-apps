test "online backup captures a consistent view while writes continue"
    import AppKv
    set path to "tests/.app_kv_backup_live.wal"
    set backup_path to "tests/.app_kv_backup_live.bak"
    set restore_path to "tests/.app_kv_backup_restore.wal"
    if files.exists(path) then
        files.delete(path)
    end
    if files.exists(backup_path) then
        files.delete(backup_path)
    end
    if files.exists(restore_path) then
        files.delete(restore_path)
    end
    set state to AppKv.open_store(path).state
    set state to AppKv.put(state, "a", "1").state
    set state to AppKv.put(state, "b", "2").state
    set state to AppKv.delete(state, "b").state
    set state to AppKv.put(state, "c", "3").state
    expect state.records to be 4
    set created to AppKv.backup(state, backup_path)
    expect created.ok to be yes
    expect created.seq to be 4
    expect created.records to be 4
    expect created.keys to be 2
    expect created.bytes > 0 to be yes
    expect length(created.checksum) to be 64
    set backup_text to files.read(backup_path)
    expect starts_with(backup_text, "{") to be yes
    set state to AppKv.put(state, "a", "updated").state
    set state to AppKv.put(state, "d", "4").state
    set state to AppKv.delete(state, "c").state
    expect files.read(backup_path) to be backup_text
    set info to AppKv.backup_info(backup_path)
    expect info.ok to be yes
    expect info.path to be backup_path
    expect info.source to be path
    expect info.seq to be 4
    expect info.records to be 4
    expect info.keys to be 2
    expect info.checksum to be created.checksum
    set restored to AppKv.restore(backup_path, restore_path)
    expect restored.ok to be yes
    expect restored.restored to be yes
    expect restored.seq to be 4
    expect restored.records to be 4
    expect restored.keys to be 2
    expect AppKv.get(restored.state, "a").value to be "1"
    expect AppKv.key_exists(restored.state, "b") to be no
    expect AppKv.get(restored.state, "c").value to be "3"
    expect AppKv.key_exists(restored.state, "d") to be no
    set reopened to AppKv.open_store(restore_path).state
    expect AppKv.get(reopened, "a").value to be "1"
    expect AppKv.get(reopened, "c").value to be "3"
    set overwritten to AppKv.restore(backup_path, path)
    expect overwritten.ok to be yes
    expect AppKv.get(overwritten.state, "a").value to be "1"
    expect AppKv.key_exists(overwritten.state, "d") to be no
    expect AppKv.key_exists(overwritten.state, "c") to be yes
    files.delete(path)
    files.delete(backup_path)
    files.delete(restore_path)
end
test "backup validation rejects tampered manifests and bodies"
    import AppKv
    set path to "tests/.app_kv_backup_tamper.wal"
    set backup_path to "tests/.app_kv_backup_tamper.bak"
    set tampered_path to "tests/.app_kv_backup_tampered.bak"
    if files.exists(path) then
        files.delete(path)
    end
    if files.exists(backup_path) then
        files.delete(backup_path)
    end
    if files.exists(tampered_path) then
        files.delete(tampered_path)
    end
    set state to AppKv.open_store(path).state
    set state to AppKv.put(state, "a", "1").state
    set state to AppKv.put(state, "b", "2").state
    expect AppKv.backup(state, backup_path).ok to be yes
    set backup_text to files.read(backup_path)
    files.write(tampered_path, replace(backup_text, "\"value\": \"1\"", "\"value\": \"9\""))
    set body_bad to AppKv.read_backup(tampered_path)
    expect body_bad.ok to be no
    expect contains(body_bad.message, "checksum") to be yes
    files.write(tampered_path, replace(backup_text, "\"format\": \"app-kv-backup\"", "\"format\": \"other\""))
    set format_bad to AppKv.read_backup(tampered_path)
    expect format_bad.ok to be no
    expect contains(format_bad.message, "format") to be yes
    files.write(tampered_path, "not a backup\n")
    expect AppKv.read_backup(tampered_path).ok to be no
    expect AppKv.read_backup("tests/.app_kv_backup_missing.bak").ok to be no
    expect AppKv.backup_info("tests/.app_kv_backup_missing.bak").ok to be no
    expect AppKv.backup(state, path).ok to be no
    expect AppKv.backup(state, "").ok to be no
    expect AppKv.backup(state, 7).ok to be no
    set missing_restore to AppKv.restore("tests/.app_kv_backup_missing.bak", "tests/.app_kv_backup_missing.wal")
    expect missing_restore.ok to be no
    expect missing_restore.restored to be no
    expect AppKv.restore(backup_path, backup_path).ok to be no
    expect AppKv.restore(backup_path, "").ok to be no
    expect AppKv.restore(backup_path, 7).ok to be no
    files.delete(path)
    files.delete(backup_path)
    files.delete(tampered_path)
end
test "backup and restore reject lexical path aliases without touching files"
    import AppKv
    set path to "tests/.app_kv_alias_live.wal"
    set backup_path to "tests/.app_kv_alias.bak"
    if files.exists(path) then
        files.delete(path)
    end
    if files.exists(backup_path) then
        files.delete(backup_path)
    end
    set state to AppKv.open_store(path).state
    set state to AppKv.put(state, "a", "1").state
    expect AppKv.backup(state, backup_path).ok to be yes
    set live_text to files.read(path)
    set backup_text to files.read(backup_path)
    expect AppKv.backup(state, "./" + path).ok to be no
    expect AppKv.backup(state, "tests/../" + path).ok to be no
    expect AppKv.backup(state, "tests//.app_kv_alias_live.wal").ok to be no
    expect AppKv.backup(state, path + "/").ok to be no
    expect AppKv.run_command(path, ["backup", "./" + path]).ok to be no
    expect files.read(path) to be live_text
    expect files.read(backup_path) to be backup_text
    expect AppKv.restore("./" + backup_path, backup_path).ok to be no
    expect AppKv.restore("tests/../" + backup_path, backup_path).ok to be no
    expect AppKv.restore(backup_path, "./" + backup_path).ok to be no
    expect AppKv.restore(backup_path, "tests/../" + backup_path).ok to be no
    expect AppKv.restore(backup_path, backup_path + "/").ok to be no
    expect files.read(path) to be live_text
    expect files.read(backup_path) to be backup_text
    files.delete(path)
    files.delete(backup_path)
end
test "restore validates the backup before touching the target"
    import AppKv
    set target to "tests/.app_kv_restore_target.wal"
    set bad_backup to "tests/.app_kv_restore_bad.bak"
    set missing_backup to "tests/.app_kv_restore_missing.bak"
    if files.exists(target) then
        files.delete(target)
    end
    if files.exists(bad_backup) then
        files.delete(bad_backup)
    end
    if files.exists(missing_backup) then
        files.delete(missing_backup)
    end
    files.write(target, "target sentinel\n")
    files.write(bad_backup, "not a backup\n")
    set target_text to files.read(target)
    set bad_text to files.read(bad_backup)
    set result to AppKv.run_command(target, ["restore", bad_backup])
    expect result.ok to be no
    expect files.read(target) to be target_text
    expect files.read(bad_backup) to be bad_text
    set missing to AppKv.run_command(target, ["restore", missing_backup])
    expect missing.ok to be no
    expect files.read(target) to be target_text
    set direct to AppKv.restore(bad_backup, target)
    expect direct.ok to be no
    expect direct.restored to be no
    expect files.read(target) to be target_text
    expect files.read(bad_backup) to be bad_text
    files.delete(target)
    files.delete(bad_backup)
end
test "backup and restore preserve MVCC history and an empty store"
    import AppKv
    set path to "tests/.app_kv_backup_history.wal"
    set backup_path to "tests/.app_kv_backup_history.bak"
    set restore_path to "tests/.app_kv_backup_history_restore.wal"
    set empty_backup to "tests/.app_kv_backup_empty.bak"
    set empty_restore to "tests/.app_kv_backup_empty_restore.wal"
    if files.exists(path) then
        files.delete(path)
    end
    if files.exists(backup_path) then
        files.delete(backup_path)
    end
    if files.exists(restore_path) then
        files.delete(restore_path)
    end
    if files.exists(empty_backup) then
        files.delete(empty_backup)
    end
    if files.exists(empty_restore) then
        files.delete(empty_restore)
    end
    set state to AppKv.open_store(path).state
    set state to AppKv.put(state, "a", "1").state
    set state to AppKv.put(state, "a", "2").state
    set state to AppKv.delete(state, "a").state
    set state to AppKv.put(state, "a", "3").state
    expect AppKv.backup(state, backup_path).ok to be yes
    set restored to AppKv.restore(backup_path, restore_path)
    expect restored.ok to be yes
    expect AppKv.snapshot_get(AppKv.snapshot_at(restored.state, 1).snapshot, "a").value to be "1"
    expect AppKv.snapshot_get(AppKv.snapshot_at(restored.state, 2).snapshot, "a").value to be "2"
    expect AppKv.snapshot_has(AppKv.snapshot_at(restored.state, 3).snapshot, "a") to be no
    expect AppKv.snapshot_get(AppKv.snapshot_at(restored.state, 4).snapshot, "a").value to be "3"
    expect length(AppKv.version_list(restored.state, "a")) to be 4
    set empty_state to AppKv.open_store("tests/.app_kv_backup_absent.wal").state
    set empty_created to AppKv.backup(empty_state, empty_backup)
    expect empty_created.ok to be yes
    expect empty_created.seq to be 0
    expect empty_created.records to be 0
    expect empty_created.keys to be 0
    set empty_restored to AppKv.restore(empty_backup, empty_restore)
    expect empty_restored.ok to be yes
    expect empty_restored.records to be 0
    expect length(empty_restored.state.entries.entries) to be 0
    set written to AppKv.put(empty_restored.state, "fresh", "value")
    expect written.ok to be yes
    set reopened to AppKv.open_store(empty_restore).state
    expect AppKv.get(reopened, "fresh").value to be "value"
    files.delete(path)
    files.delete(backup_path)
    files.delete(restore_path)
    files.delete(empty_backup)
    files.delete(empty_restore)
end
test "the CLI exposes snapshots historical reads backups and restore"
    import AppKv
    set path to "tests/.app_kv_backup_cli.wal"
    set backup_path to "tests/.app_kv_backup_cli.bak"
    if files.exists(path) then
        files.delete(path)
    end
    if files.exists(backup_path) then
        files.delete(backup_path)
    end
    AppKv.run_command(path, ["put", "alpha", "one"])
    AppKv.run_command(path, ["put", "beta", "two"])
    AppKv.run_command(path, ["delete", "beta"])
    AppKv.run_command(path, ["put", "alpha", "updated"])
    set snapshot to AppKv.run_command(path, ["snapshot"])
    expect snapshot.ok to be yes
    expect contains(snapshot.output, "seq: 4") to be yes
    expect contains(snapshot.output, "keys: 1") to be yes
    set versions to AppKv.run_command(path, ["versions", "alpha"])
    expect contains(versions.output, "1 put one") to be yes
    expect contains(versions.output, "4 put updated") to be yes
    expect AppKv.run_command(path, ["getat", "alpha", "1"]).output to be "one"
    expect AppKv.run_command(path, ["getat", "alpha", "2"]).output to be "one"
    expect AppKv.run_command(path, ["getat", "alpha", "4"]).output to be "updated"
    expect AppKv.run_command(path, ["getat", "beta", "2"]).output to be "two"
    expect AppKv.run_command(path, ["getat", "beta", "3"]).ok to be no
    expect AppKv.run_command(path, ["getat", "alpha", "abc"]).ok to be no
    expect AppKv.run_command(path, ["getat", "alpha"]).ok to be no
    expect AppKv.run_command(path, ["versions", "missing"]).output to be "No versions."
    set backed to AppKv.run_command(path, ["backup", backup_path])
    expect backed.ok to be yes
    expect contains(backed.output, "Backed up 4 records") to be yes
    set info to AppKv.run_command(path, ["backup-info", backup_path])
    expect info.ok to be yes
    expect contains(info.output, "records: 4") to be yes
    expect contains(info.output, "keys: 1") to be yes
    AppKv.run_command(path, ["put", "gamma", "3"])
    expect AppKv.run_command(path, ["get", "gamma"]).output to be "3"
    set restored to AppKv.run_command(path, ["restore", backup_path])
    expect restored.ok to be yes
    expect contains(restored.output, "Restored 4 records") to be yes
    expect AppKv.run_command(path, ["get", "alpha"]).output to be "updated"
    expect AppKv.run_command(path, ["get", "gamma"]).ok to be no
    expect AppKv.run_command(path, ["backup"]).ok to be no
    expect AppKv.run_command(path, ["backup-info"]).ok to be no
    expect AppKv.run_command(path, ["restore"]).ok to be no
    files.delete(path)
    files.delete(backup_path)
end
test "backup and restore retain the compaction epoch"
    import AppKv
    set path to "tests/.app_kv_backup_epoch.wal"
    set backup_path to "tests/.app_kv_backup_epoch.bak"
    set restore_path to "tests/.app_kv_backup_epoch_restore.wal"
    if files.exists(path) then
        files.delete(path)
    end
    if files.exists(backup_path) then
        files.delete(backup_path)
    end
    if files.exists(restore_path) then
        files.delete(restore_path)
    end
    set state to AppKv.open_store(path).state
    set state to AppKv.put(state, "a", "1").state
    set compacted to AppKv.compact(state)
    expect compacted.state.epoch to be 1
    set created to AppKv.backup(compacted.state, backup_path)
    expect created.ok to be yes
    expect created.seq to be 1
    expect created.records to be 1
    expect created.keys to be 1
    set restored to AppKv.restore(backup_path, restore_path)
    expect restored.ok to be yes
    expect restored.state.epoch to be 1
    expect AppKv.get(restored.state, "a").value to be "1"
    set tx to AppKv.begin_transaction(restored.state).tx
    set tx to AppKv.tx_put(tx, "b", "2").tx
    set committed to AppKv.commit(tx)
    expect committed.ok to be yes
    expect committed.conflict to be no
    set final to AppKv.open_store(restore_path).state
    expect final.epoch to be 1
    expect AppKv.get(final, "b").value to be "2"
    files.delete(path)
    files.delete(backup_path)
    files.delete(restore_path)
end
test "backup and restore preserve empty values"
    import AppKv
    set path to "tests/.app_kv_backup_empty_value.wal"
    set backup_path to "tests/.app_kv_backup_empty_value.bak"
    set restore_path to "tests/.app_kv_backup_empty_value_restore.wal"
    if files.exists(path) then
        files.delete(path)
    end
    if files.exists(backup_path) then
        files.delete(backup_path)
    end
    if files.exists(restore_path) then
        files.delete(restore_path)
    end
    set state to AppKv.open_store(path).state
    set state to AppKv.put(state, "blank", "").state
    set state to AppKv.put(state, "present", "x").state
    expect AppKv.get(state, "blank").value to be ""
    set created to AppKv.backup(state, backup_path)
    expect created.ok to be yes
    expect created.records to be 2
    expect created.keys to be 2
    set restored to AppKv.restore(backup_path, restore_path)
    expect restored.ok to be yes
    set blank to AppKv.get(restored.state, "blank")
    expect blank.found to be yes
    expect blank.value to be ""
    expect AppKv.get(restored.state, "present").value to be "x"
    set reopened to AppKv.open_store(restore_path).state
    expect AppKv.get(reopened, "blank").found to be yes
    expect AppKv.get(reopened, "blank").value to be ""
    files.delete(path)
    files.delete(backup_path)
    files.delete(restore_path)
end
test "backup validation rejects forged manifest counts and sequence gaps"
    import AppKv
    set path to "tests/.app_kv_backup_counts.wal"
    set backup_path to "tests/.app_kv_backup_counts.bak"
    set forged_path to "tests/.app_kv_backup_counts_forged.bak"
    set restore_path to "tests/.app_kv_backup_counts_restore.wal"
    if files.exists(path) then
        files.delete(path)
    end
    if files.exists(backup_path) then
        files.delete(backup_path)
    end
    if files.exists(forged_path) then
        files.delete(forged_path)
    end
    if files.exists(restore_path) then
        files.delete(restore_path)
    end
    set state to AppKv.open_store(path).state
    set state to AppKv.put(state, "a", "1").state
    set state to AppKv.put(state, "b", "2").state
    expect AppKv.backup(state, backup_path).ok to be yes
    set first to AppKv.format_record({v: 1, op: "put", seq: 1, key: "a", value: "1", gen: 0})
    set second to AppKv.format_record({v: 1, op: "put", seq: 2, key: "b", value: "2", gen: 0})
    set body to first + second
    set header to {format: "app-kv-backup", v: 1, source: path, seq: 2, records: 3, keys: 2, created: 0, body_sha256: hash_sha256(body)}
    files.write(forged_path, json.stringify(header) + "\n" + body)
    set bad_records to AppKv.read_backup(forged_path)
    expect bad_records.ok to be no
    expect contains(bad_records.message, "record count") to be yes
    expect contains(AppKv.backup_info(forged_path).message, "record count") to be yes
    set bad_restore to AppKv.restore(forged_path, restore_path)
    expect bad_restore.ok to be no
    expect contains(bad_restore.message, "record count") to be yes
    expect files.exists(restore_path) to be no
    set header to {format: "app-kv-backup", v: 1, source: path, seq: 2, records: 2, keys: 3, created: 0, body_sha256: hash_sha256(body)}
    files.write(forged_path, json.stringify(header) + "\n" + body)
    set bad_keys to AppKv.read_backup(forged_path)
    expect bad_keys.ok to be no
    expect contains(bad_keys.message, "key count") to be yes
    expect contains(AppKv.backup_info(forged_path).message, "key count") to be yes
    expect contains(AppKv.restore(forged_path, restore_path).message, "key count") to be yes
    set header to {format: "app-kv-backup", v: 1, source: path, seq: 3, records: 2, keys: 2, created: 0, body_sha256: hash_sha256(body)}
    files.write(forged_path, json.stringify(header) + "\n" + body)
    set bad_seq to AppKv.read_backup(forged_path)
    expect bad_seq.ok to be no
    expect contains(bad_seq.message, "sequence does not match") to be yes
    expect contains(AppKv.backup_info(forged_path).message, "sequence does not match") to be yes
    expect contains(AppKv.restore(forged_path, restore_path).message, "sequence does not match") to be yes
    set third to AppKv.format_record({v: 1, op: "put", seq: 3, key: "c", value: "3", gen: 0})
    set gap_body to first + third
    set header to {format: "app-kv-backup", v: 1, source: path, seq: 2, records: 2, keys: 2, created: 0, body_sha256: hash_sha256(gap_body)}
    files.write(forged_path, json.stringify(header) + "\n" + gap_body)
    set gap to AppKv.read_backup(forged_path)
    expect gap.ok to be no
    expect contains(gap.message, "sequence gap") to be yes
    expect contains(AppKv.backup_info(forged_path).message, "sequence gap") to be yes
    expect contains(AppKv.restore(forged_path, restore_path).message, "sequence gap") to be yes
    files.delete(path)
    files.delete(backup_path)
    files.delete(forged_path)
end
test "restoring an empty backup clears an existing target"
    import AppKv
    set source_path to "tests/.app_kv_backup_empty_src.wal"
    set empty_backup to "tests/.app_kv_backup_empty_over.bak"
    set target_path to "tests/.app_kv_backup_empty_over.wal"
    if files.exists(source_path) then
        files.delete(source_path)
    end
    if files.exists(empty_backup) then
        files.delete(empty_backup)
    end
    if files.exists(target_path) then
        files.delete(target_path)
    end
    set empty_state to AppKv.open_store(source_path).state
    expect AppKv.backup(empty_state, empty_backup).ok to be yes
    set existing to AppKv.open_store(target_path).state
    set existing to AppKv.put(existing, "keep", "value").state
    expect AppKv.get(existing, "keep").value to be "value"
    set restored to AppKv.restore(empty_backup, target_path)
    expect restored.ok to be yes
    expect restored.records to be 0
    expect length(restored.state.entries.entries) to be 0
    expect AppKv.key_exists(restored.state, "keep") to be no
    set reopened to AppKv.open_store(target_path).state
    expect length(reopened.entries.entries) to be 0
    files.delete(empty_backup)
    files.delete(target_path)
end
test "backup and restore preserve the epoch of a compacted empty store"
    import AppKv
    set path to "tests/.app_kv_backup_epoch_empty.wal"
    set backup_path to "tests/.app_kv_backup_epoch_empty.bak"
    set restore_path to "tests/.app_kv_backup_epoch_empty_restore.wal"
    if files.exists(path) then
        files.delete(path)
    end
    if files.exists(backup_path) then
        files.delete(backup_path)
    end
    if files.exists(restore_path) then
        files.delete(restore_path)
    end
    set state to AppKv.open_store(path).state
    set state to AppKv.put(state, "a", "1").state
    set state to AppKv.compact(state).state
    expect state.epoch to be 1
    set state to AppKv.delete(state, "a").state
    set emptied to AppKv.compact(state)
    expect emptied.ok to be yes
    expect emptied.state.epoch to be 2
    expect length(emptied.state.entries.entries) to be 0
    set created to AppKv.backup(emptied.state, backup_path)
    expect created.ok to be yes
    expect created.records to be 1
    expect created.keys to be 0
    expect created.seq to be 1
    set restored to AppKv.restore(backup_path, restore_path)
    expect restored.ok to be yes
    expect restored.state.epoch to be 2
    expect length(restored.state.entries.entries) to be 0
    set reopened to AppKv.open_store(restore_path).state
    expect reopened.epoch to be 2
    expect length(reopened.entries.entries) to be 0
    files.delete(path)
    files.delete(backup_path)
    files.delete(restore_path)
end
test "backup validation rejects malformed manifests"
    import AppKv
    set empty_path to "tests/.app_kv_manifest_empty.bak"
    set list_path to "tests/.app_kv_manifest_list.bak"
    set version_path to "tests/.app_kv_manifest_version.bak"
    set checksum_path to "tests/.app_kv_manifest_checksum.bak"
    if files.exists(empty_path) then
        files.delete(empty_path)
    end
    if files.exists(list_path) then
        files.delete(list_path)
    end
    if files.exists(version_path) then
        files.delete(version_path)
    end
    if files.exists(checksum_path) then
        files.delete(checksum_path)
    end
    files.write(empty_path, "")
    set empty to AppKv.read_backup(empty_path)
    expect empty.ok to be no
    expect empty.message to be "Backup has no manifest."
    files.write(list_path, "[1, 2, 3]\n")
    set list_manifest to AppKv.read_backup(list_path)
    expect list_manifest.ok to be no
    expect list_manifest.message to be "Backup manifest is not an object."
    set version_header to {format: "app-kv-backup", v: 99, source: "x.wal", seq: 0, records: 0, keys: 0, created: 0, body_sha256: hash_sha256("")}
    files.write(version_path, json.stringify(version_header) + "\n")
    set version_manifest to AppKv.read_backup(version_path)
    expect version_manifest.ok to be no
    expect version_manifest.message to be "Backup manifest has an unsupported version."
    set checksum_header to {format: "app-kv-backup", v: 1, source: "x.wal", seq: 0, records: 0, keys: 0, created: 0}
    files.write(checksum_path, json.stringify(checksum_header) + "\n")
    set checksum_manifest to AppKv.read_backup(checksum_path)
    expect checksum_manifest.ok to be no
    expect checksum_manifest.message to be "Backup manifest has no body checksum."
    files.delete(empty_path)
    files.delete(list_path)
    files.delete(version_path)
    files.delete(checksum_path)
end
test "backup and restore report filesystem failures without partial files"
    import AppKv
    set path to "tests/.app_kv_fs_fail.wal"
    set valid_backup to "tests/.app_kv_fs_fail.bak"
    set missing_dir to "tests/.app_kv_fs_missing_parent"
    set backup_path to missing_dir + "/backup.bak"
    set restore_path to missing_dir + "/restore.wal"
    if files.exists(path) then
        files.delete(path)
    end
    if files.exists(valid_backup) then
        files.delete(valid_backup)
    end
    if files.exists(backup_path) then
        files.delete(backup_path)
    end
    if files.exists(restore_path) then
        files.delete(restore_path)
    end
    expect files.exists(missing_dir) to be no
    set state to AppKv.open_store(path).state
    set state to AppKv.put(state, "a", "1").state
    set failed to AppKv.backup(state, backup_path)
    expect failed.ok to be no
    expect contains(failed.message, "Cannot write backup") to be yes
    expect files.exists(backup_path) to be no
    expect files.exists(backup_path + ".tmp") to be no
    expect AppKv.backup(state, valid_backup).ok to be yes
    set restore_failed to AppKv.restore(valid_backup, restore_path)
    expect restore_failed.ok to be no
    expect contains(restore_failed.message, "Cannot restore backup") to be yes
    expect files.exists(restore_path) to be no
    expect files.exists(restore_path + ".tmp") to be no
    expect files.exists(missing_dir) to be no
    files.delete(path)
    files.delete(valid_backup)
end
test "backup and restore preserve atomic batch history"
    import AppKv
    set path to "tests/.app_kv_backup_batch.wal"
    set backup_path to "tests/.app_kv_backup_batch.bak"
    set restore_path to "tests/.app_kv_backup_batch_restore.wal"
    if files.exists(path) then
        files.delete(path)
    end
    if files.exists(backup_path) then
        files.delete(backup_path)
    end
    if files.exists(restore_path) then
        files.delete(restore_path)
    end
    set state to AppKv.open_store(path).state
    set state to AppKv.put(state, "existing", "old").state
    set tx to AppKv.begin_transaction(state).tx
    set tx to AppKv.tx_put(tx, "a", "1").tx
    set tx to AppKv.tx_put(tx, "b", "2").tx
    set tx to AppKv.tx_delete(tx, "existing").tx
    set committed to AppKv.commit(tx)
    expect committed.ok to be yes
    expect committed.state.records to be 2
    set created to AppKv.backup(committed.state, backup_path)
    expect created.ok to be yes
    expect created.records to be 2
    expect created.keys to be 2
    set restored to AppKv.restore(backup_path, restore_path)
    expect restored.ok to be yes
    expect AppKv.get(restored.state, "a").value to be "1"
    expect AppKv.get(restored.state, "b").value to be "2"
    expect AppKv.key_exists(restored.state, "existing") to be no
    set before_batch to AppKv.snapshot_at(restored.state, 1)
    expect AppKv.snapshot_get(before_batch.snapshot, "existing").value to be "old"
    expect AppKv.snapshot_has(before_batch.snapshot, "a") to be no
    set after_batch to AppKv.snapshot_at(restored.state, 2)
    expect AppKv.snapshot_get(after_batch.snapshot, "a").value to be "1"
    expect AppKv.snapshot_get(after_batch.snapshot, "b").value to be "2"
    expect AppKv.snapshot_has(after_batch.snapshot, "existing") to be no
    expect AppKv.version_list(restored.state, "a")[0].seq to be 2
    files.delete(path)
    files.delete(backup_path)
    files.delete(restore_path)
end
