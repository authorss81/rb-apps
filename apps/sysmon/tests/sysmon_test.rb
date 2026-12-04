// Sysmon tests: fixed /proc fixtures for the parsers, deterministic checks for
// the view and navigation logic, and live /proc integration on Linux.
test "sysmon: split_words trims tabs and drops empty fields"
    import sysmon_core
    set words to sysmon_core.split_words("  cpu\t1   2\t\t3  ")
    expect words to be ["cpu", "1", "2", "3"]
    expect sysmon_core.split_words("   ") to be []
end
test "sysmon: split_key_value separates a status line"
    import sysmon_core
    set pair to sysmon_core.split_key_value("VmRSS:\t   512 kB")
    expect pair.key to be "VmRSS"
    expect pair.value to be "512 kB"
    set missing to sysmon_core.split_key_value("no separator here")
    expect missing.key to be ""
    expect missing.value to be ""
end
test "sysmon: is_digits accepts only decimal process names"
    import sysmon_core
    expect sysmon_core.is_digits("123") to be yes
    expect sysmon_core.is_digits("12a") to be no
    expect sysmon_core.is_digits("") to be no
    expect sysmon_core.is_digits("-1") to be no
end
test "sysmon: parse_cpu_line reads every counter and totals them"
    import sysmon_core
    set cpu to sysmon_core.parse_cpu_line("cpu  100 20 30 400 50 5 6 7 8 9")
    expect cpu.name to be "cpu"
    expect cpu.user to be 100
    expect cpu.nice to be 20
    expect cpu.system to be 30
    expect cpu.idle to be 400
    expect cpu.iowait to be 50
    expect cpu.irq to be 5
    expect cpu.softirq to be 6
    expect cpu.steal to be 7
    expect cpu.guest to be 8
    expect cpu.guest_nice to be 9
    expect cpu.total to be 618
    expect cpu.busy to be 168
end
test "sysmon: parse_cpu_line fills missing counters with zero"
    import sysmon_core
    set cpu to sysmon_core.parse_cpu_line("cpu 5")
    expect cpu.user to be 5
    expect cpu.idle to be 0
    expect cpu.total to be 5
end
test "sysmon: cpu_usage measures busy time between two samples"
    import sysmon_core
    set before to sysmon_core.parse_cpu_line("cpu 10 0 10 70 10 0 0 0 0 0")
    set after to sysmon_core.parse_cpu_line("cpu 20 0 20 140 20 0 0 0 0 0")
    expect before.total to be 100
    expect after.total to be 200
    expect sysmon_core.cpu_usage(before, after) to be 20
end
test "sysmon: cpu_usage is zero when no ticks passed"
    import sysmon_core
    set before to sysmon_core.parse_cpu_line("cpu 10 0 10 70 10 0 0 0 0 0")
    expect sysmon_core.cpu_usage(before, before) to be 0
end
test "sysmon: count_cpus ignores the aggregate cpu line"
    import sysmon_core
    set lines to ["cpu  1 2 3 4", "cpu0 1 2 3 4", "cpu1 5 6 7 8", "intr 0"]
    expect sysmon_core.count_cpus(lines) to be 2
end
test "sysmon: parse_meminfo computes used memory from MemAvailable"
    import sysmon_core
    set text to "MemTotal:       1000 kB\nMemFree:         200 kB\nMemAvailable:    400 kB\nBuffers:          50 kB\nCached:          100 kB\nSwapTotal:       500 kB\nSwapFree:        300 kB\n"
    set memory to sysmon_core.parse_meminfo(text)
    expect memory.total to be 1000
    expect memory.free to be 200
    expect memory.available to be 400
    expect memory.buffers to be 50
    expect memory.cached to be 100
    expect memory.swap_total to be 500
    expect memory.swap_free to be 300
    expect memory.used to be 600
    expect memory.used_percent to be 60
    expect memory.available_percent to be 40
