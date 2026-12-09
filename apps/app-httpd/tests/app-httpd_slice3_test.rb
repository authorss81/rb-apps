// app-httpd Slice 3 hardening tests.
//
// These deterministic tests cover the durable access journal, persisted
// connection sessions, cooperative request scheduling, circuit breaking, and
// the extended CLI. Every temporary file is created below tests/ and removed
// again, so the suite is safe to run repeatedly.

test "slice3 access log records render json common and combined formats"
    import AppHttpd
    set s3a_request to AppHttpd.parse_request("GET /health HTTP/1.1\r\nHost: example.test\r\nUser-Agent: probe\r\n\r\n").request
    set s3a_response to AppHttpd.handle_request(AppHttpd.demo_router(0), s3a_request, nothing)
    set s3a_entry to AppHttpd.access_log_record(s3a_request, s3a_response, {clock: 7, remote: "192.0.2.1", duration_ms: 12})
    expect s3a_entry.method to be "GET"
    expect s3a_entry.target to be "/health"
    expect s3a_entry.status to be 200
    expect s3a_entry.bytes to be AppHttpd.byte_length(s3a_response.body)
    expect s3a_entry.host to be "example.test"
    expect s3a_entry.user_agent to be "probe"
    expect s3a_entry.duration_ms to be 12
    set s3a_json to AppHttpd.access_log_line(s3a_entry, "json")
    expect json.parse(s3a_json).target to be "/health"
    set s3a_common to AppHttpd.access_log_line(s3a_entry, "common")
    expect contains(s3a_common, "192.0.2.1 - - [") to be yes
    expect contains(s3a_common, "\"GET /health HTTP/1.1\" 200") to be yes
    set s3a_combined to AppHttpd.access_log_line(s3a_entry, "combined")
    expect contains(s3a_combined, "\"-\" \"probe\"") to be yes
    set s3a_unsafe to {version: 1, ts: 0, method: "GET", target: "/a\r\nInjected: yes", http_version: "HTTP/1.1", status: 200, bytes: 1, remote: "x", referer: "a\"b", user_agent: "u\r\nv"}
    set s3a_safe to AppHttpd.access_log_line(s3a_unsafe, "combined")
    expect contains(s3a_safe, "\r") to be no
    expect contains(s3a_safe, "\n") to be no
    expect contains(s3a_safe, "Injected: yes") to be yes
    expect contains(s3a_safe, "a'b") to be yes
end

test "slice3 access log appends loads rotates and verifies durable entries"
    import AppHttpd
    set s3b_path to "tests/.httpd_slice3_append.log"
    for each s3b_suffix in ["", ".1", ".2", ".bak"]
        if files.exists(s3b_path + s3b_suffix) then
            files.delete(s3b_path + s3b_suffix)
        end
    end
    set s3b_request to AppHttpd.parse_request("GET /health HTTP/1.1\r\nHost: x\r\n\r\n").request
    set s3b_response to AppHttpd.handle_request(AppHttpd.demo_router(0), s3b_request, nothing)
    set s3b_entry to AppHttpd.access_log_record(s3b_request, s3b_response, {clock: 1})
    set s3b_log to AppHttpd.new_access_log({path: s3b_path, format: "json", limit_bytes: 240, backups: 1})
    set s3b_first to AppHttpd.access_log_append(s3b_log, s3b_entry)
    expect s3b_first.ok to be yes
    expect files.exists(s3b_path) to be yes
    set s3b_second to AppHttpd.access_log_append(s3b_first.log, s3b_entry)
    set s3b_third to AppHttpd.access_log_append(s3b_second.log, s3b_entry)
    set s3b_fourth to AppHttpd.access_log_append(s3b_third.log, s3b_entry)
    expect s3b_fourth.ok to be yes
    expect s3b_fourth.log.rotations > 0 to be yes
    expect files.exists(s3b_path + ".1") to be yes
    set s3b_loaded to AppHttpd.access_log_load(s3b_path, {format: "json"})
    expect s3b_loaded.ok to be yes
    expect s3b_loaded.log.loaded to be yes
    expect s3b_loaded.log.lines > 0 to be yes
    expect length(s3b_loaded.log.entries) > 0 to be yes
    set s3b_verified to AppHttpd.access_log_verify(s3b_path, {format: "json"})
    expect s3b_verified.ok to be yes
    expect s3b_verified.invalid to be 0
    expect s3b_verified.total to be s3b_loaded.log.lines
    set s3b_stats to AppHttpd.access_log_stats(s3b_loaded.log)
    expect s3b_stats.path to be s3b_path
    expect s3b_stats.enabled to be yes
    for each s3b_suffix in ["", ".1", ".2", ".bak"]
        if files.exists(s3b_path + s3b_suffix) then
            files.delete(s3b_path + s3b_suffix)
        end
    end
