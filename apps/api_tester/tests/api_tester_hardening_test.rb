test "state: atomic_write backs up the previous file and reports failures"
    import ApiState
    set path to "tests/.at_state_atomic.txt"
    set backup to path + ".bak"
    if files.exists(path) then
        files.delete(path)
    end
    if files.exists(backup) then
        files.delete(backup)
    end
    set first to ApiState.atomic_write(path, "one\n", "report")
    expect first.ok to be yes
    expect files.read(path) to be "one\n"
    set second to ApiState.atomic_write(path, "two\n", "report")
    expect second.ok to be yes
    expect files.read(path) to be "two\n"
    expect files.read(backup) to be "one\n"
    expect files.exists(path + ".tmp") to be no
    set failed to ApiState.atomic_write("tests", "x", "report")
    expect failed.ok to be no
    expect length(failed.error) > 0 to be yes
    expect ApiState.atomic_write("", "x", "report").ok to be no
    if files.exists(path) then
        files.delete(path)
    end
    if files.exists(backup) then
        files.delete(backup)
    end
end
test "state: reports round-trip and recover from a corrupt primary file"
    import ApiState
    set path to "tests/.at_state_report.json"
    set backup to path + ".bak"
    for each item in [path, backup, path + ".tmp", backup + ".tmp"]
        if files.exists(item) then
            files.delete(item)
        end
    end
    set report to {name: "demo", requests: [{name: "one", ok: yes, passed: 1, failed: 0}], total_requests: 1, passed_requests: 1, failed_requests: 0, total_assertions: 1, passed_assertions: 1, failed_assertions: 0, ok: yes}
    expect ApiState.save_baseline(path, report).ok to be yes
    expect ApiState.save_baseline(path, report).ok to be yes
    expect ApiState.load_report(path).ok to be yes
    expect ApiState.load_report(path).report.name to be "demo"
    files.write(path, "{not json")
    expect ApiState.load_report(path).ok to be no
    set recovered to ApiState.recover_report(path)
    expect recovered.ok to be yes
    expect recovered.recovered to be yes
    expect recovered.backup_used to be yes
    expect recovered.report.name to be "demo"
    expect contains(recovered.backup, ".corrupt.") to be yes
    if files.exists(recovered.backup) then
        files.delete(recovered.backup)
    end
    if files.exists(path) then
        files.delete(path)
    end
    if files.exists(backup) then
        files.delete(backup)
    end
    set missing to ApiState.recover_report(path)
    expect missing.ok to be no
    expect missing.fresh to be yes
end
test "state: checksummed history appends skips corrupt lines and reports flakiness"
    import ApiState
    set path to "tests/.at_state_history.jsonl"
    set lock to path + ".lock"
    for each item in [path, path + ".bak", lock, lock + ".bak", lock + ".tmp", path + ".tmp"]
        if files.exists(item) then
            files.delete(item)
        end
    end
    set failed_entry to ApiState.history_entry({name: "demo", requests: [{name: "alpha", ok: no, passed: 0, failed: 1}], total_requests: 1, passed_requests: 0, failed_requests: 1, total_assertions: 1, passed_assertions: 0, failed_assertions: 1, ok: no}, 100)
    set passed_entry to ApiState.history_entry({name: "demo", requests: [{name: "alpha", ok: yes, passed: 1, failed: 0}], total_requests: 1, passed_requests: 1, failed_requests: 0, total_assertions: 1, passed_assertions: 1, failed_assertions: 0, ok: yes}, 200)
    set added_failed to ApiState.append_history(path, failed_entry, 10)
    expect added_failed.ok to be yes
    set added_passed to ApiState.append_history(path, passed_entry, 10)
    expect added_passed.ok to be yes
    expect added_passed.count to be 2
    set loaded to ApiState.load_history(path)
    expect loaded.ok to be yes
    expect loaded.valid to be 2
    expect loaded.invalid to be 0
    set summary to ApiState.history_summary(loaded.entries)
    expect summary.runs to be 2
    expect summary.passed_runs to be 1
    expect summary.failed_runs to be 1
    expect summary.flaky to be ["alpha"]
    files.append(path, "broken checksum line\n")
    set with_bad to ApiState.load_history(path)
    expect with_bad.ok to be yes
    expect with_bad.valid to be 2
    expect with_bad.invalid to be 1
    expect with_bad.recovered to be yes
    set third_entry to ApiState.history_entry({name: "demo", requests: [{name: "beta", ok: yes, passed: 1, failed: 0}], total_requests: 1, passed_requests: 1, failed_requests: 0, total_assertions: 1, passed_assertions: 1, failed_assertions: 0, ok: yes}, 300)
    set pruned to ApiState.append_history(path, third_entry, 2)
    expect pruned.ok to be yes
    expect pruned.count to be 2
    expect pruned.pruned to be 1
    set after_prune to ApiState.load_history(path)
    expect after_prune.valid to be 2
    expect after_prune.invalid to be 0
    for each item in [path, path + ".bak", lock, lock + ".bak", lock + ".tmp", path + ".tmp"]
        if files.exists(item) then
            files.delete(item)
        end
    end
