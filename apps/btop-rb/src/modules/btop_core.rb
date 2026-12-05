// Btop-rb core: /proc collectors, sparkline history, and a multi-panel TUI.
//
// Everything here is a pure function over either a fixture string or a plain
// record, so the renderer and history logic can be tested without sleeping or
// depending on live machine values.
//
// Redblue functions share one global variable scope, so every function prefixes
// its locals with a short name to avoid clobbering a caller across a call.
constant SPARK_LEVELS to ["▁", "▂", "▃", "▄", "▅", "▆", "▇", "█"]
constant ASCII_LEVELS to [".", ":", "-", "=", "+", "*", "#", "@"]
// ---- Shared helpers ------------------------------------------------------
to is_not_empty(ine_value)
    give back ine_value is not ""
end
to is_digits(idg_value)
    give back regex.is_match(idg_value, "^[0-9]+$")
end
to split_lines(sln_value)
    give back text.split(sln_value, "\n")
end
to split_words(swd_value)
    set swd_normalized to text.replace(swd_value, "\t", " ")
    set swd_normalized to text.replace(swd_normalized, "\r", " ")
    set swd_normalized to text.replace(swd_normalized, "\n", " ")
    give back filter(text.split(swd_normalized, " "), is_not_empty)
end
to split_key_value(skv_line)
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
        give back to_number(nat_words[nat_index])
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
    set pcl_cpu to {name: text_at(pcl_words, 0, "cpu"), user: number_at(pcl_words, 1), nice: number_at(pcl_words, 2), system: number_at(pcl_words, 3), idle: number_at(pcl_words, 4), iowait: number_at(pcl_words, 5), irq: number_at(pcl_words, 6), softirq: number_at(pcl_words, 7), steal: number_at(pcl_words, 8), guest: number_at(pcl_words, 9), guest_nice: number_at(pcl_words, 10), total: 0, busy: 0}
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
to parse_cpu_lines(pcs_lines)
    set pcs_aggregate to nothing
    set pcs_cores to []
    for each pcs_line in pcs_lines
        set pcs_words to split_words(pcs_line)
        if length(pcs_words) > 0 then
            if text.starts_with(pcs_words[0], "cpu") then
                if pcs_words[0] is "cpu" then
                    set pcs_aggregate to parse_cpu_line(pcs_line)
                else
                    set pcs_cores to push(pcs_cores, parse_cpu_line(pcs_line))
                end
            end
        end
    end
    if pcs_aggregate is nothing then
        set pcs_aggregate to parse_cpu_line("cpu")
    end
    give back {aggregate: pcs_aggregate, cores: pcs_cores}
end
to find_core(fcr_cores, fcr_name)
    for each fcr_core in fcr_cores
        if fcr_core.name is fcr_name then
            give back fcr_core
        end
    end
    give back nothing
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
            set pmi_amount to to_number(pmi_words[0])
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
        set pmi_memory.used_percent to pmi_memory.used / pmi_memory.total * 100
        set pmi_memory.available_percent to pmi_memory.available / pmi_memory.total * 100
    end
    if pmi_memory.swap_total > 0 then
        set pmi_memory.swap_percent to pmi_memory.swap_used / pmi_memory.swap_total * 100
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
            set pla_load.running to to_number(pla_counts[0])
        end
    end
    if length(pla_counts) > 1 then
        if is_digits(pla_counts[1]) then
            set pla_load.total_tasks to to_number(pla_counts[1])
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
    give back {capacity: larger(1, ihs_capacity), cpu: [], mem: [], swap: [], cores: []}
end
to append_sample(asp_values, asp_value, asp_capacity)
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
to update_history(uhs_history, uhs_cpu, uhs_mem, uhs_swap, uhs_cores)
    set uhs_capacity to uhs_history.capacity
    give back {capacity: uhs_capacity, cpu: append_sample(uhs_history.cpu, uhs_cpu, uhs_capacity), mem: append_sample(uhs_history.mem, uhs_mem, uhs_capacity), swap: append_sample(uhs_history.swap, uhs_swap, uhs_capacity), cores: update_core_history(uhs_history.cores, uhs_cores, uhs_capacity)}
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
to read_text_or(rto_path, rto_fallback)
    set rto_out to rto_fallback
    try
        set rto_out to files.read(rto_path)
    catch rto_error
        set rto_out to rto_fallback
    end
    give back rto_out
end
to collect_snapshot()
    set csn_parsed to parse_cpu_lines(split_lines(files.read("/proc/stat")))
    set csn_memory to parse_meminfo(files.read("/proc/meminfo"))
    set csn_load to parse_loadavg(read_text_or("/proc/loadavg", "0 0 0 0/0 0"))
    set csn_uptime to parse_uptime(read_text_or("/proc/uptime", "0"))
    set csn_now to time.now()
    set csn_cpu_count to larger(1, length(csn_parsed.cores))
    give back {cpu: csn_parsed.aggregate, cores: csn_parsed.cores, cpu_count: csn_cpu_count, memory: csn_memory, load: csn_load, uptime: csn_uptime, time_text: time.format(csn_now.seconds, "%H:%M:%S")}