end
test "sysmon: parse_meminfo falls back to MemFree without MemAvailable"
    import sysmon_core
    set text to "MemTotal: 1000 kB\nMemFree: 250 kB\n"
    set memory to sysmon_core.parse_meminfo(text)
    expect memory.available to be 250
    expect memory.used to be 750
    expect memory.used_percent to be 75
end
test "sysmon: parse_meminfo leaves an empty document at zero"
    import sysmon_core
    set memory to sysmon_core.parse_meminfo("")
    expect memory.total to be 0
    expect memory.used to be 0
    expect memory.used_percent to be 0
end
test "sysmon: parse_process_stat reads the fields sysmon displays"
    import sysmon_core
    set line to "42 (my worker) S 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20 25 0"
    set process to sysmon_core.parse_process_stat("42", line)
    expect process.pid to be 42
    expect process.name to be "my worker"
    expect process.command to be "my worker"
    expect process.state to be "S"
    expect process.ppid to be 1
    expect process.utime to be 11
    expect process.stime to be 12
    expect process.cpu_ticks to be 23
    expect process.priority to be 15
    expect process.nice to be 16
    expect process.threads to be 17
    expect process.starttime to be 19
    expect process.rss_pages to be 25
    expect process.rss_kb to be 100
end
test "sysmon: parse_process_stat keeps a closing parenthesis in the name"
    import sysmon_core
    set line to "7 (a)b) R 0 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20 21 0"
    set process to sysmon_core.parse_process_stat("7", line)
    expect process.name to be "a)b"
    expect process.state to be "R"
    expect process.rss_pages to be 20
end
test "sysmon: parse_process_stat survives a malformed line"
    import sysmon_core
    set process to sysmon_core.parse_process_stat("9", "not a stat line")
    expect process.pid to be 9
    expect process.name to be ""
    expect process.state to be "?"
    expect process.cpu_ticks to be 0
end
test "sysmon: parse_process_status reads uid, memory and threads"
    import sysmon_core
    set text to "Name:\tmy worker\nUid:\t1000\t1000\t1000\t1000\nVmSize:\t  2048 kB\nVmRSS:\t   512 kB\nThreads:\t3\n"
    set status to sysmon_core.parse_process_status(text)
    expect status.name to be "my worker"
    expect status.uid to be 1000
    expect status.vm_size_kb to be 2048
    expect status.rss_kb to be 512
    expect status.threads to be 3
end
test "sysmon: parse_cmdline joins NUL separated arguments"
    import sysmon_core
    set nul to bytes.text([0])
    set text to "/bin/sh" + nul + "-c" + nul + "echo hi" + nul
    expect sysmon_core.parse_cmdline(text) to be "/bin/sh -c echo hi"
    expect sysmon_core.parse_cmdline("") to be ""
end
test "sysmon: find_process matches by pid and reports a miss"
    import sysmon_core
    set processes to [{pid: 1, name: "one"}, {pid: 2, name: "two"}]
    expect sysmon_core.find_process(processes, 2).name to be "two"
    expect sysmon_core.find_process(processes, 99) is nothing to be yes
end
test "sysmon: decorate_process computes CPU and memory percentages"
    import sysmon_core
    set previous to [{pid: 5, cpu_ticks: 10}]
    set current to {pid: 5, name: "worker", command: "worker --run", state: "S", ppid: 1, uid: 1000, threads: 2, rss_kb: 100, cpu_ticks: 60}
    set shown to sysmon_core.decorate_process(current, previous, 100, 1000, 2)
    expect shown.cpu to be 100
    expect shown.mem_percent to be 10
    expect shown.command to be "worker --run"
end
test "sysmon: decorate_process starts a new process at zero CPU"
    import sysmon_core
    set current to {pid: 6, name: "new", command: "new", state: "S", ppid: 1, uid: 0, threads: 1, rss_kb: 50, cpu_ticks: 60}
    set shown to sysmon_core.decorate_process(current, [], 100, 1000, 4)
    expect shown.cpu to be 0
    expect shown.mem_percent to be 5
