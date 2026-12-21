// Btop-rb tests: fixture-driven parser, sparkline, history, and render checks
// with deterministic fixture proc trees (no machine-specific live values).
test "btop: split_words trims tabs and drops empty fields"
    import btop_core
    set words to btop_core.split_words("  cpu\t1   2\t\t3  ")
    expect words to be ["cpu", "1", "2", "3"]
    expect btop_core.split_words("   ") to be []
end
test "btop: split_key_value separates a meminfo line"
    import btop_core
    set pair to btop_core.split_key_value("MemAvailable:\t   512 kB")
    expect pair.key to be "MemAvailable"
    expect pair.value to be "512 kB"
    set missing to btop_core.split_key_value("no separator here")
    expect missing.key to be ""
    expect missing.value to be ""
end
test "btop: parse_cpu_line reads every counter and totals them"
    import btop_core
    set cpu to btop_core.parse_cpu_line("cpu  100 20 30 400 50 5 6 7 8 9")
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
test "btop: parse_cpu_line fills missing counters with zero"
    import btop_core
    set cpu to btop_core.parse_cpu_line("cpu 5")
    expect cpu.user to be 5
    expect cpu.idle to be 0
    expect cpu.total to be 5
    expect cpu.invalid to be yes
end
test "btop: cpu_usage measures busy time between two samples"
    import btop_core
    set before to btop_core.parse_cpu_line("cpu 10 0 10 70 10 0 0 0 0 0")
    set after to btop_core.parse_cpu_line("cpu 20 0 20 140 20 0 0 0 0 0")
    expect before.total to be 100
    expect after.total to be 200
    expect btop_core.cpu_usage(before, after) to be 20
end
test "btop: cpu_usage is zero when no ticks passed"
    import btop_core
    set before to btop_core.parse_cpu_line("cpu 10 0 10 70 10 0 0 0 0 0")
    expect btop_core.cpu_usage(before, before) to be 0
end
test "btop: parse_cpu_lines separates the aggregate from per-core rows"
    import btop_core
    set lines to ["cpu  1 2 3 4", "cpu0 1 2 3 4", "cpu1 5 6 7 8", "intr 0"]
    set parsed to btop_core.parse_cpu_lines(lines)
    expect parsed.aggregate.name to be "cpu"
    expect length(parsed.cores) to be 2
    expect parsed.cores[0].name to be "cpu0"
    expect parsed.cores[1].name to be "cpu1"
    expect parsed.cores[1].total to be 26
end
test "btop: core_usages pairs cores by name and zeroes new cores"
    import btop_core
    set previous to [btop_core.parse_cpu_line("cpu0 10 0 10 70 10 0 0 0 0 0")]
    set current to [btop_core.parse_cpu_line("cpu0 20 0 20 140 20 0 0 0 0 0"), btop_core.parse_cpu_line("cpu1 1 1 1 1 1 1 1 1 1 1")]
    set usages to btop_core.core_usages(previous, current)
    expect length(usages) to be 2
    expect usages[0].name to be "cpu0"
    expect usages[0].usage to be 20
    expect usages[1].name to be "cpu1"
    expect usages[1].usage to be 0
end
test "btop: parse_meminfo computes used, cache and swap pressure"
    import btop_core
    set text to "MemTotal:       1000 kB\nMemFree:         100 kB\nMemAvailable:    400 kB\nBuffers:          50 kB\nCached:          100 kB\nSReclaimable:     30 kB\nShmem:            10 kB\nSwapTotal:       500 kB\nSwapFree:        300 kB\n"
    set memory to btop_core.parse_meminfo(text)
    expect memory.total to be 1000
    expect memory.free to be 100
    expect memory.available to be 400
    expect memory.buffers to be 50
    expect memory.cached to be 100
    expect memory.sreclaimable to be 30
    expect memory.shmem to be 10
    expect memory.used to be 600
    expect memory.used_percent to be 60
    expect memory.available_percent to be 40
    expect memory.cache to be 170
    expect memory.swap_total to be 500
    expect memory.swap_free to be 300
    expect memory.swap_used to be 200
    expect memory.swap_percent to be 40
end
test "btop: parse_meminfo falls back to MemFree without MemAvailable"
    import btop_core
    set text to "MemTotal: 1000 kB\nMemFree: 250 kB\n"
    set memory to btop_core.parse_meminfo(text)
    expect memory.available to be 250
    expect memory.used to be 750
    expect memory.used_percent to be 75
    expect memory.swap_percent to be 0
end
test "btop: parse_meminfo leaves an empty document at zero"
    import btop_core
    set memory to btop_core.parse_meminfo("")
    expect memory.total to be 0
    expect memory.used to be 0
    expect memory.cache to be 0
    expect memory.used_percent to be 0
    expect memory.swap_percent to be 0
end
test "btop: parse_meminfo clamps percentages when available exceeds total"
    import btop_core
    set memory to btop_core.parse_meminfo("MemTotal: 1000 kB\nMemAvailable: 2000 kB\nSwapTotal: 500 kB\nSwapFree: 900 kB\n")
    expect memory.used to be 0
    expect memory.used_percent to be 0
    expect memory.available_percent to be 100
    expect memory.swap_used to be 0
    expect memory.swap_percent to be 0
