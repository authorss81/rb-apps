// Hardening tests: schema validation, persistence, recovery, locks, and CLI.
test "vault shape validation rejects malformed vaults"
    import PassManager
    set t_vault to PassManager.new_vault_with_salt("master", "00112233445566778899aabbccddeeff", 10000)
    expect PassManager.vault_shape(t_vault).ok to be yes
    expect PassManager.vault_shape("text").ok to be no
    expect PassManager.vault_shape([1, 2]).kind to be "schema"
    set t_version to {version: 2, salt: t_vault.salt, iterations: 10000, check: t_vault.check, entries: []}
    expect PassManager.vault_shape(t_version).kind to be "version"
    set t_salt to {version: 1, salt: "short", iterations: 10000, check: t_vault.check, entries: []}
    expect PassManager.vault_shape(t_salt).ok to be no
    set t_iterations to {version: 1, salt: t_vault.salt, iterations: 0, check: t_vault.check, entries: []}
    expect PassManager.vault_shape(t_iterations).ok to be no
    set t_entries to {version: 1, salt: t_vault.salt, iterations: 10000, check: t_vault.check, entries: "no"}
    expect PassManager.vault_shape(t_entries).ok to be no
    set t_entry to {version: 1, salt: t_vault.salt, iterations: 10000, check: t_vault.check, entries: [{label: "alpha"}]}
    expect PassManager.vault_shape(t_entry).ok to be no
    set t_duplicate to {version: 1, salt: t_vault.salt, iterations: 10000, check: t_vault.check, entries: [{label: "alpha", blob: "x"}, {label: "alpha", blob: "y"}]}
    expect PassManager.vault_shape(t_duplicate).ok to be no
    set t_blank to {version: 1, salt: t_vault.salt, iterations: 10000, check: t_vault.check, entries: [{label: "", blob: "x"}]}
    expect PassManager.vault_shape(t_blank).ok to be no
    expect PassManager.check_vault("not a vault", "master").ok to be no
    expect PassManager.check_vault(t_entries, "master").ok to be no
end
test "entry validation rejects bad records"
    import PassManager
    set t_vault to PassManager.new_vault_with_salt("master", "00112233445566778899aabbccddeeff", 10000)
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
    set t_vault to PassManager.new_vault_with_salt("master", "00112233445566778899aabbccddeeff", 10000)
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
    set t_vault to PassManager.new_vault_with_salt("master", "00112233445566778899aabbccddeeff", 10000)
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
    set t_vault to PassManager.new_vault_with_salt("master", "00112233445566778899aabbccddeeff", 10000)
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
    set t_vault to PassManager.new_vault_with_salt("master", "00112233445566778899aabbccddeeff", 10000)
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
    set t_future to {version: 2, salt: t_vault.salt, iterations: 10000, check: t_vault.check, entries: []}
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
    set t_vault to PassManager.new_vault_with_salt("master", "00112233445566778899aabbccddeeff", 10000)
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
    set t_vault to PassManager.new_vault_with_salt("master", "00112233445566778899aabbccddeeff", 10000)
    expect PassManager.save_vault(t_vault, t_path).ok to be yes
    set t_valid to PassManager.load_vault_with_recovery(t_path)
    expect t_valid.ok to be yes
    expect t_valid.recovered to be no
    expect t_valid.quarantine to be ""
    set t_future to {version: 2, salt: t_vault.salt, iterations: 10000, check: t_vault.check, entries: []}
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
    set t_vault to PassManager.new_vault_with_salt("master", "00112233445566778899aabbccddeeff", 10000)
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
    set t_vault to PassManager.new_vault_with_salt("master", "00112233445566778899aabbccddeeff", 10000)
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
    set t_vault to PassManager.new_vault_with_salt("master", "00112233445566778899aabbccddeeff", 10000)
    set t_vault to PassManager.vault_add(t_vault, "master", {name: "github", username: "alice", password: "s3cret", notes: ""}).vault
    set t_bad to PassManager.copy_vault(t_vault)
    set t_blob to t_vault.entries[0].blob
    set t_bad_blob to "AAAA" + text.slice(t_blob, 4, length(t_blob) - 4)
    set t_bad.entries to [{label: "github", blob: t_bad_blob}]
    set t_bad_key to PassManager.derive_key("master", t_bad.salt, t_bad.iterations)
    set t_bad to PassManager.sealed_vault(t_bad, t_bad.entries, t_bad_key)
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
    set t_acquired to PassManager.acquire_lock(t_path, t_pid, "one", PassManager.default_process_root())
    expect t_acquired.ok to be yes
    expect files.exists(t_path) to be yes
    set t_blocked to PassManager.acquire_lock(t_path, t_pid + 1, "two", PassManager.default_process_root())
    expect t_blocked.ok to be no
    expect contains(t_blocked.message, "another pass_manager command") to be yes
    set t_released to PassManager.release_lock(t_path, t_pid)
    expect t_released.ok to be yes
    expect files.exists(t_path) to be no
    files.write(t_path, json.stringify({pid: 1, session: "live", epoch: time.now().seconds, app: "pass_manager", version: "0.2.0"}))
    set t_live to PassManager.acquire_lock(t_path, t_pid, "three", PassManager.default_process_root())
    expect t_live.ok to be no
    set t_refused to PassManager.release_lock(t_path, t_pid)
    expect t_refused.ok to be no
    expect contains(t_refused.message, "owned by pid") to be yes
    files.delete(t_path)
    files.write(t_path, "not json")
    set t_corrupt to PassManager.acquire_lock(t_path, t_pid, "four", PassManager.default_process_root())
    expect t_corrupt.ok to be yes
    expect t_corrupt.stale to be yes
    PassManager.release_lock(t_path, t_pid)
    files.write(t_path, json.stringify({pid: 999999, session: "dead", epoch: time.now().seconds, app: "pass_manager", version: "0.2.0"}))
    set t_stale to PassManager.acquire_lock(t_path, t_pid, "five", PassManager.default_process_root())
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
    set t_init to PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "--iterations", "10000", "init"], 1800000000)
    expect t_init.ok to be yes
    expect files.exists(t_path) to be yes
    set t_added to PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "--notes", "work", "add", "github", "alice", "s3cret"], 1800000001)
    expect t_added.ok to be yes
    expect t_added.changed to be yes
    expect contains(t_added.output, "github") to be yes
    set t_list to PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "list"], 1800000002)
    expect t_list.ok to be yes
    expect t_list.output to be "github"
    set t_get to PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "get", "github"], 1800000003)
    expect t_get.ok to be yes
    expect contains(t_get.output, "username: alice") to be yes
    set t_json to PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "--json", "get", "github"], 1800000004)
    expect t_json.ok to be yes
    set t_parsed to json.parse(t_json.output)
    expect t_parsed.password to be "s3cret"
    set t_stats to PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "stats"], 1800000005)
    expect t_stats.output to be "Entries: 1"
    set t_removed to PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "remove", "github"], 1800000006)
    expect t_removed.ok to be yes
    set t_empty to PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "list"], 1800000007)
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
    set t_init to PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "--iterations", "10000", "init"], 1800000000)
    expect t_init.ok to be yes
    expect PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "add", "github", "alice", "s3cret"], 1800000001).ok to be yes
    set t_changed to PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "--new-password-file", "tests/fixtures/pw/better.txt", "passwd"], 1800000002)
    expect t_changed.ok to be yes
    expect PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "check"], 1800000003).ok to be no
    expect PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/better.txt", "check"], 1800000004).ok to be yes
    expect PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/better.txt", "rename", "github", "gitlab"], 1800000005).ok to be yes
    set t_updated to PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/better.txt", "--username", "bob", "--secret", "p2", "--notes", "updated", "update", "gitlab"], 1800000006)
    expect t_updated.ok to be yes
    set t_get to PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/better.txt", "get", "gitlab"], 1800000007)
    expect contains(t_get.output, "username: bob") to be yes
    expect contains(t_get.output, "password: p2") to be yes
    expect contains(t_get.output, "notes: updated") to be yes
    set t_stats_json to PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/better.txt", "--json", "stats"], 1800000008)
    expect json.parse(t_stats_json.output).count to be 1
    set t_export to PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/better.txt", "export"], 1800000009)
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
    expect PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "--iterations", "10000", "init"], 1800000000).ok to be yes
    expect PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "add", "github", "alice", "s3cret"], 1800000001).ok to be yes
    set t_backed to PassManager.run_command(t_path, ["backup"], 1800000002)
    expect t_backed.ok to be yes
    expect files.exists(t_backup) to be yes
    files.write(t_path, "{broken")
    set t_recovered to PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "recover"], 1800000003)
    expect t_recovered.ok to be yes
    expect t_recovered.changed to be yes
    expect contains(t_recovered.output, "Recovered vault") to be yes
    set t_get to PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "get", "github"], 1800000004)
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
    set t_missing to PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "list"], 1800000002)
    expect t_missing.ok to be no
    expect contains(t_missing.message, "vault not found") to be yes
    expect PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "--iterations", "10000", "init"], 1800000003).ok to be yes
    set t_again to PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "--iterations", "10000", "init"], 1800000004)
    expect t_again.ok to be no
    expect contains(t_again.message, "already exists") to be yes
    set t_forced to PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "--iterations", "10000", "--force", "init"], 1800000005)
    expect t_forced.ok to be yes
    expect files.exists(t_path + ".bak") to be yes
    set t_unknown to PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "frobnicate"], 1800000006)
    expect t_unknown.ok to be no
    expect contains(t_unknown.message, "unknown command") to be yes
    files.delete(t_path)
    if files.exists(t_path + ".bak") then
        files.delete(t_path + ".bak")
    end