end
to build_view(bvw_previous, bvw_current, bvw_history)
    set bvw_usage to cpu_usage(bvw_previous.cpu, bvw_current.cpu)
    set bvw_cores to core_usages(bvw_previous.cores, bvw_current.cores)
    set bvw_next_history to update_history(bvw_history, bvw_usage, bvw_current.memory.used_percent, bvw_current.memory.swap_percent, bvw_cores)
    give back {cpu_usage: bvw_usage, cores: bvw_cores, memory: bvw_current.memory, load: bvw_current.load, uptime: bvw_current.uptime, cpu_count: bvw_current.cpu_count, time_text: bvw_current.time_text, history: bvw_next_history, total_cores: length(bvw_cores)}
end
to collect_view(cvw_history, cvw_interval)
    set cvw_previous to collect_snapshot()
    if cvw_interval > 0 then
        time.sleep(cvw_interval)
    end
    set cvw_current to collect_snapshot()
    give back build_view(cvw_previous, cvw_current, cvw_history)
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
    set aky_command to text.lowercase(text.trim(aky_key))
    if aky_command is "q" or aky_command is "quit" or aky_command is "exit" then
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
    else if aky_command is "" or aky_command is "r" or aky_command is "refresh" then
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
    give back ["Keys: tab cycle panel, j/k scroll cores, g/end ends", "      p pause, a ascii/block sparklines, h toggle help", "      c clear, r refresh, q quit"]
end
to render_screen(rsc_view, rsc_state)
    set rsc_lines to []
    set rsc_lines to push(rsc_lines, "BT-TOP-RB  " + rsc_view.time_text + "  " + to_text(rsc_view.cpu_count) + " CPUs  up " + format_duration(rsc_view.uptime.seconds))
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
            set rsc_lines to push(rsc_lines, rsc_line)
        end
    end
    set rsc_status to "focus " + rsc_state.focus + "  "
    if rsc_state.paused is yes then
        set rsc_status to rsc_status + "PAUSED  "
    end
    set rsc_status to rsc_status + rsc_state.message
    set rsc_lines to push(rsc_lines, rsc_status)
    give back text.join(rsc_lines, "\n")
end
// ---- CLI -----------------------------------------------------------------
to parse_args(par_arg)
    set par_options to {once: no, json: no, help: no, interval: 1, width: 52, page_size: 8, capacity: 60, ascii: no}
    for each par_argument in par_arg
        if par_argument is "--once" or par_argument is "-1" then
            set par_options.once to yes
        else if par_argument is "--json" then
            set par_options.json to yes
            set par_options.once to yes
        else if par_argument is "--help" or par_argument is "-h" then
            set par_options.help to yes
        else if par_argument is "--ascii" then
            set par_options.ascii to yes
        else if text.starts_with(par_argument, "--interval=") then
            set par_raw to text.slice(par_argument, 11, length(par_argument) - 11)
            set par_options.interval to to_number(par_raw)
        else if text.starts_with(par_argument, "--width=") then
            set par_raw to text.slice(par_argument, 8, length(par_argument) - 8)
            set par_options.width to to_number(par_raw)
        else if text.starts_with(par_argument, "--page-size=") then
            set par_raw to text.slice(par_argument, 12, length(par_argument) - 12)
            set par_options.page_size to to_number(par_raw)
        else if text.starts_with(par_argument, "--capacity=") then
            set par_raw to text.slice(par_argument, 11, length(par_argument) - 11)
            set par_options.capacity to to_number(par_raw)
        end
    end
    give back par_options
end
to help_text()
    give back "btop-rb - a Redblue multi-panel resource monitor\n\nUsage:\n  rb run src/btop-rb.rb              interactive monitor\n  rb run src/btop-rb.rb --once       print one snapshot\n  rb run src/btop-rb.rb --json       print one snapshot as JSON\n  rb run src/btop-rb.rb --ascii      use ASCII sparklines\n  rb run src/btop-rb.rb --interval=2 seconds between samples\n  rb run src/btop-rb.rb --width=60   panel width\n\nKeys:\n  tab             cycle CPU, MEM, SYS panels\n  j/down, k/up    scroll the per-core rows\n  g/home, end     first or last core page\n  p               pause or resume sampling\n  a               toggle ASCII and block sparklines\n  h/?             toggle help\n  c               clear the status message\n  r/Enter         take a fresh sample\n  q               quit"
end
to state_for(stf_options)
    set stf_state to initial_state(stf_options.width, stf_options.page_size)
    if stf_options.ascii then
        set stf_state.style to "ascii"
    end
    give back stf_state
end
to run_once(ron_options)
    set ron_history to initial_history(ron_options.capacity)
    set ron_view to collect_view(ron_history, ron_options.interval)
    if ron_options.json then
        say json.stringify(ron_view)
    else
        say render_screen(ron_view, state_for(ron_options))
    end
end
to run_tui(rtu_options)
    set rtu_history to initial_history(rtu_options.capacity)
    set rtu_view to collect_view(rtu_history, rtu_options.interval)
    set rtu_state to state_for(rtu_options)
    while rtu_state.running is yes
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
                set rtu_view to collect_view(rtu_view.history, rtu_options.interval)
            end
        end
    end
    say "Goodbye."
end
to main()
    set mnt_options to parse_args(sys.argv())
    if mnt_options.help then
        say help_text()
        give back nothing
    end
    if mnt_options.once then
        run_once(mnt_options)
        give back nothing
    end
    run_tui(mnt_options)
end
