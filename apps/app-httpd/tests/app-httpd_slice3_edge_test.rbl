// app-httpd Slice 3 edge-case hardening tests.
//
// These deterministic tests exercise the public hardening surface that the
// main slice tests do not touch directly: configuration introspection, demo
// handlers, malformed caller records, target traversal spellings, response
// status normalization, disabled/empty journals, scheduler queue bounds,
// connection-state corruption and backup recovery, CLI validation, and range
// parsing boundaries. Every temporary file lives under tests/ and is removed
// again so the suite is repeatable.

test "slice3 edge config snapshot and demo handlers are introspectable"
    import AppHttpd
    set e1_cfg to AppHttpd.config_snapshot(0)
    expect e1_cfg.name to be "app-httpd"
    expect e1_cfg.version to be "0.1.0"
    expect e1_cfg.access_log.format to be "json"
    expect e1_cfg.access_log.limit_bytes to be 1048576
    expect e1_cfg.access_log.backups to be 2
    expect e1_cfg.access_log.max_line to be 8192
    expect e1_cfg.connection.max_requests to be 100
    expect e1_cfg.connection.idle_timeout to be 75
    expect e1_cfg.connection.request_timeout to be 30
    expect e1_cfg.scheduler.max_concurrency to be 4
    expect e1_cfg.scheduler.max_queue to be 1024
    expect e1_cfg.scheduler.max_attempts to be 2
    expect e1_cfg.breaker.threshold to be 5
    expect e1_cfg.breaker.reset_seconds to be 30
    expect e1_cfg.recovery.max_attempts to be 2
    set e1_round to json.parse(json.stringify(e1_cfg))
    expect e1_round.name to be "app-httpd"
    expect e1_round.scheduler.max_concurrency to be 4
    set e1_index to AppHttpd.handler_index({}, [])
    expect e1_index.status to be 200
    expect contains(e1_index.body, "app-httpd") to be yes
    set e1_health to AppHttpd.handle_request(AppHttpd.demo_router(0), AppHttpd.parse_request("GET /health HTTP/1.1\r\nHost: x\r\n\r\n").request, nothing)
    expect e1_health.status to be 200
    expect json.parse(e1_health.body).ok to be yes
    set e1_hello to AppHttpd.handle_request(AppHttpd.demo_router(0), AppHttpd.parse_request("GET /hello/Ada?name=Grace HTTP/1.1\r\nHost: x\r\n\r\n").request, nothing)
    expect e1_hello.status to be 200
    expect json.parse(e1_hello.body).message to be "Hello, Grace!"
    set e1_echo to AppHttpd.handle_request(AppHttpd.demo_router(0), AppHttpd.parse_request("POST /echo HTTP/1.1\r\nHost: x\r\nContent-Length: 8\r\n\r\n{\"ok\":1}").request, nothing)
    expect e1_echo.status to be 200
    expect json.parse(e1_echo.body).received.ok to be 1
end

test "slice3 edge header and query helpers tolerate malformed records"
    import AppHttpd
    set e2_mixed to [{name: "Host", value: "example.test"}, 42, {value: "nameless"}]
    expect AppHttpd.header_get(e2_mixed, "host") to be "example.test"
    expect AppHttpd.header_get([42, {value: "x"}], "host") to be nothing
    expect AppHttpd.header_get(nothing, "host") to be nothing
    set e2_set to AppHttpd.header_set(e2_mixed, "host", "override.test")
    expect length(e2_set) to be 3
    expect AppHttpd.header_get(e2_set, "host") to be "override.test"
    set e2_remove to AppHttpd.header_remove(e2_mixed, "host")
    expect length(e2_remove) to be 2
    expect AppHttpd.header_get(e2_remove, "host") to be nothing
    expect length(AppHttpd.header_remove([42], "host")) to be 1
    expect AppHttpd.query_value([{name: "x", value: "1"}, 9], "x") to be "1"
    expect AppHttpd.query_value([9, {value: "y"}], "x") to be nothing
    expect AppHttpd.query_value(nothing, "x") to be nothing
    expect AppHttpd.idempotent_method("get") to be yes
    expect AppHttpd.idempotent_method("HEAD") to be yes
    expect AppHttpd.idempotent_method("PUT") to be yes
    expect AppHttpd.idempotent_method("DELETE") to be yes
    expect AppHttpd.idempotent_method("OPTIONS") to be yes
    expect AppHttpd.idempotent_method("TRACE") to be yes
    expect AppHttpd.idempotent_method("POST") to be no
    expect AppHttpd.idempotent_method("PATCH") to be no
