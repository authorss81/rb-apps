// Slice 2 additions: search, duplicate, audit, password files, restore, and
// malformed-entry hardening.
test "vault search matches names usernames and notes case-insensitively"
    import PassManager
    set t_vault to PassManager.new_vault_with_salt("master", "00112233445566778899aabbccddeeff", 10000)
    set t_vault to PassManager.vault_add(t_vault, "master", {name: "alpha", username: "Alice", password: "p1", notes: "Work"}).vault
    set t_vault to PassManager.vault_add(t_vault, "master", {name: "beta", username: "bob", password: "p2", notes: "Personal"}).vault
    set t_vault to PassManager.vault_add(t_vault, "master", {name: "gamma", username: "carol", password: "s3cret", notes: ""}).vault
    set t_username to PassManager.vault_search(t_vault, "master", "ALI")
    expect t_username.ok to be yes
    expect t_username.count to be 1
    expect t_username.entries[0].name to be "alpha"
    set t_notes to PassManager.vault_search(t_vault, "master", "PERSONAL")
    expect t_notes.count to be 1
    expect t_notes.entries[0].name to be "beta"
    set t_name to PassManager.vault_search(t_vault, "master", "amm")
    expect t_name.count to be 1
    expect t_name.entries[0].name to be "gamma"
    expect PassManager.vault_search(t_vault, "master", "nowhere").count to be 0
    expect PassManager.vault_search(t_vault, "master", "  ").ok to be no
    expect PassManager.vault_search(t_vault, "master", 3).ok to be no
    expect PassManager.vault_search(t_vault, "wrong", "alpha").ok to be no
end
test "vault duplicate copies entries without changing the source"
    import PassManager
    set t_vault to PassManager.new_vault_with_salt("master", "00112233445566778899aabbccddeeff", 10000)
    set t_vault to PassManager.vault_add(t_vault, "master", {name: "github", username: "alice", password: "s3cret", notes: "work"}).vault
    set t_copy to PassManager.vault_duplicate(t_vault, "master", "github", "github-copy")
    expect t_copy.ok to be yes
    expect t_copy.entry.name to be "github-copy"
    expect t_copy.entry.username to be "alice"
    expect t_copy.entry.password to be "s3cret"
    expect length(t_copy.vault.entries) to be 2
    expect PassManager.vault_get(t_copy.vault, "master", "github").entry.password to be "s3cret"
    expect PassManager.vault_get(t_copy.vault, "master", "github-copy").entry.notes to be "work"
    expect PassManager.vault_duplicate(t_copy.vault, "master", "github", "github-copy").ok to be no
    expect PassManager.vault_duplicate(t_copy.vault, "master", "missing", "other").ok to be no
    expect PassManager.vault_duplicate(t_copy.vault, "master", "github", "").ok to be no
    expect PassManager.vault_duplicate(t_copy.vault, "wrong", "github", "other").ok to be no
end
test "password strength ranks length and character classes"
    import PassManager
    set t_empty to PassManager.password_strength("")
    expect t_empty.ok to be yes
    expect t_empty.label to be "empty"
    expect t_empty.weak to be yes
    set t_weak to PassManager.password_strength("abc")
    expect t_weak.weak to be yes
    expect t_weak.bits < 60 to be yes
    set t_digits to PassManager.password_strength("12345678901234567890")
    set t_strong to PassManager.password_strength("Xk9#mQ2$vL7@nR4!")
    expect t_strong.ok to be yes
    expect t_strong.weak to be no
    expect t_strong.bits > t_digits.bits to be yes
    expect t_strong.label to be "very strong"
    set t_classes to PassManager.password_class_counts("aA1!")
    expect t_classes.lowercase to be yes
    expect t_classes.uppercase to be yes
    expect t_classes.digits to be yes
    expect t_classes.symbols to be yes
    expect PassManager.password_strength(42).ok to be no