end

test "slice3 access log repair drops corrupt lines and preserves a backup"
    import AppHttpd
    set s3c_path to "tests/.httpd_slice3_repair.log"
    for each s3c_suffix in ["", ".1", ".bak"]
        if files.exists(s3c_path + s3c_suffix) then
            files.delete(s3c_path + s3c_suffix)
        end
    end
    set s3c_valid_one to AppHttpd.access_log_line({version: 1, ts: 1, method: "GET", target: "/a", http_version: "HTTP/1.1", status: 200, bytes: 1}, "json")
    set s3c_valid_two to AppHttpd.access_log_line({version: 1, ts: 2, method: "GET", target: "/b", http_version: "HTTP/1.1", status: 200, bytes: 2}, "json")
    files.write(s3c_path, s3c_valid_one + "\nnot-json\n" + s3c_valid_two + "\n")
    set s3c_verify_before to AppHttpd.access_log_verify(s3c_path, {format: "json"})
    expect s3c_verify_before.ok to be no
    expect s3c_verify_before.valid to be 2
    expect s3c_verify_before.invalid to be 1
    set s3c_repair to AppHttpd.access_log_repair(s3c_path, {format: "json"})
    expect s3c_repair.ok to be yes
    expect s3c_repair.valid to be 2
    expect s3c_repair.dropped to be 1
    expect files.exists(s3c_path + ".bak") to be yes
    set s3c_verify_after to AppHttpd.access_log_verify(s3c_path, {format: "json"})
    expect s3c_verify_after.ok to be yes
    expect s3c_verify_after.valid to be 2
    expect s3c_verify_after.invalid to be 0
    for each s3c_suffix in ["", ".1", ".bak"]
        if files.exists(s3c_path + s3c_suffix) then
            files.delete(s3c_path + s3c_suffix)
        end
    end
end

test "slice3 access log recovers a missing primary from its rotated copy"
    import AppHttpd
    set s3d_path to "tests/.httpd_slice3_recover.log"
    for each s3d_suffix in ["", ".1", ".bak"]
        if files.exists(s3d_path + s3d_suffix) then
            files.delete(s3d_path + s3d_suffix)
        end
    end
    set s3d_line to AppHttpd.access_log_line({version: 1, ts: 3, method: "GET", target: "/recovered", http_version: "HTTP/1.1", status: 200, bytes: 1}, "json")
    files.write(s3d_path + ".1", s3d_line + "\n")
    set s3d_loaded to AppHttpd.access_log_load(s3d_path, {format: "json"})
    expect s3d_loaded.ok to be yes
    expect s3d_loaded.recovered to be yes
    expect s3d_loaded.log.recovered to be yes
    expect files.exists(s3d_path) to be yes
    expect contains(files.read(s3d_path), "/recovered") to be yes
    for each s3d_suffix in ["", ".1", ".bak"]
        if files.exists(s3d_path + s3d_suffix) then
            files.delete(s3d_path + s3d_suffix)
        end
    end
end

test "slice3 access log rejects overlong lines without writing"
    import AppHttpd
    set s3e_path to "tests/.httpd_slice3_overlong.log"
    if files.exists(s3e_path) then
        files.delete(s3e_path)
    end
    set s3e_log to AppHttpd.new_access_log({path: s3e_path, format: "json", max_line: 16})
    set s3e_entry to {version: 1, ts: 1, method: "GET", target: "/a-very-long-target", http_version: "HTTP/1.1", status: 200, bytes: 1}
    set s3e_result to AppHttpd.access_log_append(s3e_log, s3e_entry)
    expect s3e_result.ok to be no
    expect contains(s3e_result.message, "max_line") to be yes
    expect files.exists(s3e_path) to be no
    expect s3e_result.log.dropped to be 1
    if files.exists(s3e_path) then
        files.delete(s3e_path)
    end
