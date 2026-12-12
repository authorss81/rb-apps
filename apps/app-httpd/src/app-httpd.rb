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
    constant HEADER_TOKEN_CHARS to "!#$%&'*+-.^_`|~0123456789abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ"
    constant DEFAULT_MAX_HEADER_BYTES to 65536
    constant DEFAULT_MAX_BODY_BYTES to 1048576
    constant DEFAULT_IDLE_TIMEOUT to 75
    constant DEFAULT_REQUEST_TIMEOUT to 30
    constant DEFAULT_MAX_REQUESTS to 100
    constant MAX_RANGES to 64
    constant ACCESS_LOG_VERSION to 1
    constant DEFAULT_ACCESS_LOG_LIMIT to 1048576
    constant DEFAULT_ACCESS_LOG_BACKUPS to 2
    constant DEFAULT_ACCESS_LOG_MAX_LINE to 8192
    constant DEFAULT_ACCESS_LOG_MEMORY to 512
    constant CONNECTION_STATE_VERSION to 1
    constant MAX_CONNECTION_STATE_BYTES to 5242880
    constant DEFAULT_SCHEDULER_CONCURRENCY to 4
    constant DEFAULT_SCHEDULER_QUEUE to 1024
    constant DEFAULT_SCHEDULER_ATTEMPTS to 2
    constant DEFAULT_BREAKER_THRESHOLD to 5
    constant DEFAULT_BREAKER_RESET to 30
    constant DEFAULT_RECOVERY_ATTEMPTS to 2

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
        if not is_text(tb_value) then
            give back ""
        end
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

    to take_bytes_checked(tbc_value, tbc_count)
        if not is_text(tbc_value) then
            give back {ok: no, text: "", message: "invalid body encoding"}
        end
        set tbc_bytes to bytes_from_text(tbc_value)
        set tbc_size to tbc_count
        if tbc_size < 0 then
            set tbc_size to 0
        end
        if tbc_size > length(tbc_bytes) then
            set tbc_size to length(tbc_bytes)
        end
        set tbc_text to ""
        try
            set tbc_text to bytes_text(take(tbc_bytes, tbc_size))
        catch error
            give back {ok: no, text: "", message: "invalid body encoding"}
        end
        give back {ok: yes, text: tbc_text, message: ""}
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

    // Redblue evaluates both sides of `and`/`or`, so a guard such as
    // `is_text(x) and trim(x) is not ""` still calls trim on a non-text value.
    // These helpers keep the type check and the value check in separate
    // branches so malformed option records and paths are rejected cleanly
    // instead of raising.
    to guard_nonblank_text(gnt_value)
        if not is_text(gnt_value) then
            give back no
        end
        if trim(gnt_value) is "" then
            give back no
        end
        give back yes
    end

    to guard_number_at_least(gna_value, gna_min)
        if not is_number(gna_value) then
            give back no
        end
        if gna_value < gna_min then
            give back no
        end
        give back yes
    end

    to guard_number_above(gab_value, gab_min)
        if not is_number(gab_value) then
            give back no
        end
        if gab_value <= gab_min then
            give back no
        end
        give back yes
    end

    to hex_value(hv_char)
        if not is_text(hv_char) then
            give back nothing
        end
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

    to absolute_target_tail(att_rest)
        if not is_text(att_rest) then
            give back "/"
        end
        set att_slash to text.index_of(att_rest, "/")
        set att_question to text.index_of(att_rest, "?")
        set att_cut to att_slash
        if att_cut is nothing then
            set att_cut to att_question
        else
            if att_question is not nothing then
                if att_question < att_cut then
                    set att_cut to att_question
                end
            end
        end
        if att_cut is nothing then
            give back "/"
        end
        if char_at(att_rest, att_cut) is "?" then
            give back "/" + slice_safe(att_rest, att_cut, length(att_rest) - att_cut)
        end
        give back slice_safe(att_rest, att_cut, length(att_rest) - att_cut)
    end

    to parse_target(pt_target)
        set pt_value to pt_target
        if not is_text(pt_value) then
            set pt_value to "/"
        end
        if pt_value is "*" then
            give back {path: "*", query: "", target: "*", raw_path: "*"}
        end
        set pt_lower to lowercase(pt_value)
        if starts_with(pt_lower, "http://") then
            set pt_rest to slice_safe(pt_value, 7, length(pt_value) - 7)
            set pt_value to absolute_target_tail(pt_rest)
        else if starts_with(pt_lower, "https://") then
            set pt_rest to slice_safe(pt_value, 8, length(pt_value) - 8)
            set pt_value to absolute_target_tail(pt_rest)
        end
        set pt_fragment to text.index_of(pt_value, "#")
        if pt_fragment is not nothing then
            set pt_value to slice_safe(pt_value, 0, pt_fragment)
        end
        set pt_question to text.index_of(pt_value, "?")
        set pt_raw_path to pt_value
        set pt_query to ""
        if pt_question is not nothing then
            set pt_raw_path to slice_safe(pt_value, 0, pt_question)
            set pt_query to slice_safe(pt_value, pt_question + 1, length(pt_value) - pt_question - 1)
        end
        set pt_decoded_path to percent_decode(pt_raw_path, no)
        set pt_path to normalize_path(pt_decoded_path)
        give back {path: pt_path, query: pt_query, target: pt_value, raw_path: pt_decoded_path}
    end

    to target_has_parent(tp_target)
        set tp_parsed to parse_target(tp_target)
        give back has_parent_segment(tp_parsed.raw_path)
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
            if is_record(qv_pair) then
                if qv_pair.name is qv_name then
                    give back qv_pair.value
                end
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
                set hs_matches to no
                if is_record(hs_header) then
                    if is_text(hs_header.name) then
                        if lowercase(hs_header.name) is hs_want then
                            set hs_matches to yes
                        end
                    end
                end
                if hs_matches is yes then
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
            set hr_keep to yes
            if is_record(hr_header) then
                if is_text(hr_header.name) then
                    if lowercase(hr_header.name) is hr_want then
                        set hr_keep to no
                    end
                end
            end
            if hr_keep is yes then
                set hr_result to push(hr_result, hr_header)
            end
        end
        give back hr_result
    end

    to parse_int(pi_text)
        if not is_text(pi_text) then
            give back nothing
        end
        set pi_clean to trim(pi_text)
        if pi_clean is "" then
            give back nothing
        end
        set pi_i to 0
        while pi_i < length(pi_clean)
            if text.index_of("0123456789", char_at(pi_clean, pi_i)) is nothing then
                give back nothing
            end
            set pi_i to pi_i + 1
        end
        set pi_value to nothing
        try
            set pi_value to to_number(pi_clean)
        catch error
            give back nothing
        end
        give back pi_value
    end

    to header_values(hv_headers, hv_name)
        set hv_result to []
        if not is_list(hv_headers) then
            give back hv_result
        end
        set hv_want to lowercase(hv_name)
        for each hv_header in hv_headers
            if is_record(hv_header) then
                if lowercase(hv_header.name) is hv_want then
                    set hv_result to push(hv_result, hv_header.value)
                end
            end
        end
        give back hv_result
    end

    to header_join_values(hj_headers, hj_name)
        give back join(header_values(hj_headers, hj_name), ", ")
    end

    to combined_range_header(crhs_headers)
        set crhs_values to header_values(crhs_headers, "range")
        if length(crhs_values) is 0 then
            give back nothing
        end
        set crhs_first to trim(crhs_values[0])
        if starts_with(lowercase(crhs_first), "bytes=") is no then
            give back crhs_first
        end
        set crhs_body to slice_safe(crhs_first, 6, length(crhs_first) - 6)
        set crhs_i to 1
        while crhs_i < length(crhs_values)
            set crhs_next to trim(crhs_values[crhs_i])
            if starts_with(lowercase(crhs_next), "bytes=") then
                set crhs_next to slice_safe(crhs_next, 6, length(crhs_next) - 6)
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

    to header_tokens(ht_headers, ht_name)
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
        set hht_want to lowercase(trim(hht_token))
        for each hht_value in header_tokens(hht_headers, hht_name)
            if hht_value is hht_want then
                give back yes
            end
        end
        give back no
    end

    to is_header_token(iht_value)
        if not is_text(iht_value) or iht_value is "" then
            give back no
        end
        set iht_i to 0
        while iht_i < length(iht_value)
            if text.index_of(HEADER_TOKEN_CHARS, char_at(iht_value, iht_i)) is nothing then
                give back no
            end
            set iht_i to iht_i + 1
        end
        give back yes
    end

    to has_control_char(hcc_value)
        if not is_text(hcc_value) then
            give back no
        end
        set hcc_bytes to bytes_from_text(hcc_value)
        for each hcc_byte in hcc_bytes
            if hcc_byte < 32 and hcc_byte is not 9 then
                give back yes
            end
            if hcc_byte is 127 then
                give back yes
            end
        end
        give back no
    end

    to has_bare_lf(hbl_value)
        if not is_text(hbl_value) then
            give back no
        end
        set hbl_i to 0
        while hbl_i < length(hbl_value)
            if char_at(hbl_value, hbl_i) is "\n" then
                if hbl_i is 0 or char_at(hbl_value, hbl_i - 1) is not "\r" then
                    give back yes
                end
            end
            set hbl_i to hbl_i + 1
        end
        give back no
    end

    to normalize_etag(ne_value)
        if not is_text(ne_value) then
            give back ""
        end
        set ne_text to trim(ne_value)
        if starts_with(ne_text, "W/") or starts_with(ne_text, "w/") then
            set ne_text to trim(slice_safe(ne_text, 2, length(ne_text) - 2))
        end
        give back ne_text
    end

    to etag_matches(em_header, em_etag)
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

    // ---- HTTP/1.1 request parsing ------------------------------------------

    to find_header_end(fh_text)
        if not is_text(fh_text) then
            give back {found: no, index: 0, width: 0}
        end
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
        if not is_text(sh_text) then
            give back []
        end
        set sh_value to text.replace(sh_text, "\r\n", "\n")
        set sh_value to text.replace(sh_value, "\r", "\n")
        give back text.split(sh_value, "\n")
    end

    to split_whitespace(sw_text)
        set sw_result to []
        if not is_text(sw_text) then
            give back sw_result
        end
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
        give back is_header_token(im_value)
    end

    to parse_request_line(pr_line)
        set pr_tokens to split_whitespace(pr_line)
        if length(pr_tokens) is not 3 then
            give back {ok: no, message: "malformed request line"}
        end
        set pr_method to uppercase(pr_tokens[0])
        if is_method_token(pr_tokens[0]) is no then
            give back {ok: no, message: "invalid method"}
        end
        set pr_target to pr_tokens[1]
        if has_control_char(pr_target) is yes or contains(pr_target, "\t") then
            give back {ok: no, message: "invalid control character in request target"}
        end
        set pr_version to pr_tokens[2]
        if pr_version is not "HTTP/1.0" and pr_version is not "HTTP/1.1" then
            give back {ok: no, message: "unsupported HTTP version"}
        end
        give back {ok: yes, method: pr_method, target: pr_target, version: pr_version}
    end

    to parse_header_line(ph_line)
        if not is_text(ph_line) then
            give back {ok: no, message: "malformed header"}
        end
        set ph_colon to text.index_of(ph_line, ":")
        if ph_colon is nothing then
            give back {ok: no, message: "malformed header"}
        end
        if ph_colon > 0 then
            set ph_before to char_at(ph_line, ph_colon - 1)
            if ph_before is " " or ph_before is "\t" then
                give back {ok: no, message: "whitespace before header colon"}
            end
        end
        set ph_name to trim(slice_safe(ph_line, 0, ph_colon))
        set ph_value to trim(slice_safe(ph_line, ph_colon + 1, length(ph_line) - ph_colon - 1))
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
        set hdl_result to nothing
        set hdl_seen to no
        set hdl_conflict to no
        if not is_text(hdl_text) then
            give back nothing
        end
        for each hdl_line in split_header_lines(hdl_text)
            if trim(hdl_line) is not "" then
                set hdl_first to char_at(hdl_line, 0)
                if hdl_first is not " " and hdl_first is not "\t" then
                    set hdl_parsed to parse_header_line(hdl_line)
                    if hdl_parsed.ok is yes then
                        set hdl_name to lowercase(hdl_parsed.header.name)
                        if hdl_name is "transfer-encoding" then
                            give back nothing
                        end
                        if hdl_name is "content-length" then
                            for each hdl_part in text.split(hdl_parsed.header.value, ",")
                                set hdl_number to parse_int(hdl_part)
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
            end
        end
        if hdl_conflict is yes or hdl_seen is no then
            give back nothing
        end
        give back hdl_result
    end

    to decode_chunked_limited(dc_text, dc_max, dc_max_header, dc_framing)
        if not is_text(dc_text) then
            give back {ok: no, need_more: no, oversized: no, header_oversized: no, body: "", consumed: 0, message: "chunked body is not text"}
        end
        set dc_pos to 0
        set dc_body to ""
        while yes
            set dc_remain to slice_safe(dc_text, dc_pos, length(dc_text) - dc_pos)
            set dc_newline to text.index_of(dc_remain, "\n")
            if dc_newline is nothing then
                if is_number(dc_max_header) then
                    if byte_length(dc_remain) > dc_max_header then
                        give back {ok: no, need_more: no, oversized: no, header_oversized: yes, body: dc_body, consumed: dc_pos, message: "chunk size line too large"}
                    end
                end
                give back {ok: no, need_more: yes, oversized: no, header_oversized: no, body: dc_body, consumed: dc_pos, message: "incomplete chunk size"}
            end
            set dc_line_end to dc_pos + dc_newline
            if is_number(dc_max_header) then
                if byte_length(slice_safe(dc_text, dc_pos, dc_line_end - dc_pos)) > dc_max_header then
                    give back {ok: no, need_more: no, oversized: no, header_oversized: yes, body: dc_body, consumed: dc_pos, message: "chunk size line too large"}
                end
            end
            set dc_line_raw to slice_safe(dc_text, dc_pos, dc_line_end - dc_pos)
            set dc_line_cr to ends_with(dc_line_raw, "\r")
            if dc_framing is 4 then
                if dc_line_cr is no then
                    give back {ok: no, need_more: no, oversized: no, header_oversized: no, body: dc_body, consumed: dc_pos, message: "mixed line endings"}
                end
            else if dc_line_cr is yes then
                give back {ok: no, need_more: no, oversized: no, header_oversized: no, body: dc_body, consumed: dc_pos, message: "mixed line endings"}
            end
            set dc_line to strip_cr(dc_line_raw)
            set dc_semi to text.index_of(dc_line, ";")
            if dc_semi is not nothing then
                set dc_line to slice_safe(dc_line, 0, dc_semi)
            end
            set dc_size to hex_to_number(trim(dc_line))
            if dc_size is nothing then
                give back {ok: no, need_more: no, oversized: no, header_oversized: no, body: dc_body, consumed: dc_pos, message: "invalid chunk size"}
            end
            if is_number(dc_max) then
                if byte_length(dc_body) + dc_size > dc_max then
                    give back {ok: no, need_more: no, oversized: yes, header_oversized: no, body: dc_body, consumed: dc_pos, message: "payload too large"}
                end
            end
            set dc_data_start to dc_line_end + 1
            if dc_size is 0 then
                set dc_trailer_pos to dc_data_start
                set dc_trailer_start to dc_data_start
                while yes
                    set dc_trailer_remain to slice_safe(dc_text, dc_trailer_pos, length(dc_text) - dc_trailer_pos)
                    set dc_trailer_newline to text.index_of(dc_trailer_remain, "\n")
                    if dc_trailer_newline is nothing then
                        if is_number(dc_max_header) then
                            if byte_length(dc_trailer_remain) > dc_max_header then
                                give back {ok: no, need_more: no, oversized: no, header_oversized: yes, body: dc_body, consumed: dc_trailer_pos, message: "trailer too large"}
                            end
                        end
                        give back {ok: no, need_more: yes, oversized: no, header_oversized: no, body: dc_body, consumed: dc_trailer_pos, message: "incomplete trailer"}
                    end
                    set dc_trailer_end to dc_trailer_pos + dc_trailer_newline
                    set dc_trailer_raw to slice_safe(dc_text, dc_trailer_pos, dc_trailer_end - dc_trailer_pos)
                    set dc_trailer_cr to ends_with(dc_trailer_raw, "\r")
                    if dc_framing is 4 then
                        if dc_trailer_cr is no then
                            give back {ok: no, need_more: no, oversized: no, header_oversized: no, body: dc_body, consumed: dc_trailer_pos, message: "mixed line endings"}
                        end
                    else if dc_trailer_cr is yes then
                        give back {ok: no, need_more: no, oversized: no, header_oversized: no, body: dc_body, consumed: dc_trailer_pos, message: "mixed line endings"}
                    end
                    set dc_trailer_line to strip_cr(dc_trailer_raw)
                    set dc_trailer_pos to dc_trailer_end + 1
                    if is_number(dc_max_header) then
                        if byte_length(slice_safe(dc_text, dc_trailer_start, dc_trailer_pos - dc_trailer_start)) > dc_max_header then
                            give back {ok: no, need_more: no, oversized: no, header_oversized: yes, body: dc_body, consumed: dc_trailer_pos, message: "trailer too large"}
                        end
                    end
                    if trim(dc_trailer_line) is "" then
                        break
                    end
                    set dc_trailer_first to char_at(dc_trailer_line, 0)
                    if dc_trailer_first is " " or dc_trailer_first is "\t" then
                        give back {ok: no, need_more: no, oversized: no, header_oversized: no, body: dc_body, consumed: dc_trailer_pos, message: "obsolete line folding in trailer"}
                    end
                    set dc_trailer_header to parse_header_line(dc_trailer_line)
                    if dc_trailer_header.ok is no then
                        give back {ok: no, need_more: no, oversized: no, header_oversized: no, body: dc_body, consumed: dc_trailer_pos, message: "invalid trailer header"}
                    end
                    set dc_trailer_name to lowercase(dc_trailer_header.header.name)
                    if dc_trailer_name is "content-length" or dc_trailer_name is "transfer-encoding" or dc_trailer_name is "host" or dc_trailer_name is "connection" or dc_trailer_name is "trailer" then
                        give back {ok: no, need_more: no, oversized: no, header_oversized: no, body: dc_body, consumed: dc_trailer_pos, message: "forbidden trailer header"}
                    end
                end
                give back {ok: yes, need_more: no, oversized: no, header_oversized: no, body: dc_body, consumed: dc_trailer_pos}
            end
            set dc_rest to slice_safe(dc_text, dc_data_start, length(dc_text) - dc_data_start)
            if byte_length(dc_rest) < dc_size then
                give back {ok: no, need_more: yes, oversized: no, header_oversized: no, body: dc_body, consumed: dc_data_start, message: "incomplete chunk"}
            end
            set dc_chunk_result to take_bytes_checked(dc_rest, dc_size)
            if dc_chunk_result.ok is no then
                give back {ok: no, need_more: no, oversized: no, header_oversized: no, body: dc_body, consumed: dc_pos, message: dc_chunk_result.message}
            end
            set dc_chunk to dc_chunk_result.text
            set dc_body to dc_body + dc_chunk
            set dc_pos to dc_data_start + length(dc_chunk)
            if is_number(dc_max) then
                if byte_length(dc_body) > dc_max then
                    give back {ok: no, need_more: no, oversized: yes, header_oversized: no, body: dc_body, consumed: dc_pos, message: "payload too large"}
                end
            end
            set dc_after to slice_safe(dc_text, dc_pos, length(dc_text) - dc_pos)
            if dc_framing is 4 then
                if length(dc_after) is 0 then
                    give back {ok: no, need_more: yes, oversized: no, header_oversized: no, body: dc_body, consumed: dc_pos, message: "incomplete chunk terminator"}
                end
                if length(dc_after) < 2 and char_at(dc_after, 0) is "\r" then
                    give back {ok: no, need_more: yes, oversized: no, header_oversized: no, body: dc_body, consumed: dc_pos, message: "incomplete chunk terminator"}
                end
                if slice_safe(dc_text, dc_pos, 2) is not "\r\n" then
                    give back {ok: no, need_more: no, oversized: no, header_oversized: no, body: dc_body, consumed: dc_pos, message: "invalid chunk terminator"}
                end
                set dc_pos to dc_pos + 2
            else
                if length(dc_after) is 0 then
                    give back {ok: no, need_more: yes, oversized: no, header_oversized: no, body: dc_body, consumed: dc_pos, message: "incomplete chunk terminator"}
                end
                if char_at(dc_text, dc_pos) is not "\n" then
                    give back {ok: no, need_more: no, oversized: no, header_oversized: no, body: dc_body, consumed: dc_pos, message: "invalid chunk terminator"}
                end
                set dc_pos to dc_pos + 1
            end
        end
    end

    to decode_chunked(dcw_text, dcw_max)
        give back decode_chunked_limited(dcw_text, dcw_max, DEFAULT_MAX_HEADER_BYTES, 4)
    end

    to parse_request_bounded(pr_raw, pr_max_body, pr_max_header)
        if not is_text(pr_raw) then
            give back {ok: no, need_more: no, oversized: no, header_oversized: no, consumed: 0, request: nothing, message: "request is not text", fatal: yes}
        end
        set pr_head to find_header_end(pr_raw)
        if pr_head.found is no then
            give back {ok: no, need_more: yes, oversized: no, header_oversized: no, consumed: 0, request: nothing, message: "incomplete headers", fatal: no}
        end
        if is_number(pr_max_header) then
            set pr_header_block to slice_safe(pr_raw, 0, pr_head.index + pr_head.width)
            if byte_length(pr_header_block) > pr_max_header then
                give back {ok: no, need_more: no, oversized: no, header_oversized: yes, consumed: 0, request: nothing, message: "request header too large", fatal: yes}
            end
        end
        set pr_header_text to slice_safe(pr_raw, 0, pr_head.index)
        set pr_bare_cr to text.replace(pr_header_text, "\r\n", "")
        if contains(pr_bare_cr, "\r") then
            give back {ok: no, need_more: no, oversized: no, header_oversized: no, consumed: 0, request: nothing, message: "bare carriage return", fatal: yes}
        end
        set pr_mixed to no
        if pr_head.width is 2 then
            if contains(pr_header_text, "\r\n") then
                set pr_mixed to yes
            end
        else if has_bare_lf(pr_header_text) is yes then
            set pr_mixed to yes
        end
        if pr_mixed is yes then
            give back {ok: no, need_more: no, oversized: no, header_oversized: no, consumed: 0, request: nothing, message: "mixed line endings", fatal: yes}
        end
        set pr_lines to split_header_lines(pr_header_text)
        set pr_first to 0
        while pr_first < length(pr_lines) and trim(pr_lines[pr_first]) is ""
            set pr_first to pr_first + 1
        end
        if pr_first >= length(pr_lines) then
            give back {ok: no, need_more: no, oversized: no, header_oversized: no, consumed: 0, request: nothing, message: "missing request line", fatal: yes}
        end
        set pr_line_result to parse_request_line(pr_lines[pr_first])
        if pr_line_result.ok is no then
            give back {ok: no, need_more: no, oversized: no, header_oversized: no, consumed: 0, request: nothing, message: pr_line_result.message, fatal: yes}
        end
        set pr_headers to []
        set pr_i to pr_first + 1
        while pr_i < length(pr_lines)
            set pr_line to pr_lines[pr_i]
            if trim(pr_line) is not "" then
                set pr_first_char to char_at(pr_line, 0)
                if pr_first_char is " " or pr_first_char is "\t" then
                    give back {ok: no, need_more: no, oversized: no, header_oversized: no, consumed: 0, request: nothing, message: "obsolete line folding", fatal: yes}
                end
                set pr_header_result to parse_header_line(pr_line)
                if pr_header_result.ok is no then
                    give back {ok: no, need_more: no, oversized: no, header_oversized: no, consumed: 0, request: nothing, message: pr_header_result.message, fatal: yes}
                end
                set pr_headers to push(pr_headers, pr_header_result.header)
            end
            set pr_i to pr_i + 1
        end
        set pr_body_start to pr_head.index + pr_head.width
        set pr_body to ""
        set pr_consumed to pr_body_start
        set pr_length to 0
        set pr_has_length to no
        set pr_length_numbers to []
        for each pr_length_header in header_values(pr_headers, "content-length")
            if is_text(pr_length_header) then
                for each pr_length_part in text.split(pr_length_header, ",")
                    set pr_length_number to parse_int(pr_length_part)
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
        for each pr_transfer_header in pr_transfer_headers
            if is_text(pr_transfer_header) then
                for each pr_transfer_part in text.split(pr_transfer_header, ",")
                    set pr_transfer_token to lowercase(trim(pr_transfer_part))
                    if pr_transfer_token is not "" then
                        set pr_transfer_tokens to push(pr_transfer_tokens, pr_transfer_token)
                    end
                end
            end
        end
        if length(pr_transfer_headers) > 0 and length(pr_transfer_tokens) is 0 then
            give back {ok: no, need_more: no, oversized: no, header_oversized: no, consumed: 0, request: nothing, message: "unsupported transfer-encoding", fatal: yes}
        end
        set pr_chunked to no
        if length(pr_transfer_tokens) > 0 then
            if pr_has_length is yes then
                give back {ok: no, need_more: no, oversized: no, header_oversized: no, consumed: 0, request: nothing, message: "conflicting content-length and transfer-encoding", fatal: yes}
            end
            set pr_chunked_count to 0
            for each pr_transfer_token in pr_transfer_tokens
                if pr_transfer_token is not "chunked" then
                    give back {ok: no, need_more: no, oversized: no, header_oversized: no, consumed: 0, request: nothing, message: "unsupported transfer-encoding", fatal: yes}
                end
                set pr_chunked_count to pr_chunked_count + 1
            end
            if pr_chunked_count is not 1 then
                give back {ok: no, need_more: no, oversized: no, header_oversized: no, consumed: 0, request: nothing, message: "unsupported transfer-encoding", fatal: yes}
            end
            set pr_chunked to yes
        end
        if pr_chunked is yes then
            set pr_decoded to decode_chunked_limited(slice_safe(pr_raw, pr_body_start, length(pr_raw) - pr_body_start), pr_max_body, pr_max_header, pr_head.width)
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
            set pr_remainder to slice_safe(pr_raw, pr_body_start, length(pr_raw) - pr_body_start)
            if byte_length(pr_remainder) < pr_length then
                give back {ok: no, need_more: yes, oversized: no, header_oversized: no, consumed: 0, request: nothing, message: "incomplete body", fatal: no}
            end
            set pr_body_result to take_bytes_checked(pr_remainder, pr_length)
            if pr_body_result.ok is no then
                give back {ok: no, need_more: no, oversized: no, header_oversized: no, consumed: 0, request: nothing, message: pr_body_result.message, fatal: yes}
            end
            set pr_body to pr_body_result.text
            set pr_consumed to pr_body_start + length(pr_body)
        end
        set pr_bad_host to no
        if pr_line_result.version is "HTTP/1.1" then
            set pr_hosts to header_values(pr_headers, "host")
            if length(pr_hosts) is not 1 then
                set pr_bad_host to yes
            else if is_blank_text(pr_hosts[0]) then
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
        set pr_query_params to parse_query(pr_target.query)
        set pr_request to {method: pr_line_result.method, target: pr_target.target, path: pr_target.path, raw_path: pr_target.raw_path, query: pr_target.query, query_params: pr_query_params, version: pr_line_result.version, headers: pr_headers, body: pr_body, params: []}
        give back {ok: yes, need_more: no, oversized: no, header_oversized: no, consumed: pr_consumed, request: pr_request, message: "", fatal: no}
    end

    to parse_request_limited(pq_raw, pq_max_body)
        give back parse_request_bounded(pq_raw, pq_max_body, DEFAULT_MAX_HEADER_BYTES)
    end

    to parse_request(pq_raw)
        give back parse_request_bounded(pq_raw, nothing, DEFAULT_MAX_HEADER_BYTES)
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
        else if rp_status is 102 then
            give back "Processing"
        else if rp_status is 103 then
            give back "Early Hints"
        else if rp_status is 200 then
            give back "OK"
        else if rp_status is 201 then
            give back "Created"
        else if rp_status is 202 then
            give back "Accepted"
        else if rp_status is 203 then
            give back "Non-Authoritative Information"
        else if rp_status is 204 then
            give back "No Content"
        else if rp_status is 205 then
            give back "Reset Content"
        else if rp_status is 206 then
            give back "Partial Content"
        else if rp_status is 207 then
            give back "Multi-Status"
        else if rp_status is 208 then
            give back "Already Reported"
        else if rp_status is 226 then
            give back "IM Used"
        else if rp_status is 300 then
            give back "Multiple Choices"
        else if rp_status is 301 then
            give back "Moved Permanently"
        else if rp_status is 302 then
            give back "Found"
        else if rp_status is 303 then
            give back "See Other"
        else if rp_status is 304 then
            give back "Not Modified"
        else if rp_status is 305 then
            give back "Use Proxy"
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
        else if rp_status is 406 then
            give back "Not Acceptable"
        else if rp_status is 408 then
            give back "Request Timeout"
        else if rp_status is 409 then
            give back "Conflict"
        else if rp_status is 410 then
            give back "Gone"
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
        else if rp_status is 428 then
            give back "Precondition Required"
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

    to evaluate_conditionals(ecn_request, ecn_etag, ecn_method)
        set ecn_match_values to header_values(ecn_request.headers, "if-match")
        if length(ecn_match_values) > 0 then
            set ecn_match to join(ecn_match_values, ", ")
            if etag_strong_matches(ecn_match, ecn_etag) is no then
                give back {handled: yes, response: make_response(412, header_add([], "Content-Type", TEXT_TYPE), "Precondition Failed\n")}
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
                give back {handled: yes, response: make_response(412, header_add([], "Content-Type", TEXT_TYPE), "Precondition Failed\n")}
            end
        end
        give back {handled: no, response: nothing}
    end

    to redirect_response(rd_status, rd_location)
        set rd_headers to header_add([], "Location", rd_location)
        give back make_response(rd_status, rd_headers, "")
    end

    to serialize_response(sr_response, sr_method)
        set sr_status to 200
        if is_record(sr_response) then
            if is_number(sr_response.status) then
                set sr_status to floor(sr_response.status)
            end
        end
        if sr_status < 100 or sr_status > 999 then
            set sr_status to 500
        end
        set sr_reason to reason_phrase(sr_status)
        if is_record(sr_response) then
            if is_text(sr_response.reason) then
                if trim(sr_response.reason) is not "" then
                    set sr_reason to sr_response.reason
                end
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
        for each sr_header in sr_headers
            if is_record(sr_header) then
                if is_text(sr_header.name) and is_text(sr_header.value) then
                    if is_header_token(sr_header.name) is yes and has_control_char(sr_header.value) is no then
                        set sr_clean_headers to push(sr_clean_headers, {name: sr_header.name, value: sr_header.value})
                    end
                end
            end
        end
        set sr_headers to sr_clean_headers
        if sr_status is 204 then
            set sr_headers to header_remove(sr_headers, "Content-Length")
            set sr_headers to header_remove(sr_headers, "Transfer-Encoding")
        else if sr_status is 304 then
            set sr_headers to header_remove(sr_headers, "Transfer-Encoding")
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
                set sr_headers to header_set(sr_headers, "Content-Length", to_text(byte_length(sr_body)))
            end
        end
        if header_get(sr_headers, "Server") is nothing then
            set sr_headers to header_set(sr_headers, "Server", SERVER_NAME + "/" + SERVER_VERSION)
        end
        if header_get(sr_headers, "Date") is nothing then
            set sr_headers to header_set(sr_headers, "Date", time.format(time.now().seconds, "%a, %d %b %Y %H:%M:%S GMT"))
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

    to match_segments(ms_parts, ms_actual, ms_pi, ms_ai, ms_params)
        if ms_pi >= length(ms_parts) then
            if ms_ai is length(ms_actual) then
                give back {matched: yes, params: ms_params}
            end
            give back {matched: no, params: []}
        end
        set ms_part to ms_parts[ms_pi]
        if starts_with(ms_part, "*") then
            set ms_name to slice_safe(ms_part, 1, length(ms_part) - 1)
            set ms_j to ms_ai
            while ms_j <= length(ms_actual)
                set ms_rest_parts to []
                set ms_k to ms_ai
                while ms_k < ms_j
                    set ms_rest_parts to push(ms_rest_parts, ms_actual[ms_k])
                    set ms_k to ms_k + 1
                end
                set ms_next_params to push(ms_params, {name: ms_name, value: join(ms_rest_parts, "/")})
                set ms_result to match_segments(ms_parts, ms_actual, ms_pi + 1, ms_j, ms_next_params)
                if ms_result.matched is yes then
                    give back ms_result
                end
                set ms_j to ms_j + 1
            end
            give back {matched: no, params: []}
        end
        if ms_ai >= length(ms_actual) then
            give back {matched: no, params: []}
        end
        if starts_with(ms_part, ":") then
            set ms_name to slice_safe(ms_part, 1, length(ms_part) - 1)
            set ms_params to push(ms_params, {name: ms_name, value: ms_actual[ms_ai]})
            give back match_segments(ms_parts, ms_actual, ms_pi + 1, ms_ai + 1, ms_params)
        end
        if ms_actual[ms_ai] is not ms_part then
            give back {matched: no, params: []}
        end
        give back match_segments(ms_parts, ms_actual, ms_pi + 1, ms_ai + 1, ms_params)
    end

    to match_pattern(mp_pattern, mp_path)
        set mp_parts to pattern_segments(mp_pattern)
        set mp_actual to pattern_segments(mp_path)
        give back match_segments(mp_parts, mp_actual, 0, 0, [])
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
                if rm_route_method is "GET" and contains(rm_allowed, "HEAD") is no then
                    set rm_allowed to push(rm_allowed, "HEAD")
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
                set ds_headers to header_add(ds_headers, "Content-Type", TEXT_TYPE)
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
        if not is_text(mt_path) then
            give back "application/octet-stream"
        end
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

    // ---- byte ranges --------------------------------------------------------

    to content_range_header(crh_start, crh_finish, crh_total)
        give back "bytes " + to_text(crh_start) + "-" + to_text(crh_finish) + "/" + to_text(crh_total)
    end

    to byte_slice_text(bst_text, bst_start, bst_finish)
        if not is_text(bst_text) then
            give back ""
        end
        if bst_finish < bst_start then
            give back ""
        end
        set bst_bytes to bytes_from_text(bst_text)
        set bst_count to bst_finish - bst_start + 1
        set bst_part to take(skip(bst_bytes, bst_start), bst_count)
        set bst_out to ""
        try
            set bst_out to bytes_text(bst_part)
        catch error
            set bst_out to ""
        end
        give back bst_out
    end

    to parse_range_part(prp_text, prp_total)
        set prp_clean to trim(prp_text)
        set prp_dash to text.index_of(prp_clean, "-")
        if prp_dash is nothing then
            give back {ok: no, start: 0, finish: 0, suffix: no, unsatisfiable: no}
        end
        set prp_left to trim(slice_safe(prp_clean, 0, prp_dash))
        set prp_right to trim(slice_safe(prp_clean, prp_dash + 1, length(prp_clean) - prp_dash - 1))
        if prp_total < 0 then
            set prp_total to 0
        end
        if prp_left is "" then
            if prp_right is "" then
                give back {ok: no, start: 0, finish: 0, suffix: yes, unsatisfiable: no}
            end
            set prp_count to parse_int(prp_right)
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
        set prp_start to parse_int(prp_left)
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
        set prp_finish to parse_int(prp_right)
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
        if not is_text(prs_text) then
            give back {ok: no, ranges: [], unsatisfiable: no}
        end
        set prs_value to trim(prs_text)
        if starts_with(lowercase(prs_value), "bytes=") is no then
            give back {ok: no, ranges: [], unsatisfiable: no}
        end
        set prs_body to slice_safe(prs_value, 6, length(prs_value) - 6)
        set prs_ranges to []
        set prs_any to no
        set prs_all_unsat to yes
        for each prs_part in text.split(prs_body, ",")
            if trim(prs_part) is not "" then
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

    to multipart_range_response(mpr_body, mpr_type, mpr_ranges, mpr_etag)
        set mpr_boundary to "app-httpd-range-boundary"
        while contains(mpr_body, mpr_boundary)
            set mpr_boundary to mpr_boundary + "x"
        end
        set mpr_total to byte_length(mpr_body)
        set mpr_parts to []
        for each mpr_range in mpr_ranges
            set mpr_piece to byte_slice_text(mpr_body, mpr_range.start, mpr_range.finish)
            set mpr_head to "--" + mpr_boundary + CRLF
            set mpr_head to mpr_head + "Content-Type: " + mpr_type + CRLF
            set mpr_head to mpr_head + "Content-Range: " + content_range_header(mpr_range.start, mpr_range.finish, mpr_total) + CRLF + CRLF
            set mpr_parts to push(mpr_parts, mpr_head + mpr_piece + CRLF)
        end
        set mpr_out to join(mpr_parts, "")
        set mpr_out to mpr_out + "--" + mpr_boundary + "--" + CRLF
        set mpr_headers to header_add([], "Content-Type", "multipart/byteranges; boundary=" + mpr_boundary)
        set mpr_headers to header_add(mpr_headers, "ETag", mpr_etag)
        set mpr_headers to header_add(mpr_headers, "Accept-Ranges", "bytes")
        set mpr_headers to header_add(mpr_headers, "Cache-Control", "no-cache")
        give back make_response(206, mpr_headers, mpr_out)
    end

    to range_response(rrs_request, rrs_body, rrs_type, rrs_etag)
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
        set rrs_total to byte_length(rrs_body)
        set rrs_parsed to parse_ranges(rrs_header, rrs_total)
        if rrs_parsed.ok is no then
            give back nothing
        end
        if length(rrs_parsed.ranges) > MAX_RANGES then
            give back nothing
        end
        if rrs_parsed.unsatisfiable is yes then
            set rrs_headers to header_add([], "Content-Range", "bytes */" + to_text(rrs_total))
            set rrs_headers to header_add(rrs_headers, "Accept-Ranges", "bytes")
            set rrs_headers to header_add(rrs_headers, "ETag", rrs_etag)
            set rrs_headers to header_add(rrs_headers, "Content-Type", TEXT_TYPE)
            give back make_response(416, rrs_headers, "Range Not Satisfiable\n")
        end
        if length(rrs_parsed.ranges) is 1 then
            set rrs_range to rrs_parsed.ranges[0]
            set rrs_piece to byte_slice_text(rrs_body, rrs_range.start, rrs_range.finish)
            set rrs_headers to header_add([], "Content-Type", rrs_type)
            set rrs_headers to header_add(rrs_headers, "Content-Range", content_range_header(rrs_range.start, rrs_range.finish, rrs_total))
            set rrs_headers to header_add(rrs_headers, "Accept-Ranges", "bytes")
            set rrs_headers to header_add(rrs_headers, "ETag", rrs_etag)
            set rrs_headers to header_add(rrs_headers, "Cache-Control", "no-cache")
            give back make_response(206, rrs_headers, rrs_piece)
        end
        give back multipart_range_response(rrs_body, rrs_type, rrs_parsed.ranges, rrs_etag)
    end

    to path_appears_directory_link(pdl_path)
        set pdl_text to to_text(pdl_path)
        set pdl_name to path.filename(pdl_text)
        if pdl_name is nothing then
            give back no
        end
        set pdl_parent to path.parent(pdl_text)
        if pdl_parent is nothing then
            give back no
        end
        if files.exists(pdl_text) is no then
            give back no
        end
        set pdl_link_parent to pdl_text + "/.."
        set pdl_link_list to ""
        set pdl_real_list to ""
        try
            set pdl_link_list to join(path.list(pdl_link_parent), "\n")
            set pdl_real_list to join(path.list(to_text(pdl_parent)), "\n")
        catch error
            set pdl_link_list to "?"
            set pdl_real_list to "!"
        end
        if pdl_link_list is pdl_real_list then
            set pdl_probe to pdl_text + "/../" + pdl_name
            if files.exists(pdl_probe) is yes then
                give back no
            end
        end
        give back yes
    end

    to static_path_confined(sc_root, sc_candidate)
        set sc_root_text to to_text(sc_root)
        set sc_candidate_text to to_text(sc_candidate)
        set sc_root_resolved to to_text(path.resolve(sc_root_text))
        set sc_candidate_resolved to to_text(path.resolve(sc_candidate_text))
        set sc_prefix to sc_root_resolved
        if ends_with(sc_prefix, "/") is no then
            set sc_prefix to sc_prefix + "/"
        end
        if sc_candidate_resolved is not sc_root_resolved and starts_with(sc_candidate_resolved, sc_prefix) is no then
            give back no
        end
        if path_appears_directory_link(sc_root_text) is yes then
            give back no
        end
        set sc_rel to ""
        if starts_with(sc_candidate_resolved, sc_prefix) then
            set sc_rel to slice_safe(sc_candidate_resolved, length(sc_prefix), length(sc_candidate_resolved) - length(sc_prefix))
        end
        if sc_rel is not "" then
            set sc_parts to text.split(sc_rel, "/")
            set sc_current to sc_root_text
            set sc_i to 0
            while sc_i < length(sc_parts) - 1
                set sc_current to to_text(path.join(sc_current, sc_parts[sc_i]))
                if path_appears_directory_link(sc_current) is yes then
                    give back no
                end
                set sc_i to sc_i + 1
            end
        end
        give back yes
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
        set rs_is_dir to no
        if files.exists(rs_full) is yes then
            try
                set rs_probe to path.list(rs_full)
                if is_list(rs_probe) then
                    set rs_is_dir to yes
                end
            catch error of Error rs_problem
                set rs_is_dir to no
            end
        end
        if rs_is_dir is yes then
            set rs_full to to_text(path.join(rs_full, DEFAULT_INDEX))
        end
        set rs_candidates to [rs_full]
        if files.exists(rs_full) is no and ends_with(rs_clean, "/") is no and rs_is_dir is no then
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
        if static_path_confined(rs_root, rs_chosen) is no then
            give back {ok: no, status: 403, path: nothing, content_type: ""}
        end
        give back {ok: yes, status: 200, path: rs_chosen, content_type: mime_type(rs_chosen)}
    end

    to serve_static(ss_request, ss_root)
        if ss_request.method is not "GET" and ss_request.method is not "HEAD" then
            set ss_wrong_headers to header_add([], "Allow", "GET, HEAD")
            set ss_wrong_headers to header_add(ss_wrong_headers, "Content-Type", TEXT_TYPE)
            give back make_response(405, ss_wrong_headers, "Method Not Allowed\n")
        end
        set ss_path to ss_request.path
        if is_text(ss_request.raw_path) then
            set ss_path to ss_request.raw_path
        else
            set ss_path to percent_decode(ss_path, no)
        end
        set ss_resolved to resolve_static(ss_root, ss_path)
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
        set ss_headers to header_add(ss_headers, "Accept-Ranges", "bytes")
        set ss_headers to header_add(ss_headers, "Cache-Control", "no-cache")
        set ss_cond to evaluate_conditionals(ss_request, ss_etag, ss_request.method)
        if ss_cond.handled is yes then
            set ss_cond_headers to ss_cond.response.headers
            set ss_cond_headers to header_set(ss_cond_headers, "ETag", ss_etag)
            set ss_cond_headers to header_set(ss_cond_headers, "Accept-Ranges", "bytes")
            if ss_cond.response.status is 304 then
                set ss_cond_headers to header_set(ss_cond_headers, "Cache-Control", "no-cache")
            end
            set ss_cond.response to make_response(ss_cond.response.status, ss_cond_headers, ss_cond.response.body)
            give back ss_cond.response
        end
        set ss_range to range_response(ss_request, ss_body, ss_resolved.content_type, ss_etag)
        if ss_range is not nothing then
            give back ss_range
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
        set hr_check_path to hr_request.path
        if is_text(hr_request.raw_path) then
            set hr_check_path to hr_request.raw_path
        else
            set hr_check_path to percent_decode(hr_check_path, no)
        end
        if has_parent_segment(hr_check_path) is yes then
            give back make_response(403, header_add([], "Content-Type", TEXT_TYPE), "Forbidden\n")
        end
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
        if hr_root is not nothing then
            if hr_request.method is "GET" or hr_request.method is "HEAD" then
                set hr_static to serve_static(hr_request, hr_root)
                if hr_static.status is not 404 then
                    give back hr_static
                end
                if length(hr_match.allowed) is 0 then
                    give back hr_static
                end
            else
                set hr_probe to resolve_static(hr_root, hr_check_path)
                if hr_probe.ok is yes then
                    set hr_wrong_headers to header_add([], "Allow", "GET, HEAD")
                    set hr_wrong_headers to header_add(hr_wrong_headers, "Content-Type", TEXT_TYPE)
                    give back make_response(405, hr_wrong_headers, "Method Not Allowed\n")
                end
                if hr_probe.status is 403 then
                    give back make_response(403, header_add([], "Content-Type", TEXT_TYPE), "Forbidden\n")
                end
                if hr_probe.status is 400 then
                    give back make_response(400, header_add([], "Content-Type", TEXT_TYPE), "Bad Request\n")
                end
            end
        end
        if length(hr_match.allowed) > 0 then
            set hr_headers to header_add([], "Allow", join(hr_match.allowed, ", "))
            set hr_headers to header_add(hr_headers, "Content-Type", TEXT_TYPE)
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
            if prc_parsed.header_oversized is yes then
                set prc_headers to header_add([], "Content-Type", TEXT_TYPE)
                set prc_headers to header_set(prc_headers, "Connection", "close")
                set prc_response to make_response(431, prc_headers, "Request Header Fields Too Large\n")
                give back {ok: no, need_more: no, consumed: 0, request: nothing, response: prc_response, output: serialize_response(prc_response, "GET"), message: prc_parsed.message}
            end
            if prc_parsed.message is "forbidden target" then
                set prc_response to make_response(403, header_add([], "Content-Type", TEXT_TYPE), "Forbidden\n")
                give back {ok: no, need_more: no, consumed: 0, request: nothing, response: prc_response, output: serialize_response(prc_response, "GET"), message: prc_parsed.message}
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

    // ---- persistent connections --------------------------------------------

    to connection_close_response(ccr_status, ccr_message)
        set ccr_headers to header_add([], "Content-Type", TEXT_TYPE)
        set ccr_headers to header_set(ccr_headers, "Connection", "close")
        give back make_response(ccr_status, ccr_headers, ccr_message + "\n")
    end

    to new_connection(nc_options)
        set nc_conn to {
            buffer: "",
            closed: no,
            keep_alive: yes,
            requests: 0,
            max_requests: DEFAULT_MAX_REQUESTS,
            idle_timeout: DEFAULT_IDLE_TIMEOUT,
            request_timeout: DEFAULT_REQUEST_TIMEOUT,
            max_header_bytes: DEFAULT_MAX_HEADER_BYTES,
            max_body_bytes: DEFAULT_MAX_BODY_BYTES,
            clock: 0,
            last_activity: 0,
            request_started: 0,
            timed_out: no,
            timeout_reason: "",
            errors: [],
            output: ""
        }
        if is_record(nc_options) then
            if is_number(nc_options.max_requests) then
                if nc_options.max_requests >= 0 then
                    set nc_conn.max_requests to floor(nc_options.max_requests)
                end
            end
            if is_number(nc_options.idle_timeout) then
                if nc_options.idle_timeout >= 0 then
                    set nc_conn.idle_timeout to nc_options.idle_timeout
                end
            end
            if is_number(nc_options.request_timeout) then
                if nc_options.request_timeout >= 0 then
                    set nc_conn.request_timeout to nc_options.request_timeout
                end
            end
            if is_number(nc_options.max_header_bytes) then
                if nc_options.max_header_bytes > 0 then
                    set nc_conn.max_header_bytes to floor(nc_options.max_header_bytes)
                end
            end
            if is_number(nc_options.max_body_bytes) then
                if nc_options.max_body_bytes > 0 then
                    set nc_conn.max_body_bytes to floor(nc_options.max_body_bytes)
                end
            end
            if is_number(nc_options.clock) then
                if nc_options.clock >= 0 then
                    set nc_conn.clock to nc_options.clock
                    set nc_conn.last_activity to nc_options.clock
                    set nc_conn.request_started to nc_options.clock
                end
            end
        end
        give back nc_conn
    end

    to request_keep_alive(rka_request)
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

    to connection_advance(ca_conn, ca_seconds)
        set ca_output to ""
        if not is_record(ca_conn) then
            give back {connection: ca_conn, output: "", closed: no, timed_out: no, reason: ""}
        end
        set ca_delta to ca_seconds
        if not is_number(ca_delta) then
            set ca_delta to 0
        end
        if ca_delta < 0 then
            set ca_delta to 0
        end
        set ca_conn.clock to ca_conn.clock + ca_delta
        if ca_conn.closed is no then
            set ca_idle to ca_conn.clock - ca_conn.last_activity
            if ca_idle < 0 then
                set ca_idle to 0
            end
            set ca_elapsed to ca_idle
            if ca_conn.buffer is not "" then
                if is_number(ca_conn.request_started) then
                    set ca_elapsed to ca_conn.clock - ca_conn.request_started
                    if ca_elapsed < 0 then
                        set ca_elapsed to 0
                    end
                end
                if ca_conn.request_timeout > 0 and ca_elapsed >= ca_conn.request_timeout then
                    set ca_conn.timed_out to yes
                    set ca_conn.timeout_reason to "request timeout"
                    set ca_conn.closed to yes
                    set ca_conn.keep_alive to no
                    set ca_response to connection_close_response(408, "Request Timeout")
                    set ca_output to serialize_response(ca_response, "GET")
                    set ca_conn.output to ca_conn.output + ca_output
                    set ca_conn.buffer to ""
                end
            else
                if ca_conn.idle_timeout > 0 and ca_idle >= ca_conn.idle_timeout then
                    set ca_conn.timed_out to yes
                    set ca_conn.timeout_reason to "idle timeout"
                    set ca_conn.closed to yes
                    set ca_conn.keep_alive to no
                end
            end
        end
        give back {connection: ca_conn, output: ca_output, closed: ca_conn.closed, timed_out: ca_conn.timed_out, reason: ca_conn.timeout_reason}
    end

    to connection_feed(cf_conn, cf_chunk, cf_router, cf_root)
        set cf_output to ""
        set cf_responses to []
        set cf_errors to []
        if not is_record(cf_conn) then
            give back {connection: cf_conn, output: "", responses: cf_responses, errors: cf_errors}
        end
        if cf_conn.closed is yes then
            give back {connection: cf_conn, output: "", responses: cf_responses, errors: cf_errors}
        end
        set cf_had_buffer to no
        if trim(cf_conn.buffer) is not "" then
            set cf_had_buffer to yes
        end
        if is_text(cf_chunk) and cf_chunk is not "" then
            set cf_conn.buffer to cf_conn.buffer + cf_chunk
        end
        if trim(cf_conn.buffer) is not "" then
            set cf_conn.last_activity to cf_conn.clock
            if cf_had_buffer is no then
                set cf_conn.request_started to cf_conn.clock
            end
        end
        set cf_running to yes
        while cf_running is yes
            if trim(cf_conn.buffer) is "" then
                set cf_conn.buffer to ""
                set cf_running to no
            else
                set cf_head to find_header_end(cf_conn.buffer)
                set cf_head_too_large to no
                if cf_head.found is yes then
                    if byte_length(slice_safe(cf_conn.buffer, 0, cf_head.index + cf_head.width)) > cf_conn.max_header_bytes then
                        set cf_head_too_large to yes
                    end
                else if byte_length(cf_conn.buffer) > cf_conn.max_header_bytes then
                    set cf_head_too_large to yes
                end
                if cf_head_too_large is yes then
                    set cf_response to connection_close_response(431, "Request Header Fields Too Large")
                    set cf_out to serialize_response(cf_response, "GET")
                    set cf_output to cf_output + cf_out
                    set cf_responses to push(cf_responses, cf_response)
                    set cf_errors to push(cf_errors, "request header too large")
                    set cf_conn.output to cf_conn.output + cf_out
                    set cf_conn.errors to push(cf_conn.errors, "request header too large")
                    set cf_conn.closed to yes
                    set cf_conn.keep_alive to no
                    set cf_conn.buffer to ""
                    set cf_running to no
                else
                    set cf_length_hint to nothing
                    if cf_head.found is yes then
                        set cf_length_hint to header_declared_length(slice_safe(cf_conn.buffer, 0, cf_head.index))
                    end
                    set cf_reject_body to no
                    if is_number(cf_length_hint) then
                        if cf_length_hint > cf_conn.max_body_bytes then
                            set cf_reject_body to yes
                        end
                    end
                    if cf_reject_body is yes then
                        set cf_response to connection_close_response(413, "Payload Too Large")
                        set cf_out to serialize_response(cf_response, "GET")
                        set cf_output to cf_output + cf_out
                        set cf_responses to push(cf_responses, cf_response)
                        set cf_errors to push(cf_errors, "payload too large")
                        set cf_conn.output to cf_conn.output + cf_out
                        set cf_conn.errors to push(cf_conn.errors, "payload too large")
                        set cf_conn.closed to yes
                        set cf_conn.keep_alive to no
                        set cf_conn.buffer to ""
                        set cf_running to no
                    else
                        set cf_parsed to parse_request_bounded(cf_conn.buffer, cf_conn.max_body_bytes, cf_conn.max_header_bytes)
                        if cf_parsed.need_more is yes then
                            set cf_running to no
                        else if cf_parsed.header_oversized is yes then
                            set cf_response to connection_close_response(431, "Request Header Fields Too Large")
                            set cf_out to serialize_response(cf_response, "GET")
                            set cf_output to cf_output + cf_out
                            set cf_responses to push(cf_responses, cf_response)
                            set cf_errors to push(cf_errors, cf_parsed.message)
                            set cf_conn.output to cf_conn.output + cf_out
                            set cf_conn.errors to push(cf_conn.errors, cf_parsed.message)
                            set cf_conn.closed to yes
                            set cf_conn.keep_alive to no
                            set cf_conn.buffer to ""
                            set cf_running to no
                        else if cf_parsed.oversized is yes then
                            set cf_response to connection_close_response(413, "Payload Too Large")
                            set cf_out to serialize_response(cf_response, "GET")
                            set cf_output to cf_output + cf_out
                            set cf_responses to push(cf_responses, cf_response)
                            set cf_errors to push(cf_errors, "payload too large")
                            set cf_conn.output to cf_conn.output + cf_out
                            set cf_conn.errors to push(cf_conn.errors, "payload too large")
                            set cf_conn.closed to yes
                            set cf_conn.keep_alive to no
                            set cf_conn.buffer to ""
                            set cf_running to no
                        else if cf_parsed.ok is no then
                            set cf_error_status to 400
                            if cf_parsed.message is "forbidden target" then
                                set cf_error_status to 403
                            end
                            set cf_response to connection_close_response(cf_error_status, reason_phrase(cf_error_status))
                            set cf_out to serialize_response(cf_response, "GET")
                            set cf_output to cf_output + cf_out
                            set cf_responses to push(cf_responses, cf_response)
                            set cf_errors to push(cf_errors, cf_parsed.message)
                            set cf_conn.output to cf_conn.output + cf_out
                            set cf_conn.errors to push(cf_conn.errors, cf_parsed.message)
                            set cf_conn.closed to yes
                            set cf_conn.keep_alive to no
                            set cf_conn.buffer to ""
                            set cf_running to no
                        else if byte_length(cf_parsed.request.body) > cf_conn.max_body_bytes then
                            set cf_response to connection_close_response(413, "Payload Too Large")
                            set cf_out to serialize_response(cf_response, cf_parsed.request.method)
                            set cf_output to cf_output + cf_out
                            set cf_responses to push(cf_responses, cf_response)
                            set cf_errors to push(cf_errors, "payload too large")
                            set cf_conn.output to cf_conn.output + cf_out
                            set cf_conn.errors to push(cf_conn.errors, "payload too large")
                            set cf_conn.closed to yes
                            set cf_conn.keep_alive to no
                            set cf_conn.buffer to ""
                            set cf_running to no
                        else
                            set cf_keep to request_keep_alive(cf_parsed.request)
                            set cf_conn.requests to cf_conn.requests + 1
                            if cf_conn.max_requests > 0 and cf_conn.requests >= cf_conn.max_requests then
                                set cf_keep to no
                            end
                            set cf_response to handle_request(cf_router, cf_parsed.request, cf_root)
                            set cf_header_value to "keep-alive"
                            if cf_keep is no then
                                set cf_header_value to "close"
                            end
                            set cf_response.headers to header_set(cf_response.headers, "Connection", cf_header_value)
                            set cf_out to serialize_response(cf_response, cf_parsed.request.method)
                            set cf_output to cf_output + cf_out
                            set cf_responses to push(cf_responses, cf_response)
                            set cf_conn.output to cf_conn.output + cf_out
                            set cf_conn.keep_alive to cf_keep
                            set cf_conn.last_activity to cf_conn.clock
                            if cf_parsed.consumed <= 0 then
                                set cf_conn.buffer to ""
                                set cf_running to no
                            else
                                set cf_conn.buffer to slice_safe(cf_conn.buffer, cf_parsed.consumed, length(cf_conn.buffer) - cf_parsed.consumed)
                                if trim(cf_conn.buffer) is not "" then
                                    set cf_conn.request_started to cf_conn.clock
                                end
                            end
                            if cf_keep is no then
                                set cf_conn.closed to yes
                                set cf_running to no
                            end
                        end
                    end
                end
            end
        end
        give back {connection: cf_conn, output: cf_output, responses: cf_responses, errors: cf_errors}
    end

    to serve_connection(sc_raw, sc_router, sc_root, sc_options)
        set sc_conn to new_connection(sc_options)
        set sc_feed to connection_feed(sc_conn, sc_raw, sc_router, sc_root)
        set sc_done to sc_feed.connection
        give back {
            output: sc_feed.output,
            count: length(sc_feed.responses),
            errors: sc_feed.errors,
            closed: sc_done.closed,
            keep_alive: sc_done.keep_alive,
            buffered: sc_done.buffer,
            requests: sc_done.requests,
            connection: sc_done
        }
    end

    to serve_stdio_connection(ssk_router, ssk_root, ssk_options)
        set ssk_conn to new_connection(ssk_options)
        set ssk_running to yes
        set ssk_empty_count to 0
        while ssk_running is yes
            set ssk_line to ""
            set ssk_eof to no
            try
                set ssk_line to input()
            catch error
                set ssk_eof to yes
            end
            if ssk_eof is yes then
                set ssk_running to no
            else if ssk_line is "" and trim(ssk_conn.buffer) is "" then
                set ssk_running to no
            else
                set ssk_feed to connection_feed(ssk_conn, ssk_line + "\n", ssk_router, ssk_root)
                set ssk_conn to ssk_feed.connection
                if ssk_feed.output is not "" then
                    console.log(ssk_feed.output)
                end
                if ssk_line is "" and ssk_feed.output is "" and trim(ssk_conn.buffer) is not "" then
                    set ssk_empty_count to ssk_empty_count + 1
                    if ssk_empty_count >= 2 then
                        set ssk_running to no
                    end
                else
                    set ssk_empty_count to 0
                end
                if ssk_conn.closed is yes then
                    set ssk_running to no
                end
            end
        end
        if ssk_conn.closed is no and trim(ssk_conn.buffer) is not "" then
            set ssk_final to connection_feed(ssk_conn, "", ssk_router, ssk_root)
            if ssk_final.output is not "" then
                console.log(ssk_final.output)
            end
        end
        give back nothing
    end

    to line_stream_feed(lsf_buffer, lsf_line, lsf_router, lsf_root)
        set lsf_next to lsf_buffer
        if not is_text(lsf_next) then
            set lsf_next to ""
        end
        if is_text(lsf_line) then
            set lsf_next to lsf_next + lsf_line + "\n"
        end
        set lsf_output to ""
        set lsf_count to 0
        set lsf_running to yes
        while lsf_running is yes
            if trim(lsf_next) is "" then
                set lsf_next to ""
                set lsf_running to no
            else
                set lsf_result to process_request(lsf_next, lsf_router, lsf_root)
                if lsf_result.need_more is yes then
                    set lsf_running to no
                else
                    set lsf_output to lsf_output + lsf_result.output
                    set lsf_count to lsf_count + 1
                    if lsf_result.consumed <= 0 then
                        set lsf_next to ""
                        set lsf_running to no
                    else
                        set lsf_next to slice_safe(lsf_next, lsf_result.consumed, length(lsf_next) - lsf_result.consumed)
                    end
                end
            end
        end
        give back {buffer: lsf_next, output: lsf_output, count: lsf_count}
    end

    to serve_line_stream(sls_lines, sls_router, sls_root)
        set sls_buffer to ""
        set sls_output to ""
        set sls_count to 0
        for each sls_line in sls_lines
            set sls_feed to line_stream_feed(sls_buffer, sls_line, sls_router, sls_root)
            set sls_buffer to sls_feed.buffer
            set sls_output to sls_output + sls_feed.output
            set sls_count to sls_count + sls_feed.count
        end
        if trim(sls_buffer) is not "" then
            set sls_final to process_request(sls_buffer, sls_router, sls_root)
            set sls_output to sls_output + sls_final.output
            set sls_count to sls_count + 1
        end
        give back {output: sls_output, count: sls_count}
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
                set ssi_feed to line_stream_feed(ssi_buffer, ssi_line, ssi_router, ssi_root)
                set ssi_buffer to ssi_feed.buffer
                if ssi_feed.output is not "" then
                    console.log(ssi_feed.output)
                end
                if ssi_line is "" and trim(ssi_buffer) is "" and ssi_feed.count is 0 then
                    set ssi_running to no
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

    // ---- production hardening: persistence helpers -------------------------

    to ah_record_get(arg_rec, arg_name, arg_default)
        if not is_record(arg_rec) then
            give back arg_default
        end
        for each arg_key in keys(arg_rec)
            if arg_key is arg_name then
                set arg_found to collections.field(arg_rec, arg_key)
                if arg_found is not nothing then
                    give back arg_found
                end
                give back arg_default
            end
        end
        give back arg_default
    end

    to ah_list_concat(alc_left, alc_right)
        set alc_out to []
        for each alc_item in alc_left
            set alc_out to push(alc_out, alc_item)
        end
        for each alc_item in alc_right
            set alc_out to push(alc_out, alc_item)
        end
        give back alc_out
    end

    to ah_tail_list(atl_items, atl_limit)
        set atl_limit_ok to atl_limit
        if not is_number(atl_limit_ok) then
            set atl_limit_ok to 0
        end
        if atl_limit_ok < 1 then
            give back []
        end
        if length(atl_items) <= atl_limit_ok then
            give back atl_items
        end
        set atl_tail to skip(atl_items, length(atl_items) - atl_limit_ok)
        give back atl_tail
    end

    to ah_remove_quiet(arq_path)
        try
            if files.exists(arq_path) is yes then
                files.delete(arq_path)
            end
        catch error
            give back no
        end
        give back yes
    end

    to ah_unique_temp_path(utp_base, utp_tag)
        if not is_text(utp_base) then
            give back ""
        end
        if trim(utp_base) is "" then
            give back ""
        end
        set utp_now to time.now()
        set utp_stamp to to_text(utp_now.seconds) + "." + to_text(utp_now.nanoseconds) + "." + to_text(random())
        set utp_candidate to utp_base + "." + to_text(utp_tag) + "." + utp_stamp
        set utp_tries to 0
        while files.exists(utp_candidate) is yes and utp_tries < 100
            set utp_tries to utp_tries + 1
            set utp_candidate to utp_base + "." + to_text(utp_tag) + "." + utp_stamp + "." + to_text(utp_tries)
        end
        if files.exists(utp_candidate) is yes then
            give back ""
        end
        give back utp_candidate
    end

    to ah_read_text_ct(rct_path)
        set rct_text to ""
        try
            set rct_text to files.read(rct_path)
        catch error of Error rct_problem
            give back {ok: no, text: "", message: rct_problem.message}
        end
        give back {ok: yes, text: rct_text, message: ""}
    end

    to ah_atomic_write(awt_path, awt_text)
        if not is_text(awt_path) then
            give back {ok: no, message: "no path given"}
        end
        if trim(awt_path) is "" then
            give back {ok: no, message: "no path given"}
        end
        if not is_text(awt_text) then
            give back {ok: no, message: "content is not text"}
        end
        set awt_temporary to ah_unique_temp_path(awt_path, "tmp")
        if awt_temporary is "" then
            give back {ok: no, message: "cannot choose a temporary path for " + awt_path}
        end
        try
            files.write(awt_temporary, awt_text)
            files.rename(awt_temporary, awt_path)
        catch error of Error awt_problem
            ah_remove_quiet(awt_temporary)
            give back {ok: no, message: "cannot write " + awt_path + ": " + awt_problem.message}
        end
        give back {ok: yes, message: ""}
    end

    // ---- production hardening: durable access journal ----------------------

    to access_log_format_ok(alf_format)
        if not is_text(alf_format) then
            give back no
        end
        set alf_value to lowercase(trim(alf_format))
        if alf_value is "json" or alf_value is "common" or alf_value is "combined" then
            give back yes
        end
        give back no
    end

    to new_access_log(nal_options)
        set nal_log to {
            path: "",
            enabled: no,
            format: "json",
            limit_bytes: DEFAULT_ACCESS_LOG_LIMIT,
            backups: DEFAULT_ACCESS_LOG_BACKUPS,
            max_line: DEFAULT_ACCESS_LOG_MAX_LINE,
            max_memory: DEFAULT_ACCESS_LOG_MEMORY,
            entries: [],
            bytes: 0,
            lines: 0,
            dropped: 0,
            invalid: 0,
            rotations: 0,
            loaded: no,
            recovered: no,
            errors: [],
            last_error: ""
        }
        if is_record(nal_options) then
            set nal_path to ah_record_get(nal_options, "path", "")
            if guard_nonblank_text(nal_path) is yes then
                set nal_log.path to nal_path
                set nal_log.enabled to yes
            end
            set nal_format to ah_record_get(nal_options, "format", nal_log.format)
            if access_log_format_ok(nal_format) is yes then
                set nal_log.format to lowercase(trim(nal_format))
            end
            set nal_limit to ah_record_get(nal_options, "limit_bytes", nal_log.limit_bytes)
            if guard_number_at_least(nal_limit, 0) is yes then
                set nal_log.limit_bytes to floor(nal_limit)
            end
            set nal_backups to ah_record_get(nal_options, "backups", nal_log.backups)
            if guard_number_at_least(nal_backups, 0) is yes then
                set nal_log.backups to floor(nal_backups)
            end
            set nal_max_line to ah_record_get(nal_options, "max_line", nal_log.max_line)
            if guard_number_above(nal_max_line, 0) is yes then
                set nal_log.max_line to floor(nal_max_line)
            end
            set nal_max_memory to ah_record_get(nal_options, "max_memory", nal_log.max_memory)
            if guard_number_above(nal_max_memory, 0) is yes then
                set nal_log.max_memory to floor(nal_max_memory)
            end
            set nal_enabled to ah_record_get(nal_options, "enabled", nothing)
            if nal_enabled is yes or nal_enabled is no then
                set nal_log.enabled to nal_enabled
            end
        end
        give back nal_log
    end

    to access_log_normalize(aln_value)
        set aln_log to new_access_log({})
        if not is_record(aln_value) then
            give back aln_log
        end
        set aln_path to ah_record_get(aln_value, "path", aln_log.path)
        if is_text(aln_path) then
            set aln_log.path to aln_path
            if trim(aln_path) is not "" then
                set aln_log.enabled to yes
            end
        end
        set aln_enabled to ah_record_get(aln_value, "enabled", aln_log.enabled)
        if aln_enabled is yes or aln_enabled is no then
            set aln_log.enabled to aln_enabled
        end
        set aln_format to ah_record_get(aln_value, "format", aln_log.format)
        if access_log_format_ok(aln_format) is yes then
            set aln_log.format to lowercase(trim(aln_format))
        end
        set aln_limit to ah_record_get(aln_value, "limit_bytes", aln_log.limit_bytes)
        if guard_number_at_least(aln_limit, 0) is yes then
            set aln_log.limit_bytes to floor(aln_limit)
        end
        set aln_backups to ah_record_get(aln_value, "backups", aln_log.backups)
        if guard_number_at_least(aln_backups, 0) is yes then
            set aln_log.backups to floor(aln_backups)
        end
        set aln_max_line to ah_record_get(aln_value, "max_line", aln_log.max_line)
        if guard_number_above(aln_max_line, 0) is yes then
            set aln_log.max_line to floor(aln_max_line)
        end
        set aln_max_memory to ah_record_get(aln_value, "max_memory", aln_log.max_memory)
        if guard_number_above(aln_max_memory, 0) is yes then
            set aln_log.max_memory to floor(aln_max_memory)
        end
        set aln_entries to ah_record_get(aln_value, "entries", aln_log.entries)
        if is_list(aln_entries) then
            set aln_log.entries to aln_entries
        end
        set aln_bytes to ah_record_get(aln_value, "bytes", aln_log.bytes)
        if guard_number_at_least(aln_bytes, 0) is yes then
            set aln_log.bytes to floor(aln_bytes)
        end
        set aln_lines to ah_record_get(aln_value, "lines", aln_log.lines)
        if guard_number_at_least(aln_lines, 0) is yes then
            set aln_log.lines to floor(aln_lines)
        end
        set aln_dropped to ah_record_get(aln_value, "dropped", aln_log.dropped)
        if guard_number_at_least(aln_dropped, 0) is yes then
            set aln_log.dropped to floor(aln_dropped)
        end
        set aln_invalid to ah_record_get(aln_value, "invalid", aln_log.invalid)
        if guard_number_at_least(aln_invalid, 0) is yes then
            set aln_log.invalid to floor(aln_invalid)
        end
        set aln_rotations to ah_record_get(aln_value, "rotations", aln_log.rotations)
        if guard_number_at_least(aln_rotations, 0) is yes then
            set aln_log.rotations to floor(aln_rotations)
        end
        set aln_loaded to ah_record_get(aln_value, "loaded", aln_log.loaded)
        if aln_loaded is yes or aln_loaded is no then
            set aln_log.loaded to aln_loaded
        end
        set aln_recovered to ah_record_get(aln_value, "recovered", aln_log.recovered)
        if aln_recovered is yes or aln_recovered is no then
            set aln_log.recovered to aln_recovered
        end
        set aln_errors to ah_record_get(aln_value, "errors", aln_log.errors)
        if is_list(aln_errors) then
            set aln_log.errors to aln_errors
        end
        set aln_last_error to ah_record_get(aln_value, "last_error", aln_log.last_error)
        if is_text(aln_last_error) then
            set aln_log.last_error to aln_last_error
        end
        give back aln_log
    end

    to access_log_sanitize(als_value)
        if not is_text(als_value) then
            give back ""
        end
        set als_text to text.replace(als_value, "\r", " ")
        set als_text to text.replace(als_text, "\n", " ")
        set als_text to text.replace(als_text, "\"", "'")
        give back als_text
    end

    to access_log_field(alf_entry, alf_name, alf_default)
        set alf_value to ah_record_get(alf_entry, alf_name, alf_default)
        if alf_value is nothing then
            give back alf_default
        end
        give back alf_value
    end

    to access_log_record(alr_request, alr_response, alr_options)
        set alr_clock to time.now().seconds
        if is_record(alr_options) then
            set alr_clock_option to ah_record_get(alr_options, "clock", nothing)
            if guard_number_at_least(alr_clock_option, 0) is yes then
                set alr_clock to alr_clock_option
            end
        end
        set alr_method to ""
        set alr_target to ""
        set alr_version to ""
        set alr_host to ""
        set alr_agent to ""
        if is_record(alr_request) then
            set alr_method to ah_record_get(alr_request, "method", "")
            set alr_target to ah_record_get(alr_request, "target", "")
            if not is_text(alr_target) then
                set alr_target to ""
            end
            if alr_target is "" then
                set alr_target to ah_record_get(alr_request, "path", "/")
                if not is_text(alr_target) then
                    set alr_target to "/"
                end
                set alr_query to ah_record_get(alr_request, "query", "")
                if is_text(alr_query) then
                    if alr_query is not "" then
                        set alr_target to alr_target + "?" + alr_query
                    end
                end
            end
            set alr_version to ah_record_get(alr_request, "version", "")
            set alr_host to ah_record_get(alr_request, "host", "")
            if is_list(alr_request.headers) then
                set alr_host_header to header_get(alr_request.headers, "host")
                if alr_host_header is not nothing then
                    set alr_host to alr_host_header
                end
                set alr_agent_header to header_get(alr_request.headers, "user-agent")
                if alr_agent_header is not nothing then
                    set alr_agent to alr_agent_header
                end
            end
        end
        set alr_status to 0
        set alr_bytes to 0
        if is_record(alr_response) then
            set alr_status_value to ah_record_get(alr_response, "status", 0)
            if is_number(alr_status_value) then
                set alr_status to floor(alr_status_value)
            end
            set alr_body to ah_record_get(alr_response, "body", "")
            if is_text(alr_body) then
                set alr_bytes to byte_length(alr_body)
            end
        end
        set alr_remote to ""
        set alr_request_id to ""
        set alr_duration to 0
        set alr_referer to ""
        if is_record(alr_options) then
            set alr_remote to ah_record_get(alr_options, "remote", "")
            set alr_request_id to ah_record_get(alr_options, "request_id", "")
            set alr_referer to ah_record_get(alr_options, "referer", "")
            set alr_duration_value to ah_record_get(alr_options, "duration_ms", 0)
            if guard_number_at_least(alr_duration_value, 0) is yes then
                set alr_duration to floor(alr_duration_value)
            end
        end
        give back {
            version: ACCESS_LOG_VERSION,
            ts: alr_clock,
            method: to_text(alr_method),
            target: to_text(alr_target),
            http_version: to_text(alr_version),
            status: alr_status,
            bytes: alr_bytes,
            duration_ms: alr_duration,
            remote: to_text(alr_remote),
            host: to_text(alr_host),
            user_agent: to_text(alr_agent),
            referer: to_text(alr_referer),
            request_id: to_text(alr_request_id)
        }
    end

    to access_log_line(all_entry, all_format)
        set all_format_ok to "json"
        if access_log_format_ok(all_format) is yes then
            set all_format_ok to lowercase(trim(all_format))
        end
        if all_format_ok is "json" then
            give back json.stringify(all_entry)
        end
        set all_ts to access_log_field(all_entry, "ts", 0)
        if not is_number(all_ts) then
            set all_ts to 0
        end
        set all_remote to access_log_sanitize(access_log_field(all_entry, "remote", ""))
        if all_remote is "" then
            set all_remote to "-"
        end
        set all_method to access_log_sanitize(access_log_field(all_entry, "method", ""))
        set all_target to access_log_sanitize(access_log_field(all_entry, "target", ""))
        set all_version to access_log_sanitize(access_log_field(all_entry, "http_version", ""))
        set all_status to access_log_field(all_entry, "status", 0)
        set all_bytes to access_log_field(all_entry, "bytes", 0)
        set all_line to all_remote + " - - [" + time.format(all_ts, "%d/%b/%Y:%H:%M:%S +0000") + "] \"" + all_method + " " + all_target + " " + all_version + "\" " + to_text(all_status) + " " + to_text(all_bytes)
        if all_format_ok is "combined" then
            set all_referer to access_log_sanitize(access_log_field(all_entry, "referer", ""))
            if all_referer is "" then
                set all_referer to "-"
            end
            set all_agent to access_log_sanitize(access_log_field(all_entry, "user_agent", ""))
            if all_agent is "" then
                set all_agent to "-"
            end
            set all_line to all_line + " \"" + all_referer + "\" \"" + all_agent + "\""
        end
        give back all_line
    end

    to access_log_common_valid(acv_line, acv_format)
        set acv_pattern to "^[^ ]+ - - \\[[^]]+\\] \"[^\"]*\" [0-9]+ [0-9]+$"
        if lowercase(trim(acv_format)) is "combined" then
            set acv_pattern to "^[^ ]+ - - \\[[^]]+\\] \"[^\"]*\" [0-9]+ [0-9]+ \"[^\"]*\" \"[^\"]*\"$"
        end
        try
            give back regex.is_match(acv_line, acv_pattern)
        catch error
            give back no
        end
    end

    to access_log_line_valid(alv_line, alv_format)
        if not is_text(alv_line) then
            give back no
        end
        if trim(alv_line) is "" then
            give back no
        end
        if not access_log_format_ok(alv_format) then
            give back no
        end
        if lowercase(trim(alv_format)) is not "json" then
            give back access_log_common_valid(alv_line, alv_format)
        end
        set alv_value to nothing
        try
            set alv_value to json.parse(alv_line)
        catch error
            give back no
        end
        give back is_record(alv_value)
    end

    to access_log_rotate(alt_log)
        set alt_path to alt_log.path
        if not guard_nonblank_text(alt_path) then
            give back alt_log
        end
        if alt_log.backups <= 0 then
            ah_remove_quiet(alt_path)
            set alt_log.bytes to 0
            set alt_log.lines to 0
            set alt_log.rotations to alt_log.rotations + 1
            give back alt_log
        end
        set alt_index to alt_log.backups
        while alt_index >= 1
            set alt_from to alt_path
            if alt_index > 1 then
                set alt_from to alt_path + "." + to_text(alt_index - 1)
            end
            set alt_to to alt_path + "." + to_text(alt_index)
            if files.exists(alt_to) is yes then
                ah_remove_quiet(alt_to)
            end
            if files.exists(alt_from) is yes then
                try
                    files.rename(alt_from, alt_to)
                catch error
                    set alt_log.last_error to "cannot rotate " + alt_from
                end
            end
            set alt_index to alt_index - 1
        end
        set alt_log.bytes to 0
        set alt_log.lines to 0
        set alt_log.rotations to alt_log.rotations + 1
        give back alt_log
    end

    to access_log_append(ala_log, ala_entry)
        if not is_record(ala_log) then
            give back {ok: no, log: new_access_log({}), message: "access log state is not a record"}
        end
        set ala_updated to access_log_normalize(ala_log)
        set ala_line to access_log_line(ala_entry, ala_updated.format)
        if byte_length(ala_line) > ala_updated.max_line then
            set ala_updated.dropped to ala_updated.dropped + 1
            set ala_updated.last_error to "access log line exceeds max_line"
            set ala_updated.errors to ah_tail_list(push(ala_updated.errors, "access log line exceeds max_line"), 32)
            give back {ok: no, log: ala_updated, message: "access log line exceeds max_line"}
        end
        set ala_memory to push(ala_updated.entries, ala_entry)
        set ala_updated.entries to ah_tail_list(ala_memory, ala_updated.max_memory)
        set ala_active to ala_updated.enabled
        if ala_active is yes then
            if not guard_nonblank_text(ala_updated.path) then
                set ala_active to no
            end
        end
        if ala_active is no then
            set ala_updated.lines to ala_updated.lines + 1
            give back {ok: yes, log: ala_updated, message: ""}
        end
        if ala_updated.bytes is 0 and files.exists(ala_updated.path) is yes then
            set ala_existing to ah_read_text_ct(ala_updated.path)
            if ala_existing.ok is yes then
                set ala_updated.bytes to byte_length(ala_existing.text)
                set ala_updated.lines to 0
                for each ala_existing_line in text.split(ala_existing.text, "\n")
                    if trim(ala_existing_line) is not "" then
                        set ala_updated.lines to ala_updated.lines + 1
                    end
                end
            end
        end
        if ala_updated.limit_bytes > 0 and ala_updated.bytes > 0 then
            if ala_updated.bytes + byte_length(ala_line) + 1 > ala_updated.limit_bytes then
                set ala_updated to access_log_rotate(ala_updated)
            end
        end
        try
            if files.exists(ala_updated.path) is yes then
                files.append(ala_updated.path, ala_line + "\n")
            else
                files.write(ala_updated.path, ala_line + "\n")
            end
        catch error of Error ala_problem
            set ala_updated.dropped to ala_updated.dropped + 1
            set ala_updated.last_error to "cannot append access log: " + ala_problem.message
            set ala_updated.errors to ah_tail_list(push(ala_updated.errors, ala_updated.last_error), 32)
            give back {ok: no, log: ala_updated, message: ala_updated.last_error}
        end
        set ala_updated.bytes to ala_updated.bytes + byte_length(ala_line) + 1
        set ala_updated.lines to ala_updated.lines + 1
        give back {ok: yes, log: ala_updated, message: ""}
    end

    to access_log_load(all_path, all_options)
        set all_log to new_access_log(all_options)
        if not guard_nonblank_text(all_path) then
            set all_log.enabled to no
            give back {ok: yes, log: all_log, recovered: no, message: ""}
        end
        set all_log.path to all_path
        set all_log.enabled to yes
        set all_source to all_path
        set all_recovered to no
        if files.exists(all_path) is no then
            set all_backup to all_path + ".1"
            if files.exists(all_backup) is yes then
                set all_source to all_backup
                set all_recovered to yes
            end
        end
        if files.exists(all_source) is no then
            set all_log.loaded to yes
            give back {ok: yes, log: all_log, recovered: no, message: ""}
        end
        set all_read to ah_read_text_ct(all_source)
        if all_read.ok is no then
            set all_log.last_error to all_read.message
            give back {ok: no, log: all_log, recovered: no, message: all_read.message}
        end
        if all_recovered is yes then
            set all_restore to ah_atomic_write(all_path, all_read.text)
            if all_restore.ok is no then
                set all_log.last_error to all_restore.message
            end
        end
        set all_log.bytes to byte_length(all_read.text)
        set all_stored to []
        set all_valid to 0
        set all_invalid to 0
        set all_total to 0
        for each all_line in text.split(all_read.text, "\n")
            if trim(all_line) is not "" then
                set all_total to all_total + 1
                if byte_length(all_line) > all_log.max_line then
                    set all_invalid to all_invalid + 1
                else if access_log_line_valid(all_line, all_log.format) is no then
                    set all_invalid to all_invalid + 1
                else
                    set all_valid to all_valid + 1
                    set all_entry to {text: all_line}
                    if all_log.format is "json" then
                        try
                            set all_entry to json.parse(all_line)
                        catch error
                            set all_entry to {text: all_line}
                        end
                    end
                    set all_stored to push(all_stored, all_entry)
                end
            end
        end
        set all_log.entries to ah_tail_list(all_stored, all_log.max_memory)
        set all_log.lines to all_total
        set all_log.invalid to all_invalid
        set all_log.recovered to all_recovered
        set all_log.loaded to yes
        give back {ok: yes, log: all_log, recovered: all_recovered, message: ""}
    end

    to access_log_verify(alv_path, alv_options)
        if not guard_nonblank_text(alv_path) then
            give back {ok: no, valid: 0, invalid: 0, total: 0, bytes: 0, message: "no access log path given"}
        end
        if files.exists(alv_path) is no then
            give back {ok: no, valid: 0, invalid: 0, total: 0, bytes: 0, message: "access log not found: " + alv_path}
        end
        set alv_log to new_access_log(alv_options)
        set alv_read to ah_read_text_ct(alv_path)
        if alv_read.ok is no then
            give back {ok: no, valid: 0, invalid: 0, total: 0, bytes: 0, message: alv_read.message}
        end
        set alv_valid to 0
        set alv_invalid to 0
        set alv_total to 0
        for each alv_line in text.split(alv_read.text, "\n")
            if trim(alv_line) is not "" then
                set alv_total to alv_total + 1
                if byte_length(alv_line) > alv_log.max_line then
                    set alv_invalid to alv_invalid + 1
                else if access_log_line_valid(alv_line, alv_log.format) is no then
                    set alv_invalid to alv_invalid + 1
                else
                    set alv_valid to alv_valid + 1
                end
            end
        end
        give back {ok: alv_invalid is 0, valid: alv_valid, invalid: alv_invalid, total: alv_total, bytes: byte_length(alv_read.text), message: ""}
    end

    to access_log_repair(alr_path, alr_options)
        if not guard_nonblank_text(alr_path) then
            give back {ok: no, valid: 0, dropped: 0, message: "no access log path given"}
        end
        set alr_source to alr_path
        if files.exists(alr_path) is no then
            if files.exists(alr_path + ".1") is yes then
                set alr_source to alr_path + ".1"
            else
                give back {ok: no, valid: 0, dropped: 0, message: "access log not found: " + alr_path}
            end
        end
        set alr_log to new_access_log(alr_options)
        set alr_read to ah_read_text_ct(alr_source)
        if alr_read.ok is no then
            give back {ok: no, valid: 0, dropped: 0, message: alr_read.message}
        end
        if files.exists(alr_path) is yes then
            set alr_backup_read to ah_read_text_ct(alr_path)
            if alr_backup_read.ok is yes then
                ah_atomic_write(alr_path + ".bak", alr_backup_read.text)
            end
        end
        set alr_valid_lines to []
        set alr_valid to 0
        set alr_dropped to 0
        for each alr_line in text.split(alr_read.text, "\n")
            if trim(alr_line) is not "" then
                if byte_length(alr_line) > alr_log.max_line then
                    set alr_dropped to alr_dropped + 1
                else if access_log_line_valid(alr_line, alr_log.format) is no then
                    set alr_dropped to alr_dropped + 1
                else
                    set alr_valid to alr_valid + 1
                    set alr_valid_lines to push(alr_valid_lines, alr_line)
                end
            end
        end
        set alr_content to ""
        if length(alr_valid_lines) > 0 then
            set alr_content to join(alr_valid_lines, "\n") + "\n"
        end
        set alr_write to ah_atomic_write(alr_path, alr_content)
        if alr_write.ok is no then
            give back {ok: no, valid: alr_valid, dropped: alr_dropped, message: alr_write.message}
        end
        give back {ok: yes, valid: alr_valid, dropped: alr_dropped, message: ""}
    end

    to access_log_stats(als_log)
        set als_ready to access_log_normalize(als_log)
        give back {
            path: als_ready.path,
            enabled: als_ready.enabled,
            format: als_ready.format,
            lines: als_ready.lines,
            bytes: als_ready.bytes,
            dropped: als_ready.dropped,
            invalid: als_ready.invalid,
            rotations: als_ready.rotations,
            loaded: als_ready.loaded,
            recovered: als_ready.recovered
        }
    end

    // ---- production hardening: persisted connection sessions ----------------

    to connection_snapshot(css_conn)
        set css_errors to []
        if is_record(css_conn) then
            if is_list(css_conn.errors) then
                set css_errors to ah_tail_list(css_conn.errors, 32)
            end
        end
        set css_buffer to ""
        if is_record(css_conn) then
            if is_text(css_conn.buffer) then
                set css_buffer to css_conn.buffer
            end
        end
        give back {
            version: CONNECTION_STATE_VERSION,
            app: SERVER_NAME,
            app_version: SERVER_VERSION,
            buffer: css_buffer,
            closed: ah_record_get(css_conn, "closed", no),
            keep_alive: ah_record_get(css_conn, "keep_alive", yes),
            requests: ah_record_get(css_conn, "requests", 0),
            max_requests: ah_record_get(css_conn, "max_requests", DEFAULT_MAX_REQUESTS),
            idle_timeout: ah_record_get(css_conn, "idle_timeout", DEFAULT_IDLE_TIMEOUT),
            request_timeout: ah_record_get(css_conn, "request_timeout", DEFAULT_REQUEST_TIMEOUT),
            max_header_bytes: ah_record_get(css_conn, "max_header_bytes", DEFAULT_MAX_HEADER_BYTES),
            max_body_bytes: ah_record_get(css_conn, "max_body_bytes", DEFAULT_MAX_BODY_BYTES),
            clock: ah_record_get(css_conn, "clock", 0),
            last_activity: ah_record_get(css_conn, "last_activity", 0),
            request_started: ah_record_get(css_conn, "request_started", 0),
            timed_out: ah_record_get(css_conn, "timed_out", no),
            timeout_reason: ah_record_get(css_conn, "timeout_reason", ""),
            errors: css_errors
        }
    end

    to connection_restore(crs_snapshot, crs_options)
        if not is_record(crs_snapshot) then
            give back {ok: no, connection: new_connection(crs_options), message: "connection snapshot is not a record"}
        end
        set crs_version to ah_record_get(crs_snapshot, "version", 0)
        if crs_version is not CONNECTION_STATE_VERSION then
            give back {ok: no, connection: new_connection(crs_options), message: "unsupported connection snapshot version"}
        end
        set crs_buffer to ah_record_get(crs_snapshot, "buffer", "")
        if not is_text(crs_buffer) then
            give back {ok: no, connection: new_connection(crs_options), message: "connection buffer is not text"}
        end
        set crs_conn to new_connection({
            max_requests: ah_record_get(crs_snapshot, "max_requests", DEFAULT_MAX_REQUESTS),
            idle_timeout: ah_record_get(crs_snapshot, "idle_timeout", DEFAULT_IDLE_TIMEOUT),
            request_timeout: ah_record_get(crs_snapshot, "request_timeout", DEFAULT_REQUEST_TIMEOUT),
            max_header_bytes: ah_record_get(crs_snapshot, "max_header_bytes", DEFAULT_MAX_HEADER_BYTES),
            max_body_bytes: ah_record_get(crs_snapshot, "max_body_bytes", DEFAULT_MAX_BODY_BYTES),
            clock: ah_record_get(crs_snapshot, "clock", 0)
        })
        set crs_conn.buffer to crs_buffer
        set crs_closed to ah_record_get(crs_snapshot, "closed", no)
        if crs_closed is yes or crs_closed is no then
            set crs_conn.closed to crs_closed
        end
        set crs_keep_alive to ah_record_get(crs_snapshot, "keep_alive", yes)
        if crs_keep_alive is yes or crs_keep_alive is no then
            set crs_conn.keep_alive to crs_keep_alive
        end
        set crs_requests to ah_record_get(crs_snapshot, "requests", 0)
        if guard_number_at_least(crs_requests, 0) is yes then
            set crs_conn.requests to floor(crs_requests)
        end
        set crs_last to ah_record_get(crs_snapshot, "last_activity", crs_conn.clock)
        if guard_number_at_least(crs_last, 0) is yes then
            set crs_conn.last_activity to crs_last
        end
        set crs_started to ah_record_get(crs_snapshot, "request_started", crs_conn.clock)
        if guard_number_at_least(crs_started, 0) is yes then
            set crs_conn.request_started to crs_started
        end
        set crs_timed_out to ah_record_get(crs_snapshot, "timed_out", no)
        if crs_timed_out is yes or crs_timed_out is no then
            set crs_conn.timed_out to crs_timed_out
        end
        set crs_reason to ah_record_get(crs_snapshot, "timeout_reason", "")
        if is_text(crs_reason) then
            set crs_conn.timeout_reason to crs_reason
        end
        set crs_errors to ah_record_get(crs_snapshot, "errors", [])
        if is_list(crs_errors) then
            set crs_clean_errors to []
            for each crs_error in crs_errors
                if is_text(crs_error) then
                    set crs_clean_errors to push(crs_clean_errors, crs_error)
                end
            end
            set crs_conn.errors to ah_tail_list(crs_clean_errors, 32)
        end
        give back {ok: yes, connection: crs_conn, message: ""}
    end

    to connection_state_envelope(cse_conn)
        set cse_payload_text to json.stringify(connection_snapshot(cse_conn))
        give back {version: CONNECTION_STATE_VERSION, checksum: hash.sha256(cse_payload_text), payload: cse_payload_text}
    end

    to parse_connection_state(pcs_text)
        if not is_text(pcs_text) then
            give back {ok: no, connection: new_connection({}), message: "connection state is not text"}
        end
        set pcs_value to nothing
        try
            set pcs_value to json.parse(trim(pcs_text))
        catch error
            give back {ok: no, connection: new_connection({}), message: "connection state is not valid JSON"}
        end
        if not is_record(pcs_value) then
            give back {ok: no, connection: new_connection({}), message: "connection state is not an object"}
        end
        set pcs_version to ah_record_get(pcs_value, "version", 0)
        if pcs_version is not CONNECTION_STATE_VERSION then
            give back {ok: no, connection: new_connection({}), message: "unsupported connection state version"}
        end
        set pcs_payload_text to ah_record_get(pcs_value, "payload", nothing)
        if not is_text(pcs_payload_text) then
            give back {ok: no, connection: new_connection({}), message: "connection state has no payload"}
        end
        set pcs_checksum to ah_record_get(pcs_value, "checksum", "")
        if not is_text(pcs_checksum) or pcs_checksum is "" then
            give back {ok: no, connection: new_connection({}), message: "connection state has no checksum"}
        end
        if hash.sha256(pcs_payload_text) is not pcs_checksum then
            give back {ok: no, connection: new_connection({}), message: "connection state checksum does not match"}
        end
        set pcs_payload to nothing
        try
            set pcs_payload to json.parse(pcs_payload_text)
        catch error
            give back {ok: no, connection: new_connection({}), message: "connection state payload is not valid JSON"}
        end
        give back connection_restore(pcs_payload, {})
    end

    to load_connection_state(lcs_path)
        if not guard_nonblank_text(lcs_path) then
            give back {ok: no, connection: new_connection({}), recovered: no, message: "no connection state path given"}
        end
        if files.exists(lcs_path) is yes then
            set lcs_read to ah_read_text_ct(lcs_path)
            if lcs_read.ok is yes then
                set lcs_primary to parse_connection_state(lcs_read.text)
                if lcs_primary.ok is yes then
                    give back {ok: yes, connection: lcs_primary.connection, recovered: no, message: ""}
                end
            end
        end
        set lcs_backup_path to lcs_path + ".bak"
        if files.exists(lcs_backup_path) is no then
            give back {ok: no, connection: new_connection({}), recovered: no, message: "connection state not found: " + lcs_path}
        end
        set lcs_backup_read to ah_read_text_ct(lcs_backup_path)
        if lcs_backup_read.ok is no then
            give back {ok: no, connection: new_connection({}), recovered: no, message: lcs_backup_read.message}
        end
        set lcs_backup to parse_connection_state(lcs_backup_read.text)
        if lcs_backup.ok is no then
            give back {ok: no, connection: new_connection({}), recovered: no, message: "backup is not valid: " + lcs_backup.message}
        end
        set lcs_write to ah_atomic_write(lcs_path, lcs_backup_read.text)
        if lcs_write.ok is no then
            give back {ok: no, connection: lcs_backup.connection, recovered: yes, message: lcs_write.message}
        end
        give back {ok: yes, connection: lcs_backup.connection, recovered: yes, message: ""}
    end

    to save_connection_state(scs_path, scs_conn)
        if not guard_nonblank_text(scs_path) then
            give back {ok: no, message: "no connection state path given"}
        end
        if not is_record(scs_conn) then
            give back {ok: no, message: "connection is not a record"}
        end
        set scs_text to json.stringify(connection_state_envelope(scs_conn)) + "\n"
        if byte_length(scs_text) > MAX_CONNECTION_STATE_BYTES then
            give back {ok: no, message: "connection state is too large to write"}
        end
        if files.exists(scs_path) is yes then
            set scs_existing to load_connection_state(scs_path)
            if scs_existing.ok is yes and scs_existing.recovered is no then
                set scs_read to ah_read_text_ct(scs_path)
                if scs_read.ok is yes then
                    ah_atomic_write(scs_path + ".bak", scs_read.text)
                end
            end
        end
        give back ah_atomic_write(scs_path, scs_text)
    end

    to verify_connection_state(vcs_path)
        if not guard_nonblank_text(vcs_path) then
            give back {ok: no, valid: no, message: "no connection state path given"}
        end
        if files.exists(vcs_path) is no then
            give back {ok: no, valid: no, message: "connection state not found: " + vcs_path}
        end
        set vcs_read to ah_read_text_ct(vcs_path)
        if vcs_read.ok is no then
            give back {ok: no, valid: no, message: vcs_read.message}
        end
        set vcs_parsed to parse_connection_state(vcs_read.text)
        if vcs_parsed.ok is no then
            give back {ok: no, valid: no, message: vcs_parsed.message}
        end
        give back {ok: yes, valid: yes, message: ""}
    end

    // ---- production hardening: circuit breaker ------------------------------

    to new_breaker(nb_options)
        set nb_breaker to {
            threshold: DEFAULT_BREAKER_THRESHOLD,
            reset_seconds: DEFAULT_BREAKER_RESET,
            failures: 0,
            state: "closed",
            opened_at: 0,
            clock: 0,
            probes: 0,
            last_error: ""
        }
        if is_record(nb_options) then
            set nb_threshold to ah_record_get(nb_options, "threshold", nb_breaker.threshold)
            if guard_number_above(nb_threshold, 0) is yes then
                set nb_breaker.threshold to floor(nb_threshold)
            end
            set nb_reset to ah_record_get(nb_options, "reset_seconds", nb_breaker.reset_seconds)
            if guard_number_at_least(nb_reset, 0) is yes then
                set nb_breaker.reset_seconds to floor(nb_reset)
            end
            set nb_clock to ah_record_get(nb_options, "clock", 0)
            if guard_number_at_least(nb_clock, 0) is yes then
                set nb_breaker.clock to nb_clock
                set nb_breaker.opened_at to nb_clock
            end
        end
        give back nb_breaker
    end

    to breaker_normalize(bn_value)
        set bn_breaker to new_breaker({})
        if not is_record(bn_value) then
            give back bn_breaker
        end
        set bn_threshold to ah_record_get(bn_value, "threshold", bn_breaker.threshold)
        if guard_number_above(bn_threshold, 0) is yes then
            set bn_breaker.threshold to floor(bn_threshold)
        end
        set bn_reset to ah_record_get(bn_value, "reset_seconds", bn_breaker.reset_seconds)
        if guard_number_at_least(bn_reset, 0) is yes then
            set bn_breaker.reset_seconds to floor(bn_reset)
        end
        set bn_failures to ah_record_get(bn_value, "failures", bn_breaker.failures)
        if guard_number_at_least(bn_failures, 0) is yes then
            set bn_breaker.failures to floor(bn_failures)
        end
        set bn_state to ah_record_get(bn_value, "state", bn_breaker.state)
        if is_text(bn_state) then
            if bn_state is "closed" or bn_state is "open" or bn_state is "half-open" then
                set bn_breaker.state to bn_state
            end
        end
        set bn_opened to ah_record_get(bn_value, "opened_at", bn_breaker.opened_at)
        if guard_number_at_least(bn_opened, 0) is yes then
            set bn_breaker.opened_at to bn_opened
        end
        set bn_clock to ah_record_get(bn_value, "clock", bn_breaker.clock)
        if guard_number_at_least(bn_clock, 0) is yes then
            set bn_breaker.clock to bn_clock
        end
        set bn_probes to ah_record_get(bn_value, "probes", bn_breaker.probes)
        if guard_number_at_least(bn_probes, 0) is yes then
            set bn_breaker.probes to floor(bn_probes)
        end
        set bn_error to ah_record_get(bn_value, "last_error", bn_breaker.last_error)
        if is_text(bn_error) then
            set bn_breaker.last_error to bn_error
        end
        give back bn_breaker
    end

    to breaker_allow(ba_breaker, ba_clock)
        set ba_updated to breaker_normalize(ba_breaker)
        set ba_now to ba_clock
        if not guard_number_at_least(ba_now, 0) then
            set ba_now to ba_updated.clock
        end
        set ba_updated.clock to ba_now
        if ba_updated.state is "closed" then
            give back {breaker: ba_updated, allowed: yes}
        end
        if ba_updated.state is "half-open" then
            give back {breaker: ba_updated, allowed: yes}
        end
        set ba_elapsed to ba_now - ba_updated.opened_at
        if ba_elapsed < 0 then
            set ba_elapsed to 0
        end
        if ba_updated.reset_seconds <= 0 or ba_elapsed >= ba_updated.reset_seconds then
            set ba_updated.state to "half-open"
            set ba_updated.probes to ba_updated.probes + 1
            give back {breaker: ba_updated, allowed: yes}
        end
        give back {breaker: ba_updated, allowed: no}
    end

    to breaker_record(brb_breaker, brb_success, brb_clock)
        set brb_updated to breaker_normalize(brb_breaker)
        set brb_now to brb_clock
        if not guard_number_at_least(brb_now, 0) then
            set brb_now to brb_updated.clock
        end
        set brb_updated.clock to brb_now
        if brb_success is yes then
            set brb_updated.failures to 0
            set brb_updated.state to "closed"
            set brb_updated.opened_at to 0
            give back brb_updated
        end
        set brb_updated.failures to brb_updated.failures + 1
        if brb_updated.state is "half-open" or brb_updated.failures >= brb_updated.threshold then
            set brb_updated.state to "open"
            set brb_updated.opened_at to brb_now
        end
        give back brb_updated
    end

    to breaker_snapshot(bss_breaker)
        set bss_ready to breaker_normalize(bss_breaker)
        give back {
            threshold: bss_ready.threshold,
            reset_seconds: bss_ready.reset_seconds,
            failures: bss_ready.failures,
            state: bss_ready.state,
            opened_at: bss_ready.opened_at,
            clock: bss_ready.clock,
            probes: bss_ready.probes
        }
    end

    // ---- production hardening: cooperative request scheduler ----------------

    to idempotent_method(imt_method)
        set imt_value to uppercase(to_text(imt_method))
        if imt_value is "GET" or imt_value is "HEAD" or imt_value is "PUT" or imt_value is "DELETE" or imt_value is "OPTIONS" or imt_value is "TRACE" then
            give back yes
        end
        give back no
    end

    to new_scheduler(nsc_options)
        set nsc_scheduler to {
            queue: [],
            completed: [],
            next_id: 1,
            max_concurrency: DEFAULT_SCHEDULER_CONCURRENCY,
            max_queue: DEFAULT_SCHEDULER_QUEUE,
            max_attempts: DEFAULT_SCHEDULER_ATTEMPTS,
            total_submitted: 0,
            total_completed: 0,
            rejected: 0,
            retried: 0,
            clock: 0,
            errors: []
        }
        if is_record(nsc_options) then
            set nsc_concurrency to ah_record_get(nsc_options, "max_concurrency", nsc_scheduler.max_concurrency)
            if guard_number_above(nsc_concurrency, 0) is yes then
                set nsc_scheduler.max_concurrency to floor(nsc_concurrency)
                if nsc_scheduler.max_concurrency > 64 then
                    set nsc_scheduler.max_concurrency to 64
                end
            end
            set nsc_queue to ah_record_get(nsc_options, "max_queue", nsc_scheduler.max_queue)
            if guard_number_above(nsc_queue, 0) is yes then
                set nsc_scheduler.max_queue to floor(nsc_queue)
            end
            set nsc_attempts to ah_record_get(nsc_options, "max_attempts", nsc_scheduler.max_attempts)
            if guard_number_above(nsc_attempts, 0) is yes then
                set nsc_scheduler.max_attempts to floor(nsc_attempts)
                if nsc_scheduler.max_attempts > 10 then
                    set nsc_scheduler.max_attempts to 10
                end
            end
            set nsc_clock to ah_record_get(nsc_options, "clock", 0)
            if guard_number_at_least(nsc_clock, 0) is yes then
                set nsc_scheduler.clock to nsc_clock
            end
        end
        give back nsc_scheduler
    end

    to scheduler_normalize(sn_value)
        set sn_scheduler to new_scheduler({})
        if not is_record(sn_value) then
            give back sn_scheduler
        end
        set sn_queue to ah_record_get(sn_value, "queue", sn_scheduler.queue)
        if is_list(sn_queue) then
            set sn_scheduler.queue to sn_queue
        end
        set sn_completed to ah_record_get(sn_value, "completed", sn_scheduler.completed)
        if is_list(sn_completed) then
            set sn_scheduler.completed to sn_completed
        end
        set sn_next to ah_record_get(sn_value, "next_id", sn_scheduler.next_id)
        if guard_number_at_least(sn_next, 1) is yes then
            set sn_scheduler.next_id to floor(sn_next)
        end
        set sn_concurrency to ah_record_get(sn_value, "max_concurrency", sn_scheduler.max_concurrency)
        if guard_number_above(sn_concurrency, 0) is yes then
            set sn_scheduler.max_concurrency to floor(sn_concurrency)
            if sn_scheduler.max_concurrency > 64 then
                set sn_scheduler.max_concurrency to 64
            end
        end
        set sn_queue_max to ah_record_get(sn_value, "max_queue", sn_scheduler.max_queue)
        if guard_number_above(sn_queue_max, 0) is yes then
            set sn_scheduler.max_queue to floor(sn_queue_max)
        end
        set sn_attempts to ah_record_get(sn_value, "max_attempts", sn_scheduler.max_attempts)
        if guard_number_above(sn_attempts, 0) is yes then
            set sn_scheduler.max_attempts to floor(sn_attempts)
            if sn_scheduler.max_attempts > 10 then
                set sn_scheduler.max_attempts to 10
            end
        end
        set sn_submitted to ah_record_get(sn_value, "total_submitted", sn_scheduler.total_submitted)
        if guard_number_at_least(sn_submitted, 0) is yes then
            set sn_scheduler.total_submitted to floor(sn_submitted)
        end
        set sn_total_completed to ah_record_get(sn_value, "total_completed", sn_scheduler.total_completed)
        if guard_number_at_least(sn_total_completed, 0) is yes then
            set sn_scheduler.total_completed to floor(sn_total_completed)
        end
        set sn_rejected to ah_record_get(sn_value, "rejected", sn_scheduler.rejected)
        if guard_number_at_least(sn_rejected, 0) is yes then
            set sn_scheduler.rejected to floor(sn_rejected)
        end
        set sn_retried to ah_record_get(sn_value, "retried", sn_scheduler.retried)
        if guard_number_at_least(sn_retried, 0) is yes then
            set sn_scheduler.retried to floor(sn_retried)
        end
        set sn_clock to ah_record_get(sn_value, "clock", sn_scheduler.clock)
        if guard_number_at_least(sn_clock, 0) is yes then
            set sn_scheduler.clock to sn_clock
        end
        set sn_errors to ah_record_get(sn_value, "errors", sn_scheduler.errors)
        if is_list(sn_errors) then
            set sn_scheduler.errors to sn_errors
        end
        give back sn_scheduler
    end

    to scheduler_submit(ssb_scheduler, ssb_raw, ssb_options)
        set ssb_updated to scheduler_normalize(ssb_scheduler)
        set ssb_ids to []
        set ssb_accepted to 0
        set ssb_rejected to 0
        if not is_text(ssb_raw) then
            give back {ok: no, scheduler: ssb_updated, ids: [], accepted: 0, rejected: 0, message: "request stream is not text"}
        end
        set ssb_offset to 0
        set ssb_message to ""
        while ssb_offset < length(ssb_raw)
            set ssb_rest to slice_safe(ssb_raw, ssb_offset, length(ssb_raw) - ssb_offset)
            if trim(ssb_rest) is "" then
                set ssb_offset to length(ssb_raw)
            else
                set ssb_parsed to parse_request(ssb_rest)
                if ssb_parsed.ok is no then
                    set ssb_message to ssb_parsed.message
                    set ssb_updated.errors to ah_tail_list(push(ssb_updated.errors, ssb_parsed.message), 32)
                    set ssb_offset to length(ssb_raw)
                else
                    if length(ssb_updated.queue) >= ssb_updated.max_queue then
                        set ssb_rejected to ssb_rejected + 1
                        set ssb_updated.rejected to ssb_updated.rejected + 1
                        set ssb_updated.errors to ah_tail_list(push(ssb_updated.errors, "scheduler queue is full"), 32)
                    else
                        set ssb_job to {
                            id: ssb_updated.next_id,
                            raw: slice_safe(ssb_rest, 0, ssb_parsed.consumed),
                            method: ssb_parsed.request.method,
                            path: ssb_parsed.request.path,
                            status: "queued",
                            attempts: 0,
                            created: ssb_updated.clock,
                            started: 0,
                            finished: 0,
                            response: nothing,
                            output: "",
                            error: ""
                        }
                        set ssb_updated.next_id to ssb_updated.next_id + 1
                        set ssb_updated.queue to push(ssb_updated.queue, ssb_job)
                        set ssb_updated.total_submitted to ssb_updated.total_submitted + 1
                        set ssb_ids to push(ssb_ids, ssb_job.id)
                        set ssb_accepted to ssb_accepted + 1
                    end
                    set ssb_offset to ssb_offset + ssb_parsed.consumed
                end
            end
        end
        set ssb_ok to ssb_accepted > 0
        give back {ok: ssb_ok, scheduler: ssb_updated, ids: ssb_ids, accepted: ssb_accepted, rejected: ssb_rejected, message: ssb_message}
    end

    to scheduler_retryable(scr_response)
        if not is_record(scr_response) then
            give back no
        end
        set scr_status to ah_record_get(scr_response, "status", 0)
        if not is_number(scr_status) then
            give back no
        end
        if scr_status is 500 or scr_status is 502 or scr_status is 503 or scr_status is 504 then
            give back yes
        end
        give back no
    end

    to scheduler_tick(stc_scheduler, stc_router, stc_root)
        set stc_updated to scheduler_normalize(stc_scheduler)
        set stc_updated.clock to stc_updated.clock + 1
        set stc_slots to stc_updated.max_concurrency
        set stc_done to []
        set stc_retry to []
        set stc_output to ""
        set stc_retried to 0
        set stc_errors to []
        set stc_ticks to 0
        while stc_ticks < stc_slots and length(stc_updated.queue) > 0
            set stc_job to stc_updated.queue[0]
            set stc_updated.queue to skip(stc_updated.queue, 1)
            set stc_job.attempts to stc_job.attempts + 1
            if stc_job.attempts is 1 then
                set stc_job.started to stc_updated.clock
            end
            set stc_result to process_request(stc_job.raw, stc_router, stc_root)
            if stc_result.need_more is yes then
                set stc_job.status to "failed"
                set stc_job.error to stc_result.message
                set stc_job.finished to stc_updated.clock
                set stc_done to push(stc_done, stc_job)
                set stc_errors to push(stc_errors, stc_result.message)
            else if scheduler_retryable(stc_result.response) is yes and idempotent_method(stc_job.method) is yes and stc_job.attempts < stc_updated.max_attempts then
                set stc_job.status to "retry"
                set stc_job.error to "transient status " + to_text(stc_result.response.status)
                set stc_retry to push(stc_retry, stc_job)
                set stc_retried to stc_retried + 1
                set stc_updated.retried to stc_updated.retried + 1
            else
                set stc_job.status to "done"
                set stc_job.response to stc_result.response
                set stc_job.output to stc_result.output
                set stc_job.finished to stc_updated.clock
                if stc_result.ok is no then
                    set stc_job.error to stc_result.message
                    set stc_errors to push(stc_errors, stc_result.message)
                end
                set stc_output to stc_output + stc_result.output
                set stc_done to push(stc_done, stc_job)
                set stc_updated.completed to ah_tail_list(push(stc_updated.completed, stc_job), 512)
                set stc_updated.total_completed to stc_updated.total_completed + 1
            end
            set stc_ticks to stc_ticks + 1
        end
        set stc_updated.queue to ah_list_concat(stc_updated.queue, stc_retry)
        give back {scheduler: stc_updated, output: stc_output, completed: stc_done, errors: stc_errors, retried: stc_retried}
    end

    to scheduler_drain(sdr_scheduler, sdr_router, sdr_root)
        set sdr_updated to scheduler_normalize(sdr_scheduler)
        set sdr_output to ""
        set sdr_completed to []
        set sdr_errors to []
        set sdr_rounds to 0
        set sdr_limit to sdr_updated.max_queue * sdr_updated.max_attempts + 16
        while length(sdr_updated.queue) > 0 and sdr_rounds < sdr_limit
            set sdr_tick to scheduler_tick(sdr_updated, sdr_router, sdr_root)
            set sdr_updated to sdr_tick.scheduler
            set sdr_output to sdr_output + sdr_tick.output
            set sdr_completed to ah_list_concat(sdr_completed, sdr_tick.completed)
            set sdr_errors to ah_list_concat(sdr_errors, sdr_tick.errors)
            set sdr_rounds to sdr_rounds + 1
        end
        if length(sdr_updated.queue) > 0 then
            set sdr_errors to push(sdr_errors, "scheduler drain limit reached")
        end
        give back {scheduler: sdr_updated, output: sdr_output, completed: sdr_completed, errors: sdr_errors}
    end

    to scheduler_stats(sss_scheduler)
        set sss_ready to scheduler_normalize(sss_scheduler)
        give back {
            queued: length(sss_ready.queue),
            completed: sss_ready.total_completed,
            submitted: sss_ready.total_submitted,
            rejected: sss_ready.rejected,
            retried: sss_ready.retried,
            concurrency: sss_ready.max_concurrency,
            clock: sss_ready.clock
        }
    end

    to serve_scheduler(ssc_raw, ssc_router, ssc_root, ssc_options)
        set ssc_scheduler to new_scheduler(ssc_options)
        set ssc_submit to scheduler_submit(ssc_scheduler, ssc_raw, ssc_options)
        set ssc_drain to scheduler_drain(ssc_submit.scheduler, ssc_router, ssc_root)
        give back {
            output: ssc_drain.output,
            count: length(ssc_drain.completed),
            errors: ssc_drain.errors,
            submitted: ssc_submit.accepted,
            rejected: ssc_submit.rejected,
            scheduler: ssc_drain.scheduler,
            stats: scheduler_stats(ssc_drain.scheduler)
        }
    end

    // ---- production hardening: recovering request processing ----------------

    to process_request_recovering(prw_raw, prw_router, prw_root, prw_options)
        set prw_attempts to DEFAULT_RECOVERY_ATTEMPTS
        if is_record(prw_options) then
            set prw_configured to ah_record_get(prw_options, "max_attempts", prw_attempts)
            if guard_number_at_least(prw_configured, 1) is yes then
                set prw_attempts to floor(prw_configured)
                if prw_attempts > 10 then
                    set prw_attempts to 10
                end
            end
        end
        set prw_attempt to 0
        set prw_result to nothing
        while prw_attempt < prw_attempts
            set prw_attempt to prw_attempt + 1
            set prw_result to process_request(prw_raw, prw_router, prw_root)
            if prw_result.need_more is yes then
                break
            end
            set prw_retryable to no
            if is_record(prw_result.response) then
                if is_number(prw_result.response.status) then
                    if prw_result.response.status is 500 or prw_result.response.status is 502 or prw_result.response.status is 503 or prw_result.response.status is 504 then
                        set prw_retryable to yes
                    end
                end
            end
            set prw_method to "GET"
            if is_record(prw_result.request) then
                if is_text(prw_result.request.method) then
                    set prw_method to prw_result.request.method
                end
            end
            if prw_retryable is no or idempotent_method(prw_method) is no or prw_attempt >= prw_attempts then
                break
            end
        end
        if is_record(prw_result) then
            set prw_result.attempts to prw_attempt
            if prw_attempt > 1 and is_record(prw_result.response) then
                set prw_response to prw_result.response
                set prw_response.headers to header_set(prw_response.headers, "X-Recovery-Attempts", to_text(prw_attempt))
                set prw_result.response to prw_response
                set prw_serialize_method to "GET"
                if is_record(prw_result.request) then
                    if is_text(prw_result.request.method) then
                        set prw_serialize_method to prw_result.request.method
                    end
                end
                set prw_result.output to serialize_response(prw_response, prw_serialize_method)
            end
        end
        give back prw_result
    end

    to serve_text_recovering(str_raw, str_router, str_root, str_options)
        if not is_text(str_raw) then
            give back {output: "", count: 0, errors: ["request stream is not text"], attempts: 0}
        end
        set str_output to ""
        set str_count to 0
        set str_offset to 0
        set str_errors to []
        set str_attempts to 0
        while str_offset < length(str_raw)
            set str_rest to slice_safe(str_raw, str_offset, length(str_raw) - str_offset)
            if trim(str_rest) is "" then
                set str_offset to length(str_raw)
            else
                set str_result to process_request_recovering(str_rest, str_router, str_root, str_options)
                set str_attempts to str_attempts + str_result.attempts
                if str_result.need_more is yes then
                    set str_errors to push(str_errors, str_result.message)
                    set str_offset to length(str_raw)
                else
                    set str_output to str_output + str_result.output
                    set str_count to str_count + 1
                    if str_result.ok is no then
                        set str_errors to push(str_errors, str_result.message)
                    end
                    if str_result.consumed <= 0 then
                        set str_offset to length(str_raw)
                    else
                        set str_offset to str_offset + str_result.consumed
                    end
                end
            end
        end
        give back {output: str_output, count: str_count, errors: str_errors, attempts: str_attempts}
    end

    to serve_text_collect(stc2_raw, stc2_router, stc2_root, stc2_options)
        if not is_text(stc2_raw) then
            give back {output: "", count: 0, errors: ["request stream is not text"], attempts: 0, results: []}
        end
        set stc2_output to ""
        set stc2_count to 0
        set stc2_offset to 0
        set stc2_errors to []
        set stc2_attempts to 0
        set stc2_results to []
        while stc2_offset < length(stc2_raw)
            set stc2_rest to slice_safe(stc2_raw, stc2_offset, length(stc2_raw) - stc2_offset)
            if trim(stc2_rest) is "" then
                set stc2_offset to length(stc2_raw)
            else
                set stc2_result to process_request_recovering(stc2_rest, stc2_router, stc2_root, stc2_options)
                set stc2_attempts to stc2_attempts + stc2_result.attempts
                if stc2_result.need_more is yes then
                    set stc2_errors to push(stc2_errors, stc2_result.message)
                    set stc2_offset to length(stc2_raw)
                else
                    set stc2_output to stc2_output + stc2_result.output
                    set stc2_count to stc2_count + 1
                    set stc2_results to push(stc2_results, stc2_result)
                    if stc2_result.ok is no then
                        set stc2_errors to push(stc2_errors, stc2_result.message)
                    end
                    if stc2_result.consumed <= 0 then
                        set stc2_offset to length(stc2_raw)
                    else
                        set stc2_offset to stc2_offset + stc2_result.consumed
                    end
                end
            end
        end
        give back {output: stc2_output, count: stc2_count, errors: stc2_errors, attempts: stc2_attempts, results: stc2_results}
    end

    // ---- production hardening: durable stdin serving ------------------------

    to serve_stdio_hardened(ssh_router, ssh_root, ssh_options)
        set ssh_log_options to {path: "", format: "json", limit_bytes: DEFAULT_ACCESS_LOG_LIMIT, backups: DEFAULT_ACCESS_LOG_BACKUPS, max_line: DEFAULT_ACCESS_LOG_MAX_LINE}
        if is_record(ssh_options) then
            set ssh_log_options.path to ah_record_get(ssh_options, "access_log", "")
            set ssh_log_options.format to ah_record_get(ssh_options, "log_format", "json")
            set ssh_log_options.limit_bytes to ah_record_get(ssh_options, "log_limit", DEFAULT_ACCESS_LOG_LIMIT)
            set ssh_log_options.backups to ah_record_get(ssh_options, "log_backups", DEFAULT_ACCESS_LOG_BACKUPS)
            set ssh_log_options.max_line to ah_record_get(ssh_options, "log_max_line", DEFAULT_ACCESS_LOG_MAX_LINE)
        end
        set ssh_log to new_access_log(ssh_log_options)
        set ssh_log_path to ssh_log_options.path
        if guard_nonblank_text(ssh_log_path) is yes then
            set ssh_loaded_log to access_log_load(ssh_log_path, ssh_log_options)
            set ssh_log to ssh_loaded_log.log
        end
        set ssh_buffer to ""
        set ssh_requests to 0
        set ssh_clock to 0
        set ssh_max_requests to DEFAULT_MAX_REQUESTS
        set ssh_state_path to ""
        if is_record(ssh_options) then
            set ssh_max_requests to ah_record_get(ssh_options, "max_requests", DEFAULT_MAX_REQUESTS)
            set ssh_state_path to ah_record_get(ssh_options, "state", "")
        end
        if not guard_number_at_least(ssh_max_requests, 0) then
            set ssh_max_requests to DEFAULT_MAX_REQUESTS
        end
        if guard_nonblank_text(ssh_state_path) is yes then
            if files.exists(ssh_state_path) is yes then
                set ssh_state_loaded to load_connection_state(ssh_state_path)
                if ssh_state_loaded.ok is yes then
                    set ssh_buffer to ssh_state_loaded.connection.buffer
                    set ssh_requests to ssh_state_loaded.connection.requests
                    set ssh_clock to ssh_state_loaded.connection.clock
                end
            end
        end
        set ssh_running to yes
        set ssh_empty_count to 0
        while ssh_running is yes
            set ssh_line to ""
            set ssh_eof to no
            try
                set ssh_line to input()
            catch error
                set ssh_eof to yes
            end
            if ssh_eof is yes then
                set ssh_running to no
            else
                set ssh_buffer to ssh_buffer + ssh_line + "\n"
                set ssh_output to ""
                set ssh_keep to yes
                while ssh_keep is yes and trim(ssh_buffer) is not ""
                    if ssh_max_requests > 0 and ssh_requests >= ssh_max_requests then
                        set ssh_keep to no
                        set ssh_running to no
                    else
                        set ssh_result to process_request_recovering(ssh_buffer, ssh_router, ssh_root, ssh_options)
                        if ssh_result.need_more is yes then
                            set ssh_keep to no
                        else if ssh_result.consumed <= 0 then
                            set ssh_buffer to ""
                            set ssh_keep to no
                        else
                            set ssh_output to ssh_output + ssh_result.output
                            set ssh_requests to ssh_requests + 1
                            set ssh_clock to ssh_clock + 1
                            set ssh_entry to access_log_record(ssh_result.request, ssh_result.response, {clock: ssh_clock, request_id: to_text(ssh_requests)})
                            set ssh_appended to access_log_append(ssh_log, ssh_entry)
                            set ssh_log to ssh_appended.log
                            set ssh_buffer to slice_safe(ssh_buffer, ssh_result.consumed, length(ssh_buffer) - ssh_result.consumed)
                        end
                    end
                end
                if ssh_output is not "" then
                    console.log(ssh_output)
                end
                if ssh_line is "" and ssh_output is "" and trim(ssh_buffer) is "" then
                    set ssh_running to no
                else if ssh_line is "" and ssh_output is "" and trim(ssh_buffer) is not "" then
                    set ssh_empty_count to ssh_empty_count + 1
                    if ssh_empty_count >= 2 then
                        set ssh_running to no
                    end
                else
                    set ssh_empty_count to 0
                end
            end
        end
        if trim(ssh_buffer) is not "" then
            set ssh_final to process_request_recovering(ssh_buffer, ssh_router, ssh_root, ssh_options)
            if ssh_final.need_more is no then
                if ssh_final.output is not "" then
                    console.log(ssh_final.output)
                end
                if guard_nonblank_text(ssh_state_path) is yes then
                    set ssh_final_conn to new_connection({max_requests: ssh_max_requests, clock: ssh_clock})
                    set ssh_final_conn.buffer to ""
                    set ssh_final_conn.requests to ssh_requests + 1
                    save_connection_state(ssh_state_path, ssh_final_conn)
                end
            else if guard_nonblank_text(ssh_state_path) is yes then
                set ssh_tail_conn to new_connection({max_requests: ssh_max_requests, clock: ssh_clock})
                set ssh_tail_conn.buffer to ssh_buffer
                set ssh_tail_conn.requests to ssh_requests
                save_connection_state(ssh_state_path, ssh_tail_conn)
            end
        else if guard_nonblank_text(ssh_state_path) is yes then
            set ssh_done_conn to new_connection({max_requests: ssh_max_requests, clock: ssh_clock})
            set ssh_done_conn.requests to ssh_requests
            save_connection_state(ssh_state_path, ssh_done_conn)
        end
        give back nothing
    end

    // ---- production hardening: configuration introspection ------------------

    to config_snapshot(cfg_marker)
        give back {
            name: SERVER_NAME,
            version: SERVER_VERSION,
            access_log: {
                format: "json",
                limit_bytes: DEFAULT_ACCESS_LOG_LIMIT,
                backups: DEFAULT_ACCESS_LOG_BACKUPS,
                max_line: DEFAULT_ACCESS_LOG_MAX_LINE,
                max_memory: DEFAULT_ACCESS_LOG_MEMORY
            },
            connection: {
                max_requests: DEFAULT_MAX_REQUESTS,
                idle_timeout: DEFAULT_IDLE_TIMEOUT,
                request_timeout: DEFAULT_REQUEST_TIMEOUT,
                max_header_bytes: DEFAULT_MAX_HEADER_BYTES,
                max_body_bytes: DEFAULT_MAX_BODY_BYTES
            },
            scheduler: {
                max_concurrency: DEFAULT_SCHEDULER_CONCURRENCY,
                max_queue: DEFAULT_SCHEDULER_QUEUE,
                max_attempts: DEFAULT_SCHEDULER_ATTEMPTS
            },
            breaker: {
                threshold: DEFAULT_BREAKER_THRESHOLD,
                reset_seconds: DEFAULT_BREAKER_RESET
            },
            recovery: {
                max_attempts: DEFAULT_RECOVERY_ATTEMPTS
            }
        }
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
        set us_lines to ["app-httpd - HTTP/1.1 micro web router, static asset server and JSON handler", "", "Usage:", "  rb run src/app-httpd.rb --request FILE [--root DIR] [--pipeline]", "  rb run src/app-httpd.rb --serve [--root DIR] [--keep-alive]", "  rb run src/app-httpd.rb --serve [--root DIR] [--keep-alive] [--max-requests N]", "  rb run src/app-httpd.rb --serve [--access-log FILE] [--log-format F] [--state FILE]", "  rb run src/app-httpd.rb --log-verify FILE [--log-format F]", "  rb run src/app-httpd.rb --log-repair FILE [--log-format F]", "  rb run src/app-httpd.rb --print-config", "  rb run src/app-httpd.rb --help", "", "Options:", "  --request FILE      parse a raw HTTP request file and print the response", "  --pipeline          process every complete request in --request input", "  --root DIR          serve unmatched GET/HEAD requests from DIR", "  --serve             read HTTP requests from standard input and write responses", "  --keep-alive        use the persistent-connection pipeline for --serve", "  --max-requests N    close after N requests (0 disables the limit)", "  --access-log FILE   append durable JSON, common, or combined access entries", "  --log-format FORM   access log format: json (default), common, or combined", "  --log-limit N       rotate the access log after N bytes (0 disables)", "  --log-backups N     rotated access-log copies to keep (default 2)", "  --log-max-line N    maximum bytes per persisted access-log line", "  --state FILE        load and save persistent connection state across runs", "  --recovery N        retry idempotent 5xx responses up to N attempts", "  --max-connections N accept a bounded cooperative concurrency limit", "  --idle-timeout SEC  rejected by --serve; only connection_advance uses a clock", "  --log-verify FILE   validate an access log without rewriting it", "  --log-repair FILE   atomically rewrite an access log with only valid lines", "  --print-config      print effective defaults as JSON", "  --version           print the server name and version", "  --help              show this help", "", "The demo router exposes /, /health, /hello/:name and POST /echo.", "Redblue has no TCP listener, thread, fsync, or process-exit API; --serve reads", "a request stream from stdin and cooperative concurrency is bounded and", "deterministic. See docs/ledger/app-httpd.md for the tracked core limitations."]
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
        if rc_first is "--version" or rc_first is "version" or rc_first is "-v" then
            give back {ok: yes, output: SERVER_NAME + " " + SERVER_VERSION, message: ""}
        end
        if rc_first is "--print-config" or rc_first is "print-config" then
            give back {ok: yes, output: json.stringify(config_snapshot(0)), message: ""}
        end
        if rc_first is "--log-verify" or rc_first is "--log-repair" then
            if length(rc_arguments) < 2 then
                give back {ok: no, output: "", message: rc_first + " needs a file path."}
            end
            set rcl_path to rc_arguments[1]
            set rcl_options to {format: "json", max_line: DEFAULT_ACCESS_LOG_MAX_LINE, limit_bytes: DEFAULT_ACCESS_LOG_LIMIT, backups: DEFAULT_ACCESS_LOG_BACKUPS}
            set rcl_i to 2
            while rcl_i < length(rc_arguments)
                if rc_arguments[rcl_i] is "--log-format" then
                    if rcl_i + 1 >= length(rc_arguments) then
                        give back {ok: no, output: "", message: "--log-format needs a value."}
                    end
                    if access_log_format_ok(rc_arguments[rcl_i + 1]) is no then
                        give back {ok: no, output: "", message: "unknown log format: " + rc_arguments[rcl_i + 1]}
                    end
                    set rcl_options.format to lowercase(trim(rc_arguments[rcl_i + 1]))
                    set rcl_i to rcl_i + 2
                else if rc_arguments[rcl_i] is "--log-max-line" then
                    if rcl_i + 1 >= length(rc_arguments) then
                        give back {ok: no, output: "", message: "--log-max-line needs a number."}
                    end
                    set rcl_max to parse_int(rc_arguments[rcl_i + 1])
                    if rcl_max is nothing then
                        give back {ok: no, output: "", message: "--log-max-line needs a positive number."}
                    end
                    if rcl_max <= 0 then
                        give back {ok: no, output: "", message: "--log-max-line needs a positive number."}
                    end
                    set rcl_options.max_line to floor(rcl_max)
                    set rcl_i to rcl_i + 2
                else
                    give back {ok: no, output: "", message: "unknown option: " + rc_arguments[rcl_i]}
                end
            end
            if rc_first is "--log-verify" then
                set rcl_result to access_log_verify(rcl_path, rcl_options)
                set rcl_report to {valid: rcl_result.valid, invalid: rcl_result.invalid, total: rcl_result.total, bytes: rcl_result.bytes, ok: rcl_result.ok, message: rcl_result.message}
                give back {ok: rcl_result.ok, output: json.stringify(rcl_report), message: rcl_result.message}
            end
            set rcl_repair to access_log_repair(rcl_path, rcl_options)
            set rcl_repair_report to {valid: rcl_repair.valid, dropped: rcl_repair.dropped, ok: rcl_repair.ok, message: rcl_repair.message}
            give back {ok: rcl_repair.ok, output: json.stringify(rcl_repair_report), message: rcl_repair.message}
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
            set rc_pipeline to no
            set rc_access_log to ""
            set rc_log_format to "json"
            set rc_log_limit to DEFAULT_ACCESS_LOG_LIMIT
            set rc_log_backups to DEFAULT_ACCESS_LOG_BACKUPS
            set rc_log_max_line to DEFAULT_ACCESS_LOG_MAX_LINE
            set rc_recovery to 1
            set rc_i to 2
            while rc_i < length(rc_arguments)
                if rc_arguments[rc_i] is "--root" then
                    if rc_i + 1 >= length(rc_arguments) then
                        give back {ok: no, output: "", message: "--root needs a directory."}
                    end
                    set rc_root to rc_arguments[rc_i + 1]
                    set rc_i to rc_i + 2
                else if rc_arguments[rc_i] is "--pipeline" then
                    set rc_pipeline to yes
                    set rc_i to rc_i + 1
                else if rc_arguments[rc_i] is "--access-log" then
                    if rc_i + 1 >= length(rc_arguments) then
                        give back {ok: no, output: "", message: "--access-log needs a file path."}
                    end
                    set rc_access_log to rc_arguments[rc_i + 1]
                    set rc_i to rc_i + 2
                else if rc_arguments[rc_i] is "--log-format" then
                    if rc_i + 1 >= length(rc_arguments) then
                        give back {ok: no, output: "", message: "--log-format needs a value."}
                    end
                    if access_log_format_ok(rc_arguments[rc_i + 1]) is no then
                        give back {ok: no, output: "", message: "unknown log format: " + rc_arguments[rc_i + 1]}
                    end
                    set rc_log_format to lowercase(trim(rc_arguments[rc_i + 1]))
                    set rc_i to rc_i + 2
                else if rc_arguments[rc_i] is "--log-limit" then
                    if rc_i + 1 >= length(rc_arguments) then
                        give back {ok: no, output: "", message: "--log-limit needs a number."}
                    end
                    set rc_log_limit_value to parse_int(rc_arguments[rc_i + 1])
                    if rc_log_limit_value is nothing then
                        give back {ok: no, output: "", message: "--log-limit needs a non-negative number."}
                    end
                    if rc_log_limit_value < 0 then
                        give back {ok: no, output: "", message: "--log-limit needs a non-negative number."}
                    end
                    set rc_log_limit to floor(rc_log_limit_value)
                    set rc_i to rc_i + 2
                else if rc_arguments[rc_i] is "--log-backups" then
                    if rc_i + 1 >= length(rc_arguments) then
                        give back {ok: no, output: "", message: "--log-backups needs a number."}
                    end
                    set rc_log_backups_value to parse_int(rc_arguments[rc_i + 1])
                    if rc_log_backups_value is nothing then
                        give back {ok: no, output: "", message: "--log-backups needs a non-negative number."}
                    end
                    if rc_log_backups_value < 0 then
                        give back {ok: no, output: "", message: "--log-backups needs a non-negative number."}
                    end
                    set rc_log_backups to floor(rc_log_backups_value)
                    set rc_i to rc_i + 2
                else if rc_arguments[rc_i] is "--log-max-line" then
                    if rc_i + 1 >= length(rc_arguments) then
                        give back {ok: no, output: "", message: "--log-max-line needs a number."}
                    end
                    set rc_log_max_line_value to parse_int(rc_arguments[rc_i + 1])
                    if rc_log_max_line_value is nothing then
                        give back {ok: no, output: "", message: "--log-max-line needs a positive number."}
                    end
                    if rc_log_max_line_value <= 0 then
                        give back {ok: no, output: "", message: "--log-max-line needs a positive number."}
                    end
                    set rc_log_max_line to floor(rc_log_max_line_value)
                    set rc_i to rc_i + 2
                else if rc_arguments[rc_i] is "--recovery" then
                    if rc_i + 1 >= length(rc_arguments) then
                        give back {ok: no, output: "", message: "--recovery needs a number."}
                    end
                    set rc_recovery_value to parse_int(rc_arguments[rc_i + 1])
                    if rc_recovery_value is nothing then
                        give back {ok: no, output: "", message: "--recovery needs a positive number."}
                    end
                    if rc_recovery_value < 1 then
                        give back {ok: no, output: "", message: "--recovery needs a positive number."}
                    end
                    set rc_recovery to floor(rc_recovery_value)
                    if rc_recovery > 10 then
                        set rc_recovery to 10
                    end
                    set rc_i to rc_i + 2
                else if rc_arguments[rc_i] is "--max-connections" then
                    if rc_i + 1 >= length(rc_arguments) then
                        give back {ok: no, output: "", message: "--max-connections needs a number."}
                    end
                    set rc_max_connections_value to parse_int(rc_arguments[rc_i + 1])
                    if rc_max_connections_value is nothing then
                        give back {ok: no, output: "", message: "--max-connections needs a positive number."}
                    end
                    if rc_max_connections_value <= 0 then
                        give back {ok: no, output: "", message: "--max-connections needs a positive number."}
                    end
                    set rc_i to rc_i + 2
                else
                    give back {ok: no, output: "", message: "unknown option: " + rc_arguments[rc_i]}
                end
            end
            set rc_router to demo_router(0)
            set rc_recovery_options to {max_attempts: rc_recovery}
            set rc_results to []
            set rc_output to ""
            if rc_pipeline is yes then
                set rc_served to serve_text_collect(rc_read.text, rc_router, rc_root, rc_recovery_options)
                set rc_output to rc_served.output
                set rc_results to rc_served.results
                if rc_served.count is 0 and length(rc_served.errors) > 0 then
                    give back {ok: no, output: "", message: "incomplete request: " + rc_served.errors[0]}
                end
            else
                set rc_result to process_request_recovering(rc_read.text, rc_router, rc_root, rc_recovery_options)
                if rc_result.need_more is yes then
                    give back {ok: no, output: "", message: "incomplete request: " + rc_result.message}
                end
                set rc_output to rc_result.output
                set rc_results to [rc_result]
            end
            if guard_nonblank_text(rc_access_log) is yes then
                set rc_log_options to {path: rc_access_log, format: rc_log_format, limit_bytes: rc_log_limit, backups: rc_log_backups, max_line: rc_log_max_line}
                set rc_log_loaded to access_log_load(rc_access_log, rc_log_options)
                if rc_log_loaded.ok is no then
                    give back {ok: no, output: rc_output, message: "cannot load access log: " + rc_log_loaded.message}
                end
                set rc_log to rc_log_loaded.log
                set rc_log_index to 0
                for each rc_logged in rc_results
                    set rc_log_entry to access_log_record(rc_logged.request, rc_logged.response, {clock: rc_log_index})
                    set rc_log_appended to access_log_append(rc_log, rc_log_entry)
                    if rc_log_appended.ok is no then
                        give back {ok: no, output: rc_output, message: rc_log_appended.message}
                    end
                    set rc_log to rc_log_appended.log
                    set rc_log_index to rc_log_index + 1
                end
            end
            give back {ok: yes, output: rc_output, message: ""}
        end
        if rc_first is "--serve" or rc_first is "serve" then
            set rc_root to nothing
            set rc_keep to no
            set rc_access_log to ""
            set rc_log_format to "json"
            set rc_log_limit to DEFAULT_ACCESS_LOG_LIMIT
            set rc_log_backups to DEFAULT_ACCESS_LOG_BACKUPS
            set rc_log_max_line to DEFAULT_ACCESS_LOG_MAX_LINE
            set rc_state_path to ""
            set rc_recovery to 1
            set rc_max_connections to DEFAULT_SCHEDULER_CONCURRENCY
            set rc_max_connections_set to no
            set rc_options to {max_requests: DEFAULT_MAX_REQUESTS, idle_timeout: DEFAULT_IDLE_TIMEOUT}
            set rc_i to 1
            while rc_i < length(rc_arguments)
                if rc_arguments[rc_i] is "--root" then
                    if rc_i + 1 >= length(rc_arguments) then
                        give back {ok: no, output: "", message: "--root needs a directory."}
                    end
                    set rc_root to rc_arguments[rc_i + 1]
                    set rc_i to rc_i + 2
                else if rc_arguments[rc_i] is "--keep-alive" then
                    set rc_keep to yes
                    set rc_i to rc_i + 1
                else if rc_arguments[rc_i] is "--max-requests" then
                    if rc_i + 1 >= length(rc_arguments) then
                        give back {ok: no, output: "", message: "--max-requests needs a number."}
                    end
                    set rc_number to parse_int(rc_arguments[rc_i + 1])
                    if rc_number is nothing then
                        give back {ok: no, output: "", message: "--max-requests needs a number."}
                    end
                    if rc_number < 0 then
                        give back {ok: no, output: "", message: "--max-requests must be non-negative."}
                    end
                    set rc_options.max_requests to floor(rc_number)
                    set rc_i to rc_i + 2
                else if rc_arguments[rc_i] is "--access-log" then
                    if rc_i + 1 >= length(rc_arguments) then
                        give back {ok: no, output: "", message: "--access-log needs a file path."}
                    end
                    set rc_access_log to rc_arguments[rc_i + 1]
                    set rc_i to rc_i + 2
                else if rc_arguments[rc_i] is "--log-format" then
                    if rc_i + 1 >= length(rc_arguments) then
                        give back {ok: no, output: "", message: "--log-format needs a value."}
                    end
                    if access_log_format_ok(rc_arguments[rc_i + 1]) is no then
                        give back {ok: no, output: "", message: "unknown log format: " + rc_arguments[rc_i + 1]}
                    end
                    set rc_log_format to lowercase(trim(rc_arguments[rc_i + 1]))
                    set rc_i to rc_i + 2
                else if rc_arguments[rc_i] is "--log-limit" then
                    if rc_i + 1 >= length(rc_arguments) then
                        give back {ok: no, output: "", message: "--log-limit needs a number."}
                    end
                    set rc_log_limit_value to parse_int(rc_arguments[rc_i + 1])
                    if rc_log_limit_value is nothing then
                        give back {ok: no, output: "", message: "--log-limit needs a non-negative number."}
                    end
                    if rc_log_limit_value < 0 then
                        give back {ok: no, output: "", message: "--log-limit needs a non-negative number."}
                    end
                    set rc_log_limit to floor(rc_log_limit_value)
                    set rc_i to rc_i + 2
                else if rc_arguments[rc_i] is "--log-backups" then
                    if rc_i + 1 >= length(rc_arguments) then
                        give back {ok: no, output: "", message: "--log-backups needs a number."}
                    end
                    set rc_log_backups_value to parse_int(rc_arguments[rc_i + 1])
                    if rc_log_backups_value is nothing then
                        give back {ok: no, output: "", message: "--log-backups needs a non-negative number."}
                    end
                    if rc_log_backups_value < 0 then
                        give back {ok: no, output: "", message: "--log-backups needs a non-negative number."}
                    end
                    set rc_log_backups to floor(rc_log_backups_value)
                    set rc_i to rc_i + 2
                else if rc_arguments[rc_i] is "--log-max-line" then
                    if rc_i + 1 >= length(rc_arguments) then
                        give back {ok: no, output: "", message: "--log-max-line needs a number."}
                    end
                    set rc_log_max_line_value to parse_int(rc_arguments[rc_i + 1])
                    if rc_log_max_line_value is nothing then
                        give back {ok: no, output: "", message: "--log-max-line needs a positive number."}
                    end
                    if rc_log_max_line_value <= 0 then
                        give back {ok: no, output: "", message: "--log-max-line needs a positive number."}
                    end
                    set rc_log_max_line to floor(rc_log_max_line_value)
                    set rc_i to rc_i + 2
                else if rc_arguments[rc_i] is "--state" then
                    if rc_i + 1 >= length(rc_arguments) then
                        give back {ok: no, output: "", message: "--state needs a file path."}
                    end
                    set rc_state_path to rc_arguments[rc_i + 1]
                    set rc_i to rc_i + 2
                else if rc_arguments[rc_i] is "--recovery" then
                    if rc_i + 1 >= length(rc_arguments) then
                        give back {ok: no, output: "", message: "--recovery needs a number."}
                    end
                    set rc_recovery_value to parse_int(rc_arguments[rc_i + 1])
                    if rc_recovery_value is nothing then
                        give back {ok: no, output: "", message: "--recovery needs a positive number."}
                    end
                    if rc_recovery_value < 1 then
                        give back {ok: no, output: "", message: "--recovery needs a positive number."}
                    end
                    set rc_recovery to floor(rc_recovery_value)
                    if rc_recovery > 10 then
                        set rc_recovery to 10
                    end
                    set rc_i to rc_i + 2
                else if rc_arguments[rc_i] is "--max-connections" then
                    if rc_i + 1 >= length(rc_arguments) then
                        give back {ok: no, output: "", message: "--max-connections needs a number."}
                    end
                    set rc_max_connections_value to parse_int(rc_arguments[rc_i + 1])
                    if rc_max_connections_value is nothing then
                        give back {ok: no, output: "", message: "--max-connections needs a positive number."}
                    end
                    if rc_max_connections_value <= 0 then
                        give back {ok: no, output: "", message: "--max-connections needs a positive number."}
                    end
                    set rc_max_connections to floor(rc_max_connections_value)
                    set rc_max_connections_set to yes
                    set rc_i to rc_i + 2
                else if rc_arguments[rc_i] is "--idle-timeout" then
                    if rc_i + 1 >= length(rc_arguments) then
                        give back {ok: no, output: "", message: "--idle-timeout needs a number."}
                    end
                    set rc_timeout to parse_int(rc_arguments[rc_i + 1])
                    if rc_timeout is nothing then
                        give back {ok: no, output: "", message: "--idle-timeout needs a number."}
                    end
                    if rc_timeout < 0 then
                        give back {ok: no, output: "", message: "--idle-timeout must be non-negative."}
                    end
                    give back {ok: no, output: "", message: "--idle-timeout is not applied by --serve; use connection_advance with an explicit clock."}
                else
                    give back {ok: no, output: "", message: "unknown option: " + rc_arguments[rc_i]}
                end
            end
            set rc_hardened to no
            if guard_nonblank_text(rc_access_log) is yes then
                set rc_hardened to yes
            end
            if guard_nonblank_text(rc_state_path) is yes then
                set rc_hardened to yes
            end
            if rc_recovery > 1 then
                set rc_hardened to yes
            end
            if rc_max_connections_set is yes then
                set rc_hardened to yes
            end
            if rc_hardened is yes then
                set rc_hardened_options to {
                    max_requests: rc_options.max_requests,
                    access_log: rc_access_log,
                    log_format: rc_log_format,
                    log_limit: rc_log_limit,
                    log_backups: rc_log_backups,
                    log_max_line: rc_log_max_line,
                    state: rc_state_path,
                    max_attempts: rc_recovery,
                    max_concurrency: rc_max_connections
                }
                serve_stdio_hardened(demo_router(0), rc_root, rc_hardened_options)
            else if rc_keep is yes then
                serve_stdio_connection(demo_router(0), rc_root, rc_options)
            else
                serve_stdio(demo_router(0), rc_root)
            end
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
