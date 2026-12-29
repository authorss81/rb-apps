// Slice 3 hardening: read-size ceilings, import/info commands, missing-vault
// recovery, path-alias guards, lock inspection, and unicode round trips.
test "load_vault_limited enforces a read size ceiling"
    import PassManager
    set t_tmp to ".pm_" + text.replace(uuid.generate(), "-", "") + "_"
    set t_path to "tests/" + t_tmp + "slice3_limit.json"
    if files.exists(t_path) then
        files.delete(t_path)
    end
    set t_vault to PassManager.new_vault_with_salt("master", "00112233445566778899aabbccddeeff", 10000)
    set t_vault to PassManager.vault_add(t_vault, "master", {name: "github", username: "alice", password: "s3cret", notes: ""}).vault
    expect PassManager.save_vault(t_vault, t_path).ok to be yes
    set t_small to PassManager.load_vault_limited(t_path, 10)
    expect t_small.ok to be no
    expect t_small.kind to be "schema"
    expect contains(t_small.error, "too large") to be yes
    set t_roomy to PassManager.load_vault_limited(t_path, 1000000)
    expect t_roomy.ok to be yes
    expect length(t_roomy.vault.entries) to be 1
    expect PassManager.load_vault(t_path).ok to be yes
    expect PassManager.load_vault_limited("tests/" + t_tmp + "slice3_limit_missing.json", 10).kind to be "missing"
    files.delete(t_path)
end
test "entry fields reject oversized values and search caps its query"
    import PassManager
    set t_vault to PassManager.new_vault_with_salt("master", "00112233445566778899aabbccddeeff", 10000)
    set t_long to text.pad("x", 65537, "x")
    set t_notes to PassManager.vault_add(t_vault, "master", {name: "github", username: "alice", password: "s3cret", notes: t_long})
    expect t_notes.ok to be no
    expect contains(t_notes.error, "notes is too long") to be yes
    set t_username to PassManager.vault_add(t_vault, "master", {name: "github", username: t_long, password: "s3cret", notes: ""})
    expect t_username.ok to be no
    expect contains(t_username.error, "username is too long") to be yes
    set t_password to PassManager.vault_add(t_vault, "master", {name: "github", username: "alice", password: t_long, notes: ""})
    expect t_password.ok to be no
    expect contains(t_password.error, "password is too long") to be yes
    set t_ok to PassManager.vault_add(t_vault, "master", {name: "github", username: "alice", password: "s3cret", notes: ""})
    expect t_ok.ok to be yes
    set t_query to text.pad("a", 4097, "a")
    set t_search to PassManager.vault_search(t_ok.vault, "master", t_query)
    expect t_search.ok to be no
    expect contains(t_search.error, "too long") to be yes
