// Sysmon core: /proc collectors, pure parsers, and the terminal renderer.
//
// The live collectors read the Linux /proc filesystem. The parsers and view
// helpers are pure so the test suite can feed them fixed snapshots.
//
// Slice 2 adds crash-safe history checkpoints, a single-instance lock,
// degraded-mode collection, resumable CPU baselines, a wider CLI, and
// deterministic recovery tests. Redblue has no threads, file locks, fsync, or
// process-exit API, so those gaps are recorded in the findings ledger.
constant SYSMON_NAME to "sysmon"
constant SYSMON_VERSION to "0.2.0"
constant HISTORY_VERSION to 1
constant DEFAULT_HISTORY_CAPACITY to 60
constant DEFAULT_PAGE_SIZE to 15
constant DEFAULT_HISTORY_PATH to ".sysmon.ckpt"
constant DEFAULT_LOCK_SUFFIX to ".lock"
constant BACKUP_SUFFIX to ".bak"
constant MAX_HISTORY_CAPACITY to 10000
constant MAX_PAGE_SIZE to 500
constant MAX_INTERVAL to 3600
constant MAX_CHECKPOINT_BYTES to 5000000
constant MAX_PROCESS_LIMIT to 100000
constant MAX_LOCK_STALE_AGE to 604800
constant QUARANTINE_KEEP to 5
to is_not_empty(value)
    give back value is not ""
end
to is_digits(value)
    give back regex.is_match(value, "^[0-9]+$")
end
to split_lines(value)
    give back text.split(value, "\n")
end
to split_words(value)
    set normalized to text.replace(value, "\t", " ")
    set normalized to text.replace(normalized, "\r", " ")
    set normalized to text.replace(normalized, "\n", " ")
    give back filter(text.split(normalized, " "), is_not_empty)
end
to split_key_value(line)
    set separator to text.index_of(line, ":")
    if separator is nothing then
        give back {key: "", value: ""}
    end
    set key to text.trim(text.slice(line, 0, separator))
    set value to text.trim(text.slice(line, separator + 1, length(line) - separator - 1))
    give back {key: key, value: value}
end
to number_or(value, fallback)
    if is_number(value) then
        give back value
    end
    if not is_text(value) then
        give back fallback
    end
    set cleaned to text.trim(value)
    if not regex.is_match(cleaned, "^[+-]?[0-9]+(\\.[0-9]+)?$") then
        give back fallback
    end
    set parsed to nothing
    try
        set parsed to to_number(cleaned)
    catch error
        set parsed to nothing
    end
    if parsed is nothing then
        give back fallback
    end
    give back parsed
end
to nonnegative(value)
    if value < 0 then
        give back 0
    end
    give back value
end
to record_get(record, name, fallback)
    if not is_record(record) then
        give back fallback
    end
    for each key in keys(record)
        if key is name then
            set found to collections.field(record, key)
            if found is not nothing then
                give back found
            end
            give back fallback
        end
    end
    give back fallback
end
to number_at(words, index)
    if index < length(words) then
        give back number_or(words[index], 0)
    end
    give back 0
end
to text_at(words, index, fallback)
    if index < length(words) then
        give back words[index]
    end
    give back fallback
end
to clamp(value, low, high)
    if value < low then
        give back low
    end
    if value > high then
        give back high
    end
    give back value
end
to smaller(left, right)
    if left < right then
        give back left
    end
    give back right
end
to larger(left, right)
    if left > right then
        give back left
    end
    give back right
end
// ---- /proc/stat and CPU usage -------------------------------------------
to parse_cpu_line(line)
    set words to split_words(line)
    set cpu to {name: text_at(words, 0, ""), user: nonnegative(number_at(words, 1)), nice: nonnegative(number_at(words, 2)), system: nonnegative(number_at(words, 3)), idle: nonnegative(number_at(words, 4)), iowait: nonnegative(number_at(words, 5)), irq: nonnegative(number_at(words, 6)), softirq: nonnegative(number_at(words, 7)), steal: nonnegative(number_at(words, 8)), guest: nonnegative(number_at(words, 9)), guest_nice: nonnegative(number_at(words, 10)), total: 0, busy: 0}
    set cpu.total to cpu.user + cpu.nice + cpu.system + cpu.idle + cpu.iowait + cpu.irq + cpu.softirq + cpu.steal
    set cpu.busy to cpu.user + cpu.nice + cpu.system + cpu.irq + cpu.softirq + cpu.steal
    give back cpu
end
to zero_cpu()
    give back {name: "cpu", user: 0, nice: 0, system: 0, idle: 0, iowait: 0, irq: 0, softirq: 0, steal: 0, guest: 0, guest_nice: 0, total: 0, busy: 0}
end
to cpu_usage(previous, current)
    set total_delta to current.total - previous.total
    if total_delta <= 0 then
        give back 0
    end
    set idle_before to previous.idle + previous.iowait
    set idle_after to current.idle + current.iowait
    set idle_delta to idle_after - idle_before
    if idle_delta < 0 then
        set idle_delta to 0
    end
    give back clamp((total_delta - idle_delta) / total_delta * 100, 0, 100)
end
to is_core_cpu_name(name)
    give back regex.is_match(name, "^cpu[0-9]+$")
end
to count_cpus(lines)
    set ccp_total to 0
    for each ccp_line in lines
        set ccp_words to split_words(ccp_line)
        if length(ccp_words) > 0 then
            if is_core_cpu_name(ccp_words[0]) then
                set ccp_total to ccp_total + 1
            end
        end
    end
    give back ccp_total
end
to select_cpu_line(lines)
    set scl_fallback to nothing
    for each scl_line in lines
        set scl_words to split_words(scl_line)
        if length(scl_words) > 0 then
            if scl_words[0] is "cpu" then
                give back scl_line
            end
            if scl_fallback is nothing then
                if is_core_cpu_name(scl_words[0]) then
                    set scl_fallback to scl_line
                end
            end
        end
    end
    if scl_fallback is nothing then
        give back ""
    end
    give back scl_fallback
end
to parse_cpu_lines(lines)
    set pcl_line to select_cpu_line(lines)
    set pcl_cpu to zero_cpu()
    if pcl_line is not "" then
        set pcl_cpu to parse_cpu_line(pcl_line)
    end
    give back {cpu: pcl_cpu, cpu_count: larger(1, count_cpus(lines))}
end
// ---- /proc/meminfo -------------------------------------------------------
to parse_meminfo(value)
    set pmi_memory to {total: 0, free: 0, available: 0, buffers: 0, cached: 0, sreclaimable: 0, shmem: 0, swap_total: 0, swap_free: 0, used: 0, used_percent: 0, available_percent: 0, cache: 0, swap_used: 0, swap_percent: 0}
    set pmi_has_available to no
    for each pmi_line in split_lines(value)
        set pmi_pair to split_key_value(pmi_line)
        set pmi_key to pmi_pair.key
        set pmi_words to split_words(pmi_pair.value)
        if pmi_key is "MemAvailable" then
            set pmi_has_available to yes
        end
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
    if pmi_has_available is no then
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
// ---- /proc/<pid> ---------------------------------------------------------
to parse_process_stat(pid, line)
    set opening to text.index_of(line, "(")
    set closing to text.last_index_of(line, ")")
    set name to ""
    set rest to ""
    if opening is not nothing then
        if closing is not nothing then
            if closing > opening then
                set name to text.slice(line, opening + 1, closing - opening - 1)
                set rest to text.slice(line, closing + 1, length(line) - closing - 1)
            end
        end
    end
    set fields to split_words(rest)
    set utime to nonnegative(number_at(fields, 11))
    set stime to nonnegative(number_at(fields, 12))
    set rss_pages to nonnegative(number_at(fields, 21))
    set process to {pid: number_or(pid, 0), name: name, command: name, state: text_at(fields, 0, "?"), ppid: nonnegative(number_at(fields, 1)), utime: utime, stime: stime, cpu_ticks: utime + stime, priority: number_at(fields, 15), nice: number_at(fields, 16), threads: nonnegative(number_at(fields, 17)), starttime: nonnegative(number_at(fields, 19)), rss_pages: rss_pages, rss_kb: rss_pages * 4, uid: -1, cpu: 0, mem_percent: 0}
    give back process
end
to parse_process_status(value)
    set status to {uid: -1, rss_kb: 0, vm_size_kb: 0, threads: 0, name: ""}
    for each line in split_lines(value)
        set pair to split_key_value(line)
        set key to pair.key
        set words to split_words(pair.value)
        if key is "Uid" then
            if length(words) > 0 then
                set status.uid to number_or(words[0], -1)
            end
        else if key is "VmRSS" then
            if length(words) > 0 then
                set status.rss_kb to nonnegative(number_or(words[0], 0))
            end
        else if key is "VmSize" then
            if length(words) > 0 then
                set status.vm_size_kb to nonnegative(number_or(words[0], 0))
            end
        else if key is "Threads" then
            if length(words) > 0 then
                set status.threads to nonnegative(number_or(words[0], 0))
            end
        else if key is "Name" then
            set status.name to pair.value
        end
    end
    give back status
end
to parse_cmdline(value)
    set parts to text.split(value, bytes.text([0]))
    set cleaned to filter(parts, is_not_empty)
    give back text.join(cleaned, " ")
end
to read_text_status(path)
    set result to {ok: no, text: "", message: ""}
    try
        set text_value to files.read(path)
        set result to {ok: yes, text: text_value, message: ""}
    catch error of Error problem
        set result to {ok: no, text: "", message: problem.message}
    end
    give back result
end
to proc_root_path(root)
    set clean to "/proc"
    if is_text(root) then
        set clean to text.trim(root)
        if clean is "" then
            set clean to "/proc"
        end
    end
    while length(clean) > 1 and text.ends_with(clean, "/")
        set clean to text.slice(clean, 0, length(clean) - 1)
    end
    give back clean
end
to proc_file(root, name)
    set pf_base to proc_root_path(root)
    if pf_base is "/" then
        give back "/" + name
    end
    give back pf_base + "/" + name
end
to read_process_from(root, pid)
    set rpf_pid to to_text(pid)
    set stat_text to files.read(proc_file(root, rpf_pid + "/stat"))
    set process to parse_process_stat(rpf_pid, stat_text)
    set status_text to nothing
    try
        set status_text to files.read(proc_file(root, rpf_pid + "/status"))
    catch error
        set status_text to nothing
    end
    if status_text is not nothing then
        set status to parse_process_status(status_text)
        if status.rss_kb > 0 then
            set process.rss_kb to status.rss_kb
        end
        if status.uid >= 0 then
            set process.uid to status.uid
        end
        if status.threads > 0 then
            set process.threads to status.threads
        end
        if status.name is not "" then
            set process.name to status.name
        end
    end
    set cmdline_text to nothing
    try
        set cmdline_text to files.read(proc_file(root, rpf_pid + "/cmdline"))
    catch error
        set cmdline_text to nothing
    end
    if cmdline_text is not nothing and length(cmdline_text) > 0 then
        set command to parse_cmdline(cmdline_text)
        if command is not "" then
            set process.command to command
        end
    end
    if process.command is "" then
        set process.command to process.name
    end
    give back process
end
to read_process(pid)
    give back read_process_from("/proc", pid)
end
to current_pid(root)
    set read to read_text_status(proc_file(root, "self/stat"))
    if read.ok is yes then
        set words to split_words(read.text)
        set pid to number_or(text_at(words, 0, "0"), 0)
        if pid > 0 then
            give back pid
        end
    end
    give back 0
end
to list_processes_checked(root)
    set processes to []
    set lpc_errors to []
    set lpc_names to []
    try
        set lpc_names to path.list(proc_root_path(root))
    catch error of Error problem
        give back {ok: no, processes: processes, errors: ["cannot list " + proc_root_path(root) + ": " + problem.message]}
    end
    for each lpc_name in lpc_names
        if is_digits(lpc_name) then
            set lpc_process to nothing
            try
                set lpc_process to read_process_from(root, lpc_name)
            catch error
                set lpc_process to nothing
            end
            if lpc_process is not nothing then
                set processes to push(processes, lpc_process)
            else
                set lpc_errors to push(lpc_errors, "cannot read process " + lpc_name)
            end
        end
    end
    give back {ok: yes, processes: processes, errors: lpc_errors}
end
to list_processes_from(root)
    give back list_processes_checked(root).processes
end
to list_processes()
    give back list_processes_from("/proc")
end
// ---- /proc/loadavg and /proc/uptime -------------------------------------
to parse_loadavg(value)
    set pla_words to split_words(value)
    set pla_load to {one: number_at(pla_words, 0), five: number_at(pla_words, 1), fifteen: number_at(pla_words, 2), running: 0, total_tasks: 0, last_pid: number_at(pla_words, 4)}
    if length(pla_words) > 3 then
        set pla_counts to text.split(pla_words[3], "/")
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
    end
    give back pla_load
end
to format_duration(seconds)
    set fdu_total to math.floor(clamp(number_or(seconds, 0), 0, 1000000000))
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
to parse_uptime(value)
    set pup_words to split_words(value)
    set pup_seconds to nonnegative(number_at(pup_words, 0))
    set pup_total to math.floor(pup_seconds)
    give back {seconds: pup_seconds, days: math.floor(pup_total / 86400), hours: math.floor(pup_total % 86400 / 3600), minutes: math.floor(pup_total % 3600 / 60), text: format_duration(pup_seconds)}
