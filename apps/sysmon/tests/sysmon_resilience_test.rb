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
test "sysmon preflight: module imports resolve through pinned source symlinks"
    expect to_text(path.readlink("modules")) to be "src/modules"
    expect to_text(path.readlink("tests/modules")) to be "../src/modules"
    expect path.same_file("modules/sysmon_core.rb", "src/modules/sysmon_core.rb") to be yes
    expect path.same_file("tests/modules/sysmon_core.rb", "src/modules/sysmon_core.rb") to be yes
    expect files.read("modules/sysmon_core.rb") to be files.read("src/modules/sysmon_core.rb")
    expect files.read("tests/modules/sysmon_core.rb") to be files.read("src/modules/sysmon_core.rb")
end
test "sysmon resilience: pid reuse does not inherit the old process ticks"
    import sysmon_core
    set iso_state to ""
    set iso_state_tp to ""
    try
        set iso_state to sysmon_core.unique_temp_path("/tmp/tmp-sysmon-resilience-state", "t")
        set iso_state_tp to text.slice(iso_state, 5, length(iso_state) - 5)
        set iso_key to iso_state + ".key"
        expect sysmon_core.checkpoint_set_path_overrides(iso_state, iso_key).ok to be yes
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
        expect rr_legacy_shown.cpu to be 0
        expect sysmon_core.same_process_identity(rr_reused, rr_legacy[0]) to be no
        expect sysmon_core.same_process_identity(rr_reused, nothing) to be no
        expect sysmon_core.same_process_identity(rr_same, rr_previous[0]) to be yes
    finally
        sysmon_core.checkpoint_clear_path_overrides()
        if iso_state_tp is not "" then
            for each tpc2_clean_name in path.list("/tmp")
                set tpc2_delete to no
                if iso_state_tp is not "" and text.starts_with(tpc2_clean_name, iso_state_tp) then
                    set tpc2_delete to yes
                end
                if tpc2_delete is yes then
                    files.delete("/tmp/" + tpc2_clean_name)
                end
            end
        end
    end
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
    expect sysmon_core.baseline_valid(rb_legacy) to be no
    set rb_bad to {cpu: {total: 10, idle: 5, iowait: 1}, processes: [{pid: 1, cpu_ticks: 5, starttime: "42"}]}
    expect sysmon_core.baseline_valid(rb_bad) to be no
end
test "sysmon resilience: clock step-back cannot make history non-chronological"
    import sysmon_core
    set isor1_state to ""
    set isor1_state_tp to ""
    set rc_path to ""
    set rc_path_tp to ""
    try
        set isor1_state to sysmon_core.unique_temp_path("/tmp/tmp-sysmon-r1-state", "t")
        set isor1_state_tp to text.slice(isor1_state, 5, length(isor1_state) - 5)
        set isor1_key to isor1_state + ".key"
        expect sysmon_core.checkpoint_set_path_overrides(isor1_state, isor1_key).ok to be yes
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
        set rc_path to sysmon_core.unique_temp_path("/tmp/tmp-sysmon-resilience-monotonic.ckpt", "t")
        set rc_path_tp to text.slice(rc_path, 5, length(rc_path) - 5)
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
    finally
        sysmon_core.checkpoint_clear_path_overrides()
        if isor1_state_tp is not "" or rc_path_tp is not "" then
            for each tpc4_clean_name in path.list("/tmp")
                set tpc4_delete to no
                if isor1_state_tp is not "" and text.starts_with(tpc4_clean_name, isor1_state_tp) then
                    set tpc4_delete to yes
                end
                if rc_path_tp is not "" and text.starts_with(tpc4_clean_name, rc_path_tp) then
                    set tpc4_delete to yes
                end
                if tpc4_delete is yes then
                    files.delete("/tmp/" + tpc4_clean_name)
                end
            end
        end
    end
end
test "sysmon resilience: invalid checkpoints are rejected before writing"
    import sysmon_core
    set isor2_state to ""
    set isor2_state_tp to ""
    set iv_path to ""
    set iv_path_tp to ""
    try
        set isor2_state to sysmon_core.unique_temp_path("/tmp/tmp-sysmon-r2-state", "t")
        set isor2_state_tp to text.slice(isor2_state, 5, length(isor2_state) - 5)
        set isor2_key to isor2_state + ".key"
        expect sysmon_core.checkpoint_set_path_overrides(isor2_state, isor2_key).ok to be yes
        set iv_path to sysmon_core.unique_temp_path("/tmp/tmp-sysmon-resilience-invalid.ckpt", "t")
        set iv_path_tp to text.slice(iv_path, 5, length(iv_path) - 5)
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
    finally
        sysmon_core.checkpoint_clear_path_overrides()
        if isor2_state_tp is not "" or iv_path_tp is not "" then
            for each tpc5_clean_name in path.list("/tmp")
                set tpc5_delete to no
                if isor2_state_tp is not "" and text.starts_with(tpc5_clean_name, isor2_state_tp) then
                    set tpc5_delete to yes
                end
                if iv_path_tp is not "" and text.starts_with(tpc5_clean_name, iv_path_tp) then
                    set tpc5_delete to yes
                end
                if tpc5_delete is yes then
                    files.delete("/tmp/" + tpc5_clean_name)
                end
            end
        end
    end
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
    expect text.contains(text.join(la_negative.errors, "; "), "invalid --lock-stale-age") to be yes
    set la_large to sysmon_core.parse_args(["--lock-stale-age=999999"])
    expect la_large.lock_stale_age to be 604800
    set la_dump to json.parse(sysmon_core.dump_config(la_ok))
    expect la_dump.lock_stale_age to be 120
    expect text.contains(sysmon_core.help_text(), "--lock-stale-age") to be yes
end
test "sysmon resilience: an aged live lock can be reclaimed but a fresh one blocks"
    import sysmon_core
    set ra_path to ""
    set ra_path_tp to ""
    try
        set ra_path to sysmon_core.unique_temp_path("/tmp/tmp-sysmon-resilience-aged.lock", "t")
        set ra_path_tp to text.slice(ra_path, 5, length(ra_path) - 5)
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
        set ra_record.heartbeat_uptime to sysmon_core.monotonic_uptime_seconds() - 1000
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
    finally
        if ra_path_tp is not "" then
            for each tpc7_clean_name in path.list("/tmp")
                set tpc7_delete to no
                if ra_path_tp is not "" and text.starts_with(tpc7_clean_name, ra_path_tp) then
                    set tpc7_delete to yes
                end
                if tpc7_delete is yes then
                    files.delete("/tmp/" + tpc7_clean_name)
                end
            end
        end
    end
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
test "sysmon resilience: negative lock counters are invalid and fail closed"
    import sysmon_core
    set nl_path to ""
    set nl_path_tp to ""
    try
        expect sysmon_core.lock_valid({pid: 1, session: "s"}) to be yes
        expect sysmon_core.lock_valid({pid: 1, session: "s", beats: -1}) to be no
        expect sysmon_core.lock_valid({pid: 1, session: "s", heartbeat: -5}) to be no
        set nl_path to sysmon_core.unique_temp_path("/tmp/tmp-sysmon-resilience-negative.lock", "t")
        set nl_path_tp to text.slice(nl_path, 5, length(nl_path) - 5)
        set nl_bad to {pid: 1, session: "bad", started_at: "", started_epoch: 1, heartbeat: -5, beats: -1, app: "sysmon", version: "0.2.0"}
        files.write(nl_path, json.stringify(nl_bad) + "\n")
        expect sysmon_core.read_lock(nl_path).ok to be no
        expect sysmon_core.lock_stale(nl_path, "tests/fixtures/proc") to be no
        set nl_acquired to sysmon_core.acquire_lock(nl_path, 2, "two", "tests/fixtures/proc")
        expect nl_acquired.ok to be no
        expect text.contains(nl_acquired.message, "invalid lock") to be yes
        expect files.exists(nl_path) to be yes
        expect files.read(nl_path) to be json.stringify(nl_bad) + "\n"
        files.delete(nl_path)
        set nl_again to sysmon_core.acquire_lock(nl_path, 2, "two", "tests/fixtures/proc")
        expect nl_again.ok to be yes
        expect sysmon_core.release_lock_session(nl_path, 2, "two").released to be yes
        expect files.exists(nl_path) to be no
    finally
        if nl_path_tp is not "" then
            for each tpc9_clean_name in path.list("/tmp")
                set tpc9_delete to no
                if nl_path_tp is not "" and text.starts_with(tpc9_clean_name, nl_path_tp) then
                    set tpc9_delete to yes
                end
                if tpc9_delete is yes then
                    files.delete("/tmp/" + tpc9_clean_name)
                end
            end
        end
    end
end

// Sysmon Slice 3 hardening regression tests.
//
// These tests cover checkpoint encoding tolerance (UTF-8 BOM and CRLF),
// conflicting CLI output formats, strict UID validation, lock/backup path
// collisions, and clock-skew-safe lock heartbeats. They are deterministic and
// only touch the fixed fixtures tree.
test "sysmon hardening: checkpoints tolerate a UTF-8 BOM and trailing carriage returns"
    import sysmon_core
    set isor3_state to ""
    set isor3_state_tp to ""
    set enc_path to ""
    set enc_path_tp to ""
    try
        set isor3_state to sysmon_core.unique_temp_path("/tmp/tmp-sysmon-r3-state", "t")
        set isor3_state_tp to text.slice(isor3_state, 5, length(isor3_state) - 5)
        set isor3_key to isor3_state + ".key"
        expect sysmon_core.checkpoint_set_path_overrides(isor3_state, isor3_key).ok to be yes
        set enc_bom to bytes.text([239, 187, 191])
        set enc_history to sysmon_core.initial_history(4)
        set enc_history.session to "encoded"
        set enc_options to {interval: 1, sort_field: "cpu", sort_desc: yes, page_size: 15}
        set enc_path to sysmon_core.unique_temp_path("/tmp/tmp-sysmon-encoding.ckpt", "t")
        set enc_path_tp to text.slice(enc_path, 5, length(enc_path) - 5)
        set enc_prefix to text.slice(enc_path, 5, length(enc_path) - 5)
        for each enc_name in path.list("/tmp")
            if text.starts_with(enc_name, enc_prefix) then
                files.delete("/tmp/" + enc_name)
            end
        end
        expect sysmon_core.save_checkpoint(enc_path, enc_history, enc_options).ok to be yes
        set enc_body to files.read(enc_path)
        files.write(enc_path, enc_bom + enc_body)
        set enc_loaded to sysmon_core.read_checkpoint(enc_path)
        expect enc_loaded.ok to be yes
        expect enc_loaded.history.session to be "encoded"
        set enc_line to text.slice(enc_body, 0, length(enc_body) - 1) + "\r"
        expect sysmon_core.load_payload(enc_line).ok to be yes
        expect sysmon_core.strip_encoding_noise(enc_bom + "body\r\n") to be "body"
        set enc_crlf to text.replace(enc_body, "\n", "\r\n")
        files.write(enc_path, enc_crlf)
        set enc_crlf_loaded to sysmon_core.read_checkpoint(enc_path)
        expect enc_crlf_loaded.ok to be yes
        expect enc_crlf_loaded.history.session to be "encoded"
        for each enc_name in path.list("/tmp")
            if text.starts_with(enc_name, enc_prefix) then
                files.delete("/tmp/" + enc_name)
            end
        end
    finally
        sysmon_core.checkpoint_clear_path_overrides()
        if isor3_state_tp is not "" or enc_path_tp is not "" then
            for each tpc10_clean_name in path.list("/tmp")
                set tpc10_delete to no
                if isor3_state_tp is not "" and text.starts_with(tpc10_clean_name, isor3_state_tp) then
                    set tpc10_delete to yes
                end
                if enc_path_tp is not "" and text.starts_with(tpc10_clean_name, enc_path_tp) then
                    set tpc10_delete to yes
                end
                if tpc10_delete is yes then
                    files.delete("/tmp/" + tpc10_clean_name)
                end
            end
        end
    end
end
test "sysmon hardening: conflicting output formats are rejected"
    import sysmon_core
    set fmt_json_csv to sysmon_core.parse_args(["--json", "--csv"])
    expect fmt_json_csv.format_conflict to be yes
    expect text.contains(text.join(fmt_json_csv.errors, "; "), "conflicting output format") to be yes
    set fmt_equals to sysmon_core.parse_args(["--format=json", "--csv"])
    expect text.contains(text.join(fmt_equals.errors, "; "), "conflicting output format") to be yes
    set fmt_repeat to sysmon_core.parse_args(["--json", "--format=json", "--csv", "--format=csv"])
    expect fmt_repeat.format_conflict to be yes
    set fmt_same to sysmon_core.parse_args(["--json", "--format=json"])
    expect fmt_same.format_conflict to be no
    expect length(fmt_same.errors) to be 0
    expect fmt_same.format to be "json"
    expect fmt_same.once to be yes
    set fmt_csv_same to sysmon_core.parse_args(["--csv", "--format=csv"])
    expect length(fmt_csv_same.errors) to be 0
    expect fmt_csv_same.format to be "csv"
    set fmt_text_only to sysmon_core.parse_args(["--format=text"])
    expect fmt_text_only.format_conflict to be no
    expect length(fmt_text_only.errors) to be 0
end
test "sysmon hardening: uid filters must be integers"
    import sysmon_core
    expect sysmon_core.parse_args(["--uid=1000"]).uid_filter to be 1000
    expect sysmon_core.parse_args(["--uid=0"]).uid_filter to be 0
    set uid_bad to sysmon_core.parse_args(["--uid=1.5"])
    expect uid_bad.uid_filter to be -1
    expect text.contains(text.join(uid_bad.errors, "; "), "invalid --uid") to be yes
    set uid_bad_space to sysmon_core.parse_args(["--uid", "2.25"])
    expect uid_bad_space.uid_filter to be -1
    expect text.contains(text.join(uid_bad_space.errors, "; "), "invalid --uid") to be yes
    set uid_negative to sysmon_core.parse_args(["--uid=-1"])
    expect uid_negative.uid_filter to be -1
    expect text.contains(text.join(uid_negative.errors, "; "), "invalid --uid") to be yes
    set uid_oversized to sysmon_core.parse_args(["--uid=4294967296"])
    expect uid_oversized.uid_filter to be -1
    expect text.contains(text.join(uid_oversized.errors, "; "), "invalid --uid") to be yes
    expect sysmon_core.parse_args(["--uid=4294967295"]).uid_filter to be 4294967295
end
test "sysmon hardening: the lock path cannot alias the checkpoint backup"
    import sysmon_core
    set lb_backup to sysmon_core.parse_args(["--history", "state.ckpt", "--lock", "state.ckpt.bak"])
    expect text.contains(text.join(lb_backup.errors, "; "), "checkpoint backup") to be yes
    set lb_aliased to sysmon_core.parse_args(["--history", "state.ckpt", "--lock", "./state.ckpt.bak"])
    expect text.contains(text.join(lb_aliased.errors, "; "), "checkpoint backup") to be yes
    set lb_distinct to sysmon_core.parse_args(["--history", "state.ckpt", "--lock", "state.lock"])
    expect length(lb_distinct.errors) to be 0
    set lb_no_lock to sysmon_core.parse_args(["--history", "state.ckpt", "--lock", "state.ckpt.bak", "--no-lock"])
    expect text.contains(text.join(lb_no_lock.errors, "; "), "checkpoint backup") to be no
end
test "sysmon hardening: heartbeats never move backwards under clock skew"
    import sysmon_core
    set hb_path to ""
    set hb_path_tp to ""
    try
        set hb_path to sysmon_core.unique_temp_path("/tmp/tmp-sysmon-slew.lock", "t")
        set hb_path_tp to text.slice(hb_path, 5, length(hb_path) - 5)
        if files.exists(hb_path) is yes then
            files.delete(hb_path)
        end
        if files.exists(hb_path + ".tmp") is yes then
            files.delete(hb_path + ".tmp")
        end
        files.write(hb_path + ".tmp", "sentinel\n")
        set hb_acquired to sysmon_core.acquire_lock(hb_path, 1, "slew-session", "tests/fixtures/proc")
        expect hb_acquired.ok to be yes
        expect files.read(hb_path + ".tmp") to be "sentinel\n"
        set hb_owner to sysmon_core.read_lock(hb_path).owner
        set hb_future to time.now().seconds + 60
        set hb_owner.heartbeat to hb_future
        files.write(hb_path, json.stringify(hb_owner) + "\n")
        set hb_beat to sysmon_core.heartbeat_lock(hb_path, 1, "slew-session")
        expect hb_beat.updated to be yes
        expect hb_beat.beats to be 1
        expect hb_beat.owner.heartbeat to be hb_future
        expect files.read(hb_path + ".tmp") to be "sentinel\n"
        set hb_release to sysmon_core.release_lock_session(hb_path, 1, "slew-session")
        expect hb_release.released to be yes
        expect files.exists(hb_path) to be no
        expect files.read(hb_path + ".tmp") to be "sentinel\n"
        files.delete(hb_path + ".tmp")
    finally
        if hb_path_tp is not "" then
            for each tpc14_clean_name in path.list("/tmp")
                set tpc14_delete to no
                if hb_path_tp is not "" and text.starts_with(tpc14_clean_name, hb_path_tp) then
                    set tpc14_delete to yes
                end
                if tpc14_delete is yes then
                    files.delete("/tmp/" + tpc14_clean_name)
                end
            end
        end
    end
end
test "sysmon hardening: a repaired checkpoint remains readable after encoding tolerance"
    import sysmon_core
    set isor4_state to ""
    set isor4_state_tp to ""
    set rep_path to ""
    set rep_path_tp to ""
    try
        set isor4_state to sysmon_core.unique_temp_path("/tmp/tmp-sysmon-r4-state", "t")
        set isor4_state_tp to text.slice(isor4_state, 5, length(isor4_state) - 5)
        set isor4_key to isor4_state + ".key"
        expect sysmon_core.checkpoint_set_path_overrides(isor4_state, isor4_key).ok to be yes
        set rep_path to sysmon_core.unique_temp_path("/tmp/tmp-sysmon-encoding-repair.ckpt", "t")
        set rep_path_tp to text.slice(rep_path, 5, length(rep_path) - 5)
        set rep_prefix to text.slice(rep_path, 5, length(rep_path) - 5)
        for each rep_name in path.list("/tmp")
            if text.starts_with(rep_name, rep_prefix) then
                files.delete("/tmp/" + rep_name)
            end
        end
        set rep_options to {interval: 1, sort_field: "cpu", sort_desc: yes, page_size: 15}
        set rep_first to sysmon_core.initial_history(3)
        set rep_first.session to "first"
        expect sysmon_core.save_checkpoint(rep_path, rep_first, rep_options).ok to be yes
        set rep_second to sysmon_core.initial_history(3)
        set rep_second.session to "second"
        expect sysmon_core.save_checkpoint(rep_path, rep_second, rep_options).ok to be yes
        files.write(rep_path, "corrupt\n")
        set rep_fixed to sysmon_core.restore_backup(rep_path)
        expect rep_fixed.ok to be yes
        expect rep_fixed.restored to be yes
        set rep_loaded to sysmon_core.read_checkpoint(rep_path)
        expect rep_loaded.ok to be yes
        expect rep_loaded.history.session to be "first"
        for each rep_name in path.list("/tmp")
            if text.starts_with(rep_name, rep_prefix) then
                files.delete("/tmp/" + rep_name)
            end
        end
    finally
        sysmon_core.checkpoint_clear_path_overrides()
        if isor4_state_tp is not "" or rep_path_tp is not "" then
            for each tpc15_clean_name in path.list("/tmp")
                set tpc15_delete to no
                if isor4_state_tp is not "" and text.starts_with(tpc15_clean_name, isor4_state_tp) then
                    set tpc15_delete to yes
                end
                if rep_path_tp is not "" and text.starts_with(tpc15_clean_name, rep_path_tp) then
                    set tpc15_delete to yes
                end
                if tpc15_delete is yes then
                    files.delete("/tmp/" + tpc15_clean_name)
                end
            end
        end
    end
