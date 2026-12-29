// Sysmon Slice 3 edge-case tests.
//
// These deterministic tests cover persistence-write ordering, recovery when a
// primary is missing but its backup is corrupt, on-demand repair that must not
// touch a healthy primary, blank-session lock rejection, and one-shot format
// CLI completeness. They isolate replay state and keys in per-test temporary
// /tmp paths and remove every temporary file they create.
test "sysmon edge: checkpoint writes keep the previous good backup and replace a corrupt primary"
    import sysmon_core
    set se_state to sysmon_core.unique_temp_path("/tmp/tmp-sysmon-slice3-backup-order-state", "t")
    set se_key to se_state + ".key"
    set se_state_prefix to text.slice(se_state, 5, length(se_state) - 5)
    expect sysmon_core.checkpoint_set_path_overrides(se_state, se_key).ok to be yes
    set se_path to sysmon_core.unique_temp_path("tests/fixtures/tmp-sysmon-slice3-backup-order.ckpt", "t")
    set se_prefix to text.slice(se_path, 15, length(se_path) - 15)
    for each se_name in path.list("tests/fixtures")
        if text.starts_with(se_name, se_prefix) then
            files.delete("tests/fixtures/" + se_name)
        end
    end
    set se_options to {interval: 1, sort_field: "cpu", sort_desc: yes, page_size: 15}
    set se_first to sysmon_core.initial_history(3)
    set se_first.session to "first"
    expect sysmon_core.save_checkpoint(se_path, se_first, se_options).ok to be yes
    expect files.exists(se_path + ".bak") to be no
    set se_second to sysmon_core.initial_history(3)
    set se_second.session to "second"
    expect sysmon_core.save_checkpoint(se_path, se_second, se_options).ok to be yes
    expect sysmon_core.read_checkpoint(se_path + ".bak").history.session to be "first"
    expect sysmon_core.read_checkpoint(se_path).history.session to be "second"
    files.write(se_path, "broken primary\n")
    set se_third to sysmon_core.initial_history(3)
    set se_third.session to "third"
    expect sysmon_core.save_checkpoint(se_path, se_third, se_options).ok to be yes
    expect sysmon_core.read_checkpoint(se_path + ".bak").history.session to be "first"
    expect sysmon_core.read_checkpoint(se_path).history.session to be "third"
    for each se_name in path.list("tests/fixtures")
        if text.starts_with(se_name, se_prefix) then
            files.delete("tests/fixtures/" + se_name)
        end
    end
    expect sysmon_core.checkpoint_clear_path_overrides() to be yes
    for each se_state_name in path.list("/tmp")
        if text.starts_with(se_state_name, se_state_prefix) then
            files.delete("/tmp/" + se_state_name)
        end
    end
end
test "sysmon edge: a missing primary with a corrupt backup is quarantined and starts fresh"
    import sysmon_core
    set sm_state to sysmon_core.unique_temp_path("/tmp/tmp-sysmon-slice3-missing-bad-state", "t")
    set sm_key to sm_state + ".key"
    set sm_state_prefix to text.slice(sm_state, 5, length(sm_state) - 5)
    expect sysmon_core.checkpoint_set_path_overrides(sm_state, sm_key).ok to be yes
    set sm_path to sysmon_core.unique_temp_path("tests/fixtures/tmp-sysmon-slice3-missing-bad.ckpt", "t")
    set sm_prefix to text.slice(sm_path, 15, length(sm_path) - 15)
    for each sm_name in path.list("tests/fixtures")
        if text.starts_with(sm_name, sm_prefix) then
            files.delete("tests/fixtures/" + sm_name)
        end
    end
    files.write(sm_path + ".bak", "broken backup\n")
    set sm_recovered to sysmon_core.load_or_recover_checkpoint(sm_path, 3)
    expect sm_recovered.ok to be yes
    expect sm_recovered.recovered to be yes
    expect sm_recovered.fresh to be yes
    expect sm_recovered.backup_used to be no
    expect sm_recovered.history.corruptions to be 1
    expect sysmon_core.history_summary(sm_recovered.history).samples to be 0
    expect files.exists(sm_path) to be no
    expect files.exists(sm_path + ".bak") to be no
    expect length(sm_recovered.backup) > 0 to be yes
    expect files.exists(sm_recovered.backup) to be yes
    for each sm_name in path.list("tests/fixtures")
        if text.starts_with(sm_name, sm_prefix) then
            files.delete("tests/fixtures/" + sm_name)
        end
    end
    expect sysmon_core.checkpoint_clear_path_overrides() to be yes
    for each sm_state_name in path.list("/tmp")
        if text.starts_with(sm_state_name, sm_state_prefix) then
            files.delete("/tmp/" + sm_state_name)
        end
    end
