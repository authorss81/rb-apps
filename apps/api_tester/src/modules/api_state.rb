import ApiFormat
constant STATE_VERSION to 1
constant BACKUP_SUFFIX to ".bak"
constant LOCK_SUFFIX to ".lock"
constant DEFAULT_HISTORY_LIMIT to 200
constant MAX_HISTORY_LIMIT to 5000
constant MAX_HISTORY_FILE_LINES to 10000
constant MAX_HISTORY_LINE_BYTES to 65536
constant MAX_STATE_FILE_BYTES to 8388608
constant MAX_HISTORY_READ_BYTES to 8650752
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
to as_list_slice(als_items, als_start, als_count)
    set als_out to []
    if is_list(als_items) is no then
        give back als_out
    end
    if is_number(als_start) is no or is_number(als_count) is no then
        give back als_out
    end
    set als_i to als_start
    set als_end to als_start + als_count
    while als_i < als_end and als_i < length(als_items)
        if als_i >= 0 then
            append("als_out", als_items[als_i])
        end
        set als_i to als_i + 1
    end
    give back als_out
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
    if is_number(an_value) is no then
        give back 0
    end
    if an_value < 0 then
        give back 0
    end
    give back an_value
end
to as_clamp(ac_value, ac_low, ac_high)
    if is_number(ac_value) is no then
        if is_number(ac_low) then
            give back ac_low
        end
        give back 0
    end
    if is_number(ac_low) then
        if ac_value < ac_low then
            give back ac_low
        end
    end
    if is_number(ac_high) then
        if ac_value > ac_high then
            give back ac_high
        end
    end
    give back ac_value
end
to current_pid()
    try
        set cp_stat to files.read("/proc/self/stat")
        for each cp_word in text.split(cp_stat, " ")
            if cp_word is not "" then
                set cp_pid to as_number_or(cp_word, 0)
                if cp_pid > 0 then
                    give back cp_pid
                end
            end
        end
    catch cp_error
        give back 0
    end
    give back 0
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
to unique_sidecar(us_base, us_content)
    set us_digest to hash_sha256(us_base + "\n" + us_content + "\n" + to_text(time.now().seconds) + "\n" + to_text(current_pid()))
    set us_token to text.slice(us_digest, 0, 16)
    set us_attempt to 0
    while us_attempt < 64
        set us_suffix to us_token
        if us_attempt > 0 then
            set us_suffix to us_token + "." + to_text(us_attempt)
        end
        set us_candidate to us_base + "." + us_suffix
        if files.exists(us_candidate) is no then
            give back us_candidate
        end
        set us_attempt to us_attempt + 1
    end
    give back ""
end
to atomic_write(aw_path, aw_content, aw_label)
    if is_text(aw_path) is no then
        give back {ok: no, path: "", backup: "", error: "no " + as_text(aw_label) + " path given"}
    end
    if trim(aw_path) is "" then
        give back {ok: no, path: "", backup: "", error: "no " + as_text(aw_label) + " path given"}
    end
    set aw_text to as_text(aw_content)
    set aw_temporary to unique_sidecar(aw_path + ".tmp", aw_text)
    if aw_temporary is "" then
        give back {ok: no, path: aw_path, backup: "", error: "cannot choose a unique temporary path for " + as_text(aw_label) + " " + aw_path}
    end
    set aw_backup to aw_path + BACKUP_SUFFIX
    set aw_backup_temporary to ""
    try
        if files.exists(aw_path) is yes then
            set aw_current to files.read(aw_path)
            set aw_backup_temporary to unique_sidecar(aw_backup + ".tmp", aw_current)
            if aw_backup_temporary is "" then
                give back {ok: no, path: aw_path, backup: "", error: "cannot choose a unique backup temporary path for " + as_text(aw_label) + " " + aw_backup}
            end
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
to read_text_file_limited(rtl_path, rtl_limit)
    if is_text(rtl_path) is no then
        give back {ok: no, text: "", error: "no file path given"}
    end
    if trim(rtl_path) is "" then
        give back {ok: no, text: "", error: "no file path given"}
    end
    if files.exists(rtl_path) is no then
        give back {ok: no, text: "", error: "file not found: " + rtl_path}
    end
    set rtl_wanted_limit to MAX_STATE_FILE_BYTES
    if is_number(rtl_limit) then
        set rtl_wanted_limit to math.floor(rtl_limit)
    end
    try
        set rtl_text to files.read(rtl_path)
        if length(bytes.from_text(rtl_text)) > rtl_wanted_limit then
            give back {ok: no, text: "", error: "file is too large: " + rtl_path}
        end
        give back {ok: yes, text: rtl_text, error: nothing}
    catch error of Error rtl_problem
        give back {ok: no, text: "", error: "cannot read " + rtl_path + ": " + as_text(rtl_problem.message)}
    end
end
to read_text_file(rtf_path)
    give back read_text_file_limited(rtf_path, MAX_STATE_FILE_BYTES)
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
    import ApiFormat
    set wr_wanted to lowercase(trim(as_text(wr_format)))
    set wr_content to json.stringify(wr_report)
    if wr_wanted is "text" then
        set wr_content to ApiFormat.format_report(wr_report)
        set wr_comparison to nothing
        if is_record(wr_report) then
            set wr_comparison to as_record_get(wr_report, "comparison", nothing)
        end
        if wr_comparison is not nothing then
            set wr_content to wr_content + "\n\n" + ApiFormat.format_comparison(wr_comparison)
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
    set wr_bytes to length(bytes.from_text(wr_content))
    if wr_bytes > MAX_STATE_FILE_BYTES then
        give back {ok: no, path: wr_path, backup: "", error: "report is too large: " + to_text(wr_bytes) + " bytes (max " + to_text(MAX_STATE_FILE_BYTES) + "); reduce response body sizes"}
    end
    give back atomic_write(wr_path, wr_content, "report")
end
to save_baseline(svb_path, svb_report)
    set svb_content to json.stringify(svb_report) + "\n"
    set svb_bytes to length(bytes.from_text(svb_content))
    if svb_bytes > MAX_STATE_FILE_BYTES then
        give back {ok: no, path: svb_path, backup: "", error: "baseline is too large: " + to_text(svb_bytes) + " bytes (max " + to_text(MAX_STATE_FILE_BYTES) + "); reduce response body sizes"}
    end
    give back atomic_write(svb_path, svb_content, "baseline")
end
to validate_report_structure(vr_report)
    if is_record(vr_report) is no then
        give back {ok: no, error: "report is not a JSON object"}
    end
    if is_text(as_record_get(vr_report, "name", "")) is no then
        give back {ok: no, error: "report name must be text"}
    end
    set vr_ok to as_record_get(vr_report, "ok", yes)
    if vr_ok is not yes and vr_ok is not no then
        give back {ok: no, error: "report ok must be a boolean"}
    end
    set vr_requests to as_record_get(vr_report, "requests", [])
    if is_list(vr_requests) is no then
        give back {ok: no, error: "report requests must be a list"}
    end
    set vr_index to 0
    for each vr_entry in vr_requests
        if is_record(vr_entry) is no then
            give back {ok: no, error: "report request " + to_text(vr_index + 1) + " must be an object"}
        end
        set vr_index to vr_index + 1
    end
    give back {ok: yes, error: nothing}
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
    set lr_valid to validate_report_structure(lr_parsed)
    if lr_valid.ok is no then
        give back {ok: no, report: nothing, error: "report has an invalid structure: " + lr_valid.error}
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
    set qt_backup to unique_sidecar(qt_path + ".corrupt", to_text(time.now().seconds))
    if qt_backup is "" then
        give back ""
    end
    try
        files.rename(qt_path, qt_backup)
    catch qt_error
        give back ""
    end
    give back qt_backup
end
to restore_report(rsr_path, rsr_report, rsr_label)
    set rsr_content to json.stringify(rsr_report) + "\n"
    give back atomic_write(rsr_path, rsr_content, rsr_label)
