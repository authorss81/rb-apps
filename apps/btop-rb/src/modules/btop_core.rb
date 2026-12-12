// Btop-rb core: /proc collectors, sparkline history, and a multi-panel TUI.
//
// Everything here is a pure function over either a fixture string or a plain
// record, so the renderer and history logic can be tested without sleeping or
// depending on live machine values.
//
// Redblue functions share one global variable scope, so every function prefixes
// its locals with a short name to avoid clobbering a caller across a call.
import BtopState
constant APP_NAME to "btop-rb"
constant APP_VERSION to "0.2.0"
constant MAX_FINITE_NUMBER to 1.7976931348623157e308
constant SPARK_LEVELS to ["▁", "▂", "▃", "▄", "▅", "▆", "▇", "█"]
constant ASCII_LEVELS to [".", ":", "-", "=", "+", "*", "#", "@"]
// ---- Shared helpers ------------------------------------------------------
to is_not_empty(ine_value)
    give back ine_value is not ""
end
to is_digits(idg_value)
    if is_text(idg_value) is no then
        give back no
    end
    give back regex.is_match(idg_value, "^[0-9]+$")
end
to number_or(nor_value, nor_fallback)
    if is_number(nor_value) then
        if nor_value > MAX_FINITE_NUMBER or nor_value < -MAX_FINITE_NUMBER then
            give back nor_fallback
        end
        give back nor_value
    end
    if is_text(nor_value) is no then
        give back nor_fallback
    end
    set nor_text to text.trim(nor_value)
    if regex.is_match(nor_text, "^[+-]?[0-9]+(\\.[0-9]+)?$") then
        set nor_number to nothing
        try
            set nor_number to to_number(nor_text)
        catch nor_error
            set nor_number to nothing
        end
        if nor_number is nothing then
            give back nor_fallback
        end
        if nor_number > MAX_FINITE_NUMBER or nor_number < -MAX_FINITE_NUMBER then
            give back nor_fallback
        end
        give back nor_number
    end
    give back nor_fallback
end
to nonnegative(nng_value)
    if nng_value < 0 then
        give back 0
    end
    give back nng_value
end
to is_task_counts(itc_value)
    give back regex.is_match(itc_value, "^[0-9]+/[0-9]+$")
end
to split_lines(sln_value)
    if is_text(sln_value) is no then
        give back []
    end
    give back text.split(sln_value, "\n")
end
to split_words(swd_value)
    if is_text(swd_value) is no then
        give back []
    end
    set swd_normalized to text.replace(swd_value, "\t", " ")
    set swd_normalized to text.replace(swd_normalized, "\r", " ")
    set swd_normalized to text.replace(swd_normalized, "\n", " ")
    give back filter(text.split(swd_normalized, " "), is_not_empty)
end
to has_negative_number(hnn_text)
    for each hnn_word in split_words(hnn_text)
        set hnn_number to number_or(hnn_word, nothing)
        if hnn_number is not nothing then
            if hnn_number < 0 then
                give back yes
            end
        end
    end
    give back no
end
to split_key_value(skv_line)
    if is_text(skv_line) is no then
        give back {key: "", value: ""}
    end
    set skv_separator to text.index_of(skv_line, ":")
    if skv_separator is nothing then
        give back {key: "", value: ""}
    end
    set skv_key to text.trim(text.slice(skv_line, 0, skv_separator))
    set skv_value to text.trim(text.slice(skv_line, skv_separator + 1, length(skv_line) - skv_separator - 1))
    give back {key: skv_key, value: skv_value}
end
to number_at(nat_words, nat_index)
    if nat_index < length(nat_words) then
        give back number_or(nat_words[nat_index], 0)
    end
    give back 0
end
to text_at(tat_words, tat_index, tat_fallback)
    if tat_index < length(tat_words) then
        give back tat_words[tat_index]
    end
    give back tat_fallback
end
to clamp(clp_value, clp_low, clp_high)
    if clp_value < clp_low then
        give back clp_low
    end
    if clp_value > clp_high then
        give back clp_high
    end
    give back clp_value
end
to smaller(sml_left, sml_right)
    if sml_left < sml_right then
        give back sml_left
    end
    give back sml_right
end
to larger(lrg_left, lrg_right)
    if lrg_left > lrg_right then
        give back lrg_left
    end
    give back lrg_right
end
to refresh_limit_reached(rlr_refreshes, rlr_max)
    if rlr_max <= 0 then
        give back no
    end
    give back rlr_refreshes >= rlr_max
end
to drop_first(dfr_values)
    set dfr_out to []
    set dfr_index to 0
    for each dfr_value in dfr_values
        if dfr_index >= 1 then
            set dfr_out to push(dfr_out, dfr_value)
        end
        set dfr_index to dfr_index + 1
    end
    give back dfr_out
end
to repeat_text(rpt_character, rpt_count)
    set rpt_out to ""
    set rpt_index to 0
    while rpt_index < rpt_count
        set rpt_out to rpt_out + rpt_character
        set rpt_index to rpt_index + 1
    end
    give back rpt_out
end
// ---- Formatting ----------------------------------------------------------
to format_decimal(fdc_value, fdc_places)
    set fdc_factor to 1
    repeat fdc_places times
        set fdc_factor to fdc_factor * 10
    end
    give back to_text(math.round(fdc_value * fdc_factor) / fdc_factor)
end
to format_size(fsz_kilobytes)
    set fsz_amount to clamp(fsz_kilobytes, 0, 1000000000000)
    if fsz_amount >= 1048576 then
        give back format_decimal(fsz_amount / 1048576, 1) + " GB"
    end
    if fsz_amount >= 1024 then
        give back format_decimal(fsz_amount / 1024, 1) + " MB"
    end
    give back to_text(math.floor(fsz_amount)) + " kB"
end
to format_duration(fdu_seconds)
    set fdu_total to math.floor(clamp(fdu_seconds, 0, 1000000000))
    set fdu_days to math.floor(fdu_total / 86400)
    set fdu_hours to math.floor(fdu_total % 86400 / 3600)
    set fdu_minutes to math.floor(fdu_total % 3600 / 60)
    set fdu_secs to fdu_total % 60
    if fdu_days > 0 then
        give back to_text(fdu_days) + "d " + to_text(fdu_hours) + "h " + to_text(fdu_minutes) + "m"
    end
    if fdu_hours > 0 then
        give back to_text(fdu_hours) + "h " + to_text(fdu_minutes) + "m"
    end
    if fdu_minutes > 0 then
        give back to_text(fdu_minutes) + "m " + to_text(fdu_secs) + "s"
    end
    give back to_text(fdu_secs) + "s"
end
// ---- /proc/stat and CPU usage -------------------------------------------
to parse_cpu_line(pcl_line)
    set pcl_words to split_words(pcl_line)
    set pcl_cpu to {name: text_at(pcl_words, 0, "cpu"), user: nonnegative(number_at(pcl_words, 1)), nice: nonnegative(number_at(pcl_words, 2)), system: nonnegative(number_at(pcl_words, 3)), idle: nonnegative(number_at(pcl_words, 4)), iowait: nonnegative(number_at(pcl_words, 5)), irq: nonnegative(number_at(pcl_words, 6)), softirq: nonnegative(number_at(pcl_words, 7)), steal: nonnegative(number_at(pcl_words, 8)), guest: nonnegative(number_at(pcl_words, 9)), guest_nice: nonnegative(number_at(pcl_words, 10)), total: 0, busy: 0}
    set pcl_cpu.total to pcl_cpu.user + pcl_cpu.nice + pcl_cpu.system + pcl_cpu.idle + pcl_cpu.iowait + pcl_cpu.irq + pcl_cpu.softirq + pcl_cpu.steal
    set pcl_cpu.busy to pcl_cpu.user + pcl_cpu.nice + pcl_cpu.system + pcl_cpu.irq + pcl_cpu.softirq + pcl_cpu.steal
    give back pcl_cpu
end
to cpu_usage(cus_previous, cus_current)
    set cus_total_delta to cus_current.total - cus_previous.total
    if cus_total_delta <= 0 then
        give back 0
    end
    set cus_idle_before to cus_previous.idle + cus_previous.iowait
    set cus_idle_after to cus_current.idle + cus_current.iowait
    set cus_idle_delta to cus_idle_after - cus_idle_before
    if cus_idle_delta < 0 then
        set cus_idle_delta to 0
    end
    give back clamp((cus_total_delta - cus_idle_delta) / cus_total_delta * 100, 0, 100)
end
to zero_cpu(zcp_name)
    give back {name: zcp_name, user: 0, nice: 0, system: 0, idle: 0, iowait: 0, irq: 0, softirq: 0, steal: 0, guest: 0, guest_nice: 0, total: 0, busy: 0}
