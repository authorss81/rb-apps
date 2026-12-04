// app-httpd: an HTTP/1.1 micro web router, static asset server and JSON
// request handler written in pure Redblue.
//
// The module implements the HTTP/1.1 wire format as ordinary text in and text
// out.  A caller can parse a request, route it, serve a file from a document
// root, and serialize a response without needing a live network listener.  The
// `serve_text` helper processes a whole pipelined request stream, and the CLI
// can replay a raw request file or run the demo router over standard input.
//
// Redblue stores every function's `set` names in one shared namespace, so each
// function uses a distinct variable prefix.
module AppHttpd
    constant SERVER_NAME to "app-httpd"
    constant SERVER_VERSION to "0.1.0"
    constant CRLF to "\r\n"
    constant DEFAULT_INDEX to "index.html"
    constant TEXT_TYPE to "text/plain; charset=utf-8"
    constant JSON_TYPE to "application/json; charset=utf-8"

    // ---- small text helpers -------------------------------------------------

    to slice_safe(ss_value, ss_start, ss_count)
        if not is_text(ss_value) then
            give back ""
        end
        set ss_start_ok to ss_start
        if ss_start_ok < 0 then
            set ss_start_ok to 0
        end
        if ss_start_ok > length(ss_value) then
            set ss_start_ok to length(ss_value)
        end
        set ss_count_ok to ss_count
        if ss_count_ok < 0 then
            set ss_count_ok to 0
        end
        set ss_stop to ss_start_ok + ss_count_ok
        if ss_stop > length(ss_value) then
            set ss_stop to length(ss_value)
        end
        if ss_stop < ss_start_ok then
            set ss_stop to ss_start_ok
        end
        give back text.slice(ss_value, ss_start_ok, ss_stop - ss_start_ok)
    end

    to char_at(ca_value, ca_index)
        if not is_text(ca_value) then
            give back ""
        end
        if ca_index < 0 or ca_index >= length(ca_value) then
            give back ""
        end
        give back text.slice(ca_value, ca_index, 1)
    end

    to byte_length(bl_value)
        if not is_text(bl_value) then
            give back 0
        end
        give back length(bytes_from_text(bl_value))
    end

    to take_bytes(tb_value, tb_count)
        set tb_bytes to bytes_from_text(tb_value)
        set tb_size to tb_count
        if tb_size < 0 then
            set tb_size to 0
        end
        if tb_size > length(tb_bytes) then
            set tb_size to length(tb_bytes)
        end
        give back bytes_text(take(tb_bytes, tb_size))
    end

    to strip_cr(sc_line)
        if not is_text(sc_line) then
            give back ""
        end
        if ends_with(sc_line, "\r") then
            give back slice_safe(sc_line, 0, length(sc_line) - 1)
        end
        give back sc_line
    end

    to is_blank_text(ib_value)
        if not is_text(ib_value) then
            give back yes
        end
        give back trim(ib_value) is ""
    end

    to hex_value(hv_char)
        if length(hv_char) is not 1 then
            give back nothing
        end
        give back text.index_of("0123456789abcdef", lowercase(hv_char))
    end

    to hex_to_number(hn_text)
        if not is_text(hn_text) then
            give back nothing
        end
        set hn_clean to trim(hn_text)
        if hn_clean is "" then
            give back nothing
        end
        set hn_value to 0
        set hn_i to 0
        while hn_i < length(hn_clean)
            set hn_digit to hex_value(char_at(hn_clean, hn_i))
            if hn_digit is nothing then
                give back nothing
            end
            set hn_value to hn_value * 16 + hn_digit
            set hn_i to hn_i + 1
        end
        give back hn_value
    end

    to percent_decode(pd_text, pd_plus)
        if not is_text(pd_text) then
            give back ""
        end
        set pd_bytes to []
        set pd_i to 0
        while pd_i < length(pd_text)
            set pd_ch to char_at(pd_text, pd_i)
            if pd_ch is "%" and pd_i + 2 < length(pd_text) then
                set pd_hi to hex_value(char_at(pd_text, pd_i + 1))
                set pd_lo to hex_value(char_at(pd_text, pd_i + 2))
                if pd_hi is not nothing and pd_lo is not nothing then
                    set pd_bytes to push(pd_bytes, pd_hi * 16 + pd_lo)
                    set pd_i to pd_i + 3
                else
                    for each pd_raw in bytes_from_text(pd_ch)
                        set pd_bytes to push(pd_bytes, pd_raw)
                    end
                    set pd_i to pd_i + 1
                end
            else if pd_ch is "+" and pd_plus is yes then
                set pd_bytes to push(pd_bytes, 32)
                set pd_i to pd_i + 1
            else
                for each pd_raw in bytes_from_text(pd_ch)
                    set pd_bytes to push(pd_bytes, pd_raw)
                end
                set pd_i to pd_i + 1
            end
        end
        set pd_decoded to ""
        try
            set pd_decoded to bytes_text(pd_bytes)
        catch error
            give back pd_text
        end
        give back pd_decoded
    end

    to normalize_path(np_path)
        set np_value to np_path
        if not is_text(np_value) then
            set np_value to "/"
        end
        set np_value to text.replace(np_value, "\\", "/")
        if not starts_with(np_value, "/") then
            set np_value to "/" + np_value
        end
        set np_parts to text.split(np_value, "/")
        set np_stack to []
        for each np_part in np_parts
            if np_part is ".." then
                if length(np_stack) > 0 then
                    set np_stack to take(np_stack, length(np_stack) - 1)
                end
            else if np_part is not "" and np_part is not "." then
                set np_stack to push(np_stack, np_part)
            end
        end
        set np_out to "/" + join(np_stack, "/")
        if ends_with(np_value, "/") and np_out is not "/" then
            set np_out to np_out + "/"
        end
        give back np_out
    end

    to has_parent_segment(hp_path)
        if not is_text(hp_path) then
            give back no
        end
        set hp_parts to text.split(text.replace(hp_path, "\\", "/"), "/")
        for each hp_part in hp_parts
            if hp_part is ".." then
                give back yes
            end
        end
        give back no
    end

    to pattern_segments(ps_pattern)
        set ps_clean to normalize_path(ps_pattern)
        if ps_clean is not "/" and ends_with(ps_clean, "/") then
            set ps_clean to slice_safe(ps_clean, 0, length(ps_clean) - 1)
        end
        if ps_clean is "/" then
            give back []
        end
        give back text.split(slice_safe(ps_clean, 1, length(ps_clean) - 1), "/")
    end

    // ---- target, query and header helpers ----------------------------------

    to parse_target(pt_target)
        set pt_value to pt_target
        if not is_text(pt_value) then
            set pt_value to "/"
        end
        set pt_lower to lowercase(pt_value)
        if starts_with(pt_lower, "http://") then
            set pt_rest to slice_safe(pt_value, 7, length(pt_value) - 7)
            set pt_slash to text.index_of(pt_rest, "/")
            if pt_slash is nothing then
                set pt_value to "/"
            else
                set pt_value to slice_safe(pt_rest, pt_slash, length(pt_rest) - pt_slash)
            end
        else if starts_with(pt_lower, "https://") then
            set pt_rest to slice_safe(pt_value, 8, length(pt_value) - 8)
            set pt_slash to text.index_of(pt_rest, "/")
            if pt_slash is nothing then
                set pt_value to "/"
            else
                set pt_value to slice_safe(pt_rest, pt_slash, length(pt_rest) - pt_slash)
            end
        end
        set pt_question to text.index_of(pt_value, "?")
        set pt_raw_path to pt_value
        set pt_query to ""
        if pt_question is not nothing then
            set pt_raw_path to slice_safe(pt_value, 0, pt_question)
            set pt_query to slice_safe(pt_value, pt_question + 1, length(pt_value) - pt_question - 1)
        end
        set pt_path to normalize_path(percent_decode(pt_raw_path, no))
        give back {path: pt_path, query: pt_query, target: pt_value}
    end

    to parse_query(pq_query)
        set pq_result to []
        if not is_text(pq_query) or pq_query is "" then
            give back pq_result
        end
        set pq_parts to text.split(pq_query, "&")
        for each pq_part in pq_parts
            if pq_part is not "" then
                set pq_equal to text.index_of(pq_part, "=")
                set pq_name to pq_part
                set pq_value to ""
                if pq_equal is not nothing then
                    set pq_name to slice_safe(pq_part, 0, pq_equal)
                    set pq_value to slice_safe(pq_part, pq_equal + 1, length(pq_part) - pq_equal - 1)
                end
                set pq_result to push(pq_result, {name: percent_decode(pq_name, yes), value: percent_decode(pq_value, yes)})
            end
        end
        give back pq_result
    end

    to query_value(qv_pairs, qv_name)
        if not is_list(qv_pairs) then
            give back nothing
        end
        for each qv_pair in qv_pairs
            if qv_pair.name is qv_name then
                give back qv_pair.value
            end
        end
        give back nothing
    end

    to header_get(hg_headers, hg_name)
        if not is_list(hg_headers) then
            give back nothing
        end
        set hg_want to lowercase(hg_name)
        for each hg_header in hg_headers
            if lowercase(hg_header.name) is hg_want then
                give back hg_header.value
            end
        end
        give back nothing
    end

    to header_add(ha_headers, ha_name, ha_value)
        set ha_result to ha_headers
        if not is_list(ha_result) then
            set ha_result to []
        end
        give back push(ha_result, {name: ha_name, value: ha_value})
    end

    to header_set(hs_headers, hs_name, hs_value)
        set hs_result to []
        set hs_want to lowercase(hs_name)
        set hs_done to no
        if is_list(hs_headers) then
            for each hs_header in hs_headers
                if lowercase(hs_header.name) is hs_want then
                    if hs_done is no then
                        set hs_result to push(hs_result, {name: hs_name, value: hs_value})
                        set hs_done to yes
                    end
                else
                    set hs_result to push(hs_result, hs_header)
                end
            end
        end
        if hs_done is no then
            set hs_result to push(hs_result, {name: hs_name, value: hs_value})
        end
        give back hs_result
    end

    to header_remove(hr_headers, hr_name)
        set hr_result to []
        if not is_list(hr_headers) then
            give back hr_result
        end
        set hr_want to lowercase(hr_name)
        for each hr_header in hr_headers
            if lowercase(hr_header.name) is not hr_want then
                set hr_result to push(hr_result, hr_header)
            end
        end
        give back hr_result
    end

    // ---- HTTP/1.1 request parsing ------------------------------------------

    to find_header_end(fh_text)
        set fh_crlf to text.index_of(fh_text, "\r\n\r\n")
        set fh_lf to text.index_of(fh_text, "\n\n")
        set fh_pos to nothing
        set fh_width to 0
        if fh_crlf is not nothing then
            set fh_pos to fh_crlf
            set fh_width to 4
        end
        if fh_lf is not nothing then
            if fh_pos is nothing then
                set fh_pos to fh_lf
                set fh_width to 2
            else if fh_lf < fh_pos then
                set fh_pos to fh_lf
                set fh_width to 2
            end
        end
        if fh_pos is nothing then
            give back {found: no, index: 0, width: 0}
        end
        give back {found: yes, index: fh_pos, width: fh_width}
    end

    to split_header_lines(sh_text)
        set sh_value to text.replace(sh_text, "\r\n", "\n")
        set sh_value to text.replace(sh_value, "\r", "\n")
        give back text.split(sh_value, "\n")
    end

    to split_whitespace(sw_text)
        set sw_result to []
        set sw_current to ""
        set sw_i to 0
        while sw_i < length(sw_text)
            set sw_ch to char_at(sw_text, sw_i)
            if sw_ch is " " or sw_ch is "\t" then
                if sw_current is not "" then
                    set sw_result to push(sw_result, sw_current)
                    set sw_current to ""
                end
            else
                set sw_current to sw_current + sw_ch
            end
            set sw_i to sw_i + 1
        end
        if sw_current is not "" then
            set sw_result to push(sw_result, sw_current)
        end
        give back sw_result
    end

    to is_method_token(im_value)
        if not is_text(im_value) or im_value is "" then
            give back no
        end
        set im_i to 0
        while im_i < length(im_value)
            set im_ch to lowercase(char_at(im_value, im_i))
            if text.index_of("abcdefghijklmnopqrstuvwxyz", im_ch) is nothing then
                give back no
            end
            set im_i to im_i + 1
        end
        give back yes
    end

    to parse_request_line(pr_line)
        set pr_tokens to split_whitespace(pr_line)
        if length(pr_tokens) is not 3 then
            give back {ok: no, message: "malformed request line"}
        end
        set pr_method to uppercase(pr_tokens[0])
        if is_method_token(pr_method) is no then
            give back {ok: no, message: "invalid method"}
        end
        set pr_version to pr_tokens[2]
        if not starts_with(pr_version, "HTTP/1.") then
            give back {ok: no, message: "unsupported HTTP version"}
        end
        give back {ok: yes, method: pr_method, target: pr_tokens[1], version: pr_version}
    end

    to parse_header_line(ph_line)
        set ph_colon to text.index_of(ph_line, ":")
        if ph_colon is nothing then
            give back {ok: no, message: "malformed header"}
        end
        set ph_name to trim(slice_safe(ph_line, 0, ph_colon))
        set ph_value to trim(slice_safe(ph_line, ph_colon + 1, length(ph_line) - ph_colon - 1))
        if ph_name is "" then
            give back {ok: no, message: "empty header name"}
        end
        give back {ok: yes, header: {name: ph_name, value: ph_value}}
    end

    to decode_chunked(dc_text)
        set dc_pos to 0
        set dc_body to ""
        while yes
            set dc_remain to slice_safe(dc_text, dc_pos, length(dc_text) - dc_pos)
            set dc_newline to text.index_of(dc_remain, "\n")
            if dc_newline is nothing then
                give back {ok: no, need_more: yes, body: dc_body, consumed: dc_pos, message: "incomplete chunk size"}
            end
            set dc_line_end to dc_pos + dc_newline
            set dc_line to strip_cr(slice_safe(dc_text, dc_pos, dc_line_end - dc_pos))
            set dc_semi to text.index_of(dc_line, ";")
            if dc_semi is not nothing then
                set dc_line to slice_safe(dc_line, 0, dc_semi)
            end
            set dc_size to hex_to_number(trim(dc_line))
            if dc_size is nothing then
                give back {ok: no, need_more: no, body: dc_body, consumed: dc_pos, message: "invalid chunk size"}
            end
            set dc_data_start to dc_line_end + 1
            if dc_size is 0 then
                set dc_trailer_pos to dc_data_start
                while yes
                    set dc_trailer_remain to slice_safe(dc_text, dc_trailer_pos, length(dc_text) - dc_trailer_pos)
                    set dc_trailer_newline to text.index_of(dc_trailer_remain, "\n")
                    if dc_trailer_newline is nothing then
                        give back {ok: no, need_more: yes, body: dc_body, consumed: dc_trailer_pos, message: "incomplete trailer"}
                    end
                    set dc_trailer_end to dc_trailer_pos + dc_trailer_newline
                    set dc_trailer_line to strip_cr(slice_safe(dc_text, dc_trailer_pos, dc_trailer_end - dc_trailer_pos))
                    set dc_trailer_pos to dc_trailer_end + 1
                    if trim(dc_trailer_line) is "" then
                        break
                    end
                end
                give back {ok: yes, need_more: no, body: dc_body, consumed: dc_trailer_pos}
            end
            set dc_rest to slice_safe(dc_text, dc_data_start, length(dc_text) - dc_data_start)
            if byte_length(dc_rest) < dc_size then
                give back {ok: no, need_more: yes, body: dc_body, consumed: dc_data_start, message: "incomplete chunk"}
            end
            set dc_chunk to take_bytes(dc_rest, dc_size)
            set dc_body to dc_body + dc_chunk
            set dc_pos to dc_data_start + length(dc_chunk)
            if slice_safe(dc_text, dc_pos, 2) is "\r\n" then
                set dc_pos to dc_pos + 2
            else if char_at(dc_text, dc_pos) is "\n" then
                set dc_pos to dc_pos + 1
            end
        end
    end

    to parse_request(pr_raw)
        if not is_text(pr_raw) then
            give back {ok: no, need_more: no, consumed: 0, request: nothing, message: "request is not text"}
        end
        set pr_head to find_header_end(pr_raw)
        if pr_head.found is no then
            give back {ok: no, need_more: yes, consumed: 0, request: nothing, message: "incomplete headers"}
        end
        set pr_header_text to slice_safe(pr_raw, 0, pr_head.index)
        set pr_lines to split_header_lines(pr_header_text)
        set pr_first to 0
        while pr_first < length(pr_lines) and trim(pr_lines[pr_first]) is ""
            set pr_first to pr_first + 1
        end
        if pr_first >= length(pr_lines) then
            give back {ok: no, need_more: no, consumed: 0, request: nothing, message: "missing request line"}
        end
        set pr_line_result to parse_request_line(pr_lines[pr_first])
        if pr_line_result.ok is no then
            give back {ok: no, need_more: no, consumed: 0, request: nothing, message: pr_line_result.message}
        end
        set pr_headers to []
        set pr_i to pr_first + 1
        while pr_i < length(pr_lines)
            set pr_line to pr_lines[pr_i]
            if trim(pr_line) is not "" then
                set pr_header_result to parse_header_line(pr_line)
                if pr_header_result.ok is no then
                    give back {ok: no, need_more: no, consumed: 0, request: nothing, message: pr_header_result.message}
                end
                set pr_headers to push(pr_headers, pr_header_result.header)
            end
            set pr_i to pr_i + 1
        end
        set pr_body_start to pr_head.index + pr_head.width
        set pr_body to ""
        set pr_consumed to pr_body_start
        set pr_transfer to header_get(pr_headers, "transfer-encoding")
        set pr_chunked to no
        if pr_transfer is not nothing then
            if contains(lowercase(pr_transfer), "chunked") then
                set pr_chunked to yes
            end
        end
        if pr_chunked is yes then
            set pr_decoded to decode_chunked(slice_safe(pr_raw, pr_body_start, length(pr_raw) - pr_body_start))
            if pr_decoded.ok is no then
                give back {ok: no, need_more: pr_decoded.need_more, consumed: 0, request: nothing, message: pr_decoded.message}
            end
            set pr_body to pr_decoded.body
            set pr_consumed to pr_body_start + pr_decoded.consumed
        else
            set pr_length_text to header_get(pr_headers, "content-length")
            set pr_length to 0
            if pr_length_text is not nothing then
                set pr_length_number to nothing
                try
                    set pr_length_number to to_number(trim(pr_length_text))
                catch error
                    set pr_length_number to nothing
                end
                if pr_length_number is nothing then
                    give back {ok: no, need_more: no, consumed: 0, request: nothing, message: "invalid content-length"}
                end
                if pr_length_number < 0 then
                    give back {ok: no, need_more: no, consumed: 0, request: nothing, message: "invalid content-length"}
                end
                set pr_length to floor(pr_length_number)
            end
            set pr_remainder to slice_safe(pr_raw, pr_body_start, length(pr_raw) - pr_body_start)
            if byte_length(pr_remainder) < pr_length then
                give back {ok: no, need_more: yes, consumed: 0, request: nothing, message: "incomplete body"}
            end
            set pr_body to take_bytes(pr_remainder, pr_length)
            set pr_consumed to pr_body_start + length(pr_body)
        end
        set pr_target to parse_target(pr_line_result.target)
        set pr_query_params to parse_query(pr_target.query)
        set pr_request to {method: pr_line_result.method, target: pr_target.target, path: pr_target.path, query: pr_target.query, query_params: pr_query_params, version: pr_line_result.version, headers: pr_headers, body: pr_body, params: []}
        give back {ok: yes, need_more: no, consumed: pr_consumed, request: pr_request, message: ""}
    end

    to parse_requests(prs_raw)
        set prs_result to []
        set prs_offset to 0
        while prs_offset < length(prs_raw)
            set prs_rest to slice_safe(prs_raw, prs_offset, length(prs_raw) - prs_offset)
            set prs_parsed to parse_request(prs_rest)
            set prs_result to push(prs_result, prs_parsed)
            if prs_parsed.ok is yes then
                if prs_parsed.consumed <= 0 then
                    break
                end
                set prs_offset to prs_offset + prs_parsed.consumed
            else
                break
            end
        end
        give back prs_result
    end

    // ---- HTTP/1.1 response serialization -----------------------------------

    to reason_phrase(rp_status)
        if rp_status is 100 then
            give back "Continue"
        else if rp_status is 101 then
            give back "Switching Protocols"
        else if rp_status is 200 then
            give back "OK"
        else if rp_status is 201 then
            give back "Created"
        else if rp_status is 202 then
            give back "Accepted"
        else if rp_status is 204 then
            give back "No Content"
        else if rp_status is 206 then
            give back "Partial Content"
        else if rp_status is 301 then
            give back "Moved Permanently"
        else if rp_status is 302 then
            give back "Found"
        else if rp_status is 304 then
            give back "Not Modified"
        else if rp_status is 307 then
            give back "Temporary Redirect"
        else if rp_status is 308 then
            give back "Permanent Redirect"
        else if rp_status is 400 then
            give back "Bad Request"
        else if rp_status is 401 then
            give back "Unauthorized"
        else if rp_status is 403 then
            give back "Forbidden"
        else if rp_status is 404 then
            give back "Not Found"
        else if rp_status is 405 then
            give back "Method Not Allowed"
        else if rp_status is 409 then
            give back "Conflict"
        else if rp_status is 413 then
            give back "Payload Too Large"
        else if rp_status is 415 then
            give back "Unsupported Media Type"
        else if rp_status is 422 then
            give back "Unprocessable Entity"
        else if rp_status is 429 then
            give back "Too Many Requests"
        else if rp_status is 500 then
            give back "Internal Server Error"
        else if rp_status is 501 then
            give back "Not Implemented"
        else if rp_status is 502 then
            give back "Bad Gateway"
        else if rp_status is 503 then
            give back "Service Unavailable"
        else if rp_status is 504 then
            give back "Gateway Timeout"
        end
        give back "Unknown"
    end

    to make_response(mr_status, mr_headers, mr_body)
        set mr_text to mr_body
        if not is_text(mr_text) then
            if mr_text is nothing then
                set mr_text to ""
            else
                set mr_text to to_text(mr_text)
            end
        end
        set mr_header_list to mr_headers
        if not is_list(mr_header_list) then
            set mr_header_list to []
        end
        give back {status: mr_status, reason: reason_phrase(mr_status), headers: mr_header_list, body: mr_text}
    end

    to text_response(tr_status, tr_body, tr_type)
        set tr_content_type to tr_type
        if not is_text(tr_content_type) or tr_content_type is "" then
            set tr_content_type to TEXT_TYPE
        end
        set tr_headers to header_add([], "Content-Type", tr_content_type)
        give back make_response(tr_status, tr_headers, tr_body)
    end

    to html_response(hr_status, hr_body)
        give back text_response(hr_status, hr_body, "text/html; charset=utf-8")
    end

    to json_response(jr_status, jr_value, jr_headers)
        set jr_body to json.stringify(jr_value)
        set jr_result to header_set(jr_headers, "Content-Type", JSON_TYPE)
        give back make_response(jr_status, jr_result, jr_body)
    end

    to empty_response(er_status)
        give back make_response(er_status, [], "")
    end

    to redirect_response(rd_status, rd_location)
        set rd_headers to header_add([], "Location", rd_location)
        give back make_response(rd_status, rd_headers, "")
    end

    to serialize_response(sr_response, sr_method)
        set sr_status to 200
        if is_record(sr_response) then
            if is_number(sr_response.status) then
                set sr_status to sr_response.status
            end
        end
        set sr_reason to reason_phrase(sr_status)
        if is_record(sr_response) then
            if is_text(sr_response.reason) and trim(sr_response.reason) is not "" then
                set sr_reason to sr_response.reason
            end
        end
        set sr_headers to []
        set sr_body to ""
        if is_record(sr_response) then
            if is_list(sr_response.headers) then
                set sr_headers to sr_response.headers
            end
            if is_text(sr_response.body) then
                set sr_body to sr_response.body
            end
        end
        set sr_headers to header_set(sr_headers, "Content-Length", to_text(byte_length(sr_body)))
        if header_get(sr_headers, "Server") is nothing then
            set sr_headers to header_set(sr_headers, "Server", SERVER_NAME + "/" + SERVER_VERSION)
        end
        set sr_no_body to no
        if sr_method is "HEAD" then
            set sr_no_body to yes
        end
        if sr_status is 204 or sr_status is 304 then
            set sr_no_body to yes
        end
        if sr_status >= 100 and sr_status < 200 then
            set sr_no_body to yes
        end
        set sr_output to "HTTP/1.1 " + to_text(sr_status) + " " + sr_reason + CRLF
        for each sr_header in sr_headers
            set sr_output to sr_output + sr_header.name + ": " + sr_header.value + CRLF
        end
        set sr_output to sr_output + CRLF
        if sr_no_body is no then
            set sr_output to sr_output + sr_body
        end
        give back sr_output
    end

    // ---- router -------------------------------------------------------------

    to new_router(nr_marker)
        give back {routes: []}
    end

    to add_route(ar_router, ar_method, ar_pattern, ar_handler)
        set ar_routes to []
        if is_record(ar_router) then
            if is_list(ar_router.routes) then
                set ar_routes to ar_router.routes
            end
        end
        set ar_route to {method: uppercase(ar_method), pattern: ar_pattern, handler: ar_handler}
        give back {routes: push(ar_routes, ar_route)}
    end

    to match_pattern(mp_pattern, mp_path)
        set mp_parts to pattern_segments(mp_pattern)
        set mp_actual to pattern_segments(mp_path)
        set mp_params to []
        set mp_i to 0
        while mp_i < length(mp_parts)
            set mp_part to mp_parts[mp_i]
            if starts_with(mp_part, "*") then
                set mp_name to slice_safe(mp_part, 1, length(mp_part) - 1)
                set mp_rest_parts to []
                set mp_j to mp_i
                while mp_j < length(mp_actual)
                    set mp_rest_parts to push(mp_rest_parts, mp_actual[mp_j])
                    set mp_j to mp_j + 1
                end
                set mp_params to push(mp_params, {name: mp_name, value: join(mp_rest_parts, "/")})
                give back {matched: yes, params: mp_params}
            else if starts_with(mp_part, ":") then
                if mp_i >= length(mp_actual) then
                    give back {matched: no, params: []}
                end
                set mp_name to slice_safe(mp_part, 1, length(mp_part) - 1)
                set mp_params to push(mp_params, {name: mp_name, value: mp_actual[mp_i]})
                set mp_i to mp_i + 1
            else
                if mp_i >= length(mp_actual) then
                    give back {matched: no, params: []}
                end
                if mp_actual[mp_i] is not mp_part then
                    give back {matched: no, params: []}
                end
                set mp_i to mp_i + 1
            end
        end
        if length(mp_actual) is not length(mp_parts) then
            give back {matched: no, params: []}
        end
        give back {matched: yes, params: mp_params}
    end

    to route_match(rm_router, rm_method, rm_path)
        set rm_routes to []
        if is_record(rm_router) then
            if is_list(rm_router.routes) then
                set rm_routes to rm_router.routes
            end
        end
        set rm_method_up to uppercase(rm_method)
        set rm_allowed to []
        for each rm_route in rm_routes
            set rm_matched to match_pattern(rm_route.pattern, rm_path)
            if rm_matched.matched is yes then
                set rm_route_method to uppercase(rm_route.method)
                if rm_route_method is rm_method_up or rm_route_method is "*" or rm_route_method is "ANY" then
                    give back {ok: yes, route: rm_route, params: rm_matched.params, allowed: []}
                end
                if rm_method_up is "HEAD" and rm_route_method is "GET" then
                    give back {ok: yes, route: rm_route, params: rm_matched.params, allowed: []}
                end
                if contains(rm_allowed, rm_route_method) is no then
                    set rm_allowed to push(rm_allowed, rm_route_method)
                end
            end
        end
        give back {ok: no, route: nothing, params: [], allowed: rm_allowed}
    end

    to dispatch(ds_router, ds_request)
        set ds_match to route_match(ds_router, ds_request.method, ds_request.path)
        if ds_match.ok is no then
            if length(ds_match.allowed) > 0 then
                set ds_headers to header_add([], "Allow", join(ds_match.allowed, ", "))
                give back make_response(405, ds_headers, "Method Not Allowed\n")
            end
            give back make_response(404, header_add([], "Content-Type", TEXT_TYPE), "Not Found\n")
        end
        set ds_handler to ds_match.route.handler
        set ds_bound to ds_request
        set ds_bound.params to ds_match.params
        set ds_response to nothing
        try
            set ds_response to ds_handler(ds_bound, ds_match.params)
        catch error
            give back make_response(500, header_add([], "Content-Type", TEXT_TYPE), "Internal Server Error\n")
        end
        if not is_record(ds_response) then
            give back make_response(500, header_add([], "Content-Type", TEXT_TYPE), "Internal Server Error\n")
        end
        give back ds_response
    end

    // ---- static asset server ------------------------------------------------

    to mime_type(mt_path)
        set mt_ext to path.extension(mt_path)
        if mt_ext is nothing then
            give back "application/octet-stream"
        end
        set mt_ext to lowercase(mt_ext)
        if mt_ext is "html" or mt_ext is "htm" then
            give back "text/html; charset=utf-8"
        else if mt_ext is "css" then
            give back "text/css; charset=utf-8"
        else if mt_ext is "js" or mt_ext is "mjs" then
            give back "application/javascript; charset=utf-8"
        else if mt_ext is "json" then
            give back JSON_TYPE
        else if mt_ext is "txt" or mt_ext is "log" then
            give back TEXT_TYPE
        else if mt_ext is "md" or mt_ext is "markdown" then
            give back "text/markdown; charset=utf-8"
        else if mt_ext is "xml" then
            give back "application/xml; charset=utf-8"
        else if mt_ext is "svg" then
            give back "image/svg+xml"
        else if mt_ext is "png" then
            give back "image/png"
        else if mt_ext is "jpg" or mt_ext is "jpeg" then
            give back "image/jpeg"
        else if mt_ext is "gif" then
            give back "image/gif"
        else if mt_ext is "webp" then
            give back "image/webp"
        else if mt_ext is "ico" then
            give back "image/x-icon"
        else if mt_ext is "woff" then
            give back "font/woff"
        else if mt_ext is "woff2" then
            give back "font/woff2"
        else if mt_ext is "ttf" then
            give back "font/ttf"
        else if mt_ext is "otf" then
            give back "font/otf"
        else if mt_ext is "pdf" then
            give back "application/pdf"
        else if mt_ext is "wasm" then
            give back "application/wasm"
        end
        give back "application/octet-stream"
    end

    to resolve_static(rs_root, rs_path)
        if rs_root is nothing then
            give back {ok: no, status: 404, path: nothing, content_type: ""}
        end
        if not is_text(rs_path) then
            give back {ok: no, status: 400, path: nothing, content_type: ""}
        end
        if has_parent_segment(rs_path) is yes then
            give back {ok: no, status: 403, path: nothing, content_type: ""}
        end
        set rs_clean to normalize_path(rs_path)
        set rs_rel to slice_safe(rs_clean, 1, length(rs_clean) - 1)
        if rs_rel is "" then
            set rs_rel to DEFAULT_INDEX
        else if ends_with(rs_clean, "/") then
            set rs_rel to rs_rel + DEFAULT_INDEX
        end
        set rs_full to to_text(path.join(rs_root, rs_rel))
        set rs_candidates to [rs_full]
        if files.exists(rs_full) is no and ends_with(rs_clean, "/") is no then
            set rs_candidates to push(rs_candidates, to_text(path.join(rs_full, DEFAULT_INDEX)))
            if path.extension(rs_full) is nothing then
                set rs_candidates to push(rs_candidates, rs_full + ".html")
            end
        end
        set rs_chosen to nothing
        for each rs_candidate in rs_candidates
            if files.exists(rs_candidate) is yes and rs_chosen is nothing then
                set rs_chosen to rs_candidate
            end
        end
        if rs_chosen is nothing then
            give back {ok: no, status: 404, path: nothing, content_type: ""}
        end
        give back {ok: yes, status: 200, path: rs_chosen, content_type: mime_type(rs_chosen)}
    end

    to serve_static(ss_request, ss_root)
        if ss_request.method is not "GET" and ss_request.method is not "HEAD" then
            give back make_response(405, header_add([], "Allow", "GET, HEAD"), "Method Not Allowed\n")
        end
        set ss_resolved to resolve_static(ss_root, ss_request.path)
        if ss_resolved.ok is no then
            if ss_resolved.status is 403 then
                give back make_response(403, header_add([], "Content-Type", TEXT_TYPE), "Forbidden\n")
            end
            if ss_resolved.status is 400 then
                give back make_response(400, header_add([], "Content-Type", TEXT_TYPE), "Bad Request\n")
            end
            give back make_response(404, header_add([], "Content-Type", TEXT_TYPE), "Not Found\n")
        end
        set ss_body to ""
        try
            set ss_body to files.read(ss_resolved.path)
        catch error
            give back make_response(500, header_add([], "Content-Type", TEXT_TYPE), "Internal Server Error\n")
        end
        set ss_etag to "\"" + hash.sha256(ss_body) + "\""
        set ss_headers to header_add([], "Content-Type", ss_resolved.content_type)
        set ss_headers to header_add(ss_headers, "ETag", ss_etag)
        set ss_headers to header_add(ss_headers, "Cache-Control", "no-cache")
        set ss_inm to header_get(ss_request.headers, "if-none-match")
        if ss_inm is not nothing then
            if trim(ss_inm) is ss_etag then
                give back make_response(304, header_add([], "ETag", ss_etag), "")
            end
        end
        give back make_response(200, ss_headers, ss_body)
    end

    // ---- JSON request handling ----------------------------------------------

    to json_body(jb_request)
        if not is_record(jb_request) then
            give back {ok: no, value: nothing, message: "request is not a record"}
        end
        if not is_text(jb_request.body) then
            give back {ok: no, value: nothing, message: "body is not text"}
        end
        if trim(jb_request.body) is "" then
            give back {ok: no, value: nothing, message: "body is empty"}
        end
        set jb_value to nothing
        try
            set jb_value to json.parse(jb_request.body)
        catch error of Error jb_problem
            give back {ok: no, value: nothing, message: jb_problem.message}
        end
        give back {ok: yes, value: jb_value, message: ""}
    end

    // ---- request dispatch over a stream -------------------------------------

    to handle_request(hr_router, hr_request, hr_root)
        set hr_match to route_match(hr_router, hr_request.method, hr_request.path)
        if hr_match.ok is yes then
            set hr_handler to hr_match.route.handler
            set hr_bound to hr_request
            set hr_bound.params to hr_match.params
            set hr_response to nothing
            try
                set hr_response to hr_handler(hr_bound, hr_match.params)
            catch error
                give back make_response(500, header_add([], "Content-Type", TEXT_TYPE), "Internal Server Error\n")
            end
            if not is_record(hr_response) then
                give back make_response(500, header_add([], "Content-Type", TEXT_TYPE), "Internal Server Error\n")
            end
            give back hr_response
        end
        if hr_root is not nothing and (hr_request.method is "GET" or hr_request.method is "HEAD") then
            set hr_static to serve_static(hr_request, hr_root)
            if hr_static.status is not 404 then
                give back hr_static
            end
            if length(hr_match.allowed) is 0 then
                give back hr_static
            end
        end
        if length(hr_match.allowed) > 0 then
            set hr_headers to header_add([], "Allow", join(hr_match.allowed, ", "))
            give back make_response(405, hr_headers, "Method Not Allowed\n")
        end
        give back make_response(404, header_add([], "Content-Type", TEXT_TYPE), "Not Found\n")
    end

    to process_request(prc_raw, prc_router, prc_root)
        set prc_parsed to parse_request(prc_raw)
        if prc_parsed.ok is no then
            if prc_parsed.need_more is yes then
                give back {ok: no, need_more: yes, consumed: 0, request: nothing, response: nothing, output: "", message: prc_parsed.message}
            end
            set prc_response to make_response(400, header_add([], "Content-Type", TEXT_TYPE), "Bad Request\n")
            give back {ok: no, need_more: no, consumed: 0, request: nothing, response: prc_response, output: serialize_response(prc_response, "GET"), message: prc_parsed.message}
        end
        set prc_response to handle_request(prc_router, prc_parsed.request, prc_root)
        set prc_output to serialize_response(prc_response, prc_parsed.request.method)
        give back {ok: yes, need_more: no, consumed: prc_parsed.consumed, request: prc_parsed.request, response: prc_response, output: prc_output, message: ""}
    end

    to serve_text(st_raw, st_router, st_root)
        set st_output to ""
        set st_count to 0
        set st_offset to 0
        set st_errors to []
        while st_offset < length(st_raw)
            set st_rest to slice_safe(st_raw, st_offset, length(st_raw) - st_offset)
            if trim(st_rest) is "" then
                set st_offset to length(st_raw)
            else
                set st_result to process_request(st_rest, st_router, st_root)
                if st_result.need_more is yes then
                    set st_errors to push(st_errors, st_result.message)
                    set st_offset to length(st_raw)
                else
                    set st_output to st_output + st_result.output
                    set st_count to st_count + 1
                    if st_result.ok is no then
                        set st_errors to push(st_errors, st_result.message)
                    end
                    if st_result.consumed <= 0 then
                        set st_offset to length(st_raw)
                    else
                        set st_offset to st_offset + st_result.consumed
                    end
                end
            end
        end
        give back {output: st_output, count: st_count, errors: st_errors}
    end

    to serve_stdio(ssi_router, ssi_root)
        set ssi_buffer to ""
        set ssi_running to yes
        while ssi_running is yes
            set ssi_line to ""
            try
                set ssi_line to input()
            catch error
                set ssi_running to no
            end
            if ssi_running is yes then
                if ssi_buffer is "" then
                    set ssi_buffer to ssi_line
                else
                    set ssi_buffer to ssi_buffer + "\n" + ssi_line
                end
                set ssi_result to process_request(ssi_buffer, ssi_router, ssi_root)
                if ssi_result.need_more is no then
                    if ssi_result.output is not "" then
                        console.log(ssi_result.output)
                    end
                    if ssi_result.consumed > 0 then
                        set ssi_buffer to slice_safe(ssi_buffer, ssi_result.consumed, length(ssi_buffer) - ssi_result.consumed)
                    else
                        set ssi_buffer to ""
                    end
                end
            end
        end
        if trim(ssi_buffer) is not "" then
            set ssi_final to process_request(ssi_buffer, ssi_router, ssi_root)
            if ssi_final.output is not "" then
                console.log(ssi_final.output)
            end
        end
        give back nothing
    end

    // ---- demo handlers and router ------------------------------------------

    to handler_index(hi_request, hi_params)
        give back json_response(200, {service: SERVER_NAME, version: SERVER_VERSION, routes: ["/", "/health", "/hello/:name", "/echo", "/assets/*path"]}, [])
    end

    to handler_health(hh_request, hh_params)
        give back json_response(200, {ok: yes, service: SERVER_NAME, version: SERVER_VERSION}, [])
    end

    to handler_hello(he_request, he_params)
        set he_name to "world"
        set he_route to query_value(he_params, "name")
        if he_route is not nothing then
            set he_name to he_route
        end
        set he_query to query_value(he_request.query_params, "name")
        if he_query is not nothing then
            set he_name to he_query
        end
        give back json_response(200, {message: "Hello, " + he_name + "!"}, [])
    end

    to handler_echo(hec_request, hec_params)
        set hec_body to json_body(hec_request)
        if hec_body.ok is no then
            give back json_response(400, {ok: no, error: hec_body.message}, [])
        end
        give back json_response(200, {ok: yes, received: hec_body.value}, [])
    end

    to demo_router(dr_marker)
        set dr_router to new_router(0)
        set dr_router to add_route(dr_router, "GET", "/", handler_index)
        set dr_router to add_route(dr_router, "GET", "/health", handler_health)
        set dr_router to add_route(dr_router, "GET", "/hello/:name", handler_hello)
        set dr_router to add_route(dr_router, "POST", "/echo", handler_echo)
        give back dr_router
    end

    // ---- command line -------------------------------------------------------

    to usage(us_marker)
        set us_lines to ["app-httpd - HTTP/1.1 micro web router, static asset server and JSON handler", "", "Usage:", "  rb run src/app-httpd.rb --request FILE [--root DIR]", "  rb run src/app-httpd.rb --serve [--root DIR]", "  rb run src/app-httpd.rb --help", "", "Options:", "  --request FILE   parse one raw HTTP request file and print the response", "  --root DIR       serve unmatched GET/HEAD requests from DIR", "  --serve          read HTTP requests from standard input and write responses", "  --help           show this help", "", "The demo router exposes /, /health, /hello/:name and POST /echo.", "Redblue has no TCP listener API, so --serve reads a request stream from stdin;", "see docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md for the core limitation."]
        give back join(us_lines, "\n")
    end

    to read_file_text(rft_path)
        set rft_text to ""
        try
            set rft_text to files.read(rft_path)
        catch error of Error rft_problem
            give back {ok: no, text: "", message: rft_problem.message}
        end
        give back {ok: yes, text: rft_text, message: ""}
    end

    to run_command(rc_arguments)
        if not is_list(rc_arguments) then
            give back {ok: no, output: "", message: "arguments must be a list"}
        end
        if length(rc_arguments) is 0 then
            give back {ok: yes, output: usage(0), message: ""}
        end
        set rc_first to rc_arguments[0]
        if rc_first is "help" or rc_first is "--help" or rc_first is "-h" then
            give back {ok: yes, output: usage(0), message: ""}
        end
        if rc_first is "--request" then
            if length(rc_arguments) < 2 then
                give back {ok: no, output: "", message: "--request needs a file path."}
            end
            set rc_path to rc_arguments[1]
            if files.exists(rc_path) is no then
                give back {ok: no, output: "", message: "request file not found: " + rc_path}
            end
            set rc_read to read_file_text(rc_path)
            if rc_read.ok is no then
                give back {ok: no, output: "", message: "cannot read " + rc_path + ": " + rc_read.message}
            end
            set rc_root to nothing
            set rc_i to 2
            while rc_i < length(rc_arguments)
                if rc_arguments[rc_i] is "--root" then
                    if rc_i + 1 >= length(rc_arguments) then
                        give back {ok: no, output: "", message: "--root needs a directory."}
                    end
                    set rc_root to rc_arguments[rc_i + 1]
                    set rc_i to rc_i + 2
                else
                    give back {ok: no, output: "", message: "unknown option: " + rc_arguments[rc_i]}
                end
            end
            set rc_result to process_request(rc_read.text, demo_router(0), rc_root)
            if rc_result.need_more is yes then
                give back {ok: no, output: "", message: "incomplete request: " + rc_result.message}
            end
            give back {ok: yes, output: rc_result.output, message: ""}
        end
        if rc_first is "--serve" or rc_first is "serve" then
            set rc_root to nothing
            set rc_i to 1
            while rc_i < length(rc_arguments)
                if rc_arguments[rc_i] is "--root" then
                    if rc_i + 1 >= length(rc_arguments) then
                        give back {ok: no, output: "", message: "--root needs a directory."}
                    end
                    set rc_root to rc_arguments[rc_i + 1]
                    set rc_i to rc_i + 2
                else
                    give back {ok: no, output: "", message: "unknown option: " + rc_arguments[rc_i]}
                end
            end
            serve_stdio(demo_router(0), rc_root)
            give back {ok: yes, output: "", message: ""}
        end
        give back {ok: no, output: "", message: "unknown option: " + rc_first + ". Try --help."}
    end

    to main(mn_arguments)
        set mn_result to run_command(mn_arguments)
        if mn_result.ok is yes then
            if mn_result.output is not "" then
                say mn_result.output
            end
        else
            console.error("Error: " + mn_result.message)
        end
    end

    export all
end

AppHttpd.main(sys.argv())
