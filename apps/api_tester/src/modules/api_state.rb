import ApiFormat
import ApiRequests
constant STATE_VERSION to 1
constant BACKUP_SUFFIX to ".bak"
constant LOCK_SUFFIX to ".lock"
constant DEFAULT_HISTORY_LIMIT to 200
constant MAX_HISTORY_LIMIT to 5000
constant MAX_HISTORY_FILE_LINES to 10000
constant MAX_HISTORY_LINE_BYTES to 65536
constant MAX_STATE_FILE_BYTES to 8388608
constant MAX_HISTORY_READ_BYTES to 8650752
constant MAX_REDACT_DEPTH to 64
constant MAX_REDACT_NODES to 200000
constant MAX_STATE_JSON_DEPTH to 64
constant MAX_STATE_JSON_NODES to 200000
to state_json_parse_safe(sjp_text, sjp_depth, sjp_nodes)
    import ApiRequests
    set sjp_result to ApiRequests.json_parse_safe(sjp_text, sjp_depth, sjp_nodes)
    if sjp_result.ok is no then
        give back {ok: no, value: nothing, error: sjp_result.error}
    end
    give back {ok: yes, value: sjp_result.value, error: nothing}
end
to state_has_key(shk_record, shk_name)
    if is_record(shk_record) is no then
        give back no
    end
    for each shk_key in keys(shk_record)
        if shk_key is shk_name then
            give back yes
        end
    end
    give back no
end
to record_has_key(shk_record, shk_name)
    give back state_has_key(shk_record, shk_name)
end
to state_field(shk_record, shk_name, shk_fallback)
    if is_record(shk_record) is no then
        give back shk_fallback
    end
    for each shk_key in keys(shk_record)
        if shk_key is shk_name then
            give back collections.field(shk_record, shk_key)
        end
    end
    give back shk_fallback
end
to is_finite_number(ifn_value)
    if is_number(ifn_value) is no then
        give back no
    end
    if ifn_value is not ifn_value then
        give back no
    end
    if ifn_value - ifn_value is not 0 then
        give back no
    end
    give back yes
end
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
    if is_finite_number(als_start) is no or is_finite_number(als_count) is no then
        give back als_out
    end
    if math.floor(als_start) is not als_start or math.floor(als_count) is not als_count then
        give back als_out
    end
    if als_count <= 0 then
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
        if is_finite_number(ano_value) is yes then
            give back ano_value
        end
        give back ano_fallback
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
    if is_finite_number(ano_parsed) is no then
        give back ano_fallback
    end
    give back ano_parsed
end
to as_nonnegative(an_value)
    if is_finite_number(an_value) is no then
        give back 0
    end
    if an_value < 0 then
        give back 0
    end
    give back an_value
end
to as_clamp(ac_value, ac_low, ac_high)
    if is_finite_number(ac_value) is no then
        if is_finite_number(ac_low) then
            give back ac_low
        end
        give back 0
    end
    if is_finite_number(ac_low) then
        if ac_value < ac_low then
            give back ac_low
        end
    end
    if is_finite_number(ac_high) then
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
to path_real_or_empty(pre_path)
    if is_text(pre_path) is no then
        give back ""
    end
    if trim(pre_path) is "" then
        give back ""
    end
    try
        set pre_real to path.realpath(pre_path)
        if pre_real is not nothing then
            give back to_text(pre_real)
        end
    catch pre_error
        give back ""
    end
    give back ""
end
to path_lstat_or_nothing(pln_path)
    if is_text(pln_path) is no then
        give back nothing
    end
    if trim(pln_path) is "" then
        give back nothing
    end
    try
        set pln_stat to path.lstat(pln_path)
        if is_record(pln_stat) then
            give back pln_stat
        end
    catch pln_error
        give back nothing
    end
    give back nothing
end
to path_lstat_checked(plc_path, plc_label)
    if is_text(plc_path) is no then
        give back {ok: no, exists: no, stat: nothing, missing: yes, error: "no " + as_text(plc_label) + " path given"}
    end
    if trim(plc_path) is "" then
        give back {ok: no, exists: no, stat: nothing, missing: yes, error: "no " + as_text(plc_label) + " path given"}
    end
    try
        set plc_stat to path.lstat(plc_path)
        if is_record(plc_stat) then
            give back {ok: yes, exists: yes, stat: plc_stat, missing: no, error: nothing}
        end
        give back {ok: no, exists: no, stat: nothing, missing: no, error: "cannot inspect " + as_text(plc_label) + " metadata"}
    catch error of Error plc_error
        set plc_msg to as_text(plc_error.message)
        set plc_lower to lowercase(plc_msg)
        if contains(plc_lower, "no such file") or contains(plc_lower, "os error 2") then
            give back {ok: yes, exists: no, stat: nothing, missing: yes, error: nothing}
        end
        give back {ok: no, exists: no, stat: nothing, missing: no, error: "cannot inspect " + as_text(plc_label) + ": " + plc_msg}
    end
end
to path_parent_canonical(ppc_path)
    set ppc_parent to nothing
    set ppc_name to nothing
    try
        set ppc_parent to path.parent(ppc_path)
        set ppc_name to path.filename(ppc_path)
    catch ppc_error
        give back ""
    end
    if ppc_parent is nothing or ppc_name is nothing then
        give back ""
    end
    set ppc_parent_text to to_text(ppc_parent)
    set ppc_parent_real to path_real_or_empty(ppc_parent_text)
    if ppc_parent_real is "" then
        set ppc_parent_real to normalize_path(ppc_parent_text)
    end
    if ends_with(ppc_parent_real, "/") is yes and ppc_parent_real is not "/" then
        set ppc_parent_real to text.slice(ppc_parent_real, 0, length(ppc_parent_real) - 1)
    end
    if ppc_parent_real is "/" then
        give back "/" + to_text(ppc_name)
    end
    give back ppc_parent_real + "/" + to_text(ppc_name)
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
    if normalize_path(pa_left_text) is normalize_path(pa_right_text) then
        give back yes
    end
    try
        if path.same_file(pa_left_text, pa_right_text) is yes then
            give back yes
        end
    catch pa_same_error
    end
    set pa_left_real to path_real_or_empty(pa_left_text)
    set pa_right_real to path_real_or_empty(pa_right_text)
    if pa_left_real is not "" and pa_right_real is not "" and pa_left_real is pa_right_real then
        give back yes
    end
    set pa_left_parent to path_parent_canonical(pa_left_text)
    set pa_right_parent to path_parent_canonical(pa_right_text)
    if pa_left_parent is not "" and pa_right_parent is not "" and pa_left_parent is pa_right_parent then
        give back yes
    end
    give back no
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
to constant_time_equal(cte_left, cte_right)
    if is_text(cte_left) is no or is_text(cte_right) is no then
        give back no
    end
    set cte_lbytes to bytes.from_text(cte_left)
    set cte_rbytes to bytes.from_text(cte_right)
    set cte_llen to length(cte_lbytes)
    set cte_rlen to length(cte_rbytes)
    set cte_max to cte_llen
    if cte_rlen > cte_max then
        set cte_max to cte_rlen
    end
    set cte_diff to cte_llen - cte_rlen
    if cte_diff < 0 then
        set cte_diff to -cte_diff
    end
    set cte_i to 0
    while cte_i < cte_max
        set cte_lb to 0
        if cte_i < cte_llen then
            set cte_lb to cte_lbytes[cte_i]
        end
        set cte_rb to 0
        if cte_i < cte_rlen then
            set cte_rb to cte_rbytes[cte_i]
        end
        set cte_delta to cte_lb - cte_rb
        set cte_diff to cte_diff + cte_delta * cte_delta
        set cte_i to cte_i + 1
    end
    give back cte_diff is 0
end
to unique_sidecar(us_base, us_content)
    set us_now to time.now()
    set us_digest to hash_sha256(us_base + "\n" + us_content + "\n" + to_text(us_now.seconds) + "\n" + to_text(us_now.nanoseconds) + "\n" + to_text(current_pid()) + "\n" + to_text(random()))
    set us_token to text.slice(us_digest, 0, 24)
    set us_attempt to 0
    while us_attempt < 128
        set us_suffix to us_token
        if us_attempt > 0 then
            set us_suffix to us_token + "." + to_text(us_attempt)
        end
        set us_candidate to us_base + "." + us_suffix
        set us_stat to path_lstat_or_nothing(us_candidate)
        if us_stat is nothing then
            give back us_candidate
        end
        set us_attempt to us_attempt + 1
    end
    give back ""
end
to write_exclusive_sidecar(wes_base, wes_content)
    import ApiRequests
    set wes_parents to ApiRequests.path_parents_safe(wes_base, "temporary file")
    if wes_parents.ok is no then
        give back {ok: no, path: "", error: wes_parents.error}
    end
    set wes_content_text to as_text(wes_content)
    set wes_now to time.now()
    set wes_seed to hash_sha256(wes_base + "\n" + wes_content_text + "\n" + to_text(wes_now.seconds) + "\n" + to_text(wes_now.nanoseconds) + "\n" + to_text(current_pid()) + "\n" + to_text(random()))
    set wes_token to text.slice(wes_seed, 0, 24)
    set wes_attempt to 0
    while wes_attempt < 128
        set wes_suffix to wes_token
        if wes_attempt > 0 then
            set wes_suffix to wes_token + "." + to_text(wes_attempt)
        end
        set wes_candidate to wes_base + "." + wes_suffix
        set wes_created to no
        try
            if files.create_exclusive(wes_candidate, wes_content_text) is yes then
                set wes_created to yes
            end
        catch wes_create_error
            set wes_created to no
        end
        if wes_created is yes then
            set wes_stat to path_lstat_or_nothing(wes_candidate)
            if wes_stat is not nothing then
                if wes_stat.is_symlink is not yes and wes_stat.kind is "file" then
                    give back {ok: yes, path: wes_candidate, error: nothing}
                end
            end
            as_remove_quiet(wes_candidate)
            give back {ok: no, path: "", error: "temporary file verification failed: " + wes_candidate}
        end
        set wes_attempt to wes_attempt + 1
    end
    give back {ok: no, path: "", error: "cannot choose a unique temporary path for " + wes_base}
end
to file_is_safe_regular(fsr_path)
    import ApiRequests
    if is_text(fsr_path) is no then
        give back {ok: yes, exists: no, stat: nothing, error: nothing}
    end
    if trim(fsr_path) is "" then
        give back {ok: yes, exists: no, stat: nothing, error: nothing}
    end
    set fsr_parents to ApiRequests.path_parents_safe(fsr_path, "file")
    if fsr_parents.ok is no then
        give back {ok: no, exists: no, stat: nothing, error: fsr_parents.error}
    end
    set fsr_checked to path_lstat_checked(fsr_path, "file")
    if fsr_checked.ok is no then
        give back {ok: no, exists: no, stat: nothing, error: fsr_checked.error}
    end
    if fsr_checked.exists is no then
        give back {ok: yes, exists: no, stat: nothing, error: nothing}
    end
    set fsr_stat to fsr_checked.stat
    if fsr_stat.is_symlink is yes or fsr_stat.kind is "symlink" then
        give back {ok: no, exists: yes, stat: fsr_stat, error: "refusing symbolic link path: " + fsr_path}
    end
    if fsr_stat.kind is not "file" then
        give back {ok: no, exists: yes, stat: fsr_stat, error: "refusing non-regular file path: " + fsr_path}
    end
    if is_finite_number(fsr_stat.size) is no or fsr_stat.size < 0 then
        give back {ok: no, exists: yes, stat: fsr_stat, error: "cannot verify file size: " + fsr_path}
    end
    give back {ok: yes, exists: yes, stat: fsr_stat, error: nothing}
end
to read_text_file_limited(rtl_path, rtl_limit)
    import ApiRequests
    if is_text(rtl_path) is no then
        give back {ok: no, text: "", error: "no file path given"}
    end
    if trim(rtl_path) is "" then
        give back {ok: no, text: "", error: "no file path given"}
    end
    set rtl_wanted_limit to MAX_STATE_FILE_BYTES
    if is_number(rtl_limit) then
        if is_finite_number(rtl_limit) is yes and rtl_limit >= 0 then
            set rtl_wanted_limit to math.floor(rtl_limit)
        end
    end
    set rtl_loaded to ApiRequests.read_regular_file_limited(rtl_path, rtl_wanted_limit, "file")
    if rtl_loaded.ok is yes then
        give back {ok: yes, text: rtl_loaded.text, error: nothing}
    end
    set rtl_error to as_text(rtl_loaded.error)
    set rtl_lower to lowercase(rtl_error)
    if contains(rtl_lower, "symbolic link") then
        give back {ok: no, text: "", error: "refusing symbolic link path: " + rtl_path}
    end
    if contains(rtl_lower, "non-regular") then
        give back {ok: no, text: "", error: "refusing non-regular file path: " + rtl_path}
    end
    if rtl_loaded.missing is yes or contains(rtl_lower, "not found") then
        give back {ok: no, text: "", error: "file not found: " + rtl_path}
    end
    if contains(rtl_lower, "too large") then
        give back {ok: no, text: "", error: "file is too large: " + rtl_path}
    end
    if starts_with(rtl_lower, "cannot read") then
        give back {ok: no, text: "", error: rtl_error}
    end
    give back {ok: no, text: "", error: rtl_error}
