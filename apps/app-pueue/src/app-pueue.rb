module AppPueue
    constant PU_NAME to "app-pueue"
    constant PU_VERSION to "0.1.0"
    constant PU_FORMAT to "app-pueue-state"
    constant PU_FORMAT_VERSION to 1
    constant PU_DEFAULT_PATH to ".app-pueue.json"
    constant PU_DEFAULT_GROUP to "default"
    constant PU_DEFAULT_PARALLEL to 1
    constant PU_MAX_PARALLEL to 1024
    constant PU_MAX_TASKS to 100000
    constant PU_MAX_LOG_ENTRIES to 5000
    constant PU_MAX_LOG_CHARS to 1048576
    constant PU_MAX_FOLLOW_ENTRIES to 5000
    constant PU_MAX_REQUEST to 1048576
    constant PU_MAX_DEPENDENCIES to 1000
    constant PU_MAX_GROUPS to 1024
    constant PU_MAX_RETRIES to 100
    constant PU_MAX_ENV_ENTRIES to 1024
    constant PU_MAX_LABEL to 256
    constant PU_MAX_CWD to 4096
    constant PU_MAX_GROUP_NAME to 256
    constant PU_MAX_STATE_BYTES to 16777216
    constant PU_MAX_SAFE_ID to 9007199254740991
    constant PU_STATUS_QUEUED to "queued"
    constant PU_STATUS_RUNNING to "running"
    constant PU_STATUS_PAUSED to "paused"
    constant PU_STATUS_SUCCESS to "success"
    constant PU_STATUS_FAILED to "failed"
    constant PU_STATUS_KILLED to "killed"
    constant PU_STATUS_SKIPPED to "skipped"
    to int_or(io_value, io_fallback)
        if is_number(io_value) then
            give back floor(io_value)
        end
        if not is_text(io_value) then
            give back io_fallback
        end
        set io_clean to trim(io_value)
        if io_clean is "" then
            give back io_fallback
        end
        set io_parsed to nothing
        try
            set io_parsed to to_number(io_clean)
        catch error
            give back io_fallback
        end
        if not is_number(io_parsed) then
            give back io_fallback
        end
        give back floor(io_parsed)
    end
    to positive_int(pi_value, pi_fallback)
        set pi_parsed to int_or(pi_value, pi_fallback)
        if pi_parsed < 1 then
            give back pi_fallback
        end
        give back pi_parsed
    end
    to non_negative_int(nn_value, nn_fallback)
        set nn_parsed to int_or(nn_value, nn_fallback)
        if nn_parsed < 0 then
            give back 0
        end
        give back nn_parsed
    end
    to text_or(tx_value, tx_fallback)
        if is_text(tx_value) then
            give back tx_value
        end
        give back tx_fallback
    end
    to text_byte_length(tb_value)
        if not is_text(tb_value) then
            give back length(to_text(tb_value))
        end
        give back length(bytes.from_text(tb_value))
    end
    to all_text(at_values)
        if not is_list(at_values) then
            give back no
        end
        for each at_value in at_values
            if not is_text(at_value) then
                give back no
            end
        end
        give back yes
    end
    to valid_env(ve_value)
        if not is_record(ve_value) then
            give back no
        end
        set ve_count to 0
        set ve_bytes to 0
        for each ve_key in keys(ve_value)
            set ve_count to ve_count + 1
            if ve_count > PU_MAX_ENV_ENTRIES then
                give back no
            end
            if not is_text(ve_key) then
                give back no
            end
            if text_byte_length(ve_key) > PU_MAX_LABEL then
                give back no
            end
            set ve_item to collections.field(ve_value, ve_key)
            if not is_text(ve_item) then
                give back no
            end
            set ve_bytes to ve_bytes + text_byte_length(ve_key) + text_byte_length(ve_item)
            if ve_bytes > PU_MAX_REQUEST then
                give back no
            end
        end
        give back yes
    end
    to bounded_log_limit(bl_value, bl_fallback)
        set bl_limit to int_or(bl_value, bl_fallback)
        if bl_limit < 0 then
            give back bl_limit
        end
        if bl_limit is 0 or bl_limit > PU_MAX_FOLLOW_ENTRIES then
            give back PU_MAX_FOLLOW_ENTRIES
        end
        give back bl_limit
    end
    to list_or(lo_value)
        if is_list(lo_value) then
            give back lo_value
        end
        give back []
    end
    to record_or(ro_value)
        if is_record(ro_value) then
            give back ro_value
        end
        give back {}
    end
    to record_get(rg_record, rg_name, rg_fallback)
        if not is_record(rg_record) then
            give back rg_fallback
        end
        for each rg_key in keys(rg_record)
            if rg_key is rg_name then
                set rg_found to collections.field(rg_record, rg_key)
                if rg_found is not nothing then
                    give back rg_found
                end
                give back rg_fallback
            end
        end
        give back rg_fallback
    end
    to list_contains(lc_items, lc_wanted)
        if not is_list(lc_items) then
            give back no
        end
        for each lc_item in lc_items
            if lc_item is lc_wanted then
                give back yes
            end
        end
        give back no
    end
    to list_add_once(la_items, la_value)
        if list_contains(la_items, la_value) then
            give back la_items
        end
        give back push(la_items, la_value)
    end
    to list_unique(lu_items)
        set lu_out to []
        if not is_list(lu_items) then
            give back lu_out
        end
        for each lu_item in lu_items
            set lu_out to list_add_once(lu_out, lu_item)
        end
        give back lu_out
    end
    to list_set_at(lsa_items, lsa_index, lsa_value)
        set lsa_out to []
        set lsa_i to 0
        for each lsa_item in lsa_items
            if lsa_i is lsa_index then
                set lsa_out to push(lsa_out, lsa_value)
            else
                set lsa_out to push(lsa_out, lsa_item)
            end
            set lsa_i to lsa_i + 1
        end
        give back lsa_out
    end
    to clamp_int(ci_value, ci_low, ci_high)
        set ci_parsed to int_or(ci_value, ci_low)
        if ci_parsed < ci_low then
            give back ci_low
        end
        if ci_parsed > ci_high then
            give back ci_high
        end
        give back ci_parsed
    end
    to normalize_name(nm_value)
        if not is_text(nm_value) then
            give back ""
        end
        set nm_clean to trim(nm_value)
        if nm_clean is "" then
            give back ""
        end
        if text_byte_length(nm_clean) > PU_MAX_GROUP_NAME then
            give back ""
        end
        if regex.is_match(nm_clean, "^[A-Za-z0-9_.-]+$") is no then
            give back ""
        end
        if nm_clean is "." or nm_clean is ".." then
            give back ""
        end
        give back nm_clean
    end
    to bidi_escape_code(second, third)
        if second is 128 and third is 142 then
            give back "u200e"
        end
        if second is 128 and third is 143 then
            give back "u200f"
        end
        if second is 128 and third is 170 then
            give back "u202a"
        end
        if second is 128 and third is 171 then
            give back "u202b"
        end
        if second is 128 and third is 172 then
            give back "u202c"
        end
        if second is 128 and third is 173 then
            give back "u202d"
        end
        if second is 128 and third is 174 then
            give back "u202e"
        end
        if second is 129 and third is 166 then
            give back "u2066"
        end
        if second is 129 and third is 167 then
            give back "u2067"
        end
        if second is 129 and third is 168 then
            give back "u2068"
        end
        if second is 129 and third is 169 then
            give back "u2069"
        end
        give back ""
    end
    to sanitize_display(sd_value)
        if not is_text(sd_value) then
            give back to_text(sd_value)
        end
        set sd_bytes to bytes.from_text(sd_value)
        set sd_length to length(sd_bytes)
        set sd_out to []
        set sd_buffer to []
        set sd_index to 0
        while sd_index < sd_length
            set sd_byte to sd_bytes[sd_index]
            set sd_next to nothing
            if sd_index + 1 < sd_length then
                set sd_next to sd_bytes[sd_index + 1]
            end
            set sd_next2 to nothing
            if sd_index + 2 < sd_length then
                set sd_next2 to sd_bytes[sd_index + 2]
            end
            set sd_width to 1
            set sd_keep to yes
            if sd_byte < 32 then
                set sd_byte to 32
            else if sd_byte is 127 then
                set sd_keep to no
            else if sd_byte >= 128 then
                if sd_byte is 194 then
                    set sd_width to 2
                    if sd_next is not nothing then
                        if sd_next >= 128 and sd_next <= 159 then
                            set sd_keep to no
                        end
                    end
                else if sd_byte is 216 then
                    set sd_width to 2
                    if sd_next is 156 then
                        set sd_keep to no
                    end
                else if sd_byte is 226 then
                    set sd_width to 3
                    if sd_next is not nothing then
                        if sd_next2 is not nothing then
                            if bidi_escape_code(sd_next, sd_next2) is not "" then
                                set sd_keep to no
                            end
                        end
                    end
                else if sd_byte is 239 then
                    set sd_width to 3
                    if sd_next is 187 then
                        if sd_next2 is 191 then
                            set sd_keep to no
                        end
                    end
                else if sd_byte >= 240 then
                    if sd_byte <= 244 then
                        set sd_width to 4
                    else
                        set sd_keep to no
                    end
                else if sd_byte >= 224 then
                    set sd_width to 3
                else if sd_byte >= 192 then
                    set sd_width to 2
                else
                    set sd_keep to no
                end
            end
            if sd_index + sd_width > sd_length then
                set sd_keep to no
                set sd_width to sd_length - sd_index
            end
            if sd_keep is yes then
                set sd_char to []
                set sd_j to 0
                while sd_j < sd_width
                    if sd_j is 0 then
                        set sd_char to push(sd_char, sd_byte)
                    else
                        set sd_char to push(sd_char, sd_bytes[sd_index + sd_j])
                    end
                    set sd_j to sd_j + 1
                end
                if length(sd_buffer) + length(sd_char) > 256 then
                    if length(sd_buffer) > 0 then
                        set sd_out to push(sd_out, bytes.text(sd_buffer))
                        set sd_buffer to []
                    end
                end
                for each sd_b in sd_char
                    set sd_buffer to push(sd_buffer, sd_b)
                end
            end
            set sd_index to sd_index + sd_width
        end
        if length(sd_buffer) > 0 then
            set sd_out to push(sd_out, bytes.text(sd_buffer))
        end
        give back join(sd_out, "")
    end
    to sanitize_output(so_value)
        if not is_text(so_value) then
            give back to_text(so_value)
        end
        set so_lines to text.split(so_value, "\n")
        set so_clean to []
        for each so_line in so_lines
            set so_clean to push(so_clean, sanitize_display(so_line))
        end
        give back join(so_clean, "\n")
    end
    to resolved_text_path(rtp_path)
        try
            give back to_text(path.resolve(trim(rtp_path)))
        catch error
            give back trim(rtp_path)
        end
    end
    to sensitive_path(snp_path)
        set snp_resolved to resolved_text_path(snp_path)
        if snp_resolved is "/dev" then
            give back yes
        end
        if starts_with(snp_resolved, "/dev/") then
            give back yes
        end
        if snp_resolved is "/proc" then
            give back yes
        end
        if starts_with(snp_resolved, "/proc/") then
            give back yes
        end
        if snp_resolved is "/sys" then
            give back yes
        end
        if starts_with(snp_resolved, "/sys/") then
            give back yes
        end
        give back no
    end
    to path_within_base(pb_resolved, pb_base)
        if not is_text(pb_resolved) or not is_text(pb_base) then
            give back no
        end
        if pb_base is "/" then
            give back no
        end
        if pb_resolved is pb_base then
            give back no
        end
        if starts_with(pb_resolved, pb_base + "/") then
            give back yes
        end
        give back no
    end
    to confined_save_path(csp_path)
        if not is_text(csp_path) then
            give back nothing
        end
        set csp_clean to trim(csp_path)
        if csp_clean is "" then
            give back nothing
        end
        if starts_with(csp_clean, "/") then
            give back nothing
        end
        set csp_resolved to resolved_text_path(csp_clean)
        set csp_base to resolved_text_path(".")
        if path_within_base(csp_resolved, csp_base) is no then
            give back nothing
        end
        if sensitive_path(csp_resolved) is yes then
            give back nothing
        end
        give back csp_clean
    end
    to status_terminal(st_value)
        if st_value is PU_STATUS_SUCCESS then
            give back yes
        end
        if st_value is PU_STATUS_FAILED then
            give back yes
        end
        if st_value is PU_STATUS_KILLED then
            give back yes
        end
        if st_value is PU_STATUS_SKIPPED then
            give back yes
        end
        give back no
    end
    to status_successful(ss_value)
        give back ss_value is PU_STATUS_SUCCESS
    end
    to valid_status(vs_value)
        if vs_value is PU_STATUS_QUEUED then
            give back yes
        end
        if vs_value is PU_STATUS_RUNNING then
            give back yes
        end
        if vs_value is PU_STATUS_PAUSED then
            give back yes
        end
        if vs_value is PU_STATUS_SUCCESS then
            give back yes
        end
        if vs_value is PU_STATUS_FAILED then
            give back yes
        end
        if vs_value is PU_STATUS_KILLED then
            give back yes
        end
        if vs_value is PU_STATUS_SKIPPED then
            give back yes
        end
        give back no
    end
    to valid_stream(vl_value)
        if vl_value is "stdout" or vl_value is "stderr" or vl_value is "system" then
            give back yes
        end
        give back no
    end
    to status_occupies_slot(so_value, so_worker)
        if so_worker is nothing then
            give back no
        end
        if so_value is PU_STATUS_RUNNING then
            give back yes
        end
        if so_value is PU_STATUS_PAUSED then
            give back yes
        end
        give back no
    end
    to count_status(cs_tasks, cs_status)
        set cs_count to 0
        for each cs_task in cs_tasks
            if cs_task.status is cs_status then
                set cs_count to cs_count + 1
            end
        end
        give back cs_count
    end
    to count_slots(csl_state, csl_group)
        set csl_count to 0
        for each csl_task in csl_state.tasks
            if csl_task.group is csl_group then
                if status_occupies_slot(csl_task.status, csl_task.worker) is yes then
                    set csl_count to csl_count + 1
                end
            end
        end
        give back csl_count
    end
    to used_slots(us_state, us_group)
        set us_slots to []
        for each us_task in us_state.tasks
            if us_task.group is us_group and status_occupies_slot(us_task.status, us_task.worker) is yes then
                set us_slots to list_add_once(us_slots, us_task.worker)
            end
        end
        give back us_slots
    end
    to free_slot(fs_state, fs_group, fs_parallel)
        set fs_used to used_slots(fs_state, fs_group)
        set fs_i to 0
        while fs_i < fs_parallel
            if list_contains(fs_used, fs_i) is no then
                give back fs_i
            end
            set fs_i to fs_i + 1
        end
        give back nothing
    end
    to default_stats(ds_marker)
        give back {added: 0, started: 0, succeeded: 0, failed: 0, killed: 0, skipped: 0, removed: 0, cleaned: 0, restarted: 0, retried: 0, log_entries: 0, log_chars: 0}
    end
    to bump_stat(bs_state, bs_key, bs_amount)
        set bs_stats to bs_state.stats
        if bs_key is "added" then
            set bs_stats.added to bs_stats.added + bs_amount
        else if bs_key is "started" then
            set bs_stats.started to bs_stats.started + bs_amount
        else if bs_key is "succeeded" then
            set bs_stats.succeeded to bs_stats.succeeded + bs_amount
        else if bs_key is "failed" then
            set bs_stats.failed to bs_stats.failed + bs_amount
        else if bs_key is "killed" then
            set bs_stats.killed to bs_stats.killed + bs_amount
        else if bs_key is "skipped" then
            set bs_stats.skipped to bs_stats.skipped + bs_amount
        else if bs_key is "removed" then
            set bs_stats.removed to bs_stats.removed + bs_amount
        else if bs_key is "cleaned" then
            set bs_stats.cleaned to bs_stats.cleaned + bs_amount
        else if bs_key is "restarted" then
            set bs_stats.restarted to bs_stats.restarted + bs_amount
        else if bs_key is "retried" then
            set bs_stats.retried to bs_stats.retried + bs_amount
        else if bs_key is "log_entries" then
            set bs_stats.log_entries to bs_stats.log_entries + bs_amount
        else if bs_key is "log_chars" then
            set bs_stats.log_chars to bs_stats.log_chars + bs_amount
        end
        set bs_state.stats to bs_stats
        give back bs_state
    end
    to ensure_stats(ens_state)
        set ens_stats to record_or(record_get(ens_state, "stats", {}))
        set ens_stats.added to non_negative_int(record_get(ens_stats, "added", 0), 0)
        set ens_stats.started to non_negative_int(record_get(ens_stats, "started", 0), 0)
        set ens_stats.succeeded to non_negative_int(record_get(ens_stats, "succeeded", 0), 0)
        set ens_stats.failed to non_negative_int(record_get(ens_stats, "failed", 0), 0)
        set ens_stats.killed to non_negative_int(record_get(ens_stats, "killed", 0), 0)
        set ens_stats.skipped to non_negative_int(record_get(ens_stats, "skipped", 0), 0)
        set ens_stats.removed to non_negative_int(record_get(ens_stats, "removed", 0), 0)
        set ens_stats.cleaned to non_negative_int(record_get(ens_stats, "cleaned", 0), 0)
        set ens_stats.restarted to non_negative_int(record_get(ens_stats, "restarted", 0), 0)
        set ens_stats.retried to non_negative_int(record_get(ens_stats, "retried", 0), 0)
        set ens_stats.log_entries to non_negative_int(record_get(ens_stats, "log_entries", 0), 0)
        set ens_stats.log_chars to non_negative_int(record_get(ens_stats, "log_chars", 0), 0)
        set ens_state.stats to ens_stats
        give back ens_state
    end
    to default_group(dg_marker)
        give back {name: PU_DEFAULT_GROUP, parallel: PU_DEFAULT_PARALLEL, paused: no, created: 0}
    end
    to empty_state(es_marker)
        give back {format: PU_FORMAT, version: PU_FORMAT_VERSION, next_id: 1, next_log_seq: 1, default_group: PU_DEFAULT_GROUP, paused: no, groups: [default_group(0)], tasks: [], max_tasks: PU_MAX_TASKS, max_log_entries: PU_MAX_LOG_ENTRIES, max_log_chars: PU_MAX_LOG_CHARS, stats: default_stats(0), created: 0, updated: 0}
    end
    to id_in_sorted(is_ids, is_id)
        set is_wanted to int_or(is_id, nothing)
        if is_wanted is nothing then
            give back no
        end
        set is_low to 0
        set is_high to length(is_ids) - 1
        while is_low <= is_high
            set is_mid to floor((is_low + is_high) / 2)
            set is_value to is_ids[is_mid]
            if is_value is is_wanted then
                give back yes
            end
            if is_value < is_wanted then
                set is_low to is_mid + 1
            else
                set is_high to is_mid - 1
            end
        end
        give back no
    end
    to normalize_state(ns_state)
        if not is_record(ns_state) then
            give back empty_state(0)
        end
        set ns_state.format to text_or(record_get(ns_state, "format", PU_FORMAT), PU_FORMAT)
        set ns_state.version to int_or(record_get(ns_state, "version", PU_FORMAT_VERSION), PU_FORMAT_VERSION)
        set ns_state.next_id to positive_int(record_get(ns_state, "next_id", 1), 1)
        set ns_state.next_log_seq to positive_int(record_get(ns_state, "next_log_seq", 1), 1)
        if ns_state.next_id > PU_MAX_SAFE_ID then
            set ns_state.next_id to 1
        end
        if ns_state.next_log_seq > PU_MAX_SAFE_ID then
            set ns_state.next_log_seq to 1
        end
        set ns_state.default_group to normalize_name(text_or(record_get(ns_state, "default_group", PU_DEFAULT_GROUP), PU_DEFAULT_GROUP))
        if ns_state.default_group is "" then
            set ns_state.default_group to PU_DEFAULT_GROUP
        end
        set ns_orig_paused to record_get(ns_state, "paused", no)
        set ns_state.paused to no
        if ns_orig_paused is yes then
            set ns_state.paused to yes
        end
        set ns_state.groups to list_or(record_get(ns_state, "groups", []))
        if length(ns_state.groups) is 0 then
            set ns_state.groups to [default_group(0)]
        end
        set ns_state.tasks to list_or(record_get(ns_state, "tasks", []))
        set ns_state.max_tasks to positive_int(record_get(ns_state, "max_tasks", PU_MAX_TASKS), PU_MAX_TASKS)
        set ns_state.max_log_entries to positive_int(record_get(ns_state, "max_log_entries", PU_MAX_LOG_ENTRIES), PU_MAX_LOG_ENTRIES)
        set ns_state.max_log_chars to positive_int(record_get(ns_state, "max_log_chars", PU_MAX_LOG_CHARS), PU_MAX_LOG_CHARS)
        set ns_state.created to int_or(record_get(ns_state, "created", 0), 0)
        set ns_state.updated to int_or(record_get(ns_state, "updated", 0), 0)
        set ns_fixed_groups to []
        set ns_group_names to []
        set ns_seen_groups to collections.defaultdict(no)
        for each ns_group in ns_state.groups
            if is_record(ns_group) then
                set ns_name to normalize_name(text_or(record_get(ns_group, "name", ""), ""))
                if ns_name is "" then
                    set ns_name to PU_DEFAULT_GROUP
                end
                set ns_group.name to ns_name
                set ns_group.parallel to clamp_int(record_get(ns_group, "parallel", PU_DEFAULT_PARALLEL), 1, PU_MAX_PARALLEL)
                set ns_group_paused to record_get(ns_group, "paused", no)
                set ns_group.paused to no
                if ns_group_paused is yes then
                    set ns_group.paused to yes
                end
                set ns_group.created to int_or(record_get(ns_group, "created", 0), 0)
                set ns_group_lookup to collections.get(ns_seen_groups, ns_group.name)
                if ns_group_lookup.value is no then
                    if length(ns_fixed_groups) < PU_MAX_GROUPS then
                        set ns_seen_groups to collections.put(ns_group_lookup.dict, ns_group.name, yes)
                        set ns_group_names to push(ns_group_names, ns_group.name)
                        set ns_fixed_groups to push(ns_fixed_groups, ns_group)
                    end
                end
            end
        end
        set ns_default_lookup to collections.get(ns_seen_groups, ns_state.default_group)
        if ns_default_lookup.value is no then
            set ns_default to default_group(0)
            set ns_default.name to ns_state.default_group
            if length(ns_fixed_groups) < PU_MAX_GROUPS then
                set ns_group_names to push(ns_group_names, ns_state.default_group)
                set ns_fixed_groups to push(ns_fixed_groups, ns_default)
            end
        end
        set ns_state.groups to ns_fixed_groups
        set ns_reserved to []
        for each ns_task in ns_state.tasks
            if is_record(ns_task) then
                set ns_reserved_id to int_or(record_get(ns_task, "id", nothing), nothing)
                if ns_reserved_id is not nothing then
                    if ns_reserved_id >= 1 and ns_reserved_id <= PU_MAX_SAFE_ID then
                        set ns_reserved to push(ns_reserved, ns_reserved_id)
                    end
                end
            end
        end
        set ns_reserved to sort(ns_reserved)
        set ns_fixed_tasks to []
        set ns_seen_ids to collections.defaultdict(no)
        set ns_max_id to 0
        set ns_max_seq to 0
        for each ns_task in ns_state.tasks
            if is_record(ns_task) then
                set ns_orig_started to record_get(ns_task, "started", nothing)
                set ns_orig_finished to record_get(ns_task, "finished", nothing)
                set ns_orig_exit_code to record_get(ns_task, "exit_code", nothing)
                set ns_orig_last_exit_code to record_get(ns_task, "last_exit_code", nothing)
                set ns_orig_worker to record_get(ns_task, "worker", nothing)
                set ns_orig_deps to record_get(ns_task, "dependencies", [])
                set ns_orig_logs to record_get(ns_task, "logs", [])
                set ns_orig_log_dropped to record_get(ns_task, "log_dropped", 0)
                set ns_orig_log_truncated to record_get(ns_task, "log_truncated", no)
                set ns_task_id to int_or(record_get(ns_task, "id", nothing), nothing)
                set ns_bad_id to no
                if ns_task_id is nothing then
                    set ns_bad_id to yes
                else if ns_task_id < 1 then
                    set ns_bad_id to yes
                else if ns_task_id > PU_MAX_SAFE_ID then
                    set ns_bad_id to yes
                else if collections.get(ns_seen_ids, ns_task_id).value is yes then
                    set ns_bad_id to yes
                end
                if ns_bad_id is yes then
                    set ns_fresh to yes
                    while ns_fresh is yes
                        set ns_task_id to ns_state.next_id
                        set ns_state.next_id to ns_state.next_id + 1
                        if collections.get(ns_seen_ids, ns_task_id).value is no then
                            if id_in_sorted(ns_reserved, ns_task_id) is no then
                                set ns_fresh to no
                            end
                        end
                    end
                end
                set ns_task.id to ns_task_id
                set ns_seen_ids to collections.put(ns_seen_ids, ns_task_id, yes)
                if ns_task_id > ns_max_id then
                    set ns_max_id to ns_task_id
                end
                set ns_task.command to text_or(record_get(ns_task, "command", ""), "")
                set ns_task.group to text_or(record_get(ns_task, "group", ns_state.default_group), ns_state.default_group)
                if list_contains(ns_group_names, ns_task.group) is no then
                    set ns_task.group to ns_state.default_group
                end
                set ns_status to text_or(record_get(ns_task, "status", PU_STATUS_QUEUED), PU_STATUS_QUEUED)
                if valid_status(ns_status) is no then
                    set ns_status to PU_STATUS_QUEUED
                end
                set ns_task.status to ns_status
                set ns_task.priority to int_or(record_get(ns_task, "priority", 0), 0)
                set ns_task.created to int_or(record_get(ns_task, "created", 0), 0)
                set ns_task.enqueued to int_or(record_get(ns_task, "enqueued", ns_task.created), ns_task.created)
                set ns_task.started to nothing
                if is_number(ns_orig_started) then
                    set ns_task.started to int_or(ns_orig_started, 0)
                end
                set ns_task.finished to nothing
                if is_number(ns_orig_finished) then
                    set ns_task.finished to int_or(ns_orig_finished, 0)
                end
                set ns_task.exit_code to nothing
                if is_number(ns_orig_exit_code) then
                    set ns_task.exit_code to int_or(ns_orig_exit_code, 0)
                end
                set ns_task.last_exit_code to nothing
                if is_number(ns_orig_last_exit_code) then
                    set ns_task.last_exit_code to int_or(ns_orig_last_exit_code, 0)
                end
                set ns_task.worker to nothing
                if is_number(ns_orig_worker) then
                    set ns_task.worker to non_negative_int(ns_orig_worker, 0)
                end
                if ns_task.status is PU_STATUS_RUNNING then
                    set ns_running_group to nothing
                    for each ns_lookup_group in ns_state.groups
                        if ns_lookup_group.name is ns_task.group then
                            set ns_running_group to ns_lookup_group
                        end
                    end
                    set ns_running_ok to no
                    if ns_running_group is not nothing then
                        if ns_task.worker is not nothing then
                            if ns_task.worker < ns_running_group.parallel then
                                set ns_running_ok to yes
                            end
                        end
                    end
                    if ns_running_ok is no then
                        set ns_task.status to PU_STATUS_QUEUED
                        set ns_task.worker to nothing
                        set ns_task.started to nothing
                    end
                else if ns_task.status is PU_STATUS_PAUSED then
                    if ns_task.worker is not nothing then
                        set ns_paused_group to nothing
                        for each ns_lookup_group in ns_state.groups
                            if ns_lookup_group.name is ns_task.group then
                                set ns_paused_group to ns_lookup_group
                            end
                        end
                        if ns_paused_group is nothing then
                            set ns_task.worker to nothing
                        else if ns_task.worker >= ns_paused_group.parallel then
                            set ns_task.worker to nothing
                        end
                    end
                end
                set ns_task.attempts to non_negative_int(record_get(ns_task, "attempts", 0), 0)
                set ns_task.max_retries to clamp_int(record_get(ns_task, "max_retries", 0), 0, PU_MAX_RETRIES)
                set ns_task.retries to non_negative_int(record_get(ns_task, "retries", 0), 0)
                set ns_task.label to text_or(record_get(ns_task, "label", ""), "")
                set ns_task.cwd to text_or(record_get(ns_task, "cwd", ""), "")
                set ns_task.env to record_or(record_get(ns_task, "env", {}))
                set ns_task.message to text_or(record_get(ns_task, "message", ""), "")
                set ns_task.dependencies to []
                if is_list(ns_orig_deps) then
                    set ns_seen_deps to collections.defaultdict(no)
                    for each ns_dep in ns_orig_deps
                        set ns_dep_id to int_or(ns_dep, nothing)
                        if ns_dep_id is not nothing then
                            if ns_dep_id >= 1 and ns_dep_id <= PU_MAX_SAFE_ID then
                                if length(ns_task.dependencies) < PU_MAX_DEPENDENCIES then
                                    if collections.get(ns_seen_deps, ns_dep_id).value is no then
                                        set ns_seen_deps to collections.put(ns_seen_deps, ns_dep_id, yes)
                                        set ns_task.dependencies to push(ns_task.dependencies, ns_dep_id)
                                    end
                                end
                            end
                        end
                    end
                end
                set ns_task.logs to []
                set ns_log_chars to 0
                set ns_task_last_seq to 0
                set ns_log_dropped_extra to 0
                set ns_log_capped to no
                if is_list(ns_orig_logs) then
                    set ns_log_i to length(ns_orig_logs) - 1
                    while ns_log_i >= 0
                        set ns_log to ns_orig_logs[ns_log_i]
                        if is_record(ns_log) then
                            set ns_log_seq to int_or(record_get(ns_log, "seq", 0), 0)
                            if ns_log_seq > 0 then
                                if ns_log_seq > ns_task_last_seq then
                                    set ns_task_last_seq to ns_log_seq
                                end
                                set ns_log.stream to text_or(record_get(ns_log, "stream", "stdout"), "stdout")
                                if valid_stream(ns_log.stream) is no then
                                    set ns_log.stream to "stdout"
                                end
                                set ns_log.text to text_or(record_get(ns_log, "text", ""), "")
                                set ns_log.at to int_or(record_get(ns_log, "at", 0), 0)
                                set ns_log_bytes to text_byte_length(ns_log.text)
                                if ns_log_capped is no then
                                    if length(ns_task.logs) < ns_state.max_log_entries then
                                        if ns_log_chars + ns_log_bytes <= ns_state.max_log_chars then
                                            set ns_task.logs to push(ns_task.logs, ns_log)
                                            set ns_log_chars to ns_log_chars + ns_log_bytes
                                        else
                                            set ns_log_capped to yes
                                            set ns_log_dropped_extra to ns_log_dropped_extra + 1
                                        end
                                    else
                                        set ns_log_capped to yes
                                        set ns_log_dropped_extra to ns_log_dropped_extra + 1
                                    end
                                else
                                    set ns_log_dropped_extra to ns_log_dropped_extra + 1
                                end
                            end
                        end
                        set ns_log_i to ns_log_i - 1
                    end
                end
                set ns_task.logs to reverse(ns_task.logs)
                set ns_task.log_chars to ns_log_chars
                set ns_task.log_dropped to non_negative_int(ns_orig_log_dropped, 0) + ns_log_dropped_extra
                set ns_task.log_truncated to no
                if ns_orig_log_truncated is yes then
                    set ns_task.log_truncated to yes
                end
                if ns_log_dropped_extra > 0 then
                    set ns_task.log_truncated to yes
                end
                set ns_task.last_log_seq to ns_task_last_seq
                if ns_task_last_seq > ns_max_seq then
                    set ns_max_seq to ns_task_last_seq
                end
                set ns_fixed_tasks to push(ns_fixed_tasks, ns_task)
            end
        end
        set ns_state.tasks to sort(ns_fixed_tasks, "id")
        if ns_state.next_id <= ns_max_id then
            set ns_state.next_id to ns_max_id + 1
        end
        if ns_state.next_log_seq <= ns_max_seq then
            set ns_state.next_log_seq to ns_max_seq + 1
        end
        set ns_state to ensure_stats(ns_state)
        give back ns_state
    end
    to find_group(fg_state, fg_name)
        if not is_record(fg_state) then
            give back nothing
        end
        if not is_list(fg_state.groups) then
            give back nothing
        end
        for each fg_group in fg_state.groups
            if fg_group.name is fg_name then
                give back fg_group
            end
        end
        give back nothing
    end
    to group_index(gi_state, gi_name)
        set gi_i to 0
        while gi_i < length(gi_state.groups)
            if gi_state.groups[gi_i].name is gi_name then
                give back gi_i
            end
            set gi_i to gi_i + 1
        end
        give back nothing
    end
    to replace_group(rp_state, rp_group)
        set rp_index to group_index(rp_state, rp_group.name)
        if rp_index is nothing then
            give back rp_state
        end
        set rp_state.groups to list_set_at(rp_state.groups, rp_index, rp_group)
        give back rp_state
    end
    to group_names(gn_state)
        set gn_names to []
        for each gn_group in gn_state.groups
            set gn_names to push(gn_names, gn_group.name)
        end
        give back sort(gn_names)
    end
    to add_group(ag_state, ag_name, ag_parallel, ag_now)
        set ag_clean to normalize_name(ag_name)
        if ag_clean is "" then
            give back {ok: no, state: ag_state, message: "Group name must use letters, digits, dot, dash or underscore."}
        end
        if find_group(ag_state, ag_clean) is not nothing then
            give back {ok: no, state: ag_state, message: "Group already exists: " + ag_clean}
        end
        if length(ag_state.groups) >= PU_MAX_GROUPS then
            give back {ok: no, state: ag_state, message: "Group limit reached."}
        end
        set ag_limit to clamp_int(ag_parallel, PU_DEFAULT_PARALLEL, PU_MAX_PARALLEL)
        set ag_group to {name: ag_clean, parallel: ag_limit, paused: no, created: ag_now}
        set ag_state.groups to push(ag_state.groups, ag_group)
        set ag_state.updated to ag_now
        give back {ok: yes, state: ag_state, group: ag_group, message: ""}
    end
    to remove_group(rg_state, rg_name, rg_force, rg_now)
        if rg_name is rg_state.default_group then
            give back {ok: no, state: rg_state, message: "The default group cannot be removed."}
        end
        if find_group(rg_state, rg_name) is nothing then
            give back {ok: no, state: rg_state, message: "Unknown group: " + to_text(rg_name)}
        end
        set rg_members to 0
        for each rg_task in rg_state.tasks
            if rg_task.group is rg_name then
                set rg_members to rg_members + 1
            end
        end
        if rg_members > 0 then
            if rg_force is no then
                give back {ok: no, state: rg_state, message: "Group still has tasks: " + to_text(rg_name)}
            end
            set rg_kept to []
            set rg_removed_ids to []
            for each rg_task in rg_state.tasks
                if rg_task.group is rg_name then
                    set rg_removed_ids to push(rg_removed_ids, rg_task.id)
                else
                    set rg_kept to push(rg_kept, rg_task)
                end
            end
            if length(rg_removed_ids) > 0 then
                set rg_removed_map to collections.defaultdict(no)
                for each rg_removed_id in rg_removed_ids
                    set rg_removed_map to collections.put(rg_removed_map, rg_removed_id, yes)
                end
                set rg_cleaned to []
                for each rg_task in rg_kept
                    set rg_new_deps to []
                    for each rg_dep in rg_task.dependencies
                        if collections.get(rg_removed_map, rg_dep).value is no then
                            set rg_new_deps to push(rg_new_deps, rg_dep)
                        end
                    end
                    set rg_task.dependencies to rg_new_deps
                    set rg_cleaned to push(rg_cleaned, rg_task)
                end
                set rg_kept to rg_cleaned
            end
            set rg_state.tasks to rg_kept
        end
        set rg_groups to []
        for each rg_group in rg_state.groups
            if rg_group.name is not rg_name then
                set rg_groups to push(rg_groups, rg_group)
            end
        end
        set rg_state.groups to rg_groups
        set rg_state.updated to rg_now
        give back {ok: yes, state: rg_state, removed: rg_members, message: ""}
    end
    to set_group_parallel(sg_state, sg_name, sg_parallel, sg_now)
        set sg_group to find_group(sg_state, sg_name)
        if sg_group is nothing then
            give back {ok: no, state: sg_state, message: "Unknown group: " + to_text(sg_name)}
        end
        set sg_group.parallel to clamp_int(sg_parallel, 1, PU_MAX_PARALLEL)
        set sg_state to replace_group(sg_state, sg_group)
        set sg_state.updated to sg_now
        give back {ok: yes, state: sg_state, group: sg_group, message: ""}
    end
    to pause_group(pg_state, pg_name, pg_now)
        set pg_group to find_group(pg_state, pg_name)
        if pg_group is nothing then
            give back {ok: no, state: pg_state, message: "Unknown group: " + to_text(pg_name)}
        end
        set pg_group.paused to yes
        set pg_state to replace_group(pg_state, pg_group)
        set pg_state.updated to pg_now
        give back {ok: yes, state: pg_state, group: pg_group, message: ""}
    end
    to resume_group(rgr_state, rgr_name, rgr_now)
        set rgr_group to find_group(rgr_state, rgr_name)
        if rgr_group is nothing then
            give back {ok: no, state: rgr_state, message: "Unknown group: " + to_text(rgr_name)}
        end
        set rgr_group.paused to no
        set rgr_state to replace_group(rgr_state, rgr_group)
        set rgr_state.updated to rgr_now
        give back {ok: yes, state: rgr_state, group: rgr_group, message: ""}
    end
    to group_summary(gs_state, gs_group)
        set gs_running to 0
        set gs_queued to 0
        set gs_paused to 0
        set gs_done to 0
        for each gs_task in gs_state.tasks
            if gs_task.group is gs_group.name then
                if status_occupies_slot(gs_task.status, gs_task.worker) is yes then
                    set gs_running to gs_running + 1
                else if gs_task.status is PU_STATUS_QUEUED then
                    set gs_queued to gs_queued + 1
                else if gs_task.status is PU_STATUS_PAUSED then
                    set gs_paused to gs_paused + 1
                else if status_terminal(gs_task.status) is yes then
                    set gs_done to gs_done + 1
                end
            end
        end
        give back {name: gs_group.name, parallel: gs_group.parallel, paused: gs_group.paused, running: gs_running, queued: gs_queued, paused_tasks: gs_paused, done: gs_done}
    end
    to group_summaries(gss_state)
        set gss_out to []
        for each gss_group in gss_state.groups
            set gss_out to push(gss_out, group_summary(gss_state, gss_group))
        end
        give back sort(gss_out, "name")
    end
    to new_task(nt_id, nt_options, nt_now)
        set nt_command to text_or(record_get(nt_options, "command", ""), "")
        set nt_group to text_or(record_get(nt_options, "group", PU_DEFAULT_GROUP), PU_DEFAULT_GROUP)
        set nt_priority to int_or(record_get(nt_options, "priority", 0), 0)
        set nt_label to text_or(record_get(nt_options, "label", ""), "")
        set nt_cwd to text_or(record_get(nt_options, "cwd", ""), "")
        set nt_env to record_or(record_get(nt_options, "env", {}))
        set nt_max_retries to clamp_int(record_get(nt_options, "max_retries", 0), 0, PU_MAX_RETRIES)
        set nt_dependencies to []
        for each nt_dep in list_or(record_get(nt_options, "dependencies", []))
            set nt_dep_id to int_or(nt_dep, nothing)
            if nt_dep_id is not nothing then
                set nt_dependencies to list_add_once(nt_dependencies, nt_dep_id)
            end
        end
        set nt_status to PU_STATUS_QUEUED
        if record_get(nt_options, "paused", no) is yes then
            set nt_status to PU_STATUS_PAUSED
        end
        give back {id: nt_id, command: nt_command, group: nt_group, status: nt_status, priority: nt_priority, created: nt_now, enqueued: nt_now, started: nothing, finished: nothing, exit_code: nothing, last_exit_code: nothing, worker: nothing, attempts: 0, max_retries: nt_max_retries, retries: 0, dependencies: nt_dependencies, label: nt_label, cwd: nt_cwd, env: nt_env, logs: [], log_chars: 0, log_dropped: 0, log_truncated: no, last_log_seq: 0, message: ""}
    end
    to find_task(ft_state, ft_id)
        if not is_record(ft_state) then
            give back nothing
        end
        if not is_list(ft_state.tasks) then
            give back nothing
        end
        set ft_wanted to int_or(ft_id, nothing)
        if ft_wanted is nothing then
            give back nothing
        end
        for each ft_task in ft_state.tasks
            if ft_task.id is ft_wanted then
                give back ft_task
            end
        end
        give back nothing
    end
    to add_task(at_state, at_options, at_now)
        set at_options to record_or(at_options)
        if length(at_state.tasks) >= at_state.max_tasks then
            give back {ok: no, state: at_state, message: "Task limit reached."}
        end
        set at_command to text_or(record_get(at_options, "command", ""), "")
        if trim(at_command) is "" then
            give back {ok: no, state: at_state, message: "Task command must not be empty."}
        end
        if text_byte_length(at_command) > PU_MAX_REQUEST then
            give back {ok: no, state: at_state, message: "Task command is too large."}
        end
        set at_label to text_or(record_get(at_options, "label", ""), "")
        if text_byte_length(at_label) > PU_MAX_LABEL then
            give back {ok: no, state: at_state, message: "Task label is too long."}
        end
        set at_cwd to text_or(record_get(at_options, "cwd", ""), "")
        if text_byte_length(at_cwd) > PU_MAX_CWD then
            give back {ok: no, state: at_state, message: "Task cwd is too long."}
        end
        set at_env to record_get(at_options, "env", {})
        if valid_env(at_env) is no then
            give back {ok: no, state: at_state, message: "Task env must be a record of text values."}
        end
        set at_group_name to text_or(record_get(at_options, "group", at_state.default_group), at_state.default_group)
        if find_group(at_state, at_group_name) is nothing then
            give back {ok: no, state: at_state, message: "Unknown group: " + at_group_name}
        end
        set at_raw_deps to list_or(record_get(at_options, "dependencies", []))
        if length(at_raw_deps) > PU_MAX_DEPENDENCIES then
            give back {ok: no, state: at_state, message: "Too many dependencies (maximum " + to_text(PU_MAX_DEPENDENCIES) + ")."}
        end
        set at_ids to []
        for each at_task in at_state.tasks
            set at_ids to push(at_ids, at_task.id)
        end
        set at_ids to sort(at_ids)
        set at_deps to []
        for each at_dep in at_raw_deps
            set at_dep_id to int_or(at_dep, nothing)
            if at_dep_id is nothing then
                give back {ok: no, state: at_state, message: "Dependency ids must be whole numbers."}
            end
            if id_in_sorted(at_ids, at_dep_id) is no then
                give back {ok: no, state: at_state, message: "Unknown dependency task: " + to_text(at_dep_id)}
            end
            set at_deps to list_add_once(at_deps, at_dep_id)
        end
        set at_id to at_state.next_id
        set at_built to new_task(at_id, at_options, at_now)
        set at_built.group to at_group_name
        set at_built.dependencies to at_deps
        set at_state.tasks to push(at_state.tasks, at_built)
        set at_state.next_id to at_id + 1
        set at_state to bump_stat(at_state, "added", 1)
        set at_state.updated to at_now
        give back {ok: yes, state: at_state, id: at_id, task: at_built, message: ""}
    end
    to task_index(ti_state, ti_id)
        set ti_wanted to int_or(ti_id, nothing)
        if ti_wanted is nothing then
            give back nothing
        end
        set ti_i to 0
        while ti_i < length(ti_state.tasks)
            if ti_state.tasks[ti_i].id is ti_wanted then
                give back ti_i
            end
            set ti_i to ti_i + 1
        end
        give back nothing
    end
    to replace_task(rt_state, rt_task)
        set rt_index to task_index(rt_state, rt_task.id)
        if rt_index is nothing then
            give back rt_state
        end
        set rt_state.tasks to list_set_at(rt_state.tasks, rt_index, rt_task)
        give back rt_state
    end
    to remove_task(rmt_state, rmt_id, rmt_force, rmt_now)
        set rmt_task to find_task(rmt_state, rmt_id)
        if rmt_task is nothing then
            give back {ok: no, state: rmt_state, message: "Unknown task: " + to_text(rmt_id)}
        end
        if status_occupies_slot(rmt_task.status, rmt_task.worker) is yes and rmt_force is no then
            give back {ok: no, state: rmt_state, message: "Task is active; pass --force to remove it."}
        end
        set rmt_dependents to []
        for each rmt_other in rmt_state.tasks
            if rmt_other.id is not rmt_task.id then
                if list_contains(rmt_other.dependencies, rmt_task.id) then
                    set rmt_dependents to push(rmt_dependents, rmt_other.id)
                end
            end
        end
        if length(rmt_dependents) > 0 and rmt_force is no then
            give back {ok: no, state: rmt_state, message: "Task is a dependency of: " + join(rmt_dependents, ", ")}
        end
        set rmt_kept to []
        for each rmt_other in rmt_state.tasks
            if rmt_other.id is not rmt_task.id then
                if rmt_force is yes and list_contains(rmt_other.dependencies, rmt_task.id) then
                    set rmt_kept_deps to []
                    for each rmt_dep in rmt_other.dependencies
                        if rmt_dep is not rmt_task.id then
                            set rmt_kept_deps to push(rmt_kept_deps, rmt_dep)
                        end
                    end
                    set rmt_other.dependencies to rmt_kept_deps
                end
                set rmt_kept to push(rmt_kept, rmt_other)
            end
        end
        set rmt_state.tasks to rmt_kept
        set rmt_state to bump_stat(rmt_state, "removed", 1)
        set rmt_state.updated to rmt_now
        give back {ok: yes, state: rmt_state, removed: rmt_task, dependents: rmt_dependents, message: ""}
    end
    to protect_ids(pi_state)
        set pi_ids to []
        for each pi_task in pi_state.tasks
            if status_terminal(pi_task.status) is no then
                for each pi_dep in pi_task.dependencies
                    set pi_ids to list_add_once(pi_ids, pi_dep)
                end
            end
        end
        give back pi_ids
    end
    to clean_tasks(ct_state, ct_force, ct_now)
        set ct_protected to protect_ids(ct_state)
        set ct_kept to []
        set ct_removed to []
        for each ct_task in ct_state.tasks
            if status_terminal(ct_task.status) is yes then
                if ct_force is yes or list_contains(ct_protected, ct_task.id) is no then
                    set ct_removed to push(ct_removed, ct_task.id)
                else
                    set ct_kept to push(ct_kept, ct_task)
                end
            else
                set ct_kept to push(ct_kept, ct_task)
            end
        end
        set ct_state.tasks to ct_kept
        if length(ct_removed) > 0 then
            set ct_state to bump_stat(ct_state, "cleaned", length(ct_removed))
            set ct_state.updated to ct_now
        end
        give back {ok: yes, state: ct_state, removed: ct_removed, message: ""}
    end
    to dependency_state(ds_state, ds_task)
        set ds_waiting to no
        for each ds_dep_id in ds_task.dependencies
            set ds_dep to find_task(ds_state, ds_dep_id)
            if ds_dep is nothing then
                give back {status: "failed", message: "Missing dependency task " + to_text(ds_dep_id)}
            end
            if status_successful(ds_dep.status) is yes then
                set ds_waiting to ds_waiting
            else if status_terminal(ds_dep.status) is yes then
                give back {status: "failed", message: "Dependency task " + to_text(ds_dep_id) + " is " + ds_dep.status}
            else
                set ds_waiting to yes
            end
        end
        if ds_waiting is yes then
            give back {status: "waiting", message: ""}
        end
        give back {status: "ready", message: ""}
    end
    to skip_task(sk_state, sk_id, sk_reason, sk_now)
        set sk_task to find_task(sk_state, sk_id)
        if sk_task is nothing then
            give back sk_state
        end
        set sk_task.status to PU_STATUS_SKIPPED
        set sk_task.finished to sk_now
        set sk_task.worker to nothing
        set sk_task.exit_code to nothing
        set sk_task.message to sk_reason
        set sk_state to bump_stat(sk_state, "skipped", 1)
        set sk_state.updated to sk_now
        give back replace_task(sk_state, sk_task)
    end
    to find_sorted_task(fst_tasks, fst_id)
        set fst_wanted to int_or(fst_id, nothing)
        if fst_wanted is nothing then
            give back nothing
        end
        set fst_low to 0
        set fst_high to length(fst_tasks) - 1
        while fst_low <= fst_high
            set fst_mid to floor((fst_low + fst_high) / 2)
            set fst_task to fst_tasks[fst_mid]
            if fst_task.id is fst_wanted then
                give back fst_task
            end
            if fst_task.id < fst_wanted then
                set fst_low to fst_mid + 1
            else
                set fst_high to fst_mid - 1
            end
        end
        give back nothing
    end
    to dependency_state_sorted(dss_tasks, dss_task, dss_skipped)
        set dss_waiting to no
        for each dss_dep_id in dss_task.dependencies
            set dss_dep to find_sorted_task(dss_tasks, dss_dep_id)
            if dss_dep is nothing then
                give back {status: "failed", message: "Missing dependency task " + to_text(dss_dep_id)}
            end
            if id_in_sorted(dss_skipped, dss_dep_id) is yes then
                give back {status: "failed", message: "Dependency task " + to_text(dss_dep_id) + " is " + PU_STATUS_SKIPPED}
            end
            if status_successful(dss_dep.status) is yes then
                set dss_waiting to dss_waiting
            else if status_terminal(dss_dep.status) is yes then
                give back {status: "failed", message: "Dependency task " + to_text(dss_dep_id) + " is " + dss_dep.status}
            else
                set dss_waiting to yes
            end
        end
        if dss_waiting is yes then
            give back {status: "waiting", message: ""}
        end
        give back {status: "ready", message: ""}
    end
    to sorted_index_of(si_items, si_id)
        set si_low to 0
        set si_high to length(si_items) - 1
        while si_low <= si_high
            set si_mid to floor((si_low + si_high) / 2)
            if si_items[si_mid] is si_id then
                give back si_mid
            end
            if si_items[si_mid] < si_id then
                set si_low to si_mid + 1
            else
                set si_high to si_mid - 1
            end
        end
        give back nothing
    end
    to cycle_ids(ci_tasks)
        set ci_ids to []
        set ci_present to collections.defaultdict(no)
        set ci_counts to collections.defaultdict(0)
        set ci_dependents to collections.defaultdict([])
        for each ci_task in ci_tasks
            if ci_task.status is PU_STATUS_QUEUED or ci_task.status is PU_STATUS_PAUSED then
                set ci_ids to push(ci_ids, ci_task.id)
                set ci_present to collections.put(ci_present, ci_task.id, yes)
                set ci_counts to collections.put(ci_counts, ci_task.id, 0)
                set ci_dependents to collections.put(ci_dependents, ci_task.id, [])
            end
        end
        for each ci_task in ci_tasks
            if ci_task.status is PU_STATUS_QUEUED or ci_task.status is PU_STATUS_PAUSED then
                for each ci_dep in ci_task.dependencies
                    if collections.get(ci_present, ci_dep).value is yes then
                        set ci_dep_list to collections.get(ci_dependents, ci_dep)
                        set ci_new_list to push(ci_dep_list.value, ci_task.id)
                        set ci_dependents to collections.put(ci_dep_list.dict, ci_dep, ci_new_list)
                        set ci_count_lookup to collections.get(ci_counts, ci_task.id)
                        set ci_counts to collections.put(ci_count_lookup.dict, ci_task.id, ci_count_lookup.value + 1)
                    end
                end
            end
        end
        set ci_queue to []
        for each ci_id in ci_ids
            if collections.get(ci_counts, ci_id).value is 0 then
                set ci_queue to push(ci_queue, ci_id)
            end
        end
        set ci_q to 0
        while ci_q < length(ci_queue)
            set ci_node to ci_queue[ci_q]
            set ci_deps_lookup to collections.get(ci_dependents, ci_node)
            for each ci_next in ci_deps_lookup.value
                set ci_next_lookup to collections.get(ci_counts, ci_next)
                set ci_next_count to ci_next_lookup.value - 1
                set ci_counts to collections.put(ci_next_lookup.dict, ci_next, ci_next_count)
                if ci_next_count is 0 then
                    set ci_queue to push(ci_queue, ci_next)
                end
            end
            set ci_q to ci_q + 1
        end
        set ci_out to []
        for each ci_id in ci_ids
            if collections.get(ci_counts, ci_id).value > 0 then
                set ci_out to push(ci_out, ci_id)
            end
        end
        give back ci_out
    end
    to resolve_blocked(rb_state, rb_now)
        set rb_sorted to sort(rb_state.tasks, "id")
        set rb_cycles to cycle_ids(rb_sorted)
        set rb_cycle_seen to collections.defaultdict(no)
        for each rb_cycle_id in rb_cycles
            set rb_cycle_seen to collections.put(rb_cycle_seen, rb_cycle_id, yes)
        end
        set rb_skipped to []
        set rb_messages to []
        for each rb_task in rb_sorted
            if rb_task.status is PU_STATUS_QUEUED then
                set rb_dep to dependency_state_sorted(rb_sorted, rb_task, rb_skipped)
                if rb_dep.status is "failed" then
                    set rb_skipped to push(rb_skipped, rb_task.id)
                    set rb_messages to push(rb_messages, rb_dep.message)
                else if collections.get(rb_cycle_seen, rb_task.id).value is yes then
                    set rb_skipped to push(rb_skipped, rb_task.id)
                    set rb_messages to push(rb_messages, "Dependency cycle detected.")
                end
            end
        end
        if length(rb_skipped) is 0 then
            set rb_state.tasks to rb_sorted
            give back rb_state
        end
        set rb_new_tasks to []
        set rb_skip_i to 0
        for each rb_task in rb_sorted
            set rb_is_skip to no
            if rb_skip_i < length(rb_skipped) then
                if rb_skipped[rb_skip_i] is rb_task.id then
                    set rb_is_skip to yes
                end
            end
            if rb_is_skip is yes then
                set rb_task.status to PU_STATUS_SKIPPED
                set rb_task.finished to rb_now
                set rb_task.worker to nothing
                set rb_task.exit_code to nothing
                set rb_task.message to rb_messages[rb_skip_i]
                set rb_skip_i to rb_skip_i + 1
            end
            set rb_new_tasks to push(rb_new_tasks, rb_task)
        end
        set rb_state.tasks to rb_new_tasks
        set rb_state to bump_stat(rb_state, "skipped", length(rb_skipped))
        set rb_state.updated to rb_now
        give back rb_state
    end
    to task_eligible(te_state, te_task)
        if te_task.status is not PU_STATUS_QUEUED then
            give back no
        end
        set te_group to find_group(te_state, te_task.group)
        if te_group is nothing then
            give back no
        end
        if te_group.paused is yes then
            give back no
        end
        if count_slots(te_state, te_task.group) >= te_group.parallel then
            give back no
        end
        set te_dep to dependency_state(te_state, te_task)
        if te_dep.status is not "ready" then
            give back no
        end
        if free_slot(te_state, te_task.group, te_group.parallel) is nothing then
            give back no
        end
        give back yes
    end
    to pick_task(pt_state)
        set pt_best to nothing
        for each pt_task in pt_state.tasks
            if task_eligible(pt_state, pt_task) is yes then
                if pt_best is nothing then
                    set pt_best to pt_task
                else if pt_task.priority > pt_best.priority then
                    set pt_best to pt_task
                else if pt_task.priority is pt_best.priority and pt_task.id < pt_best.id then
                    set pt_best to pt_task
                end
            end
        end
        give back pt_best
    end
    to start_task_at(stt_state, stt_task, stt_now, stt_slot)
        set stt_task.status to PU_STATUS_RUNNING
        set stt_task.started to stt_now
        set stt_task.finished to nothing
        set stt_task.exit_code to nothing
        set stt_task.worker to stt_slot
        set stt_task.attempts to stt_task.attempts + 1
        set stt_task.message to ""
        set stt_state to bump_stat(stt_state, "started", 1)
        set stt_state.updated to stt_now
        set stt_state to replace_task(stt_state, stt_task)
        set stt_dispatch to {id: stt_task.id, command: stt_task.command, group: stt_task.group, worker: stt_slot, cwd: stt_task.cwd, env: stt_task.env, dependencies: stt_task.dependencies, log_cursor: stt_task.last_log_seq}
        give back {ok: yes, state: stt_state, dispatch: stt_dispatch, message: ""}
    end
    to start_task(stt_state, stt_task, stt_now)
        set stt_group to find_group(stt_state, stt_task.group)
        if stt_group is nothing then
            give back {ok: no, state: stt_state, dispatch: nothing, message: "No worker slot available."}
        end
        if count_slots(stt_state, stt_task.group) >= stt_group.parallel then
            give back {ok: no, state: stt_state, dispatch: nothing, message: "No worker slot available."}
        end
        set stt_slot to free_slot(stt_state, stt_task.group, stt_group.parallel)
        if stt_slot is nothing then
            give back {ok: no, state: stt_state, dispatch: nothing, message: "No worker slot available."}
        end
        give back start_task_at(stt_state, stt_task, stt_now, stt_slot)
    end
    to group_runtime_counts(grc_state, grc_tasks)
        set grc_out to []
        for each grc_group in grc_state.groups
            set grc_count to 0
            set grc_used to []
            for each grc_task in grc_tasks
                if grc_task.group is grc_group.name and status_occupies_slot(grc_task.status, grc_task.worker) is yes then
                    set grc_count to grc_count + 1
                    set grc_used to list_add_once(grc_used, grc_task.worker)
                end
            end
            set grc_out to push(grc_out, {name: grc_group.name, parallel: grc_group.parallel, paused: grc_group.paused, count: grc_count, used: grc_used})
        end
        give back grc_out
    end
    to runtime_group_index(rgi_counts, rgi_name)
        set rgi_i to 0
        while rgi_i < length(rgi_counts)
            if rgi_counts[rgi_i].name is rgi_name then
                give back rgi_i
            end
            set rgi_i to rgi_i + 1
        end
        give back nothing
    end
    to runtime_free_slot(rfs_used, rfs_parallel)
        set rfs_i to 0
        while rfs_i < rfs_parallel
            if list_contains(rfs_used, rfs_i) is no then
                give back rfs_i
            end
            set rfs_i to rfs_i + 1
        end
        give back nothing
    end
    to merge_started_tasks(mst_tasks, mst_started)
        set mst_out to []
        set mst_i to 0
        for each mst_task in mst_tasks
            set mst_more to yes
            while mst_more is yes
                if mst_i < length(mst_started) then
                    if mst_started[mst_i].id < mst_task.id then
                        set mst_i to mst_i + 1
                    else
                        set mst_more to no
                    end
                else
                    set mst_more to no
                end
            end
            set mst_matched to no
            if mst_i < length(mst_started) then
                if mst_started[mst_i].id is mst_task.id then
                    set mst_matched to yes
                end
            end
            if mst_matched is yes then
                set mst_out to push(mst_out, mst_started[mst_i])
                set mst_i to mst_i + 1
            else
                set mst_out to push(mst_out, mst_task)
            end
        end
        give back mst_out
    end
    to tick_internal(tk_state, tk_now, tk_limit)
        set tk_state to resolve_blocked(tk_state, tk_now)
        set tk_dispatches to []
        if tk_limit < 0 then
            give back {ok: yes, state: tk_state, dispatches: tk_dispatches, message: ""}
        end
        if tk_state.paused is yes then
            give back {ok: yes, state: tk_state, dispatches: tk_dispatches, message: ""}
        end
        set tk_tasks to sort(tk_state.tasks, "id")
        set tk_counts to group_runtime_counts(tk_state, tk_tasks)
        set tk_candidates to []
        for each tk_task in tk_tasks
            set tk_candidates to push(tk_candidates, {task: tk_task, rank: 0 - tk_task.priority})
        end
        set tk_candidates to sort(tk_candidates, "rank")
        set tk_started to []
        for each tk_candidate in tk_candidates
            set tk_stop to no
            if tk_limit > 0 then
                if length(tk_dispatches) >= tk_limit then
                    set tk_stop to yes
                end
            end
            if tk_stop is yes then
                break
            end
            set tk_task to tk_candidate.task
            if tk_task.status is PU_STATUS_QUEUED then
                set tk_gi to runtime_group_index(tk_counts, tk_task.group)
                if tk_gi is not nothing then
                    set tk_group to tk_counts[tk_gi]
                    if tk_group.paused is no and tk_group.count < tk_group.parallel then
                        set tk_dep to dependency_state_sorted(tk_tasks, tk_task, [])
                        if tk_dep.status is "ready" then
                            set tk_slot to runtime_free_slot(tk_group.used, tk_group.parallel)
                            if tk_slot is not nothing then
                                set tk_task.status to PU_STATUS_RUNNING
                                set tk_task.started to tk_now
                                set tk_task.finished to nothing
                                set tk_task.exit_code to nothing
                                set tk_task.worker to tk_slot
                                set tk_task.attempts to tk_task.attempts + 1
                                set tk_task.message to ""
                                set tk_started to push(tk_started, tk_task)
                                set tk_group.count to tk_group.count + 1
                                set tk_group.used to list_add_once(tk_group.used, tk_slot)
                                set tk_counts to list_set_at(tk_counts, tk_gi, tk_group)
                                set tk_dispatches to push(tk_dispatches, {id: tk_task.id, command: tk_task.command, group: tk_task.group, worker: tk_slot, cwd: tk_task.cwd, env: tk_task.env, dependencies: tk_task.dependencies, log_cursor: tk_task.last_log_seq})
                            end
                        end
                    end
                end
            end
        end
        if length(tk_dispatches) > 0 then
            set tk_started to sort(tk_started, "id")
            set tk_state.tasks to merge_started_tasks(tk_tasks, tk_started)
            set tk_state to bump_stat(tk_state, "started", length(tk_dispatches))
            set tk_state.updated to tk_now
        else
            set tk_state.tasks to tk_tasks
        end
        give back {ok: yes, state: tk_state, dispatches: tk_dispatches, message: ""}
    end
    to tick(tk_state, tk_now)
        give back tick_internal(tk_state, tk_now, 0)
    end
    to schedule_retry(sr_state, sr_id, sr_reason, sr_now)
        set sr_task to find_task(sr_state, sr_id)
        if sr_task is nothing then
            give back {retried: no, state: sr_state}
        end
        if sr_task.retries >= sr_task.max_retries then
            give back {retried: no, state: sr_state}
        end
        set sr_task.retries to sr_task.retries + 1
        set sr_task.status to PU_STATUS_QUEUED
        set sr_task.started to nothing
        set sr_task.finished to nothing
        set sr_task.exit_code to nothing
        set sr_task.worker to nothing
        set sr_task.message to "retry " + to_text(sr_task.retries) + "/" + to_text(sr_task.max_retries) + ": " + sr_reason
        set sr_state to bump_stat(sr_state, "retried", 1)
        set sr_state.updated to sr_now
        set sr_state to replace_task(sr_state, sr_task)
        give back {retried: yes, state: sr_state}
    end
    to complete_task(cp_state, cp_id, cp_exit_code, cp_now)
        set cp_task to find_task(cp_state, cp_id)
        if cp_task is nothing then
            give back {ok: no, state: cp_state, task: nothing, retried: no, message: "Unknown task: " + to_text(cp_id)}
        end
        if cp_task.status is not PU_STATUS_RUNNING and cp_task.status is not PU_STATUS_PAUSED then
            give back {ok: no, state: cp_state, task: cp_task, retried: no, message: "Task is not running: " + to_text(cp_id)}
        end
        if cp_task.worker is nothing then
            give back {ok: no, state: cp_state, task: cp_task, retried: no, message: "Task has no worker: " + to_text(cp_id)}
        end
        set cp_code to int_or(cp_exit_code, 1)
        set cp_task.finished to cp_now
        set cp_task.exit_code to cp_code
        set cp_task.last_exit_code to cp_code
        set cp_task.worker to nothing
        set cp_state.updated to cp_now
        set cp_state to replace_task(cp_state, cp_task)
        if cp_code is not 0 then
            set cp_retry to schedule_retry(cp_state, cp_task.id, "exit " + to_text(cp_code), cp_now)
            if cp_retry.retried is yes then
                give back {ok: yes, state: cp_retry.state, task: find_task(cp_retry.state, cp_task.id), retried: yes, message: ""}
            end
        end
        if cp_code is 0 then
            set cp_task.status to PU_STATUS_SUCCESS
            set cp_task.message to "exit 0"
            set cp_state to bump_stat(cp_state, "succeeded", 1)
        else
            set cp_task.status to PU_STATUS_FAILED
            set cp_task.message to "exit " + to_text(cp_code)
            set cp_state to bump_stat(cp_state, "failed", 1)
        end
        set cp_state.updated to cp_now
        set cp_state to replace_task(cp_state, cp_task)
        give back {ok: yes, state: cp_state, task: cp_task, retried: no, message: ""}
    end
    to fail_task(fl_state, fl_id, fl_reason, fl_now)
        set fl_task to find_task(fl_state, fl_id)
        if fl_task is nothing then
            give back {ok: no, state: fl_state, task: nothing, retried: no, message: "Unknown task: " + to_text(fl_id)}
        end
        if status_terminal(fl_task.status) is yes then
            give back {ok: no, state: fl_state, task: fl_task, retried: no, message: "Task is already finished."}
        end
        set fl_reason_text to text_or(fl_reason, "failed")
        if text_byte_length(fl_reason_text) > PU_MAX_REQUEST then
            give back {ok: no, state: fl_state, task: fl_task, retried: no, message: "Failure reason is too large."}
        end
        set fl_retry to schedule_retry(fl_state, fl_task.id, fl_reason_text, fl_now)
        if fl_retry.retried is yes then
            give back {ok: yes, state: fl_retry.state, task: find_task(fl_retry.state, fl_task.id), retried: yes, message: ""}
        end
        set fl_task to find_task(fl_retry.state, fl_task.id)
        set fl_task.status to PU_STATUS_FAILED
        set fl_task.finished to fl_now
        set fl_task.worker to nothing
        set fl_task.message to fl_reason_text
        set fl_state to bump_stat(fl_retry.state, "failed", 1)
        set fl_state.updated to fl_now
        set fl_state to replace_task(fl_state, fl_task)
        give back {ok: yes, state: fl_state, task: fl_task, retried: no, message: ""}
    end
    to kill_task(kt_state, kt_id, kt_now)
        set kt_task to find_task(kt_state, kt_id)
        if kt_task is nothing then
            give back {ok: no, state: kt_state, task: nothing, message: "Unknown task: " + to_text(kt_id)}
        end
        if status_terminal(kt_task.status) is yes then
            give back {ok: no, state: kt_state, task: kt_task, message: "Task is already finished."}
        end
        set kt_task.status to PU_STATUS_KILLED
        set kt_task.finished to kt_now
        set kt_task.worker to nothing
        set kt_task.exit_code to nothing
        set kt_task.message to "killed"
        set kt_state to bump_stat(kt_state, "killed", 1)
        set kt_state.updated to kt_now
        set kt_state to replace_task(kt_state, kt_task)
        give back {ok: yes, state: kt_state, task: kt_task, message: ""}
    end
    to kill_all(ka_state, ka_now)
        set ka_killed to []
        set ka_i to 0
        while ka_i < length(ka_state.tasks)
            set ka_task to ka_state.tasks[ka_i]
            if status_terminal(ka_task.status) is no then
                set ka_killed to push(ka_killed, ka_task.id)
                set ka_task.status to PU_STATUS_KILLED
                set ka_task.finished to ka_now
                set ka_task.worker to nothing
                set ka_task.exit_code to nothing
                set ka_task.message to "killed"
                set ka_state to bump_stat(ka_state, "killed", 1)
                set ka_state.tasks to list_set_at(ka_state.tasks, ka_i, ka_task)
            end
            set ka_i to ka_i + 1
        end
        if length(ka_killed) > 0 then
            set ka_state.updated to ka_now
        end
        give back {ok: yes, state: ka_state, killed: ka_killed, message: ""}
    end
    to pause_task(pst_state, pst_id, pst_now)
        set pst_task to find_task(pst_state, pst_id)
        if pst_task is nothing then
            give back {ok: no, state: pst_state, task: nothing, message: "Unknown task: " + to_text(pst_id)}
        end
        if status_terminal(pst_task.status) is yes then
            give back {ok: no, state: pst_state, task: pst_task, message: "Task is already finished."}
        end
        set pst_task.status to PU_STATUS_PAUSED
        set pst_task.message to "paused"
        set pst_state.updated to pst_now
        set pst_state to replace_task(pst_state, pst_task)
        give back {ok: yes, state: pst_state, task: pst_task, message: ""}
    end
    to resume_task(rst_state, rst_id, rst_now)
        set rst_task to find_task(rst_state, rst_id)
        if rst_task is nothing then
            give back {ok: no, state: rst_state, task: nothing, message: "Unknown task: " + to_text(rst_id)}
        end
        if rst_task.status is not PU_STATUS_PAUSED then
            give back {ok: no, state: rst_state, task: rst_task, message: "Task is not paused: " + to_text(rst_id)}
        end
        if rst_task.worker is nothing then
            set rst_task.status to PU_STATUS_QUEUED
        else
            set rst_task.status to PU_STATUS_RUNNING
        end
        set rst_task.message to ""
        set rst_state.updated to rst_now
        set rst_state to replace_task(rst_state, rst_task)
        give back {ok: yes, state: rst_state, task: rst_task, message: ""}
    end
    to pause_all(pa_state, pa_now)
        set pa_state.paused to yes
        set pa_state.updated to pa_now
        give back {ok: yes, state: pa_state, message: ""}
    end
    to resume_all(ra_state, ra_now)
        set ra_state.paused to no
        set ra_state.updated to ra_now
        give back {ok: yes, state: ra_state, message: ""}
    end
    to restart_task(rtt_state, rtt_id, rtt_options, rtt_now)
        set rtt_options to record_or(rtt_options)
        set rtt_task to find_task(rtt_state, rtt_id)
        if rtt_task is nothing then
            give back {ok: no, state: rtt_state, task: nothing, message: "Unknown task: " + to_text(rtt_id)}
        end
        if status_occupies_slot(rtt_task.status, rtt_task.worker) is yes and record_get(rtt_options, "force", no) is no then
            give back {ok: no, state: rtt_state, task: rtt_task, message: "Task is active; pass force to restart it."}
        end
        if record_get(rtt_options, "clear_logs", no) is yes then
            set rtt_task.logs to []
            set rtt_task.log_chars to 0
            set rtt_task.log_dropped to 0
            set rtt_task.log_truncated to no
            set rtt_task.last_log_seq to 0
        end
        set rtt_task.status to PU_STATUS_QUEUED
        if record_get(rtt_options, "paused", no) is yes then
            set rtt_task.status to PU_STATUS_PAUSED
        end
        set rtt_task.started to nothing
        set rtt_task.finished to nothing
        set rtt_task.exit_code to nothing
        set rtt_task.last_exit_code to nothing
        set rtt_task.worker to nothing
        set rtt_task.retries to 0
        set rtt_task.message to "restarted"
        set rtt_state to bump_stat(rtt_state, "restarted", 1)
        set rtt_state.updated to rtt_now
        set rtt_state to replace_task(rtt_state, rtt_task)
        give back {ok: yes, state: rtt_state, task: rtt_task, message: ""}
    end
    to append_log(al_state, al_id, al_stream, al_text, al_now)
        set al_task to find_task(al_state, al_id)
        if al_task is nothing then
            give back {ok: no, state: al_state, seq: 0, message: "Unknown task: " + to_text(al_id)}
        end
        set al_stream_name to text_or(al_stream, "stdout")
        if al_stream_name is not "stdout" and al_stream_name is not "stderr" and al_stream_name is not "system" then
            give back {ok: no, state: al_state, seq: 0, message: "Log stream must be stdout, stderr or system."}
        end
        if not is_text(al_text) then
            set al_text to to_text(al_text)
        end
        set al_bytes to text_byte_length(al_text)
        if al_bytes > PU_MAX_REQUEST then
            give back {ok: no, state: al_state, seq: 0, message: "Log chunk is too large."}
        end
        set al_seq to al_state.next_log_seq
        set al_entry to {seq: al_seq, stream: al_stream_name, text: al_text, at: al_now}
        set al_task.logs to push(al_task.logs, al_entry)
        set al_task.log_chars to al_task.log_chars + al_bytes
        set al_task.last_log_seq to al_seq
        set al_state.next_log_seq to al_seq + 1
        set al_state to bump_stat(al_state, "log_entries", 1)
        set al_state to bump_stat(al_state, "log_chars", al_bytes)
        set al_dropped to 0
        while length(al_task.logs) > al_state.max_log_entries
            if length(al_task.logs) is 0 then
                break
            end
            set al_old to al_task.logs[0]
            set al_task.logs to skip(al_task.logs, 1)
            set al_task.log_chars to al_task.log_chars - text_byte_length(al_old.text)
            set al_dropped to al_dropped + 1
        end
        while al_task.log_chars > al_state.max_log_chars
            if length(al_task.logs) is 0 then
                break
            end
            set al_old to al_task.logs[0]
            set al_task.logs to skip(al_task.logs, 1)
            set al_task.log_chars to al_task.log_chars - text_byte_length(al_old.text)
            set al_dropped to al_dropped + 1
        end
        if al_dropped > 0 then
            set al_task.log_dropped to al_task.log_dropped + al_dropped
            set al_task.log_truncated to yes
        end
        set al_state.updated to al_now
        set al_state to replace_task(al_state, al_task)
        give back {ok: yes, state: al_state, seq: al_seq, message: ""}
    end
    to log_entries_after(le_entries, le_cursor, le_limit)
        set le_out to []
        set le_cursor_ok to int_or(le_cursor, 0)
        set le_limit_ok to bounded_log_limit(le_limit, 200)
        if le_limit_ok < 0 then
            give back le_out
        end
        for each le_entry in le_entries
            if le_entry.seq > le_cursor_ok then
                if length(le_out) < le_limit_ok then
                    set le_out to push(le_out, le_entry)
                end
            end
        end
        give back le_out
    end
    to log_entries_text(lt_entries)
        set lt_text to ""
        for each lt_entry in lt_entries
            set lt_text to lt_text + lt_entry.text
        end
        give back lt_text
    end
    to read_log(rl_state, rl_id, rl_cursor, rl_limit)
        set rl_task to find_task(rl_state, rl_id)
        if rl_task is nothing then
            give back {ok: no, state: rl_state, entries: [], text: "", next_cursor: int_or(rl_cursor, 0), truncated: no, message: "Unknown task: " + to_text(rl_id)}
        end
        set rl_cursor_ok to non_negative_int(rl_cursor, 0)
        set rl_entries to log_entries_after(rl_task.logs, rl_cursor_ok, rl_limit)
        set rl_next to rl_cursor_ok
        if length(rl_entries) > 0 then
            set rl_next to rl_entries[length(rl_entries) - 1].seq
        end
        set rl_truncated to no
        if rl_task.log_truncated is yes then
            if length(rl_task.logs) > 0 then
                if rl_cursor_ok < rl_task.logs[0].seq - 1 then
                    set rl_truncated to yes
                end
            else if rl_cursor_ok < rl_task.last_log_seq then
                set rl_truncated to yes
            end
        end
        set rl_first to 0
        if length(rl_task.logs) > 0 then
            set rl_first to rl_task.logs[0].seq
        end
        give back {ok: yes, state: rl_state, task: rl_task, entries: rl_entries, text: log_entries_text(rl_entries), next_cursor: rl_next, truncated: rl_truncated, dropped: rl_task.log_dropped, first_seq: rl_first, last_seq: rl_task.last_log_seq, message: ""}
    end
    to log_text(lg_state, lg_id)
        set lg_task to find_task(lg_state, lg_id)
        if lg_task is nothing then
            give back ""
        end
        give back log_entries_text(lg_task.logs)
    end
    to format_log_entries(fl_entries)
        set fl_lines to []
        for each fl_entry in fl_entries
            set fl_lines to push(fl_lines, "[" + fl_entry.stream + "] " + sanitize_display(fl_entry.text))
        end
        give back join(fl_lines, "\n")
    end
    to follow_logs(fo_state, fo_cursor, fo_limit)
        set fo_cursor_ok to non_negative_int(fo_cursor, 0)
        set fo_limit_ok to bounded_log_limit(fo_limit, 200)
        if fo_limit_ok < 0 then
            give back {ok: yes, state: fo_state, entries: [], next_cursor: fo_cursor_ok, truncated: no, dropped: 0, first_seq: 0, last_seq: 0, message: ""}
        end
        set fo_entries to []
        set fo_truncated to no
        set fo_dropped to 0
        set fo_first to 0
        set fo_last to 0
        for each fo_task in fo_state.tasks
            set fo_logs to list_or(fo_task.logs)
            if length(fo_logs) > 0 then
                if fo_first is 0 or fo_logs[0].seq < fo_first then
                    set fo_first to fo_logs[0].seq
                end
            end
            if fo_task.last_log_seq > fo_last then
                set fo_last to fo_task.last_log_seq
            end
            set fo_dropped to fo_dropped + fo_task.log_dropped
            if fo_task.log_truncated is yes then
                if length(fo_logs) > 0 then
                    if fo_cursor_ok < fo_logs[0].seq - 1 then
                        set fo_truncated to yes
                    end
                else if fo_cursor_ok < fo_task.last_log_seq then
                    set fo_truncated to yes
                end
            end
            for each fo_entry in fo_logs
                if fo_entry.seq > fo_cursor_ok then
                    set fo_entries to push(fo_entries, {task: fo_task.id, seq: fo_entry.seq, stream: fo_entry.stream, text: fo_entry.text, at: fo_entry.at})
                end
            end
        end
        set fo_entries to sort(fo_entries, "seq")
        if length(fo_entries) > fo_limit_ok then
            set fo_entries to take(fo_entries, fo_limit_ok)
        end
        set fo_next to fo_cursor_ok
        if length(fo_entries) > 0 then
            set fo_next to fo_entries[length(fo_entries) - 1].seq
        end
        give back {ok: yes, state: fo_state, entries: fo_entries, next_cursor: fo_next, truncated: fo_truncated, dropped: fo_dropped, first_seq: fo_first, last_seq: fo_last, message: ""}
    end
    to export_log(el_state, el_id, el_path, el_now)
        set el_bad_path to no
        if not is_text(el_path) then
            set el_bad_path to yes
        else if trim(el_path) is "" then
            set el_bad_path to yes
        end
        if el_bad_path is yes then
            give back {ok: no, state: el_state, path: el_path, bytes: 0, message: "Log path must be text."}
        end
        set el_clean to confined_save_path(el_path)
        if el_clean is nothing then
            give back {ok: no, state: el_state, path: el_path, bytes: 0, message: "Log path must stay within the working directory."}
        end
        set el_task to find_task(el_state, el_id)
        if el_task is nothing then
            give back {ok: no, state: el_state, path: el_path, bytes: 0, message: "Unknown task: " + to_text(el_id)}
        end
        set el_text to log_entries_text(el_task.logs)
        try
            files.write(el_clean, el_text)
        catch error of Error el_problem
            give back {ok: no, state: el_state, path: el_clean, bytes: 0, message: el_problem.message}
        end
        give back {ok: yes, state: el_state, path: el_clean, bytes: text_byte_length(el_text), message: ""}
    end
    to task_summary(ts_task)
        set ts_logs to list_or(ts_task.logs)
        give back {id: ts_task.id, command: ts_task.command, group: ts_task.group, status: ts_task.status, priority: ts_task.priority, created: ts_task.created, enqueued: ts_task.enqueued, started: ts_task.started, finished: ts_task.finished, exit_code: ts_task.exit_code, last_exit_code: ts_task.last_exit_code, worker: ts_task.worker, attempts: ts_task.attempts, max_retries: ts_task.max_retries, retries: ts_task.retries, dependencies: ts_task.dependencies, label: ts_task.label, cwd: ts_task.cwd, message: ts_task.message, log_entries: length(ts_logs), log_chars: ts_task.log_chars, log_dropped: ts_task.log_dropped, log_truncated: ts_task.log_truncated, last_log_seq: ts_task.last_log_seq}
    end
    to task_detail(td_task)
        set td_summary to task_summary(td_task)
        set td_summary.env to td_task.env
        set td_summary.logs to td_task.logs
        give back td_summary
    end
    to list_tasks(ls_state, ls_options)
        set ls_options to record_or(ls_options)
        set ls_group to record_get(ls_options, "group", nothing)
        set ls_status to record_get(ls_options, "status", nothing)
        set ls_out to []
        for each ls_task in ls_state.tasks
            set ls_keep to yes
            if ls_group is not nothing and ls_task.group is not ls_group then
                set ls_keep to no
            end
            if ls_status is not nothing and ls_task.status is not ls_status then
                set ls_keep to no
            end
            if ls_keep is yes then
                set ls_out to push(ls_out, task_summary(ls_task))
            end
        end
        set ls_sort to text_or(record_get(ls_options, "sort", "id"), "id")
        if ls_sort is not "id" and ls_sort is not "priority" and ls_sort is not "created" and ls_sort is not "status" then
            set ls_sort to "id"
        end
        set ls_sorted to sort(ls_out, ls_sort)
        set ls_offset to non_negative_int(record_get(ls_options, "offset", 0), 0)
        if ls_offset > 0 then
            set ls_sorted to skip(ls_sorted, ls_offset)
        end
        set ls_limit to int_or(record_get(ls_options, "limit", 0), 0)
        if ls_limit < 0 then
            give back []
        end
        if ls_limit > 0 then
            if length(ls_sorted) > ls_limit then
                set ls_sorted to take(ls_sorted, ls_limit)
            end
        end
        give back ls_sorted
    end
    to format_task_line(ftl_task)
        set ftl_status to text.pad(ftl_task.status, 8, " ")
        set ftl_id to text.align(to_text(ftl_task.id), 5, "right")
        set ftl_group to text.pad(sanitize_display(text_or(ftl_task.group, "")), 10, " ")
        set ftl_prio to text.align(to_text(ftl_task.priority), 4, "right")
        set ftl_command to sanitize_display(text_or(ftl_task.command, ""))
        give back ftl_id + "  " + ftl_status + "  " + ftl_group + "  " + ftl_prio + "  " + ftl_command
    end
    to format_task_table(ftt_tasks)
        set ftt_lines to [text.align("ID", 5, "right") + "  " + text.pad("STATUS", 8, " ") + "  " + text.pad("GROUP", 10, " ") + "  " + text.align("PRIO", 4, "right") + "  COMMAND"]
        for each ftt_task in ftt_tasks
            set ftt_lines to push(ftt_lines, format_task_line(ftt_task))
        end
        give back join(ftt_lines, "\n")
    end
    to format_group_line(fgl_group)
        set fgl_name to text.pad(sanitize_display(fgl_group.name), 16, " ")
        set fgl_state to "running"
        if fgl_group.paused is yes then
            set fgl_state to "paused"
        end
        give back fgl_name + " parallel=" + to_text(fgl_group.parallel) + " active=" + to_text(fgl_group.running) + " queued=" + to_text(fgl_group.queued) + " " + fgl_state
    end
    to stats_summary(ss_state)
        set ss_tasks to ss_state.tasks
        set ss_running to 0
        for each ss_task in ss_tasks
            if status_occupies_slot(ss_task.status, ss_task.worker) is yes then
                set ss_running to ss_running + 1
            end
        end
        give back {tasks: length(ss_tasks), queued: count_status(ss_tasks, PU_STATUS_QUEUED), running: ss_running, paused: count_status(ss_tasks, PU_STATUS_PAUSED), success: count_status(ss_tasks, PU_STATUS_SUCCESS), failed: count_status(ss_tasks, PU_STATUS_FAILED), killed: count_status(ss_tasks, PU_STATUS_KILLED), skipped: count_status(ss_tasks, PU_STATUS_SKIPPED), groups: length(ss_state.groups), paused_all: ss_state.paused, next_id: ss_state.next_id, next_log_seq: ss_state.next_log_seq, log_entries: ss_state.stats.log_entries, log_chars: ss_state.stats.log_chars, added: ss_state.stats.added, started: ss_state.stats.started, succeeded: ss_state.stats.succeeded, failed_total: ss_state.stats.failed, killed_total: ss_state.stats.killed, skipped_total: ss_state.stats.skipped, removed: ss_state.stats.removed, cleaned: ss_state.stats.cleaned, restarted: ss_state.stats.restarted, retried: ss_state.stats.retried}
    end
    to state_summary(st_state)
        give back {format: st_state.format, version: st_state.version, paused: st_state.paused, default_group: st_state.default_group, groups: group_summaries(st_state), stats: stats_summary(st_state), created: st_state.created, updated: st_state.updated}
    end
    to save_state(sv_state, sv_path)
        set sv_bad_path to no
        if not is_text(sv_path) then
            set sv_bad_path to yes
        else if trim(sv_path) is "" then
            set sv_bad_path to yes
        end
        if sv_bad_path is yes then
            give back {ok: no, path: sv_path, bytes: 0, checksum: "", message: "State path must be text."}
        end
        if sensitive_path(sv_path) is yes then
            give back {ok: no, path: sv_path, bytes: 0, checksum: "", message: "State path cannot be a device or virtual file."}
        end
        set sv_payload to json.stringify(sv_state)
        if text_byte_length(sv_payload) > PU_MAX_STATE_BYTES then
            give back {ok: no, path: sv_path, bytes: 0, checksum: "", message: "State is too large."}
        end
        set sv_checksum to hash.sha256(sv_payload)
        set sv_temp to sv_path + ".tmp"
        try
            files.write(sv_temp, sv_checksum + " " + sv_payload)
        catch error of Error sv_write_problem
            give back {ok: no, path: sv_path, bytes: 0, checksum: "", message: sv_write_problem.message}
        end
        try
            files.rename(sv_temp, sv_path)
        catch error of Error sv_rename_problem
            if files.exists(sv_temp) then
                files.delete(sv_temp)
            end
            give back {ok: no, path: sv_path, bytes: 0, checksum: "", message: sv_rename_problem.message}
        end
        give back {ok: yes, path: sv_path, bytes: text_byte_length(sv_payload), checksum: sv_checksum, message: ""}
    end
    to validate_state(vs_state)
        if not is_record(vs_state) then
            give back {ok: no, message: "State is not an object."}
        end
        if record_get(vs_state, "format", "") is not PU_FORMAT then
            give back {ok: no, message: "Unknown state format."}
        end
        if int_or(record_get(vs_state, "version", 0), 0) is not PU_FORMAT_VERSION then
            give back {ok: no, message: "Unsupported state version."}
        end
        if not is_list(record_get(vs_state, "tasks", [])) then
            give back {ok: no, message: "State tasks must be a list."}
        end
        if not is_list(record_get(vs_state, "groups", [])) then
            give back {ok: no, message: "State groups must be a list."}
        end
        if int_or(record_get(vs_state, "next_id", 0), 0) < 1 then
            give back {ok: no, message: "State next_id is invalid."}
        end
        if int_or(record_get(vs_state, "next_log_seq", 0), 0) < 1 then
            give back {ok: no, message: "State next_log_seq is invalid."}
        end
        give back {ok: yes, message: ""}
    end
    to decode_state_payload(dp_text)
        if not is_text(dp_text) then
            give back {ok: no, state: nothing, message: "State file is not text."}
        end
        set dp_space to text.index_of(dp_text, " ")
        if dp_space is nothing then
            give back {ok: no, state: nothing, message: "State file has no checksum separator."}
        end
        set dp_checksum to text.slice(dp_text, 0, dp_space)
        set dp_payload to text.slice(dp_text, dp_space + 1, length(dp_text) - dp_space - 1)
        if length(dp_checksum) is not 64 or regex.is_match(lowercase(dp_checksum), "^[0-9a-f]+$") is no then
            give back {ok: no, state: nothing, message: "State file checksum is malformed."}
        end
        if hash.sha256(dp_payload) is not lowercase(dp_checksum) then
            give back {ok: no, state: nothing, message: "State file checksum does not match."}
        end
        set dp_parsed to nothing
        try
            set dp_parsed to json.parse(dp_payload)
        catch error of Error dp_problem
            give back {ok: no, state: nothing, message: "Cannot parse state: " + dp_problem.message}
        end
        set dp_valid to validate_state(dp_parsed)
        if dp_valid.ok is no then
            give back {ok: no, state: nothing, message: dp_valid.message}
        end
        give back {ok: yes, state: normalize_state(dp_parsed), message: ""}
    end
    to load_state(ld_path)
        set ld_bad_path to no
        if not is_text(ld_path) then
            set ld_bad_path to yes
        else if trim(ld_path) is "" then
            set ld_bad_path to yes
        end
        if ld_bad_path is yes then
            give back {ok: no, missing: no, state: nothing, message: "State path must be text."}
        end
        if sensitive_path(ld_path) is yes then
            give back {ok: no, missing: no, state: nothing, message: "State path cannot be a device or virtual file."}
        end
        if files.exists(ld_path) is no then
            give back {ok: no, missing: yes, state: nothing, message: "State file not found: " + ld_path}
        end
        set ld_text to ""
        try
            set ld_text to files.read(ld_path)
        catch error of Error ld_problem
            give back {ok: no, missing: no, state: nothing, message: ld_problem.message}
        end
        if text_byte_length(ld_text) > PU_MAX_STATE_BYTES then
            give back {ok: no, missing: no, state: nothing, message: "State file is too large."}
        end
        set ld_decoded to decode_state_payload(trim(ld_text))
        if ld_decoded.ok is no then
            give back {ok: no, missing: no, state: nothing, message: ld_decoded.message}
        end
        give back {ok: yes, missing: no, state: ld_decoded.state, message: ""}
    end
    to apply_options(ao_state, ao_options)
        set ao_options to record_or(ao_options)
        if record_get(ao_options, "max_tasks", nothing) is not nothing then
            set ao_state.max_tasks to positive_int(record_get(ao_options, "max_tasks", ao_state.max_tasks), ao_state.max_tasks)
        end
        if record_get(ao_options, "max_log_entries", nothing) is not nothing then
            set ao_state.max_log_entries to positive_int(record_get(ao_options, "max_log_entries", ao_state.max_log_entries), ao_state.max_log_entries)
        end
        if record_get(ao_options, "max_log_chars", nothing) is not nothing then
            set ao_state.max_log_chars to positive_int(record_get(ao_options, "max_log_chars", ao_state.max_log_chars), ao_state.max_log_chars)
        end
        if record_get(ao_options, "parallel", nothing) is not nothing then
            set ao_group to find_group(ao_state, ao_state.default_group)
            if ao_group is not nothing then
                set ao_group.parallel to clamp_int(record_get(ao_options, "parallel", ao_group.parallel), 1, PU_MAX_PARALLEL)
                set ao_state to replace_group(ao_state, ao_group)
            end
        end
        give back ao_state
    end
    to open_daemon(od_options)
        set od_options to record_or(od_options)
        set od_path to text_or(record_get(od_options, "path", PU_DEFAULT_PATH), PU_DEFAULT_PATH)
        if trim(od_path) is "" then
            set od_path to PU_DEFAULT_PATH
        end
        if sensitive_path(od_path) is yes then
            give back {ok: no, state: nothing, path: od_path, created: no, repaired: no, message: "State path cannot be a device or virtual file."}
        end
        set od_now to int_or(record_get(od_options, "now", 0), 0)
        set od_reset to record_get(od_options, "reset", no)
        if od_reset is yes then
            set od_state to apply_options(empty_state(0), od_options)
            set od_state.created to od_now
            set od_state.updated to od_now
            set od_saved to save_state(od_state, od_path)
            if od_saved.ok is no then
                give back {ok: no, state: od_state, path: od_path, created: yes, repaired: no, message: od_saved.message}
            end
            give back {ok: yes, state: od_state, path: od_path, created: yes, repaired: no, message: ""}
        end
        set od_loaded to load_state(od_path)
        if od_loaded.ok is yes then
            set od_state to apply_options(od_loaded.state, od_options)
            give back {ok: yes, state: od_state, path: od_path, created: no, repaired: no, message: ""}
        end
        if od_loaded.missing is yes then
            set od_state to apply_options(empty_state(0), od_options)
            set od_state.created to od_now
            set od_state.updated to od_now
            set od_saved to save_state(od_state, od_path)
            if od_saved.ok is no then
                give back {ok: no, state: od_state, path: od_path, created: yes, repaired: no, message: od_saved.message}
            end
            give back {ok: yes, state: od_state, path: od_path, created: yes, repaired: no, message: ""}
        end
        if record_get(od_options, "recover", no) is yes then
            set od_backup to od_path + ".corrupt"
            if files.exists(od_backup) then
                files.delete(od_backup)
            end
            try
                files.rename(od_path, od_backup)
            catch error of Error od_move_problem
                give back {ok: no, state: nothing, path: od_path, created: no, repaired: no, message: od_move_problem.message}
            end
            set od_state to apply_options(empty_state(0), od_options)
            set od_state.created to od_now
            set od_state.updated to od_now
            set od_saved to save_state(od_state, od_path)
            if od_saved.ok is no then
                give back {ok: no, state: od_state, path: od_path, created: yes, repaired: yes, message: od_saved.message}
            end
            give back {ok: yes, state: od_state, path: od_path, created: yes, repaired: yes, message: od_loaded.message}
        end
        give back {ok: no, state: nothing, path: od_path, created: no, repaired: no, message: od_loaded.message}
    end
    to daemon_status(dst_path)
        set dst_loaded to load_state(dst_path)
        if dst_loaded.ok is no then
            set dst_opened to open_daemon({path: dst_path, now: 0})
            if dst_opened.ok is no then
                give back {ok: no, summary: nothing, message: dst_opened.message}
            end
            give back {ok: yes, summary: state_summary(dst_opened.state), created: dst_opened.created, message: ""}
        end
        give back {ok: yes, summary: state_summary(dst_loaded.state), created: no, message: ""}
    end
    to usage(us_marker)
        set us_lines to [PU_NAME + " " + PU_VERSION + " - daemon-backed shell task queue with parallel workers and log streaming", "", "Usage:", "  rb run src/app-pueue.rb [--state FILE] <command> [options]", "", "Commands:", "  add COMMAND... [--group G] [--priority N] [--after ID] [--label L] [--cwd DIR] [--retries N] [--paused]", "  list [--group G] [--status S] [--sort FIELD] [--offset N] [--limit N] [--json]", "  status [ID] [--json]", "  log ID [--cursor N] [--limit N] [--json]", "  follow [--cursor N] [--limit N] [--json]", "  tick [--limit N] [--json]", "  finish ID EXIT_CODE [--now N]", "  output ID [TEXT] [--stream stdout|stderr|system] [--now N]", "  start [all|ID]", "  pause [all|ID]", "  kill [all|ID]", "  restart ID [--clear-logs] [--paused] [--force]", "  remove ID [--force]", "  clean [--force]", "  groups [--json]", "  group list", "  group add NAME [PARALLEL]", "  group remove NAME [--force]", "  group parallel NAME N", "  group pause NAME", "  group resume NAME", "  stats [--json]", "  save [FILE]", "  help", "  version", "", "Options:", "  --state FILE      state file (default " + PU_DEFAULT_PATH + ")", "  --now SECONDS     injected clock for deterministic tests", "  --json            print machine-readable JSON", "  --force           force an operation that is otherwise refused", "  --                 stop option parsing; the rest belongs to COMMAND", "", "Redblue v0.12 has no process spawn, thread, daemon, socket, or fsync API.", "The daemon model persists state through checksummed temp-file renames and", "hands each started task to an external worker; the worker feeds output back", "with the output command and completion with the finish command. See", "docs/ledger/app-pueue.md for the core gaps."]
        give back join(us_lines, "\n")
    end
    to decode_request(dr_text)
        if not is_text(dr_text) then
            give back {ok: no, request: nothing, message: "Request must be text."}
        end
        if text_byte_length(dr_text) > PU_MAX_REQUEST then
            give back {ok: no, request: nothing, message: "Request is too large."}
        end
        set dr_clean to trim(dr_text)
        if dr_clean is "" then
            give back {ok: no, request: nothing, message: "Request is empty."}
        end
        set dr_parsed to nothing
        try
            set dr_parsed to json.parse(dr_clean)
        catch error of Error dr_problem
            give back {ok: no, request: nothing, message: "Cannot parse request: " + dr_problem.message}
        end
        if not is_record(dr_parsed) then
            give back {ok: no, request: nothing, message: "Request must be a JSON object."}
        end
        set dr_action to text_or(record_get(dr_parsed, "action", ""), "")
        if dr_action is "" then
            set dr_action to text_or(record_get(dr_parsed, "op", ""), "")
        end
        if dr_action is "" then
            give back {ok: no, request: nothing, message: "Request needs an action."}
        end
        give back {ok: yes, request: dr_parsed, action: dr_action, message: ""}
    end
    to request_failure(rf_action, rf_message)
        give back {ok: no, action: rf_action, data: nothing, message: rf_message}
    end
    to request_success(rs_action, rs_data, rs_message)
        give back {ok: yes, action: rs_action, data: rs_data, message: rs_message}
    end
    to handle_request(hr_state, hr_request, hr_now)
        set hr_decoded to hr_request
        if is_text(hr_request) then
            set hr_decoded_result to decode_request(hr_request)
            if hr_decoded_result.ok is no then
                give back {ok: no, state: hr_state, response: request_failure("", hr_decoded_result.message), message: hr_decoded_result.message}
            end
            set hr_decoded to hr_decoded_result.request
            set hr_action to hr_decoded_result.action
        else
            set hr_action to text_or(record_get(hr_request, "action", ""), "")
            if hr_action is "" then
                set hr_action to text_or(record_get(hr_request, "op", ""), "")
            end
        end
        if hr_action is "" then
            give back {ok: no, state: hr_state, response: request_failure("", "Request needs an action."), message: "Request needs an action."}
        end
        if hr_action is "ping" or hr_action is "status" then
            if record_get(hr_decoded, "id", nothing) is not nothing then
                set hr_task to find_task(hr_state, record_get(hr_decoded, "id", 0))
                if hr_task is nothing then
                    give back {ok: no, state: hr_state, response: request_failure(hr_action, "Unknown task."), message: "Unknown task."}
                end
                give back {ok: yes, state: hr_state, response: request_success(hr_action, task_detail(hr_task), ""), message: ""}
            end
            if hr_action is "ping" then
                give back {ok: yes, state: hr_state, response: request_success(hr_action, state_summary(hr_state), ""), message: ""}
            end
            give back {ok: yes, state: hr_state, response: request_success(hr_action, state_summary(hr_state), ""), message: ""}
        end
        if hr_action is "add" then
            set hr_added to add_task(hr_state, hr_decoded, hr_now)
            if hr_added.ok is no then
                give back {ok: no, state: hr_state, response: request_failure(hr_action, hr_added.message), message: hr_added.message}
            end
            give back {ok: yes, state: hr_added.state, response: request_success(hr_action, task_summary(hr_added.task), ""), message: ""}
        end
        if hr_action is "list" then
            give back {ok: yes, state: hr_state, response: request_success(hr_action, list_tasks(hr_state, hr_decoded), ""), message: ""}
        end
        if hr_action is "log" then
            set hr_log to read_log(hr_state, record_get(hr_decoded, "id", 0), record_get(hr_decoded, "cursor", 0), record_get(hr_decoded, "limit", 200))
            if hr_log.ok is no then
                give back {ok: no, state: hr_state, response: request_failure(hr_action, hr_log.message), message: hr_log.message}
            end
            give back {ok: yes, state: hr_state, response: request_success(hr_action, {entries: hr_log.entries, text: hr_log.text, next_cursor: hr_log.next_cursor, truncated: hr_log.truncated, dropped: hr_log.dropped, first_seq: hr_log.first_seq, last_seq: hr_log.last_seq}, ""), message: ""}
        end
        if hr_action is "follow" then
            set hr_follow to follow_logs(hr_state, record_get(hr_decoded, "cursor", 0), record_get(hr_decoded, "limit", 200))
            give back {ok: yes, state: hr_state, response: request_success(hr_action, {entries: hr_follow.entries, next_cursor: hr_follow.next_cursor, truncated: hr_follow.truncated, dropped: hr_follow.dropped, first_seq: hr_follow.first_seq, last_seq: hr_follow.last_seq}, ""), message: ""}
        end
        if hr_action is "tick" or hr_action is "run" then
            set hr_limit to int_or(record_get(hr_decoded, "limit", 0), 0)
            set hr_tick to tick_internal(hr_state, hr_now, hr_limit)
            give back {ok: yes, state: hr_tick.state, response: request_success(hr_action, hr_tick.dispatches, ""), message: ""}
        end
        if hr_action is "finish" then
            if record_get(hr_decoded, "exit_code", nothing) is nothing then
                give back {ok: no, state: hr_state, response: request_failure(hr_action, "finish requires exit_code."), message: "finish requires exit_code."}
            end
            set hr_done to complete_task(hr_state, record_get(hr_decoded, "id", 0), record_get(hr_decoded, "exit_code", 1), hr_now)
            if hr_done.ok is no then
                give back {ok: no, state: hr_state, response: request_failure(hr_action, hr_done.message), message: hr_done.message}
            end
            give back {ok: yes, state: hr_done.state, response: request_success(hr_action, task_summary(hr_done.task), ""), message: ""}
        end
        if hr_action is "fail" then
            set hr_fail to fail_task(hr_state, record_get(hr_decoded, "id", 0), text_or(record_get(hr_decoded, "reason", ""), "failed"), hr_now)
            if hr_fail.ok is no then
                give back {ok: no, state: hr_state, response: request_failure(hr_action, hr_fail.message), message: hr_fail.message}
            end
            give back {ok: yes, state: hr_fail.state, response: request_success(hr_action, task_summary(hr_fail.task), ""), message: ""}
        end
        if hr_action is "output" then
            set hr_output to append_log(hr_state, record_get(hr_decoded, "id", 0), record_get(hr_decoded, "stream", "stdout"), record_get(hr_decoded, "text", ""), hr_now)
            if hr_output.ok is no then
                give back {ok: no, state: hr_state, response: request_failure(hr_action, hr_output.message), message: hr_output.message}
            end
            give back {ok: yes, state: hr_output.state, response: request_success(hr_action, {seq: hr_output.seq}, ""), message: ""}
        end
        if hr_action is "kill" then
            if record_get(hr_decoded, "id", nothing) is nothing then
                set hr_kill_all to kill_all(hr_state, hr_now)
                give back {ok: yes, state: hr_kill_all.state, response: request_success(hr_action, {killed: hr_kill_all.killed}, ""), message: ""}
            end
            set hr_kill to kill_task(hr_state, record_get(hr_decoded, "id", 0), hr_now)
            if hr_kill.ok is no then
                give back {ok: no, state: hr_state, response: request_failure(hr_action, hr_kill.message), message: hr_kill.message}
            end
            give back {ok: yes, state: hr_kill.state, response: request_success(hr_action, task_summary(hr_kill.task), ""), message: ""}
        end
        if hr_action is "pause" then
            if record_get(hr_decoded, "id", nothing) is nothing then
                set hr_pause to pause_all(hr_state, hr_now)
            else
                set hr_pause to pause_task(hr_state, record_get(hr_decoded, "id", 0), hr_now)
            end
            if hr_pause.ok is no then
                give back {ok: no, state: hr_state, response: request_failure(hr_action, hr_pause.message), message: hr_pause.message}
            end
            give back {ok: yes, state: hr_pause.state, response: request_success(hr_action, state_summary(hr_pause.state), ""), message: ""}
        end
        if hr_action is "resume" then
            if record_get(hr_decoded, "id", nothing) is nothing then
                if record_get(hr_decoded, "group", nothing) is not nothing then
                    set hr_resume to resume_group(hr_state, record_get(hr_decoded, "group", ""), hr_now)
                else
                    set hr_resume to resume_all(hr_state, hr_now)
                end
            else
                set hr_resume to resume_task(hr_state, record_get(hr_decoded, "id", 0), hr_now)
            end
            if hr_resume.ok is no then
                give back {ok: no, state: hr_state, response: request_failure(hr_action, hr_resume.message), message: hr_resume.message}
            end
            give back {ok: yes, state: hr_resume.state, response: request_success(hr_action, state_summary(hr_resume.state), ""), message: ""}
        end
        if hr_action is "restart" then
            set hr_restart to restart_task(hr_state, record_get(hr_decoded, "id", 0), hr_decoded, hr_now)
            if hr_restart.ok is no then
                give back {ok: no, state: hr_state, response: request_failure(hr_action, hr_restart.message), message: hr_restart.message}
            end
            give back {ok: yes, state: hr_restart.state, response: request_success(hr_action, task_summary(hr_restart.task), ""), message: ""}
        end
        if hr_action is "remove" then
            set hr_remove to remove_task(hr_state, record_get(hr_decoded, "id", 0), record_get(hr_decoded, "force", no), hr_now)
            if hr_remove.ok is no then
                give back {ok: no, state: hr_state, response: request_failure(hr_action, hr_remove.message), message: hr_remove.message}
            end
            give back {ok: yes, state: hr_remove.state, response: request_success(hr_action, {id: record_get(hr_decoded, "id", 0)}, ""), message: ""}
        end
        if hr_action is "clean" then
            set hr_clean to clean_tasks(hr_state, record_get(hr_decoded, "force", no), hr_now)
            give back {ok: yes, state: hr_clean.state, response: request_success(hr_action, {removed: hr_clean.removed}, ""), message: ""}
        end
        if hr_action is "groups" then
            give back {ok: yes, state: hr_state, response: request_success(hr_action, group_summaries(hr_state), ""), message: ""}
        end
        if hr_action is "group_add" then
            set hr_group_add to add_group(hr_state, record_get(hr_decoded, "name", ""), record_get(hr_decoded, "parallel", PU_DEFAULT_PARALLEL), hr_now)
            if hr_group_add.ok is no then
                give back {ok: no, state: hr_state, response: request_failure(hr_action, hr_group_add.message), message: hr_group_add.message}
            end
            give back {ok: yes, state: hr_group_add.state, response: request_success(hr_action, hr_group_add.group, ""), message: ""}
        end
        if hr_action is "group_remove" then
            set hr_group_remove to remove_group(hr_state, record_get(hr_decoded, "name", ""), record_get(hr_decoded, "force", no), hr_now)
            if hr_group_remove.ok is no then
                give back {ok: no, state: hr_state, response: request_failure(hr_action, hr_group_remove.message), message: hr_group_remove.message}
            end
            give back {ok: yes, state: hr_group_remove.state, response: request_success(hr_action, {removed: hr_group_remove.removed}, ""), message: ""}
        end
        if hr_action is "group_parallel" then
            set hr_group_parallel to set_group_parallel(hr_state, record_get(hr_decoded, "name", ""), record_get(hr_decoded, "parallel", 1), hr_now)
            if hr_group_parallel.ok is no then
                give back {ok: no, state: hr_state, response: request_failure(hr_action, hr_group_parallel.message), message: hr_group_parallel.message}
            end
            give back {ok: yes, state: hr_group_parallel.state, response: request_success(hr_action, hr_group_parallel.group, ""), message: ""}
        end
        if hr_action is "group_pause" then
            set hr_group_pause to pause_group(hr_state, record_get(hr_decoded, "name", ""), hr_now)
            if hr_group_pause.ok is no then
                give back {ok: no, state: hr_state, response: request_failure(hr_action, hr_group_pause.message), message: hr_group_pause.message}
            end
            give back {ok: yes, state: hr_group_pause.state, response: request_success(hr_action, hr_group_pause.group, ""), message: ""}
        end
        if hr_action is "group_resume" then
            set hr_group_resume to resume_group(hr_state, record_get(hr_decoded, "name", ""), hr_now)
            if hr_group_resume.ok is no then
                give back {ok: no, state: hr_state, response: request_failure(hr_action, hr_group_resume.message), message: hr_group_resume.message}
            end
            give back {ok: yes, state: hr_group_resume.state, response: request_success(hr_action, hr_group_resume.group, ""), message: ""}
        end
        if hr_action is "stats" then
            give back {ok: yes, state: hr_state, response: request_success(hr_action, stats_summary(hr_state), ""), message: ""}
        end
        if hr_action is "save" then
            set hr_save_path to confined_save_path(record_get(hr_decoded, "path", PU_DEFAULT_PATH))
            if hr_save_path is nothing then
                give back {ok: no, state: hr_state, response: request_failure(hr_action, "Save path must stay within the working directory."), message: "Save path must stay within the working directory."}
            end
            set hr_save to save_state(hr_state, hr_save_path)
            if hr_save.ok is no then
                give back {ok: no, state: hr_state, response: request_failure(hr_action, hr_save.message), message: hr_save.message}
            end
            give back {ok: yes, state: hr_state, response: request_success(hr_action, {path: hr_save.path, bytes: hr_save.bytes, checksum: hr_save.checksum}, ""), message: ""}
        end
        if hr_action is "version" then
            give back {ok: yes, state: hr_state, response: request_success(hr_action, {name: PU_NAME, version: PU_VERSION}, ""), message: ""}
        end
        if hr_action is "help" then
            give back {ok: yes, state: hr_state, response: request_success(hr_action, usage(), ""), message: ""}
        end
        give back {ok: no, state: hr_state, response: request_failure(hr_action, "Unknown action: " + hr_action), message: "Unknown action: " + hr_action}
    end
    to handle_line(hl_state, hl_line, hl_now)
        set hl_handled to handle_request(hl_state, hl_line, hl_now)
        set hl_text to json.stringify(hl_handled.response)
        give back {ok: hl_handled.ok, state: hl_handled.state, response: hl_handled.response, output: hl_text, message: hl_handled.message}
    end
    to option_value(ov_args, ov_name, ov_fallback)
        set ov_i to 0
        while ov_i < length(ov_args)
            set ov_arg to ov_args[ov_i]
            if ov_arg is "--" then
                give back ov_fallback
            end
            if ov_arg is ov_name then
                if ov_i + 1 < length(ov_args) then
                    give back ov_args[ov_i + 1]
                end
                give back ov_fallback
            end
            if starts_with(ov_arg, ov_name + "=") then
                give back text.slice(ov_arg, length(ov_name) + 1, length(ov_arg) - length(ov_name) - 1)
            end
            set ov_i to ov_i + 1
        end
        give back ov_fallback
    end
    to option_all(oa_args, oa_name)
        set oa_out to []
        set oa_i to 0
        while oa_i < length(oa_args)
            set oa_arg to oa_args[oa_i]
            if oa_arg is "--" then
                break
            end
            if oa_arg is oa_name then
                if oa_i + 1 < length(oa_args) then
                    set oa_out to push(oa_out, oa_args[oa_i + 1])
                end
            else if starts_with(oa_arg, oa_name + "=") then
                set oa_out to push(oa_out, text.slice(oa_arg, length(oa_name) + 1, length(oa_arg) - length(oa_name) - 1))
            end
            set oa_i to oa_i + 1
        end
        give back oa_out
    end
    to flag_on(fo_args, fo_name)
        for each fo_arg in fo_args
            if fo_arg is "--" then
                give back no
            end
            if fo_arg is fo_name then
                give back yes
            end
            if starts_with(fo_arg, fo_name + "=") then
                give back yes
            end
        end
        give back no
    end
    to positional_args(ps_args, ps_value_flags, ps_bool_flags)
        set ps_out to []
        set ps_i to 0
        set ps_stop to no
        while ps_i < length(ps_args)
            set ps_arg to ps_args[ps_i]
            if ps_stop is yes then
                set ps_out to push(ps_out, ps_arg)
                set ps_i to ps_i + 1
            else if ps_arg is "--" then
                set ps_stop to yes
                set ps_i to ps_i + 1
            else if list_contains(ps_value_flags, ps_arg) then
                set ps_i to ps_i + 2
            else if list_contains(ps_bool_flags, ps_arg) then
                set ps_i to ps_i + 1
            else if starts_with(ps_arg, "--") then
                set ps_known to no
                for each ps_flag in ps_value_flags
                    if starts_with(ps_arg, ps_flag + "=") then
                        set ps_known to yes
                    end
                end
                for each ps_flag in ps_bool_flags
                    if starts_with(ps_arg, ps_flag + "=") then
                        set ps_known to yes
                    end
                end
                if ps_known is yes then
                    set ps_i to ps_i + 1
                else
                    set ps_out to push(ps_out, ps_arg)
                    set ps_i to ps_i + 1
                end
            else
                set ps_out to push(ps_out, ps_arg)
                set ps_i to ps_i + 1
            end
        end
        give back ps_out
    end
    to parse_id_list(pi_args, pi_name)
        set pi_ids to []
        for each pi_raw in option_all(pi_args, pi_name)
            for each pi_part in text.split(to_text(pi_raw), ",")
                set pi_id to int_or(trim(pi_part), nothing)
                if pi_id is not nothing then
                    set pi_ids to list_add_once(pi_ids, pi_id)
                end
            end
        end
        give back pi_ids
    end
    to wants_all(wa_parts)
        if length(wa_parts) is 0 then
            give back yes
        end
        if wa_parts[0] is "all" then
            give back yes
        end
        give back no
    end
    to apply_command(ac_state, ac_arguments, ac_now)
        if not is_list(ac_arguments) then
            give back {ok: no, state: ac_state, output: "", message: "Arguments must be a list.", persist: no}
        end
        if length(ac_arguments) is 0 then
            give back {ok: yes, state: ac_state, output: usage(0), message: "", persist: no}
        end
        set ac_command to ac_arguments[0]
        if ac_command is "help" or ac_command is "--help" or ac_command is "-h" then
            give back {ok: yes, state: ac_state, output: usage(0), message: "", persist: no}
        end
        if ac_command is "version" or ac_command is "--version" or ac_command is "-v" then
            give back {ok: yes, state: ac_state, output: PU_NAME + " " + PU_VERSION, message: "", persist: no}
        end
        set ac_json to flag_on(ac_arguments, "--json")
        if ac_command is "add" then
            set ac_pos to positional_args(ac_arguments, ["--group", "--priority", "--after", "--label", "--cwd", "--retries", "--now"], ["--paused", "--json"])
            set ac_parts to skip(ac_pos, 1)
            if length(ac_parts) is 0 then
                give back {ok: no, state: ac_state, output: "", message: "add needs a command.", persist: no}
            end
            set ac_options to {command: join(ac_parts, " "), group: text_or(option_value(ac_arguments, "--group", ac_state.default_group), ac_state.default_group), priority: int_or(option_value(ac_arguments, "--priority", 0), 0), dependencies: parse_id_list(ac_arguments, "--after"), label: text_or(option_value(ac_arguments, "--label", ""), ""), cwd: text_or(option_value(ac_arguments, "--cwd", ""), ""), max_retries: int_or(option_value(ac_arguments, "--retries", 0), 0), paused: flag_on(ac_arguments, "--paused")}
            set ac_added to add_task(ac_state, ac_options, ac_now)
            if ac_added.ok is no then
                give back {ok: no, state: ac_state, output: "", message: ac_added.message, persist: no}
            end
            if ac_json then
                give back {ok: yes, state: ac_added.state, output: json.stringify(task_summary(ac_added.task)), message: "", persist: yes}
            end
            give back {ok: yes, state: ac_added.state, output: "Added task " + to_text(ac_added.id) + ": " + sanitize_display(ac_added.task.command), message: "", persist: yes}
        end
        if ac_command is "list" then
            set ac_options to {}
            set ac_group to option_value(ac_arguments, "--group", nothing)
            set ac_status to option_value(ac_arguments, "--status", nothing)
            set ac_limit to option_value(ac_arguments, "--limit", nothing)
            set ac_offset to option_value(ac_arguments, "--offset", nothing)
            set ac_sort to option_value(ac_arguments, "--sort", nothing)
            if ac_group is not nothing then
                set ac_options.group to ac_group
            end
            if ac_status is not nothing then
                set ac_options.status to ac_status
            end
            if ac_limit is not nothing then
                set ac_options.limit to int_or(ac_limit, 0)
            end
            if ac_offset is not nothing then
                set ac_options.offset to int_or(ac_offset, 0)
            end
            if ac_sort is not nothing then
                set ac_options.sort to ac_sort
            end
            set ac_tasks to list_tasks(ac_state, ac_options)
            if ac_json then
                give back {ok: yes, state: ac_state, output: json.stringify(ac_tasks), message: "", persist: no}
            end
            if length(ac_tasks) is 0 then
                give back {ok: yes, state: ac_state, output: "No tasks.", message: "", persist: no}
            end
            give back {ok: yes, state: ac_state, output: format_task_table(ac_tasks), message: "", persist: no}
        end
        if ac_command is "status" then
            set ac_pos to positional_args(ac_arguments, ["--now"], ["--json"])
            set ac_parts to skip(ac_pos, 1)
            if length(ac_parts) > 0 then
                set ac_id to int_or(ac_parts[0], nothing)
                set ac_task to find_task(ac_state, ac_id)
                if ac_task is nothing then
                    give back {ok: no, state: ac_state, output: "", message: "Unknown task: " + to_text(ac_parts[0]), persist: no}
                end
                if ac_json then
                    give back {ok: yes, state: ac_state, output: json.stringify(task_detail(ac_task)), message: "", persist: no}
                end
                give back {ok: yes, state: ac_state, output: format_task_line(task_summary(ac_task)) + "\n" + json.stringify(task_detail(ac_task)), message: "", persist: no}
            end
            if ac_json then
                give back {ok: yes, state: ac_state, output: json.stringify(state_summary(ac_state)), message: "", persist: no}
            end
            set ac_groups to group_summaries(ac_state)
            set ac_lines to [json.stringify(state_summary(ac_state))]
            for each ac_group_row in ac_groups
                set ac_lines to push(ac_lines, format_group_line(ac_group_row))
            end
            give back {ok: yes, state: ac_state, output: join(ac_lines, "\n"), message: "", persist: no}
        end
        if ac_command is "log" then
            set ac_pos to positional_args(ac_arguments, ["--cursor", "--offset", "--limit", "--now"], ["--json"])
            set ac_parts to skip(ac_pos, 1)
            if length(ac_parts) is 0 then
                give back {ok: no, state: ac_state, output: "", message: "log needs a task id.", persist: no}
            end
            set ac_cursor to int_or(option_value(ac_arguments, "--cursor", option_value(ac_arguments, "--offset", 0)), 0)
            set ac_limit to int_or(option_value(ac_arguments, "--limit", 200), 200)
            set ac_log to read_log(ac_state, int_or(ac_parts[0], 0), ac_cursor, ac_limit)
            if ac_log.ok is no then
                give back {ok: no, state: ac_state, output: "", message: ac_log.message, persist: no}
            end
            if ac_json then
                give back {ok: yes, state: ac_state, output: json.stringify({entries: ac_log.entries, text: ac_log.text, next_cursor: ac_log.next_cursor, truncated: ac_log.truncated, dropped: ac_log.dropped, first_seq: ac_log.first_seq, last_seq: ac_log.last_seq}), message: "", persist: no}
            end
            give back {ok: yes, state: ac_state, output: sanitize_output(ac_log.text), message: "", persist: no}
        end
        if ac_command is "follow" then
            set ac_cursor to int_or(option_value(ac_arguments, "--cursor", 0), 0)
            set ac_limit to int_or(option_value(ac_arguments, "--limit", 200), 200)
            set ac_follow to follow_logs(ac_state, ac_cursor, ac_limit)
            if ac_json then
                give back {ok: yes, state: ac_state, output: json.stringify({entries: ac_follow.entries, next_cursor: ac_follow.next_cursor, truncated: ac_follow.truncated, dropped: ac_follow.dropped, first_seq: ac_follow.first_seq, last_seq: ac_follow.last_seq}), message: "", persist: no}
            end
            if length(ac_follow.entries) is 0 then
                give back {ok: yes, state: ac_state, output: "", message: "", persist: no}
            end
            set ac_lines to []
            for each ac_entry in ac_follow.entries
                set ac_lines to push(ac_lines, "[" + to_text(ac_entry.task) + "/" + ac_entry.stream + "] " + sanitize_display(ac_entry.text))
            end
            give back {ok: yes, state: ac_state, output: join(ac_lines, "\n"), message: "", persist: no}
        end
        if ac_command is "tick" or ac_command is "run" then
            set ac_limit to int_or(option_value(ac_arguments, "--limit", 0), 0)
            set ac_tick to tick_internal(ac_state, ac_now, ac_limit)
            if ac_json then
                give back {ok: yes, state: ac_tick.state, output: json.stringify(ac_tick.dispatches), message: "", persist: yes}
            end
            if length(ac_tick.dispatches) is 0 then
                give back {ok: yes, state: ac_tick.state, output: "No tasks started.", message: "", persist: yes}
            end
            set ac_lines to []
            for each ac_dispatch in ac_tick.dispatches
                set ac_lines to push(ac_lines, "Started task " + to_text(ac_dispatch.id) + " in " + sanitize_display(ac_dispatch.group) + " slot " + to_text(ac_dispatch.worker) + ": " + sanitize_display(ac_dispatch.command))
            end
            give back {ok: yes, state: ac_tick.state, output: join(ac_lines, "\n"), message: "", persist: yes}
        end
        if ac_command is "finish" or ac_command is "done" then
            set ac_pos to positional_args(ac_arguments, ["--now"], ["--json"])
            set ac_parts to skip(ac_pos, 1)
            if length(ac_parts) is 0 then
                give back {ok: no, state: ac_state, output: "", message: "finish needs a task id and exit code.", persist: no}
            end
            if length(ac_parts) < 2 then
                give back {ok: no, state: ac_state, output: "", message: "finish needs an explicit exit code.", persist: no}
            end
            set ac_code to int_or(ac_parts[1], 1)
            set ac_done to complete_task(ac_state, int_or(ac_parts[0], 0), ac_code, ac_now)
            if ac_done.ok is no then
                give back {ok: no, state: ac_state, output: "", message: ac_done.message, persist: no}
            end
            if ac_json then
                give back {ok: yes, state: ac_done.state, output: json.stringify(task_summary(ac_done.task)), message: "", persist: yes}
            end
            give back {ok: yes, state: ac_done.state, output: "Task " + to_text(ac_done.task.id) + " " + ac_done.task.status + ".", message: "", persist: yes}
        end
        if ac_command is "fail" then
            set ac_pos to positional_args(ac_arguments, ["--now"], ["--json"])
            set ac_parts to skip(ac_pos, 1)
            if length(ac_parts) is 0 then
                give back {ok: no, state: ac_state, output: "", message: "fail needs a task id.", persist: no}
            end
            set ac_reason to "failed"
            if length(ac_parts) > 1 then
                set ac_reason to join(skip(ac_parts, 1), " ")
            end
            set ac_failed to fail_task(ac_state, int_or(ac_parts[0], 0), ac_reason, ac_now)
            if ac_failed.ok is no then
                give back {ok: no, state: ac_state, output: "", message: ac_failed.message, persist: no}
            end
            give back {ok: yes, state: ac_failed.state, output: "Task " + to_text(ac_failed.task.id) + " failed.", message: "", persist: yes}
        end
        if ac_command is "output" then
            set ac_pos to positional_args(ac_arguments, ["--stream", "--now"], ["--json"])
            set ac_parts to skip(ac_pos, 1)
            if length(ac_parts) is 0 then
                give back {ok: no, state: ac_state, output: "", message: "output needs a task id.", persist: no}
            end
            set ac_text to ""
            if length(ac_parts) > 1 then
                set ac_text to join(skip(ac_parts, 1), " ")
            end
            set ac_written to append_log(ac_state, int_or(ac_parts[0], 0), text_or(option_value(ac_arguments, "--stream", "stdout"), "stdout"), ac_text, ac_now)
            if ac_written.ok is no then
                give back {ok: no, state: ac_state, output: "", message: ac_written.message, persist: no}
            end
            give back {ok: yes, state: ac_written.state, output: "Logged " + to_text(length(ac_text)) + " characters at sequence " + to_text(ac_written.seq) + ".", message: "", persist: yes}
        end
        if ac_command is "start" or ac_command is "resume" then
            set ac_pos to positional_args(ac_arguments, ["--now"], ["--json"])
            set ac_parts to skip(ac_pos, 1)
            if wants_all(ac_parts) is yes then
                set ac_resumed to resume_all(ac_state, ac_now)
            else
                set ac_resumed to resume_task(ac_state, int_or(ac_parts[0], 0), ac_now)
            end
            if ac_resumed.ok is no then
                give back {ok: no, state: ac_state, output: "", message: ac_resumed.message, persist: no}
            end
            give back {ok: yes, state: ac_resumed.state, output: "Daemon resumed.", message: "", persist: yes}
        end
        if ac_command is "pause" then
            set ac_pos to positional_args(ac_arguments, ["--now"], ["--json"])
            set ac_parts to skip(ac_pos, 1)
            if wants_all(ac_parts) is yes then
                set ac_paused to pause_all(ac_state, ac_now)
            else
                set ac_paused to pause_task(ac_state, int_or(ac_parts[0], 0), ac_now)
            end
            if ac_paused.ok is no then
                give back {ok: no, state: ac_state, output: "", message: ac_paused.message, persist: no}
            end
            give back {ok: yes, state: ac_paused.state, output: "Daemon paused.", message: "", persist: yes}
        end
        if ac_command is "kill" then
            set ac_pos to positional_args(ac_arguments, ["--now"], ["--json"])
            set ac_parts to skip(ac_pos, 1)
            if wants_all(ac_parts) is yes then
                set ac_killed to kill_all(ac_state, ac_now)
                give back {ok: yes, state: ac_killed.state, output: "Killed " + to_text(length(ac_killed.killed)) + " tasks.", message: "", persist: yes}
            end
            set ac_killed_one to kill_task(ac_state, int_or(ac_parts[0], 0), ac_now)
            if ac_killed_one.ok is no then
                give back {ok: no, state: ac_state, output: "", message: ac_killed_one.message, persist: no}
            end
            give back {ok: yes, state: ac_killed_one.state, output: "Task " + to_text(ac_killed_one.task.id) + " killed.", message: "", persist: yes}
        end
        if ac_command is "restart" then
            set ac_pos to positional_args(ac_arguments, ["--now"], ["--json", "--clear-logs", "--paused", "--force"])
            set ac_parts to skip(ac_pos, 1)
            if length(ac_parts) is 0 then
                give back {ok: no, state: ac_state, output: "", message: "restart needs a task id.", persist: no}
            end
            set ac_restarted to restart_task(ac_state, int_or(ac_parts[0], 0), {clear_logs: flag_on(ac_arguments, "--clear-logs"), paused: flag_on(ac_arguments, "--paused"), force: flag_on(ac_arguments, "--force")}, ac_now)
            if ac_restarted.ok is no then
                give back {ok: no, state: ac_state, output: "", message: ac_restarted.message, persist: no}
            end
            give back {ok: yes, state: ac_restarted.state, output: "Task " + to_text(ac_restarted.task.id) + " restarted.", message: "", persist: yes}
        end
        if ac_command is "remove" or ac_command is "rm" then
            set ac_pos to positional_args(ac_arguments, ["--now"], ["--json", "--force"])
            set ac_parts to skip(ac_pos, 1)
            if length(ac_parts) is 0 then
                give back {ok: no, state: ac_state, output: "", message: "remove needs a task id.", persist: no}
            end
            set ac_removed to remove_task(ac_state, int_or(ac_parts[0], 0), flag_on(ac_arguments, "--force"), ac_now)
            if ac_removed.ok is no then
                give back {ok: no, state: ac_state, output: "", message: ac_removed.message, persist: no}
            end
            give back {ok: yes, state: ac_removed.state, output: "Removed task " + to_text(ac_removed.removed.id) + ".", message: "", persist: yes}
        end
        if ac_command is "clean" then
            set ac_cleaned to clean_tasks(ac_state, flag_on(ac_arguments, "--force"), ac_now)
            give back {ok: yes, state: ac_cleaned.state, output: "Removed " + to_text(length(ac_cleaned.removed)) + " finished tasks.", message: "", persist: yes}
        end
        if ac_command is "groups" then
            set ac_groups to group_summaries(ac_state)
            if ac_json then
                give back {ok: yes, state: ac_state, output: json.stringify(ac_groups), message: "", persist: no}
            end
            set ac_lines to []
            for each ac_group_row in ac_groups
                set ac_lines to push(ac_lines, format_group_line(ac_group_row))
            end
            give back {ok: yes, state: ac_state, output: join(ac_lines, "\n"), message: "", persist: no}
        end
        if ac_command is "group" then
            set ac_sub to ""
            if length(ac_arguments) > 1 then
                set ac_sub to ac_arguments[1]
            end
            if ac_sub is "list" or ac_sub is "" then
                set ac_groups to group_summaries(ac_state)
                if ac_json then
                    give back {ok: yes, state: ac_state, output: json.stringify(ac_groups), message: "", persist: no}
                end
                set ac_lines to []
                for each ac_group_row in ac_groups
                    set ac_lines to push(ac_lines, format_group_line(ac_group_row))
                end
                give back {ok: yes, state: ac_state, output: join(ac_lines, "\n"), message: "", persist: no}
            end
            set ac_pos to positional_args(ac_arguments, [], ["--json", "--force"])
            if ac_sub is "add" then
                if length(ac_pos) < 3 then
                    give back {ok: no, state: ac_state, output: "", message: "group add needs a name and optional parallel count.", persist: no}
                end
                set ac_parallel to PU_DEFAULT_PARALLEL
                if length(ac_pos) > 3 then
                    set ac_parallel to int_or(ac_pos[3], PU_DEFAULT_PARALLEL)
                end
                set ac_group_added to add_group(ac_state, ac_pos[2], ac_parallel, ac_now)
                if ac_group_added.ok is no then
                    give back {ok: no, state: ac_state, output: "", message: ac_group_added.message, persist: no}
                end
                give back {ok: yes, state: ac_group_added.state, output: "Added group " + ac_group_added.group.name + ".", message: "", persist: yes}
            end
            if ac_sub is "remove" or ac_sub is "rm" then
                if length(ac_pos) < 3 then
                    give back {ok: no, state: ac_state, output: "", message: "group remove needs a name.", persist: no}
                end
                set ac_group_removed to remove_group(ac_state, ac_pos[2], flag_on(ac_arguments, "--force"), ac_now)
                if ac_group_removed.ok is no then
                    give back {ok: no, state: ac_state, output: "", message: ac_group_removed.message, persist: no}
                end
                give back {ok: yes, state: ac_group_removed.state, output: "Removed group " + ac_pos[2] + ".", message: "", persist: yes}
            end
            if ac_sub is "parallel" then
                if length(ac_pos) < 4 then
                    give back {ok: no, state: ac_state, output: "", message: "group parallel needs a name and a count.", persist: no}
                end
                set ac_group_parallel to set_group_parallel(ac_state, ac_pos[2], int_or(ac_pos[3], 1), ac_now)
                if ac_group_parallel.ok is no then
                    give back {ok: no, state: ac_state, output: "", message: ac_group_parallel.message, persist: no}
                end
                give back {ok: yes, state: ac_group_parallel.state, output: "Group " + ac_pos[2] + " parallel=" + to_text(ac_group_parallel.group.parallel) + ".", message: "", persist: yes}
            end
            if ac_sub is "pause" then
                if length(ac_pos) < 3 then
                    give back {ok: no, state: ac_state, output: "", message: "group pause needs a name.", persist: no}
                end
                set ac_group_paused to pause_group(ac_state, ac_pos[2], ac_now)
                if ac_group_paused.ok is no then
                    give back {ok: no, state: ac_state, output: "", message: ac_group_paused.message, persist: no}
                end
                give back {ok: yes, state: ac_group_paused.state, output: "Paused group " + ac_pos[2] + ".", message: "", persist: yes}
            end
            if ac_sub is "resume" then
                if length(ac_pos) < 3 then
                    give back {ok: no, state: ac_state, output: "", message: "group resume needs a name.", persist: no}
                end
                set ac_group_resumed to resume_group(ac_state, ac_pos[2], ac_now)
                if ac_group_resumed.ok is no then
                    give back {ok: no, state: ac_state, output: "", message: ac_group_resumed.message, persist: no}
                end
                give back {ok: yes, state: ac_group_resumed.state, output: "Resumed group " + ac_pos[2] + ".", message: "", persist: yes}
            end
            give back {ok: no, state: ac_state, output: "", message: "Unknown group subcommand: " + ac_sub, persist: no}
        end
        if ac_command is "stats" then
            set ac_summary to stats_summary(ac_state)
            if ac_json then
                give back {ok: yes, state: ac_state, output: json.stringify(ac_summary), message: "", persist: no}
            end
            give back {ok: yes, state: ac_state, output: json.stringify(ac_summary), message: "", persist: no}
        end
        if ac_command is "save" then
            set ac_pos to positional_args(ac_arguments, [], ["--json"])
            set ac_parts to skip(ac_pos, 1)
            if length(ac_parts) is 0 then
                give back {ok: no, state: ac_state, output: "", message: "save needs a file path.", persist: no}
            end
            set ac_saved to save_state(ac_state, ac_parts[0])
            if ac_saved.ok is no then
                give back {ok: no, state: ac_state, output: "", message: ac_saved.message, persist: no}
            end
            give back {ok: yes, state: ac_state, output: "Saved " + to_text(ac_saved.bytes) + " bytes to " + sanitize_display(ac_saved.path) + ".", message: "", persist: no}
        end
        give back {ok: no, state: ac_state, output: "", message: "Unknown command '" + sanitize_display(to_text(ac_command)) + "'. Try help.", persist: no}
    end
    to strip_option(so_args, so_name)
        set so_out to []
        set so_value to nothing
        set so_i to 0
        while so_i < length(so_args)
            set so_arg to so_args[so_i]
            if so_arg is "--" then
                set so_out to push(so_out, so_arg)
                set so_i to so_i + 1
                while so_i < length(so_args)
                    set so_out to push(so_out, so_args[so_i])
                    set so_i to so_i + 1
                end
            else if so_arg is so_name then
                if so_i + 1 < length(so_args) then
                    set so_value to so_args[so_i + 1]
                    set so_i to so_i + 2
                else
                    set so_i to so_i + 1
                end
            else if starts_with(so_arg, so_name + "=") then
                set so_value to text.slice(so_arg, length(so_name) + 1, length(so_arg) - length(so_name) - 1)
                set so_i to so_i + 1
            else
                set so_out to push(so_out, so_arg)
                set so_i to so_i + 1
            end
        end
        give back {args: so_out, value: so_value}
    end
    to run_command(rc_path, rc_arguments, rc_now)
        if not is_list(rc_arguments) then
            give back {ok: no, state: rc_path, output: "", message: "Arguments must be a list.", persist: no}
        end
        set rc_strip to strip_option(rc_arguments, "--now")
        if rc_strip.value is not nothing then
            set rc_now to int_or(rc_strip.value, rc_now)
        end
        set rc_arguments to rc_strip.args
        set rc_seed to empty_state(0)
        if is_record(rc_path) then
            set rc_seed to rc_path
        end
        if length(rc_arguments) is 0 then
            give back apply_command(rc_seed, rc_arguments, rc_now)
        end
        set rc_command to rc_arguments[0]
        if rc_command is "help" or rc_command is "--help" or rc_command is "-h" or rc_command is "version" or rc_command is "--version" or rc_command is "-v" then
            give back apply_command(rc_seed, rc_arguments, rc_now)
        end
        if is_record(rc_path) then
            give back apply_command(rc_path, rc_arguments, rc_now)
        end
        set rc_opened to open_daemon({path: rc_path, now: rc_now})
        if rc_opened.ok is no then
            give back {ok: no, state: nothing, output: "", message: rc_opened.message, persist: no}
        end
        set rc_result to apply_command(rc_opened.state, rc_arguments, rc_now)
        if rc_result.ok is no then
            give back rc_result
        end
        if rc_result.persist is yes then
            set rc_saved to save_state(rc_result.state, rc_path)
            if rc_saved.ok is no then
                give back {ok: no, state: rc_result.state, output: "", message: rc_saved.message, persist: no}
            end
        end
        give back rc_result
    end
    to current_unix(cu_marker)
        set cu_now to nothing
        try
            set cu_now to time.unix(time.now())
        catch error
            set cu_now to 0
        end
        if not is_number(cu_now) then
            give back 0
        end
        give back floor(cu_now)
    end
    to main(mn_arguments)
        set mn_stripped to strip_option(mn_arguments, "--state")
        set mn_path to PU_DEFAULT_PATH
        if mn_stripped.value is not nothing then
            set mn_path to mn_stripped.value
        end
        set mn_stripped_short to strip_option(mn_stripped.args, "-s")
        if mn_stripped_short.value is not nothing then
            set mn_path to mn_stripped_short.value
        end
        set mn_now to int_or(option_value(mn_stripped_short.args, "--now", current_unix(0)), current_unix(0))
        set mn_result to run_command(mn_path, mn_stripped_short.args, mn_now)
        if mn_result.ok is yes then
            if mn_result.output is not "" then
                say mn_result.output
            end
        else
            console.error("Error: " + sanitize_output(mn_result.message))
        end
        give back mn_result
    end
    export all
end
if length(sys.argv()) > 0 then
    AppPueue.main(sys.argv())
end