end

test "slice3 edge target traversal is detected in encoded and escaped forms"
    import AppHttpd
    expect AppHttpd.target_has_parent("/a/../b") to be yes
    expect AppHttpd.target_has_parent("/a/%2e%2e/b") to be yes
    expect AppHttpd.target_has_parent("/a/%2E%2E/b") to be yes
    expect AppHttpd.target_has_parent("/a/..b/c") to be no
    expect AppHttpd.target_has_parent("/a\\..\\b") to be yes
    expect AppHttpd.target_has_parent("/a/b/c") to be no
    set e3_req to AppHttpd.parse_request("GET /%2e%2e/outside/secret.txt HTTP/1.1\r\nHost: x\r\n\r\n").request
    expect AppHttpd.handle_request(AppHttpd.demo_router(0), e3_req, "tests/fixtures/public").status to be 403
    set e3_bs to AppHttpd.parse_request("GET /..%5coutside%5csecret.txt HTTP/1.1\r\nHost: x\r\n\r\n").request
    expect AppHttpd.handle_request(AppHttpd.demo_router(0), e3_bs, "tests/fixtures/public").status to be 403
end

test "slice3 edge response serialization normalizes status and drops malformed headers"
    import AppHttpd
    set e4_float to AppHttpd.serialize_response({status: 200.9, headers: [42, {name: "X-Keep", value: "yes"}], body: "hi"}, "GET")
    expect contains(e4_float, "HTTP/1.1 200 OK\r\n") to be yes
    expect contains(e4_float, "X-Keep: yes") to be yes
    expect contains(e4_float, "Content-Length: 2") to be yes
    set e4_low to AppHttpd.serialize_response({status: 42, headers: [], body: "x"}, "GET")
    expect contains(e4_low, "HTTP/1.1 500 Internal Server Error") to be yes
    set e4_high to AppHttpd.serialize_response({status: 1000, headers: [], body: "x"}, "GET")
    expect contains(e4_high, "HTTP/1.1 500 Internal Server Error") to be yes
    set e4_missing to AppHttpd.serialize_response({headers: [], body: "x"}, "GET")
    expect contains(e4_missing, "HTTP/1.1 200 OK") to be yes
end

test "slice3 edge disabled and empty access journals report clean state"
    import AppHttpd
    set e5_log to AppHttpd.new_access_log({path: "   ", format: "bogus"})
    expect e5_log.enabled to be no
    expect e5_log.format to be "json"
    set e5_entry to AppHttpd.access_log_record({method: "GET", target: "/", version: "HTTP/1.1", headers: []}, {status: 200, body: "ok"}, {clock: 5})
    set e5_appended to AppHttpd.access_log_append(e5_log, e5_entry)
    expect e5_appended.ok to be yes
    expect e5_appended.log.lines to be 1
    set e5_stats to AppHttpd.access_log_stats(e5_appended.log)
    expect e5_stats.lines to be 1
    expect e5_stats.enabled to be no
    expect e5_stats.format to be "json"
    set e5_missing to "tests/.httpd_edge_missing.log"
    if files.exists(e5_missing) then
        files.delete(e5_missing)
    end
    set e5_loaded to AppHttpd.access_log_load(e5_missing, {format: "json"})
    expect e5_loaded.ok to be yes
    expect e5_loaded.log.loaded to be yes
    expect e5_loaded.log.lines to be 0
    expect e5_loaded.log.recovered to be no
    expect AppHttpd.access_log_verify(e5_missing, {format: "json"}).ok to be no
    expect AppHttpd.access_log_repair(e5_missing, {format: "json"}).ok to be no
end

test "slice3 edge scheduler enforces its queue bound and reports stats"
    import AppHttpd
    set e6_scheduler to AppHttpd.new_scheduler({max_concurrency: 2, max_queue: 1, max_attempts: 1})
    set e6_raw to "GET /health HTTP/1.1\r\nHost: x\r\n\r\n"
    set e6_first to AppHttpd.scheduler_submit(e6_scheduler, e6_raw, {})
    expect e6_first.ok to be yes
    expect e6_first.accepted to be 1
    expect e6_first.rejected to be 0
    set e6_second to AppHttpd.scheduler_submit(e6_first.scheduler, e6_raw, {})
    expect e6_second.accepted to be 0
    expect e6_second.rejected to be 1
    set e6_stats to AppHttpd.scheduler_stats(e6_second.scheduler)
    expect e6_stats.queued to be 1
    expect e6_stats.rejected to be 1
    expect e6_stats.submitted to be 1
    expect e6_stats.concurrency to be 2
    set e6_drained to AppHttpd.scheduler_drain(e6_second.scheduler, AppHttpd.demo_router(0), nothing)
    expect length(e6_drained.completed) to be 1
    expect AppHttpd.scheduler_stats(e6_drained.scheduler).queued to be 0
