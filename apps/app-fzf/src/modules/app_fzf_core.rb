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
constant FZ_BOUNDARY_TEXT to "/\\_-.: ,()[]"
constant FZ_LBRACE to bytes.text([123])
constant FZ_RBRACE to bytes.text([125])
constant FZ_ESC to bytes.text([27])
constant FZ_NUL to bytes.text([0])
constant FZ_DEFAULT_HISTORY_LIMIT to 1000
constant FZ_MAX_WORKERS to 64
constant FZ_BACKUP_SUFFIX to ".bak"
constant FZ_TEMP_SUFFIX to ".tmp"
constant FZ_MAX_HISTORY_LINE_BYTES to 65536
constant FZ_MAX_HISTORY_FILE_LINES to 100000
constant FZ_MAX_INPUT_BYTES_LIMIT to 1000000000000
constant FZ_LAZY_THRESHOLD to 2000
constant FZ_LAZY_OVERSCAN to 8
constant FZ_LAZY_PARTIAL_LIMIT to 256
constant FZ_WALK_DEFAULT_DEPTH to 64
constant FZ_WALK_MAX_ENTRIES to 500000
constant FZ_DEFAULT_DEBOUNCE_MS to 30
constant FZ_RAW_POLL_SLEEP_SECONDS to 0.02
constant FZ_RAW_DRAIN_LIMIT to 64
constant FZ_DEFAULT_CANDIDATE_LIMIT to 0
constant FZ_DEFAULT_REDRAW_MS to 30
constant FZ_STREAM_PREVIEW_PENDING to "(preview pending)"
constant FZ_STREAM_PREVIEW_EMPTY to "(no preview output)"
constant FZ_STREAM_PREVIEW_INTERRUPTED to "(preview interrupted)"
to fz_ph(fz_ph__ph_name)
    give back FZ_LBRACE + fz_ph__ph_name + FZ_RBRACE
end
to fz_text_value(fz_text_value__value)
    if fz_text_value__value is nothing then
        give back ""
    end
    give back to_text(fz_text_value__value)
end
to fz_char_at(fz_char_at__fca_text, fz_char_at__fca_index)
    set fz_char_at__fca_text to fz_text_value(fz_char_at__fca_text)
    if fz_char_at__fca_index < 0 then
        give back ""
    end
    if fz_char_at__fca_index >= length(fz_char_at__fca_text) then
        give back ""
    end
    give back text.slice(fz_char_at__fca_text, fz_char_at__fca_index, 1)
end
to fz_repeat(fz_repeat__frp_text, fz_repeat__frp_count)
    set fz_repeat__frp_text to fz_text_value(fz_repeat__frp_text)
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
to fz_wrap_index(fz_wrap_index__fwi_value, fz_wrap_index__fwi_count)
    if fz_wrap_index__fwi_count <= 0 then
        give back 0
    end
    set fz_wrap_index__fwi_out to fz_wrap_index__fwi_value
    while fz_wrap_index__fwi_out < 0
        set fz_wrap_index__fwi_out to fz_wrap_index__fwi_out + fz_wrap_index__fwi_count
    end
    while fz_wrap_index__fwi_out >= fz_wrap_index__fwi_count
        set fz_wrap_index__fwi_out to fz_wrap_index__fwi_out - fz_wrap_index__fwi_count
    end
    give back fz_wrap_index__fwi_out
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
    if is_list(fz_list_has__flh_values) is no then
        give back no
    end
    for each fz_list_has__flh_item in fz_list_has__flh_values
        if fz_list_has__flh_item is fz_list_has__flh_value then
            give back yes
        end
    end
    give back no
end
to fz_unique_values(fz_unique_values__fuv_values)
    set fz_unique_values__fuv_out to []
    if is_list(fz_unique_values__fuv_values) is no then
        give back fz_unique_values__fuv_out
    end
    for each fz_unique_values__fuv_value in fz_unique_values__fuv_values
        if fz_list_has(fz_unique_values__fuv_out, fz_unique_values__fuv_value) is no then
            set fz_unique_values__fuv_out to push(fz_unique_values__fuv_out, fz_unique_values__fuv_value)
        end
    end
    give back fz_unique_values__fuv_out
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
    set fz_has_upper__fhu_text to fz_text_value(fz_has_upper__fhu_text)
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
to fz_slice(fz_slice__fsl_values, fz_slice__fsl_start, fz_slice__fsl_count)
    set fz_slice__fsl_out to []
    set fz_slice__fsl_start to fz_max(0, fz_slice__fsl_start)
    set fz_slice__fsl_count to fz_max(0, fz_slice__fsl_count)
    set fz_slice__fsl_i to fz_slice__fsl_start
    set fz_slice__fsl_end to fz_min(length(fz_slice__fsl_values), fz_slice__fsl_start + fz_slice__fsl_count)
    while fz_slice__fsl_i < fz_slice__fsl_end
        set fz_slice__fsl_out to push(fz_slice__fsl_out, fz_slice__fsl_values[fz_slice__fsl_i])
        set fz_slice__fsl_i to fz_slice__fsl_i + 1
    end
    give back fz_slice__fsl_out
end
to fz_reverse_values(fz_reverse_values__frv_values)
    set fz_reverse_values__frv_out to []
    if is_list(fz_reverse_values__frv_values) is no then
        give back fz_reverse_values__frv_out
    end
    for each fz_reverse_values__frv_value in fz_reverse_values__frv_values
        set fz_reverse_values__frv_out to fz_prepend(fz_reverse_values__frv_out, fz_reverse_values__frv_value)
    end
    give back fz_reverse_values__frv_out
end
to fz_is_boundary_char(fz_is_boundary_char__fbc_char)
    set fz_is_boundary_char__fbc_char to fz_text_value(fz_is_boundary_char__fbc_char)
    if fz_is_boundary_char__fbc_char is "" then
        give back no
    end
    give back text.contains(FZ_BOUNDARY_TEXT, fz_is_boundary_char__fbc_char)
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
to fz_has_field(fz_has_field__hfl_record, fz_has_field__hfl_name)
    if is_record(fz_has_field__hfl_record) is no then
        give back no
    end
    for each fz_has_field__hfl_key in keys(fz_has_field__hfl_record)
        if fz_has_field__hfl_key is fz_has_field__hfl_name then
            give back yes
        end
    end
    give back no
end
to fz_case_sensitive(fz_case_sensitive__fcs_text, fz_case_sensitive__fcs_options)
    set fz_case_sensitive__fcs_text to fz_text_value(fz_case_sensitive__fcs_text)
    set fz_case_sensitive__fcs_mode to fz_get_field(fz_case_sensitive__fcs_options, "case_mode", "smart")
    if fz_case_sensitive__fcs_mode is "sensitive" then
        give back yes
    end
    if fz_case_sensitive__fcs_mode is "insensitive" then
        give back no
    end
    give back fz_has_upper(fz_case_sensitive__fcs_text)
end
to fz_effective_total(fz_effective_total__fet_total, fz_effective_total__fet_options)
    set fz_effective_total__fet_limit to fz_get_field(fz_effective_total__fet_options, "max_results", 0)
    if fz_effective_total__fet_limit > 0 and fz_effective_total__fet_limit < fz_effective_total__fet_total then
        give back fz_effective_total__fet_limit
    end
    give back fz_effective_total__fet_total
end
to fz_should_lazy(fz_should_lazy__fsl_candidates, fz_should_lazy__fsl_options, fz_should_lazy__fsl_query, fz_should_lazy__fsl_sort_mode)
    if fz_should_lazy__fsl_query is not "" then
        give back no
    end
    if length(fz_should_lazy__fsl_candidates) <= FZ_LAZY_THRESHOLD then
        give back no
    end
    if fz_should_lazy__fsl_sort_mode is "reverse" then
        give back no
    end
    if fz_get_field(fz_should_lazy__fsl_options, "select_all", no) is yes then
        give back no
    end
    give back yes
end
to fz_make_result_range(fz_make_result_range__fmrr_candidates, fz_make_result_range__fmrr_start, fz_make_result_range__fmrr_count)
    set fz_make_result_range__fmrr_out to []
    set fz_make_result_range__fmrr_start to fz_max(0, fz_make_result_range__fmrr_start)
    set fz_make_result_range__fmrr_count to fz_max(0, fz_make_result_range__fmrr_count)
    set fz_make_result_range__fmrr_i to fz_make_result_range__fmrr_start
    set fz_make_result_range__fmrr_end to fz_min(length(fz_make_result_range__fmrr_candidates), fz_make_result_range__fmrr_start + fz_make_result_range__fmrr_count)
    while fz_make_result_range__fmrr_i < fz_make_result_range__fmrr_end
        set fz_make_result_range__fmrr_item to fz_make_result_range__fmrr_candidates[fz_make_result_range__fmrr_i]
        set fz_make_result_range__fmrr_out to push(fz_make_result_range__fmrr_out, {item: fz_make_result_range__fmrr_item, score: 0, positions: [], index: fz_make_result_range__fmrr_i, length: length(to_text(fz_make_result_range__fmrr_item))})
        set fz_make_result_range__fmrr_i to fz_make_result_range__fmrr_i + 1
    end
    give back fz_make_result_range__fmrr_out
end
to fz_lazy_state(fz_lazy_state__fls_state)
    give back fz_get_field(fz_lazy_state__fls_state, "lazy", no)
end
to fz_matched_count(fz_matched_count__fmc_state)
    set fz_matched_count__fmc_matched to fz_get_field(fz_matched_count__fmc_state, "matched", 0)
    if fz_matched_count__fmc_matched > 0 then
        give back fz_matched_count__fmc_matched
    end
    give back length(fz_matched_count__fmc_state.filtered)
end
to fz_materialize_all(fz_materialize_all__fma_state)
    if fz_lazy_state(fz_materialize_all__fma_state) is no then
        give back fz_materialize_all__fma_state
    end
    set fz_materialize_all__fma_total to fz_matched_count(fz_materialize_all__fma_state)
    set fz_materialize_all__fma_source to fz_materialize_all__fma_state.candidates
    if fz_materialize_all__fma_total < length(fz_materialize_all__fma_source) then
        set fz_materialize_all__fma_source to fz_slice(fz_materialize_all__fma_source, 0, fz_materialize_all__fma_total)
    end
    set fz_materialize_all__fma_state.filtered to map(enumerate(fz_materialize_all__fma_source), to(fz_materialize_all__fma_pair) give back {item: fz_materialize_all__fma_pair[1], score: 0, positions: [], index: fz_materialize_all__fma_pair[0], length: length(to_text(fz_materialize_all__fma_pair[1]))} end)
    set fz_materialize_all__fma_state.lazy to no
    give back fz_materialize_all__fma_state
end
to fz_materialize_through(fz_materialize_through__fmt_state, fz_materialize_through__fmt_needed)
    if fz_lazy_state(fz_materialize_through__fmt_state) is no then
        give back fz_materialize_through__fmt_state
    end
    set fz_materialize_through__fmt_needed to fz_min(fz_materialize_through__fmt_needed, fz_matched_count(fz_materialize_through__fmt_state))
    if fz_materialize_through__fmt_needed <= length(fz_materialize_through__fmt_state.filtered) then
        give back fz_materialize_through__fmt_state
    end
    set fz_materialize_through__fmt_extra_count to fz_materialize_through__fmt_needed - length(fz_materialize_through__fmt_state.filtered)
    if fz_materialize_through__fmt_extra_count > FZ_LAZY_PARTIAL_LIMIT then
        give back fz_materialize_all(fz_materialize_through__fmt_state)
    end
    set fz_materialize_through__fmt_extra to fz_make_result_range(fz_materialize_through__fmt_state.candidates, length(fz_materialize_through__fmt_state.filtered), fz_materialize_through__fmt_extra_count)
    if length(fz_materialize_through__fmt_extra) > 0 then
        set fz_materialize_through__fmt_state.filtered to chain(fz_materialize_through__fmt_state.filtered, fz_materialize_through__fmt_extra)
    end
    give back fz_materialize_through__fmt_state
end

to fz_page_size(fz_page_size__fps_height)
    set fz_page_size__fps_size to fz_page_size__fps_height - 3
    if fz_page_size__fps_size < 1 then
        set fz_page_size__fps_size to 1
    end
    give back fz_page_size__fps_size
end
// ---- Fuzzy matching ------------------------------------------------------
// Scores a subsequence match with boundary, first-character, consecutive and
// gap bonuses.  Returns the best positions so callers can highlight them.
to fz_fuzzy_match_options(fz_fuzzy_match__ffm_query, fz_fuzzy_match__ffm_candidate, fz_fuzzy_match__ffm_options)
    set fz_fuzzy_match__ffm_qtext to to_text(fz_fuzzy_match__ffm_query)
    set fz_fuzzy_match__ffm_ctext to to_text(fz_fuzzy_match__ffm_candidate)
    if fz_fuzzy_match__ffm_qtext is "" then
        give back {matched: yes, score: 0, positions: [], span: 0}
    end
    if fz_fuzzy_match__ffm_ctext is "" then
        give back {matched: no, score: 0, positions: [], span: 0}
    end
    set fz_fuzzy_match__ffm_sensitive to fz_case_sensitive(fz_fuzzy_match__ffm_qtext, fz_fuzzy_match__ffm_options)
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
    set fz_fuzzy_match__ffm_score to 0
    set fz_fuzzy_match__ffm_positions to []
    set fz_fuzzy_match__ffm_prev to -1
    set fz_fuzzy_match__ffm_qi to 0
    set fz_fuzzy_match__ffm_p to 0
    while fz_fuzzy_match__ffm_qi < fz_fuzzy_match__ffm_m and fz_fuzzy_match__ffm_p < fz_fuzzy_match__ffm_n
        if fz_char_at(fz_fuzzy_match__ffm_c, fz_fuzzy_match__ffm_p) is fz_char_at(fz_fuzzy_match__ffm_q, fz_fuzzy_match__ffm_qi) then
            set fz_fuzzy_match__ffm_bonus to 0
            if fz_is_boundary(fz_fuzzy_match__ffm_ctext, fz_fuzzy_match__ffm_p) then
                set fz_fuzzy_match__ffm_bonus to fz_fuzzy_match__ffm_bonus + FZ_BOUNDARY_SCORE
            end
            if fz_fuzzy_match__ffm_p is 0 then
                set fz_fuzzy_match__ffm_bonus to fz_fuzzy_match__ffm_bonus + FZ_FIRST_SCORE
            end
            if fz_fuzzy_match__ffm_prev >= 0 then
                if fz_fuzzy_match__ffm_p is fz_fuzzy_match__ffm_prev + 1 then
                    set fz_fuzzy_match__ffm_bonus to fz_fuzzy_match__ffm_bonus + FZ_CONSECUTIVE_SCORE
                else
                    set fz_fuzzy_match__ffm_score to fz_fuzzy_match__ffm_score - FZ_GAP_PENALTY * (fz_fuzzy_match__ffm_p - fz_fuzzy_match__ffm_prev - 1)
                end
            end
            set fz_fuzzy_match__ffm_score to fz_fuzzy_match__ffm_score + FZ_MATCH_SCORE + fz_fuzzy_match__ffm_bonus
            set fz_fuzzy_match__ffm_positions to push(fz_fuzzy_match__ffm_positions, fz_fuzzy_match__ffm_p)
            set fz_fuzzy_match__ffm_prev to fz_fuzzy_match__ffm_p
            set fz_fuzzy_match__ffm_qi to fz_fuzzy_match__ffm_qi + 1
        end
        set fz_fuzzy_match__ffm_p to fz_fuzzy_match__ffm_p + 1
    end
    if fz_fuzzy_match__ffm_qi < fz_fuzzy_match__ffm_m then
        give back {matched: no, score: 0, positions: [], span: 0}
    end
    set fz_fuzzy_match__ffm_span to fz_fuzzy_match__ffm_positions[length(fz_fuzzy_match__ffm_positions) - 1] - fz_fuzzy_match__ffm_positions[0] + 1
    give back {matched: yes, score: fz_fuzzy_match__ffm_score, positions: fz_fuzzy_match__ffm_positions, span: fz_fuzzy_match__ffm_span}
end
to fz_fuzzy_match(fz_fuzzy_match__ffm_query, fz_fuzzy_match__ffm_candidate)
    give back fz_fuzzy_match_options(fz_fuzzy_match__ffm_query, fz_fuzzy_match__ffm_candidate, {})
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
to fz_term_match_options(fz_term_match__ftm_term, fz_term_match__ftm_candidate, fz_term_match__ftm_options)
    set fz_term_match__ftm_text to fz_term_match__ftm_term.text
    set fz_term_match__ftm_candidate to to_text(fz_term_match__ftm_candidate)
    set fz_term_match__ftm_mode to fz_term_match__ftm_term.mode
    if fz_get_field(fz_term_match__ftm_options, "exact", no) is yes and fz_term_match__ftm_mode is "fuzzy" then
        set fz_term_match__ftm_mode to "exact"
    end
    set fz_term_match__ftm_sensitive to fz_case_sensitive(fz_term_match__ftm_text, fz_term_match__ftm_options)
    set fz_term_match__ftm_needle to fz_term_match__ftm_text
    set fz_term_match__ftm_haystack to fz_term_match__ftm_candidate
    if fz_term_match__ftm_sensitive is no then
        set fz_term_match__ftm_needle to text.lowercase(fz_term_match__ftm_needle)
        set fz_term_match__ftm_haystack to text.lowercase(fz_term_match__ftm_haystack)
    end
    if fz_term_match__ftm_mode is "exact" then
        if fz_term_match__ftm_needle is "" then
            give back {matched: yes, score: 120, positions: [], mode: "exact"}
        end
        set fz_term_match__ftm_index to text.index_of(fz_term_match__ftm_haystack, fz_term_match__ftm_needle)
        if fz_term_match__ftm_index is nothing then
            give back {matched: no, score: 0, positions: [], mode: "exact"}
        end
        give back {matched: yes, score: 120 + length(fz_term_match__ftm_text), positions: fz_range_positions(fz_term_match__ftm_index, length(fz_term_match__ftm_text)), mode: "exact"}
    end
    if fz_term_match__ftm_mode is "prefix" then
        if text.starts_with(fz_term_match__ftm_haystack, fz_term_match__ftm_needle) then
            give back {matched: yes, score: 160 + length(fz_term_match__ftm_text), positions: fz_range_positions(0, length(fz_term_match__ftm_text)), mode: "prefix"}
        end
        give back {matched: no, score: 0, positions: [], mode: "prefix"}
    end
    if fz_term_match__ftm_mode is "suffix" then
        if text.ends_with(fz_term_match__ftm_haystack, fz_term_match__ftm_needle) then
            set fz_term_match__ftm_start to length(fz_term_match__ftm_candidate) - length(fz_term_match__ftm_text)
            give back {matched: yes, score: 160 + length(fz_term_match__ftm_text), positions: fz_range_positions(fz_term_match__ftm_start, length(fz_term_match__ftm_text)), mode: "suffix"}
        end
        give back {matched: no, score: 0, positions: [], mode: "suffix"}
    end
    if fz_term_match__ftm_mode is "equal" then
        if fz_term_match__ftm_haystack is fz_term_match__ftm_needle then
            give back {matched: yes, score: 220 + length(fz_term_match__ftm_text), positions: fz_range_positions(0, length(fz_term_match__ftm_text)), mode: "equal"}
        end
        give back {matched: no, score: 0, positions: [], mode: "equal"}
    end
    set fz_term_match__ftm_result to fz_fuzzy_match_options(fz_term_match__ftm_text, fz_term_match__ftm_candidate, fz_term_match__ftm_options)
    set fz_term_match__ftm_result.mode to "fuzzy"
    give back fz_term_match__ftm_result
end
to fz_term_match(fz_term_match__ftm_term, fz_term_match__ftm_candidate)
    give back fz_term_match_options(fz_term_match__ftm_term, fz_term_match__ftm_candidate, {})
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
    set fz_sort_results__fsr_wrapped to []
    for each fz_sort_results__fsr_result in fz_sort_results__fsr_results
        set fz_sort_results__fsr_wrapped to push(fz_sort_results__fsr_wrapped, {result: fz_sort_results__fsr_result, length: fz_sort_results__fsr_result.length, neg_score: 0 - fz_sort_results__fsr_result.score})
    end
    set fz_sort_results__fsr_wrapped to sort(fz_sort_results__fsr_wrapped, "length")
    set fz_sort_results__fsr_wrapped to sort(fz_sort_results__fsr_wrapped, "neg_score")
    set fz_sort_results__fsr_out to []
    for each fz_sort_results__fsr_entry in fz_sort_results__fsr_wrapped
        set fz_sort_results__fsr_out to push(fz_sort_results__fsr_out, fz_sort_results__fsr_entry.result)
    end
    give back fz_sort_results__fsr_out
end
to fz_sort_by_index(fz_sort_by_index__fsi_results)
    set fz_sort_by_index__fsi_wrapped to []
    for each fz_sort_by_index__fsi_result in fz_sort_by_index__fsi_results
        set fz_sort_by_index__fsi_wrapped to push(fz_sort_by_index__fsi_wrapped, {result: fz_sort_by_index__fsi_result, index: fz_sort_by_index__fsi_result.index})
    end
    set fz_sort_by_index__fsi_wrapped to sort(fz_sort_by_index__fsi_wrapped, "index")
    set fz_sort_by_index__fsi_out to []
    for each fz_sort_by_index__fsi_entry in fz_sort_by_index__fsi_wrapped
        set fz_sort_by_index__fsi_out to push(fz_sort_by_index__fsi_out, fz_sort_by_index__fsi_entry.result)
    end
    give back fz_sort_by_index__fsi_out
