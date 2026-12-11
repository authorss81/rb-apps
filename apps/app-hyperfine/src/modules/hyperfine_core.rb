// app-hyperfine: statistical command benchmark planning and analysis.
//
// Redblue exposes no shell or process-execution API, so live command timing is
// reported as [BLOCKED_BY_CORE]. The planner, parameter sweeps, replay reader,
// statistics, and JSON/CSV/Markdown exporters are complete and deterministic.
// Measurements can be replayed from JSON or labelled duration lines, which
// keeps the statistical engine fully testable without invoking a shell.
import hyperfine_store
module Hyperfine
    constant APP_NAME to "app-hyperfine"
    constant APP_VERSION to "0.1.0"
    constant DEFAULT_RUNS to 10
    constant DEFAULT_WARMUP to 3
    constant MAX_PARAMETER_VALUES to 10000
    constant MAX_REPLAY_BYTES to 16777216
    constant ADAPTIVE_THRESHOLD to 0.02
    constant TABLE_WIDTH to 100
    constant STORE_HISTORY_LIMIT to 200
    // ---- small scalar helpers ------------------------------------------------
    to text_or(hto_value, hto_fallback)
        if is_text(hto_value) then
            give back hto_value
        end
        give back hto_fallback
    end
    to number_or(hno_value, hno_fallback)
        if is_number(hno_value) then
            give back hno_value
        end
        if not is_text(hno_value) then
            give back hno_fallback
        end
        set hno_text to text.trim(hno_value)
        if regex.is_match(hno_text, "^[+-]?[0-9]+(\\.[0-9]+)?$") is no then
            give back hno_fallback
        end
        try
            give back to_number(hno_text)
        catch error of Error hno_problem
            give back hno_fallback
        end
    end
    to integer_or(hio_value, hio_fallback)
        set hio_number to number_or(hio_value, nothing)
        if hio_number is nothing then
            give back hio_fallback
        end
        give back math.floor(hio_number)
    end
    to is_numeric_text(hin_value)
        if not is_text(hin_value) then
            give back no
        end
        give back regex.is_match(text.trim(hin_value), "^[+-]?[0-9]+(\\.[0-9]+)?$")
    end
    to is_integer_text(hit_value)
        if not is_text(hit_value) then
            give back no
        end
        give back regex.is_match(text.trim(hit_value), "^[+-]?[0-9]+$")
    end
    to parse_integer_option(pio_text, pio_fallback, pio_errors, pio_label)
        if is_integer_text(pio_text) is no then
            give back {value: pio_fallback, errors: push(pio_errors, pio_label + " needs an integer")}
        end
        give back {value: integer_or(pio_text, pio_fallback), errors: pio_errors}
    end
    to parse_number_option(pno_text, pno_fallback, pno_errors, pno_label)
        if is_numeric_text(pno_text) is no then
            give back {value: pno_fallback, errors: push(pno_errors, pno_label + " needs a number")}
        end
        give back {value: number_or(pno_text, pno_fallback), errors: pno_errors}
    end
    to round_to(hrt_value, hrt_places)
        set hrt_factor to math.pow(10, hrt_places)
        give back math.round(hrt_value * hrt_factor) / hrt_factor
    end
    to format_number(hfn_value, hfn_places)
        if not is_number(hfn_value) then
            give back "0"
        end
        set hfn_rounded to round_to(hfn_value, hfn_places)
        give back to_text(hfn_rounded)
    end
    to format_duration(hfd_seconds)
        if not is_number(hfd_seconds) then
            give back "0 s"
        end
        set hfd_value to hfd_seconds
        set hfd_sign to ""
        if hfd_value < 0 then
            set hfd_sign to "-"
            set hfd_value to abs(hfd_value)
        end
        if hfd_value >= 1 then
            give back hfd_sign + format_number(hfd_value, 3) + " s"
        end
        if hfd_value >= 0.001 then
            give back hfd_sign + format_number(hfd_value * 1000, 3) + " ms"
        end
        if hfd_value >= 0.000001 then
            give back hfd_sign + format_number(hfd_value * 1000000, 3) + " us"
        end
        give back hfd_sign + format_number(hfd_value * 1000000000, 3) + " ns"
    end
    to repeat_text(hrp_value, hrp_count)
        set hrp_result to ""
        set hrp_index to 0
        while hrp_index < hrp_count
            set hrp_result to hrp_result + hrp_value
            set hrp_index to hrp_index + 1
        end
        give back hrp_result
    end
    to pad_right(hpr_value, hpr_width)
        if hpr_width <= 0 then
            give back ""
        end
        if length(hpr_value) > hpr_width then
            give back text.slice(hpr_value, 0, hpr_width)
        end
        give back text.pad(hpr_value, hpr_width, " ")
    end
    to pad_left(hpl_value, hpl_width)
        if hpl_width <= 0 then
            give back ""
        end
        set hpl_shortened to hpl_value
        if length(hpl_value) > hpl_width then
            set hpl_shortened to text.slice(hpl_value, 0, hpl_width)
        end
        give back text.align(hpl_shortened, hpl_width, "right")
    end
    to split_list(hsl_value)
        set hsl_result to []
        for each hsl_part in text.split(hsl_value, ",")
            set hsl_clean to text.trim(hsl_part)
            if hsl_clean is not "" and contains(hsl_result, hsl_clean) is no then
                set hsl_result to push(hsl_result, hsl_clean)
            end
        end
        give back hsl_result
    end
    to append_unique(hau_values, hau_value)
        if contains(hau_values, hau_value) is yes then
            give back hau_values
        end
        give back push(hau_values, hau_value)
    end
    to record_field(rec_value, rec_key)
        if is_record(rec_value) is no then
            give back nothing
        end
        for each rec_name in keys(rec_value)
            if rec_name is rec_key then
                give back collections.field(rec_value, rec_key)
            end
        end
        give back nothing
    end
    to record_has(rec_value, rec_key)
        if is_record(rec_value) is no then
            give back no
        end
        for each rec_name in keys(rec_value)
            if rec_name is rec_key then
                give back yes
            end
        end
        give back no
    end
    to measurement_value(mev_value, mev_duration)
        if is_record(mev_value) is yes then
            if record_has(mev_value, "ok") is yes then
                give back mev_value
            end
            if record_has(mev_value, "exit_code") is yes then
                give back mev_value
            end
            if record_has(mev_value, "stdout") is yes then
                give back mev_value
            end
            if record_has(mev_value, "stderr") is yes then
                give back mev_value
            end
        end
        give back mev_duration
    end
    // ---- immutable map helpers ----------------------------------------------
    to map_new()
        give back {entries: []}
    end
    to map_put(hmp_map, hmp_key, hmp_value)
        set hmp_entries to []
        set hmp_found to no
        for each hmp_pair in hmp_map.entries
            if hmp_pair[0] is hmp_key then
                if hmp_found is no then
                    set hmp_entries to push(hmp_entries, [hmp_key, hmp_value])
                    set hmp_found to yes
                end
            else
                set hmp_entries to push(hmp_entries, hmp_pair)
            end
        end
        if hmp_found is no then
            set hmp_entries to push(hmp_entries, [hmp_key, hmp_value])
        end
        set hmp_map.entries to hmp_entries
        give back hmp_map
    end
    to map_get(hmg_map, hmg_key)
        for each hmg_pair in hmg_map.entries
            if hmg_pair[0] is hmg_key then
                give back hmg_pair[1]
            end
        end
        give back nothing
    end
    to map_has(hmh_map, hmh_key)
        for each hmh_pair in hmh_map.entries
            if hmh_pair[0] is hmh_key then
                give back yes
            end
        end
        give back no
    end
    to map_keys(hmk_map)
        set hmk_result to []
        for each hmk_pair in hmk_map.entries
            set hmk_result to push(hmk_result, hmk_pair[0])
        end
        give back hmk_result
    end
    // ---- parameter pair helpers ---------------------------------------------
    to pair_has(hph_pairs, hph_name)
        for each hph_pair in hph_pairs
            if hph_pair.name is hph_name then
                give back yes
            end
        end
        give back no
    end
    to pair_get(hpg_pairs, hpg_name)
        for each hpg_pair in hpg_pairs
            if hpg_pair.name is hpg_name then
                give back hpg_pair.value
            end
        end
        give back ""
    end
    to pair_names(hpn_pairs)
        set hpn_result to []
        for each hpn_pair in hpn_pairs
            set hpn_result to push(hpn_result, hpn_pair.name)
        end
        give back hpn_result
    end
    to pair_text(hpt_pairs)
        set hpt_parts to []
        for each hpt_pair in hpt_pairs
            set hpt_parts to push(hpt_parts, hpt_pair.name + "=" + hpt_pair.value)
        end
        give back text.join(hpt_parts, ", ")
    end
    to params_record(hprc_pairs, hprc_names)
        if length(hprc_names) is 0 then
            give back {}
        end
        set hprc_values to []
        for each hprc_name in hprc_names
            set hprc_values to push(hprc_values, pair_get(hprc_pairs, hprc_name))
        end
        give back collections.namedtuple(hprc_names, hprc_values)
    end
    to params_json(hpj_pairs, hpj_names)
        if length(hpj_names) is 0 then
            give back {}
        end
        set hpj_values to []
        for each hpj_name in hpj_names
            set hpj_values to push(hpj_values, pair_get(hpj_pairs, hpj_name))
        end
        give back collections.namedtuple(hpj_names, hpj_values)
    end
    to param_suffix(hps_name, hps_pairs)
        if length(hps_pairs) is 0 then
            give back hps_name
        end
        give back hps_name + " [" + pair_text(hps_pairs) + "]"
    end
    to expand_command(hec_template, hec_pairs)
        set hec_result to ""
        set hec_index to 0
        set hec_length to length(hec_template)
        while hec_index < hec_length
            set hec_char to text.slice(hec_template, hec_index, 1)
            set hec_next to ""
            if hec_index + 1 < hec_length then
                set hec_next to text.slice(hec_template, hec_index + 1, 1)
            end
            if hec_char is "{" and hec_next is "{" then
                set hec_result to hec_result + "{"
                set hec_index to hec_index + 2
            else if hec_char is "}" and hec_next is "}" then
                set hec_result to hec_result + "}"
                set hec_index to hec_index + 2
            else if hec_char is "{" then
                set hec_rest to text.slice(hec_template, hec_index + 1, hec_length - hec_index - 1)
                set hec_close to text.index_of(hec_rest, "}")
                if hec_close is nothing then
                    set hec_result to hec_result + hec_char
                    set hec_index to hec_index + 1
                else
                    set hec_name to text.slice(hec_rest, 0, hec_close)
                    set hec_end to hec_index + 1 + hec_close
                    if pair_has(hec_pairs, hec_name) is yes then
                        set hec_result to hec_result + pair_get(hec_pairs, hec_name)
                    else
                        set hec_result to hec_result + text.slice(hec_template, hec_index, hec_end - hec_index + 1)
                    end
                    set hec_index to hec_end + 1
                end
            else
                set hec_result to hec_result + hec_char
                set hec_index to hec_index + 1
            end
        end
        give back hec_result
    end
    // ---- parameter definition and sweep expansion ---------------------------
    to parameter_name_valid(hpv_name)
        if not is_text(hpv_name) then
            give back no
        end
        give back regex.is_match(hpv_name, "^[A-Za-z_][A-Za-z0-9_]*$")
    end
    to parameter_list(hpls_name, hpls_values)
        give back {name: hpls_name, kind: "list", values: hpls_values, start: nothing, finish: nothing, step: nothing}
    end
    to parameter_scan(hpsc_name, hpsc_from, hpsc_to, hpsc_step)
        give back {name: hpsc_name, kind: "scan", values: [], start: hpsc_from, finish: hpsc_to, step: hpsc_step}
    end
    to decimal_places(hdp_value)
        if not is_number(hdp_value) then
            give back 0
        end
        set hdp_text to to_text(abs(hdp_value))
        set hdp_dot to text.index_of(hdp_text, ".")
        if hdp_dot is nothing then
            give back 0
        end
        set hdp_count to length(hdp_text) - hdp_dot - 1
        if hdp_count > 12 then
            give back 12
        end
        give back hdp_count
    end
    to max_decimal_places(hmd_values)
        set hmd_result to 0
        for each hmd_value in hmd_values
            set hmd_places to decimal_places(hmd_value)
            if hmd_places > hmd_result then
                set hmd_result to hmd_places
            end
        end
        give back hmd_result
    end
    to parameter_format(hpf_value, hpf_places)
        give back format_number(hpf_value, hpf_places)
    end
    to scan_values(hsv_from, hsv_to, hsv_step, hsv_default_step)
        set hsv_from_text to text_or(hsv_from, "")
        set hsv_to_text to text_or(hsv_to, "")
        if is_numeric_text(hsv_from_text) is no or is_numeric_text(hsv_to_text) is no then
            give back {ok: no, values: [], message: "parameter scan bounds must be numbers"}
        end
        set hsv_from_number to to_number(text.trim(hsv_from_text))
        set hsv_to_number to to_number(text.trim(hsv_to_text))
        set hsv_step_value to hsv_step
        if hsv_step_value is nothing then
            set hsv_step_value to hsv_default_step
        end
        if hsv_step_value is nothing then
            set hsv_step_value to 1
        end
        if is_text(hsv_step_value) then
            if is_numeric_text(hsv_step_value) is no then
                give back {ok: no, values: [], message: "parameter step must be a number"}
            end
            set hsv_step_value to to_number(text.trim(hsv_step_value))
        end
        if not is_number(hsv_step_value) then
            give back {ok: no, values: [], message: "parameter step must be a number"}
        end
        if hsv_step_value is 0 then
            give back {ok: no, values: [], message: "parameter step cannot be zero"}
        end
        set hsv_step_size to abs(hsv_step_value)
        set hsv_ascending to yes
        if hsv_to_number < hsv_from_number then
            set hsv_ascending to no
        end
        set hsv_places to max_decimal_places([hsv_from_number, hsv_to_number, hsv_step_size])
        set hsv_tolerance to hsv_step_size * 0.000000001 + 0.000000000001
        set hsv_values to []
        set hsv_current to hsv_from_number
        set hsv_guard to 0
        set hsv_done to no
        set hsv_overflow to no
        while hsv_done is no
            if hsv_ascending is yes then
                if hsv_current > hsv_to_number + hsv_tolerance then
                    set hsv_done to yes
                else
                    if hsv_guard >= MAX_PARAMETER_VALUES then
                        set hsv_overflow to yes
                        set hsv_done to yes
                    else
                        set hsv_values to push(hsv_values, parameter_format(hsv_current, hsv_places))
                        set hsv_current to hsv_current + hsv_step_size
                        set hsv_guard to hsv_guard + 1
                    end
                end
            else
                if hsv_current < hsv_to_number - hsv_tolerance then
                    set hsv_done to yes
                else
                    if hsv_guard >= MAX_PARAMETER_VALUES then
                        set hsv_overflow to yes
                        set hsv_done to yes
                    else
                        set hsv_values to push(hsv_values, parameter_format(hsv_current, hsv_places))
                        set hsv_current to hsv_current - hsv_step_size
                        set hsv_guard to hsv_guard + 1
                    end
                end
            end
        end
        if hsv_overflow is yes then
            give back {ok: no, values: [], message: "parameter scan produces more than " + to_text(MAX_PARAMETER_VALUES) + " values"}
        end
        give back {ok: yes, values: hsv_values, message: ""}
    end
    to parameter_values(hpv_spec, hpv_default_step)
        if hpv_spec.kind is "list" then
            if length(hpv_spec.values) is 0 then
                give back {ok: no, values: [], message: "parameter list for " + hpv_spec.name + " is empty"}
            end
            give back {ok: yes, values: hpv_spec.values, message: ""}
        end
        give back scan_values(hpv_spec.start, hpv_spec.finish, hpv_spec.step, hpv_default_step)
    end
    to expand_parameters(hep_specs, hep_default_step)
        set hep_combos to [[]]
        set hep_names to []
        for each hep_spec in hep_specs
            set hep_resolved to parameter_values(hep_spec, hep_default_step)
            if hep_resolved.ok is no then
                give back {ok: no, combos: [], names: [], message: hep_resolved.message}
            end
            set hep_names to push(hep_names, hep_spec.name)
            set hep_next to []
            for each hep_combo in hep_combos
                for each hep_value in hep_resolved.values
                    set hep_pairs to hep_combo
                    set hep_pairs to push(hep_pairs, {name: hep_spec.name, value: hep_value})
                    set hep_next to push(hep_next, hep_pairs)
                end
            end
            set hep_combos to hep_next
            if length(hep_combos) > MAX_PARAMETER_VALUES then
                give back {ok: no, combos: [], names: [], message: "parameter sweep produces more than " + to_text(MAX_PARAMETER_VALUES) + " combinations"}
            end
        end
        if length(hep_specs) is 0 then
            give back {ok: yes, combos: [[]], names: [], message: ""}
        end
        give back {ok: yes, combos: hep_combos, names: hep_names, message: ""}
    end
    // ---- command specification construction ---------------------------------
    to command_text(hct_record)
        if is_text(hct_record) then
            give back hct_record
        end
        if is_record(hct_record) then
            give back text_or(record_field(hct_record, "command"), "")
        end
        give back ""
    end
    to command_name(hcn_record)
        if is_text(hcn_record) then
            give back hcn_record
        end
        if is_record(hcn_record) then
            set hcn_name to record_field(hcn_record, "name")
            if is_text(hcn_name) and hcn_name is not "" then
                give back hcn_name
            end
            give back command_text(hcn_record)
        end
        give back ""
    end
    to build_specs(hbs_options)
        set hbs_expanded to expand_parameters(hbs_options.parameters, hbs_options.parameter_step)
        if hbs_expanded.ok is no then
            give back {ok: no, specs: [], names: [], message: hbs_expanded.message}
        end
        set hbs_specs to []
        for each hbs_command in hbs_options.commands
            set hbs_command_text to command_text(hbs_command)
            set hbs_command_name to command_name(hbs_command)
            for each hbs_pairs in hbs_expanded.combos
                set hbs_expanded_command to expand_command(hbs_command_text, hbs_pairs)
                set hbs_expanded_name to expand_command(hbs_command_name, hbs_pairs)
                set hbs_full_name to param_suffix(hbs_expanded_name, hbs_pairs)
                set hbs_specs to push(hbs_specs, {name: hbs_full_name, base_name: hbs_expanded_name, command: hbs_expanded_command, params: params_record(hbs_pairs, hbs_expanded.names), param_pairs: hbs_pairs, parameter_names: hbs_expanded.names})
            end
        end
        give back {ok: yes, specs: hbs_specs, names: hbs_expanded.names, message: ""}
    end
    // ---- statistics ----------------------------------------------------------
    to sum_values(hsv_values)
        set hsv_total to 0
        for each hsv_value in hsv_values
            set hsv_total to hsv_total + hsv_value
        end
        give back hsv_total
    end
    to min_value(hmv_values)
        if length(hmv_values) is 0 then
            give back 0
        end
        set hmv_result to hmv_values[0]
        for each hmv_value in hmv_values
            if hmv_value < hmv_result then
                set hmv_result to hmv_value
            end
        end
        give back hmv_result
    end
    to max_value(hxv_values)
        if length(hxv_values) is 0 then
            give back 0
        end
        set hxv_result to hxv_values[0]
        for each hxv_value in hxv_values
            if hxv_value > hxv_result then
                set hxv_result to hxv_value
            end
        end
        give back hxv_result
    end
    to mean_value(hme_values)
        if length(hme_values) is 0 then
            give back 0
        end
        give back sum_values(hme_values) / length(hme_values)
    end
    to median_value(hmd_values)
        if length(hmd_values) is 0 then
            give back 0
        end
        set hmd_sorted to sort(hmd_values)
        set hmd_count to length(hmd_sorted)
        set hmd_middle to math.floor(hmd_count / 2)
        if hmd_count % 2 is 1 then
            give back hmd_sorted[hmd_middle]
        end
        give back (hmd_sorted[hmd_middle - 1] + hmd_sorted[hmd_middle]) / 2
    end
    to variance_value(hva_values)
        if length(hva_values) is 0 then
            give back 0
        end
        set hva_average to mean_value(hva_values)
        set hva_total to 0
        for each hva_value in hva_values
            set hva_delta to hva_value - hva_average
            set hva_total to hva_total + hva_delta * hva_delta
        end
        give back hva_total / length(hva_values)
    end
    to sample_variance_value(hsv2_values)
        if length(hsv2_values) < 2 then
            give back 0
        end
        set hsv2_average to mean_value(hsv2_values)
        set hsv2_total to 0
        for each hsv2_value in hsv2_values
            set hsv2_delta to hsv2_value - hsv2_average
            set hsv2_total to hsv2_total + hsv2_delta * hsv2_delta
        end
        give back hsv2_total / (length(hsv2_values) - 1)
    end
    to stddev_value(hsd_values)
        give back math.sqrt(variance_value(hsd_values))
    end
    to percentile_value(hpc_values, hpc_percent)
        if length(hpc_values) is 0 then
            give back 0
        end
        set hpc_p to hpc_percent
        if hpc_p < 0 then
            set hpc_p to 0
        end
        if hpc_p > 100 then
            set hpc_p to 100
        end
        set hpc_sorted to sort(hpc_values)
        set hpc_rank to hpc_p / 100 * (length(hpc_sorted) - 1)
        set hpc_lower to math.floor(hpc_rank)
        set hpc_upper to math.ceil(hpc_rank)
        if hpc_lower is hpc_upper then
            give back hpc_sorted[hpc_lower]
        end
        set hpc_fraction to hpc_rank - hpc_lower
        give back hpc_sorted[hpc_lower] * (1 - hpc_fraction) + hpc_sorted[hpc_upper] * hpc_fraction
    end
    to mad_value(hmd2_values)
        if length(hmd2_values) is 0 then
            give back 0
        end
        set hmd2_center to median_value(hmd2_values)
        set hmd2_deviations to []
        for each hmd2_value in hmd2_values
            set hmd2_deviations to push(hmd2_deviations, abs(hmd2_value - hmd2_center))
        end
        give back median_value(hmd2_deviations)
    end
    to summarize_times(hst_times)
        set hst_count to length(hst_times)
        if hst_count is 0 then
            give back {ok: no, count: 0, sum: 0, min: 0, max: 0, mean: 0, median: 0, variance: 0, stddev: 0, mad: 0, p50: 0, p90: 0, p95: 0, p99: 0, relative_stddev: 0}
        end
        set hst_mean to mean_value(hst_times)
        set hst_stddev to stddev_value(hst_times)
        set hst_relative to 0
        if hst_mean is not 0 then
            set hst_relative to hst_stddev / hst_mean
        end
        give back {ok: yes, count: hst_count, sum: sum_values(hst_times), min: min_value(hst_times), max: max_value(hst_times), mean: hst_mean, median: median_value(hst_times), variance: variance_value(hst_times), stddev: hst_stddev, mad: mad_value(hst_times), p50: percentile_value(hst_times, 50), p90: percentile_value(hst_times, 90), p95: percentile_value(hst_times, 95), p99: percentile_value(hst_times, 99), relative_stddev: hst_relative}
    end
    // ---- replay measurement source ------------------------------------------
    to measurement_source(hms_flat, hms_by_name)
        give back {flat: hms_flat, by_name: hms_by_name, flat_index: 0, indexes: map_new(), used: 0}
    end
    to value_duration(hvd_value)
        if is_number(hvd_value) then
            give back hvd_value
        end
        if is_record(hvd_value) then
            for each hvd_field in ["duration", "time", "seconds", "mean"]
                set hvd_candidate to record_field(hvd_value, hvd_field)
                if is_number(hvd_candidate) then
                    give back hvd_candidate
                end
            end
        end
        give back nothing
    end
    to to_measurement(htm_value, htm_key)
        if is_number(htm_value) then
            if htm_value < 0 then
                give back {ok: no, duration: 0, exit_code: 1, stdout: "", stderr: "negative duration", key: htm_key}
            end
            give back {ok: yes, duration: htm_value, exit_code: 0, stdout: "", stderr: "", key: htm_key}
        end
        if not is_record(htm_value) then
            give back nothing
        end
        set htm_duration to value_duration(htm_value)
        if htm_duration is nothing then
            give back nothing
        end
        set htm_ok to yes
        set htm_ok_field to record_field(htm_value, "ok")
        if htm_ok_field is no then
            set htm_ok to no
        end
        set htm_exit to record_field(htm_value, "exit_code")
        if not is_number(htm_exit) then
            set htm_exit to 0
        end
        if htm_exit is not 0 then
            set htm_ok to no
        end
        if htm_duration < 0 then
            set htm_ok to no
        end
        give back {ok: htm_ok, duration: htm_duration, exit_code: htm_exit, stdout: text_or(record_field(htm_value, "stdout"), ""), stderr: text_or(record_field(htm_value, "stderr"), ""), key: htm_key}
    end
    to measurement_next(hmn2_source, hmn2_keys)
        set hmn2_key to nothing
        for each hmn2_candidate in hmn2_keys
            if hmn2_key is nothing and map_has(hmn2_source.by_name, hmn2_candidate) is yes then
                set hmn2_key to hmn2_candidate
            end
        end
        set hmn2_list to hmn2_source.flat
        set hmn2_named to no
        set hmn2_index to hmn2_source.flat_index
        if hmn2_key is not nothing then
            set hmn2_list to map_get(hmn2_source.by_name, hmn2_key)
            set hmn2_named to yes
            set hmn2_index to map_get(hmn2_source.indexes, hmn2_key)
            if hmn2_index is nothing then
                set hmn2_index to 0
            end
        end
        if hmn2_index >= length(hmn2_list) then
            give back {source: hmn2_source, measurement: nothing, message: "no more measurements"}
        end
        set hmn2_item to hmn2_list[hmn2_index]
        set hmn2_measurement to to_measurement(hmn2_item, hmn2_key)
        set hmn2_source.used to hmn2_source.used + 1
        if hmn2_named is yes then
            set hmn2_source.indexes to map_put(hmn2_source.indexes, hmn2_key, hmn2_index + 1)
        else
            set hmn2_source.flat_index to hmn2_index + 1
        end
        if hmn2_measurement is nothing then
            give back {source: hmn2_source, measurement: {ok: no, duration: 0, exit_code: 1, stdout: "", stderr: "invalid measurement", key: hmn2_key}, message: "invalid measurement"}
        end
        give back {source: hmn2_source, measurement: hmn2_measurement, message: ""}
    end
    to measurement_candidates(hmc_spec)
        set hmc_result to []
        for each hmc_value in [hmc_spec.name, hmc_spec.base_name, hmc_spec.command]
            if is_text(hmc_value) and hmc_value is not "" then
                set hmc_result to append_unique(hmc_result, hmc_value)
            end
        end
        give back hmc_result
    end
    to needs_more_runs(hnr_times, hnr_options)
        set hnr_count to length(hnr_times)
        if hnr_options.min_runs is not nothing then
            if hnr_count < hnr_options.min_runs then
                give back yes
            end
        end
        if hnr_options.max_runs is not nothing then
            if hnr_count >= hnr_options.max_runs then
                give back no
            end
        end
        if hnr_count < 3 then
            give back yes
        end
        set hnr_stats to summarize_times(hnr_times)
        if hnr_stats.mean <= 0 then
            give back no
        end
        give back hnr_stats.relative_stddev > ADAPTIVE_THRESHOLD
    end
    // ---- running a benchmark from a measurement source ----------------------
    to consume_measurement(cms_source, cms_spec)
        give back measurement_next(cms_source, measurement_candidates(cms_spec))
    end
    to consume_with_retries(cwr_source, cwr_spec, cwr_retries)
        set cwr_current to cwr_source
        set cwr_attempt to 0
        set cwr_last to nothing
        set cwr_message to ""
        while yes
            set cwr_next to consume_measurement(cwr_current, cwr_spec)
            set cwr_current to cwr_next.source
            set cwr_last to cwr_next.measurement
            set cwr_message to cwr_next.message
            if cwr_last is nothing then
                give back {source: cwr_current, measurement: nothing, retries: cwr_attempt, message: cwr_message}
            end
            if cwr_last.ok is yes then
                give back {source: cwr_current, measurement: cwr_last, retries: cwr_attempt, message: ""}
            end
            if cwr_attempt >= cwr_retries then
                give back {source: cwr_current, measurement: cwr_last, retries: cwr_attempt, message: cwr_message}
            end
            set cwr_attempt to cwr_attempt + 1
        end
    end
    to run_single(hrs_spec, hrs_options, hrs_source)
        set hrs_source_current to hrs_source
        set hrs_warmup_times to []
        set hrs_times to []
        set hrs_failures to 0
        set hrs_retries_used to 0
        set hrs_error to ""
        set hrs_aborted to no
        set hrs_warmup_index to 0
        while hrs_warmup_index < hrs_options.warmup and hrs_aborted is no
            set hrs_next to consume_with_retries(hrs_source_current, hrs_spec, hrs_options.retries)
            set hrs_source_current to hrs_next.source
            set hrs_retries_used to hrs_retries_used + hrs_next.retries
            if hrs_next.measurement is nothing then
                set hrs_aborted to yes
                set hrs_error to "no measurement available for warmup of " + hrs_spec.name
            else if hrs_next.measurement.ok is no then
                if hrs_options.ignore_failure is yes then
                    set hrs_failures to hrs_failures + 1
                else
                    set hrs_aborted to yes
                    set hrs_error to "warmup failed for " + hrs_spec.name
                end
            else
                set hrs_warmup_times to push(hrs_warmup_times, hrs_next.measurement.duration)
            end
            set hrs_warmup_index to hrs_warmup_index + 1
        end
        set hrs_run_index to 0
        while hrs_run_index < hrs_options.runs and hrs_aborted is no
            set hrs_next to consume_with_retries(hrs_source_current, hrs_spec, hrs_options.retries)
            set hrs_source_current to hrs_next.source
            set hrs_retries_used to hrs_retries_used + hrs_next.retries
            if hrs_next.measurement is nothing then
                set hrs_aborted to yes
                set hrs_error to "no measurement available for run " + to_text(hrs_run_index + 1) + " of " + hrs_spec.name
            else if hrs_next.measurement.ok is no then
                if hrs_options.ignore_failure is yes then
                    set hrs_failures to hrs_failures + 1
                else
                    set hrs_aborted to yes
                    set hrs_error to "run " + to_text(hrs_run_index + 1) + " failed for " + hrs_spec.name
                end
            else
                set hrs_times to push(hrs_times, hrs_next.measurement.duration)
            end
            set hrs_run_index to hrs_run_index + 1
        end
        set hrs_max_runs to 0
        if hrs_options.max_runs is not nothing then
            set hrs_max_runs to hrs_options.max_runs
        else if hrs_options.adaptive is yes then
            set hrs_max_runs to larger(hrs_options.runs * 10, hrs_options.runs)
        end
        while hrs_aborted is no and hrs_options.adaptive is yes and length(hrs_times) < hrs_max_runs and needs_more_runs(hrs_times, hrs_options) is yes
            set hrs_next to consume_with_retries(hrs_source_current, hrs_spec, hrs_options.retries)
            set hrs_source_current to hrs_next.source
            set hrs_retries_used to hrs_retries_used + hrs_next.retries
            if hrs_next.measurement is nothing then
                set hrs_aborted to yes
                set hrs_error to "no more measurements for adaptive runs of " + hrs_spec.name
            else if hrs_next.measurement.ok is no then
                if hrs_options.ignore_failure is yes then
                    set hrs_failures to hrs_failures + 1
                else
                    set hrs_aborted to yes
                    set hrs_error to "adaptive run failed for " + hrs_spec.name
                end
            else
                set hrs_times to push(hrs_times, hrs_next.measurement.duration)
            end
        end
        set hrs_stats to summarize_times(hrs_times)
        set hrs_ok to yes
        if hrs_aborted is yes then
            set hrs_ok to no
        end
        if length(hrs_times) is 0 and hrs_error is "" then
            set hrs_ok to no
            set hrs_error to "no successful runs for " + hrs_spec.name
        end
        set hrs_result to {name: hrs_spec.name, base_name: hrs_spec.base_name, command: hrs_spec.command, params: hrs_spec.params, param_pairs: hrs_spec.param_pairs, parameter_names: hrs_spec.parameter_names, warmup: hrs_options.warmup, warmup_times: hrs_warmup_times, durations: hrs_times, stats: hrs_stats, failures: hrs_failures, retries: hrs_retries_used, ok: hrs_ok, error: hrs_error, relative: 1, rank: 0}
        give back {source: hrs_source_current, result: hrs_result, message: hrs_error}
    end
    to run_benchmarks(hrb_specs, hrb_options, hrb_source)
        set hrb_source_current to hrb_source
        set hrb_results to []
        set hrb_errors to []
        for each hrb_spec in hrb_specs
            set hrb_run to run_single(hrb_spec, hrb_options, hrb_source_current)
            set hrb_source_current to hrb_run.source
            set hrb_results to push(hrb_results, hrb_run.result)
            if hrb_run.result.ok is no then
                set hrb_errors to push(hrb_errors, {name: hrb_spec.name, message: hrb_run.result.error})
            end
        end
        give back {ok: length(hrb_errors) is 0, results: hrb_results, errors: hrb_errors, source: hrb_source_current}
    end
    // ---- report construction and relative comparison ------------------------
    to build_report(hbr_results, hbr_options)
        set hbr_fastest_mean to nothing
        set hbr_fastest_name to ""
        for each hbr_result in hbr_results
            if hbr_result.ok is yes and hbr_result.stats.count > 0 then
                if hbr_fastest_mean is nothing then
                    set hbr_fastest_mean to hbr_result.stats.mean
                    set hbr_fastest_name to hbr_result.name
                else if hbr_result.stats.mean < hbr_fastest_mean then
                    set hbr_fastest_mean to hbr_result.stats.mean
                    set hbr_fastest_name to hbr_result.name
                end
            end
        end
        set hbr_enriched to []
        for each hbr_result in hbr_results
            set hbr_item to hbr_result
            if hbr_item.ok is yes then
                if hbr_fastest_mean is not nothing then
                    if hbr_fastest_mean > 0 then
                        set hbr_item.relative to hbr_item.stats.mean / hbr_fastest_mean
                        set hbr_rank to 1
                        for each hbr_other in hbr_results
                            if hbr_other.ok is yes and hbr_other.stats.count > 0 and hbr_other.stats.mean < hbr_item.stats.mean then
                                set hbr_rank to hbr_rank + 1
                            end
                        end
                        set hbr_item.rank to hbr_rank
                    end
                end
            end
            set hbr_enriched to push(hbr_enriched, hbr_item)
        end
        set hbr_parameter_names to []
        for each hbr_name in hbr_options.parameter_names
            set hbr_parameter_names to append_unique(hbr_parameter_names, hbr_name)
        end
        give back {app: APP_NAME, version: APP_VERSION, runs: hbr_options.runs, warmup: hbr_options.warmup, parameter_names: hbr_parameter_names, fastest: hbr_fastest_name, results: hbr_enriched, errors: []}
    end
    to attach_baseline(atb_report, atb_comparison)
        give back collections.namedtuple(["app", "version", "runs", "warmup", "parameter_names", "fastest", "results", "errors", "baseline", "regressions", "baseline_threshold"], [atb_report.app, atb_report.version, atb_report.runs, atb_report.warmup, atb_report.parameter_names, atb_report.fastest, atb_report.results, atb_report.errors, atb_comparison.entries, atb_comparison.regressions, atb_comparison.threshold])
    end
    // ---- exporters -----------------------------------------------------------
    to report_to_json(hrj_report)
        set hrj_results to []
        set hrj_fields to ["name", "command", "parameters", "parameter_list", "durations", "times", "warmup_times", "runs", "warmup", "failures", "retries", "ok", "error", "stats", "mean", "median", "min", "max", "stddev", "variance", "mad", "p50", "p90", "p95", "p99", "relative_stddev", "relative", "rank", "all_durations", "run_details", "warmup_details", "config"]
        for each hrj_result in hrj_report.results
            set hrj_means to hrj_result.stats.mean
            set hrj_medians to hrj_result.stats.median
            set hrj_mins to hrj_result.stats.min
            set hrj_maxes to hrj_result.stats.max
            set hrj_stddevs to hrj_result.stats.stddev
            set hrj_variances to hrj_result.stats.variance
            set hrj_mads to hrj_result.stats.mad
            set hrj_p50s to hrj_result.stats.p50
            set hrj_p90s to hrj_result.stats.p90
            set hrj_p95s to hrj_result.stats.p95
            set hrj_p99s to hrj_result.stats.p99
            set hrj_relative_stddevs to hrj_result.stats.relative_stddev
            set hrj_values to [hrj_result.name, hrj_result.command, hrj_result.params, params_json(hrj_result.param_pairs, hrj_result.parameter_names), hrj_result.durations, hrj_result.durations, hrj_result.warmup_times, hrj_result.stats.count, hrj_result.warmup, hrj_result.failures, integer_or(record_field(hrj_result, "retries"), 0), hrj_result.ok, hrj_result.error, hrj_result.stats, hrj_means, hrj_medians, hrj_mins, hrj_maxes, hrj_stddevs, hrj_variances, hrj_mads, hrj_p50s, hrj_p90s, hrj_p95s, hrj_p99s, hrj_relative_stddevs, hrj_result.relative, hrj_result.rank, record_field(hrj_result, "all_durations"), record_field(hrj_result, "runs"), record_field(hrj_result, "warmup_runs"), record_field(hrj_result, "config")]
            set hrj_results to push(hrj_results, collections.namedtuple(hrj_fields, hrj_values))
        end
        set hrj_errors to []
        for each hrj_error in hrj_report.errors
            set hrj_errors to push(hrj_errors, {name: hrj_error.name, message: hrj_error.message})
        end
        give back {app: hrj_report.app, version: hrj_report.version, runs: hrj_report.runs, warmup: hrj_report.warmup, parameter_names: hrj_report.parameter_names, fastest: hrj_report.fastest, results: hrj_results, errors: hrj_errors, baseline: record_field(hrj_report, "baseline"), regressions: record_field(hrj_report, "regressions"), baseline_threshold: record_field(hrj_report, "baseline_threshold")}
    end
    to report_to_csv(hrc_report)
        set hrc_names to []
        for each hrc_name in hrc_report.parameter_names
            set hrc_names to append_unique(hrc_names, hrc_name)
        end
        for each hrc_result in hrc_report.results
            for each hrc_result_name in hrc_result.parameter_names
                set hrc_names to append_unique(hrc_names, hrc_result_name)
            end
        end
        set hrc_header to ["name", "command"]
        for each hrc_name in hrc_names
            set hrc_header to push(hrc_header, hrc_name)
        end
        for each hrc_column in ["runs", "warmup", "failures", "retries", "ok", "min", "max", "mean", "median", "stddev", "mad", "p90", "p95", "p99", "relative_stddev", "relative", "rank", "error"]
            set hrc_header to push(hrc_header, hrc_column)
        end
        set hrc_rows to [hrc_header]
        for each hrc_result in hrc_report.results
            set hrc_row to [hrc_result.name, hrc_result.command]
            for each hrc_name in hrc_names
                set hrc_row to push(hrc_row, pair_get(hrc_result.param_pairs, hrc_name))
            end
            set hrc_row to push(hrc_row, to_text(hrc_result.stats.count))
            set hrc_row to push(hrc_row, to_text(hrc_result.warmup))
            set hrc_row to push(hrc_row, to_text(hrc_result.failures))
            set hrc_row to push(hrc_row, to_text(integer_or(record_field(hrc_result, "retries"), 0)))
            set hrc_row to push(hrc_row, to_text(hrc_result.ok))
            set hrc_row to push(hrc_row, to_text(hrc_result.stats.min))
            set hrc_row to push(hrc_row, to_text(hrc_result.stats.max))
            set hrc_row to push(hrc_row, to_text(hrc_result.stats.mean))
            set hrc_row to push(hrc_row, to_text(hrc_result.stats.median))
            set hrc_row to push(hrc_row, to_text(hrc_result.stats.stddev))
            set hrc_row to push(hrc_row, to_text(hrc_result.stats.mad))
            set hrc_row to push(hrc_row, to_text(hrc_result.stats.p90))
            set hrc_row to push(hrc_row, to_text(hrc_result.stats.p95))
            set hrc_row to push(hrc_row, to_text(hrc_result.stats.p99))
            set hrc_row to push(hrc_row, to_text(hrc_result.stats.relative_stddev))
            set hrc_row to push(hrc_row, to_text(hrc_result.relative))
            set hrc_row to push(hrc_row, to_text(hrc_result.rank))
            set hrc_row to push(hrc_row, hrc_result.error)
            set hrc_rows to push(hrc_rows, hrc_row)
        end
        give back csv.stringify(hrc_rows)
    end
    to md_escape(hme_value)
        set hme_text to to_text(hme_value)
        set hme_text to text.replace(hme_text, "\\", "\\\\")
        set hme_text to text.replace(hme_text, "|", "\\|")
        set hme_text to text.replace(hme_text, "\n", " ")
        give back hme_text
    end
    to report_to_markdown(hrm_report)
        set hrm_names to []
        for each hrm_name in hrm_report.parameter_names
            set hrm_names to append_unique(hrm_names, hrm_name)
        end
        set hrm_lines to []
        set hrm_header to "| Command |"
        set hrm_separator to "|---|"
        for each hrm_name in hrm_names
            set hrm_header to hrm_header + " " + md_escape(hrm_name) + " |"
            set hrm_separator to hrm_separator + "---|"
        end
        set hrm_header to hrm_header + " Mean | Min | Max | Stddev | Runs | Relative |"
        set hrm_separator to hrm_separator + "---|---:|---:|---:|---:|---:|"
        set hrm_lines to push(hrm_lines, hrm_header)
        set hrm_lines to push(hrm_lines, hrm_separator)
        for each hrm_result in hrm_report.results
            set hrm_row to "| " + md_escape(hrm_result.name) + " |"
            for each hrm_name in hrm_names
                set hrm_row to hrm_row + " " + md_escape(pair_get(hrm_result.param_pairs, hrm_name)) + " |"
            end
            set hrm_relative to format_number(hrm_result.relative, 3) + "x"
            if hrm_result.ok is no then
                set hrm_relative to "n/a"
            end
            set hrm_row to hrm_row + " " + md_escape(format_duration(hrm_result.stats.mean)) + " | " + md_escape(format_duration(hrm_result.stats.min)) + " | " + md_escape(format_duration(hrm_result.stats.max)) + " | " + md_escape(format_duration(hrm_result.stats.stddev)) + " | " + to_text(hrm_result.stats.count) + " | " + md_escape(hrm_relative) + " |"
            set hrm_lines to push(hrm_lines, hrm_row)
        end
        set hrm_regressions to record_field(hrm_report, "regressions")
        if is_list(hrm_regressions) then
            if length(hrm_regressions) > 0 then
                set hrm_lines to push(hrm_lines, "")
                set hrm_lines to push(hrm_lines, "Regressions: " + text.join(hrm_regressions, ", "))
            end
        end
        give back text.join(hrm_lines, "\n")
    end
    to render_report(hrr_report)
        set hrr_lines to []
        set hrr_bar to repeat_text("=", TABLE_WIDTH)
        set hrr_lines to push(hrr_lines, hrr_bar)
        set hrr_lines to push(hrr_lines, APP_NAME + " " + APP_VERSION + " benchmark report")
        set hrr_lines to push(hrr_lines, "Runs: " + to_text(hrr_report.runs) + "  Warmup: " + to_text(hrr_report.warmup) + "  Benchmarks: " + to_text(length(hrr_report.results)))
        if length(hrr_report.parameter_names) > 0 then
            set hrr_lines to push(hrr_lines, "Parameters: " + text.join(hrr_report.parameter_names, ", "))
        end
        set hrr_lines to push(hrr_lines, hrr_bar)
        set hrr_index to 0
        for each hrr_result in hrr_report.results
            set hrr_index to hrr_index + 1
            set hrr_lines to push(hrr_lines, "Benchmark " + to_text(hrr_index) + ": " + hrr_result.name)
            if length(hrr_result.param_pairs) > 0 then
                set hrr_lines to push(hrr_lines, "  Parameters: " + pair_text(hrr_result.param_pairs))
            end
            set hrr_lines to push(hrr_lines, "  Command: " + hrr_result.command)
            if hrr_result.ok is no then
                set hrr_lines to push(hrr_lines, "  Status: failed - " + hrr_result.error)
            else
                set hrr_lines to push(hrr_lines, "  Time (mean +/- stddev): " + format_duration(hrr_result.stats.mean) + " +/- " + format_duration(hrr_result.stats.stddev))
                set hrr_lines to push(hrr_lines, "  Range (min ... max): " + format_duration(hrr_result.stats.min) + " ... " + format_duration(hrr_result.stats.max))
                set hrr_lines to push(hrr_lines, "  Median: " + format_duration(hrr_result.stats.median) + "  MAD: " + format_duration(hrr_result.stats.mad) + "  P90: " + format_duration(hrr_result.stats.p90) + "  P95: " + format_duration(hrr_result.stats.p95) + "  P99: " + format_duration(hrr_result.stats.p99))
                set hrr_lines to push(hrr_lines, "  Runs: " + to_text(hrr_result.stats.count) + "  Failures: " + to_text(hrr_result.failures) + "  Relative stddev: " + format_number(hrr_result.stats.relative_stddev * 100, 1) + "%  Relative time: " + format_number(hrr_result.relative, 3) + "x  Rank: " + to_text(hrr_result.rank))
            end
            set hrr_lines to push(hrr_lines, "")
        end
        if hrr_report.fastest is not "" and length(hrr_report.results) > 1 then
            set hrr_lines to push(hrr_lines, hrr_bar)
            set hrr_lines to push(hrr_lines, "Summary: fastest is " + hrr_report.fastest)
            for each hrr_result in hrr_report.results
                if hrr_result.ok is yes then
                    set hrr_lines to push(hrr_lines, "  " + pad_right(hrr_result.name, 40) + pad_left(format_number(hrr_result.relative, 3), 8) + "x")
                end
            end
        end
        set hrr_base_entries to record_field(hrr_report, "baseline")
        if is_list(hrr_base_entries) then
            if length(hrr_base_entries) > 0 then
                set hrr_lines to push(hrr_lines, hrr_bar)
                set hrr_lines to push(hrr_lines, "Baseline comparison (threshold " + format_number(record_field(hrr_report, "baseline_threshold"), 1) + "%):")
                for each hrr_base_entry in hrr_base_entries
                    if hrr_base_entry.found is yes then
                        set hrr_base_line to "  " + pad_right(hrr_base_entry.name, 40) + pad_left(format_duration(hrr_base_entry.current_mean), 12) + " vs " + pad_left(format_duration(hrr_base_entry.baseline_mean), 12) + "  " + pad_left(format_number(hrr_base_entry.relative * 100, 1) + "%", 8)
                        if hrr_base_entry.regression is yes then
                            set hrr_base_line to hrr_base_line + "  REGRESSION"
                        end
                        set hrr_lines to push(hrr_lines, hrr_base_line)
                    else
                        set hrr_lines to push(hrr_lines, "  " + pad_right(hrr_base_entry.name, 40) + "  no baseline")
                    end
                end
            end
        end
        set hrr_regressions to record_field(hrr_report, "regressions")
        if is_list(hrr_regressions) then
            if length(hrr_regressions) > 0 then
                set hrr_lines to push(hrr_lines, "Regressions: " + text.join(hrr_regressions, ", "))
            end
        end
        if length(hrr_report.errors) > 0 then
            set hrr_lines to push(hrr_lines, hrr_bar)
            set hrr_lines to push(hrr_lines, "Errors:")
            for each hrr_error in hrr_report.errors
                set hrr_lines to push(hrr_lines, "  " + hrr_error.name + ": " + hrr_error.message)
            end
        end
        set hrr_lines to push(hrr_lines, hrr_bar)
        give back text.join(hrr_lines, "\n")
    end
    to render_plan(hrp2_specs, hrp2_options)
        set hrp2_lines to []
        set hrp2_lines to push(hrp2_lines, APP_NAME + " " + APP_VERSION + " benchmark plan")
        set hrp2_lines to push(hrp2_lines, "Runs: " + to_text(hrp2_options.runs) + "  Warmup: " + to_text(hrp2_options.warmup) + "  Benchmarks: " + to_text(length(hrp2_specs)))
        if hrp2_options.shell is not nothing then
            if text.trim(to_text(hrp2_options.shell)) is not "" then
                set hrp2_lines to push(hrp2_lines, "Shell: " + to_text(hrp2_options.shell))
            end
        end
        if hrp2_options.setup is not nothing then
            if text.trim(to_text(hrp2_options.setup)) is not "" then
                set hrp2_lines to push(hrp2_lines, "Setup: " + to_text(hrp2_options.setup))
            end
        end
        if hrp2_options.prepare is not nothing then
            if text.trim(to_text(hrp2_options.prepare)) is not "" then
                set hrp2_lines to push(hrp2_lines, "Prepare: " + to_text(hrp2_options.prepare))
            end
        end
        if hrp2_options.cleanup is not nothing then
            if text.trim(to_text(hrp2_options.cleanup)) is not "" then
                set hrp2_lines to push(hrp2_lines, "Cleanup: " + to_text(hrp2_options.cleanup))
            end
        end
        set hrp2_index to 0
        for each hrp2_spec in hrp2_specs
            set hrp2_index to hrp2_index + 1
            set hrp2_lines to push(hrp2_lines, to_text(hrp2_index) + ". " + hrp2_spec.name + ": " + hrp2_spec.command)
        end
        give back text.join(hrp2_lines, "\n")
    end
    to normalize_format(hnf_value)
        set hnf_text to text.lowercase(text.trim(to_text(hnf_value)))
        if text.starts_with(hnf_text, ".") is yes then
            set hnf_text to text.slice(hnf_text, 1, length(hnf_text) - 1)
        end
        if hnf_text is "md" then
            give back "markdown"
        end
        if hnf_text is "json" or hnf_text is "csv" or hnf_text is "markdown" or hnf_text is "text" then
            give back hnf_text
        end
        give back "text"
    end
    to parse_output_format(pof_value, pof_errors)
        set pof_text to text.lowercase(text.trim(to_text(pof_value)))
        if pof_text is "md" then
            set pof_text to "markdown"
        end
        if pof_text is "json" or pof_text is "csv" or pof_text is "markdown" or pof_text is "text" then
            give back {value: pof_text, errors: pof_errors}
        end
        give back {value: "text", errors: push(pof_errors, "unknown output format: " + to_text(pof_value))}
    end
    to export_report(her_report, her_format)
        set her_normalized to normalize_format(her_format)
        if her_normalized is "json" then
            give back json.stringify(report_to_json(her_report))
        end
        if her_normalized is "csv" then
            give back report_to_csv(her_report)
        end
        if her_normalized is "markdown" then
            give back report_to_markdown(her_report)
        end
        give back render_report(her_report)
    end
    // ---- replay parsing ------------------------------------------------------
    to collect_measurements(hcm_value)
        set hcm_flat to []
        set hcm_by_name to map_new()
        set hcm_scan to []
        if is_list(hcm_value) then
            set hcm_scan to hcm_value
        else if is_record(hcm_value) then
            set hcm_results_field to record_field(hcm_value, "results")
            if is_list(hcm_results_field) then
                set hcm_scan to hcm_results_field
            else
                for each hcm_key in keys(hcm_value)
                    set hcm_entry to record_field(hcm_value, hcm_key)
                    set hcm_duration to value_duration(hcm_entry)
                    if hcm_duration is not nothing then
                        set hcm_by_name to map_put(hcm_by_name, hcm_key, [measurement_value(hcm_entry, hcm_duration)])
                    else if is_list(hcm_entry) then
                        set hcm_values to []
                        for each hcm_item in hcm_entry
                            set hcm_item_duration to value_duration(hcm_item)
                            if hcm_item_duration is not nothing then
                                set hcm_values to push(hcm_values, measurement_value(hcm_item, hcm_item_duration))
                            end
                        end
                        set hcm_by_name to map_put(hcm_by_name, hcm_key, hcm_values)
                    else if is_record(hcm_entry) then
                        set hcm_entry_times to record_field(hcm_entry, "times")
                        if is_list(hcm_entry_times) is yes then
                            set hcm_values to []
                            for each hcm_item in hcm_entry_times
                                set hcm_item_duration to value_duration(hcm_item)
                                if hcm_item_duration is not nothing then
                                    set hcm_values to push(hcm_values, measurement_value(hcm_item, hcm_item_duration))
                                end
                            end
                            set hcm_by_name to map_put(hcm_by_name, hcm_key, hcm_values)
                        end
                    end
                end
                if length(map_keys(hcm_by_name)) is 0 then
                    give back {ok: no, flat: [], by_name: map_new(), message: "replay object has no duration values"}
                end
                give back {ok: yes, flat: [], by_name: hcm_by_name, message: ""}
            end
        else
            give back {ok: no, flat: [], by_name: map_new(), message: "replay input must be a list or object"}
        end
        for each hcm_item in hcm_scan
            if is_number(hcm_item) then
                set hcm_flat to push(hcm_flat, hcm_item)
            else if is_record(hcm_item) then
                set hcm_name to record_field(hcm_item, "name")
                if hcm_name is nothing then
                    set hcm_name to record_field(hcm_item, "command")
                end
                if hcm_name is nothing then
                    set hcm_name to record_field(hcm_item, "benchmark")
                end
                set hcm_times_field to record_field(hcm_item, "times")
                if is_list(hcm_times_field) then
                    set hcm_values to []
                    for each hcm_time in hcm_times_field
                        set hcm_time_duration to value_duration(hcm_time)
                        if hcm_time_duration is not nothing then
                            set hcm_values to push(hcm_values, measurement_value(hcm_time, hcm_time_duration))
                        end
                    end
                    if hcm_name is nothing then
                        set hcm_name to "benchmark"
                    end
                    set hcm_by_name to map_put(hcm_by_name, hcm_name, hcm_values)
                else
                    set hcm_duration to value_duration(hcm_item)
                    if hcm_duration is nothing then
                        give back {ok: no, flat: [], by_name: map_new(), message: "replay record has no duration or times"}
                    end
                    if hcm_name is nothing then
                        set hcm_flat to push(hcm_flat, measurement_value(hcm_item, hcm_duration))
                    else
                        set hcm_values to map_get(hcm_by_name, hcm_name)
                        if hcm_values is nothing then
                            set hcm_values to []
                        end
                        set hcm_values to push(hcm_values, measurement_value(hcm_item, hcm_duration))
                        set hcm_by_name to map_put(hcm_by_name, hcm_name, hcm_values)
                    end
                end
            else
                give back {ok: no, flat: [], by_name: map_new(), message: "replay list contains a value that is not a duration"}
            end
        end
        if length(hcm_flat) is 0 and length(map_keys(hcm_by_name)) is 0 then
            give back {ok: no, flat: [], by_name: map_new(), message: "replay input has no measurements"}
        end
        give back {ok: yes, flat: hcm_flat, by_name: hcm_by_name, message: ""}
    end
    to parse_replay_lines(hprl_text)
        set hprl_flat to []
        set hprl_by_name to map_new()
        set hprl_errors to []
        for each hprl_raw in text.split(hprl_text, "\n")
            set hprl_line to text.trim(hprl_raw)
            if hprl_line is not "" and text.starts_with(hprl_line, "#") is no then
                set hprl_parts to []
                if text.contains(hprl_line, "\t") is yes then
                    set hprl_parts to text.split(hprl_line, "\t")
                else if text.contains(hprl_line, ",") is yes then
                    set hprl_parts to text.split(hprl_line, ",")
                else
                    set hprl_parts to text.split(hprl_line, " ")
                end
                set hprl_clean to []
                for each hprl_part in hprl_parts
                    set hprl_trimmed to text.trim(hprl_part)
                    if hprl_trimmed is not "" then
                        set hprl_clean to push(hprl_clean, hprl_trimmed)
                    end
                end
                if length(hprl_clean) is 0 then
                    set hprl_errors to push(hprl_errors, "blank replay line")
                else if length(hprl_clean) is 1 then
                    if is_numeric_text(hprl_clean[0]) is yes then
                        set hprl_flat to push(hprl_flat, to_number(hprl_clean[0]))
                    else
                        set hprl_errors to push(hprl_errors, "invalid duration: " + hprl_line)
                    end
                else
                    if is_numeric_text(hprl_clean[1]) is no then
                        set hprl_errors to push(hprl_errors, "invalid duration: " + hprl_line)
                    else
                        set hprl_values to map_get(hprl_by_name, hprl_clean[0])
                        if hprl_values is nothing then
                            set hprl_values to []
                        end
                        set hprl_values to push(hprl_values, to_number(hprl_clean[1]))
                        set hprl_by_name to map_put(hprl_by_name, hprl_clean[0], hprl_values)
                    end
                end
            end
        end
        if length(hprl_errors) > 0 then
            give back {ok: no, flat: [], by_name: map_new(), message: text.join(hprl_errors, "; ")}
        end
        if length(hprl_flat) is 0 and length(map_keys(hprl_by_name)) is 0 then
            give back {ok: no, flat: [], by_name: map_new(), message: "replay input has no measurements"}
        end
        give back {ok: yes, flat: hprl_flat, by_name: hprl_by_name, message: ""}
    end
    to parse_replay(hpr_text)
        set hpr_body to text.trim(hpr_text)
        if hpr_body is "" then
            give back {ok: no, flat: [], by_name: map_new(), message: "replay input is empty"}
        end
        if text.starts_with(hpr_body, "[") is yes or text.starts_with(hpr_body, "{") is yes then
            set hpr_parsed to nothing
            try
                set hpr_parsed to json.parse(hpr_body)
            catch error of Error hpr_problem
                give back {ok: no, flat: [], by_name: map_new(), message: "invalid replay JSON: " + hpr_problem.message}
            end
            give back collect_measurements(hpr_parsed)
        end
        give back parse_replay_lines(hpr_body)
    end
    to parse_replay_limited(hprl2_text, hprl2_limit)
        if is_text(hprl2_text) is yes and is_number(hprl2_limit) is yes then
            if length(hprl2_text) > hprl2_limit then
                give back {ok: no, flat: [], by_name: map_new(), message: "replay input exceeds " + to_text(hprl2_limit) + " bytes"}
            end
        end
        give back parse_replay(hprl2_text)
    end
    to load_replay(hlr_path)
        if not is_text(hlr_path) or hlr_path is "" then
            give back {ok: no, flat: [], by_name: map_new(), message: "no replay file given"}
        end
        set hlr_content to ""
        try
            if hlr_path is "-" then
                set hlr_content to files.read("/dev/stdin")
            else
                set hlr_content to files.read(hlr_path)
            end
        catch error of Error hlr_problem
            give back {ok: no, flat: [], by_name: map_new(), message: "cannot read replay " + hlr_path + ": " + hlr_problem.message}
        end
        give back parse_replay_limited(hlr_content, MAX_REPLAY_BYTES)
    end
    // ---- CLI argument parsing ------------------------------------------------
    to default_options()
        give back {commands: [], names: [], name: nothing, runs: DEFAULT_RUNS, warmup: DEFAULT_WARMUP, min_runs: nothing, max_runs: nothing, adaptive: no, parameters: [], parameter_names: [], parameter_step: nothing, setup: nothing, cleanup: nothing, prepare: nothing, shell: nothing, timeout: nothing, time_limit: nothing, cwd: ".", environment: {}, runner: nothing, progress: nothing, output: "text", export_path: nothing, export_format: nothing, replay: nothing, dry_run: no, ignore_failure: no, verbose: no, help: no, version: no, state: nothing, baseline: nothing, history: no, history_limit: 10, no_lock: no, lock_timeout: 0, retries: 0, fail_on_regression: no, max_regression: nothing, quiet: no, lock_status: no, unlock: no, check_state: no, state_max_runs: nothing, errors: []}
    end
    to parameter_name_used(pnu_options, pnu_name)
        for each pnu_parameter in pnu_options.parameters
            if pnu_parameter.name is pnu_name then
                give back yes
            end
        end
        give back no
    end
    to add_parameter(adp_options, adp_spec)
        if parameter_name_valid(adp_spec.name) is no then
            set adp_options.errors to push(adp_options.errors, "invalid parameter name: " + to_text(adp_spec.name))
            give back adp_options
        end
        if parameter_name_used(adp_options, adp_spec.name) is yes then
            set adp_options.errors to push(adp_options.errors, "duplicate parameter name: " + adp_spec.name)
            give back adp_options
        end
        set adp_options.parameters to push(adp_options.parameters, adp_spec)
        set adp_options.parameter_names to append_unique(adp_options.parameter_names, adp_spec.name)
        give back adp_options
    end
    to parse_list_spec(pls_text)
        set pls_equal to text.index_of(pls_text, "=")
        if pls_equal is nothing then
            give back {ok: no, spec: nothing, message: "parameter list must use NAME=VALUE,VALUE"}
        end
        set pls_name to text.trim(text.slice(pls_text, 0, pls_equal))
        set pls_values to text.slice(pls_text, pls_equal + 1, length(pls_text) - pls_equal - 1)
        give back {ok: yes, spec: parameter_list(pls_name, split_list(pls_values)), message: ""}
    end
    to parse_scan_spec(pss_text)
        set pss_equal to text.index_of(pss_text, "=")
        if pss_equal is nothing then
            give back {ok: no, spec: nothing, message: "parameter scan must use NAME=MIN:MAX or NAME=MIN:MAX:STEP"}
        end
        set pss_name to text.trim(text.slice(pss_text, 0, pss_equal))
        set pss_body to text.slice(pss_text, pss_equal + 1, length(pss_text) - pss_equal - 1)
        set pss_parts to text.split(pss_body, ":")
        if length(pss_parts) < 2 then
            give back {ok: no, spec: nothing, message: "parameter scan must use NAME=MIN:MAX"}
        end
        set pss_from to text.trim(pss_parts[0])
        set pss_to to text.trim(pss_parts[1])
        set pss_step to nothing
        if length(pss_parts) > 2 then
            set pss_step to text.trim(pss_parts[2])
        end
        give back {ok: yes, spec: parameter_scan(pss_name, pss_from, pss_to, pss_step), message: ""}
    end
    to parse_hardening_arg(pha_options, pha_argument, pha_arguments, pha_index)
        if pha_argument is "--state" or pha_argument is "--state-file" then
            if pha_index + 1 < length(pha_arguments) then
                set pha_index to pha_index + 1
                set pha_options.state to pha_arguments[pha_index]
            else
                set pha_options.errors to push(pha_options.errors, pha_argument + " needs a path")
            end
            give back {handled: yes, options: pha_options, index: pha_index}
        end
        if text.starts_with(pha_argument, "--state=") then
            set pha_options.state to text.slice(pha_argument, 8, length(pha_argument) - 8)
            give back {handled: yes, options: pha_options, index: pha_index}
        end
        if text.starts_with(pha_argument, "--state-file=") then
            set pha_options.state to text.slice(pha_argument, 13, length(pha_argument) - 13)
            give back {handled: yes, options: pha_options, index: pha_index}
        end
        if pha_argument is "--lock-status" or pha_argument is "--lock-info" then
            set pha_options.lock_status to yes
            give back {handled: yes, options: pha_options, index: pha_index}
        end
        if pha_argument is "--unlock" or pha_argument is "--break-lock" or pha_argument is "--remove-stale-lock" then
            set pha_options.unlock to yes
            give back {handled: yes, options: pha_options, index: pha_index}
        end
        if pha_argument is "--check-state" or pha_argument is "--validate-state" then
            set pha_options.check_state to yes
            give back {handled: yes, options: pha_options, index: pha_index}
        end
        if pha_argument is "--state-max-runs" or pha_argument is "--retain" then
            if pha_index + 1 < length(pha_arguments) then
                set pha_index to pha_index + 1
                set pha_parsed to parse_integer_option(pha_arguments[pha_index], pha_options.state_max_runs, pha_options.errors, "--state-max-runs")
                set pha_options.state_max_runs to pha_parsed.value
                set pha_options.errors to pha_parsed.errors
            else
                set pha_options.errors to push(pha_options.errors, "--state-max-runs needs a value")
            end
            give back {handled: yes, options: pha_options, index: pha_index}
        end
        if text.starts_with(pha_argument, "--state-max-runs=") then
            set pha_parsed to parse_integer_option(text.slice(pha_argument, 17, length(pha_argument) - 17), pha_options.state_max_runs, pha_options.errors, "--state-max-runs")
            set pha_options.state_max_runs to pha_parsed.value
            set pha_options.errors to pha_parsed.errors
            give back {handled: yes, options: pha_options, index: pha_index}
        end
        if text.starts_with(pha_argument, "--retain=") then
            set pha_parsed to parse_integer_option(text.slice(pha_argument, 9, length(pha_argument) - 9), pha_options.state_max_runs, pha_options.errors, "--state-max-runs")
            set pha_options.state_max_runs to pha_parsed.value
            set pha_options.errors to pha_parsed.errors
            give back {handled: yes, options: pha_options, index: pha_index}
        end
        if pha_argument is "--baseline" then
            if pha_index + 1 < length(pha_arguments) then
                set pha_index to pha_index + 1
                set pha_options.baseline to pha_arguments[pha_index]
            else
                set pha_options.errors to push(pha_options.errors, "--baseline needs a path")
            end
            give back {handled: yes, options: pha_options, index: pha_index}
        end
        if text.starts_with(pha_argument, "--baseline=") then
            set pha_options.baseline to text.slice(pha_argument, 11, length(pha_argument) - 11)
            give back {handled: yes, options: pha_options, index: pha_index}
        end
        if pha_argument is "--history" then
            set pha_options.history to yes
            give back {handled: yes, options: pha_options, index: pha_index}
        end
        if pha_argument is "--history-limit" then
            if pha_index + 1 < length(pha_arguments) then
                set pha_index to pha_index + 1
                set pha_parsed to parse_integer_option(pha_arguments[pha_index], pha_options.history_limit, pha_options.errors, "--history-limit")
                set pha_options.history_limit to pha_parsed.value
                set pha_options.errors to pha_parsed.errors
            else
                set pha_options.errors to push(pha_options.errors, "--history-limit needs a value")
            end
            give back {handled: yes, options: pha_options, index: pha_index}
        end
        if text.starts_with(pha_argument, "--history-limit=") then
            set pha_parsed to parse_integer_option(text.slice(pha_argument, 16, length(pha_argument) - 16), pha_options.history_limit, pha_options.errors, "--history-limit")
            set pha_options.history_limit to pha_parsed.value
            set pha_options.errors to pha_parsed.errors
            give back {handled: yes, options: pha_options, index: pha_index}
        end
        if pha_argument is "--no-lock" then
            set pha_options.no_lock to yes
            give back {handled: yes, options: pha_options, index: pha_index}
        end
        if pha_argument is "--lock-timeout" then
            if pha_index + 1 < length(pha_arguments) then
                set pha_index to pha_index + 1
                set pha_parsed to parse_number_option(pha_arguments[pha_index], pha_options.lock_timeout, pha_options.errors, "--lock-timeout")
                set pha_options.lock_timeout to pha_parsed.value
                set pha_options.errors to pha_parsed.errors
            else
                set pha_options.errors to push(pha_options.errors, "--lock-timeout needs a value")
            end
            give back {handled: yes, options: pha_options, index: pha_index}
        end
        if text.starts_with(pha_argument, "--lock-timeout=") then
            set pha_parsed to parse_number_option(text.slice(pha_argument, 15, length(pha_argument) - 15), pha_options.lock_timeout, pha_options.errors, "--lock-timeout")
            set pha_options.lock_timeout to pha_parsed.value
            set pha_options.errors to pha_parsed.errors
            give back {handled: yes, options: pha_options, index: pha_index}
        end
        if pha_argument is "--timeout" then
            if pha_index + 1 < length(pha_arguments) then
                set pha_index to pha_index + 1
                set pha_parsed to parse_number_option(pha_arguments[pha_index], pha_options.timeout, pha_options.errors, "--timeout")
                set pha_options.timeout to pha_parsed.value
                set pha_options.errors to pha_parsed.errors
            else
                set pha_options.errors to push(pha_options.errors, "--timeout needs a value")
            end
            give back {handled: yes, options: pha_options, index: pha_index}
        end
        if text.starts_with(pha_argument, "--timeout=") then
            set pha_parsed to parse_number_option(text.slice(pha_argument, 10, length(pha_argument) - 10), pha_options.timeout, pha_options.errors, "--timeout")
            set pha_options.timeout to pha_parsed.value
            set pha_options.errors to pha_parsed.errors
            give back {handled: yes, options: pha_options, index: pha_index}
        end
        if pha_argument is "--time-limit" then
            if pha_index + 1 < length(pha_arguments) then
                set pha_index to pha_index + 1
                set pha_parsed to parse_number_option(pha_arguments[pha_index], pha_options.time_limit, pha_options.errors, "--time-limit")
                set pha_options.time_limit to pha_parsed.value
                set pha_options.errors to pha_parsed.errors
            else
                set pha_options.errors to push(pha_options.errors, "--time-limit needs a value")
            end
            give back {handled: yes, options: pha_options, index: pha_index}
        end
        if text.starts_with(pha_argument, "--time-limit=") then
            set pha_parsed to parse_number_option(text.slice(pha_argument, 13, length(pha_argument) - 13), pha_options.time_limit, pha_options.errors, "--time-limit")
            set pha_options.time_limit to pha_parsed.value
            set pha_options.errors to pha_parsed.errors
            give back {handled: yes, options: pha_options, index: pha_index}
        end
        if pha_argument is "--cwd" then
            if pha_index + 1 < length(pha_arguments) then
                set pha_index to pha_index + 1
                set pha_options.cwd to pha_arguments[pha_index]
            else
                set pha_options.errors to push(pha_options.errors, "--cwd needs a path")
            end
            give back {handled: yes, options: pha_options, index: pha_index}
        end
        if text.starts_with(pha_argument, "--cwd=") then
            set pha_options.cwd to text.slice(pha_argument, 6, length(pha_argument) - 6)
            give back {handled: yes, options: pha_options, index: pha_index}
        end
        if pha_argument is "--retries" then
            if pha_index + 1 < length(pha_arguments) then
                set pha_index to pha_index + 1
                set pha_parsed to parse_integer_option(pha_arguments[pha_index], pha_options.retries, pha_options.errors, "--retries")
                set pha_options.retries to pha_parsed.value
                set pha_options.errors to pha_parsed.errors
            else
                set pha_options.errors to push(pha_options.errors, "--retries needs a value")
            end
            give back {handled: yes, options: pha_options, index: pha_index}
        end
        if text.starts_with(pha_argument, "--retries=") then
            set pha_parsed to parse_integer_option(text.slice(pha_argument, 10, length(pha_argument) - 10), pha_options.retries, pha_options.errors, "--retries")
            set pha_options.retries to pha_parsed.value
            set pha_options.errors to pha_parsed.errors
            give back {handled: yes, options: pha_options, index: pha_index}
        end
        if pha_argument is "--fail-on-regression" then
            set pha_options.fail_on_regression to yes
            give back {handled: yes, options: pha_options, index: pha_index}
        end
        if pha_argument is "--max-regression" then
            if pha_index + 1 < length(pha_arguments) then
                set pha_index to pha_index + 1
                set pha_parsed to parse_number_option(pha_arguments[pha_index], pha_options.max_regression, pha_options.errors, "--max-regression")
                set pha_options.max_regression to pha_parsed.value
                set pha_options.errors to pha_parsed.errors
            else
                set pha_options.errors to push(pha_options.errors, "--max-regression needs a value")
            end
            give back {handled: yes, options: pha_options, index: pha_index}
        end
        if text.starts_with(pha_argument, "--max-regression=") then
            set pha_parsed to parse_number_option(text.slice(pha_argument, 17, length(pha_argument) - 17), pha_options.max_regression, pha_options.errors, "--max-regression")
            set pha_options.max_regression to pha_parsed.value
            set pha_options.errors to pha_parsed.errors
            give back {handled: yes, options: pha_options, index: pha_index}
        end
        if pha_argument is "--quiet" or pha_argument is "-q" then
            set pha_options.quiet to yes
            give back {handled: yes, options: pha_options, index: pha_index}
        end
        give back {handled: no, options: pha_options, index: pha_index}
    end
    to parse_args(par_arguments)
        set par_options to default_options()
        set par_positionals to []
        set par_index to 0
        while par_index < length(par_arguments)
            set par_argument to par_arguments[par_index]
            set par_hardened to parse_hardening_arg(par_options, par_argument, par_arguments, par_index)
            if par_hardened.handled is yes then
                set par_options to par_hardened.options
                set par_index to par_hardened.index
            else if par_argument is "--help" or par_argument is "-h" then
                set par_options.help to yes
            else if par_argument is "--version" or par_argument is "-V" then
                set par_options.version to yes
            else if par_argument is "--dry-run" or par_argument is "--plan" then
                set par_options.dry_run to yes
            else if par_argument is "--ignore-failure" then
                set par_options.ignore_failure to yes
            else if par_argument is "--verbose" then
                set par_options.verbose to yes
            else if par_argument is "--json" then
                set par_options.output to "json"
            else if par_argument is "--csv" then
                set par_options.output to "csv"
            else if par_argument is "--markdown" then
                set par_options.output to "markdown"
            else if par_argument is "--runs" or par_argument is "-r" then
                if par_index + 1 < length(par_arguments) then
                    set par_index to par_index + 1
                    set par_parsed to parse_integer_option(par_arguments[par_index], par_options.runs, par_options.errors, "--runs")
                    set par_options.runs to par_parsed.value
                    set par_options.errors to par_parsed.errors
                else
                    set par_options.errors to push(par_options.errors, "--runs needs a value")
                end
            else if text.starts_with(par_argument, "--runs=") then
                set par_parsed to parse_integer_option(text.slice(par_argument, 7, length(par_argument) - 7), par_options.runs, par_options.errors, "--runs")
                set par_options.runs to par_parsed.value
                set par_options.errors to par_parsed.errors
            else if par_argument is "--warmup" or par_argument is "-w" then
                if par_index + 1 < length(par_arguments) then
                    set par_index to par_index + 1
                    set par_parsed to parse_integer_option(par_arguments[par_index], par_options.warmup, par_options.errors, "--warmup")
                    set par_options.warmup to par_parsed.value
                    set par_options.errors to par_parsed.errors
                else
                    set par_options.errors to push(par_options.errors, "--warmup needs a value")
                end
            else if text.starts_with(par_argument, "--warmup=") then
                set par_parsed to parse_integer_option(text.slice(par_argument, 9, length(par_argument) - 9), par_options.warmup, par_options.errors, "--warmup")
                set par_options.warmup to par_parsed.value
                set par_options.errors to par_parsed.errors
            else if par_argument is "--min-runs" then
                if par_index + 1 < length(par_arguments) then
                    set par_index to par_index + 1
                    set par_parsed to parse_integer_option(par_arguments[par_index], nothing, par_options.errors, "--min-runs")
                    set par_options.min_runs to par_parsed.value
                    set par_options.errors to par_parsed.errors
                    set par_options.adaptive to yes
                else
                    set par_options.errors to push(par_options.errors, "--min-runs needs a value")
                end
            else if text.starts_with(par_argument, "--min-runs=") then
                set par_parsed to parse_integer_option(text.slice(par_argument, 11, length(par_argument) - 11), nothing, par_options.errors, "--min-runs")
                set par_options.min_runs to par_parsed.value
                set par_options.errors to par_parsed.errors
                set par_options.adaptive to yes
            else if par_argument is "--max-runs" then
                if par_index + 1 < length(par_arguments) then
                    set par_index to par_index + 1
                    set par_parsed to parse_integer_option(par_arguments[par_index], nothing, par_options.errors, "--max-runs")
                    set par_options.max_runs to par_parsed.value
                    set par_options.errors to par_parsed.errors
                    set par_options.adaptive to yes
                else
                    set par_options.errors to push(par_options.errors, "--max-runs needs a value")
                end
            else if text.starts_with(par_argument, "--max-runs=") then
                set par_parsed to parse_integer_option(text.slice(par_argument, 11, length(par_argument) - 11), nothing, par_options.errors, "--max-runs")
                set par_options.max_runs to par_parsed.value
                set par_options.errors to par_parsed.errors
                set par_options.adaptive to yes
            else if par_argument is "--name" or par_argument is "-n" or par_argument is "--command-name" then
                if par_index + 1 < length(par_arguments) then
                    set par_index to par_index + 1
                    set par_options.names to push(par_options.names, par_arguments[par_index])
                else
                    set par_options.errors to push(par_options.errors, "--name needs a value")
                end
            else if text.starts_with(par_argument, "--name=") then
                set par_options.names to push(par_options.names, text.slice(par_argument, 7, length(par_argument) - 7))
            else if text.starts_with(par_argument, "--command-name=") then
                set par_options.names to push(par_options.names, text.slice(par_argument, 15, length(par_argument) - 15))
            else if par_argument is "--parameter-list" or par_argument is "-L" then
                if par_index + 1 < length(par_arguments) and text.contains(par_arguments[par_index + 1], "=") is yes then
                    set par_list to parse_list_spec(par_arguments[par_index + 1])
                    if par_list.ok is no then
                        set par_options.errors to push(par_options.errors, par_list.message)
                    else
                        set par_options to add_parameter(par_options, par_list.spec)
                    end
                    set par_index to par_index + 1
                else if par_index + 2 < length(par_arguments) then
                    set par_name to par_arguments[par_index + 1]
                    set par_values to par_arguments[par_index + 2]
                    set par_options to add_parameter(par_options, parameter_list(par_name, split_list(par_values)))
                    set par_index to par_index + 2
                else
                    set par_options.errors to push(par_options.errors, "--parameter-list needs NAME and VALUES")
                end
            else if text.starts_with(par_argument, "--parameter-list=") then
                set par_list to parse_list_spec(text.slice(par_argument, 17, length(par_argument) - 17))
                if par_list.ok is no then
                    set par_options.errors to push(par_options.errors, par_list.message)
                else
                    set par_options to add_parameter(par_options, par_list.spec)
                end
            else if par_argument is "--parameter-scan" or par_argument is "-P" then
                if par_index + 1 < length(par_arguments) and text.contains(par_arguments[par_index + 1], "=") is yes then
                    set par_scan to parse_scan_spec(par_arguments[par_index + 1])
                    if par_scan.ok is no then
                        set par_options.errors to push(par_options.errors, par_scan.message)
                    else
                        set par_options to add_parameter(par_options, par_scan.spec)
                    end
                    set par_index to par_index + 1
                else if par_index + 3 < length(par_arguments) then
                    set par_name to par_arguments[par_index + 1]
                    set par_from to par_arguments[par_index + 2]
                    set par_to to par_arguments[par_index + 3]
                    set par_options to add_parameter(par_options, parameter_scan(par_name, par_from, par_to, nothing))
                    set par_index to par_index + 3
                else
                    set par_options.errors to push(par_options.errors, "--parameter-scan needs NAME, MIN and MAX")
                end
            else if text.starts_with(par_argument, "--parameter-scan=") then
                set par_scan to parse_scan_spec(text.slice(par_argument, 17, length(par_argument) - 17))
                if par_scan.ok is no then
                    set par_options.errors to push(par_options.errors, par_scan.message)
                else
                    set par_options to add_parameter(par_options, par_scan.spec)
                end
            else if par_argument is "--parameter-step-size" or par_argument is "-D" or par_argument is "--parameter-step" then
                if par_index + 1 < length(par_arguments) then
                    set par_index to par_index + 1
                    set par_parsed to parse_number_option(par_arguments[par_index], par_options.parameter_step, par_options.errors, "--parameter-step-size")
                    set par_options.parameter_step to par_parsed.value
                    set par_options.errors to par_parsed.errors
                else
                    set par_options.errors to push(par_options.errors, "--parameter-step-size needs a value")
                end
            else if text.starts_with(par_argument, "--parameter-step-size=") then
                set par_parsed to parse_number_option(text.slice(par_argument, 22, length(par_argument) - 22), par_options.parameter_step, par_options.errors, "--parameter-step-size")
                set par_options.parameter_step to par_parsed.value
                set par_options.errors to par_parsed.errors
            else if text.starts_with(par_argument, "--parameter-step=") then
                set par_parsed to parse_number_option(text.slice(par_argument, 17, length(par_argument) - 17), par_options.parameter_step, par_options.errors, "--parameter-step-size")
                set par_options.parameter_step to par_parsed.value
                set par_options.errors to par_parsed.errors
            else if par_argument is "--output" or par_argument is "-o" then
                if par_index + 1 < length(par_arguments) then
                    set par_index to par_index + 1
                    set par_format to parse_output_format(par_arguments[par_index], par_options.errors)
                    set par_options.output to par_format.value
                    set par_options.errors to par_format.errors
                else
                    set par_options.errors to push(par_options.errors, "--output needs a format")
                end
            else if text.starts_with(par_argument, "--output=") then
                set par_format to parse_output_format(text.slice(par_argument, 9, length(par_argument) - 9), par_options.errors)
                set par_options.output to par_format.value
                set par_options.errors to par_format.errors
            else if par_argument is "--export" then
                if par_index + 1 < length(par_arguments) then
                    set par_index to par_index + 1
                    set par_options.export_path to par_arguments[par_index]
                else
                    set par_options.errors to push(par_options.errors, "--export needs a path")
                end
            else if text.starts_with(par_argument, "--export=") then
                set par_options.export_path to text.slice(par_argument, 9, length(par_argument) - 9)
            else if par_argument is "--export-json" or par_argument is "--export-csv" or par_argument is "--export-markdown" then
                if par_index + 1 < length(par_arguments) then
                    set par_index to par_index + 1
                    set par_options.export_path to par_arguments[par_index]
                    if par_argument is "--export-json" then
                        set par_options.export_format to "json"
                    else if par_argument is "--export-csv" then
                        set par_options.export_format to "csv"
                    else
                        set par_options.export_format to "markdown"
                    end
                else
                    set par_options.errors to push(par_options.errors, par_argument + " needs a path")
                end
            else if text.starts_with(par_argument, "--export-json=") then
                set par_options.export_path to text.slice(par_argument, 14, length(par_argument) - 14)
                set par_options.export_format to "json"
            else if text.starts_with(par_argument, "--export-csv=") then
                set par_options.export_path to text.slice(par_argument, 13, length(par_argument) - 13)
                set par_options.export_format to "csv"
            else if text.starts_with(par_argument, "--export-markdown=") then
                set par_options.export_path to text.slice(par_argument, 17, length(par_argument) - 17)
                set par_options.export_format to "markdown"
            else if par_argument is "--replay" or par_argument is "--input" or par_argument is "--measurements" then
                if par_index + 1 < length(par_arguments) then
                    set par_index to par_index + 1
                    set par_options.replay to par_arguments[par_index]
                else
                    set par_options.errors to push(par_options.errors, par_argument + " needs a path")
                end
            else if text.starts_with(par_argument, "--replay=") then
                set par_options.replay to text.slice(par_argument, 9, length(par_argument) - 9)
            else if text.starts_with(par_argument, "--input=") then
                set par_options.replay to text.slice(par_argument, 8, length(par_argument) - 8)
            else if text.starts_with(par_argument, "--measurements=") then
                set par_options.replay to text.slice(par_argument, 15, length(par_argument) - 15)
            else if text.starts_with(par_argument, "--setup=") then
                set par_options.setup to text.slice(par_argument, 8, length(par_argument) - 8)
            else if text.starts_with(par_argument, "--prepare=") then
                set par_options.prepare to text.slice(par_argument, 10, length(par_argument) - 10)
            else if text.starts_with(par_argument, "--cleanup=") then
                set par_options.cleanup to text.slice(par_argument, 10, length(par_argument) - 10)
            else if text.starts_with(par_argument, "--shell=") then
                set par_options.shell to text.slice(par_argument, 8, length(par_argument) - 8)
            else if par_argument is "--setup" or par_argument is "--prepare" or par_argument is "--cleanup" or par_argument is "--shell" then
                if par_index + 1 < length(par_arguments) then
                    set par_index to par_index + 1
                    if par_argument is "--setup" then
                        set par_options.setup to par_arguments[par_index]
                    else if par_argument is "--prepare" then
                        set par_options.prepare to par_arguments[par_index]
                    else if par_argument is "--cleanup" then
                        set par_options.cleanup to par_arguments[par_index]
                    else
                        set par_options.shell to par_arguments[par_index]
                    end
                else
                    set par_options.errors to push(par_options.errors, par_argument + " needs a value")
                end
            else if par_argument is "--" then
                set par_position to par_index + 1
                while par_position < length(par_arguments)
                    set par_positionals to push(par_positionals, par_arguments[par_position])
                    set par_position to par_position + 1
                end
                set par_index to length(par_arguments)
            else if text.starts_with(par_argument, "-") is yes and length(par_argument) > 1 then
                set par_options.errors to push(par_options.errors, "unknown option: " + par_argument)
            else
                set par_positionals to push(par_positionals, par_argument)
            end
            set par_index to par_index + 1
        end
        if par_options.runs < 1 then
            set par_options.errors to push(par_options.errors, "--runs must be at least 1")
        end
        if par_options.warmup < 0 then
            set par_options.errors to push(par_options.errors, "--warmup cannot be negative")
        end
        if par_options.retries < 0 then
            set par_options.errors to push(par_options.errors, "--retries cannot be negative")
        end
        if par_options.lock_timeout < 0 then
            set par_options.errors to push(par_options.errors, "--lock-timeout cannot be negative")
        end
        if par_options.timeout is not nothing then
            if par_options.timeout < 0 then
                set par_options.errors to push(par_options.errors, "--timeout cannot be negative")
            end
        end
        if par_options.time_limit is not nothing then
            if par_options.time_limit < 0 then
                set par_options.errors to push(par_options.errors, "--time-limit cannot be negative")
            end
        end
        if par_options.cwd is not nothing then
            if text.trim(to_text(par_options.cwd)) is "" then
                set par_options.errors to push(par_options.errors, "--cwd needs a non-empty path")
            end
        end
        if par_options.history_limit < 1 then
            set par_options.errors to push(par_options.errors, "--history-limit must be at least 1")
        end
        if par_options.state_max_runs is not nothing then
            if par_options.state_max_runs < 1 then
                set par_options.errors to push(par_options.errors, "--state-max-runs must be at least 1")
            else if par_options.state_max_runs > STORE_HISTORY_LIMIT then
                set par_options.errors to push(par_options.errors, "--state-max-runs cannot exceed " + to_text(STORE_HISTORY_LIMIT))
            end
        end
        if par_options.max_regression is not nothing then
            if par_options.max_regression < 0 then
                set par_options.errors to push(par_options.errors, "--max-regression cannot be negative")
            end
        end
        if par_options.state is not nothing then
            if text.trim(par_options.state) is "" then
                set par_options.errors to push(par_options.errors, "--state needs a non-empty path")
            end
        end
        if par_options.baseline is not nothing then
            if text.trim(par_options.baseline) is "" then
                set par_options.errors to push(par_options.errors, "--baseline needs a non-empty path")
            end
        end
        if par_options.replay is not nothing then
            if text.trim(to_text(par_options.replay)) is "" then
                set par_options.errors to push(par_options.errors, "--replay needs a non-empty path")
            end
        end
        if par_options.export_path is not nothing then
            if text.trim(to_text(par_options.export_path)) is "" then
                set par_options.errors to push(par_options.errors, "--export needs a non-empty path")
            end
        end
        if par_options.min_runs is not nothing then
            if par_options.min_runs < 1 then
                set par_options.errors to push(par_options.errors, "--min-runs must be at least 1")
            end
        end
        if par_options.max_runs is not nothing then
            if par_options.max_runs < 1 then
                set par_options.errors to push(par_options.errors, "--max-runs must be at least 1")
            end
        end
        if par_options.min_runs is not nothing then
            if par_options.max_runs is not nothing then
                if par_options.max_runs < par_options.min_runs then
                    set par_options.errors to push(par_options.errors, "--max-runs must be at least --min-runs")
                end
            end
        end
        if par_options.adaptive is yes and par_options.min_runs is nothing then
            set par_options.min_runs to par_options.runs
        end
        if par_options.adaptive is yes and par_options.max_runs is nothing then
            set par_options.max_runs to larger(par_options.runs, par_options.runs * 10)
        end
        set par_command_index to 0
        for each par_command in par_positionals
            set par_command_name to par_command
            if par_command_index < length(par_options.names) then
                set par_command_name to par_options.names[par_command_index]
            end
            set par_options.commands to push(par_options.commands, {command: par_command, name: par_command_name})
            set par_command_index to par_command_index + 1
        end
        give back par_options
    end
    to live_configs(lvc_specs, lvc_options)
        set lvc_configs to []
        for each lvc_spec in lvc_specs
            set lvc_config to {name: lvc_spec.name, base_name: lvc_spec.base_name, command: lvc_spec.command, params: lvc_spec.params, param_pairs: lvc_spec.param_pairs, parameter_names: lvc_spec.parameter_names, shell: lvc_options.shell, cwd: lvc_options.cwd, environment: lvc_options.environment, setup: lvc_options.setup, prepare: lvc_options.prepare, cleanup: lvc_options.cleanup, timeout: lvc_options.timeout, time_limit: lvc_options.time_limit, warmup: lvc_options.warmup, runs: lvc_options.runs, min_runs: lvc_options.min_runs, max_runs: lvc_options.max_runs, adaptive: lvc_options.adaptive, ignore_failure: lvc_options.ignore_failure, retries: lvc_options.retries}
            set lvc_configs to push(lvc_configs, lvc_config)
        end
        give back lvc_configs
    end
    to help_text(hht_marker)
        give back APP_NAME + " " + APP_VERSION + " - statistical command benchmark planner and reporter\n\nUsage:\n  rb run src/app-hyperfine.rb [options] COMMAND...\n  rb run src/app-hyperfine.rb [options] --replay FILE COMMAND...\n\nMeasurement options:\n  -r, --runs N              measured runs per benchmark (default 10)\n  -w, --warmup N            discarded warmup runs (default 3)\n      --min-runs N          enable adaptive runs with this minimum\n      --max-runs N          upper bound for adaptive runs\n      --ignore-failure      keep going when a replayed measurement fails\n      --retries N           retry failed measurements up to N times\n\nParameter sweeps:\n  -L, --parameter-list NAME VALUES       comma-separated values\n      --parameter-list NAME=V1,V2        same, inline form\n  -P, --parameter-scan NAME MIN MAX      inclusive numeric scan\n      --parameter-scan NAME=MIN:MAX:STEP same, inline form\n  -D, --parameter-step-size STEP         default scan step (default 1)\n      --parameter-step STEP          alias for --parameter-step-size\n  Use NAME placeholders in commands and names.\n\nInput and output:\n      --replay FILE         read durations from JSON or NAME,DURATION lines\n      --input FILE          alias for --replay\n      --measurements FILE   alias for --replay\n      --dry-run, --plan     print expanded commands without running\n      --output FORMAT       text, json, csv, or markdown\n      --export FILE         write the selected format to FILE\n      --export-json FILE    write JSON to FILE\n      --export-csv FILE     write CSV to FILE\n      --export-markdown FILE write Markdown to FILE\n      --json, --csv, --markdown short cuts for --output\n      --state FILE          persist run history to FILE (atomic writes)\n      --state-max-runs N    keep only the newest N runs in the state file\n      --history             show saved run history (no COMMAND needed)\n      --history-limit N     number of history entries to show (default 10)\n      --check-state         validate the state file and report its health\n      --lock-status         show the advisory lock owner (no COMMAND needed)\n      --unlock              remove a stale advisory lock (never a live owner)\n      --baseline FILE       compare against a saved state or JSON report\n      --fail-on-regression  mark the result failed when slower than the baseline\n      --max-regression PCT  allowed slowdown before a regression (default 0)\n  -n, --name NAME           name for the corresponding command\n      --command-name NAME   alias for --name\n\nOther:\n      --setup CMD, --prepare CMD, --cleanup CMD  recorded lifecycle commands\n      --shell CMD           requested shell (live execution is blocked)\n      --no-lock             skip the advisory state lock\n      --lock-timeout N      seconds to wait for the state lock (default 0)\n  -q, --quiet               suppress report output (state still saved)\n  -h, --help                show this help\n  -V, --version             show the version\n\nRedblue has no process-execution API, so live commands cannot be timed in-process.\nUse --dry-run to inspect a sweep and --replay FILE to analyse measurements\ncollected by another tool. See docs/ledger/app-hyperfine.md (HF-001)."
    end
    // ---- top-level CLI execution --------------------------------------------
    to run_cli(hrc2_options)
        import hyperfine_store
        import hyperfine_runner
        if hrc2_options.help is yes then
            give back {ok: yes, output: help_text(0), report: nothing, errors: [], message: ""}
        end
        if hrc2_options.version is yes then
            give back {ok: yes, output: APP_NAME + " " + APP_VERSION, report: nothing, errors: [], message: ""}
        end
        if length(hrc2_options.errors) > 0 then
            give back {ok: no, output: "", report: nothing, errors: hrc2_options.errors, message: text.join(hrc2_options.errors, "; ")}
        end
        set hrc2_state_path to hrc2_options.state
        if hrc2_state_path is nothing then
            if hrc2_options.history is yes or hrc2_options.lock_status is yes or hrc2_options.unlock is yes or hrc2_options.check_state is yes then
                set hrc2_state_path to hyperfine_store.default_state_path()
            end
        end
        if hrc2_options.check_state is yes then
            set hrc2_health to hyperfine_store.state_health(hrc2_state_path)
            if hrc2_health.ok is no then
                give back {ok: no, output: "", report: nothing, errors: [{name: "state", message: hrc2_health.message}], message: hrc2_health.message, state_path: hrc2_state_path}
            end
            set hrc2_health_lines to ["State: " + hrc2_state_path, "Status: " + hrc2_health.status, "Format: " + hrc2_health.format, "Runs: " + to_text(hrc2_health.runs), "Bytes: " + to_text(hrc2_health.bytes)]
            if hrc2_health.checksum is not "" then
                set hrc2_health_lines to push(hrc2_health_lines, "Checksum: " + hrc2_health.checksum)
            end
            if hrc2_health.message is not "" then
                set hrc2_health_lines to push(hrc2_health_lines, hrc2_health.message)
            end
            give back {ok: yes, output: text.join(hrc2_health_lines, "\n"), report: nothing, errors: [], message: "", state_path: hrc2_state_path}
        end
        if hrc2_options.lock_status is yes then
            set hrc2_lock_path to hyperfine_store.lock_path_for(hrc2_state_path)
            set hrc2_status to hyperfine_store.lock_status(hrc2_lock_path)
            if hrc2_status.ok is no then
                give back {ok: no, output: "", report: nothing, errors: [{name: "lock", message: hrc2_status.error}], message: hrc2_status.error, state_path: hrc2_state_path}
            end
            if hrc2_status.present is no then
                give back {ok: yes, output: "No lock held for " + hrc2_state_path + ".", report: nothing, errors: [], message: "", state_path: hrc2_state_path}
            end
            set hrc2_status_name to "live"
            if hrc2_status.stale is yes then
                set hrc2_status_name to "stale"
            end
            set hrc2_status_lines to ["Lock: " + hrc2_lock_path, "Status: " + hrc2_status_name, "PID: " + to_text(hrc2_status.pid), "Session: " + hrc2_status.session, "Age: " + to_text(hrc2_status.age) + "s", "Beats: " + to_text(hrc2_status.beats)]
            if hrc2_status.started_at is not "" then
                set hrc2_status_lines to push(hrc2_status_lines, "Started: " + hrc2_status.started_at)
            end
            give back {ok: yes, output: text.join(hrc2_status_lines, "\n"), report: nothing, errors: [], message: "", state_path: hrc2_state_path}
        end
        if hrc2_options.unlock is yes then
            set hrc2_lock_path to hyperfine_store.lock_path_for(hrc2_state_path)
            set hrc2_status to hyperfine_store.lock_status(hrc2_lock_path)
            if hrc2_status.ok is yes and hrc2_status.present is no then
                give back {ok: yes, output: "No lock held for " + hrc2_state_path + ".", report: nothing, errors: [], message: "", state_path: hrc2_state_path}
            end
            if hrc2_status.ok is yes and hrc2_status.stale is no then
                set hrc2_live_error to "lock is held by a live owner (pid " + to_text(hrc2_status.pid) + ")"
                give back {ok: no, output: "", report: nothing, errors: [{name: "lock", message: hrc2_live_error}], message: hrc2_live_error, state_path: hrc2_state_path}
            end
            set hrc2_removed to hyperfine_store.remove_stale_lock(hrc2_lock_path)
            if hrc2_removed.ok is no then
                give back {ok: no, output: "", report: nothing, errors: [{name: "lock", message: hrc2_removed.error}], message: hrc2_removed.error, state_path: hrc2_state_path}
            end
            give back {ok: yes, output: "Removed stale lock " + hrc2_lock_path + ".", report: nothing, errors: [], message: "", state_path: hrc2_state_path}
        end
        if hrc2_options.history is yes and length(hrc2_options.commands) is 0 then
            set hrc2_history_loaded to hyperfine_store.load_state(hrc2_state_path)
            set hrc2_history_output to hyperfine_store.render_history(hrc2_history_loaded.state, hrc2_options.history_limit)
            if hrc2_history_loaded.status is "recovered" then
                set hrc2_history_output to hrc2_history_output + "\n\n" + hrc2_history_loaded.message
            else if hrc2_history_loaded.status is "reset" then
                set hrc2_history_output to hrc2_history_output + "\n\n" + hrc2_history_loaded.message
            end
            give back {ok: yes, output: hrc2_history_output, report: nothing, errors: [], message: "", state: hrc2_history_loaded.state, state_status: hrc2_history_loaded.status, state_path: hrc2_state_path}
        end
        if length(hrc2_options.commands) is 0 then
            give back {ok: no, output: "", report: nothing, errors: [], message: "no command given"}
        end
        set hrc2_built to build_specs(hrc2_options)
        if hrc2_built.ok is no then
            give back {ok: no, output: "", report: nothing, errors: [], message: hrc2_built.message}
        end
        set hrc2_options.parameter_names to hrc2_built.names
        if hrc2_options.dry_run is yes then
            give back {ok: yes, output: render_plan(hrc2_built.specs, hrc2_options), report: nothing, errors: [], message: ""}
        end
        set hrc2_runner to record_field(hrc2_options, "runner")
        if hrc2_options.replay is nothing and hrc2_runner is nothing then
            set hrc2_blocked to "live command execution is unavailable in Redblue core; use --dry-run or --replay FILE (see [BLOCKED_BY_CORE] HF-001)"
            give back {ok: no, output: "", report: nothing, errors: [{name: "app-hyperfine", message: hrc2_blocked}], message: hrc2_blocked}
        end
        set hrc2_loaded to nothing
        if hrc2_options.replay is not nothing then
            set hrc2_loaded to load_replay(hrc2_options.replay)
            if hrc2_loaded.ok is no then
                give back {ok: no, output: "", report: nothing, errors: [{name: "replay", message: hrc2_loaded.message}], message: hrc2_loaded.message}
            end
        end
        set hrc2_locked to no
        set hrc2_session to ""
        set hrc2_lock_path to ""
        if hrc2_state_path is not nothing then
            if hrc2_options.no_lock is no then
                set hrc2_lock_path to hyperfine_store.lock_path_for(hrc2_state_path)
                set hrc2_session to to_text(hyperfine_store.current_pid()) + "-" + to_text(time.now().nanoseconds)
                set hrc2_lock to hyperfine_store.acquire_lock_with_wait(hrc2_lock_path, hyperfine_store.current_pid(), hrc2_session, hrc2_options.lock_timeout)
                if hrc2_lock.ok is no then
                    give back {ok: no, output: "", report: nothing, errors: [{name: "lock", message: hrc2_lock.error}], message: hrc2_lock.error}
                end
                set hrc2_locked to yes
            end
        end
        set hrc2_state_loaded to nothing
        set hrc2_state to nothing
        if hrc2_state_path is not nothing then
            set hrc2_state_loaded to hyperfine_store.load_state(hrc2_state_path)
            set hrc2_state to hrc2_state_loaded.state
        end
        set hrc2_entries to []
        set hrc2_baseline_message to ""
        set hrc2_want_compare to no
        if hrc2_options.baseline is not nothing then
            set hrc2_want_compare to yes
        end
        if hrc2_options.fail_on_regression is yes then
            set hrc2_want_compare to yes
        end
        if hrc2_options.max_regression is not nothing then
            set hrc2_want_compare to yes
        end
        if hrc2_want_compare is yes then
            if hrc2_options.baseline is not nothing then
                set hrc2_baseline_read to hyperfine_store.read_bounded(hrc2_options.baseline, 16777216)
                if hrc2_baseline_read.ok is no then
                    if hrc2_locked is yes then
                        hyperfine_store.release_lock(hrc2_lock_path, hyperfine_store.current_pid(), hrc2_session)
                    end
                    give back {ok: no, output: "", report: nothing, errors: [{name: "baseline", message: hrc2_baseline_read.error}], message: hrc2_baseline_read.error}
                end
                set hrc2_baseline_parsed to hyperfine_store.baseline_parse(hrc2_baseline_read.text)
                if hrc2_baseline_parsed.ok is no then
                    if hrc2_locked is yes then
                        hyperfine_store.release_lock(hrc2_lock_path, hyperfine_store.current_pid(), hrc2_session)
                    end
                    give back {ok: no, output: "", report: nothing, errors: [{name: "baseline", message: hrc2_baseline_parsed.message}], message: hrc2_baseline_parsed.message}
                end
                set hrc2_entries to hrc2_baseline_parsed.entries
            else if hrc2_state is not nothing then
                set hrc2_entries to hyperfine_store.baseline_from_state(hrc2_state)
                if length(hrc2_entries) is 0 then
                    set hrc2_baseline_message to "no previous run available for baseline comparison"
                end
            end
            if length(hrc2_entries) is 0 then
                if hrc2_options.fail_on_regression is yes or hrc2_options.max_regression is not nothing then
                    if hrc2_locked is yes then
                        hyperfine_store.release_lock(hrc2_lock_path, hyperfine_store.current_pid(), hrc2_session)
                    end
                    give back {ok: no, output: "", report: nothing, errors: [{name: "baseline", message: "no baseline available for regression check"}], message: "no baseline available for regression check"}
                end
            end
        end
        if hrc2_options.replay is nothing then
            set hrc2_live to hyperfine_runner.runner_run_benchmarks(live_configs(hrc2_built.specs, hrc2_options), hrc2_runner, hrc2_options.progress)
            set hrc2_run to {ok: hrc2_live.ok, results: hrc2_live.results, errors: hrc2_live.errors}
        else
            set hrc2_source to measurement_source(hrc2_loaded.flat, hrc2_loaded.by_name)
            set hrc2_run to run_benchmarks(hrc2_built.specs, hrc2_options, hrc2_source)
        end
        set hrc2_report to build_report(hrc2_run.results, hrc2_options)
        set hrc2_report.errors to hrc2_run.errors
        set hrc2_threshold to 0
        if hrc2_options.max_regression is not nothing then
            set hrc2_threshold to hrc2_options.max_regression
        end
        set hrc2_comparison to nothing
        if length(hrc2_entries) > 0 then
            set hrc2_comparison to hyperfine_store.compare_report(hrc2_report, hrc2_entries, hrc2_threshold)
            set hrc2_report to attach_baseline(hrc2_report, hrc2_comparison)
        end
        set hrc2_ok to hrc2_run.ok
        set hrc2_errors to hrc2_run.errors
        if hrc2_comparison is not nothing then
            if length(hrc2_comparison.regressions) > 0 then
                if hrc2_options.fail_on_regression is yes or hrc2_options.max_regression is not nothing then
                    set hrc2_ok to no
                    for each hrc2_reg in hrc2_comparison.regressions
                        set hrc2_errors to push(hrc2_errors, {name: hrc2_reg, message: "regression against baseline"})
                    end
                end
            end
        end
        set hrc2_notices to []
        if hrc2_state_loaded is not nothing then
            if hrc2_state_loaded.status is "recovered" then
                set hrc2_notices to push(hrc2_notices, hrc2_state_loaded.message)
            else if hrc2_state_loaded.status is "reset" then
                set hrc2_notices to push(hrc2_notices, hrc2_state_loaded.message)
            end
        end
        if hrc2_locked is yes then
            set hrc2_heartbeat to hyperfine_store.heartbeat_lock(hrc2_lock_path, hyperfine_store.current_pid(), hrc2_session)
            if hrc2_heartbeat.ok is no then
                set hrc2_ok to no
                set hrc2_notices to push(hrc2_notices, "cannot refresh lock: " + hrc2_heartbeat.error)
                set hrc2_errors to push(hrc2_errors, {name: "lock", message: hrc2_heartbeat.error})
            end
        end
        set hrc2_saved to nothing
        if hrc2_state is not nothing then
            if hrc2_state_loaded.reset is yes or hrc2_state_loaded.recovered is yes then
                set hrc2_quarantined to hyperfine_store.quarantine_state(hrc2_state_path)
                if hrc2_quarantined.message is not "" then
                    set hrc2_notices to push(hrc2_notices, hrc2_quarantined.message)
                end
            end
            set hrc2_epoch to time.now().seconds
            set hrc2_label to time.format(hrc2_epoch, "%Y-%m-%d %H:%M:%S")
            if hrc2_options.state_max_runs is not nothing then
                set hrc2_state to hyperfine_store.state_add_run_limited(hrc2_state, hrc2_report, hrc2_epoch, hrc2_label, hrc2_options.state_max_runs)
            else
                set hrc2_state to hyperfine_store.state_add_run(hrc2_state, hrc2_report, hrc2_epoch, hrc2_label)
            end
            set hrc2_saved to hyperfine_store.save_state(hrc2_state_path, hrc2_state)
            if hrc2_saved.ok is no then
                set hrc2_ok to no
                set hrc2_notices to push(hrc2_notices, "cannot save state: " + hrc2_saved.error)
                set hrc2_errors to push(hrc2_errors, {name: "state", message: hrc2_saved.error})
            else
                set hrc2_notices to push(hrc2_notices, "Saved history to " + hrc2_state_path)
            end
        end
        if hrc2_baseline_message is not "" then
            set hrc2_notices to push(hrc2_notices, hrc2_baseline_message)
        end
        if hrc2_locked is yes then
            hyperfine_store.release_lock(hrc2_lock_path, hyperfine_store.current_pid(), hrc2_session)
        end
        set hrc2_output to export_report(hrc2_report, hrc2_options.output)
        if length(hrc2_notices) > 0 then
            set hrc2_output to hrc2_output + "\n\n" + text.join(hrc2_notices, "\n")
        end
        if hrc2_options.quiet is yes then
            set hrc2_output to ""
        end
        give back {ok: hrc2_ok, output: hrc2_output, report: hrc2_report, errors: hrc2_errors, message: "", state: hrc2_state, state_path: hrc2_state_path, comparison: hrc2_comparison, notices: hrc2_notices}
    end
    to main(mna_arguments)
        set mna_options to parse_args(mna_arguments)
        set mna_result to run_cli(mna_options)
        if mna_options.help is yes or mna_options.version is yes then
            say mna_result.output
            give back mna_result
        end
        if mna_result.ok is no and mna_result.report is nothing then
            if mna_result.message is not "" then
                console.error("Error: " + mna_result.message)
            end
            for each mna_error in mna_result.errors
                if is_record(mna_error) then
                    console.error("Error: " + text_or(record_field(mna_error, "message"), to_text(mna_error)))
                else
                    console.error("Error: " + to_text(mna_error))
                end
            end
            give back mna_result
        end
        if mna_options.export_path is not nothing and mna_result.report is not nothing then
            set mna_format to mna_options.export_format
            if mna_format is nothing then
                set mna_format to normalize_format(path.extension(mna_options.export_path))
                if mna_format is "text" then
                    set mna_format to normalize_format(mna_options.output)
                end
            end
            set mna_content to export_report(mna_result.report, mna_format)
            set mna_written to hyperfine_store.write_atomic_fresh(mna_options.export_path, mna_content)
            if mna_written.ok is yes then
                if mna_options.quiet is no then
                    say "Exported " + mna_format + " report to " + mna_options.export_path
                end
            else
                set mna_export_error to "cannot write " + mna_options.export_path + ": " + mna_written.error
                console.error("Error: " + mna_export_error)
                set mna_result.ok to no
                set mna_result.message to mna_export_error
                set mna_result.errors to push(mna_result.errors, {name: "export", message: mna_export_error})
            end
        end
        if mna_result.output is not "" then
            say mna_result.output
        end
        give back mna_result
    end
    export all
end
