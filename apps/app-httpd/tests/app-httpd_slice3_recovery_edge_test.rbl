// app-httpd Slice 3 recovery and state-normalization edge cases (additive).
//
// These deterministic tests extend the persistence/error-recovery coverage.
// They verify that malformed or incomplete runtime state (breaker, scheduler,
// journal, and connection records) is normalized instead of raising, that the
// breaker reopens after a failed half-open probe, that oversized snapshots are
// refused, that corrupted or rotated journals can be repaired idempotently, and
// that a pipeline stops cleanly at a malformed request. Every temporary file
// lives below tests/ and is removed again so the suite is repeatable.

test "slice3 recovery normalizes malformed breaker scheduler and journal state"
    import AppHttpd
    set q1_allow to AppHttpd.breaker_allow(nothing, 0)
    expect q1_allow.allowed to be yes
    expect q1_allow.breaker.state to be "closed"
    set q1_record to AppHttpd.breaker_record({}, no, 0)
    expect q1_record.failures to be 1
    expect q1_record.state to be "closed"
    set q1_snapshot to AppHttpd.breaker_snapshot(nothing)
    expect q1_snapshot.threshold to be 5
    expect q1_snapshot.state to be "closed"
    set q1_tick to AppHttpd.scheduler_tick(nothing, AppHttpd.demo_router(0), nothing)
    expect length(q1_tick.completed) to be 0
    expect q1_tick.scheduler.max_concurrency to be 4
    expect q1_tick.scheduler.clock to be 1
    set q1_drain to AppHttpd.scheduler_drain({}, AppHttpd.demo_router(0), nothing)
    expect length(q1_drain.completed) to be 0
    expect q1_drain.scheduler.max_queue to be 1024
    set q1_stats to AppHttpd.scheduler_stats(nothing)
    expect q1_stats.queued to be 0
    expect q1_stats.concurrency to be 4
    set q1_log_stats to AppHttpd.access_log_stats(nothing)
    expect q1_log_stats.lines to be 0
    expect q1_log_stats.format to be "json"
    expect q1_log_stats.enabled to be no
    set q1_append to AppHttpd.access_log_append({}, {version: 1, ts: 1, method: "GET", target: "/x", http_version: "HTTP/1.1", status: 200, bytes: 1})
    expect q1_append.ok to be yes
    expect q1_append.log.lines to be 1
    expect q1_append.log.enabled to be no
end

test "slice3 recovery scheduler accepts work from a missing state"
    import AppHttpd
    set q2_submit to AppHttpd.scheduler_submit(nothing, "GET /health HTTP/1.1\r\nHost: x\r\n\r\n", {})
    expect q2_submit.ok to be yes
    expect q2_submit.accepted to be 1
    expect q2_submit.ids[0] to be 1
    expect length(q2_submit.scheduler.queue) to be 1
    set q2_drained to AppHttpd.scheduler_drain(q2_submit.scheduler, AppHttpd.demo_router(0), nothing)
    expect length(q2_drained.completed) to be 1
    expect q2_drained.completed[0].response.status to be 200
    expect contains(q2_drained.output, "HTTP/1.1 200 OK") to be yes
    expect AppHttpd.scheduler_stats(q2_drained.scheduler).completed to be 1
end

test "slice3 recovery breaker reopens after a failed half-open probe"
    import AppHttpd
    set q3_breaker to AppHttpd.new_breaker({threshold: 1, reset_seconds: 10, clock: 0})
    set q3_breaker to AppHttpd.breaker_record(q3_breaker, no, 0)
    expect q3_breaker.state to be "open"
    set q3_early to AppHttpd.breaker_allow(q3_breaker, 9)
    expect q3_early.allowed to be no
    set q3_probe to AppHttpd.breaker_allow(q3_breaker, 10)
    expect q3_probe.allowed to be yes
    expect q3_probe.breaker.state to be "half-open"
    expect q3_probe.breaker.probes to be 1
    set q3_reopened to AppHttpd.breaker_record(q3_probe.breaker, no, 11)
    expect q3_reopened.state to be "open"
    expect q3_reopened.opened_at to be 11
    expect q3_reopened.failures to be 2
    set q3_blocked to AppHttpd.breaker_allow(q3_reopened, 15)
    expect q3_blocked.allowed to be no
    set q3_probe_two to AppHttpd.breaker_allow(q3_reopened, 21)
    expect q3_probe_two.allowed to be yes
    expect q3_probe_two.breaker.state to be "half-open"
    set q3_closed to AppHttpd.breaker_record(q3_probe_two.breaker, yes, 22)
    expect q3_closed.state to be "closed"
    expect q3_closed.failures to be 0
