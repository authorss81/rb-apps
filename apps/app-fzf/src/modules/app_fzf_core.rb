// app-fzf core: a deterministic fuzzy finder engine, preview renderer,
// multi-selection state machine, configurable key bindings, and a line-based
// TUI.  The matching, filtering, preview, and key layers are pure functions so
// they can be tested without a terminal.
constant FZ_APP_NAME to "app-fzf"
constant FZ_APP_VERSION to "0.1.0"
constant FZ_MATCH_SCORE to 10
constant FZ_BOUNDARY_SCORE to 8
constant FZ_CONSECUTIVE_SCORE to 8
constant FZ_FIRST_SCORE to 4
constant FZ_GAP_PENALTY to 2
constant FZ_DEFAULT_PREVIEW_LINES to 12
constant FZ_DEFAULT_WIDTH to 100
constant FZ_DEFAULT_HEIGHT to 24
constant FZ_MAX_LAYOUT_NUMBER to 10000
constant FZ_BOUNDARY_CHARS to ["/", "\\", "_", "-", ".", " ", ":", ",", "(", ")", "[", "]"]
constant FZ_LBRACE to bytes.text([123])
constant FZ_RBRACE to bytes.text([125])
constant FZ_ESC to bytes.text([27])
constant FZ_NUL to bytes.text([0])
to fz_ph(fz_ph__ph_name)
    give back FZ_LBRACE + fz_ph__ph_name + FZ_RBRACE
end
to fz_char_at(fz_char_at__fca_text, fz_char_at__fca_index)
    if fz_char_at__fca_index < 0 then
        give back ""
    end
    if fz_char_at__fca_index >= length(fz_char_at__fca_text) then
        give back ""
    end
    give back text.slice(fz_char_at__fca_text, fz_char_at__fca_index, 1)
end
to fz_repeat(fz_repeat__frp_text, fz_repeat__frp_count)
    set fz_repeat__frp_out to ""
    set fz_repeat__frp_i to 0
    while fz_repeat__frp_i < fz_repeat__frp_count
        set fz_repeat__frp_out to fz_repeat__frp_out + fz_repeat__frp_text
        set fz_repeat__frp_i to fz_repeat__frp_i + 1
    end
    give back fz_repeat__frp_out
end
to fz_clamp(fz_clamp__fcl_value, fz_clamp__fcl_low, fz_clamp__fcl_high)
    if fz_clamp__fcl_value < fz_clamp__fcl_low then
        give back fz_clamp__fcl_low
    end
    if fz_clamp__fcl_value > fz_clamp__fcl_high then
        give back fz_clamp__fcl_high
    end
    give back fz_clamp__fcl_value
end
to fz_min(fz_min__fmn_left, fz_min__fmn_right)
    if fz_min__fmn_left < fz_min__fmn_right then
        give back fz_min__fmn_left
    end
    give back fz_min__fmn_right
end
to fz_max(fz_max__fmx_left, fz_max__fmx_right)
    if fz_max__fmx_left > fz_max__fmx_right then
        give back fz_max__fmx_left
    end
    give back fz_max__fmx_right
end
to fz_prepend(fz_prepend__fpp_values, fz_prepend__fpp_value)
    set fz_prepend__fpp_out to [fz_prepend__fpp_value]
    for each fz_prepend__fpp_item in fz_prepend__fpp_values
        set fz_prepend__fpp_out to push(fz_prepend__fpp_out, fz_prepend__fpp_item)
    end
    give back fz_prepend__fpp_out
end
to fz_remove_at(fz_remove_at__fra_values, fz_remove_at__fra_index)
    set fz_remove_at__fra_out to []
    set fz_remove_at__fra_i to 0
    for each fz_remove_at__fra_item in fz_remove_at__fra_values
        if fz_remove_at__fra_i is not fz_remove_at__fra_index then
            set fz_remove_at__fra_out to push(fz_remove_at__fra_out, fz_remove_at__fra_item)
        end
        set fz_remove_at__fra_i to fz_remove_at__fra_i + 1
    end
    give back fz_remove_at__fra_out
end
to fz_list_has(fz_list_has__flh_values, fz_list_has__flh_value)
    for each fz_list_has__flh_item in fz_list_has__flh_values
        if fz_list_has__flh_item is fz_list_has__flh_value then
            give back yes
        end
    end
    give back no
end
to fz_is_digit_char(fz_is_digit_char__fdc_char)
    if fz_is_digit_char__fdc_char is "" then
        give back no
    end
    give back text.contains("0123456789", fz_is_digit_char__fdc_char)
end
to fz_is_alpha_char(fz_is_alpha_char__fac_char)
    if fz_is_alpha_char__fac_char is "" then
        give back no
    end
    set fz_is_alpha_char__fac_lower to text.lowercase(fz_is_alpha_char__fac_char)
    give back text.contains("abcdefghijklmnopqrstuvwxyz", fz_is_alpha_char__fac_lower)
end
to fz_is_space_char(fz_is_space_char__fsc_char)
    if fz_is_space_char__fsc_char is " " then
        give back yes
    end
    if fz_is_space_char__fsc_char is "\t" then
        give back yes
    end
    if fz_is_space_char__fsc_char is "\r" then
        give back yes
    end
    if fz_is_space_char__fsc_char is "\n" then
        give back yes
    end
    give back no
end
to fz_has_upper(fz_has_upper__fhu_text)
    set fz_has_upper__fhu_i to 0
    while fz_has_upper__fhu_i < length(fz_has_upper__fhu_text)
        set fz_has_upper__fhu_char to fz_char_at(fz_has_upper__fhu_text, fz_has_upper__fhu_i)
        if fz_has_upper__fhu_char is text.uppercase(fz_has_upper__fhu_char) and text.lowercase(fz_has_upper__fhu_char) is not fz_has_upper__fhu_char then
            give back yes
        end
        set fz_has_upper__fhu_i to fz_has_upper__fhu_i + 1
    end
    give back no
end
to fz_is_boundary_char(fz_is_boundary_char__fbc_char)
    if fz_is_boundary_char__fbc_char is "" then
        give back no
    end
    for each fz_is_boundary_char__fbc_sep in FZ_BOUNDARY_CHARS
        if fz_is_boundary_char__fbc_char is fz_is_boundary_char__fbc_sep then
            give back yes
        end
    end
    give back no
end
to fz_is_boundary(fz_is_boundary__fib_text, fz_is_boundary__fib_pos)
    if fz_is_boundary__fib_pos <= 0 then
        give back yes
    end
    set fz_is_boundary__fib_prev to fz_char_at(fz_is_boundary__fib_text, fz_is_boundary__fib_pos - 1)
    set fz_is_boundary__fib_cur to fz_char_at(fz_is_boundary__fib_text, fz_is_boundary__fib_pos)
    if fz_is_boundary_char(fz_is_boundary__fib_prev) then
        give back yes
    end
    if fz_is_alpha_char(fz_is_boundary__fib_prev) and fz_is_alpha_char(fz_is_boundary__fib_cur) then
        if fz_is_boundary__fib_prev is text.lowercase(fz_is_boundary__fib_prev) and fz_is_boundary__fib_cur is text.uppercase(fz_is_boundary__fib_cur) and text.lowercase(fz_is_boundary__fib_cur) is not fz_is_boundary__fib_cur then
            give back yes
        end
    end
    if fz_is_alpha_char(fz_is_boundary__fib_prev) is no and fz_is_digit_char(fz_is_boundary__fib_prev) is no then
        if fz_is_alpha_char(fz_is_boundary__fib_cur) or fz_is_digit_char(fz_is_boundary__fib_cur) then
            give back yes
        end
    end
    give back no
end
to fz_get_field(fz_get_field__fgf_record, fz_get_field__fgf_name, fz_get_field__fgf_fallback)
    if is_record(fz_get_field__fgf_record) is no then
        give back fz_get_field__fgf_fallback
    end
    for each fz_get_field__fgf_key in keys(fz_get_field__fgf_record)
        if fz_get_field__fgf_key is fz_get_field__fgf_name then
            give back collections.field(fz_get_field__fgf_record, fz_get_field__fgf_name)
        end
    end
    give back fz_get_field__fgf_fallback
end
// ---- Fuzzy matching ------------------------------------------------------
// Scores a subsequence match with boundary, first-character, consecutive and
// gap bonuses.  Returns the best positions so callers can highlight them.
to fz_fuzzy_match(fz_fuzzy_match__ffm_query, fz_fuzzy_match__ffm_candidate)
    set fz_fuzzy_match__ffm_qtext to to_text(fz_fuzzy_match__ffm_query)
    set fz_fuzzy_match__ffm_ctext to to_text(fz_fuzzy_match__ffm_candidate)
    if fz_fuzzy_match__ffm_qtext is "" then
        give back {matched: yes, score: 0, positions: [], span: 0}
    end
    if fz_fuzzy_match__ffm_ctext is "" then
        give back {matched: no, score: 0, positions: [], span: 0}
    end
    set fz_fuzzy_match__ffm_sensitive to fz_has_upper(fz_fuzzy_match__ffm_qtext)
    set fz_fuzzy_match__ffm_q to fz_fuzzy_match__ffm_qtext
    set fz_fuzzy_match__ffm_c to fz_fuzzy_match__ffm_ctext
    if fz_fuzzy_match__ffm_sensitive is no then
        set fz_fuzzy_match__ffm_q to text.lowercase(fz_fuzzy_match__ffm_q)
        set fz_fuzzy_match__ffm_c to text.lowercase(fz_fuzzy_match__ffm_c)
    end
    set fz_fuzzy_match__ffm_m to length(fz_fuzzy_match__ffm_q)
    set fz_fuzzy_match__ffm_n to length(fz_fuzzy_match__ffm_c)
    if fz_fuzzy_match__ffm_m > fz_fuzzy_match__ffm_n then
        give back {matched: no, score: 0, positions: [], span: 0}
    end
    set fz_fuzzy_match__ffm_prev to []
    set fz_fuzzy_match__ffm_p to 0
    while fz_fuzzy_match__ffm_p < fz_fuzzy_match__ffm_n
        set fz_fuzzy_match__ffm_prev to push(fz_fuzzy_match__ffm_prev, nothing)
        set fz_fuzzy_match__ffm_p to fz_fuzzy_match__ffm_p + 1
    end
    set fz_fuzzy_match__ffm_froms to []
    set fz_fuzzy_match__ffm_qi to 0
    while fz_fuzzy_match__ffm_qi < fz_fuzzy_match__ffm_m
        set fz_fuzzy_match__ffm_cur to []
        set fz_fuzzy_match__ffm_from to []
        set fz_fuzzy_match__ffm_run_val to nothing
        set fz_fuzzy_match__ffm_run_k to nothing
        set fz_fuzzy_match__ffm_p to 0
        while fz_fuzzy_match__ffm_p < fz_fuzzy_match__ffm_n
            if fz_fuzzy_match__ffm_qi > 0 and fz_fuzzy_match__ffm_p >= 2 then
                set fz_fuzzy_match__ffm_k to fz_fuzzy_match__ffm_p - 1
                set fz_fuzzy_match__ffm_prev_end to fz_fuzzy_match__ffm_prev[fz_fuzzy_match__ffm_k - 1]
                if fz_fuzzy_match__ffm_prev_end is not nothing then
                    set fz_fuzzy_match__ffm_candidate_val to fz_fuzzy_match__ffm_prev_end + FZ_GAP_PENALTY * fz_fuzzy_match__ffm_k
                    if fz_fuzzy_match__ffm_run_val is nothing then
                        set fz_fuzzy_match__ffm_run_val to fz_fuzzy_match__ffm_candidate_val
                        set fz_fuzzy_match__ffm_run_k to fz_fuzzy_match__ffm_k
                    else if fz_fuzzy_match__ffm_candidate_val > fz_fuzzy_match__ffm_run_val then
                        set fz_fuzzy_match__ffm_run_val to fz_fuzzy_match__ffm_candidate_val
                        set fz_fuzzy_match__ffm_run_k to fz_fuzzy_match__ffm_k
                    end
                end
            end
            set fz_fuzzy_match__ffm_char to fz_char_at(fz_fuzzy_match__ffm_c, fz_fuzzy_match__ffm_p)
            set fz_fuzzy_match__ffm_qchar to fz_char_at(fz_fuzzy_match__ffm_q, fz_fuzzy_match__ffm_qi)
            set fz_fuzzy_match__ffm_best to nothing
            set fz_fuzzy_match__ffm_best_k to nothing
            if fz_fuzzy_match__ffm_char is fz_fuzzy_match__ffm_qchar then
                set fz_fuzzy_match__ffm_bonus to 0
                if fz_is_boundary(fz_fuzzy_match__ffm_ctext, fz_fuzzy_match__ffm_p) then
                    set fz_fuzzy_match__ffm_bonus to FZ_BOUNDARY_SCORE
                end
                if fz_fuzzy_match__ffm_p is 0 then
                    set fz_fuzzy_match__ffm_bonus to fz_fuzzy_match__ffm_bonus + FZ_FIRST_SCORE
                end
                set fz_fuzzy_match__ffm_char_score to FZ_MATCH_SCORE + fz_fuzzy_match__ffm_bonus
                if fz_fuzzy_match__ffm_qi is 0 then
                    set fz_fuzzy_match__ffm_best to fz_fuzzy_match__ffm_char_score
                    set fz_fuzzy_match__ffm_best_k to 0
                else
                    if fz_fuzzy_match__ffm_p >= 1 then
                        set fz_fuzzy_match__ffm_consec_prev to fz_fuzzy_match__ffm_prev[fz_fuzzy_match__ffm_p - 1]
                        if fz_fuzzy_match__ffm_consec_prev is not nothing then
                            set fz_fuzzy_match__ffm_best to fz_fuzzy_match__ffm_consec_prev + FZ_CONSECUTIVE_SCORE + fz_fuzzy_match__ffm_char_score
                            set fz_fuzzy_match__ffm_best_k to fz_fuzzy_match__ffm_p
                        end
                    end
                    if fz_fuzzy_match__ffm_run_val is not nothing then
                        set fz_fuzzy_match__ffm_gap_val to fz_fuzzy_match__ffm_run_val - FZ_GAP_PENALTY * fz_fuzzy_match__ffm_p + fz_fuzzy_match__ffm_char_score
                        if fz_fuzzy_match__ffm_best is nothing then
                            set fz_fuzzy_match__ffm_best to fz_fuzzy_match__ffm_gap_val
                            set fz_fuzzy_match__ffm_best_k to fz_fuzzy_match__ffm_run_k
                        else if fz_fuzzy_match__ffm_gap_val > fz_fuzzy_match__ffm_best then
                            set fz_fuzzy_match__ffm_best to fz_fuzzy_match__ffm_gap_val
                            set fz_fuzzy_match__ffm_best_k to fz_fuzzy_match__ffm_run_k
                        end
                    end
                end
            end
            set fz_fuzzy_match__ffm_cur to push(fz_fuzzy_match__ffm_cur, fz_fuzzy_match__ffm_best)
            set fz_fuzzy_match__ffm_from to push(fz_fuzzy_match__ffm_from, fz_fuzzy_match__ffm_best_k)
            set fz_fuzzy_match__ffm_p to fz_fuzzy_match__ffm_p + 1
        end
        set fz_fuzzy_match__ffm_froms to push(fz_fuzzy_match__ffm_froms, fz_fuzzy_match__ffm_from)
        set fz_fuzzy_match__ffm_prev to fz_fuzzy_match__ffm_cur
        set fz_fuzzy_match__ffm_qi to fz_fuzzy_match__ffm_qi + 1
    end
    set fz_fuzzy_match__ffm_best_p to nothing
    set fz_fuzzy_match__ffm_best_score to nothing
    set fz_fuzzy_match__ffm_p to 0
    while fz_fuzzy_match__ffm_p < fz_fuzzy_match__ffm_n
        if fz_fuzzy_match__ffm_prev[fz_fuzzy_match__ffm_p] is not nothing then
            if fz_fuzzy_match__ffm_best_score is nothing then
                set fz_fuzzy_match__ffm_best_score to fz_fuzzy_match__ffm_prev[fz_fuzzy_match__ffm_p]
                set fz_fuzzy_match__ffm_best_p to fz_fuzzy_match__ffm_p
            else if fz_fuzzy_match__ffm_prev[fz_fuzzy_match__ffm_p] > fz_fuzzy_match__ffm_best_score then
                set fz_fuzzy_match__ffm_best_score to fz_fuzzy_match__ffm_prev[fz_fuzzy_match__ffm_p]
                set fz_fuzzy_match__ffm_best_p to fz_fuzzy_match__ffm_p
            end
        end
        set fz_fuzzy_match__ffm_p to fz_fuzzy_match__ffm_p + 1
    end
    if fz_fuzzy_match__ffm_best_p is nothing then
        give back {matched: no, score: 0, positions: [], span: 0}
    end
    set fz_fuzzy_match__ffm_positions to []
    set fz_fuzzy_match__ffm_cur_p to fz_fuzzy_match__ffm_best_p
    set fz_fuzzy_match__ffm_i to fz_fuzzy_match__ffm_m - 1
    while fz_fuzzy_match__ffm_i >= 0
        set fz_fuzzy_match__ffm_positions to fz_prepend(fz_fuzzy_match__ffm_positions, fz_fuzzy_match__ffm_cur_p)
        if fz_fuzzy_match__ffm_i > 0 then
            set fz_fuzzy_match__ffm_k to fz_fuzzy_match__ffm_froms[fz_fuzzy_match__ffm_i][fz_fuzzy_match__ffm_cur_p]
            if fz_fuzzy_match__ffm_k is nothing then
                give back {matched: no, score: 0, positions: [], span: 0}
            end
            set fz_fuzzy_match__ffm_cur_p to fz_fuzzy_match__ffm_k - 1
        end
        set fz_fuzzy_match__ffm_i to fz_fuzzy_match__ffm_i - 1
    end
    set fz_fuzzy_match__ffm_span to fz_fuzzy_match__ffm_positions[length(fz_fuzzy_match__ffm_positions) - 1] - fz_fuzzy_match__ffm_positions[0] + 1
    give back {matched: yes, score: fz_fuzzy_match__ffm_best_score, positions: fz_fuzzy_match__ffm_positions, span: fz_fuzzy_match__ffm_span}