end
test "btop: parse_loadavg reads averages, task counts and last pid"
    import btop_core
    set load to btop_core.parse_loadavg("0.42 0.31 0.20 2/345 12345")
    expect load.one to be 0.42
    expect load.five to be 0.31
    expect load.fifteen to be 0.2
    expect load.running to be 2
    expect load.total_tasks to be 345
    expect load.last_pid to be 12345
end
test "btop: parse_loadavg handles an empty document"
    import btop_core
    set load to btop_core.parse_loadavg("")
    expect load.one to be 0
    expect load.running to be 0
    expect load.total_tasks to be 0
end
test "btop: parse_uptime splits seconds into days, hours and minutes"
    import btop_core
    set up to btop_core.parse_uptime("12345.67 987.65")
    expect up.seconds to be 12345.67
    expect up.days to be 0
    expect up.hours to be 3
    expect up.minutes to be 25
    expect up.text to be "3h 25m"
end
test "btop: format_duration covers seconds through days"
    import btop_core
    expect btop_core.format_duration(0) to be "0s"
    expect btop_core.format_duration(45) to be "45s"
    expect btop_core.format_duration(90) to be "1m 30s"
    expect btop_core.format_duration(3700) to be "1h 1m"
    expect btop_core.format_duration(90061) to be "1d 1h 1m"
    expect btop_core.format_duration(-5) to be "0s"
end
test "btop: number formatting is stable"
    import btop_core
    expect btop_core.format_decimal(12.345, 1) to be "12.3"
    expect btop_core.format_decimal(0.5, 1) to be "0.5"
    expect btop_core.format_decimal(99.99, 1) to be "100"
    expect btop_core.format_size(0) to be "0 kB"
    expect btop_core.format_size(512) to be "512 kB"
    expect btop_core.format_size(2048) to be "2 MB"
    expect btop_core.format_size(1048576) to be "1 GB"
    expect btop_core.format_size(1572864) to be "1.5 GB"
end
test "btop: level_for maps percentages onto eight block levels"
    import btop_core
    expect btop_core.level_for(-10) to be 0
    expect btop_core.level_for(0) to be 0
    expect btop_core.level_for(12.5) to be 1
    expect btop_core.level_for(50) to be 4
    expect btop_core.level_for(99) to be 7
    expect btop_core.level_for(100) to be 7
    expect btop_core.level_for(150) to be 7
end
test "btop: sparkline pads, scales and keeps the newest samples"
    import btop_core
    expect btop_core.sparkline([], 3) to be "   "
    expect btop_core.sparkline([0], 3) to be "  ▁"
    expect btop_core.sparkline([0, 50, 100], 5) to be "  ▁▅█"
    expect btop_core.sparkline([100, 100, 100, 100, 100], 2) to be "██"
    expect btop_core.sparkline([0, 100], 0) to be ""
end
test "btop: ascii_sparkline uses the ascii ramp"
    import btop_core
    expect btop_core.ascii_sparkline([0, 50, 100], 3) to be ".+@"
    expect btop_core.sparkline_for([50], 1, "ascii") to be "+"
    expect btop_core.sparkline_for([50], 1, "block") to be "▅"
end
test "btop: bar and fit stay inside their widths"
    import btop_core
    expect btop_core.bar(0, 4) to be "----"
    expect btop_core.bar(50, 10) to be "=====-----"
    expect btop_core.bar(100, 4) to be "===="
    expect btop_core.bar(150, 4) to be "===="
    expect btop_core.bar(50, 0) to be ""
    expect btop_core.fit("hello", 3) to be "hel"
    expect btop_core.fit("a", 3) to be "a  "
    expect btop_core.fit("a", 0) to be ""
    expect btop_core.fit_right("1", 4) to be "   1"
end
test "btop: append_sample keeps only the requested window"
    import btop_core
    set values to btop_core.append_sample([], 5, 2)
    expect values to be [5]
    set values to btop_core.append_sample(values, 6, 2)
    expect values to be [5, 6]
    set values to btop_core.append_sample(values, 7, 2)
    expect values to be [6, 7]
    set clamped to btop_core.append_sample([], 5, -2)
    expect clamped to be [5]
    set zeroed to btop_core.append_sample([1, 2], 3, 0)
    expect zeroed to be [3]
end
test "btop: initial_history starts empty with a minimum capacity"
    import btop_core
    set history to btop_core.initial_history(4)
    expect history.capacity to be 4
    expect history.cpu to be []
    expect history.mem to be []
    expect history.swap to be []
    expect history.cores to be []
    expect btop_core.initial_history(0).capacity to be 1
end
test "btop: update_history trims samples and tracks named cores"
    import btop_core
    set history to btop_core.initial_history(3)
    set history to btop_core.update_history(history, 10, 20, 30, [{name: "cpu0", usage: 5}])
    set history to btop_core.update_history(history, 11, 21, 31, [{name: "cpu0", usage: 6}])
    set history to btop_core.update_history(history, 12, 22, 32, [{name: "cpu0", usage: 7}])
    expect history.cpu to be [10, 11, 12]
    expect history.mem to be [20, 21, 22]
    expect history.swap to be [30, 31, 32]
    expect length(history.cores) to be 1
    expect history.cores[0].name to be "cpu0"
    expect history.cores[0].values to be [5, 6, 7]
    set history to btop_core.update_history(history, 13, 23, 33, [{name: "cpu1", usage: 8}])
    expect history.cpu to be [11, 12, 13]
    expect length(history.cores) to be 1
    expect history.cores[0].name to be "cpu1"
    expect history.cores[0].values to be [8]
