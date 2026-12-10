test "object ids are deterministic and blobs are content addressed"
    import AppGit
    set root to "tests/.app_git_objects"
    AppGit.remove_repo(root)
    set opened to AppGit.init(root)
    expect opened.ok to be yes
    expect opened.created to be yes
    set repo to opened.repo
    set first to AppGit.write_blob(repo, "hello\n")
    expect first.ok to be yes
    expect first.size to be 6
    expect first.created to be yes
    set second to AppGit.write_blob(repo, "hello\n")
    expect second.ok to be yes
    expect second.id to be first.id
    expect second.created to be no
    set other to AppGit.write_blob(repo, "hello")
    expect other.id is not first.id to be yes
    expect AppGit.read_blob(repo, first.id).content to be "hello\n"
    expect AppGit.content_hash("hello\n") to be hash_sha256("hello\n")
    expect AppGit.object_exists(repo, first.id) to be yes
    expect AppGit.object_exists(repo, other.id) to be yes
    expect AppGit.object_exists(repo, "missing") to be no
    set stats to AppGit.object_stats(repo)
    expect stats.ok to be yes
    expect stats.total to be 2
    expect stats.blobs to be 2
    expect stats.trees to be 0
    expect stats.commits to be 0
    AppGit.remove_repo(root)
end

test "object sizes are measured in UTF-8 bytes"
    import AppGit
    set root to "tests/.app_git_size"
    AppGit.remove_repo(root)
    set repo to AppGit.init(root).repo
    set written to AppGit.write_blob(repo, "héllo")
    expect written.size to be 6
    set read to AppGit.read_object(repo, written.id)
    expect read.ok to be yes
    expect read.obj.type to be "blob"
    expect AppGit.object_size(read.obj) to be 6
    expect AppGit.object_type(read.obj) to be "blob"
    AppGit.remove_repo(root)
end

test "tree entries are normalized sorted and validated"
    import AppGit
    set root to "tests/.app_git_tree"
    AppGit.remove_repo(root)
    set repo to AppGit.init(root).repo
    set blob_a to AppGit.write_blob(repo, "A").id
    set blob_b to AppGit.write_blob(repo, "B").id
    set tree to AppGit.write_tree(repo, [{mode: "100644", name: "b.txt", id: blob_b}, {mode: "100755", name: "a.txt", id: blob_a}])
    expect tree.ok to be yes
    set read to AppGit.read_tree(repo, tree.id)
    expect read.ok to be yes
    expect length(read.entries) to be 2
    expect read.entries[0].name to be "a.txt"
    expect read.entries[0].mode to be "100755"
    expect read.entries[1].name to be "b.txt"
    set duplicate to AppGit.write_tree(repo, [{name: "x", id: blob_a}, {name: "x", id: blob_b}])
    expect duplicate.ok to be no
    expect contains(duplicate.message, "duplicate") to be yes
    set bad_mode to AppGit.write_tree(repo, [{mode: "wat", name: "x", id: blob_a}])
    expect bad_mode.ok to be no
    set bad_name to AppGit.write_tree(repo, [{mode: "100644", name: "a/b", id: blob_a}])
    expect bad_name.ok to be no
    set bad_blob to AppGit.write_object(repo, {type: "blob", content: 5})
    expect bad_blob.ok to be no
    set bad_type to AppGit.write_object(repo, {type: "wat"})
    expect bad_type.ok to be no
    AppGit.remove_repo(root)
end

test "nested trees are built from paths and flattened back"
    import AppGit
    set root to "tests/.app_git_nested"
    AppGit.remove_repo(root)
    set repo to AppGit.init(root).repo
    set files to [{path: "a.txt", content: "A"}, {path: "dir/b.txt", content: "B"}, {path: "dir/deep/c.txt", content: "C"}]
    set built to AppGit.write_tree_from_files(repo, files)
    expect built.ok to be yes
    expect length(built.blobs) to be 3
    set flat to AppGit.flatten_tree(repo, built.id)
    expect flat.ok to be yes
    expect length(flat.entries) to be 3
    expect flat.entries[0].path to be "a.txt"
    expect flat.entries[1].path to be "dir/b.txt"
    expect flat.entries[2].path to be "dir/deep/c.txt"
    expect flat.entries[2].type to be "blob"
    expect AppGit.read_blob(repo, flat.entries[2].id).content to be "C"
    set root_tree to AppGit.read_tree(repo, built.id)
    expect root_tree.entries[0].name to be "a.txt"
    expect root_tree.entries[1].name to be "dir"
    expect root_tree.entries[1].mode to be "40000"
    set bad_path to AppGit.write_tree_from_paths(repo, [{path: "../evil", id: flat.entries[0].id, mode: "100644"}])
    expect bad_path.ok to be no
    set duplicate to AppGit.write_tree_from_files(repo, [{path: "same.txt", content: "one"}, {path: "same.txt", content: "two"}])
    expect duplicate.ok to be no
    AppGit.remove_repo(root)
