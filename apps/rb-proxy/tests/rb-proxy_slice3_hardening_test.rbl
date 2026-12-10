// rb-proxy Slice 3 hardening tests.
//
// These deterministic tests exercise checksummed snapshot verification and
// repair, journal verification, repair, append normalization and compaction,
// plus resilient journal replay and fallback recovery. Every temporary file is
// created below tests/ and removed again, so the suite is safe to rerun.

test "slice3: snapshot verify reports metadata and rejects corruption"
    import RbProxy
    set path to "tests/.rb_proxy_slice3_verify_state"
    for each stale in [path, path + ".bak", path + ".tmp", path + ".corrupt"]
        if files.exists(stale) then
            files.delete(stale)
        end
    end
    set missing to RbProxy.snapshot_verify(path)
    expect missing.ok to be no
    expect contains(missing.message, "not found") to be yes
    expect RbProxy.snapshot_verify(42).ok to be no
    expect RbProxy.snapshot_verify("   ").ok to be no
    set proxy to RbProxy.new_proxy(0)
    set proxy to RbProxy.add_upstream(proxy, "http://a.test:1").proxy
    set proxy to RbProxy.add_upstream(proxy, "http://b.test:2").proxy
    set proxy to RbProxy.tick(proxy, 9).proxy
    set saved to RbProxy.save_snapshot(proxy, path)
    expect saved.ok to be yes
    set verified to RbProxy.snapshot_verify(path)
    expect verified.ok to be yes
    expect verified.upstreams to be 2
    expect verified.clock to be 9
    expect verified.bytes > 0 to be yes
    expect length(verified.checksum) to be 64
    expect verified.duplicates to be 0
    expect verified.skipped to be 0
    files.write(path, "corrupt primary\n")
    set corrupt to RbProxy.snapshot_verify(path)
    expect corrupt.ok to be no
    expect corrupt.message is not "" to be yes
    expect corrupt.upstreams to be 0
    files.delete(path)
end

test "slice3: snapshot repair promotes a valid backup and preserves corruption"
    import RbProxy
    set path to "tests/.rb_proxy_slice3_repair_state"
    set backup to path + ".bak"
    set preserved to path + ".corrupt"
    for each stale in [path, backup, path + ".tmp", backup + ".tmp", preserved]
        if files.exists(stale) then
            files.delete(stale)
        end
    end
    set proxy to RbProxy.new_proxy(0)
    set proxy to RbProxy.add_upstream(proxy, "http://a.test:1").proxy
    set proxy to RbProxy.add_upstream(proxy, "http://b.test:2").proxy
    set first to RbProxy.save_snapshot(proxy, path)
    expect first.ok to be yes
    set second to RbProxy.save_snapshot(first.proxy, path)
    expect second.ok to be yes
    expect files.exists(backup) to be yes
    set healthy to RbProxy.snapshot_repair(path)
    expect healthy.ok to be yes
    expect healthy.repaired to be no
    expect healthy.source to be "primary"
    expect healthy.upstreams to be 2
    files.write(path, "corrupt primary\n")
    set repaired to RbProxy.snapshot_repair(path)
    expect repaired.ok to be yes
    expect repaired.repaired to be yes
    expect repaired.source to be "backup"
    expect repaired.upstreams to be 2
    expect repaired.backup to be preserved
    expect files.exists(preserved) to be yes
    expect contains(files.read(preserved), "corrupt primary") to be yes
    expect RbProxy.snapshot_verify(path).ok to be yes
    files.write(path, "corrupt primary\n")
    files.write(backup, "corrupt backup\n")
    set broken to RbProxy.snapshot_repair(path)
    expect broken.ok to be no
    expect broken.repaired to be no
    expect contains(broken.message, "backup") to be yes
    files.delete(path)
    files.delete(backup)
    files.delete(preserved)
    set absent to RbProxy.snapshot_repair(path)
    expect absent.ok to be no
    expect contains(absent.message, "no valid snapshot") to be yes
    expect RbProxy.snapshot_repair("").ok to be no
end