end
test "btop: update_history keeps every core in order across samples"
    import btop_core
    set history to btop_core.initial_history(2)
    set history to btop_core.update_history(history, 1, 2, 3, [{name: "cpu0", usage: 4}, {name: "cpu1", usage: 5}])
    expect length(history.cores) to be 2
    expect history.cores[0].name to be "cpu0"
    expect history.cores[0].values to be [4]
    expect history.cores[1].name to be "cpu1"
    expect history.cores[1].values to be [5]
    set history to btop_core.update_history(history, 2, 3, 4, [{name: "cpu0", usage: 6}, {name: "cpu1", usage: 7}])
    expect history.cores[0].values to be [4, 6]
    expect history.cores[1].values to be [5, 7]
end
test "btop: core_values finds a history and handles a miss"
    import btop_core
    set histories to [{name: "cpu0", values: [1, 2]}, {name: "cpu1", values: [3]}]
    expect btop_core.core_values(histories, "cpu1") to be [3]
    expect btop_core.core_values(histories, "cpu9") to be []
end
test "btop: build_view joins CPU, memory and core deltas into history"
    import btop_core
    set before_cpu to btop_core.parse_cpu_line("cpu 10 0 10 70 10 0 0 0 0 0")
    set after_cpu to btop_core.parse_cpu_line("cpu 20 0 20 140 20 0 0 0 0 0")
    set before_core to btop_core.parse_cpu_line("cpu0 5 0 5 40 0 0 0 0 0 0")
    set after_core to btop_core.parse_cpu_line("cpu0 10 0 10 80 0 0 0 0 0 0")
    set previous to {cpu: before_cpu, cores: [before_core], cpu_count: 1, memory: {used_percent: 40, swap_percent: 10}, load: {one: 0, five: 0, fifteen: 0, running: 0, total_tasks: 0, last_pid: 0}, uptime: {seconds: 1, text: "1s"}, time_text: "12:00:00"}
    set current to {cpu: after_cpu, cores: [after_core], cpu_count: 1, memory: {used_percent: 60, swap_percent: 20}, load: {one: 1, five: 1, fifteen: 1, running: 2, total_tasks: 3, last_pid: 4}, uptime: {seconds: 2, text: "2s"}, time_text: "12:00:01"}
    set view to btop_core.build_view(previous, current, btop_core.initial_history(3))
    expect view.cpu_usage to be 20
    expect view.cpu_count to be 1
    expect view.total_cores to be 1
    expect view.cores[0].name to be "cpu0"
    expect view.cores[0].usage to be 20
    expect view.time_text to be "12:00:01"
    expect view.history.cpu to be [20]
    expect view.history.mem to be [60]
    expect view.history.swap to be [20]
    expect view.history.cores[0].name to be "cpu0"
    expect view.history.cores[0].values to be [20]
end
test "btop: parse_args reads flags, sizes and timing"
    import btop_core
    set defaults to btop_core.parse_args([])
    expect defaults.once to be no
    expect defaults.json to be no
    expect defaults.help to be no
    expect defaults.ascii to be no
    expect defaults.interval to be 1
    expect defaults.width to be 52
    expect defaults.page_size to be 8
    expect defaults.capacity to be 60
    set once to btop_core.parse_args(["--once"])
    expect once.once to be yes
    set json to btop_core.parse_args(["--json"])
    expect json.json to be yes
    expect json.once to be yes
    set help to btop_core.parse_args(["--help"])
    expect help.help to be yes
    set ascii to btop_core.parse_args(["--ascii"])
    expect ascii.ascii to be yes
    set timed to btop_core.parse_args(["--interval=2.5", "--width=80", "--page-size=4", "--capacity=120"])
    expect timed.interval to be 2.5
    expect timed.width to be 80
    expect timed.page_size to be 4
    expect timed.capacity to be 120
end
test "btop: initial_state starts focused on the CPU panel"
    import btop_core
    set state to btop_core.initial_state(60, 8)
    expect state.focus to be "cpu"
    expect state.show_help to be no
    expect state.paused to be no
    expect state.running to be yes
    expect state.width to be 60
    expect state.page_size to be 8
    expect state.core_offset to be 0
    expect state.style to be "block"
    expect btop_core.initial_state(4, 0).width to be 20
    expect btop_core.initial_state(4, 0).page_size to be 1
end
test "btop: keyboard navigation cycles panels and clamps core scrolling"
    import btop_core
    set state to btop_core.initial_state(60, 4)
    set state to btop_core.apply_key(state, "tab", 10)
    expect state.focus to be "memory"
    set state to btop_core.apply_key(state, "tab", 10)
    expect state.focus to be "system"
    set state to btop_core.apply_key(state, "tab", 10)
    expect state.focus to be "cpu"
    set state to btop_core.apply_key(state, "j", 10)
    expect state.core_offset to be 1
    set state to btop_core.apply_key(state, "end", 10)
    expect state.core_offset to be 6
    set state to btop_core.apply_key(state, "home", 10)
    expect state.core_offset to be 0
    set state to btop_core.apply_key(state, "k", 10)
    expect state.core_offset to be 0
    set state to btop_core.apply_key(state, "j", 0)
    expect state.core_offset to be 0
