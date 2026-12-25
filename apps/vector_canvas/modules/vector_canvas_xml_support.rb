// Strict structural XML checker used by the vector_canvas tests. It rejects
// malformed markup, raw markup characters inside attributes/text, unknown or
// malformed entities, duplicate attributes, unbalanced tags, and multiple
// roots, and exposes decoded text/attribute values so escaping assertions are
// validated through structure instead of raw substrings.
module VectorCanvasXmlSupport

    constant MAX_XML_CHECK_CHARS to 1048576
    constant MAX_XML_CHECK_BYTES to 1048576

    to xc_text_within_budget(value)
        if not is_text(value) then
            give back no
        end
        if length(value) > MAX_XML_CHECK_CHARS then
            give back no
        end
        set xcb_n to length(value)
        set xcb_off to 0
        set xcb_used to 0
        while xcb_off < xcb_n
            set xcb_take to 4096
            if xcb_off + xcb_take > xcb_n then
                set xcb_take to xcb_n - xcb_off
            end
            set xcb_chunk to text.slice(value, xcb_off, xcb_take)
            set xcb_bytes to []
            try
                set xcb_bytes to bytes.from_text(xcb_chunk)
            catch xcb_encode_error
                give back no
            end
            set xcb_used to xcb_used + length(xcb_bytes)
            if xcb_used > MAX_XML_CHECK_BYTES then
                give back no
            end
            set xcb_off to xcb_off + xcb_take
        end
        give back yes
    end

    to xc_name_char(ch)
        if not is_text(ch) or length(ch) is not 1 then
            give back no
        end
        if text.index_of("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_-.:", ch) is nothing then
            give back no
        end
        give back yes
    end

    to xc_name_start_char(ch)
        if not is_text(ch) or length(ch) is not 1 then
            give back no
        end
        if text.index_of("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ_:", ch) is nothing then
            give back no
        end
        give back yes
    end

    to xc_valid_name(name)
        if not is_text(name) or name is "" then
            give back no
        end
        if xc_name_start_char(text.slice(name, 0, 1)) is no then
            give back no
        end
        set xi to 1
        while xi < length(name)
            if xc_name_char(text.slice(name, xi, 1)) is no then
                give back no
            end
            set xi to xi + 1
        end
        give back yes
    end

    to xc_read_name(text_value, start_index)
        set xri to start_index
        while xri < length(text_value)
            if xc_name_char(text.slice(text_value, xri, 1)) is no then
                break
            end
            set xri to xri + 1
        end
        give back {name: text.slice(text_value, start_index, xri - start_index), next: xri}
    end

    to xc_skip_ws(text_value, start_index)
        set xsi to start_index
        while xsi < length(text_value)
            set xsch to text.slice(text_value, xsi, 1)
            if xsch is " " or xsch is "\t" or xsch is "\r" or xsch is "\n" then
                set xsi to xsi + 1
            else
                break
            end
        end
        give back xsi
    end

    to xc_hex_value(ch)
        set xh_idx to text.index_of("0123456789abcdef", lowercase(ch))
        if xh_idx is nothing then
            give back -1
        end
        give back xh_idx
    end

    // XML 1.0 character validity plus the application's full noncharacter and
    // control exclusion set (C0, DEL, C1, surrogates, FDD0-FDEF and every
    // plane's FFFE/FFFF).
    to xc_xml_codepoint_valid(cp)
        if not is_number(cp) then
            give back no
        end
        if cp is 9 or cp is 10 or cp is 13 then
            give back yes
        end
        if cp < 32 then
            give back no
        end
        if cp >= 127 and cp <= 159 then
            give back no
        end
        if cp >= 55296 and cp <= 57343 then
            give back no
        end
        if cp > 1114111 then
            give back no
        end
        if cp >= 64976 and cp <= 65007 then
            give back no
        end
        set xv_low to cp % 65536
        if xv_low is 65534 or xv_low is 65535 then
            give back no
        end
        give back yes
    end

    to xc_codepoint_of_char(ch)
        if not is_text(ch) or length(ch) is not 1 then
            give back -1
        end
        set xcp_raw to []
        try
            set xcp_raw to bytes.from_text(to_text(ch))
        catch xcp_encode_error
            give back -1
        end
        set xcp_n to length(xcp_raw)
        if xcp_n < 1 or xcp_n > 4 then
            give back -1
        end
        set xcp_b0 to xcp_raw[0]
        if xcp_n is 1 then
            if xcp_b0 <= 127 then
                give back xcp_b0
            end
            give back -1
        end
        set xcp_i to 1
        while xcp_i < xcp_n
            if xcp_raw[xcp_i] < 128 or xcp_raw[xcp_i] > 191 then
                give back -1
            end
            set xcp_i to xcp_i + 1
        end
        if xcp_n is 2 then
            if xcp_b0 < 194 or xcp_b0 > 223 then
                give back -1
            end
            give back (xcp_b0 % 32) * 64 + (xcp_raw[1] % 64)
        end
        if xcp_n is 3 then
            if xcp_b0 < 224 or xcp_b0 > 239 then
                give back -1
            end
            set xcp_cp to (xcp_b0 % 16) * 4096 + (xcp_raw[1] % 64) * 64 + (xcp_raw[2] % 64)
            if xcp_cp < 2048 or (xcp_cp >= 55296 and xcp_cp <= 57343) then
                give back -1
            end
            give back xcp_cp
        end
        if xcp_b0 < 240 or xcp_b0 > 244 then
            give back -1
        end
        set xcp_cp to (xcp_b0 % 8) * 262144 + (xcp_raw[1] % 64) * 4096 + (xcp_raw[2] % 64) * 64 + (xcp_raw[3] % 64)
        if xcp_cp < 65536 or xcp_cp > 1114111 then
            give back -1
        end
        give back xcp_cp
    end

    to xc_text_chars_valid(raw)
        if not is_text(raw) then
            give back no
        end
        set xcv_i to 0
        while xcv_i < length(raw)
            set xcv_ch to text.slice(raw, xcv_i, 1)
            set xcv_cp to xc_codepoint_of_char(xcv_ch)
            if xcv_cp < 0 or xc_xml_codepoint_valid(xcv_cp) is no then
                give back no
            end
            set xcv_i to xcv_i + 1
        end
        give back yes
    end

    to xc_encode_codepoint(cp)
        if not is_number(cp) or cp < 0 or cp > 1114111 then
            give back nothing
        end
        if xc_xml_codepoint_valid(cp) is no then
            give back nothing
        end
        set xe_bytes to []
        if cp <= 127 then
            append("xe_bytes", cp)
        else if cp <= 2047 then
            append("xe_bytes", 192 + floor(cp / 64))
            append("xe_bytes", 128 + cp % 64)
        else if cp <= 65535 then
            append("xe_bytes", 224 + floor(cp / 4096))
            append("xe_bytes", 128 + floor((cp % 4096) / 64))
            append("xe_bytes", 128 + cp % 64)
        else
            append("xe_bytes", 240 + floor(cp / 262144))
            append("xe_bytes", 128 + floor((cp % 262144) / 4096))
            append("xe_bytes", 128 + floor((cp % 4096) / 64))
            append("xe_bytes", 128 + cp % 64)
        end
        try
            give back bytes.text(xe_bytes)
        catch xe_encode_error
            give back nothing
        end
    end

    to xc_decode_entities(raw)
        if not is_text(raw) then
            give back {ok: no, text: "", error: "non-text XML payload"}
        end
        set xd_out to []
        set xd_i to 0
        while xd_i < length(raw)
            set xd_ch to text.slice(raw, xd_i, 1)
            if xd_ch is "<" then
                give back {ok: no, text: "", error: "raw '<' in XML text or attribute"}
            else if xd_ch is "&" then
                set xd_rest to text.slice(raw, xd_i, length(raw) - xd_i)
                set xd_semi to text.index_of(xd_rest, ";")
                if xd_semi is nothing then
                    give back {ok: no, text: "", error: "unterminated XML entity"}
                end
                set xd_entity to text.slice(raw, xd_i + 1, xd_semi - 1)
                if xd_entity is "amp" then
                    append("xd_out", "&")
                else if xd_entity is "lt" then
                    append("xd_out", "<")
                else if xd_entity is "gt" then
                    append("xd_out", ">")
                else if xd_entity is "quot" then
                    append("xd_out", "\"")
                else if xd_entity is "apos" then
                    append("xd_out", "'")
                else if starts_with(xd_entity, "#x") is yes or starts_with(xd_entity, "#X") is yes then
                    if length(xd_entity) <= 2 then
                        give back {ok: no, text: "", error: "empty hex XML entity"}
                    end
                    set xd_code to 0
                    set xd_k to 2
                    while xd_k < length(xd_entity)
                        set xd_digit to xc_hex_value(text.slice(xd_entity, xd_k, 1))
                        if xd_digit < 0 then
                            give back {ok: no, text: "", error: "bad hex XML entity"}
                        end
                        set xd_code to xd_code * 16 + xd_digit
                        set xd_k to xd_k + 1
                    end
                    set xd_decoded to xc_encode_codepoint(xd_code)
                    if xd_decoded is nothing then
                        give back {ok: no, text: "", error: "invalid XML codepoint"}
                    end
                    append("xd_out", xd_decoded)
                else if starts_with(xd_entity, "#") is yes then
                    if length(xd_entity) <= 1 then
                        give back {ok: no, text: "", error: "empty decimal XML entity"}
                    end
                    set xd_code to 0
                    set xd_k to 1
                    while xd_k < length(xd_entity)
                        set xd_dch to text.slice(xd_entity, xd_k, 1)
                        set xd_didx to text.index_of("0123456789", xd_dch)
                        if xd_didx is nothing then
                            give back {ok: no, text: "", error: "bad decimal XML entity"}
                        end
                        set xd_code to xd_code * 10 + xd_didx
                        set xd_k to xd_k + 1
                    end
                    set xd_decoded to xc_encode_codepoint(xd_code)
                    if xd_decoded is nothing then
                        give back {ok: no, text: "", error: "invalid XML codepoint"}
                    end
                    append("xd_out", xd_decoded)
                else
                    give back {ok: no, text: "", error: "unknown XML entity"}
                end
                set xd_i to xd_i + xd_semi + 1
            else
                set xd_cp to xc_codepoint_of_char(xd_ch)
                if xd_cp < 0 or xc_xml_codepoint_valid(xd_cp) is no then
                    give back {ok: no, text: "", error: "invalid XML character"}
                end
                append("xd_out", xd_ch)
                set xd_i to xd_i + 1
            end
        end
        give back {ok: yes, text: text.join(xd_out, ""), error: ""}
    end

    to xc_has_attr(attrs, element, name, value)
        for each xa_pair in attrs
            if is_record(xa_pair) and xa_pair.element is element and xa_pair.name is name and xa_pair.value is value then
                give back yes
            end
        end
        give back no
    end

    to check(markup)
        if not is_text(markup) or markup is "" then
            give back {ok: no, error: "empty markup", root: "", texts: [], attrs: []}
        end
        if xc_text_within_budget(markup) is no then
            give back {ok: no, error: "markup exceeds size limit", root: "", texts: [], attrs: []}
        end
        set xc_n to length(markup)
        if starts_with(markup, "<?xml version=\"1.0\" encoding=\"UTF-8\"?>") is no then
            give back {ok: no, error: "missing or malformed XML declaration", root: "", texts: [], attrs: []}
        end
        set xc_i to 38
        set xc_stack to []
        set xc_root to ""
        set xc_roots to 0
        set xc_texts to []
        set xc_attrs to []
        while xc_i < xc_n
            set xc_ch to text.slice(markup, xc_i, 1)
            if xc_ch is "<" then
                set xc_rest to text.slice(markup, xc_i, xc_n - xc_i)
                if starts_with(xc_rest, "<!--") is yes then
                    set xc_close to text.index_of(text.slice(markup, xc_i + 4, xc_n - xc_i - 4), "-->")
                    if xc_close is nothing then
                        give back {ok: no, error: "unterminated comment", root: xc_root, texts: xc_texts, attrs: xc_attrs}
                    end
                    set xc_comment to text.slice(markup, xc_i + 4, xc_close)
                    if contains(xc_comment, "--") is yes or ends_with(xc_comment, "-") is yes then
                        give back {ok: no, error: "malformed XML comment", root: xc_root, texts: xc_texts, attrs: xc_attrs}
                    end
                    if xc_text_chars_valid(xc_comment) is no then
                        give back {ok: no, error: "invalid XML character in comment", root: xc_root, texts: xc_texts, attrs: xc_attrs}
                    end
                    set xc_i to xc_i + 4 + xc_close + 3
                else if starts_with(xc_rest, "<![CDATA[") is yes then
                    set xc_close to text.index_of(text.slice(markup, xc_i + 9, xc_n - xc_i - 9), "]]>")
                    if xc_close is nothing then
                        give back {ok: no, error: "unterminated CDATA", root: xc_root, texts: xc_texts, attrs: xc_attrs}
                    end
                    if length(xc_stack) is 0 then
                        give back {ok: no, error: "CDATA outside root", root: xc_root, texts: xc_texts, attrs: xc_attrs}
                    end
                    set xc_cdata to text.slice(markup, xc_i + 9, xc_close)
                    if xc_text_chars_valid(xc_cdata) is no then
                        give back {ok: no, error: "invalid XML character in CDATA", root: xc_root, texts: xc_texts, attrs: xc_attrs}
                    end
                    append("xc_texts", xc_cdata)
                    set xc_i to xc_i + 9 + xc_close + 3
                else if starts_with(xc_rest, "<?") is yes then
                    set xc_close to text.index_of(text.slice(markup, xc_i + 2, xc_n - xc_i - 2), "?>")
                    if xc_close is nothing then
                        give back {ok: no, error: "unterminated processing instruction", root: xc_root, texts: xc_texts, attrs: xc_attrs}
                    end
                    set xc_pi_inner to text.slice(markup, xc_i + 2, xc_close)
                    if xc_text_chars_valid(xc_pi_inner) is no then
                        give back {ok: no, error: "invalid XML character in processing instruction", root: xc_root, texts: xc_texts, attrs: xc_attrs}
                    end
                    set xc_pi_name_res to xc_read_name(xc_pi_inner, 0)
                    set xc_pi_name to xc_pi_name_res.name
                    if xc_valid_name(xc_pi_name) is no then
                        give back {ok: no, error: "invalid processing instruction target", root: xc_root, texts: xc_texts, attrs: xc_attrs}
                    end
                    if lowercase(xc_pi_name) is "xml" then
                        give back {ok: no, error: "misplaced XML declaration", root: xc_root, texts: xc_texts, attrs: xc_attrs}
                    end
                    if xc_pi_name_res.next < length(xc_pi_inner) then
                        set xc_pi_sep to text.slice(xc_pi_inner, xc_pi_name_res.next, 1)
                        if xc_pi_sep is not " " and xc_pi_sep is not "\t" and xc_pi_sep is not "\r" and xc_pi_sep is not "\n" then
                            give back {ok: no, error: "malformed processing instruction", root: xc_root, texts: xc_texts, attrs: xc_attrs}
                        end
                    end
                    set xc_i to xc_i + 2 + xc_close + 2
                else if starts_with(xc_rest, "</") is yes then
                    set xc_name_res to xc_read_name(markup, xc_i + 2)
                    set xc_name to xc_name_res.name
                    if xc_valid_name(xc_name) is no then
                        give back {ok: no, error: "invalid closing tag name", root: xc_root, texts: xc_texts, attrs: xc_attrs}
                    end
                    set xc_j to xc_skip_ws(markup, xc_name_res.next)
                    if text.slice(markup, xc_j, 1) is not ">" then
                        give back {ok: no, error: "malformed closing tag", root: xc_root, texts: xc_texts, attrs: xc_attrs}
                    end
                    if length(xc_stack) is 0 then
                        give back {ok: no, error: "closing tag without open element", root: xc_root, texts: xc_texts, attrs: xc_attrs}
                    end
                    if xc_stack[length(xc_stack) - 1] is not xc_name then
                        give back {ok: no, error: "mismatched closing tag " + xc_name + " expected " + xc_stack[length(xc_stack) - 1], root: xc_root, texts: xc_texts, attrs: xc_attrs}
                    end
                    set xc_stack to take(xc_stack, length(xc_stack) - 1)
                    set xc_i to xc_j + 1
                else
                    set xc_name_res to xc_read_name(markup, xc_i + 1)
                    set xc_name to xc_name_res.name
                    if xc_valid_name(xc_name) is no then
                        give back {ok: no, error: "invalid element name", root: xc_root, texts: xc_texts, attrs: xc_attrs}
                    end
                    set xc_j to xc_name_res.next
                    set xc_attr_names to []
                    set xc_self_close to no
                    set xc_tag_done to no
                    while xc_tag_done is no
                        set xc_j to xc_skip_ws(markup, xc_j)
                        set xc_tok to text.slice(markup, xc_j, 1)
                        if xc_tok is ">" then
                            set xc_tag_done to yes
                            set xc_j to xc_j + 1
                        else if xc_tok is "/" then
                            if text.slice(markup, xc_j, 2) is not "/>" then
                                give back {ok: no, error: "malformed self-closing tag", root: xc_root, texts: xc_texts, attrs: xc_attrs}
                            end
                            set xc_self_close to yes
                            set xc_tag_done to yes
                            set xc_j to xc_j + 2
                        else
                            set xc_attr_res to xc_read_name(markup, xc_j)
                            set xc_attr_name to xc_attr_res.name
                            if xc_valid_name(xc_attr_name) is no then
                                give back {ok: no, error: "invalid attribute name", root: xc_root, texts: xc_texts, attrs: xc_attrs}
                            end
                            if contains(xc_attr_names, xc_attr_name) is yes then
                                give back {ok: no, error: "duplicate attribute", root: xc_root, texts: xc_texts, attrs: xc_attrs}
                            end
                            append("xc_attr_names", xc_attr_name)
                            set xc_j to xc_skip_ws(markup, xc_attr_res.next)
                            if text.slice(markup, xc_j, 1) is not "=" then
                                give back {ok: no, error: "attribute missing '='", root: xc_root, texts: xc_texts, attrs: xc_attrs}
                            end
                            set xc_j to xc_skip_ws(markup, xc_j + 1)
                            set xc_quote to text.slice(markup, xc_j, 1)
                            if xc_quote is not "\"" and xc_quote is not "'" then
                                give back {ok: no, error: "unquoted attribute value", root: xc_root, texts: xc_texts, attrs: xc_attrs}
                            end
                            set xc_val_start to xc_j + 1
                            set xc_val_end_rel to text.index_of(text.slice(markup, xc_val_start, xc_n - xc_val_start), xc_quote)
                            if xc_val_end_rel is nothing then
                                give back {ok: no, error: "unterminated attribute value", root: xc_root, texts: xc_texts, attrs: xc_attrs}
                            end
                            set xc_raw_val to text.slice(markup, xc_val_start, xc_val_end_rel)
                            if contains(xc_raw_val, "<") is yes then
                                give back {ok: no, error: "raw '<' in attribute value", root: xc_root, texts: xc_texts, attrs: xc_attrs}
                            end
                            set xc_decoded_val to xc_decode_entities(xc_raw_val)
                            if xc_decoded_val.ok is no then
                                give back {ok: no, error: xc_decoded_val.error, root: xc_root, texts: xc_texts, attrs: xc_attrs}
                            end
                            append("xc_attrs", {name: xc_attr_name, value: xc_decoded_val.text, element: xc_name})
                            set xc_j to xc_val_start + xc_val_end_rel + 1
                        end
                    end
                    if length(xc_stack) is 0 then
                        set xc_roots to xc_roots + 1
                        if xc_roots > 1 then
                            give back {ok: no, error: "multiple root elements", root: xc_root, texts: xc_texts, attrs: xc_attrs}
                        end
                        set xc_root to xc_name
                    end
                    if xc_self_close is no then
                        set xc_stack to push(xc_stack, xc_name)
                    end
                    set xc_i to xc_j
                end
            else
                set xc_next_lt to text.index_of(text.slice(markup, xc_i, xc_n - xc_i), "<")
                if xc_next_lt is nothing then
                    set xc_raw_text to text.slice(markup, xc_i, xc_n - xc_i)
                    set xc_i to xc_n
                else
                    set xc_raw_text to text.slice(markup, xc_i, xc_next_lt)
                    set xc_i to xc_i + xc_next_lt
                end
                if contains(xc_raw_text, "]]>") is yes then
                    give back {ok: no, error: "raw ']]>' in XML character data", root: xc_root, texts: xc_texts, attrs: xc_attrs}
                end
                set xc_decoded_text to xc_decode_entities(xc_raw_text)
                if xc_decoded_text.ok is no then
                    give back {ok: no, error: xc_decoded_text.error, root: xc_root, texts: xc_texts, attrs: xc_attrs}
                end
                if length(xc_stack) is 0 then
                    if trim(xc_raw_text) is not "" then
                        give back {ok: no, error: "text outside root element", root: xc_root, texts: xc_texts, attrs: xc_attrs}
                    end
                else
                    if xc_decoded_text.text is not "" then
                        append("xc_texts", xc_decoded_text.text)
                    end
                end
            end
        end
        if length(xc_stack) is not 0 then
            give back {ok: no, error: "unclosed element", root: xc_root, texts: xc_texts, attrs: xc_attrs}
        end
        if xc_roots is not 1 then
            give back {ok: no, error: "missing root element", root: xc_root, texts: xc_texts, attrs: xc_attrs}
        end
        give back {ok: yes, error: "", root: xc_root, texts: xc_texts, attrs: xc_attrs}
    end

end