end
test "parse_cli_options extracts global flags and rejects bad values"
    import PassManager
    set t_parsed to PassManager.parse_cli_options(["--file", "v.json", "--password-file", "tests/fixtures/pw/pw.txt", "--new-password-file", "tests/fixtures/pw/np.txt", "--json", "--quiet", "--no-lock", "--dry-run", "--force", "--iterations", "10000", "--seed", "42", "--length", "12", "--notes", "n", "--username", "u", "--secret", "s", "--no-lowercase", "--no-uppercase", "--no-digits", "--no-symbols", "--", "list", "--dash"])
    expect t_parsed.ok to be yes
    expect t_parsed.options.file to be "v.json"
    expect t_parsed.options.password_file to be "tests/fixtures/pw/pw.txt"
    expect t_parsed.options.new_password_file to be "tests/fixtures/pw/np.txt"
    expect t_parsed.options.json to be yes
    expect t_parsed.options.quiet to be yes
    expect t_parsed.options.lock to be no
    expect t_parsed.options.dry_run to be yes
    expect t_parsed.options.force to be yes
    expect t_parsed.options.literal to be yes
    expect t_parsed.options.iterations to be 10000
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
    expect PassManager.parse_cli_options(["--iterations", "20000"]).options.iterations to be 20000
    expect PassManager.parse_cli_options(["--iterations", "20001"]).ok to be no
    expect PassManager.parse_cli_options(["--iterations", "9999"]).ok to be no
    expect PassManager.parse_cli_options(["--password", "master"]).ok to be no
    expect contains(PassManager.parse_cli_options(["--password", "master"]).message, "disabled") to be yes
    expect PassManager.parse_cli_options(["--new-password", "better"]).ok to be no
    expect contains(PassManager.parse_cli_options(["--new-password", "better"]).message, "disabled") to be yes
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
    set t_init_dry to PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "--iterations", "10000", "--dry-run", "init"], 1800000000)
    expect t_init_dry.ok to be yes
    expect files.exists(t_path) to be no
    expect PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "--iterations", "10000", "init"], 1800000001).ok to be yes
    set t_add_dry to PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "--dry-run", "add", "github", "alice", "s3cret"], 1800000002)
    expect t_add_dry.ok to be yes
    expect t_add_dry.changed to be yes
    set t_list to PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "list"], 1800000003)
    expect t_list.output to be ""
    expect PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "add", "github", "alice", "s3cret"], 1800000004).ok to be yes
    set t_remove_dry to PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "--dry-run", "remove", "github"], 1800000005)
    expect t_remove_dry.ok to be yes
    expect PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "list"], 1800000006).output to be "github"
    set t_passwd_dry to PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "--new-password-file", "tests/fixtures/pw/better.txt", "--dry-run", "passwd"], 1800000007)
    expect t_passwd_dry.ok to be yes
    expect PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "check"], 1800000008).ok to be yes
    expect PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/better.txt", "check"], 1800000009).ok to be no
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
    expect PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "--iterations", "10000", "init"], 1800000000).ok to be yes
    set t_added to PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "add", "--", "-dash", "user", "secret"], 1800000001)
    expect t_added.ok to be yes
    expect contains(t_added.output, "-dash") to be yes
    set t_get to PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "get", "-dash"], 1800000002)
    expect t_get.ok to be yes
    expect contains(t_get.output, "username: user") to be yes
    files.delete(t_path)
    if files.exists(t_path + ".bak") then
        files.delete(t_path + ".bak")
    end
end

test "vault integrity rejects tampered checks and entry blobs"
    import PassManager
    set t_vault to PassManager.new_vault_with_salt("master", "00112233445566778899aabbccddeeff", 10000)
    set t_added to PassManager.vault_add(t_vault, "master", {name: "github", username: "alice", password: "s3cret", notes: ""})
    set t_entries to t_added.vault.entries
    set t_integrity to PassManager.vault_integrity_value(t_vault.version, t_vault.salt, t_vault.iterations, t_vault.check, t_entries)
    set t_record to {version: t_vault.version, salt: t_vault.salt, iterations: t_vault.iterations, check: t_vault.check, entries: t_entries, integrity: t_integrity, mac: t_added.vault.mac}
    expect PassManager.vault_shape(t_record).ok to be yes
    set t_first to text.slice(t_vault.check, 0, 1)
    set t_replacement to "A"
    if t_first is "A" then
        set t_replacement to "B"
    end
    set t_tampered to t_replacement + text.slice(t_vault.check, 1, length(t_vault.check) - 1)
    set t_bad_check to {version: t_vault.version, salt: t_vault.salt, iterations: t_vault.iterations, check: t_tampered, entries: t_entries, integrity: t_integrity, mac: t_added.vault.mac}
    expect PassManager.vault_shape(t_bad_check).kind to be "integrity"
    set t_blob to t_entries[0].blob
    set t_bad_blob to "AAAA" + text.slice(t_blob, 4, length(t_blob) - 4)
    set t_bad_entry to {version: t_vault.version, salt: t_vault.salt, iterations: t_vault.iterations, check: t_vault.check, entries: [{label: "github", blob: t_bad_blob}], integrity: t_integrity, mac: t_added.vault.mac}
    expect PassManager.vault_shape(t_bad_entry).kind to be "integrity"
