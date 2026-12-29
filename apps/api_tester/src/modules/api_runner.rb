import ApiRequests
import ApiAssertions
constant DEFAULT_RETRIES to 0
constant MAX_RETRIES to 10
constant DEFAULT_RETRY_DELAY to 0
constant MAX_RETRY_DELAY to 60
constant DEFAULT_CONCURRENCY to 1
constant MAX_CONCURRENCY to 64
constant DEFAULT_MAX_REQUESTS to 0
constant MAX_REQUESTS_LIMIT to 100000
constant DEFAULT_MAX_FAILURES to 0
constant MAX_FAILURES_LIMIT to 100000
constant MAX_RETAINED_RESPONSE_BYTES to 4194304
to ar_finite(af_value)
    if is_number(af_value) is no then
        give back no
    end
    if af_value is not af_value then
        give back no
    end
    if af_value - af_value is not 0 then
        give back no
    end
    give back yes
end
to ar_text(atx_value)
    if atx_value is nothing then
        give back ""
    end
    give back to_text(atx_value)
end
to ar_record_get(arg_record, arg_name, arg_fallback)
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
to ar_number_or(ano_value, ano_fallback)
    if is_number(ano_value) then
        if ar_finite(ano_value) is yes then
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
    if ar_finite(ano_parsed) is no then
        give back ano_fallback
    end
    give back ano_parsed
end
to ar_clamp(acl_value, acl_low, acl_high)
    if ar_finite(acl_value) is no then
        if ar_finite(acl_low) is yes then
            give back acl_low
        end
        give back 0
    end
    if ar_finite(acl_low) is yes then
        if acl_value < acl_low then
            give back acl_low
        end
    end
    if ar_finite(acl_high) is yes then
        if acl_value > acl_high then
            give back acl_high
        end
    end
    give back acl_value
end
to ar_int(ai_value, ai_fallback)
    set ai_number to ar_number_or(ai_value, ai_fallback)
    if ar_finite(ai_number) is no then
        give back 0
    end
    set ai_floor to math.floor(ai_number)
    if ar_finite(ai_floor) is no then
        give back 0
    end
    give back ai_floor
end
to ar_bool(ab_value, ab_fallback)
    if ab_value is yes or ab_value is no then
        give back ab_value
    end
    give back ab_fallback
end
to normalize_options(nrm_raw)
    set nrm_options to {retries: DEFAULT_RETRIES, retry_delay: DEFAULT_RETRY_DELAY, concurrency: DEFAULT_CONCURRENCY, fail_fast: no, dry_run: no, fail_empty: no, filter: "", tag: "", max_requests: DEFAULT_MAX_REQUESTS, max_failures: DEFAULT_MAX_FAILURES}
    if is_record(nrm_raw) is no then
        give back nrm_options
    end
    set nrm_options.retries to ar_clamp(ar_int(ar_record_get(nrm_raw, "retries", DEFAULT_RETRIES), DEFAULT_RETRIES), 0, MAX_RETRIES)
    set nrm_options.retry_delay to ar_clamp(ar_number_or(ar_record_get(nrm_raw, "retry_delay", DEFAULT_RETRY_DELAY), DEFAULT_RETRY_DELAY), 0, MAX_RETRY_DELAY)
    set nrm_options.concurrency to ar_clamp(ar_int(ar_record_get(nrm_raw, "concurrency", DEFAULT_CONCURRENCY), DEFAULT_CONCURRENCY), 1, MAX_CONCURRENCY)
    set nrm_options.fail_fast to ar_bool(ar_record_get(nrm_raw, "fail_fast", no), no)
    set nrm_options.dry_run to ar_bool(ar_record_get(nrm_raw, "dry_run", no), no)
    set nrm_options.fail_empty to ar_bool(ar_record_get(nrm_raw, "fail_empty", no), no)
    set nrm_options.filter to ar_text(ar_record_get(nrm_raw, "filter", ""))
    set nrm_options.tag to ar_text(ar_record_get(nrm_raw, "tag", ""))
    set nrm_options.max_requests to ar_clamp(ar_int(ar_record_get(nrm_raw, "max_requests", DEFAULT_MAX_REQUESTS), DEFAULT_MAX_REQUESTS), 0, MAX_REQUESTS_LIMIT)
    set nrm_options.max_failures to ar_clamp(ar_int(ar_record_get(nrm_raw, "max_failures", DEFAULT_MAX_FAILURES), DEFAULT_MAX_FAILURES), 0, MAX_FAILURES_LIMIT)
    give back nrm_options