end
test "sysmon hardening: filesystem and process reads reject traversal, symlinks and oversized files"
    import sysmon_core
    set isor5_state to ""
    set isor5_state_tp to ""
    set fs_trav_file to ""
    set fs_trav_file_tp to ""
    try
        set isor5_state to sysmon_core.unique_temp_path("/tmp/tmp-sysmon-r5-state", "t")
        set isor5_state_tp to text.slice(isor5_state, 5, length(isor5_state) - 5)
        set isor5_key to isor5_state + ".key"
        expect sysmon_core.checkpoint_set_path_overrides(isor5_state, isor5_key).ok to be yes
        set fs_options to {interval: 1, sort_field: "cpu", sort_desc: yes, page_size: 15}
        set fs_history to sysmon_core.initial_history(3)
        set fs_payload to sysmon_core.checkpoint_payload(fs_history, fs_options)
        set fs_link_path to "modules/sysmon_core.rb"
        set fs_read_link to sysmon_core.read_checkpoint(fs_link_path)
        expect fs_read_link.ok to be no
        expect text.contains(fs_read_link.message, "symbolic link") to be yes
        set fs_write_link to sysmon_core.write_checkpoint(fs_link_path, fs_payload)
        expect fs_write_link.ok to be no
        expect text.contains(fs_write_link.message, "symbolic link") to be yes
        expect text.contains(files.read(fs_link_path), "Sysmon core") to be yes
        set fs_trav_file to sysmon_core.unique_temp_path("/tmp/tmp-sysmon-trav", "t")
        set fs_trav_file_tp to text.slice(fs_trav_file, 5, length(fs_trav_file) - 5)
        if files.exists(fs_trav_file) is yes then
            files.delete(fs_trav_file)
        end
        set fs_trav_path to "/tmp/../tmp/" + text.slice(fs_trav_file, 5, length(fs_trav_file) - 5)
        set fs_trav to sysmon_core.write_checkpoint(fs_trav_path, fs_payload)
        expect fs_trav.ok to be no
        expect text.contains(fs_trav.message, "parent traversal") to be yes
        expect files.exists(fs_trav_file) to be no
        set fs_small to sysmon_core.read_text_limited("tests/fixtures/proc/stat", 4, "stat")
        expect fs_small.ok to be no
        expect text.contains(fs_small.message, "too large") to be yes
        set fs_sym_read to sysmon_core.read_text_limited(fs_link_path, 100, "source")
        expect fs_sym_read.ok to be no
        expect text.contains(fs_sym_read.message, "symbolic link") to be yes
        expect sysmon_core.read_process("../1") is nothing to be yes
        expect sysmon_core.read_process("1;sh") is nothing to be yes
        expect sysmon_core.read_process_from("tests/fixtures/proc", "../1") is nothing to be yes
        expect sysmon_core.read_process_from("tests/fixtures/proc", "0") is nothing to be yes
        expect sysmon_core.read_process_from("tests/fixtures/proc", "999999999999") is nothing to be yes
        expect sysmon_core.read_process_from("tests/fixtures/proc", "2") is nothing to be yes
    finally
        sysmon_core.checkpoint_clear_path_overrides()
        if isor5_state_tp is not "" or fs_trav_file_tp is not "" then
            for each tpc16_clean_name in path.list("/tmp")
                set tpc16_delete to no
                if isor5_state_tp is not "" and text.starts_with(tpc16_clean_name, isor5_state_tp) then
                    set tpc16_delete to yes
                end
                if fs_trav_file_tp is not "" and text.starts_with(tpc16_clean_name, fs_trav_file_tp) then
                    set tpc16_delete to yes
                end
                if tpc16_delete is yes then
                    files.delete("/tmp/" + tpc16_clean_name)
                end
            end
        end
    end
end
test "sysmon hardening: locks fail closed on invalid release, reclaim guard and PID reuse"
    import sysmon_core
    set lk_path to ""
    set lk_path_tp to ""
    try
        set lk_path to sysmon_core.unique_temp_path("/tmp/tmp-sysmon-hard-lock.lock", "t")
        set lk_path_tp to text.slice(lk_path, 5, length(lk_path) - 5)
        set lk_guard to lk_path + ".reclaim"
        for each lk_old in [lk_path, lk_guard, lk_path + ".tmp"]
            if files.exists(lk_old) is yes then
                files.delete(lk_old)
            end
        end
        files.write(lk_path, "not json\n")
        set lk_bad_release to sysmon_core.release_lock(lk_path, 1, "ghost")
        expect lk_bad_release.ok to be no
        expect text.contains(lk_bad_release.message, "not valid") to be yes
        expect files.exists(lk_path) to be yes
        files.delete(lk_path)
        files.write(lk_guard, "reclaim\n")
        set lk_guarded to sysmon_core.acquire_lock(lk_path, 1, "guarded", "tests/fixtures/proc")
        expect lk_guarded.ok to be no
        expect text.contains(lk_guarded.message, "reclaimed") to be yes
        expect files.exists(lk_path) to be no
        files.delete(lk_guard)
        set lk_reuse_payload to {pid: 1, session: "ghost", started_at: "", started_epoch: 1, heartbeat: time.now().seconds, beats: 0, app: "sysmon", version: "0.2.0", starttime: 999999}
        files.write(lk_path, json.stringify(lk_reuse_payload) + "\n")
        set lk_reclaim to sysmon_core.acquire_lock(lk_path, 2, "two", "tests/fixtures/proc")
        expect lk_reclaim.ok to be yes
        expect lk_reclaim.stale to be yes
        expect lk_reclaim.owner.pid to be 2
        set lk_legacy_release to sysmon_core.release_lock(lk_path, 2, "two")
        expect lk_legacy_release.ok to be yes
        expect files.exists(lk_path) to be no
        set lk_reacquire to sysmon_core.acquire_lock(lk_path, 2, "two", "tests/fixtures/proc")
        expect lk_reacquire.ok to be yes
        set lk_no_session to sysmon_core.release_lock_owned(lk_path, 2, "", no)
        expect lk_no_session.released to be no
        set lk_wrong_session to sysmon_core.release_lock_session(lk_path, 2, "not-two")
        expect lk_wrong_session.released to be no
        expect files.exists(lk_path) to be yes
        expect sysmon_core.release_lock_session(lk_path, 2, "two").released to be yes
        expect files.exists(lk_path) to be no
        // A reused PID with a different recorded starttime cannot be released
        // even if a stale session string happens to match.
        set lk_reuse_owner to {pid: 1, session: "ghost", started_at: "", started_epoch: 1, heartbeat: time.now().seconds, heartbeat_uptime: sysmon_core.monotonic_uptime_seconds(), beats: 0, app: "sysmon", version: "0.2.0", starttime: 999999}
        files.write(lk_path, json.stringify(lk_reuse_owner) + "\n")
        set lk_reuse_release to sysmon_core.release_lock_session(lk_path, 1, "ghost")
        expect lk_reuse_release.released to be no
        expect text.contains(lk_reuse_release.message, "starttime") to be yes
        expect files.exists(lk_path) to be yes
        files.delete(lk_path)
        expect sysmon_core.lock_valid({pid: 1, session: "s", beats: 1.5}) to be no
        expect sysmon_core.lock_valid({pid: 1, session: "s", heartbeat: "nan"}) to be no
        expect sysmon_core.lock_valid({pid: 1, session: "s", starttime: -1}) to be no
        expect sysmon_core.lock_valid({pid: 1.5, session: "s"}) to be no
    finally
        if lk_path_tp is not "" then
            for each tpc17_clean_name in path.list("/tmp")
                set tpc17_delete to no
                if lk_path_tp is not "" and text.starts_with(tpc17_clean_name, lk_path_tp) then
                    set tpc17_delete to yes
                end
                if tpc17_delete is yes then
                    files.delete("/tmp/" + tpc17_clean_name)
                end
            end
        end
    end
end
test "sysmon hardening: checkpoint authentication rejects unkeyed forgeries and body tampering"
    import sysmon_core
    set isor6_state to ""
    set isor6_state_tp to ""
    set cg_path to ""
    set cg_path_tp to ""
    try
        set isor6_state to sysmon_core.unique_temp_path("/tmp/tmp-sysmon-r6-state", "t")
        set isor6_state_tp to text.slice(isor6_state, 5, length(isor6_state) - 5)
        set isor6_key to isor6_state + ".key"
        expect sysmon_core.checkpoint_set_path_overrides(isor6_state, isor6_key).ok to be yes
        set cg_path to sysmon_core.unique_temp_path("/tmp/tmp-sysmon-forgery.ckpt", "t")
        set cg_path_tp to text.slice(cg_path, 5, length(cg_path) - 5)
        if files.exists(cg_path) is yes then
            files.delete(cg_path)
        end
        set cg_options to {interval: 1, sort_field: "cpu", sort_desc: yes, page_size: 15}
        set cg_history to sysmon_core.initial_history(3)
        set cg_history.session to "original-session"
        set cg_payload to sysmon_core.checkpoint_payload(cg_history, cg_options)
        set cg_body to json.stringify(cg_payload)
        files.write(cg_path, hash_sha256(cg_body) + " " + cg_body + "\n")
        set cg_legacy to sysmon_core.read_checkpoint(cg_path)
        expect cg_legacy.ok to be no
        expect text.contains(cg_legacy.message, "checksum") to be yes
        set cg_v2 to sysmon_core.format_checkpoint(cg_payload)
        expect text.starts_with(cg_v2, "sysmon-ckpt-v2 ") to be yes
        files.write(cg_path, text.replace(cg_v2, "original-session", "forged-session"))
        set cg_tampered to sysmon_core.read_checkpoint(cg_path)
        expect cg_tampered.ok to be no
        expect text.contains(cg_tampered.message, "checksum") to be yes
        files.delete(cg_path)
        set cg_good_sample to {epoch: 1, time_text: "12:00:00", cpu_usage: 1, mem_percent: 2, used: 3, total: 4, processes: 5, degraded: no}
        expect sysmon_core.sample_valid(cg_good_sample) to be yes
        set cg_frac_sample to cg_good_sample
        set cg_frac_sample.epoch to 1.5
        expect sysmon_core.sample_valid(cg_frac_sample) to be no
        set cg_high_sample to cg_good_sample
        set cg_high_sample.cpu_usage to 101
        expect sysmon_core.sample_valid(cg_high_sample) to be no
        set cg_neg_sample to cg_good_sample
        set cg_neg_sample.used to -1
        expect sysmon_core.sample_valid(cg_neg_sample) to be no
        set cg_over_sample to cg_good_sample
        set cg_over_sample.used to 5
        expect sysmon_core.sample_valid(cg_over_sample) to be no
        expect sysmon_core.baseline_valid({cpu: {total: -1, idle: 0, iowait: 0}, processes: []}) to be no
        expect sysmon_core.baseline_valid({cpu: {total: 1.5, idle: 0, iowait: 0}, processes: []}) to be no
        expect sysmon_core.baseline_valid({cpu: {total: 1, idle: 0, iowait: 0}, processes: [{pid: 1, cpu_ticks: 0, starttime: -1}]}) to be no
        set cg_bad_history to sysmon_core.initial_history(3)
        set cg_bad_history.samples to [{epoch: 2, time_text: "12:00:00", cpu_usage: 1, mem_percent: 2, used: 3, total: 4, processes: 5, degraded: no}, cg_good_sample]
        set cg_unordered to sysmon_core.checkpoint_payload(cg_bad_history, cg_options)
        expect sysmon_core.checkpoint_valid(cg_unordered) to be no
    finally
        sysmon_core.checkpoint_clear_path_overrides()
        if isor6_state_tp is not "" or cg_path_tp is not "" then
            for each tpc18_clean_name in path.list("/tmp")
                set tpc18_delete to no
                if isor6_state_tp is not "" and text.starts_with(tpc18_clean_name, isor6_state_tp) then
                    set tpc18_delete to yes
                end
                if cg_path_tp is not "" and text.starts_with(tpc18_clean_name, cg_path_tp) then
                    set tpc18_delete to yes
                end
                if tpc18_delete is yes then
                    files.delete("/tmp/" + tpc18_clean_name)
                end
            end
        end
    end
end
test "sysmon hardening: Unicode controls are replaced and width-aware layout holds"
    import sysmon_core
    expect sysmon_core.sanitize_display("a\u202eb", 20) to be "a?b"
    expect sysmon_core.sanitize_display("\u0085", 10) to be "?"
    expect sysmon_core.sanitize_display("\u2028", 10) to be "?"
    expect sysmon_core.sanitize_display("\u2029", 10) to be "?"
    expect sysmon_core.sanitize_display("\u200b", 10) to be "?"
    expect sysmon_core.sanitize_display("\u2066", 10) to be "?"
    expect sysmon_core.sanitize_display("\ufeff", 10) to be "?"
    expect sysmon_core.sanitize_display("漢字", 3) to be "漢"
    expect sysmon_core.text_display_width("漢字") to be 4
    expect sysmon_core.fit("漢字", 3) to be "漢 "
    expect length(sysmon_core.fit("漢字", 3)) to be 2
    expect sysmon_core.text_display_width(sysmon_core.fit("漢字", 3)) to be 3
    set uni_combining to "e\u0301"
    expect sysmon_core.text_display_width(uni_combining) to be 1
    expect sysmon_core.fit(uni_combining, 2) to be "e\u0301 "
    set uni_sort_state to sysmon_core.initial_state(5)
    set uni_sort_state.color to no
    set uni_sort_state.sort_field to "cpu\u202e=evil"
    set uni_view to {cpu_usage: 0, cpu_count: 1, memory: {total: 0, used: 0, used_percent: 0}, processes: [], total_processes: 0, time_text: "00:00:00"}
    set uni_screen to sysmon_core.render_screen(uni_view, uni_sort_state)
    expect text.contains(uni_screen, "cpu?=evil") to be yes
    expect text.contains(uni_screen, "\u202e") to be no
    set uni_esc to sysmon_core.slice_display_width("a\u001b[31mb", 20)
    expect uni_esc to be "a?[31mb"
    expect text.contains(uni_esc, "\u001b") to be no
    expect sysmon_core.slice_display_width("x\u202ey", 10) to be "x?y"
    expect sysmon_core.slice_display_width("\u0085", 10) to be "?"
    expect sysmon_core.slice_display_width("\u001b[31m", 2) to be "?["
end
test "sysmon hardening: CSV fields neutralize spreadsheet formulas"
    import sysmon_core
    expect sysmon_core.csv_field("=cmd") to be "'=cmd"
    expect sysmon_core.csv_field("+1") to be "'+1"
    expect sysmon_core.csv_field("-x") to be "'-x"
    expect sysmon_core.csv_field("@x") to be "'@x"
    expect sysmon_core.csv_field(" =x") to be "' =x"
    expect sysmon_core.csv_field("\t=cmd") to be "?=cmd"
    expect sysmon_core.csv_field("\n=cmd") to be "?=cmd"
    expect sysmon_core.csv_field("\r=cmd") to be "?=cmd"
    expect sysmon_core.csv_field(bytes.text([0]) + "=cmd") to be "?=cmd"
    expect sysmon_core.csv_field("a,\"b\"") to be "\"a,\"\"b\"\"\""
    set csv_proc to {pid: 1, name: "=evil", command: "+cmd,arg", state: "R", uid: 0, threads: 1, cpu: 1, mem_percent: 2, rss_kb: 3}
    set csv_view to {processes: [csv_proc], total_processes: 1}
    set csv_options to sysmon_core.parse_args(["--csv"])
    set csv_output to sysmon_core.render_csv(csv_view, csv_options)
    expect text.contains(csv_output, "'=evil") to be yes
    expect text.contains(csv_output, "'+cmd,arg") to be yes
end
test "sysmon hardening: sort-only options reorder processes and JSON output"
    import sysmon_core
    set so_view to {processes: [{pid: 2, name: "beta", command: "beta", state: "S", cpu: 20, mem_percent: 10, rss_kb: 200}, {pid: 1, name: "alpha", command: "alpha", state: "R", cpu: 10, mem_percent: 5, rss_kb: 100}], total_processes: 2}
    set so_options to sysmon_core.parse_args(["--sort=pid", "--asc", "--json", "--proc-root", "tests/fixtures/proc"])
    set so_sorted to sysmon_core.apply_process_options(so_view, so_options)
    expect so_sorted.processes[0].pid to be 1
    expect so_sorted.processes[1].pid to be 2
    set so_json to json.parse(json.stringify(so_sorted))
    expect so_json.processes[0].pid to be 1
    expect so_json.processes[1].pid to be 2
