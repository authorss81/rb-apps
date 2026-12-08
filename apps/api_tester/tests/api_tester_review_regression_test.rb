test "requests: suite files and direct request lists are bounded"
    import ApiRequests
    set big_path to "tests/.at_review_big_suite.json"
    if files.exists(big_path) then
        files.delete(big_path)
    end
    set chunks to []
    set chunk_index to 0
    while chunk_index < 10
        append("chunks", text.pad("", 1000000, "x"))
        set chunk_index to chunk_index + 1
    end
    files.write(big_path, join(chunks, ""))
    set big to ApiRequests.load_suite(big_path)
    expect big.ok to be no
    expect contains(big.error, "too large") to be yes
    files.delete(big_path)
    set huge to []
    while length(huge) < 100001
        append("huge", "http://example.test/x")
    end
    set capped to ApiRequests.parse_suite(huge)
    expect capped.ok to be no
    expect contains(capped.error, "too many requests") to be yes
end
test "requests: retries and retry delays cannot overflow"
    import ApiRequests
    set over to ApiRequests.parse_request({url: "http://example.test/x", retries: "999999999999999999999999", retry_delay: "999999999999999999999999"}, 1)
    expect over.ok to be yes
    expect over.request.retries to be 10
    expect over.request.retry_delay to be 60
    set clamped to ApiRequests.parse_request({url: "http://example.test/x", retries: 999, retry_delay: 999}, 1)
    expect clamped.ok to be yes
    expect clamped.request.retries to be 10
    expect clamped.request.retry_delay to be 60
end
test "requests: URL validation rejects C1 and line separator code points"
    import ApiRequests
    for each bad in ["http://example.test/\u0085", "http://example.test/\u2028", "http://example.test/\u2029", "http://example.test/\u0001"]
        set parsed to ApiRequests.parse_request({url: bad}, 1)
        expect parsed.ok to be no
        expect contains(parsed.error, "control") to be yes
    end
end
test "state: URLs are redacted consistently in reports and history"
    import ApiState
    import ApiFormat
    import ApiTesterFixtures
    set redacted to ApiState.redact_url("https://alice:topsecret@example.test:8443/path?token=topsecret&keep=1#frag")
    expect redacted to be "https://example.test:8443/path?token=REDACTED&keep=REDACTED"
    set report to {name: "demo", requests: [{name: "GET https://alice:topsecret@example.test/p?token=topsecret#f", request: {url: "https://alice:topsecret@example.test/p?token=topsecret#f"}}], ok: yes}
    set safe to ApiState.redact_report(report)
    expect contains(safe.requests[0].request.url, "topsecret") to be no
    expect contains(safe.requests[0].name, "topsecret") to be no
    expect contains(safe.requests[0].request.url, "REDACTED") to be yes
    set suite_path to "tests/.at_review_redact_suite.json"
    set history_path to "tests/.at_review_redact_history.jsonl"
    for each item in [suite_path, history_path, history_path + ".bak", history_path + ".lock", history_path + ".lock.bak", history_path + ".tmp", history_path + ".lock.tmp"]
        if files.exists(item) then
            files.delete(item)
        end
    end
    files.write(suite_path, json.stringify({name: "secret", requests: [{name: "secret", method: "GET", url: "http://alice:topsecret@example.test/text?token=topsecret#frag", body: nothing, assertions: []}]}))
    set result to ApiTesterFixtures.run_cli_sample([suite_path, "--redact-urls", "--history", history_path, "--format", "json"])
    expect result.ok to be yes
    expect contains(result.text, "topsecret") to be no
    expect contains(result.text, "REDACTED") to be yes
    set history_text to files.read(history_path)
    expect contains(history_text, "topsecret") to be no
    expect contains(history_text, "REDACTED") to be yes
    for each item in [suite_path, history_path, history_path + ".bak", history_path + ".lock", history_path + ".lock.bak", history_path + ".tmp", history_path + ".lock.tmp"]
        if files.exists(item) then
            files.delete(item)
        end
    end