end
to add_cpu(acp_left, acp_right)
    set acp_out to {name: acp_left.name, user: acp_left.user + acp_right.user, nice: acp_left.nice + acp_right.nice, system: acp_left.system + acp_right.system, idle: acp_left.idle + acp_right.idle, iowait: acp_left.iowait + acp_right.iowait, irq: acp_left.irq + acp_right.irq, softirq: acp_left.softirq + acp_right.softirq, steal: acp_left.steal + acp_right.steal, guest: acp_left.guest + acp_right.guest, guest_nice: acp_left.guest_nice + acp_right.guest_nice, total: 0, busy: 0}
    set acp_out.total to acp_out.user + acp_out.nice + acp_out.system + acp_out.idle + acp_out.iowait + acp_out.irq + acp_out.softirq + acp_out.steal
    set acp_out.busy to acp_out.user + acp_out.nice + acp_out.system + acp_out.irq + acp_out.softirq + acp_out.steal
    give back acp_out
end
to find_core(fcr_cores, fcr_name)
    for each fcr_core in fcr_cores
        if fcr_core.name is fcr_name then
            give back fcr_core
        end
    end
    give back nothing
end
to parse_cpu_lines(pcs_lines)
    if is_list(pcs_lines) is no then
        give back {aggregate: zero_cpu("cpu"), cores: [], duplicate_aggregate: no, duplicate_cores: no}
    end
    set pcs_aggregate to nothing
    set pcs_cores to []
    set pcs_duplicate_aggregate to no
    set pcs_duplicate_cores to no
    for each pcs_line in pcs_lines
        set pcs_words to split_words(pcs_line)
        if length(pcs_words) > 0 then
            if text.starts_with(pcs_words[0], "cpu") then
                if pcs_words[0] is "cpu" then
                    if pcs_aggregate is not nothing then
                        set pcs_duplicate_aggregate to yes
                    end
                    set pcs_aggregate to parse_cpu_line(pcs_line)
                else
                    if find_core(pcs_cores, pcs_words[0]) is not nothing then
                        set pcs_duplicate_cores to yes
                    end
                    set pcs_cores to push(pcs_cores, parse_cpu_line(pcs_line))
                end
            end
        end
    end
    if pcs_aggregate is nothing then
        set pcs_aggregate to zero_cpu("cpu")
        for each pcs_core in pcs_cores
            set pcs_aggregate to add_cpu(pcs_aggregate, pcs_core)
        end
    end
    give back {aggregate: pcs_aggregate, cores: pcs_cores, duplicate_aggregate: pcs_duplicate_aggregate, duplicate_cores: pcs_duplicate_cores}
end
to core_usages(cusg_previous, cusg_current)
    set cusg_out to []
    for each cusg_core in cusg_current
        set cusg_prior to find_core(cusg_previous, cusg_core.name)
        set cusg_usage to 0
        if cusg_prior is not nothing then
            set cusg_usage to cpu_usage(cusg_prior, cusg_core)
        end
        set cusg_out to push(cusg_out, {name: cusg_core.name, usage: cusg_usage})
    end
    give back cusg_out
end
// ---- /proc/meminfo -------------------------------------------------------
to parse_meminfo(pmi_value)
    set pmi_memory to {total: 0, free: 0, available: 0, buffers: 0, cached: 0, sreclaimable: 0, shmem: 0, swap_total: 0, swap_free: 0, used: 0, used_percent: 0, available_percent: 0, cache: 0, swap_used: 0, swap_percent: 0}
    for each pmi_line in split_lines(pmi_value)
        set pmi_pair to split_key_value(pmi_line)
        set pmi_key to pmi_pair.key
        set pmi_words to split_words(pmi_pair.value)
        if length(pmi_words) > 0 then
            set pmi_amount to nonnegative(number_or(pmi_words[0], 0))
            if pmi_key is "MemTotal" then
                set pmi_memory.total to pmi_amount
            else if pmi_key is "MemFree" then
                set pmi_memory.free to pmi_amount
            else if pmi_key is "MemAvailable" then
                set pmi_memory.available to pmi_amount
            else if pmi_key is "Buffers" then
                set pmi_memory.buffers to pmi_amount
            else if pmi_key is "Cached" then
                set pmi_memory.cached to pmi_amount
            else if pmi_key is "SReclaimable" then
                set pmi_memory.sreclaimable to pmi_amount
            else if pmi_key is "Shmem" then
                set pmi_memory.shmem to pmi_amount
            else if pmi_key is "SwapTotal" then
                set pmi_memory.swap_total to pmi_amount
            else if pmi_key is "SwapFree" then
                set pmi_memory.swap_free to pmi_amount
            end
        end
    end
    if pmi_memory.available <= 0 then
        set pmi_memory.available to pmi_memory.free
    end
    set pmi_memory.used to pmi_memory.total - pmi_memory.available
    if pmi_memory.used < 0 then
        set pmi_memory.used to 0
    end
    set pmi_memory.cache to pmi_memory.buffers + pmi_memory.cached + pmi_memory.sreclaimable - pmi_memory.shmem
    if pmi_memory.cache < 0 then
        set pmi_memory.cache to 0
    end
    set pmi_memory.swap_used to pmi_memory.swap_total - pmi_memory.swap_free
    if pmi_memory.swap_used < 0 then
        set pmi_memory.swap_used to 0
    end
    if pmi_memory.total > 0 then
        set pmi_memory.used_percent to clamp(pmi_memory.used / pmi_memory.total * 100, 0, 100)
        set pmi_memory.available_percent to clamp(pmi_memory.available / pmi_memory.total * 100, 0, 100)
    end
    if pmi_memory.swap_total > 0 then
        set pmi_memory.swap_percent to clamp(pmi_memory.swap_used / pmi_memory.swap_total * 100, 0, 100)
    end
    give back pmi_memory
end
// ---- /proc/loadavg and /proc/uptime -------------------------------------
to parse_loadavg(pla_value)
    set pla_words to split_words(pla_value)
    set pla_load to {one: number_at(pla_words, 0), five: number_at(pla_words, 1), fifteen: number_at(pla_words, 2), running: 0, total_tasks: 0, last_pid: number_at(pla_words, 4)}
    set pla_counts to []
    if length(pla_words) > 3 then
        set pla_counts to text.split(pla_words[3], "/")
    end
    if length(pla_counts) > 0 then
        if is_digits(pla_counts[0]) then
            set pla_load.running to nonnegative(number_or(pla_counts[0], 0))
        end
    end
    if length(pla_counts) > 1 then
        if is_digits(pla_counts[1]) then
            set pla_load.total_tasks to nonnegative(number_or(pla_counts[1], 0))
        end
    end
    give back pla_load
end
to parse_uptime(pup_value)
    set pup_words to split_words(pup_value)
    set pup_seconds to number_at(pup_words, 0)
    if pup_seconds < 0 then
        set pup_seconds to 0
    end
    set pup_total to math.floor(pup_seconds)
    give back {seconds: pup_seconds, days: math.floor(pup_total / 86400), hours: math.floor(pup_total % 86400 / 3600), minutes: math.floor(pup_total % 3600 / 60), text: format_duration(pup_seconds)}
end
// ---- Rolling sparkline history ------------------------------------------
to initial_history(ihs_capacity)
    give back {capacity: larger(1, ihs_capacity), cpu: [], mem: [], swap: [], cores: [], baseline: nothing, session: "", started_at: time.format(time.now().seconds, "%Y-%m-%d %H:%M:%S"), saves: 0, errors: 0, loads: 0, corruptions: 0}
end
to append_sample(asp_values, asp_value, asp_capacity)
    set asp_capacity to larger(1, asp_capacity)
    set asp_out to asp_values
    set asp_out to push(asp_out, asp_value)
    while length(asp_out) > asp_capacity
        set asp_out to drop_first(asp_out)
    end
    give back asp_out
end
to update_core_history(uch_previous, uch_cores, uch_capacity)
    set uch_out to []
    for each uch_core in uch_cores
        set uch_values to []
        set uch_prior to find_core(uch_previous, uch_core.name)
        if uch_prior is not nothing then
            set uch_values to uch_prior.values
        end
        set uch_next to append_sample(uch_values, uch_core.usage, uch_capacity)
        set uch_out to push(uch_out, {name: uch_core.name, values: uch_next})
    end
    give back uch_out
end
to update_history_with_baseline(uhb_history, uhb_cpu, uhb_mem, uhb_swap, uhb_cores, uhb_baseline)
    import BtopState
    set uhb_capacity to larger(1, BtopState.field(uhb_history, "capacity", 1))
    give back {capacity: uhb_capacity, cpu: append_sample(BtopState.field(uhb_history, "cpu", []), uhb_cpu, uhb_capacity), mem: append_sample(BtopState.field(uhb_history, "mem", []), uhb_mem, uhb_capacity), swap: append_sample(BtopState.field(uhb_history, "swap", []), uhb_swap, uhb_capacity), cores: update_core_history(BtopState.field(uhb_history, "cores", []), uhb_cores, uhb_capacity), baseline: uhb_baseline, session: BtopState.field(uhb_history, "session", ""), started_at: BtopState.field(uhb_history, "started_at", ""), saves: BtopState.field(uhb_history, "saves", 0), errors: BtopState.field(uhb_history, "errors", 0), loads: BtopState.field(uhb_history, "loads", 0), corruptions: BtopState.field(uhb_history, "corruptions", 0)}