end
test "sysmon edge: repairing from backup leaves an already valid primary untouched"
    import sysmon_core
    set sv_state to sysmon_core.unique_temp_path("/tmp/tmp-sysmon-slice3-valid-repair-state", "t")
    set sv_key to sv_state + ".key"
    set sv_state_prefix to text.slice(sv_state, 5, length(sv_state) - 5)
    expect sysmon_core.checkpoint_set_path_overrides(sv_state, sv_key).ok to be yes
    set sv_path to sysmon_core.unique_temp_path("tests/fixtures/tmp-sysmon-slice3-valid-repair.ckpt", "t")
    set sv_prefix to text.slice(sv_path, 15, length(sv_path) - 15)
    for each sv_name in path.list("tests/fixtures")
        if text.starts_with(sv_name, sv_prefix) then
            files.delete("tests/fixtures/" + sv_name)
        end
    end
    set sv_options to {interval: 1, sort_field: "cpu", sort_desc: yes, page_size: 15}
    set sv_first to sysmon_core.initial_history(3)
    set sv_first.session to "first"
    expect sysmon_core.save_checkpoint(sv_path, sv_first, sv_options).ok to be yes
    set sv_second to sysmon_core.initial_history(3)
    set sv_second.session to "second"
    expect sysmon_core.save_checkpoint(sv_path, sv_second, sv_options).ok to be yes
    set sv_repaired to sysmon_core.restore_backup(sv_path)
    expect sv_repaired.ok to be yes
    expect sv_repaired.restored to be no
    expect text.contains(sv_repaired.message, "valid") to be yes
    expect sysmon_core.read_checkpoint(sv_path).history.session to be "second"
    expect sysmon_core.read_checkpoint(sv_path + ".bak").history.session to be "first"
    for each sv_name in path.list("tests/fixtures")
        if text.starts_with(sv_name, sv_prefix) then
            files.delete("tests/fixtures/" + sv_name)
        end
    end
    expect sysmon_core.checkpoint_clear_path_overrides() to be yes
    for each sv_state_name in path.list("/tmp")
        if text.starts_with(sv_state_name, sv_state_prefix) then
            files.delete("/tmp/" + sv_state_name)
        end
    end
end
test "sysmon edge: blank-session lock payloads are invalid and reclaimable"
    import sysmon_core
    expect sysmon_core.lock_valid({pid: 1, session: "real"}) to be yes
    expect sysmon_core.lock_valid({pid: 1, session: ""}) to be no
    expect sysmon_core.lock_valid({pid: 1, session: "   "}) to be no
    set sb_path to sysmon_core.unique_temp_path("tests/fixtures/tmp-sysmon-slice3-blank-session.lock", "t")
    if files.exists(sb_path) is yes then
        files.delete(sb_path)
    end
    set sb_blank to {pid: 1, session: "", started_at: "", started_epoch: 1, heartbeat: time.now().seconds, beats: 0, app: "sysmon", version: "0.2.0"}
    files.write(sb_path, json.stringify(sb_blank) + "\n")
    expect sysmon_core.read_lock(sb_path).ok to be no
    set sb_acquired to sysmon_core.acquire_lock(sb_path, 2, "two", "tests/fixtures/proc")
    expect sb_acquired.ok to be yes
    expect sb_acquired.acquired to be yes
    expect sb_acquired.stale to be yes
    expect sysmon_core.release_lock_session(sb_path, 2, "two").released to be yes
    expect files.exists(sb_path) to be no
