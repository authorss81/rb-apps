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
// ---- Slice 2: hardened parsing, persistence, concurrency and CLI --------
test "sysmon: number_or rejects malformed tokens without raising"
    import sysmon_core
    expect sysmon_core.number_or("12", 0) to be 12
    expect sysmon_core.number_or(" -3 ", 0) to be -3
    expect sysmon_core.number_or("2.5", 0) to be 2.5
    expect sysmon_core.number_or("12x", 7) to be 7
    expect sysmon_core.number_or("", 7) to be 7
    expect sysmon_core.number_or(nothing, 7) to be 7
    expect sysmon_core.number_at(["cpu", "bogus", "4"], 1) to be 0
    expect sysmon_core.number_at(["cpu", "4"], 9) to be 0
end
test "sysmon: parse_cpu_line clamps corrupt counters to zero"
    import sysmon_core
    set cpu to sysmon_core.parse_cpu_line("cpu -1 x 30 400 50 5 6 7 8 9")
    expect cpu.user to be 0
    expect cpu.nice to be 0
    expect cpu.system to be 30
    expect cpu.total to be 498
    set empty to sysmon_core.zero_cpu()
    expect empty.total to be 0
    expect empty.name to be "cpu"
end
test "sysmon: parse_meminfo clamps negative values and a missing total"
    import sysmon_core
    set memory to sysmon_core.parse_meminfo("MemTotal: -10 kB\nMemFree: -5 kB\nMemAvailable: -1 kB\n")
    expect memory.total to be 0
    expect memory.free to be 0
    expect memory.available to be 0
    expect memory.used to be 0
    expect memory.used_percent to be 0
end
test "sysmon: parse_process_stat tolerates truncated and negative fields"
    import sysmon_core
    set truncated to sysmon_core.parse_process_stat("12", "12 (cut")
    expect truncated.pid to be 12
    expect truncated.name to be ""
    expect truncated.state to be "?"
    set negative to sysmon_core.parse_process_stat("13", "13 (neg) S 0 1 2 3 4 5 6 7 8 9 10 -4 -5 14 15 16 -2 18 19 -3 0")
    expect negative.utime to be 10
    expect negative.stime to be 0
    expect negative.cpu_ticks to be 10
    expect negative.threads to be 0
    expect negative.rss_pages to be 0
end
test "sysmon: proc path helpers normalize roots and build files"
    import sysmon_core
    expect sysmon_core.proc_root_path(nothing) to be "/proc"
    expect sysmon_core.proc_root_path("") to be "/proc"
    expect sysmon_core.proc_root_path("tests/fixtures/proc/") to be "tests/fixtures/proc"
    expect sysmon_core.proc_root_path("/") to be "/"
    expect sysmon_core.proc_file("tests/fixtures/proc/", "stat") to be "tests/fixtures/proc/stat"
    expect sysmon_core.proc_file("/", "meminfo") to be "/meminfo"
end
test "sysmon: collect_snapshot_from reads a fixture proc tree deterministically"
    import sysmon_core
    set snapshot to sysmon_core.collect_snapshot_from("tests/fixtures/proc")
    expect snapshot.cpu.total to be 618
    expect snapshot.cpu_count to be 2
    expect snapshot.memory.total to be 1000
    expect snapshot.memory.used to be 600
    expect snapshot.proc_root to be "tests/fixtures/proc"
    expect length(snapshot.processes) to be 1
    expect snapshot.processes[0].pid to be 1
    expect snapshot.processes[0].name to be "init"
    expect snapshot.processes[0].rss_kb to be 512
    expect snapshot.processes[0].command to be "/sbin/init --quiet"
    expect length(snapshot.errors) > 0 to be yes
    expect snapshot.degraded to be no
end
test "sysmon: a missing proc root degrades instead of raising"
    import sysmon_core
    set snapshot to sysmon_core.collect_snapshot_from("tests/fixtures/does-not-exist")
    expect snapshot.degraded to be yes
    expect snapshot.cpu.total to be 0
    expect snapshot.memory.total to be 0
    expect length(snapshot.processes) to be 0
    expect length(snapshot.errors) >= 2 to be yes
    set view to sysmon_core.collect_view_from(sysmon_core.initial_history(5), 0, "tests/fixtures/does-not-exist")
    expect view.degraded to be yes
    expect view.total_processes to be 0
    expect text.contains(sysmon_core.render_screen(view, sysmon_core.initial_state(10)), "DEGRADED") to be yes
