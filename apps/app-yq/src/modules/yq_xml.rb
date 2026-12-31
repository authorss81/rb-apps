// app-yq: XML reader and writer.
//
// XML is projected onto the same document model as YAML and JSON. Attributes
// become "+@name" fields, mixed text becomes a "+content" field, and repeated
// child elements become lists. The reader rejects malformed markup, mismatched
// closing tags, invalid entities, and excessive nesting with line diagnostics.
import yq_yaml

module YqXml
    to xx_pool_init()
        set pinit_pool to new channel(24)
        set pinit_i to 0
        while pinit_i < 24
            set pinit_ctx to new channel(1)
            channel.send(pinit_ctx, {frames: [], nodes: 0, attrs: 0, entities: 0, out_bytes: 0, error: ""})
            channel.send(pinit_pool, pinit_ctx)
            set pinit_i to pinit_i + 1
        end
        give back pinit_pool
    end
    to xx_pool_acquire()
        give back channel.receive(XX_CTX_POOL)
    end
    to xx_pool_release(prel_ctx)
        channel.send(XX_CTX_POOL, prel_ctx)
        give back nothing
    end
    constant XX_CTX_POOL to xx_pool_init()
    constant XX_MAX_DEPTH to 128
    constant XX_MAX_FRAMES to 1024
    constant XX_MAX_ATTRS to 1024
    constant XX_MAX_CHILDREN to 1024
    constant XX_MAX_NODES to 8192
    constant XX_MAX_TOTAL_NODES to 8192
    constant XX_MAX_TOTAL_ATTRS to 16384
    constant XX_MAX_ENTITIES to 100000
    constant XX_MAX_TOTAL_ENTITIES to 100000
    constant XX_MAX_OUTPUT_BYTES to 4194304
    constant XX_MAX_INPUT_CHARS to 16777216
    constant XX_MAX_INPUT_BYTES to 16777216
    constant XX_MAX_REPEAT_CHARS to 16777216
    constant XX_SCAN_CHUNK to 262144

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

    to xx_is_name_start(xn_ch)
        if not is_text(xn_ch) or length(xn_ch) is not 1 then
            give back no
        end
        if text.contains("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ_", xn_ch) then
            give back yes
        end
        give back no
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

    to xx_name_error(xn_name)
        import yq_xml
        if not is_text(xn_name) or xn_name is "" then
            give back "invalid XML name"
        end
        if yq_xml.xx_is_name_start(yq_xml.xx_char(xn_name, 0)) is no then
            give back "invalid XML name '" + xn_name + "'"
        end
        set xn_colons to 0
        set xn_seg_start to no
        set xn_i to 0
        while xn_i < length(xn_name)
            set xn_ch to yq_xml.xx_char(xn_name, xn_i)
            if xn_ch is ":" then
                if xn_i is 0 or xn_i is length(xn_name) - 1 then
                    give back "invalid XML qualified name '" + xn_name + "'"
                end
                if xn_seg_start is yes then
                    give back "invalid XML qualified name '" + xn_name + "'"
                end
                set xn_colons to xn_colons + 1
                if xn_colons > 1 then
                    give back "invalid XML qualified name '" + xn_name + "'"
                end
                if yq_xml.xx_is_name_start(yq_xml.xx_char(xn_name, xn_i + 1)) is no then
                    give back "invalid XML qualified name '" + xn_name + "'"
                end
                set xn_i to xn_i + 1
            else
                if xn_i is 0 then
                    if yq_xml.xx_is_name_start(xn_ch) is no then
                        give back "invalid XML name '" + xn_name + "'"
                    end
                else
                    if yq_xml.xx_is_name_char(xn_ch) is no then
                        give back "invalid XML name '" + xn_name + "'"
                    end
                    if yq_xml.xx_is_name_start(yq_xml.xx_char(xn_name, xn_i - 1)) is no and yq_xml.xx_is_name_char(yq_xml.xx_char(xn_name, xn_i - 1)) is no then
                        give back "invalid XML name '" + xn_name + "'"
                    end
                end
                set xn_i to xn_i + 1
            end
        end
        give back ""
    end

    to xx_control_error(xc_text)
        import yq_yaml
        if not is_text(xc_text) then
            give back "XML text value must be text"
        end
        if regex.is_match(xc_text, "[^\\x20-\\x7E\\x09\\x0A\\x0D]") is no then
            give back ""
        end
        set xc_pos to 0
        set xc_total to length(xc_text)
        while xc_pos < xc_total
            set xc_take to xc_total - xc_pos
            if xc_take > 16384 then
                set xc_take to 16384
            end
            set xc_chunk to text.slice(xc_text, xc_pos, xc_take)
            set xc_raw to nothing
            try
                set xc_raw to bytes.from_text(xc_chunk)
            catch error
                give back "XML text is not valid UTF-8"
            end
            if not is_list(xc_raw) then
                give back "XML text is not valid UTF-8"
            end
            set xc_i to 0
            set xc_n to length(xc_raw)
            while xc_i < xc_n
                set xc_b0 to xc_raw[xc_i]
                if xc_b0 < 128 then
                    if (xc_b0 < 32 and xc_b0 is not 9 and xc_b0 is not 10 and xc_b0 is not 13) or xc_b0 is 127 then
                        give back "XML input contains a forbidden control character"
                    end
                    set xc_i to xc_i + 1
                else
                    set xc_need to 0
                    if xc_b0 >= 194 and xc_b0 <= 223 then
                        set xc_need to 1
                    else if xc_b0 >= 224 and xc_b0 <= 239 then
                        set xc_need to 2
                    else if xc_b0 >= 240 and xc_b0 <= 244 then
                        set xc_need to 3
                    else
                        give back "XML text is not valid UTF-8"
                    end
                    if xc_i + xc_need >= xc_n then
                        give back "XML text is not valid UTF-8"
                    end
                    set xc_k to 1
                    while xc_k <= xc_need
                        set xc_cont to xc_raw[xc_i + xc_k]
                        if xc_cont < 128 or xc_cont > 191 then
                            give back "XML text is not valid UTF-8"
                        end
                        set xc_k to xc_k + 1
                    end
                    if xc_need is 1 then
                        set xc_code to (xc_b0 % 32) * 64 + (xc_raw[xc_i + 1] % 64)
                    else if xc_need is 2 then
                        if xc_b0 is 224 and xc_raw[xc_i + 1] < 160 then
                            give back "XML text is not valid UTF-8"
                        end
                        if xc_b0 is 237 and xc_raw[xc_i + 1] >= 160 then
                            give back "XML input contains an invalid surrogate"
                        end
                        set xc_code to (xc_b0 % 16) * 4096 + (xc_raw[xc_i + 1] % 64) * 64 + (xc_raw[xc_i + 2] % 64)
                    else
                        if xc_b0 is 240 and xc_raw[xc_i + 1] < 144 then
                            give back "XML text is not valid UTF-8"
                        end
                        if xc_b0 is 244 and xc_raw[xc_i + 1] >= 144 then
                            give back "XML text is not valid UTF-8"
                        end
                        set xc_code to (xc_b0 % 8) * 262144 + (xc_raw[xc_i + 1] % 64) * 4096 + (xc_raw[xc_i + 2] % 64) * 64 + (xc_raw[xc_i + 3] % 64)
                    end
                    if xc_code < 32 or xc_code is 127 then
                        give back "XML input contains a forbidden control character"
                    end
                    if xc_code >= 55296 and xc_code <= 57343 then
                        give back "XML input contains an invalid surrogate"
                    end
                    if yq_yaml.yy_is_noncharacter(xc_code) is yes then
                        give back "XML input contains a forbidden noncharacter"
                    end
                    if yq_yaml.yy_is_format_control(xc_code) is yes then
                        give back "XML input contains a forbidden format or control character"
                    end
                    if xc_code > 1114111 then
                        give back "XML text is not valid UTF-8"
                    end
                    set xc_i to xc_i + xc_need + 1
                end
            end
            set xc_pos to xc_pos + xc_take
        end
        give back ""
    end

    to xx_read_name(xr_text, xr_i)
        import yq_xml
        set xr_j to xr_i
        while xr_j < length(xr_text) and xx_is_name_char(xx_char(xr_text, xr_j)) is yes
            set xr_j to xr_j + 1
        end
        set xr_name to text.slice(xr_text, xr_i, xr_j - xr_i)
        if xr_name is "" then
            give back {ok: no, name: "", next: xr_i, message: "invalid XML name"}
        end
        set xr_err to yq_xml.xx_name_error(xr_name)
        if xr_err is not "" then
            give back {ok: no, name: xr_name, next: xr_j, message: xr_err}
        end
        give back {ok: yes, name: xr_name, next: xr_j, message: ""}
    end

    to xx_valid_codepoint(xvc_code)
        import yq_yaml
        if xvc_code is 9 or xvc_code is 10 or xvc_code is 13 then
            give back yes
        end
        if xvc_code < 32 or xvc_code is 127 then
            give back no
        end
        if xvc_code >= 55296 and xvc_code <= 57343 then
            give back no
        end
        if xvc_code > 1114111 then
            give back no
        end
        if yq_yaml.yy_is_noncharacter(xvc_code) is yes then
            give back no
        end
        if yq_yaml.yy_is_format_control(xvc_code) is yes then
            give back no
        end
        give back yes
    end

    to xx_find_char(xf_text, xf_from, xf_want)
        if not is_text(xf_text) or not is_text(xf_want) or xf_want is "" then
            give back nothing
        end
        if xf_from < 0 then
            set xf_from to 0
        end
        set xf_n to length(xf_text)
        if xf_from >= xf_n then
            give back nothing
        end
        set xf_m to length(xf_want)
        set xf_cap to XX_SCAN_CHUNK
        if xf_m * 2 > xf_cap then
            set xf_cap to xf_m * 2
        end
        set xf_pos to xf_from
        while xf_pos < xf_n
            set xf_len to xf_n - xf_pos
            if xf_len > xf_cap then
                set xf_len to xf_cap
            end
            set xf_rel to text.index_of(text.slice(xf_text, xf_pos, xf_len), xf_want)
            if xf_rel is not nothing then
                give back xf_pos + xf_rel
            end
            if xf_pos + xf_len >= xf_n then
                give back nothing
            end
            set xf_step to xf_len - xf_m + 1
            if xf_step < 1 then
                set xf_step to 1
            end
            set xf_pos to xf_pos + xf_step
        end
        give back nothing
    end

    to xx_find_seq(xfs_text, xfs_from, xfs_want)
        if not is_text(xfs_text) or not is_text(xfs_want) then
            give back nothing
        end
        if xfs_want is "" then
            give back xfs_from
        end
        set xfs_i to xfs_from
        if xfs_i < 0 then
            set xfs_i to 0
        end
        set xfs_n to length(xfs_text)
        set xfs_m to length(xfs_want)
        if xfs_m is 0 then
            give back xfs_from
        end
        set xfs_cap to XX_SCAN_CHUNK
        if xfs_m * 2 > xfs_cap then
            set xfs_cap to xfs_m * 2
        end
        set xfs_pos to xfs_i
        while xfs_pos < xfs_n
            set xfs_len to xfs_n - xfs_pos
            if xfs_len > xfs_cap then
                set xfs_len to xfs_cap
            end
            set xfs_rel to text.index_of(text.slice(xfs_text, xfs_pos, xfs_len), xfs_want)
            if xfs_rel is not nothing then
                give back xfs_pos + xfs_rel
            end
            if xfs_pos + xfs_len >= xfs_n then
                give back nothing
            end
            set xfs_step to xfs_len - xfs_m + 1
            if xfs_step < 1 then
                set xfs_step to 1
            end
            set xfs_pos to xfs_pos + xfs_step
        end
        give back nothing
    end

    to xx_hex_digit(xh_text)
        set xh_v to text.index_of("0123456789abcdef", text.lowercase(xh_text))
        if xh_v is nothing then
            give back -1
        end
        give back xh_v
    end

    to xx_decode_entities(xd_text, xd_offset, xd_ctx)
        import yq_xml
        import yq_yaml
        set xd_parts to []
        set xd_n to length(xd_text)
        set xd_out_chars to 0
        if xd_n is 0 then
            give back {ok: yes, text: "", next: 0, message: ""}
        end
        set xd_amp_count to text.count(xd_text, "&")
        if xd_amp_count > XX_MAX_ENTITIES then
            give back {ok: no, text: "", next: 0, message: "XML text exceeds " + to_text(XX_MAX_ENTITIES) + " entities"}
        end
        if is_record(xd_ctx) and xd_amp_count > 0 then
            if yq_xml.xx_charge_entities(xd_ctx, xd_amp_count) is no then
                give back {ok: no, text: "", next: 0, message: "XML document exceeds " + to_text(XX_MAX_TOTAL_ENTITIES) + " entities"}
            end
        end
        if xd_amp_count is 0 then
            if xd_n > XX_MAX_INPUT_CHARS then
                give back {ok: no, text: "", next: 0, message: "XML decoded text exceeds " + to_text(XX_MAX_INPUT_CHARS) + " characters"}
            end
            give back {ok: yes, text: xd_text, next: xd_n, message: ""}
        end
        // Fast path for homogeneous builtin-entity streams: replace natively
        // instead of walking one segment per entity in the interpreter.
        set xd_fast_src to ""
        set xd_fast_dst to ""
        if xd_amp_count is text.count(xd_text, "&amp;") then
            set xd_fast_src to "&amp;"
            set xd_fast_dst to "&"
        else if xd_amp_count is text.count(xd_text, "&lt;") then
            set xd_fast_src to "&lt;"
            set xd_fast_dst to "<"
        else if xd_amp_count is text.count(xd_text, "&gt;") then
            set xd_fast_src to "&gt;"
            set xd_fast_dst to ">"
        else if xd_amp_count is text.count(xd_text, "&quot;") then
            set xd_fast_src to "&quot;"
            set xd_fast_dst to "\""
        else if xd_amp_count is text.count(xd_text, "&apos;") then
            set xd_fast_src to "&apos;"
            set xd_fast_dst to "'"
        end
        if xd_fast_src is not "" then
            set xd_fast_out to text.replace(xd_text, xd_fast_src, xd_fast_dst)
            if length(xd_fast_out) > XX_MAX_INPUT_CHARS then
                give back {ok: no, text: "", next: 0, message: "XML decoded text exceeds " + to_text(XX_MAX_INPUT_CHARS) + " characters"}
            end
            give back {ok: yes, text: xd_fast_out, next: xd_n, message: ""}
        end
        // Split once on '&' so entity scanning stays O(n) instead of copying
        // the entire input string for every entity occurrence.
        set xd_segments to text.split(xd_text, "&")
        set xd_seg_count to length(xd_segments)
        set xd_si to 0
        while xd_si < xd_seg_count
            set xd_seg to xd_segments[xd_si]
            if xd_si is 0 then
                if xd_seg is not "" then
                    set xd_next_out to xd_out_chars + length(xd_seg)
                    if xd_next_out > XX_MAX_INPUT_CHARS then
                        give back {ok: no, text: "", next: 0, message: "XML decoded text exceeds " + to_text(XX_MAX_INPUT_CHARS) + " characters"}
                    end
                    set xd_out_chars to xd_next_out
                    set xd_parts to push(xd_parts, xd_seg)
                end
            else
                set xd_piece to ""
                set xd_rest to ""
                if xd_seg is "amp;" then
                    set xd_piece to "&"
                else if xd_seg is "lt;" then
                    set xd_piece to "<"
                else if xd_seg is "gt;" then
                    set xd_piece to ">"
                else if xd_seg is "quot;" then
                    set xd_piece to "\""
                else if xd_seg is "apos;" then
                    set xd_piece to "'"
                else
                    set xd_semi to text.index_of(xd_seg, ";")
                    if xd_semi is nothing then
                        give back {ok: no, text: "", next: xd_si, message: "unterminated XML entity"}
                    end
                    set xd_entity to text.slice(xd_seg, 0, xd_semi)
                    if xd_entity is "amp" then
                        set xd_piece to "&"
                    else if xd_entity is "lt" then
                        set xd_piece to "<"
                    else if xd_entity is "gt" then
                        set xd_piece to ">"
                    else if xd_entity is "quot" then
                        set xd_piece to "\""
                    else if xd_entity is "apos" then
                        set xd_piece to "'"
                    else if text.starts_with(xd_entity, "#x") is yes or text.starts_with(xd_entity, "#X") is yes then
                        if length(xd_entity) <= 2 or length(xd_entity) > 10 then
                            give back {ok: no, text: "", next: xd_si, message: "invalid numeric XML entity &" + xd_entity + ";"}
                        end
                        set xd_code to 0
                        set xd_ok to yes
                        set xd_k to 2
                        while xd_k < length(xd_entity)
                            set xd_digit to yq_xml.xx_hex_digit(text.slice(xd_entity, xd_k, 1))
                            if xd_digit < 0 then
                                set xd_ok to no
                            else if xd_code > 111411 then
                                set xd_ok to no
                            else
                                set xd_code to xd_code * 16 + xd_digit
                            end
                            set xd_k to xd_k + 1
                        end
                        if xd_ok is no or yq_xml.xx_valid_codepoint(xd_code) is no then
                            give back {ok: no, text: "", next: xd_si, message: "invalid numeric XML entity &" + xd_entity + ";"}
                        end
                        set xd_piece to yq_yaml.yy_utf8_text(xd_code)
                    else if text.starts_with(xd_entity, "#") is yes then
                        if length(xd_entity) <= 1 or length(xd_entity) > 9 then
                            give back {ok: no, text: "", next: xd_si, message: "invalid numeric XML entity &" + xd_entity + ";"}
                        end
                        set xd_code to 0
                        set xd_ok to yes
                        set xd_k to 1
                        while xd_k < length(xd_entity)
                            set xd_chd to text.slice(xd_entity, xd_k, 1)
                            if text.index_of("0123456789", xd_chd) is nothing then
                                set xd_ok to no
                            else if xd_code > 111411 then
                                set xd_ok to no
                            else
                                set xd_code to xd_code * 10 + to_number(xd_chd)
                            end
                            set xd_k to xd_k + 1
                        end
                        if xd_ok is no or yq_xml.xx_valid_codepoint(xd_code) is no then
                            give back {ok: no, text: "", next: xd_si, message: "invalid numeric XML entity &" + xd_entity + ";"}
                        end
                        set xd_piece to yq_yaml.yy_utf8_text(xd_code)
                    else
                        give back {ok: no, text: "", next: xd_si, message: "unknown XML entity &" + xd_entity + ";"}
                    end
                    if xd_semi + 1 < length(xd_seg) then
                        set xd_rest to text.slice(xd_seg, xd_semi + 1, length(xd_seg) - xd_semi - 1)
                    end
                end
                set xd_next_out to xd_out_chars + length(xd_piece)
                if xd_next_out > XX_MAX_INPUT_CHARS then
                    give back {ok: no, text: "", next: xd_si, message: "XML decoded text exceeds " + to_text(XX_MAX_INPUT_CHARS) + " characters"}
                end
                set xd_out_chars to xd_next_out
                set xd_parts to push(xd_parts, xd_piece)
                if xd_rest is not "" then
                    set xd_next_out to xd_out_chars + length(xd_rest)
                    if xd_next_out > XX_MAX_INPUT_CHARS then
                        give back {ok: no, text: "", next: xd_si, message: "XML decoded text exceeds " + to_text(XX_MAX_INPUT_CHARS) + " characters"}
                    end
                    set xd_out_chars to xd_next_out
                    set xd_parts to push(xd_parts, xd_rest)
                end
            end
            set xd_si to xd_si + 1
        end
        if length(xd_parts) is 0 then
            give back {ok: yes, text: "", next: xd_n, message: ""}
        end
        if length(xd_parts) is 1 then
            give back {ok: yes, text: xd_parts[0], next: xd_n, message: ""}
        end
        give back {ok: yes, text: text.join(xd_parts, ""), next: xd_n, message: ""}
    end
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

    to xx_new_ctx()
        set xnc_ctx to new channel(1)
        channel.send(xnc_ctx, {frames: [], nodes: 0, attrs: 0, entities: 0, out_bytes: 0, error: ""})
        give back xnc_ctx
    end
    to xx_ctx_reset(xnc_ctx)
        set xnc_state to channel.receive(xnc_ctx)
        try
            set xnc_state.frames to []
            set xnc_state.nodes to 0
            set xnc_state.attrs to 0
            set xnc_state.entities to 0
            set xnc_state.out_bytes to 0
            set xnc_state.error to ""
        finally
            channel.send(xnc_ctx, xnc_state)
        end
        give back xnc_ctx
    end
    to xx_charge_attr(xca_ctx)
        set xca_state to channel.receive(xca_ctx)
        set xca_ok to no
        try
            set xca_next to xca_state.attrs + 1
            if xca_next <= XX_MAX_TOTAL_ATTRS then
                set xca_state.attrs to xca_next
                set xca_ok to yes
            end
        finally
            channel.send(xca_ctx, xca_state)
        end
        give back xca_ok
    end
    to xx_charge_entities(xce_ctx, xce_count)
        set xce_state to channel.receive(xce_ctx)
        set xce_ok to no
        try
            set xce_next to xce_state.entities + xce_count
            if xce_next <= XX_MAX_TOTAL_ENTITIES then
                set xce_state.entities to xce_next
                set xce_ok to yes
            end
        finally
            channel.send(xce_ctx, xce_state)
        end
        give back xce_ok
    end
    to xx_charge_node(xcn_ctx)
        set xcn_state to channel.receive(xcn_ctx)
        set xcn_ok to no
        try
            set xcn_next to xcn_state.nodes + 1
            if xcn_next <= XX_MAX_TOTAL_NODES then
                set xcn_state.nodes to xcn_next
                set xcn_ok to yes
            end
        finally
            channel.send(xcn_ctx, xcn_state)
        end
        give back xcn_ok
    end
    to xx_output_charge(xoc_ctx, xoc_amount)
        set xoc_state to channel.receive(xoc_ctx)
        set xoc_ok to no
        try
            if xoc_state.error is "" then
                set xoc_next to xoc_state.out_bytes + xoc_amount
                if xoc_next > XX_MAX_OUTPUT_BYTES then
                    set xoc_state.error to "XML output exceeds " + to_text(XX_MAX_OUTPUT_BYTES) + " bytes"
                else
                    set xoc_state.out_bytes to xoc_next
                    set xoc_ok to yes
                end
            end
        finally
            channel.send(xoc_ctx, xoc_state)
        end
        give back xoc_ok
    end
    to xx_output_error(xoe_ctx)
        set xoe_state to channel.receive(xoe_ctx)
        set xoe_error to ""
        try
            set xoe_error to xoe_state.error
        finally
            channel.send(xoe_ctx, xoe_state)
        end
        give back xoe_error
    end

    to xx_set_error(xse_ctx, xse_message)
        set xse_state to channel.receive(xse_ctx)
        try
            if xse_state.error is "" then
                set xse_state.error to xse_message
            end
        finally
            channel.send(xse_ctx, xse_state)
        end
        give back xse_message
    end

    to xx_push(xp_ctx, xp_frame)
        import yq_xml
        set xp_state to channel.receive(xp_ctx)
        set xp_ok to no
        try
            if length(xp_state.frames) < XX_MAX_FRAMES then
                set xp_state.frames to push(xp_state.frames, xp_frame)
                set xp_ok to yes
            end
        finally
            channel.send(xp_ctx, xp_state)
        end
        give back xp_ok
    end

    to xx_pop(xp_ctx)
        import yq_xml
        set xpop_state to channel.receive(xp_ctx)
        set xpop_frame to {}
        try
            set xpop_n to length(xpop_state.frames)
            if xpop_n > 0 then
                set xpop_frame to xpop_state.frames[xpop_n - 1]
                set xpop_state.frames to yq_xml.xx_drop_last(xpop_state.frames)
            end
        finally
            channel.send(xp_ctx, xpop_state)
        end
        give back xpop_frame
    end

    to xx_skip_markup(xm_text, xm_i, xm_open, xm_close)
        import yq_xml
        if xx_starts(xm_text, xm_i, xm_open) is no then
            give back {ok: no, next: xm_i, message: "expected " + xm_open}
        end
        set xm_start to xm_i + length(xm_open)
        set xm_end to xx_find_seq(xm_text, xm_start, xm_close)
        if xm_end is nothing then
            give back {ok: no, next: xm_i, message: "unterminated " + xm_open}
        end
        if xm_open is "<!--" then
            set xm_body to text.slice(xm_text, xm_start, xm_end - xm_start)
            if text.contains(xm_body, "--") then
                give back {ok: no, next: xm_i, message: "invalid '--' inside XML comment"}
            end
            if text.ends_with(xm_body, "-") then
                give back {ok: no, next: xm_i, message: "XML comment cannot end with '-'"}
            end
        else if xm_open is "<?" then
            set xm_name_res to yq_xml.xx_read_name(xm_text, xm_start)
            if xm_name_res.ok is no or xm_name_res.name is "" then
                give back {ok: no, next: xm_i, message: "invalid XML processing instruction target"}
            end
            if text.contains(xm_name_res.name, ":") then
                give back {ok: no, next: xm_i, message: "invalid XML processing instruction target"}
            end
            set xm_after to xx_char(xm_text, xm_name_res.next)
            if xm_name_res.next is not xm_end and xm_after is not " " and xm_after is not "\t" and xm_after is not "\r" and xm_after is not "\n" then
                give back {ok: no, next: xm_i, message: "invalid XML processing instruction target"}
            end
            set xm_target_lower to text.lowercase(xm_name_res.name)
            if xm_target_lower is "xml" and xm_name_res.name is not "xml" then
                give back {ok: no, next: xm_i, message: "invalid XML processing instruction target"}
            end
        end
        give back {ok: yes, next: xm_end + length(xm_close), message: ""}
    end

    to xx_pi_name_is_xml(xpn_text, xpn_i)
        import yq_xml
        if yq_xml.xx_starts(xpn_text, xpn_i, "<?") is no then
            give back no
        end
        set xpn_name_res to yq_xml.xx_read_name(xpn_text, xpn_i + 2)
        if xpn_name_res.ok is no or xpn_name_res.name is "" then
            give back no
        end
        give back text.lowercase(xpn_name_res.name) is "xml"
    end

    to xx_entries_index(xoe_entries, xoe_key)
        set xoe_i to 0
        while xoe_i < length(xoe_entries)
            if xoe_entries[xoe_i].key is xoe_key then
                give back xoe_i
            end
            set xoe_i to xoe_i + 1
        end
        give back -1
    end

    to xx_entries_has(xoe_entries, xoe_key)
        import yq_xml
        if yq_xml.xx_entries_index(xoe_entries, xoe_key) >= 0 then
            give back yes
        end
        give back no
    end

    to xx_entries_put(xoe_entries, xoe_key, xoe_value)
        import yq_xml
        set xoe_idx to yq_xml.xx_entries_index(xoe_entries, xoe_key)
        if xoe_idx < 0 then
            give back push(xoe_entries, {key: xoe_key, value: xoe_value})
        end
        set xoe_out to []
        set xoe_i to 0
        while xoe_i < length(xoe_entries)
            if xoe_i is xoe_idx then
                set xoe_out to push(xoe_out, {key: xoe_key, value: xoe_value})
            else
                set xoe_out to push(xoe_out, xoe_entries[xoe_i])
            end
            set xoe_i to xoe_i + 1
        end
        give back xoe_out
    end

    to xx_obj_from_entries(xoef_entries)
        set xoef_names to []
        set xoef_values to []
        for each xoef_entry in xoef_entries
            set xoef_names to push(xoef_names, xoef_entry.key)
            set xoef_values to push(xoef_values, xoef_entry.value)
        end
        give back collections.namedtuple(xoef_names, xoef_values)
    end

    to xx_parse_element(xe_text, xe_i, xe_depth, xx_ctx)
        import yq_xml
        import yq_yaml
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
        if xe_name_res.ok is no then
            give back xx_error(xe_text, xe_i, "invalid element name")
        end
        set xe_i to xe_name_res.next
        set xe_attrs to []
        set xe_attr_seen to collections.defaultdict(no)
        set xe_children to []
        set xe_child_map to collections.defaultdict(nothing)
        set xe_child_order to []
        set xe_nodes to []
        set xe_child_total to 0
        set xe_has_text to no
        set xe_has_children to no
        set xe_self to no
        set xe_go to yes
        while xe_go is yes
            set xe_space_from to xe_i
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
                if xe_i is xe_space_from then
                    give back xx_error(xe_text, xe_i, "expected whitespace before attribute in <" + xe_name + ">")
                end
                set xe_attr_res to yq_xml.xx_read_name(xe_text, xe_i)
                set xe_attr to xe_attr_res.name
                if xe_attr is "" or xe_attr_res.ok is no then
                    give back xx_error(xe_text, xe_i, "expected an attribute name in <" + xe_name + ">")
                end
                set xe_attr_key to "+@" + xe_attr
                set xe_attr_entry to collections.get(xe_attr_seen, xe_attr_key)
                if xe_attr_entry is not nothing and xe_attr_entry.value is yes then
                    give back xx_error(xe_text, xe_i, "duplicate attribute '" + xe_attr + "' in <" + xe_name + ">")
                end
                if length(xe_attrs) >= XX_MAX_ATTRS then
                    give back xx_error(xe_text, xe_i, "element <" + xe_name + "> exceeds " + to_text(XX_MAX_ATTRS) + " attributes")
                end
                if yq_xml.xx_charge_attr(xx_ctx) is no then
                    give back xx_error(xe_text, xe_i, "XML document exceeds " + to_text(XX_MAX_TOTAL_ATTRS) + " attributes")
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
                set xe_val_end to yq_xml.xx_find_char(xe_text, xe_i, xe_quote)
                if xe_val_end is nothing then
                    give back xx_error(xe_text, xe_i, "unterminated value for attribute " + xe_attr)
                end
                set xe_raw_val to text.slice(xe_text, xe_i, xe_val_end - xe_i)
                if text.contains(xe_raw_val, "<") then
                    give back xx_error(xe_text, xe_i, "raw '<' is not allowed in attribute " + xe_attr)
                end
                set xe_dec to yq_xml.xx_decode_entities(xe_raw_val, xe_i, xx_ctx)
                if xe_dec.ok is no then
                    give back xx_error(xe_text, xe_i, xe_dec.message)
                end
                set xe_attrs to push(xe_attrs, {key: xe_attr_key, value: xe_dec.text})
                set xe_attr_seen to collections.put(xe_attr_seen, xe_attr_key, yes)
                set xe_i to xe_val_end + 1
            end
        end
        if xe_self is yes then
            if length(xe_attrs) is 0 then
                give back {ok: yes, value: "", name: xe_name, next: xe_i, message: "", line: 1, column: 1}
            end
            give back {ok: yes, value: yq_xml.xx_obj_from_entries(xe_attrs), name: xe_name, next: xe_i, message: "", line: 1, column: 1}
        end
        set xe_text_parts to []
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
                set xe_cdata_end to yq_xml.xx_find_seq(xe_text, xe_i + 9, "]]>")
                if xe_cdata_end is nothing then
                    give back xx_error(xe_text, xe_i, "unterminated CDATA section")
                end
                set xe_cdata_text to text.slice(xe_text, xe_i + 9, xe_cdata_end - xe_i - 9)
                set xe_text_parts to push(xe_text_parts, xe_cdata_text)
                if xe_cdata_text is not "" then
                    if yq_xml.xx_charge_node(xx_ctx) is no then
                        give back xx_error(xe_text, xe_i, "element <" + xe_name + "> exceeds " + to_text(XX_MAX_NODES) + " nodes")
                    end
                    set xe_nodes to push(xe_nodes, {kind: "text", value: xe_cdata_text})
                    set xe_has_text to yes
                end
                set xe_i to xe_cdata_end + 3
            else if yq_xml.xx_starts(xe_text, xe_i, "<?") is yes then
                set xe_pi to yq_xml.xx_skip_markup(xe_text, xe_i, "<?", "?>")
                if xe_pi.ok is no then
                    give back xx_error(xe_text, xe_i, xe_pi.message)
                end
                if yq_xml.xx_pi_name_is_xml(xe_text, xe_i) is yes then
                    give back xx_error(xe_text, xe_i, "XML declaration is not allowed inside element content")
                end
                set xe_i to xe_pi.next
            else if xx_char(xe_text, xe_i) is "<" then
                if yq_xml.xx_push(xx_ctx, {text: xe_text, i: xe_i, depth: xe_depth, name: xe_name, attrs: xe_attrs, attr_seen: xe_attr_seen, children: xe_children, child_map: xe_child_map, child_order: xe_child_order, child_total: xe_child_total, parts: xe_text_parts, closed: xe_closed, start: xe_start, nodes: xe_nodes, has_children: xe_has_children, has_text: xe_has_text}) is no then
                    give back xx_error(xe_text, xe_i, "XML parser frame stack exceeds " + to_text(XX_MAX_FRAMES))
                end
                set xe_child to yq_xml.xx_parse_element(xe_text, xe_i, xe_depth + 1, xx_ctx)
                set xe_frame to yq_xml.xx_pop(xx_ctx)
                if xe_frame is {} then
                    give back xx_error(xe_text, xe_i, "XML nesting stack limit exceeded")
                end
                set xe_text to xe_frame.text
                set xe_i to xe_frame.i
                set xe_depth to xe_frame.depth
                set xe_name to xe_frame.name
                set xe_attrs to xe_frame.attrs
                set xe_attr_seen to xe_frame.attr_seen
                set xe_children to xe_frame.children
                set xe_child_map to xe_frame.child_map
                set xe_child_order to xe_frame.child_order
                set xe_child_total to xe_frame.child_total
                set xe_text_parts to xe_frame.parts
                set xe_closed to xe_frame.closed
                set xe_start to xe_frame.start
                set xe_nodes to xe_frame.nodes
                set xe_has_children to xe_frame.has_children
                set xe_has_text to xe_frame.has_text
                if xe_child.ok is no then
                    give back xe_child
                end
                if xe_child_total >= XX_MAX_CHILDREN then
                    give back xx_error(xe_text, xe_i, "element <" + xe_name + "> exceeds " + to_text(XX_MAX_CHILDREN) + " child elements")
                end
                set xe_child_total to xe_child_total + 1
                set xe_child_seen to collections.get(xe_child_map, xe_child.name)
                if xe_child_seen.value is nothing then
                    set xe_child_order to push(xe_child_order, xe_child.name)
                    set xe_child_map to collections.put(xe_child_map, xe_child.name, xe_child.value)
                else
                    set xe_existing to xe_child_seen.value
                    if is_list(xe_existing) then
                        set xe_child_map to collections.put(xe_child_map, xe_child.name, push(xe_existing, xe_child.value))
                    else
                        set xe_child_map to collections.put(xe_child_map, xe_child.name, [xe_existing, xe_child.value])
                    end
                end
                if yq_xml.xx_charge_node(xx_ctx) is no then
                    give back xx_error(xe_text, xe_i, "element <" + xe_name + "> exceeds " + to_text(XX_MAX_NODES) + " nodes")
                end
                set xe_nodes to push(xe_nodes, {kind: "elem", name: xe_child.name, value: xe_child.value})
                set xe_has_children to yes
                set xe_i to xe_child.next
            else
                set xe_text_end to yq_xml.xx_find_char(xe_text, xe_i, "<")
                if xe_text_end is nothing then
                    set xe_text_end to length(xe_text)
                end
                set xe_raw_text to text.slice(xe_text, xe_i, xe_text_end - xe_i)
                if text.contains(xe_raw_text, "]]>") then
                    give back xx_error(xe_text, xe_i, "']]>' is not allowed in character data")
                end
                set xe_dec_text to yq_xml.xx_decode_entities(xe_raw_text, xe_i, xx_ctx)
                if xe_dec_text.ok is no then
                    give back xx_error(xe_text, xe_i, xe_dec_text.message)
                end
                set xe_text_parts to push(xe_text_parts, xe_dec_text.text)
                if xe_dec_text.text is not "" then
                    if yq_xml.xx_charge_node(xx_ctx) is no then
                        give back xx_error(xe_text, xe_i, "element <" + xe_name + "> exceeds " + to_text(XX_MAX_NODES) + " nodes")
                    end
                    set xe_nodes to push(xe_nodes, {kind: "text", value: xe_dec_text.text})
                    set xe_has_text to yes
                end
                set xe_i to xe_text_end
            end
        end
        // Preserve element character data verbatim, including mixed-content
        // separating spaces and whitespace-only content, so parse/serialize
        // round-trips remain lossless.
        set xe_content to text.join(xe_text_parts, "")
        if length(xe_attrs) is 0 and xe_has_children is no then
            if xe_content is "" then
                give back {ok: yes, value: "", name: xe_name, next: xe_i, message: "", line: 1, column: 1}
            end
            give back {ok: yes, value: xe_content, name: xe_name, next: xe_i, message: "", line: 1, column: 1}
        end
        set xe_final to xe_attrs
        for each xe_child_name in xe_child_order
            set xe_child_val_entry to collections.get(xe_child_map, xe_child_name)
            set xe_final to push(xe_final, {key: xe_child_name, value: xe_child_val_entry.value})
        end
        if xe_content is not "" and xe_has_children is no then
            set xe_final to push(xe_final, {key: "+content", value: xe_content})
        end
        if xe_has_children is yes and xe_has_text is yes then
            set xe_final to push(xe_final, {key: "+nodes", value: xe_nodes})
        end
        give back {ok: yes, value: yq_xml.xx_obj_from_entries(xe_final), name: xe_name, next: xe_i, message: "", line: 1, column: 1}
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

    to xx_skip_doctype(xd_text, xd_i)
        import yq_xml
        set xd_j to xd_i
        set xd_quote to ""
        set xd_bracket to 0
        while xd_j < length(xd_text)
            set xd_ch to yq_xml.xx_char(xd_text, xd_j)
            if xd_quote is not "" then
                if xd_ch is xd_quote then
                    set xd_quote to ""
                end
            else if xd_ch is "\"" or xd_ch is "'" then
                set xd_quote to xd_ch
            else if xd_ch is "[" then
                set xd_bracket to xd_bracket + 1
            else if xd_ch is "]" then
                if xd_bracket > 0 then
                    set xd_bracket to xd_bracket - 1
                end
            else if xd_ch is ">" and xd_bracket is 0 then
                give back {ok: yes, next: xd_j + 1, message: ""}
            end
            set xd_j to xd_j + 1
        end
        give back {ok: no, next: xd_i, message: "unterminated DOCTYPE declaration"}
    end

    to xx_parse_documents(xpd_text)
        import yq_xml
        import jq_core
        set xpd_ctx to yq_xml.xx_pool_acquire()
        try
            yq_xml.xx_ctx_reset(xpd_ctx)
            set xpd_result to yq_xml.xx_parse_documents_ctx(xpd_text, xpd_ctx)
            if is_record(xpd_result) and xpd_result.ok is yes then
                set xpd_finite to jq_core.jq_finite_error(xpd_result.docs)
                if xpd_finite is not "" then
                    give back {ok: no, docs: [], records: [], errors: [{message: xpd_finite, line: 1, column: 1}], message: xpd_finite}
                end
            end
            give back xpd_result
        finally
            yq_xml.xx_pool_release(xpd_ctx)
        end
    end

    to xx_parse_documents_ctx(xpd_text, xx_ctx)
        import yq_xml
        if not is_text(xpd_text) then
            give back {ok: no, docs: [], records: [], errors: [{message: "XML input must be text", line: 1, column: 1}], message: "XML input must be text"}
        end
        if length(xpd_text) > XX_MAX_INPUT_CHARS then
            set xpd_limit_msg to "XML input is larger than " + to_text(XX_MAX_INPUT_CHARS) + " characters"
            give back {ok: no, docs: [], records: [], errors: [{message: xpd_limit_msg, line: 1, column: 1}], message: xpd_limit_msg}
        end
        if yq_xml.xx_text_bytes(xpd_text) > XX_MAX_INPUT_BYTES then
            set xpd_limit_msg to "XML input is larger than " + to_text(XX_MAX_INPUT_BYTES) + " bytes"
            give back {ok: no, docs: [], records: [], errors: [{message: xpd_limit_msg, line: 1, column: 1}], message: xpd_limit_msg}
        end
        set xpd_bom to bytes.text([239, 187, 191])
        if text.starts_with(xpd_text, xpd_bom) then
            set xpd_text to text.slice(xpd_text, 1, length(xpd_text) - 1)
        end
        set xpd_ctrl to yq_xml.xx_control_error(xpd_text)
        if xpd_ctrl is not "" then
            give back {ok: no, docs: [], records: [], errors: [{message: xpd_ctrl, line: 1, column: 1}], message: xpd_ctrl}
        end
        set xpd_normal to text.replace(xpd_text, "\r\n", "\n")
        set xpd_normal to text.replace(xpd_normal, "\r", "\n")
        set xpd_i to 0
        set xpd_decl_seen to no
        if yq_xml.xx_starts(xpd_normal, 0, "<?") is yes and yq_xml.xx_pi_name_is_xml(xpd_normal, 0) is yes then
            set xpd_first_pi to yq_xml.xx_skip_markup(xpd_normal, 0, "<?", "?>")
            if xpd_first_pi.ok is yes then
                set xpd_i to xpd_first_pi.next
                set xpd_decl_seen to yes
            end
        end
        set xpd_go to yes
        while xpd_go is yes
            set xpd_i to yq_xml.xx_skip_space(xpd_normal, xpd_i)
            if yq_xml.xx_starts(xpd_normal, xpd_i, "<?") is yes then
                set xpd_pi to yq_xml.xx_skip_markup(xpd_normal, xpd_i, "<?", "?>")
                if xpd_pi.ok is no then
                    set xpd_err to yq_xml.xx_error(xpd_normal, xpd_i, xpd_pi.message)
                    give back {ok: no, docs: [], records: [], errors: [{message: xpd_err.message, line: xpd_err.line, column: xpd_err.column}], message: xpd_err.message}
                end
                if yq_xml.xx_pi_name_is_xml(xpd_normal, xpd_i) is yes then
                    set xpd_err to yq_xml.xx_error(xpd_normal, xpd_i, "XML declaration is only allowed once at the start of the document")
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
                // Reject DTD/DOCTYPE unconditionally: internal entities enable
                // billion-laughs expansion and external entities enable XXE.
                set xpd_err to yq_xml.xx_error(xpd_normal, xpd_i, "XML DOCTYPE declarations are not supported (entity expansion disabled)")
                give back {ok: no, docs: [], records: [], errors: [{message: xpd_err.message, line: xpd_err.line, column: xpd_err.column}], message: xpd_err.message}
            else if yq_xml.xx_starts(xpd_normal, xpd_i, "<!ENTITY") is yes or yq_xml.xx_starts(xpd_normal, xpd_i, "<!entity") is yes then
                set xpd_err to yq_xml.xx_error(xpd_normal, xpd_i, "XML entity declarations are not supported")
                give back {ok: no, docs: [], records: [], errors: [{message: xpd_err.message, line: xpd_err.line, column: xpd_err.column}], message: xpd_err.message}
            else
                set xpd_go to no
            end
        end
        if xpd_i >= length(xpd_normal) then
            give back {ok: no, docs: [], records: [], errors: [{message: "empty XML document", line: 1, column: 1}], message: "empty XML document"}
        end
        set xpd_root to yq_xml.xx_parse_element(xpd_normal, xpd_i, 0, xx_ctx)
        if xpd_root.ok is no then
            give back {ok: no, docs: [], records: [], errors: [{message: xpd_root.message, line: xpd_root.line, column: xpd_root.column}], message: xpd_root.message}
        end
        set xpd_tail to xpd_root.next
        set xpd_tail_go to yes
        while xpd_tail_go is yes
            set xpd_tail to yq_xml.xx_skip_space(xpd_normal, xpd_tail)
            if yq_xml.xx_starts(xpd_normal, xpd_tail, "<!--") is yes then
                set xpd_tail_comment to yq_xml.xx_skip_markup(xpd_normal, xpd_tail, "<!--", "-->")
                if xpd_tail_comment.ok is no then
                    set xpd_err to yq_xml.xx_error(xpd_normal, xpd_tail, xpd_tail_comment.message)
                    give back {ok: no, docs: [], records: [], errors: [{message: xpd_err.message, line: xpd_err.line, column: xpd_err.column}], message: xpd_err.message}
                end
                set xpd_tail to xpd_tail_comment.next
            else if yq_xml.xx_starts(xpd_normal, xpd_tail, "<?") is yes then
                set xpd_tail_pi to yq_xml.xx_skip_markup(xpd_normal, xpd_tail, "<?", "?>")
                if xpd_tail_pi.ok is no then
                    set xpd_err to yq_xml.xx_error(xpd_normal, xpd_tail, xpd_tail_pi.message)
                    give back {ok: no, docs: [], records: [], errors: [{message: xpd_err.message, line: xpd_err.line, column: xpd_err.column}], message: xpd_err.message}
                end
                if yq_xml.xx_pi_name_is_xml(xpd_normal, xpd_tail) is yes then
                    set xpd_err to yq_xml.xx_error(xpd_normal, xpd_tail, "XML declaration is only allowed once at the start of the document")
                    give back {ok: no, docs: [], records: [], errors: [{message: xpd_err.message, line: xpd_err.line, column: xpd_err.column}], message: xpd_err.message}
                end
                set xpd_tail to xpd_tail_pi.next
            else
                set xpd_tail_go to no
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
        if not is_text(xet_text) then
            set xet_text to to_text(xet_text)
        end
        set xet_out to text.replace(xet_text, "&", "&amp;")
        set xet_out to text.replace(xet_out, "<", "&lt;")
        set xet_out to text.replace(xet_out, ">", "&gt;")
        set xet_out to text.replace(xet_out, "\r", "&#13;")
        give back xet_out
    end

    to xx_escape_attr(xea_text)
        import yq_xml
        set xea_out to yq_xml.xx_escape_text(xea_text)
        set xea_out to text.replace(xea_out, "\"", "&quot;")
        set xea_out to text.replace(xea_out, "'", "&apos;")
        set xea_out to text.replace(xea_out, "\n", "&#10;")
        set xea_out to text.replace(xea_out, "\t", "&#9;")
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

    to xx_text_bytes(xtb_text)
        if not is_text(xtb_text) then
            give back 0
        end
        if regex.is_match(xtb_text, "[^\\x00-\\x7F]") is no then
            give back length(xtb_text)
        end
        set xtb_total to 0
        set xtb_len to length(xtb_text)
        set xtb_i to 0
        while xtb_i < xtb_len
            set xtb_take to xtb_len - xtb_i
            if xtb_take > 16384 then
                set xtb_take to 16384
            end
            set xtb_chunk to text.slice(xtb_text, xtb_i, xtb_take)
            try
                set xtb_total to xtb_total + length(bytes.from_text(xtb_chunk))
            catch error
                set xtb_total to xtb_total + xtb_take
            end
            set xtb_i to xtb_i + xtb_take
        end
        give back xtb_total
    end

    to xx_repeat(xr_text, xr_n)
        if not is_text(xr_text) or not is_number(xr_n) then
            give back ""
        end
        if math.floor(xr_n) is not xr_n then
            give back ""
        end
        if xr_n <= 0 or xr_n > 100000 then
            give back ""
        end
        if length(xr_text) * xr_n > 1000000 then
            give back ""
        end
        set xr_out to []
        set xr_i to 0
        while xr_i < xr_n
            set xr_out to push(xr_out, xr_text)
            set xr_i to xr_i + 1
        end
        give back text.join(xr_out, "")
    end

    to xx_emit_element(xs_name, xs_value, xs_indent, xs_lines, xx_ctx)
        import yq_xml
        import yq_yaml
        if yq_xml.xx_output_error(xx_ctx) is not "" then
            give back xs_lines
        end
        if xs_indent > XX_MAX_DEPTH * 2 then
            yq_xml.xx_set_error(xx_ctx, "XML nesting exceeds " + to_text(XX_MAX_DEPTH))
            give back xs_lines
        end
        set xs_pad to yq_xml.xx_repeat(" ", xs_indent)
        if is_list(xs_value) then
            set xs_out to xs_lines
            set xs_i to 0
            while xs_i < length(xs_value)
                if yq_xml.xx_push(xx_ctx, {name: xs_name, value: xs_value, indent: xs_indent, lines: xs_lines, out: xs_out, i: xs_i, pad: xs_pad}) is no then
                    yq_xml.xx_set_error(xx_ctx, "XML serializer nesting exceeds " + to_text(XX_MAX_FRAMES) + " frames")
                    give back xs_out
                end
                set xs_tmp to yq_xml.xx_emit_element(xs_name, xs_value[xs_i], xs_indent, xs_out, xx_ctx)
                set xs_frame to yq_xml.xx_pop(xx_ctx)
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
            set xs_nodes to nothing
            set xs_k to 0
            while xs_k < length(xs_keys)
                set xs_key to xs_keys[xs_k]
                set xs_child to collections.field(xs_value, xs_key)
                if xs_key is "+content" then
                    set xs_content to xs_child
                else if xs_key is "+nodes" then
                    set xs_nodes to xs_child
                else if text.starts_with(xs_key, "+@") is yes then
                    set xs_attrs to push(xs_attrs, {name: text.slice(xs_key, 2, length(xs_key) - 2), value: xs_child})
                else
                    set xs_children to push(xs_children, {name: xs_key, value: xs_child})
                end
                set xs_k to xs_k + 1
            end
            set xs_attr_parts to []
            set xs_a to 0
            while xs_a < length(xs_attrs)
                set xs_attr_parts to push(xs_attr_parts, " " + xs_attrs[xs_a].name + "=\"" + yq_xml.xx_escape_attr(yq_xml.xx_scalar_text(xs_attrs[xs_a].value)) + "\"")
                set xs_a to xs_a + 1
            end
            set xs_attr_text to text.join(xs_attr_parts, "")
            if xs_nodes is not nothing and is_list(xs_nodes) then
                give back push(xs_lines, xs_pad + "<" + xs_name + xs_attr_text + ">" + yq_xml.xx_inline_nodes(xs_nodes) + "</" + xs_name + ">")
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
                if yq_xml.xx_push(xx_ctx, {name: xs_name, value: xs_value, indent: xs_indent, lines: xs_lines, out: xs_out, c: xs_c, pad: xs_pad, children: xs_children, content: xs_content, attrs: xs_attrs}) is no then
                    yq_xml.xx_set_error(xx_ctx, "XML serializer nesting exceeds " + to_text(XX_MAX_FRAMES) + " frames")
                    give back xs_out
                end
                set xs_tmp2 to yq_xml.xx_emit_element(xs_child_name, xs_child_value, xs_indent + 2, xs_out, xx_ctx)
                set xs_frame2 to yq_xml.xx_pop(xx_ctx)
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

    to xx_inline_element(xi_name, xi_value, xi_depth)
        import yq_xml
        if xi_depth > XX_MAX_DEPTH then
            give back ""
        end
        if is_list(xi_value) then
            set xi_parts to []
            for each xi_item in xi_value
                set xi_parts to push(xi_parts, yq_xml.xx_inline_element(xi_name, xi_item, xi_depth + 1))
            end
            give back text.join(xi_parts, "")
        end
        if is_record(xi_value) then
            set xi_attr_parts to []
            set xi_nodes to nothing
            set xi_content to nothing
            set xi_inner_parts to []
            for each xi_key in keys(xi_value)
                set xi_child to collections.field(xi_value, xi_key)
                if xi_key is "+content" then
                    set xi_content to xi_child
                else if xi_key is "+nodes" then
                    set xi_nodes to xi_child
                else if text.starts_with(xi_key, "+@") is yes then
                    set xi_attr_parts to push(xi_attr_parts, " " + text.slice(xi_key, 2, length(xi_key) - 2) + "=\"" + yq_xml.xx_escape_attr(yq_xml.xx_scalar_text(xi_child)) + "\"")
                else
                    if is_list(xi_child) then
                        for each xi_repeat in xi_child
                            set xi_inner_parts to push(xi_inner_parts, yq_xml.xx_inline_element(xi_key, xi_repeat, xi_depth + 1))
                        end
                    else
                        set xi_inner_parts to push(xi_inner_parts, yq_xml.xx_inline_element(xi_key, xi_child, xi_depth + 1))
                    end
                end
            end
            set xi_attrs to text.join(xi_attr_parts, "")
            if xi_nodes is not nothing and is_list(xi_nodes) then
                give back "<" + xi_name + xi_attrs + ">" + yq_xml.xx_inline_nodes(xi_nodes) + "</" + xi_name + ">"
            end
            if length(xi_inner_parts) is 0 then
                if xi_content is nothing then
                    give back "<" + xi_name + xi_attrs + "></" + xi_name + ">"
                end
                give back "<" + xi_name + xi_attrs + ">" + yq_xml.xx_escape_text(yq_xml.xx_scalar_text(xi_content)) + "</" + xi_name + ">"
            end
            give back "<" + xi_name + xi_attrs + ">" + text.join(xi_inner_parts, "") + "</" + xi_name + ">"
        end
        give back "<" + xi_name + ">" + yq_xml.xx_escape_text(yq_xml.xx_scalar_text(xi_value)) + "</" + xi_name + ">"
    end

    to xx_inline_nodes(xn_nodes)
        import yq_xml
        set xn_parts to []
        for each xn_node in xn_nodes
            if is_record(xn_node) then
                if xn_node.kind is "text" then
                    set xn_parts to push(xn_parts, yq_xml.xx_escape_text(yq_xml.xx_scalar_text(xn_node.value)))
                else if xn_node.kind is "elem" then
                    set xn_parts to push(xn_parts, yq_xml.xx_inline_element(xn_node.name, xn_node.value, 0))
                end
            end
        end
        give back text.join(xn_parts, "")
    end

    to xx_scalar_validation_error(xs_value)
        import yq_xml
        if is_text(xs_value) or is_number(xs_value) or xs_value is yes or xs_value is no or xs_value is nothing then
            give back yq_xml.xx_control_error(yq_xml.xx_scalar_text(xs_value))
        end
        give back "XML scalar value must be text, a number, a boolean or null"
    end

    to xx_charge_text_output(xcto_ctx, xcto_value)
        import yq_xml
        set xcto_text to yq_xml.xx_scalar_text(xcto_value)
        if yq_xml.xx_text_bytes(xcto_text) > XX_MAX_OUTPUT_BYTES then
            give back "XML output exceeds " + to_text(XX_MAX_OUTPUT_BYTES) + " bytes"
        end
        set xcto_escaped to yq_xml.xx_escape_text(xcto_text)
        if yq_xml.xx_output_charge(xcto_ctx, yq_xml.xx_text_bytes(xcto_escaped)) is no then
            give back yq_xml.xx_output_error(xcto_ctx)
        end
        give back ""
    end
    to xx_charge_attr_output(xcao_ctx, xcao_name, xcao_value)
        import yq_xml
        set xcao_text to yq_xml.xx_scalar_text(xcao_value)
        if yq_xml.xx_text_bytes(xcao_text) > XX_MAX_OUTPUT_BYTES then
            give back "XML output exceeds " + to_text(XX_MAX_OUTPUT_BYTES) + " bytes"
        end
        set xcao_escaped to yq_xml.xx_escape_attr(xcao_text)
        if yq_xml.xx_output_charge(xcao_ctx, yq_xml.xx_text_bytes(xcao_name) + yq_xml.xx_text_bytes(xcao_escaped) + 4) is no then
            give back yq_xml.xx_output_error(xcao_ctx)
        end
        give back ""
    end

    to xx_scalar_kind_error(xs_value)
        if is_text(xs_value) or is_number(xs_value) or xs_value is yes or xs_value is no or xs_value is nothing then
            give back ""
        end
        give back "XML scalar value must be text, a number, a boolean or null"
    end

    to xx_validate_scalar_output(xv_value, xv_mode, xx_ctx)
        import yq_xml
        set xv_kind_err to yq_xml.xx_scalar_kind_error(xv_value)
        if xv_kind_err is not "" then
            give back xv_kind_err
        end
        set xv_raw to yq_xml.xx_scalar_text(xv_value)
        if yq_xml.xx_text_bytes(xv_raw) > XX_MAX_OUTPUT_BYTES then
            give back "XML output exceeds " + to_text(XX_MAX_OUTPUT_BYTES) + " bytes"
        end
        if xv_mode is "attr" then
            // Standalone callers have no attribute name; tree validation uses
            // xx_validate_attr_output below so the serialized name bytes are
            // charged too.
            if yq_xml.xx_output_charge(xx_ctx, yq_xml.xx_text_bytes(yq_xml.xx_escape_attr(xv_raw)) + 4) is no then
                give back yq_xml.xx_output_error(xx_ctx)
            end
        else
            if yq_xml.xx_output_charge(xx_ctx, yq_xml.xx_text_bytes(yq_xml.xx_escape_text(xv_raw))) is no then
                give back yq_xml.xx_output_error(xx_ctx)
            end
        end
        give back yq_xml.xx_control_error(xv_raw)
    end

    to xx_validate_attr_output(xva_name, xva_value, xx_ctx)
        import yq_xml
        set xva_kind_err to yq_xml.xx_scalar_kind_error(xva_value)
        if xva_kind_err is not "" then
            give back xva_kind_err
        end
        set xva_raw to yq_xml.xx_scalar_text(xva_value)
        if yq_xml.xx_text_bytes(xva_raw) > XX_MAX_OUTPUT_BYTES then
            give back "XML output exceeds " + to_text(XX_MAX_OUTPUT_BYTES) + " bytes"
        end
        set xva_charge_err to yq_xml.xx_charge_attr_output(xx_ctx, xva_name, xva_value)
        if xva_charge_err is not "" then
            give back xva_charge_err
        end
        give back yq_xml.xx_control_error(xva_raw)
    end

    to xx_validate_tree(xv_name, xv_value, xv_depth, xx_ctx)
        import yq_xml
        if xv_depth > XX_MAX_DEPTH then
            give back "XML nesting exceeds " + to_text(XX_MAX_DEPTH)
        end
        if yq_xml.xx_charge_node(xx_ctx) is no then
            give back "XML document exceeds " + to_text(XX_MAX_TOTAL_NODES) + " nodes"
        end
        set xv_name_err to yq_xml.xx_name_error(xv_name)
        if xv_name_err is not "" then
            give back "invalid XML element name '" + to_text(xv_name) + "'"
        end
        if yq_xml.xx_output_charge(xx_ctx, 2 * yq_xml.xx_text_bytes(to_text(xv_name)) + 5) is no then
            give back yq_xml.xx_output_error(xx_ctx)
        end
        if is_list(xv_value) then
            if length(xv_value) > XX_MAX_CHILDREN then
                give back "XML element <" + to_text(xv_name) + "> exceeds " + to_text(XX_MAX_CHILDREN) + " child elements"
            end
            for each xv_item in xv_value
                set xv_err to yq_xml.xx_validate_tree(xv_name, xv_item, xv_depth + 1, xx_ctx)
                if xv_err is not "" then
                    give back xv_err
                end
            end
            give back ""
        end
        if is_record(xv_value) then
            set xv_child_count to 0
            set xv_attr_count to 0
            set xv_node_count to 0
            set xv_has_nodes to no
            set xv_has_content to no
            for each xv_count_key in keys(xv_value)
                if xv_count_key is not "+content" and xv_count_key is not "+nodes" and text.starts_with(xv_count_key, "+@") is no then
                    set xv_child_count to xv_child_count + 1
                end
                if text.starts_with(xv_count_key, "+@") is yes then
                    set xv_attr_count to xv_attr_count + 1
                end
                if xv_count_key is "+content" then
                    set xv_has_content to yes
                end
                if xv_count_key is "+nodes" then
                    set xv_has_nodes to yes
                    set xv_count_val to collections.field(xv_value, xv_count_key)
                    if is_list(xv_count_val) then
                        set xv_node_count to length(xv_count_val)
                    end
                end
            end
            if xv_child_count > XX_MAX_CHILDREN then
                give back "XML element <" + to_text(xv_name) + "> exceeds " + to_text(XX_MAX_CHILDREN) + " child elements"
            end
            if xv_attr_count > XX_MAX_ATTRS then
                give back "XML element <" + to_text(xv_name) + "> exceeds " + to_text(XX_MAX_ATTRS) + " attributes"
            end
            if xv_node_count > XX_MAX_NODES then
                give back "XML element <" + to_text(xv_name) + "> exceeds " + to_text(XX_MAX_NODES) + " nodes"
            end
            if xv_has_nodes is yes and xv_has_content is yes then
                give back "XML element <" + to_text(xv_name) + "> cannot combine +nodes with +content"
            end
            if xv_has_content is yes and xv_child_count > 0 then
                give back "XML element <" + to_text(xv_name) + "> cannot combine +content with child elements"
            end
            if xv_has_nodes is yes and xv_child_count > 0 then
                // Parsed mixed-content elements carry both a synchronized +nodes
                // list and named child accessors. Allow that representation only
                // when every child accessor is fully represented by the nodes;
                // otherwise serialization would silently discard child data.
                set xv_nodes_val to collections.field(xv_value, "+nodes")
                if not is_list(xv_nodes_val) then
                    give back "XML element <" + to_text(xv_name) + "> cannot combine +nodes with child elements"
                end
                for each xv_ckey in keys(xv_value)
                    if xv_ckey is not "+content" and xv_ckey is not "+nodes" and text.starts_with(xv_ckey, "+@") is no then
                        set xv_cval to collections.field(xv_value, xv_ckey)
                        set xv_expected to []
                        if is_list(xv_cval) then
                            set xv_expected to xv_cval
                        else
                            set xv_expected to [xv_cval]
                        end
                        set xv_got to []
                        for each xv_n in xv_nodes_val
                            if is_record(xv_n) and xv_n.kind is "elem" and xv_n.name is xv_ckey then
                                set xv_got to push(xv_got, xv_n.value)
                            end
                        end
                        if length(xv_got) is not length(xv_expected) then
                            give back "XML element <" + to_text(xv_name) + "> cannot combine +nodes with mismatched child elements"
                        end
                        set xv_ci to 0
                        while xv_ci < length(xv_expected)
                            if xv_got[xv_ci] is not xv_expected[xv_ci] then
                                give back "XML element <" + to_text(xv_name) + "> cannot combine +nodes with mismatched child elements"
                            end
                            set xv_ci to xv_ci + 1
                        end
                    end
                end
            end
            for each xv_key in keys(xv_value)
                set xv_child to collections.field(xv_value, xv_key)
                if xv_key is "+content" then
                    if is_record(xv_child) or is_list(xv_child) then
                        give back "XML +content must be a scalar"
                    end
                    set xv_content_err to yq_xml.xx_validate_scalar_output(xv_child, "text", xx_ctx)
                    if xv_content_err is not "" then
                        give back xv_content_err
                    end
                else if xv_key is "+nodes" then
                    if not is_list(xv_child) then
                        give back "XML +nodes must be a list"
                    end
                    for each xv_node in xv_child
                        if not is_record(xv_node) then
                            give back "XML +nodes entries must be text or elem records"
                        end
                        if xv_node.kind is not "text" and xv_node.kind is not "elem" then
                            give back "XML +nodes entries must be text or elem records"
                        end
                        if xv_node.kind is "text" then
                            if yq_xml.xx_charge_node(xx_ctx) is no then
                                give back "XML document exceeds " + to_text(XX_MAX_TOTAL_NODES) + " nodes"
                            end
                            set xv_node_err to yq_xml.xx_validate_scalar_output(xv_node.value, "text", xx_ctx)
                            if xv_node_err is not "" then
                                give back xv_node_err
                            end
                        else
                            set xv_nerr to yq_xml.xx_validate_tree(xv_node.name, xv_node.value, xv_depth + 1, xx_ctx)
                            if xv_nerr is not "" then
                                give back xv_nerr
                            end
                        end
                    end
                else if text.starts_with(xv_key, "+@") is yes then
                    set xv_attr to text.slice(xv_key, 2, length(xv_key) - 2)
                    set xv_attr_err to yq_xml.xx_name_error(xv_attr)
                    if xv_attr_err is not "" then
                        give back "invalid XML attribute name '" + xv_attr + "'"
                    end
                    if is_record(xv_child) or is_list(xv_child) then
                        give back "XML attribute '" + xv_attr + "' must be a scalar"
                    end
                    if yq_xml.xx_charge_attr(xx_ctx) is no then
                        give back "XML document exceeds " + to_text(XX_MAX_TOTAL_ATTRS) + " attributes"
                    end
                    set xv_at_err to yq_xml.xx_validate_attr_output(xv_attr, xv_child, xx_ctx)
                    if xv_at_err is not "" then
                        give back xv_at_err
                    end
                else
                    set xv_cerr to yq_xml.xx_validate_tree(xv_key, xv_child, xv_depth + 1, xx_ctx)
                    if xv_cerr is not "" then
                        give back xv_cerr
                    end
                end
            end
            give back ""
        end
        set xv_st_err to yq_xml.xx_validate_scalar_output(xv_value, "text", xx_ctx)
        if xv_st_err is not "" then
            give back xv_st_err
        end
        give back ""
    end

    to xx_stringify_checked(xs_value)
        import yq_xml
        import jq_core
        set xs_finite to jq_core.jq_finite_error(xs_value)
        if xs_finite is not "" then
            give back {ok: no, output: "", message: xs_finite}
        end
        set xs_ctx to yq_xml.xx_pool_acquire()
        try
            yq_xml.xx_ctx_reset(xs_ctx)
            give back yq_xml.xx_stringify_checked_ctx(xs_value, xs_ctx)
        finally
            yq_xml.xx_pool_release(xs_ctx)
        end
    end

    to xx_stringify_checked_ctx(xs_value, xx_ctx)
        import yq_xml
        if not is_record(xs_value) then
            give back {ok: no, output: "", message: "XML output requires a record with exactly one root element"}
        end
        set xs_keys to keys(xs_value)
        if length(xs_keys) is not 1 then
            give back {ok: no, output: "", message: "XML output requires exactly one root element"}
        end
        set xs_root to xs_keys[0]
        if text.starts_with(xs_root, "+@") is yes or xs_root is "+content" or xs_root is "+nodes" then
            give back {ok: no, output: "", message: "XML output cannot serialize the pseudo-field " + xs_root}
        end
        set xs_validation to yq_xml.xx_validate_tree(xs_root, collections.field(xs_value, xs_root), 0, xx_ctx)
        if xs_validation is not "" then
            give back {ok: no, output: "", message: xs_validation}
        end
        set xs_lines to yq_xml.xx_emit_element(xs_root, collections.field(xs_value, xs_root), 0, [], xx_ctx)
        set xs_emit_error to yq_xml.xx_output_error(xx_ctx)
        if xs_emit_error is not "" then
            give back {ok: no, output: "", message: xs_emit_error}
        end
        set xs_output to text.join(xs_lines, "\n") + "\n"
        if yq_xml.xx_text_bytes(xs_output) > XX_MAX_OUTPUT_BYTES then
            give back {ok: no, output: "", message: "XML output exceeds " + to_text(XX_MAX_OUTPUT_BYTES) + " bytes"}
        end
        give back {ok: yes, output: xs_output, message: ""}
    end

    to xx_stringify(xs_value)
        set xs_checked to xx_stringify_checked(xs_value)
        give back xs_checked.output
    end

    export all
end