test "slice3: journal verify and repair drop corrupt or truncated tails"
    import RbProxy
    set path to "tests/.rb_proxy_slice3_journal_repair"
    for each stale in [path, path + ".bak", path + ".tmp", path + ".bak.tmp"]
        if files.exists(stale) then
            files.delete(stale)
        end
    end
    expect RbProxy.journal_verify(path).ok to be no
    expect RbProxy.journal_repair(path).ok to be no
    files.write(path, "")
    set empty to RbProxy.journal_verify(path)
    expect empty.ok to be yes
    expect empty.records to be 0
    expect empty.truncated to be no
    expect empty.invalid to be no
    expect RbProxy.journal_repair(path).repaired to be no
    expect RbProxy.journal_append(path, {kind: "upstream", url: "http://a.test:1"}).ok to be yes
    expect RbProxy.journal_append(path, {kind: "upstream", url: "http://b.test:2"}).ok to be yes
    expect RbProxy.journal_append(path, {kind: "request", target: "/one"}).ok to be yes
    set clean to RbProxy.journal_verify(path)
    expect clean.ok to be yes
    expect clean.records to be 3
    expect clean.bytes to be clean.valid_bytes
    expect clean.truncated to be no
    expect clean.invalid to be no
    files.append(path, "truncated tail")
    set truncated to RbProxy.journal_verify(path)
    expect truncated.ok to be yes
    expect truncated.records to be 3
    expect truncated.truncated to be yes
    expect truncated.invalid to be no
    expect truncated.valid_bytes < truncated.bytes to be yes
    set repaired to RbProxy.journal_repair(path)
    expect repaired.ok to be yes
    expect repaired.repaired to be yes
    expect repaired.records to be 3
    expect repaired.dropped > 0 to be yes
    expect repaired.backup to be path + ".bak"
    expect files.exists(repaired.backup) to be yes
    expect contains(files.read(repaired.backup), "truncated tail") to be yes
    set after to RbProxy.journal_verify(path)
    expect after.ok to be yes
    expect after.records to be 3
    expect after.truncated to be no
    expect after.invalid to be no
    expect after.bytes to be after.valid_bytes
    files.append(path, "corrupt record\n")
    expect RbProxy.journal_append(path, {kind: "request", target: "/two"}).ok to be yes
    set invalid to RbProxy.journal_verify(path)
    expect invalid.ok to be no
    expect invalid.invalid to be yes
    expect invalid.records to be 3
    expect contains(invalid.message, "invalid journal record") to be yes
    set fixed to RbProxy.journal_repair(path)
    expect fixed.ok to be yes
    expect fixed.repaired to be yes
    expect fixed.records to be 3
    expect RbProxy.journal_verify(path).invalid to be no
    set replayed to RbProxy.journal_replay(RbProxy.new_proxy(0), path)
    expect replayed.ok to be yes
    expect replayed.applied to be 3
    expect length(replayed.proxy.upstreams) to be 2
    files.delete(path)
    files.delete(path + ".bak")
end

test "slice3: journal append normalizes a missing trailing newline"
    import RbProxy
    set path to "tests/.rb_proxy_slice3_journal_newline"
    for each stale in [path, path + ".bak", path + ".tmp", path + ".bak.tmp"]
        if files.exists(stale) then
            files.delete(stale)
        end
    end
    set first_line to RbProxy.journal_encode({kind: "upstream", url: "http://a.test:1"})
    files.write(path, trim(first_line))
    expect ends_with(files.read(path), "\n") to be no
    set appended to RbProxy.journal_append(path, {kind: "upstream", url: "http://b.test:2"})
    expect appended.ok to be yes
    set verified to RbProxy.journal_verify(path)
    expect verified.ok to be yes
    expect verified.records to be 2
    expect verified.invalid to be no
    set replayed to RbProxy.journal_replay(RbProxy.new_proxy(0), path)
    expect replayed.ok to be yes
    expect replayed.applied to be 2
    expect length(replayed.proxy.upstreams) to be 2
    files.delete(path)
end

test "slice3: journal compaction writes a replayable checkpoint"
    import RbProxy
    set path to "tests/.rb_proxy_slice3_compact_journal"
    for each stale in [path, path + ".bak", path + ".tmp", path + ".bak.tmp"]
        if files.exists(stale) then
            files.delete(stale)
        end
    end
    set proxy to RbProxy.new_proxy(0)
    set proxy to RbProxy.add_upstream(proxy, "http://a.test:1").proxy
    set proxy to RbProxy.add_upstream(proxy, "http://b.test:2").proxy
    set proxy to RbProxy.record_health(proxy, 2, {ok: no, status: 500}).proxy
    set proxy to RbProxy.tick(proxy, 4).proxy
    set compacted to RbProxy.journal_compact(proxy, path)
    expect compacted.ok to be yes
    expect compacted.records to be 1
    expect compacted.upstreams to be 2
    expect compacted.bytes > 0 to be yes
    expect compacted.proxy.stats.journal_compactions to be 1
    expect files.exists(path) to be yes
    set verified to RbProxy.journal_verify(path)
    expect verified.ok to be yes
    expect verified.records to be 1
    set replayed to RbProxy.journal_replay(RbProxy.new_proxy(0), path)
    expect replayed.ok to be yes
    expect replayed.applied to be 1
    expect length(replayed.proxy.upstreams) to be 2
    expect replayed.proxy.clock to be 4
    expect RbProxy.find_upstream(replayed.proxy, 2).failures to be 1
    expect RbProxy.journal_append(path, {kind: "request", target: "/after"}).ok to be yes
    set replayed_after to RbProxy.journal_replay(RbProxy.new_proxy(0), path)
    expect replayed_after.ok to be yes
    expect replayed_after.applied to be 2
    expect replayed_after.proxy.stats.requests to be replayed.proxy.stats.requests + 1
    set second to RbProxy.journal_compact(replayed_after.proxy, path)
    expect second.ok to be yes
    expect files.exists(path + ".bak") to be yes
    expect RbProxy.journal_compact(proxy, "").ok to be no
    expect RbProxy.journal_compact("nope", path).ok to be no
    files.delete(path)
    files.delete(path + ".bak")
