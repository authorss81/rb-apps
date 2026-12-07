import ApiFormat
constant STATE_VERSION to 1
constant BACKUP_SUFFIX to ".bak"
constant LOCK_SUFFIX to ".lock"
constant DEFAULT_HISTORY_LIMIT to 200
constant MAX_HISTORY_LIMIT to 5000
constant MAX_HISTORY_FILE_LINES to 10000
constant MAX_HISTORY_LINE_BYTES to 65536
constant MAX_STATE_FILE_BYTES to 8388608
to as_text(at_value)
    if at_value is nothing then
        give back ""
    end
    give back to_text(at_value)
end
to as_blank(ab_value)
    if is_text(ab_value) is no then
        give back yes
    end
    give back trim(ab_value) is ""
end
to as_record_get(arg_record, arg_name, arg_fallback)
    if is_record(arg_record) is no then
        give back arg_fallback
    end
    for each arg_key in keys(arg_record)
        if arg_key is arg_name then
            set arg_found to collections.field(arg_record, arg_key)
            if arg_found is not nothing then
                give back arg_found
            end
            give back arg_fallback
        end
    end
    give back arg_fallback
end
to as_number_or(ano_value, ano_fallback)
    if is_number(ano_value) then
        give back ano_value
    end
    if is_text(ano_value) is no then
        give back ano_fallback
    end
    set ano_cleaned to trim(ano_value)
    if regex.is_match(ano_cleaned, "^[+-]?[0-9]+(\\.[0-9]+)?$") is no then
        give back ano_fallback
    end
    set ano_parsed to nothing
    try
        set ano_parsed to to_number(ano_cleaned)
    catch ano_error
        set ano_parsed to nothing
    end
    if ano_parsed is nothing then
        give back ano_fallback
    end
    give back ano_parsed
end
to as_nonnegative(an_value)
    if an_value < 0 then
        give back 0
    end
    give back an_value
end
to as_clamp(ac_value, ac_low, ac_high)
    if ac_value < ac_low then
        give back ac_low
    end
    if ac_value > ac_high then
        give back ac_high
    end
    give back ac_value
end
to normalize_path(np_path)
    if is_text(np_path) is no then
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
    if is_text(pa_left) is no or is_text(pa_right) is no then
        give back no
    end
    set pa_left_text to trim(pa_left)
    set pa_right_text to trim(pa_right)
    if pa_left_text is pa_right_text then
        give back yes
    end
    give back normalize_path(pa_left_text) is normalize_path(pa_right_text)
end
to as_map_new()
    give back collections.defaultdict(nothing)
end
to as_map_put(amp_map, amp_key, amp_value)
    give back collections.put(amp_map, amp_key, amp_value)
end
to as_map_get(amg_map, amg_key, amg_fallback)
    set amg_found to collections.get(amg_map, amg_key)
    if amg_found is nothing then
        give back amg_fallback
    end
    if amg_found.value is nothing then
        give back amg_fallback
    end
    give back amg_found.value
end
to as_remove_quiet(arq_path)
    if is_text(arq_path) is no then
        give back nothing
    end
    if trim(arq_path) is "" then
        give back nothing
    end
    if files.exists(arq_path) is no then
        give back nothing
    end
    try
        files.delete(arq_path)
    catch arq_error
        give back nothing
    end
    give back nothing
end
to atomic_write(aw_path, aw_content, aw_label)
    if is_text(aw_path) is no then
        give back {ok: no, path: "", backup: "", error: "no " + as_text(aw_label) + " path given"}
    end
    if trim(aw_path) is "" then
        give back {ok: no, path: "", backup: "", error: "no " + as_text(aw_label) + " path given"}
    end
    set aw_text to as_text(aw_content)
    set aw_temporary to aw_path + ".tmp"
    set aw_backup to aw_path + BACKUP_SUFFIX
    set aw_backup_temporary to aw_backup + ".tmp"
    try
        if files.exists(aw_path) is yes then
            set aw_current to files.read(aw_path)
            files.write(aw_backup_temporary, aw_current)
            files.rename(aw_backup_temporary, aw_backup)
        end
        files.write(aw_temporary, aw_text)
        files.rename(aw_temporary, aw_path)
    catch error of Error aw_problem
        as_remove_quiet(aw_temporary)
        as_remove_quiet(aw_backup_temporary)
        give back {ok: no, path: aw_path, backup: "", error: "cannot write " + as_text(aw_label) + " " + aw_path + ": " + as_text(aw_problem.message)}
    end
    give back {ok: yes, path: aw_path, backup: aw_backup, error: nothing}
