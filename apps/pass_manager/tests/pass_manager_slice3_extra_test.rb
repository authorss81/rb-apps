// Extra Slice 3 hardening: URL metadata, ambiguous-character generation,
// password-file guards, lock edge cases, recovery failures, CLI aliases,
// integrity ordering, and persistence round trips.
test "url field round trips through add get list search update rename duplicate and export"
    import PassManager
    set t_vault to PassManager.new_vault_with_salt("master", "00112233445566778899aabbccddeeff", 10000)
    set t_added to PassManager.vault_add(t_vault, "master", {name: "github", username: "alice", password: "s3cret", notes: "work", url: "https://github.com/login"})
    expect t_added.ok to be yes
    set t_vault to t_added.vault
    set t_got to PassManager.vault_get(t_vault, "master", "github")
    expect t_got.ok to be yes
    expect t_got.entry.url to be "https://github.com/login"
    set t_listed to PassManager.vault_list(t_vault, "master")
    expect t_listed.entries[0].url to be "https://github.com/login"
    set t_search to PassManager.vault_search(t_vault, "master", "GITHUB.COM")
    expect t_search.ok to be yes
    expect t_search.count to be 1
    set t_updated to PassManager.vault_update(t_vault, "master", "github", {url: "https://gitlab.com"})
    expect t_updated.ok to be yes
    expect t_updated.entry.url to be "https://gitlab.com"
    expect t_updated.entry.password to be "s3cret"
    set t_renamed to PassManager.vault_rename(t_updated.vault, "master", "github", "gitlab")
    expect t_renamed.ok to be yes
    expect t_renamed.entry.url to be "https://gitlab.com"
    set t_copy to PassManager.vault_duplicate(t_renamed.vault, "master", "gitlab", "gitlab-copy")
    expect t_copy.ok to be yes
    expect t_copy.entry.url to be "https://gitlab.com"
    set t_exported to PassManager.vault_export(t_copy.vault, "master")
    expect t_exported.entries[0].url to be "https://gitlab.com"
    set t_plain to PassManager.vault_add(t_vault, "master", {name: "plain", username: "", password: "", notes: ""})
    expect t_plain.ok to be yes
    expect "url" is in keys(PassManager.vault_get(t_plain.vault, "master", "plain").entry) to be no
end
test "url field validation rejects non text and oversized values"
    import PassManager
    set t_vault to PassManager.new_vault_with_salt("master", "00112233445566778899aabbccddeeff", 10000)
    set t_bad to PassManager.vault_add(t_vault, "master", {name: "x", url: 3})
    expect t_bad.ok to be no
    expect contains(t_bad.error, "url must be text") to be yes
    set t_long to text.pad("u", 65537, "u")
    set t_oversized to PassManager.vault_add(t_vault, "master", {name: "x", url: t_long})
    expect t_oversized.ok to be no
    expect contains(t_oversized.error, "url is too long") to be yes
    set t_ok to PassManager.vault_add(t_vault, "master", {name: "x", url: ""})
    expect t_ok.ok to be yes
    set t_bad_update to PassManager.vault_update(t_ok.vault, "master", "x", {url: 5})
    expect t_bad_update.ok to be no
    expect contains(t_bad_update.error, "url must be text") to be yes
    set t_imported to PassManager.vault_import(t_ok.vault, "master", [{name: "y", url: "https://y"}], no)
    expect t_imported.ok to be yes
    expect PassManager.vault_get(t_imported.vault, "master", "y").entry.url to be "https://y"
    expect PassManager.vault_import(t_imported.vault, "master", [{name: "z", url: 3}], no).ok to be no
    expect PassManager.vault_get(t_imported.vault, "master", "z").ok to be no
end
test "cli add update get import and export handle url fields"
    import PassManager
    set t_tmp to ".pm_" + text.replace(uuid.generate(), "-", "") + "_"
    set t_path to "tests/" + t_tmp + "s3x_url.json"
    set t_backup to t_path + ".bak"
    set t_lock to t_path + ".lock"
    set t_file to "tests/" + t_tmp + "s3x_url_import.json"
    for each t_file_path in [t_path, t_backup, t_lock, t_file]
        if files.exists(t_file_path) then
            files.delete(t_file_path)
        end
    end
    expect PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "--iterations", "10000", "init"], 1800000000).ok to be yes
    set t_added to PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "--url", "https://example.com/a", "--secret-file", "tests/fixtures/pw/s3cret.txt", "add", "alpha", "alice"], 1800000001)
    expect t_added.ok to be yes
    set t_get to PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "get", "alpha"], 1800000002)
    expect t_get.ok to be yes
    expect contains(t_get.output, "url: https://example.com/a") to be yes
    set t_json to PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "--json", "get", "alpha"], 1800000003)
    expect json.parse(t_json.output).url to be "https://example.com/a"
    set t_updated to PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "--url", "https://example.com/b", "update", "alpha"], 1800000004)
    expect t_updated.ok to be yes
    expect contains(PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "get", "alpha"], 1800000005).output, "url: https://example.com/b") to be yes
    files.write(t_file, json.stringify([{name: "beta", username: "bob", password: "pw", notes: "", url: "https://example.com/c"}]))
    expect PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "import", t_file], 1800000006).ok to be yes
    expect contains(PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "get", "beta"], 1800000007).output, "url: https://example.com/c") to be yes
    set t_exported to json.parse(PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "export"], 1800000008).output)
    expect t_exported[0].url to be "https://example.com/b"
    expect t_exported[1].url to be "https://example.com/c"
    for each t_file_path in [t_path, t_backup, t_lock, t_file]
        if files.exists(t_file_path) then
            files.delete(t_file_path)
        end
    end
