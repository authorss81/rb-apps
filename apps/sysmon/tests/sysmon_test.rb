test "sysmon preflight: module imports resolve through pinned source symlinks"
    expect to_text(path.readlink("modules")) to be "src/modules"
    expect to_text(path.readlink("tests/modules")) to be "../src/modules"
    expect path.same_file("modules/sysmon_core.rb", "src/modules/sysmon_core.rb") to be yes
    expect path.same_file("tests/modules/sysmon_core.rb", "src/modules/sysmon_core.rb") to be yes
    expect files.read("modules/sysmon_core.rb") to be files.read("src/modules/sysmon_core.rb")
    expect files.read("tests/modules/sysmon_core.rb") to be files.read("src/modules/sysmon_core.rb")
end
// Sysmon tests: fixed /proc fixtures for the parsers and collectors,
// deterministic checks for the view and navigation logic.
test "sysmon: split_words trims tabs and drops empty fields"
    import sysmon_core
    set iso_state to ""
    set iso_state_tp to ""
    try
        set iso_state to sysmon_core.unique_temp_path("/tmp/tmp-sysmon-main-state", "t")
        set iso_state_tp to text.slice(iso_state, 5, length(iso_state) - 5)
        set iso_key to iso_state + ".key"
        expect sysmon_core.checkpoint_set_path_overrides(iso_state, iso_key).ok to be yes
        set words to sysmon_core.split_words("  cpu\t1   2\t\t3  ")
        expect words to be ["cpu", "1", "2", "3"]
        expect sysmon_core.split_words("   ") to be []
    finally
        sysmon_core.checkpoint_clear_path_overrides()
        if iso_state_tp is not "" then
            for each tpc2_clean_name in path.list("/tmp")
                set tpc2_delete to no
                if iso_state_tp is not "" and text.starts_with(tpc2_clean_name, iso_state_tp) then
                    set tpc2_delete to yes
                end
                if tpc2_delete is yes then
                    files.delete("/tmp/" + tpc2_clean_name)
                end
            end
        end
    end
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
test "sysmon: parse_process_stat rejects malformed lines instead of inventing a process"
    import sysmon_core
    expect sysmon_core.parse_process_stat("9", "not a stat line") to be nothing
    expect sysmon_core.parse_process_stat("9", "9 (short) S 0 1") to be nothing
    expect sysmon_core.parse_process_stat("9", "10 (wrong-pid) S 0 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20 0") to be nothing
    expect sysmon_core.parse_process_stat("9", "9 (bad-state) ? 0 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20 0") to be nothing
    expect sysmon_core.parse_process_stat("9", "9 (bad-field) S 0 1 2 3 4 5 6 7 8 9 10 x 12 13 14 15 16 17 18 19 20 0") to be nothing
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
    set previous to [{pid: 5, cpu_ticks: 10, starttime: 7}]
    set current to {pid: 5, name: "worker", command: "worker --run", state: "S", ppid: 1, uid: 1000, threads: 2, rss_kb: 100, cpu_ticks: 60, starttime: 7}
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
    set previous to {cpu: before_cpu, cpu_count: 2, memory: {total: 1000, used: 500, used_percent: 50}, processes: [{pid: 3, cpu_ticks: 10, starttime: 7}], time_text: "12:00:00"}
    set current to {cpu: after_cpu, cpu_count: 2, memory: {total: 1000, used: 600, used_percent: 60}, processes: [{pid: 3, name: "three", command: "three", state: "S", ppid: 1, uid: 0, threads: 1, rss_kb: 100, cpu_ticks: 30, starttime: 7}], time_text: "12:00:01"}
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
    expect sysmon_core.sort_processes(processes, "mem", yes)[0].pid to be 3
    expect sysmon_core.sort_processes(processes, "memory", no)[0].pid to be 1
    expect sysmon_core.sort_processes(processes, "rss", yes)[0].pid to be 3
    expect sysmon_core.sort_processes(processes, "command", no)[0].name to be "a"
end
test "sysmon: mem sorting drives the rendered process table"
    import sysmon_core
    set mem_processes to [{pid: 2, name: "ten", command: "ten", state: "S", cpu: 0, mem_percent: 10, rss_kb: 100}, {pid: 3, name: "ninety", command: "ninety", state: "S", cpu: 0, mem_percent: 90, rss_kb: 900}, {pid: 1, name: "fifty", command: "fifty", state: "S", cpu: 0, mem_percent: 50, rss_kb: 500}]
    set mem_view to {cpu_usage: 0, cpu_count: 1, memory: {total: 1000, used: 0, used_percent: 0}, processes: mem_processes, total_processes: 3, time_text: "12:00:00", elapsed_ticks: 0}
    set mem_state to sysmon_core.initial_state(10)
    set mem_state.sort_field to "mem"
    set mem_state.sort_desc to yes
    set mem_screen to sysmon_core.render_screen(mem_view, mem_state)
    expect text.index_of(mem_screen, "ninety") < text.index_of(mem_screen, "fifty") to be yes
    expect text.index_of(mem_screen, "fifty") < text.index_of(mem_screen, "ten") to be yes
    set mem_options to sysmon_core.parse_args(["--sort=mem"])
    expect mem_options.sort_field to be "mem"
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
test "sysmon: render_screen clamps stale selection and offset after a refresh"
    import sysmon_core
    set shrunk_view to {cpu_usage: 0, cpu_count: 1, memory: {total: 1000, used: 0, used_percent: 0}, processes: [{pid: 7, name: "only", command: "only-process", state: "S", cpu: 1, mem_percent: 2, rss_kb: 100}], total_processes: 1, time_text: "12:00:00", elapsed_ticks: 0}
    set shrunk_state to sysmon_core.initial_state(5)
    set shrunk_state.selected to 6
    set shrunk_state.offset to 6
    set shrunk_screen to sysmon_core.render_screen(shrunk_view, shrunk_state)
    expect text.contains(shrunk_screen, "only-process") to be yes
    expect text.contains(shrunk_screen, "Selected 1 of 1") to be yes
    expect text.contains(shrunk_screen, "no processes visible") to be no
    set empty_state to sysmon_core.initial_state(5)
    set empty_state.selected to 8
    set empty_state.offset to 8
    set empty_screen to sysmon_core.render_screen({cpu_usage: 0, cpu_count: 1, memory: {total: 0, used: 0, used_percent: 0}, processes: [], total_processes: 0, time_text: "00:00:00", elapsed_ticks: 0}, empty_state)
    expect text.contains(empty_screen, "Selected 1 of 0") to be yes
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
test "sysmon: fixture snapshot reads CPU, memory and processes deterministically"
    import sysmon_core
    set snapshot to sysmon_core.collect_snapshot_from("tests/fixtures/proc")
    expect snapshot.cpu.total to be 618
    expect snapshot.cpu_count to be 2
    expect snapshot.memory.total to be 1000
    expect snapshot.memory.used to be 600
    expect length(snapshot.processes) to be 1
    expect length(snapshot.time_text) to be 8
    set process to snapshot.processes[0]
    expect process.pid to be 1
    expect process.name to be "init"
    expect process.command to be "/sbin/init --quiet"
    expect process.rss_kb to be 512
end
test "sysmon: fixture process list includes pid 1 only"
    import sysmon_core
    set processes to sysmon_core.list_processes_from("tests/fixtures/proc")
    expect length(processes) to be 1
    expect sysmon_core.find_process(processes, 1) is not nothing to be yes
    expect sysmon_core.find_process(processes, 2) to be nothing
end
test "sysmon: fixture view keeps every percentage in range"
    import sysmon_core
    set history to sysmon_core.initial_history(5)
    set view to sysmon_core.collect_view_from(history, 0, "tests/fixtures/proc")
    expect view.cpu_usage >= 0 to be yes
    expect view.cpu_usage <= 100 to be yes
    expect view.cpu_count to be 2
    expect view.total_processes to be length(view.processes)
    expect view.total_processes to be 1
    for each process in view.processes
        expect process.cpu >= 0 to be yes
        expect process.mem_percent >= 0 to be yes
        expect process.mem_percent <= 100 to be yes
    end
end
test "sysmon: fixture screen render includes deterministic process data"
    import sysmon_core
    set history to sysmon_core.initial_history(5)
    set view to sysmon_core.collect_view_from(history, 0, "tests/fixtures/proc")
    set screen to sysmon_core.render_screen(view, sysmon_core.initial_state(10))
    expect text.contains(screen, "SYSMON") to be yes
    expect text.contains(screen, "CPU") to be yes
    expect text.contains(screen, "MEM") to be yes
    expect text.contains(screen, "COMMAND") to be yes
    expect text.contains(screen, "/sbin/init --quiet") to be yes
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
test "sysmon: parse_process_stat rejects truncated lines and clamps negative fields"
    import sysmon_core
    expect sysmon_core.parse_process_stat("12", "12 (cut") to be nothing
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
    expect snapshot.degraded to be yes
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
    set isom1_state to ""
    set isom1_state_tp to ""
    set path to ""
    set path_tp to ""
    try
        set isom1_state to sysmon_core.unique_temp_path("/tmp/tmp-sysmon-m1-state", "t")
        set isom1_state_tp to text.slice(isom1_state, 5, length(isom1_state) - 5)
        set isom1_key to isom1_state + ".key"
        expect sysmon_core.checkpoint_set_path_overrides(isom1_state, isom1_key).ok to be yes
        set path to sysmon_core.unique_temp_path("/tmp/tmp-sysmon-roundtrip.ckpt", "t")
        set path_tp to text.slice(path, 5, length(path) - 5)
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
    finally
        sysmon_core.checkpoint_clear_path_overrides()
        if isom1_state_tp is not "" or path_tp is not "" then
            for each tpc51_clean_name in path.list("/tmp")
                set tpc51_delete to no
                if isom1_state_tp is not "" and text.starts_with(tpc51_clean_name, isom1_state_tp) then
                    set tpc51_delete to yes
                end
                if path_tp is not "" and text.starts_with(tpc51_clean_name, path_tp) then
                    set tpc51_delete to yes
                end
                if tpc51_delete is yes then
                    files.delete("/tmp/" + tpc51_clean_name)
                end
            end
        end
    end
end
test "sysmon: checkpoint rejects missing, empty, tampered and old states"
    import sysmon_core
    set isom2_state to ""
    set isom2_state_tp to ""
    set empty_path to ""
    set empty_path_tp to ""
    set tampered_path to ""
    set tampered_path_tp to ""
    set old_path to ""
    set old_path_tp to ""
    try
        set isom2_state to sysmon_core.unique_temp_path("/tmp/tmp-sysmon-m2-state", "t")
        set isom2_state_tp to text.slice(isom2_state, 5, length(isom2_state) - 5)
        set isom2_key to isom2_state + ".key"
        expect sysmon_core.checkpoint_set_path_overrides(isom2_state, isom2_key).ok to be yes
        set missing to sysmon_core.read_checkpoint(sysmon_core.unique_temp_path("/tmp/tmp-sysmon-missing", "t"))
        expect missing.ok to be no
        set empty_path to sysmon_core.unique_temp_path("/tmp/tmp-sysmon-empty.ckpt", "t")
        set empty_path_tp to text.slice(empty_path, 5, length(empty_path) - 5)
        files.write(empty_path, "")
        expect sysmon_core.read_checkpoint(empty_path).ok to be no
        files.delete(empty_path)
        set history to sysmon_core.initial_history(3)
        set options to {interval: 1, sort_field: "cpu", sort_desc: yes, page_size: 15}
        set payload to sysmon_core.checkpoint_payload(history, options)
        set tampered_path to sysmon_core.unique_temp_path("/tmp/tmp-sysmon-tampered.ckpt", "t")
        set tampered_path_tp to text.slice(tampered_path, 5, length(tampered_path) - 5)
        files.write(tampered_path, "deadbeef " + json.stringify(payload) + "\n")
        set tampered to sysmon_core.read_checkpoint(tampered_path)
        expect tampered.ok to be no
        expect text.contains(tampered.message, "checksum") to be yes
        files.delete(tampered_path)
        set old_path to sysmon_core.unique_temp_path("/tmp/tmp-sysmon-old.ckpt", "t")
        set old_path_tp to text.slice(old_path, 5, length(old_path) - 5)
        set old to sysmon_core.checkpoint_payload(history, options)
        set old.version to 0
        files.write(old_path, sysmon_core.format_checkpoint(old))
        set rejected to sysmon_core.read_checkpoint(old_path)
        expect rejected.ok to be no
        expect text.contains(rejected.message, "valid sysmon state") to be yes
        files.delete(old_path)
    finally
        sysmon_core.checkpoint_clear_path_overrides()
        if isom2_state_tp is not "" or empty_path_tp is not "" or tampered_path_tp is not "" or old_path_tp is not "" then
            for each tpc52_clean_name in path.list("/tmp")
                set tpc52_delete to no
                if isom2_state_tp is not "" and text.starts_with(tpc52_clean_name, isom2_state_tp) then
                    set tpc52_delete to yes
                end
                if empty_path_tp is not "" and text.starts_with(tpc52_clean_name, empty_path_tp) then
                    set tpc52_delete to yes
                end
                if tampered_path_tp is not "" and text.starts_with(tpc52_clean_name, tampered_path_tp) then
                    set tpc52_delete to yes
                end
                if old_path_tp is not "" and text.starts_with(tpc52_clean_name, old_path_tp) then
                    set tpc52_delete to yes
                end
                if tpc52_delete is yes then
                    files.delete("/tmp/" + tpc52_clean_name)
                end
            end
        end
    end
end
test "sysmon: corrupt checkpoints are quarantined and replaced fresh"
    import sysmon_core
    set isom3_state to ""
    set isom3_state_tp to ""
    set path to ""
    set path_tp to ""
    try
        set isom3_state to sysmon_core.unique_temp_path("/tmp/tmp-sysmon-m3-state", "t")
        set isom3_state_tp to text.slice(isom3_state, 5, length(isom3_state) - 5)
        set isom3_key to isom3_state + ".key"
        expect sysmon_core.checkpoint_set_path_overrides(isom3_state, isom3_key).ok to be yes
        set path to sysmon_core.unique_temp_path("/tmp/tmp-sysmon-corrupt.ckpt", "t")
        set path_tp to text.slice(path, 5, length(path) - 5)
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
    finally
        sysmon_core.checkpoint_clear_path_overrides()
        if isom3_state_tp is not "" or path_tp is not "" then
            for each tpc53_clean_name in path.list("/tmp")
                set tpc53_delete to no
                if isom3_state_tp is not "" and text.starts_with(tpc53_clean_name, isom3_state_tp) then
                    set tpc53_delete to yes
                end
                if path_tp is not "" and text.starts_with(tpc53_clean_name, path_tp) then
                    set tpc53_delete to yes
                end
                if tpc53_delete is yes then
                    files.delete("/tmp/" + tpc53_clean_name)
                end
            end
        end
    end
end
test "sysmon: lock acquisition detects live owners and stale files"
    import sysmon_core
    set path to ""
    set path_tp to ""
    try
        set path to sysmon_core.unique_temp_path("/tmp/tmp-sysmon.lock", "t")
        set path_tp to text.slice(path, 5, length(path) - 5)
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
        set wrong to sysmon_core.release_lock(path, 1, "not-one")
        expect wrong.ok to be no
        set released to sysmon_core.release_lock(path, 1, "one")
        expect released.ok to be yes
        expect files.exists(path) to be no
        expect sysmon_core.acquire_lock("", 1, "one", "tests/fixtures/proc").ok to be no
        files.write(path, "{\"pid\": 424242, \"session\": \"old\"}\n")
        expect sysmon_core.lock_stale(path, "tests/fixtures/proc") to be yes
        set recovered to sysmon_core.acquire_lock(path, 3, "three", "tests/fixtures/proc")
        expect recovered.ok to be yes
        expect recovered.stale to be yes
        expect sysmon_core.release_lock(path, 3, "three").ok to be yes
    finally
        if path_tp is not "" then
            for each tpc54_clean_name in path.list("/tmp")
                set tpc54_delete to no
                if path_tp is not "" and text.starts_with(tpc54_clean_name, path_tp) then
                    set tpc54_delete to yes
                end
                if tpc54_delete is yes then
                    files.delete("/tmp/" + tpc54_clean_name)
                end
            end
        end
    end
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
    set isom4_state to ""
    set isom4_state_tp to ""
    try
        set isom4_state to sysmon_core.unique_temp_path("/tmp/tmp-sysmon-m4-state", "t")
        set isom4_state_tp to text.slice(isom4_state, 5, length(isom4_state) - 5)
        set isom4_key to isom4_state + ".key"
        expect sysmon_core.checkpoint_set_path_overrides(isom4_state, isom4_key).ok to be yes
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
    finally
        sysmon_core.checkpoint_clear_path_overrides()
        if isom4_state_tp is not "" then
            for each tpc58_clean_name in path.list("/tmp")
                set tpc58_delete to no
                if isom4_state_tp is not "" and text.starts_with(tpc58_clean_name, isom4_state_tp) then
                    set tpc58_delete to yes
                end
                if tpc58_delete is yes then
                    files.delete("/tmp/" + tpc58_clean_name)
                end
            end
        end
    end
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
    set isom5_state to ""
    set isom5_state_tp to ""
    set rc_path to ""
    set rc_path_tp to ""
    try
        set isom5_state to sysmon_core.unique_temp_path("/tmp/tmp-sysmon-m5-state", "t")
        set isom5_state_tp to text.slice(isom5_state, 5, length(isom5_state) - 5)
        set isom5_key to isom5_state + ".key"
        expect sysmon_core.checkpoint_set_path_overrides(isom5_state, isom5_key).ok to be yes
        set rc_path to sysmon_core.unique_temp_path("/tmp/tmp-sysmon-reused.ckpt", "t")
        set rc_path_tp to text.slice(rc_path, 5, length(rc_path) - 5)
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
    finally
        sysmon_core.checkpoint_clear_path_overrides()
        if isom5_state_tp is not "" or rc_path_tp is not "" then
            for each tpc61_clean_name in path.list("/tmp")
                set tpc61_delete to no
                if isom5_state_tp is not "" and text.starts_with(tpc61_clean_name, isom5_state_tp) then
                    set tpc61_delete to yes
                end
                if rc_path_tp is not "" and text.starts_with(tpc61_clean_name, rc_path_tp) then
                    set tpc61_delete to yes
                end
                if tpc61_delete is yes then
                    files.delete("/tmp/" + tpc61_clean_name)
                end
            end
        end
    end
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
    set lp_legacy to sysmon_core.load_payload(hash_sha256("{bad") + " {bad")
    expect lp_legacy.ok to be no
    expect text.contains(lp_legacy.message, "legacy") to be yes
    set lp_key to "0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef"
    set lp_bad_frame to sysmon_core.format_checkpoint_body_with_key("{bad", lp_key)
    set lp_bad_json to sysmon_core.decode_checkpoint_line_with_key(lp_bad_frame, yes, lp_key)
    expect lp_bad_json.ok to be no
    expect text.contains(lp_bad_json.message, "not valid JSON") to be yes
    set lp_list_frame to sysmon_core.format_checkpoint_body_with_key("[1,2]", lp_key)
    set lp_list to sysmon_core.decode_checkpoint_line_with_key(lp_list_frame, yes, lp_key)
    expect lp_list.ok to be no
    expect text.contains(lp_list.message, "not an object") to be yes