end
test "vault shape rejects invalid base64 and control characters"
    import PassManager
    set t_vault to PassManager.new_vault_with_salt("master", "00112233445566778899aabbccddeeff", 10000)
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
    expect PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "--iterations", "10000", "init"], 1800000000).ok to be yes
    expect PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "add", "github", "alice", "s3cret"], 1800000001).ok to be yes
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
    expect PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/wrong.txt", "check"], 1800000003).ok to be no
    expect PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/wrong.txt", "recover"], 1800000004).ok to be no
    set t_recovered to PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "recover"], 1800000005)
    expect t_recovered.ok to be yes
    expect t_recovered.changed to be yes
    expect contains(t_recovered.output, "Recovered vault") to be yes
    expect PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "get", "github"], 1800000006).ok to be yes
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
    set t_vault to PassManager.new_vault_with_salt("master", "00112233445566778899aabbccddeeff", 10000)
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
    set t_vault to PassManager.new_vault_with_salt("master", "00112233445566778899aabbccddeeff", 10000)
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
    expect t_lower.bits < 37 to be yes
    expect t_lower.weak to be yes
    set t_symbol_pw to PassManager.password_strength("!!!!!!!!")
    expect t_symbol_pw.pool to be 25
    expect t_symbol_pw.bits < 37 to be yes
    expect t_symbol_pw.weak to be yes
    set t_thirteen to PassManager.password_strength("aaaaaaaaaaaaa")
    expect t_thirteen.bits < 60 to be yes
    expect t_thirteen.label is not "strong" to be yes
    expect t_thirteen.weak to be yes
    set t_seventeen to PassManager.password_strength("aaaaaaaaaaaaaaaaa")
    expect t_seventeen.bits < 60 to be yes
    expect t_seventeen.weak to be yes
    set t_eighteen to PassManager.password_strength("aaaaaaaaaaaaaaaaaa")
    expect t_eighteen.bits < 60 to be yes
    expect t_eighteen.label is not "very strong" to be yes
    expect t_eighteen.weak to be yes
    set t_mixed to PassManager.password_strength("aA1!aA1!aA1!aA1!")
    expect t_mixed.pool to be 87
    expect t_mixed.bits < 60 to be yes
    expect t_mixed.label is not "very strong" to be yes
    expect t_mixed.weak to be yes
    set t_digits to PassManager.password_strength("12345678901234567890")
    expect t_digits.pool to be 10
    expect t_digits.bits < 60 to be yes
    expect t_digits.weak to be yes
end
test "cooperative lock race keeps the first same-pid owner and reclaims stale locks once"
    import PassManager
    set t_tmp to ".pm_" + text.replace(uuid.generate(), "-", "") + "_"
    set t_lock to "tests/" + t_tmp + "review_race.lock"
    if files.exists(t_lock) then
        files.delete(t_lock)
    end
    set t_pid to PassManager.current_pid()
    set t_first to PassManager.acquire_lock(t_lock, t_pid, "race-one", PassManager.default_process_root())
    expect t_first.ok to be yes
    set t_second to PassManager.acquire_lock(t_lock, t_pid, "race-two", PassManager.default_process_root())
    expect t_second.ok to be no
    expect contains(t_second.message, "already using") to be yes
    set t_owner to PassManager.read_lock(t_lock)
    expect t_owner.ok to be yes
    expect t_owner.owner.session to be "race-one"
    expect PassManager.release_lock(t_lock, t_pid).ok to be yes
    files.write(t_lock, json.stringify({pid: 999999, session: "stale", epoch: time.now().seconds, app: "pass_manager", version: "0.3.0"}))
    set t_reclaimed to PassManager.acquire_lock(t_lock, t_pid, "race-three", PassManager.default_process_root())
    expect t_reclaimed.ok to be yes
    expect t_reclaimed.stale to be yes
    set t_blocked to PassManager.acquire_lock(t_lock, t_pid, "race-four", PassManager.default_process_root())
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
    expect PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/old-pass.txt", "--iterations", "10000", "init"], 1800001000).ok to be yes
    expect PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/old-pass.txt", "add", "github", "alice", "s3cret"], 1800001001).ok to be yes
    expect PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/old-pass.txt", "--new-password-file", "tests/fixtures/pw/new-pass.txt", "passwd"], 1800001002).ok to be yes
    files.write(t_path, "{broken")
    set t_recover_old to PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/old-pass.txt", "recover"], 1800001005)
    expect t_recover_old.ok to be no
    expect files.read(t_path) to be "{broken"
    set t_recover_new to PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/new-pass.txt", "recover"], 1800001004)
    expect t_recover_new.ok to be yes
    expect t_recover_new.changed to be yes
    expect PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/new-pass.txt", "get", "github"], 1800001006).ok to be yes
    expect PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/old-pass.txt", "get", "github"], 1800001007).ok to be no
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
    set t_vault to PassManager.new_vault_with_salt("master", "00112233445566778899aabbccddeeff", 10000)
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
    set t_dry to PassManager.run_command(t_dest, ["--password-file", "tests/fixtures/pw/empty.txt", "--force", "--dry-run", "restore", t_backup], 1800001100)
    expect t_dry.ok to be no
    set t_recover to PassManager.run_command(t_dest, ["--password-file", "tests/fixtures/pw/empty.txt", "recover"], 1800001101)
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
    set t_vault to PassManager.new_vault_with_salt("master", "00112233445566778899aabbccddeeff", 10000)
    set t_target_before to files.read("tests/fixtures/symlink-target.json")
    set t_save to PassManager.save_vault(t_vault, t_link)
    expect t_save.ok to be no
    expect contains(t_save.error, "symlink") to be yes
    expect files.read("tests/fixtures/symlink-target.json") to be t_target_before
    files.delete(t_big)