end
to fz_reverse_results(fz_reverse_results__frr_results)
    give back reverse(fz_reverse_results__frr_results)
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
to fz_term_match_fast(fz_term_match_fast__ftmf_term, fz_term_match_fast__ftmf_candidate, fz_term_match_fast__ftmf_options)
    set fz_term_match_fast__ftmf_text to to_text(fz_term_match_fast__ftmf_term.text)
    set fz_term_match_fast__ftmf_candidate to to_text(fz_term_match_fast__ftmf_candidate)
    set fz_term_match_fast__ftmf_sensitive to fz_case_sensitive(fz_term_match_fast__ftmf_text, fz_term_match_fast__ftmf_options)
    set fz_term_match_fast__ftmf_needle to fz_term_match_fast__ftmf_text
    set fz_term_match_fast__ftmf_haystack to fz_term_match_fast__ftmf_candidate
    if fz_term_match_fast__ftmf_sensitive is no then
        set fz_term_match_fast__ftmf_needle to text.lowercase(fz_term_match_fast__ftmf_needle)
        set fz_term_match_fast__ftmf_haystack to text.lowercase(fz_term_match_fast__ftmf_haystack)
    end
    set fz_term_match_fast__ftmf_mode to fz_term_match_fast__ftmf_term.mode
    if fz_get_field(fz_term_match_fast__ftmf_options, "exact", no) is yes and fz_term_match_fast__ftmf_mode is "fuzzy" then
        set fz_term_match_fast__ftmf_mode to "exact"
    end
    if fz_term_match_fast__ftmf_mode is "exact" then
        if fz_term_match_fast__ftmf_needle is "" then
            give back {matched: yes, score: 120, positions: [], mode: "exact"}
        end
        if text.index_of(fz_term_match_fast__ftmf_haystack, fz_term_match_fast__ftmf_needle) is not nothing then
            give back {matched: yes, score: 120 + length(fz_term_match_fast__ftmf_text), positions: [], mode: "exact"}
        end
        give back {matched: no, score: 0, positions: [], mode: "exact"}
    end
    if fz_term_match_fast__ftmf_mode is "prefix" then
        if text.starts_with(fz_term_match_fast__ftmf_haystack, fz_term_match_fast__ftmf_needle) then
            give back {matched: yes, score: 160 + length(fz_term_match_fast__ftmf_text), positions: [], mode: "prefix"}
        end
        give back {matched: no, score: 0, positions: [], mode: "prefix"}
    end
    if fz_term_match_fast__ftmf_mode is "suffix" then
        if text.ends_with(fz_term_match_fast__ftmf_haystack, fz_term_match_fast__ftmf_needle) then
            give back {matched: yes, score: 160 + length(fz_term_match_fast__ftmf_text), positions: [], mode: "suffix"}
        end
        give back {matched: no, score: 0, positions: [], mode: "suffix"}
    end
    if fz_term_match_fast__ftmf_mode is "equal" then
        if fz_term_match_fast__ftmf_haystack is fz_term_match_fast__ftmf_needle then
            give back {matched: yes, score: 220 + length(fz_term_match_fast__ftmf_text), positions: [], mode: "equal"}
        end
        give back {matched: no, score: 0, positions: [], mode: "equal"}
    end
    if fz_term_match_fast__ftmf_needle is "" then
        give back {matched: yes, score: 0, positions: [], mode: "fuzzy"}
    end
    if fz_term_match_fast__ftmf_haystack is "" then
        give back {matched: no, score: 0, positions: [], mode: "fuzzy"}
    end
    if length(fz_term_match_fast__ftmf_needle) > length(fz_term_match_fast__ftmf_haystack) then
        give back {matched: no, score: 0, positions: [], mode: "fuzzy"}
    end
    set fz_term_match_fast__ftmf_i to 0
    while fz_term_match_fast__ftmf_i < length(fz_term_match_fast__ftmf_needle)
        if text.contains(fz_term_match_fast__ftmf_haystack, fz_char_at(fz_term_match_fast__ftmf_needle, fz_term_match_fast__ftmf_i)) is no then
            give back {matched: no, score: 0, positions: [], mode: "fuzzy"}
        end
        set fz_term_match_fast__ftmf_i to fz_term_match_fast__ftmf_i + 1
    end
    set fz_term_match_fast__ftmf_score to 0
    set fz_term_match_fast__ftmf_prev to -1
    set fz_term_match_fast__ftmf_qi to 0
    set fz_term_match_fast__ftmf_pos to 0
    set fz_term_match_fast__ftmf_rest to fz_term_match_fast__ftmf_haystack
    while fz_term_match_fast__ftmf_qi < length(fz_term_match_fast__ftmf_needle)
        set fz_term_match_fast__ftmf_found to text.index_of(fz_term_match_fast__ftmf_rest, fz_char_at(fz_term_match_fast__ftmf_needle, fz_term_match_fast__ftmf_qi))
        if fz_term_match_fast__ftmf_found is nothing then
            give back {matched: no, score: 0, positions: [], mode: "fuzzy"}
        end
        set fz_term_match_fast__ftmf_p to fz_term_match_fast__ftmf_pos + fz_term_match_fast__ftmf_found
        set fz_term_match_fast__ftmf_bonus to 0
        if fz_is_boundary(fz_term_match_fast__ftmf_candidate, fz_term_match_fast__ftmf_p) then
            set fz_term_match_fast__ftmf_bonus to fz_term_match_fast__ftmf_bonus + FZ_BOUNDARY_SCORE
        end
        if fz_term_match_fast__ftmf_p is 0 then
            set fz_term_match_fast__ftmf_bonus to fz_term_match_fast__ftmf_bonus + FZ_FIRST_SCORE
        end
        if fz_term_match_fast__ftmf_prev >= 0 then
            if fz_term_match_fast__ftmf_p is fz_term_match_fast__ftmf_prev + 1 then
                set fz_term_match_fast__ftmf_bonus to fz_term_match_fast__ftmf_bonus + FZ_CONSECUTIVE_SCORE
            else
                set fz_term_match_fast__ftmf_score to fz_term_match_fast__ftmf_score - FZ_GAP_PENALTY * (fz_term_match_fast__ftmf_p - fz_term_match_fast__ftmf_prev - 1)
            end
        end
        set fz_term_match_fast__ftmf_score to fz_term_match_fast__ftmf_score + FZ_MATCH_SCORE + fz_term_match_fast__ftmf_bonus
        set fz_term_match_fast__ftmf_prev to fz_term_match_fast__ftmf_p
        set fz_term_match_fast__ftmf_pos to fz_term_match_fast__ftmf_p + 1
        set fz_term_match_fast__ftmf_rest to text.slice(fz_term_match_fast__ftmf_haystack, fz_term_match_fast__ftmf_pos, length(fz_term_match_fast__ftmf_haystack) - fz_term_match_fast__ftmf_pos)
        set fz_term_match_fast__ftmf_qi to fz_term_match_fast__ftmf_qi + 1
    end
    give back {matched: yes, score: fz_term_match_fast__ftmf_score, positions: [], mode: "fuzzy"}
end
to fz_score_candidate_fast(fz_score_candidate_fast__index, fz_score_candidate_fast__candidate, fz_score_candidate_fast__parsed, fz_score_candidate_fast__options, fz_score_candidate_fast__base_index)
    set fz_score_candidate_fast__ok to yes
    set fz_score_candidate_fast__score to 0
    for each fz_score_candidate_fast__term in fz_score_candidate_fast__parsed.terms
        set fz_score_candidate_fast__match to fz_term_match_fast(fz_score_candidate_fast__term, fz_score_candidate_fast__candidate, fz_score_candidate_fast__options)
        if fz_score_candidate_fast__term.negate is yes then
            if fz_score_candidate_fast__match.matched is yes then
                set fz_score_candidate_fast__ok to no
            end
        else
            if fz_score_candidate_fast__match.matched is no then
                set fz_score_candidate_fast__ok to no
            else
                set fz_score_candidate_fast__score to fz_score_candidate_fast__score + fz_score_candidate_fast__match.score
            end
        end
    end
    give back {ok: fz_score_candidate_fast__ok, item: fz_score_candidate_fast__candidate, score: fz_score_candidate_fast__score, positions: [], index: fz_score_candidate_fast__base_index + fz_score_candidate_fast__index, length: length(to_text(fz_score_candidate_fast__candidate))}
end
to fz_score_candidate(fz_score_candidate__index, fz_score_candidate__candidate, fz_score_candidate__parsed, fz_score_candidate__options, fz_score_candidate__base_index)
    set fz_score_candidate__ok to yes
    set fz_score_candidate__score to 0
    set fz_score_candidate__positions to []
    for each fz_score_candidate__term in fz_score_candidate__parsed.terms
        set fz_score_candidate__match to fz_term_match_options(fz_score_candidate__term, fz_score_candidate__candidate, fz_score_candidate__options)
        if fz_score_candidate__term.negate is yes then
            if fz_score_candidate__match.matched is yes then
                set fz_score_candidate__ok to no
            end
        else
            if fz_score_candidate__match.matched is no then
                set fz_score_candidate__ok to no
            else
                set fz_score_candidate__score to fz_score_candidate__score + fz_score_candidate__match.score
                set fz_score_candidate__positions to fz_merge_positions(fz_score_candidate__positions, fz_score_candidate__match.positions)
            end
        end
    end
    give back {ok: fz_score_candidate__ok, item: fz_score_candidate__candidate, score: fz_score_candidate__score, positions: fz_score_candidate__positions, index: fz_score_candidate__base_index + fz_score_candidate__index, length: length(to_text(fz_score_candidate__candidate))}
end
to fz_filter_core(fz_filter_core__ffc_candidates, fz_filter_core__ffc_query, fz_filter_core__ffc_options, fz_filter_core__ffc_base_index)
    set fz_filter_core__ffc_parsed to fz_parse_query(fz_filter_core__ffc_query)
    if length(fz_filter_core__ffc_parsed.terms) is 0 then
        set fz_filter_core__ffc_results to map(enumerate(fz_filter_core__ffc_candidates), to(fz_filter_core__ffc_pair) give back {item: fz_filter_core__ffc_pair[1], score: 0, positions: [], index: fz_filter_core__ffc_base_index + fz_filter_core__ffc_pair[0], length: length(to_text(fz_filter_core__ffc_pair[1]))} end)
        give back fz_filter_core__ffc_results
    end
    set fz_filter_core__ffc_has_positive to no
    for each fz_filter_core__ffc_term in fz_filter_core__ffc_parsed.terms
        if fz_filter_core__ffc_term.negate is no then
            set fz_filter_core__ffc_has_positive to yes
        end
    end
    set fz_filter_core__ffc_fast to fz_get_field(fz_filter_core__ffc_options, "fast", length(fz_filter_core__ffc_candidates) > FZ_LAZY_THRESHOLD)
    if fz_filter_core__ffc_fast is yes then
        set fz_filter_core__ffc_entries to map(enumerate(fz_filter_core__ffc_candidates), to(fz_filter_core__ffc_pair) give back fz_score_candidate_fast(fz_filter_core__ffc_pair[0], fz_filter_core__ffc_pair[1], fz_filter_core__ffc_parsed, fz_filter_core__ffc_options, fz_filter_core__ffc_base_index) end)
    else
        set fz_filter_core__ffc_entries to map(enumerate(fz_filter_core__ffc_candidates), to(fz_filter_core__ffc_pair) give back fz_score_candidate(fz_filter_core__ffc_pair[0], fz_filter_core__ffc_pair[1], fz_filter_core__ffc_parsed, fz_filter_core__ffc_options, fz_filter_core__ffc_base_index) end)
    end
    set fz_filter_core__ffc_kept to filter(fz_filter_core__ffc_entries, to(fz_filter_core__ffc_entry) give back fz_filter_core__ffc_entry.ok end)
    set fz_filter_core__ffc_results to map(fz_filter_core__ffc_kept, to(fz_filter_core__ffc_entry) give back {item: fz_filter_core__ffc_entry.item, score: fz_filter_core__ffc_entry.score, positions: fz_filter_core__ffc_entry.positions, index: fz_filter_core__ffc_entry.index, length: fz_filter_core__ffc_entry.length} end)
    if fz_filter_core__ffc_has_positive is no or fz_get_field(fz_filter_core__ffc_options, "no_sort", no) is yes then
        give back fz_filter_core__ffc_results
    end
    give back fz_sort_results(fz_filter_core__ffc_results)
end
to fz_batch_sizes(fz_batch_sizes__fbs_total, fz_batch_sizes__fbs_workers)
    if fz_batch_sizes__fbs_total <= 0 then
        give back []
    end
    set fz_batch_sizes__fbs_count to fz_clamp(fz_batch_sizes__fbs_workers, 1, FZ_MAX_WORKERS)
    if fz_batch_sizes__fbs_count > fz_batch_sizes__fbs_total then
        set fz_batch_sizes__fbs_count to fz_batch_sizes__fbs_total
    end
    set fz_batch_sizes__fbs_base to math.floor(fz_batch_sizes__fbs_total / fz_batch_sizes__fbs_count)
    set fz_batch_sizes__fbs_extra to fz_batch_sizes__fbs_total - fz_batch_sizes__fbs_base * fz_batch_sizes__fbs_count
    set fz_batch_sizes__fbs_out to []
    set fz_batch_sizes__fbs_i to 0
    while fz_batch_sizes__fbs_i < fz_batch_sizes__fbs_count
        set fz_batch_sizes__fbs_size to fz_batch_sizes__fbs_base
        if fz_batch_sizes__fbs_i < fz_batch_sizes__fbs_extra then
            set fz_batch_sizes__fbs_size to fz_batch_sizes__fbs_size + 1
        end
        set fz_batch_sizes__fbs_out to push(fz_batch_sizes__fbs_out, fz_batch_sizes__fbs_size)
        set fz_batch_sizes__fbs_i to fz_batch_sizes__fbs_i + 1
    end
    give back fz_batch_sizes__fbs_out
end
to fz_schedule_batches(fz_schedule_batches__fsb_candidates, fz_schedule_batches__fsb_workers)
    set fz_schedule_batches__fsb_out to []
    set fz_schedule_batches__fsb_start to 0
    for each fz_schedule_batches__fsb_size in fz_batch_sizes(length(fz_schedule_batches__fsb_candidates), fz_schedule_batches__fsb_workers)
        set fz_schedule_batches__fsb_out to push(fz_schedule_batches__fsb_out, fz_slice(fz_schedule_batches__fsb_candidates, fz_schedule_batches__fsb_start, fz_schedule_batches__fsb_size))
        set fz_schedule_batches__fsb_start to fz_schedule_batches__fsb_start + fz_schedule_batches__fsb_size
    end
    give back fz_schedule_batches__fsb_out
end
to fz_filter_with_options(fz_filter_with_options__fwo_candidates, fz_filter_with_options__fwo_query, fz_filter_with_options__fwo_options)
    set fz_filter_with_options__fwo_chunk to fz_get_field(fz_filter_with_options__fwo_options, "chunk_size", 0)
    set fz_filter_with_options__fwo_workers to fz_get_field(fz_filter_with_options__fwo_options, "workers", 1)
    set fz_filter_with_options__fwo_core_options to {exact: fz_get_field(fz_filter_with_options__fwo_options, "exact", no), case_mode: fz_get_field(fz_filter_with_options__fwo_options, "case_mode", "smart"), no_sort: fz_get_field(fz_filter_with_options__fwo_options, "no_sort", no), fast: fz_get_field(fz_filter_with_options__fwo_options, "fast", length(fz_filter_with_options__fwo_candidates) > FZ_LAZY_THRESHOLD)}
    if fz_filter_with_options__fwo_chunk <= 0 and fz_filter_with_options__fwo_workers > 1 then
        set fz_filter_with_options__fwo_sizes to fz_batch_sizes(length(fz_filter_with_options__fwo_candidates), fz_filter_with_options__fwo_workers)
        if length(fz_filter_with_options__fwo_sizes) > 0 then
            set fz_filter_with_options__fwo_chunk to fz_filter_with_options__fwo_sizes[0]
        end
    end
    if fz_filter_with_options__fwo_chunk <= 0 or length(fz_filter_with_options__fwo_candidates) <= fz_filter_with_options__fwo_chunk then
        set fz_filter_with_options__fwo_results to fz_filter_core(fz_filter_with_options__fwo_candidates, fz_filter_with_options__fwo_query, fz_filter_with_options__fwo_core_options, 0)
    else
        set fz_filter_with_options__fwo_results to []
        set fz_filter_with_options__fwo_start to 0
        while fz_filter_with_options__fwo_start < length(fz_filter_with_options__fwo_candidates)
            set fz_filter_with_options__fwo_part to fz_filter_core(fz_slice(fz_filter_with_options__fwo_candidates, fz_filter_with_options__fwo_start, fz_filter_with_options__fwo_chunk), fz_filter_with_options__fwo_query, fz_filter_with_options__fwo_core_options, fz_filter_with_options__fwo_start)
            if length(fz_filter_with_options__fwo_part) > 0 then
                if length(fz_filter_with_options__fwo_results) is 0 then
                    set fz_filter_with_options__fwo_results to fz_filter_with_options__fwo_part
                else
                    set fz_filter_with_options__fwo_results to chain(fz_filter_with_options__fwo_results, fz_filter_with_options__fwo_part)
                end
            end
            set fz_filter_with_options__fwo_start to fz_filter_with_options__fwo_start + fz_filter_with_options__fwo_chunk
        end
        if fz_has_positive_query(fz_filter_with_options__fwo_query) is yes and fz_get_field(fz_filter_with_options__fwo_options, "no_sort", no) is no then
            set fz_filter_with_options__fwo_results to fz_sort_results(fz_filter_with_options__fwo_results)
        end
    end
    set fz_filter_with_options__fwo_limit to fz_get_field(fz_filter_with_options__fwo_options, "max_results", 0)
    if fz_filter_with_options__fwo_limit > 0 and length(fz_filter_with_options__fwo_results) > fz_filter_with_options__fwo_limit then
        set fz_filter_with_options__fwo_results to fz_slice(fz_filter_with_options__fwo_results, 0, fz_filter_with_options__fwo_limit)
    end
    give back fz_filter_with_options__fwo_results
end
to fz_filter(fz_filter__ffi_candidates, fz_filter__ffi_query)
    give back fz_filter_with_options(fz_filter__ffi_candidates, fz_filter__ffi_query, {})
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
    set fz_visible_length__fvl_text to fz_text_value(fz_visible_length__fvl_text)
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
to fz_truncate_unterminated_ansi(fz_truncate_unterminated_ansi__tua_text)
    set fz_truncate_unterminated_ansi__tua_text to fz_text_value(fz_truncate_unterminated_ansi__tua_text)
    set fz_truncate_unterminated_ansi__tua_i to 0
    while fz_truncate_unterminated_ansi__tua_i < length(fz_truncate_unterminated_ansi__tua_text)
        if fz_char_at(fz_truncate_unterminated_ansi__tua_text, fz_truncate_unterminated_ansi__tua_i) is FZ_ESC then
            set fz_truncate_unterminated_ansi__tua_end to fz_ansi_end(fz_truncate_unterminated_ansi__tua_text, fz_truncate_unterminated_ansi__tua_i)
            if fz_truncate_unterminated_ansi__tua_end > fz_truncate_unterminated_ansi__tua_i then
                if fz_truncate_unterminated_ansi__tua_end >= length(fz_truncate_unterminated_ansi__tua_text) and fz_char_at(fz_truncate_unterminated_ansi__tua_text, length(fz_truncate_unterminated_ansi__tua_text) - 1) is not "m" then
                    give back text.slice(fz_truncate_unterminated_ansi__tua_text, 0, fz_truncate_unterminated_ansi__tua_i)
                end
                set fz_truncate_unterminated_ansi__tua_i to fz_truncate_unterminated_ansi__tua_end
            else
                set fz_truncate_unterminated_ansi__tua_i to fz_truncate_unterminated_ansi__tua_i + 1
            end
        else
            set fz_truncate_unterminated_ansi__tua_i to fz_truncate_unterminated_ansi__tua_i + 1
        end
    end
    give back fz_truncate_unterminated_ansi__tua_text
end
to fz_fit(fz_fit__fft_text, fz_fit__fft_width)
    if fz_fit__fft_width <= 0 then
        give back ""
    end
    set fz_fit__fft_value to fz_truncate_unterminated_ansi(to_text(fz_fit__fft_text))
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
    set fz_split_text_lines__stl_value to fz_text_value(fz_split_text_lines__stl_text)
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
    if text.contains(fz_split_text_lines__stl_value, "\r") is no then
        give back fz_split_text_lines__stl_raw
    end
    give back map(fz_split_text_lines__stl_raw, to(fz_split_text_lines__stl_line) give back fz_strip_trailing_cr(fz_split_text_lines__stl_line) end)
end
to fz_strip_trailing_cr(fz_strip_trailing_cr__line)
    if text.ends_with(fz_strip_trailing_cr__line, "\r") then
        give back text.slice(fz_strip_trailing_cr__line, 0, length(fz_strip_trailing_cr__line) - 1)
    end
    give back fz_strip_trailing_cr__line
end
to fz_read_lines(fz_read_lines__frl_path)
    give back fz_split_text_lines(files.read(fz_read_lines__frl_path))
end
to fz_split_records(fz_split_records__fsr_text, fz_split_records__fsr_read0)
    set fz_split_records__fsr_text to fz_text_value(fz_split_records__fsr_text)
    if fz_split_records__fsr_read0 is no then
        give back fz_split_text_lines(fz_split_records__fsr_text)
    end
    set fz_split_records__fsr_value to fz_split_records__fsr_text
    if fz_split_records__fsr_value is "" then
        give back []
    end
    if text.ends_with(fz_split_records__fsr_value, FZ_NUL) then
        set fz_split_records__fsr_value to text.slice(fz_split_records__fsr_value, 0, length(fz_split_records__fsr_value) - 1)
    end
    if fz_split_records__fsr_value is "" then
        give back [""]
    end
    give back text.split(fz_split_records__fsr_value, FZ_NUL)
end
to fz_read_records(fz_read_records__frr_path, fz_read_records__frr_read0)
    give back fz_split_records(files.read(fz_read_records__frr_path), fz_read_records__frr_read0)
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
to fz_regex_escape_char(fz_regex_escape_char__rec_char)
    set fz_regex_escape_char__rec_char to fz_text_value(fz_regex_escape_char__rec_char)
    if fz_regex_escape_char__rec_char is "" then
        give back ""
    end
    if text.contains(".^$*+?()[]{}|\\", fz_regex_escape_char__rec_char) then
        give back "\\" + fz_regex_escape_char__rec_char
    end
    give back fz_regex_escape_char__rec_char
end
to fz_glob_to_regex(fz_glob_to_regex__gtr_pattern)
    set fz_glob_to_regex__gtr_pattern to fz_text_value(fz_glob_to_regex__gtr_pattern)
    set fz_glob_to_regex__gtr_out to "^"
    set fz_glob_to_regex__gtr_i to 0
    set fz_glob_to_regex__gtr_n to length(fz_glob_to_regex__gtr_pattern)
    while fz_glob_to_regex__gtr_i < fz_glob_to_regex__gtr_n
        set fz_glob_to_regex__gtr_ch to fz_char_at(fz_glob_to_regex__gtr_pattern, fz_glob_to_regex__gtr_i)
        if fz_glob_to_regex__gtr_ch is "*" then
            if fz_glob_to_regex__gtr_i + 1 < fz_glob_to_regex__gtr_n and fz_char_at(fz_glob_to_regex__gtr_pattern, fz_glob_to_regex__gtr_i + 1) is "*" then
                while fz_glob_to_regex__gtr_i < fz_glob_to_regex__gtr_n and fz_char_at(fz_glob_to_regex__gtr_pattern, fz_glob_to_regex__gtr_i) is "*"
                    set fz_glob_to_regex__gtr_i to fz_glob_to_regex__gtr_i + 1
                end
                if fz_glob_to_regex__gtr_i < fz_glob_to_regex__gtr_n and fz_char_at(fz_glob_to_regex__gtr_pattern, fz_glob_to_regex__gtr_i) is "/" then
                    set fz_glob_to_regex__gtr_out to fz_glob_to_regex__gtr_out + "(.*/)?"
                    set fz_glob_to_regex__gtr_i to fz_glob_to_regex__gtr_i + 1
                else
                    set fz_glob_to_regex__gtr_out to fz_glob_to_regex__gtr_out + ".*"
                end
            else
                set fz_glob_to_regex__gtr_out to fz_glob_to_regex__gtr_out + "[^/]*"
                set fz_glob_to_regex__gtr_i to fz_glob_to_regex__gtr_i + 1
            end
        else if fz_glob_to_regex__gtr_ch is "?" then
            set fz_glob_to_regex__gtr_out to fz_glob_to_regex__gtr_out + "[^/]"
            set fz_glob_to_regex__gtr_i to fz_glob_to_regex__gtr_i + 1
        else
            set fz_glob_to_regex__gtr_out to fz_glob_to_regex__gtr_out + fz_regex_escape_char(fz_glob_to_regex__gtr_ch)
            set fz_glob_to_regex__gtr_i to fz_glob_to_regex__gtr_i + 1
        end
    end
    give back fz_glob_to_regex__gtr_out + "$"
end
to fz_glob_match(fz_glob_match__gma_pattern, fz_glob_match__gma_value)
    set fz_glob_match__gma_pattern to fz_text_value(fz_glob_match__gma_pattern)
    if fz_glob_match__gma_pattern is "" then
        give back no
    end
    try
        give back regex.is_match(fz_text_value(fz_glob_match__gma_value), fz_glob_to_regex(fz_glob_match__gma_pattern))
    catch fz_glob_match__gma_error
        give back no
    end
end
to fz_walk_hidden_name(fz_walk_hidden_name__whn_name)
    set fz_walk_hidden_name__whn_name to fz_text_value(fz_walk_hidden_name__whn_name)
    if fz_walk_hidden_name__whn_name is "" then
        give back no
    end
    if fz_walk_hidden_name__whn_name is "." or fz_walk_hidden_name__whn_name is ".." then
        give back yes
    end
    give back text.starts_with(fz_walk_hidden_name__whn_name, ".")
end
to fz_walk_excluded(fz_walk_excluded__wex_rel, fz_walk_excluded__wex_name, fz_walk_excluded__wex_patterns)
    for each fz_walk_excluded__wex_pattern in fz_walk_excluded__wex_patterns
        if text.contains(fz_walk_excluded__wex_pattern, "/") then
            if fz_glob_match(fz_walk_excluded__wex_pattern, fz_walk_excluded__wex_rel) then
                give back yes
            end
        else
            if fz_glob_match(fz_walk_excluded__wex_pattern, fz_walk_excluded__wex_name) then
                give back yes
            end
            if fz_glob_match(fz_walk_excluded__wex_pattern, fz_walk_excluded__wex_rel) then
                give back yes
            end
        end
    end
    give back no
