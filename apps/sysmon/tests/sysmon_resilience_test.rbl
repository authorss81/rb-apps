// Sysmon Slice 3 resilience tests.
//
// These deterministic tests cover PID-reuse-safe CPU attribution, monotonic
// history epochs under clock step-back, checkpoint write validation, and the
// age-based lock takeover exposed by --lock-stale-age. They use only the
// fixed fixtures tree and clean up their temporary files.
//
// This .rbl file is canonical. A byte-identical .rb mirror exists because the
// current `rb test` auto-discovery only walks *_test.rb files; both extend the
// same coverage so `rb test` and an explicit .rbl run agree.
test "sysmon resilience: pid reuse does not inherit the old process ticks"
    import sysmon_core
    set rr_previous to [{pid: 5, cpu_ticks: 10, starttime: 100}]
    set rr_reused to {pid: 5, name: "new", command: "new", state: "S", ppid: 1, uid: 0, threads: 1, rss_kb: 100, cpu_ticks: 60, starttime: 200}
    set rr_reused_shown to sysmon_core.decorate_process(rr_reused, rr_previous, 100, 1000, 1)
    expect rr_reused_shown.cpu to be 0
    expect rr_reused_shown.starttime to be 200
    set rr_same to {pid: 5, name: "same", command: "same", state: "S", ppid: 1, uid: 0, threads: 1, rss_kb: 100, cpu_ticks: 60, starttime: 100}
    set rr_same_shown to sysmon_core.decorate_process(rr_same, rr_previous, 100, 1000, 1)
    expect rr_same_shown.cpu to be 50
    set rr_legacy to [{pid: 5, cpu_ticks: 10}]
    set rr_legacy_shown to sysmon_core.decorate_process(rr_reused, rr_legacy, 100, 1000, 1)
    expect rr_legacy_shown.cpu to be 50
    expect sysmon_core.same_process_identity(rr_reused, nothing) to be no
    expect sysmon_core.same_process_identity(rr_same, rr_previous[0]) to be yes
end
test "sysmon resilience: baseline payloads retain starttime for reuse checks"
    import sysmon_core
    set rb_cpu to sysmon_core.parse_cpu_line("cpu 10 0 10 70 10 0 0 0 0 0")
    set rb_snapshot to {cpu: rb_cpu, cpu_count: 1, memory: {total: 1000, used: 100}, processes: [{pid: 1, name: "init", command: "init", state: "S", ppid: 0, uid: 0, threads: 1, rss_kb: 100, cpu_ticks: 5, starttime: 42}], time_text: "12:00:00"}
    set rb_payload to sysmon_core.snapshot_payload(rb_snapshot)
    expect rb_payload.processes[0].cpu_ticks to be 5
    expect rb_payload.processes[0].starttime to be 42
    set rb_good to {cpu: {total: 10, idle: 5, iowait: 1}, processes: [{pid: 1, cpu_ticks: 5, starttime: 42}]}
    expect sysmon_core.baseline_valid(rb_good) to be yes
    set rb_legacy to {cpu: {total: 10, idle: 5, iowait: 1}, processes: [{pid: 1, cpu_ticks: 5}]}
    expect sysmon_core.baseline_valid(rb_legacy) to be yes
    set rb_bad to {cpu: {total: 10, idle: 5, iowait: 1}, processes: [{pid: 1, cpu_ticks: 5, starttime: "42"}]}
    expect sysmon_core.baseline_valid(rb_bad) to be no
end
test "sysmon resilience: clock step-back cannot make history non-chronological"
    import sysmon_core
    set rc_cpu to sysmon_core.parse_cpu_line("cpu 10 0 10 70 10 0 0 0 0 0")
    set rc_snapshot to {cpu: rc_cpu, cpu_count: 1, memory: {total: 1000, used: 100}, processes: [], time_text: "12:00:00"}
    set rc_history to sysmon_core.initial_history(4)
    set rc_history.samples to [{epoch: 100, time_text: "12:00:00", cpu_usage: 10, mem_percent: 20, used: 200, total: 1000, processes: 1, degraded: no}]
    set rc_view to {epoch: 50, time_text: "11:59:00", cpu_usage: 15, memory: {used_percent: 25, used: 250, total: 1000}, load: {one: 0.5}, uptime: {seconds: 10}, total_processes: 1, degraded: no}
    set rc_updated to sysmon_core.update_history(rc_history, rc_view, rc_snapshot)
    expect length(rc_updated.samples) to be 2
    expect rc_updated.samples[0].epoch to be 100
    expect rc_updated.samples[1].epoch to be 100
    expect sysmon_core.history_chronological(rc_updated.samples) to be yes
    set rc_path to "tests/fixtures/tmp-sysmon-resilience-monotonic.ckpt"
    if files.exists(rc_path) is yes then
        files.delete(rc_path)
    end
    set rc_options to {interval: 1, sort_field: "cpu", sort_desc: yes, page_size: 15}
    set rc_saved to sysmon_core.save_checkpoint(rc_path, rc_updated, rc_options)
    expect rc_saved.ok to be yes
    set rc_loaded to sysmon_core.read_checkpoint(rc_path)
    expect rc_loaded.ok to be yes
    expect rc_loaded.history.samples[1].epoch to be 100
    files.delete(rc_path)