end
test "non-canonical base64 tokens and whitespace are rejected"
    import PassManager
    set t_vault to PassManager.new_vault_with_salt("master", "00112233445566778899aabbccddeeff", 10000)
    set t_added to PassManager.vault_add(t_vault, "master", {name: "github", username: "alice", password: "s3cret", notes: ""})
    set t_blob to t_added.vault.entries[0].blob
    set t_key to PassManager.derive_key("master", "00112233445566778899aabbccddeeff", 10000)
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
    set t_vault to PassManager.new_vault_with_salt("master", "00112233445566778899aabbccddeeff", 10000)
    expect PassManager.save_vault(t_vault, t_link).ok to be no
    set t_entries_after to path.list("tests/fixtures")
    for each t_name in t_entries_after
        expect starts_with(t_name, "symlink-vault.json.tmp.") to be no
        expect t_name is in t_entries_before to be yes
    end
    expect PassManager.acquire_lock(t_link, PassManager.current_pid(), "link-session", PassManager.default_process_root()).ok to be no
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
    set t_vault to PassManager.new_vault_with_salt("master", "00112233445566778899aabbccddeeff", 10000)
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
    set t_huge to {version: 1, salt: t_vault.salt, iterations: 10000, check: t_vault.check, entries: t_huge_entries, integrity: "sha256:abc"}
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
    set t_full to {version: 1, salt: t_vault.salt, iterations: 10000, check: t_vault.check, entries: t_full_entries, integrity: t_integrity}
    set t_full_key to PassManager.derive_key("master", t_vault.salt, 10000)
    set t_full.mac to PassManager.vault_mac_value(t_full, t_full_key)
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
    set t_nonce to "10112233445566778899aabbccddeeff"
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
    set t_vault to PassManager.new_vault_with_salt("master", "00112233445566778899aabbccddeeff", 10000)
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
    set t_key to PassManager.derive_key("master", "00112233445566778899aabbccddeeff", 10000)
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
    set t_vault to PassManager.new_vault_with_salt("master", "00112233445566778899aabbccddeeff", 10000)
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
    set t_vault to PassManager.new_vault_with_salt("master", "00112233445566778899aabbccddeeff", 10000)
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
    set t_vault to PassManager.new_vault_with_salt("master", "00112233445566778899aabbccddeeff", 10000)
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
    set t_recovered to PassManager.acquire_lock(t_lock, t_pid, "fresh-session", PassManager.default_process_root())
    expect t_recovered.ok to be yes
    expect PassManager.release_lock(t_lock, t_pid).ok to be yes
    files.write(t_lock, json.stringify({pid: 999998, session: "stale-owner-two", epoch: time.now().seconds - 10000, app: "pass_manager", version: "0.3.0"}))
    files.write(t_guard, json.stringify({pid: t_pid, session: "active-reclaimer", epoch: time.now().seconds, app: "pass_manager", version: "0.3.0"}) + "\n")
    set t_blocked to PassManager.acquire_lock(t_lock, t_pid, "other-session", PassManager.default_process_root())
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
test "rotation backup refresh failure reports committed primary with warning"
    import PassManager
    set t_tmp to ".pm_" + text.replace(uuid.generate(), "-", "") + "_"
    set t_path to "tests/" + t_tmp + "review_rotation_warning.json"
    set t_failed to PassManager.rotation_backup_result(t_path, {ok: no, path: "", error: "disk full"})
    expect t_failed.ok to be yes
    expect t_failed.error to be ""
    expect t_failed.path to be t_path
    expect t_failed.backup to be ""
    expect contains(t_failed.warning, "rotated") to be yes
    expect contains(t_failed.warning, "disk full") to be yes
    set t_good to PassManager.rotation_backup_result(t_path, {ok: yes, path: t_path + ".bak", error: ""})
    expect t_good.ok to be yes
    expect t_good.backup to be t_path + ".bak"
    expect t_good.warning to be ""
end
test "unicode variation selectors tags and canonical duplicate labels are rejected"
    import PassManager
    set t_vault to PassManager.new_vault_with_salt("master", "00112233445566778899aabbccddeeff", 10000)
    set t_variation to bytes.text([239, 184, 143])
    set t_tag1 to bytes.text([243, 160, 128, 129])
    set t_tag2 to bytes.text([243, 160, 128, 160])
    for each t_bad in [t_variation, t_tag1, t_tag2]
        set t_added to PassManager.vault_add(t_vault, "master", {name: "bad" + t_bad, username: "u", password: "p", notes: ""})
        expect t_added.ok to be no
        expect contains(t_added.error, "control") to be yes
        set t_added_user to PassManager.vault_add(t_vault, "master", {name: "ok", username: "u" + t_bad, password: "p", notes: ""})
        expect t_added_user.ok to be no
        expect contains(t_added_user.error, "control") to be yes
    end
    set t_precomposed to bytes.text([99, 97, 102, 195, 169])
    set t_decomposed to bytes.text([99, 97, 102, 101, 204, 129])
    set t_first to PassManager.vault_add(t_vault, "master", {name: t_precomposed, username: "u", password: "p", notes: ""})
    expect t_first.ok to be yes
    set t_second to PassManager.vault_add(t_first.vault, "master", {name: t_decomposed, username: "u", password: "p", notes: ""})
    expect t_second.ok to be no
    expect contains(t_second.error, "already exists") to be yes
    set t_blob to t_first.vault.entries[0].blob
    set t_dup to {version: t_first.vault.version, salt: t_first.vault.salt, iterations: t_first.vault.iterations, check: t_first.vault.check, entries: [{label: t_precomposed, blob: t_blob}, {label: t_decomposed, blob: t_blob}], integrity: t_first.vault.integrity, mac: t_first.vault.mac}
    set t_dup_shape to PassManager.vault_shape(t_dup)
    expect t_dup_shape.ok to be no
    expect contains(t_dup_shape.error, "duplicate") to be yes
    set t_bad_label_vault to {version: t_first.vault.version, salt: t_first.vault.salt, iterations: t_first.vault.iterations, check: t_first.vault.check, entries: [{label: "bad" + t_variation, blob: t_blob}], integrity: t_first.vault.integrity, mac: t_first.vault.mac}
    set t_bad_label_shape to PassManager.vault_shape(t_bad_label_vault)
    expect t_bad_label_shape.ok to be no
    expect contains(t_bad_label_shape.error, "control") to be yes
    set t_sanitized to PassManager.sanitize_text("a" + t_variation + t_tag1 + "b")
    expect contains(t_sanitized, t_variation) to be no
    expect contains(t_sanitized, t_tag1) to be no
end
test "load_vault_limited and bounded reads reject invalid limits"
    import PassManager
    set t_tmp to ".pm_" + text.replace(uuid.generate(), "-", "") + "_"
    set t_path to "tests/" + t_tmp + "review_limit.txt"
    if files.exists(t_path) then
        files.delete(t_path)
    end
    files.write(t_path, "0123456789abcdefghij")
    for each t_bad_limit in [-1, -0.5, "10", yes, nothing]
        set t_limited to PassManager.load_vault_limited(t_path, t_bad_limit)
        expect t_limited.ok to be no
        expect t_limited.kind to be "schema"
        expect contains(t_limited.error, "invalid vault size limit") to be yes
        set t_pre to PassManager.file_precheck(t_path, t_bad_limit)
        expect t_pre.ok to be no
        expect t_pre.category to be "invalid"
        set t_bounded to PassManager.read_text_bounded(t_path, t_bad_limit)
        expect t_bounded.ok to be no
        expect t_bounded.category to be "invalid"
    end
    set t_too_small to PassManager.load_vault_limited(t_path, 5)
    expect t_too_small.ok to be no
    expect contains(t_too_small.error, "too large") to be yes
    files.delete(t_path)
end
// Review-round adversarial coverage: password-derived vault MAC, reclaim
// guard contention, JSON budgets before parse, CLI status propagation,
// password-strength caps, and PID-reuse/portable liveness behavior.
test "forged vault tampering without the password is rejected by vault MAC"
    import PassManager
    set t_vault to PassManager.new_vault_with_salt("master", "00112233445566778899aabbccddeeff", 10000)
    set t_added to PassManager.vault_add(t_vault, "master", {name: "github", username: "alice", password: "s3cret", notes: ""})
    set t_forged to PassManager.copy_vault(t_added.vault)
    set t_forged.entries to []
    set t_forged.integrity to PassManager.vault_integrity_value(t_forged.version, t_forged.salt, t_forged.iterations, t_forged.check, t_forged.entries)
    set t_forged.mac to "hmac-sha256:" + text.pad("0", 64, "0")
    expect PassManager.vault_shape(t_forged).ok to be yes
    set t_checked to PassManager.check_vault(t_forged, "master")
    expect t_checked.ok to be no
    expect contains(t_checked.error, "MAC") to be yes
    set t_fake_key to PassManager.derive_key("attacker", t_forged.salt, t_forged.iterations)
    set t_wrong_key_vault to PassManager.sealed_vault(t_forged, t_forged.entries, t_fake_key)
    expect PassManager.vault_shape(t_wrong_key_vault).ok to be yes
    expect PassManager.check_vault(t_wrong_key_vault, "master").ok to be no
    set t_nomac to {version: t_added.vault.version, salt: t_added.vault.salt, iterations: t_added.vault.iterations, check: t_added.vault.check, entries: t_added.vault.entries, integrity: t_added.vault.integrity}
    set t_nomac_shape to PassManager.vault_shape(t_nomac)
    expect t_nomac_shape.ok to be no
    expect t_nomac_shape.kind to be "integrity"
    expect contains(t_nomac_shape.error, "authentication tag") to be yes