end
test "sysmon: history windows, samples and baselines are bounded"
    import sysmon_core
    set history to sysmon_core.initial_history(3)
    expect history.capacity to be 3
    expect length(sysmon_core.append_sample([1, 2, 3], 4, 3)) to be 3
    expect sysmon_core.append_sample([1, 2, 3], 4, 3) to be [2, 3, 4]
    expect length(sysmon_core.append_sample([1, 2], 3, 2)) to be 2
    expect sysmon_core.initial_history(0).capacity to be 1
end
test "sysmon: collect_view_from seeds samples and a resumable baseline"
    import sysmon_core
    set history to sysmon_core.initial_history(5)
    set view to sysmon_core.collect_view_from(history, 0, "tests/fixtures/proc")
    expect length(view.history.samples) to be 1
    expect view.history.samples[0].cpu_usage to be 0
    expect view.history.samples[0].processes to be 1
    expect is_record(view.history.baseline) to be yes
    expect view.history.baseline.cpu.total to be 618
    expect length(view.history.baseline.processes) to be 1
    expect view.snapshot.cpu.total to be 618
    set resumed to sysmon_core.collect_view_from(view.history, 0, "tests/fixtures/proc")
    expect length(resumed.history.samples) to be 2
    expect resumed.elapsed_ticks to be 0
end
test "sysmon: checkpoint round trip preserves history and baseline"
    import sysmon_core
    set path to "tests/fixtures/tmp-sysmon-roundtrip.ckpt"
    if files.exists(path) is yes then
        files.delete(path)
    end
    set snapshot to sysmon_core.collect_snapshot_from("tests/fixtures/proc")
    set history to sysmon_core.initial_history(5)
    set history.baseline to sysmon_core.snapshot_payload(snapshot)
    set history.samples to [{epoch: 1, time_text: "12:00:00", cpu_usage: 20, mem_percent: 40, used: 400, total: 1000, processes: 1, degraded: no}]
    set history.session to "test-session"
    set options to {interval: 2, sort_field: "mem", sort_desc: no, page_size: 20}
    set saved to sysmon_core.save_checkpoint(path, history, options)
    expect saved.ok to be yes
    expect saved.history.saves to be 1
    expect files.exists(path) to be yes
    set loaded to sysmon_core.read_checkpoint(path)
    expect loaded.ok to be yes
    expect loaded.history.capacity to be 5
    expect length(loaded.history.samples) to be 1
    expect loaded.history.samples[0].cpu_usage to be 20
    expect loaded.history.baseline.cpu.total to be 618
    expect loaded.history.session to be "test-session"
    expect loaded.history.loads to be 1
    expect loaded.payload.config.sort_field to be "mem"
    expect loaded.payload.config.sort_desc to be no
    files.delete(path)
end
test "sysmon: checkpoint rejects missing, empty, tampered and old states"
    import sysmon_core
    set missing to sysmon_core.read_checkpoint("tests/fixtures/tmp-sysmon-missing.ckpt")
    expect missing.ok to be no
    set empty_path to "tests/fixtures/tmp-sysmon-empty.ckpt"
    files.write(empty_path, "")
    expect sysmon_core.read_checkpoint(empty_path).ok to be no
    files.delete(empty_path)
    set history to sysmon_core.initial_history(3)
    set options to {interval: 1, sort_field: "cpu", sort_desc: yes, page_size: 15}
    set payload to sysmon_core.checkpoint_payload(history, options)
    set tampered_path to "tests/fixtures/tmp-sysmon-tampered.ckpt"
    files.write(tampered_path, "deadbeef " + json.stringify(payload) + "\n")
    set tampered to sysmon_core.read_checkpoint(tampered_path)
    expect tampered.ok to be no
    expect text.contains(tampered.message, "checksum") to be yes
    files.delete(tampered_path)
    set old_path to "tests/fixtures/tmp-sysmon-old.ckpt"
    set old to sysmon_core.checkpoint_payload(history, options)
    set old.version to 0
    files.write(old_path, sysmon_core.format_checkpoint(old))
    set rejected to sysmon_core.read_checkpoint(old_path)
    expect rejected.ok to be no
    expect text.contains(rejected.message, "valid sysmon state") to be yes
    files.delete(old_path)
end
test "sysmon: corrupt checkpoints are quarantined and replaced fresh"
    import sysmon_core
    set path to "tests/fixtures/tmp-sysmon-corrupt.ckpt"
    if files.exists(path) is yes then
        files.delete(path)
    end
    set fresh to sysmon_core.load_or_recover_checkpoint(path, 4)
    expect fresh.ok to be yes
    expect fresh.recovered to be no
    expect fresh.fresh to be yes
    expect fresh.history.capacity to be 4
    files.write(path, "not a checkpoint\n")
    set recovered to sysmon_core.load_or_recover_checkpoint(path, 4)
    expect recovered.ok to be yes
    expect recovered.recovered to be yes
    expect recovered.history.corruptions to be 1
    expect length(recovered.backup) > 0 to be yes
    expect files.exists(recovered.backup) to be yes
    expect files.exists(path) to be no
    files.delete(recovered.backup)
