test "format_record and parse_record_line round trip the checksum"
    import AppKv
    set value to "line one\nline two\té \"quoted\""
    set record to {v: 1, op: "put", seq: 1, key: "greeting", value: value}
    set line to AppKv.format_record(record)
    set parsed to AppKv.parse_record_line(trim(line))
    expect parsed.ok to be yes
    expect parsed.record.key to be "greeting"
    expect parsed.record.value to be value
    set bad_checksum to AppKv.parse_record_line("deadbeef " + json.stringify(record))
    expect bad_checksum.ok to be no
    expect AppKv.parse_record_line("no separator here").ok to be no
    expect AppKv.parse_record_line("").ok to be no
end
test "record validation rejects unknown formats and malformed operations"
    import AppKv
    set wrong_version to AppKv.format_record({v: 99, op: "put", seq: 1, key: "a", value: "1"})
    expect AppKv.parse_record_line(trim(wrong_version)).ok to be no
    set wrong_op to AppKv.format_record({v: 1, op: "wat", seq: 1, key: "a"})
    expect AppKv.parse_record_line(trim(wrong_op)).ok to be no
    set bad_batch to AppKv.format_record({v: 1, op: "batch", seq: 1, ops: "not a list"})
    expect AppKv.parse_record_line(trim(bad_batch)).ok to be no
    set bad_key to AppKv.format_record({v: 1, op: "put", seq: 1, key: "", value: "1"})
    expect AppKv.parse_record_line(trim(bad_key)).ok to be no
    set bad_value to AppKv.format_record({v: 1, op: "put", seq: 1, key: "a", value: 4})
    expect AppKv.parse_record_line(trim(bad_value)).ok to be no
end
test "open_store treats a missing file as an empty store"
    import AppKv
    set path to "tests/.app_kv_missing.wal"
    if files.exists(path) then
        files.delete(path)
    end
    set opened to AppKv.open_store(path)
    expect opened.ok to be yes
    expect length(opened.state.entries.entries) to be 0
    expect opened.state.next_seq to be 1
    expect opened.state.records to be 0
    expect opened.repaired to be no
    expect files.exists(path) to be no
end
test "open_store rejects non-text empty and whitespace-only paths"
    import AppKv
    set bad_type to AppKv.open_store(5)
    expect bad_type.ok to be no
    expect bad_type.message to be "Store path must be text."
    set empty_path to AppKv.open_store("")
    expect empty_path.ok to be no
    expect empty_path.message to be "Store path must not be empty."
    set blank_path to AppKv.open_store("   ")
    expect blank_path.ok to be no
    expect blank_path.message to be "Store path must not be empty."
end
test "put get has delete and overwrite persist across reopen"
    import AppKv
    set path to "tests/.app_kv_basic.wal"
    if files.exists(path) then
        files.delete(path)
    end
    set opened to AppKv.open_store(path)
    set state to opened.state
    set result to AppKv.put(state, "alpha", "one")
    expect result.ok to be yes
    set state to result.state
    set result to AppKv.put(state, "beta", "two")
    expect result.ok to be yes
    set state to result.state
    set result to AppKv.put(state, "alpha", "updated")
    expect result.ok to be yes
    set state to result.state
    expect AppKv.get(state, "alpha").value to be "updated"
    expect AppKv.get(state, "alpha").found to be yes
    expect AppKv.key_exists(state, "beta") to be yes
    expect AppKv.key_exists(state, "missing") to be no
    set deleted to AppKv.delete(state, "alpha")
    expect deleted.ok to be yes
    expect deleted.existed to be yes
    set state to deleted.state
    set deleted_again to AppKv.delete(state, "alpha")
    expect deleted_again.ok to be yes
    expect deleted_again.existed to be no
    set state to deleted_again.state
    expect length(files.lines(path)) to be 5
    set reopened to AppKv.open_store(path)
    expect reopened.ok to be yes
    expect AppKv.get(reopened.state, "alpha").found to be no
    expect AppKv.get(reopened.state, "beta").value to be "two"
    expect length(reopened.state.entries.entries) to be 1
    expect reopened.state.next_seq to be 6
    expect reopened.repaired to be no
    files.delete(path)