end
// ---- Query parsing and term matching ------------------------------------
to fz_parse_query(fz_parse_query__fpq_raw)
    set fz_parse_query__fpq_text to to_text(fz_parse_query__fpq_raw)
    set fz_parse_query__fpq_terms to []
    set fz_parse_query__fpq_i to 0
    set fz_parse_query__fpq_n to length(fz_parse_query__fpq_text)
    while fz_parse_query__fpq_i < fz_parse_query__fpq_n
        while fz_parse_query__fpq_i < fz_parse_query__fpq_n and fz_is_space_char(fz_char_at(fz_parse_query__fpq_text, fz_parse_query__fpq_i))
            set fz_parse_query__fpq_i to fz_parse_query__fpq_i + 1
        end
        if fz_parse_query__fpq_i < fz_parse_query__fpq_n then
            set fz_parse_query__fpq_negate to no
            set fz_parse_query__fpq_ch to fz_char_at(fz_parse_query__fpq_text, fz_parse_query__fpq_i)
            if fz_parse_query__fpq_ch is "!" or fz_parse_query__fpq_ch is "-" then
                set fz_parse_query__fpq_negate to yes
                set fz_parse_query__fpq_i to fz_parse_query__fpq_i + 1
                set fz_parse_query__fpq_ch to fz_char_at(fz_parse_query__fpq_text, fz_parse_query__fpq_i)
            end
            set fz_parse_query__fpq_mode to "fuzzy"
            set fz_parse_query__fpq_quote to ""
            if fz_parse_query__fpq_ch is "\"" then
                set fz_parse_query__fpq_quote to "\""
                set fz_parse_query__fpq_i to fz_parse_query__fpq_i + 1
            else if fz_parse_query__fpq_ch is "'" then
                set fz_parse_query__fpq_quote to "'"
                set fz_parse_query__fpq_mode to "exact"
                set fz_parse_query__fpq_i to fz_parse_query__fpq_i + 1
            end
            set fz_parse_query__fpq_buffer to ""
            if fz_parse_query__fpq_quote is not "" then
                while fz_parse_query__fpq_i < fz_parse_query__fpq_n and fz_char_at(fz_parse_query__fpq_text, fz_parse_query__fpq_i) is not fz_parse_query__fpq_quote
                    set fz_parse_query__fpq_char to fz_char_at(fz_parse_query__fpq_text, fz_parse_query__fpq_i)
                    if fz_parse_query__fpq_char is "\\" and fz_parse_query__fpq_i + 1 < fz_parse_query__fpq_n then
                        set fz_parse_query__fpq_buffer to fz_parse_query__fpq_buffer + fz_char_at(fz_parse_query__fpq_text, fz_parse_query__fpq_i + 1)
                        set fz_parse_query__fpq_i to fz_parse_query__fpq_i + 2
                    else
                        set fz_parse_query__fpq_buffer to fz_parse_query__fpq_buffer + fz_parse_query__fpq_char
                        set fz_parse_query__fpq_i to fz_parse_query__fpq_i + 1
                    end
                end
                if fz_parse_query__fpq_i < fz_parse_query__fpq_n then
                    set fz_parse_query__fpq_i to fz_parse_query__fpq_i + 1
                end
            else
                while fz_parse_query__fpq_i < fz_parse_query__fpq_n and fz_is_space_char(fz_char_at(fz_parse_query__fpq_text, fz_parse_query__fpq_i)) is no
                    set fz_parse_query__fpq_char to fz_char_at(fz_parse_query__fpq_text, fz_parse_query__fpq_i)
                    if fz_parse_query__fpq_char is "\\" and fz_parse_query__fpq_i + 1 < fz_parse_query__fpq_n then
                        set fz_parse_query__fpq_buffer to fz_parse_query__fpq_buffer + fz_char_at(fz_parse_query__fpq_text, fz_parse_query__fpq_i + 1)
                        set fz_parse_query__fpq_i to fz_parse_query__fpq_i + 2
                    else
                        set fz_parse_query__fpq_buffer to fz_parse_query__fpq_buffer + fz_parse_query__fpq_char
                        set fz_parse_query__fpq_i to fz_parse_query__fpq_i + 1
                    end
                end
            end
            if fz_parse_query__fpq_mode is "fuzzy" then
                if length(fz_parse_query__fpq_buffer) >= 2 and text.starts_with(fz_parse_query__fpq_buffer, "^") and text.ends_with(fz_parse_query__fpq_buffer, "$") then
                    set fz_parse_query__fpq_mode to "equal"
                    set fz_parse_query__fpq_buffer to text.slice(fz_parse_query__fpq_buffer, 1, length(fz_parse_query__fpq_buffer) - 2)
                else if text.starts_with(fz_parse_query__fpq_buffer, "^") then
                    set fz_parse_query__fpq_mode to "prefix"
                    set fz_parse_query__fpq_buffer to text.slice(fz_parse_query__fpq_buffer, 1, length(fz_parse_query__fpq_buffer) - 1)
                else if text.ends_with(fz_parse_query__fpq_buffer, "$") then
                    set fz_parse_query__fpq_mode to "suffix"
                    set fz_parse_query__fpq_buffer to text.slice(fz_parse_query__fpq_buffer, 0, length(fz_parse_query__fpq_buffer) - 1)
                end
            end
            if fz_parse_query__fpq_buffer is not "" or fz_parse_query__fpq_mode is "equal" then
                set fz_parse_query__fpq_terms to push(fz_parse_query__fpq_terms, {text: fz_parse_query__fpq_buffer, negate: fz_parse_query__fpq_negate, mode: fz_parse_query__fpq_mode})
            end
        end
    end
    give back {raw: fz_parse_query__fpq_text, terms: fz_parse_query__fpq_terms}
end
to fz_has_positive_query(fz_has_positive_query__hpq_query)
    set fz_has_positive_query__hpq_parsed to fz_parse_query(fz_has_positive_query__hpq_query)
    for each fz_has_positive_query__hpq_term in fz_has_positive_query__hpq_parsed.terms
        if fz_has_positive_query__hpq_term.negate is no then
            give back yes
        end
    end
    give back no
end
to fz_range_positions(fz_range_positions__frp_start, fz_range_positions__frp_count)
    set fz_range_positions__frp_out to []
    set fz_range_positions__frp_i to 0
    while fz_range_positions__frp_i < fz_range_positions__frp_count
        set fz_range_positions__frp_out to push(fz_range_positions__frp_out, fz_range_positions__frp_start + fz_range_positions__frp_i)
        set fz_range_positions__frp_i to fz_range_positions__frp_i + 1
    end
    give back fz_range_positions__frp_out
end
to fz_term_match(fz_term_match__ftm_term, fz_term_match__ftm_candidate)
    set fz_term_match__ftm_text to fz_term_match__ftm_term.text
    set fz_term_match__ftm_candidate to to_text(fz_term_match__ftm_candidate)
    set fz_term_match__ftm_sensitive to fz_has_upper(fz_term_match__ftm_text)
    set fz_term_match__ftm_needle to fz_term_match__ftm_text
    set fz_term_match__ftm_haystack to fz_term_match__ftm_candidate
    if fz_term_match__ftm_sensitive is no then
        set fz_term_match__ftm_needle to text.lowercase(fz_term_match__ftm_needle)
        set fz_term_match__ftm_haystack to text.lowercase(fz_term_match__ftm_haystack)
    end
    if fz_term_match__ftm_term.mode is "exact" then
        set fz_term_match__ftm_index to text.index_of(fz_term_match__ftm_haystack, fz_term_match__ftm_needle)
        if fz_term_match__ftm_index is nothing then
            give back {matched: no, score: 0, positions: [], mode: "exact"}
        end
        give back {matched: yes, score: 120 + length(fz_term_match__ftm_text), positions: fz_range_positions(fz_term_match__ftm_index, length(fz_term_match__ftm_text)), mode: "exact"}
    end
    if fz_term_match__ftm_term.mode is "prefix" then
        if text.starts_with(fz_term_match__ftm_haystack, fz_term_match__ftm_needle) then
            give back {matched: yes, score: 160 + length(fz_term_match__ftm_text), positions: fz_range_positions(0, length(fz_term_match__ftm_text)), mode: "prefix"}
        end
        give back {matched: no, score: 0, positions: [], mode: "prefix"}
    end
    if fz_term_match__ftm_term.mode is "suffix" then
        if text.ends_with(fz_term_match__ftm_haystack, fz_term_match__ftm_needle) then
            set fz_term_match__ftm_start to length(fz_term_match__ftm_candidate) - length(fz_term_match__ftm_text)
            give back {matched: yes, score: 160 + length(fz_term_match__ftm_text), positions: fz_range_positions(fz_term_match__ftm_start, length(fz_term_match__ftm_text)), mode: "suffix"}
        end
        give back {matched: no, score: 0, positions: [], mode: "suffix"}
    end
    if fz_term_match__ftm_term.mode is "equal" then
        if fz_term_match__ftm_haystack is fz_term_match__ftm_needle then
            give back {matched: yes, score: 220 + length(fz_term_match__ftm_text), positions: fz_range_positions(0, length(fz_term_match__ftm_text)), mode: "equal"}
        end
        give back {matched: no, score: 0, positions: [], mode: "equal"}
    end
    set fz_term_match__ftm_result to fz_fuzzy_match(fz_term_match__ftm_text, fz_term_match__ftm_candidate)
    set fz_term_match__ftm_result.mode to "fuzzy"
    give back fz_term_match__ftm_result
end
to fz_merge_positions(fz_merge_positions__fmp_left, fz_merge_positions__fmp_right)
    set fz_merge_positions__fmp_out to []
    for each fz_merge_positions__fmp_value in fz_merge_positions__fmp_left
        if fz_list_has(fz_merge_positions__fmp_out, fz_merge_positions__fmp_value) is no then
            set fz_merge_positions__fmp_out to push(fz_merge_positions__fmp_out, fz_merge_positions__fmp_value)
        end
    end
    for each fz_merge_positions__fmp_value in fz_merge_positions__fmp_right
        if fz_list_has(fz_merge_positions__fmp_out, fz_merge_positions__fmp_value) is no then
            set fz_merge_positions__fmp_out to push(fz_merge_positions__fmp_out, fz_merge_positions__fmp_value)
        end
    end
    give back fz_merge_positions__fmp_out
end
to fz_result_before(fz_result_before__frb_left, fz_result_before__frb_right)
    if fz_result_before__frb_left.score > fz_result_before__frb_right.score then
        give back yes
    end
    if fz_result_before__frb_left.score < fz_result_before__frb_right.score then
        give back no
    end
    if fz_result_before__frb_left.length < fz_result_before__frb_right.length then
        give back yes
    end
    if fz_result_before__frb_left.length > fz_result_before__frb_right.length then
        give back no
    end
    if fz_result_before__frb_left.index < fz_result_before__frb_right.index then
        give back yes
    end
    give back no
end
to fz_sort_results(fz_sort_results__fsr_results)
    set fz_sort_results__fsr_out to []
    for each fz_sort_results__fsr_result in fz_sort_results__fsr_results
        set fz_sort_results__fsr_next to []
        set fz_sort_results__fsr_placed to no
        for each fz_sort_results__fsr_existing in fz_sort_results__fsr_out
            if fz_sort_results__fsr_placed is no then
                if fz_result_before(fz_sort_results__fsr_result, fz_sort_results__fsr_existing) then
                    set fz_sort_results__fsr_next to push(fz_sort_results__fsr_next, fz_sort_results__fsr_result)
                    set fz_sort_results__fsr_next to push(fz_sort_results__fsr_next, fz_sort_results__fsr_existing)
                    set fz_sort_results__fsr_placed to yes
                else
                    set fz_sort_results__fsr_next to push(fz_sort_results__fsr_next, fz_sort_results__fsr_existing)
                end
            else
                set fz_sort_results__fsr_next to push(fz_sort_results__fsr_next, fz_sort_results__fsr_existing)
            end
        end
        if fz_sort_results__fsr_placed is no then
            set fz_sort_results__fsr_next to push(fz_sort_results__fsr_next, fz_sort_results__fsr_result)
        end
        set fz_sort_results__fsr_out to fz_sort_results__fsr_next
    end
    give back fz_sort_results__fsr_out
end
to fz_sort_by_index(fz_sort_by_index__fsi_results)
    set fz_sort_by_index__fsi_out to []
    for each fz_sort_by_index__fsi_result in fz_sort_by_index__fsi_results
        set fz_sort_by_index__fsi_next to []
        set fz_sort_by_index__fsi_placed to no
        for each fz_sort_by_index__fsi_existing in fz_sort_by_index__fsi_out
            if fz_sort_by_index__fsi_placed is no then
                if fz_sort_by_index__fsi_result.index < fz_sort_by_index__fsi_existing.index then
                    set fz_sort_by_index__fsi_next to push(fz_sort_by_index__fsi_next, fz_sort_by_index__fsi_result)
                    set fz_sort_by_index__fsi_next to push(fz_sort_by_index__fsi_next, fz_sort_by_index__fsi_existing)
                    set fz_sort_by_index__fsi_placed to yes
                else
                    set fz_sort_by_index__fsi_next to push(fz_sort_by_index__fsi_next, fz_sort_by_index__fsi_existing)
                end
            else
                set fz_sort_by_index__fsi_next to push(fz_sort_by_index__fsi_next, fz_sort_by_index__fsi_existing)
            end
        end
        if fz_sort_by_index__fsi_placed is no then
            set fz_sort_by_index__fsi_next to push(fz_sort_by_index__fsi_next, fz_sort_by_index__fsi_result)
        end
        set fz_sort_by_index__fsi_out to fz_sort_by_index__fsi_next
    end
    give back fz_sort_by_index__fsi_out
