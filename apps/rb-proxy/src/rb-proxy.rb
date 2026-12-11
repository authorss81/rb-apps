// rb-proxy: a pure-Redblue HTTP reverse proxy with round-robin upstream
// selection, round-robin health checks, and a WebSocket upgrade tunnel.
//
// Redblue exposes an HTTP client but no TCP listener.  This module therefore
// models the proxy as ordinary text in and text out: an HTTP request is parsed,
// routed to a healthy upstream, and a WebSocket upgrade is validated and then
// tunnelled frame by frame.  Every decision and every frame transition is a
// pure value, so tests can drive the proxy without a network or a timer.
//
// Redblue stores every function's `set` names in one shared namespace, so each
// function uses a distinct variable prefix.

module RbProxy
    constant SERVER_NAME to "rb-proxy"
    constant SERVER_VERSION to "0.2.0"
    constant CRLF to "\r\n"
    constant DEFAULT_HEALTH_PATH to "/health"
    constant DEFAULT_MAX_FRAME to 16777216
    constant DEFAULT_MAX_INPUT to 16777216
    constant WS_GUID to "258EAFA5-E914-47DA-95CA-C5AB0DC85B11"
    constant SNAPSHOT_FORMAT to "rb-proxy-snapshot"
    constant SNAPSHOT_VERSION to 1
    constant JOURNAL_FORMAT to "rb-proxy-journal"
    constant JOURNAL_VERSION to 1
    constant BACKUP_SUFFIX to ".bak"
    constant TEMP_SUFFIX to ".tmp"
    constant DEFAULT_MAX_INFLIGHT to 8
    constant DEFAULT_QUEUE_LIMIT to 64
    constant TOKEN_CHARS to "!#$%&'*+-.^_`|~0123456789abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ"

    // ---- small text helpers -------------------------------------------------

    to slice_safe(pxs_value, pxs_start, pxs_count)
        if not is_text(pxs_value) then
            give back ""
        end
        set pxs_start_ok to pxs_start
        if pxs_start_ok < 0 then
            set pxs_start_ok to 0
        end
        if pxs_start_ok > length(pxs_value) then
            set pxs_start_ok to length(pxs_value)
        end
        set pxs_count_ok to pxs_count
        if pxs_count_ok < 0 then
            set pxs_count_ok to 0
        end
        set pxs_stop to pxs_start_ok + pxs_count_ok
        if pxs_stop > length(pxs_value) then
            set pxs_stop to length(pxs_value)
        end
        if pxs_stop < pxs_start_ok then
            set pxs_stop to pxs_start_ok
        end
        give back text.slice(pxs_value, pxs_start_ok, pxs_stop - pxs_start_ok)
    end

    to char_at(pxc_value, pxc_index)
        if not is_text(pxc_value) then
            give back ""
        end
        if pxc_index < 0 or pxc_index >= length(pxc_value) then
            give back ""
        end
        give back text.slice(pxc_value, pxc_index, 1)
    end

    to byte_length(pxb_value)
        if not is_text(pxb_value) then
            give back 0
        end
        give back length(bytes_from_text(pxb_value))
    end

    to take_bytes(pxt_value, pxt_count)
        if not is_text(pxt_value) then
            give back ""
        end
        set pxt_bytes to bytes_from_text(pxt_value)
        set pxt_size to pxt_count
        if pxt_size < 0 then
            set pxt_size to 0
        end
        if pxt_size > length(pxt_bytes) then
            set pxt_size to length(pxt_bytes)
        end
        give back bytes_text(take(pxt_bytes, pxt_size))
    end

    to strip_cr(pxsr_line)
        if not is_text(pxsr_line) then
            give back ""
        end
        if ends_with(pxsr_line, "\r") then
            give back slice_safe(pxsr_line, 0, length(pxsr_line) - 1)
        end
        give back pxsr_line
    end

    to hex_value(pxhv_char)
        if length(pxhv_char) is not 1 then
            give back nothing
        end
        give back text.index_of("0123456789abcdef", lowercase(pxhv_char))
    end

    to hex_to_number(pxhn_text)
        if not is_text(pxhn_text) then
            give back nothing
        end
        set pxhn_clean to trim(pxhn_text)
        if pxhn_clean is "" then
            give back nothing
        end
        set pxhn_value to 0
        set pxhn_i to 0
        while pxhn_i < length(pxhn_clean)
            set pxhn_digit to hex_value(char_at(pxhn_clean, pxhn_i))
            if pxhn_digit is nothing then
                give back nothing
            end
            set pxhn_value to pxhn_value * 16 + pxhn_digit
            set pxhn_i to pxhn_i + 1
        end
        give back pxhn_value
    end

    to list_concat(pxlc_a, pxlc_b)
        set pxlc_out to []
        if is_list(pxlc_a) then
            for each pxlc_item in pxlc_a
                set pxlc_out to push(pxlc_out, pxlc_item)
            end
        end
        if is_list(pxlc_b) then
            for each pxlc_item in pxlc_b
                set pxlc_out to push(pxlc_out, pxlc_item)
            end
        end
        give back pxlc_out
    end

    to number_in_list(pxnl_value, pxnl_values)
        if not is_list(pxnl_values) then
            give back no
        end
        for each pxnl_entry in pxnl_values
            if pxnl_entry is pxnl_value then
                give back yes
            end
        end
        give back no
    end

    to record_number(pxrn_record, pxrn_name, pxrn_fallback)
        if not is_record(pxrn_record) then
            give back pxrn_fallback
        end
        for each pxrn_key in keys(pxrn_record)
            if pxrn_key is pxrn_name then
                set pxrn_value to collections.field(pxrn_record, pxrn_key)
                if is_number(pxrn_value) then
                    give back pxrn_value
                end
                give back pxrn_fallback
            end
        end
        give back pxrn_fallback
    end

    to record_text(pxrt_record, pxrt_name, pxrt_fallback)
        if not is_record(pxrt_record) then
            give back pxrt_fallback
        end
        for each pxrt_key in keys(pxrt_record)
            if pxrt_key is pxrt_name then
                set pxrt_value to collections.field(pxrt_record, pxrt_key)
                if is_text(pxrt_value) then
                    give back pxrt_value
                end
                give back pxrt_fallback
            end
        end
        give back pxrt_fallback
    end

    to record_bool(pxrb_record, pxrb_name, pxrb_fallback)
        if not is_record(pxrb_record) then
            give back pxrb_fallback
        end
        for each pxrb_key in keys(pxrb_record)
            if pxrb_key is pxrb_name then
                set pxrb_value to collections.field(pxrb_record, pxrb_key)
                if pxrb_value is yes or pxrb_value is no then
                    give back pxrb_value
                end
                give back pxrb_fallback
            end
        end
        give back pxrb_fallback
    end

    to record_list(pxrl_record, pxrl_name)
        if not is_record(pxrl_record) then
            give back []
        end
        for each pxrl_key in keys(pxrl_record)
            if pxrl_key is pxrl_name then
                set pxrl_value to collections.field(pxrl_record, pxrl_key)
                if is_list(pxrl_value) then
                    give back pxrl_value
                end
                give back []
            end
        end
        give back []
    end

    to parse_int(pxpi_text)
        if not is_text(pxpi_text) then
            give back nothing
        end
        set pxpi_clean to trim(pxpi_text)
        if pxpi_clean is "" then
            give back nothing
        end
        set pxpi_value to nothing
        try
            set pxpi_value to to_number(pxpi_clean)
        catch error
            give back nothing
        end
        if pxpi_value is nothing then
            give back nothing
        end
        if floor(pxpi_value) is not pxpi_value then
            give back nothing
        end
        give back pxpi_value
    end

    to parse_decimal(pxpd_text)
        if not is_text(pxpd_text) then
            give back nothing
        end
        set pxpd_clean to trim(pxpd_text)
        if pxpd_clean is "" then
            give back nothing
        end
        set pxpd_i to 0
        while pxpd_i < length(pxpd_clean)
            if text.index_of("0123456789", char_at(pxpd_clean, pxpd_i)) is nothing then
                give back nothing
            end
            set pxpd_i to pxpd_i + 1
        end
        give back parse_int(pxpd_clean)
    end

    to is_token_text(pxto_value)
        if not is_text(pxto_value) then
            give back no
        end
        if pxto_value is "" then
            give back no
        end
        set pxto_i to 0
        while pxto_i < length(pxto_value)
            if text.index_of(TOKEN_CHARS, char_at(pxto_value, pxto_i)) is nothing then
                give back no
            end
            set pxto_i to pxto_i + 1
        end
        give back yes
    end

    to find_header_end(pxfh_text)
        set pxfh_crlf to text.index_of(pxfh_text, "\r\n\r\n")
        set pxfh_lf to text.index_of(pxfh_text, "\n\n")
        set pxfh_pos to nothing
        set pxfh_width to 0
        if pxfh_crlf is not nothing then
            set pxfh_pos to pxfh_crlf
            set pxfh_width to 4
        end
        if pxfh_lf is not nothing then
            if pxfh_pos is nothing then
                set pxfh_pos to pxfh_lf
                set pxfh_width to 2
            else if pxfh_lf < pxfh_pos then
                set pxfh_pos to pxfh_lf
                set pxfh_width to 2
            end
        end
        if pxfh_pos is nothing then
            give back {found: no, index: 0, width: 0}
        end
        give back {found: yes, index: pxfh_pos, width: pxfh_width}
    end

    to split_lines(pxsl_text)
        set pxsl_value to text.replace(pxsl_text, "\r\n", "\n")
        set pxsl_value to text.replace(pxsl_value, "\r", "\n")
        give back text.split(pxsl_value, "\n")
    end

    to split_ws(pxsw_text)
        set pxsw_result to []
        set pxsw_current to ""
        set pxsw_i to 0
        while pxsw_i < length(pxsw_text)
            set pxsw_ch to char_at(pxsw_text, pxsw_i)
            if pxsw_ch is " " or pxsw_ch is "\t" then
                if pxsw_current is not "" then
                    set pxsw_result to push(pxsw_result, pxsw_current)
                    set pxsw_current to ""
                end
            else
                set pxsw_current to pxsw_current + pxsw_ch
            end
            set pxsw_i to pxsw_i + 1
        end
        if pxsw_current is not "" then
            set pxsw_result to push(pxsw_result, pxsw_current)
        end
        give back pxsw_result
    end

    // ---- header helpers -----------------------------------------------------

    to header_get(pxhg_headers, pxhg_name)
        if not is_list(pxhg_headers) then
            give back nothing
        end
        set pxhg_want to lowercase(pxhg_name)
        for each pxhg_header in pxhg_headers
            if lowercase(pxhg_header.name) is pxhg_want then
                give back pxhg_header.value
            end
        end
        give back nothing
    end

    to header_add(pxha_headers, pxha_name, pxha_value)
        set pxha_result to pxha_headers
        if not is_list(pxha_result) then
            set pxha_result to []
        end
        give back push(pxha_result, {name: pxha_name, value: pxha_value})
    end

    to header_set(pxhs_headers, pxhs_name, pxhs_value)
        set pxhs_result to []
        set pxhs_want to lowercase(pxhs_name)
        set pxhs_done to no
        if is_list(pxhs_headers) then
            for each pxhs_header in pxhs_headers
                if lowercase(pxhs_header.name) is pxhs_want then
                    if pxhs_done is no then
                        set pxhs_result to push(pxhs_result, {name: pxhs_name, value: pxhs_value})
                        set pxhs_done to yes
                    end
                else
                    set pxhs_result to push(pxhs_result, pxhs_header)
                end
            end
        end
        if pxhs_done is no then
            set pxhs_result to push(pxhs_result, {name: pxhs_name, value: pxhs_value})
        end
        give back pxhs_result
    end

    to header_remove(pxhr_headers, pxhr_name)
        set pxhr_result to []
        if not is_list(pxhr_headers) then
            give back pxhr_result
        end
        set pxhr_want to lowercase(pxhr_name)
        for each pxhr_header in pxhr_headers
            if lowercase(pxhr_header.name) is not pxhr_want then
                set pxhr_result to push(pxhr_result, pxhr_header)
            end
        end
        give back pxhr_result
    end

    to header_has_token(pxht_headers, pxht_name, pxht_token)
        set pxht_value to header_get(pxht_headers, pxht_name)
        if pxht_value is nothing then
            give back no
        end
        set pxht_want to lowercase(trim(pxht_token))
        for each pxht_part in text.split(pxht_value, ",")
            if lowercase(trim(pxht_part)) is pxht_want then
                give back yes
            end
        end
        give back no
    end

    to header_values(hvl_headers, hvl_name)
        set hvl_result to []
        if not is_list(hvl_headers) then
            give back hvl_result
        end
        set hvl_want to lowercase(hvl_name)
        for each hvl_header in hvl_headers
            if lowercase(hvl_header.name) is hvl_want then
                set hvl_result to push(hvl_result, hvl_header.value)
            end
        end
        give back hvl_result
    end

    to header_tokens(htk_headers, htk_name)
        set htk_result to []
        for each htk_value in header_values(htk_headers, htk_name)
            if is_text(htk_value) then
                for each htk_part in text.split(htk_value, ",")
                    set htk_token to lowercase(trim(htk_part))
                    if htk_token is not "" then
                        set htk_result to push(htk_result, htk_token)
                    end
                end
            end
        end
        give back htk_result
    end

    to named_by_connection(hcn_tokens, hcn_name)
        set hcn_want to lowercase(trim(hcn_name))
        if hcn_want is "connection" or hcn_want is "upgrade" then
            give back no
        end
        for each hcn_token in hcn_tokens
            if hcn_token is hcn_want then
                give back yes
            end
        end
        give back no
    end

    // ---- request target and query helpers -----------------------------------

    to parse_target(pxtg_target)
        set pxtg_value to pxtg_target
        if not is_text(pxtg_value) then
            set pxtg_value to "/"
        end
        set pxtg_lower to lowercase(pxtg_value)
        if starts_with(pxtg_lower, "http://") then
            set pxtg_rest to slice_safe(pxtg_value, 7, length(pxtg_value) - 7)
            set pxtg_slash to text.index_of(pxtg_rest, "/")
            set pxtg_absolute_question to text.index_of(pxtg_rest, "?")
            if pxtg_slash is nothing then
                if pxtg_absolute_question is nothing then
                    set pxtg_value to "/"
                else
                    set pxtg_value to "/" + slice_safe(pxtg_rest, pxtg_absolute_question, length(pxtg_rest) - pxtg_absolute_question)
                end
            else if pxtg_absolute_question is not nothing and pxtg_absolute_question < pxtg_slash then
                set pxtg_value to "/" + slice_safe(pxtg_rest, pxtg_absolute_question, length(pxtg_rest) - pxtg_absolute_question)
            else
                set pxtg_value to slice_safe(pxtg_rest, pxtg_slash, length(pxtg_rest) - pxtg_slash)
            end
        else if starts_with(pxtg_lower, "https://") then
            set pxtg_rest to slice_safe(pxtg_value, 8, length(pxtg_value) - 8)
            set pxtg_slash to text.index_of(pxtg_rest, "/")
            set pxtg_absolute_question to text.index_of(pxtg_rest, "?")
            if pxtg_slash is nothing then
                if pxtg_absolute_question is nothing then
                    set pxtg_value to "/"
                else
                    set pxtg_value to "/" + slice_safe(pxtg_rest, pxtg_absolute_question, length(pxtg_rest) - pxtg_absolute_question)
                end
            else if pxtg_absolute_question is not nothing and pxtg_absolute_question < pxtg_slash then
                set pxtg_value to "/" + slice_safe(pxtg_rest, pxtg_absolute_question, length(pxtg_rest) - pxtg_absolute_question)
            else
                set pxtg_value to slice_safe(pxtg_rest, pxtg_slash, length(pxtg_rest) - pxtg_slash)
            end
        end
        set pxtg_question to text.index_of(pxtg_value, "?")
        set pxtg_raw_path to pxtg_value
        set pxtg_query to ""
        if pxtg_question is not nothing then
            set pxtg_raw_path to slice_safe(pxtg_value, 0, pxtg_question)
            set pxtg_query to slice_safe(pxtg_value, pxtg_question + 1, length(pxtg_value) - pxtg_question - 1)
        end
        if pxtg_raw_path is "" then
            set pxtg_raw_path to "/"
        end
        if not starts_with(pxtg_raw_path, "/") then
            set pxtg_raw_path to "/" + pxtg_raw_path
        end
        give back {path: pxtg_raw_path, query: pxtg_query, target: pxtg_value}
    end

    to parse_query(pxpq_query)
        set pxpq_result to []
        if not is_text(pxpq_query) then
            give back pxpq_result
        end
        if pxpq_query is "" then
            give back pxpq_result
        end
        set pxpq_parts to text.split(pxpq_query, "&")
        for each pxpq_part in pxpq_parts
            if pxpq_part is not "" then
                set pxpq_equal to text.index_of(pxpq_part, "=")
                set pxpq_name to pxpq_part
                set pxpq_value to ""
                if pxpq_equal is not nothing then
                    set pxpq_name to slice_safe(pxpq_part, 0, pxpq_equal)
                    set pxpq_value to slice_safe(pxpq_part, pxpq_equal + 1, length(pxpq_part) - pxpq_equal - 1)
                end
                set pxpq_result to push(pxpq_result, {name: pxpq_name, value: pxpq_value})
            end
        end
        give back pxpq_result
    end

    to query_value(pxqv_pairs, pxqv_name)
        if not is_list(pxqv_pairs) then
            give back nothing
        end
        for each pxqv_pair in pxqv_pairs
            if pxqv_pair.name is pxqv_name then
                give back pxqv_pair.value
            end
        end
        give back nothing
    end

    // ---- HTTP/1.1 request parsing ------------------------------------------

    to parse_request_line(pxrl_line)
        set pxrl_tokens to split_ws(pxrl_line)
        if length(pxrl_tokens) is not 3 then
            give back {ok: no, message: "malformed request line"}
        end
        set pxrl_method to uppercase(pxrl_tokens[0])
        if not is_token_text(pxrl_method) then
            give back {ok: no, message: "invalid method"}
        end
        set pxrl_version to pxrl_tokens[2]
        if pxrl_version is not "HTTP/1.0" and pxrl_version is not "HTTP/1.1" then
            give back {ok: no, message: "unsupported HTTP version"}
        end
        give back {ok: yes, method: pxrl_method, target: pxrl_tokens[1], version: pxrl_version}
    end

    to parse_header_line(pxhl_line)
        if not is_text(pxhl_line) then
            give back {ok: no, message: "malformed header"}
        end
        if starts_with(pxhl_line, " ") or starts_with(pxhl_line, "\t") then
            give back {ok: no, message: "obsolete line folding is not supported"}
        end
        set pxhl_colon to text.index_of(pxhl_line, ":")
        if pxhl_colon is nothing then
            give back {ok: no, message: "malformed header"}
        end
        set pxhl_name to slice_safe(pxhl_line, 0, pxhl_colon)
        set pxhl_value to trim(slice_safe(pxhl_line, pxhl_colon + 1, length(pxhl_line) - pxhl_colon - 1))
        if pxhl_name is "" then
            give back {ok: no, message: "empty header name"}
        end
        if not is_token_text(pxhl_name) then
            give back {ok: no, message: "invalid header name"}
        end
        give back {ok: yes, header: {name: pxhl_name, value: pxhl_value}}
    end

    to decode_chunked(pxdc_text)
        set pxdc_pos to 0
        set pxdc_body to ""
        while yes
            set pxdc_remain to slice_safe(pxdc_text, pxdc_pos, length(pxdc_text) - pxdc_pos)
            set pxdc_newline to text.index_of(pxdc_remain, "\n")
            if pxdc_newline is nothing then
                give back {ok: no, need_more: yes, body: pxdc_body, consumed: pxdc_pos, message: "incomplete chunk size"}
            end
            set pxdc_line_end to pxdc_pos + pxdc_newline
            set pxdc_line to strip_cr(slice_safe(pxdc_text, pxdc_pos, pxdc_line_end - pxdc_pos))
            set pxdc_semi to text.index_of(pxdc_line, ";")
            if pxdc_semi is not nothing then
                set pxdc_line to slice_safe(pxdc_line, 0, pxdc_semi)
            end
            set pxdc_size to hex_to_number(trim(pxdc_line))
            if pxdc_size is nothing then
                give back {ok: no, need_more: no, body: pxdc_body, consumed: pxdc_pos, message: "invalid chunk size"}
            end
            set pxdc_data_start to pxdc_line_end + 1
            if pxdc_size is 0 then
                set pxdc_trailer_pos to pxdc_data_start
                while yes
                    set pxdc_trailer_remain to slice_safe(pxdc_text, pxdc_trailer_pos, length(pxdc_text) - pxdc_trailer_pos)
                    set pxdc_trailer_newline to text.index_of(pxdc_trailer_remain, "\n")
                    if pxdc_trailer_newline is nothing then
                        give back {ok: no, need_more: yes, body: pxdc_body, consumed: pxdc_trailer_pos, message: "incomplete trailer"}
                    end
                    set pxdc_trailer_end to pxdc_trailer_pos + pxdc_trailer_newline
                    set pxdc_trailer_line to strip_cr(slice_safe(pxdc_text, pxdc_trailer_pos, pxdc_trailer_end - pxdc_trailer_pos))
                    set pxdc_trailer_pos to pxdc_trailer_end + 1
                    if trim(pxdc_trailer_line) is "" then
                        break
                    end
                end
                give back {ok: yes, need_more: no, body: pxdc_body, consumed: pxdc_trailer_pos}
            end
            set pxdc_rest to slice_safe(pxdc_text, pxdc_data_start, length(pxdc_text) - pxdc_data_start)
            if byte_length(pxdc_rest) < pxdc_size then
                give back {ok: no, need_more: yes, body: pxdc_body, consumed: pxdc_data_start, message: "incomplete chunk"}
            end
            set pxdc_chunk to take_bytes(pxdc_rest, pxdc_size)
            set pxdc_body to pxdc_body + pxdc_chunk
            set pxdc_pos to pxdc_data_start + length(pxdc_chunk)
            if pxdc_pos >= length(pxdc_text) then
                give back {ok: no, need_more: yes, body: pxdc_body, consumed: pxdc_pos, message: "incomplete chunk terminator"}
            end
            if slice_safe(pxdc_text, pxdc_pos, 2) is "\r\n" then
                set pxdc_pos to pxdc_pos + 2
            else if char_at(pxdc_text, pxdc_pos) is "\n" then
                set pxdc_pos to pxdc_pos + 1
            else if char_at(pxdc_text, pxdc_pos) is "\r" and pxdc_pos + 1 >= length(pxdc_text) then
                give back {ok: no, need_more: yes, body: pxdc_body, consumed: pxdc_pos, message: "incomplete chunk terminator"}
            else
                give back {ok: no, need_more: no, body: pxdc_body, consumed: pxdc_pos, message: "invalid chunk terminator"}
            end
        end
    end

    to parse_http_request(pxrq_raw)
        if not is_text(pxrq_raw) then
            give back {ok: no, need_more: no, consumed: 0, request: nothing, message: "request is not text"}
        end
        set pxrq_head to find_header_end(pxrq_raw)
        if pxrq_head.found is no then
            give back {ok: no, need_more: yes, consumed: 0, request: nothing, message: "incomplete headers"}
        end
        set pxrq_header_text to slice_safe(pxrq_raw, 0, pxrq_head.index)
        set pxrq_lines to split_lines(pxrq_header_text)
        set pxrq_first to 0
        while pxrq_first < length(pxrq_lines)
            if trim(pxrq_lines[pxrq_first]) is not "" then
                break
            end
            set pxrq_first to pxrq_first + 1
        end
        if pxrq_first >= length(pxrq_lines) then
            give back {ok: no, need_more: no, consumed: 0, request: nothing, message: "missing request line"}
        end
        set pxrq_line_result to parse_request_line(pxrq_lines[pxrq_first])
        if pxrq_line_result.ok is no then
            give back {ok: no, need_more: no, consumed: 0, request: nothing, message: pxrq_line_result.message}
        end
        set pxrq_headers to []
        set pxrq_i to pxrq_first + 1
        while pxrq_i < length(pxrq_lines)
            set pxrq_line to pxrq_lines[pxrq_i]
            if trim(pxrq_line) is not "" then
                set pxrq_header_result to parse_header_line(pxrq_line)
                if pxrq_header_result.ok is no then
                    give back {ok: no, need_more: no, consumed: 0, request: nothing, message: pxrq_header_result.message}
                end
                set pxrq_headers to push(pxrq_headers, pxrq_header_result.header)
            end
            set pxrq_i to pxrq_i + 1
        end
        set pxrq_body_start to pxrq_head.index + pxrq_head.width
        set pxrq_body to ""
        set pxrq_consumed to pxrq_body_start
        set pxrq_transfer_values to header_values(pxrq_headers, "transfer-encoding")
        set pxrq_transfer to nothing
        if length(pxrq_transfer_values) > 0 then
            set pxrq_transfer to pxrq_transfer_values[0]
        end
        set pxrq_transfer_tokens to []
        set pxrq_transfer_bad to no
        for each pxrq_transfer_value in pxrq_transfer_values
            if not is_text(pxrq_transfer_value) then
                set pxrq_transfer_bad to yes
            else
                for each pxrq_transfer_part in text.split(pxrq_transfer_value, ",")
                    set pxrq_transfer_token to lowercase(trim(pxrq_transfer_part))
                    if pxrq_transfer_token is not "chunked" then
                        set pxrq_transfer_bad to yes
                    end
                    set pxrq_transfer_tokens to push(pxrq_transfer_tokens, pxrq_transfer_token)
                end
            end
        end
        if pxrq_transfer_bad is yes then
            give back {ok: no, need_more: no, consumed: 0, request: nothing, message: "unsupported transfer-encoding"}
        end
        if length(pxrq_transfer_tokens) > 1 then
            give back {ok: no, need_more: no, consumed: 0, request: nothing, message: "invalid transfer-encoding: repeated coding"}
        end
        set pxrq_chunked to no
        if length(pxrq_transfer_tokens) is 1 then
            set pxrq_chunked to yes
        end
        set pxrq_content_lengths to header_values(pxrq_headers, "content-length")
        set pxrq_length to 0
        set pxrq_has_length to no
        set pxrq_length_values to []
        for each pxrq_length_header in pxrq_content_lengths
            for each pxrq_length_part in text.split(pxrq_length_header, ",")
                set pxrq_length_number to parse_decimal(pxrq_length_part)
                if pxrq_length_number is nothing then
                    give back {ok: no, need_more: no, consumed: 0, request: nothing, message: "invalid content-length"}
                end
                if pxrq_length_number < 0 then
                    give back {ok: no, need_more: no, consumed: 0, request: nothing, message: "invalid content-length"}
                end
                if pxrq_has_length is no then
                    set pxrq_length to pxrq_length_number
                    set pxrq_has_length to yes
                end
                set pxrq_length_values to push(pxrq_length_values, pxrq_length_number)
            end
        end
        if pxrq_has_length is yes then
            for each pxrq_length_value in pxrq_length_values
                if pxrq_length_value is not pxrq_length then
                    give back {ok: no, need_more: no, consumed: 0, request: nothing, message: "conflicting content-length"}
                end
            end
        end
        if pxrq_transfer is not nothing and pxrq_has_length is yes then
            give back {ok: no, need_more: no, consumed: 0, request: nothing, message: "conflicting content-length and transfer-encoding"}
        end
        if pxrq_chunked is yes then
            set pxrq_decoded to decode_chunked(slice_safe(pxrq_raw, pxrq_body_start, length(pxrq_raw) - pxrq_body_start))
            if pxrq_decoded.ok is no then
                give back {ok: no, need_more: pxrq_decoded.need_more, consumed: 0, request: nothing, message: pxrq_decoded.message}
            end
            set pxrq_body to pxrq_decoded.body
            set pxrq_consumed to pxrq_body_start + pxrq_decoded.consumed
        else
            set pxrq_remainder to slice_safe(pxrq_raw, pxrq_body_start, length(pxrq_raw) - pxrq_body_start)
            if byte_length(pxrq_remainder) < pxrq_length then
                give back {ok: no, need_more: yes, consumed: 0, request: nothing, message: "incomplete body"}
            end
            set pxrq_body to take_bytes(pxrq_remainder, pxrq_length)
            set pxrq_consumed to pxrq_body_start + length(pxrq_body)
        end
        set pxrq_target to parse_target(pxrq_line_result.target)
        set pxrq_query_params to parse_query(pxrq_target.query)
        set pxrq_request to {
            method: pxrq_line_result.method,
            target: pxrq_target.target,
            path: pxrq_target.path,
            query: pxrq_target.query,
            query_params: pxrq_query_params,
            version: pxrq_line_result.version,
            headers: pxrq_headers,
            body: pxrq_body,
            params: [],
            client: nothing
        }
        give back {ok: yes, need_more: no, consumed: pxrq_consumed, request: pxrq_request, message: ""}
    end

    // ---- HTTP/1.1 response serialization -----------------------------------

    to reason_phrase(pxrp_status)
        if pxrp_status is 100 then
            give back "Continue"
        else if pxrp_status is 101 then
            give back "Switching Protocols"
        else if pxrp_status is 102 then
            give back "Processing"
        else if pxrp_status is 103 then
            give back "Early Hints"
        else if pxrp_status is 200 then
            give back "OK"
        else if pxrp_status is 201 then
            give back "Created"
        else if pxrp_status is 202 then
            give back "Accepted"
        else if pxrp_status is 203 then
            give back "Non-Authoritative Information"
        else if pxrp_status is 204 then
            give back "No Content"
        else if pxrp_status is 205 then
            give back "Reset Content"
        else if pxrp_status is 206 then
            give back "Partial Content"
        else if pxrp_status is 207 then
            give back "Multi-Status"
        else if pxrp_status is 208 then
            give back "Already Reported"
        else if pxrp_status is 226 then
            give back "IM Used"
        else if pxrp_status is 300 then
            give back "Multiple Choices"
        else if pxrp_status is 301 then
            give back "Moved Permanently"
        else if pxrp_status is 302 then
            give back "Found"
        else if pxrp_status is 303 then
            give back "See Other"
        else if pxrp_status is 304 then
            give back "Not Modified"
        else if pxrp_status is 305 then
            give back "Use Proxy"
        else if pxrp_status is 307 then
            give back "Temporary Redirect"
        else if pxrp_status is 308 then
            give back "Permanent Redirect"
        else if pxrp_status is 400 then
            give back "Bad Request"
        else if pxrp_status is 401 then
            give back "Unauthorized"
        else if pxrp_status is 402 then
            give back "Payment Required"
        else if pxrp_status is 403 then
            give back "Forbidden"
        else if pxrp_status is 404 then
            give back "Not Found"
        else if pxrp_status is 405 then
            give back "Method Not Allowed"
        else if pxrp_status is 406 then
            give back "Not Acceptable"
        else if pxrp_status is 407 then
            give back "Proxy Authentication Required"
        else if pxrp_status is 408 then
            give back "Request Timeout"
        else if pxrp_status is 409 then
            give back "Conflict"
        else if pxrp_status is 410 then
            give back "Gone"
        else if pxrp_status is 411 then
            give back "Length Required"
        else if pxrp_status is 412 then
            give back "Precondition Failed"
        else if pxrp_status is 413 then
            give back "Payload Too Large"
        else if pxrp_status is 414 then
            give back "URI Too Long"
        else if pxrp_status is 415 then
            give back "Unsupported Media Type"
        else if pxrp_status is 416 then
            give back "Range Not Satisfiable"
        else if pxrp_status is 417 then
            give back "Expectation Failed"
        else if pxrp_status is 418 then
            give back "I'm a teapot"
        else if pxrp_status is 421 then
            give back "Misdirected Request"
        else if pxrp_status is 422 then
            give back "Unprocessable Entity"
        else if pxrp_status is 423 then
            give back "Locked"
        else if pxrp_status is 424 then
            give back "Failed Dependency"
        else if pxrp_status is 425 then
            give back "Too Early"
        else if pxrp_status is 426 then
            give back "Upgrade Required"
        else if pxrp_status is 428 then
            give back "Precondition Required"
        else if pxrp_status is 429 then
            give back "Too Many Requests"
        else if pxrp_status is 431 then
            give back "Request Header Fields Too Large"
        else if pxrp_status is 451 then
            give back "Unavailable For Legal Reasons"
        else if pxrp_status is 500 then
            give back "Internal Server Error"
        else if pxrp_status is 501 then
            give back "Not Implemented"
        else if pxrp_status is 502 then
            give back "Bad Gateway"
        else if pxrp_status is 503 then
            give back "Service Unavailable"
        else if pxrp_status is 504 then
            give back "Gateway Timeout"
        else if pxrp_status is 505 then
            give back "HTTP Version Not Supported"
        else if pxrp_status is 506 then
            give back "Variant Also Negotiates"
        else if pxrp_status is 507 then
            give back "Insufficient Storage"
        else if pxrp_status is 508 then
            give back "Loop Detected"
        else if pxrp_status is 510 then
            give back "Not Extended"
        else if pxrp_status is 511 then
            give back "Network Authentication Required"
        end
        give back "Unknown"
    end

    to make_response(pxmr_status, pxmr_headers, pxmr_body)
        set pxmr_text to pxmr_body
        if not is_text(pxmr_text) then
            if pxmr_text is nothing then
                set pxmr_text to ""
            else
                set pxmr_text to to_text(pxmr_text)
            end
        end
        set pxmr_header_list to pxmr_headers
        if not is_list(pxmr_header_list) then
            set pxmr_header_list to []
        end
        give back {status: pxmr_status, reason: reason_phrase(pxmr_status), headers: pxmr_header_list, body: pxmr_text}
    end

    to text_response(pxtr_status, pxtr_body, pxtr_type)
        set pxtr_content_type to pxtr_type
        if not is_text(pxtr_content_type) or pxtr_content_type is "" then
            set pxtr_content_type to "text/plain; charset=utf-8"
        end
        set pxtr_headers to header_add([], "Content-Type", pxtr_content_type)
        give back make_response(pxtr_status, pxtr_headers, pxtr_body)
    end

    to json_response(pxjr_status, pxjr_value, pxjr_headers)
        set pxjr_body to json.stringify(pxjr_value)
        set pxjr_result to header_set(pxjr_headers, "Content-Type", "application/json; charset=utf-8")
        give back make_response(pxjr_status, pxjr_result, pxjr_body)
    end

    to serialize_response(pxse_response, pxse_method)
        set pxse_status to 200
        if is_record(pxse_response) then
            if is_number(pxse_response.status) then
                set pxse_status to pxse_response.status
            end
        end
        set pxse_reason to reason_phrase(pxse_status)
        if is_record(pxse_response) then
            if is_text(pxse_response.reason) then
                if trim(pxse_response.reason) is not "" then
                    set pxse_reason to pxse_response.reason
                end
            end
        end
        set pxse_headers to []
        set pxse_body to ""
        if is_record(pxse_response) then
            if is_list(pxse_response.headers) then
                set pxse_headers to pxse_response.headers
            end
            if is_text(pxse_response.body) then
                set pxse_body to pxse_response.body
            end
        end
        set pxse_no_body to no
        if pxse_method is "HEAD" then
            set pxse_no_body to yes
        end
        if pxse_status is 204 or pxse_status is 304 then
            set pxse_no_body to yes
        end
        if pxse_status is 205 then
            set pxse_no_body to yes
        end
        if pxse_status >= 100 and pxse_status < 200 then
            set pxse_no_body to yes
        end
        set pxse_omit_length to no
        if pxse_status is 204 then
            set pxse_omit_length to yes
        end
        if pxse_status >= 100 and pxse_status < 200 then
            set pxse_omit_length to yes
        end
        if pxse_omit_length is yes then
            set pxse_headers to header_remove(pxse_headers, "Content-Length")
        else
            set pxse_length to byte_length(pxse_body)
            if pxse_status is 205 then
                set pxse_length to 0
            end
            set pxse_headers to header_set(pxse_headers, "Content-Length", to_text(pxse_length))
        end
        if header_get(pxse_headers, "Server") is nothing then
            set pxse_headers to header_set(pxse_headers, "Server", SERVER_NAME + "/" + SERVER_VERSION)
        end
        set pxse_output to "HTTP/1.1 " + to_text(pxse_status) + " " + pxse_reason + CRLF
        for each pxse_header in pxse_headers
            set pxse_output to pxse_output + pxse_header.name + ": " + pxse_header.value + CRLF
        end
        set pxse_output to pxse_output + CRLF
        if pxse_no_body is no then
            set pxse_output to pxse_output + pxse_body
        end
        give back pxse_output
    end

    // ---- URL helpers --------------------------------------------------------

    to parse_url(pxpu_url)
        if not is_text(pxpu_url) then
            give back {ok: no, message: "URL must be non-empty text"}
        end
        if trim(pxpu_url) is "" then
            give back {ok: no, message: "URL must be non-empty text"}
        end
        set pxpu_value to trim(pxpu_url)
        if contains(pxpu_value, "?") or contains(pxpu_value, "#") then
            give back {ok: no, message: "URL must not contain a query or fragment"}
        end
        set pxpu_scheme to "http"
        set pxpu_rest to pxpu_value
        set pxpu_sep to text.index_of(pxpu_value, "://")
        if pxpu_sep is not nothing then
            if pxpu_sep <= 0 then
                give back {ok: no, message: "URL has an empty scheme"}
            end
            set pxpu_scheme to lowercase(slice_safe(pxpu_value, 0, pxpu_sep))
            set pxpu_rest to slice_safe(pxpu_value, pxpu_sep + 3, length(pxpu_value) - pxpu_sep - 3)
        end
        if pxpu_scheme is not "http" and pxpu_scheme is not "https" and pxpu_scheme is not "ws" and pxpu_scheme is not "wss" then
            give back {ok: no, message: "URL has an unsupported scheme"}
        end
        if pxpu_rest is "" then
            give back {ok: no, message: "URL has no authority"}
        end
        set pxpu_slash to text.index_of(pxpu_rest, "/")
        set pxpu_authority to pxpu_rest
        set pxpu_path to "/"
        if pxpu_slash is not nothing then
            set pxpu_authority to slice_safe(pxpu_rest, 0, pxpu_slash)
            set pxpu_path to slice_safe(pxpu_rest, pxpu_slash, length(pxpu_rest) - pxpu_slash)
        end
        if pxpu_authority is "" then
            give back {ok: no, message: "URL has no host"}
        end
        if contains(pxpu_authority, " ") or contains(pxpu_authority, "\t") or contains(pxpu_authority, "\n") or contains(pxpu_authority, "\r") then
            give back {ok: no, message: "URL has an invalid host"}
        end
        set pxpu_at to text.last_index_of(pxpu_authority, "@")
        if pxpu_at is not nothing then
            set pxpu_authority to slice_safe(pxpu_authority, pxpu_at + 1, length(pxpu_authority) - pxpu_at - 1)
        end
        set pxpu_host to pxpu_authority
        set pxpu_port to nothing
        if starts_with(pxpu_authority, "[") then
            set pxpu_close to text.index_of(pxpu_authority, "]")
            if pxpu_close is nothing then
                give back {ok: no, message: "URL has an invalid host"}
            end
            set pxpu_host to slice_safe(pxpu_authority, 0, pxpu_close + 1)
            set pxpu_after to slice_safe(pxpu_authority, pxpu_close + 1, length(pxpu_authority) - pxpu_close - 1)
            if pxpu_after is not "" then
                if not starts_with(pxpu_after, ":") then
                    give back {ok: no, message: "URL has an invalid host"}
                end
                set pxpu_port_text to slice_safe(pxpu_after, 1, length(pxpu_after) - 1)
                if pxpu_port_text is "" then
                    give back {ok: no, message: "URL has an invalid port"}
                end
                set pxpu_port to parse_int(pxpu_port_text)
                if pxpu_port is nothing then
                    give back {ok: no, message: "URL has an invalid port"}
                end
            end
        else
            set pxpu_colon to text.last_index_of(pxpu_authority, ":")
            if pxpu_colon is not nothing then
                if pxpu_colon <= 0 then
                    give back {ok: no, message: "URL has no host"}
                end
                set pxpu_port_text to slice_safe(pxpu_authority, pxpu_colon + 1, length(pxpu_authority) - pxpu_colon - 1)
                if pxpu_port_text is "" then
                    give back {ok: no, message: "URL has an invalid port"}
                end
                set pxpu_port to parse_int(pxpu_port_text)
                if pxpu_port is nothing then
                    give back {ok: no, message: "URL has an invalid port"}
                end
                set pxpu_host to slice_safe(pxpu_authority, 0, pxpu_colon)
            end
            if contains(pxpu_host, ":") or contains(pxpu_host, "[") or contains(pxpu_host, "]") then
                give back {ok: no, message: "URL has an invalid host"}
            end
        end
        if pxpu_host is "" then
            give back {ok: no, message: "URL has no host"}
        end
        if pxpu_port is not nothing then
            if pxpu_port < 1 or pxpu_port > 65535 then
                give back {ok: no, message: "URL has an invalid port"}
            end
        end
        if pxpu_port is nothing then
            if pxpu_scheme is "https" or pxpu_scheme is "wss" then
                set pxpu_port to 443
            else
                set pxpu_port to 80
            end
        end
        if pxpu_path is "" then
            set pxpu_path to "/"
        end
        if not starts_with(pxpu_path, "/") then
            set pxpu_path to "/" + pxpu_path
        end
        set pxpu_base to pxpu_path
        if length(pxpu_base) > 1 and ends_with(pxpu_base, "/") then
            set pxpu_base to slice_safe(pxpu_base, 0, length(pxpu_base) - 1)
        end
        if pxpu_base is "/" then
            set pxpu_base to ""
        end
        give back {
            ok: yes,
            scheme: pxpu_scheme,
            host: pxpu_host,
            port: pxpu_port,
            base_path: pxpu_base,
            authority: pxpu_authority,
            url: pxpu_value,
            message: ""
        }
    end

    to join_paths(pxjp_base, pxjp_path)
        set pxjp_b to pxjp_base
        if not is_text(pxjp_b) or pxjp_b is "/" then
            set pxjp_b to ""
        end
        set pxjp_p to pxjp_path
        if not is_text(pxjp_p) or pxjp_p is "" then
            set pxjp_p to "/"
        end
        if not starts_with(pxjp_p, "/") then
            set pxjp_p to "/" + pxjp_p
        end
        if pxjp_b is not "" then
            if ends_with(pxjp_b, "/") then
                set pxjp_b to slice_safe(pxjp_b, 0, length(pxjp_b) - 1)
            end
        end
        set pxjp_out to pxjp_b + pxjp_p
        if pxjp_out is "" then
            set pxjp_out to "/"
        end
        give back pxjp_out
    end

    to host_header(pxhh_upstream)
        set pxhh_host to pxhh_upstream.host
        if not is_text(pxhh_host) then
            set pxhh_host to ""
        end
        set pxhh_port to pxhh_upstream.port
        set pxhh_default to 80
        if pxhh_upstream.scheme is "https" or pxhh_upstream.scheme is "wss" then
            set pxhh_default to 443
        end
        if is_number(pxhh_port) and pxhh_port is not pxhh_default then
            set pxhh_host to pxhh_host + ":" + to_text(pxhh_port)
        end
        give back pxhh_host
    end

    // ---- SHA-1 for the WebSocket opening handshake --------------------------
    //
    // RFC 6455 computes Sec-WebSocket-Accept as
    //   base64(SHA1(key + "258EAFA5-E914-47DA-95CA-C5AB0DC85B11")).
    // Redblue exposes SHA-256 and SHA-512 but not SHA-1, and it has no bitwise
    // operators, so the digest below is a small pure-Redblue implementation
    // using 4-bit lookup tables for AND/OR/XOR.

    to sh_u32(shu_value)
        set shu_n to floor(shu_value)
        set shu_n to shu_n mod 4294967296
        if shu_n < 0 then
            set shu_n to shu_n + 4294967296
        end
        give back shu_n
    end

    to sh_nibbles_of(shn_value)
        set shn_n to sh_u32(shn_value)
        set shn_out to []
        set shn_i to 0
        while shn_i < 8
            set shn_out to push(shn_out, shn_n mod 16)
            set shn_n to floor(shn_n / 16)
            set shn_i to shn_i + 1
        end
        give back shn_out
    end

    to sh_nibbles_to_num(shv_value)
        set shv_out to 0
        set shv_i to length(shv_value) - 1
        while shv_i >= 0
            set shv_out to shv_out * 16 + shv_value[shv_i]
            set shv_i to shv_i - 1
        end
        give back shv_out
    end

    to sh_build_xor_table(shx_marker)
        set shx_out to []
        set shx_a to 0
        while shx_a < 16
            set shx_b to 0
            while shx_b < 16
                set shx_v to 0
                set shx_bit to 1
                set shx_i to 0
                while shx_i < 4
                    set shx_ab to floor(shx_a / shx_bit) mod 2
                    set shx_bb to floor(shx_b / shx_bit) mod 2
                    if shx_ab is not shx_bb then
                        set shx_v to shx_v + shx_bit
                    end
                    set shx_bit to shx_bit * 2
                    set shx_i to shx_i + 1
                end
                set shx_out to push(shx_out, shx_v)
                set shx_b to shx_b + 1
            end
            set shx_a to shx_a + 1
        end
        give back shx_out
    end

    to sh_build_and_table(sha_marker)
        set sha_out to []
        set sha_a to 0
        while sha_a < 16
            set sha_b to 0
            while sha_b < 16
                set sha_v to 0
                set sha_bit to 1
                set sha_i to 0
                while sha_i < 4
                    set sha_ab to floor(sha_a / sha_bit) mod 2
                    set sha_bb to floor(sha_b / sha_bit) mod 2
                    if sha_ab is 1 and sha_bb is 1 then
                        set sha_v to sha_v + sha_bit
                    end
                    set sha_bit to sha_bit * 2
                    set sha_i to sha_i + 1
                end
                set sha_out to push(sha_out, sha_v)
                set sha_b to sha_b + 1
            end
            set sha_a to sha_a + 1
        end
        give back sha_out
    end

    to sh_build_or_table(sho_marker)
        set sho_out to []
        set sho_a to 0
        while sho_a < 16
            set sho_b to 0
            while sho_b < 16
                set sho_v to 0
                set sho_bit to 1
                set sho_i to 0
                while sho_i < 4
                    set sho_ab to floor(sho_a / sho_bit) mod 2
                    set sho_bb to floor(sho_b / sho_bit) mod 2
                    if sho_ab is 1 or sho_bb is 1 then
                        set sho_v to sho_v + sho_bit
                    end
                    set sho_bit to sho_bit * 2
                    set sho_i to sho_i + 1
                end
                set sho_out to push(sho_out, sho_v)
                set sho_b to sho_b + 1
            end
            set sho_a to sho_a + 1
        end
        give back sho_out
    end

    to sh_nxor(shnx_a, shnx_b, shnx_table)
        set shnx_out to []
        set shnx_i to 0
        while shnx_i < 8
            set shnx_out to push(shnx_out, shnx_table[shnx_a[shnx_i] * 16 + shnx_b[shnx_i]])
            set shnx_i to shnx_i + 1
        end
        give back shnx_out
    end

    to sh_nand(shna_a, shna_b, shna_table)
        set shna_out to []
        set shna_i to 0
        while shna_i < 8
            set shna_out to push(shna_out, shna_table[shna_a[shna_i] * 16 + shna_b[shna_i]])
            set shna_i to shna_i + 1
        end
        give back shna_out
    end

    to sh_nor(shno_a, shno_b, shno_table)
        set shno_out to []
        set shno_i to 0
        while shno_i < 8
            set shno_out to push(shno_out, shno_table[shno_a[shno_i] * 16 + shno_b[shno_i]])
            set shno_i to shno_i + 1
        end
        give back shno_out
    end

    to sh_nnot(shnn_a, shnn_table)
        set shnn_out to []
        set shnn_i to 0
        while shnn_i < 8
            set shnn_out to push(shnn_out, shnn_table[shnn_a[shnn_i] * 16 + 15])
            set shnn_i to shnn_i + 1
        end
        give back shnn_out
    end

    to sh_nadd(shad_a, shad_b)
        set shad_out to []
        set shad_carry to 0
        set shad_i to 0
        while shad_i < 8
            set shad_s to shad_a[shad_i] + shad_b[shad_i] + shad_carry
            set shad_out to push(shad_out, shad_s mod 16)
            set shad_carry to floor(shad_s / 16)
            set shad_i to shad_i + 1
        end
        give back shad_out
    end

    to sh_nrotl(shrt_a, shrt_c)
        set shrt_n to shrt_c mod 32
        set shrt_q to floor(shrt_n / 4)
        set shrt_r to shrt_n mod 4
        set shrt_m to []
        set shrt_i to 0
        while shrt_i < 8
            set shrt_m to push(shrt_m, shrt_a[(shrt_i - shrt_q + 8) mod 8])
            set shrt_i to shrt_i + 1
        end
        if shrt_r is 0 then
            give back shrt_m
        end
        set shrt_p2 to 1
        set shrt_i to 0
        while shrt_i < shrt_r
            set shrt_p2 to shrt_p2 * 2
            set shrt_i to shrt_i + 1
        end
        set shrt_p2_inv to 16 / shrt_p2
        set shrt_out to []
        set shrt_i to 0
        while shrt_i < 8
            set shrt_low to (shrt_m[shrt_i] * shrt_p2) mod 16
            set shrt_high to floor(shrt_m[(shrt_i - 1 + 8) mod 8] / shrt_p2_inv)
            set shrt_out to push(shrt_out, shrt_low + shrt_high)
            set shrt_i to shrt_i + 1
        end
        give back shrt_out
    end

    to sha1_bytes(shs_msg)
        set shs_xt to sh_build_xor_table(0)
        set shs_at to sh_build_and_table(0)
        set shs_ot to sh_build_or_table(0)
        set shs_data to []
        for each shs_b in shs_msg
            set shs_data to push(shs_data, shs_b)
        end
        set shs_bitlen to length(shs_data) * 8
        set shs_data to push(shs_data, 128)
        while (length(shs_data) mod 64) is not 56
            set shs_data to push(shs_data, 0)
        end
        set shs_hi to floor(shs_bitlen / 4294967296)
        set shs_lo to shs_bitlen mod 4294967296
        for each shs_b in [floor(shs_hi / 16777216) mod 256, floor(shs_hi / 65536) mod 256, floor(shs_hi / 256) mod 256, shs_hi mod 256]
            set shs_data to push(shs_data, shs_b)
        end
        for each shs_b in [floor(shs_lo / 16777216) mod 256, floor(shs_lo / 65536) mod 256, floor(shs_lo / 256) mod 256, shs_lo mod 256]
            set shs_data to push(shs_data, shs_b)
        end
        set shs_h0 to sh_nibbles_of(1732584193)
        set shs_h1 to sh_nibbles_of(4023233417)
        set shs_h2 to sh_nibbles_of(2562383102)
        set shs_h3 to sh_nibbles_of(271733878)
        set shs_h4 to sh_nibbles_of(3285377520)
        set shs_k1 to sh_nibbles_of(1518500249)
        set shs_k2 to sh_nibbles_of(1859775393)
        set shs_k3 to sh_nibbles_of(2400959708)
        set shs_k4 to sh_nibbles_of(3395469782)
        set shs_off to 0
        while shs_off < length(shs_data)
            set shs_w to []
            set shs_j to 0
            while shs_j < 16
                set shs_p to shs_off + shs_j * 4
                set shs_word to shs_data[shs_p] * 16777216 + shs_data[shs_p + 1] * 65536 + shs_data[shs_p + 2] * 256 + shs_data[shs_p + 3]
                set shs_w to push(shs_w, sh_nibbles_of(shs_word))
                set shs_j to shs_j + 1
            end
            while shs_j < 80
                set shs_w to push(shs_w, sh_nrotl(sh_nxor(sh_nxor(sh_nxor(shs_w[shs_j - 3], shs_w[shs_j - 8], shs_xt), shs_w[shs_j - 14], shs_xt), shs_w[shs_j - 16], shs_xt), 1))
                set shs_j to shs_j + 1
            end
            set shs_a to shs_h0
            set shs_b to shs_h1
            set shs_c to shs_h2
            set shs_d to shs_h3
            set shs_e to shs_h4
            set shs_i to 0
            while shs_i < 80
                set shs_f to sh_nxor(sh_nxor(shs_b, shs_c, shs_xt), shs_d, shs_xt)
                set shs_k to shs_k4
                if shs_i < 20 then
                    set shs_f to sh_nor(sh_nand(shs_b, shs_c, shs_at), sh_nand(sh_nnot(shs_b, shs_xt), shs_d, shs_at), shs_ot)
                    set shs_k to shs_k1
                else if shs_i < 40 then
                    set shs_f to sh_nxor(sh_nxor(shs_b, shs_c, shs_xt), shs_d, shs_xt)
                    set shs_k to shs_k2
                else if shs_i < 60 then
                    set shs_f to sh_nor(sh_nor(sh_nand(shs_b, shs_c, shs_at), sh_nand(shs_b, shs_d, shs_at), shs_ot), sh_nand(shs_c, shs_d, shs_at), shs_ot)
                    set shs_k to shs_k3
                end
                set shs_temp to sh_nadd(sh_nadd(sh_nadd(sh_nadd(sh_nrotl(shs_a, 5), shs_f), shs_e), shs_k), shs_w[shs_i])
                set shs_e to shs_d
                set shs_d to shs_c
                set shs_c to sh_nrotl(shs_b, 30)
                set shs_b to shs_a
                set shs_a to shs_temp
                set shs_i to shs_i + 1
            end
            set shs_h0 to sh_nadd(shs_h0, shs_a)
            set shs_h1 to sh_nadd(shs_h1, shs_b)
            set shs_h2 to sh_nadd(shs_h2, shs_c)
            set shs_h3 to sh_nadd(shs_h3, shs_d)
            set shs_h4 to sh_nadd(shs_h4, shs_e)
            set shs_off to shs_off + 64
        end
        set shs_out to []
        for each shs_h in [shs_h0, shs_h1, shs_h2, shs_h3, shs_h4]
            set shs_v to sh_nibbles_to_num(shs_h)
            set shs_out to push(shs_out, floor(shs_v / 16777216) mod 256)
            set shs_out to push(shs_out, floor(shs_v / 65536) mod 256)
            set shs_out to push(shs_out, floor(shs_v / 256) mod 256)
            set shs_out to push(shs_out, shs_v mod 256)
        end
        give back shs_out
    end

    to sha1_hex(shh_text)
        give back hex.encode(sha1_bytes(bytes_from_text(shh_text)))
    end

    // ---- WebSocket framing --------------------------------------------------

    to xor_byte(xb_a, xb_b, xb_table)
        set xb_ahi to floor(xb_a / 16)
        set xb_alo to xb_a mod 16
        set xb_bhi to floor(xb_b / 16)
        set xb_blo to xb_b mod 16
        set xb_hi to xb_table[xb_ahi * 16 + xb_bhi]
        set xb_lo to xb_table[xb_alo * 16 + xb_blo]
        give back xb_hi * 16 + xb_lo
    end

    to unmask_payload(wfu_payload, wfu_mask)
        if not is_list(wfu_payload) or not is_list(wfu_mask) then
            give back wfu_payload
        end
        if length(wfu_mask) is not 4 then
            give back wfu_payload
        end
        set wfu_table to sh_build_xor_table(0)
        set wfu_out to []
        set wfu_i to 0
        while wfu_i < length(wfu_payload)
            set wfu_key to wfu_mask[wfu_i mod 4]
            set wfu_out to push(wfu_out, xor_byte(wfu_payload[wfu_i], wfu_key, wfu_table))
            set wfu_i to wfu_i + 1
        end
        give back wfu_out
    end

    to encode_frame(wfe_opcode, wfe_payload, wfe_fin, wfe_mask)
        set wfe_bytes to wfe_payload
        if not is_list(wfe_bytes) then
            set wfe_bytes to []
        end
        set wfe_length to length(wfe_bytes)
        set wfe_first to wfe_opcode mod 16
        if wfe_fin is yes then
            set wfe_first to wfe_first + 128
        end
        set wfe_out to [wfe_first]
        set wfe_has_mask to no
        if is_list(wfe_mask) then
            if length(wfe_mask) is 4 then
                set wfe_has_mask to yes
            end
        end
        if wfe_length <= 125 then
            set wfe_second to wfe_length
        else if wfe_length <= 65535 then
            set wfe_second to 126
        else
            set wfe_second to 127
        end
        if wfe_has_mask is yes then
            set wfe_second to wfe_second + 128
        end
        set wfe_out to push(wfe_out, wfe_second)
        if wfe_length > 125 and wfe_length <= 65535 then
            set wfe_out to push(wfe_out, floor(wfe_length / 256) mod 256)
            set wfe_out to push(wfe_out, wfe_length mod 256)
        else if wfe_length > 65535 then
            set wfe_hi to floor(wfe_length / 4294967296)
            set wfe_lo to wfe_length mod 4294967296
            for each wfe_b in [floor(wfe_hi / 16777216) mod 256, floor(wfe_hi / 65536) mod 256, floor(wfe_hi / 256) mod 256, wfe_hi mod 256, floor(wfe_lo / 16777216) mod 256, floor(wfe_lo / 65536) mod 256, floor(wfe_lo / 256) mod 256, wfe_lo mod 256]
                set wfe_out to push(wfe_out, wfe_b)
            end
        end
        if wfe_has_mask is yes then
            for each wfe_b in wfe_mask
                set wfe_out to push(wfe_out, wfe_b)
            end
            for each wfe_b in unmask_payload(wfe_bytes, wfe_mask)
                set wfe_out to push(wfe_out, wfe_b)
            end
        else
            for each wfe_b in wfe_bytes
                set wfe_out to push(wfe_out, wfe_b)
            end
        end
        give back wfe_out
    end

    to encode_text_frame(wfet_text, wfet_fin, wfet_mask)
        give back encode_frame(1, bytes_from_text(wfet_text), wfet_fin, wfet_mask)
    end

    to encode_ping_frame(wfpg_text, wfpg_mask)
        set wfpg_payload to wfpg_text
        if is_text(wfpg_payload) then
            set wfpg_payload to bytes_from_text(wfpg_payload)
        end
        if not is_list(wfpg_payload) then
            set wfpg_payload to []
        end
        give back encode_frame(9, take(wfpg_payload, 125), yes, wfpg_mask)
    end

    to encode_pong_frame(wfpo_text, wfpo_mask)
        set wfpo_payload to wfpo_text
        if is_text(wfpo_payload) then
            set wfpo_payload to bytes_from_text(wfpo_payload)
        end
        if not is_list(wfpo_payload) then
            set wfpo_payload to []
        end
        give back encode_frame(10, take(wfpo_payload, 125), yes, wfpo_mask)
    end

    to utf8_prefix_bytes(pxub_text, pxub_limit)
        set pxub_out to []
        if not is_text(pxub_text) then
            give back pxub_out
        end
        set pxub_i to 0
        while pxub_i < length(pxub_text)
            set pxub_char to char_at(pxub_text, pxub_i)
            set pxub_char_bytes to bytes_from_text(pxub_char)
            if length(pxub_out) + length(pxub_char_bytes) > pxub_limit then
                break
            end
            for each pxub_byte in pxub_char_bytes
                set pxub_out to push(pxub_out, pxub_byte)
            end
            set pxub_i to pxub_i + 1
        end
        give back pxub_out
    end

    to encode_close_frame(wfcl_code, wfcl_reason, wfcl_mask)
        set wfcl_status to wfcl_code
        if not is_number(wfcl_status) then
            set wfcl_status to 1000
        end
        set wfcl_status to floor(wfcl_status)
        if wfcl_status < 1000 or wfcl_status > 4999 then
            set wfcl_status to 1000
        end
        set wfcl_reason_bytes to []
        if is_text(wfcl_reason) then
            set wfcl_reason_bytes to utf8_prefix_bytes(wfcl_reason, 123)
        end
        set wfcl_payload to [floor(wfcl_status / 256) mod 256, wfcl_status mod 256]
        set wfcl_payload to list_concat(wfcl_payload, wfcl_reason_bytes)
        give back encode_frame(8, wfcl_payload, yes, wfcl_mask)
    end

    to parse_frame(wfp_raw, wfp_max)
        set wfp_bytes to wfp_raw
        if is_text(wfp_bytes) then
            set wfp_bytes to bytes_from_text(wfp_bytes)
        end
        if not is_list(wfp_bytes) then
            give back {ok: no, need_more: no, consumed: 0, frame: nothing, message: "frame bytes must be a list"}
        end
        set wfp_check_index to 0
        while wfp_check_index < length(wfp_bytes)
            set wfp_check_byte to wfp_bytes[wfp_check_index]
            if not is_number(wfp_check_byte) then
                give back {ok: no, need_more: no, consumed: 0, frame: nothing, message: "invalid byte value"}
            end
            if floor(wfp_check_byte) is not wfp_check_byte then
                give back {ok: no, need_more: no, consumed: 0, frame: nothing, message: "invalid byte value"}
            end
            if wfp_check_byte < 0 or wfp_check_byte > 255 then
                give back {ok: no, need_more: no, consumed: 0, frame: nothing, message: "invalid byte value"}
            end
            set wfp_check_index to wfp_check_index + 1
        end
        set wfp_limit to wfp_max
        if not is_number(wfp_limit) then
            set wfp_limit to DEFAULT_MAX_FRAME
        end
        if length(wfp_bytes) < 2 then
            give back {ok: no, need_more: yes, consumed: 0, frame: nothing, message: "incomplete frame header"}
        end
        set wfp_b0 to wfp_bytes[0]
        set wfp_b1 to wfp_bytes[1]
        set wfp_fin to wfp_b0 >= 128
        set wfp_rsv to floor((wfp_b0 mod 128) / 16)
        set wfp_opcode to wfp_b0 mod 16
        set wfp_masked to wfp_b1 >= 128
        set wfp_len7 to wfp_b1 mod 128
        set wfp_offset to 2
        set wfp_length to wfp_len7
        if wfp_len7 is 126 then
            if length(wfp_bytes) < wfp_offset + 2 then
                give back {ok: no, need_more: yes, consumed: 0, frame: nothing, message: "incomplete 16-bit length"}
            end
            set wfp_length to wfp_bytes[wfp_offset] * 256 + wfp_bytes[wfp_offset + 1]
            if wfp_length < 126 then
                give back {ok: no, need_more: no, consumed: 0, frame: nothing, message: "non-minimal length"}
            end
            set wfp_offset to wfp_offset + 2
        else if wfp_len7 is 127 then
            if length(wfp_bytes) < wfp_offset + 8 then
                give back {ok: no, need_more: yes, consumed: 0, frame: nothing, message: "incomplete 64-bit length"}
            end
            if wfp_bytes[wfp_offset] >= 128 then
                give back {ok: no, need_more: no, consumed: 0, frame: nothing, message: "invalid 64-bit length"}
            end
            set wfp_hi to wfp_bytes[wfp_offset] * 16777216 + wfp_bytes[wfp_offset + 1] * 65536 + wfp_bytes[wfp_offset + 2] * 256 + wfp_bytes[wfp_offset + 3]
            set wfp_lo to wfp_bytes[wfp_offset + 4] * 16777216 + wfp_bytes[wfp_offset + 5] * 65536 + wfp_bytes[wfp_offset + 6] * 256 + wfp_bytes[wfp_offset + 7]
            set wfp_length to wfp_hi * 4294967296 + wfp_lo
            if wfp_length < 65536 then
                give back {ok: no, need_more: no, consumed: 0, frame: nothing, message: "non-minimal length"}
            end
            set wfp_offset to wfp_offset + 8
        end
        if wfp_length > wfp_limit then
            give back {ok: no, need_more: no, consumed: 0, frame: nothing, message: "payload too large"}
        end
        set wfp_mask to []
        if wfp_masked is yes then
            if length(wfp_bytes) < wfp_offset + 4 then
                give back {ok: no, need_more: yes, consumed: 0, frame: nothing, message: "incomplete mask key"}
            end
            set wfp_mask to take(skip(wfp_bytes, wfp_offset), 4)
            set wfp_offset to wfp_offset + 4
        end
        if length(wfp_bytes) < wfp_offset + wfp_length then
            give back {ok: no, need_more: yes, consumed: 0, frame: nothing, message: "incomplete payload"}
        end
        set wfp_payload to take(skip(wfp_bytes, wfp_offset), wfp_length)
        if wfp_masked is yes then
            set wfp_payload to unmask_payload(wfp_payload, wfp_mask)
        end
        if wfp_rsv is not 0 then
            give back {ok: no, need_more: no, consumed: wfp_offset + wfp_length, frame: nothing, message: "reserved bits set"}
        end
        if (wfp_opcode >= 3 and wfp_opcode <= 7) or wfp_opcode >= 11 then
            give back {ok: no, need_more: no, consumed: wfp_offset + wfp_length, frame: nothing, message: "reserved opcode"}
        end
        if wfp_opcode >= 8 then
            if wfp_fin is not yes then
                give back {ok: no, need_more: no, consumed: wfp_offset + wfp_length, frame: nothing, message: "fragmented control frame"}
            end
            if wfp_length > 125 then
                give back {ok: no, need_more: no, consumed: wfp_offset + wfp_length, frame: nothing, message: "control frame too large"}
            end
            if wfp_opcode is 8 and wfp_length is 1 then
                give back {ok: no, need_more: no, consumed: wfp_offset + wfp_length, frame: nothing, message: "invalid close payload"}
            end
            if wfp_opcode is 8 and wfp_length >= 2 then
                set wfp_close_code to wfp_payload[0] * 256 + wfp_payload[1]
                set wfp_close_bad to no
                if wfp_close_code < 1000 or wfp_close_code > 4999 then
                    set wfp_close_bad to yes
                end
                if wfp_close_code is 1004 or wfp_close_code is 1005 or wfp_close_code is 1006 or wfp_close_code is 1015 then
                    set wfp_close_bad to yes
                end
                if wfp_close_code >= 1016 and wfp_close_code <= 2999 then
                    set wfp_close_bad to yes
                end
                if wfp_close_bad is yes then
                    give back {ok: no, need_more: no, consumed: wfp_offset + wfp_length, frame: nothing, message: "invalid close code"}
                end
            end
        end
        set wfp_frame to {
            fin: wfp_fin,
            rsv: wfp_rsv,
            opcode: wfp_opcode,
            masked: wfp_masked,
            mask: wfp_mask,
            payload: wfp_payload,
            length: wfp_length
        }
        give back {ok: yes, need_more: no, consumed: wfp_offset + wfp_length, frame: wfp_frame, message: ""}
    end

    to frame_payload_text(wfpt_frame)
        if not is_record(wfpt_frame) then
            give back ""
        end
        if not is_list(wfpt_frame.payload) then
            give back ""
        end
        set wfpt_bytes to wfpt_frame.payload
        if is_number(wfpt_frame.opcode) and wfpt_frame.opcode is 8 then
            if length(wfpt_bytes) < 2 then
                give back ""
            end
            set wfpt_bytes to skip(wfpt_bytes, 2)
        end
        set wfpt_text to ""
        try
            set wfpt_text to bytes_text(wfpt_bytes)
        catch error
            give back ""
        end
        give back wfpt_text
    end

    // ---- WebSocket handshake ------------------------------------------------

    to websocket_accept_key(wsa_key)
        set wsa_source to to_text(wsa_key) + WS_GUID
        give back base64.encode(sha1_bytes(bytes_from_text(wsa_source)))
    end

    to is_websocket_upgrade(wsi_request)
        if not is_record(wsi_request) then
            give back no
        end
        if not is_text(wsi_request.method) then
            give back no
        end
        if uppercase(wsi_request.method) is not "GET" then
            give back no
        end
        if not is_text(wsi_request.version) then
            give back no
        end
        if not starts_with(wsi_request.version, "HTTP/1.1") then
            give back no
        end
        set wsi_upgrade to header_get(wsi_request.headers, "upgrade")
        if wsi_upgrade is nothing then
            give back no
        end
        if lowercase(trim(wsi_upgrade)) is not "websocket" then
            give back no
        end
        if header_has_token(wsi_request.headers, "connection", "upgrade") is no then
            give back no
        end
        set wsi_key to header_get(wsi_request.headers, "sec-websocket-key")
        if wsi_key is nothing then
            give back no
        end
        if trim(wsi_key) is "" then
            give back no
        end
        if header_has_token(wsi_request.headers, "sec-websocket-version", "13") is no then
            give back no
        end
        give back yes
    end

    to websocket_handshake(wsh_request)
        if not is_record(wsh_request) then
            give back {ok: no, response: text_response(400, "Bad Request\n", ""), key: "", message: "request is not an object"}
        end
        if not is_text(wsh_request.method) then
            give back {ok: no, response: text_response(400, "WebSocket upgrade requires GET\n", ""), key: "", message: "upgrade method must be GET"}
        end
        if uppercase(wsh_request.method) is not "GET" then
            give back {ok: no, response: text_response(400, "WebSocket upgrade requires GET\n", ""), key: "", message: "upgrade method must be GET"}
        end
        if not is_text(wsh_request.version) or not starts_with(wsh_request.version, "HTTP/1.1") then
            give back {ok: no, response: text_response(400, "WebSocket upgrade requires HTTP/1.1\n", ""), key: "", message: "upgrade version must be HTTP/1.1"}
        end
        set wsh_upgrade to header_get(wsh_request.headers, "upgrade")
        set wsh_connection to header_get(wsh_request.headers, "connection")
        set wsh_version to header_get(wsh_request.headers, "sec-websocket-version")
        if wsh_upgrade is nothing then
            give back {ok: no, response: text_response(400, "Expected WebSocket upgrade\n", ""), key: "", message: "missing Upgrade: websocket"}
        end
        if lowercase(trim(wsh_upgrade)) is not "websocket" then
            give back {ok: no, response: text_response(400, "Expected WebSocket upgrade\n", ""), key: "", message: "missing Upgrade: websocket"}
        end
        if wsh_connection is nothing then
            give back {ok: no, response: text_response(400, "Expected Connection: Upgrade\n", ""), key: "", message: "missing Connection: Upgrade"}
        end
        if header_has_token(wsh_request.headers, "connection", "upgrade") is no then
            give back {ok: no, response: text_response(400, "Expected Connection: Upgrade\n", ""), key: "", message: "missing Connection: Upgrade"}
        end
        if wsh_version is nothing then
            set wsh_headers to header_add([], "Sec-WebSocket-Version", "13")
            set wsh_headers to header_add(wsh_headers, "Content-Type", "text/plain; charset=utf-8")
            give back {ok: no, response: make_response(426, wsh_headers, "Unsupported WebSocket version\n"), key: "", message: "unsupported WebSocket version"}
        end
        if header_has_token(wsh_request.headers, "sec-websocket-version", "13") is no then
            set wsh_headers to header_add([], "Sec-WebSocket-Version", "13")
            set wsh_headers to header_add(wsh_headers, "Content-Type", "text/plain; charset=utf-8")
            give back {ok: no, response: make_response(426, wsh_headers, "Unsupported WebSocket version\n"), key: "", message: "unsupported WebSocket version"}
        end
        set wsh_key to header_get(wsh_request.headers, "sec-websocket-key")
        if wsh_key is nothing then
            give back {ok: no, response: text_response(400, "Missing Sec-WebSocket-Key\n", ""), key: "", message: "missing Sec-WebSocket-Key"}
        end
        if trim(wsh_key) is "" then
            give back {ok: no, response: text_response(400, "Missing Sec-WebSocket-Key\n", ""), key: "", message: "missing Sec-WebSocket-Key"}
        end
        set wsh_accept to websocket_accept_key(trim(wsh_key))
        set wsh_headers to header_add([], "Upgrade", "websocket")
        set wsh_headers to header_add(wsh_headers, "Connection", "Upgrade")
        set wsh_headers to header_add(wsh_headers, "Sec-WebSocket-Accept", wsh_accept)
        give back {ok: yes, response: make_response(101, wsh_headers, ""), key: wsh_accept, message: ""}
    end

    // ---- proxy state --------------------------------------------------------

    to positive_count(pvc_value, pvc_default)
        if not is_number(pvc_value) then
            give back pvc_default
        end
        set pvc_number to floor(pvc_value)
        if pvc_number < 1 then
            give back 1
        end
        give back pvc_number
    end

    to non_negative_number(pvnn_value, pvnn_default)
        if not is_number(pvnn_value) then
            give back pvnn_default
        end
        if pvnn_value < 0 then
            give back 0
        end
        give back pvnn_value
    end

    to new_upstream(pxnu_url)
        set pxnu_parsed to parse_url(pxnu_url)
        if pxnu_parsed.ok is no then
            give back {ok: no, upstream: nothing, message: pxnu_parsed.message}
        end
        set pxnu_upstream to {
            id: 0,
            url: pxnu_parsed.url,
            scheme: pxnu_parsed.scheme,
            host: pxnu_parsed.host,
            port: pxnu_parsed.port,
            base_path: pxnu_parsed.base_path,
            active: yes,
            healthy: yes,
            successes: 0,
            failures: 0,
            checks: 0,
            requests: 0,
            failures_total: 0,
            last_status: 0,
            last_latency: 0,
            last_checked: 0,
            next_check: 0
        }
        give back {ok: yes, upstream: pxnu_upstream, message: ""}
    end

    to new_proxy(pxnp_marker)
        give back {
            upstreams: [],
            next_upstream: 1,
            next_index: 0,
            health_index: 0,
            health_path: DEFAULT_HEALTH_PATH,
            health_method: "GET",
            healthy_after: 2,
            unhealthy_after: 3,
            check_interval: 30,
            clock: 0,
            tunnels: [],
            next_tunnel: 1,
            max_frame: DEFAULT_MAX_FRAME,
            max_input: DEFAULT_MAX_INPUT,
            max_inflight: DEFAULT_MAX_INFLIGHT,
            queue_limit: DEFAULT_QUEUE_LIMIT,
            next_ticket: 1,
            inflight: [],
            waiting: [],
            retry_limit: 0,
            retry_backoff: 0,
            state_path: "",
            journal_path: "",
            last_saved: 0,
            last_load: 0,
            stats: {
                requests: 0,
                proxied: 0,
                rejected: 0,
                health_checks: 0,
                health_failures: 0,
                ws_upgrades: 0,
                ws_frames: 0,
                bytes_relayed: 0,
                tunnels_closed: 0,
                saves: 0,
                loads: 0,
                save_failures: 0,
                load_failures: 0,
                load_recoveries: 0,
                journal_appends: 0,
                journal_replayed: 0,
                journal_recovered: 0,
                admitted: 0,
                queued: 0,
                queue_rejected: 0,
                completed: 0,
                retries: 0,
                failovers: 0,
                expired: 0,
                cancelled: 0,
                journal_skips: 0,
                journal_compactions: 0
            }
        }
    end

    to bump_stat(pxbs_proxy, pxbs_name, pxbs_amount)
        set pxbs_stats to pxbs_proxy.stats
        if pxbs_name is "requests" then
            set pxbs_stats.requests to pxbs_stats.requests + pxbs_amount
        else if pxbs_name is "proxied" then
            set pxbs_stats.proxied to pxbs_stats.proxied + pxbs_amount
        else if pxbs_name is "rejected" then
            set pxbs_stats.rejected to pxbs_stats.rejected + pxbs_amount
        else if pxbs_name is "health_checks" then
            set pxbs_stats.health_checks to pxbs_stats.health_checks + pxbs_amount
        else if pxbs_name is "health_failures" then
            set pxbs_stats.health_failures to pxbs_stats.health_failures + pxbs_amount
        else if pxbs_name is "ws_upgrades" then
            set pxbs_stats.ws_upgrades to pxbs_stats.ws_upgrades + pxbs_amount
        else if pxbs_name is "ws_frames" then
            set pxbs_stats.ws_frames to pxbs_stats.ws_frames + pxbs_amount
        else if pxbs_name is "bytes_relayed" then
            set pxbs_stats.bytes_relayed to pxbs_stats.bytes_relayed + pxbs_amount
        else if pxbs_name is "tunnels_closed" then
            set pxbs_stats.tunnels_closed to pxbs_stats.tunnels_closed + pxbs_amount
        else if pxbs_name is "saves" then
            set pxbs_stats.saves to pxbs_stats.saves + pxbs_amount
        else if pxbs_name is "loads" then
            set pxbs_stats.loads to pxbs_stats.loads + pxbs_amount
        else if pxbs_name is "save_failures" then
            set pxbs_stats.save_failures to pxbs_stats.save_failures + pxbs_amount
        else if pxbs_name is "load_failures" then
            set pxbs_stats.load_failures to pxbs_stats.load_failures + pxbs_amount
        else if pxbs_name is "load_recoveries" then
            set pxbs_stats.load_recoveries to pxbs_stats.load_recoveries + pxbs_amount
        else if pxbs_name is "journal_appends" then
            set pxbs_stats.journal_appends to pxbs_stats.journal_appends + pxbs_amount
        else if pxbs_name is "journal_replayed" then
            set pxbs_stats.journal_replayed to pxbs_stats.journal_replayed + pxbs_amount
        else if pxbs_name is "journal_recovered" then
            set pxbs_stats.journal_recovered to pxbs_stats.journal_recovered + pxbs_amount
        else if pxbs_name is "admitted" then
            set pxbs_stats.admitted to pxbs_stats.admitted + pxbs_amount
        else if pxbs_name is "queued" then
            set pxbs_stats.queued to pxbs_stats.queued + pxbs_amount
        else if pxbs_name is "queue_rejected" then
            set pxbs_stats.queue_rejected to pxbs_stats.queue_rejected + pxbs_amount
        else if pxbs_name is "completed" then
            set pxbs_stats.completed to pxbs_stats.completed + pxbs_amount
        else if pxbs_name is "retries" then
            set pxbs_stats.retries to pxbs_stats.retries + pxbs_amount
        else if pxbs_name is "failovers" then
            set pxbs_stats.failovers to pxbs_stats.failovers + pxbs_amount
        else if pxbs_name is "expired" then
            set pxbs_stats.expired to pxbs_stats.expired + pxbs_amount
        else if pxbs_name is "cancelled" then
            set pxbs_stats.cancelled to pxbs_stats.cancelled + pxbs_amount
        else if pxbs_name is "journal_skips" then
            set pxbs_stats.journal_skips to pxbs_stats.journal_skips + pxbs_amount
        else if pxbs_name is "journal_compactions" then
            set pxbs_stats.journal_compactions to pxbs_stats.journal_compactions + pxbs_amount
        end
        set pxbs_proxy.stats to pxbs_stats
        give back pxbs_proxy
    end

    to find_upstream(pxf_proxy, pxf_id)
        if not is_record(pxf_proxy) then
            give back nothing
        end
        if not is_list(pxf_proxy.upstreams) then
            give back nothing
        end
        set pxf_want to pxf_id
        if is_text(pxf_id) then
            set pxf_number to parse_int(pxf_id)
            if pxf_number is not nothing then
                if floor(pxf_number) is pxf_number then
                    set pxf_want to pxf_number
                end
            end
        end
        for each pxf_upstream in pxf_proxy.upstreams
            if pxf_upstream.id is pxf_want or pxf_upstream.url is pxf_id then
                give back pxf_upstream
            end
        end
        set pxf_key to nothing
        if is_text(pxf_id) then
            set pxf_parsed to parse_url(pxf_id)
            if pxf_parsed.ok is yes then
                set pxf_key to lowercase(pxf_parsed.scheme) + "://" + lowercase(pxf_parsed.host) + ":" + to_text(pxf_parsed.port) + pxf_parsed.base_path
            end
        end
        if pxf_key is not nothing then
            for each pxf_upstream in pxf_proxy.upstreams
                set pxf_upstream_key to lowercase(to_text(pxf_upstream.scheme)) + "://" + lowercase(to_text(pxf_upstream.host)) + ":" + to_text(pxf_upstream.port) + to_text(pxf_upstream.base_path)
                if pxf_upstream_key is pxf_key then
                    give back pxf_upstream
                end
            end
        end
        give back nothing
    end

    to replace_upstream(pxru_proxy, pxru_upstream)
        set pxru_list to []
        if is_list(pxru_proxy.upstreams) then
            for each pxru_entry in pxru_proxy.upstreams
                if pxru_entry.id is pxru_upstream.id then
                    set pxru_list to push(pxru_list, pxru_upstream)
                else
                    set pxru_list to push(pxru_list, pxru_entry)
                end
            end
        end
        set pxru_proxy.upstreams to pxru_list
        give back pxru_proxy
    end

    to canonical_upstream_key(pxck_source)
        if not is_record(pxck_source) then
            give back nothing
        end
        set pxck_base to pxck_source.base_path
        if not is_text(pxck_base) then
            set pxck_base to ""
        end
        if length(pxck_base) > 1 and ends_with(pxck_base, "/") then
            set pxck_base to slice_safe(pxck_base, 0, length(pxck_base) - 1)
        end
        if pxck_base is "/" then
            set pxck_base to ""
        end
        give back lowercase(to_text(pxck_source.scheme)) + "://" + lowercase(to_text(pxck_source.host)) + ":" + to_text(pxck_source.port) + pxck_base
    end

    to add_upstream(pxau_proxy, pxau_url)
        set pxau_parsed to parse_url(pxau_url)
        if pxau_parsed.ok is no then
            give back {ok: no, proxy: pxau_proxy, upstream: nothing, message: pxau_parsed.message}
        end
        set pxau_key to canonical_upstream_key(pxau_parsed)
        if is_list(pxau_proxy.upstreams) then
            for each pxau_existing in pxau_proxy.upstreams
                if canonical_upstream_key(pxau_existing) is pxau_key then
                    give back {ok: no, proxy: pxau_proxy, upstream: nothing, message: "duplicate upstream: " + to_text(pxau_url)}
                end
            end
        end
        set pxau_created to new_upstream(pxau_url)
        if pxau_created.ok is no then
            give back {ok: no, proxy: pxau_proxy, upstream: nothing, message: pxau_created.message}
        end
        set pxau_upstream to pxau_created.upstream
        set pxau_upstream.id to pxau_proxy.next_upstream
        set pxau_upstream.next_check to pxau_proxy.clock
        set pxau_list to pxau_proxy.upstreams
        if not is_list(pxau_list) then
            set pxau_list to []
        end
        set pxau_proxy.upstreams to push(pxau_list, pxau_upstream)
        set pxau_proxy.next_upstream to pxau_proxy.next_upstream + 1
        give back {ok: yes, proxy: pxau_proxy, upstream: pxau_upstream, message: ""}
    end

    to remove_upstream(pxrm_proxy, pxrm_id)
        set pxrm_found to find_upstream(pxrm_proxy, pxrm_id)
        if pxrm_found is nothing then
            give back {ok: no, proxy: pxrm_proxy, upstream: nothing, message: "unknown upstream: " + to_text(pxrm_id)}
        end
        set pxrm_list to []
        for each pxrm_entry in pxrm_proxy.upstreams
            if pxrm_entry.id is not pxrm_found.id then
                set pxrm_list to push(pxrm_list, pxrm_entry)
            end
        end
        set pxrm_proxy.upstreams to pxrm_list
        give back {ok: yes, proxy: pxrm_proxy, upstream: pxrm_found, message: ""}
    end

    to set_upstream_active(pxua_proxy, pxua_id, pxua_active)
        set pxua_upstream to find_upstream(pxua_proxy, pxua_id)
        if pxua_upstream is nothing then
            give back {ok: no, proxy: pxua_proxy, upstream: nothing, message: "unknown upstream: " + to_text(pxua_id)}
        end
        set pxua_flag to no
        if pxua_active is yes or pxua_active is "yes" or pxua_active is "true" then
            set pxua_flag to yes
        end
        set pxua_upstream.active to pxua_flag
        if pxua_flag is yes then
            set pxua_upstream.next_check to pxua_proxy.clock
        end
        set pxua_proxy to replace_upstream(pxua_proxy, pxua_upstream)
        give back {ok: yes, proxy: pxua_proxy, upstream: pxua_upstream, message: ""}
    end

    to activate_upstream(pxat_proxy, pxat_id)
        give back set_upstream_active(pxat_proxy, pxat_id, yes)
    end

    to deactivate_upstream(pxdt_proxy, pxdt_id)
        give back set_upstream_active(pxdt_proxy, pxdt_id, no)
    end

    to reset_upstream_health(pxrsh_proxy, pxrsh_id)
        set pxrsh_upstream to find_upstream(pxrsh_proxy, pxrsh_id)
        if pxrsh_upstream is nothing then
            give back {ok: no, proxy: pxrsh_proxy, upstream: nothing, message: "unknown upstream: " + to_text(pxrsh_id)}
        end
        set pxrsh_upstream.healthy to yes
        set pxrsh_upstream.successes to 0
        set pxrsh_upstream.failures to 0
        set pxrsh_upstream.last_status to 0
        set pxrsh_upstream.next_check to pxrsh_proxy.clock
        set pxrsh_proxy to replace_upstream(pxrsh_proxy, pxrsh_upstream)
        give back {ok: yes, proxy: pxrsh_proxy, upstream: pxrsh_upstream, message: ""}
    end

    to healthy_upstreams(pxhu_proxy)
        set pxhu_list to []
        if not is_list(pxhu_proxy.upstreams) then
            give back pxhu_list
        end
        for each pxhu_upstream in pxhu_proxy.upstreams
            if pxhu_upstream.active is yes and pxhu_upstream.healthy is yes then
                set pxhu_list to push(pxhu_list, pxhu_upstream)
            end
        end
        give back pxhu_list
    end

    to select_upstream(pxsel_proxy)
        set pxsel_list to pxsel_proxy.upstreams
        if not is_list(pxsel_list) then
            give back {ok: no, proxy: pxsel_proxy, upstream: nothing, message: "no upstreams configured"}
        end
        if length(pxsel_list) is 0 then
            give back {ok: no, proxy: pxsel_proxy, upstream: nothing, message: "no upstreams configured"}
        end
        set pxsel_count to length(pxsel_list)
        set pxsel_start to pxsel_proxy.next_index mod pxsel_count
        if pxsel_start < 0 then
            set pxsel_start to 0
        end
        set pxsel_i to 0
        while pxsel_i < pxsel_count
            set pxsel_index to (pxsel_start + pxsel_i) mod pxsel_count
            set pxsel_candidate to pxsel_list[pxsel_index]
            if pxsel_candidate.active is yes and pxsel_candidate.healthy is yes then
                set pxsel_proxy.next_index to (pxsel_index + 1) mod pxsel_count
                give back {ok: yes, proxy: pxsel_proxy, upstream: pxsel_candidate, message: ""}
            end
            set pxsel_i to pxsel_i + 1
        end
        give back {ok: no, proxy: pxsel_proxy, upstream: nothing, message: "no healthy upstreams"}
    end

    to select_upstream_avoiding(pxsa_proxy, pxsa_excluded)
        set pxsa_list to pxsa_proxy.upstreams
        if not is_list(pxsa_list) then
            give back {ok: no, proxy: pxsa_proxy, upstream: nothing, message: "no upstreams configured"}
        end
        if length(pxsa_list) is 0 then
            give back {ok: no, proxy: pxsa_proxy, upstream: nothing, message: "no upstreams configured"}
        end
        set pxsa_count to length(pxsa_list)
        set pxsa_start to pxsa_proxy.next_index mod pxsa_count
        if pxsa_start < 0 then
            set pxsa_start to 0
        end
        set pxsa_i to 0
        while pxsa_i < pxsa_count
            set pxsa_index to (pxsa_start + pxsa_i) mod pxsa_count
            set pxsa_candidate to pxsa_list[pxsa_index]
            if pxsa_candidate.active is yes and pxsa_candidate.healthy is yes then
                if number_in_list(pxsa_candidate.id, pxsa_excluded) is no then
                    set pxsa_proxy.next_index to (pxsa_index + 1) mod pxsa_count
                    give back {ok: yes, proxy: pxsa_proxy, upstream: pxsa_candidate, message: ""}
                end
            end
            set pxsa_i to pxsa_i + 1
        end
        give back {ok: no, proxy: pxsa_proxy, upstream: nothing, message: "no healthy upstreams"}
    end

    to record_health(pxrh_proxy, pxrh_id, pxrh_result)
        set pxrh_upstream to find_upstream(pxrh_proxy, pxrh_id)
        if pxrh_upstream is nothing then
            give back {ok: no, proxy: pxrh_proxy, upstream: nothing, changed: no, message: "unknown upstream: " + to_text(pxrh_id)}
        end
        set pxrh_status to 0
        set pxrh_latency to 0
        set pxrh_success to no
        if is_record(pxrh_result) then
            if is_number(pxrh_result.status) then
                set pxrh_status to pxrh_result.status
            end
            if is_number(pxrh_result.latency) then
                set pxrh_latency to pxrh_result.latency
            end
            if pxrh_result.ok is yes then
                set pxrh_success to yes
            else if pxrh_result.ok is no then
                set pxrh_success to no
            else if pxrh_result.healthy is yes then
                set pxrh_success to yes
            else if pxrh_result.healthy is no then
                set pxrh_success to no
            else if is_number(pxrh_result.status) then
                if pxrh_result.status >= 200 and pxrh_result.status < 400 then
                    set pxrh_success to yes
                end
            else
                set pxrh_success to yes
            end
        else if is_text(pxrh_result) then
            set pxrh_word to lowercase(trim(pxrh_result))
            if pxrh_word is "ok" or pxrh_word is "up" or pxrh_word is "healthy" or pxrh_word is "pass" then
                set pxrh_success to yes
            end
        end
        set pxrh_changed to no
        set pxrh_upstream.checks to pxrh_upstream.checks + 1
        set pxrh_upstream.last_status to pxrh_status
        set pxrh_upstream.last_latency to pxrh_latency
        set pxrh_upstream.last_checked to pxrh_proxy.clock
        set pxrh_proxy to bump_stat(pxrh_proxy, "health_checks", 1)
        if pxrh_success is yes then
            set pxrh_upstream.successes to pxrh_upstream.successes + 1
            set pxrh_upstream.failures to 0
            if pxrh_upstream.healthy is no and pxrh_upstream.successes >= pxrh_proxy.healthy_after then
                set pxrh_upstream.healthy to yes
                set pxrh_changed to yes
            end
        else
            set pxrh_upstream.failures to pxrh_upstream.failures + 1
            set pxrh_upstream.successes to 0
            set pxrh_upstream.failures_total to pxrh_upstream.failures_total + 1
            set pxrh_proxy to bump_stat(pxrh_proxy, "health_failures", 1)
            if pxrh_upstream.healthy is yes and pxrh_upstream.failures >= pxrh_proxy.unhealthy_after then
                set pxrh_upstream.healthy to no
                set pxrh_changed to yes
            end
        end
        set pxrh_proxy to replace_upstream(pxrh_proxy, pxrh_upstream)
        give back {ok: yes, proxy: pxrh_proxy, upstream: pxrh_upstream, changed: pxrh_changed, message: ""}
    end

    to health_check_target(pxhc_proxy, pxhc_upstream)
        set pxhc_path to pxhc_proxy.health_path
        if not is_text(pxhc_path) or pxhc_path is "" then
            set pxhc_path to DEFAULT_HEALTH_PATH
        end
        if not starts_with(pxhc_path, "/") then
            set pxhc_path to "/" + pxhc_path
        end
        set pxhc_target to join_paths(pxhc_upstream.base_path, pxhc_path)
        set pxhc_host to host_header(pxhc_upstream)
        set pxhc_url to pxhc_upstream.scheme + "://" + pxhc_host + pxhc_target
        set pxhc_method to pxhc_proxy.health_method
        if not is_text(pxhc_method) or trim(pxhc_method) is "" then
            set pxhc_method to "GET"
        end
        set pxhc_method to uppercase(trim(pxhc_method))
        set pxhc_headers to header_add([], "Host", pxhc_host)
        set pxhc_headers to header_add(pxhc_headers, "User-Agent", SERVER_NAME + "-health/" + SERVER_VERSION)
        give back {
            upstream: pxhc_upstream.id,
            url: pxhc_url,
            method: pxhc_method,
            path: pxhc_path,
            target: pxhc_target,
            headers: pxhc_headers
        }
    end

    to next_health_check(pxnh_proxy)
        set pxnh_list to pxnh_proxy.upstreams
        if not is_list(pxnh_list) then
            give back {ok: no, proxy: pxnh_proxy, check: nothing, message: "no upstreams configured"}
        end
        if length(pxnh_list) is 0 then
            give back {ok: no, proxy: pxnh_proxy, check: nothing, message: "no upstreams configured"}
        end
        set pxnh_count to length(pxnh_list)
        set pxnh_start to pxnh_proxy.health_index mod pxnh_count
        if pxnh_start < 0 then
            set pxnh_start to 0
        end
        set pxnh_i to 0
        while pxnh_i < pxnh_count
            set pxnh_index to (pxnh_start + pxnh_i) mod pxnh_count
            set pxnh_upstream to pxnh_list[pxnh_index]
            if pxnh_upstream.active is yes then
                set pxnh_proxy.health_index to (pxnh_index + 1) mod pxnh_count
                give back {ok: yes, proxy: pxnh_proxy, check: health_check_target(pxnh_proxy, pxnh_upstream), message: ""}
            end
            set pxnh_i to pxnh_i + 1
        end
        give back {ok: no, proxy: pxnh_proxy, check: nothing, message: "no active upstreams"}
    end

    to health_check_round(pxhrc_proxy)
        set pxhrc_checks to []
        set pxhrc_proxy_state to pxhrc_proxy
        set pxhrc_count to length(pxhrc_proxy_state.upstreams)
        set pxhrc_i to 0
        while pxhrc_i < pxhrc_count
            set pxhrc_next to next_health_check(pxhrc_proxy_state)
            set pxhrc_proxy_state to pxhrc_next.proxy
            if pxhrc_next.ok is yes then
                set pxhrc_checks to push(pxhrc_checks, pxhrc_next.check)
            end
            set pxhrc_i to pxhrc_i + 1
        end
        give back {ok: yes, proxy: pxhrc_proxy_state, checks: pxhrc_checks, message: ""}
    end

    to tick(pxtk_proxy, pxtk_seconds)
        set pxtk_delta to pxtk_seconds
        if not is_number(pxtk_delta) or pxtk_delta < 0 then
            set pxtk_delta to 0
        end
        set pxtk_proxy.clock to pxtk_proxy.clock + pxtk_delta
        set pxtk_interval to pxtk_proxy.check_interval
        if not is_number(pxtk_interval) or pxtk_interval < 0 then
            set pxtk_interval to 0
        end
        set pxtk_checks to []
        set pxtk_upstreams to []
        if is_list(pxtk_proxy.upstreams) then
            for each pxtk_upstream in pxtk_proxy.upstreams
                if pxtk_upstream.active is yes and pxtk_upstream.next_check <= pxtk_proxy.clock then
                    set pxtk_checks to push(pxtk_checks, health_check_target(pxtk_proxy, pxtk_upstream))
                    set pxtk_upstream.next_check to pxtk_proxy.clock + pxtk_interval
                end
                set pxtk_upstreams to push(pxtk_upstreams, pxtk_upstream)
            end
        end
        set pxtk_proxy.upstreams to pxtk_upstreams
        give back {ok: yes, proxy: pxtk_proxy, checks: pxtk_checks, message: ""}
    end

    // ---- routing and forwarding --------------------------------------------

    to is_hop_header(pxhp_name, pxhp_keep_upgrade)
        set pxhp_n to lowercase(trim(pxhp_name))
        if pxhp_keep_upgrade is yes then
            if pxhp_n is "connection" or pxhp_n is "upgrade" then
                give back no
            end
        end
        if pxhp_n is "connection" or pxhp_n is "keep-alive" or pxhp_n is "proxy-authenticate" or pxhp_n is "proxy-authorization" then
            give back yes
        end
        if pxhp_n is "te" or pxhp_n is "trailer" or pxhp_n is "transfer-encoding" or pxhp_n is "upgrade" then
            give back yes
        end
        give back no
    end

    to build_forward(pxbf_proxy, pxbf_request, pxbf_upstream)
        if not is_record(pxbf_request) then
            give back {ok: no, proxy: pxbf_proxy, upstream: nothing, forwarded: nothing, action: "reject", response: text_response(400, "Bad Request\n", ""), message: "request is not an object"}
        end
        set pxbf_ws to is_websocket_upgrade(pxbf_request)
        set pxbf_method to pxbf_request.method
        if not is_text(pxbf_method) then
            set pxbf_method to "GET"
        end
        set pxbf_path to pxbf_request.path
        if not is_text(pxbf_path) or pxbf_path is "" then
            set pxbf_path to "/"
        end
        set pxbf_query to pxbf_request.query
        if not is_text(pxbf_query) then
            set pxbf_query to ""
        end
        set pxbf_target to join_paths(pxbf_upstream.base_path, pxbf_path)
        if pxbf_query is not "" then
            set pxbf_target to pxbf_target + "?" + pxbf_query
        end
        set pxbf_headers to []
        set pxbf_original_host to header_get(pxbf_request.headers, "host")
        set pxbf_connection_tokens to header_tokens(pxbf_request.headers, "connection")
        if is_list(pxbf_request.headers) then
            for each pxbf_header in pxbf_request.headers
                set pxbf_skip to is_hop_header(pxbf_header.name, pxbf_ws)
                if pxbf_skip is no then
                    if named_by_connection(pxbf_connection_tokens, pxbf_header.name) is yes then
                        set pxbf_skip to yes
                    end
                end
                if pxbf_skip is no then
                    set pxbf_headers to push(pxbf_headers, {name: pxbf_header.name, value: pxbf_header.value})
                end
            end
        end
        set pxbf_headers to header_set(pxbf_headers, "Host", host_header(pxbf_upstream))
        if pxbf_original_host is not nothing then
            set pxbf_headers to header_set(pxbf_headers, "X-Forwarded-Host", pxbf_original_host)
        end
        if is_text(pxbf_request.client) then
            if trim(pxbf_request.client) is not "" then
                set pxbf_client to trim(pxbf_request.client)
                set pxbf_existing_forwarded to header_get(pxbf_request.headers, "x-forwarded-for")
                if is_text(pxbf_existing_forwarded) then
                    if trim(pxbf_existing_forwarded) is not "" then
                        set pxbf_client to trim(pxbf_existing_forwarded) + ", " + pxbf_client
                    end
                end
                set pxbf_headers to header_set(pxbf_headers, "X-Forwarded-For", pxbf_client)
            end
        end
        if pxbf_ws is yes then
            set pxbf_headers to header_set(pxbf_headers, "Connection", "Upgrade")
            set pxbf_headers to header_set(pxbf_headers, "Upgrade", "websocket")
        else
            set pxbf_headers to header_set(pxbf_headers, "Connection", "close")
        end
        set pxbf_headers to header_set(pxbf_headers, "Content-Length", to_text(byte_length(pxbf_request.body)))
        set pxbf_forwarded to {
            method: pxbf_method,
            target: pxbf_target,
            path: pxbf_path,
            query: pxbf_query,
            version: pxbf_request.version,
            headers: pxbf_headers,
            body: pxbf_request.body,
            params: [],
            client: pxbf_request.client
        }
        set pxbf_proxy to bump_stat(pxbf_proxy, "requests", 1)
        if pxbf_ws is yes then
            give back {ok: yes, proxy: pxbf_proxy, upstream: pxbf_upstream, forwarded: pxbf_forwarded, action: "websocket", response: nothing, message: ""}
        end
        set pxbf_upstream.requests to pxbf_upstream.requests + 1
        set pxbf_proxy to replace_upstream(pxbf_proxy, pxbf_upstream)
        set pxbf_proxy to bump_stat(pxbf_proxy, "proxied", 1)
        give back {ok: yes, proxy: pxbf_proxy, upstream: pxbf_upstream, forwarded: pxbf_forwarded, action: "forward", response: nothing, message: ""}
    end

    to prepare_forward(pxpf_proxy, pxpf_request)
        if not is_record(pxpf_request) then
            give back {ok: no, proxy: pxpf_proxy, upstream: nothing, forwarded: nothing, action: "reject", response: text_response(400, "Bad Request\n", ""), message: "request is not an object"}
        end
        set pxpf_selected to select_upstream(pxpf_proxy)
        set pxpf_proxy to pxpf_selected.proxy
        if pxpf_selected.ok is no then
            set pxpf_proxy to bump_stat(pxpf_proxy, "rejected", 1)
            give back {ok: no, proxy: pxpf_proxy, upstream: nothing, forwarded: nothing, action: "reject", response: text_response(503, "Service Unavailable\n", ""), message: pxpf_selected.message}
        end
        give back build_forward(pxpf_proxy, pxpf_request, pxpf_selected.upstream)
    end

    to prepare_forward_avoiding(pxpfa_proxy, pxpfa_request, pxpfa_excluded)
        if not is_record(pxpfa_request) then
            give back {ok: no, proxy: pxpfa_proxy, upstream: nothing, forwarded: nothing, action: "reject", response: text_response(400, "Bad Request\n", ""), message: "request is not an object"}
        end
        set pxpfa_selected to select_upstream_avoiding(pxpfa_proxy, pxpfa_excluded)
        set pxpfa_proxy to pxpfa_selected.proxy
        if pxpfa_selected.ok is no then
            set pxpfa_proxy to bump_stat(pxpfa_proxy, "rejected", 1)
            give back {ok: no, proxy: pxpfa_proxy, upstream: nothing, forwarded: nothing, action: "reject", response: text_response(503, "Service Unavailable\n", ""), message: pxpfa_selected.message}
        end
        give back build_forward(pxpfa_proxy, pxpfa_request, pxpfa_selected.upstream)
    end

    to forward_with_failover(pxfw_proxy, pxfw_request, pxfw_failures)
        set pxfw_excluded to []
        set pxfw_attempts to 0
        if is_list(pxfw_failures) then
            for each pxfw_failure in pxfw_failures
                set pxfw_selected to select_upstream_avoiding(pxfw_proxy, pxfw_excluded)
                set pxfw_proxy to pxfw_selected.proxy
                if pxfw_selected.ok is yes then
                    set pxfw_id to pxfw_selected.upstream.id
                    set pxfw_status to 0
                    if is_number(pxfw_failure) then
                        set pxfw_status to pxfw_failure
                    else if is_record(pxfw_failure) then
                        if is_number(pxfw_failure.status) then
                            set pxfw_status to pxfw_failure.status
                        end
                    end
                    set pxfw_recorded to record_health(pxfw_proxy, pxfw_id, {ok: no, status: pxfw_status})
                    set pxfw_proxy to pxfw_recorded.proxy
                    set pxfw_excluded to push(pxfw_excluded, pxfw_id)
                    set pxfw_proxy to bump_stat(pxfw_proxy, "retries", 1)
                    set pxfw_attempts to pxfw_attempts + 1
                end
            end
        end
        set pxfw_handled to nothing
        if length(pxfw_excluded) > 0 then
            set pxfw_handled to prepare_forward_avoiding(pxfw_proxy, pxfw_request, pxfw_excluded)
        else
            set pxfw_handled to prepare_forward(pxfw_proxy, pxfw_request)
        end
        if pxfw_handled.ok is yes and length(pxfw_excluded) > 0 then
            set pxfw_handled.proxy to bump_stat(pxfw_handled.proxy, "failovers", length(pxfw_excluded))
        end
        set pxfw_handled.attempts to pxfw_attempts
        set pxfw_handled.failed to pxfw_excluded
        give back pxfw_handled
    end

    to handle_request(pxhrq_proxy, pxhrq_request)
        give back prepare_forward(pxhrq_proxy, pxhrq_request)
    end

    // ---- WebSocket tunnels --------------------------------------------------

    to find_tunnel(pxtn_proxy, pxtn_id)
        if not is_record(pxtn_proxy) then
            give back nothing
        end
        if not is_list(pxtn_proxy.tunnels) then
            give back nothing
        end
        for each pxtn_tunnel in pxtn_proxy.tunnels
            if pxtn_tunnel.id is pxtn_id then
                give back pxtn_tunnel
            end
        end
        give back nothing
    end

    to replace_tunnel(pxtu_proxy, pxtu_id, pxtu_tunnel)
        set pxtu_list to []
        if is_list(pxtu_proxy.tunnels) then
            for each pxtu_entry in pxtu_proxy.tunnels
                if pxtu_entry.id is pxtu_id then
                    set pxtu_list to push(pxtu_list, pxtu_tunnel)
                else
                    set pxtu_list to push(pxtu_list, pxtu_entry)
                end
            end
        end
        set pxtu_proxy.tunnels to pxtu_list
        give back pxtu_proxy
    end

    to websocket_upgrade(wsu_proxy, wsu_client, wsu_request)
        set wsu_handshake to websocket_handshake(wsu_request)
        if wsu_handshake.ok is no then
            set wsu_proxy to bump_stat(wsu_proxy, "rejected", 1)
            give back {ok: no, proxy: wsu_proxy, tunnel: nothing, response: wsu_handshake.response, message: wsu_handshake.message}
        end
        set wsu_selected to select_upstream(wsu_proxy)
        set wsu_proxy to wsu_selected.proxy
        if wsu_selected.ok is no then
            set wsu_proxy to bump_stat(wsu_proxy, "rejected", 1)
            give back {ok: no, proxy: wsu_proxy, tunnel: nothing, response: text_response(503, "Service Unavailable\n", ""), message: wsu_selected.message}
        end
        set wsu_upstream to wsu_selected.upstream
        set wsu_path to wsu_request.path
        if not is_text(wsu_path) or wsu_path is "" then
            set wsu_path to "/"
        end
        set wsu_query to wsu_request.query
        if not is_text(wsu_query) then
            set wsu_query to ""
        end
        set wsu_target to join_paths(wsu_upstream.base_path, wsu_path)
        if wsu_query is not "" then
            set wsu_target to wsu_target + "?" + wsu_query
        end
        set wsu_tunnel to {
            id: wsu_proxy.next_tunnel,
            client: wsu_client,
            upstream: wsu_upstream.id,
            target: wsu_target,
            state: "open",
            closing_reason: "",
            client_buffer: [],
            upstream_buffer: [],
            to_client: [],
            to_upstream: [],
            client_frames: 0,
            upstream_frames: 0,
            bytes_client: 0,
            bytes_upstream: 0
        }
        set wsu_proxy.tunnels to push(wsu_proxy.tunnels, wsu_tunnel)
        set wsu_proxy.next_tunnel to wsu_proxy.next_tunnel + 1
        set wsu_upstream.requests to wsu_upstream.requests + 1
        set wsu_proxy to replace_upstream(wsu_proxy, wsu_upstream)
        set wsu_proxy to bump_stat(wsu_proxy, "ws_upgrades", 1)
        give back {ok: yes, proxy: wsu_proxy, tunnel: wsu_tunnel, response: wsu_handshake.response, message: ""}
    end

    to tunnel_feed(pxtf_proxy, pxtf_id, pxtf_side, pxtf_data)
        set pxtf_tunnel to find_tunnel(pxtf_proxy, pxtf_id)
        if pxtf_tunnel is nothing then
            give back {ok: no, proxy: pxtf_proxy, tunnel: nothing, frames: [], errors: ["unknown tunnel: " + to_text(pxtf_id)], message: "unknown tunnel: " + to_text(pxtf_id)}
        end
        if pxtf_tunnel.state is not "open" then
            set pxtf_reason to pxtf_tunnel.closing_reason
            if not is_text(pxtf_reason) or pxtf_reason is "" then
                set pxtf_reason to "tunnel is closed"
            end
            give back {ok: no, proxy: pxtf_proxy, tunnel: pxtf_tunnel, frames: [], errors: [pxtf_reason], message: pxtf_reason}
        end
        set pxtf_dir to lowercase(to_text(pxtf_side))
        if pxtf_dir is not "client" and pxtf_dir is not "upstream" then
            give back {ok: no, proxy: pxtf_proxy, tunnel: pxtf_tunnel, frames: [], errors: ["side must be client or upstream"], message: "side must be client or upstream"}
        end
        set pxtf_bytes to pxtf_data
        if is_text(pxtf_bytes) then
            set pxtf_bytes to bytes_from_text(pxtf_bytes)
        end
        if not is_list(pxtf_bytes) then
            give back {ok: no, proxy: pxtf_proxy, tunnel: pxtf_tunnel, frames: [], errors: ["data must be text or a byte list"], message: "data must be text or a byte list"}
        end
        if pxtf_dir is "client" then
            set pxtf_buffer to pxtf_tunnel.client_buffer
            set pxtf_buffer to list_concat(pxtf_buffer, pxtf_bytes)
            set pxtf_tunnel.client_buffer to pxtf_buffer
        else
            set pxtf_buffer to pxtf_tunnel.upstream_buffer
            set pxtf_buffer to list_concat(pxtf_buffer, pxtf_bytes)
            set pxtf_tunnel.upstream_buffer to pxtf_buffer
        end
        if length(pxtf_buffer) > pxtf_proxy.max_input then
            set pxtf_tunnel.state to "closing"
            set pxtf_tunnel.closing_reason to "input buffer limit exceeded"
            set pxtf_buffer to []
            if pxtf_dir is "client" then
                set pxtf_tunnel.client_buffer to []
            else
                set pxtf_tunnel.upstream_buffer to []
            end
            set pxtf_proxy to replace_tunnel(pxtf_proxy, pxtf_id, pxtf_tunnel)
            give back {ok: no, proxy: pxtf_proxy, tunnel: pxtf_tunnel, frames: [], errors: ["input buffer limit exceeded"], message: "input buffer limit exceeded"}
        end
        set pxtf_frames to []
        set pxtf_errors to []
        while length(pxtf_buffer) > 0
            set pxtf_parsed to parse_frame(pxtf_buffer, pxtf_proxy.max_frame)
            if pxtf_parsed.need_more is yes then
                break
            end
            if pxtf_parsed.ok is no then
                set pxtf_errors to push(pxtf_errors, pxtf_parsed.message)
                set pxtf_tunnel.state to "closing"
                set pxtf_tunnel.closing_reason to pxtf_parsed.message
                set pxtf_buffer to []
                break
            end
            set pxtf_consumed to pxtf_parsed.consumed
            if pxtf_consumed <= 0 then
                break
            end
            set pxtf_rawframe to take(pxtf_buffer, pxtf_consumed)
            set pxtf_valid to yes
            if pxtf_dir is "client" and pxtf_parsed.frame.masked is no then
                set pxtf_valid to no
                set pxtf_errors to push(pxtf_errors, "client frames must be masked")
            end
            if pxtf_dir is "upstream" and pxtf_parsed.frame.masked is yes then
                set pxtf_valid to no
                set pxtf_errors to push(pxtf_errors, "upstream frames must not be masked")
            end
            if pxtf_valid is no then
                set pxtf_tunnel.state to "closing"
                set pxtf_tunnel.closing_reason to pxtf_errors[length(pxtf_errors) - 1]
                set pxtf_buffer to []
                break
            end
            if pxtf_dir is "client" then
                set pxtf_tunnel.to_upstream to list_concat(pxtf_tunnel.to_upstream, pxtf_rawframe)
                set pxtf_tunnel.client_frames to pxtf_tunnel.client_frames + 1
                set pxtf_tunnel.bytes_client to pxtf_tunnel.bytes_client + pxtf_consumed
            else
                set pxtf_tunnel.to_client to list_concat(pxtf_tunnel.to_client, pxtf_rawframe)
                set pxtf_tunnel.upstream_frames to pxtf_tunnel.upstream_frames + 1
                set pxtf_tunnel.bytes_upstream to pxtf_tunnel.bytes_upstream + pxtf_consumed
            end
            set pxtf_frames to push(pxtf_frames, pxtf_parsed.frame)
            set pxtf_proxy to bump_stat(pxtf_proxy, "ws_frames", 1)
            set pxtf_proxy to bump_stat(pxtf_proxy, "bytes_relayed", pxtf_consumed)
            if pxtf_parsed.frame.opcode is 8 then
                set pxtf_tunnel.state to "closing"
                set pxtf_tunnel.closing_reason to "close frame received"
                set pxtf_buffer to []
                break
            end
            set pxtf_buffer to skip(pxtf_buffer, pxtf_consumed)
        end
        if pxtf_dir is "client" then
            set pxtf_tunnel.client_buffer to pxtf_buffer
        else
            set pxtf_tunnel.upstream_buffer to pxtf_buffer
        end
        set pxtf_proxy to replace_tunnel(pxtf_proxy, pxtf_id, pxtf_tunnel)
        give back {ok: yes, proxy: pxtf_proxy, tunnel: pxtf_tunnel, frames: pxtf_frames, errors: pxtf_errors, message: ""}
    end

    to tunnel_take(pxtt_proxy, pxtt_id, pxtt_side)
        set pxtt_tunnel to find_tunnel(pxtt_proxy, pxtt_id)
        if pxtt_tunnel is nothing then
            give back {ok: no, proxy: pxtt_proxy, tunnel: nothing, data: [], message: "unknown tunnel: " + to_text(pxtt_id)}
        end
        set pxtt_dir to lowercase(to_text(pxtt_side))
        if pxtt_dir is "upstream" then
            set pxtt_data to pxtt_tunnel.to_upstream
            set pxtt_tunnel.to_upstream to []
        else if pxtt_dir is "client" then
            set pxtt_data to pxtt_tunnel.to_client
            set pxtt_tunnel.to_client to []
        else
            give back {ok: no, proxy: pxtt_proxy, tunnel: pxtt_tunnel, data: [], message: "side must be client or upstream"}
        end
        set pxtt_proxy to replace_tunnel(pxtt_proxy, pxtt_id, pxtt_tunnel)
        give back {ok: yes, proxy: pxtt_proxy, tunnel: pxtt_tunnel, data: pxtt_data, message: ""}
    end

    to close_tunnel(pxtc_proxy, pxtc_id)
        set pxtc_tunnel to find_tunnel(pxtc_proxy, pxtc_id)
        if pxtc_tunnel is nothing then
            give back {ok: no, proxy: pxtc_proxy, tunnel: nothing, message: "unknown tunnel: " + to_text(pxtc_id)}
        end
        set pxtc_list to []
        for each pxtc_entry in pxtc_proxy.tunnels
            if pxtc_entry.id is not pxtc_id then
                set pxtc_list to push(pxtc_list, pxtc_entry)
            end
        end
        set pxtc_proxy.tunnels to pxtc_list
        set pxtc_proxy to bump_stat(pxtc_proxy, "tunnels_closed", 1)
        give back {ok: yes, proxy: pxtc_proxy, tunnel: pxtc_tunnel, message: ""}
    end

    // ---- deterministic event loop ------------------------------------------

    to event_request(pxer_event)
        if is_record(pxer_event.request) then
            give back pxer_event.request
        end
        set pxer_target to pxer_event.target
        if not is_text(pxer_target) or pxer_target is "" then
            set pxer_target to "/"
        end
        set pxer_parsed to parse_target(pxer_target)
        set pxer_method to pxer_event.method
        if not is_text(pxer_method) then
            set pxer_method to "GET"
        end
        set pxer_headers to []
        if is_list(pxer_event.headers) then
            set pxer_headers to pxer_event.headers
        end
        set pxer_body to ""
        if is_text(pxer_event.body) then
            set pxer_body to pxer_event.body
        end
        set pxer_client to pxer_event.client
        give back {
            method: uppercase(pxer_method),
            target: pxer_parsed.target,
            path: pxer_parsed.path,
            query: pxer_parsed.query,
            query_params: parse_query(pxer_parsed.query),
            version: "HTTP/1.1",
            headers: pxer_headers,
            body: pxer_body,
            params: [],
            client: pxer_client
        }
    end

    to dispatch_event(pxde_proxy, pxde_event)
        set pxde_empty to {ok: no, proxy: pxde_proxy, transcript: [], errors: ["event is not an object"], message: "event is not an object"}
        if not is_record(pxde_event) then
            give back pxde_empty
        end
        if not is_text(pxde_event.kind) then
            give back {ok: no, proxy: pxde_proxy, transcript: [], errors: ["event has no kind"], message: "event has no kind"}
        end
        set pxde_kind to lowercase(pxde_event.kind)
        if pxde_kind is "upstream" or pxde_kind is "add_upstream" then
            set pxde_added to add_upstream(pxde_proxy, pxde_event.url)
            set pxde_record to {kind: "upstream", ok: pxde_added.ok, id: nothing, url: pxde_event.url, message: pxde_added.message}
            if pxde_added.upstream is not nothing then
                set pxde_record.id to pxde_added.upstream.id
            end
            give back {ok: pxde_added.ok, proxy: pxde_added.proxy, transcript: [pxde_record], errors: [], message: pxde_added.message}
        end
        if pxde_kind is "remove_upstream" then
            set pxde_removed to remove_upstream(pxde_proxy, pxde_event.id)
            give back {ok: pxde_removed.ok, proxy: pxde_removed.proxy, transcript: [{kind: "remove_upstream", ok: pxde_removed.ok, id: pxde_event.id, message: pxde_removed.message}], errors: [], message: pxde_removed.message}
        end
        if pxde_kind is "activate" or pxde_kind is "deactivate" then
            set pxde_active to yes
            if pxde_kind is "deactivate" then
                set pxde_active to no
            end
            set pxde_toggled to set_upstream_active(pxde_proxy, pxde_event.id, pxde_active)
            set pxde_record to {kind: pxde_kind, ok: pxde_toggled.ok, id: pxde_event.id, active: nothing, message: pxde_toggled.message}
            if pxde_toggled.upstream is not nothing then
                set pxde_record.active to pxde_toggled.upstream.active
            end
            give back {ok: pxde_toggled.ok, proxy: pxde_toggled.proxy, transcript: [pxde_record], errors: [], message: pxde_toggled.message}
        end
        if pxde_kind is "reset_health" then
            set pxde_reset to reset_upstream_health(pxde_proxy, pxde_event.id)
            give back {ok: pxde_reset.ok, proxy: pxde_reset.proxy, transcript: [{kind: "reset_health", ok: pxde_reset.ok, id: pxde_event.id, message: pxde_reset.message}], errors: [], message: pxde_reset.message}
        end
        if pxde_kind is "stats" then
            give back {ok: yes, proxy: pxde_proxy, transcript: [{kind: "stats", stats: pxde_proxy.stats}], errors: [], message: ""}
        end
        if pxde_kind is "health" then
            set pxde_health to record_health(pxde_proxy, pxde_event.id, pxde_event)
            set pxde_record to {kind: "health", ok: pxde_health.ok, id: pxde_event.id, healthy: nothing, changed: pxde_health.changed, message: pxde_health.message}
            if pxde_health.upstream is not nothing then
                set pxde_record.healthy to pxde_health.upstream.healthy
            end
            give back {ok: pxde_health.ok, proxy: pxde_health.proxy, transcript: [pxde_record], errors: [], message: pxde_health.message}
        end
        if pxde_kind is "health_check" or pxde_kind is "next_health_check" then
            set pxde_check to next_health_check(pxde_proxy)
            set pxde_record to {kind: "health_check", ok: pxde_check.ok, check: pxde_check.check, message: pxde_check.message}
            give back {ok: pxde_check.ok, proxy: pxde_check.proxy, transcript: [pxde_record], errors: [], message: pxde_check.message}
        end
        if pxde_kind is "health_check_round" or pxde_kind is "health_round" then
            set pxde_round to health_check_round(pxde_proxy)
            give back {ok: pxde_round.ok, proxy: pxde_round.proxy, transcript: [{kind: "health_check_round", ok: pxde_round.ok, checks: pxde_round.checks, message: pxde_round.message}], errors: [], message: pxde_round.message}
        end
        if pxde_kind is "tick" then
            set pxde_seconds to 0
            if is_number(pxde_event.seconds) then
                set pxde_seconds to pxde_event.seconds
            else if is_number(pxde_event.delta) then
                set pxde_seconds to pxde_event.delta
            end
            set pxde_tick to tick(pxde_proxy, pxde_seconds)
            give back {ok: yes, proxy: pxde_tick.proxy, transcript: [{kind: "tick", clock: pxde_tick.proxy.clock, checks: pxde_tick.checks}], errors: [], message: ""}
        end
        if pxde_kind is "request" then
            set pxde_request to event_request(pxde_event)
            set pxde_handled to handle_request(pxde_proxy, pxde_request)
            set pxde_status to 0
            if is_record(pxde_handled.response) then
                set pxde_status to pxde_handled.response.status
            end
            set pxde_upstream to nothing
            if pxde_handled.upstream is not nothing then
                set pxde_upstream to pxde_handled.upstream.id
            end
            set pxde_target to nothing
            if is_record(pxde_handled.forwarded) then
                set pxde_target to pxde_handled.forwarded.target
            end
            give back {ok: pxde_handled.ok, proxy: pxde_handled.proxy, transcript: [{kind: "request", ok: pxde_handled.ok, action: pxde_handled.action, upstream: pxde_upstream, target: pxde_target, status: pxde_status, message: pxde_handled.message}], errors: [], message: pxde_handled.message}
        end
        if pxde_kind is "ws_upgrade" then
            set pxde_request to event_request(pxde_event)
            set pxde_client to pxde_event.client
            if pxde_client is nothing then
                set pxde_client to 1
            end
            set pxde_upgraded to websocket_upgrade(pxde_proxy, pxde_client, pxde_request)
            set pxde_status to 0
            set pxde_accept to nothing
            if is_record(pxde_upgraded.response) then
                set pxde_status to pxde_upgraded.response.status
                set pxde_accept to header_get(pxde_upgraded.response.headers, "Sec-WebSocket-Accept")
            end
            set pxde_tunnel_id to nothing
            if pxde_upgraded.tunnel is not nothing then
                set pxde_tunnel_id to pxde_upgraded.tunnel.id
            end
            give back {ok: pxde_upgraded.ok, proxy: pxde_upgraded.proxy, transcript: [{kind: "ws_upgrade", ok: pxde_upgraded.ok, tunnel: pxde_tunnel_id, status: pxde_status, accept: pxde_accept, message: pxde_upgraded.message}], errors: [], message: pxde_upgraded.message}
        end
        if pxde_kind is "ws_data" then
            set pxde_fed to tunnel_feed(pxde_proxy, pxde_event.tunnel, pxde_event.side, pxde_event.data)
            set pxde_opcodes to []
            for each pxde_frame in pxde_fed.frames
                set pxde_opcodes to push(pxde_opcodes, pxde_frame.opcode)
            end
            give back {ok: pxde_fed.ok, proxy: pxde_fed.proxy, transcript: [{kind: "ws_data", ok: pxde_fed.ok, tunnel: pxde_event.tunnel, side: pxde_event.side, frames: length(pxde_fed.frames), opcodes: pxde_opcodes, errors: pxde_fed.errors, message: pxde_fed.message}], errors: pxde_fed.errors, message: pxde_fed.message}
        end
        if pxde_kind is "ws_frame" then
            set pxwf_opcode to pxde_event.opcode
            if not is_number(pxwf_opcode) then
                set pxwf_opcode to 1
            end
            set pxwf_payload to pxde_event.payload
            if is_text(pxwf_payload) then
                set pxwf_payload to bytes_from_text(pxwf_payload)
            end
            if not is_list(pxwf_payload) then
                set pxwf_payload to []
            end
            set pxwf_fin to yes
            if pxde_event.fin is no then
                set pxwf_fin to no
            end
            set pxwf_mask to nothing
            if lowercase(to_text(pxde_event.side)) is "client" then
                set pxwf_mask to [1, 2, 3, 4]
                if is_list(pxde_event.mask) then
                    set pxwf_mask to pxde_event.mask
                end
            end
            set pxwf_bytes to encode_frame(pxwf_opcode, pxwf_payload, pxwf_fin, pxwf_mask)
            set pxde_fed to tunnel_feed(pxde_proxy, pxde_event.tunnel, pxde_event.side, pxwf_bytes)
            set pxde_opcodes to []
            for each pxde_frame in pxde_fed.frames
                set pxde_opcodes to push(pxde_opcodes, pxde_frame.opcode)
            end
            give back {ok: pxde_fed.ok, proxy: pxde_fed.proxy, transcript: [{kind: "ws_frame", ok: pxde_fed.ok, tunnel: pxde_event.tunnel, side: pxde_event.side, frames: length(pxde_fed.frames), opcodes: pxde_opcodes, errors: pxde_fed.errors, message: pxde_fed.message}], errors: pxde_fed.errors, message: pxde_fed.message}
        end
        if pxde_kind is "ws_take" then
            set pxde_taken to tunnel_take(pxde_proxy, pxde_event.tunnel, pxde_event.side)
            give back {ok: pxde_taken.ok, proxy: pxde_taken.proxy, transcript: [{kind: "ws_take", ok: pxde_taken.ok, tunnel: pxde_event.tunnel, side: pxde_event.side, bytes: length(pxde_taken.data), data: pxde_taken.data, message: pxde_taken.message}], errors: [], message: pxde_taken.message}
        end
        if pxde_kind is "ws_close" then
            set pxde_closed to close_tunnel(pxde_proxy, pxde_event.tunnel)
            give back {ok: pxde_closed.ok, proxy: pxde_closed.proxy, transcript: [{kind: "ws_close", ok: pxde_closed.ok, tunnel: pxde_event.tunnel, message: pxde_closed.message}], errors: [], message: pxde_closed.message}
        end
        give back {ok: no, proxy: pxde_proxy, transcript: [], errors: ["unknown event kind: " + pxde_kind], message: "unknown event kind: " + pxde_kind}
    end

    to run_events(pxre_proxy, pxre_events)
        set pxre_state to pxre_proxy
        set pxre_transcript to []
        set pxre_errors to []
        set pxre_processed to 0
        if not is_list(pxre_events) then
            give back {ok: no, proxy: pxre_state, processed: 0, transcript: [], errors: ["events are not a list"]}
        end
        for each pxre_event in pxre_events
            set pxre_result to dispatch_event(pxre_state, pxre_event)
            set pxre_state to pxre_result.proxy
            set pxre_processed to pxre_processed + 1
            if pxre_result.ok is no and length(pxre_result.errors) is 0 then
                set pxre_errors to push(pxre_errors, pxre_result.message)
            end
            for each pxre_problem in pxre_result.errors
                set pxre_errors to push(pxre_errors, pxre_problem)
            end
            for each pxre_record in pxre_result.transcript
                set pxre_transcript to push(pxre_transcript, pxre_record)
            end
        end
        give back {ok: length(pxre_errors) is 0, proxy: pxre_state, processed: pxre_processed, transcript: pxre_transcript, errors: pxre_errors}
    end

    // ---- configuration ------------------------------------------------------

    to apply_config(pxcf_proxy, pxcf_config)
        if not is_record(pxcf_config) then
            give back {ok: no, proxy: pxcf_proxy, message: "configuration must be an object"}
        end
        set pxcf_proxy_state to pxcf_proxy
        if is_text(pxcf_config.health_path) then
            set pxcf_health_path to trim(pxcf_config.health_path)
            if pxcf_health_path is "" then
                set pxcf_health_path to DEFAULT_HEALTH_PATH
            end
            set pxcf_proxy_state.health_path to pxcf_health_path
        end
        if is_text(pxcf_config.health_method) then
            set pxcf_health_method to uppercase(trim(pxcf_config.health_method))
            if pxcf_health_method is "" then
                set pxcf_health_method to "GET"
            end
            set pxcf_proxy_state.health_method to pxcf_health_method
        end
        if is_number(pxcf_config.healthy_after) then
            set pxcf_proxy_state.healthy_after to positive_count(pxcf_config.healthy_after, 2)
        end
        if is_number(pxcf_config.unhealthy_after) then
            set pxcf_proxy_state.unhealthy_after to positive_count(pxcf_config.unhealthy_after, 3)
        end
        if is_number(pxcf_config.check_interval) then
            set pxcf_proxy_state.check_interval to non_negative_number(pxcf_config.check_interval, 30)
        end
        if is_number(pxcf_config.max_frame) then
            set pxcf_proxy_state.max_frame to positive_count(pxcf_config.max_frame, DEFAULT_MAX_FRAME)
        end
        if is_number(pxcf_config.max_input) then
            set pxcf_proxy_state.max_input to positive_count(pxcf_config.max_input, DEFAULT_MAX_INPUT)
        end
        if is_number(pxcf_config.max_inflight) then
            set pxcf_proxy_state.max_inflight to positive_count(pxcf_config.max_inflight, DEFAULT_MAX_INFLIGHT)
        end
        if is_number(pxcf_config.queue_limit) then
            set pxcf_proxy_state.queue_limit to non_negative_number(pxcf_config.queue_limit, DEFAULT_QUEUE_LIMIT)
        end
        if is_number(pxcf_config.retry_limit) then
            set pxcf_proxy_state.retry_limit to non_negative_number(pxcf_config.retry_limit, 0)
        end
        if is_number(pxcf_config.retry_backoff) then
            set pxcf_proxy_state.retry_backoff to non_negative_number(pxcf_config.retry_backoff, 0)
        end
        if is_text(pxcf_config.state_path) then
            set pxcf_proxy_state.state_path to pxcf_config.state_path
        end
        if is_text(pxcf_config.journal_path) then
            set pxcf_proxy_state.journal_path to pxcf_config.journal_path
        end
        if pxcf_proxy_state.max_frame > pxcf_proxy_state.max_input then
            set pxcf_proxy_state.max_frame to pxcf_proxy_state.max_input
        end
        if is_list(pxcf_config.upstreams) then
            for each pxcf_item in pxcf_config.upstreams
                set pxcf_url to pxcf_item
                if is_record(pxcf_item) then
                    set pxcf_url to pxcf_item.url
                end
                set pxcf_added to add_upstream(pxcf_proxy_state, pxcf_url)
                if pxcf_added.ok is no then
                    give back {ok: no, proxy: pxcf_proxy_state, message: pxcf_added.message}
                end
                set pxcf_proxy_state to pxcf_added.proxy
            end
        end
        while length(pxcf_proxy_state.waiting) > 0 and length(pxcf_proxy_state.inflight) < pxcf_proxy_state.max_inflight
            set pxcf_promoted_ticket to pxcf_proxy_state.waiting[0]
            set pxcf_promoted_ticket.state to "inflight"
            set pxcf_proxy_state.waiting to skip(pxcf_proxy_state.waiting, 1)
            set pxcf_proxy_state.inflight to push(pxcf_proxy_state.inflight, pxcf_promoted_ticket)
        end
        give back {ok: yes, proxy: pxcf_proxy_state, message: ""}
    end

    to proxy_from_config(pxpc_config)
        set pxpc_created to new_proxy(0)
        give back apply_config(pxpc_created, pxpc_config)
    end

    // ---- persistence -------------------------------------------------------

    to remove_quiet(pxrq_path)
        if not is_text(pxrq_path) then
            give back no
        end
        try
            if files.exists(pxrq_path) is yes then
                files.delete(pxrq_path)
            end
        catch error of Error pxrq_problem
            give back no
        end
        give back yes
    end

    to snapshot_upstream(pxsu_upstream)
        give back {
            id: pxsu_upstream.id,
            url: pxsu_upstream.url,
            active: pxsu_upstream.active,
            healthy: pxsu_upstream.healthy,
            successes: pxsu_upstream.successes,
            failures: pxsu_upstream.failures,
            checks: pxsu_upstream.checks,
            requests: pxsu_upstream.requests,
            failures_total: pxsu_upstream.failures_total,
            last_status: pxsu_upstream.last_status,
            last_latency: pxsu_upstream.last_latency,
            last_checked: pxsu_upstream.last_checked,
            next_check: pxsu_upstream.next_check
        }
    end

    to snapshot_encode(pxsne_proxy)
        if not is_record(pxsne_proxy) then
            give back {ok: no, text: "", upstreams: 0, message: "proxy is not an object"}
        end
        set pxsne_items to []
        if is_list(pxsne_proxy.upstreams) then
            for each pxsne_upstream in pxsne_proxy.upstreams
                if is_record(pxsne_upstream) then
                    set pxsne_items to push(pxsne_items, snapshot_upstream(pxsne_upstream))
                end
            end
        end
        set pxsne_payload to {
            format: SNAPSHOT_FORMAT,
            version: SNAPSHOT_VERSION,
            server_version: SERVER_VERSION,
            clock: pxsne_proxy.clock,
            health_path: pxsne_proxy.health_path,
            health_method: pxsne_proxy.health_method,
            healthy_after: pxsne_proxy.healthy_after,
            unhealthy_after: pxsne_proxy.unhealthy_after,
            check_interval: pxsne_proxy.check_interval,
            max_frame: pxsne_proxy.max_frame,
            max_input: pxsne_proxy.max_input,
            max_inflight: pxsne_proxy.max_inflight,
            queue_limit: pxsne_proxy.queue_limit,
            retry_limit: pxsne_proxy.retry_limit,
            retry_backoff: pxsne_proxy.retry_backoff,
            next_upstream: pxsne_proxy.next_upstream,
            next_index: pxsne_proxy.next_index,
            health_index: pxsne_proxy.health_index,
            next_tunnel: pxsne_proxy.next_tunnel,
            stats: pxsne_proxy.stats,
            upstreams: pxsne_items
        }
        set pxsne_text to json.stringify(pxsne_payload)
        give back {ok: yes, text: hash.sha256(pxsne_text) + " " + pxsne_text + "\n", upstreams: length(pxsne_items), message: ""}
    end

    to restore_stats(pxrst_base, pxrst_source)
        set pxrst_stats to pxrst_base
        set pxrst_stats.requests to non_negative_number(record_number(pxrst_source, "requests", pxrst_stats.requests), pxrst_stats.requests)
        set pxrst_stats.proxied to non_negative_number(record_number(pxrst_source, "proxied", pxrst_stats.proxied), pxrst_stats.proxied)
        set pxrst_stats.rejected to non_negative_number(record_number(pxrst_source, "rejected", pxrst_stats.rejected), pxrst_stats.rejected)
        set pxrst_stats.health_checks to non_negative_number(record_number(pxrst_source, "health_checks", pxrst_stats.health_checks), pxrst_stats.health_checks)
        set pxrst_stats.health_failures to non_negative_number(record_number(pxrst_source, "health_failures", pxrst_stats.health_failures), pxrst_stats.health_failures)
        set pxrst_stats.ws_upgrades to non_negative_number(record_number(pxrst_source, "ws_upgrades", pxrst_stats.ws_upgrades), pxrst_stats.ws_upgrades)
        set pxrst_stats.ws_frames to non_negative_number(record_number(pxrst_source, "ws_frames", pxrst_stats.ws_frames), pxrst_stats.ws_frames)
        set pxrst_stats.bytes_relayed to non_negative_number(record_number(pxrst_source, "bytes_relayed", pxrst_stats.bytes_relayed), pxrst_stats.bytes_relayed)
        set pxrst_stats.tunnels_closed to non_negative_number(record_number(pxrst_source, "tunnels_closed", pxrst_stats.tunnels_closed), pxrst_stats.tunnels_closed)
        set pxrst_stats.saves to non_negative_number(record_number(pxrst_source, "saves", pxrst_stats.saves), pxrst_stats.saves)
        set pxrst_stats.loads to non_negative_number(record_number(pxrst_source, "loads", pxrst_stats.loads), pxrst_stats.loads)
        set pxrst_stats.save_failures to non_negative_number(record_number(pxrst_source, "save_failures", pxrst_stats.save_failures), pxrst_stats.save_failures)
        set pxrst_stats.load_failures to non_negative_number(record_number(pxrst_source, "load_failures", pxrst_stats.load_failures), pxrst_stats.load_failures)
        set pxrst_stats.load_recoveries to non_negative_number(record_number(pxrst_source, "load_recoveries", pxrst_stats.load_recoveries), pxrst_stats.load_recoveries)
        set pxrst_stats.journal_appends to non_negative_number(record_number(pxrst_source, "journal_appends", pxrst_stats.journal_appends), pxrst_stats.journal_appends)
        set pxrst_stats.journal_replayed to non_negative_number(record_number(pxrst_source, "journal_replayed", pxrst_stats.journal_replayed), pxrst_stats.journal_replayed)
        set pxrst_stats.journal_recovered to non_negative_number(record_number(pxrst_source, "journal_recovered", pxrst_stats.journal_recovered), pxrst_stats.journal_recovered)
        set pxrst_stats.admitted to non_negative_number(record_number(pxrst_source, "admitted", pxrst_stats.admitted), pxrst_stats.admitted)
        set pxrst_stats.queued to non_negative_number(record_number(pxrst_source, "queued", pxrst_stats.queued), pxrst_stats.queued)
        set pxrst_stats.queue_rejected to non_negative_number(record_number(pxrst_source, "queue_rejected", pxrst_stats.queue_rejected), pxrst_stats.queue_rejected)
        set pxrst_stats.completed to non_negative_number(record_number(pxrst_source, "completed", pxrst_stats.completed), pxrst_stats.completed)
        set pxrst_stats.retries to non_negative_number(record_number(pxrst_source, "retries", pxrst_stats.retries), pxrst_stats.retries)
        set pxrst_stats.failovers to non_negative_number(record_number(pxrst_source, "failovers", pxrst_stats.failovers), pxrst_stats.failovers)
        set pxrst_stats.expired to non_negative_number(record_number(pxrst_source, "expired", pxrst_stats.expired), pxrst_stats.expired)
        set pxrst_stats.cancelled to non_negative_number(record_number(pxrst_source, "cancelled", pxrst_stats.cancelled), pxrst_stats.cancelled)
        set pxrst_stats.journal_skips to non_negative_number(record_number(pxrst_source, "journal_skips", pxrst_stats.journal_skips), pxrst_stats.journal_skips)
        set pxrst_stats.journal_compactions to non_negative_number(record_number(pxrst_source, "journal_compactions", pxrst_stats.journal_compactions), pxrst_stats.journal_compactions)
        give back pxrst_stats
    end

    to snapshot_decode(pxsd_text)
        set pxsd_empty to {ok: no, proxy: nothing, upstreams: 0, duplicates: 0, skipped: 0, message: "snapshot is not text"}
        if not is_text(pxsd_text) then
            give back pxsd_empty
        end
        set pxsd_clean to trim(pxsd_text)
        if pxsd_clean is "" then
            set pxsd_empty.message to "snapshot is empty"
            give back pxsd_empty
        end
        set pxsd_separator to text.index_of(pxsd_clean, " ")
        if pxsd_separator is nothing then
            set pxsd_empty.message to "snapshot is missing its checksum"
            give back pxsd_empty
        end
        if pxsd_separator is not 64 then
            set pxsd_empty.message to "snapshot checksum must be 64 hexadecimal characters"
            give back pxsd_empty
        end
        set pxsd_checksum to slice_safe(pxsd_clean, 0, 64)
        set pxsd_body to slice_safe(pxsd_clean, 65, length(pxsd_clean) - 65)
        if lowercase(hash.sha256(pxsd_body)) is not lowercase(pxsd_checksum) then
            set pxsd_empty.message to "snapshot checksum mismatch"
            give back pxsd_empty
        end
        set pxsd_payload to nothing
        try
            set pxsd_payload to json.parse(pxsd_body)
        catch error of Error pxsd_problem
            set pxsd_empty.message to "snapshot payload is not valid JSON: " + pxsd_problem.message
            give back pxsd_empty
        end
        if not is_record(pxsd_payload) then
            set pxsd_empty.message to "snapshot payload is not an object"
            give back pxsd_empty
        end
        if pxsd_payload.format is not SNAPSHOT_FORMAT then
            set pxsd_empty.message to "unknown snapshot format"
            give back pxsd_empty
        end
        if pxsd_payload.version is not SNAPSHOT_VERSION then
            set pxsd_empty.message to "unsupported snapshot version"
            give back pxsd_empty
        end
        if not is_list(pxsd_payload.upstreams) then
            set pxsd_empty.message to "snapshot upstreams are not a list"
            give back pxsd_empty
        end
        set pxsd_proxy to new_proxy(0)
        set pxsd_path to record_text(pxsd_payload, "health_path", DEFAULT_HEALTH_PATH)
        if trim(pxsd_path) is "" then
            set pxsd_path to DEFAULT_HEALTH_PATH
        end
        set pxsd_proxy.health_path to trim(pxsd_path)
        set pxsd_method to uppercase(trim(record_text(pxsd_payload, "health_method", "GET")))
        if pxsd_method is "" then
            set pxsd_method to "GET"
        end
        set pxsd_proxy.health_method to pxsd_method
        set pxsd_proxy.healthy_after to positive_count(record_number(pxsd_payload, "healthy_after", 2), 2)
        set pxsd_proxy.unhealthy_after to positive_count(record_number(pxsd_payload, "unhealthy_after", 3), 3)
        set pxsd_proxy.check_interval to non_negative_number(record_number(pxsd_payload, "check_interval", 30), 30)
        set pxsd_proxy.max_frame to positive_count(record_number(pxsd_payload, "max_frame", DEFAULT_MAX_FRAME), DEFAULT_MAX_FRAME)
        set pxsd_proxy.max_input to positive_count(record_number(pxsd_payload, "max_input", DEFAULT_MAX_INPUT), DEFAULT_MAX_INPUT)
        if pxsd_proxy.max_frame > pxsd_proxy.max_input then
            set pxsd_proxy.max_frame to pxsd_proxy.max_input
        end
        set pxsd_proxy.max_inflight to positive_count(record_number(pxsd_payload, "max_inflight", DEFAULT_MAX_INFLIGHT), DEFAULT_MAX_INFLIGHT)
        set pxsd_proxy.queue_limit to non_negative_number(record_number(pxsd_payload, "queue_limit", DEFAULT_QUEUE_LIMIT), DEFAULT_QUEUE_LIMIT)
        set pxsd_proxy.retry_limit to non_negative_number(record_number(pxsd_payload, "retry_limit", 0), 0)
        set pxsd_proxy.retry_backoff to non_negative_number(record_number(pxsd_payload, "retry_backoff", 0), 0)
        set pxsd_proxy.clock to non_negative_number(record_number(pxsd_payload, "clock", 0), 0)
        set pxsd_proxy.next_index to non_negative_number(record_number(pxsd_payload, "next_index", 0), 0)
        set pxsd_proxy.health_index to non_negative_number(record_number(pxsd_payload, "health_index", 0), 0)
        set pxsd_proxy.next_tunnel to positive_count(record_number(pxsd_payload, "next_tunnel", 1), 1)
        set pxsd_proxy.stats to restore_stats(pxsd_proxy.stats, pxsd_payload.stats)
        set pxsd_items to []
        set pxsd_used to []
        set pxsd_next to positive_count(record_number(pxsd_payload, "next_upstream", 1), 1)
        set pxsd_duplicates to 0
        set pxsd_skipped to 0
        for each pxsd_item in pxsd_payload.upstreams
            set pxsd_item_ok to no
            if is_record(pxsd_item) then
                if is_text(pxsd_item.url) then
                    set pxsd_item_ok to yes
                end
            end
            if pxsd_item_ok is no then
                set pxsd_skipped to pxsd_skipped + 1
            else
                set pxsd_created to new_upstream(pxsd_item.url)
                if pxsd_created.ok is no then
                    set pxsd_skipped to pxsd_skipped + 1
                else
                    set pxsd_upstream to pxsd_created.upstream
                    set pxsd_key to canonical_upstream_key(pxsd_upstream)
                    set pxsd_duplicate to no
                    for each pxsd_existing in pxsd_items
                        if canonical_upstream_key(pxsd_existing) is pxsd_key then
                            set pxsd_duplicate to yes
                        end
                    end
                    if pxsd_duplicate is yes then
                        set pxsd_duplicates to pxsd_duplicates + 1
                    else
                        set pxsd_id to pxsd_next
                        if is_number(pxsd_item.id) then
                            if floor(pxsd_item.id) is pxsd_item.id and pxsd_item.id >= 1 then
                                if number_in_list(pxsd_item.id, pxsd_used) is no then
                                    set pxsd_id to pxsd_item.id
                                end
                            end
                        end
                        while number_in_list(pxsd_id, pxsd_used) is yes
                            set pxsd_id to pxsd_id + 1
                        end
                        set pxsd_upstream.id to pxsd_id
                        set pxsd_used to push(pxsd_used, pxsd_id)
                        if pxsd_id >= pxsd_next then
                            set pxsd_next to pxsd_id + 1
                        end
                        if pxsd_item.active is yes or pxsd_item.active is no then
                            set pxsd_upstream.active to pxsd_item.active
                        end
                        if pxsd_item.healthy is yes or pxsd_item.healthy is no then
                            set pxsd_upstream.healthy to pxsd_item.healthy
                        end
                        set pxsd_upstream.successes to non_negative_number(record_number(pxsd_item, "successes", 0), 0)
                        set pxsd_upstream.failures to non_negative_number(record_number(pxsd_item, "failures", 0), 0)
                        set pxsd_upstream.checks to non_negative_number(record_number(pxsd_item, "checks", 0), 0)
                        set pxsd_upstream.requests to non_negative_number(record_number(pxsd_item, "requests", 0), 0)
                        set pxsd_upstream.failures_total to non_negative_number(record_number(pxsd_item, "failures_total", 0), 0)
                        set pxsd_upstream.last_status to non_negative_number(record_number(pxsd_item, "last_status", 0), 0)
                        set pxsd_upstream.last_latency to non_negative_number(record_number(pxsd_item, "last_latency", 0), 0)
                        set pxsd_upstream.last_checked to non_negative_number(record_number(pxsd_item, "last_checked", 0), 0)
                        set pxsd_upstream.next_check to non_negative_number(record_number(pxsd_item, "next_check", 0), 0)
                        set pxsd_items to push(pxsd_items, pxsd_upstream)
                    end
                end
            end
        end
        set pxsd_proxy.upstreams to pxsd_items
        set pxsd_proxy.next_upstream to pxsd_next
        give back {ok: yes, proxy: pxsd_proxy, upstreams: length(pxsd_items), duplicates: pxsd_duplicates, skipped: pxsd_skipped, message: ""}
    end

    to save_snapshot(pxsav_proxy, pxsav_path)
        set pxsav_fail to {ok: no, proxy: pxsav_proxy, path: pxsav_path, backup: "", bytes: 0, upstreams: 0, message: ""}
        if not is_record(pxsav_proxy) then
            set pxsav_fail.message to "proxy is not an object"
            give back pxsav_fail
        end
        if not is_text(pxsav_path) then
            set pxsav_fail.message to "snapshot path must not be empty"
            give back pxsav_fail
        end
        if trim(pxsav_path) is "" then
            set pxsav_fail.message to "snapshot path must not be empty"
            give back pxsav_fail
        end
        set pxsav_encoded to snapshot_encode(pxsav_proxy)
        if pxsav_encoded.ok is no then
            set pxsav_fail.message to pxsav_encoded.message
            give back pxsav_fail
        end
        set pxsav_temporary to pxsav_path + TEMP_SUFFIX
        set pxsav_backup to pxsav_path + BACKUP_SUFFIX
        set pxsav_backup_temporary to pxsav_backup + TEMP_SUFFIX
        try
            if files.exists(pxsav_path) is yes then
                set pxsav_current to files.read(pxsav_path)
                files.write(pxsav_backup_temporary, pxsav_current)
                files.rename(pxsav_backup_temporary, pxsav_backup)
            end
            files.write(pxsav_temporary, pxsav_encoded.text)
            files.rename(pxsav_temporary, pxsav_path)
        catch error of Error pxsav_problem
            remove_quiet(pxsav_temporary)
            remove_quiet(pxsav_backup_temporary)
            set pxsav_proxy to bump_stat(pxsav_proxy, "save_failures", 1)
            set pxsav_fail.proxy to pxsav_proxy
            set pxsav_fail.message to "cannot save snapshot: " + pxsav_problem.message
            give back pxsav_fail
        end
        set pxsav_proxy.state_path to pxsav_path
        set pxsav_proxy.last_saved to pxsav_proxy.clock
        set pxsav_proxy to bump_stat(pxsav_proxy, "saves", 1)
        give back {ok: yes, proxy: pxsav_proxy, path: pxsav_path, backup: pxsav_backup, bytes: byte_length(pxsav_encoded.text), upstreams: pxsav_encoded.upstreams, message: ""}
    end

    to load_snapshot(pxloa_proxy, pxloa_path)
        set pxloa_fail to {ok: no, proxy: pxloa_proxy, path: pxloa_path, upstreams: 0, duplicates: 0, skipped: 0, recovered: no, message: ""}
        if not is_record(pxloa_proxy) then
            set pxloa_fail.message to "proxy is not an object"
            give back pxloa_fail
        end
        if not is_text(pxloa_path) then
            set pxloa_fail.message to "snapshot path must not be empty"
            give back pxloa_fail
        end
        if trim(pxloa_path) is "" then
            set pxloa_fail.message to "snapshot path must not be empty"
            give back pxloa_fail
        end
        set pxloa_backup_path to pxloa_path + BACKUP_SUFFIX
        set pxloa_candidates to []
        if files.exists(pxloa_path) is yes then
            set pxloa_candidates to push(pxloa_candidates, pxloa_path)
        end
        if files.exists(pxloa_backup_path) is yes then
            set pxloa_candidates to push(pxloa_candidates, pxloa_backup_path)
        end
        if length(pxloa_candidates) is 0 then
            set pxloa_proxy to bump_stat(pxloa_proxy, "load_failures", 1)
            set pxloa_fail.proxy to pxloa_proxy
            set pxloa_fail.message to "snapshot not found: " + pxloa_path
            give back pxloa_fail
        end
        set pxloa_last_error to ""
        set pxloa_recovered to no
        for each pxloa_candidate in pxloa_candidates
            set pxloa_text to ""
            set pxloa_read_ok to yes
            try
                set pxloa_text to files.read(pxloa_candidate)
            catch error of Error pxloa_problem
                set pxloa_read_ok to no
                set pxloa_last_error to "cannot read " + pxloa_candidate + ": " + pxloa_problem.message
            end
            if pxloa_read_ok is yes then
                set pxloa_decoded to snapshot_decode(pxloa_text)
                if pxloa_decoded.ok is yes then
                    set pxloa_restored to pxloa_decoded.proxy
                    set pxloa_restored.last_load to pxloa_restored.clock
                    set pxloa_restored.state_path to pxloa_path
                    if pxloa_candidate is not pxloa_path then
                        set pxloa_recovered to yes
                    end
                    set pxloa_restored to bump_stat(pxloa_restored, "loads", 1)
                    if pxloa_recovered is yes then
                        set pxloa_restored to bump_stat(pxloa_restored, "load_recoveries", 1)
                    end
                    give back {ok: yes, proxy: pxloa_restored, path: pxloa_path, upstreams: pxloa_decoded.upstreams, duplicates: pxloa_decoded.duplicates, skipped: pxloa_decoded.skipped, recovered: pxloa_recovered, message: ""}
                end
                set pxloa_last_error to pxloa_decoded.message
            end
        end
        set pxloa_proxy to bump_stat(pxloa_proxy, "load_failures", 1)
        set pxloa_fail.proxy to pxloa_proxy
        set pxloa_fail.message to pxloa_last_error
        give back pxloa_fail
    end

    to persist_state(pxps_proxy, pxps_path)
        give back save_snapshot(pxps_proxy, pxps_path)
    end

    to restore_state(pxrss_proxy, pxrss_path)
        give back load_snapshot(pxrss_proxy, pxrss_path)
    end

    // ---- append-only journal ------------------------------------------------

    to journal_encode(pxje_event)
        set pxje_text to json.stringify(pxje_event)
        give back hash.sha256(pxje_text) + " " + pxje_text + "\n"
    end

    to journal_decode(pxjd_line)
        if not is_text(pxjd_line) then
            give back {ok: no, event: nothing, message: "journal line is not text"}
        end
        set pxjd_clean to trim(pxjd_line)
        if pxjd_clean is "" then
            give back {ok: no, event: nothing, message: "journal line is empty"}
        end
        set pxjd_separator to text.index_of(pxjd_clean, " ")
        if pxjd_separator is nothing then
            give back {ok: no, event: nothing, message: "journal line is missing its checksum"}
        end
        if pxjd_separator is not 64 then
            give back {ok: no, event: nothing, message: "journal checksum must be 64 hexadecimal characters"}
        end
        set pxjd_checksum to slice_safe(pxjd_clean, 0, 64)
        set pxjd_body to slice_safe(pxjd_clean, 65, length(pxjd_clean) - 65)
        if lowercase(hash.sha256(pxjd_body)) is not lowercase(pxjd_checksum) then
            give back {ok: no, event: nothing, message: "journal checksum mismatch"}
        end
        set pxjd_event to nothing
        try
            set pxjd_event to json.parse(pxjd_body)
        catch error of Error pxjd_problem
            give back {ok: no, event: nothing, message: "journal payload is not valid JSON: " + pxjd_problem.message}
        end
        if not is_record(pxjd_event) then
            give back {ok: no, event: nothing, message: "journal payload is not an object"}
        end
        give back {ok: yes, event: pxjd_event, message: ""}
    end

    to journal_append(pxja_path, pxja_event)
        if not is_text(pxja_path) then
            give back {ok: no, path: pxja_path, bytes: 0, message: "journal path must not be empty"}
        end
        if trim(pxja_path) is "" then
            give back {ok: no, path: pxja_path, bytes: 0, message: "journal path must not be empty"}
        end
        if not is_record(pxja_event) then
            give back {ok: no, path: pxja_path, bytes: 0, message: "journal event is not an object"}
        end
        set pxja_line to journal_encode(pxja_event)
        set pxja_prefix to ""
        set pxja_recovered to no
        set pxja_dropped to 0
        set pxja_append_only to yes
        set pxja_temporary to pxja_path + TEMP_SUFFIX
        try
            if files.exists(pxja_path) is yes then
                set pxja_existing to files.read(pxja_path)
                if length(pxja_existing) > 0 then
                    if ends_with(pxja_existing, "\n") then
                        set pxja_prefix to pxja_existing
                    else
                        set pxja_tail_start to 0
                        set pxja_last_newline to text.last_index_of(pxja_existing, "\n")
                        if pxja_last_newline is not nothing then
                            set pxja_tail_start to pxja_last_newline + 1
                            set pxja_prefix to slice_safe(pxja_existing, 0, pxja_tail_start)
                        end
                        set pxja_tail to slice_safe(pxja_existing, pxja_tail_start, length(pxja_existing) - pxja_tail_start)
                        set pxja_tail_decoded to journal_decode(pxja_tail)
                        if pxja_tail_decoded.ok is yes then
                            set pxja_prefix to pxja_existing + "\n"
                            set pxja_append_only to no
                        else
                            set pxja_recovered to yes
                            set pxja_dropped to byte_length(pxja_tail)
                            set pxja_append_only to no
                        end
                    end
                end
            end
            if pxja_append_only is yes then
                files.append(pxja_path, pxja_line)
            else
                files.write(pxja_temporary, pxja_prefix + pxja_line)
                files.rename(pxja_temporary, pxja_path)
            end
        catch error of Error pxja_problem
            remove_quiet(pxja_temporary)
            give back {ok: no, path: pxja_path, bytes: 0, recovered: no, dropped: 0, message: "cannot append to journal: " + pxja_problem.message}
        end
        give back {ok: yes, path: pxja_path, bytes: byte_length(pxja_line), recovered: pxja_recovered, dropped: pxja_dropped, message: ""}
    end

    to journal_replay(pxjrp_proxy, pxjrp_path)
        set pxjrp_state to pxjrp_proxy
        set pxjrp_applied to 0
        set pxjrp_errors to []
        set pxjrp_recoveries to []
        set pxjrp_recovered to no
        if not is_text(pxjrp_path) then
            give back {ok: no, proxy: pxjrp_state, path: pxjrp_path, applied: 0, recovered: no, errors: ["journal path must not be empty"], message: "journal path must not be empty"}
        end
        if trim(pxjrp_path) is "" then
            give back {ok: no, proxy: pxjrp_state, path: pxjrp_path, applied: 0, recovered: no, errors: ["journal path must not be empty"], message: "journal path must not be empty"}
        end
        if files.exists(pxjrp_path) is no then
            give back {ok: no, proxy: pxjrp_state, path: pxjrp_path, applied: 0, recovered: no, errors: ["journal not found: " + pxjrp_path], message: "journal not found: " + pxjrp_path}
        end
        set pxjrp_text to ""
        try
            set pxjrp_text to files.read(pxjrp_path)
        catch error of Error pxjrp_problem
            give back {ok: no, proxy: pxjrp_state, path: pxjrp_path, applied: 0, recovered: no, errors: ["cannot read journal: " + pxjrp_problem.message], message: "cannot read journal: " + pxjrp_problem.message}
        end
        set pxjrp_lines to text.split(pxjrp_text, "\n")
        for each pxjrp_line in pxjrp_lines
            if trim(pxjrp_line) is not "" then
                set pxjrp_decoded to journal_decode(pxjrp_line)
                if pxjrp_decoded.ok is no then
                    set pxjrp_recovered to yes
                    set pxjrp_recoveries to push(pxjrp_recoveries, pxjrp_decoded.message)
                    break
                end
                set pxjrp_kind to ""
                if is_record(pxjrp_decoded.event) then
                    if is_text(pxjrp_decoded.event.kind) then
                        set pxjrp_kind to lowercase(pxjrp_decoded.event.kind)
                    end
                end
                if pxjrp_kind is "checkpoint" then
                    if is_text(pxjrp_decoded.event.snapshot) then
                        set pxjrp_checkpoint to snapshot_decode(pxjrp_decoded.event.snapshot)
                        if pxjrp_checkpoint.ok is yes then
                            set pxjrp_state to pxjrp_checkpoint.proxy
                            set pxjrp_state.journal_path to pxjrp_path
                            set pxjrp_applied to pxjrp_applied + 1
                        else
                            set pxjrp_errors to push(pxjrp_errors, "invalid journal checkpoint: " + pxjrp_checkpoint.message)
                        end
                    else
                        set pxjrp_errors to push(pxjrp_errors, "journal checkpoint has no snapshot")
                    end
                else
                    set pxjrp_result to dispatch_event(pxjrp_state, pxjrp_decoded.event)
                    set pxjrp_state to pxjrp_result.proxy
                    set pxjrp_applied to pxjrp_applied + 1
                    if pxjrp_result.ok is no then
                        if length(pxjrp_result.errors) is 0 then
                            set pxjrp_errors to push(pxjrp_errors, pxjrp_result.message)
                        else
                            for each pxjrp_problem in pxjrp_result.errors
                                set pxjrp_errors to push(pxjrp_errors, pxjrp_problem)
                            end
                        end
                    end
                end
            end
        end
        set pxjrp_state to bump_stat(pxjrp_state, "journal_replayed", pxjrp_applied)
        if pxjrp_recovered is yes then
            set pxjrp_state to bump_stat(pxjrp_state, "journal_recovered", 1)
        end
        set pxjrp_state.journal_path to pxjrp_path
        set pxjrp_message to ""
        if pxjrp_recovered is yes then
            set pxjrp_message to "recovered from an incomplete journal tail"
        end
        give back {ok: length(pxjrp_errors) is 0, proxy: pxjrp_state, path: pxjrp_path, applied: pxjrp_applied, recovered: pxjrp_recovered, errors: pxjrp_errors, recovery_errors: pxjrp_recoveries, message: pxjrp_message}
    end

    to recover_proxy(pxrcv_proxy, pxrcv_snapshot, pxrcv_journal)
        set pxrcv_state to pxrcv_proxy
        set pxrcv_loaded to no
        set pxrcv_snapshot_ok to no
        if is_text(pxrcv_snapshot) then
            if trim(pxrcv_snapshot) is not "" then
                set pxrcv_snapshot_ok to yes
            end
        end
        if pxrcv_snapshot_ok is yes then
            set pxrcv_loaded_result to load_snapshot(pxrcv_state, pxrcv_snapshot)
            if pxrcv_loaded_result.ok is no then
                give back {ok: no, proxy: pxrcv_state, snapshot: no, journal: no, applied: 0, skipped: 0, message: pxrcv_loaded_result.message}
            end
            set pxrcv_state to pxrcv_loaded_result.proxy
            set pxrcv_loaded to yes
        end
        set pxrcv_journal_result to nothing
        set pxrcv_journal_ok to no
        if is_text(pxrcv_journal) then
            if trim(pxrcv_journal) is not "" then
                set pxrcv_journal_ok to yes
            end
        end
        if pxrcv_journal_ok is yes then
            set pxrcv_journal_result to journal_replay(pxrcv_state, pxrcv_journal)
            set pxrcv_state to pxrcv_journal_result.proxy
            if pxrcv_journal_result.ok is no then
                give back {ok: no, proxy: pxrcv_state, snapshot: pxrcv_loaded, journal: no, applied: pxrcv_journal_result.applied, skipped: 0, message: "cannot replay journal: " + pxrcv_journal_result.message}
            end
        end
        set pxrcv_applied to 0
        if pxrcv_journal_result is not nothing then
            set pxrcv_applied to pxrcv_journal_result.applied
        end
        give back {ok: yes, proxy: pxrcv_state, snapshot: pxrcv_loaded, journal: pxrcv_journal_result is not nothing, applied: pxrcv_applied, skipped: 0, message: ""}
    end

    // ---- slice 3 persistence verification ----------------------------------

    to snapshot_verify(pxsv_path)
        set pxsv_out to {ok: no, path: pxsv_path, upstreams: 0, duplicates: 0, skipped: 0, clock: 0, bytes: 0, checksum: "", message: ""}
        if not is_text(pxsv_path) then
            set pxsv_out.message to "snapshot path must not be empty"
            give back pxsv_out
        end
        if trim(pxsv_path) is "" then
            set pxsv_out.message to "snapshot path must not be empty"
            give back pxsv_out
        end
        if files.exists(pxsv_path) is no then
            set pxsv_out.message to "snapshot not found: " + pxsv_path
            give back pxsv_out
        end
        set pxsv_text to ""
        try
            set pxsv_text to files.read(pxsv_path)
        catch error of Error pxsv_problem
            set pxsv_out.message to "cannot read snapshot: " + pxsv_problem.message
            give back pxsv_out
        end
        set pxsv_decoded to snapshot_decode(pxsv_text)
        set pxsv_out.ok to pxsv_decoded.ok
        set pxsv_out.upstreams to pxsv_decoded.upstreams
        set pxsv_out.duplicates to pxsv_decoded.duplicates
        set pxsv_out.skipped to pxsv_decoded.skipped
        set pxsv_out.bytes to byte_length(pxsv_text)
        set pxsv_clean to trim(pxsv_text)
        if length(pxsv_clean) >= 64 then
            set pxsv_out.checksum to slice_safe(pxsv_clean, 0, 64)
        end
        if pxsv_decoded.ok is yes then
            set pxsv_out.clock to pxsv_decoded.proxy.clock
        end
        set pxsv_out.message to pxsv_decoded.message
        give back pxsv_out
    end

    to snapshot_repair(pxsr_path)
        set pxsr_out to {ok: no, path: pxsr_path, repaired: no, source: "", upstreams: 0, backup: "", message: ""}
        if not is_text(pxsr_path) then
            set pxsr_out.message to "snapshot path must not be empty"
            give back pxsr_out
        end
        if trim(pxsr_path) is "" then
            set pxsr_out.message to "snapshot path must not be empty"
            give back pxsr_out
        end
        set pxsr_primary to snapshot_verify(pxsr_path)
        if pxsr_primary.ok is yes then
            set pxsr_out.ok to yes
            set pxsr_out.source to "primary"
            set pxsr_out.upstreams to pxsr_primary.upstreams
            give back pxsr_out
        end
        set pxsr_backup_path to pxsr_path + BACKUP_SUFFIX
        if files.exists(pxsr_backup_path) is no then
            set pxsr_out.message to "no valid snapshot or backup: " + pxsr_primary.message
            give back pxsr_out
        end
        set pxsr_backup_check to snapshot_verify(pxsr_backup_path)
        if pxsr_backup_check.ok is no then
            set pxsr_out.message to "backup snapshot is not valid: " + pxsr_backup_check.message
            give back pxsr_out
        end
        set pxsr_preserved to pxsr_path + ".corrupt"
        set pxsr_temporary to pxsr_path + TEMP_SUFFIX
        try
            if files.exists(pxsr_preserved) is yes then
                files.delete(pxsr_preserved)
            end
            if files.exists(pxsr_path) is yes then
                set pxsr_corrupt to files.read(pxsr_path)
                files.write(pxsr_preserved, pxsr_corrupt)
            end
            set pxsr_backup_text to files.read(pxsr_backup_path)
            files.write(pxsr_temporary, pxsr_backup_text)
            files.rename(pxsr_temporary, pxsr_path)
        catch error of Error pxsr_problem
            remove_quiet(pxsr_temporary)
            set pxsr_out.message to "cannot repair snapshot: " + pxsr_problem.message
            give back pxsr_out
        end
        set pxsr_out.ok to yes
        set pxsr_out.repaired to yes
        set pxsr_out.source to "backup"
        set pxsr_out.upstreams to pxsr_backup_check.upstreams
        set pxsr_out.backup to pxsr_preserved
        give back pxsr_out
    end

    to journal_verify(pxjv_path)
        set pxjv_out to {ok: no, path: pxjv_path, records: 0, bytes: 0, valid_bytes: 0, truncated: no, invalid: no, message: ""}
        if not is_text(pxjv_path) then
            set pxjv_out.message to "journal path must not be empty"
            give back pxjv_out
        end
        if trim(pxjv_path) is "" then
            set pxjv_out.message to "journal path must not be empty"
            give back pxjv_out
        end
        if files.exists(pxjv_path) is no then
            set pxjv_out.message to "journal not found: " + pxjv_path
            give back pxjv_out
        end
        set pxjv_text to ""
        try
            set pxjv_text to files.read(pxjv_path)
        catch error of Error pxjv_problem
            set pxjv_out.message to "cannot read journal: " + pxjv_problem.message
            give back pxjv_out
        end
        set pxjv_out.bytes to byte_length(pxjv_text)
        set pxjv_out.ok to yes
        set pxjv_ends_newline to ends_with(pxjv_text, "\n")
        set pxjv_lines to text.split(pxjv_text, "\n")
        set pxjv_count to length(pxjv_lines)
        set pxjv_last to pxjv_count - 1
        set pxjv_valid to 0
        set pxjv_records to 0
        set pxjv_i to 0
        while pxjv_i < pxjv_count
            set pxjv_line to pxjv_lines[pxjv_i]
            set pxjv_span to byte_length(pxjv_line)
            if pxjv_i < pxjv_last then
                set pxjv_span to pxjv_span + 1
            end
            if trim(pxjv_line) is "" then
                set pxjv_valid to pxjv_valid + pxjv_span
            else
                set pxjv_decoded to journal_decode(pxjv_line)
                if pxjv_decoded.ok is yes then
                    set pxjv_records to pxjv_records + 1
                    set pxjv_valid to pxjv_valid + pxjv_span
                else
                    set pxjv_later to no
                    set pxjv_j to pxjv_i + 1
                    while pxjv_j < pxjv_count
                        if trim(pxjv_lines[pxjv_j]) is not "" then
                            set pxjv_later to yes
                        end
                        set pxjv_j to pxjv_j + 1
                    end
                    if pxjv_later is yes then
                        set pxjv_out.invalid to yes
                        set pxjv_out.message to "invalid journal record: " + pxjv_decoded.message
                    else if pxjv_ends_newline is yes then
                        set pxjv_out.invalid to yes
                        set pxjv_out.message to "invalid journal record: " + pxjv_decoded.message
                    else
                        set pxjv_out.truncated to yes
                        set pxjv_out.message to "truncated journal tail"
                    end
                    break
                end
            end
            set pxjv_i to pxjv_i + 1
        end
        set pxjv_out.records to pxjv_records
        set pxjv_out.valid_bytes to pxjv_valid
        if pxjv_out.invalid is yes then
            set pxjv_out.ok to no
        end
        give back pxjv_out
    end

    to journal_repair(pxjr_path)
        set pxjr_out to {ok: no, path: pxjr_path, repaired: no, records: 0, bytes: 0, dropped: 0, backup: "", message: ""}
        set pxjr_verified to journal_verify(pxjr_path)
        if pxjr_verified.invalid is not yes and pxjr_verified.truncated is not yes then
            set pxjr_out.ok to pxjr_verified.ok
            set pxjr_out.records to pxjr_verified.records
            set pxjr_out.bytes to pxjr_verified.bytes
            set pxjr_out.message to pxjr_verified.message
            give back pxjr_out
        end
        if files.exists(pxjr_path) is no then
            set pxjr_out.message to pxjr_verified.message
            give back pxjr_out
        end
        set pxjr_text to ""
        try
            set pxjr_text to files.read(pxjr_path)
        catch error of Error pxjr_problem
            set pxjr_out.message to "cannot read journal: " + pxjr_problem.message
            give back pxjr_out
        end
        set pxjr_prefix to take_bytes(pxjr_text, pxjr_verified.valid_bytes)
        set pxjr_backup to pxjr_path + BACKUP_SUFFIX
        set pxjr_temporary to pxjr_path + TEMP_SUFFIX
        set pxjr_backup_temporary to pxjr_backup + TEMP_SUFFIX
        try
            files.write(pxjr_backup_temporary, pxjr_text)
            files.rename(pxjr_backup_temporary, pxjr_backup)
            files.write(pxjr_temporary, pxjr_prefix)
            files.rename(pxjr_temporary, pxjr_path)
        catch error of Error pxjr_write_problem
            remove_quiet(pxjr_temporary)
            remove_quiet(pxjr_backup_temporary)
            set pxjr_out.message to "cannot repair journal: " + pxjr_write_problem.message
            give back pxjr_out
        end
        set pxjr_out.ok to yes
        set pxjr_out.repaired to yes
        set pxjr_out.records to pxjr_verified.records
        set pxjr_out.bytes to byte_length(pxjr_prefix)
        set pxjr_out.dropped to byte_length(pxjr_text) - byte_length(pxjr_prefix)
        set pxjr_out.backup to pxjr_backup
        give back pxjr_out
    end

    to journal_compact(pxjc_proxy, pxjc_path)
        set pxjc_out to {ok: no, proxy: pxjc_proxy, path: pxjc_path, records: 0, bytes: 0, upstreams: 0, backup: "", message: ""}
        if not is_record(pxjc_proxy) then
            set pxjc_out.message to "proxy is not an object"
            give back pxjc_out
        end
        if not is_text(pxjc_path) then
            set pxjc_out.message to "journal path must not be empty"
            give back pxjc_out
        end
        if trim(pxjc_path) is "" then
            set pxjc_out.message to "journal path must not be empty"
            give back pxjc_out
        end
        set pxjc_encoded to snapshot_encode(pxjc_proxy)
        if pxjc_encoded.ok is no then
            set pxjc_out.message to pxjc_encoded.message
            give back pxjc_out
        end
        set pxjc_event to {kind: "checkpoint", clock: pxjc_proxy.clock, upstreams: length(pxjc_proxy.upstreams), snapshot: pxjc_encoded.text}
        set pxjc_line to journal_encode(pxjc_event)
        set pxjc_backup to pxjc_path + BACKUP_SUFFIX
        set pxjc_temporary to pxjc_path + TEMP_SUFFIX
        set pxjc_backup_temporary to pxjc_backup + TEMP_SUFFIX
        try
            if files.exists(pxjc_path) is yes then
                set pxjc_current to files.read(pxjc_path)
                files.write(pxjc_backup_temporary, pxjc_current)
                files.rename(pxjc_backup_temporary, pxjc_backup)
            end
            files.write(pxjc_temporary, pxjc_line)
            files.rename(pxjc_temporary, pxjc_path)
        catch error of Error pxjc_problem
            remove_quiet(pxjc_temporary)
            remove_quiet(pxjc_backup_temporary)
            set pxjc_out.message to "cannot compact journal: " + pxjc_problem.message
            give back pxjc_out
        end
        set pxjc_proxy.journal_path to pxjc_path
        set pxjc_proxy to bump_stat(pxjc_proxy, "journal_compactions", 1)
        set pxjc_out.ok to yes
        set pxjc_out.proxy to pxjc_proxy
        set pxjc_out.records to 1
        set pxjc_out.bytes to byte_length(pxjc_line)
        set pxjc_out.upstreams to pxjc_encoded.upstreams
        set pxjc_out.backup to pxjc_backup
        give back pxjc_out
    end

    to journal_replay_resilient(pxjrr_proxy, pxjrr_path)
        set pxjrr_state to pxjrr_proxy
        set pxjrr_applied to 0
        set pxjrr_skipped to 0
        set pxjrr_errors to []
        if not is_text(pxjrr_path) then
            give back {ok: no, proxy: pxjrr_state, path: pxjrr_path, applied: 0, skipped: 0, recovered: no, clean: no, errors: ["journal path must not be empty"], message: "journal path must not be empty"}
        end
        if trim(pxjrr_path) is "" then
            give back {ok: no, proxy: pxjrr_state, path: pxjrr_path, applied: 0, skipped: 0, recovered: no, clean: no, errors: ["journal path must not be empty"], message: "journal path must not be empty"}
        end
        if files.exists(pxjrr_path) is no then
            give back {ok: no, proxy: pxjrr_state, path: pxjrr_path, applied: 0, skipped: 0, recovered: no, clean: no, errors: ["journal not found: " + pxjrr_path], message: "journal not found: " + pxjrr_path}
        end
        set pxjrr_text to ""
        try
            set pxjrr_text to files.read(pxjrr_path)
        catch error of Error pxjrr_problem
            give back {ok: no, proxy: pxjrr_state, path: pxjrr_path, applied: 0, skipped: 0, recovered: no, clean: no, errors: ["cannot read journal: " + pxjrr_problem.message], message: "cannot read journal: " + pxjrr_problem.message}
        end
        set pxjrr_lines to text.split(pxjrr_text, "\n")
        for each pxjrr_line in pxjrr_lines
            if trim(pxjrr_line) is not "" then
                set pxjrr_decoded to journal_decode(pxjrr_line)
                if pxjrr_decoded.ok is no then
                    set pxjrr_skipped to pxjrr_skipped + 1
                    set pxjrr_errors to push(pxjrr_errors, pxjrr_decoded.message)
                else
                    set pxjrr_kind to ""
                    if is_record(pxjrr_decoded.event) then
                        if is_text(pxjrr_decoded.event.kind) then
                            set pxjrr_kind to lowercase(pxjrr_decoded.event.kind)
                        end
                    end
                    if pxjrr_kind is "checkpoint" then
                        if is_text(pxjrr_decoded.event.snapshot) then
                            set pxjrr_checkpoint to snapshot_decode(pxjrr_decoded.event.snapshot)
                            if pxjrr_checkpoint.ok is yes then
                                set pxjrr_state to pxjrr_checkpoint.proxy
                                set pxjrr_state.journal_path to pxjrr_path
                                set pxjrr_applied to pxjrr_applied + 1
                            else
                                set pxjrr_skipped to pxjrr_skipped + 1
                                set pxjrr_errors to push(pxjrr_errors, "invalid journal checkpoint: " + pxjrr_checkpoint.message)
                            end
                        else
                            set pxjrr_skipped to pxjrr_skipped + 1
                            set pxjrr_errors to push(pxjrr_errors, "journal checkpoint has no snapshot")
                        end
                    else
                        set pxjrr_result to dispatch_event(pxjrr_state, pxjrr_decoded.event)
                        set pxjrr_state to pxjrr_result.proxy
                        set pxjrr_applied to pxjrr_applied + 1
                        if pxjrr_result.ok is no then
                            if length(pxjrr_result.errors) is 0 then
                                set pxjrr_errors to push(pxjrr_errors, pxjrr_result.message)
                            else
                                for each pxjrr_problem in pxjrr_result.errors
                                    set pxjrr_errors to push(pxjrr_errors, pxjrr_problem)
                                end
                            end
                        end
                    end
                end
            end
        end
        set pxjrr_state to bump_stat(pxjrr_state, "journal_replayed", pxjrr_applied)
        if pxjrr_skipped > 0 then
            set pxjrr_state to bump_stat(pxjrr_state, "journal_skips", pxjrr_skipped)
            set pxjrr_state to bump_stat(pxjrr_state, "journal_recovered", 1)
        end
        set pxjrr_state.journal_path to pxjrr_path
        set pxjrr_recovered to no
        if pxjrr_skipped > 0 then
            set pxjrr_recovered to yes
        end
        set pxjrr_clean to no
        if pxjrr_skipped is 0 then
            set pxjrr_clean to yes
        end
        give back {ok: yes, proxy: pxjrr_state, path: pxjrr_path, applied: pxjrr_applied, skipped: pxjrr_skipped, recovered: pxjrr_recovered, clean: pxjrr_clean, errors: pxjrr_errors, message: ""}
    end

    to recover_proxy_resilient(pxrcr_proxy, pxrcr_snapshot, pxrcr_journal)
        set pxrcr_state to pxrcr_proxy
        set pxrcr_snapshot_loaded to no
        set pxrcr_journal_loaded to no
        set pxrcr_warnings to []
        set pxrcr_applied to 0
        set pxrcr_skipped to 0
        set pxrcr_sources to 0
        if is_text(pxrcr_snapshot) then
            if trim(pxrcr_snapshot) is not "" then
                set pxrcr_snapshot_result to load_snapshot(pxrcr_state, pxrcr_snapshot)
                if pxrcr_snapshot_result.ok is yes then
                    set pxrcr_state to pxrcr_snapshot_result.proxy
                    set pxrcr_snapshot_loaded to yes
                    set pxrcr_sources to pxrcr_sources + 1
                else
                    set pxrcr_warnings to push(pxrcr_warnings, "snapshot: " + pxrcr_snapshot_result.message)
                end
            end
        end
        if is_text(pxrcr_journal) then
            if trim(pxrcr_journal) is not "" then
                set pxrcr_journal_result to journal_replay_resilient(pxrcr_state, pxrcr_journal)
                if pxrcr_journal_result.ok is yes then
                    set pxrcr_state to pxrcr_journal_result.proxy
                    set pxrcr_journal_loaded to yes
                    set pxrcr_sources to pxrcr_sources + 1
                    set pxrcr_applied to pxrcr_journal_result.applied
                    set pxrcr_skipped to pxrcr_journal_result.skipped
                else
                    set pxrcr_warnings to push(pxrcr_warnings, "journal: " + pxrcr_journal_result.message)
                end
            end
        end
        if pxrcr_sources is 0 then
            set pxrcr_message to "no recovery source was available"
            if length(pxrcr_warnings) > 0 then
                set pxrcr_message to pxrcr_message + ": " + pxrcr_warnings[0]
            end
            give back {ok: no, proxy: pxrcr_state, snapshot: no, journal: no, degraded: yes, warnings: pxrcr_warnings, applied: 0, skipped: 0, message: pxrcr_message}
        end
        set pxrcr_degraded to no
        if pxrcr_snapshot_loaded is no then
            set pxrcr_degraded to yes
        end
        give back {ok: yes, proxy: pxrcr_state, snapshot: pxrcr_snapshot_loaded, journal: pxrcr_journal_loaded, degraded: pxrcr_degraded, warnings: pxrcr_warnings, applied: pxrcr_applied, skipped: pxrcr_skipped, message: ""}
    end

    // ---- deterministic concurrency controls --------------------------------

    to promote_waiting(pxpw_proxy)
        set pxpw_promoted to []
        set pxpw_state to pxpw_proxy
        while length(pxpw_state.waiting) > 0 and length(pxpw_state.inflight) < pxpw_state.max_inflight
            set pxpw_ticket to pxpw_state.waiting[0]
            set pxpw_ticket.state to "inflight"
            set pxpw_state.waiting to skip(pxpw_state.waiting, 1)
            set pxpw_state.inflight to push(pxpw_state.inflight, pxpw_ticket)
            set pxpw_promoted to push(pxpw_promoted, pxpw_ticket)
        end
        give back {ok: yes, proxy: pxpw_state, promoted: pxpw_promoted, message: ""}
    end

    to set_concurrency(pxsc_proxy, pxsc_max_inflight, pxsc_queue_limit)
        set pxsc_proxy.max_inflight to positive_count(pxsc_max_inflight, pxsc_proxy.max_inflight)
        set pxsc_proxy.queue_limit to non_negative_number(pxsc_queue_limit, pxsc_proxy.queue_limit)
        set pxsc_promoted to promote_waiting(pxsc_proxy)
        give back {ok: yes, proxy: pxsc_promoted.proxy, promoted: pxsc_promoted.promoted, message: ""}
    end

    to insert_waiting(pxiw_list, pxiw_ticket)
        set pxiw_out to []
        set pxiw_inserted to no
        set pxiw_priority to non_negative_number(record_number(pxiw_ticket, "priority", 0), 0)
        if is_list(pxiw_list) then
            for each pxiw_entry in pxiw_list
                if pxiw_inserted is no then
                    set pxiw_entry_priority to non_negative_number(record_number(pxiw_entry, "priority", 0), 0)
                    if pxiw_priority > pxiw_entry_priority then
                        set pxiw_out to push(pxiw_out, pxiw_ticket)
                        set pxiw_inserted to yes
                    end
                end
                set pxiw_out to push(pxiw_out, pxiw_entry)
            end
        end
        if pxiw_inserted is no then
            set pxiw_out to push(pxiw_out, pxiw_ticket)
        end
        give back pxiw_out
    end

    to begin_request_with(pxbw_proxy, pxbw_client, pxbw_options)
        set pxbw_priority to 0
        set pxbw_deadline to 0
        if is_record(pxbw_options) then
            set pxbw_priority to floor(non_negative_number(record_number(pxbw_options, "priority", 0), 0))
            set pxbw_deadline to non_negative_number(record_number(pxbw_options, "deadline", 0), 0)
        end
        set pxbw_id to pxbw_proxy.next_ticket
        set pxbw_ticket to {id: pxbw_id, client: pxbw_client, state: "inflight", started: pxbw_proxy.clock, priority: pxbw_priority, deadline: pxbw_deadline}
        if length(pxbw_proxy.inflight) < pxbw_proxy.max_inflight then
            set pxbw_ticket.state to "inflight"
            set pxbw_proxy.inflight to push(pxbw_proxy.inflight, pxbw_ticket)
            set pxbw_proxy.next_ticket to pxbw_id + 1
            set pxbw_proxy to bump_stat(pxbw_proxy, "admitted", 1)
            give back {ok: yes, proxy: pxbw_proxy, ticket: pxbw_ticket, state: "inflight", message: ""}
        end
        if length(pxbw_proxy.waiting) < pxbw_proxy.queue_limit then
            set pxbw_ticket.state to "waiting"
            set pxbw_proxy.waiting to insert_waiting(pxbw_proxy.waiting, pxbw_ticket)
            set pxbw_proxy.next_ticket to pxbw_id + 1
            set pxbw_proxy to bump_stat(pxbw_proxy, "queued", 1)
            give back {ok: yes, proxy: pxbw_proxy, ticket: pxbw_ticket, state: "waiting", message: ""}
        end
        set pxbw_proxy to bump_stat(pxbw_proxy, "queue_rejected", 1)
        give back {ok: no, proxy: pxbw_proxy, ticket: nothing, state: "rejected", message: "request queue is full"}
    end

    to begin_request(pxbr_proxy, pxbr_client)
        give back begin_request_with(pxbr_proxy, pxbr_client, {})
    end

    to remove_inflight(pxri_list, pxri_id)
        set pxri_out to []
        for each pxri_ticket in pxri_list
            if pxri_ticket.id is not pxri_id then
                set pxri_out to push(pxri_out, pxri_ticket)
            end
        end
        give back pxri_out
    end

    to remove_waiting(pxrw_list, pxrw_id)
        set pxrw_out to []
        for each pxrw_ticket in pxrw_list
            if pxrw_ticket.id is not pxrw_id then
                set pxrw_out to push(pxrw_out, pxrw_ticket)
            end
        end
        give back pxrw_out
    end

    to finish_request(pxfr_proxy, pxfr_id)
        set pxfr_found to no
        for each pxfr_ticket in pxfr_proxy.inflight
            if pxfr_ticket.id is pxfr_id then
                set pxfr_found to yes
            end
        end
        if pxfr_found is no then
            give back {ok: no, proxy: pxfr_proxy, completed: nothing, promoted: nothing, message: "unknown inflight ticket: " + to_text(pxfr_id)}
        end
        set pxfr_proxy.inflight to remove_inflight(pxfr_proxy.inflight, pxfr_id)
        set pxfr_proxy to bump_stat(pxfr_proxy, "completed", 1)
        set pxfr_promote to promote_waiting(pxfr_proxy)
        set pxfr_proxy to pxfr_promote.proxy
        set pxfr_promoted to nothing
        if length(pxfr_promote.promoted) > 0 then
            set pxfr_promoted to pxfr_promote.promoted[0]
        end
        give back {ok: yes, proxy: pxfr_proxy, completed: pxfr_id, promoted: pxfr_promoted, message: ""}
    end

    to cancel_request(pxcr_proxy, pxcr_id)
        set pxcr_inflight to length(pxcr_proxy.inflight)
        set pxcr_waiting to length(pxcr_proxy.waiting)
        set pxcr_proxy.inflight to remove_inflight(pxcr_proxy.inflight, pxcr_id)
        set pxcr_proxy.waiting to remove_waiting(pxcr_proxy.waiting, pxcr_id)
        if length(pxcr_proxy.inflight) is pxcr_inflight and length(pxcr_proxy.waiting) is pxcr_waiting then
            give back {ok: no, proxy: pxcr_proxy, cancelled: nothing, message: "unknown ticket: " + to_text(pxcr_id)}
        end
        set pxcr_proxy to bump_stat(pxcr_proxy, "cancelled", 1)
        set pxcr_promote to promote_waiting(pxcr_proxy)
        set pxcr_proxy to pxcr_promote.proxy
        give back {ok: yes, proxy: pxcr_proxy, cancelled: pxcr_id, promoted: pxcr_promote.promoted, message: ""}
    end

    to expire_requests(pxex_proxy)
        set pxex_inflight to []
        set pxex_waiting to []
        set pxex_expired to []
        for each pxex_ticket in pxex_proxy.inflight
            set pxex_deadline to non_negative_number(record_number(pxex_ticket, "deadline", 0), 0)
            if pxex_deadline > 0 and pxex_deadline <= pxex_proxy.clock then
                set pxex_expired to push(pxex_expired, pxex_ticket.id)
            else
                set pxex_inflight to push(pxex_inflight, pxex_ticket)
            end
        end
        for each pxex_ticket in pxex_proxy.waiting
            set pxex_deadline to non_negative_number(record_number(pxex_ticket, "deadline", 0), 0)
            if pxex_deadline > 0 and pxex_deadline <= pxex_proxy.clock then
                set pxex_expired to push(pxex_expired, pxex_ticket.id)
            else
                set pxex_waiting to push(pxex_waiting, pxex_ticket)
            end
        end
        set pxex_state to pxex_proxy
        set pxex_state.inflight to pxex_inflight
        set pxex_state.waiting to pxex_waiting
        if length(pxex_expired) > 0 then
            set pxex_state to bump_stat(pxex_state, "expired", length(pxex_expired))
            set pxex_state to bump_stat(pxex_state, "cancelled", length(pxex_expired))
            set pxex_promote to promote_waiting(pxex_state)
            set pxex_state to pxex_promote.proxy
            give back {ok: yes, proxy: pxex_state, expired: pxex_expired, promoted: pxex_promote.promoted, message: ""}
        end
        give back {ok: yes, proxy: pxex_state, expired: [], promoted: [], message: ""}
    end

    to cancel_client(pxcc_proxy, pxcc_client)
        set pxcc_inflight to []
        set pxcc_waiting to []
        set pxcc_cancelled to []
        for each pxcc_ticket in pxcc_proxy.inflight
            if pxcc_ticket.client is pxcc_client then
                set pxcc_cancelled to push(pxcc_cancelled, pxcc_ticket.id)
            else
                set pxcc_inflight to push(pxcc_inflight, pxcc_ticket)
            end
        end
        for each pxcc_ticket in pxcc_proxy.waiting
            if pxcc_ticket.client is pxcc_client then
                set pxcc_cancelled to push(pxcc_cancelled, pxcc_ticket.id)
            else
                set pxcc_waiting to push(pxcc_waiting, pxcc_ticket)
            end
        end
        if length(pxcc_cancelled) is 0 then
            give back {ok: no, proxy: pxcc_proxy, cancelled: [], promoted: [], message: "no tickets for client: " + to_text(pxcc_client)}
        end
        set pxcc_state to pxcc_proxy
        set pxcc_state.inflight to pxcc_inflight
        set pxcc_state.waiting to pxcc_waiting
        set pxcc_state to bump_stat(pxcc_state, "cancelled", length(pxcc_cancelled))
        set pxcc_promote to promote_waiting(pxcc_state)
        set pxcc_state to pxcc_promote.proxy
        give back {ok: yes, proxy: pxcc_state, cancelled: pxcc_cancelled, promoted: pxcc_promote.promoted, message: ""}
    end

    to scheduler_status(pxss_proxy)
        set pxss_available to pxss_proxy.max_inflight - length(pxss_proxy.inflight)
        if pxss_available < 0 then
            set pxss_available to 0
        end
        set pxss_oldest to nothing
        if length(pxss_proxy.waiting) > 0 then
            set pxss_oldest to pxss_proxy.waiting[0].id
        end
        give back {
            max_inflight: pxss_proxy.max_inflight,
            queue_limit: pxss_proxy.queue_limit,
            inflight: length(pxss_proxy.inflight),
            waiting: length(pxss_proxy.waiting),
            available: pxss_available,
            oldest_waiting: pxss_oldest,
            next_ticket: pxss_proxy.next_ticket,
            admitted: pxss_proxy.stats.admitted,
            queued: pxss_proxy.stats.queued,
            queue_rejected: pxss_proxy.stats.queue_rejected,
            completed: pxss_proxy.stats.completed,
            expired: pxss_proxy.stats.expired,
            cancelled: pxss_proxy.stats.cancelled
        }
    end

    // ---- command line -------------------------------------------------------

    to usage(pxus_marker)
        set pxus_lines to [
            SERVER_NAME + " - HTTP reverse proxy with health checks and WebSocket tunnelling",
            "",
            "Usage:",
            "  rb run src/rb-proxy.rb --upstream URL [--upstream URL...] --events FILE",
            "  rb run src/rb-proxy.rb --config FILE --events FILE",
            "  rb run src/rb-proxy.rb --upstream URL --route TARGET",
            "  rb run src/rb-proxy.rb --upstream URL --request FILE",
            "  rb run src/rb-proxy.rb --upstream URL --health",
            "  rb run src/rb-proxy.rb --upstream URL --health-round",
            "  rb run src/rb-proxy.rb --upstream URL --stats",
            "  rb run src/rb-proxy.rb --accept KEY",
            "  rb run src/rb-proxy.rb --load STATE --events FILE --save STATE",
            "  rb run src/rb-proxy.rb --verify-snapshot STATE",
            "  rb run src/rb-proxy.rb --repair-snapshot STATE",
            "  rb run src/rb-proxy.rb --verify-journal FILE",
            "  rb run src/rb-proxy.rb --repair-journal FILE",
            "  rb run src/rb-proxy.rb --load STATE --compact-journal FILE",
            "  rb run src/rb-proxy.rb --check-request FILE",
            "  rb run src/rb-proxy.rb --tick SECONDS --stats",
            "  rb run src/rb-proxy.rb --version",
            "  rb run src/rb-proxy.rb --help",
            "",
            "Options:",
            "  --upstream URL      add an upstream such as http://127.0.0.1:8081",
            "  --config FILE       load a JSON or TOML configuration object",
            "  --check-config FILE validate a configuration object and print a summary",
            "  --events FILE       replay a JSON list of proxy events",
            "  --journal FILE      replay a checksummed append-only journal first",
            "  --journal-resilient FILE replay a journal and skip corrupt middle records",
            "  --load FILE         load a checksummed state snapshot before running",
            "  --snapshot FILE     alias for --load",
            "  --state FILE        alias for --load",
            "  --save FILE         save a checksummed state snapshot after running",
            "  --verify-snapshot FILE validate a snapshot and print its metadata",
            "  --snapshot-info FILE alias for --verify-snapshot",
            "  --repair-snapshot FILE promote a valid backup over a corrupt snapshot",
            "  --verify-journal FILE validate journal records and byte offsets",
            "  --repair-journal FILE drop a corrupt or truncated journal tail",
            "  --compact-journal FILE replace a journal with a replayable checkpoint",
            "  --recover           recover from --recover-snapshot/--recover-journal",
            "  --recover-resilient recover and degrade to any usable source",
            "  --recover-snapshot FILE snapshot source for --recover",
            "  --recover-journal FILE  journal source for --recover",
            "  --scheduler         print the request scheduler status",
            "  --print-config      print the effective tuning configuration",
            "  --check-request FILE parse and validate a raw HTTP request",
            "  --tick SECONDS      advance the clock and report due health checks",
            "  --expire            expire scheduler tickets whose deadline has passed",
            "  --route TARGET      route one request through the pool",
            "  --method METHOD     HTTP method used by --route (default GET)",
            "  --request FILE      parse and route one raw HTTP request",
            "  --health            print the next round-robin health check",
            "  --health-round      print one health check for every active upstream",
            "  --stats             print the proxy statistics object",
            "  --list-upstreams    print every upstream and its health counters",
            "  --select            print the next round-robin upstream selection",
            "  --remove-upstream ID remove an upstream by id or URL",
            "  --activate ID       mark an upstream active and due",
            "  --deactivate ID     drain an upstream from rotation",
            "  --reset-health ID   clear an upstream's health counters",
            "  --accept KEY        print Sec-WebSocket-Accept for a client key",
            "  --max-inflight N    set the concurrent request admission limit",
            "  --queue-limit N     set the waiting request queue limit",
            "  --retry-limit N     record the failover retry budget",
            "  --retry-backoff N   record the failover retry backoff",
            "  --health-path PATH  override the health check path",
            "  --health-method M   override the health check method",
            "  --healthy-after N   successes needed to mark an upstream healthy",
            "  --unhealthy-after N failures needed to mark an upstream unhealthy",
            "  --check-interval N  seconds between scheduled health checks",
            "  --max-frame N       maximum WebSocket frame payload",
            "  --max-input N       maximum WebSocket input buffer",
            "  --version           print the proxy name and version",
            "  --help              show this help",
            "",
            "Redblue has no TCP listener API, so the proxy is driven by parsed",
            "requests and deterministic events.  See README.md and",
            "docs/ledger/rb-proxy.md for the core limitation."
        ]
        give back join(pxus_lines, "\n")
    end

    to read_file_text(pxrf_path)
        set pxrf_text to ""
        try
            set pxrf_text to files.read(pxrf_path)
        catch error of Error pxrf_problem
            give back {ok: no, text: "", message: pxrf_problem.message}
        end
        give back {ok: yes, text: pxrf_text, message: ""}
    end

    to parse_config_text(pxct_text)
        set pxct_clean to trim(pxct_text)
        if pxct_clean is "" then
            give back {ok: no, value: nothing, message: "configuration is empty"}
        end
        set pxct_value to nothing
        try
            if starts_with(pxct_clean, "{") or starts_with(pxct_clean, "[") then
                set pxct_value to json.parse(pxct_clean)
            else
                set pxct_value to toml.parse(pxct_clean)
            end
        catch error of Error pxct_problem
            give back {ok: no, value: nothing, message: "cannot parse configuration: " + pxct_problem.message}
        end
        give back {ok: yes, value: pxct_value, message: ""}
    end

    to route_summary(pxrs_handled)
        set pxrs_upstream to nothing
        if pxrs_handled.upstream is not nothing then
            set pxrs_upstream to pxrs_handled.upstream.id
        end
        set pxrs_target to nothing
        if is_record(pxrs_handled.forwarded) then
            set pxrs_target to pxrs_handled.forwarded.target
        end
        set pxrs_status to 0
        if is_record(pxrs_handled.response) then
            set pxrs_status to pxrs_handled.response.status
        end
        give back {ok: pxrs_handled.ok, action: pxrs_handled.action, upstream: pxrs_upstream, target: pxrs_target, status: pxrs_status, message: pxrs_handled.message}
    end

    to upstream_status(pxups_upstream)
        give back {
            id: pxups_upstream.id,
            url: pxups_upstream.url,
            active: pxups_upstream.active,
            healthy: pxups_upstream.healthy,
            requests: pxups_upstream.requests,
            checks: pxups_upstream.checks,
            failures: pxups_upstream.failures,
            failures_total: pxups_upstream.failures_total,
            last_status: pxups_upstream.last_status,
            next_check: pxups_upstream.next_check
        }
    end

    to upstream_statuses(pxuls_proxy)
        set pxuls_items to []
        if is_list(pxuls_proxy.upstreams) then
            for each pxuls_upstream in pxuls_proxy.upstreams
                set pxuls_items to push(pxuls_items, upstream_status(pxuls_upstream))
            end
        end
        give back pxuls_items
    end

    to save_if_requested(pxsi_proxy, pxsi_path)
        if pxsi_path is nothing then
            give back {ok: yes, proxy: pxsi_proxy, saved: no, message: ""}
        end
        set pxsi_saved to save_snapshot(pxsi_proxy, pxsi_path)
        if pxsi_saved.ok is no then
            give back {ok: no, proxy: pxsi_saved.proxy, saved: no, message: pxsi_saved.message}
        end
        give back {ok: yes, proxy: pxsi_saved.proxy, saved: yes, message: ""}
    end

    to complete_command(pxccom_proxy, pxccom_path, pxccom_ok, pxccom_output, pxccom_message)
        if pxccom_path is not nothing then
            set pxccom_saved to save_if_requested(pxccom_proxy, pxccom_path)
            if pxccom_saved.ok is no then
                give back {ok: no, output: "", message: pxccom_saved.message}
            end
        end
        give back {ok: pxccom_ok, output: pxccom_output, message: pxccom_message}
    end

    to append_journal_events(pxaj_proxy, pxaj_path, pxaj_events)
        set pxaj_path_ok to no
        if is_text(pxaj_path) then
            if trim(pxaj_path) is not "" then
                set pxaj_path_ok to yes
            end
        end
        if pxaj_path_ok is no or not is_list(pxaj_events) then
            give back {ok: yes, proxy: pxaj_proxy, appended: 0, message: ""}
        end
        set pxaj_state to pxaj_proxy
        set pxaj_count to 0
        for each pxaj_event in pxaj_events
            set pxaj_appended to journal_append(pxaj_path, pxaj_event)
            if pxaj_appended.ok is no then
                give back {ok: no, proxy: pxaj_state, appended: pxaj_count, message: pxaj_appended.message}
            end
            set pxaj_state to bump_stat(pxaj_state, "journal_appends", 1)
            set pxaj_state.journal_path to pxaj_path
            set pxaj_count to pxaj_count + 1
        end
        give back {ok: yes, proxy: pxaj_state, appended: pxaj_count, message: ""}
    end

    to command_number(pxcn_arguments, pxcn_index, pxcn_option)
        if pxcn_index + 1 >= length(pxcn_arguments) then
            give back {ok: no, value: nothing, message: pxcn_option + " needs a number"}
        end
        set pxcn_value to parse_int(pxcn_arguments[pxcn_index + 1])
        if pxcn_value is nothing then
            give back {ok: no, value: nothing, message: pxcn_option + " needs a number"}
        end
        give back {ok: yes, value: pxcn_value, message: ""}
    end

    to command_text(pxcxt_arguments, pxcxt_index, pxcxt_option)
        if pxcxt_index + 1 >= length(pxcxt_arguments) then
            give back {ok: no, value: nothing, message: pxcxt_option + " needs a value"}
        end
        give back {ok: yes, value: pxcxt_arguments[pxcxt_index + 1], message: ""}
    end

    to run_command(pxrc_arguments)
        if not is_list(pxrc_arguments) then
            give back {ok: no, output: "", message: "arguments must be a list"}
        end
        if length(pxrc_arguments) is 0 then
            give back {ok: yes, output: usage(0), message: ""}
        end
        set pxrc_proxy to new_proxy(0)
        set pxrc_events_path to nothing
        set pxrc_request_path to nothing
        set pxrc_route to nothing
        set pxrc_accept to nothing
        set pxrc_save_path to nothing
        set pxrc_check_config to nothing
        set pxrc_verify_snapshot to nothing
        set pxrc_repair_snapshot to nothing
        set pxrc_verify_journal to nothing
        set pxrc_repair_journal to nothing
        set pxrc_compact_journal to nothing
        set pxrc_check_request to nothing
        set pxrc_recover_snapshot to nothing
        set pxrc_recover_journal to nothing
        set pxrc_recover_resilient to no
        set pxrc_recover_requested to no
        set pxrc_scheduler to no
        set pxrc_print_config to no
        set pxrc_expire to no
        set pxrc_tick_report to nothing
        set pxrc_method to "GET"
        set pxrc_health to no
        set pxrc_health_round to no
        set pxrc_stats to no
        set pxrc_list to no
        set pxrc_select to no
        set pxrc_operation_done to no
        set pxrc_version to no
        set pxrc_i to 0
        while pxrc_i < length(pxrc_arguments)
            set pxrc_option to pxrc_arguments[pxrc_i]
            if pxrc_option is "help" or pxrc_option is "--help" or pxrc_option is "-h" then
                give back {ok: yes, output: usage(0), message: ""}
            else if pxrc_option is "version" or pxrc_option is "--version" or pxrc_option is "-v" then
                set pxrc_version to yes
                set pxrc_i to pxrc_i + 1
            else if pxrc_option is "--upstream" then
                if pxrc_i + 1 >= length(pxrc_arguments) then
                    give back {ok: no, output: "", message: "--upstream needs a URL"}
                end
                set pxrc_added to add_upstream(pxrc_proxy, pxrc_arguments[pxrc_i + 1])
                if pxrc_added.ok is no then
                    give back {ok: no, output: "", message: pxrc_added.message}
                end
                set pxrc_proxy to pxrc_added.proxy
                set pxrc_i to pxrc_i + 2
            else if pxrc_option is "--config" then
                if pxrc_i + 1 >= length(pxrc_arguments) then
                    give back {ok: no, output: "", message: "--config needs a file"}
                end
                set pxrc_config_path to pxrc_arguments[pxrc_i + 1]
                if files.exists(pxrc_config_path) is no then
                    give back {ok: no, output: "", message: "config file not found: " + pxrc_config_path}
                end
                set pxrc_config_read to read_file_text(pxrc_config_path)
                if pxrc_config_read.ok is no then
                    give back {ok: no, output: "", message: "cannot read " + pxrc_config_path + ": " + pxrc_config_read.message}
                end
                set pxrc_config_parsed to parse_config_text(pxrc_config_read.text)
                if pxrc_config_parsed.ok is no then
                    give back {ok: no, output: "", message: pxrc_config_parsed.message}
                end
                set pxrc_applied to apply_config(pxrc_proxy, pxrc_config_parsed.value)
                if pxrc_applied.ok is no then
                    give back {ok: no, output: "", message: pxrc_applied.message}
                end
                set pxrc_proxy to pxrc_applied.proxy
                set pxrc_i to pxrc_i + 2
            else if pxrc_option is "--check-config" then
                if pxrc_i + 1 >= length(pxrc_arguments) then
                    give back {ok: no, output: "", message: "--check-config needs a file"}
                end
                set pxrc_check_config to pxrc_arguments[pxrc_i + 1]
                set pxrc_i to pxrc_i + 2
            else if pxrc_option is "--load" or pxrc_option is "--snapshot" or pxrc_option is "--state" then
                if pxrc_i + 1 >= length(pxrc_arguments) then
                    give back {ok: no, output: "", message: pxrc_option + " needs a file"}
                end
                set pxrc_loaded to load_snapshot(pxrc_proxy, pxrc_arguments[pxrc_i + 1])
                if pxrc_loaded.ok is no then
                    give back {ok: no, output: "", message: pxrc_loaded.message}
                end
                set pxrc_proxy to pxrc_loaded.proxy
                set pxrc_i to pxrc_i + 2
            else if pxrc_option is "--save" then
                if pxrc_i + 1 >= length(pxrc_arguments) then
                    give back {ok: no, output: "", message: "--save needs a file"}
                end
                set pxrc_save_path to pxrc_arguments[pxrc_i + 1]
                set pxrc_i to pxrc_i + 2
            else if pxrc_option is "--verify-snapshot" or pxrc_option is "--snapshot-info" then
                set pxrc_text_result to command_text(pxrc_arguments, pxrc_i, pxrc_option)
                if pxrc_text_result.ok is no then
                    give back {ok: no, output: "", message: pxrc_text_result.message}
                end
                set pxrc_verify_snapshot to pxrc_text_result.value
                set pxrc_i to pxrc_i + 2
            else if pxrc_option is "--repair-snapshot" then
                set pxrc_text_result to command_text(pxrc_arguments, pxrc_i, pxrc_option)
                if pxrc_text_result.ok is no then
                    give back {ok: no, output: "", message: pxrc_text_result.message}
                end
                set pxrc_repair_snapshot to pxrc_text_result.value
                set pxrc_i to pxrc_i + 2
            else if pxrc_option is "--verify-journal" then
                set pxrc_text_result to command_text(pxrc_arguments, pxrc_i, pxrc_option)
                if pxrc_text_result.ok is no then
                    give back {ok: no, output: "", message: pxrc_text_result.message}
                end
                set pxrc_verify_journal to pxrc_text_result.value
                set pxrc_i to pxrc_i + 2
            else if pxrc_option is "--repair-journal" then
                set pxrc_text_result to command_text(pxrc_arguments, pxrc_i, pxrc_option)
                if pxrc_text_result.ok is no then
                    give back {ok: no, output: "", message: pxrc_text_result.message}
                end
                set pxrc_repair_journal to pxrc_text_result.value
                set pxrc_i to pxrc_i + 2
            else if pxrc_option is "--compact-journal" then
                set pxrc_text_result to command_text(pxrc_arguments, pxrc_i, pxrc_option)
                if pxrc_text_result.ok is no then
                    give back {ok: no, output: "", message: pxrc_text_result.message}
                end
                set pxrc_compact_journal to pxrc_text_result.value
                set pxrc_i to pxrc_i + 2
            else if pxrc_option is "--recover" then
                set pxrc_recover_requested to yes
                set pxrc_recover_resilient to no
                set pxrc_i to pxrc_i + 1
            else if pxrc_option is "--recover-resilient" then
                set pxrc_recover_requested to yes
                set pxrc_recover_resilient to yes
                set pxrc_i to pxrc_i + 1
            else if pxrc_option is "--recover-snapshot" then
                set pxrc_text_result to command_text(pxrc_arguments, pxrc_i, pxrc_option)
                if pxrc_text_result.ok is no then
                    give back {ok: no, output: "", message: pxrc_text_result.message}
                end
                set pxrc_recover_snapshot to pxrc_text_result.value
                set pxrc_recover_requested to yes
                set pxrc_i to pxrc_i + 2
            else if pxrc_option is "--recover-journal" then
                set pxrc_text_result to command_text(pxrc_arguments, pxrc_i, pxrc_option)
                if pxrc_text_result.ok is no then
                    give back {ok: no, output: "", message: pxrc_text_result.message}
                end
                set pxrc_recover_journal to pxrc_text_result.value
                set pxrc_recover_requested to yes
                set pxrc_i to pxrc_i + 2
            else if pxrc_option is "--check-request" then
                set pxrc_text_result to command_text(pxrc_arguments, pxrc_i, pxrc_option)
                if pxrc_text_result.ok is no then
                    give back {ok: no, output: "", message: pxrc_text_result.message}
                end
                set pxrc_check_request to pxrc_text_result.value
                set pxrc_i to pxrc_i + 2
            else if pxrc_option is "--tick" then
                set pxrc_number to command_number(pxrc_arguments, pxrc_i, pxrc_option)
                if pxrc_number.ok is no then
                    give back {ok: no, output: "", message: pxrc_number.message}
                end
                set pxrc_tick_result to tick(pxrc_proxy, pxrc_number.value)
                set pxrc_proxy to pxrc_tick_result.proxy
                set pxrc_tick_report to {clock: pxrc_proxy.clock, checks: pxrc_tick_result.checks}
                set pxrc_i to pxrc_i + 2
            else if pxrc_option is "--scheduler" then
                set pxrc_scheduler to yes
                set pxrc_i to pxrc_i + 1
            else if pxrc_option is "--print-config" then
                set pxrc_print_config to yes
                set pxrc_i to pxrc_i + 1
            else if pxrc_option is "--expire" then
                set pxrc_expire to yes
                set pxrc_i to pxrc_i + 1
            else if pxrc_option is "--journal" or pxrc_option is "--journal-resilient" then
                if pxrc_i + 1 >= length(pxrc_arguments) then
                    give back {ok: no, output: "", message: pxrc_option + " needs a file"}
                end
                set pxrc_journal_path to pxrc_arguments[pxrc_i + 1]
                set pxrc_journal_replayed to no
                if files.exists(pxrc_journal_path) is yes then
                    if pxrc_option is "--journal-resilient" then
                        set pxrc_journal_run to journal_replay_resilient(pxrc_proxy, pxrc_journal_path)
                    else
                        set pxrc_journal_run to journal_replay(pxrc_proxy, pxrc_journal_path)
                    end
                    set pxrc_proxy to pxrc_journal_run.proxy
                    if pxrc_journal_run.ok is no then
                        give back {ok: no, output: "", message: pxrc_journal_run.message}
                    end
                    set pxrc_journal_replayed to yes
                end
                if pxrc_journal_replayed is no then
                    set pxrc_proxy.journal_path to pxrc_journal_path
                end
                set pxrc_i to pxrc_i + 2
            else if pxrc_option is "--events" then
                if pxrc_i + 1 >= length(pxrc_arguments) then
                    give back {ok: no, output: "", message: "--events needs a file"}
                end
                set pxrc_events_path to pxrc_arguments[pxrc_i + 1]
                set pxrc_i to pxrc_i + 2
            else if pxrc_option is "--request" then
                if pxrc_i + 1 >= length(pxrc_arguments) then
                    give back {ok: no, output: "", message: "--request needs a file"}
                end
                set pxrc_request_path to pxrc_arguments[pxrc_i + 1]
                set pxrc_i to pxrc_i + 2
            else if pxrc_option is "--route" then
                if pxrc_i + 1 >= length(pxrc_arguments) then
                    give back {ok: no, output: "", message: "--route needs a target"}
                end
                set pxrc_route to pxrc_arguments[pxrc_i + 1]
                set pxrc_i to pxrc_i + 2
            else if pxrc_option is "--method" then
                set pxrc_method_result to command_text(pxrc_arguments, pxrc_i, "--method")
                if pxrc_method_result.ok is no then
                    give back {ok: no, output: "", message: pxrc_method_result.message}
                end
                set pxrc_method to uppercase(trim(pxrc_method_result.value))
                if not is_token_text(pxrc_method) then
                    give back {ok: no, output: "", message: "--method needs a valid HTTP token"}
                end
                set pxrc_i to pxrc_i + 2
            else if pxrc_option is "--accept" then
                if pxrc_i + 1 >= length(pxrc_arguments) then
                    give back {ok: no, output: "", message: "--accept needs a key"}
                end
                set pxrc_accept to pxrc_arguments[pxrc_i + 1]
                set pxrc_i to pxrc_i + 2
            else if pxrc_option is "--health" or pxrc_option is "health" then
                set pxrc_health to yes
                set pxrc_i to pxrc_i + 1
            else if pxrc_option is "--health-round" then
                set pxrc_health_round to yes
                set pxrc_i to pxrc_i + 1
            else if pxrc_option is "--stats" then
                set pxrc_stats to yes
                set pxrc_i to pxrc_i + 1
            else if pxrc_option is "--list-upstreams" or pxrc_option is "--list" then
                set pxrc_list to yes
                set pxrc_i to pxrc_i + 1
            else if pxrc_option is "--select" then
                set pxrc_select to yes
                set pxrc_i to pxrc_i + 1
            else if pxrc_option is "--remove-upstream" or pxrc_option is "--activate" or pxrc_option is "--deactivate" or pxrc_option is "--reset-health" then
                set pxrc_text_result to command_text(pxrc_arguments, pxrc_i, pxrc_option)
                if pxrc_text_result.ok is no then
                    give back {ok: no, output: "", message: pxrc_text_result.message}
                end
                set pxrc_operation_id to parse_int(pxrc_text_result.value)
                if pxrc_operation_id is nothing then
                    set pxrc_operation_id to pxrc_text_result.value
                end
                set pxrc_operation_result to {ok: no, proxy: pxrc_proxy, message: "unknown upstream operation"}
                if pxrc_option is "--remove-upstream" then
                    set pxrc_operation_result to remove_upstream(pxrc_proxy, pxrc_operation_id)
                else if pxrc_option is "--activate" then
                    set pxrc_operation_result to activate_upstream(pxrc_proxy, pxrc_operation_id)
                else if pxrc_option is "--deactivate" then
                    set pxrc_operation_result to deactivate_upstream(pxrc_proxy, pxrc_operation_id)
                else if pxrc_option is "--reset-health" then
                    set pxrc_operation_result to reset_upstream_health(pxrc_proxy, pxrc_operation_id)
                end
                set pxrc_proxy to pxrc_operation_result.proxy
                if pxrc_operation_result.ok is no then
                    give back {ok: no, output: "", message: pxrc_operation_result.message}
                end
                set pxrc_operation_done to yes
                set pxrc_i to pxrc_i + 2
            else if pxrc_option is "--max-inflight" or pxrc_option is "--queue-limit" or pxrc_option is "--retry-limit" or pxrc_option is "--retry-backoff" or pxrc_option is "--healthy-after" or pxrc_option is "--unhealthy-after" or pxrc_option is "--check-interval" or pxrc_option is "--max-frame" or pxrc_option is "--max-input" then
                set pxrc_number to command_number(pxrc_arguments, pxrc_i, pxrc_option)
                if pxrc_number.ok is no then
                    give back {ok: no, output: "", message: pxrc_number.message}
                end
                set pxrc_tuning to {}
                if pxrc_option is "--max-inflight" then
                    set pxrc_tuning to {max_inflight: pxrc_number.value}
                else if pxrc_option is "--queue-limit" then
                    set pxrc_tuning to {queue_limit: pxrc_number.value}
                else if pxrc_option is "--retry-limit" then
                    set pxrc_tuning to {retry_limit: pxrc_number.value}
                else if pxrc_option is "--retry-backoff" then
                    set pxrc_tuning to {retry_backoff: pxrc_number.value}
                else if pxrc_option is "--healthy-after" then
                    set pxrc_tuning to {healthy_after: pxrc_number.value}
                else if pxrc_option is "--unhealthy-after" then
                    set pxrc_tuning to {unhealthy_after: pxrc_number.value}
                else if pxrc_option is "--check-interval" then
                    set pxrc_tuning to {check_interval: pxrc_number.value}
                else if pxrc_option is "--max-frame" then
                    set pxrc_tuning to {max_frame: pxrc_number.value}
                else if pxrc_option is "--max-input" then
                    set pxrc_tuning to {max_input: pxrc_number.value}
                end
                set pxrc_tuned to apply_config(pxrc_proxy, pxrc_tuning)
                if pxrc_tuned.ok is no then
                    give back {ok: no, output: "", message: pxrc_tuned.message}
                end
                set pxrc_proxy to pxrc_tuned.proxy
                set pxrc_i to pxrc_i + 2
            else if pxrc_option is "--health-path" or pxrc_option is "--health-method" then
                set pxrc_text_result to command_text(pxrc_arguments, pxrc_i, pxrc_option)
                if pxrc_text_result.ok is no then
                    give back {ok: no, output: "", message: pxrc_text_result.message}
                end
                set pxrc_tuning to {}
                if pxrc_option is "--health-path" then
                    set pxrc_tuning to {health_path: pxrc_text_result.value}
                else
                    set pxrc_tuning to {health_method: pxrc_text_result.value}
                end
                set pxrc_tuned to apply_config(pxrc_proxy, pxrc_tuning)
                if pxrc_tuned.ok is no then
                    give back {ok: no, output: "", message: pxrc_tuned.message}
                end
                set pxrc_proxy to pxrc_tuned.proxy
                set pxrc_i to pxrc_i + 2
            else
                give back {ok: no, output: "", message: "unknown option: " + pxrc_option + ". Try --help."}
            end
        end
        if pxrc_version is yes then
            give back {ok: yes, output: SERVER_NAME + " " + SERVER_VERSION, message: ""}
        end
        if pxrc_verify_snapshot is not nothing then
            set pxrc_snapshot_check to snapshot_verify(pxrc_verify_snapshot)
            give back {ok: pxrc_snapshot_check.ok, output: json.stringify(pxrc_snapshot_check), message: pxrc_snapshot_check.message}
        end
        if pxrc_repair_snapshot is not nothing then
            set pxrc_snapshot_fix to snapshot_repair(pxrc_repair_snapshot)
            give back {ok: pxrc_snapshot_fix.ok, output: json.stringify(pxrc_snapshot_fix), message: pxrc_snapshot_fix.message}
        end
        if pxrc_verify_journal is not nothing then
            set pxrc_journal_check to journal_verify(pxrc_verify_journal)
            give back {ok: pxrc_journal_check.ok, output: json.stringify(pxrc_journal_check), message: pxrc_journal_check.message}
        end
        if pxrc_repair_journal is not nothing then
            set pxrc_journal_fix to journal_repair(pxrc_repair_journal)
            give back {ok: pxrc_journal_fix.ok, output: json.stringify(pxrc_journal_fix), message: pxrc_journal_fix.message}
        end
        if pxrc_compact_journal is not nothing then
            set pxrc_compacted to journal_compact(pxrc_proxy, pxrc_compact_journal)
            set pxrc_proxy to pxrc_compacted.proxy
            set pxrc_compact_summary to {ok: pxrc_compacted.ok, path: pxrc_compacted.path, records: pxrc_compacted.records, bytes: pxrc_compacted.bytes, upstreams: pxrc_compacted.upstreams, backup: pxrc_compacted.backup, message: pxrc_compacted.message}
            give back complete_command(pxrc_compacted.proxy, pxrc_save_path, pxrc_compacted.ok, json.stringify(pxrc_compact_summary), pxrc_compacted.message)
        end
        if pxrc_recover_requested is yes then
            set pxrc_snapshot_source to pxrc_recover_snapshot
            set pxrc_journal_source to pxrc_recover_journal
            if pxrc_snapshot_source is nothing then
                set pxrc_snapshot_source to pxrc_save_path
            end
            if pxrc_journal_source is nothing then
                set pxrc_journal_source to pxrc_proxy.journal_path
            end
            set pxrc_snapshot_source_ok to no
            if is_text(pxrc_snapshot_source) then
                if trim(pxrc_snapshot_source) is not "" then
                    set pxrc_snapshot_source_ok to yes
                end
            end
            set pxrc_journal_source_ok to no
            if is_text(pxrc_journal_source) then
                if trim(pxrc_journal_source) is not "" then
                    set pxrc_journal_source_ok to yes
                end
            end
            if pxrc_snapshot_source_ok is no and pxrc_journal_source_ok is no then
                give back {ok: no, output: "", message: "--recover needs --recover-snapshot or --recover-journal"}
            end
            if pxrc_snapshot_source_ok is no then
                set pxrc_snapshot_source to nothing
            end
            if pxrc_journal_source_ok is no then
                set pxrc_journal_source to nothing
            end
            if pxrc_recover_resilient is yes then
                set pxrc_recovered to recover_proxy_resilient(pxrc_proxy, pxrc_snapshot_source, pxrc_journal_source)
            else
                set pxrc_recovered to recover_proxy(pxrc_proxy, pxrc_snapshot_source, pxrc_journal_source)
            end
            set pxrc_proxy to pxrc_recovered.proxy
            set pxrc_recover_summary to {
                ok: pxrc_recovered.ok,
                snapshot: pxrc_recovered.snapshot,
                journal: pxrc_recovered.journal,
                degraded: record_bool(pxrc_recovered, "degraded", no),
                warnings: record_list(pxrc_recovered, "warnings"),
                applied: record_number(pxrc_recovered, "applied", 0),
                skipped: record_number(pxrc_recovered, "skipped", 0),
                upstreams: length(pxrc_recovered.proxy.upstreams),
                message: pxrc_recovered.message
            }
            if pxrc_recovered.ok is no then
                give back {ok: no, output: json.stringify(pxrc_recover_summary), message: pxrc_recovered.message}
            end
            if pxrc_save_path is nothing and pxrc_check_request is nothing and pxrc_request_path is nothing and pxrc_route is nothing and pxrc_events_path is nothing and pxrc_health is no and pxrc_health_round is no and pxrc_stats is no and pxrc_list is no and pxrc_select is no and pxrc_scheduler is no and pxrc_print_config is no and pxrc_expire is no and pxrc_tick_report is nothing then
                give back {ok: yes, output: json.stringify(pxrc_recover_summary), message: ""}
            end
        end
        if pxrc_print_config is yes then
            set pxrc_config_summary to {
                ok: yes,
                health_path: pxrc_proxy.health_path,
                health_method: pxrc_proxy.health_method,
                healthy_after: pxrc_proxy.healthy_after,
                unhealthy_after: pxrc_proxy.unhealthy_after,
                check_interval: pxrc_proxy.check_interval,
                max_frame: pxrc_proxy.max_frame,
                max_input: pxrc_proxy.max_input,
                max_inflight: pxrc_proxy.max_inflight,
                queue_limit: pxrc_proxy.queue_limit,
                retry_limit: pxrc_proxy.retry_limit,
                retry_backoff: pxrc_proxy.retry_backoff,
                upstreams: length(pxrc_proxy.upstreams)
            }
            give back complete_command(pxrc_proxy, pxrc_save_path, yes, json.stringify(pxrc_config_summary), "")
        end
        if pxrc_scheduler is yes then
            give back complete_command(pxrc_proxy, pxrc_save_path, yes, json.stringify(scheduler_status(pxrc_proxy)), "")
        end
        if pxrc_expire is yes then
            set pxrc_expired to expire_requests(pxrc_proxy)
            set pxrc_proxy to pxrc_expired.proxy
            set pxrc_expire_summary to {ok: pxrc_expired.ok, expired: pxrc_expired.expired, promoted: pxrc_expired.promoted, message: pxrc_expired.message}
            give back complete_command(pxrc_expired.proxy, pxrc_save_path, pxrc_expired.ok, json.stringify(pxrc_expire_summary), pxrc_expired.message)
        end
        if pxrc_check_request is not nothing then
            if files.exists(pxrc_check_request) is no then
                give back {ok: no, output: "", message: "request file not found: " + pxrc_check_request}
            end
            set pxrc_check_request_read to read_file_text(pxrc_check_request)
            if pxrc_check_request_read.ok is no then
                give back {ok: no, output: "", message: "cannot read " + pxrc_check_request + ": " + pxrc_check_request_read.message}
            end
            set pxrc_check_request_parsed to parse_http_request(pxrc_check_request_read.text)
            if pxrc_check_request_parsed.ok is no then
                set pxrc_check_request_bad to {ok: no, need_more: pxrc_check_request_parsed.need_more, message: pxrc_check_request_parsed.message}
                give back {ok: no, output: json.stringify(pxrc_check_request_bad), message: pxrc_check_request_parsed.message}
            end
            set pxrc_check_request_good to {
                ok: yes,
                method: pxrc_check_request_parsed.request.method,
                path: pxrc_check_request_parsed.request.path,
                query: pxrc_check_request_parsed.request.query,
                headers: length(pxrc_check_request_parsed.request.headers),
                body_bytes: byte_length(pxrc_check_request_parsed.request.body)
            }
            give back {ok: yes, output: json.stringify(pxrc_check_request_good), message: ""}
        end
        if pxrc_check_config is not nothing then
            if files.exists(pxrc_check_config) is no then
                give back {ok: no, output: "", message: "config file not found: " + pxrc_check_config}
            end
            set pxrc_check_read to read_file_text(pxrc_check_config)
            if pxrc_check_read.ok is no then
                give back {ok: no, output: "", message: "cannot read " + pxrc_check_config + ": " + pxrc_check_read.message}
            end
            set pxrc_check_parsed to parse_config_text(pxrc_check_read.text)
            if pxrc_check_parsed.ok is no then
                give back {ok: no, output: "", message: pxrc_check_parsed.message}
            end
            set pxrc_check_applied to proxy_from_config(pxrc_check_parsed.value)
            if pxrc_check_applied.ok is no then
                give back {ok: no, output: "", message: pxrc_check_applied.message}
            end
            set pxrc_check_summary to {
                ok: yes,
                upstreams: length(pxrc_check_applied.proxy.upstreams),
                health_path: pxrc_check_applied.proxy.health_path,
                health_method: pxrc_check_applied.proxy.health_method,
                healthy_after: pxrc_check_applied.proxy.healthy_after,
                unhealthy_after: pxrc_check_applied.proxy.unhealthy_after
            }
            give back {ok: yes, output: json.stringify(pxrc_check_summary), message: ""}
        end
        if pxrc_list is yes then
            give back complete_command(pxrc_proxy, pxrc_save_path, yes, json.stringify({ok: yes, upstreams: upstream_statuses(pxrc_proxy)}), "")
        end
        if pxrc_select is yes then
            set pxrc_selected to select_upstream(pxrc_proxy)
            set pxrc_selected_id to nothing
            set pxrc_selected_url to nothing
            if pxrc_selected.upstream is not nothing then
                set pxrc_selected_id to pxrc_selected.upstream.id
                set pxrc_selected_url to pxrc_selected.upstream.url
            end
            give back complete_command(pxrc_selected.proxy, pxrc_save_path, pxrc_selected.ok, json.stringify({ok: pxrc_selected.ok, id: pxrc_selected_id, url: pxrc_selected_url, message: pxrc_selected.message}), pxrc_selected.message)
        end
        if pxrc_accept is not nothing then
            give back {ok: yes, output: websocket_accept_key(pxrc_accept), message: ""}
        end
        if pxrc_health is yes then
            set pxrc_check to next_health_check(pxrc_proxy)
            if pxrc_check.ok is no then
                give back {ok: no, output: "", message: pxrc_check.message}
            end
            give back complete_command(pxrc_check.proxy, pxrc_save_path, yes, json.stringify(pxrc_check.check), "")
        end
        if pxrc_health_round is yes then
            set pxrc_round to health_check_round(pxrc_proxy)
            give back complete_command(pxrc_round.proxy, pxrc_save_path, pxrc_round.ok, json.stringify(pxrc_round.checks), pxrc_round.message)
        end
        if pxrc_stats is yes then
            give back complete_command(pxrc_proxy, pxrc_save_path, yes, json.stringify(pxrc_proxy.stats), "")
        end
        if pxrc_route is not nothing then
            set pxrc_parsed_target to parse_target(pxrc_route)
            set pxrc_request to {
                method: pxrc_method,
                target: pxrc_parsed_target.target,
                path: pxrc_parsed_target.path,
                query: pxrc_parsed_target.query,
                query_params: parse_query(pxrc_parsed_target.query),
                version: "HTTP/1.1",
                headers: [],
                body: "",
                params: [],
                client: "cli"
            }
            set pxrc_handled to handle_request(pxrc_proxy, pxrc_request)
            set pxrc_saved to save_if_requested(pxrc_handled.proxy, pxrc_save_path)
            if pxrc_saved.ok is no then
                give back {ok: no, output: "", message: pxrc_saved.message}
            end
            give back {ok: pxrc_handled.ok, output: json.stringify(route_summary(pxrc_handled)), message: pxrc_handled.message}
        end
        if pxrc_request_path is not nothing then
            if files.exists(pxrc_request_path) is no then
                give back {ok: no, output: "", message: "request file not found: " + pxrc_request_path}
            end
            set pxrc_request_read to read_file_text(pxrc_request_path)
            if pxrc_request_read.ok is no then
                give back {ok: no, output: "", message: "cannot read " + pxrc_request_path + ": " + pxrc_request_read.message}
            end
            set pxrc_parsed to parse_http_request(pxrc_request_read.text)
            if pxrc_parsed.ok is no then
                give back {ok: no, output: "", message: "cannot parse request: " + pxrc_parsed.message}
            end
            set pxrc_handled to handle_request(pxrc_proxy, pxrc_parsed.request)
            set pxrc_saved to save_if_requested(pxrc_handled.proxy, pxrc_save_path)
            if pxrc_saved.ok is no then
                give back {ok: no, output: "", message: pxrc_saved.message}
            end
            give back {ok: pxrc_handled.ok, output: json.stringify(route_summary(pxrc_handled)), message: pxrc_handled.message}
        end
        if pxrc_events_path is not nothing then
            if files.exists(pxrc_events_path) is no then
                give back {ok: no, output: "", message: "event file not found: " + pxrc_events_path}
            end
            set pxrc_events_read to read_file_text(pxrc_events_path)
            if pxrc_events_read.ok is no then
                give back {ok: no, output: "", message: "cannot read " + pxrc_events_path + ": " + pxrc_events_read.message}
            end
            set pxrc_events to nothing
            try
                set pxrc_events to json.parse(pxrc_events_read.text)
            catch error of Error pxrc_problem
                give back {ok: no, output: "", message: "invalid event JSON: " + pxrc_problem.message}
            end
            if not is_list(pxrc_events) then
                give back {ok: no, output: "", message: "event file must contain a JSON list"}
            end
            set pxrc_run to run_events(pxrc_proxy, pxrc_events)
            set pxrc_journalized to append_journal_events(pxrc_run.proxy, pxrc_proxy.journal_path, pxrc_events)
            if pxrc_journalized.ok is no then
                give back {ok: no, output: "", message: pxrc_journalized.message}
            end
            set pxrc_saved to save_if_requested(pxrc_journalized.proxy, pxrc_save_path)
            if pxrc_saved.ok is no then
                give back {ok: no, output: "", message: pxrc_saved.message}
            end
            set pxrc_summary to {ok: pxrc_run.ok, processed: pxrc_run.processed, transcript: pxrc_run.transcript, errors: pxrc_run.errors}
            give back {ok: pxrc_run.ok, output: json.stringify(pxrc_summary), message: ""}
        end
        if pxrc_save_path is not nothing then
            set pxrc_saved to save_if_requested(pxrc_proxy, pxrc_save_path)
            if pxrc_saved.ok is no then
                give back {ok: no, output: "", message: pxrc_saved.message}
            end
            give back {ok: yes, output: json.stringify({ok: yes, path: pxrc_save_path, upstreams: length(pxrc_saved.proxy.upstreams)}), message: ""}
        end
        if pxrc_tick_report is not nothing then
            give back complete_command(pxrc_proxy, pxrc_save_path, yes, json.stringify(pxrc_tick_report), "")
        end
        if pxrc_operation_done is yes then
            give back complete_command(pxrc_proxy, pxrc_save_path, yes, json.stringify({ok: yes, upstreams: upstream_statuses(pxrc_proxy)}), "")
        end
        give back {ok: yes, output: usage(0), message: ""}
    end

    to main(pxmn_arguments)
        set pxmn_result to run_command(pxmn_arguments)
        if pxmn_result.ok is yes then
            if pxmn_result.output is not "" then
                say pxmn_result.output
            end
        else
            console.error("Error: " + pxmn_result.message)
        end
    end

    export all
end

RbProxy.main(sys.argv())
