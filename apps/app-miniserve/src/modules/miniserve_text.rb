module MiniServeText
    constant MST_CRLF to "\r\n"
    constant MST_TEXT_TYPE to "text/plain; charset=utf-8"
    constant MST_HTML_TYPE to "text/html; charset=utf-8"
    constant MST_JSON_TYPE to "application/json; charset=utf-8"
    constant MST_OCTET_TYPE to "application/octet-stream"
    constant MST_HEX_UPPER to "0123456789ABCDEF"

    to is_finite_safe_number(fs_value)
        if not is_number(fs_value) then
            give back no
        end
        if fs_value is not fs_value then
            give back no
        end
        if fs_value < -9007199254740991 or fs_value > 9007199254740991 then
            give back no
        end
        give back yes
    end

    to safe_floor(sf_value)
        if is_finite_safe_number(sf_value) is no then
            give back nothing
        end
        give back floor(sf_value)
    end

    to checked_integer(ci_value, ci_minimum, ci_maximum)
        if is_finite_safe_number(ci_value) is no then
            give back nothing
        end
        if floor(ci_value) is not ci_value then
            give back nothing
        end
        if ci_value < ci_minimum or ci_value > ci_maximum then
            give back nothing
        end
        if ci_value is 0 then
            give back 0
        end
        give back ci_value
    end

    to slice_safe(ts_value, ts_start, ts_count)
        if not is_text(ts_value) then
            give back ""
        end
        set ts_start_ok to safe_floor(ts_start)
        set ts_count_ok to safe_floor(ts_count)
        if ts_start_ok is nothing or ts_count_ok is nothing then
            give back ""
        end
        if ts_start_ok < 0 then
            set ts_start_ok to 0
        end
        if ts_start_ok > length(ts_value) then
            set ts_start_ok to length(ts_value)
        end
        if ts_count_ok < 0 then
            set ts_count_ok to 0
        end
        set ts_stop to ts_start_ok + ts_count_ok
        if ts_stop > length(ts_value) then
            set ts_stop to length(ts_value)
        end
        if ts_stop < ts_start_ok then
            set ts_stop to ts_start_ok
        end
        give back text.slice(ts_value, ts_start_ok, ts_stop - ts_start_ok)
    end

    to char_at(tc_value, tc_index)
        if not is_text(tc_value) then
            give back ""
        end
        set tc_index_ok to safe_floor(tc_index)
        if tc_index_ok is nothing then
            give back ""
        end
        if tc_index_ok < 0 or tc_index_ok >= length(tc_value) then
            give back ""
        end
        give back text.slice(tc_value, tc_index_ok, 1)
    end

    to byte_length(tb_value)
        if not is_text(tb_value) then
            give back 0
        end
        give back length(bytes_from_text(tb_value))
    end

    to bytes_of(tbo_value)
        if is_list(tbo_value) then
            give back tbo_value
        end
        if is_text(tbo_value) then
            give back bytes_from_text(tbo_value)
        end
        give back []
    end

    to take_bytes_checked(tbc_value, tbc_count)
        set tbc_bytes to bytes_of(tbc_value)
        set tbc_size to 0
        if is_number(tbc_count) then
            set tbc_size to floor(tbc_count)
        end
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
        if length(hn_clean) > 14 then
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
        if hn_value < 0 or hn_value > 9007199254740991 then
            give back nothing
        end
        give back hn_value
    end

    to parse_int(pi_text)
        if not is_text(pi_text) then
            give back nothing
        end
        set pi_clean to trim(pi_text)
        if pi_clean is "" then
            give back nothing
        end
        set pi_sign to 1
        set pi_start to 0
        if char_at(pi_clean, 0) is "-" then
            set pi_sign to -1
            set pi_start to 1
        else if char_at(pi_clean, 0) is "+" then
            set pi_start to 1
        end
        if pi_start >= length(pi_clean) then
            give back nothing
        end
        // Guard digit count and magnitude exactly like parse_uint so Range and
        // offset math never silently loses precision above 2^53 - 1.
        if length(pi_clean) - pi_start > 16 then
            give back nothing
        end
        set pi_value to 0
        set pi_i to pi_start
        while pi_i < length(pi_clean)
            set pi_digit to text.index_of("0123456789", char_at(pi_clean, pi_i))
            if pi_digit is nothing then
                give back nothing
            end
            set pi_value to pi_value * 10 + pi_digit
            set pi_i to pi_i + 1
        end
        if pi_value < 0 or pi_value > 9007199254740991 then
            give back nothing
        end
        give back pi_sign * pi_value
    end

    to parse_uint(pu_text)
        if not is_text(pu_text) then
            give back nothing
        end
        set pu_clean to trim(pu_text)
        if pu_clean is "" then
            give back nothing
        end
        if length(pu_clean) > 16 then
            give back nothing
        end
        set pu_value to 0
        set pu_i to 0
        while pu_i < length(pu_clean)
            set pu_digit to text.index_of("0123456789", char_at(pu_clean, pu_i))
            if pu_digit is nothing then
                give back nothing
            end
            set pu_value to pu_value * 10 + pu_digit
            set pu_i to pu_i + 1
        end
        if pu_value < 0 or pu_value > 9007199254740991 then
            give back nothing
        end
        give back pu_value
    end

    to percent_decode_checked(pd_text, pd_plus)
        if not is_text(pd_text) then
            give back {ok: yes, text: "", message: ""}
        end
        set pd_bytes to []
        set pd_i to 0
        while pd_i < length(pd_text)
            set pd_ch to char_at(pd_text, pd_i)
            if pd_ch is "%" then
                if pd_i + 2 >= length(pd_text) then
                    give back {ok: no, text: "", message: "invalid percent-encoding"}
                end
                set pd_hi to hex_value(char_at(pd_text, pd_i + 1))
                set pd_lo to hex_value(char_at(pd_text, pd_i + 2))
                if pd_hi is nothing or pd_lo is nothing then
                    give back {ok: no, text: "", message: "invalid percent-encoding"}
                end
                set pd_bytes to push(pd_bytes, pd_hi * 16 + pd_lo)
                set pd_i to pd_i + 3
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
            give back {ok: no, text: "", message: "invalid percent-encoding"}
        end
        give back {ok: yes, text: pd_decoded, message: ""}
    end

    to percent_decode(pd_text, pd_plus)
        // Fail closed: an invalid escape must never be echoed back to callers,
        // otherwise a caller could double-decode or confuse path validation.
        set pd_result to percent_decode_checked(pd_text, pd_plus)
        if pd_result.ok is yes then
            give back pd_result.text
        end
        give back ""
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

    to html_escape(he_text)
        if not is_text(he_text) then
            give back ""
        end
        set he_out to text.replace(he_text, "&", "&amp;")
        set he_out to text.replace(he_out, "<", "&lt;")
        set he_out to text.replace(he_out, ">", "&gt;")
        set he_out to text.replace(he_out, "\"", "&quot;")
        set he_out to text.replace(he_out, "'", "&#39;")
        give back he_out
    end

    to is_url_unreserved(ur_char)
        if text.index_of("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-._~/", ur_char) is nothing then
            give back no
        end
        give back yes
    end

    to url_escape_path(ue_text)
        if not is_text(ue_text) then
            give back ""
        end
        set ue_out to ""
        for each ue_byte in bytes_from_text(ue_text)
            if ue_byte >= 0 and ue_byte <= 127 then
                set ue_char to bytes_text([ue_byte])
                if is_url_unreserved(ue_char) is yes then
                    set ue_out to ue_out + ue_char
                else
                    set ue_out to ue_out + "%" + char_at(MST_HEX_UPPER, floor(ue_byte / 16)) + char_at(MST_HEX_UPPER, ue_byte % 16)
                end
            else
                set ue_out to ue_out + "%" + char_at(MST_HEX_UPPER, floor(ue_byte / 16)) + char_at(MST_HEX_UPPER, ue_byte % 16)
            end
        end
        give back ue_out
    end

    to url_escape_query(ueq_text)
        if not is_text(ueq_text) then
            give back ""
        end
        set ueq_safe to "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-._~!$&'()*+,;=:@/?%"
        set ueq_out to ""
        for each ueq_byte in bytes_from_text(ueq_text)
            if ueq_byte >= 0 and ueq_byte <= 127 then
                set ueq_char to bytes_text([ueq_byte])
                if text.index_of(ueq_safe, ueq_char) is not nothing then
                    set ueq_out to ueq_out + ueq_char
                else
                    set ueq_out to ueq_out + "%" + char_at(MST_HEX_UPPER, floor(ueq_byte / 16)) + char_at(MST_HEX_UPPER, ueq_byte % 16)
                end
            else
                set ueq_out to ueq_out + "%" + char_at(MST_HEX_UPPER, floor(ueq_byte / 16)) + char_at(MST_HEX_UPPER, ueq_byte % 16)
            end
        end
        give back ueq_out
    end

    to format_size(fs_bytes)
        if is_finite_safe_number(fs_bytes) is no then
            give back "-"
        end
        if fs_bytes < 0 then
            give back "-"
        end
        if fs_bytes < 1024 then
            give back to_text(floor(fs_bytes)) + " B"
        end
        if fs_bytes < 1048576 then
            give back to_text(floor(fs_bytes / 102.4) / 10) + " KiB"
        end
        if fs_bytes < 1073741824 then
            give back to_text(floor(fs_bytes / 104857.6) / 10) + " MiB"
        end
        give back to_text(floor(fs_bytes / 107374182.4) / 10) + " GiB"
    end

    export all
end