end
to restore_file_exclusive(rfe_path, rfe_source)
    if is_text(rfe_path) is no or is_text(rfe_source) is no then
        give back no
    end
    set rfe_safe to file_is_safe_regular(rfe_source)
    import ApiRequests
    if rfe_safe.ok is no or rfe_safe.exists is no then
        give back no
    end
    set rfe_loaded to read_text_file_limited(rfe_source, MAX_STATE_FILE_BYTES * 2)
    if rfe_loaded.ok is no then
        give back no
    end
    if path_lstat_or_nothing(rfe_path) is not nothing then
        give back no
    end
    set rfe_created to no
    try
        if files.create_exclusive(rfe_path, rfe_loaded.text) is yes then
            set rfe_created to yes
        end
    catch rfe_error
        set rfe_created to no
    end
    if rfe_created is no then
        give back no
    end
    set rfe_check to file_is_safe_regular(rfe_path)
    if rfe_check.ok is no or rfe_check.exists is no then
        give back no
    end
    set rfe_after to read_text_file_limited(rfe_path, MAX_STATE_FILE_BYTES * 2)
    if rfe_after.ok is no or constant_time_equal(rfe_after.text, rfe_loaded.text) is no then
        set rfe_still to read_text_file_limited(rfe_path, MAX_STATE_FILE_BYTES * 2)
        if rfe_still.ok is yes and constant_time_equal(rfe_still.text, rfe_loaded.text) is yes then
            as_remove_quiet(rfe_path)
        end
        give back no
    end
    as_remove_quiet(rfe_source)
    give back yes
end
to atomic_write(aw_path, aw_content, aw_label)
    import ApiRequests
    if is_text(aw_path) is no then
        give back {ok: no, path: "", backup: "", error: "no " + as_text(aw_label) + " path given"}
    end
    if trim(aw_path) is "" then
        give back {ok: no, path: "", backup: "", error: "no " + as_text(aw_label) + " path given"}
    end
    set aw_parents to ApiRequests.path_parents_safe(aw_path, aw_label)
    if aw_parents.ok is no then
        give back {ok: no, path: aw_path, backup: "", error: aw_parents.error}
    end
    set aw_text to as_text(aw_content)
    set aw_backup to aw_path + BACKUP_SUFFIX
    set aw_expected_bytes to length(bytes.from_text(aw_text))
    if aw_expected_bytes > MAX_STATE_FILE_BYTES then
        give back {ok: no, path: aw_path, backup: "", error: as_text(aw_label) + " is too large: " + to_text(aw_expected_bytes) + " bytes (max " + to_text(MAX_STATE_FILE_BYTES) + ")"}
    end
    set aw_check to file_is_safe_regular(aw_path)
    if aw_check.ok is no then
        give back {ok: no, path: aw_path, backup: "", error: aw_check.error}
    end
    set aw_backup_check to file_is_safe_regular(aw_backup)
    if aw_backup_check.ok is no then
        give back {ok: no, path: aw_path, backup: "", error: aw_backup_check.error}
    end
    set aw_old_dest to ""
    set aw_old_backup to ""
    set aw_backup_ready to no
    try
        if aw_check.exists is yes then
            if aw_check.stat.size > MAX_STATE_FILE_BYTES * 2 then
                give back {ok: no, path: aw_path, backup: "", error: "existing " + as_text(aw_label) + " file is too large to back up: " + aw_path}
            end
            set aw_current_loaded to read_text_file_limited(aw_path, MAX_STATE_FILE_BYTES * 2)
            if aw_current_loaded.ok is no then
                give back {ok: no, path: aw_path, backup: "", error: "existing " + as_text(aw_label) + " file changed before backup: " + aw_path}
            end
            set aw_current to aw_current_loaded.text
            set aw_current_bytes to length(bytes.from_text(aw_current))
            if aw_backup_check.exists is yes then
                set aw_old_backup_stage to write_exclusive_sidecar(aw_backup + ".old", "")
                if aw_old_backup_stage.ok is no then
                    give back {ok: no, path: aw_path, backup: "", error: aw_old_backup_stage.error}
                end
                set aw_old_backup to aw_old_backup_stage.path
                set aw_backup_recheck to file_is_safe_regular(aw_backup)
                if aw_backup_recheck.ok is no or aw_backup_recheck.exists is no then
                    as_remove_quiet(aw_old_backup)
                    set aw_old_backup to ""
                    give back {ok: no, path: aw_path, backup: "", error: "backup changed before write: " + aw_backup}
                end
                files.rename(aw_backup, aw_old_backup)
            end
            set aw_backup_created to no
            try
                if files.create_exclusive(aw_backup, aw_current) is yes then
                    set aw_backup_created to yes
                end
            catch aw_backup_error
                set aw_backup_created to no
            end
            if aw_backup_created is no then
                if aw_old_backup is not "" then
                    if restore_file_exclusive(aw_backup, aw_old_backup) is yes then
                        set aw_old_backup to ""
                    end
                end
                give back {ok: no, path: aw_path, backup: "", error: "backup changed before write; refusing to overwrite: " + aw_backup}
            end
            set aw_backup_final to file_is_safe_regular(aw_backup)
            if aw_backup_final.ok is no then
                give back {ok: no, path: aw_path, backup: "", error: "backup changed during write: " + aw_backup}
            end
            if aw_backup_final.exists is no then
                give back {ok: no, path: aw_path, backup: "", error: "backup changed during write: " + aw_backup}
            end
            if aw_backup_final.stat.size is not aw_current_bytes then
                give back {ok: no, path: aw_path, backup: "", error: "backup changed during write: " + aw_backup}
            end
            set aw_backup_ready to yes
            set aw_old_dest_stage to write_exclusive_sidecar(aw_path + ".old", "")
            if aw_old_dest_stage.ok is no then
                give back {ok: no, path: aw_path, backup: "", error: aw_old_dest_stage.error}
            end
            set aw_old_dest to aw_old_dest_stage.path
            set aw_dest_recheck to file_is_safe_regular(aw_path)
            if aw_dest_recheck.ok is no then
                as_remove_quiet(aw_old_dest)
                set aw_old_dest to ""
                give back {ok: no, path: aw_path, backup: "", error: as_text(aw_label) + " destination changed before write: " + aw_path}
            end
            if aw_dest_recheck.exists is no then
                as_remove_quiet(aw_old_dest)
                set aw_old_dest to ""
                give back {ok: no, path: aw_path, backup: "", error: as_text(aw_label) + " destination changed before write: " + aw_path}
            end
            if aw_dest_recheck.stat.size is not aw_check.stat.size then
                as_remove_quiet(aw_old_dest)
                set aw_old_dest to ""
                give back {ok: no, path: aw_path, backup: "", error: as_text(aw_label) + " destination changed before write: " + aw_path}
            end
            files.rename(aw_path, aw_old_dest)
            set aw_dest_created to no
            try
                if files.create_exclusive(aw_path, aw_text) is yes then
                    set aw_dest_created to yes
                end
            catch aw_dest_error
                set aw_dest_created to no
            end
            if aw_dest_created is no then
                if restore_file_exclusive(aw_path, aw_old_dest) is yes then
                    set aw_old_dest to ""
                end
                give back {ok: no, path: aw_path, backup: "", error: as_text(aw_label) + " destination changed before write: " + aw_path}
            end
        else
            set aw_dest_created to no
            try
                if files.create_exclusive(aw_path, aw_text) is yes then
                    set aw_dest_created to yes
                end
            catch aw_create_error
                set aw_dest_created to no
            end
            if aw_dest_created is no then
                give back {ok: no, path: aw_path, backup: "", error: as_text(aw_label) + " destination changed before write: " + aw_path}
            end
        end
        set aw_final_check to file_is_safe_regular(aw_path)
        set aw_final_bad to no
        if aw_final_check.ok is no then
            set aw_final_bad to yes
        else if aw_final_check.exists is no then
            set aw_final_bad to yes
        else if aw_final_check.stat.size is not aw_expected_bytes then
            set aw_final_bad to yes
        end
        if aw_final_bad is yes then
            if aw_old_dest is not "" then
                set aw_new_loaded to read_text_file_limited(aw_path, MAX_STATE_FILE_BYTES * 2)
                if aw_new_loaded.ok is yes and constant_time_equal(aw_new_loaded.text, aw_text) is yes then
                    as_remove_quiet(aw_path)
                    if restore_file_exclusive(aw_path, aw_old_dest) is yes then
                        set aw_old_dest to ""
                    end
                end
            end
            give back {ok: no, path: aw_path, backup: "", error: as_text(aw_label) + " changed during write: " + aw_path}
        end
        if aw_old_dest is not "" then
            as_remove_quiet(aw_old_dest)
            set aw_old_dest to ""
        end
        if aw_backup_ready is yes and aw_old_backup is not "" then
            as_remove_quiet(aw_old_backup)
            set aw_old_backup to ""
        end
    catch error of Error aw_problem
        if aw_old_dest is not "" then
            if path_lstat_or_nothing(aw_path) is nothing then
                if restore_file_exclusive(aw_path, aw_old_dest) is yes then
                    set aw_old_dest to ""
                end
            end
        end
        if aw_old_backup is not "" then
            if aw_backup_ready is no then
                if restore_file_exclusive(aw_backup, aw_old_backup) is yes then
                    set aw_old_backup to ""
                end
            end
        end
        give back {ok: no, path: aw_path, backup: "", error: "cannot write " + as_text(aw_label) + " " + aw_path + ": " + as_text(aw_problem.message)}
    end
    give back {ok: yes, path: aw_path, backup: aw_backup, error: nothing}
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
constant MAX_REPORT_DEPTH to 64
constant MAX_REPORT_NODES to 200000
to validate_report_depth(vrd_value, vrd_depth)
    set vrd_tasks to collections.deque()
    set vrd_tasks to collections.push_right(vrd_tasks, {value: vrd_value, depth: vrd_depth})
    set vrd_count to 0
    while length(vrd_tasks) > 0
        set vrd_pop to collections.pop_right(vrd_tasks)
        set vrd_tasks to vrd_pop.deque
        set vrd_task to vrd_pop.value
        if vrd_task.depth > MAX_REPORT_DEPTH then
            give back {ok: no, error: "report nesting is too deep"}
        end
        if vrd_count >= MAX_REPORT_NODES then
            give back {ok: no, error: "report contains too many values"}
        end
        set vrd_count to vrd_count + 1
        set vrd_val to vrd_task.value
        if is_record(vrd_val) then
            set vrd_keys to keys(vrd_val)
            for each vrd_key in vrd_keys
                set vrd_tasks to collections.push_right(vrd_tasks, {value: collections.field(vrd_val, vrd_key), depth: vrd_task.depth + 1})
            end
        else if is_list(vrd_val) then
            for each vrd_item in vrd_val
                set vrd_tasks to collections.push_right(vrd_tasks, {value: vrd_item, depth: vrd_task.depth + 1})
            end
        end
    end
    give back {ok: yes, error: nothing}
end
to validate_report_text_field(vrt_record, vrt_name, vrt_label, vrt_allow_nothing)
    if state_has_key(vrt_record, vrt_name) is no then
        give back {ok: yes, error: nothing}
    end
    set vrt_value to state_field(vrt_record, vrt_name, nothing)
    if vrt_allow_nothing is yes and vrt_value is nothing then
        give back {ok: yes, error: nothing}
    end
    if is_text(vrt_value) is no then
        give back {ok: no, error: vrt_label + " must be text"}
    end
    give back {ok: yes, error: nothing}
end
to validate_report_bool_field(vrb_record, vrb_name, vrb_label, vrb_allow_nothing)
    if state_has_key(vrb_record, vrb_name) is no then
        give back {ok: yes, error: nothing}
    end
    set vrb_value to state_field(vrb_record, vrb_name, nothing)
    if vrb_allow_nothing is yes and vrb_value is nothing then
        give back {ok: yes, error: nothing}
    end
    if vrb_value is not yes and vrb_value is not no then
        give back {ok: no, error: vrb_label + " must be a boolean"}
    end
    give back {ok: yes, error: nothing}
end
to validate_report_count_field(vrc_record, vrc_name, vrc_label)
    if state_has_key(vrc_record, vrc_name) is no then
        give back {ok: yes, error: nothing}
    end
    set vrc_value to state_field(vrc_record, vrc_name, nothing)
    if is_finite_number(vrc_value) is no then
        give back {ok: no, error: vrc_label + " must be a finite number"}
    end
    if vrc_value < 0 then
        give back {ok: no, error: vrc_label + " must not be negative"}
    end
    give back {ok: yes, error: nothing}
end
to validate_report_fields(vrf_record, vrf_label)
    if is_record(vrf_record) is no then
        give back {ok: no, error: vrf_label + " must be an object"}
    end
    set vrf_text_names to ["name", "id", "key", "method", "url", "body", "error", "message", "path", "operator"]
    for each vrf_name in vrf_text_names
        set vrf_check to validate_report_text_field(vrf_record, vrf_name, vrf_label + " " + vrf_name, yes)
        if vrf_check.ok is no then
            give back vrf_check
        end
    end
    set vrf_bool_names to ["ok", "retried", "truncated", "skipped", "regressed", "changed", "dry_run", "empty", "fail_empty", "prefiltered"]
    for each vrf_name in vrf_bool_names
        set vrf_check to validate_report_bool_field(vrf_record, vrf_name, vrf_label + " " + vrf_name, yes)
        if vrf_check.ok is no then
            give back vrf_check
        end
    end
    for each vrf_name in ["passed", "failed"]
        if state_has_key(vrf_record, vrf_name) then
            set vrf_value to state_field(vrf_record, vrf_name, nothing)
            if vrf_value is not yes and vrf_value is not no then
                set vrf_count_check to validate_report_count_field(vrf_record, vrf_name, vrf_label + " " + vrf_name)
                if vrf_count_check.ok is no then
                    give back vrf_count_check
                end
            end
        end
    end
    set vrf_count_names to ["attempts", "retries", "retry_delay", "total_requests", "selected_requests", "passed_requests", "failed_requests", "skipped_requests", "not_run", "filtered_out", "limited_out", "scanned", "total_assertions", "passed_assertions", "failed_assertions", "retries_used", "batches", "concurrency", "max_failures", "unchanged", "original_bytes", "kept_bytes", "limit_bytes", "epoch", "version", "total_entries", "summarized_entries", "limit"]
    for each vrf_name in vrf_count_names
        set vrf_skip to no
        if (vrf_name is "retries" or vrf_name is "retry_delay") and state_has_key(vrf_record, vrf_name) then
            set vrf_nullable to state_field(vrf_record, vrf_name, nothing)
            if vrf_nullable is nothing then
                set vrf_skip to yes
            end
        end
        if vrf_skip is no then
            set vrf_check to validate_report_count_field(vrf_record, vrf_name, vrf_label + " " + vrf_name)
            if vrf_check.ok is no then
                give back vrf_check
            end
        end
    end
    give back {ok: yes, error: nothing}