end
to request_matches(rm_request, rm_filter_text, rm_tag_text)
    set rm_wanted_filter to lowercase(trim(ar_text(rm_filter_text)))
    set rm_wanted_tag to lowercase(trim(ar_text(rm_tag_text)))
    if rm_wanted_filter is not "" then
        set rm_haystack to lowercase(ar_text(ar_record_get(rm_request, "name", "")) + " " + ar_text(ar_record_get(rm_request, "url", "")))
        if contains(rm_haystack, rm_wanted_filter) is no then
            give back no
        end
    end
    if rm_wanted_tag is not "" then
        set rm_tags to ar_record_get(rm_request, "tags", [])
        set rm_found to no
        if is_list(rm_tags) then
            for each rm_tag in rm_tags
                if lowercase(trim(ar_text(rm_tag))) is rm_wanted_tag then
                    set rm_found to yes
                end
            end
        end
        if rm_found is no then
            give back no
        end
    end
    give back yes
end
to filter_requests(fil_requests, fil_filter_text, fil_tag_text)
    set fil_selected to []
    if is_list(fil_requests) is no then
        give back fil_selected
    end
    for each fil_request in fil_requests
        if request_matches(fil_request, fil_filter_text, fil_tag_text) is yes then
            append("fil_selected", fil_request)
        end
    end
    give back fil_selected
end
to schedule_batches(sb_requests, sb_concurrency)
    set sb_batches to []
    if is_list(sb_requests) is no then
        give back sb_batches
    end
    set sb_width to ar_clamp(ar_int(sb_concurrency, DEFAULT_CONCURRENCY), 1, MAX_CONCURRENCY)
    set sb_index to 0
    while sb_index < length(sb_requests)
        set sb_batch to []
        set sb_offset to 0
        while sb_offset < sb_width and sb_index < length(sb_requests)
            append("sb_batch", sb_requests[sb_index])
            set sb_index to sb_index + 1
            set sb_offset to sb_offset + 1
        end
        append("sb_batches", sb_batch)
    end
    give back sb_batches
end
to request_retries(rr_request, rr_options)
    set rr_override to ar_record_get(rr_request, "retries", nothing)
    if ar_finite(rr_override) is yes then
        give back ar_clamp(math.floor(rr_override), 0, MAX_RETRIES)
    end
    set rr_option to ar_record_get(rr_options, "retries", DEFAULT_RETRIES)
    if ar_finite(rr_option) is no then
        give back 0
    end
    give back ar_clamp(math.floor(rr_option), 0, MAX_RETRIES)
end
to request_retry_delay(rrd_request, rrd_options)
    set rrd_override to ar_record_get(rrd_request, "retry_delay", nothing)
    if ar_finite(rrd_override) is yes then
        give back ar_clamp(rrd_override, 0, MAX_RETRY_DELAY)
    end
    set rrd_option to ar_record_get(rrd_options, "retry_delay", DEFAULT_RETRY_DELAY)
    if ar_finite(rrd_option) is no then
        give back 0
    end
    give back ar_clamp(rrd_option, 0, MAX_RETRY_DELAY)