end
to recover_report(rr_path)
    if is_text(rr_path) is no then
        give back {ok: no, report: nothing, backup: "", backup_used: no, recovered: no, restored: no, fresh: no, error: "no report path given"}
    end
    if trim(rr_path) is "" then
        give back {ok: no, report: nothing, backup: "", backup_used: no, recovered: no, restored: no, fresh: no, error: "no report path given"}
    end
    set rr_backup_path to rr_path + BACKUP_SUFFIX
    if files.exists(rr_path) is no then
        if files.exists(rr_backup_path) is yes then
            set rr_backup_loaded to load_report(rr_backup_path)
            if rr_backup_loaded.ok is yes then
                set rr_restored to no
                set rr_restore to restore_report(rr_path, rr_backup_loaded.report, "report")
                if rr_restore.ok is yes then
                    set rr_restored to yes
                    give back {ok: yes, report: rr_backup_loaded.report, backup: "", backup_used: yes, recovered: no, restored: yes, fresh: no, error: "report missing; used backup"}
                end
                give back {ok: no, report: rr_backup_loaded.report, backup: "", backup_used: yes, recovered: no, restored: no, fresh: no, error: "report missing; used backup but could not restore primary: " + as_text(rr_restore.error)}
            end
        end
        give back {ok: no, report: nothing, backup: "", backup_used: no, recovered: no, restored: no, fresh: yes, error: "report not found: " + rr_path}
    end
    set rr_loaded to load_report(rr_path)
    if rr_loaded.ok is yes then
        give back {ok: yes, report: rr_loaded.report, backup: "", backup_used: no, recovered: no, restored: no, fresh: no, error: nothing}
    end
    set rr_quarantined to quarantine(rr_path)
    set rr_backup_loaded to load_report(rr_backup_path)
    if rr_backup_loaded.ok is yes then
        set rr_restored to no
        set rr_restore to restore_report(rr_path, rr_backup_loaded.report, "report")
        if rr_restore.ok is yes then
            set rr_restored to yes
            give back {ok: yes, report: rr_backup_loaded.report, backup: rr_quarantined, backup_used: yes, recovered: yes, restored: yes, fresh: no, error: rr_loaded.error}
        end
        give back {ok: no, report: rr_backup_loaded.report, backup: rr_quarantined, backup_used: yes, recovered: yes, restored: no, fresh: no, error: as_text(rr_loaded.error) + "; could not restore primary: " + as_text(rr_restore.error)}
    end
    give back {ok: no, report: nothing, backup: rr_quarantined, backup_used: no, recovered: yes, restored: no, fresh: yes, error: rr_loaded.error}
end
to redact_query_value(rqv_part)
    if rqv_part is "" then
        give back ""
    end
    set rqv_equal to text.index_of(rqv_part, "=")
    if rqv_equal is nothing then
        give back rqv_part + "=REDACTED"
    end
    give back text.slice(rqv_part, 0, rqv_equal) + "=REDACTED"
end
to redact_query(rq_query)
    set rq_out to []
    for each rq_part in text.split(rq_query, "&")
        if rq_part is not "" then
            append("rq_out", redact_query_value(rq_part))
        end
    end
    give back join(rq_out, "&")
end
to redact_url(ru_url)
    if is_text(ru_url) is no then
        give back ru_url
    end
    set ru_value to ru_url
    set ru_fragment to text.index_of(ru_value, "#")
    if ru_fragment is not nothing then
        set ru_value to text.slice(ru_value, 0, ru_fragment)
    end
    set ru_query to ""
    set ru_mark to text.index_of(ru_value, "?")
    if ru_mark is not nothing then
        set ru_query to text.slice(ru_value, ru_mark + 1, length(ru_value) - ru_mark - 1)
        set ru_value to text.slice(ru_value, 0, ru_mark)
    end
    set ru_prefix to ""
    set ru_start to 0
    set ru_scheme to text.index_of(ru_value, "://")
    if ru_scheme is not nothing then
        set ru_prefix to text.slice(ru_value, 0, ru_scheme + 3)
        set ru_start to ru_scheme + 3
    end
    set ru_tail to text.slice(ru_value, ru_start, length(ru_value) - ru_start)
    set ru_slash to text.index_of(ru_tail, "/")
    set ru_authority_end to length(ru_value)
    if ru_slash is not nothing then
        set ru_authority_end to ru_start + ru_slash
    end
    set ru_authority to text.slice(ru_value, ru_start, ru_authority_end - ru_start)
    set ru_at to nothing
    set ru_i to 0
    while ru_i < length(ru_authority)
        if text.slice(ru_authority, ru_i, 1) is "@" then
            set ru_at to ru_i
        end
        set ru_i to ru_i + 1
    end
    if ru_at is not nothing then
        set ru_authority to text.slice(ru_authority, ru_at + 1, length(ru_authority) - ru_at - 1)
    end
    set ru_out to ru_prefix + ru_authority + text.slice(ru_value, ru_authority_end, length(ru_value) - ru_authority_end)
    if ru_query is not "" then
        set ru_out to ru_out + "?" + redact_query(ru_query)
    end
    give back ru_out
end
to is_url_scheme_char(ius_value)
    if is_text(ius_value) is no then
        give back no
    end
    if length(ius_value) is not 1 then
        give back no
    end
    if regex.is_match(ius_value, "^[A-Za-z]$") then
        give back yes
    end
    if ius_value is "+" or ius_value is "-" or ius_value is "." then
        give back yes
    end
    give back no
end
to is_url_token_delimiter(uit_value)
    if uit_value is " " or uit_value is "\n" or uit_value is "\r" or uit_value is "\t" then
        give back yes
    end
    if uit_value is "\"" or uit_value is "'" or uit_value is "<" or uit_value is ">" then
        give back yes
    end
    if uit_value is ")" or uit_value is "]" or uit_value is "}" or uit_value is "," or uit_value is ";" or uit_value is "`" then
        give back yes
    end
    give back no
end
to redact_text(rt_text)
    if is_text(rt_text) is no then
        give back rt_text
    end
    set rt_out to rt_text
    set rt_search to 0
    while rt_search < length(rt_out)
        set rt_rel to text.index_of(text.slice(rt_out, rt_search, length(rt_out) - rt_search), "://")
        if rt_rel is nothing then
            give back rt_out
        end
        set rt_mark to rt_search + rt_rel
        set rt_start to rt_mark
        while rt_start > 0
            if is_url_scheme_char(text.slice(rt_out, rt_start - 1, 1)) then
                set rt_start to rt_start - 1
            else
                break
            end
        end
        set rt_scheme to lowercase(text.slice(rt_out, rt_start, rt_mark - rt_start))
        if rt_scheme is not "http" and rt_scheme is not "https" then
            set rt_search to rt_mark + 3
        else
            set rt_end to rt_mark + 3
            set rt_brackets to 0
            while rt_end < length(rt_out)
                set rt_char to text.slice(rt_out, rt_end, 1)
                if rt_char is "[" then
                    set rt_brackets to rt_brackets + 1
                else if rt_char is "]" then
                    if rt_brackets > 0 then
                        set rt_brackets to rt_brackets - 1
                    else
                        break
                    end
                else if is_url_token_delimiter(rt_char) then
                    break
                end
                set rt_end to rt_end + 1
            end
            set rt_token to text.slice(rt_out, rt_start, rt_end - rt_start)
            set rt_replacement to redact_url(rt_token)
            set rt_out to text.slice(rt_out, 0, rt_start) + rt_replacement + text.slice(rt_out, rt_end, length(rt_out) - rt_end)
            set rt_search to rt_start + length(rt_replacement)
        end
    end
    give back rt_out
end
to record_has_key(rhk_record, rhk_name)
    if is_record(rhk_record) is no then
        give back no
    end
    for each rhk_key in keys(rhk_record)
        if rhk_key is rhk_name then
            give back yes
        end
    end
    give back no