end
test "sysmon: checkpoint_valid rejects malformed baselines and fields"
    import sysmon_core
    set cv_specs to [{baseline: nothing, samples: [], capacity: 3, expected: yes}, {baseline: {processes: []}, samples: [], capacity: 3, expected: no}, {baseline: {cpu: sysmon_core.zero_cpu()}, samples: [], capacity: 3, expected: no}, {baseline: {cpu: sysmon_core.zero_cpu(), processes: []}, samples: [], capacity: 3, expected: yes}, {baseline: "not a record", samples: [], capacity: 3, expected: no}, {baseline: nothing, samples: "not a list", capacity: 3, expected: no}, {baseline: nothing, samples: [], capacity: "not a number", expected: no}]
    for each cv_spec in cv_specs
        set cv_payload to {version: 1, app: "sysmon", app_version: "0.2.0", saved_at: "", epoch: 0, generation: 1, nonce: "0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef", interval: 1, payload: {capacity: cv_spec.capacity, samples: cv_spec.samples, baseline: cv_spec.baseline, session: "", started_at: "", stats: {saves: 0, errors: 0, loads: 0, corruptions: 0}}, config: {sort_field: "cpu", sort_desc: yes, page_size: 15}}
        expect sysmon_core.checkpoint_valid(cv_payload) to be cv_spec.expected
    end
end
test "sysmon: corrupt locks are read and refused safely"
    import sysmon_core
    set cl_path to ""
    set cl_path_tp to ""
    try
        set cl_path to sysmon_core.unique_temp_path("/tmp/tmp-sysmon-corrupt.lock", "t")
        set cl_path_tp to text.slice(cl_path, 5, length(cl_path) - 5)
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
        expect cl_acquired.ok to be no
        expect text.contains(cl_acquired.message, "invalid lock") to be yes
        expect files.exists(cl_path) to be yes
        files.delete(cl_path)
        set cl_retry to sysmon_core.acquire_lock(cl_path, 7, "seven", "tests/fixtures/proc")
        expect cl_retry.ok to be yes
        expect cl_retry.acquired to be yes
        expect sysmon_core.release_lock(cl_path, 7, "seven").ok to be yes
    finally
        if cl_path_tp is not "" then
            for each tpc65_clean_name in path.list("/tmp")
                set tpc65_delete to no
                if cl_path_tp is not "" and text.starts_with(tpc65_clean_name, cl_path_tp) then
                    set tpc65_delete to yes
                end
                if tpc65_delete is yes then
                    files.delete("/tmp/" + tpc65_clean_name)
                end
            end
        end
    end
end
test "sysmon: quarantine ignores empty and missing paths"
    import sysmon_core
    expect sysmon_core.quarantine_checkpoint(nothing) to be ""
    expect sysmon_core.quarantine_checkpoint("") to be ""
    expect sysmon_core.quarantine_checkpoint(sysmon_core.unique_temp_path("/tmp/tmp-no-such-quarantine", "t")) to be ""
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
    expect ps_previous.degraded to be yes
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
    set mr_path to ""
    set mr_path_tp to ""
    try
        set mr_path to sysmon_core.unique_temp_path("/tmp/tmp-sysmon-reset.ckpt", "t")
        set mr_path_tp to text.slice(mr_path, 5, length(mr_path) - 5)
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
        expect mr_unlocked.ok to be no
        expect mr_unlocked.deleted to be no
        expect files.exists(mr_path) to be yes
        expect files.read(mr_path) to be "unlocked\n"
        files.delete(mr_path)
    finally
        if mr_path_tp is not "" then
            for each tpc74_clean_name in path.list("/tmp")
                set tpc74_delete to no
                if mr_path_tp is not "" and text.starts_with(tpc74_clean_name, mr_path_tp) then
                    set tpc74_delete to yes
                end
                if tpc74_delete is yes then
                    files.delete("/tmp/" + tpc74_clean_name)
                end
            end
        end
    end
end
test "sysmon: checkpoint_valid requires numeric CPU and process baseline fields"
    import sysmon_core
    set bv_specs to [{baseline: {cpu: {}, processes: []}, expected: no}, {baseline: {cpu: {total: 1, idle: 2}, processes: []}, expected: no}, {baseline: {cpu: {total: 1, idle: 2, iowait: 3}, processes: [{pid: 1}]}, expected: no}, {baseline: {cpu: {total: 1, idle: 2, iowait: 3}, processes: [{pid: "1", cpu_ticks: 0}]}, expected: no}, {baseline: {cpu: {total: 1, idle: 2, iowait: 3}, processes: [{pid: 1, cpu_ticks: "0"}]}, expected: no}, {baseline: {cpu: {total: 1, idle: 2, iowait: 3}, processes: ["nope"]}, expected: no}, {baseline: {cpu: {total: "1", idle: 2, iowait: 3}, processes: []}, expected: no}, {baseline: {cpu: {total: 1, idle: 2, iowait: 3}, processes: [{pid: 1, cpu_ticks: 0}]}, expected: no}, {baseline: {cpu: {total: 1, idle: 2, iowait: 3}, processes: [{pid: 1, cpu_ticks: 0, starttime: 1}]}, expected: yes}]
    for each bv_spec in bv_specs
        set bv_payload to {version: 1, app: "sysmon", app_version: "0.2.0", saved_at: "", epoch: 0, generation: 1, nonce: "0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef", interval: 1, payload: {capacity: 3, samples: [], baseline: bv_spec.baseline, session: "", started_at: "", stats: {saves: 0, errors: 0, loads: 0, corruptions: 0}}, config: {sort_field: "cpu", sort_desc: yes, page_size: 15}}
        expect sysmon_core.checkpoint_valid(bv_payload) to be bv_spec.expected
    end
end
test "sysmon: malformed baselines are quarantined and minimal valid baselines resume"
    import sysmon_core
    set isom6_state to ""
    set isom6_state_tp to ""
    set mq_path to ""
    set mq_path_tp to ""
    set mv_path to ""
    set mv_path_tp to ""
    try
        set isom6_state to sysmon_core.unique_temp_path("/tmp/tmp-sysmon-m6-state", "t")
        set isom6_state_tp to text.slice(isom6_state, 5, length(isom6_state) - 5)
        set isom6_key to isom6_state + ".key"
        expect sysmon_core.checkpoint_set_path_overrides(isom6_state, isom6_key).ok to be yes
        set mq_path to sysmon_core.unique_temp_path("/tmp/tmp-sysmon-baseline.ckpt", "t")
        set mq_path_tp to text.slice(mq_path, 5, length(mq_path) - 5)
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
        set mv_path to sysmon_core.unique_temp_path("/tmp/tmp-sysmon-minimal.ckpt", "t")
        set mv_path_tp to text.slice(mv_path, 5, length(mv_path) - 5)
        set mv_history to sysmon_core.initial_history(3)
        set mv_history.baseline to {cpu: {total: 10, idle: 5, iowait: 1}, processes: [{pid: 1, cpu_ticks: 2, starttime: 7}]}
        set mv_saved to sysmon_core.save_checkpoint(mv_path, mv_history, mq_options)
        expect mv_saved.ok to be yes
        set mv_loaded to sysmon_core.read_checkpoint(mv_path)
        expect mv_loaded.ok to be yes
        expect mv_loaded.history.baseline.cpu.total to be 10
        set mv_view to sysmon_core.collect_view_from(mv_loaded.history, 0, "tests/fixtures/proc")
        expect mv_view.cpu_usage >= 0 to be yes
        expect length(mv_view.history.samples) to be 1
        files.delete(mv_path)
    finally
        sysmon_core.checkpoint_clear_path_overrides()
        if isom6_state_tp is not "" or mq_path_tp is not "" or mv_path_tp is not "" then
            for each tpc76_clean_name in path.list("/tmp")
                set tpc76_delete to no
                if isom6_state_tp is not "" and text.starts_with(tpc76_clean_name, isom6_state_tp) then
                    set tpc76_delete to yes
                end
                if mq_path_tp is not "" and text.starts_with(tpc76_clean_name, mq_path_tp) then
                    set tpc76_delete to yes
                end
                if mv_path_tp is not "" and text.starts_with(tpc76_clean_name, mv_path_tp) then
                    set tpc76_delete to yes
                end
                if tpc76_delete is yes then
                    files.delete("/tmp/" + tpc76_clean_name)
                end
            end
        end
    end
end
// ---- Slice 2 hardening: proc selection, load/uptime, swap and persistence ----
test "sysmon: parse_cpu_lines selects the aggregate and counts only core lines"
    import sysmon_core
    set pcl_lines to ["intr 0", "cpu0 1 2 3 4", "cpu  100 20 30 400 50 5 6 7 8 9", "cpufreq 9", "cpu1 0 0 0 1"]
    set parsed to sysmon_core.parse_cpu_lines(pcl_lines)
    expect parsed.cpu.name to be "cpu"
    expect parsed.cpu.total to be 618
    expect parsed.cpu_count to be 2
    expect sysmon_core.count_cpus(["cpu", "cpu0", "cpufreq 1", "cpu12 1", "cpuX 1"]) to be 2
    set fallback to sysmon_core.parse_cpu_lines(["cpu0 5 0 0 0"])
    expect fallback.cpu.name to be "cpu0"
    expect fallback.cpu.total to be 5
    expect fallback.cpu_count to be 1
    expect fallback.aggregate_missing to be yes
    set fallback_many to sysmon_core.parse_cpu_lines(["cpu0 5 0 0 0", "cpu1 7 0 0 0"])
    expect fallback_many.cpu.name to be "cpu0"
    expect fallback_many.cpu.total to be 5
    expect fallback_many.cpu_count to be 1
    expect fallback_many.aggregate_missing to be yes
    set empty to sysmon_core.parse_cpu_lines([])
    expect empty.cpu.total to be 0
    expect empty.cpu_count to be 1
    expect sysmon_core.select_cpu_line(["intr 0", "cpu1 1 2 3 4"]) to be "cpu1 1 2 3 4"
    expect sysmon_core.select_cpu_line(["intr 0"]) to be ""
    expect sysmon_core.select_cpu_line(["cpufreq 9"]) to be ""
    set no_cpu to sysmon_core.parse_cpu_lines(["cpufreq 9"])
    expect no_cpu.cpu.name to be "cpu"
    expect no_cpu.cpu.total to be 0
    expect no_cpu.cpu_count to be 1
end
test "sysmon: parse_meminfo reports cache and swap pressure"
    import sysmon_core
    set text to "MemTotal: 1000 kB\nMemFree: 200 kB\nMemAvailable: 400 kB\nBuffers: 50 kB\nCached: 100 kB\nSReclaimable: 30 kB\nShmem: 10 kB\nSwapTotal: 500 kB\nSwapFree: 300 kB\n"
    set memory to sysmon_core.parse_meminfo(text)
    expect memory.cache to be 170
    expect memory.swap_used to be 200
    expect memory.swap_percent to be 40
    expect memory.used to be 600
    expect memory.used_percent to be 60
    set over to sysmon_core.parse_meminfo("MemTotal: 100 kB\nMemFree: 50 kB\nMemAvailable: 200 kB\n")
    expect over.used to be 0
    expect over.used_percent to be 0
    expect over.available_percent to be 100
    set no_swap to sysmon_core.parse_meminfo("MemTotal: 100 kB\nMemFree: 10 kB\n")
    expect no_swap.swap_total to be 0
    expect no_swap.swap_percent to be 0
    expect sysmon_core.parse_meminfo("Cached: -40 kB\nShmem: 20 kB\n").cache to be 0
end
test "sysmon: parse_loadavg and parse_uptime handle real and malformed docs"
    import sysmon_core
    set load to sysmon_core.parse_loadavg("0.42 0.31 0.20 2/345 12345")
    expect load.one to be 0.42
    expect load.five to be 0.31
    expect load.fifteen to be 0.20
    expect load.running to be 2
    expect load.total_tasks to be 345
    expect load.last_pid to be 12345
    set malformed to sysmon_core.parse_loadavg("x y z a/b c")
    expect malformed.one to be 0
    expect malformed.running to be 0
    expect malformed.total_tasks to be 0
    expect sysmon_core.parse_loadavg("").last_pid to be 0
    set uptime to sysmon_core.parse_uptime("90061.70 987.65")
    expect uptime.seconds to be 90061.7
    expect uptime.days to be 1
    expect uptime.hours to be 1
    expect uptime.minutes to be 1
    expect uptime.text to be "1d 1h 1m"
    expect sysmon_core.parse_uptime("3661 1").text to be "1h 1m"
    expect sysmon_core.parse_uptime("61 1").text to be "1m 1s"
    expect sysmon_core.parse_uptime("5 1").text to be "5s"
    expect sysmon_core.parse_uptime("-10 1").seconds to be 0
    expect sysmon_core.format_duration(-1) to be "0s"
end
test "sysmon: fixture snapshots expose load and uptime without extra warnings"
    import sysmon_core
    set snapshot to sysmon_core.collect_snapshot_from("tests/fixtures/proc")
    expect snapshot.load.one to be 0.42
    expect snapshot.load.five to be 0.31
    expect snapshot.load.fifteen to be 0.20
    expect snapshot.load.running to be 2
    expect snapshot.load.total_tasks to be 345
    expect snapshot.load.last_pid to be 12345
    expect snapshot.uptime.seconds to be 90061.7
    expect snapshot.uptime.text to be "1d 1h 1m"
    expect snapshot.degraded to be yes
    set missing to sysmon_core.collect_snapshot_from("tests/fixtures/does-not-exist")
    expect missing.load.one to be 0
    expect missing.uptime.seconds to be 0
    expect missing.uptime.text to be "0s"
end
test "sysmon: missing loadavg and uptime both degrade the snapshot"
    import sysmon_core
    set snapshot to sysmon_core.collect_snapshot_from("tests/fixtures/proc-no-load")
    expect snapshot.degraded to be yes
    set joined to text.join(snapshot.errors, "; ")
    expect text.contains(joined, "loadavg unavailable") to be yes
    expect text.contains(joined, "uptime unavailable") to be yes
    expect snapshot.load.one to be 0
    expect snapshot.uptime.seconds to be 0
    expect sysmon_core.collect_snapshot_from("tests/fixtures/proc").degraded to be yes
end
test "sysmon: load, uptime and swap render without breaking minimal views"
    import sysmon_core
    set view to {cpu_usage: 12.5, cpu_count: 2, memory: {total: 1000, used: 400, used_percent: 40, swap_total: 500, swap_used: 200, swap_percent: 40}, load: {one: 0.42, five: 0.31, fifteen: 0.2, running: 2, total_tasks: 345, last_pid: 1}, uptime: {seconds: 90061, days: 1, hours: 1, minutes: 1, text: "1d 1h 1m"}, processes: [], total_processes: 0, time_text: "12:00:00"}
    set state to sysmon_core.initial_state(10)
    set state.color to no
    set screen to sysmon_core.render_screen(view, state)
    expect text.contains(screen, "LOAD") to be yes
    expect text.contains(screen, "0.42") to be yes
    expect text.contains(screen, "1d 1h 1m") to be yes
    expect text.contains(screen, "SWAP") to be yes
    expect text.contains(screen, "40%") to be yes
    set minimal to {cpu_usage: 0, cpu_count: 1, processes: [], total_processes: 0, time_text: "00:00:00"}
    set minimal_screen to sysmon_core.render_screen(minimal, sysmon_core.initial_state(5))
    expect text.contains(minimal_screen, "LOAD") to be yes
    expect text.contains(minimal_screen, "no processes visible") to be yes
    set partial_row to sysmon_core.process_row({}, no)
    expect length(partial_row) to be 78