end
to bound_retained_response(brr_response, brr_remaining)
    if is_record(brr_response) is no then
        give back brr_response
    end
    set brr_body to ar_text(ar_record_get(brr_response, "body", ""))
    set brr_cap to 0
    if ar_finite(brr_remaining) is yes then
        set brr_cap to math.floor(brr_remaining)
    end
    if brr_cap < 0 then
        set brr_cap to 0
    end
    if length(bytes.from_text(brr_body)) <= brr_cap then
        give back {ok: ar_record_get(brr_response, "ok", no), request: ar_record_get(brr_response, "request", nothing), body: brr_body, error: ar_record_get(brr_response, "error", nothing), attempts: ar_record_get(brr_response, "attempts", 0), retried: ar_record_get(brr_response, "retried", no), retry_errors: ar_record_get(brr_response, "retry_errors", []), truncated: ar_record_get(brr_response, "truncated", no)}
    end
    set brr_suffix to "\n[api_tester: report body budget exceeded]"
    set brr_suffix_bytes to length(bytes.from_text(brr_suffix))
    set brr_kept to ""
    set brr_tail to ""
    if brr_cap > brr_suffix_bytes then
        set brr_tail to brr_suffix
        set brr_allowed to brr_cap - brr_suffix_bytes
        set brr_char_count to length(brr_body)
        while brr_char_count > 0
            set brr_candidate to text.slice(brr_body, 0, brr_char_count)
            if length(bytes.from_text(brr_candidate)) <= brr_allowed then
                set brr_kept to brr_candidate
                break
            end
            set brr_char_count to math.floor(brr_char_count / 2)
        end
    end
    if length(bytes.from_text(brr_kept + brr_tail)) > brr_cap then
        set brr_kept to ""
        set brr_tail to ""
    end
    give back {ok: ar_record_get(brr_response, "ok", no), request: ar_record_get(brr_response, "request", nothing), body: brr_kept + brr_tail, error: ar_record_get(brr_response, "error", nothing), attempts: ar_record_get(brr_response, "attempts", 0), retried: ar_record_get(brr_response, "retried", no), retry_errors: ar_record_get(brr_response, "retry_errors", []), truncated: yes}
end
to execute_with_retries(ewr_request, ewr_transport, ewr_options, ewr_sleeper)
    import ApiRequests
    set ewr_options to normalize_options(ewr_options)
    set ewr_retries to request_retries(ewr_request, ewr_options)
    set ewr_delay to request_retry_delay(ewr_request, ewr_options)
    set ewr_attempts to 0
    set ewr_errors to []
    set ewr_response to nothing
    while ewr_attempts <= ewr_retries
        set ewr_attempts to ewr_attempts + 1
        set ewr_response to ApiRequests.execute(ewr_request, ewr_transport)
        if ewr_response.ok is yes then
            break
        end
        append("ewr_errors", ar_text(ewr_response.error))
        if ewr_attempts <= ewr_retries then
            if ewr_delay > 0 and ewr_sleeper is not nothing then
                ewr_sleeper(ewr_delay * ewr_attempts)
            end
        end
    end
    if ewr_response is nothing then
        set ewr_clone to ApiRequests.clone_request_value_checked(ewr_request)
        if ewr_clone.ok is yes then
            set ewr_response to {ok: no, request: ewr_clone.value, body: "", error: "request was not executed"}
        else
            set ewr_response to {ok: no, request: nothing, body: "", error: "cannot clone request: " + to_text(ewr_clone.error)}
        end
    end
    set ewr_retried to no
    if ewr_attempts > 1 then
        set ewr_retried to yes
    end
    give back {ok: ewr_response.ok, request: ewr_response.request, body: ewr_response.body, error: ewr_response.error, attempts: ewr_attempts, retried: ewr_retried, retry_errors: ewr_errors}
