// rb-proxy Slice 3 edge-case tests.
//
// These deterministic tests cover prioritized and deadline-aware scheduler
// tickets, client-wide cancellation, expiration, and the Slice 3 CLI
// verification, repair, compaction, introspection and validation commands.

test "slice3: prioritized scheduler keeps waiting order stable"
    import RbProxy
    set tuned to RbProxy.set_concurrency(RbProxy.new_proxy(0), 1, 5)
    expect tuned.ok to be yes
    set proxy to tuned.proxy
    set one to RbProxy.begin_request(proxy, "c1")
    expect one.ticket.id to be 1
    expect one.ticket.priority to be 0
    set two to RbProxy.begin_request_with(one.proxy, "c2", {priority: 1})
    expect two.ticket.id to be 2
    expect two.state to be "waiting"
    set three to RbProxy.begin_request_with(two.proxy, "c3", {priority: 5})
    expect three.ticket.id to be 3
    set four to RbProxy.begin_request_with(three.proxy, "c4", {priority: 5})
    expect four.ticket.id to be 4
    set five to RbProxy.begin_request_with(four.proxy, "c5", {})
    expect five.ticket.id to be 5
    expect length(five.proxy.waiting) to be 4
    expect five.proxy.waiting[0].id to be 3
    expect five.proxy.waiting[1].id to be 4
    expect five.proxy.waiting[2].id to be 2
    expect five.proxy.waiting[3].id to be 5
    set status to RbProxy.scheduler_status(five.proxy)
    expect status.available to be 0
    expect status.oldest_waiting to be 3
    set first_done to RbProxy.finish_request(five.proxy, 1)
    expect first_done.promoted.id to be 3
    expect first_done.proxy.waiting[0].id to be 4
    set second_done to RbProxy.finish_request(first_done.proxy, 3)
    expect second_done.promoted.id to be 4
    expect second_done.proxy.waiting[0].id to be 2
    set cancelled to RbProxy.cancel_request(second_done.proxy, 4)
    expect cancelled.ok to be yes
    expect cancelled.promoted[0].id to be 2
    expect cancelled.proxy.stats.cancelled to be 1
    expect RbProxy.cancel_request(cancelled.proxy, 99).ok to be no
    set third_done to RbProxy.finish_request(cancelled.proxy, 2)
    expect third_done.promoted.id to be 5
    expect length(third_done.proxy.waiting) to be 0
end

test "slice3: ticket deadlines expire and promote surviving waiters"
    import RbProxy
    set tuned to RbProxy.apply_config(RbProxy.new_proxy(0), {max_inflight: 1, queue_limit: 3})
    set proxy to RbProxy.tick(tuned.proxy, 10).proxy
    set one to RbProxy.begin_request_with(proxy, "a", {deadline: 20})
    expect one.ticket.id to be 1
    expect one.ticket.deadline to be 20
    set two to RbProxy.begin_request_with(one.proxy, "b", {deadline: 15})
    expect two.ticket.id to be 2
    set three to RbProxy.begin_request_with(two.proxy, "c", {deadline: 100})
    expect three.ticket.id to be 3
    set four to RbProxy.begin_request_with(three.proxy, "d", {})
    expect four.ticket.id to be 4
    expect four.ticket.deadline to be 0
    expect RbProxy.scheduler_status(four.proxy).waiting to be 3
    set at_fifteen to RbProxy.tick(four.proxy, 5).proxy
    set expired_one to RbProxy.expire_requests(at_fifteen)
    expect expired_one.ok to be yes
    expect expired_one.expired to be [2]
    expect length(expired_one.proxy.inflight) to be 1
    expect length(expired_one.proxy.waiting) to be 2
    expect expired_one.proxy.stats.expired to be 1
    expect expired_one.proxy.stats.cancelled to be 1
    set at_twenty to RbProxy.tick(expired_one.proxy, 5).proxy
    set expired_two to RbProxy.expire_requests(at_twenty)
    expect expired_two.ok to be yes
    expect expired_two.expired to be [1]
    expect expired_two.promoted[0].id to be 3
    expect length(expired_two.proxy.inflight) to be 1
    expect length(expired_two.proxy.waiting) to be 1
    expect expired_two.proxy.stats.expired to be 2
    set expired_none to RbProxy.expire_requests(expired_two.proxy)
    expect expired_none.ok to be yes
    expect length(expired_none.expired) to be 0
end