end
test "state: lock rejects a live owner and takes over a stale one"
    import ApiState
    set path to "tests/.at_state_lock.lock"
    for each item in [path, path + ".bak", path + ".tmp"]
        if files.exists(item) then
            files.delete(item)
        end
    end
    set pid to ApiState.current_pid()
    if pid > 0 then
        set acquired to ApiState.acquire_lock(path, pid)
        expect acquired.ok to be yes
        expect ApiState.acquire_lock(path, pid).ok to be yes
        set other_pid to 0
        try
            for each candidate_name in path.list("/proc")
                if regex.is_match(candidate_name, "^[0-9]+$") then
                    set candidate_pid to to_number(candidate_name)
                    if candidate_pid is not pid and ApiState.pid_alive(candidate_pid) is yes then
                        set other_pid to candidate_pid
                    end
                end
            end
        catch lock_list_error
            set other_pid to 0
        end
        if other_pid > 0 then
            expect ApiState.acquire_lock(path, other_pid).ok to be no
            expect ApiState.release_lock(path, other_pid).ok to be no
        end
        files.write(path, json.stringify({pid: 999999, started_at: "x", app: "api_tester", version: "0.2.0"}))
        set stale to ApiState.acquire_lock(path, pid)
        expect stale.ok to be yes
        expect stale.stale to be yes
        expect ApiState.release_lock(path, pid).ok to be yes
        expect files.exists(path) to be no
    else
        expect ApiState.acquire_lock(path, 0).ok to be yes
        expect ApiState.release_lock(path, 0).ok to be yes
    end
    for each item in [path, path + ".bak", path + ".tmp"]
        if files.exists(item) then
            files.delete(item)
        end
    end
end
test "runner: batches filters and per-request tags are deterministic"
    import ApiRunner
    import ApiRequests
    set first to ApiRequests.parse_request({name: "alpha one", url: "http://example.test/text", tags: ["smoke"]}, 1).request
    set second to ApiRequests.parse_request({name: "beta two", url: "http://example.test/json", tags: ["deep", "smoke"]}, 2).request
    set third to ApiRequests.parse_request({name: "gamma three", url: "http://example.test/post", tags: ["deep"]}, 3).request
    set batches to ApiRunner.schedule_batches([first, second, third], 2)
    expect length(batches) to be 2
    expect length(batches[0]) to be 2
    expect length(batches[1]) to be 1
    expect length(ApiRunner.schedule_batches([first, second, third], 0)) to be 3
    set smoke to ApiRunner.filter_requests([first, second, third], "", "smoke")
    expect length(smoke) to be 2
    expect smoke[0].name to be "alpha one"
    set filtered to ApiRunner.filter_requests([first, second, third], "beta", "")
    expect length(filtered) to be 1
    expect filtered[0].name to be "beta two"
    set both to ApiRunner.filter_requests([first, second, third], "gamma", "deep")
    expect length(both) to be 1
    expect length(ApiRunner.filter_requests([first, second, third], "nothing", "")) to be 0
end
test "runner: retries recover after transient failures and record sleeps"
    import ApiRunner
    import ApiRequests
    import ApiTesterFixtures
    set path to "tests/.api_tester_retry_state.json"
    set sleeps to "tests/.api_tester_sleeps.txt"
    for each item in [path, sleeps]
        if files.exists(item) then
            files.delete(item)
        end
    end
    files.write(path, json.stringify({attempts: 0, fail_until: 2, body: "retry-ok"}))
    set request to ApiRequests.parse_request({name: "retry", url: "http://example.test/retry", retries: 2, retry_delay: 0.5, assertions: [{path: "body", operator: "equals", value: "retry-ok"}]}, 1).request
    set report to ApiTesterFixtures.run_suite_retry({name: "retry", requests: [request]}, {retries: 2, retry_delay: 0.5})
    expect report.ok to be yes
    expect report.total_requests to be 1
    expect report.retries_used to be 2
    expect report.requests[0].attempts to be 3
    expect report.requests[0].retried to be yes
    expect report.requests[0].response.body to be "retry-ok"
    set sleep_lines to files.lines(sleeps)
    expect length(sleep_lines) to be 2
    expect sleep_lines[0] to be "0.5"
    expect sleep_lines[1] to be "1"
    files.delete(path)
    files.delete(sleeps)