end

test "slice3: resilient journal replay skips corrupt middle records"
    import RbProxy
    set path to "tests/.rb_proxy_slice3_journal_resilient"
    for each stale in [path, path + ".bak", path + ".tmp", path + ".bak.tmp"]
        if files.exists(stale) then
            files.delete(stale)
        end
    end
    expect RbProxy.journal_replay_resilient(RbProxy.new_proxy(0), path).ok to be no
    expect RbProxy.journal_replay_resilient(RbProxy.new_proxy(0), "").ok to be no
    files.write(path, "")
    set empty to RbProxy.journal_replay_resilient(RbProxy.new_proxy(0), path)
    expect empty.ok to be yes
    expect empty.applied to be 0
    expect empty.skipped to be 0
    expect empty.clean to be yes
    expect RbProxy.journal_append(path, {kind: "upstream", url: "http://a.test:1"}).ok to be yes
    files.append(path, "corrupt record\n")
    expect RbProxy.journal_append(path, {kind: "upstream", url: "http://b.test:2"}).ok to be yes
    set strict to RbProxy.journal_replay(RbProxy.new_proxy(0), path)
    expect strict.ok to be yes
    expect strict.applied to be 1
    expect strict.recovered to be yes
    set resilient to RbProxy.journal_replay_resilient(RbProxy.new_proxy(0), path)
    expect resilient.ok to be yes
    expect resilient.applied to be 2
    expect resilient.skipped to be 1
    expect resilient.recovered to be yes
    expect resilient.clean to be no
    expect length(resilient.errors) to be 1
    expect resilient.proxy.stats.journal_skips to be 1
    expect length(resilient.proxy.upstreams) to be 2
    files.delete(path)
end

test "slice3: resilient recovery falls back to a journal when a snapshot is missing"
    import RbProxy
    set state_path to "tests/.rb_proxy_slice3_resilient_state"
    set journal_path to "tests/.rb_proxy_slice3_resilient_journal"
    for each stale in [state_path, state_path + ".bak", state_path + ".tmp", state_path + ".corrupt", journal_path, journal_path + ".bak", journal_path + ".tmp"]
        if files.exists(stale) then
            files.delete(stale)
        end
    end
    set journal_only_missing to RbProxy.recover_proxy(RbProxy.new_proxy(0), state_path, nothing)
    expect journal_only_missing.ok to be no
    expect RbProxy.journal_append(journal_path, {kind: "upstream", url: "http://a.test:1"}).ok to be yes
    expect RbProxy.journal_append(journal_path, {kind: "upstream", url: "http://b.test:2"}).ok to be yes
    set strict to RbProxy.recover_proxy(RbProxy.new_proxy(0), state_path, journal_path)
    expect strict.ok to be no
    set degraded to RbProxy.recover_proxy_resilient(RbProxy.new_proxy(0), state_path, journal_path)
    expect degraded.ok to be yes
    expect degraded.snapshot to be no
    expect degraded.journal to be yes
    expect degraded.degraded to be yes
    expect degraded.applied to be 2
    expect degraded.skipped to be 0
    expect length(degraded.warnings) to be 1
    expect length(degraded.proxy.upstreams) to be 2
    set proxy to RbProxy.new_proxy(0)
    set proxy to RbProxy.add_upstream(proxy, "http://seed.test:9").proxy
    expect RbProxy.save_snapshot(proxy, state_path).ok to be yes
    set both to RbProxy.recover_proxy_resilient(RbProxy.new_proxy(0), state_path, journal_path)
    expect both.ok to be yes
    expect both.snapshot to be yes
    expect both.journal to be yes
    expect both.degraded to be no
    expect length(both.proxy.upstreams) to be 3
    set empty to RbProxy.recover_proxy_resilient(RbProxy.new_proxy(0), nothing, nothing)
    expect empty.ok to be no
    expect contains(empty.message, "no recovery source") to be yes
    files.delete(state_path)
    files.delete(journal_path)
end
