// app-yq: XML reader and writer.
//
// XML is projected onto the same document model as YAML and JSON. Attributes
// become "+@name" fields, mixed text becomes a "+content" field, and repeated
// child elements become lists. The reader rejects malformed markup, mismatched
// closing tags, invalid entities, and excessive nesting with line diagnostics.
import yq_yaml

module YqXml
    constant XX_MAX_DEPTH to 128

    to xx_char(xc_text, xc_i)
        if not is_text(xc_text) then
            give back ""
        end
        if xc_i < 0 or xc_i >= length(xc_text) then
            give back ""
        end
        give back text.slice(xc_text, xc_i, 1)
    end

    to xx_starts(xs_text, xs_i, xs_pat)
        if not is_text(xs_text) or not is_text(xs_pat) then
            give back no
        end
        if xs_i < 0 or xs_i + length(xs_pat) > length(xs_text) then
            give back no
        end
        give back text.slice(xs_text, xs_i, length(xs_pat)) is xs_pat
    end

    to xx_location(xl_text, xl_index)
        set xl_line to 1
        set xl_column to 1
        set xl_i to 0
        if xl_index > length(xl_text) then
            set xl_index to length(xl_text)
        end
        while xl_i < xl_index
            if text.slice(xl_text, xl_i, 1) is "\n" then
                set xl_line to xl_line + 1
                set xl_column to 1
            else
                set xl_column to xl_column + 1
            end
            set xl_i to xl_i + 1
        end
        give back {line: xl_line, column: xl_column}
    end

    to xx_error(xe_text, xe_at, xe_message)
        set xe_loc to xx_location(xe_text, xe_at)
        give back {ok: no, value: nothing, next: xe_at, message: xe_message, line: xe_loc.line, column: xe_loc.column}
    end

    to xx_skip_space(xs_text, xs_i)
        set xs_j to xs_i
        while xs_j < length(xs_text)
            set xs_ch to xx_char(xs_text, xs_j)
            if xs_ch is " " or xs_ch is "\t" or xs_ch is "\r" or xs_ch is "\n" then
                set xs_j to xs_j + 1
            else
                break
            end
        end
        give back xs_j
    end

    to xx_is_name_char(xn_ch)
        if not is_text(xn_ch) or length(xn_ch) is not 1 then
            give back no
        end
        if text.contains("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_-.:", xn_ch) then
            give back yes
        end
        give back no
    end

    to xx_read_name(xr_text, xr_i)
        set xr_j to xr_i
        while xr_j < length(xr_text) and xx_is_name_char(xx_char(xr_text, xr_j)) is yes
            set xr_j to xr_j + 1
        end
        give back {ok: yes, name: text.slice(xr_text, xr_i, xr_j - xr_i), next: xr_j, message: ""}
    end

    to xx_hex_digit(xh_text)
        set xh_v to text.index_of("0123456789abcdef", text.lowercase(xh_text))
        if xh_v is nothing then
            give back -1
        end
        give back xh_v
    end

    to xx_decode_entities(xd_text, xd_offset)
        import yq_xml
        import yq_yaml
        set xd_out to ""
        set xd_i to 0
        while xd_i < length(xd_text)
            set xd_ch to text.slice(xd_text, xd_i, 1)
            if xd_ch is "&" then
                set xd_end to text.index_of(text.slice(xd_text, xd_i, length(xd_text) - xd_i), ";")
                if xd_end is nothing then
                    give back {ok: no, text: "", next: xd_i, message: "unterminated XML entity"}
                end
                set xd_entity to text.slice(xd_text, xd_i + 1, xd_end - 1)
                if xd_entity is "amp" then
                    set xd_out to xd_out + "&"
                else if xd_entity is "lt" then
                    set xd_out to xd_out + "<"
                else if xd_entity is "gt" then
                    set xd_out to xd_out + ">"
                else if xd_entity is "quot" then
                    set xd_out to xd_out + "\""
                else if xd_entity is "apos" then
                    set xd_out to xd_out + "'"
                else if text.starts_with(xd_entity, "#x") is yes or text.starts_with(xd_entity, "#X") is yes then
                    set xd_code to 0
                    set xd_ok to yes
                    set xd_k to 2
                    while xd_k < length(xd_entity)
                        set xd_digit to yq_xml.xx_hex_digit(text.slice(xd_entity, xd_k, 1))
                        if xd_digit < 0 then
                            set xd_ok to no
                        else
                            set xd_code to xd_code * 16 + xd_digit
                        end
                        set xd_k to xd_k + 1
                    end
                    if xd_ok is no then
                        give back {ok: no, text: "", next: xd_i, message: "invalid numeric XML entity &" + xd_entity + ";"}
                    end
                    set xd_out to xd_out + yq_yaml.yy_utf8_text(xd_code)
                else if text.starts_with(xd_entity, "#") is yes then
                    set xd_code to 0
                    set xd_ok to yes
                    set xd_k to 1
                    while xd_k < length(xd_entity)
                        set xd_chd to text.slice(xd_entity, xd_k, 1)
                        if text.index_of("0123456789", xd_chd) is nothing then
                            set xd_ok to no
                        else
                            set xd_code to xd_code * 10 + to_number(xd_chd)
                        end
                        set xd_k to xd_k + 1
                    end
                    if xd_ok is no then
                        give back {ok: no, text: "", next: xd_i, message: "invalid numeric XML entity &" + xd_entity + ";"}
                    end
                    set xd_out to xd_out + yq_yaml.yy_utf8_text(xd_code)
                else
                    give back {ok: no, text: "", next: xd_i, message: "unknown XML entity &" + xd_entity + ";"}
                end
                set xd_i to xd_i + xd_end + 1
            else
                set xd_out to xd_out + xd_ch
                set xd_i to xd_i + 1
            end
        end
        give back {ok: yes, text: xd_out, next: xd_i, message: ""}
    end

    set xx_frames to []

    to xx_drop_last(xdl_items)
        import yq_xml
        set xdl_out to []
        set xdl_i to 0
        while xdl_i < length(xdl_items) - 1
            set xdl_out to push(xdl_out, xdl_items[xdl_i])
            set xdl_i to xdl_i + 1
        end
        give back xdl_out
    end

    to xx_push(xp_frame)
        import yq_xml
        set xx_frames to push(xx_frames, xp_frame)
        give back nothing
    end

    to xx_pop()
        import yq_xml
        if length(xx_frames) is 0 then
            give back {}
        end
        set xpop_frame to xx_frames[length(xx_frames) - 1]
        set xx_frames to yq_xml.xx_drop_last(xx_frames)
        give back xpop_frame
    end

    to xx_skip_markup(xm_text, xm_i, xm_open, xm_close)
        if xx_starts(xm_text, xm_i, xm_open) is no then
            give back {ok: no, next: xm_i, message: "expected " + xm_open}
        end
        set xm_end to text.index_of(text.slice(xm_text, xm_i + length(xm_open), length(xm_text) - xm_i - length(xm_open)), xm_close)
        if xm_end is nothing then
            give back {ok: no, next: xm_i, message: "unterminated " + xm_open}
        end
        give back {ok: yes, next: xm_i + length(xm_open) + xm_end + length(xm_close), message: ""}
    end

    to xx_parse_element(xe_text, xe_i, xe_depth)
        import yq_xml
        if xe_depth > XX_MAX_DEPTH then
            give back yq_xml.xx_error(xe_text, xe_i, "XML nesting exceeds " + to_text(XX_MAX_DEPTH))
        end
        set xe_start to xe_i
        if xx_char(xe_text, xe_i) is not "<" then
            give back xx_error(xe_text, xe_i, "expected '<' to start an element")
        end
        set xe_i to xe_i + 1
        set xe_name_res to yq_xml.xx_read_name(xe_text, xe_i)
        set xe_name to xe_name_res.name
        if xe_name is "" then
            give back xx_error(xe_text, xe_i, "expected an element name")
        end
        set xe_i to xe_name_res.next
        set xe_out to {}
        set xe_has_attrs to no
        set xe_self to no
        set xe_go to yes
        while xe_go is yes
            set xe_i to yq_xml.xx_skip_space(xe_text, xe_i)
            set xe_ch to xx_char(xe_text, xe_i)
            if xe_ch is "/" then
                if xx_char(xe_text, xe_i + 1) is not ">" then
                    give back xx_error(xe_text, xe_i, "expected '/>' to close <" + xe_name + ">")
                end
                set xe_i to xe_i + 2
                set xe_self to yes
                set xe_go to no
            else if xe_ch is ">" then
                set xe_i to xe_i + 1
                set xe_go to no
            else if xe_ch is "" then
                give back xx_error(xe_text, xe_i, "unterminated start tag <" + xe_name + ">")
            else
                set xe_attr_res to yq_xml.xx_read_name(xe_text, xe_i)
                set xe_attr to xe_attr_res.name
                if xe_attr is "" then
                    give back xx_error(xe_text, xe_i, "expected an attribute name in <" + xe_name + ">")
                end
                set xe_i to yq_xml.xx_skip_space(xe_text, xe_attr_res.next)
                if xx_char(xe_text, xe_i) is not "=" then
                    give back xx_error(xe_text, xe_i, "expected '=' after attribute " + xe_attr)
                end
                set xe_i to yq_xml.xx_skip_space(xe_text, xe_i + 1)
                set xe_quote to xx_char(xe_text, xe_i)
                if xe_quote is not "\"" and xe_quote is not "'" then
                    give back xx_error(xe_text, xe_i, "expected a quoted value for attribute " + xe_attr)
                end
                set xe_i to xe_i + 1
                set xe_val_end to text.index_of(text.slice(xe_text, xe_i, length(xe_text) - xe_i), xe_quote)
                if xe_val_end is nothing then
                    give back xx_error(xe_text, xe_i, "unterminated value for attribute " + xe_attr)
                end
                set xe_raw_val to text.slice(xe_text, xe_i, xe_val_end)
                set xe_dec to yq_xml.xx_decode_entities(xe_raw_val, xe_i)
                if xe_dec.ok is no then
                    give back xx_error(xe_text, xe_i, xe_dec.message)
                end
                set xe_out to yq_xml.xx_obj_set(xe_out, "+@" + xe_attr, xe_dec.text)
                set xe_has_attrs to yes
                set xe_i to xe_i + xe_val_end + 1
            end
        end
        if xe_self is yes then
            if xe_has_attrs is no then
                give back {ok: yes, value: "", name: xe_name, next: xe_i, message: "", line: 1, column: 1}
            end
            give back {ok: yes, value: xe_out, name: xe_name, next: xe_i, message: "", line: 1, column: 1}
        end
        set xe_has_children to no
        set xe_text_parts to ""
        set xe_closed to no
        while xe_closed is no
            if xe_i >= length(xe_text) then
                give back xx_error(xe_text, xe_start, "unclosed element <" + xe_name + ">")
            end
            if yq_xml.xx_starts(xe_text, xe_i, "</") is yes then
                set xe_close_res to yq_xml.xx_read_name(xe_text, xe_i + 2)
                set xe_close_name to xe_close_res.name
                if xe_close_name is not xe_name then
                    give back xx_error(xe_text, xe_i, "closing tag </" + xe_close_name + "> does not match <" + xe_name + ">")
                end
                set xe_i to yq_xml.xx_skip_space(xe_text, xe_close_res.next)
                if xx_char(xe_text, xe_i) is not ">" then
                    give back xx_error(xe_text, xe_i, "expected '>' to close </" + xe_name + ">")
                end
                set xe_i to xe_i + 1
                set xe_closed to yes
            else if yq_xml.xx_starts(xe_text, xe_i, "<!--") is yes then
                set xe_skip to yq_xml.xx_skip_markup(xe_text, xe_i, "<!--", "-->")
                if xe_skip.ok is no then
                    give back xx_error(xe_text, xe_i, xe_skip.message)
                end
                set xe_i to xe_skip.next
            else if yq_xml.xx_starts(xe_text, xe_i, "<![CDATA[") is yes then
                set xe_cdata_end to text.index_of(text.slice(xe_text, xe_i + 9, length(xe_text) - xe_i - 9), "]]>")
                if xe_cdata_end is nothing then
                    give back xx_error(xe_text, xe_i, "unterminated CDATA section")
                end
                set xe_text_parts to xe_text_parts + text.slice(xe_text, xe_i + 9, xe_cdata_end)
                set xe_i to xe_i + 9 + xe_cdata_end + 3
            else if yq_xml.xx_starts(xe_text, xe_i, "<?") is yes then
                set xe_pi to yq_xml.xx_skip_markup(xe_text, xe_i, "<?", "?>")
                if xe_pi.ok is no then
                    give back xx_error(xe_text, xe_i, xe_pi.message)
                end
                set xe_i to xe_pi.next
            else if xx_char(xe_text, xe_i) is "<" then
                yq_xml.xx_push({text: xe_text, i: xe_i, depth: xe_depth, name: xe_name, out: xe_out, attrs: xe_has_attrs, children: xe_has_children, parts: xe_text_parts, closed: xe_closed, start: xe_start})
                set xe_child to yq_xml.xx_parse_element(xe_text, xe_i, xe_depth + 1)
                set xe_frame to yq_xml.xx_pop()
                set xe_text to xe_frame.text
                set xe_i to xe_frame.i
                set xe_depth to xe_frame.depth
                set xe_name to xe_frame.name
                set xe_out to xe_frame.out
                set xe_has_attrs to xe_frame.attrs
                set xe_has_children to xe_frame.children
                set xe_text_parts to xe_frame.parts
                set xe_closed to xe_frame.closed
                set xe_start to xe_frame.start
                if xe_child.ok is no then
                    give back xe_child
                end
                set xe_out to yq_xml.xx_add_child(xe_out, xe_child.name, xe_child.value)
                set xe_has_children to yes
                set xe_i to xe_child.next
            else
                set xe_text_end to text.index_of(text.slice(xe_text, xe_i, length(xe_text) - xe_i), "<")
                if xe_text_end is nothing then
                    set xe_text_end to length(xe_text) - xe_i
                end
                set xe_raw_text to text.slice(xe_text, xe_i, xe_text_end)
                set xe_dec_text to yq_xml.xx_decode_entities(xe_raw_text, xe_i)
                if xe_dec_text.ok is no then
                    give back xx_error(xe_text, xe_i, xe_dec_text.message)
                end
                set xe_text_parts to xe_text_parts + xe_dec_text.text
                set xe_i to xe_i + xe_text_end
            end
        end
        set xe_trimmed to yq_yaml.yy_trim(xe_text_parts)
        if xe_has_attrs is no and xe_has_children is no then
            if xe_trimmed is "" then
                give back {ok: yes, value: "", name: xe_name, next: xe_i, message: "", line: 1, column: 1}
            end
            give back {ok: yes, value: xe_trimmed, name: xe_name, next: xe_i, message: "", line: 1, column: 1}
        end
        if xe_trimmed is not "" then
            set xe_out to yq_xml.xx_obj_set(xe_out, "+content", xe_trimmed)
        end
        give back {ok: yes, value: xe_out, name: xe_name, next: xe_i, message: "", line: 1, column: 1}
    end

    to xx_add_child(xa_out, xa_name, xa_value)
        import yq_xml
        if yq_xml.xx_has_key(xa_out, xa_name) is yes then
            set xa_existing to collections.field(xa_out, xa_name)
            if is_list(xa_existing) then
                give back yq_xml.xx_obj_set(xa_out, xa_name, push(xa_existing, xa_value))
            end
            give back yq_xml.xx_obj_set(xa_out, xa_name, [xa_existing, xa_value])
        end
        give back yq_xml.xx_obj_set(xa_out, xa_name, xa_value)
    end

    to xx_has_key(xh_record, xh_key)
        for each xh_name in keys(xh_record)
            if xh_name is xh_key then
                give back yes
            end
        end
        give back no
    end

    to xx_obj_set(xo_record, xo_key, xo_value)
        import yq_xml
        set xo_names to []
        set xo_values to []
        set xo_found to no
        for each xo_name in keys(xo_record)
            set xo_names to push(xo_names, xo_name)
            if xo_name is xo_key then
                set xo_values to push(xo_values, xo_value)
                set xo_found to yes
            else
                set xo_values to push(xo_values, collections.field(xo_record, xo_name))
            end
        end
        if xo_found is no then
            set xo_names to push(xo_names, xo_key)
            set xo_values to push(xo_values, xo_value)
        end
        give back collections.namedtuple(xo_names, xo_values)
    end

    to xx_parse_documents(xpd_text)
        import yq_xml
        if not is_text(xpd_text) then
            give back {ok: no, docs: [], records: [], errors: [{message: "XML input must be text", line: 1, column: 1}], message: "XML input must be text"}
        end
        set xpd_normal to text.replace(xpd_text, "\r\n", "\n")
        set xpd_normal to text.replace(xpd_normal, "\r", "\n")
        set xpd_i to 0
        set xpd_go to yes
        while xpd_go is yes
            set xpd_i to yq_xml.xx_skip_space(xpd_normal, xpd_i)
            if yq_xml.xx_starts(xpd_normal, xpd_i, "<?") is yes then
                set xpd_pi to yq_xml.xx_skip_markup(xpd_normal, xpd_i, "<?", "?>")
                if xpd_pi.ok is no then
                    set xpd_err to yq_xml.xx_error(xpd_normal, xpd_i, xpd_pi.message)
                    give back {ok: no, docs: [], records: [], errors: [{message: xpd_err.message, line: xpd_err.line, column: xpd_err.column}], message: xpd_err.message}
                end
                set xpd_i to xpd_pi.next
            else if yq_xml.xx_starts(xpd_normal, xpd_i, "<!--") is yes then
                set xpd_comment to yq_xml.xx_skip_markup(xpd_normal, xpd_i, "<!--", "-->")
                if xpd_comment.ok is no then
                    set xpd_err to yq_xml.xx_error(xpd_normal, xpd_i, xpd_comment.message)
                    give back {ok: no, docs: [], records: [], errors: [{message: xpd_err.message, line: xpd_err.line, column: xpd_err.column}], message: xpd_err.message}
                end
                set xpd_i to xpd_comment.next
            else if yq_xml.xx_starts(xpd_normal, xpd_i, "<!DOCTYPE") is yes or yq_xml.xx_starts(xpd_normal, xpd_i, "<!doctype") is yes then
                set xpd_gt to text.index_of(text.slice(xpd_normal, xpd_i, length(xpd_normal) - xpd_i), ">")
                if xpd_gt is nothing then
                    set xpd_err to yq_xml.xx_error(xpd_normal, xpd_i, "unterminated DOCTYPE")
                    give back {ok: no, docs: [], records: [], errors: [{message: xpd_err.message, line: xpd_err.line, column: xpd_err.column}], message: xpd_err.message}
                end
                set xpd_i to xpd_i + xpd_gt + 1
            else
                set xpd_go to no
            end
        end
        if xpd_i >= length(xpd_normal) then
            give back {ok: no, docs: [], records: [], errors: [{message: "empty XML document", line: 1, column: 1}], message: "empty XML document"}
        end
        set xpd_root to yq_xml.xx_parse_element(xpd_normal, xpd_i, 0)
        if xpd_root.ok is no then
            give back {ok: no, docs: [], records: [], errors: [{message: xpd_root.message, line: xpd_root.line, column: xpd_root.column}], message: xpd_root.message}
        end
        set xpd_i to xpd_root.next
        set xpd_tail to yq_xml.xx_skip_space(xpd_normal, xpd_i)
        if xpd_tail < length(xpd_normal) then
            if yq_xml.xx_starts(xpd_normal, xpd_tail, "<!--") is yes then
                set xpd_comment2 to yq_xml.xx_skip_markup(xpd_normal, xpd_tail, "<!--", "-->")
                if xpd_comment2.ok is yes then
                    set xpd_tail to yq_xml.xx_skip_space(xpd_normal, xpd_comment2.next)
                end
            end
        end
        if xpd_tail < length(xpd_normal) then
            set xpd_err to yq_xml.xx_error(xpd_normal, xpd_tail, "unexpected trailing content after the root element")
            give back {ok: no, docs: [], records: [], errors: [{message: xpd_err.message, line: xpd_err.line, column: xpd_err.column}], message: xpd_err.message}
        end
        set xpd_doc to yq_xml.xx_obj_set({}, xpd_root.name, xpd_root.value)
        give back {ok: yes, docs: [xpd_doc], records: [{ok: yes, value: xpd_doc, line: 1}], errors: [], message: ""}
    end

    to xx_parse_document(xpd_text)
        set xpd_full to xx_parse_documents(xpd_text)
        if xpd_full.ok is no then
            give back xpd_full
        end
        if length(xpd_full.docs) is 0 then
            give back {ok: yes, value: nothing, docs: [], message: ""}
        end
        give back {ok: yes, value: xpd_full.docs[0], docs: xpd_full.docs, message: ""}
    end

    // ---- serialization -----------------------------------------------------
    to xx_escape_text(xet_text)
        import yq_yaml
        set xet_out to text.replace(xet_text, "&", "&amp;")
        set xet_out to text.replace(xet_out, "<", "&lt;")
        set xet_out to text.replace(xet_out, ">", "&gt;")
        give back xet_out
    end

    to xx_escape_attr(xea_text)
        import yq_xml
        set xea_out to yq_xml.xx_escape_text(xea_text)
        set xea_out to text.replace(xea_out, "\"", "&quot;")
        set xea_out to text.replace(xea_out, "'", "&apos;")
        give back xea_out
    end

    to xx_scalar_text(xs_value)
        if xs_value is nothing then
            give back ""
        end
        if xs_value is yes then
            give back "true"
        end
        if xs_value is no then
            give back "false"
        end
        give back to_text(xs_value)
    end

    to xx_repeat(xr_text, xr_n)
        set xr_out to []
        set xr_i to 0
        while xr_i < xr_n
            set xr_out to push(xr_out, xr_text)
            set xr_i to xr_i + 1
        end
        give back text.join(xr_out, "")
    end

    to xx_emit_element(xs_name, xs_value, xs_indent, xs_lines)
        import yq_xml
        import yq_yaml
        set xs_pad to yq_xml.xx_repeat(" ", xs_indent)
        if is_list(xs_value) then
            set xs_out to xs_lines
            set xs_i to 0
            while xs_i < length(xs_value)
                yq_xml.xx_push({name: xs_name, value: xs_value, indent: xs_indent, lines: xs_lines, out: xs_out, i: xs_i, pad: xs_pad})
                set xs_tmp to yq_xml.xx_emit_element(xs_name, xs_value[xs_i], xs_indent, xs_out)
                set xs_frame to yq_xml.xx_pop()
                set xs_name to xs_frame.name
                set xs_value to xs_frame.value
                set xs_indent to xs_frame.indent
                set xs_lines to xs_frame.lines
                set xs_out to xs_frame.out
                set xs_i to xs_frame.i
                set xs_pad to xs_frame.pad
                set xs_out to xs_tmp
                set xs_i to xs_i + 1
            end
            give back xs_out
        end
        if is_record(xs_value) then
            set xs_keys to keys(xs_value)
            set xs_attrs to []
            set xs_children to []
            set xs_content to nothing
            set xs_k to 0
            while xs_k < length(xs_keys)
                set xs_key to xs_keys[xs_k]
                set xs_child to collections.field(xs_value, xs_key)
                if xs_key is "+content" then
                    set xs_content to xs_child
                else if text.starts_with(xs_key, "+@") is yes then
                    set xs_attrs to push(xs_attrs, {name: text.slice(xs_key, 2, length(xs_key) - 2), value: xs_child})
                else
                    set xs_children to push(xs_children, {name: xs_key, value: xs_child})
                end
                set xs_k to xs_k + 1
            end
            set xs_attr_text to ""
            set xs_a to 0
            while xs_a < length(xs_attrs)
                set xs_attr_text to xs_attr_text + " " + xs_attrs[xs_a].name + "=\"" + yq_xml.xx_escape_attr(yq_xml.xx_scalar_text(xs_attrs[xs_a].value)) + "\""
                set xs_a to xs_a + 1
            end
            if length(xs_children) is 0 then
                if xs_content is nothing then
                    give back push(xs_lines, xs_pad + "<" + xs_name + xs_attr_text + "></" + xs_name + ">")
                end
                give back push(xs_lines, xs_pad + "<" + xs_name + xs_attr_text + ">" + yq_xml.xx_escape_text(yq_xml.xx_scalar_text(xs_content)) + "</" + xs_name + ">")
            end
            set xs_out to push(xs_lines, xs_pad + "<" + xs_name + xs_attr_text + ">")
            set xs_c to 0
            while xs_c < length(xs_children)
                set xs_child_name to xs_children[xs_c].name
                set xs_child_value to xs_children[xs_c].value
                yq_xml.xx_push({name: xs_name, value: xs_value, indent: xs_indent, lines: xs_lines, out: xs_out, c: xs_c, pad: xs_pad, children: xs_children, content: xs_content, attrs: xs_attrs})
                set xs_tmp2 to yq_xml.xx_emit_element(xs_child_name, xs_child_value, xs_indent + 2, xs_out)
                set xs_frame2 to yq_xml.xx_pop()
                set xs_name to xs_frame2.name
                set xs_value to xs_frame2.value
                set xs_indent to xs_frame2.indent
                set xs_lines to xs_frame2.lines
                set xs_out to xs_frame2.out
                set xs_c to xs_frame2.c
                set xs_pad to xs_frame2.pad
                set xs_children to xs_frame2.children
                set xs_content to xs_frame2.content
                set xs_attrs to xs_frame2.attrs
                set xs_out to xs_tmp2
                set xs_c to xs_c + 1
            end
            if xs_content is not nothing then
                set xs_out to push(xs_out, yq_xml.xx_repeat(" ", xs_indent + 2) + yq_xml.xx_escape_text(yq_xml.xx_scalar_text(xs_content)))
            end
            set xs_out to push(xs_out, xs_pad + "</" + xs_name + ">")
            give back xs_out
        end
        give back push(xs_lines, xs_pad + "<" + xs_name + ">" + yq_xml.xx_escape_text(yq_xml.xx_scalar_text(xs_value)) + "</" + xs_name + ">")
    end

    to xx_stringify_checked(xs_value)
        import yq_xml
        if not is_record(xs_value) then
            give back {ok: no, output: "", message: "XML output requires a record with exactly one root element"}
        end
        set xs_keys to keys(xs_value)
        if length(xs_keys) is not 1 then
            give back {ok: no, output: "", message: "XML output requires exactly one root element"}
        end
        set xs_root to xs_keys[0]
        if text.starts_with(xs_root, "+@") is yes or xs_root is "+content" then
            give back {ok: no, output: "", message: "XML output cannot serialize the pseudo-field " + xs_root}
        end
        set xs_lines to yq_xml.xx_emit_element(xs_root, collections.field(xs_value, xs_root), 0, [])
        give back {ok: yes, output: text.join(xs_lines, "\n") + "\n", message: ""}
    end

    to xx_stringify(xs_value)
        set xs_checked to xx_stringify_checked(xs_value)
        give back xs_checked.output
    end

    export all
end
