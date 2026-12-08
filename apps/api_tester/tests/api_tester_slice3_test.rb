test "state: repair_history rewrites valid lines and backs up a corrupt file"
    import ApiState
    set path to "tests/.at_s3_repair.jsonl"
    set lock to path + ".lock"
    for each item in [path, path + ".bak", path + ".tmp", lock, lock + ".bak", lock + ".tmp"]
        if files.exists(item) then
            files.delete(item)
        end
    end
    set first to ApiState.history_entry({name: "demo", requests: [{name: "alpha", ok: yes, passed: 1, failed: 0}], ok: yes}, 10)
    set second to ApiState.history_entry({name: "demo", requests: [{name: "alpha", ok: no, passed: 0, failed: 1}], ok: no}, 20)
    set healthy to ApiState.encode_history_line(first) + "\n" + ApiState.encode_history_line(second) + "\n"
    files.write(path, healthy + "corrupt line\n")
    set loaded to ApiState.load_history(path)
    expect loaded.ok to be yes
    expect loaded.valid to be 2
    expect loaded.invalid to be 1
    set repaired to ApiState.repair_history(path)
    expect repaired.ok to be yes
    expect repaired.repaired to be 1
    expect repaired.valid to be 2
    expect repaired.invalid to be 0
    expect files.exists(path + ".bak") to be yes
    set after to ApiState.load_history(path)
    expect after.valid to be 2
    expect after.invalid to be 0
    set again to ApiState.repair_history(path)
    expect again.ok to be yes
    expect again.repaired to be 0
    for each item in [path, path + ".bak", path + ".tmp", lock, lock + ".bak", lock + ".tmp"]
        if files.exists(item) then
            files.delete(item)
        end
    end
    set missing to ApiState.repair_history(path)
    expect missing.ok to be yes
    expect missing.fresh to be yes
    expect missing.repaired to be 0
end
test "state: append_history self-heals corrupt lines below the prune limit"
    import ApiState
    set path to "tests/.at_s3_selfheal.jsonl"
    set lock to path + ".lock"
    for each item in [path, path + ".bak", path + ".tmp", lock, lock + ".bak", lock + ".tmp"]
        if files.exists(item) then
            files.delete(item)
        end
    end
    set first to ApiState.history_entry({name: "demo", requests: [{name: "alpha", ok: yes, passed: 1, failed: 0}], ok: yes}, 10)
    files.write(path, ApiState.encode_history_line(first) + "\nnot a history line\n")
    set second to ApiState.history_entry({name: "demo", requests: [{name: "alpha", ok: yes, passed: 1, failed: 0}], ok: yes}, 20)
    set appended to ApiState.append_history(path, second, 100)
    expect appended.ok to be yes
    expect appended.repaired to be 1
    expect appended.count to be 2
    expect appended.recovered to be yes
    set after to ApiState.load_history(path)
    expect after.valid to be 2
    expect after.invalid to be 0
    for each item in [path, path + ".bak", path + ".tmp", lock, lock + ".bak", lock + ".tmp"]
        if files.exists(item) then
            files.delete(item)
        end
    end
end
test "state: recover_report restores the primary from a valid backup"
    import ApiState
    set path to "tests/.at_s3_restore.json"
    set backup to path + ".bak"
    for each item in [path, backup, path + ".tmp", backup + ".tmp"]
        if files.exists(item) then
            files.delete(item)
        end
    end
    set report to {name: "restore", requests: [{name: "one", request: {method: "GET", url: "http://example.test/text"}, ok: yes, passed: 1, failed: 0}], ok: yes}
    expect ApiState.save_baseline(path, report).ok to be yes
    expect ApiState.save_baseline(path, report).ok to be yes
    files.write(path, "{broken json")
    set recovered to ApiState.recover_report(path)
    expect recovered.ok to be yes
    expect recovered.recovered to be yes
    expect recovered.restored to be yes
    expect recovered.backup_used to be yes
    expect ApiState.load_report(path).ok to be yes
    if files.exists(recovered.backup) then
        files.delete(recovered.backup)
    end
    files.delete(path)
    set from_backup to ApiState.recover_report(path)
    expect from_backup.ok to be yes
    expect from_backup.backup_used to be yes
    expect from_backup.restored to be yes
    expect ApiState.load_report(path).ok to be yes
    for each item in [path, backup, path + ".tmp", backup + ".tmp"]
        if files.exists(item) then
            files.delete(item)
        end
    end