end
test "sysmon: lock acquisition detects live owners and stale files"
    import sysmon_core
    set path to "tests/fixtures/tmp-sysmon.lock"
    if files.exists(path) is yes then
        files.delete(path)
    end
    expect sysmon_core.default_lock_path("state.ckpt") to be "state.ckpt.lock"
    expect sysmon_core.default_lock_path(nothing) to be ""
    set first to sysmon_core.acquire_lock(path, 1, "one", "tests/fixtures/proc")
    expect first.ok to be yes
    expect first.acquired to be yes
    expect sysmon_core.pid_alive(1, "tests/fixtures/proc") to be yes
    set conflict to sysmon_core.acquire_lock(path, 2, "two", "tests/fixtures/proc")
    expect conflict.ok to be no
    expect text.contains(conflict.message, "already running") to be yes
    set wrong to sysmon_core.release_lock(path, 2)
    expect wrong.ok to be no
    set released to sysmon_core.release_lock(path, 1)
    expect released.ok to be yes
    expect files.exists(path) to be no
    expect sysmon_core.acquire_lock("", 1, "one", "tests/fixtures/proc").ok to be no
    files.write(path, "{\"pid\": 424242, \"session\": \"old\"}\n")
    expect sysmon_core.lock_stale(path, "tests/fixtures/proc") to be yes
    set recovered to sysmon_core.acquire_lock(path, 3, "three", "tests/fixtures/proc")
    expect recovered.ok to be yes
    expect recovered.stale to be yes
    expect sysmon_core.release_lock(path, 3).ok to be yes
end
test "sysmon: parse_args accepts long and short forms with values"
    import sysmon_core
    set options to sysmon_core.parse_args(["--once", "--json", "--version", "--no-color", "--history", "state.ckpt", "--lock", "state.lock", "--sort", "mem", "--page-size", "20", "--capacity", "5", "--proc-root", "tests/fixtures/proc", "--max-refreshes", "2", "--asc"])
    expect options.once to be yes
    expect options.json to be yes
    expect options.version to be yes
    expect options.no_color to be yes
    expect options.history to be "state.ckpt"
    expect options.lock_path to be "state.lock"
    expect options.sort_field to be "mem"
    expect options.sort_desc to be no
    expect options.page_size to be 20
    expect options.capacity to be 5
    expect options.proc_root to be "tests/fixtures/proc"
    expect options.max_refreshes to be 2
    expect length(options.errors) to be 0
    set equal to sysmon_core.parse_args(["--sort=name", "--page-size=30", "--capacity=7", "--history=s2.ckpt", "--lock=s2.lock", "--proc-root=tests/fixtures/proc/", "--max-refreshes=3", "--interval=2.5", "-p", "8"])
    expect equal.sort_field to be "name"
    expect equal.page_size to be 8
    expect equal.capacity to be 7
    expect equal.history to be "s2.ckpt"
    expect equal.lock_path to be "s2.lock"
    expect equal.proc_root to be "tests/fixtures/proc"
    expect equal.max_refreshes to be 3
    expect equal.interval to be 2.5
end
test "sysmon: parse_args validates, clamps and reports bad options"
    import sysmon_core
    set clamped to sysmon_core.parse_args(["--interval=99999", "--page-size=0", "--capacity=999999", "--max-refreshes=-3"])
    expect clamped.interval to be 3600
    expect clamped.page_size to be 1
    expect clamped.capacity to be 10000
    expect clamped.max_refreshes to be 0
    set negative to sysmon_core.parse_args(["--interval=-5"])
    expect negative.interval to be 0
    set bad_sort to sysmon_core.parse_args(["--sort=bogus"])
    expect bad_sort.sort_field to be "cpu"
    expect text.contains(text.join(bad_sort.errors, "; "), "invalid --sort") to be yes
    set bad_number to sysmon_core.parse_args(["--interval=nope", "--page-size"])
    expect length(bad_number.errors) >= 2 to be yes
    set unknown to sysmon_core.parse_args(["--bogus"])
    expect text.contains(text.join(unknown.errors, "; "), "unknown option") to be yes
    set no_history to sysmon_core.parse_args(["--history", "x.ckpt", "--no-history"])
    expect no_history.history is nothing to be yes
    set persist to sysmon_core.parse_args(["--persist"])
    expect persist.history to be ".sysmon.ckpt"
    expect persist.lock_path to be ".sysmon.ckpt.lock"
    set ascending to sysmon_core.parse_args(["--desc", "--asc"])
    expect ascending.sort_desc to be no