end
test "runner: exhausted retries and fail-fast bound the work"
    import ApiRunner
    import ApiRequests
    import ApiTesterFixtures
    set path to "tests/.api_tester_retry_state.json"
    if files.exists(path) then
        files.delete(path)
    end
    files.write(path, json.stringify({attempts: 0, fail_until: 100, body: "never"}))
    set request to ApiRequests.parse_request({name: "always fails", url: "http://example.test/retry", retries: 1}, 1).request
    set report to ApiTesterFixtures.run_suite_retry_nosleep({name: "retry", requests: [request]}, {retries: 1, retry_delay: 0})
    expect report.ok to be no
    expect report.requests[0].attempts to be 2
    expect report.retries_used to be 1
    expect contains(report.requests[0].response.error, "attempt 2 failed") to be yes
    files.delete(path)
    set first to ApiRequests.parse_request({name: "bad", url: "http://example.test/error"}, 1).request
    set second to ApiRequests.parse_request({name: "good", url: "http://example.test/text"}, 2).request
    set stopped to ApiTesterFixtures.run_suite_options({name: "fast", requests: [first, second]}, {fail_fast: yes}, nothing)
    expect stopped.ok to be no
    expect stopped.total_requests to be 1
    expect stopped.failed_requests to be 1
    expect stopped.not_run to be 1
end
test "runner: dry-run plans requests without calling the transport"
    import ApiRunner
    import ApiRequests
    import ApiTesterFixtures
    set path to "tests/.api_tester_count.txt"
    if files.exists(path) then
        files.delete(path)
    end
    set requests to [ApiRequests.parse_request({name: "one", url: "http://example.test/text"}, 1).request, ApiRequests.parse_request({name: "two", url: "http://example.test/json"}, 2).request, ApiRequests.parse_request({name: "three", url: "http://example.test/post"}, 3).request]
    set report to ApiTesterFixtures.run_suite_count({name: "plan", requests: requests}, {dry_run: yes, concurrency: 2, max_requests: 2})
    expect report.ok to be yes
    expect report.total_requests to be 2
    expect report.skipped_requests to be 2
    expect report.not_run to 0
    expect report.filtered_out to 1
    expect report.batches to be 1
    expect report.total_assertions to be 0
    expect report.requests[0].skipped to be yes
    expect files.exists(path) to be no
    if files.exists(path) then
        files.delete(path)
    end
end
test "requests: tags retries and retry delays are validated"
    import ApiRequests
    set parsed to ApiRequests.parse_request({url: "http://example.test/x", tags: ["smoke", " api "], retries: "2", retry_delay: "0.25"}, 1)
    expect parsed.ok to be yes
    expect parsed.request.tags to be ["smoke", "api"]
    expect parsed.request.retries to be 2
    expect parsed.request.retry_delay to be 0.25
    expect ApiRequests.parse_request({url: "http://x", tags: "no"}, 1).ok to be no
    expect ApiRequests.parse_request({url: "http://x", tags: [1]}, 1).ok to be no
    expect ApiRequests.parse_request({url: "http://x", retries: "many"}, 1).ok to be no
    expect ApiRequests.parse_request({url: "http://x", retries: -1}, 1).ok to be no
    expect ApiRequests.parse_request({url: "http://x", retry_delay: "soon"}, 1).ok to be no
    expect ApiRequests.parse_request({url: "http://x", retry_delay: -1}, 1).ok to be no
end
test "requests: suite files tolerate a UTF-8 BOM and empty request lists"
    import ApiRequests
    set path to "tests/.at_state_bom.json"
    files.write(path, "\uFEFF{\"name\": \"bom\", \"requests\": [{\"url\": \"http://example.test/text\"}]}\n")
    set loaded to ApiRequests.load_suite(path)
    expect loaded.ok to be yes
    expect loaded.suite.name to be "bom"
    expect length(loaded.suite.requests) to be 1
    files.write(path, "{\"name\": \"empty\", \"requests\": []}")
    set empty to ApiRequests.load_suite(path)
    expect empty.ok to be yes
    expect length(empty.suite.requests) to be 0
    files.delete(path)
