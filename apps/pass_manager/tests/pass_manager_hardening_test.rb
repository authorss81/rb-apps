// Hardening tests: schema validation, persistence, recovery, locks, and CLI.
test "vault shape validation rejects malformed vaults"
    import PassManager
    set t_vault to PassManager.new_vault_with_salt("master", "00112233445566778899aabbccddeeff", 4)
    expect PassManager.vault_shape(t_vault).ok to be yes
    expect PassManager.vault_shape("text").ok to be no
    expect PassManager.vault_shape([1, 2]).kind to be "schema"
    set t_version to {version: 2, salt: t_vault.salt, iterations: 4, check: t_vault.check, entries: []}
    expect PassManager.vault_shape(t_version).kind to be "version"
    set t_salt to {version: 1, salt: "short", iterations: 4, check: t_vault.check, entries: []}
    expect PassManager.vault_shape(t_salt).ok to be no
    set t_iterations to {version: 1, salt: t_vault.salt, iterations: 0, check: t_vault.check, entries: []}
    expect PassManager.vault_shape(t_iterations).ok to be no
    set t_entries to {version: 1, salt: t_vault.salt, iterations: 4, check: t_vault.check, entries: "no"}
    expect PassManager.vault_shape(t_entries).ok to be no
    set t_entry to {version: 1, salt: t_vault.salt, iterations: 4, check: t_vault.check, entries: [{label: "alpha"}]}
    expect PassManager.vault_shape(t_entry).ok to be no
    set t_duplicate to {version: 1, salt: t_vault.salt, iterations: 4, check: t_vault.check, entries: [{label: "alpha", blob: "x"}, {label: "alpha", blob: "y"}]}
    expect PassManager.vault_shape(t_duplicate).ok to be no
    set t_blank to {version: 1, salt: t_vault.salt, iterations: 4, check: t_vault.check, entries: [{label: "", blob: "x"}]}
    expect PassManager.vault_shape(t_blank).ok to be no
    expect PassManager.check_vault("not a vault", "master").ok to be no
    expect PassManager.check_vault(t_entries, "master").ok to be no
end
test "entry validation rejects bad records"
    import PassManager
    set t_vault to PassManager.new_vault_with_salt("master", "00112233445566778899aabbccddeeff", 4)
    set t_missing to PassManager.vault_add(t_vault, "master", {username: "alice"})
    expect t_missing.ok to be no
    expect contains(t_missing.error, "entry name is required") to be yes
    set t_not_record to PassManager.vault_add(t_vault, "master", "not an entry")
    expect t_not_record.ok to be no
    expect contains(t_not_record.error, "entry must be an object") to be yes
    set t_bad_user to PassManager.vault_add(t_vault, "master", {name: "github", username: 3})
    expect t_bad_user.ok to be no
    expect contains(t_bad_user.error, "username must be text") to be yes
    set t_bad_notes to PassManager.vault_add(t_vault, "master", {name: "github", notes: [1]})
    expect t_bad_notes.ok to be no
    expect contains(t_bad_notes.error, "notes must be text") to be yes
    set t_ok to PassManager.vault_add(t_vault, "master", {name: "github", username: "alice", password: "s3cret", notes: ""})
    expect t_ok.ok to be yes
end
test "save_vault writes atomically and leaves no temporary files"
    import PassManager
    set t_tmp to ".pm_" + text.replace(uuid.generate(), "-", "") + "_"
    set t_path to "tests/" + t_tmp + "hard_atomic.json"
    set t_prefix to t_tmp + "hard_atomic.json.tmp."
    if files.exists(t_path) then
        files.delete(t_path)
    end
    set t_names to path.list("tests")
    for each t_name in t_names
        if starts_with(t_name, t_prefix) then
            files.delete("tests/" + t_name)
        end
    end
    set t_vault to PassManager.new_vault_with_salt("master", "00112233445566778899aabbccddeeff", 4)
    set t_saved to PassManager.save_vault(t_vault, t_path)
    expect t_saved.ok to be yes
    expect t_saved.path to be t_path
    expect files.exists(t_path) to be yes
    set t_names to path.list("tests")
    set t_leftovers to 0
    for each t_name in t_names
        if starts_with(t_name, t_prefix) then
            set t_leftovers to t_leftovers + 1
        end
    end
    expect t_leftovers to be 0
    set t_loaded to PassManager.load_vault(t_path)
    expect t_loaded.ok to be yes
    expect t_loaded.vault.salt to be t_vault.salt
    files.delete(t_path)
end
test "save_vault rejects empty paths invalid vaults and bad destinations"
    import PassManager
    set t_tmp to ".pm_" + text.replace(uuid.generate(), "-", "") + "_"
    set t_vault to PassManager.new_vault_with_salt("master", "00112233445566778899aabbccddeeff", 4)
    set t_empty to PassManager.save_vault(t_vault, "")
    expect t_empty.ok to be no
    expect contains(t_empty.error, "no vault path given") to be yes
    set t_invalid to PassManager.save_vault({version: 1}, "tests/" + t_tmp + "hard_invalid.json")
    expect t_invalid.ok to be no
    expect contains(t_invalid.error, "cannot save vault") to be yes
    set t_missing_dir to PassManager.save_vault(t_vault, "tests/" + t_tmp + "missing_dir/vault.json")
    expect t_missing_dir.ok to be no
    expect contains(t_missing_dir.error, "cannot write") to be yes
    set t_directory to PassManager.save_vault(t_vault, "tests")
    expect t_directory.ok to be no
end
test "save_vault_with_backup keeps the previous vault"
    import PassManager
    set t_tmp to ".pm_" + text.replace(uuid.generate(), "-", "") + "_"
    set t_path to "tests/" + t_tmp + "hard_backup.json"
    set t_backup to t_path + ".bak"
    if files.exists(t_path) then
        files.delete(t_path)
    end
    if files.exists(t_backup) then
        files.delete(t_backup)
    end
    set t_vault to PassManager.new_vault_with_salt("master", "00112233445566778899aabbccddeeff", 4)
    set t_vault to PassManager.vault_add(t_vault, "master", {name: "alpha", username: "a", password: "1", notes: ""}).vault
    expect PassManager.save_vault(t_vault, t_path).ok to be yes
    set t_vault_two to PassManager.vault_add(t_vault, "master", {name: "beta", username: "b", password: "2", notes: ""}).vault
    set t_saved to PassManager.save_vault_with_backup(t_vault_two, t_path)
    expect t_saved.ok to be yes
    expect t_saved.backup to be t_backup
    expect files.exists(t_backup) to be yes
    set t_old to PassManager.load_vault(t_backup)
    expect t_old.ok to be yes
    expect length(t_old.vault.entries) to be 1
    expect PassManager.vault_get(t_old.vault, "master", "alpha").ok to be yes
    expect PassManager.vault_get(t_old.vault, "master", "beta").ok to be no
    set t_new to PassManager.load_vault(t_path)
    expect length(t_new.vault.entries) to be 2
    files.delete(t_path)
    files.delete(t_backup)
end
test "load_vault handles BOM empty malformed and unsupported files"
    import PassManager
    set t_tmp to ".pm_" + text.replace(uuid.generate(), "-", "") + "_"
    set t_path to "tests/" + t_tmp + "hard_load.json"
    set t_missing to PassManager.load_vault("tests/" + t_tmp + "hard_missing_vault.json")
    expect t_missing.ok to be no
    expect t_missing.kind to be "missing"
    expect contains(t_missing.error, "vault not found") to be yes
    set t_vault to PassManager.new_vault_with_salt("master", "00112233445566778899aabbccddeeff", 4)
    expect PassManager.save_vault(t_vault, t_path).ok to be yes
    set t_text to files.read(t_path)
    files.write(t_path, bytes.text([239, 187, 191]) + t_text)
    expect PassManager.load_vault(t_path).ok to be yes
    files.write(t_path, "   \n")
    set t_empty to PassManager.load_vault(t_path)
    expect t_empty.ok to be no
    expect t_empty.kind to be "parse"
    files.write(t_path, "{broken")
    set t_bad to PassManager.load_vault(t_path)
    expect t_bad.ok to be no
    expect t_bad.kind to be "parse"
    files.write(t_path, "[1, 2, 3]")
    set t_list to PassManager.load_vault(t_path)
    expect t_list.ok to be no
    expect t_list.kind to be "schema"
    set t_future to {version: 2, salt: t_vault.salt, iterations: 4, check: t_vault.check, entries: []}
    files.write(t_path, json.stringify(t_future))
    set t_version to PassManager.load_vault(t_path)
    expect t_version.ok to be no
    expect t_version.kind to be "version"
    files.delete(t_path)