end
test "cli parser understands url and ambiguous flags"
    import PassManager
    set t_parsed to PassManager.parse_cli_options(["--url", "https://x", "--no-ambiguous"])
    expect t_parsed.ok to be yes
    expect t_parsed.options.url to be "https://x"
    expect t_parsed.options.ambiguous to be no
    set t_equals to PassManager.parse_cli_options(["--url=https://y"])
    expect t_equals.options.url to be "https://y"
    expect PassManager.parse_cli_options(["--url"]).ok to be no
    expect PassManager.parse_cli_options([]).options.ambiguous to be yes
end
test "password generator excludes ambiguous characters on request"
    import PassManager
    set t_tmp to ".pm_" + text.replace(uuid.generate(), "-", "") + "_"
    set t_options to {lowercase: yes, uppercase: yes, digits: yes, symbols: yes, ambiguous: no}
    set t_first to PassManager.generate_password_with_options(64, t_options, 123)
    set t_second to PassManager.generate_password_with_options(64, t_options, 123)
    expect t_first.ok to be yes
    expect length(t_first.password) to be 64
    expect t_first.password to be t_second.password
    for each t_char in PassManager.text_chars(t_first.password)
        expect contains("0Oo1lI", t_char) to be no
    end
    set t_classes to PassManager.password_class_counts(t_first.password)
    expect t_classes.lowercase to be yes
    expect t_classes.uppercase to be yes
    expect t_classes.digits to be yes
    expect t_classes.symbols to be yes
    set t_cli to PassManager.run_command("tests/" + t_tmp + "s3x_generate.json", ["generate", "48", "--seed", "9", "--no-ambiguous"], 1800000000)
    expect t_cli.ok to be yes
    expect length(t_cli.output) to be 48
    for each t_char in PassManager.text_chars(t_cli.output)
        expect contains("0Oo1lI", t_char) to be no
    end
    set t_digits to PassManager.run_command("tests/" + t_tmp + "s3x_generate.json", ["generate", "8", "--seed", "2", "--no-lowercase", "--no-uppercase", "--no-symbols", "--no-ambiguous"], 1800000001)
    expect t_digits.ok to be yes
    for each t_char in PassManager.text_chars(t_digits.output)
        expect contains("23456789", t_char) to be yes
    end
    expect PassManager.generate_password_with_options(8, "bad", 1).ok to be no
end
test "password files reject directories devices oversized and missing paths"
    import PassManager
    set t_tmp to ".pm_" + text.replace(uuid.generate(), "-", "") + "_"
    set t_big to "tests/" + t_tmp + "s3x_big.txt"
    if files.exists(t_big) then
        files.delete(t_big)
    end
    set t_directory to PassManager.read_password_file("tests", "master password")
    expect t_directory.ok to be no
    expect contains(t_directory.message, "path is a directory") to be yes
    set t_device to PassManager.read_password_file("/dev/null", "master password")
    expect t_device.ok to be no
    expect contains(t_device.message, "not a regular file") to be yes
    files.write(t_big, text.pad("a", 5000, "a"))
    set t_large to PassManager.read_password_file(t_big, "master password")
    expect t_large.ok to be no
    expect contains(t_large.message, "too large") to be yes
    set t_missing to PassManager.read_password_file("tests/" + t_tmp + "s3x_missing_password.txt", "master password")
    expect t_missing.ok to be no
    expect contains(t_missing.message, "not found") to be yes
    files.write(t_big, "secret\r\n\n")
    set t_read to PassManager.read_password_file(t_big, "master password")
    expect t_read.ok to be yes
    expect t_read.value to be "secret"
    files.delete(t_big)
end
test "derive key rejects malformed salts passwords and rounds"
    import PassManager
    expect PassManager.derive_key("master", "short", 10000) to be ""
    expect PassManager.derive_key("master", "zzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz", 10000) to be ""
    expect PassManager.derive_key(3, "00112233445566778899aabbccddeeff", 10000) to be ""
    expect PassManager.derive_key("master", "00112233445566778899aabbccddeeff", "4") to be ""
    expect PassManager.derive_key("master", "00112233445566778899aabbccddeeff", 0) to be ""
    expect PassManager.derive_key("master", "00112233445566778899aabbccddeeff", -1) to be ""