end
to run_suite(rsx_suite, rsx_transport, rsx_raw_options, rsx_sleeper)
    import ApiRequests
    import ApiAssertions
    set rsx_options to normalize_options(rsx_raw_options)
    if is_record(rsx_suite) is no then
        give back {name: "api_tester", requests: [], total_requests: 0, selected_requests: 0, passed_requests: 0, failed_requests: 0, skipped_requests: 0, not_run: 0, filtered_out: 0, total_assertions: 0, passed_assertions: 0, failed_assertions: 0, retries_used: 0, batches: 0, batch_sizes: [], concurrency: rsx_options.concurrency, max_failures: rsx_options.max_failures, empty: yes, fail_empty: rsx_options.fail_empty, ok: no, dry_run: rsx_options.dry_run, error: "suite must be an object with a requests list"}
    end
    set rsx_all to ar_record_get(rsx_suite, "requests", nothing)
    if is_list(rsx_all) is no then
        give back {name: ar_record_get(rsx_suite, "name", "api_tester"), requests: [], total_requests: 0, selected_requests: 0, passed_requests: 0, failed_requests: 0, skipped_requests: 0, not_run: 0, filtered_out: 0, total_assertions: 0, passed_assertions: 0, failed_assertions: 0, retries_used: 0, batches: 0, batch_sizes: [], concurrency: rsx_options.concurrency, max_failures: rsx_options.max_failures, empty: yes, fail_empty: rsx_options.fail_empty, ok: no, dry_run: rsx_options.dry_run, error: "suite requests must be a list"}
    end
    if length(rsx_all) > MAX_REQUESTS_LIMIT then
        give back {name: ar_record_get(rsx_suite, "name", "api_tester"), requests: [], total_requests: 0, selected_requests: 0, passed_requests: 0, failed_requests: 0, skipped_requests: 0, not_run: 0, filtered_out: 0, total_assertions: 0, passed_assertions: 0, failed_assertions: 0, retries_used: 0, batches: 0, batch_sizes: [], concurrency: rsx_options.concurrency, max_failures: rsx_options.max_failures, empty: yes, fail_empty: rsx_options.fail_empty, ok: no, dry_run: rsx_options.dry_run, error: "suite exceeds maximum request limit"}
    end
    set rsx_selected to filter_requests(rsx_all, rsx_options.filter, rsx_options.tag)
    set rsx_filtered_out to length(rsx_all) - length(rsx_selected)
    set rsx_prefilter_out to 0
    if ar_bool(ar_record_get(rsx_suite, "prefiltered", no), no) is yes then
        set rsx_prefilter_filtered to ar_int(ar_record_get(rsx_suite, "filtered_out", 0), 0)
        set rsx_prefilter_limited to ar_int(ar_record_get(rsx_suite, "limited_out", 0), 0)
        if rsx_prefilter_filtered > 0 then
            set rsx_prefilter_out to rsx_prefilter_out + rsx_prefilter_filtered
        end
        if rsx_prefilter_limited > 0 then
            set rsx_prefilter_out to rsx_prefilter_out + rsx_prefilter_limited
        end
    end
    set rsx_limited_out to 0
    if rsx_options.max_requests > 0 and length(rsx_selected) > rsx_options.max_requests then
        set rsx_limited to []
        set rsx_limit_index to 0
        while rsx_limit_index < rsx_options.max_requests
            append("rsx_limited", rsx_selected[rsx_limit_index])
            set rsx_limit_index to rsx_limit_index + 1
        end
        set rsx_limited_out to length(rsx_selected) - rsx_options.max_requests
        set rsx_selected to rsx_limited
    end
    set rsx_batches to schedule_batches(rsx_selected, rsx_options.concurrency)
    set rsx_batch_sizes to []
    for each rsx_planned_batch in rsx_batches
        append("rsx_batch_sizes", length(rsx_planned_batch))
    end
    set rsx_entries to []
    set rsx_total_assertions to 0
    set rsx_passed_assertions to 0
    set rsx_failed_assertions to 0
    set rsx_passed_requests to 0
    set rsx_failed_requests to 0
    set rsx_skipped_requests to 0
    set rsx_retries_used to 0
    set rsx_retained_body_bytes to 0
    set rsx_fail_fast_hit to no
    set rsx_error to nothing
    set rsx_batch_index to 0
    while rsx_batch_index < length(rsx_batches) and rsx_fail_fast_hit is no
        set rsx_batch to rsx_batches[rsx_batch_index]
        set rsx_request_index to 0
        while rsx_request_index < length(rsx_batch) and rsx_fail_fast_hit is no
            set rsx_request to rsx_batch[rsx_request_index]
            set rsx_clone to ApiRequests.clone_request_value_checked(rsx_request)
            if rsx_clone.ok is no then
                set rsx_error to "cannot clone request: " + to_text(rsx_clone.error)
                set rsx_failed_requests to rsx_failed_requests + 1
                set rsx_fail_fast_hit to yes
                break
            end
            set rsx_safe_request to rsx_clone.value
            set rsx_response to nothing
            set rsx_assertion_results to []
            if rsx_options.dry_run is yes then
                set rsx_response to {ok: yes, request: rsx_safe_request, body: "", error: nothing, attempts: 0, retried: no, retry_errors: []}
            else
                set rsx_full_response to execute_with_retries(rsx_safe_request, rsx_transport, rsx_options, rsx_sleeper)
                set rsx_assertion_results to ApiAssertions.run_assertions(rsx_full_response, ar_record_get(rsx_safe_request, "assertions", []))
                set rsx_remaining_body to MAX_RETAINED_RESPONSE_BYTES - rsx_retained_body_bytes
                if rsx_remaining_body < 0 then
                    set rsx_remaining_body to 0
                end
                set rsx_response to bound_retained_response(rsx_full_response, rsx_remaining_body)
                set rsx_retained_body_bytes to rsx_retained_body_bytes + length(bytes.from_text(ar_text(rsx_response.body)))
                if rsx_retained_body_bytes > MAX_RETAINED_RESPONSE_BYTES then
                    set rsx_retained_body_bytes to MAX_RETAINED_RESPONSE_BYTES
                end
            end
            set rsx_entry_passed to 0
            set rsx_entry_failed to 0
            for each rsx_assertion in rsx_assertion_results
                set rsx_total_assertions to rsx_total_assertions + 1
                if rsx_assertion.passed is yes then
                    set rsx_passed_assertions to rsx_passed_assertions + 1
                    set rsx_entry_passed to rsx_entry_passed + 1
                else
                    set rsx_failed_assertions to rsx_failed_assertions + 1
                    set rsx_entry_failed to rsx_entry_failed + 1
                end
            end
            set rsx_entry_ok to rsx_response.ok
            if rsx_entry_failed > 0 then
                set rsx_entry_ok to no
            end
            if rsx_options.dry_run is yes then
                set rsx_entry_ok to yes
                set rsx_skipped_requests to rsx_skipped_requests + 1
            end
            if rsx_entry_ok is yes then
                set rsx_passed_requests to rsx_passed_requests + 1
            else
                set rsx_failed_requests to rsx_failed_requests + 1
                if rsx_options.fail_fast is yes then
                    set rsx_fail_fast_hit to yes
                end
                if rsx_options.max_failures > 0 and rsx_failed_requests >= rsx_options.max_failures then
                    set rsx_fail_fast_hit to yes
                end
            end
            set rsx_attempts_used to ar_record_get(rsx_response, "attempts", 1)
            if rsx_attempts_used > 1 then
                set rsx_retries_used to rsx_retries_used + rsx_attempts_used - 1
            end
            set rsx_entry_name to ar_record_get(rsx_safe_request, "name", "")
            if ar_text(rsx_entry_name) is "" then
                set rsx_entry_name to ar_text(ar_record_get(rsx_safe_request, "method", "GET")) + " " + ar_text(ar_record_get(rsx_safe_request, "url", ""))
            end
            set rsx_report_clone to ApiRequests.clone_request_value_checked(rsx_safe_request)
            if rsx_report_clone.ok is no then
                set rsx_error to "cannot clone request: " + to_text(rsx_report_clone.error)
                set rsx_failed_requests to rsx_failed_requests + 1
                set rsx_fail_fast_hit to yes
                break
            end
            append("rsx_entries", {name: rsx_entry_name, request: rsx_report_clone.value, response: rsx_response, assertions: rsx_assertion_results, passed: rsx_entry_passed, failed: rsx_entry_failed, ok: rsx_entry_ok, attempts: rsx_attempts_used, retried: ar_record_get(rsx_response, "retried", no), batch: rsx_batch_index + 1, skipped: rsx_options.dry_run})
            set rsx_request_index to rsx_request_index + 1
        end
        set rsx_batch_index to rsx_batch_index + 1
    end
    set rsx_not_run to length(rsx_selected) - length(rsx_entries)
    set rsx_empty to no
    if length(rsx_entries) is 0 then
        set rsx_empty to yes
    end
    set rsx_ok to no
    if rsx_failed_requests is 0 and rsx_not_run is 0 then
        set rsx_ok to yes
    end
    if rsx_options.fail_empty is yes and rsx_empty is yes then
        set rsx_ok to no
    end
    if rsx_error is not nothing then
        set rsx_ok to no
    end
    give back {name: ar_record_get(rsx_suite, "name", "api_tester"), requests: rsx_entries, total_requests: length(rsx_entries), selected_requests: length(rsx_selected), passed_requests: rsx_passed_requests, failed_requests: rsx_failed_requests, skipped_requests: rsx_skipped_requests, not_run: rsx_not_run, filtered_out: rsx_filtered_out + rsx_limited_out + rsx_prefilter_out, total_assertions: rsx_total_assertions, passed_assertions: rsx_passed_assertions, failed_assertions: rsx_failed_assertions, retries_used: rsx_retries_used, batches: length(rsx_batches), batch_sizes: rsx_batch_sizes, concurrency: rsx_options.concurrency, max_failures: rsx_options.max_failures, empty: rsx_empty, fail_empty: rsx_options.fail_empty, ok: rsx_ok, dry_run: rsx_options.dry_run, error: rsx_error}
end
export all