end
test "state: history append keeps projected bytes under the state cap"
    import ApiState
    set path to "tests/.at_review_history_cap.jsonl"
    for each item in [path, path + ".bak", path + ".lock", path + ".lock.bak", path + ".tmp", path + ".lock.tmp"]
        if files.exists(item) then
            files.delete(item)
        end
    end
    set lines to []
    set index to 0
    while index < 140
        set entry to {version: 1, epoch: index, name: "big", ok: yes, requests: [], blob: text.pad("", 60000, "x")}
        append("lines", ApiState.encode_history_line(entry))
        set index to index + 1
    end
    files.write(path, join(lines, "\n") + "\n")
    expect length(bytes.from_text(files.read(path))) > 8388608 to be yes
    set appended to ApiState.append_history(path, ApiState.history_entry({name: "small", requests: [], ok: yes}, 9999), 0)
    expect appended.ok to be yes
    expect appended.recovered to be yes
    expect length(bytes.from_text(files.read(path))) <= 8388608 to be yes
    set loaded to ApiState.load_history(path)
    expect loaded.ok to be yes
    expect loaded.valid > 0 to be yes
    for each item in [path, path + ".bak", path + ".lock", path + ".lock.bak", path + ".tmp", path + ".lock.tmp"]
        if files.exists(item) then
            files.delete(item)
        end
    end
end
test "state: history append trims over-limit line counts"
    import ApiState
    set path to "tests/.at_review_history_lines.jsonl"
    for each item in [path, path + ".bak", path + ".lock", path + ".lock.bak", path + ".tmp", path + ".lock.tmp"]
        if files.exists(item) then
            files.delete(item)
        end
    end
    set lines to []
    set index to 0
    while index < 10001
        append("lines", ApiState.encode_history_line({version: 1, epoch: index, name: "e", requests: []}))
        set index to index + 1
    end
    files.write(path, join(lines, "\n") + "\n")
    set appended to ApiState.append_history(path, ApiState.history_entry({name: "new", requests: [], ok: yes}, 20000), 5)
    expect appended.ok to be yes
    expect appended.count to be 5
    set loaded to ApiState.load_history(path)
    expect loaded.ok to be yes
    expect loaded.valid to be 5
    for each item in [path, path + ".bak", path + ".lock", path + ".lock.bak", path + ".tmp", path + ".lock.tmp"]
        if files.exists(item) then
            files.delete(item)
        end
    end
end
test "format: control characters are sanitized in every report format"
    import ApiFormat
    set report to {name: "demo\u0000", requests: [{name: "bad\u001b", request: {method: "GET", url: "http://example.test/x"}, response: {ok: yes, body: "hello\u0000\u001b\u0085"}, assertions: [{path: "body", operator: "equals", expected: "x\u0000", passed: no, message: "bad\u001b"}], passed: 0, failed: 1, ok: no}], total_requests: 1, passed_requests: 0, failed_requests: 1, total_assertions: 1, passed_assertions: 0, failed_assertions: 1, ok: no}
    for each rendered in [ApiFormat.format_report(report), ApiFormat.format_tap(report), ApiFormat.format_junit(report)]
        expect contains(rendered, "\u0000") to be no
        expect contains(rendered, "\u001b") to be no
        expect contains(rendered, "\u0085") to be no
    end
end
test "assertions: record keys win over length and size aliases"
    import ApiAssertions
    set response to {ok: yes, body: "{\"length\": \"actual\", \"size\": 7, \"Name\": \"upper\", \"name\": \"lower\"}", error: nothing}
    expect ApiAssertions.resolve(response, "json.length").value to be "actual"
    expect ApiAssertions.resolve(response, "json.size").value to be 7
    expect ApiAssertions.resolve(response, "json.name").value to be "lower"
    expect ApiAssertions.resolve(response, "json.Name").value to be "upper"
    expect ApiAssertions.resolve(response, "json.NAME").ok to be no
end
test "requests: suite prefilter metadata is honoured by the runner"
    import ApiRequests
    import ApiTesterFixtures
    set raw to {name: "prefiltered", requests: [{name: "alpha", url: "http://example.test/text", tags: ["smoke"]}, {name: "beta", url: "http://example.test/json", tags: ["deep"]}, {name: "gamma", url: "http://example.test/post", tags: ["smoke"]}]}
    set limited to ApiRequests.parse_suite_limited(raw, 1, "", "smoke", yes)
    expect limited.ok to be yes
    expect length(limited.suite.requests) to be 1
    expect limited.suite.filtered_out to be 1
    expect limited.suite.limited_out to be 1
    set report to ApiTesterFixtures.run_suite_options(limited.suite, {dry_run: yes}, nothing)
    expect report.ok to be yes
    expect report.filtered_out to be 2
    expect report.total_requests to be 1
end