end
to update_history(uhs_history, uhs_cpu, uhs_mem, uhs_swap, uhs_cores)
    import BtopState
    give back update_history_with_baseline(uhs_history, uhs_cpu, uhs_mem, uhs_swap, uhs_cores, BtopState.field(uhs_history, "baseline", nothing))
end
to core_values(cvl_histories, cvl_name)
    for each cvl_entry in cvl_histories
        if cvl_entry.name is cvl_name then
            give back cvl_entry.values
        end
    end
    give back []
end
// ---- Snapshots and views -------------------------------------------------
to read_text_status(rts_path)
    set rts_result to {ok: no, text: "", message: ""}
    try
        set rts_text to files.read(rts_path)
        set rts_result to {ok: yes, text: rts_text, message: ""}
    catch error of Error problem
        set rts_result to {ok: no, text: "", message: problem.message}
    end
    give back rts_result
end
to proc_root_path(prp_root)
    if is_text(prp_root) is no then
        give back "/proc"
    end
    set prp_clean to text.trim(prp_root)
    if prp_clean is "" then
        set prp_clean to "/proc"
    end
    while length(prp_clean) > 1 and text.ends_with(prp_clean, "/")
        set prp_clean to text.slice(prp_clean, 0, length(prp_clean) - 1)
    end
    give back prp_clean
end
to proc_file(prf_root, prf_name)
    set prf_base to proc_root_path(prf_root)
    if prf_base is "/" then
        give back "/" + prf_name
    end
    give back prf_base + "/" + prf_name
end
to collect_snapshot_from(csf_root)
    set csf_root_path to proc_root_path(csf_root)
    set csf_stat_file to read_text_status(proc_file(csf_root_path, "stat"))
    set csf_meminfo_file to read_text_status(proc_file(csf_root_path, "meminfo"))
    set csf_load_file to read_text_status(proc_file(csf_root_path, "loadavg"))
    set csf_uptime_file to read_text_status(proc_file(csf_root_path, "uptime"))
    set csf_stat_text to csf_stat_file.text
    set csf_meminfo_text to csf_meminfo_file.text
    set csf_parsed to parse_cpu_lines(split_lines(csf_stat_text))
    set csf_memory to parse_meminfo(csf_meminfo_text)
    set csf_load to parse_loadavg(csf_load_file.text)
    set csf_uptime to parse_uptime(csf_uptime_file.text)
    set csf_now to time.now()
    set csf_cpu_count to larger(1, length(csf_parsed.cores))
    set csf_degraded to no
    if csf_stat_file.ok is no or csf_meminfo_file.ok is no or csf_load_file.ok is no or csf_uptime_file.ok is no then
        set csf_degraded to yes
    end
    if csf_stat_text is "" or csf_meminfo_text is "" then
        set csf_degraded to yes
    end
    if csf_stat_text is not "" and csf_parsed.aggregate.total <= 0 then
        set csf_degraded to yes
    end
    if csf_stat_text is not "" and length(csf_parsed.cores) is 0 then
        set csf_degraded to yes
    end
    if csf_stat_text is not "" and csf_parsed.duplicate_aggregate is yes then
        set csf_degraded to yes
    end
    if csf_stat_text is not "" and csf_parsed.duplicate_cores is yes then
        set csf_degraded to yes
    end
    if csf_meminfo_text is not "" then
        if csf_memory.total <= 0 then
            set csf_degraded to yes
        end
        if not text.contains(csf_meminfo_text, "MemFree:") and not text.contains(csf_meminfo_text, "MemAvailable:") then
            set csf_degraded to yes
        end
    end
    if has_negative_number(csf_stat_text) is yes or has_negative_number(csf_meminfo_text) is yes then
        set csf_degraded to yes
    end
    set csf_load_words to split_words(csf_load_file.text)
    if length(csf_load_words) < 4 then
        set csf_degraded to yes
    else
        if number_or(csf_load_words[0], nothing) is nothing then
            set csf_degraded to yes
        end
        if not is_task_counts(csf_load_words[3]) then
            set csf_degraded to yes
        end
        if length(csf_load_words) > 4 then
            if number_or(csf_load_words[4], nothing) is nothing then
                set csf_degraded to yes
            end
        end
    end
    set csf_uptime_words to split_words(csf_uptime_file.text)
    if length(csf_uptime_words) < 2 then
        set csf_degraded to yes
    else if number_or(csf_uptime_words[0], nothing) is nothing then
        set csf_degraded to yes
    end
    set csf_errors to []
    if csf_stat_file.ok is no then
        set csf_errors to push(csf_errors, "stat unavailable: " + csf_stat_file.message)
    end
    if csf_meminfo_file.ok is no then
        set csf_errors to push(csf_errors, "meminfo unavailable: " + csf_meminfo_file.message)
    end
    if csf_load_file.ok is no then
        set csf_errors to push(csf_errors, "loadavg unavailable: " + csf_load_file.message)
    end
    if csf_uptime_file.ok is no then
        set csf_errors to push(csf_errors, "uptime unavailable: " + csf_uptime_file.message)
    end
    if csf_parsed.duplicate_aggregate is yes then
        set csf_errors to push(csf_errors, "duplicate aggregate cpu rows in stat")
    end
    if csf_parsed.duplicate_cores is yes then
        set csf_errors to push(csf_errors, "duplicate per-core rows in stat")
    end
    if csf_degraded is yes and length(csf_errors) is 0 then
        set csf_errors to push(csf_errors, "proc data is incomplete or malformed")
    end
    give back {cpu: csf_parsed.aggregate, cores: csf_parsed.cores, cpu_count: csf_cpu_count, memory: csf_memory, load: csf_load, uptime: csf_uptime, time_text: time.format(csf_now.seconds, "%H:%M:%S"), epoch: csf_now.seconds, proc_root: csf_root_path, degraded: csf_degraded, errors: csf_errors}
end
to collect_snapshot()
    give back collect_snapshot_from("/proc")
end
to build_view(bvw_previous, bvw_current, bvw_history)
    import BtopState
    set bvw_usage to cpu_usage(bvw_previous.cpu, bvw_current.cpu)
    set bvw_cores to core_usages(bvw_previous.cores, bvw_current.cores)
    set bvw_next_history to update_history_with_baseline(bvw_history, bvw_usage, bvw_current.memory.used_percent, bvw_current.memory.swap_percent, bvw_cores, bvw_current)
    set bvw_proc_root to bvw_current.proc_root
    if bvw_proc_root is nothing then
        set bvw_proc_root to "/proc"
    end
    set bvw_degraded to bvw_current.degraded
    if bvw_degraded is nothing then
        set bvw_degraded to no
    end
    set bvw_errors to BtopState.field(bvw_current, "errors", [])
    give back {cpu_usage: bvw_usage, cores: bvw_cores, memory: bvw_current.memory, load: bvw_current.load, uptime: bvw_current.uptime, cpu_count: bvw_current.cpu_count, time_text: bvw_current.time_text, history: bvw_next_history, total_cores: length(bvw_cores), proc_root: bvw_proc_root, degraded: bvw_degraded, errors: bvw_errors}
end
to baseline_for_history(bfh_history, bfh_root)
    import BtopState
    set bfh_baseline to BtopState.field(bfh_history, "baseline", nothing)
    if BtopState.field(bfh_baseline, "cpu", nothing) is not nothing then
        set bfh_saved_root to BtopState.field(bfh_baseline, "proc_root", "")
        if bfh_saved_root is "" then
            set bfh_saved_root to "/proc"
        end
        if bfh_saved_root is proc_root_path(bfh_root) then
            give back bfh_baseline
        end
    end
    give back collect_snapshot_from(bfh_root)
end
to collect_view_from(cvf_history, cvf_interval, cvf_root)
    set cvf_previous to baseline_for_history(cvf_history, cvf_root)
    if cvf_interval > 0 then
        time.sleep(cvf_interval)
    end
    set cvf_current to collect_snapshot_from(cvf_root)
    give back build_view(cvf_previous, cvf_current, cvf_history)
end
to collect_view(cvw_history, cvw_interval)
    give back collect_view_from(cvw_history, cvw_interval, "/proc")
end
// ---- Sparklines and layout helpers --------------------------------------
to level_for(lvf_value)
    set lvf_index to math.floor(clamp(lvf_value, 0, 100) / 100 * length(SPARK_LEVELS))
    give back clamp(lvf_index, 0, length(SPARK_LEVELS) - 1)
end
to render_spark(rsp_values, rsp_width, rsp_levels)
    if rsp_width <= 0 then
        give back ""
    end
    set rsp_start to larger(0, length(rsp_values) - rsp_width)
    set rsp_shown to length(rsp_values) - rsp_start
    set rsp_padding to rsp_width - rsp_shown
    if rsp_padding < 0 then
        set rsp_padding to 0
    end
    set rsp_out to repeat_text(" ", rsp_padding)
    set rsp_index to rsp_start
    while rsp_index < length(rsp_values)
        set rsp_out to rsp_out + rsp_levels[level_for(rsp_values[rsp_index])]
        set rsp_index to rsp_index + 1
    end
    give back rsp_out