end
test "lock edge cases cover blank paths future epochs and directories"
    import PassManager
    set t_tmp to ".pm_" + text.replace(uuid.generate(), "-", "") + "_"
    set t_lock to "tests/" + t_tmp + "s3x_lock.lock"
    if files.exists(t_lock) then
        files.delete(t_lock)
    end
    expect PassManager.lock_status("", PassManager.default_process_root()).held to be no
    expect PassManager.acquire_lock("", 1, "s", PassManager.default_process_root()).ok to be no
    expect PassManager.release_lock("", 1).ok to be no
    expect PassManager.release_lock(t_lock, 1).ok to be yes
    set t_pid to PassManager.current_pid()
    files.write(t_lock, json.stringify({pid: 0, session: "recent", epoch: time.now().seconds, app: "pass_manager", version: "0.3.0"}))
    set t_recent to PassManager.lock_status(t_lock, PassManager.default_process_root())
    expect t_recent.held to be yes
    expect t_recent.stale to be no
    expect PassManager.acquire_lock(t_lock, t_pid, "mine", PassManager.default_process_root()).ok to be no
    files.write(t_lock, json.stringify({pid: 0, session: "future", epoch: time.now().seconds + 10000, app: "pass_manager", version: "0.3.0"}))
    set t_future to PassManager.lock_status(t_lock, PassManager.default_process_root())
    expect t_future.held to be no
    expect t_future.stale to be yes
    set t_future_acquire to PassManager.acquire_lock(t_lock, t_pid, "mine", PassManager.default_process_root())
    expect t_future_acquire.ok to be yes
    expect t_future_acquire.stale to be yes
    expect PassManager.release_lock(t_lock, t_pid).ok to be yes
    files.write(t_lock, json.stringify({pid: 0, session: "old", epoch: time.now().seconds - 10000, app: "pass_manager", version: "0.3.0"}))
    set t_stale to PassManager.acquire_lock(t_lock, t_pid, "mine", PassManager.default_process_root())
    expect t_stale.ok to be yes
    expect t_stale.stale to be yes
    expect PassManager.release_lock(t_lock, t_pid).ok to be yes
    set t_directory to PassManager.acquire_lock("tests", t_pid, "dir", PassManager.default_process_root())
    expect t_directory.ok to be no
    expect PassManager.acquire_lock(t_lock, t_pid, "one", PassManager.default_process_root()).ok to be yes
    set t_reacquire to PassManager.acquire_lock(t_lock, t_pid, "two", PassManager.default_process_root())
    expect t_reacquire.ok to be no
    expect contains(t_reacquire.message, "already using") to be yes
    set t_owner to PassManager.read_lock(t_lock)
    expect t_owner.ok to be yes
    expect t_owner.owner.session to be "one"
    expect PassManager.release_lock(t_lock, t_pid).ok to be yes
    if files.exists(t_lock) then
        files.delete(t_lock)
    end
end
test "recovery fails cleanly when both primary and backup are corrupt"
    import PassManager
    set t_tmp to ".pm_" + text.replace(uuid.generate(), "-", "") + "_"
    set t_path to "tests/" + t_tmp + "s3x_both.json"
    set t_backup to t_path + ".bak"
    set t_prefix to t_tmp + "s3x_both.json.corrupt."
    for each t_file in [t_path, t_backup]
        if files.exists(t_file) then
            files.delete(t_file)
        end
    end
    files.write(t_path, "{bad")
    files.write(t_backup, "{also bad")
    set t_recovered to PassManager.load_vault_with_recovery(t_path)
    expect t_recovered.ok to be no
    expect t_recovered.recovered to be no
    expect t_recovered.quarantine to be ""
    expect files.exists(t_path) to be yes
    expect files.read(t_path) to be "{bad"
    expect files.exists(t_backup) to be yes
    expect files.read(t_backup) to be "{also bad"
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
test "recover refuses a missing vault when the backup is corrupt"
    import PassManager
    set t_tmp to ".pm_" + text.replace(uuid.generate(), "-", "") + "_"
    set t_path to "tests/" + t_tmp + "s3x_recover_corrupt.json"
    set t_backup to t_path + ".bak"
    set t_lock to t_path + ".lock"
    for each t_file in [t_path, t_backup, t_lock]
        if files.exists(t_file) then
            files.delete(t_file)
        end
    end
    files.write(t_backup, "{not a vault")
    set t_recovered to PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "recover"], 1800000000)
    expect t_recovered.ok to be no
    expect files.exists(t_path) to be no
    expect files.exists(t_backup) to be yes
    for each t_file in [t_path, t_backup, t_lock]
        if files.exists(t_file) then
            files.delete(t_file)
        end
    end