end
test "sysmon: build_view joins CPU, memory and process deltas"
    import sysmon_core
    set before_cpu to sysmon_core.parse_cpu_line("cpu 10 0 10 70 10 0 0 0 0 0")
    set after_cpu to sysmon_core.parse_cpu_line("cpu 20 0 20 140 20 0 0 0 0 0")
    set previous to {cpu: before_cpu, cpu_count: 2, memory: {total: 1000, used: 500, used_percent: 50}, processes: [{pid: 3, cpu_ticks: 10}], time_text: "12:00:00"}
    set current to {cpu: after_cpu, cpu_count: 2, memory: {total: 1000, used: 600, used_percent: 60}, processes: [{pid: 3, name: "three", command: "three", state: "S", ppid: 1, uid: 0, threads: 1, rss_kb: 100, cpu_ticks: 30}], time_text: "12:00:01"}
    set view to sysmon_core.build_view(previous, current)
    expect view.cpu_usage to be 20
    expect view.cpu_count to be 2
    expect view.total_processes to be 1
    expect view.processes[0].cpu to be 40
    expect view.processes[0].mem_percent to be 10
    expect view.time_text to be "12:00:01"
end
test "sysmon: sort_processes orders by field and can reverse"
    import sysmon_core
    set processes to [{pid: 2, name: "b", cpu: 5, mem_percent: 20}, {pid: 1, name: "a", cpu: 9, mem_percent: 10}, {pid: 3, name: "c", cpu: 1, mem_percent: 30}]
    expect sysmon_core.sort_processes(processes, "cpu", no)[0].pid to be 3
    expect sysmon_core.sort_processes(processes, "cpu", yes)[0].pid to be 1
    expect sysmon_core.sort_processes(processes, "name", no)[0].name to be "a"
    expect sysmon_core.sort_processes(processes, "mem_percent", yes)[0].pid to be 3
end
test "sysmon: formatting helpers produce stable display text"
    import sysmon_core
    expect sysmon_core.format_decimal(12.345, 1) to be "12.3"
    expect sysmon_core.format_decimal(0.5, 1) to be "0.5"
    expect sysmon_core.format_decimal(99.99, 1) to be "100"
    expect sysmon_core.format_size(512) to be "512 kB"
    expect sysmon_core.format_size(2048) to be "2 MB"
    expect sysmon_core.format_size(1048576) to be "1 GB"
    expect sysmon_core.format_size(1572864) to be "1.5 GB"
end
test "sysmon: bar and fit stay inside their widths"
    import sysmon_core
    expect sysmon_core.bar(0, 4) to be "----"
    expect sysmon_core.bar(50, 10) to be "=====-----"
    expect sysmon_core.bar(100, 4) to be "===="
    expect sysmon_core.bar(150, 4) to be "===="
    expect sysmon_core.bar(50, 0) to be ""
    expect sysmon_core.fit("hello", 3) to be "hel"
    expect sysmon_core.fit("a", 3) to be "a  "
    expect sysmon_core.fit("a", 0) to be ""
    expect sysmon_core.fit_right("1", 4) to be "   1"
end
test "sysmon: clamp and bounds helpers answer the edges"
    import sysmon_core
    expect sysmon_core.clamp(5, 0, 10) to be 5
    expect sysmon_core.clamp(-1, 0, 10) to be 0
    expect sysmon_core.clamp(11, 0, 10) to be 10
    expect sysmon_core.smaller(2, 5) to be 2
    expect sysmon_core.smaller(5, 2) to be 2
    expect sysmon_core.larger(2, 5) to be 5
    expect sysmon_core.larger(5, 2) to be 5