end
to sparkline(spk_values, spk_width)
    give back render_spark(spk_values, spk_width, SPARK_LEVELS)
end
to ascii_sparkline(aspk_values, aspk_width)
    give back render_spark(aspk_values, aspk_width, ASCII_LEVELS)
end
to sparkline_for(spf_values, spf_width, spf_style)
    if spf_style is "ascii" then
        give back ascii_sparkline(spf_values, spf_width)
    end
    give back sparkline(spf_values, spf_width)
end
to bar(bar_percent, bar_width)
    if bar_width <= 0 then
        give back ""
    end
    set bar_filled to math.floor(clamp(bar_percent, 0, 100) / 100 * bar_width)
    set bar_out to ""
    set bar_index to 0
    while bar_index < bar_width
        if bar_index < bar_filled then
            set bar_out to bar_out + "="
        else
            set bar_out to bar_out + "-"
        end
        set bar_index to bar_index + 1
    end
    give back bar_out
end
to fit(fit_value, fit_width)
    if fit_width <= 0 then
        give back ""
    end
    if length(fit_value) > fit_width then
        give back text.slice(fit_value, 0, fit_width)
    end
    give back text.pad(fit_value, fit_width, " ")
end
to fit_right(frt_value, frt_width)
    if frt_width <= 0 then
        give back ""
    end
    set frt_shortened to frt_value
    if length(frt_value) > frt_width then
        set frt_shortened to text.slice(frt_value, 0, frt_width)
    end
    give back text.align(frt_shortened, frt_width, "right")
end
// ---- Navigation state ----------------------------------------------------
to initial_state(ist_width, ist_page_size)
    give back {focus: "cpu", show_help: no, paused: no, running: yes, width: larger(20, ist_width), page_size: larger(1, ist_page_size), core_offset: 0, message: "", style: "block"}
end
to cycle_focus(cfc_focus)
    if cfc_focus is "cpu" then
        give back "memory"
    end
    if cfc_focus is "memory" then
        give back "system"
    end
    give back "cpu"
end
to keep_cores_visible(kcv_state, kcv_count)
    if kcv_count <= 0 then
        set kcv_state.core_offset to 0
        give back kcv_state
    end
    set kcv_state.core_offset to clamp(kcv_state.core_offset, 0, larger(0, kcv_count - kcv_state.page_size))
    give back kcv_state
end
to apply_key(aky_state, aky_key, aky_core_count)
    if is_text(aky_key) is no then
        set aky_state.message to "Unknown key"
        give back keep_cores_visible(aky_state, aky_core_count)
    end
    set aky_command to text.lowercase(text.trim(aky_key))
    if aky_command is "q" or aky_command is "quit" or aky_command is "exit" or aky_command is "" then
        set aky_state.running to no
        give back aky_state
    end
    if aky_command is "tab" or aky_command is "next-panel" then
        set aky_state.focus to cycle_focus(aky_state.focus)
        set aky_state.message to ""
    else if aky_command is "j" or aky_command is "down" then
        set aky_state.core_offset to aky_state.core_offset + 1
        set aky_state.message to ""
    else if aky_command is "k" or aky_command is "up" then
        set aky_state.core_offset to aky_state.core_offset - 1
        set aky_state.message to ""
    else if aky_command is "g" or aky_command is "home" then
        set aky_state.core_offset to 0
        set aky_state.message to ""
    else if aky_command is "end" then
        set aky_state.core_offset to larger(0, aky_core_count - aky_state.page_size)
        set aky_state.message to ""
    else if aky_command is "p" or aky_command is "pause" then
        if aky_state.paused is yes then
            set aky_state.paused to no
            set aky_state.message to "Running"
        else
            set aky_state.paused to yes
            set aky_state.message to "Paused"
        end
    else if aky_command is "a" or aky_command is "ascii" then
        if aky_state.style is "ascii" then
            set aky_state.style to "block"
            set aky_state.message to "Block sparklines"
        else
            set aky_state.style to "ascii"
            set aky_state.message to "ASCII sparklines"
        end
    else if aky_command is "h" or aky_command is "?" then
        if aky_state.show_help is yes then
            set aky_state.show_help to no
        else
            set aky_state.show_help to yes
        end
        set aky_state.message to ""
    else if aky_command is "c" or aky_command is "clear" then
        set aky_state.message to ""
    else if aky_command is "r" or aky_command is "refresh" then
        set aky_state.message to "Refreshed"
    else
        set aky_state.message to "Unknown key: " + aky_command
    end
    give back keep_cores_visible(aky_state, aky_core_count)
end
// ---- Rendering -----------------------------------------------------------
to panel_label(pnl_title, pnl_state, pnl_focus)
    if pnl_state.focus is pnl_focus then
        give back "> " + pnl_title
    end
    give back "  " + pnl_title
end
to panel_rule(prl_title, prl_width)
    if prl_width < 6 then
        give back prl_title
    end
    set prl_inner to prl_width - 2
    set prl_label to " " + prl_title + " "
    if length(prl_label) > prl_inner then
        set prl_label to text.slice(prl_label, 0, prl_inner)
    end
    give back "+" + prl_label + repeat_text("-", prl_inner - length(prl_label)) + "+"
end
to panel_line(pln_content, pln_width)
    if pln_width < 6 then
        give back pln_content
    end
    give back "| " + fit(pln_content, pln_width - 4) + " |"
end
to render_cpu_panel(rcp_view, rcp_state)
    set rcp_width to rcp_state.width
    set rcp_spark_width to larger(8, rcp_width - 4)
    set rcp_lines to []
    set rcp_label to panel_label("CPU", rcp_state, "cpu")
    set rcp_lines to push(rcp_lines, panel_rule(rcp_label + "  " + format_decimal(rcp_view.cpu_usage, 1) + "%", rcp_width))
    set rcp_lines to push(rcp_lines, panel_line(sparkline_for(rcp_view.history.cpu, rcp_spark_width, rcp_state.style), rcp_width))
    set rcp_cores to rcp_view.cores
    if length(rcp_cores) is 0 then
        set rcp_lines to push(rcp_lines, panel_line("no per-core data", rcp_width))
    else
        set rcp_offset to clamp(rcp_state.core_offset, 0, larger(0, length(rcp_cores) - rcp_state.page_size))
        set rcp_last to smaller(rcp_offset + rcp_state.page_size - 1, length(rcp_cores) - 1)
        for each rcp_index from rcp_offset to rcp_last
            set rcp_core to rcp_cores[rcp_index]
            set rcp_values to core_values(rcp_view.history.cores, rcp_core.name)
            set rcp_prefix to fit(rcp_core.name, 8) + " " + fit_right(format_decimal(rcp_core.usage, 1) + "%", 6) + " "
            set rcp_row_width to larger(1, rcp_spark_width - length(rcp_prefix))
            set rcp_lines to push(rcp_lines, panel_line(rcp_prefix + sparkline_for(rcp_values, rcp_row_width, rcp_state.style), rcp_width))
        end
        if length(rcp_cores) > rcp_state.page_size then
            set rcp_lines to push(rcp_lines, panel_line("cores " + to_text(rcp_offset + 1) + "-" + to_text(rcp_last + 1) + " of " + to_text(length(rcp_cores)), rcp_width))
        end
    end
    give back rcp_lines
end
to render_mem_panel(rmp_view, rmp_state)
    set rmp_width to rmp_state.width
    set rmp_spark_width to larger(8, rmp_width - 4)
    set rmp_memory to rmp_view.memory
    set rmp_lines to []
    set rmp_label to panel_label("MEM", rmp_state, "memory")
    set rmp_lines to push(rmp_lines, panel_rule(rmp_label + "  " + format_decimal(rmp_memory.used_percent, 1) + "%", rmp_width))
    set rmp_lines to push(rmp_lines, panel_line(sparkline_for(rmp_view.history.mem, rmp_spark_width, rmp_state.style), rmp_width))
    set rmp_lines to push(rmp_lines, panel_line("used " + format_size(rmp_memory.used) + " / " + format_size(rmp_memory.total) + "   cache " + format_size(rmp_memory.cache), rmp_width))
    set rmp_lines to push(rmp_lines, panel_line(bar(rmp_memory.used_percent, larger(1, rmp_width - 4)), rmp_width))
    set rmp_lines to push(rmp_lines, panel_line("available " + format_size(rmp_memory.available), rmp_width))
    set rmp_swap_line to "swap " + format_decimal(rmp_memory.swap_percent, 1) + "%  " + format_size(rmp_memory.swap_used) + " / " + format_size(rmp_memory.swap_total)
    set rmp_lines to push(rmp_lines, panel_line(rmp_swap_line, rmp_width))
    set rmp_lines to push(rmp_lines, panel_line(sparkline_for(rmp_view.history.swap, rmp_spark_width, rmp_state.style), rmp_width))
    give back rmp_lines