end

test "active reclaim guard blocks stale-lock reclaim without removing guard"
    import PassManager
    set t_tmp to ".pm_" + text.replace(uuid.generate(), "-", "") + "_"
    set t_lock to "tests/" + t_tmp + "adv_guard.lock"
    set t_guard to t_lock + ".reclaim"
    for each t_file in [t_lock, t_guard]
        if files.exists(t_file) then
            files.delete(t_file)
        end
    end
    set t_pid to PassManager.current_pid()
    files.write(t_lock, json.stringify({pid: 999999, session: "dead-owner", epoch: time.now().seconds - 10000, app: "pass_manager", version: "0.3.0"}) + "\n")
    set t_guard_meta to PassManager.lock_payload(t_pid, "active-reclaimer", PassManager.default_process_root())
    files.write(t_guard, json.stringify(t_guard_meta) + "\n")
    set t_blocked to PassManager.acquire_lock(t_lock, t_pid, "contender", PassManager.default_process_root())
    expect t_blocked.ok to be no
    expect contains(t_blocked.message, "reclaiming") to be yes
    expect files.exists(t_lock) to be yes
    expect files.exists(t_guard) to be yes
    for each t_file in [t_lock, t_guard]
        if files.exists(t_file) then
            files.delete(t_file)
        end
    end
end

test "deep nested JSON is rejected by budgets before parsing on every entry point"
    import PassManager
    set t_tmp to ".pm_" + text.replace(uuid.generate(), "-", "") + "_"
    set t_deep to text.pad("[", 80, "[") + text.pad("]", 80, "]")
    set t_deep_path to "tests/" + t_tmp + "deep_vault.json"
    set t_lock_path to "tests/" + t_tmp + "deep_lock.json"
    set t_import_path to "tests/" + t_tmp + "deep_import.json"
    set t_vault_path to "tests/" + t_tmp + "deep_target.json"
    for each t_file in [t_deep_path, t_lock_path, t_import_path, t_vault_path, t_vault_path + ".bak", t_vault_path + ".lock"]
        if files.exists(t_file) then
            files.delete(t_file)
        end
    end
    files.write(t_deep_path, t_deep)
    set t_loaded to PassManager.load_vault_limited(t_deep_path, 1000000)
    expect t_loaded.ok to be no
    expect t_loaded.kind to be "parse"
    expect contains(t_loaded.error, "budget") to be yes
    files.write(t_lock_path, t_deep)
    set t_lock to PassManager.read_lock(t_lock_path)
    expect t_lock.ok to be no
    expect contains(t_lock.message, "budget") to be yes
    files.write(t_import_path, t_deep)
    expect PassManager.run_command(t_vault_path, ["--password-file", "tests/fixtures/pw/master.txt", "--iterations", "10000", "init"], 1800009001).ok to be yes
    set t_import to PassManager.run_command(t_vault_path, ["--password-file", "tests/fixtures/pw/master.txt", "import", t_import_path], 1800009002)
    expect t_import.ok to be no
    expect contains(t_import.message, "budget") to be yes
    set t_vault to PassManager.new_vault_with_salt("master", "00112233445566778899aabbccddeeff", 10000)
    set t_key to PassManager.derive_key("master", "00112233445566778899aabbccddeeff", 10000)
    set t_deep_blob to PassManager.seal(t_key, t_deep)
    set t_parsed to PassManager.parse_entry_blob(t_key, t_deep_blob, "deep")
    expect t_parsed.ok to be no
    expect contains(t_parsed.error, "corrupted") to be yes
    expect PassManager.json_within_budget(t_deep, 32, 65536) to be no
    for each t_file in [t_deep_path, t_lock_path, t_import_path, t_vault_path, t_vault_path + ".bak", t_vault_path + ".lock"]
        if files.exists(t_file) then
            files.delete(t_file)
        end
    end
end

test "CLI main returns non-zero status metadata for failures and zero on success"
    import PassManager
    set t_missing to PassManager.main(["--quiet", "--file", "/tmp/" + text.replace(uuid.generate(), "-", "") + "_missing.json", "--password-file", "tests/fixtures/pw/master.txt", "check"])
    expect t_missing.ok to be no
    expect t_missing.exit_code to be 1
    expect t_missing.status to be 1
    set t_usage to PassManager.main(["--iterations", "not-a-number", "check"])
    expect t_usage.ok to be no
    expect t_usage.exit_code to be 2
    expect t_usage.status to be 2
    set t_ok to PassManager.main(["--quiet", "help"])
    expect t_ok.ok to be yes
    expect t_ok.exit_code to be 0
    expect t_ok.status to be 0
end

test "password strength caps repetitive sequence and dictionary passwords"
    import PassManager
    set t_repeat to PassManager.password_strength("aaaaaaaaaaaaaaaa")
    expect t_repeat.ok to be yes
    expect t_repeat.weak to be yes
    expect t_repeat.label is not "strong" to be yes
    expect t_repeat.bits < 20 to be yes
    set t_periodic to PassManager.password_strength("abcabcabcabcabcabc")
    expect t_periodic.weak to be yes
    expect t_periodic.bits < 30 to be yes
    set t_sequence to PassManager.password_strength("abcdefghijklmnop")
    expect t_sequence.weak to be yes
    expect t_sequence.bits < 60 to be yes
    set t_dictionary to PassManager.password_strength("password123456")
    expect t_dictionary.weak to be yes
    expect t_dictionary.label is not "strong" to be yes
    set t_strong to PassManager.password_strength("Xk9#mQ2$vL7@nR4!")
    expect t_strong.weak to be no
    expect t_strong.label to be "very strong"
end

test "PID reuse start identity and portable process-root liveness checks"
    import PassManager
    set t_tmp to ".pm_" + text.replace(uuid.generate(), "-", "") + "_"
    set t_lock to "tests/" + t_tmp + "adv_pid.lock"
    if files.exists(t_lock) then
        files.delete(t_lock)
    end
    set t_pid to PassManager.current_pid()
    expect t_pid > 0 to be yes
    set t_root to PassManager.default_process_root()
    expect is_text(t_root) to be yes
    expect files.exists(t_root) to be yes
    set t_identity to PassManager.process_identity(t_pid, t_root)
    expect t_identity.ok to be yes
    expect t_identity.alive to be yes
    expect t_identity.start_time is not nothing to be yes
    set t_now to time.now().seconds
    files.write(t_lock, json.stringify({pid: t_pid, session: "reused", epoch: t_now, start_time: t_identity.start_time + 12345, app: "pass_manager", version: "0.3.0"}) + "\n")
    set t_reused to PassManager.lock_status(t_lock, t_root)
    expect t_reused.held to be no
    expect t_reused.stale to be yes
    files.write(t_lock, json.stringify({pid: t_pid, session: "same", epoch: t_now, start_time: t_identity.start_time, app: "pass_manager", version: "0.3.0"}) + "\n")
    set t_held to PassManager.lock_status(t_lock, t_root)
    expect t_held.held to be yes
    expect t_held.stale to be no
    set t_missing_root to "tests/" + t_tmp + "missing_proc_root"
    set t_unknown to PassManager.process_identity(t_pid, t_missing_root)
    expect t_unknown.ok to be no
    expect t_unknown.unknown to be yes
    expect t_unknown.alive to be yes
    expect PassManager.pid_alive(t_pid, t_missing_root) to be yes
    if files.exists(t_lock) then
        files.delete(t_lock)
    end