end
test "state: load_report rejects malformed report structures"
    import ApiState
    set path to "tests/.at_s3_malformed.json"
    if files.exists(path) then
        files.delete(path)
    end
    files.write(path, "{\"name\": \"bad\", \"requests\": \"no\"}")
    set bad_requests to ApiState.load_report(path)
    expect bad_requests.ok to be no
    expect contains(bad_requests.error, "invalid structure") to be yes
    files.write(path, "{\"name\": 7, \"requests\": []}")
    expect ApiState.load_report(path).ok to be no
    files.write(path, "{\"name\": \"bad\", \"requests\": [1]}")
    expect ApiState.load_report(path).ok to be no
    files.write(path, "{\"name\": \"ok\", \"requests\": [], \"ok\": \"yes\"}")
    expect ApiState.load_report(path).ok to be no
    files.write(path, "{\"name\": \"ok\", \"requests\": [{\"name\": \"one\"}], \"ok\": true}")
    set good to ApiState.load_report(path)
    expect good.ok to be yes
    expect good.report.name to be "ok"
    files.delete(path)
end
test "runner: fail_empty fails empty and fully filtered plans"
    import ApiRunner
    import ApiRequests
    import ApiTesterFixtures
    set parsed to ApiRequests.parse_suite({name: "empty-check", requests: [{name: "only", url: "http://example.test/text"}]})
    set suite to parsed.suite
    set filtered to ApiTesterFixtures.run_suite_options(suite, {filter: "missing", fail_empty: yes}, nothing)
    expect filtered.ok to be no
    expect filtered.empty to be yes
    expect filtered.total_requests to be 0
    expect filtered.filtered_out to be 1
    set tolerated to ApiTesterFixtures.run_suite_options(suite, {filter: "missing"}, nothing)
    expect tolerated.ok to be yes
    expect tolerated.empty to be yes
    set empty_suite to ApiRequests.parse_suite({name: "none", requests: []}).suite
    expect ApiTesterFixtures.run_suite_options(empty_suite, {fail_empty: yes}, nothing).ok to be no
    expect ApiTesterFixtures.run_suite_options(empty_suite, {}, nothing).ok to be yes
    set healthy to ApiTesterFixtures.run_suite_options(suite, {fail_empty: yes}, nothing)
    expect healthy.ok to be yes
    expect healthy.empty to be no
end
test "runner: reports selected counts and deterministic batch sizes"
    import ApiRunner
    import ApiRequests
    import ApiTesterFixtures
    set requests to []
    set index to 1
    while index <= 5
        append("requests", ApiRequests.parse_request({name: "req " + to_text(index), url: "http://example.test/text"}, index).request)
        set index to index + 1
    end
    set report to ApiTesterFixtures.run_suite_options({name: "batches", requests: requests}, {concurrency: 2}, nothing)
    expect report.ok to be yes
    expect report.selected_requests to be 5
    expect report.batches to be 3
    expect report.batch_sizes to be [2, 2, 1]
    expect report.concurrency to be 2
    set planned to ApiRunner.schedule_batches(requests, 4)
    expect length(planned) to be 2
    expect length(planned[0]) to be 4
    expect length(planned[1]) to be 1
end
test "assertions: supports not matches in and not in operators"
    import ApiAssertions
    set response to {ok: yes, body: "{\"name\": \"alpha\", \"items\": [1, 2]}", error: nothing}
    expect ApiAssertions.run_assertion(response, {path: "json.name", operator: "not matches", value: "^b"}).passed to be yes
    expect ApiAssertions.run_assertion(response, {path: "json.name", operator: "does not match", value: "^a"}).passed to be no
    expect ApiAssertions.run_assertion(response, {path: "json.name", operator: "in", value: ["beta", "alpha"]}).passed to be yes
    expect ApiAssertions.run_assertion(response, {path: "json.name", operator: "one of", value: ["beta", "gamma"]}).passed to be no
    expect ApiAssertions.run_assertion(response, {path: "json.name", operator: "in", value: "alpha beta"}).passed to be yes
    expect ApiAssertions.run_assertion(response, {path: "json.name", operator: "not in", value: ["beta"]}).passed to be yes
    expect ApiAssertions.run_assertion(response, {path: "json.items[0]", operator: "in", value: [1, 2]}).passed to be yes
    expect ApiAssertions.run_assertion(response, {path: "json.items[0]", operator: "not in", value: [1, 3]}).passed to be no
    set bad_regex to ApiAssertions.run_assertion(response, {path: "json.name", operator: "not matches", value: "["})
    expect bad_regex.passed to be no
    expect contains(bad_regex.message, "invalid regular expression") to be yes