end

test "slice3 connection state round-trips checksums and recovers a backup"
    import AppHttpd
    set s3f_path to "tests/.httpd_slice3_state.json"
    for each s3f_suffix in ["", ".bak"]
        if files.exists(s3f_path + s3f_suffix) then
            files.delete(s3f_path + s3f_suffix)
        end
    end
    set s3f_router to AppHttpd.demo_router(0)
    set s3f_conn to AppHttpd.new_connection({max_requests: 9, clock: 40})
    set s3f_fed to AppHttpd.connection_feed(s3f_conn, "GET /health HTTP/1.1\r\nHost: x\r\n", s3f_router, nothing)
    set s3f_first_conn to s3f_fed.connection
    set s3f_first_save to AppHttpd.save_connection_state(s3f_path, s3f_first_conn)
    expect s3f_first_save.ok to be yes
    expect AppHttpd.verify_connection_state(s3f_path).valid to be yes
    set s3f_second_conn to AppHttpd.new_connection({max_requests: 9, clock: 50})
    set s3f_second_conn.buffer to "GET /health HTTP/1.1\r\nHost: x\r\n\r\n"
    set s3f_second_conn.requests to 3
    set s3f_second_save to AppHttpd.save_connection_state(s3f_path, s3f_second_conn)
    expect s3f_second_save.ok to be yes
    expect files.exists(s3f_path + ".bak") to be yes
    set s3f_loaded to AppHttpd.load_connection_state(s3f_path)
    expect s3f_loaded.ok to be yes
    expect s3f_loaded.recovered to be no
    expect s3f_loaded.connection.requests to be 3
    expect contains(s3f_loaded.connection.buffer, "GET /health") to be yes
    files.write(s3f_path, "{\"version\":1,\"checksum\":\"deadbeef\",\"payload\":\"{}\"}\n")
    set s3f_recovered to AppHttpd.load_connection_state(s3f_path)
    expect s3f_recovered.ok to be yes
    expect s3f_recovered.recovered to be yes
    expect s3f_recovered.connection.requests to be 0
    set s3f_preserve to AppHttpd.save_connection_state(s3f_path, s3f_recovered.connection)
    expect s3f_preserve.ok to be yes
    files.write(s3f_path, "corrupt primary after recovery\n")
    set s3f_after_corrupt to AppHttpd.load_connection_state(s3f_path)
    expect s3f_after_corrupt.ok to be yes
    expect s3f_after_corrupt.recovered to be yes
    expect s3f_after_corrupt.connection.requests to be 0
    set s3f_snapshot to AppHttpd.connection_snapshot(s3f_second_conn)
    expect s3f_snapshot.version to be 1
    set s3f_restored to AppHttpd.connection_restore(s3f_snapshot, {})
    expect s3f_restored.ok to be yes
    expect s3f_restored.connection.requests to be 3
    set s3f_bad_version to AppHttpd.connection_restore({version: 99, buffer: ""}, {})
    expect s3f_bad_version.ok to be no
    set s3f_bad_buffer to AppHttpd.connection_restore({version: 1, buffer: 12}, {})
    expect s3f_bad_buffer.ok to be no
    for each s3f_suffix in ["", ".bak"]
        if files.exists(s3f_path + s3f_suffix) then
            files.delete(s3f_path + s3f_suffix)
        end
    end
end