end
to read_text_file(rtf_path)
    if is_text(rtf_path) is no then
        give back {ok: no, text: "", error: "no file path given"}
    end
    if trim(rtf_path) is "" then
        give back {ok: no, text: "", error: "no file path given"}
    end
    if files.exists(rtf_path) is no then
        give back {ok: no, text: "", error: "file not found: " + rtf_path}
    end
    try
        set rtf_text to files.read(rtf_path)
        if length(bytes.from_text(rtf_text)) > MAX_STATE_FILE_BYTES then
            give back {ok: no, text: "", error: "file is too large: " + rtf_path}
        end
        give back {ok: yes, text: rtf_text, error: nothing}
    catch error of Error rtf_problem
        give back {ok: no, text: "", error: "cannot read " + rtf_path + ": " + as_text(rtf_problem.message)}
    end
end
to strip_bom(sb_text)
    if is_text(sb_text) is no then
        give back ""
    end
    if length(sb_text) >= 1 then
        if text.slice(sb_text, 0, 1) is "\uFEFF" then
            give back text.slice(sb_text, 1, length(sb_text) - 1)
        end
    end
    give back sb_text
end
to write_report(wr_path, wr_report, wr_format)
    set wr_wanted to lowercase(trim(as_text(wr_format)))
    set wr_content to json.stringify(wr_report)
    if wr_wanted is "text" then
        set wr_content to ApiFormat.format_report(wr_report)
        if wr_report.comparison is not nothing then
            set wr_content to wr_content + "\n\n" + ApiFormat.format_comparison(wr_report.comparison)
        end
    end
    if wr_wanted is "tap" then
        set wr_content to ApiFormat.format_tap(wr_report)
    end
    if wr_wanted is "junit" then
        set wr_content to ApiFormat.format_junit(wr_report)
    end
    if length(wr_content) > 0 then
        if ends_with(wr_content, "\n") is no then
            set wr_content to wr_content + "\n"
        end
    end
    give back atomic_write(wr_path, wr_content, "report")
end
to save_baseline(svb_path, svb_report)
    set svb_content to json.stringify(svb_report) + "\n"
    give back atomic_write(svb_path, svb_content, "baseline")
end
to load_report(lr_path)
    set lr_loaded to read_text_file(lr_path)
    if lr_loaded.ok is no then
        give back {ok: no, report: nothing, error: lr_loaded.error}
    end
    set lr_parsed to nothing
    try
        set lr_parsed to json.parse(strip_bom(lr_loaded.text))
    catch error of Error lr_problem
        give back {ok: no, report: nothing, error: "cannot parse report JSON: " + as_text(lr_problem.message)}
    end
    if is_record(lr_parsed) is no then
        give back {ok: no, report: nothing, error: "report is not a JSON object"}
    end
    give back {ok: yes, report: lr_parsed, error: nothing}
end
to quarantine(qt_path)
    if is_text(qt_path) is no then
        give back ""
    end
    if trim(qt_path) is "" then
        give back ""
    end
    if files.exists(qt_path) is no then
        give back ""
    end
    set qt_backup to qt_path + ".corrupt." + to_text(time.now().seconds)
    try
        files.rename(qt_path, qt_backup)
    catch qt_error
        give back ""
    end
    give back qt_backup