end
test "tester: parse_arguments understands history hardening flags"
    import ApiTester
    set parsed to ApiTester.parse_arguments(["suite.json", "--history", "h.jsonl", "--history-limit", "25", "--repair-history", "--fail-empty"])
    expect parsed.error is nothing to be yes
    expect parsed.history to be "h.jsonl"
    expect parsed.history_limit to be 25
    expect parsed.history_limit_set to be yes
    expect parsed.repair_history to be yes
    expect parsed.fail_empty to be yes
    set inline to ApiTester.parse_arguments(["suite.json", "--history=h.jsonl", "--history-limit=50", "--fail-on-empty"])
    expect inline.error is nothing to be yes
    expect inline.history_limit to be 50
    expect inline.fail_empty to be yes
    expect contains(ApiTester.parse_arguments(["suite.json", "--repair-history"]).error, "needs --history") to be yes
    expect contains(ApiTester.parse_arguments(["suite.json", "--history-limit", "10"]).error, "needs --history") to be yes
    expect contains(ApiTester.parse_arguments(["suite.json", "--history", "h", "--history-limit", "0"]).error, "history limit") to be yes
    expect contains(ApiTester.parse_arguments(["suite.json", "--history", "h", "--history-limit=abc"]).error, "history limit") to be yes
    set help to ApiTester.usage()
    expect contains(help, "--history-limit") to be yes
    expect contains(help, "--repair-history") to be yes
    expect contains(help, "--fail-empty") to be yes
    expect contains(help, "not matches") to be yes
end
test "tester: run_cli repairs history applies the limit and fails empty runs"
    import ApiTester
    import ApiState
    import ApiTesterFixtures
    set suite_path to "tests/.at_s3_cli_suite.json"
    set history_path to "tests/.at_s3_cli_history.jsonl"
    set lock_path to history_path + ".lock"
    for each item in [suite_path, history_path, history_path + ".bak", history_path + ".tmp", lock_path, lock_path + ".bak", lock_path + ".tmp"]
        if files.exists(item) then
            files.delete(item)
        end
    end
    files.write(suite_path, json.stringify({name: "slice3", requests: [{name: "good", url: "http://example.test/text", assertions: [{path: "body", operator: "contains", value: "hello"}]}]}))
    set old_entry to ApiState.history_entry({name: "slice3", requests: [{name: "good", ok: yes, passed: 1, failed: 0}], ok: yes}, 1)
    files.write(history_path, ApiState.encode_history_line(old_entry) + "\nbroken history line\n")
    set result to ApiTesterFixtures.run_cli_sample([suite_path, "--history", history_path, "--history-limit", "1", "--repair-history", "--format", "json"])
    expect result.error is nothing to be yes
    expect result.ok to be yes
    expect result.history_appended to be yes
    expect result.history_repaired > 0 to be yes
    set loaded to ApiState.load_history(history_path)
    expect loaded.ok to be yes
    expect loaded.valid to be 1
    expect loaded.invalid to be 0
    set empty to ApiTesterFixtures.run_cli_sample([suite_path, "--filter", "missing", "--fail-empty"])
    expect empty.ok to be no
    expect empty.report.empty to be yes
    expect contains(empty.text, "Result: FAIL") to be yes
    for each item in [suite_path, history_path, history_path + ".bak", history_path + ".tmp", lock_path, lock_path + ".bak", lock_path + ".tmp"]
        if files.exists(item) then
            files.delete(item)
        end
    end
