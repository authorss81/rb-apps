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
    to parse_request(pr_raw, pr_index)
        if is_text(pr_raw) then
            set pr_text to trim(pr_raw)
            if pr_text is "" then
                give back {ok: no, request: nothing, error: "request " + to_text(pr_index) + " has an empty URL"}
            end
            give back {ok: yes, request: {name: "GET " + pr_text, method: "GET", url: pr_text, body: nothing, assertions: []}, error: nothing}
        end
        if is_record(pr_raw) is no then
            give back {ok: no, request: nothing, error: "request " + to_text(pr_index) + " must be an object or a URL text"}
        end
        set pr_method to normalize_method(pr_raw.method)
        if pr_method is not "GET" and pr_method is not "POST" then
            give back {ok: no, request: nothing, error: "request " + to_text(pr_index) + " uses unsupported method " + pr_method}
        end
        set pr_url to ""
        if pr_raw.url is not nothing then
            set pr_url to trim(to_text(pr_raw.url))
        end
        if pr_url is "" then
            give back {ok: no, request: nothing, error: "request " + to_text(pr_index) + " needs a URL"}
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
        set pr_name to pr_method + " " + pr_url
        if is_text(pr_raw.name) then
            if trim(pr_raw.name) is not "" then
                set pr_name to trim(pr_raw.name)
            end
        end
        give back {ok: yes, request: {name: pr_name, method: pr_method, url: pr_url, body: pr_body, assertions: pr_assertions}, error: nothing}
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
            set ls_raw to json.parse(ls_text)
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