end

test "commits keep their tree parents author and message"
    import AppGit
    set root to "tests/.app_git_commit"
    AppGit.remove_repo(root)
    set repo to AppGit.init(root).repo
    set tree_one to AppGit.write_tree_from_files(repo, [{path: "file.txt", content: "one"}]).id
    set commit_one to AppGit.write_commit(repo, tree_one, [], "Ada <ada@example.test>", "first commit", 1000)
    expect commit_one.ok to be yes
    set tree_two to AppGit.write_tree_from_files(repo, [{path: "file.txt", content: "two"}]).id
    set commit_two to AppGit.write_commit(repo, tree_two, [commit_one.id], "Grace <grace@example.test>", "second commit", 2000)
    expect commit_two.ok to be yes
    set read to AppGit.read_commit(repo, commit_two.id)
    expect read.ok to be yes
    expect read.commit.tree to be tree_two
    expect read.commit.parents to be [commit_one.id]
    expect read.commit.author.name to be "Grace"
    expect read.commit.author.email to be "grace@example.test"
    expect read.commit.author.time to be 2000
    expect read.commit.message to be "second commit"
    set history to AppGit.history(repo, commit_two.id)
    expect history.ok to be yes
    expect length(history.commits) to be 2
    expect history.commits[0].id to be commit_two.id
    expect history.commits[1].id to be commit_one.id
    expect history.commits[1].message to be "first commit"
    set updated to AppGit.update_head(repo, commit_two.id)
    expect updated.ok to be yes
    expect AppGit.head_commit(repo).id to be commit_two.id
    expect AppGit.resolve_ref(repo, "main").id to be commit_two.id
    set missing_parent to AppGit.write_commit(repo, tree_two, ["not-an-object"], "Ada", "bad", 3000)
    expect missing_parent.ok to be no
    AppGit.remove_repo(root)
end

test "refs can be created moved listed and deleted"
    import AppGit
    set root to "tests/.app_git_refs"
    AppGit.remove_repo(root)
    set repo to AppGit.init(root).repo
    set tree_one to AppGit.write_tree_from_files(repo, [{path: "a.txt", content: "A"}]).id
    set commit_one to AppGit.write_commit(repo, tree_one, [], "Ada", "one", 10).id
    set tree_two to AppGit.write_tree_from_files(repo, [{path: "a.txt", content: "B"}]).id
    set commit_two to AppGit.write_commit(repo, tree_two, [commit_one], "Ada", "two", 20).id
    set saved to AppGit.ref_set(repo, "refs/heads/main", commit_one)
    expect saved.ok to be yes
    expect AppGit.resolve_ref(repo, "main").id to be commit_one
    expect AppGit.resolve_ref(repo, "refs/heads/main").id to be commit_one
    expect AppGit.ref_get(repo, "refs/heads/main").id to be commit_one
    set moved to AppGit.ref_set(repo, "refs/heads/main", commit_two)
    expect moved.ok to be yes
    expect AppGit.resolve_ref(repo, "main").id to be commit_two
    set feature to AppGit.ref_set(repo, "refs/heads/feature", commit_one)
    expect feature.ok to be yes
    set listed to AppGit.list_refs(repo)
    expect listed.ok to be yes
    expect length(listed.refs) to be 2
    expect listed.refs[0].name to be "refs/heads/feature"
    expect listed.refs[1].name to be "refs/heads/main"
    set removed to AppGit.ref_delete(repo, "refs/heads/feature")
    expect removed.ok to be yes
    expect removed.found to be yes
    expect AppGit.ref_get(repo, "refs/heads/feature").id to be nothing
    set detached to AppGit.set_head(repo, commit_one)
    expect detached.ok to be yes
    expect AppGit.head_ref(repo) to be commit_one
    expect AppGit.head_commit(repo).id to be commit_one
    set attached to AppGit.set_head(repo, "refs/heads/main")
    expect attached.ok to be yes
    set moved_head to AppGit.update_head(repo, commit_one)
    expect moved_head.ok to be yes
    expect AppGit.resolve_ref(repo, "main").id to be commit_one
    AppGit.remove_repo(root)