end
test "sysmon: sorting, sparklines and history values tolerate malformed input"
    import sysmon_core
    expect sysmon_core.sort_processes("not a list", "cpu", no) to be []
    set partial to sysmon_core.sort_processes([{pid: 2}, {pid: 1}], "missing", no)
    expect length(partial) to be 2
    expect length(sysmon_core.sparkline_values(["bogus", {value: 100}], 2)) to be 2
    expect sysmon_core.sparkline_values(["bogus", {value: 100}], 2) to be ".@"
    expect sysmon_core.sparkline_values(nothing, 3) to be "   "
    expect sysmon_core.history_values("not a list", "cpu") to be []
    expect length(sysmon_core.append_sample([1], 2, "bogus")) to be 2
    expect length(sysmon_core.append_sample([1], 2, -5)) to be 1
end
test "sysmon: sample and checkpoint validation rejects malformed history entries"
    import sysmon_core
    set isom7_state to ""
    set isom7_state_tp to ""
    set path to ""
    set path_tp to ""
    set cap_path to ""
    set cap_path_tp to ""
    try
        set isom7_state to sysmon_core.unique_temp_path("/tmp/tmp-sysmon-m7-state", "t")
        set isom7_state_tp to text.slice(isom7_state, 5, length(isom7_state) - 5)
        set isom7_key to isom7_state + ".key"
        expect sysmon_core.checkpoint_set_path_overrides(isom7_state, isom7_key).ok to be yes
        set good to {epoch: 1, time_text: "12:00:00", cpu_usage: 1, mem_percent: 2, used: 3, total: 4, processes: 5, degraded: no}
        expect sysmon_core.sample_valid(good) to be yes
        expect sysmon_core.sample_valid({cpu_usage: 1}) to be no
        expect sysmon_core.sample_valid("nope") to be no
        set bad_degraded to good
        set bad_degraded.degraded to "maybe"
        expect sysmon_core.sample_valid(bad_degraded) to be no
        set path to sysmon_core.unique_temp_path("/tmp/tmp-sysmon-bad-sample.ckpt", "t")
        set path_tp to text.slice(path, 5, length(path) - 5)
        if files.exists(path) is yes then
            files.delete(path)
        end
        set history to sysmon_core.initial_history(3)
        set options to {interval: 1, sort_field: "cpu", sort_desc: yes, page_size: 15}
        set payload to sysmon_core.checkpoint_payload(history, options)
        set inner to payload.payload
        set inner.samples to [{epoch: 1, time_text: "12:00:00", cpu_usage: 1, mem_percent: 2, used: 3, total: 4}]
        set payload.payload to inner
        files.write(path, sysmon_core.format_checkpoint(payload))
        set rejected to sysmon_core.read_checkpoint(path)
        expect rejected.ok to be no
        set recovered to sysmon_core.load_or_recover_checkpoint(path, 3)
        expect recovered.recovered to be yes
        expect recovered.history.corruptions to be 1
        expect files.exists(recovered.backup) to be yes
        files.delete(recovered.backup)
        set cap_path to sysmon_core.unique_temp_path("/tmp/tmp-sysmon-bad-capacity.ckpt", "t")
        set cap_path_tp to text.slice(cap_path, 5, length(cap_path) - 5)
        set cap_payload to sysmon_core.checkpoint_payload(history, options)
        set cap_inner to cap_payload.payload
        set cap_inner.capacity to 100000
        set cap_payload.payload to cap_inner
        files.write(cap_path, sysmon_core.format_checkpoint(cap_payload))
        expect sysmon_core.read_checkpoint(cap_path).ok to be no
        files.delete(cap_path)
        set frac_payload to sysmon_core.checkpoint_payload(history, options)
        set frac_inner to frac_payload.payload
        set frac_inner.capacity to 3.5
        set frac_payload.payload to frac_inner
        files.write(cap_path, sysmon_core.format_checkpoint(frac_payload))
        expect sysmon_core.read_checkpoint(cap_path).ok to be no
        files.delete(cap_path)
        set cfg_payload to sysmon_core.checkpoint_payload(history, options)
        set cfg to cfg_payload.config
        set cfg.sort_desc to "maybe"
        set cfg_payload.config to cfg
        files.write(cap_path, sysmon_core.format_checkpoint(cfg_payload))
        expect sysmon_core.read_checkpoint(cap_path).ok to be no
        files.delete(cap_path)
    finally
        sysmon_core.checkpoint_clear_path_overrides()
        if isom7_state_tp is not "" or path_tp is not "" or cap_path_tp is not "" then
            for each tpc84_clean_name in path.list("/tmp")
                set tpc84_delete to no
                if isom7_state_tp is not "" and text.starts_with(tpc84_clean_name, isom7_state_tp) then
                    set tpc84_delete to yes
                end
                if path_tp is not "" and text.starts_with(tpc84_clean_name, path_tp) then
                    set tpc84_delete to yes
                end
                if cap_path_tp is not "" and text.starts_with(tpc84_clean_name, cap_path_tp) then
                    set tpc84_delete to yes
                end
                if tpc84_delete is yes then
                    files.delete("/tmp/" + tpc84_clean_name)
                end
            end
        end
    end
end
test "sysmon: checkpoints reject trailing data but allow blank lines"
    import sysmon_core
    set isom8_state to ""
    set isom8_state_tp to ""
    set path to ""
    set path_tp to ""
    try
        set isom8_state to sysmon_core.unique_temp_path("/tmp/tmp-sysmon-m8-state", "t")
        set isom8_state_tp to text.slice(isom8_state, 5, length(isom8_state) - 5)
        set isom8_key to isom8_state + ".key"
        expect sysmon_core.checkpoint_set_path_overrides(isom8_state, isom8_key).ok to be yes
        set path to sysmon_core.unique_temp_path("/tmp/tmp-sysmon-trailing.ckpt", "t")
        set path_tp to text.slice(path, 5, length(path) - 5)
        if files.exists(path) is yes then
            files.delete(path)
        end
        set history to sysmon_core.initial_history(3)
        set options to {interval: 1, sort_field: "cpu", sort_desc: yes, page_size: 15}
        set saved to sysmon_core.save_checkpoint(path, history, options)
        expect saved.ok to be yes
        files.append(path, "\n")
        expect sysmon_core.read_checkpoint(path).ok to be yes
        files.append(path, "junk\n")
        set rejected to sysmon_core.read_checkpoint(path)
        expect rejected.ok to be no
        expect text.contains(rejected.message, "trailing data") to be yes
        files.delete(path)
    finally
        sysmon_core.checkpoint_clear_path_overrides()
        if isom8_state_tp is not "" or path_tp is not "" then
            for each tpc85_clean_name in path.list("/tmp")
                set tpc85_delete to no
                if isom8_state_tp is not "" and text.starts_with(tpc85_clean_name, isom8_state_tp) then
                    set tpc85_delete to yes
                end
                if path_tp is not "" and text.starts_with(tpc85_clean_name, path_tp) then
                    set tpc85_delete to yes
                end
                if tpc85_delete is yes then
                    files.delete("/tmp/" + tpc85_clean_name)
                end
            end
        end
    end
end
test "sysmon: failed publication removes the real staged temporary file"
    import sysmon_core
    set isom9_state to ""
    set isom9_state_tp to ""
    set aw_base to ""
    set aw_base_tp to ""
    try
        set isom9_state to sysmon_core.unique_temp_path("/tmp/tmp-sysmon-m9-state", "t")
        set isom9_state_tp to text.slice(isom9_state, 5, length(isom9_state) - 5)
        set isom9_key to isom9_state + ".key"
        expect sysmon_core.checkpoint_set_path_overrides(isom9_state, isom9_key).ok to be yes
        set aw_base to sysmon_core.unique_temp_path("/tmp/tmp-sysmon-atomic-stage.ckpt", "t")
        set aw_base_tp to text.slice(aw_base, 5, length(aw_base) - 5)
        set aw_stage to sysmon_core.stage_exclusive_file(aw_base, "staged payload\n", "tmp")
        expect aw_stage.ok to be yes
        expect text.starts_with(aw_stage.path, aw_base + ".tmp.") to be yes
        expect files.exists(aw_stage.path) to be yes
        set aw_gen to sysmon_core.checkpoint_next_generation()
        expect aw_gen >= 1 to be yes
        set aw_target to "tests/fixtures/proc"
        set aw_before to sysmon_core.checkpoint_state_read()
        set aw_before_entry to sysmon_core.checkpoint_state_find(aw_before, aw_target)
        set aw_publish to sysmon_core.publish_staged_file_with_generation(aw_stage.path, aw_target, aw_gen, no)
        expect aw_publish.ok to be no
        expect files.exists(aw_stage.path) to be no
        set aw_after_entry to sysmon_core.checkpoint_state_find(sysmon_core.checkpoint_state_read(), aw_target)
        if aw_before_entry is nothing then
            expect aw_after_entry is nothing to be yes
        else
            expect aw_after_entry.generation to be aw_before_entry.generation
        end
    finally
        sysmon_core.checkpoint_clear_path_overrides()
        if isom9_state_tp is not "" or aw_base_tp is not "" then
            for each tpc86_clean_name in path.list("/tmp")
                set tpc86_delete to no
                if isom9_state_tp is not "" and text.starts_with(tpc86_clean_name, isom9_state_tp) then
                    set tpc86_delete to yes
                end
                if aw_base_tp is not "" and text.starts_with(tpc86_clean_name, aw_base_tp) then
                    set tpc86_delete to yes
                end
                if tpc86_delete is yes then
                    files.delete("/tmp/" + tpc86_clean_name)
                end
            end
        end
    end
end
test "sysmon: replay-state write failure does not publish a checkpoint or leak staging files"
    import sysmon_core
    set isom10_state to ""
    set isom10_state_tp to ""
    set rs_path to ""
    set rs_path_tp to ""
    try
        set isom10_state to sysmon_core.unique_temp_path("/tmp/tmp-sysmon-m10-state", "t")
        set isom10_state_tp to text.slice(isom10_state, 5, length(isom10_state) - 5)
        set isom10_key to isom10_state + ".key"
        expect sysmon_core.checkpoint_set_path_overrides(isom10_state, isom10_key).ok to be yes
        set rs_path to sysmon_core.unique_temp_path("/tmp/tmp-sysmon-statefail.ckpt", "t")
        set rs_path_tp to text.slice(rs_path, 5, length(rs_path) - 5)
        set rs_prefix to text.slice(rs_path, 5, length(rs_path) - 5)
        for each rs_name in path.list("/tmp")
            if text.starts_with(rs_name, rs_prefix) then
                files.delete("/tmp/" + rs_name)
            end
        end
        set rs_history to sysmon_core.initial_history(3)
        set rs_options to {interval: 1, sort_field: "cpu", sort_desc: yes, page_size: 15}
        set rs_payload to sysmon_core.checkpoint_payload(rs_history, rs_options)
        set rs_text to sysmon_core.format_checkpoint(rs_payload)
        expect rs_text is not "" to be yes
        set rs_lock to sysmon_core.checkpoint_state_lock_acquire()
        expect rs_lock.ok to be yes
        set rs_written to sysmon_core.write_checkpoint(rs_path, rs_payload)
        sysmon_core.checkpoint_state_lock_release(rs_lock.path)
        expect rs_written.ok to be no
        expect files.exists(rs_path) to be no
        for each rs_name in path.list("/tmp")
            expect text.starts_with(rs_name, rs_prefix) to be no
        end
    finally
        sysmon_core.checkpoint_clear_path_overrides()
        if isom10_state_tp is not "" or rs_path_tp is not "" then
            for each tpc87_clean_name in path.list("/tmp")
                set tpc87_delete to no
                if isom10_state_tp is not "" and text.starts_with(tpc87_clean_name, isom10_state_tp) then
                    set tpc87_delete to yes
                end
                if rs_path_tp is not "" and text.starts_with(tpc87_clean_name, rs_path_tp) then
                    set tpc87_delete to yes
                end
                if tpc87_delete is yes then
                    files.delete("/tmp/" + tpc87_clean_name)
                end
            end
        end
    end
end
test "sysmon: CLI format aliases, sort synonyms and lock conflicts"
    import sysmon_core
    set json to sysmon_core.parse_args(["--format=json", "--sort=memory"])
    expect json.format to be "json"
    expect json.json to be yes
    expect json.once to be yes
    expect json.sort_field to be "mem"
    set text_mode to sysmon_core.parse_args(["--format", "text", "--sort", "command"])
    expect text_mode.format to be "text"
    expect text_mode.once to be yes
    expect text_mode.sort_field to be "name"
    set text_equal to sysmon_core.parse_args(["--format=text"])
    expect text_equal.format to be "text"
    expect text_equal.once to be yes
    expect sysmon_core.parse_args([]).once to be no
    expect sysmon_core.parse_args(["--sort=rss"]).sort_field to be "mem"
    set bad_format to sysmon_core.parse_args(["--format=xml"])
    expect bad_format.format to be "text"
    expect text.contains(text.join(bad_format.errors, "; "), "invalid --format") to be yes
    set conflict to sysmon_core.parse_args(["--history", "same.ckpt", "--lock", "same.ckpt"])
    expect text.contains(text.join(conflict.errors, "; "), "--lock must differ") to be yes
    set empty_lock to sysmon_core.parse_args(["--lock="])
    expect empty_lock.lock_path is nothing to be yes
    expect text.contains(text.join(empty_lock.errors, "; "), "--lock must not be empty") to be yes
    set missing_format to sysmon_core.parse_args(["--format"])
    expect text.contains(text.join(missing_format.errors, "; "), "missing value for --format") to be yes
end
test "sysmon: default one-shot text output carries no ANSI clear bytes"
    import sysmon_core
    set view to sysmon_core.collect_view_from(sysmon_core.initial_history(5), 0, "tests/fixtures/proc")
    set options to sysmon_core.parse_args(["--once"])
    expect options.once to be yes
    set output to sysmon_core.render_once_text(view, options)
    expect text.contains(output, "SYSMON") to be yes
    expect text.contains(output, bytes.text([27])) to be no
    set no_color_options to sysmon_core.parse_args(["--once", "--no-color"])
    expect text.contains(sysmon_core.render_once_text(view, no_color_options), bytes.text([27])) to be no
end
// ---- Review fixes: capacity overrides, TUI save warnings, numeric PIDs and path identity ----
test "sysmon: --capacity overrides a persisted checkpoint window"
    import sysmon_core
    set isom11_state to ""
    set isom11_state_tp to ""
    set oc_path to ""
    set oc_path_tp to ""
    try
        set isom11_state to sysmon_core.unique_temp_path("/tmp/tmp-sysmon-m11-state", "t")
        set isom11_state_tp to text.slice(isom11_state, 5, length(isom11_state) - 5)
        set isom11_key to isom11_state + ".key"
        expect sysmon_core.checkpoint_set_path_overrides(isom11_state, isom11_key).ok to be yes
        set oc_path to sysmon_core.unique_temp_path("/tmp/tmp-sysmon-capacity.ckpt", "t")
        set oc_path_tp to text.slice(oc_path, 5, length(oc_path) - 5)
        if files.exists(oc_path) is yes then
            files.delete(oc_path)
        end
        set oc_history to sysmon_core.initial_history(60)
        set oc_samples to []
        for each oc_i from 0 to 9
            set oc_samples to push(oc_samples, {epoch: oc_i, time_text: "12:00:00", cpu_usage: oc_i, mem_percent: 40, used: 400, total: 1000, processes: 1, degraded: no})
        end
        set oc_history.samples to oc_samples
        set oc_options to {interval: 0, sort_field: "cpu", sort_desc: yes, page_size: 15}
        set oc_saved to sysmon_core.save_checkpoint(oc_path, oc_history, oc_options)
        expect oc_saved.ok to be yes
        set oc_explicit to sysmon_core.parse_args(["--history", oc_path, "--capacity", "7"])
        expect oc_explicit.capacity_explicit to be yes
        set oc_loaded_explicit to sysmon_core.open_history(oc_explicit)
        expect oc_loaded_explicit.history.capacity to be 7
        expect length(oc_loaded_explicit.history.samples) <= 7 to be yes
        set oc_default to sysmon_core.parse_args(["--history", oc_path])
        expect oc_default.capacity_explicit to be no
        set oc_loaded_default to sysmon_core.open_history(oc_default)
        expect oc_loaded_default.history.capacity to be 60
        expect length(oc_loaded_default.history.samples) to be 10
        files.delete(oc_path)
    finally
        sysmon_core.checkpoint_clear_path_overrides()
        if isom11_state_tp is not "" or oc_path_tp is not "" then
            for each tpc90_clean_name in path.list("/tmp")
                set tpc90_delete to no
                if isom11_state_tp is not "" and text.starts_with(tpc90_clean_name, isom11_state_tp) then
                    set tpc90_delete to yes
                end
                if oc_path_tp is not "" and text.starts_with(tpc90_clean_name, oc_path_tp) then
                    set tpc90_delete to yes
                end
                if tpc90_delete is yes then
                    files.delete("/tmp/" + tpc90_clean_name)
                end
            end
        end
    end