end
to render_system_panel(rspn_view, rspn_state)
    set rspn_width to rspn_state.width
    set rspn_load to rspn_view.load
    set rspn_lines to []
    set rspn_label to panel_label("SYS", rspn_state, "system")
    set rspn_lines to push(rspn_lines, panel_rule(rspn_label, rspn_width))
    set rspn_lines to push(rspn_lines, panel_line("load  " + format_decimal(rspn_load.one, 2) + "  " + format_decimal(rspn_load.five, 2) + "  " + format_decimal(rspn_load.fifteen, 2), rspn_width))
    set rspn_lines to push(rspn_lines, panel_line("tasks " + to_text(rspn_load.running) + " running / " + to_text(rspn_load.total_tasks) + " total", rspn_width))
    set rspn_lines to push(rspn_lines, panel_line("uptime " + rspn_view.uptime.text + "   cpus " + to_text(rspn_view.cpu_count), rspn_width))
    give back rspn_lines
end
to render_help()
    give back ["Keys: tab cycle panel, j/k scroll cores, g/end ends", "      p pause, a ascii/block sparklines, h toggle help", "      c clear, r refresh, q or blank line quits"]
end
to ansi_clear()
    set anc_escape to bytes.text([27])
    give back anc_escape + "[2J" + anc_escape + "[H"
end
to render_screen(rsc_view, rsc_state)
    set rsc_lines to []
    set rsc_header to "BT-TOP-RB  " + rsc_view.time_text + "  " + to_text(rsc_view.cpu_count) + " CPUs  up " + format_duration(rsc_view.uptime.seconds)
    if rsc_view.degraded is yes then
        set rsc_header to rsc_header + "  DEGRADED"
    end
    set rsc_lines to push(rsc_lines, fit(rsc_header, rsc_state.width))
    for each rsc_line in render_cpu_panel(rsc_view, rsc_state)
        set rsc_lines to push(rsc_lines, rsc_line)
    end
    for each rsc_line in render_mem_panel(rsc_view, rsc_state)
        set rsc_lines to push(rsc_lines, rsc_line)
    end
    for each rsc_line in render_system_panel(rsc_view, rsc_state)
        set rsc_lines to push(rsc_lines, rsc_line)
    end
    if rsc_state.show_help is yes then
        for each rsc_line in render_help()
            set rsc_lines to push(rsc_lines, fit(rsc_line, rsc_state.width))
        end
    end
    set rsc_status to "focus " + rsc_state.focus + "  "
    if rsc_state.paused is yes then
        set rsc_status to rsc_status + "PAUSED  "
    end
    set rsc_status to rsc_status + rsc_state.message
    set rsc_lines to push(rsc_lines, fit(rsc_status, rsc_state.width))
    give back text.join(rsc_lines, "\n")
end
// ---- CLI -----------------------------------------------------------------
to equals_value(eqv_argument, eqv_prefix)
    give back text.slice(eqv_argument, length(eqv_prefix), length(eqv_argument) - length(eqv_prefix))
end
to parse_numeric_option(pno_options, pno_name, pno_value)
    set pno_number to number_or(pno_value, nothing)
    if pno_number is nothing then
        set pno_options.errors to push(pno_options.errors, "invalid value for --" + pno_name + ": " + pno_value)
        give back pno_options
    end
    if pno_name is "interval" then
        set pno_options.interval to pno_number
    else if pno_name is "width" then
        set pno_options.width to pno_number
    else if pno_name is "page-size" then
        set pno_options.page_size to pno_number
    else if pno_name is "capacity" then
        set pno_options.capacity to pno_number
        set pno_options.capacity_explicit to yes
    else if pno_name is "lock-stale-age" then
        set pno_options.lock_stale_age to pno_number
    else if pno_name is "max-refreshes" then
        set pno_options.max_refreshes to pno_number
    end
    give back pno_options
end
to note_output_format(nof_options, nof_name)
    import BtopState
    set nof_choice to text.lowercase(text.trim(to_text(nof_name)))
    if nof_choice is "" then
        give back nof_options
    end
    set nof_previous to BtopState.field(nof_options, "format_choice", "")
    if is_text(nof_previous) is no then
        set nof_previous to ""
    end
    if nof_previous is "" then
        set nof_options.format_choice to nof_choice
    else if nof_previous is not nof_choice then
        set nof_options.format_conflict to yes
    end
    give back nof_options
end
to set_output_format(sof_options, sof_name)
    set sof_format to text.lowercase(text.trim(to_text(sof_name)))
    set sof_options.format to sof_format
    set sof_options.format_explicit to yes
    set sof_options to note_output_format(sof_options, sof_format)
    give back sof_options
end
to parse_proc_root_option(ppr_options, ppr_value)
    set ppr_clean to text.trim(ppr_value)
    if ppr_clean is "" then
        set ppr_options.errors to push(ppr_options.errors, "proc root must not be empty")
    else
        set ppr_options.proc_root to ppr_clean
    end
    give back ppr_options
end
to sanitize_options(sop_options)
    import BtopState
    set sop_options.width to clamp(math.floor(sop_options.width), 20, 400)
    set sop_options.page_size to clamp(math.floor(sop_options.page_size), 1, 500)
    set sop_options.capacity to clamp(math.floor(sop_options.capacity), 1, 10000)
    set sop_options.interval to clamp(sop_options.interval, 0, 3600)
    set sop_options.proc_root to proc_root_path(sop_options.proc_root)
    if sop_options.ascii then
        set sop_options.style to "ascii"
    else
        set sop_options.style to "block"
    end
    set sop_options.lock_stale_age to clamp(math.floor(number_or(sop_options.lock_stale_age, 0)), 0, 604800)
    set sop_options.max_refreshes to larger(0, math.floor(number_or(sop_options.max_refreshes, 0)))
    if is_text(sop_options.history) then
        set sop_options.history to text.trim(sop_options.history)
        if sop_options.history is "" then
            set sop_options.errors to push(sop_options.errors, "--history must not be empty")
            set sop_options.history to nothing
        end
    end
    if sop_options.no_history is yes then
        set sop_options.history to nothing
    end
    if is_text(sop_options.lock_path) then
        set sop_options.lock_path to text.trim(sop_options.lock_path)
        if sop_options.lock_path is "" then
            set sop_options.errors to push(sop_options.errors, "--lock must not be empty")
            set sop_options.lock_path to nothing
        end
    end
    if sop_options.use_lock is yes and sop_options.lock_explicit is no and is_text(sop_options.history) and sop_options.lock_path is nothing then
        set sop_options.lock_path to BtopState.default_lock_path(sop_options.history)
    end
    set sop_options.format to text.lowercase(text.trim(to_text(sop_options.format)))
    if sop_options.format_conflict is yes then
        set sop_options.errors to push(sop_options.errors, "conflicting output formats requested; choose one of text, json, or csv")
    end
    if sop_options.format is "json" then
        set sop_options.json to yes
        set sop_options.once to yes
    else if sop_options.format is "csv" then
        set sop_options.once to yes
    else if sop_options.format is not "text" then
        set sop_options.errors to push(sop_options.errors, "invalid --format: " + sop_options.format + " (expected text, json, or csv)")
        set sop_options.format to "text"
    else if sop_options.format_explicit is yes then
        set sop_options.once to yes
    end
    if sop_options.use_lock is yes and is_text(sop_options.history) and is_text(sop_options.lock_path) then
        if BtopState.paths_collide(sop_options.history, sop_options.lock_path) is yes then
            set sop_options.errors to push(sop_options.errors, "--lock must differ from --history")
        end
        if BtopState.paths_collide(BtopState.backup_path(sop_options.history), sop_options.lock_path) is yes then
            set sop_options.errors to push(sop_options.errors, "--lock must differ from the checkpoint backup")
        end
    end
    give back sop_options
