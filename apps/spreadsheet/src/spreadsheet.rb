module Spreadsheet

    constant DEFAULT_ROWS to 100
    constant DEFAULT_COLS to 26
    constant DEFAULT_MAX_WIDTH to 12
    constant ERROR_DIV_ZERO to "#DIV/0!"
    constant ERROR_VALUE to "#VALUE!"
    constant ERROR_REF to "#REF!"
    constant ERROR_NAME to "#NAME?"
    constant ERROR_NUM to "#NUM!"
    constant ERROR_CYCLE to "#CYCLE!"
    constant ERROR_PARSE to "#PARSE!"

    // ---- Character and reference helpers ---------------------------------
    to is_digit_char(v0_value)
        if v0_value is "0" or v0_value is "1" or v0_value is "2" or v0_value is "3" or v0_value is "4" then
            give back yes
        end
        if v0_value is "5" or v0_value is "6" or v0_value is "7" or v0_value is "8" or v0_value is "9" then
            give back yes
        end
        give back no
    end

    to is_letter_char(v1_value)
        set v1_upper to uppercase(v1_value)
        if length(v1_upper) is not 1 then
            give back no
        end
        if text.index_of("ABCDEFGHIJKLMNOPQRSTUVWXYZ", v1_upper) is nothing then
            give back no
        end
        give back yes
    end

    to is_ident_start_char(v2_value)
        if is_letter_char(v2_value) then
            give back yes
        end
        give back v2_value is "_" or v2_value is "$"
    end

    to is_ident_char(v3_value)
        if is_ident_start_char(v3_value) then
            give back yes
        end
        give back is_digit_char(v3_value)
    end

    to skip_spaces(v4_src, v4_index)
        set v4_position to v4_index
        set v4_done to no
        while v4_position < length(v4_src) and v4_done is no
            set v4_ch to text.slice(v4_src, v4_position, 1)
            if v4_ch is " " or v4_ch is "\t" or v4_ch is "\n" or v4_ch is "\r" then
                set v4_position to v4_position + 1
            else
                set v4_done to yes
            end
        end
        give back v4_position
    end

    to column_label(v5_index)
        if v5_index < 0 then
            give back ""
        end
        set v5_remaining to v5_index
        set v5_out to ""
        set v5_done to no
        while v5_done is no
            set v5_remainder to v5_remaining mod 26
            set v5_letter to text.slice("ABCDEFGHIJKLMNOPQRSTUVWXYZ", v5_remainder, 1)
            set v5_out to v5_letter + v5_out
            if v5_remaining < 26 then
                set v5_done to yes
            else
                set v5_remaining to floor(v5_remaining / 26) - 1
            end
        end
        give back v5_out
    end

    to column_index_from_letters(v6_letters)
        set v6_total to 0
        set v6_i to 0
        while v6_i < length(v6_letters)
            set v6_ch to uppercase(text.slice(v6_letters, v6_i, 1))
            if is_letter_char(v6_ch) is no then
                give back -1
            end
            set v6_total to v6_total * 26 + (text.index_of("ABCDEFGHIJKLMNOPQRSTUVWXYZ", v6_ch) + 1)
            set v6_i to v6_i + 1
        end
        give back v6_total - 1
    end

    to reference_position(v7_ref)
        if is_text(v7_ref) is no then
            give back nothing
        end
        set v7_clean to uppercase(text.replace(trim(v7_ref), "$", ""))
        if length(v7_clean) < 2 then
            give back nothing
        end
        set v7_letters to ""
        set v7_digits to ""
        set v7_i to 0
        while v7_i < length(v7_clean)
            set v7_ch to text.slice(v7_clean, v7_i, 1)
            if is_letter_char(v7_ch) then
                if v7_digits is not "" then
                    give back nothing
                end
                set v7_letters to v7_letters + v7_ch
            else if is_digit_char(v7_ch) then
                set v7_digits to v7_digits + v7_ch
            else
                give back nothing
            end
            set v7_i to v7_i + 1
        end
        if v7_letters is "" or v7_digits is "" then
            give back nothing
        end
        set v7_col to column_index_from_letters(v7_letters)
        if v7_col < 0 then
            give back nothing
        end
        set v7_row_number to to_number(v7_digits)
        if v7_row_number < 1 then
            give back nothing
        end
        if floor(v7_row_number) is not v7_row_number then
            give back nothing
        end
        give back {row: v7_row_number - 1, col: v7_col}
    end

    to position_to_ref(v8_row, v8_col)
        if v8_row < 0 or v8_col < 0 then
            give back ""
        end
        give back column_label(v8_col) + to_text(v8_row + 1)
    end

    to normalize_reference(v9_ref)
        set v9_position to reference_position(v9_ref)
        if v9_position is nothing then
            give back ""
        end
        give back position_to_ref(v9_position.row, v9_position.col)
    end

    to is_reference(v10_value)
        give back reference_position(v10_value) is not nothing
    end

    to read_number(v11_src, v11_index)
        set v11_start to v11_index
        set v11_seen_dot to no
        set v11_seen_exp to no
        set v11_done to no
        while v11_index < length(v11_src) and v11_done is no
            set v11_ch to text.slice(v11_src, v11_index, 1)
            if is_digit_char(v11_ch) then
                set v11_index to v11_index + 1
            else if v11_ch is "." and v11_seen_dot is no and v11_seen_exp is no then
                set v11_seen_dot to yes
                set v11_index to v11_index + 1
            else if (v11_ch is "e" or v11_ch is "E") and v11_seen_exp is no and v11_index > v11_start then
                set v11_probe to v11_index + 1
                if v11_probe < length(v11_src) then
                    set v11_probe_ch to text.slice(v11_src, v11_probe, 1)
                    if v11_probe_ch is "+" or v11_probe_ch is "-" then
                        set v11_probe to v11_probe + 1
                    end
                end
                set v11_exp_ok to no
                if v11_probe < length(v11_src) then
                    if is_digit_char(text.slice(v11_src, v11_probe, 1)) then
                        set v11_exp_ok to yes
                    end
                end
                if v11_exp_ok is yes then
                    set v11_seen_exp to yes
                    set v11_index to v11_index + 1
                    if v11_index < length(v11_src) then
                        set v11_sign to text.slice(v11_src, v11_index, 1)
                        if v11_sign is "+" or v11_sign is "-" then
                            set v11_index to v11_index + 1
                        end
                    end
                else
                    set v11_done to yes
                end
            else
                set v11_done to yes
            end
        end
        set v11_raw to text.slice(v11_src, v11_start, v11_index - v11_start)
        give back {token: {type: "number", value: to_number(v11_raw), text: v11_raw}, next: v11_index}
    end

    to read_string(v12_src, v12_index)
        set v12_position to v12_index + 1
        set v12_out to ""
        set v12_done to no
        while v12_position < length(v12_src) and v12_done is no
            set v12_ch to text.slice(v12_src, v12_position, 1)
            if v12_ch is "\\" then
                if v12_position + 1 < length(v12_src) then
                    set v12_nxt to text.slice(v12_src, v12_position + 1, 1)
                    if v12_nxt is "n" then
                        set v12_out to v12_out + "\n"
                    else if v12_nxt is "t" then
                        set v12_out to v12_out + "\t"
                    else if v12_nxt is "\"" then
                        set v12_out to v12_out + "\""
                    else if v12_nxt is "\\" then
                        set v12_out to v12_out + "\\"
                    else
                        set v12_out to v12_out + v12_nxt
                    end
                    set v12_position to v12_position + 2
                else
                    set v12_out to v12_out + v12_ch
                    set v12_position to v12_position + 1
                end
            else if v12_ch is "\"" then
                set v12_is_escaped_quote to no
                if v12_position + 1 < length(v12_src) then
                    if text.slice(v12_src, v12_position + 1, 1) is "\"" then
                        set v12_is_escaped_quote to yes
                    end
                end
                if v12_is_escaped_quote is yes then
                    set v12_out to v12_out + "\""
                    set v12_position to v12_position + 2
                else
                    set v12_done to yes
                    set v12_position to v12_position + 1
                end
            else
                set v12_out to v12_out + v12_ch
                set v12_position to v12_position + 1
            end
        end
        give back {token: {type: "text", value: v12_out}, next: v12_position}
    end

    to read_identifier(v13_src, v13_index)
        set v13_start to v13_index
        set v13_position to v13_index
        set v13_done to no
        while v13_position < length(v13_src) and v13_done is no
            set v13_ch to text.slice(v13_src, v13_position, 1)
            if is_ident_char(v13_ch) then
                set v13_position to v13_position + 1
            else
                set v13_done to yes
            end
        end
        give back {token: text.slice(v13_src, v13_start, v13_position - v13_start), next: v13_position}
    end

    to append_unique(v14_values, v14_value)
        if v14_value is in v14_values then
            give back v14_values
        end
        give back push(v14_values, v14_value)
    end

    // ---- Formula tokenizer and parser -----------------------------------
    to formula_body(v15_value)
        set v15_clean to trim(to_text(v15_value))
        if length(v15_clean) > 0 then
            if text.slice(v15_clean, 0, 1) is "=" then
                give back text.slice(v15_clean, 1, length(v15_clean) - 1)
            end
        end
        give back v15_clean
    end

    to is_formula_input(v16_value)
        if is_text(v16_value) is no then
            give back no
        end
        set v16_clean to trim(v16_value)
        if length(v16_clean) is 0 then
            give back no
        end
        give back text.slice(v16_clean, 0, 1) is "="
    end

    to operator_precedence(v17_operator)
        if v17_operator is "u-" or v17_operator is "u+" then
            give back 70
        end
        if v17_operator is "^" then
            give back 60
        end
        if v17_operator is "*" or v17_operator is "/" or v17_operator is "%" then
            give back 50
        end
        if v17_operator is "+" or v17_operator is "-" then
            give back 40
        end
        if v17_operator is "&" then
            give back 30
        end
        if v17_operator is "=" or v17_operator is "==" or v17_operator is "<>" or v17_operator is "!=" then
            give back 20
        end
        if v17_operator is "<" or v17_operator is ">" or v17_operator is "<=" or v17_operator is ">=" then
            give back 20
        end
        give back 0
    end

    to operator_right_associative(v18_operator)
        if v18_operator is "^" or v18_operator is "u-" or v18_operator is "u+" then
            give back yes
        end
        give back no
    end

    to tokenize_formula(v19_value)
        set v19_src to formula_body(v19_value)
        set v19_tokens to []
        set v19_index to 0
        set v19_expect_operand to yes
        while v19_index < length(v19_src)
            set v19_ch to text.slice(v19_src, v19_index, 1)
            if v19_ch is " " or v19_ch is "\t" or v19_ch is "\n" or v19_ch is "\r" then
                set v19_index to v19_index + 1
            else if is_digit_char(v19_ch) then
                set v19_read to read_number(v19_src, v19_index)
                set v19_tokens to push(v19_tokens, v19_read.token)
                set v19_index to v19_read.next
                set v19_expect_operand to no
            else if v19_ch is "." then
                set v19_is_decimal to no
                if v19_index + 1 < length(v19_src) then
                    if is_digit_char(text.slice(v19_src, v19_index + 1, 1)) then
                        set v19_is_decimal to yes
                    end
                end
                if v19_is_decimal is yes then
                    set v19_read to read_number(v19_src, v19_index)
                    set v19_tokens to push(v19_tokens, v19_read.token)
                    set v19_index to v19_read.next
                    set v19_expect_operand to no
                else
                    give back {ok: no, tokens: [], message: "Unexpected character: ."}
                end
            else if v19_ch is "\"" then
                set v19_read to read_string(v19_src, v19_index)
                set v19_tokens to push(v19_tokens, v19_read.token)
                set v19_index to v19_read.next
                set v19_expect_operand to no
            else if is_ident_start_char(v19_ch) then
                set v19_read to read_identifier(v19_src, v19_index)
                set v19_word to v19_read.token
                set v19_index to v19_read.next
                if is_reference(v19_word) then
                    set v19_after to skip_spaces(v19_src, v19_index)
                    set v19_range_done to no
                    if v19_after < length(v19_src) then
                        if text.slice(v19_src, v19_after, 1) is ":" then
                            set v19_next_start to skip_spaces(v19_src, v19_after + 1)
                            if v19_next_start < length(v19_src) then
                                if is_ident_start_char(text.slice(v19_src, v19_next_start, 1)) then
                                    set v19_second to read_identifier(v19_src, v19_next_start)
                                    if is_reference(v19_second.token) then
                                        set v19_tokens to push(v19_tokens, {type: "range", start: normalize_reference(v19_word), finish: normalize_reference(v19_second.token)})
                                        set v19_index to v19_second.next
                                        set v19_range_done to yes
                                    end
                                end
                            end
                        end
                    end
                    if v19_range_done is no then
                        set v19_tokens to push(v19_tokens, {type: "ref", value: normalize_reference(v19_word)})
                    end
                    set v19_expect_operand to no
                else if uppercase(v19_word) is "TRUE" then
                    set v19_tokens to push(v19_tokens, {type: "bool", value: yes})
                    set v19_expect_operand to no
                else if uppercase(v19_word) is "FALSE" then
                    set v19_tokens to push(v19_tokens, {type: "bool", value: no})
                    set v19_expect_operand to no
                else
                    set v19_tokens to push(v19_tokens, {type: "name", value: uppercase(v19_word)})
                    set v19_expect_operand to no
                end
            else
                set v19_operator to v19_ch
                if v19_index + 1 < length(v19_src) then
                    set v19_pair to text.slice(v19_src, v19_index, 2)
                    if v19_pair is "<=" or v19_pair is ">=" or v19_pair is "<>" or v19_pair is "!=" or v19_pair is "==" then
                        set v19_operator to v19_pair
                        set v19_index to v19_index + 1
                    end
                end
                if v19_operator is "(" then
                    set v19_tokens to push(v19_tokens, {type: "lparen"})
                    set v19_expect_operand to yes
                else if v19_operator is ")" then
                    set v19_tokens to push(v19_tokens, {type: "rparen"})
                    set v19_expect_operand to no
                else if v19_operator is "," then
                    set v19_tokens to push(v19_tokens, {type: "comma"})
                    set v19_expect_operand to yes
                else if v19_operator is "+" or v19_operator is "-" then
                    if v19_expect_operand is yes then
                        set v19_operator to "u" + v19_operator
                    end
                    set v19_tokens to push(v19_tokens, {type: "op", value: v19_operator})
                    set v19_expect_operand to yes
                else if v19_operator is "*" or v19_operator is "/" or v19_operator is "^" or v19_operator is "%" or v19_operator is "&" then
                    set v19_tokens to push(v19_tokens, {type: "op", value: v19_operator})
                    set v19_expect_operand to yes
                else if v19_operator is "=" or v19_operator is "<" or v19_operator is ">" or v19_operator is "<=" or v19_operator is ">=" or v19_operator is "<>" or v19_operator is "!=" or v19_operator is "==" then
                    set v19_tokens to push(v19_tokens, {type: "op", value: v19_operator})
                    set v19_expect_operand to yes
                else
                    give back {ok: no, tokens: [], message: "Unexpected character: " + v19_operator}
                end
                set v19_index to v19_index + 1
            end
        end
        give back {ok: yes, tokens: v19_tokens, message: ""}
    end

    to drop_last(v20_values)
        set v20_out to []
        set v20_i to 0
        while v20_i < length(v20_values) - 1
            set v20_out to push(v20_out, v20_values[v20_i])
            set v20_i to v20_i + 1
        end
        give back v20_out
    end

    to mark_top_frame_content(v100_frames)
        if length(v100_frames) is 0 then
            give back v100_frames
        end
        set v100_frame to v100_frames[length(v100_frames) - 1]
        if v100_frame.has_content is yes then
            give back v100_frames
        end
        set v100_frame.has_content to yes
        give back push(drop_last(v100_frames), v100_frame)
    end

    to drop_first(v21_values)
        set v21_out to []
        set v21_i to 1
        while v21_i < length(v21_values)
            set v21_out to push(v21_out, v21_values[v21_i])
            set v21_i to v21_i + 1
        end
        give back v21_out
    end

    to drop_last_n(v22_values, v22_count)
        set v22_out to []
        set v22_limit to length(v22_values) - v22_count
        set v22_i to 0
        while v22_i < v22_limit
            set v22_out to push(v22_out, v22_values[v22_i])
            set v22_i to v22_i + 1
        end
        give back v22_out
    end

    to shunting_yard(v23_tokens)
        set v23_output to []
        set v23_operators to []
        set v23_frames to []
        set v23_i to 0
        while v23_i < length(v23_tokens)
            set v23_token to v23_tokens[v23_i]
            if v23_token.type is "number" or v23_token.type is "text" or v23_token.type is "bool" or v23_token.type is "ref" or v23_token.type is "range" then
                set v23_output to push(v23_output, v23_token)
                set v23_frames to mark_top_frame_content(v23_frames)
            else if v23_token.type is "name" then
                if v23_i + 1 < length(v23_tokens) then
                    if v23_tokens[v23_i + 1].type is "lparen" then
                        set v23_operators to push(v23_operators, {type: "funcmarker", name: v23_token.value})
                    else
                        set v23_output to push(v23_output, {type: "error", value: ERROR_NAME})
                    end
                else
                    set v23_output to push(v23_output, {type: "error", value: ERROR_NAME})
                end
            else if v23_token.type is "lparen" then
                set v23_frame_kind to "paren"
                if length(v23_operators) > 0 then
                    if v23_operators[length(v23_operators) - 1].type is "funcmarker" then
                        set v23_frame_kind to "func"
                    end
                end
                set v23_operators to push(v23_operators, {type: "lparen"})
                set v23_frames to push(v23_frames, {kind: v23_frame_kind, commas: 0, has_content: no})
            else if v23_token.type is "rparen" then
                set v23_found to no
                while length(v23_operators) > 0 and v23_found is no
                    set v23_top to v23_operators[length(v23_operators) - 1]
                    if v23_top.type is "lparen" then
                        set v23_found to yes
                        set v23_operators to drop_last(v23_operators)
                    else if v23_top.type is "funcmarker" then
                        give back {ok: no, rpn: [], message: "Unexpected function marker."}
                    else
                        set v23_output to push(v23_output, v23_top)
                        set v23_operators to drop_last(v23_operators)
                    end
                end
                if v23_found is no then
                    give back {ok: no, rpn: [], message: "Unmatched closing parenthesis."}
                end
                if length(v23_frames) is 0 then
                    give back {ok: no, rpn: [], message: "Unmatched closing parenthesis."}
                end
                set v23_frame to v23_frames[length(v23_frames) - 1]
                set v23_frames to drop_last(v23_frames)
                set v23_arity to 0
                if v23_frame.has_content is yes then
                    set v23_arity to v23_frame.commas + 1
                end
                if v23_frame.kind is "func" then
                    if length(v23_operators) > 0 then
                        if v23_operators[length(v23_operators) - 1].type is "funcmarker" then
                            set v23_marker to v23_operators[length(v23_operators) - 1]
                            set v23_operators to drop_last(v23_operators)
                            set v23_output to push(v23_output, {type: "func", name: v23_marker.name, arity: v23_arity})
                        else
                            give back {ok: no, rpn: [], message: "Missing function name."}
                        end
                    else
                        give back {ok: no, rpn: [], message: "Missing function name."}
                    end
                end
                set v23_frames to mark_top_frame_content(v23_frames)
            else if v23_token.type is "comma" then
                set v23_found to no
                while length(v23_operators) > 0 and v23_found is no
                    set v23_top to v23_operators[length(v23_operators) - 1]
                    if v23_top.type is "lparen" then
                        set v23_found to yes
                    else if v23_top.type is "funcmarker" then
                        give back {ok: no, rpn: [], message: "Unexpected comma."}
                    else
                        set v23_output to push(v23_output, v23_top)
                        set v23_operators to drop_last(v23_operators)
                    end
                end
                if v23_found is no then
                    give back {ok: no, rpn: [], message: "Unexpected comma."}
                end
                if length(v23_frames) > 0 then
                    set v23_frame to v23_frames[length(v23_frames) - 1]
                    set v23_frame.commas to v23_frame.commas + 1
                    set v23_frame.has_content to yes
                    set v23_frames to push(drop_last(v23_frames), v23_frame)
                end
            else if v23_token.type is "op" then
                set v23_precedence to operator_precedence(v23_token.value)
                set v23_right_assoc to operator_right_associative(v23_token.value)
                set v23_done to no
                while length(v23_operators) > 0 and v23_done is no
                    set v23_top to v23_operators[length(v23_operators) - 1]
                    if v23_top.type is "op" then
                        set v23_top_precedence to operator_precedence(v23_top.value)
                        if v23_top_precedence > v23_precedence then
                            set v23_output to push(v23_output, v23_top)
                            set v23_operators to drop_last(v23_operators)
                        else if v23_top_precedence is v23_precedence and v23_right_assoc is no then
                            set v23_output to push(v23_output, v23_top)
                            set v23_operators to drop_last(v23_operators)
                        else
                            set v23_done to yes
                        end
                    else
                        set v23_done to yes
                    end
                end
                set v23_operators to push(v23_operators, v23_token)
            else if v23_token.type is "error" then
                set v23_output to push(v23_output, v23_token)
            else
                give back {ok: no, rpn: [], message: "Unknown token."}
            end
            set v23_i to v23_i + 1
        end
        while length(v23_operators) > 0
            set v23_top to v23_operators[length(v23_operators) - 1]
            if v23_top.type is "lparen" then
                give back {ok: no, rpn: [], message: "Unmatched opening parenthesis."}
            else if v23_top.type is "funcmarker" then
                give back {ok: no, rpn: [], message: "Function name without arguments."}
            else
                set v23_output to push(v23_output, v23_top)
                set v23_operators to drop_last(v23_operators)
            end
        end
        give back {ok: yes, rpn: v23_output, message: ""}
    end

    to collect_dependencies(v24_rpn)
        set v24_refs to []
        set v24_ranges to []
        for each v24_token in v24_rpn
            if v24_token.type is "ref" then
                set v24_refs to append_unique(v24_refs, v24_token.value)
            else if v24_token.type is "range" then
                set v24_ranges to push(v24_ranges, v24_token)
            end
        end
        give back {refs: v24_refs, ranges: v24_ranges}
    end

    to parse_formula(v25_value)
        set v25_tokenized to tokenize_formula(v25_value)
        if v25_tokenized.ok is no then
            give back {ok: no, rpn: [], refs: [], ranges: [], message: v25_tokenized.message}
        end
        set v25_parsed to shunting_yard(v25_tokenized.tokens)
        if v25_parsed.ok is no then
            give back {ok: no, rpn: [], refs: [], ranges: [], message: v25_parsed.message}
        end
        set v25_deps to collect_dependencies(v25_parsed.rpn)
        give back {ok: yes, rpn: v25_parsed.rpn, refs: v25_deps.refs, ranges: v25_deps.ranges, message: ""}
    end

    // ---- Value coercion and formatting ----------------------------------
    to is_error_value(v26_value)
        if is_text(v26_value) is no then
            give back no
        end
        if v26_value is ERROR_DIV_ZERO or v26_value is ERROR_VALUE or v26_value is ERROR_REF then
            give back yes
        end
        if v26_value is ERROR_NAME or v26_value is ERROR_NUM or v26_value is ERROR_CYCLE or v26_value is ERROR_PARSE then
            give back yes
        end
        give back no
    end

    to number_or_nothing(v27_value)
        if is_number(v27_value) then
            give back v27_value
        end
        if is_text(v27_value) is no then
            give back nothing
        end
        set v27_clean to trim(v27_value)
        if v27_clean is "" then
            give back nothing
        end
        set v27_result to nothing
        try
            set v27_result to to_number(v27_clean)
        catch v27_error
            set v27_result to nothing
        end
        give back v27_result
    end

    to coerce_number(v28_value)
        if is_error_value(v28_value) then
            give back {ok: no, value: 0, error: v28_value}
        end
        if v28_value is nothing then
            give back {ok: yes, value: 0, error: ""}
        end
        if is_number(v28_value) then
            give back {ok: yes, value: v28_value, error: ""}
        end
        if v28_value is yes then
            give back {ok: yes, value: 1, error: ""}
        end
        if v28_value is no then
            give back {ok: yes, value: 0, error: ""}
        end
        set v28_number to number_or_nothing(v28_value)
        if v28_number is not nothing then
            give back {ok: yes, value: v28_number, error: ""}
        end
        give back {ok: no, value: 0, error: ERROR_VALUE}
    end

    to text_argument(v29_value)
        if is_error_value(v29_value) then
            give back {ok: no, value: "", error: v29_value}
        end
        if v29_value is nothing then
            give back {ok: yes, value: "", error: ""}
        end
        if is_text(v29_value) then
            give back {ok: yes, value: v29_value, error: ""}
        end
        give back {ok: yes, value: format_value(v29_value), error: ""}
    end

    to format_number(v30_value)
        if floor(v30_value) is v30_value then
            give back to_text(floor(v30_value))
        end
        set v30_factor to 10000000000
        set v30_rounded to math.round(v30_value * v30_factor) / v30_factor
        give back to_text(v30_rounded)
    end

    to format_value(v31_value)
        if v31_value is nothing then
            give back ""
        end
        if v31_value is yes then
            give back "TRUE"
        end
        if v31_value is no then
            give back "FALSE"
        end
        if is_number(v31_value) then
            give back format_number(v31_value)
        end
        give back to_text(v31_value)
    end

    to truthy(v32_value)
        if is_error_value(v32_value) then
            give back no
        end
        if v32_value is nothing then
            give back no
        end
        if v32_value is yes then
            give back yes
        end
        if v32_value is no then
            give back no
        end
        if is_number(v32_value) then
            give back v32_value is not 0
        end
        if is_text(v32_value) then
            set v32_clean to trim(v32_value)
            if v32_clean is "" then
                give back no
            end
            if lowercase(v32_clean) is "false" then
                give back no
            end
            give back yes
        end
        give back no
    end

    to flatten_values(v33_values)
        set v33_out to []
        for each v33_value in v33_values
            if is_list(v33_value) then
                for each v33_item in v33_value
                    set v33_out to push(v33_out, v33_item)
                end
            else
                set v33_out to push(v33_out, v33_value)
            end
        end
        give back v33_out
    end

    to numeric_values(v34_values)
        set v34_numbers to []
        set v34_flat to flatten_values(v34_values)
        for each v34_value in v34_flat
            if is_error_value(v34_value) then
                give back {ok: no, numbers: [], error: v34_value}
            end
            if is_number(v34_value) then
                set v34_numbers to push(v34_numbers, v34_value)
            else if is_text(v34_value) then
                set v34_number to number_or_nothing(v34_value)
                if v34_number is not nothing then
                    set v34_numbers to push(v34_numbers, v34_number)
                end
            end
        end
        give back {ok: yes, numbers: v34_numbers, error: ""}
    end

    to sum_numbers(v35_numbers)
        set v35_total to 0
        for each v35_number in v35_numbers
            set v35_total to v35_total + v35_number
        end
        give back v35_total
    end

    to min_numbers(v36_numbers)
        if length(v36_numbers) is 0 then
            give back 0
        end
        set v36_result to v36_numbers[0]
        for each v36_number in v36_numbers
            if v36_number < v36_result then
                set v36_result to v36_number
            end
        end
        give back v36_result
    end

    to max_numbers(v37_numbers)
        if length(v37_numbers) is 0 then
            give back 0
        end
        set v37_result to v37_numbers[0]
        for each v37_number in v37_numbers
            if v37_number > v37_result then
                set v37_result to v37_number
            end
        end
        give back v37_result
    end

    to product_numbers(v38_numbers)
        if length(v38_numbers) is 0 then
            give back 0
        end
        set v38_result to 1
        for each v38_number in v38_numbers
            set v38_result to v38_result * v38_number
        end
        give back v38_result
    end

    to compare_text_values(v39_left, v39_right)
        set v39_a to lowercase(to_text(v39_left))
        set v39_b to lowercase(to_text(v39_right))
        if v39_a is v39_b then
            give back 0
        end
        set v39_pair to sort([v39_a, v39_b])
        if v39_pair[0] is v39_a then
            give back -1
        end
        give back 1
    end

    to compare_values(v40_left, v40_right)
        set v40_left_number to coerce_number(v40_left)
        set v40_right_number to coerce_number(v40_right)
        set v40_use_numeric to no
        if v40_left_number.ok is yes and v40_right_number.ok is yes then
            if is_number(v40_left) or is_number(v40_right) or v40_left is nothing or v40_right is nothing then
                set v40_use_numeric to yes
            else if is_text(v40_left) and is_text(v40_right) then
                if trim(v40_left) is not "" and trim(v40_right) is not "" then
                    set v40_use_numeric to yes
                end
            else
                set v40_use_numeric to yes
            end
        end
        if v40_use_numeric is yes then
            if v40_left_number.value < v40_right_number.value then
                give back -1
            end
            if v40_left_number.value > v40_right_number.value then
                give back 1
            end
            give back 0
        end
        give back compare_text_values(format_value(v40_left), format_value(v40_right))
    end

    to apply_unary_operator(v41_operator, v41_value)
        set v41_number to coerce_number(v41_value)
        if v41_number.ok is no then
            give back v41_number.error
        end
        if v41_operator is "u-" then
            give back -v41_number.value
        end
        give back v41_number.value
    end

    to apply_binary_operator(v42_operator, v42_left, v42_right)
        if v42_operator is "&" then
            if is_error_value(v42_left) then
                give back v42_left
            end
            if is_error_value(v42_right) then
                give back v42_right
            end
            give back format_value(v42_left) + format_value(v42_right)
        end
        if v42_operator is "=" or v42_operator is "==" then
            if is_error_value(v42_left) then
                give back v42_left
            end
            if is_error_value(v42_right) then
                give back v42_right
            end
            give back compare_values(v42_left, v42_right) is 0
        end
        if v42_operator is "<>" or v42_operator is "!=" then
            if is_error_value(v42_left) then
                give back v42_left
            end
            if is_error_value(v42_right) then
                give back v42_right
            end
            give back compare_values(v42_left, v42_right) is not 0
        end
        if v42_operator is "<" or v42_operator is ">" or v42_operator is "<=" or v42_operator is ">=" then
            if is_error_value(v42_left) then
                give back v42_left
            end
            if is_error_value(v42_right) then
                give back v42_right
            end
            set v42_comparison to compare_values(v42_left, v42_right)
            if v42_operator is "<" then
                give back v42_comparison < 0
            end
            if v42_operator is ">" then
                give back v42_comparison > 0
            end
            if v42_operator is "<=" then
                give back v42_comparison <= 0
            end
            give back v42_comparison >= 0
        end
        set v42_left_number to coerce_number(v42_left)
        if v42_left_number.ok is no then
            give back v42_left_number.error
        end
        set v42_right_number to coerce_number(v42_right)
        if v42_right_number.ok is no then
            give back v42_right_number.error
        end
        if v42_operator is "+" then
            give back v42_left_number.value + v42_right_number.value
        end
        if v42_operator is "-" then
            give back v42_left_number.value - v42_right_number.value
        end
        if v42_operator is "*" then
            give back v42_left_number.value * v42_right_number.value
        end
        if v42_operator is "/" then
            if v42_right_number.value is 0 then
                give back ERROR_DIV_ZERO
            end
            give back v42_left_number.value / v42_right_number.value
        end
        if v42_operator is "%" then
            if v42_right_number.value is 0 then
                give back ERROR_DIV_ZERO
            end
            give back v42_left_number.value mod v42_right_number.value
        end
        if v42_operator is "^" then
            give back math.pow(v42_left_number.value, v42_right_number.value)
        end
        give back ERROR_VALUE
    end

    to call_function(v43_name, v43_args)
        set v43_fname to uppercase(v43_name)
        if v43_fname is "SUM" then
            set v43_numbers to numeric_values(v43_args)
            if v43_numbers.ok is no then
                give back v43_numbers.error
            end
            give back sum_numbers(v43_numbers.numbers)
        end
        if v43_fname is "AVERAGE" or v43_fname is "AVG" then
            set v43_numbers to numeric_values(v43_args)
            if v43_numbers.ok is no then
                give back v43_numbers.error
            end
            if length(v43_numbers.numbers) is 0 then
                give back ERROR_DIV_ZERO
            end
            give back sum_numbers(v43_numbers.numbers) / length(v43_numbers.numbers)
        end
        if v43_fname is "MIN" then
            set v43_numbers to numeric_values(v43_args)
            if v43_numbers.ok is no then
                give back v43_numbers.error
            end
            give back min_numbers(v43_numbers.numbers)
        end
        if v43_fname is "MAX" then
            set v43_numbers to numeric_values(v43_args)
            if v43_numbers.ok is no then
                give back v43_numbers.error
            end
            give back max_numbers(v43_numbers.numbers)
        end
        if v43_fname is "PRODUCT" then
            set v43_numbers to numeric_values(v43_args)
            if v43_numbers.ok is no then
                give back v43_numbers.error
            end
            give back product_numbers(v43_numbers.numbers)
        end
        if v43_fname is "COUNT" then
            set v43_flat to flatten_values(v43_args)
            set v43_count to 0
            for each v43_value in v43_flat
                if is_error_value(v43_value) then
                    give back v43_value
                end
                if is_number(v43_value) then
                    set v43_count to v43_count + 1
                else if is_text(v43_value) then
                    if number_or_nothing(v43_value) is not nothing then
                        set v43_count to v43_count + 1
                    end
                end
            end
            give back v43_count
        end
        if v43_fname is "COUNTA" then
            set v43_flat to flatten_values(v43_args)
            set v43_count to 0
            for each v43_value in v43_flat
                if is_error_value(v43_value) then
                    give back v43_value
                end
                if v43_value is not nothing then
                    if format_value(v43_value) is not "" then
                        set v43_count to v43_count + 1
                    end
                end
            end
            give back v43_count
        end
        if v43_fname is "ABS" then
            if length(v43_args) is not 1 then
                give back ERROR_VALUE
            end
            set v43_number to coerce_number(v43_args[0])
            if v43_number.ok is no then
                give back v43_number.error
            end
            give back abs(v43_number.value)
        end
        if v43_fname is "ROUND" then
            if length(v43_args) < 1 or length(v43_args) > 2 then
                give back ERROR_VALUE
            end
            set v43_number to coerce_number(v43_args[0])
            if v43_number.ok is no then
                give back v43_number.error
            end
            set v43_digits to 0
            if length(v43_args) is 2 then
                set v43_digit_number to coerce_number(v43_args[1])
                if v43_digit_number.ok is no then
                    give back v43_digit_number.error
                end
                set v43_digits to math.floor(v43_digit_number.value)
            end
            set v43_factor to 1
            if v43_digits >= 0 then
                repeat v43_digits times
                    set v43_factor to v43_factor * 10
                end
                give back math.round(v43_number.value * v43_factor) / v43_factor
            end
            repeat (0 - v43_digits) times
                set v43_factor to v43_factor * 10
            end
            give back math.round(v43_number.value / v43_factor) * v43_factor
        end
        if v43_fname is "FLOOR" then
            if length(v43_args) is not 1 then
                give back ERROR_VALUE
            end
            set v43_number to coerce_number(v43_args[0])
            if v43_number.ok is no then
                give back v43_number.error
            end
            give back math.floor(v43_number.value)
        end
        if v43_fname is "CEIL" or v43_fname is "CEILING" then
            if length(v43_args) is not 1 then
                give back ERROR_VALUE
            end
            set v43_number to coerce_number(v43_args[0])
            if v43_number.ok is no then
                give back v43_number.error
            end
            give back math.ceil(v43_number.value)
        end
        if v43_fname is "SQRT" then
            if length(v43_args) is not 1 then
                give back ERROR_VALUE
            end
            set v43_number to coerce_number(v43_args[0])
            if v43_number.ok is no then
                give back v43_number.error
            end
            if v43_number.value < 0 then
                give back ERROR_NUM
            end
            give back math.sqrt(v43_number.value)
        end
        if v43_fname is "POWER" or v43_fname is "POW" then
            if length(v43_args) is not 2 then
                give back ERROR_VALUE
            end
            set v43_left to coerce_number(v43_args[0])
            if v43_left.ok is no then
                give back v43_left.error
            end
            set v43_right to coerce_number(v43_args[1])
            if v43_right.ok is no then
                give back v43_right.error
            end
            give back math.pow(v43_left.value, v43_right.value)
        end
        if v43_fname is "MOD" then
            if length(v43_args) is not 2 then
                give back ERROR_VALUE
            end
            set v43_left to coerce_number(v43_args[0])
            if v43_left.ok is no then
                give back v43_left.error
            end
            set v43_right to coerce_number(v43_args[1])
            if v43_right.ok is no then
                give back v43_right.error
            end
            if v43_right.value is 0 then
                give back ERROR_DIV_ZERO
            end
            give back v43_left.value mod v43_right.value
        end
        if v43_fname is "LEN" then
            if length(v43_args) is not 1 then
                give back ERROR_VALUE
            end
            set v43_text_value to text_argument(v43_args[0])
            if v43_text_value.ok is no then
                give back v43_text_value.error
            end
            give back length(v43_text_value.value)
        end
        if v43_fname is "UPPER" then
            if length(v43_args) is not 1 then
                give back ERROR_VALUE
            end
            set v43_text_value to text_argument(v43_args[0])
            if v43_text_value.ok is no then
                give back v43_text_value.error
            end
            give back uppercase(v43_text_value.value)
        end
        if v43_fname is "LOWER" then
            if length(v43_args) is not 1 then
                give back ERROR_VALUE
            end
            set v43_text_value to text_argument(v43_args[0])
            if v43_text_value.ok is no then
                give back v43_text_value.error
            end
            give back lowercase(v43_text_value.value)
        end
        if v43_fname is "TRIM" then
            if length(v43_args) is not 1 then
                give back ERROR_VALUE
            end
            set v43_text_value to text_argument(v43_args[0])
            if v43_text_value.ok is no then
                give back v43_text_value.error
            end
            give back trim(v43_text_value.value)
        end
        if v43_fname is "CONCAT" or v43_fname is "CONCATENATE" then
            set v43_flat to flatten_values(v43_args)
            set v43_out to ""
            for each v43_value in v43_flat
                if is_error_value(v43_value) then
                    give back v43_value
                end
                set v43_out to v43_out + format_value(v43_value)
            end
            give back v43_out
        end
        if v43_fname is "LEFT" then
            if length(v43_args) is not 2 then
                give back ERROR_VALUE
            end
            set v43_text_value to text_argument(v43_args[0])
            if v43_text_value.ok is no then
                give back v43_text_value.error
            end
            set v43_count to coerce_number(v43_args[1])
            if v43_count.ok is no then
                give back v43_count.error
            end
            set v43_amount to math.floor(v43_count.value)
            if v43_amount < 0 then
                give back ERROR_VALUE
            end
            if v43_amount > length(v43_text_value.value) then
                set v43_amount to length(v43_text_value.value)
            end
            give back text.slice(v43_text_value.value, 0, v43_amount)
        end
        if v43_fname is "RIGHT" then
            if length(v43_args) is not 2 then
                give back ERROR_VALUE
            end
            set v43_text_value to text_argument(v43_args[0])
            if v43_text_value.ok is no then
                give back v43_text_value.error
            end
            set v43_count to coerce_number(v43_args[1])
            if v43_count.ok is no then
                give back v43_count.error
            end
            set v43_amount to math.floor(v43_count.value)
            if v43_amount < 0 then
                give back ERROR_VALUE
            end
            if v43_amount > length(v43_text_value.value) then
                set v43_amount to length(v43_text_value.value)
            end
            give back text.slice(v43_text_value.value, length(v43_text_value.value) - v43_amount, v43_amount)
        end
        if v43_fname is "MID" then
            if length(v43_args) is not 3 then
                give back ERROR_VALUE
            end
            set v43_text_value to text_argument(v43_args[0])
            if v43_text_value.ok is no then
                give back v43_text_value.error
            end
            set v43_start_number to coerce_number(v43_args[1])
            if v43_start_number.ok is no then
                give back v43_start_number.error
            end
            set v43_count to coerce_number(v43_args[2])
            if v43_count.ok is no then
                give back v43_count.error
            end
            set v43_start to math.floor(v43_start_number.value) - 1
            set v43_amount to math.floor(v43_count.value)
            if v43_start < 0 or v43_amount < 0 then
                give back ERROR_VALUE
            end
            if v43_start >= length(v43_text_value.value) then
                give back ""
            end
            if v43_start + v43_amount > length(v43_text_value.value) then
                set v43_amount to length(v43_text_value.value) - v43_start
            end
            give back text.slice(v43_text_value.value, v43_start, v43_amount)
        end
        if v43_fname is "AND" then
            set v43_flat to flatten_values(v43_args)
            set v43_result to yes
            for each v43_value in v43_flat
                if is_error_value(v43_value) then
                    give back v43_value
                end
                if truthy(v43_value) is no then
                    set v43_result to no
                end
            end
            give back v43_result
        end
        if v43_fname is "OR" then
            set v43_flat to flatten_values(v43_args)
            set v43_result to no
            for each v43_value in v43_flat
                if is_error_value(v43_value) then
                    give back v43_value
                end
                if truthy(v43_value) is yes then
                    set v43_result to yes
                end
            end
            give back v43_result
        end
        if v43_fname is "NOT" then
            if length(v43_args) is not 1 then
                give back ERROR_VALUE
            end
            if is_error_value(v43_args[0]) then
                give back v43_args[0]
            end
            give back not truthy(v43_args[0])
        end
        if v43_fname is "IF" then
            if length(v43_args) < 2 then
                give back ERROR_VALUE
            end
            if is_error_value(v43_args[0]) then
                give back v43_args[0]
            end
            if truthy(v43_args[0]) is yes then
                give back v43_args[1]
            end
            if length(v43_args) >= 3 then
                give back v43_args[2]
            end
            give back no
        end
        if v43_fname is "IFERROR" then
            if length(v43_args) is not 2 then
                give back ERROR_VALUE
            end
            if is_error_value(v43_args[0]) then
                give back v43_args[1]
            end
            give back v43_args[0]
        end
        if v43_fname is "ISBLANK" then
            if length(v43_args) is not 1 then
                give back ERROR_VALUE
            end
            if v43_args[0] is nothing then
                give back yes
            end
            give back is_text(v43_args[0]) and v43_args[0] is ""
        end
        if v43_fname is "TRUE" then
            give back yes
        end
        if v43_fname is "FALSE" then
            give back no
        end
        give back ERROR_NAME
    end

    // ---- Grid model ------------------------------------------------------
    to empty_sheet()
        give back {name: "Sheet1", rows: DEFAULT_ROWS, cols: DEFAULT_COLS, cells: []}
    end

    to create_sheet(v45_rows, v45_cols)
        set v45_sheet to empty_sheet()
        set v45_row_count to number_or_nothing(v45_rows)
        if v45_row_count is not nothing then
            if v45_row_count >= 1 then
                set v45_sheet.rows to math.floor(v45_row_count)
            end
        end
        set v45_col_count to number_or_nothing(v45_cols)
        if v45_col_count is not nothing then
            if v45_col_count >= 1 then
                set v45_sheet.cols to math.floor(v45_col_count)
            end
        end
        give back v45_sheet
    end

    to find_cell(v46_sheet, v46_row, v46_col)
        for each v46_cell in v46_sheet.cells
            if v46_cell.row is v46_row and v46_cell.col is v46_col then
                give back v46_cell
            end
        end
        give back nothing
    end

    to find_cell_by_ref(v47_sheet, v47_ref)
        set v47_position to reference_position(v47_ref)
        if v47_position is nothing then
            give back nothing
        end
        give back find_cell(v47_sheet, v47_position.row, v47_position.col)
    end

    to cell_value(v48_sheet, v48_ref)
        set v48_cell to find_cell_by_ref(v48_sheet, v48_ref)
        if v48_cell is nothing then
            give back nothing
        end
        give back v48_cell.value
    end

    to input_text(v49_value)
        if v49_value is nothing then
            give back ""
        end
        if is_text(v49_value) then
            give back v49_value
        end
        give back to_text(v49_value)
    end

    to literal_value(v50_input)
        set v50_clean to trim(input_text(v50_input))
        if v50_clean is "" then
            give back nothing
        end
        set v50_number to number_or_nothing(v50_clean)
        if v50_number is not nothing then
            give back v50_number
        end
        give back v50_clean
    end

    to range_positions(v51_range)
        set v51_start to reference_position(v51_range.start)
        set v51_finish to reference_position(v51_range.finish)
        if v51_start is nothing or v51_finish is nothing then
            give back []
        end
        set v51_min_row to v51_start.row
        if v51_finish.row < v51_min_row then
            set v51_min_row to v51_finish.row
        end
        set v51_max_row to v51_start.row
        if v51_finish.row > v51_max_row then
            set v51_max_row to v51_finish.row
        end
        set v51_min_col to v51_start.col
        if v51_finish.col < v51_min_col then
            set v51_min_col to v51_finish.col
        end
        set v51_max_col to v51_start.col
        if v51_finish.col > v51_max_col then
            set v51_max_col to v51_finish.col
        end
        set v51_positions to []
        for each v51_row from v51_min_row to v51_max_row
            for each v51_col from v51_min_col to v51_max_col
                set v51_positions to push(v51_positions, {row: v51_row, col: v51_col})
            end
        end
        give back v51_positions
    end

    to evaluate_rpn(v52_rpn, v52_sheet)
        set v52_stack to []
        for each v52_token in v52_rpn
            if v52_token.type is "number" or v52_token.type is "text" or v52_token.type is "bool" then
                set v52_stack to push(v52_stack, v52_token.value)
            else if v52_token.type is "ref" then
                set v52_stack to push(v52_stack, cell_value(v52_sheet, v52_token.value))
            else if v52_token.type is "range" then
                set v52_values to []
                for each v52_position in range_positions(v52_token)
                    set v52_ref to position_to_ref(v52_position.row, v52_position.col)
                    set v52_values to push(v52_values, cell_value(v52_sheet, v52_ref))
                end
                set v52_stack to push(v52_stack, v52_values)
            else if v52_token.type is "op" then
                if v52_token.value is "u-" or v52_token.value is "u+" then
                    if length(v52_stack) < 1 then
                        give back ERROR_VALUE
                    end
                    set v52_operand to v52_stack[length(v52_stack) - 1]
                    set v52_stack to drop_last(v52_stack)
                    set v52_stack to push(v52_stack, apply_unary_operator(v52_token.value, v52_operand))
                else
                    if length(v52_stack) < 2 then
                        give back ERROR_VALUE
                    end
                    set v52_right to v52_stack[length(v52_stack) - 1]
                    set v52_stack to drop_last(v52_stack)
                    set v52_left to v52_stack[length(v52_stack) - 1]
                    set v52_stack to drop_last(v52_stack)
                    set v52_stack to push(v52_stack, apply_binary_operator(v52_token.value, v52_left, v52_right))
                end
            else if v52_token.type is "func" then
                if length(v52_stack) < v52_token.arity then
                    give back ERROR_VALUE
                end
                set v52_start to length(v52_stack) - v52_token.arity
                set v52_args to []
                set v52_i to v52_start
                while v52_i < length(v52_stack)
                    set v52_args to push(v52_args, v52_stack[v52_i])
                    set v52_i to v52_i + 1
                end
                set v52_stack to drop_last_n(v52_stack, v52_token.arity)
                set v52_stack to push(v52_stack, call_function(v52_token.name, v52_args))
            else if v52_token.type is "error" then
                set v52_stack to push(v52_stack, v52_token.value)
            end
        end
        if length(v52_stack) is not 1 then
            give back ERROR_VALUE
        end
        give back v52_stack[0]
    end

    to is_formula_cell_ready(v53_sheet, v53_ref)
        set v53_cell to find_cell_by_ref(v53_sheet, v53_ref)
        if v53_cell is nothing then
            give back no
        end
        if is_formula_input(v53_cell.input) is no then
            give back no
        end
        give back v53_cell.parse_ok
    end

    to collect_dependency_refs(v54_sheet, v54_rpn)
        set v54_deps to []
        set v54_found to collect_dependencies(v54_rpn)
        for each v54_ref in v54_found.refs
            if is_formula_cell_ready(v54_sheet, v54_ref) then
                set v54_deps to append_unique(v54_deps, v54_ref)
            end
        end
        for each v54_range in v54_found.ranges
            for each v54_position in range_positions(v54_range)
                set v54_ref to position_to_ref(v54_position.row, v54_position.col)
                if is_formula_cell_ready(v54_sheet, v54_ref) then
                    set v54_deps to append_unique(v54_deps, v54_ref)
                end
            end
        end
        give back v54_deps
    end

    to replace_cell_record(v55_sheet, v55_row, v55_col, v55_replacement)
        set v55_out to []
        for each v55_cell in v55_sheet.cells
            if v55_cell.row is v55_row and v55_cell.col is v55_col then
                set v55_out to push(v55_out, v55_replacement)
            else
                set v55_out to push(v55_out, v55_cell)
            end
        end
        set v55_sheet.cells to v55_out
        give back v55_sheet
    end

    to set_cell_value(v56_sheet, v56_row, v56_col, v56_value)
        set v56_cell to find_cell(v56_sheet, v56_row, v56_col)
        if v56_cell is nothing then
            give back v56_sheet
        end
        set v56_replacement to {row: v56_cell.row, col: v56_cell.col, input: v56_cell.input, value: v56_value, rpn: v56_cell.rpn, deps: v56_cell.deps, parse_ok: v56_cell.parse_ok}
        give back replace_cell_record(v56_sheet, v56_row, v56_col, v56_replacement)
    end

    to prepare_cells(v57_sheet)
        set v57_prepared to []
        for each v57_cell in v57_sheet.cells
            if is_formula_input(v57_cell.input) then
                set v57_parsed to parse_formula(v57_cell.input)
                if v57_parsed.ok is yes then
                    set v57_prepared to push(v57_prepared, {row: v57_cell.row, col: v57_cell.col, input: v57_cell.input, value: nothing, rpn: v57_parsed.rpn, deps: [], parse_ok: yes})
                else
                    set v57_prepared to push(v57_prepared, {row: v57_cell.row, col: v57_cell.col, input: v57_cell.input, value: ERROR_PARSE, rpn: [], deps: [], parse_ok: no})
                end
            else
                set v57_prepared to push(v57_prepared, {row: v57_cell.row, col: v57_cell.col, input: v57_cell.input, value: literal_value(v57_cell.input), rpn: [], deps: [], parse_ok: no})
            end
        end
        set v57_sheet.cells to v57_prepared
        set v57_with_deps to []
        for each v57_cell in v57_sheet.cells
            if v57_cell.parse_ok is yes then
                set v57_deps to collect_dependency_refs(v57_sheet, v57_cell.rpn)
                set v57_with_deps to push(v57_with_deps, {row: v57_cell.row, col: v57_cell.col, input: v57_cell.input, value: v57_cell.value, rpn: v57_cell.rpn, deps: v57_deps, parse_ok: yes})
            else
                set v57_with_deps to push(v57_with_deps, v57_cell)
            end
        end
        set v57_sheet.cells to v57_with_deps
        give back v57_sheet
    end

    to deps_for(v58_deps_list, v58_ref)
        for each v58_entry in v58_deps_list
            if v58_entry.ref is v58_ref then
                give back v58_entry.deps
            end
        end
        give back []
    end

    to build_graph(v59_sheet)
        set v59_refs to []
        set v59_deps_list to []
        for each v59_cell in v59_sheet.cells
            if is_formula_input(v59_cell.input) and v59_cell.parse_ok is yes then
                set v59_ref to position_to_ref(v59_cell.row, v59_cell.col)
                set v59_refs to push(v59_refs, v59_ref)
                set v59_deps_list to push(v59_deps_list, {ref: v59_ref, deps: v59_cell.deps})
            end
        end
        set v59_remaining to v59_refs
        set v59_order to []
        set v59_progress to yes
        while v59_progress is yes and length(v59_remaining) > 0
            set v59_progress to no
            set v59_next_remaining to []
            set v59_ready_now to []
            for each v59_ref in v59_remaining
                set v59_deps to deps_for(v59_deps_list, v59_ref)
                set v59_blocked to no
                for each v59_dep in v59_deps
                    if v59_dep is in v59_remaining then
                        set v59_blocked to yes
                    end
                end
                if v59_blocked is no then
                    set v59_ready_now to push(v59_ready_now, v59_ref)
                    set v59_progress to yes
                else
                    set v59_next_remaining to push(v59_next_remaining, v59_ref)
                end
            end
            for each v59_ref in v59_ready_now
                set v59_order to push(v59_order, v59_ref)
            end
            set v59_remaining to v59_next_remaining
        end
        give back {order: v59_order, cycles: v59_remaining}
    end

    to recalculate(v60_sheet)
        set v60_sheet to prepare_cells(v60_sheet)
        set v60_graph to build_graph(v60_sheet)
        for each v60_ref in v60_graph.order
            set v60_cell to find_cell_by_ref(v60_sheet, v60_ref)
            if v60_cell is not nothing then
                set v60_value to evaluate_rpn(v60_cell.rpn, v60_sheet)
                set v60_sheet to set_cell_value(v60_sheet, v60_cell.row, v60_cell.col, v60_value)
            end
        end
        for each v60_ref in v60_graph.cycles
            set v60_cell to find_cell_by_ref(v60_sheet, v60_ref)
            if v60_cell is not nothing then
                set v60_sheet to set_cell_value(v60_sheet, v60_cell.row, v60_cell.col, ERROR_CYCLE)
            end
        end
        give back v60_sheet
    end

    to store_input(v61_sheet, v61_ref, v61_input)
        set v61_position to reference_position(v61_ref)
        if v61_position is nothing then
            give back v61_sheet
        end
        set v61_cell to find_cell(v61_sheet, v61_position.row, v61_position.col)
        if v61_cell is nothing then
            set v61_new_cell to {row: v61_position.row, col: v61_position.col, input: input_text(v61_input), value: nothing, rpn: [], deps: [], parse_ok: no}
            set v61_sheet.cells to push(v61_sheet.cells, v61_new_cell)
        else
            set v61_replacement to {row: v61_cell.row, col: v61_cell.col, input: input_text(v61_input), value: nothing, rpn: [], deps: [], parse_ok: no}
            set v61_sheet to replace_cell_record(v61_sheet, v61_position.row, v61_position.col, v61_replacement)
        end
        give back v61_sheet
    end

    to set_cell(v62_sheet, v62_ref, v62_input)
        set v62_sheet to store_input(v62_sheet, v62_ref, v62_input)
        give back recalculate(v62_sheet)
    end

    to set_cell_at(v63_sheet, v63_row, v63_col, v63_input)
        give back set_cell(v63_sheet, position_to_ref(v63_row, v63_col), v63_input)
    end

    to clear_cell(v64_sheet, v64_ref)
        set v64_position to reference_position(v64_ref)
        if v64_position is nothing then
            give back v64_sheet
        end
        set v64_out to []
        for each v64_cell in v64_sheet.cells
            if v64_cell.row is not v64_position.row or v64_cell.col is not v64_position.col then
                set v64_out to push(v64_out, v64_cell)
            end
        end
        set v64_sheet.cells to v64_out
        give back recalculate(v64_sheet)
    end

    to get_cell(v65_sheet, v65_ref)
        give back find_cell_by_ref(v65_sheet, v65_ref)
    end

    to get_value(v66_sheet, v66_ref)
        give back cell_value(v66_sheet, v66_ref)
    end

    to get_input(v67_sheet, v67_ref)
        set v67_cell to find_cell_by_ref(v67_sheet, v67_ref)
        if v67_cell is nothing then
            give back ""
        end
        give back v67_cell.input
    end

    to has_cell(v68_sheet, v68_ref)
        give back find_cell_by_ref(v68_sheet, v68_ref) is not nothing
    end

    to used_bounds(v69_sheet)
        set v69_min_row to -1
        set v69_max_row to -1
        set v69_min_col to -1
        set v69_max_col to -1
        for each v69_cell in v69_sheet.cells
            if trim(v69_cell.input) is not "" then
                if v69_min_row < 0 or v69_cell.row < v69_min_row then
                    set v69_min_row to v69_cell.row
                end
                if v69_max_row < 0 or v69_cell.row > v69_max_row then
                    set v69_max_row to v69_cell.row
                end
                if v69_min_col < 0 or v69_cell.col < v69_min_col then
                    set v69_min_col to v69_cell.col
                end
                if v69_max_col < 0 or v69_cell.col > v69_max_col then
                    set v69_max_col to v69_cell.col
                end
            end
        end
        if v69_max_row < 0 then
            give back {min_row: 0, max_row: -1, min_col: 0, max_col: -1, rows: 0, cols: 0}
        end
        give back {min_row: v69_min_row, max_row: v69_max_row, min_col: v69_min_col, max_col: v69_max_col, rows: v69_max_row - v69_min_row + 1, cols: v69_max_col - v69_min_col + 1}
    end

    to topological_order(v70_sheet)
        set v70_sheet to recalculate(v70_sheet)
        set v70_graph to build_graph(v70_sheet)
        give back {order: v70_graph.order, cycles: v70_graph.cycles}
    end

    // ---- CSV import and export ------------------------------------------
    to csv_escape(v71_value)
        set v71_out to format_value(v71_value)
        if contains(v71_out, ",") or contains(v71_out, "\"") or contains(v71_out, "\n") or contains(v71_out, "\r") then
            set v71_out to text.replace(v71_out, "\"", "\"\"")
            give back "\"" + v71_out + "\""
        end
        give back v71_out
    end

    to export_value(v72_cell, v72_use_formulas)
        if v72_cell is nothing then
            give back ""
        end
        if v72_use_formulas is yes then
            give back v72_cell.input
        end
        give back format_value(v72_cell.value)
    end

    to export_csv_options(v73_sheet, v73_options)
        set v73_opts to v73_options
        if v73_opts is nothing then
            set v73_opts to {}
        end
        set v73_use_formulas to no
        if v73_opts.formulas is yes then
            set v73_use_formulas to yes
        end
        set v73_start_row to 0
        set v73_start_col to 0
        set v73_bounds to used_bounds(v73_sheet)
        set v73_end_row to v73_bounds.max_row
        set v73_end_col to v73_bounds.max_col
        if v73_opts.start_ref is not nothing then
            set v73_position to reference_position(v73_opts.start_ref)
            if v73_position is not nothing then
                set v73_start_row to v73_position.row
                set v73_start_col to v73_position.col
            end
        end
        if v73_opts.end_ref is not nothing then
            set v73_position to reference_position(v73_opts.end_ref)
            if v73_position is not nothing then
                set v73_end_row to v73_position.row
                set v73_end_col to v73_position.col
            end
        end
        if v73_end_row < v73_start_row or v73_end_col < v73_start_col then
            give back ""
        end
        set v73_lines to []
        for each v73_row from v73_start_row to v73_end_row
            set v73_cells to []
            for each v73_col from v73_start_col to v73_end_col
                set v73_cell to find_cell(v73_sheet, v73_row, v73_col)
                set v73_cells to push(v73_cells, csv_escape(export_value(v73_cell, v73_use_formulas)))
            end
            set v73_lines to push(v73_lines, text.join(v73_cells, ","))
        end
        give back text.join(v73_lines, "\n")
    end

    to export_csv(v74_sheet)
        give back export_csv_options(v74_sheet, {})
    end

    to write_csv(v75_sheet, v75_path)
        files.write(v75_path, export_csv(v75_sheet))
        give back v75_path
    end

    to load_csv(v76_text_value)
        set v76_sheet to empty_sheet()
        set v76_rows to csv.parse(v76_text_value)
        set v76_row_index to 0
        for each v76_row in v76_rows
            set v76_col_index to 0
            for each v76_value in v76_row
                if to_text(v76_value) is not "" then
                    set v76_ref to position_to_ref(v76_row_index, v76_col_index)
                    set v76_sheet to store_input(v76_sheet, v76_ref, v76_value)
                end
                set v76_col_index to v76_col_index + 1
            end
            set v76_row_index to v76_row_index + 1
        end
        if v76_row_index > v76_sheet.rows then
            set v76_sheet.rows to v76_row_index
        end
        give back recalculate(v76_sheet)
    end

    to read_csv(v77_path)
        give back load_csv(files.read(v77_path))
    end

    // ---- TUI rendering and commands -------------------------------------
    to repeat_text(v78_value, v78_count)
        set v78_out to ""
        set v78_i to 0
        while v78_i < v78_count
            set v78_out to v78_out + v78_value
            set v78_i to v78_i + 1
        end
        give back v78_out
    end

    to truncate_display(v79_value, v79_width)
        if v79_width <= 0 then
            give back ""
        end
        if length(v79_value) <= v79_width then
            give back v79_value
        end
        if v79_width <= 3 then
            give back text.slice(v79_value, 0, v79_width)
        end
        give back text.slice(v79_value, 0, v79_width - 3) + "..."
    end

    to display_cell(v80_value)
        set v80_out to format_value(v80_value)
        set v80_out to text.replace(v80_out, "\r", " ")
        set v80_out to text.replace(v80_out, "\n", " ")
        set v80_out to text.replace(v80_out, "\t", " ")
        give back v80_out
    end

    to pad_display(v81_value, v81_width)
        set v81_shortened to truncate_display(v81_value, v81_width)
        if length(v81_shortened) < v81_width then
            set v81_shortened to v81_shortened + repeat_text(" ", v81_width - length(v81_shortened))
        end
        give back v81_shortened
    end

    to render_column_widths(v82_sheet, v82_start_row, v82_end_row, v82_start_col, v82_end_col, v82_max_width)
        set v82_widths to []
        for each v82_col from v82_start_col to v82_end_col
            set v82_width to length(column_label(v82_col))
            for each v82_cell in v82_sheet.cells
                if v82_cell.col is v82_col and v82_cell.row >= v82_start_row and v82_cell.row <= v82_end_row then
                    set v82_cell_width to length(display_cell(v82_cell.value))
                    if v82_cell_width > v82_width then
                        set v82_width to v82_cell_width
                    end
                end
            end
            if v82_width > v82_max_width then
                set v82_width to v82_max_width
            end
            if v82_width < 3 then
                set v82_width to 3
            end
            set v82_widths to push(v82_widths, v82_width)
        end
        give back v82_widths
    end

    to render_sheet(v83_sheet, v83_options)
        set v83_opts to v83_options
        if v83_opts is nothing then
            set v83_opts to {}
        end
        set v83_start_row to 0
        if v83_opts.start_row is not nothing then
            set v83_start_row to math.floor(coerce_number(v83_opts.start_row).value)
        end
        set v83_start_col to 0
        if v83_opts.start_col is not nothing then
            set v83_start_col to math.floor(coerce_number(v83_opts.start_col).value)
        end
        set v83_height to 10
        if v83_opts.height is not nothing then
            set v83_height to math.floor(coerce_number(v83_opts.height).value)
        end
        if v83_height < 1 then
            set v83_height to 1
        end
        set v83_width_count to 6
        if v83_opts.width is not nothing then
            set v83_width_count to math.floor(coerce_number(v83_opts.width).value)
        end
        if v83_width_count < 1 then
            set v83_width_count to 1
        end
        set v83_max_width to DEFAULT_MAX_WIDTH
        if v83_opts.max_width is not nothing then
            set v83_max_width to math.floor(coerce_number(v83_opts.max_width).value)
        end
        if v83_max_width < 3 then
            set v83_max_width to 3
        end
        if v83_start_row < 0 then
            set v83_start_row to 0
        end
        if v83_start_col < 0 then
            set v83_start_col to 0
        end
        set v83_end_row to v83_start_row + v83_height - 1
        if v83_end_row >= v83_sheet.rows then
            set v83_end_row to v83_sheet.rows - 1
        end
        set v83_end_col to v83_start_col + v83_width_count - 1
        if v83_end_col >= v83_sheet.cols then
            set v83_end_col to v83_sheet.cols - 1
        end
        set v83_cursor_row to -1
        if v83_opts.cursor_row is not nothing then
            set v83_cursor_row to math.floor(coerce_number(v83_opts.cursor_row).value)
        end
        set v83_widths to render_column_widths(v83_sheet, v83_start_row, v83_end_row, v83_start_col, v83_end_col, v83_max_width)
        set v83_row_width to length(to_text(v83_end_row + 1))
        if v83_row_width < 1 then
            set v83_row_width to 1
        end
        set v83_header_cells to []
        for each v83_col from v83_start_col to v83_end_col
            set v83_header_cells to push(v83_header_cells, pad_display(column_label(v83_col), v83_widths[v83_col - v83_start_col]))
        end
        set v83_lines to []
        set v83_lines to push(v83_lines, " " + repeat_text(" ", v83_row_width) + " " + text.join(v83_header_cells, " | "))
        for each v83_row from v83_start_row to v83_end_row
            set v83_marker to " "
            if v83_row is v83_cursor_row then
                set v83_marker to ">"
            end
            set v83_row_label to to_text(v83_row + 1)
            if length(v83_row_label) < v83_row_width then
                set v83_row_label to repeat_text(" ", v83_row_width - length(v83_row_label)) + v83_row_label
            end
            set v83_cells to []
            for each v83_col from v83_start_col to v83_end_col
                set v83_cell to find_cell(v83_sheet, v83_row, v83_col)
                set v83_value to nothing
                if v83_cell is not nothing then
                    set v83_value to v83_cell.value
                end
                set v83_cells to push(v83_cells, pad_display(display_cell(v83_value), v83_widths[v83_col - v83_start_col]))
            end
            set v83_lines to push(v83_lines, v83_marker + v83_row_label + " " + text.join(v83_cells, " | "))
        end
        give back text.join(v83_lines, "\n")
    end

    to render(v84_sheet)
        give back render_sheet(v84_sheet, {})
    end

    to initial_state(v85_sheet)
        give back {sheet: v85_sheet, cursor_row: 0, cursor_col: 0, offset_row: 0, offset_col: 0, page_rows: 10, page_cols: 6, message: "", running: yes}
    end

    to keep_state_visible(v86_state)
        if v86_state.cursor_row < v86_state.offset_row then
            set v86_state.offset_row to v86_state.cursor_row
        end
        if v86_state.cursor_row >= v86_state.offset_row + v86_state.page_rows then
            set v86_state.offset_row to v86_state.cursor_row - v86_state.page_rows + 1
        end
        if v86_state.cursor_col < v86_state.offset_col then
            set v86_state.offset_col to v86_state.cursor_col
        end
        if v86_state.cursor_col >= v86_state.offset_col + v86_state.page_cols then
            set v86_state.offset_col to v86_state.cursor_col - v86_state.page_cols + 1
        end
        if v86_state.offset_row < 0 then
            set v86_state.offset_row to 0
        end
        if v86_state.offset_col < 0 then
            set v86_state.offset_col to 0
        end
        give back v86_state
    end

    to move_state(v87_state, v87_row_delta, v87_col_delta)
        set v87_state.cursor_row to v87_state.cursor_row + v87_row_delta
        set v87_state.cursor_col to v87_state.cursor_col + v87_col_delta
        if v87_state.cursor_row < 0 then
            set v87_state.cursor_row to 0
        end
        if v87_state.cursor_col < 0 then
            set v87_state.cursor_col to 0
        end
        if v87_state.cursor_row >= v87_state.sheet.rows then
            set v87_state.cursor_row to v87_state.sheet.rows - 1
        end
        if v87_state.cursor_col >= v87_state.sheet.cols then
            set v87_state.cursor_col to v87_state.sheet.cols - 1
        end
        give back keep_state_visible(v87_state)
    end

    to goto_state(v88_state, v88_ref)
        set v88_position to reference_position(v88_ref)
        if v88_position is nothing then
            set v88_state.message to "Invalid reference: " + v88_ref
            give back v88_state
        end
        set v88_state.cursor_row to v88_position.row
        set v88_state.cursor_col to v88_position.col
        set v88_state.message to "Moved to " + normalize_reference(v88_ref)
        give back keep_state_visible(v88_state)
    end

    to set_state_cell(v89_state, v89_input)
        set v89_ref to position_to_ref(v89_state.cursor_row, v89_state.cursor_col)
        set v89_state.sheet to set_cell(v89_state.sheet, v89_ref, v89_input)
        set v89_state.message to "Set " + v89_ref
        give back v89_state
    end

    to clear_state_cell(v90_state)
        set v90_ref to position_to_ref(v90_state.cursor_row, v90_state.cursor_col)
        set v90_state.sheet to clear_cell(v90_state.sheet, v90_ref)
        set v90_state.message to "Cleared " + v90_ref
        give back v90_state
    end

    to words_of(v91_line)
        set v91_out to []
        for each v91_word in text.split(trim(v91_line), " ")
            if v91_word is not "" then
                set v91_out to push(v91_out, v91_word)
            end
        end
        give back v91_out
    end

    to render_state(v92_state)
        set v92_body to render_sheet(v92_state.sheet, {start_row: v92_state.offset_row, start_col: v92_state.offset_col, height: v92_state.page_rows, width: v92_state.page_cols, cursor_row: v92_state.cursor_row, max_width: DEFAULT_MAX_WIDTH})
        set v92_position to position_to_ref(v92_state.cursor_row, v92_state.cursor_col)
        set v92_status to "Cell " + v92_position + "  " + v92_state.message
        give back v92_body + "\n" + v92_status
    end

    to apply_command(v93_state, v93_line)
        set v93_words to words_of(v93_line)
        if length(v93_words) is 0 then
            give back v93_state
        end
        set v93_command to lowercase(v93_words[0])
        if v93_command is "quit" or v93_command is "exit" or v93_command is "q" then
            set v93_state.running to no
            set v93_state.message to "Goodbye."
            give back v93_state
        end
        if v93_command is "help" or v93_command is "?" then
            set v93_state.message to "Commands: move up/down/left/right [n], goto A1, set <value>, clear, export <file>, import <file>, render, quit"
            give back v93_state
        end
        if v93_command is "up" or v93_command is "k" then
            give back move_state(v93_state, -1, 0)
        end
        if v93_command is "down" or v93_command is "j" then
            give back move_state(v93_state, 1, 0)
        end
        if v93_command is "left" or v93_command is "h" then
            give back move_state(v93_state, 0, -1)
        end
        if v93_command is "right" or v93_command is "l" then
            give back move_state(v93_state, 0, 1)
        end
        if v93_command is "move" then
            if length(v93_words) < 2 then
                set v93_state.message to "move needs a direction."
                give back v93_state
            end
            set v93_direction to lowercase(v93_words[1])
            set v93_amount to 1
            if length(v93_words) >= 3 then
                set v93_parsed_amount to number_or_nothing(v93_words[2])
                if v93_parsed_amount is not nothing then
                    set v93_amount to math.floor(v93_parsed_amount)
                end
            end
            if v93_direction is "up" then
                give back move_state(v93_state, -v93_amount, 0)
            end
            if v93_direction is "down" then
                give back move_state(v93_state, v93_amount, 0)
            end
            if v93_direction is "left" then
                give back move_state(v93_state, 0, -v93_amount)
            end
            if v93_direction is "right" then
                give back move_state(v93_state, 0, v93_amount)
            end
            set v93_state.message to "Unknown direction: " + v93_direction
            give back v93_state
        end
        if v93_command is "goto" or v93_command is "go" then
            if length(v93_words) < 2 then
                set v93_state.message to "goto needs a cell reference."
                give back v93_state
            end
            give back goto_state(v93_state, v93_words[1])
        end
        if v93_command is "set" then
            if length(v93_words) < 2 then
                set v93_state.message to "set needs a value."
                give back v93_state
            end
            set v93_input to text.join(skip(v93_words, 1), " ")
            give back set_state_cell(v93_state, v93_input)
        end
        if v93_command is "clear" then
            give back clear_state_cell(v93_state)
        end
        if v93_command is "export" then
            if length(v93_words) < 2 then
                set v93_state.message to "export needs a file path."
                give back v93_state
            end
            write_csv(v93_state.sheet, v93_words[1])
            set v93_state.message to "Exported " + v93_words[1]
            give back v93_state
        end
        if v93_command is "import" then
            if length(v93_words) < 2 then
                set v93_state.message to "import needs a file path."
                give back v93_state
            end
            set v93_state.sheet to read_csv(v93_words[1])
            set v93_state.message to "Imported " + v93_words[1]
            give back keep_state_visible(v93_state)
        end
        if v93_command is "render" then
            set v93_state.message to render_state(v93_state)
            give back v93_state
        end
        set v93_state.message to "Unknown command: " + v93_command
        give back v93_state
    end

    // ---- CLI -------------------------------------------------------------
    to parse_assignment(v94_value)
        set v94_equals to text.index_of(v94_value, "=")
        if v94_equals is nothing then
            give back {ok: no, ref: "", input: "", message: "Assignment needs REF=VALUE."}
        end
        set v94_ref to text.slice(v94_value, 0, v94_equals)
        if reference_position(v94_ref) is nothing then
            give back {ok: no, ref: "", input: "", message: "Invalid cell reference: " + v94_ref}
        end
        set v94_input to text.slice(v94_value, v94_equals + 1, length(v94_value) - v94_equals - 1)
        give back {ok: yes, ref: normalize_reference(v94_ref), input: v94_input, message: ""}
    end

    to parse_positive_integer(v95_value, v95_fallback)
        set v95_number to number_or_nothing(v95_value)
        if v95_number is nothing then
            give back v95_fallback
        end
        set v95_whole to math.floor(v95_number)
        if v95_whole < 1 then
            give back v95_fallback
        end
        give back v95_whole
    end

    to parse_arguments(v96_arguments)
        set v96_options to {path: nothing, export_path: nothing, interactive: no, help: no, width: 6, height: 10, sets: [], error: nothing}
        set v96_i to 0
        while v96_i < length(v96_arguments)
            set v96_argument to v96_arguments[v96_i]
            if v96_argument is "--help" or v96_argument is "-h" then
                set v96_options.help to yes
                set v96_i to v96_i + 1
            else if v96_argument is "--interactive" or v96_argument is "-i" then
                set v96_options.interactive to yes
                set v96_i to v96_i + 1
            else if v96_argument is "--export" then
                if v96_i + 1 >= length(v96_arguments) then
                    set v96_options.error to "--export needs a file path."
                    give back v96_options
                end
                set v96_options.export_path to v96_arguments[v96_i + 1]
                set v96_i to v96_i + 2
            else if text.starts_with(v96_argument, "--export=") then
                set v96_options.export_path to text.slice(v96_argument, 9, length(v96_argument) - 9)
                set v96_i to v96_i + 1
            else if v96_argument is "--width" then
                if v96_i + 1 >= length(v96_arguments) then
                    set v96_options.error to "--width needs a number."
                    give back v96_options
                end
                set v96_options.width to parse_positive_integer(v96_arguments[v96_i + 1], v96_options.width)
                set v96_i to v96_i + 2
            else if text.starts_with(v96_argument, "--width=") then
                set v96_options.width to parse_positive_integer(text.slice(v96_argument, 8, length(v96_argument) - 8), v96_options.width)
                set v96_i to v96_i + 1
            else if v96_argument is "--height" then
                if v96_i + 1 >= length(v96_arguments) then
                    set v96_options.error to "--height needs a number."
                    give back v96_options
                end
                set v96_options.height to parse_positive_integer(v96_arguments[v96_i + 1], v96_options.height)
                set v96_i to v96_i + 2
            else if text.starts_with(v96_argument, "--height=") then
                set v96_options.height to parse_positive_integer(text.slice(v96_argument, 9, length(v96_argument) - 9), v96_options.height)
                set v96_i to v96_i + 1
            else if v96_argument is "--set" then
                if v96_i + 1 >= length(v96_arguments) then
                    set v96_options.error to "--set needs REF=VALUE."
                    give back v96_options
                end
                set v96_parsed to parse_assignment(v96_arguments[v96_i + 1])
                if v96_parsed.ok is no then
                    set v96_options.error to v96_parsed.message
                    give back v96_options
                end
                set v96_options.sets to push(v96_options.sets, {ref: v96_parsed.ref, input: v96_parsed.input})
                set v96_i to v96_i + 2
            else if text.starts_with(v96_argument, "--set=") then
                set v96_parsed to parse_assignment(text.slice(v96_argument, 6, length(v96_argument) - 6))
                if v96_parsed.ok is no then
                    set v96_options.error to v96_parsed.message
                    give back v96_options
                end
                set v96_options.sets to push(v96_options.sets, {ref: v96_parsed.ref, input: v96_parsed.input})
                set v96_i to v96_i + 1
            else if text.starts_with(v96_argument, "-") then
                set v96_options.error to "Unknown option: " + v96_argument
                give back v96_options
            else if v96_options.path is nothing then
                set v96_options.path to v96_argument
                set v96_i to v96_i + 1
            else
                set v96_options.error to "Unexpected argument: " + v96_argument
                give back v96_options
            end
        end
        give back v96_options
    end

    to usage()
        set v97_lines to [
            "Usage: rb run src/spreadsheet.rb [file.csv] [options]",
            "  --interactive, -i   open the line-oriented TUI",
            "  --set REF=VALUE     set a cell before rendering or exporting",
            "  --export FILE       write the sheet to a CSV file",
            "  --width N           number of columns to render (default 6)",
            "  --height N          number of rows to render (default 10)",
            "  --help, -h          show this help",
            "",
            "Formula examples: =A1+B1, =SUM(A1:A10), =IF(A1>0,1,0), =AVERAGE(B1:B4)",
            "TUI commands: move up/down/left/right [n], goto A1, set <value>, clear, export <file>, import <file>, render, quit"
        ]
        give back text.join(v97_lines, "\n")
    end

    to run_tui(v98_sheet)
        set v98_state to initial_state(v98_sheet)
        while v98_state.running is yes
            say render_state(v98_state)
            print "> "
            set v98_line to ""
            try
                set v98_line to input()
            catch v98_error
                set v98_line to "quit"
            end
            set v98_state to apply_command(v98_state, v98_line)
        end
        say "Goodbye."
    end

    to main(v99_arguments)
        set v99_options to parse_arguments(v99_arguments)
        if v99_options.help is yes then
            say usage()
            give back nothing
        end
        if v99_options.error is not nothing then
            console.error("Error: " + v99_options.error)
            console.error(usage())
            give back nothing
        end
        if v99_options.path is nothing and v99_options.interactive is no and v99_options.export_path is nothing and length(v99_options.sets) is 0 then
            say usage()
            give back nothing
        end
        set v99_sheet to empty_sheet()
        if v99_options.path is not nothing then
            if files.exists(v99_options.path) then
                set v99_sheet to read_csv(v99_options.path)
            else
                console.error("Error: file not found: " + v99_options.path)
                give back nothing
            end
        end
        for each v99_assignment in v99_options.sets
            set v99_sheet to set_cell(v99_sheet, v99_assignment.ref, v99_assignment.input)
        end
        if v99_options.export_path is not nothing then
            write_csv(v99_sheet, v99_options.export_path)
            say "Exported " + v99_options.export_path
            give back nothing
        end
        if v99_options.interactive is yes then
            run_tui(v99_sheet)
            give back nothing
        end
        say render_sheet(v99_sheet, {width: v99_options.width, height: v99_options.height})
    end

    export all
end