end

test "slice3 recovery connection snapshot rejects non-records and oversized state"
    import AppHttpd
    set q4_path to "tests/.httpd_recovery_state.json"
    for each q4_suffix in ["", ".bak"]
        if files.exists(q4_path + q4_suffix) then
            files.delete(q4_path + q4_suffix)
        end
    end
    set q4_bad to AppHttpd.save_connection_state(q4_path, nothing)
    expect q4_bad.ok to be no
    expect q4_bad.message to be "connection is not a record"
    expect files.exists(q4_path) to be no
    set q4_pad to "0123456789"
    set q4_i to 0
    while q4_i < 20
        set q4_pad to q4_pad + q4_pad
        set q4_i to q4_i + 1
    end
    set q4_big to AppHttpd.new_connection({max_requests: 5})
    set q4_big.buffer to q4_pad
    set q4_too_big to AppHttpd.save_connection_state(q4_path, q4_big)
    expect q4_too_big.ok to be no
    expect q4_too_big.message to be "connection state is too large to write"
    expect files.exists(q4_path) to be no
    set q4_small to AppHttpd.new_connection({max_requests: 5, clock: 3})
    set q4_small.requests to 2
    set q4_first to AppHttpd.save_connection_state(q4_path, q4_small)
    expect q4_first.ok to be yes
    set q4_second to AppHttpd.save_connection_state(q4_path, q4_small)
    expect q4_second.ok to be yes
    expect files.exists(q4_path + ".bak") to be yes
    set q4_loaded to AppHttpd.load_connection_state(q4_path)
    expect q4_loaded.ok to be yes
    expect q4_loaded.connection.requests to be 2
    expect AppHttpd.verify_connection_state(q4_path).ok to be yes
    for each q4_suffix in ["", ".bak"]
        if files.exists(q4_path + q4_suffix) then
            files.delete(q4_path + q4_suffix)
        end
    end
end

test "slice3 recovery journal load counts overlong records as invalid"
    import AppHttpd
    set q5_path to "tests/.httpd_recovery_overlong.log"
    for each q5_suffix in ["", ".1", ".bak"]
        if files.exists(q5_path + q5_suffix) then
            files.delete(q5_path + q5_suffix)
        end
    end
    set q5_pad to "0123456789"
    set q5_i to 0
    while q5_i < 6
        set q5_pad to q5_pad + q5_pad
        set q5_i to q5_i + 1
    end
    set q5_short to AppHttpd.access_log_line({version: 1, ts: 1, method: "GET", target: "/short", http_version: "HTTP/1.1", status: 200, bytes: 1}, "json")
    set q5_long to AppHttpd.access_log_line({version: 1, ts: 1, method: "GET", target: "/" + q5_pad, http_version: "HTTP/1.1", status: 200, bytes: 1}, "json")
    files.write(q5_path, q5_short + "\n" + q5_long + "\n")
    set q5_loaded to AppHttpd.access_log_load(q5_path, {format: "json", max_line: 200})
    expect q5_loaded.ok to be yes
    expect q5_loaded.log.lines to be 2
    expect q5_loaded.log.invalid to be 1
    expect length(q5_loaded.log.entries) to be 1
    set q5_verified to AppHttpd.access_log_verify(q5_path, {format: "json", max_line: 200})
    expect q5_verified.ok to be no
    expect q5_verified.valid to be 1
    expect q5_verified.invalid to be 1
    for each q5_suffix in ["", ".1", ".bak"]
        if files.exists(q5_path + q5_suffix) then
            files.delete(q5_path + q5_suffix)
        end
    end
end

test "slice3 recovery disabled journal appends in memory only"
    import AppHttpd
    set q6_path to "tests/.httpd_recovery_disabled.log"
    for each q6_suffix in ["", ".1", ".bak"]
        if files.exists(q6_path + q6_suffix) then
            files.delete(q6_path + q6_suffix)
        end
    end
    set q6_log to AppHttpd.new_access_log({path: q6_path, enabled: no})
    expect q6_log.enabled to be no
    set q6_entry to {version: 1, ts: 1, method: "GET", target: "/memory", http_version: "HTTP/1.1", status: 200, bytes: 1}
    set q6_first to AppHttpd.access_log_append(q6_log, q6_entry)
    set q6_second to AppHttpd.access_log_append(q6_first.log, q6_entry)
    expect q6_second.ok to be yes
    expect q6_second.log.lines to be 2
    expect length(q6_second.log.entries) to be 2
    expect files.exists(q6_path) to be no
    expect AppHttpd.access_log_stats(q6_second.log).enabled to be no
    for each q6_suffix in ["", ".1", ".bak"]
        if files.exists(q6_path + q6_suffix) then
            files.delete(q6_path + q6_suffix)
        end
    end