end
test "sysmon: persistence is reflected in state, help and version text"
    import sysmon_core
    set options to sysmon_core.parse_args(["--once", "--history", "h.ckpt", "--sort", "pid", "--page-size", "7", "--no-color"])
    set state to sysmon_core.state_from_options(options)
    expect state.page_size to be 7
    expect state.sort_field to be "pid"
    expect state.color to be no
    set view to sysmon_core.collect_view_from(sysmon_core.initial_history(5), 0, "tests/fixtures/proc")
    set screen to sysmon_core.render_screen(view, state)
    expect text.contains(screen, "TREND") to be yes
    expect text.contains(screen, bytes.text([27])) to be no
    expect sysmon_core.version_text() to be "sysmon 0.2.0"
    set help to sysmon_core.help_text()
    expect text.contains(help, "--history") to be yes
    expect text.contains(help, "--no-lock") to be yes
    expect text.contains(help, "--reset-history") to be yes
    expect text.contains(help, "OUT_OF_SCOPE_FINDINGS_LEDGER") to be yes
end
test "sysmon: checkpoint save failures are reported without raising"
    import sysmon_core
    set history to sysmon_core.initial_history(3)
    set options to {interval: 1, sort_field: "cpu", sort_desc: yes, page_size: 15}
    set saved to sysmon_core.save_checkpoint("", history, options)
    expect saved.ok to be no
    expect text.contains(saved.message, "no checkpoint path") to be yes
    set broken to sysmon_core.save_checkpoint("tests/fixtures/no-such-dir/state.ckpt", history, options)
    expect broken.ok to be no
    expect broken.history.errors to be 1
    set write to sysmon_core.write_checkpoint("", sysmon_core.checkpoint_payload(history, options))
    expect write.ok to be no
end
// ---- Review hardening: sparkline loop safety, EOF, malformed paths, CLI and IO ----
test "sysmon: sparkline_values handles short, long and zero-valued histories"
    import sysmon_core
    expect sysmon_core.sparkline_values([], 5) to be "     "
    expect sysmon_core.sparkline_values([0], 4) to be "   ."
    expect sysmon_core.sparkline_values([0, 100], 2) to be ".@"
    expect sysmon_core.sparkline_values([{value: 0}, {value: 0}], 2) to be ".."
    expect sysmon_core.sparkline_values([100], 5) to be "    @"
    set spark_long to []
    for each spark_i from 0 to 39
        set spark_long to push(spark_long, {value: spark_i * 2})
    end
    expect length(sysmon_core.sparkline_values(spark_long, 24)) to be 24
    expect length(sysmon_core.sparkline_values(spark_long, 50)) to be 50
    expect sysmon_core.sparkline_values([{value: 0}, {value: 0}, {value: 0}, {value: 0}, {value: 0}, {value: 0}, {value: 0}, {value: 0}, {value: 0}], 9) to be "........."
end
test "sysmon: render_screen handles a long history without hanging"
    import sysmon_core
    set rs_samples to []
    for each rs_i from 0 to 39
        set rs_samples to push(rs_samples, {time_text: "12:00:00", cpu_usage: rs_i * 2, mem_percent: 80 - rs_i})
    end
    set rs_view to {cpu_usage: 50, cpu_count: 4, memory: {total: 1000, used: 500, used_percent: 50}, processes: [], total_processes: 0, time_text: "12:00:00", elapsed_ticks: 0, history: {capacity: 60, samples: rs_samples}}
    set rs_screen to sysmon_core.render_screen(rs_view, sysmon_core.initial_state(10))
    expect text.contains(rs_screen, "TREND") to be yes
    expect text.contains(rs_screen, "CPU [") to be yes