end
to fz_walk_directory(fz_walk_directory__wdr_root, fz_walk_directory__wdr_options)
    if fz_is_directory(fz_walk_directory__wdr_root) is no then
        give back {ok: no, entries: [], warnings: [], skipped: 0, message: "Cannot read directory " + fz_walk_directory__wdr_root + ": not a readable directory."}
    end
    set fz_walk_directory__wdr_entries to []
    set fz_walk_directory__wdr_warnings to []
    set fz_walk_directory__wdr_skipped to 0
    set fz_walk_directory__wdr_hidden to fz_get_field(fz_walk_directory__wdr_options, "walk_hidden", no)
    set fz_walk_directory__wdr_dirs to fz_get_field(fz_walk_directory__wdr_options, "walk_dirs", no)
    set fz_walk_directory__wdr_excludes to fz_get_field(fz_walk_directory__wdr_options, "walk_exclude", [])
    set fz_walk_directory__wdr_limit to fz_get_field(fz_walk_directory__wdr_options, "walk_depth", FZ_WALK_DEFAULT_DEPTH)
    if fz_walk_directory__wdr_limit <= 0 then
        set fz_walk_directory__wdr_limit to FZ_WALK_DEFAULT_DEPTH
    end
    set fz_walk_directory__wdr_seen to [path.resolve(fz_walk_directory__wdr_root)]
    set fz_walk_directory__wdr_stack to [{path: fz_walk_directory__wdr_root, rel: "", depth: 0, sigs: []}]
    while length(fz_walk_directory__wdr_stack) > 0
        set fz_walk_directory__wdr_frame to fz_walk_directory__wdr_stack[length(fz_walk_directory__wdr_stack) - 1]
        set fz_walk_directory__wdr_stack to fz_slice(fz_walk_directory__wdr_stack, 0, length(fz_walk_directory__wdr_stack) - 1)
        set fz_walk_directory__wdr_names to []
        try
            set fz_walk_directory__wdr_names to path.list(fz_walk_directory__wdr_frame.path)
        catch fz_walk_directory__wdr_error
            set fz_walk_directory__wdr_warnings to push(fz_walk_directory__wdr_warnings, "Cannot read directory " + fz_walk_directory__wdr_frame.path + ": " + to_text(fz_walk_directory__wdr_error))
            set fz_walk_directory__wdr_skipped to fz_walk_directory__wdr_skipped + 1
        end
        set fz_walk_directory__wdr_sig to text.join(fz_walk_directory__wdr_names, "\u0000")
        set fz_walk_directory__wdr_cycle to fz_list_has(fz_walk_directory__wdr_frame.sigs, fz_walk_directory__wdr_sig)
        set fz_walk_directory__wdr_child_sigs to push(fz_walk_directory__wdr_frame.sigs, fz_walk_directory__wdr_sig)
        for each fz_walk_directory__wdr_name in fz_walk_directory__wdr_names
            if fz_walk_directory__wdr_cycle is no and length(fz_walk_directory__wdr_entries) < FZ_WALK_MAX_ENTRIES then
                set fz_walk_directory__wdr_child to to_text(path.join(fz_walk_directory__wdr_frame.path, fz_walk_directory__wdr_name))
                if fz_walk_directory__wdr_frame.rel is "" then
                    set fz_walk_directory__wdr_child_rel to fz_walk_directory__wdr_name
                else
                    set fz_walk_directory__wdr_child_rel to fz_walk_directory__wdr_frame.rel + "/" + fz_walk_directory__wdr_name
                end
                set fz_walk_directory__wdr_skip to no
                if fz_walk_directory__wdr_hidden is no and fz_walk_hidden_name(fz_walk_directory__wdr_name) then
                    set fz_walk_directory__wdr_skip to yes
                end
                if fz_walk_directory__wdr_skip is no and fz_walk_excluded(fz_walk_directory__wdr_child_rel, fz_walk_directory__wdr_name, fz_walk_directory__wdr_excludes) then
                    set fz_walk_directory__wdr_skip to yes
                end
                if fz_walk_directory__wdr_skip is no then
                    if fz_is_directory(fz_walk_directory__wdr_child) is yes then
                        set fz_walk_directory__wdr_real to path.resolve(fz_walk_directory__wdr_child)
                        if fz_list_has(fz_walk_directory__wdr_seen, fz_walk_directory__wdr_real) is no then
                            set fz_walk_directory__wdr_seen to push(fz_walk_directory__wdr_seen, fz_walk_directory__wdr_real)
                            if fz_walk_directory__wdr_dirs is yes then
                                set fz_walk_directory__wdr_entries to push(fz_walk_directory__wdr_entries, fz_walk_directory__wdr_child)
                            end
                            if fz_walk_directory__wdr_frame.depth + 1 < fz_walk_directory__wdr_limit then
                                set fz_walk_directory__wdr_stack to push(fz_walk_directory__wdr_stack, {path: fz_walk_directory__wdr_child, rel: fz_walk_directory__wdr_child_rel, depth: fz_walk_directory__wdr_frame.depth + 1, sigs: fz_walk_directory__wdr_child_sigs})
                            end
                        end
                    else
                        set fz_walk_directory__wdr_entries to push(fz_walk_directory__wdr_entries, fz_walk_directory__wdr_child)
                    end
                end
            end
        end
    end
    set fz_walk_directory__wdr_entries to list.sort(fz_walk_directory__wdr_entries)
    give back {ok: yes, entries: fz_walk_directory__wdr_entries, warnings: fz_walk_directory__wdr_warnings, skipped: fz_walk_directory__wdr_skipped, message: ""}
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
    if fz_format_numbered_lines__fnl_start < 0 then
        set fz_format_numbered_lines__fnl_start to 0
    end
    if fz_format_numbered_lines__fnl_count < 0 then
        set fz_format_numbered_lines__fnl_count to 0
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
    set fz_current_result__fcr_matched to fz_matched_count(fz_current_result__fcr_state)
    if fz_current_result__fcr_matched is 0 then
        give back nothing
    end
    set fz_current_result__fcr_index to fz_clamp(fz_current_result__fcr_state.cursor, 0, fz_current_result__fcr_matched - 1)
    if fz_current_result__fcr_index >= length(fz_current_result__fcr_state.filtered) then
        set fz_current_result__fcr_state to fz_materialize_through(fz_current_result__fcr_state, fz_current_result__fcr_index + 1)
    end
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
    set fz_ensure_visible__fev_matched to fz_matched_count(fz_ensure_visible__fev_state)
    if fz_lazy_state(fz_ensure_visible__fev_state) is yes then
        set fz_ensure_visible__fev_state to fz_materialize_through(fz_ensure_visible__fev_state, fz_min(fz_ensure_visible__fev_matched, fz_ensure_visible__fev_state.cursor + fz_ensure_visible__fev_state.page_size + FZ_LAZY_OVERSCAN))
    end
    if fz_ensure_visible__fev_matched is 0 then
        set fz_ensure_visible__fev_state.cursor to 0
        set fz_ensure_visible__fev_state.offset to 0
        give back fz_ensure_visible__fev_state
    end
    set fz_ensure_visible__fev_state.cursor to fz_clamp(fz_ensure_visible__fev_state.cursor, 0, fz_ensure_visible__fev_matched - 1)
    if fz_ensure_visible__fev_state.page_size < 1 then
        set fz_ensure_visible__fev_state.page_size to 1
    end
    if fz_ensure_visible__fev_state.cursor < fz_ensure_visible__fev_state.offset then
        set fz_ensure_visible__fev_state.offset to fz_ensure_visible__fev_state.cursor
    end
    if fz_ensure_visible__fev_state.cursor >= fz_ensure_visible__fev_state.offset + fz_ensure_visible__fev_state.page_size then
        set fz_ensure_visible__fev_state.offset to fz_ensure_visible__fev_state.cursor - fz_ensure_visible__fev_state.page_size + 1
    end
    set fz_ensure_visible__fev_state.offset to fz_clamp(fz_ensure_visible__fev_state.offset, 0, fz_max(0, fz_ensure_visible__fev_matched - fz_ensure_visible__fev_state.page_size))
    give back fz_ensure_visible__fev_state
end
to fz_set_query(fz_set_query__fsq_state, fz_set_query__fsq_query)
    set fz_set_query__fsq_state.query to fz_set_query__fsq_query
    set fz_set_query__fsq_state.lazy to no
    if fz_should_lazy(fz_set_query__fsq_state.candidates, fz_set_query__fsq_state.options, fz_set_query__fsq_query, fz_set_query__fsq_state.sort_mode) is yes then
        set fz_set_query__fsq_state.lazy to yes
        set fz_set_query__fsq_state.matched to fz_effective_total(length(fz_set_query__fsq_state.candidates), fz_set_query__fsq_state.options)
        set fz_set_query__fsq_state.filtered to fz_make_result_range(fz_set_query__fsq_state.candidates, 0, fz_min(fz_set_query__fsq_state.matched, fz_set_query__fsq_state.page_size + FZ_LAZY_OVERSCAN))
    else
        set fz_set_query__fsq_options to {exact: fz_set_query__fsq_state.exact, case_mode: fz_set_query__fsq_state.case_mode, no_sort: fz_set_query__fsq_state.no_sort, chunk_size: fz_set_query__fsq_state.chunk_size, workers: fz_set_query__fsq_state.workers, max_results: fz_set_query__fsq_state.max_results}
        set fz_set_query__fsq_filtered to fz_filter_with_options(fz_set_query__fsq_state.candidates, fz_set_query__fsq_query, fz_set_query__fsq_options)
        if fz_set_query__fsq_state.sort_mode is "score" and fz_has_positive_query(fz_set_query__fsq_query) is no then
            set fz_set_query__fsq_state.filtered to fz_set_query__fsq_filtered
        else
            set fz_set_query__fsq_state.filtered to fz_resort(fz_set_query__fsq_filtered, fz_set_query__fsq_state.sort_mode)
        end
        set fz_set_query__fsq_state.matched to length(fz_set_query__fsq_state.filtered)
    end
    set fz_set_query__fsq_state.cursor to 0
    set fz_set_query__fsq_state.offset to 0
    set fz_set_query__fsq_state.preview_offset to 0
    give back fz_set_query__fsq_state
end

to fz_move_cursor(fz_move_cursor__fmc_state, fz_move_cursor__fmc_delta)
    set fz_move_cursor__fmc_matched to fz_matched_count(fz_move_cursor__fmc_state)
    if fz_move_cursor__fmc_matched is 0 then
        set fz_move_cursor__fmc_state.cursor to 0
        set fz_move_cursor__fmc_state.offset to 0
        give back fz_move_cursor__fmc_state
    end
    set fz_move_cursor__fmc_next to fz_move_cursor__fmc_state.cursor + fz_move_cursor__fmc_delta
    if fz_get_field(fz_move_cursor__fmc_state, "cycle", no) is yes then
        set fz_move_cursor__fmc_state.cursor to fz_wrap_index(fz_move_cursor__fmc_next, fz_move_cursor__fmc_matched)
    else
        set fz_move_cursor__fmc_state.cursor to fz_clamp(fz_move_cursor__fmc_next, 0, fz_move_cursor__fmc_matched - 1)
    end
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
    if fz_lazy_state(fz_select_all__fsa_state) is yes then
        set fz_select_all__fsa_state to fz_materialize_all(fz_select_all__fsa_state)
    end
    if length(fz_select_all__fsa_state.selected) is 0 then
        set fz_select_all__fsa_state.selected to map(fz_select_all__fsa_state.filtered, to(fz_select_all__fsa_result) give back {item: fz_select_all__fsa_result.item, index: fz_select_all__fsa_result.index} end)
    else
        for each fz_select_all__fsa_result in fz_select_all__fsa_state.filtered
            if fz_result_selected(fz_select_all__fsa_state, fz_select_all__fsa_result) is no then
                set fz_select_all__fsa_state.selected to push(fz_select_all__fsa_state.selected, {item: fz_select_all__fsa_result.item, index: fz_select_all__fsa_result.index})
            end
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
    if fz_lazy_state(fz_toggle_sort__fts_state) is yes then
        set fz_toggle_sort__fts_state to fz_materialize_all(fz_toggle_sort__fts_state)
    end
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
    set fz_toggle_sort__fts_state.matched to length(fz_toggle_sort__fts_state.filtered)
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
    if length(fz_accept__fac_state.expect_keys) > 0 then
        set fz_accept__fac_lines to push(fz_accept__fac_lines, fz_accept__fac_state.expect_key)
    end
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
    set fz_shell_quote__fsq_value to fz_text_value(fz_shell_quote__fsq_text)
    set fz_shell_quote__fsq_escaped to text.replace(fz_shell_quote__fsq_value, "'", "'\\''")
    give back "'" + fz_shell_quote__fsq_escaped + "'"
end
to fz_shell_quote_list(fz_shell_quote_list__fql_items)
    set fz_shell_quote_list__fql_parts to []
    if is_list(fz_shell_quote_list__fql_items) is no then
        give back ""
    end
    for each fz_shell_quote_list__fql_item in fz_shell_quote_list__fql_items
        set fz_shell_quote_list__fql_parts to push(fz_shell_quote_list__fql_parts, fz_shell_quote(fz_shell_quote_list__fql_item))
    end
    give back text.join(fz_shell_quote_list__fql_parts, " ")
end
to fz_template_token(fz_template_token__ftt_name, fz_template_token__ftt_state, fz_template_token__ftt_targets, fz_template_token__ftt_current, fz_template_token__ftt_current_index, fz_template_token__ftt_raw_join, fz_template_token__ftt_quoted_join)
    if fz_template_token__ftt_name is "" then
        give back fz_shell_quote(fz_template_token__ftt_current)
    end
    if fz_template_token__ftt_name is "+" then
        give back fz_template_token__ftt_quoted_join
    end
    if fz_template_token__ftt_name is "+r" then
        give back fz_template_token__ftt_raw_join
    end
    if fz_template_token__ftt_name is "r" then
        give back to_text(fz_template_token__ftt_current)
    end
    if fz_template_token__ftt_name is "q" then
        give back fz_shell_quote(fz_template_token__ftt_state.query)
    end
    if fz_template_token__ftt_name is "qr" then
        give back fz_template_token__ftt_state.query
    end
    if fz_template_token__ftt_name is "n" then
        give back to_text(length(fz_template_token__ftt_targets))
    end
    if fz_template_token__ftt_name is "index" then
        give back fz_template_token__ftt_current_index
    end
    if fz_template_token__ftt_name is "0" then
        give back fz_template_token__ftt_quoted_join
    end
    if length(fz_template_token__ftt_name) is 1 and fz_is_digit_char(fz_template_token__ftt_name) then
        set fz_template_token__ftt_position to to_number(fz_template_token__ftt_name)
        if fz_template_token__ftt_position >= 1 and fz_template_token__ftt_position <= 9 then
            if fz_template_token__ftt_position <= length(fz_template_token__ftt_targets) then
                give back fz_shell_quote(fz_template_token__ftt_targets[fz_template_token__ftt_position - 1])
            end
            give back ""
        end
    end
    give back nothing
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
    set fz_expand_template__fet_template to to_text(fz_expand_template__fet_template)
    set fz_expand_template__fet_n to length(fz_expand_template__fet_template)
    set fz_expand_template__fet_out to ""
    set fz_expand_template__fet_i to 0
    while fz_expand_template__fet_i < fz_expand_template__fet_n
        set fz_expand_template__fet_char to fz_char_at(fz_expand_template__fet_template, fz_expand_template__fet_i)
        if fz_expand_template__fet_char is not FZ_LBRACE then
            set fz_expand_template__fet_out to fz_expand_template__fet_out + fz_expand_template__fet_char
            set fz_expand_template__fet_i to fz_expand_template__fet_i + 1
        else
            set fz_expand_template__fet_rest to text.slice(fz_expand_template__fet_template, fz_expand_template__fet_i, fz_expand_template__fet_n - fz_expand_template__fet_i)
            set fz_expand_template__fet_close to text.index_of(fz_expand_template__fet_rest, FZ_RBRACE)
            if fz_expand_template__fet_close is nothing then
                set fz_expand_template__fet_out to fz_expand_template__fet_out + fz_expand_template__fet_char
                set fz_expand_template__fet_i to fz_expand_template__fet_i + 1
            else
                set fz_expand_template__fet_name to text.slice(fz_expand_template__fet_template, fz_expand_template__fet_i + 1, fz_expand_template__fet_close - 1)
                set fz_expand_template__fet_value to fz_template_token(fz_expand_template__fet_name, fz_expand_template__fet_state, fz_expand_template__fet_targets, fz_expand_template__fet_current, fz_expand_template__fet_current_index, fz_expand_template__fet_raw_join, fz_expand_template__fet_quoted_join)
                if fz_expand_template__fet_value is nothing then
                    set fz_expand_template__fet_out to fz_expand_template__fet_out + text.slice(fz_expand_template__fet_template, fz_expand_template__fet_i, fz_expand_template__fet_close + 1)
                else
                    set fz_expand_template__fet_out to fz_expand_template__fet_out + to_text(fz_expand_template__fet_value)
                end
                set fz_expand_template__fet_i to fz_expand_template__fet_i + fz_expand_template__fet_close + 1
            end
        end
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
        give back fz_move_cursor(fz_apply_binding__fab_state, - fz_matched_count(fz_apply_binding__fab_state))
    end
    if fz_apply_binding__fab_binding.action is "last" then
        give back fz_move_cursor(fz_apply_binding__fab_state, fz_matched_count(fz_apply_binding__fab_state))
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
    set fz_apply_key__fak_expect_key to fz_normalize_key(fz_apply_key__fak_trimmed)
    if length(fz_apply_key__fak_state.expect_keys) > 0 and fz_list_has(fz_apply_key__fak_state.expect_keys, fz_apply_key__fak_expect_key) then
        set fz_apply_key__fak_state.expect_key to fz_apply_key__fak_expect_key
        give back fz_accept(fz_apply_key__fak_state)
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
        give back fz_move_cursor(fz_apply_key__fak_state, - fz_matched_count(fz_apply_key__fak_state))
    end
    if fz_apply_key__fak_command is "end" or fz_apply_key__fak_command is "last" then
        give back fz_move_cursor(fz_apply_key__fak_state, fz_matched_count(fz_apply_key__fak_state))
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
to fz_initial_state(fz_initial_state__fis_candidates, fz_initial_state__fis_options, fz_initial_state__fis_bindings)
    set fz_initial_state__fis_state to {query: "", candidates: fz_initial_state__fis_candidates, filtered: [], cursor: 0, selected: [], offset: 0, page_size: 0, preview: yes, preview_offset: 0, show_help: no, sort_mode: "score", running: yes, accepted: no, action: "", command: "", output: "", message: "", header: "", prompt: "> ", width: FZ_DEFAULT_WIDTH, height: FZ_DEFAULT_HEIGHT, bindings: fz_initial_state__fis_bindings, multi: yes, print_query: no, print0: no, color: no, exact: no, case_mode: "smart", no_sort: no, cycle: no, chunk_size: 0, workers: 1, max_results: 0, expect_keys: [], expect_key: "", lazy: no, matched: 0, preview_generation: 0, preview_cleanup_pending: no, preview_command: "", preview_output: nothing, preview_output_generation: 0, preview_output_item: nothing, preview_interrupted: no, candidate_limit: FZ_DEFAULT_CANDIDATE_LIMIT, candidates_dropped: 0, redraw_due_ms: FZ_DEFAULT_REDRAW_MS, last_redraw_ms: 0, redraw_pending: yes, render_generation: 0, resize_generation: 0, terminal_active: no, options: fz_initial_state__fis_options}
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
    set fz_initial_state__fis_state.exact to fz_get_field(fz_initial_state__fis_options, "exact", no)
    set fz_initial_state__fis_state.case_mode to fz_get_field(fz_initial_state__fis_options, "case_mode", "smart")
    set fz_initial_state__fis_state.no_sort to fz_get_field(fz_initial_state__fis_options, "no_sort", no)
    set fz_initial_state__fis_state.cycle to fz_get_field(fz_initial_state__fis_options, "cycle", no)
    set fz_initial_state__fis_state.chunk_size to fz_get_field(fz_initial_state__fis_options, "chunk_size", 0)
    set fz_initial_state__fis_state.workers to fz_get_field(fz_initial_state__fis_options, "workers", 1)
    set fz_initial_state__fis_state.max_results to fz_get_field(fz_initial_state__fis_options, "max_results", 0)
    set fz_initial_state__fis_state.expect_keys to fz_get_field(fz_initial_state__fis_options, "expect_keys", [])
    set fz_initial_state__fis_state.preview_command to fz_get_field(fz_initial_state__fis_options, "preview_command", "")
    set fz_initial_state__fis_state.candidate_limit to fz_get_field(fz_initial_state__fis_options, "candidate_limit", FZ_DEFAULT_CANDIDATE_LIMIT)
    set fz_initial_state__fis_state.candidates_dropped to fz_get_field(fz_initial_state__fis_options, "candidates_dropped", 0)
    set fz_initial_state__fis_state.redraw_due_ms to fz_get_field(fz_initial_state__fis_options, "redraw_ms", FZ_DEFAULT_REDRAW_MS)
    if fz_initial_state__fis_state.no_sort is yes then
        set fz_initial_state__fis_state.sort_mode to "index"
    end
    set fz_initial_state__fis_state.page_size to fz_page_size(fz_initial_state__fis_state.height)
    set fz_initial_state__fis_filter_options to {exact: fz_initial_state__fis_state.exact, case_mode: fz_initial_state__fis_state.case_mode, no_sort: fz_initial_state__fis_state.no_sort, chunk_size: fz_initial_state__fis_state.chunk_size, workers: fz_initial_state__fis_state.workers, max_results: fz_initial_state__fis_state.max_results}
    if fz_should_lazy(fz_initial_state__fis_candidates, fz_initial_state__fis_options, "", fz_initial_state__fis_state.sort_mode) is yes then
        set fz_initial_state__fis_state.lazy to yes
        set fz_initial_state__fis_state.matched to fz_effective_total(length(fz_initial_state__fis_candidates), fz_initial_state__fis_options)
        set fz_initial_state__fis_state.filtered to fz_make_result_range(fz_initial_state__fis_candidates, 0, fz_min(fz_initial_state__fis_state.matched, fz_initial_state__fis_state.page_size + FZ_LAZY_OVERSCAN))
    else
        set fz_initial_state__fis_state.filtered to fz_filter_with_options(fz_initial_state__fis_candidates, "", fz_initial_state__fis_filter_options)
        set fz_initial_state__fis_state.matched to length(fz_initial_state__fis_state.filtered)
    end
    return fz_ensure_visible(fz_initial_state__fis_state)
end
to fz_control_char_table()
    set fz_control_char_table__table to ""
    set fz_control_char_table__i to 0
    while fz_control_char_table__i < 32
        set fz_control_char_table__table to fz_control_char_table__table + bytes.text([fz_control_char_table__i])
        set fz_control_char_table__i to fz_control_char_table__i + 1
    end
    set fz_control_char_table__table to fz_control_char_table__table + bytes.text([127])
    give back fz_control_char_table__table
end
to fz_sanitize_screen_text(fz_sanitize_screen_text__fst_text)
    set fz_sanitize_screen_text__fst_value to fz_text_value(fz_sanitize_screen_text__fst_text)
    set fz_sanitize_screen_text__fst_controls to fz_control_char_table()
    set fz_sanitize_screen_text__fst_out to ""
    set fz_sanitize_screen_text__fst_i to 0
    while fz_sanitize_screen_text__fst_i < length(fz_sanitize_screen_text__fst_value)
        set fz_sanitize_screen_text__fst_char to fz_char_at(fz_sanitize_screen_text__fst_value, fz_sanitize_screen_text__fst_i)
        if text.contains(fz_sanitize_screen_text__fst_controls, fz_sanitize_screen_text__fst_char) is no then
            set fz_sanitize_screen_text__fst_out to fz_sanitize_screen_text__fst_out + fz_sanitize_screen_text__fst_char
        else if fz_sanitize_screen_text__fst_char is "\t" then
            set fz_sanitize_screen_text__fst_out to fz_sanitize_screen_text__fst_out + "    "
        else
            set fz_sanitize_screen_text__fst_out to fz_sanitize_screen_text__fst_out + "?"
        end
        set fz_sanitize_screen_text__fst_i to fz_sanitize_screen_text__fst_i + 1
    end
    give back fz_sanitize_screen_text__fst_out