end
test "load_vault_with_recovery restores a valid backup"
    import PassManager
    set t_tmp to ".pm_" + text.replace(uuid.generate(), "-", "") + "_"
    set t_path to "tests/" + t_tmp + "hard_recover.json"
    set t_backup to t_path + ".bak"
    set t_prefix to t_tmp + "hard_recover.json.corrupt."
    if files.exists(t_path) then
        files.delete(t_path)
    end
    if files.exists(t_backup) then
        files.delete(t_backup)
    end
    set t_vault to PassManager.new_vault_with_salt("master", "00112233445566778899aabbccddeeff", 4)
    set t_vault to PassManager.vault_add(t_vault, "master", {name: "alpha", username: "a", password: "1", notes: ""}).vault
    expect PassManager.save_vault(t_vault, t_path).ok to be yes
    set t_backup_result to PassManager.backup_vault_file(t_path)
    expect t_backup_result.ok to be yes
    files.write(t_path, "{broken")
    set t_recovered to PassManager.load_vault_with_recovery(t_path)
    expect t_recovered.ok to be yes
    expect t_recovered.recovered to be yes
    expect t_recovered.source to be "backup"
    expect t_recovered.quarantine is not "" to be yes
    expect files.exists(t_recovered.quarantine) to be yes
    expect files.read(t_recovered.quarantine) to be "{broken"
    expect files.exists(t_path) to be yes
    set t_loaded to PassManager.load_vault(t_path)
    expect t_loaded.ok to be yes
    expect PassManager.vault_get(t_loaded.vault, "master", "alpha").ok to be yes
    if files.exists(t_path) then
        files.delete(t_path)
    end
    if files.exists(t_backup) then
        files.delete(t_backup)
    end
    if files.exists(t_recovered.quarantine) then
        files.delete(t_recovered.quarantine)
    end
    set t_names to path.list("tests")
    for each t_name in t_names
        if starts_with(t_name, t_prefix) then
            files.delete("tests/" + t_name)
        end
    end
end
test "load_vault_with_recovery keeps the primary intact without a valid backup"
    import PassManager
    set t_tmp to ".pm_" + text.replace(uuid.generate(), "-", "") + "_"
    set t_path to "tests/" + t_tmp + "hard_recover_solo.json"
    set t_backup to t_path + ".bak"
    if files.exists(t_path) then
        files.delete(t_path)
    end
    if files.exists(t_backup) then
        files.delete(t_backup)
    end
    files.write(t_path, "{not valid json")
    set t_recovered to PassManager.load_vault_with_recovery(t_path)
    expect t_recovered.ok to be no
    expect t_recovered.recovered to be no
    expect t_recovered.quarantine to be ""
    expect files.exists(t_path) to be yes
    expect files.read(t_path) to be "{not valid json"
    files.delete(t_path)
end
test "load_vault_with_recovery leaves valid and future vaults alone"
    import PassManager
    set t_tmp to ".pm_" + text.replace(uuid.generate(), "-", "") + "_"
    set t_path to "tests/" + t_tmp + "hard_recover_valid.json"
    if files.exists(t_path) then
        files.delete(t_path)
    end
    set t_vault to PassManager.new_vault_with_salt("master", "00112233445566778899aabbccddeeff", 4)
    expect PassManager.save_vault(t_vault, t_path).ok to be yes
    set t_valid to PassManager.load_vault_with_recovery(t_path)
    expect t_valid.ok to be yes
    expect t_valid.recovered to be no
    expect t_valid.quarantine to be ""
    set t_future to {version: 2, salt: t_vault.salt, iterations: 4, check: t_vault.check, entries: []}
    files.write(t_path, json.stringify(t_future))
    set t_unchanged to PassManager.load_vault_with_recovery(t_path)
    expect t_unchanged.ok to be no
    expect t_unchanged.quarantine to be ""
    expect files.exists(t_path) to be yes
    files.delete(t_path)
end
test "quarantine_vault creates unique names"
    import PassManager
    set t_tmp to ".pm_" + text.replace(uuid.generate(), "-", "") + "_"
    set t_path to "tests/" + t_tmp + "hard_quarantine.json"
    if files.exists(t_path) then
        files.delete(t_path)
    end
    files.write(t_path, "one")
    set t_first to PassManager.quarantine_vault(t_path)
    expect t_first is not "" to be yes
    files.write(t_path, "two")
    set t_second to PassManager.quarantine_vault(t_path)
    expect t_second is not "" to be yes
    expect t_second is not t_first to be yes
    expect files.exists(t_first) to be yes
    expect files.exists(t_second) to be yes
    files.delete(t_first)
    files.delete(t_second)
    expect PassManager.quarantine_vault("") to be ""
    expect PassManager.quarantine_vault("tests/" + t_tmp + "hard_missing_quarantine.json") to be ""
end
test "backup and copy helpers report missing sources"
    import PassManager
    set t_tmp to ".pm_" + text.replace(uuid.generate(), "-", "") + "_"
    set t_missing to "tests/" + t_tmp + "hard_missing_backup.json"
    if files.exists(t_missing) then
        files.delete(t_missing)
    end
    set t_none to PassManager.backup_vault_file(t_missing)
    expect t_none.ok to be yes
    expect t_none.path to be ""
    set t_copy to PassManager.copy_vault_file(t_missing, "tests/" + t_tmp + "hard_copy.json")
    expect t_copy.ok to be no
    expect contains(t_copy.error, "vault not found") to be yes
    set t_path to "tests/" + t_tmp + "hard_copy_source.json"
    set t_backup to t_path + ".bak"
    set t_vault to PassManager.new_vault_with_salt("master", "00112233445566778899aabbccddeeff", 4)
    expect PassManager.save_vault(t_vault, t_path).ok to be yes
    set t_backed to PassManager.backup_vault_file(t_path)
    expect t_backed.ok to be yes
    expect t_backed.path to be t_backup
    expect files.read(t_backup) to be files.read(t_path)
    set t_explicit to PassManager.copy_vault_file(t_path, "tests/" + t_tmp + "hard_copy_dest.json")
    expect t_explicit.ok to be yes
    expect files.exists("tests/" + t_tmp + "hard_copy_dest.json") to be yes
    files.delete(t_path)
    files.delete(t_backup)
    files.delete("tests/" + t_tmp + "hard_copy_dest.json")
end
test "vault rename update stats and export preserve entries"
    import PassManager
    set t_vault to PassManager.new_vault_with_salt("master", "00112233445566778899aabbccddeeff", 4)
    set t_vault to PassManager.vault_add(t_vault, "master", {name: "github", username: "alice", password: "s3cret", notes: "work"}).vault
    set t_renamed to PassManager.vault_rename(t_vault, "master", "github", "gitlab")
    expect t_renamed.ok to be yes
    expect PassManager.vault_get(t_renamed.vault, "master", "gitlab").ok to be yes
    expect PassManager.vault_get(t_renamed.vault, "master", "github").ok to be no
    expect PassManager.vault_rename(t_renamed.vault, "master", "github", "other").ok to be no
    set t_updated to PassManager.vault_update(t_renamed.vault, "master", "gitlab", {username: "bob", notes: "updated"})
    expect t_updated.ok to be yes
    expect t_updated.entry.username to be "bob"
    expect t_updated.entry.password to be "s3cret"
    expect t_updated.entry.notes to be "updated"
    set t_stats to PassManager.vault_stats(t_updated.vault, "master")
    expect t_stats.ok to be yes
    expect t_stats.count to be 1
    set t_exported to PassManager.vault_export(t_updated.vault, "master")
    expect t_exported.ok to be yes
    expect t_exported.count to be 1
    expect t_exported.entries[0].name to be "gitlab"
    expect PassManager.vault_stats(t_updated.vault, "wrong").ok to be no
    expect PassManager.vault_export(t_updated.vault, "wrong").ok to be no
    expect PassManager.vault_update(t_updated.vault, "master", "missing", {notes: "x"}).ok to be no
end
test "corrupted entry blobs are reported by vault reads"
    import PassManager
    set t_vault to PassManager.new_vault_with_salt("master", "00112233445566778899aabbccddeeff", 4)
    set t_vault to PassManager.vault_add(t_vault, "master", {name: "github", username: "alice", password: "s3cret", notes: ""}).vault
    set t_bad to PassManager.copy_vault(t_vault)
    set t_blob to t_vault.entries[0].blob
    set t_bad_blob to "AAAA" + text.slice(t_blob, 4, length(t_blob) - 4)
    set t_bad.entries to [{label: "github", blob: t_bad_blob}]
    set t_bad.integrity to PassManager.vault_integrity_value(t_bad.version, t_bad.salt, t_bad.iterations, t_bad.check, t_bad.entries)
    set t_got to PassManager.vault_get(t_bad, "master", "github")
    expect t_got.ok to be no
    expect contains(t_got.error, "entry is corrupted") to be yes
    expect PassManager.vault_list(t_bad, "master").ok to be no
    expect PassManager.vault_stats(t_bad, "master").ok to be no
    expect PassManager.vault_change_password(t_bad, "master", "new").ok to be no