end
test "sysmon hardening: failed saves and monotonic samples never mutate caller records"
    import sysmon_core
    set isor7_state to ""
    set isor7_state_tp to ""
    set mu_path to ""
    set mu_path_tp to ""
    try
        set isor7_state to sysmon_core.unique_temp_path("/tmp/tmp-sysmon-r7-state", "t")
        set isor7_state_tp to text.slice(isor7_state, 5, length(isor7_state) - 5)
        set isor7_key to isor7_state + ".key"
        expect sysmon_core.checkpoint_set_path_overrides(isor7_state, isor7_key).ok to be yes
        set mu_sample to {epoch: 50, cpu_usage: 5}
        set mu_result to sysmon_core.monotonic_sample([{epoch: 100}], mu_sample)
        expect mu_result.epoch to be 100
        expect mu_sample.epoch to be 50
        set mu_history to sysmon_core.initial_history(3)
        set mu_history.samples to [{epoch: 1}]
        set mu_options to {interval: 1, sort_field: "cpu", sort_desc: yes, page_size: 15}
        set mu_path to sysmon_core.unique_temp_path("/tmp/tmp-sysmon-no-write.ckpt", "t")
        set mu_path_tp to text.slice(mu_path, 5, length(mu_path) - 5)
        set mu_first to sysmon_core.save_checkpoint(mu_path, mu_history, mu_options)
        expect mu_first.ok to be no
        expect mu_first.history.errors to be 1
        expect mu_history.errors to be 0
        expect mu_history.saves to be 0
        set mu_second to sysmon_core.save_checkpoint(mu_path, mu_history, mu_options)
        expect mu_second.history.errors to be 1
        expect mu_history.errors to be 0
        expect files.exists(mu_path) to be no
        set mu_valid to sysmon_core.initial_history(3)
        set mu_bad_target to "tests/fixtures/no-such-dir/state.ckpt"
        set mu_write to sysmon_core.save_checkpoint(mu_bad_target, mu_valid, mu_options)
        expect mu_write.ok to be no
        expect mu_write.history.errors to be 1
        expect mu_valid.errors to be 0
        expect sysmon_core.format_size("bogus") to be "0 kB"
        expect sysmon_core.format_size(nothing) to be "0 kB"
        expect sysmon_core.format_size(-5) to be "0 kB"
        expect sysmon_core.append_sample([1, 2, 3, 4], 5, 2) to be [4, 5]
    finally
        sysmon_core.checkpoint_clear_path_overrides()
        if isor7_state_tp is not "" or mu_path_tp is not "" then
            for each tpc22_clean_name in path.list("/tmp")
                set tpc22_delete to no
                if isor7_state_tp is not "" and text.starts_with(tpc22_clean_name, isor7_state_tp) then
                    set tpc22_delete to yes
                end
                if mu_path_tp is not "" and text.starts_with(tpc22_clean_name, mu_path_tp) then
                    set tpc22_delete to yes
                end
                if tpc22_delete is yes then
                    files.delete("/tmp/" + tpc22_clean_name)
                end
            end
        end
    end
end
test "sysmon hardening: bundles and test mirrors stay in parity with their sources"
    import sysmon_core
    set bp_core to files.read("src/modules/sysmon_core.rb")
    set bp_rbl to files.read("src/sysmon.rbl")
    set bp_rb to files.read("src/sysmon.rb")
    set bp_tail to "    export all\nend\n\nsysmon_core.main()\n"
    set bp_suffix to bp_core + bp_tail
    set bp_rbl_ok to text.ends_with(bp_rbl, bp_suffix)
    set bp_rb_ok to text.ends_with(bp_rb, bp_suffix)
    expect bp_rbl_ok to be yes
    expect bp_rb_ok to be yes
    set bp_rbl_head to ""
    if bp_rbl_ok is yes then
        set bp_rbl_head to text.slice(bp_rbl, 0, length(bp_rbl) - length(bp_suffix))
    end
    set bp_rb_head to ""
    if bp_rb_ok is yes then
        set bp_rb_head to text.slice(bp_rb, 0, length(bp_rb) - length(bp_suffix))
    end
    // Pin the entire generated header and body bytes so no executable
    // shadowing code, extra import, or drifted comment can pass parity.
    set bp_rbl_head_expected to ("// Sysmon self-contained rbl entry point.\n//\n// Generated from src/modules/sysmon_core.rb with `rb bundle` and no bare\n// module import, so an earlier module search path cannot shadow the core and\n// execute arbitrary code. Edit src/modules/sysmon_core.rb, then regenerate.\n// Sysmon canonical-Redblue entry point.\n//\n// The production implementation lives in src/modules/sysmon_core.rb, which\n// remains the importable module used by both entries and the test harness.\n// src/sysmon.rb is kept for older tooling; this .rbl entry is the canonical\n// path for new runs.\nmodule sysmon_core\n")
    set bp_rb_head_expected to ("// Sysmon self-contained rb entry point.\n//\n// Generated from src/modules/sysmon_core.rb with `rb bundle` and no bare\n// module import, so an earlier module search path cannot shadow the core and\n// execute arbitrary code. Edit src/modules/sysmon_core.rb, then regenerate.\n// Sysmon entry point. The implementation lives in src/modules/sysmon_core.rb.\nmodule sysmon_core\n")
    expect bp_rbl_head to be bp_rbl_head_expected
    expect bp_rb_head to be bp_rb_head_expected
    expect bp_rbl to be bp_rbl_head_expected + bp_core + bp_tail
    expect bp_rb to be bp_rb_head_expected + bp_core + bp_tail
    expect text.contains(bp_rbl, "import sysmon_core") to be no
    expect text.contains(bp_rb, "import sysmon_core") to be no
    set bp_rbl_count to 0
    for each bp_name in path.list("tests")
        if text.ends_with(bp_name, "_test.rbl") then
            set bp_rbl_count to bp_rbl_count + 1
            set bp_mirror to text.slice(bp_name, 0, length(bp_name) - 4) + ".rb"
            expect files.exists("tests/" + bp_mirror) to be yes
            expect files.read("tests/" + bp_name) to be files.read("tests/" + bp_mirror)
        end
    end
    expect bp_rbl_count >= 2 to be yes
end
test "sysmon hardening: numeric inputs are bounded to safe integers"
    import sysmon_core
    expect sysmon_core.number_or("9007199254740992", 7) to be 7
    expect sysmon_core.number_or(9007199254740992, 7) to be 7
    expect sysmon_core.number_or("-9007199254740992", 7) to be 7
    expect sysmon_core.nonnegative(9007199254740992) to be 9007199254740991
    expect sysmon_core.parse_loadavg("9007199254740992 0 0 1/1 1").one <= 9007199254740991 to be yes
    set nu_uptime to sysmon_core.parse_uptime("9007199254740992 1")
    expect nu_uptime.seconds <= 9007199254740991 to be yes
    expect nu_uptime.days >= 0 to be yes
    expect sysmon_core.format_duration(9007199254740992) to be sysmon_core.format_duration(9007199254740991)
end
test "sysmon hardening: every path helper rejects control bytes, long paths and traversal"
    import sysmon_core
    set isor8_state to ""
    set isor8_state_tp to ""
    set ph_base to ""
    set ph_base_tp to ""
    try
        set isor8_state to sysmon_core.unique_temp_path("/tmp/tmp-sysmon-r8-state", "t")
        set isor8_state_tp to text.slice(isor8_state, 5, length(isor8_state) - 5)
        set isor8_key to isor8_state + ".key"
        expect sysmon_core.checkpoint_set_path_overrides(isor8_state, isor8_key).ok to be yes
        // Use a per-run temp spelling under /tmp (never a live fixture file)
        // so concurrent test processes cannot collide or pollute fixtures.
        set ph_tag to to_text(sysmon_core.current_pid("/proc")) + "-" + to_text(time.now().nanoseconds) + "-" + text.slice(hash.sha256(to_text(random())), 0, 8)
        set ph_base to sysmon_core.unique_temp_path("/tmp/tmp-sysmon-control-", "t") + ph_tag
        set ph_base_tp to text.slice(ph_base, 5, length(ph_base) - 5)
        set ph_ctrl to ph_base + bytes.text([7]) + "stat"
        set ph_read to sysmon_core.read_text_limited(ph_ctrl, 100, "stat")
        expect ph_read.ok to be no
        expect text.contains(ph_read.message, "control") to be yes
        set ph_long to ph_base + "/"
        while length(ph_long) <= 4100
            set ph_long to ph_long + "aaaaaaaaaa"
        end
        set ph_long_read to sysmon_core.read_text_limited(ph_long, 100, "stat")
        expect ph_long_read.ok to be no
        expect text.contains(ph_long_read.message, "too long") to be yes
        expect sysmon_core.path_parent_chain_check("tests/fixtures/..").ok to be no
        expect sysmon_core.path_parent_chain_check("tests/fixtures/../fixtures/proc").ok to be no
        set ph_split_trav to sysmon_core.path_parent_and_base("tests/fixtures/../fixtures/proc/stat")
        expect ph_split_trav.ok to be no
        expect text.contains(ph_split_trav.message, "parent traversal") to be yes
        expect sysmon_core.path_parent_and_base("tests/fixtures/proc/stat").parent to be "tests/fixtures/proc"
        expect sysmon_core.path_lstat_record("tests/fixtures/../fixtures/proc/stat").ok to be no
        expect sysmon_core.path_within_root("tests/fixtures/../fixtures/proc/stat", "tests/fixtures/proc") to be no
        set ph_options to {interval: 1, sort_field: "cpu", sort_desc: yes, page_size: 15}
        set ph_payload to sysmon_core.checkpoint_payload(sysmon_core.initial_history(3), ph_options)
        set ph_write to sysmon_core.write_checkpoint(ph_ctrl, ph_payload)
        expect ph_write.ok to be no
        expect text.contains(ph_write.message, "control") to be yes
        if files.exists(ph_base) is yes then
            files.delete(ph_base)
        end
        if files.exists(ph_ctrl) is yes then
            files.delete(ph_ctrl)
        end
    finally
        sysmon_core.checkpoint_clear_path_overrides()
        if isor8_state_tp is not "" or ph_base_tp is not "" then
            for each tpc25_clean_name in path.list("/tmp")
                set tpc25_delete to no
                if isor8_state_tp is not "" and text.starts_with(tpc25_clean_name, isor8_state_tp) then
                    set tpc25_delete to yes
                end
                if ph_base_tp is not "" and text.starts_with(tpc25_clean_name, ph_base_tp) then
                    set tpc25_delete to yes
                end
                if tpc25_delete is yes then
                    files.delete("/tmp/" + tpc25_clean_name)
                end
            end
        end
    end
end
test "sysmon hardening: process collection errors and budget limits degrade the snapshot"
    import sysmon_core
    set pg_root_file to sysmon_core.collect_snapshot_from("tests/fixtures/proc/stat")
    expect pg_root_file.degraded to be yes
    expect length(pg_root_file.processes) to be 0
    set pg_budget to {remaining_bytes: 1024, remaining_entries: 0, used_bytes: 0, used_entries: 0}
    set pg_list to sysmon_core.list_processes_checked_budget("tests/fixtures/proc", pg_budget)
    expect pg_list.degraded to be yes
    expect pg_list.budget_hit to be yes
    expect pg_list.ok to be yes
    set pg_fixture to sysmon_core.collect_snapshot_from("tests/fixtures/proc")
    expect pg_fixture.degraded to be yes
    expect text.contains(text.join(pg_fixture.errors, "; "), "cannot read process") to be yes
end
test "sysmon hardening: fd discovery is bounded and rejects ambiguous probes"
    import sysmon_core
    expect length(sysmon_core.live_fd_names_quiet()) <= 1024 to be yes
    expect sysmon_core.new_fd_for_target([], [], "") to be ""
    expect sysmon_core.new_fd_for_target(["0"], ["0"], "/tmp") to be ""
    expect sysmon_core.new_fd_for_target(nothing, ["0"], "/tmp") to be ""
    set fd_read to sysmon_core.read_text_limited("tests/fixtures/proc/stat", 4096, "stat")
    expect fd_read.ok to be yes
end
test "sysmon hardening: bounded reads reject invalid limits and enforce byte, line and budget caps"
    import sysmon_core
    set br_path to ""
    set br_path_tp to ""
    try
        expect sysmon_core.read_text_limited("tests/fixtures/proc/stat", 0, "stat").ok to be no
        expect sysmon_core.read_text_limited("tests/fixtures/proc/stat", -1, "stat").ok to be no
        expect sysmon_core.read_text_limited("tests/fixtures/proc/stat", 1.5, "stat").ok to be no
        expect sysmon_core.read_text_limited("tests/fixtures/proc/stat", "4096", "stat").ok to be no
        set br_bad_budget to sysmon_core.read_proc_text_limited("tests/fixtures/proc/stat", 4096, "stat", "budget", 0)
        expect br_bad_budget.ok to be no
        expect text.contains(br_bad_budget.message, "invalid snapshot read budget") to be yes
        set br_empty_budget to {remaining_bytes: 0, remaining_entries: 1}
        expect sysmon_core.read_proc_text_limited("tests/fixtures/proc/stat", 4096, "stat", br_empty_budget, 0).ok to be no
        set br_bad_entries to {remaining_bytes: 4096, remaining_entries: 1.5}
        expect sysmon_core.read_proc_text_limited("tests/fixtures/proc/stat", 4096, "stat", br_bad_entries, 0).ok to be no
        set br_bad_line to sysmon_core.read_proc_text_limited("tests/fixtures/proc/stat", 4096, "stat", nothing, 1)
        expect br_bad_line.ok to be no
        expect text.contains(br_bad_line.message, "line is too large") to be yes
        expect sysmon_core.read_proc_text_limited("tests/fixtures/proc/stat", 4096, "stat", nothing, -1).ok to be no
        expect sysmon_core.read_proc_text_limited("tests/fixtures/proc/stat", 4096, "stat", nothing, 1.5).ok to be no
        set br_path to sysmon_core.unique_temp_path("/tmp/tmp-sysmon-read-limit.txt", "t")
        set br_path_tp to text.slice(br_path, 5, length(br_path) - 5)
        if files.exists(br_path) is yes then
            files.delete(br_path)
        end
        files.write(br_path, "alpha\nbeta\n")
        set br_byte_budget to {remaining_bytes: 10, remaining_entries: 4}
        set br_byte_read to sysmon_core.read_proc_text_limited(br_path, 100, "fixture", br_byte_budget, 0)
        expect br_byte_read.ok to be no
        expect text.contains(br_byte_read.message, "snapshot read budget exceeded") to be yes
        set br_entry_budget to {remaining_bytes: 100, remaining_entries: 1}
        set br_entry_read to sysmon_core.read_proc_text_limited(br_path, 100, "fixture", br_entry_budget, 0)
        expect br_entry_read.ok to be no
        expect text.contains(br_entry_read.message, "snapshot entry budget exceeded") to be yes
        files.delete(br_path)
        // /proc pseudo-files report size 0; runtime line/byte caps must still reject.
        set br_proc_stat to sysmon_core.read_proc_text_limited("/proc/self/stat", 32, "proc stat", nothing, 0)
        expect br_proc_stat.ok to be no
        expect text.contains(br_proc_stat.message, "too large") to be yes
    finally
        if br_path_tp is not "" then
            for each tpc28_clean_name in path.list("/tmp")
                set tpc28_delete to no
                if br_path_tp is not "" and text.starts_with(tpc28_clean_name, br_path_tp) then
                    set tpc28_delete to yes
                end
                if tpc28_delete is yes then
                    files.delete("/tmp/" + tpc28_clean_name)
                end
            end
        end
    end
end
test "sysmon hardening: cmdline parsing validates limits and display widths fail closed"
    import sysmon_core
    expect sysmon_core.parse_cmdline_limited("alpha" + bytes.text([0]) + "beta", 20) to be "alpha beta"
    expect sysmon_core.parse_cmdline_limited("alpha", nothing) to be ""
    expect sysmon_core.parse_cmdline_limited("alpha", "10") to be ""
    expect sysmon_core.parse_cmdline_limited("alpha", 0) to be ""
    expect sysmon_core.parse_cmdline_limited("alpha", -1) to be ""
    expect sysmon_core.parse_cmdline_limited("alpha", 1.5) to be ""
    expect sysmon_core.parse_cmdline_limited(123, 10) to be ""
    expect sysmon_core.sanitize_display("abc", 0) to be "abc"
    expect sysmon_core.sanitize_display("abc", 2.9) to be "ab"
    expect sysmon_core.sanitize_display("abc", 20) to be "abc"
    expect sysmon_core.sanitize_display("abc", -1) to be ""
    expect sysmon_core.sanitize_display("abc", nothing) to be ""
    expect sysmon_core.sanitize_display("abc", "2") to be ""
    expect sysmon_core.sanitize_display(12345, 3) to be "123"
end
test "sysmon hardening: strict ASCII digits and PID validation reject smuggling forms"
    import sysmon_core
    expect sysmon_core.is_digits("123") to be yes
    expect sysmon_core.is_digits("0") to be yes
    expect sysmon_core.is_digits("") to be no
    expect sysmon_core.is_digits("123\n") to be no
    expect sysmon_core.is_digits("123\r") to be no
    expect sysmon_core.is_digits("12a") to be no
    expect sysmon_core.is_digits("１２３") to be no
    expect sysmon_core.is_digits(123) to be no
    expect sysmon_core.pid_text_valid("1") to be yes
    expect sysmon_core.pid_text_valid(1) to be yes
    expect sysmon_core.pid_text_valid("4294967295") to be yes
    expect sysmon_core.pid_text_valid("4294967296") to be no
    expect sysmon_core.pid_text_valid("0") to be no
    expect sysmon_core.pid_text_valid("01") to be no
    expect sysmon_core.pid_text_valid("123\n") to be no
    expect sysmon_core.pid_text_valid("１２３") to be no
    set strict_stat to "1 (init) S 0 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20 25 0"
    set strict_parsed to sysmon_core.parse_process_stat("1", strict_stat)
    expect strict_parsed is not nothing to be yes
    expect strict_parsed.pid to be 1
    expect sysmon_core.parse_process_stat("01", strict_stat) is nothing to be yes
    set strict_bad_line to "01 (init) S 0 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20 25 0"
    expect sysmon_core.parse_process_stat("1", strict_bad_line) is nothing to be yes
    expect sysmon_core.fd_identity_quiet("/proc/self/fd/1\n") to be ""
    expect sysmon_core.fd_identity_quiet("/proc/self/fd/１２") to be ""
    expect sysmon_core.fd_identity_quiet("/proc/self/fd/../1") to be ""
end
test "sysmon hardening: missing-file classification requires typed ENOENT and not generic text"
    import sysmon_core
    expect sysmon_core.is_missing_io_error({kind: "Io", message: "Failed to inspect '/x': No such file or directory (os error 2)"}) to be yes
    expect sysmon_core.is_missing_io_error({kind: "Io", message: "no such file or directory"}) to be yes
    expect sysmon_core.is_missing_io_error({kind: "Io", message: "resource not found"}) to be no
    expect sysmon_core.is_missing_io_error({kind: "Io", message: "Permission denied (os error 13)"}) to be no
    expect sysmon_core.is_missing_io_error({kind: "Parse", message: "No such file or directory (os error 2)"}) to be no
    expect sysmon_core.is_missing_io_error(nothing) to be no
    expect sysmon_core.is_missing_io_error({kind: "Io", message: "localized failure (os error 2)"}) to be no
    expect sysmon_core.is_missing_io_error({kind: "Io", message: "Datei oder Verzeichnis nicht gefunden"}) to be no
    expect sysmon_core.is_missing_io_error({kind: "Io", os_error: 2, message: "localized failure"}) to be yes
    expect sysmon_core.is_missing_io_error({kind: "Io", errno: 13, message: "No such file or directory (os error 2)"}) to be no
    expect sysmon_core.is_missing_io_error({kind: "Io", code: "ENOENT", message: "localized failure"}) to be yes
    expect sysmon_core.is_missing_io_error({kind: "Io", message: "Permission denied: '/tmp/x: no such file or directory'"}) to be no
    expect sysmon_core.is_missing_io_error({kind: "Io", message: "Failed to open '/x: no such file or directory': Permission denied (os error 13)"}) to be no
    set miss_info to sysmon_core.path_lstat_record(sysmon_core.unique_temp_path("/tmp/tmp-sysmon-never-exists", "t"))
    expect miss_info.ok to be yes
    expect miss_info.exists to be no
    expect miss_info.message to be ""
    set miss_long to "tests/fixtures/"
    while length(miss_long) < 310
        set miss_long to miss_long + "a"
    end
    set miss_error to sysmon_core.path_lstat_record(miss_long)
    expect miss_error.ok to be no
    expect miss_error.exists to be no