end
test "cli aliases cover entry and search commands"
    import PassManager
    set t_tmp to ".pm_" + text.replace(uuid.generate(), "-", "") + "_"
    set t_path to "tests/" + t_tmp + "s3x_cli_a.json"
    for each t_file in [t_path, t_path + ".bak", t_path + ".lock"]
        if files.exists(t_file) then
            files.delete(t_file)
        end
    end
    expect PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "--iterations", "10000", "init"], 1800000000).ok to be yes
    expect PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "--secret-file", "tests/fixtures/pw/s3cret.txt", "add", "alpha", "alice"], 1800000001).ok to be yes
    expect PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "verify"], 1800000002).ok to be yes
    expect contains(PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "show", "alpha"], 1800000003).output, "name: alpha") to be yes
    expect PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "ls"], 1800000004).output to be "alpha"
    expect PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "clone", "alpha", "alpha2"], 1800000005).ok to be yes
    expect PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "mv", "alpha2", "alpha3"], 1800000006).ok to be yes
    expect PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "--notes", "edited", "edit", "alpha3"], 1800000007).ok to be yes
    expect PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "find", "EDITED"], 1800000008).output to be "alpha3"
    expect PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "rm", "alpha3"], 1800000009).ok to be yes
    for each t_file in [t_path, t_path + ".bak", t_path + ".lock"]
        if files.exists(t_file) then
            files.delete(t_file)
        end
    end