end
test "sysmon: reused checkpoints render their trend without hanging"
    import sysmon_core
    set rc_path to "tests/fixtures/tmp-sysmon-reused.ckpt"
    if files.exists(rc_path) is yes then
        files.delete(rc_path)
    end
    set rc_seed to sysmon_core.collect_view_from(sysmon_core.initial_history(60), 0, "tests/fixtures/proc")
    set rc_samples to []
    for each rc_i from 0 to 39
        set rc_samples to push(rc_samples, {epoch: rc_i, time_text: "12:00:00", cpu_usage: rc_i, mem_percent: 40, used: 400, total: 1000, processes: 1, degraded: no})
    end
    set rc_history to rc_seed.history
    set rc_history.samples to rc_samples
    set rc_options to {interval: 0, sort_field: "cpu", sort_desc: yes, page_size: 15}
    set rc_saved to sysmon_core.save_checkpoint(rc_path, rc_history, rc_options)
    expect rc_saved.ok to be yes
    set rc_loaded to sysmon_core.read_checkpoint(rc_path)
    expect rc_loaded.ok to be yes
    set rc_resumed to sysmon_core.collect_view_from(rc_loaded.history, 0, "tests/fixtures/proc")
    expect length(rc_resumed.history.samples) > 8 to be yes
    set rc_screen to sysmon_core.render_screen(rc_resumed, sysmon_core.initial_state(10))
    expect text.contains(rc_screen, "TREND") to be yes
    files.delete(rc_path)
end
test "sysmon: blank input and EOF quit instead of refreshing forever"
    import sysmon_core
    set eof_decision to sysmon_core.tui_next(sysmon_core.initial_state(5), "", 3, 0, 0)
    expect eof_decision.state.running to be no
    expect eof_decision.refresh to be no
    set refresh_decision to sysmon_core.tui_next(sysmon_core.initial_state(5), "r", 3, 0, 0)
    expect refresh_decision.state.running to be yes
    expect refresh_decision.refresh to be yes
    set scripted_state to sysmon_core.initial_state(5)
    set scripted_inputs to ["", "", ""]
    set scripted_steps to 0
    set scripted_running to yes
    while scripted_running is yes and scripted_steps < 3
        set scripted_decision to sysmon_core.tui_next(scripted_state, scripted_inputs[scripted_steps], 3, 0, 0)
        set scripted_state to scripted_decision.state
        set scripted_running to scripted_state.running
        set scripted_steps to scripted_steps + 1
    end
    expect scripted_steps to be 1
    expect scripted_state.running to be no
    set limit_decision to sysmon_core.tui_next(sysmon_core.initial_state(5), "r", 3, 2, 2)
    expect limit_decision.state.running to be no
    expect limit_decision.refresh to be no
    expect text.contains(limit_decision.state.message, "refresh limit") to be yes
end
test "sysmon: malformed checkpoint payloads are rejected deterministically"
    import sysmon_core
    expect sysmon_core.load_payload(nothing).ok to be no
    expect text.contains(sysmon_core.load_payload(nothing).message, "empty") to be yes
    expect text.contains(sysmon_core.load_payload("   ").message, "empty") to be yes
    expect text.contains(sysmon_core.load_payload("abc").message, "no checksum") to be yes
    set lp_bad_json to sysmon_core.load_payload(hash_sha256("{bad") + " {bad")
    expect lp_bad_json.ok to be no
    expect text.contains(lp_bad_json.message, "not valid JSON") to be yes
    set lp_list to sysmon_core.load_payload(hash_sha256("[1,2]") + " [1,2]")
    expect lp_list.ok to be no
    expect text.contains(lp_list.message, "not an object") to be yes
end
test "sysmon: checkpoint_valid rejects malformed baselines and fields"
    import sysmon_core
    set cv_specs to [{baseline: nothing, samples: [], capacity: 3, expected: yes}, {baseline: {processes: []}, samples: [], capacity: 3, expected: no}, {baseline: {cpu: sysmon_core.zero_cpu()}, samples: [], capacity: 3, expected: no}, {baseline: {cpu: sysmon_core.zero_cpu(), processes: []}, samples: [], capacity: 3, expected: yes}, {baseline: "not a record", samples: [], capacity: 3, expected: no}, {baseline: nothing, samples: "not a list", capacity: 3, expected: no}, {baseline: nothing, samples: [], capacity: "not a number", expected: no}]
    for each cv_spec in cv_specs
        set cv_payload to {version: 1, app: "sysmon", app_version: "0.2.0", saved_at: "", epoch: 0, interval: 1, payload: {capacity: cv_spec.capacity, samples: cv_spec.samples, baseline: cv_spec.baseline, session: "", started_at: "", stats: {saves: 0, errors: 0, loads: 0, corruptions: 0}}, config: {sort_field: "cpu", sort_desc: yes, page_size: 15}}
        expect sysmon_core.checkpoint_valid(cv_payload) to be cv_spec.expected
    end
