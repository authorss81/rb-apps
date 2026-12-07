module ApiRequests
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
    to optional_count(oc_value, oc_label, oc_index)
        if oc_value is nothing then
            give back {ok: yes, value: nothing, error: nothing}
        end
        if is_number(oc_value) then
            set oc_number to math.floor(oc_value)
            if oc_number < 0 then
                give back {ok: no, value: nothing, error: "request " + to_text(oc_index) + " " + oc_label + " must not be negative"}
            end
            give back {ok: yes, value: oc_number, error: nothing}
        end
        if is_text(oc_value) and regex.is_match(trim(oc_value), "^[0-9]+$") then
            give back {ok: yes, value: to_number(trim(oc_value)), error: nothing}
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
            give back {ok: yes, value: od_value, error: nothing}
        end
        if is_text(od_value) and regex.is_match(trim(od_value), "^[0-9]+(\\.[0-9]+)?$") then
            give back {ok: yes, value: to_number(trim(od_value)), error: nothing}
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
        set vu_url to trim(vu_value)
        if vu_url is "" then
            give back {ok: no, url: "", error: "request " + to_text(vu_index) + " has an empty URL"}
        end
        if regex.is_match(vu_url, "[\\x00-\\x20\\x7F]") then
            give back {ok: no, url: "", error: "request " + to_text(vu_index) + " url must not contain whitespace or control characters"}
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
        if vu_rest is "" then
            give back {ok: no, url: "", error: "request " + to_text(vu_index) + " url must include a host"}
        end
        set vu_slash to text.index_of(vu_rest, "/")
        set vu_host to vu_rest
        if vu_slash is not nothing then
            set vu_host to text.slice(vu_rest, 0, vu_slash)
        end
        if vu_host is "" then
            give back {ok: no, url: "", error: "request " + to_text(vu_index) + " url must include a host"}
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
        if is_text(pr_raw.id) then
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
            set pr_assertions to pr_raw.assertions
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
    to parse_suite(ps_raw)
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
        set ps_requests to []
        set ps_i to 0
        while ps_i < length(ps_source)
            set ps_parsed to parse_request(ps_source[ps_i], ps_i + 1)
            if ps_parsed.ok is no then
                give back {ok: no, suite: nothing, error: ps_parsed.error}
            end
            append("ps_requests", ps_parsed.request)
            set ps_i to ps_i + 1
        end
        give back {ok: yes, suite: {name: ps_name, requests: ps_requests}, error: nothing}
    end
    to load_suite(ls_path)
        set ls_text to ""
        try
            set ls_text to files.read(ls_path)
        catch ls_read_error
            give back {ok: no, suite: nothing, error: "cannot read suite: " + to_text(ls_read_error)}
        end
        set ls_raw to nothing
        try
            set ls_raw to json.parse(request_text_without_bom(ls_text))
        catch ls_json_error
            give back {ok: no, suite: nothing, error: "cannot parse suite JSON: " + to_text(ls_json_error)}
        end
        give back parse_suite(ls_raw)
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
    to execute(ex_request, ex_transport)
        set ex_result to nothing
        try
            set ex_result to ex_transport(ex_request)
        catch ex_error
            give back {ok: no, request: ex_request, body: "", error: to_text(ex_error)}
        end
        if is_text(ex_result) then
            give back {ok: yes, request: ex_request, body: ex_result, error: nothing}
        end
        if is_record(ex_result) is no then
            give back {ok: no, request: ex_request, body: "", error: "transport must return text or a response object"}
        end
        set ex_ok to yes
        if ex_result.ok is not nothing then
            set ex_ok to ex_result.ok
        end
        set ex_body to ""
        if ex_result.body is not nothing then
            set ex_body to to_text(ex_result.body)
        end
        give back {ok: ex_ok, request: ex_request, body: ex_body, error: ex_result.error}
    end
    export all
end