end
test "keys entries and scan are sorted by key"
    import AppKv
    set path to "tests/.app_kv_scan.wal"
    if files.exists(path) then
        files.delete(path)
    end
    set state to AppKv.open_store(path).state
    set state to AppKv.put(state, "b", "2").state
    set state to AppKv.put(state, "a", "1").state
    set state to AppKv.put(state, "aa", "3").state
    set state to AppKv.put(state, "c", "4").state
    expect AppKv.key_list(state) to be ["a", "aa", "b", "c"]
    set entries to AppKv.entry_list(state)
    expect length(entries) to be 4
    expect entries[0].key to be "a"
    expect entries[0].value to be "1"
    expect entries[1].key to be "aa"
    set found to AppKv.scan(state, "a")
    expect length(found) to be 2
    expect found[0].key to be "a"
    expect found[1].key to be "aa"
    expect AppKv.scan(state, "z") to be []
    expect AppKv.scan(state, 5) to be []
    expect AppKv.scan(state, nothing) to be []
    expect AppKv.scan(state, ["a"]) to be []
    files.delete(path)
end
test "values with newlines tabs and unicode survive a reopen"
    import AppKv
    set path to "tests/.app_kv_unicode.wal"
    if files.exists(path) then
        files.delete(path)
    end
    set value to "line one\nline two\té \"quoted\""
    set state to AppKv.open_store(path).state
    set state to AppKv.put(state, "greeting", value).state
    expect length(files.lines(path)) to be 1
    set reopened to AppKv.open_store(path)
    expect reopened.ok to be yes
    expect AppKv.get(reopened.state, "greeting").value to be value
    files.delete(path)
end
test "empty values round trip through put get delete and reopen"
    import AppKv
    set path to "tests/.app_kv_empty_value.wal"
    if files.exists(path) then
        files.delete(path)
    end
    set state to AppKv.open_store(path).state
    set stored to AppKv.put(state, "empty", "")
    expect stored.ok to be yes
    set state to stored.state
    set found to AppKv.get(state, "empty")
    expect found.ok to be yes
    expect found.found to be yes
    expect found.value to be ""
    expect AppKv.key_exists(state, "empty") to be yes
    set scanned to AppKv.scan(state, "")
    expect length(scanned) to be 1
    expect scanned[0].value to be ""
    set reopened to AppKv.open_store(path)
    expect reopened.ok to be yes
    expect AppKv.get(reopened.state, "empty").found to be yes
    expect AppKv.get(reopened.state, "empty").value to be ""
    set deleted to AppKv.delete(reopened.state, "empty")
    expect deleted.ok to be yes
    expect deleted.existed to be yes
    expect AppKv.get(AppKv.open_store(path).state, "empty").found to be no
    files.delete(path)
end
test "the CLI stores reads and deletes empty values"
    import AppKv
    set path to "tests/.app_kv_cli_empty.wal"
    if files.exists(path) then
        files.delete(path)
    end
    set stored to AppKv.run_command(path, ["put", "empty", ""])
    expect stored.ok to be yes
    expect stored.output to be "Stored empty."
    set got to AppKv.run_command(path, ["get", "empty"])
    expect got.ok to be yes
    expect got.output to be ""
    expect AppKv.run_command(path, ["has", "empty"]).output to be "yes"
    expect AppKv.run_command(path, ["list"]).output to be "empty = "
    expect AppKv.run_command(path, ["delete", "empty"]).output to be "Deleted empty."
    expect AppKv.run_command(path, ["get", "empty"]).ok to be no
    files.delete(path)