end
test "cooperative locks block live owners and reclaim stale ones"
    import PassManager
    set t_tmp to ".pm_" + text.replace(uuid.generate(), "-", "") + "_"
    set t_path to "tests/" + t_tmp + "hard_lock.lock"
    if files.exists(t_path) then
        files.delete(t_path)
    end
    set t_pid to PassManager.current_pid()
    set t_acquired to PassManager.acquire_lock(t_path, t_pid, "one", "/proc")
    expect t_acquired.ok to be yes
    expect files.exists(t_path) to be yes
    set t_blocked to PassManager.acquire_lock(t_path, t_pid + 1, "two", "/proc")
    expect t_blocked.ok to be no
    expect contains(t_blocked.message, "another pass_manager command") to be yes
    set t_released to PassManager.release_lock(t_path, t_pid)
    expect t_released.ok to be yes
    expect files.exists(t_path) to be no
    files.write(t_path, json.stringify({pid: 1, session: "live", epoch: time.now().seconds, app: "pass_manager", version: "0.2.0"}))
    set t_live to PassManager.acquire_lock(t_path, t_pid, "three", "/proc")
    expect t_live.ok to be no
    set t_refused to PassManager.release_lock(t_path, t_pid)
    expect t_refused.ok to be no
    expect contains(t_refused.message, "owned by pid") to be yes
    files.delete(t_path)
    files.write(t_path, "not json")
    set t_corrupt to PassManager.acquire_lock(t_path, t_pid, "four", "/proc")
    expect t_corrupt.ok to be yes
    expect t_corrupt.stale to be yes
    PassManager.release_lock(t_path, t_pid)
    files.write(t_path, json.stringify({pid: 999999, session: "dead", epoch: time.now().seconds, app: "pass_manager", version: "0.2.0"}))
    set t_stale to PassManager.acquire_lock(t_path, t_pid, "five", "/proc")
    expect t_stale.ok to be yes
    expect t_stale.stale to be yes
    PassManager.release_lock(t_path, t_pid)
end
test "run_command init add get list remove persists and cleans its lock"
    import PassManager
    set t_tmp to ".pm_" + text.replace(uuid.generate(), "-", "") + "_"
    set t_path to "tests/" + t_tmp + "hard_cli.json"
    set t_backup to t_path + ".bak"
    set t_lock to t_path + ".lock"
    if files.exists(t_path) then
        files.delete(t_path)
    end
    if files.exists(t_backup) then
        files.delete(t_backup)
    end
    if files.exists(t_lock) then
        files.delete(t_lock)
    end
    set t_init to PassManager.run_command(t_path, ["--password", "master", "--iterations", "4", "init"], 1800000000)
    expect t_init.ok to be yes
    expect files.exists(t_path) to be yes
    set t_added to PassManager.run_command(t_path, ["--password", "master", "--notes", "work", "add", "github", "alice", "s3cret"], 1800000001)
    expect t_added.ok to be yes
    expect t_added.changed to be yes
    expect contains(t_added.output, "github") to be yes
    set t_list to PassManager.run_command(t_path, ["--password", "master", "list"], 1800000002)
    expect t_list.ok to be yes
    expect t_list.output to be "github"
    set t_get to PassManager.run_command(t_path, ["--password", "master", "get", "github"], 1800000003)
    expect t_get.ok to be yes
    expect contains(t_get.output, "username: alice") to be yes
    set t_json to PassManager.run_command(t_path, ["--password", "master", "--json", "get", "github"], 1800000004)
    expect t_json.ok to be yes
    set t_parsed to json.parse(t_json.output)
    expect t_parsed.password to be "s3cret"
    set t_stats to PassManager.run_command(t_path, ["--password", "master", "stats"], 1800000005)
    expect t_stats.output to be "Entries: 1"
    set t_removed to PassManager.run_command(t_path, ["--password", "master", "remove", "github"], 1800000006)
    expect t_removed.ok to be yes
    set t_empty to PassManager.run_command(t_path, ["--password", "master", "list"], 1800000007)
    expect t_empty.output to be ""
    expect files.exists(t_lock) to be no
    files.delete(t_path)
    if files.exists(t_backup) then
        files.delete(t_backup)
    end
end
test "run_command supports passwd rename update stats and export"
    import PassManager
    set t_tmp to ".pm_" + text.replace(uuid.generate(), "-", "") + "_"
    set t_path to "tests/" + t_tmp + "hard_cli_ops.json"
    if files.exists(t_path) then
        files.delete(t_path)
    end
    if files.exists(t_path + ".bak") then
        files.delete(t_path + ".bak")
    end
    set t_init to PassManager.run_command(t_path, ["--password", "master", "--iterations", "4", "init"], 1800000000)
    expect t_init.ok to be yes
    expect PassManager.run_command(t_path, ["--password", "master", "add", "github", "alice", "s3cret"], 1800000001).ok to be yes
    set t_changed to PassManager.run_command(t_path, ["--password", "master", "--new-password", "better", "passwd"], 1800000002)
    expect t_changed.ok to be yes
    expect PassManager.run_command(t_path, ["--password", "master", "check"], 1800000003).ok to be no
    expect PassManager.run_command(t_path, ["--password", "better", "check"], 1800000004).ok to be yes
    expect PassManager.run_command(t_path, ["--password", "better", "rename", "github", "gitlab"], 1800000005).ok to be yes
    set t_updated to PassManager.run_command(t_path, ["--password", "better", "--username", "bob", "--secret", "p2", "--notes", "updated", "update", "gitlab"], 1800000006)
    expect t_updated.ok to be yes
    set t_get to PassManager.run_command(t_path, ["--password", "better", "get", "gitlab"], 1800000007)
    expect contains(t_get.output, "username: bob") to be yes
    expect contains(t_get.output, "password: p2") to be yes
    expect contains(t_get.output, "notes: updated") to be yes
    set t_stats_json to PassManager.run_command(t_path, ["--password", "better", "--json", "stats"], 1800000008)
    expect json.parse(t_stats_json.output).count to be 1
    set t_export to PassManager.run_command(t_path, ["--password", "better", "export"], 1800000009)
    set t_exported to json.parse(t_export.output)
    expect length(t_exported) to be 1
    expect t_exported[0].name to be "gitlab"
    files.delete(t_path)
    if files.exists(t_path + ".bak") then
        files.delete(t_path + ".bak")
    end
end
test "run_command generate honours seed and character options"
    import PassManager
    set t_tmp to ".pm_" + text.replace(uuid.generate(), "-", "") + "_"
    set t_path to "tests/" + t_tmp + "hard_generate.json"
    if files.exists(t_path) then
        files.delete(t_path)
    end
    if files.exists(t_path + ".lock") then
        files.delete(t_path + ".lock")
    end
    set t_first to PassManager.run_command(t_path, ["generate", "16", "--seed", "42"], 1800000000)
    set t_second to PassManager.run_command(t_path, ["generate", "16", "--seed", "42"], 1800000001)
    expect t_first.ok to be yes
    expect length(t_first.output) to be 16
    expect t_second.output to be t_first.output
    set t_digits to PassManager.run_command(t_path, ["generate", "12", "--seed", "7", "--no-lowercase", "--no-uppercase", "--no-symbols"], 1800000002)
    expect t_digits.ok to be yes
    set t_chars to PassManager.text_chars(t_digits.output)
    for each t_char in t_chars
        expect contains("0123456789", t_char) to be yes
    end
    set t_none to PassManager.run_command(t_path, ["generate", "8", "--seed", "1", "--no-lowercase", "--no-uppercase", "--no-digits", "--no-symbols"], 1800000003)
    expect t_none.ok to be no
    set t_negative to PassManager.run_command(t_path, ["generate", "-1", "--seed", "1"], 1800000004)
    expect t_negative.ok to be no
    set t_json to PassManager.run_command(t_path, ["generate", "8", "--seed", "1", "--json"], 1800000005)
    expect t_json.ok to be yes
    expect contains(t_json.output, "password") to be yes
    expect files.exists(t_path) to be no
    if files.exists(t_path + ".lock") then
        files.delete(t_path + ".lock")
    end
end
test "run_command backup and recover restore a corrupt vault"
    import PassManager
    set t_tmp to ".pm_" + text.replace(uuid.generate(), "-", "") + "_"
    set t_path to "tests/" + t_tmp + "hard_cli_recover.json"
    set t_backup to t_path + ".bak"
    set t_prefix to t_tmp + "hard_cli_recover.json.corrupt."
    if files.exists(t_path) then
        files.delete(t_path)
    end
    if files.exists(t_backup) then
        files.delete(t_backup)
    end
    expect PassManager.run_command(t_path, ["--password", "master", "--iterations", "4", "init"], 1800000000).ok to be yes
    expect PassManager.run_command(t_path, ["--password", "master", "add", "github", "alice", "s3cret"], 1800000001).ok to be yes
    set t_backed to PassManager.run_command(t_path, ["backup"], 1800000002)
    expect t_backed.ok to be yes
    expect files.exists(t_backup) to be yes
    files.write(t_path, "{broken")
    set t_recovered to PassManager.run_command(t_path, ["--password", "master", "recover"], 1800000003)
    expect t_recovered.ok to be yes
    expect t_recovered.changed to be yes
    expect contains(t_recovered.output, "Recovered vault") to be yes
    set t_get to PassManager.run_command(t_path, ["--password", "master", "get", "github"], 1800000004)
    expect t_get.ok to be yes
    expect contains(t_get.output, "username: alice") to be yes
    files.delete(t_path)
    if files.exists(t_backup) then
        files.delete(t_backup)
    end
    set t_names to path.list("tests")
    for each t_name in t_names
        if starts_with(t_name, t_prefix) then
            files.delete("tests/" + t_name)
        end
    end