end
test "vault audit reports weak and reused passwords without secrets"
    import PassManager
    set t_vault to PassManager.new_vault_with_salt("master", "00112233445566778899aabbccddeeff", 10000)
    set t_vault to PassManager.vault_add(t_vault, "master", {name: "weak", username: "w", password: "abc", notes: ""}).vault
    set t_vault to PassManager.vault_add(t_vault, "master", {name: "reuse-one", username: "r1", password: "ReusedPass123!", notes: ""}).vault
    set t_vault to PassManager.vault_add(t_vault, "master", {name: "reuse-two", username: "r2", password: "ReusedPass123!", notes: ""}).vault
    set t_vault to PassManager.vault_add(t_vault, "master", {name: "empty", username: "e", password: "", notes: ""}).vault
    set t_vault to PassManager.vault_add(t_vault, "master", {name: "strong", username: "s", password: "Xk9#mQ2$vL7@nR4!", notes: ""}).vault
    set t_audit to PassManager.vault_audit(t_vault, "master")
    expect t_audit.ok to be yes
    expect t_audit.total to be 5
    expect t_audit.weak_count to be 2
    expect t_audit.reused_count to be 1
    expect t_audit.reused[0].count to be 2
    expect t_audit.reused[0].names[0] is in ["reuse-one", "reuse-two"] to be yes
    expect "password" is in keys(t_audit) to be no
    expect "password" is in keys(t_audit.weak[0]) to be no
    expect PassManager.vault_audit(t_vault, "wrong").ok to be no
end
test "password files feed init add check passwd and reject conflicts"
    import PassManager
    set t_tmp to ".pm_" + text.replace(uuid.generate(), "-", "") + "_"
    set t_path to "tests/" + t_tmp + "slice2_pw.json"
    set t_backup to t_path + ".bak"
    set t_password_file to "tests/" + t_tmp + "slice2_pw.txt"
    set t_new_file to "tests/" + t_tmp + "slice2_new.txt"
    for each t_file in [t_path, t_backup, t_password_file, t_new_file, t_path + ".lock"]
        if files.exists(t_file) then
            files.delete(t_file)
        end
    end
    files.write(t_password_file, "file-master\n")
    files.write(t_new_file, "file-new\r\n")
    set t_init to PassManager.run_command(t_path, ["--password-file", t_password_file, "--iterations", "10000", "init"], 1800000000)
    expect t_init.ok to be yes
    set t_added to PassManager.run_command(t_path, ["--password-file", t_password_file, "--secret-file", "tests/fixtures/pw/s3cret.txt", "add", "github", "alice"], 1800000001)
    expect t_added.ok to be yes
    expect PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/file-master.txt", "check"], 1800000002).ok to be yes
    expect PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/wrong.txt", "check"], 1800000003).ok to be no
    set t_changed to PassManager.run_command(t_path, ["--password-file", t_password_file, "--new-password-file", t_new_file, "passwd"], 1800000004)
    expect t_changed.ok to be yes
    expect PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/file-master.txt", "check"], 1800000005).ok to be no
    expect PassManager.run_command(t_path, ["--password-file", t_new_file, "check"], 1800000006).ok to be yes
    set t_conflict to PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/x.txt", "--password-fd", "3", "check"], 1800000007)
    expect t_conflict.ok to be no
    expect contains(t_conflict.message, "only one") to be yes
    set t_argv_refused to PassManager.run_command(t_path, ["--password", "master", "check"], 1800000007)
    expect t_argv_refused.ok to be no
    expect contains(t_argv_refused.message, "disabled") to be yes
    expect PassManager.run_command(t_path, ["--password-file", "tests/" + t_tmp + "slice2_missing.txt", "check"], 1800000008).ok to be no
    files.write(t_password_file, "\n")
    set t_empty to PassManager.run_command(t_path, ["--password-file", t_password_file, "check"], 1800000009)
    expect t_empty.ok to be no
    expect contains(t_empty.message, "must not be empty") to be yes
    expect PassManager.parse_cli_options(["--password-file"]).ok to be no
    expect PassManager.parse_cli_options(["--new-password-file"]).ok to be no
    set t_parsed to PassManager.parse_cli_options(["--password-file", "a", "--new-password-file=b"])
    expect t_parsed.options.password_file to be "a"
    expect t_parsed.options.new_password_file to be "b"
    for each t_file in [t_path, t_backup, t_password_file, t_new_file, t_path + ".lock"]
        if files.exists(t_file) then
            files.delete(t_file)
        end
    end
