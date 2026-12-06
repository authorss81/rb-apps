test "hyperfine: defaults are safe"
    import hyperfine_core
    set options to hyperfine_core.default_options()
    expect options.runs to be 10
    expect options.warmup to be 3
    expect options.commands to be []
    expect options.parameters to be []
    expect options.output to be "text"
    expect options.dry_run to be no
    expect options.ignore_failure to be no
end
test "hyperfine: scalar helpers clamp and format values"
    import hyperfine_core
    expect hyperfine_core.text_or(nothing, "fallback") to be "fallback"
    expect hyperfine_core.text_or("value", "fallback") to be "value"
    expect hyperfine_core.number_or("2.5", 0) to be 2.5
    expect hyperfine_core.number_or("nope", 7) to be 7
    expect hyperfine_core.integer_or("3.9", 0) to be 3
    expect hyperfine_core.is_numeric_text(" -12.50 ") to be yes
    expect hyperfine_core.is_numeric_text("1e3") to be no
    expect hyperfine_core.round_to(1.23456, 3) to be 1.235
    expect hyperfine_core.format_number(2, 2) to be "2"
end
test "hyperfine: durations use sensible units"
    import hyperfine_core
    expect hyperfine_core.format_duration(0) to be "0 ns"
    expect hyperfine_core.format_duration(0.0000005) to be "500 ns"
    expect hyperfine_core.format_duration(0.0015) to be "1.5 ms"
    expect hyperfine_core.format_duration(1.5) to be "1.5 s"
    expect hyperfine_core.format_duration(-0.002) to be "-2 ms"
end
test "hyperfine: list splitting deduplicates and trims"
    import hyperfine_core
    expect hyperfine_core.split_list(" rust, go,,rust , python ") to be ["rust", "go", "python"]
    expect hyperfine_core.append_unique(["a", "b"], "b") to be ["a", "b"]
    expect hyperfine_core.append_unique(["a"], "b") to be ["a", "b"]
    expect hyperfine_core.repeat_text("ab", 3) to be "ababab"
    expect hyperfine_core.pad_right("abcdef", 3) to be "abc"
    expect hyperfine_core.pad_left("7", 3) to be "  7"
end
test "hyperfine: immutable map helpers update and read keys"
    import hyperfine_core
    set map to hyperfine_core.map_new()
    set map to hyperfine_core.map_put(map, "a", 1)
    set map to hyperfine_core.map_put(map, "b", 2)
    set map to hyperfine_core.map_put(map, "a", 3)
    expect hyperfine_core.map_has(map, "a") to be yes
    expect hyperfine_core.map_has(map, "c") to be no
    expect hyperfine_core.map_get(map, "a") to be 3
    expect hyperfine_core.map_get(map, "c") is nothing to be yes
    expect hyperfine_core.map_keys(map) to be ["a", "b"]
end
test "hyperfine: parameter pairs support records and text"
    import hyperfine_core
    set pairs to [{name: "lang", value: "rust"}, {name: "size", value: "2"}]
    expect hyperfine_core.pair_has(pairs, "lang") to be yes
    expect hyperfine_core.pair_has(pairs, "mode") to be no
    expect hyperfine_core.pair_get(pairs, "size") to be "2"
    expect hyperfine_core.pair_get(pairs, "mode") to be ""
    expect hyperfine_core.pair_names(pairs) to be ["lang", "size"]
    expect hyperfine_core.pair_text(pairs) to be "lang=rust, size=2"
    expect hyperfine_core.param_suffix("run", pairs) to be "run [lang=rust, size=2]"
end
test "hyperfine: command placeholders expand and escaped braces survive"
    import hyperfine_core
    set open to "{"
    set close to "}"
    set pairs to [{name: "lang", value: "rust"}]
    set command to "echo " + open + "lang" + close
    set escaped to "echo " + open + open + "lang" + close + close
    set missing to "echo " + open + "missing" + close
    set unclosed to "echo " + open + "lang"
    expect hyperfine_core.expand_command(command, pairs) to be "echo rust"
    expect hyperfine_core.expand_command(escaped, pairs) to be "echo " + open + "lang" + close
    expect hyperfine_core.expand_command(missing, pairs) to be "echo " + open + "missing" + close
    expect hyperfine_core.expand_command(unclosed, pairs) to be "echo " + open + "lang"