end
to validate_status_entries(vse_list, vse_label)
    if is_list(vse_list) is no then
        give back {ok: no, error: vse_label + " must be a list"}
    end
    set vse_index to 0
    for each vse_item in vse_list
        if is_record(vse_item) is no then
            give back {ok: no, error: vse_label + " " + to_text(vse_index + 1) + " must be an object"}
        end
        set vse_check to validate_report_fields(vse_item, vse_label + " " + to_text(vse_index + 1))
        if vse_check.ok is no then
            give back vse_check
        end
        set vse_index to vse_index + 1
    end
    give back {ok: yes, error: nothing}
end
to validate_report_assertion(vra_assertion, vra_label)
    if is_record(vra_assertion) is no then
        give back {ok: no, error: vra_label + " must be an object"}
    end
    set vra_fields to validate_report_fields(vra_assertion, vra_label)
    if vra_fields.ok is no then
        give back vra_fields
    end
    give back {ok: yes, error: nothing}
end
to validate_report_entry(vre_entry, vre_label)
    if is_record(vre_entry) is no then
        give back {ok: no, error: vre_label + " must be an object"}
    end
    set vre_fields to validate_report_fields(vre_entry, vre_label)
    if vre_fields.ok is no then
        give back vre_fields
    end
    if state_has_key(vre_entry, "request") then
        set vre_request to state_field(vre_entry, "request", nothing)
        if vre_request is not nothing then
            if is_record(vre_request) is no then
                give back {ok: no, error: vre_label + " request must be an object"}
            end
            set vre_req_fields to validate_report_fields(vre_request, vre_label + " request")
            if vre_req_fields.ok is no then
                give back vre_req_fields
            end
        end
    end
    if state_has_key(vre_entry, "response") then
        set vre_response to state_field(vre_entry, "response", nothing)
        if vre_response is not nothing then
            if is_record(vre_response) is no then
                give back {ok: no, error: vre_label + " response must be an object"}
            end
            set vre_resp_fields to validate_report_fields(vre_response, vre_label + " response")
            if vre_resp_fields.ok is no then
                give back vre_resp_fields
            end
            if state_has_key(vre_response, "retry_errors") then
                set vre_errors to state_field(vre_response, "retry_errors", nothing)
                if vre_errors is not nothing then
                    if is_list(vre_errors) is no then
                        give back {ok: no, error: vre_label + " response retry_errors must be a list"}
                    end
                    for each vre_error in vre_errors
                        if is_text(vre_error) is no then
                            give back {ok: no, error: vre_label + " response retry_errors must contain text"}
                        end
                    end
                end
            end
        end
    end
    if state_has_key(vre_entry, "assertions") then
        set vre_assertions to state_field(vre_entry, "assertions", nothing)
        if vre_assertions is not nothing then
            if is_list(vre_assertions) is no then
                give back {ok: no, error: vre_label + " assertions must be a list"}
            end
            set vre_ai to 0
            for each vre_assertion in vre_assertions
                set vre_acheck to validate_report_assertion(vre_assertion, vre_label + " assertion " + to_text(vre_ai + 1))
                if vre_acheck.ok is no then
                    give back vre_acheck
                end
                set vre_ai to vre_ai + 1
            end
        end
    end
    if state_has_key(vre_entry, "request") then
        set vre_request2 to state_field(vre_entry, "request", nothing)
        if is_record(vre_request2) then
            if state_has_key(vre_request2, "assertions") then
                set vre_ra to state_field(vre_request2, "assertions", nothing)
                if vre_ra is not nothing then
                    if is_list(vre_ra) is no then
                        give back {ok: no, error: vre_label + " request assertions must be a list"}
                    end
                    set vre_rai to 0
                    for each vre_ra_item in vre_ra
                        set vre_ra_check to validate_report_assertion(vre_ra_item, vre_label + " request assertion " + to_text(vre_rai + 1))
                        if vre_ra_check.ok is no then
                            give back vre_ra_check
                        end
                        set vre_rai to vre_rai + 1
                    end
                end
            end
            if state_has_key(vre_request2, "tags") then
                set vre_rt to state_field(vre_request2, "tags", nothing)
                if vre_rt is not nothing then
                    if is_list(vre_rt) is no then
                        give back {ok: no, error: vre_label + " request tags must be a list"}
                    end
                    for each vre_tag in vre_rt
                        if is_text(vre_tag) is no then
                            give back {ok: no, error: vre_label + " request tags must contain text"}
                        end
                    end
                end
            end
        end
    end
    if state_has_key(vre_entry, "retry_errors") then
        set vre_entry_errors to state_field(vre_entry, "retry_errors", nothing)
        if vre_entry_errors is not nothing then
            if is_list(vre_entry_errors) is no then
                give back {ok: no, error: vre_label + " retry_errors must be a list"}
            end
            for each vre_entry_error in vre_entry_errors
                if is_text(vre_entry_error) is no then
                    give back {ok: no, error: vre_label + " retry_errors must contain text"}
                end
            end
        end
    end
    give back {ok: yes, error: nothing}
end
to validate_report_structure(vr_report)
    if is_record(vr_report) is no then
        give back {ok: no, error: "report is not a JSON object"}
    end
    set vr_depth to validate_report_depth(vr_report, 0)
    if vr_depth.ok is no then
        give back vr_depth
    end
    if is_text(as_record_get(vr_report, "name", "")) is no then
        give back {ok: no, error: "report name must be text"}
    end
    set vr_ok to as_record_get(vr_report, "ok", yes)
    if vr_ok is not yes and vr_ok is not no then
        give back {ok: no, error: "report ok must be a boolean"}
    end
    set vr_fields to validate_report_fields(vr_report, "report")
    if vr_fields.ok is no then
        give back vr_fields
    end
    set vr_requests to as_record_get(vr_report, "requests", [])
    if is_list(vr_requests) is no then
        give back {ok: no, error: "report requests must be a list"}
    end
    set vr_index to 0
    for each vr_entry in vr_requests
        set vr_entry_check to validate_report_entry(vr_entry, "report request " + to_text(vr_index + 1))
        if vr_entry_check.ok is no then
            give back vr_entry_check
        end
        set vr_index to vr_index + 1
    end
    if state_has_key(vr_report, "comparison") then
        set vr_comparison to state_field(vr_report, "comparison", nothing)
        if vr_comparison is not nothing then
            if is_record(vr_comparison) is no then
                give back {ok: no, error: "report comparison must be an object"}
            end
            set vr_cfields to validate_report_fields(vr_comparison, "report comparison")
            if vr_cfields.ok is no then
                give back vr_cfields
            end
            for each vr_cname in ["regressions", "fixed", "new", "removed"]
                if state_has_key(vr_comparison, vr_cname) then
                    set vr_clist to state_field(vr_comparison, vr_cname, [])
                    set vr_ccheck to validate_status_entries(vr_clist, "report comparison " + vr_cname)
                    if vr_ccheck.ok is no then
                        give back vr_ccheck
                    end
                end
            end
        end
    end
    give back {ok: yes, error: nothing}
end
to load_report(lr_path)
    set lr_loaded to read_text_file(lr_path)
    if lr_loaded.ok is no then
        give back {ok: no, report: nothing, error: lr_loaded.error}
    end
    set lr_parse to state_json_parse_safe(strip_bom(lr_loaded.text), MAX_STATE_JSON_DEPTH, MAX_STATE_JSON_NODES)
    if lr_parse.ok is no then
        give back {ok: no, report: nothing, error: "cannot parse report JSON: " + as_text(lr_parse.error)}
    end
    set lr_parsed to lr_parse.value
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
    set qt_safe to file_is_safe_regular(qt_path)
    if qt_safe.ok is no then
        give back ""
    end
    if qt_safe.exists is no then
        give back ""
    end
    set qt_stage to write_exclusive_sidecar(qt_path + ".corrupt", "")
    if qt_stage.ok is no then
        give back ""
    end
    set qt_backup to qt_stage.path
    set qt_source_recheck to file_is_safe_regular(qt_path)
    if qt_source_recheck.ok is no then
        as_remove_quiet(qt_backup)
        give back ""
    end
    if qt_source_recheck.exists is no then
        as_remove_quiet(qt_backup)
        give back ""
    end
    if qt_source_recheck.stat.size is not qt_safe.stat.size then
        as_remove_quiet(qt_backup)
        give back ""
    end
    try
        files.rename(qt_path, qt_backup)
    catch qt_error
        as_remove_quiet(qt_backup)
        give back ""
    end
    set qt_after to file_is_safe_regular(qt_backup)
    if qt_after.ok is no or qt_after.exists is no then
        give back ""
    end
    if qt_after.stat.size is not qt_source_recheck.stat.size then
        if restore_file_exclusive(qt_path, qt_backup) is yes then
            give back ""
        end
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
    if is_text(rqv_part) is no then
        give back "REDACTED"
    end
    if rqv_part is "" then
        give back ""
    end
    set rqv_equal to text.index_of(rqv_part, "=")
    if rqv_equal is nothing then
        give back "REDACTED"
    end
    give back text.slice(rqv_part, 0, rqv_equal) + "=REDACTED"
end
to redact_query(rq_query)
    if is_text(rq_query) is no then
        give back ""
    end
    set rq_out to []
    for each rq_part in text.split(rq_query, "&")
        if rq_part is not "" then
            append("rq_out", redact_query_value(rq_part))
        end
    end
    give back join(rq_out, "&")
end
to redact_url_authority_malformed(rum_auth)
    if is_text(rum_auth) is no or rum_auth is "" then
        give back yes
    end
    if starts_with(rum_auth, "[") then
        set rum_close to text.index_of(rum_auth, "]")
        if rum_close is nothing then
            give back yes
        end
        set rum_rest to text.slice(rum_auth, rum_close + 1, length(rum_auth) - rum_close - 1)
        if rum_rest is "" then
            give back no
        end
        if starts_with(rum_rest, ":") is no then
            give back yes
        end
        set rum_port_text to text.slice(rum_rest, 1, length(rum_rest) - 1)
        if regex.is_match(rum_port_text, "^[0-9]{1,5}$") is no then
            give back yes
        end
        set rum_port to as_number_or(rum_port_text, -1)
        if rum_port < 0 or rum_port > 65535 then
            give back yes
        end
        give back no
    end
    set rum_parts to text.split(rum_auth, ":")
    if length(rum_parts) is 1 then
        if regex.is_match(rum_auth, "^[A-Za-z0-9._~-]+$") then
            give back no
        end
        if rum_auth is "localhost" then
            give back no
        end
        give back no
    end
    if length(rum_parts) is not 2 then
        give back yes
    end
    if rum_parts[0] is "" then
        give back yes
    end
    set rum_port_text to rum_parts[1]
    if regex.is_match(rum_port_text, "^[0-9]{1,5}$") is no then
        give back yes
    end
    set rum_port to as_number_or(rum_port_text, -1)
    if rum_port < 0 or rum_port > 65535 then
        give back yes
    end
    give back no
end
to redact_url(ru_url)
    if is_text(ru_url) is no then
        give back ru_url
    end
    set ru_value to text.replace(ru_url, "\\/", "/")
    set ru_prefix to ""
    set ru_start to 0
    set ru_scheme to text.index_of(ru_value, "://")
    if ru_scheme is not nothing then
        set ru_prefix to text.slice(ru_value, 0, ru_scheme + 3)
        set ru_start to ru_scheme + 3
    end
    set ru_body to text.slice(ru_value, ru_start, length(ru_value) - ru_start)
    set ru_body_len to length(ru_body)
    set ru_auth_end to ru_body_len
    set ru_slash to text.index_of(ru_body, "/")
    if ru_slash is not nothing then
        if ru_slash < ru_auth_end then
            set ru_auth_end to ru_slash
        end
    end
    set ru_qmark to text.index_of(ru_body, "?")
    if ru_qmark is not nothing then
        if ru_qmark < ru_auth_end then
            set ru_auth_end to ru_qmark
        end
    end
    set ru_hash to text.index_of(ru_body, "#")
    if ru_hash is not nothing then
        if ru_hash < ru_auth_end then
            set ru_auth_end to ru_hash
        end
    end
    set ru_authority to text.slice(ru_body, 0, ru_auth_end)
    set ru_tail to text.slice(ru_body, ru_auth_end, ru_body_len - ru_auth_end)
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
    // Malformed authorities such as `user:secret` (an intended userinfo
    // whose `@host` was separated by `#` or `?`) must fail closed rather than
    // leaking credential-like text. Valid host:port and bracketed IPv6
    // authorities pass through for normal userinfo/query redaction.
    if redact_url_authority_malformed(ru_authority) is yes then
        if ru_at is nothing then
            if ru_authority is not "" then
                set ru_authority to "REDACTED"
            end
        else if ru_authority is "" then
            set ru_authority to "REDACTED"
        end
    end
    set ru_tail_hash to text.index_of(ru_tail, "#")
    if ru_tail_hash is not nothing then
        set ru_tail to text.slice(ru_tail, 0, ru_tail_hash)
    end
    set ru_query to ""
    set ru_mark to text.index_of(ru_tail, "?")
    if ru_mark is not nothing then
        set ru_query to text.slice(ru_tail, ru_mark + 1, length(ru_tail) - ru_mark - 1)
        set ru_tail to text.slice(ru_tail, 0, ru_mark)
    end
    set ru_out to ru_prefix + ru_authority + ru_tail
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
to redact_codepoint_utf8(rcu_code)
    if is_finite_number(rcu_code) is no then
        give back ""
    end
    set rcu_int to math.floor(rcu_code)
    if rcu_int is not rcu_code then
        give back ""
    end
    set rcu_code to rcu_int
    if rcu_code < 0 or rcu_code > 1114111 then
        give back ""
    end
    if rcu_code >= 55296 and rcu_code <= 57343 then
        give back ""
    end
    if rcu_code < 128 then
        give back bytes.text([rcu_code])
    end
    if rcu_code < 2048 then
        give back bytes.text([192 + math.floor(rcu_code / 64), 128 + rcu_code % 64])
    end
    if rcu_code < 65536 then
        give back bytes.text([224 + math.floor(rcu_code / 4096), 128 + math.floor(rcu_code / 64) % 64, 128 + rcu_code % 64])
    end
    give back bytes.text([240 + math.floor(rcu_code / 262144), 128 + math.floor(rcu_code / 4096) % 64, 128 + math.floor(rcu_code / 64) % 64, 128 + rcu_code % 64])