end
// ---- Snapshots and views -------------------------------------------------
to collect_snapshot_from(root)
    set base to proc_root_path(root)
    set stat_read to read_text_status(proc_file(base, "stat"))
    set mem_read to read_text_status(proc_file(base, "meminfo"))
    set errors to []
    set degraded to no
    if stat_read.ok is no then
        set errors to push(errors, "stat unavailable: " + stat_read.message)
        set degraded to yes
    end
    if mem_read.ok is no then
        set errors to push(errors, "meminfo unavailable: " + mem_read.message)
        set degraded to yes
    end
    set stat_lines to split_lines(stat_read.text)
    set parsed_cpu to parse_cpu_lines(stat_lines)
    set cpu to parsed_cpu.cpu
    if stat_read.ok is yes and text.trim(stat_read.text) is "" then
        set degraded to yes
        set errors to push(errors, "stat is empty")
    end
    if cpu.total <= 0 then
        if stat_read.ok is yes then
            set degraded to yes
            set errors to push(errors, "stat has no usable CPU counters")
        end
    end
    set memory to parse_meminfo(mem_read.text)
    if mem_read.ok is yes and text.trim(mem_read.text) is "" then
        set degraded to yes
        set errors to push(errors, "meminfo is empty")
    end
    if mem_read.ok is yes and memory.total <= 0 then
        set degraded to yes
        set errors to push(errors, "meminfo has no MemTotal")
    end
    set process_read to list_processes_checked(base)
    if process_read.ok is no then
        set degraded to yes
    end
    for each process_error in process_read.errors
        set errors to push(errors, process_error)
    end
    set load_read to read_text_status(proc_file(base, "loadavg"))
    set load to {one: 0, five: 0, fifteen: 0, running: 0, total_tasks: 0, last_pid: 0}
    if load_read.ok is yes then
        set load to parse_loadavg(load_read.text)
        if length(split_words(load_read.text)) < 4 then
            set degraded to yes
            set errors to push(errors, "loadavg is incomplete")
        end
    else
        set degraded to yes
        set errors to push(errors, "loadavg unavailable: " + load_read.message)
    end
    set uptime_read to read_text_status(proc_file(base, "uptime"))
    set uptime to {seconds: 0, days: 0, hours: 0, minutes: 0, text: "0s"}
    if uptime_read.ok is yes then
        set uptime to parse_uptime(uptime_read.text)
        if length(split_words(uptime_read.text)) < 2 then
            set degraded to yes
            set errors to push(errors, "uptime is incomplete")
        end
    else
        set degraded to yes
        set errors to push(errors, "uptime unavailable: " + uptime_read.message)
    end
    set now to time.now()
    give back {cpu: cpu, cpu_count: parsed_cpu.cpu_count, memory: memory, load: load, uptime: uptime, processes: process_read.processes, time_text: time.format(now.seconds, "%H:%M:%S"), epoch: now.seconds, proc_root: base, degraded: degraded, errors: errors}
end
to collect_snapshot()
    give back collect_snapshot_from("/proc")
end
to find_process(processes, pid)
    for each process in processes
        if process.pid is pid then
            give back process
        end
    end
    give back nothing
end
// PID reuse guard: a baseline entry with a different starttime belongs to an
// earlier process that happened to share the same pid, so its tick counters
// must not be charged to the new process. Older baselines lack starttime and
// keep the original pid-only behavior.
to same_process_identity(process, prior)
    if prior is nothing then
        give back no
    end
    set spi_current to record_get(process, "starttime", nothing)
    set spi_prior to record_get(prior, "starttime", nothing)
    if is_number(spi_current) and is_number(spi_prior) then
        if spi_current > 0 and spi_prior > 0 and spi_current is not spi_prior then
            give back no
        end
    end
    give back yes
end
to decorate_process(process, previous_processes, elapsed_ticks, total_memory, cpu_count)
    set prior to find_process(previous_processes, process.pid)
    set tick_delta to 0
    if same_process_identity(process, prior) is yes then
        set tick_delta to process.cpu_ticks - prior.cpu_ticks
        if tick_delta < 0 then
            set tick_delta to 0
        end
    end
    set cpu to 0
    if elapsed_ticks > 0 then
        set cpu to tick_delta / elapsed_ticks * 100 * cpu_count
    end
    set memory_percent to 0
    if total_memory > 0 then
        set memory_percent to process.rss_kb / total_memory * 100
    end
    give back {pid: process.pid, name: process.name, command: process.command, state: process.state, ppid: process.ppid, uid: process.uid, threads: process.threads, rss_kb: process.rss_kb, cpu_ticks: process.cpu_ticks, starttime: record_get(process, "starttime", 0), cpu: clamp(cpu, 0, 100 * cpu_count), mem_percent: clamp(memory_percent, 0, 100)}
end
to build_view(previous, current)
    set elapsed_ticks to current.cpu.total - previous.cpu.total
    if elapsed_ticks < 0 then
        set elapsed_ticks to 0
    end
    set processes to []
    for each process in current.processes
        set decorated to decorate_process(process, previous.processes, elapsed_ticks, current.memory.total, current.cpu_count)
        set processes to push(processes, decorated)
    end
    set degraded to no
    if record_get(current, "degraded", no) is yes then
        set degraded to yes
    end
    give back {cpu_usage: cpu_usage(previous.cpu, current.cpu), cpu_count: current.cpu_count, memory: current.memory, load: record_get(current, "load", {one: 0, five: 0, fifteen: 0, running: 0, total_tasks: 0, last_pid: 0}), uptime: record_get(current, "uptime", {seconds: 0, days: 0, hours: 0, minutes: 0, text: "0s"}), processes: processes, total_processes: length(processes), time_text: current.time_text, elapsed_ticks: elapsed_ticks, epoch: record_get(current, "epoch", 0), proc_root: record_get(current, "proc_root", "/proc"), degraded: degraded, errors: record_get(current, "errors", [])}
end
// ---- Rolling history and persistence ------------------------------------
to drop_first(values)
    set df_out to []
    set df_index to 0
    for each value in values
        if df_index >= 1 then
            set df_out to push(df_out, value)
        end
        set df_index to df_index + 1
    end
    give back df_out
end
to initial_history(capacity)
    set cap to number_or(capacity, DEFAULT_HISTORY_CAPACITY)
    set cap to clamp(math.floor(cap), 1, MAX_HISTORY_CAPACITY)
    give back {capacity: cap, samples: [], baseline: nothing, saves: 0, errors: 0, loads: 0, corruptions: 0, session: "", started_at: time.format(time.now().seconds, "%Y-%m-%d %H:%M:%S")}
end
to append_sample(values, value, capacity)
    set as_cap to clamp(math.floor(number_or(capacity, DEFAULT_HISTORY_CAPACITY)), 1, MAX_HISTORY_CAPACITY)
    set as_out to values
    if not is_list(as_out) then
        set as_out to []
    end
    set as_out to push(as_out, value)
    while length(as_out) > as_cap
        set as_out to drop_first(as_out)
    end
    give back as_out
end
to history_sample(view)
    set memory to record_get(view, "memory", {})
    set load to record_get(view, "load", {})
    set uptime to record_get(view, "uptime", {})
    give back {epoch: record_get(view, "epoch", 0), time_text: record_get(view, "time_text", ""), cpu_usage: record_get(view, "cpu_usage", 0), mem_percent: record_get(memory, "used_percent", 0), swap_percent: record_get(memory, "swap_percent", 0), used: record_get(memory, "used", 0), total: record_get(memory, "total", 0), load_one: record_get(load, "one", 0), uptime_seconds: record_get(uptime, "seconds", 0), processes: record_get(view, "total_processes", 0), degraded: record_get(view, "degraded", no)}
end
to history_summary(history)
    set summary to {samples: 0, cpu_min: 0, cpu_max: 0, cpu_avg: 0, mem_min: 0, mem_max: 0, mem_avg: 0}
    if not is_record(history) then
        give back summary
    end
    set samples to record_get(history, "samples", [])
    if not is_list(samples) then
        give back summary
    end
    set count to length(samples)
    if count is 0 then
        give back summary
    end
    set cpu_min to 0
    set cpu_max to 0
    set cpu_sum to 0
    set mem_min to 0
    set mem_max to 0
    set mem_sum to 0
    set index to 0
    for each sample in samples
        set cpu to number_or(record_get(sample, "cpu_usage", 0), 0)
        set mem to number_or(record_get(sample, "mem_percent", 0), 0)
        if index is 0 then
            set cpu_min to cpu
            set cpu_max to cpu
            set mem_min to mem
            set mem_max to mem
        else
            set cpu_min to smaller(cpu_min, cpu)
            set cpu_max to larger(cpu_max, cpu)
            set mem_min to smaller(mem_min, mem)
            set mem_max to larger(mem_max, mem)
        end
        set cpu_sum to cpu_sum + cpu
        set mem_sum to mem_sum + mem
        set index to index + 1
    end
    give back {samples: count, cpu_min: cpu_min, cpu_max: cpu_max, cpu_avg: cpu_sum / count, mem_min: mem_min, mem_max: mem_max, mem_avg: mem_sum / count}
end
to snapshot_payload(snapshot)
    set processes to []
    if is_list(snapshot.processes) then
        for each process in snapshot.processes
            set processes to push(processes, {pid: process.pid, name: process.name, command: process.command, state: process.state, ppid: process.ppid, uid: process.uid, threads: process.threads, rss_kb: process.rss_kb, cpu_ticks: process.cpu_ticks, starttime: record_get(process, "starttime", 0)})
        end
    end
    give back {cpu: snapshot.cpu, cpu_count: snapshot.cpu_count, memory: snapshot.memory, load: record_get(snapshot, "load", {one: 0, five: 0, fifteen: 0, running: 0, total_tasks: 0, last_pid: 0}), uptime: record_get(snapshot, "uptime", {seconds: 0, days: 0, hours: 0, minutes: 0, text: "0s"}), processes: processes, time_text: snapshot.time_text, epoch: record_get(snapshot, "epoch", 0), proc_root: record_get(snapshot, "proc_root", "/proc"), degraded: record_get(snapshot, "degraded", no), errors: record_get(snapshot, "errors", [])}
end
// Clamp a new sample's epoch to the newest sample already retained. A system
// clock step backwards must not make the rolling window non-chronological,
// because the checkpoint loader rejects out-of-order samples and would
// quarantine an otherwise healthy file on the next start.
to monotonic_sample(samples, sample)
    set ms_sample to sample
    if not is_record(ms_sample) then
        give back sample
    end
    if is_list(samples) and length(samples) > 0 then
        set ms_last to samples[length(samples) - 1]
        if is_record(ms_last) then
            set ms_last_epoch to record_get(ms_last, "epoch", nothing)
            if is_number(ms_last_epoch) then
                set ms_epoch to number_or(record_get(ms_sample, "epoch", 0), 0)
                if ms_epoch < ms_last_epoch then
                    set ms_sample.epoch to ms_last_epoch
                end
            end
        end
    end
    give back ms_sample
end
to update_history(history, view, snapshot)
    set cap to number_or(record_get(history, "capacity", DEFAULT_HISTORY_CAPACITY), DEFAULT_HISTORY_CAPACITY)
    set cap to clamp(math.floor(cap), 1, MAX_HISTORY_CAPACITY)
    set uh_samples to record_get(history, "samples", [])
    set uh_sample to monotonic_sample(uh_samples, history_sample(view))
    set samples to append_sample(uh_samples, uh_sample, cap)
    give back {capacity: cap, samples: samples, baseline: snapshot_payload(snapshot), saves: record_get(history, "saves", 0), errors: record_get(history, "errors", 0), loads: record_get(history, "loads", 0), corruptions: record_get(history, "corruptions", 0), session: record_get(history, "session", ""), started_at: record_get(history, "started_at", time.format(time.now().seconds, "%Y-%m-%d %H:%M:%S"))}
end
to previous_snapshot_for(history, root)
    if is_record(history) then
        if is_record(history.baseline) then
            give back history.baseline
        end
    end
    give back collect_snapshot_from(root)
end
to collect_view_from(history, interval, root)
    set cvf_previous to previous_snapshot_for(history, root)
    if interval > 0 then
        time.sleep(interval)
    end
    set cvf_current to collect_snapshot_from(root)
    set cvf_view to build_view(cvf_previous, cvf_current)
    set cvf_view.snapshot to cvf_current
    set cvf_view.history to update_history(history, cvf_view, cvf_current)
    give back cvf_view
end
to collect_view(interval)
    set history to initial_history(DEFAULT_HISTORY_CAPACITY)
    set view to collect_view_from(history, interval, "/proc")
    give back view
end
to history_payload(history)
    give back {capacity: record_get(history, "capacity", DEFAULT_HISTORY_CAPACITY), samples: record_get(history, "samples", []), baseline: record_get(history, "baseline", nothing), session: record_get(history, "session", ""), started_at: record_get(history, "started_at", ""), stats: {saves: record_get(history, "saves", 0), errors: record_get(history, "errors", 0), loads: record_get(history, "loads", 0), corruptions: record_get(history, "corruptions", 0)}}
end
to checkpoint_payload(history, options)
    give back {version: HISTORY_VERSION, app: SYSMON_NAME, app_version: SYSMON_VERSION, saved_at: time.format(time.now().seconds, "%Y-%m-%d %H:%M:%S"), epoch: time.now().seconds, interval: record_get(options, "interval", 1), payload: history_payload(history), config: {sort_field: record_get(options, "sort_field", "cpu"), sort_desc: record_get(options, "sort_desc", yes), page_size: record_get(options, "page_size", DEFAULT_PAGE_SIZE)}}
end
to format_checkpoint(payload)
    set body to json.stringify(payload)
    give back hash_sha256(body) + " " + body + "\n"