end

test "seal_with_nonce rejects malformed and reused nonces server-side"
    import PassManager
    set t_key to PassManager.derive_key("master", "00112233445566778899aabbccddeeff", 1)
    set t_nonce to "ffffffffffffffffffffffffffffffff"
    set t_first to PassManager.seal_with_nonce(t_key, "first", t_nonce)
    expect is_text(t_first) to be yes
    set t_reused to PassManager.seal_with_nonce(t_key, "second", t_nonce)
    expect t_reused.ok to be no
    expect contains(t_reused.error, "already been used") to be yes
    set t_upper_reuse to PassManager.seal_with_nonce(t_key, "third", "FFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFF")
    expect t_upper_reuse.ok to be no
    expect contains(t_upper_reuse.error, "already been used") to be yes
    set t_short to PassManager.seal_with_nonce(t_key, "short", "00112233")
    expect t_short.ok to be no
    expect contains(t_short.error, "32 hexadecimal") to be yes
    set t_nonhex to PassManager.seal_with_nonce(t_key, "nonhex", text.pad("z", 32, "z"))
    expect t_nonhex.ok to be no
    expect contains(t_nonhex.error, "32 hexadecimal") to be yes
end

test "init and first-save exclusive path refuse to clobber existing content"
    import PassManager
    set t_tmp to ".pm_" + text.replace(uuid.generate(), "-", "") + "_"
    set t_path to "tests/" + t_tmp + "adv_no_clobber.json"
    for each t_file in [t_path, t_path + ".bak", t_path + ".lock"]
        if files.exists(t_file) then
            files.delete(t_file)
        end
    end
    files.write(t_path, "sentinel-existing-vault")
    set t_vault to PassManager.new_vault_with_salt("master", "00112233445566778899aabbccddeeff", 10000)
    set t_save to PassManager.save_vault_exclusive(t_vault, t_path)
    expect t_save.ok to be no
    expect contains(t_save.error, "already exists") to be yes
    expect files.read(t_path) to be "sentinel-existing-vault"
    set t_init to PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "--iterations", "10000", "init"], 1800009100)
    expect t_init.ok to be no
    expect contains(t_init.message, "already exists") to be yes
    expect files.read(t_path) to be "sentinel-existing-vault"
    if files.exists(t_path) then
        files.delete(t_path)
    end
    set t_fresh to PassManager.save_vault_exclusive(t_vault, t_path)
    expect t_fresh.ok to be yes
    expect PassManager.load_vault(t_path).ok to be yes
    for each t_file in [t_path, t_path + ".bak", t_path + ".lock"]
        if files.exists(t_file) then
            files.delete(t_file)
        end
    end
end

test "main reports refusal and runtime status metadata for exit propagation"
    import PassManager
    set t_password_refused to PassManager.main(["--password", "master", "check"])
    expect t_password_refused.ok to be no
    expect t_password_refused.exit_code to be 2
    expect t_password_refused.status to be 2
    expect contains(t_password_refused.message, "disabled") to be yes
    set t_new_refused to PassManager.main(["--new-password", "better", "passwd"])
    expect t_new_refused.ok to be no
    expect t_new_refused.exit_code to be 2
    set t_tmp to ".pm_" + text.replace(uuid.generate(), "-", "") + "_"
    set t_path to "tests/" + t_tmp + "adv_main.json"
    for each t_file in [t_path, t_path + ".bak", t_path + ".lock"]
        if files.exists(t_file) then
            files.delete(t_file)
        end
    end
    set t_ok to PassManager.main(["--quiet", "--file", t_path, "--password-file", "tests/fixtures/pw/master.txt", "--iterations", "10000", "init"])
    expect t_ok.ok to be yes
    expect t_ok.exit_code to be 0
    expect t_ok.status to be 0
    set t_wrong to PassManager.main(["--quiet", "--file", t_path, "--password-file", "tests/fixtures/pw/wrong.txt", "check"])
    expect t_wrong.ok to be no
    expect t_wrong.exit_code to be 1
    expect t_wrong.status to be 1
    for each t_file in [t_path, t_path + ".bak", t_path + ".lock"]
        if files.exists(t_file) then
            files.delete(t_file)
        end
    end
end

test "destination symlink and alias paths are refused without touching targets"
    import PassManager
    set t_link to "tests/fixtures/symlink-vault.json"
    set t_target to "tests/fixtures/symlink-target.json"
    set t_before to files.read(t_target)
    set t_vault to PassManager.new_vault_with_salt("master", "00112233445566778899aabbccddeeff", 10000)
    set t_save to PassManager.save_vault(t_vault, t_link)
    expect t_save.ok to be no
    expect contains(t_save.error, "symlink") to be yes
    set t_exclusive to PassManager.save_vault_exclusive(t_vault, t_link)
    expect t_exclusive.ok to be no
    expect contains(t_exclusive.error, "symlink") to be yes
    set t_tmp to ".pm_" + text.replace(uuid.generate(), "-", "") + "_"
    set t_source to "tests/" + t_tmp + "adv_symlink_source.json"
    for each t_file in [t_source, t_source + ".bak", t_source + ".lock"]
        if files.exists(t_file) then
            files.delete(t_file)
        end
    end
    expect PassManager.save_vault(t_vault, t_source).ok to be yes
    set t_copy to PassManager.copy_vault_file(t_source, t_link)
    expect t_copy.ok to be no
    expect contains(t_copy.error, "symlink") to be yes
    set t_restore to PassManager.restore_vault_file(t_source, t_link, "master")
    expect t_restore.ok to be no
    expect contains(t_restore.error, "symlink") to be yes
    expect PassManager.same_path(t_link, t_target) to be yes
    set t_alias_restore to PassManager.restore_vault_file(t_link, t_target, "master")
    expect t_alias_restore.ok to be no
    expect contains(t_alias_restore.error, "same") to be yes
    expect files.read(t_target) to be t_before
    expect files.read(t_link) to be t_before
    if files.exists(t_source) then
        files.delete(t_source)
    end
end