end
// ---- Streaming preview protocol -----------------------------------------
to fz_preview_expand(fz_preview_expand__fpe_template, fz_preview_expand__fpe_item, fz_preview_expand__fpe_query)
    set fz_preview_expand__fpe_text to to_text(fz_preview_expand__fpe_template)
    set fz_preview_expand__fpe_out to ""
    set fz_preview_expand__fpe_i to 0
    while fz_preview_expand__fpe_i < length(fz_preview_expand__fpe_text)
        set fz_preview_expand__fpe_char to fz_char_at(fz_preview_expand__fpe_text, fz_preview_expand__fpe_i)
        if fz_preview_expand__fpe_char is not FZ_LBRACE then
            set fz_preview_expand__fpe_out to fz_preview_expand__fpe_out + fz_preview_expand__fpe_char
            set fz_preview_expand__fpe_i to fz_preview_expand__fpe_i + 1
        else
            set fz_preview_expand__fpe_rest to text.slice(fz_preview_expand__fpe_text, fz_preview_expand__fpe_i, length(fz_preview_expand__fpe_text) - fz_preview_expand__fpe_i)
            set fz_preview_expand__fpe_close to text.index_of(fz_preview_expand__fpe_rest, FZ_RBRACE)
            if fz_preview_expand__fpe_close is nothing then
                set fz_preview_expand__fpe_out to fz_preview_expand__fpe_out + fz_preview_expand__fpe_char
                set fz_preview_expand__fpe_i to fz_preview_expand__fpe_i + 1
            else
                set fz_preview_expand__fpe_name to text.slice(fz_preview_expand__fpe_text, fz_preview_expand__fpe_i + 1, fz_preview_expand__fpe_close - 1)
                set fz_preview_expand__fpe_value to nothing
                if fz_preview_expand__fpe_name is "" or fz_preview_expand__fpe_name is "+" or fz_preview_expand__fpe_name is "0" then
                    set fz_preview_expand__fpe_value to fz_shell_quote(fz_preview_expand__fpe_item)
                else if fz_preview_expand__fpe_name is "r" or fz_preview_expand__fpe_name is "+r" then
                    set fz_preview_expand__fpe_value to to_text(fz_preview_expand__fpe_item)
                else if fz_preview_expand__fpe_name is "q" then
                    set fz_preview_expand__fpe_value to fz_shell_quote(fz_preview_expand__fpe_query)
                else if fz_preview_expand__fpe_name is "qr" then
                    set fz_preview_expand__fpe_value to to_text(fz_preview_expand__fpe_query)
                else if fz_preview_expand__fpe_name is "n" then
                    set fz_preview_expand__fpe_value to "1"
                else if fz_preview_expand__fpe_name is "index" then
                    set fz_preview_expand__fpe_value to "0"
                end
                if fz_preview_expand__fpe_value is nothing then
                    set fz_preview_expand__fpe_out to fz_preview_expand__fpe_out + text.slice(fz_preview_expand__fpe_text, fz_preview_expand__fpe_i, fz_preview_expand__fpe_close + 1)
                else
                    set fz_preview_expand__fpe_out to fz_preview_expand__fpe_out + to_text(fz_preview_expand__fpe_value)
                end
                set fz_preview_expand__fpe_i to fz_preview_expand__fpe_i + fz_preview_expand__fpe_close + 1
            end
        end
    end
    give back fz_preview_expand__fpe_out
end
to fz_preview_request(fz_preview_request__fpr_state, fz_preview_request__fpr_template)
    set fz_preview_request__fpr_item to fz_current_item(fz_preview_request__fpr_state)
    set fz_preview_request__fpr_generation to fz_get_field(fz_preview_request__fpr_state, "preview_generation", 0) + 1
    set fz_preview_request__fpr_state.preview_generation to fz_preview_request__fpr_generation
    set fz_preview_request__fpr_state.preview_cleanup_pending to yes
    set fz_preview_request__fpr_state.preview_interrupted to no
    set fz_preview_request__fpr_state.preview_output to nothing
    set fz_preview_request__fpr_state.preview_output_generation to 0
    set fz_preview_request__fpr_state.preview_output_item to fz_preview_request__fpr_item
    set fz_preview_request__fpr_command to fz_preview_expand(fz_preview_request__fpr_template, fz_preview_request__fpr_item, fz_get_field(fz_preview_request__fpr_state, "query", ""))
    give back {ok: yes, state: fz_preview_request__fpr_state, generation: fz_preview_request__fpr_generation, item: fz_preview_request__fpr_item, command: fz_preview_request__fpr_command}
end
to fz_preview_apply(fz_preview_apply__fpa_state, fz_preview_apply__fpa_generation, fz_preview_apply__fpa_item, fz_preview_apply__fpa_output)
    set fz_preview_apply__fpa_current to fz_get_field(fz_preview_apply__fpa_state, "preview_generation", 0)
    if fz_preview_apply__fpa_generation is not fz_preview_apply__fpa_current then
        give back {ok: yes, state: fz_preview_apply__fpa_state, applied: no, stale: yes, generation: fz_preview_apply__fpa_generation, current: fz_preview_apply__fpa_current}
    end
    set fz_preview_apply__fpa_expected to fz_get_field(fz_preview_apply__fpa_state, "preview_output_item", nothing)
    if fz_preview_apply__fpa_expected is not nothing and fz_preview_apply__fpa_item is not fz_preview_apply__fpa_expected then
        give back {ok: yes, state: fz_preview_apply__fpa_state, applied: no, stale: yes, generation: fz_preview_apply__fpa_generation, current: fz_preview_apply__fpa_current}
    end
    set fz_preview_apply__fpa_state.preview_output to fz_preview_apply__fpa_output
    set fz_preview_apply__fpa_state.preview_output_generation to fz_preview_apply__fpa_generation
    set fz_preview_apply__fpa_state.preview_output_item to fz_preview_apply__fpa_item
    set fz_preview_apply__fpa_state.preview_cleanup_pending to no
    set fz_preview_apply__fpa_state.preview_interrupted to no
    give back {ok: yes, state: fz_preview_apply__fpa_state, applied: yes, stale: no, generation: fz_preview_apply__fpa_generation, current: fz_preview_apply__fpa_current}
end
to fz_preview_interrupt(fz_preview_interrupt__fpi_state)
    set fz_preview_interrupt__fpi_state.preview_generation to fz_get_field(fz_preview_interrupt__fpi_state, "preview_generation", 0) + 1
    set fz_preview_interrupt__fpi_state.preview_cleanup_pending to yes
    set fz_preview_interrupt__fpi_state.preview_interrupted to yes
    set fz_preview_interrupt__fpi_state.preview_output to nothing
    set fz_preview_interrupt__fpi_state.preview_output_generation to 0
    give back fz_preview_interrupt__fpi_state
end
to fz_preview_command_lines(fz_preview_command_lines__fpcl_state)
    set fz_preview_command_lines__fpcl_output to fz_get_field(fz_preview_command_lines__fpcl_state, "preview_output", nothing)
    if fz_preview_command_lines__fpcl_output is nothing then
        if fz_get_field(fz_preview_command_lines__fpcl_state, "preview_interrupted", no) is yes then
            give back [FZ_STREAM_PREVIEW_INTERRUPTED]
        end
        give back [FZ_STREAM_PREVIEW_PENDING]
    end
    set fz_preview_command_lines__fpcl_text to fz_sanitize_screen_text(fz_preview_command_lines__fpcl_output)
    if fz_preview_command_lines__fpcl_text is "" then
        give back [FZ_STREAM_PREVIEW_EMPTY]
    end
    give back text.split(fz_preview_command_lines__fpcl_text, "\n")
end
// ---- Streaming selector -------------------------------------------------
to fz_bound_candidates(fz_bound_candidates__fbc_candidates, fz_bound_candidates__fbc_limit)
    set fz_bound_candidates__fbc_out to fz_bound_candidates__fbc_candidates
    set fz_bound_candidates__fbc_dropped to 0
    if fz_bound_candidates__fbc_limit > 0 and length(fz_bound_candidates__fbc_out) > fz_bound_candidates__fbc_limit then
        set fz_bound_candidates__fbc_dropped to length(fz_bound_candidates__fbc_out) - fz_bound_candidates__fbc_limit
        set fz_bound_candidates__fbc_out to fz_slice(fz_bound_candidates__fbc_out, fz_bound_candidates__fbc_dropped, fz_bound_candidates__fbc_limit)
    end
    give back {candidates: fz_bound_candidates__fbc_out, dropped: fz_bound_candidates__fbc_dropped}
end
to fz_stream_state_with_options(fz_stream_state__fss_limit, fz_stream_state__fss_options)
    set fz_stream_state__fss_limit to fz_get_field(fz_stream_state__fss_options, "candidate_limit", fz_stream_state__fss_limit)
    if is_number(fz_stream_state__fss_limit) is no then
        set fz_stream_state__fss_limit to FZ_DEFAULT_CANDIDATE_LIMIT
    end
    if fz_stream_state__fss_limit < 0 then
        set fz_stream_state__fss_limit to 0
    end
    give back {candidates: [], seen: 0, dropped: 0, limit: fz_stream_state__fss_limit, query: "", filtered: [], selected: [], cursor: 0, matched: 0, multi: fz_get_field(fz_stream_state__fss_options, "multi", yes), print_query: fz_get_field(fz_stream_state__fss_options, "print_query", no), print0: fz_get_field(fz_stream_state__fss_options, "print0", no), exact: fz_get_field(fz_stream_state__fss_options, "exact", no), case_mode: fz_get_field(fz_stream_state__fss_options, "case_mode", "smart"), no_sort: fz_get_field(fz_stream_state__fss_options, "no_sort", no), max_results: fz_get_field(fz_stream_state__fss_options, "max_results", 0), dirty: yes, redraw_pending: yes, redraw_due_ms: fz_get_field(fz_stream_state__fss_options, "redraw_ms", FZ_DEFAULT_REDRAW_MS), last_redraw_ms: 0, render_generation: 0, generation: 0, width: fz_get_field(fz_stream_state__fss_options, "width", FZ_DEFAULT_WIDTH), height: fz_get_field(fz_stream_state__fss_options, "height", FZ_DEFAULT_HEIGHT), preview_generation: 0, preview_cleanup_pending: no, preview_interrupted: no, preview_output: nothing, preview_output_generation: 0, preview_output_item: nothing, preview_command: fz_get_field(fz_stream_state__fss_options, "preview_command", ""), resize_generation: 0}
end
to fz_stream_state(fz_stream_state__fss_limit)
    give back fz_stream_state_with_options(fz_stream_state__fss_limit, {})
end
to fz_stream_push(fz_stream_state__fsp_state, fz_stream_state__fsp_line)
    set fz_stream_state__fsp_state.candidates to push(fz_stream_state__fsp_state.candidates, fz_stream_state__fsp_line)
    set fz_stream_state__fsp_state.seen to fz_stream_state__fsp_state.seen + 1
    set fz_stream_state__fsp_state.generation to fz_stream_state__fsp_state.generation + 1
    set fz_stream_state__fsp_state.dirty to yes
    set fz_stream_state__fsp_state.redraw_pending to yes
    set fz_stream_state__fsp_limit to fz_get_field(fz_stream_state__fsp_state, "limit", FZ_DEFAULT_CANDIDATE_LIMIT)
    if fz_stream_state__fsp_limit > 0 and length(fz_stream_state__fsp_state.candidates) > fz_stream_state__fsp_limit then
        set fz_stream_state__fsp_drop to length(fz_stream_state__fsp_state.candidates) - fz_stream_state__fsp_limit
        set fz_stream_state__fsp_state.candidates to fz_slice(fz_stream_state__fsp_state.candidates, fz_stream_state__fsp_drop, fz_stream_state__fsp_limit)
        set fz_stream_state__fsp_state.dropped to fz_get_field(fz_stream_state__fsp_state, "dropped", 0) + fz_stream_state__fsp_drop
        set fz_stream_state__fsp_state.selected to []
    end
    give back fz_stream_state__fsp_state
end
to fz_stream_push_many(fz_stream_state__fspm_state, fz_stream_state__fspm_lines)
    set fz_stream_state__fspm_current to fz_stream_state__fspm_state
    for each fz_stream_state__fspm_line in fz_stream_state__fspm_lines
        set fz_stream_state__fspm_current to fz_stream_push(fz_stream_state__fspm_current, fz_stream_state__fspm_line)
    end
    give back fz_stream_state__fspm_current
end
to fz_stream_filter_options(fz_stream_filter_options__fsf_state)
    give back {exact: fz_get_field(fz_stream_filter_options__fsf_state, "exact", no), case_mode: fz_get_field(fz_stream_filter_options__fsf_state, "case_mode", "smart"), no_sort: fz_get_field(fz_stream_filter_options__fsf_state, "no_sort", no), max_results: fz_get_field(fz_stream_filter_options__fsf_state, "max_results", 0)}
end
to fz_stream_query(fz_stream_query__fsq_state, fz_stream_query__fsq_query)
    set fz_stream_query__fsq_state.query to fz_stream_query__fsq_query
    set fz_stream_query__fsq_state.filtered to fz_filter_with_options(fz_stream_query__fsq_state.candidates, fz_stream_query__fsq_query, fz_stream_filter_options(fz_stream_query__fsq_state))
    set fz_stream_query__fsq_state.matched to length(fz_stream_query__fsq_state.filtered)
    set fz_stream_query__fsq_state.cursor to 0
    set fz_stream_query__fsq_state.dirty to yes
    set fz_stream_query__fsq_state.redraw_pending to yes
    give back fz_stream_query__fsq_state
end
to fz_stream_toggle(fz_stream_toggle__fst_state, fz_stream_toggle__fst_index)
    if fz_stream_toggle__fst_index < 0 or fz_stream_toggle__fst_index >= length(fz_stream_toggle__fst_state.filtered) then
        give back fz_stream_toggle__fst_state
    end
    set fz_stream_toggle__fst_result to fz_stream_toggle__fst_state.filtered[fz_stream_toggle__fst_index]
    set fz_stream_toggle__fst_found to nothing
    set fz_stream_toggle__fst_at to 0
    for each fz_stream_toggle__fst_entry in fz_stream_toggle__fst_state.selected
        if fz_stream_toggle__fst_entry.index is fz_stream_toggle__fst_result.index then
            set fz_stream_toggle__fst_found to fz_stream_toggle__fst_at
        end
        set fz_stream_toggle__fst_at to fz_stream_toggle__fst_at + 1
    end
    if fz_stream_toggle__fst_found is not nothing then
        set fz_stream_toggle__fst_state.selected to fz_remove_at(fz_stream_toggle__fst_state.selected, fz_stream_toggle__fst_found)
    else
        if fz_get_field(fz_stream_toggle__fst_state, "multi", yes) is no then
            set fz_stream_toggle__fst_state.selected to []
        end
        set fz_stream_toggle__fst_state.selected to push(fz_stream_toggle__fst_state.selected, {item: fz_stream_toggle__fst_result.item, index: fz_stream_toggle__fst_result.index})
    end
    give back fz_stream_toggle__fst_state
end
to fz_stream_output_items(fz_stream_output_items__fsi_state)
    if length(fz_stream_output_items__fsi_state.selected) > 0 then
        give back map(fz_stream_output_items__fsi_state.selected, to(fz_stream_output_items__fsi_entry) give back fz_stream_output_items__fsi_entry.item end)
    end
    if length(fz_stream_output_items__fsi_state.filtered) is 0 then
        give back []
    end
    set fz_stream_output_items__fsi_current to fz_clamp(fz_get_field(fz_stream_output_items__fsi_state, "cursor", 0), 0, length(fz_stream_output_items__fsi_state.filtered) - 1)
    give back [fz_stream_output_items__fsi_state.filtered[fz_stream_output_items__fsi_current].item]
end
to fz_stream_accept(fz_stream_accept__fsa_state)
    set fz_stream_accept__fsa_items to fz_stream_output_items(fz_stream_accept__fsa_state)
    set fz_stream_accept__fsa_lines to []
    if fz_get_field(fz_stream_accept__fsa_state, "print_query", no) is yes then
        set fz_stream_accept__fsa_lines to push(fz_stream_accept__fsa_lines, fz_stream_accept__fsa_state.query)
    end
    for each fz_stream_accept__fsa_item in fz_stream_accept__fsa_items
        set fz_stream_accept__fsa_lines to push(fz_stream_accept__fsa_lines, to_text(fz_stream_accept__fsa_item))
    end
    set fz_stream_accept__fsa_separator to "\n"
    if fz_get_field(fz_stream_accept__fsa_state, "print0", no) is yes then
        set fz_stream_accept__fsa_separator to FZ_NUL
    end
    give back {ok: yes, accepted: yes, output: text.join(fz_stream_accept__fsa_lines, fz_stream_accept__fsa_separator), count: length(fz_stream_accept__fsa_items), items: fz_stream_accept__fsa_items, stale: no}
end
to fz_stream_redraw_due(fz_stream_redraw_due__fsrd_state, fz_stream_redraw_due__fsrd_now_ms)
    if fz_get_field(fz_stream_redraw_due__fsrd_state, "redraw_pending", yes) is no then
        give back no
    end
    set fz_stream_redraw_due__fsrd_interval to fz_get_field(fz_stream_redraw_due__fsrd_state, "redraw_due_ms", FZ_DEFAULT_REDRAW_MS)
    if fz_stream_redraw_due__fsrd_interval <= 0 then
        give back yes
    end
    set fz_stream_redraw_due__fsrd_last to fz_get_field(fz_stream_redraw_due__fsrd_state, "last_redraw_ms", 0)
    if fz_stream_redraw_due__fsrd_last <= 0 then
        give back yes
    end
    give back fz_stream_redraw_due__fsrd_now_ms - fz_stream_redraw_due__fsrd_last >= fz_stream_redraw_due__fsrd_interval
end
to fz_stream_mark_redrawn(fz_stream_mark_redrawn__fsmr_state, fz_stream_mark_redrawn__fsmr_now_ms)
    set fz_stream_mark_redrawn__fsmr_state.last_redraw_ms to fz_stream_mark_redrawn__fsmr_now_ms
    set fz_stream_mark_redrawn__fsmr_state.redraw_pending to no
    set fz_stream_mark_redrawn__fsmr_state.dirty to no
    set fz_stream_mark_redrawn__fsmr_state.render_generation to fz_get_field(fz_stream_mark_redrawn__fsmr_state, "render_generation", 0) + 1
    give back fz_stream_mark_redrawn__fsmr_state
end
to fz_stream_resize(fz_stream_resize__fsr_state, fz_stream_resize__fsr_width, fz_stream_resize__fsr_height)
    set fz_stream_resize__fsr_state.width to fz_clamp(fz_stream_resize__fsr_width, 20, FZ_MAX_LAYOUT_NUMBER)
    set fz_stream_resize__fsr_state.height to fz_clamp(fz_stream_resize__fsr_height, 5, FZ_MAX_LAYOUT_NUMBER)
    set fz_stream_resize__fsr_state.preview_generation to fz_get_field(fz_stream_resize__fsr_state, "preview_generation", 0) + 1
    set fz_stream_resize__fsr_state.preview_cleanup_pending to yes
    set fz_stream_resize__fsr_state.preview_interrupted to no
    set fz_stream_resize__fsr_state.preview_output to nothing
    set fz_stream_resize__fsr_state.preview_output_generation to 0
    set fz_stream_resize__fsr_state.resize_generation to fz_get_field(fz_stream_resize__fsr_state, "resize_generation", 0) + 1
    set fz_stream_resize__fsr_state.redraw_pending to yes
    set fz_stream_resize__fsr_state.dirty to yes
    give back fz_stream_resize__fsr_state
end
to fz_stream_render(fz_stream_render__fsr_state)
    set fz_stream_render__fsr_lines to []
    set fz_stream_render__fsr_width to fz_get_field(fz_stream_render__fsr_state, "width", FZ_DEFAULT_WIDTH)
    set fz_stream_render__fsr_header to fz_sanitize_screen_text(FZ_APP_NAME + " " + FZ_APP_VERSION + "  " + to_text(fz_get_field(fz_stream_render__fsr_state, "matched", 0)) + "/" + to_text(length(fz_get_field(fz_stream_render__fsr_state, "candidates", []))) + "  dropped " + to_text(fz_get_field(fz_stream_render__fsr_state, "dropped", 0)))
    set fz_stream_render__fsr_lines to push(fz_stream_render__fsr_lines, fz_fit(fz_stream_render__fsr_header, fz_stream_render__fsr_width))
    set fz_stream_render__fsr_lines to push(fz_stream_render__fsr_lines, fz_fit("> " + fz_sanitize_screen_text(fz_get_field(fz_stream_render__fsr_state, "query", "")), fz_stream_render__fsr_width))
    set fz_stream_render__fsr_rows to fz_get_field(fz_stream_render__fsr_state, "height", FZ_DEFAULT_HEIGHT) - 4
    if fz_stream_render__fsr_rows < 1 then
        set fz_stream_render__fsr_rows to 1
    end
    set fz_stream_render__fsr_filtered to fz_get_field(fz_stream_render__fsr_state, "filtered", [])
    if length(fz_stream_render__fsr_filtered) is 0 then
        set fz_stream_render__fsr_lines to push(fz_stream_render__fsr_lines, fz_fit("(no matches)", fz_stream_render__fsr_width))
    else
        set fz_stream_render__fsr_cursor to fz_clamp(fz_get_field(fz_stream_render__fsr_state, "cursor", 0), 0, length(fz_stream_render__fsr_filtered) - 1)
        set fz_stream_render__fsr_i to 0
        while fz_stream_render__fsr_i < fz_stream_render__fsr_rows and fz_stream_render__fsr_i < length(fz_stream_render__fsr_filtered)
            set fz_stream_render__fsr_marker to "  "
            if fz_stream_render__fsr_i is fz_stream_render__fsr_cursor then
                set fz_stream_render__fsr_marker to "> "
            end
            set fz_stream_render__fsr_lines to push(fz_stream_render__fsr_lines, fz_fit(fz_stream_render__fsr_marker + fz_sanitize_screen_text(fz_stream_render__fsr_filtered[fz_stream_render__fsr_i].item), fz_stream_render__fsr_width))
            set fz_stream_render__fsr_i to fz_stream_render__fsr_i + 1
        end
    end
    if fz_get_field(fz_stream_render__fsr_state, "preview_command", "") is not "" and fz_stream_render__fsr_width >= 72 then
        set fz_stream_render__fsr_preview to fz_preview_command_lines(fz_stream_render__fsr_state)
        set fz_stream_render__fsr_left to fz_max(24, math.floor(fz_stream_render__fsr_width * 45 / 100))
        set fz_stream_render__fsr_right to fz_stream_render__fsr_width - fz_stream_render__fsr_left - 3
        set fz_stream_render__fsr_base to fz_slice(fz_stream_render__fsr_lines, 0, 2)
        set fz_stream_render__fsr_i to 0
        while fz_stream_render__fsr_i < fz_stream_render__fsr_rows
            set fz_stream_render__fsr_left_text to ""
            if fz_stream_render__fsr_i + 2 < length(fz_stream_render__fsr_lines) then
                set fz_stream_render__fsr_left_text to fz_stream_render__fsr_lines[fz_stream_render__fsr_i + 2]
            end
            set fz_stream_render__fsr_right_text to ""
            if fz_stream_render__fsr_i < length(fz_stream_render__fsr_preview) then
                set fz_stream_render__fsr_right_text to fz_stream_render__fsr_preview[fz_stream_render__fsr_i]
            end
            set fz_stream_render__fsr_base to push(fz_stream_render__fsr_base, fz_fit(fz_stream_render__fsr_left_text, fz_stream_render__fsr_left) + " | " + fz_fit(fz_stream_render__fsr_right_text, fz_stream_render__fsr_right))
            set fz_stream_render__fsr_i to fz_stream_render__fsr_i + 1
        end
        set fz_stream_render__fsr_lines to fz_stream_render__fsr_base
    end
    give back text.join(fz_stream_render__fsr_lines, "\n")