end
test "info reports missing present backup and lock state"
    import PassManager
    set t_tmp to ".pm_" + text.replace(uuid.generate(), "-", "") + "_"
    set t_path to "tests/" + t_tmp + "slice3_info.json"
    set t_backup to t_path + ".bak"
    set t_lock to t_path + ".lock"
    for each t_file in [t_path, t_backup, t_lock]
        if files.exists(t_file) then
            files.delete(t_file)
        end
    end
    set t_missing to PassManager.run_command(t_path, ["info"], 1800000000)
    expect t_missing.ok to be yes
    expect contains(t_missing.output, "Status: missing") to be yes
    expect contains(t_missing.output, "Metadata: redacted") to be yes
    expect contains(t_missing.output, "Backup:") to be no
    expect PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "--iterations", "10000", "init"], 1800000001).ok to be yes
    set t_fresh to PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "info"], 1800000002)
    expect t_fresh.ok to be yes
    expect contains(t_fresh.output, "Entries: 0") to be yes
    expect contains(t_fresh.output, "Backup: absent") to be yes
    expect PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "--secret-file", "tests/fixtures/pw/s3cret.txt", "add", "github", "alice"], 1800000003).ok to be yes
    set t_present to PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "info"], 1800000004)
    expect t_present.ok to be yes
    expect contains(t_present.output, "Status: present") to be yes
    expect contains(t_present.output, "Version: 1") to be yes
    expect contains(t_present.output, "Iterations: 10000") to be yes
    expect contains(t_present.output, "Entries: 1") to be yes
    expect contains(t_present.output, "Backup: present") to be yes
    set t_redacted to PassManager.run_command(t_path, ["info"], 1800000004)
    expect t_redacted.ok to be yes
    expect contains(t_redacted.output, "Status: present") to be yes
    expect contains(t_redacted.output, "Metadata: redacted") to be yes
    expect contains(t_redacted.output, "Entries:") to be no
    expect contains(t_redacted.output, "Iterations:") to be no
    expect contains(t_redacted.output, "Version:") to be no
    expect contains(t_redacted.output, "Backup:") to be no
    expect contains(t_redacted.output, "Lock:") to be no
    set t_wrong_info to PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/wrong.txt", "info"], 1800000004)
    expect t_wrong_info.ok to be yes
    expect contains(t_wrong_info.output, "Authenticated: no") to be yes
    expect contains(t_wrong_info.output, "Entries:") to be no
    expect contains(t_wrong_info.output, "Backup:") to be no
    expect contains(t_wrong_info.output, "Lock:") to be no
    expect PassManager.run_command(t_path, ["backup"], 1800000005).ok to be yes
    set t_backed to PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "--json", "info"], 1800000005)
    set t_parsed to json.parse(t_backed.output)
    expect t_parsed.exists to be yes
    expect t_parsed.authenticated to be yes
    expect t_parsed.version to be 1
    expect t_parsed.iterations to be 10000
    expect t_parsed.entries to be 1
    expect t_parsed.backup to be yes
    expect t_parsed.lock to be no
    set t_pid to PassManager.current_pid()
    expect PassManager.acquire_lock(t_lock, t_pid, "info-session", PassManager.default_process_root()).ok to be yes
    set t_held to PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "info"], 1800000006)
    expect t_held.ok to be yes
    expect contains(t_held.output, "Lock: held by pid " + to_text(t_pid)) to be yes
    set t_held_redacted to PassManager.run_command(t_path, ["info"], 1800000006)
    expect t_held_redacted.ok to be yes
    expect contains(t_held_redacted.output, "Lock:") to be no
    expect contains(t_held_redacted.output, to_text(t_pid)) to be no
    expect PassManager.release_lock(t_lock, t_pid).ok to be yes
    set t_extra to PassManager.run_command(t_path, ["info", "extra"], 1800000007)
    expect t_extra.ok to be no
    expect contains(t_extra.message, "info takes no arguments") to be yes
    for each t_file in [t_path, t_backup, t_lock]
        if files.exists(t_file) then
            files.delete(t_file)
        end
    end
