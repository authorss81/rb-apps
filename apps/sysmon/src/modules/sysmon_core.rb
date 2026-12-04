// Sysmon core: /proc collectors, pure parsers, and the terminal renderer.
//
// The live collectors read the Linux /proc filesystem. The parsers and view
// helpers are pure so the test suite can feed them fixed snapshots.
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
to number_at(words, index)
    if index < length(words) then
        give back to_number(words[index])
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
    set cpu to {name: text_at(words, 0, ""), user: number_at(words, 1), nice: number_at(words, 2), system: number_at(words, 3), idle: number_at(words, 4), iowait: number_at(words, 5), irq: number_at(words, 6), softirq: number_at(words, 7), steal: number_at(words, 8), guest: number_at(words, 9), guest_nice: number_at(words, 10), total: 0, busy: 0}
    set cpu.total to cpu.user + cpu.nice + cpu.system + cpu.idle + cpu.iowait + cpu.irq + cpu.softirq + cpu.steal
    set cpu.busy to cpu.user + cpu.nice + cpu.system + cpu.irq + cpu.softirq + cpu.steal
    give back cpu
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
to count_cpus(lines)
    set total to 0
    for each line in lines
        if text.starts_with(line, "cpu") and not text.starts_with(line, "cpu ") then
            set total to total + 1
        end
    end
    give back total
end
// ---- /proc/meminfo -------------------------------------------------------
to parse_meminfo(value)
    set memory to {total: 0, free: 0, available: 0, buffers: 0, cached: 0, swap_total: 0, swap_free: 0, used: 0, used_percent: 0, available_percent: 0}
    for each line in split_lines(value)
        set pair to split_key_value(line)
        set key to pair.key
        set words to split_words(pair.value)
        if length(words) > 0 then
            set amount to to_number(words[0])
            if key is "MemTotal" then
                set memory.total to amount
            else if key is "MemFree" then
                set memory.free to amount
            else if key is "MemAvailable" then
                set memory.available to amount
            else if key is "Buffers" then
                set memory.buffers to amount
            else if key is "Cached" then
                set memory.cached to amount
            else if key is "SwapTotal" then
                set memory.swap_total to amount
            else if key is "SwapFree" then
                set memory.swap_free to amount
            end
        end
    end
    if memory.available <= 0 then
        set memory.available to memory.free
    end
    set memory.used to memory.total - memory.available
    if memory.used < 0 then
        set memory.used to 0
    end
    if memory.total > 0 then
        set memory.used_percent to memory.used / memory.total * 100
        set memory.available_percent to memory.available / memory.total * 100
    end
    give back memory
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
    set utime to number_at(fields, 11)
    set stime to number_at(fields, 12)
    set rss_pages to number_at(fields, 21)
    set process to {pid: to_number(pid), name: name, command: name, state: text_at(fields, 0, "?"), ppid: number_at(fields, 1), utime: utime, stime: stime, cpu_ticks: utime + stime, priority: number_at(fields, 15), nice: number_at(fields, 16), threads: number_at(fields, 17), starttime: number_at(fields, 19), rss_pages: rss_pages, rss_kb: rss_pages * 4, uid: -1, cpu: 0, mem_percent: 0}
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
                set status.uid to to_number(words[0])
            end
        else if key is "VmRSS" then
            if length(words) > 0 then
                set status.rss_kb to to_number(words[0])
            end
        else if key is "VmSize" then
            if length(words) > 0 then
                set status.vm_size_kb to to_number(words[0])
            end
        else if key is "Threads" then
            if length(words) > 0 then
                set status.threads to to_number(words[0])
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
to read_process(pid)
    set stat_text to files.read("/proc/" + pid + "/stat")
    set process to parse_process_stat(pid, stat_text)
    set status_text to nothing
    try
        set status_text to files.read("/proc/" + pid + "/status")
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
        set cmdline_text to files.read("/proc/" + pid + "/cmdline")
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
to list_processes()
    set processes to []
    for each name in path.list("/proc")
        if is_digits(name) then
            set process to nothing
            try
                set process to read_process(name)
            catch error
                set process to nothing
            end
            if process is not nothing then
                set processes to push(processes, process)
            end
        end
    end
    give back processes