end
test "tester: parse_arguments understands the extended CLI"
    import ApiTester
    set parsed to ApiTester.parse_arguments(["suite.json", "--format=tap", "--output=out.txt", "--history", "h.jsonl", "--baseline", "base.json", "--update-baseline", "--retries", "3", "--retry-delay", "1.5", "--concurrency", "4", "--max-requests", "9", "--filter", "health", "--tag", "smoke", "--fail-fast", "--dry-run", "--quiet"])
    expect parsed.error is nothing to be yes
    expect parsed.format to be "tap"
    expect parsed.output to be "out.txt"
    expect parsed.history to be "h.jsonl"
    expect parsed.baseline to be "base.json"
    expect parsed.update_baseline to be yes
    expect parsed.retries to be 3
    expect parsed.retry_delay to be 1.5
    expect parsed.concurrency to be 4
    expect parsed.max_requests to be 9
    expect parsed.filter to be "health"
    expect parsed.tag to be "smoke"
    expect parsed.fail_fast to be yes
    expect parsed.dry_run to be yes
    expect parsed.quiet to be yes
    set json_mode to ApiTester.parse_arguments(["suite.json", "--json"])
    expect json_mode.json to be yes
    expect json_mode.format to be "json"
    set text_mode to ApiTester.parse_arguments(["suite.json", "--json", "--format", "text"])
    expect text_mode.json to be no
    expect text_mode.format to be "text"
    expect ApiTester.parse_arguments(["--version"]).version to be yes
    expect ApiTester.parse_arguments(["suite.json", "--list"]).list to be yes
    expect contains(ApiTester.parse_arguments(["--format", "yaml", "suite.json"]).error, "--format") to be yes
    expect contains(ApiTester.parse_arguments(["--retries", "-1", "suite.json"]).error, "retries") to be yes
    expect contains(ApiTester.parse_arguments(["--concurrency", "0", "suite.json"]).error, "concurrency") to be yes
    expect contains(ApiTester.parse_arguments(["--update-baseline", "suite.json"]).error, "--update-baseline") to be yes
    expect contains(ApiTester.parse_arguments(["--output=", "suite.json"]).error, "--output") to be yes
    expect contains(ApiTester.parse_arguments(["--history"]).error, "--history") to be yes
    expect contains(ApiTester.parse_arguments(["--baseline"]).error, "--baseline") to be yes
    expect contains(ApiTester.parse_arguments(["--retry-delay", "fast", "suite.json"]).error, "retry delay") to be yes
    expect contains(ApiTester.parse_arguments(["--max-requests", "0", "suite.json"]).error, "max requests") to be yes
    expect contains(ApiTester.parse_arguments(["--filter"]).error, "--filter") to be yes
    expect contains(ApiTester.parse_arguments(["--tag"]).error, "--tag") to be yes
    expect ApiTester.parse_arguments(["--", "suite.json"]).suite_path to be "suite.json"
end
test "tester: run_cli persists reports history and baseline comparisons"
    import ApiTester
    import ApiState
    import ApiTesterFixtures
    set suite_path to "tests/.at_state_suite.json"
    set output_path to "tests/.at_state_output.json"
    set history_path to "tests/.at_state_cli_history.jsonl"
    set baseline_path to "tests/.at_state_baseline.json"
    set lock_path to history_path + ".lock"
    for each item in [suite_path, output_path, history_path, baseline_path, lock_path, lock_path + ".bak", lock_path + ".tmp", history_path + ".bak", baseline_path + ".bak"]
        if files.exists(item) then
            files.delete(item)
        end
    end
    files.write(suite_path, json.stringify({name: "cli", requests: [{name: "good", url: "http://example.test/text", assertions: [{path: "body", operator: "contains", value: "hello"}]}]}))
    set first to ApiTesterFixtures.run_cli_sample([suite_path, "--output", output_path, "--history", history_path, "--baseline", baseline_path, "--update-baseline", "--format", "json"])
    expect first.error is nothing to be yes
    expect first.ok to be yes
    expect first.output_saved to be yes
    expect first.history_appended to be yes
    expect first.baseline_saved to be yes
    expect files.exists(output_path) to be yes
    expect files.exists(baseline_path) to be yes
    set saved to ApiState.load_report(output_path)
    expect saved.ok to be yes
    expect saved.report.ok to be yes
    set history to ApiState.load_history(history_path)
    expect history.ok to be yes
    expect history.valid to be 1
    files.write(suite_path, json.stringify({name: "cli", requests: [{name: "good", url: "http://example.test/text", assertions: [{path: "body", operator: "equals", value: "nope"}]}]}))
    set second to ApiTesterFixtures.run_cli_sample([suite_path, "--baseline", baseline_path])
    expect second.ok to be no
    expect second.comparison.ok to be yes
    expect second.comparison.regressed to be yes
    expect length(second.comparison.regressions) to be 1
    expect second.regressed to be yes
    expect contains(second.text, "Baseline:") to be yes
    expect contains(second.text, "REGRESSION good") to be yes
    set listed to ApiTesterFixtures.run_cli_sample([suite_path, "--list"])
    expect listed.ok to be yes
    expect listed.action to be "list"
    expect contains(listed.text, "Suite: cli") to be yes
    expect contains(listed.text, "good") to be yes
    for each item in [suite_path, output_path, history_path, baseline_path, lock_path, lock_path + ".bak", lock_path + ".tmp", history_path + ".bak", baseline_path + ".bak", output_path + ".bak"]
        if files.exists(item) then
            files.delete(item)
        end
    end