end
test "sysmon: initial_state starts selected, sorted by CPU"
    import sysmon_core
    set state to sysmon_core.initial_state(15)
    expect state.selected to be 0
    expect state.offset to be 0
    expect state.page_size to be 15
    expect state.sort_field to be "cpu"
    expect state.sort_desc to be yes
    expect state.show_help to be no
    expect state.running to be yes
end
test "sysmon: keyboard movement clamps and pages through processes"
    import sysmon_core
    set state to sysmon_core.initial_state(5)
    set state to sysmon_core.apply_key(state, "j", 12)
    expect state.selected to be 1
    set state to sysmon_core.apply_key(state, "down", 12)
    expect state.selected to be 2
    set state to sysmon_core.apply_key(state, "end", 12)
    expect state.selected to be 11
    set state to sysmon_core.apply_key(state, "home", 12)
    expect state.selected to be 0
    set state to sysmon_core.apply_key(state, "next", 12)
    expect state.selected to be 5
    set state to sysmon_core.apply_key(state, "next", 12)
    expect state.selected to be 10
    set state to sysmon_core.apply_key(state, "prev", 12)
    expect state.selected to be 5
    set state to sysmon_core.apply_key(state, "k", 12)
    expect state.selected to be 4
end
test "sysmon: navigation on an empty list stays at zero"
    import sysmon_core
    set state to sysmon_core.initial_state(5)
    set state to sysmon_core.apply_key(state, "j", 0)
    expect state.selected to be 0
    expect state.offset to be 0
end
test "sysmon: q leaves the monitor and unknown keys explain themselves"
    import sysmon_core
    set state to sysmon_core.initial_state(5)
    set state to sysmon_core.apply_key(state, "bogus", 5)
    expect text.contains(state.message, "Unknown key") to be yes
    set state to sysmon_core.apply_key(state, "c", 5)
    expect state.message to be ""
    set state to sysmon_core.apply_key(state, "q", 5)
    expect state.running to be no
end
test "sysmon: sort and help keys change the view state"
    import sysmon_core
    set state to sysmon_core.initial_state(5)
    set state to sysmon_core.apply_key(state, "s", 5)
    expect state.sort_field to be "mem"
    expect state.sort_desc to be yes
    set state to sysmon_core.apply_key(state, "s", 5)
    expect state.sort_field to be "pid"
    expect state.sort_desc to be no
    set state to sysmon_core.apply_key(state, "s", 5)
    expect state.sort_field to be "name"
    set state to sysmon_core.apply_key(state, "s", 5)
    expect state.sort_field to be "cpu"
    set state to sysmon_core.apply_key(state, "h", 5)
    expect state.show_help to be yes
    set state to sysmon_core.apply_key(state, "?", 5)
    expect state.show_help to be no
end
test "sysmon: keep_visible scrolls the window with the selection"
    import sysmon_core
    set state to sysmon_core.initial_state(5)
    set state.selected to 10
    set state to sysmon_core.keep_visible(state, 12)
    expect state.offset to be 6
    set state.selected to 2
    set state to sysmon_core.keep_visible(state, 12)
    expect state.offset to be 2
    set state.selected to 11
    set state to sysmon_core.keep_visible(state, 12)
    expect state.offset to be 7
end
test "sysmon: render_screen shows CPU, memory, processes and selection"
    import sysmon_core
    set view to {cpu_usage: 42.5, cpu_count: 4, memory: {total: 1000, used: 250, used_percent: 25}, processes: [{pid: 2, name: "beta", command: "beta --work", state: "S", cpu: 50, mem_percent: 10, rss_kb: 200}, {pid: 1, name: "alpha", command: "alpha", state: "R", cpu: 10, mem_percent: 5, rss_kb: 100}], total_processes: 2, time_text: "12:00:00", elapsed_ticks: 100}
    set state to sysmon_core.initial_state(20)
    set screen to sysmon_core.render_screen(view, state)
    expect text.contains(screen, "SYSMON") to be yes
    expect text.contains(screen, "12:00:00") to be yes
    expect text.contains(screen, "2 processes") to be yes
    expect text.contains(screen, "4 CPUs") to be yes
    expect text.contains(screen, "42.5%") to be yes
    expect text.contains(screen, "25%") to be yes
    expect text.contains(screen, "PID") to be yes
    expect text.contains(screen, "> ") to be yes
    expect text.contains(screen, "beta --work") to be yes
    expect text.contains(screen, "Selected 1 of 2") to be yes