end
test "cli aliases cover password change and json list search outputs"
    import PassManager
    set t_tmp to ".pm_" + text.replace(uuid.generate(), "-", "") + "_"
    set t_path to "tests/" + t_tmp + "s3x_cli_b.json"
    for each t_file in [t_path, t_path + ".bak", t_path + ".lock"]
        if files.exists(t_file) then
            files.delete(t_file)
        end
    end
    expect PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "--iterations", "10000", "init"], 1800000000).ok to be yes
    expect PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "--secret-file", "tests/fixtures/pw/s3cret.txt", "add", "alpha", "alice"], 1800000001).ok to be yes
    expect PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "--new-password-file", "tests/fixtures/pw/better.txt", "change-password"], 1800000010).ok to be yes
    expect PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "check"], 1800000011).ok to be no
    expect PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/better.txt", "check"], 1800000012).ok to be yes
    set t_list_json to json.parse(PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/better.txt", "--json", "list"], 1800000013).output)
    expect length(t_list_json) to be 1
    expect t_list_json[0].name to be "alpha"
    expect "password" is in keys(t_list_json[0]) to be no
    expect "notes" is in keys(t_list_json[0]) to be no
    set t_search_json to json.parse(PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/better.txt", "--json", "search", "alpha"], 1800000090).output)
    expect length(t_search_json) to be 1
    expect "password" is in keys(t_search_json[0]) to be no
    for each t_file in [t_path, t_path + ".bak", t_path + ".lock"]
        if files.exists(t_file) then
            files.delete(t_file)
        end
    end
end
test "cli aliases cover json mutation stats audit export and info"
    import PassManager
    set t_tmp to ".pm_" + text.replace(uuid.generate(), "-", "") + "_"
    set t_path to "tests/" + t_tmp + "s3x_cli_c.json"
    for each t_file in [t_path, t_path + ".bak", t_path + ".lock"]
        if files.exists(t_file) then
            files.delete(t_file)
        end
    end
    expect PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/better.txt", "--iterations", "10000", "init"], 1800000000).ok to be yes
    expect PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/better.txt", "--secret-file", "tests/fixtures/pw/s3cret.txt", "add", "alpha", "alice"], 1800000001).ok to be yes
    set t_add_json to json.parse(PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/better.txt", "--json", "--secret-file", "tests/fixtures/pw/pw.txt", "add", "beta", "bob"], 1800000014).output)
    expect t_add_json.name to be "beta"
    expect t_add_json.entries to be 2
    set t_update_json to json.parse(PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/better.txt", "--json", "--notes", "new", "update", "beta"], 1800000015).output)
    expect t_update_json.notes to be "new"
    expect "password" is in keys(t_update_json) to be no
    set t_rename_json to json.parse(PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/better.txt", "--json", "rename", "beta", "gamma"], 1800000016).output)
    expect t_rename_json.new to be "gamma"
    set t_stats_json to json.parse(PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/better.txt", "--json", "stats"], 1800000017).output)
    expect t_stats_json.count to be 2
    for each t_file in [t_path, t_path + ".bak", t_path + ".lock"]
        if files.exists(t_file) then
            files.delete(t_file)
        end
    end
end
test "cli aliases cover json audit export info remove and final passwd"
    import PassManager
    set t_tmp to ".pm_" + text.replace(uuid.generate(), "-", "") + "_"
    set t_path to "tests/" + t_tmp + "s3x_cli_d.json"
    for each t_file in [t_path, t_path + ".bak", t_path + ".lock"]
        if files.exists(t_file) then
            files.delete(t_file)
        end
    end
    expect PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/better.txt", "--iterations", "10000", "init"], 1800000000).ok to be yes
    expect PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/better.txt", "--secret-file", "tests/fixtures/pw/s3cret.txt", "add", "alpha", "alice"], 1800000001).ok to be yes
    expect PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/better.txt", "--secret-file", "tests/fixtures/pw/pw.txt", "add", "beta", "bob"], 1800000002).ok to be yes
    set t_audit_json to json.parse(PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/better.txt", "--json", "audit"], 1800000018).output)
    expect t_audit_json.total to be 2
    set t_export_json to json.parse(PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/better.txt", "export"], 1800000019).output)
    expect length(t_export_json) to be 2
    set t_info_json to json.parse(PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/better.txt", "--json", "info"], 1800000020).output)
    expect t_info_json.entries to be 2
    set t_remove_json to json.parse(PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/better.txt", "--json", "remove", "beta"], 1800000021).output)
    expect t_remove_json.entries to be 1
    set t_passwd_json to json.parse(PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/better.txt", "--new-password-file", "tests/fixtures/pw/final.txt", "--json", "passwd"], 1800000022).output)
    expect t_passwd_json.changed to be yes
    expect PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/final.txt", "check"], 1800000023).ok to be yes
    for each t_file in [t_path, t_path + ".bak", t_path + ".lock"]
        if files.exists(t_file) then
            files.delete(t_file)
        end
    end
end
test "cli commands reject extra arguments and bad options"
    import PassManager
    set t_tmp to ".pm_" + text.replace(uuid.generate(), "-", "") + "_"
    set t_path to "tests/" + t_tmp + "s3x_cli_errors.json"
    for each t_file in [t_path, t_path + ".bak", t_path + ".lock"]
        if files.exists(t_file) then
            files.delete(t_file)
        end
    end
    expect PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "--iterations", "10000", "init"], 1800000000).ok to be yes
    expect PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "--secret-file", "tests/fixtures/pw/s3cret.txt", "add", "alpha", "alice"], 1800000001).ok to be yes
    set t_cases to [["check", "extra"], ["list", "extra"], ["stats", "extra"], ["audit", "extra"], ["export", "extra"], ["info", "extra"], ["backup", "a", "b"], ["recover", "extra"], ["restore", "a", "b"], ["get", "alpha", "extra"], ["remove", "alpha", "extra"], ["update", "alpha", "extra"], ["duplicate", "alpha"], ["rename", "alpha"], ["passwd", "a", "b", "c"], ["init", "extra"], ["generate", "1", "2", "3"], ["add", "a", "b", "c", "d"], ["import", "a", "b"], ["search"]]
    for each t_case in t_cases
        set t_args to chain(["--password-file", "tests/fixtures/pw/master.txt"], t_case)
        expect PassManager.run_command(t_path, t_args, 1800000002).ok to be no
    end
    expect PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "update", "alpha"], 1800000003).ok to be no
    expect PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "add", "x", "--bogus"], 1800000004).ok to be no
    expect PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "frobnicate"], 1800000005).ok to be no
    for each t_file in [t_path, t_path + ".bak", t_path + ".lock"]
        if files.exists(t_file) then
            files.delete(t_file)
        end
    end
end
test "integrity checks bind entry order and optional field presence"
    import PassManager
    set t_vault to PassManager.new_vault_with_salt("master", "00112233445566778899aabbccddeeff", 10000)
    expect PassManager.vault_shape({version: 0, salt: t_vault.salt, iterations: 10000, check: t_vault.check, entries: []}).ok to be no
    expect PassManager.vault_shape({version: 1.5, salt: t_vault.salt, iterations: 10000, check: t_vault.check, entries: []}).ok to be no
    expect PassManager.vault_shape({version: 1, salt: "zzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz", iterations: 10000, check: t_vault.check, entries: []}).ok to be no
    expect PassManager.vault_shape({version: 1, salt: t_vault.salt, iterations: 1.5, check: t_vault.check, entries: []}).ok to be no
    expect PassManager.vault_shape({version: 1, salt: t_vault.salt, iterations: 10000, check: "AAAA", entries: []}).ok to be no
    set t_added to PassManager.vault_add(t_vault, "master", {name: "alpha", username: "a", password: "one", notes: ""})
    set t_two to PassManager.vault_add(t_added.vault, "master", {name: "beta", username: "b", password: "two", notes: ""})
    set t_entries to t_two.vault.entries
    set t_integrity to PassManager.vault_integrity_value(t_two.vault.version, t_two.vault.salt, t_two.vault.iterations, t_two.vault.check, t_entries)
    set t_good to {version: t_two.vault.version, salt: t_two.vault.salt, iterations: t_two.vault.iterations, check: t_two.vault.check, entries: t_entries, integrity: t_integrity, mac: t_two.vault.mac}
    expect PassManager.vault_shape(t_good).ok to be yes
    set t_reordered to {version: t_two.vault.version, salt: t_two.vault.salt, iterations: t_two.vault.iterations, check: t_two.vault.check, entries: [t_entries[1], t_entries[0]], integrity: t_integrity}
    expect PassManager.vault_shape(t_reordered).kind to be "integrity"
    set t_bad_integrity to {version: t_two.vault.version, salt: t_two.vault.salt, iterations: t_two.vault.iterations, check: t_two.vault.check, entries: t_entries, integrity: 3}
    expect PassManager.vault_shape(t_bad_integrity).kind to be "integrity"
    set t_no_integrity to {version: t_two.vault.version, salt: t_two.vault.salt, iterations: t_two.vault.iterations, check: t_two.vault.check, entries: t_entries}
    expect PassManager.vault_shape(t_no_integrity).ok to be no
    expect PassManager.vault_shape(t_no_integrity).kind to be "integrity"
end
test "entry name bounds accept the maximum and reject one over"
    import PassManager
    set t_vault to PassManager.new_vault_with_salt("master", "00112233445566778899aabbccddeeff", 10000)
    set t_max to text.pad("n", 1024, "n")
    set t_added to PassManager.vault_add(t_vault, "master", {name: t_max, username: "u", password: "p", notes: ""})
    expect t_added.ok to be yes
    expect length(PassManager.vault_list(t_added.vault, "master").entries[0].name) to be 1024
    set t_over to text.pad("n", 1025, "n")
    set t_too_long to PassManager.vault_add(t_vault, "master", {name: t_over, username: "u", password: "p", notes: ""})
    expect t_too_long.ok to be no
    expect contains(t_too_long.error, "too long") to be yes
    expect PassManager.vault_add(t_vault, "master", {name: "   ", username: "u", password: "p", notes: ""}).ok to be no
    set t_control to "bad" + bytes.text([10]) + "name"
    set t_bad_control to PassManager.vault_add(t_vault, "master", {name: t_control, username: "u", password: "p", notes: ""})
    expect t_bad_control.ok to be no
    expect contains(t_bad_control.error, "control") to be yes
    set t_search to PassManager.vault_search(t_added.vault, "master", text.pad("x", 4096, "x"))
    expect t_search.ok to be yes
    expect t_search.count to be 0
    expect PassManager.vault_search(t_added.vault, "master", text.pad("x", 4097, "x")).ok to be no
end
test "url entries survive atomic save backup recovery bom and reload"
    import PassManager
    set t_tmp to ".pm_" + text.replace(uuid.generate(), "-", "") + "_"
    set t_path to "tests/" + t_tmp + "s3x_persist.json"
    set t_backup to t_path + ".bak"
    set t_lock to t_path + ".lock"
    set t_prefix to t_tmp + "s3x_persist.json.tmp."
    for each t_file in [t_path, t_backup, t_lock]
        if files.exists(t_file) then
            files.delete(t_file)
        end
    end
    set t_vault to PassManager.new_vault_with_salt("master", "00112233445566778899aabbccddeeff", 10000)
    set t_vault to PassManager.vault_add(t_vault, "master", {name: "alpha", username: "a", password: "one", notes: "", url: "https://alpha.example"}).vault
    expect PassManager.save_vault(t_vault, t_path).ok to be yes
    set t_second to PassManager.vault_add(t_vault, "master", {name: "beta", username: "b", password: "two", notes: "", url: "https://beta.example"})
    expect PassManager.save_vault_with_backup(t_second.vault, t_path).ok to be yes
    set t_primary to PassManager.load_vault(t_path)
    expect t_primary.ok to be yes
    expect PassManager.vault_get(t_primary.vault, "master", "beta").entry.url to be "https://beta.example"
    set t_old to PassManager.load_vault(t_backup)
    expect t_old.ok to be yes
    expect PassManager.vault_get(t_old.vault, "master", "alpha").entry.url to be "https://alpha.example"
    set t_text to files.read(t_path)
    files.write(t_path, bytes.text([239, 187, 191]) + t_text)
    set t_bom to PassManager.load_vault(t_path)
    expect t_bom.ok to be yes
    expect PassManager.vault_get(t_bom.vault, "master", "beta").entry.url to be "https://beta.example"
    files.write(t_path, "{broken")
    set t_unauth to PassManager.load_vault_with_recovery(t_path)
    expect t_unauth.ok to be no
    expect t_unauth.quarantine to be ""
    set t_recovered to PassManager.load_vault_with_recovery_auth(t_path, "master")
    expect t_recovered.ok to be yes
    expect t_recovered.recovered to be yes
    expect PassManager.vault_get(t_recovered.vault, "master", "alpha").entry.url to be "https://alpha.example"
    set t_names to path.list("tests")
    set t_leftovers to 0
    for each t_name in t_names
        if starts_with(t_name, t_prefix) then
            set t_leftovers to t_leftovers + 1
        end
    end
    expect t_leftovers to be 0
    if files.exists(t_path) then
        files.delete(t_path)
    end
    if files.exists(t_backup) then
        files.delete(t_backup)
    end
    if files.exists(t_recovered.quarantine) then
        files.delete(t_recovered.quarantine)
    end
end
test "list search and update json never expose the stored password"
    import PassManager
    set t_tmp to ".pm_" + text.replace(uuid.generate(), "-", "") + "_"
    set t_path to "tests/" + t_tmp + "s3x_redact.json"
    for each t_file in [t_path, t_path + ".bak", t_path + ".lock"]
        if files.exists(t_file) then
            files.delete(t_file)
        end
    end
    expect PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "--iterations", "10000", "init"], 1800000091).ok to be yes
    expect PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "--secret-file", "tests/fixtures/pw/topsecret.txt", "add", "github", "alice", "--notes", "private"], 1800000092).ok to be yes
    set t_list to json.parse(PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "--json", "list"], 1800000093).output)
    expect t_list[0].name to be "github"
    expect t_list[0].username to be "alice"
    expect "password" is in keys(t_list[0]) to be no
    expect "notes" is in keys(t_list[0]) to be no
    set t_search to json.parse(PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "--json", "search", "alice"], 1800000094).output)
    expect "password" is in keys(t_search[0]) to be no
    set t_update to json.parse(PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "--json", "--url", "https://x", "update", "github"], 1800000095).output)
    expect t_update.url to be "https://x"
    expect "password" is in keys(t_update) to be no
    for each t_file in [t_path, t_path + ".bak", t_path + ".lock"]
        if files.exists(t_file) then
            files.delete(t_file)
        end
    end