end
to strip_encoding_noise(value)
    if not is_text(value) then
        give back value
    end
    set sen_text to value
    set sen_bytes to bytes.from_text(sen_text)
    if length(sen_bytes) >= 3 then
        if sen_bytes[0] is 239 and sen_bytes[1] is 187 and sen_bytes[2] is 191 then
            set sen_text to text.slice(sen_text, 1, length(sen_text) - 1)
        end
    end
    set sen_done to no
    while sen_done is no and length(sen_text) > 0
        if text.ends_with(sen_text, "\r") then
            set sen_text to text.slice(sen_text, 0, length(sen_text) - 1)
        else if text.ends_with(sen_text, "\n") then
            set sen_text to text.slice(sen_text, 0, length(sen_text) - 1)
        else
            set sen_done to yes
        end
    end
    give back sen_text
end
to load_payload(line)
    if not is_text(line) then
        give back {ok: no, payload: nothing, message: "checkpoint is empty"}
    end
    set lp_line to strip_encoding_noise(line)
    if text.trim(lp_line) is "" then
        give back {ok: no, payload: nothing, message: "checkpoint is empty"}
    end
    if length(lp_line) > MAX_CHECKPOINT_BYTES then
        give back {ok: no, payload: nothing, message: "checkpoint is too large"}
    end
    set separator to text.index_of(lp_line, " ")
    if separator is nothing or separator is 0 then
        give back {ok: no, payload: nothing, message: "checkpoint has no checksum"}
    end
    set checksum to text.slice(lp_line, 0, separator)
    set body to text.slice(lp_line, separator + 1, length(lp_line) - separator - 1)
    if hash_sha256(body) is not checksum then
        give back {ok: no, payload: nothing, message: "checkpoint checksum mismatch"}
    end
    set payload to nothing
    try
        set payload to json.parse(body)
    catch error
        give back {ok: no, payload: nothing, message: "checkpoint is not valid JSON"}
    end
    if not is_record(payload) then
        give back {ok: no, payload: nothing, message: "checkpoint payload is not an object"}
    end
    give back {ok: yes, payload: payload, message: ""}
end
to normalize_sort_field(field)
    set nsf_value to text.lowercase(text.trim(to_text(field)))
    if nsf_value is "cpu" then
        give back "cpu"
    end
    if nsf_value is "mem" or nsf_value is "memory" or nsf_value is "rss" then
        give back "mem"
    end
    if nsf_value is "pid" then
        give back "pid"
    end
    if nsf_value is "name" or nsf_value is "command" then
        give back "name"
    end
    if nsf_value is "threads" or nsf_value is "thread" or nsf_value is "thr" then
        give back "threads"
    end
    if nsf_value is "state" then
        give back "state"
    end
    if nsf_value is "ppid" or nsf_value is "parent" then
        give back "ppid"
    end
    if nsf_value is "uid" or nsf_value is "user" then
        give back "uid"
    end
    give back ""
end
to baseline_valid(baseline)
    if not is_record(baseline) then
        give back no
    end
    set cpu to record_get(baseline, "cpu", nothing)
    if not is_record(cpu) then
        give back no
    end
    for each field in ["total", "idle", "iowait"]
        if not is_number(record_get(cpu, field, nothing)) then
            give back no
        end
    end
    set processes to record_get(baseline, "processes", nothing)
    if not is_list(processes) then
        give back no
    end
    for each process in processes
        if not is_record(process) then
            give back no
        end
        if not is_number(record_get(process, "pid", nothing)) then
            give back no
        end
        if not is_number(record_get(process, "cpu_ticks", nothing)) then
            give back no
        end
        set bv_starttime to record_get(process, "starttime", nothing)
        if bv_starttime is not nothing and not is_number(bv_starttime) then
            give back no
        end
    end
    give back yes
end
to sample_valid(sample)
    if not is_record(sample) then
        give back no
    end
    for each field in ["epoch", "cpu_usage", "mem_percent", "used", "total", "processes"]
        if not is_number(record_get(sample, field, nothing)) then
            give back no
        end
    end
    if not is_text(record_get(sample, "time_text", "")) then
        give back no
    end
    set sv_degraded to record_get(sample, "degraded", no)
    if sv_degraded is not yes and sv_degraded is not no then
        give back no
    end
    give back yes
end
to history_chronological(samples)
    if not is_list(samples) then
        give back no
    end
    set previous_epoch to nothing
    for each sample in samples
        if not is_record(sample) then
            give back no
        end
        set epoch to record_get(sample, "epoch", nothing)
        if not is_number(epoch) then
            give back no
        end
        if previous_epoch is not nothing then
            if epoch < previous_epoch then
                give back no
            end
        end
        set previous_epoch to epoch
    end
    give back yes
end
to checkpoint_valid(payload)
    if not is_record(payload) then
        give back no
    end
    if number_or(record_get(payload, "version", 0), 0) is not HISTORY_VERSION then
        give back no
    end
    if record_get(payload, "app", "") is not SYSMON_NAME then
        give back no
    end
    if not is_text(record_get(payload, "app_version", nothing)) then
        give back no
    end
    if not is_text(record_get(payload, "saved_at", nothing)) then
        give back no
    end
    if not is_number(record_get(payload, "epoch", nothing)) then
        give back no
    end
    set interval to record_get(payload, "interval", nothing)
    if not is_number(interval) then
        give back no
    end
    if interval < 0 or interval > MAX_INTERVAL then
        give back no
    end
    set inner to record_get(payload, "payload", nothing)
    if not is_record(inner) then
        give back no
    end
    set samples to record_get(inner, "samples", nothing)
    if not is_list(samples) then
        give back no
    end
    for each sample in samples
        if sample_valid(sample) is no then
            give back no
        end
    end
    if history_chronological(samples) is no then
        give back no
    end
    set baseline to record_get(inner, "baseline", nothing)
    if baseline is not nothing then
        if baseline_valid(baseline) is no then
            give back no
        end
    end
    set capacity to record_get(inner, "capacity", nothing)
    if not is_number(capacity) then
        give back no
    end
    if capacity < 1 or capacity > MAX_HISTORY_CAPACITY then
        give back no
    end
    if math.floor(capacity) is not capacity then
        give back no
    end
    if length(samples) > capacity then
        give back no
    end
    set inner_session to record_get(inner, "session", nothing)
    if inner_session is not nothing then
        if not is_text(inner_session) then
            give back no
        end
    end
    set inner_started_at to record_get(inner, "started_at", nothing)
    if inner_started_at is not nothing then
        if not is_text(inner_started_at) then
            give back no
        end
    end
    set stats to record_get(inner, "stats", nothing)
    if stats is not nothing then
        if not is_record(stats) then
            give back no
        end
        for each stat_name in ["saves", "errors", "loads", "corruptions"]
            set stat_value to record_get(stats, stat_name, nothing)
            if stat_value is not nothing then
                if not is_number(stat_value) then
                    give back no
                end
                if stat_value < 0 then
                    give back no
                end
            end
        end
    end
    set config to record_get(payload, "config", nothing)
    if config is not nothing then
        if not is_record(config) then
            give back no
        end
        set config_sort_field to record_get(config, "sort_field", nothing)
        if not is_text(config_sort_field) then
            give back no
        end
        if normalize_sort_field(config_sort_field) is "" then
            give back no
        end
        set config_page_size to record_get(config, "page_size", nothing)
        if not is_number(config_page_size) then
            give back no
        end
        if config_page_size < 1 or config_page_size > MAX_PAGE_SIZE then
            give back no
        end
        if math.floor(config_page_size) is not config_page_size then
            give back no
        end
        set config_sort_desc to record_get(config, "sort_desc", yes)
        if config_sort_desc is not yes and config_sort_desc is not no then
            give back no
        end
    end
    give back yes
end
to history_from_payload(payload)
    set inner to record_get(payload, "payload", {})
    set history to initial_history(record_get(inner, "capacity", DEFAULT_HISTORY_CAPACITY))
    set history.samples to record_get(inner, "samples", [])
    set history.baseline to record_get(inner, "baseline", nothing)
    set history.session to record_get(inner, "session", "")
    set history.started_at to record_get(inner, "started_at", history.started_at)
    set stats to record_get(inner, "stats", {})
    set history.saves to number_or(record_get(stats, "saves", 0), 0)
    set history.errors to number_or(record_get(stats, "errors", 0), 0)
    set history.loads to number_or(record_get(stats, "loads", 0), 0)
    set history.corruptions to number_or(record_get(stats, "corruptions", 0), 0)
    set history.loads to history.loads + 1
    give back history
end
to remove_file_quiet(path)
    if not is_text(path) then
        give back nothing
    end
    if text.trim(path) is "" then
        give back nothing
    end
    if files.exists(path) is no then
        give back nothing
    end
    try
        files.delete(path)
    catch error
        give back nothing
    end
    give back nothing
end
to unique_temp_path(base, tag)
    set utp_base to base
    if not is_text(utp_base) then
        give back ""
    end
    if text.trim(utp_base) is "" then
        give back ""
    end
    set utp_now to time.now()
    set utp_pid to current_pid("/proc")
    set utp_counter to 0
    set utp_candidate to utp_base + "." + to_text(tag) + "." + to_text(utp_pid) + "." + to_text(utp_now.seconds) + "." + to_text(utp_now.nanoseconds)
    while files.exists(utp_candidate) and utp_counter < 100
        set utp_counter to utp_counter + 1
        set utp_candidate to utp_base + "." + to_text(tag) + "." + to_text(utp_pid) + "." + to_text(utp_now.seconds) + "." + to_text(utp_now.nanoseconds) + "." + to_text(utp_counter)
    end
    if files.exists(utp_candidate) then
        give back ""
    end
    give back utp_candidate
end
to backup_checkpoint(path)
    if not is_text(path) then
        give back {ok: no, message: "no checkpoint path given"}
    end
    if text.trim(path) is "" then
        give back {ok: no, message: "no checkpoint path given"}
    end
    if files.exists(path) is no then
        give back {ok: no, message: "checkpoint not found: " + path}
    end
    set bc_read to read_text_status(path)
    if bc_read.ok is no then
        give back {ok: no, message: "cannot read checkpoint for backup: " + bc_read.message}
    end
    set bc_lines to split_lines(bc_read.text)
    if length(bc_lines) is 0 then
        give back {ok: no, message: "existing checkpoint is empty; backup skipped"}
    end
    set bc_loaded to load_payload(bc_lines[0])
    if bc_loaded.ok is no then
        give back {ok: no, message: "existing checkpoint is not valid; backup skipped"}
    end
    if checkpoint_valid(bc_loaded.payload) is no then
        give back {ok: no, message: "existing checkpoint is not valid; backup skipped"}
    end
    set bc_index to 1
    while bc_index < length(bc_lines)
        if text.trim(bc_lines[bc_index]) is not "" then
            give back {ok: no, message: "existing checkpoint has trailing data; backup skipped"}
        end
        set bc_index to bc_index + 1
    end
    set bc_backup to path + BACKUP_SUFFIX
    set bc_temporary to unique_temp_path(bc_backup, "tmp")
    if bc_temporary is "" then
        give back {ok: no, message: "cannot choose a checkpoint backup temporary path for " + bc_backup}
    end
    try
        files.write(bc_temporary, bc_read.text)
        files.rename(bc_temporary, bc_backup)
    catch error of Error problem
        remove_file_quiet(bc_temporary)
        give back {ok: no, message: "cannot write checkpoint backup " + bc_backup + ": " + problem.message}
    end
    give back {ok: yes, message: ""}
end
to write_checkpoint(path, payload)
    if not is_text(path) then
        give back {ok: no, message: "no checkpoint path given"}
    end
    if text.trim(path) is "" then
        give back {ok: no, message: "no checkpoint path given"}
    end
    set wcp_text to format_checkpoint(payload)
    if length(wcp_text) > MAX_CHECKPOINT_BYTES then
        give back {ok: no, message: "checkpoint is too large to write"}
    end
    // Preserve a valid primary if its rollback copy cannot be refreshed. A
    // corrupt or missing primary is still replaced, and a failed write leaves
    // the existing checkpoint untouched through the temp-file rename.
    set wcp_backup to backup_checkpoint(path)
    if wcp_backup.ok is no and files.exists(path) is yes then
        set wcp_existing_valid to no
        set wcp_read to read_text_status(path)
        if wcp_read.ok is yes then
            set wcp_lines to split_lines(wcp_read.text)
            if length(wcp_lines) > 0 then
                set wcp_loaded to load_payload(wcp_lines[0])
                if wcp_loaded.ok is yes then
                    if checkpoint_valid(wcp_loaded.payload) is yes then
                        set wcp_existing_valid to yes
                    end
                end
            end
        end
        if wcp_existing_valid is yes then
            give back {ok: no, message: "refusing to replace a valid checkpoint without a backup: " + wcp_backup.message}
        end
    end
    set wcp_temporary to unique_temp_path(path, "tmp")
    if wcp_temporary is "" then
        give back {ok: no, message: "cannot choose a checkpoint temporary path for " + path}
    end
    try
        files.write(wcp_temporary, wcp_text)
        files.rename(wcp_temporary, path)
    catch error of Error problem
        remove_file_quiet(wcp_temporary)
        give back {ok: no, message: "cannot write checkpoint " + path + ": " + problem.message}
    end
    give back {ok: yes, message: ""}