end
test "sysmon: TUI exit surfaces checkpoint save failures"
    import sysmon_core
    set isom20_state to ""
    set isom20_state_tp to ""
    try
        set isom20_state to sysmon_core.unique_temp_path("/tmp/tmp-sysmon-m20-state", "t")
        set isom20_state_tp to text.slice(isom20_state, 5, length(isom20_state) - 5)
        set isom20_key to isom20_state + ".key"
        expect sysmon_core.checkpoint_set_path_overrides(isom20_state, isom20_key).ok to be yes
        set pf_view to sysmon_core.collect_view_from(sysmon_core.initial_history(3), 0, "tests/fixtures/proc")
        set pf_options to sysmon_core.parse_args(["--history", "tests/fixtures/no-such-dir/state.ckpt"])
        set pf_persisted to sysmon_core.persist_view(pf_options, pf_view)
        expect pf_persisted.degraded to be yes
        expect pf_persisted.save_ok to be no
        set pf_joined to text.join(pf_persisted.errors, "; ")
        expect text.contains(pf_joined, "cannot write checkpoint") to be yes
        set pf_warning to sysmon_core.persist_warning(pf_persisted)
        expect text.contains(pf_warning, "cannot write checkpoint") to be yes
        set pf_ok_options to sysmon_core.parse_args(["--no-history"])
        set pf_ok_view to sysmon_core.persist_view(pf_ok_options, pf_view)
        expect pf_ok_view.save_ok to be yes
        expect sysmon_core.persist_warning(pf_ok_view) to be ""
    finally
        sysmon_core.checkpoint_clear_path_overrides()
        if isom20_state_tp is not "" then
            for each tpc91_clean_name in path.list("/tmp")
                set tpc91_delete to no
                if isom20_state_tp is not "" and text.starts_with(tpc91_clean_name, isom20_state_tp) then
                    set tpc91_delete to yes
                end
                if tpc91_delete is yes then
                    files.delete("/tmp/" + tpc91_clean_name)
                end
            end
        end
    end
end
test "sysmon: read_process_from accepts numeric and text pids"
    import sysmon_core
    set rp_numeric to sysmon_core.read_process_from("tests/fixtures/proc", 1)
    expect rp_numeric.pid to be 1
    expect rp_numeric.name to be "init"
    set rp_text to sysmon_core.read_process_from("tests/fixtures/proc", "1")
    expect rp_text.pid to be 1
    expect rp_text.name to be "init"
end
test "sysmon: lock and history paths collide after normalization"
    import sysmon_core
    set lc_dot to sysmon_core.parse_args(["--history", "state.ckpt", "--lock", "./state.ckpt"])
    expect text.contains(text.join(lc_dot.errors, "; "), "--lock must differ") to be yes
    set lc_parent to sysmon_core.parse_args(["--history", "sub/../state.ckpt", "--lock", "state.ckpt"])
    expect text.contains(text.join(lc_parent.errors, "; "), "parent traversal") to be yes
    expect lc_parent.history is nothing to be yes
    set lc_reverse to sysmon_core.parse_args(["--history", "state.ckpt", "--lock", "sub/../state.ckpt"])
    expect text.contains(text.join(lc_reverse.errors, "; "), "parent traversal") to be yes
    expect lc_reverse.lock_path is nothing to be yes
    set lc_distinct to sysmon_core.parse_args(["--history", "state.ckpt", "--lock", "state.lock"])
    expect text.contains(text.join(lc_distinct.errors, "; "), "--lock must differ") to be no
    expect length(lc_distinct.errors) to be 0
end
// ---- Slice 2 hardening: checkpoint backups, schema depth, filters and limits ----
test "sysmon: checkpoints keep a backup and recover it after primary corruption"
    import sysmon_core
    set isom12_state to ""
    set isom12_state_tp to ""
    set bk_path to ""
    set bk_path_tp to ""
    try
        set isom12_state to sysmon_core.unique_temp_path("/tmp/tmp-sysmon-m12-state", "t")
        set isom12_state_tp to text.slice(isom12_state, 5, length(isom12_state) - 5)
        set isom12_key to isom12_state + ".key"
        expect sysmon_core.checkpoint_set_path_overrides(isom12_state, isom12_key).ok to be yes
        set bk_path to sysmon_core.unique_temp_path("/tmp/tmp-sysmon-backup.ckpt", "t")
        set bk_path_tp to text.slice(bk_path, 5, length(bk_path) - 5)
        set bk_backup to bk_path + ".bak"
        if files.exists(bk_path) is yes then
            files.delete(bk_path)
        end
        if files.exists(bk_backup) is yes then
            files.delete(bk_backup)
        end
        set bk_options to {interval: 1, sort_field: "cpu", sort_desc: yes, page_size: 15}
        set bk_first to sysmon_core.initial_history(5)
        set bk_first.session to "first"
        set bk_first.samples to [{epoch: 1, time_text: "12:00:00", cpu_usage: 10, mem_percent: 20, used: 200, total: 1000, processes: 1, degraded: no}]
        set bk_saved_first to sysmon_core.save_checkpoint(bk_path, bk_first, bk_options)
        expect bk_saved_first.ok to be yes
        expect files.exists(bk_backup) to be no
        set bk_second to sysmon_core.initial_history(5)
        set bk_second.session to "second"
        set bk_second.samples to bk_first.samples
        set bk_saved_second to sysmon_core.save_checkpoint(bk_path, bk_second, bk_options)
        expect bk_saved_second.ok to be yes
        expect files.exists(bk_backup) to be yes
        set bk_backup_read to sysmon_core.read_checkpoint(bk_backup)
        expect bk_backup_read.ok to be yes
        expect bk_backup_read.history.session to be "first"
        files.write(bk_path, "corrupt primary\n")
        set bk_recovered to sysmon_core.load_or_recover_checkpoint(bk_path, 5)
        expect bk_recovered.ok to be yes
        expect bk_recovered.recovered to be yes
        expect bk_recovered.backup_used to be yes
        expect bk_recovered.fresh to be no
        expect bk_recovered.history.session to be "first"
        expect bk_recovered.history.corruptions to be 1
        expect length(bk_recovered.backup) > 0 to be yes
        expect files.exists(bk_recovered.backup) to be yes
        if files.exists(bk_recovered.backup) is yes then
            files.delete(bk_recovered.backup)
        end
        if files.exists(bk_path) is yes then
            files.delete(bk_path)
        end
        if files.exists(bk_backup) is yes then
            files.delete(bk_backup)
        end
    finally
        sysmon_core.checkpoint_clear_path_overrides()
        if isom12_state_tp is not "" or bk_path_tp is not "" then
            for each tpc94_clean_name in path.list("/tmp")
                set tpc94_delete to no
                if isom12_state_tp is not "" and text.starts_with(tpc94_clean_name, isom12_state_tp) then
                    set tpc94_delete to yes
                end
                if bk_path_tp is not "" and text.starts_with(tpc94_clean_name, bk_path_tp) then
                    set tpc94_delete to yes
                end
                if tpc94_delete is yes then
                    files.delete("/tmp/" + tpc94_clean_name)
                end
            end
        end
    end
end
test "sysmon: a corrupt primary never replaces the good backup"
    import sysmon_core
    set isom13_state to ""
    set isom13_state_tp to ""
    set gb_path to ""
    set gb_path_tp to ""
    try
        set isom13_state to sysmon_core.unique_temp_path("/tmp/tmp-sysmon-m13-state", "t")
        set isom13_state_tp to text.slice(isom13_state, 5, length(isom13_state) - 5)
        set isom13_key to isom13_state + ".key"
        expect sysmon_core.checkpoint_set_path_overrides(isom13_state, isom13_key).ok to be yes
        set gb_path to sysmon_core.unique_temp_path("/tmp/tmp-sysmon-good-backup.ckpt", "t")
        set gb_path_tp to text.slice(gb_path, 5, length(gb_path) - 5)
        set gb_backup to gb_path + ".bak"
        if files.exists(gb_path) is yes then
            files.delete(gb_path)
        end
        if files.exists(gb_backup) is yes then
            files.delete(gb_backup)
        end
        set gb_options to {interval: 1, sort_field: "cpu", sort_desc: yes, page_size: 15}
        set gb_first to sysmon_core.initial_history(3)
        set gb_first.session to "first"
        expect sysmon_core.save_checkpoint(gb_path, gb_first, gb_options).ok to be yes
        set gb_second to sysmon_core.initial_history(3)
        set gb_second.session to "second"
        expect sysmon_core.save_checkpoint(gb_path, gb_second, gb_options).ok to be yes
        expect sysmon_core.read_checkpoint(gb_backup).history.session to be "first"
        files.write(gb_path, "broken primary\n")
        set gb_third to sysmon_core.initial_history(3)
        set gb_third.session to "third"
        expect sysmon_core.save_checkpoint(gb_path, gb_third, gb_options).ok to be yes
        expect sysmon_core.read_checkpoint(gb_backup).history.session to be "first"
        expect sysmon_core.read_checkpoint(gb_path).history.session to be "third"
        if files.exists(gb_path) is yes then
            files.delete(gb_path)
        end
        if files.exists(gb_backup) is yes then
            files.delete(gb_backup)
        end
    finally
        sysmon_core.checkpoint_clear_path_overrides()
        if isom13_state_tp is not "" or gb_path_tp is not "" then
            for each tpc95_clean_name in path.list("/tmp")
                set tpc95_delete to no
                if isom13_state_tp is not "" and text.starts_with(tpc95_clean_name, isom13_state_tp) then
                    set tpc95_delete to yes
                end
                if gb_path_tp is not "" and text.starts_with(tpc95_clean_name, gb_path_tp) then
                    set tpc95_delete to yes
                end
                if tpc95_delete is yes then
                    files.delete("/tmp/" + tpc95_clean_name)
                end
            end
        end
    end
end
test "sysmon: a missing primary checkpoint falls back to its backup"
    import sysmon_core
    set isom14_state to ""
    set isom14_state_tp to ""
    set mb_path to ""
    set mb_path_tp to ""
    try
        set isom14_state to sysmon_core.unique_temp_path("/tmp/tmp-sysmon-m14-state", "t")
        set isom14_state_tp to text.slice(isom14_state, 5, length(isom14_state) - 5)
        set isom14_key to isom14_state + ".key"
        expect sysmon_core.checkpoint_set_path_overrides(isom14_state, isom14_key).ok to be yes
        set mb_path to sysmon_core.unique_temp_path("/tmp/tmp-sysmon-missing-primary.ckpt", "t")
        set mb_path_tp to text.slice(mb_path, 5, length(mb_path) - 5)
        set mb_backup to mb_path + ".bak"
        if files.exists(mb_path) is yes then
            files.delete(mb_path)
        end
        if files.exists(mb_backup) is yes then
            files.delete(mb_backup)
        end
        set mb_options to {interval: 1, sort_field: "cpu", sort_desc: yes, page_size: 15}
        set mb_history to sysmon_core.initial_history(3)
        set mb_history.session to "kept"
        expect sysmon_core.save_checkpoint(mb_path, mb_history, mb_options).ok to be yes
        set mb_second to sysmon_core.initial_history(3)
        set mb_second.session to "newer"
        expect sysmon_core.save_checkpoint(mb_path, mb_second, mb_options).ok to be yes
        expect files.exists(mb_backup) to be yes
        files.delete(mb_path)
        set mb_recovered to sysmon_core.load_or_recover_checkpoint(mb_path, 3)
        expect mb_recovered.ok to be yes
        expect mb_recovered.backup_used to be yes
        expect mb_recovered.fresh to be no
        expect mb_recovered.history.session to be "kept"
        if files.exists(mb_path) is yes then
            files.delete(mb_path)
        end
        if files.exists(mb_backup) is yes then
            files.delete(mb_backup)
        end
    finally
        sysmon_core.checkpoint_clear_path_overrides()
        if isom14_state_tp is not "" or mb_path_tp is not "" then
            for each tpc96_clean_name in path.list("/tmp")
                set tpc96_delete to no
                if isom14_state_tp is not "" and text.starts_with(tpc96_clean_name, isom14_state_tp) then
                    set tpc96_delete to yes
                end
                if mb_path_tp is not "" and text.starts_with(tpc96_clean_name, mb_path_tp) then
                    set tpc96_delete to yes
                end
                if tpc96_delete is yes then
                    files.delete("/tmp/" + tpc96_clean_name)
                end
            end
        end
    end
end
test "sysmon: corrupt primary and backup are both quarantined and start fresh"
    import sysmon_core
    set isom15_state to ""
    set isom15_state_tp to ""
    set cb_path to ""
    set cb_path_tp to ""
    try
        set isom15_state to sysmon_core.unique_temp_path("/tmp/tmp-sysmon-m15-state", "t")
        set isom15_state_tp to text.slice(isom15_state, 5, length(isom15_state) - 5)
        set isom15_key to isom15_state + ".key"
        expect sysmon_core.checkpoint_set_path_overrides(isom15_state, isom15_key).ok to be yes
        set cb_path to sysmon_core.unique_temp_path("/tmp/tmp-sysmon-both.ckpt", "t")
        set cb_path_tp to text.slice(cb_path, 5, length(cb_path) - 5)
        set cb_prefix to text.slice(cb_path, 5, length(cb_path) - 5)
        for each cb_name in path.list("/tmp")
            if text.starts_with(cb_name, cb_prefix) then
                files.delete("/tmp/" + cb_name)
            end
        end
        files.write(cb_path, "bad primary\n")
        files.write(cb_path + ".bak", "bad backup\n")
        set cb_recovered to sysmon_core.load_or_recover_checkpoint(cb_path, 2)
        expect cb_recovered.ok to be yes
        expect cb_recovered.recovered to be yes
        expect cb_recovered.backup_used to be no
        expect cb_recovered.fresh to be yes
        expect cb_recovered.history.corruptions to be 1
        expect length(cb_recovered.backup) > 0 to be yes
        expect files.exists(cb_path) to be no
        expect files.exists(cb_path + ".bak") to be no
        for each cb_name in path.list("/tmp")
            if text.starts_with(cb_name, cb_prefix) then
                files.delete("/tmp/" + cb_name)
            end
        end
    finally
        sysmon_core.checkpoint_clear_path_overrides()
        if isom15_state_tp is not "" or cb_path_tp is not "" then
            for each tpc97_clean_name in path.list("/tmp")
                set tpc97_delete to no
                if isom15_state_tp is not "" and text.starts_with(tpc97_clean_name, isom15_state_tp) then
                    set tpc97_delete to yes
                end
                if cb_path_tp is not "" and text.starts_with(tpc97_clean_name, cb_path_tp) then
                    set tpc97_delete to yes
                end
                if tpc97_delete is yes then
                    files.delete("/tmp/" + tpc97_clean_name)
                end
            end
        end
    end
end
test "sysmon: backup_checkpoint refuses missing and empty paths"
    import sysmon_core
    expect sysmon_core.backup_checkpoint(nothing).ok to be no
    expect sysmon_core.backup_checkpoint("").ok to be no
    expect sysmon_core.backup_checkpoint(sysmon_core.unique_temp_path("/tmp/tmp-no-such-backup", "t")).ok to be no
end
test "sysmon: load_payload rejects an oversized checkpoint line"
    import sysmon_core
    set big_line to ""
    repeat 6 times
        set big_line to big_line + text.pad("x", 1000000, "x")
    end
    set big_result to sysmon_core.load_payload(big_line)
    expect big_result.ok to be no
    expect text.contains(big_result.message, "too large") to be yes