end
test "sysmon hardening: malformed UTF-8 sequences and expanded format controls are rejected"
    import sysmon_core
    expect sysmon_core.utf8_sequence_codepoint([]) to be -1
    expect sysmon_core.utf8_sequence_codepoint([65]) to be 65
    expect sysmon_core.utf8_sequence_codepoint([194]) to be -1
    expect sysmon_core.utf8_sequence_codepoint([194, 65]) to be -1
    expect sysmon_core.utf8_sequence_codepoint([192, 128]) to be -1
    expect sysmon_core.utf8_sequence_codepoint([193, 191]) to be -1
    expect sysmon_core.utf8_sequence_codepoint([224, 128, 128]) to be -1
    expect sysmon_core.utf8_sequence_codepoint([237, 159, 191]) to be 55295
    expect sysmon_core.utf8_sequence_codepoint([237, 160, 128]) to be -1
    expect sysmon_core.utf8_sequence_codepoint([240, 143, 191, 191]) to be -1
    expect sysmon_core.utf8_sequence_codepoint([244, 143, 191, 191]) to be 1114111
    expect sysmon_core.utf8_sequence_codepoint([244, 144, 128, 128]) to be -1
    expect sysmon_core.utf8_sequence_codepoint([245, 128, 128, 128]) to be -1
    expect sysmon_core.utf8_sequence_codepoint([240, 144, 128, 128]) to be 65536
    expect sysmon_core.utf8_sequence_codepoint([226, 130, 172]) to be 8364
    expect sysmon_core.utf8_sequence_codepoint([240, 144, 128, 128, 128]) to be -1
    expect sysmon_core.utf8_sequence_codepoint(["65"]) to be -1
    expect sysmon_core.utf8_sequence_codepoint([65.5]) to be -1
    expect sysmon_core.utf8_sequence_codepoint(["194", "128"]) to be -1
    expect sysmon_core.utf8_sequence_codepoint([194, 128.5]) to be -1
    expect sysmon_core.path_raw_bytes_valid(["65"], "test").ok to be no
    expect sysmon_core.path_raw_bytes_valid([65.5], "test").ok to be no
    expect sysmon_core.path_raw_bytes_valid([65], "test").ok to be yes
    expect sysmon_core.utf8_codepoint_char("漢") to be 28450
    expect sysmon_core.utf8_codepoint_char("ab") to be -1
    expect sysmon_core.utf8_codepoint_char("") to be -1
    expect sysmon_core.display_codepoint_safe(0) to be no
    expect sysmon_core.display_codepoint_safe(31) to be no
    expect sysmon_core.display_codepoint_safe(127) to be no
    expect sysmon_core.display_codepoint_safe(159) to be no
    expect sysmon_core.display_codepoint_safe(55296) to be no
    expect sysmon_core.display_codepoint_safe(57343) to be no
    expect sysmon_core.display_codepoint_safe(1114112) to be no
    expect sysmon_core.display_codepoint_safe(65.5) to be no
    expect sysmon_core.display_codepoint_safe("65") to be no
    expect sysmon_core.display_codepoint_safe(69821) to be no
    expect sysmon_core.display_codepoint_safe(69837) to be no
    expect sysmon_core.display_codepoint_safe(78896) to be no
    expect sysmon_core.display_codepoint_safe(78911) to be no
    expect sysmon_core.display_codepoint_safe(113824) to be no
    expect sysmon_core.display_codepoint_safe(113827) to be no
    expect sysmon_core.display_codepoint_safe(119155) to be no
    expect sysmon_core.display_codepoint_safe(119162) to be no
    expect sysmon_core.display_codepoint_safe(917504) to be no
    expect sysmon_core.display_codepoint_safe(917631) to be no
    expect sysmon_core.display_codepoint_safe(917760) to be no
    expect sysmon_core.display_codepoint_safe(917999) to be no
    expect sysmon_core.display_codepoint_safe(69820) to be yes
    expect sysmon_core.display_codepoint_safe(78912) to be yes
    expect sysmon_core.sanitize_display("\u0600", 10) to be "?"
    expect sysmon_core.sanitize_display("\u061c", 10) to be "?"
    expect sysmon_core.sanitize_display("\u06dd", 10) to be "?"
    expect sysmon_core.sanitize_display("\u070f", 10) to be "?"
    expect sysmon_core.sanitize_display("\u08e2", 10) to be "?"
    expect sysmon_core.sanitize_display("\u180e", 10) to be "?"
    expect sysmon_core.sanitize_display("\u200d", 10) to be "?"
    expect sysmon_core.sanitize_display("\u2060", 10) to be "?"
    expect sysmon_core.sanitize_display("\u206f", 10) to be "?"
    expect sysmon_core.sanitize_display("\ufff9", 10) to be "?"
    expect sysmon_core.sanitize_display("\ufffb", 10) to be "?"
end
test "sysmon hardening: v2 checkpoint HMAC requires the secret key and rejects forged, truncated and replayed frames"
    import sysmon_core
    set isor9_state to ""
    set isor9_state_tp to ""
    set ck_path to ""
    set ck_path_tp to ""
    try
        set isor9_state to sysmon_core.unique_temp_path("/tmp/tmp-sysmon-r9-state", "t")
        set isor9_state_tp to text.slice(isor9_state, 5, length(isor9_state) - 5)
        set isor9_key to isor9_state + ".key"
        set ck_key_a to "0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef"
        set ck_key_b to "fedcba9876543210fedcba9876543210fedcba9876543210fedcba9876543210"
        set ck_body to "{\"version\":1,\"payload\":{\"session\":\"original\"}}"
        set ck_frame_a to sysmon_core.format_checkpoint_body_with_key(ck_body, ck_key_a)
        expect text.starts_with(ck_frame_a, "sysmon-ckpt-v2 ") to be yes
        expect sysmon_core.decode_checkpoint_line_with_key(ck_frame_a, yes, ck_key_a).ok to be yes
        set ck_wrong_key to sysmon_core.decode_checkpoint_line_with_key(ck_frame_a, yes, ck_key_b)
        expect ck_wrong_key.ok to be no
        expect text.contains(ck_wrong_key.message, "checksum") to be yes
        set ck_unkeyed_line to "sysmon-ckpt-v2 " + hash_sha256(ck_body) + " " + ck_body
        expect sysmon_core.decode_checkpoint_line_with_key(ck_unkeyed_line, yes, ck_key_a).ok to be no
        set ck_tampered_body to text.replace(ck_body, "original", "forged")
        set ck_forged_line to text.replace(ck_frame_a, ck_body, ck_tampered_body)
        expect sysmon_core.decode_checkpoint_line_with_key(ck_forged_line, yes, ck_key_a).ok to be no
        set ck_truncated to text.slice(ck_frame_a, 0, length(ck_frame_a) - 12)
        expect sysmon_core.decode_checkpoint_line_with_key(ck_truncated, yes, ck_key_a).ok to be no
        expect sysmon_core.decode_checkpoint_line_with_key(ck_frame_a, yes, nothing).ok to be no
        expect sysmon_core.format_checkpoint_body_with_key(ck_body, "") to be ""
        expect sysmon_core.checkpoint_set_path_overrides(isor9_state, isor9_key).ok to be yes
        set ck_path to sysmon_core.unique_temp_path("/tmp/tmp-sysmon-replay.ckpt", "t")
        set ck_path_tp to text.slice(ck_path, 5, length(ck_path) - 5)
        set ck_prefix to text.slice(ck_path, 5, length(ck_path) - 5)
        for each ck_name in path.list("/tmp")
            if text.starts_with(ck_name, ck_prefix) then
                files.delete("/tmp/" + ck_name)
            end
        end
        set ck_options to {interval: 1, sort_field: "cpu", sort_desc: yes, page_size: 15}
        set ck_history to sysmon_core.initial_history(3)
        set ck_history.session to "first"
        expect sysmon_core.save_checkpoint(ck_path, ck_history, ck_options).ok to be yes
        set ck_first_line to files.read(ck_path)
        set ck_history2 to sysmon_core.initial_history(3)
        set ck_history2.session to "second"
        expect sysmon_core.save_checkpoint(ck_path, ck_history2, ck_options).ok to be yes
        files.write(ck_path, ck_first_line)
        set ck_replay to sysmon_core.read_checkpoint(ck_path)
        expect ck_replay.ok to be no
        expect text.contains(ck_replay.message, "stale") to be yes
        files.write(ck_path, text.slice(ck_first_line, 0, 20))
        set ck_broken to sysmon_core.read_checkpoint(ck_path)
        expect ck_broken.ok to be no
        for each ck_name in path.list("/tmp")
            if text.starts_with(ck_name, ck_prefix) then
                files.delete("/tmp/" + ck_name)
            end
        end
    finally
        sysmon_core.checkpoint_clear_path_overrides()
        if isor9_state_tp is not "" or ck_path_tp is not "" then
            for each tpc33_clean_name in path.list("/tmp")
                set tpc33_delete to no
                if isor9_state_tp is not "" and text.starts_with(tpc33_clean_name, isor9_state_tp) then
                    set tpc33_delete to yes
                end
                if ck_path_tp is not "" and text.starts_with(tpc33_clean_name, ck_path_tp) then
                    set tpc33_delete to yes
                end
                if tpc33_delete is yes then
                    files.delete("/tmp/" + tpc33_clean_name)
                end
            end
        end
    end
end
test "sysmon hardening: checkpoint key files fail closed on corruption, symlinks and missing parents"
    import sysmon_core
    set isor10_state to ""
    set isor10_state_tp to ""
    set kf_path to ""
    set kf_path_tp to ""
    try
        set isor10_state to sysmon_core.unique_temp_path("/tmp/tmp-sysmon-r10-state", "t")
        set isor10_state_tp to text.slice(isor10_state, 5, length(isor10_state) - 5)
        set isor10_key to isor10_state + ".key"
        expect sysmon_core.checkpoint_set_path_overrides(isor10_state, isor10_key).ok to be yes
        set kf_path to sysmon_core.unique_temp_path("/tmp/tmp-sysmon-keyfile.key", "t")
        set kf_path_tp to text.slice(kf_path, 5, length(kf_path) - 5)
        if files.exists(kf_path) is yes then
            files.delete(kf_path)
        end
        set kf_created to sysmon_core.checkpoint_integrity_key_from(kf_path)
        expect length(kf_created) to be 64
        expect sysmon_core.is_lower_hex_64(kf_created) to be yes
        expect files.exists(kf_path) to be yes
        expect sysmon_core.checkpoint_integrity_key_from(kf_path) to be kf_created
        files.write(kf_path, "not-a-hex-key\n")
        expect sysmon_core.checkpoint_integrity_key_from(kf_path) to be ""
        files.write(kf_path, "ABCDEF0123456789ABCDEF0123456789ABCDEF0123456789ABCDEF0123456789\n")
        expect sysmon_core.checkpoint_integrity_key_from(kf_path) to be ""
        files.write(kf_path, text.slice(kf_created, 0, 63) + "\n")
        expect sysmon_core.checkpoint_integrity_key_from(kf_path) to be ""
        files.write(kf_path, kf_created + "\nextra\n")
        expect sysmon_core.checkpoint_integrity_key_from(kf_path) to be ""
        files.write(kf_path, kf_created + "\r\n")
        expect sysmon_core.checkpoint_integrity_key_from(kf_path) to be kf_created
        files.delete(kf_path)
        expect sysmon_core.checkpoint_integrity_key_from("modules/sysmon_core.rb") to be ""
        expect sysmon_core.checkpoint_integrity_key_from("tests/fixtures") to be ""
        expect sysmon_core.checkpoint_integrity_key_from("tests/fixtures/../fixtures/key") to be ""
        expect sysmon_core.checkpoint_integrity_key_from("tests/fixtures/no-such-sysmon-dir/key") to be ""
        expect sysmon_core.checkpoint_integrity_key_from("") to be ""
    finally
        sysmon_core.checkpoint_clear_path_overrides()
        if isor10_state_tp is not "" or kf_path_tp is not "" then
            for each tpc34_clean_name in path.list("/tmp")
                set tpc34_delete to no
                if isor10_state_tp is not "" and text.starts_with(tpc34_clean_name, isor10_state_tp) then
                    set tpc34_delete to yes
                end
                if kf_path_tp is not "" and text.starts_with(tpc34_clean_name, kf_path_tp) then
                    set tpc34_delete to yes
                end
                if tpc34_delete is yes then
                    files.delete("/tmp/" + tpc34_clean_name)
                end
            end
        end
    end
end
test "sysmon hardening: constant-time helper and HMAC match known vectors"
    import sysmon_core
    // Known-answer vectors for pure-Redblue hmac_sha256_bytes/hmac_sha256_text
    // (src/modules/sysmon_core.rb) from RFC 4231 section 4 and independent SHA-256.
    expect sysmon_core.hmac_xor_byte(0, 0) to be 0
    expect sysmon_core.hmac_xor_byte(255, 255) to be 0
    expect sysmon_core.hmac_xor_byte(0, 255) to be 255
    expect sysmon_core.hmac_xor_byte(170, 85) to be 255
    expect sysmon_core.hmac_xor_byte(15, 240) to be 255
    set hv_key to bytes.text([11, 11, 11, 11, 11, 11, 11, 11, 11, 11, 11, 11, 11, 11, 11, 11, 11, 11, 11, 11])
    expect sysmon_core.hmac_sha256_text(hv_key, "Hi There") to be "b0344c61d8db38535ca8afceaf0bf12b881dc200c9833da726e9376c2e32cff7"
    set hv_long to ""
    while length(hv_long) < 100
        set hv_long to hv_long + "a"
    end
    expect sysmon_core.hmac_sha256_text(hv_long, "test") to be "f749a6fcf4e5c29689f1b46f079bd2385e17f4e5c1495837ed03308dfa4a5d7f"
    expect sysmon_core.secure_text_equal("same", "same") to be yes
    expect sysmon_core.secure_text_equal("same", "sane") to be no
    expect sysmon_core.secure_text_equal("same", "same!") to be no
    expect sysmon_core.secure_text_equal("same", nothing) to be no
end
test "sysmon hardening: exclusive staging refuses existing files and symlink candidates"
    import sysmon_core
    set st_path to ""
    set st_path_tp to ""
    set st_file_path to ""
    set st_file_path_tp to ""
    try
        set st_path to sysmon_core.unique_temp_path("/tmp/tmp-sysmon-stage-candidate.tmp", "t")
        set st_path_tp to text.slice(st_path, 5, length(st_path) - 5)
        if files.exists(st_path) is yes then
            files.delete(st_path)
        end
        set st_created to sysmon_core.stage_exclusive_candidate(st_path, "hello")
        expect st_created.ok to be yes
        expect files.read(st_path) to be "hello"
        set st_again to sysmon_core.stage_exclusive_candidate(st_path, "overwrite")
        expect st_again.ok to be no
        expect text.contains(st_again.message, "already exists") to be yes
        expect files.read(st_path) to be "hello"
        files.delete(st_path)
        set st_symlink to sysmon_core.stage_exclusive_candidate("modules/sysmon_core.rb", "evil")
        expect st_symlink.ok to be no
        expect text.contains(st_symlink.message, "symbolic link") to be yes
        expect text.contains(files.read("modules/sysmon_core.rb"), "Sysmon core") to be yes
        expect sysmon_core.stage_exclusive_candidate("", "x").ok to be no
        set st_base_bad to sysmon_core.stage_exclusive_file("tests/fixtures/../fixtures/x", "x", "tmp")
        expect st_base_bad.ok to be no
        expect text.contains(st_base_bad.message, "parent traversal") to be yes
        set st_file_path to sysmon_core.unique_temp_path("/tmp/tmp-sysmon-stage-file.ckpt", "t")
        set st_file_path_tp to text.slice(st_file_path, 5, length(st_file_path) - 5)
        set st_staged to sysmon_core.stage_exclusive_file(st_file_path, "content", "tmp")
        expect st_staged.ok to be yes
        expect files.read(st_staged.path) to be "content"
        files.delete(st_staged.path)
    finally
        if st_path_tp is not "" or st_file_path_tp is not "" then
            for each tpc36_clean_name in path.list("/tmp")
                set tpc36_delete to no
                if st_path_tp is not "" and text.starts_with(tpc36_clean_name, st_path_tp) then
                    set tpc36_delete to yes
                end
                if st_file_path_tp is not "" and text.starts_with(tpc36_clean_name, st_file_path_tp) then
                    set tpc36_delete to yes
                end
                if tpc36_delete is yes then
                    files.delete("/tmp/" + tpc36_clean_name)
                end
            end
        end
    end