end
to save_checkpoint(path, history, options)
    if not is_text(path) then
        give back {ok: no, history: history, message: "no checkpoint path given"}
    end
    if text.trim(path) is "" then
        give back {ok: no, history: history, message: "no checkpoint path given"}
    end
    set payload to checkpoint_payload(history, options)
    if checkpoint_valid(payload) is no then
        set invalid to history
        set invalid.errors to record_get(history, "errors", 0) + 1
        give back {ok: no, history: invalid, message: "refusing to write an invalid checkpoint"}
    end
    set saved to write_checkpoint(path, payload)
    if saved.ok is no then
        set failed to history
        set failed.errors to record_get(history, "errors", 0) + 1
        give back {ok: no, history: failed, message: saved.message}
    end
    set next to history
    set next.saves to record_get(history, "saves", 0) + 1
    give back {ok: yes, history: next, message: ""}
end
to read_checkpoint(path)
    if not is_text(path) then
        give back {ok: no, payload: nothing, history: nothing, message: "no checkpoint path given"}
    end
    if text.trim(path) is "" then
        give back {ok: no, payload: nothing, history: nothing, message: "no checkpoint path given"}
    end
    if files.exists(path) is no then
        give back {ok: no, payload: nothing, history: nothing, message: "checkpoint not found: " + path}
    end
    set lines to []
    try
        set lines to files.lines(path)
    catch error of Error problem
        give back {ok: no, payload: nothing, history: nothing, message: "cannot read checkpoint: " + problem.message}
    end
    if length(lines) is 0 then
        give back {ok: no, payload: nothing, history: nothing, message: "checkpoint is empty"}
    end
    set rc_index to 1
    while rc_index < length(lines)
        if text.trim(lines[rc_index]) is not "" then
            give back {ok: no, payload: nothing, history: nothing, message: "checkpoint has trailing data"}
        end
        set rc_index to rc_index + 1
    end
    set loaded to load_payload(lines[0])
    if loaded.ok is no then
        give back {ok: no, payload: nothing, history: nothing, message: loaded.message}
    end
    if checkpoint_valid(loaded.payload) is no then
        give back {ok: no, payload: nothing, history: nothing, message: "checkpoint is not a valid sysmon state"}
    end
    give back {ok: yes, payload: loaded.payload, history: history_from_payload(loaded.payload), message: ""}
end
to load_checkpoint(path)
    give back read_checkpoint(path)
end
to base_name(value)
    set trimmed_name to to_text(value)
    while length(trimmed_name) > 1 and text.ends_with(trimmed_name, "/")
        set trimmed_name to text.slice(trimmed_name, 0, length(trimmed_name) - 1)
    end
    set slash to text.last_index_of(trimmed_name, "/")
    if slash is nothing then
        give back trimmed_name
    end
    give back text.slice(trimmed_name, slash + 1, length(trimmed_name) - slash - 1)
end
to parent_dir(value)
    set trimmed_dir to to_text(value)
    while length(trimmed_dir) > 1 and text.ends_with(trimmed_dir, "/")
        set trimmed_dir to text.slice(trimmed_dir, 0, length(trimmed_dir) - 1)
    end
    set slash to text.last_index_of(trimmed_dir, "/")
    if slash is nothing then
        give back "."
    end
    if slash is 0 then
        give back "/"
    end
    give back text.slice(trimmed_dir, 0, slash)
end
to quarantine_target(path)
    set base to path + ".corrupt." + to_text(time.now().seconds)
    set candidate to base
    set suffix to 0
    while files.exists(candidate) is yes
        set suffix to suffix + 1
        set candidate to base + "." + to_text(suffix)
    end
    give back candidate
end
to quarantine_checkpoint(path)
    if not is_text(path) then
        give back ""
    end
    if text.trim(path) is "" then
        give back ""
    end
    if files.exists(path) is no then
        give back ""
    end
    set backup to quarantine_target(path)
    try
        files.rename(path, backup)
    catch error
        give back ""
    end
    give back backup
end
to quarantine_epoch(name, prefix)
    if not text.starts_with(name, prefix) then
        give back 0
    end
    set rest to text.slice(name, length(prefix), length(name) - length(prefix))
    set dot to text.index_of(rest, ".")
    set digits to rest
    if dot is not nothing then
        set digits to text.slice(rest, 0, dot)
    end
    give back number_or(digits, 0)
end
to prune_quarantine(path, keep)
    if not is_text(path) then
        give back {ok: no, removed: 0, message: "no checkpoint path given"}
    end
    if text.trim(path) is "" then
        give back {ok: no, removed: 0, message: "no checkpoint path given"}
    end
    set keep_count to larger(0, math.floor(number_or(keep, 0)))
    set directory to parent_dir(path)
    set prefix to base_name(path) + ".corrupt."
    set names to []
    try
        set names to path.list(directory)
    catch error of Error problem
        give back {ok: no, removed: 0, message: "cannot list " + directory + ": " + problem.message}
    end
    set matches to []
    for each name in names
        if text.starts_with(name, prefix) then
            set matches to push(matches, {name: name, epoch: quarantine_epoch(name, prefix), full: path.join(directory, name)})
        end
    end
    set ordered to sort(matches, "epoch")
    set removed to 0
    set index to 0
    set limit to length(ordered) - keep_count
    while index < limit
        try
            files.delete(ordered[index].full)
            set removed to removed + 1
        catch error
            set removed to removed
        end
        set index to index + 1
    end
    give back {ok: yes, removed: removed, message: ""}
end
to restore_backup(path)
    if not is_text(path) then
        give back {ok: no, restored: no, quarantined: "", message: "no checkpoint path given"}
    end
    if text.trim(path) is "" then
        give back {ok: no, restored: no, quarantined: "", message: "no checkpoint path given"}
    end
    set backup_path to path + BACKUP_SUFFIX
    if files.exists(backup_path) is no then
        give back {ok: no, restored: no, quarantined: "", message: "backup not found: " + backup_path}
    end
    set primary to read_checkpoint(path)
    if primary.ok is yes then
        give back {ok: yes, restored: no, quarantined: "", message: "primary checkpoint is valid"}
    end
    set backup to read_checkpoint(backup_path)
    if backup.ok is no then
        give back {ok: no, restored: no, quarantined: "", message: "backup is not valid: " + backup.message}
    end
    set content to read_text_status(backup_path)
    if content.ok is no then
        give back {ok: no, restored: no, quarantined: "", message: "cannot read backup: " + content.message}
    end
    set temporary to unique_temp_path(path, "restore")
    if temporary is "" then
        give back {ok: no, restored: no, quarantined: "", message: "cannot choose a checkpoint restore temporary path for " + path}
    end
    try
        files.write(temporary, content.text)
    catch error of Error problem
        remove_file_quiet(temporary)
        give back {ok: no, restored: no, quarantined: "", message: "cannot stage checkpoint repair: " + problem.message}
    end
    set quarantined to quarantine_checkpoint(path)
    try
        files.rename(temporary, path)
    catch error of Error problem
        remove_file_quiet(temporary)
        give back {ok: no, restored: no, quarantined: quarantined, message: "cannot repair checkpoint: " + problem.message}
    end
    prune_quarantine(path, QUARANTINE_KEEP)
    give back {ok: yes, restored: yes, quarantined: quarantined, message: ""}
end
to recover_missing_primary(target, backup_path)
    set content to read_text_status(backup_path)
    if content.ok is no then
        give back no
    end
    set temporary to unique_temp_path(target, "restore")
    if temporary is "" then
        give back no
    end
    try
        files.write(temporary, content.text)
        files.rename(temporary, target)
    catch error
        remove_file_quiet(temporary)
        give back no
    end
    give back yes
end
to load_or_recover_checkpoint(path, capacity)
    if not is_text(path) then
        give back {ok: no, history: initial_history(capacity), recovered: no, fresh: yes, backup: "", message: "no checkpoint path given"}
    end
    if text.trim(path) is "" then
        give back {ok: no, history: initial_history(capacity), recovered: no, fresh: yes, backup: "", message: "no checkpoint path given"}
    end
    if files.exists(path) is no then
        set missing_backup_path to path + BACKUP_SUFFIX
        set missing_backup to nothing
        if files.exists(missing_backup_path) is yes then
            set missing_backup to read_checkpoint(missing_backup_path)
        end
        if missing_backup is not nothing then
            if missing_backup.ok is yes then
                recover_missing_primary(path, missing_backup_path)
                give back {ok: yes, history: missing_backup.history, recovered: no, fresh: no, backup: "", backup_used: yes, message: ""}
            end
            set missing_quarantine to quarantine_checkpoint(missing_backup_path)
            prune_quarantine(missing_backup_path, QUARANTINE_KEEP)
            set missing_recovered to initial_history(capacity)
            set missing_recovered.corruptions to record_get(missing_recovered, "corruptions", 0) + 1
            give back {ok: yes, history: missing_recovered, recovered: yes, fresh: yes, backup: missing_quarantine, backup_used: no, message: missing_backup.message}
        end
        give back {ok: yes, history: initial_history(capacity), recovered: no, fresh: yes, backup: "", backup_used: no, message: ""}
    end
    set loaded to read_checkpoint(path)
    if loaded.ok is yes then
        give back {ok: yes, history: loaded.history, recovered: no, fresh: no, backup: "", backup_used: no, message: ""}
    end
    set backup_path to path + BACKUP_SUFFIX
    set backup_loaded to read_checkpoint(backup_path)
    set backup to quarantine_checkpoint(path)
    prune_quarantine(path, QUARANTINE_KEEP)
    if backup_loaded.ok is yes then
        set restored to backup_loaded.history
        set restored.corruptions to record_get(restored, "corruptions", 0) + 1
        give back {ok: yes, history: restored, recovered: yes, fresh: no, backup: backup, backup_used: yes, message: loaded.message}
    end
    set backup_quarantine to quarantine_checkpoint(backup_path)
    if backup_quarantine is not "" then
        set backup to backup_quarantine
    end
    prune_quarantine(backup_path, QUARANTINE_KEEP)
    set recovered to initial_history(capacity)
    set recovered.corruptions to record_get(recovered, "corruptions", 0) + 1
    give back {ok: yes, history: recovered, recovered: yes, fresh: yes, backup: backup, backup_used: no, message: loaded.message}
end
// ---- Single-instance lock -----------------------------------------------
to lock_payload(pid, session)
    set now to time.now().seconds
    give back {pid: pid, session: session, started_at: time.format(now, "%Y-%m-%d %H:%M:%S"), started_epoch: now, heartbeat: now, beats: 0, app: SYSMON_NAME, version: SYSMON_VERSION}
end
to lock_valid(owner)
    if not is_record(owner) then
        give back no
    end
    set owner_pid to record_get(owner, "pid", nothing)
    if not is_number(owner_pid) then
        give back no
    end
    if owner_pid <= 0 then
        give back no
    end
    set owner_session to record_get(owner, "session", nothing)
    if not is_text(owner_session) then
        give back no
    end
    if text.trim(owner_session) is "" then
        give back no
    end
    set owner_app to record_get(owner, "app", SYSMON_NAME)
    if not is_text(owner_app) then
        give back no
    end
    if owner_app is not "" and owner_app is not SYSMON_NAME then
        give back no
    end
    set owner_version to record_get(owner, "version", "")
    if not is_text(owner_version) then
        give back no
    end
    set owner_beats to record_get(owner, "beats", 0)
    if not is_number(owner_beats) then
        give back no
    end
    if owner_beats < 0 then
        give back no
    end
    set owner_heartbeat to record_get(owner, "heartbeat", 0)
    if not is_number(owner_heartbeat) then
        give back no
    end
    if owner_heartbeat < 0 then
        give back no
    end
    give back yes
end
to read_lock(path)
    set read to read_text_status(path)
    if read.ok is no then
        give back {ok: no, owner: nothing, message: read.message}
    end
    set owner to nothing
    try
        set owner to json.parse(text.trim(read.text))
    catch error
        give back {ok: no, owner: nothing, message: "lock is not valid JSON"}
    end
    if not is_record(owner) then
        give back {ok: no, owner: nothing, message: "lock payload is not an object"}
    end
    if lock_valid(owner) is no then
        give back {ok: no, owner: nothing, message: "lock payload is invalid"}
    end
    give back {ok: yes, owner: owner, message: ""}
end
to pid_alive(pid, root)
    set number to number_or(pid, 0)
    if number <= 0 then
        give back no
    end
    give back files.exists(proc_file(root, to_text(number)))
end
to lock_stale(path, root)
    set current to read_lock(path)
    if current.ok is no then
        give back yes
    end
    set owner_pid to number_or(record_get(current.owner, "pid", 0), 0)
    if owner_pid <= 0 then
        give back yes
    end
    give back not pid_alive(owner_pid, root)
end
to lock_stale_aged(path, root, max_age)
    if lock_stale(path, root) is yes then
        give back yes
    end
    set current to read_lock(path)
    if current.ok is no then
        give back yes
    end
    set heartbeat to record_get(current.owner, "heartbeat", nothing)
    if not is_number(heartbeat) then
        give back no
    end
    set age_limit to number_or(max_age, 0)
    if age_limit <= 0 then
        give back no
    end
    set age to time.now().seconds - heartbeat
    give back age > age_limit