end
to recover_report(rr_path)
    if is_text(rr_path) is no then
        give back {ok: no, report: nothing, backup: "", backup_used: no, recovered: no, fresh: no, error: "no report path given"}
    end
    if trim(rr_path) is "" then
        give back {ok: no, report: nothing, backup: "", backup_used: no, recovered: no, fresh: no, error: "no report path given"}
    end
    set rr_backup_path to rr_path + BACKUP_SUFFIX
    if files.exists(rr_path) is no then
        if files.exists(rr_backup_path) is yes then
            set rr_backup_loaded to load_report(rr_backup_path)
            if rr_backup_loaded.ok is yes then
                give back {ok: yes, report: rr_backup_loaded.report, backup: "", backup_used: yes, recovered: no, fresh: no, error: "report missing; used backup"}
            end
        end
        give back {ok: no, report: nothing, backup: "", backup_used: no, recovered: no, fresh: yes, error: "report not found: " + rr_path}
    end
    set rr_loaded to load_report(rr_path)
    if rr_loaded.ok is yes then
        give back {ok: yes, report: rr_loaded.report, backup: "", backup_used: no, recovered: no, fresh: no, error: nothing}
    end
    set rr_quarantined to quarantine(rr_path)
    set rr_backup_loaded to load_report(rr_backup_path)
    if rr_backup_loaded.ok is yes then
        give back {ok: yes, report: rr_backup_loaded.report, backup: rr_quarantined, backup_used: yes, recovered: yes, fresh: no, error: rr_loaded.error}
    end
    give back {ok: no, report: nothing, backup: rr_quarantined, backup_used: no, recovered: yes, fresh: yes, error: rr_loaded.error}
end
to request_identity(ri_entry, ri_index)
    set ri_request to as_record_get(ri_entry, "request", {})
    set ri_id to as_text(as_record_get(ri_entry, "id", ""))
    if ri_id is "" then
        set ri_id to as_text(as_record_get(ri_request, "id", ""))
    end
    if ri_id is not "" then
        give back "id:" + ri_id
    end
    set ri_name to as_text(as_record_get(ri_entry, "name", ""))
    if ri_name is "" then
        set ri_name to as_text(as_record_get(ri_request, "name", ""))
    end
    set ri_method to as_text(as_record_get(ri_request, "method", ""))
    set ri_url to as_text(as_record_get(ri_request, "url", ""))
    if ri_name is "" and ri_method is "" and ri_url is "" then
        give back "request " + to_text(ri_index + 1)
    end
    if ri_name is "" then
        set ri_name to ri_method + " " + ri_url
    end
    give back ri_name + "|" + ri_method + "|" + ri_url
end
to request_statuses(rqs_report)
    set rqs_statuses to []
    if is_record(rqs_report) is no then
        give back rqs_statuses
    end
    set rqs_raw to as_record_get(rqs_report, "requests", [])
    if is_list(rqs_raw) is no then
        give back rqs_statuses
    end
    set rqs_occurrences to as_map_new()
    set rqs_index to 0
    for each rqs_entry in rqs_raw
        set rqs_name to as_text(as_record_get(rqs_entry, "name", ""))
        if rqs_name is "" then
            set rqs_name to "request " + to_text(rqs_index + 1)
        end
        set rqs_identity to request_identity(rqs_entry, rqs_index)
        set rqs_occurrence to as_map_get(rqs_occurrences, rqs_identity, 0) + 1
        set rqs_occurrences to as_map_put(rqs_occurrences, rqs_identity, rqs_occurrence)
        set rqs_key to rqs_identity + "#" + to_text(rqs_occurrence)
        set rqs_ok to as_record_get(rqs_entry, "ok", no)
        set rqs_passed to as_record_get(rqs_entry, "passed", 0)
        set rqs_failed to as_record_get(rqs_entry, "failed", 0)
        set rqs_attempts to as_record_get(rqs_entry, "attempts", 1)
        set rqs_skipped to as_record_get(rqs_entry, "skipped", no)
        append("rqs_statuses", {key: rqs_key, name: rqs_name, ok: rqs_ok, passed: rqs_passed, failed: rqs_failed, attempts: rqs_attempts, skipped: rqs_skipped})
        set rqs_index to rqs_index + 1
    end
    give back rqs_statuses