end
test "restore replaces a vault from a backup with force and dry-run"
    import PassManager
    set t_tmp to ".pm_" + text.replace(uuid.generate(), "-", "") + "_"
    set t_path to "tests/" + t_tmp + "slice2_restore.json"
    set t_backup to t_path + ".bak"
    set t_alt to "tests/" + t_tmp + "slice2_restore_alt.json"
    for each t_file in [t_path, t_backup, t_alt, t_path + ".lock"]
        if files.exists(t_file) then
            files.delete(t_file)
        end
    end
    expect PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "--iterations", "10000", "init"], 1800000000).ok to be yes
    expect PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "--secret-file", "tests/fixtures/pw/s3cret.txt", "add", "github", "alice"], 1800000001).ok to be yes
    expect PassManager.run_command(t_path, ["backup"], 1800000002).ok to be yes
    expect PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "--secret-file", "tests/fixtures/pw/other.txt", "add", "gitlab", "bob"], 1800000003).ok to be yes
    set t_refused to PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "restore"], 1800000004)
    expect t_refused.ok to be no
    expect contains(t_refused.message, "use --force") to be yes
    set t_dry to PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "--force", "--dry-run", "restore"], 1800000005)
    expect t_dry.ok to be yes
    expect t_dry.changed to be no
    expect PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "get", "gitlab"], 1800000006).ok to be yes
    set t_restored to PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "--force", "restore"], 1800000007)
    expect t_restored.ok to be yes
    expect t_restored.changed to be yes
    expect PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "get", "github"], 1800000008).ok to be yes
    expect PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "get", "gitlab"], 1800000009).ok to be no
    set t_wrong to PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/wrong.txt", "--force", "restore"], 1800000010)
    expect t_wrong.ok to be no
    expect PassManager.copy_vault_file(t_path, t_alt).ok to be yes
    expect PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "--secret-file", "tests/fixtures/pw/p.txt", "add", "third", "c"], 1800000011).ok to be yes
    set t_explicit to PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "--force", "restore", t_alt], 1800000012)
    expect t_explicit.ok to be yes
    expect PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "get", "third"], 1800000013).ok to be no
    expect PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "--force", "restore", "tests/" + t_tmp + "slice2_missing.bak"], 1800000014).ok to be no
    for each t_file in [t_path, t_backup, t_alt, t_path + ".lock"]
        if files.exists(t_file) then
            files.delete(t_file)
        end
    end
end
test "malformed decrypted entries and invalid passwords are rejected cleanly"
    import PassManager
    set t_vault to PassManager.new_vault_with_salt("master", "00112233445566778899aabbccddeeff", 10000)
    set t_vault to PassManager.vault_add(t_vault, "master", {name: "github", username: "alice", password: "s3cret", notes: ""}).vault
    set t_key to PassManager.derive_key("master", "00112233445566778899aabbccddeeff", 10000)
    expect PassManager.check_vault(t_vault, 5).ok to be no
    expect contains(PassManager.check_vault(t_vault, 5).error, "must be text") to be yes
    expect PassManager.vault_add(t_vault, 5, {name: "x", username: "", password: "", notes: ""}).ok to be no
    expect PassManager.vault_change_password(t_vault, "master", "").ok to be no
    expect contains(PassManager.vault_change_password(t_vault, "master", "").error, "must not be empty") to be yes
    expect PassManager.vault_change_password(t_vault, "master", 7).ok to be no
    set t_not_json to PassManager.copy_vault(t_vault)
    set t_not_json.entries to [{label: "github", blob: PassManager.seal(t_key, "not json")}]
    set t_not_json to PassManager.sealed_vault(t_not_json, t_not_json.entries, t_key)
    set t_bad_json to PassManager.vault_get(t_not_json, "master", "github")
    expect t_bad_json.ok to be no
    expect contains(t_bad_json.error, "entry is corrupted") to be yes
    set t_mismatch to PassManager.copy_vault(t_vault)
    set t_mismatch.entries to [{label: "github", blob: PassManager.seal(t_key, json.stringify({name: "other", username: "", password: "", notes: ""}))}]
    set t_mismatch to PassManager.sealed_vault(t_mismatch, t_mismatch.entries, t_key)
    set t_bad_label to PassManager.vault_get(t_mismatch, "master", "github")
    expect t_bad_label.ok to be no
    expect contains(t_bad_label.error, "does not match") to be yes
    expect PassManager.vault_list(t_mismatch, "master").ok to be no
    expect PassManager.vault_audit(t_mismatch, "master").ok to be no
    expect PassManager.open(t_key, 3).ok to be no