end
to acquire_lock_internal(path, pid, session, root, max_age)
    if not is_text(path) then
        give back {ok: no, acquired: no, stale: no, owner: nothing, message: "no lock path given"}
    end
    if text.trim(path) is "" then
        give back {ok: no, acquired: no, stale: no, owner: nothing, message: "no lock path given"}
    end
    set ali_stale to no
    if files.exists(path) is yes then
        set ali_current to read_lock(path)
        if ali_current.ok is yes then
            set ali_owner_pid to number_or(record_get(ali_current.owner, "pid", 0), 0)
            if ali_owner_pid > 0 and ali_owner_pid is not pid then
                if pid_alive(ali_owner_pid, root) is yes then
                    set ali_reclaim to no
                    if number_or(max_age, 0) > 0 then
                        set ali_reclaim to lock_stale_aged(path, root, max_age)
                    end
                    if ali_reclaim is no then
                        give back {ok: no, acquired: no, stale: no, owner: ali_current.owner, message: "another sysmon is already running (pid " + to_text(ali_owner_pid) + ")"}
                    end
                    set ali_stale to yes
                else
                    set ali_stale to yes
                end
            else if ali_owner_pid is not pid then
                set ali_stale to yes
            end
        else
            set ali_stale to yes
        end
    end
    set ali_payload to lock_payload(pid, session)
    set ali_temporary to unique_temp_path(path, "lock")
    if ali_temporary is "" then
        give back {ok: no, acquired: no, stale: ali_stale, owner: ali_payload, message: "cannot choose a lock temporary path for " + path}
    end
    try
        files.write(ali_temporary, json.stringify(ali_payload) + "\n")
        files.rename(ali_temporary, path)
    catch error of Error problem
        remove_file_quiet(ali_temporary)
        give back {ok: no, acquired: no, stale: ali_stale, owner: ali_payload, message: "cannot write lock " + path + ": " + problem.message}
    end
    give back {ok: yes, acquired: yes, stale: ali_stale, owner: ali_payload, message: ""}
end
to acquire_lock(path, pid, session, root)
    give back acquire_lock_internal(path, pid, session, root, 0)
end
to acquire_lock_aged(path, pid, session, root, max_age)
    give back acquire_lock_internal(path, pid, session, root, max_age)
end
to release_lock(path, pid)
    if not is_text(path) then
        give back {ok: no, message: "no lock path given"}
    end
    if text.trim(path) is "" then
        give back {ok: no, message: "no lock path given"}
    end
    if files.exists(path) is no then
        give back {ok: yes, message: ""}
    end
    set current to read_lock(path)
    if current.ok is yes then
        set owner_pid to number_or(record_get(current.owner, "pid", 0), 0)
        if owner_pid is not pid then
            give back {ok: no, message: "lock is owned by pid " + to_text(owner_pid)}
        end
    end
    try
        files.delete(path)
    catch error of Error problem
        give back {ok: no, message: "cannot remove lock " + path + ": " + problem.message}
    end
    give back {ok: yes, message: ""}
end
to release_lock_session(path, pid, session)
    if not is_text(path) then
        give back {ok: no, released: no, message: "no lock path given"}
    end
    if text.trim(path) is "" then
        give back {ok: no, released: no, message: "no lock path given"}
    end
    if files.exists(path) is no then
        give back {ok: yes, released: no, message: ""}
    end
    set current to read_lock(path)
    if current.ok is no then
        give back {ok: no, released: no, message: "lock is not valid: " + current.message}
    end
    set owner_pid to number_or(record_get(current.owner, "pid", 0), 0)
    set owner_session to to_text(record_get(current.owner, "session", ""))
    if owner_pid is not pid or owner_session is not session then
        give back {ok: no, released: no, message: "lock is owned by another session"}
    end
    try
        files.delete(path)
    catch error of Error problem
        give back {ok: no, released: no, message: "cannot remove lock " + path + ": " + problem.message}
    end
    give back {ok: yes, released: yes, message: ""}
end
to heartbeat_lock(path, pid, session)
    if not is_text(path) then
        give back {ok: no, updated: no, owner: nothing, beats: 0, message: "no lock path given"}
    end
    if text.trim(path) is "" then
        give back {ok: no, updated: no, owner: nothing, beats: 0, message: "no lock path given"}
    end
    if files.exists(path) is no then
        give back {ok: no, updated: no, owner: nothing, beats: 0, message: "lock not found: " + path}
    end
    set current to read_lock(path)
    if current.ok is no then
        give back {ok: no, updated: no, owner: nothing, beats: 0, message: "lock is not valid: " + current.message}
    end
    set owner_pid to number_or(record_get(current.owner, "pid", 0), 0)
    set owner_session to to_text(record_get(current.owner, "session", ""))
    if owner_pid is not pid or owner_session is not session then
        give back {ok: no, updated: no, owner: current.owner, beats: 0, message: "lock is owned by another session"}
    end
    set beats to number_or(record_get(current.owner, "beats", 0), 0) + 1
    set updated to current.owner
    set hb_now to time.now().seconds
    set hb_previous to number_or(record_get(current.owner, "heartbeat", 0), 0)
    if hb_now < hb_previous then
        set hb_now to hb_previous
    end
    set updated.heartbeat to hb_now
    set updated.updated_at to time.format(hb_now, "%Y-%m-%d %H:%M:%S")
    set updated.beats to beats
    set temporary to unique_temp_path(path, "lock")
    if temporary is "" then
        give back {ok: no, updated: no, owner: current.owner, beats: number_or(record_get(current.owner, "beats", 0), 0), message: "cannot choose a lock temporary path for " + path}
    end
    try
        files.write(temporary, json.stringify(updated) + "\n")
        files.rename(temporary, path)
    catch error of Error problem
        remove_file_quiet(temporary)
        give back {ok: no, updated: no, owner: current.owner, beats: number_or(record_get(current.owner, "beats", 0), 0), message: "cannot update lock " + path + ": " + problem.message}
    end
    give back {ok: yes, updated: yes, owner: updated, beats: beats, message: ""}
end
to default_lock_path(history_path)
    if not is_text(history_path) then
        give back ""
    end
    if text.trim(history_path) is "" then
        give back ""
    end
    give back history_path + DEFAULT_LOCK_SUFFIX
end
to new_session(pid)
    give back to_text(pid) + "-" + to_text(time.now().seconds)
end
// ---- Formatting ----------------------------------------------------------
to format_decimal(value, places)
    set factor to 1
    repeat places times
        set factor to factor * 10
    end
    give back to_text(math.round(value * factor) / factor)
end
to format_size(kilobytes)
    if kilobytes >= 1048576 then
        give back format_decimal(kilobytes / 1048576, 1) + " GB"
    end
    if kilobytes >= 1024 then
        give back format_decimal(kilobytes / 1024, 1) + " MB"
    end
    give back to_text(kilobytes) + " kB"
end
to bar(percent, width)
    if width <= 0 then
        give back ""
    end
    set filled to math.floor(clamp(percent, 0, 100) / 100 * width)
    set result to ""
    for each column from 1 to width
        if column <= filled then
            set result to result + "="
        else
            set result to result + "-"
        end
    end
    give back result
end
to fit(value, width)
    if width <= 0 then
        give back ""
    end
    if length(value) > width then
        give back text.slice(value, 0, width)
    end
    give back text.pad(value, width, " ")
end
to fit_right(value, width)
    if width <= 0 then
        give back ""
    end
    set shortened to value
    if length(value) > width then
        set shortened to text.slice(value, 0, width)
    end
    give back text.align(shortened, width, "right")
end
// ---- Navigation state ----------------------------------------------------
to initial_state(page_size)
    give back {selected: 0, offset: 0, page_size: page_size, sort_field: "cpu", sort_desc: yes, show_help: no, message: "", running: yes}
end
to keep_visible(state, count)
    if count <= 0 then
        set state.selected to 0
        set state.offset to 0
        give back state
    end
    set state.selected to clamp(state.selected, 0, count - 1)
    if state.selected < state.offset then
        set state.offset to state.selected
    end
    if state.selected >= state.offset + state.page_size then
        set state.offset to state.selected - state.page_size + 1
    end
    set state.offset to clamp(state.offset, 0, larger(0, count - state.page_size))
    give back state
end
to cycle_sort(field)
    if field is "cpu" then
        give back {field: "mem", desc: yes}
    else if field is "mem" then
        give back {field: "pid", desc: no}
    else if field is "pid" then
        give back {field: "name", desc: no}
    end
    give back {field: "cpu", desc: yes}
end
to apply_key(state, key, count)
    set aky_command to text.lowercase(text.trim(key))
    if aky_command is "q" or aky_command is "quit" or aky_command is "exit" or aky_command is "" then
        set state.running to no
        give back state
    end
    if aky_command is "j" or aky_command is "down" then
        set state.selected to state.selected + 1
        set state.message to ""
    else if aky_command is "k" or aky_command is "up" then
        set state.selected to state.selected - 1
        set state.message to ""
    else if aky_command is "home" or aky_command is "g" then
        set state.selected to 0
        set state.message to ""
    else if aky_command is "end" then
        set state.selected to count - 1
        set state.message to ""
    else if aky_command is "next" or aky_command is "pagedown" or aky_command is "pgdn" then
        set state.selected to state.selected + state.page_size
        set state.message to ""
    else if aky_command is "prev" or aky_command is "pageup" or aky_command is "pgup" then
        set state.selected to state.selected - state.page_size
        set state.message to ""
    else if aky_command is "s" or aky_command is "sort" then
        set aky_order to cycle_sort(state.sort_field)
        set state.sort_field to aky_order.field
        set state.sort_desc to aky_order.desc
        set state.selected to 0
        set state.offset to 0
        set state.message to "Sorted by " + aky_order.field
    else if aky_command is "h" or aky_command is "?" then
        if state.show_help is yes then
            set state.show_help to no
        else
            set state.show_help to yes
        end
        set state.message to ""
    else if aky_command is "c" or aky_command is "clear" then
        set state.message to ""
    else if aky_command is "r" or aky_command is "refresh" then
        set state.message to "Refreshed"
    else
        set state.message to "Unknown key: " + aky_command
    end
    give back keep_visible(state, count)
end
to sort_key_for(field)
    set skf_value to text.lowercase(text.trim(to_text(field)))
    if skf_value is "mem" or skf_value is "memory" or skf_value is "rss" then
        give back "mem_percent"
    end
    if skf_value is "command" then
        give back "name"
    end
    give back skf_value
end
to sort_processes(processes, field, descending)
    if not is_list(processes) then
        give back []
    end
    set ordered to processes
    try
        set ordered to sort(processes, sort_key_for(field))
    catch error
        try
            set ordered to sort(processes)
        catch inner_error
            set ordered to processes
        end
    end
    if descending then
        set ordered to reverse(ordered)
    end
    give back ordered
end
to process_matches_filter(process, pattern)
    set pmf_name to text.lowercase(to_text(record_get(process, "name", "")))
    set pmf_command to text.lowercase(to_text(record_get(process, "command", "")))
    set pmf_pid to to_text(number_or(record_get(process, "pid", 0), 0))
    if text.contains(pmf_name, pattern) then
        give back yes
    end
    if text.contains(pmf_command, pattern) then
        give back yes
    end
    give back pmf_pid is pattern
end
to filter_processes(processes, pattern)
    if not is_list(processes) then
        give back []
    end
    set fp_pattern to text.lowercase(text.trim(to_text(pattern)))
    if fp_pattern is "" then
        give back processes
    end
    set fp_out to []
    for each fp_process in processes
        if process_matches_filter(fp_process, fp_pattern) is yes then
            set fp_out to push(fp_out, fp_process)
        end
    end
    give back fp_out
end
to state_matches(state_value, spec)
    set wanted to text.uppercase(text.trim(to_text(spec)))
    if wanted is "" then
        give back yes
    end
    set state_text to text.uppercase(text.trim(to_text(state_value)))
    if state_text is "" then
        set state_text to "?"
    end
    for each part in text.split(wanted, ",")
        set token to text.trim(part)
        if token is not "" then
            if state_text is token then
                give back yes
            end
        end
    end
    give back no
end
to uid_matches(process, uid_filter)
    set wanted to number_or(uid_filter, -1)
    if wanted < 0 then
        give back yes
    end
    set actual to number_or(record_get(process, "uid", -1), -1)
    give back actual is math.floor(wanted)
end
to filter_processes_advanced(processes, pattern, state_filter, uid_filter)
    if not is_list(processes) then
        give back []
    end
    set advanced_pattern to text.lowercase(text.trim(to_text(pattern)))
    set advanced_state to text.trim(to_text(state_filter))
    set advanced_uid to number_or(uid_filter, -1)
    if advanced_uid < 0 then
        set advanced_uid to -1
    else
        set advanced_uid to math.floor(advanced_uid)
    end
    if advanced_pattern is "" and advanced_state is "" and advanced_uid < 0 then
        give back processes
    end
    set advanced_out to []
    for each candidate in processes
        set pattern_ok to yes
        if advanced_pattern is not "" then
            set pattern_ok to process_matches_filter(candidate, advanced_pattern)
        end
        if pattern_ok is yes and state_matches(record_get(candidate, "state", ""), advanced_state) is yes then
            if uid_matches(candidate, advanced_uid) is yes then
                set advanced_out to push(advanced_out, candidate)
            end
        end
    end
    give back advanced_out
end
to exclude_processes(processes, pattern)
    if not is_list(processes) then
        give back []
    end
    set ex_pattern to text.lowercase(text.trim(to_text(pattern)))
    if ex_pattern is "" then
        give back processes
    end
    set ex_out to []
    for each ex_process in processes
        if process_matches_filter(ex_process, ex_pattern) is no then
            set ex_out to push(ex_out, ex_process)
        end
    end
    give back ex_out
end
to limit_processes(processes, limit)
    if not is_list(processes) then
        give back []
    end
    set lp_limit to larger(0, math.floor(number_or(limit, 0)))
    if lp_limit is 0 then
        give back processes
    end
    set lp_out to []
    set lp_index to 0
    while lp_index < length(processes) and lp_index < lp_limit
        set lp_out to push(lp_out, processes[lp_index])
        set lp_index to lp_index + 1
    end
    give back lp_out
