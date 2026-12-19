module ApiRequests
    constant MAX_REQUEST_RETRIES to 10
    constant MAX_REQUEST_RETRY_DELAY to 60
    constant MAX_SUITE_FILE_BYTES to 8388608
    constant MAX_SUITE_REQUESTS to 100000
    constant MAX_RESPONSE_BYTES to 1048576
    constant MAX_RESPONSE_CHARS to 262144
    to code_unit(code_value)
        if is_number(code_value) is no then
            give back 0
        end
        give back math.floor(code_value)
    end
    to utf8_codepoint(uc_value)
        set uc_bytes to bytes.from_text(to_text(uc_value))
        set uc_count to length(uc_bytes)
        if uc_count <= 0 then
            give back 0
        end
        if uc_count is 1 then
            give back uc_bytes[0]
        end
        if uc_count is 2 then
            give back uc_bytes[0] % 32 * 64 + uc_bytes[1] % 64
        end
        if uc_count is 3 then
            give back uc_bytes[0] % 16 * 4096 + uc_bytes[1] % 64 * 64 + uc_bytes[2] % 64
        end
        if uc_count is 4 then
            give back uc_bytes[0] % 8 * 262144 + uc_bytes[1] % 64 * 4096 + uc_bytes[2] % 64 * 64 + uc_bytes[3] % 64
        end
        give back 0
    end
    to unsafe_url_codepoint(uc_value)
        set uu_code to code_unit(uc_value)
        if uu_code <= 32 then
            give back yes
        end
        if uu_code is 127 then
            give back yes
        end
        if uu_code >= 128 and uu_code <= 159 then
            give back yes
        end
        if uu_code is 173 or uu_code is 1564 then
            give back yes
        end
        if uu_code >= 8203 and uu_code <= 8207 then
            give back yes
        end
        if uu_code >= 8232 and uu_code <= 8238 then
            give back yes
        end
        if uu_code >= 8288 and uu_code <= 8297 then
            give back yes
        end
        if uu_code is 65279 then
            give back yes
        end
        if uu_code >= 65529 and uu_code <= 65531 then
            give back yes
        end
        give back no
    end
    to url_has_forbidden_characters(uh_value)
        set uh_source to to_text(uh_value)
        set uh_index to 0
        while uh_index < length(uh_source)
            set uh_char to text.slice(uh_source, uh_index, 1)
            if unsafe_url_codepoint(utf8_codepoint(uh_char)) is yes then
                give back yes
            end
            set uh_index to uh_index + 1
        end
        give back no
    end
    to url_first_index(ufi_text, ufi_needles, ufi_fallback)
        set ufi_best to ufi_fallback
        for each ufi_needle in ufi_needles
            set ufi_found to text.index_of(ufi_text, ufi_needle)
            if ufi_found is not nothing then
                if ufi_found < ufi_best then
                    set ufi_best to ufi_found
                end
            end
        end
        give back ufi_best
    end
    to url_port_valid(upv_port)
        if upv_port is "" then
            give back no
        end
        if regex.is_match(upv_port, "^[0-9]+$") is no then
            give back no
        end
        set upv_number to nothing
        try
            set upv_number to to_number(upv_port)
        catch upv_error
            give back no
        end
        if upv_number < 1 or upv_number > 65535 then
            give back no
        end
        give back yes
    end
    to url_host_valid(uhv_host)
        if uhv_host is "" then
            give back no
        end
        if regex.is_match(uhv_host, "^[.]+$") then
            give back no
        end
        if starts_with(uhv_host, ".") then
            give back no
        end
        if contains(uhv_host, "..") then
            give back no
        end
        set uhv_i to 0
        while uhv_i < length(uhv_host)
            set uhv_char to text.slice(uhv_host, uhv_i, 1)
            if uhv_char is "\\" or uhv_char is "\"" or uhv_char is "'" or uhv_char is "<" or uhv_char is ">" or uhv_char is "`" or uhv_char is "{" or uhv_char is "}" or uhv_char is "|" or uhv_char is "^" or uhv_char is "[" or uhv_char is "]" then
                give back no
            end
            set uhv_i to uhv_i + 1
        end
        give back yes
    end
    to url_authority_checked(uac_rest, uac_index)
        set uac_end to url_first_index(uac_rest, ["/", "?", "#"], length(uac_rest))
        set uac_authority to text.slice(uac_rest, 0, uac_end)
        if uac_authority is "" then
            give back {ok: no, error: "request " + to_text(uac_index) + " url must include a host"}
        end
        set uac_hostport to uac_authority
        set uac_search to 0
        while uac_search < length(uac_authority)
            set uac_rel to text.index_of(text.slice(uac_authority, uac_search, length(uac_authority) - uac_search), "@")
            if uac_rel is nothing then
                break
            end
            set uac_search to uac_search + uac_rel + 1
            set uac_hostport to text.slice(uac_authority, uac_search, length(uac_authority) - uac_search)
        end
        if uac_hostport is "" then
            give back {ok: no, error: "request " + to_text(uac_index) + " url must include a host"}
        end
        set uac_host to uac_hostport
        set uac_port to ""
        set uac_port_present to no
        if starts_with(uac_hostport, "[") then
            set uac_close to text.index_of(uac_hostport, "]")
            if uac_close is nothing then
                give back {ok: no, error: "request " + to_text(uac_index) + " url has an invalid host"}
            end
            set uac_host to text.slice(uac_hostport, 1, uac_close - 1)
            set uac_after to text.slice(uac_hostport, uac_close + 1, length(uac_hostport) - uac_close - 1)
            if uac_after is not "" then
                if starts_with(uac_after, ":") is no then
                    give back {ok: no, error: "request " + to_text(uac_index) + " url has an invalid host"}
                end
                set uac_port to text.slice(uac_after, 1, length(uac_after) - 1)
                set uac_port_present to yes
            end
        else
            set uac_colon to text.index_of(uac_hostport, ":")
            if uac_colon is not nothing then
                set uac_host to text.slice(uac_hostport, 0, uac_colon)
                set uac_port to text.slice(uac_hostport, uac_colon + 1, length(uac_hostport) - uac_colon - 1)
                set uac_port_present to yes
                if text.index_of(uac_port, ":") is not nothing then
                    give back {ok: no, error: "request " + to_text(uac_index) + " url has an invalid host"}
                end
            end
        end
        if url_host_valid(uac_host) is no then
            give back {ok: no, error: "request " + to_text(uac_index) + " url has an invalid host"}
        end
        if uac_port_present is yes then
            if url_port_valid(uac_port) is no then
                give back {ok: no, error: "request " + to_text(uac_index) + " url has an invalid port"}
            end
        end
        give back {ok: yes, error: nothing}
    end
    to normalize_method(rm_method)
        if rm_method is nothing then
            give back "GET"
        end
        set rm_text to uppercase(trim(to_text(rm_method)))
        if rm_text is "" then
            give back "GET"
        end
        give back rm_text
    end
    to normalize_body(rb_body)
        if rb_body is nothing then
            give back nothing
        end
        if is_text(rb_body) then
            give back rb_body
        end
        if is_record(rb_body) or is_list(rb_body) then
            give back json.stringify(rb_body)
        end
        give back to_text(rb_body)
    end
    to clamp_request_retries(cr_value)
        set cr_number to code_unit(cr_value)
        if cr_number < 0 then
            give back 0
        end
        if cr_number > MAX_REQUEST_RETRIES then
            give back MAX_REQUEST_RETRIES
        end
        give back cr_number
    end
    to clamp_request_retry_delay(crd_value)
        if is_number(crd_value) is no then
            give back 0
        end
        if crd_value < 0 then
            give back 0
        end
        if crd_value > MAX_REQUEST_RETRY_DELAY then
            give back MAX_REQUEST_RETRY_DELAY
        end
        give back crd_value
    end
    to clone_request_value(crv_value)
        try
            give back json.parse(json.stringify(crv_value))
        catch crv_error
            give back crv_value
        end
    end
    to optional_count(oc_value, oc_label, oc_index)
        if oc_value is nothing then
            give back {ok: yes, value: nothing, error: nothing}
        end
        if is_number(oc_value) then
            set oc_number to math.floor(oc_value)
            if oc_number < 0 then
                give back {ok: no, value: nothing, error: "request " + to_text(oc_index) + " " + oc_label + " must not be negative"}
            end
            give back {ok: yes, value: clamp_request_retries(oc_number), error: nothing}
        end
        if is_text(oc_value) then
            if regex.is_match(trim(oc_value), "^[0-9]+$") then
                set oc_number to nothing
                try
                    set oc_number to to_number(trim(oc_value))
                catch oc_error
                    give back {ok: no, value: nothing, error: "request " + to_text(oc_index) + " " + oc_label + " is too large"}
                end
                give back {ok: yes, value: clamp_request_retries(oc_number), error: nothing}
            end
        end
        give back {ok: no, value: nothing, error: "request " + to_text(oc_index) + " " + oc_label + " must be a whole number"}
    end
    to optional_decimal(od_value, od_label, od_index)
        if od_value is nothing then
            give back {ok: yes, value: nothing, error: nothing}
        end
        if is_number(od_value) then
            if od_value < 0 then
                give back {ok: no, value: nothing, error: "request " + to_text(od_index) + " " + od_label + " must not be negative"}
            end
            give back {ok: yes, value: clamp_request_retry_delay(od_value), error: nothing}
        end
        if is_text(od_value) then
            if regex.is_match(trim(od_value), "^[0-9]+(\\.[0-9]+)?$") then
                set od_number to nothing
                try
                    set od_number to to_number(trim(od_value))
                catch od_error
                    give back {ok: no, value: nothing, error: "request " + to_text(od_index) + " " + od_label + " is too large"}
                end
                give back {ok: yes, value: clamp_request_retry_delay(od_number), error: nothing}
            end
        end
        give back {ok: no, value: nothing, error: "request " + to_text(od_index) + " " + od_label + " must be a number"}
    end
    to request_tags(rt_value, rt_index)
        set rt_tags to []
        if rt_value is nothing then
            give back {ok: yes, tags: rt_tags, error: nothing}
        end
        if is_list(rt_value) is no then
            give back {ok: no, tags: rt_tags, error: "request " + to_text(rt_index) + " tags must be a list"}
        end
        for each rt_tag in rt_value
            if is_text(rt_tag) then
                set rt_clean to trim(rt_tag)
                if rt_clean is not "" then
                    append("rt_tags", rt_clean)
                end
            else
                give back {ok: no, tags: rt_tags, error: "request " + to_text(rt_index) + " tags must contain text values"}
            end
        end
        give back {ok: yes, tags: rt_tags, error: nothing}
    end
    to request_text_without_bom(rbw_text)
        if is_text(rbw_text) is no then
            give back ""
        end
        if length(rbw_text) >= 1 then
            if text.slice(rbw_text, 0, 1) is "\uFEFF" then
                give back text.slice(rbw_text, 1, length(rbw_text) - 1)
            end
        end
        give back rbw_text
    end
    to validate_url(vu_value, vu_index)
        if is_text(vu_value) is no then
            give back {ok: no, url: "", error: "request " + to_text(vu_index) + " url must be text"}
        end
        if url_has_forbidden_characters(vu_value) is yes then
            give back {ok: no, url: "", error: "request " + to_text(vu_index) + " url must not contain whitespace or control characters"}
        end
        if contains(vu_value, "\\") then
            give back {ok: no, url: "", error: "request " + to_text(vu_index) + " url must not contain backslashes"}
        end
        set vu_url to vu_value
        if vu_url is "" then
            give back {ok: no, url: "", error: "request " + to_text(vu_index) + " has an empty URL"}
        end
        set vu_lower to lowercase(vu_url)
        set vu_rest to ""
        if starts_with(vu_lower, "http://") then
            set vu_rest to text.slice(vu_url, 7, length(vu_url) - 7)
        else if starts_with(vu_lower, "https://") then
            set vu_rest to text.slice(vu_url, 8, length(vu_url) - 8)
        else
            give back {ok: no, url: "", error: "request " + to_text(vu_index) + " url scheme must be http or https"}
        end
        set vu_checked to url_authority_checked(vu_rest, vu_index)
        if vu_checked.ok is no then
            give back {ok: no, url: "", error: vu_checked.error}
        end
        give back {ok: yes, url: vu_url, error: nothing}
    end
    to parse_request(pr_raw, pr_index)
        if is_text(pr_raw) then
            set pr_text_checked to validate_url(pr_raw, pr_index)
            if pr_text_checked.ok is no then
                give back {ok: no, request: nothing, error: pr_text_checked.error}
            end
            set pr_text to pr_text_checked.url
            give back {ok: yes, request: {id: nothing, name: "GET " + pr_text, method: "GET", url: pr_text, body: nothing, assertions: [], tags: [], retries: nothing, retry_delay: nothing}, error: nothing}
        end
        if is_record(pr_raw) is no then
            give back {ok: no, request: nothing, error: "request " + to_text(pr_index) + " must be an object or a URL text"}
        end
        set pr_method to normalize_method(pr_raw.method)
        if pr_method is not "GET" and pr_method is not "POST" then
            give back {ok: no, request: nothing, error: "request " + to_text(pr_index) + " uses unsupported method " + pr_method}
        end
        set pr_url_checked to validate_url(pr_raw.url, pr_index)
        if pr_url_checked.ok is no then
            give back {ok: no, request: nothing, error: pr_url_checked.error}
        end
        set pr_url to pr_url_checked.url
        set pr_id to nothing
        if pr_raw.id is not nothing then
            if is_text(pr_raw.id) is no then
                give back {ok: no, request: nothing, error: "request " + to_text(pr_index) + " id must be text"}
            end
            if trim(pr_raw.id) is not "" then
                set pr_id to trim(pr_raw.id)
            end
        end
        set pr_body to normalize_body(pr_raw.body)
        if pr_method is "GET" then
            if pr_body is not nothing then
                if trim(to_text(pr_body)) is not "" then
                    give back {ok: no, request: nothing, error: "request " + to_text(pr_index) + " is GET but has a body; use POST"}
                end
            end
            set pr_body to nothing
        end
        if pr_method is "POST" and pr_body is nothing then
            set pr_body to ""
        end
        set pr_assertions to []
        if pr_raw.assertions is not nothing then
            if is_list(pr_raw.assertions) is no then
                give back {ok: no, request: nothing, error: "request " + to_text(pr_index) + " assertions must be a list"}
            end
            for each pr_assertion in pr_raw.assertions
                append("pr_assertions", clone_request_value(pr_assertion))
            end
        end
        set pr_tags_parsed to request_tags(pr_raw.tags, pr_index)
        if pr_tags_parsed.ok is no then
            give back {ok: no, request: nothing, error: pr_tags_parsed.error}
        end
        set pr_retries_parsed to optional_count(pr_raw.retries, "retries", pr_index)
        if pr_retries_parsed.ok is no then
            give back {ok: no, request: nothing, error: pr_retries_parsed.error}
        end
        set pr_delay_parsed to optional_decimal(pr_raw.retry_delay, "retry delay", pr_index)
        if pr_delay_parsed.ok is no then
            give back {ok: no, request: nothing, error: pr_delay_parsed.error}
        end
        set pr_name to pr_method + " " + pr_url
        if is_text(pr_raw.name) then
            if trim(pr_raw.name) is not "" then
                set pr_name to trim(pr_raw.name)
            end
        end
        give back {ok: yes, request: {id: pr_id, name: pr_name, method: pr_method, url: pr_url, body: pr_body, assertions: pr_assertions, tags: pr_tags_parsed.tags, retries: pr_retries_parsed.value, retry_delay: pr_delay_parsed.value}, error: nothing}
    end
    to request_matches_selector(rms_request, rms_filter_text, rms_tag_text)
        if is_record(rms_request) is no then
            give back no
        end
        set rms_filter to lowercase(trim(to_text(rms_filter_text)))
        set rms_tag to lowercase(trim(to_text(rms_tag_text)))
        if rms_filter is not "" then
            set rms_haystack to lowercase(to_text(rms_request.name) + " " + to_text(rms_request.url))
            if contains(rms_haystack, rms_filter) is no then
                give back no
            end
        end
        if rms_tag is not "" then
            set rms_tags to rms_request.tags
            set rms_found to no
            if is_list(rms_tags) then
                for each rms_item in rms_tags
                    if lowercase(trim(to_text(rms_item))) is rms_tag then
                        set rms_found to yes
                    end
                end
            end
            if rms_found is no then
                give back no
            end
        end
        give back yes
    end
    to defaults_count(dc_value, dc_label)
        if is_number(dc_value) then
            set dc_number to math.floor(dc_value)
            if dc_number < 0 then
                give back {ok: no, value: nothing, error: "suite defaults " + dc_label + " must not be negative"}
            end
            give back {ok: yes, value: clamp_request_retries(dc_number), error: nothing}
        end
        if is_text(dc_value) then
            if regex.is_match(trim(dc_value), "^[0-9]+$") then
                set dc_number to nothing
                try
                    set dc_number to to_number(trim(dc_value))
                catch dc_error
                    give back {ok: no, value: nothing, error: "suite defaults " + dc_label + " is too large"}
                end
                give back {ok: yes, value: clamp_request_retries(dc_number), error: nothing}
            end
        end
        give back {ok: no, value: nothing, error: "suite defaults " + dc_label + " must be a whole number"}
    end
    to defaults_decimal(dd_value, dd_label)
        if is_number(dd_value) then
            if dd_value < 0 then
                give back {ok: no, value: nothing, error: "suite defaults " + dd_label + " must not be negative"}
            end
            give back {ok: yes, value: clamp_request_retry_delay(dd_value), error: nothing}
        end
        if is_text(dd_value) then
            if regex.is_match(trim(dd_value), "^[0-9]+(\\.[0-9]+)?$") then
                set dd_number to nothing
                try
                    set dd_number to to_number(trim(dd_value))
                catch dd_error
                    give back {ok: no, value: nothing, error: "suite defaults " + dd_label + " is too large"}
                end
                give back {ok: yes, value: clamp_request_retry_delay(dd_number), error: nothing}
            end
        end
        give back {ok: no, value: nothing, error: "suite defaults " + dd_label + " must be a number"}
    end
    to parse_suite_defaults(psd_raw)
        set psd_defaults to {retries: nothing, retry_delay: nothing, tags: [], assertions: []}
        if psd_raw is nothing then
            give back {ok: yes, defaults: psd_defaults, error: nothing}
        end
        if is_record(psd_raw) is no then
            give back {ok: no, defaults: nothing, error: "suite defaults must be an object"}
        end
        if psd_raw.retries is not nothing then
            set psd_retries to defaults_count(psd_raw.retries, "retries")
            if psd_retries.ok is no then
                give back {ok: no, defaults: nothing, error: psd_retries.error}
            end
            set psd_defaults.retries to psd_retries.value
        end
        if psd_raw.retry_delay is not nothing then
            set psd_delay to defaults_decimal(psd_raw.retry_delay, "retry delay")
            if psd_delay.ok is no then
                give back {ok: no, defaults: nothing, error: psd_delay.error}
            end
            set psd_defaults.retry_delay to psd_delay.value
        end
        if psd_raw.tags is not nothing then
            if is_list(psd_raw.tags) is no then
                give back {ok: no, defaults: nothing, error: "suite defaults tags must be a list"}
            end
            set psd_tags to []
            for each psd_tag in psd_raw.tags
                if is_text(psd_tag) then
                    if trim(psd_tag) is not "" then
                        append("psd_tags", trim(psd_tag))
                    end
                else
                    give back {ok: no, defaults: nothing, error: "suite defaults tags must contain text values"}
                end
            end
            set psd_defaults.tags to psd_tags
        end
        if psd_raw.assertions is not nothing then
            if is_list(psd_raw.assertions) is no then
                give back {ok: no, defaults: nothing, error: "suite defaults assertions must be a list"}
            end
            set psd_assertions to []
            for each psd_assertion in psd_raw.assertions
                append("psd_assertions", clone_request_value(psd_assertion))
            end
            set psd_defaults.assertions to psd_assertions
        end
        give back {ok: yes, defaults: psd_defaults, error: nothing}
    end
    to merge_suite_defaults(msd_request, msd_defaults_safe)
        if is_record(msd_request) is no then
            give back msd_request
        end
        if is_record(msd_defaults_safe) is no then
            give back msd_request
        end
        set msd_out to clone_request_value(msd_request)
        set msd_defaults_safe to clone_request_value(msd_defaults_safe)
        if msd_defaults_safe.retries is not nothing and msd_out.retries is nothing then
            set msd_out.retries to msd_defaults_safe.retries
        end
        if msd_defaults_safe.retry_delay is not nothing and msd_out.retry_delay is nothing then
            set msd_out.retry_delay to msd_defaults_safe.retry_delay
        end
        if is_list(msd_defaults_safe.tags) then
            if length(msd_defaults_safe.tags) > 0 then
                if msd_out.tags is nothing then
                    set msd_out.tags to msd_defaults_safe.tags
                else if is_list(msd_out.tags) then
                    set msd_tags to []
                    for each msd_tag in msd_defaults_safe.tags
                        append("msd_tags", msd_tag)
                    end
                    for each msd_tag in msd_out.tags
                        append("msd_tags", msd_tag)
                    end
                    set msd_out.tags to msd_tags
                end
            end
        end
        if is_list(msd_defaults_safe.assertions) then
            if length(msd_defaults_safe.assertions) > 0 then
                if msd_out.assertions is nothing then
                    set msd_out.assertions to msd_defaults_safe.assertions
                else if is_list(msd_out.assertions) then
                    set msd_assertions to []
                    for each msd_assertion in msd_defaults_safe.assertions
                        append("msd_assertions", msd_assertion)
                    end
                    for each msd_assertion in msd_out.assertions
                        append("msd_assertions", msd_assertion)
                    end
                    set msd_out.assertions to msd_assertions
                end
            end
        end
        give back msd_out
    end
    to parse_suite_limited(ps_raw, ps_max, ps_filter, ps_tag, ps_prefilter)
        set ps_name to "api_tester"
        set ps_source to nothing
        if is_list(ps_raw) then
            set ps_source to ps_raw
        else if is_record(ps_raw) then
            if is_text(ps_raw.name) then
                if trim(ps_raw.name) is not "" then
                    set ps_name to trim(ps_raw.name)
                end
            end
            if ps_raw.requests is not nothing then
                set ps_source to ps_raw.requests
            else if ps_raw.url is not nothing then
                set ps_source to [ps_raw]
            end
        end
        if ps_source is nothing then
            give back {ok: no, suite: nothing, error: "a suite must be a list of requests or an object with requests"}
        end
        if is_list(ps_source) is no then
            give back {ok: no, suite: nothing, error: "suite requests must be a list"}
        end
        if length(ps_source) > MAX_SUITE_REQUESTS then
            give back {ok: no, suite: nothing, error: "suite has too many requests: " + to_text(length(ps_source)) + " (max " + to_text(MAX_SUITE_REQUESTS) + ")"}
        end
        set ps_defaults to {retries: nothing, retry_delay: nothing, tags: [], assertions: []}
        if is_record(ps_raw) then
            if ps_raw.defaults is not nothing then
                set ps_defaults_parsed to parse_suite_defaults(ps_raw.defaults)
                if ps_defaults_parsed.ok is no then
                    give back {ok: no, suite: nothing, error: ps_defaults_parsed.error}
                end
                set ps_defaults to ps_defaults_parsed.defaults
            end
        end
        set ps_limit to 0
        if is_number(ps_max) then
            set ps_limit to math.floor(ps_max)
            if ps_limit < 0 then
                set ps_limit to 0
            end
        end
        set ps_requests to []
        set ps_filtered_out to 0
        set ps_limited_out to 0
        set ps_truncated to no
        set ps_scanned to 0
        set ps_i to 0
        while ps_i < length(ps_source)
            set ps_scanned to ps_scanned + 1
            set ps_request_raw to ps_source[ps_i]
            if is_record(ps_request_raw) then
                set ps_request_raw to merge_suite_defaults(ps_request_raw, ps_defaults)
            end
            set ps_parsed to parse_request(ps_request_raw, ps_i + 1)
            if ps_parsed.ok is no then
                give back {ok: no, suite: nothing, error: ps_parsed.error}
            end
            if ps_prefilter is yes then
                if request_matches_selector(ps_parsed.request, ps_filter, ps_tag) is no then
                    set ps_filtered_out to ps_filtered_out + 1
                else if ps_limit > 0 and length(ps_requests) >= ps_limit then
                    set ps_limited_out to ps_limited_out + 1
                    set ps_truncated to yes
                else
                    append("ps_requests", ps_parsed.request)
                end
            else
                append("ps_requests", ps_parsed.request)
            end
            set ps_i to ps_i + 1
        end
        set ps_suite to {name: ps_name, requests: ps_requests}
        if ps_prefilter is yes then
            set ps_suite.prefiltered to yes
            set ps_suite.scanned to ps_scanned
            set ps_suite.filtered_out to ps_filtered_out
            set ps_suite.limited_out to ps_limited_out
            set ps_suite.truncated to ps_truncated
        end
        give back {ok: yes, suite: ps_suite, error: nothing}
    end
    to parse_suite(ps_raw)
        give back parse_suite_limited(ps_raw, 0, "", "", no)
    end
    to load_suite_raw(lsr_path)
        set lsr_text to ""
        try
            set lsr_text to files.read(lsr_path)
        catch lsr_read_error
            give back {ok: no, raw: nothing, error: "cannot read suite: " + to_text(lsr_read_error)}
        end
        if length(bytes.from_text(lsr_text)) > MAX_SUITE_FILE_BYTES then
            give back {ok: no, raw: nothing, error: "suite file is too large: " + to_text(length(bytes.from_text(lsr_text))) + " bytes (max " + to_text(MAX_SUITE_FILE_BYTES) + ")"}
        end
        set lsr_raw to nothing
        try
            set lsr_raw to json.parse(request_text_without_bom(lsr_text))
        catch lsr_json_error
            give back {ok: no, raw: nothing, error: "cannot parse suite JSON: " + to_text(lsr_json_error)}
        end
        give back {ok: yes, raw: lsr_raw, error: nothing}
    end
    to load_suite(ls_path)
        set ls_loaded to load_suite_raw(ls_path)
        if ls_loaded.ok is no then
            give back {ok: no, suite: nothing, error: ls_loaded.error}
        end
        give back parse_suite(ls_loaded.raw)
    end
    to load_suite_limited(ls_path, ls_max, ls_filter, ls_tag)
        set lsl_loaded to load_suite_raw(ls_path)
        if lsl_loaded.ok is no then
            give back {ok: no, suite: nothing, error: lsl_loaded.error}
        end
        give back parse_suite_limited(lsl_loaded.raw, ls_max, ls_filter, ls_tag, yes)
    end
    to default_transport(dt_request)
        try
            if dt_request.method is "POST" then
                give back {ok: yes, body: network.post(dt_request.url, to_text(dt_request.body)), error: nothing}
            end
            give back {ok: yes, body: network.get(dt_request.url), error: nothing}
        catch dt_error
            give back {ok: no, body: "", error: to_text(dt_error)}
        end
    end
    to bounded_response_body(brb_body)
        set brb_text to to_text(brb_body)
        set brb_bytes to length(bytes.from_text(brb_text))
        if brb_bytes <= MAX_RESPONSE_BYTES then
            give back brb_text
        end
        set brb_kept to text.slice(brb_text, 0, MAX_RESPONSE_CHARS)
        set brb_suffix to "\n[api_tester: response truncated; kept " + to_text(length(bytes.from_text(brb_kept))) + " of " + to_text(brb_bytes) + " bytes]"
        while length(bytes.from_text(brb_kept)) + length(bytes.from_text(brb_suffix)) > MAX_RESPONSE_BYTES and length(brb_kept) > 0
            set brb_kept to text.slice(brb_kept, 0, length(brb_kept) - 1)
            set brb_suffix to "\n[api_tester: response truncated; kept " + to_text(length(bytes.from_text(brb_kept))) + " of " + to_text(brb_bytes) + " bytes]"
        end
        give back brb_kept + brb_suffix
    end
    to execute(ex_request, ex_transport)
        set ex_result to nothing
        try
            set ex_result to ex_transport(ex_request)
        catch ex_error
            give back {ok: no, request: ex_request, body: "", error: to_text(ex_error)}
        end
        if is_text(ex_result) then
            give back {ok: yes, request: ex_request, body: bounded_response_body(ex_result), error: nothing}
        end
        if is_record(ex_result) is no then
            give back {ok: no, request: ex_request, body: "", error: "transport must return text or a response object"}
        end
        set ex_ok to yes
        if ex_result.ok is not nothing then
            if ex_result.ok is yes or ex_result.ok is no then
                set ex_ok to ex_result.ok
            else
                give back {ok: no, request: ex_request, body: "", error: "transport response ok must be a boolean"}
            end
        end
        set ex_body to ""
        if ex_result.body is not nothing then
            set ex_body to bounded_response_body(ex_result.body)
        end
        give back {ok: ex_ok, request: ex_request, body: ex_body, error: ex_result.error}
    end
    export all
end