end
test "sysmon hardening: lock contention, guards and safe temporary names fail closed"
    import sysmon_core
    set lr_path to ""
    set lr_path_tp to ""
    try
        set lr_path to sysmon_core.unique_temp_path("/tmp/tmp-sysmon-lock-race.lock", "t")
        set lr_path_tp to text.slice(lr_path, 5, length(lr_path) - 5)
        set lr_prefix to text.slice(lr_path, 5, length(lr_path) - 5)
        for each lr_name in path.list("/tmp")
            if text.starts_with(lr_name, lr_prefix) then
                files.delete("/tmp/" + lr_name)
            end
        end
        set lr_root to "tests/fixtures/proc"
        files.write(lr_path + ".tmp", "sentinel\n")
        set lr_first to sysmon_core.acquire_lock(lr_path, 1, "one", lr_root)
        expect lr_first.ok to be yes
        set lr_second to sysmon_core.acquire_lock(lr_path, 2, "two", lr_root)
        expect lr_second.ok to be no
        expect text.contains(lr_second.message, "already running") to be yes
        set lr_wrong_beat to sysmon_core.heartbeat_lock(lr_path, 1, "wrong")
        expect lr_wrong_beat.updated to be no
        files.write(lr_path + ".reclaim", "guard\n")
        set lr_guarded_beat to sysmon_core.heartbeat_lock(lr_path, 1, "one")
        expect lr_guarded_beat.updated to be no
        expect text.contains(lr_guarded_beat.message, "reclaimed") to be yes
        set lr_guarded_release to sysmon_core.release_lock_session(lr_path, 1, "one")
        expect lr_guarded_release.released to be no
        expect text.contains(lr_guarded_release.message, "reclaimed") to be yes
        expect files.exists(lr_path) to be yes
        files.delete(lr_path + ".reclaim")
        set lr_beat to sysmon_core.heartbeat_lock(lr_path, 1, "one")
        expect lr_beat.updated to be yes
        expect lr_beat.beats to be 1
        expect files.read(lr_path + ".tmp") to be "sentinel\n"
        set lr_release to sysmon_core.release_lock_session(lr_path, 1, "one")
        expect lr_release.released to be yes
        expect files.exists(lr_path) to be no
        expect files.read(lr_path + ".tmp") to be "sentinel\n"
        for each lr_name in path.list("/tmp")
            if text.starts_with(lr_name, lr_prefix) then
                files.delete("/tmp/" + lr_name)
            end
        end
    finally
        if lr_path_tp is not "" then
            for each tpc37_clean_name in path.list("/tmp")
                set tpc37_delete to no
                if lr_path_tp is not "" and text.starts_with(tpc37_clean_name, lr_path_tp) then
                    set tpc37_delete to yes
                end
                if tpc37_delete is yes then
                    files.delete("/tmp/" + tpc37_clean_name)
                end
            end
        end
    end
end
test "sysmon hardening: descriptor pinning detects deleted paths and rejects ambiguous fd probes"
    import sysmon_core
    set df_path to ""
    set df_path_tp to ""
    try
        set df_path to sysmon_core.unique_temp_path("/tmp/tmp-sysmon-fd-pin.txt", "t")
        set df_path_tp to text.slice(df_path, 5, length(df_path) - 5)
        if files.exists(df_path) is yes then
            files.delete(df_path)
        end
        files.write(df_path, "pinned\n")
        set df_real to sysmon_core.realpath_text_safe(df_path)
        expect length(df_real) > 0 to be yes
        set df_before to sysmon_core.live_fd_names_quiet()
        set df_handle to files.open_lines(df_real)
        set df_after to sysmon_core.live_fd_names_quiet()
        set df_fd to sysmon_core.new_fd_for_target(df_before, df_after, df_real)
        expect length(df_fd) > 0 to be yes
        set df_fd_path to "/proc/self/fd/" + df_fd
        expect length(sysmon_core.fd_identity_quiet(df_fd_path)) > 0 to be yes
        expect sysmon_core.same_file_safe(df_fd_path, df_path) to be yes
        set df_line to files.next_line(df_handle)
        expect df_line to be "pinned"
        files.delete(df_path)
        expect sysmon_core.path_lstat_record(df_path).exists to be no
        expect sysmon_core.same_file_safe(df_fd_path, df_path) to be no
        expect length(sysmon_core.fd_identity_quiet(df_fd_path)) > 0 to be yes
        sysmon_core.close_handle_quiet(df_handle)
        expect sysmon_core.path_parent_chain_check("modules/sysmon_core.rb").ok to be no
        expect text.contains(sysmon_core.path_parent_chain_check("modules/sysmon_core.rb").message, "symbolic link") to be yes
        expect sysmon_core.read_text_limited("modules/sysmon_core.rb", 100, "source").ok to be no
    finally
        if df_path_tp is not "" then
            for each tpc38_clean_name in path.list("/tmp")
                set tpc38_delete to no
                if df_path_tp is not "" and text.starts_with(tpc38_clean_name, df_path_tp) then
                    set tpc38_delete to yes
                end
                if tpc38_delete is yes then
                    files.delete("/tmp/" + tpc38_clean_name)
                end
            end
        end
    end
end
test "sysmon hardening: display slicing bounds combining-mark floods and hostile widths"
    import sysmon_core
    set sm_marks to "\u0301"
    set sm_round to 0
    while sm_round < 13
        set sm_marks to sm_marks + sm_marks
        set sm_round to sm_round + 1
    end
    expect length(sm_marks) to be 8192
    set sm_one to sysmon_core.sanitize_display(sm_marks, 1)
    expect length(sm_one) <= 1 to be yes
    expect sysmon_core.text_display_width(sm_one) <= 1 to be yes
    set sm_five to sysmon_core.sanitize_display(sm_marks, 5)
    expect length(sm_five) <= 5 to be yes
    expect sysmon_core.text_display_width(sm_five) <= 5 to be yes
    set sm_unlimited to sysmon_core.sanitize_display(sm_marks, 0)
    expect length(sm_unlimited) <= 8192 to be yes
    expect sysmon_core.sanitize_display("e\u0301", 2) to be "e\u0301"
    expect sysmon_core.slice_display_width("abc", 2.9) to be "ab"
    expect sysmon_core.slice_display_width("abc", 0) to be ""
    expect sysmon_core.slice_display_width("abc", -1) to be ""
    expect sysmon_core.slice_display_width("abc", nothing) to be ""
    expect sysmon_core.slice_display_width("abc", "2") to be ""
    expect sysmon_core.slice_display_width("abc", [2]) to be ""
    expect sysmon_core.slice_display_width(nothing, 2) to be ""
    expect sysmon_core.slice_display_width("漢字", 3) to be "漢"
    set sm_slice_one to sysmon_core.slice_display_width(sm_marks, 1)
    expect length(sm_slice_one) <= 1 to be yes
    set sm_slice_many to sysmon_core.slice_display_width(sm_marks, 50)
    expect length(sm_slice_many) <= 4 to be yes
    set sm_slice_mixed to sysmon_core.slice_display_width("a" + sm_marks, 10)
    expect length(sm_slice_mixed) <= 5 to be yes
    expect text.starts_with(sm_slice_mixed, "a") to be yes
end
test "sysmon hardening: non-ASCII keys, paths and trailing control bytes slice safely"
    import sysmon_core
    set isor11_state to ""
    set isor11_state_tp to ""
    try
        set isor11_state to sysmon_core.unique_temp_path("/tmp/tmp-sysmon-r11-state", "t")
        set isor11_state_tp to text.slice(isor11_state, 5, length(isor11_state) - 5)
        set isor11_key to isor11_state + ".key"
        expect sysmon_core.checkpoint_set_path_overrides(isor11_state, isor11_key).ok to be yes
        set ua_kv to sysmon_core.split_key_value("é:x")
        expect ua_kv.key to be "é"
        expect ua_kv.value to be "x"
        set ua_kv_space to sysmon_core.split_key_value("é: x ")
        expect ua_kv_space.key to be "é"
        expect ua_kv_space.value to be "x"
        set ua_kv_multi to sysmon_core.split_key_value("ékey: valué: more")
        expect ua_kv_multi.key to be "ékey"
        expect ua_kv_multi.value to be "valué: more"
        set ua_path to "/tmp/é/ckpt"
        set ua_padded to sysmon_core.path_text_valid(" " + ua_path + " ", "fixture")
        expect ua_padded.ok to be no
        expect sysmon_core.path_text_valid(ua_path, "fixture").path to be ua_path
        expect sysmon_core.canonical_path_key(ua_path) to be ua_path
        expect sysmon_core.path_identity_equal(ua_path, "/tmp/é/./ckpt") to be yes
        set ua_read to sysmon_core.read_text_limited(ua_path, 100, "checkpoint")
        expect ua_read.ok to be no
        set ua_ctrl_tail to "tests/fixtures/proc/stat" + bytes.text([7])
        set ua_tail_read to sysmon_core.read_text_limited(ua_ctrl_tail, 100, "stat")
        expect ua_tail_read.ok to be no
        expect text.contains(ua_tail_read.message, "control") to be yes
        set ua_options to {interval: 1, sort_field: "cpu", sort_desc: yes, page_size: 15}
        set ua_payload to sysmon_core.checkpoint_payload(sysmon_core.initial_history(3), ua_options)
        set ua_tail_write to sysmon_core.write_checkpoint(ua_ctrl_tail, ua_payload)
        expect ua_tail_write.ok to be no
        expect text.contains(ua_tail_write.message, "control") to be yes
        set ua_c1_path to "tests/fixtures/" + "\u0085" + "x"
        set ua_c1 to sysmon_core.path_text_valid(ua_c1_path, "fixture")
        expect ua_c1.ok to be no
        expect text.contains(ua_c1.message, "control") to be yes
        set ua_nontext to sysmon_core.path_text_valid({bad: "path"}, "fixture")
        expect ua_nontext.ok to be no
        expect text.contains(ua_nontext.message, "no fixture path given") to be yes
        expect sysmon_core.read_text_limited("tests/fixtures/proc/stat" + bytes.text([10]), 100, "stat").ok to be no
    finally
        sysmon_core.checkpoint_clear_path_overrides()
        if isor11_state_tp is not "" then
            for each tpc40_clean_name in path.list("/tmp")
                set tpc40_delete to no
                if isor11_state_tp is not "" and text.starts_with(tpc40_clean_name, isor11_state_tp) then
                    set tpc40_delete to yes
                end
                if tpc40_delete is yes then
                    files.delete("/tmp/" + tpc40_clean_name)
                end
            end
        end
    end
end
test "sysmon hardening: directory anchors and path checks fail closed on unsafe targets"
    import sysmon_core
    set da_caps to sysmon_core.path_race_capabilities()
    expect da_caps.ok to be yes
    expect da_caps.blocked_by_core to be yes
    expect da_caps.blocker to be "SYS-010"
    expect da_caps.descriptor_anchored_validation to be yes
    expect da_caps.descriptor_anchored_listing to be yes
    expect da_caps.descriptor_anchored_read to be yes
    expect da_caps.o_nonblock to be no
    expect da_caps.path_based_open to be yes
    expect da_caps.swapped_fifo_can_block to be yes
    expect da_caps.fifo_swap_gated to be yes
    expect da_caps.fifo_swap_availability_risk to be yes
    expect da_caps.final_component_open_gate to be yes
    expect da_caps.release_blocker to be yes
    expect da_caps.release_blocked to be yes
    expect da_caps.release_ready to be no
    expect da_caps.race_free to be no
    set da_stat_meta to sysmon_core.path_lstat_record("tests/fixtures/proc/stat")
    set da_gate_ok to sysmon_core.path_final_component_open_gate("tests/fixtures/proc/stat", sysmon_core.realpath_text_safe("tests/fixtures/proc/stat"), da_stat_meta.stat.size)
    expect da_gate_ok.ok to be yes
    set da_gate_dir to sysmon_core.path_final_component_open_gate("tests/fixtures/proc", sysmon_core.realpath_text_safe("tests/fixtures/proc"), nothing)
    expect da_gate_dir.ok to be no
    set da_gate_dev to sysmon_core.path_final_component_open_gate("/dev/null", sysmon_core.realpath_text_safe("/dev/null"), nothing)
    expect da_gate_dev.ok to be no
    expect sysmon_core.read_text_limited("/dev/null", 100, "device").ok to be no
    set da_missing to sysmon_core.path_refuses_symlink("tests/fixtures/no-such-dir/state.ckpt")
    expect da_missing.ok to be yes
    expect da_missing.exists to be no
    set da_list to sysmon_core.list_directory_bounded_with("tests/fixtures/proc", 20, no)
    expect da_list.ok to be yes
    expect da_list.count > 0 to be yes
    expect sysmon_core.list_directory_bounded_with("tests/fixtures/proc/stat", 20, no).ok to be no
    expect sysmon_core.list_directory_bounded_with("modules/sysmon_core.rb", 20, no).ok to be no
    expect sysmon_core.path_refuses_symlink("modules/sysmon_core.rb").ok to be no
end

test "sysmon hardening: lock payloads reject oversize and deep nesting before parsing"
    import sysmon_core
    set lb_path to ""
    set lb_path_tp to ""
    try
        set lb_path to sysmon_core.unique_temp_path("/tmp/tmp-sysmon-lock-bounds.lock", "t")
        set lb_path_tp to text.slice(lb_path, 5, length(lb_path) - 5)
        if files.exists(lb_path) is yes then
            files.delete(lb_path)
        end
        set lb_big to ""
        set lb_round to 0
        while lb_round < 5000
            set lb_big to lb_big + "x"
            set lb_round to lb_round + 1
        end
        files.write(lb_path, lb_big)
        set lb_big_read to sysmon_core.read_lock(lb_path)
        expect lb_big_read.ok to be no
        expect text.contains(lb_big_read.message, "too large") to be yes
        set lb_deep to "{\"a\":"
        set lb_round to 0
        while lb_round < 20
            set lb_deep to lb_deep + "["
            set lb_round to lb_round + 1
        end
        set lb_deep to lb_deep + "0"
        set lb_round to 0
        while lb_round < 20
            set lb_deep to lb_deep + "]"
            set lb_round to lb_round + 1
        end
        set lb_deep to lb_deep + "}"
        files.write(lb_path, lb_deep)
        set lb_deep_read to sysmon_core.read_lock(lb_path)
        expect lb_deep_read.ok to be no
        expect text.contains(lb_deep_read.message, "deeply nested") to be yes
        files.delete(lb_path)
        set lb_moderate to "{\"pid\":1,\"session\":\"s\",\"nested\":[[1]]}"
        expect sysmon_core.json_nesting_bounded(lb_moderate, 16) to be yes
        expect sysmon_core.json_nesting_bounded("{\"x\":\"]\"}", 2) to be yes
        expect sysmon_core.json_nesting_bounded("{\"x\":\"unterminated}", 10) to be no
    finally
        if lb_path_tp is not "" then
            for each tpc42_clean_name in path.list("/tmp")
                set tpc42_delete to no
                if lb_path_tp is not "" and text.starts_with(tpc42_clean_name, lb_path_tp) then
                    set tpc42_delete to yes
                end
                if tpc42_delete is yes then
                    files.delete("/tmp/" + tpc42_clean_name)
                end
            end
        end
    end
end
test "sysmon hardening: monotonic lock liveness resists forward wall-clock jumps"
    import sysmon_core
    set mw_path to ""
    set mw_path_tp to ""
    try
        set mw_path to sysmon_core.unique_temp_path("/tmp/tmp-sysmon-monotonic-lock.lock", "t")
        set mw_path_tp to text.slice(mw_path, 5, length(mw_path) - 5)
        if files.exists(mw_path) is yes then
            files.delete(mw_path)
        end
        set mw_root to "tests/fixtures/proc"
        set mw_first to sysmon_core.acquire_lock(mw_path, 1, "clock", mw_root)
        expect mw_first.ok to be yes
        set mw_owner to sysmon_core.read_lock(mw_path).owner
        set mw_fresh_uptime to mw_owner.heartbeat_uptime
        set mw_owner.heartbeat to time.now().seconds - 100000
        files.write(mw_path, json.stringify(mw_owner) + "\n")
        set mw_after_jump to sysmon_core.acquire_lock_aged(mw_path, 2, "two", mw_root, 500)
        expect mw_after_jump.ok to be no
        expect text.contains(mw_after_jump.message, "already running") to be yes
        set mw_owner.heartbeat_uptime to mw_fresh_uptime + 100000
        files.write(mw_path, json.stringify(mw_owner) + "\n")
        set mw_future to sysmon_core.acquire_lock_aged(mw_path, 2, "two", mw_root, 500)
        expect mw_future.ok to be yes
        expect sysmon_core.release_lock_session(mw_path, 2, "two").released to be yes
        set mw_owner.heartbeat_uptime to 0
        files.write(mw_path, json.stringify(mw_owner) + "\n")
        set mw_reclaimed to sysmon_core.acquire_lock_aged(mw_path, 2, "two", mw_root, 500)
        expect mw_reclaimed.ok to be no
        expect text.contains(mw_reclaimed.message, "already running") to be yes
        set mw_owner.heartbeat_uptime to nothing
        files.write(mw_path, json.stringify(mw_owner) + "\n")
        set mw_unknown to sysmon_core.acquire_lock_aged(mw_path, 2, "two", mw_root, 500)
        expect mw_unknown.ok to be no
        expect text.contains(mw_unknown.message, "already running") to be yes
    finally
        if mw_path_tp is not "" then
            for each tpc43_clean_name in path.list("/tmp")
                set tpc43_delete to no
                if mw_path_tp is not "" and text.starts_with(tpc43_clean_name, mw_path_tp) then
                    set tpc43_delete to yes
                end
                if tpc43_delete is yes then
                    files.delete("/tmp/" + tpc43_clean_name)
                end
            end
        end
    end
end
test "sysmon hardening: weak checkpoint keys are rejected and stale replay locks recover"
    import sysmon_core
    set isor12_state to ""
    set isor12_state_tp to ""
    set kw_path to ""
    set kw_path_tp to ""
    try
        set isor12_state to sysmon_core.unique_temp_path("/tmp/tmp-sysmon-r12-state", "t")
        set isor12_state_tp to text.slice(isor12_state, 5, length(isor12_state) - 5)
        set isor12_key to isor12_state + ".key"
        expect sysmon_core.checkpoint_set_path_overrides(isor12_state, isor12_key).ok to be yes
        set kw_zeros to ""
        set kw_round to 0
        while kw_round < 64
            set kw_zeros to kw_zeros + "0"
            set kw_round to kw_round + 1
        end
        expect sysmon_core.checkpoint_key_text_valid("1") to be no
        expect sysmon_core.checkpoint_key_text_valid("short-key") to be no
        expect sysmon_core.checkpoint_key_text_valid(kw_zeros) to be no
        expect sysmon_core.checkpoint_key_text_valid("0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef") to be yes
        set kw_path to sysmon_core.unique_temp_path("/tmp/tmp-sysmon-weak.key", "t")
        set kw_path_tp to text.slice(kw_path, 5, length(kw_path) - 5)
        files.write(kw_path, kw_zeros + "\n")
        expect sysmon_core.checkpoint_integrity_key_from(kw_path) to be ""
        files.delete(kw_path)
        set kw_lock_path to sysmon_core.checkpoint_state_lock_path()
        if files.exists(kw_lock_path) is yes then
            files.delete(kw_lock_path)
        end
        if files.exists(kw_lock_path + ".reclaim") is yes then
            files.delete(kw_lock_path + ".reclaim")
        end
        files.write(kw_lock_path, "1\n")
        set kw_rejected to sysmon_core.checkpoint_state_lock_acquire()
        expect kw_rejected.ok to be no
        expect text.contains(kw_rejected.message, "invalid lock") to be yes
        expect files.exists(kw_lock_path) to be yes
        files.delete(kw_lock_path)
        set kw_recovered to sysmon_core.checkpoint_state_lock_acquire()
        expect kw_recovered.ok to be yes
        expect sysmon_core.read_lock(kw_lock_path).ok to be yes
        sysmon_core.checkpoint_state_lock_release(kw_lock_path)
        expect files.exists(kw_lock_path) to be no
    finally
        sysmon_core.checkpoint_clear_path_overrides()
        if isor12_state_tp is not "" or kw_path_tp is not "" then
            for each tpc44_clean_name in path.list("/tmp")
                set tpc44_delete to no
                if isor12_state_tp is not "" and text.starts_with(tpc44_clean_name, isor12_state_tp) then
                    set tpc44_delete to yes
                end
                if kw_path_tp is not "" and text.starts_with(tpc44_clean_name, kw_path_tp) then
                    set tpc44_delete to yes
                end
                if tpc44_delete is yes then
                    files.delete("/tmp/" + tpc44_clean_name)
                end
            end
        end
    end