end
to fz_non_tty_output(fz_non_tty_output__fnt_text, fz_non_tty_output__fnt_query, fz_non_tty_output__fnt_options)
    set fz_non_tty_output__fnt_read0 to fz_get_field(fz_non_tty_output__fnt_options, "read0", no)
    set fz_non_tty_output__fnt_candidates to fz_split_records(fz_non_tty_output__fnt_text, fz_non_tty_output__fnt_read0)
    set fz_non_tty_output__fnt_bound to fz_bound_candidates(fz_non_tty_output__fnt_candidates, fz_get_field(fz_non_tty_output__fnt_options, "candidate_limit", FZ_DEFAULT_CANDIDATE_LIMIT))
    set fz_non_tty_output__fnt_filter_options to {exact: fz_get_field(fz_non_tty_output__fnt_options, "exact", no), case_mode: fz_get_field(fz_non_tty_output__fnt_options, "case_mode", "smart"), no_sort: fz_get_field(fz_non_tty_output__fnt_options, "no_sort", no), max_results: fz_get_field(fz_non_tty_output__fnt_options, "max_results", 0), chunk_size: fz_get_field(fz_non_tty_output__fnt_options, "chunk_size", 0), workers: fz_get_field(fz_non_tty_output__fnt_options, "workers", 1)}
    set fz_non_tty_output__fnt_results to fz_filter_with_options(fz_non_tty_output__fnt_bound.candidates, fz_non_tty_output__fnt_query, fz_non_tty_output__fnt_filter_options)
    set fz_non_tty_output__fnt_items to map(fz_non_tty_output__fnt_results, to(fz_non_tty_output__fnt_result) give back fz_non_tty_output__fnt_result.item end)
    set fz_non_tty_output__fnt_lines to []
    if fz_get_field(fz_non_tty_output__fnt_options, "print_query", no) is yes then
        set fz_non_tty_output__fnt_lines to push(fz_non_tty_output__fnt_lines, fz_non_tty_output__fnt_query)
    end
    for each fz_non_tty_output__fnt_item in fz_non_tty_output__fnt_items
        set fz_non_tty_output__fnt_lines to push(fz_non_tty_output__fnt_lines, to_text(fz_non_tty_output__fnt_item))
    end
    set fz_non_tty_output__fnt_separator to "\n"
    if fz_get_field(fz_non_tty_output__fnt_options, "print0", no) is yes then
        set fz_non_tty_output__fnt_separator to FZ_NUL
    end
    set fz_non_tty_output__fnt_status to "match"
    set fz_non_tty_output__fnt_exit_code to 0
    if length(fz_non_tty_output__fnt_items) is 0 then
        set fz_non_tty_output__fnt_status to "no-match"
        set fz_non_tty_output__fnt_exit_code to 1
    end
    give back {ok: yes, output: text.join(fz_non_tty_output__fnt_lines, fz_non_tty_output__fnt_separator), count: length(fz_non_tty_output__fnt_items), items: fz_non_tty_output__fnt_items, candidates: fz_non_tty_output__fnt_bound.candidates, seen: length(fz_non_tty_output__fnt_candidates), dropped: fz_non_tty_output__fnt_bound.dropped, terminal_sequences: no, status: fz_non_tty_output__fnt_status, exit_code: fz_non_tty_output__fnt_exit_code}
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
    set fz_list_row__flr_raw to to_text(fz_list_row__flr_result.item)
    set fz_list_row__flr_text to fz_sanitize_screen_text(fz_list_row__flr_raw)
    if fz_list_row__flr_state.color is yes then
        set fz_list_row__flr_positions to fz_list_row__flr_result.positions
        if length(fz_list_row__flr_text) is not length(fz_list_row__flr_raw) then
            set fz_list_row__flr_positions to []
        end
        set fz_list_row__flr_text to fz_highlight(fz_list_row__flr_text, fz_list_row__flr_positions, yes)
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
    set fz_render__frn_matched to fz_matched_count(fz_render__frn_state)
    set fz_render__frn_header to fz_render__frn_state.header
    if fz_render__frn_header is "" then
        set fz_render__frn_header to FZ_APP_NAME + " " + FZ_APP_VERSION
    end
    set fz_render__frn_header to fz_sanitize_screen_text(fz_render__frn_header) + "  " + to_text(fz_render__frn_matched) + "/" + to_text(fz_render__frn_total) + "  selected " + to_text(fz_selection_count(fz_render__frn_state))
    if fz_render__frn_state.sort_mode is not "score" then
        set fz_render__frn_header to fz_render__frn_header + "  sort:" + fz_render__frn_state.sort_mode
    end
    set fz_render__frn_lines to push(fz_render__frn_lines, fz_fit(fz_render__frn_header, fz_render__frn_state.width))
    set fz_render__frn_lines to push(fz_render__frn_lines, fz_fit(fz_sanitize_screen_text(fz_render__frn_state.prompt) + fz_sanitize_screen_text(fz_render__frn_state.query), fz_render__frn_state.width))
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
        if fz_get_field(fz_render__frn_state, "preview_command", "") is not "" then
            set fz_render__frn_preview_lines to fz_preview_command_lines(fz_render__frn_state)
            set fz_render__frn_output_item to fz_get_field(fz_render__frn_state, "preview_output_item", nothing)
            set fz_render__frn_output_generation to fz_get_field(fz_render__frn_state, "preview_output_generation", 0)
            if fz_render__frn_output_item is not nothing and (fz_render__frn_preview_item is not fz_render__frn_output_item or fz_render__frn_output_generation is not fz_get_field(fz_render__frn_state, "preview_generation", 0)) then
                set fz_render__frn_preview_lines to [FZ_STREAM_PREVIEW_PENDING]
            end
        else
            set fz_render__frn_preview to fz_render_preview(fz_render__frn_preview_item, fz_render__frn_preview_options)
            set fz_render__frn_preview_lines to text.split(fz_render__frn_preview, "\n")
        end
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
    set fz_render__frn_lines to push(fz_render__frn_lines, fz_fit(fz_sanitize_screen_text(fz_render__frn_status), fz_render__frn_state.width))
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
to fz_alternate_screen_enter()
    give back FZ_ESC + "[?1049h" + FZ_ESC + "[H" + FZ_ESC + "[?25l"
end
to fz_alternate_screen_leave()
    give back FZ_ESC + "[?25h" + FZ_ESC + "[?1049l"
end
to fz_record_with(fz_record_with__rw_field_record, fz_record_with__rw_name, fz_record_with__rw_value)
    set fz_record_with__rw_keys to keys(fz_record_with__rw_field_record)
    set fz_record_with__rw_values to values(fz_record_with__rw_field_record)
    set fz_record_with__rw_out to []
    set fz_record_with__rw_i to 0
    set fz_record_with__rw_found to no
    while fz_record_with__rw_i < length(fz_record_with__rw_keys)
        if fz_record_with__rw_keys[fz_record_with__rw_i] is fz_record_with__rw_name then
            set fz_record_with__rw_out to push(fz_record_with__rw_out, fz_record_with__rw_value)
            set fz_record_with__rw_found to yes
        else
            set fz_record_with__rw_out to push(fz_record_with__rw_out, fz_record_with__rw_values[fz_record_with__rw_i])
        end
        set fz_record_with__rw_i to fz_record_with__rw_i + 1
    end
    if fz_record_with__rw_found is no then
        set fz_record_with__rw_keys to push(fz_record_with__rw_keys, fz_record_with__rw_name)
        set fz_record_with__rw_out to push(fz_record_with__rw_out, fz_record_with__rw_value)
    end
    give back collections.namedtuple(fz_record_with__rw_keys, fz_record_with__rw_out)
end
to fz_preview_begin(fz_preview_begin__pbg_state)
    set fz_preview_begin__pbg_state.preview_generation to fz_get_field(fz_preview_begin__pbg_state, "preview_generation", 0) + 1
    set fz_preview_begin__pbg_state.preview_cleanup_pending to yes
    give back fz_preview_begin__pbg_state
end
to fz_preview_cleanup(fz_preview_cleanup__pcl_state)
    set fz_preview_cleanup__pcl_killed to 0
    if fz_get_field(fz_preview_cleanup__pcl_state, "preview_cleanup_pending", no) is yes then
        set fz_preview_cleanup__pcl_killed to 1
    end
    set fz_preview_cleanup__pcl_next to fz_record_with(fz_preview_cleanup__pcl_state, "preview_cleanup_pending", no)
    give back {ok: yes, cleaned: yes, killed: fz_preview_cleanup__pcl_killed, generation: fz_get_field(fz_preview_cleanup__pcl_state, "preview_generation", 0), state: fz_preview_cleanup__pcl_next}
end
to fz_debounce_ready(fz_debounce_ready__dr_previous_ms, fz_debounce_ready__dr_now_ms, fz_debounce_ready__dr_debounce_ms)
    if fz_debounce_ready__dr_debounce_ms <= 0 then
        give back yes
    end
    if fz_debounce_ready__dr_previous_ms <= 0 then
        give back yes
    end
    give back fz_debounce_ready__dr_now_ms - fz_debounce_ready__dr_previous_ms >= fz_debounce_ready__dr_debounce_ms
end
to fz_debounce_batch(fz_debounce_batch__dbt_keys, fz_debounce_batch__dbt_debounce_ms)
    give back {keys: fz_debounce_batch__dbt_keys, count: length(fz_debounce_batch__dbt_keys), wait_ms: fz_debounce_batch__dbt_debounce_ms}
end
to fz_collect_raw_keys(fz_collect_raw_keys__crk_first)
    set fz_collect_raw_keys__crk_keys to [fz_collect_raw_keys__crk_first]
    while length(fz_collect_raw_keys__crk_keys) < FZ_RAW_DRAIN_LIMIT
        set fz_collect_raw_keys__crk_next to nothing
        try
            set fz_collect_raw_keys__crk_next to tui.poll_key([])
        catch fz_collect_raw_keys__crk_error
            set fz_collect_raw_keys__crk_next to nothing
        end
        if fz_collect_raw_keys__crk_next is nothing then
            give back fz_collect_raw_keys__crk_keys
        end
        set fz_collect_raw_keys__crk_keys to push(fz_collect_raw_keys__crk_keys, to_text(fz_collect_raw_keys__crk_next))
    end
    give back fz_collect_raw_keys__crk_keys
end
// ---- Command line --------------------------------------------------------
to fz_default_options(fz_default_options__fdo_value)
    give back {input: "", files: [], query: "", filter: nothing, bind: [], multi: yes, preview: yes, preview_lines: FZ_DEFAULT_PREVIEW_LINES, preview_offset: 0, header: "", prompt: "> ", width: FZ_DEFAULT_WIDTH, height: FZ_DEFAULT_HEIGHT, color: no, print_query: no, print0: no, select_all: no, output_file: "", help: no, version: no, stdin_text: nothing, error: nothing, read0: no, exact: no, case_mode: "smart", no_sort: no, cycle: no, unique: no, tac: no, header_lines: 0, expect_keys: [], history: "", history_limit: FZ_DEFAULT_HISTORY_LIMIT, chunk_size: 0, workers: 1, backup: no, ignore_missing: no, max_input_bytes: 0, max_results: 0, walk: [], walk_depth: FZ_WALK_DEFAULT_DEPTH, walk_hidden: no, walk_dirs: no, walk_exclude: [], debounce_ms: FZ_DEFAULT_DEBOUNCE_MS, tui_mode: "line", history_clear: no, history_verify: no, history_export: no, history_import: "", history_import_set: no, repair_history: no, history_recover: no, candidate_limit: FZ_DEFAULT_CANDIDATE_LIMIT, candidates_dropped: 0, preview_command: "", stream: no, redraw_ms: FZ_DEFAULT_REDRAW_MS}
end
to fz_parse_uint(fz_parse_uint__fpu_text)
    set fz_parse_uint__fpu_value to to_text(fz_parse_uint__fpu_text)
    if regex.is_match(fz_parse_uint__fpu_value, "^[0-9]+$") is no then
        give back nothing
    end
    set fz_parse_uint__fpu_number to to_number(fz_parse_uint__fpu_value)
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
to fz_extract_extras(fz_extract_extras__ext_base, fz_extract_extras__ext_arguments)
    set fz_extract_extras__ext_options to fz_extract_extras__ext_base
    set fz_extract_extras__ext_rest to []
    set fz_extract_extras__ext_i to 0
    while fz_extract_extras__ext_i < length(fz_extract_extras__ext_arguments)
        set fz_extract_extras__ext_arg to fz_extract_extras__ext_arguments[fz_extract_extras__ext_i]
        if fz_extract_extras__ext_arg is "--" then
            while fz_extract_extras__ext_i < length(fz_extract_extras__ext_arguments)
                set fz_extract_extras__ext_rest to push(fz_extract_extras__ext_rest, fz_extract_extras__ext_arguments[fz_extract_extras__ext_i])
                set fz_extract_extras__ext_i to fz_extract_extras__ext_i + 1
            end
        else
            set fz_extract_extras__ext_name to fz_extract_extras__ext_arg
            set fz_extract_extras__ext_inline to nothing
            if text.starts_with(fz_extract_extras__ext_arg, "--") then
                set fz_extract_extras__ext_eq to text.index_of(fz_extract_extras__ext_arg, "=")
                if fz_extract_extras__ext_eq is not nothing then
                    set fz_extract_extras__ext_name to text.slice(fz_extract_extras__ext_arg, 0, fz_extract_extras__ext_eq)
                    set fz_extract_extras__ext_inline to text.slice(fz_extract_extras__ext_arg, fz_extract_extras__ext_eq + 1, length(fz_extract_extras__ext_arg) - fz_extract_extras__ext_eq - 1)
                end
            end
            set fz_extract_extras__ext_handled to yes
            if fz_extract_extras__ext_name is "--walk" or fz_extract_extras__ext_name is "--walk-dir" or fz_extract_extras__ext_name is "--input-dir" or fz_extract_extras__ext_name is "--dir" or fz_extract_extras__ext_name is "-d" then
                set fz_extract_extras__ext_take to fz_take_value(fz_extract_extras__ext_arguments, fz_extract_extras__ext_i, fz_extract_extras__ext_inline, fz_extract_extras__ext_name)
                if fz_extract_extras__ext_take.error is not nothing then
                    set fz_extract_extras__ext_options.error to fz_extract_extras__ext_take.error
                    give back {options: fz_extract_extras__ext_options, rest: fz_extract_extras__ext_rest}
                end
                set fz_extract_extras__ext_options.walk to push(fz_extract_extras__ext_options.walk, fz_extract_extras__ext_take.value)
                set fz_extract_extras__ext_i to fz_extract_extras__ext_take.next
            else if fz_extract_extras__ext_name is "--walk-depth" or fz_extract_extras__ext_name is "--max-depth" then
                set fz_extract_extras__ext_take to fz_take_value(fz_extract_extras__ext_arguments, fz_extract_extras__ext_i, fz_extract_extras__ext_inline, fz_extract_extras__ext_name)
                if fz_extract_extras__ext_take.error is not nothing then
                    set fz_extract_extras__ext_options.error to fz_extract_extras__ext_take.error
                    give back {options: fz_extract_extras__ext_options, rest: fz_extract_extras__ext_rest}
                end
                set fz_extract_extras__ext_number to fz_parse_uint(fz_extract_extras__ext_take.value)
                if fz_extract_extras__ext_number is nothing then
                    set fz_extract_extras__ext_options.error to fz_extract_extras__ext_name + " needs a non-negative number of at most " + to_text(FZ_MAX_LAYOUT_NUMBER) + "."
                    give back {options: fz_extract_extras__ext_options, rest: fz_extract_extras__ext_rest}
                end
                if fz_extract_extras__ext_number > FZ_MAX_LAYOUT_NUMBER then
                    set fz_extract_extras__ext_options.error to fz_extract_extras__ext_name + " needs a non-negative number of at most " + to_text(FZ_MAX_LAYOUT_NUMBER) + "."
                    give back {options: fz_extract_extras__ext_options, rest: fz_extract_extras__ext_rest}
                end
                set fz_extract_extras__ext_options.walk_depth to fz_extract_extras__ext_number
                set fz_extract_extras__ext_i to fz_extract_extras__ext_take.next
            else if fz_extract_extras__ext_name is "--walk-hidden" or fz_extract_extras__ext_name is "--hidden" then
                set fz_extract_extras__ext_options.walk_hidden to yes
                set fz_extract_extras__ext_i to fz_extract_extras__ext_i + 1
            else if fz_extract_extras__ext_name is "--no-walk-hidden" or fz_extract_extras__ext_name is "--no-hidden" then
                set fz_extract_extras__ext_options.walk_hidden to no
                set fz_extract_extras__ext_i to fz_extract_extras__ext_i + 1
            else if fz_extract_extras__ext_name is "--walk-dirs" or fz_extract_extras__ext_name is "--dirs" then
                set fz_extract_extras__ext_options.walk_dirs to yes
                set fz_extract_extras__ext_i to fz_extract_extras__ext_i + 1
            else if fz_extract_extras__ext_name is "--no-walk-dirs" or fz_extract_extras__ext_name is "--no-dirs" then
                set fz_extract_extras__ext_options.walk_dirs to no
                set fz_extract_extras__ext_i to fz_extract_extras__ext_i + 1
            else if fz_extract_extras__ext_name is "--exclude" or fz_extract_extras__ext_name is "--walk-exclude" then
                set fz_extract_extras__ext_take to fz_take_value(fz_extract_extras__ext_arguments, fz_extract_extras__ext_i, fz_extract_extras__ext_inline, fz_extract_extras__ext_name)
                if fz_extract_extras__ext_take.error is not nothing then
                    set fz_extract_extras__ext_options.error to fz_extract_extras__ext_take.error
                    give back {options: fz_extract_extras__ext_options, rest: fz_extract_extras__ext_rest}
                end
                set fz_extract_extras__ext_options.walk_exclude to push(fz_extract_extras__ext_options.walk_exclude, fz_extract_extras__ext_take.value)
                set fz_extract_extras__ext_i to fz_extract_extras__ext_take.next
            else if fz_extract_extras__ext_name is "--debounce" or fz_extract_extras__ext_name is "--debounce-ms" then
                set fz_extract_extras__ext_take to fz_take_value(fz_extract_extras__ext_arguments, fz_extract_extras__ext_i, fz_extract_extras__ext_inline, fz_extract_extras__ext_name)
                if fz_extract_extras__ext_take.error is not nothing then
                    set fz_extract_extras__ext_options.error to fz_extract_extras__ext_take.error
                    give back {options: fz_extract_extras__ext_options, rest: fz_extract_extras__ext_rest}
                end
                set fz_extract_extras__ext_number to fz_parse_uint(fz_extract_extras__ext_take.value)
                if fz_extract_extras__ext_number is nothing then
                    set fz_extract_extras__ext_options.error to fz_extract_extras__ext_name + " needs a non-negative number of at most " + to_text(FZ_MAX_LAYOUT_NUMBER) + "."
                    give back {options: fz_extract_extras__ext_options, rest: fz_extract_extras__ext_rest}
                end
                if fz_extract_extras__ext_number > FZ_MAX_LAYOUT_NUMBER then
                    set fz_extract_extras__ext_options.error to fz_extract_extras__ext_name + " needs a non-negative number of at most " + to_text(FZ_MAX_LAYOUT_NUMBER) + "."
                    give back {options: fz_extract_extras__ext_options, rest: fz_extract_extras__ext_rest}
                end
                set fz_extract_extras__ext_options.debounce_ms to fz_extract_extras__ext_number
                set fz_extract_extras__ext_i to fz_extract_extras__ext_take.next
            else if fz_extract_extras__ext_name is "--candidate-limit" or fz_extract_extras__ext_name is "--candidate-history-limit" or fz_extract_extras__ext_name is "--stream-limit" or fz_extract_extras__ext_name is "--memory-limit" then
                set fz_extract_extras__ext_take to fz_take_value(fz_extract_extras__ext_arguments, fz_extract_extras__ext_i, fz_extract_extras__ext_inline, fz_extract_extras__ext_name)
                if fz_extract_extras__ext_take.error is not nothing then
                    set fz_extract_extras__ext_options.error to fz_extract_extras__ext_take.error
                    give back {options: fz_extract_extras__ext_options, rest: fz_extract_extras__ext_rest}
                end
                set fz_extract_extras__ext_number to fz_parse_uint(fz_extract_extras__ext_take.value)
                if fz_extract_extras__ext_number is nothing then
                    set fz_extract_extras__ext_options.error to fz_extract_extras__ext_name + " needs a non-negative number."
                    give back {options: fz_extract_extras__ext_options, rest: fz_extract_extras__ext_rest}
                end
                if fz_extract_extras__ext_number > FZ_MAX_INPUT_BYTES_LIMIT then
                    set fz_extract_extras__ext_options.error to fz_extract_extras__ext_name + " must be at most " + to_text(FZ_MAX_INPUT_BYTES_LIMIT) + "."
                    give back {options: fz_extract_extras__ext_options, rest: fz_extract_extras__ext_rest}
                end
                set fz_extract_extras__ext_options.candidate_limit to fz_extract_extras__ext_number
                set fz_extract_extras__ext_i to fz_extract_extras__ext_take.next
            else if fz_extract_extras__ext_name is "--preview-command" or fz_extract_extras__ext_name is "--preview-cmd" then
                set fz_extract_extras__ext_take to fz_take_value(fz_extract_extras__ext_arguments, fz_extract_extras__ext_i, fz_extract_extras__ext_inline, fz_extract_extras__ext_name)
                if fz_extract_extras__ext_take.error is not nothing then
                    set fz_extract_extras__ext_options.error to fz_extract_extras__ext_take.error
                    give back {options: fz_extract_extras__ext_options, rest: fz_extract_extras__ext_rest}
                end
                set fz_extract_extras__ext_options.preview_command to fz_extract_extras__ext_take.value
                set fz_extract_extras__ext_i to fz_extract_extras__ext_take.next
            else if fz_extract_extras__ext_name is "--redraw-ms" then
                set fz_extract_extras__ext_take to fz_take_value(fz_extract_extras__ext_arguments, fz_extract_extras__ext_i, fz_extract_extras__ext_inline, fz_extract_extras__ext_name)
                if fz_extract_extras__ext_take.error is not nothing then
                    set fz_extract_extras__ext_options.error to fz_extract_extras__ext_take.error
                    give back {options: fz_extract_extras__ext_options, rest: fz_extract_extras__ext_rest}
                end
                set fz_extract_extras__ext_number to fz_parse_uint(fz_extract_extras__ext_take.value)
                if fz_extract_extras__ext_number is nothing then
                    set fz_extract_extras__ext_options.error to fz_extract_extras__ext_name + " needs a non-negative number of at most " + to_text(FZ_MAX_LAYOUT_NUMBER) + "."
                    give back {options: fz_extract_extras__ext_options, rest: fz_extract_extras__ext_rest}
                end
                if fz_extract_extras__ext_number > FZ_MAX_LAYOUT_NUMBER then
                    set fz_extract_extras__ext_options.error to fz_extract_extras__ext_name + " needs a non-negative number of at most " + to_text(FZ_MAX_LAYOUT_NUMBER) + "."
                    give back {options: fz_extract_extras__ext_options, rest: fz_extract_extras__ext_rest}
                end
                set fz_extract_extras__ext_options.redraw_ms to fz_extract_extras__ext_number
                set fz_extract_extras__ext_i to fz_extract_extras__ext_take.next
            else if fz_extract_extras__ext_name is "--stream" or fz_extract_extras__ext_name is "--non-interactive" or fz_extract_extras__ext_name is "--no-tui" then
                set fz_extract_extras__ext_options.stream to yes
                set fz_extract_extras__ext_i to fz_extract_extras__ext_i + 1
            else if fz_extract_extras__ext_name is "--no-stream" or fz_extract_extras__ext_name is "--interactive" then
                set fz_extract_extras__ext_options.stream to no
                set fz_extract_extras__ext_i to fz_extract_extras__ext_i + 1
            else if fz_extract_extras__ext_name is "--tui" then
                set fz_extract_extras__ext_take to fz_take_value(fz_extract_extras__ext_arguments, fz_extract_extras__ext_i, fz_extract_extras__ext_inline, fz_extract_extras__ext_name)
                if fz_extract_extras__ext_take.error is not nothing then
                    set fz_extract_extras__ext_options.error to fz_extract_extras__ext_take.error
                    give back {options: fz_extract_extras__ext_options, rest: fz_extract_extras__ext_rest}
                end
                if fz_extract_extras__ext_take.value is not "line" and fz_extract_extras__ext_take.value is not "raw" and fz_extract_extras__ext_take.value is not "auto" then
                    set fz_extract_extras__ext_options.error to "--tui needs line, raw, or auto."
                    give back {options: fz_extract_extras__ext_options, rest: fz_extract_extras__ext_rest}
                end
                set fz_extract_extras__ext_options.tui_mode to fz_extract_extras__ext_take.value
                set fz_extract_extras__ext_i to fz_extract_extras__ext_take.next
            else if fz_extract_extras__ext_name is "--raw" then
                set fz_extract_extras__ext_options.tui_mode to "raw"
                set fz_extract_extras__ext_i to fz_extract_extras__ext_i + 1
            else if fz_extract_extras__ext_name is "--line" then
                set fz_extract_extras__ext_options.tui_mode to "line"
                set fz_extract_extras__ext_i to fz_extract_extras__ext_i + 1
            else
                set fz_extract_extras__ext_handled to no
            end
            if fz_extract_extras__ext_handled is no then
                set fz_extract_extras__ext_rest to push(fz_extract_extras__ext_rest, fz_extract_extras__ext_arg)
                set fz_extract_extras__ext_i to fz_extract_extras__ext_i + 1
            end
        end
    end
    give back {options: fz_extract_extras__ext_options, rest: fz_extract_extras__ext_rest}