end
test "cli search duplicate and audit are complete"
    import PassManager
    set t_tmp to ".pm_" + text.replace(uuid.generate(), "-", "") + "_"
    set t_path to "tests/" + t_tmp + "slice2_cli.json"
    for each t_file in [t_path, t_path + ".bak", t_path + ".lock"]
        if files.exists(t_file) then
            files.delete(t_file)
        end
    end
    expect PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "--iterations", "10000", "init"], 1800000000).ok to be yes
    expect PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "--secret-file", "tests/fixtures/pw/abc.txt", "add", "github", "alice", "--notes", "work"], 1800000001).ok to be yes
    expect PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "--secret-file", "tests/fixtures/pw/reused.txt", "add", "gitlab", "alice", "--notes", "personal"], 1800000002).ok to be yes
    expect PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "--secret-file", "tests/fixtures/pw/reused.txt", "add", "server", "root", "--notes", "ops"], 1800000003).ok to be yes
    set t_search to PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "search", "alice"], 1800000004)
    expect t_search.ok to be yes
    expect t_search.output to be "github\ngitlab"
    set t_search_json to PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "--json", "search", "ALICE"], 1800000005)
    expect length(json.parse(t_search_json.output)) to be 2
    set t_search_notes to PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "find", "personal"], 1800000006)
    expect t_search_notes.output to be "gitlab"
    expect PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "search"], 1800000007).ok to be no
    expect PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "search", "--bogus"], 1800000008).ok to be no
    set t_copy to PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "copy", "github", "github-copy"], 1800000009)
    expect t_copy.ok to be yes
    expect PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "get", "github-copy"], 1800000010).ok to be yes
    expect PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "copy", "github"], 1800000011).ok to be no
    set t_audit to PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "audit"], 1800000012)
    expect t_audit.ok to be yes
    expect contains(t_audit.output, "4 entries") to be yes
    expect contains(t_audit.output, "weak") to be yes
    expect contains(t_audit.output, "Reused") to be yes
    set t_audit_json to PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "--json", "audit"], 1800000013)
    set t_parsed to json.parse(t_audit_json.output)
    expect t_parsed.total to be 4
    expect t_parsed.reused_count to be 2
    expect PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "audit", "extra"], 1800000014).ok to be no
    for each t_file in [t_path, t_path + ".bak", t_path + ".lock"]
        if files.exists(t_file) then
            files.delete(t_file)
        end
    end
end
test "load save and copy reject directories and device paths"
    import PassManager
    set t_tmp to ".pm_" + text.replace(uuid.generate(), "-", "") + "_"
    set t_vault to PassManager.new_vault_with_salt("master", "00112233445566778899aabbccddeeff", 10000)
    set t_directory to PassManager.load_vault("tests")
    expect t_directory.ok to be no
    expect t_directory.kind to be "io"
    expect PassManager.save_vault(t_vault, "tests").ok to be no
    expect PassManager.backup_vault_file("tests").ok to be no
    expect PassManager.copy_vault_file("tests", "tests/" + t_tmp + "slice2_copy_never.json").ok to be no
    expect files.exists("tests/" + t_tmp + "slice2_copy_never.json") to be no
    set t_device to PassManager.load_vault("/dev/null")
    expect t_device.ok to be no
    expect t_device.kind to be "io"
    expect PassManager.save_vault(t_vault, "/dev/null").ok to be no
    expect PassManager.restore_vault_file("tests/" + t_tmp + "slice2_missing_restore.bak", "tests/" + t_tmp + "slice2_never.json", nothing).ok to be no
end