end
test "sysmon: checkpoint_valid rejects incomplete envelope and unsafe config"
    import sysmon_core
    set isom21_state to ""
    set isom21_state_tp to ""
    try
        set isom21_state to sysmon_core.unique_temp_path("/tmp/tmp-sysmon-m21-state", "t")
        set isom21_state_tp to text.slice(isom21_state, 5, length(isom21_state) - 5)
        set isom21_key to isom21_state + ".key"
        expect sysmon_core.checkpoint_set_path_overrides(isom21_state, isom21_key).ok to be yes
        set cvh to sysmon_core.initial_history(3)
        set cvo to {interval: 1, sort_field: "cpu", sort_desc: yes, page_size: 15}
        set cv_base to sysmon_core.checkpoint_payload(cvh, cvo)
        expect sysmon_core.checkpoint_valid(cv_base) to be yes
        set cv_no_app_version to sysmon_core.checkpoint_payload(cvh, cvo)
        set cv_no_app_version.app_version to nothing
        expect sysmon_core.checkpoint_valid(cv_no_app_version) to be no
        set cv_no_saved_at to sysmon_core.checkpoint_payload(cvh, cvo)
        set cv_no_saved_at.saved_at to nothing
        expect sysmon_core.checkpoint_valid(cv_no_saved_at) to be no
        set cv_bad_epoch to sysmon_core.checkpoint_payload(cvh, cvo)
        set cv_bad_epoch.epoch to "now"
        expect sysmon_core.checkpoint_valid(cv_bad_epoch) to be no
        set cv_bad_interval to sysmon_core.checkpoint_payload(cvh, cvo)
        set cv_bad_interval.interval to 99999
        expect sysmon_core.checkpoint_valid(cv_bad_interval) to be no
        set cv_worse_interval to sysmon_core.checkpoint_payload(cvh, cvo)
        set cv_worse_interval.interval to "1"
        expect sysmon_core.checkpoint_valid(cv_worse_interval) to be no
        set cv_bad_sort to sysmon_core.checkpoint_payload(cvh, cvo)
        set cv_sort_cfg to cv_bad_sort.config
        set cv_sort_cfg.sort_field to "bogus"
        set cv_bad_sort.config to cv_sort_cfg
        expect sysmon_core.checkpoint_valid(cv_bad_sort) to be no
        set cv_bad_page to sysmon_core.checkpoint_payload(cvh, cvo)
        set cv_page_cfg to cv_bad_page.config
        set cv_page_cfg.page_size to 0
        set cv_bad_page.config to cv_page_cfg
        expect sysmon_core.checkpoint_valid(cv_bad_page) to be no
        set cv_frac_page to sysmon_core.checkpoint_payload(cvh, cvo)
        set cv_frac_cfg to cv_frac_page.config
        set cv_frac_cfg.page_size to 3.5
        set cv_frac_page.config to cv_frac_cfg
        expect sysmon_core.checkpoint_valid(cv_frac_page) to be no
        set cv_too_many to sysmon_core.checkpoint_payload(cvh, cvo)
        set cv_samples to []
        for each cv_i from 0 to 3
            set cv_samples to push(cv_samples, {epoch: cv_i, time_text: "12:00:00", cpu_usage: 1, mem_percent: 2, used: 3, total: 4, processes: 5, degraded: no})
        end
        set cv_too_inner to cv_too_many.payload
        set cv_too_inner.samples to cv_samples
        set cv_too_many.payload to cv_too_inner
        expect sysmon_core.checkpoint_valid(cv_too_many) to be no
    finally
        sysmon_core.checkpoint_clear_path_overrides()
        if isom21_state_tp is not "" then
            for each tpc100_clean_name in path.list("/tmp")
                set tpc100_delete to no
                if isom21_state_tp is not "" and text.starts_with(tpc100_clean_name, isom21_state_tp) then
                    set tpc100_delete to yes
                end
                if tpc100_delete is yes then
                    files.delete("/tmp/" + tpc100_clean_name)
                end
            end
        end
    end
end
test "sysmon: process filters match names, commands and pids case-insensitively"
    import sysmon_core
    set fp_list to [{pid: 1, name: "init", command: "/sbin/init"}, {pid: 22, name: "python3", command: "python3 app.py --serve"}, {pid: 333, name: "sh", command: "bash"}]
    expect length(sysmon_core.filter_processes(fp_list, "PYTHON")) to be 1
    expect sysmon_core.filter_processes(fp_list, "PYTHON")[0].pid to be 22
    expect length(sysmon_core.filter_processes(fp_list, "serve")) to be 1
    expect length(sysmon_core.filter_processes(fp_list, "333")) to be 1
    expect sysmon_core.filter_processes(fp_list, "333")[0].pid to be 333
    expect length(sysmon_core.filter_processes(fp_list, "missing")) to be 0
    expect length(sysmon_core.filter_processes(fp_list, " ")) to be 3
    expect sysmon_core.filter_processes("not a list", "x") to be []
    expect length(sysmon_core.limit_processes(fp_list, 2)) to be 2
    expect sysmon_core.limit_processes(fp_list, 2)[1].pid to be 22
    expect length(sysmon_core.limit_processes(fp_list, 0)) to be 3
    expect length(sysmon_core.limit_processes(fp_list, -4)) to be 3
    expect length(sysmon_core.limit_processes(fp_list, 99)) to be 3
    expect sysmon_core.limit_processes("not a list", 2) to be []
end
test "sysmon: apply_process_options filters, limits and preserves the total"
    import sysmon_core
    set ap_list to [{pid: 1, name: "init", command: "/sbin/init", cpu: 1, mem_percent: 1, rss_kb: 10, state: "S"}, {pid: 22, name: "python3", command: "python3 app.py", cpu: 2, mem_percent: 2, rss_kb: 20, state: "R"}, {pid: 33, name: "python3", command: "python3 worker.py", cpu: 3, mem_percent: 3, rss_kb: 30, state: "S"}]
    set ap_view to {processes: ap_list, total_processes: 3, cpu_usage: 5, cpu_count: 2, memory: {total: 1000, used: 100, used_percent: 10}, time_text: "12:00:00"}
    set ap_applied to sysmon_core.apply_process_options(ap_view, {filter: "python", limit: 1})
    expect length(ap_applied.processes) to be 1
    expect ap_applied.processes[0].pid to be 33
    expect ap_applied.processes[0].cpu to be 3
    expect ap_applied.total_processes to be 3
    expect ap_applied.matched_processes to be 2
    expect ap_applied.visible_processes to be 1
    expect ap_applied.filter to be "python"
    expect ap_applied.limit to be 1
    set ap_view2 to {processes: ap_list, total_processes: 3}
    set ap_limited to sysmon_core.apply_process_options(ap_view2, {filter: "", limit: 2})
    expect length(ap_limited.processes) to be 2
    expect ap_limited.matched_processes to be 3
    expect ap_limited.visible_processes to be 2
    set ap_view3 to {processes: ap_list, total_processes: 3}
    set ap_none to sysmon_core.apply_process_options(ap_view3, {filter: "", limit: 0})
    expect length(ap_none.processes) to be 3
    set ap_view4 to {processes: ap_list, total_processes: 3}
    set ap_nomatch to sysmon_core.apply_process_options(ap_view4, {filter: "zzz", limit: 5})
    expect length(ap_nomatch.processes) to be 0
    expect ap_nomatch.matched_processes to be 0
    set ap_state to sysmon_core.initial_state(10)
    set ap_state.color to no
    set ap_screen to sysmon_core.render_screen(ap_applied, ap_state)
    expect text.contains(ap_screen, "FILTER") to be yes
    expect text.contains(ap_screen, "python") to be yes
    expect text.contains(ap_screen, "LIMIT  1 rows") to be yes
end
test "sysmon: parse_args reads, trims and clamps filter and limit options"
    import sysmon_core
    set fl_equal to sysmon_core.parse_args(["--filter=python", "--limit=5"])
    expect fl_equal.filter to be "python"
    expect fl_equal.limit to be 5
    expect length(fl_equal.errors) to be 0
    set fl_space to sysmon_core.parse_args(["--filter", "init", "--limit", "-3"])
    expect fl_space.filter to be "init"
    expect fl_space.limit to be 0
    expect length(fl_space.errors) to be 0
    set fl_short to sysmon_core.parse_args(["-F", "sh", "-n", "2"])
    expect fl_short.filter to be "sh"
    expect fl_short.limit to be 2
    set fl_trim to sysmon_core.parse_args(["--filter=  CPU  "])
    expect fl_trim.filter to be "CPU"
    set fl_big to sysmon_core.parse_args(["--limit=999999"])
    expect fl_big.limit to be 100000
    set fl_bad to sysmon_core.parse_args(["--filter", "--limit=abc"])
    expect length(fl_bad.errors) >= 2 to be yes
    set fl_missing to sysmon_core.parse_args(["--limit"])
    expect text.contains(text.join(fl_missing.errors, "; "), "missing value for --limit") to be yes
end
test "sysmon: --reset-history removes the checkpoint and its backup"
    import sysmon_core
    set rb_path to ""
    set rb_path_tp to ""
    try
        set rb_path to sysmon_core.unique_temp_path("/tmp/tmp-sysmon-reset-both.ckpt", "t")
        set rb_path_tp to text.slice(rb_path, 5, length(rb_path) - 5)
        set rb_backup to rb_path + ".bak"
        files.write(rb_path, "checkpoint\n")
        files.write(rb_backup, "backup\n")
        set rb_options to {reset_history: yes, history: rb_path}
        set rb_acquired to {ok: yes, acquired: yes, stale: no, owner: {pid: 1}, message: ""}
        set rb_reset to sysmon_core.maybe_reset_history(rb_options, rb_acquired)
        expect rb_reset.ok to be yes
        expect rb_reset.deleted to be yes
        expect files.exists(rb_path) to be no
        expect files.exists(rb_backup) to be no
    finally
        if rb_path_tp is not "" then
            for each tpc104_clean_name in path.list("/tmp")
                set tpc104_delete to no
                if rb_path_tp is not "" and text.starts_with(tpc104_clean_name, rb_path_tp) then
                    set tpc104_delete to yes
                end
                if tpc104_delete is yes then
                    files.delete("/tmp/" + tpc104_clean_name)
                end
            end
        end
    end
end
test "sysmon: extended sort fields order by threads, state, ppid and uid"
    import sysmon_core
    set rows to [{pid: 1, name: "a", threads: 3, state: "S", ppid: 2, uid: 1000, cpu: 0, mem_percent: 0}, {pid: 2, name: "b", threads: 1, state: "R", ppid: 1, uid: 0, cpu: 0, mem_percent: 0}, {pid: 3, name: "c", threads: 2, state: "D", ppid: 3, uid: 0, cpu: 0, mem_percent: 0}]
    expect sysmon_core.sort_processes(rows, "threads", no)[0].pid to be 2
    expect sysmon_core.sort_processes(rows, "threads", yes)[0].pid to be 1
    expect sysmon_core.sort_processes(rows, "state", no)[0].state to be "D"
    expect sysmon_core.sort_processes(rows, "ppid", yes)[0].ppid to be 3
    expect sysmon_core.sort_processes(rows, "uid", no)[0].uid to be 0
    expect sysmon_core.parse_args(["--sort=threads"]).sort_field to be "threads"
    expect sysmon_core.parse_args(["--sort=thr"]).sort_field to be "threads"
    expect sysmon_core.parse_args(["--sort=state"]).sort_field to be "state"
    expect sysmon_core.parse_args(["--sort=parent"]).sort_field to be "ppid"
    expect sysmon_core.parse_args(["--sort=user"]).sort_field to be "uid"
    expect text.contains(text.join(sysmon_core.parse_args(["--sort=bogus"]).errors, "; "), "invalid --sort") to be yes
end
test "sysmon: state and uid filters narrow the process view"
    import sysmon_core
    set filter_rows to [{pid: 1, name: "init", command: "/sbin/init", state: "S", uid: 0, cpu: 1, mem_percent: 1, rss_kb: 10}, {pid: 2, name: "worker", command: "worker", state: "R", uid: 1000, cpu: 2, mem_percent: 2, rss_kb: 20}, {pid: 3, name: "worker2", command: "worker --x", state: "R", uid: 0, cpu: 3, mem_percent: 3, rss_kb: 30}]
    set filter_view to {processes: filter_rows, total_processes: 3, cpu_usage: 5, cpu_count: 2, memory: {total: 1000, used: 100, used_percent: 10}, time_text: "12:00:00"}
    set state_uid_view to sysmon_core.apply_process_options(filter_view, {filter: "worker", state_filter: "r", uid_filter: 0, limit: 0, sort_field: "cpu", sort_desc: yes})
    expect length(state_uid_view.processes) to be 1
    expect state_uid_view.processes[0].pid to be 3
    expect state_uid_view.matched_processes to be 1
    expect state_uid_view.state_filter to be "r"
    expect state_uid_view.uid_filter to be 0
    set only_state to sysmon_core.apply_process_options(filter_view, {state_filter: "S", uid_filter: -1, limit: 0, sort_field: "pid", sort_desc: no})
    expect length(only_state.processes) to be 1
    expect only_state.processes[0].pid to be 1
    set only_uid to sysmon_core.apply_process_options(filter_view, {state_filter: "", uid_filter: 0, limit: 0, sort_field: "pid", sort_desc: no})
    expect length(only_uid.processes) to be 2
    expect only_uid.processes[0].pid to be 1
    expect only_uid.processes[1].pid to be 3
    expect sysmon_core.filter_processes_advanced("not a list", "x", "R", 0) to be []
    expect length(sysmon_core.filter_processes_advanced(filter_rows, "", "R,S", -1)) to be 3
    set filter_state to sysmon_core.initial_state(10)
    set filter_state.color to no
    set filter_screen to sysmon_core.render_screen(state_uid_view, filter_state)
    expect text.contains(filter_screen, "STATE") to be yes
    expect text.contains(filter_screen, "UID    0") to be yes
    set parsed_filter to sysmon_core.parse_args(["--state=r,s", "--uid=0"])
    expect parsed_filter.state_filter to be "R,S"
    expect parsed_filter.uid_filter to be 0
    expect length(parsed_filter.errors) to be 0
    set bad_state to sysmon_core.parse_args(["--state=RR"])
    expect bad_state.state_filter to be ""
    expect text.contains(text.join(bad_state.errors, "; "), "invalid --state") to be yes
    set negative_uid to sysmon_core.parse_args(["--uid=-1"])
    expect negative_uid.uid_filter to be -1
    expect text.contains(text.join(negative_uid.errors, "; "), "invalid --uid") to be yes
    set oversized_uid to sysmon_core.parse_args(["--uid=4294967296"])
    expect oversized_uid.uid_filter to be -1
    expect text.contains(text.join(oversized_uid.errors, "; "), "invalid --uid") to be yes
end
test "sysmon: CSV output escapes fields and preserves process values"
    import sysmon_core
    set quote to bytes.text([34])
    expect sysmon_core.csv_field("plain") to be "plain"
    expect sysmon_core.csv_field("a,b") to be quote + "a,b" + quote
    expect sysmon_core.csv_field("say " + quote + "hi" + quote) to be quote + "say " + quote + quote + "hi" + quote + quote + quote
    set csv_command to "sh -c " + quote + "echo a,b" + quote
    set csv_rows to [{pid: 1, name: "sh" + quote + "x", command: csv_command, state: "R", uid: 0, threads: 2, cpu: 12.3, mem_percent: 4.5, rss_kb: 2048}]
    set csv_view to {processes: csv_rows, total_processes: 1, cpu_usage: 1, cpu_count: 1, memory: {total: 1000, used: 1, used_percent: 0.1}, time_text: "12:00:00"}
    set csv_options to sysmon_core.parse_args(["--csv"])
    expect csv_options.format to be "csv"
    expect csv_options.once to be yes
    expect sysmon_core.parse_args(["--format=csv"]).once to be yes
    set csv_output to sysmon_core.render_csv(csv_view, csv_options)
    expect text.starts_with(csv_output, "pid,name,command,state,uid,threads,cpu_percent,mem_percent,rss_kb") to be yes
    expect length(text.split(csv_output, "\n")) to be 2
    expect text.contains(csv_output, quote + quote) to be yes
    expect text.contains(csv_output, "echo a,b") to be yes
    expect text.contains(csv_output, bytes.text([27])) to be no
end
test "sysmon: --dump-config reports the effective configuration"
    import sysmon_core
    set isom16_state to ""
    set isom16_state_tp to ""
    try
        set isom16_state to sysmon_core.unique_temp_path("/tmp/tmp-sysmon-m16-state", "t")
        set isom16_state_tp to text.slice(isom16_state, 5, length(isom16_state) - 5)
        set isom16_key to isom16_state + ".key"
        expect sysmon_core.checkpoint_set_path_overrides(isom16_state, isom16_key).ok to be yes
        set dump_options to sysmon_core.parse_args(["--csv", "--history", "state.ckpt", "--state=R", "--uid=0", "--top=3", "--repair", "--dump-config"])
        expect dump_options.dump_config to be yes
        expect dump_options.repair to be yes
        expect dump_options.limit to be 3
        expect dump_options.format to be "csv"
        set dumped to sysmon_core.dump_config(dump_options)
        set parsed_dump to json.parse(dumped)
        expect parsed_dump.format to be "csv"
        expect parsed_dump.limit to be 3
        expect parsed_dump.state_filter to be "R"
        expect parsed_dump.uid_filter to be 0
        expect parsed_dump.repair to be yes
        expect parsed_dump.history to be "state.ckpt"
        expect parsed_dump.color to be yes
        expect text.contains(dumped, "sort_field") to be yes
        set no_repair to sysmon_core.repair_history({repair: no, history: "none.ckpt"})
        expect no_repair.ok to be yes
        expect no_repair.restored to be no
    finally
        sysmon_core.checkpoint_clear_path_overrides()
        if isom16_state_tp is not "" then
            for each tpc108_clean_name in path.list("/tmp")
                set tpc108_delete to no
                if isom16_state_tp is not "" and text.starts_with(tpc108_clean_name, isom16_state_tp) then
                    set tpc108_delete to yes
                end
                if tpc108_delete is yes then
                    files.delete("/tmp/" + tpc108_clean_name)
                end
            end
        end
    end
end
test "sysmon: history summary reports CPU and memory ranges"
    import sysmon_core
    set summary_history to sysmon_core.initial_history(10)
    set summary_history.samples to [{epoch: 1, cpu_usage: 10, mem_percent: 20}, {epoch: 2, cpu_usage: 30, mem_percent: 10}, {epoch: 3, cpu_usage: 20, mem_percent: 30}]
    set summary to sysmon_core.history_summary(summary_history)
    expect summary.samples to be 3
    expect summary.cpu_min to be 10
    expect summary.cpu_max to be 30
    expect summary.cpu_avg to be 20
    expect summary.mem_min to be 10
    expect summary.mem_max to be 30
    expect summary.mem_avg to be 20
    expect sysmon_core.history_summary(sysmon_core.initial_history(3)).samples to be 0
    expect sysmon_core.history_summary("not a record").samples to be 0
    set summary_view to {cpu_usage: 20, cpu_count: 1, memory: {total: 1000, used: 200, used_percent: 20}, processes: [], total_processes: 0, time_text: "12:00:00", history: summary_history}
    set summary_state to sysmon_core.initial_state(5)
    set summary_state.color to no
    set summary_screen to sysmon_core.render_screen(summary_view, summary_state)
    expect text.contains(summary_screen, "STATS") to be yes
    expect text.contains(summary_screen, "n=3") to be yes
    expect text.contains(summary_screen, "CPU 10/20/30") to be yes
