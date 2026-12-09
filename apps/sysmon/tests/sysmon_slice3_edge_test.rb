// Sysmon Slice 3 edge-case tests.
//
// These deterministic tests cover persistence-write ordering, recovery when a
// primary is missing but its backup is corrupt, on-demand repair that must not
// touch a healthy primary, blank-session lock rejection, and one-shot format
// CLI completeness. They only touch the fixed fixtures tree and remove every
// temporary file they create.
test "sysmon edge: checkpoint writes keep the previous good backup and replace a corrupt primary"
    import sysmon_core
    set se_path to "tests/fixtures/tmp-sysmon-slice3-backup-order.ckpt"
    set se_prefix to "tmp-sysmon-slice3-backup-order.ckpt"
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
end
test "sysmon edge: a missing primary with a corrupt backup is quarantined and starts fresh"
    import sysmon_core
    set sm_path to "tests/fixtures/tmp-sysmon-slice3-missing-bad.ckpt"
    set sm_prefix to "tmp-sysmon-slice3-missing-bad.ckpt"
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
end
test "sysmon edge: repairing from backup leaves an already valid primary untouched"
    import sysmon_core
    set sv_path to "tests/fixtures/tmp-sysmon-slice3-valid-repair.ckpt"
    set sv_prefix to "tmp-sysmon-slice3-valid-repair.ckpt"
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
end
test "sysmon edge: blank-session lock payloads are invalid and reclaimable"
    import sysmon_core
    expect sysmon_core.lock_valid({pid: 1, session: "real"}) to be yes
    expect sysmon_core.lock_valid({pid: 1, session: ""}) to be no
    expect sysmon_core.lock_valid({pid: 1, session: "   "}) to be no
    set sb_path to "tests/fixtures/tmp-sysmon-slice3-blank-session.lock"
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
    set bp_path to "tests/fixtures/tmp-sysmon-slice3-backup-blocked.ckpt"
    set bp_backup to bp_path + ".bak"
    // The checked-in fixture directory occupies the backup path so the rename
    // that publishes a fresh backup fails deterministically.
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
end