end

test "slice3 recovery repair recovers from a rotated copy and is idempotent"
    import AppHttpd
    set q7_path to "tests/.httpd_recovery_repair.log"
    for each q7_suffix in ["", ".1", ".bak"]
        if files.exists(q7_path + q7_suffix) then
            files.delete(q7_path + q7_suffix)
        end
    end
    set q7_good to AppHttpd.access_log_line({version: 1, ts: 1, method: "GET", target: "/recovered", http_version: "HTTP/1.1", status: 200, bytes: 1}, "json")
    files.write(q7_path + ".1", q7_good + "\nnot-json\n")
    set q7_first to AppHttpd.access_log_repair(q7_path, {format: "json"})
    expect q7_first.ok to be yes
    expect q7_first.valid to be 1
    expect q7_first.dropped to be 1
    expect files.exists(q7_path) to be yes
    expect contains(files.read(q7_path), "/recovered") to be yes
    expect AppHttpd.access_log_verify(q7_path, {format: "json"}).ok to be yes
    set q7_second to AppHttpd.access_log_repair(q7_path, {format: "json"})
    expect q7_second.ok to be yes
    expect q7_second.valid to be 1
    expect q7_second.dropped to be 0
    for each q7_suffix in ["", ".1", ".bak"]
        if files.exists(q7_path + q7_suffix) then
            files.delete(q7_path + q7_suffix)
        end
    end
end

test "slice3 recovery pipeline stops cleanly at a malformed request"
    import AppHttpd
    set q8_raw to "GET /health HTTP/1.1\r\nHost: x\r\n\r\nbad request\r\n\r\nGET / HTTP/1.1\r\nHost: x\r\n\r\n"
    set q8_collect to AppHttpd.serve_text_collect(q8_raw, AppHttpd.demo_router(0), nothing, {max_attempts: 1})
    expect q8_collect.count to be 2
    expect length(q8_collect.results) to be 2
    expect q8_collect.results[0].response.status to be 200
    expect q8_collect.results[1].ok to be no
    expect q8_collect.results[1].response.status to be 400
    expect length(q8_collect.errors) to be 1
    expect text.count(q8_collect.output, "HTTP/1.1 200 OK") to be 1
    expect text.count(q8_collect.output, "HTTP/1.1 400 Bad Request") to be 1
    set q8_recover to AppHttpd.serve_text_recovering(q8_raw, AppHttpd.demo_router(0), nothing, {max_attempts: 1})
    expect q8_recover.count to be 2
    expect length(q8_recover.errors) to be 1
end

test "slice3 recovery CLI verifies and repairs rotated journals"
    import AppHttpd
    set q9_path to "tests/.httpd_recovery_cli.log"
    for each q9_suffix in ["", ".1", ".bak"]
        if files.exists(q9_path + q9_suffix) then
            files.delete(q9_path + q9_suffix)
        end
    end
    set q9_good to AppHttpd.access_log_line({version: 1, ts: 1, method: "GET", target: "/cli", http_version: "HTTP/1.1", status: 200, bytes: 1}, "json")
    files.write(q9_path + ".1", q9_good + "\n")
    set q9_repair to AppHttpd.run_command(["--log-repair", q9_path])
    expect q9_repair.ok to be yes
    expect json.parse(q9_repair.output).valid to be 1
    set q9_verify to AppHttpd.run_command(["--log-verify", q9_path])
    expect q9_verify.ok to be yes
    expect json.parse(q9_verify.output).total to be 1
    files.write(q9_path, "")
    set q9_empty to AppHttpd.run_command(["--log-verify", q9_path])
    expect q9_empty.ok to be yes
    expect json.parse(q9_empty.output).total to be 0
    set q9_combined to AppHttpd.access_log_line({version: 1, ts: 1, method: "GET", target: "/cli", http_version: "HTTP/1.1", status: 200, bytes: 1, remote: "192.0.2.5", referer: "-", user_agent: "probe"}, "combined")
    files.write(q9_path, q9_combined + "\n")
    set q9_combined_verify to AppHttpd.run_command(["--log-verify", q9_path, "--log-format", "combined"])
    expect q9_combined_verify.ok to be yes
    expect json.parse(q9_combined_verify.output).valid to be 1
    for each q9_suffix in ["", ".1", ".bak"]
        if files.exists(q9_path + q9_suffix) then
            files.delete(q9_path + q9_suffix)
        end
    end
end