end
test "sysmon: render_screen handles an empty process list"
    import sysmon_core
    set view to {cpu_usage: 0, cpu_count: 1, memory: {total: 0, used: 0, used_percent: 0}, processes: [], total_processes: 0, time_text: "00:00:00", elapsed_ticks: 0}
    set screen to sysmon_core.render_screen(view, sysmon_core.initial_state(10))
    expect text.contains(screen, "no processes visible") to be yes
    expect text.contains(screen, "Selected 1 of 0") to be yes
end
test "sysmon: help text names the interactive keys"
    import sysmon_core
    set help to sysmon_core.help_text()
    expect text.contains(help, "sysmon") to be yes
    expect text.contains(help, "--once") to be yes
    expect text.contains(help, "quit") to be yes
end
test "sysmon: parse_args reads flags and an interval"
    import sysmon_core
    set defaults to sysmon_core.parse_args([])
    expect defaults.once to be no
    expect defaults.json to be no
    expect defaults.help to be no
    expect defaults.interval to be 1
    set once to sysmon_core.parse_args(["--once"])
    expect once.once to be yes
    set json to sysmon_core.parse_args(["--json"])
    expect json.json to be yes
    expect json.once to be yes
    set help to sysmon_core.parse_args(["--help"])
    expect help.help to be yes
    set timed to sysmon_core.parse_args(["--interval=2.5"])
    expect timed.interval to be 2.5
end
test "sysmon: live snapshot reads CPU, memory and processes from /proc"
    import sysmon_core
    set snapshot to sysmon_core.collect_snapshot()
    expect snapshot.cpu.total > 0 to be yes
    expect snapshot.cpu_count >= 1 to be yes
    expect snapshot.memory.total > 0 to be yes
    expect snapshot.memory.available >= 0 to be yes
    expect length(snapshot.processes) > 0 to be yes
    expect length(snapshot.time_text) to be 8
    set process to snapshot.processes[0]
    expect type_of(process.pid) to be "number"
    expect process.pid > 0 to be yes
    expect length(process.command) > 0 to be yes
end
test "sysmon: live process list includes pid 1"
    import sysmon_core
    set processes to sysmon_core.list_processes()
    expect length(processes) > 0 to be yes
    expect sysmon_core.find_process(processes, 1) is not nothing to be yes
end
test "sysmon: live view keeps every percentage in range"
    import sysmon_core
    set view to sysmon_core.collect_view(0)
    expect view.cpu_usage >= 0 to be yes
    expect view.cpu_usage <= 100 to be yes
    expect view.cpu_count >= 1 to be yes
    expect view.total_processes to be length(view.processes)
    expect view.total_processes > 0 to be yes
    for each process in view.processes
        expect process.cpu >= 0 to be yes
        expect process.mem_percent >= 0 to be yes
        expect process.mem_percent <= 100 to be yes
    end
end
test "sysmon: live screen render includes real process data"
    import sysmon_core
    set view to sysmon_core.collect_view(0)
    set screen to sysmon_core.render_screen(view, sysmon_core.initial_state(10))
    expect text.contains(screen, "SYSMON") to be yes
    expect text.contains(screen, "CPU") to be yes
    expect text.contains(screen, "MEM") to be yes
    expect text.contains(screen, "COMMAND") to be yes
    expect length(screen) > 100 to be yes
end
