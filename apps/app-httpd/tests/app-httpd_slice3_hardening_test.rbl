// app-httpd Slice 3 extra hardening edge cases (additive).

test "slice3 hardening serve_text_recovering rejects non-text input"
    import AppHttpd
    set h1 to AppHttpd.serve_text_recovering(42, AppHttpd.demo_router(0), nothing, {})
    expect h1.count to be 0
    expect h1.attempts to be 0
    expect length(h1.errors) to be 1
    expect h1.errors[0] to be "request stream is not text"
end

test "slice3 hardening serve_text_collect rejects non-text input"
    import AppHttpd
    set h2 to AppHttpd.serve_text_collect(nothing, AppHttpd.demo_router(0), nothing, {})
    expect h2.count to be 0
    expect h2.attempts to be 0
    expect length(h2.results) to be 0
    expect h2.errors[0] to be "request stream is not text"
end

test "slice3 hardening scheduler_submit rejects non-text stream"
    import AppHttpd
    set h3 to AppHttpd.scheduler_submit(AppHttpd.new_scheduler({}), 99, {})
    expect h3.ok to be no
    expect h3.accepted to be 0
    expect h3.rejected to be 0
    expect h3.message to be "request stream is not text"
end

test "slice3 hardening access_log_repair on all-invalid lines yields empty valid log"
    import AppHttpd
    set h4_path to "tests/.httpd_hardening_repair.log"
    for each h4_suffix in ["", ".bak"]
        if files.exists(h4_path + h4_suffix) then
            files.delete(h4_path + h4_suffix)
        end
    end
    files.write(h4_path, "bad\nalso-bad\n")
    set h4_repair to AppHttpd.access_log_repair(h4_path, {format: "json"})
    expect h4_repair.ok to be yes
    expect h4_repair.valid to be 0
    expect h4_repair.dropped to be 2
    set h4_verify to AppHttpd.access_log_verify(h4_path, {format: "json"})
    expect h4_verify.ok to be yes
    expect h4_verify.valid to be 0
    expect h4_verify.total to be 0
    for each h4_suffix in ["", ".bak"]
        if files.exists(h4_path + h4_suffix) then
            files.delete(h4_path + h4_suffix)
        end
    end
end

test "slice3 hardening load_connection_state rejects missing path and invalid payloads"
    import AppHttpd
    set h5_missing to "tests/.httpd_hardening_state_missing.json"
    if files.exists(h5_missing) then
        files.delete(h5_missing)
    end
    if files.exists(h5_missing + ".bak") then
        files.delete(h5_missing + ".bak")
    end
    set h5_loaded to AppHttpd.load_connection_state(h5_missing)
    expect h5_loaded.ok to be no
    expect h5_loaded.recovered to be no
    files.write(h5_missing, "not json")
    set h5_bad to AppHttpd.load_connection_state(h5_missing)
    expect h5_bad.ok to be no
    set h5_bad_payload to "{\"version\":1,\"checksum\":\"bad\",\"payload\":\"{}\"}"
    files.write(h5_missing, h5_bad_payload)
    set h5_bad2 to AppHttpd.load_connection_state(h5_missing)
    expect h5_bad2.ok to be no
    for each h5_suffix in ["", ".bak"]
        if files.exists(h5_missing + h5_suffix) then
            files.delete(h5_missing + h5_suffix)
        end
    end
end

test "slice3 hardening verify_connection_state reports missing and invalid files"
    import AppHttpd
    set h6_path to "tests/.httpd_hardening_verify.json"
    if files.exists(h6_path) then
        files.delete(h6_path)
    end
    set h6_missing to AppHttpd.verify_connection_state(h6_path)
    expect h6_missing.ok to be no
    expect h6_missing.valid to be no
    files.write(h6_path, "broken")
    set h6_bad to AppHttpd.verify_connection_state(h6_path)
    expect h6_bad.ok to be no
    expect h6_bad.valid to be no
    if files.exists(h6_path) then
        files.delete(h6_path)
    end
end