end
test "run_command handles help version unknown missing init and force"
    import PassManager
    set t_tmp to ".pm_" + text.replace(uuid.generate(), "-", "") + "_"
    set t_path to "tests/" + t_tmp + "hard_cli_misc.json"
    if files.exists(t_path) then
        files.delete(t_path)
    end
    if files.exists(t_path + ".bak") then
        files.delete(t_path + ".bak")
    end
    set t_help to PassManager.run_command(t_path, ["help"], 1800000000)
    expect t_help.ok to be yes
    expect contains(t_help.output, "Usage:") to be yes
    set t_version to PassManager.run_command(t_path, ["version"], 1800000001)
    expect t_version.ok to be yes
    expect contains(t_version.output, "0.3.0") to be yes
    set t_missing to PassManager.run_command(t_path, ["--password", "master", "list"], 1800000002)
    expect t_missing.ok to be no
    expect contains(t_missing.message, "vault not found") to be yes
    expect PassManager.run_command(t_path, ["--password", "master", "--iterations", "4", "init"], 1800000003).ok to be yes
    set t_again to PassManager.run_command(t_path, ["--password", "master", "--iterations", "4", "init"], 1800000004)
    expect t_again.ok to be no
    expect contains(t_again.message, "already exists") to be yes
    set t_forced to PassManager.run_command(t_path, ["--password", "master", "--iterations", "4", "--force", "init"], 1800000005)
    expect t_forced.ok to be yes
    expect files.exists(t_path + ".bak") to be yes
    set t_unknown to PassManager.run_command(t_path, ["--password", "master", "frobnicate"], 1800000006)
    expect t_unknown.ok to be no
    expect contains(t_unknown.message, "unknown command") to be yes
    files.delete(t_path)
    if files.exists(t_path + ".bak") then
        files.delete(t_path + ".bak")
    end
end
test "parse_cli_options extracts global flags and rejects bad values"
    import PassManager
    set t_parsed to PassManager.parse_cli_options(["--file", "v.json", "--password", "pw", "--new-password", "np", "--json", "--quiet", "--no-lock", "--dry-run", "--force", "--iterations", "8", "--seed", "42", "--length", "12", "--notes", "n", "--username", "u", "--secret", "s", "--no-lowercase", "--no-uppercase", "--no-digits", "--no-symbols", "--", "list", "--dash"])
    expect t_parsed.ok to be yes
    expect t_parsed.options.file to be "v.json"
    expect t_parsed.options.password to be "pw"
    expect t_parsed.options.new_password to be "np"
    expect t_parsed.options.json to be yes
    expect t_parsed.options.quiet to be yes
    expect t_parsed.options.lock to be no
    expect t_parsed.options.dry_run to be yes
    expect t_parsed.options.force to be yes
    expect t_parsed.options.literal to be yes
    expect t_parsed.options.iterations to be 8
    expect t_parsed.options.seed to be 42
    expect t_parsed.options.length to be 12
    expect t_parsed.options.notes to be "n"
    expect t_parsed.options.username to be "u"
    expect t_parsed.options.secret to be "s"
    expect t_parsed.options.lowercase to be no
    expect t_parsed.options.uppercase to be no
    expect t_parsed.options.digits to be no
    expect t_parsed.options.symbols to be no
    expect t_parsed.args to be ["list", "--dash"]
    expect PassManager.parse_cli_options(["--file"]).ok to be no
    expect PassManager.parse_cli_options(["--iterations", "abc"]).ok to be no
    expect PassManager.parse_cli_options(["--seed", "1.5"]).ok to be no
    expect PassManager.parse_cli_options(["--length", "-1"]).ok to be no
    expect PassManager.parse_cli_options(["--iterations", "4096"]).options.iterations to be 4096
    expect PassManager.parse_cli_options(["--iterations", "4097"]).ok to be no
    expect PassManager.parse_cli_options(["--length", "4096"]).ok to be yes
    expect PassManager.parse_cli_options(["--length", "4097"]).ok to be no
end
test "parse_integer_range accepts only whole numbers in range"
    import PassManager
    expect PassManager.parse_integer_range("42", 0, 100).value to be 42
    expect PassManager.parse_integer_range(" 42 ", 0, 100).value to be 42
    expect PassManager.parse_integer_range("-5", -10, 10).value to be -5
    expect PassManager.parse_integer_range("1.5", 0, 100).ok to be no
    expect PassManager.parse_integer_range("1e3", 0, 100).ok to be no
    expect PassManager.parse_integer_range("", 0, 100).ok to be no
    expect PassManager.parse_integer_range("abc", 0, 100).ok to be no
    expect PassManager.parse_integer_range("101", 0, 100).ok to be no
    expect PassManager.parse_integer_range("-11", -10, 10).ok to be no
    expect PassManager.parse_integer_range("999999999999999999999999", 0, 100).ok to be no
end
test "run_command dry-run validates mutations without writing"
    import PassManager
    set t_tmp to ".pm_" + text.replace(uuid.generate(), "-", "") + "_"
    set t_path to "tests/" + t_tmp + "hard_dry_run.json"
    if files.exists(t_path) then
        files.delete(t_path)
    end
    if files.exists(t_path + ".lock") then
        files.delete(t_path + ".lock")
    end
    set t_init_dry to PassManager.run_command(t_path, ["--password", "master", "--iterations", "4", "--dry-run", "init"], 1800000000)
    expect t_init_dry.ok to be yes
    expect files.exists(t_path) to be no
    expect PassManager.run_command(t_path, ["--password", "master", "--iterations", "4", "init"], 1800000001).ok to be yes
    set t_add_dry to PassManager.run_command(t_path, ["--password", "master", "--dry-run", "add", "github", "alice", "s3cret"], 1800000002)
    expect t_add_dry.ok to be yes
    expect t_add_dry.changed to be yes
    set t_list to PassManager.run_command(t_path, ["--password", "master", "list"], 1800000003)
    expect t_list.output to be ""
    expect PassManager.run_command(t_path, ["--password", "master", "add", "github", "alice", "s3cret"], 1800000004).ok to be yes
    set t_remove_dry to PassManager.run_command(t_path, ["--password", "master", "--dry-run", "remove", "github"], 1800000005)
    expect t_remove_dry.ok to be yes
    expect PassManager.run_command(t_path, ["--password", "master", "list"], 1800000006).output to be "github"
    set t_passwd_dry to PassManager.run_command(t_path, ["--password", "master", "--new-password", "better", "--dry-run", "passwd"], 1800000007)
    expect t_passwd_dry.ok to be yes
    expect PassManager.run_command(t_path, ["--password", "master", "check"], 1800000008).ok to be yes
    expect PassManager.run_command(t_path, ["--password", "better", "check"], 1800000009).ok to be no
    expect files.exists(t_path + ".lock") to be no
    files.delete(t_path)
    if files.exists(t_path + ".bak") then
        files.delete(t_path + ".bak")
    end
end
test "run_command end-of-options allows dash-prefixed entry names"
    import PassManager
    set t_tmp to ".pm_" + text.replace(uuid.generate(), "-", "") + "_"
    set t_path to "tests/" + t_tmp + "hard_cli_dash.json"
    if files.exists(t_path) then
        files.delete(t_path)
    end
    expect PassManager.run_command(t_path, ["--password", "master", "--iterations", "4", "init"], 1800000000).ok to be yes
    set t_added to PassManager.run_command(t_path, ["--password", "master", "add", "--", "-dash", "user", "secret"], 1800000001)
    expect t_added.ok to be yes
    expect contains(t_added.output, "-dash") to be yes
    set t_get to PassManager.run_command(t_path, ["--password", "master", "get", "-dash"], 1800000002)
    expect t_get.ok to be yes
    expect contains(t_get.output, "username: user") to be yes
    files.delete(t_path)
    if files.exists(t_path + ".bak") then
        files.delete(t_path + ".bak")
    end
end

test "vault integrity rejects tampered checks and entry blobs"
    import PassManager
    set t_vault to PassManager.new_vault_with_salt("master", "00112233445566778899aabbccddeeff", 4)
    set t_added to PassManager.vault_add(t_vault, "master", {name: "github", username: "alice", password: "s3cret", notes: ""})
    set t_entries to t_added.vault.entries
    set t_integrity to PassManager.vault_integrity_value(t_vault.version, t_vault.salt, t_vault.iterations, t_vault.check, t_entries)
    set t_record to {version: t_vault.version, salt: t_vault.salt, iterations: t_vault.iterations, check: t_vault.check, entries: t_entries, integrity: t_integrity}
    expect PassManager.vault_shape(t_record).ok to be yes
    set t_first to text.slice(t_vault.check, 0, 1)
    set t_replacement to "A"
    if t_first is "A" then
        set t_replacement to "B"
    end
    set t_tampered to t_replacement + text.slice(t_vault.check, 1, length(t_vault.check) - 1)
    set t_bad_check to {version: t_vault.version, salt: t_vault.salt, iterations: t_vault.iterations, check: t_tampered, entries: t_entries, integrity: t_integrity}
    expect PassManager.vault_shape(t_bad_check).kind to be "integrity"
    set t_blob to t_entries[0].blob
    set t_bad_blob to "AAAA" + text.slice(t_blob, 4, length(t_blob) - 4)
    set t_bad_entry to {version: t_vault.version, salt: t_vault.salt, iterations: t_vault.iterations, check: t_vault.check, entries: [{label: "github", blob: t_bad_blob}], integrity: t_integrity}
    expect PassManager.vault_shape(t_bad_entry).kind to be "integrity"