end

test "slice3 edge connection state rejects tampering and restores a backup"
    import AppHttpd
    set e7_path to "tests/.httpd_edge_state.json"
    if files.exists(e7_path) then
        files.delete(e7_path)
    end
    if files.exists(e7_path + ".bak") then
        files.delete(e7_path + ".bak")
    end
    set e7_conn to AppHttpd.new_connection({clock: 5, max_requests: 7})
    set e7_conn.requests to 3
    set e7_conn.buffer to "GET /partial"
    set e7_save to AppHttpd.save_connection_state(e7_path, e7_conn)
    expect e7_save.ok to be yes
    expect AppHttpd.verify_connection_state(e7_path).ok to be yes
    set e7_second to AppHttpd.save_connection_state(e7_path, e7_conn)
    expect e7_second.ok to be yes
    expect files.exists(e7_path + ".bak") to be yes
    set e7_envelope to AppHttpd.connection_state_envelope(e7_conn)
    set e7_envelope.checksum to "deadbeef"
    files.write(e7_path, json.stringify(e7_envelope) + "\n")
    expect AppHttpd.verify_connection_state(e7_path).ok to be no
    set e7_recovered to AppHttpd.load_connection_state(e7_path)
    expect e7_recovered.ok to be yes
    expect e7_recovered.recovered to be yes
    expect e7_recovered.connection.requests to be 3
    expect e7_recovered.connection.buffer to be "GET /partial"
    set e7_wrong_version to AppHttpd.connection_state_envelope(e7_conn)
    set e7_wrong_version.version to 999
    set e7_parse to AppHttpd.parse_connection_state(json.stringify(e7_wrong_version))
    expect e7_parse.ok to be no
    if files.exists(e7_path) then
        files.delete(e7_path)
    end
    if files.exists(e7_path + ".bak") then
        files.delete(e7_path + ".bak")
    end
end

test "slice3 edge CLI validation rejects missing bad and conflicting options"
    import AppHttpd
    expect AppHttpd.run_command([]).ok to be yes
    expect contains(AppHttpd.run_command(["--help"]).output, "Usage:") to be yes
    expect AppHttpd.run_command(["--version"]).output to be "app-httpd 0.1.0"
    set e8_config to AppHttpd.run_command(["--print-config"])
    expect e8_config.ok to be yes
    expect json.parse(e8_config.output).name to be "app-httpd"
    expect json.parse(e8_config.output).scheduler.max_concurrency to be 4
    expect AppHttpd.run_command(["--nope"]).ok to be no
    expect AppHttpd.run_command(["--request"]).ok to be no
    expect AppHttpd.run_command(["--request", "tests/fixtures/request.txt", "--log-format", "xml"]).ok to be no
    expect AppHttpd.run_command(["--request", "tests/fixtures/request.txt", "--log-limit", "-1"]).ok to be no
    expect AppHttpd.run_command(["--request", "tests/fixtures/request.txt", "--log-backups", "-1"]).ok to be no
    expect AppHttpd.run_command(["--request", "tests/fixtures/request.txt", "--log-max-line", "0"]).ok to be no
    expect AppHttpd.run_command(["--request", "tests/fixtures/request.txt", "--recovery", "0"]).ok to be no
    expect AppHttpd.run_command(["--request", "tests/fixtures/request.txt", "--max-connections", "0"]).ok to be no
    expect AppHttpd.run_command(["--log-verify"]).ok to be no
    expect AppHttpd.run_command(["--log-verify", "tests/.httpd_edge_missing.log"]).ok to be no
    expect AppHttpd.run_command(["--log-repair", "tests/.httpd_edge_missing.log"]).ok to be no
    expect AppHttpd.run_command(["--log-verify", "tests/.httpd_edge_missing.log", "--log-format", "csv"]).ok to be no
    expect AppHttpd.run_command(["serve", "--idle-timeout", "5"]).ok to be no
    expect AppHttpd.run_command(["serve", "--max-connections", "0"]).ok to be no
    expect AppHttpd.run_command(["serve", "--log-format", "csv"]).ok to be no
    expect AppHttpd.run_command(["--request", "tests/fixtures/missing.txt"]).ok to be no