end
to redact_hex_value(rhv_text)
    if is_text(rhv_text) is no then
        give back -1
    end
    if length(rhv_text) is not 4 then
        give back -1
    end
    set rhv_out to 0
    set rhv_i to 0
    while rhv_i < 4
        set rhv_c to text.slice(rhv_text, rhv_i, 1)
        set rhv_v to -1
        set rhv_digits to "0123456789abcdef"
        set rhv_lower to lowercase(rhv_c)
        set rhv_pos to text.index_of(rhv_digits, rhv_lower)
        if rhv_pos is not nothing then
            set rhv_v to rhv_pos
        end
        if rhv_v < 0 then
            give back -1
        end
        set rhv_out to rhv_out * 16 + rhv_v
        set rhv_i to rhv_i + 1
    end
    give back rhv_out
end
to redact_decode_key_escapes(rdk_raw)
    if is_text(rdk_raw) is no then
        give back ""
    end
    set rdk_out to []
    set rdk_i to 0
    set rdk_n to length(rdk_raw)
    while rdk_i < rdk_n
        set rdk_ch to text.slice(rdk_raw, rdk_i, 1)
        if rdk_ch is "\\" and rdk_i + 1 < rdk_n then
            set rdk_next to text.slice(rdk_raw, rdk_i + 1, 1)
            if rdk_next is "u" and rdk_i + 5 < rdk_n then
                set rdk_code to redact_hex_value(text.slice(rdk_raw, rdk_i + 2, 4))
                if rdk_code >= 0 then
                    append("rdk_out", redact_codepoint_utf8(rdk_code))
                    set rdk_i to rdk_i + 6
                else
                    append("rdk_out", rdk_next)
                    set rdk_i to rdk_i + 2
                end
            else if rdk_next is "n" then
                append("rdk_out", "\n")
                set rdk_i to rdk_i + 2
            else if rdk_next is "r" then
                append("rdk_out", "\r")
                set rdk_i to rdk_i + 2
            else if rdk_next is "t" then
                append("rdk_out", "\t")
                set rdk_i to rdk_i + 2
            else if rdk_next is "b" then
                append("rdk_out", bytes.text([8]))
                set rdk_i to rdk_i + 2
            else if rdk_next is "f" then
                append("rdk_out", bytes.text([12]))
                set rdk_i to rdk_i + 2
            else if rdk_next is "/" then
                append("rdk_out", "/")
                set rdk_i to rdk_i + 2
            else
                append("rdk_out", rdk_next)
                set rdk_i to rdk_i + 2
            end
        else
            append("rdk_out", rdk_ch)
            set rdk_i to rdk_i + 1
        end
    end
    give back join(rdk_out, "")
end
to redact_sensitive_key(rsk_key)
    if is_text(rsk_key) is no then
        give back no
    end
    set rsk_decoded to redact_decode_key_escapes(rsk_key)
    set rsk_norm to lowercase(trim(rsk_decoded))
    set rsk_norm to regex.replace(rsk_norm, "[^a-z0-9]", "")
    if rsk_norm is "pwd" or rsk_norm is "auth" or rsk_norm is "pass" then
        give back yes
    end
    for each rsk_part in ["password", "passwd", "passphrase", "passcode", "secret", "token", "apikey", "privatekey", "credential", "authorization", "authentication", "auth", "cookie", "session", "csrf", "xsrf", "jwt", "bearer", "signature"]
        if contains(rsk_norm, rsk_part) then
            give back yes
        end
    end
    give back no
end
to redact_text_json_container_values(rtj_text)
    if is_text(rtj_text) is no then
        give back rtj_text
    end
    set rtj_n to length(rtj_text)
    set rtj_i to 0
    set rtj_last to 0
    set rtj_parts to []
    set rtj_changed to no
    while rtj_i < rtj_n
        set rtj_ch to text.slice(rtj_text, rtj_i, 1)
        if rtj_ch is "\"" or rtj_ch is "'" then
            set rtj_quote to rtj_ch
            set rtj_j to rtj_i + 1
            set rtj_closed to no
            while rtj_j < rtj_n
                set rtj_cur to text.slice(rtj_text, rtj_j, 1)
                if rtj_cur is "\\" and rtj_j + 1 < rtj_n then
                    set rtj_j to rtj_j + 2
                else if rtj_cur is rtj_quote then
                    set rtj_closed to yes
                    set rtj_j to rtj_j + 1
                    break
                else
                    set rtj_j to rtj_j + 1
                end
            end
            if rtj_closed is yes then
                set rtj_key_raw to text.slice(rtj_text, rtj_i + 1, rtj_j - rtj_i - 2)
                set rtj_key to redact_decode_key_escapes(rtj_key_raw)
                set rtj_k to rtj_j
                while rtj_k < rtj_n
                    set rtj_ws to text.slice(rtj_text, rtj_k, 1)
                    if rtj_ws is " " or rtj_ws is "\t" or rtj_ws is "\n" or rtj_ws is "\r" then
                        set rtj_k to rtj_k + 1
                    else
                        break
                    end
                end
                set rtj_matched to no
                if rtj_k < rtj_n and text.slice(rtj_text, rtj_k, 1) is ":" and redact_sensitive_key(rtj_key) is yes then
                    set rtj_v to rtj_k + 1
                    while rtj_v < rtj_n
                        set rtj_ws to text.slice(rtj_text, rtj_v, 1)
                        if rtj_ws is " " or rtj_ws is "\t" or rtj_ws is "\n" or rtj_ws is "\r" then
                            set rtj_v to rtj_v + 1
                        else
                            break
                        end
                    end
                    if rtj_v < rtj_n then
                        set rtj_open to text.slice(rtj_text, rtj_v, 1)
                        set rtj_end to rtj_v
                        set rtj_replacement to rtj_quote + "REDACTED" + rtj_quote
                        if rtj_open is "{" or rtj_open is "[" then
                            set rtj_close to "}"
                            if rtj_open is "[" then
                                set rtj_close to "]"
                            end
                            set rtj_depth to 0
                            set rtj_scan to rtj_v
                            set rtj_in_str to no
                            set rtj_str_quote to ""
                            set rtj_esc to no
                            set rtj_end to rtj_n
                            while rtj_scan < rtj_n
                                set rtj_c to text.slice(rtj_text, rtj_scan, 1)
                                if rtj_in_str is yes then
                                    if rtj_esc is yes then
                                        set rtj_esc to no
                                    else if rtj_c is "\\" then
                                        set rtj_esc to yes
                                    else if rtj_c is rtj_str_quote then
                                        set rtj_in_str to no
                                    end
                                else
                                    if rtj_c is "\"" or rtj_c is "'" then
                                        set rtj_in_str to yes
                                        set rtj_str_quote to rtj_c
                                    else if rtj_c is rtj_open then
                                        set rtj_depth to rtj_depth + 1
                                    else if rtj_c is rtj_close then
                                        set rtj_depth to rtj_depth - 1
                                        if rtj_depth is 0 then
                                            set rtj_end to rtj_scan + 1
                                            break
                                        end
                                    end
                                end
                                set rtj_scan to rtj_scan + 1
                            end
                        else if rtj_open is "\"" or rtj_open is "'" then
                            set rtj_vquote to rtj_open
                            set rtj_scan to rtj_v + 1
                            set rtj_end to rtj_n
                            while rtj_scan < rtj_n
                                set rtj_c to text.slice(rtj_text, rtj_scan, 1)
                                if rtj_c is "\\" and rtj_scan + 1 < rtj_n then
                                    set rtj_scan to rtj_scan + 2
                                else if rtj_c is rtj_vquote then
                                    set rtj_end to rtj_scan + 1
                                    break
                                else
                                    set rtj_scan to rtj_scan + 1
                                end
                            end
                            set rtj_replacement to rtj_vquote + "REDACTED" + rtj_vquote
                        else
                            set rtj_scan to rtj_v
                            set rtj_end to rtj_n
                            while rtj_scan < rtj_n
                                set rtj_c to text.slice(rtj_text, rtj_scan, 1)
                                if rtj_c is "," or rtj_c is "}" or rtj_c is "]" or rtj_c is " " or rtj_c is "\t" or rtj_c is "\n" or rtj_c is "\r" then
                                    set rtj_end to rtj_scan
                                    break
                                end
                                set rtj_scan to rtj_scan + 1
                            end
                        end
                        append("rtj_parts", text.slice(rtj_text, rtj_last, rtj_v - rtj_last))
                        append("rtj_parts", rtj_replacement)
                        set rtj_last to rtj_end
                        set rtj_i to rtj_end
                        set rtj_changed to yes
                        set rtj_matched to yes
                    end
                end
                if rtj_matched is no then
                    set rtj_i to rtj_j
                end
            else
                set rtj_i to rtj_n
            end
        else
            set rtj_i to rtj_i + 1
        end
    end
    if rtj_changed is no then
        give back rtj_text
    end
    append("rtj_parts", text.slice(rtj_text, rtj_last, rtj_n - rtj_last))
    give back join(rtj_parts, "")
end
to redact_text(rt_text)
    if is_text(rt_text) is no then
        give back rt_text
    end
    set rt_out to text.replace(rt_text, "\\/", "/")
    set rt_out to text.replace(rt_out, "\\u002f", "/")
    set rt_out to text.replace(rt_out, "\\u002F", "/")
    set rt_out to text.replace(rt_out, "\\u003a", ":")
    set rt_out to text.replace(rt_out, "\\u003A", ":")
    set rt_out to redact_text_json_container_values(rt_out)
    set rt_src to rt_out
    set rt_src_len to length(rt_src)
    set rt_parts to []
    set rt_last to 0
    set rt_scan to 0
    while rt_scan + 2 < rt_src_len
        if text.slice(rt_src, rt_scan, 3) is "://" then
            set rt_mark to rt_scan
            set rt_start to rt_mark
            while rt_start > rt_last
                if is_url_scheme_char(text.slice(rt_src, rt_start - 1, 1)) then
                    set rt_start to rt_start - 1
                else
                    break
                end
            end
            if rt_start is rt_mark then
                set rt_scan to rt_mark + 3
            else
                set rt_end to rt_mark + 3
                set rt_brackets to 0
                while rt_end < rt_src_len
                    set rt_char to text.slice(rt_src, rt_end, 1)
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
                set rt_token to text.slice(rt_src, rt_start, rt_end - rt_start)
                set rt_token_lower to lowercase(rt_token)
                if starts_with(rt_token_lower, "http://") or starts_with(rt_token_lower, "https://") then
                    append("rt_parts", text.slice(rt_src, rt_last, rt_start - rt_last))
                    append("rt_parts", redact_url(rt_token))
                    set rt_last to rt_end
                    set rt_scan to rt_end
                else
                    set rt_scan to rt_end
                end
            end
        else
            set rt_scan to rt_scan + 1
        end
    end
    if length(rt_parts) > 0 then
        append("rt_parts", text.slice(rt_src, rt_last, rt_src_len - rt_last))
        set rt_out to join(rt_parts, "")
    end
    set rt_out to regex.replace(rt_out, "(?i)\\b(Authorization|Proxy-Authorization|Authentication|Proxy-Authentication)\\s*[:=]\\s*[^\\r\\n]+", "$1: REDACTED")
    set rt_out to regex.replace(rt_out, "(?i)\\b(Set-Cookie|Cookie)\\s*:\\s*[^\\r\\n]+", "$1: REDACTED")
    set rt_out to regex.replace(rt_out, "(?i)\\b(Bearer|Basic|Digest|Negotiate|NTLM|Token|ApiKey|Api-Key|AWS4-HMAC-SHA256|OAuth|OAuth2|HMAC|SSO|SCRAM-SHA-1|SCRAM-SHA-256|Hawk|GSSAPI|SPNEGO|Kerberos)\\s+[^\\s,;\"']+", "$1 REDACTED")
    set rt_out to regex.replace(rt_out, "(?i)\\b([A-Za-z][A-Za-z0-9_.-]{2,})\\s+([A-Za-z0-9._~+/=-]{12,})", "$1 REDACTED")
    set rt_out to regex.replace(rt_out, "(?i)\\b([A-Za-z][A-Za-z0-9_.-]{2,})\\s+([A-Za-z0-9._~+/=-]{8,}[0-9._~+/=-][A-Za-z0-9._~+/=-]*)", "$1 REDACTED")
    set rt_keys to "(access[_-]?token|refresh[_-]?token|id[_-]?token|client[_-]?secret|private[_-]?key|api[_-]?key|apikey|x-api-key|x-auth(?:[_-]?token)?|x-access-token|x-session(?:[_-]?(?:id|token|key))?|session(?:[_-]?(?:id|token|key))?|csrf(?:[_-]?token)?|xsrf(?:[_-]?token)?|jwt|bearer(?:[_-]?token)?|authorization|authentication|proxy-authorization|set-cookie|cookie|password|passwd|passphrase|pwd|passcode|secret|token|credential)"
    set rt_out to regex.replace(rt_out, "(?i)\"" + rt_keys + "\"\\s*:\\s*\"(?:[^\"\\\\]|\\\\.)*\"", "\"$1\":\"REDACTED\"")
    set rt_out to regex.replace(rt_out, "(?i)'" + rt_keys + "'\\s*:\\s*'(?:[^'\\\\]|\\\\.)*'", "'$1':'REDACTED'")
    set rt_out to regex.replace(rt_out, "(?i)\"" + rt_keys + "\"\\s*:\\s*(?:true|false|null|-?[0-9][0-9.eE+-]*|[A-Za-z_][A-Za-z0-9_.-]*)", "\"$1\":\"REDACTED\"")
    set rt_out to regex.replace(rt_out, "(?i)'" + rt_keys + "'\\s*:\\s*(?:true|false|null|-?[0-9][0-9.eE+-]*|[A-Za-z_][A-Za-z0-9_.-]*)", "'$1':'REDACTED'")
    set rt_out to regex.replace(rt_out, "(?i)\\b" + rt_keys + "\\b\\s*[:=]\\s*\"(?:[^\"\\\\]|\\\\.)*\"", "$1: REDACTED")
    set rt_out to regex.replace(rt_out, "(?i)\\b" + rt_keys + "\\b\\s*[:=]\\s*'(?:[^'\\\\]|\\\\.)*'", "$1: REDACTED")
    set rt_out to regex.replace(rt_out, "(?i)\\b" + rt_keys + "\\b\\s*=\\s*[^\\s&;,\"'<>]+", "$1=REDACTED")
    set rt_out to regex.replace(rt_out, "(?i)\\b" + rt_keys + "\\b\\s*:\\s*[^\\s&;,\"'<>]+", "$1: REDACTED")
    give back rt_out