end
test "labels reject zero width and bidi format characters"
    import PassManager
    set t_vault to PassManager.new_vault_with_salt("master", "00112233445566778899aabbccddeeff", 10000)
    set t_zwj to "gi" + bytes.text([226, 128, 141]) + "thub"
    expect PassManager.vault_add(t_vault, "master", {name: t_zwj, password: "x"}).ok to be no
    set t_zwnj to "gi" + bytes.text([226, 128, 140]) + "thub"
    expect PassManager.vault_add(t_vault, "master", {name: t_zwnj, password: "x"}).ok to be no
    set t_word_joiner to "gi" + bytes.text([226, 129, 160]) + "thub"
    expect PassManager.vault_add(t_vault, "master", {name: t_word_joiner, password: "x"}).ok to be no
    set t_soft_hyphen to "gi" + bytes.text([194, 173]) + "thub"
    expect PassManager.vault_add(t_vault, "master", {name: t_soft_hyphen, password: "x"}).ok to be no
end
test "new vault rejects invalid parameters instead of building an unusable vault"
    import PassManager
    expect is_record(PassManager.new_vault_with_salt("master", "nothex", 10000)) to be no
    expect is_record(PassManager.new_vault_with_salt("", "00112233445566778899aabbccddeeff", 10000)) to be no
    expect is_record(PassManager.new_vault_with_salt(3, "00112233445566778899aabbccddeeff", 10000)) to be no
    expect is_record(PassManager.new_vault_with_salt("master", "00112233445566778899aabbccddeeff", 0)) to be no
    expect is_record(PassManager.new_vault_with_salt("master", "00112233445566778899aabbccddeeff", 4)) to be no
    expect is_record(PassManager.new_vault_with_salt("master", "00112233445566778899aabbccddeeff", 20001)) to be no
    expect is_record(PassManager.new_vault_with_salt("master", "00112233445566778899aabbccddeeff", 10000)) to be yes