end
to history_entry(hie_report, hie_epoch)
    set hie_statuses to request_statuses(hie_report)
    set hie_records to []
    for each hie_status in hie_statuses
        append("hie_records", {key: hie_status.key, name: hie_status.name, ok: hie_status.ok, passed: hie_status.passed, failed: hie_status.failed, attempts: hie_status.attempts, skipped: hie_status.skipped})
    end
    give back {version: STATE_VERSION, epoch: hie_epoch, name: as_record_get(hie_report, "name", "api_tester"), ok: as_record_get(hie_report, "ok", no), total_requests: as_record_get(hie_report, "total_requests", 0), passed_requests: as_record_get(hie_report, "passed_requests", 0), failed_requests: as_record_get(hie_report, "failed_requests", 0), total_assertions: as_record_get(hie_report, "total_assertions", 0), passed_assertions: as_record_get(hie_report, "passed_assertions", 0), failed_assertions: as_record_get(hie_report, "failed_assertions", 0), requests: hie_records}
end
to encode_history_line(ehl_entry)
    set ehl_body to json.stringify(ehl_entry)
    give back hash_sha256(ehl_body) + " " + ehl_body
end
to history_text_stats(hts_text)
    set hts_count to 0
    for each hts_line in text.split(strip_bom(hts_text), "\n")
        if trim(hts_line) is not "" then
            if length(bytes.from_text(hts_line)) > MAX_HISTORY_LINE_BYTES then
                give back {ok: no, count: 0, error: "history line exceeds " + to_text(MAX_HISTORY_LINE_BYTES) + " bytes"}
            end
            set hts_count to hts_count + 1
        end
    end
    if hts_count > MAX_HISTORY_FILE_LINES then
        give back {ok: no, count: hts_count, error: "history has too many entries: " + to_text(hts_count)}
    end
    give back {ok: yes, count: hts_count, error: nothing}
end
to parse_history_text(pht_text)
    set pht_entries to []
    set pht_invalid to 0
    set pht_normalized to strip_bom(pht_text)
    for each pht_line in text.split(pht_normalized, "\n")
        if trim(pht_line) is not "" then
            if length(bytes.from_text(pht_line)) > MAX_HISTORY_LINE_BYTES then
                set pht_invalid to pht_invalid + 1
            else
                set pht_separator to text.index_of(pht_line, " ")
                if pht_separator is nothing then
                    set pht_invalid to pht_invalid + 1
                else if pht_separator < 1 then
                    set pht_invalid to pht_invalid + 1
                else
                    set pht_checksum to text.slice(pht_line, 0, pht_separator)
                    set pht_body to text.slice(pht_line, pht_separator + 1, length(pht_line) - pht_separator - 1)
                    if hash_sha256(pht_body) is not pht_checksum then
                        set pht_invalid to pht_invalid + 1
                    else
                        set pht_parsed to nothing
                        try
                            set pht_parsed to json.parse(pht_body)
                        catch pht_error
                            set pht_parsed to nothing
                        end
                        if is_record(pht_parsed) then
                            append("pht_entries", pht_parsed)
                        else
                            set pht_invalid to pht_invalid + 1
                        end
                    end
                end
            end
        end
    end
    give back {entries: pht_entries, invalid: pht_invalid, valid: length(pht_entries)}
end
to load_history(lh_path)
    if is_text(lh_path) is no then
        give back {ok: no, entries: [], valid: 0, invalid: 0, recovered: no, fresh: no, error: "no history path given"}
    end
    if trim(lh_path) is "" then
        give back {ok: no, entries: [], valid: 0, invalid: 0, recovered: no, fresh: no, error: "no history path given"}
    end
    if files.exists(lh_path) is no then
        give back {ok: yes, entries: [], valid: 0, invalid: 0, recovered: no, fresh: yes, error: nothing}
    end
    set lh_loaded to read_text_file(lh_path)
    if lh_loaded.ok is no then
        give back {ok: no, entries: [], valid: 0, invalid: 0, recovered: no, fresh: no, error: lh_loaded.error}
    end
    set lh_stats to history_text_stats(lh_loaded.text)
    if lh_stats.ok is no then
        give back {ok: no, entries: [], valid: 0, invalid: 0, recovered: no, fresh: no, error: lh_stats.error}
    end
    set lh_parsed to parse_history_text(lh_loaded.text)
    set lh_recovered to no
    if lh_parsed.invalid > 0 then
        set lh_recovered to yes
    end
    give back {ok: yes, entries: lh_parsed.entries, valid: lh_parsed.valid, invalid: lh_parsed.invalid, recovered: lh_recovered, fresh: no, error: nothing}