end
test "btop: pause, ascii, help, clear and refresh keys update state"
    import btop_core
    set state to btop_core.initial_state(60, 8)
    set state to btop_core.apply_key(state, "p", 4)
    expect state.paused to be yes
    expect state.message to be "Paused"
    set state to btop_core.apply_key(state, "p", 4)
    expect state.paused to be no
    expect state.message to be "Running"
    set state to btop_core.apply_key(state, "a", 4)
    expect state.style to be "ascii"
    set state to btop_core.apply_key(state, "a", 4)
    expect state.style to be "block"
    set state to btop_core.apply_key(state, "h", 4)
    expect state.show_help to be yes
    set state to btop_core.apply_key(state, "?", 4)
    expect state.show_help to be no
    set state to btop_core.apply_key(state, "bogus", 4)
    expect text.contains(state.message, "Unknown key") to be yes
    set state to btop_core.apply_key(state, "c", 4)
    expect state.message to be ""
    set state to btop_core.apply_key(state, "r", 4)
    expect state.message to be "Refreshed"
    set state to btop_core.apply_key(state, "q", 4)
    expect state.running to be no
end
test "btop: keep_cores_visible bounds the offset for short and empty lists"
    import btop_core
    set state to btop_core.initial_state(60, 4)
    set state.core_offset to 9
    set state to btop_core.keep_cores_visible(state, 10)
    expect state.core_offset to be 6
    set state.core_offset to -2
    set state to btop_core.keep_cores_visible(state, 10)
    expect state.core_offset to be 0
    set state.core_offset to 5
    set state to btop_core.keep_cores_visible(state, 0)
    expect state.core_offset to be 0
end
test "btop: render_screen shows CPU, MEM and SYS panels with sparklines"
    import btop_core
    set memory to btop_core.parse_meminfo("MemTotal: 1000 kB\nMemFree: 100 kB\nMemAvailable: 400 kB\nBuffers: 50 kB\nCached: 100 kB\nSReclaimable: 30 kB\nShmem: 10 kB\nSwapTotal: 500 kB\nSwapFree: 300 kB\n")
    set history to btop_core.initial_history(8)
    set history to btop_core.update_history(history, 42.5, 60, 40, [{name: "cpu0", usage: 42.5}])
    set view to {cpu_usage: 42.5, cores: [{name: "cpu0", usage: 42.5}], memory: memory, load: {one: 0.42, five: 0.31, fifteen: 0.2, running: 2, total_tasks: 345, last_pid: 12345}, uptime: {seconds: 90061, text: "1d 1h 1m"}, cpu_count: 1, time_text: "12:00:00", history: history, total_cores: 1}
    set screen to btop_core.render_screen(view, btop_core.initial_state(64, 8))
    expect text.contains(screen, "BT-TOP-RB") to be yes
    expect text.contains(screen, "12:00:00") to be yes
    expect text.contains(screen, "CPU") to be yes
    expect text.contains(screen, "MEM") to be yes
    expect text.contains(screen, "SYS") to be yes
    expect text.contains(screen, "42.5%") to be yes
    expect text.contains(screen, "cpu0") to be yes
    expect text.contains(screen, "▄") to be yes
    expect text.contains(screen, "▅") to be yes
    expect text.contains(screen, "load") to be yes
    expect text.contains(screen, "0.42") to be yes
    expect text.contains(screen, "swap") to be yes
    expect text.contains(screen, "focus cpu") to be yes
end
test "btop: render_screen handles a machine with no per-core rows"
    import btop_core
    set memory to btop_core.parse_meminfo("MemTotal: 1000 kB\nMemAvailable: 400 kB\n")
    set view to {cpu_usage: 0, cores: [], memory: memory, load: {one: 0, five: 0, fifteen: 0, running: 0, total_tasks: 0, last_pid: 0}, uptime: {seconds: 0, text: "0s"}, cpu_count: 1, time_text: "00:00:00", history: btop_core.initial_history(8), total_cores: 0}
    set screen to btop_core.render_screen(view, btop_core.initial_state(60, 8))
    expect text.contains(screen, "no per-core data") to be yes
    expect text.contains(screen, "BT-TOP-RB") to be yes
end
test "btop: help and ascii modes change the rendered text"
    import btop_core
    set memory to btop_core.parse_meminfo("MemTotal: 1000 kB\nMemAvailable: 400 kB\n")
    set history to btop_core.initial_history(4)
    set history to btop_core.update_history(history, 42.5, 60, 40, [])
    set view to {cpu_usage: 42.5, cores: [], memory: memory, load: {one: 0, five: 0, fifteen: 0, running: 0, total_tasks: 0, last_pid: 0}, uptime: {seconds: 0, text: "0s"}, cpu_count: 1, time_text: "00:00:00", history: history, total_cores: 0}
    set state to btop_core.initial_state(60, 8)
    set state.show_help to yes
    set state.style to "ascii"
    set screen to btop_core.render_screen(view, state)
    expect text.contains(screen, "tab cycle panel") to be yes
    expect text.contains(screen, "=") to be yes
    expect text.contains(screen, "▄") to be no
end
test "btop: help text names the interactive keys and options"
    import btop_core
    set help to btop_core.help_text()
    expect text.contains(help, "btop-rb") to be yes
    expect text.contains(help, "--once") to be yes
    expect text.contains(help, "--json") to be yes
    expect text.contains(help, "quit") to be yes