end
to parse_args(par_arg)
    set par_options to {once: no, json: no, help: no, version: no, interval: 1, width: 52, page_size: 8, capacity: 60, capacity_explicit: no, ascii: no, proc_root: "/proc", history: nothing, no_history: no, reset_history: no, use_lock: yes, lock_path: nothing, lock_explicit: no, lock_stale_age: 0, max_refreshes: 0, format: "text", format_explicit: no, format_choice: "", format_conflict: no, summary: no, dump_config: no, repair: no, check_state: no, clean_temps: no, errors: []}
    set par_index to 0
    while par_index < length(par_arg)
        set par_argument to par_arg[par_index]
        set par_next to ""
        set par_has_next to par_index + 1 < length(par_arg)
        if par_has_next then
            set par_next to par_arg[par_index + 1]
            if text.starts_with(par_next, "--") then
                set par_has_next to no
            end
        end
        if par_argument is "--" then
            set par_index to par_index + 1
            while par_index < length(par_arg)
                set par_options.errors to push(par_options.errors, "unexpected argument: " + par_arg[par_index])
                set par_index to par_index + 1
            end
        else if par_argument is "--once" or par_argument is "-1" then
            set par_options.once to yes
        else if par_argument is "--json" then
            set par_options.json to yes
            set par_options.once to yes
            set par_options to set_output_format(par_options, "json")
        else if par_argument is "--csv" then
            set par_options.once to yes
            set par_options to set_output_format(par_options, "csv")
        else if text.starts_with(par_argument, "--format=") then
            set par_options to set_output_format(par_options, equals_value(par_argument, "--format="))
        else if par_argument is "--format" or par_argument is "-f" then
            if par_has_next then
                set par_options to set_output_format(par_options, par_next)
                set par_index to par_index + 1
            else
                set par_options.errors to push(par_options.errors, "missing value for " + par_argument)
            end
        else if par_argument is "--help" or par_argument is "-h" then
            set par_options.help to yes
        else if par_argument is "--version" or par_argument is "-v" then
            set par_options.version to yes
        else if par_argument is "--ascii" then
            set par_options.ascii to yes
        else if par_argument is "--summary" then
            set par_options.summary to yes
        else if par_argument is "--dump-config" then
            set par_options.dump_config to yes
            set par_options.once to yes
        else if par_argument is "--check-state" or par_argument is "--status" then
            set par_options.check_state to yes
            set par_options.once to yes
        else if par_argument is "--clean-temps" then
            set par_options.clean_temps to yes
            set par_options.once to yes
        else if par_argument is "--repair" then
            set par_options.repair to yes
        else if par_argument is "--no-history" then
            set par_options.no_history to yes
            set par_options.history to nothing
        else if par_argument is "--reset-history" then
            set par_options.reset_history to yes
        else if par_argument is "--persist" then
            set par_options.history to ".btop-rb.ckpt"
        else if text.starts_with(par_argument, "--history=") then
            set par_options.history to equals_value(par_argument, "--history=")
        else if text.starts_with(par_argument, "--checkpoint=") then
            set par_options.history to equals_value(par_argument, "--checkpoint=")
        else if par_argument is "--history" or par_argument is "--checkpoint" or par_argument is "-H" then
            if par_has_next then
                set par_options.history to par_next
                set par_index to par_index + 1
            else
                set par_options.errors to push(par_options.errors, "missing value for " + par_argument)
            end
        else if par_argument is "--no-lock" then
            set par_options.use_lock to no
        else if text.starts_with(par_argument, "--lock=") then
            set par_options.lock_path to equals_value(par_argument, "--lock=")
            set par_options.lock_explicit to yes
        else if par_argument is "--lock" or par_argument is "-L" then
            set par_options.lock_explicit to yes
            if par_has_next then
                set par_options.lock_path to par_next
                set par_index to par_index + 1
            else
                set par_options.errors to push(par_options.errors, "missing value for " + par_argument)
            end
        else if text.starts_with(par_argument, "--lock-stale-age=") then
            set par_options to parse_numeric_option(par_options, "lock-stale-age", equals_value(par_argument, "--lock-stale-age="))
        else if par_argument is "--lock-stale-age" then
            if par_has_next then
                set par_options to parse_numeric_option(par_options, "lock-stale-age", par_next)
                set par_index to par_index + 1
            else
                set par_options.errors to push(par_options.errors, "missing value for " + par_argument)
            end
        else if text.starts_with(par_argument, "--max-refreshes=") then
            set par_options to parse_numeric_option(par_options, "max-refreshes", equals_value(par_argument, "--max-refreshes="))
        else if par_argument is "--max-refreshes" then
            if par_has_next then
                set par_options to parse_numeric_option(par_options, "max-refreshes", par_next)
                set par_index to par_index + 1
            else
                set par_options.errors to push(par_options.errors, "missing value for " + par_argument)
            end
        else if text.starts_with(par_argument, "--interval=") then
            set par_options to parse_numeric_option(par_options, "interval", equals_value(par_argument, "--interval="))
        else if par_argument is "--interval" or par_argument is "-i" then
            if par_has_next then
                set par_options to parse_numeric_option(par_options, "interval", par_next)
                set par_index to par_index + 1
            else
                set par_options.errors to push(par_options.errors, "missing value for " + par_argument)
            end
        else if text.starts_with(par_argument, "--width=") then
            set par_options to parse_numeric_option(par_options, "width", equals_value(par_argument, "--width="))
        else if par_argument is "--width" or par_argument is "-w" then
            if par_has_next then
                set par_options to parse_numeric_option(par_options, "width", par_next)
                set par_index to par_index + 1
            else
                set par_options.errors to push(par_options.errors, "missing value for " + par_argument)
            end
        else if text.starts_with(par_argument, "--page-size=") then
            set par_options to parse_numeric_option(par_options, "page-size", equals_value(par_argument, "--page-size="))
        else if par_argument is "--page-size" then
            if par_has_next then
                set par_options to parse_numeric_option(par_options, "page-size", par_next)
                set par_index to par_index + 1
            else
                set par_options.errors to push(par_options.errors, "missing value for " + par_argument)
            end
        else if text.starts_with(par_argument, "--capacity=") then
            set par_options to parse_numeric_option(par_options, "capacity", equals_value(par_argument, "--capacity="))
        else if par_argument is "--capacity" then
            if par_has_next then
                set par_options to parse_numeric_option(par_options, "capacity", par_next)
                set par_index to par_index + 1
            else
                set par_options.errors to push(par_options.errors, "missing value for " + par_argument)
            end
        else if text.starts_with(par_argument, "--proc-root=") then
            set par_options to parse_proc_root_option(par_options, equals_value(par_argument, "--proc-root="))
        else if par_argument is "--proc-root" then
            if par_has_next then
                set par_options to parse_proc_root_option(par_options, par_next)
                set par_index to par_index + 1
            else
                set par_options.errors to push(par_options.errors, "missing value for " + par_argument)
            end
        else
            set par_options.errors to push(par_options.errors, "unknown option: " + par_argument)
        end
        set par_index to par_index + 1
    end
    give back sanitize_options(par_options)
end
to help_text()
    give back "btop-rb - a Redblue multi-panel resource monitor\n\nUsage:\n  rb run src/btop-rb.rbl                 interactive monitor\n  rb run src/btop-rb.rbl --once          print one snapshot\n  rb run src/btop-rb.rbl --json          print one snapshot as JSON\n  rb run src/btop-rb.rbl --format=csv    print one snapshot as CSV\n  rb run src/btop-rb.rbl --ascii         use ASCII sparklines\n  rb run src/btop-rb.rbl --interval=2    seconds between samples\n  rb run src/btop-rb.rbl --width=60      panel width\n  rb run src/btop-rb.rbl --page-size=8   visible core rows\n  rb run src/btop-rb.rbl --capacity=60   sparkline history length\n  rb run src/btop-rb.rbl --proc-root=/proc alternate proc mount\n  rb run src/btop-rb.rbl --history FILE  persist history across runs\n  rb run src/btop-rb.rbl --persist       use .btop-rb.ckpt\n  rb run src/btop-rb.rbl --reset-history discard saved history\n  rb run src/btop-rb.rbl --repair        restore a corrupt history from backup\n  rb run src/btop-rb.rbl --no-history    disable persistence\n  rb run src/btop-rb.rbl --lock FILE     single-instance lock path\n  rb run src/btop-rb.rbl --lock-stale-age=N reclaim an old live lock\n  rb run src/btop-rb.rbl --no-lock       bypass the instance lock\n  rb run src/btop-rb.rbl --max-refreshes=N stop after N sample refreshes\n  rb run src/btop-rb.rbl --csv           print one snapshot as CSV\n  rb run src/btop-rb.rbl --summary       append history summary\n  rb run src/btop-rb.rbl --dump-config   print the effective configuration\n  rb run src/btop-rb.rbl --check-state   validate checkpoint, backup and lock\n  rb run src/btop-rb.rbl --clean-temps   remove orphaned write temp files\n  rb run src/btop-rb.rbl --version       print the version\n\nOptions accept both --flag=value and --flag value forms. A bare -- ends option\nparsing; btop-rb accepts no positional arguments, so trailing values are errors.\n\nKeys:\n  tab             cycle CPU, MEM, SYS panels\n  j/down, k/up    scroll the per-core rows\n  g/home, end     first or last core page\n  p               pause or resume sampling\n  a               toggle ASCII and block sparklines\n  h/?             toggle help\n  c               clear the status message\n  r               take a fresh sample\n  q               quit (a blank line also quits on EOF)\n\nHistory files are checksummed and written through a temp-file rename. The\nprevious good file is kept as FILE.bak, and a corrupt primary is quarantined\nand restored from the backup when possible."
end
to version_text()
    give back APP_NAME + " " + APP_VERSION
end
to state_for(stf_options)
    import BtopState
    set stf_state to initial_state(stf_options.width, stf_options.page_size)
    if stf_options.ascii then
        set stf_state.style to "ascii"
    end
    if is_text(BtopState.field(stf_options, "style", nothing)) then
        set stf_state.style to stf_options.style
    end
    give back stf_state