end
test "sysmon edge: every explicit output format forces one-shot output exactly once"
    import sysmon_core
    set ef_default to sysmon_core.parse_args([])
    expect ef_default.format to be "text"
    expect ef_default.once to be no
    set ef_text to sysmon_core.parse_args(["--format=text"])
    expect ef_text.format to be "text"
    expect ef_text.once to be yes
    set ef_json to sysmon_core.parse_args(["--format=json"])
    expect ef_json.format to be "json"
    expect ef_json.json to be yes
    expect ef_json.once to be yes
    set ef_csv to sysmon_core.parse_args(["--format=csv"])
    expect ef_csv.format to be "csv"
    expect ef_csv.once to be yes
    set ef_csv_alias to sysmon_core.parse_args(["--csv"])
    expect ef_csv_alias.format to be "csv"
    expect ef_csv_alias.once to be yes
    set ef_asc to sysmon_core.parse_args(["--sort=mem", "--asc"])
    expect ef_asc.sort_field to be "mem"
    expect ef_asc.sort_desc to be no
    // Invoke the actual one-shot path against fixed fixtures and capture its
    // returned output; each format emits one frame with no ANSI escapes.
    set ef_text_opts to sysmon_core.parse_args(["--format=text", "--no-history", "--no-lock", "--interval=0", "--proc-root=tests/fixtures/proc"])
    set ef_text_run to sysmon_core.run_once(ef_text_opts)
    expect ef_text_run.ok to be yes
    expect ef_text_run.output_count to be 1
    expect text.contains(ef_text_run.output, "SYSMON") to be yes
    expect text.contains(ef_text_run.output, "/sbin/init --quiet") to be yes
    expect text.contains(ef_text_run.output, bytes.text([27])) to be no
    set ef_json_opts to sysmon_core.parse_args(["--json", "--no-history", "--no-lock", "--interval=0", "--proc-root=tests/fixtures/proc"])
    set ef_json_run to sysmon_core.run_once(ef_json_opts)
    expect ef_json_run.ok to be yes
    expect ef_json_run.output_count to be 1
    set ef_json_parsed to json.parse(ef_json_run.output)
    expect length(ef_json_parsed.processes) to be 1
    expect ef_json_parsed.processes[0].pid to be 1
    expect text.contains(ef_json_run.output, bytes.text([27])) to be no
    set ef_csv_opts to sysmon_core.parse_args(["--csv", "--no-history", "--no-lock", "--interval=0", "--proc-root=tests/fixtures/proc"])
    set ef_csv_run to sysmon_core.run_once(ef_csv_opts)
    expect ef_csv_run.ok to be yes
    expect ef_csv_run.output_count to be 1
    expect text.starts_with(ef_csv_run.output, "pid,name,command,state,uid,threads,cpu_percent,mem_percent,rss_kb") to be yes
    expect length(text.split(ef_csv_run.output, "\n")) to be 2
    expect text.contains(ef_csv_run.output, "/sbin/init --quiet") to be yes
    expect text.contains(ef_csv_run.output, bytes.text([27])) to be no
end
test "sysmon edge: malformed state and fractional numeric options stay rejected"
    import sysmon_core
    set es_bad to sysmon_core.parse_args(["--state=SS"])
    expect es_bad.state_filter to be ""
    expect text.contains(text.join(es_bad.errors, "; "), "invalid --state") to be yes
    set es_trim to sysmon_core.parse_args(["--state=s,r"])
    expect es_trim.state_filter to be "S,R"
    expect length(es_trim.errors) to be 0
    set es_uid to sysmon_core.parse_args(["--uid=+7"])
    expect es_uid.uid_filter to be 7
    expect length(es_uid.errors) to be 0
    set es_age_frac to sysmon_core.parse_args(["--lock-stale-age=2.5"])
    expect es_age_frac.lock_stale_age to be 0
    expect text.contains(text.join(es_age_frac.errors, "; "), "invalid --lock-stale-age") to be yes