test "slice3 scheduler runs bounded batches in submission order"
    import AppHttpd
    set s3g_router to AppHttpd.demo_router(0)
    set s3g_scheduler to AppHttpd.new_scheduler({max_concurrency: 2, max_queue: 8, max_attempts: 1})
    set s3g_raw to "GET /health HTTP/1.1\r\nHost: x\r\n\r\nGET / HTTP/1.1\r\nHost: x\r\n\r\nGET /nope HTTP/1.1\r\nHost: x\r\n\r\nGET /hello/Ada HTTP/1.1\r\nHost: x\r\n\r\n"
    set s3g_submit to AppHttpd.scheduler_submit(s3g_scheduler, s3g_raw, {})
    expect s3g_submit.ok to be yes
    expect s3g_submit.accepted to be 4
    expect s3g_submit.rejected to be 0
    expect s3g_submit.ids[0] to be 1
    expect s3g_submit.ids[3] to be 4
    set s3g_tick_one to AppHttpd.scheduler_tick(s3g_submit.scheduler, s3g_router, nothing)
    expect length(s3g_tick_one.completed) to be 2
    expect length(s3g_tick_one.scheduler.queue) to be 2
    expect s3g_tick_one.completed[0].id to be 1
    expect s3g_tick_one.completed[1].id to be 2
    set s3g_tick_two to AppHttpd.scheduler_tick(s3g_tick_one.scheduler, s3g_router, nothing)
    expect length(s3g_tick_two.completed) to be 2
    expect length(s3g_tick_two.scheduler.queue) to be 0
    expect s3g_tick_two.completed[0].id to be 3
    expect s3g_tick_two.completed[1].id to be 4
    set s3g_stats to AppHttpd.scheduler_stats(s3g_tick_two.scheduler)
    expect s3g_stats.completed to be 4
    expect s3g_stats.queued to be 0
end

test "slice3 scheduler enforces its queue bound and drains complete streams"
    import AppHttpd
    set s3h_router to AppHttpd.demo_router(0)
    set s3h_scheduler to AppHttpd.new_scheduler({max_concurrency: 1, max_queue: 1, max_attempts: 1})
    set s3h_submit to AppHttpd.scheduler_submit(s3h_scheduler, "GET /health HTTP/1.1\r\nHost: x\r\n\r\nGET / HTTP/1.1\r\nHost: x\r\n\r\n", {})
    expect s3h_submit.accepted to be 1
    expect s3h_submit.rejected to be 1
    expect s3h_submit.scheduler.rejected to be 1
    set s3h_served to AppHttpd.serve_scheduler("GET /health HTTP/1.1\r\nHost: x\r\n\r\nGET / HTTP/1.1\r\nHost: x\r\n\r\n", s3h_router, nothing, {max_concurrency: 2, max_attempts: 1})
    expect s3h_served.count to be 2
    expect text.count(s3h_served.output, "HTTP/1.1 200 OK") to be 2
    set s3h_incomplete to AppHttpd.scheduler_submit(AppHttpd.new_scheduler({}), "GET /health HTTP/1.1\r\nHost: x\r\n", {})
    expect s3h_incomplete.accepted to be 0
    expect s3h_incomplete.ok to be no
end

test "slice3 scheduler retries idempotent failures but not POST requests"
    import AppHttpd
    set s3i_fail to to(s3i_req, s3i_params)
        give back AppHttpd.json_response(500, {ok: no}, [])
    end
    set s3i_router to AppHttpd.new_router(0)
    set s3i_router to AppHttpd.add_route(s3i_router, "GET", "/fail", s3i_fail)
    set s3i_router to AppHttpd.add_route(s3i_router, "POST", "/failpost", s3i_fail)
    set s3i_scheduler to AppHttpd.new_scheduler({max_concurrency: 2, max_attempts: 2})
    set s3i_submit to AppHttpd.scheduler_submit(s3i_scheduler, "GET /fail HTTP/1.1\r\nHost: x\r\n\r\nPOST /failpost HTTP/1.1\r\nHost: x\r\nContent-Length: 0\r\n\r\n", {})
    expect s3i_submit.accepted to be 2
    set s3i_tick_one to AppHttpd.scheduler_tick(s3i_submit.scheduler, s3i_router, nothing)
    expect length(s3i_tick_one.completed) to be 1
    expect s3i_tick_one.completed[0].method to be "POST"
    expect s3i_tick_one.completed[0].attempts to be 1
    expect s3i_tick_one.retried to be 1
    set s3i_tick_two to AppHttpd.scheduler_tick(s3i_tick_one.scheduler, s3i_router, nothing)
    expect length(s3i_tick_two.completed) to be 1
    expect s3i_tick_two.completed[0].method to be "GET"
    expect s3i_tick_two.completed[0].attempts to be 2
    expect s3i_tick_two.completed[0].response.status to be 500
end