end
test "lock inspection rejects a directory path without blocking"
    import PassManager
    set t_read to PassManager.read_lock("tests")
    expect t_read.ok to be no
    expect contains(t_read.message, "directory") to be yes
    set t_status to PassManager.lock_status("tests", PassManager.default_process_root())
    expect t_status.stale to be yes
end
test "backup dry-run rejects alias destination and restore dry-run rejects alias source"
    import PassManager
    set t_tmp to ".pm_" + text.replace(uuid.generate(), "-", "") + "_"
    set t_path to "tests/" + t_tmp + "s3x_alias.json"
    set t_alias to "tests/../tests/" + t_tmp + "s3x_alias.json"
    set t_backup to t_path + ".bak"
    for each t_file in [t_path, t_backup, t_path + ".lock"]
        if files.exists(t_file) then
            files.delete(t_file)
        end
    end
    expect PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "--iterations", "10000", "init"], 1800000200).ok to be yes
    set t_backup_dry to PassManager.run_command(t_path, ["backup", t_alias, "--dry-run"], 1800000201)
    expect t_backup_dry.ok to be no
    expect contains(t_backup_dry.message, "same path") to be yes
    set t_backup_real to PassManager.run_command(t_path, ["backup", t_alias], 1800000201)
    expect t_backup_real.ok to be no
    expect contains(t_backup_real.message, "same path") to be yes
    expect PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "--secret-file", "tests/fixtures/pw/p.txt", "add", "a", "u"], 1800000202).ok to be yes
    set t_restore_dry to PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "restore", t_alias, "--force", "--dry-run"], 1800000203)
    expect t_restore_dry.ok to be no
    expect contains(t_restore_dry.message, "same") to be yes
    set t_restore_real to PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "restore", t_alias, "--force"], 1800000203)
    expect t_restore_real.ok to be no
    expect contains(t_restore_real.message, "same") to be yes
    for each t_file in [t_path, t_backup, t_path + ".lock"]
        if files.exists(t_file) then
            files.delete(t_file)
        end
    end