test "password file and stream inputs refuse symlinks empty paths and argv flags"
    import PassManager
    set t_link to "tests/fixtures/symlink-vault.json"
    set t_symlink to PassManager.read_password_file(t_link, "master password")
    expect t_symlink.ok to be no
    expect contains(t_symlink.message, "symlink") to be yes
    set t_parent_link to "tests/fixtures/parent-link/symlink-target.json"
    set t_parent to PassManager.read_password_file(t_parent_link, "master password")
    expect t_parent.ok to be no
    expect contains(t_parent.message, "symlink") to be yes
    set t_empty to PassManager.read_password_file("tests/fixtures/pw/empty.txt", "master password")
    expect t_empty.ok to be no
    expect contains(t_empty.message, "must not be empty") to be yes
    set t_stream_empty to PassManager.read_password_stream("/dev/null", "master password")
    expect t_stream_empty.ok to be no
    expect contains(t_stream_empty.message, "must not be empty") to be yes
    set t_stream_ok to PassManager.read_password_stream("tests/fixtures/pw/master.txt", "master password")
    expect t_stream_ok.ok to be yes
    expect t_stream_ok.value to be "master"
    set t_long_flag to PassManager.parse_cli_options(["--password=master", "check"])
    expect t_long_flag.ok to be no
    expect contains(t_long_flag.message, "disabled") to be yes
    set t_short_flag to PassManager.parse_cli_options(["-p", "master", "check"])
    expect t_short_flag.ok to be no
    set t_new_long to PassManager.parse_cli_options(["--new-password=better", "passwd"])
    expect t_new_long.ok to be no
    set t_new_short to PassManager.parse_cli_options(["--new=better", "passwd"])
    expect t_new_short.ok to be no
    set t_duplicate to PassManager.parse_cli_options(["--password-file", "a", "--password-file", "b", "check"])
    expect t_duplicate.ok to be no
    expect contains(t_duplicate.message, "more than once") to be yes
    set t_mixed to PassManager.parse_cli_options(["--password-file", "a", "--password-fd", "0", "check"])
    expect t_mixed.ok to be yes
    set t_mixed_run to PassManager.run_command("/tmp/adv_mixed.json", ["--password-file", "a", "--password-fd", "0", "check"], 1800009200)
    expect t_mixed_run.ok to be no
    expect contains(t_mixed_run.message, "only one") to be yes
end

test "exclusive init and lock stale reclaim remain atomic with owner tokens"
    import PassManager
    set t_tmp to ".pm_" + text.replace(uuid.generate(), "-", "") + "_"
    set t_lock to "tests/" + t_tmp + "adv_atomic.lock"
    if files.exists(t_lock) then
        files.delete(t_lock)
    end
    set t_pid to PassManager.current_pid()
    files.write(t_lock, json.stringify({pid: 999999, session: "dead", epoch: time.now().seconds - 10000, app: "pass_manager", version: "0.3.0"}))
    set t_reclaim to PassManager.acquire_lock(t_lock, t_pid, "reclaimer", PassManager.default_process_root())
    expect t_reclaim.ok to be yes
    expect t_reclaim.stale to be yes
    expect contains(files.read(t_lock), "reclaimer") to be yes
    set t_second to PassManager.acquire_lock(t_lock, t_pid, "second", PassManager.default_process_root())
    expect t_second.ok to be no
    expect PassManager.release_lock(t_lock, t_pid).ok to be yes
    if files.exists(t_lock) then
        files.delete(t_lock)
    end
end


// Review round 3 regression coverage for CSPRNG fail-closed generation,
// symlink-depth fail-closed checks, authenticated MAC/check recovery,
// seal failure propagation, bounded password streams, DoS quadratics,
// Unicode format controls, restore future-version force, and passwd argv.
test "review fixes reject deep paths and cover unicode format controls"
    import PassManager
    set t_deep to "x"
    set t_i to 0
    while t_i < 300
        set t_deep to t_deep + "/x"
        set t_i to t_i + 1
    end
    expect PassManager.path_has_symlink_parent(t_deep) to be yes
    expect PassManager.path_has_symlink_parent("tests/fixtures/pw/master.txt") to be no
    set t_vault to PassManager.new_vault_with_salt("master", "00112233445566778899aabbccddeeff", 10000)
    set t_controls to [
        bytes.text([220, 143]),
        bytes.text([240, 147, 144, 176]),
        bytes.text([240, 155, 178, 160]),
        bytes.text([216, 128]),
        bytes.text([243, 160, 128, 161]),
        bytes.text([239, 191, 185])
    ]
    for each t_control in t_controls
        set t_bad_name to PassManager.vault_add(t_vault, "master", {name: "bad" + t_control, username: "u", password: "p", notes: ""})
        expect t_bad_name.ok to be no
        expect contains(t_bad_name.error, "control") to be yes
        set t_bad_user to PassManager.vault_add(t_vault, "master", {name: "ok", username: "u" + t_control, password: "p", notes: ""})
        expect t_bad_user.ok to be no
        expect contains(t_bad_user.error, "control") to be yes
        set t_clean to PassManager.sanitize_text("a" + t_control + "b")
        expect contains(t_clean, t_control) to be no
    end
end
test "review fixes seal failures are surfaced by mutations and dry runs"
    import PassManager
    set t_vault to PassManager.new_vault_with_salt("master", "00112233445566778899aabbccddeeff", 10000)
    set t_slash to bytes.text([92])
    set t_huge to text.pad("", 65536, t_slash)
    set t_huge_entry to {name: "huge", username: t_huge, password: t_huge, notes: t_huge}
    set t_add to PassManager.vault_add(t_vault, "master", t_huge_entry)
    expect t_add.ok to be no
    expect contains(t_add.error, "too large") to be yes
    set t_ok to PassManager.vault_add(t_vault, "master", {name: "ok", username: "u", password: "p", notes: ""})
    expect t_ok.ok to be yes
    set t_update to PassManager.vault_update(t_ok.vault, "master", "ok", {username: t_huge, password: t_huge, notes: t_huge})
    expect t_update.ok to be no
    expect contains(t_update.error, "too large") to be yes
end
test "review fixes recover MAC and check corruption with matching backup only"
    import PassManager
    set t_tmp to ".pm_" + text.replace(uuid.generate(), "-", "") + "_"
    set t_path to "tests/" + t_tmp + "review_auth_recover.json"
    set t_backup to t_path + ".bak"
    for each t_file in [t_path, t_backup, t_path + ".lock"]
        if files.exists(t_file) then
            files.delete(t_file)
        end
    end
    set t_vault to PassManager.new_vault_with_salt("master", "00112233445566778899aabbccddeeff", 10000)
    set t_added to PassManager.vault_add(t_vault, "master", {name: "github", username: "alice", password: "s3cret", notes: ""})
    expect t_added.ok to be yes
    expect PassManager.save_vault(t_added.vault, t_path).ok to be yes
    expect PassManager.save_vault(t_added.vault, t_backup).ok to be yes
    set t_record to json.parse(files.read(t_path))
    set t_mac_first to text.slice(t_record.mac, length(t_record.mac) - 1, 1)
    set t_mac_repl to "0"
    if t_mac_first is "0" then
        set t_mac_repl to "1"
    end
    set t_record.mac to text.slice(t_record.mac, 0, length(t_record.mac) - 1) + t_mac_repl
    files.write(t_path, json.stringify(t_record))
    expect PassManager.load_vault(t_path).ok to be yes
    set t_wrong to PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/wrong.txt", "recover"], 1800009401)
    expect t_wrong.ok to be no
    expect PassManager.load_vault(t_path).ok to be yes
    set t_recovered to PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "recover"], 1800009402)
    expect t_recovered.ok to be yes
    expect t_recovered.changed to be yes
    expect PassManager.vault_get(PassManager.load_vault(t_path).vault, "master", "github").ok to be yes
    set t_names to path.list("tests")
    set t_prefix to t_tmp + "review_auth_recover.json.corrupt."
    for each t_name in t_names
        if starts_with(t_name, t_prefix) then
            files.delete("tests/" + t_name)
        end
    end
    set t_record2 to json.parse(files.read(t_backup))
    set t_check_first to text.slice(t_record2.check, 0, 1)
    set t_check_repl to "A"
    if t_check_first is "A" then
        set t_check_repl to "B"
    end
    set t_tampered_check to t_check_repl + text.slice(t_record2.check, 1, length(t_record2.check) - 1)
    set t_check2 to {version: t_record2.version, salt: t_record2.salt, iterations: t_record2.iterations, check: t_tampered_check, entries: t_record2.entries}
    set t_check2.integrity to PassManager.vault_integrity_value(t_check2.version, t_check2.salt, t_check2.iterations, t_check2.check, t_check2.entries)
    set t_check2.mac to t_record2.mac
    files.write(t_path, json.stringify(t_check2))
    expect PassManager.load_vault(t_path).ok to be yes
    set t_wrong2 to PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/wrong.txt", "recover"], 1800009403)
    expect t_wrong2.ok to be no
    set t_recovered2 to PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "recover"], 1800009404)
    expect t_recovered2.ok to be yes
    expect t_recovered2.changed to be yes
    set t_names2 to path.list("tests")
    for each t_name in t_names2
        if starts_with(t_name, t_prefix) then
            files.delete("tests/" + t_name)
        end
    end
    for each t_file in [t_path, t_backup, t_path + ".lock"]
        if files.exists(t_file) then
            files.delete(t_file)
        end
    end