end
to fz_reverse_results(fz_reverse_results__frr_results)
    set fz_reverse_results__frr_out to []
    for each fz_reverse_results__frr_result in fz_reverse_results__frr_results
        set fz_reverse_results__frr_out to fz_prepend(fz_reverse_results__frr_out, fz_reverse_results__frr_result)
    end
    give back fz_reverse_results__frr_out
end
to fz_resort(fz_resort__frs_results, fz_resort__frs_mode)
    if fz_resort__frs_mode is "index" then
        give back fz_sort_by_index(fz_resort__frs_results)
    end
    if fz_resort__frs_mode is "reverse" then
        give back fz_reverse_results(fz_resort__frs_results)
    end
    give back fz_sort_results(fz_resort__frs_results)
end
to fz_filter(fz_filter__ffi_candidates, fz_filter__ffi_query)
    set fz_filter__ffi_parsed to fz_parse_query(fz_filter__ffi_query)
    set fz_filter__ffi_results to []
    set fz_filter__ffi_index to 0
    set fz_filter__ffi_has_positive to no
    for each fz_filter__ffi_candidate in fz_filter__ffi_candidates
        set fz_filter__ffi_ok to yes
        set fz_filter__ffi_score to 0
        set fz_filter__ffi_positions to []
        for each fz_filter__ffi_term in fz_filter__ffi_parsed.terms
            set fz_filter__ffi_match to fz_term_match(fz_filter__ffi_term, fz_filter__ffi_candidate)
            if fz_filter__ffi_term.negate is yes then
                if fz_filter__ffi_match.matched is yes then
                    set fz_filter__ffi_ok to no
                end
            else
                set fz_filter__ffi_has_positive to yes
                if fz_filter__ffi_match.matched is no then
                    set fz_filter__ffi_ok to no
                else
                    set fz_filter__ffi_score to fz_filter__ffi_score + fz_filter__ffi_match.score
                    set fz_filter__ffi_positions to fz_merge_positions(fz_filter__ffi_positions, fz_filter__ffi_match.positions)
                end
            end
        end
        if fz_filter__ffi_ok is yes then
            set fz_filter__ffi_results to push(fz_filter__ffi_results, {item: fz_filter__ffi_candidate, score: fz_filter__ffi_score, positions: fz_filter__ffi_positions, index: fz_filter__ffi_index, length: length(to_text(fz_filter__ffi_candidate))})
        end
        set fz_filter__ffi_index to fz_filter__ffi_index + 1
    end
    if fz_filter__ffi_has_positive is no then
        give back fz_sort_by_index(fz_filter__ffi_results)
    end
    give back fz_sort_results(fz_filter__ffi_results)
end
// ---- Highlighting --------------------------------------------------------
to fz_highlight(fz_highlight__fhl_text, fz_highlight__fhl_positions, fz_highlight__fhl_enabled)
    if fz_highlight__fhl_enabled is no then
        give back fz_highlight__fhl_text
    end
    if length(fz_highlight__fhl_positions) is 0 then
        give back fz_highlight__fhl_text
    end
    set fz_highlight__fhl_out to ""
    set fz_highlight__fhl_i to 0
    set fz_highlight__fhl_open to no
    while fz_highlight__fhl_i < length(fz_highlight__fhl_text)
        set fz_highlight__fhl_marked to fz_list_has(fz_highlight__fhl_positions, fz_highlight__fhl_i)
        if fz_highlight__fhl_marked is yes and fz_highlight__fhl_open is no then
            set fz_highlight__fhl_out to fz_highlight__fhl_out + FZ_ESC + "[1;33m"
            set fz_highlight__fhl_open to yes
        else if fz_highlight__fhl_marked is no and fz_highlight__fhl_open is yes then
            set fz_highlight__fhl_out to fz_highlight__fhl_out + FZ_ESC + "[0m"
            set fz_highlight__fhl_open to no
        end
        set fz_highlight__fhl_out to fz_highlight__fhl_out + fz_char_at(fz_highlight__fhl_text, fz_highlight__fhl_i)
        set fz_highlight__fhl_i to fz_highlight__fhl_i + 1
    end
    if fz_highlight__fhl_open is yes then
        set fz_highlight__fhl_out to fz_highlight__fhl_out + FZ_ESC + "[0m"
    end
    give back fz_highlight__fhl_out
end
// ---- Text fitting --------------------------------------------------------
to fz_ansi_end(fz_ansi_end__fae_text, fz_ansi_end__fae_start)
    if fz_char_at(fz_ansi_end__fae_text, fz_ansi_end__fae_start) is not FZ_ESC then
        give back fz_ansi_end__fae_start
    end
    if fz_char_at(fz_ansi_end__fae_text, fz_ansi_end__fae_start + 1) is not "[" then
        give back fz_ansi_end__fae_start
    end
    set fz_ansi_end__fae_i to fz_ansi_end__fae_start + 2
    while fz_ansi_end__fae_i < length(fz_ansi_end__fae_text)
        if fz_char_at(fz_ansi_end__fae_text, fz_ansi_end__fae_i) is "m" then
            give back fz_ansi_end__fae_i + 1
        end
        set fz_ansi_end__fae_i to fz_ansi_end__fae_i + 1
    end
    give back length(fz_ansi_end__fae_text)
end
to fz_visible_length(fz_visible_length__fvl_text)
    set fz_visible_length__fvl_i to 0
    set fz_visible_length__fvl_count to 0
    while fz_visible_length__fvl_i < length(fz_visible_length__fvl_text)
        if fz_char_at(fz_visible_length__fvl_text, fz_visible_length__fvl_i) is FZ_ESC then
            set fz_visible_length__fvl_end to fz_ansi_end(fz_visible_length__fvl_text, fz_visible_length__fvl_i)
            if fz_visible_length__fvl_end > fz_visible_length__fvl_i then
                set fz_visible_length__fvl_i to fz_visible_length__fvl_end
            else
                set fz_visible_length__fvl_count to fz_visible_length__fvl_count + 1
                set fz_visible_length__fvl_i to fz_visible_length__fvl_i + 1
            end
        else
            set fz_visible_length__fvl_count to fz_visible_length__fvl_count + 1
            set fz_visible_length__fvl_i to fz_visible_length__fvl_i + 1
        end
    end
    give back fz_visible_length__fvl_count
end
to fz_fit(fz_fit__fft_text, fz_fit__fft_width)
    if fz_fit__fft_width <= 0 then
        give back ""
    end
    set fz_fit__fft_value to to_text(fz_fit__fft_text)
    set fz_fit__fft_visible to fz_visible_length(fz_fit__fft_value)
    if fz_fit__fft_visible <= fz_fit__fft_width then
        set fz_fit__fft_out to fz_fit__fft_value
        if fz_fit__fft_visible < fz_fit__fft_width then
            if text.contains(fz_fit__fft_out, FZ_ESC + "[") and text.ends_with(fz_fit__fft_out, FZ_ESC + "[0m") is no then
                set fz_fit__fft_out to fz_fit__fft_out + FZ_ESC + "[0m"
            end
            set fz_fit__fft_out to fz_fit__fft_out + fz_repeat(" ", fz_fit__fft_width - fz_fit__fft_visible)
        end
        give back fz_fit__fft_out
    end
    set fz_fit__fft_out to ""
    set fz_fit__fft_i to 0
    set fz_fit__fft_count to 0
    while fz_fit__fft_i < length(fz_fit__fft_value) and fz_fit__fft_count < fz_fit__fft_width
        if fz_char_at(fz_fit__fft_value, fz_fit__fft_i) is FZ_ESC then
            set fz_fit__fft_end to fz_ansi_end(fz_fit__fft_value, fz_fit__fft_i)
            if fz_fit__fft_end > fz_fit__fft_i then
                set fz_fit__fft_out to fz_fit__fft_out + text.slice(fz_fit__fft_value, fz_fit__fft_i, fz_fit__fft_end - fz_fit__fft_i)
                set fz_fit__fft_i to fz_fit__fft_end
            else
                set fz_fit__fft_out to fz_fit__fft_out + fz_char_at(fz_fit__fft_value, fz_fit__fft_i)
                set fz_fit__fft_count to fz_fit__fft_count + 1
                set fz_fit__fft_i to fz_fit__fft_i + 1
            end
        else
            set fz_fit__fft_out to fz_fit__fft_out + fz_char_at(fz_fit__fft_value, fz_fit__fft_i)
            set fz_fit__fft_count to fz_fit__fft_count + 1
            set fz_fit__fft_i to fz_fit__fft_i + 1
        end
    end
    if text.contains(fz_fit__fft_out, FZ_ESC + "[") and text.ends_with(fz_fit__fft_out, FZ_ESC + "[0m") is no then
        set fz_fit__fft_out to fz_fit__fft_out + FZ_ESC + "[0m"
    end
    give back fz_fit__fft_out
end
to fz_fit_right(fz_fit_right__ffr_text, fz_fit_right__ffr_width)
    if fz_fit_right__ffr_width <= 0 then
        give back ""
    end
    set fz_fit_right__ffr_value to to_text(fz_fit_right__ffr_text)
    if length(fz_fit_right__ffr_value) > fz_fit_right__ffr_width then
        set fz_fit_right__ffr_value to text.slice(fz_fit_right__ffr_value, 0, fz_fit_right__ffr_width)
    end
    give back text.align(fz_fit_right__ffr_value, fz_fit_right__ffr_width, "right")
end
// ---- Files and preview ---------------------------------------------------
to fz_split_text_lines(fz_split_text_lines__stl_text)
    set fz_split_text_lines__stl_value to fz_split_text_lines__stl_text
    if fz_split_text_lines__stl_value is "" then
        give back []
    end
    if text.ends_with(fz_split_text_lines__stl_value, "\n") then
        set fz_split_text_lines__stl_value to text.slice(fz_split_text_lines__stl_value, 0, length(fz_split_text_lines__stl_value) - 1)
    end
    if text.ends_with(fz_split_text_lines__stl_value, "\r") then
        set fz_split_text_lines__stl_value to text.slice(fz_split_text_lines__stl_value, 0, length(fz_split_text_lines__stl_value) - 1)
    end
    if fz_split_text_lines__stl_value is "" then
        give back [""]
    end
    set fz_split_text_lines__stl_raw to text.split(fz_split_text_lines__stl_value, "\n")
    set fz_split_text_lines__stl_out to []
    for each fz_split_text_lines__stl_line in fz_split_text_lines__stl_raw
        set fz_split_text_lines__stl_clean to fz_split_text_lines__stl_line
        if text.ends_with(fz_split_text_lines__stl_clean, "\r") then
            set fz_split_text_lines__stl_clean to text.slice(fz_split_text_lines__stl_clean, 0, length(fz_split_text_lines__stl_clean) - 1)
        end
        set fz_split_text_lines__stl_out to push(fz_split_text_lines__stl_out, fz_split_text_lines__stl_clean)
    end
    give back fz_split_text_lines__stl_out
end
to fz_read_lines(fz_read_lines__frl_path)
    give back fz_split_text_lines(files.read(fz_read_lines__frl_path))
end
to fz_is_directory(fz_is_directory__fid_path)
    if files.exists(fz_is_directory__fid_path) is no then
        give back no
    end
    try
        path.list(fz_is_directory__fid_path)
        give back yes
    catch fz_is_directory__fid_error
        give back no
    end
end
to fz_split_file_line(fz_split_file_line__fsf_item)
    set fz_split_file_line__fsf_text to to_text(fz_split_file_line__fsf_item)
    set fz_split_file_line__fsf_n to length(fz_split_file_line__fsf_text)
    set fz_split_file_line__fsf_i to fz_split_file_line__fsf_n
    while fz_split_file_line__fsf_i > 0 and fz_is_digit_char(fz_char_at(fz_split_file_line__fsf_text, fz_split_file_line__fsf_i - 1))
        set fz_split_file_line__fsf_i to fz_split_file_line__fsf_i - 1
    end
    if fz_split_file_line__fsf_i > 0 and fz_split_file_line__fsf_i < fz_split_file_line__fsf_n and fz_char_at(fz_split_file_line__fsf_text, fz_split_file_line__fsf_i - 1) is ":" then
        give back {has_line: yes, path: text.slice(fz_split_file_line__fsf_text, 0, fz_split_file_line__fsf_i - 1), line: to_number(text.slice(fz_split_file_line__fsf_text, fz_split_file_line__fsf_i, fz_split_file_line__fsf_n - fz_split_file_line__fsf_i))}
    end
    give back {has_line: no, path: fz_split_file_line__fsf_text, line: 0}
end
to fz_preview_options(fz_preview_options__fpo_lines, fz_preview_options__fpo_width, fz_preview_options__fpo_offset, fz_preview_options__fpo_numbers)
    give back {preview: yes, preview_lines: fz_preview_options__fpo_lines, preview_width: fz_preview_options__fpo_width, preview_offset: fz_preview_options__fpo_offset, preview_numbers: fz_preview_options__fpo_numbers}
end
to fz_format_numbered_lines(fz_format_numbered_lines__fnl_lines, fz_format_numbered_lines__fnl_start, fz_format_numbered_lines__fnl_count, fz_format_numbered_lines__fnl_width, fz_format_numbered_lines__fnl_numbers)
    set fz_format_numbered_lines__fnl_out to []
    if length(fz_format_numbered_lines__fnl_lines) is 0 then
        give back ["(empty file)"]
    end
    set fz_format_numbered_lines__fnl_end to fz_min(length(fz_format_numbered_lines__fnl_lines), fz_format_numbered_lines__fnl_start + fz_format_numbered_lines__fnl_count)
    if fz_format_numbered_lines__fnl_start >= length(fz_format_numbered_lines__fnl_lines) then
        give back ["(end of file)"]
    end
    set fz_format_numbered_lines__fnl_last to fz_format_numbered_lines__fnl_start + 1
    while fz_format_numbered_lines__fnl_last <= fz_format_numbered_lines__fnl_end
        set fz_format_numbered_lines__fnl_last to fz_format_numbered_lines__fnl_last + 1
    end
    set fz_format_numbered_lines__fnl_number_width to length(to_text(fz_format_numbered_lines__fnl_end))
    set fz_format_numbered_lines__fnl_i to fz_format_numbered_lines__fnl_start
    while fz_format_numbered_lines__fnl_i < fz_format_numbered_lines__fnl_end
        set fz_format_numbered_lines__fnl_prefix to ""
        if fz_format_numbered_lines__fnl_numbers is yes then
            set fz_format_numbered_lines__fnl_prefix to text.pad(to_text(fz_format_numbered_lines__fnl_i + 1), fz_format_numbered_lines__fnl_number_width, " ") + "  "
        end
        set fz_format_numbered_lines__fnl_line_width to fz_format_numbered_lines__fnl_width - length(fz_format_numbered_lines__fnl_prefix)
        set fz_format_numbered_lines__fnl_out to push(fz_format_numbered_lines__fnl_out, fz_format_numbered_lines__fnl_prefix + fz_fit(fz_format_numbered_lines__fnl_lines[fz_format_numbered_lines__fnl_i], fz_format_numbered_lines__fnl_line_width))
        set fz_format_numbered_lines__fnl_i to fz_format_numbered_lines__fnl_i + 1
    end
    give back fz_format_numbered_lines__fnl_out