end
to redact_request_like(rrl_record)
    if is_record(rrl_record) is no then
        give back nothing
    end
    set rrl_original to rrl_record
    try
        set rrl_record to json.parse(json.stringify(rrl_original))
    catch rrl_clone_error
        set rrl_record to rrl_original
    end
    if is_record(rrl_record) is no then
        give back nothing
    end
    if record_has_key(rrl_record, "url") and is_text(rrl_record.url) then
        set rrl_record.url to redact_url(rrl_record.url)
    end
    if record_has_key(rrl_record, "name") and is_text(rrl_record.name) then
        set rrl_record.name to redact_text(rrl_record.name)
    end
    if record_has_key(rrl_record, "key") and is_text(rrl_record.key) then
        set rrl_record.key to redact_text(rrl_record.key)
    end
    if record_has_key(rrl_record, "id") and is_text(rrl_record.id) then
        set rrl_record.id to redact_text(rrl_record.id)
    end
    if record_has_key(rrl_record, "body") and is_text(rrl_record.body) then
        set rrl_record.body to redact_text(rrl_record.body)
    end
    if record_has_key(rrl_record, "error") and is_text(rrl_record.error) then
        set rrl_record.error to redact_text(rrl_record.error)
    end
    if record_has_key(rrl_record, "message") and is_text(rrl_record.message) then
        set rrl_record.message to redact_text(rrl_record.message)
    end
    if record_has_key(rrl_record, "expected") and is_text(rrl_record.expected) then
        set rrl_record.expected to redact_text(rrl_record.expected)
    end
    if record_has_key(rrl_record, "actual") and is_text(rrl_record.actual) then
        set rrl_record.actual to redact_text(rrl_record.actual)
    end
    if record_has_key(rrl_record, "tags") and is_list(rrl_record.tags) then
        set rrl_tags to []
        for each rrl_tag in rrl_record.tags
            if is_text(rrl_tag) then
                append("rrl_tags", redact_text(rrl_tag))
            else
                append("rrl_tags", rrl_tag)
            end
        end
        set rrl_record.tags to rrl_tags
    end
    if record_has_key(rrl_record, "request") then
        set rrl_record.request to ApiState.redact_request_like(rrl_record.request)
    end
    if record_has_key(rrl_record, "response") then
        set rrl_record.response to ApiState.redact_request_like(rrl_record.response)
    end
    if record_has_key(rrl_record, "requests") and is_list(rrl_record.requests) then
        set rrl_requests to []
        for each rrl_request in rrl_record.requests
            append("rrl_requests", ApiState.redact_request_like(rrl_request))
        end
        set rrl_record.requests to rrl_requests
    end
    if record_has_key(rrl_record, "assertions") and is_list(rrl_record.assertions) then
        set rrl_assertions to []
        for each rrl_assertion in rrl_record.assertions
            append("rrl_assertions", ApiState.redact_request_like(rrl_assertion))
        end
        set rrl_record.assertions to rrl_assertions
    end
    if record_has_key(rrl_record, "retry_errors") and is_list(rrl_record.retry_errors) then
        set rrl_errors to []
        for each rrl_error in rrl_record.retry_errors
            if is_text(rrl_error) then
                append("rrl_errors", redact_text(rrl_error))
            else
                append("rrl_errors", rrl_error)
            end
        end
        set rrl_record.retry_errors to rrl_errors
    end
    give back rrl_record
end
to redact_status_list(rsl_list)
    set rsl_out to []
    if is_list(rsl_list) is no then
        give back rsl_out
    end
    for each rsl_item in rsl_list
        append("rsl_out", redact_request_like(rsl_item))
    end
    give back rsl_out
end
to redact_report(rp_report)
    if is_record(rp_report) is no then
        give back rp_report
    end
    set rp_out to json.parse(json.stringify(rp_report))
    if record_has_key(rp_out, "name") and is_text(rp_out.name) then
        set rp_out.name to redact_text(rp_out.name)
    end
    set rp_requests to as_record_get(rp_out, "requests", [])
    if is_list(rp_requests) then
        set rp_new_requests to []
        for each rp_entry in rp_requests
            append("rp_new_requests", redact_request_like(rp_entry))
        end
        set rp_out.requests to rp_new_requests
    end
    set rp_comparison to as_record_get(rp_out, "comparison", nothing)
    if is_record(rp_comparison) then
        set rp_comparison.regressions to redact_status_list(as_record_get(rp_comparison, "regressions", []))
        set rp_comparison.fixed to redact_status_list(as_record_get(rp_comparison, "fixed", []))
        set rp_comparison.new to redact_status_list(as_record_get(rp_comparison, "new", []))
        set rp_comparison.removed to redact_status_list(as_record_get(rp_comparison, "removed", []))
        set rp_out.comparison to rp_comparison
    end
    give back rp_out
end
to redact_suite(rs_suite)
    if is_record(rs_suite) is no then
        give back rs_suite
    end
    set rs_out to json.parse(json.stringify(rs_suite))
    if record_has_key(rs_out, "name") and is_text(rs_out.name) then
        set rs_out.name to redact_text(rs_out.name)
    end
    set rs_requests to as_record_get(rs_out, "requests", [])
    if is_list(rs_requests) then
        set rs_new_requests to []
        for each rs_request in rs_requests
            append("rs_new_requests", redact_request_like(rs_request))
        end
        set rs_out.requests to rs_new_requests
    end
    give back rs_out
end
to redact_history_summary(rhs_summary)
    if is_record(rhs_summary) is no then
        give back rhs_summary
    end
    set rhs_out to json.parse(json.stringify(rhs_summary))
    set rhs_latest to as_record_get(rhs_out, "latest", nothing)
    if is_record(rhs_latest) then
        set rhs_out.latest to redact_request_like(rhs_latest)
    end
    set rhs_flaky to as_record_get(rhs_out, "flaky", [])
    if is_list(rhs_flaky) then
        set rhs_safe_flaky to []
        for each rhs_name in rhs_flaky
            if is_text(rhs_name) then
                append("rhs_safe_flaky", redact_text(rhs_name))
            else
                append("rhs_safe_flaky", rhs_name)
            end
        end
        set rhs_out.flaky to rhs_safe_flaky
    end
    give back rhs_out
end
to redact_history_entry(rhe_entry)
    if is_record(rhe_entry) is no then
        give back rhe_entry
    end
    set rhe_out to json.parse(json.stringify(rhe_entry))
    give back redact_request_like(rhe_out)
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
    set hie_regressed to no
    if as_record_get(as_record_get(hie_report, "comparison", nothing), "regressed", no) is yes then
        set hie_regressed to yes
    end
    if as_record_get(hie_report, "regressed", no) is yes then
        set hie_regressed to yes
    end
    give back {version: STATE_VERSION, epoch: hie_epoch, name: as_record_get(hie_report, "name", "api_tester"), ok: as_record_get(hie_report, "ok", no), regressed: hie_regressed, dry_run: as_record_get(hie_report, "dry_run", no), filtered_out: as_record_get(hie_report, "filtered_out", 0), not_run: as_record_get(hie_report, "not_run", 0), total_requests: as_record_get(hie_report, "total_requests", 0), passed_requests: as_record_get(hie_report, "passed_requests", 0), failed_requests: as_record_get(hie_report, "failed_requests", 0), total_assertions: as_record_get(hie_report, "total_assertions", 0), passed_assertions: as_record_get(hie_report, "passed_assertions", 0), failed_assertions: as_record_get(hie_report, "failed_assertions", 0), requests: hie_records}
end
to read_process_env(rpe_name)
    if is_text(rpe_name) is no or rpe_name is "" then
        give back ""
    end
    try
        set rpe_raw to files.read("/proc/self/environ")
        for each rpe_entry in text.split(rpe_raw, "\u0000")
            if starts_with(rpe_entry, rpe_name + "=") then
                give back text.slice(rpe_entry, length(rpe_name) + 1, length(rpe_entry) - length(rpe_name) - 1)
            end
        end
    catch rpe_error
        give back ""
    end
    give back ""
end
to history_checksum_key()
    give back trim(read_process_env("API_TESTER_HISTORY_KEY"))
end
to history_checksum(hc_body)
    set hc_key to history_checksum_key()
    if hc_key is "" then
        give back hash_sha256(hc_body)
    end
    give back hash_sha256(hc_key + "\n" + hc_body)
end
to constant_time_equal(cte_left, cte_right)
    if is_text(cte_left) is no or is_text(cte_right) is no then
        give back no
    end
    if length(cte_left) is not length(cte_right) then
        give back no
    end
    set cte_difference to 0
    set cte_i to 0
    while cte_i < length(cte_left)
        if text.slice(cte_left, cte_i, 1) is not text.slice(cte_right, cte_i, 1) then
            set cte_difference to 1
        end
        set cte_i to cte_i + 1
    end
    give back cte_difference is 0
end
to history_checksum_matches(hcm_body, hcm_checksum)
    set hcm_key to history_checksum_key()
    if hcm_key is "" then
        give back constant_time_equal(hash_sha256(hcm_body), hcm_checksum)
    end
    give back constant_time_equal(hash_sha256(hcm_key + "\n" + hcm_body), hcm_checksum)
end
to encode_history_line(ehl_entry)
    set ehl_body to json.stringify(ehl_entry)
    give back history_checksum(ehl_body) + " " + ehl_body
end
to history_text_stats(hts_text)
    set hts_count to 0
    set hts_oversized to 0
    for each hts_line in text.split(strip_bom(hts_text), "\n")
        set hts_line to text.replace(hts_line, "\r", "")
        if trim(hts_line) is not "" then
            set hts_count to hts_count + 1
            if length(bytes.from_text(hts_line)) > MAX_HISTORY_LINE_BYTES then
                set hts_oversized to hts_oversized + 1
            end
        end
    end
    set hts_too_many to no
    if hts_count > MAX_HISTORY_FILE_LINES then
        set hts_too_many to yes
    end
    give back {ok: yes, count: hts_count, oversized: hts_oversized, too_many: hts_too_many, error: nothing}