end
test "hyperfine: parameter names and list specs are validated"
    import hyperfine_core
    expect hyperfine_core.parameter_name_valid("lang") to be yes
    expect hyperfine_core.parameter_name_valid("_x9") to be yes
    expect hyperfine_core.parameter_name_valid("9x") to be no
    expect hyperfine_core.parameter_name_valid("a-b") to be no
    set parsed to hyperfine_core.parse_list_spec("lang=rust,go,rust")
    expect parsed.ok to be yes
    expect parsed.spec.name to be "lang"
    expect parsed.spec.values to be ["rust", "go"]
    expect hyperfine_core.parse_list_spec("lang").ok to be no
end
test "hyperfine: parameter scans include both bounds"
    import hyperfine_core
    set ascending to hyperfine_core.scan_values("0.1", "0.3", nothing, 0.1)
    expect ascending.ok to be yes
    expect ascending.values to be ["0.1", "0.2", "0.3"]
    set descending to hyperfine_core.scan_values("3", "1", nothing, nothing)
    expect descending.ok to be yes
    expect descending.values to be ["3", "2", "1"]
    set fractional to hyperfine_core.scan_values("1", "2", "0.25", nothing)
    expect fractional.values to be ["1", "1.25", "1.5", "1.75", "2"]
    expect hyperfine_core.scan_values("0", "1", "0", nothing).ok to be no
    expect hyperfine_core.scan_values("a", "1", nothing, nothing).ok to be no
end
test "hyperfine: parameter scan rejects more than ten thousand values"
    import hyperfine_core
    set too_many to hyperfine_core.scan_values("0", "10000", nothing, nothing)
    expect too_many.ok to be no
    expect text.contains(too_many.message, "more than 10000") to be yes
    set boundary to hyperfine_core.scan_values("0", "9999", nothing, nothing)
    expect boundary.ok to be yes
    expect length(boundary.values) to be 10000
end
test "hyperfine: expand_parameters builds cartesian products"
    import hyperfine_core
    set specs to [hyperfine_core.parameter_list("lang", ["rust", "go"]), hyperfine_core.parameter_scan("size", "1", "2", nothing)]
    set expanded to hyperfine_core.expand_parameters(specs, nothing)
    expect expanded.ok to be yes
    expect expanded.names to be ["lang", "size"]
    expect length(expanded.combos) to be 4
    expect hyperfine_core.pair_text(expanded.combos[0]) to be "lang=rust, size=1"
    expect hyperfine_core.pair_text(expanded.combos[3]) to be "lang=go, size=2"
end
test "hyperfine: build_specs expands commands, names, and parameters"
    import hyperfine_core
    set open to "{"
    set close to "}"
    set options to hyperfine_core.default_options()
    set command to "echo " + open + "lang" + close + " " + open + "size" + close
    set label to "run " + open + "lang" + close
    set options.commands to [{command: command, name: label}]
    set options.parameters to [hyperfine_core.parameter_list("lang", ["rust", "go"]), hyperfine_core.parameter_list("size", ["s", "m"])]
    set built to hyperfine_core.build_specs(options)
    expect built.ok to be yes
    expect built.names to be ["lang", "size"]
    expect length(built.specs) to be 4
    expect built.specs[0].command to be "echo rust s"
    expect built.specs[0].name to be "run rust [lang=rust, size=s]"
    expect built.specs[0].params.lang to be "rust"
    expect built.specs[0].params.size to be "s"
    set params to hyperfine_core.params_json(built.specs[0].param_pairs, built.specs[0].parameter_names)
    expect params.lang to be "rust"
    expect params.size to be "s"