end
test "vault shape rejects invalid base64 and control characters"
    import PassManager
    set t_vault to PassManager.new_vault_with_salt("master", "00112233445566778899aabbccddeeff", 4)
    set t_added to PassManager.vault_add(t_vault, "master", {name: "github", username: "alice", password: "s3cret", notes: ""})
    set t_blob to t_added.vault.entries[0].blob
    set t_bad_blob to {version: t_vault.version, salt: t_vault.salt, iterations: t_vault.iterations, check: t_vault.check, entries: [{label: "github", blob: "!!!!"}]}
    expect PassManager.vault_shape(t_bad_blob).kind to be "schema"
    expect contains(PassManager.vault_shape(t_bad_blob).error, "not valid base64") to be yes
    set t_label to "bad" + bytes.text([10]) + "name"
    set t_bad_label to {version: t_vault.version, salt: t_vault.salt, iterations: t_vault.iterations, check: t_vault.check, entries: [{label: t_label, blob: t_blob}]}
    expect PassManager.vault_shape(t_bad_label).kind to be "schema"
    expect contains(PassManager.vault_shape(t_bad_label).error, "control characters") to be yes
end
test "authenticated recovery restores a backup after valid base64 tampering"
    import PassManager
    set t_tmp to ".pm_" + text.replace(uuid.generate(), "-", "") + "_"
    set t_path to "tests/" + t_tmp + "hard_auth_recover.json"
    set t_backup to t_path + ".bak"
    set t_prefix to t_tmp + "hard_auth_recover.json.corrupt."
    if files.exists(t_path) then
        files.delete(t_path)
    end
    if files.exists(t_backup) then
        files.delete(t_backup)
    end
    expect PassManager.run_command(t_path, ["--password", "master", "--iterations", "4", "init"], 1800000000).ok to be yes
    expect PassManager.run_command(t_path, ["--password", "master", "add", "github", "alice", "s3cret"], 1800000001).ok to be yes
    expect PassManager.run_command(t_path, ["backup"], 1800000002).ok to be yes
    set t_record to json.parse(files.read(t_path))
    set t_first to text.slice(t_record.check, 0, 1)
    set t_replacement to "A"
    if t_first is "A" then
        set t_replacement to "B"
    end
    set t_tampered to t_replacement + text.slice(t_record.check, 1, length(t_record.check) - 1)
    set t_unsigned to {version: t_record.version, salt: t_record.salt, iterations: t_record.iterations, check: t_tampered, entries: t_record.entries}
    files.write(t_path, json.stringify(t_unsigned))
    expect PassManager.load_vault(t_path).ok to be no
    expect PassManager.load_vault(t_path).kind to be "integrity"
    expect PassManager.run_command(t_path, ["--password", "wrong", "check"], 1800000003).ok to be no
    expect PassManager.run_command(t_path, ["--password", "wrong", "recover"], 1800000004).ok to be no
    set t_recovered to PassManager.run_command(t_path, ["--password", "master", "recover"], 1800000005)
    expect t_recovered.ok to be yes
    expect t_recovered.changed to be yes
    expect contains(t_recovered.output, "Recovered vault") to be yes
    expect PassManager.run_command(t_path, ["--password", "master", "get", "github"], 1800000006).ok to be yes
    set t_restored to json.parse(files.read(t_path))
    expect "integrity" is in keys(t_restored) to be yes
    files.delete(t_path)
    if files.exists(t_backup) then
        files.delete(t_backup)
    end
    set t_names to path.list("tests")
    for each t_name in t_names
        if starts_with(t_name, t_prefix) then
            files.delete("tests/" + t_name)
        end
    end
end
test "formatted output neutralises terminal control characters"
    import PassManager
    set t_label to "bad" + bytes.text([10]) + "name"
    set t_username to "user" + bytes.text([27]) + "[31m"
    set t_entry to {name: t_label, username: t_username, password: "p", notes: "n"}
    set t_text to PassManager.format_entry(t_entry)
    expect contains(t_text, "name: bad?name") to be yes
    expect contains(t_text, bytes.text([27])) to be no
    expect PassManager.entry_names([t_entry]) to be ["bad?name"]
end

// Review hardening coverage: non-name field controls, import overwrite typing,
// HMAC immutability, exact password-strength math, lock races, stale backups,
// restore password validation, pre-read guards, symlinks, and base64 tokens.
test "non-name entry fields reject control and bidi text and outputs sanitize"
    import PassManager
    set t_vault to PassManager.new_vault_with_salt("master", "00112233445566778899aabbccddeeff", 4)
    set t_newline to bytes.text([10])
    set t_bidi to bytes.text([226, 128, 142])
    set t_cases to [
        {name: "u", username: "alice" + t_newline, password: "p", notes: "", url: ""},
        {name: "p", username: "u", password: "p" + t_bidi, notes: "", url: ""},
        {name: "n", username: "u", password: "p", notes: "note" + t_newline, url: ""},
        {name: "l", username: "u", password: "p", notes: "", url: "https://x" + t_bidi}
    ]
    for each t_case in t_cases
        set t_added to PassManager.vault_add(t_vault, "master", t_case)
        expect t_added.ok to be no
        expect contains(t_added.error, "control") to be yes
    end
    set t_good to PassManager.vault_add(t_vault, "master", {name: "good", username: "u", password: "p", notes: "n", url: "https://x"}).vault
    set t_update to PassManager.vault_update(t_good, "master", "good", {username: "a" + t_newline})
    expect t_update.ok to be no
    expect contains(t_update.error, "control") to be yes
    set t_import to PassManager.vault_import(t_good, "master", [{name: "bad", notes: "n" + t_newline}], no)
    expect t_import.ok to be no
    expect contains(t_import.error, "control") to be yes
    set t_crafted to {name: "ok", username: "u" + t_newline + "ser", notes: "no" + t_bidi + "te", url: "http://x" + t_newline}
    set t_summary_text to json.stringify(PassManager.entry_summary(t_crafted))
    expect contains(t_summary_text, t_newline) to be no
    expect contains(t_summary_text, t_bidi) to be no
    expect contains(t_summary_text, "u?ser") to be yes
    set t_export_text to json.stringify(PassManager.entry_without_password(t_crafted))
    expect contains(t_export_text, t_newline) to be no
    expect contains(t_export_text, t_bidi) to be no
end
test "import overwrite requires a boolean and rejects truthy stand-ins"
    import PassManager
    set t_vault to PassManager.new_vault_with_salt("master", "00112233445566778899aabbccddeeff", 4)
    set t_entries to [{name: "alpha", username: "a", password: "one", notes: ""}]
    for each t_bad in [nothing, 0, 1, "no", "yes", [], {}]
        set t_result to PassManager.vault_import(t_vault, "master", t_entries, t_bad)
        expect t_result.ok to be no
        expect contains(t_result.error, "boolean") to be yes
    end
    set t_added to PassManager.vault_import(t_vault, "master", t_entries, no)
    expect t_added.ok to be yes
    set t_duplicate to PassManager.vault_import(t_added.vault, "master", [{name: "alpha", username: "b", password: "two", notes: ""}], no)
    expect t_duplicate.ok to be no
    set t_replaced to PassManager.vault_import(t_added.vault, "master", [{name: "alpha", username: "b", password: "two", notes: ""}], yes)
    expect t_replaced.ok to be yes
    expect PassManager.vault_get(t_replaced.vault, "master", "alpha").entry.username to be "b"
end
test "hmac key padding never mutates caller owned byte lists"
    import PassManager
    set t_key to [1, 2, 3, 4, 5]
    set t_before to json.stringify(t_key)
    set t_pads to PassManager.hmac_pads(t_key)
    expect json.stringify(t_key) to be t_before
    expect length(t_key) to be 5
    expect t_key[4] to be 5
    expect length(t_pads.ipad) to be 64
    expect length(t_pads.opad) to be 64
    expect t_pads.ipad[4] to be PassManager.xor_byte(5, 54)
    expect t_pads.ipad[5] to be 54
    set t_long to []
    set t_i to 0
    while t_i < 70
        append("t_long", t_i)
        set t_i to t_i + 1
    end
    set t_long_before to json.stringify(t_long)
    set t_long_pads to PassManager.hmac_pads(t_long)
    expect json.stringify(t_long) to be t_long_before
    expect length(t_long) to be 70
    expect length(t_long_pads.ipad) to be 64