end
test "sysmon: corrupt locks are read and reclaimed safely"
    import sysmon_core
    set cl_path to "tests/fixtures/tmp-sysmon-corrupt.lock"
    files.write(cl_path, "not json\n")
    set cl_bad_json to sysmon_core.read_lock(cl_path)
    expect cl_bad_json.ok to be no
    expect text.contains(cl_bad_json.message, "not valid JSON") to be yes
    files.write(cl_path, "[]\n")
    set cl_not_object to sysmon_core.read_lock(cl_path)
    expect cl_not_object.ok to be no
    expect text.contains(cl_not_object.message, "not an object") to be yes
    files.write(cl_path, "{broken\n")
    set cl_acquired to sysmon_core.acquire_lock(cl_path, 7, "seven", "tests/fixtures/proc")
    expect cl_acquired.ok to be yes
    expect cl_acquired.acquired to be yes
    expect cl_acquired.stale to be yes
    expect sysmon_core.release_lock(cl_path, 7).ok to be yes
end
test "sysmon: quarantine ignores empty and missing paths"
    import sysmon_core
    expect sysmon_core.quarantine_checkpoint(nothing) to be ""
    expect sysmon_core.quarantine_checkpoint("") to be ""
    expect sysmon_core.quarantine_checkpoint("tests/fixtures/tmp-no-such-quarantine.ckpt") to be ""
end
test "sysmon: numeric options accept negative values in both forms"
    import sysmon_core
    set neg_space to sysmon_core.parse_args(["--interval", "-5", "--max-refreshes", "-3", "--page-size", "-2"])
    expect length(neg_space.errors) to be 0
    expect neg_space.interval to be 0
    expect neg_space.max_refreshes to be 0
    expect neg_space.page_size to be 1
    set neg_equal to sysmon_core.parse_args(["--interval=-5", "--max-refreshes=-3", "--page-size=-2"])
    expect length(neg_equal.errors) to be 0
    expect neg_equal.interval to be 0
    expect neg_equal.max_refreshes to be 0
    expect neg_equal.page_size to be 1
    set neg_float to sysmon_core.parse_args(["--interval", "-0.5"])
    expect length(neg_float.errors) to be 0
    expect neg_float.interval to be 0
end
test "sysmon: a resumed history reuses its baseline without a probe scan"
    import sysmon_core
    set ps_snapshot to sysmon_core.collect_snapshot_from("tests/fixtures/proc")
    set ps_history to sysmon_core.initial_history(5)
    set ps_history.baseline to sysmon_core.snapshot_payload(ps_snapshot)
    set ps_previous to sysmon_core.previous_snapshot_for(ps_history, "tests/fixtures/does-not-exist")
    expect ps_previous.proc_root to be "tests/fixtures/proc"
    expect ps_previous.degraded to be no
    expect ps_previous.cpu.total to be 618
    expect sysmon_core.previous_snapshot_for(sysmon_core.initial_history(5), "tests/fixtures/proc").proc_root to be "tests/fixtures/proc"
    expect sysmon_core.previous_snapshot_for(sysmon_core.initial_history(5), "tests/fixtures/does-not-exist").degraded to be yes
end
// ---- Round-2 review hardening: display safety, memory pressure, TUI refresh, reset ordering, baselines ----
test "sysmon: parse_meminfo treats a present zero MemAvailable as full pressure"
    import sysmon_core
    set pressure to sysmon_core.parse_meminfo("MemTotal: 1000 kB\nMemFree: 50 kB\nMemAvailable: 0 kB\n")
    expect pressure.available to be 0
    expect pressure.free to be 50
    expect pressure.used to be 1000
    expect pressure.used_percent to be 100
    expect pressure.available_percent to be 0
    set absent to sysmon_core.parse_meminfo("MemTotal: 1000 kB\nMemFree: 250 kB\n")
    expect absent.available to be 250
    expect absent.used to be 750
end
test "sysmon: sanitize_display replaces control bytes and respects the limit"
    import sysmon_core
    set sd_esc to bytes.text([27])
    expect sysmon_core.sanitize_display("plain", 20) to be "plain"
    expect sysmon_core.sanitize_display(sd_esc + "[2J" + bytes.text([10]) + "x", 20) to be "?[2J?x"
    expect sysmon_core.sanitize_display("abcdef", 3) to be "abc"
    expect sysmon_core.sanitize_display("abc", 0) to be "abc"
    expect sysmon_core.sanitize_display(bytes.text([9, 13, 127]), 10) to be "???"