end
to history_content(hc_entries)
    set hc_lines to []
    for each hc_entry in hc_entries
        append("hc_lines", encode_history_line(hc_entry))
    end
    if length(hc_lines) is 0 then
        give back ""
    end
    give back join(hc_lines, "\n") + "\n"
end
to as_not_empty(anf_value)
    give back anf_value is not ""
end
to current_pid()
    try
        set cp_stat to files.read("/proc/self/stat")
        set cp_words to filter(text.split(cp_stat, " "), as_not_empty)
        if length(cp_words) > 0 then
            set cp_pid to as_number_or(cp_words[0], 0)
            if cp_pid > 0 then
                give back cp_pid
            end
        end
    catch cp_error
        give back 0
    end
    give back 0
end
to pid_alive(pa_pid)
    set pa_number to as_number_or(pa_pid, 0)
    if pa_number <= 0 then
        give back no
    end
    give back files.exists("/proc/" + to_text(pa_number))
end
to read_lock(rl_path)
    set rl_loaded to read_text_file(rl_path)
    if rl_loaded.ok is no then
        give back {ok: no, owner: nothing, error: rl_loaded.error}
    end
    set rl_parsed to nothing
    try
        set rl_parsed to json.parse(trim(rl_loaded.text))
    catch rl_error
        give back {ok: no, owner: nothing, error: "lock is not valid JSON"}
    end
    if is_record(rl_parsed) is no then
        give back {ok: no, owner: nothing, error: "lock payload is not an object"}
    end
    give back {ok: yes, owner: rl_parsed, error: nothing}
end
to acquire_lock(al_path, al_pid)
    if is_text(al_path) is no then
        give back {ok: no, acquired: no, stale: no, owner: nothing, error: "no lock path given"}
    end
    if trim(al_path) is "" then
        give back {ok: no, acquired: no, stale: no, owner: nothing, error: "no lock path given"}
    end
    set al_stale to no
    if files.exists(al_path) is yes then
        set al_current to read_lock(al_path)
        if al_current.ok is yes then
            set al_owner_pid to as_number_or(as_record_get(al_current.owner, "pid", 0), 0)
            if al_owner_pid > 0 and al_owner_pid is not al_pid then
                if pid_alive(al_owner_pid) is yes then
                    give back {ok: no, acquired: no, stale: no, owner: al_current.owner, error: "another api_tester run owns the lock (pid " + to_text(al_owner_pid) + ")"}
                end
            end
            if al_owner_pid is not al_pid then
                set al_stale to yes
            end
        else
            set al_stale to yes
        end
    end
    set al_payload to {pid: al_pid, started_at: time.format(time.now().seconds, "%Y-%m-%d %H:%M:%S"), app: "api_tester", version: "0.2.0"}
    set al_written to atomic_write(al_path, json.stringify(al_payload) + "\n", "lock")
    if al_written.ok is no then
        give back {ok: no, acquired: no, stale: al_stale, owner: al_payload, error: al_written.error}
    end
    give back {ok: yes, acquired: yes, stale: al_stale, owner: al_payload, error: nothing}
end
to release_lock(rel_path, rel_pid)
    if is_text(rel_path) is no then
        give back {ok: no, error: "no lock path given"}
    end
    if trim(rel_path) is "" then
        give back {ok: no, error: "no lock path given"}
    end
    if files.exists(rel_path) is no then
        give back {ok: yes, error: nothing}
    end
    set rel_current to read_lock(rel_path)
    if rel_current.ok is yes then
        set rel_owner_pid to as_number_or(as_record_get(rel_current.owner, "pid", 0), 0)
        if rel_owner_pid > 0 and rel_owner_pid is not rel_pid then
            give back {ok: no, error: "lock is owned by pid " + to_text(rel_owner_pid)}
        end
    end
    try
        files.delete(rel_path)
    catch error of Error rel_problem
        give back {ok: no, error: "cannot remove lock: " + as_text(rel_problem.message)}
    end
    give back {ok: yes, error: nothing}
end
to default_lock_path(dlp_path)
    if is_text(dlp_path) is no then
        give back ""
    end
    if trim(dlp_path) is "" then
        give back ""
    end
    give back dlp_path + LOCK_SUFFIX