end
test "sysmon edge: a valid primary is preserved when its backup cannot be refreshed"
    import sysmon_core
    set bp_state to sysmon_core.unique_temp_path("/tmp/tmp-sysmon-slice3-backup-blocked-state", "t")
    set bp_key to bp_state + ".key"
    set bp_state_prefix to text.slice(bp_state, 5, length(bp_state) - 5)
    expect sysmon_core.checkpoint_set_path_overrides(bp_state, bp_key).ok to be yes
    set bp_path to "tests/fixtures/tmp-sysmon-slice3-backup-blocked.ckpt"
    set bp_backup to bp_path + ".bak"
    // The checked-in fixture directory occupies the backup path so the rename
    // that publishes a fresh backup fails deterministically. Serialize runs
    // that share this fixture path so parallel test processes cannot race on
    // the primary/temp files or remove each other's state.
    set bp_lock to "tests/fixtures/tmp-sysmon-slice3-backup-blocked.lock"
    set bp_acquired to no
    set bp_wait to 0
    while bp_acquired is no and bp_wait < 500
        set bp_created to no
        try
            if files.create_exclusive(bp_lock, to_text(time.now().seconds) + "\n", 384) is yes then
                set bp_created to yes
            end
        catch error
            set bp_created to no
        end
        if bp_created is yes then
            set bp_acquired to yes
        else
            time.sleep(0.001)
            set bp_wait to bp_wait + 1
        end
    end
    expect bp_acquired to be yes
    expect files.exists(bp_backup) to be yes
    if files.exists(bp_path) is yes then
        files.delete(bp_path)
    end
    set bp_options to {interval: 1, sort_field: "cpu", sort_desc: yes, page_size: 15}
    set bp_first to sysmon_core.initial_history(3)
    set bp_first.session to "kept"
    expect sysmon_core.save_checkpoint(bp_path, bp_first, bp_options).ok to be yes
    set bp_second to sysmon_core.initial_history(3)
    set bp_second.session to "newer"
    set bp_saved to sysmon_core.save_checkpoint(bp_path, bp_second, bp_options)
    expect bp_saved.ok to be no
    expect text.contains(bp_saved.message, "without a backup") to be yes
    expect bp_saved.history.errors to be 1
    set bp_loaded to sysmon_core.read_checkpoint(bp_path)
    expect bp_loaded.ok to be yes
    expect bp_loaded.history.session to be "kept"
    if files.exists(bp_path) is yes then
        files.delete(bp_path)
    end
    for each bp_name in path.list("tests/fixtures")
        if text.starts_with(bp_name, "tmp-sysmon-slice3-backup-blocked.ckpt.tmp") then
            files.delete("tests/fixtures/" + bp_name)
        end
    end
    files.delete(bp_lock)
    expect sysmon_core.checkpoint_clear_path_overrides() to be yes
    for each bp_state_name in path.list("/tmp")
        if text.starts_with(bp_state_name, bp_state_prefix) then
            files.delete("/tmp/" + bp_state_name)
        end
    end
end

test "sysmon edge: release_lock requires the caller-supplied session"
    import sysmon_core
    set rl_path to sysmon_core.unique_temp_path("tests/fixtures/tmp-sysmon-slice3-release-session.lock", "t")
    if files.exists(rl_path) is yes then
        files.delete(rl_path)
    end
    set rl_acquired to sysmon_core.acquire_lock(rl_path, 1, "owner-session", "tests/fixtures/proc")
    expect rl_acquired.ok to be yes
    set rl_wrong to sysmon_core.release_lock(rl_path, 1, "wrong-session")
    expect rl_wrong.ok to be no
    expect text.contains(rl_wrong.message, "another session") to be yes
    expect files.exists(rl_path) to be yes
    set rl_blank to sysmon_core.release_lock(rl_path, 1, "")
    expect rl_blank.ok to be no
    expect text.contains(rl_blank.message, "session") to be yes
    expect files.exists(rl_path) to be yes
    set rl_good to sysmon_core.release_lock(rl_path, 1, "owner-session")
    expect rl_good.ok to be yes
    expect files.exists(rl_path) to be no