end
to fz_build_preview(fz_build_preview__fbp_item, fz_build_preview__fbp_options)
    set fz_build_preview__fbp_lines_limit to fz_get_field(fz_build_preview__fbp_options, "preview_lines", FZ_DEFAULT_PREVIEW_LINES)
    set fz_build_preview__fbp_width to fz_get_field(fz_build_preview__fbp_options, "preview_width", 50)
    set fz_build_preview__fbp_offset to fz_get_field(fz_build_preview__fbp_options, "preview_offset", 0)
    set fz_build_preview__fbp_numbers to fz_get_field(fz_build_preview__fbp_options, "preview_numbers", yes)
    if fz_build_preview__fbp_lines_limit < 1 then
        set fz_build_preview__fbp_lines_limit to 1
    end
    if fz_build_preview__fbp_width < 10 then
        set fz_build_preview__fbp_width to 10
    end
    if fz_build_preview__fbp_offset < 0 then
        set fz_build_preview__fbp_offset to 0
    end
    if fz_build_preview__fbp_item is nothing then
        give back ["(no selection)"]
    end
    set fz_build_preview__fbp_text to to_text(fz_build_preview__fbp_item)
    if fz_build_preview__fbp_text is "" then
        give back ["(no selection)"]
    end
    set fz_build_preview__fbp_split to fz_split_file_line(fz_build_preview__fbp_text)
    set fz_build_preview__fbp_path to fz_build_preview__fbp_split.path
    set fz_build_preview__fbp_start_line to 0
    if fz_build_preview__fbp_split.has_line is yes then
        set fz_build_preview__fbp_start_line to fz_build_preview__fbp_split.line - 1 + fz_build_preview__fbp_offset
    else
        set fz_build_preview__fbp_start_line to fz_build_preview__fbp_offset
    end
    if fz_build_preview__fbp_start_line < 0 then
        set fz_build_preview__fbp_start_line to 0
    end
    if fz_is_directory(fz_build_preview__fbp_path) then
        set fz_build_preview__fbp_names to []
        try
            set fz_build_preview__fbp_names to path.list(fz_build_preview__fbp_path)
        catch fz_build_preview__fbp_error
            give back ["(cannot list directory)"]
        end
        set fz_build_preview__fbp_out to []
        set fz_build_preview__fbp_i to fz_build_preview__fbp_start_line
        while fz_build_preview__fbp_i < length(fz_build_preview__fbp_names) and length(fz_build_preview__fbp_out) < fz_build_preview__fbp_lines_limit
            set fz_build_preview__fbp_name to fz_build_preview__fbp_names[fz_build_preview__fbp_i]
            set fz_build_preview__fbp_child to path.join(fz_build_preview__fbp_path, fz_build_preview__fbp_name)
            if fz_is_directory(fz_build_preview__fbp_child) then
                set fz_build_preview__fbp_name to fz_build_preview__fbp_name + "/"
            end
            set fz_build_preview__fbp_out to push(fz_build_preview__fbp_out, fz_fit(fz_build_preview__fbp_name, fz_build_preview__fbp_width))
            set fz_build_preview__fbp_i to fz_build_preview__fbp_i + 1
        end
        if length(fz_build_preview__fbp_out) is 0 then
            if length(fz_build_preview__fbp_names) is 0 then
                give back ["(empty directory)"]
            end
            if fz_build_preview__fbp_start_line > 0 then
                give back ["(end of directory)"]
            end
            give back ["(empty directory)"]
        end
        give back fz_build_preview__fbp_out
    end
    if files.exists(fz_build_preview__fbp_path) then
        set fz_build_preview__fbp_file_lines to []
        try
            set fz_build_preview__fbp_file_lines to fz_read_lines(fz_build_preview__fbp_path)
        catch fz_build_preview__fbp_read_error
            give back ["(cannot read file)"]
        end
        give back fz_format_numbered_lines(fz_build_preview__fbp_file_lines, fz_build_preview__fbp_start_line, fz_build_preview__fbp_lines_limit, fz_build_preview__fbp_width, fz_build_preview__fbp_numbers)
    end
    set fz_build_preview__fbp_text_lines to text.split(fz_build_preview__fbp_text, "\n")
    set fz_build_preview__fbp_out to []
    set fz_build_preview__fbp_i to fz_build_preview__fbp_start_line
    while fz_build_preview__fbp_i < length(fz_build_preview__fbp_text_lines) and length(fz_build_preview__fbp_out) < fz_build_preview__fbp_lines_limit
        set fz_build_preview__fbp_out to push(fz_build_preview__fbp_out, fz_fit(fz_build_preview__fbp_text_lines[fz_build_preview__fbp_i], fz_build_preview__fbp_width))
        set fz_build_preview__fbp_i to fz_build_preview__fbp_i + 1
    end
    if length(fz_build_preview__fbp_out) is 0 then
        if fz_build_preview__fbp_start_line > 0 then
            give back ["(end of preview)"]
        end
        give back ["(no preview)"]
    end
    give back fz_build_preview__fbp_out
end
to fz_render_preview(fz_render_preview__frp_item, fz_render_preview__frp_options)
    if fz_get_field(fz_render_preview__frp_options, "preview", yes) is no then
        give back ""
    end
    set fz_render_preview__frp_width to fz_get_field(fz_render_preview__frp_options, "preview_width", 50)
    set fz_render_preview__frp_header to "(no selection)"
    if fz_render_preview__frp_item is not nothing then
        set fz_render_preview__frp_header to to_text(fz_render_preview__frp_item)
    end
    set fz_render_preview__frp_lines to []
    set fz_render_preview__frp_lines to push(fz_render_preview__frp_lines, fz_fit(fz_render_preview__frp_header, fz_render_preview__frp_width))
    set fz_render_preview__frp_rule_width to fz_min(fz_render_preview__frp_width, length(fz_render_preview__frp_header))
    if fz_render_preview__frp_rule_width < 1 then
        set fz_render_preview__frp_rule_width to 1
    end
    set fz_render_preview__frp_lines to push(fz_render_preview__frp_lines, fz_repeat("-", fz_render_preview__frp_rule_width))
    for each fz_render_preview__frp_line in fz_build_preview(fz_render_preview__frp_item, fz_render_preview__frp_options)
        set fz_render_preview__frp_lines to push(fz_render_preview__frp_lines, fz_render_preview__frp_line)
    end
    give back text.join(fz_render_preview__frp_lines, "\n")
end
// ---- Selection and state -------------------------------------------------
to fz_selected_items(fz_selected_items__fsi_state)
    set fz_selected_items__fsi_out to []
    for each fz_selected_items__fsi_entry in fz_selected_items__fsi_state.selected
        set fz_selected_items__fsi_out to push(fz_selected_items__fsi_out, fz_selected_items__fsi_entry.item)
    end
    give back fz_selected_items__fsi_out
end
to fz_selection_count(fz_selection_count__fsc_state)
    give back length(fz_selection_count__fsc_state.selected)
end
to fz_is_selected(fz_is_selected__fis_state, fz_is_selected__fis_item)
    for each fz_is_selected__fis_entry in fz_is_selected__fis_state.selected
        if fz_is_selected__fis_entry.item is fz_is_selected__fis_item then
            give back yes
        end
    end
    give back no
end
to fz_result_selected(fz_result_selected__frs_state, fz_result_selected__frs_result)
    for each fz_result_selected__frs_entry in fz_result_selected__frs_state.selected
        if fz_result_selected__frs_entry.index is fz_result_selected__frs_result.index and fz_result_selected__frs_entry.item is fz_result_selected__frs_result.item then
            give back yes
        end
    end
    give back no
end
to fz_current_result(fz_current_result__fcr_state)
    if length(fz_current_result__fcr_state.filtered) is 0 then
        give back nothing
    end
    set fz_current_result__fcr_index to fz_clamp(fz_current_result__fcr_state.cursor, 0, length(fz_current_result__fcr_state.filtered) - 1)
    give back fz_current_result__fcr_state.filtered[fz_current_result__fcr_index]
end
to fz_current_item(fz_current_item__fci_state)
    set fz_current_item__fci_result to fz_current_result(fz_current_item__fci_state)
    if fz_current_item__fci_result is nothing then
        give back ""
    end
    give back fz_current_item__fci_result.item
end
to fz_output_items(fz_output_items__foi_state)
    if length(fz_output_items__foi_state.selected) > 0 then
        give back fz_selected_items(fz_output_items__foi_state)
    end
    set fz_output_items__foi_current to fz_current_result(fz_output_items__foi_state)
    if fz_output_items__foi_current is nothing then
        give back []
    end
    give back [fz_output_items__foi_current.item]
end
to fz_ensure_visible(fz_ensure_visible__fev_state)
    if length(fz_ensure_visible__fev_state.filtered) is 0 then
        set fz_ensure_visible__fev_state.cursor to 0
        set fz_ensure_visible__fev_state.offset to 0
        give back fz_ensure_visible__fev_state
    end
    set fz_ensure_visible__fev_state.cursor to fz_clamp(fz_ensure_visible__fev_state.cursor, 0, length(fz_ensure_visible__fev_state.filtered) - 1)
    if fz_ensure_visible__fev_state.cursor < fz_ensure_visible__fev_state.offset then
        set fz_ensure_visible__fev_state.offset to fz_ensure_visible__fev_state.cursor
    end
    if fz_ensure_visible__fev_state.cursor >= fz_ensure_visible__fev_state.offset + fz_ensure_visible__fev_state.page_size then
        set fz_ensure_visible__fev_state.offset to fz_ensure_visible__fev_state.cursor - fz_ensure_visible__fev_state.page_size + 1
    end
    set fz_ensure_visible__fev_state.offset to fz_clamp(fz_ensure_visible__fev_state.offset, 0, fz_max(0, length(fz_ensure_visible__fev_state.filtered) - fz_ensure_visible__fev_state.page_size))
    give back fz_ensure_visible__fev_state
end
to fz_set_query(fz_set_query__fsq_state, fz_set_query__fsq_query)
    set fz_set_query__fsq_state.query to fz_set_query__fsq_query
    set fz_set_query__fsq_filtered to fz_filter(fz_set_query__fsq_state.candidates, fz_set_query__fsq_query)
    if fz_set_query__fsq_state.sort_mode is "score" and fz_has_positive_query(fz_set_query__fsq_query) is no then
        set fz_set_query__fsq_state.filtered to fz_set_query__fsq_filtered
    else
        set fz_set_query__fsq_state.filtered to fz_resort(fz_set_query__fsq_filtered, fz_set_query__fsq_state.sort_mode)
    end
    set fz_set_query__fsq_state.cursor to 0
    set fz_set_query__fsq_state.offset to 0
    set fz_set_query__fsq_state.preview_offset to 0
    give back fz_set_query__fsq_state
end
to fz_move_cursor(fz_move_cursor__fmc_state, fz_move_cursor__fmc_delta)
    if length(fz_move_cursor__fmc_state.filtered) is 0 then
        set fz_move_cursor__fmc_state.cursor to 0
        set fz_move_cursor__fmc_state.offset to 0
        give back fz_move_cursor__fmc_state
    end
    set fz_move_cursor__fmc_state.cursor to fz_clamp(fz_move_cursor__fmc_state.cursor + fz_move_cursor__fmc_delta, 0, length(fz_move_cursor__fmc_state.filtered) - 1)
    set fz_move_cursor__fmc_state.preview_offset to 0
    give back fz_ensure_visible(fz_move_cursor__fmc_state)
end
to fz_toggle_selection(fz_toggle_selection__fts_state)
    set fz_toggle_selection__fts_result to fz_current_result(fz_toggle_selection__fts_state)
    if fz_toggle_selection__fts_result is nothing then
        set fz_toggle_selection__fts_state.message to "No match to select"
        give back fz_toggle_selection__fts_state
    end
    if fz_result_selected(fz_toggle_selection__fts_state, fz_toggle_selection__fts_result) then
        set fz_toggle_selection__fts_at to 0
        set fz_toggle_selection__fts_found to nothing
        for each fz_toggle_selection__fts_entry in fz_toggle_selection__fts_state.selected
            if fz_toggle_selection__fts_entry.index is fz_toggle_selection__fts_result.index and fz_toggle_selection__fts_entry.item is fz_toggle_selection__fts_result.item then
                set fz_toggle_selection__fts_found to fz_toggle_selection__fts_at
            end
            set fz_toggle_selection__fts_at to fz_toggle_selection__fts_at + 1
        end
        if fz_toggle_selection__fts_found is not nothing then
            set fz_toggle_selection__fts_state.selected to fz_remove_at(fz_toggle_selection__fts_state.selected, fz_toggle_selection__fts_found)
        end
        set fz_toggle_selection__fts_state.message to "Deselected"
    else
        if fz_toggle_selection__fts_state.multi is no then
            set fz_toggle_selection__fts_state.selected to []
        end
        set fz_toggle_selection__fts_state.selected to push(fz_toggle_selection__fts_state.selected, {item: fz_toggle_selection__fts_result.item, index: fz_toggle_selection__fts_result.index})
        set fz_toggle_selection__fts_state.message to "Selected"
    end
    give back fz_toggle_selection__fts_state
end
to fz_select_all(fz_select_all__fsa_state)
    for each fz_select_all__fsa_result in fz_select_all__fsa_state.filtered
        if fz_result_selected(fz_select_all__fsa_state, fz_select_all__fsa_result) is no then
            set fz_select_all__fsa_state.selected to push(fz_select_all__fsa_state.selected, {item: fz_select_all__fsa_result.item, index: fz_select_all__fsa_result.index})
        end
    end
    set fz_select_all__fsa_state.message to "Selected " + to_text(fz_selection_count(fz_select_all__fsa_state))
    give back fz_select_all__fsa_state
end
to fz_clear_selection(fz_clear_selection__fcs_state)
    set fz_clear_selection__fcs_state.selected to []
    set fz_clear_selection__fcs_state.message to "Selection cleared"
    give back fz_clear_selection__fcs_state
end
to fz_toggle_preview(fz_toggle_preview__ftp_state)
    if fz_toggle_preview__ftp_state.preview is yes then
        set fz_toggle_preview__ftp_state.preview to no
        set fz_toggle_preview__ftp_state.message to "Preview off"
    else
        set fz_toggle_preview__ftp_state.preview to yes
        set fz_toggle_preview__ftp_state.message to "Preview on"
    end
    give back fz_toggle_preview__ftp_state
end
to fz_toggle_help(fz_toggle_help__fth_state)
    if fz_toggle_help__fth_state.show_help is yes then
        set fz_toggle_help__fth_state.show_help to no
    else
        set fz_toggle_help__fth_state.show_help to yes
    end
    give back fz_toggle_help__fth_state
end
to fz_toggle_sort(fz_toggle_sort__fts_state)
    if fz_toggle_sort__fts_state.sort_mode is "score" then
        set fz_toggle_sort__fts_state.sort_mode to "index"
    else if fz_toggle_sort__fts_state.sort_mode is "index" then
        set fz_toggle_sort__fts_state.sort_mode to "reverse"
    else
        set fz_toggle_sort__fts_state.sort_mode to "score"
    end
    set fz_toggle_sort__fts_state.filtered to fz_resort(fz_toggle_sort__fts_state.filtered, fz_toggle_sort__fts_state.sort_mode)
    if fz_toggle_sort__fts_state.sort_mode is "score" and fz_has_positive_query(fz_toggle_sort__fts_state.query) is no then
        set fz_toggle_sort__fts_state.filtered to fz_sort_by_index(fz_toggle_sort__fts_state.filtered)
    end
    set fz_toggle_sort__fts_state.cursor to 0
    set fz_toggle_sort__fts_state.offset to 0
    set fz_toggle_sort__fts_state.message to "Sort: " + fz_toggle_sort__fts_state.sort_mode
    give back fz_toggle_sort__fts_state
end
to fz_scroll_preview(fz_scroll_preview__fsp_state, fz_scroll_preview__fsp_delta)
    set fz_scroll_preview__fsp_state.preview_offset to fz_max(0, fz_scroll_preview__fsp_state.preview_offset + fz_scroll_preview__fsp_delta)
    give back fz_scroll_preview__fsp_state