test "slice3: negative and malformed ticket options are clamped"
    import RbProxy
    set tuned to RbProxy.apply_config(RbProxy.new_proxy(0), {max_inflight: 1, queue_limit: 1})
    set negative to RbProxy.begin_request_with(tuned.proxy, "neg", {priority: -5, deadline: -3})
    expect negative.ok to be yes
    expect negative.ticket.priority to be 0
    expect negative.ticket.deadline to be 0
    set malformed to RbProxy.begin_request_with(negative.proxy, "bad", "nope")
    expect malformed.ok to be yes
    expect malformed.state to be "waiting"
    expect malformed.ticket.priority to be 0
    expect malformed.ticket.deadline to be 0
    set filled to RbProxy.begin_request_with(malformed.proxy, "full", {priority: 9})
    expect filled.ok to be no
    expect filled.state to be "rejected"
    expect filled.proxy.stats.queue_rejected to be 1
end

test "slice3: cancel_client removes every ticket belonging to one client"
    import RbProxy
    set tuned to RbProxy.apply_config(RbProxy.new_proxy(0), {max_inflight: 1, queue_limit: 3})
    set one to RbProxy.begin_request(tuned.proxy, "a")
    set two to RbProxy.begin_request(one.proxy, "b")
    set three to RbProxy.begin_request(two.proxy, "b")
    set four to RbProxy.begin_request(three.proxy, "b")
    expect length(four.proxy.waiting) to be 3
    set cancelled to RbProxy.cancel_client(four.proxy, "b")
    expect cancelled.ok to be yes
    expect cancelled.cancelled to be [2, 3, 4]
    expect length(cancelled.proxy.waiting) to be 0
    expect length(cancelled.proxy.inflight) to be 1
    expect cancelled.proxy.inflight[0].id to be 1
    expect cancelled.proxy.stats.cancelled to be 3
    expect RbProxy.cancel_client(cancelled.proxy, "missing").ok to be no
    set last to RbProxy.cancel_client(cancelled.proxy, "a")
    expect last.ok to be yes
    expect last.cancelled to be [1]
    expect length(last.proxy.inflight) to be 0
    expect last.proxy.stats.cancelled to be 4
end

test "slice3: CLI verifies and repairs snapshots and journals"
    import RbProxy
    set state_path to "tests/.rb_proxy_slice3_cli_state"
    set journal_path to "tests/.rb_proxy_slice3_cli_journal"
    set compact_path to "tests/.rb_proxy_slice3_cli_compact"
    for each stale in [state_path, state_path + ".bak", state_path + ".tmp", state_path + ".corrupt", journal_path, journal_path + ".bak", journal_path + ".tmp", compact_path, compact_path + ".bak", compact_path + ".tmp"]
        if files.exists(stale) then
            files.delete(stale)
        end
    end
    set proxy to RbProxy.new_proxy(0)
    set proxy to RbProxy.add_upstream(proxy, "http://a.test:1").proxy
    set proxy to RbProxy.add_upstream(proxy, "http://b.test:2").proxy
    expect RbProxy.save_snapshot(proxy, state_path).ok to be yes
    expect RbProxy.save_snapshot(proxy, state_path).ok to be yes
    set verified to RbProxy.run_command(["--verify-snapshot", state_path])
    expect verified.ok to be yes
    set verified_value to json.parse(verified.output)
    expect verified_value.ok to be yes
    expect verified_value.upstreams to be 2
    expect length(verified_value.checksum) to be 64
    set info to RbProxy.run_command(["--snapshot-info", state_path])
    expect info.ok to be yes
    expect json.parse(info.output).upstreams to be 2
    files.write(state_path, "corrupt primary\n")
    set corrupt to RbProxy.run_command(["--verify-snapshot", state_path])
    expect corrupt.ok to be no
    expect corrupt.message is not "" to be yes
    set repaired to RbProxy.run_command(["--repair-snapshot", state_path])
    expect repaired.ok to be yes
    set repaired_value to json.parse(repaired.output)
    expect repaired_value.repaired to be yes
    expect repaired_value.source to be "backup"
    expect repaired_value.upstreams to be 2
    expect files.exists(state_path + ".corrupt") to be yes
    expect RbProxy.snapshot_verify(state_path).ok to be yes
    expect RbProxy.journal_append(journal_path, {kind: "upstream", url: "http://a.test:1"}).ok to be yes
    expect RbProxy.journal_append(journal_path, {kind: "upstream", url: "http://b.test:2"}).ok to be yes
    set journal_verified to RbProxy.run_command(["--verify-journal", journal_path])
    expect journal_verified.ok to be yes
    expect json.parse(journal_verified.output).records to be 2
    files.append(journal_path, "truncated tail")
    set journal_truncated to RbProxy.run_command(["--verify-journal", journal_path])
    expect journal_truncated.ok to be yes
    set journal_truncated_value to json.parse(journal_truncated.output)
    expect journal_truncated_value.truncated to be yes
    expect journal_truncated_value.records to be 2
    set journal_repaired to RbProxy.run_command(["--repair-journal", journal_path])
    expect journal_repaired.ok to be yes
    expect json.parse(journal_repaired.output).repaired to be yes
    expect RbProxy.journal_verify(journal_path).truncated to be no
    set compacted to RbProxy.run_command(["--load", state_path, "--compact-journal", compact_path])
    expect compacted.ok to be yes
    set compacted_value to json.parse(compacted.output)
    expect compacted_value.records to be 1
    expect compacted_value.upstreams to be 2
    set compacted_replay to RbProxy.journal_replay(RbProxy.new_proxy(0), compact_path)
    expect compacted_replay.ok to be yes
    expect compacted_replay.applied to be 1
    expect length(compacted_replay.proxy.upstreams) to be 2
    for each stale in [state_path, state_path + ".bak", state_path + ".corrupt", journal_path, journal_path + ".bak", compact_path, compact_path + ".bak"]
        if files.exists(stale) then
            files.delete(stale)
        end
    end