end
test "transaction commit applies every operation atomically"
    import AppKv
    set path to "tests/.app_kv_txn.wal"
    if files.exists(path) then
        files.delete(path)
    end
    set state to AppKv.open_store(path).state
    set state to AppKv.put(state, "existing", "old").state
    set tx to AppKv.begin_transaction(state).tx
    set tx to AppKv.tx_put(tx, "a", "1").tx
    set tx to AppKv.tx_put(tx, "b", "2").tx
    set tx to AppKv.tx_put(tx, "a", "3").tx
    set tx to AppKv.tx_delete(tx, "existing").tx
    set tx to AppKv.tx_delete(tx, "never-there").tx
    set committed to AppKv.commit(tx)
    expect committed.ok to be yes
    expect committed.applied to be 5
    set reopened to AppKv.open_store(path)
    expect AppKv.get(reopened.state, "a").value to be "3"
    expect AppKv.get(reopened.state, "b").value to be "2"
    expect AppKv.get(reopened.state, "existing").found to be no
    expect length(reopened.state.entries.entries) to be 2
    expect reopened.state.records to be 2
    files.delete(path)
end
test "transaction rollback leaves the store unchanged"
    import AppKv
    set path to "tests/.app_kv_rollback.wal"
    if files.exists(path) then
        files.delete(path)
    end
    set state to AppKv.open_store(path).state
    set tx to AppKv.begin_transaction(state).tx
    set tx to AppKv.tx_put(tx, "a", "1").tx
    set tx to AppKv.tx_delete(tx, "b").tx
    set rolled to AppKv.rollback(tx)
    expect rolled.ok to be yes
    expect AppKv.key_exists(rolled.state, "a") to be no
    expect files.exists(path) to be no
    set reopened to AppKv.open_store(path)
    expect length(reopened.state.entries.entries) to be 0
end
test "a torn batch record is discarded as a whole"
    import AppKv
    set path to "tests/.app_kv_torn_batch.wal"
    if files.exists(path) then
        files.delete(path)
    end
    set record to {v: 1, op: "batch", seq: 1, ops: [{op: "put", key: "x", value: "1"}, {op: "put", key: "y", value: "2"}]}
    set line to AppKv.format_record(record)
    files.write(path, text.slice(line, 0, length(line) - 6))
    set opened to AppKv.open_store(path)
    expect opened.ok to be yes
    expect opened.repaired to be yes
    expect opened.dropped to be 1
    expect opened.state.next_seq to be 1
    expect AppKv.key_exists(opened.state, "x") to be no
    expect AppKv.key_exists(opened.state, "y") to be no
    expect files.read(path) to be ""
    set state to AppKv.put(opened.state, "z", "9").state
    set reopened to AppKv.open_store(path)
    expect AppKv.get(reopened.state, "z").value to be "9"
    files.delete(path)
end
test "a torn tail is dropped and repaired so later appends survive"
    import AppKv
    set path to "tests/.app_kv_torn_tail.wal"
    if files.exists(path) then
        files.delete(path)
    end
    set record to {v: 1, op: "put", seq: 1, key: "a", value: "1"}
    files.write(path, AppKv.format_record(record))
    files.append(path, "this is not a wal record\n")
    set opened to AppKv.open_store(path)
    expect opened.ok to be yes
    expect opened.repaired to be yes
    expect opened.dropped to be 1
    expect AppKv.get(opened.state, "a").value to be "1"
    expect contains(files.read(path), "this is not a wal record") to be no
    set state to AppKv.put(opened.state, "b", "2").state
    set reopened to AppKv.open_store(path)
    expect reopened.repaired to be no
    expect AppKv.get(reopened.state, "a").value to be "1"
    expect AppKv.get(reopened.state, "b").value to be "2"
    files.delete(path)