end
test "tester: run_cli formats TAP JUnit and quiet output"
    import ApiTester
    import ApiTesterFixtures
    set suite_path to "tests/.at_state_formats.json"
    if files.exists(suite_path) then
        files.delete(suite_path)
    end
    files.write(suite_path, json.stringify({name: "formats", requests: [{name: "bad <&>", url: "http://example.test/error", assertions: [{path: "body", operator: "equals", value: "x"}]}]}))
    set tap to ApiTesterFixtures.run_cli_sample([suite_path, "--format", "tap"])
    expect tap.error is nothing to be yes
    expect contains(tap.text, "TAP version 13") to be yes
    expect contains(tap.text, "not ok 1") to be yes
    expect contains(tap.text, "transport error: connection refused") to be yes
    set junit to ApiTesterFixtures.run_cli_sample([suite_path, "--format", "junit"])
    expect contains(junit.text, "<testsuite") to be yes
    expect contains(junit.text, "failures=\"1\"") to be yes
    expect contains(junit.text, "bad &lt;&amp;&gt;") to be yes
    expect contains(junit.text, "<failure") to be yes
    set quiet to ApiTesterFixtures.run_cli_sample([suite_path, "--quiet"])
    expect quiet.text to be "Result: FAIL"
    set dry to ApiTesterFixtures.run_cli_sample([suite_path, "--dry-run"])
    expect dry.ok to be yes
    expect contains(dry.text, "Result: PASS") to be yes
    expect dry.report.skipped_requests to be 1
    set help to ApiTesterFixtures.run_cli_sample(["--help"])
    expect help.action to be "help"
    expect contains(help.text, "--history") to be yes
    set version to ApiTesterFixtures.run_cli_sample(["--version"])
    expect version.action to be "version"
    expect version.text to be "api_tester 0.2.0"
    files.delete(suite_path)
end
test "tester: persistence failures fail the run"
    import ApiTester
    import ApiTesterFixtures
    set suite_path to "tests/.at_state_warn.json"
    set output_path to "tests/.at_state_missing/out.json"
    set history_path to "tests/.at_state_missing/history.jsonl"
    if files.exists(suite_path) then
        files.delete(suite_path)
    end
    files.write(suite_path, json.stringify({name: "warn", requests: [{name: "good", url: "http://example.test/text"}]}))
    set result to ApiTesterFixtures.run_cli_sample([suite_path, "--output", output_path, "--history", history_path])
    expect result.error is not nothing to be yes
    expect result.output_saved to be no
    expect result.history_appended to be no
    expect length(result.warnings) to be 2
    expect result.ok to be no
    set baseline_path to "tests/.at_state_missing/base.json"
    set baseline_result to ApiTesterFixtures.run_cli_sample([suite_path, "--baseline", baseline_path, "--update-baseline"])
    expect baseline_result.error is not nothing to be yes
    expect baseline_result.baseline_saved to be no
    expect baseline_result.ok to be no
    files.delete(suite_path)