end
test "hyperfine: statistics match known small samples"
    import hyperfine_core
    set values to [1, 2, 3, 4]
    expect hyperfine_core.sum_values(values) to be 10
    expect hyperfine_core.min_value(values) to be 1
    expect hyperfine_core.max_value(values) to be 4
    expect hyperfine_core.mean_value(values) to be 2.5
    expect hyperfine_core.median_value(values) to be 2.5
    expect hyperfine_core.median_value([3, 1, 2]) to be 2
    expect hyperfine_core.variance_value(values) to be 1.25
    expect hyperfine_core.sample_variance_value(values) to be 1.6666666666666667
    expect hyperfine_core.round_to(hyperfine_core.stddev_value(values), 6) to be 1.118034
    expect hyperfine_core.percentile_value([1, 2, 3, 4], 50) to be 2.5
    expect hyperfine_core.percentile_value([1, 2, 3, 4], 100) to be 4
    expect hyperfine_core.percentile_value([1, 2, 3, 4], -5) to be 1
    expect hyperfine_core.mad_value([1, 2, 3, 4]) to be 1
end
test "hyperfine: summarize_times reports count and relative spread"
    import hyperfine_core
    set stats to hyperfine_core.summarize_times([1, 2, 3])
    expect stats.ok to be yes
    expect stats.count to be 3
    expect stats.sum to be 6
    expect stats.mean to be 2
    expect stats.median to be 2
    expect stats.min to be 1
    expect stats.max to be 3
    expect stats.p50 to be 2
    expect hyperfine_core.round_to(stats.relative_stddev, 6) to be 0.408248
    set empty to hyperfine_core.summarize_times([])
    expect empty.ok to be no
    expect empty.count to be 0
end
test "hyperfine: line replay parses flat and named durations"
    import hyperfine_core
    set replay to hyperfine_core.parse_replay_lines("10\nrun,20\nrun\t30\n# comment\n")
    expect replay.ok to be yes
    expect replay.flat to be [10]
    expect hyperfine_core.map_get(replay.by_name, "run") to be [20, 30]
    set bad to hyperfine_core.parse_replay_lines("run,fast")
    expect bad.ok to be no
    expect text.contains(bad.message, "invalid duration") to be yes
end
test "hyperfine: JSON replay supports lists, records, and named maps"
    import hyperfine_core
    set list_replay to hyperfine_core.parse_replay("[{\"name\":\"a\",\"times\":[1,2]},{\"name\":\"b\",\"duration\":3}]")
    expect list_replay.ok to be yes
    expect hyperfine_core.map_get(list_replay.by_name, "a") to be [1, 2]
    expect hyperfine_core.map_get(list_replay.by_name, "b") to be [3]
    set map_replay to hyperfine_core.parse_replay("{\"a\":[1,2],\"b\":3}")
    expect map_replay.ok to be yes
    expect hyperfine_core.map_get(map_replay.by_name, "a") to be [1, 2]
    expect hyperfine_core.map_get(map_replay.by_name, "b") to be [3]
    set flat_replay to hyperfine_core.parse_replay("[0.1,0.2,0.3]")
    expect flat_replay.flat to be [0.1, 0.2, 0.3]
    set failures to hyperfine_core.parse_replay("[{\"name\":\"a\",\"duration\":0.2,\"ok\":false}]")
    set failure_source to hyperfine_core.measurement_source(failures.flat, failures.by_name)
    set failure_spec to {name: "a", base_name: "a", command: "a"}
    set failure_next to hyperfine_core.measurement_next(failure_source, hyperfine_core.measurement_candidates(failure_spec))
    expect failure_next.measurement.ok to be no
    expect hyperfine_core.parse_replay("{bad json").ok to be no
    expect hyperfine_core.parse_replay("").ok to be no
end
test "hyperfine: load_replay and measurement_next consume named sources"
    import hyperfine_core
    set path to "tests/.hyperfine_replay.txt"
    files.write(path, "cmd,0.2\ncmd,0.1\n")
    set loaded to hyperfine_core.load_replay(path)
    expect loaded.ok to be yes
    set source to hyperfine_core.measurement_source(loaded.flat, loaded.by_name)
    set spec to {name: "cmd", base_name: "cmd", command: "cmd"}
    set first to hyperfine_core.measurement_next(source, hyperfine_core.measurement_candidates(spec))
    expect first.measurement.duration to be 0.2
    set second to hyperfine_core.measurement_next(first.source, hyperfine_core.measurement_candidates(spec))
    expect second.measurement.duration to be 0.1
    set exhausted to hyperfine_core.measurement_next(second.source, hyperfine_core.measurement_candidates(spec))
    expect exhausted.measurement is nothing to be yes
    files.delete(path)
    expect hyperfine_core.load_replay("tests/.hyperfine_missing.txt").ok to be no
