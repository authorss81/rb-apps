test "smoke test init hash-object and stats commands"
    import AppGit
    set root to "tests/.app_git_dbg1"
    AppGit.remove_repo(root)
    set initialized to AppGit.run_command(root, ["init"])
    expect initialized.ok to be yes
    set hashed to AppGit.run_command(root, ["hash-object", "-w", "--text", "hello"])
    expect hashed.ok to be yes
    expect length(hashed.output) to be 64
    set stats to AppGit.run_command(root, ["stats"])
    expect stats.ok to be yes
    expect contains(stats.output, "objects: 1") to be yes
    AppGit.remove_repo(root)
end