end
to parse_history_text(pht_text)
    set pht_entries to []
    set pht_invalid to 0
    set pht_normalized to strip_bom(pht_text)
    for each pht_line in text.split(pht_normalized, "\n")
        set pht_line to text.replace(pht_line, "\r", "")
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
                    if history_checksum_matches(pht_body, pht_checksum) is no then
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
to verify_history(vh_path)
    if is_text(vh_path) is no then
        give back {ok: no, valid: 0, invalid: 0, count: 0, size: 0, oversized: 0, too_many: no, fresh: no, error: "no history path given"}
    end
    if trim(vh_path) is "" then
        give back {ok: no, valid: 0, invalid: 0, count: 0, size: 0, oversized: 0, too_many: no, fresh: no, error: "no history path given"}
    end
    if files.exists(vh_path) is no then
        give back {ok: yes, valid: 0, invalid: 0, count: 0, size: 0, oversized: 0, too_many: no, fresh: yes, error: nothing}
    end
    set vh_loaded to read_text_file_limited(vh_path, MAX_HISTORY_READ_BYTES)
    if vh_loaded.ok is no then
        give back {ok: no, valid: 0, invalid: 0, count: 0, size: 0, oversized: 0, too_many: no, fresh: no, error: vh_loaded.error}
    end
    set vh_stats to history_text_stats(vh_loaded.text)
    set vh_parsed to parse_history_text(vh_loaded.text)
    set vh_ok to yes
    set vh_error to nothing
    if vh_parsed.invalid > 0 or vh_stats.oversized > 0 or vh_stats.too_many is yes then
        set vh_ok to no
        set vh_error to "history failed verification: " + to_text(vh_parsed.invalid) + " invalid line(s), " + to_text(vh_stats.oversized) + " oversized line(s), " + to_text(vh_stats.count) + " total line(s)"
    end
    give back {ok: vh_ok, valid: vh_parsed.valid, invalid: vh_parsed.invalid, count: vh_stats.count, size: length(bytes.from_text(vh_loaded.text)), oversized: vh_stats.oversized, too_many: vh_stats.too_many, fresh: no, error: vh_error}
end
to history_snapshot(hs_path)
    if is_text(hs_path) is no then
        give back {ok: no, entries: [], valid: 0, invalid: 0, count: 0, size: 0, fresh: no, error: "no history path given"}
    end
    if trim(hs_path) is "" then
        give back {ok: no, entries: [], valid: 0, invalid: 0, count: 0, size: 0, fresh: no, error: "no history path given"}
    end
    if files.exists(hs_path) is no then
        give back {ok: yes, entries: [], valid: 0, invalid: 0, count: 0, size: 0, fresh: yes, error: nothing}
    end
    set hs_loaded to read_text_file_limited(hs_path, MAX_HISTORY_READ_BYTES)
    if hs_loaded.ok is no then
        give back {ok: no, entries: [], valid: 0, invalid: 0, count: 0, size: 0, fresh: no, error: hs_loaded.error}
    end
    set hs_stats to history_text_stats(hs_loaded.text)
    set hs_parsed to parse_history_text(hs_loaded.text)
    give back {ok: yes, entries: hs_parsed.entries, valid: hs_parsed.valid, invalid: hs_parsed.invalid, count: hs_stats.count, size: length(bytes.from_text(hs_loaded.text)), fresh: no, error: nothing}
end
to history_bounded_entries(hbe_entries)
    set hbe_lines to []
    if is_list(hbe_entries) is no then
        give back []
    end
    for each hbe_entry in hbe_entries
        append("hbe_lines", encode_history_line(hbe_entry))
    end
    set hbe_start to 0
    if length(hbe_lines) > MAX_HISTORY_FILE_LINES then
        set hbe_start to length(hbe_lines) - MAX_HISTORY_FILE_LINES
    end
    set hbe_total to 0
    set hbe_i to hbe_start
    while hbe_i < length(hbe_lines)
        set hbe_total to hbe_total + length(bytes.from_text(hbe_lines[hbe_i]))
        set hbe_i to hbe_i + 1
    end
    if length(hbe_lines) - hbe_start > 0 then
        set hbe_total to hbe_total + length(hbe_lines) - hbe_start - 1 + 1
    end
    while hbe_total > MAX_STATE_FILE_BYTES and hbe_start < length(hbe_lines) - 1
        set hbe_total to hbe_total - length(bytes.from_text(hbe_lines[hbe_start])) - 1
        set hbe_start to hbe_start + 1
    end
    give back as_list_slice(hbe_entries, hbe_start, length(hbe_entries) - hbe_start)
end
to history_lines_content(hlc_entries)
    set hlc_kept to history_bounded_entries(hlc_entries)
    set hlc_lines to []
    for each hlc_entry in hlc_kept
        append("hlc_lines", encode_history_line(hlc_entry))
    end
    if length(hlc_lines) is 0 then
        give back ""
    end
    give back join(hlc_lines, "\n") + "\n"
end
to recover_history(rh_path)
    if is_text(rh_path) is no then
        give back {ok: no, entries: [], valid: 0, invalid: 0, backup: "", backup_used: no, recovered: no, restored: no, fresh: no, repaired: 0, error: "no history path given"}
    end
    if trim(rh_path) is "" then
        give back {ok: no, entries: [], valid: 0, invalid: 0, backup: "", backup_used: no, recovered: no, restored: no, fresh: no, repaired: 0, error: "no history path given"}
    end
    set rh_backup_path to rh_path + BACKUP_SUFFIX
    if files.exists(rh_path) is no then
        if files.exists(rh_backup_path) is no then
            give back {ok: yes, entries: [], valid: 0, invalid: 0, backup: "", backup_used: no, recovered: no, restored: no, fresh: yes, repaired: 0, error: nothing}
        end
        set rh_backup to history_snapshot(rh_backup_path)
        if rh_backup.ok is no then
            give back {ok: no, entries: [], valid: 0, invalid: 0, backup: "", backup_used: yes, recovered: no, restored: no, fresh: no, repaired: 0, error: rh_backup.error}
        end
        if rh_backup.invalid > 0 and length(rh_backup.entries) is 0 then
            give back {ok: no, entries: [], valid: 0, invalid: rh_backup.invalid, backup: "", backup_used: yes, recovered: no, restored: no, fresh: no, repaired: 0, error: "history is missing and its backup is corrupt"}
        end
        set rh_kept to history_bounded_entries(rh_backup.entries)
        set rh_content to history_lines_content(rh_kept)
        set rh_restore to atomic_write(rh_path, rh_content, "history")
        if rh_restore.ok is no then
            give back {ok: no, entries: rh_kept, valid: length(rh_kept), invalid: 0, backup: "", backup_used: yes, recovered: no, restored: no, fresh: no, repaired: 0, error: "history is missing; could not restore backup: " + as_text(rh_restore.error)}
        end
        set rh_repaired to rh_backup.invalid + rh_backup.valid - length(rh_kept)
        give back {ok: yes, entries: rh_kept, valid: length(rh_kept), invalid: 0, backup: "", backup_used: yes, recovered: rh_backup.invalid > 0, restored: yes, fresh: no, repaired: rh_repaired, error: "history missing; used backup"}
    end
    set rh_primary to history_snapshot(rh_path)
    if rh_primary.ok is no then
        if files.exists(rh_backup_path) is no then
            give back {ok: no, entries: [], valid: 0, invalid: 0, backup: "", backup_used: no, recovered: no, restored: no, fresh: no, repaired: 0, error: rh_primary.error}
        end
        set rh_backup to history_snapshot(rh_backup_path)
        if rh_backup.ok is no or (rh_backup.invalid > 0 and length(rh_backup.entries) is 0) then
            give back {ok: no, entries: [], valid: 0, invalid: 0, backup: "", backup_used: yes, recovered: no, restored: no, fresh: no, repaired: 0, error: rh_primary.error}
        end
        set rh_kept to history_bounded_entries(rh_backup.entries)
        set rh_quarantined to quarantine(rh_path)
        set rh_restore to atomic_write(rh_path, history_lines_content(rh_kept), "history")
        if rh_restore.ok is no then
            give back {ok: no, entries: rh_kept, valid: length(rh_kept), invalid: 0, backup: rh_quarantined, backup_used: yes, recovered: yes, restored: no, fresh: no, repaired: 0, error: "could not restore history backup: " + as_text(rh_restore.error)}
        end
        set rh_repaired to rh_backup.invalid + rh_backup.valid - length(rh_kept)
        give back {ok: yes, entries: rh_kept, valid: length(rh_kept), invalid: 0, backup: rh_quarantined, backup_used: yes, recovered: yes, restored: yes, fresh: no, repaired: rh_repaired, error: rh_primary.error}
    end
    if rh_primary.invalid is 0 then
        give back {ok: yes, entries: rh_primary.entries, valid: rh_primary.valid, invalid: 0, backup: "", backup_used: no, recovered: no, restored: no, fresh: no, repaired: 0, error: nothing}
    end
    if rh_primary.valid is 0 and files.exists(rh_backup_path) is yes then
        set rh_backup to history_snapshot(rh_backup_path)
        if rh_backup.ok is yes and length(rh_backup.entries) > 0 then
            set rh_kept to history_bounded_entries(rh_backup.entries)
            set rh_quarantined to quarantine(rh_path)
            set rh_restore to atomic_write(rh_path, history_lines_content(rh_kept), "history")
            if rh_restore.ok is yes then
                set rh_repaired to rh_primary.invalid + rh_backup.invalid + rh_backup.valid - length(rh_kept)
                give back {ok: yes, entries: rh_kept, valid: length(rh_kept), invalid: 0, backup: rh_quarantined, backup_used: yes, recovered: yes, restored: yes, fresh: no, repaired: rh_repaired, error: "history was corrupt; used backup"}
            end
        end
    end
    give back {ok: yes, entries: rh_primary.entries, valid: rh_primary.valid, invalid: rh_primary.invalid, backup: "", backup_used: no, recovered: rh_primary.invalid > 0, restored: no, fresh: no, repaired: rh_primary.invalid, error: nothing}