end
test "hyperfine: run_single consumes warmup and measured durations"
    import hyperfine_core
    set options to hyperfine_core.default_options()
    set options.runs to 2
    set options.warmup to 1
    set spec to {name: "a", base_name: "a", command: "a", params: {}, param_pairs: [], parameter_names: []}
    set source to hyperfine_core.measurement_source([0.5, 0.1, 0.2], hyperfine_core.map_new())
    set run to hyperfine_core.run_single(spec, options, source)
    expect run.result.ok to be yes
    expect run.result.warmup_times to be [0.5]
    expect run.result.durations to be [0.1, 0.2]
    expect run.result.stats.count to be 2
    expect run.result.stats.mean to be 0.15000000000000002
end
test "hyperfine: run_single honours ignore_failure"
    import hyperfine_core
    set options to hyperfine_core.default_options()
    set options.runs to 2
    set options.warmup to 0
    set options.ignore_failure to yes
    set spec to {name: "a", base_name: "a", command: "a", params: {}, param_pairs: [], parameter_names: []}
    set map to hyperfine_core.map_put(hyperfine_core.map_new(), "a", [{duration: 0.2, ok: no}, {duration: 0.1, ok: yes}])
    set source to hyperfine_core.measurement_source([], map)
    set run to hyperfine_core.run_single(spec, options, source)
    expect run.result.ok to be yes
    expect run.result.failures to be 1
    expect run.result.durations to be [0.1]
end
test "hyperfine: run_single fails when measurements run out"
    import hyperfine_core
    set options to hyperfine_core.default_options()
    set options.runs to 2
    set options.warmup to 0
    set spec to {name: "a", base_name: "a", command: "a", params: {}, param_pairs: [], parameter_names: []}
    set source to hyperfine_core.measurement_source([0.1], hyperfine_core.map_new())
    set run to hyperfine_core.run_single(spec, options, source)
    expect run.result.ok to be no
    expect text.contains(run.result.error, "no measurement available") to be yes
end
test "hyperfine: adaptive runs continue until stable"
    import hyperfine_core
    set options to hyperfine_core.default_options()
    set options.runs to 1
    set options.warmup to 0
    set options.adaptive to yes
    set options.min_runs to 3
    set options.max_runs to 5
    set spec to {name: "a", base_name: "a", command: "a", params: {}, param_pairs: [], parameter_names: []}
    set source to hyperfine_core.measurement_source([1, 1, 1, 1], hyperfine_core.map_new())
    set run to hyperfine_core.run_single(spec, options, source)
    expect run.result.ok to be yes
    expect length(run.result.durations) to be 3
    expect run.result.stats.relative_stddev to be 0
end
test "hyperfine: build_report ranks and compares results"
    import hyperfine_core
    set options to hyperfine_core.default_options()
    set options.runs to 2
    set options.warmup to 0
    set options.parameter_names to []
    set source to hyperfine_core.measurement_source([0.3, 0.1, 0.2, 0.4], hyperfine_core.map_new())
    set specs to [{name: "slow", base_name: "slow", command: "slow", params: {}, param_pairs: [], parameter_names: []}, {name: "fast", base_name: "fast", command: "fast", params: {}, param_pairs: [], parameter_names: []}]
    set run to hyperfine_core.run_benchmarks(specs, options, source)
    set report to hyperfine_core.build_report(run.results, options)
    expect report.fastest to be "slow"
    expect report.results[0].rank to be 1
    expect report.results[1].rank to be 2
    expect hyperfine_core.round_to(report.results[0].relative, 3) to be 1
    expect hyperfine_core.round_to(report.results[1].relative, 3) to be 1.5
