import MiniServeText
module MiniServeHttp
    constant MSH_CRLF to "\r\n"
    constant MSH_TEXT_TYPE to "text/plain; charset=utf-8"
    constant MSH_HTML_TYPE to "text/html; charset=utf-8"
    constant MSH_JSON_TYPE to "application/json; charset=utf-8"
    constant MSH_OCTET_TYPE to "application/octet-stream"
    constant MSH_SERVER_NAME to "app-miniserve"
    constant MSH_SERVER_VERSION to "0.1.0"
    constant MSH_HEADER_TOKEN_CHARS to "!#$%&'*+-.^_`|~0123456789abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ"
    constant MSH_DEFAULT_MAX_HEADER_BYTES to 65536
    constant MSH_DEFAULT_MAX_BODY_BYTES to 16777216
    constant MSH_DEFAULT_MAX_REQUESTS to 100
    constant MSH_MAX_RANGES to 64
    constant MSH_MAX_RANGE_BYTES to 16777216
    constant MSH_MAX_TARGET_BYTES to 8192
    constant MSH_MAX_CHUNK_COUNT to 65536
    constant MSH_SECURITY_HEADERS to [
        {name: "X-Content-Type-Options", value: "nosniff"},
        {name: "X-Frame-Options", value: "DENY"},
        {name: "Referrer-Policy", value: "no-referrer"}
    ]

    to absolute_target_tail(hat_rest)
        import MiniServeText
        set hat_slash to text.index_of(hat_rest, "/")
        set hat_question to text.index_of(hat_rest, "?")
        set hat_cut to hat_slash
        if hat_cut is nothing then
            set hat_cut to hat_question
        else
            if hat_question is not nothing then
                if hat_question < hat_cut then
                    set hat_cut to hat_question
                end
            end
        end
        if hat_cut is nothing then
            give back "/"
        end
        if MiniServeText.char_at(hat_rest, hat_cut) is "?" then
            give back "/" + MiniServeText.slice_safe(hat_rest, hat_cut, length(hat_rest) - hat_cut)
        end
        give back MiniServeText.slice_safe(hat_rest, hat_cut, length(hat_rest) - hat_cut)
    end

    to parse_target(pt_target)
        import MiniServeText
        set pt_value to pt_target
        if not is_text(pt_value) then
            set pt_value to "/"
        end
        if pt_value is "*" then
            give back {ok: yes, path: "*", query: "", target: "*", raw_path: "*"}
        end
        set pt_origin_form to yes
        set pt_lower to lowercase(pt_value)
        if starts_with(pt_lower, "http://") then
            set pt_origin_form to no
            set pt_rest to MiniServeText.slice_safe(pt_value, 7, length(pt_value) - 7)
            set pt_value to absolute_target_tail(pt_rest)
        else if starts_with(pt_lower, "https://") then
            set pt_origin_form to no
            set pt_rest to MiniServeText.slice_safe(pt_value, 8, length(pt_value) - 8)
            set pt_value to absolute_target_tail(pt_rest)
        end
        set pt_fragment to text.index_of(pt_value, "#")
        if pt_fragment is not nothing then
            if pt_origin_form is yes then
                give back {ok: no, path: "/", query: "", target: pt_value, raw_path: ""}
            end
            // Preserve legacy absolute-form normalization while rejecting
            // fragments in origin-form request targets (RFC 9112).
            set pt_value to MiniServeText.slice_safe(pt_value, 0, pt_fragment)
        end
        set pt_question to text.index_of(pt_value, "?")
        set pt_raw_path to pt_value
        set pt_query to ""
        if pt_question is not nothing then
            set pt_raw_path to MiniServeText.slice_safe(pt_value, 0, pt_question)
            set pt_query to MiniServeText.slice_safe(pt_value, pt_question + 1, length(pt_value) - pt_question - 1)
        end
        set pt_decoded to MiniServeText.percent_decode_checked(pt_raw_path, no)
        if pt_decoded.ok is no then
            give back {ok: no, path: "/", query: "", target: pt_value, raw_path: ""}
        end
        set pt_decoded_path to pt_decoded.text
        set pt_path to MiniServeText.normalize_path(pt_decoded_path)
        give back {ok: yes, path: pt_path, query: pt_query, target: pt_value, raw_path: pt_decoded_path}
    end

    to target_has_parent(tp_target)
        import MiniServeText
        set tp_parsed to parse_target(tp_target)
        if tp_parsed.ok is no then
            give back yes
        end
        give back MiniServeText.has_parent_segment(tp_parsed.raw_path)
    end

    to parse_query(pq_query)
        import MiniServeText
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
                    set pq_name to MiniServeText.slice_safe(pq_part, 0, pq_equal)
                    set pq_value to MiniServeText.slice_safe(pq_part, pq_equal + 1, length(pq_part) - pq_equal - 1)
                end
                set pq_name_dec to MiniServeText.percent_decode_checked(pq_name, yes)
                set pq_value_dec to MiniServeText.percent_decode_checked(pq_value, yes)
                if pq_name_dec.ok is no or pq_value_dec.ok is no then
                    give back nothing
                end
                set pq_result to push(pq_result, {name: pq_name_dec.text, value: pq_value_dec.text})
            end
        end
        give back pq_result
    end

    to query_value(qv_pairs, qv_name)
        import MiniServeText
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
        import MiniServeText
        if not is_list(hg_headers) or not is_text(hg_name) then
            give back nothing
        end
        set hg_want to lowercase(hg_name)
        for each hg_header in hg_headers
            if is_record(hg_header) then
                if is_text(hg_header.name) then
                    if lowercase(hg_header.name) is hg_want then
                        give back hg_header.value
                    end
                end
            end
        end
        give back nothing
    end

    to header_name_is_valid(hn_value)
        import MiniServeText
        if not is_text(hn_value) or hn_value is "" then
            give back no
        end
        set hn_i to 0
        while hn_i < length(hn_value)
            set hn_char to MiniServeText.char_at(hn_value, hn_i)
            if text.index_of(MSH_HEADER_TOKEN_CHARS, hn_char) is nothing then
                give back no
            end
            set hn_i to hn_i + 1
        end
        give back yes
    end

    to header_value_is_valid(hv_value)
        import MiniServeText
        if not is_text(hv_value) then
            give back no
        end
        for each hv_byte in bytes_from_text(hv_value)
            if hv_byte < 32 or hv_byte is 127 then
                give back no
            end
        end
        give back yes
    end

    to header_add(ha_headers, ha_name, ha_value)
        import MiniServeText
        set ha_result to ha_headers
        if not is_list(ha_result) then
            set ha_result to []
        end
        if header_name_is_valid(ha_name) is no or header_value_is_valid(ha_value) is no then
            give back ha_result
        end
        give back push(ha_result, {name: ha_name, value: ha_value})
    end

    to header_set(hs_headers, hs_name, hs_value)
        import MiniServeText
        set hs_result to []
        if not is_text(hs_name) then
            if is_list(hs_headers) then
                give back hs_headers
            end
            give back hs_result
        end
        if header_name_is_valid(hs_name) is no or header_value_is_valid(hs_value) is no then
            if is_list(hs_headers) then
                give back hs_headers
            end
            give back hs_result
        end
        set hs_want to lowercase(hs_name)
        set hs_done to no
        if is_list(hs_headers) then
            for each hs_header in hs_headers
                if is_record(hs_header) then
                    set hs_is_want to no
                    if is_text(hs_header.name) then
                        if lowercase(hs_header.name) is hs_want then
                            set hs_is_want to yes
                        end
                    end
                    if hs_is_want is yes then
                        if hs_done is no then
                            set hs_result to push(hs_result, {name: hs_name, value: hs_value})
                            set hs_done to yes
                        end
                    else
                        set hs_result to push(hs_result, hs_header)
                    end
                end
            end
        end
        if hs_done is no then
            set hs_result to push(hs_result, {name: hs_name, value: hs_value})
        end
        give back hs_result
    end

    to header_remove(hr_headers, hr_name)
        import MiniServeText
        set hr_result to []
        if not is_list(hr_headers) then
            give back hr_result
        end
        if not is_text(hr_name) then
            give back hr_headers
        end
        set hr_want to lowercase(hr_name)
        for each hr_header in hr_headers
            if is_record(hr_header) then
                set hr_keep to yes
                if is_text(hr_header.name) then
                    if lowercase(hr_header.name) is hr_want then
                        set hr_keep to no
                    end
                end
                if hr_keep is yes then
                    set hr_result to push(hr_result, hr_header)
                end
            end
        end
        give back hr_result
    end

    to header_values(hv_headers, hv_name)
        import MiniServeText
        set hv_result to []
        if not is_list(hv_headers) or not is_text(hv_name) then
            give back hv_result
        end
        set hv_want to lowercase(hv_name)
        for each hv_header in hv_headers
            if is_record(hv_header) then
                if is_text(hv_header.name) then
                    if lowercase(hv_header.name) is hv_want then
                        set hv_result to push(hv_result, hv_header.value)
                    end
                end
            end
        end
        give back hv_result
    end

    to header_join_values(hj_headers, hj_name)
        import MiniServeText
        give back join(header_values(hj_headers, hj_name), ", ")
    end

    to header_tokens(ht_headers, ht_name)
        import MiniServeText
        set ht_result to []
        for each ht_value in header_values(ht_headers, ht_name)
            if is_text(ht_value) then
                for each ht_part in text.split(ht_value, ",")
                    set ht_clean to lowercase(trim(ht_part))
                    if ht_clean is not "" and contains(ht_result, ht_clean) is no then
                        set ht_result to push(ht_result, ht_clean)
                    end
                end
            end
        end
        give back ht_result
    end

    to header_has_token(hht_headers, hht_name, hht_token)
        import MiniServeText
        set hht_want to lowercase(trim(hht_token))
        for each hht_value in header_tokens(hht_headers, hht_name)
            if hht_value is hht_want then
                give back yes
            end
        end
        give back no
    end

    to expect_is_acceptable(ex_headers)
        import MiniServeText
        set ex_values to header_values(ex_headers, "expect")
        if length(ex_values) is 0 then
            give back yes
        end
        if length(ex_values) is not 1 then
            give back no
        end
        set ex_value to trim(ex_values[0])
        if lowercase(ex_value) is "100-continue" then
            give back yes
        end
        give back no
    end

    to expect_continue_requested(ex_headers)
        import MiniServeText
        set ex_values to header_values(ex_headers, "expect")
        if length(ex_values) is not 1 then
            give back no
        end
        if lowercase(trim(ex_values[0])) is "100-continue" then
            give back yes
        end
        give back no
    end

    to is_header_token(iht_value)
        import MiniServeText
        if not is_text(iht_value) or iht_value is "" then
            give back no
        end
        set iht_i to 0
        while iht_i < length(iht_value)
            if text.index_of(MSH_HEADER_TOKEN_CHARS, MiniServeText.char_at(iht_value, iht_i)) is nothing then
                give back no
            end
            set iht_i to iht_i + 1
        end
        give back yes
    end

    to has_control_char(hcc_value)
        import MiniServeText
        if not is_text(hcc_value) then
            give back no
        end
        for each hcc_byte in bytes_from_text(hcc_value)
            if hcc_byte < 32 or hcc_byte is 127 then
                give back yes
            end
        end
        give back no
    end

    to has_invalid_line_endings(hil_text)
        import MiniServeText
        if not is_text(hil_text) then
            give back no
        end
        set hil_bytes to bytes_from_text(hil_text)
        set hil_i to 0
        while hil_i < length(hil_bytes)
            set hil_b to hil_bytes[hil_i]
            if hil_b is 13 then
                if hil_i + 1 >= length(hil_bytes) then
                    give back yes
                end
                if hil_bytes[hil_i + 1] is not 10 then
                    give back yes
                end
                set hil_i to hil_i + 2
            else if hil_b is 10 then
                give back yes
            else
                set hil_i to hil_i + 1
            end
        end
        give back no
    end

    to has_bare_cr(hbc_text)
        give back has_invalid_line_endings(hbc_text)
    end

    to find_header_end(fh_text)
        import MiniServeText
        set fh_crlf to text.index_of(fh_text, "\r\n\r\n")
        if fh_crlf is not nothing then
            give back {found: yes, index: fh_crlf, width: 4}
        end
        // Keep LF terminator detection so LF-only request smuggling is rejected
        // as a fatal line-ending error instead of waiting forever for CRLF.
        set fh_lf to text.index_of(fh_text, "\n\n")
        if fh_lf is not nothing then
            give back {found: yes, index: fh_lf, width: 2}
        end
        give back {found: no, index: 0, width: 0}
    end

    to find_header_end_bounded(fhb_text, fhb_start, fhb_max_header)
        import MiniServeText
        set fhb_total to length(fhb_text)
        set fhb_from to 0
        if fhb_start is not nothing then
            if is_number(fhb_start) then
                set fhb_from to floor(fhb_start)
            end
        end
        if fhb_from < 0 then
            set fhb_from to 0
        end
        if fhb_from > fhb_total then
            set fhb_from to fhb_total
        end
        set fhb_avail to fhb_total - fhb_from
        if fhb_avail <= 0 then
            give back {found: no, index: 0, width: 0}
        end
        set fhb_limit to fhb_avail
        if fhb_max_header is not nothing then
            if is_number(fhb_max_header) then
                if fhb_max_header >= 0 then
                    set fhb_floor to floor(fhb_max_header)
                    if fhb_floor < fhb_limit then
                        set fhb_limit to fhb_floor
                    end
                end
            end
        end
        if fhb_limit <= 0 then
            give back {found: no, index: 0, width: 0}
        end
        set fhb_window to 512
        while yes
            set fhb_len to fhb_window
            if fhb_len > fhb_limit then
                set fhb_len to fhb_limit
            end
            set fhb_piece to MiniServeText.slice_safe(fhb_text, fhb_from, fhb_len)
            set fhb_crlf to text.index_of(fhb_piece, "\r\n\r\n")
            set fhb_lf to text.index_of(fhb_piece, "\n\n")
            if fhb_crlf is not nothing or fhb_lf is not nothing then
                set fhb_choose to fhb_crlf
                set fhb_width to 4
                if fhb_choose is nothing then
                    set fhb_choose to fhb_lf
                    set fhb_width to 2
                else if fhb_lf is not nothing then
                    if fhb_lf < fhb_choose then
                        set fhb_choose to fhb_lf
                        set fhb_width to 2
                    end
                end
                give back {found: yes, index: fhb_choose, width: fhb_width}
            end
            if fhb_len >= fhb_limit then
                break
            end
            set fhb_window to fhb_window * 2
        end
        give back {found: no, index: 0, width: 0}
    end

    to split_header_lines(sh_text)
        import MiniServeText
        set sh_value to text.replace(sh_text, "\r\n", "\n")
        set sh_value to text.replace(sh_value, "\r", "\n")
        give back text.split(sh_value, "\n")
    end

    to split_whitespace(sw_text)
        import MiniServeText
        set sw_result to []
        set sw_current to ""
        set sw_i to 0
        while sw_i < length(sw_text)
            set sw_ch to MiniServeText.char_at(sw_text, sw_i)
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

    to host_port_is_valid(hp_port)
        if not is_text(hp_port) or hp_port is "" or length(hp_port) > 5 then
            give back no
        end
        set hp_i to 0
        while hp_i < length(hp_port)
            if text.index_of("0123456789", MiniServeText.char_at(hp_port, hp_i)) is nothing then
                give back no
            end
            set hp_i to hp_i + 1
        end
        set hp_number to MiniServeText.parse_uint(hp_port)
        if hp_number is nothing then
            give back no
        end
        if hp_number < 0 or hp_number > 65535 then
            give back no
        end
        give back yes
    end

    to host_header_is_valid(hh_value)
        import MiniServeText
        if not is_text(hh_value) then
            give back no
        end
        set hh_text to hh_value
        if hh_text is "" or trim(hh_text) is not hh_text then
            give back no
        end
        if MiniServeText.byte_length(hh_text) > 255 then
            give back no
        end
        if has_control_char(hh_text) is yes then
            give back no
        end
        if starts_with(hh_text, "[") then
            set hh_close to text.index_of(hh_text, "]")
            if hh_close is nothing or hh_close < 3 then
                give back no
            end
            set hh_inside to MiniServeText.slice_safe(hh_text, 1, hh_close - 1)
            if text.index_of(hh_inside, ":") is nothing then
                give back no
            end
            set hh_ipv6_allowed to "0123456789abcdefABCDEF:."
            set hh_i to 0
            while hh_i < length(hh_inside)
                if text.index_of(hh_ipv6_allowed, MiniServeText.char_at(hh_inside, hh_i)) is nothing then
                    give back no
                end
                set hh_i to hh_i + 1
            end
            set hh_after to MiniServeText.slice_safe(hh_text, hh_close + 1, length(hh_text) - hh_close - 1)
            if hh_after is "" then
                give back yes
            end
            if starts_with(hh_after, ":") is no then
                give back no
            end
            set hh_port to MiniServeText.slice_safe(hh_after, 1, length(hh_after) - 1)
            give back host_port_is_valid(hh_port)
        end
        set hh_colon to text.index_of(hh_text, ":")
        set hh_host to hh_text
        if hh_colon is not nothing then
            set hh_host to MiniServeText.slice_safe(hh_text, 0, hh_colon)
            set hh_port to MiniServeText.slice_safe(hh_text, hh_colon + 1, length(hh_text) - hh_colon - 1)
            if host_port_is_valid(hh_port) is no then
                give back no
            end
        end
        if hh_host is "" then
            give back no
        end
        set hh_allowed to "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789.-_"
        set hh_i to 0
        while hh_i < length(hh_host)
            if text.index_of(hh_allowed, MiniServeText.char_at(hh_host, hh_i)) is nothing then
                give back no
            end
            set hh_i to hh_i + 1
        end
        give back yes
    end

    to parse_request_line(pr_line)
        import MiniServeText
        if not is_text(pr_line) or pr_line is "" then
            give back {ok: no, message: "malformed request line"}
        end
        if contains(pr_line, "\t") then
            give back {ok: no, message: "malformed request line"}
        end
        set pr_first to MiniServeText.char_at(pr_line, 0)
        if pr_first is " " or pr_first is "\t" then
            give back {ok: no, message: "malformed request line"}
        end
        // RFC 9112 request-line uses exactly one SP between method,
        // request-target and HTTP-version; tabs, leading whitespace and
        // repeated spaces are rejected rather than normalized.
        set pr_sp1 to text.index_of(pr_line, " ")
        if pr_sp1 is nothing or pr_sp1 is 0 then
            give back {ok: no, message: "malformed request line"}
        end
        set pr_method to MiniServeText.slice_safe(pr_line, 0, pr_sp1)
        set pr_rest to MiniServeText.slice_safe(pr_line, pr_sp1 + 1, length(pr_line) - pr_sp1 - 1)
        set pr_sp2 to text.index_of(pr_rest, " ")
        if pr_sp2 is nothing or pr_sp2 is 0 then
            give back {ok: no, message: "malformed request line"}
        end
        set pr_target to MiniServeText.slice_safe(pr_rest, 0, pr_sp2)
        set pr_version to MiniServeText.slice_safe(pr_rest, pr_sp2 + 1, length(pr_rest) - pr_sp2 - 1)
        if pr_version is "" or contains(pr_version, " ") then
            give back {ok: no, message: "malformed request line"}
        end
        if is_header_token(pr_method) is no then
            give back {ok: no, message: "invalid method"}
        end
        if has_control_char(pr_target) is yes or contains(pr_target, "\t") then
            give back {ok: no, message: "invalid control character in request target"}
        end
        set pr_target_lower to lowercase(pr_target)
        set pr_is_absolute_target to no
        if starts_with(pr_target_lower, "http://") is yes or starts_with(pr_target_lower, "https://") is yes then
            set pr_is_absolute_target to yes
        end
        if pr_target is not "*" and starts_with(pr_target, "/") is no and pr_is_absolute_target is no then
            give back {ok: no, message: "invalid request target"}
        end
        if pr_is_absolute_target is no then
            if text.index_of(pr_target, "#") is not nothing then
                give back {ok: no, message: "invalid request target"}
            end
        end
        // Methods are case-sensitive per RFC 9110; dispatch must never
        // normalize "get" into "GET".
        if pr_version is not "HTTP/1.0" and pr_version is not "HTTP/1.1" then
            give back {ok: no, message: "unsupported HTTP version"}
        end
        give back {ok: yes, method: pr_method, target: pr_target, version: pr_version}
    end

    to parse_header_line(ph_line)
        import MiniServeText
        set ph_colon to text.index_of(ph_line, ":")
        if ph_colon is nothing then
            give back {ok: no, message: "malformed header"}
        end
        if ph_colon > 0 then
            set ph_before to MiniServeText.char_at(ph_line, ph_colon - 1)
            if ph_before is " " or ph_before is "\t" then
                give back {ok: no, message: "whitespace before header colon"}
            end
        end
        set ph_name to trim(MiniServeText.slice_safe(ph_line, 0, ph_colon))
        set ph_value to trim(MiniServeText.slice_safe(ph_line, ph_colon + 1, length(ph_line) - ph_colon - 1))
        if ph_name is "" then
            give back {ok: no, message: "empty header name"}
        end
        if is_header_token(ph_name) is no then
            give back {ok: no, message: "invalid header name"}
        end
        if has_control_char(ph_value) is yes then
            give back {ok: no, message: "invalid control character in header"}
        end
        give back {ok: yes, header: {name: ph_name, value: ph_value}}
    end

    to header_declared_length(hdl_text)
        import MiniServeText
        set hdl_result to nothing
        set hdl_seen to no
        set hdl_conflict to no
        for each hdl_line in split_header_lines(hdl_text)
            if trim(hdl_line) is not "" then
                set hdl_first to MiniServeText.char_at(hdl_line, 0)
                if hdl_first is not " " and hdl_first is not "\t" then
                    set hdl_parsed to parse_header_line(hdl_line)
                    if hdl_parsed.ok is yes then
                        set hdl_name to lowercase(hdl_parsed.header.name)
                        if hdl_name is "transfer-encoding" then
                            give back nothing
                        end
                        if hdl_name is "content-length" then
                            for each hdl_part in text.split(hdl_parsed.header.value, ",")
                                set hdl_number to MiniServeText.parse_uint(hdl_part)
                                if hdl_number is nothing then
                                    set hdl_conflict to yes
                                else if hdl_seen is no then
                                    set hdl_result to hdl_number
                                    set hdl_seen to yes
                                else if hdl_number is not hdl_result then
                                    set hdl_conflict to yes
                                end
                            end
                        end
                    end
                end
            else if hdl_line is not "" then
                give back nothing
            end
        end
        if hdl_conflict is yes or hdl_seen is no then
            give back nothing
        end
        give back hdl_result
    end

    to chunk_decode_body_text(cdbt_bytes)
        if length(cdbt_bytes) is 0 then
            give back {ok: yes, text: "", message: ""}
        end
        set cdbt_text to ""
        try
            set cdbt_text to bytes_text(cdbt_bytes)
        catch error
            give back {ok: no, text: "", message: "invalid body encoding"}
        end
        give back {ok: yes, text: cdbt_text, message: ""}
    end

    to chunk_decode_result(cdr_ok, cdr_need_more, cdr_oversized, cdr_header_oversized, cdr_body_bytes, cdr_all_bytes, cdr_consumed, cdr_message)
        set cdr_consumed_chars to 0
        if cdr_consumed > 0 and cdr_consumed <= length(cdr_all_bytes) then
            try
                set cdr_consumed_chars to length(bytes_text(take(cdr_all_bytes, cdr_consumed)))
            catch error
                set cdr_consumed_chars to cdr_consumed
            end
        else if cdr_consumed > length(cdr_all_bytes) then
            set cdr_consumed_chars to cdr_consumed
        end
        set cdr_body_text to chunk_decode_body_text(cdr_body_bytes)
        if cdr_body_text.ok is no then
            give back {ok: no, need_more: no, oversized: cdr_oversized, header_oversized: cdr_header_oversized, body: "", body_bytes: cdr_body_bytes, consumed: cdr_consumed_chars, message: cdr_body_text.message}
        end
        give back {ok: cdr_ok, need_more: cdr_need_more, oversized: cdr_oversized, header_oversized: cdr_header_oversized, body: cdr_body_text.text, body_bytes: cdr_body_bytes, consumed: cdr_consumed_chars, message: cdr_message}
    end

    to chunk_bytes_slice(cbs_bytes, cbs_start, cbs_count)
        // Copy one contiguous byte range in a single pass. Unlike
        // take(skip(bytes, start), count), this never copies the whole
        // remaining suffix, so per-chunk framing work stays linear in the
        // input instead of quadratic.
        set cbs_out to []
        if not is_number(cbs_start) or not is_number(cbs_count) then
            give back cbs_out
        end
        set cbs_i to cbs_start
        set cbs_end to cbs_start + cbs_count
        while cbs_i < cbs_end
            append("cbs_out", cbs_bytes[cbs_i])
            set cbs_i to cbs_i + 1
        end
        give back cbs_out
    end

    to chunk_find_lf(cfl_bytes, cfl_pos)
        set cfl_i to cfl_pos
        set cfl_total to length(cfl_bytes)
        while cfl_i < cfl_total
            if cfl_bytes[cfl_i] is 10 then
                give back cfl_i
            end
            set cfl_i to cfl_i + 1
        end
        give back nothing
    end

    to decode_chunked_limited(dc_text, dc_max, dc_max_header, dc_framing)
        import MiniServeText
        if not is_text(dc_text) and not is_list(dc_text) then
            give back {ok: no, need_more: no, oversized: no, header_oversized: no, body: "", consumed: 0, message: "chunked body must be bytes"}
        end
        if dc_framing is not 4 then
            give back {ok: no, need_more: no, oversized: no, header_oversized: no, body: "", consumed: 0, message: "invalid line ending"}
        end
        set dc_all_bytes to MiniServeText.bytes_of(dc_text)
        if dc_max is not nothing then
            if MiniServeText.is_finite_safe_number(dc_max) is no then
                give back chunk_decode_result(no, no, no, no, [], dc_all_bytes, 0, "invalid limit")
            end
            if dc_max < 0 then
                set dc_max to 0
            else
                set dc_max to floor(dc_max)
            end
        end
        if dc_max_header is not nothing then
            if MiniServeText.is_finite_safe_number(dc_max_header) is no then
                give back chunk_decode_result(no, no, no, no, [], dc_all_bytes, 0, "invalid limit")
            end
            if dc_max_header < 0 then
                set dc_max_header to 0
            else
                set dc_max_header to floor(dc_max_header)
            end
        end
        set dc_total to length(dc_all_bytes)
        set dc_pos to 0
        set dc_body_bytes to []
        set dc_body_len to 0
        set dc_chunk_count to 0
        // Bound the chunk count independently of the payload limit. Every chunk
        // spends at least three framing bytes on its size line, so chunk
        // framing is charged against the header budget: the framing may not
        // exceed max_header bytes. This rejects a "1\r\nx\r\n" flood after a
        // bounded number of iterations while still allowing ordinary 1 KiB
        // chunks inside a 16 MiB body.
        set dc_max_chunks to MSH_MAX_CHUNK_COUNT
        if is_number(dc_max_header) then
            set dc_header_chunks to floor(dc_max_header / 3) + 1
            if dc_header_chunks < 1024 then
                set dc_header_chunks to 1024
            end
            if dc_header_chunks < dc_max_chunks then
                set dc_max_chunks to dc_header_chunks
            end
        end
        while yes
            set dc_chunk_count to dc_chunk_count + 1
            if dc_chunk_count > dc_max_chunks then
                give back chunk_decode_result(no, no, no, no, dc_body_bytes, dc_all_bytes, dc_pos, "too many chunks")
            end
            set dc_nl to chunk_find_lf(dc_all_bytes, dc_pos)
            if dc_nl is nothing then
                set dc_remain_len to dc_total - dc_pos
                if is_number(dc_max_header) then
                    if dc_remain_len > dc_max_header then
                        give back chunk_decode_result(no, no, no, yes, dc_body_bytes, dc_all_bytes, dc_pos, "chunk size line too large")
                    end
                end
                give back chunk_decode_result(no, yes, no, no, dc_body_bytes, dc_all_bytes, dc_pos, "incomplete chunk size")
            end
            set dc_line_len to dc_nl - dc_pos
            if is_number(dc_max_header) then
                if dc_line_len > dc_max_header then
                    give back chunk_decode_result(no, no, no, yes, dc_body_bytes, dc_all_bytes, dc_pos, "chunk size line too large")
                end
            end
            set dc_line_bytes to chunk_bytes_slice(dc_all_bytes, dc_pos, dc_line_len)
            set dc_line_cr to no
            if length(dc_line_bytes) > 0 then
                if dc_line_bytes[length(dc_line_bytes) - 1] is 13 then
                    set dc_line_cr to yes
                    set dc_line_bytes to take(dc_line_bytes, length(dc_line_bytes) - 1)
                end
            end
            if dc_line_cr is no then
                give back chunk_decode_result(no, no, no, no, dc_body_bytes, dc_all_bytes, dc_pos, "invalid line ending")
            end
            set dc_line to ""
            try
                set dc_line to bytes_text(dc_line_bytes)
            catch error
                give back chunk_decode_result(no, no, no, no, dc_body_bytes, dc_all_bytes, dc_pos, "invalid chunk size")
            end
            set dc_semi to text.index_of(dc_line, ";")
            if dc_semi is not nothing then
                set dc_line to MiniServeText.slice_safe(dc_line, 0, dc_semi)
            end
            set dc_size to MiniServeText.hex_to_number(trim(dc_line))
            if dc_size is nothing then
                give back chunk_decode_result(no, no, no, no, dc_body_bytes, dc_all_bytes, dc_pos, "invalid chunk size")
            end
            if is_number(dc_max) then
                if dc_body_len + dc_size > dc_max then
                    give back chunk_decode_result(no, no, yes, no, dc_body_bytes, dc_all_bytes, dc_pos, "payload too large")
                end
            end
            set dc_data_start to dc_nl + 1
            if dc_size is 0 then
                set dc_trailer_pos to dc_data_start
                set dc_trailer_start to dc_data_start
                while yes
                    set dc_trailer_nl to chunk_find_lf(dc_all_bytes, dc_trailer_pos)
                    if dc_trailer_nl is nothing then
                        if is_number(dc_max_header) then
                            if dc_total - dc_trailer_pos > dc_max_header then
                                give back chunk_decode_result(no, no, no, yes, dc_body_bytes, dc_all_bytes, dc_trailer_pos, "trailer too large")
                            end
                        end
                        give back chunk_decode_result(no, yes, no, no, dc_body_bytes, dc_all_bytes, dc_trailer_pos, "incomplete trailer")
                    end
                    set dc_trailer_len to dc_trailer_nl - dc_trailer_pos
                    set dc_trailer_bytes to chunk_bytes_slice(dc_all_bytes, dc_trailer_pos, dc_trailer_len)
                    set dc_trailer_cr to no
                    if length(dc_trailer_bytes) > 0 then
                        if dc_trailer_bytes[length(dc_trailer_bytes) - 1] is 13 then
                            set dc_trailer_cr to yes
                            set dc_trailer_bytes to take(dc_trailer_bytes, length(dc_trailer_bytes) - 1)
                        end
                    end
                    if dc_trailer_cr is no then
                        give back chunk_decode_result(no, no, no, no, dc_body_bytes, dc_all_bytes, dc_trailer_pos, "invalid line ending")
                    end
                    set dc_trailer_pos to dc_trailer_nl + 1
                    if is_number(dc_max_header) then
                        if dc_trailer_pos - dc_trailer_start > dc_max_header then
                            give back chunk_decode_result(no, no, no, yes, dc_body_bytes, dc_all_bytes, dc_trailer_pos, "trailer too large")
                        end
                    end
                    set dc_trailer_line to ""
                    try
                        set dc_trailer_line to bytes_text(dc_trailer_bytes)
                    catch error
                        give back chunk_decode_result(no, no, no, no, dc_body_bytes, dc_all_bytes, dc_trailer_pos, "invalid trailer header")
                    end
                    if trim(dc_trailer_line) is "" then
                        if dc_trailer_line is not "" then
                            give back chunk_decode_result(no, no, no, no, dc_body_bytes, dc_all_bytes, dc_trailer_pos, "obsolete line folding in trailer")
                        end
                        break
                    end
                    set dc_trailer_first to MiniServeText.char_at(dc_trailer_line, 0)
                    if dc_trailer_first is " " or dc_trailer_first is "\t" then
                        give back chunk_decode_result(no, no, no, no, dc_body_bytes, dc_all_bytes, dc_trailer_pos, "obsolete line folding in trailer")
                    end
                    set dc_trailer_header to parse_header_line(dc_trailer_line)
                    if dc_trailer_header.ok is no then
                        give back chunk_decode_result(no, no, no, no, dc_body_bytes, dc_all_bytes, dc_trailer_pos, "invalid trailer header")
                    end
                    set dc_trailer_name to lowercase(dc_trailer_header.header.name)
                    if dc_trailer_name is "content-length" or dc_trailer_name is "transfer-encoding" or dc_trailer_name is "host" or dc_trailer_name is "connection" or dc_trailer_name is "trailer" then
                        give back chunk_decode_result(no, no, no, no, dc_body_bytes, dc_all_bytes, dc_trailer_pos, "forbidden trailer header")
                    end
                end
                give back chunk_decode_result(yes, no, no, no, dc_body_bytes, dc_all_bytes, dc_trailer_pos, "")
            end
            if dc_total - dc_data_start < dc_size then
                give back chunk_decode_result(no, yes, no, no, dc_body_bytes, dc_all_bytes, dc_data_start, "incomplete chunk")
            end
            set dc_chunk_i to dc_data_start
            set dc_chunk_end to dc_data_start + dc_size
            while dc_chunk_i < dc_chunk_end
                append("dc_body_bytes", dc_all_bytes[dc_chunk_i])
                set dc_chunk_i to dc_chunk_i + 1
            end
            set dc_body_len to dc_body_len + dc_size
            set dc_pos to dc_data_start + dc_size
            if is_number(dc_max) then
                if dc_body_len > dc_max then
                    give back chunk_decode_result(no, no, yes, no, dc_body_bytes, dc_all_bytes, dc_pos, "payload too large")
                end
            end
            if dc_total - dc_pos is 0 then
                give back chunk_decode_result(no, yes, no, no, dc_body_bytes, dc_all_bytes, dc_pos, "incomplete chunk terminator")
            end
            if dc_total - dc_pos < 2 and dc_all_bytes[dc_pos] is 13 then
                give back chunk_decode_result(no, yes, no, no, dc_body_bytes, dc_all_bytes, dc_pos, "incomplete chunk terminator")
            end
            if dc_all_bytes[dc_pos] is not 13 or dc_all_bytes[dc_pos + 1] is not 10 then
                give back chunk_decode_result(no, no, no, no, dc_body_bytes, dc_all_bytes, dc_pos, "invalid chunk terminator")
            end
            set dc_pos to dc_pos + 2
        end
    end

    to decode_chunked(dcw_text, dcw_max)
        import MiniServeText
        give back decode_chunked_limited(dcw_text, dcw_max, MSH_DEFAULT_MAX_HEADER_BYTES, 4)
    end

    to decode_chunked_bytes_limited(dcb_text, dcb_max, dcb_max_header, dcb_framing)
        // Byte-preserving chunk decoder for callers that need the raw payload
        // byte list even when it is not valid UTF-8. The legacy decoder keeps
        // its text-validating contract; this entry point never rejects a body
        // merely because it contains arbitrary binary bytes.
        set dcb_decoded to decode_chunked_limited(dcb_text, dcb_max, dcb_max_header, dcb_framing)
        set dcb_body_bytes to dcb_decoded.body_bytes
        if dcb_decoded.ok is yes then
            give back {ok: yes, need_more: no, oversized: no, header_oversized: no, body_bytes: dcb_body_bytes, consumed: dcb_decoded.consumed, message: ""}
        end
        if dcb_decoded.message is "invalid body encoding" then
            if dcb_decoded.oversized is no and dcb_decoded.header_oversized is no then
                give back {ok: yes, need_more: no, oversized: no, header_oversized: no, body_bytes: dcb_body_bytes, consumed: dcb_decoded.consumed, message: ""}
            end
        end
        give back {ok: no, need_more: dcb_decoded.need_more, oversized: dcb_decoded.oversized, header_oversized: dcb_decoded.header_oversized, body_bytes: dcb_body_bytes, consumed: dcb_decoded.consumed, message: dcb_decoded.message}
    end

    to parse_request_bounded_at(pr_raw, pr_offset, pr_max_body, pr_max_header)
        import MiniServeText
        if not is_text(pr_raw) then
            give back {ok: no, need_more: no, oversized: no, header_oversized: no, consumed: 0, request: nothing, message: "request must be text", fatal: yes}
        end
        set pr_start to 0
        if is_number(pr_offset) and pr_offset is pr_offset then
            set pr_start to floor(pr_offset)
        end
        if pr_start < 0 then
            set pr_start to 0
        end
        if pr_start > length(pr_raw) then
            set pr_start to length(pr_raw)
        end
        if pr_max_body is not nothing then
            if MiniServeText.is_finite_safe_number(pr_max_body) is no then
                give back {ok: no, need_more: no, oversized: no, header_oversized: no, consumed: 0, request: nothing, message: "invalid limit", fatal: yes}
            end
            if pr_max_body < 0 then
                set pr_max_body to 0
            else
                set pr_max_body to floor(pr_max_body)
            end
        end
        if pr_max_header is not nothing then
            if MiniServeText.is_finite_safe_number(pr_max_header) is no then
                give back {ok: no, need_more: no, oversized: no, header_oversized: no, consumed: 0, request: nothing, message: "invalid limit", fatal: yes}
            end
            if pr_max_header < 0 then
                set pr_max_header to 0
            else
                set pr_max_header to floor(pr_max_header)
            end
        end
        set pr_head to find_header_end_bounded(pr_raw, pr_start, pr_max_header)
        if pr_head.found is no then
            set pr_remain_chars to length(pr_raw) - pr_start
            if pr_max_header is not nothing then
                if is_number(pr_max_header) then
                    if pr_remain_chars > pr_max_header then
                        // The header is already longer than the configured byte cap
                        // (characters are never more numerous than UTF-8 bytes).
                        give back {ok: no, need_more: no, oversized: no, header_oversized: yes, consumed: 0, request: nothing, message: "request header too large", fatal: yes}
                    end
                end
            end
            set pr_incomplete_clean to MiniServeText.slice_safe(pr_raw, pr_start, pr_remain_chars)
            if ends_with(pr_incomplete_clean, "\r") then
                set pr_incomplete_clean to MiniServeText.slice_safe(pr_incomplete_clean, 0, length(pr_incomplete_clean) - 1)
            end
            if has_invalid_line_endings(pr_incomplete_clean) is yes then
                give back {ok: no, need_more: no, oversized: no, header_oversized: no, consumed: 0, request: nothing, message: "invalid line ending", fatal: yes}
            end
            if pr_max_header is not nothing then
                if is_number(pr_max_header) then
                    if MiniServeText.byte_length(pr_incomplete_clean) > pr_max_header then
                        give back {ok: no, need_more: no, oversized: no, header_oversized: yes, consumed: 0, request: nothing, message: "request header too large", fatal: yes}
                    end
                end
            end
            give back {ok: no, need_more: yes, oversized: no, header_oversized: no, consumed: 0, request: nothing, message: "incomplete headers", fatal: no}
        end
        if pr_head.width is not 4 then
            give back {ok: no, need_more: no, oversized: no, header_oversized: no, consumed: 0, request: nothing, message: "invalid line ending", fatal: yes}
        end
        if pr_max_header is not nothing then
            if is_number(pr_max_header) then
                if MiniServeText.byte_length(MiniServeText.slice_safe(pr_raw, pr_start, pr_head.index + pr_head.width)) > pr_max_header then
                    give back {ok: no, need_more: no, oversized: no, header_oversized: yes, consumed: 0, request: nothing, message: "request header too large", fatal: yes}
                end
            end
        end
        set pr_header_text to MiniServeText.slice_safe(pr_raw, pr_start, pr_head.index)
        if has_invalid_line_endings(pr_header_text) is yes then
            give back {ok: no, need_more: no, oversized: no, header_oversized: no, consumed: 0, request: nothing, message: "invalid line ending", fatal: yes}
        end
        set pr_lines to split_header_lines(pr_header_text)
        if length(pr_lines) is 0 then
            give back {ok: no, need_more: no, oversized: no, header_oversized: no, consumed: 0, request: nothing, message: "empty request", fatal: yes}
        end
        set pr_line_result to parse_request_line(pr_lines[0])
        if pr_line_result.ok is no then
            give back {ok: no, need_more: no, oversized: no, header_oversized: no, consumed: 0, request: nothing, message: pr_line_result.message, fatal: yes}
        end
        if MiniServeText.byte_length(pr_line_result.target) > MSH_MAX_TARGET_BYTES then
            give back {ok: no, need_more: no, oversized: no, header_oversized: no, consumed: 0, request: nothing, message: "request target too large", fatal: yes}
        end
        set pr_headers to []
        set pr_i to 1
        while pr_i < length(pr_lines)
            set pr_line to pr_lines[pr_i]
            if trim(pr_line) is not "" then
                set pr_first_char to MiniServeText.char_at(pr_line, 0)
                if pr_first_char is " " or pr_first_char is "\t" then
                    give back {ok: no, need_more: no, oversized: no, header_oversized: no, consumed: 0, request: nothing, message: "obsolete line folding", fatal: yes}
                end
                set pr_header_result to parse_header_line(pr_line)
                if pr_header_result.ok is no then
                    give back {ok: no, need_more: no, oversized: no, header_oversized: no, consumed: 0, request: nothing, message: pr_header_result.message, fatal: yes}
                end
                set pr_headers to push(pr_headers, pr_header_result.header)
            else if pr_line is not "" then
                // Whitespace-only lines are obs-fold continuation lines even
                // though trim() is empty; reject them instead of skipping.
                give back {ok: no, need_more: no, oversized: no, header_oversized: no, consumed: 0, request: nothing, message: "obsolete line folding", fatal: yes}
            end
            set pr_i to pr_i + 1
        end
        set pr_body_start to pr_head.index + pr_head.width
        set pr_body_abs to pr_start + pr_body_start
        set pr_body to ""
        set pr_consumed to pr_body_start
        set pr_length to 0
        set pr_has_length to no
        set pr_length_numbers to []
        for each pr_length_header in header_values(pr_headers, "content-length")
            if is_text(pr_length_header) then
                for each pr_length_part in text.split(pr_length_header, ",")
                    set pr_length_number to MiniServeText.parse_uint(pr_length_part)
                    if pr_length_number is nothing then
                        give back {ok: no, need_more: no, oversized: no, header_oversized: no, consumed: 0, request: nothing, message: "invalid content-length", fatal: yes}
                    end
                    if pr_length_number < 0 then
                        give back {ok: no, need_more: no, oversized: no, header_oversized: no, consumed: 0, request: nothing, message: "invalid content-length", fatal: yes}
                    end
                    if pr_has_length is no then
                        set pr_length to pr_length_number
                        set pr_has_length to yes
                    end
                    set pr_length_numbers to push(pr_length_numbers, pr_length_number)
                end
            end
        end
        if pr_has_length is yes then
            for each pr_length_number in pr_length_numbers
                if pr_length_number is not pr_length then
                    give back {ok: no, need_more: no, oversized: no, header_oversized: no, consumed: 0, request: nothing, message: "conflicting content-length", fatal: yes}
                end
            end
        end
        set pr_transfer_headers to header_values(pr_headers, "transfer-encoding")
        set pr_transfer_tokens to []
        set pr_transfer_bad to no
        for each pr_transfer_header in pr_transfer_headers
            if not is_text(pr_transfer_header) then
                set pr_transfer_bad to yes
            else if trim(pr_transfer_header) is "" then
                set pr_transfer_bad to yes
            else
                for each pr_transfer_part in text.split(pr_transfer_header, ",")
                    set pr_transfer_token to lowercase(trim(pr_transfer_part))
                    // Reject empty or whitespace-only list elements (for example
                    // "chunked," or ",chunked" or "chunked, , chunked"): strict
                    // proxies treat these differently and they enable smuggling.
                    if pr_transfer_token is "" then
                        set pr_transfer_bad to yes
                    else
                        set pr_transfer_tokens to push(pr_transfer_tokens, pr_transfer_token)
                    end
                end
            end
        end
        if length(pr_transfer_headers) > 0 and (pr_transfer_bad is yes or length(pr_transfer_tokens) is 0) then
            give back {ok: no, need_more: no, oversized: no, header_oversized: no, consumed: 0, request: nothing, message: "unsupported transfer-encoding", fatal: yes}
        end
        set pr_chunked to no
        if length(pr_transfer_tokens) > 0 then
            if pr_has_length is yes then
                give back {ok: no, need_more: no, oversized: no, header_oversized: no, consumed: 0, request: nothing, message: "conflicting content-length and transfer-encoding", fatal: yes}
            end
            if length(pr_transfer_tokens) is not 1 then
                give back {ok: no, need_more: no, oversized: no, header_oversized: no, consumed: 0, request: nothing, message: "unsupported transfer-encoding", fatal: yes}
            end
            if pr_transfer_tokens[0] is not "chunked" then
                give back {ok: no, need_more: no, oversized: no, header_oversized: no, consumed: 0, request: nothing, message: "unsupported transfer-encoding", fatal: yes}
            end
            set pr_chunked to yes
        end
        set pr_avail_chars to length(pr_raw) - pr_body_abs
        if pr_avail_chars < 0 then
            set pr_avail_chars to 0
        end
        if pr_chunked is yes then
            set pr_chunk_window to 512
            set pr_decoded to nothing
            while yes
                set pr_chunk_len to pr_chunk_window
                if pr_chunk_len > pr_avail_chars then
                    set pr_chunk_len to pr_avail_chars
                end
                set pr_chunk_slice to MiniServeText.slice_safe(pr_raw, pr_body_abs, pr_chunk_len)
                set pr_decoded to decode_chunked_limited(pr_chunk_slice, pr_max_body, pr_max_header, pr_head.width)
                if pr_decoded.ok is yes or pr_decoded.need_more is no or pr_chunk_len >= pr_avail_chars then
                    break
                end
                set pr_chunk_window to pr_chunk_window * 2
            end
            if pr_decoded.ok is no then
                give back {ok: no, need_more: pr_decoded.need_more, oversized: pr_decoded.oversized, header_oversized: pr_decoded.header_oversized, consumed: 0, request: nothing, message: pr_decoded.message, fatal: pr_decoded.need_more is no}
            end
            set pr_body to pr_decoded.body
            set pr_consumed to pr_body_start + pr_decoded.consumed
        else
            if is_number(pr_max_body) and pr_has_length is yes then
                if pr_length > pr_max_body then
                    give back {ok: no, need_more: no, oversized: yes, header_oversized: no, consumed: 0, request: nothing, message: "payload too large", fatal: yes}
                end
            end
            // A content-length body consumes at most pr_length characters
            // (UTF-8 characters are never longer than one byte each). Slice
            // only that bounded window so a long pipelined tail is not copied
            // for every request.
            set pr_remainder_chars to pr_avail_chars
            if pr_remainder_chars > pr_length then
                set pr_remainder_chars to pr_length
            end
            set pr_remainder to MiniServeText.slice_safe(pr_raw, pr_body_abs, pr_remainder_chars)
            if MiniServeText.byte_length(pr_remainder) < pr_length then
                give back {ok: no, need_more: yes, oversized: no, header_oversized: no, consumed: 0, request: nothing, message: "incomplete body", fatal: no}
            end
            set pr_body_result to MiniServeText.take_bytes_checked(pr_remainder, pr_length)
            if pr_body_result.ok is no then
                give back {ok: no, need_more: no, oversized: no, header_oversized: no, consumed: 0, request: nothing, message: pr_body_result.message, fatal: yes}
            end
            set pr_body to pr_body_result.text
            set pr_consumed to pr_body_start + length(pr_body)
        end
        set pr_bad_host to no
        set pr_hosts to header_values(pr_headers, "host")
        if pr_line_result.version is "HTTP/1.1" then
            if length(pr_hosts) is not 1 then
                set pr_bad_host to yes
            else if host_header_is_valid(pr_hosts[0]) is no then
                set pr_bad_host to yes
            end
        else if length(pr_hosts) > 1 then
            set pr_bad_host to yes
        else if length(pr_hosts) is 1 then
            if host_header_is_valid(pr_hosts[0]) is no then
                set pr_bad_host to yes
            end
        end
        if pr_bad_host is yes then
            if target_has_parent(pr_line_result.target) is yes then
                give back {ok: no, need_more: no, oversized: no, header_oversized: no, consumed: 0, request: nothing, message: "forbidden target", fatal: yes}
            end
            give back {ok: no, need_more: no, oversized: no, header_oversized: no, consumed: 0, request: nothing, message: "invalid host", fatal: yes}
        end
        set pr_target to parse_target(pr_line_result.target)
        if pr_target.ok is no then
            give back {ok: no, need_more: no, oversized: no, header_oversized: no, consumed: 0, request: nothing, message: "invalid percent-encoding", fatal: yes}
        end
        set pr_query_params to parse_query(pr_target.query)
        if pr_query_params is nothing then
            give back {ok: no, need_more: no, oversized: no, header_oversized: no, consumed: 0, request: nothing, message: "invalid percent-encoding", fatal: yes}
        end
        set pr_request to {method: pr_line_result.method, target: pr_target.target, path: pr_target.path, raw_path: pr_target.raw_path, query: pr_target.query, query_params: pr_query_params, version: pr_line_result.version, headers: pr_headers, body: pr_body, params: []}
        give back {ok: yes, need_more: no, oversized: no, header_oversized: no, consumed: pr_consumed, request: pr_request, message: "", fatal: no}
    end

    to parse_request_bounded(pr_raw, pr_max_body, pr_max_header)
        give back parse_request_bounded_at(pr_raw, 0, pr_max_body, pr_max_header)
    end

    to parse_request(pq_raw)
        import MiniServeText
        give back parse_request_bounded(pq_raw, nothing, MSH_DEFAULT_MAX_HEADER_BYTES)
    end

    to parse_request_limited(pq_raw, pq_max_body)
        import MiniServeText
        give back parse_request_bounded(pq_raw, pq_max_body, MSH_DEFAULT_MAX_HEADER_BYTES)
    end

    to parse_requests(prs_raw)
        import MiniServeText
        set prs_result to []
        set prs_offset to 0
        while prs_offset < length(prs_raw)
            set prs_rest to MiniServeText.slice_safe(prs_raw, prs_offset, length(prs_raw) - prs_offset)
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

    to reason_phrase(rp_status)
        import MiniServeText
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
        else if rp_status is 205 then
            give back "Reset Content"
        else if rp_status is 206 then
            give back "Partial Content"
        else if rp_status is 301 then
            give back "Moved Permanently"
        else if rp_status is 302 then
            give back "Found"
        else if rp_status is 303 then
            give back "See Other"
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
        else if rp_status is 408 then
            give back "Request Timeout"
        else if rp_status is 409 then
            give back "Conflict"
        else if rp_status is 411 then
            give back "Length Required"
        else if rp_status is 412 then
            give back "Precondition Failed"
        else if rp_status is 413 then
            give back "Payload Too Large"
        else if rp_status is 414 then
            give back "URI Too Long"
        else if rp_status is 415 then
            give back "Unsupported Media Type"
        else if rp_status is 416 then
            give back "Range Not Satisfiable"
        else if rp_status is 417 then
            give back "Expectation Failed"
        else if rp_status is 422 then
            give back "Unprocessable Entity"
        else if rp_status is 426 then
            give back "Upgrade Required"
        else if rp_status is 429 then
            give back "Too Many Requests"
        else if rp_status is 431 then
            give back "Request Header Fields Too Large"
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
        else if rp_status is 505 then
            give back "HTTP Version Not Supported"
        end
        give back "Unknown"
    end

    to status_is_valid(sv_status)
        if not is_number(sv_status) then
            give back no
        end
        if floor(sv_status) is not sv_status then
            give back no
        end
        if sv_status < 100 or sv_status > 599 then
            give back no
        end
        give back yes
    end

    to make_response(mr_status, mr_headers, mr_body)
        import MiniServeText
        if status_is_valid(mr_status) is no then
            set mr_status to 500
        end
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
        import MiniServeText
        set tr_content_type to tr_type
        if not is_text(tr_content_type) or tr_content_type is "" then
            set tr_content_type to MSH_TEXT_TYPE
        end
        set tr_headers to header_add([], "Content-Type", tr_content_type)
        give back make_response(tr_status, tr_headers, tr_body)
    end

    to html_response(hr_status, hr_body)
        import MiniServeText
        give back text_response(hr_status, hr_body, MSH_HTML_TYPE)
    end

    to json_response(jr_status, jr_value, jr_headers)
        import MiniServeText
        set jr_body to json.stringify(jr_value)
        set jr_result to header_set(jr_headers, "Content-Type", MSH_JSON_TYPE)
        give back make_response(jr_status, jr_result, jr_body)
    end

    to empty_response(er_status)
        import MiniServeText
        give back make_response(er_status, [], "")
    end

    to redirect_response(rd_status, rd_location)
        import MiniServeText
        set rd_headers to header_add([], "Location", rd_location)
        give back make_response(rd_status, rd_headers, "")
    end

    to is_status_reason_safe(sr_text)
        import MiniServeText
        if not is_text(sr_text) or trim(sr_text) is "" then
            give back no
        end
        set sr_bytes to bytes_from_text(sr_text)
        for each sr_byte in sr_bytes
            if sr_byte < 32 or sr_byte is 127 then
                give back no
            end
        end
        give back yes
    end

    to serialize_response(sr_response, sr_method)
        import MiniServeText
        set sr_status to 200
        if is_record(sr_response) then
            if status_is_valid(sr_response.status) is yes then
                set sr_status to sr_response.status
            else
                set sr_status to 500
            end
        end
        set sr_reason to reason_phrase(sr_status)
        if is_record(sr_response) then
            if is_status_reason_safe(sr_response.reason) is yes then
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
        set sr_no_body to no
        if sr_method is "HEAD" then
            set sr_no_body to yes
        end
        if sr_status is 204 or sr_status is 205 or sr_status is 304 then
            set sr_no_body to yes
        end
        if sr_status >= 100 and sr_status < 200 then
            set sr_no_body to yes
        end
        set sr_clean_headers to []
        set sr_head_length to nothing
        if is_record(sr_response) then
            if MiniServeText.is_finite_safe_number(sr_response.head_length) is yes then
                if sr_response.head_length >= 0 and floor(sr_response.head_length) is sr_response.head_length then
                    set sr_head_length to floor(sr_response.head_length)
                end
            end
        end
        for each sr_header in sr_headers
            if is_record(sr_header) then
                if is_text(sr_header.name) and is_text(sr_header.value) then
                    if is_header_token(sr_header.name) is yes and has_control_char(sr_header.value) is no then
                        set sr_clean_name to lowercase(sr_header.name)
                        // Responses are always length-framed by this serializer from
                        // the actual body or validated internal metadata; never trust
                        // caller Content-Length or emit Transfer-Encoding.
                        if sr_clean_name is not "transfer-encoding" and sr_clean_name is not "content-length" then
                            set sr_clean_headers to push(sr_clean_headers, {name: sr_header.name, value: sr_header.value})
                        end
                    end
                end
            end
        end
        set sr_headers to sr_clean_headers
        for each sr_secure in MSH_SECURITY_HEADERS
            if header_get(sr_headers, sr_secure.name) is nothing then
                set sr_headers to header_set(sr_headers, sr_secure.name, sr_secure.value)
            end
        end
        set sr_body_bytes to MiniServeText.byte_length(sr_body)
        if sr_status is 204 then
            set sr_headers to header_remove(sr_headers, "Content-Length")
            set sr_headers to header_remove(sr_headers, "Transfer-Encoding")
        else if sr_status is 304 then
            set sr_headers to header_remove(sr_headers, "Transfer-Encoding")
            set sr_headers to header_remove(sr_headers, "Content-Length")
            if sr_head_length is not nothing then
                set sr_headers to header_set(sr_headers, "Content-Length", to_text(sr_head_length))
            end
        else if sr_status is 205 then
            set sr_headers to header_remove(sr_headers, "Transfer-Encoding")
        else if sr_status >= 100 and sr_status < 200 then
            set sr_headers to header_remove(sr_headers, "Content-Length")
            set sr_headers to header_remove(sr_headers, "Transfer-Encoding")
        end
        if sr_status is 205 then
            set sr_headers to header_set(sr_headers, "Content-Length", "0")
        else if sr_status is not 204 and sr_status is not 304 then
            if sr_status < 100 or sr_status >= 200 then
                // GET/error/range framing comes from the actual emitted body.
                // HEAD emits no body: when the handler supplied the body it is
                // measured; otherwise only validated internal head_length
                // metadata (range/multipart HEAD) is allowed, never caller input.
                if sr_method is not "HEAD" then
                    set sr_headers to header_set(sr_headers, "Content-Length", to_text(sr_body_bytes))
                else if sr_body_bytes > 0 then
                    set sr_headers to header_set(sr_headers, "Content-Length", to_text(sr_body_bytes))
                else if sr_head_length is not nothing then
                    set sr_headers to header_set(sr_headers, "Content-Length", to_text(sr_head_length))
                else
                    set sr_headers to header_set(sr_headers, "Content-Length", "0")
                end
            end
        end
        if header_get(sr_headers, "Server") is nothing then
            set sr_headers to header_set(sr_headers, "Server", MSH_SERVER_NAME + "/" + MSH_SERVER_VERSION)
        end
        if header_get(sr_headers, "Date") is nothing then
            set sr_headers to header_set(sr_headers, "Date", time.format(time.now().seconds, "%a, %d %b %Y %H:%M:%S GMT"))
        end
        set sr_output to "HTTP/1.1 " + to_text(sr_status) + " " + sr_reason + MSH_CRLF
        for each sr_header in sr_headers
            set sr_output to sr_output + sr_header.name + ": " + sr_header.value + MSH_CRLF
        end
        set sr_output to sr_output + MSH_CRLF
        if sr_no_body is no then
            set sr_output to sr_output + sr_body
        end
        give back sr_output
    end

    to normalize_etag(ne_value)
        import MiniServeText
        if not is_text(ne_value) then
            give back ""
        end
        set ne_text to trim(ne_value)
        if starts_with(ne_text, "W/") or starts_with(ne_text, "w/") then
            set ne_text to trim(MiniServeText.slice_safe(ne_text, 2, length(ne_text) - 2))
        end
        give back ne_text
    end

    to etag_matches(em_header, em_etag)
        import MiniServeText
        if em_header is nothing then
            give back no
        end
        set em_want to normalize_etag(em_etag)
        for each em_part in text.split(em_header, ",")
            set em_clean to trim(em_part)
            if em_clean is "*" then
                give back yes
            end
            if normalize_etag(em_clean) is em_want then
                give back yes
            end
        end
        give back no
    end

    to etag_strong_matches(esm_header, esm_etag)
        import MiniServeText
        if esm_header is nothing then
            give back no
        end
        set esm_want to normalize_etag(esm_etag)
        for each esm_part in text.split(esm_header, ",")
            set esm_clean to trim(esm_part)
            if esm_clean is "*" then
                give back yes
            end
            if starts_with(esm_clean, "W/") is no and starts_with(esm_clean, "w/") is no then
                if normalize_etag(esm_clean) is esm_want then
                    give back yes
                end
            end
        end
        give back no
    end

    to evaluate_conditionals(ecn_request, ecn_etag, ecn_method)
        import MiniServeText
        set ecn_match_values to header_values(ecn_request.headers, "if-match")
        if length(ecn_match_values) > 0 then
            set ecn_match to join(ecn_match_values, ", ")
            if etag_strong_matches(ecn_match, ecn_etag) is no then
                give back {handled: yes, response: make_response(412, header_add([], "Content-Type", MSH_TEXT_TYPE), "Precondition Failed\n")}
            end
        end
        set ecn_none_values to header_values(ecn_request.headers, "if-none-match")
        if length(ecn_none_values) > 0 then
            set ecn_none to join(ecn_none_values, ", ")
            if etag_matches(ecn_none, ecn_etag) is yes then
                if ecn_method is "GET" or ecn_method is "HEAD" then
                    set ecn_headers to header_add([], "ETag", ecn_etag)
                    give back {handled: yes, response: make_response(304, ecn_headers, "")}
                end
                give back {handled: yes, response: make_response(412, header_add([], "Content-Type", MSH_TEXT_TYPE), "Precondition Failed\n")}
            end
        end
        give back {handled: no, response: nothing}
    end

    to content_range_header(crh_start, crh_finish, crh_total)
        import MiniServeText
        give back "bytes " + to_text(crh_start) + "-" + to_text(crh_finish) + "/" + to_text(crh_total)
    end

    to byte_slice_text(bst_text, bst_start, bst_finish)
        import MiniServeText
        // Copy the requested byte window in one pass. The previous
        // take/skip pair copied the whole prefix and suffix on every range,
        // so 64 small ranges near the end of a 16 MiB body amplified work to
        // roughly a gigabyte of copying.
        if not is_text(bst_text) then
            give back ""
        end
        if not is_number(bst_start) or not is_number(bst_finish) then
            give back ""
        end
        set bst_bytes to bytes_from_text(bst_text)
        set bst_total to length(bst_bytes)
        set bst_from to floor(bst_start)
        set bst_to to floor(bst_finish)
        if bst_from < 0 then
            set bst_from to 0
        end
        if bst_to >= bst_total then
            set bst_to to bst_total - 1
        end
        if bst_to < bst_from or bst_from >= bst_total then
            give back ""
        end
        set bst_out_bytes to []
        set bst_i to bst_from
        while bst_i <= bst_to
            append("bst_out_bytes", bst_bytes[bst_i])
            set bst_i to bst_i + 1
        end
        set bst_out to ""
        try
            set bst_out to bytes_text(bst_out_bytes)
        catch error
            set bst_out to ""
        end
        give back bst_out
    end

    to byte_slice_text_checked(bstc_text, bstc_start, bstc_finish)
        import MiniServeText
        // Distinguish an empty valid window from an unrepresentable slice that
        // splits a UTF-8 code point. Splitting multibyte characters cannot be
        // represented by Redblue's text type, so callers must fail closed or
        // ignore the range instead of emitting an empty/corrupt body.
        if not is_text(bstc_text) or not is_number(bstc_start) or not is_number(bstc_finish) then
            give back {ok: no, text: "", message: "invalid byte slice"}
        end
        set bstc_bytes to bytes_from_text(bstc_text)
        set bstc_total to length(bstc_bytes)
        set bstc_from to floor(bstc_start)
        set bstc_to to floor(bstc_finish)
        if bstc_from < 0 then
            set bstc_from to 0
        end
        if bstc_to >= bstc_total then
            set bstc_to to bstc_total - 1
        end
        if bstc_to < bstc_from or bstc_from >= bstc_total then
            give back {ok: yes, text: "", message: ""}
        end
        set bstc_out_bytes to []
        set bstc_i to bstc_from
        while bstc_i <= bstc_to
            append("bstc_out_bytes", bstc_bytes[bstc_i])
            set bstc_i to bstc_i + 1
        end
        set bstc_out to ""
        try
            set bstc_out to bytes_text(bstc_out_bytes)
        catch error
            give back {ok: no, text: "", message: "range splits UTF-8 code point"}
        end
        give back {ok: yes, text: bstc_out, message: ""}
    end

    to parse_range_part(prp_text, prp_total)
        import MiniServeText
        set prp_clean to trim(prp_text)
        set prp_dash to text.index_of(prp_clean, "-")
        if prp_dash is nothing then
            give back {ok: no, start: 0, finish: 0, suffix: no, unsatisfiable: no}
        end
        set prp_left to trim(MiniServeText.slice_safe(prp_clean, 0, prp_dash))
        set prp_right to trim(MiniServeText.slice_safe(prp_clean, prp_dash + 1, length(prp_clean) - prp_dash - 1))
        if prp_total < 0 then
            set prp_total to 0
        end
        if prp_left is "" then
            if prp_right is "" then
                give back {ok: no, start: 0, finish: 0, suffix: yes, unsatisfiable: no}
            end
            set prp_count to MiniServeText.parse_int(prp_right)
            if prp_count is nothing then
                give back {ok: no, start: 0, finish: 0, suffix: yes, unsatisfiable: no}
            end
            if prp_count < 0 then
                give back {ok: no, start: 0, finish: 0, suffix: yes, unsatisfiable: no}
            end
            if prp_count is 0 or prp_total is 0 then
                give back {ok: yes, start: 0, finish: -1, suffix: yes, unsatisfiable: yes}
            end
            set prp_start to prp_total - prp_count
            if prp_start < 0 then
                set prp_start to 0
            end
            give back {ok: yes, start: prp_start, finish: prp_total - 1, suffix: yes, unsatisfiable: no}
        end
        set prp_start to MiniServeText.parse_int(prp_left)
        if prp_start is nothing then
            give back {ok: no, start: 0, finish: 0, suffix: no, unsatisfiable: no}
        end
        if prp_start < 0 then
            give back {ok: no, start: 0, finish: 0, suffix: no, unsatisfiable: no}
        end
        if prp_right is "" then
            if prp_start >= prp_total then
                give back {ok: yes, start: prp_start, finish: -1, suffix: no, unsatisfiable: yes}
            end
            give back {ok: yes, start: prp_start, finish: prp_total - 1, suffix: no, unsatisfiable: no}
        end
        set prp_finish to MiniServeText.parse_int(prp_right)
        if prp_finish is nothing then
            give back {ok: no, start: 0, finish: 0, suffix: no, unsatisfiable: no}
        end
        if prp_finish < 0 then
            give back {ok: no, start: 0, finish: 0, suffix: no, unsatisfiable: no}
        end
        if prp_start > prp_finish then
            give back {ok: yes, start: prp_start, finish: prp_finish, suffix: no, unsatisfiable: yes}
        end
        if prp_start >= prp_total then
            give back {ok: yes, start: prp_start, finish: prp_finish, suffix: no, unsatisfiable: yes}
        end
        if prp_finish >= prp_total then
            set prp_finish to prp_total - 1
        end
        give back {ok: yes, start: prp_start, finish: prp_finish, suffix: no, unsatisfiable: no}
    end

    to parse_ranges(prs_text, prs_total)
        import MiniServeText
        if not is_text(prs_text) then
            give back {ok: no, ranges: [], unsatisfiable: no}
        end
        set prs_value to trim(prs_text)
        if starts_with(lowercase(prs_value), "bytes=") is no then
            give back {ok: no, ranges: [], unsatisfiable: no}
        end
        set prs_body to MiniServeText.slice_safe(prs_value, 6, length(prs_value) - 6)
        set prs_ranges to []
        set prs_any to no
        set prs_all_unsat to yes
        set prs_seen to 0
        for each prs_part in text.split(prs_body, ",")
            if trim(prs_part) is not "" then
                set prs_seen to prs_seen + 1
                // Refuse oversized range lists before parsing or sorting so a
                // giant multi-range header cannot drive quadratic work.
                if prs_seen > MSH_MAX_RANGES then
                    give back {ok: no, ranges: [], unsatisfiable: no}
                end
                set prs_parsed to parse_range_part(prs_part, prs_total)
                if prs_parsed.ok is no then
                    give back {ok: no, ranges: [], unsatisfiable: no}
                end
                set prs_any to yes
                if prs_parsed.unsatisfiable is no then
                    set prs_ranges to push(prs_ranges, {start: prs_parsed.start, finish: prs_parsed.finish})
                    set prs_all_unsat to no
                end
            end
        end
        if prs_any is no then
            give back {ok: no, ranges: [], unsatisfiable: no}
        end
        if prs_all_unsat is yes then
            give back {ok: yes, ranges: [], unsatisfiable: yes}
        end
        give back {ok: yes, ranges: prs_ranges, unsatisfiable: no}
    end

    to combined_range_header(crhs_headers)
        import MiniServeText
        set crhs_values to header_values(crhs_headers, "range")
        if length(crhs_values) is 0 then
            give back nothing
        end
        set crhs_first to trim(crhs_values[0])
        if starts_with(lowercase(crhs_first), "bytes=") is no then
            give back crhs_first
        end
        set crhs_body to MiniServeText.slice_safe(crhs_first, 6, length(crhs_first) - 6)
        set crhs_i to 1
        while crhs_i < length(crhs_values)
            set crhs_next to trim(crhs_values[crhs_i])
            if starts_with(lowercase(crhs_next), "bytes=") then
                set crhs_next to MiniServeText.slice_safe(crhs_next, 6, length(crhs_next) - 6)
            end
            if crhs_next is not "" then
                if crhs_body is "" then
                    set crhs_body to crhs_next
                else
                    set crhs_body to crhs_body + "," + crhs_next
                end
            end
            set crhs_i to crhs_i + 1
        end
        give back "bytes=" + crhs_body
    end

    to coalesce_ranges(cr_ranges)
        import MiniServeText
        set cr_sorted to sort(cr_ranges, "start")
        set cr_result to []
        set cr_has to no
        set cr_start to 0
        set cr_finish to 0
        for each cr_range in cr_sorted
            if cr_has is no then
                set cr_start to cr_range.start
                set cr_finish to cr_range.finish
                set cr_has to yes
            else if cr_range.start <= cr_finish + 1 then
                if cr_range.finish > cr_finish then
                    set cr_finish to cr_range.finish
                end
            else
                set cr_result to push(cr_result, {start: cr_start, finish: cr_finish})
                set cr_start to cr_range.start
                set cr_finish to cr_range.finish
            end
        end
        if cr_has is yes then
            set cr_result to push(cr_result, {start: cr_start, finish: cr_finish})
        end
        give back cr_result
    end

    to range_total_bytes(rtb_ranges)
        import MiniServeText
        set rtb_total to 0
        for each rtb_range in rtb_ranges
            if rtb_range.finish >= rtb_range.start then
                set rtb_total to rtb_total + rtb_range.finish - rtb_range.start + 1
            end
        end
        give back rtb_total
    end

    to multipart_range_boundary(mrb_body)
        import MiniServeText
        set mrb_base to "app-miniserve-range-boundary"
        set mrb_boundary to mrb_base
        set mrb_guard to 0
        while contains(mrb_body, mrb_boundary) and mrb_guard < 8
            set mrb_boundary to mrb_boundary + "x"
            set mrb_guard to mrb_guard + 1
        end
        if contains(mrb_body, mrb_boundary) then
            set mrb_boundary to mrb_base + "-" + hash.sha256(mrb_body)
        end
        give back mrb_boundary
    end

    to multipart_range_response(mpr_body, mpr_type, mpr_ranges, mpr_etag, mpr_head)
        import MiniServeText
        set mpr_boundary to multipart_range_boundary(mpr_body)
        set mpr_total to MiniServeText.byte_length(mpr_body)
        set mpr_headers to header_add([], "Content-Type", "multipart/byteranges; boundary=" + mpr_boundary)
        set mpr_headers to header_add(mpr_headers, "ETag", mpr_etag)
        set mpr_headers to header_add(mpr_headers, "Accept-Ranges", "bytes")
        set mpr_headers to header_add(mpr_headers, "Cache-Control", "no-cache")
        if mpr_head is yes then
            set mpr_length to MiniServeText.byte_length("--" + mpr_boundary + "--" + MSH_CRLF)
            for each mpr_range in mpr_ranges
                set mpr_head_slice to byte_slice_text_checked(mpr_body, mpr_range.start, mpr_range.finish)
                if mpr_head_slice.ok is no then
                    give back nothing
                end
                set mpr_from to floor(mpr_range.start)
                set mpr_to to floor(mpr_range.finish)
                if mpr_from < 0 then
                    set mpr_from to 0
                end
                if mpr_to >= mpr_total then
                    set mpr_to to mpr_total - 1
                end
                set mpr_piece_length to 0
                if mpr_to >= mpr_from then
                    set mpr_piece_length to mpr_to - mpr_from + 1
                end
                set mpr_head_text to "--" + mpr_boundary + MSH_CRLF
                set mpr_head_text to mpr_head_text + "Content-Type: " + mpr_type + MSH_CRLF
                set mpr_head_text to mpr_head_text + "Content-Range: " + content_range_header(mpr_range.start, mpr_range.finish, mpr_total) + MSH_CRLF + MSH_CRLF
                set mpr_length to mpr_length + MiniServeText.byte_length(mpr_head_text) + mpr_piece_length + 2
            end
            set mpr_headers to header_add(mpr_headers, "Content-Length", to_text(mpr_length))
            set mpr_head_response to make_response(206, mpr_headers, "")
            set mpr_head_response.head_length to mpr_length
            give back mpr_head_response
        end
        set mpr_parts to []
        for each mpr_range in mpr_ranges
            set mpr_slice to byte_slice_text_checked(mpr_body, mpr_range.start, mpr_range.finish)
            if mpr_slice.ok is no then
                give back nothing
            end
            set mpr_piece to mpr_slice.text
            set mpr_part_head to "--" + mpr_boundary + MSH_CRLF
            set mpr_part_head to mpr_part_head + "Content-Type: " + mpr_type + MSH_CRLF
            set mpr_part_head to mpr_part_head + "Content-Range: " + content_range_header(mpr_range.start, mpr_range.finish, mpr_total) + MSH_CRLF + MSH_CRLF
            set mpr_parts to push(mpr_parts, mpr_part_head + mpr_piece + MSH_CRLF)
        end
        set mpr_out to join(mpr_parts, "")
        set mpr_out to mpr_out + "--" + mpr_boundary + "--" + MSH_CRLF
        give back make_response(206, mpr_headers, mpr_out)
    end

    to range_response(rrs_request, rrs_body, rrs_type, rrs_etag, rrs_head)
        import MiniServeText
        set rrs_header to combined_range_header(rrs_request.headers)
        if rrs_header is nothing then
            give back nothing
        end
        set rrs_if_ranges to header_values(rrs_request.headers, "if-range")
        if length(rrs_if_ranges) > 1 then
            give back nothing
        end
        if length(rrs_if_ranges) is 1 then
            if etag_strong_matches(trim(rrs_if_ranges[0]), rrs_etag) is no then
                give back nothing
            end
        end
        set rrs_total to MiniServeText.byte_length(rrs_body)
        set rrs_parsed to parse_ranges(rrs_header, rrs_total)
        if rrs_parsed.ok is no then
            give back nothing
        end
        if length(rrs_parsed.ranges) > MSH_MAX_RANGES then
            give back nothing
        end
        if rrs_parsed.unsatisfiable is yes then
            set rrs_headers to header_add([], "Content-Range", "bytes */" + to_text(rrs_total))
            set rrs_headers to header_add(rrs_headers, "Accept-Ranges", "bytes")
            set rrs_headers to header_add(rrs_headers, "ETag", rrs_etag)
            set rrs_headers to header_add(rrs_headers, "Content-Type", MSH_TEXT_TYPE)
            give back make_response(416, rrs_headers, "Range Not Satisfiable\n")
        end
        set rrs_ranges to coalesce_ranges(rrs_parsed.ranges)
        if length(rrs_ranges) is 0 then
            give back nothing
        end
        if length(rrs_ranges) > MSH_MAX_RANGES then
            give back nothing
        end
        if range_total_bytes(rrs_ranges) > MSH_MAX_RANGE_BYTES then
            give back nothing
        end
        if length(rrs_ranges) is 1 then
            set rrs_range to rrs_ranges[0]
            set rrs_headers to header_add([], "Content-Type", rrs_type)
            set rrs_headers to header_add(rrs_headers, "Content-Range", content_range_header(rrs_range.start, rrs_range.finish, rrs_total))
            set rrs_headers to header_add(rrs_headers, "Accept-Ranges", "bytes")
            set rrs_headers to header_add(rrs_headers, "ETag", rrs_etag)
            set rrs_headers to header_add(rrs_headers, "Cache-Control", "no-cache")
            if rrs_head is yes then
                set rrs_head_slice to byte_slice_text_checked(rrs_body, rrs_range.start, rrs_range.finish)
                if rrs_head_slice.ok is no then
                    give back nothing
                end
                set rrs_from to floor(rrs_range.start)
                set rrs_to to floor(rrs_range.finish)
                if rrs_from < 0 then
                    set rrs_from to 0
                end
                if rrs_to >= rrs_total then
                    set rrs_to to rrs_total - 1
                end
                set rrs_length to 0
                if rrs_to >= rrs_from then
                    set rrs_length to rrs_to - rrs_from + 1
                end
                set rrs_headers to header_add(rrs_headers, "Content-Length", to_text(rrs_length))
                set rrs_head_response to make_response(206, rrs_headers, "")
                set rrs_head_response.head_length to rrs_length
                give back rrs_head_response
            end
            set rrs_slice to byte_slice_text_checked(rrs_body, rrs_range.start, rrs_range.finish)
            if rrs_slice.ok is no then
                give back nothing
            end
            give back make_response(206, rrs_headers, rrs_slice.text)
        end
        set rrs_multipart_head to no
        if rrs_head is yes then
            set rrs_multipart_head to yes
        end
        give back multipart_range_response(rrs_body, rrs_type, rrs_ranges, rrs_etag, rrs_multipart_head)
    end

    to request_keep_alive(rka_request)
        import MiniServeText
        set rka_version to "HTTP/1.1"
        set rka_tokens to []
        if is_record(rka_request) then
            if is_text(rka_request.version) then
                set rka_version to rka_request.version
            end
            set rka_tokens to header_tokens(rka_request.headers, "connection")
        end
        if contains(rka_tokens, "close") then
            give back no
        end
        if rka_version is "HTTP/1.0" then
            give back contains(rka_tokens, "keep-alive")
        end
        give back yes
    end

    export all
end