end
test "password strength uses exact class pools and log2 boundaries"
    import PassManager
    set t_symbols to PassManager.password_class_counts("!")
    expect t_symbols.symbols to be yes
    expect PassManager.password_pool_size(t_symbols) to be 25
    set t_all to PassManager.password_class_counts("aA1!")
    expect PassManager.password_pool_size(t_all) to be 87
    set t_other_one to PassManager.password_class_counts("éééé")
    expect PassManager.password_pool_size(t_other_one) to be 1
    set t_other_two to PassManager.password_class_counts("éü")
    expect PassManager.password_pool_size(t_other_two) to be 2
    set t_lower to PassManager.password_strength("abcdefgh")
    expect t_lower.pool to be 26
    expect t_lower.bits to be 37
    expect t_lower.label to be "moderate"
    expect t_lower.weak to be yes
    set t_symbol_pw to PassManager.password_strength("!!!!!!!!")
    expect t_symbol_pw.pool to be 25
    expect t_symbol_pw.bits to be 37
    set t_thirteen to PassManager.password_strength("aaaaaaaaaaaaa")
    expect t_thirteen.bits to be 61
    expect t_thirteen.label to be "strong"
    expect t_thirteen.weak to be no
    set t_seventeen to PassManager.password_strength("aaaaaaaaaaaaaaaaa")
    expect t_seventeen.bits to be 79
    expect t_seventeen.label to be "strong"
    set t_eighteen to PassManager.password_strength("aaaaaaaaaaaaaaaaaa")
    expect t_eighteen.bits to be 84
    expect t_eighteen.label to be "very strong"
    set t_mixed to PassManager.password_strength("aA1!aA1!aA1!aA1!")
    expect t_mixed.pool to be 87
    expect t_mixed.bits to be 103
    expect t_mixed.label to be "very strong"
    expect t_mixed.weak to be no
    set t_digits to PassManager.password_strength("12345678901234567890")
    expect t_digits.pool to be 10
    expect t_digits.bits to be 66
end
test "cooperative lock race keeps the first same-pid owner and reclaims stale locks once"
    import PassManager
    set t_tmp to ".pm_" + text.replace(uuid.generate(), "-", "") + "_"
    set t_lock to "tests/" + t_tmp + "review_race.lock"
    if files.exists(t_lock) then
        files.delete(t_lock)
    end
    set t_pid to PassManager.current_pid()
    set t_first to PassManager.acquire_lock(t_lock, t_pid, "race-one", "/proc")
    expect t_first.ok to be yes
    set t_second to PassManager.acquire_lock(t_lock, t_pid, "race-two", "/proc")
    expect t_second.ok to be no
    expect contains(t_second.message, "already using") to be yes
    set t_owner to PassManager.read_lock(t_lock)
    expect t_owner.ok to be yes
    expect t_owner.owner.session to be "race-one"
    expect PassManager.release_lock(t_lock, t_pid).ok to be yes
    files.write(t_lock, json.stringify({pid: 999999, session: "stale", epoch: time.now().seconds, app: "pass_manager", version: "0.3.0"}))
    set t_reclaimed to PassManager.acquire_lock(t_lock, t_pid, "race-three", "/proc")
    expect t_reclaimed.ok to be yes
    expect t_reclaimed.stale to be yes
    set t_blocked to PassManager.acquire_lock(t_lock, t_pid, "race-four", "/proc")
    expect t_blocked.ok to be no
    set t_owner_two to PassManager.read_lock(t_lock)
    expect t_owner_two.owner.session to be "race-three"
    expect PassManager.release_lock(t_lock, t_pid).ok to be yes
    if files.exists(t_lock) then
        files.delete(t_lock)
    end
end
test "password rotation does not let a stale backup roll back the primary"
    import PassManager
    set t_tmp to ".pm_" + text.replace(uuid.generate(), "-", "") + "_"
    set t_path to "tests/" + t_tmp + "review_stale.json"
    set t_backup to t_path + ".bak"
    set t_lock to t_path + ".lock"
    set t_prefix to t_tmp + "review_stale.json.corrupt."
    for each t_file in [t_path, t_backup, t_lock]
        if files.exists(t_file) then
            files.delete(t_file)
        end
    end
    expect PassManager.run_command(t_path, ["--password", "old-pass", "--iterations", "4", "init"], 1800001000).ok to be yes
    expect PassManager.run_command(t_path, ["--password", "old-pass", "add", "github", "alice", "s3cret"], 1800001001).ok to be yes
    expect PassManager.run_command(t_path, ["--password", "old-pass", "--new-password", "new-pass", "passwd"], 1800001002).ok to be yes
    files.write(t_path, "{broken")
    set t_list to PassManager.run_command(t_path, ["--password", "new-pass", "list"], 1800001003)
    expect t_list.ok to be no
    expect files.read(t_path) to be "{broken"
    set t_recover_new to PassManager.run_command(t_path, ["--password", "new-pass", "recover"], 1800001004)
    expect t_recover_new.ok to be no
    expect files.read(t_path) to be "{broken"
    set t_recover_old to PassManager.run_command(t_path, ["--password", "old-pass", "recover"], 1800001005)
    expect t_recover_old.ok to be yes
    expect t_recover_old.changed to be yes
    expect PassManager.run_command(t_path, ["--password", "old-pass", "get", "github"], 1800001006).ok to be yes
    for each t_file in [t_path, t_backup, t_lock]
        if files.exists(t_file) then
            files.delete(t_file)
        end
    end
    set t_names to path.list("tests")
    for each t_name in t_names
        if starts_with(t_name, t_prefix) then
            files.delete("tests/" + t_name)
        end
    end
end
test "restore and recover reject blank or non-text passwords without writing"
    import PassManager
    set t_tmp to ".pm_" + text.replace(uuid.generate(), "-", "") + "_"
    set t_backup to "tests/" + t_tmp + "review_restore_source.json"
    set t_dest to "tests/" + t_tmp + "review_restore_dest.json"
    set t_lock to t_dest + ".lock"
    for each t_file in [t_backup, t_dest, t_lock]
        if files.exists(t_file) then
            files.delete(t_file)
        end
    end
    set t_vault to PassManager.new_vault_with_salt("master", "00112233445566778899aabbccddeeff", 4)
    set t_vault to PassManager.vault_add(t_vault, "master", {name: "alpha", username: "a", password: "p", notes: ""}).vault
    expect PassManager.save_vault(t_vault, t_backup).ok to be yes
    set t_blank to PassManager.restore_vault_file(t_backup, t_dest, "")
    expect t_blank.ok to be no
    expect contains(t_blank.error, "must not be empty") to be yes
    expect files.exists(t_dest) to be no
    set t_number to PassManager.restore_vault_file(t_backup, t_dest, 5)
    expect t_number.ok to be no
    expect contains(t_number.error, "must be text") to be yes
    expect files.exists(t_dest) to be no
    set t_list to PassManager.restore_vault_file(t_backup, t_dest, ["master"])
    expect t_list.ok to be no
    expect contains(t_list.error, "must be text") to be yes
    set t_wrong to PassManager.restore_vault_file(t_backup, t_dest, "wrong")
    expect t_wrong.ok to be no
    expect files.exists(t_dest) to be no
    set t_dry to PassManager.run_command(t_dest, ["--password", "", "--force", "--dry-run", "restore", t_backup], 1800001100)
    expect t_dry.ok to be no
    set t_recover to PassManager.run_command(t_dest, ["--password", "", "recover"], 1800001101)
    expect t_recover.ok to be no
    expect PassManager.restore_vault_file(t_backup, t_dest, "master").ok to be yes
    expect PassManager.load_vault(t_dest).ok to be yes
    for each t_file in [t_backup, t_dest, t_lock]
        if files.exists(t_file) then
            files.delete(t_file)
        end
    end
end
test "pre-read guards reject oversized files symlinks and special devices"
    import PassManager
    set t_tmp to ".pm_" + text.replace(uuid.generate(), "-", "") + "_"
    set t_big to "tests/" + t_tmp + "review_big.txt"
    if files.exists(t_big) then
        files.delete(t_big)
    end
    files.write(t_big, text.pad("a", 5000, "a"))
    set t_pre to PassManager.file_precheck(t_big, 10)
    expect t_pre.ok to be no
    expect t_pre.category to be "too_large"
    set t_bounded to PassManager.read_text_bounded(t_big, 10)
    expect t_bounded.ok to be no
    expect t_bounded.category to be "too_large"
    set t_vault_limited to PassManager.load_vault_limited(t_big, 10)
    expect t_vault_limited.ok to be no
    expect contains(t_vault_limited.error, "too large") to be yes
    set t_device to PassManager.file_precheck("/dev/null", 10)
    expect t_device.ok to be no
    expect t_device.category to be "not_regular"
    set t_link to "tests/fixtures/symlink-vault.json"
    set t_symlink_pre to PassManager.file_precheck(t_link, 1000000)
    expect t_symlink_pre.ok to be no
    expect t_symlink_pre.category to be "not_regular"
    expect contains(t_symlink_pre.message, "symlink") to be yes
    expect PassManager.load_vault(t_link).ok to be no
    expect PassManager.load_vault_limited(t_link, 1000000).ok to be no
    expect PassManager.read_password_file(t_link, "master password").ok to be no
    expect PassManager.read_import_text(t_link).ok to be no
    expect contains(PassManager.read_lock(t_link).message, "symlink") to be yes
    set t_vault to PassManager.new_vault_with_salt("master", "00112233445566778899aabbccddeeff", 4)
    set t_target_before to files.read("tests/fixtures/symlink-target.json")
    set t_save to PassManager.save_vault(t_vault, t_link)
    expect t_save.ok to be no
    expect contains(t_save.error, "symlink") to be yes
    expect files.read("tests/fixtures/symlink-target.json") to be t_target_before
    files.delete(t_big)
