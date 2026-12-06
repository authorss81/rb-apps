// app-miniserve: a single-binary static file server written in pure Redblue.
//
// The server speaks the HTTP/1.1 wire format as ordinary text in and text out:
// parse a request, resolve a file or directory under a document root, serve
// index files, generate a safe directory listing, accept multipart or raw
// uploads, answer conditional and byte-range requests, and serialize the
// response.  A deterministic stdin/stdout adapter makes the same library
// usable without a live network listener.
//
// Redblue stores every function's `set` names in one shared namespace, so each
// function uses a distinct variable prefix.
module AppMiniserve
    constant SERVER_NAME to "app-miniserve"
    constant SERVER_VERSION to "0.2.0"
    constant CRLF to "\r\n"
    constant DEFAULT_INDEX to "index.html"
    constant TEXT_TYPE to "text/plain; charset=utf-8"
    constant HTML_TYPE to "text/html; charset=utf-8"
    constant JSON_TYPE to "application/json; charset=utf-8"
    constant OCTET_TYPE to "application/octet-stream"
    constant HEADER_TOKEN_CHARS to "!#$%&'*+-.^_`|~0123456789abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ"
    constant DEFAULT_MAX_HEADER_BYTES to 65536
    constant DEFAULT_MAX_BODY_BYTES to 1048576
    constant DEFAULT_MAX_UPLOAD_BYTES to 16777216
    constant DEFAULT_IDLE_TIMEOUT to 75
    constant DEFAULT_REQUEST_TIMEOUT to 30
    constant DEFAULT_MAX_REQUESTS to 100
    constant MAX_RANGES to 64
    constant MAX_LISTING_ENTRIES to 10000
    constant MAX_UPLOAD_PARTS to 64
    constant MAX_UPLOAD_NAME to 255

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

    to take_bytes_checked(tbc_value, tbc_count)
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

    to to_hex_byte(he_value)
        set he_digits to "0123456789ABCDEF"
        set he_number to he_value
        if not is_number(he_number) then
            set he_number to 0
        end
        set he_number to floor(he_number)
        if he_number < 0 then
            set he_number to 0
        end
        if he_number > 255 then
            set he_number to 255
        end
        set he_high to floor(he_number / 16)
        set he_low to he_number - he_high * 16
        give back text.slice(he_digits, he_high, 1) + text.slice(he_digits, he_low, 1)
    end

    to percent_encode(pe_text)
        if not is_text(pe_text) then
            give back ""
        end
        set pe_result to ""
        for each pe_byte in bytes_from_text(pe_text)
            if pe_byte >= 65 and pe_byte <= 90 then
                set pe_result to pe_result + bytes_text([pe_byte])
            else if pe_byte >= 97 and pe_byte <= 122 then
                set pe_result to pe_result + bytes_text([pe_byte])
            else if pe_byte >= 48 and pe_byte <= 57 then
                set pe_result to pe_result + bytes_text([pe_byte])
            else if pe_byte is 45 or pe_byte is 46 or pe_byte is 95 or pe_byte is 126 then
                set pe_result to pe_result + bytes_text([pe_byte])
            else
                set pe_result to pe_result + "%" + uppercase(to_hex_byte(pe_byte))
            end
        end
        give back pe_result
    end

    to html_escape(hte_value)
        set hte_out to ""
        if is_text(hte_value) then
            set hte_out to hte_value
        else if hte_value is not nothing then
            set hte_out to to_text(hte_value)
        end
        set hte_out to text.replace(hte_out, "&", "&amp;")
        set hte_out to text.replace(hte_out, "<", "&lt;")
        set hte_out to text.replace(hte_out, ">", "&gt;")
        give back hte_out
    end

    to html_attr(hat_value)
        set hat_out to html_escape(hat_value)
        set hat_out to text.replace(hat_out, "\"", "&quot;")
        set hat_out to text.replace(hat_out, "'", "&#39;")
        give back hat_out
    end

    to format_size(fs_value)
        set fs_size to fs_value
        if not is_number(fs_size) then
            give back "-"
        end
        if fs_size < 0 then
            give back "-"
        end
        if fs_size < 1024 then
            give back to_text(floor(fs_size)) + " B"
        end
        if fs_size < 1048576 then
            give back to_text(floor(fs_size / 1024)) + " KiB"
        end
        if fs_size < 1073741824 then
            give back to_text(floor(fs_size / 1048576)) + " MiB"
        end
        give back to_text(floor(fs_size / 1073741824)) + " GiB"
    end

    to path_is_directory(pid_path)
        if not is_text(pid_path) then
            give back no
        end
        if files.exists(pid_path) is no then
            give back no
        end
        set pid_result to no
        try
            set pid_probe to path.list(pid_path)
            if is_list(pid_probe) then
                set pid_result to yes
            end
        catch error
            set pid_result to no
        end
        give back pid_result
    end

    to path_size_text(pst_path)
        if not is_text(pst_path) then
            give back "-"
        end
        if path_is_directory(pst_path) is yes then
            give back "-"
        end
        set pst_text to ""
        try
            set pst_text to files.read(pst_path)
        catch error
            give back "-"
        end
        give back format_size(byte_length(pst_text))
    end

    to has_control_or_separator(hcs_value)
        if not is_text(hcs_value) then
            give back yes
        end
        if contains(hcs_value, "/") or contains(hcs_value, "\\") then
            give back yes
        end
        for each hcs_byte in bytes_from_text(hcs_value)
            if hcs_byte < 32 then
                give back yes
            end
            if hcs_byte is 127 then
                give back yes
            end
        end
        give back no
    end

    to safe_upload_name(sun_value)
        set sun_text to sun_value
        if not is_text(sun_text) then
            give back {ok: no, name: "", message: "upload filename must be text"}
        end
        set sun_text to trim(sun_text)
        set sun_text to text.replace(sun_text, "\"", "")
        set sun_text to text.replace(sun_text, "'", "")
        if sun_text is "" then
            give back {ok: no, name: "", message: "upload filename is empty"}
        end
        if has_control_or_separator(sun_text) is yes then
            give back {ok: no, name: "", message: "unsafe upload filename"}
        end
        if sun_text is "." or sun_text is ".." then
            give back {ok: no, name: "", message: "unsafe upload filename"}
        end
        if length(sun_text) > MAX_UPLOAD_NAME then
            give back {ok: no, name: "", message: "upload filename is too long"}
        end
        give back {ok: yes, name: sun_text, message: ""}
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
        while pr_first < length(pr_lines)
            if trim(pr_lines[pr_first]) is not "" then
                break
            end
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

    to security_headers(sh_headers)
        set sh_result to sh_headers
        if not is_list(sh_result) then
            set sh_result to []
        end
        set sh_result to header_set(sh_result, "X-Content-Type-Options", "nosniff")
        set sh_result to header_set(sh_result, "X-Frame-Options", "DENY")
        set sh_result to header_set(sh_result, "Referrer-Policy", "no-referrer")
        give back sh_result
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
        set sr_headers to security_headers(sr_headers)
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

    to default_server_options(dso_marker)
        give back {
            listing: yes,
            uploads: no,
            hidden: no,
            overwrite: no,
            max_upload_bytes: DEFAULT_MAX_UPLOAD_BYTES,
            index: DEFAULT_INDEX,
            tls: no,
            tls_cert: nothing,
            tls_key: nothing
        }
    end

    to normalize_server_options(nso_source)
        set nso_options to default_server_options(0)
        if not is_record(nso_source) then
            give back nso_options
        end
        if nso_source.listing is no then
            set nso_options.listing to no
        end
        if nso_source.listing is yes then
            set nso_options.listing to yes
        end
        if nso_source.uploads is yes then
            set nso_options.uploads to yes
        end
        if nso_source.hidden is yes then
            set nso_options.hidden to yes
        end
        if nso_source.overwrite is yes then
            set nso_options.overwrite to yes
        end
        if is_number(nso_source.max_upload_bytes) then
            if nso_source.max_upload_bytes > 0 then
                set nso_options.max_upload_bytes to floor(nso_source.max_upload_bytes)
            end
        end
        if is_text(nso_source.index) then
            if trim(nso_source.index) is not "" then
                set nso_options.index to trim(nso_source.index)
            end
        end
        if nso_source.tls is yes then
            set nso_options.tls to yes
        end
        if is_text(nso_source.tls_cert) then
            set nso_options.tls_cert to nso_source.tls_cert
        end
        if is_text(nso_source.tls_key) then
            set nso_options.tls_key to nso_source.tls_key
        end
        give back nso_options
    end

    to request_body_limit(rbl_options)
        set rbl_upload to DEFAULT_MAX_UPLOAD_BYTES
        if is_record(rbl_options) then
            if is_number(rbl_options.max_upload_bytes) then
                if rbl_options.max_upload_bytes > 0 then
                    set rbl_upload to floor(rbl_options.max_upload_bytes)
                end
            end
        end
        give back rbl_upload + DEFAULT_MAX_HEADER_BYTES
    end

    // ---- router -------------------------------------------------------------

    to new_router(nr_marker)
        set nr_options to default_server_options(0)
        if is_record(nr_marker) then
            set nr_options to normalize_server_options(nr_marker)
        end
        give back {routes: [], options: nr_options}
    end

    to server_router(sr_options)
        give back new_router(sr_options)
    end

    to add_route(ar_router, ar_method, ar_pattern, ar_handler)
        set ar_routes to []
        set ar_options to default_server_options(0)
        if is_record(ar_router) then
            if is_list(ar_router.routes) then
                set ar_routes to ar_router.routes
            end
            if is_record(ar_router.options) then
                set ar_options to ar_router.options
            end
        end
        set ar_route to {method: uppercase(ar_method), pattern: ar_pattern, handler: ar_handler}
        give back {routes: push(ar_routes, ar_route), options: ar_options}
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
        set mt_ext to path.extension(mt_path)
        if mt_ext is nothing then
            give back OCTET_TYPE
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
        give back OCTET_TYPE
    end

    // ---- byte ranges --------------------------------------------------------

    to content_range_header(crh_start, crh_finish, crh_total)
        give back "bytes " + to_text(crh_start) + "-" + to_text(crh_finish) + "/" + to_text(crh_total)
    end

    to byte_slice_text_checked(bst_text, bst_start, bst_finish)
        if not is_text(bst_text) then
            give back {ok: no, text: "", message: "value is not text"}
        end
        if bst_finish < bst_start then
            give back {ok: no, text: "", message: "empty byte range"}
        end
        set bst_bytes to bytes_from_text(bst_text)
        set bst_count to bst_finish - bst_start + 1
        set bst_part to take(skip(bst_bytes, bst_start), bst_count)
        set bst_out to ""
        try
            set bst_out to bytes_text(bst_part)
        catch error
            give back {ok: no, text: "", message: "byte range splits a text character"}
        end
        give back {ok: yes, text: bst_out, message: ""}
    end

    to byte_slice_text(bst_text, bst_start, bst_finish)
        set bst_checked to byte_slice_text_checked(bst_text, bst_start, bst_finish)
        give back bst_checked.text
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
        set mpr_boundary to "app-miniserve-range-boundary"
        while contains(mpr_body, mpr_boundary)
            set mpr_boundary to mpr_boundary + "x"
        end
        set mpr_total to byte_length(mpr_body)
        set mpr_parts to []
        set mpr_ok to yes
        for each mpr_range in mpr_ranges
            set mpr_slice to byte_slice_text_checked(mpr_body, mpr_range.start, mpr_range.finish)
            if mpr_slice.ok is no then
                set mpr_ok to no
            end
            if mpr_ok is yes then
                set mpr_piece to mpr_slice.text
                set mpr_head to "--" + mpr_boundary + CRLF
                set mpr_head to mpr_head + "Content-Type: " + mpr_type + CRLF
                set mpr_head to mpr_head + "Content-Range: " + content_range_header(mpr_range.start, mpr_range.finish, mpr_total) + CRLF + CRLF
                set mpr_parts to push(mpr_parts, mpr_head + mpr_piece + CRLF)
            end
        end
        if mpr_ok is no then
            give back nothing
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
            set rrs_slice to byte_slice_text_checked(rrs_body, rrs_range.start, rrs_range.finish)
            if rrs_slice.ok is no then
                give back nothing
            end
            set rrs_piece to rrs_slice.text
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
            give back {ok: no, status: 404, path: nothing, content_type: "", is_dir: no}
        end
        if not is_text(rs_path) then
            give back {ok: no, status: 400, path: nothing, content_type: "", is_dir: no}
        end
        if has_parent_segment(rs_path) is yes then
            give back {ok: no, status: 403, path: nothing, content_type: "", is_dir: no}
        end
        set rs_clean to normalize_path(rs_path)
        set rs_rel to slice_safe(rs_clean, 1, length(rs_clean) - 1)
        set rs_full to rs_root
        if rs_rel is not "" then
            set rs_full to to_text(path.join(rs_root, rs_rel))
        end
        if path_is_directory(rs_full) is yes then
            if static_path_confined(rs_root, rs_full) is no then
                give back {ok: no, status: 403, path: nothing, content_type: "", is_dir: no}
            end
            give back {ok: yes, status: 200, path: rs_full, content_type: HTML_TYPE, is_dir: yes}
        end
        set rs_candidates to [rs_full]
        if files.exists(rs_full) is no then
            set rs_candidates to push(rs_candidates, to_text(path.join(rs_full, DEFAULT_INDEX)))
            if ends_with(rs_clean, "/") is no and path.extension(rs_full) is nothing then
                set rs_candidates to push(rs_candidates, rs_full + ".html")
            end
        end
        set rs_chosen to nothing
        for each rs_candidate in rs_candidates
            if files.exists(rs_candidate) is yes and rs_chosen is nothing then
                if path_is_directory(rs_candidate) is no then
                    set rs_chosen to rs_candidate
                end
            end
        end
        if rs_chosen is nothing then
            give back {ok: no, status: 404, path: nothing, content_type: "", is_dir: no}
        end
        if static_path_confined(rs_root, rs_chosen) is no then
            give back {ok: no, status: 403, path: nothing, content_type: "", is_dir: no}
        end
        give back {ok: yes, status: 200, path: rs_chosen, content_type: mime_type(rs_chosen), is_dir: no}
    end

    to directory_listing(dl_request, dl_dir, dl_url, dl_options)
        give back directory_listing_limited(dl_request, dl_dir, dl_url, dl_options, MAX_LISTING_ENTRIES)
    end

    to directory_listing_limited(dl_request, dl_dir, dl_url, dl_options, dl_limit)
        set dl_names to []
        try
            set dl_names to path.list(dl_dir)
        catch error
            give back make_response(403, security_headers(header_add([], "Content-Type", TEXT_TYPE)), "Forbidden\n")
        end
        if not is_list(dl_names) then
            set dl_names to []
        end
        set dl_names to sort(dl_names)
        set dl_rows to []
        set dl_seen to 0
        for each dl_name in dl_names
            if dl_seen < dl_limit then
                set dl_seen to dl_seen + 1
                set dl_show to yes
                if dl_options.hidden is no then
                    if starts_with(dl_name, ".") is yes then
                        set dl_show to no
                    end
                end
                if dl_show is yes then
                    set dl_child to to_text(path.join(dl_dir, dl_name))
                    set dl_is_dir to path_is_directory(dl_child)
                    set dl_href to percent_encode(dl_name)
                    set dl_sort to "1" + lowercase(dl_name)
                    set dl_size to path_size_text(dl_child)
                    if dl_is_dir is yes then
                        set dl_href to dl_href + "/"
                        set dl_sort to "0" + lowercase(dl_name)
                        set dl_size to "-"
                    end
                    set dl_rows to push(dl_rows, {
                        name: dl_name,
                        href: dl_href,
                        is_dir: dl_is_dir,
                        size: dl_size,
                        sort_key: dl_sort
                    })
                end
            end
        end
        set dl_rows to sort(dl_rows, "sort_key")
        set dl_title to "Index of " + dl_url
        set dl_html to "<!DOCTYPE html>\n<html lang=\"en\"><head><meta charset=\"utf-8\"><meta name=\"viewport\" content=\"width=device-width, initial-scale=1\"><title>" + html_escape(dl_title) + "</title><style>body{font-family:system-ui,sans-serif;margin:2rem;color:#1f2933}table{border-collapse:collapse;min-width:24rem}th,td{text-align:left;padding:.35rem .75rem;border-bottom:1px solid #d9e2ec}a{color:#0b5fff;text-decoration:none}a:hover{text-decoration:underline}.size{white-space:nowrap;color:#52606d}form{margin-top:1.5rem}input{margin-right:.5rem}</style></head><body>"
        set dl_html to dl_html + "<h1>" + html_escape(dl_title) + "</h1>"
        set dl_html to dl_html + "<table><thead><tr><th>Name</th><th>Size</th></tr></thead><tbody>"
        if dl_url is not "/" then
            set dl_html to dl_html + "<tr><td><a href=\"../\">../</a></td><td class=\"size\">-</td></tr>"
        end
        if length(dl_rows) is 0 then
            set dl_html to dl_html + "<tr><td colspan=\"2\">This directory is empty.</td></tr>"
        end
        for each dl_row in dl_rows
            set dl_html to dl_html + "<tr><td><a href=\"" + html_attr(dl_row.href) + "\">" + html_escape(dl_row.name) + "</a></td><td class=\"size\">" + html_escape(dl_row.size) + "</td></tr>"
        end
        set dl_html to dl_html + "</tbody></table>"
        if dl_options.uploads is yes then
            set dl_html to dl_html + "<form method=\"post\" action=\"\" enctype=\"multipart/form-data\"><input type=\"file\" name=\"file\" multiple required><button type=\"submit\">Upload</button></form>"
        end
        set dl_html to dl_html + "</body></html>\n"
        set dl_headers to header_add([], "Content-Type", HTML_TYPE)
        set dl_headers to header_add(dl_headers, "Cache-Control", "no-cache")
        set dl_headers to header_add(dl_headers, "Content-Security-Policy", "default-src 'none'; style-src 'unsafe-inline'; form-action 'self'")
        set dl_headers to security_headers(dl_headers)
        give back make_response(200, dl_headers, dl_html)
    end

    to serve_static_options(ss_request, ss_root, ss_options)
        if ss_request.method is not "GET" and ss_request.method is not "HEAD" then
            set ss_wrong_headers to header_add([], "Allow", "GET, HEAD")
            set ss_wrong_headers to header_add(ss_wrong_headers, "Content-Type", TEXT_TYPE)
            give back make_response(405, ss_wrong_headers, "Method Not Allowed\n")
        end
        set ss_options to normalize_server_options(ss_options)
        set ss_path to ss_request.path
        if is_text(ss_request.raw_path) then
            set ss_path to ss_request.raw_path
        else
            set ss_path to percent_decode(ss_path, no)
        end
        set ss_resolved to resolve_static(ss_root, ss_path)
        if ss_resolved.ok is no then
            if ss_resolved.status is 403 then
                give back make_response(403, security_headers(header_add([], "Content-Type", TEXT_TYPE)), "Forbidden\n")
            end
            if ss_resolved.status is 400 then
                give back make_response(400, security_headers(header_add([], "Content-Type", TEXT_TYPE)), "Bad Request\n")
            end
            give back make_response(404, security_headers(header_add([], "Content-Type", TEXT_TYPE)), "Not Found\n")
        end
        set ss_clean to normalize_path(ss_path)
        if ss_resolved.is_dir is yes then
            if ends_with(ss_clean, "/") is no then
                set ss_location to ss_clean + "/"
                if is_text(ss_request.query) then
                    if ss_request.query is not "" then
                        set ss_location to ss_location + "?" + ss_request.query
                    end
                end
                set ss_redirect_headers to header_add([], "Location", ss_location)
                set ss_redirect_headers to header_add(ss_redirect_headers, "Content-Type", TEXT_TYPE)
                give back make_response(301, security_headers(ss_redirect_headers), "Moved Permanently\n")
            end
            set ss_index to to_text(path.join(ss_resolved.path, ss_options.index))
            if files.exists(ss_index) is yes then
                if path_is_directory(ss_index) is no then
                    if static_path_confined(ss_root, ss_index) is yes then
                        set ss_resolved to {ok: yes, status: 200, path: ss_index, content_type: mime_type(ss_index), is_dir: no}
                    end
                end
            end
            if ss_resolved.is_dir is yes then
                if ss_options.listing is no then
                    give back make_response(403, security_headers(header_add([], "Content-Type", TEXT_TYPE)), "Forbidden\n")
                end
                give back directory_listing(ss_request, ss_resolved.path, ss_clean, ss_options)
            end
        end
        set ss_body to ""
        try
            set ss_body to files.read(ss_resolved.path)
        catch error
            give back make_response(500, security_headers(header_add([], "Content-Type", TEXT_TYPE)), "Internal Server Error\n")
        end
        set ss_etag to "\"" + hash.sha256(ss_body) + "\""
        set ss_headers to header_add([], "Content-Type", ss_resolved.content_type)
        set ss_headers to header_add(ss_headers, "ETag", ss_etag)
        set ss_headers to header_add(ss_headers, "Accept-Ranges", "bytes")
        set ss_headers to header_add(ss_headers, "Cache-Control", "no-cache")
        set ss_headers to security_headers(ss_headers)
        set ss_cond to evaluate_conditionals(ss_request, ss_etag, ss_request.method)
        if ss_cond.handled is yes then
            set ss_cond_headers to ss_cond.response.headers
            set ss_cond_headers to header_set(ss_cond_headers, "ETag", ss_etag)
            set ss_cond_headers to header_set(ss_cond_headers, "Accept-Ranges", "bytes")
            if ss_cond.response.status is 304 then
                set ss_cond_headers to header_set(ss_cond_headers, "Cache-Control", "no-cache")
            end
            set ss_cond_headers to security_headers(ss_cond_headers)
            set ss_cond.response to make_response(ss_cond.response.status, ss_cond_headers, ss_cond.response.body)
            give back ss_cond.response
        end
        set ss_range to range_response(ss_request, ss_body, ss_resolved.content_type, ss_etag)
        if ss_range is not nothing then
            set ss_range.headers to security_headers(ss_range.headers)
            give back ss_range
        end
        give back make_response(200, ss_headers, ss_body)
    end

    to serve_static(ss_request, ss_root)
        give back serve_static_options(ss_request, ss_root, default_server_options(0))
    end

    to split_parameter_values(spv_text)
        set spv_parts to []
        set spv_current to ""
        set spv_quoted to no
        set spv_escaped to no
        set spv_i to 0
        while spv_i < length(spv_text)
            set spv_ch to char_at(spv_text, spv_i)
            if spv_escaped is yes then
                set spv_current to spv_current + spv_ch
                set spv_escaped to no
            else if spv_ch is "\\" then
                if spv_quoted is yes then
                    set spv_escaped to yes
                else
                    set spv_current to spv_current + spv_ch
                end
            else if spv_ch is "\"" then
                if spv_quoted is yes then
                    set spv_quoted to no
                else
                    set spv_quoted to yes
                end
                set spv_current to spv_current + spv_ch
            else if spv_ch is ";" and spv_quoted is no then
                set spv_parts to push(spv_parts, spv_current)
                set spv_current to ""
            else
                set spv_current to spv_current + spv_ch
            end
            set spv_i to spv_i + 1
        end
        set spv_parts to push(spv_parts, spv_current)
        give back spv_parts
    end

    to extended_parameter_value(epv_text)
        if not is_text(epv_text) then
            give back nothing
        end
        set epv_value to trim(epv_text)
        if starts_with(epv_value, "\"") is yes and ends_with(epv_value, "\"") is yes then
            if length(epv_value) >= 2 then
                set epv_value to slice_safe(epv_value, 1, length(epv_value) - 2)
            end
        end
        set epv_parts to text.split(epv_value, "'")
        if length(epv_parts) < 3 then
            give back percent_decode(epv_value, no)
        end
        set epv_encoded to ""
        set epv_i to 2
        while epv_i < length(epv_parts)
            if epv_i is 2 then
                set epv_encoded to epv_parts[epv_i]
            else
                set epv_encoded to epv_encoded + "'" + epv_parts[epv_i]
            end
            set epv_i to epv_i + 1
        end
        give back percent_decode(epv_encoded, no)
    end

    to content_disposition_parts(cdp_value)
        set cdp_name to nothing
        set cdp_filename to nothing
        set cdp_filename_ext to nothing
        if not is_text(cdp_value) then
            give back {name: nothing, filename: nothing}
        end
        for each cdp_part in split_parameter_values(cdp_value)
            set cdp_item to trim(cdp_part)
            set cdp_equal to text.index_of(cdp_item, "=")
            if cdp_equal is not nothing then
                set cdp_key to lowercase(trim(slice_safe(cdp_item, 0, cdp_equal)))
                set cdp_value_text to trim(slice_safe(cdp_item, cdp_equal + 1, length(cdp_item) - cdp_equal - 1))
                if starts_with(cdp_value_text, "\"") is yes and ends_with(cdp_value_text, "\"") is yes then
                    if length(cdp_value_text) >= 2 then
                        set cdp_value_text to slice_safe(cdp_value_text, 1, length(cdp_value_text) - 2)
                    end
                end
                if cdp_key is "name" then
                    set cdp_name to cdp_value_text
                else if cdp_key is "filename" then
                    set cdp_filename to cdp_value_text
                else if cdp_key is "filename*" then
                    set cdp_filename_ext to extended_parameter_value(cdp_value_text)
                end
            end
        end
        if cdp_filename_ext is not nothing then
            give back {name: cdp_name, filename: cdp_filename_ext}
        end
        give back {name: cdp_name, filename: cdp_filename}
    end

    to multipart_boundary(mb_value)
        if not is_text(mb_value) then
            give back nothing
        end
        for each mb_part in text.split(mb_value, ";")
            set mb_item to trim(mb_part)
            set mb_equal to text.index_of(mb_item, "=")
            if mb_equal is not nothing then
                set mb_key to lowercase(trim(slice_safe(mb_item, 0, mb_equal)))
                if mb_key is "boundary" then
                    set mb_boundary to trim(slice_safe(mb_item, mb_equal + 1, length(mb_item) - mb_equal - 1))
                    if starts_with(mb_boundary, "\"") is yes and ends_with(mb_boundary, "\"") is yes then
                        if length(mb_boundary) >= 2 then
                            set mb_boundary to slice_safe(mb_boundary, 1, length(mb_boundary) - 2)
                        end
                    end
                    if mb_boundary is not "" then
                        give back mb_boundary
                    end
                end
            end
        end
        give back nothing
    end

    to parse_multipart_limited(pml_body, pml_boundary, pml_max)
        if not is_text(pml_body) or not is_text(pml_boundary) or pml_boundary is "" then
            give back {ok: no, parts: [], oversized: no, message: "invalid multipart body"}
        end
        set pml_delimiter to "--" + pml_boundary
        set pml_pieces to text.split(pml_body, pml_delimiter)
        if length(pml_pieces) < 2 then
            give back {ok: no, parts: [], oversized: no, message: "multipart boundary not found"}
        end
        set pml_parts to []
        set pml_total to 0
        set pml_closed to no
        set pml_index to 1
        while pml_index < length(pml_pieces)
            set pml_piece to pml_pieces[pml_index]
            if starts_with(pml_piece, "--") is yes then
                set pml_closed to yes
                break
            end
            if starts_with(pml_piece, "\r\n") is yes then
                set pml_piece to slice_safe(pml_piece, 2, length(pml_piece) - 2)
            else if starts_with(pml_piece, "\n") is yes then
                set pml_piece to slice_safe(pml_piece, 1, length(pml_piece) - 1)
            end
            set pml_head_end to text.index_of(pml_piece, "\r\n\r\n")
            set pml_head_width to 4
            if pml_head_end is nothing then
                set pml_head_end to text.index_of(pml_piece, "\n\n")
                set pml_head_width to 2
            end
            if pml_head_end is nothing then
                give back {ok: no, parts: [], oversized: no, message: "multipart part is missing headers"}
            end
            set pml_head_text to slice_safe(pml_piece, 0, pml_head_end)
            set pml_content to slice_safe(pml_piece, pml_head_end + pml_head_width, length(pml_piece) - pml_head_end - pml_head_width)
            if ends_with(pml_content, "\r\n") is yes then
                set pml_content to slice_safe(pml_content, 0, length(pml_content) - 2)
            else if ends_with(pml_content, "\n") is yes then
                set pml_content to slice_safe(pml_content, 0, length(pml_content) - 1)
            end
            set pml_headers to []
            for each pml_line in split_header_lines(pml_head_text)
                if trim(pml_line) is not "" then
                    set pml_parsed to parse_header_line(pml_line)
                    if pml_parsed.ok is no then
                        give back {ok: no, parts: [], oversized: no, message: "invalid multipart header"}
                    end
                    set pml_headers to push(pml_headers, pml_parsed.header)
                end
            end
            set pml_disposition to header_get(pml_headers, "content-disposition")
            if pml_disposition is not nothing then
                set pml_meta to content_disposition_parts(pml_disposition)
                if pml_meta.filename is not nothing then
                    if length(pml_parts) >= MAX_UPLOAD_PARTS then
                        give back {ok: no, parts: [], oversized: no, message: "too many upload parts"}
                    end
                    set pml_total to pml_total + byte_length(pml_content)
                    if is_number(pml_max) then
                        if pml_total > pml_max then
                            give back {ok: no, parts: [], oversized: yes, message: "upload too large"}
                        end
                    end
                    set pml_parts to push(pml_parts, {
                        name: pml_meta.name,
                        filename: pml_meta.filename,
                        content: pml_content,
                        content_type: header_get(pml_headers, "content-type")
                    })
                end
            end
            set pml_index to pml_index + 1
        end
        if pml_closed is no then
            give back {ok: no, parts: [], oversized: no, message: "multipart body is not terminated"}
        end
        if length(pml_parts) is 0 then
            give back {ok: no, parts: [], oversized: no, message: "multipart body has no files"}
        end
        give back {ok: yes, parts: pml_parts, oversized: no, message: ""}
    end

    to upload_directory_for(udf_path, udf_root)
        set udf_clean to normalize_path(udf_path)
        set udf_rel to slice_safe(udf_clean, 1, length(udf_clean) - 1)
        set udf_candidate to udf_root
        if udf_rel is not "" then
            set udf_candidate to to_text(path.join(udf_root, udf_rel))
        end
        if path_is_directory(udf_candidate) is yes then
            if static_path_confined(udf_root, udf_candidate) is yes then
                give back {ok: yes, dir: udf_candidate, message: ""}
            end
        end
        if ends_with(udf_clean, "/") is yes then
            give back {ok: no, dir: nothing, message: "upload directory does not exist"}
        end
        set udf_parent to path.parent(udf_clean)
        if udf_parent is nothing then
            give back {ok: yes, dir: udf_root, message: ""}
        end
        set udf_parent_rel to slice_safe(to_text(udf_parent), 1, length(to_text(udf_parent)) - 1)
        set udf_parent_full to udf_root
        if udf_parent_rel is not "" then
            set udf_parent_full to to_text(path.join(udf_root, udf_parent_rel))
        end
        if path_is_directory(udf_parent_full) is yes then
            if static_path_confined(udf_root, udf_parent_full) is yes then
                give back {ok: yes, dir: udf_parent_full, message: ""}
            end
        end
        give back {ok: no, dir: nothing, message: "upload directory does not exist"}
    end

    to raw_upload_name(run_path)
        set run_clean to normalize_path(run_path)
        if ends_with(run_clean, "/") is yes then
            give back ""
        end
        set run_name to path.filename(run_clean)
        if run_name is nothing then
            give back ""
        end
        give back to_text(run_name)
    end

    to upload_target(ut_directory, ut_name, ut_root, ut_options)
        set ut_safe to safe_upload_name(ut_name)
        if ut_safe.ok is no then
            give back {ok: no, status: 400, name: "", target: nothing, message: ut_safe.message}
        end
        set ut_target to to_text(path.join(ut_directory, ut_safe.name))
        if static_path_confined(ut_root, ut_target) is no then
            give back {ok: no, status: 403, name: ut_safe.name, target: nothing, message: "upload target is outside the root"}
        end
        if files.exists(ut_target) is yes and ut_options.overwrite is no then
            give back {ok: no, status: 409, name: ut_safe.name, target: ut_target, message: "upload target already exists"}
        end
        give back {ok: yes, status: 201, name: ut_safe.name, target: ut_target, message: ""}
    end

    to upload_error_response(uer_status)
        set uer_headers to header_add([], "Content-Type", TEXT_TYPE)
        if uer_status is 409 then
            give back make_response(409, security_headers(uer_headers), "Conflict\n")
        end
        if uer_status is 403 then
            give back make_response(403, security_headers(uer_headers), "Forbidden\n")
        end
        if uer_status is 400 then
            give back make_response(400, security_headers(uer_headers), "Bad Request\n")
        end
        give back make_response(500, security_headers(uer_headers), "Internal Server Error\n")
    end

    to upload_rollback(urb_staged, urb_committed)
        for each urb_item in urb_staged
            if files.exists(urb_item.temp) is yes then
                try
                    files.delete(urb_item.temp)
                catch error
                    set urb_item.temp to ""
                end
            end
        end
        for each urb_item in urb_committed
            try
                if urb_item.prior.restorable is yes then
                    if urb_item.prior.exists is yes then
                        files.write(urb_item.target, urb_item.prior.content)
                    else if files.exists(urb_item.target) is yes then
                        files.delete(urb_item.target)
                    end
                end
            catch error
                set urb_item.target to ""
            end
        end
        give back nothing
    end

    to upload_write_part(uwp_directory, uwp_name, uwp_content, uwp_root, uwp_options)
        set uwp_target_result to upload_target(uwp_directory, uwp_name, uwp_root, uwp_options)
        if uwp_target_result.ok is no then
            give back {ok: no, status: uwp_target_result.status, name: uwp_target_result.name, message: uwp_target_result.message}
        end
        try
            files.write(uwp_target_result.target, uwp_content)
        catch error
            give back {ok: no, status: 500, name: uwp_target_result.name, message: "cannot write upload target"}
        end
        give back {ok: yes, status: 201, name: uwp_target_result.name, message: ""}
    end

    to handle_upload(hu_request, hu_root, hu_options)
        if hu_root is nothing then
            give back make_response(404, security_headers(header_add([], "Content-Type", TEXT_TYPE)), "Not Found\n")
        end
        if hu_options.uploads is no then
            set hu_headers to header_add([], "Allow", "GET, HEAD")
            set hu_headers to header_add(hu_headers, "Content-Type", TEXT_TYPE)
            give back make_response(405, security_headers(hu_headers), "Method Not Allowed\n")
        end
        if not is_text(hu_request.body) then
            give back make_response(400, security_headers(header_add([], "Content-Type", TEXT_TYPE)), "Bad Request\n")
        end
        set hu_content_type to header_get(hu_request.headers, "content-type")
        if not is_text(hu_content_type) then
            set hu_content_type to ""
        end
        set hu_lower_type to lowercase(hu_content_type)
        if starts_with(hu_lower_type, "multipart/form-data") is yes then
            set hu_dir_result to upload_directory_for(hu_request.path, hu_root)
            if hu_dir_result.ok is no then
                give back make_response(404, security_headers(header_add([], "Content-Type", TEXT_TYPE)), "Not Found\n")
            end
            set hu_boundary to multipart_boundary(hu_content_type)
            if hu_boundary is nothing then
                give back make_response(400, security_headers(header_add([], "Content-Type", TEXT_TYPE)), "Bad Request\n")
            end
            set hu_parsed to parse_multipart_limited(hu_request.body, hu_boundary, hu_options.max_upload_bytes)
            if hu_parsed.ok is no then
                if hu_parsed.oversized is yes then
                    give back make_response(413, security_headers(header_add([], "Content-Type", TEXT_TYPE)), "Payload Too Large\n")
                end
                give back make_response(400, security_headers(header_add([], "Content-Type", TEXT_TYPE)), "Bad Request\n")
            end
            set hu_targets to []
            set hu_names to []
            for each hu_part in hu_parsed.parts
                set hu_target_check to upload_target(hu_dir_result.dir, hu_part.filename, hu_root, hu_options)
                if hu_target_check.ok is no then
                    give back upload_error_response(hu_target_check.status)
                end
                if contains(hu_names, hu_target_check.name) is yes then
                    give back make_response(400, security_headers(header_add([], "Content-Type", TEXT_TYPE)), "Bad Request\n")
                end
                set hu_names to push(hu_names, hu_target_check.name)
                set hu_prior to {exists: no, content: "", restorable: yes}
                if files.exists(hu_target_check.target) is yes then
                    set hu_prior_read to nothing
                    try
                        set hu_prior_read to files.read(hu_target_check.target)
                    catch error
                        set hu_prior.restorable to no
                    end
                    if hu_prior.restorable is yes then
                        set hu_prior.exists to yes
                        set hu_prior.content to hu_prior_read
                    end
                end
                set hu_targets to push(hu_targets, {
                    name: hu_target_check.name,
                    target: hu_target_check.target,
                    content: hu_part.content,
                    prior: hu_prior
                })
            end
            set hu_staged to []
            set hu_stage_ok to yes
            set hu_i to 0
            while hu_i < length(hu_targets)
                set hu_item to hu_targets[hu_i]
                set hu_temp to hu_item.target + ".miniserve-tmp-" + to_text(hu_i)
                while files.exists(hu_temp) is yes
                    set hu_temp to hu_temp + "x"
                end
                set hu_write_ok to yes
                try
                    files.write(hu_temp, hu_item.content)
                catch error
                    set hu_write_ok to no
                end
                if hu_write_ok is no then
                    set hu_stage_ok to no
                    if files.exists(hu_temp) is yes then
                        try
                            files.delete(hu_temp)
                        catch error
                            set hu_temp to ""
                        end
                    end
                    set hu_i to length(hu_targets)
                else
                    set hu_staged to push(hu_staged, {
                        name: hu_item.name,
                        target: hu_item.target,
                        temp: hu_temp,
                        content: hu_item.content,
                        prior: hu_item.prior
                    })
                    set hu_i to hu_i + 1
                end
            end
            if hu_stage_ok is no then
                upload_rollback(hu_staged, [])
                give back upload_error_response(500)
            end
            set hu_committed to []
            set hu_commit_ok to yes
            set hu_i to 0
            while hu_i < length(hu_staged)
                set hu_item to hu_staged[hu_i]
                set hu_rename_ok to yes
                try
                    files.rename(hu_item.temp, hu_item.target)
                catch error
                    set hu_rename_ok to no
                end
                if hu_rename_ok is no then
                    set hu_commit_ok to no
                    set hu_i to length(hu_staged)
                else
                    set hu_committed to push(hu_committed, hu_item)
                    set hu_i to hu_i + 1
                end
            end
            if hu_commit_ok is no then
                upload_rollback(hu_staged, hu_committed)
                give back upload_error_response(500)
            end
            set hu_saved to []
            for each hu_item in hu_targets
                set hu_saved to push(hu_saved, {name: hu_item.name, size: byte_length(hu_item.content)})
            end
            set hu_headers to header_add([], "Location", hu_request.path)
            set hu_response to json_response(201, {ok: yes, uploaded: hu_saved}, hu_headers)
            set hu_response.headers to security_headers(hu_response.headers)
            give back hu_response
        end
        set hu_length to byte_length(hu_request.body)
        if hu_length > hu_options.max_upload_bytes then
            give back make_response(413, security_headers(header_add([], "Content-Type", TEXT_TYPE)), "Payload Too Large\n")
        end
        if hu_request.method is not "POST" and hu_request.method is not "PUT" then
            set hu_headers to header_add([], "Allow", "GET, HEAD, POST, PUT")
            set hu_headers to header_add(hu_headers, "Content-Type", TEXT_TYPE)
            give back make_response(405, security_headers(hu_headers), "Method Not Allowed\n")
        end
        set hu_name to raw_upload_name(hu_request.path)
        if hu_name is "" then
            give back make_response(400, security_headers(header_add([], "Content-Type", TEXT_TYPE)), "Bad Request\n")
        end
        set hu_dir_result to upload_directory_for(hu_request.path, hu_root)
        if hu_dir_result.ok is no then
            give back make_response(404, security_headers(header_add([], "Content-Type", TEXT_TYPE)), "Not Found\n")
        end
        set hu_write to upload_write_part(hu_dir_result.dir, hu_name, hu_request.body, hu_root, hu_options)
        if hu_write.ok is no then
            give back upload_error_response(hu_write.status)
        end
        set hu_headers to header_add([], "Location", hu_request.path)
        set hu_response to json_response(201, {ok: yes, uploaded: [{name: hu_write.name, size: byte_length(hu_request.body)}]}, hu_headers)
        set hu_response.headers to security_headers(hu_response.headers)
        give back hu_response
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

    to load_tls_config(ltc_cert, ltc_key)
        if not is_text(ltc_cert) or not is_text(ltc_key) then
            give back {ok: no, enabled: no, message: "TLS requires both --tls-cert and --tls-key."}
        end
        if trim(ltc_cert) is "" or trim(ltc_key) is "" then
            give back {ok: no, enabled: no, message: "TLS certificate and key paths must not be empty."}
        end
        if files.exists(ltc_cert) is no then
            give back {ok: no, enabled: no, message: "TLS certificate file not found: " + ltc_cert}
        end
        if files.exists(ltc_key) is no then
            give back {ok: no, enabled: no, message: "TLS key file not found: " + ltc_key}
        end
        set ltc_cert_read to read_file_text(ltc_cert)
        if ltc_cert_read.ok is no then
            give back {ok: no, enabled: no, message: "cannot read TLS certificate: " + ltc_cert_read.message}
        end
        set ltc_key_read to read_file_text(ltc_key)
        if ltc_key_read.ok is no then
            give back {ok: no, enabled: no, message: "cannot read TLS key: " + ltc_key_read.message}
        end
        if contains(ltc_cert_read.text, "BEGIN CERTIFICATE") is no then
            give back {ok: no, enabled: no, message: "TLS certificate is not PEM encoded."}
        end
        if contains(ltc_key_read.text, "PRIVATE KEY") is no then
            give back {ok: no, enabled: no, message: "TLS key is not PEM encoded."}
        end
        if contains(ltc_key_read.text, "ENCRYPTED PRIVATE KEY") is yes then
            give back {ok: no, enabled: no, message: "Encrypted TLS keys are not supported."}
        end
        give back {ok: yes, enabled: yes, message: "", cert_path: ltc_cert, key_path: ltc_key}
    end

    to tls_capability(tc_marker)
        give back {
            available: no,
            code: "MINISERVE-TLS-001",
            message: "Redblue exposes no TLS or TCP listener API; TLS configuration can be validated but a live TLS listener cannot be started."
        }
    end

    to tls_status_text(tst_cert, tst_key)
        set tst_config to load_tls_config(tst_cert, tst_key)
        if tst_config.ok is no then
            give back "TLS configuration error: " + tst_config.message
        end
        set tst_capability to tls_capability(0)
        give back "TLS configuration is valid; certificate=" + tst_config.cert_path + ", key=" + tst_config.key_path + ". " + tst_capability.message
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
        set hr_options to default_server_options(0)
        if is_record(hr_router) then
            if is_record(hr_router.options) then
                set hr_options to normalize_server_options(hr_router.options)
            end
        end
        set hr_check_path to hr_request.path
        if is_text(hr_request.raw_path) then
            set hr_check_path to hr_request.raw_path
        else
            set hr_check_path to percent_decode(hr_check_path, no)
        end
        if has_parent_segment(hr_check_path) is yes then
            give back make_response(403, security_headers(header_add([], "Content-Type", TEXT_TYPE)), "Forbidden\n")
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
                give back make_response(500, security_headers(header_add([], "Content-Type", TEXT_TYPE)), "Internal Server Error\n")
            end
            if not is_record(hr_response) then
                give back make_response(500, security_headers(header_add([], "Content-Type", TEXT_TYPE)), "Internal Server Error\n")
            end
            give back hr_response
        end
        if hr_root is not nothing then
            if hr_request.method is "GET" or hr_request.method is "HEAD" then
                set hr_static to serve_static_options(hr_request, hr_root, hr_options)
                if hr_static.status is not 404 then
                    give back hr_static
                end
                if length(hr_match.allowed) is 0 then
                    give back hr_static
                end
            else if hr_request.method is "POST" or hr_request.method is "PUT" then
                if hr_options.uploads is yes then
                    give back handle_upload(hr_request, hr_root, hr_options)
                end
                set hr_wrong_headers to header_add([], "Allow", "GET, HEAD")
                set hr_wrong_headers to header_add(hr_wrong_headers, "Content-Type", TEXT_TYPE)
                give back make_response(405, security_headers(hr_wrong_headers), "Method Not Allowed\n")
            else
                set hr_probe to resolve_static(hr_root, hr_check_path)
                if hr_probe.ok is yes then
                    set hr_wrong_headers to header_add([], "Allow", "GET, HEAD")
                    if hr_options.uploads is yes then
                        set hr_wrong_headers to header_set(hr_wrong_headers, "Allow", "GET, HEAD, POST, PUT")
                    end
                    set hr_wrong_headers to header_add(hr_wrong_headers, "Content-Type", TEXT_TYPE)
                    give back make_response(405, security_headers(hr_wrong_headers), "Method Not Allowed\n")
                end
                if hr_probe.status is 403 then
                    give back make_response(403, security_headers(header_add([], "Content-Type", TEXT_TYPE)), "Forbidden\n")
                end
                if hr_probe.status is 400 then
                    give back make_response(400, security_headers(header_add([], "Content-Type", TEXT_TYPE)), "Bad Request\n")
                end
            end
        end
        if length(hr_match.allowed) > 0 then
            set hr_headers to header_add([], "Allow", join(hr_match.allowed, ", "))
            set hr_headers to header_add(hr_headers, "Content-Type", TEXT_TYPE)
            give back make_response(405, security_headers(hr_headers), "Method Not Allowed\n")
        end
        give back make_response(404, security_headers(header_add([], "Content-Type", TEXT_TYPE)), "Not Found\n")
    end

    to process_request_limited(prl_raw, prl_router, prl_root, prl_max_body)
        set prl_parsed to parse_request_limited(prl_raw, prl_max_body)
        if prl_parsed.ok is no then
            if prl_parsed.need_more is yes then
                give back {ok: no, need_more: yes, consumed: 0, request: nothing, response: nothing, output: "", message: prl_parsed.message}
            end
            set prl_status to 400
            set prl_headers to header_add([], "Content-Type", TEXT_TYPE)
            if prl_parsed.header_oversized is yes then
                set prl_status to 431
                set prl_headers to header_set(prl_headers, "Connection", "close")
            else if prl_parsed.oversized is yes then
                set prl_status to 413
                set prl_headers to header_set(prl_headers, "Connection", "close")
            else if prl_parsed.message is "forbidden target" then
                set prl_status to 403
            end
            set prl_response to make_response(prl_status, prl_headers, reason_phrase(prl_status) + "\n")
            give back {ok: no, need_more: no, consumed: 0, request: nothing, response: prl_response, output: serialize_response(prl_response, "GET"), message: prl_parsed.message}
        end
        set prl_response to handle_request(prl_router, prl_parsed.request, prl_root)
        set prl_output to serialize_response(prl_response, prl_parsed.request.method)
        give back {ok: yes, need_more: no, consumed: prl_parsed.consumed, request: prl_parsed.request, response: prl_response, output: prl_output, message: ""}
    end

    to process_request(prc_raw, prc_router, prc_root)
        give back process_request_limited(prc_raw, prc_router, prc_root, DEFAULT_MAX_BODY_BYTES)
    end

    to serve_text_limited(stl_raw, stl_router, stl_root, stl_max_body)
        set stl_output to ""
        set stl_count to 0
        set stl_offset to 0
        set stl_errors to []
        while stl_offset < length(stl_raw)
            set stl_rest to slice_safe(stl_raw, stl_offset, length(stl_raw) - stl_offset)
            if trim(stl_rest) is "" then
                set stl_offset to length(stl_raw)
            else
                set stl_result to process_request_limited(stl_rest, stl_router, stl_root, stl_max_body)
                if stl_result.need_more is yes then
                    set stl_errors to push(stl_errors, stl_result.message)
                    set stl_offset to length(stl_raw)
                else
                    set stl_output to stl_output + stl_result.output
                    set stl_count to stl_count + 1
                    if stl_result.ok is no then
                        set stl_errors to push(stl_errors, stl_result.message)
                    end
                    if stl_result.consumed <= 0 then
                        set stl_offset to length(stl_raw)
                    else
                        set stl_offset to stl_offset + stl_result.consumed
                    end
                end
            end
        end
        give back {output: stl_output, count: stl_count, errors: stl_errors}
    end

    to serve_text(st_raw, st_router, st_root)
        give back serve_text_limited(st_raw, st_router, st_root, DEFAULT_MAX_BODY_BYTES)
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

    to line_stream_feed_limited(lsfl_buffer, lsfl_line, lsfl_router, lsfl_root, lsfl_max_body)
        set lsfl_next to lsfl_buffer
        if not is_text(lsfl_next) then
            set lsfl_next to ""
        end
        if is_text(lsfl_line) then
            set lsfl_next to lsfl_next + lsfl_line + "\n"
        end
        set lsfl_output to ""
        set lsfl_count to 0
        set lsfl_running to yes
        while lsfl_running is yes
            if trim(lsfl_next) is "" then
                set lsfl_next to ""
                set lsfl_running to no
            else
                set lsfl_result to process_request_limited(lsfl_next, lsfl_router, lsfl_root, lsfl_max_body)
                if lsfl_result.need_more is yes then
                    set lsfl_running to no
                else
                    set lsfl_output to lsfl_output + lsfl_result.output
                    set lsfl_count to lsfl_count + 1
                    if lsfl_result.consumed <= 0 then
                        set lsfl_next to ""
                        set lsfl_running to no
                    else
                        set lsfl_next to slice_safe(lsfl_next, lsfl_result.consumed, length(lsfl_next) - lsfl_result.consumed)
                    end
                end
            end
        end
        give back {buffer: lsfl_next, output: lsfl_output, count: lsfl_count}
    end

    to line_stream_feed(lsf_buffer, lsf_line, lsf_router, lsf_root)
        give back line_stream_feed_limited(lsf_buffer, lsf_line, lsf_router, lsf_root, DEFAULT_MAX_BODY_BYTES)
    end

    to serve_line_stream_capped(slsl_lines, slsl_router, slsl_root, slsl_max_body)
        set slsl_buffer to ""
        set slsl_output to ""
        set slsl_count to 0
        for each slsl_line in slsl_lines
            set slsl_feed to line_stream_feed_limited(slsl_buffer, slsl_line, slsl_router, slsl_root, slsl_max_body)
            set slsl_buffer to slsl_feed.buffer
            set slsl_output to slsl_output + slsl_feed.output
            set slsl_count to slsl_count + slsl_feed.count
        end
        if trim(slsl_buffer) is not "" then
            set slsl_final to process_request_limited(slsl_buffer, slsl_router, slsl_root, slsl_max_body)
            set slsl_output to slsl_output + slsl_final.output
            set slsl_count to slsl_count + 1
        end
        give back {output: slsl_output, count: slsl_count}
    end

    to serve_line_stream(sls_lines, sls_router, sls_root)
        give back serve_line_stream_capped(sls_lines, sls_router, sls_root, DEFAULT_MAX_BODY_BYTES)
    end

    to serve_stdio_limited(ssil_router, ssil_root, ssil_max_body)
        set ssil_buffer to ""
        set ssil_running to yes
        while ssil_running is yes
            set ssil_line to ""
            try
                set ssil_line to input()
            catch error
                set ssil_running to no
            end
            if ssil_running is yes then
                set ssil_feed to line_stream_feed_limited(ssil_buffer, ssil_line, ssil_router, ssil_root, ssil_max_body)
                set ssil_buffer to ssil_feed.buffer
                if ssil_feed.output is not "" then
                    console.log(ssil_feed.output)
                end
                if ssil_line is "" and trim(ssil_buffer) is "" and ssil_feed.count is 0 then
                    set ssil_running to no
                end
            end
        end
        if trim(ssil_buffer) is not "" then
            set ssil_final to process_request_limited(ssil_buffer, ssil_router, ssil_root, ssil_max_body)
            if ssil_final.output is not "" then
                console.log(ssil_final.output)
            end
        end
        give back nothing
    end

    // ---- persistent connections --------------------------------------------

    to serve_stdio(ssi_router, ssi_root)
        give back serve_stdio_limited(ssi_router, ssi_root, DEFAULT_MAX_BODY_BYTES)
    end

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
        set cf_body_limit to cf_conn.max_body_bytes
        if cf_conn.max_body_bytes is DEFAULT_MAX_BODY_BYTES then
            if is_record(cf_router) then
                if is_record(cf_router.options) then
                    set cf_router_options to normalize_server_options(cf_router.options)
                    if cf_router_options.uploads is yes then
                        set cf_body_limit to request_body_limit(cf_router_options)
                    end
                end
            end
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
                        if cf_length_hint > cf_body_limit then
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
                        set cf_parsed to parse_request_bounded(cf_conn.buffer, cf_body_limit, cf_conn.max_header_bytes)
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
                        else if byte_length(cf_parsed.request.body) > cf_body_limit then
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
        set us_lines to ["app-miniserve - single-binary static file server with directory listing, uploads, ranges and TLS", "", "Usage:", "  rb run src/app-miniserve.rb --request FILE [options]", "  rb run src/app-miniserve.rb --serve [--root DIR] [options]", "  rb run src/app-miniserve.rb --check-tls --tls-cert FILE --tls-key FILE", "  rb run src/app-miniserve.rb --help", "", "Options:", "  --request FILE        replay one raw HTTP request file and print the response", "  --root DIR            document root (default: . for --serve)", "  --serve               read HTTP requests from standard input and write responses", "  --keep-alive          use the persistent-connection pipeline for --serve", "  --max-requests N      close after N requests in --keep-alive mode (0 disables)", "  --listing             enable directory listings (default)", "  --no-listing          return 403 for directories without an index file", "  --upload              accept multipart and raw POST/PUT uploads", "  --no-upload           reject uploads (default)", "  --overwrite           allow uploads to replace existing files", "  --hidden              include dotfiles in directory listings", "  --max-upload-bytes N  upload size limit in bytes", "  --index NAME          directory index filename (default: index.html)", "  --tls                 request TLS (validated, then blocked by core)", "  --tls-cert FILE       PEM certificate chain for TLS configuration", "  --tls-key FILE        PEM private key for TLS configuration", "  --check-tls           validate the TLS certificate and key and print status", "  --idle-timeout SEC    rejected by --serve; use connection_advance with an explicit clock", "  --help                show this help", "", "Redblue has no TCP listener or TLS API, so --serve reads a request stream from", "stdin and --tls reports a [BLOCKED_BY_CORE] MINISERVE-TLS-001 result; see", "docs/ledger/app-miniserve.md for details."]
        give back join(us_lines, "\n")
    end

    to parse_server_options(pso_arguments, pso_start)
        set pso_root to nothing
        set pso_keep to no
        set pso_tls_requested to no
        set pso_options to default_server_options(0)
        set pso_max_requests to DEFAULT_MAX_REQUESTS
        set pso_i to pso_start
        while pso_i < length(pso_arguments)
            set pso_arg to pso_arguments[pso_i]
            if pso_arg is "--root" then
                if pso_i + 1 >= length(pso_arguments) then
                    give back {ok: no, message: "--root needs a directory."}
                end
                set pso_root to pso_arguments[pso_i + 1]
                set pso_i to pso_i + 2
            else if pso_arg is "--keep-alive" then
                set pso_keep to yes
                set pso_i to pso_i + 1
            else if pso_arg is "--listing" then
                set pso_options.listing to yes
                set pso_i to pso_i + 1
            else if pso_arg is "--no-listing" then
                set pso_options.listing to no
                set pso_i to pso_i + 1
            else if pso_arg is "--upload" then
                set pso_options.uploads to yes
                set pso_i to pso_i + 1
            else if pso_arg is "--no-upload" then
                set pso_options.uploads to no
                set pso_i to pso_i + 1
            else if pso_arg is "--overwrite" then
                set pso_options.overwrite to yes
                set pso_i to pso_i + 1
            else if pso_arg is "--hidden" then
                set pso_options.hidden to yes
                set pso_i to pso_i + 1
            else if pso_arg is "--tls" then
                set pso_tls_requested to yes
                set pso_options.tls to yes
                set pso_i to pso_i + 1
            else if pso_arg is "--tls-cert" then
                if pso_i + 1 >= length(pso_arguments) then
                    give back {ok: no, message: "--tls-cert needs a file path."}
                end
                set pso_options.tls_cert to pso_arguments[pso_i + 1]
                set pso_tls_requested to yes
                set pso_i to pso_i + 2
            else if pso_arg is "--tls-key" then
                if pso_i + 1 >= length(pso_arguments) then
                    give back {ok: no, message: "--tls-key needs a file path."}
                end
                set pso_options.tls_key to pso_arguments[pso_i + 1]
                set pso_tls_requested to yes
                set pso_i to pso_i + 2
            else if pso_arg is "--index" then
                if pso_i + 1 >= length(pso_arguments) then
                    give back {ok: no, message: "--index needs a file name."}
                end
                if trim(pso_arguments[pso_i + 1]) is "" then
                    give back {ok: no, message: "--index needs a non-empty file name."}
                end
                set pso_options.index to trim(pso_arguments[pso_i + 1])
                set pso_i to pso_i + 2
            else if pso_arg is "--max-upload-bytes" then
                if pso_i + 1 >= length(pso_arguments) then
                    give back {ok: no, message: "--max-upload-bytes needs a number."}
                end
                set pso_upload_limit to parse_int(pso_arguments[pso_i + 1])
                if pso_upload_limit is nothing then
                    give back {ok: no, message: "--max-upload-bytes needs a number."}
                end
                if pso_upload_limit <= 0 then
                    give back {ok: no, message: "--max-upload-bytes must be positive."}
                end
                set pso_options.max_upload_bytes to floor(pso_upload_limit)
                set pso_i to pso_i + 2
            else if pso_arg is "--max-requests" then
                if pso_i + 1 >= length(pso_arguments) then
                    give back {ok: no, message: "--max-requests needs a number."}
                end
                set pso_number to parse_int(pso_arguments[pso_i + 1])
                if pso_number is nothing then
                    give back {ok: no, message: "--max-requests needs a number."}
                end
                if pso_number < 0 then
                    give back {ok: no, message: "--max-requests must be non-negative."}
                end
                set pso_max_requests to floor(pso_number)
                set pso_i to pso_i + 2
            else if pso_arg is "--idle-timeout" then
                if pso_i + 1 >= length(pso_arguments) then
                    give back {ok: no, message: "--idle-timeout needs a number."}
                end
                set pso_timeout to parse_int(pso_arguments[pso_i + 1])
                if pso_timeout is nothing then
                    give back {ok: no, message: "--idle-timeout needs a number."}
                end
                if pso_timeout < 0 then
                    give back {ok: no, message: "--idle-timeout must be non-negative."}
                end
                give back {ok: no, message: "--idle-timeout is not applied by --serve; use connection_advance with an explicit clock."}
            else
                give back {ok: no, message: "unknown option: " + pso_arg}
            end
        end
        give back {
            ok: yes,
            message: "",
            root: pso_root,
            keep: pso_keep,
            tls_requested: pso_tls_requested,
            options: pso_options,
            max_requests: pso_max_requests
        }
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
        if rc_first is "--version" or rc_first is "version" then
            give back {ok: yes, output: SERVER_NAME + " " + SERVER_VERSION, message: ""}
        end
        if rc_first is "--check-tls" then
            set rc_parsed to parse_server_options(rc_arguments, 1)
            if rc_parsed.ok is no then
                give back {ok: no, output: "", message: rc_parsed.message}
            end
            set rc_tls to load_tls_config(rc_parsed.options.tls_cert, rc_parsed.options.tls_key)
            if rc_tls.ok is no then
                give back {ok: no, output: "", message: rc_tls.message}
            end
            give back {ok: yes, output: tls_status_text(rc_parsed.options.tls_cert, rc_parsed.options.tls_key), message: ""}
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
            set rc_parsed to parse_server_options(rc_arguments, 2)
            if rc_parsed.ok is no then
                give back {ok: no, output: "", message: rc_parsed.message}
            end
            if rc_parsed.tls_requested is yes then
                set rc_tls to load_tls_config(rc_parsed.options.tls_cert, rc_parsed.options.tls_key)
                if rc_tls.ok is no then
                    give back {ok: no, output: "", message: rc_tls.message}
                end
                set rc_capability to tls_capability(0)
                give back {ok: no, output: "", message: rc_capability.message + " [BLOCKED_BY_CORE] " + rc_capability.code}
            end
            set rc_result to process_request_limited(rc_read.text, server_router(rc_parsed.options), rc_parsed.root, request_body_limit(rc_parsed.options))
            if rc_result.need_more is yes then
                give back {ok: no, output: "", message: "incomplete request: " + rc_result.message}
            end
            give back {ok: yes, output: rc_result.output, message: ""}
        end
        if rc_first is "--serve" or rc_first is "serve" then
            set rc_parsed to parse_server_options(rc_arguments, 1)
            if rc_parsed.ok is no then
                give back {ok: no, output: "", message: rc_parsed.message}
            end
            if rc_parsed.tls_requested is yes then
                set rc_tls to load_tls_config(rc_parsed.options.tls_cert, rc_parsed.options.tls_key)
                if rc_tls.ok is no then
                    give back {ok: no, output: "", message: rc_tls.message}
                end
                set rc_capability to tls_capability(0)
                give back {ok: no, output: "", message: rc_capability.message + " [BLOCKED_BY_CORE] " + rc_capability.code}
            end
            set rc_root to rc_parsed.root
            if rc_root is nothing then
                set rc_root to "."
            end
            set rc_options to {
                max_requests: rc_parsed.max_requests,
                idle_timeout: DEFAULT_IDLE_TIMEOUT,
                max_body_bytes: request_body_limit(rc_parsed.options)
            }
            if rc_parsed.keep is yes then
                serve_stdio_connection(server_router(rc_parsed.options), rc_root, rc_options)
            else
                serve_stdio_limited(server_router(rc_parsed.options), rc_root, request_body_limit(rc_parsed.options))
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

AppMiniserve.main(sys.argv())