end
test "sysmon edge: same-PID and legacy locks are reclaimable without process identity"
    import sysmon_core
    set sl_path to sysmon_core.unique_temp_path("tests/fixtures/tmp-sysmon-slice3-stale-identity.lock", "t")
    for each sl_old in [sl_path, sl_path + ".reclaim"]
        if files.exists(sl_old) is yes then
            files.delete(sl_old)
        end
    end
    set sl_root to "tests/fixtures/proc"
    set sl_live_start to sysmon_core.process_starttime_for(sl_root, 1)
    expect sl_live_start is not nothing to be yes
    // Legacy live-PID lock without starttime is reclaimable by another PID.
    set sl_legacy to {pid: 1, session: "legacy", started_at: "", started_epoch: 1, heartbeat: time.now().seconds, heartbeat_uptime: sysmon_core.monotonic_uptime_seconds(), beats: 0, app: "sysmon", version: "0.2.0", proc_root: sl_root}
    files.write(sl_path, json.stringify(sl_legacy) + "\n")
    set sl_reclaim to sysmon_core.acquire_lock(sl_path, 2, "two", sl_root)
    expect sl_reclaim.ok to be yes
    expect sl_reclaim.stale to be yes
    expect sysmon_core.release_lock_session(sl_path, 2, "two").released to be yes
    // Same-PID legacy lock is also reclaimable instead of blocking forever.
    files.write(sl_path, json.stringify(sl_legacy) + "\n")
    set sl_same_legacy to sysmon_core.acquire_lock(sl_path, 1, "fresh", sl_root)
    expect sl_same_legacy.ok to be yes
    expect sl_same_legacy.stale to be yes
    expect sysmon_core.release_lock_session(sl_path, 1, "fresh").released to be yes
    // Same-PID lock with a mismatched starttime is PID reuse and reclaimable.
    set sl_reused to {pid: 1, session: "ghost", started_at: "", started_epoch: 1, heartbeat: time.now().seconds, heartbeat_uptime: sysmon_core.monotonic_uptime_seconds(), beats: 0, app: "sysmon", version: "0.2.0", proc_root: sl_root, starttime: sl_live_start + 999999}
    files.write(sl_path, json.stringify(sl_reused) + "\n")
    set sl_reused_acq to sysmon_core.acquire_lock(sl_path, 1, "new", sl_root)
    expect sl_reused_acq.ok to be yes
    expect sl_reused_acq.stale to be yes
    expect sysmon_core.release_lock_session(sl_path, 1, "new").released to be yes
    // Same-PID lock with the exact matching starttime still blocks.
    set sl_conflict to {pid: 1, session: "owner", started_at: "", started_epoch: 1, heartbeat: time.now().seconds, heartbeat_uptime: sysmon_core.monotonic_uptime_seconds(), beats: 0, app: "sysmon", version: "0.2.0", proc_root: sl_root, starttime: sl_live_start}
    files.write(sl_path, json.stringify(sl_conflict) + "\n")
    set sl_blocked to sysmon_core.acquire_lock(sl_path, 1, "other", sl_root)
    expect sl_blocked.ok to be no
    expect text.contains(sl_blocked.message, "already exists") to be yes
    if files.exists(sl_path) is yes then
        files.delete(sl_path)
    end