end
to redact_value_bounded(rvb_value, rvb_max_depth, rvb_max_nodes)
    set rvb_tasks to collections.deque()
    set rvb_tasks to collections.push_right(rvb_tasks, {kind: "visit", value: rvb_value, depth: 0})
    set rvb_results to collections.deque()
    set rvb_count to 0
    while length(rvb_tasks) > 0
        set rvb_pop to collections.pop_right(rvb_tasks)
        set rvb_tasks to rvb_pop.deque
        set rvb_task to rvb_pop.value
        if rvb_task.kind is "visit" then
            if rvb_task.depth > rvb_max_depth then
                give back {ok: no, value: nothing, error: "redaction depth limit exceeded"}
            end
            if rvb_count >= rvb_max_nodes then
                give back {ok: no, value: nothing, error: "redaction node limit exceeded"}
            end
            set rvb_count to rvb_count + 1
            set rvb_val to rvb_task.value
            if is_text(rvb_val) then
                set rvb_results to collections.push_right(rvb_results, redact_text(rvb_val))
            else if is_record(rvb_val) then
                set rvb_keys to keys(rvb_val)
                set rvb_tasks to collections.push_right(rvb_tasks, {kind: "build_record", keys: rvb_keys, count: length(rvb_keys)})
                for each rvb_key in rvb_keys
                    set rvb_raw to collections.field(rvb_val, rvb_key)
                    if redact_sensitive_key(rvb_key) is yes then
                        set rvb_secret to "REDACTED"
                        if rvb_raw is nothing then
                            set rvb_secret to nothing
                        end
                        set rvb_tasks to collections.push_right(rvb_tasks, {kind: "visit", value: rvb_secret, depth: rvb_task.depth + 1})
                    else
                        set rvb_tasks to collections.push_right(rvb_tasks, {kind: "visit", value: rvb_raw, depth: rvb_task.depth + 1})
                    end
                end
            else if is_list(rvb_val) then
                set rvb_tasks to collections.push_right(rvb_tasks, {kind: "build_list", count: length(rvb_val)})
                for each rvb_item in rvb_val
                    set rvb_tasks to collections.push_right(rvb_tasks, {kind: "visit", value: rvb_item, depth: rvb_task.depth + 1})
                end
            else
                set rvb_results to collections.push_right(rvb_results, rvb_val)
            end
        else if rvb_task.kind is "build_record" then
            set rvb_values to []
            set rvb_i to 0
            while rvb_i < rvb_task.count
                set rvb_rp to collections.pop_right(rvb_results)
                set rvb_results to rvb_rp.deque
                set rvb_values to push(rvb_values, rvb_rp.value)
                set rvb_i to rvb_i + 1
            end
            set rvb_out to nothing
            try
                set rvb_out to collections.namedtuple(rvb_task.keys, rvb_values)
            catch rvb_named_error
                give back {ok: no, value: nothing, error: "cannot rebuild record during redaction"}
            end
            if is_record(rvb_out) is no then
                give back {ok: no, value: nothing, error: "cannot rebuild record during redaction"}
            end
            set rvb_results to collections.push_right(rvb_results, rvb_out)
        else if rvb_task.kind is "build_list" then
            set rvb_list to []
            set rvb_j to 0
            while rvb_j < rvb_task.count
                set rvb_rp2 to collections.pop_right(rvb_results)
                set rvb_results to rvb_rp2.deque
                set rvb_list to push(rvb_list, rvb_rp2.value)
                set rvb_j to rvb_j + 1
            end
            set rvb_results to collections.push_right(rvb_results, rvb_list)
        end
    end
    if length(rvb_results) is not 1 then
        give back {ok: no, value: nothing, error: "redaction failed"}
    end
    set rvb_final to collections.pop_right(rvb_results)
    give back {ok: yes, value: rvb_final.value, error: nothing}
end
to redact_record_limited(rrl_record)
    if is_record(rrl_record) is no then
        give back {ok: no, value: nothing, error: "value is not an object"}
    end
    set rrl_result to redact_value_bounded(rrl_record, MAX_REDACT_DEPTH, MAX_REDACT_NODES)
    if rrl_result.ok is no then
        give back {ok: no, value: nothing, error: rrl_result.error}
    end
    if is_record(rrl_result.value) is no then
        give back {ok: no, value: nothing, error: "redacted value is not an object"}
    end
    give back {ok: yes, value: rrl_result.value, error: nothing}
end
to redact_request_text_field(rrt_value)
    if is_text(rrt_value) then
        give back redact_text(rrt_value)
    end
    give back rrt_value
end
to redact_request_tags(rtl_tags)
    if is_list(rtl_tags) is no then
        give back rtl_tags
    end
    set rtl_out to []
    for each rtl_tag in rtl_tags
        if is_text(rtl_tag) then
            append("rtl_out", redact_text(rtl_tag))
        else
            append("rtl_out", rtl_tag)
        end
    end
    give back rtl_out
end
to redact_request_shallow(rrs_record)
    if is_record(rrs_record) is no then
        give back rrs_record
    end
    set rrs_chain to []
    set rrs_cursor to rrs_record
    set rrs_depth to 0
    while is_record(rrs_cursor) is yes and rrs_depth <= 16
        append("rrs_chain", rrs_cursor)
        set rrs_next to state_field(rrs_cursor, "request", nothing)
        if is_record(rrs_next) is no then
            break
        end
        set rrs_cursor to rrs_next
        set rrs_depth to rrs_depth + 1
    end
    if rrs_depth > 16 then
        give back {redacted: yes, redaction_error: "redaction depth limit exceeded"}
    end
    set rrs_built to nothing
    set rrs_i to length(rrs_chain) - 1
    while rrs_i >= 0
        set rrs_current to rrs_chain[rrs_i]
        set rrs_keys to keys(rrs_current)
        set rrs_values to []
        set rrs_seen_request to no
        for each rrs_key in rrs_keys
            set rrs_value to collections.field(rrs_current, rrs_key)
            if rrs_key is "url" or rrs_key is "name" or rrs_key is "id" then
                append("rrs_values", redact_request_text_field(rrs_value))
            else if rrs_key is "tags" then
                append("rrs_values", redact_request_tags(rrs_value))
            else if rrs_key is "request" and rrs_seen_request is no and is_record(rrs_value) and rrs_built is not nothing then
                append("rrs_values", rrs_built)
                set rrs_seen_request to yes
            else
                append("rrs_values", rrs_value)
            end
        end
        set rrs_out to nothing
        try
            set rrs_out to collections.namedtuple(rrs_keys, rrs_values)
        catch rrs_error
            give back {redacted: yes, redaction_error: "cannot rebuild request record"}
        end
        if is_record(rrs_out) is no then
            give back {redacted: yes, redaction_error: "cannot rebuild request record"}
        end
        set rrs_built to rrs_out
        set rrs_i to rrs_i - 1
    end
    if is_record(rrs_built) is no then
        give back {redacted: yes, redaction_error: "cannot rebuild request record"}
    end
    give back rrs_built
end
to redact_request_like(rrl_record)
    if is_record(rrl_record) is no then
        give back nothing
    end
    give back redact_request_shallow(rrl_record)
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
    set rp_safe to redact_record_limited(rp_report)
    if rp_safe.ok is no then
        set rp_shell_name to ""
        if is_text(as_record_get(rp_report, "name", "")) is yes then
            set rp_shell_name to redact_text(as_record_get(rp_report, "name", ""))
        end
        give back {name: rp_shell_name, requests: [], ok: no, redaction_error: rp_safe.error}
    end
    give back rp_safe.value
end
to redact_suite(rs_suite)
    if is_record(rs_suite) is no then
        give back rs_suite
    end
    set rs_safe to redact_record_limited(rs_suite)
    if rs_safe.ok is no then
        set rs_shell_name to ""
        if is_text(as_record_get(rs_suite, "name", "")) is yes then
            set rs_shell_name to redact_text(as_record_get(rs_suite, "name", ""))
        end
        give back {name: rs_shell_name, requests: [], redaction_error: rs_safe.error}
    end
    give back rs_safe.value
end
to redact_history_summary(rhs_summary)
    if is_record(rhs_summary) is no then
        give back rhs_summary
    end
    set rhs_safe to redact_record_limited(rhs_summary)
    if rhs_safe.ok is no then
        give back {redaction_error: rhs_safe.error}
    end
    give back rhs_safe.value
end
to redact_history_entry(rhe_entry)
    if is_record(rhe_entry) is no then
        give back rhe_entry
    end
    set rhe_safe to redact_record_limited(rhe_entry)
    if rhe_safe.ok is no then
        give back {redacted: yes, redaction_error: rhe_safe.error}
    end
    give back rhe_safe.value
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
to process_env_lookup_from_text(pel_raw, pel_name)
    if is_text(pel_raw) is no or is_text(pel_name) is no or pel_name is "" then
        give back {ok: no, present: no, value: "", error: "invalid environment lookup"}
    end
    for each pel_entry in text.split(pel_raw, "\u0000")
        if starts_with(pel_entry, pel_name + "=") then
            give back {ok: yes, present: yes, value: text.slice(pel_entry, length(pel_name) + 1, length(pel_entry) - length(pel_name) - 1), error: nothing}
        end
    end
    give back {ok: yes, present: no, value: "", error: nothing}
end
to read_env_file_status(ref_path, ref_name)
    if is_text(ref_path) is no then
        give back {ok: no, present: no, value: "", error: "no environment file path given"}
    end
    if trim(ref_path) is "" then
        give back {ok: no, present: no, value: "", error: "no environment file path given"}
    end
    if is_text(ref_name) is no or ref_name is "" then
        give back {ok: no, present: no, value: "", error: "no environment variable name given"}
    end
    set ref_raw to nothing
    try
        set ref_raw to files.read(ref_path)
    catch ref_error
        give back {ok: no, present: no, value: "", error: "cannot read environment source " + ref_path + ": " + to_text(ref_error)}
    end
    if is_text(ref_raw) is no then
        give back {ok: no, present: no, value: "", error: "environment source is not text: " + ref_path}
    end
    give back process_env_lookup_from_text(ref_raw, ref_name)
end
to read_process_env_checked(rpe_name)
    if is_text(rpe_name) is no or rpe_name is "" then
        give back {ok: no, present: no, value: "", error: "no environment variable name given"}
    end
    give back read_env_file_status("/proc/self/environ", rpe_name)
end
to read_process_env(rpe_name)
    set rpe_status to read_process_env_checked(rpe_name)
    if rpe_status.ok is yes and rpe_status.present is yes then
        give back rpe_status.value
    end
    give back ""
end
to history_key_status_from_raw(hks_raw)
    set hks_status to process_env_lookup_from_text(hks_raw, "API_TESTER_HISTORY_KEY")
    if hks_status.ok is no then
        give back {ok: no, key: "", present: no, error: "cannot resolve API_TESTER_HISTORY_KEY: " + as_text(hks_status.error)}
    end
    if hks_status.present is no then
        give back {ok: yes, key: "", present: no, error: nothing}
    end
    set hks_key to trim(hks_status.value)
    if hks_key is "" then
        give back {ok: no, key: "", present: yes, error: "API_TESTER_HISTORY_KEY is configured but empty or whitespace"}
    end
    give back {ok: yes, key: hks_key, present: yes, error: nothing}