end
test "btop: fixture snapshot reads CPU, memory, load and uptime deterministically"
    import btop_core
    set snapshot to btop_core.collect_snapshot_from("tests/fixtures/proc")
    expect snapshot.cpu.total to be 618
    expect length(snapshot.cores) to be 2
    expect snapshot.cpu_count to be 2
    expect snapshot.memory.total to be 1000
    expect snapshot.memory.available to be 400
    expect snapshot.memory.cache to be 170
    expect snapshot.load.total_tasks to be 345
    expect snapshot.uptime.seconds to be 12345.67
    expect length(snapshot.time_text) to be 8
end
test "btop: fixture view keeps percentages in range and seeds history"
    import btop_core
    set view to btop_core.collect_view_from(btop_core.initial_history(5), 0, "tests/fixtures/proc")
    expect view.cpu_usage to be 0
    expect view.memory.used_percent to be 60
    expect view.memory.swap_percent to be 40
    expect view.cpu_count to be 2
    expect length(view.cores) to be 2
    expect length(view.history.cpu) to be 1
    expect length(view.history.mem) to be 1
    expect length(view.history.swap) to be 1
    expect length(view.history.cores) to be length(view.cores)
    for each core in view.cores
        expect core.usage >= 0 to be yes
        expect core.usage <= 100 to be yes
    end
end
test "btop: fixture screen render includes expected panels"
    import btop_core
    set view to btop_core.collect_view_from(btop_core.initial_history(5), 0, "tests/fixtures/proc")
    set screen to btop_core.render_screen(view, btop_core.initial_state(64, 8))
    expect text.contains(screen, "BT-TOP-RB") to be yes
    expect text.contains(screen, "CPU") to be yes
    expect text.contains(screen, "MEM") to be yes
    expect text.contains(screen, "SYS") to be yes
    expect length(screen) > 200 to be yes
end
test "btop: number_or rejects malformed tokens without raising"
    import btop_core
    expect btop_core.number_or("42", 0) to be 42
    expect btop_core.number_or(" 2.5 ", 0) to be 2.5
    expect btop_core.number_or("+3", 0) to be 0
    expect btop_core.number_or("-4", 0) to be -4
    expect btop_core.number_or("12x", -1) to be -1
    expect btop_core.number_or("1e3", -1) to be -1
    expect btop_core.number_or("", -1) to be -1
    expect btop_core.number_or(".5", -1) to be -1
end
test "btop: parsers tolerate corrupted counter and memory fields"
    import btop_core
    set cpu to btop_core.parse_cpu_line("cpu 10 nope 30 bad 5 x 6 7 8 9")
    expect cpu.user to be 10
    expect cpu.nice to be 0
    expect cpu.system to be 30
    expect cpu.idle to be 0
    expect cpu.iowait to be 5
    expect cpu.irq to be 0
    expect cpu.softirq to be 6
    expect cpu.steal to be 7
    expect cpu.total to be 58
    expect cpu.busy to be 53
    set memory to btop_core.parse_meminfo("MemTotal: nope kB\nMemAvailable: 400 kB\nSwapTotal: bad kB\n")
    expect memory.total to be 0
    expect memory.available to be 400
    expect memory.used to be 0
    expect memory.swap_total to be 0
    expect memory.swap_percent to be 0
    set load to btop_core.parse_loadavg("fast slow 0.2 nope 42")
    expect load.one to be 0
    expect load.fifteen to be 0.2
    expect load.running to be 0
    expect load.total_tasks to be 0
    expect load.last_pid to be 42
    set up to btop_core.parse_uptime("oops 1")
    expect up.seconds to be 0
    expect up.text to be "0s"
end
test "btop: parse_cpu_lines reconstructs a missing aggregate from cores"
    import btop_core
    set parsed to btop_core.parse_cpu_lines(["cpu0 1 2 3 4", "cpu1 5 6 7 8"])
    expect parsed.aggregate.name to be "cpu"
    expect parsed.aggregate.user to be 6
    expect parsed.aggregate.nice to be 8
    expect parsed.aggregate.system to be 10
    expect parsed.aggregate.idle to be 12
    expect parsed.aggregate.total to be 36
    expect length(parsed.cores) to be 2
    set empty to btop_core.parse_cpu_lines(["intr 0"])
    expect empty.aggregate.total to be 0
end
test "btop: proc path helpers normalize roots and build file paths"
    import btop_core
    expect btop_core.proc_root_path("/proc") to be "/proc"
    expect btop_core.proc_root_path("/proc/") to be "/proc"
    expect btop_core.proc_root_path("  /proc///  ") to be "/proc"
    expect btop_core.proc_root_path("") to be ""
    expect btop_core.proc_root_path("/") to be "/"
    expect btop_core.proc_file("/proc", "stat") to be "/proc/stat"
    expect btop_core.proc_file("/proc/", "meminfo") to be "/proc/meminfo"
    expect btop_core.proc_file("/", "stat") to be "/stat"
end
test "btop: parse_args accepts version, spaced values and proc root overrides"
    import btop_core
    set version to btop_core.parse_args(["--version"])
    expect version.version to be yes
    expect version.once to be no
    set spaced to btop_core.parse_args(["--interval", "2", "--width", "70", "--page-size", "3", "--capacity", "10", "--proc-root", "/tmp/proc"])
    expect spaced.interval to be 2
    expect spaced.width to be 70
    expect spaced.page_size to be 3
    expect spaced.capacity to be 10
    expect spaced.proc_root to be "/tmp/proc"
    set trailing to btop_core.parse_args(["--proc-root=/proc/"])
    expect trailing.proc_root to be "/proc"
    expect length(trailing.errors) to be 0