test "slice3 recovering requests retry idempotent 500s and expose attempts"
    import AppHttpd
    set s3j_fail to to(s3j_req, s3j_params)
        give back AppHttpd.json_response(500, {ok: no}, [])
    end
    set s3j_router to AppHttpd.new_router(0)
    set s3j_router to AppHttpd.add_route(s3j_router, "GET", "/fail", s3j_fail)
    set s3j_router to AppHttpd.add_route(s3j_router, "POST", "/fail", s3j_fail)
    set s3j_get to AppHttpd.process_request_recovering("GET /fail HTTP/1.1\r\nHost: x\r\n\r\n", s3j_router, nothing, {max_attempts: 3})
    expect s3j_get.attempts to be 3
    expect s3j_get.response.status to be 500
    expect AppHttpd.header_get(s3j_get.response.headers, "X-Recovery-Attempts") to be "3"
    set s3j_post to AppHttpd.process_request_recovering("POST /fail HTTP/1.1\r\nHost: x\r\nContent-Length: 0\r\n\r\n", s3j_router, nothing, {max_attempts: 3})
    expect s3j_post.attempts to be 1
    set s3j_served to AppHttpd.serve_text_recovering("GET /fail HTTP/1.1\r\nHost: x\r\n\r\nGET /health HTTP/1.1\r\nHost: x\r\n\r\n", AppHttpd.demo_router(0), nothing, {max_attempts: 1})
    expect s3j_served.count to be 2
    set s3j_collect to AppHttpd.serve_text_collect("GET /health HTTP/1.1\r\nHost: x\r\n\r\nGET / HTTP/1.1\r\nHost: x\r\n\r\n", AppHttpd.demo_router(0), nothing, {max_attempts: 1})
    expect s3j_collect.count to be 2
    expect length(s3j_collect.results) to be 2
    expect s3j_collect.results[0].attempts to be 1
end

test "slice3 circuit breaker opens blocks resets and closes"
    import AppHttpd
    set s3k_breaker to AppHttpd.new_breaker({threshold: 2, reset_seconds: 5, clock: 0})
    expect AppHttpd.breaker_allow(s3k_breaker, 0).allowed to be yes
    set s3k_breaker to AppHttpd.breaker_record(s3k_breaker, no, 0)
    expect s3k_breaker.state to be "closed"
    set s3k_breaker to AppHttpd.breaker_record(s3k_breaker, no, 1)
    expect s3k_breaker.state to be "open"
    expect s3k_breaker.failures to be 2
    set s3k_blocked to AppHttpd.breaker_allow(s3k_breaker, 2)
    expect s3k_blocked.allowed to be no
    set s3k_half to AppHttpd.breaker_allow(s3k_blocked.breaker, 7)
    expect s3k_half.allowed to be yes
    expect s3k_half.breaker.state to be "half-open"
    set s3k_closed to AppHttpd.breaker_record(s3k_half.breaker, yes, 8)
    expect s3k_closed.state to be "closed"
    expect s3k_closed.failures to be 0
    set s3k_snapshot to AppHttpd.breaker_snapshot(s3k_closed)
    expect s3k_snapshot.threshold to be 2
    set s3k_zero to AppHttpd.new_breaker({threshold: 1, reset_seconds: 0, clock: 0})
    set s3k_zero to AppHttpd.breaker_record(s3k_zero, no, 0)
    expect s3k_zero.state to be "open"
    set s3k_zero_probe to AppHttpd.breaker_allow(s3k_zero, 0)
    expect s3k_zero_probe.allowed to be yes
    expect s3k_zero_probe.breaker.state to be "half-open"
end