end
test "sysmon: process rows sanitize hostile text and keep fixed column widths"
    import sysmon_core
    set pr_esc to bytes.text([27])
    set pr_nl to bytes.text([10])
    set pr_cr to bytes.text([13])
    set pr_tab to bytes.text([9])
    set pr_hostile to "ok" + pr_esc + "[2J" + pr_nl + "pwn" + pr_cr + pr_tab + "x"
    set pr_process to {pid: 7, name: pr_hostile, command: pr_hostile, state: "S" + pr_esc, cpu: 12.3, mem_percent: 4.5, rss_kb: 2048}
    set pr_row to sysmon_core.process_row(pr_process, yes)
    expect text.contains(pr_row, pr_esc) to be no
    expect text.contains(pr_row, pr_nl) to be no
    expect text.contains(pr_row, pr_cr) to be no
    expect text.contains(pr_row, pr_tab) to be no
    expect length(pr_row) to be 78
    expect text.contains(pr_row, "ok?[2J?pwn??x") to be yes
    set pr_safe to {pid: 8, name: "safe", command: "safe --run", state: "R", cpu: 1, mem_percent: 2, rss_kb: 1024}
    set pr_safe_row to sysmon_core.process_row(pr_safe, no)
    expect length(pr_safe_row) to be 78
    expect text.slice(pr_row, 0, 2) to be "> "
    expect text.slice(pr_safe_row, 0, 2) to be "  "
end
test "sysmon: rendered screen sanitizes process commands and warning text"
    import sysmon_core
    set rs2_esc to bytes.text([27])
    set rs2_hostile to "cmd" + rs2_esc + "[2J" + bytes.text([10]) + "boom"
    set rs2_view to {cpu_usage: 10, cpu_count: 1, memory: {total: 1000, used: 100, used_percent: 10}, processes: [{pid: 1, name: rs2_hostile, command: rs2_hostile, state: "S" + rs2_esc, cpu: 1, mem_percent: 2, rss_kb: 100}], total_processes: 1, time_text: "12:00:00", elapsed_ticks: 1, errors: ["bad /proc " + rs2_esc + "[31m" + bytes.text([10]) + "line"]}
    set rs2_state to sysmon_core.initial_state(10)
    set rs2_state.color to no
    set rs2_screen to sysmon_core.render_screen(rs2_view, rs2_state)
    expect text.contains(rs2_screen, rs2_esc) to be no
    expect text.contains(rs2_screen, bytes.text([13])) to be no
    expect text.contains(rs2_screen, bytes.text([9])) to be no
    expect text.contains(rs2_screen, "cmd?[2J?boom") to be yes
    expect text.contains(rs2_screen, "bad /proc ?[31m?line") to be yes
    set rs2_row to sysmon_core.process_row(rs2_view.processes[0], yes)
    expect text.contains(rs2_row, bytes.text([10])) to be no
end
test "sysmon: navigation and help reuse cached samples while r requests a refresh"
    import sysmon_core
    set tn_state to sysmon_core.initial_state(5)
    for each tn_key in ["j", "k", "s", "h", "bogus"]
        set tn_decision to sysmon_core.tui_next(tn_state, tn_key, 3, 0, 0)
        expect tn_decision.refresh to be no
        expect tn_decision.state.running to be yes
        set tn_state to tn_decision.state
    end
    set tn_refresh to sysmon_core.tui_next(sysmon_core.initial_state(5), "r", 3, 0, 0)
    expect tn_refresh.refresh to be yes
    expect tn_refresh.state.running to be yes
    set tn_spelled to sysmon_core.tui_next(sysmon_core.initial_state(5), "refresh", 3, 0, 0)
    expect tn_spelled.refresh to be yes
    set tn_blocked to sysmon_core.tui_next(sysmon_core.initial_state(5), "r", 3, 2, 2)
    expect tn_blocked.refresh to be no
    expect tn_blocked.state.running to be no
    expect text.contains(tn_blocked.state.message, "refresh limit") to be yes
    set tn_cached to sysmon_core.tui_next(sysmon_core.initial_state(5), "j", 3, 2, 2)
    expect tn_cached.refresh to be no
    expect tn_cached.state.running to be yes
end
test "sysmon: --reset-history deletes only after the instance lock is acquired"
    import sysmon_core
    set mr_path to "tests/fixtures/tmp-sysmon-reset.ckpt"
    files.write(mr_path, "keep me\n")
    set mr_options to {reset_history: yes, history: mr_path}
    set mr_conflict to {ok: no, acquired: no, stale: no, owner: {pid: 999}, message: "another sysmon is already running (pid 999)"}
    set mr_blocked to sysmon_core.maybe_reset_history(mr_options, mr_conflict)
    expect mr_blocked.ok to be no
    expect mr_blocked.deleted to be no
    expect files.exists(mr_path) to be yes
    expect files.read(mr_path) to be "keep me\n"
    set mr_acquired to {ok: yes, acquired: yes, stale: no, owner: {pid: 1}, message: ""}
    set mr_reset to sysmon_core.maybe_reset_history(mr_options, mr_acquired)
    expect mr_reset.ok to be yes
    expect mr_reset.deleted to be yes
    expect files.exists(mr_path) to be no
    files.write(mr_path, "stale\n")
    set mr_stale to {ok: yes, acquired: yes, stale: yes, owner: {pid: 2}, message: ""}
    set mr_stale_reset to sysmon_core.maybe_reset_history(mr_options, mr_stale)
    expect mr_stale_reset.deleted to be yes
    expect files.exists(mr_path) to be no
    set mr_no_flag to sysmon_core.maybe_reset_history({reset_history: no, history: mr_path}, mr_acquired)
    expect mr_no_flag.deleted to be no
    files.write(mr_path, "unlocked\n")
    set mr_unlocked to sysmon_core.maybe_reset_history(mr_options, nothing)
    expect mr_unlocked.deleted to be yes
    expect files.exists(mr_path) to be no