end

test "a tampered object database is rejected"
    import AppGit
    set root to "tests/.app_git_tamper"
    AppGit.remove_repo(root)
    set repo to AppGit.init(root).repo
    set written to AppGit.write_blob(repo, "hello")
    set original to files.read(repo.objects_path)
    set tampered to replace(original, "\"hello\"", "\"evil\"")
    files.write(repo.objects_path, tampered)
    set read to AppGit.read_object(repo, written.id)
    expect read.ok to be no
    expect contains(read.message, "id does not match") to be yes
    AppGit.remove_repo(root)
end

test "init is idempotent and open_repo detects missing repositories"
    import AppGit
    set root to "tests/.app_git_lifecycle"
    AppGit.remove_repo(root)
    expect AppGit.repo_exists(root) to be no
    expect AppGit.open_repo(root).ok to be no
    set first to AppGit.init(root)
    expect first.ok to be yes
    expect first.created to be yes
    expect AppGit.repo_exists(root) to be yes
    set second to AppGit.init(root)
    expect second.ok to be yes
    expect second.created to be no
    expect AppGit.open_repo(root).ok to be yes
    expect files.exists(AppGit.store_paths(root).head_path) to be yes
    AppGit.remove_repo(root)
    expect AppGit.repo_exists(root) to be no
end

test "commit from the work tree records a clean working state"
    import AppGit
    set root to "tests/fixtures/work"
    AppGit.remove_repo(root)
    if files.exists("tests/fixtures/work/a.txt") then
        files.delete("tests/fixtures/work/a.txt")
    end
    if files.exists("tests/fixtures/work/nested/b.txt") then
        files.delete("tests/fixtures/work/nested/b.txt")
    end
    set opened to AppGit.init(root)
    expect opened.ok to be yes
    set repo to opened.repo
    files.write("tests/fixtures/work/a.txt", "first\n")
    files.write("tests/fixtures/work/nested/b.txt", "nested\n")
    set first to AppGit.commit(repo, "first work commit", "Ada <ada@example.test>", 1000)
    expect first.ok to be yes
    expect length(first.files) to be 2
    expect AppGit.head_commit(repo).id to be first.id
    set clean to AppGit.status(repo)
    expect clean.ok to be yes
    expect clean.clean to be yes
    expect length(clean.changed) to be 0
    expect length(clean.untracked) to be 0
    expect length(clean.missing) to be 0
    files.write("tests/fixtures/work/a.txt", "second\n")
    set dirty to AppGit.status(repo)
    expect dirty.clean to be no
    expect dirty.changed to be ["a.txt"]
    files.write("tests/fixtures/work/new.txt", "new\n")
    set untracked to AppGit.status(repo)
    expect untracked.untracked to be ["new.txt"]
    if files.exists("tests/fixtures/work/new.txt") then
        files.delete("tests/fixtures/work/new.txt")
    end
    set second to AppGit.commit(repo, "second work commit", "Ada <ada@example.test>", 2000)
    expect second.ok to be yes
    expect length(second.commit.parents) to be 1
    expect second.commit.parents[0] to be first.id
    set history to AppGit.history(repo, nothing)
    expect length(history.commits) to be 2
    expect history.commits[0].message to be "second work commit"
    if files.exists("tests/fixtures/work/a.txt") then
        files.delete("tests/fixtures/work/a.txt")
    end
    if files.exists("tests/fixtures/work/nested/b.txt") then
        files.delete("tests/fixtures/work/nested/b.txt")
    end
    AppGit.remove_repo(root)
end