end
test "state: baseline comparison keys survive reordering and insertion"
    import ApiState
    set base_a to {name: "alpha", request: {method: "GET", url: "http://example.test/a"}, ok: yes, passed: 1, failed: 0}
    set base_b to {name: "beta", request: {method: "GET", url: "http://example.test/b"}, ok: yes, passed: 1, failed: 0}
    set base_c to {name: "gamma", request: {method: "GET", url: "http://example.test/c"}, ok: yes, passed: 1, failed: 0}
    set baseline to {name: "suite", requests: [base_a, base_b, base_c], ok: yes}
    set current_b to {name: "beta", request: {method: "GET", url: "http://example.test/b"}, ok: no, passed: 0, failed: 1}
    set reordered to {name: "suite", requests: [base_c, base_a, current_b], ok: no}
    set compared to ApiState.compare_reports(baseline, reordered)
    expect compared.ok to be yes
    expect compared.regressed to be yes
    expect length(compared.regressions) to be 1
    expect compared.regressions[0].name to be "beta"
    expect length(compared.new) to be 0
    expect length(compared.removed) to be 0
    expect compared.unchanged to be 2
    set inserted_new to {name: "delta", request: {method: "GET", url: "http://example.test/d"}, ok: yes, passed: 1, failed: 0}
    set with_insert to {name: "suite", requests: [inserted_new, base_a, base_c, current_b], ok: no}
    set inserted to ApiState.compare_reports(baseline, with_insert)
    expect inserted.ok to be yes
    expect inserted.regressed to be yes
    expect inserted.regressions[0].name to be "beta"
    expect length(inserted.new) to be 1
    expect inserted.new[0].name to be "delta"
    expect length(inserted.removed) to be 0
end
test "tester: baseline regressions appear in JSON TAP JUnit and output"
    import ApiTester
    import ApiTesterFixtures
    set suite_path to "tests/.at_machine_suite.json"
    set baseline_path to "tests/.at_machine_baseline.json"
    set output_path to "tests/.at_machine_output.json"
    for each item in [suite_path, baseline_path, output_path, baseline_path + ".bak", baseline_path + ".tmp", output_path + ".bak", output_path + ".tmp"]
        if files.exists(item) then
            files.delete(item)
        end
    end
    files.write(suite_path, json.stringify({name: "machine", requests: [{name: "good", url: "http://example.test/text", assertions: [{path: "body", operator: "contains", value: "hello"}]}]}))
    set seeded to ApiTesterFixtures.run_cli_sample([suite_path, "--baseline", baseline_path, "--update-baseline", "--format", "json"])
    expect seeded.ok to be yes
    expect seeded.baseline_saved to be yes
    files.write(suite_path, json.stringify({name: "machine", requests: [{name: "good", url: "http://example.test/text", assertions: [{path: "body", operator: "equals", value: "nope"}]}]}))
    set json_result to ApiTesterFixtures.run_cli_sample([suite_path, "--baseline", baseline_path, "--format", "json"])
    expect json_result.regressed to be yes
    expect contains(json_result.text, "\"regressed\": true") to be yes
    expect contains(json_result.text, "\"comparison\"") to be yes
    set tap_result to ApiTesterFixtures.run_cli_sample([suite_path, "--baseline", baseline_path, "--format", "tap"])
    expect contains(tap_result.text, "# Baseline: regressed=yes") to be yes
    expect contains(tap_result.text, "# REGRESSION good") to be yes
    set junit_result to ApiTesterFixtures.run_cli_sample([suite_path, "--baseline", baseline_path, "--format", "junit"])
    expect contains(junit_result.text, "name=\"regressed\" value=\"true\"") to be yes
    expect contains(junit_result.text, "name=\"regression\" value=\"good\"") to be yes
    set output_result to ApiTesterFixtures.run_cli_sample([suite_path, "--baseline", baseline_path, "--format", "json", "--output", output_path])
    expect output_result.ok to be no
    expect output_result.output_saved to be yes
    expect contains(files.read(output_path), "\"regressed\": true") to be yes
    set text_output_path to "tests/.at_machine_output.txt"
    if files.exists(text_output_path) then
        files.delete(text_output_path)
    end
    set text_output to ApiTesterFixtures.run_cli_sample([suite_path, "--baseline", baseline_path, "--output", text_output_path])
    expect text_output.output_saved to be yes
    expect contains(files.read(text_output_path), "REGRESSION good") to be yes
    for each item in [suite_path, baseline_path, output_path, text_output_path, baseline_path + ".bak", baseline_path + ".tmp", output_path + ".bak", output_path + ".tmp", text_output_path + ".bak", text_output_path + ".tmp"]
        if files.exists(item) then
            files.delete(item)
        end
    end