end
test "sysmon: checkpoints reject out-of-order samples"
    import sysmon_core
    set isom17_state to ""
    set isom17_state_tp to ""
    set order_path to ""
    set order_path_tp to ""
    try
        set isom17_state to sysmon_core.unique_temp_path("/tmp/tmp-sysmon-m17-state", "t")
        set isom17_state_tp to text.slice(isom17_state, 5, length(isom17_state) - 5)
        set isom17_key to isom17_state + ".key"
        expect sysmon_core.checkpoint_set_path_overrides(isom17_state, isom17_key).ok to be yes
        expect sysmon_core.history_chronological([]) to be yes
        expect sysmon_core.history_chronological([{epoch: 1}, {epoch: 1}, {epoch: 2}]) to be yes
        expect sysmon_core.history_chronological([{epoch: 2}, {epoch: 1}]) to be no
        expect sysmon_core.history_chronological([{epoch: "1"}]) to be no
        expect sysmon_core.history_chronological("not a list") to be no
        set order_path to sysmon_core.unique_temp_path("/tmp/tmp-sysmon-order.ckpt", "t")
        set order_path_tp to text.slice(order_path, 5, length(order_path) - 5)
        set order_prefix to text.slice(order_path, 5, length(order_path) - 5)
        for each order_name in path.list("/tmp")
            if text.starts_with(order_name, order_prefix) then
                files.delete("/tmp/" + order_name)
            end
        end
        set order_history to sysmon_core.initial_history(4)
        set order_options to {interval: 1, sort_field: "cpu", sort_desc: yes, page_size: 15}
        set order_payload to sysmon_core.checkpoint_payload(order_history, order_options)
        set order_inner to order_payload.payload
        set order_inner.samples to [{epoch: 5, time_text: "12:00:00", cpu_usage: 1, mem_percent: 2, used: 3, total: 4, processes: 1, degraded: no}, {epoch: 4, time_text: "12:00:00", cpu_usage: 1, mem_percent: 2, used: 3, total: 4, processes: 1, degraded: no}]
        set order_payload.payload to order_inner
        files.write(order_path, sysmon_core.format_checkpoint(order_payload))
        expect sysmon_core.read_checkpoint(order_path).ok to be no
        set order_recovered to sysmon_core.load_or_recover_checkpoint(order_path, 4)
        expect order_recovered.recovered to be yes
        expect order_recovered.history.corruptions to be 1
        for each order_name in path.list("/tmp")
            if text.starts_with(order_name, order_prefix) then
                files.delete("/tmp/" + order_name)
            end
        end
    finally
        sysmon_core.checkpoint_clear_path_overrides()
        if isom17_state_tp is not "" or order_path_tp is not "" then
            for each tpc110_clean_name in path.list("/tmp")
                set tpc110_delete to no
                if isom17_state_tp is not "" and text.starts_with(tpc110_clean_name, isom17_state_tp) then
                    set tpc110_delete to yes
                end
                if order_path_tp is not "" and text.starts_with(tpc110_clean_name, order_path_tp) then
                    set tpc110_delete to yes
                end
                if tpc110_delete is yes then
                    files.delete("/tmp/" + tpc110_clean_name)
                end
            end
        end
    end
end
test "sysmon: quarantine names stay unique within one second"
    import sysmon_core
    set unique_path to ""
    set unique_path_tp to ""
    try
        set unique_path to sysmon_core.unique_temp_path("/tmp/tmp-sysmon-unique.ckpt", "t")
        set unique_path_tp to text.slice(unique_path, 5, length(unique_path) - 5)
        set unique_prefix to text.slice(unique_path, 5, length(unique_path) - 5)
        for each unique_name in path.list("/tmp")
            if text.starts_with(unique_name, unique_prefix) then
                files.delete("/tmp/" + unique_name)
            end
        end
        files.write(unique_path, "first\n")
        set unique_one to sysmon_core.quarantine_checkpoint(unique_path)
        expect unique_one is not "" to be yes
        expect files.exists(unique_one) to be yes
        files.write(unique_path, "second\n")
        set unique_two to sysmon_core.quarantine_checkpoint(unique_path)
        expect unique_two is not "" to be yes
        expect unique_one is not unique_two to be yes
        expect files.exists(unique_one) to be yes
        expect files.exists(unique_two) to be yes
        for each unique_name in path.list("/tmp")
            if text.starts_with(unique_name, unique_prefix) then
                files.delete("/tmp/" + unique_name)
            end
        end
    finally
        if unique_path_tp is not "" then
            for each tpc111_clean_name in path.list("/tmp")
                set tpc111_delete to no
                if unique_path_tp is not "" and text.starts_with(tpc111_clean_name, unique_path_tp) then
                    set tpc111_delete to yes
                end
                if tpc111_delete is yes then
                    files.delete("/tmp/" + tpc111_clean_name)
                end
            end
        end
    end
end
test "sysmon: quarantine pruning keeps the newest files"
    import sysmon_core
    set prune_path to ""
    set prune_path_tp to ""
    try
        set prune_path to sysmon_core.unique_temp_path("/tmp/tmp-sysmon-prune.ckpt", "t")
        set prune_path_tp to text.slice(prune_path, 5, length(prune_path) - 5)
        set prune_prefix to text.slice(prune_path, 5, length(prune_path) - 5)
        for each prune_name in path.list("/tmp")
            if text.starts_with(prune_name, prune_prefix) then
                files.delete("/tmp/" + prune_name)
            end
        end
        for each prune_suffix in ["100", "200", "300", "400", "500"]
            files.write(prune_path + ".corrupt." + prune_suffix, prune_suffix)
        end
        set pruned to sysmon_core.prune_quarantine(prune_path, 2)
        expect pruned.ok to be yes
        expect pruned.removed to be 3
        expect files.exists(prune_path + ".corrupt.100") to be no
        expect files.exists(prune_path + ".corrupt.200") to be no
        expect files.exists(prune_path + ".corrupt.300") to be no
        expect files.exists(prune_path + ".corrupt.400") to be yes
        expect files.exists(prune_path + ".corrupt.500") to be yes
        set pruned_again to sysmon_core.prune_quarantine(prune_path, 2)
        expect pruned_again.removed to be 0
        expect sysmon_core.prune_quarantine("", 2).ok to be no
        expect sysmon_core.prune_quarantine("tests/fixtures/does-not-exist/tmp-none.ckpt", 2).removed to be 0
        for each prune_name in path.list("/tmp")
            if text.starts_with(prune_name, prune_prefix) then
                files.delete("/tmp/" + prune_name)
            end
        end
    finally
        if prune_path_tp is not "" then
            for each tpc112_clean_name in path.list("/tmp")
                set tpc112_delete to no
                if prune_path_tp is not "" and text.starts_with(tpc112_clean_name, prune_path_tp) then
                    set tpc112_delete to yes
                end
                if tpc112_delete is yes then
                    files.delete("/tmp/" + tpc112_clean_name)
                end
            end
        end
    end
end
test "sysmon: backup repair rewrites a corrupt primary atomically"
    import sysmon_core
    set isom18_state to ""
    set isom18_state_tp to ""
    set repair_path to ""
    set repair_path_tp to ""
    set repair_missing_path to ""
    set repair_missing_path_tp to ""
    try
        set isom18_state to sysmon_core.unique_temp_path("/tmp/tmp-sysmon-m18-state", "t")
        set isom18_state_tp to text.slice(isom18_state, 5, length(isom18_state) - 5)
        set isom18_key to isom18_state + ".key"
        expect sysmon_core.checkpoint_set_path_overrides(isom18_state, isom18_key).ok to be yes
        set repair_path to sysmon_core.unique_temp_path("/tmp/tmp-sysmon-repair.ckpt", "t")
        set repair_path_tp to text.slice(repair_path, 5, length(repair_path) - 5)
        set repair_prefix to text.slice(repair_path, 5, length(repair_path) - 5)
        for each repair_name in path.list("/tmp")
            if text.starts_with(repair_name, repair_prefix) then
                files.delete("/tmp/" + repair_name)
            end
        end
        set repair_options to {interval: 1, sort_field: "cpu", sort_desc: yes, page_size: 15}
        set repair_first to sysmon_core.initial_history(4)
        set repair_first.session to "first"
        expect sysmon_core.save_checkpoint(repair_path, repair_first, repair_options).ok to be yes
        set repair_second to sysmon_core.initial_history(4)
        set repair_second.session to "second"
        expect sysmon_core.save_checkpoint(repair_path, repair_second, repair_options).ok to be yes
        files.write(repair_path, "corrupt primary\n")
        set repaired to sysmon_core.restore_backup(repair_path)
        expect repaired.ok to be yes
        expect repaired.restored to be yes
        expect length(repaired.quarantined) > 0 to be yes
        expect files.exists(repaired.quarantined) to be yes
        set repair_loaded to sysmon_core.read_checkpoint(repair_path)
        expect repair_loaded.ok to be yes
        expect repair_loaded.history.session to be "first"
        set repair_again to sysmon_core.restore_backup(repair_path)
        expect repair_again.ok to be yes
        expect repair_again.restored to be no
        set repair_missing_path to sysmon_core.unique_temp_path("/tmp/tmp-sysmon-repair-missing", "t")
        set repair_missing_path_tp to text.slice(repair_missing_path, 5, length(repair_missing_path) - 5)
        set repair_missing to sysmon_core.restore_backup(repair_missing_path)
        expect repair_missing.ok to be no
        for each repair_name in path.list("/tmp")
            if text.starts_with(repair_name, repair_prefix) then
                files.delete("/tmp/" + repair_name)
            end
        end
    finally
        sysmon_core.checkpoint_clear_path_overrides()
        if isom18_state_tp is not "" or repair_path_tp is not "" or repair_missing_path_tp is not "" then
            for each tpc113_clean_name in path.list("/tmp")
                set tpc113_delete to no
                if isom18_state_tp is not "" and text.starts_with(tpc113_clean_name, isom18_state_tp) then
                    set tpc113_delete to yes
                end
                if repair_path_tp is not "" and text.starts_with(tpc113_clean_name, repair_path_tp) then
                    set tpc113_delete to yes
                end
                if repair_missing_path_tp is not "" and text.starts_with(tpc113_clean_name, repair_missing_path_tp) then
                    set tpc113_delete to yes
                end
                if tpc113_delete is yes then
                    files.delete("/tmp/" + tpc113_clean_name)
                end
            end
        end
    end
end
test "sysmon: lock validation and heartbeats guard ownership"
    import sysmon_core
    set heartbeat_path to ""
    set heartbeat_path_tp to ""
    try
        expect sysmon_core.lock_valid({pid: 1, session: "s"}) to be yes
        expect sysmon_core.lock_valid({pid: 0, session: "s"}) to be no
        expect sysmon_core.lock_valid({pid: 1}) to be no
        expect sysmon_core.lock_valid({pid: 1, session: "s", app: "other"}) to be no
        expect sysmon_core.lock_valid({pid: 1, session: "s", beats: "many"}) to be no
        expect sysmon_core.lock_valid("not a record") to be no
        set heartbeat_path to sysmon_core.unique_temp_path("/tmp/tmp-sysmon-heartbeat.lock", "t")
        set heartbeat_path_tp to text.slice(heartbeat_path, 5, length(heartbeat_path) - 5)
        if files.exists(heartbeat_path) is yes then
            files.delete(heartbeat_path)
        end
        set acquired to sysmon_core.acquire_lock(heartbeat_path, 1, "session-one", "tests/fixtures/proc")
        expect acquired.ok to be yes
        set hb_one to sysmon_core.heartbeat_lock(heartbeat_path, 1, "session-one")
        expect hb_one.updated to be yes
        expect hb_one.beats to be 1
        set hb_two to sysmon_core.heartbeat_lock(heartbeat_path, 1, "session-one")
        expect hb_two.updated to be yes
        expect hb_two.beats to be 2
        sysmon_core.pulse_lock({use_lock: yes, lock_path: heartbeat_path, session: "session-one"}, 1)
        expect sysmon_core.read_lock(heartbeat_path).owner.beats to be 3
        set hb_foreign to sysmon_core.heartbeat_lock(heartbeat_path, 2, "session-one")
        expect hb_foreign.updated to be no
        set wrong_release to sysmon_core.release_lock_session(heartbeat_path, 1, "other-session")
        expect wrong_release.ok to be no
        expect wrong_release.released to be no
        expect files.exists(heartbeat_path) to be yes
        set correct_release to sysmon_core.release_lock_session(heartbeat_path, 1, "session-one")
        expect correct_release.ok to be yes
        expect correct_release.released to be yes
        expect files.exists(heartbeat_path) to be no
        expect sysmon_core.heartbeat_lock(heartbeat_path, 1, "session-one").updated to be no
        files.write(heartbeat_path, "{\"session\": \"missing pid\"}\n")
        expect sysmon_core.read_lock(heartbeat_path).ok to be no
        files.delete(heartbeat_path)
    finally
        if heartbeat_path_tp is not "" then
            for each tpc114_clean_name in path.list("/tmp")
                set tpc114_delete to no
                if heartbeat_path_tp is not "" and text.starts_with(tpc114_clean_name, heartbeat_path_tp) then
                    set tpc114_delete to yes
                end
                if tpc114_delete is yes then
                    files.delete("/tmp/" + tpc114_clean_name)
                end
            end
        end
    end
end
test "sysmon: aged locks are reclaimable after a stale heartbeat"
    import sysmon_core
    set aged_path to ""
    set aged_path_tp to ""
    try
        set aged_path to sysmon_core.unique_temp_path("/tmp/tmp-sysmon-aged.lock", "t")
        set aged_path_tp to text.slice(aged_path, 5, length(aged_path) - 5)
        if files.exists(aged_path) is yes then
            files.delete(aged_path)
        end
        set aged_proc_root to "tests/fixtures/proc"
        set aged_starttime to sysmon_core.process_starttime_for(aged_proc_root, 1)
        set old_lock to sysmon_core.lock_payload(1, "old-session")
        set old_lock.proc_root to aged_proc_root
        set old_lock.starttime to aged_starttime
        set old_lock.heartbeat to time.now().seconds - 1000
        set old_lock.heartbeat_uptime to sysmon_core.monotonic_uptime_seconds() - 1000
        files.write(aged_path, json.stringify(old_lock) + "\n")
        expect sysmon_core.lock_stale(aged_path, "tests/fixtures/proc") to be no
        expect sysmon_core.lock_stale_aged(aged_path, "tests/fixtures/proc", 60) to be yes
        set fresh_lock to sysmon_core.lock_payload(1, "fresh-session")
        set fresh_lock.proc_root to aged_proc_root
        set fresh_lock.starttime to aged_starttime
        files.write(aged_path, json.stringify(fresh_lock) + "\n")
        expect sysmon_core.lock_stale_aged(aged_path, "tests/fixtures/proc", 60) to be no
        set legacy_fresh to sysmon_core.lock_payload(1, "legacy-session")
        files.write(aged_path, json.stringify(legacy_fresh) + "\n")
        expect sysmon_core.lock_stale_aged(aged_path, "tests/fixtures/proc", 60) to be yes
        set dead_lock to sysmon_core.lock_payload(999999, "dead-session")
        set dead_lock.heartbeat to time.now().seconds - 1000
        files.write(aged_path, json.stringify(dead_lock) + "\n")
        expect sysmon_core.lock_stale_aged(aged_path, "tests/fixtures/proc", 60) to be yes
        files.delete(aged_path)
    finally
        if aged_path_tp is not "" then
            for each tpc115_clean_name in path.list("/tmp")
                set tpc115_delete to no
                if aged_path_tp is not "" and text.starts_with(tpc115_clean_name, aged_path_tp) then
                    set tpc115_delete to yes
                end
                if tpc115_delete is yes then
                    files.delete("/tmp/" + tpc115_clean_name)
                end
            end
        end
    end