end
test "btop: parse_args reports unknown flags, bad numbers and missing values"
    import btop_core
    set unknown to btop_core.parse_args(["--bogus"])
    expect length(unknown.errors) to be 1
    expect text.contains(unknown.errors[0], "unknown option") to be yes
    set invalid to btop_core.parse_args(["--interval=nope", "--width=also-bad"])
    expect length(invalid.errors) to be 2
    expect invalid.interval to be 1
    expect invalid.width to be 52
    set missing to btop_core.parse_args(["--page-size"])
    expect length(missing.errors) to be 1
    expect text.contains(missing.errors[0], "missing value") to be yes
    set followed to btop_core.parse_args(["--page-size", "--once"])
    expect length(followed.errors) to be 1
    expect followed.once to be yes
    set empty_root to btop_core.parse_args(["--proc-root="])
    expect length(empty_root.errors) to be 1
    expect empty_root.proc_root to be ""
end
test "btop: parse_args bounds unsafe numeric options"
    import btop_core
    set bounded to btop_core.parse_args(["--width=1", "--page-size=0", "--capacity=0", "--interval=-5"])
    expect bounded.width to be 20
    expect bounded.page_size to be 1
    expect bounded.capacity to be 1
    expect bounded.interval > 0 to be yes
    set huge to btop_core.parse_args(["--width=99999", "--page-size=99999", "--capacity=999999", "--interval=999999"])
    expect huge.width to be 400
    expect huge.page_size to be 500
    expect huge.capacity to be 10000
    expect huge.interval to be 3600
end
test "btop: collect_snapshot_from reads a fixture proc tree deterministically"
    import btop_core
    set snapshot to btop_core.collect_snapshot_from("tests/fixtures/proc")
    expect snapshot.proc_root to be "tests/fixtures/proc"
    expect snapshot.degraded to be no
    expect snapshot.cpu.total to be 618
    expect snapshot.cpu.busy to be 168
    expect length(snapshot.cores) to be 2
    expect snapshot.cores[0].name to be "cpu0"
    expect snapshot.cores[1].name to be "cpu1"
    expect snapshot.cpu_count to be 2
    expect snapshot.memory.total to be 1000
    expect snapshot.memory.used to be 600
    expect snapshot.memory.used_percent to be 60
    expect snapshot.load.one to be 0.42
    expect snapshot.load.running to be 2
    expect snapshot.load.total_tasks to be 345
    expect snapshot.uptime.seconds to be 12345.67
    expect snapshot.uptime.text to be "3h 25m"
    expect length(snapshot.time_text) to be 8
    expect snapshot.epoch > 0 to be yes
end
test "btop: collect_view_from seeds history from a fixture proc tree"
    import btop_core
    set view to btop_core.collect_view_from(btop_core.initial_history(4), 0, "tests/fixtures/proc")
    expect view.proc_root to be "tests/fixtures/proc"
    expect view.degraded to be no
    expect view.cpu_usage to be 0
    expect view.cpu_count to be 2
    expect view.total_cores to be 2
    expect view.history.cpu to be [0]
    expect view.history.mem to be [60]
    expect view.history.swap to be [40]
    expect length(view.history.cores) to be 2
    expect view.history.cores[0].name to be "cpu0"
    expect view.history.cores[0].values to be [0]
    expect view.history.cores[1].values to be [0]
end
test "btop: missing proc roots degrade cleanly instead of raising"
    import btop_core
    set snapshot to btop_core.collect_snapshot_from("tests/fixtures/does-not-exist")
    expect snapshot.degraded to be yes
    expect snapshot.cpu.total to be 0
    expect snapshot.memory.total to be 0
    expect snapshot.load.total_tasks to be 0
    expect snapshot.uptime.seconds to be 0
    set view to btop_core.collect_view_from(btop_core.initial_history(2), 0, "tests/fixtures/does-not-exist")
    expect view.degraded to be yes
    expect view.history.mem to be [0]
    set screen to btop_core.render_screen(view, btop_core.initial_state(60, 8))
    expect text.contains(screen, "DEGRADED") to be yes
end
test "btop: version and expanded help text are available for packaging"
    import btop_core
    expect btop_core.version_text() to be "btop-rb 0.2.0"
    set help to btop_core.help_text()
    expect text.contains(help, "--version") to be yes
    expect text.contains(help, "--proc-root") to be yes
    expect text.contains(help, "--page-size") to be yes
    expect text.contains(help, "--capacity") to be yes
end
test "btop: partial proc mounts surface DEGRADED with zeroed missing data"
    import btop_core
    set snapshot to btop_core.collect_snapshot_from("tests/fixtures/proc-partial")
    expect snapshot.degraded to be yes
    expect snapshot.cpu.total to be 618
    expect snapshot.memory.total to be 1000
    expect snapshot.load.total_tasks to be 0
    expect snapshot.uptime.seconds to be 0
    set view to btop_core.collect_view_from(btop_core.initial_history(2), 0, "tests/fixtures/proc-partial")
    expect view.degraded to be yes
    set screen to btop_core.render_screen(view, btop_core.initial_state(60, 8))
    expect text.contains(screen, "DEGRADED") to be yes