end
test "sysmon hardening: capacity trim is linear for large checkpoints"
    import sysmon_core
    set isor13_state to ""
    set isor13_state_tp to ""
    set ct_path to ""
    set ct_path_tp to ""
    try
        set isor13_state to sysmon_core.unique_temp_path("/tmp/tmp-sysmon-r13-state", "t")
        set isor13_state_tp to text.slice(isor13_state, 5, length(isor13_state) - 5)
        set isor13_key to isor13_state + ".key"
        expect sysmon_core.checkpoint_set_path_overrides(isor13_state, isor13_key).ok to be yes
        set ct_path to sysmon_core.unique_temp_path("/tmp/tmp-sysmon-capacity.ckpt", "t")
        set ct_path_tp to text.slice(ct_path, 5, length(ct_path) - 5)
        set ct_prefix to text.slice(ct_path, 5, length(ct_path) - 5)
        for each ct_name in path.list("/tmp")
            if text.starts_with(ct_name, ct_prefix) then
                files.delete("/tmp/" + ct_name)
            end
        end
        set ct_history to sysmon_core.initial_history(10000)
        set ct_samples to []
        set ct_round to 1
        while ct_round <= 10000
            set ct_samples to push(ct_samples, {epoch: ct_round, time_text: "12:00:00", cpu_usage: 1, mem_percent: 2, used: 3, total: 4, processes: 5, degraded: no})
            set ct_round to ct_round + 1
        end
        set ct_history.samples to ct_samples
        set ct_save_options to {interval: 1, sort_field: "cpu", sort_desc: yes, page_size: 15, capacity: 10000}
        expect sysmon_core.save_checkpoint(ct_path, ct_history, ct_save_options).ok to be yes
        set ct_options to {interval: 1, sort_field: "cpu", sort_desc: yes, page_size: 15, history: ct_path, capacity: 1, capacity_explicit: yes, proc_root: "tests/fixtures/proc"}
        set ct_start to time.now().nanoseconds
        set ct_opened to sysmon_core.open_history(ct_options)
        set ct_elapsed_ms to (time.now().nanoseconds - ct_start) / 1000000
        expect length(ct_opened.history.samples) to be 1
        expect ct_opened.history.samples[0].epoch to be 10000
        expect ct_elapsed_ms < 5000 to be yes
        for each ct_name in path.list("/tmp")
            if text.starts_with(ct_name, ct_prefix) then
                files.delete("/tmp/" + ct_name)
            end
        end
    finally
        sysmon_core.checkpoint_clear_path_overrides()
        if isor13_state_tp is not "" or ct_path_tp is not "" then
            for each tpc45_clean_name in path.list("/tmp")
                set tpc45_delete to no
                if isor13_state_tp is not "" and text.starts_with(tpc45_clean_name, isor13_state_tp) then
                    set tpc45_delete to yes
                end
                if ct_path_tp is not "" and text.starts_with(tpc45_clean_name, ct_path_tp) then
                    set tpc45_delete to yes
                end
                if tpc45_delete is yes then
                    files.delete("/tmp/" + tpc45_clean_name)
                end
            end
        end
    end
end

test "sysmon hardening: exact max_bytes and unterminated line accounting"
    import sysmon_core
    set em_a to ""
    set em_a_tp to ""
    set em_b to ""
    set em_b_tp to ""
    set em_c to ""
    set em_c_tp to ""
    try
        set em_a to sysmon_core.unique_temp_path("/tmp/tmp-sysmon-exact-a.txt", "t")
        set em_a_tp to text.slice(em_a, 5, length(em_a) - 5)
        set em_b to sysmon_core.unique_temp_path("/tmp/tmp-sysmon-exact-b.txt", "t")
        set em_b_tp to text.slice(em_b, 5, length(em_b) - 5)
        set em_c to sysmon_core.unique_temp_path("/tmp/tmp-sysmon-exact-c.txt", "t")
        set em_c_tp to text.slice(em_c, 5, length(em_c) - 5)
        files.write(em_a, "abc")
        set em_read_a to sysmon_core.read_text_limited(em_a, 3, "line")
        expect em_read_a.ok to be yes
        expect em_read_a.text to be "abc"
        expect sysmon_core.read_text_limited(em_a, 2, "line").ok to be no
        files.write(em_b, "abc\n")
        expect sysmon_core.read_text_limited(em_b, 3, "line").ok to be no
        set em_read_b to sysmon_core.read_text_limited(em_b, 4, "line")
        expect em_read_b.ok to be yes
        expect em_read_b.text to be "abc"
        files.write(em_c, "漢")
        set em_read_c to sysmon_core.read_text_limited(em_c, 3, "line")
        expect em_read_c.ok to be yes
        expect em_read_c.text to be "漢"
        expect sysmon_core.read_text_limited(em_c, 2, "line").ok to be no
        files.write(em_c, "漢\n")
        expect sysmon_core.read_text_limited(em_c, 3, "line").ok to be no
        expect sysmon_core.read_text_limited(em_c, 4, "line").ok to be yes
        files.write(em_a, "abc")
        set em_proc to sysmon_core.read_proc_text_limited(em_a, 3, "line", nothing, 3)
        expect em_proc.ok to be yes
        expect em_proc.text to be "abc"
        files.delete(em_a)
        files.delete(em_b)
        files.delete(em_c)
    finally
        if em_a_tp is not "" or em_b_tp is not "" or em_c_tp is not "" then
            for each tpc46_clean_name in path.list("/tmp")
                set tpc46_delete to no
                if em_a_tp is not "" and text.starts_with(tpc46_clean_name, em_a_tp) then
                    set tpc46_delete to yes
                end
                if em_b_tp is not "" and text.starts_with(tpc46_clean_name, em_b_tp) then
                    set tpc46_delete to yes
                end
                if em_c_tp is not "" and text.starts_with(tpc46_clean_name, em_c_tp) then
                    set tpc46_delete to yes
                end
                if tpc46_delete is yes then
                    files.delete("/tmp/" + tpc46_clean_name)
                end
            end
        end
    end
end
test "sysmon hardening: pure parser and display helpers bound oversized inputs"
    import sysmon_core
    expect length(sysmon_core.parser_text_bounded("abcdefghij", 4)) to be 4
    expect sysmon_core.bounded_text_prefix("abcdef", 999999999, 4) to be "abcd"
    expect sysmon_core.bounded_text_prefix("漢漢漢", 10, 4) to be "漢"
    expect sysmon_core.bounded_text_prefix("a漢a", 3, 4) to be "a漢"
    expect sysmon_core.parser_text_bounded("a漢a", 2) to be "a漢"
    set od_source to files.read("modules/sysmon_core.rb")
    set od_big to text.slice(od_source, 0, 12000)
    expect sysmon_core.text_display_width(od_big) to be 10000
    expect length(sysmon_core.sanitize_display(od_big, 0)) to be 10000
    expect length(sysmon_core.slice_display_width(od_big, 10001)) <= 10000 to be yes
    expect sysmon_core.parse_loadavg(od_big + "\n").one to be 0
    set od_line to "1 (init) S " + od_source
    expect sysmon_core.parse_process_stat(1, od_line) to be nothing
    expect sysmon_core.parse_meminfo(od_big).total to be 0
    set od_args to []
    set od_k to 0
    while od_k < 1200
        set od_args to push(od_args, "--once")
        set od_k to od_k + 1
    end
    set od_parsed to sysmon_core.parse_args(od_args)
    expect text.contains(text.join(od_parsed.errors, ";"), "too many arguments") to be yes
    set od_long_arg to sysmon_core.parse_args(["--filter=" + od_source])
    expect length(od_long_arg.errors) > 0 to be yes
end
test "sysmon hardening: whitespace-padded path identities never alias"
    import sysmon_core
    set wp_path to "tests/fixtures/proc/stat"
    expect sysmon_core.path_text_valid(" " + wp_path, "fixture").ok to be no
    expect sysmon_core.path_text_valid(wp_path + " ", "fixture").ok to be no
    expect sysmon_core.path_text_valid(wp_path + "\t", "fixture").ok to be no
    expect sysmon_core.canonical_path_key(" " + wp_path) to be ""
    expect sysmon_core.path_identity_equal(wp_path, wp_path) to be yes
    expect sysmon_core.read_text_limited(" " + wp_path, 100, "stat").ok to be no
end
test "sysmon hardening: HMAC SHA-256 matches RFC 4231 vectors including long keys"
    import sysmon_core
    // Fixed RFC 4231 section 4 test cases (not self-comparison): the expected
    // digests below anchor the pure-Redblue HMAC implementation in
    // src/modules/sysmon_core.rb against standard HMAC-SHA-256.
    set rf_key20 to []
    set rf_i to 0
    while rf_i < 20
        set rf_key20 to push(rf_key20, 11)
        set rf_i to rf_i + 1
    end
    expect sysmon_core.hmac_sha256_bytes(rf_key20, bytes.from_text("Hi There")) to be "b0344c61d8db38535ca8afceaf0bf12b881dc200c9833da726e9376c2e32cff7"
    expect sysmon_core.hmac_sha256_text("Jefe", "what do ya want for nothing?") to be "5bdcc146bf60754e6a042426089575c75a003f089d2739839dec58b964ec3843"
    set rf_aa20 to []
    set rf_i to 0
    while rf_i < 20
        set rf_aa20 to push(rf_aa20, 170)
        set rf_i to rf_i + 1
    end
    set rf_dd50 to []
    set rf_i to 0
    while rf_i < 50
        set rf_dd50 to push(rf_dd50, 221)
        set rf_i to rf_i + 1
    end
    expect sysmon_core.hmac_sha256_bytes(rf_aa20, rf_dd50) to be "773ea91e36800e46854db8ebd09181a72959098b3ef8c122d9635514ced565fe"
    set rf_25 to []
    set rf_i to 1
    while rf_i <= 25
        set rf_25 to push(rf_25, rf_i)
        set rf_i to rf_i + 1
    end
    set rf_cd50 to []
    set rf_i to 0
    while rf_i < 50
        set rf_cd50 to push(rf_cd50, 205)
        set rf_i to rf_i + 1
    end
    expect sysmon_core.hmac_sha256_bytes(rf_25, rf_cd50) to be "82558a389a443c0ea4cc819899f2083a85f0faa3e578f8077a2e3ff46729665b"
    set rf_aa131 to []
    set rf_i to 0
    while rf_i < 131
        set rf_aa131 to push(rf_aa131, 170)
        set rf_i to rf_i + 1
    end
    expect sysmon_core.hmac_sha256_bytes(rf_aa131, bytes.from_text("Test Using Larger Than Block-Size Key - Hash Key First")) to be "60e431591ee0b67f0d8a26aacbf5b77f8e0bc6213728c5140546040f0ee37f54"
    expect sysmon_core.hmac_sha256_bytes(rf_aa131, bytes.from_text("This is a test using a larger than block-size key and a larger than block-size data. The key needs to be hashed before being used by the HMAC algorithm.")) to be "9b09ffa71b942fcb27635fbcd5b0e944bfdc63644f0713938a7f51535c3a35e2"
    expect sysmon_core.hmac_sha256_bytes([], bytes.from_text("x")) to be ""
    expect sysmon_core.hmac_sha256_bytes([256], bytes.from_text("x")) to be ""
    expect sysmon_core.hmac_sha256_text("", "x") to be ""
end
test "sysmon hardening: checkpoint numeric bounds reject zero-total overflow and huge loads"
    import sysmon_core
    set nb_base to {epoch: 1, time_text: "12:00:00", cpu_usage: 0, mem_percent: 0, used: 0, total: 0, processes: 0, degraded: no}
    expect sysmon_core.sample_valid(nb_base) to be yes
    set nb_zero_used to {epoch: 1, time_text: "12:00:00", cpu_usage: 0, mem_percent: 0, used: 9007199254740991, total: 0, processes: 0, degraded: no}
    expect sysmon_core.sample_valid(nb_zero_used) to be no
    set nb_zero_used_one to {epoch: 1, time_text: "12:00:00", cpu_usage: 0, mem_percent: 0, used: 1, total: 0, processes: 0, degraded: no}
    expect sysmon_core.sample_valid(nb_zero_used_one) to be no
    set nb_huge_load to {epoch: 1, time_text: "12:00:00", cpu_usage: 0, mem_percent: 0, used: 0, total: 0, processes: 0, degraded: no, load_one: 9007199254740992}
    expect sysmon_core.sample_valid(nb_huge_load) to be no
    set nb_max_load to {epoch: 1, time_text: "12:00:00", cpu_usage: 0, mem_percent: 0, used: 0, total: 0, processes: 0, degraded: no, load_one: 9007199254740991}
    expect sysmon_core.sample_valid(nb_max_load) to be yes
    set nb_huge_uptime to {epoch: 1, time_text: "12:00:00", cpu_usage: 0, mem_percent: 0, used: 0, total: 0, processes: 0, degraded: no, uptime_seconds: 9007199254740992}
    expect sysmon_core.sample_valid(nb_huge_uptime) to be no
    set nb_max_uptime to {epoch: 1, time_text: "12:00:00", cpu_usage: 0, mem_percent: 0, used: 0, total: 0, processes: 0, degraded: no, uptime_seconds: 9007199254740991}
    expect sysmon_core.sample_valid(nb_max_uptime) to be yes
    set nb_uid_ok to {cpu: {total: 1, idle: 1, iowait: 0}, processes: [{pid: 1, cpu_ticks: 0, starttime: 1, uid: 4294967295}]}
    expect sysmon_core.baseline_valid(nb_uid_ok) to be yes
    set nb_uid_neg to {cpu: {total: 1, idle: 1, iowait: 0}, processes: [{pid: 1, cpu_ticks: 0, starttime: 1, uid: -1}]}
    expect sysmon_core.baseline_valid(nb_uid_neg) to be yes
    set nb_uid_high to {cpu: {total: 1, idle: 1, iowait: 0}, processes: [{pid: 1, cpu_ticks: 0, starttime: 1, uid: 4294967296}]}
    expect sysmon_core.baseline_valid(nb_uid_high) to be no
    set nb_uid_low to {cpu: {total: 1, idle: 1, iowait: 0}, processes: [{pid: 1, cpu_ticks: 0, starttime: 1, uid: -2}]}
    expect sysmon_core.baseline_valid(nb_uid_low) to be no
end
test "sysmon hardening: replay metadata and malformed state entries fail closed"
    import sysmon_core
    set isor14_state to ""
    set isor14_state_tp to ""
    try
        set isor14_state to sysmon_core.unique_temp_path("/tmp/tmp-sysmon-r14-state", "t")
        set isor14_state_tp to text.slice(isor14_state, 5, length(isor14_state) - 5)
        set isor14_key to isor14_state + ".key"
        expect sysmon_core.checkpoint_set_path_overrides(isor14_state, isor14_key).ok to be yes
        set rm_nonce to "0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef"
        set rm_history to sysmon_core.initial_history(3)
        set rm_options to {interval: 1, sort_field: "cpu", sort_desc: yes, page_size: 15}
        set rm_good to sysmon_core.checkpoint_payload(rm_history, rm_options)
        expect sysmon_core.checkpoint_valid(rm_good) to be yes
        set rm_no_gen to sysmon_core.checkpoint_payload(rm_history, rm_options)
        set rm_no_gen.generation to nothing
        expect sysmon_core.checkpoint_valid(rm_no_gen) to be no
        set rm_zero_gen to sysmon_core.checkpoint_payload(rm_history, rm_options)
        set rm_zero_gen.generation to 0
        expect sysmon_core.checkpoint_valid(rm_zero_gen) to be no
        set rm_frac_gen to sysmon_core.checkpoint_payload(rm_history, rm_options)
        set rm_frac_gen.generation to 1.5
        expect sysmon_core.checkpoint_valid(rm_frac_gen) to be no
        set rm_no_nonce to sysmon_core.checkpoint_payload(rm_history, rm_options)
        set rm_no_nonce.nonce to nothing
        expect sysmon_core.checkpoint_valid(rm_no_nonce) to be no
        set rm_short_nonce to sysmon_core.checkpoint_payload(rm_history, rm_options)
        set rm_short_nonce.nonce to text.slice(rm_nonce, 0, 63)
        expect sysmon_core.checkpoint_valid(rm_short_nonce) to be no
        set rm_upper_nonce to sysmon_core.checkpoint_payload(rm_history, rm_options)
        set rm_upper_nonce.nonce to "ABCDEF0123456789abcdef0123456789abcdef0123456789abcdef0123456789"
        expect sysmon_core.checkpoint_valid(rm_upper_nonce) to be no
        expect sysmon_core.history_from_payload(rm_no_nonce) is nothing to be yes
        set rm_bad_paths to {ok: yes, missing: no, next_generation: 2, paths: [{path: 7, generation: 1}], message: ""}
        expect sysmon_core.checkpoint_state_serialize(rm_bad_paths) to be ""
        set rm_bad_gen to {ok: yes, missing: no, next_generation: 2, paths: [{path: "/tmp/sysmon-state", generation: -1}], message: ""}
        expect sysmon_core.checkpoint_state_serialize(rm_bad_gen) to be ""
        set rm_bad_empty to {ok: yes, missing: no, next_generation: 2, paths: [{path: "", generation: 1}], message: ""}
        expect sysmon_core.checkpoint_state_serialize(rm_bad_empty) to be ""
        set rm_orig to {ok: yes, missing: no, next_generation: 5, paths: [{path: "/tmp/sysmon-state", generation: 3}], message: ""}
        set rm_updated to sysmon_core.checkpoint_state_set_generation(rm_orig, "/tmp/sysmon-state", 7, no)
        expect rm_updated.paths[0].generation to be 7
        expect rm_orig.paths[0].generation to be 3
        expect rm_orig.next_generation to be 5
        set rm_rewound to sysmon_core.checkpoint_state_set_generation(rm_updated, "/tmp/sysmon-state", 2, yes)
        expect rm_rewound.paths[0].generation to be 2
        expect rm_updated.paths[0].generation to be 7
        set rm_no_rewind to sysmon_core.checkpoint_state_set_generation(rm_updated, "/tmp/sysmon-state", 2, no)
        expect rm_no_rewind.paths[0].generation to be 7
        set rm_bad_state to {ok: yes, missing: no, next_generation: 5, paths: [{path: "/tmp/sysmon-state", generation: 1}, "junk"], message: ""}
        set rm_bad_updated to sysmon_core.checkpoint_state_set_generation(rm_bad_state, "/tmp/sysmon-state2", 1, no)
        expect rm_bad_updated.ok to be no
        expect length(rm_bad_updated.paths) to be 0
        set rm_verify_state to {ok: yes, missing: no, next_generation: 5, paths: [{path: "/tmp/sysmon-state", generation: 3}], message: ""}
        expect sysmon_core.checkpoint_generation_verify_state(rm_verify_state, "/tmp/sysmon-state", 2, no).ok to be no
        expect sysmon_core.checkpoint_generation_verify_state(rm_verify_state, "/tmp/sysmon-state", 2, yes).ok to be yes
    finally
        sysmon_core.checkpoint_clear_path_overrides()
        if isor14_state_tp is not "" then
            for each tpc51_clean_name in path.list("/tmp")
                set tpc51_delete to no
                if isor14_state_tp is not "" and text.starts_with(tpc51_clean_name, isor14_state_tp) then
                    set tpc51_delete to yes
                end
                if tpc51_delete is yes then
                    files.delete("/tmp/" + tpc51_clean_name)
                end
            end
        end
    end
