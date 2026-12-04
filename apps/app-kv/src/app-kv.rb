module AppKv
    constant FORMAT_VERSION to 1
    constant DEFAULT_PATH to ".app-kv.wal"
    constant OP_PUT to "put"
    constant OP_DELETE to "delete"
    constant OP_BATCH to "batch"
    to default_path()
        give back DEFAULT_PATH
    end
    to empty_entries()
        give back collections.defaultdict(nothing)
    end
    to empty_state(es_path)
        give back {path: es_path, entries: empty_entries(), next_seq: 1, records: 0, repaired: no, dropped: 0, recovered: no}
    end
    to is_key(ik_key)
        if not is_text(ik_key) then
            give back no
        end
        give back trim(ik_key) is not ""
    end
    to lookup(lu_entries, lu_key)
        for each lu_pair in lu_entries.entries
            if lu_pair[0] is lu_key then
                give back {found: yes, value: lu_pair[1]}
            end
        end
        give back {found: no, value: nothing}
    end
    to put_entry(pe_entries, pe_key, pe_value)
        give back collections.put(pe_entries, pe_key, pe_value)
    end
    to delete_entry(de_entries, de_key)
        set de_kept to empty_entries()
        for each de_pair in de_entries.entries
            if de_pair[0] is not de_key then
                set de_kept to collections.put(de_kept, de_pair[0], de_pair[1])
            end
        end
        give back de_kept
    end
    to sorted_keys(sk_entries)
        set sk_result to []
        for each sk_pair in sk_entries.entries
            set sk_result to push(sk_result, sk_pair[0])
        end
        give back sort(sk_result)
    end
    to sorted_entries(se_entries)
        set se_result to []
        for each se_pair in se_entries.entries
            set se_result to push(se_result, {key: se_pair[0], value: se_pair[1]})
        end
        give back sort(se_result, "key")
    end
    to op_valid(ov_op)
        if not is_record(ov_op) then
            give back {ok: no, message: "operation is not an object"}
        end
        if not is_text(ov_op.op) then
            give back {ok: no, message: "operation has no op field"}
        end
        if ov_op.op is OP_PUT then
            if not is_key(ov_op.key) then
                give back {ok: no, message: "put operation has an invalid key"}
            end
            if not is_text(ov_op.value) then
                give back {ok: no, message: "put operation has a non-text value"}
            end
            give back {ok: yes, message: ""}
        end
        if ov_op.op is OP_DELETE then
            if not is_key(ov_op.key) then
                give back {ok: no, message: "delete operation has an invalid key"}
            end
            give back {ok: yes, message: ""}
        end
        give back {ok: no, message: "unknown operation: " + to_text(ov_op.op)}
    end
    to ops_valid(os_ops)
        if not is_list(os_ops) then
            give back {ok: no, message: "batch operations are not a list"}
        end
        for each os_op in os_ops
            set os_checked to op_valid(os_op)
            if os_checked.ok is no then
                give back os_checked
            end
        end
        give back {ok: yes, message: ""}
    end
    to record_valid(rv_record)
        if not is_record(rv_record) then
            give back {ok: no, message: "record is not an object"}
        end
        if not is_number(rv_record.v) then
            give back {ok: no, message: "record has no format version"}
        end
        if rv_record.v is not FORMAT_VERSION then
            give back {ok: no, message: "unsupported format version: " + to_text(rv_record.v)}
        end
        if not is_number(rv_record.seq) then
            give back {ok: no, message: "record has no sequence number"}
        end
        if rv_record.seq < 1 then
            give back {ok: no, message: "record sequence must be positive"}
        end
        if floor(rv_record.seq) is not rv_record.seq then
            give back {ok: no, message: "record sequence must be a whole number"}
        end
        if not is_text(rv_record.op) then
            give back {ok: no, message: "record has no operation"}
        end
        if rv_record.op is OP_PUT then
            if not is_key(rv_record.key) then
                give back {ok: no, message: "put record has an invalid key"}
            end
            if not is_text(rv_record.value) then
                give back {ok: no, message: "put record has a non-text value"}
            end
            give back {ok: yes, message: ""}
        end
        if rv_record.op is OP_DELETE then
            if not is_key(rv_record.key) then
                give back {ok: no, message: "delete record has an invalid key"}
            end
            give back {ok: yes, message: ""}
        end
        if rv_record.op is OP_BATCH then
            give back ops_valid(rv_record.ops)
        end
        give back {ok: no, message: "unknown record operation: " + to_text(rv_record.op)}
    end
    to apply_op(ao_entries, ao_op)
        if ao_op.op is OP_PUT then
            give back put_entry(ao_entries, ao_op.key, ao_op.value)
        end
        give back delete_entry(ao_entries, ao_op.key)
    end
    to apply_record(ar_entries, ar_record)
        if ar_record.op is OP_PUT then
            give back put_entry(ar_entries, ar_record.key, ar_record.value)
        end
        if ar_record.op is OP_DELETE then
            give back delete_entry(ar_entries, ar_record.key)
        end
        set ar_updated to ar_entries
        for each ar_op in ar_record.ops
            set ar_updated to apply_op(ar_updated, ar_op)
        end
        give back ar_updated
    end
    to format_record(fr_record)
        set fr_payload to json.stringify(fr_record)
        give back hash_sha256(fr_payload) + " " + fr_payload + "\n"
    end
    to parse_record_line(pl_line)
        if trim(pl_line) is "" then
            give back {ok: no, record: nothing, message: "blank line"}
        end
        set pl_separator to text.index_of(pl_line, " ")
        if pl_separator is nothing then
            give back {ok: no, record: nothing, message: "record has no checksum separator"}
        end
        if pl_separator is 0 then
            give back {ok: no, record: nothing, message: "record has an empty checksum"}
        end
        set pl_checksum to text.slice(pl_line, 0, pl_separator)
        set pl_payload to text.slice(pl_line, pl_separator + 1, length(pl_line) - pl_separator - 1)
        if hash_sha256(pl_payload) is not pl_checksum then
            give back {ok: no, record: nothing, message: "record checksum does not match"}
        end
        set pl_record to nothing
        try
            set pl_record to json.parse(pl_payload)
        catch error
            give back {ok: no, record: nothing, message: "record is not valid JSON"}
        end
        set pl_checked to record_valid(pl_record)
        if pl_checked.ok is no then
            give back {ok: no, record: nothing, message: pl_checked.message}
        end
        give back {ok: yes, record: pl_record, message: ""}
    end
    to append_line(al_path, al_line)
        try
            files.append(al_path, al_line)
            give back {ok: yes, message: ""}
        catch error of Error al_problem
            give back {ok: no, message: al_problem.message}
        end
    end
    to rewrite_wal(rw_path, rw_lines)
        set rw_content to ""
        if length(rw_lines) > 0 then
            set rw_content to join(rw_lines, "\n") + "\n"
        end
        set rw_temporary to rw_path + ".tmp"
        try
            files.write(rw_temporary, rw_content)
            files.rename(rw_temporary, rw_path)
            give back {ok: yes, message: ""}
        catch error of Error rw_problem
            give back {ok: no, message: rw_problem.message}
        end
    end
    to open_store(op_path)
        if not is_text(op_path) then
            give back {ok: no, state: empty_state(""), repaired: no, dropped: 0, records: 0, message: "Store path must be text."}
        end
        if trim(op_path) is "" then
            give back {ok: no, state: empty_state(op_path), repaired: no, dropped: 0, records: 0, message: "Store path must not be empty."}
        end
        set op_state to empty_state(op_path)
        if not files.exists(op_path) then
            give back {ok: yes, state: op_state, repaired: no, dropped: 0, records: 0, message: ""}
        end
        set op_lines to []
        try
            set op_lines to files.lines(op_path)
        catch error of Error op_problem
            give back {ok: no, state: op_state, repaired: no, dropped: 0, records: 0, message: "Cannot read store: " + op_problem.message}
        end
        set op_entries to empty_entries()
        set op_valid_lines to []
        set op_expected to 1
        set op_records to 0
        set op_dropped to 0
        set op_broken to no
        for each op_line in op_lines
            if trim(op_line) is not "" then
                if op_broken is yes then
                    set op_dropped to op_dropped + 1
                else
                    set op_parsed to parse_record_line(op_line)
                    if op_parsed.ok is no then
                        set op_broken to yes
                        set op_dropped to op_dropped + 1
                    else if op_parsed.record.seq is not op_expected then
                        set op_broken to yes
                        set op_dropped to op_dropped + 1
                    else
                        set op_entries to apply_record(op_entries, op_parsed.record)
                        set op_valid_lines to push(op_valid_lines, op_line)
                        set op_records to op_records + 1
                        set op_expected to op_expected + 1
                    end
                end
            end
        end
        set op_repaired to no
        if op_broken is yes then
            set op_rewritten to rewrite_wal(op_path, op_valid_lines)
            if op_rewritten.ok is no then
                give back {ok: no, state: op_state, repaired: no, dropped: op_dropped, records: op_records, message: "Cannot repair store: " + op_rewritten.message}
            end
            set op_repaired to yes
        end
        set op_state to {path: op_path, entries: op_entries, next_seq: op_expected, records: op_records, repaired: op_repaired, dropped: op_dropped, recovered: op_records > 0}
        give back {ok: yes, state: op_state, repaired: op_repaired, dropped: op_dropped, records: op_records, message: ""}
    end
    to put(pu_state, pu_key, pu_value)
        if not is_key(pu_key) then
            give back {ok: no, state: pu_state, message: "Key must be non-empty text."}
        end
        if not is_text(pu_value) then
            give back {ok: no, state: pu_state, message: "Value must be text."}
        end
        set pu_record to {v: FORMAT_VERSION, op: OP_PUT, seq: pu_state.next_seq, key: pu_key, value: pu_value}
        set pu_appended to append_line(pu_state.path, format_record(pu_record))
        if pu_appended.ok is no then
            give back {ok: no, state: pu_state, message: "Cannot append to store: " + pu_appended.message}
        end
        set pu_next_state to {path: pu_state.path, entries: put_entry(pu_state.entries, pu_key, pu_value), next_seq: pu_state.next_seq + 1, records: pu_state.records + 1, repaired: pu_state.repaired, dropped: pu_state.dropped, recovered: pu_state.recovered}
        give back {ok: yes, state: pu_next_state, message: ""}
    end
    to delete(dl_state, dl_key)
        if not is_key(dl_key) then
            give back {ok: no, state: dl_state, existed: no, message: "Key must be non-empty text."}
        end
        set dl_existing to lookup(dl_state.entries, dl_key)
        set dl_record to {v: FORMAT_VERSION, op: OP_DELETE, seq: dl_state.next_seq, key: dl_key}
        set dl_appended to append_line(dl_state.path, format_record(dl_record))
        if dl_appended.ok is no then
            give back {ok: no, state: dl_state, existed: dl_existing.found, message: "Cannot append to store: " + dl_appended.message}
        end
        set dl_next_state to {path: dl_state.path, entries: delete_entry(dl_state.entries, dl_key), next_seq: dl_state.next_seq + 1, records: dl_state.records + 1, repaired: dl_state.repaired, dropped: dl_state.dropped, recovered: dl_state.recovered}
        give back {ok: yes, state: dl_next_state, existed: dl_existing.found, message: ""}
    end
    to get(gt_state, gt_key)
        if not is_key(gt_key) then
            give back {ok: no, found: no, value: nothing, message: "Key must be non-empty text."}
        end
        set gt_existing to lookup(gt_state.entries, gt_key)
        give back {ok: yes, found: gt_existing.found, value: gt_existing.value, message: ""}
    end
    to key_exists(ke_state, ke_key)
        if not is_key(ke_key) then
            give back no
        end
        give back lookup(ke_state.entries, ke_key).found
    end
    to key_list(kl_state)
        give back sorted_keys(kl_state.entries)
    end
    to entry_list(el_state)
        give back sorted_entries(el_state.entries)
    end
    to scan(sc_state, sc_prefix)
        set sc_clean_prefix to ""
        if is_text(sc_prefix) then
            set sc_clean_prefix to sc_prefix
        end
        set sc_result to []
        for each sc_entry in sorted_entries(sc_state.entries)
            if starts_with(sc_entry.key, sc_clean_prefix) then
                set sc_result to push(sc_result, sc_entry)
            end
        end
        give back sc_result
    end
    to write_batch(wb_state, wb_ops)
        set wb_checked to ops_valid(wb_ops)
        if wb_checked.ok is no then
            give back {ok: no, state: wb_state, applied: 0, message: wb_checked.message}
        end
        if length(wb_ops) is 0 then
            give back {ok: yes, state: wb_state, applied: 0, message: ""}
        end
        set wb_record to {v: FORMAT_VERSION, op: OP_BATCH, seq: wb_state.next_seq, ops: wb_ops}
        set wb_appended to append_line(wb_state.path, format_record(wb_record))
        if wb_appended.ok is no then
            give back {ok: no, state: wb_state, applied: 0, message: "Cannot append to store: " + wb_appended.message}
        end
        set wb_next_state to {path: wb_state.path, entries: apply_record(wb_state.entries, wb_record), next_seq: wb_state.next_seq + 1, records: wb_state.records + 1, repaired: wb_state.repaired, dropped: wb_state.dropped, recovered: wb_state.recovered}
        give back {ok: yes, state: wb_next_state, applied: length(wb_ops), message: ""}
    end
    to begin_transaction(bt_state)
        give back {ok: yes, tx: {state: bt_state, ops: []}, message: ""}
    end
    to tx_put(tp_tx, tp_key, tp_value)
        if not is_key(tp_key) then
            give back {ok: no, tx: tp_tx, message: "Key must be non-empty text."}
        end
        if not is_text(tp_value) then
            give back {ok: no, tx: tp_tx, message: "Value must be text."}
        end
        set tp_op to {op: OP_PUT, key: tp_key, value: tp_value}
        give back {ok: yes, tx: {state: tp_tx.state, ops: push(tp_tx.ops, tp_op)}, message: ""}
    end
    to tx_delete(td_tx, td_key)
        if not is_key(td_key) then
            give back {ok: no, tx: td_tx, message: "Key must be non-empty text."}
        end
        set td_op to {op: OP_DELETE, key: td_key}
        give back {ok: yes, tx: {state: td_tx.state, ops: push(td_tx.ops, td_op)}, message: ""}
    end
    to commit(cm_tx)
        set cm_result to write_batch(cm_tx.state, cm_tx.ops)
        give back {ok: cm_result.ok, state: cm_result.state, applied: cm_result.applied, message: cm_result.message}
    end
    to rollback(rb_tx)
        give back {ok: yes, state: rb_tx.state, message: ""}
    end
    to compact(cp_state)
        set cp_before to cp_state.records
        set cp_ops to []
        for each cp_entry in sorted_entries(cp_state.entries)
            set cp_ops to push(cp_ops, {op: OP_PUT, key: cp_entry.key, value: cp_entry.value})
        end
        set cp_content to ""
        set cp_after to 0
        set cp_next_seq to 1
        if length(cp_ops) > 0 then
            set cp_record to {v: FORMAT_VERSION, op: OP_BATCH, seq: 1, ops: cp_ops}
            set cp_content to format_record(cp_record)
            set cp_after to 1
            set cp_next_seq to 2
        end
        set cp_temporary to cp_state.path + ".compact"
        try
            files.write(cp_temporary, cp_content)
            files.rename(cp_temporary, cp_state.path)
        catch error of Error cp_problem
            give back {ok: no, state: cp_state, before_records: cp_before, after_records: cp_before, message: "Cannot compact store: " + cp_problem.message}
        end
        set cp_next_state to {path: cp_state.path, entries: cp_state.entries, next_seq: cp_next_seq, records: cp_after, repaired: no, dropped: 0, recovered: cp_state.recovered}
        give back {ok: yes, state: cp_next_state, before_records: cp_before, after_records: cp_after, message: ""}
    end
    to stats(st_state)
        give back {ok: yes, keys: length(st_state.entries.entries), records: st_state.records, next_seq: st_state.next_seq, repaired: st_state.repaired, dropped: st_state.dropped, recovered: st_state.recovered, path: st_state.path, message: ""}
    end
    to close_store(cs_state)
        give back {ok: yes, state: cs_state, message: ""}
    end
    to format_entry(fe_entry)
        give back fe_entry.key + " = " + fe_entry.value
    end
    to usage()
        give back "app-kv - embedded ACID key-value store with an append-only WAL\n\nUsage:\n  rb run src/app-kv.rb [--db PATH] <command> [options]\n\nCommands:\n  put KEY VALUE...            Store a value\n  get KEY                     Print a value\n  delete KEY                  Delete a key\n  has KEY                     Print yes or no\n  keys [PREFIX]               List keys, optionally by prefix\n  list [PREFIX]               List key = value entries\n  scan PREFIX                 List entries under a prefix\n  stats                       Show store statistics\n  compact                     Rewrite the WAL with only live keys\n  recover                     Open the store and report recovery\n  txn [--put KEY VALUE]... [--delete KEY]...\n                              Commit a batch atomically\n  help                        Show this help\n\nThe default store is .app-kv.wal. Every mutation is appended to the WAL\nbefore it is applied in memory, and every record carries a SHA-256 checksum.\nTorn or corrupt tails are dropped and repaired on open."
    end
    to command_error(ce_message)
        give back {ok: no, output: "", message: ce_message, changed: no}
    end
    to command_success(csu_output, csu_changed)
        give back {ok: yes, output: csu_output, message: "", changed: csu_changed}
    end
    to parse_txn_args(pt_arguments)
        set pt_ops to []
        set pt_index to 0
        while pt_index < length(pt_arguments)
            set pt_token to pt_arguments[pt_index]
            if pt_token is "--put" then
                if pt_index + 2 >= length(pt_arguments) then
                    give back {ok: no, ops: [], message: "--put needs a key and a value."}
                end
                set pt_ops to push(pt_ops, {op: OP_PUT, key: pt_arguments[pt_index + 1], value: pt_arguments[pt_index + 2]})
                set pt_index to pt_index + 3
            else if pt_token is "--delete" then
                if pt_index + 1 >= length(pt_arguments) then
                    give back {ok: no, ops: [], message: "--delete needs a key."}
                end
                set pt_ops to push(pt_ops, {op: OP_DELETE, key: pt_arguments[pt_index + 1]})
                set pt_index to pt_index + 2
            else
                give back {ok: no, ops: [], message: "Unknown transaction option: " + pt_token}
            end
        end
        give back {ok: yes, ops: pt_ops, message: ""}
    end
    to run_command(rc_path, rc_arguments)
        if length(rc_arguments) is 0 then
            give back command_error("No command. Try 'help'.")
        end
        set rc_opened to open_store(rc_path)
        if rc_opened.ok is no then
            give back command_error(rc_opened.message)
        end
        set rc_state to rc_opened.state
        set rc_command to lowercase(rc_arguments[0])
        set rc_rest to skip(rc_arguments, 1)
        if rc_command is "help" or rc_command is "--help" or rc_command is "-h" then
            give back command_success(usage(), no)
        end
        if rc_command is "put" then
            if length(rc_rest) < 2 then
                give back command_error("put needs a key and a value.")
            end
            set rc_key to rc_rest[0]
            set rc_value to join(skip(rc_rest, 1), " ")
            set rc_result to put(rc_state, rc_key, rc_value)
            if rc_result.ok is no then
                give back command_error(rc_result.message)
            end
            give back command_success("Stored " + rc_key + ".", yes)
        end
        if rc_command is "get" then
            if length(rc_rest) < 1 then
                give back command_error("get needs a key.")
            end
            set rc_result to get(rc_state, rc_rest[0])
            if rc_result.ok is no then
                give back command_error(rc_result.message)
            end
            if rc_result.found is no then
                give back command_error("Key not found: " + rc_rest[0] + ".")
            end
            give back command_success(rc_result.value, no)
        end
        if rc_command is "delete" or rc_command is "del" or rc_command is "remove" then
            if length(rc_rest) < 1 then
                give back command_error("delete needs a key.")
            end
            set rc_result to delete(rc_state, rc_rest[0])
            if rc_result.ok is no then
                give back command_error(rc_result.message)
            end
            if rc_result.existed is no then
                give back command_success("Key not found: " + rc_rest[0] + ".", no)
            end
            give back command_success("Deleted " + rc_rest[0] + ".", yes)
        end
        if rc_command is "has" then
            if length(rc_rest) < 1 then
                give back command_error("has needs a key.")
            end
            give back command_success(to_text(key_exists(rc_state, rc_rest[0])), no)
        end
        if rc_command is "keys" then
            set rc_prefix to ""
            if length(rc_rest) > 0 then
                set rc_prefix to rc_rest[0]
            end
            set rc_found to scan(rc_state, rc_prefix)
            if length(rc_found) is 0 then
                give back command_success("No keys.", no)
            end
            set rc_names to []
            for each rc_entry in rc_found
                set rc_names to push(rc_names, rc_entry.key)
            end
            give back command_success(join(rc_names, "\n"), no)
        end
        if rc_command is "scan" then
            if length(rc_rest) < 1 then
                give back command_error("scan needs a prefix.")
            end
            set rc_found to scan(rc_state, rc_rest[0])
            if length(rc_found) is 0 then
                give back command_success("No entries.", no)
            end
            set rc_lines to []
            for each rc_entry in rc_found
                set rc_lines to push(rc_lines, format_entry(rc_entry))
            end
            give back command_success(join(rc_lines, "\n"), no)
        end
        if rc_command is "list" then
            set rc_prefix to ""
            if length(rc_rest) > 0 then
                set rc_prefix to rc_rest[0]
            end
            set rc_found to scan(rc_state, rc_prefix)
            if length(rc_found) is 0 then
                give back command_success("No entries.", no)
            end
            set rc_lines to []
            for each rc_entry in rc_found
                set rc_lines to push(rc_lines, format_entry(rc_entry))
            end
            give back command_success(join(rc_lines, "\n"), no)
        end
        if rc_command is "stats" then
            set rc_summary to stats(rc_state)
            set rc_lines to ["keys: " + to_text(rc_summary.keys), "records: " + to_text(rc_summary.records), "next_seq: " + to_text(rc_summary.next_seq), "repaired: " + to_text(rc_summary.repaired), "dropped: " + to_text(rc_summary.dropped), "recovered: " + to_text(rc_summary.recovered)]
            give back command_success(join(rc_lines, "\n"), no)
        end
        if rc_command is "recover" then
            set rc_lines to ["records: " + to_text(rc_opened.records), "repaired: " + to_text(rc_opened.repaired), "dropped: " + to_text(rc_opened.dropped)]
            give back command_success(join(rc_lines, "\n"), rc_opened.repaired)
        end
        if rc_command is "compact" then
            set rc_result to compact(rc_state)
            if rc_result.ok is no then
                give back command_error(rc_result.message)
            end
            give back command_success("Compacted " + to_text(rc_result.before_records) + " records to " + to_text(rc_result.after_records) + ".", yes)
        end
        if rc_command is "txn" or rc_command is "transaction" then
            set rc_parsed to parse_txn_args(rc_rest)
            if rc_parsed.ok is no then
                give back command_error(rc_parsed.message)
            end
            set rc_tx_result to begin_transaction(rc_state)
            if rc_tx_result.ok is no then
                give back command_error(rc_tx_result.message)
            end
            set rc_tx to rc_tx_result.tx
            for each rc_op in rc_parsed.ops
                if rc_op.op is OP_PUT then
                    set rc_added to tx_put(rc_tx, rc_op.key, rc_op.value)
                else
                    set rc_added to tx_delete(rc_tx, rc_op.key)
                end
                if rc_added.ok is no then
                    give back command_error(rc_added.message)
                end
                set rc_tx to rc_added.tx
            end
            set rc_committed to commit(rc_tx)
            if rc_committed.ok is no then
                give back command_error(rc_committed.message)
            end
            give back command_success("Committed " + to_text(rc_committed.applied) + " operation(s).", yes)
        end
        give back command_error("Unknown command '" + rc_command + "'. Try 'help'.")
    end
    to main(mn_arguments)
        set mn_store_path to default_path()
        set mn_args to mn_arguments
        if length(mn_args) >= 2 then
            if mn_args[0] is "--db" or mn_args[0] is "-f" then
                set mn_store_path to mn_args[1]
                set mn_args to skip(mn_args, 2)
            end
        end
        set mn_result to run_command(mn_store_path, mn_args)
        if mn_result.ok is yes then
            if mn_result.output is not "" then
                say mn_result.output
            end
        else
            console.error("Error: " + mn_result.message)
        end
    end
    export all
end
AppKv.main(sys.argv())