end
test "btop: corrupt proc data degrades instead of reporting false values"
    import btop_core
    set snapshot to btop_core.collect_snapshot_from("tests/fixtures/proc-corrupt")
    expect snapshot.degraded to be yes
    expect snapshot.cpu.total to be 0
    expect snapshot.memory.total to be 0
    expect snapshot.memory.used to be 0
    expect snapshot.memory.used_percent to be 0
    expect snapshot.memory.available_percent to be 0
    expect snapshot.memory.swap_percent to be 0
    expect snapshot.load.one to be 0.1
    expect snapshot.uptime.seconds to be 42.5
end
test "btop: MemTotal-only meminfo is marked degraded"
    import btop_core
    set snapshot to btop_core.collect_snapshot_from("tests/fixtures/proc-memtotal-only")
    expect snapshot.degraded to be yes
    expect snapshot.cpu.total to be 618
    expect snapshot.memory.total to be 1000
    expect snapshot.memory.used_percent to be 100
end
test "btop: malformed load and uptime samples are marked degraded"
    import btop_core
    set snapshot to btop_core.collect_snapshot_from("tests/fixtures/proc-malformed-samples")
    expect snapshot.degraded to be yes
    expect snapshot.cpu.total to be 618
    expect snapshot.memory.total to be 1000
    expect snapshot.load.one to be 0
    expect snapshot.load.total_tasks to be 0
    expect snapshot.uptime.seconds to be 0
end
test "btop: ansi_clear is emitted only by the interactive loop"
    import btop_core
    set clear to btop_core.ansi_clear()
    expect text.contains(clear, "[2J") to be yes
    expect text.contains(clear, "[H") to be yes
    expect text.contains(clear, bytes.text([27])) to be yes
    set view to btop_core.collect_view_from(btop_core.initial_history(2), 0, "tests/fixtures/proc")
    set state to btop_core.initial_state(60, 8)
    set screen to btop_core.render_screen(view, state)
    expect text.contains(screen, bytes.text([27])) to be no
    // The interactive frame helper is what run_tui emits: it must include
    // the clear sequence and the full rendered screen, while plain output
    // paths (render/json) remain escape-free.
    set frame to btop_core.tui_frame(view, state)
    expect text.starts_with(frame, clear) to be yes
    expect text.contains(frame, screen) to be yes
    // Invoke the real interactive loop once: EOF/blank input quits after the
    // first frame, while the loop itself is what emits the clear frame.
    set tui_options to btop_core.parse_args(["--no-lock", "--no-history", "--proc-root=tests/fixtures/proc", "--interval=0.01"])
    set tui_result to btop_core.run_tui(tui_options)
    expect tui_result.ok to be yes
    expect tui_result.status to be 0
    expect tui_result.refreshes to be 0
    set encoded to json.stringify(view)
    expect text.contains(encoded, bytes.text([27])) to be no
end
test "btop: short flags mirror their long forms"
    import btop_core
    expect btop_core.parse_args(["-1"]).once to be yes
    expect btop_core.parse_args(["-i", "3"]).interval to be 3
    expect btop_core.parse_args(["-w", "90"]).width to be 90
    expect btop_core.parse_args(["-h"]).help to be yes
    expect btop_core.parse_args(["-v"]).version to be yes
end
test "btop: run_once handles a fixture proc root in text and json modes"
    import btop_core
    set text_options to btop_core.parse_args(["--once", "--interval=0", "--proc-root=tests/fixtures/proc"])
    set rendered to btop_core.once_output(text_options)
    expect text.contains(rendered, "BT-TOP-RB") to be yes
    expect text.contains(rendered, "cpu0") to be yes
    set json_options to btop_core.parse_args(["--json", "--interval=0", "--proc-root=tests/fixtures/proc"])
    set encoded to btop_core.once_output(json_options)
    set decoded to json.parse(encoded)
    expect decoded.proc_root to be "tests/fixtures/proc"
    expect decoded.degraded to be no
    expect decoded.cpu_count to be 2
    set ran_text to btop_core.run_once(text_options)
    expect text.contains(ran_text, "BT-TOP-RB") to be yes
    expect text.contains(ran_text, "cpu0") to be yes
    expect text.contains(ran_text, bytes.text([27])) to be no
    set ran_json to btop_core.run_once(json_options)
    set ran_decoded to json.parse(ran_json)
    expect ran_decoded.proc_root to be "tests/fixtures/proc"
    expect ran_decoded.degraded to be no
    expect ran_decoded.cpu_count to be 2
    set once_missing to btop_core.once_result(btop_core.parse_args(["--once", "--interval=0", "--proc-root=tests/fixtures/no-such-proc-root"]))
    expect once_missing.ok to be yes
    expect text.contains(once_missing.output, "DEGRADED") to be yes
end
test "btop: blank input quits so EOF cannot loop the TUI"
    import btop_core
    set state to btop_core.initial_state(60, 8)
    set state to btop_core.apply_key(state, "", 4)
    expect state.running to be no
    set state to btop_core.initial_state(60, 8)
    set state to btop_core.apply_key(state, "  ", 4)
    expect state.running to be no
end
test "btop: empty loadavg and uptime files are marked degraded"
    import btop_core
    set empty_load to btop_core.collect_snapshot_from("tests/fixtures/proc-empty-load")
    expect empty_load.degraded to be yes
    expect empty_load.load.one to be 0
    expect empty_load.load.total_tasks to be 0
    set empty_uptime to btop_core.collect_snapshot_from("tests/fixtures/proc-empty-uptime")
    expect empty_uptime.degraded to be yes
    expect empty_uptime.uptime.seconds to be 0