end
test "hyperfine: exporters render text, JSON, CSV, and Markdown"
    import hyperfine_core
    import json
    set options to hyperfine_core.default_options()
    set options.runs to 2
    set options.warmup to 0
    set source to hyperfine_core.measurement_source([0.3, 0.1, 0.2, 0.4], hyperfine_core.map_new())
    set specs to [{name: "slow", base_name: "slow", command: "slow", params: {}, param_pairs: [], parameter_names: []}, {name: "fast", base_name: "fast", command: "fast", params: {}, param_pairs: [], parameter_names: []}]
    set report to hyperfine_core.build_report(hyperfine_core.run_benchmarks(specs, options, source).results, options)
    set text_report to hyperfine_core.export_report(report, "text")
    expect text.contains(text_report, "app-hyperfine 0.1.0 benchmark report") to be yes
    expect text.contains(text_report, "Summary: fastest is slow") to be yes
    set json_report to hyperfine_core.export_report(report, "json")
    set parsed to json.parse(json_report)
    expect parsed.app to be "app-hyperfine"
    expect length(parsed.results) to be 2
    expect parsed.results[0].durations to be [0.3, 0.1]
    expect parsed.results[0].mean to be parsed.results[0].stats.mean
    expect parsed.results[0].median to be parsed.results[0].stats.median
    set csv_report to hyperfine_core.export_report(report, "csv")
    expect text.starts_with(csv_report, "name,command") to be yes
    expect text.contains(csv_report, "slow") to be yes
    set markdown_report to hyperfine_core.export_report(report, "md")
    expect text.contains(markdown_report, "| Command |") to be yes
    expect text.contains(markdown_report, "| Mean |") to be yes
    expect hyperfine_core.normalize_format("MD") to be "markdown"
    expect hyperfine_core.normalize_format("unknown") to be "text"
end
test "hyperfine: parse_args handles core options and validation"
    import hyperfine_core
    set options to hyperfine_core.parse_args(["--runs", "20", "--warmup=2", "--dry-run", "--ignore-failure", "--json", "echo hi"])
    expect options.runs to be 20
    expect options.warmup to be 2
    expect options.dry_run to be yes
    expect options.ignore_failure to be yes
    expect options.output to be "json"
    expect length(options.commands) to be 1
    expect options.commands[0].command to be "echo hi"
    expect options.commands[0].name to be "echo hi"
    expect length(options.errors) to be 0
    set bad to hyperfine_core.parse_args(["--runs", "0", "--warmup=-1", "--bogus"])
    expect length(bad.errors) to be 3
    expect hyperfine_core.parse_args(["--min-runs", "8", "--max-runs", "4", "x"]).errors[0] to be "--max-runs must be at least --min-runs"
    expect hyperfine_core.parse_args(["--warmup", "abc", "cmd"]).errors to be ["--warmup needs an integer"]
    set bad_runs to hyperfine_core.parse_args(["--runs=2.5", "cmd"])
    expect bad_runs.errors to be ["--runs needs an integer"]
    set bad_step to hyperfine_core.parse_args(["--parameter-step=fast", "cmd"])
    expect bad_step.errors to be ["--parameter-step-size needs a number"]
    set aliased_step to hyperfine_core.parse_args(["--parameter-step=0.5", "--parameter-scan", "x", "1", "2", "cmd"])
    expect length(aliased_step.errors) to be 0
    expect aliased_step.parameter_step to be 0.5
    set long_step to hyperfine_core.parse_args(["--parameter-step-size=2.5", "--parameter-scan", "x", "1", "6", "cmd"])
    expect length(long_step.errors) to be 0
    expect long_step.parameter_step to be 2.5