end

test "slice3 edge range parsing treats malformed and unsatisfiable ranges safely"
    import AppHttpd
    set e9_reversed to AppHttpd.parse_ranges("bytes=3-1", 10)
    expect e9_reversed.ok to be yes
    expect e9_reversed.unsatisfiable to be yes
    expect length(e9_reversed.ranges) to be 0
    set e9_zero_suffix to AppHttpd.parse_ranges("bytes=-0", 10)
    expect e9_zero_suffix.unsatisfiable to be yes
    set e9_past_end to AppHttpd.parse_ranges("bytes=10-", 10)
    expect e9_past_end.unsatisfiable to be yes
    set e9_empty to AppHttpd.parse_ranges("bytes=", 10)
    expect e9_empty.ok to be no
    set e9_wrong_unit to AppHttpd.parse_ranges("items=0-1", 10)
    expect e9_wrong_unit.ok to be no
    set e9_garbage to AppHttpd.parse_ranges("bytes=a-b", 10)
    expect e9_garbage.ok to be no
    set e9_multi to AppHttpd.parse_ranges("bytes=0-4, 6-9", 10)
    expect e9_multi.ok to be yes
    expect length(e9_multi.ranges) to be 2
    expect e9_multi.ranges[0].start to be 0
    expect e9_multi.ranges[0].finish to be 4
    expect e9_multi.ranges[1].start to be 6
    expect e9_multi.ranges[1].finish to be 9
    set e9_clamped to AppHttpd.parse_ranges("bytes=5-999", 10)
    expect e9_clamped.ok to be yes
    expect e9_clamped.ranges[0].finish to be 9
    set e9_suffix to AppHttpd.parse_ranges("bytes=-3", 10)
    expect e9_suffix.ranges[0].start to be 7
    expect e9_suffix.ranges[0].finish to be 9
end

test "slice3 edge recovery and option records tolerate bad types"
    import AppHttpd
    set e10_bad to AppHttpd.process_request_recovering("not-a-request\r\n\r\n", AppHttpd.demo_router(0), nothing, {max_attempts: 3})
    expect e10_bad.ok to be no
    expect e10_bad.attempts to be 1
    expect e10_bad.response.status to be 400
    set e10_partial to AppHttpd.process_request_recovering("GET /health HTTP/1.1\r\nHost: x\r\n", AppHttpd.demo_router(0), nothing, {max_attempts: 3})
    expect e10_partial.need_more to be yes
    expect e10_partial.attempts to be 1
    set e10_nontext to AppHttpd.process_request_recovering(42, AppHttpd.demo_router(0), nothing, {})
    expect e10_nontext.ok to be no
    expect e10_nontext.attempts to be 1
    set e10_conn to AppHttpd.new_connection({max_requests: "x", idle_timeout: nothing, request_timeout: "y", max_header_bytes: -5, max_body_bytes: "z", clock: nothing})
    expect e10_conn.max_requests to be 100
    expect e10_conn.idle_timeout to be 75
    expect e10_conn.request_timeout to be 30
    expect e10_conn.max_header_bytes to be 65536
    expect e10_conn.max_body_bytes to be 1048576
    expect e10_conn.clock to be 0
    set e10_log to AppHttpd.new_access_log({path: 42, limit_bytes: "x", backups: nothing, max_line: -1, max_memory: "y", format: 9})
    expect e10_log.enabled to be no
    expect e10_log.format to be "json"
    expect e10_log.limit_bytes to be 1048576
    expect e10_log.backups to be 2
    expect e10_log.max_line to be 8192
    expect e10_log.max_memory to be 512
    set e10_scheduler to AppHttpd.new_scheduler({max_concurrency: "x", max_queue: nothing, max_attempts: -1, clock: "z"})
    expect e10_scheduler.max_concurrency to be 4
    expect e10_scheduler.max_queue to be 1024
    expect e10_scheduler.max_attempts to be 2
    expect e10_scheduler.clock to be 0
    set e10_breaker to AppHttpd.new_breaker({threshold: "x", reset_seconds: nothing, clock: "z"})
    expect e10_breaker.threshold to be 5
    expect e10_breaker.reset_seconds to be 30
    expect e10_breaker.clock to be 0
    set e10_allowed to AppHttpd.breaker_allow(e10_breaker, "now")
    expect e10_allowed.allowed to be yes
    set e10_recorded to AppHttpd.breaker_record(e10_breaker, no, nothing)
    expect e10_recorded.failures to be 1
    expect e10_recorded.state to be "closed"
end