end
to history_key_status_from_path(hks_path)
    if is_text(hks_path) is no then
        give back {ok: no, key: "", present: no, error: "cannot resolve API_TESTER_HISTORY_KEY: no environment source path given"}
    end
    if trim(hks_path) is "" then
        give back {ok: no, key: "", present: no, error: "cannot resolve API_TESTER_HISTORY_KEY: no environment source path given"}
    end
    set hks_read to read_env_file_status(hks_path, "API_TESTER_HISTORY_KEY")
    if hks_read.ok is no then
        give back {ok: no, key: "", present: no, error: "cannot resolve API_TESTER_HISTORY_KEY: " + as_text(hks_read.error)}
    end
    if hks_read.present is no then
        give back {ok: yes, key: "", present: no, error: nothing}
    end
    set hks_key to trim(hks_read.value)
    if hks_key is "" then
        give back {ok: no, key: "", present: yes, error: "API_TESTER_HISTORY_KEY is configured but empty or whitespace"}
    end
    give back {ok: yes, key: hks_key, present: yes, error: nothing}
end
to history_checksum_key_status()
    give back history_key_status_from_path("/proc/self/environ")
end
to history_checksum_key()
    set hck_status to history_checksum_key_status()
    if hck_status.ok is no then
        give back ""
    end
    give back hck_status.key
end
to history_hmac_xor_byte(hxb_left, hxb_right)
    set hxb_a to math.floor(as_number_or(hxb_left, 0)) % 256
    if hxb_a < 0 then
        set hxb_a to hxb_a + 256
    end
    set hxb_b to math.floor(as_number_or(hxb_right, 0)) % 256
    if hxb_b < 0 then
        set hxb_b to hxb_b + 256
    end
    set hxb_result to 0
    set hxb_place to 1
    while hxb_a > 0 or hxb_b > 0
        if hxb_a % 2 is not hxb_b % 2 then
            set hxb_result to hxb_result + hxb_place
        end
        set hxb_a to math.floor(hxb_a / 2)
        set hxb_b to math.floor(hxb_b / 2)
        set hxb_place to hxb_place * 2
    end
    give back hxb_result
end
to history_hmac_sha256(hhm_key_text, hhm_message)
    if is_text(hhm_key_text) is no or hhm_key_text is "" or is_text(hhm_message) is no then
        give back ""
    end
    set hhm_key to []
    set hhm_message_bytes to []
    try
        set hhm_key to bytes.from_text(hhm_key_text)
        set hhm_message_bytes to bytes.from_text(hhm_message)
        if length(hhm_key) > 64 then
            set hhm_key to hex.decode(hash.sha256(hhm_key_text))
        end
    catch hhm_error
        give back ""
    end
    while length(hhm_key) < 64
        append("hhm_key", 0)
    end
    set hhm_ipad to []
    set hhm_opad to []
    set hhm_i to 0
    while hhm_i < 64
        append("hhm_ipad", history_hmac_xor_byte(hhm_key[hhm_i], 54))
        append("hhm_opad", history_hmac_xor_byte(hhm_key[hhm_i], 92))
        set hhm_i to hhm_i + 1
    end
    try
        set hhm_inner_hex to hash.sha256(chain(hhm_ipad, hhm_message_bytes))
        set hhm_inner to hex.decode(hhm_inner_hex)
        give back hash.sha256(chain(hhm_opad, hhm_inner))
    catch hhm_hash_error
        give back ""
    end
    give back ""
end
to history_checksum_with_key(hck_body, hck_key)
    // Unkeyed SHA-256 is an explicit corruption check only, never tamper
    // protection. When API_TESTER_HISTORY_KEY is configured, use HMAC-SHA256.
    if is_text(hck_body) is no or is_text(hck_key) is no then
        give back ""
    end
    if hck_key is "" then
        give back hash_sha256(hck_body)
    end
    give back history_hmac_sha256(hck_key, hck_body)
end
to history_checksum(hc_body)
    set hc_status to history_checksum_key_status()
    if hc_status.ok is no then
        give back ""
    end
    give back history_checksum_with_key(hc_body, hc_status.key)
end
to history_checksum_matches_with_key(hcm_body, hcm_checksum, hcm_key)
    if is_text(hcm_checksum) is no or is_text(hcm_body) is no then
        give back no
    end
    set hcm_expected to history_checksum_with_key(hcm_body, hcm_key)
    if hcm_expected is "" then
        give back no
    end
    give back constant_time_equal(hcm_expected, hcm_checksum)
end
to history_checksum_matches(hcm_body, hcm_checksum)
    set hcm_status to history_checksum_key_status()
    if hcm_status.ok is no then
        give back no
    end
    give back history_checksum_matches_with_key(hcm_body, hcm_checksum, hcm_status.key)
end
to history_checksum_token_valid(hct_token)
    if is_text(hct_token) is no then
        give back no
    end
    if length(hct_token) is 64 and regex.is_match(hct_token, "^[0-9a-fA-F]+$") then
        give back yes
    end
    give back no
end
to encode_history_line_with_key(ehl_entry, ehl_key)
    set ehl_body to ""
    try
        set ehl_body to json.stringify(ehl_entry)
    catch ehl_stringify_error
        give back ""
    end
    if is_text(ehl_body) is no then
        give back ""
    end
    set ehl_checksum to history_checksum_with_key(ehl_body, ehl_key)
    if ehl_checksum is "" then
        give back ""
    end
    set ehl_line to ehl_checksum + " " + ehl_body
    if length(bytes.from_text(ehl_line)) > MAX_HISTORY_LINE_BYTES then
        give back ""
    end
    give back ehl_line
end
to encode_history_line(ehl_entry)
    set ehl_status to history_checksum_key_status()
    if ehl_status.ok is no then
        give back ""
    end
    give back encode_history_line_with_key(ehl_entry, ehl_status.key)
end
to history_line_strip_ending_cr(hlc_line)
    if is_text(hlc_line) is no then
        give back ""
    end
    if ends_with(hlc_line, "\r") then
        give back text.slice(hlc_line, 0, length(hlc_line) - 1)
    end
    give back hlc_line
end
to history_text_stats(hts_text)
    set hts_count to 0
    set hts_oversized to 0
    for each hts_raw_line in text.split(strip_bom(hts_text), "\n")
        set hts_line to history_line_strip_ending_cr(hts_raw_line)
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
    set pht_status to history_checksum_key_status()
    if pht_status.ok is no then
        if is_text(pht_text) is no then
            give back {entries: [], invalid: 0, valid: 0}
        end
        for each pht_skip_raw in text.split(strip_bom(pht_text), "\n")
            if trim(history_line_strip_ending_cr(pht_skip_raw)) is not "" then
                set pht_invalid to pht_invalid + 1
            end
        end
        give back {entries: [], invalid: pht_invalid, valid: 0}
    end
    set pht_key to pht_status.key
    set pht_normalized to strip_bom(pht_text)
    for each pht_raw_line in text.split(pht_normalized, "\n")
        set pht_line to history_line_strip_ending_cr(pht_raw_line)
        if trim(pht_line) is not "" then
            if contains(pht_line, "\r") then
                // Only a single trailing CR from a CRLF line ending is canonical.
                // Embedded CR bytes must never be normalized away before HMAC verification.
                set pht_invalid to pht_invalid + 1
            else if length(bytes.from_text(pht_line)) > MAX_HISTORY_LINE_BYTES then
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
                    set pht_canonical to yes
                    if not starts_with(pht_body, "{") or not ends_with(pht_body, "}") then
                        set pht_canonical to no
                    end
                    if history_checksum_token_valid(pht_checksum) is no then
                        set pht_canonical to no
                    end
                    if pht_canonical is no then
                        set pht_invalid to pht_invalid + 1
                    else if history_checksum_matches_with_key(pht_body, pht_checksum, pht_key) is no then
                        set pht_invalid to pht_invalid + 1
                    else
                        set pht_parse to state_json_parse_safe(pht_body, MAX_STATE_JSON_DEPTH, MAX_STATE_JSON_NODES)
                        set pht_parsed to nothing
                        if pht_parse.ok is yes then
                            set pht_parsed to pht_parse.value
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
    set vh_key_status to history_checksum_key_status()
    if vh_key_status.ok is no then
        give back {ok: no, valid: 0, invalid: 0, count: 0, size: 0, oversized: 0, too_many: no, fresh: no, error: as_text(vh_key_status.error)}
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
    set hs_key_status to history_checksum_key_status()
    if hs_key_status.ok is no then
        give back {ok: no, entries: [], valid: 0, invalid: 0, count: 0, size: 0, fresh: no, error: as_text(hs_key_status.error)}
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
to history_plan_bounded(hpb_entries, hpb_limit)
    set hpb_entries_safe to []
    if is_list(hpb_entries) then
        set hpb_entries_safe to hpb_entries
    end
    set hpb_lines to []
    set hpb_kept to []
    set hpb_sizes to []
    set hpb_key_status to history_checksum_key_status()
    if hpb_key_status.ok is no then
        give back {ok: no, entries: [], content: "", dropped: 0, bytes: 0, error: as_text(hpb_key_status.error)}
    end
    set hpb_key to hpb_key_status.key
    for each hpb_entry in hpb_entries_safe
        set hpb_line to encode_history_line_with_key(hpb_entry, hpb_key)
        if hpb_line is "" then
            set hpb_probe to ""
            try
                set hpb_probe to json.stringify(hpb_entry)
            catch hpb_probe_error
                set hpb_probe to ""
            end
            if is_text(hpb_probe) and length(bytes.from_text(hpb_probe)) + 65 > MAX_HISTORY_LINE_BYTES then
                set hpb_probe_bytes to length(bytes.from_text(hpb_probe)) + 65
                give back {ok: no, entries: [], content: "", dropped: 0, bytes: hpb_probe_bytes, error: "history entry is too large: " + to_text(hpb_probe_bytes) + " bytes (max " + to_text(MAX_HISTORY_LINE_BYTES) + ")"}
            end
            give back {ok: no, entries: [], content: "", dropped: 0, bytes: 0, error: "history entry could not be encoded"}
        end
        set hpb_size to length(bytes.from_text(hpb_line))
        if hpb_size > MAX_HISTORY_LINE_BYTES then
            give back {ok: no, entries: [], content: "", dropped: 0, bytes: hpb_size, error: "history entry is too large: " + to_text(hpb_size) + " bytes (max " + to_text(MAX_HISTORY_LINE_BYTES) + ")"}
        end
        append("hpb_lines", hpb_line)
        append("hpb_kept", hpb_entry)
        append("hpb_sizes", hpb_size)
    end
    set hpb_wanted_limit to 0
    if is_finite_number(hpb_limit) then
        set hpb_wanted_limit to math.floor(hpb_limit)
        if hpb_wanted_limit < 0 then
            set hpb_wanted_limit to 0
        end
    end
    set hpb_start to 0
    set hpb_count to length(hpb_lines)
    if hpb_wanted_limit > 0 and hpb_count > hpb_wanted_limit then
        set hpb_start to hpb_count - hpb_wanted_limit
    end
    if hpb_count - hpb_start > MAX_HISTORY_FILE_LINES then
        set hpb_start to hpb_count - MAX_HISTORY_FILE_LINES
    end
    set hpb_total to 0
    set hpb_i to hpb_start
    while hpb_i < hpb_count
        set hpb_total to hpb_total + hpb_sizes[hpb_i]
        set hpb_i to hpb_i + 1
    end
    if hpb_count - hpb_start > 0 then
        set hpb_total to hpb_total + hpb_count - hpb_start
    end
    while hpb_total > MAX_STATE_FILE_BYTES and hpb_start < hpb_count - 1
        set hpb_total to hpb_total - hpb_sizes[hpb_start] - 1
        set hpb_start to hpb_start + 1
    end
    set hpb_kept_slice to as_list_slice(hpb_kept, hpb_start, hpb_count - hpb_start)
    set hpb_line_slice to as_list_slice(hpb_lines, hpb_start, hpb_count - hpb_start)
    set hpb_content to ""
    if length(hpb_line_slice) > 0 then
        set hpb_content to join(hpb_line_slice, "\n") + "\n"
    end
    set hpb_ok to yes
    set hpb_error to nothing
    if hpb_total > MAX_STATE_FILE_BYTES or length(bytes.from_text(hpb_content)) > MAX_STATE_FILE_BYTES then
        set hpb_ok to no
        set hpb_content to ""
        set hpb_error to "history exceeds the " + to_text(MAX_STATE_FILE_BYTES) + " byte limit"
    end
    give back {ok: hpb_ok, entries: hpb_kept_slice, content: hpb_content, dropped: hpb_start, bytes: hpb_total, error: hpb_error}
end
to history_bounded_entries(hbe_entries)
    set hbe_plan to history_plan_bounded(hbe_entries, 0)
    if hbe_plan.ok is no then
        give back []
    end
    give back hbe_plan.entries
end
to history_lines_content(hlc_entries)
    set hlc_plan to history_plan_bounded(hlc_entries, 0)
    if hlc_plan.ok is no then
        give back ""
    end
    give back hlc_plan.content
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
        set rh_plan to history_plan_bounded(rh_backup.entries, 0)
        set rh_kept to rh_plan.entries
        set rh_restore to atomic_write(rh_path, rh_plan.content, "history")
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
        set rh_plan to history_plan_bounded(rh_backup.entries, 0)
        set rh_kept to rh_plan.entries
        set rh_quarantined to quarantine(rh_path)
        set rh_restore to atomic_write(rh_path, rh_plan.content, "history")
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
            set rh_plan to history_plan_bounded(rh_backup.entries, 0)
            set rh_kept to rh_plan.entries
            set rh_quarantined to quarantine(rh_path)
            set rh_restore to atomic_write(rh_path, rh_plan.content, "history")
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
    set lh_key_status to history_checksum_key_status()
    if lh_key_status.ok is no then
        give back {ok: no, entries: [], valid: 0, invalid: 0, recovered: no, fresh: no, error: as_text(lh_key_status.error)}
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
    if is_list(hc_entries) is no then
        give back ""
    end
    give back history_lines_content(hc_entries)