end
to apply_process_options(view, options)
    set apo_filter_value to record_get(options, "filter", "")
    set apo_filter to ""
    if is_text(apo_filter_value) then
        set apo_filter to text.trim(apo_filter_value)
    end
    set apo_state_value to record_get(options, "state_filter", "")
    set apo_state to ""
    if is_text(apo_state_value) then
        set apo_state to text.trim(apo_state_value)
    end
    set apo_uid to number_or(record_get(options, "uid_filter", -1), -1)
    if apo_uid < 0 then
        set apo_uid to -1
    else
        set apo_uid to math.floor(apo_uid)
    end
    set apo_exclude_value to record_get(options, "exclude", "")
    set apo_exclude to ""
    if is_text(apo_exclude_value) then
        set apo_exclude to text.trim(apo_exclude_value)
    end
    set apo_limit to larger(0, math.floor(number_or(record_get(options, "limit", 0), 0)))
    if apo_filter is "" and apo_state is "" and apo_uid < 0 and apo_limit is 0 and apo_exclude is "" then
        give back view
    end
    set apo_processes to record_get(view, "processes", [])
    set apo_filtered to filter_processes_advanced(apo_processes, apo_filter, apo_state, apo_uid)
    set apo_excluded to exclude_processes(apo_filtered, apo_exclude)
    set apo_sorted to sort_processes(apo_excluded, record_get(options, "sort_field", "cpu"), record_get(options, "sort_desc", yes))
    set apo_limited to limit_processes(apo_sorted, apo_limit)
    set view.processes to apo_limited
    set view.filter to apo_filter
    set view.exclude to apo_exclude
    set view.state_filter to apo_state
    set view.uid_filter to apo_uid
    set view.limit to apo_limit
    set view.matched_processes to length(apo_excluded)
    set view.excluded_processes to length(apo_filtered) - length(apo_excluded)
    set view.visible_processes to length(apo_limited)
    give back view
end
// ---- Rendering -----------------------------------------------------------
to sanitize_display(value, max)
    set sd_value to to_text(value)
    set sd_out to ""
    set sd_index to 0
    while sd_index < length(sd_value)
        set sd_char to text.slice(sd_value, sd_index, 1)
        set sd_safe to yes
        for each sd_byte in bytes.from_text(sd_char)
            if sd_byte < 32 then
                set sd_safe to no
            end
            if sd_byte is 127 then
                set sd_safe to no
            end
        end
        if sd_safe is yes then
            set sd_out to sd_out + sd_char
        else
            set sd_out to sd_out + "?"
        end
        set sd_index to sd_index + 1
    end
    if max > 0 then
        if length(sd_out) > max then
            set sd_out to text.slice(sd_out, 0, max)
        end
    end
    give back sd_out
end
to process_row(process, selected)
    set marker to " "
    if selected then
        set marker to ">"
    end
    set pr_command to sanitize_display(record_get(process, "command", ""), 40)
    if pr_command is "" then
        set pr_command to sanitize_display(record_get(process, "name", ""), 40)
    end
    set pr_state to sanitize_display(record_get(process, "state", "?"), 2)
    give back marker + " " + fit_right(to_text(number_or(record_get(process, "pid", 0), 0)), 7) + " " + fit_right(format_decimal(number_or(record_get(process, "cpu", 0), 0), 1), 6) + " " + fit_right(format_decimal(number_or(record_get(process, "mem_percent", 0), 0), 1), 6) + " " + fit_right(format_size(number_or(record_get(process, "rss_kb", 0), 0)), 10) + " " + fit(pr_state, 2) + " " + fit(pr_command, 40)
end
to ansi_clear()
    set escape to bytes.text([27])
    give back escape + "[2J" + escape + "[H"
end
to spark_level(value)
    set spark_levels to [".", ":", "-", "=", "+", "*", "#", "@"]
    set spark_level_index to math.floor(clamp(value, 0, 100) / 100 * length(spark_levels))
    give back spark_levels[clamp(spark_level_index, 0, length(spark_levels) - 1)]
end
to sparkline_values(values, width)
    if width <= 0 then
        give back ""
    end
    set sp_values to values
    if not is_list(sp_values) then
        set sp_values to []
    end
    set spark_start to larger(0, length(sp_values) - width)
    set spark_out to ""
    set spark_index to spark_start
    while spark_index < length(sp_values)
        set spark_sample to sp_values[spark_index]
        set spark_value to 0
        if is_record(spark_sample) then
            set spark_value to record_get(spark_sample, "value", 0)
        else if is_number(spark_sample) then
            set spark_value to spark_sample
        end
        set spark_out to spark_out + spark_level(number_or(spark_value, 0))
        set spark_index to spark_index + 1
    end
    while length(spark_out) < width
        set spark_out to " " + spark_out
    end
    give back spark_out
end
to history_values(samples, field)
    set hv_values to []
    if not is_list(samples) then
        give back hv_values
    end
    for each hv_sample in samples
        set hv_values to push(hv_values, {value: record_get(hv_sample, field, 0)})
    end
    give back hv_values
end
to render_screen(view, state)
    set lines to []
    if record_get(state, "color", yes) is yes then
        set lines to push(lines, ansi_clear())
    end
    set rs_time to record_get(view, "time_text", "")
    set rs_total to number_or(record_get(view, "total_processes", 0), 0)
    set rs_cpus to number_or(record_get(view, "cpu_count", 1), 1)
    set rs_cpu_usage to number_or(record_get(view, "cpu_usage", 0), 0)
    set header to "SYSMON  " + sanitize_display(rs_time, 32) + "  " + to_text(rs_total) + " processes  " + to_text(rs_cpus) + " CPUs"
    if record_get(view, "degraded", no) is yes then
        set header to header + "  DEGRADED"
    end
    set lines to push(lines, header)
    set lines to push(lines, "CPU    " + fit_right(format_decimal(rs_cpu_usage, 1) + "%", 6) + "  [" + bar(rs_cpu_usage, 24) + "]")
    set rs_memory to record_get(view, "memory", {})
    set rs_mem_pct to number_or(record_get(rs_memory, "used_percent", 0), 0)
    set rs_mem_used to number_or(record_get(rs_memory, "used", 0), 0)
    set rs_mem_total to number_or(record_get(rs_memory, "total", 0), 0)
    set lines to push(lines, "MEM    " + fit_right(format_decimal(rs_mem_pct, 1) + "%", 6) + "  [" + bar(rs_mem_pct, 24) + "]  " + format_size(rs_mem_used) + " / " + format_size(rs_mem_total))
    set rs_load to record_get(view, "load", {})
    set rs_uptime to record_get(view, "uptime", {})
    set lines to push(lines, "LOAD   " + format_decimal(number_or(record_get(rs_load, "one", 0), 0), 2) + " " + format_decimal(number_or(record_get(rs_load, "five", 0), 0), 2) + " " + format_decimal(number_or(record_get(rs_load, "fifteen", 0), 0), 2) + "   UP " + sanitize_display(record_get(rs_uptime, "text", "0s"), 32))
    set rs_swap_total to number_or(record_get(rs_memory, "swap_total", 0), 0)
    if rs_swap_total > 0 then
        set rs_swap_pct to number_or(record_get(rs_memory, "swap_percent", 0), 0)
        set rs_swap_used to number_or(record_get(rs_memory, "swap_used", 0), 0)
        set lines to push(lines, "SWAP   " + fit_right(format_decimal(rs_swap_pct, 1) + "%", 6) + "  [" + bar(rs_swap_pct, 24) + "]  " + format_size(rs_swap_used) + " / " + format_size(rs_swap_total))
    end
    set history to record_get(view, "history", nothing)
    if is_record(history) then
        set samples to record_get(history, "samples", [])
        if is_list(samples) and length(samples) > 0 then
            set lines to push(lines, "TREND  CPU [" + sparkline_values(history_values(samples, "cpu_usage"), 24) + "]  MEM [" + sparkline_values(history_values(samples, "mem_percent"), 24) + "]")
        end
        set stats to history_summary(history)
        if stats.samples > 0 then
            set lines to push(lines, "STATS  n=" + to_text(stats.samples) + "  CPU " + format_decimal(stats.cpu_min, 1) + "/" + format_decimal(stats.cpu_avg, 1) + "/" + format_decimal(stats.cpu_max, 1) + "  MEM " + format_decimal(stats.mem_min, 1) + "/" + format_decimal(stats.mem_avg, 1) + "/" + format_decimal(stats.mem_max, 1))
        end
    end
    set rs_sort_field to record_get(state, "sort_field", "cpu")
    set lines to push(lines, "SORT   " + rs_sort_field + "  (s cycles)")
    set rs_filter to record_get(view, "filter", "")
    if is_text(rs_filter) and rs_filter is not "" then
        set lines to push(lines, "FILTER " + sanitize_display(rs_filter, 40) + "  matched " + to_text(number_or(record_get(view, "matched_processes", 0), 0)) + " of " + to_text(rs_total))
    end
    set rs_exclude to record_get(view, "exclude", "")
    if is_text(rs_exclude) and rs_exclude is not "" then
        set lines to push(lines, "EXCLUDE " + sanitize_display(rs_exclude, 40) + "  hidden " + to_text(number_or(record_get(view, "excluded_processes", 0), 0)))
    end
    set rs_state_filter to record_get(view, "state_filter", "")
    if is_text(rs_state_filter) and rs_state_filter is not "" then
        set lines to push(lines, "STATE  " + sanitize_display(rs_state_filter, 20))
    end
    set rs_uid_filter to number_or(record_get(view, "uid_filter", -1), -1)
    if rs_uid_filter >= 0 then
        set lines to push(lines, "UID    " + to_text(math.floor(rs_uid_filter)))
    end
    set rs_limit to number_or(record_get(view, "limit", 0), 0)
    if rs_limit > 0 then
        set lines to push(lines, "LIMIT  " + to_text(rs_limit) + " rows")
    end
    set errors to record_get(view, "errors", [])
    if is_list(errors) and length(errors) > 0 then
        set lines to push(lines, "WARN   " + to_text(length(errors)) + " collector issue(s): " + sanitize_display(text_at(errors, 0, ""), 120))
    end
    set lines to push(lines, "")
    set lines to push(lines, "  " + fit_right("PID", 7) + " " + fit_right("CPU%", 6) + " " + fit_right("MEM%", 6) + " " + fit_right("RSS", 10) + " " + fit("S", 2) + " COMMAND")
    set rs_processes to record_get(view, "processes", [])
    set ordered to sort_processes(rs_processes, rs_sort_field, record_get(state, "sort_desc", yes))
    set rs_count to length(ordered)
    set rs_display_selected to clamp(math.floor(number_or(record_get(state, "selected", 0), 0)), 0, larger(0, rs_count - 1))
    if rs_count is 0 then
        set lines to push(lines, "  (no processes visible)")
    else
        set rs_page_size to larger(1, math.floor(number_or(record_get(state, "page_size", DEFAULT_PAGE_SIZE), DEFAULT_PAGE_SIZE)))
        set rs_offset to clamp(larger(0, math.floor(number_or(record_get(state, "offset", 0), 0))), 0, rs_count - 1)
        if rs_display_selected < rs_offset then
            set rs_offset to rs_display_selected
        end
        if rs_display_selected >= rs_offset + rs_page_size then
            set rs_offset to rs_display_selected - rs_page_size + 1
        end
        set rs_offset to clamp(rs_offset, 0, larger(0, rs_count - rs_page_size))
        set last to smaller(rs_offset + rs_page_size - 1, rs_count - 1)
        for each index from rs_offset to last
            set lines to push(lines, process_row(ordered[index], index is rs_display_selected))
        end
    end
    set lines to push(lines, "")
    if record_get(state, "show_help", no) is yes then
        set lines to push(lines, "Keys: j/down next, k/up previous, g/home first, end last")
        set lines to push(lines, "      next/pgdn page down, prev/pgup page up, s sort")
        set lines to push(lines, "      h/? help, c clear message, r refresh, q/blank quit")
    else
        set lines to push(lines, "Keys: j/k move  next/prev page  g/end ends  s sort  h help  q quit")
    end
    set lines to push(lines, "Selected " + to_text(rs_display_selected + 1) + " of " + to_text(rs_count) + "  " + sanitize_display(record_get(state, "message", ""), 120))
    give back text.join(lines, "\n")
end
to csv_field(value)
    set base to sanitize_display(value, 0)
    set escaped to text.replace(base, "\"", "\"\"")
    if text.contains(base, ",") or text.contains(base, "\"") or text.contains(base, "\n") or text.contains(base, "\r") then
        give back "\"" + escaped + "\""
    end
    give back escaped
end
to render_csv(view, options)
    set csv_lines to ["pid,name,command,state,uid,threads,cpu_percent,mem_percent,rss_kb"]
    set csv_processes to record_get(view, "processes", [])
    set csv_ordered to sort_processes(csv_processes, record_get(options, "sort_field", "cpu"), record_get(options, "sort_desc", yes))
    for each process in csv_ordered
        set csv_line to csv_field(record_get(process, "pid", 0)) + "," + csv_field(record_get(process, "name", "")) + "," + csv_field(record_get(process, "command", "")) + "," + csv_field(record_get(process, "state", "")) + "," + csv_field(record_get(process, "uid", -1)) + "," + csv_field(record_get(process, "threads", 0)) + "," + csv_field(format_decimal(number_or(record_get(process, "cpu", 0), 0), 1)) + "," + csv_field(format_decimal(number_or(record_get(process, "mem_percent", 0), 0), 1)) + "," + csv_field(record_get(process, "rss_kb", 0))
        set csv_lines to push(csv_lines, csv_line)
    end
    give back text.join(csv_lines, "\n")