end
test "a WAL missing its final newline is repaired before the next append"
    import AppKv
    set path to "tests/.app_kv_no_final_newline.wal"
    if files.exists(path) then
        files.delete(path)
    end
    set line to AppKv.format_record({v: 1, op: "put", seq: 1, key: "a", value: "1", gen: 0})
    files.write(path, text.slice(line, 0, length(line) - 1))
    expect ends_with(files.read(path), "\n") to be no
    set opened to AppKv.open_store(path)
    expect opened.ok to be yes
    expect opened.repaired to be yes
    expect opened.records to be 1
    expect AppKv.get(opened.state, "a").value to be "1"
    expect files.read(path) to be line
    expect ends_with(files.read(path), "\n") to be yes
    set state to AppKv.put(opened.state, "b", "2").state
    expect state.next_seq to be 3
    set reopened to AppKv.open_store(path)
    expect reopened.repaired to be no
    expect reopened.records to be 2
    expect AppKv.get(reopened.state, "a").value to be "1"
    expect AppKv.get(reopened.state, "b").value to be "2"
    files.delete(path)
end
test "a whitespace-only WAL tail without a newline is normalized"
    import AppKv
    set path to "tests/.app_kv_trailing_space.wal"
    if files.exists(path) then
        files.delete(path)
    end
    set line to AppKv.format_record({v: 1, op: "put", seq: 1, key: "a", value: "1", gen: 0})
    files.write(path, line + "   ")
    expect ends_with(files.read(path), "\n") to be no
    set opened to AppKv.open_store(path)
    expect opened.ok to be yes
    expect opened.repaired to be yes
    expect opened.records to be 1
    expect AppKv.get(opened.state, "a").value to be "1"
    expect files.read(path) to be line
    set state to AppKv.put(opened.state, "b", "2").state
    set reopened to AppKv.open_store(path)
    expect reopened.repaired to be no
    expect AppKv.get(reopened.state, "a").value to be "1"
    expect AppKv.get(reopened.state, "b").value to be "2"
    files.delete(path)
end
test "a corrupt middle record is dropped and later valid records are salvaged"
    import AppKv
    set path to "tests/.app_kv_corrupt_middle.wal"
    if files.exists(path) then
        files.delete(path)
    end
    set first to AppKv.format_record({v: 1, op: "put", seq: 1, key: "a", value: "1"})
    set second to AppKv.format_record({v: 1, op: "put", seq: 2, key: "b", value: "2"})
    set third to AppKv.format_record({v: 1, op: "put", seq: 3, key: "c", value: "3"})
    set tampered to replace(second, "\"value\": \"2\"", "\"value\": \"changed\"")
    files.write(path, join([first, tampered, third], "\n") + "\n")
    set opened to AppKv.open_store(path)
    expect opened.ok to be yes
    expect opened.repaired to be yes
    expect opened.dropped to be 1
    expect opened.records to be 2
    expect opened.state.next_seq to be 4
    expect AppKv.get(opened.state, "a").value to be "1"
    expect AppKv.key_exists(opened.state, "b") to be no
    expect AppKv.get(opened.state, "c").value to be "3"
    expect files.read(path) to be first + third
    files.delete(path)
end
test "a sequence gap is preserved while replaying later valid records"
    import AppKv
    set path to "tests/.app_kv_sequence_gap.wal"
    if files.exists(path) then
        files.delete(path)
    end
    set first to AppKv.format_record({v: 1, op: "put", seq: 1, key: "a", value: "1"})
    set third to AppKv.format_record({v: 1, op: "put", seq: 3, key: "c", value: "3"})
    files.write(path, first + third)
    set opened to AppKv.open_store(path)
    expect opened.ok to be yes
    expect opened.repaired to be no
    expect opened.dropped to be 0
    expect opened.records to be 2
    expect opened.state.next_seq to be 4
    expect AppKv.get(opened.state, "a").value to be "1"
    expect AppKv.get(opened.state, "c").value to be "3"
    expect files.read(path) to be first + third
    files.delete(path)