test "checkout writes a commit to an existing directory and restores it"
    import AppGit
    set root to "tests/fixtures/work"
    AppGit.remove_repo(root)
    if files.exists("tests/fixtures/work/a.txt") then
        files.delete("tests/fixtures/work/a.txt")
    end
    if files.exists("tests/fixtures/work/nested/b.txt") then
        files.delete("tests/fixtures/work/nested/b.txt")
    end
    if files.exists("tests/fixtures/checkout/a.txt") then
        files.delete("tests/fixtures/checkout/a.txt")
    end
    if files.exists("tests/fixtures/checkout/nested/b.txt") then
        files.delete("tests/fixtures/checkout/nested/b.txt")
    end
    set repo to AppGit.init(root).repo
    files.write("tests/fixtures/work/a.txt", "version one\n")
    files.write("tests/fixtures/work/nested/b.txt", "nested one\n")
    set committed to AppGit.commit(repo, "checkout source", "Ada <ada@example.test>", 1000)
    expect committed.ok to be yes
    set checked to AppGit.checkout(repo, committed.id, "tests/fixtures/checkout")
    expect checked.ok to be yes
    expect checked.files to be 2
    expect checked.target to be "tests/fixtures/checkout"
    expect files.read("tests/fixtures/checkout/a.txt") to be "version one\n"
    expect files.read("tests/fixtures/checkout/nested/b.txt") to be "nested one\n"
    files.write("tests/fixtures/work/a.txt", "changed\n")
    set dirty to AppGit.status(repo)
    expect dirty.changed to be ["a.txt"]
    set restored to AppGit.checkout(repo, committed.id, nothing)
    expect restored.ok to be yes
    expect files.read("tests/fixtures/work/a.txt") to be "version one\n"
    expect AppGit.status(repo).clean to be yes
    set missing_target to AppGit.checkout(repo, committed.id, "tests/fixtures/no-such-directory")
    expect missing_target.ok to be no
    expect contains(missing_target.message, "does not exist") to be yes
    if files.exists("tests/fixtures/work/a.txt") then
        files.delete("tests/fixtures/work/a.txt")
    end
    if files.exists("tests/fixtures/work/nested/b.txt") then
        files.delete("tests/fixtures/work/nested/b.txt")
    end
    if files.exists("tests/fixtures/checkout/a.txt") then
        files.delete("tests/fixtures/checkout/a.txt")
    end
    if files.exists("tests/fixtures/checkout/nested/b.txt") then
        files.delete("tests/fixtures/checkout/nested/b.txt")
    end
    AppGit.remove_repo(root)
end

test "CLI object commands hash read build trees and create commits"
    import AppGit
    set root to "tests/.app_git_cli_objects"
    AppGit.remove_repo(root)
    if files.exists("tests/.app_git_cli_input.txt") then
        files.delete("tests/.app_git_cli_input.txt")
    end
    expect AppGit.run_command(root, ["init"]).ok to be yes
    files.write("tests/.app_git_cli_input.txt", "cli body\n")
    set hashed to AppGit.run_command(root, ["hash-object", "-w", "tests/.app_git_cli_input.txt"])
    expect hashed.ok to be yes
    expect length(hashed.output) to be 64
    expect AppGit.run_command(root, ["cat-file", "-t", hashed.output]).output to be "blob"
    expect AppGit.run_command(root, ["cat-file", "-s", hashed.output]).output to be "9"
    expect AppGit.run_command(root, ["cat-file", "-p", hashed.output]).output to be "cli body\n"
    set text_hash to AppGit.run_command(root, ["hash-object", "-w", "--text", "text body"])
    expect text_hash.ok to be yes
    expect AppGit.run_command(root, ["cat-file", text_hash.output]).output to be "text body"
    set tree to AppGit.run_command(root, ["write-tree", "--entry", "100644", "input.txt", hashed.output])
    expect tree.ok to be yes
    set listing to AppGit.run_command(root, ["ls-tree", tree.output])
    expect listing.ok to be yes
    expect contains(listing.output, "100644 blob " + hashed.output) to be yes
    expect contains(listing.output, "input.txt") to be yes
    set recursive to AppGit.run_command(root, ["ls-tree", "-r", tree.output])
    expect recursive.output to be listing.output
    set commit to AppGit.run_command(root, ["commit-tree", tree.output, "-m", "cli commit", "--author", "Ada <ada@example.test>", "--time", "1234"])
    expect commit.ok to be yes
    expect length(commit.output) to be 64
    expect AppGit.run_command(root, ["cat-file", "-t", commit.output]).output to be "commit"
    expect contains(AppGit.run_command(root, ["cat-file", "-p", commit.output]).output, "cli commit") to be yes
    expect contains(AppGit.run_command(root, ["cat-file", "-p", commit.output]).output, "Ada <ada@example.test>") to be yes
    set refs to AppGit.run_command(root, ["refs"])
    expect refs.ok to be yes
    AppGit.remove_repo(root)
    if files.exists("tests/.app_git_cli_input.txt") then
        files.delete("tests/.app_git_cli_input.txt")
    end