end
to fz_parse_args(fz_parse_args__fpa_arguments)
    set fz_parse_args__fpa_extras to fz_extract_extras(fz_default_options(nothing), fz_parse_args__fpa_arguments)
    set fz_parse_args__fpa_options to fz_parse_args__fpa_extras.options
    if fz_parse_args__fpa_options.error is not nothing then
        give back fz_parse_args__fpa_options
    end
    set fz_parse_args__fpa_arguments to fz_parse_args__fpa_extras.rest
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
            else if fz_parse_args__fpa_name is "--version" or fz_parse_args__fpa_name is "-v" or fz_parse_args__fpa_name is "-V" then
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
                if fz_parse_args__fpa_number > FZ_MAX_LAYOUT_NUMBER then
                    set fz_parse_args__fpa_options.error to fz_parse_args__fpa_name + " must be at most " + to_text(FZ_MAX_LAYOUT_NUMBER) + "."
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
            else if fz_parse_args__fpa_name is "--read0" then
                set fz_parse_args__fpa_options.read0 to yes
                set fz_parse_args__fpa_i to fz_parse_args__fpa_i + 1
            else if fz_parse_args__fpa_name is "--no-read0" then
                set fz_parse_args__fpa_options.read0 to no
                set fz_parse_args__fpa_i to fz_parse_args__fpa_i + 1
            else if fz_parse_args__fpa_name is "--exact" or fz_parse_args__fpa_name is "-e" then
                set fz_parse_args__fpa_options.exact to yes
                set fz_parse_args__fpa_i to fz_parse_args__fpa_i + 1
            else if fz_parse_args__fpa_name is "--no-exact" then
                set fz_parse_args__fpa_options.exact to no
                set fz_parse_args__fpa_i to fz_parse_args__fpa_i + 1
            else if fz_parse_args__fpa_name is "--case-sensitive" then
                set fz_parse_args__fpa_options.case_mode to "sensitive"
                set fz_parse_args__fpa_i to fz_parse_args__fpa_i + 1
            else if fz_parse_args__fpa_name is "--ignore-case" then
                set fz_parse_args__fpa_options.case_mode to "insensitive"
                set fz_parse_args__fpa_i to fz_parse_args__fpa_i + 1
            else if fz_parse_args__fpa_name is "--smart-case" then
                set fz_parse_args__fpa_options.case_mode to "smart"
                set fz_parse_args__fpa_i to fz_parse_args__fpa_i + 1
            else if fz_parse_args__fpa_name is "--no-sort" then
                set fz_parse_args__fpa_options.no_sort to yes
                set fz_parse_args__fpa_i to fz_parse_args__fpa_i + 1
            else if fz_parse_args__fpa_name is "--cycle" then
                set fz_parse_args__fpa_options.cycle to yes
                set fz_parse_args__fpa_i to fz_parse_args__fpa_i + 1
            else if fz_parse_args__fpa_name is "--no-cycle" then
                set fz_parse_args__fpa_options.cycle to no
                set fz_parse_args__fpa_i to fz_parse_args__fpa_i + 1
            else if fz_parse_args__fpa_name is "--unique" then
                set fz_parse_args__fpa_options.unique to yes
                set fz_parse_args__fpa_i to fz_parse_args__fpa_i + 1
            else if fz_parse_args__fpa_name is "--no-unique" then
                set fz_parse_args__fpa_options.unique to no
                set fz_parse_args__fpa_i to fz_parse_args__fpa_i + 1
            else if fz_parse_args__fpa_name is "--tac" then
                set fz_parse_args__fpa_options.tac to yes
                set fz_parse_args__fpa_i to fz_parse_args__fpa_i + 1
            else if fz_parse_args__fpa_name is "--backup" then
                set fz_parse_args__fpa_options.backup to yes
                set fz_parse_args__fpa_i to fz_parse_args__fpa_i + 1
            else if fz_parse_args__fpa_name is "--no-backup" then
                set fz_parse_args__fpa_options.backup to no
                set fz_parse_args__fpa_i to fz_parse_args__fpa_i + 1
            else if fz_parse_args__fpa_name is "--header-lines" then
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
                set fz_parse_args__fpa_options.header_lines to fz_parse_args__fpa_number
                set fz_parse_args__fpa_i to fz_parse_args__fpa_take.next
            else if fz_parse_args__fpa_name is "--history" then
                set fz_parse_args__fpa_take to fz_take_value(fz_parse_args__fpa_arguments, fz_parse_args__fpa_i, fz_parse_args__fpa_inline, fz_parse_args__fpa_name)
                if fz_parse_args__fpa_take.error is not nothing then
                    set fz_parse_args__fpa_options.error to fz_parse_args__fpa_take.error
                    give back fz_parse_args__fpa_options
                end
                set fz_parse_args__fpa_options.history to fz_parse_args__fpa_take.value
                set fz_parse_args__fpa_i to fz_parse_args__fpa_take.next
            else if fz_parse_args__fpa_name is "--history-limit" then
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
                set fz_parse_args__fpa_options.history_limit to fz_parse_args__fpa_number
                set fz_parse_args__fpa_i to fz_parse_args__fpa_take.next
            else if fz_parse_args__fpa_name is "--history-clear" then
                set fz_parse_args__fpa_options.history_clear to yes
                set fz_parse_args__fpa_i to fz_parse_args__fpa_i + 1
            else if fz_parse_args__fpa_name is "--history-verify" then
                set fz_parse_args__fpa_options.history_verify to yes
                set fz_parse_args__fpa_i to fz_parse_args__fpa_i + 1
            else if fz_parse_args__fpa_name is "--history-export" then
                set fz_parse_args__fpa_options.history_export to yes
                set fz_parse_args__fpa_i to fz_parse_args__fpa_i + 1
            else if fz_parse_args__fpa_name is "--repair-history" then
                set fz_parse_args__fpa_options.repair_history to yes
                set fz_parse_args__fpa_i to fz_parse_args__fpa_i + 1
            else if fz_parse_args__fpa_name is "--recover-history" then
                set fz_parse_args__fpa_options.history_recover to yes
                set fz_parse_args__fpa_i to fz_parse_args__fpa_i + 1
            else if fz_parse_args__fpa_name is "--history-import" then
                set fz_parse_args__fpa_take to fz_take_value(fz_parse_args__fpa_arguments, fz_parse_args__fpa_i, fz_parse_args__fpa_inline, fz_parse_args__fpa_name)
                if fz_parse_args__fpa_take.error is not nothing then
                    set fz_parse_args__fpa_options.error to fz_parse_args__fpa_take.error
                    give back fz_parse_args__fpa_options
                end
                set fz_parse_args__fpa_options.history_import to fz_parse_args__fpa_take.value
                set fz_parse_args__fpa_options.history_import_set to yes
                set fz_parse_args__fpa_i to fz_parse_args__fpa_take.next
            else if fz_parse_args__fpa_name is "--ignore-missing" then
                set fz_parse_args__fpa_options.ignore_missing to yes
                set fz_parse_args__fpa_i to fz_parse_args__fpa_i + 1
            else if fz_parse_args__fpa_name is "--no-ignore-missing" then
                set fz_parse_args__fpa_options.ignore_missing to no
                set fz_parse_args__fpa_i to fz_parse_args__fpa_i + 1
            else if fz_parse_args__fpa_name is "--max-input-bytes" then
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
                if fz_parse_args__fpa_number > FZ_MAX_INPUT_BYTES_LIMIT then
                    set fz_parse_args__fpa_options.error to fz_parse_args__fpa_name + " must be at most " + to_text(FZ_MAX_INPUT_BYTES_LIMIT) + "."
                    give back fz_parse_args__fpa_options
                end
                set fz_parse_args__fpa_options.max_input_bytes to fz_parse_args__fpa_number
                set fz_parse_args__fpa_i to fz_parse_args__fpa_take.next
            else if fz_parse_args__fpa_name is "--limit" or fz_parse_args__fpa_name is "--max-results" then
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
                set fz_parse_args__fpa_options.max_results to fz_parse_args__fpa_number
                set fz_parse_args__fpa_i to fz_parse_args__fpa_take.next
            else if fz_parse_args__fpa_name is "--chunk-size" then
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
                set fz_parse_args__fpa_options.chunk_size to fz_parse_args__fpa_number
                set fz_parse_args__fpa_i to fz_parse_args__fpa_take.next
            else if fz_parse_args__fpa_name is "--workers" or fz_parse_args__fpa_name is "-j" then
                set fz_parse_args__fpa_take to fz_take_value(fz_parse_args__fpa_arguments, fz_parse_args__fpa_i, fz_parse_args__fpa_inline, fz_parse_args__fpa_name)
                if fz_parse_args__fpa_take.error is not nothing then
                    set fz_parse_args__fpa_options.error to fz_parse_args__fpa_take.error
                    give back fz_parse_args__fpa_options
                end
                set fz_parse_args__fpa_number to fz_parse_uint(fz_parse_args__fpa_take.value)
                if fz_parse_args__fpa_number is nothing then
                    set fz_parse_args__fpa_options.error to fz_parse_args__fpa_name + " needs a number between 1 and " + to_text(FZ_MAX_WORKERS) + "."
                    give back fz_parse_args__fpa_options
                end
                if fz_parse_args__fpa_number < 1 or fz_parse_args__fpa_number > FZ_MAX_WORKERS then
                    set fz_parse_args__fpa_options.error to fz_parse_args__fpa_name + " needs a number between 1 and " + to_text(FZ_MAX_WORKERS) + "."
                    give back fz_parse_args__fpa_options
                end
                set fz_parse_args__fpa_options.workers to fz_parse_args__fpa_number
                set fz_parse_args__fpa_i to fz_parse_args__fpa_take.next
            else if fz_parse_args__fpa_name is "--expect" then
                set fz_parse_args__fpa_take to fz_take_value(fz_parse_args__fpa_arguments, fz_parse_args__fpa_i, fz_parse_args__fpa_inline, fz_parse_args__fpa_name)
                if fz_parse_args__fpa_take.error is not nothing then
                    set fz_parse_args__fpa_options.error to fz_parse_args__fpa_take.error
                    give back fz_parse_args__fpa_options
                end
                for each fz_parse_args__fpa_expect in text.split(fz_parse_args__fpa_take.value, ",")
                    set fz_parse_args__fpa_expect_key to fz_normalize_key(fz_parse_args__fpa_expect)
                    if fz_parse_args__fpa_expect_key is not "" then
                        set fz_parse_args__fpa_options.expect_keys to push(fz_parse_args__fpa_options.expect_keys, fz_parse_args__fpa_expect_key)
                    end
                end
                set fz_parse_args__fpa_i to fz_parse_args__fpa_take.next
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
    set fz_parse_args__fpa_actions to 0
    if fz_parse_args__fpa_options.history_clear is yes then
        set fz_parse_args__fpa_actions to fz_parse_args__fpa_actions + 1
    end
    if fz_parse_args__fpa_options.history_verify is yes then
        set fz_parse_args__fpa_actions to fz_parse_args__fpa_actions + 1
    end
    if fz_parse_args__fpa_options.history_export is yes then
        set fz_parse_args__fpa_actions to fz_parse_args__fpa_actions + 1
    end
    if fz_parse_args__fpa_options.history_import_set is yes then
        set fz_parse_args__fpa_actions to fz_parse_args__fpa_actions + 1
    end
    if fz_parse_args__fpa_options.repair_history is yes then
        set fz_parse_args__fpa_actions to fz_parse_args__fpa_actions + 1
    end
    if fz_parse_args__fpa_options.history_recover is yes then
        set fz_parse_args__fpa_actions to fz_parse_args__fpa_actions + 1
    end
    if fz_parse_args__fpa_actions > 1 then
        set fz_parse_args__fpa_options.error to "Only one history action can be used at a time."
        give back fz_parse_args__fpa_options
    end
    if fz_parse_args__fpa_actions > 0 and fz_parse_args__fpa_options.history is "" then
        set fz_parse_args__fpa_options.error to "History actions need --history FILE."
        give back fz_parse_args__fpa_options
    end
    if fz_parse_args__fpa_options.history_import_set is yes and path.normalize(fz_parse_args__fpa_options.history) is path.normalize(fz_parse_args__fpa_options.history_import) then
        set fz_parse_args__fpa_options.error to "History and import source must be different files."
        give back fz_parse_args__fpa_options
    end
    if fz_parse_args__fpa_options.history is not "" and fz_parse_args__fpa_options.output_file is not "" and fz_parse_args__fpa_options.output_file is not "-" and path.normalize(fz_parse_args__fpa_options.history) is path.normalize(fz_parse_args__fpa_options.output_file) then
        set fz_parse_args__fpa_options.error to "History and output must be different files."
        give back fz_parse_args__fpa_options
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
    for each fz_load_candidates__flc_walk in fz_get_field(fz_load_candidates__flc_options, "walk", [])
        if fz_list_has(fz_load_candidates__flc_paths, fz_load_candidates__flc_walk) is no then
            set fz_load_candidates__flc_paths to push(fz_load_candidates__flc_paths, fz_load_candidates__flc_walk)
        end
    end
    if length(fz_load_candidates__flc_paths) is 0 then
        give back {ok: no, candidates: [], header: "", message: "No input file given. Use --input FILE, --input -, --walk DIR, or --help.", warnings: [], skipped: 0}
    end
    set fz_load_candidates__flc_stdin to fz_get_field(fz_load_candidates__flc_options, "stdin_text", nothing)
    set fz_load_candidates__flc_read0 to fz_get_field(fz_load_candidates__flc_options, "read0", no)
    set fz_load_candidates__flc_ignore_missing to fz_get_field(fz_load_candidates__flc_options, "ignore_missing", no)
    set fz_load_candidates__flc_max_bytes to fz_get_field(fz_load_candidates__flc_options, "max_input_bytes", 0)
    set fz_load_candidates__flc_warnings to []
    set fz_load_candidates__flc_skipped to 0
    set fz_load_candidates__flc_candidates to []
    for each fz_load_candidates__flc_path in fz_load_candidates__flc_paths
        set fz_load_candidates__flc_lines to []
        set fz_load_candidates__flc_too_large to no
        set fz_load_candidates__flc_directory to no
        if fz_load_candidates__flc_path is not "-" and fz_is_directory(fz_load_candidates__flc_path) is yes then
            set fz_load_candidates__flc_directory to yes
            set fz_load_candidates__flc_walked to fz_walk_directory(fz_load_candidates__flc_path, fz_load_candidates__flc_options)
            if fz_load_candidates__flc_walked.ok is no then
                if fz_load_candidates__flc_ignore_missing is yes then
                    set fz_load_candidates__flc_warnings to push(fz_load_candidates__flc_warnings, fz_load_candidates__flc_walked.message)
                    set fz_load_candidates__flc_skipped to fz_load_candidates__flc_skipped + 1
                else
                    give back {ok: no, candidates: [], header: "", message: fz_load_candidates__flc_walked.message, warnings: fz_load_candidates__flc_warnings, skipped: fz_load_candidates__flc_skipped}
                end
            else
                set fz_load_candidates__flc_lines to fz_load_candidates__flc_walked.entries
                set fz_load_candidates__flc_warnings to chain(fz_load_candidates__flc_warnings, fz_load_candidates__flc_walked.warnings)
                set fz_load_candidates__flc_skipped to fz_load_candidates__flc_skipped + fz_load_candidates__flc_walked.skipped
            end
        end
        if fz_load_candidates__flc_directory is no then
        if fz_load_candidates__flc_path is "-" and fz_load_candidates__flc_stdin is not nothing then
            if fz_load_candidates__flc_max_bytes > 0 and length(bytes.from_text(fz_load_candidates__flc_stdin)) > fz_load_candidates__flc_max_bytes then
                set fz_load_candidates__flc_too_large to yes
            else
                set fz_load_candidates__flc_lines to fz_split_records(fz_load_candidates__flc_stdin, fz_load_candidates__flc_read0)
            end
        else
            set fz_load_candidates__flc_read_path to fz_load_candidates__flc_path
            if fz_load_candidates__flc_path is "-" then
                set fz_load_candidates__flc_read_path to "/dev/stdin"
            end
            try
                set fz_load_candidates__flc_content to files.read(fz_load_candidates__flc_read_path)
                if fz_load_candidates__flc_max_bytes > 0 and length(bytes.from_text(fz_load_candidates__flc_content)) > fz_load_candidates__flc_max_bytes then
                    set fz_load_candidates__flc_too_large to yes
                else
                    set fz_load_candidates__flc_lines to fz_split_records(fz_load_candidates__flc_content, fz_load_candidates__flc_read0)
                end
            catch fz_load_candidates__flc_error
                if fz_load_candidates__flc_ignore_missing is yes then
                    set fz_load_candidates__flc_warnings to push(fz_load_candidates__flc_warnings, "Cannot read " + fz_load_candidates__flc_path + ": " + to_text(fz_load_candidates__flc_error))
                    set fz_load_candidates__flc_skipped to fz_load_candidates__flc_skipped + 1
                    set fz_load_candidates__flc_lines to []
                else
                    give back {ok: no, candidates: [], header: "", message: "Cannot read " + fz_load_candidates__flc_path + ": " + to_text(fz_load_candidates__flc_error), warnings: fz_load_candidates__flc_warnings, skipped: fz_load_candidates__flc_skipped}
                end
            end
        end
        end
        if fz_load_candidates__flc_too_large is yes then
            set fz_load_candidates__flc_message to "Input " + fz_load_candidates__flc_path + " exceeds --max-input-bytes (" + to_text(fz_load_candidates__flc_max_bytes) + ")."
            if fz_load_candidates__flc_ignore_missing is yes then
                set fz_load_candidates__flc_warnings to push(fz_load_candidates__flc_warnings, fz_load_candidates__flc_message)
                set fz_load_candidates__flc_skipped to fz_load_candidates__flc_skipped + 1
                set fz_load_candidates__flc_lines to []
            else
                set fz_load_candidates__flc_skipped to fz_load_candidates__flc_skipped + 1
                give back {ok: no, candidates: [], header: "", message: fz_load_candidates__flc_message, warnings: fz_load_candidates__flc_warnings, skipped: fz_load_candidates__flc_skipped}
            end
        end
        if length(fz_load_candidates__flc_lines) > 0 then
            if length(fz_load_candidates__flc_candidates) is 0 then
                set fz_load_candidates__flc_candidates to fz_load_candidates__flc_lines
            else
                set fz_load_candidates__flc_candidates to chain(fz_load_candidates__flc_candidates, fz_load_candidates__flc_lines)
            end
        end
    end
    set fz_load_candidates__flc_header_text to ""
    set fz_load_candidates__flc_header_lines to fz_get_field(fz_load_candidates__flc_options, "header_lines", 0)
    if fz_load_candidates__flc_header_lines > 0 then
        set fz_load_candidates__flc_header_count to fz_min(fz_load_candidates__flc_header_lines, length(fz_load_candidates__flc_candidates))
        set fz_load_candidates__flc_header_parts to fz_slice(fz_load_candidates__flc_candidates, 0, fz_load_candidates__flc_header_count)
        set fz_load_candidates__flc_header_text to text.join(fz_load_candidates__flc_header_parts, "\n")
        set fz_load_candidates__flc_candidates to fz_slice(fz_load_candidates__flc_candidates, fz_load_candidates__flc_header_count, length(fz_load_candidates__flc_candidates) - fz_load_candidates__flc_header_count)
    end
    if fz_get_field(fz_load_candidates__flc_options, "unique", no) is yes then
        set fz_load_candidates__flc_candidates to fz_unique_values(fz_load_candidates__flc_candidates)
    end
    if fz_get_field(fz_load_candidates__flc_options, "tac", no) is yes then
        set fz_load_candidates__flc_candidates to fz_reverse_values(fz_load_candidates__flc_candidates)
    end
    set fz_load_candidates__flc_bound to fz_bound_candidates(fz_load_candidates__flc_candidates, fz_get_field(fz_load_candidates__flc_options, "candidate_limit", FZ_DEFAULT_CANDIDATE_LIMIT))
    give back {ok: yes, candidates: fz_load_candidates__flc_bound.candidates, header: fz_load_candidates__flc_header_text, message: "", warnings: fz_load_candidates__flc_warnings, skipped: fz_load_candidates__flc_skipped, dropped: fz_load_candidates__flc_bound.dropped}
end
to fz_filter_output_with_options(fz_filter_output__ffo_candidates, fz_filter_output__ffo_query, fz_filter_output__ffo_print_query, fz_filter_output__ffo_print0, fz_filter_output__ffo_options)
    set fz_filter_output__ffo_parsed to fz_parse_query(fz_filter_output__ffo_query)
    if length(fz_filter_output__ffo_parsed.terms) is 0 then
        set fz_filter_output__ffo_items to fz_filter_output__ffo_candidates
        set fz_filter_output__ffo_limit to fz_get_field(fz_filter_output__ffo_options, "max_results", 0)
        if fz_filter_output__ffo_limit > 0 and length(fz_filter_output__ffo_items) > fz_filter_output__ffo_limit then
            set fz_filter_output__ffo_items to fz_slice(fz_filter_output__ffo_items, 0, fz_filter_output__ffo_limit)
        end
        set fz_filter_output__ffo_lines to []
        if fz_filter_output__ffo_print_query is yes then
            set fz_filter_output__ffo_lines to [fz_filter_output__ffo_query]
        end
        set fz_filter_output__ffo_lines to chain(fz_filter_output__ffo_lines, fz_filter_output__ffo_items)
        set fz_filter_output__ffo_separator to "\n"
        if fz_filter_output__ffo_print0 is yes then
            set fz_filter_output__ffo_separator to FZ_NUL
        end
        give back {ok: yes, output: text.join(fz_filter_output__ffo_lines, fz_filter_output__ffo_separator), count: length(fz_filter_output__ffo_items), items: fz_filter_output__ffo_items}
    end
    set fz_filter_output__ffo_results to fz_filter_with_options(fz_filter_output__ffo_candidates, fz_filter_output__ffo_query, fz_filter_output__ffo_options)
    set fz_filter_output__ffo_items to map(fz_filter_output__ffo_results, to(fz_filter_output__ffo_result) give back fz_filter_output__ffo_result.item end)
    set fz_filter_output__ffo_lines to []
    if fz_filter_output__ffo_print_query is yes then
        set fz_filter_output__ffo_lines to [fz_filter_output__ffo_query]
    end
    set fz_filter_output__ffo_lines to chain(fz_filter_output__ffo_lines, fz_filter_output__ffo_items)
    set fz_filter_output__ffo_separator to "\n"
    if fz_filter_output__ffo_print0 is yes then
        set fz_filter_output__ffo_separator to FZ_NUL
    end
    give back {ok: yes, output: text.join(fz_filter_output__ffo_lines, fz_filter_output__ffo_separator), count: length(fz_filter_output__ffo_items), items: fz_filter_output__ffo_items}