end
test "sysmon hardening: untrusted inputs fail size bounds before trimming or regex"
    import sysmon_core
    set do_key to "0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef"
    set do_chunks to [text.pad("x", 1000000, "x"), text.pad("x", 1000000, "x"), text.pad("x", 1000000, "x"), text.pad("x", 1000000, "x"), text.pad("x", 1000000, "x"), text.pad("x", 1000000, "x")]
    set do_huge to text.join(do_chunks, "")
    set do_huge_bom to "\ufeff" + do_huge + "\r\n"
    set do_result to sysmon_core.decode_checkpoint_line_with_key(do_huge_bom, yes, do_key)
    expect do_result.ok to be no
    expect text.contains(do_result.message, "too large") to be yes
    set do_huge_error to {kind: "Io", message: text.pad("x", 5000, "x") + "': no such file or directory (os error 2)"}
    expect sysmon_core.is_missing_io_error(do_huge_error) to be no
    set do_huge_code to {kind: "Io", code: text.pad("e", 500, "e"), message: "localized"}
    expect sysmon_core.is_missing_io_error(do_huge_code) to be no
    set do_strip_huge to sysmon_core.strip_encoding_noise(do_huge_bom)
    expect do_strip_huge to be ""
end
test "sysmon hardening: key loading is fd-bound and replay lock release is guarded"
    import sysmon_core
    set isor15_state to ""
    set isor15_state_tp to ""
    set kl_key_path to ""
    set kl_key_path_tp to ""
    set kl_lock_path to ""
    set kl_lock_path_tp to ""
    try
        set isor15_state to sysmon_core.unique_temp_path("/tmp/tmp-sysmon-r15-state", "t")
        set isor15_state_tp to text.slice(isor15_state, 5, length(isor15_state) - 5)
        set isor15_key to isor15_state + ".key"
        expect sysmon_core.checkpoint_set_path_overrides(isor15_state, isor15_key).ok to be yes
        expect sysmon_core.checkpoint_key_file_info_valid({ok: yes, exists: yes, symlink: no, stat: {kind: "file", size: 65}}) to be no
        expect sysmon_core.checkpoint_key_file_structure_valid({ok: yes, exists: yes, symlink: no, stat: {kind: "file", size: 65}}) to be yes
        expect sysmon_core.checkpoint_key_file_info_valid({ok: yes, exists: yes, symlink: yes, stat: {kind: "file", size: 65}}) to be no
        expect sysmon_core.checkpoint_key_file_info_valid({ok: yes, exists: yes, symlink: no, stat: {kind: "directory", size: 65}}) to be no
        expect sysmon_core.checkpoint_key_file_info_valid({ok: yes, exists: yes, symlink: no, stat: {kind: "file", size: 0}}) to be no
        expect sysmon_core.checkpoint_key_file_info_valid({ok: yes, exists: yes, symlink: no, stat: {kind: "file", size: 257}}) to be no
        set kl_key_path to sysmon_core.unique_temp_path("/tmp/tmp-sysmon-key-bounds.key", "t")
        set kl_key_path_tp to text.slice(kl_key_path, 5, length(kl_key_path) - 5)
        if files.exists(kl_key_path) is yes then
            files.delete(kl_key_path)
        end
        files.write(kl_key_path, text.pad("a", 257, "a"))
        expect sysmon_core.checkpoint_integrity_key_from(kl_key_path) to be ""
        files.write(kl_key_path, "0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef\n")
        expect sysmon_core.checkpoint_integrity_key_from(kl_key_path) to be ""
        files.delete(kl_key_path)
        set kl_generated_key to sysmon_core.checkpoint_integrity_key_from(kl_key_path)
        expect length(kl_generated_key) to be 64
        expect sysmon_core.checkpoint_integrity_key_from(kl_key_path) to be kl_generated_key
        expect sysmon_core.checkpoint_integrity_key_from(" " + kl_key_path) to be ""
        files.delete(kl_key_path)
        set kl_lock_path to sysmon_core.unique_temp_path("/tmp/tmp-sysmon-replay-release.lock", "t")
        set kl_lock_path_tp to text.slice(kl_lock_path, 5, length(kl_lock_path) - 5)
        set kl_prefix to text.slice(kl_lock_path, 5, length(kl_lock_path) - 5)
        for each kl_name in path.list("/tmp")
            if text.starts_with(kl_name, kl_prefix) then
                files.delete("/tmp/" + kl_name)
            end
        end
        set kl_acquired to sysmon_core.checkpoint_state_lock_acquire_at(kl_lock_path)
        expect kl_acquired.ok to be yes
        files.write(kl_lock_path + ".reclaim", "guard\n")
        sysmon_core.checkpoint_state_lock_release(kl_lock_path)
        expect files.exists(kl_lock_path) to be yes
        files.delete(kl_lock_path + ".reclaim")
        sysmon_core.checkpoint_state_lock_release(kl_lock_path)
        expect files.exists(kl_lock_path) to be no
        set kl_acquired2 to sysmon_core.checkpoint_state_lock_acquire_at(kl_lock_path)
        expect kl_acquired2.ok to be yes
        set kl_foreign to {pid: 1, session: "other", started_at: "", started_epoch: 1, heartbeat: time.now().seconds, heartbeat_uptime: sysmon_core.monotonic_uptime_seconds(), beats: 0, app: "sysmon", version: "0.2.0"}
        files.write(kl_lock_path, json.stringify(kl_foreign) + "\n")
        sysmon_core.checkpoint_state_lock_release(kl_lock_path)
        expect files.exists(kl_lock_path) to be yes
        files.write(kl_lock_path, "not json\n")
        sysmon_core.checkpoint_state_lock_release(kl_lock_path)
        expect files.exists(kl_lock_path) to be yes
        for each kl_name in path.list("/tmp")
            if text.starts_with(kl_name, kl_prefix) then
                files.delete("/tmp/" + kl_name)
            end
        end
    finally
        sysmon_core.checkpoint_clear_path_overrides()
        if isor15_state_tp is not "" or kl_key_path_tp is not "" or kl_lock_path_tp is not "" then
            for each tpc53_clean_name in path.list("/tmp")
                set tpc53_delete to no
                if isor15_state_tp is not "" and text.starts_with(tpc53_clean_name, isor15_state_tp) then
                    set tpc53_delete to yes
                end
                if kl_key_path_tp is not "" and text.starts_with(tpc53_clean_name, kl_key_path_tp) then
                    set tpc53_delete to yes
                end
                if kl_lock_path_tp is not "" and text.starts_with(tpc53_clean_name, kl_lock_path_tp) then
                    set tpc53_delete to yes
                end
                if tpc53_delete is yes then
                    files.delete("/tmp/" + tpc53_clean_name)
                end
            end
        end
    end
end
test "sysmon hardening: bounded delimiter splitter handles separators across chunk boundaries"
    import sysmon_core
    set sd_left to text.pad("x", 8191, "x")
    set sd_value to sd_left + "::tail::next"
    set sd_parts to sysmon_core.split_delimited_bounded(sd_value, "::", 8, 131072, no)
    expect length(sd_parts) to be 3
    expect length(sd_parts[0]) to be 8191
    expect sd_parts[1] to be "tail"
    expect sd_parts[2] to be "next"
    set sd_long_tail to text.pad("z", 8193, "z")
    set sd_b2 to text.pad("y", 8190, "y") + "::" + sd_long_tail
    set sd_parts2 to sysmon_core.split_delimited_bounded(sd_b2, "::", 8, 131072, no)
    expect length(sd_parts2) to be 2
    expect length(sd_parts2[0]) to be 8190
    expect sd_parts2[1] to be sd_long_tail
    expect sysmon_core.split_delimited_bounded("a,,b", ",", 8, 10, no) to be ["a", "", "b"]
    expect sysmon_core.split_delimited_bounded("a,,b", ",", 8, 10, yes) to be ["a", "b"]
    expect sysmon_core.split_delimited_bounded("a,b", ",", -1, 10, no) to be []
    expect sysmon_core.split_delimited_bounded("a,b", ",", 0, 10, no) to be []
    expect sysmon_core.split_delimited_bounded("a,b", ",", "2", 10, no) to be []
    expect sysmon_core.split_delimited_bounded("a,b", ",", 2, -1, no) to be []
    expect sysmon_core.split_delimited_bounded("a,b", ",", 2, "10", no) to be []
    expect sysmon_core.split_delimited_bounded("a,b", ",", 2, 10, "no") to be []
    expect sysmon_core.split_delimited_bounded("a,b", "", 2, 10, no) to be []
end
test "sysmon hardening: environ parser is chunked and bounded"
    import sysmon_core
    set pe_nul to bytes.text([0])
    set pe_raw to text.pad("x", 6000, "x") + pe_nul + "HOME=/tmp/ok" + pe_nul + "TAIL=1"
    expect sysmon_core.proc_environ_value_from_text(pe_raw, "HOME") to be "/tmp/ok"
    expect sysmon_core.proc_environ_value_from_text(pe_raw, "MISSING") to be ""
    set pe_cross to text.pad("a", 8190, "a") + pe_nul + "HOME=/tmp/cross" + pe_nul
    expect sysmon_core.proc_environ_value_from_text(pe_cross, "HOME") to be "/tmp/cross"
    set pe_many to ""
    set pe_i to 0
    while pe_i < 4096
        set pe_many to pe_many + "K" + to_text(pe_i) + "=v" + pe_nul
        set pe_i to pe_i + 1
    end
    set pe_many to pe_many + "HOME=/late" + pe_nul
    expect sysmon_core.proc_environ_value_from_text(pe_many, "HOME") to be ""
    set pe_bigval to "HOME=" + text.pad("v", 4097, "v") + pe_nul
    expect sysmon_core.proc_environ_value_from_text(pe_bigval, "HOME") to be ""
    expect sysmon_core.proc_environ_value_from_text(pe_raw, 7) to be ""
end
test "sysmon hardening: record copies are independent and uncloneable values fail closed"
    import sysmon_core
    set cc_orig to {epoch: 5, nested: {a: 1}, list: [1, {b: 2}]}
    set cc_orig_json to json.stringify(cc_orig)
    set cc_copy to sysmon_core.copy_record(cc_orig)
    expect json.stringify(cc_copy) to be cc_orig_json
    expect is_record(cc_copy) to be yes
    expect is_record(cc_copy.nested) to be yes
    set cc_copy.epoch to 99
    expect cc_copy.epoch to be 99
    expect cc_orig.epoch to be 5
    expect json.stringify(cc_orig) to be cc_orig_json
    set cc_sample to {epoch: 5, nested: {a: 1}}
    set cc_sample_json to json.stringify(cc_sample)
    set cc_ms to sysmon_core.monotonic_sample([{epoch: 100}], cc_sample)
    expect cc_ms.epoch to be 100
    expect cc_ms.nested.a to be 1
    expect cc_sample.epoch to be 5
    expect json.stringify(cc_sample) to be cc_sample_json
    expect json.stringify(cc_ms) is not cc_sample_json to be yes
    expect sysmon_core.copy_record(5) to be 5
    set cc_scalars to sysmon_core.copy_record({a: yes, b: no, c: nothing})
    expect cc_scalars.a to be yes
    expect cc_scalars.b to be no
    expect cc_scalars.c is nothing to be yes
    set cc_deep to [1]
    set cc_i to 0
    while cc_i < 70
        set cc_deep to [cc_deep]
        set cc_i to cc_i + 1
    end
    set cc_deep_copy to sysmon_core.copy_record({deep: cc_deep})
    expect is_record(cc_deep_copy) to be yes
    expect json.stringify(cc_deep_copy) to be json.stringify({deep: cc_deep})
    set cc_deep_sample to {epoch: 5, deep: cc_deep}
    set cc_deep_ms to sysmon_core.monotonic_sample([{epoch: 100}], cc_deep_sample)
    expect cc_deep_ms.epoch to be 100
    expect cc_deep_sample.epoch to be 5
    expect json.stringify(cc_deep_ms) is not json.stringify(cc_deep_sample) to be yes
end
test "sysmon hardening: key metadata rejects weak modes and foreign owners when exposed"
    import sysmon_core
    set isor16_state to ""
    set isor16_state_tp to ""
    try
        set isor16_state to sysmon_core.unique_temp_path("/tmp/tmp-sysmon-r16-state", "t")
        set isor16_state_tp to text.slice(isor16_state, 5, length(isor16_state) - 5)
        set isor16_key to isor16_state + ".key"
        expect sysmon_core.checkpoint_set_path_overrides(isor16_state, isor16_key).ok to be yes
        set km_status to sysmon_core.checkpoint_key_trust_status()
        expect km_status.blocked_by_core to be yes
        expect km_status.blocker to be "SYS-012"
        expect km_status.weak_metadata_fails_closed to be yes
        set km_base to {ok: yes, exists: yes, symlink: no, stat: {kind: "file", size: 65}}
        expect sysmon_core.checkpoint_key_file_info_valid(km_base) to be no
        expect sysmon_core.checkpoint_key_file_structure_valid(km_base) to be yes
        expect km_status.preexisting_unverifiable_key_fails_closed to be yes
        expect sysmon_core.checkpoint_key_stat_trustable(km_base) to be yes
        set km_partial_uid to {ok: yes, exists: yes, symlink: no, stat: {kind: "file", size: 65, uid: sysmon_core.current_effective_uid()}}
        set km_partial_mode to {ok: yes, exists: yes, symlink: no, stat: {kind: "file", size: 65, mode: 384}}
        expect sysmon_core.checkpoint_key_file_info_valid(km_partial_uid) to be no
        expect sysmon_core.checkpoint_key_file_info_valid(km_partial_mode) to be no
        expect sysmon_core.checkpoint_key_stat_trustable(km_partial_uid) to be no
        expect sysmon_core.checkpoint_key_stat_trustable(km_partial_mode) to be no
        set km_euid to sysmon_core.current_effective_uid()
        expect km_euid >= 0 to be yes
        set km_owner600 to {ok: yes, exists: yes, symlink: no, stat: {kind: "file", size: 65, uid: km_euid, mode: 384}}
        expect sysmon_core.checkpoint_key_file_info_valid(km_owner600) to be yes
        set km_owner400 to {ok: yes, exists: yes, symlink: no, stat: {kind: "file", size: 65, uid: km_euid, mode: 256}}
        expect sysmon_core.checkpoint_key_file_info_valid(km_owner400) to be yes
        set km_world to {ok: yes, exists: yes, symlink: no, stat: {kind: "file", size: 65, uid: km_euid, mode: 420}}
        expect sysmon_core.checkpoint_key_file_info_valid(km_world) to be no
        set km_group to {ok: yes, exists: yes, symlink: no, stat: {kind: "file", size: 65, uid: km_euid, mode: 416}}
        expect sysmon_core.checkpoint_key_file_info_valid(km_group) to be no
        set km_setuid to {ok: yes, exists: yes, symlink: no, stat: {kind: "file", size: 65, uid: km_euid, mode: 2432}}
        expect sysmon_core.checkpoint_key_file_info_valid(km_setuid) to be no
        set km_bad_mode to {ok: yes, exists: yes, symlink: no, stat: {kind: "file", size: 65, uid: km_euid, mode: "600"}}
        expect sysmon_core.checkpoint_key_file_info_valid(km_bad_mode) to be no
        set km_foreign to {ok: yes, exists: yes, symlink: no, stat: {kind: "file", size: 65, uid: km_euid + 1, mode: 384}}
        expect sysmon_core.checkpoint_key_file_info_valid(km_foreign) to be no
        set km_bad_uid to {ok: yes, exists: yes, symlink: no, stat: {kind: "file", size: 65, uid: "0", mode: 384}}
        expect sysmon_core.checkpoint_key_file_info_valid(km_bad_uid) to be no
        expect sysmon_core.checkpoint_key_file_info_valid({ok: yes, exists: yes, symlink: no, stat: nothing}) to be no
    finally
        sysmon_core.checkpoint_clear_path_overrides()
        if isor16_state_tp is not "" then
            for each tpc57_clean_name in path.list("/tmp")
                set tpc57_delete to no
                if isor16_state_tp is not "" and text.starts_with(tpc57_clean_name, isor16_state_tp) then
                    set tpc57_delete to yes
                end
                if tpc57_delete is yes then
                    files.delete("/tmp/" + tpc57_clean_name)
                end
            end
        end
    end
end
test "sysmon hardening: directory listing enforces entry limits and rejects invalid caps"
    import sysmon_core
    set dl_base to ""
    set dl_base_tp to ""
    try
        set dl_base to sysmon_core.unique_temp_path("/tmp/tmp-sysmon-large-dir", "t")
        set dl_base_tp to text.slice(dl_base, 5, length(dl_base) - 5)
        set dl_prefix to text.slice(dl_base, 5, length(dl_base) - 5)
        for each dl_name in path.list("/tmp")
            if text.starts_with(dl_name, dl_prefix) then
                files.delete("/tmp/" + dl_name)
            end
        end
        set dl_i to 0
        while dl_i < 64
            files.write(dl_base + "." + to_text(dl_i), "x")
            set dl_i to dl_i + 1
        end
        set dl_listing to sysmon_core.list_directory_bounded_with("/tmp", 7, no)
        expect dl_listing.ok to be yes
        expect dl_listing.truncated to be yes
        expect length(dl_listing.names) to be 7
        expect dl_listing.count >= 64 to be yes
        expect sysmon_core.list_directory_bounded_with("/tmp", 0, no).ok to be no
        expect sysmon_core.list_directory_bounded_with("/tmp", -1, no).ok to be no
        expect sysmon_core.list_directory_bounded_with("/tmp", 1.5, no).ok to be no
        expect sysmon_core.list_directory_bounded_with("/tmp", "5", no).ok to be no
        expect sysmon_core.list_directory_bounded_with("/tmp", nothing, no).ok to be no
        for each dl_name in path.list("/tmp")
            if text.starts_with(dl_name, dl_prefix) then
                files.delete("/tmp/" + dl_name)
            end
        end
    finally
        if dl_base_tp is not "" then
            for each tpc58_clean_name in path.list("/tmp")
                set tpc58_delete to no
                if dl_base_tp is not "" and text.starts_with(tpc58_clean_name, dl_base_tp) then
                    set tpc58_delete to yes
                end
                if tpc58_delete is yes then
                    files.delete("/tmp/" + tpc58_clean_name)
                end
            end
        end
    end