end

test "CLI work tree commands commit log branch checkout and status"
    import AppGit
    set root to "tests/fixtures/work"
    AppGit.remove_repo(root)
    if files.exists("tests/fixtures/work/cli.txt") then
        files.delete("tests/fixtures/work/cli.txt")
    end
    if files.exists("tests/fixtures/checkout/cli.txt") then
        files.delete("tests/fixtures/checkout/cli.txt")
    end
    expect AppGit.run_command(root, ["init"]).ok to be yes
    files.write("tests/fixtures/work/cli.txt", "cli one\n")
    set first to AppGit.run_command(root, ["commit", "-m", "cli first", "--author", "Ada <ada@example.test>", "--time", "100"])
    expect first.ok to be yes
    expect contains(first.output, "cli first") to be yes
    expect AppGit.run_command(root, ["status"]).output to be "nothing to commit, working tree clean"
    set branch to AppGit.run_command(root, ["branch", "feature"])
    expect branch.ok to be yes
    set branches to AppGit.run_command(root, ["branch"])
    expect contains(branches.output, "* main") to be yes
    expect contains(branches.output, "  feature") to be yes
    set resolved to AppGit.run_command(root, ["rev-parse", "HEAD"])
    expect resolved.ok to be yes
    expect length(resolved.output) to be 64
    set commit_id to resolved.output
    set history to AppGit.run_command(root, ["log"])
    expect history.ok to be yes
    expect contains(history.output, "cli first") to be yes
    set checked to AppGit.run_command(root, ["checkout", commit_id, "--target", "tests/fixtures/checkout"])
    expect checked.ok to be yes
    expect files.read("tests/fixtures/checkout/cli.txt") to be "cli one\n"
    set refs to AppGit.run_command(root, ["refs"])
    expect refs.ok to be yes
    expect contains(refs.output, "HEAD") to be yes
    expect contains(refs.output, "refs/heads/main") to be yes
    expect contains(refs.output, "refs/heads/feature") to be yes
    if files.exists("tests/fixtures/work/cli.txt") then
        files.delete("tests/fixtures/work/cli.txt")
    end
    if files.exists("tests/fixtures/checkout/cli.txt") then
        files.delete("tests/fixtures/checkout/cli.txt")
    end
    AppGit.remove_repo(root)
end

test "CLI reports invalid commands arguments and missing objects"
    import AppGit
    set root to "tests/.app_git_cli_errors"
    AppGit.remove_repo(root)
    expect AppGit.run_command(root, []).ok to be no
    expect AppGit.run_command(root, ["hash-object"]).ok to be no
    expect AppGit.run_command(root, ["init"]).ok to be yes
    expect AppGit.run_command(root, ["wat"]).ok to be no
    expect AppGit.run_command(root, ["cat-file", "missing"]).ok to be no
    expect AppGit.run_command(root, ["cat-file", "-t"]).ok to be no
    expect AppGit.run_command(root, ["write-tree", "100644", "only-name"]).ok to be no
    expect AppGit.run_command(root, ["commit-tree"]).ok to be no
    expect AppGit.run_command(root, ["commit"]).ok to be no
    expect AppGit.run_command(root, ["checkout"]).ok to be no
    expect AppGit.run_command(root, ["rev-parse", "nope"]).ok to be no
    expect AppGit.run_command(root, ["hash-object", "--text"]).ok to be no
    expect AppGit.run_command(root, ["hash-object", "--bad"]).ok to be no
    expect AppGit.run_command(root, ["commit-tree", "abc", "-m", "x", "--time", "nope"]).ok to be no
    expect contains(AppGit.run_command(root, ["wat"]).message, "Unknown command") to be yes
    AppGit.remove_repo(root)
end

test "CLI stats and fsck report healthy repositories and detect corruption"
    import AppGit
    set root to "tests/.app_git_fsck"
    AppGit.remove_repo(root)
    expect AppGit.run_command(root, ["init"]).ok to be yes
    expect AppGit.run_command(root, ["hash-object", "-w", "--text", "hello"]).ok to be yes
    set stats to AppGit.run_command(root, ["stats"])
    expect stats.ok to be yes
    expect contains(stats.output, "objects: 1") to be yes
    expect contains(stats.output, "blobs: 1") to be yes
    expect contains(stats.output, "trees: 0") to be yes
    expect contains(stats.output, "commits: 0") to be yes
    set fsck to AppGit.run_command(root, ["fsck"])
    expect fsck.ok to be yes
    expect contains(fsck.output, "ok 1 objects verified") to be yes

    set repo to AppGit.open_repo(root).repo
    set original to files.read(repo.objects_path)
    set tampered to replace(original, "\"hello\"", "\"evil\"")
    files.write(repo.objects_path, tampered)
    set bad to AppGit.run_command(root, ["fsck"])
    expect bad.ok to be no
    expect contains(bad.message, "integrity") to be yes
    AppGit.remove_repo(root)