end
test "non-canonical base64 tokens and whitespace are rejected"
    import PassManager
    set t_vault to PassManager.new_vault_with_salt("master", "00112233445566778899aabbccddeeff", 4)
    set t_added to PassManager.vault_add(t_vault, "master", {name: "github", username: "alice", password: "s3cret", notes: ""})
    set t_blob to t_added.vault.entries[0].blob
    set t_key to PassManager.derive_key("master", "00112233445566778899aabbccddeeff", 4)
    expect PassManager.token_status(" " + t_blob, 1, 1000000).ok to be no
    expect contains(PassManager.token_status(" " + t_blob, 1, 1000000).error, "canonical") to be yes
    expect PassManager.token_status(t_blob + "\n", 1, 1000000).ok to be no
    expect PassManager.token_status("AAA", 1, 1000000).ok to be no
    expect PassManager.token_status("AA=A", 1, 1000000).ok to be no
    expect PassManager.open(t_key, t_blob + "\n").ok to be no
    set t_bad_entry_records to [{label: "github", blob: " " + t_blob}]
    set t_bad_entry_integrity to PassManager.vault_integrity_value(t_vault.version, t_vault.salt, t_vault.iterations, t_vault.check, t_bad_entry_records)
    set t_bad_entry to {version: t_vault.version, salt: t_vault.salt, iterations: t_vault.iterations, check: t_vault.check, entries: t_bad_entry_records, integrity: t_bad_entry_integrity}
    set t_entry_shape to PassManager.vault_shape(t_bad_entry)
    expect t_entry_shape.ok to be no
    expect t_entry_shape.kind to be "schema"
    expect contains(t_entry_shape.error, "canonical base64") to be yes
    set t_bad_check_records to [{label: "github", blob: t_blob}]
    set t_bad_check_value to t_vault.check + " "
    set t_bad_check_integrity to PassManager.vault_integrity_value(t_vault.version, t_vault.salt, t_vault.iterations, t_bad_check_value, t_bad_check_records)
    set t_bad_check to {version: t_vault.version, salt: t_vault.salt, iterations: t_vault.iterations, check: t_bad_check_value, entries: t_bad_check_records, integrity: t_bad_check_integrity}
    set t_check_shape to PassManager.vault_shape(t_bad_check)
    expect t_check_shape.ok to be no
    expect t_check_shape.kind to be "schema"
    expect contains(t_check_shape.error, "canonical base64") to be yes
end
test "temp writes and quarantine refuse symlinks and leave no temporary files"
    import PassManager
    set t_tmp to ".pm_" + text.replace(uuid.generate(), "-", "") + "_"
    set t_link to "tests/fixtures/symlink-vault.json"
    set t_entries_before to path.list("tests/fixtures")
    set t_vault to PassManager.new_vault_with_salt("master", "00112233445566778899aabbccddeeff", 4)
    expect PassManager.save_vault(t_vault, t_link).ok to be no
    set t_entries_after to path.list("tests/fixtures")
    for each t_name in t_entries_after
        expect starts_with(t_name, "symlink-vault.json.tmp.") to be no
        expect t_name is in t_entries_before to be yes
    end
    expect PassManager.acquire_lock(t_link, PassManager.current_pid(), "link-session", "/proc").ok to be no
    expect PassManager.quarantine_vault(t_link) to be ""
    expect files.exists(t_link) to be yes
    set t_corrupt to "tests/" + t_tmp + "review_quarantine.json"
    if files.exists(t_corrupt) then
        files.delete(t_corrupt)
    end
    files.write(t_corrupt, "{broken")
    set t_quarantine to PassManager.quarantine_vault(t_corrupt)
    expect t_quarantine is not "" to be yes
    expect files.exists(t_corrupt) to be no
    expect files.exists(t_quarantine) to be yes
    files.delete(t_quarantine)
end
test "unicode format controls cr lf and aggregate resource limits are hardened"
    import PassManager
    set t_tmp to ".pm_" + text.replace(uuid.generate(), "-", "") + "_"
    set t_vault to PassManager.new_vault_with_salt("master", "00112233445566778899aabbccddeeff", 4)
    set t_mongolian to bytes.text([225, 160, 142])
    set t_added to PassManager.vault_add(t_vault, "master", {name: "bad" + t_mongolian, username: "u", password: "p", notes: ""})
    expect t_added.ok to be no
    expect contains(t_added.error, "control") to be yes
    set t_display to PassManager.sanitize_display_text("a" + bytes.text([13]) + "b" + bytes.text([10]) + "c" + t_mongolian)
    expect contains(t_display, bytes.text([13])) to be no
    expect contains(t_display, bytes.text([10])) to be no
    expect contains(t_display, t_mongolian) to be no
    set t_multi to PassManager.sanitize_multiline_text("line1" + bytes.text([13]) + bytes.text([10]) + "line2")
    expect contains(t_multi, bytes.text([13])) to be no
    expect contains(t_multi, "line1?") to be yes
    expect contains(t_multi, "\nline2") to be yes
    set t_long_token to text.pad("A", 524289, "A")
    set t_token_check to PassManager.token_status(t_long_token, 1, 524288)
    expect t_token_check.ok to be no
    expect contains(t_token_check.error, "too large") to be yes
    set t_huge_entries to []
    set t_huge_blob to text.pad("A", 524288, "A")
    set t_i to 0
    while t_i < 10
        append("t_huge_entries", {label: "entry" + to_text(t_i), blob: t_huge_blob})
        set t_i to t_i + 1
    end
    set t_huge to {version: 1, salt: t_vault.salt, iterations: 4, check: t_vault.check, entries: t_huge_entries, integrity: "sha256:abc"}
    set t_huge_shape to PassManager.vault_shape(t_huge)
    expect t_huge_shape.ok to be no
    expect contains(t_huge_shape.error, "aggregate") to be yes
    set t_many to []
    set t_i to 0
    while t_i < 10001
        append("t_many", 1)
        set t_i to t_i + 1
    end
    set t_import_cap to PassManager.vault_import(t_vault, "master", t_many, no)
    expect t_import_cap.ok to be no
    expect contains(t_import_cap.error, "too many") to be yes
    set t_full_entries to []
    set t_i to 0
    while t_i < 10000
        append("t_full_entries", {label: "e" + to_text(t_i), blob: t_vault.check})
        set t_i to t_i + 1
    end
    set t_integrity to PassManager.vault_integrity_value(t_vault.version, t_vault.salt, t_vault.iterations, t_vault.check, t_full_entries)
    set t_full to {version: 1, salt: t_vault.salt, iterations: 4, check: t_vault.check, entries: t_full_entries, integrity: t_integrity}
    set t_dup_full to PassManager.vault_duplicate(t_full, "master", "e0", "copy")
    expect t_dup_full.ok to be no
    expect contains(t_dup_full.error, "too many entries") to be yes
    set t_path to "tests/" + t_tmp + "limit.json"
    if files.exists(t_path) then
        files.delete(t_path)
    end
end

// Post-review adversarial hardening: bounds, allowlists, recovery ordering,
// lock/guard races, auth-required restore, symlink/directory guards, KATs.
test "seal and open share the same token bound and reject oversized plaintext"
    import PassManager
    set t_key to PassManager.derive_key("master", "00112233445566778899aabbccddeeff", 1)
    set t_nonce to "00112233445566778899aabbccddeeff"
    set t_limit to 393168
    expect t_limit to be 393168
    set t_over to text.pad("a", t_limit + 1, "a")
    set t_sealed to PassManager.seal_with_nonce(t_key, t_over, t_nonce)
    expect t_sealed.ok to be no
    expect contains(t_sealed.error, "too large") to be yes
    set t_token_over to text.pad("A", 524289, "A")
    expect PassManager.token_status(t_token_over, 1, 524288).ok to be no
    expect PassManager.open(t_key, t_token_over).ok to be no
    set t_small to PassManager.seal_with_nonce(t_key, text.pad("b", 1024, "b"), t_nonce)
    expect is_text(t_small) to be yes
    expect PassManager.open(t_key, t_small).ok to be yes
end
test "entry and vault field allowlists reject unknown fields on write and read"
    import PassManager
    set t_vault to PassManager.new_vault_with_salt("master", "00112233445566778899aabbccddeeff", 4)
    set t_extra to PassManager.vault_add(t_vault, "master", {name: "github", username: "alice", password: "p", notes: "", extra: "nope"})
    expect t_extra.ok to be no
    expect contains(t_extra.error, "unknown field") to be yes
    set t_nested to PassManager.vault_add(t_vault, "master", {name: "github", nested: {a: [1, 2, 3]}})
    expect t_nested.ok to be no
    set t_import to PassManager.vault_import(t_vault, "master", [{name: "github", extra: "x"}], no)
    expect t_import.ok to be no
    expect contains(t_import.error, "unknown field") to be yes
    set t_added to PassManager.vault_add(t_vault, "master", {name: "github", username: "alice", password: "p", notes: ""})
    expect t_added.ok to be yes
    set t_update to PassManager.vault_update(t_added.vault, "master", "github", {extra: "x"})
    expect t_update.ok to be no
    expect contains(t_update.error, "unsupported field") to be yes
    set t_key to PassManager.derive_key("master", "00112233445566778899aabbccddeeff", 4)
    set t_bad_blob to PassManager.seal(t_key, json.stringify({name: "github", username: "alice", password: "p", notes: "", extra: "x"}))
    set t_parsed to PassManager.parse_entry_blob(t_key, t_bad_blob, "github")
    expect t_parsed.ok to be no
    expect contains(t_parsed.error, "corrupted") to be yes
    set t_extra_vault to {version: t_added.vault.version, salt: t_added.vault.salt, iterations: t_added.vault.iterations, check: t_added.vault.check, entries: t_added.vault.entries, integrity: t_added.vault.integrity, extra: "x"}
    expect PassManager.vault_shape(t_extra_vault).ok to be no
    set t_extra_entry to {version: t_added.vault.version, salt: t_added.vault.salt, iterations: t_added.vault.iterations, check: t_added.vault.check, entries: [{label: "github", blob: t_added.vault.entries[0].blob, extra: "x"}]}
    set t_extra_entry.integrity to PassManager.vault_integrity_value(t_extra_entry.version, t_extra_entry.salt, t_extra_entry.iterations, t_extra_entry.check, t_extra_entry.entries)
    set t_entry_shape to PassManager.vault_shape(t_extra_entry)
    expect t_entry_shape.ok to be no
    expect contains(t_entry_shape.error, "unknown field") to be yes