end
to dump_config(options)
    give back json.stringify({format: record_get(options, "format", "text"), once: record_get(options, "once", no), interval: record_get(options, "interval", 1), page_size: record_get(options, "page_size", DEFAULT_PAGE_SIZE), capacity: record_get(options, "capacity", DEFAULT_HISTORY_CAPACITY), sort_field: record_get(options, "sort_field", "cpu"), sort_desc: record_get(options, "sort_desc", yes), history: record_get(options, "history", nothing), no_history: record_get(options, "no_history", no), reset_history: record_get(options, "reset_history", no), repair: record_get(options, "repair", no), use_lock: record_get(options, "use_lock", yes), lock_path: record_get(options, "lock_path", nothing), lock_stale_age: record_get(options, "lock_stale_age", 0), proc_root: record_get(options, "proc_root", "/proc"), color: not record_get(options, "no_color", no), max_refreshes: record_get(options, "max_refreshes", 0), filter: record_get(options, "filter", ""), exclude: record_get(options, "exclude", ""), limit: record_get(options, "limit", 0), state_filter: record_get(options, "state_filter", ""), uid_filter: record_get(options, "uid_filter", -1)})
end
to repair_history(options)
    if record_get(options, "repair", no) is no then
        give back {ok: yes, restored: no, quarantined: "", message: ""}
    end
    set repair_path to record_get(options, "history", nothing)
    give back restore_backup(repair_path)
end
to pulse_lock(options, pid)
    if record_get(options, "use_lock", yes) is no then
        give back nothing
    end
    set pulse_path to record_get(options, "lock_path", nothing)
    if not is_text(pulse_path) then
        give back nothing
    end
    if text.trim(pulse_path) is "" then
        give back nothing
    end
    set pulse_session to record_get(options, "session", "")
    if not is_text(pulse_session) then
        give back nothing
    end
    if pulse_session is "" then
        give back nothing
    end
    heartbeat_lock(pulse_path, pid, pulse_session)
    give back nothing
end
// ---- CLI -----------------------------------------------------------------
to cli_after(argument, prefix)
    give back text.slice(argument, length(prefix), length(argument) - length(prefix))
end
to sort_field_valid(field)
    give back normalize_sort_field(field) is not ""
end
to normalized_path(path_value)
    set np_result to to_text(path_value)
    try
        set np_result to to_text(path.resolve(path_value))
    catch error
        set np_result to to_text(path_value)
    end
    give back np_result
end
to paths_collide(left, right)
    if not is_text(left) or not is_text(right) then
        give back no
    end
    set pc_left_text to text.trim(left)
    set pc_right_text to text.trim(right)
    if pc_left_text is pc_right_text then
        give back yes
    end
    give back normalized_path(pc_left_text) is normalized_path(pc_right_text)
end
to note_format(options, name)
    set nf_name to text.lowercase(text.trim(to_text(name)))
    if nf_name is "" then
        give back options
    end
    set nf_choice to record_get(options, "format_choice", "")
    if not is_text(nf_choice) then
        set nf_choice to ""
    end
    if nf_choice is "" then
        set options.format_choice to nf_name
    else if nf_choice is not nf_name then
        set options.format_conflict to yes
    end
    give back options
end
to parse_number_option(options, name, value)
    set parsed to number_or(value, nothing)
    if parsed is nothing then
        set options.errors to push(options.errors, "invalid value for --" + name + ": " + to_text(value))
        give back options
    end
    if name is "interval" then
        set options.interval to parsed
    else if name is "page-size" then
        set options.page_size to parsed
    else if name is "capacity" then
        set options.capacity to parsed
        set options.capacity_explicit to yes
    else if name is "max-refreshes" then
        set options.max_refreshes to parsed
    else if name is "limit" then
        set options.limit to parsed
    else if name is "uid" then
        set options.uid_filter to parsed
    else if name is "lock-stale-age" then
        set options.lock_stale_age to parsed
    end
    give back options
end
to parse_args(arguments)
    set options to {once: no, json: no, help: no, version: no, interval: 1, page_size: DEFAULT_PAGE_SIZE, capacity: DEFAULT_HISTORY_CAPACITY, capacity_explicit: no, sort_field: "cpu", sort_desc: yes, history: nothing, no_history: no, reset_history: no, use_lock: yes, lock_path: nothing, lock_stale_age: 0, proc_root: "/proc", no_color: no, max_refreshes: 0, filter: "", exclude: "", limit: 0, state_filter: "", uid_filter: -1, format: "text", format_explicit: no, format_choice: "", format_conflict: no, dump_config: no, repair: no, errors: []}
    set index to 0
    while index < length(arguments)
        set argument to arguments[index]
        set next_value to ""
        set has_next to index + 1 < length(arguments)
        if has_next then
            set next_value to arguments[index + 1]
            if text.starts_with(next_value, "-") then
                if number_or(next_value, nothing) is nothing then
                    set has_next to no
                end
            end
        end
        if argument is "--once" or argument is "-1" then
            set options.once to yes
        else if argument is "--json" then
            set options.json to yes
            set options.format to "json"
            set options.once to yes
            set options to note_format(options, "json")
        else if argument is "--csv" then
            set options.format to "csv"
            set options.once to yes
            set options.format_explicit to yes
            set options to note_format(options, "csv")
        else if argument is "--dump-config" then
            set options.dump_config to yes
        else if argument is "--repair" then
            set options.repair to yes
        else if text.starts_with(argument, "--format=") then
            set options.format to text.lowercase(cli_after(argument, "--format="))
            set options.format_explicit to yes
            set options to note_format(options, options.format)
        else if argument is "--format" or argument is "-f" then
            if has_next then
                set options.format to text.lowercase(next_value)
                set options.format_explicit to yes
                set options to note_format(options, options.format)
                set index to index + 1
            else
                set options.errors to push(options.errors, "missing value for " + argument)
            end
        else if argument is "--help" or argument is "-h" or argument is "help" then
            set options.help to yes
        else if argument is "--version" or argument is "-v" then
            set options.version to yes
        else if argument is "--no-color" or argument is "--mono" then
            set options.no_color to yes
        else if argument is "--no-history" then
            set options.no_history to yes
            set options.history to nothing
        else if argument is "--reset-history" then
            set options.reset_history to yes
        else if argument is "--no-lock" then
            set options.use_lock to no
        else if argument is "--asc" then
            set options.sort_desc to no
        else if argument is "--desc" then
            set options.sort_desc to yes
        else if text.starts_with(argument, "--interval=") then
            set options to parse_number_option(options, "interval", cli_after(argument, "--interval="))
        else if argument is "--interval" or argument is "-i" then
            if has_next then
                set options to parse_number_option(options, "interval", next_value)
                set index to index + 1
            else
                set options.errors to push(options.errors, "missing value for " + argument)
            end
        else if text.starts_with(argument, "--page-size=") then
            set options to parse_number_option(options, "page-size", cli_after(argument, "--page-size="))
        else if argument is "--page-size" or argument is "-p" then
            if has_next then
                set options to parse_number_option(options, "page-size", next_value)
                set index to index + 1
            else
                set options.errors to push(options.errors, "missing value for " + argument)
            end
        else if text.starts_with(argument, "--capacity=") then
            set options to parse_number_option(options, "capacity", cli_after(argument, "--capacity="))
        else if argument is "--capacity" then
            if has_next then
                set options to parse_number_option(options, "capacity", next_value)
                set index to index + 1
            else
                set options.errors to push(options.errors, "missing value for " + argument)
            end
        else if text.starts_with(argument, "--max-refreshes=") then
            set options to parse_number_option(options, "max-refreshes", cli_after(argument, "--max-refreshes="))
        else if argument is "--max-refreshes" then
            if has_next then
                set options to parse_number_option(options, "max-refreshes", next_value)
                set index to index + 1
            else
                set options.errors to push(options.errors, "missing value for " + argument)
            end
        else if text.starts_with(argument, "--filter=") then
            set options.filter to cli_after(argument, "--filter=")
        else if argument is "--filter" or argument is "-F" then
            if has_next then
                set options.filter to next_value
                set index to index + 1
            else
                set options.errors to push(options.errors, "missing value for " + argument)
            end
        else if text.starts_with(argument, "--exclude=") then
            set options.exclude to cli_after(argument, "--exclude=")
        else if argument is "--exclude" or argument is "-x" then
            if has_next then
                set options.exclude to next_value
                set index to index + 1
            else
                set options.errors to push(options.errors, "missing value for " + argument)
            end
        else if text.starts_with(argument, "--state=") then
            set options.state_filter to cli_after(argument, "--state=")
        else if argument is "--state" or argument is "-S" then
            if has_next then
                set options.state_filter to next_value
                set index to index + 1
            else
                set options.errors to push(options.errors, "missing value for " + argument)
            end
        else if text.starts_with(argument, "--uid=") then
            set options to parse_number_option(options, "uid", cli_after(argument, "--uid="))
        else if argument is "--uid" or argument is "-u" then
            if has_next then
                set options to parse_number_option(options, "uid", next_value)
                set index to index + 1
            else
                set options.errors to push(options.errors, "missing value for " + argument)
            end
        else if text.starts_with(argument, "--limit=") then
            set options to parse_number_option(options, "limit", cli_after(argument, "--limit="))
        else if text.starts_with(argument, "--top=") then
            set options to parse_number_option(options, "limit", cli_after(argument, "--top="))
        else if argument is "--limit" or argument is "-n" or argument is "--top" or argument is "-t" then
            if has_next then
                set options to parse_number_option(options, "limit", next_value)
                set index to index + 1
            else
                set options.errors to push(options.errors, "missing value for " + argument)
            end
        else if text.starts_with(argument, "--sort=") then
            set options.sort_field to text.lowercase(cli_after(argument, "--sort="))
        else if argument is "--sort" or argument is "-s" then
            if has_next then
                set options.sort_field to text.lowercase(next_value)
                set index to index + 1
            else
                set options.errors to push(options.errors, "missing value for " + argument)
            end
        else if text.starts_with(argument, "--history=") then
            set options.history to cli_after(argument, "--history=")
        else if text.starts_with(argument, "--checkpoint=") then
            set options.history to cli_after(argument, "--checkpoint=")
        else if argument is "--history" or argument is "--checkpoint" or argument is "-H" then
            if has_next then
                set options.history to next_value
                set index to index + 1
            else
                set options.errors to push(options.errors, "missing value for " + argument)
            end
        else if argument is "--persist" then
            set options.history to DEFAULT_HISTORY_PATH
        else if text.starts_with(argument, "--lock=") then
            set options.lock_path to cli_after(argument, "--lock=")
        else if argument is "--lock" or argument is "-L" then
            if has_next then
                set options.lock_path to next_value
                set index to index + 1
            else
                set options.errors to push(options.errors, "missing value for " + argument)
            end
        else if text.starts_with(argument, "--lock-stale-age=") then
            set options to parse_number_option(options, "lock-stale-age", cli_after(argument, "--lock-stale-age="))
        else if argument is "--lock-stale-age" then
            if has_next then
                set options to parse_number_option(options, "lock-stale-age", next_value)
                set index to index + 1
            else
                set options.errors to push(options.errors, "missing value for " + argument)
            end
        else if text.starts_with(argument, "--proc-root=") then
            set options.proc_root to cli_after(argument, "--proc-root=")
        else if argument is "--proc-root" or argument is "-P" then
            if has_next then
                set options.proc_root to next_value
                set index to index + 1
            else
                set options.errors to push(options.errors, "missing value for " + argument)
            end
        else
            set options.errors to push(options.errors, "unknown option: " + argument)
        end
        set index to index + 1
    end
    if options.no_history is yes then
        set options.history to nothing
    end
    if is_text(options.history) then
        set options.history to text.trim(options.history)
        if options.history is "" then
            set options.errors to push(options.errors, "--history must not be empty")
            set options.history to nothing
        end
    end
    set normalized_sort to normalize_sort_field(options.sort_field)
    if normalized_sort is "" then
        set options.errors to push(options.errors, "invalid --sort: " + options.sort_field + " (expected cpu, mem, pid, name, threads, state, ppid, or uid)")
        set options.sort_field to "cpu"
    else
        set options.sort_field to normalized_sort
    end
    set options.state_filter to text.uppercase(text.trim(to_text(options.state_filter)))
    if options.state_filter is not "" then
        set state_filter_valid to yes
        for each state_part in text.split(options.state_filter, ",")
            set state_token to text.trim(state_part)
            if not regex.is_match(state_token, "^[A-Z]$") then
                set state_filter_valid to no
            end
        end
        if state_filter_valid is no then
            set options.errors to push(options.errors, "invalid --state: " + options.state_filter + " (expected comma-separated single letters)")
            set options.state_filter to ""
        end
    end
    set options.uid_filter to number_or(options.uid_filter, -1)
    if options.uid_filter < 0 then
        set options.uid_filter to -1
    else
        if math.floor(options.uid_filter) is not options.uid_filter then
            set options.errors to push(options.errors, "invalid --uid: must be an integer")
            set options.uid_filter to -1
        else
            set options.uid_filter to math.floor(options.uid_filter)
        end
    end
    set options.lock_stale_age to number_or(options.lock_stale_age, 0)
    if options.lock_stale_age < 0 then
        set options.lock_stale_age to 0
    else
        if math.floor(options.lock_stale_age) is not options.lock_stale_age then
            set options.errors to push(options.errors, "invalid --lock-stale-age: must be an integer")
            set options.lock_stale_age to 0
        else
            set options.lock_stale_age to clamp(math.floor(options.lock_stale_age), 0, MAX_LOCK_STALE_AGE)
        end
    end
    set options.format to text.lowercase(text.trim(to_text(options.format)))
    if options.format_conflict is yes then
        set options.errors to push(options.errors, "conflicting output formats requested; choose one of text, json, or csv")
    end
    if options.format is "json" then
        set options.json to yes
        set options.once to yes
    else if options.format is "csv" then
        set options.once to yes
    else if options.format is not "text" then
        set options.errors to push(options.errors, "invalid --format: " + options.format + " (expected text, json, or csv)")
        set options.format to "text"
    else if options.format_explicit is yes then
        set options.once to yes
    end
    set options.interval to clamp(options.interval, 0, MAX_INTERVAL)
    set options.page_size to clamp(math.floor(options.page_size), 1, MAX_PAGE_SIZE)
    set options.capacity to clamp(math.floor(options.capacity), 1, MAX_HISTORY_CAPACITY)
    set options.max_refreshes to larger(0, math.floor(number_or(options.max_refreshes, 0)))
    set options.filter to text.trim(to_text(options.filter))
    set options.exclude to text.trim(to_text(options.exclude))
    set options.limit to clamp(math.floor(number_or(options.limit, 0)), 0, MAX_PROCESS_LIMIT)
    set options.proc_root to proc_root_path(options.proc_root)
    if options.use_lock is yes and options.history is not nothing then
        if options.lock_path is nothing then
            set options.lock_path to default_lock_path(options.history)
        end
    end
    if is_text(options.lock_path) then
        set options.lock_path to text.trim(options.lock_path)
        if options.lock_path is "" then
            set options.errors to push(options.errors, "--lock must not be empty")
            set options.lock_path to nothing
        end
    end
    if options.use_lock is yes and is_text(options.history) and is_text(options.lock_path) then
        if paths_collide(options.history, options.lock_path) is yes then
            set options.errors to push(options.errors, "--lock must differ from --history")
        end
        if paths_collide(options.history + BACKUP_SUFFIX, options.lock_path) is yes then
            set options.errors to push(options.errors, "--lock must differ from the checkpoint backup")
        end
    end
    give back options