end
// ---- Snapshots and views -------------------------------------------------
to collect_snapshot()
    set stat_lines to split_lines(files.read("/proc/stat"))
    set cpu to parse_cpu_line(stat_lines[0])
    set now to time.now()
    give back {cpu: cpu, cpu_count: larger(1, count_cpus(stat_lines)), memory: parse_meminfo(files.read("/proc/meminfo")), processes: list_processes(), time_text: time.format(now.seconds, "%H:%M:%S")}
end
to find_process(processes, pid)
    for each process in processes
        if process.pid is pid then
            give back process
        end
    end
    give back nothing
end
to decorate_process(process, previous_processes, elapsed_ticks, total_memory, cpu_count)
    set prior to find_process(previous_processes, process.pid)
    set tick_delta to 0
    if prior is not nothing then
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
    give back {pid: process.pid, name: process.name, command: process.command, state: process.state, ppid: process.ppid, uid: process.uid, threads: process.threads, rss_kb: process.rss_kb, cpu_ticks: process.cpu_ticks, cpu: clamp(cpu, 0, 100 * cpu_count), mem_percent: clamp(memory_percent, 0, 100)}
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
    give back {cpu_usage: cpu_usage(previous.cpu, current.cpu), cpu_count: current.cpu_count, memory: current.memory, processes: processes, total_processes: length(processes), time_text: current.time_text, elapsed_ticks: elapsed_ticks}
end
to collect_view(interval)
    set previous to collect_snapshot()
    if interval > 0 then
        time.sleep(interval)
    end
    set current to collect_snapshot()
    give back build_view(previous, current)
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
    set command to text.lowercase(text.trim(key))
    if command is "q" or command is "quit" or command is "exit" then
        set state.running to no
        give back state
    end
    if command is "j" or command is "down" then
        set state.selected to state.selected + 1
        set state.message to ""
    else if command is "k" or command is "up" then
        set state.selected to state.selected - 1
        set state.message to ""
    else if command is "home" or command is "g" then
        set state.selected to 0
        set state.message to ""
    else if command is "end" then
        set state.selected to count - 1
        set state.message to ""
    else if command is "next" or command is "pagedown" or command is "pgdn" then
        set state.selected to state.selected + state.page_size
        set state.message to ""
    else if command is "prev" or command is "pageup" or command is "pgup" then
        set state.selected to state.selected - state.page_size
        set state.message to ""
    else if command is "s" or command is "sort" then
        set order to cycle_sort(state.sort_field)
        set state.sort_field to order.field
        set state.sort_desc to order.desc
        set state.selected to 0
        set state.offset to 0
        set state.message to "Sorted by " + order.field
    else if command is "h" or command is "?" then
        if state.show_help is yes then
            set state.show_help to no
        else
            set state.show_help to yes
        end
        set state.message to ""
    else if command is "c" or command is "clear" then
        set state.message to ""
    else if command is "" or command is "r" or command is "refresh" then
        set state.message to "Refreshed"
    else
        set state.message to "Unknown key: " + command
    end
    give back keep_visible(state, count)
end
to sort_processes(processes, field, descending)
    set ordered to sort(processes, field)
    if descending then
        set ordered to reverse(ordered)
    end
    give back ordered
end
// ---- Rendering -----------------------------------------------------------
to process_row(process, selected)
    set marker to " "
    if selected then
        set marker to ">"
    end
    give back marker + " " + fit_right(to_text(process.pid), 7) + " " + fit_right(format_decimal(process.cpu, 1), 6) + " " + fit_right(format_decimal(process.mem_percent, 1), 6) + " " + fit_right(format_size(process.rss_kb), 10) + " " + fit(process.state, 2) + " " + fit(process.command, 40)
end
to ansi_clear()
    set escape to bytes.text([27])
    give back escape + "[2J" + escape + "[H"