end
to fz_accept(fz_accept__fac_state)
    set fz_accept__fac_items to fz_output_items(fz_accept__fac_state)
    set fz_accept__fac_lines to []
    if fz_accept__fac_state.print_query is yes then
        set fz_accept__fac_lines to push(fz_accept__fac_lines, fz_accept__fac_state.query)
    end
    for each fz_accept__fac_item in fz_accept__fac_items
        set fz_accept__fac_lines to push(fz_accept__fac_lines, fz_accept__fac_item)
    end
    set fz_accept__fac_state.output to text.join(fz_accept__fac_lines, "\n")
    set fz_accept__fac_state.accepted to yes
    set fz_accept__fac_state.action to "accept"
    set fz_accept__fac_state.running to no
    give back fz_accept__fac_state
end
to fz_final_output(fz_final_output__ffo_state)
    set fz_final_output__ffo_output to ""
    if fz_final_output__ffo_state.action is "execute" then
        set fz_final_output__ffo_output to fz_final_output__ffo_state.command
    else if fz_final_output__ffo_state.accepted is yes then
        set fz_final_output__ffo_output to fz_final_output__ffo_state.output
    else if fz_final_output__ffo_state.action is "print-query" then
        set fz_final_output__ffo_output to fz_final_output__ffo_state.query
    end
    if fz_final_output__ffo_state.print0 is yes then
        set fz_final_output__ffo_output to text.replace(fz_final_output__ffo_output, "\n", FZ_NUL)
    end
    give back fz_final_output__ffo_output
end
// ---- Shell key bindings --------------------------------------------------
to fz_normalize_key(fz_normalize_key__fnk_key)
    set fz_normalize_key__fnk_text to text.lowercase(text.trim(to_text(fz_normalize_key__fnk_key)))
    if fz_normalize_key__fnk_text is "return" or fz_normalize_key__fnk_text is "ctrl-m" then
        give back "enter"
    end
    if fz_normalize_key__fnk_text is "escape" then
        give back "esc"
    end
    if fz_normalize_key__fnk_text is "backtab" or fz_normalize_key__fnk_text is "shift-tab" then
        give back "btab"
    end
    if fz_normalize_key__fnk_text is "pageup" then
        give back "pgup"
    end
    if fz_normalize_key__fnk_text is "pagedown" then
        give back "pgdn"
    end
    if fz_normalize_key__fnk_text is "delete" then
        give back "del"
    end
    if fz_normalize_key__fnk_text is "spacebar" then
        give back "space"
    end
    if text.starts_with(fz_normalize_key__fnk_text, "control-") then
        give back "ctrl-" + text.slice(fz_normalize_key__fnk_text, 8, length(fz_normalize_key__fnk_text) - 8)
    end
    if text.starts_with(fz_normalize_key__fnk_text, "c-") then
        give back "ctrl-" + text.slice(fz_normalize_key__fnk_text, 2, length(fz_normalize_key__fnk_text) - 2)
    end
    give back fz_normalize_key__fnk_text
end
to fz_binding_actions(fz_binding_actions__fba_action)
    if fz_binding_actions__fba_action is "execute" then
        give back yes
    end
    if fz_binding_actions__fba_action is "execute-silent" then
        give back yes
    end
    if fz_binding_actions__fba_action is "reload" then
        give back yes
    end
    if fz_binding_actions__fba_action is "preview" then
        give back yes
    end
    if fz_binding_actions__fba_action is "accept" then
        give back yes
    end
    if fz_binding_actions__fba_action is "abort" then
        give back yes
    end
    if fz_binding_actions__fba_action is "toggle-select" then
        give back yes
    end
    if fz_binding_actions__fba_action is "select-all" then
        give back yes
    end
    if fz_binding_actions__fba_action is "clear-selection" then
        give back yes
    end
    if fz_binding_actions__fba_action is "up" then
        give back yes
    end
    if fz_binding_actions__fba_action is "down" then
        give back yes
    end
    if fz_binding_actions__fba_action is "page-up" then
        give back yes
    end
    if fz_binding_actions__fba_action is "page-down" then
        give back yes
    end
    if fz_binding_actions__fba_action is "first" then
        give back yes
    end
    if fz_binding_actions__fba_action is "last" then
        give back yes
    end
    if fz_binding_actions__fba_action is "toggle-preview" then
        give back yes
    end
    if fz_binding_actions__fba_action is "toggle-sort" then
        give back yes
    end
    if fz_binding_actions__fba_action is "clear-query" then
        give back yes
    end
    if fz_binding_actions__fba_action is "print-query" then
        give back yes
    end
    give back no
end
to fz_parse_binding(fz_parse_binding__fpb_spec)
    set fz_parse_binding__fpb_text to text.trim(to_text(fz_parse_binding__fpb_spec))
    set fz_parse_binding__fpb_colon to text.index_of(fz_parse_binding__fpb_text, ":")
    if fz_parse_binding__fpb_colon is nothing or fz_parse_binding__fpb_colon is 0 then
        give back {ok: no, key: "", action: "", command: "", error: "Invalid binding (expected KEY:ACTION): " + fz_parse_binding__fpb_text, spec: fz_parse_binding__fpb_text}
    end
    set fz_parse_binding__fpb_key to fz_normalize_key(text.slice(fz_parse_binding__fpb_text, 0, fz_parse_binding__fpb_colon))
    set fz_parse_binding__fpb_rest to text.slice(fz_parse_binding__fpb_text, fz_parse_binding__fpb_colon + 1, length(fz_parse_binding__fpb_text) - fz_parse_binding__fpb_colon - 1)
    set fz_parse_binding__fpb_action to ""
    set fz_parse_binding__fpb_command to ""
    set fz_parse_binding__fpb_open to text.index_of(fz_parse_binding__fpb_rest, "(")
    if fz_parse_binding__fpb_open is not nothing and text.ends_with(fz_parse_binding__fpb_rest, ")") then
        set fz_parse_binding__fpb_action to text.lowercase(text.trim(text.slice(fz_parse_binding__fpb_rest, 0, fz_parse_binding__fpb_open)))
        set fz_parse_binding__fpb_command to text.slice(fz_parse_binding__fpb_rest, fz_parse_binding__fpb_open + 1, length(fz_parse_binding__fpb_rest) - fz_parse_binding__fpb_open - 2)
    else
        set fz_parse_binding__fpb_action to text.lowercase(text.trim(fz_parse_binding__fpb_rest))
    end
    if fz_parse_binding__fpb_key is "" then
        give back {ok: no, key: "", action: "", command: "", error: "Binding has an empty key: " + fz_parse_binding__fpb_text, spec: fz_parse_binding__fpb_text}
    end
    if fz_parse_binding__fpb_action is "" then
        give back {ok: no, key: fz_parse_binding__fpb_key, action: "", command: "", error: "Binding has an empty action: " + fz_parse_binding__fpb_text, spec: fz_parse_binding__fpb_text}
    end
    if fz_binding_actions(fz_parse_binding__fpb_action) is no then
        give back {ok: no, key: fz_parse_binding__fpb_key, action: fz_parse_binding__fpb_action, command: fz_parse_binding__fpb_command, error: "Unknown binding action '" + fz_parse_binding__fpb_action + "'", spec: fz_parse_binding__fpb_text}
    end
    give back {ok: yes, key: fz_parse_binding__fpb_key, action: fz_parse_binding__fpb_action, command: fz_parse_binding__fpb_command, error: "", spec: fz_parse_binding__fpb_text}
end
to fz_parse_bindings(fz_parse_bindings__fps_specs)
    set fz_parse_bindings__fps_bindings to []
    set fz_parse_bindings__fps_errors to []
    for each fz_parse_bindings__fps_spec in fz_parse_bindings__fps_specs
        set fz_parse_bindings__fps_binding to fz_parse_binding(fz_parse_bindings__fps_spec)
        if fz_parse_bindings__fps_binding.ok is yes then
            set fz_parse_bindings__fps_bindings to push(fz_parse_bindings__fps_bindings, fz_parse_bindings__fps_binding)
        else
            set fz_parse_bindings__fps_errors to push(fz_parse_bindings__fps_errors, fz_parse_bindings__fps_binding.error)
        end
    end
    give back {bindings: fz_parse_bindings__fps_bindings, errors: fz_parse_bindings__fps_errors}
end
to fz_binding_for(fz_binding_for__fbf_bindings, fz_binding_for__fbf_key)
    set fz_binding_for__fbf_normalized to fz_normalize_key(fz_binding_for__fbf_key)
    for each fz_binding_for__fbf_binding in fz_binding_for__fbf_bindings
        if fz_binding_for__fbf_binding.key is fz_binding_for__fbf_normalized then
            give back fz_binding_for__fbf_binding
        end
    end
    give back nothing
end
to fz_shell_quote(fz_shell_quote__fsq_text)
    set fz_shell_quote__fsq_value to to_text(fz_shell_quote__fsq_text)
    set fz_shell_quote__fsq_escaped to text.replace(fz_shell_quote__fsq_value, "'", "'\\''")
    give back "'" + fz_shell_quote__fsq_escaped + "'"
end
to fz_shell_quote_list(fz_shell_quote_list__fql_items)
    set fz_shell_quote_list__fql_parts to []
    for each fz_shell_quote_list__fql_item in fz_shell_quote_list__fql_items
        set fz_shell_quote_list__fql_parts to push(fz_shell_quote_list__fql_parts, fz_shell_quote(fz_shell_quote_list__fql_item))
    end
    give back text.join(fz_shell_quote_list__fql_parts, " ")
end
to fz_expand_template(fz_expand_template__fet_template, fz_expand_template__fet_state)
    set fz_expand_template__fet_targets to fz_output_items(fz_expand_template__fet_state)
    set fz_expand_template__fet_current to fz_current_item(fz_expand_template__fet_state)
    set fz_expand_template__fet_current_index to ""
    set fz_expand_template__fet_result to fz_current_result(fz_expand_template__fet_state)
    if fz_expand_template__fet_result is not nothing then
        set fz_expand_template__fet_current_index to to_text(fz_expand_template__fet_result.index)
    end
    set fz_expand_template__fet_raw_join to text.join(fz_expand_template__fet_targets, " ")
    set fz_expand_template__fet_quoted_join to fz_shell_quote_list(fz_expand_template__fet_targets)
    set fz_expand_template__fet_out to to_text(fz_expand_template__fet_template)
    set fz_expand_template__fet_out to text.replace(fz_expand_template__fet_out, fz_ph("+r"), fz_expand_template__fet_raw_join)
    set fz_expand_template__fet_out to text.replace(fz_expand_template__fet_out, fz_ph("+"), fz_expand_template__fet_quoted_join)
    set fz_expand_template__fet_out to text.replace(fz_expand_template__fet_out, fz_ph("r"), fz_expand_template__fet_current)
    set fz_expand_template__fet_out to text.replace(fz_expand_template__fet_out, fz_ph(""), fz_shell_quote(fz_expand_template__fet_current))
    set fz_expand_template__fet_out to text.replace(fz_expand_template__fet_out, fz_ph("qr"), fz_expand_template__fet_state.query)
    set fz_expand_template__fet_out to text.replace(fz_expand_template__fet_out, fz_ph("q"), fz_shell_quote(fz_expand_template__fet_state.query))
    set fz_expand_template__fet_out to text.replace(fz_expand_template__fet_out, fz_ph("n"), to_text(length(fz_expand_template__fet_targets)))
    set fz_expand_template__fet_out to text.replace(fz_expand_template__fet_out, fz_ph("index"), fz_expand_template__fet_current_index)
    set fz_expand_template__fet_out to text.replace(fz_expand_template__fet_out, fz_ph("0"), fz_expand_template__fet_quoted_join)
    set fz_expand_template__fet_i to 1
    while fz_expand_template__fet_i <= 9
        set fz_expand_template__fet_replacement to ""
        if fz_expand_template__fet_i <= length(fz_expand_template__fet_targets) then
            set fz_expand_template__fet_replacement to fz_shell_quote(fz_expand_template__fet_targets[fz_expand_template__fet_i - 1])
        end
        set fz_expand_template__fet_out to text.replace(fz_expand_template__fet_out, FZ_LBRACE + to_text(fz_expand_template__fet_i) + FZ_RBRACE, fz_expand_template__fet_replacement)
        set fz_expand_template__fet_i to fz_expand_template__fet_i + 1
    end
    give back fz_expand_template__fet_out
end
to fz_apply_binding(fz_apply_binding__fab_state, fz_apply_binding__fab_binding)
    if fz_apply_binding__fab_binding.action is "execute" or fz_apply_binding__fab_binding.action is "execute-silent" or fz_apply_binding__fab_binding.action is "reload" then
        set fz_apply_binding__fab_state.command to fz_expand_template(fz_apply_binding__fab_binding.command, fz_apply_binding__fab_state)
        set fz_apply_binding__fab_state.action to "execute"
        set fz_apply_binding__fab_state.message to "Command: " + fz_apply_binding__fab_state.command
        set fz_apply_binding__fab_state.running to no
        give back fz_apply_binding__fab_state
    end
    if fz_apply_binding__fab_binding.action is "preview" then
        set fz_apply_binding__fab_state.preview to yes
        set fz_apply_binding__fab_state.message to "Preview on"
        give back fz_apply_binding__fab_state
    end
    if fz_apply_binding__fab_binding.action is "accept" then
        give back fz_accept(fz_apply_binding__fab_state)
    end
    if fz_apply_binding__fab_binding.action is "abort" then
        set fz_apply_binding__fab_state.action to "abort"
        set fz_apply_binding__fab_state.running to no
        give back fz_apply_binding__fab_state
    end
    if fz_apply_binding__fab_binding.action is "toggle-select" then
        give back fz_toggle_selection(fz_apply_binding__fab_state)
    end
    if fz_apply_binding__fab_binding.action is "select-all" then
        give back fz_select_all(fz_apply_binding__fab_state)
    end
    if fz_apply_binding__fab_binding.action is "clear-selection" then
        give back fz_clear_selection(fz_apply_binding__fab_state)
    end
    if fz_apply_binding__fab_binding.action is "up" then
        give back fz_move_cursor(fz_apply_binding__fab_state, -1)
    end
    if fz_apply_binding__fab_binding.action is "down" then
        give back fz_move_cursor(fz_apply_binding__fab_state, 1)
    end
    if fz_apply_binding__fab_binding.action is "page-up" then
        give back fz_move_cursor(fz_apply_binding__fab_state, - fz_apply_binding__fab_state.page_size)
    end
    if fz_apply_binding__fab_binding.action is "page-down" then
        give back fz_move_cursor(fz_apply_binding__fab_state, fz_apply_binding__fab_state.page_size)
    end
    if fz_apply_binding__fab_binding.action is "first" then
        give back fz_move_cursor(fz_apply_binding__fab_state, - length(fz_apply_binding__fab_state.filtered))
    end
    if fz_apply_binding__fab_binding.action is "last" then
        give back fz_move_cursor(fz_apply_binding__fab_state, length(fz_apply_binding__fab_state.filtered))
    end
    if fz_apply_binding__fab_binding.action is "toggle-preview" then
        give back fz_toggle_preview(fz_apply_binding__fab_state)
    end
    if fz_apply_binding__fab_binding.action is "toggle-sort" then
        give back fz_toggle_sort(fz_apply_binding__fab_state)
    end
    if fz_apply_binding__fab_binding.action is "clear-query" then
        give back fz_set_query(fz_apply_binding__fab_state, "")
    end
    if fz_apply_binding__fab_binding.action is "print-query" then
        set fz_apply_binding__fab_state.action to "print-query"
        set fz_apply_binding__fab_state.running to no
        give back fz_apply_binding__fab_state
    end
    set fz_apply_binding__fab_state.message to "Unknown action: " + fz_apply_binding__fab_binding.action
    give back fz_apply_binding__fab_state