end
test "a WAL whose first record starts after sequence one is salvaged"
    import AppKv
    set path to "tests/.app_kv_seq_start.wal"
    if files.exists(path) then
        files.delete(path)
    end
    set second to AppKv.format_record({v: 1, op: "put", seq: 2, key: "b", value: "2"})
    files.write(path, second)
    set opened to AppKv.open_store(path)
    expect opened.ok to be yes
    expect opened.repaired to be no
    expect opened.dropped to be 0
    expect opened.state.next_seq to be 3
    expect AppKv.get(opened.state, "b").value to be "2"
    expect files.read(path) to be second
    set state to AppKv.put(opened.state, "c", "3").state
    set reopened to AppKv.open_store(path)
    expect AppKv.get(reopened.state, "b").value to be "2"
    expect AppKv.get(reopened.state, "c").value to be "3"
    files.delete(path)
end
test "compaction keeps live values and collapses the log"
    import AppKv
    set path to "tests/.app_kv_compact.wal"
    if files.exists(path) then
        files.delete(path)
    end
    set state to AppKv.open_store(path).state
    set state to AppKv.put(state, "a", "1").state
    set state to AppKv.put(state, "b", "2").state
    set state to AppKv.put(state, "a", "3").state
    set state to AppKv.delete(state, "b").state
    expect state.records to be 4
    set compacted to AppKv.compact(state)
    expect compacted.ok to be yes
    expect compacted.before_records to be 4
    expect compacted.after_records to be 1
    expect compacted.state.next_seq to be 2
    expect length(files.lines(path)) to be 1
    set reopened to AppKv.open_store(path)
    expect AppKv.get(reopened.state, "a").value to be "3"
    expect AppKv.key_exists(reopened.state, "b") to be no
    expect reopened.state.records to be 1
    expect reopened.state.next_seq to be 2
    set state to AppKv.put(reopened.state, "c", "4").state
    set again to AppKv.open_store(path)
    expect AppKv.get(again.state, "a").value to be "3"
    expect AppKv.get(again.state, "c").value to be "4"
    files.delete(path)
end
test "compacting an empty store writes an empty log"
    import AppKv
    set path to "tests/.app_kv_compact_empty.wal"
    if files.exists(path) then
        files.delete(path)
    end
    set state to AppKv.open_store(path).state
    set compacted to AppKv.compact(state)
    expect compacted.ok to be yes
    expect compacted.before_records to be 0
    expect compacted.after_records to be 0
    expect compacted.state.next_seq to be 1
    expect files.read(path) to be ""
    set reopened to AppKv.open_store(path)
    expect length(reopened.state.entries.entries) to be 0
    files.delete(path)
end
test "compacting a store emptied by deletes preserves the epoch marker"
    import AppKv
    set path to "tests/.app_kv_compact_deleted.wal"
    if files.exists(path) then
        files.delete(path)
    end
    set state to AppKv.open_store(path).state
    set state to AppKv.put(state, "a", "1").state
    set state to AppKv.delete(state, "a").state
    expect state.records to be 2
    expect length(state.entries.entries) to be 0
    set compacted to AppKv.compact(state)
    expect compacted.ok to be yes
    expect compacted.before_records to be 2
    expect compacted.after_records to be 1
    expect compacted.state.epoch to be 1
    expect compacted.state.next_seq to be 2
    expect length(compacted.state.entries.entries) to be 0
    expect length(files.lines(path)) to be 1
    set reopened to AppKv.open_store(path)
    expect reopened.repaired to be no
    expect reopened.state.epoch to be 1
    expect length(reopened.state.entries.entries) to be 0
    set state to AppKv.put(reopened.state, "b", "2").state
    expect state.epoch to be 1
    set final to AppKv.open_store(path)
    expect final.state.epoch to be 1
    expect AppKv.key_exists(final.state, "a") to be no
    expect AppKv.get(final.state, "b").value to be "2"
    files.delete(path)
end
test "stats reports keys records sequence and recovery state"
    import AppKv
    set path to "tests/.app_kv_stats.wal"
    if files.exists(path) then
        files.delete(path)
    end
    set state to AppKv.open_store(path).state
    set state to AppKv.put(state, "a", "1").state
    set state to AppKv.put(state, "b", "2").state
    set state to AppKv.delete(state, "b").state
    expect AppKv.stats(state).recovered to be no
    set reopened to AppKv.open_store(path)
    set summary to AppKv.stats(reopened.state)
    expect summary.ok to be yes
    expect summary.keys to be 1
    expect summary.records to be 3
    expect summary.next_seq to be 4
    expect summary.repaired to be no
    expect summary.dropped to be 0
    expect summary.recovered to be yes
    expect summary.path to be path
    files.delete(path)
