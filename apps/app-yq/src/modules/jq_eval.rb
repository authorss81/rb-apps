import jq_core

module JqEval
    constant EV_MAX_STEPS to 250000
    constant EV_MAX_DEPTH to 512
    constant EV_MAX_SORT_ITEMS to 200000

    set ev_frames to []
    set ev_steps to 0

    to ev_drop_last(evd_items)
        import jq_eval
        set evd_out to []
        set evd_i to 0
        while evd_i < length(evd_items) - 1
            set evd_out to push(evd_out, evd_items[evd_i])
            set evd_i to evd_i + 1
        end
        give back evd_out
    end
    to ev_push(evp_frame)
        import jq_eval
        set ev_frames to push(ev_frames, evp_frame)
        give back nothing
    end
    to ev_pop()
        import jq_eval
        set evp_n to length(ev_frames)
        if evp_n is 0 then
            give back {}
        end
        set evp_frame to ev_frames[evp_n - 1]
        set ev_frames to jq_eval.ev_drop_last(ev_frames)
        give back evp_frame
    end
    to ev_reset()
        import jq_eval
        set ev_steps to 0
        set ev_frames to []
        give back nothing
    end
    to ev_ok(evok_values)
        import jq_eval
        give back {ok: yes, values: evok_values, message: "", offset: 0}
    end
    to ev_err(eve_message, eve_offset)
        import jq_eval
        give back {ok: no, values: [], message: eve_message, offset: eve_offset}
    end
    to ev_truthy(evt_value)
        import jq_eval
        if evt_value is nothing then
            give back no
        end
        if evt_value is no then
            give back no
        end
        give back yes
    end
    to ev_type(evty_value)
        import jq_eval
        if evty_value is nothing then
            give back "null"
        end
        if evty_value is yes or evty_value is no then
            give back "boolean"
        end
        set evty_kind to type_of(evty_value)
        if evty_kind is "number" then
            give back "number"
        end
        if evty_kind is "text" then
            give back "string"
        end
        if evty_kind is "list" then
            give back "array"
        end
        if evty_kind is "record" then
            give back "object"
        end
        give back "null"
    end
    to ev_env_get(eveg_env, eveg_name)
        import jq_eval
        set eveg_i to length(eveg_env) - 1
        while eveg_i >= 0
            set eveg_pair to eveg_env[eveg_i]
            if eveg_pair.name is eveg_name then
                give back {found: yes, value: eveg_pair.value}
            end
            set eveg_i to eveg_i - 1
        end
        give back {found: no, value: nothing}
    end
    to ev_env_set(eves_env, eves_name, eves_value)
        import jq_eval
        give back push(eves_env, {name: eves_name, value: eves_value})
    end
    to ev_has(evh_record, evh_key)
        import jq_eval
        for each evh_name in keys(evh_record)
            if evh_name is evh_key then
                give back yes
            end
        end
        give back no
    end
    to ev_obj_get(evog_record, evog_key)
        import jq_eval
        if jq_eval.ev_has(evog_record, evog_key) is yes then
            give back collections.field(evog_record, evog_key)
        end
        give back nothing
    end
    to ev_obj_values(evov_record)
        import jq_eval
        set evov_out to []
        for each evov_key in keys(evov_record)
            set evov_out to push(evov_out, collections.field(evov_record, evov_key))
        end
        give back evov_out
    end
    to ev_obj_set(evos_record, evos_key, evos_value)
        import jq_eval
        set evos_names to []
        set evos_values to []
        set evos_found to no
        for each evos_name in keys(evos_record)
            set evos_names to push(evos_names, evos_name)
            if evos_name is evos_key then
                set evos_values to push(evos_values, evos_value)
                set evos_found to yes
            else
                set evos_values to push(evos_values, collections.field(evos_record, evos_name))
            end
        end
        if evos_found is no then
            set evos_names to push(evos_names, evos_key)
            set evos_values to push(evos_values, evos_value)
        end
        give back collections.namedtuple(evos_names, evos_values)
    end
    to ev_to_text(evtt_value)
        import jq_eval
        if is_text(evtt_value) then
            give back evtt_value
        end
        if evtt_value is nothing then
            give back "null"
        end
        if evtt_value is yes then
            give back "true"
        end
        if evtt_value is no then
            give back "false"
        end
        if is_number(evtt_value) then
            give back to_text(evtt_value)
        end
        give back json.stringify(evtt_value)
    end
    to ev_normalize_index(evni_index, evni_length)
        import jq_eval
        if not is_number(evni_index) then
            give back 0
        end
        set evni_value to math.floor(evni_index)
        if evni_value < 0 then
            set evni_value to evni_value + evni_length
        end
        give back evni_value
    end
    to ev_equal(eveq_a, eveq_b)
        import jq_eval
        give back eveq_a is eveq_b
    end
    to ev_type_rank(evtr_value)
        import jq_eval
        if evtr_value is nothing then
            give back 0
        end
        if evtr_value is no then
            give back 1
        end
        if evtr_value is yes then
            give back 2
        end
        if is_number(evtr_value) then
            give back 3
        end
        if is_text(evtr_value) then
            give back 4
        end
        if is_list(evtr_value) then
            give back 5
        end
        if is_record(evtr_value) then
            give back 6
        end
        give back 7
    end
    to ev_less(evlt_a, evlt_b)
        import jq_eval
        import jq_core
        set evlt_ra to jq_eval.ev_type_rank(evlt_a)
        set evlt_rb to jq_eval.ev_type_rank(evlt_b)
        if evlt_ra < evlt_rb then
            give back yes
        end
        if evlt_ra > evlt_rb then
            give back no
        end
        if evlt_ra is 3 then
            give back evlt_a < evlt_b
        end
        if evlt_ra is 4 then
            give back jq_core.jq_text_compare(evlt_a, evlt_b) < 0
        end
        if evlt_ra is 5 then
            set evlt_i to 0
            while evlt_i < length(evlt_a) and evlt_i < length(evlt_b)
                if jq_eval.ev_equal(evlt_a[evlt_i], evlt_b[evlt_i]) is no then
                    give back jq_eval.ev_less(evlt_a[evlt_i], evlt_b[evlt_i])
                end
                set evlt_i to evlt_i + 1
            end
            give back length(evlt_a) < length(evlt_b)
        end
        if evlt_ra is 6 then
            set evlt_ka to jq_eval.ev_sort_values(keys(evlt_a))
            set evlt_kb to jq_eval.ev_sort_values(keys(evlt_b))
            set evlt_i to 0
            while evlt_i < length(evlt_ka) and evlt_i < length(evlt_kb)
                if evlt_ka[evlt_i] is not evlt_kb[evlt_i] then
                    give back jq_eval.ev_less(evlt_ka[evlt_i], evlt_kb[evlt_i])
                end
                set evlt_i to evlt_i + 1
            end
            if length(evlt_ka) is not length(evlt_kb) then
                give back length(evlt_ka) < length(evlt_kb)
            end
            set evlt_i to 0
            while evlt_i < length(evlt_ka)
                set evlt_va to collections.field(evlt_a, evlt_ka[evlt_i])
                set evlt_vb to collections.field(evlt_b, evlt_ka[evlt_i])
                if jq_eval.ev_equal(evlt_va, evlt_vb) is no then
                    give back jq_eval.ev_less(evlt_va, evlt_vb)
                end
                set evlt_i to evlt_i + 1
            end
            give back no
        end
        give back no
    end
    to ev_safe_arith(evsa_op, evsa_a, evsa_b)
        import jq_eval
        set evsa_value to nothing
        try
            if evsa_op is "+" then
                set evsa_value to evsa_a + evsa_b
            else if evsa_op is "-" then
                set evsa_value to evsa_a - evsa_b
            else if evsa_op is "*" then
                set evsa_value to evsa_a * evsa_b
            else if evsa_op is "/" then
                set evsa_value to evsa_a / evsa_b
            else if evsa_op is "%" then
                set evsa_value to evsa_a % evsa_b
            else if evsa_op is "neg" then
                set evsa_value to 0 - evsa_a
            end
        catch error of Error evsa_problem
            give back {ok: no, value: nothing, message: "number is out of range"}
        end
        if not is_number(evsa_value) then
            give back {ok: no, value: nothing, message: "number is out of range"}
        end
        give back {ok: yes, value: evsa_value, message: ""}
    end
    to ev_plus(evpl_a, evpl_b)
        import jq_eval
        if evpl_a is nothing then
            give back {ok: yes, value: evpl_b, message: ""}
        end
        if evpl_b is nothing then
            give back {ok: yes, value: evpl_a, message: ""}
        end
        if is_number(evpl_a) and is_number(evpl_b) then
            give back jq_eval.ev_safe_arith("+", evpl_a, evpl_b)
        end
        if is_text(evpl_a) and is_text(evpl_b) then
            give back {ok: yes, value: evpl_a + evpl_b, message: ""}
        end
        if is_list(evpl_a) and is_list(evpl_b) then
            give back {ok: yes, value: chain(evpl_a, evpl_b), message: ""}
        end
        if is_record(evpl_a) and is_record(evpl_b) then
            set evpl_out to evpl_a
            for each evpl_key in keys(evpl_b)
                set evpl_out to jq_eval.ev_obj_set(evpl_out, evpl_key, collections.field(evpl_b, evpl_key))
            end
            give back {ok: yes, value: evpl_out, message: ""}
        end
        give back {ok: no, value: nothing, message: "cannot add " + jq_eval.ev_type(evpl_a) + " and " + jq_eval.ev_type(evpl_b)}
    end
    to ev_binary(evbn_op, evbn_a, evbn_b)
        import jq_eval
        if evbn_op is "==" then
            give back {ok: yes, value: jq_eval.ev_equal(evbn_a, evbn_b), message: ""}
        end
        if evbn_op is "!=" then
            give back {ok: yes, value: not jq_eval.ev_equal(evbn_a, evbn_b), message: ""}
        end
        if evbn_op is "<" then
            give back {ok: yes, value: jq_eval.ev_less(evbn_a, evbn_b), message: ""}
        end
        if evbn_op is "<=" then
            give back {ok: yes, value: jq_eval.ev_less(evbn_b, evbn_a) is no, message: ""}
        end
        if evbn_op is ">" then
            give back {ok: yes, value: jq_eval.ev_less(evbn_b, evbn_a), message: ""}
        end
        if evbn_op is ">=" then
            give back {ok: yes, value: jq_eval.ev_less(evbn_a, evbn_b) is no, message: ""}
        end
        if evbn_op is "+" then
            give back jq_eval.ev_plus(evbn_a, evbn_b)
        end
        if not is_number(evbn_a) or not is_number(evbn_b) then
            give back {ok: no, value: nothing, message: "operator " + evbn_op + " needs numbers"}
        end
        if evbn_op is "-" then
            give back jq_eval.ev_safe_arith("-", evbn_a, evbn_b)
        end
        if evbn_op is "*" then
            give back jq_eval.ev_safe_arith("*", evbn_a, evbn_b)
        end
        if evbn_op is "/" then
            if evbn_b is 0 then
                give back {ok: no, value: nothing, message: "division by zero"}
            end
            give back jq_eval.ev_safe_arith("/", evbn_a, evbn_b)
        end
        if evbn_op is "%" then
            if evbn_b is 0 then
                give back {ok: no, value: nothing, message: "modulo by zero"}
            end
            give back jq_eval.ev_safe_arith("%", evbn_a, evbn_b)
        end
        give back {ok: no, value: nothing, message: "unknown operator " + evbn_op}
    end
    to ev_field_value(evfv_base, evfv_key, evfv_pos)
        import jq_eval
        if evfv_base is nothing then
            give back jq_eval.ev_ok([nothing])
        end
        if is_record(evfv_base) then
            give back jq_eval.ev_ok([jq_eval.ev_obj_get(evfv_base, evfv_key)])
        end
        give back jq_eval.ev_err("cannot index " + jq_eval.ev_type(evfv_base) + " with string '" + evfv_key + "'", evfv_pos)
    end
    to ev_index_value(eviv_base, eviv_index, eviv_pos)
        import jq_eval
        if eviv_base is nothing then
            give back jq_eval.ev_ok([nothing])
        end
        if is_list(eviv_base) and is_number(eviv_index) then
            set eviv_at to jq_eval.ev_normalize_index(eviv_index, length(eviv_base))
            if eviv_at >= 0 and eviv_at < length(eviv_base) then
                give back jq_eval.ev_ok([eviv_base[eviv_at]])
            end
            give back jq_eval.ev_ok([nothing])
        end
        if is_record(eviv_base) and is_text(eviv_index) then
            give back jq_eval.ev_ok([jq_eval.ev_obj_get(eviv_base, eviv_index)])
        end
        if is_text(eviv_base) and is_number(eviv_index) then
            set eviv_at to jq_eval.ev_normalize_index(eviv_index, length(eviv_base))
            if eviv_at >= 0 and eviv_at < length(eviv_base) then
                give back jq_eval.ev_ok([text.slice(eviv_base, eviv_at, 1)])
            end
            give back jq_eval.ev_ok([nothing])
        end
        give back jq_eval.ev_err("cannot index " + jq_eval.ev_type(eviv_base) + " with " + jq_eval.ev_type(eviv_index), eviv_pos)
    end
    to ev_slice_value(evsv_base, evsv_start, evsv_stop, evsv_pos)
        import jq_eval
        if evsv_base is nothing then
            give back jq_eval.ev_ok([nothing])
        end
        if not is_list(evsv_base) and not is_text(evsv_base) then
            give back jq_eval.ev_err("cannot slice " + jq_eval.ev_type(evsv_base), evsv_pos)
        end
        set evsv_len to length(evsv_base)
        set evsv_from to 0
        set evsv_to to evsv_len
        if evsv_start is not nothing then
            if not is_number(evsv_start) then
                give back jq_eval.ev_err("slice start must be a number", evsv_pos)
            end
            set evsv_from to jq_eval.ev_normalize_index(evsv_start, evsv_len)
        end
        if evsv_stop is not nothing then
            if not is_number(evsv_stop) then
                give back jq_eval.ev_err("slice end must be a number", evsv_pos)
            end
            set evsv_to to jq_eval.ev_normalize_index(evsv_stop, evsv_len)
        end
        if evsv_from < 0 then
            set evsv_from to 0
        end
        if evsv_from > evsv_len then
            set evsv_from to evsv_len
        end
        if evsv_to < 0 then
            set evsv_to to 0
        end
        if evsv_to > evsv_len then
            set evsv_to to evsv_len
        end
        if evsv_to < evsv_from then
            set evsv_to to evsv_from
        end
        if is_text(evsv_base) then
            give back jq_eval.ev_ok([text.slice(evsv_base, evsv_from, evsv_to - evsv_from)])
        end
        set evsv_out to []
        set evsv_i to evsv_from
        while evsv_i < evsv_to
            set evsv_out to push(evsv_out, evsv_base[evsv_i])
            set evsv_i to evsv_i + 1
        end
        give back jq_eval.ev_ok([evsv_out])
    end
    to ev_iterate_value(evit_base, evit_pos)
        import jq_eval
        if is_list(evit_base) then
            give back jq_eval.ev_ok(evit_base)
        end
        if is_record(evit_base) then
            give back jq_eval.ev_ok(jq_eval.ev_obj_values(evit_base))
        end
        give back jq_eval.ev_err("cannot iterate over " + jq_eval.ev_type(evit_base), evit_pos)
    end
    to ev_contains_deep(evcd_container, evcd_wanted)
        import jq_eval
        if is_text(evcd_container) and is_text(evcd_wanted) then
            give back text.contains(evcd_container, evcd_wanted)
        end
        if is_list(evcd_container) then
            if is_list(evcd_wanted) then
                set evcd_i to 0
                while evcd_i < length(evcd_wanted)
                    set evcd_found to no
                    for each evcd_item in evcd_container
                        if jq_eval.ev_contains_deep(evcd_item, evcd_wanted[evcd_i]) then
                            set evcd_found to yes
                        end
                    end
                    if evcd_found is no then
                        give back no
                    end
                    set evcd_i to evcd_i + 1
                end
                give back yes
            end
            for each evcd_item in evcd_container
                if jq_eval.ev_contains_deep(evcd_item, evcd_wanted) then
                    give back yes
                end
            end
            give back no
        end
        if is_record(evcd_container) then
            if not is_record(evcd_wanted) then
                give back no
            end
            for each evcd_key in keys(evcd_wanted)
                if jq_eval.ev_has(evcd_container, evcd_key) is no then
                    give back no
                end
                if jq_eval.ev_contains_deep(collections.field(evcd_container, evcd_key), collections.field(evcd_wanted, evcd_key)) is no then
                    give back no
                end
            end
            give back yes
        end
        give back jq_eval.ev_equal(evcd_container, evcd_wanted)
    end
    to ev_entries(evet_record)
        import jq_eval
        set evet_out to []
        for each evet_key in keys(evet_record)
            set evet_out to push(evet_out, {key: evet_key, value: collections.field(evet_record, evet_key)})
        end
        give back evet_out
    end
    to ev_from_entries(evfe_entries)
        import jq_eval
        if not is_list(evfe_entries) then
            give back {ok: no, value: nothing, message: "from_entries needs an array"}
        end
        set evfe_out to {}
        for each evfe_entry in evfe_entries
            if not is_record(evfe_entry) then
                give back {ok: no, value: nothing, message: "from_entries needs each entry to be an object"}
            end
            set evfe_key to jq_eval.ev_obj_get(evfe_entry, "key")
            if evfe_key is nothing then
                set evfe_key to jq_eval.ev_obj_get(evfe_entry, "Key")
            end
            if evfe_key is nothing then
                set evfe_key to jq_eval.ev_obj_get(evfe_entry, "name")
            end
            if evfe_key is nothing then
                set evfe_key to jq_eval.ev_obj_get(evfe_entry, "Name")
            end
            set evfe_value to jq_eval.ev_obj_get(evfe_entry, "value")
            if evfe_value is nothing then
                set evfe_value to jq_eval.ev_obj_get(evfe_entry, "Value")
            end
            if not is_text(evfe_key) then
                give back {ok: no, value: nothing, message: "from_entries needs string keys"}
            end
            set evfe_out to jq_eval.ev_obj_set(evfe_out, evfe_key, evfe_value)
        end
        give back {ok: yes, value: evfe_out, message: ""}
    end
    to ev_merge_values(evmv_left, evmv_right)
        import jq_eval
        set evmv_out to []
        set evmv_i to 0
        set evmv_j to 0
        while evmv_i < length(evmv_left) and evmv_j < length(evmv_right)
            if jq_eval.ev_less(evmv_right[evmv_j], evmv_left[evmv_i]) then
                set evmv_out to push(evmv_out, evmv_right[evmv_j])
                set evmv_j to evmv_j + 1
            else
                set evmv_out to push(evmv_out, evmv_left[evmv_i])
                set evmv_i to evmv_i + 1
            end
        end
        while evmv_i < length(evmv_left)
            set evmv_out to push(evmv_out, evmv_left[evmv_i])
            set evmv_i to evmv_i + 1
        end
        while evmv_j < length(evmv_right)
            set evmv_out to push(evmv_out, evmv_right[evmv_j])
            set evmv_j to evmv_j + 1
        end
        give back evmv_out
    end
    to ev_merge_pairs(evmp_left, evmp_right)
        import jq_eval
        set evmp_out to []
        set evmp_i to 0
        set evmp_j to 0
        while evmp_i < length(evmp_left) and evmp_j < length(evmp_right)
            if jq_eval.ev_less(evmp_right[evmp_j].key, evmp_left[evmp_i].key) then
                set evmp_out to push(evmp_out, evmp_right[evmp_j])
                set evmp_j to evmp_j + 1
            else
                set evmp_out to push(evmp_out, evmp_left[evmp_i])
                set evmp_i to evmp_i + 1
            end
        end
        while evmp_i < length(evmp_left)
            set evmp_out to push(evmp_out, evmp_left[evmp_i])
            set evmp_i to evmp_i + 1
        end
        while evmp_j < length(evmp_right)
            set evmp_out to push(evmp_out, evmp_right[evmp_j])
            set evmp_j to evmp_j + 1
        end
        give back evmp_out
    end
    to ev_sort_values(evsrt_values)
        import jq_eval
        if not is_list(evsrt_values) then
            give back []
        end
        if length(evsrt_values) <= 1 then
            give back evsrt_values
        end
        set evsrt_runs to []
        for each evsrt_value in evsrt_values
            set evsrt_runs to push(evsrt_runs, [evsrt_value])
        end
        while length(evsrt_runs) > 1
            set evsrt_next to []
            set evsrt_i to 0
            while evsrt_i < length(evsrt_runs)
                if evsrt_i + 1 < length(evsrt_runs) then
                    set evsrt_next to push(evsrt_next, jq_eval.ev_merge_values(evsrt_runs[evsrt_i], evsrt_runs[evsrt_i + 1]))
                else
                    set evsrt_next to push(evsrt_next, evsrt_runs[evsrt_i])
                end
                set evsrt_i to evsrt_i + 2
            end
            set evsrt_runs to evsrt_next
        end
        give back evsrt_runs[0]
    end
    to ev_sort_pairs(evsp_pairs)
        import jq_eval
        if not is_list(evsp_pairs) then
            give back []
        end
        if length(evsp_pairs) <= 1 then
            give back evsp_pairs
        end
        set evsp_runs to []
        for each evsp_pair in evsp_pairs
            set evsp_runs to push(evsp_runs, [evsp_pair])
        end
        while length(evsp_runs) > 1
            set evsp_next to []
            set evsp_i to 0
            while evsp_i < length(evsp_runs)
                if evsp_i + 1 < length(evsp_runs) then
                    set evsp_next to push(evsp_next, jq_eval.ev_merge_pairs(evsp_runs[evsp_i], evsp_runs[evsp_i + 1]))
                else
                    set evsp_next to push(evsp_next, evsp_runs[evsp_i])
                end
                set evsp_i to evsp_i + 2
            end
            set evsp_runs to evsp_next
        end
        give back evsp_runs[0]
    end
    to ev_unique_values(evuq_values)
        import jq_eval
        set evuq_sorted to jq_eval.ev_sort_values(evuq_values)
        set evuq_out to []
        set evuq_have to no
        set evuq_last to nothing
        for each evuq_value in evuq_sorted
            if evuq_have is no or jq_eval.ev_equal(evuq_last, evuq_value) is no then
                set evuq_out to push(evuq_out, evuq_value)
                set evuq_last to evuq_value
                set evuq_have to yes
            end
        end
        give back evuq_out
    end
    to ev_sort_values_checked(evsvc_values, evsvc_limit)
        import jq_eval
        if not is_list(evsvc_values) then
            give back {ok: no, values: [], message: "sort needs an array"}
        end
        if length(evsvc_values) > evsvc_limit then
            give back {ok: no, values: [], message: "sort input is too large"}
        end
        give back {ok: yes, values: jq_eval.ev_sort_values(evsvc_values), message: ""}
    end
    to ev_unique_values_checked(evuvc_values, evuvc_limit)
        import jq_eval
        if not is_list(evuvc_values) then
            give back {ok: no, values: [], message: "unique needs an array"}
        end
        if length(evuvc_values) > evuvc_limit then
            give back {ok: no, values: [], message: "unique input is too large"}
        end
        give back {ok: yes, values: jq_eval.ev_unique_values(evuvc_values), message: ""}
    end
    to ev_flatten_one(evfl_values)
        import jq_eval
        set evfl_out to []
        for each evfl_value in evfl_values
            if is_list(evfl_value) then
                for each evfl_inner in evfl_value
                    set evfl_out to push(evfl_out, evfl_inner)
                end
            else
                set evfl_out to push(evfl_out, evfl_value)
            end
        end
        give back evfl_out
    end
    to ev_builtin_noarg(evbn_name, evbn_input, evbn_pos)
        import jq_eval
        import jq_core
        if evbn_name is "empty" then
            give back jq_eval.ev_ok([])
        end
        if evbn_name is "not" then
            give back jq_eval.ev_ok([not jq_eval.ev_truthy(evbn_input)])
        end
        if evbn_name is "type" then
            give back jq_eval.ev_ok([jq_eval.ev_type(evbn_input)])
        end
        if evbn_name is "tostring" then
            give back jq_eval.ev_ok([jq_eval.ev_to_text(evbn_input)])
        end
        if evbn_name is "tojson" then
            give back jq_eval.ev_ok([json.stringify(evbn_input)])
        end
        if evbn_name is "fromjson" then
            if not is_text(evbn_input) then
                give back jq_eval.ev_err("fromjson needs text", evbn_pos)
            end
            set evbn_parsed to jq_core.jq_parse_json(evbn_input)
            if evbn_parsed.ok is no then
                give back jq_eval.ev_err(evbn_parsed.message, evbn_pos)
            end
            give back jq_eval.ev_ok([evbn_parsed.value])
        end
        if evbn_name is "tonumber" then
            if is_number(evbn_input) then
                give back jq_eval.ev_ok([evbn_input])
            end
            if not is_text(evbn_input) then
                give back jq_eval.ev_err("tonumber needs a string or number", evbn_pos)
            end
            try
                give back jq_eval.ev_ok([to_number(text.trim(evbn_input))])
            catch error
                give back jq_eval.ev_err("cannot parse number", evbn_pos)
            end
        end
        if evbn_name is "length" then
            if evbn_input is nothing then
                give back jq_eval.ev_ok([0])
            end
            if is_number(evbn_input) then
                give back jq_eval.ev_ok([math.abs(evbn_input)])
            end
            if is_record(evbn_input) then
                give back jq_eval.ev_ok([length(keys(evbn_input))])
            end
            if is_text(evbn_input) or is_list(evbn_input) then
                give back jq_eval.ev_ok([length(evbn_input)])
            end
            give back jq_eval.ev_err("length cannot be applied to " + jq_eval.ev_type(evbn_input), evbn_pos)
        end
        if evbn_name is "keys" then
            if is_record(evbn_input) then
                give back jq_eval.ev_ok([jq_eval.ev_sort_values(keys(evbn_input))])
            end
            if is_list(evbn_input) then
                set evbn_out to []
                set evbn_i to 0
                while evbn_i < length(evbn_input)
                    set evbn_out to push(evbn_out, evbn_i)
                    set evbn_i to evbn_i + 1
                end
                give back jq_eval.ev_ok([evbn_out])
            end
            give back jq_eval.ev_err("keys needs an object or array", evbn_pos)
        end
        if evbn_name is "values" then
            if is_record(evbn_input) then
                give back jq_eval.ev_ok(jq_eval.ev_obj_values(evbn_input))
            end
            give back jq_eval.ev_err("values needs an object", evbn_pos)
        end
        if evbn_name is "add" then
            if not is_list(evbn_input) then
                give back jq_eval.ev_err("add needs an array", evbn_pos)
            end
            set evbn_state to nothing
            for each evbn_item in evbn_input
                set evbn_sum to jq_eval.ev_plus(evbn_state, evbn_item)
                if evbn_sum.ok is no then
                    give back jq_eval.ev_err(evbn_sum.message, evbn_pos)
                end
                set evbn_state to evbn_sum.value
            end
            give back jq_eval.ev_ok([evbn_state])
        end
        if evbn_name is "reverse" then
            if is_text(evbn_input) then
                set evbn_out to ""
                set evbn_i to length(evbn_input) - 1
                while evbn_i >= 0
                    set evbn_out to evbn_out + text.slice(evbn_input, evbn_i, 1)
                    set evbn_i to evbn_i - 1
                end
                give back jq_eval.ev_ok([evbn_out])
            end
            if is_list(evbn_input) then
                set evbn_out to []
                set evbn_i to length(evbn_input) - 1
                while evbn_i >= 0
                    set evbn_out to push(evbn_out, evbn_input[evbn_i])
                    set evbn_i to evbn_i - 1
                end
                give back jq_eval.ev_ok([evbn_out])
            end
            give back jq_eval.ev_err("reverse needs an array or string", evbn_pos)
        end
        if evbn_name is "sort" then
            set evbn_sorted to jq_eval.ev_sort_values_checked(evbn_input, EV_MAX_SORT_ITEMS)
            if evbn_sorted.ok is no then
                give back jq_eval.ev_err(evbn_sorted.message, evbn_pos)
            end
            give back jq_eval.ev_ok([evbn_sorted.values])
        end
        if evbn_name is "unique" then
            set evbn_unique to jq_eval.ev_unique_values_checked(evbn_input, EV_MAX_SORT_ITEMS)
            if evbn_unique.ok is no then
                give back jq_eval.ev_err(evbn_unique.message, evbn_pos)
            end
            give back jq_eval.ev_ok([evbn_unique.values])
        end
        if evbn_name is "min" or evbn_name is "max" then
            if not is_list(evbn_input) then
                give back jq_eval.ev_err(evbn_name + " needs an array", evbn_pos)
            end
            if length(evbn_input) is 0 then
                give back jq_eval.ev_ok([nothing])
            end
            set evbn_best to evbn_input[0]
            for each evbn_item in evbn_input
                if evbn_name is "min" and jq_eval.ev_less(evbn_item, evbn_best) then
                    set evbn_best to evbn_item
                end
                if evbn_name is "max" and jq_eval.ev_less(evbn_best, evbn_item) then
                    set evbn_best to evbn_item
                end
            end
            give back jq_eval.ev_ok([evbn_best])
        end
        if evbn_name is "floor" or evbn_name is "ceil" or evbn_name is "round" or evbn_name is "sqrt" or evbn_name is "abs" then
            if not is_number(evbn_input) then
                give back jq_eval.ev_err(evbn_name + " needs a number", evbn_pos)
            end
            if evbn_name is "sqrt" and evbn_input < 0 then
                give back jq_eval.ev_ok([nothing])
            end
            set evbn_math to nothing
            try
                if evbn_name is "floor" then
                    set evbn_math to math.floor(evbn_input)
                else if evbn_name is "ceil" then
                    set evbn_math to math.ceil(evbn_input)
                else if evbn_name is "round" then
                    set evbn_math to math.round(evbn_input)
                else if evbn_name is "sqrt" then
                    set evbn_math to math.sqrt(evbn_input)
                else
                    set evbn_math to math.abs(evbn_input)
                end
            catch error of Error evbn_math_problem
                give back jq_eval.ev_err("math result is out of range", evbn_pos)
            end
            give back jq_eval.ev_ok([evbn_math])
        end
        if evbn_name is "ascii_downcase" then
            if not is_text(evbn_input) then
                give back jq_eval.ev_err("ascii_downcase needs text", evbn_pos)
            end
            give back jq_eval.ev_ok([text.lowercase(evbn_input)])
        end
        if evbn_name is "ascii_upcase" then
            if not is_text(evbn_input) then
                give back jq_eval.ev_err("ascii_upcase needs text", evbn_pos)
            end
            give back jq_eval.ev_ok([text.uppercase(evbn_input)])
        end
        if evbn_name is "first" then
            if is_list(evbn_input) then
                if length(evbn_input) is 0 then
                    give back jq_eval.ev_ok([])
                end
                give back jq_eval.ev_ok([evbn_input[0]])
            end
            give back jq_eval.ev_ok([evbn_input])
        end
        if evbn_name is "last" then
            if is_list(evbn_input) then
                if length(evbn_input) is 0 then
                    give back jq_eval.ev_ok([])
                end
                give back jq_eval.ev_ok([evbn_input[length(evbn_input) - 1]])
            end
            give back jq_eval.ev_ok([evbn_input])
        end
        if evbn_name is "flatten" then
            if not is_list(evbn_input) then
                give back jq_eval.ev_err("flatten needs an array", evbn_pos)
            end
            give back jq_eval.ev_ok([jq_eval.ev_flatten_one(evbn_input)])
        end
        if evbn_name is "to_entries" then
            if not is_record(evbn_input) then
                give back jq_eval.ev_err("to_entries needs an object", evbn_pos)
            end
            give back jq_eval.ev_ok([jq_eval.ev_entries(evbn_input)])
        end
        if evbn_name is "from_entries" then
            if not is_list(evbn_input) then
                give back jq_eval.ev_err("from_entries needs an array", evbn_pos)
            end
            set evbn_entries_result to jq_eval.ev_from_entries(evbn_input)
            if evbn_entries_result.ok is no then
                give back jq_eval.ev_err(evbn_entries_result.message, evbn_pos)
            end
            give back jq_eval.ev_ok([evbn_entries_result.value])
        end
        if evbn_name is "error" then
            if is_text(evbn_input) then
                give back jq_eval.ev_err(evbn_input, evbn_pos)
            end
            give back jq_eval.ev_err(jq_eval.ev_to_text(evbn_input), evbn_pos)
        end
        give back jq_eval.ev_err("unknown function '" + evbn_name + "'", evbn_pos)
    end
    to ev_builtin_arg(evbg_name, evbg_arg, evbg_input, evbg_pos)
        import jq_eval
        if evbg_name is "error" then
            if is_text(evbg_arg) then
                give back jq_eval.ev_err(evbg_arg, evbg_pos)
            end
            give back jq_eval.ev_err(jq_eval.ev_to_text(evbg_arg), evbg_pos)
        end
        if evbg_name is "has" then
            if is_record(evbg_input) and is_text(evbg_arg) then
                give back jq_eval.ev_ok([jq_eval.ev_has(evbg_input, evbg_arg)])
            end
            if is_list(evbg_input) and is_number(evbg_arg) then
                give back jq_eval.ev_ok([evbg_arg >= 0 and evbg_arg < length(evbg_input)])
            end
            give back jq_eval.ev_ok([no])
        end
        if evbg_name is "contains" then
            if is_text(evbg_input) and is_text(evbg_arg) then
                give back jq_eval.ev_ok([text.contains(evbg_input, evbg_arg)])
            end
            if is_list(evbg_input) or is_record(evbg_input) then
                give back jq_eval.ev_ok([jq_eval.ev_contains_deep(evbg_input, evbg_arg)])
            end
            give back jq_eval.ev_err("contains is not supported for " + jq_eval.ev_type(evbg_input), evbg_pos)
        end
        if evbg_name is "startswith" or evbg_name is "endswith" then
            if not is_text(evbg_input) or not is_text(evbg_arg) then
                give back jq_eval.ev_err(evbg_name + " needs text", evbg_pos)
            end
            if evbg_name is "startswith" then
                give back jq_eval.ev_ok([text.starts_with(evbg_input, evbg_arg)])
            end
            give back jq_eval.ev_ok([text.ends_with(evbg_input, evbg_arg)])
        end
        if evbg_name is "split" then
            if not is_text(evbg_input) or not is_text(evbg_arg) then
                give back jq_eval.ev_err("split needs two strings", evbg_pos)
            end
            if evbg_arg is "" then
                set evbg_chars to []
                set evbg_i to 0
                while evbg_i < length(evbg_input)
                    set evbg_chars to push(evbg_chars, text.slice(evbg_input, evbg_i, 1))
                    set evbg_i to evbg_i + 1
                end
                give back jq_eval.ev_ok([evbg_chars])
            end
            set evbg_split to nothing
            try
                set evbg_split to text.split(evbg_input, evbg_arg)
            catch error of Error evbg_problem
                give back jq_eval.ev_err("split could not process these strings", evbg_pos)
            end
            give back jq_eval.ev_ok([evbg_split])
        end
        if evbg_name is "join" then
            if not is_list(evbg_input) or not is_text(evbg_arg) then
                give back jq_eval.ev_err("join needs an array and a separator", evbg_pos)
            end
            set evbg_texts to []
            for each evbg_item in evbg_input
                set evbg_texts to push(evbg_texts, jq_eval.ev_to_text(evbg_item))
            end
            give back jq_eval.ev_ok([text.join(evbg_texts, evbg_arg)])
        end
        if evbg_name is "ltrimstr" then
            if not is_text(evbg_input) or not is_text(evbg_arg) then
                give back jq_eval.ev_err("ltrimstr needs text", evbg_pos)
            end
            if text.starts_with(evbg_input, evbg_arg) then
                give back jq_eval.ev_ok([text.slice(evbg_input, length(evbg_arg), length(evbg_input) - length(evbg_arg))])
            end
            give back jq_eval.ev_ok([evbg_input])
        end
        if evbg_name is "rtrimstr" then
            if not is_text(evbg_input) or not is_text(evbg_arg) then
                give back jq_eval.ev_err("rtrimstr needs text", evbg_pos)
            end
            if text.ends_with(evbg_input, evbg_arg) then
                give back jq_eval.ev_ok([text.slice(evbg_input, 0, length(evbg_input) - length(evbg_arg))])
            end
            give back jq_eval.ev_ok([evbg_input])
        end
        if evbg_name is "nth" then
            if not is_list(evbg_input) or not is_number(evbg_arg) then
                give back jq_eval.ev_err("nth needs an array and an index", evbg_pos)
            end
            set evbg_at to jq_eval.ev_normalize_index(evbg_arg, length(evbg_input))
            if evbg_at >= 0 and evbg_at < length(evbg_input) then
                give back jq_eval.ev_ok([evbg_input[evbg_at]])
            end
            give back jq_eval.ev_ok([])
        end
        give back jq_eval.ev_err("unknown function '" + evbg_name + "'", evbg_pos)
    end
    to ev_node(evn_node, evn_input, evn_env, evn_depth)
        import jq_eval
        set ev_steps to ev_steps + 1
        if ev_steps > EV_MAX_STEPS then
            give back jq_eval.ev_err("filter exceeded the maximum step count", 0)
        end
        if evn_depth > EV_MAX_DEPTH then
            give back jq_eval.ev_err("filter exceeded the maximum depth", 0)
        end
        set evn_pos to evn_node.pos
        set evn_kind to evn_node.kind
        if evn_kind is "literal" then
            give back jq_eval.ev_ok([evn_node.value])
        end
        if evn_kind is "identity" then
            give back jq_eval.ev_ok([evn_input])
        end
        if evn_kind is "var" then
            set evn_found to jq_eval.ev_env_get(evn_env, evn_node.name)
            if evn_found.found is no then
                give back jq_eval.ev_err("undefined variable $" + evn_node.name, evn_pos)
            end
            give back jq_eval.ev_ok([evn_found.value])
        end
        if evn_kind is "field" then
            jq_eval.ev_push({node: evn_node, input: evn_input, env: evn_env, depth: evn_depth, pos: evn_pos})
            set evn_base_res to jq_eval.ev_node(evn_node.base, evn_input, evn_env, evn_depth + 1)
            set evn_frame to jq_eval.ev_pop()
            set evn_node to evn_frame.node
            set evn_input to evn_frame.input
            set evn_env to evn_frame.env
            set evn_depth to evn_frame.depth
            set evn_pos to evn_frame.pos
            if evn_base_res.ok is no then
                give back evn_base_res
            end
            set evn_out to []
            for each evn_base_value in evn_base_res.values
                set evn_one to jq_eval.ev_field_value(evn_base_value, evn_node.key, evn_pos)
                if evn_one.ok is no then
                    give back evn_one
                end
                set evn_out to chain(evn_out, evn_one.values)
            end
            give back jq_eval.ev_ok(evn_out)
        end
        if evn_kind is "index" then
            jq_eval.ev_push({node: evn_node, input: evn_input, env: evn_env, depth: evn_depth, pos: evn_pos})
            set evn_base_res to jq_eval.ev_node(evn_node.base, evn_input, evn_env, evn_depth + 1)
            set evn_frame to jq_eval.ev_pop()
            set evn_node to evn_frame.node
            set evn_input to evn_frame.input
            set evn_env to evn_frame.env
            set evn_depth to evn_frame.depth
            set evn_pos to evn_frame.pos
            if evn_base_res.ok is no then
                give back evn_base_res
            end
            jq_eval.ev_push({node: evn_node, input: evn_input, env: evn_env, depth: evn_depth, pos: evn_pos, base_res: evn_base_res})
            set evn_idx_res to jq_eval.ev_node(evn_node.index, evn_input, evn_env, evn_depth + 1)
            set evn_frame to jq_eval.ev_pop()
            set evn_node to evn_frame.node
            set evn_input to evn_frame.input
            set evn_env to evn_frame.env
            set evn_depth to evn_frame.depth
            set evn_pos to evn_frame.pos
            set evn_base_res to evn_frame.base_res
            if evn_idx_res.ok is no then
                give back evn_idx_res
            end
            set evn_out to []
            for each evn_base_value in evn_base_res.values
                for each evn_index_value in evn_idx_res.values
                    set evn_one to jq_eval.ev_index_value(evn_base_value, evn_index_value, evn_pos)
                    if evn_one.ok is no then
                        give back evn_one
                    end
                    set evn_out to chain(evn_out, evn_one.values)
                end
            end
            give back jq_eval.ev_ok(evn_out)
        end
        if evn_kind is "slice" then
            jq_eval.ev_push({node: evn_node, input: evn_input, env: evn_env, depth: evn_depth, pos: evn_pos})
            set evn_base_res to jq_eval.ev_node(evn_node.base, evn_input, evn_env, evn_depth + 1)
            set evn_frame to jq_eval.ev_pop()
            set evn_node to evn_frame.node
            set evn_input to evn_frame.input
            set evn_env to evn_frame.env
            set evn_depth to evn_frame.depth
            set evn_pos to evn_frame.pos
            if evn_base_res.ok is no then
                give back evn_base_res
            end
            set evn_start_vals to [nothing]
            if evn_node.start is not nothing then
                jq_eval.ev_push({node: evn_node, input: evn_input, env: evn_env, depth: evn_depth, pos: evn_pos, base_res: evn_base_res})
                set evn_start_res to jq_eval.ev_node(evn_node.start, evn_input, evn_env, evn_depth + 1)
                set evn_frame to jq_eval.ev_pop()
                set evn_node to evn_frame.node
                set evn_input to evn_frame.input
                set evn_env to evn_frame.env
                set evn_depth to evn_frame.depth
                set evn_pos to evn_frame.pos
                set evn_base_res to evn_frame.base_res
                if evn_start_res.ok is no then
                    give back evn_start_res
                end
                set evn_start_vals to evn_start_res.values
            end
            set evn_stop_vals to [nothing]
            if evn_node.stop is not nothing then
                jq_eval.ev_push({node: evn_node, input: evn_input, env: evn_env, depth: evn_depth, pos: evn_pos, base_res: evn_base_res, start_vals: evn_start_vals})
                set evn_stop_res to jq_eval.ev_node(evn_node.stop, evn_input, evn_env, evn_depth + 1)
                set evn_frame to jq_eval.ev_pop()
                set evn_node to evn_frame.node
                set evn_input to evn_frame.input
                set evn_env to evn_frame.env
                set evn_depth to evn_frame.depth
                set evn_pos to evn_frame.pos
                set evn_base_res to evn_frame.base_res
                set evn_start_vals to evn_frame.start_vals
                if evn_stop_res.ok is no then
                    give back evn_stop_res
                end
                set evn_stop_vals to evn_stop_res.values
            end
            set evn_out to []
            for each evn_base_value in evn_base_res.values
                for each evn_start_value in evn_start_vals
                    for each evn_stop_value in evn_stop_vals
                        set evn_one to jq_eval.ev_slice_value(evn_base_value, evn_start_value, evn_stop_value, evn_pos)
                        if evn_one.ok is no then
                            give back evn_one
                        end
                        set evn_out to chain(evn_out, evn_one.values)
                    end
                end
            end
            give back jq_eval.ev_ok(evn_out)
        end
        if evn_kind is "iterate" then
            jq_eval.ev_push({node: evn_node, input: evn_input, env: evn_env, depth: evn_depth, pos: evn_pos})
            set evn_base_res to jq_eval.ev_node(evn_node.base, evn_input, evn_env, evn_depth + 1)
            set evn_frame to jq_eval.ev_pop()
            set evn_node to evn_frame.node
            set evn_input to evn_frame.input
            set evn_env to evn_frame.env
            set evn_depth to evn_frame.depth
            set evn_pos to evn_frame.pos
            if evn_base_res.ok is no then
                give back evn_base_res
            end
            set evn_out to []
            for each evn_base_value in evn_base_res.values
                set evn_one to jq_eval.ev_iterate_value(evn_base_value, evn_pos)
                if evn_one.ok is no then
                    give back evn_one
                end
                set evn_out to chain(evn_out, evn_one.values)
            end
            give back jq_eval.ev_ok(evn_out)
        end
        if evn_kind is "optional" then
            jq_eval.ev_push({pos: evn_pos})
            set evn_inner to jq_eval.ev_node(evn_node.expr, evn_input, evn_env, evn_depth + 1)
            set evn_frame to jq_eval.ev_pop()
            set evn_pos to evn_frame.pos
            if evn_inner.ok is no then
                give back jq_eval.ev_ok([])
            end
            give back evn_inner
        end
        if evn_kind is "array" then
            set evn_collected to []
            set evn_i to 0
            while evn_i < length(evn_node.elems)
                jq_eval.ev_push({node: evn_node, input: evn_input, env: evn_env, depth: evn_depth, pos: evn_pos, collected: evn_collected, i: evn_i})
                set evn_elem_res to jq_eval.ev_node(evn_node.elems[evn_i], evn_input, evn_env, evn_depth + 1)
                set evn_frame to jq_eval.ev_pop()
                set evn_node to evn_frame.node
                set evn_input to evn_frame.input
                set evn_env to evn_frame.env
                set evn_depth to evn_frame.depth
                set evn_pos to evn_frame.pos
                set evn_collected to evn_frame.collected
                set evn_i to evn_frame.i
                if evn_elem_res.ok is no then
                    give back evn_elem_res
                end
                set evn_collected to chain(evn_collected, evn_elem_res.values)
                set evn_i to evn_i + 1
            end
            give back jq_eval.ev_ok([evn_collected])
        end
        if evn_kind is "object" then
            set evn_objects to [{}]
            set evn_i to 0
            while evn_i < length(evn_node.entries)
                set evn_entry to evn_node.entries[evn_i]
                set evn_keys to [evn_entry.key]
                if evn_entry.dynamic is yes then
                    jq_eval.ev_push({node: evn_node, input: evn_input, env: evn_env, depth: evn_depth, pos: evn_pos, objects: evn_objects, i: evn_i, entry: evn_entry})
                    set evn_key_res to jq_eval.ev_node(evn_entry.key, evn_input, evn_env, evn_depth + 1)
                    set evn_frame to jq_eval.ev_pop()
                    set evn_node to evn_frame.node
                    set evn_input to evn_frame.input
                    set evn_env to evn_frame.env
                    set evn_depth to evn_frame.depth
                    set evn_pos to evn_frame.pos
                    set evn_objects to evn_frame.objects
                    set evn_i to evn_frame.i
                    set evn_entry to evn_frame.entry
                    if evn_key_res.ok is no then
                        give back evn_key_res
                    end
                    set evn_keys to evn_key_res.values
                end
                jq_eval.ev_push({node: evn_node, input: evn_input, env: evn_env, depth: evn_depth, pos: evn_pos, objects: evn_objects, i: evn_i, entry: evn_entry, keys: evn_keys})
                set evn_value_res to jq_eval.ev_node(evn_entry.value, evn_input, evn_env, evn_depth + 1)
                set evn_frame to jq_eval.ev_pop()
                set evn_node to evn_frame.node
                set evn_input to evn_frame.input
                set evn_env to evn_frame.env
                set evn_depth to evn_frame.depth
                set evn_pos to evn_frame.pos
                set evn_objects to evn_frame.objects
                set evn_i to evn_frame.i
                set evn_entry to evn_frame.entry
                set evn_keys to evn_frame.keys
                if evn_value_res.ok is no then
                    give back evn_value_res
                end
                set evn_next_objects to []
                for each evn_obj in evn_objects
                    for each evn_key in evn_keys
                        if not is_text(evn_key) then
                            give back jq_eval.ev_err("object keys must be strings", evn_pos)
                        end
                        for each evn_value in evn_value_res.values
                            set evn_next_objects to push(evn_next_objects, jq_eval.ev_obj_set(evn_obj, evn_key, evn_value))
                        end
                    end
                end
                set evn_objects to evn_next_objects
                set evn_i to evn_i + 1
            end
            give back jq_eval.ev_ok(evn_objects)
        end
        if evn_kind is "pipe" then
            jq_eval.ev_push({node: evn_node, input: evn_input, env: evn_env, depth: evn_depth, pos: evn_pos})
            set evn_left_res to jq_eval.ev_node(evn_node.left, evn_input, evn_env, evn_depth + 1)
            set evn_frame to jq_eval.ev_pop()
            set evn_node to evn_frame.node
            set evn_input to evn_frame.input
            set evn_env to evn_frame.env
            set evn_depth to evn_frame.depth
            set evn_pos to evn_frame.pos
            if evn_left_res.ok is no then
                give back evn_left_res
            end
            set evn_out to []
            set evn_i to 0
            while evn_i < length(evn_left_res.values)
                jq_eval.ev_push({node: evn_node, input: evn_input, env: evn_env, depth: evn_depth, pos: evn_pos, left_res: evn_left_res, out: evn_out, i: evn_i})
                set evn_right_res to jq_eval.ev_node(evn_node.right, evn_left_res.values[evn_i], evn_env, evn_depth + 1)
                set evn_frame to jq_eval.ev_pop()
                set evn_node to evn_frame.node
                set evn_input to evn_frame.input
                set evn_env to evn_frame.env
                set evn_depth to evn_frame.depth
                set evn_pos to evn_frame.pos
                set evn_left_res to evn_frame.left_res
                set evn_out to evn_frame.out
                set evn_i to evn_frame.i
                if evn_right_res.ok is no then
                    give back evn_right_res
                end
                set evn_out to chain(evn_out, evn_right_res.values)
                set evn_i to evn_i + 1
            end
            give back jq_eval.ev_ok(evn_out)
        end
        if evn_kind is "comma" then
            jq_eval.ev_push({node: evn_node, input: evn_input, env: evn_env, depth: evn_depth, pos: evn_pos})
            set evn_left_res to jq_eval.ev_node(evn_node.left, evn_input, evn_env, evn_depth + 1)
            set evn_frame to jq_eval.ev_pop()
            set evn_node to evn_frame.node
            set evn_input to evn_frame.input
            set evn_env to evn_frame.env
            set evn_depth to evn_frame.depth
            set evn_pos to evn_frame.pos
            if evn_left_res.ok is no then
                give back evn_left_res
            end
            jq_eval.ev_push({node: evn_node, input: evn_input, env: evn_env, depth: evn_depth, pos: evn_pos, left_res: evn_left_res})
            set evn_right_res to jq_eval.ev_node(evn_node.right, evn_input, evn_env, evn_depth + 1)
            set evn_frame to jq_eval.ev_pop()
            set evn_node to evn_frame.node
            set evn_input to evn_frame.input
            set evn_env to evn_frame.env
            set evn_depth to evn_frame.depth
            set evn_pos to evn_frame.pos
            set evn_left_res to evn_frame.left_res
            if evn_right_res.ok is no then
                give back evn_right_res
            end
            give back jq_eval.ev_ok(chain(evn_left_res.values, evn_right_res.values))
        end
        if evn_kind is "binary" then
            jq_eval.ev_push({node: evn_node, input: evn_input, env: evn_env, depth: evn_depth, pos: evn_pos})
            set evn_left_res to jq_eval.ev_node(evn_node.left, evn_input, evn_env, evn_depth + 1)
            set evn_frame to jq_eval.ev_pop()
            set evn_node to evn_frame.node
            set evn_input to evn_frame.input
            set evn_env to evn_frame.env
            set evn_depth to evn_frame.depth
            set evn_pos to evn_frame.pos
            if evn_left_res.ok is no then
                give back evn_left_res
            end
            if evn_node.op is "//" then
                set evn_alt to []
                for each evn_left_value in evn_left_res.values
                    if evn_left_value is not nothing and evn_left_value is not no then
                        set evn_alt to push(evn_alt, evn_left_value)
                    end
                end
                if length(evn_alt) > 0 then
                    give back jq_eval.ev_ok(evn_alt)
                end
                jq_eval.ev_push({node: evn_node, input: evn_input, env: evn_env, depth: evn_depth, pos: evn_pos, left_res: evn_left_res})
                set evn_right_res to jq_eval.ev_node(evn_node.right, evn_input, evn_env, evn_depth + 1)
                set evn_frame to jq_eval.ev_pop()
                set evn_node to evn_frame.node
                set evn_input to evn_frame.input
                set evn_env to evn_frame.env
                set evn_depth to evn_frame.depth
                set evn_pos to evn_frame.pos
                set evn_left_res to evn_frame.left_res
                give back evn_right_res
            end
            jq_eval.ev_push({node: evn_node, input: evn_input, env: evn_env, depth: evn_depth, pos: evn_pos, left_res: evn_left_res})
            set evn_right_res to jq_eval.ev_node(evn_node.right, evn_input, evn_env, evn_depth + 1)
            set evn_frame to jq_eval.ev_pop()
            set evn_node to evn_frame.node
            set evn_input to evn_frame.input
            set evn_env to evn_frame.env
            set evn_depth to evn_frame.depth
            set evn_pos to evn_frame.pos
            set evn_left_res to evn_frame.left_res
            if evn_right_res.ok is no then
                give back evn_right_res
            end
            if evn_node.op is "and" or evn_node.op is "or" then
                set evn_out to []
                for each evn_left_value in evn_left_res.values
                    for each evn_right_value in evn_right_res.values
                        if evn_node.op is "and" then
                            set evn_out to push(evn_out, jq_eval.ev_truthy(evn_left_value) and jq_eval.ev_truthy(evn_right_value))
                        else
                            set evn_out to push(evn_out, jq_eval.ev_truthy(evn_left_value) or jq_eval.ev_truthy(evn_right_value))
                        end
                    end
                end
                give back jq_eval.ev_ok(evn_out)
            end
            set evn_out to []
            for each evn_left_value in evn_left_res.values
                for each evn_right_value in evn_right_res.values
                    set evn_one to jq_eval.ev_binary(evn_node.op, evn_left_value, evn_right_value)
                    if evn_one.ok is no then
                        give back jq_eval.ev_err(evn_one.message, evn_pos)
                    end
                    set evn_out to push(evn_out, evn_one.value)
                end
            end
            give back jq_eval.ev_ok(evn_out)
        end
        if evn_kind is "unary" then
            jq_eval.ev_push({node: evn_node, input: evn_input, env: evn_env, depth: evn_depth, pos: evn_pos})
            set evn_inner_res to jq_eval.ev_node(evn_node.expr, evn_input, evn_env, evn_depth + 1)
            set evn_frame to jq_eval.ev_pop()
            set evn_node to evn_frame.node
            set evn_input to evn_frame.input
            set evn_env to evn_frame.env
            set evn_depth to evn_frame.depth
            set evn_pos to evn_frame.pos
            if evn_inner_res.ok is no then
                give back evn_inner_res
            end
            set evn_out to []
            for each evn_value in evn_inner_res.values
                if evn_node.op is "not" then
                    set evn_out to push(evn_out, not jq_eval.ev_truthy(evn_value))
                else
                    if not is_number(evn_value) then
                        give back jq_eval.ev_err("unary - needs a number", evn_pos)
                    end
                    set evn_neg to jq_eval.ev_safe_arith("neg", evn_value, 0)
                    if evn_neg.ok is no then
                        give back jq_eval.ev_err(evn_neg.message, evn_pos)
                    end
                    set evn_out to push(evn_out, evn_neg.value)
                end
            end
            give back jq_eval.ev_ok(evn_out)
        end
        if evn_kind is "as" then
            jq_eval.ev_push({node: evn_node, input: evn_input, env: evn_env, depth: evn_depth, pos: evn_pos})
            set evn_left_res to jq_eval.ev_node(evn_node.left, evn_input, evn_env, evn_depth + 1)
            set evn_frame to jq_eval.ev_pop()
            set evn_node to evn_frame.node
            set evn_input to evn_frame.input
            set evn_env to evn_frame.env
            set evn_depth to evn_frame.depth
            set evn_pos to evn_frame.pos
            if evn_left_res.ok is no then
                give back evn_left_res
            end
            set evn_out to []
            set evn_i to 0
            while evn_i < length(evn_left_res.values)
                set evn_env2 to jq_eval.ev_env_set(evn_env, evn_node.name, evn_left_res.values[evn_i])
                jq_eval.ev_push({node: evn_node, input: evn_input, env: evn_env, depth: evn_depth, pos: evn_pos, left_res: evn_left_res, out: evn_out, i: evn_i})
                set evn_body_res to jq_eval.ev_node(evn_node.body, evn_input, evn_env2, evn_depth + 1)
                set evn_frame to jq_eval.ev_pop()
                set evn_node to evn_frame.node
                set evn_input to evn_frame.input
                set evn_env to evn_frame.env
                set evn_depth to evn_frame.depth
                set evn_pos to evn_frame.pos
                set evn_left_res to evn_frame.left_res
                set evn_out to evn_frame.out
                set evn_i to evn_frame.i
                if evn_body_res.ok is no then
                    give back evn_body_res
                end
                set evn_out to chain(evn_out, evn_body_res.values)
                set evn_i to evn_i + 1
            end
            give back jq_eval.ev_ok(evn_out)
        end
        if evn_kind is "reduce" then
            jq_eval.ev_push({node: evn_node, input: evn_input, env: evn_env, depth: evn_depth, pos: evn_pos})
            set evn_iter_res to jq_eval.ev_node(evn_node.iterable, evn_input, evn_env, evn_depth + 1)
            set evn_frame to jq_eval.ev_pop()
            set evn_node to evn_frame.node
            set evn_input to evn_frame.input
            set evn_env to evn_frame.env
            set evn_depth to evn_frame.depth
            set evn_pos to evn_frame.pos
            if evn_iter_res.ok is no then
                give back evn_iter_res
            end
            jq_eval.ev_push({node: evn_node, input: evn_input, env: evn_env, depth: evn_depth, pos: evn_pos, iter_res: evn_iter_res})
            set evn_init_res to jq_eval.ev_node(evn_node.init, evn_input, evn_env, evn_depth + 1)
            set evn_frame to jq_eval.ev_pop()
            set evn_node to evn_frame.node
            set evn_input to evn_frame.input
            set evn_env to evn_frame.env
            set evn_depth to evn_frame.depth
            set evn_pos to evn_frame.pos
            set evn_iter_res to evn_frame.iter_res
            if evn_init_res.ok is no then
                give back evn_init_res
            end
            if length(evn_init_res.values) is 0 then
                give back jq_eval.ev_err("reduce initial value produced no values", evn_pos)
            end
            set evn_state to evn_init_res.values[0]
            set evn_i to 0
            while evn_i < length(evn_iter_res.values)
                set evn_env2 to jq_eval.ev_env_set(evn_env, evn_node.name, evn_iter_res.values[evn_i])
                jq_eval.ev_push({node: evn_node, input: evn_input, env: evn_env, depth: evn_depth, pos: evn_pos, iter_res: evn_iter_res, init_res: evn_init_res, state: evn_state, i: evn_i})
                set evn_update_res to jq_eval.ev_node(evn_node.update, evn_state, evn_env2, evn_depth + 1)
                set evn_frame to jq_eval.ev_pop()
                set evn_node to evn_frame.node
                set evn_input to evn_frame.input
                set evn_env to evn_frame.env
                set evn_depth to evn_frame.depth
                set evn_pos to evn_frame.pos
                set evn_iter_res to evn_frame.iter_res
                set evn_init_res to evn_frame.init_res
                set evn_state to evn_frame.state
                set evn_i to evn_frame.i
                if evn_update_res.ok is no then
                    give back evn_update_res
                end
                if length(evn_update_res.values) is 0 then
                    give back jq_eval.ev_err("reduce update produced no values", evn_pos)
                end
                set evn_state to evn_update_res.values[0]
                set evn_i to evn_i + 1
            end
            give back jq_eval.ev_ok([evn_state])
        end
        if evn_kind is "if" then
            jq_eval.ev_push({node: evn_node, input: evn_input, env: evn_env, depth: evn_depth, pos: evn_pos})
            set evn_cond_res to jq_eval.ev_node(evn_node.branches[0].cond, evn_input, evn_env, evn_depth + 1)
            set evn_frame to jq_eval.ev_pop()
            set evn_node to evn_frame.node
            set evn_input to evn_frame.input
            set evn_env to evn_frame.env
            set evn_depth to evn_frame.depth
            set evn_pos to evn_frame.pos
            if evn_cond_res.ok is no then
                give back evn_cond_res
            end
            set evn_taken to no
            set evn_cond_value to no
            if length(evn_cond_res.values) > 0 then
                set evn_cond_value to jq_eval.ev_truthy(evn_cond_res.values[0])
            end
            if evn_cond_value is yes then
                set evn_taken to yes
                jq_eval.ev_push({node: evn_node, input: evn_input, env: evn_env, depth: evn_depth, pos: evn_pos})
                set evn_branch_res to jq_eval.ev_node(evn_node.branches[0].body, evn_input, evn_env, evn_depth + 1)
                set evn_frame to jq_eval.ev_pop()
                set evn_node to evn_frame.node
                set evn_input to evn_frame.input
                set evn_env to evn_frame.env
                set evn_depth to evn_frame.depth
                set evn_pos to evn_frame.pos
                give back evn_branch_res
            end
            set evn_i to 1
            while evn_i < length(evn_node.branches)
                jq_eval.ev_push({node: evn_node, input: evn_input, env: evn_env, depth: evn_depth, pos: evn_pos, taken: evn_taken, i: evn_i})
                set evn_branch_cond to jq_eval.ev_node(evn_node.branches[evn_i].cond, evn_input, evn_env, evn_depth + 1)
                set evn_frame to jq_eval.ev_pop()
                set evn_node to evn_frame.node
                set evn_input to evn_frame.input
                set evn_env to evn_frame.env
                set evn_depth to evn_frame.depth
                set evn_pos to evn_frame.pos
                set evn_taken to evn_frame.taken
                set evn_i to evn_frame.i
                if evn_branch_cond.ok is no then
                    give back evn_branch_cond
                end
                set evn_cond_value to no
                if length(evn_branch_cond.values) > 0 then
                    set evn_cond_value to jq_eval.ev_truthy(evn_branch_cond.values[0])
                end
                if evn_cond_value is yes then
                    set evn_taken to yes
                    jq_eval.ev_push({node: evn_node, input: evn_input, env: evn_env, depth: evn_depth, pos: evn_pos})
                    set evn_branch_res to jq_eval.ev_node(evn_node.branches[evn_i].body, evn_input, evn_env, evn_depth + 1)
                    set evn_frame to jq_eval.ev_pop()
                    set evn_node to evn_frame.node
                    set evn_input to evn_frame.input
                    set evn_env to evn_frame.env
                    set evn_depth to evn_frame.depth
                    set evn_pos to evn_frame.pos
                    give back evn_branch_res
                end
                set evn_i to evn_i + 1
            end
            jq_eval.ev_push({node: evn_node, input: evn_input, env: evn_env, depth: evn_depth, pos: evn_pos})
            set evn_else_res to jq_eval.ev_node(evn_node.otherwise, evn_input, evn_env, evn_depth + 1)
            set evn_frame to jq_eval.ev_pop()
            give back evn_else_res
        end
        if evn_kind is "try" then
            jq_eval.ev_push({node: evn_node, input: evn_input, env: evn_env, depth: evn_depth, pos: evn_pos})
            set evn_body_res to jq_eval.ev_node(evn_node.body, evn_input, evn_env, evn_depth + 1)
            set evn_frame to jq_eval.ev_pop()
            set evn_node to evn_frame.node
            set evn_input to evn_frame.input
            set evn_env to evn_frame.env
            set evn_depth to evn_frame.depth
            set evn_pos to evn_frame.pos
            if evn_body_res.ok is yes then
                give back evn_body_res
            end
            if evn_node.handler is nothing then
                give back jq_eval.ev_ok([])
            end
            jq_eval.ev_push({node: evn_node, input: evn_input, env: evn_env, depth: evn_depth, pos: evn_pos})
            set evn_handler_res to jq_eval.ev_node(evn_node.handler, evn_body_res.message, evn_env, evn_depth + 1)
            set evn_frame to jq_eval.ev_pop()
            give back evn_handler_res
        end
        if evn_kind is "call" then
            set evn_name to evn_node.name
            set evn_args to evn_node.args
            if length(evn_args) is 0 then
                give back jq_eval.ev_builtin_noarg(evn_name, evn_input, evn_pos)
            end
            if evn_name is "map" then
                if not is_list(evn_input) then
                    give back jq_eval.ev_err("map needs an array", evn_pos)
                end
                set evn_out to []
                set evn_i to 0
                while evn_i < length(evn_input)
                    jq_eval.ev_push({node: evn_node, input: evn_input, env: evn_env, depth: evn_depth, pos: evn_pos, out: evn_out, i: evn_i})
                    set evn_item_res to jq_eval.ev_node(evn_args[0], evn_input[evn_i], evn_env, evn_depth + 1)
                    set evn_frame to jq_eval.ev_pop()
                    set evn_node to evn_frame.node
                    set evn_input to evn_frame.input
                    set evn_env to evn_frame.env
                    set evn_depth to evn_frame.depth
                    set evn_pos to evn_frame.pos
                    set evn_name to evn_node.name
                    set evn_args to evn_node.args
                    set evn_out to evn_frame.out
                    set evn_i to evn_frame.i
                    if evn_item_res.ok is no then
                        give back evn_item_res
                    end
                    set evn_out to chain(evn_out, evn_item_res.values)
                    set evn_i to evn_i + 1
                end
                give back jq_eval.ev_ok([evn_out])
            end
            if evn_name is "map_values" then
                if is_list(evn_input) then
                    set evn_out to []
                    set evn_i to 0
                    while evn_i < length(evn_input)
                        jq_eval.ev_push({node: evn_node, input: evn_input, env: evn_env, depth: evn_depth, pos: evn_pos, out: evn_out, i: evn_i})
                        set evn_item_res to jq_eval.ev_node(evn_args[0], evn_input[evn_i], evn_env, evn_depth + 1)
                        set evn_frame to jq_eval.ev_pop()
                        set evn_node to evn_frame.node
                        set evn_input to evn_frame.input
                        set evn_env to evn_frame.env
                        set evn_depth to evn_frame.depth
                        set evn_pos to evn_frame.pos
                        set evn_name to evn_node.name
                        set evn_args to evn_node.args
                        set evn_out to evn_frame.out
                        set evn_i to evn_frame.i
                        if evn_item_res.ok is no then
                            give back evn_item_res
                        end
                        if length(evn_item_res.values) > 0 then
                            set evn_out to push(evn_out, evn_item_res.values[0])
                        end
                        set evn_i to evn_i + 1
                    end
                    give back jq_eval.ev_ok([evn_out])
                end
                if is_record(evn_input) then
                    set evn_out to {}
                    for each evn_key in keys(evn_input)
                        jq_eval.ev_push({node: evn_node, input: evn_input, env: evn_env, depth: evn_depth, pos: evn_pos, out: evn_out, key: evn_key})
                        set evn_item_res to jq_eval.ev_node(evn_args[0], collections.field(evn_input, evn_key), evn_env, evn_depth + 1)
                        set evn_frame to jq_eval.ev_pop()
                        set evn_node to evn_frame.node
                        set evn_input to evn_frame.input
                        set evn_env to evn_frame.env
                        set evn_depth to evn_frame.depth
                        set evn_pos to evn_frame.pos
                        set evn_name to evn_node.name
                        set evn_args to evn_node.args
                        set evn_out to evn_frame.out
                        set evn_key to evn_frame.key
                        if evn_item_res.ok is no then
                            give back evn_item_res
                        end
                        if length(evn_item_res.values) > 0 then
                            set evn_out to jq_eval.ev_obj_set(evn_out, evn_key, evn_item_res.values[0])
                        end
                    end
                    give back jq_eval.ev_ok([evn_out])
                end
                give back jq_eval.ev_err("map_values needs an array or object", evn_pos)
            end
            if evn_name is "select" then
                jq_eval.ev_push({node: evn_node, input: evn_input, env: evn_env, depth: evn_depth, pos: evn_pos})
                set evn_cond_res to jq_eval.ev_node(evn_args[0], evn_input, evn_env, evn_depth + 1)
                set evn_frame to jq_eval.ev_pop()
                set evn_node to evn_frame.node
                set evn_input to evn_frame.input
                set evn_env to evn_frame.env
                set evn_depth to evn_frame.depth
                set evn_pos to evn_frame.pos
                set evn_name to evn_node.name
                set evn_args to evn_node.args
                if evn_cond_res.ok is no then
                    give back evn_cond_res
                end
                for each evn_cond_value in evn_cond_res.values
                    if jq_eval.ev_truthy(evn_cond_value) then
                        give back jq_eval.ev_ok([evn_input])
                    end
                end
                give back jq_eval.ev_ok([])
            end
            if evn_name is "range" then
                set evn_numbers to []
                set evn_i to 0
                while evn_i < length(evn_args)
                    jq_eval.ev_push({node: evn_node, input: evn_input, env: evn_env, depth: evn_depth, pos: evn_pos, numbers: evn_numbers, i: evn_i})
                    set evn_arg_res to jq_eval.ev_node(evn_args[evn_i], evn_input, evn_env, evn_depth + 1)
                    set evn_frame to jq_eval.ev_pop()
                    set evn_node to evn_frame.node
                    set evn_input to evn_frame.input
                    set evn_env to evn_frame.env
                    set evn_depth to evn_frame.depth
                    set evn_pos to evn_frame.pos
                    set evn_name to evn_node.name
                    set evn_args to evn_node.args
                    set evn_numbers to evn_frame.numbers
                    set evn_i to evn_frame.i
                    if evn_arg_res.ok is no then
                        give back evn_arg_res
                    end
                    if length(evn_arg_res.values) is 0 then
                        give back jq_eval.ev_err("range arguments produced no values", evn_pos)
                    end
                    set evn_numbers to push(evn_numbers, evn_arg_res.values[0])
                    set evn_i to evn_i + 1
                end
                set evn_from to 0
                set evn_to to 0
                set evn_step to 1
                if length(evn_numbers) is 1 then
                    set evn_to to evn_numbers[0]
                else if length(evn_numbers) is 2 then
                    set evn_from to evn_numbers[0]
                    set evn_to to evn_numbers[1]
                else if length(evn_numbers) >= 3 then
                    set evn_from to evn_numbers[0]
                    set evn_to to evn_numbers[1]
                    set evn_step to evn_numbers[2]
                end
                if not is_number(evn_from) or not is_number(evn_to) or not is_number(evn_step) then
                    give back jq_eval.ev_err("range needs numeric arguments", evn_pos)
                end
                if evn_step is 0 then
                    give back jq_eval.ev_err("range step cannot be zero", evn_pos)
                end
                set evn_out to []
                set evn_value to evn_from
                set evn_guard to 0
                while (evn_step > 0 and evn_value < evn_to) or (evn_step < 0 and evn_value > evn_to)
                    set evn_guard to evn_guard + 1
                    if evn_guard > EV_MAX_STEPS then
                        give back jq_eval.ev_err("range exceeded the maximum output count", evn_pos)
                    end
                    set evn_out to push(evn_out, evn_value)
                    set evn_next_value to jq_eval.ev_safe_arith("+", evn_value, evn_step)
                    if evn_next_value.ok is no then
                        give back jq_eval.ev_err("range value is out of range", evn_pos)
                    end
                    set evn_value to evn_next_value.value
                end
                give back jq_eval.ev_ok(evn_out)
            end
            if evn_name is "sort_by" then
                if not is_list(evn_input) then
                    give back jq_eval.ev_err("sort_by needs an array", evn_pos)
                end
                if length(evn_input) > EV_MAX_SORT_ITEMS then
                    give back jq_eval.ev_err("sort_by input is too large", evn_pos)
                end
                set evn_pairs to []
                set evn_i to 0
                while evn_i < length(evn_input)
                    jq_eval.ev_push({node: evn_node, input: evn_input, env: evn_env, depth: evn_depth, pos: evn_pos, pairs: evn_pairs, i: evn_i})
                    set evn_key_res to jq_eval.ev_node(evn_args[0], evn_input[evn_i], evn_env, evn_depth + 1)
                    set evn_frame to jq_eval.ev_pop()
                    set evn_node to evn_frame.node
                    set evn_input to evn_frame.input
                    set evn_env to evn_frame.env
                    set evn_depth to evn_frame.depth
                    set evn_pos to evn_frame.pos
                    set evn_name to evn_node.name
                    set evn_args to evn_node.args
                    set evn_pairs to evn_frame.pairs
                    set evn_i to evn_frame.i
                    if evn_key_res.ok is no then
                        give back evn_key_res
                    end
                    set evn_key_value to nothing
                    if length(evn_key_res.values) > 0 then
                        set evn_key_value to evn_key_res.values[0]
                    end
                    set evn_pairs to push(evn_pairs, {key: evn_key_value, value: evn_input[evn_i]})
                    set evn_i to evn_i + 1
                end
                set evn_pairs to jq_eval.ev_sort_pairs(evn_pairs)
                set evn_out to []
                for each evn_pair in evn_pairs
                    set evn_out to push(evn_out, evn_pair.value)
                end
                give back jq_eval.ev_ok([evn_out])
            end
            if evn_name is "unique_by" then
                if not is_list(evn_input) then
                    give back jq_eval.ev_err("unique_by needs an array", evn_pos)
                end
                if length(evn_input) > EV_MAX_SORT_ITEMS then
                    give back jq_eval.ev_err("unique_by input is too large", evn_pos)
                end
                set evn_pairs to []
                set evn_i to 0
                while evn_i < length(evn_input)
                    jq_eval.ev_push({node: evn_node, input: evn_input, env: evn_env, depth: evn_depth, pos: evn_pos, pairs: evn_pairs, i: evn_i})
                    set evn_key_res to jq_eval.ev_node(evn_args[0], evn_input[evn_i], evn_env, evn_depth + 1)
                    set evn_frame to jq_eval.ev_pop()
                    set evn_node to evn_frame.node
                    set evn_input to evn_frame.input
                    set evn_env to evn_frame.env
                    set evn_depth to evn_frame.depth
                    set evn_pos to evn_frame.pos
                    set evn_name to evn_node.name
                    set evn_args to evn_node.args
                    set evn_pairs to evn_frame.pairs
                    set evn_i to evn_frame.i
                    if evn_key_res.ok is no then
                        give back evn_key_res
                    end
                    set evn_key_value to nothing
                    if length(evn_key_res.values) > 0 then
                        set evn_key_value to evn_key_res.values[0]
                    end
                    set evn_pairs to push(evn_pairs, {key: evn_key_value, value: evn_input[evn_i]})
                    set evn_i to evn_i + 1
                end
                set evn_pairs to jq_eval.ev_sort_pairs(evn_pairs)
                set evn_out to []
                set evn_last to nothing
                set evn_have_last to no
                for each evn_pair in evn_pairs
                    if evn_have_last is no or jq_eval.ev_equal(evn_pair.key, evn_last) is no then
                        set evn_out to push(evn_out, evn_pair.value)
                        set evn_last to evn_pair.key
                        set evn_have_last to yes
                    end
                end
                give back jq_eval.ev_ok([evn_out])
            end
            if evn_name is "group_by" then
                if not is_list(evn_input) then
                    give back jq_eval.ev_err("group_by needs an array", evn_pos)
                end
                if length(evn_input) > EV_MAX_SORT_ITEMS then
                    give back jq_eval.ev_err("group_by input is too large", evn_pos)
                end
                set evn_group_pairs to []
                set evn_i to 0
                while evn_i < length(evn_input)
                    jq_eval.ev_push({node: evn_node, input: evn_input, env: evn_env, depth: evn_depth, pos: evn_pos, group_pairs: evn_group_pairs, i: evn_i})
                    set evn_group_key_res to jq_eval.ev_node(evn_args[0], evn_input[evn_i], evn_env, evn_depth + 1)
                    set evn_frame to jq_eval.ev_pop()
                    set evn_node to evn_frame.node
                    set evn_input to evn_frame.input
                    set evn_env to evn_frame.env
                    set evn_depth to evn_frame.depth
                    set evn_pos to evn_frame.pos
                    set evn_name to evn_node.name
                    set evn_args to evn_node.args
                    set evn_group_pairs to evn_frame.group_pairs
                    set evn_i to evn_frame.i
                    if evn_group_key_res.ok is no then
                        give back evn_group_key_res
                    end
                    set evn_group_key to nothing
                    if length(evn_group_key_res.values) > 0 then
                        set evn_group_key to evn_group_key_res.values[0]
                    end
                    set evn_group_pairs to push(evn_group_pairs, {key: evn_group_key, value: evn_input[evn_i]})
                    set evn_i to evn_i + 1
                end
                set evn_group_pairs to jq_eval.ev_sort_pairs(evn_group_pairs)
                set evn_groups to []
                set evn_group_current to []
                set evn_group_last to nothing
                set evn_group_have to no
                for each evn_group_pair in evn_group_pairs
                    if evn_group_have is no or jq_eval.ev_equal(evn_group_pair.key, evn_group_last) is no then
                        if evn_group_have is yes then
                            set evn_groups to push(evn_groups, evn_group_current)
                        end
                        set evn_group_current to [evn_group_pair.value]
                        set evn_group_last to evn_group_pair.key
                        set evn_group_have to yes
                    else
                        set evn_group_current to push(evn_group_current, evn_group_pair.value)
                    end
                end
                if evn_group_have is yes then
                    set evn_groups to push(evn_groups, evn_group_current)
                end
                give back jq_eval.ev_ok([evn_groups])
            end
            if evn_name is "with_entries" then
                if not is_record(evn_input) then
                    give back jq_eval.ev_err("with_entries needs an object", evn_pos)
                end
                set evn_entries to jq_eval.ev_entries(evn_input)
                set evn_out_entries to []
                set evn_i to 0
                while evn_i < length(evn_entries)
                    jq_eval.ev_push({node: evn_node, input: evn_input, env: evn_env, depth: evn_depth, pos: evn_pos, entries: evn_entries, out_entries: evn_out_entries, i: evn_i})
                    set evn_entry_res to jq_eval.ev_node(evn_args[0], evn_entries[evn_i], evn_env, evn_depth + 1)
                    set evn_frame to jq_eval.ev_pop()
                    set evn_node to evn_frame.node
                    set evn_input to evn_frame.input
                    set evn_env to evn_frame.env
                    set evn_depth to evn_frame.depth
                    set evn_pos to evn_frame.pos
                    set evn_name to evn_node.name
                    set evn_args to evn_node.args
                    set evn_entries to evn_frame.entries
                    set evn_out_entries to evn_frame.out_entries
                    set evn_i to evn_frame.i
                    if evn_entry_res.ok is no then
                        give back evn_entry_res
                    end
                    set evn_out_entries to chain(evn_out_entries, evn_entry_res.values)
                    set evn_i to evn_i + 1
                end
                set evn_entries_result to jq_eval.ev_from_entries(evn_out_entries)
                if evn_entries_result.ok is no then
                    give back jq_eval.ev_err(evn_entries_result.message, evn_pos)
                end
                give back jq_eval.ev_ok([evn_entries_result.value])
            end
            if evn_name is "any" or evn_name is "all" then
                set evn_values to []
                if is_list(evn_input) then
                    set evn_values to evn_input
                else
                    set evn_values to [evn_input]
                end
                set evn_out_values to []
                set evn_i to 0
                while evn_i < length(evn_values)
                    jq_eval.ev_push({node: evn_node, input: evn_input, env: evn_env, depth: evn_depth, pos: evn_pos, values: evn_values, out_values: evn_out_values, i: evn_i})
                    set evn_item_res to jq_eval.ev_node(evn_args[0], evn_values[evn_i], evn_env, evn_depth + 1)
                    set evn_frame to jq_eval.ev_pop()
                    set evn_node to evn_frame.node
                    set evn_input to evn_frame.input
                    set evn_env to evn_frame.env
                    set evn_depth to evn_frame.depth
                    set evn_pos to evn_frame.pos
                    set evn_name to evn_node.name
                    set evn_args to evn_node.args
                    set evn_values to evn_frame.values
                    set evn_out_values to evn_frame.out_values
                    set evn_i to evn_frame.i
                    if evn_item_res.ok is no then
                        give back evn_item_res
                    end
                    set evn_bit to no
                    for each evn_item_value in evn_item_res.values
                        if jq_eval.ev_truthy(evn_item_value) then
                            set evn_bit to yes
                        end
                    end
                    set evn_out_values to push(evn_out_values, evn_bit)
                    set evn_i to evn_i + 1
                end
                if evn_name is "any" then
                    give back jq_eval.ev_ok([contains(evn_out_values, yes)])
                end
                give back jq_eval.ev_ok([contains(evn_out_values, no) is no])
            end
            if evn_name is "limit" or evn_name is "skip" then
                if length(evn_args) < 2 then
                    give back jq_eval.ev_err(evn_name + " needs two arguments", evn_pos)
                end
                jq_eval.ev_push({node: evn_node, input: evn_input, env: evn_env, depth: evn_depth, pos: evn_pos})
                set evn_n_res to jq_eval.ev_node(evn_args[0], evn_input, evn_env, evn_depth + 1)
                set evn_frame to jq_eval.ev_pop()
                set evn_node to evn_frame.node
                set evn_input to evn_frame.input
                set evn_env to evn_frame.env
                set evn_depth to evn_frame.depth
                set evn_pos to evn_frame.pos
                set evn_name to evn_node.name
                set evn_args to evn_node.args
                if evn_n_res.ok is no then
                    give back evn_n_res
                end
                set evn_n to 0
                if length(evn_n_res.values) > 0 and is_number(evn_n_res.values[0]) then
                    set evn_n to evn_n_res.values[0]
                end
                jq_eval.ev_push({node: evn_node, input: evn_input, env: evn_env, depth: evn_depth, pos: evn_pos, n: evn_n})
                set evn_filter_res to jq_eval.ev_node(evn_args[1], evn_input, evn_env, evn_depth + 1)
                set evn_frame to jq_eval.ev_pop()
                set evn_node to evn_frame.node
                set evn_input to evn_frame.input
                set evn_env to evn_frame.env
                set evn_depth to evn_frame.depth
                set evn_pos to evn_frame.pos
                set evn_name to evn_node.name
                set evn_args to evn_node.args
                set evn_n to evn_frame.n
                if evn_filter_res.ok is no then
                    give back evn_filter_res
                end
                set evn_out to []
                set evn_i to 0
                while evn_i < length(evn_filter_res.values)
                    if evn_name is "limit" and evn_i < evn_n then
                        set evn_out to push(evn_out, evn_filter_res.values[evn_i])
                    end
                    if evn_name is "skip" and evn_i >= evn_n then
                        set evn_out to push(evn_out, evn_filter_res.values[evn_i])
                    end
                    set evn_i to evn_i + 1
                end
                give back jq_eval.ev_ok(evn_out)
            end
            jq_eval.ev_push({node: evn_node, input: evn_input, env: evn_env, depth: evn_depth, pos: evn_pos})
            set evn_arg_res to jq_eval.ev_node(evn_args[0], evn_input, evn_env, evn_depth + 1)
            set evn_frame to jq_eval.ev_pop()
            set evn_node to evn_frame.node
            set evn_input to evn_frame.input
            set evn_env to evn_frame.env
            set evn_depth to evn_frame.depth
            set evn_pos to evn_frame.pos
            set evn_name to evn_node.name
            set evn_args to evn_node.args
            if evn_arg_res.ok is no then
                give back evn_arg_res
            end
            if length(evn_arg_res.values) is 0 then
                give back jq_eval.ev_err("function argument produced no values", evn_pos)
            end
            give back jq_eval.ev_builtin_arg(evn_name, evn_arg_res.values[0], evn_input, evn_pos)
        end
        give back jq_eval.ev_err("unknown AST node '" + evn_kind + "'", evn_pos)
    end
    to evaluate(evl_ast, evl_input)
        import jq_eval
        import jq_core
        jq_eval.ev_reset()
        set evl_result to nothing
        try
            set evl_result to jq_eval.ev_node(evl_ast, evl_input, [], 0)
        catch error of Error evl_problem
            set ev_frames to []
            give back {ok: no, values: [], message: jq_core.jq_clean_problem(evl_problem.message), offset: 0}
        end
        give back evl_result
    end
    export all
end