end

test "slice3: CLI print config scheduler check request tick and expire"
    import RbProxy
    set request_path to "tests/.rb_proxy_slice3_cli_request"
    if files.exists(request_path) then
        files.delete(request_path)
    end
    set config to RbProxy.run_command(["--upstream", "http://a.test:1", "--max-inflight", "3", "--queue-limit", "4", "--retry-limit", "2", "--retry-backoff", "5", "--print-config"])
    expect config.ok to be yes
    set config_value to json.parse(config.output)
    expect config_value.max_inflight to be 3
    expect config_value.queue_limit to be 4
    expect config_value.retry_limit to be 2
    expect config_value.retry_backoff to be 5
    expect config_value.health_path to be "/health"
    expect config_value.upstreams to be 1
    set scheduler to RbProxy.run_command(["--upstream", "http://a.test:1", "--scheduler"])
    expect scheduler.ok to be yes
    set scheduler_value to json.parse(scheduler.output)
    expect scheduler_value.max_inflight to be 8
    expect scheduler_value.waiting to be 0
    expect scheduler_value.available to be 8
    expect scheduler_value.expired to be 0
    files.write(request_path, "POST /alpha?x=1 HTTP/1.1\r\nHost: example.test\r\nContent-Length: 3\r\n\r\nabc")
    set checked to RbProxy.run_command(["--check-request", request_path])
    expect checked.ok to be yes
    set checked_value to json.parse(checked.output)
    expect checked_value.method to be "POST"
    expect checked_value.path to be "/alpha"
    expect checked_value.query to be "x=1"
    expect checked_value.headers to be 2
    expect checked_value.body_bytes to be 3
    files.write(request_path, "GET /x HTTP/1.1\r\nHost: example.test\r\n")
    set incomplete to RbProxy.run_command(["--check-request", request_path])
    expect incomplete.ok to be no
    expect json.parse(incomplete.output).need_more to be yes
    files.delete(request_path)
    set ticked to RbProxy.run_command(["--upstream", "http://a.test:1", "--check-interval", "10", "--tick", "10"])
    expect ticked.ok to be yes
    set ticked_value to json.parse(ticked.output)
    expect ticked_value.clock to be 10
    expect length(ticked_value.checks) to be 1
    expect ticked_value.checks[0].upstream to be 1
    set expired to RbProxy.run_command(["--expire"])
    expect expired.ok to be yes
    expect length(json.parse(expired.output).expired) to be 0
    set help to RbProxy.run_command(["--help"])
    expect help.ok to be yes
    expect contains(help.output, "--verify-snapshot FILE") to be yes
    expect contains(help.output, "--repair-snapshot FILE") to be yes
    expect contains(help.output, "--verify-journal FILE") to be yes
    expect contains(help.output, "--repair-journal FILE") to be yes
    expect contains(help.output, "--compact-journal FILE") to be yes
    expect contains(help.output, "--check-request FILE") to be yes
    expect contains(help.output, "--tick SECONDS") to be yes
    expect contains(help.output, "--expire") to be yes
end

test "slice3: CLI rejects missing arguments for hardening options"
    import RbProxy
    for each option in ["--verify-snapshot", "--snapshot-info", "--repair-snapshot", "--verify-journal", "--repair-journal", "--compact-journal", "--check-request", "--tick"]
        expect RbProxy.run_command([option]).ok to be no
    end
    expect RbProxy.run_command(["--tick", "nope"]).ok to be no
    expect RbProxy.run_command(["--check-request", "tests/.rb_proxy_slice3_missing_request"]).ok to be no
    expect RbProxy.run_command(["--verify-snapshot", "tests/.rb_proxy_slice3_missing_state"]).ok to be no
    expect RbProxy.run_command(["--verify-journal", "tests/.rb_proxy_slice3_missing_journal"]).ok to be no
end