end
test "vault import adds updates and rejects conflicts atomically"
    import PassManager
    set t_vault to PassManager.new_vault_with_salt("master", "00112233445566778899aabbccddeeff", 10000)
    set t_vault to PassManager.vault_add(t_vault, "master", {name: "alpha", username: "a", password: "old", notes: ""}).vault
    set t_added to PassManager.vault_import(t_vault, "master", [{name: "beta", username: "b", password: "two", notes: "n"}], no)
    expect t_added.ok to be yes
    expect t_added.added to be 1
    expect t_added.updated to be 0
    expect PassManager.vault_get(t_added.vault, "master", "beta").entry.password to be "two"
    expect PassManager.vault_get(t_added.vault, "master", "alpha").entry.password to be "old"
    set t_conflict to PassManager.vault_import(t_added.vault, "master", [{name: "alpha", username: "a2", password: "new", notes: ""}, {name: "gamma", username: "g", password: "three", notes: ""}], no)
    expect t_conflict.ok to be no
    expect contains(t_conflict.error, "already exists") to be yes
    expect PassManager.vault_get(t_added.vault, "master", "alpha").entry.password to be "old"
    expect PassManager.vault_get(t_added.vault, "master", "gamma").ok to be no
    set t_updated to PassManager.vault_import(t_added.vault, "master", [{name: "alpha", username: "a2", password: "new", notes: "changed"}, {name: "gamma", username: "g", password: "three", notes: ""}], yes)
    expect t_updated.ok to be yes
    expect t_updated.added to be 1
    expect t_updated.updated to be 1
    expect PassManager.vault_get(t_updated.vault, "master", "alpha").entry.password to be "new"
    expect PassManager.vault_get(t_updated.vault, "master", "gamma").entry.username to be "g"
    expect PassManager.vault_import(t_updated.vault, "master", [{name: "one"}, {name: "one"}], yes).ok to be no
    expect PassManager.vault_import(t_updated.vault, "master", [{username: "missing-name"}], yes).ok to be no
    expect PassManager.vault_import(t_updated.vault, "master", [{name: "bad", username: 3}], yes).ok to be no
    expect PassManager.vault_import(t_updated.vault, "master", "not a list", yes).ok to be no
    expect PassManager.vault_import(t_updated.vault, "wrong", [{name: "z"}], yes).ok to be no
end
test "run_command import merges files with force dry-run and validation"
    import PassManager
    set t_tmp to ".pm_" + text.replace(uuid.generate(), "-", "") + "_"
    set t_path to "tests/" + t_tmp + "slice3_import.json"
    set t_backup to t_path + ".bak"
    set t_lock to t_path + ".lock"
    set t_file to "tests/" + t_tmp + "slice3_import_entries.json"
    set t_bad_file to "tests/" + t_tmp + "slice3_import_bad.json"
    set t_dup_file to "tests/" + t_tmp + "slice3_import_dup.json"
    for each t_file_path in [t_path, t_backup, t_lock, t_file, t_bad_file, t_dup_file]
        if files.exists(t_file_path) then
            files.delete(t_file_path)
        end
    end
    expect PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "--iterations", "10000", "init"], 1800000000).ok to be yes
    expect PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "--secret-file", "tests/fixtures/pw/old.txt", "add", "alpha", "a"], 1800000001).ok to be yes
    files.write(t_file, json.stringify([{name: "beta", username: "b", password: "two", notes: "n"}, {name: "alpha", username: "a2", password: "new", notes: "changed"}]))
    set t_conflict to PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "import", t_file], 1800000002)
    expect t_conflict.ok to be no
    expect contains(t_conflict.message, "already exists") to be yes
    expect PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "list"], 1800000003).output to be "alpha"
    set t_dry to PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "--force", "--dry-run", "import", t_file], 1800000004)
    expect t_dry.ok to be yes
    expect contains(t_dry.output, "Would import") to be yes
    expect contains(t_dry.output, "1 new, 1 updated") to be yes
    expect PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "get", "alpha"], 1800000005).output to be "name: alpha\nusername: a\npassword: old\nnotes: "
    set t_imported to PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "--force", "import", t_file], 1800000006)
    expect t_imported.ok to be yes
    expect contains(t_imported.output, "Imported 2 entries (1 new, 1 updated)") to be yes
    set t_list to PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "list"], 1800000007)
    expect t_list.output to be "alpha\nbeta"
    set t_get to PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "get", "alpha"], 1800000008)
    expect contains(t_get.output, "username: a2") to be yes
    expect contains(t_get.output, "password: new") to be yes
    set t_json to PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "--json", "--force", "import", t_file], 1800000009)
    set t_parsed to json.parse(t_json.output)
    expect t_parsed.added to be 0
    expect t_parsed.updated to be 2
    expect t_parsed.total to be 2
    expect PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "import", "tests/" + t_tmp + "slice3_import_missing.json"], 1800000010).ok to be no
    files.write(t_bad_file, "{not json")
    expect PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "import", t_bad_file], 1800000011).ok to be no
    files.write(t_bad_file, "{\"name\": \"x\"}")
    set t_not_list to PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "import", t_bad_file], 1800000012)
    expect t_not_list.ok to be no
    expect contains(t_not_list.message, "JSON list") to be yes
    files.write(t_dup_file, json.stringify([{name: "one"}, {name: "one"}]))
    expect PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "import", t_dup_file], 1800000013).ok to be no
    expect PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "import", "tests"], 1800000014).ok to be no
    for each t_file_path in [t_path, t_backup, t_lock, t_file, t_bad_file, t_dup_file]
        if files.exists(t_file_path) then
            files.delete(t_file_path)
        end
    end