end
to fz_filter_output(fz_filter_output__ffo_candidates, fz_filter_output__ffo_query, fz_filter_output__ffo_print_query, fz_filter_output__ffo_print0)
    give back fz_filter_output_with_options(fz_filter_output__ffo_candidates, fz_filter_output__ffo_query, fz_filter_output__ffo_print_query, fz_filter_output__ffo_print0, {})
end
to fz_usage()
    set fz_usage__fzu_lines to [FZ_APP_NAME + " " + FZ_APP_VERSION + " - interactive fuzzy finder with preview, multi-select and shell key bindings", "", "Usage:", "  rb run src/app-fzf.rb [options] --input FILE", "  rb run src/app-fzf.rb --filter QUERY --input FILE", "  find . -type f | rb run src/app-fzf.rb --filter QUERY --input -", "", "Options:", "  -i, --input FILE       read candidates from FILE, or - for stdin in --filter mode; positional files also work", "  -q, --query TEXT       start with an initial query", "  -f, --filter TEXT      print matches without opening the TUI", "  -b, --bind SPEC        add a key binding (repeatable)", "  -m, --multi            allow multiple selections (default)", "      --no-multi         replace the selection on each toggle", "      --preview          show the preview pane (default)", "      --no-preview       hide the preview pane", "      --preview-lines N  number of preview lines (default 12)", "      --preview-offset N start the preview at line N", "      --header TEXT      header shown above the query", "      --prompt TEXT      prompt prefix (default \"> \")", "      --width N          fixed TUI width (minimum 20)", "      --height N         fixed TUI height (minimum 5)", "      --color            highlight matched characters with ANSI color", "      --print-query      print the query before the selection", "      --print0           separate output items with NUL", "      --select-all       start with every match selected", "      --read0            read NUL-separated input records", "      --unique           drop duplicate candidates, keeping the first", "  -e, --exact            require exact substring matches for fuzzy terms", "      --case-sensitive   never ignore case", "      --ignore-case      always ignore case", "      --smart-case       ignore case unless the query has uppercase (default)", "      --no-sort          keep input order instead of score order", "      --cycle            wrap cursor movement at the top and bottom", "      --tac              reverse the input order", "      --header-lines N   treat the first N input records as a header", "      --expect KEYS      keys that accept and print their name first", "      --history FILE     append accepted queries to FILE", "      --history-limit N  keep at most N history entries (default 1000)", "      --history-verify   verify the plain-text history file and exit", "      --history-clear    clear the history file and exit", "      --history-export   print the history file without opening the TUI", "      --history-import F merge another history file into --history FILE", "      --repair-history   drop invalid history lines and keep a backup", "      --recover-history  restore a missing or corrupt history file from .bak", "      --ignore-missing   skip unreadable input files instead of failing", "      --max-input-bytes N reject input files larger than N bytes", "      --limit N          print at most N matches (alias --max-results)", "      --chunk-size N     filter in deterministic batches of N records", "  -j, --workers N        deterministic batch plan (1-64, execution stays serial)", "      --backup           write FILE.bak before replacing an output file", "  -o, --output FILE      write the result to FILE, or - for stdout", "  -h, --help             show this help", "  -v, -V, --version      show the version", "", "Keys:", "  enter accept, tab toggle, ctrl-a select all, ctrl-d clear", "  j/k or ctrl-n/ctrl-p move, ctrl-u clear query, ctrl-w delete word", "  ctrl-r cycle sort, ctrl-/ toggle preview, ctrl-e/y scroll preview", "  ? help, q quit", "", "Binding syntax:", "  --bind 'ctrl-y:execute(echo " + fz_ph("+") + ")'", "  placeholders: " + fz_ph("") + " " + fz_ph("r") + " " + fz_ph("+") + " " + fz_ph("+r") + " " + fz_ph("q") + " " + fz_ph("qr") + " " + fz_ph("n") + " " + fz_ph("index") + " " + fz_ph("0") + " " + fz_ph("1") + ".." + fz_ph("9"), "", "Examples:", "  rb run src/app-fzf.rb --input files.txt --preview-lines 20", "  rb run src/app-fzf.rb --filter 'error !debug' --input app.log", "  rb run src/app-fzf.rb --input files.txt --bind 'ctrl-o:execute(code " + fz_ph("") + ")'"]
    set fz_usage__fzu_lines to chain(fz_usage__fzu_lines, ["      --walk DIR, -d     walk DIR recursively and use each file path as a candidate (repeatable)", "      --walk-depth N     stop descending after N directory levels (default 64)", "      --walk-hidden      include dot-files and dot-directories", "      --walk-dirs        include directory paths as candidates", "      --exclude GLOB     skip walked names or relative paths matching GLOB (repeatable)", "      --tui MODE         line (default), raw single-key input, or auto", "      --raw, --line      shorthand for --tui raw or --tui line", "      --debounce N       coalesce raw keystrokes for N milliseconds (default 30)"])
    give back text.join(fz_usage__fzu_lines, "\n")
end
to fz_version_text(fz_version_text__fvt_value)
    give back FZ_APP_NAME + " " + FZ_APP_VERSION
end
to fz_unique_temp_path(fz_unique_temp_path__utp_base)
    set fz_unique_temp_path__utp_candidate to fz_unique_temp_path__utp_base + FZ_TEMP_SUFFIX
    set fz_unique_temp_path__utp_i to 0
    while files.exists(fz_unique_temp_path__utp_candidate) is yes and fz_unique_temp_path__utp_i < 1000
        set fz_unique_temp_path__utp_candidate to fz_unique_temp_path__utp_base + FZ_TEMP_SUFFIX + "." + to_text(fz_unique_temp_path__utp_i)
        set fz_unique_temp_path__utp_i to fz_unique_temp_path__utp_i + 1
    end
    give back fz_unique_temp_path__utp_candidate
end
to fz_write_file_safe(fz_write_file_safe__wfs_path, fz_write_file_safe__wfs_content, fz_write_file_safe__wfs_backup)
    set fz_write_file_safe__wfs_existed to files.exists(fz_write_file_safe__wfs_path)
    set fz_write_file_safe__wfs_previous to nothing
    if fz_write_file_safe__wfs_existed is yes then
        try
            set fz_write_file_safe__wfs_previous to files.read(fz_write_file_safe__wfs_path)
        catch fz_write_file_safe__wfs_read_error
            set fz_write_file_safe__wfs_previous to nothing
        end
    end
    set fz_write_file_safe__wfs_temp to fz_unique_temp_path(fz_write_file_safe__wfs_path)
    set fz_write_file_safe__wfs_backup_temp to fz_unique_temp_path(fz_write_file_safe__wfs_path + FZ_BACKUP_SUFFIX)
    set fz_write_file_safe__wfs_error to nothing
    set fz_write_file_safe__wfs_backed_up to no
    try
        files.write(fz_write_file_safe__wfs_temp, fz_write_file_safe__wfs_content)
        if files.read(fz_write_file_safe__wfs_temp) is not fz_write_file_safe__wfs_content then
            set fz_write_file_safe__wfs_error to "verification failed"
        else
            if fz_write_file_safe__wfs_backup is yes and fz_write_file_safe__wfs_existed is yes and fz_write_file_safe__wfs_previous is not nothing then
                try
                    files.write(fz_write_file_safe__wfs_backup_temp, fz_write_file_safe__wfs_previous)
                    files.rename(fz_write_file_safe__wfs_backup_temp, fz_write_file_safe__wfs_path + FZ_BACKUP_SUFFIX)
                    set fz_write_file_safe__wfs_backed_up to yes
                catch fz_write_file_safe__wfs_backup_error
                    set fz_write_file_safe__wfs_backed_up to no
                end
            end
            if files.exists(fz_write_file_safe__wfs_backup_temp) then
                try
                    files.delete(fz_write_file_safe__wfs_backup_temp)
                catch fz_write_file_safe__wfs_backup_cleanup_error
                    set fz_write_file_safe__wfs_backup_cleanup_error to fz_write_file_safe__wfs_backup_cleanup_error
                end
            end
            files.rename(fz_write_file_safe__wfs_temp, fz_write_file_safe__wfs_path)
            if files.read(fz_write_file_safe__wfs_path) is not fz_write_file_safe__wfs_content then
                set fz_write_file_safe__wfs_error to "verification failed"
            end
        end
    catch fz_write_file_safe__wfs_write_error
        set fz_write_file_safe__wfs_error to fz_write_file_safe__wfs_write_error
    end
    if fz_write_file_safe__wfs_error is nothing then
        give back {ok: yes, message: "", wrote: yes, restored: no, backed_up: fz_write_file_safe__wfs_backed_up}
    end
    if files.exists(fz_write_file_safe__wfs_temp) then
        try
            files.delete(fz_write_file_safe__wfs_temp)
        catch fz_write_file_safe__wfs_temp_error
            set fz_write_file_safe__wfs_temp_error to fz_write_file_safe__wfs_temp_error
        end
    end
    if files.exists(fz_write_file_safe__wfs_backup_temp) then
        try
            files.delete(fz_write_file_safe__wfs_backup_temp)
        catch fz_write_file_safe__wfs_backup_temp_error
            set fz_write_file_safe__wfs_backup_temp_error to fz_write_file_safe__wfs_backup_temp_error
        end
    end
    set fz_write_file_safe__wfs_restored to no
    if fz_write_file_safe__wfs_existed is yes and fz_write_file_safe__wfs_previous is not nothing then
        try
            files.write(fz_write_file_safe__wfs_path, fz_write_file_safe__wfs_previous)
            set fz_write_file_safe__wfs_restored to yes
        catch fz_write_file_safe__wfs_restore_error
            set fz_write_file_safe__wfs_restored to no
        end
    end
    give back {ok: no, message: "Cannot write " + fz_write_file_safe__wfs_path + ": " + to_text(fz_write_file_safe__wfs_error), wrote: no, restored: fz_write_file_safe__wfs_restored, backed_up: no}
end
to fz_write_file_atomic(fz_write_file_atomic__wfa_path, fz_write_file_atomic__wfa_content)
    give back fz_write_file_safe(fz_write_file_atomic__wfa_path, fz_write_file_atomic__wfa_content, no)
end
to fz_history_content(fz_history_content__fhc_entries)
    give back text.join(fz_history_content__fhc_entries, "\n")
end
to fz_history_bounded(fz_history_bounded__fhb_entries, fz_history_bounded__fhb_limit)
    if fz_history_bounded__fhb_limit <= 0 then
        give back []
    end
    if length(fz_history_bounded__fhb_entries) > fz_history_bounded__fhb_limit then
        give back fz_slice(fz_history_bounded__fhb_entries, length(fz_history_bounded__fhb_entries) - fz_history_bounded__fhb_limit, fz_history_bounded__fhb_limit)
    end
    give back fz_history_bounded__fhb_entries
end
to fz_history_parse(fz_history_parse__fhp_text)
    set fz_history_parse__fhp_text to fz_text_value(fz_history_parse__fhp_text)
    set fz_history_parse__fhp_entries to []
    set fz_history_parse__fhp_invalid to 0
    set fz_history_parse__fhp_oversized to 0
    set fz_history_parse__fhp_count to 0
    for each fz_history_parse__fhp_line in fz_split_text_lines(fz_history_parse__fhp_text)
        set fz_history_parse__fhp_clean to text.replace(fz_history_parse__fhp_line, "\r", "")
        if fz_history_parse__fhp_clean is not "" then
            set fz_history_parse__fhp_count to fz_history_parse__fhp_count + 1
            if text.contains(fz_history_parse__fhp_clean, FZ_NUL) then
                set fz_history_parse__fhp_invalid to fz_history_parse__fhp_invalid + 1
            else if length(bytes.from_text(fz_history_parse__fhp_clean)) > FZ_MAX_HISTORY_LINE_BYTES then
                set fz_history_parse__fhp_invalid to fz_history_parse__fhp_invalid + 1
                set fz_history_parse__fhp_oversized to fz_history_parse__fhp_oversized + 1
            else
                set fz_history_parse__fhp_entries to push(fz_history_parse__fhp_entries, fz_history_parse__fhp_clean)
            end
        end
    end
    give back {entries: fz_history_parse__fhp_entries, invalid: fz_history_parse__fhp_invalid, oversized: fz_history_parse__fhp_oversized, count: fz_history_parse__fhp_count}
end
to fz_history_snapshot(fz_history_snapshot__fhs_path)
    if fz_history_snapshot__fhs_path is "" then
        give back {ok: no, entries: [], invalid: 0, oversized: 0, count: 0, valid: 0, fresh: no, message: "No history file given."}
    end
    if files.exists(fz_history_snapshot__fhs_path) is no then
        give back {ok: yes, entries: [], invalid: 0, oversized: 0, count: 0, valid: 0, fresh: yes, message: ""}
    end
    try
        set fz_history_snapshot__fhs_parsed to fz_history_parse(files.read(fz_history_snapshot__fhs_path))
    catch fz_history_snapshot__fhs_error
        give back {ok: no, entries: [], invalid: 0, oversized: 0, count: 0, valid: 0, fresh: no, message: "Cannot read history " + fz_history_snapshot__fhs_path + ": " + to_text(fz_history_snapshot__fhs_error)}
    end
    give back {ok: yes, entries: fz_history_snapshot__fhs_parsed.entries, invalid: fz_history_snapshot__fhs_parsed.invalid, oversized: fz_history_snapshot__fhs_parsed.oversized, count: fz_history_snapshot__fhs_parsed.count, valid: length(fz_history_snapshot__fhs_parsed.entries), fresh: no, message: ""}
end
to fz_history_load(fz_history_load__fhl_path)
    set fz_history_load__fhl_snapshot to fz_history_snapshot(fz_history_load__fhl_path)
    give back {ok: fz_history_load__fhl_snapshot.ok, entries: fz_history_load__fhl_snapshot.entries, message: fz_history_load__fhl_snapshot.message}
end
to fz_history_verify(fz_history_verify__fhv_path)
    set fz_history_verify__fhv_snapshot to fz_history_snapshot(fz_history_verify__fhv_path)
    if fz_history_verify__fhv_snapshot.ok is no then
        give back {ok: no, valid: 0, invalid: 0, oversized: 0, count: 0, too_many: no, fresh: no, message: fz_history_verify__fhv_snapshot.message}
    end
    set fz_history_verify__fhv_too_many to no
    if fz_history_verify__fhv_snapshot.count > FZ_MAX_HISTORY_FILE_LINES then
        set fz_history_verify__fhv_too_many to yes
    end
    set fz_history_verify__fhv_problem to fz_history_verify__fhv_snapshot.invalid > 0 or fz_history_verify__fhv_too_many is yes
    if fz_history_verify__fhv_problem is yes then
        set fz_history_verify__fhv_reason to to_text(fz_history_verify__fhv_snapshot.invalid) + " invalid line(s)."
        if fz_history_verify__fhv_too_many is yes then
            set fz_history_verify__fhv_reason to "more than " + to_text(FZ_MAX_HISTORY_FILE_LINES) + " line(s)."
            if fz_history_verify__fhv_snapshot.invalid > 0 then
                set fz_history_verify__fhv_reason to to_text(fz_history_verify__fhv_snapshot.invalid) + " invalid line(s) and more than " + to_text(FZ_MAX_HISTORY_FILE_LINES) + " line(s)."
            end
        end
        give back {ok: no, valid: fz_history_verify__fhv_snapshot.valid, invalid: fz_history_verify__fhv_snapshot.invalid, oversized: fz_history_verify__fhv_snapshot.oversized, count: fz_history_verify__fhv_snapshot.count, too_many: fz_history_verify__fhv_too_many, fresh: fz_history_verify__fhv_snapshot.fresh, message: "History verification failed for " + fz_history_verify__fhv_path + ": " + fz_history_verify__fhv_reason}
    end
    give back {ok: yes, valid: fz_history_verify__fhv_snapshot.valid, invalid: 0, oversized: 0, count: fz_history_verify__fhv_snapshot.count, too_many: no, fresh: fz_history_verify__fhv_snapshot.fresh, message: ""}
end
to fz_history_recover(fz_history_recover__fhr_path)
    if fz_history_recover__fhr_path is "" then
        give back {ok: no, entries: [], valid: 0, invalid: 0, recovered: no, restored: no, backup_used: no, repaired: 0, fresh: no, message: "No history file given."}
    end
    set fz_history_recover__fhr_backup_path to fz_history_recover__fhr_path + FZ_BACKUP_SUFFIX
    if files.exists(fz_history_recover__fhr_path) is no then
        if files.exists(fz_history_recover__fhr_backup_path) is no then
            give back {ok: yes, entries: [], valid: 0, invalid: 0, recovered: no, restored: no, backup_used: no, repaired: 0, fresh: yes, message: ""}
        end
        set fz_history_recover__fhr_backup to fz_history_snapshot(fz_history_recover__fhr_backup_path)
        if fz_history_recover__fhr_backup.ok is no or fz_history_recover__fhr_backup.invalid > 0 then
            give back {ok: no, entries: [], valid: 0, invalid: fz_history_recover__fhr_backup.invalid, recovered: no, restored: no, backup_used: yes, repaired: 0, fresh: no, message: "History backup is unusable: " + fz_history_recover__fhr_backup_path}
        end
        set fz_history_recover__fhr_backup_entries to fz_history_bounded(fz_history_recover__fhr_backup.entries, FZ_MAX_HISTORY_FILE_LINES)
        set fz_history_recover__fhr_restore to fz_write_file_safe(fz_history_recover__fhr_path, fz_history_content(fz_history_recover__fhr_backup_entries), no)
        if fz_history_recover__fhr_restore.ok is no then
            give back {ok: no, entries: fz_history_recover__fhr_backup_entries, valid: length(fz_history_recover__fhr_backup_entries), invalid: 0, recovered: no, restored: no, backup_used: yes, repaired: 0, fresh: no, message: fz_history_recover__fhr_restore.message}
        end
        give back {ok: yes, entries: fz_history_recover__fhr_backup_entries, valid: length(fz_history_recover__fhr_backup_entries), invalid: 0, recovered: yes, restored: yes, backup_used: yes, repaired: 0, fresh: no, message: ""}
    end
    set fz_history_recover__fhr_primary to fz_history_snapshot(fz_history_recover__fhr_path)
    if fz_history_recover__fhr_primary.ok is no then
        give back {ok: no, entries: [], valid: 0, invalid: 0, recovered: no, restored: no, backup_used: no, repaired: 0, fresh: no, message: fz_history_recover__fhr_primary.message}
    end
    if fz_history_recover__fhr_primary.invalid is 0 and fz_history_recover__fhr_primary.count <= FZ_MAX_HISTORY_FILE_LINES then
        give back {ok: yes, entries: fz_history_recover__fhr_primary.entries, valid: fz_history_recover__fhr_primary.valid, invalid: 0, recovered: no, restored: no, backup_used: no, repaired: 0, fresh: fz_history_recover__fhr_primary.fresh, message: ""}
    end
    if fz_history_recover__fhr_primary.valid is 0 and files.exists(fz_history_recover__fhr_backup_path) is yes then
        set fz_history_recover__fhr_backup to fz_history_snapshot(fz_history_recover__fhr_backup_path)
        if fz_history_recover__fhr_backup.ok is yes and fz_history_recover__fhr_backup.invalid is 0 and length(fz_history_recover__fhr_backup.entries) > 0 then
            set fz_history_recover__fhr_backup_entries to fz_history_bounded(fz_history_recover__fhr_backup.entries, FZ_MAX_HISTORY_FILE_LINES)
            set fz_history_recover__fhr_restore to fz_write_file_safe(fz_history_recover__fhr_path, fz_history_content(fz_history_recover__fhr_backup_entries), no)
            if fz_history_recover__fhr_restore.ok is yes then
                give back {ok: yes, entries: fz_history_recover__fhr_backup_entries, valid: length(fz_history_recover__fhr_backup_entries), invalid: 0, recovered: yes, restored: yes, backup_used: yes, repaired: fz_history_recover__fhr_primary.invalid, fresh: no, message: ""}
            end
        end
    end
    set fz_history_recover__fhr_entries to fz_history_bounded(fz_history_recover__fhr_primary.entries, FZ_MAX_HISTORY_FILE_LINES)
    give back {ok: yes, entries: fz_history_recover__fhr_entries, valid: length(fz_history_recover__fhr_entries), invalid: fz_history_recover__fhr_primary.invalid, recovered: yes, restored: no, backup_used: no, repaired: fz_history_recover__fhr_primary.invalid, fresh: no, message: ""}
end
to fz_history_repair(fz_history_repair__fhrp_path)
    if fz_history_repair__fhrp_path is "" then
        give back {ok: no, entries: [], repaired: 0, valid: 0, invalid: 0, recovered: no, message: "No history file given."}
    end
    set fz_history_repair__fhrp_recovery to fz_history_recover(fz_history_repair__fhrp_path)
    if fz_history_repair__fhrp_recovery.ok is no then
        give back {ok: no, entries: [], repaired: 0, valid: 0, invalid: 0, recovered: no, message: fz_history_repair__fhrp_recovery.message}
    end
    set fz_history_repair__fhrp_snapshot to fz_history_snapshot(fz_history_repair__fhrp_path)
    if fz_history_repair__fhrp_snapshot.ok is no then
        give back {ok: no, entries: fz_history_repair__fhrp_recovery.entries, repaired: 0, valid: fz_history_repair__fhrp_recovery.valid, invalid: 0, recovered: fz_history_repair__fhrp_recovery.recovered, message: fz_history_repair__fhrp_snapshot.message}
    end
    set fz_history_repair__fhrp_entries to fz_history_bounded(fz_history_repair__fhrp_snapshot.entries, FZ_MAX_HISTORY_FILE_LINES)
    set fz_history_repair__fhrp_dropped to fz_history_repair__fhrp_snapshot.invalid + length(fz_history_repair__fhrp_snapshot.entries) - length(fz_history_repair__fhrp_entries)
    if fz_history_repair__fhrp_dropped is 0 and fz_history_repair__fhrp_recovery.recovered is no then
        give back {ok: yes, entries: fz_history_repair__fhrp_entries, repaired: 0, valid: length(fz_history_repair__fhrp_entries), invalid: 0, recovered: no, message: ""}
    end
    set fz_history_repair__fhrp_written to fz_write_file_safe(fz_history_repair__fhrp_path, fz_history_content(fz_history_repair__fhrp_entries), yes)
    if fz_history_repair__fhrp_written.ok is no then
        give back {ok: no, entries: fz_history_repair__fhrp_entries, repaired: 0, valid: length(fz_history_repair__fhrp_entries), invalid: fz_history_repair__fhrp_snapshot.invalid, recovered: fz_history_repair__fhrp_recovery.recovered, message: fz_history_repair__fhrp_written.message}
    end
    give back {ok: yes, entries: fz_history_repair__fhrp_entries, repaired: fz_history_repair__fhrp_dropped, valid: length(fz_history_repair__fhrp_entries), invalid: 0, recovered: fz_history_repair__fhrp_recovery.recovered, message: ""}