test "slice3 CLI exposes version config verification and repair"
    import AppHttpd
    set s3l_version to AppHttpd.run_command(["--version"])
    expect s3l_version.ok to be yes
    expect s3l_version.output to be "app-httpd 0.1.0"
    set s3l_config to AppHttpd.run_command(["--print-config"])
    expect s3l_config.ok to be yes
    expect json.parse(s3l_config.output).name to be "app-httpd"
    expect json.parse(s3l_config.output).scheduler.max_concurrency to be 4
    set s3l_path to "tests/.httpd_slice3_cli.log"
    for each s3l_suffix in ["", ".1", ".bak"]
        if files.exists(s3l_path + s3l_suffix) then
            files.delete(s3l_path + s3l_suffix)
        end
    end
    set s3l_line to AppHttpd.access_log_line({version: 1, ts: 1, method: "GET", target: "/ok", http_version: "HTTP/1.1", status: 200, bytes: 1}, "json")
    files.write(s3l_path, s3l_line + "\nbroken\n")
    set s3l_verify to AppHttpd.run_command(["--log-verify", s3l_path])
    expect s3l_verify.ok to be no
    expect json.parse(s3l_verify.output).invalid to be 1
    set s3l_repair to AppHttpd.run_command(["--log-repair", s3l_path])
    expect s3l_repair.ok to be yes
    expect json.parse(s3l_repair.output).dropped to be 1
    set s3l_verify_again to AppHttpd.run_command(["--log-verify", s3l_path])
    expect s3l_verify_again.ok to be yes
    expect AppHttpd.run_command(["--log-verify"]).ok to be no
    expect AppHttpd.run_command(["--log-verify", s3l_path, "--log-format", "nope"]).ok to be no
    expect AppHttpd.run_command(["--log-repair", s3l_path, "--log-max-line", "0"]).ok to be no
    for each s3l_suffix in ["", ".1", ".bak"]
        if files.exists(s3l_path + s3l_suffix) then
            files.delete(s3l_path + s3l_suffix)
        end
    end
end

test "slice3 CLI pipeline and access log persist every response"
    import AppHttpd
    set s3m_request_path to "tests/.httpd_slice3_requests.txt"
    set s3m_log_path to "tests/.httpd_slice3_cli_append.log"
    for each s3m_suffix in ["", ".1", ".bak"]
        if files.exists(s3m_log_path + s3m_suffix) then
            files.delete(s3m_log_path + s3m_suffix)
        end
    end
    if files.exists(s3m_request_path) then
        files.delete(s3m_request_path)
    end
    files.write(s3m_request_path, "GET /health HTTP/1.1\r\nHost: x\r\n\r\nGET / HTTP/1.1\r\nHost: x\r\n\r\n")
    set s3m_pipeline to AppHttpd.run_command(["--request", s3m_request_path, "--pipeline", "--access-log", s3m_log_path, "--log-format", "common"])
    expect s3m_pipeline.ok to be yes
    expect text.count(s3m_pipeline.output, "HTTP/1.1 200 OK") to be 2
    expect files.exists(s3m_log_path) to be yes
    expect length(text.split(trim(files.read(s3m_log_path)), "\n")) to be 2
    expect contains(files.read(s3m_log_path), "\"GET /health HTTP/1.1\" 200") to be yes
    expect AppHttpd.run_command(["--request", s3m_request_path, "--log-format", "nope"]).ok to be no
    expect AppHttpd.run_command(["--request", s3m_request_path, "--log-limit", "-1"]).ok to be no
    expect AppHttpd.run_command(["--request", s3m_request_path, "--recovery", "0"]).ok to be no
    expect AppHttpd.run_command(["--request", s3m_request_path, "--log-max-line", "16", "--access-log", s3m_log_path]).ok to be no
    if files.exists(s3m_request_path) then
        files.delete(s3m_request_path)
    end
    for each s3m_suffix in ["", ".1", ".bak"]
        if files.exists(s3m_log_path + s3m_suffix) then
            files.delete(s3m_log_path + s3m_suffix)
        end
    end
end

test "slice3 CLI documents and validates hardening options"
    import AppHttpd
    set s3n_help to AppHttpd.run_command(["--help"])
    expect contains(s3n_help.output, "--access-log FILE") to be yes
    expect contains(s3n_help.output, "--log-format FORM") to be yes
    expect contains(s3n_help.output, "--state FILE") to be yes
    expect contains(s3n_help.output, "--recovery N") to be yes
    expect contains(s3n_help.output, "--log-verify FILE") to be yes
    expect contains(s3n_help.output, "--print-config") to be yes
    expect AppHttpd.run_command(["--serve", "--access-log"]).ok to be no
    expect AppHttpd.run_command(["--serve", "--log-format", "nope"]).ok to be no
    expect AppHttpd.run_command(["--serve", "--log-limit", "nope"]).ok to be no
    expect AppHttpd.run_command(["--serve", "--log-backups", "-1"]).ok to be no
    expect AppHttpd.run_command(["--serve", "--state"]).ok to be no
    expect AppHttpd.run_command(["--serve", "--recovery", "0"]).ok to be no
    expect AppHttpd.run_command(["--serve", "--max-connections", "0"]).ok to be no
end
