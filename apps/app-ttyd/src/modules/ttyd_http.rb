// TtydHttp parses HTTP/1.1 requests and serializes responses for app-ttyd.
// It is deliberately strict about request framing so the WebSocket upgrade is
// never reached through an ambiguous request.
module TtydHttp
    constant HT_SERVER_NAME to "app-ttyd"
    constant HT_SERVER_VERSION to "0.2.0"
    constant HT_TEXT_TYPE to "text/plain; charset=utf-8"
    constant HT_JSON_TYPE to "application/json; charset=utf-8"
    constant HT_HTML_TYPE to "text/html; charset=utf-8"

    to reason_phrase(hrs_status)
        if hrs_status is 101 then
            give back "Switching Protocols"
        else if hrs_status is 200 then
            give back "OK"
        else if hrs_status is 204 then
            give back "No Content"
        else if hrs_status is 304 then
            give back "Not Modified"
        else if hrs_status is 400 then
            give back "Bad Request"
        else if hrs_status is 401 then
            give back "Unauthorized"
        else if hrs_status is 403 then
            give back "Forbidden"
        else if hrs_status is 404 then
            give back "Not Found"
        else if hrs_status is 405 then
            give back "Method Not Allowed"
        else if hrs_status is 408 then
            give back "Request Timeout"
        else if hrs_status is 413 then
            give back "Content Too Large"
        else if hrs_status is 426 then
            give back "Upgrade Required"
        else if hrs_status is 429 then
            give back "Too Many Requests"
        else if hrs_status is 431 then
            give back "Request Header Fields Too Large"
        else if hrs_status is 500 then
            give back "Internal Server Error"
        else if hrs_status is 503 then
            give back "Service Unavailable"
        end
        give back "Unknown"
    end

    to make_response(hmr_status, hmr_headers, hmr_body)
        set hmr_out to []
        if is_list(hmr_headers) then
            for each hmr_header in hmr_headers
                set hmr_out to push(hmr_out, hmr_header)
            end
        end
        give back {status: hmr_status, headers: hmr_out, body: to_text(hmr_body)}
    end

    to text_response(htr_status, htr_body, htr_type)
        import TtydText
        set htr_headers to []
        set htr_kind to htr_type
        if not is_text(htr_kind) or htr_kind is "" then
            set htr_kind to HT_TEXT_TYPE
        end
        set htr_headers to TtydText.header_add(htr_headers, "Content-Type", htr_kind)
        give back make_response(htr_status, htr_headers, htr_body)
    end

    to json_response(hjr_status, hjr_value)
        import TtydText
        set hjr_headers to TtydText.header_add([], "Content-Type", HT_JSON_TYPE)
        give back make_response(hjr_status, hjr_headers, json.stringify(hjr_value))
    end

    to serialize_response(hsr_response, hsr_method)
        import TtydText
        if not is_record(hsr_response) then
            set hsr_response to text_response(500, "Internal Server Error\n", "")
        end
        set hsr_status to hsr_response.status
        if not is_number(hsr_status) then
            set hsr_status to 500
        end
        set hsr_headers to []
        if is_list(hsr_response.headers) then
            for each hsr_header in hsr_response.headers
                set hsr_headers to push(hsr_headers, hsr_header)
            end
        end
        set hsr_headers to TtydText.header_set(hsr_headers, "Server", HT_SERVER_NAME + "/" + HT_SERVER_VERSION)
        if hsr_status is 101 then
            set hsr_out to "HTTP/1.1 101 " + reason_phrase(101) + "\r\n"
            for each hsr_header in hsr_headers
                set hsr_name to TtydText.one_line(to_text(hsr_header.name), 128)
                set hsr_value to TtydText.one_line(to_text(hsr_header.value), 1024)
                set hsr_out to hsr_out + hsr_name + ": " + hsr_value + "\r\n"
            end
            give back hsr_out + "\r\n"
        end
        set hsr_body to to_text(hsr_response.body)
        if hsr_status is 204 or hsr_status is 304 then
            set hsr_body to ""
        end
        set hsr_send_body to hsr_body
        if is_text(hsr_method) then
            if uppercase(hsr_method) is "HEAD" then
                set hsr_send_body to ""
            end
        end
        if TtydText.header_get(hsr_headers, "Content-Length") is nothing then
            set hsr_headers to TtydText.header_add(hsr_headers, "Content-Length", to_text(TtydText.byte_length(hsr_body)))
        end
        if TtydText.header_get(hsr_headers, "X-Content-Type-Options") is nothing then
            set hsr_headers to TtydText.header_add(hsr_headers, "X-Content-Type-Options", "nosniff")
        end
        if TtydText.header_get(hsr_headers, "Connection") is nothing then
            set hsr_headers to TtydText.header_add(hsr_headers, "Connection", "close")
        end
        set hsr_out to "HTTP/1.1 " + to_text(hsr_status) + " " + reason_phrase(hsr_status) + "\r\n"
        for each hsr_header in hsr_headers
            set hsr_name to TtydText.one_line(to_text(hsr_header.name), 128)
            set hsr_value to TtydText.one_line(to_text(hsr_header.value), 1024)
            set hsr_out to hsr_out + hsr_name + ": " + hsr_value + "\r\n"
        end
        give back hsr_out + "\r\n" + hsr_send_body
    end

    to parse_request(hpr_raw, hpr_max_header, hpr_max_body)
        import TtydText
        if not is_text(hpr_raw) then
            give back {ok: no, need_more: no, oversized: no, status: 400, consumed: 0, request: nothing, message: "request must be text"}
        end
        set hpr_head_end to text.index_of(hpr_raw, "\r\n\r\n")
        set hpr_sep_len to 4
        if hpr_head_end is nothing then
            set hpr_head_end to text.index_of(hpr_raw, "\n\n")
            set hpr_sep_len to 2
        end
        if hpr_head_end is nothing then
            if length(hpr_raw) > hpr_max_header then
                give back {ok: no, need_more: no, oversized: yes, status: 431, consumed: 0, request: nothing, message: "request header too large"}
            end
            give back {ok: no, need_more: yes, oversized: no, status: 0, consumed: 0, request: nothing, message: "incomplete request"}
        end
        if hpr_head_end > hpr_max_header then
            give back {ok: no, need_more: no, oversized: yes, status: 431, consumed: 0, request: nothing, message: "request header too large"}
        end
        set hpr_head to TtydText.slice_safe(hpr_raw, 0, hpr_head_end)
        set hpr_lines to text.split(hpr_head, "\n")
        if length(hpr_lines) is 0 then
            give back {ok: no, need_more: no, oversized: no, status: 400, consumed: 0, request: nothing, message: "missing request line"}
        end
        set hpr_first to TtydText.strip_cr(hpr_lines[0])
        set hpr_words to to_list(hpr_first)
        if length(hpr_words) is not 3 then
            give back {ok: no, need_more: no, oversized: no, status: 400, consumed: 0, request: nothing, message: "malformed request line"}
        end
        set hpr_method to uppercase(to_text(hpr_words[0]))
        set hpr_target to to_text(hpr_words[1])
        set hpr_version to to_text(hpr_words[2])
        if hpr_version is not "HTTP/1.1" and hpr_version is not "HTTP/1.0" then
            give back {ok: no, need_more: no, oversized: no, status: 400, consumed: 0, request: nothing, message: "unsupported HTTP version"}
        end
        if hpr_method is "" or hpr_target is "" then
            give back {ok: no, need_more: no, oversized: no, status: 400, consumed: 0, request: nothing, message: "malformed request line"}
        end
        set hpr_headers to []
        set hpr_bad to no
        set hpr_bad_message to ""
        set hpr_i to 1
        while hpr_i < length(hpr_lines)
            set hpr_line to TtydText.strip_cr(hpr_lines[hpr_i])
            if hpr_line is not "" then
                if starts_with(hpr_line, " ") or starts_with(hpr_line, "\t") then
                    set hpr_bad to yes
                    set hpr_bad_message to "folded header rejected"
                else
                    set hpr_colon to text.index_of(hpr_line, ":")
                    if hpr_colon is nothing or hpr_colon is 0 then
                        set hpr_bad to yes
                        set hpr_bad_message to "malformed header"
                    else
                        set hpr_name to TtydText.slice_safe(hpr_line, 0, hpr_colon)
                        set hpr_value to TtydText.slice_safe(hpr_line, hpr_colon + 1, length(hpr_line) - hpr_colon - 1)
                        if TtydText.header_name_ok(hpr_name) is no then
                            set hpr_bad to yes
                            set hpr_bad_message to "invalid header name"
                        else
                            set hpr_headers to TtydText.header_add(hpr_headers, hpr_name, trim(hpr_value))
                        end
                    end
                end
            end
            set hpr_i to hpr_i + 1
        end
        if hpr_bad is yes then
            give back {ok: no, need_more: no, oversized: no, status: 400, consumed: 0, request: nothing, message: hpr_bad_message}
        end
        if hpr_version is "HTTP/1.1" and TtydText.header_get(hpr_headers, "host") is nothing then
            give back {ok: no, need_more: no, oversized: no, status: 400, consumed: 0, request: nothing, message: "missing Host header"}
        end
        if TtydText.header_get(hpr_headers, "transfer-encoding") is not nothing then
            give back {ok: no, need_more: no, oversized: no, status: 400, consumed: 0, request: nothing, message: "unsupported transfer-encoding"}
        end
        set hpr_lengths to TtydText.header_values(hpr_headers, "content-length")
        if length(hpr_lengths) > 1 then
            give back {ok: no, need_more: no, oversized: no, status: 400, consumed: 0, request: nothing, message: "duplicate content-length"}
        end
        set hpr_length to 0
        if length(hpr_lengths) is 1 then
            set hpr_parsed_length to TtydText.parse_uint(hpr_lengths[0])
            if hpr_parsed_length is nothing then
                give back {ok: no, need_more: no, oversized: no, status: 400, consumed: 0, request: nothing, message: "invalid content-length"}
            end
            set hpr_length to hpr_parsed_length
        end
        if hpr_length > hpr_max_body then
            give back {ok: no, need_more: no, oversized: yes, status: 413, consumed: 0, request: nothing, message: "request body too large"}
        end
        set hpr_body_start to hpr_head_end + hpr_sep_len
        set hpr_available to length(hpr_raw) - hpr_body_start
        if hpr_available < hpr_length then
            give back {ok: no, need_more: yes, oversized: no, status: 0, consumed: 0, request: nothing, message: "incomplete request body"}
        end
        set hpr_body to TtydText.slice_safe(hpr_raw, hpr_body_start, hpr_length)
        set hpr_target_parts to TtydText.split_target(hpr_target)
        set hpr_keep to no
        if TtydText.header_has_token(hpr_headers, "connection", "keep-alive") is yes then
            set hpr_keep to yes
        end
        if hpr_version is "HTTP/1.0" and TtydText.header_has_token(hpr_headers, "connection", "keep-alive") is no then
            set hpr_keep to no
        end
        if TtydText.header_has_token(hpr_headers, "connection", "close") is yes then
            set hpr_keep to no
        end
        give back {
            ok: yes,
            need_more: no,
            oversized: no,
            status: 200,
            consumed: hpr_body_start + hpr_length,
            request: {
                method: hpr_method,
                target: hpr_target,
                path: hpr_target_parts.path,
                query: hpr_target_parts.query,
                version: hpr_version,
                headers: hpr_headers,
                body: hpr_body,
                keep_alive: hpr_keep
            },
            message: ""
        }
    end

    to index_page(hix_server_name, hix_version)
        give back "<!doctype html>\n<html><head><meta charset=\"utf-8\"><title>app-ttyd</title></head>\n<body><h1>" + hix_server_name + "</h1>\n<p>WebSocket terminal server " + hix_version + ".</p>\n<p>Connect to <code>/ws</code> with a valid token.</p>\n<p><a href=\"/health\">health</a></p>\n</body></html>\n"
    end
end