end

test "CLI fsck detects missing ref targets and malformed metadata"
    import AppGit
    set root to "tests/.app_git_fsck_refs"
    AppGit.remove_repo(root)
    set repo to AppGit.init(root).repo
    files.write(repo.refs_path, "[{\"name\":\"refs/heads/main\",\"id\":\"deadbeef\"}]")
    set result to AppGit.run_command(root, ["fsck"])
    expect result.ok to be no
    expect contains(result.message, "missing object") to be yes

    files.write(repo.refs_path, "not json")
    set bad_refs to AppGit.run_command(root, ["fsck"])
    expect bad_refs.ok to be no
    expect contains(bad_refs.message, "not valid JSON") to be yes

    files.write(repo.refs_path, "[]")
    files.write(repo.index_path, "{")
    set bad_index to AppGit.run_command(root, ["fsck"])
    expect bad_index.ok to be no
    expect contains(bad_index.message, "Index") to be yes
    AppGit.remove_repo(root)
end

test "CLI rejects extra and invalid arguments for critical commands"
    import AppGit
    set root to "tests/.app_git_cli_edge"
    AppGit.remove_repo(root)
    expect AppGit.run_command(root, ["init"]).ok to be yes
    expect AppGit.run_command(root, ["hash-object", "-w", "--text", "a", "b"]).ok to be no
    expect AppGit.run_command(root, ["hash-object", "--text"]).ok to be no
    expect AppGit.run_command(root, ["ls-tree"]).ok to be no
    expect AppGit.run_command(root, ["ls-tree", "-x", "nope"]).ok to be no
    expect AppGit.run_command(root, ["commit-tree", "treeid"]).ok to be no
    expect AppGit.run_command(root, ["commit", "--author"]).ok to be no
    expect AppGit.run_command(root, ["branch", "one"]).ok to be no
    expect AppGit.run_command(root, ["rev-parse"]).ok to be no
    expect AppGit.run_command(root, ["checkout", "a", "b", "c"]).ok to be no
    AppGit.remove_repo(root)
end

test "checkout and commit handle missing targets and empty repos safely"
    import AppGit
    set root to "tests/fixtures/work"
    AppGit.remove_repo(root)
    if files.exists("tests/fixtures/work/a.txt") then
        files.delete("tests/fixtures/work/a.txt")
    end
    if files.exists("tests/fixtures/work/nested/b.txt") then
        files.delete("tests/fixtures/work/nested/b.txt")
    end
    set repo to AppGit.init(root).repo
    set status to AppGit.status(repo)
    expect status.ok to be yes
    expect status.clean to be yes
    expect status.head to be nothing

    set log_empty to AppGit.run_command(root, ["log"])
    expect log_empty.ok to be yes
    expect log_empty.output to be "No commits."

    set bad_checkout to AppGit.checkout(repo, "missing", root)
    expect bad_checkout.ok to be no

    set detached to AppGit.set_head(repo, "deadbeefdeadbeefdeadbeefdeadbeef")
    expect detached.ok to be yes
    set bad_head to AppGit.head_commit(repo)
    expect bad_head.ok to be yes
    expect bad_head.id to be nothing
    AppGit.remove_repo(root)
end

test "mutating CLI commands refuse when repository lock exists"
    import AppGit
    set root to "tests/.app_git_lock"
    AppGit.remove_repo(root)
    expect AppGit.run_command(root, ["init"]).ok to be yes
    set repo to AppGit.open_repo(root).repo
    files.write(repo.lock_path, "locked")
    set blocked to AppGit.run_command(root, ["hash-object", "-w", "--text", "x"])
    expect blocked.ok to be no
    expect contains(blocked.message, "locked") to be yes
    files.delete(repo.lock_path)
    set ok to AppGit.run_command(root, ["hash-object", "-w", "--text", "x"])
    expect ok.ok to be yes
    AppGit.remove_repo(root)
end