end
test "invalid keys and values are refused without writing"
    import AppKv
    set path to "tests/.app_kv_invalid.wal"
    if files.exists(path) then
        files.delete(path)
    end
    set state to AppKv.open_store(path).state
    expect AppKv.put(state, "", "1").ok to be no
    expect AppKv.put(state, "   ", "1").ok to be no
    expect AppKv.put(state, 5, "1").ok to be no
    expect AppKv.put(state, "a", 5).ok to be no
    expect AppKv.delete(state, "").ok to be no
    expect AppKv.get(state, "").ok to be no
    expect AppKv.key_exists(state, "") to be no
    set tx to AppKv.begin_transaction(state).tx
    expect AppKv.tx_put(tx, "", "1").ok to be no
    expect AppKv.tx_put(tx, "a", 1).ok to be no
    expect AppKv.tx_delete(tx, "").ok to be no
    expect files.exists(path) to be no
end
test "run_command supports the full command line surface"
    import AppKv
    set path to "tests/.app_kv_cli.wal"
    if files.exists(path) then
        files.delete(path)
    end
    set result to AppKv.run_command(path, ["put", "alpha", "one"])
    expect result.ok to be yes
    expect result.output to be "Stored alpha."
    expect result.changed to be yes
    AppKv.run_command(path, ["put", "beta", "two", "words"])
    set got to AppKv.run_command(path, ["get", "alpha"])
    expect got.ok to be yes
    expect got.output to be "one"
    expect AppKv.run_command(path, ["has", "alpha"]).output to be "yes"
    expect AppKv.run_command(path, ["keys"]).output to be "alpha\nbeta"
    expect AppKv.run_command(path, ["list"]).output to be "alpha = one\nbeta = two words"
    expect AppKv.run_command(path, ["scan", "al"]).output to be "alpha = one"
    expect contains(AppKv.run_command(path, ["stats"]).output, "keys: 2") to be yes
    expect contains(AppKv.run_command(path, ["stats"]).output, "epoch: 0") to be yes
    set txn to AppKv.run_command(path, ["txn", "--put", "gamma", "3", "--delete", "alpha"])
    expect txn.ok to be yes
    expect txn.output to be "Committed 2 operation(s)."
    expect txn.changed to be yes
    set empty_txn to AppKv.run_command(path, ["txn"])
    expect empty_txn.ok to be yes
    expect empty_txn.output to be "Committed 0 operation(s)."
    expect empty_txn.changed to be no
    expect AppKv.run_command(path, ["get", "alpha"]).ok to be no
    expect AppKv.run_command(path, ["get", "gamma"]).output to be "3"
    set compacted to AppKv.run_command(path, ["compact"])
    expect compacted.ok to be yes
    expect compacted.output to be "Compacted 3 records to 1."
    expect contains(AppKv.run_command(path, ["stats"]).output, "epoch: 1") to be yes
    expect contains(AppKv.run_command(path, ["recover"]).output, "records: 1") to be yes
    expect contains(AppKv.run_command(path, ["help"]).output, "app-kv") to be yes
    expect AppKv.run_command(path, ["wat"]).ok to be no
    expect AppKv.run_command(path, ["put", "only-key"]).ok to be no
    files.delete(path)