end
// ---- Key handling --------------------------------------------------------
to fz_is_literal_key(fz_is_literal_key__flk_key)
    set fz_is_literal_key__flk_text to to_text(fz_is_literal_key__flk_key)
    if fz_is_literal_key__flk_text is "" then
        give back no
    end
    set fz_is_literal_key__flk_lower to text.lowercase(fz_is_literal_key__flk_text)
    if text.starts_with(fz_is_literal_key__flk_lower, "ctrl-") or text.starts_with(fz_is_literal_key__flk_lower, "alt-") or text.starts_with(fz_is_literal_key__flk_lower, "meta-") then
        give back no
    end
    if fz_is_literal_key__flk_lower is "enter" or fz_is_literal_key__flk_lower is "esc" or fz_is_literal_key__flk_lower is "tab" or fz_is_literal_key__flk_lower is "btab" then
        give back no
    end
    if fz_is_literal_key__flk_lower is "up" or fz_is_literal_key__flk_lower is "down" or fz_is_literal_key__flk_lower is "left" or fz_is_literal_key__flk_lower is "right" then
        give back no
    end
    if fz_is_literal_key__flk_lower is "pgup" or fz_is_literal_key__flk_lower is "pgdn" or fz_is_literal_key__flk_lower is "home" or fz_is_literal_key__flk_lower is "end" then
        give back no
    end
    if fz_is_literal_key__flk_lower is "space" or fz_is_literal_key__flk_lower is "del" or fz_is_literal_key__flk_lower is "backspace" then
        give back no
    end
    give back yes
end
to fz_apply_key(fz_apply_key__fak_state, fz_apply_key__fak_raw_key)
    set fz_apply_key__fak_key to to_text(fz_apply_key__fak_raw_key)
    set fz_apply_key__fak_trimmed to text.trim(fz_apply_key__fak_key)
    set fz_apply_key__fak_command to text.lowercase(fz_apply_key__fak_trimmed)
    if fz_apply_key__fak_command is "" then
        set fz_apply_key__fak_state.action to "abort"
        set fz_apply_key__fak_state.running to no
        give back fz_apply_key__fak_state
    end
    set fz_apply_key__fak_binding to fz_binding_for(fz_apply_key__fak_state.bindings, fz_apply_key__fak_trimmed)
    if fz_apply_key__fak_binding is not nothing then
        give back fz_apply_binding(fz_apply_key__fak_state, fz_apply_key__fak_binding)
    end
    if fz_apply_key__fak_command is "q" or fz_apply_key__fak_command is "quit" or fz_apply_key__fak_command is "exit" or fz_apply_key__fak_command is "esc" or fz_apply_key__fak_command is "escape" or fz_apply_key__fak_command is "ctrl-c" or fz_apply_key__fak_command is "ctrl-g" then
        set fz_apply_key__fak_state.action to "abort"
        set fz_apply_key__fak_state.running to no
        give back fz_apply_key__fak_state
    end
    if fz_apply_key__fak_command is "enter" or fz_apply_key__fak_command is "return" or fz_apply_key__fak_command is "accept" then
        give back fz_accept(fz_apply_key__fak_state)
    end
    if fz_apply_key__fak_command is "j" or fz_apply_key__fak_command is "down" or fz_apply_key__fak_command is "ctrl-j" or fz_apply_key__fak_command is "ctrl-n" then
        give back fz_move_cursor(fz_apply_key__fak_state, 1)
    end
    if fz_apply_key__fak_command is "k" or fz_apply_key__fak_command is "up" or fz_apply_key__fak_command is "ctrl-k" or fz_apply_key__fak_command is "ctrl-p" then
        give back fz_move_cursor(fz_apply_key__fak_state, -1)
    end
    if fz_apply_key__fak_command is "g" or fz_apply_key__fak_command is "home" or fz_apply_key__fak_command is "first" then
        give back fz_move_cursor(fz_apply_key__fak_state, - length(fz_apply_key__fak_state.filtered))
    end
    if fz_apply_key__fak_command is "end" or fz_apply_key__fak_command is "last" then
        give back fz_move_cursor(fz_apply_key__fak_state, length(fz_apply_key__fak_state.filtered))
    end
    if fz_apply_key__fak_command is "pgup" or fz_apply_key__fak_command is "page-up" or fz_apply_key__fak_command is "pageup" or fz_apply_key__fak_command is "ctrl-b" then
        give back fz_move_cursor(fz_apply_key__fak_state, - fz_apply_key__fak_state.page_size)
    end
    if fz_apply_key__fak_command is "pgdn" or fz_apply_key__fak_command is "page-down" or fz_apply_key__fak_command is "pagedown" or fz_apply_key__fak_command is "ctrl-f" then
        give back fz_move_cursor(fz_apply_key__fak_state, fz_apply_key__fak_state.page_size)
    end
    if fz_apply_key__fak_command is "tab" or fz_apply_key__fak_command is "ctrl-t" or fz_apply_key__fak_command is "toggle-select" or fz_apply_key__fak_command is "space" then
        give back fz_toggle_selection(fz_apply_key__fak_state)
    end
    if fz_apply_key__fak_command is "ctrl-a" or fz_apply_key__fak_command is "select-all" then
        give back fz_select_all(fz_apply_key__fak_state)
    end
    if fz_apply_key__fak_command is "ctrl-d" or fz_apply_key__fak_command is "clear-selection" or fz_apply_key__fak_command is "deselect-all" then
        give back fz_clear_selection(fz_apply_key__fak_state)
    end
    if fz_apply_key__fak_command is "ctrl-u" or fz_apply_key__fak_command is "clear-query" then
        give back fz_set_query(fz_apply_key__fak_state, "")
    end
    if fz_apply_key__fak_command is "backspace" or fz_apply_key__fak_command is "bspace" or fz_apply_key__fak_command is "ctrl-h" or fz_apply_key__fak_command is "del" then
        if length(fz_apply_key__fak_state.query) > 0 then
            give back fz_set_query(fz_apply_key__fak_state, text.slice(fz_apply_key__fak_state.query, 0, length(fz_apply_key__fak_state.query) - 1))
        end
        give back fz_apply_key__fak_state
    end
    if fz_apply_key__fak_command is "ctrl-w" then
        set fz_apply_key__fak_new to fz_apply_key__fak_state.query
        while length(fz_apply_key__fak_new) > 0 and fz_is_space_char(fz_char_at(fz_apply_key__fak_new, length(fz_apply_key__fak_new) - 1))
            set fz_apply_key__fak_new to text.slice(fz_apply_key__fak_new, 0, length(fz_apply_key__fak_new) - 1)
        end
        while length(fz_apply_key__fak_new) > 0 and fz_is_space_char(fz_char_at(fz_apply_key__fak_new, length(fz_apply_key__fak_new) - 1)) is no
            set fz_apply_key__fak_new to text.slice(fz_apply_key__fak_new, 0, length(fz_apply_key__fak_new) - 1)
        end
        while length(fz_apply_key__fak_new) > 0 and fz_is_space_char(fz_char_at(fz_apply_key__fak_new, length(fz_apply_key__fak_new) - 1))
            set fz_apply_key__fak_new to text.slice(fz_apply_key__fak_new, 0, length(fz_apply_key__fak_new) - 1)
        end
        give back fz_set_query(fz_apply_key__fak_state, fz_apply_key__fak_new)
    end
    if fz_apply_key__fak_command is "ctrl-/" or fz_apply_key__fak_command is "ctrl-_" or fz_apply_key__fak_command is "toggle-preview" then
        give back fz_toggle_preview(fz_apply_key__fak_state)
    end
    if fz_apply_key__fak_command is "ctrl-r" or fz_apply_key__fak_command is "toggle-sort" then
        give back fz_toggle_sort(fz_apply_key__fak_state)
    end
    if fz_apply_key__fak_command is "ctrl-e" then
        give back fz_scroll_preview(fz_apply_key__fak_state, 1)
    end
    if fz_apply_key__fak_command is "ctrl-y" then
        give back fz_scroll_preview(fz_apply_key__fak_state, -1)
    end
    if fz_apply_key__fak_command is "?" or fz_apply_key__fak_command is "f1" or fz_apply_key__fak_command is "help" then
        give back fz_toggle_help(fz_apply_key__fak_state)
    end
    if fz_is_literal_key(fz_apply_key__fak_key) then
        give back fz_set_query(fz_apply_key__fak_state, fz_apply_key__fak_state.query + fz_apply_key__fak_key)
    end
    set fz_apply_key__fak_state.message to "Unknown key: " + fz_apply_key__fak_command
    give back fz_apply_key__fak_state
end
to fz_apply_keys(fz_apply_keys__fak_state, fz_apply_keys__fak_keys)
    set fz_apply_keys__fak_current to fz_apply_keys__fak_state
    for each fz_apply_keys__fak_key in fz_apply_keys__fak_keys
        if fz_apply_keys__fak_current.running is yes then
            set fz_apply_keys__fak_current to fz_apply_key(fz_apply_keys__fak_current, fz_apply_keys__fak_key)
        end
    end
    give back fz_apply_keys__fak_current
end
// ---- TUI state and rendering --------------------------------------------
to fz_page_size(fz_page_size__fps_height)
    set fz_page_size__fps_size to fz_page_size__fps_height - 3
    if fz_page_size__fps_size < 1 then
        set fz_page_size__fps_size to 1
    end
    give back fz_page_size__fps_size
end
to fz_initial_state(fz_initial_state__fis_candidates, fz_initial_state__fis_options, fz_initial_state__fis_bindings)
    set fz_initial_state__fis_state to {query: "", candidates: fz_initial_state__fis_candidates, filtered: [], cursor: 0, selected: [], offset: 0, page_size: 0, preview: yes, preview_offset: 0, show_help: no, sort_mode: "score", running: yes, accepted: no, action: "", command: "", output: "", message: "", header: "", prompt: "> ", width: FZ_DEFAULT_WIDTH, height: FZ_DEFAULT_HEIGHT, bindings: fz_initial_state__fis_bindings, multi: yes, print_query: no, print0: no, color: no, options: fz_initial_state__fis_options}
    set fz_initial_state__fis_state.preview to fz_get_field(fz_initial_state__fis_options, "preview", yes)
    set fz_initial_state__fis_state.header to fz_get_field(fz_initial_state__fis_options, "header", "")
    set fz_initial_state__fis_state.prompt to fz_get_field(fz_initial_state__fis_options, "prompt", "> ")
    set fz_initial_state__fis_state.width to fz_get_field(fz_initial_state__fis_options, "width", FZ_DEFAULT_WIDTH)
    set fz_initial_state__fis_state.height to fz_get_field(fz_initial_state__fis_options, "height", FZ_DEFAULT_HEIGHT)
    set fz_initial_state__fis_state.multi to fz_get_field(fz_initial_state__fis_options, "multi", yes)
    set fz_initial_state__fis_state.print_query to fz_get_field(fz_initial_state__fis_options, "print_query", no)
    set fz_initial_state__fis_state.print0 to fz_get_field(fz_initial_state__fis_options, "print0", no)
    set fz_initial_state__fis_state.color to fz_get_field(fz_initial_state__fis_options, "color", no)
    set fz_initial_state__fis_state.preview_offset to fz_get_field(fz_initial_state__fis_options, "preview_offset", 0)
    set fz_initial_state__fis_state.page_size to fz_page_size(fz_initial_state__fis_state.height)
    set fz_initial_state__fis_state.filtered to fz_filter(fz_initial_state__fis_candidates, "")
    return fz_ensure_visible(fz_initial_state__fis_state)
end
to fz_list_row(fz_list_row__flr_result, fz_list_row__flr_state, fz_list_row__flr_is_cursor)
    set fz_list_row__flr_marker to "  "
    if fz_list_row__flr_is_cursor is yes then
        set fz_list_row__flr_marker to "> "
    end
    set fz_list_row__flr_select to ""
    if fz_list_row__flr_state.multi is yes then
        if fz_result_selected(fz_list_row__flr_state, fz_list_row__flr_result) then
            set fz_list_row__flr_select to "[x] "
        else
            set fz_list_row__flr_select to "[ ] "
        end
    end
    set fz_list_row__flr_text to to_text(fz_list_row__flr_result.item)
    if fz_list_row__flr_state.color is yes then
        set fz_list_row__flr_text to fz_highlight(fz_list_row__flr_text, fz_list_row__flr_result.positions, yes)
    end
    give back fz_list_row__flr_marker + fz_list_row__flr_select + fz_list_row__flr_text
end
to fz_help_lines(fz_help_lines__fhl_mode)
    give back ["Keys: enter accept  tab toggle  ctrl-a select all  ctrl-d clear", "      j/k or ctrl-n/ctrl-p move  ctrl-u clear query  ctrl-w word", "      ctrl-r sort  ctrl-/ preview  ctrl-e/y scroll preview  ? help", "Bindings: --bind 'ctrl-y:execute(echo " + fz_ph("+") + ")'  placeholders " + fz_ph("") + " " + fz_ph("+") + " " + fz_ph("q") + " " + fz_ph("n")]