end
test "hyperfine: parse_args supports inline parameter forms before commands"
    import hyperfine_core
    set open to "{"
    set close to "}"
    set lang_command to "echo " + open + "lang" + close
    set size_command to "echo " + open + "size" + close
    set list_options to hyperfine_core.parse_args(["--parameter-list", "lang=rust,go", lang_command])
    expect length(list_options.errors) to be 0
    expect list_options.parameters[0].name to be "lang"
    expect list_options.parameters[0].values to be ["rust", "go"]
    expect list_options.commands[0].command to be lang_command
    set scan_options to hyperfine_core.parse_args(["--parameter-scan", "size=1:3", size_command])
    expect length(scan_options.errors) to be 0
    expect scan_options.parameters[0].start to be "1"
    expect scan_options.parameters[0].finish to be "3"
    expect scan_options.commands[0].command to be size_command
    set spaced to hyperfine_core.parse_args(["-P", "size", "1", "2", size_command])
    expect length(spaced.errors) to be 0
    expect spaced.parameters[0].name to be "size"
    expect spaced.commands[0].command to be size_command
end
test "hyperfine: parse_args maps names and lifecycle options"
    import hyperfine_core
    set options to hyperfine_core.parse_args(["--name", "first", "--command-name=second", "--setup", "make", "--prepare", "prepare.sh", "--cleanup=clean", "--shell", "bash", "a", "b"])
    expect options.commands[0].name to be "first"
    expect options.commands[1].name to be "second"
    expect options.setup to be "make"
    expect options.prepare to be "prepare.sh"
    expect options.cleanup to be "clean"
    expect options.shell to be "bash"
    expect length(options.errors) to be 0
end
test "hyperfine: run_cli reports help, version, and missing commands"
    import hyperfine_core
    set help_result to hyperfine_core.run_cli(hyperfine_core.parse_args(["--help"]))
    expect help_result.ok to be yes
    expect text.contains(help_result.output, "--parameter-list") to be yes
    set version_result to hyperfine_core.run_cli(hyperfine_core.parse_args(["--version"]))
    expect version_result.output to be "app-hyperfine 0.1.0"
    set missing to hyperfine_core.run_cli(hyperfine_core.parse_args([]))
    expect missing.ok to be no
    expect missing.message to be "no command given"
end
test "hyperfine: run_cli plans dry runs without executing"
    import hyperfine_core
    set open to "{"
    set close to "}"
    set command to "echo " + open + "lang" + close
    set options to hyperfine_core.parse_args(["--dry-run", "--runs", "2", "-L", "lang", "rust,go", command])
    set result to hyperfine_core.run_cli(options)
    expect result.ok to be yes
    expect result.report is nothing to be yes
    expect text.contains(result.output, "benchmark plan") to be yes
    expect text.contains(result.output, "echo rust") to be yes
    expect text.contains(result.output, "echo go") to be yes
end
test "hyperfine: run_cli blocks live execution without replay"
    import hyperfine_core
    set result to hyperfine_core.run_cli(hyperfine_core.parse_args(["echo hi"]))
    expect result.ok to be no
    expect text.contains(result.message, "BLOCKED_BY_CORE") to be yes
    expect text.contains(result.message, "HF-001") to be yes
end
test "hyperfine: run_cli replays measurements into a report"
    import hyperfine_core
    set path to "tests/.hyperfine_cli_replay.txt"
    files.write(path, "echo hi,0.3\necho hi,0.1\n")
    set options to hyperfine_core.parse_args(["--replay", path, "--runs", "2", "--warmup", "0", "echo hi"])
    set result to hyperfine_core.run_cli(options)
    expect result.ok to be yes
    expect result.report.results[0].durations to be [0.3, 0.1]
    expect text.contains(result.output, "Benchmark 1: echo hi") to be yes
    files.delete(path)
end
test "hyperfine: main writes exported reports"
    import hyperfine_core
    import json
    set replay_path to "tests/.hyperfine_main_replay.txt"
    set export_path to "tests/.hyperfine_main_report.json"
    files.write(replay_path, "echo hi,0.2\necho hi,0.1\n")
    set result to hyperfine_core.main(["--replay", replay_path, "--runs", "2", "--warmup", "0", "--export-json", export_path, "echo hi"])
    expect result.ok to be yes
    set written to json.parse(files.read(export_path))
    expect written.app to be "app-hyperfine"
    expect written.results[0].durations to be [0.2, 0.1]
    expect collections.field(written.results[0], "times") to be [0.2, 0.1]
    files.delete(replay_path)
    files.delete(export_path)
end