end
to load_history(lh_path)
    if is_text(lh_path) is no then
        give back {ok: no, entries: [], valid: 0, invalid: 0, recovered: no, fresh: no, error: "no history path given"}
    end
    if trim(lh_path) is "" then
        give back {ok: no, entries: [], valid: 0, invalid: 0, recovered: no, fresh: no, error: "no history path given"}
    end
    if files.exists(lh_path) is no then
        set lh_recovery to recover_history(lh_path)
        if lh_recovery.ok is no then
            give back {ok: no, entries: [], valid: 0, invalid: 0, recovered: no, fresh: no, error: lh_recovery.error}
        end
        if lh_recovery.fresh is yes then
            give back {ok: yes, entries: [], valid: 0, invalid: 0, recovered: no, fresh: yes, error: nothing}
        end
        set lh_recovered_flag to no
        if lh_recovery.recovered is yes or lh_recovery.restored is yes then
            set lh_recovered_flag to yes
        end
        give back {ok: yes, entries: lh_recovery.entries, valid: lh_recovery.valid, invalid: lh_recovery.invalid, recovered: lh_recovered_flag, fresh: no, error: nothing}
    end
    set lh_loaded to read_text_file_limited(lh_path, MAX_HISTORY_READ_BYTES)
    if lh_loaded.ok is no then
        give back {ok: no, entries: [], valid: 0, invalid: 0, recovered: no, fresh: no, error: lh_loaded.error}
    end
    set lh_stats to history_text_stats(lh_loaded.text)
    if lh_stats.too_many is yes then
        give back {ok: no, entries: [], valid: 0, invalid: lh_stats.oversized, recovered: no, fresh: no, error: "history has too many entries: " + to_text(lh_stats.count)}
    end
    set lh_parsed to parse_history_text(lh_loaded.text)
    set lh_recovered to no
    if lh_parsed.invalid > 0 then
        set lh_recovered to yes
    end
    if lh_parsed.valid is 0 and lh_parsed.invalid > 0 then
        set lh_recovery to recover_history(lh_path)
        if lh_recovery.ok is yes and length(lh_recovery.entries) > 0 then
            give back {ok: yes, entries: lh_recovery.entries, valid: lh_recovery.valid, invalid: 0, recovered: yes, fresh: no, error: nothing}
        end
    end
    give back {ok: yes, entries: lh_parsed.entries, valid: lh_parsed.valid, invalid: lh_parsed.invalid, recovered: lh_recovered, fresh: no, error: nothing}
end
to history_content(hc_entries)
    set hc_lines to []
    if is_list(hc_entries) is no then
        give back ""
    end
    for each hc_entry in hc_entries
        append("hc_lines", encode_history_line(hc_entry))
    end
    if length(hc_lines) is 0 then
        give back ""
    end
    give back join(hc_lines, "\n") + "\n"
end
to history_plan(hp_entries, hp_limit)
    set hp_lines to []
    set hp_sizes to []
    set hp_entries_safe to []
    if is_list(hp_entries) then
        set hp_entries_safe to hp_entries
    end
    for each hp_entry in hp_entries_safe
        set hp_line to encode_history_line(hp_entry)
        append("hp_lines", hp_line)
        append("hp_sizes", length(bytes.from_text(hp_line)))
    end
    set hp_wanted_limit to 0
    if is_number(hp_limit) then
        set hp_wanted_limit to math.floor(hp_limit)
    end
    set hp_start to 0
    if hp_wanted_limit > 0 and length(hp_lines) > hp_wanted_limit then
        set hp_start to length(hp_lines) - hp_wanted_limit
    end
    set hp_total to 0
    set hp_i to hp_start
    while hp_i < length(hp_lines)
        set hp_total to hp_total + hp_sizes[hp_i]
        set hp_i to hp_i + 1
    end
    if length(hp_lines) - hp_start > 0 then
        set hp_total to hp_total + length(hp_lines) - hp_start - 1 + 1
    end
    while hp_total > MAX_STATE_FILE_BYTES and hp_start < length(hp_lines) - 1
        set hp_total to hp_total - hp_sizes[hp_start] - 1
        set hp_start to hp_start + 1
    end
    set hp_kept_entries to as_list_slice(hp_entries_safe, hp_start, length(hp_entries_safe) - hp_start)
    set hp_kept_lines to as_list_slice(hp_lines, hp_start, length(hp_lines) - hp_start)
    set hp_content to ""
    if length(hp_kept_lines) > 0 then
        set hp_content to join(hp_kept_lines, "\n") + "\n"
    end
    set hp_ok to yes
    if hp_total > MAX_STATE_FILE_BYTES then
        set hp_ok to no
    end
    give back {ok: hp_ok, entries: hp_kept_entries, content: hp_content, dropped: hp_start, bytes: hp_total}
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
to load_history_relaxed(lhr_path)
    if is_text(lhr_path) is no then
        give back {ok: no, entries: [], valid: 0, invalid: 0, count: 0, size: 0, recovered: no, fresh: no, error: "no history path given"}
    end
    if trim(lhr_path) is "" then
        give back {ok: no, entries: [], valid: 0, invalid: 0, count: 0, size: 0, recovered: no, fresh: no, error: "no history path given"}
    end
    if files.exists(lhr_path) is no then
        give back {ok: yes, entries: [], valid: 0, invalid: 0, count: 0, size: 0, recovered: no, fresh: yes, error: nothing}
    end
    set lhr_loaded to read_text_file_limited(lhr_path, MAX_HISTORY_READ_BYTES)
    if lhr_loaded.ok is no then
        give back {ok: no, entries: [], valid: 0, invalid: 0, count: 0, size: 0, recovered: no, fresh: no, error: lhr_loaded.error}
    end
    set lhr_stats to history_text_stats(lhr_loaded.text)
    set lhr_parsed to parse_history_text(lhr_loaded.text)
    set lhr_recovered to no
    if lhr_parsed.invalid > 0 then
        set lhr_recovered to yes
    end
    give back {ok: yes, entries: lhr_parsed.entries, valid: lhr_parsed.valid, invalid: lhr_parsed.invalid, count: lhr_stats.count, size: length(bytes.from_text(lhr_loaded.text)), recovered: lhr_recovered, fresh: no, error: nothing}