end
to trim_history_capacity(thc_history, thc_capacity)
    import BtopState
    set thc_cap to larger(1, math.floor(thc_capacity))
    set thc_history.capacity to thc_cap
    set thc_cpu to BtopState.field(thc_history, "cpu", [])
    set thc_mem to BtopState.field(thc_history, "mem", [])
    set thc_swap to BtopState.field(thc_history, "swap", [])
    while length(thc_cpu) > thc_cap
        set thc_cpu to drop_first(thc_cpu)
    end
    while length(thc_mem) > thc_cap
        set thc_mem to drop_first(thc_mem)
    end
    while length(thc_swap) > thc_cap
        set thc_swap to drop_first(thc_swap)
    end
    set thc_history.cpu to thc_cpu
    set thc_history.mem to thc_mem
    set thc_history.swap to thc_swap
    set thc_cores to []
    for each thc_core in BtopState.field(thc_history, "cores", [])
        set thc_values to BtopState.field(thc_core, "values", [])
        while length(thc_values) > thc_cap
            set thc_values to drop_first(thc_values)
        end
        set thc_cores to push(thc_cores, {name: BtopState.field(thc_core, "name", "cpu"), values: thc_values})
    end
    set thc_history.cores to thc_cores
    give back thc_history
end
to open_history(oh_options)
    import BtopState
    set oh_history to initial_history(oh_options.capacity)
    set oh_loaded to {ok: yes, history: oh_history, recovered: no, fresh: yes, backup: "", backup_used: no, message: ""}
    if is_text(oh_options.history) then
        set oh_loaded to BtopState.load_or_recover_checkpoint(oh_options.history, oh_options.capacity)
        if oh_loaded.history is not nothing then
            set oh_history to oh_loaded.history
        end
    end
    if oh_options.capacity_explicit is yes then
        set oh_history to trim_history_capacity(oh_history, oh_options.capacity)
    end
    set oh_history.session to BtopState.new_session(BtopState.current_pid(oh_options.proc_root))
    set oh_loaded.history to oh_history
    give back {history: oh_history, loaded: oh_loaded}
end
to apply_recovery_errors(are_view, are_loaded)
    import BtopState
    set are_errors to BtopState.field(are_view, "errors", [])
    if is_list(are_errors) is no then
        set are_errors to []
    end
    if are_loaded.recovered is yes then
        set are_view.degraded to yes
        if BtopState.field(are_loaded, "backup_used", no) is yes then
            set are_errors to push(are_errors, "restored checkpoint backup after: " + are_loaded.message)
        else
            set are_errors to push(are_errors, "recovered corrupt checkpoint: " + are_loaded.message)
        end
    end
    if BtopState.field(are_loaded, "backup_used", no) is yes and are_loaded.recovered is no then
        set are_errors to push(are_errors, "restored a missing checkpoint from its backup")
    end
    set are_view.errors to are_errors
    give back are_view
end
to persist_view(pv_options, pv_view)
    import BtopState
    if is_text(pv_options.history) is no then
        set pv_view.save_ok to yes
        set pv_view.save_message to ""
        give back pv_view
    end
    set pv_saved to BtopState.save_checkpoint(pv_options.history, pv_view.history, pv_options)
    set pv_view.history to pv_saved.history
    if pv_saved.ok is no then
        set pv_view.degraded to yes
        set pv_errors to BtopState.field(pv_view, "errors", [])
        if is_list(pv_errors) is no then
            set pv_errors to []
        end
        set pv_view.errors to push(pv_errors, pv_saved.message)
        set pv_view.save_ok to no
        set pv_view.save_message to pv_saved.message
    else
        set pv_view.save_ok to yes
        set pv_view.save_message to ""
    end
    give back pv_view
end
to persist_warning(pw_view)
    import BtopState
    if BtopState.field(pw_view, "save_ok", yes) is no then
        set pw_message to BtopState.field(pw_view, "save_message", "")
        if pw_message is "" then
            give back "Warning: history was not saved."
        end
        give back "Warning: " + pw_message
    end
    give back ""
end
to csv_escape(csv_value)
    set csv_text to to_text(csv_value)
    set csv_text to text.replace(csv_text, "\"", "\"\"")
    if text.contains(csv_text, ",") or text.contains(csv_text, "\"") or text.contains(csv_text, "\n") or text.contains(csv_text, "\r") then
        give back "\"" + csv_text + "\""
    end
    give back csv_text
end
to render_csv(rcsv_view)
    set rcsv_lines to ["name,cpu_percent,mem_percent,swap_percent,degraded"]
    set rcsv_mem to rcsv_view.memory
    set rcsv_degraded to "no"
    if rcsv_view.degraded is yes then
        set rcsv_degraded to "yes"
    end
    set rcsv_lines to push(rcsv_lines, "total," + format_decimal(rcsv_view.cpu_usage, 1) + "," + format_decimal(rcsv_mem.used_percent, 1) + "," + format_decimal(rcsv_mem.swap_percent, 1) + "," + rcsv_degraded)
    for each rcsv_core in rcsv_view.cores
        set rcsv_lines to push(rcsv_lines, csv_escape(rcsv_core.name) + "," + format_decimal(rcsv_core.usage, 1) + "," + format_decimal(rcsv_mem.used_percent, 1) + "," + format_decimal(rcsv_mem.swap_percent, 1) + "," + rcsv_degraded)
    end
    give back text.join(rcsv_lines, "\n")
end
to config_payload(cfp_options)
    set cfp_style to "block"
    if cfp_options.ascii then
        set cfp_style to "ascii"
    end
    give back {app: APP_NAME, version: APP_VERSION, interval: cfp_options.interval, width: cfp_options.width, page_size: cfp_options.page_size, capacity: cfp_options.capacity, capacity_explicit: cfp_options.capacity_explicit, ascii: cfp_options.ascii, style: cfp_style, proc_root: cfp_options.proc_root, history: cfp_options.history, no_history: cfp_options.no_history, reset_history: cfp_options.reset_history, repair: cfp_options.repair, check_state: cfp_options.check_state, clean_temps: cfp_options.clean_temps, summary: cfp_options.summary, once: cfp_options.once, use_lock: cfp_options.use_lock, lock_path: cfp_options.lock_path, lock_stale_age: cfp_options.lock_stale_age, max_refreshes: cfp_options.max_refreshes, format: cfp_options.format}
end
to dump_config(dcf_options)
    give back json.stringify(config_payload(dcf_options))
end
to reset_history(rsh_options)
    import BtopState
    if rsh_options.reset_history is no then
        give back {ok: yes, deleted: no, message: ""}
    end
    if is_text(rsh_options.history) is no then
        give back {ok: no, deleted: no, message: "--reset-history requires --history FILE"}
    end
    if files.exists(rsh_options.history) is no then
        BtopState.remove_file_quiet(BtopState.backup_path(rsh_options.history))
        give back {ok: yes, deleted: no, message: ""}
    end
    try
        files.delete(rsh_options.history)
    catch rsh_error of Error rsh_problem
        give back {ok: no, deleted: no, message: "cannot reset history " + rsh_options.history + ": " + rsh_problem.message}
    end
    BtopState.remove_file_quiet(BtopState.backup_path(rsh_options.history))
    give back {ok: yes, deleted: yes, message: ""}
end
to cleanup_state_temps(cst_options)
    import BtopState
    set cst_result to {ok: yes, removed: 0, skipped: 0, messages: []}
    if is_text(cst_options.history) then
        set cst_checkpoint to BtopState.cleanup_checkpoint_temps(cst_options.history, cst_options.proc_root)
        set cst_result.removed to cst_result.removed + cst_checkpoint.removed
        set cst_result.skipped to cst_result.skipped + cst_checkpoint.skipped
        if cst_checkpoint.ok is no then
            set cst_result.ok to no
            set cst_result.messages to push(cst_result.messages, cst_checkpoint.message)
        end
    end
    if is_text(cst_options.lock_path) then
        set cst_lock to BtopState.cleanup_lock_temps(cst_options.lock_path, cst_options.proc_root)
        set cst_result.removed to cst_result.removed + cst_lock.removed
        set cst_result.skipped to cst_result.skipped + cst_lock.skipped
        if cst_lock.ok is no then
            set cst_result.ok to no
            set cst_result.messages to push(cst_result.messages, cst_lock.message)
        end
    end
    give back cst_result
end
to check_state_report(csr_options, csr_cleanup)
    import BtopState
    set csr_report to {app: APP_NAME, version: APP_VERSION, checkpoint: nothing, lock: nothing, cleanup: csr_cleanup}
    if is_text(csr_options.history) then
        set csr_report.checkpoint to BtopState.checkpoint_health(csr_options.history)
    end
    if is_text(csr_options.lock_path) then
        set csr_report.lock to BtopState.lock_status(csr_options.lock_path, csr_options.proc_root)
    end
    give back csr_report