end
test "recover restores a missing vault from its backup"
    import PassManager
    set t_tmp to ".pm_" + text.replace(uuid.generate(), "-", "") + "_"
    set t_path to "tests/" + t_tmp + "slice3_recover_missing.json"
    set t_backup to t_path + ".bak"
    set t_lock to t_path + ".lock"
    set t_prefix to t_tmp + "slice3_recover_missing.json.corrupt."
    for each t_file in [t_path, t_backup, t_lock]
        if files.exists(t_file) then
            files.delete(t_file)
        end
    end
    expect PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "--iterations", "10000", "init"], 1800000000).ok to be yes
    expect PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "--secret-file", "tests/fixtures/pw/s3cret.txt", "add", "github", "alice"], 1800000001).ok to be yes
    expect PassManager.run_command(t_path, ["backup"], 1800000002).ok to be yes
    files.delete(t_path)
    set t_dry to PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "--dry-run", "recover"], 1800000003)
    expect t_dry.ok to be yes
    expect contains(t_dry.output, "Would restore missing vault") to be yes
    expect files.exists(t_path) to be no
    set t_wrong to PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/wrong.txt", "recover"], 1800000004)
    expect t_wrong.ok to be no
    expect files.exists(t_path) to be no
    set t_recovered to PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "recover"], 1800000005)
    expect t_recovered.ok to be yes
    expect t_recovered.changed to be yes
    expect contains(t_recovered.output, "Recovered vault") to be yes
    expect files.exists(t_path) to be yes
    expect PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "get", "github"], 1800000006).ok to be yes
    files.delete(t_path)
    files.delete(t_backup)
    set t_none to PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "recover"], 1800000007)
    expect t_none.ok to be no
    expect contains(t_none.message, "vault not found") to be yes
    set t_names to path.list("tests")
    for each t_name in t_names
        if starts_with(t_name, t_prefix) then
            files.delete("tests/" + t_name)
        end
    end
end
test "path alias guards reject identical copy and restore targets"
    import PassManager
    set t_tmp to ".pm_" + text.replace(uuid.generate(), "-", "") + "_"
    set t_path to "tests/" + t_tmp + "slice3_alias.json"
    set t_backup to t_path + ".bak"
    set t_lock to t_path + ".lock"
    set t_alias to "./tests/../tests/" + t_tmp + "slice3_alias.json"
    set t_alias_backup to "./tests/../tests/" + t_tmp + "slice3_alias.json.bak"
    for each t_file in [t_path, t_backup, t_lock]
        if files.exists(t_file) then
            files.delete(t_file)
        end
    end
    expect PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "--iterations", "10000", "init"], 1800000000).ok to be yes
    expect PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "--secret-file", "tests/fixtures/pw/s3cret.txt", "add", "github", "alice"], 1800000001).ok to be yes
    expect PassManager.run_command(t_path, ["backup"], 1800000002).ok to be yes
    set t_before to files.read(t_path)
    set t_copy to PassManager.copy_vault_file(t_path, t_alias)
    expect t_copy.ok to be no
    expect contains(t_copy.error, "same path") to be yes
    expect files.read(t_path) to be t_before
    set t_restore to PassManager.restore_vault_file(t_backup, t_alias_backup, nothing)
    expect t_restore.ok to be no
    expect contains(t_restore.error, "same") to be yes
    expect files.read(t_path) to be t_before
    for each t_file in [t_path, t_backup, t_lock]
        if files.exists(t_file) then
            files.delete(t_file)
        end
    end