end
test "tester: aliased persistence paths are rejected before writing"
    import ApiTester
    import ApiTesterFixtures
    set plain to ApiTesterFixtures.run_cli_sample(["--url", "http://example.test/text", "--history", "tests/.at_alias.jsonl", "--output", "./tests/.at_alias.jsonl"])
    expect plain.ok to be no
    expect contains(plain.error, "paths must be distinct") to be yes
    set dotted to ApiTesterFixtures.run_cli_sample(["--url", "http://example.test/text", "--baseline", "tests/.at_alias.json", "--output", "tests/nested/../.at_alias.json"])
    expect dotted.ok to be no
    expect contains(dotted.error, "paths must be distinct") to be yes
    set lock_alias to ApiTesterFixtures.run_cli_sample(["--url", "http://example.test/text", "--history", "tests/.at_alias", "--baseline", "tests/.at_alias.lock"])
    expect lock_alias.ok to be no
    expect contains(lock_alias.error, "paths must be distinct") to be yes
    set suite_path to "tests/.at_alias_suite.json"
    files.write(suite_path, json.stringify({name: "alias", requests: [{url: "http://example.test/text"}]}))
    set input_alias to ApiTesterFixtures.run_cli_sample([suite_path, "--output", "./tests/../tests/.at_alias_suite.json"])
    expect input_alias.ok to be no
    expect contains(input_alias.error, "paths must be distinct") to be yes
    files.delete(suite_path)
end
test "state: oversized history files and lines are rejected"
    import ApiState
    set path to "tests/.at_oversized_history.jsonl"
    set lock to path + ".lock"
    for each item in [path, path + ".bak", path + ".tmp", lock, lock + ".bak", lock + ".tmp"]
        if files.exists(item) then
            files.delete(item)
        end
    end
    set long_line to text.pad("", 70000, "x")
    files.write(path, long_line + "\n")
    set too_long to ApiState.load_history(path)
    expect too_long.ok to be yes
    expect too_long.valid to be 0
    expect too_long.invalid to be 1
    set before_length to length(files.read(path))
    set entry to ApiState.history_entry({name: "demo", requests: [{name: "one", ok: yes, passed: 1, failed: 0}], ok: yes}, 1)
    set appended to ApiState.append_history(path, entry, 10)
    expect appended.ok to be yes
    expect appended.appended to be yes
    expect appended.repaired to be 1
    expect length(files.read(path)) < before_length to be yes
    set after_append to ApiState.load_history(path)
    expect after_append.ok to be yes
    expect after_append.valid to be 1
    expect after_append.invalid to be 0
    set chunks to []
    set chunk_index to 0
    while chunk_index < 9
        append("chunks", text.pad("", 1000000, "x"))
        set chunk_index to chunk_index + 1
    end
    files.write(path, join(chunks, ""))
    set too_big to ApiState.load_history(path)
    expect too_big.ok to be no
    expect contains(too_big.error, "too large") to be yes
    set big_append to ApiState.append_history(path, entry, 10)
    expect big_append.ok to be no
    for each item in [path, path + ".bak", path + ".tmp", lock, lock + ".bak", lock + ".tmp"]
        if files.exists(item) then
            files.delete(item)
        end
    end
end
test "assertions: non-finite and out-of-precision numbers are rejected deterministically"
    import ApiAssertions
    set response to {ok: yes, body: "{\"n\": 9007199254740993}", error: nothing}
    set resolved to ApiAssertions.resolve(response, "json.n")
    expect resolved.ok to be no
    expect contains(resolved.error, "not valid JSON") to be yes
    set safe_response to {ok: yes, body: "{\"n\": 9007199254740992}", error: nothing}
    expect ApiAssertions.run_assertion(safe_response, {path: "json.n", operator: "equals", value: 9007199254740992}).passed to be yes
    expect ApiAssertions.run_assertion(safe_response, {path: "json.n", operator: "equals", value: "9007199254740993"}).passed to be no
    expect ApiAssertions.numeric_or_nothing("9007199254740993") is nothing to be yes
    expect ApiAssertions.numeric_or_nothing("nan") is nothing to be yes
    expect ApiAssertions.numeric_or_nothing("inf") is nothing to be yes
    expect ApiAssertions.compare_values("9007199254740993", "9007199254740992") to be 1
    expect ApiAssertions.evaluate(9007199254740992, "greater than", "9007199254740993").passed to be no
    expect ApiAssertions.evaluate(9007199254740992, "less than", "9007199254740993").passed to be yes
    expect ApiAssertions.type_matches("nan", "int") to be no