end
to render_screen(view, state)
    set lines to []
    set lines to push(lines, ansi_clear())
    set lines to push(lines, "SYSMON  " + view.time_text + "  " + to_text(view.total_processes) + " processes  " + to_text(view.cpu_count) + " CPUs")
    set lines to push(lines, "CPU    " + fit_right(format_decimal(view.cpu_usage, 1) + "%", 6) + "  [" + bar(view.cpu_usage, 24) + "]")
    set lines to push(lines, "MEM    " + fit_right(format_decimal(view.memory.used_percent, 1) + "%", 6) + "  [" + bar(view.memory.used_percent, 24) + "]  " + format_size(view.memory.used) + " / " + format_size(view.memory.total))
    set lines to push(lines, "SORT   " + state.sort_field + "  (s cycles)")
    set lines to push(lines, "")
    set lines to push(lines, "  " + fit_right("PID", 7) + " " + fit_right("CPU%", 6) + " " + fit_right("MEM%", 6) + " " + fit_right("RSS", 10) + " " + fit("S", 2) + " COMMAND")
    set ordered to sort_processes(view.processes, state.sort_field, state.sort_desc)
    if length(ordered) is 0 then
        set lines to push(lines, "  (no processes visible)")
    else
        set last to smaller(state.offset + state.page_size - 1, length(ordered) - 1)
        for each index from state.offset to last
            set lines to push(lines, process_row(ordered[index], index is state.selected))
        end
    end
    set lines to push(lines, "")
    if state.show_help is yes then
        set lines to push(lines, "Keys: j/down next, k/up previous, g/home first, end last")
        set lines to push(lines, "      next/pgdn page down, prev/pgup page up, s sort")
        set lines to push(lines, "      h/? help, c clear message, r/Enter refresh, q quit")
    else
        set lines to push(lines, "Keys: j/k move  next/prev page  g/end ends  s sort  h help  q quit")
    end
    set lines to push(lines, "Selected " + to_text(state.selected + 1) + " of " + to_text(length(ordered)) + "  " + state.message)
    give back text.join(lines, "\n")
end
// ---- CLI -----------------------------------------------------------------
to parse_args(arguments)
    set options to {once: no, json: no, help: no, interval: 1}
    for each argument in arguments
        if argument is "--once" or argument is "-1" then
            set options.once to yes
        else if argument is "--json" then
            set options.json to yes
            set options.once to yes
        else if argument is "--help" or argument is "-h" then
            set options.help to yes
        else if text.starts_with(argument, "--interval=") then
            set raw to text.slice(argument, 11, length(argument) - 11)
            set options.interval to to_number(raw)
        end
    end
    give back options
end
to help_text()
    give back "sysmon - a Redblue system monitor\n\nUsage:\n  rb run src/sysmon.rb            interactive monitor\n  rb run src/sysmon.rb --once     print one snapshot\n  rb run src/sysmon.rb --json     print one snapshot as JSON\n  rb run src/sysmon.rb --interval=2  seconds between samples\n\nKeys:\n  j/down, k/up    move the process selection\n  next/prev       page down or up\n  g/home, end     first or last process\n  s               cycle sort: cpu, mem, pid, name\n  h/?             toggle help\n  r/Enter         refresh\n  q               quit"
end
to run_tui(interval)
    set view to collect_view(interval)
    set state to initial_state(15)
    while state.running is yes
        say render_screen(view, state)
        print "> "
        set key to ""
        try
            set key to input()
        catch error
            set key to "q"
        end
        set state to apply_key(state, key, length(view.processes))
        if state.running is yes then
            set view to collect_view(interval)
        end
    end
    say "Goodbye."
end
to run_once(options)
    set view to collect_view(options.interval)
    if options.json then
        say json.stringify(view)
    else
        say render_screen(view, initial_state(20))
    end
end
to main()
    set options to parse_args(sys.argv())
    if options.help then
        say help_text()
        give back nothing
    end
    if options.once then
        run_once(options)
        give back nothing
    end
    run_tui(options.interval)
end