end
to clear_history(ch_path)
    if is_text(ch_path) is no then
        give back {ok: no, cleared: 0, valid: 0, invalid: 0, backup: "", fresh: no, error: "no history path given"}
    end
    if trim(ch_path) is "" then
        give back {ok: no, cleared: 0, valid: 0, invalid: 0, backup: "", fresh: no, error: "no history path given"}
    end
    set ch_backup_path to ch_path + BACKUP_SUFFIX
    if files.exists(ch_path) is no then
        set ch_backup_removed to ""
        if files.exists(ch_backup_path) is yes then
            as_remove_quiet(ch_backup_path)
            if files.exists(ch_backup_path) is yes then
                give back {ok: no, cleared: 0, valid: 0, invalid: 0, backup: "", fresh: yes, error: "cannot remove history backup: " + ch_backup_path}
            end
            set ch_backup_removed to ch_backup_path
        end
        give back {ok: yes, cleared: 0, valid: 0, invalid: 0, backup: ch_backup_removed, fresh: yes, error: nothing}
    end
    set ch_loaded to load_history_relaxed(ch_path)
    if ch_loaded.ok is no then
        give back {ok: no, cleared: 0, valid: 0, invalid: 0, backup: "", fresh: no, error: ch_loaded.error}
    end
    set ch_pid to current_pid()
    set ch_lock_path to default_lock_path(ch_path)
    if paths_alias(ch_path, ch_lock_path) then
        give back {ok: no, cleared: 0, valid: ch_loaded.valid, invalid: ch_loaded.invalid, backup: "", fresh: no, error: "history and lock paths must be different files"}
    end
    set ch_acquired to acquire_lock(ch_lock_path, ch_pid)
    if ch_acquired.ok is no then
        give back {ok: no, cleared: 0, valid: ch_loaded.valid, invalid: ch_loaded.invalid, backup: "", fresh: no, error: ch_acquired.error}
    end
    set ch_written to atomic_write(ch_path, "", "history")
    if ch_written.ok is no then
        release_lock(ch_lock_path, ch_pid)
        give back {ok: no, cleared: 0, valid: ch_loaded.valid, invalid: ch_loaded.invalid, backup: "", fresh: no, error: ch_written.error}
    end
    as_remove_quiet(ch_backup_path)
    release_lock(ch_lock_path, ch_pid)
    if files.exists(ch_backup_path) is yes then
        give back {ok: no, cleared: ch_loaded.valid + ch_loaded.invalid, valid: 0, invalid: 0, backup: "", fresh: no, error: "history cleared but backup could not be removed: " + ch_backup_path}
    end
    give back {ok: yes, cleared: ch_loaded.valid + ch_loaded.invalid, valid: 0, invalid: 0, backup: ch_written.backup, fresh: no, error: nothing}
end
to append_history(ah_path, ah_entry, ah_limit)
    if is_text(ah_path) is no then
        give back {ok: no, appended: no, count: 0, pruned: 0, repaired: 0, recovered: no, error: "no history path given"}
    end
    if trim(ah_path) is "" then
        give back {ok: no, appended: no, count: 0, pruned: 0, repaired: 0, recovered: no, error: "no history path given"}
    end
    if is_record(ah_entry) is no then
        give back {ok: no, appended: no, count: 0, pruned: 0, repaired: 0, recovered: no, error: "history entry must be an object"}
    end
    set ah_wanted_limit to as_number_or(ah_limit, DEFAULT_HISTORY_LIMIT)
    set ah_wanted_limit to as_clamp(ah_wanted_limit, 0, MAX_HISTORY_LIMIT)
    set ah_pid to current_pid()
    set ah_lock_path to default_lock_path(ah_path)
    if paths_alias(ah_path, ah_lock_path) then
        give back {ok: no, appended: no, count: 0, pruned: 0, repaired: 0, recovered: no, error: "history and lock paths must be different files"}
    end
    set ah_line to encode_history_line(ah_entry)
    if length(bytes.from_text(ah_line)) > MAX_HISTORY_LINE_BYTES then
        give back {ok: no, appended: no, count: 0, pruned: 0, repaired: 0, recovered: no, error: "history entry is too large: " + to_text(length(bytes.from_text(ah_line))) + " bytes (max " + to_text(MAX_HISTORY_LINE_BYTES) + ")"}
    end
    set ah_acquired to acquire_lock(ah_lock_path, ah_pid)
    if ah_acquired.ok is no then
        give back {ok: no, appended: no, count: 0, pruned: 0, repaired: 0, recovered: no, error: ah_acquired.error}
    end
    set ah_existing_entries to []
    set ah_existing_invalid to 0
    set ah_backup_recovered to no
    set ah_backup_repaired to 0
    if files.exists(ah_path) is no and files.exists(ah_path + BACKUP_SUFFIX) is yes then
        set ah_recovery to recover_history(ah_path)
        if ah_recovery.ok is no then
            release_lock(ah_lock_path, ah_pid)
            give back {ok: no, appended: no, count: 0, pruned: 0, repaired: 0, recovered: no, error: ah_recovery.error}
        end
        if ah_recovery.restored is yes then
            set ah_backup_recovered to yes
            set ah_backup_repaired to ah_recovery.repaired
        end
    end
    if files.exists(ah_path) is yes then
        set ah_existing to read_text_file_limited(ah_path, MAX_HISTORY_READ_BYTES)
        if ah_existing.ok is no then
            release_lock(ah_lock_path, ah_pid)
            give back {ok: no, appended: no, count: 0, pruned: 0, repaired: 0, recovered: no, error: ah_existing.error}
        end
        set ah_existing_stats to history_text_stats(ah_existing.text)
        if ah_existing_stats.too_many is yes and ah_wanted_limit is 0 then
            release_lock(ah_lock_path, ah_pid)
            give back {ok: no, appended: no, count: 0, pruned: 0, repaired: 0, recovered: no, error: "history has too many entries: " + to_text(ah_existing_stats.count)}
        end
        set ah_existing_parsed to parse_history_text(ah_existing.text)
        set ah_existing_entries to ah_existing_parsed.entries
        set ah_existing_invalid to ah_existing_parsed.invalid
        if length(ah_existing_entries) is 0 and ah_existing_invalid > 0 and files.exists(ah_path + BACKUP_SUFFIX) is yes then
            set ah_corrupt_invalid to ah_existing_invalid
            set ah_recovery to recover_history(ah_path)
            if ah_recovery.ok is no then
                release_lock(ah_lock_path, ah_pid)
                give back {ok: no, appended: no, count: 0, pruned: 0, repaired: 0, recovered: no, error: ah_recovery.error}
            end
            if ah_recovery.restored is yes then
                set ah_backup_recovered to yes
                set ah_existing_entries to ah_recovery.entries
                set ah_existing_invalid to ah_corrupt_invalid
            end
        end
    end
    if length(ah_existing_entries) >= MAX_HISTORY_FILE_LINES and ah_wanted_limit is 0 then
        release_lock(ah_lock_path, ah_pid)
        give back {ok: no, appended: no, count: length(ah_existing_entries), pruned: 0, repaired: 0, recovered: no, error: "history is full: " + to_text(length(ah_existing_entries)) + " entries"}
    end
    set ah_all to as_list_slice(ah_existing_entries, 0, length(ah_existing_entries))
    append("ah_all", ah_entry)
    set ah_plan to history_plan(ah_all, ah_wanted_limit)
    if ah_plan.ok is no then
        release_lock(ah_lock_path, ah_pid)
        give back {ok: no, appended: no, count: length(ah_existing_entries), pruned: 0, repaired: 0, recovered: no, error: "history entry would exceed the " + to_text(MAX_STATE_FILE_BYTES) + " byte history limit"}
    end
    set ah_written to atomic_write(ah_path, ah_plan.content, "history")
    if ah_written.ok is no then
        release_lock(ah_lock_path, ah_pid)
        give back {ok: no, appended: no, count: length(ah_existing_entries), pruned: 0, repaired: 0, recovered: no, error: ah_written.error}
    end
    release_lock(ah_lock_path, ah_pid)
    set ah_pruned to length(ah_existing_entries) + 1 - length(ah_plan.entries)
    set ah_repaired to ah_existing_invalid + ah_backup_repaired
    set ah_recovered to no
    if ah_pruned > 0 or ah_repaired > 0 or ah_backup_recovered is yes then
        set ah_recovered to yes
    end
    give back {ok: yes, appended: yes, count: length(ah_plan.entries), pruned: ah_pruned, repaired: ah_repaired, recovered: ah_recovered, error: nothing}
