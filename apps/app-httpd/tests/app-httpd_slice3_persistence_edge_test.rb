// app-httpd Slice 3 persistence and recovery edge cases (additive).
//
// These deterministic tests exercise journal validation for the plain-text
// formats, append and rotation boundaries, and defensive restoration of
// persisted connection state when a caller supplies malformed fields. Every
// temporary file lives below tests/ and is removed again so the suite is
// repeatable.

test "slice3 persistence edge verifies and repairs common and combined journals"
    import AppHttpd
    set p1_path to "tests/.httpd_persistence_common.log"
    for each p1_suffix in ["", ".1", ".bak"]
        if files.exists(p1_path + p1_suffix) then
            files.delete(p1_path + p1_suffix)
        end
    end
    set p1_entry to {version: 1, ts: 1, method: "GET", target: "/a", http_version: "HTTP/1.1", status: 200, bytes: 5, remote: "192.0.2.1"}
    set p1_common to AppHttpd.access_log_line(p1_entry, "common")
    files.write(p1_path, p1_common + "\nnot a common line\n")
    set p1_before to AppHttpd.access_log_verify(p1_path, {format: "common"})
    expect p1_before.ok to be no
    expect p1_before.valid to be 1
    expect p1_before.invalid to be 1
    expect p1_before.total to be 2
    set p1_repair to AppHttpd.access_log_repair(p1_path, {format: "common"})
    expect p1_repair.ok to be yes
    expect p1_repair.valid to be 1
    expect p1_repair.dropped to be 1
    expect files.exists(p1_path + ".bak") to be yes
    set p1_after to AppHttpd.access_log_verify(p1_path, {format: "common"})
    expect p1_after.ok to be yes
    expect p1_after.valid to be 1
    expect p1_after.invalid to be 0
    set p1_combined to AppHttpd.access_log_line(p1_entry, "combined")
    files.write(p1_path, p1_combined + "\n")
    expect AppHttpd.access_log_verify(p1_path, {format: "combined"}).ok to be yes
    for each p1_suffix in ["", ".1", ".bak"]
        if files.exists(p1_path + p1_suffix) then
            files.delete(p1_path + p1_suffix)
        end
    end
end

test "slice3 persistence edge append preserves prior lines and enforces max_line"
    import AppHttpd
    set p2_path to "tests/.httpd_persistence_append.log"
    for each p2_suffix in ["", ".1", ".bak"]
        if files.exists(p2_path + p2_suffix) then
            files.delete(p2_path + p2_suffix)
        end
    end
    set p2_one to {version: 1, ts: 1, method: "GET", target: "/one", http_version: "HTTP/1.1", status: 200, bytes: 1}
    set p2_two to {version: 1, ts: 2, method: "GET", target: "/two", http_version: "HTTP/1.1", status: 200, bytes: 2}
    set p2_log to AppHttpd.new_access_log({path: p2_path, format: "json", limit_bytes: 0})
    set p2_first to AppHttpd.access_log_append(p2_log, p2_one)
    set p2_second to AppHttpd.access_log_append(p2_first.log, p2_two)
    expect p2_second.ok to be yes
    expect p2_second.log.lines to be 2
    expect text.count(files.read(p2_path), "\n") to be 2
    expect contains(files.read(p2_path), "/one") to be yes
    expect contains(files.read(p2_path), "/two") to be yes
    set p2_line to AppHttpd.access_log_line(p2_one, "json")
    set p2_exact to AppHttpd.new_access_log({path: p2_path, format: "json", max_line: AppHttpd.byte_length(p2_line), limit_bytes: 0})
    expect AppHttpd.access_log_append(p2_exact, p2_one).ok to be yes
    set p2_short to AppHttpd.new_access_log({path: p2_path, format: "json", max_line: AppHttpd.byte_length(p2_line) - 1, limit_bytes: 0})
    set p2_rejected to AppHttpd.access_log_append(p2_short, p2_one)
    expect p2_rejected.ok to be no
    expect p2_rejected.log.dropped to be 1
    set p2_bad_state to AppHttpd.access_log_append(42, p2_one)
    expect p2_bad_state.ok to be no
    expect p2_bad_state.message to be "access log state is not a record"
    for each p2_suffix in ["", ".1", ".bak"]
        if files.exists(p2_path + p2_suffix) then
            files.delete(p2_path + p2_suffix)
        end
    end
end

test "slice3 persistence edge rotation keeps the previous journal in a backup"
    import AppHttpd
    set p3_path to "tests/.httpd_persistence_rotate.log"
    for each p3_suffix in ["", ".1", ".2", ".bak"]
        if files.exists(p3_path + p3_suffix) then
            files.delete(p3_path + p3_suffix)
        end
    end
    set p3_one to {version: 1, ts: 1, method: "GET", target: "/first", http_version: "HTTP/1.1", status: 200, bytes: 1}
    set p3_two to {version: 1, ts: 2, method: "GET", target: "/second", http_version: "HTTP/1.1", status: 200, bytes: 2}
    set p3_line to AppHttpd.access_log_line(p3_one, "json")
    set p3_log to AppHttpd.new_access_log({path: p3_path, format: "json", limit_bytes: AppHttpd.byte_length(p3_line) + 1, backups: 2})
    set p3_first to AppHttpd.access_log_append(p3_log, p3_one)
    set p3_second to AppHttpd.access_log_append(p3_first.log, p3_two)
    expect p3_second.ok to be yes
    expect p3_second.log.rotations to be 1
    expect files.exists(p3_path + ".1") to be yes
    expect contains(files.read(p3_path + ".1"), "/first") to be yes
    expect contains(files.read(p3_path), "/second") to be yes
    for each p3_suffix in ["", ".1", ".2", ".bak"]
        if files.exists(p3_path + p3_suffix) then
            files.delete(p3_path + p3_suffix)
        end
    end
end

test "slice3 persistence edge connection restore sanitizes malformed fields"
    import AppHttpd
    set p4_snapshot to {
        version: 1,
        buffer: "",
        closed: "maybe",
        keep_alive: 5,
        timed_out: "x",
        requests: -2,
        max_requests: "nope",
        idle_timeout: -1,
        request_timeout: "x",
        max_header_bytes: -5,
        max_body_bytes: "z",
        clock: "t",
        errors: [1, "ok"]
    }
    set p4_restored to AppHttpd.connection_restore(p4_snapshot, {})
    expect p4_restored.ok to be yes
    expect p4_restored.connection.closed to be no
    expect p4_restored.connection.keep_alive to be yes
    expect p4_restored.connection.timed_out to be no
    expect p4_restored.connection.requests to be 0
    expect p4_restored.connection.max_requests to be 100
    expect p4_restored.connection.idle_timeout to be 75
    expect p4_restored.connection.request_timeout to be 30
    expect p4_restored.connection.max_header_bytes to be 65536
    expect p4_restored.connection.max_body_bytes to be 1048576
    expect p4_restored.connection.clock to be 0
    expect length(p4_restored.connection.errors) to be 1
    expect p4_restored.connection.errors[0] to be "ok"
    set p4_valid to AppHttpd.connection_restore({version: 1, buffer: "", closed: yes, keep_alive: no, timed_out: yes}, {})
    expect p4_valid.ok to be yes
    expect p4_valid.connection.closed to be yes
    expect p4_valid.connection.keep_alive to be no
    expect p4_valid.connection.timed_out to be yes
end