end
test "lock_status reports free held stale and malformed locks"
    import PassManager
    set t_tmp to ".pm_" + text.replace(uuid.generate(), "-", "") + "_"
    set t_path to "tests/" + t_tmp + "slice3_status.lock"
    if files.exists(t_path) then
        files.delete(t_path)
    end
    set t_free to PassManager.lock_status(t_path, PassManager.default_process_root())
    expect t_free.held to be no
    expect t_free.stale to be no
    set t_pid to PassManager.current_pid()
    expect PassManager.acquire_lock(t_path, t_pid, "status-one", PassManager.default_process_root()).ok to be yes
    set t_held to PassManager.lock_status(t_path, PassManager.default_process_root())
    expect t_held.held to be yes
    expect t_held.stale to be no
    expect t_held.owner.pid to be t_pid
    set t_second to PassManager.acquire_lock(t_path, t_pid, "status-two", PassManager.default_process_root())
    expect t_second.ok to be no
    expect contains(t_second.message, "already using") to be yes
    expect PassManager.release_lock(t_path, t_pid).ok to be yes
    files.write(t_path, "not json")
    set t_malformed to PassManager.lock_status(t_path, PassManager.default_process_root())
    expect t_malformed.held to be no
    expect t_malformed.stale to be yes
    files.write(t_path, json.stringify({pid: 999999, session: "dead", epoch: time.now().seconds, app: "pass_manager", version: "0.3.0"}))
    set t_dead to PassManager.lock_status(t_path, PassManager.default_process_root())
    expect t_dead.held to be no
    expect t_dead.stale to be yes
    files.write(t_path, json.stringify({pid: 1, session: "live", epoch: time.now().seconds, app: "pass_manager", version: "0.3.0"}))
    set t_live to PassManager.lock_status(t_path, PassManager.default_process_root())
    expect t_live.held to be yes
    expect t_live.stale to be no
    set t_refused to PassManager.acquire_lock(t_path, t_pid, "status-three", PassManager.default_process_root())
    expect t_refused.ok to be no
    if files.exists(t_path) then
        files.delete(t_path)
    end
end
test "unicode labels survive add get list search and export"
    import PassManager
    set t_vault to PassManager.new_vault_with_salt("master", "00112233445566778899aabbccddeeff", 10000)
    set t_name to "café-日本"
    set t_added to PassManager.vault_add(t_vault, "master", {name: t_name, username: "Jörg", password: "pässwörd", notes: "пароль"})
    expect t_added.ok to be yes
    set t_got to PassManager.vault_get(t_added.vault, "master", t_name)
    expect t_got.ok to be yes
    expect t_got.entry.username to be "Jörg"
    expect t_got.entry.password to be "pässwörd"
    set t_listed to PassManager.vault_list(t_added.vault, "master")
    expect t_listed.entries[0].name to be t_name
    set t_search to PassManager.vault_search(t_added.vault, "master", "CAFÉ")
    expect t_search.ok to be yes
    expect t_search.count to be 1
    expect PassManager.entry_names(t_listed.entries)[0] to be t_name
    set t_exported to PassManager.vault_export(t_added.vault, "master")
    expect t_exported.entries[0].notes to be "пароль"
    set t_renamed to PassManager.vault_rename(t_added.vault, "master", t_name, "café-2")
    expect t_renamed.ok to be yes
    expect PassManager.vault_get(t_renamed.vault, "master", "café-2").ok to be yes
end