end
to append_history(ah_path, ah_entry, ah_limit)
    if is_text(ah_path) is no then
        give back {ok: no, appended: no, count: 0, pruned: 0, recovered: no, error: "no history path given"}
    end
    if trim(ah_path) is "" then
        give back {ok: no, appended: no, count: 0, pruned: 0, recovered: no, error: "no history path given"}
    end
    if is_record(ah_entry) is no then
        give back {ok: no, appended: no, count: 0, pruned: 0, recovered: no, error: "history entry must be an object"}
    end
    set ah_wanted_limit to as_number_or(ah_limit, DEFAULT_HISTORY_LIMIT)
    set ah_wanted_limit to as_clamp(ah_wanted_limit, 0, MAX_HISTORY_LIMIT)
    set ah_pid to current_pid()
    set ah_lock_path to default_lock_path(ah_path)
    if paths_alias(ah_path, ah_lock_path) then
        give back {ok: no, appended: no, count: 0, pruned: 0, recovered: no, error: "history and lock paths must be different files"}
    end
    if files.exists(ah_path) then
        set ah_existing to read_text_file(ah_path)
        if ah_existing.ok is no then
            give back {ok: no, appended: no, count: 0, pruned: 0, recovered: no, error: ah_existing.error}
        end
        set ah_existing_stats to history_text_stats(ah_existing.text)
        if ah_existing_stats.ok is no then
            give back {ok: no, appended: no, count: 0, pruned: 0, recovered: no, error: ah_existing_stats.error}
        end
        if ah_existing_stats.count >= MAX_HISTORY_FILE_LINES then
            give back {ok: no, appended: no, count: 0, pruned: 0, recovered: no, error: "history is full: " + to_text(ah_existing_stats.count) + " entries"}
        end
    end
    set ah_acquired to acquire_lock(ah_lock_path, ah_pid)
    if ah_acquired.ok is no then
        give back {ok: no, appended: no, count: 0, pruned: 0, recovered: no, error: ah_acquired.error}
    end
    set ah_appended to no
    set ah_pruned to 0
    set ah_recovered to no
    set ah_line to encode_history_line(ah_entry)
    try
        files.append(ah_path, ah_line + "\n")
        set ah_appended to yes
    catch error of Error ah_problem
        release_lock(ah_lock_path, ah_pid)
        give back {ok: no, appended: no, count: 0, pruned: 0, recovered: no, error: "cannot append history: " + as_text(ah_problem.message)}
    end
    set ah_loaded to load_history(ah_path)
    if ah_loaded.ok is no then
        release_lock(ah_lock_path, ah_pid)
        give back {ok: no, appended: ah_appended, count: 0, pruned: 0, recovered: no, error: ah_loaded.error}
    end
    set ah_count to ah_loaded.valid
    if ah_loaded.recovered is yes then
        set ah_recovered to yes
    end
    if ah_wanted_limit > 0 and ah_loaded.valid > ah_wanted_limit then
        set ah_kept to []
        set ah_keep_index to ah_loaded.valid - ah_wanted_limit
        while ah_keep_index < ah_loaded.valid
            append("ah_kept", ah_loaded.entries[ah_keep_index])
            set ah_keep_index to ah_keep_index + 1
        end
        set ah_rewritten to atomic_write(ah_path, history_content(ah_kept), "history")
        if ah_rewritten.ok is no then
            release_lock(ah_lock_path, ah_pid)
            give back {ok: no, appended: ah_appended, count: ah_loaded.valid, pruned: 0, recovered: ah_recovered, error: ah_rewritten.error}
        end
        set ah_pruned to ah_loaded.valid - ah_wanted_limit
        set ah_count to ah_wanted_limit
        set ah_recovered to yes
    end
    release_lock(ah_lock_path, ah_pid)
    give back {ok: yes, appended: ah_appended, count: ah_count, pruned: ah_pruned, recovered: ah_recovered, error: nothing}