end
test "sysmon: --exclude hides matching processes and combines with filters"
    import sysmon_core
    set ex_rows to [{pid: 1, name: "init", command: "/sbin/init", state: "S", uid: 0, cpu: 1, mem_percent: 1, rss_kb: 10}, {pid: 2, name: "python3", command: "python3 app.py", state: "R", uid: 1000, cpu: 2, mem_percent: 2, rss_kb: 20}, {pid: 3, name: "worker", command: "worker --keep", state: "R", uid: 0, cpu: 3, mem_percent: 3, rss_kb: 30}, {pid: 4, name: "worker2", command: "worker --drop", state: "S", uid: 0, cpu: 4, mem_percent: 4, rss_kb: 40}]
    set ex_view to {processes: ex_rows, total_processes: 4, cpu_usage: 5, cpu_count: 2, memory: {total: 1000, used: 100, used_percent: 10}, time_text: "12:00:00"}
    set ex_python to sysmon_core.apply_process_options(ex_view, {exclude: "python", sort_field: "pid", sort_desc: no})
    expect length(ex_python.processes) to be 3
    expect ex_python.exclude to be "python"
    expect ex_python.matched_processes to be 3
    expect ex_python.excluded_processes to be 1
    expect ex_python.processes[0].pid to be 1
    expect ex_python.processes[1].pid to be 3
    expect ex_python.processes[2].pid to be 4
    set ex_combined to sysmon_core.apply_process_options(ex_view, {filter: "worker", exclude: "drop", sort_field: "pid", sort_desc: no})
    expect length(ex_combined.processes) to be 1
    expect ex_combined.processes[0].pid to be 3
    expect ex_combined.matched_processes to be 1
    expect ex_combined.excluded_processes to be 1
    set ex_all to sysmon_core.apply_process_options(ex_view, {exclude: "init", sort_field: "pid", sort_desc: no})
    expect length(ex_all.processes) to be 3
    expect ex_all.processes[0].pid to be 2
    set ex_none to sysmon_core.apply_process_options(ex_view, {exclude: "", sort_field: "pid", sort_desc: no})
    expect length(ex_none.processes) to be 4
    expect sysmon_core.exclude_processes("not a list", "x") to be []
    expect length(sysmon_core.exclude_processes(ex_rows, "")) to be 4
    set ex_state to sysmon_core.initial_state(10)
    set ex_state.color to no
    set ex_screen to sysmon_core.render_screen(ex_combined, ex_state)
    expect text.contains(ex_screen, "EXCLUDE drop") to be yes
    expect text.contains(ex_screen, "hidden 1") to be yes
end
test "sysmon: parse_args reads and trims --exclude forms"
    import sysmon_core
    set ex_equal to sysmon_core.parse_args(["--exclude=  python  "])
    expect ex_equal.exclude to be "python"
    expect length(ex_equal.errors) to be 0
    set ex_space to sysmon_core.parse_args(["--exclude", "worker"])
    expect ex_space.exclude to be "worker"
    expect length(ex_space.errors) to be 0
    set ex_short to sysmon_core.parse_args(["-x", "sh"])
    expect ex_short.exclude to be "sh"
    expect length(ex_short.errors) to be 0
    set ex_missing to sysmon_core.parse_args(["--exclude"])
    expect text.contains(text.join(ex_missing.errors, "; "), "missing value for --exclude") to be yes
    set ex_dump to json.parse(sysmon_core.dump_config(sysmon_core.parse_args(["--exclude=python"])))
    expect ex_dump.exclude to be "python"
    expect text.contains(sysmon_core.help_text(), "--exclude") to be yes
end
test "sysmon: malformed MemAvailable falls back to MemFree"
    import sysmon_core
    for each pma_doc in ["MemTotal: 1000 kB\nMemFree: 250 kB\nMemAvailable:\n", "MemTotal: 1000 kB\nMemFree: 250 kB\nMemAvailable: garbage\n", "MemTotal: 1000 kB\nMemFree: 250 kB\nMemAvailable: -5 kB\n", "MemTotal: 1000 kB\nMemFree: 250 kB\nMemAvailable: 12x kB\n"]
        set pma_memory to sysmon_core.parse_meminfo(pma_doc)
        expect pma_memory.available to be 250
        expect pma_memory.used to be 750
        expect pma_memory.used_percent to be 75
    end
    set pma_zero to sysmon_core.parse_meminfo("MemTotal: 1000 kB\nMemFree: 250 kB\nMemAvailable: 0 kB\n")
    expect pma_zero.available to be 0
    expect pma_zero.used to be 1000
end
test "sysmon: path_text_valid fails closed for non-text labels and malformed paths"
    import sysmon_core
    set ptv_ok to sysmon_core.path_text_valid("tests/fixtures/proc/stat", 123)
    expect ptv_ok.ok to be yes
    expect ptv_ok.path to be "tests/fixtures/proc/stat"
    set ptv_padded to sysmon_core.path_text_valid(" tests/fixtures/proc/stat ", "fixture")
    expect ptv_padded.ok to be no
    expect text.contains(ptv_padded.message, "whitespace") to be yes
    set ptv_tail to sysmon_core.path_text_valid("tests/fixtures/proc/stat ", "fixture")
    expect ptv_tail.ok to be no
    set ptv_label_record to sysmon_core.path_text_valid("", {bad: "label"})
    expect ptv_label_record.ok to be no
    expect ptv_label_record.path to be ""
    expect ptv_label_record.message to be "no path path given"
    set ptv_label_list to sysmon_core.path_text_valid(nothing, ["bad"])
    expect ptv_label_list.ok to be no
    expect ptv_label_list.message to be "no path path given"
    set ptv_ctrl to sysmon_core.path_text_valid("tests/fixtures/" + bytes.text([7]) + "x", "fixture")
    expect ptv_ctrl.ok to be no
    expect text.contains(ptv_ctrl.message, "control") to be yes
end
test "sysmon: parse_cmdline_limited enforces the byte cap on multibyte output"
    import sysmon_core
    set pcb_part to ""
    set pcb_i to 0
    while pcb_i < 6000
        set pcb_part to pcb_part + "漢"
        set pcb_i to pcb_i + 1
    end
    set pcb_cmd to sysmon_core.parse_cmdline_limited(pcb_part, 16384)
    expect pcb_cmd is not "" to be yes
    expect length(bytes.from_text(pcb_cmd)) <= 16384 to be yes
    expect length(pcb_cmd) <= 16384 to be yes
    set pcb_args to sysmon_core.parse_cmdline_limited("a" + bytes.text([0]) + pcb_part, 16384)
    expect length(bytes.from_text(pcb_args)) <= 16384 to be yes
    expect text.starts_with(pcb_args, "a ") to be yes
end
test "sysmon: Unicode denial covers categories, noncharacters and invisible selectors"
    import sysmon_core
    expect sysmon_core.display_codepoint_safe(888) to be no
    expect sysmon_core.display_codepoint_safe(64976) to be no
    expect sysmon_core.display_codepoint_safe(131070) to be no
    expect sysmon_core.display_codepoint_safe(1114111) to be no
    expect sysmon_core.display_codepoint_safe(847) to be no
    expect sysmon_core.display_codepoint_safe(4447) to be no
    expect sysmon_core.display_codepoint_safe(12644) to be no
    expect sysmon_core.display_codepoint_safe(65039) to be no
    expect sysmon_core.display_codepoint_safe(917760) to be no
    expect sysmon_core.display_codepoint_safe(113824) to be no
    expect sysmon_core.display_codepoint_safe(119155) to be no
    expect sysmon_core.display_codepoint_safe(769) to be yes
    expect sysmon_core.sanitize_display("\uFDD0", 10) to be "?"
    expect sysmon_core.sanitize_display("\uFE0F", 10) to be "?"
    expect sysmon_core.sanitize_display("\u034F", 10) to be "?"
    expect sysmon_core.sanitize_display("\u115F", 10) to be "?"
    expect sysmon_core.sanitize_display("e\u0301", 10) to be "e\u0301"
    set udw_vs16 to bytes.text([239, 184, 143])
    set udw_vs256 to bytes.text([243, 160, 132, 128])
    expect sysmon_core.char_display_width(udw_vs16) to be 0
    expect sysmon_core.char_display_width(udw_vs256) to be 0
    expect sysmon_core.text_display_width("a" + udw_vs16) to be 1
    expect sysmon_core.text_display_width("a" + udw_vs256) to be 1
end
test "sysmon: snapshot budget commits only after successful reads"
    import sysmon_core
    set sb_path to ""
    set sb_path_tp to ""
    try
        set sb_path to sysmon_core.unique_temp_path("/tmp/tmp-sysmon-txn-budget.txt", "t")
        set sb_path_tp to text.slice(sb_path, 5, length(sb_path) - 5)
        if files.exists(sb_path) is yes then
            files.delete(sb_path)
        end
        files.write(sb_path, "alpha\nbeta\n")
        set sb_fail_bytes to {remaining_bytes: 10, remaining_entries: 4, used_bytes: 0, used_entries: 0}
        set sb_failed to sysmon_core.read_proc_text_limited(sb_path, 100, "fixture", sb_fail_bytes, 0)
        expect sb_failed.ok to be no
        expect sb_failed.budget.remaining_bytes to be 10
        expect sb_failed.budget.remaining_entries to be 4
        expect sb_failed.budget.used_bytes to be 0
        expect sb_failed.budget.used_entries to be 0
        // Failed attempts still expose what they consumed so collectors can
        // charge repeated failures instead of letting them bypass the budget.
        expect sb_failed.attempt_budget.remaining_bytes < 10 to be yes
        expect sb_failed.attempt_budget.used_bytes > 0 to be yes
        expect sb_failed.attempt_budget.remaining_entries < 4 to be yes
        set sb_fail_entries to {remaining_bytes: 100, remaining_entries: 1, used_bytes: 0, used_entries: 0}
        set sb_entry_failed to sysmon_core.read_proc_text_limited(sb_path, 100, "fixture", sb_fail_entries, 0)
        expect sb_entry_failed.ok to be no
        expect sb_entry_failed.budget.remaining_bytes to be 100
        expect sb_entry_failed.budget.remaining_entries to be 1
        set sb_good to {remaining_bytes: 100, remaining_entries: 4, used_bytes: 0, used_entries: 0}
        set sb_ok to sysmon_core.read_proc_text_limited(sb_path, 100, "fixture", sb_good, 0)
        expect sb_ok.ok to be yes
        expect sb_ok.budget.remaining_bytes to be 89
        expect sb_ok.budget.remaining_entries to be 2
        expect sb_ok.budget.used_bytes to be 11
        expect sb_ok.budget.used_entries to be 2
        // Threading the committed budget only charges a second successful read.
        set sb_second to sysmon_core.read_proc_text_limited(sb_path, 100, "fixture", sb_ok.budget, 0)
        expect sb_second.ok to be yes
        expect sb_second.budget.remaining_bytes to be 78
        expect sb_second.budget.remaining_entries to be 0
        expect sb_second.budget.used_bytes to be 22
        expect sb_second.budget.used_entries to be 4
        files.delete(sb_path)
        set sb_process_budget to {remaining_bytes: 1000, remaining_entries: 10, used_bytes: 0, used_entries: 0}
        set sb_process_result to sysmon_core.read_process_from_budget_result("tests/fixtures/proc", "2", sb_process_budget)
        expect sb_process_result.ok to be no
        expect sb_process_result.budget.remaining_bytes to be 1000
        expect sb_process_result.budget.remaining_entries to be 10
        expect sb_process_result.budget.used_bytes to be 0
        expect sb_process_result.budget.used_entries to be 0
        // A process read that starts consuming bytes and then fails reports an
        // attempted charge even though its transactional budget is rolled back.
        set sb_tiny_process_budget to {remaining_bytes: 32, remaining_entries: 10, used_bytes: 0, used_entries: 0}
        set sb_tiny_process to sysmon_core.read_process_from_budget_result("tests/fixtures/proc", "1", sb_tiny_process_budget)
        expect sb_tiny_process.ok to be no
        expect sb_tiny_process.budget.remaining_bytes to be 32
        expect sb_tiny_process.budget.used_bytes to be 0
        expect sb_tiny_process.attempt_budget.remaining_bytes to be 0
        expect sb_tiny_process.attempt_budget.used_bytes > 0 to be yes
        expect sb_tiny_process.attempt_budget.used_entries > 0 to be yes
        // list_processes_checked_budget commits failed-attempt charges so repeated
        // failing process reads drain and eventually stop on the budget.
        set sb_list_tiny to sysmon_core.list_processes_checked_budget("tests/fixtures/proc", sb_tiny_process_budget)
        expect sb_list_tiny.ok to be yes
        expect length(sb_list_tiny.processes) to be 0
        expect sb_list_tiny.budget_hit to be yes
        expect sb_list_tiny.degraded to be yes
        expect sb_list_tiny.budget.remaining_bytes to be 0
        expect sb_list_tiny.budget.used_bytes > 0 to be yes
        expect sb_list_tiny.budget.used_entries > 0 to be yes
        set sb_list_budget to {remaining_bytes: 10000, remaining_entries: 100, used_bytes: 0, used_entries: 0}
        set sb_list to sysmon_core.list_processes_checked_budget("tests/fixtures/proc", sb_list_budget)
        expect sb_list.ok to be yes
        expect length(sb_list.processes) to be 1
        expect sb_list.budget.remaining_bytes < 10000 to be yes
        expect sb_list.budget.used_bytes > 0 to be yes
        expect sb_list.budget.used_entries > 0 to be yes
    finally
        if sb_path_tp is not "" then
            for each tpc122_clean_name in path.list("/tmp")
                set tpc122_delete to no
                if sb_path_tp is not "" and text.starts_with(tpc122_clean_name, sb_path_tp) then
                    set tpc122_delete to yes
                end
                if tpc122_delete is yes then
                    files.delete("/tmp/" + tpc122_clean_name)
                end
            end
        end
    end
end
test "sysmon: malformed process fields fail closed without inventing values"
    import sysmon_core
    set mpf_status to sysmon_core.parse_process_status("Name: weird\nUid: garbage\nVmRSS: nope kB\nThreads: x\n")
    expect mpf_status.name to be "weird"
    expect mpf_status.uid to be -1
    expect mpf_status.rss_kb to be 0
    expect mpf_status.threads to be 0
    expect sysmon_core.baseline_valid({cpu: {total: 10, idle: 5, iowait: 1}, processes: [{pid: 1, cpu_ticks: 5, starttime: 0}]}) to be yes
    expect sysmon_core.baseline_valid({cpu: {total: 10, idle: 5, iowait: 1}, processes: [{pid: 1, cpu_ticks: 5, starttime: 1.5}]}) to be no
    expect sysmon_core.baseline_valid({cpu: {total: 10, idle: 5, iowait: 1}, processes: [{pid: 1, cpu_ticks: 5, starttime: -1}]}) to be no
    expect sysmon_core.same_process_identity({pid: 1, starttime: 0}, {pid: 1, starttime: 0}) to be yes
    expect sysmon_core.same_process_identity({pid: 1, starttime: 0}, {pid: 1, starttime: 1}) to be no
    expect sysmon_core.same_process_identity({pid: 1, starttime: -1}, {pid: 1, starttime: -1}) to be no
    expect sysmon_core.same_process_identity({pid: 1, starttime: 1.5}, {pid: 1, starttime: 1.5}) to be no
    expect sysmon_core.same_process_identity({pid: 1, starttime: 5}, {pid: 1, starttime: 5}) to be yes
end
// ---- Review hardening: unlimited display contract, serialization and parser bounds ----
test "sysmon hardening: display sanitization honors unlimited width beyond 8192 codepoints"
    import sysmon_core
    set rv_long to "a"
    while length(rv_long) < 9000
        set rv_long to rv_long + rv_long
    end
    set rv_long to text.slice(rv_long, 0, 9000)
    expect length(rv_long) >= 9000 to be yes
    set rv_clean to sysmon_core.sanitize_display(rv_long, 0)
    expect length(rv_clean) to be length(rv_long)
    expect sysmon_core.text_display_width(rv_long) to be length(rv_long)
    set rv_capped to sysmon_core.sanitize_display(rv_long, 9000)
    expect length(rv_capped) to be 9000
    expect sysmon_core.text_display_width(rv_capped) to be 9000
    set rv_escape to bytes.text([27])
    expect sysmon_core.sanitize_display(rv_long + rv_escape, 0) to be rv_long + "?"
    expect sysmon_core.sanitize_display("  keep  ", 0) to be "  keep  "
    // Unlimited widths are still capped at a deterministic public-input cap,
    // so hostile callers cannot force unbounded scans or allocations.
    set rv_huge to rv_long + rv_long
    expect length(rv_huge) > 10000 to be yes
    expect length(sysmon_core.sanitize_display(rv_huge, 0)) to be 10000
    expect length(sysmon_core.slice_display_width(rv_huge, 100000)) to be 10000
    expect sysmon_core.sanitize_display("abc", 100000) to be "abc"
    expect sysmon_core.slice_display_width("abc", 100000) to be "abc"
    expect sysmon_core.slice_display_width("abc", 0) to be ""
    expect sysmon_core.slice_display_width("abc", -5) to be ""
    expect sysmon_core.slice_display_width("abc", 2.9) to be "ab"
end
test "sysmon hardening: sanitize_display rejects hostile large nested and cyclic records"
    import sysmon_core
    set rv_big to "x"
    while length(rv_big) < 4000
        set rv_big to rv_big + rv_big
    end
    set rv_record to {name: rv_big, count: 1}
    expect sysmon_core.sanitize_display(rv_record, 0) to be ""
    expect sysmon_core.sanitize_display(rv_record, 10) to be ""
    expect sysmon_core.sanitize_display([rv_big], 0) to be ""
    set rv_nested to "leaf"
    set rv_depth to 0
    while rv_depth < 50
        set rv_nested to [rv_nested]
        set rv_depth to rv_depth + 1
    end
    expect sysmon_core.sanitize_display(rv_nested, 0) to be ""
    set rv_cycle to {label: "loop"}
    set rv_cycle.self to rv_cycle
    expect sysmon_core.sanitize_display(rv_cycle, 0) to be ""
    expect sysmon_core.sanitize_display(rv_cycle, 20) to be ""