end
test "btop: truncated uptime and loadavg samples are marked degraded"
    import btop_core
    set short_uptime to btop_core.collect_snapshot_from("tests/fixtures/proc-short-uptime")
    expect short_uptime.degraded to be yes
    expect short_uptime.uptime.seconds to be 42
    set truncated to btop_core.collect_snapshot_from("tests/fixtures/proc-truncated-loadavg")
    expect truncated.degraded to be yes
    expect truncated.load.one to be 0.1
    expect truncated.load.total_tasks to be 0
    set nonnumeric to btop_core.collect_snapshot_from("tests/fixtures/proc-nonnumeric-loadavg")
    expect nonnumeric.degraded to be yes
    expect nonnumeric.load.running to be 0
    expect nonnumeric.load.total_tasks to be 0
end
test "btop: aggregate-only stat data is marked degraded"
    import btop_core
    set snapshot to btop_core.collect_snapshot_from("tests/fixtures/proc-aggregate-only")
    expect snapshot.degraded to be yes
    expect snapshot.cpu.total to be 618
    expect length(snapshot.cores) to be 0
    expect snapshot.cpu_count to be 1
end
test "btop: negative meminfo fields clamp to zero and degrade"
    import btop_core
    set snapshot to btop_core.collect_snapshot_from("tests/fixtures/proc-negative-meminfo")
    expect snapshot.degraded to be yes
    expect snapshot.memory.free to be 0
    expect snapshot.memory.available to be 0
    expect snapshot.memory.buffers to be 0
    expect snapshot.memory.used to be 1000
    expect snapshot.memory.swap_used to be 0
end
test "btop: negative CPU counters clamp to zero and degrade"
    import btop_core
    set snapshot to btop_core.collect_snapshot_from("tests/fixtures/proc-negative-cpu")
    expect snapshot.degraded to be yes
    expect snapshot.cpu.nice to be 0
    expect snapshot.cpu.total to be 598
    expect snapshot.cores[0].nice to be 0
end
test "btop: render_screen fits every line to the configured width"
    import btop_core
    set memory to btop_core.parse_meminfo("MemTotal: 1000 kB\nMemAvailable: 400 kB\n")
    set history to btop_core.initial_history(4)
    set history to btop_core.update_history(history, 42.5, 60, 40, [{name: "cpu0", usage: 42.5}])
    set view to {cpu_usage: 42.5, cores: [{name: "cpu0", usage: 42.5}], memory: memory, load: {one: 0.42, five: 0.31, fifteen: 0.2, running: 2, total_tasks: 345, last_pid: 12345}, uptime: {seconds: 90061, text: "1d 1h 1m"}, cpu_count: 1, time_text: "12:00:00", history: history, total_cores: 1}
    for each width in [20, 52, 80]
        set state to btop_core.initial_state(width, 8)
        set state.show_help to yes
        set screen to btop_core.render_screen(view, state)
        for each line in btop_core.split_lines_text(screen)
            expect length(line) <= width to be yes
            expect btop_core.display_text_width(line) <= width to be yes
            expect btop_core.display_has_control_chars(line) to be no
        end
    end
end
test "btop: render_screen width holds for wide, combining, bidi and C1 text"
    import btop_core
    set wide to bytes.text([228, 184, 173, 230, 150, 135]) // CJK double-width
    set emoji to bytes.text([240, 159, 152, 128]) // U+1F600
    set combining to bytes.text([204, 129])
    set rlo to bytes.text([226, 128, 174])
    set c1 to bytes.text([194, 133])
    expect btop_core.display_text_width(wide) to be 4
    expect btop_core.display_text_width(emoji) to be 2
    expect btop_core.display_text_width("e" + combining) to be 1
    set truncated_wide to btop_core.truncate_display_text(wide + "abc", 5)
    expect btop_core.display_text_width(truncated_wide) <= 5 to be yes
    expect btop_core.truncate_display_text("A" + rlo + "B", 4) to be "A?B"
    expect btop_core.truncate_display_text("A" + c1 + "B", 4) to be "A?B"
    expect btop_core.display_has_control_chars(btop_core.truncate_display_text("A" + rlo + c1 + "B", 8)) to be no
    set memory to btop_core.parse_meminfo("MemTotal: 1000 kB\nMemAvailable: 400 kB\n")
    set history to btop_core.initial_history(4)
    set history to btop_core.update_history(history, 42.5, 60, 40, [{name: wide + emoji + combining + rlo, usage: 42.5}])
    set view to {cpu_usage: 42.5, cores: [{name: wide + emoji + combining + rlo, usage: 42.5}], memory: memory, load: {one: 0.42, five: 0.31, fifteen: 0.2, running: 2, total_tasks: 345, last_pid: 12345}, uptime: {seconds: 90061, text: "1d 1h 1m"}, cpu_count: 1, time_text: "12:00:00", history: history, total_cores: 1}
    set state to btop_core.initial_state(24, 8)
    set state.message to "msg " + wide + emoji + combining + rlo + c1
    set screen to btop_core.render_screen(view, state)
    for each line in btop_core.split_lines_text(screen)
        expect btop_core.display_text_width(line) <= 24 to be yes
        expect btop_core.display_has_control_chars(line) to be no
    end
end