end
test "sysmon: checkpoint_valid requires numeric CPU and process baseline fields"
    import sysmon_core
    set bv_specs to [{baseline: {cpu: {}, processes: []}, expected: no}, {baseline: {cpu: {total: 1, idle: 2}, processes: []}, expected: no}, {baseline: {cpu: {total: 1, idle: 2, iowait: 3}, processes: [{pid: 1}]}, expected: no}, {baseline: {cpu: {total: 1, idle: 2, iowait: 3}, processes: [{pid: "1", cpu_ticks: 0}]}, expected: no}, {baseline: {cpu: {total: 1, idle: 2, iowait: 3}, processes: [{pid: 1, cpu_ticks: "0"}]}, expected: no}, {baseline: {cpu: {total: 1, idle: 2, iowait: 3}, processes: ["nope"]}, expected: no}, {baseline: {cpu: {total: "1", idle: 2, iowait: 3}, processes: []}, expected: no}, {baseline: {cpu: {total: 1, idle: 2, iowait: 3}, processes: [{pid: 1, cpu_ticks: 0}]}, expected: yes}]
    for each bv_spec in bv_specs
        set bv_payload to {version: 1, app: "sysmon", app_version: "0.2.0", saved_at: "", epoch: 0, interval: 1, payload: {capacity: 3, samples: [], baseline: bv_spec.baseline, session: "", started_at: "", stats: {saves: 0, errors: 0, loads: 0, corruptions: 0}}, config: {sort_field: "cpu", sort_desc: yes, page_size: 15}}
        expect sysmon_core.checkpoint_valid(bv_payload) to be bv_spec.expected
    end
end
test "sysmon: malformed baselines are quarantined and minimal valid baselines resume"
    import sysmon_core
    set mq_path to "tests/fixtures/tmp-sysmon-baseline.ckpt"
    if files.exists(mq_path) is yes then
        files.delete(mq_path)
    end
    set mq_history to sysmon_core.initial_history(5)
    set mq_options to {interval: 1, sort_field: "cpu", sort_desc: yes, page_size: 15}
    set mq_payload to sysmon_core.checkpoint_payload(mq_history, mq_options)
    set mq_inner to mq_payload.payload
    set mq_inner.baseline to {cpu: {}, processes: []}
    set mq_payload.payload to mq_inner
    files.write(mq_path, sysmon_core.format_checkpoint(mq_payload))
    set mq_loaded to sysmon_core.read_checkpoint(mq_path)
    expect mq_loaded.ok to be no
    set mq_recovered to sysmon_core.load_or_recover_checkpoint(mq_path, 5)
    expect mq_recovered.ok to be yes
    expect mq_recovered.recovered to be yes
    expect mq_recovered.history.corruptions to be 1
    expect length(mq_recovered.backup) > 0 to be yes
    expect files.exists(mq_recovered.backup) to be yes
    expect files.exists(mq_path) to be no
    files.delete(mq_recovered.backup)
    set mv_path to "tests/fixtures/tmp-sysmon-minimal.ckpt"
    set mv_history to sysmon_core.initial_history(3)
    set mv_history.baseline to {cpu: {total: 10, idle: 5, iowait: 1}, processes: [{pid: 1, cpu_ticks: 2}]}
    set mv_saved to sysmon_core.save_checkpoint(mv_path, mv_history, mq_options)
    expect mv_saved.ok to be yes
    set mv_loaded to sysmon_core.read_checkpoint(mv_path)
    expect mv_loaded.ok to be yes
    expect mv_loaded.history.baseline.cpu.total to be 10
    set mv_view to sysmon_core.collect_view_from(mv_loaded.history, 0, "tests/fixtures/proc")
    expect mv_view.cpu_usage >= 0 to be yes
    expect length(mv_view.history.samples) to be 1
    files.delete(mv_path)
end