end
test "locked mutation releases lock and persists entry"
    import PassManager
    set t_tmp to ".pm_" + text.replace(uuid.generate(), "-", "") + "_"
    set t_path to "tests/" + t_tmp + "s3x_lockmut.json"
    set t_backup to t_path + ".bak"
    set t_lock to t_path + ".lock"
    for each t_file in [t_path, t_backup, t_lock]
        if files.exists(t_file) then
            files.delete(t_file)
        end
    end
    expect PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "--iterations", "10000", "init"], 1800000300).ok to be yes
    set t_result to PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "--secret-file", "tests/fixtures/pw/one.txt", "add", "alpha", "a"], 1800000301)
    expect t_result.ok to be yes
    expect files.exists(t_lock) to be no
    set t_loaded to PassManager.load_vault(t_path)
    expect PassManager.vault_get(t_loaded.vault, "master", "alpha").ok to be yes
    for each t_file in [t_path, t_backup, t_lock]
        if files.exists(t_file) then
            files.delete(t_file)
        end
    end
end
test "run_command_locked detects a stolen lock session after save"
    import PassManager
    set t_tmp to ".pm_" + text.replace(uuid.generate(), "-", "") + "_"
    set t_path to "tests/" + t_tmp + "s3x_stolen2.json"
    set t_backup to t_path + ".bak"
    set t_lock to t_path + ".lock"
    for each t_file in [t_path, t_backup, t_lock]
        if files.exists(t_file) then
            files.delete(t_file)
        end
    end
    expect PassManager.run_command(t_path, ["--password-file", "tests/fixtures/pw/master.txt", "--iterations", "10000", "init"], 1800000400).ok to be yes
    set t_pid to PassManager.current_pid()
    expect PassManager.acquire_lock(t_lock, t_pid, "session-a", PassManager.default_process_root()).ok to be yes
    files.write(t_lock, json.stringify({pid: t_pid, session: "session-b", epoch: time.now().seconds, app: "pass_manager", version: "0.3.0"}))
    set t_options to {file: t_path, password: "master", password_file: nothing, new_password: nothing, new_password_file: nothing, json: no, quiet: no, lock: yes, dry_run: no, force: no, literal: no, iterations: nothing, seed: nothing, length: nothing, notes: nothing, username: nothing, secret: "1", url: nothing, lowercase: yes, uppercase: yes, digits: yes, symbols: yes, ambiguous: yes, lock_session: "session-a"}
    set t_before to files.read(t_path)
    set t_result to PassManager.run_command_locked(t_path, ["add", "alpha", "a"], 1800000401, t_options)
    expect t_result.ok to be no
    expect contains(t_result.message, "lock was lost") to be yes
    expect t_result.changed to be no
    expect files.read(t_path) to be t_before
    expect PassManager.release_lock(t_lock, t_pid).ok to be yes
    for each t_file in [t_path, t_backup, t_lock]
        if files.exists(t_file) then
            files.delete(t_file)
        end
    end
end

test "review fixes reject oversized escaped import seals"
    import PassManager
    set t_vault to PassManager.new_vault_with_salt("master", "00112233445566778899aabbccddeeff", 10000)
    set t_slash to bytes.text([92])
    set t_huge to text.pad("", 65536, t_slash)
    set t_huge_entry to {name: "huge", username: t_huge, password: t_huge, notes: t_huge}
    set t_import to PassManager.vault_import(t_vault, "master", [t_huge_entry], yes)
    expect t_import.ok to be no
    expect contains(t_import.error, "too large") to be yes
end