end
test "commands that do not need the live store never repair or truncate it"
    import AppKv
    set path to "tests/.app_kv_cli_no_touch.wal"
    set source_path to "tests/.app_kv_cli_no_touch_source.wal"
    set backup_path to "tests/.app_kv_cli_no_touch.bak"
    if files.exists(path) then
        files.delete(path)
    end
    if files.exists(source_path) then
        files.delete(source_path)
    end
    if files.exists(backup_path) then
        files.delete(backup_path)
    end
    set source to AppKv.open_store(source_path).state
    set source to AppKv.put(source, "a", "1").state
    expect AppKv.backup(source, backup_path).ok to be yes
    files.write(path, "garbage record without a checksum\n")
    set corrupt to files.read(path)
    set help to AppKv.run_command(path, ["help"])
    expect help.ok to be yes
    expect contains(help.output, "app-kv") to be yes
    expect files.read(path) to be corrupt
    set info to AppKv.run_command(path, ["backup-info", backup_path])
    expect info.ok to be yes
    expect files.read(path) to be corrupt
    expect AppKv.run_command(path, ["wat"]).ok to be no
    expect files.read(path) to be corrupt
    expect AppKv.run_command(path, ["put", "only-key"]).ok to be no
    expect files.read(path) to be corrupt
    expect AppKv.run_command(path, ["get"]).ok to be no
    expect files.read(path) to be corrupt
    expect AppKv.run_command(path, ["has"]).ok to be no
    expect files.read(path) to be corrupt
    expect AppKv.run_command(path, ["scan"]).ok to be no
    expect files.read(path) to be corrupt
    expect AppKv.run_command(path, ["backup"]).ok to be no
    expect files.read(path) to be corrupt
    expect AppKv.run_command(path, ["backup-info"]).ok to be no
    expect files.read(path) to be corrupt
    expect AppKv.run_command(path, ["restore"]).ok to be no
    expect files.read(path) to be corrupt
    expect AppKv.run_command(path, ["txn", "--bogus"]).ok to be no
    expect files.read(path) to be corrupt
    expect AppKv.run_command(path, ["getat", "a"]).ok to be no
    expect files.read(path) to be corrupt
    expect AppKv.run_command(path, ["getat", "a", "abc"]).ok to be no
    expect files.read(path) to be corrupt
    expect AppKv.run_command(path, ["getat", "a", "1.5"]).ok to be no
    expect files.read(path) to be corrupt
    expect AppKv.run_command("tests", ["help"]).ok to be yes
    files.delete(path)
    files.delete(source_path)
    files.delete(backup_path)
end
test "the CLI requires a value for --db and -f"
    import AppKv
    set missing to AppKv.parse_store_args(["--db"])
    expect missing.ok to be no
    expect missing.message to be "--db needs a path."
    set missing_short to AppKv.parse_store_args(["-f"])
    expect missing_short.ok to be no
    expect missing_short.message to be "--db needs a path."
    set parsed to AppKv.parse_store_args(["--db", "custom.wal", "put", "a", "1"])
    expect parsed.ok to be yes
    expect parsed.path to be "custom.wal"
    expect parsed.args to be ["put", "a", "1"]
    set defaults to AppKv.parse_store_args(["get", "a"])
    expect defaults.ok to be yes
    expect defaults.path to be AppKv.default_path()
    expect defaults.args to be ["get", "a"]
end
test "a complete CLI session survives reopening the process"
    import AppKv
    set path to "tests/.app_kv_cli_integration.wal"
    if files.exists(path) then
        files.delete(path)
    end
    AppKv.run_command(path, ["put", "user:1", "Ada"])
    AppKv.run_command(path, ["put", "user:2", "Grace"])
    AppKv.run_command(path, ["txn", "--put", "user:3", "Linus", "--delete", "user:2"])
    set keys to AppKv.run_command(path, ["keys", "user:"])
    expect keys.output to be "user:1\nuser:3"
    expect AppKv.run_command(path, ["get", "user:1"]).output to be "Ada"
    expect AppKv.run_command(path, ["get", "user:3"]).output to be "Linus"
    expect AppKv.run_command(path, ["get", "user:2"]).ok to be no
    AppKv.run_command(path, ["delete", "user:1"])
    set reopened to AppKv.open_store(path)
    expect length(reopened.state.entries.entries) to be 1
    expect AppKv.get(reopened.state, "user:3").value to be "Linus"
    files.delete(path)
end