end
to repair_history(rh_path)
    if is_text(rh_path) is no then
        give back {ok: no, repaired: 0, valid: 0, invalid: 0, fresh: no, backup: "", error: "no history path given"}
    end
    if trim(rh_path) is "" then
        give back {ok: no, repaired: 0, valid: 0, invalid: 0, fresh: no, backup: "", error: "no history path given"}
    end
    set rh_recovery_repaired to 0
    if files.exists(rh_path) is no then
        set rh_recovery to recover_history(rh_path)
        if rh_recovery.ok is no then
            give back {ok: no, repaired: 0, valid: 0, invalid: 0, fresh: no, backup: "", error: rh_recovery.error}
        end
        if rh_recovery.fresh is yes then
            give back {ok: yes, repaired: 0, valid: 0, invalid: 0, fresh: yes, backup: "", error: nothing}
        end
        set rh_recovery_repaired to rh_recovery.repaired
    end
    set rh_loaded to load_history_relaxed(rh_path)
    if rh_loaded.ok is no then
        give back {ok: no, repaired: 0, valid: 0, invalid: 0, fresh: no, backup: "", error: rh_loaded.error}
    end
    if rh_loaded.invalid is 0 and rh_loaded.size <= MAX_STATE_FILE_BYTES and rh_loaded.count <= MAX_HISTORY_FILE_LINES then
        give back {ok: yes, repaired: rh_recovery_repaired, valid: rh_loaded.valid, invalid: 0, fresh: no, backup: "", error: nothing}
    end
    set rh_pid to current_pid()
    set rh_lock_path to default_lock_path(rh_path)
    if paths_alias(rh_path, rh_lock_path) then
        give back {ok: no, repaired: 0, valid: rh_loaded.valid, invalid: rh_loaded.invalid, fresh: no, backup: "", error: "history and lock paths must be different files"}
    end
    set rh_acquired to acquire_lock(rh_lock_path, rh_pid)
    if rh_acquired.ok is no then
        give back {ok: no, repaired: 0, valid: rh_loaded.valid, invalid: rh_loaded.invalid, fresh: no, backup: "", error: rh_acquired.error}
    end
    set rh_reloaded to load_history_relaxed(rh_path)
    if rh_reloaded.ok is no then
        release_lock(rh_lock_path, rh_pid)
        give back {ok: no, repaired: 0, valid: 0, invalid: 0, fresh: no, backup: "", error: rh_reloaded.error}
    end
    set rh_recovered_repairs to 0
    if rh_reloaded.valid is 0 and rh_reloaded.invalid > 0 and files.exists(rh_path + BACKUP_SUFFIX) is yes then
        set rh_corrupt_invalid to rh_reloaded.invalid
        set rh_recovery to recover_history(rh_path)
        if rh_recovery.ok is no then
            release_lock(rh_lock_path, rh_pid)
            give back {ok: no, repaired: 0, valid: 0, invalid: 0, fresh: no, backup: "", error: rh_recovery.error}
        end
        if rh_recovery.restored is yes then
            set rh_recovered_repairs to rh_corrupt_invalid
            set rh_reloaded to load_history_relaxed(rh_path)
            if rh_reloaded.ok is no then
                release_lock(rh_lock_path, rh_pid)
                give back {ok: no, repaired: 0, valid: 0, invalid: 0, fresh: no, backup: "", error: rh_reloaded.error}
            end
        end
    end
    set rh_plan to history_plan(rh_reloaded.entries, MAX_HISTORY_FILE_LINES)
    if rh_plan.ok is no then
        release_lock(rh_lock_path, rh_pid)
        give back {ok: no, repaired: 0, valid: rh_reloaded.valid, invalid: rh_reloaded.invalid, fresh: no, backup: "", error: "history is too large to repair"}
    end
    set rh_written to atomic_write(rh_path, rh_plan.content, "history")
    release_lock(rh_lock_path, rh_pid)
    if rh_written.ok is no then
        give back {ok: no, repaired: 0, valid: rh_reloaded.valid, invalid: rh_reloaded.invalid, fresh: no, backup: "", error: rh_written.error}
    end
    set rh_repaired to rh_reloaded.invalid + rh_plan.dropped + rh_recovered_repairs + rh_recovery_repaired
    give back {ok: yes, repaired: rh_repaired, valid: length(rh_plan.entries), invalid: 0, fresh: no, backup: rh_written.backup, error: nothing}
end
to import_entry_valid(iev_entry)
    if is_record(iev_entry) is no then
        give back no
    end
    set iev_line to encode_history_line(iev_entry)
    if length(bytes.from_text(iev_line)) > MAX_HISTORY_LINE_BYTES then
        give back no
    end
    give back yes
end
to parse_import_line(pil_line)
    if is_text(pil_line) is no then
        give back nothing
    end
    if length(bytes.from_text(pil_line)) > MAX_HISTORY_LINE_BYTES then
        give back nothing
    end
    set pil_checksummed to no
    if length(pil_line) > 64 then
        set pil_separator to text.index_of(pil_line, " ")
        if pil_separator is 64 then
            if regex.is_match(text.slice(pil_line, 0, 64), "^[0-9a-fA-F]+$") then
                set pil_checksummed to yes
            end
        end
    end
    if pil_checksummed is yes then
        set pil_separator to text.index_of(pil_line, " ")
        set pil_checksum to text.slice(pil_line, 0, pil_separator)
        set pil_body to text.slice(pil_line, pil_separator + 1, length(pil_line) - pil_separator - 1)
        if history_checksum_matches(pil_body, pil_checksum) is no then
            give back nothing
        end
        set pil_parsed to nothing
        try
            set pil_parsed to json.parse(pil_body)
        catch pil_error
            set pil_parsed to nothing
        end
        if import_entry_valid(pil_parsed) is yes then
            give back pil_parsed
        end
        give back nothing
    end
    set pil_parsed to nothing
    try
        set pil_parsed to json.parse(pil_line)
    catch pil_error
        set pil_parsed to nothing
    end
    if import_entry_valid(pil_parsed) is yes then
        give back pil_parsed
    end
    give back nothing
end
to parse_import_text(pit_text)
    set pit_entries to []
    set pit_invalid to 0
    set pit_total to 0
    set pit_clean to strip_bom(pit_text)
    if starts_with(trim(pit_clean), "[") then
        set pit_parsed to nothing
        try
            set pit_parsed to json.parse(pit_clean)
        catch pit_error
            set pit_parsed to nothing
        end
        if is_list(pit_parsed) is no then
            give back {entries: [], invalid: 1, total: 1}
        end
        for each pit_item in pit_parsed
            set pit_total to pit_total + 1
            if import_entry_valid(pit_item) is yes then
                append("pit_entries", pit_item)
            else
                set pit_invalid to pit_invalid + 1
            end
        end
        give back {entries: pit_entries, invalid: pit_invalid, total: pit_total}
    end
    for each pit_line in text.split(pit_clean, "\n")
        set pit_line to text.replace(pit_line, "\r", "")
        if trim(pit_line) is not "" then
            set pit_total to pit_total + 1
            set pit_entry to parse_import_line(pit_line)
            if pit_entry is nothing then
                set pit_invalid to pit_invalid + 1
            else
                append("pit_entries", pit_entry)
            end
        end
    end
    give back {entries: pit_entries, invalid: pit_invalid, total: pit_total}