end
test "tester: run_cli restores a corrupt baseline before comparing"
    import ApiTester
    import ApiState
    import ApiTesterFixtures
    set suite_path to "tests/.at_s3_restore_suite.json"
    set baseline_path to "tests/.at_s3_restore_baseline.json"
    for each item in [suite_path, baseline_path, baseline_path + ".bak", baseline_path + ".tmp"]
        if files.exists(item) then
            files.delete(item)
        end
    end
    files.write(suite_path, json.stringify({name: "restore-cli", requests: [{name: "good", url: "http://example.test/text", assertions: [{path: "body", operator: "contains", value: "hello"}]}]}))
    set report to {name: "restore-cli", requests: [{name: "good", request: {method: "GET", url: "http://example.test/text"}, ok: yes, passed: 1, failed: 0}], ok: yes}
    expect ApiState.save_baseline(baseline_path, report).ok to be yes
    expect ApiState.save_baseline(baseline_path, report).ok to be yes
    files.write(baseline_path, "{corrupt baseline")
    set result to ApiTesterFixtures.run_cli_sample([suite_path, "--baseline", baseline_path])
    expect result.error is nothing to be yes
    expect result.baseline_recovery.ok to be yes
    expect result.baseline_recovery.recovered to be yes
    expect result.baseline_recovery.restored to be yes
    expect result.comparison.ok to be yes
    expect result.comparison.unchanged to be 1
    expect ApiState.load_report(baseline_path).ok to be yes
    if files.exists(result.baseline_recovery.backup) then
        files.delete(result.baseline_recovery.backup)
    end
    for each item in [suite_path, baseline_path, baseline_path + ".bak", baseline_path + ".tmp"]
        if files.exists(item) then
            files.delete(item)
        end
    end
end
test "tester: parse_arguments validates history summary mode"
    import ApiTester
    set parsed to ApiTester.parse_arguments(["--history", "h.jsonl", "--history-summary"])
    expect parsed.error is nothing to be yes
    expect parsed.history_summary to be yes
    expect parsed.history to be "h.jsonl"
    set alias to ApiTester.parse_arguments(["--history=h.jsonl", "--history-report", "--format", "json"])
    expect alias.error is nothing to be yes
    expect alias.history_summary to be yes
    expect alias.format to be "json"
    expect contains(ApiTester.parse_arguments(["--history-summary"]).error, "needs --history") to be yes
    expect contains(ApiTester.parse_arguments(["suite.json", "--history", "h", "--history-summary"]).error, "without a suite") to be yes
    expect contains(ApiTester.usage(), "--history-summary") to be yes
end
test "tester: run_cli prints history summaries as text and JSON"
    import ApiTester
    import ApiState
    import ApiTesterFixtures
    set history_path to "tests/.at_s3_summary.jsonl"
    set lock_path to history_path + ".lock"
    for each item in [history_path, history_path + ".bak", history_path + ".tmp", lock_path, lock_path + ".bak", lock_path + ".tmp"]
        if files.exists(item) then
            files.delete(item)
        end
    end
    set first to ApiState.history_entry({name: "demo", requests: [{name: "alpha", ok: yes, passed: 1, failed: 0}], ok: yes}, 100)
    set second to ApiState.history_entry({name: "demo", requests: [{name: "alpha", ok: no, passed: 0, failed: 1}], ok: no}, 200)
    expect ApiState.append_history(history_path, first, 10).ok to be yes
    expect ApiState.append_history(history_path, second, 10).ok to be yes
    set text_result to ApiTesterFixtures.run_cli_sample(["--history", history_path, "--history-summary"])
    expect text_result.ok to be yes
    expect text_result.action to be "history"
    expect contains(text_result.text, "History: 2 runs") to be yes
    expect contains(text_result.text, "Flaky: alpha") to be yes
    expect text_result.history_summary.runs to be 2
    set json_result to ApiTesterFixtures.run_cli_sample(["--history", history_path, "--history-summary", "--format", "json"])
    expect json_result.ok to be yes
    expect contains(json_result.text, "\"runs\": 2") to be yes
    expect contains(json_result.text, "\"flaky\"") to be yes
    set missing_path to "tests/.at_s3_summary_missing.jsonl"
    if files.exists(missing_path) then
        files.delete(missing_path)
    end
    set empty_result to ApiTesterFixtures.run_cli_sample(["--history", missing_path, "--history-summary"])
    expect empty_result.ok to be yes
    expect empty_result.history_summary.runs to be 0
    expect contains(empty_result.text, "History: 0 runs") to be yes
    for each item in [history_path, history_path + ".bak", history_path + ".tmp", lock_path, lock_path + ".bak", lock_path + ".tmp", missing_path]
        if files.exists(item) then
            files.delete(item)
        end
    end
end
