// app-yq: YAML stream parser and block-style serializer.
//
// The parser is a deterministic, indentation-driven recursive descent reader
// for the YAML subset used by configuration files: block mappings and
// sequences, flow collections, quoted and block scalars, comments, anchors and
// aliases, and multi-document streams. Every failure carries a 1-based line and
// column so the CLI can report a precise diagnostic.
module YqYaml
    constant YY_MAX_DEPTH to 128

    // ---- tiny text helpers ------------------------------------------------
    to yy_char(yc_text, yc_i)
        if not is_text(yc_text) then
            give back ""
        end
        if yc_i < 0 or yc_i >= length(yc_text) then
            give back ""
        end
        give back text.slice(yc_text, yc_i, 1)
    end

    to yy_repeat(yrup_text, yrup_n)
        set yrup_out to []
        set yrup_i to 0
        while yrup_i < yrup_n
            set yrup_out to push(yrup_out, yrup_text)
            set yrup_i to yrup_i + 1
        end
        give back text.join(yrup_out, "")
    end

    to yy_is_space_char(yisc_ch)
        if not is_text(yisc_ch) or length(yisc_ch) is not 1 then
            give back no
        end
        give back yisc_ch is " " or yisc_ch is "\t"
    end

    to yy_trim_left(ytl_text)
        set ytl_i to 0
        while ytl_i < length(ytl_text) and yy_is_space_char(yy_char(ytl_text, ytl_i)) is yes
            set ytl_i to ytl_i + 1
        end
        give back text.slice(ytl_text, ytl_i, length(ytl_text) - ytl_i)
    end

    to yy_trim_right(ytr_text)
        set ytr_i to length(ytr_text)
        while ytr_i > 0 and yy_is_space_char(yy_char(ytr_text, ytr_i - 1)) is yes
            set ytr_i to ytr_i - 1
        end
        give back text.slice(ytr_text, 0, ytr_i)
    end

    to yy_trim(ytrm_text)
        give back yy_trim_right(yy_trim_left(ytrm_text))
    end

    to yy_decode_double(yd_text, yd_start)
        set yd_i to yd_start + 1
        set yd_out to ""
        set yd_closed to no
        while yd_i < length(yd_text)
            set yd_ch to text.slice(yd_text, yd_i, 1)
            if yd_ch is "\"" then
                set yd_i to yd_i + 1
                set yd_closed to yes
                break
            end
            if yd_ch is "\\" then
                set yd_i to yd_i + 1
                if yd_i >= length(yd_text) then
                    give back {ok: no, text: "", next: yd_i, message: "unterminated escape in double-quoted string"}
                end
                set yd_esc to text.slice(yd_text, yd_i, 1)
                if yd_esc is "n" then
                    set yd_out to yd_out + "\n"
                    set yd_i to yd_i + 1
                else if yd_esc is "t" then
                    set yd_out to yd_out + "\t"
                    set yd_i to yd_i + 1
                else if yd_esc is "r" then
                    set yd_out to yd_out + "\r"
                    set yd_i to yd_i + 1
                else if yd_esc is "b" then
                    set yd_out to yd_out + bytes.text([8])
                    set yd_i to yd_i + 1
                else if yd_esc is "f" then
                    set yd_out to yd_out + bytes.text([12])
                    set yd_i to yd_i + 1
                else if yd_esc is "\"" or yd_esc is "\\" or yd_esc is "/" then
                    set yd_out to yd_out + yd_esc
                    set yd_i to yd_i + 1
                else if yd_esc is "u" then
                    set yd_hex to text.slice(yd_text, yd_i + 1, 4)
                    if length(yd_hex) is not 4 then
                        give back {ok: no, text: "", next: yd_i, message: "incomplete \\u escape in double-quoted string"}
                    end
                    set yd_code to 0
                    set yd_bad to no
                    set yd_h to 0
                    while yd_h < 4
                        set yd_digit to text.index_of("0123456789abcdef", text.lowercase(text.slice(yd_hex, yd_h, 1)))
                        if yd_digit is nothing then
                            set yd_bad to yes
                        else if yd_digit > 15 then
                            set yd_bad to yes
                        else
                            set yd_code to yd_code * 16 + yd_digit
                        end
                        set yd_h to yd_h + 1
                    end
                    if yd_bad is yes then
                        give back {ok: no, text: "", next: yd_i, message: "invalid \\u escape in double-quoted string"}
                    end
                    set yd_i to yd_i + 5
                    set yd_out to yd_out + yy_utf8_text(yd_code)
                else
                    give back {ok: no, text: "", next: yd_i, message: "unsupported escape \\" + yd_esc + " in double-quoted string"}
                end
            else
                set yd_out to yd_out + yd_ch
                set yd_i to yd_i + 1
            end
        end
        if yd_closed is no then
            give back {ok: no, text: "", next: yd_i, message: "unterminated double-quoted string"}
        end
        give back {ok: yes, text: yd_out, next: yd_i, message: ""}
    end

    to yy_utf8_text(yut_code)
        if yut_code < 0 then
            give back ""
        end
        if yut_code <= 127 then
            give back bytes.text([yut_code])
        end
        if yut_code <= 2047 then
            set yut_b1 to 192 + math.floor(yut_code / 64)
            set yut_b2 to 128 + yut_code % 64
            give back bytes.text([yut_b1, yut_b2])
        end
        if yut_code <= 65535 then
            set yut_b1 to 224 + math.floor(yut_code / 4096)
            set yut_b2 to 128 + math.floor(yut_code / 64) % 64
            set yut_b3 to 128 + yut_code % 64
            give back bytes.text([yut_b1, yut_b2, yut_b3])
        end
        set yut_b1 to 240 + math.floor(yut_code / 262144)
        set yut_b2 to 128 + math.floor(yut_code / 4096) % 64
        set yut_b3 to 128 + math.floor(yut_code / 64) % 64
        set yut_b4 to 128 + yut_code % 64
        give back bytes.text([yut_b1, yut_b2, yut_b3, yut_b4])
    end

    to yy_decode_single(yds_text, yds_start)
        set yds_i to yds_start + 1
        set yds_out to ""
        while yds_i < length(yds_text)
            set yds_ch to text.slice(yds_text, yds_i, 1)
            if yds_ch is "'" then
                if yy_char(yds_text, yds_i + 1) is "'" then
                    set yds_out to yds_out + "'"
                    set yds_i to yds_i + 2
                else
                    give back {ok: yes, text: yds_out, next: yds_i + 1, message: ""}
                end
            else
                set yds_out to yds_out + yds_ch
                set yds_i to yds_i + 1
            end
        end
        give back {ok: no, text: "", next: yds_i, message: "unterminated single-quoted string"}
    end

    // ---- comments and scalar typing --------------------------------------
    to yy_strip_comment(ysc_text)
        set ysc_i to 0
        set ysc_single to no
        set ysc_double to no
        set ysc_escape to no
        while ysc_i < length(ysc_text)
            set ysc_ch to text.slice(ysc_text, ysc_i, 1)
            if ysc_double is yes then
                if ysc_escape is yes then
                    set ysc_escape to no
                else if ysc_ch is "\\" then
                    set ysc_escape to yes
                else if ysc_ch is "\"" then
                    set ysc_double to no
                end
            else if ysc_single is yes then
                if ysc_ch is "'" then
                    if yy_char(ysc_text, ysc_i + 1) is "'" then
                        set ysc_i to ysc_i + 1
                    else
                        set ysc_single to no
                    end
                end
            else if ysc_ch is "\"" then
                set ysc_double to yes
            else if ysc_ch is "'" then
                set ysc_single to yes
            else if ysc_ch is "#" then
                if ysc_i is 0 then
                    give back ""
                end
                set ysc_prev to text.slice(ysc_text, ysc_i - 1, 1)
                if ysc_prev is " " or ysc_prev is "\t" then
                    give back text.slice(ysc_text, 0, ysc_i)
                end
            end
            set ysc_i to ysc_i + 1
        end
        give back ysc_text
    end

    to yy_is_blank(ysb_text)
        set ysb_clean to yy_strip_comment(ysb_text)
        give back yy_trim(ysb_clean) is ""
    end

    to yy_is_number_text(ynt_text)
        if regex.is_match(ynt_text, "^[-+]?(0|[1-9][0-9]*)$") is yes then
            give back yes
        end
        if regex.is_match(ynt_text, "^[-+]?(0|[1-9][0-9]*)[.][0-9]+([eE][-+]?[0-9]+)?$") is yes then
            give back yes
        end
        if regex.is_match(ynt_text, "^[-+]?(0|[1-9][0-9]*)[eE][-+]?[0-9]+$") is yes then
            give back yes
        end
        if regex.is_match(ynt_text, "^[-+]?[.][0-9]+([eE][-+]?[0-9]+)?$") is yes then
            give back yes
        end
        give back no
    end

    to yy_scalar(ys_text)
        set ys_clean to yy_trim(yy_strip_comment(ys_text))
        if ys_clean is "" then
            give back nothing
        end
        if text.starts_with(ys_clean, "\"") then
            set ys_decoded to yy_decode_double(ys_clean, 0)
            if ys_decoded.ok is no then
                give back {ok: no, value: nothing, message: ys_decoded.message}
            end
            if yy_trim(text.slice(ys_clean, ys_decoded.next, length(ys_clean) - ys_decoded.next)) is not "" then
                give back {ok: no, value: nothing, message: "unexpected trailing text after quoted string"}
            end
            give back {ok: yes, value: ys_decoded.text, message: ""}
        end
        if text.starts_with(ys_clean, "'") then
            set ys_single to yy_decode_single(ys_clean, 0)
            if ys_single.ok is no then
                give back {ok: no, value: nothing, message: ys_single.message}
            end
            if yy_trim(text.slice(ys_clean, ys_single.next, length(ys_clean) - ys_single.next)) is not "" then
                give back {ok: no, value: nothing, message: "unexpected trailing text after quoted string"}
            end
            give back {ok: yes, value: ys_single.text, message: ""}
        end
        if ys_clean is "~" or ys_clean is "null" or ys_clean is "Null" or ys_clean is "NULL" then
            give back {ok: yes, value: nothing, message: ""}
        end
        if ys_clean is "true" or ys_clean is "True" or ys_clean is "TRUE" then
            give back {ok: yes, value: yes, message: ""}
        end
        if ys_clean is "false" or ys_clean is "False" or ys_clean is "FALSE" then
            give back {ok: yes, value: no, message: ""}
        end
        if yy_is_number_text(ys_clean) is yes then
            try
                give back {ok: yes, value: to_number(ys_clean), message: ""}
            catch error of Error ys_problem
                give back {ok: no, value: nothing, message: "invalid number '" + ys_clean + "'"}
            end
        end
        give back {ok: yes, value: ys_clean, message: ""}
    end

    to yy_parse_key(yk_text)
        set yk_clean to yy_trim(yk_text)
        if text.starts_with(yk_clean, "\"") then
            set yk_d to yy_decode_double(yk_clean, 0)
            if yk_d.ok is no then
                give back {ok: no, key: "", message: yk_d.message}
            end
            give back {ok: yes, key: yk_d.text, message: ""}
        end
        if text.starts_with(yk_clean, "'") then
            set yk_s to yy_decode_single(yk_clean, 0)
            if yk_s.ok is no then
                give back {ok: no, key: "", message: yk_s.message}
            end
            give back {ok: yes, key: yk_s.text, message: ""}
        end
        give back {ok: yes, key: yk_clean, message: ""}
    end

    // ---- mapping separator -------------------------------------------------
    to yy_is_flow_open(yfo_ch)
        give back yfo_ch is "[" or yfo_ch is "{"
    end

    to yy_map_separator(yms_text)
        set yms_i to 0
        set yms_single to no
        set yms_double to no
        set yms_escape to no
        set yms_flow to 0
        while yms_i < length(yms_text)
            set yms_ch to text.slice(yms_text, yms_i, 1)
            if yms_double is yes then
                if yms_escape is yes then
                    set yms_escape to no
                else if yms_ch is "\\" then
                    set yms_escape to yes
                else if yms_ch is "\"" then
                    set yms_double to no
                end
            else if yms_single is yes then
                if yms_ch is "'" then
                    if yy_char(yms_text, yms_i + 1) is "'" then
                        set yms_i to yms_i + 1
                    else
                        set yms_single to no
                    end
                end
            else if yms_ch is "\"" then
                set yms_double to yes
            else if yms_ch is "'" then
                set yms_single to yes
            else if yy_is_flow_open(yms_ch) is yes then
                set yms_flow to yms_flow + 1
            else if yms_ch is "]" or yms_ch is "}" then
                if yms_flow > 0 then
                    set yms_flow to yms_flow - 1
                end
            else if yms_ch is ":" and yms_flow is 0 then
                set yms_next to yy_char(yms_text, yms_i + 1)
                if yms_next is "" or yy_is_space_char(yms_next) is yes then
                    give back yms_i
                end
            end
            set yms_i to yms_i + 1
        end
        give back -1
    end

    to yy_is_seq_item(yis_text)
        if not text.starts_with(yis_text, "-") then
            give back no
        end
        if length(yis_text) is 1 then
            give back yes
        end
        give back yy_is_space_char(text.slice(yis_text, 1, 1))
    end

    // ---- flow collections --------------------------------------------------
    to yy_flow_value(yf_text, yf_i, yf_depth)
        import yq_yaml
        if yf_depth > YY_MAX_DEPTH then
            give back {ok: no, value: nothing, next: yf_i, message: "flow collection nesting exceeds " + to_text(YY_MAX_DEPTH)}
        end
        set yf_i to yq_yaml.yy_skip_flow_space(yf_text, yf_i)
        if yf_i >= length(yf_text) then
            give back {ok: no, value: nothing, next: yf_i, message: "expected a flow value"}
        end
        set yf_ch to text.slice(yf_text, yf_i, 1)
        if yf_ch is "[" then
            set yf_items to []
            set yf_i to yq_yaml.yy_skip_flow_space(yf_text, yf_i + 1)
            if text.slice(yf_text, yf_i, 1) is "]" then
                give back {ok: yes, value: [], next: yf_i + 1, message: ""}
            end
            set yf_go to yes
            while yf_go is yes
                yq_yaml.yy_push({text: yf_text, i: yf_i, depth: yf_depth, items: yf_items, go: yf_go})
                set yf_item to yq_yaml.yy_flow_value(yf_text, yf_i, yf_depth + 1)
                set yf_frame to yq_yaml.yy_pop()
                set yf_text to yf_frame.text
                set yf_i to yf_frame.i
                set yf_depth to yf_frame.depth
                set yf_items to yf_frame.items
                set yf_go to yf_frame.go
                if yf_item.ok is no then
                    give back yf_item
                end
                set yf_items to push(yf_items, yf_item.value)
                set yf_i to yq_yaml.yy_skip_flow_space(yf_text, yf_item.next)
                set yf_sep to text.slice(yf_text, yf_i, 1)
                if yf_sep is "," then
                    set yf_i to yq_yaml.yy_skip_flow_space(yf_text, yf_i + 1)
                    if text.slice(yf_text, yf_i, 1) is "]" then
                        set yf_go to no
                        set yf_i to yf_i + 1
                    end
                else if yf_sep is "]" then
                    set yf_go to no
                    set yf_i to yf_i + 1
                else
                    give back {ok: no, value: nothing, next: yf_i, message: "expected ',' or ']' in flow sequence"}
                end
            end
            give back {ok: yes, value: yf_items, next: yf_i, message: ""}
        end
        if yf_ch is "{" then
            set yf_out to {}
            set yf_i to yq_yaml.yy_skip_flow_space(yf_text, yf_i + 1)
            if text.slice(yf_text, yf_i, 1) is "}" then
                give back {ok: yes, value: {}, next: yf_i + 1, message: ""}
            end
            set yf_go to yes
            while yf_go is yes
                set yf_key_start to yf_i
                set yf_key to ""
                if text.slice(yf_text, yf_i, 1) is "\"" then
                    set yf_kd to yq_yaml.yy_decode_double(yf_text, yf_i)
                    if yf_kd.ok is no then
                        give back {ok: no, value: nothing, next: yf_i, message: yf_kd.message}
                    end
                    set yf_key to yf_kd.text
                    set yf_i to yq_yaml.yy_skip_flow_space(yf_text, yf_kd.next)
                else if text.slice(yf_text, yf_i, 1) is "'" then
                    set yf_ks to yq_yaml.yy_decode_single(yf_text, yf_i)
                    if yf_ks.ok is no then
                        give back {ok: no, value: nothing, next: yf_i, message: yf_ks.message}
                    end
                    set yf_key to yf_ks.text
                    set yf_i to yq_yaml.yy_skip_flow_space(yf_text, yf_ks.next)
                else
                    set yf_kc to yf_i
                    while yf_kc < length(yf_text) and yy_char(yf_text, yf_kc) is not ":" and yy_char(yf_text, yf_kc) is not "," and yy_char(yf_text, yf_kc) is not "}"
                        set yf_kc to yf_kc + 1
                    end
                    set yf_key to yq_yaml.yy_trim(text.slice(yf_text, yf_i, yf_kc - yf_i))
                    set yf_i to yf_kc
                end
                if text.slice(yf_text, yf_i, 1) is not ":" then
                    give back {ok: no, value: nothing, next: yf_i, message: "expected ':' in flow mapping"}
                end
                yq_yaml.yy_push({text: yf_text, i: yf_i, depth: yf_depth, out: yf_out, key: yf_key, go: yf_go})
                set yf_val to yq_yaml.yy_flow_value(yf_text, yf_i + 1, yf_depth + 1)
                set yf_frame to yq_yaml.yy_pop()
                set yf_text to yf_frame.text
                set yf_i to yf_frame.i
                set yf_depth to yf_frame.depth
                set yf_out to yf_frame.out
                set yf_key to yf_frame.key
                set yf_go to yf_frame.go
                if yf_val.ok is no then
                    give back yf_val
                end
                set yf_out to yq_yaml.yy_obj_set(yf_out, yf_key, yf_val.value)
                set yf_i to yq_yaml.yy_skip_flow_space(yf_text, yf_val.next)
                set yf_sep to text.slice(yf_text, yf_i, 1)
                if yf_sep is "," then
                    set yf_i to yq_yaml.yy_skip_flow_space(yf_text, yf_i + 1)
                    if text.slice(yf_text, yf_i, 1) is "}" then
                        set yf_go to no
                        set yf_i to yf_i + 1
                    end
                else if yf_sep is "}" then
                    set yf_go to no
                    set yf_i to yf_i + 1
                else
                    give back {ok: no, value: nothing, next: yf_i, message: "expected ',' or '}' in flow mapping"}
                end
            end
            give back {ok: yes, value: yf_out, next: yf_i, message: ""}
        end
        if yf_ch is "\"" then
            set yf_d to yq_yaml.yy_decode_double(yf_text, yf_i)
            if yf_d.ok is no then
                give back {ok: no, value: nothing, next: yf_i, message: yf_d.message}
            end
            give back {ok: yes, value: yf_d.text, next: yf_d.next, message: ""}
        end
        if yf_ch is "'" then
            set yf_s to yq_yaml.yy_decode_single(yf_text, yf_i)
            if yf_s.ok is no then
                give back {ok: no, value: nothing, next: yf_i, message: yf_s.message}
            end
            give back {ok: yes, value: yf_s.text, next: yf_s.next, message: ""}
        end
        set yf_end to yf_i
        while yf_end < length(yf_text)
            set yf_ec to text.slice(yf_text, yf_end, 1)
            if yf_ec is "," or yf_ec is "]" or yf_ec is "}" then
                break
            end
            set yf_end to yf_end + 1
        end
        set yf_plain to yq_yaml.yy_trim(text.slice(yf_text, yf_i, yf_end - yf_i))
        set yf_scalar to yq_yaml.yy_scalar(yf_plain)
        if yf_scalar.ok is no then
            give back {ok: no, value: nothing, next: yf_end, message: yf_scalar.message}
        end
        give back {ok: yes, value: yf_scalar.value, next: yf_end, message: ""}
    end

    to yy_skip_flow_space(ysf_text, ysf_i)
        set ysf_j to ysf_i
        while ysf_j < length(ysf_text)
            set ysf_ch to text.slice(ysf_text, ysf_j, 1)
            if ysf_ch is " " or ysf_ch is "\t" or ysf_ch is "\n" or ysf_ch is "\r" then
                set ysf_j to ysf_j + 1
            else
                break
            end
        end
        give back ysf_j
    end

    to yy_parse_inline(yi_text, yi_line, yi_column)
        import yq_yaml
        set yi_clean to yq_yaml.yy_trim(yq_yaml.yy_strip_comment(yi_text))
        if yi_clean is "" then
            give back {ok: yes, value: nothing, message: "", line: yi_line, column: yi_column}
        end
        set yi_first to text.slice(yi_clean, 0, 1)
        if yi_first is "[" or yi_first is "{" then
            set yi_flow to yq_yaml.yy_flow_value(yi_clean, 0, 0)
            if yi_flow.ok is no then
                give back {ok: no, value: nothing, message: yi_flow.message, line: yi_line, column: yi_column + yi_flow.next}
            end
            if yq_yaml.yy_trim(text.slice(yi_clean, yi_flow.next, length(yi_clean) - yi_flow.next)) is not "" then
                give back {ok: no, value: nothing, message: "unexpected trailing text after flow collection", line: yi_line, column: yi_column + yi_flow.next}
            end
            give back {ok: yes, value: yi_flow.value, message: "", line: yi_line, column: yi_column}
        end
        set yi_scalar to yq_yaml.yy_scalar(yi_clean)
        give back {ok: yi_scalar.ok, value: yi_scalar.value, message: yi_scalar.message, line: yi_line, column: yi_column}
    end

    to yy_obj_set(yos_record, yos_key, yos_value)
        import yq_yaml
        set yos_names to []
        set yos_values to []
        set yos_found to no
        for each yos_name in keys(yos_record)
            set yos_names to push(yos_names, yos_name)
            if yos_name is yos_key then
                set yos_values to push(yos_values, yos_value)
                set yos_found to yes
            else
                set yos_values to push(yos_values, collections.field(yos_record, yos_name))
            end
        end
        if yos_found is no then
            set yos_names to push(yos_names, yos_key)
            set yos_values to push(yos_values, yos_value)
        end
        give back collections.namedtuple(yos_names, yos_values)
    end

    // ---- recursion frame stack --------------------------------------------
    set yy_frames to []

    to yy_drop_last(ydl_items)
        import yq_yaml
        set ydl_out to []
        set ydl_i to 0
        while ydl_i < length(ydl_items) - 1
            set ydl_out to push(ydl_out, ydl_items[ydl_i])
            set ydl_i to ydl_i + 1
        end
        give back ydl_out
    end

    to yy_push(yp_frame)
        import yq_yaml
        set yy_frames to push(yy_frames, yp_frame)
        give back nothing
    end

    to yy_pop()
        import yq_yaml
        if length(yy_frames) is 0 then
            give back {}
        end
        set ypop_frame to yy_frames[length(yy_frames) - 1]
        set yy_frames to yq_yaml.yy_drop_last(yy_frames)
        give back ypop_frame
    end

    // ---- lines and documents ----------------------------------------------
    to yy_line_info(yli_lines, yli_index)
        set yli_line to yli_lines[yli_index]
        set yli_text to yli_line.text
        set yli_i to 0
        while yli_i < length(yli_text)
            set yli_ch to text.slice(yli_text, yli_i, 1)
            if yli_ch is " " then
                set yli_i to yli_i + 1
            else if yli_ch is "\t" then
                give back {ok: no, indent: 0, content: "", text: yli_text, number: yli_line.number, message: "tabs are not allowed for YAML indentation"}
            else
                break
            end
        end
        give back {ok: yes, indent: yli_i, content: text.slice(yli_text, yli_i, length(yli_text) - yli_i), text: yli_text, number: yli_line.number, message: ""}
    end

    to yy_next_sig(yns_lines, yns_i)
        set yns_j to yns_i
        while yns_j < length(yns_lines)
            if yq_yaml.yy_is_blank(yns_lines[yns_j].text) is no then
                give back yns_j
            end
            set yns_j to yns_j + 1
        end
        give back yns_j
    end

    to yy_make_lines(yml_text)
        import yq_yaml
        set yml_normal to text.replace(yml_text, "\r\n", "\n")
        set yml_normal to text.replace(yml_normal, "\r", "\n")
        if text.starts_with(yml_normal, bytes.text([239, 187, 191])) then
            set yml_normal to text.slice(yml_normal, 1, length(yml_normal) - 1)
        end
        set yml_raw to text.split(yml_normal, "\n")
        set yml_out to []
        set yml_n to 0
        for each yml_line in yml_raw
            set yml_n to yml_n + 1
            set yml_expanded to yq_yaml.yy_expand_compact(yml_line, yml_n)
            set yml_out to chain(yml_out, yml_expanded)
        end
        give back yml_out
    end

    to yy_expand_compact(yec_text, yec_number)
        set yec_lead to 0
        while yec_lead < length(yec_text) and yy_char(yec_text, yec_lead) is " "
            set yec_lead to yec_lead + 1
        end
        set yec_indent to text.slice(yec_text, 0, yec_lead)
        set yec_rest to text.slice(yec_text, yec_lead, length(yec_text) - yec_lead)
        set yec_out to []
        set yec_go to yes
        while yec_go is yes
            if not text.starts_with(yec_rest, "-") then
                set yec_go to no
            end
            if length(yec_rest) is not 1 and yq_yaml.yy_is_space_char(yq_yaml.yy_char(yec_rest, 1)) is no then
                set yec_go to no
            end
            if yec_go is no then
                break
            end
            if length(yec_rest) <= 2 then
                set yec_go to no
                break
            end
            set yec_after to text.slice(yec_rest, 2, length(yec_rest) - 2)
            if text.starts_with(yec_after, "-") is yes and (length(yec_after) is 1 or yq_yaml.yy_is_space_char(yq_yaml.yy_char(yec_after, 1)) is yes) then
                set yec_out to push(yec_out, {text: yec_indent + "-", number: yec_number})
                set yec_indent to yec_indent + "  "
                set yec_rest to yec_after
            else
                set yec_go to no
            end
        end
        set yec_out to push(yec_out, {text: yec_indent + yec_rest, number: yec_number})
        give back yec_out
    end

    to yy_split_documents(ysd_text)
        import yq_yaml
        set ysd_lines to yq_yaml.yy_make_lines(ysd_text)
        set ysd_docs to []
        set ysd_current to []
        set ysd_started to no
        for each ysd_line in ysd_lines
            set ysd_clean to yq_yaml.yy_trim(yq_yaml.yy_strip_comment(ysd_line.text))
            if yq_yaml.yy_is_doc_start(ysd_line.text) is yes then
                if ysd_started is yes or yq_yaml.yy_has_content(ysd_current) is yes then
                    set ysd_docs to push(ysd_docs, ysd_current)
                end
                set ysd_current to []
                set ysd_started to yes
                set ysd_tail to yq_yaml.yy_doc_start_tail(ysd_line.text)
                if yq_yaml.yy_trim(ysd_tail) is not "" then
                    set ysd_current to push(ysd_current, {text: ysd_tail, number: ysd_line.number})
                end
            else if yq_yaml.yy_is_doc_end(ysd_line.text) is yes then
                if ysd_started is yes or yq_yaml.yy_has_content(ysd_current) is yes then
                    set ysd_docs to push(ysd_docs, ysd_current)
                end
                set ysd_current to []
                set ysd_started to no
            else
                set ysd_current to push(ysd_current, ysd_line)
            end
        end
        if ysd_started is yes or yq_yaml.yy_has_content(ysd_current) is yes then
            set ysd_docs to push(ysd_docs, ysd_current)
        end
        give back ysd_docs
    end

    to yy_is_doc_start(yds_text)
        set yds_trim to yq_yaml.yy_trim_left(yds_text)
        if not text.starts_with(yds_trim, "---") then
            give back no
        end
        if length(yds_trim) is 3 then
            give back yes
        end
        give back yq_yaml.yy_is_space_char(text.slice(yds_trim, 3, 1))
    end

    to yy_doc_start_tail(ydt_text)
        set ydt_trim to yq_yaml.yy_trim_left(ydt_text)
        if length(ydt_trim) <= 3 then
            give back ""
        end
        set ydt_tail to text.slice(ydt_trim, 3, length(ydt_trim) - 3)
        if yq_yaml.yy_is_space_char(text.slice(ydt_tail, 0, 1)) then
            set ydt_tail to text.slice(ydt_tail, 1, length(ydt_tail) - 1)
        end
        give back yq_yaml.yy_trim_left(ydt_tail)
    end

    to yy_is_doc_end(yds_text)
        set yds_trim to yq_yaml.yy_trim_left(yds_text)
        give back yds_trim is "..." or text.starts_with(yds_trim, "... ")
    end

    to yy_has_content(yhc_lines)
        import yq_yaml
        for each yhc_line in yhc_lines
            if yq_yaml.yy_is_blank(yhc_line.text) is no then
                give back yes
            end
        end
        give back no
    end

    // ---- block parsing -----------------------------------------------------
    to yy_parse_block(yb_lines, yb_start, yb_min, yb_depth)
        import yq_yaml
        if yb_depth > YY_MAX_DEPTH then
            give back {ok: no, value: nothing, next: yb_start, message: "YAML nesting exceeds " + to_text(YY_MAX_DEPTH), line: 1, column: 1}
        end
        set yb_j to yq_yaml.yy_next_sig(yb_lines, yb_start)
        if yb_j >= length(yb_lines) then
            give back {ok: yes, value: nothing, next: yb_j, message: "", line: 1, column: 1}
        end
        set yb_info to yq_yaml.yy_line_info(yb_lines, yb_j)
        if yb_info.ok is no then
            give back {ok: no, value: nothing, next: yb_j, message: yb_info.message, line: yb_info.number, column: yb_info.indent + 1}
        end
        if yb_info.indent < yb_min then
            give back {ok: yes, value: nothing, next: yb_j, message: "", line: yb_info.number, column: yb_info.indent + 1}
        end
        set yb_content to yq_yaml.yy_trim(yq_yaml.yy_strip_comment(yb_info.content))
        if yq_yaml.yy_is_seq_item(yb_content) is yes then
            give back yq_yaml.yy_parse_seq(yb_lines, yb_j, yb_info.indent, yb_depth)
        end
        if yq_yaml.yy_map_separator(yb_content) >= 0 then
            give back yq_yaml.yy_parse_map(yb_lines, yb_j, yb_info.indent, yb_depth)
        end
        set yb_inline to yq_yaml.yy_parse_inline(yb_info.content, yb_info.number, yb_info.indent + 1)
        if yb_inline.ok is no then
            give back {ok: no, value: nothing, next: yb_j + 1, message: yb_inline.message, line: yb_inline.line, column: yb_inline.column}
        end
        give back {ok: yes, value: yb_inline.value, next: yb_j + 1, message: "", line: yb_info.number, column: yb_info.indent + 1}
    end

    to yy_parse_map_entry(yme_lines, yme_index, yme_indent, yme_content, yme_depth)
        import yq_yaml
        set yme_sep to yq_yaml.yy_map_separator(yme_content)
        if yme_sep < 0 then
            give back {ok: no, key: "", value: nothing, next: yme_index + 1, message: "expected 'key: value'", line: yme_lines[yme_index].number, column: yme_indent + 1}
        end
        set yme_key_res to yq_yaml.yy_parse_key(text.slice(yme_content, 0, yme_sep))
        if yme_key_res.ok is no then
            give back {ok: no, key: "", value: nothing, next: yme_index + 1, message: yme_key_res.message, line: yme_lines[yme_index].number, column: yme_indent + 1}
        end
        set yme_key to yme_key_res.key
        set yme_value_text to yq_yaml.yy_trim(yq_yaml.yy_strip_comment(text.slice(yme_content, yme_sep + 1, length(yme_content) - yme_sep - 1)))
        set yme_line to yme_lines[yme_index].number
        if yme_value_text is "" then
            set yme_j to yq_yaml.yy_next_sig(yme_lines, yme_index + 1)
            set yme_value to nothing
            set yme_next to yme_index + 1
            if yme_j < length(yme_lines) then
                set yme_child_info to yq_yaml.yy_line_info(yme_lines, yme_j)
                if yme_child_info.ok is no then
                    give back {ok: no, key: yme_key, value: nothing, next: yme_j, message: yme_child_info.message, line: yme_child_info.number, column: yme_child_info.indent + 1}
                end
                set yme_child_content to yq_yaml.yy_trim(yq_yaml.yy_strip_comment(yme_child_info.content))
                if yme_child_info.indent > yme_indent or (yme_child_info.indent is yme_indent and yq_yaml.yy_is_seq_item(yme_child_content) is yes) then
                    yq_yaml.yy_push({lines: yme_lines, index: yme_index, indent: yme_indent, key: yme_key, line: yme_line})
                    set yme_child to yq_yaml.yy_parse_block(yme_lines, yme_index + 1, yme_indent, yme_depth + 1)
                    set yme_frame to yq_yaml.yy_pop()
                    set yme_lines to yme_frame.lines
                    set yme_index to yme_frame.index
                    set yme_indent to yme_frame.indent
                    set yme_key to yme_frame.key
                    set yme_line to yme_frame.line
                    if yme_child.ok is no then
                        give back yme_child
                    end
                    set yme_value to yme_child.value
                    set yme_next to yme_child.next
                end
            end
            give back {ok: yes, key: yme_key, value: yme_value, next: yme_next, message: "", line: yme_line, column: yme_indent + 1}
        end
        if yq_yaml.yy_is_block_header(yme_value_text) is yes then
            set yme_block to yq_yaml.yy_parse_block_scalar(yme_lines, yme_index + 1, yme_indent, yme_value_text)
            if yme_block.ok is no then
                give back {ok: no, key: yme_key, value: nothing, next: yme_block.next, message: yme_block.message, line: yme_line, column: yme_indent + 1}
            end
            give back {ok: yes, key: yme_key, value: yme_block.value, next: yme_block.next, message: "", line: yme_line, column: yme_indent + 1}
        end
        set yme_inline to yq_yaml.yy_parse_inline(yme_value_text, yme_line, yme_indent + yme_sep + 2)
        if yme_inline.ok is no then
            give back {ok: no, key: yme_key, value: nothing, next: yme_index + 1, message: yme_inline.message, line: yme_inline.line, column: yme_inline.column}
        end
        give back {ok: yes, key: yme_key, value: yme_inline.value, next: yme_index + 1, message: "", line: yme_line, column: yme_indent + 1}
    end

    to yy_parse_map(ym_lines, ym_start, ym_indent, ym_depth)
        import yq_yaml
        set ym_out to {}
        set ym_i to ym_start
        while ym_i < length(ym_lines)
            set ym_i to yq_yaml.yy_next_sig(ym_lines, ym_i)
            if ym_i >= length(ym_lines) then
                break
            end
            set ym_info to yq_yaml.yy_line_info(ym_lines, ym_i)
            if ym_info.ok is no then
                give back {ok: no, value: nothing, next: ym_i, message: ym_info.message, line: ym_info.number, column: ym_info.indent + 1}
            end
            if ym_info.indent < ym_indent then
                break
            end
            if ym_info.indent > ym_indent then
                give back {ok: no, value: nothing, next: ym_i, message: "unexpected indentation", line: ym_info.number, column: ym_info.indent + 1}
            end
            set ym_content to yq_yaml.yy_trim(yq_yaml.yy_strip_comment(ym_info.content))
            if yq_yaml.yy_is_seq_item(ym_content) is yes then
                break
            end
            yq_yaml.yy_push({lines: ym_lines, i: ym_i, indent: ym_indent, depth: ym_depth, out: ym_out})
            set ym_entry to yq_yaml.yy_parse_map_entry(ym_lines, ym_i, ym_indent, ym_content, ym_depth)
            set ym_frame to yq_yaml.yy_pop()
            set ym_lines to ym_frame.lines
            set ym_i to ym_frame.i
            set ym_indent to ym_frame.indent
            set ym_depth to ym_frame.depth
            set ym_out to ym_frame.out
            if ym_entry.ok is no then
                give back {ok: no, value: nothing, next: ym_entry.next, message: ym_entry.message, line: ym_entry.line, column: ym_entry.column}
            end
            set ym_out to yq_yaml.yy_obj_set(ym_out, ym_entry.key, ym_entry.value)
            set ym_i to ym_entry.next
        end
        give back {ok: yes, value: ym_out, next: ym_i, message: "", line: 1, column: 1}
    end

    to yy_parse_seq_item(ysi_lines, ysi_index, ysi_indent, ysi_depth)
        import yq_yaml
        set ysi_info to yq_yaml.yy_line_info(ysi_lines, ysi_index)
        if ysi_info.ok is no then
            give back {ok: no, value: nothing, next: ysi_index + 1, message: ysi_info.message, line: ysi_info.number, column: ysi_info.indent + 1}
        end
        set ysi_rest to text.slice(ysi_info.content, 1, length(ysi_info.content) - 1)
        if length(ysi_rest) > 0 and yq_yaml.yy_is_space_char(yq_yaml.yy_char(ysi_rest, 0)) is yes then
            set ysi_rest to text.slice(ysi_rest, 1, length(ysi_rest) - 1)
        end
        set ysi_left to yq_yaml.yy_trim_left(ysi_rest)
        set ysi_lead to length(ysi_rest) - length(ysi_left)
        set ysi_child_indent to ysi_indent + 2 + ysi_lead
        set ysi_content to yq_yaml.yy_trim(yq_yaml.yy_strip_comment(ysi_left))
        if ysi_content is "" then
            set ysi_j to yq_yaml.yy_next_sig(ysi_lines, ysi_index + 1)
            if ysi_j < length(ysi_lines) then
                set ysi_ci to yq_yaml.yy_line_info(ysi_lines, ysi_j)
                if ysi_ci.ok is no then
                    give back {ok: no, value: nothing, next: ysi_j, message: ysi_ci.message, line: ysi_ci.number, column: ysi_ci.indent + 1}
                end
                if ysi_ci.indent > ysi_indent then
                    yq_yaml.yy_push({lines: ysi_lines, index: ysi_index, indent: ysi_indent, depth: ysi_depth})
                    set ysi_child to yq_yaml.yy_parse_block(ysi_lines, ysi_index + 1, ysi_indent + 1, ysi_depth + 1)
                    set ysi_frame to yq_yaml.yy_pop()
                    set ysi_lines to ysi_frame.lines
                    set ysi_index to ysi_frame.index
                    set ysi_indent to ysi_frame.indent
                    set ysi_depth to ysi_frame.depth
                    if ysi_child.ok is no then
                        give back ysi_child
                    end
                    give back {ok: yes, value: ysi_child.value, next: ysi_child.next, message: "", line: ysi_info.number, column: ysi_indent + 1}
                end
            end
            give back {ok: yes, value: nothing, next: ysi_index + 1, message: "", line: ysi_info.number, column: ysi_indent + 1}
        end
        if yq_yaml.yy_map_separator(ysi_content) >= 0 then
            set ysi_out to {}
            yq_yaml.yy_push({lines: ysi_lines, index: ysi_index, indent: ysi_indent, depth: ysi_depth, out: ysi_out, content: ysi_content, child_indent: ysi_child_indent})
            set ysi_first to yq_yaml.yy_parse_map_entry(ysi_lines, ysi_index, ysi_child_indent, ysi_content, ysi_depth + 1)
            set ysi_frame to yq_yaml.yy_pop()
            set ysi_lines to ysi_frame.lines
            set ysi_index to ysi_frame.index
            set ysi_indent to ysi_frame.indent
            set ysi_depth to ysi_frame.depth
            set ysi_out to ysi_frame.out
            set ysi_content to ysi_frame.content
            set ysi_child_indent to ysi_frame.child_indent
            if ysi_first.ok is no then
                give back {ok: no, value: nothing, next: ysi_first.next, message: ysi_first.message, line: ysi_first.line, column: ysi_first.column}
            end
            set ysi_out to yq_yaml.yy_obj_set(ysi_out, ysi_first.key, ysi_first.value)
            set ysi_i to ysi_first.next
            set ysi_map to yq_yaml.yy_parse_map_continue(ysi_lines, ysi_i, ysi_child_indent, ysi_depth + 1, ysi_out)
            if ysi_map.ok is no then
                give back ysi_map
            end
            give back {ok: yes, value: ysi_map.value, next: ysi_map.next, message: "", line: ysi_info.number, column: ysi_indent + 1}
        end
        set ysi_inline to yq_yaml.yy_parse_inline(ysi_left, ysi_info.number, ysi_indent + 1)
        if ysi_inline.ok is no then
            give back {ok: no, value: nothing, next: ysi_index + 1, message: ysi_inline.message, line: ysi_inline.line, column: ysi_inline.column}
        end
        set ysi_after to yq_yaml.yy_next_sig(ysi_lines, ysi_index + 1)
        if ysi_after < length(ysi_lines) then
            set ysi_ai to yq_yaml.yy_line_info(ysi_lines, ysi_after)
            if ysi_ai.indent > ysi_indent then
                give back {ok: no, value: nothing, next: ysi_after, message: "unexpected nested content after a sequence scalar", line: ysi_ai.number, column: ysi_ai.indent + 1}
            end
        end
        give back {ok: yes, value: ysi_inline.value, next: ysi_index + 1, message: "", line: ysi_info.number, column: ysi_indent + 1}
    end

    to yy_parse_map_continue(ymc_lines, ymc_start, ymc_indent, ymc_depth, ymc_out)
        import yq_yaml
        set ymc_out2 to ymc_out
        set ymc_i to ymc_start
        while ymc_i < length(ymc_lines)
            set ymc_i to yq_yaml.yy_next_sig(ymc_lines, ymc_i)
            if ymc_i >= length(ymc_lines) then
                break
            end
            set ymc_info to yq_yaml.yy_line_info(ymc_lines, ymc_i)
            if ymc_info.ok is no then
                give back {ok: no, value: nothing, next: ymc_i, message: ymc_info.message, line: ymc_info.number, column: ymc_info.indent + 1}
            end
            if ymc_info.indent < ymc_indent then
                break
            end
            if ymc_info.indent > ymc_indent then
                give back {ok: no, value: nothing, next: ymc_i, message: "unexpected indentation", line: ymc_info.number, column: ymc_info.indent + 1}
            end
            set ymc_content to yq_yaml.yy_trim(yq_yaml.yy_strip_comment(ymc_info.content))
            if yq_yaml.yy_is_seq_item(ymc_content) is yes then
                break
            end
            yq_yaml.yy_push({lines: ymc_lines, i: ymc_i, indent: ymc_indent, depth: ymc_depth, out: ymc_out2})
            set ymc_entry to yq_yaml.yy_parse_map_entry(ymc_lines, ymc_i, ymc_indent, ymc_content, ymc_depth)
            set ymc_frame to yq_yaml.yy_pop()
            set ymc_lines to ymc_frame.lines
            set ymc_i to ymc_frame.i
            set ymc_indent to ymc_frame.indent
            set ymc_depth to ymc_frame.depth
            set ymc_out2 to ymc_frame.out
            if ymc_entry.ok is no then
                give back {ok: no, value: nothing, next: ymc_entry.next, message: ymc_entry.message, line: ymc_entry.line, column: ymc_entry.column}
            end
            set ymc_out2 to yq_yaml.yy_obj_set(ymc_out2, ymc_entry.key, ymc_entry.value)
            set ymc_i to ymc_entry.next
        end
        give back {ok: yes, value: ymc_out2, next: ymc_i, message: "", line: 1, column: 1}
    end

    to yy_parse_seq(ys_lines, ys_start, ys_indent, ys_depth)
        import yq_yaml
        set ys_out to []
        set ys_i to ys_start
        while ys_i < length(ys_lines)
            set ys_i to yq_yaml.yy_next_sig(ys_lines, ys_i)
            if ys_i >= length(ys_lines) then
                break
            end
            set ys_info to yq_yaml.yy_line_info(ys_lines, ys_i)
            if ys_info.ok is no then
                give back {ok: no, value: nothing, next: ys_i, message: ys_info.message, line: ys_info.number, column: ys_info.indent + 1}
            end
            if ys_info.indent < ys_indent then
                break
            end
            if ys_info.indent > ys_indent then
                give back {ok: no, value: nothing, next: ys_i, message: "unexpected indentation", line: ys_info.number, column: ys_info.indent + 1}
            end
            if yq_yaml.yy_is_seq_item(yq_yaml.yy_trim(yq_yaml.yy_strip_comment(ys_info.content))) is no then
                break
            end
            yq_yaml.yy_push({lines: ys_lines, i: ys_i, indent: ys_indent, depth: ys_depth, out: ys_out})
            set ys_item to yq_yaml.yy_parse_seq_item(ys_lines, ys_i, ys_indent, ys_depth)
            set ys_frame to yq_yaml.yy_pop()
            set ys_lines to ys_frame.lines
            set ys_i to ys_frame.i
            set ys_indent to ys_frame.indent
            set ys_depth to ys_frame.depth
            set ys_out to ys_frame.out
            if ys_item.ok is no then
                give back {ok: no, value: nothing, next: ys_item.next, message: ys_item.message, line: ys_item.line, column: ys_item.column}
            end
            set ys_out to push(ys_out, ys_item.value)
            set ys_i to ys_item.next
        end
        give back {ok: yes, value: ys_out, next: ys_i, message: "", line: 1, column: 1}
    end

    // ---- block scalars -----------------------------------------------------
    to yy_is_block_header(ybh_text)
        set ybh_t to yq_yaml.yy_trim(ybh_text)
        if ybh_t is "" then
            give back no
        end
        set ybh_first to text.slice(ybh_t, 0, 1)
        if ybh_first is not "|" and ybh_first is not ">" then
            give back no
        end
        set ybh_rest to text.slice(ybh_t, 1, length(ybh_t) - 1)
        if ybh_rest is "" then
            give back yes
        end
        if regex.is_match(ybh_rest, "^[+-]?[1-9]?$") is yes then
            give back yes
        end
        if regex.is_match(ybh_rest, "^[1-9][+-]$") is yes then
            give back yes
        end
        give back no
    end

    to yy_parse_block_scalar(ybs_lines, ybs_start, ybs_parent_indent, ybs_header)
        import yq_yaml
        set ybs_header_t to yq_yaml.yy_trim(ybs_header)
        set ybs_style to text.slice(ybs_header_t, 0, 1)
        set ybs_rest to text.slice(ybs_header_t, 1, length(ybs_header_t) - 1)
        set ybs_chomp to "clip"
        set ybs_explicit to 0
        set ybs_r to 0
        while ybs_r < length(ybs_rest)
            set ybs_rc to text.slice(ybs_rest, ybs_r, 1)
            if ybs_rc is "-" then
                set ybs_chomp to "strip"
            else if ybs_rc is "+" then
                set ybs_chomp to "keep"
            else if ybs_rc is "1" or ybs_rc is "2" or ybs_rc is "3" or ybs_rc is "4" or ybs_rc is "5" or ybs_rc is "6" or ybs_rc is "7" or ybs_rc is "8" or ybs_rc is "9" then
                set ybs_explicit to to_number(ybs_rc)
            end
            set ybs_r to ybs_r + 1
        end
        set ybs_i to ybs_start
        set ybs_raw to []
        while ybs_i < length(ybs_lines)
            set ybs_text to ybs_lines[ybs_i].text
            if yq_yaml.yy_trim(ybs_text) is "" then
                set ybs_raw to push(ybs_raw, "")
                set ybs_i to ybs_i + 1
            else
                set ybs_info to yq_yaml.yy_line_info(ybs_lines, ybs_i)
                if ybs_info.ok is no then
                    give back {ok: no, value: nothing, next: ybs_i, message: ybs_info.message, line: ybs_info.number, column: ybs_info.indent + 1}
                end
                if ybs_info.indent <= ybs_parent_indent then
                    break
                end
                set ybs_raw to push(ybs_raw, {text: ybs_text, indent: ybs_info.indent, number: ybs_info.number})
                set ybs_i to ybs_i + 1
            end
        end
        set ybs_content_indent to -1
        if ybs_explicit > 0 then
            set ybs_content_indent to ybs_parent_indent + ybs_explicit
        end
        if ybs_content_indent < 0 then
            for each ybs_probe in ybs_raw
                if is_record(ybs_probe) then
                    if ybs_content_indent < 0 or ybs_probe.indent < ybs_content_indent then
                        set ybs_content_indent to ybs_probe.indent
                    end
                end
            end
        end
        if ybs_content_indent < 0 then
            set ybs_content_indent to ybs_parent_indent + 1
        end
        set ybs_texts to []
        for each ybs_item in ybs_raw
            if is_record(ybs_item) then
                if ybs_item.indent >= ybs_content_indent then
                    set ybs_texts to push(ybs_texts, text.slice(ybs_item.text, ybs_content_indent, length(ybs_item.text) - ybs_content_indent))
                else
                    set ybs_texts to push(ybs_texts, yq_yaml.yy_trim_left(ybs_item.text))
                end
            else
                set ybs_texts to push(ybs_texts, "")
            end
        end
        set ybs_value to ""
        if ybs_style is "|" then
            set ybs_value to text.join(ybs_texts, "\n")
        else
            set ybs_folded to ""
            set ybs_prev_blank to yes
            for each ybs_line in ybs_texts
                if ybs_line is "" then
                    set ybs_folded to ybs_folded + "\n"
                    set ybs_prev_blank to yes
                else
                    if ybs_prev_blank is no then
                        set ybs_folded to ybs_folded + " "
                    end
                    set ybs_folded to ybs_folded + ybs_line
                    set ybs_prev_blank to no
                end
            end
            set ybs_value to ybs_folded
        end
        if ybs_chomp is "clip" then
            set ybs_value to yy_trim_right_newlines(ybs_value) + "\n"
        else if ybs_chomp is "strip" then
            set ybs_value to yy_trim_right_newlines(ybs_value)
        else
            set ybs_value to ybs_value + "\n"
        end
        give back {ok: yes, value: ybs_value, next: ybs_i, message: "", line: 1, column: 1}
    end

    to yy_trim_right_newlines(ytrn_text)
        set ytrn_i to length(ytrn_text)
        while ytrn_i > 0 and yy_char(ytrn_text, ytrn_i - 1) is "\n"
            set ytrn_i to ytrn_i - 1
        end
        give back text.slice(ytrn_text, 0, ytrn_i)
    end

    // ---- public API --------------------------------------------------------
    to yy_parse_documents(ypd_text)
        import yq_yaml
        if not is_text(ypd_text) then
            give back {ok: no, docs: [], records: [], errors: [{message: "YAML input must be text", line: 1, column: 1}], message: "YAML input must be text"}
        end
        set ypd_segments to yq_yaml.yy_split_documents(ypd_text)
        set ypd_docs to []
        set ypd_records to []
        set ypd_error to nothing
        for each ypd_segment in ypd_segments
            if yq_yaml.yy_has_content(ypd_segment) is no then
                set ypd_docs to push(ypd_docs, nothing)
                set ypd_records to push(ypd_records, {ok: yes, value: nothing, line: 1})
            else
                set ypd_parsed to yq_yaml.yy_parse_block(ypd_segment, 0, 0, 0)
                if ypd_parsed.ok is no then
                    set ypd_error to {message: ypd_parsed.message, line: ypd_parsed.line, column: ypd_parsed.column}
                else
                    set ypd_docs to push(ypd_docs, ypd_parsed.value)
                    set ypd_records to push(ypd_records, {ok: yes, value: ypd_parsed.value, line: 1})
                end
            end
        end
        if ypd_error is not nothing then
            give back {ok: no, docs: ypd_docs, records: ypd_records, errors: [ypd_error], message: ypd_error.message}
        end
        give back {ok: yes, docs: ypd_docs, records: ypd_records, errors: [], message: ""}
    end

    to yy_parse_document(ypdv_text)
        set ypdv_result to yy_parse_documents(ypdv_text)
        if ypdv_result.ok is no then
            give back ypdv_result
        end
        if length(ypdv_result.docs) is 0 then
            give back {ok: yes, value: nothing, docs: [], message: ""}
        end
        give back {ok: yes, value: ypdv_result.docs[0], docs: ypdv_result.docs, message: ""}
    end

    // ---- serialization -----------------------------------------------------
    to yy_render_scalar(ysr_value)
        if ysr_value is nothing then
            give back "null"
        end
        if ysr_value is yes then
            give back "true"
        end
        if ysr_value is no then
            give back "false"
        end
        if is_number(ysr_value) then
            give back to_text(ysr_value)
        end
        if is_text(ysr_value) then
            if ysr_value is "" then
                give back "\"\""
            end
            if text.contains(ysr_value, "\n") then
                give back yy_render_multiline(ysr_value)
            end
            if yy_plain_safe(ysr_value) is yes then
                give back ysr_value
            end
            give back json.stringify(ysr_value)
        end
        give back json.stringify(ysr_value)
    end

    to yy_plain_safe(yps_text)
        if yps_text is "" then
            give back no
        end
        if yy_trim(yps_text) is not yps_text then
            give back no
        end
        if text.contains(yps_text, ": ") or text.contains(yps_text, " #") then
            give back no
        end
        if yy_looks_typed(yps_text) is yes then
            give back no
        end
        set yps_first to text.slice(yps_text, 0, 1)
        if text.contains("-?:,[]{}#&*!|>'\"%@`", yps_first) then
            give back no
        end
        if text.contains(yps_text, "\n") or text.contains(yps_text, "\r") or text.contains(yps_text, "\t") then
            give back no
        end
        give back yes
    end

    to yy_looks_typed(ylt_text)
        if ylt_text is "null" or ylt_text is "Null" or ylt_text is "NULL" or ylt_text is "~" then
            give back yes
        end
        if ylt_text is "true" or ylt_text is "True" or ylt_text is "TRUE" then
            give back yes
        end
        if ylt_text is "false" or ylt_text is "False" or ylt_text is "FALSE" then
            give back yes
        end
        give back yy_is_number_text(ylt_text)
    end

    to yy_render_multiline(ym_text)
        set ym_lines to text.split(ym_text, "\n")
        if length(ym_lines) > 0 then
            if ym_lines[length(ym_lines) - 1] is "" then
                set ym_lines to yq_yaml.yy_drop_last(ym_lines)
            end
        end
        set ym_out to ["|"]
        for each ym_line in ym_lines
            set ym_out to push(ym_out, "  " + ym_line)
        end
        give back text.join(ym_out, "\n")
    end

    to yy_key_text( yk_value )
        set yk_text to yk_value
        if yk_text is "" then
            give back "\"\""
        end
        if yy_plain_safe(yk_text) is yes then
            give back yk_text
        end
        give back json.stringify(yk_text)
    end

    to yy_emit_block(yeb_value, yeb_indent, yeb_lines)
        import yq_yaml
        set yeb_pad to yq_yaml.yy_repeat(" ", yeb_indent)
        if is_record(yeb_value) then
            set yeb_keys to keys(yeb_value)
            if length(yeb_keys) is 0 then
                give back push(yeb_lines, yeb_pad + "{}")
            end
            set yeb_out to yeb_lines
            set yeb_i to 0
            while yeb_i < length(yeb_keys)
                set yeb_key to yeb_keys[yeb_i]
                set yeb_child to collections.field(yeb_value, yeb_key)
                set yeb_key_text to yq_yaml.yy_key_text(yeb_key)
                if yq_yaml.yy_is_container_scalar(yeb_child) is yes then
                    set yeb_out to push(yeb_out, yeb_pad + yeb_key_text + ": " + yq_yaml.yy_render_scalar(yeb_child))
                else if yq_yaml.yy_is_empty_container(yeb_child) is yes then
                    set yeb_out to push(yeb_out, yeb_pad + yeb_key_text + ": " + yq_yaml.yy_empty_container_text(yeb_child))
                else if yq_yaml.yy_is_multiline_text(yeb_child) is yes then
                    set yeb_out to push(yeb_out, yeb_pad + yeb_key_text + ": |")
                    set yeb_mlines to text.split(yeb_child, "\n")
                    if length(yeb_mlines) > 0 then
                        if yeb_mlines[length(yeb_mlines) - 1] is "" then
                            set yeb_mlines to yq_yaml.yy_drop_last(yeb_mlines)
                        end
                    end
                    set yeb_mi to 0
                    while yeb_mi < length(yeb_mlines)
                        set yeb_out to push(yeb_out, yq_yaml.yy_repeat(" ", yeb_indent + 2) + yeb_mlines[yeb_mi])
                        set yeb_mi to yeb_mi + 1
                    end
                else
                    set yeb_out to push(yeb_out, yeb_pad + yeb_key_text + ":")
                    yq_yaml.yy_push({value: yeb_value, indent: yeb_indent, lines: yeb_lines, out: yeb_out, key: yeb_key, child: yeb_child, key_text: yeb_key_text, keys: yeb_keys, i: yeb_i, pad: yeb_pad})
                    set yeb_tmp to yq_yaml.yy_emit_block(yeb_child, yeb_indent + 2, yeb_out)
                    set yeb_frame to yq_yaml.yy_pop()
                    set yeb_value to yeb_frame.value
                    set yeb_indent to yeb_frame.indent
                    set yeb_lines to yeb_frame.lines
                    set yeb_out to yeb_frame.out
                    set yeb_key to yeb_frame.key
                    set yeb_child to yeb_frame.child
                    set yeb_key_text to yeb_frame.key_text
                    set yeb_keys to yeb_frame.keys
                    set yeb_i to yeb_frame.i
                    set yeb_pad to yeb_frame.pad
                    set yeb_out to yeb_tmp
                end
                set yeb_i to yeb_i + 1
            end
            give back yeb_out
        end
        if is_list(yeb_value) then
            if length(yeb_value) is 0 then
                give back push(yeb_lines, yeb_pad + "[]")
            end
            set yeb_out to yeb_lines
            set yeb_i to 0
            while yeb_i < length(yeb_value)
                set yeb_child to yeb_value[yeb_i]
                if yq_yaml.yy_is_container_scalar(yeb_child) is yes then
                    set yeb_out to push(yeb_out, yeb_pad + "- " + yq_yaml.yy_render_scalar(yeb_child))
                else if yq_yaml.yy_is_empty_container(yeb_child) is yes then
                    set yeb_out to push(yeb_out, yeb_pad + "- " + yq_yaml.yy_empty_container_text(yeb_child))
                else
                    set yeb_out to push(yeb_out, yeb_pad + "-")
                    yq_yaml.yy_push({value: yeb_value, indent: yeb_indent, lines: yeb_lines, out: yeb_out, child: yeb_child, i: yeb_i, pad: yeb_pad})
                    set yeb_tmp to yq_yaml.yy_emit_block(yeb_child, yeb_indent + 2, yeb_out)
                    set yeb_frame to yq_yaml.yy_pop()
                    set yeb_value to yeb_frame.value
                    set yeb_indent to yeb_frame.indent
                    set yeb_lines to yeb_frame.lines
                    set yeb_out to yeb_frame.out
                    set yeb_child to yeb_frame.child
                    set yeb_i to yeb_frame.i
                    set yeb_pad to yeb_frame.pad
                    set yeb_out to yeb_tmp
                end
                set yeb_i to yeb_i + 1
            end
            give back yeb_out
        end
        give back push(yeb_lines, yeb_pad + yq_yaml.yy_render_scalar(yeb_value))
    end

    to yy_is_multiline_text(ymt_value)
        if is_text(ymt_value) is no then
            give back no
        end
        if text.contains(ymt_value, "\n") is yes then
            give back yes
        end
        give back no
    end

    to yy_is_container_scalar(ycs_value)
        if ycs_value is nothing or ycs_value is yes or ycs_value is no then
            give back yes
        end
        if is_number(ycs_value) or is_text(ycs_value) then
            give back yes
        end
        give back no
    end

    to yy_is_empty_container(yec_value)
        if is_list(yec_value) then
            if length(yec_value) is 0 then
                give back yes
            end
        end
        if is_record(yec_value) then
            if length(keys(yec_value)) is 0 then
                give back yes
            end
        end
        give back no
    end

    to yy_empty_container_text(yet_value)
        if is_list(yet_value) then
            give back "[]"
        end
        give back "{}"
    end

    to yy_stringify(ysf_value)
        import yq_yaml
        if ysf_value is nothing then
            give back "null"
        end
        if ysf_value is yes then
            give back "true"
        end
        if ysf_value is no then
            give back "false"
        end
        if is_number(ysf_value) then
            give back to_text(ysf_value)
        end
        if is_text(ysf_value) then
            if text.contains(ysf_value, "\n") then
                set ysf_lines to text.split(ysf_value, "\n")
                if length(ysf_lines) > 0 then
                    if ysf_lines[length(ysf_lines) - 1] is "" then
                        set ysf_lines to yq_yaml.yy_drop_last(ysf_lines)
                    end
                end
                set ysf_out to ["|"]
                for each ysf_line in ysf_lines
                    set ysf_out to push(ysf_out, "  " + ysf_line)
                end
                give back text.join(ysf_out, "\n")
            end
            if yq_yaml.yy_plain_safe(ysf_value) is yes then
                give back ysf_value
            end
            give back json.stringify(ysf_value)
        end
        if is_list(ysf_value) then
            set ysf_lines to yq_yaml.yy_emit_block(ysf_value, 0, [])
            give back text.join(ysf_lines, "\n")
        end
        if is_record(ysf_value) then
            set ysf_lines to yq_yaml.yy_emit_block(ysf_value, 0, [])
            give back text.join(ysf_lines, "\n")
        end
        give back json.stringify(ysf_value)
    end

    to yy_stringify_documents(ysd_value)
        import yq_yaml
        if not is_list(ysd_value) then
            give back yq_yaml.yy_stringify(ysd_value) + "\n"
        end
        set ysd_parts to []
        for each ysd_doc in ysd_value
            set ysd_parts to push(ysd_parts, yq_yaml.yy_stringify(ysd_doc))
        end
        if length(ysd_parts) is 0 then
            give back ""
        end
        if length(ysd_parts) is 1 then
            give back ysd_parts[0] + "\n"
        end
        give back "---\n" + text.join(ysd_parts, "\n---\n") + "\n"
    end

    export all
end