end
to import_history(ih_target, ih_source, ih_limit)
    if is_text(ih_target) is no then
        give back {ok: no, imported: 0, invalid: 0, total: 0, existing: 0, count: 0, dropped: 0, limit: 0, source: as_text(ih_source), target: as_text(ih_target), recovered: no, backup: "", error: "no history path given"}
    end
    if trim(ih_target) is "" then
        give back {ok: no, imported: 0, invalid: 0, total: 0, existing: 0, count: 0, dropped: 0, limit: 0, source: as_text(ih_source), target: as_text(ih_target), recovered: no, backup: "", error: "no history path given"}
    end
    if is_text(ih_source) is no then
        give back {ok: no, imported: 0, invalid: 0, total: 0, existing: 0, count: 0, dropped: 0, limit: 0, source: as_text(ih_source), target: ih_target, recovered: no, backup: "", error: "no import source path given"}
    end
    if trim(ih_source) is "" then
        give back {ok: no, imported: 0, invalid: 0, total: 0, existing: 0, count: 0, dropped: 0, limit: 0, source: as_text(ih_source), target: ih_target, recovered: no, backup: "", error: "no import source path given"}
    end
    if paths_alias(ih_target, ih_source) then
        give back {ok: no, imported: 0, invalid: 0, total: 0, existing: 0, count: 0, dropped: 0, limit: 0, source: ih_source, target: ih_target, recovered: no, backup: "", error: "history and import source must be different files"}
    end
    if files.exists(ih_source) is no then
        give back {ok: no, imported: 0, invalid: 0, total: 0, existing: 0, count: 0, dropped: 0, limit: 0, source: ih_source, target: ih_target, recovered: no, backup: "", error: "import source not found: " + ih_source}
    end
    set ih_loaded to read_text_file_limited(ih_source, MAX_HISTORY_READ_BYTES)
    if ih_loaded.ok is no then
        give back {ok: no, imported: 0, invalid: 0, total: 0, existing: 0, count: 0, dropped: 0, limit: 0, source: ih_source, target: ih_target, recovered: no, backup: "", error: ih_loaded.error}
    end
    set ih_parsed to parse_import_text(ih_loaded.text)
    if length(ih_parsed.entries) is 0 then
        set ih_problem to "import source has no history entries"
        if ih_parsed.invalid > 0 then
            set ih_problem to "import source has no valid history entries: " + to_text(ih_parsed.invalid) + " invalid"
        end
        give back {ok: no, imported: 0, invalid: ih_parsed.invalid, total: ih_parsed.total, existing: 0, count: 0, dropped: 0, limit: 0, source: ih_source, target: ih_target, recovered: no, backup: "", error: ih_problem}
    end
    set ih_wanted_limit to as_clamp(as_number_or(ih_limit, DEFAULT_HISTORY_LIMIT), 0, MAX_HISTORY_LIMIT)
    set ih_pid to current_pid()
    set ih_lock_path to default_lock_path(ih_target)
    if paths_alias(ih_target, ih_lock_path) then
        give back {ok: no, imported: 0, invalid: ih_parsed.invalid, total: ih_parsed.total, existing: 0, count: 0, dropped: 0, limit: ih_wanted_limit, source: ih_source, target: ih_target, recovered: no, backup: "", error: "history and lock paths must be different files"}
    end
    set ih_acquired to acquire_lock(ih_lock_path, ih_pid)
    if ih_acquired.ok is no then
        give back {ok: no, imported: 0, invalid: ih_parsed.invalid, total: ih_parsed.total, existing: 0, count: 0, dropped: 0, limit: ih_wanted_limit, source: ih_source, target: ih_target, recovered: no, backup: "", error: ih_acquired.error}
    end
    set ih_recovered to no
    set ih_existing_entries to []
    if files.exists(ih_target) is yes or files.exists(ih_target + BACKUP_SUFFIX) is yes then
        set ih_existing to recover_history(ih_target)
        if ih_existing.ok is no then
            release_lock(ih_lock_path, ih_pid)
            give back {ok: no, imported: 0, invalid: ih_parsed.invalid, total: ih_parsed.total, existing: 0, count: 0, dropped: 0, limit: ih_wanted_limit, source: ih_source, target: ih_target, recovered: no, backup: "", error: ih_existing.error}
        end
        if ih_existing.restored is yes or ih_existing.recovered is yes then
            set ih_recovered to yes
        end
        set ih_existing_entries to ih_existing.entries
    end
    set ih_existing_count to length(ih_existing_entries)
    set ih_all to as_list_slice(ih_existing_entries, 0, ih_existing_count)
    for each ih_entry in ih_parsed.entries
        append("ih_all", ih_entry)
    end
    set ih_plan to history_plan(ih_all, ih_wanted_limit)
    if ih_plan.ok is no then
        release_lock(ih_lock_path, ih_pid)
        give back {ok: no, imported: 0, invalid: ih_parsed.invalid, total: ih_parsed.total, existing: ih_existing_count, count: ih_existing_count, dropped: 0, limit: ih_wanted_limit, source: ih_source, target: ih_target, recovered: ih_recovered, backup: "", error: "import would exceed the " + to_text(MAX_STATE_FILE_BYTES) + " byte history limit"}
    end
    set ih_written to atomic_write(ih_target, ih_plan.content, "history")
    if ih_written.ok is no then
        release_lock(ih_lock_path, ih_pid)
        give back {ok: no, imported: 0, invalid: ih_parsed.invalid, total: ih_parsed.total, existing: ih_existing_count, count: ih_existing_count, dropped: 0, limit: ih_wanted_limit, source: ih_source, target: ih_target, recovered: ih_recovered, backup: "", error: ih_written.error}
    end
    release_lock(ih_lock_path, ih_pid)
    set ih_dropped to ih_existing_count + length(ih_parsed.entries) - length(ih_plan.entries)
    if ih_dropped < 0 then
        set ih_dropped to 0
    end
    give back {ok: yes, imported: length(ih_parsed.entries), invalid: ih_parsed.invalid, total: ih_parsed.total, existing: ih_existing_count, count: length(ih_plan.entries), dropped: ih_dropped, limit: ih_wanted_limit, source: ih_source, target: ih_target, recovered: ih_recovered, backup: ih_written.backup, error: nothing}
end
to flaky_names(fn_entries)
    set fn_seen to as_map_new()
    set fn_names to []
    if is_list(fn_entries) is no then
        give back fn_names
    end
    for each fn_entry in fn_entries
        set fn_requests to as_record_get(fn_entry, "requests", [])
        set fn_run to as_map_new()
        if is_list(fn_requests) then
            for each fn_request in fn_requests
                set fn_name to as_text(as_record_get(fn_request, "name", ""))
                if fn_name is not "" then
                    set fn_current to as_map_get(fn_run, fn_name, {passed: no, failed: no})
                    if as_record_get(fn_request, "ok", no) is yes then
                        set fn_current.passed to yes
                    else
                        set fn_current.failed to yes
                    end
                    set fn_run to as_map_put(fn_run, fn_name, fn_current)
                end
            end
        end
        for each fn_pair in fn_run.entries
            set fn_flags to fn_pair[1]
            set fn_totals to as_map_get(fn_seen, fn_pair[0], {passed_runs: 0, failed_runs: 0})
            if as_record_get(fn_flags, "failed", no) is yes then
                set fn_totals.failed_runs to fn_totals.failed_runs + 1
            else if as_record_get(fn_flags, "passed", no) is yes then
                set fn_totals.passed_runs to fn_totals.passed_runs + 1
            end
            set fn_seen to as_map_put(fn_seen, fn_pair[0], fn_totals)
        end
    end
    for each fn_pair in fn_seen.entries
        set fn_totals to fn_pair[1]
        if as_record_get(fn_totals, "passed_runs", 0) > 0 and as_record_get(fn_totals, "failed_runs", 0) > 0 then
            append("fn_names", fn_pair[0])
        end
    end
    give back sort(fn_names)
end
to history_summary(hs_entries)
    set hs_runs to 0
    set hs_passed to 0
    set hs_failed to 0
    set hs_regressed to 0
    set hs_dry_runs to 0
    set hs_attempts to 0
    set hs_retried to 0
    set hs_first_epoch to -1
    set hs_latest to nothing
    set hs_latest_epoch to -1
    set hs_entries_safe to []
    if is_list(hs_entries) then
        set hs_entries_safe to hs_entries
    end
    for each hs_entry in hs_entries_safe
        set hs_runs to hs_runs + 1
        if as_record_get(hs_entry, "ok", no) is yes then
            set hs_passed to hs_passed + 1
        else
            set hs_failed to hs_failed + 1
        end
        if as_record_get(hs_entry, "regressed", no) is yes then
            set hs_regressed to hs_regressed + 1
        end
        if as_record_get(hs_entry, "dry_run", no) is yes then
            set hs_dry_runs to hs_dry_runs + 1
        end
        set hs_entry_requests to as_record_get(hs_entry, "requests", [])
        if is_list(hs_entry_requests) then
            for each hs_request in hs_entry_requests
                set hs_request_attempts to as_number_or(as_record_get(hs_request, "attempts", 1), 1)
                if hs_request_attempts < 0 then
                    set hs_request_attempts to 0
                end
                set hs_attempts to hs_attempts + hs_request_attempts
                if hs_request_attempts > 1 then
                    set hs_retried to hs_retried + 1
                end
            end
        end
        set hs_epoch to as_number_or(as_record_get(hs_entry, "epoch", -1), -1)
        if hs_epoch >= 0 then
            if hs_first_epoch < 0 or hs_epoch < hs_first_epoch then
                set hs_first_epoch to hs_epoch
            end
        end
        if hs_epoch > hs_latest_epoch then
            set hs_latest_epoch to hs_epoch
            set hs_latest to hs_entry
        end
    end
    set hs_rate to 0
    if hs_runs > 0 then
        set hs_rate to math.round(hs_passed * 1000 / hs_runs) / 10
    end
    set hs_flaky to flaky_names(hs_entries_safe)
    give back {runs: hs_runs, passed_runs: hs_passed, failed_runs: hs_failed, regressed_runs: hs_regressed, dry_runs: hs_dry_runs, total_attempts: hs_attempts, retried_requests: hs_retried, pass_rate: hs_rate, first_epoch: hs_first_epoch, latest_epoch: hs_latest_epoch, flaky_count: length(hs_flaky), latest: hs_latest, flaky: hs_flaky}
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