end
test "sysmon edge: replay state rejects nested JSON and untracked copied checkpoints"
    import sysmon_core
    set sd_home_state to sysmon_core.unique_temp_path("/tmp/tmp-sysmon-slice3-state", "t")
    set sd_home_key to sd_home_state + ".key"
    set sd_prefix to text.slice(sd_home_state, 5, length(sd_home_state) - 5)
    expect sysmon_core.checkpoint_set_path_overrides(sd_home_state, sd_home_key).ok to be yes
    set sd_path to sysmon_core.checkpoint_state_path()
    expect sd_path to be sd_home_state
    expect text.starts_with(sd_path, "/tmp/") to be yes
    set sd_deep to ""
    set sd_round to 0
    while sd_round < 40
        set sd_deep to sd_deep + "{\"a\":"
        set sd_round to sd_round + 1
    end
    set sd_deep to sd_deep + "1"
    set sd_close to 0
    while sd_close < 40
        set sd_deep to sd_deep + "}"
        set sd_close to sd_close + 1
    end
    files.write(sd_path, sd_deep)
    set sd_deep_read to sysmon_core.checkpoint_state_read()
    expect sd_deep_read.ok to be no
    expect text.contains(sd_deep_read.message, "deeply nested") to be yes
    files.delete(sd_path)
    set sd_orig to sysmon_core.unique_temp_path("tests/fixtures/tmp-sysmon-slice3-tracked.ckpt", "t")
    set sd_copy to sysmon_core.unique_temp_path("tests/fixtures/tmp-sysmon-slice3-copied.ckpt", "t")
    set sd_fixture_prefix to text.slice(sd_orig, 15, length(sd_orig) - 15)
    for each sd_name in path.list("tests/fixtures")
        if text.starts_with(sd_name, sd_fixture_prefix) then
            files.delete("tests/fixtures/" + sd_name)
        end
    end
    set sd_options to {interval: 1, sort_field: "cpu", sort_desc: yes, page_size: 15}
    set sd_history to sysmon_core.initial_history(3)
    expect sysmon_core.save_checkpoint(sd_orig, sd_history, sd_options).ok to be yes
    expect sysmon_core.read_checkpoint(sd_orig).ok to be yes
    files.copy(sd_orig, sd_copy)
    set sd_copy_read to sysmon_core.read_checkpoint(sd_copy)
    expect sd_copy_read.ok to be no
    expect text.contains(sd_copy_read.message, "not recorded") to be yes
    files.delete(sd_copy)
    files.delete(sd_orig)
    expect sysmon_core.checkpoint_clear_path_overrides() to be yes
    expect sysmon_core.checkpoint_path_overrides_status().active to be no
    for each sd_name in path.list("/tmp")
        if text.starts_with(sd_name, sd_prefix) then
            files.delete("/tmp/" + sd_name)
        end
    end
    for each sd_name in path.list("tests/fixtures")
        if text.starts_with(sd_name, sd_fixture_prefix) then
            files.delete("tests/fixtures/" + sd_name)
        end
    end
end
test "sysmon edge: replay state table overflow fails closed without losing existing paths"
    import sysmon_core
    set so_paths to []
    set so_index to 0
    while so_index < 4096
        set so_paths to push(so_paths, {path: "/tmp/sysmon-overflow-" + to_text(so_index), generation: 1})
        set so_index to so_index + 1
    end
    set so_state to {ok: yes, missing: no, next_generation: 4097, paths: so_paths, message: ""}
    set so_after to sysmon_core.checkpoint_state_set_generation(so_state, "/tmp/sysmon-overflow-new", 1, no)
    expect length(so_after.paths) to be 4096
    expect sysmon_core.checkpoint_state_find(so_after, "/tmp/sysmon-overflow-new") is nothing to be yes
    set so_home_state to sysmon_core.unique_temp_path("/tmp/tmp-sysmon-slice3-overflow-state", "t")
    set so_home_key to so_home_state + ".key"
    set so_prefix to text.slice(so_home_state, 5, length(so_home_state) - 5)
    expect sysmon_core.checkpoint_set_path_overrides(so_home_state, so_home_key).ok to be yes
    set so_state_path to sysmon_core.checkpoint_state_path()
    expect so_state_path to be so_home_state
    set so_write_state to {ok: yes, missing: no, next_generation: 5000, paths: so_after.paths, message: ""}
    expect sysmon_core.checkpoint_state_write(so_write_state) to be yes
    set so_ckpt to sysmon_core.unique_temp_path("tests/fixtures/tmp-sysmon-overflow-write.ckpt", "t")
    if files.exists(so_ckpt) is yes then
        files.delete(so_ckpt)
    end
    set so_options to {interval: 1, sort_field: "cpu", sort_desc: yes, page_size: 15}
    set so_saved to sysmon_core.save_checkpoint(so_ckpt, sysmon_core.initial_history(3), so_options)
    expect so_saved.ok to be no
    expect text.contains(so_saved.message, "full") to be yes
    expect files.exists(so_ckpt) to be no
    set so_persisted to sysmon_core.checkpoint_state_read()
    expect so_persisted.ok to be yes
    expect length(so_persisted.paths) to be 4096
    expect sysmon_core.checkpoint_clear_path_overrides() to be yes
    for each so_name in path.list("/tmp")
        if text.starts_with(so_name, so_prefix) then
            files.delete("/tmp/" + so_name)
        end
    end