end
to history_plan(hp_entries, hp_limit)
    give back history_plan_bounded(hp_entries, hp_limit)
end
to pid_alive(pa_pid)
    set pa_number to as_number_or(pa_pid, 0)
    if pa_number <= 0 then
        give back no
    end
    give back files.exists("/proc/" + to_text(pa_number))
end
to process_boot_id()
    try
        set pbi_raw to trim(files.read("/proc/sys/kernel/random/boot_id"))
        give back pbi_raw
    catch pbi_error
        give back ""
    end
    give back ""
end
to process_start_info(psi_pid)
    set psi_number to as_number_or(psi_pid, 0)
    if psi_number <= 0 then
        give back {ok: no, alive: no, start: "", boot: "", error: "cannot verify process pid " + to_text(psi_number)}
    end
    set psi_stat to ""
    try
        set psi_stat to files.read("/proc/" + to_text(psi_number) + "/stat")
    catch error of Error psi_problem
        set psi_msg to lowercase(as_text(psi_problem.message))
        if contains(psi_msg, "no such file") or contains(psi_msg, "os error 2") then
            give back {ok: yes, alive: no, start: "", boot: "", error: nothing}
        end
        give back {ok: no, alive: no, start: "", boot: "", error: "cannot inspect process " + to_text(psi_number) + ": " + as_text(psi_problem.message)}
    end
    set psi_close to text.last_index_of(psi_stat, ")")
    if psi_close is nothing then
        give back {ok: no, alive: no, start: "", boot: "", error: "cannot parse process metadata for pid " + to_text(psi_number)}
    end
    set psi_tail to trim(text.slice(psi_stat, psi_close + 1, length(psi_stat) - psi_close - 1))
    set psi_fields to text.split(psi_tail, " ")
    set psi_clean to []
    for each psi_field in psi_fields
        if psi_field is not "" then
            append("psi_clean", psi_field)
        end
    end
    if length(psi_clean) < 20 then
        give back {ok: no, alive: no, start: "", boot: "", error: "cannot parse process start time for pid " + to_text(psi_number)}
    end
    set psi_start to psi_clean[19]
    if regex.is_match(psi_start, "^[0-9]+$") is no then
        give back {ok: no, alive: no, start: "", boot: "", error: "cannot verify process start time for pid " + to_text(psi_number)}
    end
    give back {ok: yes, alive: yes, start: psi_start, boot: process_boot_id(), error: nothing}
end
to new_lock_token(nlt_pid, nlt_start)
    set nlt_now to time.now()
    set nlt_entropy to ""
    try
        set nlt_entropy to trim(files.read("/proc/sys/kernel/random/uuid"))
    catch nlt_entropy_error
        set nlt_entropy to to_text(nlt_now.nanoseconds)
    end
    give back hash_sha256(as_text(nlt_pid) + "\n" + as_text(nlt_start) + "\n" + to_text(nlt_now.seconds) + "\n" + to_text(nlt_now.nanoseconds) + "\n" + to_text(random()) + "\n" + nlt_entropy + "\n" + to_text(current_pid()))
end
to parse_lock_text(plt_text)
    set plt_parse to state_json_parse_safe(trim(plt_text), MAX_STATE_JSON_DEPTH, MAX_STATE_JSON_NODES)
    if plt_parse.ok is no then
        give back {ok: no, owner: nothing, error: "lock is not valid JSON"}
    end
    set plt_parsed to plt_parse.value
    if is_record(plt_parsed) is no then
        give back {ok: no, owner: nothing, error: "lock payload is not an object"}
    end
    give back {ok: yes, owner: plt_parsed, error: nothing}
end
to read_lock(rl_path)
    set rl_loaded to read_text_file_limited(rl_path, 65536)
    if rl_loaded.ok is no then
        give back {ok: no, owner: nothing, error: rl_loaded.error}
    end
    give back parse_lock_text(rl_loaded.text)
end
to lock_pid_parse(lpp_owner)
    if is_record(lpp_owner) is no then
        give back {ok: no, value: 0}
    end
    if state_has_key(lpp_owner, "pid") is no then
        give back {ok: no, value: 0}
    end
    set lpp_raw to state_field(lpp_owner, "pid", nothing)
    if is_finite_number(lpp_raw) is no then
        give back {ok: no, value: 0}
    end
    set lpp_floor to math.floor(lpp_raw)
    if lpp_floor is not lpp_raw or lpp_floor < 0 then
        give back {ok: no, value: 0}
    end
    give back {ok: yes, value: lpp_floor}
end
to lock_text_field(lot_owner, lot_name)
    if is_record(lot_owner) is no then
        give back ""
    end
    if state_has_key(lot_owner, lot_name) is no then
        give back ""
    end
    set lot_value to state_field(lot_owner, lot_name, "")
    if is_text(lot_value) is no then
        give back ""
    end
    give back lot_value
end
to verify_created_lock(vcl_path)
    set vcl_stat to path_lstat_or_nothing(vcl_path)
    if vcl_stat is nothing then
        give back {ok: no, owner: nothing, error: "lock file missing after creation: " + vcl_path}
    end
    if vcl_stat.is_symlink is yes or vcl_stat.kind is not "file" then
        give back {ok: no, owner: nothing, error: "refusing unsafe lock path: " + vcl_path}
    end
    if is_finite_number(vcl_stat.size) is no or vcl_stat.size < 0 then
        give back {ok: no, owner: nothing, error: "cannot verify lock file metadata: " + vcl_path}
    end
    set vcl_loaded to read_text_file_limited(vcl_path, 65536)
    if vcl_loaded.ok is no then
        give back {ok: no, owner: nothing, error: vcl_loaded.error}
    end
    set vcl_parsed to parse_lock_text(vcl_loaded.text)
    if vcl_parsed.ok is no then
        give back {ok: no, owner: nothing, error: vcl_parsed.error}
    end
    give back {ok: yes, owner: vcl_parsed.owner, error: nothing}
end
to verify_created_lock_matches(vcl_path, vcl_expected_owner)
    set vcl_check to verify_created_lock(vcl_path)
    if vcl_check.ok is no then
        give back {ok: no, error: vcl_check.error}
    end
    set vcl_actual to vcl_check.owner
    set vcl_expected_pid to lock_pid_parse(vcl_expected_owner)
    set vcl_actual_pid to lock_pid_parse(vcl_actual)
    if vcl_expected_pid.ok is no or vcl_actual_pid.ok is no or vcl_expected_pid.value is not vcl_actual_pid.value then
        give back {ok: no, error: "created lock owner pid verification failed: " + vcl_path}
    end
    set vcl_expected_token to lock_text_field(vcl_expected_owner, "token")
    set vcl_actual_token to lock_text_field(vcl_actual, "token")
    if vcl_expected_token is "" or vcl_actual_token is "" or constant_time_equal(vcl_expected_token, vcl_actual_token) is no then
        give back {ok: no, error: "created lock token verification failed: " + vcl_path}
    end
    set vcl_expected_start to lock_text_field(vcl_expected_owner, "process_start")
    set vcl_actual_start to lock_text_field(vcl_actual, "process_start")
    if vcl_expected_start is not vcl_actual_start then
        give back {ok: no, error: "created lock start time verification failed: " + vcl_path}
    end
    give back {ok: yes, error: nothing}
end
to restore_lock_quarantine(rlq_path, rlq_quarantine)
    if is_text(rlq_path) is no or is_text(rlq_quarantine) is no then
        give back no
    end
    if restore_file_exclusive(rlq_path, rlq_quarantine) is yes then
        give back yes
    end
    if path_lstat_or_nothing(rlq_path) is not nothing then
        as_remove_quiet(rlq_quarantine)
        give back no
    end
    set rlq_qcheck to file_is_safe_regular(rlq_quarantine)
    if rlq_qcheck.ok is no or rlq_qcheck.exists is no then
        as_remove_quiet(rlq_quarantine)
        give back no
    end
    give back no
end
to takeover_lock(tk_path, tk_old_text, tk_payload_text)
    set tk_current_before to read_text_file_limited(tk_path, 65536)
    if tk_current_before.ok is no or constant_time_equal(tk_current_before.text, tk_old_text) is no then
        give back {ok: no, acquired: no, stale: yes, owner: nothing, error: "stale lock changed before takeover"}
    end
    set tk_stage to write_exclusive_sidecar(tk_path + ".stale", "")
    if tk_stage.ok is no then
        give back {ok: no, acquired: no, stale: yes, owner: nothing, error: "cannot choose a stale lock quarantine path"}
    end
    set tk_quarantine to tk_stage.path
    try
        files.rename(tk_path, tk_quarantine)
    catch tk_rename_error
        as_remove_quiet(tk_quarantine)
        give back {ok: no, acquired: no, stale: yes, owner: nothing, error: "cannot quarantine stale lock: " + to_text(tk_rename_error)}
    end
    set tk_qsafe to file_is_safe_regular(tk_quarantine)
    if tk_qsafe.ok is no or tk_qsafe.exists is no then
        restore_lock_quarantine(tk_path, tk_quarantine)
        give back {ok: no, acquired: no, stale: yes, owner: nothing, error: "stale lock changed during takeover"}
    end
    set tk_qloaded to read_text_file_limited(tk_quarantine, 65536)
    if tk_qloaded.ok is no then
        restore_lock_quarantine(tk_path, tk_quarantine)
        give back {ok: no, acquired: no, stale: yes, owner: nothing, error: "cannot verify quarantined stale lock"}
    end
    if constant_time_equal(tk_qloaded.text, tk_old_text) is no then
        restore_lock_quarantine(tk_path, tk_quarantine)
        give back {ok: no, acquired: no, stale: yes, owner: nothing, error: "stale lock changed during takeover"}
    end
    set tk_payload_parsed to parse_lock_text(tk_payload_text)
    set tk_expected_owner to nothing
    if tk_payload_parsed.ok is yes then
        set tk_expected_owner to tk_payload_parsed.owner
    end
    set tk_created to no
    try
        if files.create_exclusive(tk_path, tk_payload_text) is yes then
            set tk_created to yes
        end
    catch tk_create_error
        set tk_created to no
    end
    if tk_created is no then
        restore_lock_quarantine(tk_path, tk_quarantine)
        give back {ok: no, acquired: no, stale: yes, owner: nothing, error: "another api_tester run acquired the lock during takeover"}
    end
    set tk_verify to verify_created_lock_matches(tk_path, tk_expected_owner)
    if tk_verify.ok is no then
        set tk_current_read to read_text_file_limited(tk_path, 65536)
        if tk_current_read.ok is yes and constant_time_equal(tk_current_read.text, tk_payload_text) is yes then
            as_remove_quiet(tk_path)
        end
        as_remove_quiet(tk_quarantine)
        give back {ok: no, acquired: no, stale: yes, owner: nothing, error: tk_verify.error}
    end
    as_remove_quiet(tk_quarantine)
    give back {ok: yes, acquired: yes, stale: yes, owner: tk_expected_owner, error: nothing}