end
to fz_history_clear(fz_history_clear__fhc_path)
    if fz_history_clear__fhc_path is "" then
        give back {ok: no, cleared: 0, valid: 0, invalid: 0, backup: no, fresh: no, message: "No history file given."}
    end
    set fz_history_clear__fhc_backup_path to fz_history_clear__fhc_path + FZ_BACKUP_SUFFIX
    if files.exists(fz_history_clear__fhc_path) is no then
        set fz_history_clear__fhc_backup to no
        if files.exists(fz_history_clear__fhc_backup_path) is yes then
            try
                files.delete(fz_history_clear__fhc_backup_path)
                set fz_history_clear__fhc_backup to yes
            catch fz_history_clear__fhc_backup_error
                set fz_history_clear__fhc_backup to no
            end
        end
        give back {ok: yes, cleared: 0, valid: 0, invalid: 0, backup: fz_history_clear__fhc_backup, fresh: yes, message: ""}
    end
    set fz_history_clear__fhc_snapshot to fz_history_snapshot(fz_history_clear__fhc_path)
    if fz_history_clear__fhc_snapshot.ok is no then
        give back {ok: no, cleared: 0, valid: 0, invalid: 0, backup: no, fresh: no, message: fz_history_clear__fhc_snapshot.message}
    end
    set fz_history_clear__fhc_written to fz_write_file_safe(fz_history_clear__fhc_path, "", no)
    if fz_history_clear__fhc_written.ok is no then
        give back {ok: no, cleared: 0, valid: fz_history_clear__fhc_snapshot.valid, invalid: fz_history_clear__fhc_snapshot.invalid, backup: no, fresh: no, message: fz_history_clear__fhc_written.message}
    end
    set fz_history_clear__fhc_backup to no
    if files.exists(fz_history_clear__fhc_backup_path) is yes then
        try
            files.delete(fz_history_clear__fhc_backup_path)
            set fz_history_clear__fhc_backup to yes
        catch fz_history_clear__fhc_delete_error
            set fz_history_clear__fhc_backup to no
        end
    end
    give back {ok: yes, cleared: fz_history_clear__fhc_snapshot.count, valid: 0, invalid: 0, backup: fz_history_clear__fhc_backup, fresh: no, message: ""}
end
to fz_history_export(fz_history_export__fhe_path, fz_history_export__fhe_limit)
    if fz_history_export__fhe_path is "" then
        give back {ok: no, entries: [], text: "", count: 0, total: 0, invalid: 0, limit: fz_history_export__fhe_limit, message: "No history file given."}
    end
    set fz_history_export__fhe_snapshot to fz_history_snapshot(fz_history_export__fhe_path)
    if fz_history_export__fhe_snapshot.ok is no then
        give back {ok: no, entries: [], text: "", count: 0, total: 0, invalid: 0, limit: fz_history_export__fhe_limit, message: fz_history_export__fhe_snapshot.message}
    end
    set fz_history_export__fhe_entries to fz_history_bounded(fz_history_export__fhe_snapshot.entries, fz_history_export__fhe_limit)
    give back {ok: yes, entries: fz_history_export__fhe_entries, text: fz_history_content(fz_history_export__fhe_entries), count: length(fz_history_export__fhe_entries), total: length(fz_history_export__fhe_snapshot.entries), invalid: fz_history_export__fhe_snapshot.invalid, limit: fz_history_export__fhe_limit, message: ""}
end
to fz_history_import(fz_history_import__fhi_target, fz_history_import__fhi_source, fz_history_import__fhi_limit)
    if fz_history_import__fhi_target is "" or fz_history_import__fhi_source is "" then
        give back {ok: no, entries: [], imported: 0, skipped: 0, wrote: no, message: "History import needs target and source files."}
    end
    if path.normalize(fz_history_import__fhi_target) is path.normalize(fz_history_import__fhi_source) then
        give back {ok: no, entries: [], imported: 0, skipped: 0, wrote: no, message: "History and import source must be different files."}
    end
    if files.exists(fz_history_import__fhi_source) is no then
        give back {ok: no, entries: [], imported: 0, skipped: 0, wrote: no, message: "Cannot read history " + fz_history_import__fhi_source + ": file does not exist."}
    end
    set fz_history_import__fhi_recovery to fz_history_recover(fz_history_import__fhi_target)
    if fz_history_import__fhi_recovery.ok is no then
        give back {ok: no, entries: [], imported: 0, skipped: 0, wrote: no, message: fz_history_import__fhi_recovery.message}
    end
    set fz_history_import__fhi_source_snapshot to fz_history_snapshot(fz_history_import__fhi_source)
    if fz_history_import__fhi_source_snapshot.ok is no then
        give back {ok: no, entries: [], imported: 0, skipped: 0, wrote: no, message: fz_history_import__fhi_source_snapshot.message}
    end
    set fz_history_import__fhi_entries to fz_history_import__fhi_recovery.entries
    set fz_history_import__fhi_imported to 0
    for each fz_history_import__fhi_entry in fz_history_import__fhi_source_snapshot.entries
        set fz_history_import__fhi_entries to push(fz_history_import__fhi_entries, fz_history_import__fhi_entry)
        set fz_history_import__fhi_imported to fz_history_import__fhi_imported + 1
    end
    set fz_history_import__fhi_entries to fz_history_bounded(fz_history_import__fhi_entries, fz_history_import__fhi_limit)
    set fz_history_import__fhi_written to fz_write_file_safe(fz_history_import__fhi_target, fz_history_content(fz_history_import__fhi_entries), yes)
    if fz_history_import__fhi_written.ok is no then
        give back {ok: no, entries: fz_history_import__fhi_entries, imported: fz_history_import__fhi_imported, skipped: fz_history_import__fhi_source_snapshot.invalid, wrote: no, message: fz_history_import__fhi_written.message}
    end
    give back {ok: yes, entries: fz_history_import__fhi_entries, imported: fz_history_import__fhi_imported, skipped: fz_history_import__fhi_source_snapshot.invalid, wrote: yes, message: ""}
end
to fz_history_append(fz_history_append__fha_path, fz_history_append__fha_query, fz_history_append__fha_limit, fz_history_append__fha_backup)
    set fz_history_append__fha_value to to_text(fz_history_append__fha_query)
    if fz_history_append__fha_path is "" or fz_history_append__fha_value is "" then
        give back {ok: yes, entries: [], wrote: no, repaired: 0, recovered: no, message: ""}
    end
    if text.contains(fz_history_append__fha_value, "\n") or text.contains(fz_history_append__fha_value, "\r") or text.contains(fz_history_append__fha_value, FZ_NUL) then
        give back {ok: no, entries: [], wrote: no, repaired: 0, recovered: no, message: "History entry must be a single line without NUL bytes."}
    end
    if length(bytes.from_text(fz_history_append__fha_value)) > FZ_MAX_HISTORY_LINE_BYTES then
        give back {ok: no, entries: [], wrote: no, repaired: 0, recovered: no, message: "History entry is too long (maximum " + to_text(FZ_MAX_HISTORY_LINE_BYTES) + " bytes)."}
    end
    set fz_history_append__fha_recovery to fz_history_recover(fz_history_append__fha_path)
    if fz_history_append__fha_recovery.ok is no then
        give back {ok: no, entries: [], wrote: no, repaired: 0, recovered: no, message: fz_history_append__fha_recovery.message}
    end
    set fz_history_append__fha_entries to fz_history_append__fha_recovery.entries
    if length(fz_history_append__fha_entries) > 0 then
        if fz_history_append__fha_entries[length(fz_history_append__fha_entries) - 1] is fz_history_append__fha_value then
            give back {ok: yes, entries: fz_history_append__fha_entries, wrote: no, repaired: fz_history_append__fha_recovery.repaired, recovered: fz_history_append__fha_recovery.recovered, message: ""}
        end
    end
    set fz_history_append__fha_entries to push(fz_history_append__fha_entries, fz_history_append__fha_value)
    set fz_history_append__fha_entries to fz_history_bounded(fz_history_append__fha_entries, fz_history_append__fha_limit)
    set fz_history_append__fha_written to fz_write_file_safe(fz_history_append__fha_path, fz_history_content(fz_history_append__fha_entries), fz_history_append__fha_backup)
    if fz_history_append__fha_written.ok is no then
        give back {ok: no, entries: fz_history_append__fha_entries, wrote: no, repaired: fz_history_append__fha_recovery.repaired, recovered: fz_history_append__fha_recovery.recovered, message: fz_history_append__fha_written.message}
    end
    give back {ok: yes, entries: fz_history_append__fha_entries, wrote: yes, repaired: fz_history_append__fha_recovery.repaired, recovered: fz_history_append__fha_recovery.recovered, message: ""}
end
to fz_history_record(fz_history_record__fhr_path, fz_history_record__fhr_query, fz_history_record__fhr_limit)
    give back fz_history_append(fz_history_record__fhr_path, fz_history_record__fhr_query, fz_history_record__fhr_limit, no)
end
to fz_history_record_with_options(fz_history_record_with_options__fhro_path, fz_history_record_with_options__fhro_query, fz_history_record_with_options__fhro_limit, fz_history_record_with_options__fhro_backup)
    give back fz_history_append(fz_history_record_with_options__fhro_path, fz_history_record_with_options__fhro_query, fz_history_record_with_options__fhro_limit, fz_history_record_with_options__fhro_backup)
end
to fz_persist_output(fz_persist_output__fpo_state, fz_persist_output__fpo_options)
    set fz_persist_output__fpo_output to fz_final_output(fz_persist_output__fpo_state)
    set fz_persist_output__fpo_file to fz_persist_output__fpo_options.output_file
    if fz_persist_output__fpo_file is "" or fz_persist_output__fpo_file is "-" then
        give back {ok: yes, output: fz_persist_output__fpo_output, message: fz_persist_output__fpo_state.message, wrote: no}
    end
    if fz_persist_output__fpo_state.action is "abort" or fz_persist_output__fpo_state.action is "" then
        give back {ok: yes, output: fz_persist_output__fpo_output, message: fz_persist_output__fpo_state.message, wrote: no}
    end
    set fz_persist_output__fpo_written to fz_write_file_safe(fz_persist_output__fpo_file, fz_persist_output__fpo_output, fz_get_field(fz_persist_output__fpo_options, "backup", no))
    if fz_persist_output__fpo_written.ok is no then
        give back {ok: no, output: fz_persist_output__fpo_output, message: fz_persist_output__fpo_written.message, wrote: no}
    end
    give back {ok: yes, output: fz_persist_output__fpo_output, message: fz_persist_output__fpo_state.message, wrote: yes}
end
to fz_interactive_finish(fz_interactive_finish__ifn_state, fz_interactive_finish__ifn_options)
    set fz_interactive_finish__ifn_persisted to fz_persist_output(fz_interactive_finish__ifn_state, fz_interactive_finish__ifn_options)
    set fz_interactive_finish__ifn_message to fz_interactive_finish__ifn_persisted.message
    if fz_interactive_finish__ifn_persisted.ok is yes and fz_interactive_finish__ifn_state.accepted is yes then
        if fz_get_field(fz_interactive_finish__ifn_options, "history", "") is not "" then
            set fz_interactive_finish__ifn_history to fz_history_record_with_options(fz_get_field(fz_interactive_finish__ifn_options, "history", ""), fz_interactive_finish__ifn_state.query, fz_get_field(fz_interactive_finish__ifn_options, "history_limit", FZ_DEFAULT_HISTORY_LIMIT), fz_get_field(fz_interactive_finish__ifn_options, "backup", no))
            if fz_interactive_finish__ifn_history.ok is no then
                set fz_interactive_finish__ifn_message to fz_interactive_finish__ifn_message + " (history: " + fz_interactive_finish__ifn_history.message + ")"
            end
        end
    end
    set fz_interactive_finish__ifn_count to 0
    if fz_interactive_finish__ifn_state.accepted is yes then
        set fz_interactive_finish__ifn_selected to fz_selection_count(fz_interactive_finish__ifn_state)
        if fz_interactive_finish__ifn_selected > 0 then
            set fz_interactive_finish__ifn_count to fz_interactive_finish__ifn_selected
        else if fz_current_result(fz_interactive_finish__ifn_state) is not nothing then
            set fz_interactive_finish__ifn_count to 1
        end
    end
    give back {ok: fz_interactive_finish__ifn_persisted.ok, output: fz_interactive_finish__ifn_persisted.output, message: fz_interactive_finish__ifn_message, accepted: fz_interactive_finish__ifn_state.accepted, count: fz_interactive_finish__ifn_count}
end
to fz_interactive_loop(fz_interactive_loop__fil_state, fz_interactive_loop__fil_options)
    if fz_get_field(fz_interactive_loop__fil_options, "tui_mode", "line") is "raw" then
        give back fz_interactive_loop_raw(fz_interactive_loop__fil_state, fz_interactive_loop__fil_options)
    end
    set fz_interactive_loop__fil_current to fz_interactive_loop__fil_state
    while fz_interactive_loop__fil_current.running is yes
        set fz_interactive_loop__fil_current to fz_preview_begin(fz_interactive_loop__fil_current)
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
    fz_preview_cleanup(fz_interactive_loop__fil_current)
    give back fz_interactive_finish(fz_interactive_loop__fil_current, fz_interactive_loop__fil_options)
end
to fz_interactive_loop_raw(fz_interactive_loop_raw__ilr_state, fz_interactive_loop_raw__ilr_options)
    set fz_interactive_loop_raw__ilr_current to fz_interactive_loop_raw__ilr_state
    say fz_alternate_screen_enter()
    while fz_interactive_loop_raw__ilr_current.running is yes
        set fz_interactive_loop_raw__ilr_current to fz_preview_begin(fz_interactive_loop_raw__ilr_current)
        say fz_ansi_clear(fz_interactive_loop_raw__ilr_current)
        say fz_render(fz_interactive_loop_raw__ilr_current)
        set fz_interactive_loop_raw__ilr_key to nothing
        try
            set fz_interactive_loop_raw__ilr_key to tui.poll_key([])
        catch fz_interactive_loop_raw__ilr_error
            set fz_interactive_loop_raw__ilr_key to "esc"
        end
        if fz_interactive_loop_raw__ilr_key is nothing then
            time.sleep(FZ_RAW_POLL_SLEEP_SECONDS)
        else
            set fz_interactive_loop_raw__ilr_keys to fz_collect_raw_keys(to_text(fz_interactive_loop_raw__ilr_key))
            set fz_interactive_loop_raw__ilr_batch to fz_debounce_batch(fz_interactive_loop_raw__ilr_keys, fz_get_field(fz_interactive_loop_raw__ilr_options, "debounce_ms", FZ_DEFAULT_DEBOUNCE_MS))
            set fz_interactive_loop_raw__ilr_current to fz_apply_keys(fz_interactive_loop_raw__ilr_current, fz_interactive_loop_raw__ilr_batch.keys)
        end
    end
    say fz_alternate_screen_leave()
    fz_preview_cleanup(fz_interactive_loop_raw__ilr_current)
    give back fz_interactive_finish(fz_interactive_loop_raw__ilr_current, fz_interactive_loop_raw__ilr_options)
end
to fz_run_history_action(fz_run_history_action__frha_options)
    set fz_run_history_action__frha_path to fz_run_history_action__frha_options.history
    if fz_run_history_action__frha_options.history_clear is yes then
        set fz_run_history_action__frha_result to fz_history_clear(fz_run_history_action__frha_path)
        if fz_run_history_action__frha_result.ok is no then
            give back {ok: no, output: "", message: fz_run_history_action__frha_result.message}
        end
        set fz_run_history_action__frha_message to "History cleared: " + to_text(fz_run_history_action__frha_result.cleared) + " entries removed"
        give back {ok: yes, output: fz_run_history_action__frha_message, message: fz_run_history_action__frha_message}
    end
    if fz_run_history_action__frha_options.history_verify is yes then
        set fz_run_history_action__frha_result to fz_history_verify(fz_run_history_action__frha_path)
        if fz_run_history_action__frha_result.ok is no then
            give back {ok: no, output: "", message: fz_run_history_action__frha_result.message}
        end
        set fz_run_history_action__frha_message to "History verification: OK (" + to_text(fz_run_history_action__frha_result.valid) + " entries)"
        give back {ok: yes, output: fz_run_history_action__frha_message, message: fz_run_history_action__frha_message}
    end
    if fz_run_history_action__frha_options.history_recover is yes then
        set fz_run_history_action__frha_result to fz_history_recover(fz_run_history_action__frha_path)
        if fz_run_history_action__frha_result.ok is no then
            give back {ok: no, output: "", message: fz_run_history_action__frha_result.message}
        end
        set fz_run_history_action__frha_message to "History recovered: " + to_text(fz_run_history_action__frha_result.valid) + " entries"
        if fz_run_history_action__frha_result.backup_used is yes then
            set fz_run_history_action__frha_message to fz_run_history_action__frha_message + " (from backup)"
        end
        give back {ok: yes, output: fz_run_history_action__frha_message, message: fz_run_history_action__frha_message}
    end
    if fz_run_history_action__frha_options.repair_history is yes then
        set fz_run_history_action__frha_result to fz_history_repair(fz_run_history_action__frha_path)
        if fz_run_history_action__frha_result.ok is no then
            give back {ok: no, output: "", message: fz_run_history_action__frha_result.message}
        end
        set fz_run_history_action__frha_message to "History repaired: " + to_text(fz_run_history_action__frha_result.repaired) + " line(s) removed"
        give back {ok: yes, output: fz_run_history_action__frha_message, message: fz_run_history_action__frha_message}
    end
    if fz_run_history_action__frha_options.history_import_set is yes then
        set fz_run_history_action__frha_result to fz_history_import(fz_run_history_action__frha_path, fz_run_history_action__frha_options.history_import, fz_run_history_action__frha_options.history_limit)
        if fz_run_history_action__frha_result.ok is no then
            give back {ok: no, output: "", message: fz_run_history_action__frha_result.message}
        end
        set fz_run_history_action__frha_message to "History imported: " + to_text(fz_run_history_action__frha_result.imported) + " entries"
        give back {ok: yes, output: fz_run_history_action__frha_message, message: fz_run_history_action__frha_message}
    end
    if fz_run_history_action__frha_options.history_export is yes then
        set fz_run_history_action__frha_result to fz_history_export(fz_run_history_action__frha_path, fz_run_history_action__frha_options.history_limit)
        if fz_run_history_action__frha_result.ok is no then
            give back {ok: no, output: "", message: fz_run_history_action__frha_result.message}
        end
        if fz_run_history_action__frha_options.output_file is not "" and fz_run_history_action__frha_options.output_file is not "-" then
            set fz_run_history_action__frha_written to fz_write_file_safe(fz_run_history_action__frha_options.output_file, fz_run_history_action__frha_result.text, fz_run_history_action__frha_options.backup)
            if fz_run_history_action__frha_written.ok is no then
                give back {ok: no, output: "", message: fz_run_history_action__frha_written.message}
            end
        end
        give back {ok: yes, output: fz_run_history_action__frha_result.text, message: ""}
    end
    give back {ok: yes, output: "", message: ""}
end
to fz_run_value(fz_run__frn_arguments)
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
    if fz_run__frn_options.history_clear is yes or fz_run__frn_options.history_verify is yes or fz_run__frn_options.history_export is yes or fz_run__frn_options.history_import_set is yes or fz_run__frn_options.repair_history is yes or fz_run__frn_options.history_recover is yes then
        give back fz_run_history_action(fz_run__frn_options)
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
        set fz_run__frn_filter_options to {exact: fz_run__frn_options.exact, case_mode: fz_run__frn_options.case_mode, no_sort: fz_run__frn_options.no_sort, chunk_size: fz_run__frn_options.chunk_size, workers: fz_run__frn_options.workers, max_results: fz_run__frn_options.max_results}
        set fz_run__frn_filtered to fz_filter_output_with_options(fz_run__frn_loaded.candidates, fz_run__frn_options.filter, fz_run__frn_options.print_query, fz_run__frn_options.print0, fz_run__frn_filter_options)
        if fz_run__frn_options.output_file is not "" and fz_run__frn_options.output_file is not "-" then
            set fz_run__frn_written to fz_write_file_safe(fz_run__frn_options.output_file, fz_run__frn_filtered.output, fz_run__frn_options.backup)
            if fz_run__frn_written.ok is no then
                give back {ok: no, output: "", message: fz_run__frn_written.message}
            end
        end
        give back {ok: yes, output: fz_run__frn_filtered.output, message: "", count: fz_run__frn_filtered.count}
    end
    if fz_run__frn_options.stream is yes or (fz_uses_stdin(fz_run__frn_options) is yes and fz_get_field(fz_run__frn_options, "stdin_text", nothing) is not nothing) then
        set fz_run__frn_loaded to fz_load_candidates(fz_run__frn_options)
        if fz_run__frn_loaded.ok is no then
            give back {ok: no, output: "", message: fz_run__frn_loaded.message}
        end
        set fz_run__frn_stream_query to fz_run__frn_options.query
        if fz_run__frn_options.filter is not nothing then
            set fz_run__frn_stream_query to fz_run__frn_options.filter
        end
        set fz_run__frn_stream_options to {exact: fz_run__frn_options.exact, case_mode: fz_run__frn_options.case_mode, no_sort: fz_run__frn_options.no_sort, max_results: fz_run__frn_options.max_results, chunk_size: fz_run__frn_options.chunk_size, workers: fz_run__frn_options.workers}
        set fz_run__frn_streamed to fz_filter_output_with_options(fz_run__frn_loaded.candidates, fz_run__frn_stream_query, fz_run__frn_options.print_query, fz_run__frn_options.print0, fz_run__frn_stream_options)
        if fz_run__frn_options.output_file is not "" and fz_run__frn_options.output_file is not "-" then
            set fz_run__frn_stream_written to fz_write_file_safe(fz_run__frn_options.output_file, fz_run__frn_streamed.output, fz_run__frn_options.backup)
            if fz_run__frn_stream_written.ok is no then
                give back {ok: no, output: "", message: fz_run__frn_stream_written.message}
            end
        end
        give back {ok: yes, output: fz_run__frn_streamed.output, message: "", count: fz_run__frn_streamed.count, accepted: fz_run__frn_streamed.count > 0, dropped: fz_run__frn_loaded.dropped, terminal_sequences: no}
    end
    if fz_uses_stdin(fz_run__frn_options) then
        give back {ok: no, output: "", message: "Interactive mode cannot read candidates from stdin. Use --filter QUERY --input - or --stream for non-TTY input (FZF-006)."}
    end
    set fz_run__frn_loaded to fz_load_candidates(fz_run__frn_options)
    if fz_run__frn_loaded.ok is no then
        give back {ok: no, output: "", message: fz_run__frn_loaded.message}
    end
    if fz_run__frn_loaded.header is not "" and fz_run__frn_options.header is "" then
        set fz_run__frn_options.header to fz_run__frn_loaded.header
    end
    set fz_run__frn_state to fz_initial_state(fz_run__frn_loaded.candidates, fz_run__frn_options, fz_run__frn_parsed_bindings.bindings)
    set fz_run__frn_state.candidates_dropped to fz_get_field(fz_run__frn_loaded, "dropped", 0)
    if fz_run__frn_options.query is not "" then
        set fz_run__frn_state to fz_set_query(fz_run__frn_state, fz_run__frn_options.query)
        set fz_run__frn_state.preview_offset to fz_run__frn_options.preview_offset
    end
    if fz_run__frn_options.select_all is yes then
        set fz_run__frn_state to fz_select_all(fz_run__frn_state)
    end
    give back fz_interactive_loop(fz_run__frn_state, fz_run__frn_options)
end
to fz_attach_exit_status(fz_attach_exit_status__aes_result)
    set fz_attach_exit_status__aes_status to "match"
    set fz_attach_exit_status__aes_code to 0
    if fz_attach_exit_status__aes_result.ok is no then
        set fz_attach_exit_status__aes_status to "error"
        set fz_attach_exit_status__aes_code to 2
    else if fz_get_field(fz_attach_exit_status__aes_result, "accepted", yes) is no then
        set fz_attach_exit_status__aes_status to "no-match"
        set fz_attach_exit_status__aes_code to 1
    else if fz_has_field(fz_attach_exit_status__aes_result, "count") is yes and fz_get_field(fz_attach_exit_status__aes_result, "count", 0) is 0 then
        set fz_attach_exit_status__aes_status to "no-match"
        set fz_attach_exit_status__aes_code to 1
    end
    set fz_attach_exit_status__aes_result.status to fz_attach_exit_status__aes_status
    set fz_attach_exit_status__aes_result.exit_code to fz_attach_exit_status__aes_code
    give back fz_attach_exit_status__aes_result
end
to fz_exit_code(fz_exit_code__exc_result)
    give back fz_get_field(fz_exit_code__exc_result, "exit_code", 0)
end
to fz_run(fz_run__frn_arguments)
    give back fz_attach_exit_status(fz_run_value(fz_run__frn_arguments))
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