end
test "sysmon edge: orphan reclaim guards block legacy markers but stale timed guards recover"
    import sysmon_core
    set og_path to sysmon_core.unique_temp_path("tests/fixtures/tmp-sysmon-slice3-orphan-guard.lock", "t")
    set og_guard to og_path + ".reclaim"
    for each og_old in [og_path, og_guard]
        if files.exists(og_old) is yes then
            files.delete(og_old)
        end
    end
    files.write(og_guard, "reclaim\n")
    set og_legacy to sysmon_core.acquire_lock(og_path, 2, "two", "tests/fixtures/proc")
    expect og_legacy.ok to be no
    expect text.contains(og_legacy.message, "reclaimed") to be yes
    expect files.exists(og_guard) to be yes
    files.delete(og_guard)
    set og_stale_epoch to time.now().seconds - 3600
    files.write(og_guard, json.stringify({guard: "sysmon-lock-guard", epoch: og_stale_epoch}) + "\n")
    set og_recovered to sysmon_core.acquire_lock(og_path, 2, "two", "tests/fixtures/proc")
    expect og_recovered.ok to be yes
    expect sysmon_core.release_lock_session(og_path, 2, "two").released to be yes
    expect files.exists(og_path) to be no
end
test "sysmon edge: session tokens are cryptographic and key paths avoid relative CWD"
    import sysmon_core
    set ck_one to sysmon_core.new_session(42)
    set ck_two to sysmon_core.new_session(42)
    expect ck_one is not ck_two to be yes
    set ck_parts to text.split(ck_one, "-")
    expect length(ck_parts) to be 2
    expect ck_parts[0] to be "42"
    expect sysmon_core.is_lower_hex_64(ck_parts[1]) to be yes
    expect text.starts_with(sysmon_core.checkpoint_key_path(), "/") to be yes
    expect text.starts_with(sysmon_core.checkpoint_state_lock_path(), "/") to be yes
    expect sysmon_core.sysmon_trusted_home_text("") to be ""
    expect sysmon_core.sysmon_trusted_home_text(".") to be ""
    expect sysmon_core.sysmon_trusted_home_text("relative/home") to be ""
    expect sysmon_core.sysmon_trusted_home_text("/") to be ""
    expect sysmon_core.sysmon_trusted_home_text("/tmp/sysmon-home") to be "/tmp/sysmon-home"
    expect sysmon_core.sysmon_trusted_home_text("/tmp/../etc") to be ""
    expect sysmon_core.sysmon_trusted_home_text("/tmp/./home") to be ""
    expect sysmon_core.sysmon_trusted_home_text("/tmp//home") to be ""
    expect sysmon_core.sysmon_trusted_home_text("/tmp/home/") to be ""
    expect sysmon_core.sysmon_trusted_home_text("/tmp/home\n") to be ""
    expect sysmon_core.sysmon_trusted_home_text(" /tmp/home") to be ""
    expect sysmon_core.sysmon_trusted_home_text("/tmp/ho\u202eme") to be ""
    expect sysmon_core.sysmon_trusted_home_text("/tmp/home\u0085") to be ""
    expect sysmon_core.checkpoint_set_path_overrides("/tmp/../etc/state", "/tmp/key").ok to be no
    expect sysmon_core.checkpoint_set_path_overrides("/tmp/state", "/tmp/../key").ok to be no
    expect sysmon_core.checkpoint_set_path_overrides("relative/state", "/tmp/key").ok to be no
    expect sysmon_core.checkpoint_set_path_overrides("/tmp/state", "relative/key").ok to be no
    expect sysmon_core.checkpoint_path_overrides_status().active to be no
    expect sysmon_core.acquire_lock("/tmp/sysmon-empty-session.lock", 1, "", "tests/fixtures/proc").ok to be no
end