end
test "mutation outputs are revalidated through vault_shape"
    import PassManager
    set t_vault to PassManager.new_vault_with_salt("master", "00112233445566778899aabbccddeeff", 4)
    set t_add to PassManager.vault_add(t_vault, "master", {name: "alpha", username: "a", password: "1", notes: ""})
    expect PassManager.vault_shape(t_add.vault).ok to be yes
    set t_rename to PassManager.vault_rename(t_add.vault, "master", "alpha", "beta")
    expect PassManager.vault_shape(t_rename.vault).ok to be yes
    set t_update to PassManager.vault_update(t_rename.vault, "master", "beta", {notes: "changed"})
    expect PassManager.vault_shape(t_update.vault).ok to be yes
    set t_dup to PassManager.vault_duplicate(t_update.vault, "master", "beta", "gamma")
    expect PassManager.vault_shape(t_dup.vault).ok to be yes
    set t_import to PassManager.vault_import(t_dup.vault, "master", [{name: "delta", username: "d"}], no)
    expect PassManager.vault_shape(t_import.vault).ok to be yes
    set t_changed to PassManager.vault_change_password(t_import.vault, "master", "other")
    expect PassManager.vault_shape(t_changed.vault).ok to be yes
    set t_removed to PassManager.vault_remove(t_changed.vault, "other", "delta")
    expect PassManager.vault_shape(t_removed.vault).ok to be yes
end
test "recovery validates backup auth before touching a corrupt primary"
    import PassManager
    set t_tmp to ".pm_" + text.replace(uuid.generate(), "-", "") + "_"
    set t_path to "tests/" + t_tmp + "post_recover_order.json"
    set t_backup to t_path + ".bak"
    if files.exists(t_backup) then
        files.delete(t_backup)
    end
    files.write(t_path, "{primary corrupt")
    set t_missing to PassManager.load_vault_with_recovery(t_path)
    expect t_missing.ok to be no
    expect t_missing.quarantine to be ""
    expect files.exists(t_path) to be yes
    expect files.read(t_path) to be "{primary corrupt"
    set t_vault to PassManager.new_vault_with_salt("master", "00112233445566778899aabbccddeeff", 4)
    expect PassManager.save_vault(t_vault, t_backup).ok to be yes
    set t_wrong to PassManager.load_vault_with_recovery_auth(t_path, "wrong")
    expect t_wrong.ok to be no
    expect t_wrong.quarantine to be ""
    expect files.exists(t_path) to be yes
    expect files.read(t_path) to be "{primary corrupt"
    set t_right to PassManager.load_vault_with_recovery_auth(t_path, "master")
    expect t_right.ok to be yes
    expect t_right.recovered to be yes
    expect files.exists(t_path) to be yes
    if files.exists(t_right.quarantine) then
        files.delete(t_right.quarantine)
    end
    for each t_file in [t_path, t_backup]
        if files.exists(t_file) then
            files.delete(t_file)
        end
    end
end
test "restore and recover require authentication and leave targets untouched"
    import PassManager
    set t_tmp to ".pm_" + text.replace(uuid.generate(), "-", "") + "_"
    set t_backup to "tests/" + t_tmp + "post_restore_source.json"
    set t_dest to "tests/" + t_tmp + "post_restore_dest.json"
    set t_lock to t_dest + ".lock"
    for each t_file in [t_backup, t_dest, t_lock]
        if files.exists(t_file) then
            files.delete(t_file)
        end
    end
    set t_vault to PassManager.new_vault_with_salt("master", "00112233445566778899aabbccddeeff", 4)
    set t_saved to PassManager.save_vault(t_vault, t_backup)
    expect t_saved.ok to be yes
    set t_no_pass to PassManager.restore_vault_file(t_backup, t_dest, nothing)
    expect t_no_pass.ok to be no
    expect contains(t_no_pass.error, "master password") to be yes
    expect files.exists(t_dest) to be no
    set t_wrong to PassManager.restore_vault_file(t_backup, t_dest, "wrong")
    expect t_wrong.ok to be no
    expect files.exists(t_dest) to be no
    set t_cli_no_pass to PassManager.run_command(t_dest, ["--force", "restore", t_backup], 1800002001)
    expect t_cli_no_pass.ok to be no
    expect files.exists(t_dest) to be no
    set t_rec_no_pass to PassManager.run_command(t_dest, ["recover"], 1800002002)
    expect t_rec_no_pass.ok to be no
    expect files.exists(t_dest) to be no
    set t_ok to PassManager.restore_vault_file(t_backup, t_dest, "master")
    expect t_ok.ok to be yes
    set t_loaded to PassManager.load_vault(t_dest)
    expect t_loaded.ok to be yes
    for each t_file in [t_backup, t_dest, t_lock]
        if files.exists(t_file) then
            files.delete(t_file)
        end
    end
end
test "stale reclaim guard is recovered while a fresh guard still blocks"
    import PassManager
    set t_tmp to ".pm_" + text.replace(uuid.generate(), "-", "") + "_"
    set t_lock to "tests/" + t_tmp + "post_guard.lock"
    set t_guard to t_lock + ".reclaim"
    for each t_file in [t_lock, t_guard]
        if files.exists(t_file) then
            files.delete(t_file)
        end
    end
    set t_pid to PassManager.current_pid()
    files.write(t_lock, json.stringify({pid: 999999, session: "stale-owner", epoch: time.now().seconds - 10000, app: "pass_manager", version: "0.3.0"}))
    files.write(t_guard, "crashed-reclaimer\n")
    set t_recovered to PassManager.acquire_lock(t_lock, t_pid, "fresh-session", "/proc")
    expect t_recovered.ok to be yes
    expect PassManager.release_lock(t_lock, t_pid).ok to be yes
    files.write(t_lock, json.stringify({pid: 999998, session: "stale-owner-two", epoch: time.now().seconds - 10000, app: "pass_manager", version: "0.3.0"}))
    files.write(t_guard, json.stringify({pid: t_pid, session: "active-reclaimer", epoch: time.now().seconds, app: "pass_manager", version: "0.3.0"}) + "\n")
    set t_blocked to PassManager.acquire_lock(t_lock, t_pid, "other-session", "/proc")
    expect t_blocked.ok to be no
    expect files.exists(t_guard) to be yes
    for each t_file in [t_lock, t_guard]
        if files.exists(t_file) then
            files.delete(t_file)
        end
    end
end
test "directory detection avoids enumeration and rejects symlink directories"
    import PassManager
    expect PassManager.path_is_directory("tests") to be yes
    expect PassManager.path_is_directory("tests/fixtures/symlink-vault.json") to be no
    expect PassManager.path_is_directory("tests/fixtures/parent-link/symlink-target.json") to be no
    expect PassManager.load_vault("tests/fixtures/parent-link/symlink-target.json").ok to be no
    expect PassManager.read_lock("tests/fixtures/parent-link/symlink-target.json").ok to be no
end
test "deterministic crypto and sealed-token known-answer vectors"
    import PassManager
    set t_key to PassManager.derive_key("master", "00112233445566778899aabbccddeeff", 2)
    expect t_key to be "374f3d961b3470728b6e10f514b6489d10ee678e61fb2ebdb17e43dff2265d9e"
    expect PassManager.seal_with_nonce(t_key, "hello vault", "00112233445566778899aabbccddeeff") to be "ABEiM0RVZneImaq7zN3u/4tnUYGdK2kY3c/n7G9lbzqmrHVypC2qnSsCWjn0C3Iv6yGnGZVHL35YeC4="
    expect PassManager.vault_integrity_value(1, "00112233445566778899aabbccddeeff", 4, "fixed-check-token", []) to be "hmac-sha256:1c8c347c84baa878529c4bb0b0f1fc9d49ae80bdd6119ae3ddffb7d2ccb61da5"
    expect PassManager.equal_bytes([1, 2, 3, 4], [1, 2, 3, 4]) to be yes
    expect PassManager.equal_bytes([1, 2, 3, 4], [1, 2, 3, 4, 5]) to be no
    expect PassManager.equal_bytes([1, 2, 3, 0], [1, 2, 3, 0]) to be yes
end