end
test "review fixes reject stale-salt recovery over intact rotated vault"
    import PassManager
    set t_vault to PassManager.new_vault_with_salt("old-pass", "00112233445566778899aabbccddeeff", 10000)
    set t_added to PassManager.vault_add(t_vault, "old-pass", {name: "github", username: "alice", password: "s3cret", notes: ""})
    expect t_added.ok to be yes
    set t_rotated to PassManager.vault_change_password(t_added.vault, "old-pass", "new-pass")
    expect t_rotated.ok to be yes
    set t_loaded to {ok: yes, vault: t_rotated.vault}
    expect PassManager.check_vault(t_loaded.vault, "old-pass").ok to be no
    expect PassManager.check_vault(t_loaded.vault, "new-pass").ok to be yes
    set t_saved to PassManager.save_vault(t_loaded.vault, "tests/" + "review_stale_intact.json")
    expect t_saved.ok to be yes
    set t_backup_saved to PassManager.save_vault(t_added.vault, "tests/" + "review_stale_intact.json.bak")
    expect t_backup_saved.ok to be yes
    set t_recover to PassManager.run_command("tests/review_stale_intact.json", ["--password-file", "tests/fixtures/pw/old-pass.txt", "recover"], 1800009410)
    expect t_recover.ok to be no
    expect PassManager.vault_get(PassManager.load_vault("tests/review_stale_intact.json").vault, "new-pass", "github").ok to be yes
    for each t_file in ["tests/review_stale_intact.json", "tests/review_stale_intact.json.bak", "tests/review_stale_intact.json.lock"]
        if files.exists(t_file) then
            files.delete(t_file)
        end
    end
end
test "review fixes enforce future-version restore force and reject positional passwd secrets"
    import PassManager
    set t_tmp to ".pm_" + text.replace(uuid.generate(), "-", "") + "_"
    set t_path to "tests/" + t_tmp + "review_future_restore.json"
    set t_backup to t_path + ".bak"
    for each t_file in [t_path, t_backup, t_path + ".lock"]
        if files.exists(t_file) then
            files.delete(t_file)
        end
    end
    set t_vault to PassManager.new_vault_with_salt("master", "00112233445566778899aabbccddeeff", 10000)
    expect PassManager.save_vault(t_vault, t_backup).ok to be yes
    set t_future to {version: 2, salt: t_vault.salt, iterations: 10000, check: t_vault.check, entries: []}
    files.write(t_path, json.stringify(t_future))
    set t_no_force to PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "restore"], 1800009420)
    expect t_no_force.ok to be no
    expect contains(t_no_force.message, "future version") to be yes
    expect PassManager.load_vault(t_path).kind to be "version"
    set t_forced to PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "--force", "restore"], 1800009421)
    expect t_forced.ok to be yes
    set t_pos to PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "passwd", "leaked-one", "leaked-two"], 1800009422)
    expect t_pos.ok to be no
    expect contains(t_pos.message, "positional") to be yes
    set t_pos_one to PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "passwd", "leaked-new"], 1800009423)
    expect t_pos_one.ok to be no
    expect contains(t_pos_one.message, "positional") to be yes
    set t_token_one to PassManager.new_session(123)
    set t_token_two to PassManager.new_session(123)
    expect length(t_token_one) > 16 to be yes
    expect t_token_one is not t_token_two to be yes
    for each t_file in [t_path, t_backup, t_path + ".lock"]
        if files.exists(t_file) then
            files.delete(t_file)
        end
    end
end
test "review fixes bound password stream reads and remove quadratic scans"
    import PassManager
    set t_tmp to ".pm_" + text.replace(uuid.generate(), "-", "") + "_"
    set t_big to "tests/" + t_tmp + "review_stream_big.txt"
    set t_lines to "tests/" + t_tmp + "review_stream_lines.txt"
    if files.exists(t_big) then
        files.delete(t_big)
    end
    if files.exists(t_lines) then
        files.delete(t_lines)
    end
    files.write(t_big, text.pad("", 5000, "a"))
    set t_big_read to PassManager.read_password_stream(t_big, "master password")
    expect t_big_read.ok to be no
    expect contains(t_big_read.message, "too large") to be yes
    files.write(t_lines, text.pad("", 5000, "\n"))
    set t_lines_read to PassManager.read_password_stream(t_lines, "master password")
    expect t_lines_read.ok to be no
    expect contains(t_lines_read.message, "too large") to be yes
    files.delete(t_big)
    files.delete(t_lines)
    expect PassManager.password_distinct_count("abracadabra") to be 5
    expect PassManager.password_distinct_count(text.pad("", 65536, "ab")) to be 2
    set t_key to PassManager.derive_key("master", "00112233445566778899aabbccddeeff", 10000)
    set t_vault to PassManager.new_vault_with_salt("master", "00112233445566778899aabbccddeeff", 10000)
    set t_entries to []
    set t_i to 0
    while t_i < 200
        set t_name to "entry" + to_text(t_i)
        set t_blob to PassManager.seal(t_key, json.stringify({name: t_name, username: "u", password: "old", notes: ""}))
        append("t_entries", {label: t_name, blob: t_blob})
        set t_i to t_i + 1
    end
    set t_big_vault to PassManager.sealed_vault(t_vault, t_entries, t_key)
    set t_imports to []
    set t_j to 0
    while t_j < 200
        append("t_imports", {name: "entry" + to_text(t_j), username: "u", password: "new", notes: ""})
        set t_j to t_j + 1
    end
    set t_imported to PassManager.vault_import(t_big_vault, "master", t_imports, yes)
    expect t_imported.ok to be yes
    expect t_imported.added to be 0
    expect t_imported.updated to be 200
    expect length(t_imported.vault.entries) to be 200
    expect PassManager.vault_get(t_imported.vault, "master", "entry42").entry.password to be "new"
    set t_dup_imports to [{name: "entry1", username: "u", password: "again", notes: ""}, {name: "entry2", username: "u", password: "again", notes: ""}]
    set t_dup_imported to PassManager.vault_import(t_vault, "master", t_dup_imports, no)
    expect t_dup_imported.ok to be yes
    expect t_dup_imported.added to be 2
end