end
to fz_render(fz_render__frn_state)
    set fz_render__frn_state to fz_ensure_visible(fz_render__frn_state)
    set fz_render__frn_lines to []
    set fz_render__frn_total to length(fz_render__frn_state.candidates)
    set fz_render__frn_matched to length(fz_render__frn_state.filtered)
    set fz_render__frn_header to fz_render__frn_state.header
    if fz_render__frn_header is "" then
        set fz_render__frn_header to FZ_APP_NAME + " " + FZ_APP_VERSION
    end
    set fz_render__frn_header to fz_render__frn_header + "  " + to_text(fz_render__frn_matched) + "/" + to_text(fz_render__frn_total) + "  selected " + to_text(fz_selection_count(fz_render__frn_state))
    if fz_render__frn_state.sort_mode is not "score" then
        set fz_render__frn_header to fz_render__frn_header + "  sort:" + fz_render__frn_state.sort_mode
    end
    set fz_render__frn_lines to push(fz_render__frn_lines, fz_fit(fz_render__frn_header, fz_render__frn_state.width))
    set fz_render__frn_lines to push(fz_render__frn_lines, fz_fit(fz_render__frn_state.prompt + fz_render__frn_state.query, fz_render__frn_state.width))
    set fz_render__frn_height to fz_max(1, fz_render__frn_state.height)
    set fz_render__frn_content_budget to fz_max(0, fz_render__frn_height - 3)
    set fz_render__frn_help_rows to 0
    if fz_render__frn_state.show_help is yes then
        set fz_render__frn_help_rows to fz_min(4, fz_max(0, fz_render__frn_content_budget - 1))
    end
    set fz_render__frn_list_height to fz_render__frn_content_budget - fz_render__frn_help_rows
    set fz_render__frn_start to fz_render__frn_state.offset
    if fz_render__frn_list_height > 0 then
        if fz_render__frn_state.cursor < fz_render__frn_start then
            set fz_render__frn_start to fz_render__frn_state.cursor
        end
        if fz_render__frn_state.cursor >= fz_render__frn_start + fz_render__frn_list_height then
            set fz_render__frn_start to fz_render__frn_state.cursor - fz_render__frn_list_height + 1
        end
        set fz_render__frn_start to fz_clamp(fz_render__frn_start, 0, fz_max(0, fz_render__frn_matched - fz_render__frn_list_height))
    end
    set fz_render__frn_state.offset to fz_render__frn_start
    set fz_render__frn_rows to []
    if fz_render__frn_list_height > 0 then
        if fz_render__frn_matched is 0 then
            set fz_render__frn_rows to push(fz_render__frn_rows, "(no matches)")
        else
            set fz_render__frn_end to fz_min(fz_render__frn_start + fz_render__frn_list_height, fz_render__frn_matched)
            set fz_render__frn_i to fz_render__frn_start
            while fz_render__frn_i < fz_render__frn_end
                set fz_render__frn_rows to push(fz_render__frn_rows, fz_list_row(fz_render__frn_state.filtered[fz_render__frn_i], fz_render__frn_state, fz_render__frn_i is fz_render__frn_state.cursor))
                set fz_render__frn_i to fz_render__frn_i + 1
            end
        end
    end
    if fz_render__frn_state.preview is yes and fz_render__frn_state.width >= 72 and fz_render__frn_list_height > 0 then
        set fz_render__frn_left_width to fz_max(24, math.floor(fz_render__frn_state.width * 45 / 100))
        set fz_render__frn_right_width to fz_render__frn_state.width - fz_render__frn_left_width - 3
        set fz_render__frn_preview_lines to fz_min(fz_render__frn_list_height, fz_get_field(fz_render__frn_state.options, "preview_lines", FZ_DEFAULT_PREVIEW_LINES))
        set fz_render__frn_preview_options to fz_preview_options(fz_render__frn_preview_lines, fz_render__frn_right_width, fz_render__frn_state.preview_offset, fz_get_field(fz_render__frn_state.options, "preview_numbers", yes))
        set fz_render__frn_current to fz_current_result(fz_render__frn_state)
        set fz_render__frn_preview_item to nothing
        if fz_render__frn_current is not nothing then
            set fz_render__frn_preview_item to fz_render__frn_current.item
        end
        set fz_render__frn_preview to fz_render_preview(fz_render__frn_preview_item, fz_render__frn_preview_options)
        set fz_render__frn_preview_lines to text.split(fz_render__frn_preview, "\n")
        set fz_render__frn_max_rows to fz_min(fz_render__frn_list_height, fz_max(length(fz_render__frn_rows), length(fz_render__frn_preview_lines)))
        set fz_render__frn_i to 0
        while fz_render__frn_i < fz_render__frn_max_rows
            set fz_render__frn_left to ""
            if fz_render__frn_i < length(fz_render__frn_rows) then
                set fz_render__frn_left to fz_render__frn_rows[fz_render__frn_i]
            end
            set fz_render__frn_right to ""
            if fz_render__frn_i < length(fz_render__frn_preview_lines) then
                set fz_render__frn_right to fz_render__frn_preview_lines[fz_render__frn_i]
            end
            set fz_render__frn_lines to push(fz_render__frn_lines, fz_fit(fz_render__frn_left, fz_render__frn_left_width) + " | " + fz_fit(fz_render__frn_right, fz_render__frn_right_width))
            set fz_render__frn_i to fz_render__frn_i + 1
        end
    else
        for each fz_render__frn_row in fz_render__frn_rows
            set fz_render__frn_lines to push(fz_render__frn_lines, fz_fit(fz_render__frn_row, fz_render__frn_state.width))
        end
    end
    if fz_render__frn_state.show_help is yes and fz_render__frn_help_rows > 0 then
        set fz_render__frn_help_at to 0
        for each fz_render__frn_help in fz_help_lines(fz_render__frn_state.sort_mode)
            if fz_render__frn_help_at < fz_render__frn_help_rows then
                set fz_render__frn_lines to push(fz_render__frn_lines, fz_fit(fz_render__frn_help, fz_render__frn_state.width))
            end
            set fz_render__frn_help_at to fz_render__frn_help_at + 1
        end
    end
    set fz_render__frn_status to fz_render__frn_state.message
    if fz_render__frn_status is "" then
        set fz_render__frn_status to "enter accept  tab select  ctrl-a all  ctrl-d clear  ctrl-r sort  ctrl-/ preview  ? help  q quit"
    end
    set fz_render__frn_lines to push(fz_render__frn_lines, fz_fit(fz_render__frn_status, fz_render__frn_state.width))
    if length(fz_render__frn_lines) > fz_render__frn_height then
        set fz_render__frn_capped to []
        set fz_render__frn_i to 0
        while fz_render__frn_i < fz_render__frn_height
            set fz_render__frn_capped to push(fz_render__frn_capped, fz_render__frn_lines[fz_render__frn_i])
            set fz_render__frn_i to fz_render__frn_i + 1
        end
        set fz_render__frn_lines to fz_render__frn_capped
    end
    give back text.join(fz_render__frn_lines, "\n")
end
to fz_ansi_clear(fz_ansi_clear__fac_clear)
    set fz_ansi_clear__fac_escape to bytes.text([27])
    give back fz_ansi_clear__fac_escape + "[2J" + fz_ansi_clear__fac_escape + "[H"
end
// ---- Command line --------------------------------------------------------
to fz_default_options(fz_default_options__fdo_value)
    give back {input: "", files: [], query: "", filter: nothing, bind: [], multi: yes, preview: yes, preview_lines: FZ_DEFAULT_PREVIEW_LINES, preview_offset: 0, header: "", prompt: "> ", width: FZ_DEFAULT_WIDTH, height: FZ_DEFAULT_HEIGHT, color: no, print_query: no, print0: no, select_all: no, output_file: "", help: no, version: no, stdin_text: nothing, error: nothing}
end
to fz_parse_uint(fz_parse_uint__fpu_text)
    if regex.is_match(fz_parse_uint__fpu_text, "^[0-9]+$") is no then
        give back nothing
    end
    set fz_parse_uint__fpu_number to to_number(fz_parse_uint__fpu_text)
    if is_number(fz_parse_uint__fpu_number) is no then
        give back nothing
    end
    give back fz_parse_uint__fpu_number
end
to fz_take_value(fz_take_value__ftv_args, fz_take_value__ftv_index, fz_take_value__ftv_inline, fz_take_value__ftv_name)
    if fz_take_value__ftv_inline is not nothing then
        give back {value: fz_take_value__ftv_inline, next: fz_take_value__ftv_index + 1, error: nothing}
    end
    if fz_take_value__ftv_index + 1 >= length(fz_take_value__ftv_args) then
        give back {value: "", next: fz_take_value__ftv_index + 1, error: fz_take_value__ftv_name + " needs a value."}
    end
    give back {value: fz_take_value__ftv_args[fz_take_value__ftv_index + 1], next: fz_take_value__ftv_index + 2, error: nothing}
end
to fz_parse_args(fz_parse_args__fpa_arguments)
    set fz_parse_args__fpa_options to fz_default_options(nothing)
    set fz_parse_args__fpa_i to 0
    set fz_parse_args__fpa_stop to no
    while fz_parse_args__fpa_i < length(fz_parse_args__fpa_arguments)
        set fz_parse_args__fpa_arg to fz_parse_args__fpa_arguments[fz_parse_args__fpa_i]
        if fz_parse_args__fpa_stop is yes then
            set fz_parse_args__fpa_options.files to push(fz_parse_args__fpa_options.files, fz_parse_args__fpa_arg)
            set fz_parse_args__fpa_i to fz_parse_args__fpa_i + 1
        else if fz_parse_args__fpa_arg is "--" then
            set fz_parse_args__fpa_stop to yes
            set fz_parse_args__fpa_i to fz_parse_args__fpa_i + 1
        else
            set fz_parse_args__fpa_name to fz_parse_args__fpa_arg
            set fz_parse_args__fpa_inline to nothing
            if text.starts_with(fz_parse_args__fpa_arg, "--") then
                set fz_parse_args__fpa_eq to text.index_of(fz_parse_args__fpa_arg, "=")
                if fz_parse_args__fpa_eq is not nothing then
                    set fz_parse_args__fpa_name to text.slice(fz_parse_args__fpa_arg, 0, fz_parse_args__fpa_eq)
                    set fz_parse_args__fpa_inline to text.slice(fz_parse_args__fpa_arg, fz_parse_args__fpa_eq + 1, length(fz_parse_args__fpa_arg) - fz_parse_args__fpa_eq - 1)
                end
            end
            if fz_parse_args__fpa_name is "--help" or fz_parse_args__fpa_name is "-h" then
                set fz_parse_args__fpa_options.help to yes
                set fz_parse_args__fpa_i to fz_parse_args__fpa_i + 1
            else if fz_parse_args__fpa_name is "--version" or fz_parse_args__fpa_name is "-v" then
                set fz_parse_args__fpa_options.version to yes
                set fz_parse_args__fpa_i to fz_parse_args__fpa_i + 1
            else if fz_parse_args__fpa_name is "--input" or fz_parse_args__fpa_name is "-i" then
                set fz_parse_args__fpa_take to fz_take_value(fz_parse_args__fpa_arguments, fz_parse_args__fpa_i, fz_parse_args__fpa_inline, fz_parse_args__fpa_name)
                if fz_parse_args__fpa_take.error is not nothing then
                    set fz_parse_args__fpa_options.error to fz_parse_args__fpa_take.error
                    give back fz_parse_args__fpa_options
                end
                set fz_parse_args__fpa_options.input to fz_parse_args__fpa_take.value
                set fz_parse_args__fpa_i to fz_parse_args__fpa_take.next
            else if fz_parse_args__fpa_name is "--query" or fz_parse_args__fpa_name is "-q" then
                set fz_parse_args__fpa_take to fz_take_value(fz_parse_args__fpa_arguments, fz_parse_args__fpa_i, fz_parse_args__fpa_inline, fz_parse_args__fpa_name)
                if fz_parse_args__fpa_take.error is not nothing then
                    set fz_parse_args__fpa_options.error to fz_parse_args__fpa_take.error
                    give back fz_parse_args__fpa_options
                end
                set fz_parse_args__fpa_options.query to fz_parse_args__fpa_take.value
                set fz_parse_args__fpa_i to fz_parse_args__fpa_take.next
            else if fz_parse_args__fpa_name is "--filter" or fz_parse_args__fpa_name is "-f" then
                set fz_parse_args__fpa_take to fz_take_value(fz_parse_args__fpa_arguments, fz_parse_args__fpa_i, fz_parse_args__fpa_inline, fz_parse_args__fpa_name)
                if fz_parse_args__fpa_take.error is not nothing then
                    set fz_parse_args__fpa_options.error to fz_parse_args__fpa_take.error
                    give back fz_parse_args__fpa_options
                end
                set fz_parse_args__fpa_options.filter to fz_parse_args__fpa_take.value
                set fz_parse_args__fpa_i to fz_parse_args__fpa_take.next
            else if fz_parse_args__fpa_name is "--bind" or fz_parse_args__fpa_name is "-b" then
                set fz_parse_args__fpa_take to fz_take_value(fz_parse_args__fpa_arguments, fz_parse_args__fpa_i, fz_parse_args__fpa_inline, fz_parse_args__fpa_name)
                if fz_parse_args__fpa_take.error is not nothing then
                    set fz_parse_args__fpa_options.error to fz_parse_args__fpa_take.error
                    give back fz_parse_args__fpa_options
                end
                set fz_parse_args__fpa_options.bind to push(fz_parse_args__fpa_options.bind, fz_parse_args__fpa_take.value)
                set fz_parse_args__fpa_i to fz_parse_args__fpa_take.next
            else if fz_parse_args__fpa_name is "--multi" or fz_parse_args__fpa_name is "-m" then
                set fz_parse_args__fpa_options.multi to yes
                set fz_parse_args__fpa_i to fz_parse_args__fpa_i + 1
            else if fz_parse_args__fpa_name is "--no-multi" then
                set fz_parse_args__fpa_options.multi to no
                set fz_parse_args__fpa_i to fz_parse_args__fpa_i + 1
            else if fz_parse_args__fpa_name is "--preview" then
                set fz_parse_args__fpa_options.preview to yes
                set fz_parse_args__fpa_i to fz_parse_args__fpa_i + 1
            else if fz_parse_args__fpa_name is "--no-preview" then
                set fz_parse_args__fpa_options.preview to no
                set fz_parse_args__fpa_i to fz_parse_args__fpa_i + 1
            else if fz_parse_args__fpa_name is "--preview-lines" then
                set fz_parse_args__fpa_take to fz_take_value(fz_parse_args__fpa_arguments, fz_parse_args__fpa_i, fz_parse_args__fpa_inline, fz_parse_args__fpa_name)
                if fz_parse_args__fpa_take.error is not nothing then
                    set fz_parse_args__fpa_options.error to fz_parse_args__fpa_take.error
                    give back fz_parse_args__fpa_options
                end
                set fz_parse_args__fpa_number to fz_parse_uint(fz_parse_args__fpa_take.value)
                if fz_parse_args__fpa_number is nothing then
                    set fz_parse_args__fpa_options.error to fz_parse_args__fpa_name + " needs a non-negative number."
                    give back fz_parse_args__fpa_options
                end
                if fz_parse_args__fpa_number > FZ_MAX_LAYOUT_NUMBER then
                    set fz_parse_args__fpa_options.error to fz_parse_args__fpa_name + " must be at most " + to_text(FZ_MAX_LAYOUT_NUMBER) + "."
                    give back fz_parse_args__fpa_options
                end
                set fz_parse_args__fpa_options.preview_lines to fz_parse_args__fpa_number
                set fz_parse_args__fpa_i to fz_parse_args__fpa_take.next
            else if fz_parse_args__fpa_name is "--preview-offset" then
                set fz_parse_args__fpa_take to fz_take_value(fz_parse_args__fpa_arguments, fz_parse_args__fpa_i, fz_parse_args__fpa_inline, fz_parse_args__fpa_name)
                if fz_parse_args__fpa_take.error is not nothing then
                    set fz_parse_args__fpa_options.error to fz_parse_args__fpa_take.error
                    give back fz_parse_args__fpa_options
                end
                set fz_parse_args__fpa_number to fz_parse_uint(fz_parse_args__fpa_take.value)
                if fz_parse_args__fpa_number is nothing then
                    set fz_parse_args__fpa_options.error to fz_parse_args__fpa_name + " needs a non-negative number."
                    give back fz_parse_args__fpa_options
                end
                set fz_parse_args__fpa_options.preview_offset to fz_parse_args__fpa_number
                set fz_parse_args__fpa_i to fz_parse_args__fpa_take.next
            else if fz_parse_args__fpa_name is "--header" then
                set fz_parse_args__fpa_take to fz_take_value(fz_parse_args__fpa_arguments, fz_parse_args__fpa_i, fz_parse_args__fpa_inline, fz_parse_args__fpa_name)
                if fz_parse_args__fpa_take.error is not nothing then
                    set fz_parse_args__fpa_options.error to fz_parse_args__fpa_take.error
                    give back fz_parse_args__fpa_options
                end
                set fz_parse_args__fpa_options.header to fz_parse_args__fpa_take.value
                set fz_parse_args__fpa_i to fz_parse_args__fpa_take.next
            else if fz_parse_args__fpa_name is "--prompt" then
                set fz_parse_args__fpa_take to fz_take_value(fz_parse_args__fpa_arguments, fz_parse_args__fpa_i, fz_parse_args__fpa_inline, fz_parse_args__fpa_name)
                if fz_parse_args__fpa_take.error is not nothing then
                    set fz_parse_args__fpa_options.error to fz_parse_args__fpa_take.error
                    give back fz_parse_args__fpa_options
                end
                set fz_parse_args__fpa_options.prompt to fz_parse_args__fpa_take.value
                set fz_parse_args__fpa_i to fz_parse_args__fpa_take.next
            else if fz_parse_args__fpa_name is "--width" then
                set fz_parse_args__fpa_take to fz_take_value(fz_parse_args__fpa_arguments, fz_parse_args__fpa_i, fz_parse_args__fpa_inline, fz_parse_args__fpa_name)
                if fz_parse_args__fpa_take.error is not nothing then
                    set fz_parse_args__fpa_options.error to fz_parse_args__fpa_take.error
                    give back fz_parse_args__fpa_options
                end
                set fz_parse_args__fpa_number to fz_parse_uint(fz_parse_args__fpa_take.value)
                if fz_parse_args__fpa_number is nothing then
                    set fz_parse_args__fpa_options.error to fz_parse_args__fpa_name + " needs a number of at least 20."
                    give back fz_parse_args__fpa_options
                end
                if fz_parse_args__fpa_number < 20 then
                    set fz_parse_args__fpa_options.error to fz_parse_args__fpa_name + " needs a number of at least 20."
                    give back fz_parse_args__fpa_options
                end
                if fz_parse_args__fpa_number > FZ_MAX_LAYOUT_NUMBER then
                    set fz_parse_args__fpa_options.error to fz_parse_args__fpa_name + " must be at most " + to_text(FZ_MAX_LAYOUT_NUMBER) + "."
                    give back fz_parse_args__fpa_options
                end
                set fz_parse_args__fpa_options.width to fz_parse_args__fpa_number
                set fz_parse_args__fpa_i to fz_parse_args__fpa_take.next
            else if fz_parse_args__fpa_name is "--height" then
                set fz_parse_args__fpa_take to fz_take_value(fz_parse_args__fpa_arguments, fz_parse_args__fpa_i, fz_parse_args__fpa_inline, fz_parse_args__fpa_name)
                if fz_parse_args__fpa_take.error is not nothing then
                    set fz_parse_args__fpa_options.error to fz_parse_args__fpa_take.error
                    give back fz_parse_args__fpa_options
                end
                set fz_parse_args__fpa_number to fz_parse_uint(fz_parse_args__fpa_take.value)
                if fz_parse_args__fpa_number is nothing then
                    set fz_parse_args__fpa_options.error to fz_parse_args__fpa_name + " needs a number of at least 5."
                    give back fz_parse_args__fpa_options
                end
                if fz_parse_args__fpa_number < 5 then
                    set fz_parse_args__fpa_options.error to fz_parse_args__fpa_name + " needs a number of at least 5."
                    give back fz_parse_args__fpa_options
                end
                if fz_parse_args__fpa_number > FZ_MAX_LAYOUT_NUMBER then
                    set fz_parse_args__fpa_options.error to fz_parse_args__fpa_name + " must be at most " + to_text(FZ_MAX_LAYOUT_NUMBER) + "."
                    give back fz_parse_args__fpa_options
                end
                set fz_parse_args__fpa_options.height to fz_parse_args__fpa_number
                set fz_parse_args__fpa_i to fz_parse_args__fpa_take.next
            else if fz_parse_args__fpa_name is "--color" then
                set fz_parse_args__fpa_options.color to yes
                set fz_parse_args__fpa_i to fz_parse_args__fpa_i + 1
            else if fz_parse_args__fpa_name is "--no-color" then
                set fz_parse_args__fpa_options.color to no
                set fz_parse_args__fpa_i to fz_parse_args__fpa_i + 1
            else if fz_parse_args__fpa_name is "--print-query" then
                set fz_parse_args__fpa_options.print_query to yes
                set fz_parse_args__fpa_i to fz_parse_args__fpa_i + 1
            else if fz_parse_args__fpa_name is "--print0" then
                set fz_parse_args__fpa_options.print0 to yes
                set fz_parse_args__fpa_i to fz_parse_args__fpa_i + 1
            else if fz_parse_args__fpa_name is "--select-all" then
                set fz_parse_args__fpa_options.select_all to yes
                set fz_parse_args__fpa_i to fz_parse_args__fpa_i + 1
            else if fz_parse_args__fpa_name is "--output" or fz_parse_args__fpa_name is "-o" then
                set fz_parse_args__fpa_take to fz_take_value(fz_parse_args__fpa_arguments, fz_parse_args__fpa_i, fz_parse_args__fpa_inline, fz_parse_args__fpa_name)
                if fz_parse_args__fpa_take.error is not nothing then
                    set fz_parse_args__fpa_options.error to fz_parse_args__fpa_take.error
                    give back fz_parse_args__fpa_options
                end
                set fz_parse_args__fpa_options.output_file to fz_parse_args__fpa_take.value
                set fz_parse_args__fpa_i to fz_parse_args__fpa_take.next
            else if text.starts_with(fz_parse_args__fpa_name, "-") then
                set fz_parse_args__fpa_options.error to "Unknown option: " + fz_parse_args__fpa_name
                give back fz_parse_args__fpa_options
            else
                set fz_parse_args__fpa_options.files to push(fz_parse_args__fpa_options.files, fz_parse_args__fpa_arg)
                set fz_parse_args__fpa_i to fz_parse_args__fpa_i + 1
            end
        end
    end
    give back fz_parse_args__fpa_options
