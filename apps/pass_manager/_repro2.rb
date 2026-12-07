import PassManager
set t_path to "tests/.pm_repro.json"
set t_backup to t_path + ".bak"
if files.exists(t_path) then
    files.delete(t_path)
end
if files.exists(t_backup) then
    files.delete(t_backup)
end
set _ to PassManager.run_command(t_path, ["--password", "master", "--iterations", "4", "init"], 1800000000)
set _ to PassManager.run_command(t_path, ["--password", "master", "add", "github", "alice", "s3cret"], 1800000001)
set _ to PassManager.run_command(t_path, ["backup"], 1800000002)
set t_record to json.parse(files.read(t_path))
set t_first to text.slice(t_record.check, 0, 1)
set t_replacement to "A"
if t_first is "A" then
    set t_replacement to "B"
end
set t_tampered to t_replacement + text.slice(t_record.check, 1, length(t_record.check) - 1)
set t_unsigned to {version: t_record.version, salt: t_record.salt, iterations: t_record.iterations, check: t_tampered, entries: t_record.entries}
files.write(t_path, json.stringify(t_unsigned))
set t_loaded to PassManager.load_vault(t_path)
say t_loaded.ok
set t_auth to PassManager.vault_auth_status(t_loaded.vault, "master")
say t_auth.ok
say t_auth.kind
say t_auth.error
set t_recovered to PassManager.run_command(t_path, ["--password", "master", "recover"], 1800000005)
say t_recovered.ok
say t_recovered.message
say t_recovered.output