end
to flaky_names(fn_entries)
    set fn_seen to as_map_new()
    set fn_names to []
    for each fn_entry in fn_entries
        set fn_requests to as_record_get(fn_entry, "requests", [])
        if is_list(fn_requests) then
            for each fn_request in fn_requests
                set fn_name to as_text(as_record_get(fn_request, "name", ""))
                if fn_name is not "" then
                    set fn_current to as_map_get(fn_seen, fn_name, {passed: no, failed: no})
                    if as_record_get(fn_request, "ok", no) is yes then
                        set fn_current.passed to yes
                    else
                        set fn_current.failed to yes
                    end
                    set fn_seen to as_map_put(fn_seen, fn_name, fn_current)
                end
            end
        end
    end
    for each fn_pair in fn_seen.entries
        set fn_flags to fn_pair[1]
        if as_record_get(fn_flags, "passed", no) is yes and as_record_get(fn_flags, "failed", no) is yes then
            append("fn_names", fn_pair[0])
        end
    end
    give back fn_names
end
to history_summary(hs_entries)
    set hs_runs to 0
    set hs_passed to 0
    set hs_failed to 0
    set hs_latest to nothing
    set hs_latest_epoch to -1
    for each hs_entry in hs_entries
        set hs_runs to hs_runs + 1
        if as_record_get(hs_entry, "ok", no) is yes then
            set hs_passed to hs_passed + 1
        else
            set hs_failed to hs_failed + 1
        end
        set hs_epoch to as_number_or(as_record_get(hs_entry, "epoch", -1), -1)
        if hs_epoch > hs_latest_epoch then
            set hs_latest_epoch to hs_epoch
            set hs_latest to hs_entry
        end
    end
    set hs_rate to 0
    if hs_runs > 0 then
        set hs_rate to math.round(hs_passed * 1000 / hs_runs) / 10
    end
    give back {runs: hs_runs, passed_runs: hs_passed, failed_runs: hs_failed, pass_rate: hs_rate, latest: hs_latest, flaky: flaky_names(hs_entries)}
end
to compare_reports(cr_baseline, cr_current)
    if is_record(cr_baseline) is no then
        give back {ok: no, regressions: [], fixed: [], new: [], removed: [], unchanged: 0, regressed: no, changed: no, error: "baseline is not a report object"}
    end
    if is_record(cr_current) is no then
        give back {ok: no, regressions: [], fixed: [], new: [], removed: [], unchanged: 0, regressed: no, changed: no, error: "current report is not an object"}
    end
    set cr_base_statuses to request_statuses(cr_baseline)
    set cr_cur_statuses to request_statuses(cr_current)
    set cr_base_map to as_map_new()
    set cr_cur_map to as_map_new()
    for each cr_status in cr_base_statuses
        set cr_base_map to as_map_put(cr_base_map, cr_status.key, cr_status)
    end
    for each cr_status in cr_cur_statuses
        set cr_cur_map to as_map_put(cr_cur_map, cr_status.key, cr_status)
    end
    set cr_regressions to []
    set cr_fixed to []
    set cr_new to []
    set cr_removed to []
    set cr_unchanged to 0
    for each cr_status in cr_cur_statuses
        set cr_previous to as_map_get(cr_base_map, cr_status.key, nothing)
        if cr_previous is nothing then
            append("cr_new", cr_status)
        else if as_record_get(cr_previous, "ok", no) is yes and cr_status.ok is no then
            append("cr_regressions", cr_status)
        else if as_record_get(cr_previous, "ok", no) is no and cr_status.ok is yes then
            append("cr_fixed", cr_status)
        else
            set cr_unchanged to cr_unchanged + 1
        end
    end
    for each cr_status in cr_base_statuses
        if as_map_get(cr_cur_map, cr_status.key, nothing) is nothing then
            append("cr_removed", cr_status)
        end
    end
    set cr_regressed to no
    if length(cr_regressions) > 0 then
        set cr_regressed to yes
    end
    set cr_changed to no
    if length(cr_regressions) > 0 or length(cr_fixed) > 0 or length(cr_new) > 0 or length(cr_removed) > 0 then
        set cr_changed to yes
    end
    give back {ok: yes, regressions: cr_regressions, fixed: cr_fixed, new: cr_new, removed: cr_removed, unchanged: cr_unchanged, regressed: cr_regressed, changed: cr_changed, error: nothing}
end
export all