end

test "sysmon hardening: guard fencing tokens, monotonic expiry and live paused holders resist wall-clock jumps"
    import sysmon_core
    set gf_path to ""
    set gf_path_tp to ""
    try
        set gf_path to sysmon_core.unique_temp_path("/tmp/tmp-sysmon-guard-fence.lock", "t")
        set gf_path_tp to text.slice(gf_path, 5, length(gf_path) - 5)
        set gf_guard to gf_path + ".reclaim"
        for each gf_old in [gf_path, gf_guard]
            if files.exists(gf_old) is yes then
                files.delete(gf_old)
            end
        end
        set gf_owner to sysmon_core.lock_payload(1, "guard-owner")
        set gf_owner.proc_root to "tests/fixtures/proc"
        set gf_owner.starttime to sysmon_core.process_starttime_for("tests/fixtures/proc", 1)
        files.write(gf_path, json.stringify(gf_owner) + "\n")
        // A live guard holder that has been paused (very old monotonic stamp) must
        // never be reclaimed while its process is alive.
        set gf_created to sysmon_core.lock_guard_create(gf_path)
        expect gf_created.ok to be yes
        expect length(gf_created.token) to be 64
        set gf_guard_obj to json.parse(files.read(gf_guard))
        expect gf_guard_obj.guard to be "sysmon-lock-guard"
        expect gf_guard_obj.fencing_token to be gf_created.token
        expect gf_guard_obj.owner_pid to be gf_created.owner_pid
        expect gf_guard_obj.owner_session to be gf_created.owner_session
        expect text.starts_with(gf_created.owner_session, "guard-") to be yes
        expect gf_guard_obj.heartbeat_uptime >= 0 to be yes
        expect sysmon_core.lock_guard_verify(gf_created) to be yes
        set gf_guard_obj.heartbeat_uptime to 0
        set gf_guard_obj.epoch to time.now().seconds - 100000
        files.write(gf_guard, json.stringify(gf_guard_obj) + "\n")
        set gf_blocked to sysmon_core.acquire_lock(gf_path, 2, "two", "tests/fixtures/proc")
        expect gf_blocked.ok to be no
        expect text.contains(gf_blocked.message, "reclaimed") to be yes
        // Forward wall-clock jumps cannot make a live guard stale either.
        files.delete(gf_guard)
        set gf_wall to {guard: "sysmon-lock-guard", epoch: time.now().seconds - 100000, heartbeat_uptime: sysmon_core.monotonic_uptime_seconds(), fencing_token: gf_created.token}
        files.write(gf_guard, json.stringify(gf_wall) + "\n")
        set gf_wall_blocked to sysmon_core.acquire_lock(gf_path, 2, "two", "tests/fixtures/proc")
        expect gf_wall_blocked.ok to be no
        // A guard without a valid monotonic stamp is never removed.
        files.write(gf_guard, json.stringify({guard: "sysmon-lock-guard", epoch: time.now().seconds - 100000, fencing_token: gf_created.token}) + "\n")
        set gf_invalid_blocked to sysmon_core.acquire_lock(gf_path, 2, "two", "tests/fixtures/proc")
        expect gf_invalid_blocked.ok to be no
        // Tampering with the fencing token or owner/session makes verification and release fail.
        files.write(gf_guard, json.stringify({guard: "sysmon-lock-guard", epoch: time.now().seconds, heartbeat_uptime: sysmon_core.monotonic_uptime_seconds(), owner_pid: gf_created.owner_pid, owner_session: gf_created.owner_session, fencing_token: "0000000000000000000000000000000000000000000000000000000000000000"}) + "\n")
        expect sysmon_core.lock_guard_verify(gf_created) to be no
        expect sysmon_core.lock_guard_release(gf_created) to be no
        expect files.exists(gf_guard) to be yes
        files.write(gf_guard, json.stringify({guard: "sysmon-lock-guard", epoch: time.now().seconds, heartbeat_uptime: sysmon_core.monotonic_uptime_seconds(), owner_pid: gf_created.owner_pid, owner_session: "foreign-session", fencing_token: gf_created.token}) + "\n")
        expect sysmon_core.lock_guard_verify(gf_created) to be no
        expect sysmon_core.lock_guard_release(gf_created) to be no
        expect files.exists(gf_guard) to be yes
        files.delete(gf_guard)
        // Unknown/zero monotonic stamps fail closed for both guard and lock.
        set gf_zero_uptime to 0
        files.write(gf_guard, json.stringify({guard: "sysmon-lock-guard", epoch: time.now().seconds - 100000, heartbeat_uptime: gf_zero_uptime, fencing_token: gf_created.token}) + "\n")
        set gf_owner.heartbeat_uptime to gf_zero_uptime
        files.write(gf_path, json.stringify(gf_owner) + "\n")
        set gf_zero_blocked to sysmon_core.acquire_lock_aged(gf_path, 2, "two", "tests/fixtures/proc", 60)
        expect gf_zero_blocked.ok to be no
        expect text.contains(gf_zero_blocked.message, "reclaimed") to be yes
        // A truly stale orphan guard (positive old monotonic stamp) and stale
        // lock can still be reclaimed and acquisition recovers.
        set gf_stale_uptime to sysmon_core.monotonic_uptime_seconds() - 120
        if gf_stale_uptime < 1 then
            set gf_stale_uptime to 1
        end
        files.write(gf_guard, json.stringify({guard: "sysmon-lock-guard", epoch: time.now().seconds - 100000, heartbeat_uptime: gf_stale_uptime, fencing_token: gf_created.token}) + "\n")
        set gf_owner.heartbeat_uptime to gf_stale_uptime
        files.write(gf_path, json.stringify(gf_owner) + "\n")
        set gf_recovered to sysmon_core.acquire_lock_aged(gf_path, 2, "two", "tests/fixtures/proc", 60)
        expect gf_recovered.ok to be yes
        expect sysmon_core.release_lock_session(gf_path, 2, "two").released to be yes
    finally
        if gf_path_tp is not "" then
            for each tpc59_clean_name in path.list("/tmp")
                set tpc59_delete to no
                if gf_path_tp is not "" and text.starts_with(tpc59_clean_name, gf_path_tp) then
                    set tpc59_delete to yes
                end
                if tpc59_delete is yes then
                    files.delete("/tmp/" + tpc59_clean_name)
                end
            end
        end
    end
end
test "sysmon hardening: lock timestamps are bounded and far-future stamps cannot block stale takeover"
    import sysmon_core
    set ft_path to ""
    set ft_path_tp to ""
    try
        expect sysmon_core.lock_valid({pid: 1, session: "s", heartbeat: 9007199254740993}) to be no
        expect sysmon_core.lock_valid({pid: 1, session: "s", heartbeat: -1}) to be no
        expect sysmon_core.lock_valid({pid: 1, session: "s", heartbeat_uptime: -1}) to be no
        expect sysmon_core.lock_valid({pid: 1, session: "s", heartbeat_uptime: 9007199254740993}) to be no
        expect sysmon_core.lock_valid({pid: 1, session: "s", beats: 9007199254740993}) to be no
        set ft_path to sysmon_core.unique_temp_path("/tmp/tmp-sysmon-future-stamp.lock", "t")
        set ft_path_tp to text.slice(ft_path, 5, length(ft_path) - 5)
        set ft_root to "tests/fixtures/proc"
        set ft_start to sysmon_core.process_starttime_for(ft_root, 1)
        set ft_legacy to sysmon_core.lock_payload(1, "legacy-future")
        set ft_legacy.heartbeat to time.now().seconds + 100000
        files.write(ft_path, json.stringify(ft_legacy) + "\n")
        expect sysmon_core.lock_stale_aged(ft_path, ft_root, 60) to be yes
        set ft_modern to sysmon_core.lock_payload(1, "modern-future")
        set ft_modern.proc_root to ft_root
        set ft_modern.starttime to ft_start
        set ft_modern.heartbeat_uptime to sysmon_core.monotonic_uptime_seconds() + 100000
        files.write(ft_path, json.stringify(ft_modern) + "\n")
        expect sysmon_core.lock_stale_aged(ft_path, ft_root, 60) to be yes
        set ft_taken to sysmon_core.acquire_lock_aged(ft_path, 2, "two", ft_root, 60)
        expect ft_taken.ok to be yes
        expect ft_taken.stale to be yes
        expect sysmon_core.release_lock_session(ft_path, 2, "two").released to be yes
    finally
        if ft_path_tp is not "" then
            for each tpc60_clean_name in path.list("/tmp")
                set tpc60_delete to no
                if ft_path_tp is not "" and text.starts_with(tpc60_clean_name, ft_path_tp) then
                    set tpc60_delete to yes
                end
                if tpc60_delete is yes then
                    files.delete("/tmp/" + tpc60_clean_name)
                end
            end
        end
    end
end
test "sysmon hardening: whitespace splitter validates caps and rejects oversized input"
    import sysmon_core
    expect sysmon_core.split_whitespace_bounded("a b", 2, 10) to be ["a", "b"]
    expect sysmon_core.split_whitespace_bounded("a b", -1, 10) to be []
    expect sysmon_core.split_whitespace_bounded("a b", 0, 10) to be []
    expect sysmon_core.split_whitespace_bounded("a b", "2", 10) to be []
    expect sysmon_core.split_whitespace_bounded("a b", 1.5, 10) to be []
    expect sysmon_core.split_whitespace_bounded("a b", 2, -1) to be []
    expect sysmon_core.split_whitespace_bounded("a b", 2, "10") to be []
    expect sysmon_core.split_whitespace_bounded("a b", 2, 1.5) to be []
    expect sysmon_core.split_whitespace_bounded("ab cd", 2, 1) to be []
    expect sysmon_core.split_whitespace_bounded("a b", 1, 10) to be []
    set sw_oversize to text.pad("x", 1000000, "x") + text.pad("x", 1000000, "x") + text.pad("x", 1000000, "x") + text.pad("x", 1000000, "x") + text.pad("x", 1000000, "x") + "x"
    expect sysmon_core.split_whitespace_bounded(sw_oversize, 8, 131072) to be []
    expect sysmon_core.split_whitespace_bounded("x", 9007199254740993, 10) to be []
end
test "sysmon hardening: pre-existing key files fail closed when owner and mode are unverifiable"
    import sysmon_core
    set isor17_state to ""
    set isor17_state_tp to ""
    set pk_path to ""
    set pk_path_tp to ""
    try
        set isor17_state to sysmon_core.unique_temp_path("/tmp/tmp-sysmon-r17-state", "t")
        set isor17_state_tp to text.slice(isor17_state, 5, length(isor17_state) - 5)
        set isor17_key to isor17_state + ".key"
        expect sysmon_core.checkpoint_set_path_overrides(isor17_state, isor17_key).ok to be yes
        set pk_path to sysmon_core.unique_temp_path("/tmp/tmp-sysmon-preexisting.key", "t")
        set pk_path_tp to text.slice(pk_path, 5, length(pk_path) - 5)
        if files.exists(pk_path) is yes then
            files.delete(pk_path)
        end
        files.write(pk_path, "0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef\n")
        expect sysmon_core.checkpoint_integrity_key_from(pk_path) to be ""
        expect sysmon_core.checkpoint_key_file_info_valid({ok: yes, exists: yes, symlink: no, stat: {kind: "file", size: 65}}) to be no
        files.delete(pk_path)
        set pk_created to sysmon_core.checkpoint_integrity_key_from(pk_path)
        expect length(pk_created) to be 64
        expect sysmon_core.checkpoint_integrity_key_from(pk_path) to be pk_created
        files.delete(pk_path)
    finally
        sysmon_core.checkpoint_clear_path_overrides()
        if isor17_state_tp is not "" or pk_path_tp is not "" then
            for each tpc62_clean_name in path.list("/tmp")
                set tpc62_delete to no
                if isor17_state_tp is not "" and text.starts_with(tpc62_clean_name, isor17_state_tp) then
                    set tpc62_delete to yes
                end
                if pk_path_tp is not "" and text.starts_with(tpc62_clean_name, pk_path_tp) then
                    set tpc62_delete to yes
                end
                if tpc62_delete is yes then
                    files.delete("/tmp/" + tpc62_clean_name)
                end
            end
        end
    end
end
test "sysmon hardening: path validation rejects format controls and sanitizes labels"
    import sysmon_core
    set pf_bidi to sysmon_core.path_text_valid("/tmp/ho\u202eme", "fixture")
    expect pf_bidi.ok to be no
    expect text.contains(pf_bidi.message, "control") to be yes
    expect text.contains(pf_bidi.message, "\u202e") to be no
    set pf_zero to sysmon_core.path_text_valid("/tmp/a\u200bb", "fixture")
    expect pf_zero.ok to be no
    expect text.contains(pf_zero.message, "control") to be yes
    set pf_iso to sysmon_core.path_text_valid("/tmp/a\u2066b", "fixture")
    expect pf_iso.ok to be no
    expect text.contains(pf_iso.message, "control") to be yes
    for each pf_iso_char in ["\u2066", "\u2067", "\u2068", "\u2069"]
        set pf_iso_path to "/tmp/a" + pf_iso_char + "b"
        set pf_iso_case to sysmon_core.path_text_valid(pf_iso_path, "fixture")
        expect pf_iso_case.ok to be no
        expect text.contains(pf_iso_case.message, "control") to be yes
        expect text.contains(pf_iso_case.message, pf_iso_char) to be no
        set pf_iso_raw to sysmon_core.path_raw_bytes_valid(bytes.from_text(pf_iso_path), "fixture")
        expect pf_iso_raw.ok to be no
        expect text.contains(pf_iso_raw.message, "control") to be yes
        expect text.contains(pf_iso_raw.message, pf_iso_char) to be no
        set pf_iso_read to sysmon_core.read_text_limited(pf_iso_path, 100, "stat")
        expect pf_iso_read.ok to be no
        expect text.contains(pf_iso_read.message, "control") to be yes
        expect text.contains(pf_iso_read.message, pf_iso_char) to be no
    end
    set pf_raw to sysmon_core.path_raw_bytes_valid(bytes.from_text("/tmp/ho\u202eme"), "fixture")
    expect pf_raw.ok to be no
    expect text.contains(pf_raw.message, "control") to be yes
    set pf_label_empty to sysmon_core.path_text_valid("", "\u202efixture")
    expect pf_label_empty.ok to be no
    expect text.contains(pf_label_empty.message, "\u202e") to be no
    expect text.contains(pf_label_empty.message, "path given") to be yes
    set pf_label_read to sysmon_core.read_text_limited("/tmp/a\u202eb", 100, "\u202estat")
    expect pf_label_read.ok to be no
    expect text.contains(pf_label_read.message, "control") to be yes
    expect text.contains(pf_label_read.message, "\u202e") to be no
    set pf_read to sysmon_core.read_text_limited("/tmp/a\u202eb", 100, "stat")
    expect pf_read.ok to be no
    expect text.contains(pf_read.message, "control") to be yes
    expect text.contains(pf_read.message, "\u202e") to be no
    expect sysmon_core.path_text_valid("/tmp/é/ckpt", "fixture").ok to be yes
end
test "sysmon hardening: bounded reads clamp huge limits and aggregates saturate"
    import sysmon_core
    expect sysmon_core.read_byte_limit_clamped(9007199254740991) to be 5000000
    expect sysmon_core.read_byte_limit_clamped(4096) to be 4096
    expect sysmon_core.read_byte_limit_clamped(0) to be 0
    expect sysmon_core.read_byte_limit_clamped(-5) to be 0
    expect sysmon_core.read_byte_limit_clamped(1.5) to be 0
    expect sysmon_core.read_byte_limit_clamped("10") to be 0
    expect sysmon_core.read_text_limited("tests/fixtures/proc/stat", 9007199254740991, "stat").ok to be yes
    expect sysmon_core.read_proc_byte_limit_clamped(9007199254740991) to be 1048576
    expect sysmon_core.read_proc_byte_limit_clamped(4096) to be 4096
    expect sysmon_core.read_proc_byte_limit_clamped(0) to be 0
    expect sysmon_core.read_proc_byte_limit_clamped(-5) to be 0
    expect sysmon_core.read_proc_byte_limit_clamped(1.5) to be 0
    expect sysmon_core.read_proc_text_limited("tests/fixtures/proc/stat", 9007199254740991, "stat", nothing, 0).ok to be yes
    set agg_max_line to "cpu 9007199254740991 9007199254740991 9007199254740991 9007199254740991 9007199254740991 9007199254740991 9007199254740991 9007199254740991 0 0"
    set agg_cpu to sysmon_core.parse_cpu_line(agg_max_line)
    expect agg_cpu.total to be 9007199254740991
    expect agg_cpu.busy to be 9007199254740991
    set agg_prev to {total: 9007199254740981, idle: 9007199254740971, iowait: 10}
    set agg_cur to {total: 9007199254740991, idle: 9007199254740986, iowait: 10}
    expect sysmon_core.cpu_usage(agg_prev, agg_cur) to be 0
    set agg_meminfo to "MemTotal: 9007199254740991 kB\nMemAvailable: 0 kB\nBuffers: 9007199254740991 kB\nCached: 9007199254740991 kB\nSReclaimable: 9007199254740991 kB\nShmem: 0 kB\nSwapTotal: 9007199254740991 kB\nSwapFree: 0 kB\n"
    set agg_mem to sysmon_core.parse_meminfo(agg_meminfo)
    expect agg_mem.used to be 9007199254740991
    expect agg_mem.cache to be 9007199254740991
    expect agg_mem.used_percent to be 100
    expect agg_mem.swap_percent to be 100
    set agg_stat_line to "1 (init) S 1 1 1 0 0 0 0 0 0 0 9007199254740991 9007199254740991 0 0 20 0 1 0 0 0 9007199254740991"
    set agg_stat to sysmon_core.parse_process_stat("1", agg_stat_line)
    expect agg_stat is not nothing to be yes
    expect agg_stat.cpu_ticks to be 9007199254740991
    expect agg_stat.rss_kb to be 9007199254740991
end