end
to check_state_text(cst_options, cst_report)
    import BtopState
    set cst_lines to ["btop-rb state check"]
    if cst_report.checkpoint is not nothing then
        set cst_health to cst_report.checkpoint
        set cst_state to "missing"
        if cst_health.found is yes then
            if cst_health.valid is yes then
                set cst_state to "valid"
            else
                set cst_state to "invalid"
            end
        end
        set cst_line to "checkpoint " + cst_health.path + ": " + cst_state
        if cst_health.valid is yes then
            set cst_line to cst_line + " (" + to_text(cst_health.samples) + " samples, " + to_text(cst_health.loads) + " loads)"
        else if cst_health.message is not "" then
            set cst_line to cst_line + " (" + cst_health.message + ")"
        end
        set cst_lines to push(cst_lines, cst_line)
        set cst_backup_state to "missing"
        if cst_health.backup_found is yes then
            if cst_health.backup_valid is yes then
                set cst_backup_state to "valid"
            else
                set cst_backup_state to "invalid"
            end
        end
        set cst_lines to push(cst_lines, "backup " + cst_health.backup_path + ": " + cst_backup_state)
        if cst_health.quarantined > 0 then
            set cst_lines to push(cst_lines, "quarantined files: " + to_text(cst_health.quarantined))
        end
    end
    if cst_report.lock is not nothing then
        set cst_lock to cst_report.lock
        set cst_lock_state to "missing"
        if cst_lock.present is yes then
            if cst_lock.valid is yes then
                if cst_lock.stale is yes then
                    set cst_lock_state to "stale"
                else
                    set cst_lock_state to "live"
                end
            else
                set cst_lock_state to "invalid"
            end
        end
        set cst_lock_line to "lock " + cst_lock.path + ": " + cst_lock_state
        if cst_lock.valid is yes then
            set cst_lock_line to cst_lock_line + " (pid " + to_text(cst_lock.pid) + ")"
        else if cst_lock.message is not "" then
            set cst_lock_line to cst_lock_line + " (" + cst_lock.message + ")"
        end
        set cst_lines to push(cst_lines, cst_lock_line)
    end
    if cst_report.checkpoint is nothing and cst_report.lock is nothing then
        set cst_lines to push(cst_lines, "no checkpoint or lock path configured; use --history FILE or --lock FILE")
    end
    if cst_report.cleanup is not nothing then
        set cst_lines to push(cst_lines, "cleanup removed " + to_text(cst_report.cleanup.removed) + " orphan temp file(s), skipped " + to_text(cst_report.cleanup.skipped))
        for each cst_message in BtopState.field(cst_report.cleanup, "messages", [])
            set cst_lines to push(cst_lines, "cleanup error: " + cst_message)
        end
    end
    give back text.join(cst_lines, "\n")
end
to repair_history(rph_options, rph_loaded)
    import BtopState
    if rph_options.repair is no then
        give back {ok: yes, restored: no, message: ""}
    end
    if is_text(rph_options.history) is no then
        give back {ok: no, restored: no, message: "--repair requires --history FILE"}
    end
    if files.exists(rph_options.history) is yes then
        set rph_current to BtopState.read_checkpoint(rph_options.history)
        if rph_current.ok is yes then
            give back {ok: yes, restored: no, message: "primary checkpoint is valid"}
        end
    end
    give back BtopState.restore_backup(rph_options.history)
end
to once_output(oco_options)
    import BtopState
    set oco_opened to open_history(oco_options)
    set oco_view to collect_view_from(oco_opened.history, oco_options.interval, oco_options.proc_root)
    set oco_view to apply_recovery_errors(oco_view, oco_opened.loaded)
    set oco_view to persist_view(oco_options, oco_view)
    set oco_warning to persist_warning(oco_view)
    if oco_warning is not "" then
        console.error(oco_warning)
    end
    if oco_options.summary then
        set oco_summary to BtopState.history_summary(oco_view.history)
        if oco_options.json then
            set oco_view.summary to oco_summary
        else if oco_options.format is "csv" then
            set oco_view.csv_summary to oco_summary
        end
    end
    if oco_options.json then
        give back json.stringify(oco_view)
    end
    if oco_options.format is "csv" then
        set oco_csv to render_csv(oco_view)
        if oco_options.summary then
            set oco_json_summary to json.stringify(BtopState.history_summary(oco_view.history))
            set oco_csv to oco_csv + "\n# summary " + oco_json_summary
        end
        give back oco_csv
    end
    set oco_text to render_screen(oco_view, state_for(oco_options))
    if oco_options.summary then
        set oco_text to oco_text + "\nsummary " + json.stringify(BtopState.history_summary(oco_view.history))
    end
    give back oco_text
end
to run_once(ron_options)
    say once_output(ron_options)
end
to run_tui(rtu_options)
    import BtopState
    set rtu_opened to open_history(rtu_options)
    set rtu_view to collect_view_from(rtu_opened.history, rtu_options.interval, rtu_options.proc_root)
    set rtu_view to apply_recovery_errors(rtu_view, rtu_opened.loaded)
    set rtu_state to state_for(rtu_options)
    set rtu_refreshes to 0
    while rtu_state.running is yes
        say ansi_clear()
        say render_screen(rtu_view, rtu_state)
        print "> "
        set rtu_key to ""
        try
            set rtu_key to input()
        catch rtu_error
            set rtu_key to "q"
        end
        set rtu_state to apply_key(rtu_state, rtu_key, length(rtu_view.cores))
        if rtu_state.running is yes then
            if rtu_state.paused is no then
                set rtu_view to collect_view_from(rtu_view.history, rtu_options.interval, rtu_options.proc_root)
                set rtu_refreshes to rtu_refreshes + 1
                BtopState.pulse_lock(rtu_options.lock_path, rtu_options.pid, rtu_options.session)
                if refresh_limit_reached(rtu_refreshes, rtu_options.max_refreshes) is yes then
                    set rtu_state.running to no
                    set rtu_state.message to "Reached refresh limit"
                end
            end
        end
    end
    set rtu_view to persist_view(rtu_options, rtu_view)
    set rtu_warning to persist_warning(rtu_view)
    if rtu_warning is not "" then
        console.error(rtu_warning)
    end
    say "Goodbye."
    give back {ok: yes, history: rtu_view.history, refreshes: rtu_refreshes}
end
to main()
    import BtopState
    set mnt_options to parse_args(sys.argv())
    if mnt_options.help then
        say help_text()
        give back nothing
    end
    if mnt_options.version then
        say version_text()
        give back nothing
    end
    if length(mnt_options.errors) > 0 then
        say "Error: " + text.join(mnt_options.errors, "; ")
        say "Run with --help for usage."
        give back nothing
    end
    if mnt_options.dump_config then
        say dump_config(mnt_options)
        give back nothing
    end
    if mnt_options.check_state is yes or mnt_options.clean_temps is yes then
        set mnt_cleanup to nothing
        if mnt_options.clean_temps is yes then
            set mnt_cleanup to cleanup_state_temps(mnt_options)
        end
        set mnt_report to check_state_report(mnt_options, mnt_cleanup)
        if mnt_options.json is yes or mnt_options.format is "json" then
            say json.stringify(mnt_report)
        else
            say check_state_text(mnt_options, mnt_report)
        end
        give back nothing
    end
    set mnt_pid to BtopState.current_pid(mnt_options.proc_root)
    set mnt_session to BtopState.new_session(mnt_pid)
    set mnt_options.pid to mnt_pid
    set mnt_options.session to mnt_session
    set mnt_acquired to nothing
    if mnt_options.use_lock is yes and is_text(mnt_options.lock_path) then
        if text.trim(mnt_options.lock_path) is not "" then
            if mnt_options.lock_stale_age > 0 then
                set mnt_acquired to BtopState.acquire_lock_aged(mnt_options.lock_path, mnt_pid, mnt_session, mnt_options.proc_root, mnt_options.lock_stale_age)
            else
                set mnt_acquired to BtopState.acquire_lock(mnt_options.lock_path, mnt_pid, mnt_session, mnt_options.proc_root)
            end
            if mnt_acquired.ok is no then
                say "Error: " + mnt_acquired.message
                give back nothing
            end
        end
    end
    set mnt_repair to repair_history(mnt_options, nothing)
    if mnt_repair.ok is no then
        say "Error: " + mnt_repair.message
        if mnt_acquired is not nothing then
            if mnt_acquired.acquired is yes then
                BtopState.release_lock_session(mnt_options.lock_path, mnt_pid, mnt_session)
            end
        end
        give back nothing
    end
    set mnt_reset to reset_history(mnt_options)
    if mnt_reset.ok is no then
        say "Error: " + mnt_reset.message
        if mnt_acquired is not nothing then
            if mnt_acquired.acquired is yes then
                BtopState.release_lock_session(mnt_options.lock_path, mnt_pid, mnt_session)
            end
        end
        give back nothing
    end
    try
        if mnt_options.once then
            run_once(mnt_options)
        else
            run_tui(mnt_options)
        end
    catch mnt_error of Error mnt_problem
        say "Error: " + mnt_problem.message
    end
    if mnt_acquired is not nothing then
        if mnt_acquired.acquired is yes then
            BtopState.release_lock_session(mnt_options.lock_path, mnt_pid, mnt_session)
        end
    end
end
