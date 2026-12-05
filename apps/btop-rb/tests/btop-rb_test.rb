// Btop-rb tests: fixture-driven parser, sparkline, history, and render checks
// plus live /proc integration that does not assert machine-specific values.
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
test "btop: is_digits accepts only decimal process names"
    import btop_core
    expect btop_core.is_digits("123") to be yes
    expect btop_core.is_digits("12a") to be no
    expect btop_core.is_digits("") to be no
    expect btop_core.is_digits("-1") to be no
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
test "btop: live snapshot reads CPU, memory, load and uptime from /proc"
    import btop_core
    set snapshot to btop_core.collect_snapshot()
    expect snapshot.cpu.total > 0 to be yes
    expect length(snapshot.cores) >= 1 to be yes
    expect snapshot.cpu_count >= 1 to be yes
    expect snapshot.memory.total > 0 to be yes
    expect snapshot.memory.available >= 0 to be yes
    expect snapshot.memory.cache >= 0 to be yes
    expect snapshot.load.total_tasks >= 0 to be yes
    expect snapshot.uptime.seconds >= 0 to be yes
    expect length(snapshot.time_text) to be 8
end
test "btop: live view keeps percentages in range and seeds history"
    import btop_core
    set view to btop_core.collect_view(btop_core.initial_history(5), 0)
    expect view.cpu_usage >= 0 to be yes
    expect view.cpu_usage <= 100 to be yes
    expect view.memory.used_percent >= 0 to be yes
    expect view.memory.used_percent <= 100 to be yes
    expect view.memory.swap_percent >= 0 to be yes
    expect view.memory.swap_percent <= 100 to be yes
    expect view.cpu_count >= 1 to be yes
    expect length(view.cores) >= 1 to be yes
    expect length(view.history.cpu) to be 1
    expect length(view.history.mem) to be 1
    expect length(view.history.swap) to be 1
    expect length(view.history.cores) to be length(view.cores)
    for each core in view.cores
        expect core.usage >= 0 to be yes
        expect core.usage <= 100 to be yes
    end
end
test "btop: live screen render includes real resource data"
    import btop_core
    set view to btop_core.collect_view(btop_core.initial_history(5), 0)
    set screen to btop_core.render_screen(view, btop_core.initial_state(64, 8))
    expect text.contains(screen, "BT-TOP-RB") to be yes
    expect text.contains(screen, "CPU") to be yes
    expect text.contains(screen, "MEM") to be yes
    expect text.contains(screen, "SYS") to be yes
    expect length(screen) > 200 to be yes
end