end
test "requests: url validation rejects types schemes whitespace and control characters"
    import ApiRequests
    expect ApiRequests.parse_request({url: 123}, 1).ok to be no
    expect ApiRequests.parse_request({url: {a: 1}}, 1).ok to be no
    expect ApiRequests.parse_request({url: [1, 2]}, 1).ok to be no
    expect ApiRequests.parse_request({url: yes}, 1).ok to be no
    expect ApiRequests.parse_request({url: "ftp://example.test/x"}, 1).ok to be no
    expect ApiRequests.parse_request({url: "file:///etc/passwd"}, 1).ok to be no
    expect ApiRequests.parse_request({url: "http://example.test/a b"}, 1).ok to be no
    expect ApiRequests.parse_request({url: "http://example.test/a\r\nX-Injected: yes"}, 1).ok to be no
    expect ApiRequests.parse_request({url: "http://example.test/a\u0007"}, 1).ok to be no
    expect ApiRequests.parse_request({url: "http://example.test/a"}, 1).ok to be yes
    expect ApiRequests.parse_request({url: "https://localhost:8443/x"}, 1).ok to be no
    expect contains(ApiRequests.parse_request({url: "https://localhost:8443/x"}, 1).error, "url") to be yes
    expect ApiRequests.parse_request({url: "http://169.254.169.254/latest/meta-data"}, 1).ok to be no
    expect ApiRequests.parse_request({url: "http://127.0.0.1/x"}, 1).ok to be no
    expect ApiRequests.parse_request({url: "http://127.1/x"}, 1).ok to be no
    expect ApiRequests.parse_request({url: "http://0177.0.0.1/x"}, 1).ok to be no
    expect ApiRequests.parse_request({url: "http://0x7f.0.0.1/x"}, 1).ok to be no
    expect ApiRequests.parse_request({url: "http://[::1]/x"}, 1).ok to be no
    expect ApiRequests.parse_request({url: "http://[0::1]/x"}, 1).ok to be no
    expect ApiRequests.parse_request({url: "http://[::ffff:127.0.0.1]/x"}, 1).ok to be no
    expect ApiRequests.parse_request({url: "HTTP://Example.test/x"}, 1).ok to be yes
end
test "tester: suite mode rejects request-only flags while direct mode accepts them"
    import ApiTester
    set with_assert to ApiTester.parse_arguments(["suite.json", "--assert", "body", "equals", "x"])
    expect contains(with_assert.error, "--assert") to be yes
    set with_method to ApiTester.parse_arguments(["suite.json", "--method", "POST"])
    expect contains(with_method.error, "--method") to be yes
    set with_data to ApiTester.parse_arguments(["suite.json", "--data", "x"])
    expect contains(with_data.error, "--data") to be yes
    set direct to ApiTester.parse_arguments(["--url", "http://example.test/post", "--method", "POST", "--data", "x", "--assert", "body", "equals", "x"])
    expect direct.error is nothing to be yes
end
test "tester: dry-run still persists baseline history and output"
    import ApiState
    import ApiTesterFixtures
    set suite_path to "tests/.at_dry_suite.json"
    set baseline_path to "tests/.at_dry_baseline.json"
    set history_path to "tests/.at_dry_history.jsonl"
    set output_path to "tests/.at_dry_output.json"
    set lock_path to history_path + ".lock"
    for each item in [suite_path, baseline_path, history_path, output_path, lock_path, lock_path + ".bak", lock_path + ".tmp", history_path + ".bak", history_path + ".tmp", baseline_path + ".bak", baseline_path + ".tmp", output_path + ".bak", output_path + ".tmp"]
        if files.exists(item) then
            files.delete(item)
        end
    end
    files.write(suite_path, json.stringify({name: "dry", requests: [{name: "one", url: "http://example.test/text", assertions: [{path: "body", operator: "equals", value: "nope"}]}]}))
    set result to ApiTesterFixtures.run_cli_sample([suite_path, "--dry-run", "--format", "json", "--baseline", baseline_path, "--update-baseline", "--history", history_path, "--output", output_path])
    expect result.ok to be yes
    expect result.regressed to be no
    expect result.baseline_saved to be yes
    expect result.history_appended to be yes
    expect result.output_saved to be yes
    expect result.report.skipped_requests to be 1
    expect ApiState.load_history(history_path).valid to be 1
    expect ApiState.load_report(output_path).ok to be yes
    expect ApiState.load_report(baseline_path).ok to be yes
    for each item in [suite_path, baseline_path, history_path, output_path, lock_path, lock_path + ".bak", lock_path + ".tmp", history_path + ".bak", history_path + ".tmp", baseline_path + ".bak", baseline_path + ".tmp", output_path + ".bak", output_path + ".tmp"]
        if files.exists(item) then
            files.delete(item)
        end
    end
end