end
to fz_uses_stdin(fz_uses_stdin__fus_options)
    if fz_uses_stdin__fus_options.input is "-" then
        give back yes
    end
    for each fz_uses_stdin__fus_file in fz_uses_stdin__fus_options.files
        if fz_uses_stdin__fus_file is "-" then
            give back yes
        end
    end
    give back no
end
to fz_load_candidates(fz_load_candidates__flc_options)
    set fz_load_candidates__flc_paths to []
    if fz_load_candidates__flc_options.input is not "" then
        set fz_load_candidates__flc_paths to push(fz_load_candidates__flc_paths, fz_load_candidates__flc_options.input)
    end
    for each fz_load_candidates__flc_file in fz_load_candidates__flc_options.files
        set fz_load_candidates__flc_paths to push(fz_load_candidates__flc_paths, fz_load_candidates__flc_file)
    end
    if length(fz_load_candidates__flc_paths) is 0 then
        give back {ok: no, candidates: [], message: "No input file given. Use --input FILE, --input -, or --help."}
    end
    set fz_load_candidates__flc_stdin to fz_get_field(fz_load_candidates__flc_options, "stdin_text", nothing)
    set fz_load_candidates__flc_candidates to []
    for each fz_load_candidates__flc_path in fz_load_candidates__flc_paths
        set fz_load_candidates__flc_lines to []
        if fz_load_candidates__flc_path is "-" and fz_load_candidates__flc_stdin is not nothing then
            set fz_load_candidates__flc_lines to fz_split_text_lines(fz_load_candidates__flc_stdin)
        else
            set fz_load_candidates__flc_read_path to fz_load_candidates__flc_path
            if fz_load_candidates__flc_path is "-" then
                set fz_load_candidates__flc_read_path to "/dev/stdin"
            end
            try
                set fz_load_candidates__flc_lines to fz_read_lines(fz_load_candidates__flc_read_path)
            catch fz_load_candidates__flc_error
                give back {ok: no, candidates: [], message: "Cannot read " + fz_load_candidates__flc_path + ": " + to_text(fz_load_candidates__flc_error)}
            end
        end
        for each fz_load_candidates__flc_line in fz_load_candidates__flc_lines
            set fz_load_candidates__flc_candidates to push(fz_load_candidates__flc_candidates, fz_load_candidates__flc_line)
        end
    end
    give back {ok: yes, candidates: fz_load_candidates__flc_candidates, message: ""}
end
to fz_filter_output(fz_filter_output__ffo_candidates, fz_filter_output__ffo_query, fz_filter_output__ffo_print_query, fz_filter_output__ffo_print0)
    set fz_filter_output__ffo_results to fz_filter(fz_filter_output__ffo_candidates, fz_filter_output__ffo_query)
    set fz_filter_output__ffo_items to []
    for each fz_filter_output__ffo_result in fz_filter_output__ffo_results
        set fz_filter_output__ffo_items to push(fz_filter_output__ffo_items, fz_filter_output__ffo_result.item)
    end
    set fz_filter_output__ffo_lines to []
    if fz_filter_output__ffo_print_query is yes then
        set fz_filter_output__ffo_lines to push(fz_filter_output__ffo_lines, fz_filter_output__ffo_query)
    end
    for each fz_filter_output__ffo_item in fz_filter_output__ffo_items
        set fz_filter_output__ffo_lines to push(fz_filter_output__ffo_lines, fz_filter_output__ffo_item)
    end
    set fz_filter_output__ffo_separator to "\n"
    if fz_filter_output__ffo_print0 is yes then
        set fz_filter_output__ffo_separator to FZ_NUL
    end
    give back {ok: yes, output: text.join(fz_filter_output__ffo_lines, fz_filter_output__ffo_separator), count: length(fz_filter_output__ffo_items), items: fz_filter_output__ffo_items}
end
to fz_usage()
    set fz_usage__fzu_lines to [FZ_APP_NAME + " " + FZ_APP_VERSION + " - interactive fuzzy finder with preview, multi-select and shell key bindings", "", "Usage:", "  rb run src/app-fzf.rb [options] --input FILE", "  rb run src/app-fzf.rb --filter QUERY --input FILE", "  find . -type f | rb run src/app-fzf.rb --filter QUERY --input -", "", "Options:", "  -i, --input FILE       read candidates from FILE, or - for stdin in --filter mode; positional files also work", "  -q, --query TEXT       start with an initial query", "  -f, --filter TEXT      print matches without opening the TUI", "  -b, --bind SPEC        add a key binding (repeatable)", "  -m, --multi            allow multiple selections (default)", "      --no-multi         replace the selection on each toggle", "      --preview          show the preview pane (default)", "      --no-preview       hide the preview pane", "      --preview-lines N  number of preview lines (default 12)", "      --preview-offset N start the preview at line N", "      --header TEXT      header shown above the query", "      --prompt TEXT      prompt prefix (default \"> \")", "      --width N          fixed TUI width (minimum 20)", "      --height N         fixed TUI height (minimum 5)", "      --color            highlight matched characters with ANSI color", "      --print-query      print the query before the selection", "      --print0           separate output items with NUL", "      --select-all       start with every match selected", "  -o, --output FILE      write the result to FILE", "  -h, --help             show this help", "  -v, --version          show the version", "", "Keys:", "  enter accept, tab toggle, ctrl-a select all, ctrl-d clear", "  j/k or ctrl-n/ctrl-p move, ctrl-u clear query, ctrl-w delete word", "  ctrl-r cycle sort, ctrl-/ toggle preview, ctrl-e/y scroll preview", "  ? help, q quit", "", "Binding syntax:", "  --bind 'ctrl-y:execute(echo " + fz_ph("+") + ")'", "  placeholders: " + fz_ph("") + " " + fz_ph("r") + " " + fz_ph("+") + " " + fz_ph("+r") + " " + fz_ph("q") + " " + fz_ph("qr") + " " + fz_ph("n") + " " + fz_ph("index") + " " + fz_ph("0") + " " + fz_ph("1") + ".." + fz_ph("9"), "", "Examples:", "  rb run src/app-fzf.rb --input files.txt --preview-lines 20", "  rb run src/app-fzf.rb --filter 'error !debug' --input app.log", "  rb run src/app-fzf.rb --input files.txt --bind 'ctrl-o:execute(code " + fz_ph("") + ")'"]
    give back text.join(fz_usage__fzu_lines, "\n")
end
to fz_version_text(fz_version_text__fvt_value)
    give back FZ_APP_NAME + " " + FZ_APP_VERSION
end
to fz_persist_output(fz_persist_output__fpo_state, fz_persist_output__fpo_options)
    set fz_persist_output__fpo_output to fz_final_output(fz_persist_output__fpo_state)
    set fz_persist_output__fpo_file to fz_persist_output__fpo_options.output_file
    if fz_persist_output__fpo_file is "" then
        give back {ok: yes, output: fz_persist_output__fpo_output, message: fz_persist_output__fpo_state.message, wrote: no}
    end
    if fz_persist_output__fpo_state.action is "abort" or fz_persist_output__fpo_state.action is "" then
        give back {ok: yes, output: fz_persist_output__fpo_output, message: fz_persist_output__fpo_state.message, wrote: no}
    end
    try
        files.write(fz_persist_output__fpo_file, fz_persist_output__fpo_output)
    catch fz_persist_output__fpo_error
        give back {ok: no, output: fz_persist_output__fpo_output, message: "Cannot write " + fz_persist_output__fpo_file + ": " + to_text(fz_persist_output__fpo_error), wrote: no}
    end
    give back {ok: yes, output: fz_persist_output__fpo_output, message: fz_persist_output__fpo_state.message, wrote: yes}
end
to fz_interactive_loop(fz_interactive_loop__fil_state, fz_interactive_loop__fil_options)
    set fz_interactive_loop__fil_current to fz_interactive_loop__fil_state
    while fz_interactive_loop__fil_current.running is yes
        say fz_ansi_clear(fz_interactive_loop__fil_current)
        say fz_render(fz_interactive_loop__fil_current)
        print fz_interactive_loop__fil_current.prompt
        set fz_interactive_loop__fil_key to ""
        try
            set fz_interactive_loop__fil_key to input()
        catch fz_interactive_loop__fil_error
            set fz_interactive_loop__fil_key to "esc"
        end
        set fz_interactive_loop__fil_current to fz_apply_key(fz_interactive_loop__fil_current, fz_interactive_loop__fil_key)
    end
    set fz_interactive_loop__fil_persisted to fz_persist_output(fz_interactive_loop__fil_current, fz_interactive_loop__fil_options)
    give back {ok: fz_interactive_loop__fil_persisted.ok, output: fz_interactive_loop__fil_persisted.output, message: fz_interactive_loop__fil_persisted.message}
end
to fz_run(fz_run__frn_arguments)
    set fz_run__frn_options to fz_parse_args(fz_run__frn_arguments)
    if fz_run__frn_options.error is not nothing then
        give back {ok: no, output: "", message: fz_run__frn_options.error}
    end
    if fz_run__frn_options.help is yes then
        give back {ok: yes, output: fz_usage(), message: ""}
    end
    if fz_run__frn_options.version is yes then
        give back {ok: yes, output: fz_version_text(""), message: ""}
    end
    set fz_run__frn_parsed_bindings to fz_parse_bindings(fz_run__frn_options.bind)
    if length(fz_run__frn_parsed_bindings.errors) > 0 then
        give back {ok: no, output: "", message: text.join(fz_run__frn_parsed_bindings.errors, "; ")}
    end
    if fz_run__frn_options.filter is not nothing then
        set fz_run__frn_loaded to fz_load_candidates(fz_run__frn_options)
        if fz_run__frn_loaded.ok is no then
            give back {ok: no, output: "", message: fz_run__frn_loaded.message}
        end
        set fz_run__frn_filtered to fz_filter_output(fz_run__frn_loaded.candidates, fz_run__frn_options.filter, fz_run__frn_options.print_query, fz_run__frn_options.print0)
        if fz_run__frn_options.output_file is not "" then
            try
                files.write(fz_run__frn_options.output_file, fz_run__frn_filtered.output)
            catch fz_run__frn_write_error
                give back {ok: no, output: "", message: "Cannot write " + fz_run__frn_options.output_file + ": " + to_text(fz_run__frn_write_error)}
            end
        end
        give back {ok: yes, output: fz_run__frn_filtered.output, message: ""}
    end
    if fz_uses_stdin(fz_run__frn_options) then
        give back {ok: no, output: "", message: "Interactive mode cannot read candidates from stdin. Use --filter QUERY --input - or save the candidates to a file first (FZF-006)."}
    end
    set fz_run__frn_loaded to fz_load_candidates(fz_run__frn_options)
    if fz_run__frn_loaded.ok is no then
        give back {ok: no, output: "", message: fz_run__frn_loaded.message}
    end
    set fz_run__frn_state to fz_initial_state(fz_run__frn_loaded.candidates, fz_run__frn_options, fz_run__frn_parsed_bindings.bindings)
    if fz_run__frn_options.query is not "" then
        set fz_run__frn_state to fz_set_query(fz_run__frn_state, fz_run__frn_options.query)
        set fz_run__frn_state.preview_offset to fz_run__frn_options.preview_offset
    end
    if fz_run__frn_options.select_all is yes then
        set fz_run__frn_state to fz_select_all(fz_run__frn_state)
    end
    give back fz_interactive_loop(fz_run__frn_state, fz_run__frn_options)
end
to fz_main(fz_main__fmn_arguments)
    set fz_main__fmn_result to fz_run(fz_main__fmn_arguments)
    if fz_main__fmn_result.ok is yes then
        if fz_main__fmn_result.output is not "" then
            if text.contains(fz_main__fmn_result.output, FZ_NUL) then
                print fz_main__fmn_result.output
            else
                say fz_main__fmn_result.output
            end
        end
    else
        console.error("Error: " + fz_main__fmn_result.message)
    end
end