end
to acquire_lock(al_path, al_pid)
    import ApiRequests
    if is_text(al_path) is no then
        give back {ok: no, acquired: no, stale: no, owner: nothing, error: "no lock path given"}
    end
    if trim(al_path) is "" then
        give back {ok: no, acquired: no, stale: no, owner: nothing, error: "no lock path given"}
    end
    set al_parents to ApiRequests.path_parents_safe(al_path, "lock")
    if al_parents.ok is no then
        give back {ok: no, acquired: no, stale: no, owner: nothing, error: al_parents.error}
    end
    set al_pid_norm to 0
    set al_pid_num to as_number_or(al_pid, 0)
    if is_finite_number(al_pid_num) is yes then
        if al_pid_num > 0 then
            set al_pid_norm to math.floor(al_pid_num)
        end
    end
    if al_pid_norm <= 0 then
        give back {ok: no, acquired: no, stale: no, owner: nothing, error: "cannot verify lock owner pid " + to_text(al_pid_norm)}
    end
    set al_process to process_start_info(al_pid_norm)
    if al_process.ok is no then
        give back {ok: no, acquired: no, stale: no, owner: nothing, error: al_process.error}
    end
    set al_process_start to ""
    set al_process_boot to ""
    if al_process.alive is yes then
        set al_process_start to al_process.start
        set al_process_boot to al_process.boot
    end
    set al_token to new_lock_token(al_pid_norm, al_process_start)
    if al_token is "" then
        give back {ok: no, acquired: no, stale: no, owner: nothing, error: "cannot generate lock token"}
    end
    set al_payload to {pid: al_pid_norm, started_at: time.format(time.now().seconds, "%Y-%m-%d %H:%M:%S"), process_start: al_process_start, boot_id: al_process_boot, token: al_token, app: "api_tester", version: "0.2.0"}
    set al_payload_text to json.stringify(al_payload) + "\n"
    set al_stale to no
    set al_attempt to 0
    set al_create_problem to ""
    while al_attempt < 4
        set al_created to no
        try
            if files.create_exclusive(al_path, al_payload_text) is yes then
                set al_created to yes
            end
        catch al_create_error
            set al_create_problem to to_text(al_create_error)
            set al_created to no
        end
        if al_created is yes then
            set al_verified to verify_created_lock_matches(al_path, al_payload)
            if al_verified.ok is no then
                set al_current_read to read_text_file_limited(al_path, 65536)
                if al_current_read.ok is yes and constant_time_equal(al_current_read.text, al_payload_text) is yes then
                    as_remove_quiet(al_path)
                end
                give back {ok: no, acquired: no, stale: no, owner: al_payload, error: al_verified.error}
            end
            give back {ok: yes, acquired: yes, stale: no, owner: al_payload, error: nothing}
        end
        set al_stat to path_lstat_or_nothing(al_path)
        if al_stat is nothing then
            set al_attempt to al_attempt + 1
        else if al_stat.is_symlink is yes or al_stat.kind is not "file" then
            give back {ok: no, acquired: no, stale: no, owner: nothing, error: "refusing unsafe lock path: " + al_path}
        else
            set al_loaded to read_text_file_limited(al_path, 65536)
            if al_loaded.ok is no then
                give back {ok: no, acquired: no, stale: no, owner: nothing, error: al_loaded.error}
            end
            set al_parsed to parse_lock_text(al_loaded.text)
            if al_parsed.ok is no then
                set al_stale to yes
                set al_takeover to takeover_lock(al_path, al_loaded.text, al_payload_text)
                if al_takeover.ok is yes then
                    give back {ok: yes, acquired: yes, stale: yes, owner: al_payload, error: nothing}
                end
                give back {ok: no, acquired: no, stale: yes, owner: nothing, error: al_takeover.error}
            end
            set al_pid_info to lock_pid_parse(al_parsed.owner)
            if al_pid_info.ok is no then
                give back {ok: no, acquired: no, stale: no, owner: al_parsed.owner, error: "lock owner pid is missing or invalid"}
            end
            set al_owner_pid to al_pid_info.value
            if al_owner_pid <= 0 then
                give back {ok: no, acquired: no, stale: no, owner: al_parsed.owner, error: "cannot verify lock owner pid " + to_text(al_owner_pid)}
            end
            set al_owner_start to lock_text_field(al_parsed.owner, "process_start")
            set al_owner_boot to lock_text_field(al_parsed.owner, "boot_id")
            if al_owner_pid is al_pid_norm then
                if al_owner_start is not "" and constant_time_equal(al_owner_start, al_process.start) is yes then
                    if al_owner_boot is "" or al_process.boot is "" or constant_time_equal(al_owner_boot, al_process.boot) is yes then
                        give back {ok: yes, acquired: yes, stale: no, owner: al_parsed.owner, error: nothing}
                    end
                end
                set al_stale to yes
                set al_takeover to takeover_lock(al_path, al_loaded.text, al_payload_text)
                if al_takeover.ok is yes then
                    give back {ok: yes, acquired: yes, stale: yes, owner: al_payload, error: nothing}
                end
                give back {ok: no, acquired: no, stale: yes, owner: al_parsed.owner, error: al_takeover.error}
            end
            set al_owner_info to process_start_info(al_owner_pid)
            if al_owner_info.ok is no then
                give back {ok: no, acquired: no, stale: no, owner: al_parsed.owner, error: al_owner_info.error}
            end
            if al_owner_info.alive is yes then
                if al_owner_start is "" then
                    give back {ok: no, acquired: no, stale: no, owner: al_parsed.owner, error: "lock owner process start time is missing; cannot verify liveness for pid " + to_text(al_owner_pid)}
                end
                if constant_time_equal(al_owner_start, al_owner_info.start) is yes then
                    if al_owner_boot is "" or al_owner_info.boot is "" or constant_time_equal(al_owner_boot, al_owner_info.boot) is yes then
                        give back {ok: no, acquired: no, stale: no, owner: al_parsed.owner, error: "another api_tester run owns the lock (pid " + to_text(al_owner_pid) + ")"}
                    end
                end
            end
            set al_stale to yes
            set al_takeover to takeover_lock(al_path, al_loaded.text, al_payload_text)
            if al_takeover.ok is yes then
                give back {ok: yes, acquired: yes, stale: yes, owner: al_payload, error: nothing}
            end
            give back {ok: no, acquired: no, stale: yes, owner: al_parsed.owner, error: al_takeover.error}
        end
    end
    set al_error_text to "cannot create lock: " + al_path
    if al_create_problem is not "" then
        set al_error_text to al_error_text + ": " + al_create_problem
    end
    give back {ok: no, acquired: no, stale: al_stale, owner: nothing, error: al_error_text}
end
to release_lock(rel_path, rel_pid)
    if is_text(rel_path) is no then
        give back {ok: no, error: "no lock path given"}
    end
    if trim(rel_path) is "" then
        give back {ok: no, error: "no lock path given"}
    end
    set rel_safe to file_is_safe_regular(rel_path)
    if rel_safe.ok is no then
        give back {ok: no, error: rel_safe.error}
    end
    if rel_safe.exists is no then
        give back {ok: yes, error: nothing}
    end
    set rel_pid_norm to 0
    set rel_pid_num to as_number_or(rel_pid, 0)
    if is_finite_number(rel_pid_num) is yes then
        if rel_pid_num > 0 then
            set rel_pid_norm to math.floor(rel_pid_num)
        end
    end
    if rel_pid_norm <= 0 then
        give back {ok: no, error: "cannot verify lock owner pid " + to_text(rel_pid_norm)}
    end
    set rel_loaded to read_text_file_limited(rel_path, 65536)
    if rel_loaded.ok is no then
        give back {ok: no, error: rel_loaded.error}
    end
    set rel_current to parse_lock_text(rel_loaded.text)
    if rel_current.ok is no then
        give back {ok: no, error: "lock is not valid JSON; refusing to remove unverified lock"}
    end
    set rel_pid_info to lock_pid_parse(rel_current.owner)
    if rel_pid_info.ok is no then
        give back {ok: no, error: "lock owner pid is missing or invalid"}
    end
    set rel_owner_pid to rel_pid_info.value
    if rel_owner_pid is not rel_pid_norm then
        give back {ok: no, error: "lock is owned by pid " + to_text(rel_owner_pid)}
    end
    set rel_owner_start to lock_text_field(rel_current.owner, "process_start")
    set rel_owner_boot to lock_text_field(rel_current.owner, "boot_id")
    set rel_owner_token to lock_text_field(rel_current.owner, "token")
    if rel_owner_token is "" then
        give back {ok: no, error: "lock owner metadata is missing; refusing to remove unverified lock"}
    end
    if rel_owner_start is not "" then
        set rel_process to process_start_info(rel_owner_pid)
        if rel_process.ok is no then
            give back {ok: no, error: rel_process.error}
        end
        if rel_process.alive is no then
            give back {ok: no, error: "lock owner process is not running; refusing to remove lock"}
        end
        if constant_time_equal(rel_owner_start, rel_process.start) is no then
            give back {ok: no, error: "lock owner process start time does not match; refusing to remove lock"}
        end
        if rel_owner_boot is not "" and rel_process.boot is not "" and constant_time_equal(rel_owner_boot, rel_process.boot) is no then
            give back {ok: no, error: "lock owner boot identity does not match; refusing to remove lock"}
        end
    end
    set rel_recheck to file_is_safe_regular(rel_path)
    if rel_recheck.ok is no then
        give back {ok: no, error: rel_recheck.error}
    end
    if rel_recheck.exists is no then
        give back {ok: yes, error: nothing}
    end
    set rel_stage to write_exclusive_sidecar(rel_path + ".release", "")
    if rel_stage.ok is no then
        give back {ok: no, error: "cannot choose a release quarantine path for " + rel_path}
    end
    set rel_quarantine to rel_stage.path
    try
        files.rename(rel_path, rel_quarantine)
    catch error of Error rel_problem
        as_remove_quiet(rel_quarantine)
        give back {ok: no, error: "cannot remove lock: " + as_text(rel_problem.message)}
    end
    set rel_qsafe to file_is_safe_regular(rel_quarantine)
    if rel_qsafe.ok is no or rel_qsafe.exists is no then
        restore_lock_quarantine(rel_path, rel_quarantine)
        give back {ok: no, error: "lock changed during release; refusing to remove unverified lock"}
    end
    set rel_qloaded to read_text_file_limited(rel_quarantine, 65536)
    if rel_qloaded.ok is no or constant_time_equal(rel_qloaded.text, rel_loaded.text) is no then
        restore_lock_quarantine(rel_path, rel_quarantine)
        give back {ok: no, error: "lock changed during release; refusing to remove unverified lock"}
    end
    as_remove_quiet(rel_quarantine)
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
    set lhr_key_status to history_checksum_key_status()
    if lhr_key_status.ok is no then
        give back {ok: no, entries: [], valid: 0, invalid: 0, count: 0, size: 0, recovered: no, fresh: no, error: as_text(lhr_key_status.error)}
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
    set ah_key_status to history_checksum_key_status()
    if ah_key_status.ok is no then
        give back {ok: no, appended: no, count: 0, pruned: 0, repaired: 0, recovered: no, error: as_text(ah_key_status.error)}
    end
    set ah_line to encode_history_line_with_key(ah_entry, ah_key_status.key)
    if ah_line is "" then
        set ah_probe to ""
        try
            set ah_probe to json.stringify(ah_entry)
        catch ah_probe_error
            set ah_probe to ""
        end
        if is_text(ah_probe) and length(bytes.from_text(ah_probe)) + 65 > MAX_HISTORY_LINE_BYTES then
            set ah_bytes to length(bytes.from_text(ah_probe)) + 65
            give back {ok: no, appended: no, count: 0, pruned: 0, repaired: 0, recovered: no, error: "history entry is too large: " + to_text(ah_bytes) + " bytes (max " + to_text(MAX_HISTORY_LINE_BYTES) + ")"}
        end
        give back {ok: no, appended: no, count: 0, pruned: 0, repaired: 0, recovered: no, error: "history entry could not be encoded"}
    end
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
        set ah_plan_error to "history entry would exceed the " + to_text(MAX_STATE_FILE_BYTES) + " byte history limit"
        if ah_plan.error is not nothing then
            set ah_plan_error to as_text(ah_plan.error)
        end
        give back {ok: no, appended: no, count: length(ah_existing_entries), pruned: 0, repaired: 0, recovered: no, error: ah_plan_error}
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
        if rh_recovery.restored is yes then
            give back {ok: yes, repaired: rh_recovery.repaired, valid: rh_recovery.valid, invalid: 0, fresh: no, backup: rh_recovery.backup, error: nothing}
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
    if iev_line is "" then
        give back no
    end
    if length(bytes.from_text(iev_line)) > MAX_HISTORY_LINE_BYTES then
        give back no
    end
    give back yes
end
to parse_import_line(pil_line)
    if is_text(pil_line) is no then
        give back nothing
    end
    if contains(pil_line, "\r") then
        give back nothing
    end
    if length(bytes.from_text(pil_line)) > MAX_HISTORY_LINE_BYTES then
        give back nothing
    end
    set pil_checksummed to no
    set pil_separator to text.index_of(pil_line, " ")
    if pil_separator is not nothing then
        if pil_separator > 0 then
            if history_checksum_token_valid(text.slice(pil_line, 0, pil_separator)) is yes then
                set pil_checksummed to yes
            end
        end
    end
    if pil_checksummed is yes then
        set pil_checksum to text.slice(pil_line, 0, pil_separator)
        set pil_body to text.slice(pil_line, pil_separator + 1, length(pil_line) - pil_separator - 1)
        if not starts_with(pil_body, "{") or not ends_with(pil_body, "}") then
            give back nothing
        end
        if history_checksum_matches(pil_body, pil_checksum) is no then
            give back nothing
        end
        set pil_parse to state_json_parse_safe(pil_body, MAX_STATE_JSON_DEPTH, MAX_STATE_JSON_NODES)
        set pil_parsed to nothing
        if pil_parse.ok is yes then
            set pil_parsed to pil_parse.value
        end
        if import_entry_valid(pil_parsed) is yes then
            give back pil_parsed
        end
        give back nothing
    end
    set pil_parse to state_json_parse_safe(pil_line, MAX_STATE_JSON_DEPTH, MAX_STATE_JSON_NODES)
    set pil_parsed to nothing
    if pil_parse.ok is yes then
        set pil_parsed to pil_parse.value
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
    if is_text(pit_text) is no then
        give back {entries: [], invalid: 0, total: 0}
    end
    set pit_clean to strip_bom(pit_text)
    if starts_with(trim(pit_clean), "[") then
        set pit_parse to state_json_parse_safe(pit_clean, MAX_STATE_JSON_DEPTH, MAX_STATE_JSON_NODES)
        set pit_parsed to nothing
        if pit_parse.ok is yes then
            set pit_parsed to pit_parse.value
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
    for each pit_raw_line in text.split(pit_clean, "\n")
        set pit_line to history_line_strip_ending_cr(pit_raw_line)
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
    set ih_key_status to history_checksum_key_status()
    if ih_key_status.ok is no then
        give back {ok: no, imported: 0, invalid: 0, total: 0, existing: 0, count: 0, dropped: 0, limit: 0, source: ih_source, target: ih_target, recovered: no, backup: "", error: as_text(ih_key_status.error)}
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
        set ih_plan_error to "import would exceed the " + to_text(MAX_STATE_FILE_BYTES) + " byte history limit"
        if ih_plan.error is not nothing then
            set ih_plan_error to as_text(ih_plan.error)
        end
        give back {ok: no, imported: 0, invalid: ih_parsed.invalid, total: ih_parsed.total, existing: ih_existing_count, count: ih_existing_count, dropped: 0, limit: ih_wanted_limit, source: ih_source, target: ih_target, recovered: ih_recovered, backup: "", error: ih_plan_error}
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