end
to version_text()
    give back SYSMON_NAME + " " + SYSMON_VERSION
end
to help_text()
    give back "sysmon - a Redblue system monitor\n\nUsage:\n  rb run src/sysmon.rb                    interactive monitor\n  rb run src/sysmon.rb --once             print one snapshot\n  rb run src/sysmon.rb --json             print one snapshot as JSON\n  rb run src/sysmon.rb --format=json      alias for --json\n  rb run src/sysmon.rb --format=text      force one-shot text output\n  rb run src/sysmon.rb --format=csv       one-shot CSV process table\n  rb run src/sysmon.rb --csv              alias for --format=csv\n  rb run src/sysmon.rb --interval=2       seconds between samples\n  rb run src/sysmon.rb --history FILE     persist samples across runs\n  rb run src/sysmon.rb --persist          use .sysmon.ckpt\n  rb run src/sysmon.rb --reset-history    discard a saved history\n  rb run src/sysmon.rb --repair           restore a corrupt checkpoint from backup\n  rb run src/sysmon.rb --no-history       disable persistence\n  rb run src/sysmon.rb --sort=mem         sort: cpu, mem, pid, name, threads, state, ppid, uid\n  rb run src/sysmon.rb --filter=python    show only matching name, command or pid\n  rb run src/sysmon.rb --exclude=python   hide matching name, command or pid\n  rb run src/sysmon.rb --state=S          keep processes in the listed states\n  rb run src/sysmon.rb --uid=0            keep processes owned by a uid\n  rb run src/sysmon.rb --limit=20         show at most N process rows\n  rb run src/sysmon.rb --top=20           alias for --limit\n  rb run src/sysmon.rb --page-size=20     rows per page\n  rb run src/sysmon.rb --capacity=60      history window\n  rb run src/sysmon.rb --proc-root=/proc  alternate proc mount\n  rb run src/sysmon.rb --lock FILE        single-instance lock path\n  rb run src/sysmon.rb --lock-stale-age=N reclaim a live lock older than N seconds\n  rb run src/sysmon.rb --no-lock          bypass the instance lock\n  rb run src/sysmon.rb --no-color         disable ANSI clearing\n  rb run src/sysmon.rb --dump-config      print the effective configuration\n  rb run src/sysmon.rb --version          print the version\n\nOptions accept both --flag=value and --flag value forms.\n\nKeys:\n  j/down, k/up    move the process selection\n  next/prev       page down or up\n  g/home, end     first or last process\n  s               cycle sort: cpu, mem, pid, name\n  h/?             toggle help\n  c               clear the status message\n  r               refresh\n  q / blank line  quit (a blank line is also end-of-input)\n\nCheckpoints are checksummed and written through a temp-file rename; the previous\ngood checkpoint is kept as FILE.bak, and a corrupt primary is quarantined and\nreplaced from the backup (or a fresh history). Redblue has no fsync, file-lock,\nthread, or process-exit API, so those gaps are recorded in\ndocs/OUT_OF_SCOPE_FINDINGS_LEDGER.md."
end
to state_from_options(options)
    set state to initial_state(options.page_size)
    set state.sort_field to options.sort_field
    set state.sort_desc to options.sort_desc
    if options.no_color then
        set state.color to no
    else
        set state.color to yes
    end
    give back state
end
to open_history(options)
    set history to initial_history(options.capacity)
    set loaded to load_or_recover_checkpoint(options.history, options.capacity)
    if loaded.history is not nothing then
        set history to loaded.history
    end
    if record_get(options, "capacity_explicit", no) is yes then
        set oh_capacity to clamp(math.floor(number_or(options.capacity, DEFAULT_HISTORY_CAPACITY)), 1, MAX_HISTORY_CAPACITY)
        set history.capacity to oh_capacity
        if is_list(history.samples) then
            while length(history.samples) > oh_capacity
                set history.samples to drop_first(history.samples)
            end
        else
            set history.samples to []
        end
    end
    set history.session to new_session(current_pid(options.proc_root))
    give back {history: history, loaded: loaded}
end
to persist_view(options, view)
    if options.history is nothing then
        set view.save_ok to yes
        set view.save_message to ""
        give back view
    end
    set saved to save_checkpoint(options.history, view.history, options)
    set view.history to saved.history
    if saved.ok is no then
        set view.degraded to yes
        set pv_errors to record_get(view, "errors", [])
        if not is_list(pv_errors) then
            set pv_errors to []
        end
        set view.errors to push(pv_errors, saved.message)
        set view.save_ok to no
        set view.save_message to saved.message
    else
        set view.save_ok to yes
        set view.save_message to ""
    end
    give back view
end
to persist_warning(view)
    if record_get(view, "save_ok", yes) is no then
        set pw_message to record_get(view, "save_message", "")
        if pw_message is "" then
            give back "Warning: history was not saved."
        end
        give back "Warning: " + pw_message
    end
    give back ""
end
to tui_next(state, key, count, refreshes, max_refreshes)
    set tui_command to text.lowercase(text.trim(key))
    set tui_wants_refresh to no
    if tui_command is "r" or tui_command is "refresh" then
        set tui_wants_refresh to yes
    end
    set tui_state to apply_key(state, key, count)
    set tui_decision to {state: tui_state, refresh: no}
    if tui_state.running is no then
        give back tui_decision
    end
    if tui_wants_refresh is no then
        give back tui_decision
    end
    if max_refreshes > 0 and refreshes >= max_refreshes then
        set tui_state.running to no
        set tui_state.message to "Reached refresh limit"
        set tui_decision.state to tui_state
        give back tui_decision
    end
    set tui_decision.refresh to yes
    give back tui_decision
end
to run_tui(options)
    set tui_opened to open_history(options)
    set tui_view to collect_view_from(tui_opened.history, options.interval, options.proc_root)
    set tui_view to apply_process_options(tui_view, options)
    if tui_opened.loaded.recovered is yes then
        set tui_view.degraded to yes
        if record_get(tui_opened.loaded, "backup_used", no) is yes then
            set tui_view.errors to push(tui_view.errors, "restored checkpoint backup after: " + tui_opened.loaded.message)
        else
            set tui_view.errors to push(tui_view.errors, "recovered corrupt checkpoint: " + tui_opened.loaded.message)
        end
    end
    set tui_state to state_from_options(options)
    set tui_refreshes to 0
    while tui_state.running is yes
        say render_screen(tui_view, tui_state)
        print "> "
        set tui_key to ""
        try
            set tui_key to input()
        catch error
            set tui_key to "q"
        end
        set tui_decision to tui_next(tui_state, tui_key, length(tui_view.processes), tui_refreshes, options.max_refreshes)
        set tui_state to tui_decision.state
        if tui_state.running is yes and tui_decision.refresh is yes then
            set tui_view to collect_view_from(tui_view.history, options.interval, options.proc_root)
            set tui_view to apply_process_options(tui_view, options)
            set tui_state to keep_visible(tui_state, length(tui_view.processes))
            set tui_refreshes to tui_refreshes + 1
            set tui_pid to number_or(record_get(options, "pid", 0), 0)
            if tui_pid > 0 then
                pulse_lock(options, tui_pid)
            end
        end
    end
    set tui_view to persist_view(options, tui_view)
    set tui_warning to persist_warning(tui_view)
    if tui_warning is not "" then
        console.error(tui_warning)
    end
    say "Goodbye."
    give back {ok: yes, history: tui_view.history, refreshes: tui_refreshes}
end
to render_once_text(view, options)
    set rot_state to state_from_options(options)
    set rot_state.color to no
    give back render_screen(view, rot_state)
end
to run_once(options)
    set opened to open_history(options)
    set history to opened.history
    set view to collect_view_from(history, options.interval, options.proc_root)
    set view to apply_process_options(view, options)
    if opened.loaded.recovered is yes then
        set view.degraded to yes
        if record_get(opened.loaded, "backup_used", no) is yes then
            set view.errors to push(view.errors, "restored checkpoint backup after: " + opened.loaded.message)
        else
            set view.errors to push(view.errors, "recovered corrupt checkpoint: " + opened.loaded.message)
        end
    end
    set view to persist_view(options, view)
    if options.json or record_get(options, "format", "text") is "json" then
        say json.stringify(view)
    else if record_get(options, "format", "text") is "csv" then
        say render_csv(view, options)
    else
        say render_once_text(view, options)
    end
    give back {ok: yes, view: view}
end
to maybe_reset_history(options, acquired)
    if record_get(options, "reset_history", no) is no then
        give back {ok: yes, deleted: no, message: ""}
    end
    if acquired is not nothing then
        if record_get(acquired, "acquired", no) is no then
            give back {ok: no, deleted: no, message: "cannot reset history without the instance lock"}
        end
    end
    set mrh_path to record_get(options, "history", nothing)
    if not is_text(mrh_path) then
        give back {ok: yes, deleted: no, message: ""}
    end
    if text.trim(mrh_path) is "" then
        give back {ok: yes, deleted: no, message: ""}
    end
    if files.exists(mrh_path) is no then
        give back {ok: yes, deleted: no, message: ""}
    end
    try
        files.delete(mrh_path)
    catch error of Error problem
        give back {ok: no, deleted: no, message: "cannot reset history " + mrh_path + ": " + problem.message}
    end
    set backup_path to mrh_path + BACKUP_SUFFIX
    if files.exists(backup_path) is yes then
        remove_file_quiet(backup_path)
    end
    give back {ok: yes, deleted: yes, message: ""}
end
to main()
    set options to parse_args(sys.argv())
    if options.help then
        say help_text()
        give back nothing
    end
    if options.version then
        say version_text()
        give back nothing
    end
    if length(options.errors) > 0 then
        say "Error: " + text.join(options.errors, "; ")
        say "Run with --help for usage."
        give back nothing
    end
    if options.dump_config then
        say dump_config(options)
        give back nothing
    end
    set pid to current_pid(options.proc_root)
    set session to new_session(pid)
    set options.pid to pid
    set options.session to session
    set acquired to nothing
    if options.use_lock is yes and is_text(options.lock_path) then
        if text.trim(options.lock_path) is not "" then
            if options.lock_stale_age > 0 then
                set acquired to acquire_lock_aged(options.lock_path, pid, session, options.proc_root, options.lock_stale_age)
            else
                set acquired to acquire_lock(options.lock_path, pid, session, options.proc_root)
            end
            if acquired.ok is no then
                say "Error: " + acquired.message
                give back nothing
            end
        end
    end
    set reset to maybe_reset_history(options, acquired)
    if reset.ok is no then
        say "Error: " + reset.message
        if acquired is not nothing then
            if acquired.acquired is yes then
                release_lock_session(options.lock_path, pid, session)
            end
        end
        give back nothing
    end
    set repair to repair_history(options)
    if repair.ok is no then
        say "Error: " + repair.message
        if acquired is not nothing then
            if acquired.acquired is yes then
                release_lock_session(options.lock_path, pid, session)
            end
        end
        give back nothing
    end
    if repair.restored is yes then
        console.error("Recovered checkpoint from backup.")
    end
    try
        if options.once then
            run_once(options)
        else
            run_tui(options)
        end
    catch error of Error problem
        say "Error: " + problem.message
    end
    if acquired is not nothing then
        if acquired.acquired is yes then
            release_lock_session(options.lock_path, pid, session)
        end
    end
end
