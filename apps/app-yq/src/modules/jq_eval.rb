import jq_core

module JqEval
    to ev_pool_init()
        set pinit_pool to new channel(24)
        set pinit_i to 0
        while pinit_i < 24
            set pinit_ctx to new channel(1)
            channel.send(pinit_ctx, {frames: [], steps: 0})
            channel.send(pinit_pool, pinit_ctx)
            set pinit_i to pinit_i + 1
        end
        give back pinit_pool
    end
    to ev_pool_acquire()
        give back channel.receive(EV_CTX_POOL)
    end
    to ev_pool_release(prel_ctx)
        channel.send(EV_CTX_POOL, prel_ctx)
        give back nothing
    end
    constant EV_CTX_POOL to ev_pool_init()
    constant EV_MAX_STEPS to 250000
    constant EV_MAX_DEPTH to 512
    constant EV_MAX_SORT_ITEMS to 200000
    constant EV_MAX_OBJECT_VARIANTS to 1024
    constant EV_MAX_OBJECT_KEYS to 1024
    constant EV_MAX_FLATTEN_ITEMS to 200000
    constant EV_MAX_STRING_CHARS to 1000000
    constant EV_MAX_LIST_ITEMS to 100000
    constant EV_MAX_SPLIT_PARTS to 100000
    constant EV_MAX_JOIN_CHARS to 1000000
    constant EV_MAX_NUMBER_TEXT to 512

    to ev_new_ctx()
        set evnc_ctx to new channel(1)
        channel.send(evnc_ctx, {frames: [], steps: 0})
        give back evnc_ctx
    end
    to ev_ctx_reset(evrc_ctx)
        set evrc_state to channel.receive(evrc_ctx)
        try
            set evrc_state.frames to []
            set evrc_state.steps to 0
        finally
            channel.send(evrc_ctx, evrc_state)
        end
        give back evrc_ctx
    end
    to ev_ctx_load(evcl_ctx)
        give back channel.receive(evcl_ctx)
    end
    to ev_ctx_store(evcs_ctx, evcs_state)
        channel.send(evcs_ctx, evcs_state)
        give back evcs_state
    end
    to ev_charge(evch_ctx, evch_amount)
        import jq_eval
        set evch_state to channel.receive(evch_ctx)
        set evch_next to 0
        try
            set evch_next to evch_state.steps + evch_amount
            set evch_state.steps to evch_next
        finally
            channel.send(evch_ctx, evch_state)
        end
        if evch_next > EV_MAX_STEPS then
            give back no
        end
        give back yes
    end
    to ev_builtin_charge(evbc_ctx, evbc_count)
        import jq_eval
        if jq_eval.ev_charge(evbc_ctx, evbc_count) is no then
            give back "filter exceeded the maximum step count"
        end
        give back ""
    end
    to ev_item_charge(evic_ctx, evic_count)
        import jq_eval
        if evic_count > EV_MAX_LIST_ITEMS then
            give back "input exceeds " + to_text(EV_MAX_LIST_ITEMS) + " items"
        end
        give back jq_eval.ev_builtin_charge(evic_ctx, evic_count)
    end
    to ev_text_charge(evtc_ctx, evtc_count)
        import jq_eval
        if evtc_count > EV_MAX_STRING_CHARS then
            give back "input exceeds " + to_text(EV_MAX_STRING_CHARS) + " characters"
        end
        give back jq_eval.ev_builtin_charge(evtc_ctx, evtc_count)
    end
    to ev_key_scan_charge(evks_ctx, evks_count)
        import jq_eval
        set evks_n to evks_count
        if evks_n < 1 then
            set evks_n to 1
        end
        give back jq_eval.ev_builtin_charge(evks_ctx, evks_n)
    end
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
    to ev_push(evc_ctx, evp_frame)
        import jq_eval
        set evp_state to channel.receive(evc_ctx)
        set evp_ok to no
        try
            if length(evp_state.frames) < EV_MAX_DEPTH * 4 then
                set evp_state.frames to push(evp_state.frames, evp_frame)
                set evp_ok to yes
            end
        finally
            channel.send(evc_ctx, evp_state)
        end
        give back evp_ok
    end
    to ev_pop(evc_ctx)
        import jq_eval
        set evp_state to channel.receive(evc_ctx)
        set evp_frame to {}
        try
            set evp_n to length(evp_state.frames)
            if evp_n > 0 then
                set evp_frame to evp_state.frames[evp_n - 1]
                set evp_state.frames to jq_eval.ev_drop_last(evp_state.frames)
            end
        finally
            channel.send(evc_ctx, evp_state)
        end
        give back evp_frame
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
    to ev_has_ctx(evhc_record, evhc_key, evhc_ctx)
        import jq_eval
        if not is_record(evhc_record) then
            give back {ok: yes, found: no, message: ""}
        end
        set evhc_names to keys(evhc_record)
        set evhc_charge to jq_eval.ev_key_scan_charge(evhc_ctx, length(evhc_names))
        if evhc_charge is not "" then
            give back {ok: no, found: no, message: evhc_charge}
        end
        for each evhc_name in evhc_names
            if evhc_name is evhc_key then
                give back {ok: yes, found: yes, message: ""}
            end
        end
        give back {ok: yes, found: no, message: ""}
    end
    to ev_obj_get_ctx(evogc_record, evogc_key, evogc_ctx)
        import jq_eval
        if not is_record(evogc_record) then
            give back {ok: yes, found: no, value: nothing, message: ""}
        end
        set evogc_names to keys(evogc_record)
        set evogc_charge to jq_eval.ev_key_scan_charge(evogc_ctx, length(evogc_names))
        if evogc_charge is not "" then
            give back {ok: no, found: no, value: nothing, message: evogc_charge}
        end
        for each evogc_name in evogc_names
            if evogc_name is evogc_key then
                give back {ok: yes, found: yes, value: collections.field(evogc_record, evogc_name), message: ""}
            end
        end
        give back {ok: yes, found: no, value: nothing, message: ""}
    end
    to ev_obj_values_ctx(evovc_record, evovc_ctx)
        import jq_eval
        if not is_record(evovc_record) then
            give back {ok: no, values: [], message: "object iteration needs an object"}
        end
        set evovc_names to keys(evovc_record)
        set evovc_charge to jq_eval.ev_key_scan_charge(evovc_ctx, length(evovc_names))
        if evovc_charge is not "" then
            give back {ok: no, values: [], message: evovc_charge}
        end
        set evovc_out to []
        for each evovc_name in evovc_names
            set evovc_out to push(evovc_out, collections.field(evovc_record, evovc_name))
        end
        give back {ok: yes, values: evovc_out, message: ""}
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
    to ev_obj_set_checked(evosc_record, evosc_key, evosc_value)
        import jq_eval
        if is_record(evosc_record) and jq_eval.ev_has(evosc_record, evosc_key) is no and length(keys(evosc_record)) >= EV_MAX_OBJECT_KEYS then
            give back {ok: no, value: evosc_record, message: "object exceeds " + to_text(EV_MAX_OBJECT_KEYS) + " keys"}
        end
        give back {ok: yes, value: jq_eval.ev_obj_set(evosc_record, evosc_key, evosc_value), message: ""}
    end
    to ev_obj_set_ctx(evoc_record, evoc_key, evoc_value, evoc_ctx)
        import jq_eval
        if not is_record(evoc_record) then
            give back {ok: no, value: evoc_record, message: "object update needs an object"}
        end
        set evoc_names_in to keys(evoc_record)
        set evoc_charge to jq_eval.ev_key_scan_charge(evoc_ctx, length(evoc_names_in))
        if evoc_charge is not "" then
            give back {ok: no, value: evoc_record, message: evoc_charge}
        end
        set evoc_names to []
        set evoc_values to []
        set evoc_found to no
        for each evoc_name in evoc_names_in
            set evoc_names to push(evoc_names, evoc_name)
            if evoc_name is evoc_key then
                set evoc_values to push(evoc_values, evoc_value)
                set evoc_found to yes
            else
                set evoc_values to push(evoc_values, collections.field(evoc_record, evoc_name))
            end
        end
        if evoc_found is no then
            if length(evoc_names) >= EV_MAX_OBJECT_KEYS then
                give back {ok: no, value: evoc_record, message: "object exceeds " + to_text(EV_MAX_OBJECT_KEYS) + " keys"}
            end
            set evoc_names to push(evoc_names, evoc_key)
            set evoc_values to push(evoc_values, evoc_value)
        end
        give back {ok: yes, value: collections.namedtuple(evoc_names, evoc_values), message: ""}
    end
    to ev_obj_set_checked_ctx(evosc_record, evosc_key, evosc_value, evosc_ctx)
        import jq_eval
        give back jq_eval.ev_obj_set_ctx(evosc_record, evosc_key, evosc_value, evosc_ctx)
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
        import jq_core
        if jq_core.jq_finite_error(eveq_a) is not "" or jq_core.jq_finite_error(eveq_b) is not "" then
            give back no
        end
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
        set evlt_res to jq_eval.ev_less_checked(evlt_a, evlt_b, jq_eval.ev_new_ctx(), 0)
        if evlt_res.ok is no then
            give back no
        end
        give back evlt_res.value
    end
    to ev_less_checked(evlc_a, evlc_b, evlc_ctx, evlc_depth)
        import jq_eval
        import jq_core
        if evlc_depth > EV_MAX_DEPTH then
            give back {ok: no, value: no, message: "comparison exceeded the maximum depth"}
        end
        if jq_eval.ev_charge(evlc_ctx, 1) is no then
            give back {ok: no, value: no, message: "filter exceeded the maximum step count"}
        end
        if evlc_depth is 0 then
            if jq_core.jq_finite_error(evlc_a) is not "" or jq_core.jq_finite_error(evlc_b) is not "" then
                give back {ok: no, value: no, message: "number is not finite"}
            end
        end
        set evlc_ra to jq_eval.ev_type_rank(evlc_a)
        set evlc_rb to jq_eval.ev_type_rank(evlc_b)
        if evlc_ra < evlc_rb then
            give back {ok: yes, value: yes, message: ""}
        end
        if evlc_ra > evlc_rb then
            give back {ok: yes, value: no, message: ""}
        end
        if evlc_ra is 3 then
            if jq_core.jq_number_is_finite(evlc_a) is no or jq_core.jq_number_is_finite(evlc_b) is no then
                give back {ok: no, value: no, message: "number is not finite"}
            end
            give back {ok: yes, value: evlc_a < evlc_b, message: ""}
        end
        if evlc_ra is 4 then
            set evlc_tcost to length(evlc_a) + length(evlc_b)
            if evlc_tcost > 0 then
                set evlc_tcharge to jq_eval.ev_text_charge(evlc_ctx, evlc_tcost)
                if evlc_tcharge is not "" then
                    give back {ok: no, value: no, message: evlc_tcharge}
                end
            end
            give back {ok: yes, value: jq_core.jq_text_compare(evlc_a, evlc_b) < 0, message: ""}
        end
        if evlc_ra is 5 then
            set evlc_i to 0
            while evlc_i < length(evlc_a) and evlc_i < length(evlc_b)
                if jq_eval.ev_charge(evlc_ctx, 1) is no then
                    give back {ok: no, value: no, message: "filter exceeded the maximum step count"}
                end
                set evlc_ab to jq_eval.ev_less_checked(evlc_a[evlc_i], evlc_b[evlc_i], evlc_ctx, evlc_depth + 1)
                if evlc_ab.ok is no then
                    give back evlc_ab
                end
                if evlc_ab.value is yes then
                    give back {ok: yes, value: yes, message: ""}
                end
                set evlc_ba to jq_eval.ev_less_checked(evlc_b[evlc_i], evlc_a[evlc_i], evlc_ctx, evlc_depth + 1)
                if evlc_ba.ok is no then
                    give back evlc_ba
                end
                if evlc_ba.value is yes then
                    give back {ok: yes, value: no, message: ""}
                end
                set evlc_i to evlc_i + 1
            end
            give back {ok: yes, value: length(evlc_a) < length(evlc_b), message: ""}
        end
        if evlc_ra is 6 then
            set evlc_ka to keys(evlc_a)
            set evlc_kb to keys(evlc_b)
            set evlc_kcost to (length(evlc_ka) + length(evlc_kb)) * 16
            if evlc_kcost > 0 then
                if jq_eval.ev_charge(evlc_ctx, evlc_kcost) is no then
                    give back {ok: no, value: no, message: "filter exceeded the maximum step count"}
                end
            end
            set evlc_ka_sorted to jq_eval.ev_sort_values_budget(evlc_ka, EV_MAX_SORT_ITEMS, evlc_ctx)
            if evlc_ka_sorted.ok is no then
                give back {ok: no, value: no, message: evlc_ka_sorted.message}
            end
            set evlc_kb_sorted to jq_eval.ev_sort_values_budget(evlc_kb, EV_MAX_SORT_ITEMS, evlc_ctx)
            if evlc_kb_sorted.ok is no then
                give back {ok: no, value: no, message: evlc_kb_sorted.message}
            end
            set evlc_ka to evlc_ka_sorted.values
            set evlc_kb to evlc_kb_sorted.values
            set evlc_i to 0
            while evlc_i < length(evlc_ka) and evlc_i < length(evlc_kb)
                if jq_eval.ev_charge(evlc_ctx, 1) is no then
                    give back {ok: no, value: no, message: "filter exceeded the maximum step count"}
                end
                set evlc_klt to jq_eval.ev_less_checked(evlc_ka[evlc_i], evlc_kb[evlc_i], evlc_ctx, evlc_depth + 1)
                if evlc_klt.ok is no then
                    give back evlc_klt
                end
                if evlc_klt.value is yes then
                    give back {ok: yes, value: yes, message: ""}
                end
                set evlc_kgt to jq_eval.ev_less_checked(evlc_kb[evlc_i], evlc_ka[evlc_i], evlc_ctx, evlc_depth + 1)
                if evlc_kgt.ok is no then
                    give back evlc_kgt
                end
                if evlc_kgt.value is yes then
                    give back {ok: yes, value: no, message: ""}
                end
                set evlc_i to evlc_i + 1
            end
            if length(evlc_ka) is not length(evlc_kb) then
                give back {ok: yes, value: length(evlc_ka) < length(evlc_kb), message: ""}
            end
            set evlc_i to 0
            while evlc_i < length(evlc_ka)
                if jq_eval.ev_charge(evlc_ctx, 1) is no then
                    give back {ok: no, value: no, message: "filter exceeded the maximum step count"}
                end
                set evlc_va to collections.field(evlc_a, evlc_ka[evlc_i])
                set evlc_vb to collections.field(evlc_b, evlc_ka[evlc_i])
                set evlc_vlt to jq_eval.ev_less_checked(evlc_va, evlc_vb, evlc_ctx, evlc_depth + 1)
                if evlc_vlt.ok is no then
                    give back evlc_vlt
                end
                if evlc_vlt.value is yes then
                    give back {ok: yes, value: yes, message: ""}
                end
                set evlc_vgt to jq_eval.ev_less_checked(evlc_vb, evlc_va, evlc_ctx, evlc_depth + 1)
                if evlc_vgt.ok is no then
                    give back evlc_vgt
                end
                if evlc_vgt.value is yes then
                    give back {ok: yes, value: no, message: ""}
                end
                set evlc_i to evlc_i + 1
            end
            give back {ok: yes, value: no, message: ""}
        end
        give back {ok: yes, value: no, message: ""}
    end
    to ev_safe_arith(evsa_op, evsa_a, evsa_b)
        import jq_eval
        import jq_core
        if evsa_op is not "neg" and (not is_number(evsa_a) or not is_number(evsa_b)) then
            give back {ok: no, value: nothing, message: "number is out of range"}
        end
        if evsa_op is "neg" and not is_number(evsa_a) then
            give back {ok: no, value: nothing, message: "number is out of range"}
        end
        if jq_core.jq_number_is_finite(evsa_a) is no then
            give back {ok: no, value: nothing, message: "number is not finite"}
        end
        if evsa_op is not "neg" and jq_core.jq_number_is_finite(evsa_b) is no then
            give back {ok: no, value: nothing, message: "number is not finite"}
        end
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
        if jq_core.jq_number_is_finite(evsa_value) is no then
            give back {ok: no, value: nothing, message: "number is not finite"}
        end
        try
            set evsa_text to to_text(evsa_value)
        catch error of Error evsa_finite_problem
            give back {ok: no, value: nothing, message: "number is not finite"}
        end
        if length(evsa_text) > EV_MAX_NUMBER_TEXT then
            give back {ok: no, value: nothing, message: "number is out of range"}
        end
        import jq_core
        set evsa_token_error to jq_core.jq_number_token_error(evsa_text, EV_MAX_NUMBER_TEXT)
        if evsa_token_error is not "" then
            if text.contains(evsa_token_error, "precision") then
                give back {ok: no, value: nothing, message: "number loses precision"}
            end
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
            if length(evpl_a) + length(evpl_b) > EV_MAX_STRING_CHARS then
                give back {ok: no, value: nothing, message: "string result exceeds " + to_text(EV_MAX_STRING_CHARS) + " characters"}
            end
            give back {ok: yes, value: evpl_a + evpl_b, message: ""}
        end
        if is_list(evpl_a) and is_list(evpl_b) then
            if length(evpl_a) + length(evpl_b) > EV_MAX_LIST_ITEMS then
                give back {ok: no, value: nothing, message: "list result exceeds " + to_text(EV_MAX_LIST_ITEMS) + " elements"}
            end
            give back {ok: yes, value: chain(evpl_a, evpl_b), message: ""}
        end
        if is_record(evpl_a) and is_record(evpl_b) then
            set evpl_out to evpl_a
            for each evpl_key in keys(evpl_b)
                set evpl_set to jq_eval.ev_obj_set_checked(evpl_out, evpl_key, collections.field(evpl_b, evpl_key))
                if evpl_set.ok is no then
                    give back {ok: no, value: nothing, message: evpl_set.message}
                end
                set evpl_out to evpl_set.value
            end
            give back {ok: yes, value: evpl_out, message: ""}
        end
        give back {ok: no, value: nothing, message: "cannot add " + jq_eval.ev_type(evpl_a) + " and " + jq_eval.ev_type(evpl_b)}
    end
    to ev_binary(evbn_op, evbn_a, evbn_b)
        import jq_eval
        give back jq_eval.ev_binary_ctx(evbn_op, evbn_a, evbn_b, jq_eval.ev_new_ctx())
    end
    to ev_binary_ctx(evbxc_op, evbxc_a, evbxc_b, evbxc_ctx)
        import jq_eval
        if evbxc_op is "==" or evbxc_op is "!=" then
            set evbxc_eq to jq_eval.ev_equal_checked(evbxc_a, evbxc_b, evbxc_ctx, 0)
            if evbxc_eq.ok is no then
                give back {ok: no, value: nothing, message: evbxc_eq.message}
            end
            if evbxc_op is "==" then
                give back {ok: yes, value: evbxc_eq.equal, message: ""}
            end
            give back {ok: yes, value: evbxc_eq.equal is no, message: ""}
        end
        if evbxc_op is "<" then
            set evbxc_cmp to jq_eval.ev_less_checked(evbxc_a, evbxc_b, evbxc_ctx, 0)
            if evbxc_cmp.ok is no then
                give back {ok: no, value: nothing, message: evbxc_cmp.message}
            end
            give back {ok: yes, value: evbxc_cmp.value, message: ""}
        end
        if evbxc_op is "<=" then
            set evbxc_cmp2 to jq_eval.ev_less_checked(evbxc_b, evbxc_a, evbxc_ctx, 0)
            if evbxc_cmp2.ok is no then
                give back {ok: no, value: nothing, message: evbxc_cmp2.message}
            end
            give back {ok: yes, value: evbxc_cmp2.value is no, message: ""}
        end
        if evbxc_op is ">" then
            set evbxc_cmp3 to jq_eval.ev_less_checked(evbxc_b, evbxc_a, evbxc_ctx, 0)
            if evbxc_cmp3.ok is no then
                give back {ok: no, value: nothing, message: evbxc_cmp3.message}
            end
            give back {ok: yes, value: evbxc_cmp3.value, message: ""}
        end
        if evbxc_op is ">=" then
            set evbxc_cmp4 to jq_eval.ev_less_checked(evbxc_a, evbxc_b, evbxc_ctx, 0)
            if evbxc_cmp4.ok is no then
                give back {ok: no, value: nothing, message: evbxc_cmp4.message}
            end
            give back {ok: yes, value: evbxc_cmp4.value is no, message: ""}
        end
        if evbxc_op is "+" then
            give back jq_eval.ev_plus(evbxc_a, evbxc_b)
        end
        if not is_number(evbxc_a) or not is_number(evbxc_b) then
            give back {ok: no, value: nothing, message: "operator " + evbxc_op + " needs numbers"}
        end
        if evbxc_op is "-" then
            give back jq_eval.ev_safe_arith("-", evbxc_a, evbxc_b)
        end
        if evbxc_op is "*" then
            give back jq_eval.ev_safe_arith("*", evbxc_a, evbxc_b)
        end
        if evbxc_op is "/" then
            if evbxc_b is 0 then
                give back {ok: no, value: nothing, message: "division by zero"}
            end
            give back jq_eval.ev_safe_arith("/", evbxc_a, evbxc_b)
        end
        if evbxc_op is "%" then
            if evbxc_b is 0 then
                give back {ok: no, value: nothing, message: "modulo by zero"}
            end
            give back jq_eval.ev_safe_arith("%", evbxc_a, evbxc_b)
        end
        give back {ok: no, value: nothing, message: "unknown operator " + evbxc_op}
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
    to ev_field_value_ctx(evfvc_base, evfvc_key, evfvc_pos, evfvc_ctx)
        import jq_eval
        if evfvc_base is nothing then
            give back jq_eval.ev_ok([nothing])
        end
        if is_record(evfvc_base) then
            set evfvc_get to jq_eval.ev_obj_get_ctx(evfvc_base, evfvc_key, evfvc_ctx)
            if evfvc_get.ok is no then
                give back jq_eval.ev_err(evfvc_get.message, evfvc_pos)
            end
            give back jq_eval.ev_ok([evfvc_get.value])
        end
        give back jq_eval.ev_err("cannot index " + jq_eval.ev_type(evfvc_base) + " with string '" + evfvc_key + "'", evfvc_pos)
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
    to ev_index_value_ctx(evivc_base, evivc_index, evivc_pos, evivc_ctx)
        import jq_eval
        if evivc_base is nothing then
            give back jq_eval.ev_ok([nothing])
        end
        if is_list(evivc_base) and is_number(evivc_index) then
            set evivc_at to jq_eval.ev_normalize_index(evivc_index, length(evivc_base))
            if evivc_at >= 0 and evivc_at < length(evivc_base) then
                give back jq_eval.ev_ok([evivc_base[evivc_at]])
            end
            give back jq_eval.ev_ok([nothing])
        end
        if is_record(evivc_base) and is_text(evivc_index) then
            set evivc_get to jq_eval.ev_obj_get_ctx(evivc_base, evivc_index, evivc_ctx)
            if evivc_get.ok is no then
                give back jq_eval.ev_err(evivc_get.message, evivc_pos)
            end
            give back jq_eval.ev_ok([evivc_get.value])
        end
        if is_text(evivc_base) and is_number(evivc_index) then
            set evivc_at to jq_eval.ev_normalize_index(evivc_index, length(evivc_base))
            if evivc_at >= 0 and evivc_at < length(evivc_base) then
                give back jq_eval.ev_ok([text.slice(evivc_base, evivc_at, 1)])
            end
            give back jq_eval.ev_ok([nothing])
        end
        give back jq_eval.ev_err("cannot index " + jq_eval.ev_type(evivc_base) + " with " + jq_eval.ev_type(evivc_index), evivc_pos)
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
    to ev_iterate_value_ctx(evitc_base, evitc_pos, evitc_ctx)
        import jq_eval
        if is_list(evitc_base) then
            give back jq_eval.ev_ok(evitc_base)
        end
        if is_record(evitc_base) then
            set evitc_values to jq_eval.ev_obj_values_ctx(evitc_base, evitc_ctx)
            if evitc_values.ok is no then
                give back jq_eval.ev_err(evitc_values.message, evitc_pos)
            end
            give back jq_eval.ev_ok(evitc_values.values)
        end
        give back jq_eval.ev_err("cannot iterate over " + jq_eval.ev_type(evitc_base), evitc_pos)
    end
    to ev_contains_deep(evcd_container, evcd_wanted)
        import jq_eval
        set evcd_ctx to jq_eval.ev_pool_acquire()
        try
            jq_eval.ev_ctx_reset(evcd_ctx)
            give back jq_eval.ev_contains_deep_checked(evcd_container, evcd_wanted, evcd_ctx, 0)
        finally
            jq_eval.ev_pool_release(evcd_ctx)
        end
    end
    to ev_contains_deep_checked(evcd_container, evcd_wanted, evcd_ctx, evcd_depth)
        import jq_eval
        if evcd_depth > EV_MAX_DEPTH then
            give back {ok: no, value: no, message: "contains exceeded the maximum depth"}
        end
        if jq_eval.ev_charge(evcd_ctx, 1) is no then
            give back {ok: no, value: no, message: "filter exceeded the maximum step count"}
        end
        if is_text(evcd_container) and is_text(evcd_wanted) then
            set evcd_text_cost to length(evcd_container) + length(evcd_wanted)
            if evcd_text_cost > 0 then
                set evcd_text_charge to jq_eval.ev_text_charge(evcd_ctx, evcd_text_cost)
                if evcd_text_charge is not "" then
                    give back {ok: no, value: no, message: evcd_text_charge}
                end
            end
            give back {ok: yes, value: text.contains(evcd_container, evcd_wanted), message: ""}
        end
        if is_list(evcd_container) then
            if is_list(evcd_wanted) then
                set evcd_i to 0
                while evcd_i < length(evcd_wanted)
                    set evcd_found to no
                    set evcd_j to 0
                    while evcd_j < length(evcd_container)
                        set evcd_child to jq_eval.ev_contains_deep_checked(evcd_container[evcd_j], evcd_wanted[evcd_i], evcd_ctx, evcd_depth + 1)
                        if evcd_child.ok is no then
                            give back evcd_child
                        end
                        if evcd_child.value is yes then
                            set evcd_found to yes
                            set evcd_j to length(evcd_container)
                        else
                            set evcd_j to evcd_j + 1
                        end
                    end
                    if evcd_found is no then
                        give back {ok: yes, value: no, message: ""}
                    end
                    set evcd_i to evcd_i + 1
                end
                give back {ok: yes, value: yes, message: ""}
            end
            set evcd_j to 0
            while evcd_j < length(evcd_container)
                set evcd_child2 to jq_eval.ev_contains_deep_checked(evcd_container[evcd_j], evcd_wanted, evcd_ctx, evcd_depth + 1)
                if evcd_child2.ok is no then
                    give back evcd_child2
                end
                if evcd_child2.value is yes then
                    give back {ok: yes, value: yes, message: ""}
                end
                set evcd_j to evcd_j + 1
            end
            give back {ok: yes, value: no, message: ""}
        end
        if is_record(evcd_container) then
            if not is_record(evcd_wanted) then
                give back {ok: yes, value: no, message: ""}
            end
            set evcd_keys to keys(evcd_wanted)
            set evcd_ki to 0
            while evcd_ki < length(evcd_keys)
                set evcd_key to evcd_keys[evcd_ki]
                set evcd_get to jq_eval.ev_obj_get_ctx(evcd_container, evcd_key, evcd_ctx)
                if evcd_get.ok is no then
                    give back {ok: no, value: no, message: evcd_get.message}
                end
                if evcd_get.found is no then
                    give back {ok: yes, value: no, message: ""}
                end
                set evcd_wget to jq_eval.ev_obj_get_ctx(evcd_wanted, evcd_key, evcd_ctx)
                if evcd_wget.ok is no then
                    give back {ok: no, value: no, message: evcd_wget.message}
                end
                set evcd_child3 to jq_eval.ev_contains_deep_checked(evcd_get.value, evcd_wget.value, evcd_ctx, evcd_depth + 1)
                if evcd_child3.ok is no then
                    give back evcd_child3
                end
                if evcd_child3.value is no then
                    give back {ok: yes, value: no, message: ""}
                end
                set evcd_ki to evcd_ki + 1
            end
            give back {ok: yes, value: yes, message: ""}
        end
        set evcd_eq to jq_eval.ev_equal_checked(evcd_container, evcd_wanted, evcd_ctx, evcd_depth)
        if evcd_eq.ok is no then
            give back {ok: no, value: no, message: evcd_eq.message}
        end
        give back {ok: yes, value: evcd_eq.equal, message: ""}
    end
    to ev_entries(evet_record, evet_ctx)
        import jq_eval
        set evet_out to []
        if not is_record(evet_record) then
            give back {ok: no, entries: [], message: "to_entries needs an object"}
        end
        set evet_charge to jq_eval.ev_item_charge(evet_ctx, length(keys(evet_record)))
        if evet_charge is not "" then
            give back {ok: no, entries: [], message: evet_charge}
        end
        for each evet_key in keys(evet_record)
            set evet_out to push(evet_out, {key: evet_key, value: collections.field(evet_record, evet_key)})
        end
        give back {ok: yes, entries: evet_out, message: ""}
    end
    to ev_from_entries(evfe_entries, evfe_ctx)
        import jq_eval
        if not is_list(evfe_entries) then
            give back {ok: no, value: nothing, message: "from_entries needs an array"}
        end
        if length(evfe_entries) > EV_MAX_LIST_ITEMS then
            give back {ok: no, value: nothing, message: "from_entries input exceeds " + to_text(EV_MAX_LIST_ITEMS) + " items"}
        end
        set evfe_charge to jq_eval.ev_item_charge(evfe_ctx, length(evfe_entries))
        if evfe_charge is not "" then
            give back {ok: no, value: nothing, message: evfe_charge}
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
            set evfe_set to jq_eval.ev_obj_set_checked_ctx(evfe_out, evfe_key, evfe_value, evfe_ctx)
            if evfe_set.ok is no then
                give back {ok: no, value: nothing, message: evfe_set.message}
            end
            set evfe_out to evfe_set.value
        end
        give back {ok: yes, value: evfe_out, message: ""}
    end
    to ev_merge_values(evmv_left, evmv_right)
        import jq_eval
        give back jq_eval.ev_merge_values_ctx(evmv_left, evmv_right, jq_eval.ev_new_ctx())
    end
    to ev_merge_pairs(evmp_left, evmp_right)
        import jq_eval
        give back jq_eval.ev_merge_pairs_ctx(evmp_left, evmp_right, jq_eval.ev_new_ctx())
    end
    to ev_sort_values(evsrt_values)
        import jq_eval
        give back jq_eval.ev_sort_values_budget(evsrt_values, EV_MAX_SORT_ITEMS, jq_eval.ev_new_ctx())
    end
    to ev_sort_pairs(evsp_pairs)
        import jq_eval
        if not is_list(evsp_pairs) then
            give back {ok: no, values: [], message: "sort needs an array"}
        end
        if length(evsp_pairs) > EV_MAX_SORT_ITEMS then
            give back {ok: no, values: [], message: "sort input is too large"}
        end
        give back jq_eval.ev_sort_pairs_ctx(evsp_pairs, jq_eval.ev_new_ctx())
    end
    to ev_merge_values_ctx(evmvc_left, evmvc_right, evmvc_ctx)
        import jq_eval
        import jq_core
        if jq_core.jq_finite_error(evmvc_left) is not "" or jq_core.jq_finite_error(evmvc_right) is not "" then
            give back {ok: no, values: [], message: "number is not finite"}
        end
        set evmvc_out to []
        set evmvc_i to 0
        set evmvc_j to 0
        while evmvc_i < length(evmvc_left) and evmvc_j < length(evmvc_right)
            set evmvc_cmp to jq_eval.ev_less_checked(evmvc_right[evmvc_j], evmvc_left[evmvc_i], evmvc_ctx, 0)
            if evmvc_cmp.ok is no then
                give back {ok: no, values: [], message: evmvc_cmp.message}
            end
            if evmvc_cmp.value is yes then
                set evmvc_out to push(evmvc_out, evmvc_right[evmvc_j])
                set evmvc_j to evmvc_j + 1
            else
                set evmvc_out to push(evmvc_out, evmvc_left[evmvc_i])
                set evmvc_i to evmvc_i + 1
            end
        end
        while evmvc_i < length(evmvc_left)
            if jq_eval.ev_charge(evmvc_ctx, 1) is no then
                give back {ok: no, values: [], message: "filter exceeded the maximum step count"}
            end
            set evmvc_out to push(evmvc_out, evmvc_left[evmvc_i])
            set evmvc_i to evmvc_i + 1
        end
        while evmvc_j < length(evmvc_right)
            if jq_eval.ev_charge(evmvc_ctx, 1) is no then
                give back {ok: no, values: [], message: "filter exceeded the maximum step count"}
            end
            set evmvc_out to push(evmvc_out, evmvc_right[evmvc_j])
            set evmvc_j to evmvc_j + 1
        end
        give back {ok: yes, values: evmvc_out, message: ""}
    end
    to ev_merge_pairs_ctx(evmpc_left, evmpc_right, evmpc_ctx)
        import jq_eval
        import jq_core
        if jq_core.jq_finite_error(evmpc_left) is not "" or jq_core.jq_finite_error(evmpc_right) is not "" then
            give back {ok: no, values: [], message: "number is not finite"}
        end
        set evmpc_out to []
        set evmpc_i to 0
        set evmpc_j to 0
        while evmpc_i < length(evmpc_left) and evmpc_j < length(evmpc_right)
            set evmpc_cmp to jq_eval.ev_less_checked(evmpc_right[evmpc_j].key, evmpc_left[evmpc_i].key, evmpc_ctx, 0)
            if evmpc_cmp.ok is no then
                give back {ok: no, values: [], message: evmpc_cmp.message}
            end
            if evmpc_cmp.value is yes then
                set evmpc_out to push(evmpc_out, evmpc_right[evmpc_j])
                set evmpc_j to evmpc_j + 1
            else
                set evmpc_out to push(evmpc_out, evmpc_left[evmpc_i])
                set evmpc_i to evmpc_i + 1
            end
        end
        while evmpc_i < length(evmpc_left)
            if jq_eval.ev_charge(evmpc_ctx, 1) is no then
                give back {ok: no, values: [], message: "filter exceeded the maximum step count"}
            end
            set evmpc_out to push(evmpc_out, evmpc_left[evmpc_i])
            set evmpc_i to evmpc_i + 1
        end
        while evmpc_j < length(evmpc_right)
            if jq_eval.ev_charge(evmpc_ctx, 1) is no then
                give back {ok: no, values: [], message: "filter exceeded the maximum step count"}
            end
            set evmpc_out to push(evmpc_out, evmpc_right[evmpc_j])
            set evmpc_j to evmpc_j + 1
        end
        give back {ok: yes, values: evmpc_out, message: ""}
    end
    to ev_sort_values_ctx(evscv_values, evscv_ctx)
        import jq_eval
        import jq_core
        if not is_list(evscv_values) then
            give back {ok: no, values: [], message: "sort needs an array"}
        end
        if length(evscv_values) > EV_MAX_SORT_ITEMS then
            give back {ok: no, values: [], message: "sort input is too large"}
        end
        if jq_core.jq_finite_error(evscv_values) is not "" then
            give back {ok: no, values: [], message: "number is not finite"}
        end
        if length(evscv_values) <= 1 then
            give back {ok: yes, values: evscv_values, message: ""}
        end
        set evscv_runs to []
        for each evscv_value in evscv_values
            set evscv_runs to push(evscv_runs, [evscv_value])
        end
        while length(evscv_runs) > 1
            set evscv_next to []
            set evscv_i to 0
            while evscv_i < length(evscv_runs)
                if evscv_i + 1 < length(evscv_runs) then
                    set evscv_merged to jq_eval.ev_merge_values_ctx(evscv_runs[evscv_i], evscv_runs[evscv_i + 1], evscv_ctx)
                    if evscv_merged.ok is no then
                        give back {ok: no, values: [], message: evscv_merged.message}
                    end
                    set evscv_next to push(evscv_next, evscv_merged.values)
                else
                    set evscv_next to push(evscv_next, evscv_runs[evscv_i])
                end
                set evscv_i to evscv_i + 2
            end
            set evscv_runs to evscv_next
        end
        give back {ok: yes, values: evscv_runs[0], message: ""}
    end
    to ev_sort_pairs_ctx(evspc_pairs, evspc_ctx)
        import jq_eval
        import jq_core
        if not is_list(evspc_pairs) then
            give back {ok: no, values: [], message: "sort needs an array"}
        end
        if length(evspc_pairs) > EV_MAX_SORT_ITEMS then
            give back {ok: no, values: [], message: "sort input is too large"}
        end
        if jq_core.jq_finite_error(evspc_pairs) is not "" then
            give back {ok: no, values: [], message: "number is not finite"}
        end
        if length(evspc_pairs) <= 1 then
            give back {ok: yes, values: evspc_pairs, message: ""}
        end
        set evspc_runs to []
        for each evspc_pair in evspc_pairs
            set evspc_runs to push(evspc_runs, [evspc_pair])
        end
        while length(evspc_runs) > 1
            set evspc_next to []
            set evspc_i to 0
            while evspc_i < length(evspc_runs)
                if evspc_i + 1 < length(evspc_runs) then
                    set evspc_merged to jq_eval.ev_merge_pairs_ctx(evspc_runs[evspc_i], evspc_runs[evspc_i + 1], evspc_ctx)
                    if evspc_merged.ok is no then
                        give back {ok: no, values: [], message: evspc_merged.message}
                    end
                    set evspc_next to push(evspc_next, evspc_merged.values)
                else
                    set evspc_next to push(evspc_next, evspc_runs[evspc_i])
                end
                set evspc_i to evspc_i + 2
            end
            set evspc_runs to evspc_next
        end
        give back {ok: yes, values: evspc_runs[0], message: ""}
    end
    to ev_equal_checked(evec_a, evec_b, evec_ctx, evec_depth)
        import jq_eval
        set evec_ab to jq_eval.ev_less_checked(evec_a, evec_b, evec_ctx, evec_depth)
        if evec_ab.ok is no then
            give back {ok: no, equal: no, message: evec_ab.message}
        end
        if evec_ab.value is yes then
            give back {ok: yes, equal: no, message: ""}
        end
        set evec_ba to jq_eval.ev_less_checked(evec_b, evec_a, evec_ctx, evec_depth)
        if evec_ba.ok is no then
            give back {ok: no, equal: no, message: evec_ba.message}
        end
        if evec_ba.value is yes then
            give back {ok: yes, equal: no, message: ""}
        end
        give back {ok: yes, equal: yes, message: ""}
    end
    to ev_unique_values(evuq_values)
        import jq_eval
        give back jq_eval.ev_unique_values_budget(evuq_values, EV_MAX_SORT_ITEMS, jq_eval.ev_new_ctx())
    end
    to ev_sort_values_checked(evsvc_values, evsvc_limit)
        import jq_eval
        give back jq_eval.ev_sort_values_budget(evsvc_values, evsvc_limit, jq_eval.ev_new_ctx())
    end
    to ev_sort_values_budget(evsvb_values, evsvb_limit, evsvb_ctx)
        import jq_eval
        if not is_list(evsvb_values) then
            give back {ok: no, values: [], message: "sort needs an array"}
        end
        if length(evsvb_values) > evsvb_limit then
            give back {ok: no, values: [], message: "sort input is too large"}
        end
        set evsvb_sorted to jq_eval.ev_sort_values_ctx(evsvb_values, evsvb_ctx)
        if evsvb_sorted.ok is no then
            give back {ok: no, values: [], message: evsvb_sorted.message}
        end
        give back {ok: yes, values: evsvb_sorted.values, message: ""}
    end
    to ev_sort_pairs_budget(evspb_pairs, evspb_ctx)
        import jq_eval
        if not is_list(evspb_pairs) then
            give back {ok: no, values: [], message: "sort needs an array"}
        end
        if length(evspb_pairs) > EV_MAX_SORT_ITEMS then
            give back {ok: no, values: [], message: "sort input is too large"}
        end
        set evspb_sorted to jq_eval.ev_sort_pairs_ctx(evspb_pairs, evspb_ctx)
        if evspb_sorted.ok is no then
            give back {ok: no, values: [], message: evspb_sorted.message}
        end
        give back {ok: yes, values: evspb_sorted.values, message: ""}
    end
    to ev_unique_values_checked(evuvc_values, evuvc_limit)
        import jq_eval
        give back jq_eval.ev_unique_values_budget(evuvc_values, evuvc_limit, jq_eval.ev_new_ctx())
    end
    to ev_unique_values_budget(evuvb_values, evuvb_limit, evuvb_ctx)
        import jq_eval
        if not is_list(evuvb_values) then
            give back {ok: no, values: [], message: "unique needs an array"}
        end
        if length(evuvb_values) > evuvb_limit then
            give back {ok: no, values: [], message: "unique input is too large"}
        end
        set evuvb_sorted to jq_eval.ev_sort_values_ctx(evuvb_values, evuvb_ctx)
        if evuvb_sorted.ok is no then
            give back {ok: no, values: [], message: evuvb_sorted.message}
        end
        set evuvb_out to []
        set evuvb_have to no
        set evuvb_last to nothing
        for each evuvb_value in evuvb_sorted.values
            set evuvb_same to no
            if evuvb_have is yes then
                set evuvb_eq to jq_eval.ev_equal_checked(evuvb_last, evuvb_value, evuvb_ctx, 0)
                if evuvb_eq.ok is no then
                    give back {ok: no, values: [], message: evuvb_eq.message}
                end
                set evuvb_same to evuvb_eq.equal
            end
            if evuvb_have is no or evuvb_same is no then
                set evuvb_out to push(evuvb_out, evuvb_value)
                set evuvb_last to evuvb_value
                set evuvb_have to yes
            end
        end
        give back {ok: yes, values: evuvb_out, message: ""}
    end
    to ev_flatten_all(evfla_values, evfla_ctx)
        import jq_eval
        set evfla_stack to []
        set evfla_i to length(evfla_values) - 1
        while evfla_i >= 0
            set evfla_stack to push(evfla_stack, {value: evfla_values[evfla_i], depth: 1})
            set evfla_i to evfla_i - 1
        end
        set evfla_out to []
        while length(evfla_stack) > 0
            if jq_eval.ev_charge(evfla_ctx, 1) is no then
                give back {ok: no, values: [], message: "filter exceeded the maximum step count"}
            end
            set evfla_top to evfla_stack[length(evfla_stack) - 1]
            set evfla_stack to jq_eval.ev_drop_last(evfla_stack)
            if evfla_top.depth > EV_MAX_DEPTH then
                give back {ok: no, values: [], message: "flatten exceeded the maximum depth"}
            end
            if is_list(evfla_top.value) then
                if length(evfla_stack) + length(evfla_top.value) > EV_MAX_FLATTEN_ITEMS then
                    give back {ok: no, values: [], message: "flatten result is too large"}
                end
                set evfla_j to length(evfla_top.value) - 1
                while evfla_j >= 0
                    set evfla_stack to push(evfla_stack, {value: evfla_top.value[evfla_j], depth: evfla_top.depth + 1})
                    set evfla_j to evfla_j - 1
                end
            else
                if length(evfla_out) >= EV_MAX_FLATTEN_ITEMS then
                    give back {ok: no, values: [], message: "flatten result is too large"}
                end
                set evfla_out to push(evfla_out, evfla_top.value)
            end
        end
        give back {ok: yes, values: evfla_out, message: ""}
    end

    to ev_parse_number_text(evpnt_text)
        import jq_eval
        if not is_text(evpnt_text) or evpnt_text is "" then
            give back {ok: no, value: nothing}
        end
        if length(evpnt_text) > EV_MAX_NUMBER_TEXT then
            give back {ok: no, value: nothing}
        end
        set evpnt_i to 0
        set evpnt_n to length(evpnt_text)
        if text.slice(evpnt_text, 0, 1) is "-" then
            set evpnt_i to 1
            if evpnt_i >= evpnt_n then
                give back {ok: no, value: nothing}
            end
        end
        set evpnt_ch to text.slice(evpnt_text, evpnt_i, 1)
        if evpnt_ch is "0" then
            set evpnt_i to evpnt_i + 1
            if evpnt_i < evpnt_n then
                set evpnt_next to text.slice(evpnt_text, evpnt_i, 1)
                if evpnt_next is not "." and evpnt_next is not "e" and evpnt_next is not "E" then
                    give back {ok: no, value: nothing}
                end
            end
        else if text.contains("123456789", evpnt_ch) then
            while evpnt_i < evpnt_n
                if text.contains("0123456789", text.slice(evpnt_text, evpnt_i, 1)) is no then
                    break
                end
                set evpnt_i to evpnt_i + 1
            end
        else
            give back {ok: no, value: nothing}
        end
        if evpnt_i < evpnt_n then
            if text.slice(evpnt_text, evpnt_i, 1) is "." then
                set evpnt_i to evpnt_i + 1
                if evpnt_i >= evpnt_n then
                    give back {ok: no, value: nothing}
                end
                if text.contains("0123456789", text.slice(evpnt_text, evpnt_i, 1)) is no then
                    give back {ok: no, value: nothing}
                end
                while evpnt_i < evpnt_n
                    if text.contains("0123456789", text.slice(evpnt_text, evpnt_i, 1)) is no then
                        break
                    end
                    set evpnt_i to evpnt_i + 1
                end
            end
        end
        if evpnt_i < evpnt_n then
            set evpnt_exp to text.slice(evpnt_text, evpnt_i, 1)
            if evpnt_exp is "e" or evpnt_exp is "E" then
                set evpnt_i to evpnt_i + 1
                if evpnt_i < evpnt_n then
                    set evpnt_sign to text.slice(evpnt_text, evpnt_i, 1)
                    if evpnt_sign is "+" or evpnt_sign is "-" then
                        set evpnt_i to evpnt_i + 1
                    end
                end
                if evpnt_i >= evpnt_n then
                    give back {ok: no, value: nothing}
                end
                if text.contains("0123456789", text.slice(evpnt_text, evpnt_i, 1)) is no then
                    give back {ok: no, value: nothing}
                end
                while evpnt_i < evpnt_n
                    if text.contains("0123456789", text.slice(evpnt_text, evpnt_i, 1)) is no then
                        break
                    end
                    set evpnt_i to evpnt_i + 1
                end
            end
        end
        if evpnt_i is not evpnt_n then
            give back {ok: no, value: nothing}
        end
        import jq_core
        if length(evpnt_text) > EV_MAX_NUMBER_TEXT then
            give back {ok: no, value: nothing}
        end
        set evpnt_num_error to jq_core.jq_number_token_error(evpnt_text, EV_MAX_NUMBER_TEXT)
        if evpnt_num_error is not "" then
            give back {ok: no, value: nothing}
        end
        set evpnt_value to nothing
        try
            set evpnt_value to to_number(evpnt_text)
        catch error
            give back {ok: no, value: nothing}
        end
        if not is_number(evpnt_value) then
            give back {ok: no, value: nothing}
        end
        give back {ok: yes, value: evpnt_value}
    end

    to ev_reverse_text(ert_text, ert_ctx)
        import jq_eval
        if not is_text(ert_text) then
            give back {ok: no, value: "", message: "reverse needs text"}
        end
        set ert_charge to jq_eval.ev_text_charge(ert_ctx, length(ert_text))
        if ert_charge is not "" then
            give back {ok: no, value: "", message: ert_charge}
        end
        set ert_n to length(ert_text)
        set ert_parts to []
        set ert_start to 0
        while ert_start < ert_n
            set ert_len to 256
            if ert_start + ert_len > ert_n then
                set ert_len to ert_n - ert_start
            end
            set ert_chunk to text.slice(ert_text, ert_start, ert_len)
            set ert_rev to ""
            set ert_j to length(ert_chunk) - 1
            while ert_j >= 0
                set ert_rev to ert_rev + text.slice(ert_chunk, ert_j, 1)
                set ert_j to ert_j - 1
            end
            set ert_parts to push(ert_parts, ert_rev)
            set ert_start to ert_start + ert_len
        end
        give back {ok: yes, value: text.join(reverse(ert_parts), ""), message: ""}
    end
    to ev_ascii_case(evac_text, evac_upper)
        import jq_eval
        set evac_wrap_ctx to jq_eval.ev_new_ctx()
        set evac_wrapped to jq_eval.ev_ascii_case_checked(evac_text, evac_upper, evac_wrap_ctx)
        give back evac_wrapped.value
    end
    to ev_ascii_case_checked(evac_text, evac_upper, evac_ctx)
        import jq_eval
        if not is_text(evac_text) then
            give back {ok: no, value: "", message: "ascii case needs text"}
        end
        set evac_charge to jq_eval.ev_text_charge(evac_ctx, length(evac_text))
        if evac_charge is not "" then
            give back {ok: no, value: "", message: evac_charge}
        end
        set evac_n to length(evac_text)
        set evac_parts to []
        set evac_start to 0
        while evac_start < evac_n
            set evac_len to 64
            if evac_start + evac_len > evac_n then
                set evac_len to evac_n - evac_start
            end
            set evac_chunk to text.slice(evac_text, evac_start, evac_len)
            set evac_out to ""
            set evac_i to 0
            set evac_cn to length(evac_chunk)
            while evac_i < evac_cn
                set evac_ch to text.slice(evac_chunk, evac_i, 1)
                if evac_upper is yes then
                    if text.contains("abcdefghijklmnopqrstuvwxyz", evac_ch) then
                        set evac_pos to text.index_of("abcdefghijklmnopqrstuvwxyz", evac_ch)
                        set evac_ch to text.slice("ABCDEFGHIJKLMNOPQRSTUVWXYZ", evac_pos, 1)
                    end
                else
                    if text.contains("ABCDEFGHIJKLMNOPQRSTUVWXYZ", evac_ch) then
                        set evac_pos to text.index_of("ABCDEFGHIJKLMNOPQRSTUVWXYZ", evac_ch)
                        set evac_ch to text.slice("abcdefghijklmnopqrstuvwxyz", evac_pos, 1)
                    end
                end
                set evac_out to evac_out + evac_ch
                set evac_i to evac_i + 1
            end
            set evac_parts to push(evac_parts, evac_out)
            set evac_start to evac_start + evac_len
        end
        give back {ok: yes, value: text.join(evac_parts, ""), message: ""}
    end
    to ev_builtin_noarg(evbn_name, evbn_input, evbn_pos, evbn_ctx)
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
            set evbn_json to json.stringify(evbn_input)
            if length(evbn_json) > EV_MAX_STRING_CHARS then
                give back jq_eval.ev_err("tojson result exceeds " + to_text(EV_MAX_STRING_CHARS) + " characters", evbn_pos)
            end
            set evbn_json_charge to jq_eval.ev_text_charge(evbn_ctx, length(evbn_json))
            if evbn_json_charge is not "" then
                give back jq_eval.ev_err(evbn_json_charge, evbn_pos)
            end
            give back jq_eval.ev_ok([evbn_json])
        end
        if evbn_name is "fromjson" then
            if not is_text(evbn_input) then
                give back jq_eval.ev_err("fromjson needs text", evbn_pos)
            end
            set evbn_charge14 to jq_eval.ev_text_charge(evbn_ctx, length(evbn_input))
            if evbn_charge14 is not "" then
                give back jq_eval.ev_err(evbn_charge14, evbn_pos)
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
            set evbn_len to length(evbn_input)
            set evbn_charge to jq_eval.ev_text_charge(evbn_ctx, evbn_len)
            if evbn_charge is not "" then
                give back jq_eval.ev_err(evbn_charge, evbn_pos)
            end
            set evbn_trimmed to text.trim(evbn_input)
            if length(evbn_trimmed) > EV_MAX_NUMBER_TEXT then
                give back jq_eval.ev_err("cannot parse number", evbn_pos)
            end
            set evbn_num to jq_eval.ev_parse_number_text(evbn_trimmed)
            if evbn_num.ok is no then
                give back jq_eval.ev_err("cannot parse number", evbn_pos)
            end
            give back jq_eval.ev_ok([evbn_num.value])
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
                set evbn_keys to keys(evbn_input)
                set evbn_charge to jq_eval.ev_item_charge(evbn_ctx, length(evbn_keys))
                if evbn_charge is not "" then
                    give back jq_eval.ev_err(evbn_charge, evbn_pos)
                end
                set evbn_keys_sorted to jq_eval.ev_sort_values_budget(evbn_keys, EV_MAX_SORT_ITEMS, evbn_ctx)
                if evbn_keys_sorted.ok is no then
                    give back jq_eval.ev_err(evbn_keys_sorted.message, evbn_pos)
                end
                give back jq_eval.ev_ok([evbn_keys_sorted.values])
            end
            if is_list(evbn_input) then
                set evbn_charge2 to jq_eval.ev_item_charge(evbn_ctx, length(evbn_input))
                if evbn_charge2 is not "" then
                    give back jq_eval.ev_err(evbn_charge2, evbn_pos)
                end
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
            if evbn_input is nothing then
                give back jq_eval.ev_ok([])
            end
            give back jq_eval.ev_ok([evbn_input])
        end
        if evbn_name is "add" then
            if not is_list(evbn_input) then
                give back jq_eval.ev_err("add needs an array", evbn_pos)
            end
            set evbn_charge3 to jq_eval.ev_item_charge(evbn_ctx, length(evbn_input))
            if evbn_charge3 is not "" then
                give back jq_eval.ev_err(evbn_charge3, evbn_pos)
            end
            set evbn_state to nothing
            set evbn_ai to 0
            while evbn_ai < length(evbn_input)
                set evbn_sum to jq_eval.ev_plus(evbn_state, evbn_input[evbn_ai])
                if evbn_sum.ok is no then
                    give back jq_eval.ev_err(evbn_sum.message, evbn_pos)
                end
                set evbn_state to evbn_sum.value
                set evbn_ai to evbn_ai + 1
            end
            give back jq_eval.ev_ok([evbn_state])
        end
        if evbn_name is "reverse" then
            if is_text(evbn_input) then
                set evbn_rev to jq_eval.ev_reverse_text(evbn_input, evbn_ctx)
                if evbn_rev.ok is no then
                    give back jq_eval.ev_err(evbn_rev.message, evbn_pos)
                end
                give back jq_eval.ev_ok([evbn_rev.value])
            end
            if is_list(evbn_input) then
                set evbn_charge5 to jq_eval.ev_item_charge(evbn_ctx, length(evbn_input))
                if evbn_charge5 is not "" then
                    give back jq_eval.ev_err(evbn_charge5, evbn_pos)
                end
                give back jq_eval.ev_ok([reverse(evbn_input)])
            end
            give back jq_eval.ev_err("reverse needs an array or string", evbn_pos)
        end
        if evbn_name is "sort" then
            if is_list(evbn_input) then
                set evbn_charge6 to jq_eval.ev_item_charge(evbn_ctx, length(evbn_input))
                if evbn_charge6 is not "" then
                    give back jq_eval.ev_err(evbn_charge6, evbn_pos)
                end
            end
            set evbn_sorted to jq_eval.ev_sort_values_budget(evbn_input, EV_MAX_SORT_ITEMS, evbn_ctx)
            if evbn_sorted.ok is no then
                give back jq_eval.ev_err(evbn_sorted.message, evbn_pos)
            end
            give back jq_eval.ev_ok([evbn_sorted.values])
        end
        if evbn_name is "unique" then
            if is_list(evbn_input) then
                set evbn_charge7 to jq_eval.ev_item_charge(evbn_ctx, length(evbn_input))
                if evbn_charge7 is not "" then
                    give back jq_eval.ev_err(evbn_charge7, evbn_pos)
                end
            end
            set evbn_unique to jq_eval.ev_unique_values_budget(evbn_input, EV_MAX_SORT_ITEMS, evbn_ctx)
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
            set evbn_charge8 to jq_eval.ev_item_charge(evbn_ctx, length(evbn_input))
            if evbn_charge8 is not "" then
                give back jq_eval.ev_err(evbn_charge8, evbn_pos)
            end
            set evbn_best to evbn_input[0]
            set evbn_mi to 0
            while evbn_mi < length(evbn_input)
                set evbn_item to evbn_input[evbn_mi]
                if evbn_name is "min" then
                    set evbn_min_cmp to jq_eval.ev_less_checked(evbn_item, evbn_best, evbn_ctx, 0)
                    if evbn_min_cmp.ok is no then
                        give back jq_eval.ev_err(evbn_min_cmp.message, evbn_pos)
                    end
                    if evbn_min_cmp.value is yes then
                        set evbn_best to evbn_item
                    end
                end
                if evbn_name is "max" then
                    set evbn_max_cmp to jq_eval.ev_less_checked(evbn_best, evbn_item, evbn_ctx, 0)
                    if evbn_max_cmp.ok is no then
                        give back jq_eval.ev_err(evbn_max_cmp.message, evbn_pos)
                    end
                    if evbn_max_cmp.value is yes then
                        set evbn_best to evbn_item
                    end
                end
                set evbn_mi to evbn_mi + 1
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
            set evbn_ascii to jq_eval.ev_ascii_case_checked(evbn_input, no, evbn_ctx)
            if evbn_ascii.ok is no then
                give back jq_eval.ev_err(evbn_ascii.message, evbn_pos)
            end
            give back jq_eval.ev_ok([evbn_ascii.value])
        end
        if evbn_name is "ascii_upcase" then
            if not is_text(evbn_input) then
                give back jq_eval.ev_err("ascii_upcase needs text", evbn_pos)
            end
            set evbn_ascii2 to jq_eval.ev_ascii_case_checked(evbn_input, yes, evbn_ctx)
            if evbn_ascii2.ok is no then
                give back jq_eval.ev_err(evbn_ascii2.message, evbn_pos)
            end
            give back jq_eval.ev_ok([evbn_ascii2.value])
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
            set evbn_charge11 to jq_eval.ev_item_charge(evbn_ctx, length(evbn_input))
            if evbn_charge11 is not "" then
                give back jq_eval.ev_err(evbn_charge11, evbn_pos)
            end
            set evbn_flat to jq_eval.ev_flatten_all(evbn_input, evbn_ctx)
            if evbn_flat.ok is no then
                give back jq_eval.ev_err(evbn_flat.message, evbn_pos)
            end
            give back jq_eval.ev_ok([evbn_flat.values])
        end
        if evbn_name is "to_entries" then
            if not is_record(evbn_input) then
                give back jq_eval.ev_err("to_entries needs an object", evbn_pos)
            end
            set evbn_entries to jq_eval.ev_entries(evbn_input, evbn_ctx)
            if evbn_entries.ok is no then
                give back jq_eval.ev_err(evbn_entries.message, evbn_pos)
            end
            give back jq_eval.ev_ok([evbn_entries.entries])
        end
        if evbn_name is "from_entries" then
            if not is_list(evbn_input) then
                give back jq_eval.ev_err("from_entries needs an array", evbn_pos)
            end
            set evbn_entries_result to jq_eval.ev_from_entries(evbn_input, evbn_ctx)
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
    to ev_builtin_arg(evbg_name, evbg_arg, evbg_input, evbg_pos, evbg_ctx)
        import jq_eval
        if evbg_name is "error" then
            if is_text(evbg_arg) then
                give back jq_eval.ev_err(evbg_arg, evbg_pos)
            end
            give back jq_eval.ev_err(jq_eval.ev_to_text(evbg_arg), evbg_pos)
        end
        if evbg_name is "has" then
            if is_record(evbg_input) and is_text(evbg_arg) then
                set evbg_has_res to jq_eval.ev_has_ctx(evbg_input, evbg_arg, evbg_ctx)
                if evbg_has_res.ok is no then
                    give back jq_eval.ev_err(evbg_has_res.message, evbg_pos)
                end
                give back jq_eval.ev_ok([evbg_has_res.found])
            end
            if is_list(evbg_input) and is_number(evbg_arg) then
                if math.floor(evbg_arg) is not evbg_arg then
                    give back jq_eval.ev_ok([no])
                end
                give back jq_eval.ev_ok([evbg_arg >= 0 and evbg_arg < length(evbg_input)])
            end
            give back jq_eval.ev_ok([no])
        end
        if evbg_name is "contains" then
            if is_text(evbg_input) and is_text(evbg_arg) then
                set evbg_text_cost to length(evbg_input) + length(evbg_arg)
                if evbg_text_cost > 0 then
                    set evbg_text_charge to jq_eval.ev_text_charge(evbg_ctx, evbg_text_cost)
                    if evbg_text_charge is not "" then
                        give back jq_eval.ev_err(evbg_text_charge, evbg_pos)
                    end
                end
                give back jq_eval.ev_ok([text.contains(evbg_input, evbg_arg)])
            end
            if is_list(evbg_input) then
                set evbg_charge to jq_eval.ev_item_charge(evbg_ctx, length(evbg_input))
                if evbg_charge is not "" then
                    give back jq_eval.ev_err(evbg_charge, evbg_pos)
                end
                set evbg_cd to jq_eval.ev_contains_deep_checked(evbg_input, evbg_arg, evbg_ctx, 0)
                if evbg_cd.ok is no then
                    give back jq_eval.ev_err(evbg_cd.message, evbg_pos)
                end
                give back jq_eval.ev_ok([evbg_cd.value])
            end
            if is_record(evbg_input) then
                set evbg_charge2 to jq_eval.ev_item_charge(evbg_ctx, length(keys(evbg_input)))
                if evbg_charge2 is not "" then
                    give back jq_eval.ev_err(evbg_charge2, evbg_pos)
                end
                set evbg_cd2 to jq_eval.ev_contains_deep_checked(evbg_input, evbg_arg, evbg_ctx, 0)
                if evbg_cd2.ok is no then
                    give back jq_eval.ev_err(evbg_cd2.message, evbg_pos)
                end
                give back jq_eval.ev_ok([evbg_cd2.value])
            end
            give back jq_eval.ev_err("contains is not supported for " + jq_eval.ev_type(evbg_input), evbg_pos)
        end
        if evbg_name is "startswith" or evbg_name is "endswith" then
            if not is_text(evbg_input) or not is_text(evbg_arg) then
                give back jq_eval.ev_err(evbg_name + " needs text", evbg_pos)
            end
            set evbg_edge_cost to length(evbg_input) + length(evbg_arg)
            if evbg_edge_cost > 0 then
                set evbg_edge_charge to jq_eval.ev_text_charge(evbg_ctx, evbg_edge_cost)
                if evbg_edge_charge is not "" then
                    give back jq_eval.ev_err(evbg_edge_charge, evbg_pos)
                end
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
                if length(evbg_input) > EV_MAX_SPLIT_PARTS then
                    give back jq_eval.ev_err("split result exceeds " + to_text(EV_MAX_SPLIT_PARTS) + " parts", evbg_pos)
                end
                if jq_eval.ev_charge(evbg_ctx, length(evbg_input)) is no then
                    give back jq_eval.ev_err("filter exceeded the maximum step count", evbg_pos)
                end
                set evbg_chars to []
                set evbg_i to 0
                while evbg_i < length(evbg_input)
                    set evbg_chars to push(evbg_chars, text.slice(evbg_input, evbg_i, 1))
                    set evbg_i to evbg_i + 1
                end
                give back jq_eval.ev_ok([evbg_chars])
            end
            if jq_eval.ev_charge(evbg_ctx, length(evbg_input)) is no then
                give back jq_eval.ev_err("filter exceeded the maximum step count", evbg_pos)
            end
            set evbg_count to text.count(evbg_input, evbg_arg) + 1
            if evbg_count > EV_MAX_SPLIT_PARTS then
                give back jq_eval.ev_err("split result exceeds " + to_text(EV_MAX_SPLIT_PARTS) + " parts", evbg_pos)
            end
            set evbg_split to nothing
            try
                set evbg_split to text.split(evbg_input, evbg_arg)
            catch error of Error evbg_problem
                give back jq_eval.ev_err("split could not process these strings", evbg_pos)
            end
            if length(evbg_split) > EV_MAX_SPLIT_PARTS then
                give back jq_eval.ev_err("split result exceeds " + to_text(EV_MAX_SPLIT_PARTS) + " parts", evbg_pos)
            end
            give back jq_eval.ev_ok([evbg_split])
        end
        if evbg_name is "join" then
            if not is_list(evbg_input) or not is_text(evbg_arg) then
                give back jq_eval.ev_err("join needs an array and a separator", evbg_pos)
            end
            set evbg_charge to jq_eval.ev_item_charge(evbg_ctx, length(evbg_input))
            if evbg_charge is not "" then
                give back jq_eval.ev_err(evbg_charge, evbg_pos)
            end
            set evbg_texts to []
            set evbg_join_chars to 0
            set evbg_ji to 0
            while evbg_ji < length(evbg_input)
                set evbg_item_text to jq_eval.ev_to_text(evbg_input[evbg_ji])
                if length(evbg_texts) > 0 then
                    set evbg_join_chars to evbg_join_chars + length(evbg_arg)
                end
                set evbg_join_chars to evbg_join_chars + length(evbg_item_text)
                if evbg_join_chars > EV_MAX_JOIN_CHARS then
                    give back jq_eval.ev_err("join result exceeds " + to_text(EV_MAX_JOIN_CHARS) + " characters", evbg_pos)
                end
                set evbg_texts to push(evbg_texts, evbg_item_text)
                set evbg_ji to evbg_ji + 1
            end
            give back jq_eval.ev_ok([text.join(evbg_texts, evbg_arg)])
        end
        if evbg_name is "ltrimstr" then
            if not is_text(evbg_input) or not is_text(evbg_arg) then
                give back jq_eval.ev_err("ltrimstr needs text", evbg_pos)
            end
            set evbg_ltrim_cost to length(evbg_input) + length(evbg_arg)
            if evbg_ltrim_cost > 0 then
                set evbg_ltrim_charge to jq_eval.ev_text_charge(evbg_ctx, evbg_ltrim_cost)
                if evbg_ltrim_charge is not "" then
                    give back jq_eval.ev_err(evbg_ltrim_charge, evbg_pos)
                end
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
            set evbg_rtrim_cost to length(evbg_input) + length(evbg_arg)
            if evbg_rtrim_cost > 0 then
                set evbg_rtrim_charge to jq_eval.ev_text_charge(evbg_ctx, evbg_rtrim_cost)
                if evbg_rtrim_charge is not "" then
                    give back jq_eval.ev_err(evbg_rtrim_charge, evbg_pos)
                end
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
    to ev_node(evn_node, evn_input, evn_env, evn_depth, evn_ctx)
        import jq_eval
        if jq_eval.ev_charge(evn_ctx, 1) is no then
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
            jq_eval.ev_push(evn_ctx, {node: evn_node, input: evn_input, env: evn_env, depth: evn_depth, pos: evn_pos})
            set evn_base_res to jq_eval.ev_node(evn_node.base, evn_input, evn_env, evn_depth + 1, evn_ctx)
            set evn_frame to jq_eval.ev_pop(evn_ctx)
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
                set evn_one to jq_eval.ev_field_value_ctx(evn_base_value, evn_node.key, evn_pos, evn_ctx)
                if evn_one.ok is no then
                    give back evn_one
                end
                set evn_out to chain(evn_out, evn_one.values)
            end
            give back jq_eval.ev_ok(evn_out)
        end
        if evn_kind is "index" then
            jq_eval.ev_push(evn_ctx, {node: evn_node, input: evn_input, env: evn_env, depth: evn_depth, pos: evn_pos})
            set evn_base_res to jq_eval.ev_node(evn_node.base, evn_input, evn_env, evn_depth + 1, evn_ctx)
            set evn_frame to jq_eval.ev_pop(evn_ctx)
            set evn_node to evn_frame.node
            set evn_input to evn_frame.input
            set evn_env to evn_frame.env
            set evn_depth to evn_frame.depth
            set evn_pos to evn_frame.pos
            if evn_base_res.ok is no then
                give back evn_base_res
            end
            jq_eval.ev_push(evn_ctx, {node: evn_node, input: evn_input, env: evn_env, depth: evn_depth, pos: evn_pos, base_res: evn_base_res})
            set evn_idx_res to jq_eval.ev_node(evn_node.index, evn_input, evn_env, evn_depth + 1, evn_ctx)
            set evn_frame to jq_eval.ev_pop(evn_ctx)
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
                    set evn_one to jq_eval.ev_index_value_ctx(evn_base_value, evn_index_value, evn_pos, evn_ctx)
                    if evn_one.ok is no then
                        give back evn_one
                    end
                    set evn_out to chain(evn_out, evn_one.values)
                end
            end
            give back jq_eval.ev_ok(evn_out)
        end
        if evn_kind is "slice" then
            jq_eval.ev_push(evn_ctx, {node: evn_node, input: evn_input, env: evn_env, depth: evn_depth, pos: evn_pos})
            set evn_base_res to jq_eval.ev_node(evn_node.base, evn_input, evn_env, evn_depth + 1, evn_ctx)
            set evn_frame to jq_eval.ev_pop(evn_ctx)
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
                jq_eval.ev_push(evn_ctx, {node: evn_node, input: evn_input, env: evn_env, depth: evn_depth, pos: evn_pos, base_res: evn_base_res})
                set evn_start_res to jq_eval.ev_node(evn_node.start, evn_input, evn_env, evn_depth + 1, evn_ctx)
                set evn_frame to jq_eval.ev_pop(evn_ctx)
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
                jq_eval.ev_push(evn_ctx, {node: evn_node, input: evn_input, env: evn_env, depth: evn_depth, pos: evn_pos, base_res: evn_base_res, start_vals: evn_start_vals})
                set evn_stop_res to jq_eval.ev_node(evn_node.stop, evn_input, evn_env, evn_depth + 1, evn_ctx)
                set evn_frame to jq_eval.ev_pop(evn_ctx)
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
            jq_eval.ev_push(evn_ctx, {node: evn_node, input: evn_input, env: evn_env, depth: evn_depth, pos: evn_pos})
            set evn_base_res to jq_eval.ev_node(evn_node.base, evn_input, evn_env, evn_depth + 1, evn_ctx)
            set evn_frame to jq_eval.ev_pop(evn_ctx)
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
                set evn_one to jq_eval.ev_iterate_value_ctx(evn_base_value, evn_pos, evn_ctx)
                if evn_one.ok is no then
                    give back evn_one
                end
                set evn_out to chain(evn_out, evn_one.values)
            end
            give back jq_eval.ev_ok(evn_out)
        end
        if evn_kind is "optional" then
            jq_eval.ev_push(evn_ctx, {pos: evn_pos})
            set evn_inner to jq_eval.ev_node(evn_node.expr, evn_input, evn_env, evn_depth + 1, evn_ctx)
            set evn_frame to jq_eval.ev_pop(evn_ctx)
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
                jq_eval.ev_push(evn_ctx, {node: evn_node, input: evn_input, env: evn_env, depth: evn_depth, pos: evn_pos, collected: evn_collected, i: evn_i})
                set evn_elem_res to jq_eval.ev_node(evn_node.elems[evn_i], evn_input, evn_env, evn_depth + 1, evn_ctx)
                set evn_frame to jq_eval.ev_pop(evn_ctx)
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
                    jq_eval.ev_push(evn_ctx, {node: evn_node, input: evn_input, env: evn_env, depth: evn_depth, pos: evn_pos, objects: evn_objects, i: evn_i, entry: evn_entry})
                    set evn_key_res to jq_eval.ev_node(evn_entry.key, evn_input, evn_env, evn_depth + 1, evn_ctx)
                    set evn_frame to jq_eval.ev_pop(evn_ctx)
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
                jq_eval.ev_push(evn_ctx, {node: evn_node, input: evn_input, env: evn_env, depth: evn_depth, pos: evn_pos, objects: evn_objects, i: evn_i, entry: evn_entry, keys: evn_keys})
                set evn_value_res to jq_eval.ev_node(evn_entry.value, evn_input, evn_env, evn_depth + 1, evn_ctx)
                set evn_frame to jq_eval.ev_pop(evn_ctx)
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
                            if length(evn_next_objects) >= EV_MAX_OBJECT_VARIANTS then
                                give back jq_eval.ev_err("object construction produced too many values", evn_pos)
                            end
                            set evn_set to jq_eval.ev_obj_set_checked_ctx(evn_obj, evn_key, evn_value, evn_ctx)
                            if evn_set.ok is no then
                                give back jq_eval.ev_err(evn_set.message, evn_pos)
                            end
                            set evn_next_objects to push(evn_next_objects, evn_set.value)
                        end
                    end
                end
                set evn_objects to evn_next_objects
                set evn_i to evn_i + 1
            end
            give back jq_eval.ev_ok(evn_objects)
        end
        if evn_kind is "pipe" then
            jq_eval.ev_push(evn_ctx, {node: evn_node, input: evn_input, env: evn_env, depth: evn_depth, pos: evn_pos})
            set evn_left_res to jq_eval.ev_node(evn_node.left, evn_input, evn_env, evn_depth + 1, evn_ctx)
            set evn_frame to jq_eval.ev_pop(evn_ctx)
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
                jq_eval.ev_push(evn_ctx, {node: evn_node, input: evn_input, env: evn_env, depth: evn_depth, pos: evn_pos, left_res: evn_left_res, out: evn_out, i: evn_i})
                set evn_right_res to jq_eval.ev_node(evn_node.right, evn_left_res.values[evn_i], evn_env, evn_depth + 1, evn_ctx)
                set evn_frame to jq_eval.ev_pop(evn_ctx)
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
            jq_eval.ev_push(evn_ctx, {node: evn_node, input: evn_input, env: evn_env, depth: evn_depth, pos: evn_pos})
            set evn_left_res to jq_eval.ev_node(evn_node.left, evn_input, evn_env, evn_depth + 1, evn_ctx)
            set evn_frame to jq_eval.ev_pop(evn_ctx)
            set evn_node to evn_frame.node
            set evn_input to evn_frame.input
            set evn_env to evn_frame.env
            set evn_depth to evn_frame.depth
            set evn_pos to evn_frame.pos
            if evn_left_res.ok is no then
                give back evn_left_res
            end
            jq_eval.ev_push(evn_ctx, {node: evn_node, input: evn_input, env: evn_env, depth: evn_depth, pos: evn_pos, left_res: evn_left_res})
            set evn_right_res to jq_eval.ev_node(evn_node.right, evn_input, evn_env, evn_depth + 1, evn_ctx)
            set evn_frame to jq_eval.ev_pop(evn_ctx)
            set evn_node to evn_frame.node
            set evn_input to evn_frame.input
            set evn_env to evn_frame.env
            set evn_depth to evn_frame.depth
            set evn_pos to evn_frame.pos
            set evn_left_res to evn_frame.left_res
            if evn_right_res.ok is no then
                give back evn_right_res
            end
            if length(evn_left_res.values) + length(evn_right_res.values) > EV_MAX_LIST_ITEMS then
                give back jq_eval.ev_err("result stream exceeds " + to_text(EV_MAX_LIST_ITEMS) + " values", evn_pos)
            end
            give back jq_eval.ev_ok(chain(evn_left_res.values, evn_right_res.values))
        end
        if evn_kind is "binary" then
            jq_eval.ev_push(evn_ctx, {node: evn_node, input: evn_input, env: evn_env, depth: evn_depth, pos: evn_pos})
            set evn_left_res to jq_eval.ev_node(evn_node.left, evn_input, evn_env, evn_depth + 1, evn_ctx)
            set evn_frame to jq_eval.ev_pop(evn_ctx)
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
                jq_eval.ev_push(evn_ctx, {node: evn_node, input: evn_input, env: evn_env, depth: evn_depth, pos: evn_pos, left_res: evn_left_res})
                set evn_right_res to jq_eval.ev_node(evn_node.right, evn_input, evn_env, evn_depth + 1, evn_ctx)
                set evn_frame to jq_eval.ev_pop(evn_ctx)
                set evn_node to evn_frame.node
                set evn_input to evn_frame.input
                set evn_env to evn_frame.env
                set evn_depth to evn_frame.depth
                set evn_pos to evn_frame.pos
                set evn_left_res to evn_frame.left_res
                give back evn_right_res
            end
            jq_eval.ev_push(evn_ctx, {node: evn_node, input: evn_input, env: evn_env, depth: evn_depth, pos: evn_pos, left_res: evn_left_res})
            set evn_right_res to jq_eval.ev_node(evn_node.right, evn_input, evn_env, evn_depth + 1, evn_ctx)
            set evn_frame to jq_eval.ev_pop(evn_ctx)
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
                    set evn_one to jq_eval.ev_binary_ctx(evn_node.op, evn_left_value, evn_right_value, evn_ctx)
                    if evn_one.ok is no then
                        give back jq_eval.ev_err(evn_one.message, evn_pos)
                    end
                    set evn_out to push(evn_out, evn_one.value)
                end
            end
            give back jq_eval.ev_ok(evn_out)
        end
        if evn_kind is "unary" then
            jq_eval.ev_push(evn_ctx, {node: evn_node, input: evn_input, env: evn_env, depth: evn_depth, pos: evn_pos})
            set evn_inner_res to jq_eval.ev_node(evn_node.expr, evn_input, evn_env, evn_depth + 1, evn_ctx)
            set evn_frame to jq_eval.ev_pop(evn_ctx)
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
            jq_eval.ev_push(evn_ctx, {node: evn_node, input: evn_input, env: evn_env, depth: evn_depth, pos: evn_pos})
            set evn_left_res to jq_eval.ev_node(evn_node.left, evn_input, evn_env, evn_depth + 1, evn_ctx)
            set evn_frame to jq_eval.ev_pop(evn_ctx)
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
                jq_eval.ev_push(evn_ctx, {node: evn_node, input: evn_input, env: evn_env, depth: evn_depth, pos: evn_pos, left_res: evn_left_res, out: evn_out, i: evn_i})
                set evn_body_res to jq_eval.ev_node(evn_node.body, evn_input, evn_env2, evn_depth + 1, evn_ctx)
                set evn_frame to jq_eval.ev_pop(evn_ctx)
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
            jq_eval.ev_push(evn_ctx, {node: evn_node, input: evn_input, env: evn_env, depth: evn_depth, pos: evn_pos})
            set evn_iter_res to jq_eval.ev_node(evn_node.iterable, evn_input, evn_env, evn_depth + 1, evn_ctx)
            set evn_frame to jq_eval.ev_pop(evn_ctx)
            set evn_node to evn_frame.node
            set evn_input to evn_frame.input
            set evn_env to evn_frame.env
            set evn_depth to evn_frame.depth
            set evn_pos to evn_frame.pos
            if evn_iter_res.ok is no then
                give back evn_iter_res
            end
            jq_eval.ev_push(evn_ctx, {node: evn_node, input: evn_input, env: evn_env, depth: evn_depth, pos: evn_pos, iter_res: evn_iter_res})
            set evn_init_res to jq_eval.ev_node(evn_node.init, evn_input, evn_env, evn_depth + 1, evn_ctx)
            set evn_frame to jq_eval.ev_pop(evn_ctx)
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
                jq_eval.ev_push(evn_ctx, {node: evn_node, input: evn_input, env: evn_env, depth: evn_depth, pos: evn_pos, iter_res: evn_iter_res, init_res: evn_init_res, state: evn_state, i: evn_i})
                set evn_update_res to jq_eval.ev_node(evn_node.update, evn_state, evn_env2, evn_depth + 1, evn_ctx)
                set evn_frame to jq_eval.ev_pop(evn_ctx)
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
            jq_eval.ev_push(evn_ctx, {node: evn_node, input: evn_input, env: evn_env, depth: evn_depth, pos: evn_pos})
            set evn_cond_res to jq_eval.ev_node(evn_node.branches[0].cond, evn_input, evn_env, evn_depth + 1, evn_ctx)
            set evn_frame to jq_eval.ev_pop(evn_ctx)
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
                jq_eval.ev_push(evn_ctx, {node: evn_node, input: evn_input, env: evn_env, depth: evn_depth, pos: evn_pos})
                set evn_branch_res to jq_eval.ev_node(evn_node.branches[0].body, evn_input, evn_env, evn_depth + 1, evn_ctx)
                set evn_frame to jq_eval.ev_pop(evn_ctx)
                set evn_node to evn_frame.node
                set evn_input to evn_frame.input
                set evn_env to evn_frame.env
                set evn_depth to evn_frame.depth
                set evn_pos to evn_frame.pos
                give back evn_branch_res
            end
            set evn_i to 1
            while evn_i < length(evn_node.branches)
                jq_eval.ev_push(evn_ctx, {node: evn_node, input: evn_input, env: evn_env, depth: evn_depth, pos: evn_pos, taken: evn_taken, i: evn_i})
                set evn_branch_cond to jq_eval.ev_node(evn_node.branches[evn_i].cond, evn_input, evn_env, evn_depth + 1, evn_ctx)
                set evn_frame to jq_eval.ev_pop(evn_ctx)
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
                    jq_eval.ev_push(evn_ctx, {node: evn_node, input: evn_input, env: evn_env, depth: evn_depth, pos: evn_pos})
                    set evn_branch_res to jq_eval.ev_node(evn_node.branches[evn_i].body, evn_input, evn_env, evn_depth + 1, evn_ctx)
                    set evn_frame to jq_eval.ev_pop(evn_ctx)
                    set evn_node to evn_frame.node
                    set evn_input to evn_frame.input
                    set evn_env to evn_frame.env
                    set evn_depth to evn_frame.depth
                    set evn_pos to evn_frame.pos
                    give back evn_branch_res
                end
                set evn_i to evn_i + 1
            end
            jq_eval.ev_push(evn_ctx, {node: evn_node, input: evn_input, env: evn_env, depth: evn_depth, pos: evn_pos})
            set evn_else_res to jq_eval.ev_node(evn_node.otherwise, evn_input, evn_env, evn_depth + 1, evn_ctx)
            set evn_frame to jq_eval.ev_pop(evn_ctx)
            give back evn_else_res
        end
        if evn_kind is "try" then
            jq_eval.ev_push(evn_ctx, {node: evn_node, input: evn_input, env: evn_env, depth: evn_depth, pos: evn_pos})
            set evn_body_res to jq_eval.ev_node(evn_node.body, evn_input, evn_env, evn_depth + 1, evn_ctx)
            set evn_frame to jq_eval.ev_pop(evn_ctx)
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
            jq_eval.ev_push(evn_ctx, {node: evn_node, input: evn_input, env: evn_env, depth: evn_depth, pos: evn_pos})
            set evn_handler_res to jq_eval.ev_node(evn_node.handler, evn_body_res.message, evn_env, evn_depth + 1, evn_ctx)
            set evn_frame to jq_eval.ev_pop(evn_ctx)
            give back evn_handler_res
        end
        if evn_kind is "call" then
            set evn_name to evn_node.name
            set evn_args to evn_node.args
            if length(evn_args) is 0 then
                give back jq_eval.ev_builtin_noarg(evn_name, evn_input, evn_pos, evn_ctx)
            end
            if evn_name is "map" then
                if not is_list(evn_input) then
                    give back jq_eval.ev_err("map needs an array", evn_pos)
                end
                set evn_map_charge to jq_eval.ev_item_charge(evn_ctx, length(evn_input))
                if evn_map_charge is not "" then
                    give back jq_eval.ev_err(evn_map_charge, evn_pos)
                end
                set evn_out to []
                set evn_i to 0
                while evn_i < length(evn_input)
                    jq_eval.ev_push(evn_ctx, {node: evn_node, input: evn_input, env: evn_env, depth: evn_depth, pos: evn_pos, out: evn_out, i: evn_i})
                    set evn_item_res to jq_eval.ev_node(evn_args[0], evn_input[evn_i], evn_env, evn_depth + 1, evn_ctx)
                    set evn_frame to jq_eval.ev_pop(evn_ctx)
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
                    set evn_mapv_charge to jq_eval.ev_item_charge(evn_ctx, length(evn_input))
                    if evn_mapv_charge is not "" then
                        give back jq_eval.ev_err(evn_mapv_charge, evn_pos)
                    end
                    set evn_out to []
                    set evn_i to 0
                    while evn_i < length(evn_input)
                        jq_eval.ev_push(evn_ctx, {node: evn_node, input: evn_input, env: evn_env, depth: evn_depth, pos: evn_pos, out: evn_out, i: evn_i})
                        set evn_item_res to jq_eval.ev_node(evn_args[0], evn_input[evn_i], evn_env, evn_depth + 1, evn_ctx)
                        set evn_frame to jq_eval.ev_pop(evn_ctx)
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
                    set evn_mapvr_charge to jq_eval.ev_item_charge(evn_ctx, length(keys(evn_input)))
                    if evn_mapvr_charge is not "" then
                        give back jq_eval.ev_err(evn_mapvr_charge, evn_pos)
                    end
                    set evn_out to {}
                    for each evn_key in keys(evn_input)
                        jq_eval.ev_push(evn_ctx, {node: evn_node, input: evn_input, env: evn_env, depth: evn_depth, pos: evn_pos, out: evn_out, key: evn_key})
                        set evn_item_res to jq_eval.ev_node(evn_args[0], collections.field(evn_input, evn_key), evn_env, evn_depth + 1, evn_ctx)
                        set evn_frame to jq_eval.ev_pop(evn_ctx)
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
                            set evn_map_set to jq_eval.ev_obj_set_checked_ctx(evn_out, evn_key, evn_item_res.values[0], evn_ctx)
                            if evn_map_set.ok is no then
                                give back jq_eval.ev_err(evn_map_set.message, evn_pos)
                            end
                            set evn_out to evn_map_set.value
                        end
                    end
                    give back jq_eval.ev_ok([evn_out])
                end
                give back jq_eval.ev_err("map_values needs an array or object", evn_pos)
            end
            if evn_name is "select" then
                jq_eval.ev_push(evn_ctx, {node: evn_node, input: evn_input, env: evn_env, depth: evn_depth, pos: evn_pos})
                set evn_cond_res to jq_eval.ev_node(evn_args[0], evn_input, evn_env, evn_depth + 1, evn_ctx)
                set evn_frame to jq_eval.ev_pop(evn_ctx)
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
                    jq_eval.ev_push(evn_ctx, {node: evn_node, input: evn_input, env: evn_env, depth: evn_depth, pos: evn_pos, numbers: evn_numbers, i: evn_i})
                    set evn_arg_res to jq_eval.ev_node(evn_args[evn_i], evn_input, evn_env, evn_depth + 1, evn_ctx)
                    set evn_frame to jq_eval.ev_pop(evn_ctx)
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
                    if evn_guard > EV_MAX_LIST_ITEMS then
                        give back jq_eval.ev_err("range exceeded the maximum output count", evn_pos)
                    end
                    if jq_eval.ev_charge(evn_ctx, 1) is no then
                        give back jq_eval.ev_err("filter exceeded the maximum step count", evn_pos)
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
                set evn_sb_charge to jq_eval.ev_item_charge(evn_ctx, length(evn_input))
                if evn_sb_charge is not "" then
                    give back jq_eval.ev_err(evn_sb_charge, evn_pos)
                end
                set evn_pairs to []
                set evn_i to 0
                while evn_i < length(evn_input)
                    jq_eval.ev_push(evn_ctx, {node: evn_node, input: evn_input, env: evn_env, depth: evn_depth, pos: evn_pos, pairs: evn_pairs, i: evn_i})
                    set evn_key_res to jq_eval.ev_node(evn_args[0], evn_input[evn_i], evn_env, evn_depth + 1, evn_ctx)
                    set evn_frame to jq_eval.ev_pop(evn_ctx)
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
                set evn_pairs_sorted to jq_eval.ev_sort_pairs_budget(evn_pairs, evn_ctx)
                if evn_pairs_sorted.ok is no then
                    give back jq_eval.ev_err(evn_pairs_sorted.message, evn_pos)
                end
                set evn_pairs to evn_pairs_sorted.values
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
                set evn_ub_charge to jq_eval.ev_item_charge(evn_ctx, length(evn_input))
                if evn_ub_charge is not "" then
                    give back jq_eval.ev_err(evn_ub_charge, evn_pos)
                end
                set evn_pairs to []
                set evn_i to 0
                while evn_i < length(evn_input)
                    jq_eval.ev_push(evn_ctx, {node: evn_node, input: evn_input, env: evn_env, depth: evn_depth, pos: evn_pos, pairs: evn_pairs, i: evn_i})
                    set evn_key_res to jq_eval.ev_node(evn_args[0], evn_input[evn_i], evn_env, evn_depth + 1, evn_ctx)
                    set evn_frame to jq_eval.ev_pop(evn_ctx)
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
                set evn_pairs_sorted to jq_eval.ev_sort_pairs_budget(evn_pairs, evn_ctx)
                if evn_pairs_sorted.ok is no then
                    give back jq_eval.ev_err(evn_pairs_sorted.message, evn_pos)
                end
                set evn_pairs to evn_pairs_sorted.values
                set evn_out to []
                set evn_last to nothing
                set evn_have_last to no
                for each evn_pair in evn_pairs
                    set evn_same_key to no
                    if evn_have_last is yes then
                        set evn_eq to jq_eval.ev_equal_checked(evn_pair.key, evn_last, evn_ctx, 0)
                        if evn_eq.ok is no then
                            give back jq_eval.ev_err(evn_eq.message, evn_pos)
                        end
                        set evn_same_key to evn_eq.equal
                    end
                    if evn_have_last is no or evn_same_key is no then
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
                set evn_gb_charge to jq_eval.ev_item_charge(evn_ctx, length(evn_input))
                if evn_gb_charge is not "" then
                    give back jq_eval.ev_err(evn_gb_charge, evn_pos)
                end
                set evn_group_pairs to []
                set evn_i to 0
                while evn_i < length(evn_input)
                    jq_eval.ev_push(evn_ctx, {node: evn_node, input: evn_input, env: evn_env, depth: evn_depth, pos: evn_pos, group_pairs: evn_group_pairs, i: evn_i})
                    set evn_group_key_res to jq_eval.ev_node(evn_args[0], evn_input[evn_i], evn_env, evn_depth + 1, evn_ctx)
                    set evn_frame to jq_eval.ev_pop(evn_ctx)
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
                set evn_group_pairs_sorted to jq_eval.ev_sort_pairs_budget(evn_group_pairs, evn_ctx)
                if evn_group_pairs_sorted.ok is no then
                    give back jq_eval.ev_err(evn_group_pairs_sorted.message, evn_pos)
                end
                set evn_group_pairs to evn_group_pairs_sorted.values
                set evn_groups to []
                set evn_group_current to []
                set evn_group_last to nothing
                set evn_group_have to no
                for each evn_group_pair in evn_group_pairs
                    set evn_group_same to no
                    if evn_group_have is yes then
                        set evn_group_eq to jq_eval.ev_equal_checked(evn_group_pair.key, evn_group_last, evn_ctx, 0)
                        if evn_group_eq.ok is no then
                            give back jq_eval.ev_err(evn_group_eq.message, evn_pos)
                        end
                        set evn_group_same to evn_group_eq.equal
                    end
                    if evn_group_have is no or evn_group_same is no then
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
                set evn_we_charge to jq_eval.ev_item_charge(evn_ctx, length(keys(evn_input)))
                if evn_we_charge is not "" then
                    give back jq_eval.ev_err(evn_we_charge, evn_pos)
                end
                set evn_entries_res to jq_eval.ev_entries(evn_input, evn_ctx)
                if evn_entries_res.ok is no then
                    give back jq_eval.ev_err(evn_entries_res.message, evn_pos)
                end
                set evn_entries to evn_entries_res.entries
                set evn_out_entries to []
                set evn_i to 0
                while evn_i < length(evn_entries)
                    jq_eval.ev_push(evn_ctx, {node: evn_node, input: evn_input, env: evn_env, depth: evn_depth, pos: evn_pos, entries: evn_entries, out_entries: evn_out_entries, i: evn_i})
                    set evn_entry_res to jq_eval.ev_node(evn_args[0], evn_entries[evn_i], evn_env, evn_depth + 1, evn_ctx)
                    set evn_frame to jq_eval.ev_pop(evn_ctx)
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
                    if length(evn_out_entries) + length(evn_entry_res.values) > EV_MAX_LIST_ITEMS then
                        give back jq_eval.ev_err("with_entries result exceeds " + to_text(EV_MAX_LIST_ITEMS) + " entries", evn_pos)
                    end
                    set evn_out_entries to chain(evn_out_entries, evn_entry_res.values)
                    set evn_i to evn_i + 1
                end
                set evn_entries_result to jq_eval.ev_from_entries(evn_out_entries, evn_ctx)
                if evn_entries_result.ok is no then
                    give back jq_eval.ev_err(evn_entries_result.message, evn_pos)
                end
                give back jq_eval.ev_ok([evn_entries_result.value])
            end
            if evn_name is "any" or evn_name is "all" then
                set evn_values to []
                if is_list(evn_input) then
                    set evn_any_charge to jq_eval.ev_item_charge(evn_ctx, length(evn_input))
                    if evn_any_charge is not "" then
                        give back jq_eval.ev_err(evn_any_charge, evn_pos)
                    end
                    set evn_values to evn_input
                else
                    set evn_values to [evn_input]
                end
                set evn_out_values to []
                set evn_i to 0
                while evn_i < length(evn_values)
                    jq_eval.ev_push(evn_ctx, {node: evn_node, input: evn_input, env: evn_env, depth: evn_depth, pos: evn_pos, values: evn_values, out_values: evn_out_values, i: evn_i})
                    set evn_item_res to jq_eval.ev_node(evn_args[0], evn_values[evn_i], evn_env, evn_depth + 1, evn_ctx)
                    set evn_frame to jq_eval.ev_pop(evn_ctx)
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
                jq_eval.ev_push(evn_ctx, {node: evn_node, input: evn_input, env: evn_env, depth: evn_depth, pos: evn_pos})
                set evn_n_res to jq_eval.ev_node(evn_args[0], evn_input, evn_env, evn_depth + 1, evn_ctx)
                set evn_frame to jq_eval.ev_pop(evn_ctx)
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
                if length(evn_n_res.values) > 0 then
                    if is_number(evn_n_res.values[0]) then
                        set evn_n to evn_n_res.values[0]
                    end
                end
                jq_eval.ev_push(evn_ctx, {node: evn_node, input: evn_input, env: evn_env, depth: evn_depth, pos: evn_pos, n: evn_n})
                set evn_filter_res to jq_eval.ev_node(evn_args[1], evn_input, evn_env, evn_depth + 1, evn_ctx)
                set evn_frame to jq_eval.ev_pop(evn_ctx)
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
                set evn_ls_charge to jq_eval.ev_item_charge(evn_ctx, length(evn_filter_res.values))
                if evn_ls_charge is not "" then
                    give back jq_eval.ev_err(evn_ls_charge, evn_pos)
                end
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
            jq_eval.ev_push(evn_ctx, {node: evn_node, input: evn_input, env: evn_env, depth: evn_depth, pos: evn_pos})
            set evn_arg_res to jq_eval.ev_node(evn_args[0], evn_input, evn_env, evn_depth + 1, evn_ctx)
            set evn_frame to jq_eval.ev_pop(evn_ctx)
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
            give back jq_eval.ev_builtin_arg(evn_name, evn_arg_res.values[0], evn_input, evn_pos, evn_ctx)
        end
        give back jq_eval.ev_err("unknown AST node '" + evn_kind + "'", evn_pos)
    end
    to evaluate(evl_ast, evl_input)
        import jq_eval
        import jq_core
        set evl_input_finite to jq_core.jq_finite_error(evl_input)
        if evl_input_finite is not "" then
            give back {ok: no, values: [], message: evl_input_finite, offset: 0}
        end
        set evl_ctx to jq_eval.ev_pool_acquire()
        try
            jq_eval.ev_ctx_reset(evl_ctx)
            set evl_result to nothing
            try
                set evl_result to jq_eval.ev_node(evl_ast, evl_input, [], 0, evl_ctx)
            catch error of Error evl_problem
                give back {ok: no, values: [], message: jq_core.jq_clean_problem(evl_problem.message), offset: 0}
            end
            if is_record(evl_result) and evl_result.ok is yes then
                set evl_out_finite to jq_core.jq_finite_error(evl_result.values)
                if evl_out_finite is not "" then
                    give back {ok: no, values: [], message: evl_out_finite, offset: 0}
                end
            end
            give back evl_result
        finally
            jq_eval.ev_pool_release(evl_ctx)
        end
    end
    export all
end