end
test "sysmon resilience: invalid checkpoints are rejected before writing"
    import sysmon_core
    set iv_path to "tests/fixtures/tmp-sysmon-resilience-invalid.ckpt"
    if files.exists(iv_path) is yes then
        files.delete(iv_path)
    end
    set iv_history to sysmon_core.initial_history(3)
    set iv_history.samples to [{epoch: 1}]
    set iv_options to {interval: 1, sort_field: "cpu", sort_desc: yes, page_size: 15}
    set iv_saved to sysmon_core.save_checkpoint(iv_path, iv_history, iv_options)
    expect iv_saved.ok to be no
    expect text.contains(iv_saved.message, "invalid checkpoint") to be yes
    expect iv_saved.history.errors to be 1
    expect files.exists(iv_path) to be no
    set iv_valid to sysmon_core.initial_history(3)
    set iv_valid_saved to sysmon_core.save_checkpoint(iv_path, iv_valid, iv_options)
    expect iv_valid_saved.ok to be yes
    expect sysmon_core.read_checkpoint(iv_path).ok to be yes
    files.delete(iv_path)
end
test "sysmon resilience: --lock-stale-age is validated and reported"
    import sysmon_core
    expect sysmon_core.parse_args([]).lock_stale_age to be 0
    set la_ok to sysmon_core.parse_args(["--lock-stale-age=120"])
    expect la_ok.lock_stale_age to be 120
    expect length(la_ok.errors) to be 0
    set la_space to sysmon_core.parse_args(["--lock-stale-age", "60"])
    expect la_space.lock_stale_age to be 60
    expect length(la_space.errors) to be 0
    set la_bad to sysmon_core.parse_args(["--lock-stale-age=abc"])
    expect la_bad.lock_stale_age to be 0
    expect text.contains(text.join(la_bad.errors, "; "), "invalid value for --lock-stale-age") to be yes
    set la_frac to sysmon_core.parse_args(["--lock-stale-age=1.5"])
    expect la_frac.lock_stale_age to be 0
    expect text.contains(text.join(la_frac.errors, "; "), "invalid --lock-stale-age") to be yes
    set la_negative to sysmon_core.parse_args(["--lock-stale-age=-5"])
    expect la_negative.lock_stale_age to be 0
    expect length(la_negative.errors) to be 0
    set la_large to sysmon_core.parse_args(["--lock-stale-age=999999"])
    expect la_large.lock_stale_age to be 604800
    set la_dump to json.parse(sysmon_core.dump_config(la_ok))
    expect la_dump.lock_stale_age to be 120
    expect text.contains(sysmon_core.help_text(), "--lock-stale-age") to be yes
end
test "sysmon resilience: an aged live lock can be reclaimed but a fresh one blocks"
    import sysmon_core
    set ra_path to "tests/fixtures/tmp-sysmon-resilience-aged.lock"
    if files.exists(ra_path) is yes then
        files.delete(ra_path)
    end
    set ra_root to "tests/fixtures/proc"
    set ra_owner to sysmon_core.acquire_lock(ra_path, 1, "old-owner", ra_root)
    expect ra_owner.ok to be yes
    set ra_record to sysmon_core.read_lock(ra_path).owner
    set ra_fresh to sysmon_core.acquire_lock_aged(ra_path, 2, "two", ra_root, 500)
    expect ra_fresh.ok to be no
    expect text.contains(ra_fresh.message, "already running") to be yes
    set ra_record.heartbeat to time.now().seconds - 1000
    files.write(ra_path, json.stringify(ra_record) + "\n")
    set ra_default to sysmon_core.acquire_lock(ra_path, 3, "three", ra_root)
    expect ra_default.ok to be no
    set ra_reclaimed to sysmon_core.acquire_lock_aged(ra_path, 4, "four", ra_root, 500)
    expect ra_reclaimed.ok to be yes
    expect ra_reclaimed.stale to be yes
    expect ra_reclaimed.owner.pid to be 4
    expect files.exists(ra_path + ".tmp") to be no
    expect sysmon_core.release_lock_session(ra_path, 4, "four").released to be yes
    expect files.exists(ra_path) to be no
end
test "sysmon resilience: monotonic samples leave already ordered epochs alone"
    import sysmon_core
    set msl_samples to [{epoch: 10}, {epoch: 20}]
    set msl_sample to {epoch: 30, cpu_usage: 5}
    set msl_result to sysmon_core.monotonic_sample(msl_samples, msl_sample)
    expect msl_result.epoch to be 30
    set msl_equal to sysmon_core.monotonic_sample(msl_samples, {epoch: 20})
    expect msl_equal.epoch to be 20
    set msl_empty to sysmon_core.monotonic_sample([], {epoch: 5})
    expect msl_empty.epoch to be 5
end
test "sysmon resilience: negative lock counters are invalid and reclaimable"
    import sysmon_core
    expect sysmon_core.lock_valid({pid: 1, session: "s"}) to be yes
    expect sysmon_core.lock_valid({pid: 1, session: "s", beats: -1}) to be no
    expect sysmon_core.lock_valid({pid: 1, session: "s", heartbeat: -5}) to be no
    set nl_path to "tests/fixtures/tmp-sysmon-resilience-negative.lock"
    set nl_bad to {pid: 1, session: "bad", started_at: "", started_epoch: 1, heartbeat: -5, beats: -1, app: "sysmon", version: "0.2.0"}
    files.write(nl_path, json.stringify(nl_bad) + "\n")
    expect sysmon_core.read_lock(nl_path).ok to be no
    set nl_acquired to sysmon_core.acquire_lock(nl_path, 2, "two", "tests/fixtures/proc")
    expect nl_acquired.ok to be yes
    expect nl_acquired.stale to be yes
    expect sysmon_core.release_lock(nl_path, 2).ok to be yes
    expect files.exists(nl_path) to be no
end
