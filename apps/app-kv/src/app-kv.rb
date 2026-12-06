module AppKv
    constant FORMAT_VERSION to 1
    constant DEFAULT_PATH to ".app-kv.wal"
    constant BACKUP_FORMAT to "app-kv-backup"
    constant OP_PUT to "put"
    constant OP_DELETE to "delete"
    constant OP_BATCH to "batch"
    to default_path()
        give back DEFAULT_PATH
    end
    to empty_entries()
        give back collections.defaultdict(nothing)
    end
    to empty_versions()
        give back collections.defaultdict(nothing)
    end
    to empty_state(es_path)
        give back {path: es_path, entries: empty_entries(), versions: empty_versions(), history: [], next_seq: 1, records: 0, repaired: no, dropped: 0, recovered: no, epoch: 0}
    end
    to list_contains(lc_list, lc_value)
        for each lc_item in lc_list
            if lc_item is lc_value then
                give back yes
            end
        end
        give back no
    end
    to list_add_unique(lau_list, lau_value)
        if list_contains(lau_list, lau_value) then
            give back lau_list
        end
        give back push(lau_list, lau_value)
    end
    to write_keys(wk_ops)
        set wk_keys to []
        for each wk_op in wk_ops
            set wk_keys to list_add_unique(wk_keys, wk_op.key)
        end
        give back wk_keys
    end
    to normalize_path(np_path)
        if not is_text(np_path) then
            give back ""
        end
        set np_value to text.replace(np_path, "\\", "/")
        set np_absolute to starts_with(np_value, "/")
        set np_parts to text.split(np_value, "/")
        set np_stack to []
        for each np_part in np_parts
            if np_part is not "" and np_part is not "." then
                if np_part is ".." then
                    if length(np_stack) > 0 then
                        if np_stack[length(np_stack) - 1] is not ".." then
                            set np_stack to take(np_stack, length(np_stack) - 1)
                        else if np_absolute is no then
                            set np_stack to push(np_stack, np_part)
                        end
                    else if np_absolute is no then
                        set np_stack to push(np_stack, np_part)
                    end
                else
                    set np_stack to push(np_stack, np_part)
                end
            end
        end
        if np_absolute is yes then
            give back "/" + join(np_stack, "/")
        end
        if length(np_stack) is 0 then
            give back "."
        end
        give back join(np_stack, "/")
    end
    to paths_alias(pa_left, pa_right)
        give back normalize_path(pa_left) is normalize_path(pa_right)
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
    to versions_of(vo_versions, vo_key)
        set vo_found to lookup(vo_versions, vo_key)
        if vo_found.found is yes then
            give back vo_found.value
        end
        give back []
    end
    to version_add(va_versions, va_key, va_version)
        give back collections.put(va_versions, va_key, push(versions_of(va_versions, va_key), va_version))
    end
    to versions_apply_op(vao_versions, vao_op, vao_seq)
        if vao_op.op is OP_PUT then
            give back version_add(vao_versions, vao_op.key, {seq: vao_seq, op: OP_PUT, value: vao_op.value})
        end
        give back version_add(vao_versions, vao_op.key, {seq: vao_seq, op: OP_DELETE, value: nothing})
    end
    to versions_apply_record(var_versions, var_record)
        if var_record.op is OP_PUT then
            give back version_add(var_versions, var_record.key, {seq: var_record.seq, op: OP_PUT, value: var_record.value})
        end
        if var_record.op is OP_DELETE then
            give back version_add(var_versions, var_record.key, {seq: var_record.seq, op: OP_DELETE, value: nothing})
        end
        set var_updated to var_versions
        for each var_op in var_record.ops
            set var_updated to versions_apply_op(var_updated, var_op, var_record.seq)
        end
        give back var_updated
    end
    to latest_seq(ls_versions, ls_key)
        set ls_list to versions_of(ls_versions, ls_key)
        if length(ls_list) is 0 then
            give back 0
        end
        give back ls_list[length(ls_list) - 1].seq
    end
    to entries_at(ea_versions, ea_seq)
        set ea_entries to empty_entries()
        if ea_seq < 1 then
            give back ea_entries
        end
        for each ea_pair in ea_versions.entries
            set ea_chosen to nothing
            for each ea_version in ea_pair[1]
                if ea_version.seq <= ea_seq then
                    set ea_chosen to ea_version
                end
            end
            if ea_chosen is not nothing then
                if ea_chosen.op is OP_PUT then
                    set ea_entries to put_entry(ea_entries, ea_pair[0], ea_chosen.value)
                end
            end
        end
        give back ea_entries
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
    to wal_terminated(wt_path)
        try
            set wt_text to files.read(wt_path)
            if wt_text is "" then
                give back yes
            end
            give back ends_with(wt_text, "\n")
        catch error of Error wt_problem
            give back yes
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
        set op_versions to empty_versions()
        set op_history to []
        set op_valid_lines to []
        set op_expected to 1
        set op_records to 0
        set op_dropped to 0
        set op_broken to no
        set op_epoch to 0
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
                        set op_versions to versions_apply_record(op_versions, op_parsed.record)
                        set op_history to push(op_history, op_parsed.record)
                        if is_number(op_parsed.record.gen) then
                            if op_parsed.record.gen > op_epoch then
                                set op_epoch to op_parsed.record.gen
                            end
                        end
                        set op_valid_lines to push(op_valid_lines, op_line)
                        set op_records to op_records + 1
                        set op_expected to op_expected + 1
                    end
                end
            end
        end
        set op_repaired to no
        set op_needs_repair to op_broken
        if op_broken is no then
            if wal_terminated(op_path) is no then
                set op_needs_repair to yes
            end
        end
        if op_needs_repair is yes then
            set op_rewritten to rewrite_wal(op_path, op_valid_lines)
            if op_rewritten.ok is no then
                give back {ok: no, state: op_state, repaired: no, dropped: op_dropped, records: op_records, message: "Cannot repair store: " + op_rewritten.message}
            end
            set op_repaired to yes
        end
        set op_state to {path: op_path, entries: op_entries, versions: op_versions, history: op_history, next_seq: op_expected, records: op_records, repaired: op_repaired, dropped: op_dropped, recovered: op_records > 0, epoch: op_epoch}
        give back {ok: yes, state: op_state, repaired: op_repaired, dropped: op_dropped, records: op_records, message: ""}
    end
    to put(pu_state, pu_key, pu_value)
        if not is_key(pu_key) then
            give back {ok: no, state: pu_state, message: "Key must be non-empty text."}
        end
        if not is_text(pu_value) then
            give back {ok: no, state: pu_state, message: "Value must be text."}
        end
        set pu_record to {v: FORMAT_VERSION, op: OP_PUT, seq: pu_state.next_seq, key: pu_key, value: pu_value, gen: pu_state.epoch}
        set pu_appended to append_line(pu_state.path, format_record(pu_record))
        if pu_appended.ok is no then
            give back {ok: no, state: pu_state, message: "Cannot append to store: " + pu_appended.message}
        end
        set pu_next_state to {path: pu_state.path, entries: put_entry(pu_state.entries, pu_key, pu_value), versions: versions_apply_record(pu_state.versions, pu_record), history: push(pu_state.history, pu_record), next_seq: pu_state.next_seq + 1, records: pu_state.records + 1, repaired: pu_state.repaired, dropped: pu_state.dropped, recovered: pu_state.recovered, epoch: pu_state.epoch}
        give back {ok: yes, state: pu_next_state, message: ""}
    end
    to delete(dl_state, dl_key)
        if not is_key(dl_key) then
            give back {ok: no, state: dl_state, existed: no, message: "Key must be non-empty text."}
        end
        set dl_existing to lookup(dl_state.entries, dl_key)
        set dl_record to {v: FORMAT_VERSION, op: OP_DELETE, seq: dl_state.next_seq, key: dl_key, gen: dl_state.epoch}
        set dl_appended to append_line(dl_state.path, format_record(dl_record))
        if dl_appended.ok is no then
            give back {ok: no, state: dl_state, existed: dl_existing.found, message: "Cannot append to store: " + dl_appended.message}
        end
        set dl_next_state to {path: dl_state.path, entries: delete_entry(dl_state.entries, dl_key), versions: versions_apply_record(dl_state.versions, dl_record), history: push(dl_state.history, dl_record), next_seq: dl_state.next_seq + 1, records: dl_state.records + 1, repaired: dl_state.repaired, dropped: dl_state.dropped, recovered: dl_state.recovered, epoch: dl_state.epoch}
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
        if not is_text(sc_prefix) then
            give back []
        end
        set sc_result to []
        for each sc_entry in sorted_entries(sc_state.entries)
            if starts_with(sc_entry.key, sc_prefix) then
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
        set wb_record to {v: FORMAT_VERSION, op: OP_BATCH, seq: wb_state.next_seq, ops: wb_ops, gen: wb_state.epoch}
        set wb_appended to append_line(wb_state.path, format_record(wb_record))
        if wb_appended.ok is no then
            give back {ok: no, state: wb_state, applied: 0, message: "Cannot append to store: " + wb_appended.message}
        end
        set wb_next_state to {path: wb_state.path, entries: apply_record(wb_state.entries, wb_record), versions: versions_apply_record(wb_state.versions, wb_record), history: push(wb_state.history, wb_record), next_seq: wb_state.next_seq + 1, records: wb_state.records + 1, repaired: wb_state.repaired, dropped: wb_state.dropped, recovered: wb_state.recovered, epoch: wb_state.epoch}
        give back {ok: yes, state: wb_next_state, applied: length(wb_ops), message: ""}
    end
    to make_snapshot(ms_state, ms_seq)
        set ms_entries to entries_at(ms_state.versions, ms_seq)
        give back {ok: yes, snapshot: {seq: ms_seq, epoch: ms_state.epoch, entries: ms_entries, path: ms_state.path, created: time.now().seconds}, message: ""}
    end
    to snapshot(sn_state)
        give back make_snapshot(sn_state, sn_state.next_seq - 1)
    end
    to snapshot_at(sa_state, sa_seq)
        if not is_number(sa_seq) then
            give back {ok: no, snapshot: nothing, message: "Snapshot sequence must be a number."}
        end
        if floor(sa_seq) is not sa_seq then
            give back {ok: no, snapshot: nothing, message: "Snapshot sequence must be a whole number."}
        end
        set sa_clean to sa_seq
        if sa_clean < 0 then
            set sa_clean to 0
        end
        if sa_clean > sa_state.next_seq - 1 then
            set sa_clean to sa_state.next_seq - 1
        end
        give back make_snapshot(sa_state, sa_clean)
    end
    to snapshot_get(sg_snapshot, sg_key)
        if not is_key(sg_key) then
            give back {ok: no, found: no, value: nothing, message: "Key must be non-empty text."}
        end
        set sg_existing to lookup(sg_snapshot.entries, sg_key)
        give back {ok: yes, found: sg_existing.found, value: sg_existing.value, message: ""}
    end
    to snapshot_has(sh_snapshot, sh_key)
        if not is_key(sh_key) then
            give back no
        end
        give back lookup(sh_snapshot.entries, sh_key).found
    end
    to snapshot_key_list(sk_snapshot)
        give back sorted_keys(sk_snapshot.entries)
    end
    to snapshot_entry_list(se_snapshot)
        give back sorted_entries(se_snapshot.entries)
    end
    to snapshot_scan(ss_snapshot, ss_prefix)
        if not is_text(ss_prefix) then
            give back []
        end
        set ss_result to []
        for each ss_entry in sorted_entries(ss_snapshot.entries)
            if starts_with(ss_entry.key, ss_prefix) then
                set ss_result to push(ss_result, ss_entry)
            end
        end
        give back ss_result
    end
    to snapshot_stats(sst_snapshot)
        give back {ok: yes, seq: sst_snapshot.seq, epoch: sst_snapshot.epoch, keys: length(sst_snapshot.entries.entries), path: sst_snapshot.path, created: sst_snapshot.created, message: ""}
    end
    to version_list(vl_state, vl_key)
        if not is_key(vl_key) then
            give back []
        end
        give back versions_of(vl_state.versions, vl_key)
    end
    to begin_transaction(bt_state)
        set bt_seq to bt_state.next_seq - 1
        set bt_snapshot to {seq: bt_seq, epoch: bt_state.epoch, entries: entries_at(bt_state.versions, bt_seq), path: bt_state.path, created: time.now().seconds}
        give back {ok: yes, tx: {state: bt_state, ops: [], snapshot: bt_snapshot, read_seq: bt_seq, epoch: bt_state.epoch}, message: ""}
    end
    to tx_get(tg_tx, tg_key)
        if not is_key(tg_key) then
            give back {ok: no, found: no, value: nothing, message: "Key must be non-empty text."}
        end
        set tg_existing to lookup(tg_tx.snapshot.entries, tg_key)
        give back {ok: yes, found: tg_existing.found, value: tg_existing.value, message: ""}
    end
    to tx_has(th_tx, th_key)
        if not is_key(th_key) then
            give back no
        end
        give back lookup(th_tx.snapshot.entries, th_key).found
    end
    to tx_keys(tk_tx)
        give back sorted_keys(tk_tx.snapshot.entries)
    end
    to tx_entries(te_tx)
        give back sorted_entries(te_tx.snapshot.entries)
    end
    to tx_scan(ts_tx, ts_prefix)
        if not is_text(ts_prefix) then
            give back []
        end
        set ts_result to []
        for each ts_entry in sorted_entries(ts_tx.snapshot.entries)
            if starts_with(ts_entry.key, ts_prefix) then
                set ts_result to push(ts_result, ts_entry)
            end
        end
        give back ts_result
    end
    to tx_put(tp_tx, tp_key, tp_value)
        if not is_key(tp_key) then
            give back {ok: no, tx: tp_tx, message: "Key must be non-empty text."}
        end
        if not is_text(tp_value) then
            give back {ok: no, tx: tp_tx, message: "Value must be text."}
        end
        set tp_op to {op: OP_PUT, key: tp_key, value: tp_value}
        give back {ok: yes, tx: {state: tp_tx.state, ops: push(tp_tx.ops, tp_op), snapshot: tp_tx.snapshot, read_seq: tp_tx.read_seq, epoch: tp_tx.epoch}, message: ""}
    end
    to tx_delete(td_tx, td_key)
        if not is_key(td_key) then
            give back {ok: no, tx: td_tx, message: "Key must be non-empty text."}
        end
        set td_op to {op: OP_DELETE, key: td_key}
        give back {ok: yes, tx: {state: td_tx.state, ops: push(td_tx.ops, td_op), snapshot: td_tx.snapshot, read_seq: td_tx.read_seq, epoch: td_tx.epoch}, message: ""}
    end
    to check_conflicts(cc_tx, cc_current)
        if cc_tx.epoch is not cc_current.epoch then
            give back {conflict: yes, message: "Store was compacted after the transaction began."}
        end
        for each cc_key in write_keys(cc_tx.ops)
            if latest_seq(cc_current.versions, cc_key) > cc_tx.read_seq then
                give back {conflict: yes, message: "Write conflict on key '" + cc_key + "'."}
            end
        end
        give back {conflict: no, message: ""}
    end
    to commit(cm_tx)
        if length(cm_tx.ops) is 0 then
            give back {ok: yes, state: cm_tx.state, applied: 0, conflict: no, message: ""}
        end
        set cm_opened to open_store(cm_tx.state.path)
        if cm_opened.ok is no then
            give back {ok: no, state: cm_tx.state, applied: 0, conflict: no, message: cm_opened.message}
        end
        set cm_current to cm_opened.state
        set cm_checked to check_conflicts(cm_tx, cm_current)
        if cm_checked.conflict is yes then
            give back {ok: no, state: cm_current, applied: 0, conflict: yes, message: cm_checked.message}
        end
        set cm_result to write_batch(cm_current, cm_tx.ops)
        give back {ok: cm_result.ok, state: cm_result.state, applied: cm_result.applied, conflict: no, message: cm_result.message}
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
        set cp_epoch to 0
        set cp_content to ""
        set cp_after to 0
        set cp_next_seq to 1
        set cp_versions to empty_versions()
        set cp_history to []
        if length(cp_ops) > 0 then
            set cp_epoch to cp_state.epoch + 1
            set cp_record to {v: FORMAT_VERSION, op: OP_BATCH, seq: 1, ops: cp_ops, gen: cp_epoch}
            set cp_content to format_record(cp_record)
            set cp_after to 1
            set cp_next_seq to 2
            set cp_versions to versions_apply_record(cp_versions, cp_record)
            set cp_history to [cp_record]
        else if length(cp_state.history) > 0 or cp_state.epoch > 0 then
            set cp_epoch to cp_state.epoch + 1
            set cp_record to {v: FORMAT_VERSION, op: OP_BATCH, seq: 1, ops: [], gen: cp_epoch}
            set cp_content to format_record(cp_record)
            set cp_after to 1
            set cp_next_seq to 2
            set cp_history to [cp_record]
        end
        set cp_temporary to cp_state.path + ".compact"
        try
            files.write(cp_temporary, cp_content)
            files.rename(cp_temporary, cp_state.path)
        catch error of Error cp_problem
            give back {ok: no, state: cp_state, before_records: cp_before, after_records: cp_before, message: "Cannot compact store: " + cp_problem.message}
        end
        set cp_next_state to {path: cp_state.path, entries: cp_state.entries, versions: cp_versions, history: cp_history, next_seq: cp_next_seq, records: cp_after, repaired: no, dropped: 0, recovered: cp_state.recovered, epoch: cp_epoch}
        give back {ok: yes, state: cp_next_state, before_records: cp_before, after_records: cp_after, message: ""}
    end
    to stats(st_state)
        give back {ok: yes, keys: length(st_state.entries.entries), records: st_state.records, next_seq: st_state.next_seq, epoch: st_state.epoch, repaired: st_state.repaired, dropped: st_state.dropped, recovered: st_state.recovered, path: st_state.path, message: ""}
    end
    to close_store(cs_state)
        give back {ok: yes, state: cs_state, message: ""}
    end
    to split_header(sh_text)
        set sh_index to text.index_of(sh_text, "\n")
        if sh_index is nothing then
            give back {header_text: sh_text, body: ""}
        end
        give back {header_text: text.slice(sh_text, 0, sh_index), body: text.slice(sh_text, sh_index + 1, length(sh_text) - sh_index - 1)}
    end
    to backup_header(bh_state, bh_body)
        give back {format: BACKUP_FORMAT, v: FORMAT_VERSION, source: bh_state.path, seq: bh_state.next_seq - 1, records: length(bh_state.history), keys: length(bh_state.entries.entries), created: time.now().seconds, body_sha256: hash_sha256(bh_body)}
    end
    to backup(bk_state, bk_path)
        if not is_text(bk_path) then
            give back {ok: no, backup_path: bk_path, seq: 0, records: 0, keys: 0, bytes: 0, checksum: "", message: "Backup path must be text."}
        end
        if trim(bk_path) is "" then
            give back {ok: no, backup_path: bk_path, seq: 0, records: 0, keys: 0, bytes: 0, checksum: "", message: "Backup path must not be empty."}
        end
        if paths_alias(bk_path, bk_state.path) or paths_alias(bk_path + ".tmp", bk_state.path) then
            give back {ok: no, backup_path: bk_path, seq: 0, records: 0, keys: 0, bytes: 0, checksum: "", message: "Backup path must differ from the live store path."}
        end
        set bk_body to ""
        for each bk_record in bk_state.history
            set bk_body to bk_body + format_record(bk_record)
        end
        set bk_header to backup_header(bk_state, bk_body)
        set bk_content to json.stringify(bk_header) + "\n" + bk_body
        set bk_temporary to bk_path + ".tmp"
        try
            files.write(bk_temporary, bk_content)
            files.rename(bk_temporary, bk_path)
        catch error of Error bk_problem
            give back {ok: no, backup_path: bk_path, seq: 0, records: 0, keys: 0, bytes: 0, checksum: "", message: "Cannot write backup: " + bk_problem.message}
        end
        give back {ok: yes, backup_path: bk_path, seq: bk_header.seq, records: bk_header.records, keys: bk_header.keys, bytes: length(bk_content), checksum: bk_header.body_sha256, message: ""}
    end
    to backup_failure(bf_message)
        give back {ok: no, header: nothing, records: [], lines: [], entries: empty_entries(), versions: empty_versions(), message: bf_message}
    end
    to read_backup(rb_path)
        if not is_text(rb_path) then
            give back backup_failure("Backup path must be text.")
        end
        if trim(rb_path) is "" then
            give back backup_failure("Backup path must not be empty.")
        end
        if not files.exists(rb_path) then
            give back backup_failure("Backup not found: " + rb_path)
        end
        set rb_text to ""
        try
            set rb_text to files.read(rb_path)
        catch error of Error rb_problem
            give back backup_failure("Cannot read backup: " + rb_problem.message)
        end
        set rb_split to split_header(rb_text)
        if trim(rb_split.header_text) is "" then
            give back backup_failure("Backup has no manifest.")
        end
        set rb_header to nothing
        try
            set rb_header to json.parse(rb_split.header_text)
        catch error of Error rb_parse_error
            give back backup_failure("Backup manifest is not valid JSON.")
        end
        if not is_record(rb_header) then
            give back backup_failure("Backup manifest is not an object.")
        end
        if rb_header.format is not BACKUP_FORMAT then
            give back backup_failure("Backup manifest has an unknown format.")
        end
        if rb_header.v is not FORMAT_VERSION then
            give back backup_failure("Backup manifest has an unsupported version.")
        end
        if not is_number(rb_header.seq) then
            give back backup_failure("Backup manifest has no sequence.")
        end
        if not is_number(rb_header.records) then
            give back backup_failure("Backup manifest has no record count.")
        end
        if not is_number(rb_header.keys) then
            give back backup_failure("Backup manifest has no key count.")
        end
        if not is_text(rb_header.body_sha256) then
            give back backup_failure("Backup manifest has no body checksum.")
        end
        if hash_sha256(rb_split.body) is not rb_header.body_sha256 then
            give back backup_failure("Backup body checksum does not match its manifest.")
        end
        set rb_entries to empty_entries()
        set rb_versions to empty_versions()
        set rb_records to []
        set rb_lines to []
        set rb_expected to 1
        if rb_split.body is not "" then
            for each rb_line in text.split(rb_split.body, "\n")
                if trim(rb_line) is not "" then
                    set rb_parsed to parse_record_line(rb_line)
                    if rb_parsed.ok is no then
                        give back backup_failure("Backup record is invalid: " + rb_parsed.message)
                    end
                    if rb_parsed.record.seq is not rb_expected then
                        give back backup_failure("Backup sequence gap at " + to_text(rb_expected) + ".")
                    end
                    set rb_entries to apply_record(rb_entries, rb_parsed.record)
                    set rb_versions to versions_apply_record(rb_versions, rb_parsed.record)
                    set rb_records to push(rb_records, rb_parsed.record)
                    set rb_lines to push(rb_lines, rb_line)
                    set rb_expected to rb_expected + 1
                end
            end
        end
        if length(rb_records) is not rb_header.records then
            give back backup_failure("Backup record count does not match its manifest.")
        end
        if length(rb_entries.entries) is not rb_header.keys then
            give back backup_failure("Backup key count does not match its manifest.")
        end
        if rb_header.seq is not length(rb_records) then
            give back backup_failure("Backup sequence does not match its manifest.")
        end
        give back {ok: yes, header: rb_header, records: rb_records, lines: rb_lines, entries: rb_entries, versions: rb_versions, message: ""}
    end
    to backup_info(bi_path)
        set bi_read to read_backup(bi_path)
        if bi_read.ok is no then
            give back {ok: no, path: bi_path, seq: 0, records: 0, keys: 0, created: 0, checksum: "", source: "", message: bi_read.message}
        end
        give back {ok: yes, path: bi_path, seq: bi_read.header.seq, records: bi_read.header.records, keys: bi_read.header.keys, created: bi_read.header.created, checksum: bi_read.header.body_sha256, source: bi_read.header.source, message: ""}
    end
    to restore(rs_path, rs_target)
        if not is_text(rs_target) then
            give back {ok: no, state: empty_state(""), restored: no, seq: 0, records: 0, keys: 0, message: "Restore target must be text."}
        end
        if trim(rs_target) is "" then
            give back {ok: no, state: empty_state(rs_target), restored: no, seq: 0, records: 0, keys: 0, message: "Restore target must not be empty."}
        end
        if paths_alias(rs_path, rs_target) or paths_alias(rs_path, rs_target + ".tmp") then
            give back {ok: no, state: empty_state(rs_target), restored: no, seq: 0, records: 0, keys: 0, message: "Restore target must differ from the backup path."}
        end
        set rs_read to read_backup(rs_path)
        if rs_read.ok is no then
            give back {ok: no, state: empty_state(rs_target), restored: no, seq: 0, records: 0, keys: 0, message: rs_read.message}
        end
        set rs_rewritten to rewrite_wal(rs_target, rs_read.lines)
        if rs_rewritten.ok is no then
            give back {ok: no, state: empty_state(rs_target), restored: no, seq: 0, records: 0, keys: 0, message: "Cannot restore backup: " + rs_rewritten.message}
        end
        set rs_opened to open_store(rs_target)
        if rs_opened.ok is no then
            give back {ok: no, state: empty_state(rs_target), restored: no, seq: 0, records: 0, keys: 0, message: "Cannot open restored store: " + rs_opened.message}
        end
        give back {ok: yes, state: rs_opened.state, restored: yes, seq: rs_read.header.seq, records: rs_read.header.records, keys: rs_read.header.keys, message: ""}
    end
    to format_entry(fe_entry)
        give back fe_entry.key + " = " + fe_entry.value
    end
    to usage()
        give back "app-kv - embedded ACID key-value store with an append-only WAL\n\nUsage:\n  rb run src/app-kv.rb [--db PATH] <command> [options]\n\nCommands:\n  put KEY VALUE...            Store a value\n  get KEY                     Print a value\n  getat KEY SEQ               Print a key as of a committed sequence\n  delete KEY                  Delete a key\n  has KEY                     Print yes or no\n  keys [PREFIX]               List keys, optionally by prefix\n  list [PREFIX]               List key = value entries\n  scan PREFIX                 List entries under a prefix\n  versions KEY                Show the MVCC versions of a key\n  snapshot                    Show the current MVCC snapshot\n  stats                       Show store statistics\n  compact                     Rewrite the WAL with only live keys\n  recover                     Open the store and report recovery\n  backup PATH                 Write a consistent online backup\n  backup-info PATH            Validate and describe a backup\n  restore PATH                Restore a backup into the configured store\n  txn [--put KEY VALUE]... [--delete KEY]...\n                              Commit a batch atomically\n  help                        Show this help\n\nThe default store is .app-kv.wal. Every mutation is appended to the WAL\nbefore it is applied in memory, and every record carries a SHA-256 checksum.\nTorn or corrupt tails are dropped and repaired on open. MVCC snapshots read a\nconsistent committed view, and backups are validated by a manifest checksum."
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
    to validate_command_arguments(vc_command, vc_rest)
        if not list_contains(["put", "get", "delete", "del", "remove", "has", "keys", "list", "scan", "stats", "recover", "compact", "txn", "transaction", "getat", "get-at", "versions", "snapshot", "backup"], vc_command) then
            give back {ok: no, message: "Unknown command '" + vc_command + "'. Try 'help'."}
        end
        if vc_command is "put" then
            if length(vc_rest) < 2 then
                give back {ok: no, message: "put needs a key and a value."}
            end
        end
        if vc_command is "get" then
            if length(vc_rest) < 1 then
                give back {ok: no, message: "get needs a key."}
            end
        end
        if vc_command is "delete" or vc_command is "del" or vc_command is "remove" then
            if length(vc_rest) < 1 then
                give back {ok: no, message: "delete needs a key."}
            end
        end
        if vc_command is "has" then
            if length(vc_rest) < 1 then
                give back {ok: no, message: "has needs a key."}
            end
        end
        if vc_command is "scan" then
            if length(vc_rest) < 1 then
                give back {ok: no, message: "scan needs a prefix."}
            end
        end
        if vc_command is "txn" or vc_command is "transaction" then
            set vc_parsed to parse_txn_args(vc_rest)
            if vc_parsed.ok is no then
                give back {ok: no, message: vc_parsed.message}
            end
        end
        if vc_command is "getat" or vc_command is "get-at" then
            if length(vc_rest) < 2 then
                give back {ok: no, message: "getat needs a key and a sequence."}
            end
            try
                set vc_seq to to_number(vc_rest[1])
            catch error
                give back {ok: no, message: "Sequence must be a number."}
            end
            if floor(vc_seq) is not vc_seq then
                give back {ok: no, message: "Sequence must be a whole number."}
            end
        end
        if vc_command is "versions" then
            if length(vc_rest) < 1 then
                give back {ok: no, message: "versions needs a key."}
            end
        end
        if vc_command is "backup" then
            if length(vc_rest) < 1 then
                give back {ok: no, message: "backup needs a path."}
            end
        end
        give back {ok: yes, message: ""}
    end
    to run_command(rc_path, rc_arguments)
        if length(rc_arguments) is 0 then
            give back command_error("No command. Try 'help'.")
        end
        set rc_command to lowercase(rc_arguments[0])
        set rc_rest to skip(rc_arguments, 1)
        if rc_command is "help" or rc_command is "--help" or rc_command is "-h" then
            give back command_success(usage(), no)
        end
        if rc_command is "backup-info" or rc_command is "inspect-backup" then
            if length(rc_rest) < 1 then
                give back command_error("backup-info needs a path.")
            end
            set rc_info to backup_info(rc_rest[0])
            if rc_info.ok is no then
                give back command_error(rc_info.message)
            end
            set rc_lines to ["path: " + rc_info.path, "seq: " + to_text(rc_info.seq), "records: " + to_text(rc_info.records), "keys: " + to_text(rc_info.keys), "created: " + to_text(rc_info.created), "checksum: " + rc_info.checksum]
            give back command_success(join(rc_lines, "\n"), no)
        end
        if rc_command is "restore" then
            if length(rc_rest) < 1 then
                give back command_error("restore needs a path.")
            end
            set rc_read to read_backup(rc_rest[0])
            if rc_read.ok is no then
                give back command_error(rc_read.message)
            end
            set rc_result to restore(rc_rest[0], rc_path)
            if rc_result.ok is no then
                give back command_error(rc_result.message)
            end
            give back command_success("Restored " + to_text(rc_result.records) + " records into " + rc_path + ".", yes)
        end
        set rc_valid to validate_command_arguments(rc_command, rc_rest)
        if rc_valid.ok is no then
            give back command_error(rc_valid.message)
        end
        set rc_opened to open_store(rc_path)
        if rc_opened.ok is no then
            give back command_error(rc_opened.message)
        end
        set rc_state to rc_opened.state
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
            set rc_lines to ["keys: " + to_text(rc_summary.keys), "records: " + to_text(rc_summary.records), "next_seq: " + to_text(rc_summary.next_seq), "epoch: " + to_text(rc_summary.epoch), "repaired: " + to_text(rc_summary.repaired), "dropped: " + to_text(rc_summary.dropped), "recovered: " + to_text(rc_summary.recovered)]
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
            give back command_success("Committed " + to_text(rc_committed.applied) + " operation(s).", rc_committed.applied > 0)
        end
        if rc_command is "getat" or rc_command is "get-at" then
            if length(rc_rest) < 2 then
                give back command_error("getat needs a key and a sequence.")
            end
            set rc_seq to 0
            try
                set rc_seq to to_number(rc_rest[1])
            catch error of Error rc_seq_problem
                give back command_error("Sequence must be a number.")
            end
            set rc_snap_result to snapshot_at(rc_state, rc_seq)
            if rc_snap_result.ok is no then
                give back command_error(rc_snap_result.message)
            end
            set rc_result to snapshot_get(rc_snap_result.snapshot, rc_rest[0])
            if rc_result.ok is no then
                give back command_error(rc_result.message)
            end
            if rc_result.found is no then
                give back command_error("Key not found at sequence " + to_text(rc_snap_result.snapshot.seq) + ": " + rc_rest[0] + ".")
            end
            give back command_success(rc_result.value, no)
        end
        if rc_command is "versions" then
            if length(rc_rest) < 1 then
                give back command_error("versions needs a key.")
            end
            set rc_versions to version_list(rc_state, rc_rest[0])
            if length(rc_versions) is 0 then
                give back command_success("No versions.", no)
            end
            set rc_lines to []
            for each rc_version in rc_versions
                if rc_version.op is OP_PUT then
                    set rc_lines to push(rc_lines, to_text(rc_version.seq) + " " + rc_version.op + " " + rc_version.value)
                else
                    set rc_lines to push(rc_lines, to_text(rc_version.seq) + " " + rc_version.op)
                end
            end
            give back command_success(join(rc_lines, "\n"), no)
        end
        if rc_command is "snapshot" then
            set rc_snap_result to snapshot(rc_state)
            if rc_snap_result.ok is no then
                give back command_error(rc_snap_result.message)
            end
            set rc_snap to rc_snap_result.snapshot
            set rc_lines to ["seq: " + to_text(rc_snap.seq), "epoch: " + to_text(rc_snap.epoch), "keys: " + to_text(length(rc_snap.entries.entries))]
            give back command_success(join(rc_lines, "\n"), no)
        end
        if rc_command is "backup" then
            if length(rc_rest) < 1 then
                give back command_error("backup needs a path.")
            end
            set rc_result to backup(rc_state, rc_rest[0])
            if rc_result.ok is no then
                give back command_error(rc_result.message)
            end
            give back command_success("Backed up " + to_text(rc_result.records) + " records to " + rc_result.backup_path + ".", no)
        end
        give back command_error("Unknown command '" + rc_command + "'. Try 'help'.")
    end
    to parse_store_args(psa_arguments)
        set psa_path to default_path()
        set psa_args to psa_arguments
        if length(psa_args) >= 1 then
            if psa_args[0] is "--db" or psa_args[0] is "-f" then
                if length(psa_args) < 2 then
                    give back {ok: no, path: psa_path, args: psa_args, message: "--db needs a path."}
                end
                set psa_path to psa_args[1]
                set psa_args to skip(psa_args, 2)
            end
        end
        give back {ok: yes, path: psa_path, args: psa_args, message: ""}
    end
    to main(mn_arguments)
        set mn_parsed to parse_store_args(mn_arguments)
        if mn_parsed.ok is no then
            console.error("Error: " + mn_parsed.message)
            give back nothing
        end
        set mn_result to run_command(mn_parsed.path, mn_parsed.args)
        if mn_result.ok is yes then
            if mn_result.output is not "" then
                say mn_result.output
            end
        else
            console.error("Error: " + mn_result.message)
        end
        give back nothing
    end
    export all
end
AppKv.main(sys.argv())