end
test "sysmon hardening: split_key_value survives colon bombs without building all segments"
    import sysmon_core
    set rv_colons to ":"
    while length(rv_colons) < 20000
        set rv_colons to rv_colons + rv_colons
    end
    set rv_bomb to "key:" + rv_colons + "tail"
    set rv_pair to sysmon_core.split_key_value(rv_bomb)
    expect rv_pair.key to be "key"
    expect rv_pair.value to be rv_colons + "tail"
    expect length(rv_pair.value) to be length(rv_colons) + 4
    set rv_trimmed to sysmon_core.split_key_value("  key  :  value  :  more  ")
    expect rv_trimmed.key to be "key"
    expect rv_trimmed.value to be "value  :  more"
    expect sysmon_core.split_key_value(":") to be {key: "", value: ""}
end
test "sysmon hardening: path raw byte validation shares the UTF-8 decoder and rejects malformed sequences"
    import sysmon_core
    expect sysmon_core.path_raw_bytes_valid(bytes.from_text("tests/fixtures/proc/stat"), "fixture").ok to be yes
    expect sysmon_core.path_raw_bytes_valid(bytes.from_text("/tmp/é/ckpt"), "fixture").ok to be yes
    expect sysmon_core.path_raw_bytes_valid("not bytes", "fixture").ok to be no
    expect sysmon_core.path_raw_bytes_valid([65, 256], "fixture").ok to be no
    expect sysmon_core.path_raw_bytes_valid([128], "fixture").ok to be no
    expect sysmon_core.path_raw_bytes_valid([192, 128], "fixture").ok to be no
    expect sysmon_core.path_raw_bytes_valid([193, 191], "fixture").ok to be no
    expect sysmon_core.path_raw_bytes_valid([224, 128, 128], "fixture").ok to be no
    expect sysmon_core.path_raw_bytes_valid([237, 160, 128], "fixture").ok to be no
    expect sysmon_core.path_raw_bytes_valid([244, 144, 128, 128], "fixture").ok to be no
    expect sysmon_core.path_raw_bytes_valid([245, 128, 128, 128], "fixture").ok to be no
    expect sysmon_core.path_raw_bytes_valid([226, 130], "fixture").ok to be no
    expect sysmon_core.path_raw_bytes_valid([65, 0], "fixture").ok to be no
    expect sysmon_core.path_raw_bytes_valid([65, 127], "fixture").ok to be no
    expect sysmon_core.path_raw_bytes_valid([194, 133], "fixture").ok to be no
    expect text.contains(sysmon_core.path_raw_bytes_valid([194, 133], "fixture").message, "control") to be yes
    set rv_nul_path to "tests/fixtures/proc/" + bytes.text([0]) + "stat"
    set rv_nul to sysmon_core.path_text_valid(rv_nul_path, "fixture")
    expect rv_nul.ok to be no
    expect text.contains(rv_nul.message, "control") to be yes
    set rv_del_path to "tests/fixtures/proc/" + bytes.text([127]) + "stat"
    set rv_del to sysmon_core.path_text_valid(rv_del_path, "fixture")
    expect rv_del.ok to be no
    expect text.contains(rv_del.message, "control") to be yes
    set rv_c1_low to sysmon_core.path_text_valid("tests/fixtures/" + "\u0080" + "x", "fixture")
    expect rv_c1_low.ok to be no
    expect text.contains(rv_c1_low.message, "control") to be yes
    set rv_c1_high to sysmon_core.path_text_valid("tests/fixtures/" + "\u009f" + "x", "fixture")
    expect rv_c1_high.ok to be no
    expect text.contains(rv_c1_high.message, "control") to be yes
    set rv_space_tail to sysmon_core.path_text_valid("tests/fixtures/proc/stat   ", "fixture")
    expect rv_space_tail.ok to be no
    expect text.contains(rv_space_tail.message, "whitespace") to be yes
    set rv_space_lead to sysmon_core.path_text_valid(" tests/fixtures/proc/stat", "fixture")
    expect rv_space_lead.ok to be no
    set rv_ws_ctrl to sysmon_core.path_text_valid("tests/fixtures/proc/stat" + bytes.text([32, 7]), "fixture")
    expect rv_ws_ctrl.ok to be no
    expect text.contains(rv_ws_ctrl.message, "control") to be yes
end
test "sysmon hardening: isolated fixture paths keep independent cleanup prefixes"
    import sysmon_core
    set rv_p1 to ""
    set rv_p1_tp to ""
    set rv_p2 to ""
    set rv_p2_tp to ""
    try
        set rv_p1 to sysmon_core.unique_temp_path("/tmp/tmp-sysmon-parallel", "t")
        set rv_p1_tp to text.slice(rv_p1, 5, length(rv_p1) - 5)
        files.write(rv_p1, "one\n")
        expect files.exists(rv_p1) to be yes
        set rv_p2 to sysmon_core.unique_temp_path("/tmp/tmp-sysmon-parallel", "t")
        set rv_p2_tp to text.slice(rv_p2, 5, length(rv_p2) - 5)
        expect rv_p2 is not rv_p1 to be yes
        files.write(rv_p2, "two\n")
        set rv_prefix1 to text.slice(rv_p1, 5, length(rv_p1) - 5)
        for each rv_name in path.list("/tmp")
            if text.starts_with(rv_name, rv_prefix1) then
                files.delete("/tmp/" + rv_name)
            end
        end
        expect files.exists(rv_p1) to be no
        expect files.exists(rv_p2) to be yes
        expect files.read(rv_p2) to be "two\n"
        files.delete(rv_p2)
    finally
        if rv_p1_tp is not "" or rv_p2_tp is not "" then
            for each tpc128_clean_name in path.list("/tmp")
                set tpc128_delete to no
                if rv_p1_tp is not "" and text.starts_with(tpc128_clean_name, rv_p1_tp) then
                    set tpc128_delete to yes
                end
                if rv_p2_tp is not "" and text.starts_with(tpc128_clean_name, rv_p2_tp) then
                    set tpc128_delete to yes
                end
                if tpc128_delete is yes then
                    files.delete("/tmp/" + tpc128_clean_name)
                end
            end
        end
    end
end

// ---- Review fixes: grapheme width, bounded splitting, early stat cap ----
test "sysmon: display width treats flag pairs and emoji modifiers as graphemes"
    import sysmon_core
    set gf_flag to "🇺🇸"
    set gf_thumb to "👍🏽"
    expect length(gf_flag) to be 2
    expect length(gf_thumb) to be 2
    expect sysmon_core.char_display_width("🇺") to be 2
    expect sysmon_core.char_display_width("🏽") to be 0
    expect sysmon_core.text_display_width(gf_flag) to be 2
    expect sysmon_core.text_display_width(gf_thumb) to be 2
    expect sysmon_core.text_display_width(gf_flag + gf_flag) to be 4
    expect sysmon_core.sanitize_display(gf_flag, 2) to be gf_flag
    expect sysmon_core.sanitize_display(gf_thumb, 2) to be gf_thumb
    expect sysmon_core.slice_display_width(gf_flag, 1) to be ""
    expect sysmon_core.slice_display_width(gf_flag, 2) to be gf_flag
    expect sysmon_core.slice_display_width(gf_thumb, 2) to be gf_thumb
    expect sysmon_core.slice_display_width(gf_flag + "xyz", 3) to be gf_flag + "x"
end
test "sysmon: oversized stat lines are rejected before index scanning"
    import sysmon_core
    set el_big to text.pad("x", 131073, "x")
    set el_line to "1 (" + el_big + ") S 1 2 3"
    expect sysmon_core.parse_process_stat(1, el_line) is nothing to be yes
    set el_unterminated to "1 (" + el_big
    expect sysmon_core.parse_process_stat(1, el_unterminated) is nothing to be yes
end
test "sysmon: token splitting and loadavg parsing stay bounded on hostile delimiters"
    import sysmon_core
    set bs_lines to "a\n"
    set bs_spaces to "a "
    set bs_i to 0
    while bs_i < 13
        set bs_lines to bs_lines + bs_lines
        set bs_spaces to bs_spaces + bs_spaces
        set bs_i to bs_i + 1
    end
    expect sysmon_core.split_lines(bs_lines) to be []
    expect sysmon_core.split_words(bs_spaces) to be []
    set bs_long_line to text.pad("x", 131073, "x")
    expect sysmon_core.split_lines(bs_long_line) to be []
    expect sysmon_core.parse_loadavg("1 2 3 " + text.pad("9", 40, "9") + "/4 5").running to be 0
    expect sysmon_core.parse_loadavg("1 2 3 " + text.pad("9", 40, "9") + "/4 5").total_tasks to be 0
    expect sysmon_core.parse_loadavg("1 2 3 2/4/5 6").running to be 0
    expect sysmon_core.parse_loadavg("1 2 3 2/4 6").running to be 2
    expect sysmon_core.parse_loadavg("1 2 3 2/4 6").total_tasks to be 4
end
test "sysmon: bounded directory listing caps returned entries and reports truncation"
    import sysmon_core
    set bd_listing to sysmon_core.list_directory_bounded_with("tests/fixtures/proc", 1, no)
    expect bd_listing.ok to be yes
    expect bd_listing.truncated to be yes
    expect length(bd_listing.names) to be 1
    expect bd_listing.count > 1 to be yes
    expect sysmon_core.list_directory_bounded_with("tests/fixtures/proc", 0, no).ok to be no
end
test "sysmon: authenticated checkpoints reject deeply nested JSON before parsing"
    import sysmon_core
    set cd_key to "sysmon-test-checkpoint-depth-key-0123456789abcdef"
    set cd_deep_body to "{\"a\":"
    set cd_i to 0
    while cd_i < 20
        set cd_deep_body to cd_deep_body + "["
        set cd_i to cd_i + 1
    end
    set cd_deep_body to cd_deep_body + "0"
    set cd_i to 0
    while cd_i < 20
        set cd_deep_body to cd_deep_body + "]"
        set cd_i to cd_i + 1
    end
    set cd_deep_body to cd_deep_body + "}"
    set cd_line to sysmon_core.format_checkpoint_body_with_key(cd_deep_body, cd_key)
    expect cd_line is not "" to be yes
    set cd_deep to sysmon_core.decode_checkpoint_line_with_key(cd_line, yes, cd_key)
    expect cd_deep.ok to be no
    expect text.contains(cd_deep.message, "deeply nested") to be yes
    set cd_ok_body to "{\"a\":[[1]]}"
    set cd_ok_line to sysmon_core.format_checkpoint_body_with_key(cd_ok_body, cd_key)
    set cd_ok to sysmon_core.decode_checkpoint_line_with_key(cd_ok_line, yes, cd_key)
    expect cd_ok.ok to be yes
    set cd_large to "{\"a\":\"" + text.pad("x", 901000, "x") + "\"}"
    expect sysmon_core.json_nesting_bounded(cd_large, 16) to be yes
end
test "sysmon: --repair requires the instance lock and refuses --no-lock"
    import sysmon_core
    set isom19_state to ""
    set isom19_state_tp to ""
    try
        set isom19_state to sysmon_core.unique_temp_path("/tmp/tmp-sysmon-m19-state", "t")
        set isom19_state_tp to text.slice(isom19_state, 5, length(isom19_state) - 5)
        set isom19_key to isom19_state + ".key"
        expect sysmon_core.checkpoint_set_path_overrides(isom19_state, isom19_key).ok to be yes
        set rl_bad to sysmon_core.parse_args(["--repair", "--no-lock", "--history", "state.ckpt"])
        expect length(rl_bad.errors) > 0 to be yes
        expect text.contains(text.join(rl_bad.errors, "; "), "instance lock") to be yes
        set rl_bad2 to sysmon_core.parse_args(["--no-lock", "--repair"])
        expect text.contains(text.join(rl_bad2.errors, "; "), "instance lock") to be yes
        set rl_noop to sysmon_core.repair_history({repair: no, history: "none.ckpt"})
        expect rl_noop.ok to be yes
        expect rl_noop.restored to be no
        set rl_default to sysmon_core.repair_history({repair: yes, history: "none.ckpt", use_lock: yes})
        expect rl_default.ok to be no
        expect text.contains(rl_default.message, "instance lock") to be yes
        set rl_nolock to sysmon_core.repair_history({repair: yes, history: "none.ckpt", use_lock: no})
        expect rl_nolock.ok to be no
        expect text.contains(rl_nolock.message, "no-lock") to be yes
        set rl_unacq to sysmon_core.repair_history_with_lock({repair: yes, history: "none.ckpt", use_lock: yes}, nothing)
        expect rl_unacq.ok to be no
        expect text.contains(rl_unacq.message, "instance lock") to be yes
        set rl_false to sysmon_core.repair_history_with_lock({repair: yes, history: "none.ckpt", use_lock: yes}, {acquired: no})
        expect rl_false.ok to be no
        set rl_held to sysmon_core.repair_history_with_lock({repair: yes, history: "none.ckpt", use_lock: yes}, {acquired: yes})
        expect rl_held.ok to be no
        expect text.contains(rl_held.message, "backup not found") to be yes
        set rl_cli_nolock to sysmon_core.main_with_args(["--repair", "--no-lock", "--no-history", "--proc-root=tests/fixtures/proc"])
        expect rl_cli_nolock.ok to be no
        expect rl_cli_nolock.status to be 2
        expect text.contains(rl_cli_nolock.message, "instance lock") to be yes
        set rl_cli_unheld to sysmon_core.main_with_args(["--repair", "--no-history", "--proc-root=tests/fixtures/proc"])
        expect rl_cli_unheld.ok to be no
        expect rl_cli_unheld.status to be 1
        expect text.contains(rl_cli_unheld.message, "instance lock") to be yes
    finally
        sysmon_core.checkpoint_clear_path_overrides()
        if isom19_state_tp is not "" then
            for each tpc134_clean_name in path.list("/tmp")
                set tpc134_delete to no
                if isom19_state_tp is not "" and text.starts_with(tpc134_clean_name, isom19_state_tp) then
                    set tpc134_delete to yes
                end
                if tpc134_delete is yes then
                    files.delete("/tmp/" + tpc134_clean_name)
                end
            end
        end
    end
end
test "sysmon: CLI main_with_args runs version, validation and one-shot output"
    import sysmon_core
    set cli_version to sysmon_core.main_with_args(["--version"])
    expect cli_version.ok to be yes
    expect cli_version.status to be 0
    expect cli_version.output to be "sysmon 0.2.0"
    set cli_bad to sysmon_core.main_with_args(["--bogus"])
    expect cli_bad.ok to be no
    expect cli_bad.status to be 2
    expect text.contains(cli_bad.message, "unknown option") to be yes
    set cli_once to sysmon_core.main_with_args(["--once", "--json", "--no-history", "--no-lock", "--proc-root=tests/fixtures/proc"])
    expect cli_once.ok to be yes
    expect cli_once.status to be 0
    expect length(cli_once.output) > 0 to be yes
    set cli_parsed to json.parse(cli_once.output)
    expect is_record(cli_parsed) to be yes
    expect cli_parsed.total_processes > 0 to be yes
    set cli_tail to "    export all\nend\n\nsysmon_core.main()\n"
    expect text.ends_with(files.read("src/sysmon.rb"), cli_tail) to be yes
    expect text.ends_with(files.read("src/sysmon.rbl"), cli_tail) to be yes
    expect text.ends_with(files.read("src/modules/sysmon_core.rb"), "sysmon_core.main()\n") to be no
end
test "sysmon: canonical rbl tests and rb mirrors stay byte-identical"
    import sysmon_core
    set dr_core to files.read("src/modules/sysmon_core.rb")
    set dr_tail to "    export all\nend\n\nsysmon_core.main()\n"
    set dr_rbl to files.read("src/sysmon.rbl")
    set dr_rb to files.read("src/sysmon.rb")
    expect text.ends_with(dr_rbl, dr_core + dr_tail) to be yes
    expect text.ends_with(dr_rb, dr_core + dr_tail) to be yes
    expect text.contains(dr_rbl, "import sysmon_core") to be no
    expect text.contains(dr_rb, "import sysmon_core") to be no
    set dr_rbl_count to 0
    for each dr_name in path.list("tests")
        if text.ends_with(dr_name, "_test.rbl") then
            set dr_rbl_count to dr_rbl_count + 1
            set dr_mirror to text.slice(dr_name, 0, length(dr_name) - 4) + ".rb"
            expect files.exists("tests/" + dr_mirror) to be yes
            expect files.read("tests/" + dr_name) to be files.read("tests/" + dr_mirror)
        else if text.ends_with(dr_name, "_test.rb") and dr_name is not "sysmon_test.rb" then
            set dr_canon to text.slice(dr_name, 0, length(dr_name) - 3) + ".rbl"
            expect files.exists("tests/" + dr_canon) to be yes
        end
    end
    expect dr_rbl_count >= 2 to be yes
    set dr_caps to sysmon_core.path_race_capabilities()
    expect dr_caps.release_blocker to be yes
    expect dr_caps.release_blocked to be yes
    expect dr_caps.release_ready to be no
    expect text.contains(dr_caps.message, "release blocker") to be yes
    expect text.contains(files.read("../../docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md"), "SYS-010") to be yes
end
