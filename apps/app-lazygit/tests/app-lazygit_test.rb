// app-lazygit tests: text helpers, the SHA-256 object store, tree and commit
// validation, staging/status transitions, the commit graph, branches,
// interactive rebase, the TUI state machine, and the CLI.
test "app-lazygit: text helpers clamp fit and maps handle edges"
    import app_lazygit_core
    expect app_lazygit_core.text_value(nothing) to be ""
    expect app_lazygit_core.text_value(5) to be "5"
    expect app_lazygit_core.is_not_blank("   ") to be no
    expect app_lazygit_core.is_not_blank("x") to be yes
    expect app_lazygit_core.is_not_blank(7) to be no
    expect app_lazygit_core.first_line("  hello \nworld") to be "hello"
    expect app_lazygit_core.first_line(7) to be ""
    expect app_lazygit_core.after_first_space("commit hi there") to be "hi there"
    expect app_lazygit_core.after_first_space("commit") to be ""
    set h_words to app_lazygit_core.words("  alpha   beta gamma ")
    expect length(h_words) to be 3
    expect h_words[0] to be "alpha"
    expect h_words[2] to be "gamma"
    expect app_lazygit_core.slice_safe("abcdef", 1, 3) to be "bcd"
    expect app_lazygit_core.slice_safe("abcdef", -2, 2) to be "ab"
    expect app_lazygit_core.slice_safe("abcdef", 4, 99) to be "ef"
    expect app_lazygit_core.slice_safe("abcdef", 9, 2) to be ""
    expect app_lazygit_core.clamp(5, 1, 3) to be 3
    expect app_lazygit_core.clamp(-1, 0, 2) to be 0
    expect app_lazygit_core.clamp(1, 0, 2) to be 1
    expect app_lazygit_core.fit("hello", 3) to be "hel"
    expect app_lazygit_core.fit("a", 3) to be "a  "
    expect app_lazygit_core.fit(5, 3) to be "5  "
    expect app_lazygit_core.fit_right("1", 4) to be "   1"
    expect app_lazygit_core.fit_right("abcdef", 3) to be "def"
    expect app_lazygit_core.short_id("abcdef123") to be "abcdef1"
    expect app_lazygit_core.short_id("abc") to be "abc"
    expect app_lazygit_core.short_id(nothing) to be ""
    set h_sorted to app_lazygit_core.sort_ascending(["b", "a", "c"])
    expect h_sorted[0] to be "a"
    expect app_lazygit_core.join_path("", "a.txt") to be "a.txt"
    expect app_lazygit_core.join_path("src/", "a.txt") to be "src/a.txt"
    expect app_lazygit_core.join_path("src", "a.txt") to be "src/a.txt"
    expect app_lazygit_core.is_directory("tests/fixtures/wt1") to be yes
    expect app_lazygit_core.is_directory("tests/fixtures/missing") to be no
    set h_map to []
    set h_map to app_lazygit_core.map_put(h_map, "alpha", "1")
    set h_map to app_lazygit_core.map_put(h_map, "beta", "2")
    set h_map to app_lazygit_core.map_put(h_map, "alpha", "3")
    expect length(h_map) to be 2
    expect app_lazygit_core.map_get(h_map, "alpha") to be "3"
    expect app_lazygit_core.map_get(h_map, "missing") is nothing to be yes
    expect app_lazygit_core.map_has(h_map, "beta") to be yes
    expect app_lazygit_core.map_has(h_map, "missing") to be no
end
test "app-lazygit: identity normalization accepts text and records"
    import app_lazygit_core
    set i_one to app_lazygit_core.normalize_author("Ada <ada@example.test>", 42)
    expect i_one.name to be "Ada"
    expect i_one.email to be "ada@example.test"
    expect i_one.time to be 42
    expect app_lazygit_core.format_identity(i_one) to be "Ada <ada@example.test> 42 +0000"
    set i_plain to app_lazygit_core.normalize_author("Plain Name", 1.9)
    expect i_plain.name to be "Plain Name"
    expect i_plain.time to be 1
    set i_default to app_lazygit_core.normalize_author(nothing, nothing)
    expect i_default.name to be "Redblue"
    expect i_default.email to be "redblue@example.invalid"
    expect i_default.time to be 0
    set i_record to app_lazygit_core.normalize_author({name: "Record", email: "r@example.test", time: 7.8}, 99)
    expect i_record.name to be "Record"
    expect i_record.email to be "r@example.test"
    expect i_record.time to be 7
end
test "app-lazygit: tree entry validation rejects malformed paths and ids"
    import app_lazygit_core
    set v_ok to app_lazygit_core.tree_entry_valid({path: "src/a.txt", mode: "100644", id: "abc"})
    expect v_ok.ok to be yes
    expect app_lazygit_core.tree_entry_valid({path: "", mode: "100644", id: "abc"}).ok to be no
    expect app_lazygit_core.tree_entry_valid({path: "/abs", mode: "100644", id: "abc"}).ok to be no
    expect app_lazygit_core.tree_entry_valid({path: "dir/", mode: "100644", id: "abc"}).ok to be no
    expect app_lazygit_core.tree_entry_valid({path: "a/../b", mode: "100644", id: "abc"}).ok to be no
    expect app_lazygit_core.tree_entry_valid({path: "a", mode: "100644", id: ""}).ok to be no
    expect app_lazygit_core.tree_entry_valid({path: "a", mode: "", id: "abc"}).ok to be no
    expect app_lazygit_core.tree_entry_valid("not a record").ok to be no
    set n_ok to app_lazygit_core.normalize_tree_entry({path: "a", id: "abc"})
    expect n_ok.ok to be yes
    expect n_ok.entry.mode to be "100644"
    set n_exec to app_lazygit_core.normalize_tree_entry({path: "a", mode: "100755", id: "abc"})
    expect n_exec.entry.mode to be "100755"
    set n_bad to app_lazygit_core.normalize_tree_entry({path: "a"})
    expect n_bad.ok to be no
end
test "app-lazygit: blob store is content addressed and deduplicated"
    import app_lazygit_core
    set os_root to "/tmp/app-lazygit-test-os"
    app_lazygit_core.remove_repo(os_root)
    set os_repo to app_lazygit_core.init_repo(os_root).repo
    set os_first to app_lazygit_core.write_blob(os_repo, "alpha\n")
    expect os_first.ok to be yes
    expect os_first.created to be yes
    expect length(os_first.id) to be 64
    expect os_first.size to be 6
    set os_repo to os_first.repo
    set os_again to app_lazygit_core.write_blob(os_repo, "alpha\n")
    expect os_again.created to be no
    expect os_again.id to be os_first.id
    expect app_lazygit_core.object_exists(os_again.repo, os_first.id) to be yes
    set os_read to app_lazygit_core.read_blob(os_again.repo, os_first.id)
    expect os_read.ok to be yes
    expect os_read.content to be "alpha\n"
    set os_missing to app_lazygit_core.read_blob(os_again.repo, "000000")
    expect os_missing.ok to be no
    expect contains(os_missing.message, "Object not found") to be yes
    set os_bad to app_lazygit_core.write_blob(os_again.repo, 42)
    expect os_bad.ok to be no
    set os_ids to app_lazygit_core.list_objects(os_again.repo)
    expect length(os_ids.ids) to be 1
    app_lazygit_core.remove_repo(os_root)
    expect app_lazygit_core.repo_exists(os_root) to be no
end
test "app-lazygit: tree and commit objects validate references"
    import app_lazygit_core
    set tc_root to "/tmp/app-lazygit-test-tree"
    app_lazygit_core.remove_repo(tc_root)
    set tc_repo to app_lazygit_core.init_repo(tc_root).repo
    set tc_a to app_lazygit_core.write_blob(tc_repo, "a\n")
    set tc_repo to tc_a.repo
    set tc_b to app_lazygit_core.write_blob(tc_repo, "b\n")
    set tc_repo to tc_b.repo
    set tc_tree to app_lazygit_core.write_tree(tc_repo, [{path: "b.txt", mode: "100644", id: tc_b.id}, {path: "a.txt", mode: "100644", id: tc_a.id}])
    expect tc_tree.ok to be yes
    expect length(tc_tree.entries) to be 2
    expect tc_tree.entries[0].path to be "a.txt"
    expect tc_tree.entries[1].path to be "b.txt"
    set tc_repo to tc_tree.repo
    set tc_read to app_lazygit_core.read_tree(tc_repo, tc_tree.id)
    expect tc_read.ok to be yes
    expect length(tc_read.entries) to be 2
    set tc_dup to app_lazygit_core.write_tree(tc_repo, [{path: "x", mode: "100644", id: tc_a.id}, {path: "x", mode: "100644", id: tc_b.id}])
    expect tc_dup.ok to be no
    expect contains(tc_dup.message, "duplicate") to be yes
    set tc_ghost to app_lazygit_core.write_tree(tc_repo, [{path: "x", mode: "100644", id: "deadbeef"}])
    expect tc_ghost.ok to be no
    expect contains(tc_ghost.message, "missing object") to be yes
    set tc_bad_tree to app_lazygit_core.write_tree(tc_repo, "nope")
    expect tc_bad_tree.ok to be no
    set tc_commit to app_lazygit_core.write_commit(tc_repo, tc_tree.id, [], "Ada <a@example.test>", "initial", 1000)
    expect tc_commit.ok to be yes
    expect tc_commit.commit.message to be "initial"
    expect length(tc_commit.commit.parents) to be 0
    set tc_repo to tc_commit.repo
    set tc_second to app_lazygit_core.write_commit(tc_repo, tc_tree.id, [tc_commit.id], "Ada <a@example.test>", "second", 2000)
    expect tc_second.ok to be yes
    set tc_repo to tc_second.repo
    set tc_read_commit to app_lazygit_core.read_commit(tc_repo, tc_second.id)
    expect tc_read_commit.commit.message to be "second"
    expect tc_read_commit.commit.parents[0] to be tc_commit.id
    set tc_no_parent to app_lazygit_core.write_commit(tc_repo, tc_tree.id, ["missing"], "Ada", "bad", 3000)
    expect tc_no_parent.ok to be no
    set tc_no_tree to app_lazygit_core.write_commit(tc_repo, "missing", [], "Ada", "bad", 3000)
    expect tc_no_tree.ok to be no
    app_lazygit_core.remove_repo(tc_root)
end
test "app-lazygit: save and load round trips objects refs head and index"
    import app_lazygit_core
    set rt_root to "/tmp/app-lazygit-test-roundtrip"
    app_lazygit_core.remove_repo(rt_root)
    set rt_missing to app_lazygit_core.load_repo(rt_root)
    expect rt_missing.ok to be no
    expect app_lazygit_core.repo_exists(rt_root) to be no
    set rt_repo to app_lazygit_core.init_repo(rt_root).repo
    set rt_blob to app_lazygit_core.write_blob(rt_repo, "saved\n")
    set rt_repo to rt_blob.repo
    set rt_tree to app_lazygit_core.write_tree(rt_repo, [{path: "f.txt", mode: "100644", id: rt_blob.id}])
    set rt_repo to rt_tree.repo
    set rt_commit to app_lazygit_core.write_commit(rt_repo, rt_tree.id, [], "Ada", "saved commit", 1500)
    set rt_repo to rt_commit.repo
    set rt_repo to app_lazygit_core.ref_set(rt_repo, "refs/heads/main", rt_commit.id).repo
    set rt_repo to app_lazygit_core.update_head(rt_repo, rt_commit.id).repo
    set rt_repo.index to rt_tree.entries
    set rt_saved to app_lazygit_core.save_repo(rt_repo)
    expect rt_saved.ok to be yes
    set rt_loaded to app_lazygit_core.load_repo(rt_root)
    expect rt_loaded.ok to be yes
    expect length(rt_loaded.repo.objects) to be 3
    expect rt_loaded.repo.head to be "refs/heads/main"
    expect rt_loaded.repo.index[0].path to be "f.txt"
    expect app_lazygit_core.head_commit(rt_loaded.repo).id to be rt_commit.id
    set rt_twice to app_lazygit_core.init_repo(rt_root)
    expect rt_twice.ok to be yes
    expect rt_twice.created to be no
    app_lazygit_core.remove_repo(rt_root)
    expect app_lazygit_core.repo_exists(rt_root) to be no
end
test "app-lazygit: staging status commit and unstage transitions"
    import app_lazygit_core
    set st_root to "/tmp/app-lazygit-test-stage"
    app_lazygit_core.remove_repo(st_root)
    set st_repo to app_lazygit_core.init_repo(st_root).repo
    expect app_lazygit_core.status(st_repo).clean to be yes
    set st_first to app_lazygit_core.stage_blob(st_repo, "a.txt", "one\n", "100644")
    expect st_first.ok to be yes
    set st_repo to st_first.repo
    set st_status to app_lazygit_core.status(st_repo)
    expect length(st_status.staged) to be 1
    expect st_status.staged[0].change to be "added"
    expect st_status.staged[0].path to be "a.txt"
    expect st_status.clean to be no
    expect app_lazygit_core.commit_index(st_repo, "   ", "Ada", 1).ok to be no
    set st_no_index to app_lazygit_core.init_repo("/tmp/app-lazygit-test-stage-empty")
    expect app_lazygit_core.commit_index(st_no_index.repo, "msg", "Ada", 1).ok to be no
    set st_commit to app_lazygit_core.commit_index(st_repo, "first", "Ada <a@example.test>", 1000)
    expect st_commit.ok to be yes
    expect st_commit.commit.message to be "first"
    set st_repo to st_commit.repo
    expect app_lazygit_core.head_commit(st_repo).id to be st_commit.id
    expect length(app_lazygit_core.status(st_repo).staged) to be 0
    expect app_lazygit_core.status(st_repo).clean to be yes
    expect app_lazygit_core.commit_index(st_repo, "again", "Ada", 2000).ok to be no
    set st_modify to app_lazygit_core.stage_blob(st_repo, "a.txt", "two\n", "100644")
    set st_repo to st_modify.repo
    expect app_lazygit_core.status(st_repo).staged[0].change to be "modified"
    set st_unstaged to app_lazygit_core.unstage_path(st_repo, "a.txt")
    set st_repo to st_unstaged.repo
    expect length(app_lazygit_core.status(st_repo).staged) to be 0
    set st_delete to app_lazygit_core.stage_delete(st_repo, "a.txt")
    set st_repo to st_delete.repo
    expect app_lazygit_core.status(st_repo).staged[0].change to be "deleted"
    set st_commit_del to app_lazygit_core.commit_index(st_repo, "remove", "Ada", 3000)
    set st_repo to st_commit_del.repo
    expect length(app_lazygit_core.head_entries(st_repo)) to be 0
    set st_repo to app_lazygit_core.stage_blob(st_repo, "a.txt", "three\n", "100644").repo
    set st_repo to app_lazygit_core.stage_blob(st_repo, "b.txt", "bee\n", "100644").repo
    set st_repo to app_lazygit_core.unstage_all(st_repo).repo
    expect length(app_lazygit_core.status(st_repo).staged) to be 0
    expect length(st_repo.index) to be 0
    app_lazygit_core.remove_repo(st_root)
    app_lazygit_core.remove_repo("/tmp/app-lazygit-test-stage-empty")
end
test "app-lazygit: work tree scan stages modifies and records deletions"
    import app_lazygit_core
    set wt_root to "tests/fixtures/wt1"
    set wt_one to "tests/fixtures/wt1/one.txt"
    set wt_two to "tests/fixtures/wt1/sub-two.txt"
    set wt_keep to "tests/fixtures/wt1/.keep"
    set wt_space_one to "tests/fixtures/wt1/space-one.txt"
    set wt_space_two to "tests/fixtures/wt1/space-two.txt"
    if files.exists(wt_keep) then
        files.delete(wt_keep)
    end
    if files.exists(wt_one) then
        files.delete(wt_one)
    end
    if files.exists(wt_two) then
        files.delete(wt_two)
    end
    if files.exists(wt_space_one) then
        files.delete(wt_space_one)
    end
    if files.exists(wt_space_two) then
        files.delete(wt_space_two)
    end
    app_lazygit_core.remove_repo(wt_root)
    set wt_repo to app_lazygit_core.init_repo(wt_root).repo
    files.write(wt_one, "one\n")
    set wt_repo to app_lazygit_core.load_repo(wt_root).repo
    set wt_status to app_lazygit_core.status(wt_repo)
    expect length(wt_status.untracked) to be 1
    expect wt_status.untracked[0] to be "one.txt"
    set wt_stage to app_lazygit_core.stage_all(wt_repo)
    expect wt_stage.ok to be yes
    expect wt_stage.count to be 1
    set wt_repo to wt_stage.repo
    set wt_commit to app_lazygit_core.commit_index(wt_repo, "worktree", "Ada", 1000)
    set wt_repo to wt_commit.repo
    app_lazygit_core.save_repo(wt_repo)
    expect app_lazygit_core.status(wt_repo).clean to be yes
    files.write(wt_one, "one changed\n")
    files.write(wt_two, "two\n")
    set wt_repo to app_lazygit_core.load_repo(wt_root).repo
    set wt_changed to app_lazygit_core.status(wt_repo)
    expect length(wt_changed.unstaged) to be 1
    expect length(wt_changed.untracked) to be 1
    set wt_one_stage to app_lazygit_core.stage_file(wt_repo, "one.txt")
    expect wt_one_stage.ok to be yes
    set wt_repo to wt_one_stage.repo
    expect app_lazygit_core.status(wt_repo).staged[0].change to be "modified"
    set wt_two_stage to app_lazygit_core.stage_file(wt_repo, "sub-two.txt")
    set wt_repo to wt_two_stage.repo
    set wt_commit_two to app_lazygit_core.commit_index(wt_repo, "second", "Ada", 2000)
    set wt_repo to wt_commit_two.repo
    app_lazygit_core.save_repo(wt_repo)
    files.delete(wt_one)
    set wt_repo to app_lazygit_core.load_repo(wt_root).repo
    set wt_deleted to app_lazygit_core.status(wt_repo)
    expect length(wt_deleted.unstaged) to be 1
    expect wt_deleted.unstaged[0].change to be "deleted"
    set wt_stage_del to app_lazygit_core.stage_file(wt_repo, "one.txt")
    expect wt_stage_del.ok to be yes
    set wt_repo to wt_stage_del.repo
    set wt_commit_del to app_lazygit_core.commit_index(wt_repo, "drop one", "Ada", 3000)
    expect wt_commit_del.ok to be yes
    set wt_repo to wt_commit_del.repo
    expect length(app_lazygit_core.head_entries(wt_repo)) to be 1
    expect app_lazygit_core.head_entries(wt_repo)[0].path to be "sub-two.txt"
    set wt_missing to app_lazygit_core.stage_file(wt_repo, "ghost.txt")
    expect wt_missing.ok to be no
    expect contains(wt_missing.message, "File not found") to be yes
    app_lazygit_core.remove_repo(wt_root)
    files.delete(wt_two)
    if not files.exists(wt_keep) then
        files.write(wt_keep, "")
    end
end
test "app-lazygit: linear graph is newest first with branch and head labels"
    import app_lazygit_core
    set gl_root to "/tmp/app-lazygit-test-graph"
    app_lazygit_core.remove_repo(gl_root)
    set gl_repo to app_lazygit_core.init_repo(gl_root).repo
    set gl_blob to app_lazygit_core.write_blob(gl_repo, "x\n")
    set gl_repo to gl_blob.repo
    set gl_tree to app_lazygit_core.write_tree(gl_repo, [{path: "x", mode: "100644", id: gl_blob.id}])
    set gl_repo to gl_tree.repo
    set gl_one to app_lazygit_core.write_commit(gl_repo, gl_tree.id, [], "Ada", "one", 1000)
    set gl_repo to gl_one.repo
    set gl_two to app_lazygit_core.write_commit(gl_repo, gl_tree.id, [gl_one.id], "Ada", "two", 2000)
    set gl_repo to gl_two.repo
    set gl_three to app_lazygit_core.write_commit(gl_repo, gl_tree.id, [gl_two.id], "Ada", "three", 3000)
    set gl_repo to gl_three.repo
    set gl_repo to app_lazygit_core.ref_set(gl_repo, "refs/heads/main", gl_three.id).repo
    set gl_repo to app_lazygit_core.update_head(gl_repo, gl_three.id).repo
    set gl_graph to app_lazygit_core.build_graph(gl_repo)
    expect gl_graph.ok to be yes
    expect length(gl_graph.nodes) to be 3
    expect gl_graph.nodes[0].subject to be "three"
    expect gl_graph.nodes[1].subject to be "two"
    expect gl_graph.nodes[2].subject to be "one"
    expect gl_graph.nodes[0].head to be yes
    expect gl_graph.nodes[1].head to be no
    expect gl_graph.nodes[0].branches[0] to be "main (HEAD)"
    expect gl_graph.summary.commits to be 3
    expect gl_graph.summary.branches to be 1
    set gl_text to app_lazygit_core.graph_text(gl_repo)
    expect contains(gl_text, "three") to be yes
    expect contains(gl_text, "main (HEAD)") to be yes
    expect starts_with(gl_text, "* ") to be yes
    set gl_json to app_lazygit_core.graph_json(gl_repo)
    expect contains(gl_json, "three") to be yes
    app_lazygit_core.remove_repo(gl_root)
end
test "app-lazygit: merge graph keeps two parents and lane prefixes"
    import app_lazygit_core
    set gm_root to "/tmp/app-lazygit-test-merge"
    app_lazygit_core.remove_repo(gm_root)
    set gm_repo to app_lazygit_core.init_repo(gm_root).repo
    set gm_blob to app_lazygit_core.write_blob(gm_repo, "m\n")
    set gm_repo to gm_blob.repo
    set gm_tree to app_lazygit_core.write_tree(gm_repo, [{path: "m", mode: "100644", id: gm_blob.id}])
    set gm_repo to gm_tree.repo
    set gm_root_commit to app_lazygit_core.write_commit(gm_repo, gm_tree.id, [], "Ada", "root", 1000)
    set gm_repo to gm_root_commit.repo
    set gm_left to app_lazygit_core.write_commit(gm_repo, gm_tree.id, [gm_root_commit.id], "Ada", "left", 2000)
    set gm_repo to gm_left.repo
    set gm_right to app_lazygit_core.write_commit(gm_repo, gm_tree.id, [gm_root_commit.id], "Ada", "right", 2100)
    set gm_repo to gm_right.repo
    set gm_merge to app_lazygit_core.write_commit(gm_repo, gm_tree.id, [gm_left.id, gm_right.id], "Ada", "merge", 3000)
    set gm_repo to gm_merge.repo
    set gm_repo to app_lazygit_core.ref_set(gm_repo, "refs/heads/main", gm_merge.id).repo
    set gm_repo to app_lazygit_core.update_head(gm_repo, gm_merge.id).repo
    set gm_graph to app_lazygit_core.build_graph(gm_repo)
    expect length(gm_graph.nodes) to be 4
    expect length(gm_graph.missing) to be 0
    expect gm_graph.nodes[0].subject to be "merge"
    expect length(gm_graph.nodes[0].parents) to be 2
    set gm_text to app_lazygit_core.graph_text(gm_repo)
    expect contains(gm_text, "| *") to be yes
    expect contains(gm_text, "left") to be yes
    expect contains(gm_text, "right") to be yes
    app_lazygit_core.remove_repo(gm_root)
end
test "app-lazygit: branches create list sort and checkout"
    import app_lazygit_core
    set br_root to "/tmp/app-lazygit-test-branch"
    app_lazygit_core.remove_repo(br_root)
    set br_repo to app_lazygit_core.init_repo(br_root).repo
    expect app_lazygit_core.create_branch(br_repo, "early").ok to be no
    set br_blob to app_lazygit_core.write_blob(br_repo, "b\n")
    set br_repo to br_blob.repo
    set br_tree to app_lazygit_core.write_tree(br_repo, [{path: "b", mode: "100644", id: br_blob.id}])
    set br_repo to br_tree.repo
    set br_commit to app_lazygit_core.write_commit(br_repo, br_tree.id, [], "Ada", "base", 1000)
    set br_repo to br_commit.repo
    set br_repo to app_lazygit_core.ref_set(br_repo, "refs/heads/main", br_commit.id).repo
    set br_repo to app_lazygit_core.update_head(br_repo, br_commit.id).repo
    set br_main to app_lazygit_core.create_branch(br_repo, "main")
    expect br_main.ok to be no
    expect contains(br_main.message, "already exists") to be yes
    expect app_lazygit_core.ref_get(br_repo, "refs/heads/main").id to be br_commit.id
    set br_feature to app_lazygit_core.create_branch(br_repo, "feature")
    expect br_feature.ok to be yes
    set br_repo to br_feature.repo
    expect app_lazygit_core.create_branch(br_repo, "bad name").ok to be no
    expect app_lazygit_core.create_branch(br_repo, "-bad").ok to be no
    set br_list to app_lazygit_core.list_branches(br_repo)
    expect length(br_list) to be 2
    expect br_list[0].name to be "feature"
    expect br_list[1].name to be "main"
    expect br_list[1].head to be yes
    expect contains(app_lazygit_core.format_branches(br_repo), "* main") to be yes
    set br_checkout to app_lazygit_core.checkout_ref(br_repo, "feature")
    expect br_checkout.ok to be yes
    expect br_checkout.head to be "refs/heads/feature"
    set br_repo to br_checkout.repo
    expect app_lazygit_core.head_ref(br_repo) to be "refs/heads/feature"
    expect app_lazygit_core.list_branches(br_repo)[0].head to be yes
    expect app_lazygit_core.checkout_ref(br_repo, "missing").ok to be no
    app_lazygit_core.remove_repo(br_root)
end
test "app-lazygit: default todo and parser understand actions prefixes and comments"
    import app_lazygit_core
    set rp_root to "/tmp/app-lazygit-test-todo"
    app_lazygit_core.remove_repo(rp_root)
    set rp_repo to app_lazygit_core.init_repo(rp_root).repo
    set rp_blob to app_lazygit_core.write_blob(rp_repo, "t\n")
    set rp_repo to rp_blob.repo
    set rp_tree to app_lazygit_core.write_tree(rp_repo, [{path: "t", mode: "100644", id: rp_blob.id}])
    set rp_repo to rp_tree.repo
    set rp_a to app_lazygit_core.write_commit(rp_repo, rp_tree.id, [], "Ada", "a", 1000)
    set rp_repo to rp_a.repo
    set rp_b to app_lazygit_core.write_commit(rp_repo, rp_tree.id, [rp_a.id], "Ada", "b", 2000)
    set rp_repo to rp_b.repo
    set rp_c to app_lazygit_core.write_commit(rp_repo, rp_tree.id, [rp_b.id], "Ada", "c", 3000)
    set rp_repo to rp_c.repo
    set rp_repo to app_lazygit_core.ref_set(rp_repo, "refs/heads/main", rp_c.id).repo
    set rp_repo to app_lazygit_core.update_head(rp_repo, rp_c.id).repo
    set rp_todo to app_lazygit_core.default_todo(rp_repo, "")
    set rp_lines to text.split(rp_todo, "\n")
    expect length(rp_lines) to be 3
    expect rp_lines[0] to be "pick " + app_lazygit_core.short_id(rp_a.id) + " a"
    expect rp_lines[2] to be "pick " + app_lazygit_core.short_id(rp_c.id) + " c"
    set rp_partial to app_lazygit_core.default_todo(rp_repo, app_lazygit_core.short_id(rp_a.id))
    expect length(text.split(rp_partial, "\n")) to be 2
    expect app_lazygit_core.default_todo(rp_repo, "zzzz") to be ""
    set rp_text to "# keep this line out\n\npick " + app_lazygit_core.short_id(rp_c.id) + " cea\nreword " + app_lazygit_core.short_id(rp_b.id) + " bee\n" + app_lazygit_core.short_id(rp_a.id) + "\ndrop " + app_lazygit_core.short_id(rp_a.id) + " gone"
    set rp_parsed to app_lazygit_core.parse_rebase_todo(rp_repo, rp_text)
    expect rp_parsed.ok to be yes
    expect length(rp_parsed.commands) to be 4
    expect rp_parsed.commands[0].action to be "pick"
    expect rp_parsed.commands[0].message to be "cea"
    expect rp_parsed.commands[1].action to be "reword"
    expect rp_parsed.commands[1].message to be "bee"
    expect rp_parsed.commands[2].action to be "pick"
    expect rp_parsed.commands[2].id to be rp_a.id
    expect rp_parsed.commands[3].action to be "drop"
    expect app_lazygit_core.parse_rebase_todo(rp_repo, "").ok to be no
    expect app_lazygit_core.parse_rebase_todo(rp_repo, "pick zzzz").ok to be no
    expect app_lazygit_core.parse_rebase_todo(rp_repo, "bogus " + app_lazygit_core.short_id(rp_a.id)).ok to be no
    set rp_unknown to app_lazygit_core.resolve_prefix(rp_repo, "zzzz")
    expect rp_unknown.ok to be no
    expect app_lazygit_core.resolve_prefix(rp_repo, app_lazygit_core.short_id(rp_a.id)).id to be rp_a.id
    set rp_first_squash to app_lazygit_core.plan_rebase(rp_repo, "", [{action: "squash", id: rp_a.id, message: "", hash: "", line: 1}])
    expect rp_first_squash.ok to be no
    set rp_drop_all to app_lazygit_core.plan_rebase(rp_repo, "", [{action: "drop", id: rp_a.id, message: "", hash: "", line: 1}])
    expect rp_drop_all.ok to be no
    app_lazygit_core.remove_repo(rp_root)
end
test "app-lazygit: rebase reword rewrites the parent chain and maps old ids"
    import app_lazygit_core
    set re_root to "/tmp/app-lazygit-test-reword"
    app_lazygit_core.remove_repo(re_root)
    set re_repo to app_lazygit_core.init_repo(re_root).repo
    set re_blob to app_lazygit_core.write_blob(re_repo, "r\n")
    set re_repo to re_blob.repo
    set re_tree to app_lazygit_core.write_tree(re_repo, [{path: "r", mode: "100644", id: re_blob.id}])
    set re_repo to re_tree.repo
    set re_a to app_lazygit_core.write_commit(re_repo, re_tree.id, [], "Ada", "a", 1000)
    set re_repo to re_a.repo
    set re_b to app_lazygit_core.write_commit(re_repo, re_tree.id, [re_a.id], "Ada", "b", 2000)
    set re_repo to re_b.repo
    set re_c to app_lazygit_core.write_commit(re_repo, re_tree.id, [re_b.id], "Ada", "c", 3000)
    set re_repo to re_c.repo
    set re_repo to app_lazygit_core.ref_set(re_repo, "refs/heads/main", re_c.id).repo
    set re_repo to app_lazygit_core.update_head(re_repo, re_c.id).repo
    set re_todo to "pick " + app_lazygit_core.short_id(re_a.id) + "\nreword " + app_lazygit_core.short_id(re_b.id) + " B two\npick " + app_lazygit_core.short_id(re_c.id)
    set re_run to app_lazygit_core.execute_rebase(re_repo, "", re_todo, "", "Ada <a@example.test>", 4000)
    expect re_run.ok to be yes
    expect re_run.complete to be yes
    expect re_run.paused to be no
    set re_repo to re_run.repo
    set re_head to app_lazygit_core.read_commit(re_repo, app_lazygit_core.head_commit(re_repo).id)
    expect app_lazygit_core.first_line(re_head.commit.message) to be "c"
    set re_graph to app_lazygit_core.build_graph(re_repo)
    expect length(re_graph.nodes) to be 3
    set re_subjects to []
    for each re_node in re_graph.nodes
        set re_subjects to push(re_subjects, re_node.subject)
    end
    expect contains(re_subjects, "B two") to be yes
    expect contains(re_subjects, "b") to be no
    set re_mapped to app_lazygit_core.map_get(re_run.mapping, re_b.id)
    expect re_mapped is nothing to be no
    expect re_mapped is re_b.id to be no
    expect contains(app_lazygit_core.rebase_mapping_text(re_run.mapping), "->") to be yes
    app_lazygit_core.remove_repo(re_root)
end
test "app-lazygit: rebase squash fixup and drop reshape history"
    import app_lazygit_core
    set rs_root to "/tmp/app-lazygit-test-reshape"
    app_lazygit_core.remove_repo(rs_root)
    set rs_repo to app_lazygit_core.init_repo(rs_root).repo
    set rs_blob to app_lazygit_core.write_blob(rs_repo, "s\n")
    set rs_repo to rs_blob.repo
    set rs_tree to app_lazygit_core.write_tree(rs_repo, [{path: "s", mode: "100644", id: rs_blob.id}])
    set rs_repo to rs_tree.repo
    set rs_a to app_lazygit_core.write_commit(rs_repo, rs_tree.id, [], "Ada", "a", 1000)
    set rs_repo to rs_a.repo
    set rs_b to app_lazygit_core.write_commit(rs_repo, rs_tree.id, [rs_a.id], "Ada", "b", 2000)
    set rs_repo to rs_b.repo
    set rs_c to app_lazygit_core.write_commit(rs_repo, rs_tree.id, [rs_b.id], "Ada", "c", 3000)
    set rs_repo to rs_c.repo
    set rs_repo to app_lazygit_core.ref_set(rs_repo, "refs/heads/main", rs_c.id).repo
    set rs_repo to app_lazygit_core.update_head(rs_repo, rs_c.id).repo
    set rs_squash_todo to "pick " + app_lazygit_core.short_id(rs_a.id) + "\npick " + app_lazygit_core.short_id(rs_b.id) + "\nsquash " + app_lazygit_core.short_id(rs_c.id)
    set rs_squash to app_lazygit_core.execute_rebase(rs_repo, "", rs_squash_todo, "", "Ada", 4000)
    expect rs_squash.ok to be yes
    set rs_repo to rs_squash.repo
    set rs_head to app_lazygit_core.read_commit(rs_repo, app_lazygit_core.head_commit(rs_repo).id)
    expect app_lazygit_core.first_line(rs_head.commit.message) to be "b"
    expect contains(rs_head.commit.message, "c") to be yes
    expect length(app_lazygit_core.build_graph(rs_repo).nodes) to be 2
    set rs_repo to app_lazygit_core.ref_set(rs_repo, "refs/heads/main", rs_c.id).repo
    set rs_repo to app_lazygit_core.update_head(rs_repo, rs_c.id).repo
    set rs_fixup_todo to "pick " + app_lazygit_core.short_id(rs_a.id) + "\npick " + app_lazygit_core.short_id(rs_b.id) + "\nfixup " + app_lazygit_core.short_id(rs_c.id)
    set rs_fixup to app_lazygit_core.execute_rebase(rs_repo, "", rs_fixup_todo, "", "Ada", 5000)
    expect rs_fixup.ok to be yes
    set rs_repo to rs_fixup.repo
    set rs_fix_head to app_lazygit_core.read_commit(rs_repo, app_lazygit_core.head_commit(rs_repo).id)
    expect rs_fix_head.commit.message to be "b"
    set rs_repo to app_lazygit_core.ref_set(rs_repo, "refs/heads/main", rs_c.id).repo
    set rs_repo to app_lazygit_core.update_head(rs_repo, rs_c.id).repo
    set rs_drop_todo to "pick " + app_lazygit_core.short_id(rs_a.id) + "\ndrop " + app_lazygit_core.short_id(rs_b.id) + "\npick " + app_lazygit_core.short_id(rs_c.id)
    set rs_drop to app_lazygit_core.execute_rebase(rs_repo, "", rs_drop_todo, "", "Ada", 6000)
    expect rs_drop.ok to be yes
    set rs_repo to rs_drop.repo
    set rs_drop_graph to app_lazygit_core.build_graph(rs_repo)
    expect length(rs_drop_graph.nodes) to be 2
    set rs_drop_subjects to []
    for each rs_node in rs_drop_graph.nodes
        set rs_drop_subjects to push(rs_drop_subjects, rs_node.subject)
    end
    expect contains(rs_drop_subjects, "b") to be no
    expect contains(rs_drop_subjects, "a") to be yes
    expect contains(rs_drop_subjects, "c") to be yes
    app_lazygit_core.remove_repo(rs_root)
end
test "app-lazygit: rebase edit pauses then continue or abort restores the ref"
    import app_lazygit_core
    set ra_root to "/tmp/app-lazygit-test-pause"
    app_lazygit_core.remove_repo(ra_root)
    set ra_repo to app_lazygit_core.init_repo(ra_root).repo
    set ra_blob to app_lazygit_core.write_blob(ra_repo, "p\n")
    set ra_repo to ra_blob.repo
    set ra_tree to app_lazygit_core.write_tree(ra_repo, [{path: "p", mode: "100644", id: ra_blob.id}])
    set ra_repo to ra_tree.repo
    set ra_a to app_lazygit_core.write_commit(ra_repo, ra_tree.id, [], "Ada", "a", 1000)
    set ra_repo to ra_a.repo
    set ra_b to app_lazygit_core.write_commit(ra_repo, ra_tree.id, [ra_a.id], "Ada", "b", 2000)
    set ra_repo to ra_b.repo
    set ra_c to app_lazygit_core.write_commit(ra_repo, ra_tree.id, [ra_b.id], "Ada", "c", 3000)
    set ra_repo to ra_c.repo
    set ra_repo to app_lazygit_core.ref_set(ra_repo, "refs/heads/main", ra_c.id).repo
    set ra_repo to app_lazygit_core.update_head(ra_repo, ra_c.id).repo
    set ra_todo to "pick " + app_lazygit_core.short_id(ra_a.id) + "\nedit " + app_lazygit_core.short_id(ra_b.id) + "\npick " + app_lazygit_core.short_id(ra_c.id)
    set ra_run to app_lazygit_core.execute_rebase(ra_repo, "", ra_todo, "", "Ada", 4000)
    expect ra_run.ok to be yes
    expect ra_run.paused to be yes
    expect ra_run.complete to be no
    expect ra_run.state.active to be yes
    set ra_repo to ra_run.repo
    expect app_lazygit_core.head_commit(ra_repo).id to be ra_run.state.head
    expect app_lazygit_core.head_commit(ra_repo).id is ra_c.id to be no
    expect app_lazygit_core.first_line(app_lazygit_core.read_commit(ra_repo, ra_run.state.head).commit.message) to be "b"
    set ra_pause_stage to app_lazygit_core.stage_blob(ra_repo, "pause.txt", "during edit\n", "100644")
    set ra_repo to ra_pause_stage.repo
    set ra_pause_commit to app_lazygit_core.commit_index(ra_repo, "commit during edit", "Ada", 4500)
    expect ra_pause_commit.ok to be yes
    expect ra_pause_commit.commit.parents[0] to be ra_run.state.head
    set ra_repo to ra_pause_commit.repo
    set ra_continue to app_lazygit_core.rebase_continue(ra_repo)
    expect ra_continue.ok to be yes
    expect ra_continue.state.active to be no
    set ra_repo to ra_continue.repo
    expect app_lazygit_core.head_commit(ra_repo).id is ra_c.id to be no
    expect app_lazygit_core.is_ancestor(ra_repo, ra_pause_commit.id, app_lazygit_core.head_commit(ra_repo).id) to be yes
    expect length(app_lazygit_core.build_graph(ra_repo).nodes) to be 4
    set ra_repo to app_lazygit_core.ref_set(ra_repo, "refs/heads/main", ra_c.id).repo
    set ra_repo to app_lazygit_core.update_head(ra_repo, ra_c.id).repo
    set ra_pause_todo to "edit " + app_lazygit_core.short_id(ra_c.id)
    set ra_again to app_lazygit_core.execute_rebase(ra_repo, "", ra_pause_todo, "", "Ada", 5000)
    expect ra_again.paused to be yes
    set ra_abort to app_lazygit_core.rebase_abort(ra_again.repo)
    expect ra_abort.ok to be yes
    expect ra_abort.state.active to be no
    expect app_lazygit_core.head_commit(ra_abort.repo).id to be ra_c.id
    expect app_lazygit_core.rebase_continue(ra_abort.repo).ok to be no
    expect app_lazygit_core.rebase_abort(ra_abort.repo).ok to be no
    set ra_invalid to app_lazygit_core.execute_rebase(ra_abort.repo, "zzzz", "pick " + app_lazygit_core.short_id(ra_a.id), "", "Ada", 6000)
    expect ra_invalid.ok to be no
    expect contains(ra_invalid.message, "Unknown commit") to be yes
    set ra_empty to app_lazygit_core.execute_rebase(ra_abort.repo, "", "", "", "Ada", 6000)
    expect ra_empty.ok to be no
    set ra_drop_all to app_lazygit_core.execute_rebase(ra_abort.repo, "", "drop " + app_lazygit_core.short_id(ra_a.id), "", "Ada", 6000)
    expect ra_drop_all.ok to be no
    app_lazygit_core.remove_repo(ra_root)
end
test "app-lazygit: TUI state panels and line commands drive the repository"
    import app_lazygit_core
    set tu_root to "tests/fixtures/wt2"
    set tu_file to "tests/fixtures/wt2/tui.txt"
    set tu_keep to "tests/fixtures/wt2/.keep"
    if files.exists(tu_keep) then
        files.delete(tu_keep)
    end
    if files.exists(tu_file) then
        files.delete(tu_file)
    end
    app_lazygit_core.remove_repo(tu_root)
    set tu_repo to app_lazygit_core.init_repo(tu_root).repo
    files.write(tu_file, "tui one\n")
    set tu_repo to app_lazygit_core.load_repo(tu_root).repo
    set tu_state to app_lazygit_core.initial_state(5)
    expect tu_state.page_size to be 5
    expect tu_state.width to be 100
    expect tu_state.panel to be "status"
    expect tu_state.running to be yes
    expect tu_state.mode to be "normal"
    expect app_lazygit_core.initial_state(0).page_size to be 12
    expect app_lazygit_core.initial_state(-2).page_size to be 12
    expect app_lazygit_core.initial_state("x").page_size to be 12
    expect app_lazygit_core.clamp_index(5, 3) to be 2
    expect app_lazygit_core.clamp_index(-2, 3) to be 0
    expect app_lazygit_core.clamp_index(1, 0) to be 0
    expect app_lazygit_core.selected_for(tu_state, "commits") to be 0
    set tu_state to app_lazygit_core.set_selected(tu_state, "branches", 4)
    expect app_lazygit_core.selected_for(tu_state, "branches") to be 4
    expect contains(app_lazygit_core.panel_tabs(tu_state), "[status]") to be yes
    expect contains(app_lazygit_core.panel_tabs(tu_state), " branches ") to be yes
    set tu_stage to app_lazygit_core.apply_line(tu_repo, tu_state, "stage tui.txt")
    expect tu_stage.changed to be yes
    set tu_repo to tu_stage.repo
    set tu_state to tu_stage.state
    expect length(app_lazygit_core.status_rows(tu_repo)) to be 1
    expect app_lazygit_core.status_rows(tu_repo)[0].kind to be "staged"
    set tu_commit to app_lazygit_core.apply_line(tu_repo, tu_state, "commit first tui")
    expect tu_commit.changed to be yes
    expect tu_commit.state.mode to be "normal"
    expect contains(tu_commit.state.message, "Committed") to be yes
    set tu_repo to tu_commit.repo
    set tu_state to tu_commit.state
    app_lazygit_core.save_repo(tu_repo)
    expect app_lazygit_core.head_commit(tu_repo).id is nothing to be no
    expect length(app_lazygit_core.status_rows(tu_repo)) to be 0
    files.write(tu_file, "tui two\n")
    set tu_repo to app_lazygit_core.load_repo(tu_root).repo
    set tu_stage_two to app_lazygit_core.apply_line(tu_repo, tu_state, "stage tui.txt")
    set tu_repo to tu_stage_two.repo
    set tu_state to tu_stage_two.state
    set tu_stage_all to app_lazygit_core.apply_line(tu_repo, tu_state, "stage-all")
    expect tu_stage_all.changed to be yes
    set tu_repo to tu_stage_all.repo
    set tu_state to tu_stage_all.state
    set tu_unstage_all to app_lazygit_core.apply_line(tu_repo, tu_state, "unstage-all")
    expect tu_unstage_all.changed to be yes
    set tu_repo to tu_unstage_all.repo
    set tu_state to tu_unstage_all.state
    set tu_branch to app_lazygit_core.apply_line(tu_repo, tu_state, "branch feature")
    expect tu_branch.changed to be yes
    set tu_repo to tu_branch.repo
    set tu_state to tu_branch.state
    set tu_checkout to app_lazygit_core.apply_line(tu_repo, tu_state, "checkout feature")
    expect tu_checkout.changed to be yes
    set tu_repo to tu_checkout.repo
    set tu_state to tu_checkout.state
    expect app_lazygit_core.head_ref(tu_repo) to be "refs/heads/feature"
    set tu_rebase to app_lazygit_core.apply_line(tu_repo, tu_state, "rebase")
    expect tu_rebase.state.mode to be "rebase"
    set tu_repo to tu_rebase.repo
    set tu_state to tu_rebase.state
    set tu_pick to app_lazygit_core.apply_line(tu_repo, tu_state, "pick " + app_lazygit_core.short_id(app_lazygit_core.head_commit(tu_repo).id))
    expect length(tu_pick.state.pending_rebase_todo) to be 1
    set tu_repo to tu_pick.repo
    set tu_state to tu_pick.state
    set tu_run to app_lazygit_core.apply_line(tu_repo, tu_state, "run")
    expect tu_run.changed to be yes
    expect tu_run.state.mode to be "normal"
    set tu_repo to tu_run.repo
    set tu_state to tu_run.state
    set tu_bad_base to app_lazygit_core.apply_line(tu_repo, tu_state, "rebase zzzz")
    set tu_bad_run to app_lazygit_core.apply_line(tu_bad_base.repo, tu_bad_base.state, "run")
    expect tu_bad_run.changed to be no
    expect contains(tu_bad_run.state.message, "No commits to rebase") to be yes
    set tu_cancel to app_lazygit_core.apply_line(tu_bad_run.repo, tu_bad_run.state, "cancel")
    expect tu_cancel.state.mode to be "normal"
    set tu_commit_mode to app_lazygit_core.apply_line(tu_cancel.repo, tu_cancel.state, "commit")
    expect tu_commit_mode.state.mode to be "commit"
    set tu_commit_cancel to app_lazygit_core.apply_line(tu_commit_mode.repo, tu_commit_mode.state, "cancel")
    expect tu_commit_cancel.state.mode to be "normal"
    set tu_ghost to app_lazygit_core.apply_line(tu_commit_cancel.repo, tu_commit_cancel.state, "stage ghost.txt")
    expect tu_ghost.changed to be no
    expect contains(tu_ghost.state.message, "File not found") to be yes
    set tu_unstage_ghost to app_lazygit_core.apply_line(tu_ghost.repo, tu_ghost.state, "unstage ghost.txt")
    expect tu_unstage_ghost.changed to be yes
    set tu_unknown to app_lazygit_core.apply_line(tu_unstage_ghost.repo, tu_unstage_ghost.state, "frobnicate")
    expect tu_unknown.changed to be no
    expect contains(tu_unknown.state.message, "Unknown key") to be yes
    set tu_screen to app_lazygit_core.render_screen(tu_unknown.repo, tu_unknown.state)
    expect contains(tu_screen, "app-lazygit v0.1.0") to be yes
    expect contains(tu_screen, "[status]") to be yes
    set tu_commit_view to app_lazygit_core.render_screen(tu_unknown.repo, app_lazygit_core.set_selected(tu_unknown.state, "commits", 0))
    expect contains(tu_commit_view, "--- commit ") to be yes
    expect length(app_lazygit_core.help_lines()) to be 4
    expect length(app_lazygit_core.line_diff("a\nb\n", "a\nc\n")) to be 2
    set tu_same_diff to app_lazygit_core.line_diff("same\n", "same\n")
    expect length(tu_same_diff) to be 0
    app_lazygit_core.remove_repo(tu_root)
    files.delete(tu_file)
    if not files.exists(tu_keep) then
        files.write(tu_keep, "")
    end
end
test "app-lazygit: TUI keys navigate stage unstage commit and quit"
    import app_lazygit_core
    set tk_root to "tests/fixtures/wt3"
    set tk_one to "tests/fixtures/wt3/key-one.txt"
    set tk_two to "tests/fixtures/wt3/key-two.txt"
    set tk_keep to "tests/fixtures/wt3/.keep"
    if files.exists(tk_keep) then
        files.delete(tk_keep)
    end
    if files.exists(tk_one) then
        files.delete(tk_one)
    end
    if files.exists(tk_two) then
        files.delete(tk_two)
    end
    app_lazygit_core.remove_repo(tk_root)
    set tk_repo to app_lazygit_core.init_repo(tk_root).repo
    files.write(tk_one, "one\n")
    files.write(tk_two, "two\n")
    set tk_repo to app_lazygit_core.load_repo(tk_root).repo
    set tk_state to app_lazygit_core.initial_state(10)
    expect length(app_lazygit_core.status_rows(tk_repo)) to be 2
    set tk_move to app_lazygit_core.apply_key(tk_repo, tk_state, "j")
    expect tk_move.state.status_selected to be 1
    set tk_back to app_lazygit_core.apply_key(tk_move.repo, tk_move.state, "k")
    expect tk_back.state.status_selected to be 0
    set tk_last to app_lazygit_core.apply_key(tk_back.repo, tk_back.state, "G")
    expect tk_last.state.status_selected to be 1
    set tk_first to app_lazygit_core.apply_key(tk_last.repo, tk_last.state, "g")
    expect tk_first.state.status_selected to be 0
    set tk_tab to app_lazygit_core.apply_key(tk_first.repo, tk_first.state, "tab")
    expect tk_tab.state.panel to be "commits"
    set tk_backtab to app_lazygit_core.apply_key(tk_tab.repo, tk_tab.state, "backtab")
    expect tk_backtab.state.panel to be "status"
    set tk_help to app_lazygit_core.apply_key(tk_backtab.repo, tk_backtab.state, "?")
    expect tk_help.state.show_help to be yes
    set tk_help_off to app_lazygit_core.apply_key(tk_help.repo, tk_help.state, "?")
    expect tk_help_off.state.show_help to be no
    set tk_space to app_lazygit_core.apply_key(tk_help_off.repo, tk_help_off.state, " ")
    expect tk_space.changed to be yes
    set tk_repo to tk_space.repo
    set tk_state to tk_space.state
    expect length(app_lazygit_core.status(tk_repo).staged) to be 1
    set tk_unstage to app_lazygit_core.apply_key(tk_repo, tk_state, "u")
    expect tk_unstage.changed to be yes
    set tk_repo to tk_unstage.repo
    set tk_state to tk_unstage.state
    expect length(app_lazygit_core.status(tk_repo).staged) to be 0
    set tk_all to app_lazygit_core.apply_key(tk_repo, tk_state, "a")
    expect tk_all.changed to be yes
    expect length(app_lazygit_core.status(tk_all.repo).staged) to be 2
    set tk_mode to app_lazygit_core.apply_key(tk_all.repo, tk_all.state, "C")
    expect tk_mode.state.mode to be "commit"
    set tk_commit to app_lazygit_core.apply_key(tk_mode.repo, tk_mode.state, "key commit")
    expect tk_commit.changed to be yes
    expect tk_commit.state.mode to be "normal"
    expect app_lazygit_core.first_line(app_lazygit_core.read_commit(tk_commit.repo, app_lazygit_core.head_commit(tk_commit.repo).id).commit.message) to be "key commit"
    set tk_unstage_all to app_lazygit_core.apply_key(tk_commit.repo, tk_commit.state, "U")
    expect tk_unstage_all.changed to be yes
    set tk_rebase to app_lazygit_core.apply_key(tk_unstage_all.repo, tk_unstage_all.state, "R")
    expect tk_rebase.state.mode to be "rebase"
    set tk_run to app_lazygit_core.apply_key(tk_rebase.repo, tk_rebase.state, "run")
    expect tk_run.changed to be yes
    expect tk_run.state.mode to be "normal"
    set tk_refresh to app_lazygit_core.apply_key(tk_run.repo, tk_run.state, "r")
    expect contains(tk_refresh.state.message, "Refreshed") to be yes
    set tk_clear to app_lazygit_core.apply_key(tk_refresh.repo, tk_refresh.state, "c")
    expect tk_clear.state.message to be ""
    set tk_quit to app_lazygit_core.apply_key(tk_clear.repo, tk_clear.state, "q")
    expect tk_quit.state.running to be no
    set tk_unknown to app_lazygit_core.apply_key(tk_quit.repo, tk_quit.state, "z")
    expect contains(tk_unknown.state.message, "Unknown key") to be yes
    set tk_nothing to app_lazygit_core.apply_key(tk_unknown.repo, tk_unknown.state, "G")
    expect tk_nothing.state.commit_selected to be 0
    app_lazygit_core.remove_repo(tk_root)
    files.delete(tk_one)
    files.delete(tk_two)
    if not files.exists(tk_keep) then
        files.write(tk_keep, "")
    end
end
test "app-lazygit: argument parsing and CLI commands persist repository state"
    import app_lazygit_core
    set cl_defaults to app_lazygit_core.parse_args([])
    expect cl_defaults.command to be "tui"
    expect cl_defaults.has_command to be no
    expect cl_defaults.repo to be "."
    expect cl_defaults.page_size to be 12
    expect cl_defaults.help to be no
    expect cl_defaults.once to be no
    expect cl_defaults.json to be no
    set cl_options to app_lazygit_core.parse_args(["--repo", "/tmp/r", "--once", "--json", "--page-size", "3", "status"])
    expect cl_options.repo to be "/tmp/r"
    expect cl_options.once to be yes
    expect cl_options.json to be yes
    expect cl_options.page_size to be 3
    expect cl_options.command to be "status"
    expect cl_options.has_command to be yes
    set cl_equals to app_lazygit_core.parse_args(["--base=abc", "--message=hi", "rebase"])
    expect cl_equals.base to be "abc"
    expect cl_equals.message to be "hi"
    set cl_short to app_lazygit_core.parse_args(["-C", "/tmp/x", "commit", "-m", "hello", "--author", "Ada"])
    expect cl_short.repo to be "/tmp/x"
    expect cl_short.command to be "commit"
    expect cl_short.message to be "hello"
    expect cl_short.author to be "Ada"
    expect app_lazygit_core.parse_args(["-h"]).help to be yes
    expect length(app_lazygit_core.parse_args(["--message"]).errors) to be 1
    expect length(app_lazygit_core.parse_args(["--bogus"]).unknown) to be 1
    set cl_root to "/tmp/app-lazygit-test-cli"
    app_lazygit_core.remove_repo(cl_root)
    set cl_help to app_lazygit_core.run_cli(app_lazygit_core.parse_args(["--help"]))
    expect cl_help.ok to be yes
    expect contains(cl_help.output, "app-lazygit") to be yes
    set cl_version to app_lazygit_core.run_cli(app_lazygit_core.parse_args(["--version"]))
    expect cl_version.output to be "app-lazygit 0.1.0"
    set cl_unknown_option to app_lazygit_core.run_cli(app_lazygit_core.parse_args(["--bogus"]))
    expect cl_unknown_option.ok to be no
    set cl_init to app_lazygit_core.run_cli(app_lazygit_core.parse_args(["--repo", cl_root, "init"]))
    expect cl_init.ok to be yes
    expect cl_init.changed to be yes
    expect contains(cl_init.output, "Initialized") to be yes
    set cl_init_again to app_lazygit_core.run_cli(app_lazygit_core.parse_args(["--repo", cl_root, "init"]))
    expect cl_init_again.changed to be no
    set cl_repo to app_lazygit_core.load_repo(cl_root).repo
    set cl_repo to app_lazygit_core.stage_blob(cl_repo, "a.txt", "one\n", "100644").repo
    app_lazygit_core.save_repo(cl_repo)
    set cl_commit_one to app_lazygit_core.run_cli(app_lazygit_core.parse_args(["--repo", cl_root, "commit", "-m", "first"]))
    expect cl_commit_one.ok to be yes
    expect contains(cl_commit_one.output, "first") to be yes
    set cl_repo to app_lazygit_core.load_repo(cl_root).repo
    set cl_repo to app_lazygit_core.stage_blob(cl_repo, "a.txt", "two\n", "100644").repo
    app_lazygit_core.save_repo(cl_repo)
    set cl_commit_two to app_lazygit_core.run_cli(app_lazygit_core.parse_args(["--repo", cl_root, "commit", "-m", "second"]))
    expect cl_commit_two.ok to be yes
    set cl_status to app_lazygit_core.run_cli(app_lazygit_core.parse_args(["--repo", cl_root, "status"]))
    expect cl_status.ok to be yes
    expect contains(cl_status.output, "working tree clean") to be yes
    set cl_status_json to app_lazygit_core.run_cli(app_lazygit_core.parse_args(["--repo", cl_root, "status", "--json"]))
    expect contains(cl_status_json.output, "\"clean\": true") to be yes
    set cl_log to app_lazygit_core.run_cli(app_lazygit_core.parse_args(["--repo", cl_root, "log"]))
    expect contains(cl_log.output, "second") to be yes
    expect contains(cl_log.output, "first") to be yes
    set cl_graph_json to app_lazygit_core.run_cli(app_lazygit_core.parse_args(["--repo", cl_root, "graph", "--json"]))
    expect contains(cl_graph_json.output, "second") to be yes
    set cl_branches to app_lazygit_core.run_cli(app_lazygit_core.parse_args(["--repo", cl_root, "branches"]))
    expect contains(cl_branches.output, "* main") to be yes
    set cl_new_branch to app_lazygit_core.run_cli(app_lazygit_core.parse_args(["--repo", cl_root, "branch", "feature"]))
    expect cl_new_branch.ok to be yes
    set cl_checkout to app_lazygit_core.run_cli(app_lazygit_core.parse_args(["--repo", cl_root, "checkout", "feature"]))
    expect cl_checkout.ok to be yes
    expect app_lazygit_core.head_ref(app_lazygit_core.load_repo(cl_root).repo) to be "refs/heads/feature"
    set cl_reloaded to app_lazygit_core.load_repo(cl_root).repo
    set cl_graph to app_lazygit_core.build_graph(cl_reloaded)
    set cl_first_id to cl_graph.nodes[length(cl_graph.nodes) - 1].id
    set cl_todo_bad to app_lazygit_core.run_cli(app_lazygit_core.parse_args(["--repo", cl_root, "todo", "--base", "zzzz"]))
    expect cl_todo_bad.ok to be no
    set cl_todo to app_lazygit_core.run_cli(app_lazygit_core.parse_args(["--repo", cl_root, "todo", "--base", app_lazygit_core.short_id(cl_first_id)]))
    expect cl_todo.ok to be yes
    expect contains(cl_todo.output, "second") to be yes
    set cl_rebase to app_lazygit_core.run_cli(app_lazygit_core.parse_args(["--repo", cl_root, "rebase", "--base", app_lazygit_core.short_id(cl_first_id)]))
    expect cl_rebase.ok to be yes
    expect contains(cl_rebase.output, "Rebase complete") to be yes
    set cl_continue to app_lazygit_core.run_cli(app_lazygit_core.parse_args(["--repo", cl_root, "continue"]))
    expect cl_continue.ok to be no
    set cl_abort to app_lazygit_core.run_cli(app_lazygit_core.parse_args(["--repo", cl_root, "abort"]))
    expect cl_abort.ok to be no
    set cl_stage_missing to app_lazygit_core.run_cli(app_lazygit_core.parse_args(["--repo", cl_root, "stage", "ghost.txt"]))
    expect cl_stage_missing.ok to be no
    expect contains(cl_stage_missing.message, "File not found") to be yes
    set cl_stage_all to app_lazygit_core.run_cli(app_lazygit_core.parse_args(["--repo", cl_root, "stage-all"]))
    expect cl_stage_all.ok to be no
    expect contains(cl_stage_all.message, "Work tree") to be yes
    set cl_unstage_all to app_lazygit_core.run_cli(app_lazygit_core.parse_args(["--repo", cl_root, "unstage-all"]))
    expect cl_unstage_all.ok to be yes
    set cl_unknown_command to app_lazygit_core.run_cli(app_lazygit_core.parse_args(["--repo", cl_root, "frobnicate"]))
    expect cl_unknown_command.ok to be no
    expect contains(cl_unknown_command.message, "Unknown command") to be yes
    app_lazygit_core.remove_repo(cl_root)
end
test "app-lazygit: fsck verifies objects refs index and rebase state"
    import app_lazygit_core
    set fc_root to "/tmp/app-lazygit-test-fsck"
    app_lazygit_core.remove_repo(fc_root)
    set fc_repo to app_lazygit_core.init_repo(fc_root).repo
    set fc_empty to app_lazygit_core.fsck_repo(fc_repo)
    expect fc_empty.ok to be yes
    set fc_blob to app_lazygit_core.write_blob(fc_repo, "fsck\n")
    set fc_repo to fc_blob.repo
    set fc_tree to app_lazygit_core.write_tree(fc_repo, [{path: "f.txt", mode: "100644", id: fc_blob.id}])
    set fc_repo to fc_tree.repo
    set fc_commit to app_lazygit_core.write_commit(fc_repo, fc_tree.id, [], "Ada", "fsck base", 1000)
    set fc_repo to fc_commit.repo
    set fc_repo to app_lazygit_core.ref_set(fc_repo, "refs/heads/main", fc_commit.id).repo
    set fc_repo to app_lazygit_core.update_head(fc_repo, fc_commit.id).repo
    set fc_repo.index to fc_tree.entries
    set fc_healthy to app_lazygit_core.fsck_repo(fc_repo)
    expect fc_healthy.ok to be yes
    expect fc_healthy.objects to be 3
    expect fc_healthy.refs to be 1
    expect fc_healthy.index to be 1
    expect length(fc_healthy.issues) to be 0
    set fc_saved to app_lazygit_core.save_repo(fc_repo)
    expect fc_saved.ok to be yes
    expect files.exists(fc_repo.paths.objects_path + ".tmp") to be no
    set fc_loaded to app_lazygit_core.load_repo(fc_root)
    expect app_lazygit_core.fsck_repo(fc_loaded.repo).ok to be yes
    set fc_dangling to app_lazygit_core.ref_set(fc_repo, "refs/heads/ghost", "deadbeef")
    set fc_bad_ref to app_lazygit_core.fsck_repo(fc_dangling.repo)
    expect fc_bad_ref.ok to be no
    expect contains(join(fc_bad_ref.issues, "\n"), "missing commit") to be yes
    set fc_bad_index_repo to app_lazygit_core.new_repo(fc_root)
    set fc_bad_index_repo.objects to fc_repo.objects
    set fc_bad_index_repo.refs to fc_repo.refs
    set fc_bad_index_repo.head to fc_repo.head
    set fc_bad_index_repo.index to [{path: "f.txt", mode: "100644", id: "deadbeef"}]
    set fc_bad_index to app_lazygit_core.fsck_repo(fc_bad_index_repo)
    expect fc_bad_index.ok to be no
    expect contains(join(fc_bad_index.issues, "\n"), "Index references a missing blob") to be yes
    set fc_bad_object_repo to app_lazygit_core.new_repo(fc_root)
    set fc_bad_object_repo.objects to push(fc_repo.objects, {id: "000000", obj: {type: "blob", content: "x"}})
    set fc_bad_object_repo.refs to fc_repo.refs
    set fc_bad_object_repo.index to []
    set fc_bad_object to app_lazygit_core.fsck_repo(fc_bad_object_repo)
    expect fc_bad_object.ok to be no
    expect contains(join(fc_bad_object.issues, "\n"), "id mismatch") to be yes
    set fc_ghost_tree_obj to {type: "tree", entries: [{path: "ghost.txt", mode: "100644", id: "deadbeef"}]}
    set fc_ghost_tree_repo to app_lazygit_core.new_repo(fc_root)
    set fc_ghost_tree_repo.objects to push(fc_repo.objects, {id: app_lazygit_core.object_id(fc_ghost_tree_obj), obj: fc_ghost_tree_obj})
    set fc_ghost_tree_repo.refs to []
    set fc_ghost_tree_repo.index to []
    set fc_ghost_tree to app_lazygit_core.fsck_repo(fc_ghost_tree_repo)
    expect fc_ghost_tree.ok to be no
    expect contains(join(fc_ghost_tree.issues, "\n"), "references missing blob") to be yes
    app_lazygit_core.remove_repo(fc_root)
end
test "app-lazygit: branch deletion protects HEAD and supports force"
    import app_lazygit_core
    set bd_root to "/tmp/app-lazygit-test-branch-delete"
    app_lazygit_core.remove_repo(bd_root)
    set bd_repo to app_lazygit_core.init_repo(bd_root).repo
    set bd_blob to app_lazygit_core.write_blob(bd_repo, "bd\n")
    set bd_repo to bd_blob.repo
    set bd_tree to app_lazygit_core.write_tree(bd_repo, [{path: "bd.txt", mode: "100644", id: bd_blob.id}])
    set bd_repo to bd_tree.repo
    set bd_commit to app_lazygit_core.write_commit(bd_repo, bd_tree.id, [], "Ada", "bd base", 1000)
    set bd_repo to bd_commit.repo
    set bd_repo to app_lazygit_core.ref_set(bd_repo, "refs/heads/main", bd_commit.id).repo
    set bd_repo to app_lazygit_core.update_head(bd_repo, bd_commit.id).repo
    set bd_repo to app_lazygit_core.create_branch(bd_repo, "feature").repo
    set bd_protected to app_lazygit_core.delete_branch(bd_repo, "main", no)
    expect bd_protected.ok to be no
    expect contains(bd_protected.message, "checked out branch") to be yes
    set bd_deleted to app_lazygit_core.delete_branch(bd_repo, "feature", no)
    expect bd_deleted.ok to be yes
    expect bd_deleted.deleted to be yes
    set bd_repo to bd_deleted.repo
    expect length(app_lazygit_core.list_branches(bd_repo)) to be 1
    expect app_lazygit_core.ref_get(bd_repo, "refs/heads/feature").id is nothing to be yes
    set bd_missing to app_lazygit_core.delete_branch(bd_repo, "feature", no)
    expect bd_missing.ok to be no
    expect contains(bd_missing.message, "Branch not found") to be yes
    expect app_lazygit_core.delete_branch(bd_repo, "", no).ok to be no
    set bd_forced to app_lazygit_core.delete_branch(bd_repo, "main", yes)
    expect bd_forced.ok to be yes
    expect app_lazygit_core.head_ref(bd_forced.repo) to be bd_commit.id
    expect app_lazygit_core.head_commit(bd_forced.repo).id to be bd_commit.id
    expect length(app_lazygit_core.list_branches(bd_forced.repo)) to be 0
    set bd_recreated to app_lazygit_core.create_branch(bd_forced.repo, "detached")
    expect bd_recreated.ok to be yes
    set bd_repo to bd_recreated.repo
    set bd_repo to app_lazygit_core.stage_blob(bd_repo, "next.txt", "after detach\n", "100644").repo
    set bd_next to app_lazygit_core.commit_index(bd_repo, "after detach", "Ada", 2000)
    expect bd_next.ok to be yes
    expect bd_next.commit.parents[0] to be bd_commit.id
    expect app_lazygit_core.fsck_repo(bd_next.repo).ok to be yes
    app_lazygit_core.remove_repo(bd_root)
end
test "app-lazygit: amend rewrites the tip while preserving parents and index"
    import app_lazygit_core
    set am_root to "/tmp/app-lazygit-test-amend"
    app_lazygit_core.remove_repo(am_root)
    set am_repo to app_lazygit_core.init_repo(am_root).repo
    expect app_lazygit_core.amend_index(am_repo, "nope", "Ada", 1).ok to be no
    set am_blob to app_lazygit_core.write_blob(am_repo, "one\n")
    set am_repo to am_blob.repo
    set am_tree to app_lazygit_core.write_tree(am_repo, [{path: "a.txt", mode: "100644", id: am_blob.id}])
    set am_repo to am_tree.repo
    set am_a to app_lazygit_core.write_commit(am_repo, am_tree.id, [], "Ada", "a", 1000)
    set am_repo to am_a.repo
    set am_repo to app_lazygit_core.ref_set(am_repo, "refs/heads/main", am_a.id).repo
    set am_repo to app_lazygit_core.update_head(am_repo, am_a.id).repo
    set am_repo.index to am_tree.entries
    set am_b_stage to app_lazygit_core.stage_blob(am_repo, "a.txt", "two\n", "100644")
    set am_repo to am_b_stage.repo
    set am_b to app_lazygit_core.commit_index(am_repo, "b", "Ada", 2000)
    expect am_b.ok to be yes
    set am_repo to am_b.repo
    expect app_lazygit_core.amend_index(am_repo, "   ", "Ada", 3000).ok to be no
    set am_stage to app_lazygit_core.stage_blob(am_repo, "a.txt", "three\n", "100644")
    set am_repo to am_stage.repo
    set am_amended to app_lazygit_core.amend_index(am_repo, "b amended", "Ada", 3000)
    expect am_amended.ok to be yes
    expect am_amended.replaced to be am_b.id
    expect am_amended.id is am_b.id to be no
    expect am_amended.commit.message to be "b amended"
    expect am_amended.commit.parents[0] to be am_a.id
    set am_repo to am_amended.repo
    expect app_lazygit_core.head_commit(am_repo).id to be am_amended.id
    expect app_lazygit_core.read_commit(am_repo, am_amended.id).commit.message to be "b amended"
    expect length(app_lazygit_core.build_graph(am_repo).nodes) to be 2
    expect app_lazygit_core.index_lookup(am_repo, "a.txt").id to be am_stage.id
    expect app_lazygit_core.fsck_repo(am_repo).ok to be yes
    app_lazygit_core.remove_repo(am_root)
end
test "app-lazygit: amend fsck and branch-delete work through CLI and line commands"
    import app_lazygit_core
    set ac_root to "/tmp/app-lazygit-test-cli-hardening"
    app_lazygit_core.remove_repo(ac_root)
    set ac_options to app_lazygit_core.parse_args(["--amend", "--force", "commit"])
    expect ac_options.amend to be yes
    expect ac_options.force to be yes
    set ac_init to app_lazygit_core.run_cli(app_lazygit_core.parse_args(["--repo", ac_root, "init"]))
    expect ac_init.ok to be yes
    set ac_repo to app_lazygit_core.load_repo(ac_root).repo
    set ac_repo to app_lazygit_core.stage_blob(ac_repo, "a.txt", "one\n", "100644").repo
    app_lazygit_core.save_repo(ac_repo)
    set ac_first to app_lazygit_core.run_cli(app_lazygit_core.parse_args(["--repo", ac_root, "commit", "-m", "first"]))
    expect ac_first.ok to be yes
    set ac_repo to app_lazygit_core.load_repo(ac_root).repo
    set ac_repo to app_lazygit_core.stage_blob(ac_repo, "a.txt", "two\n", "100644").repo
    app_lazygit_core.save_repo(ac_repo)
    set ac_amend to app_lazygit_core.run_cli(app_lazygit_core.parse_args(["--repo", ac_root, "commit", "--amend", "-m", "first amended"]))
    expect ac_amend.ok to be yes
    expect contains(ac_amend.output, "first amended") to be yes
    set ac_reloaded to app_lazygit_core.load_repo(ac_root).repo
    expect app_lazygit_core.first_line(app_lazygit_core.read_commit(ac_reloaded, app_lazygit_core.head_commit(ac_reloaded).id).commit.message) to be "first amended"
    expect length(app_lazygit_core.build_graph(ac_reloaded).nodes) to be 1
    set ac_fsck to app_lazygit_core.run_cli(app_lazygit_core.parse_args(["--repo", ac_root, "fsck"]))
    expect ac_fsck.ok to be yes
    expect contains(ac_fsck.output, "Repository OK") to be yes
    set ac_branch to app_lazygit_core.run_cli(app_lazygit_core.parse_args(["--repo", ac_root, "branch", "feature"]))
    expect ac_branch.ok to be yes
    set ac_delete to app_lazygit_core.run_cli(app_lazygit_core.parse_args(["--repo", ac_root, "branch-delete", "feature"]))
    expect ac_delete.ok to be yes
    expect contains(ac_delete.output, "Deleted branch feature") to be yes
    set ac_delete_main to app_lazygit_core.run_cli(app_lazygit_core.parse_args(["--repo", ac_root, "branch-delete", "main"]))
    expect ac_delete_main.ok to be no
    expect contains(ac_delete_main.message, "checked out branch") to be yes
    set ac_state to app_lazygit_core.initial_state(5)
    set ac_line_amend to app_lazygit_core.apply_line(ac_reloaded, ac_state, "amend hardened message")
    expect ac_line_amend.changed to be yes
    expect contains(ac_line_amend.state.message, "Amended") to be yes
    set ac_repo to ac_line_amend.repo
    set ac_branch_two to app_lazygit_core.apply_line(ac_repo, ac_line_amend.state, "branch topic")
    expect ac_branch_two.changed to be yes
    set ac_line_delete to app_lazygit_core.apply_line(ac_branch_two.repo, ac_branch_two.state, "branch-delete topic")
    expect ac_line_delete.changed to be yes
    set ac_line_bare to app_lazygit_core.apply_line(ac_branch_two.repo, ac_branch_two.state, "amend")
    expect ac_line_bare.changed to be no
    expect contains(ac_line_bare.state.message, "Amend needs a message") to be yes
    app_lazygit_core.remove_repo(ac_root)
end
test "app-lazygit: rebase rejects bases that are not on the first-parent chain"
    import app_lazygit_core
    set an_root to "/tmp/app-lazygit-test-ancestor"
    app_lazygit_core.remove_repo(an_root)
    set an_repo to app_lazygit_core.init_repo(an_root).repo
    set an_blob to app_lazygit_core.write_blob(an_repo, "an\n")
    set an_repo to an_blob.repo
    set an_tree to app_lazygit_core.write_tree(an_repo, [{path: "an.txt", mode: "100644", id: an_blob.id}])
    set an_repo to an_tree.repo
    set an_a to app_lazygit_core.write_commit(an_repo, an_tree.id, [], "Ada", "a", 1000)
    set an_repo to an_a.repo
    set an_b to app_lazygit_core.write_commit(an_repo, an_tree.id, [an_a.id], "Ada", "b", 2000)
    set an_repo to an_b.repo
    set an_orphan to app_lazygit_core.write_commit(an_repo, an_tree.id, [], "Ada", "orphan", 1500)
    set an_repo to an_orphan.repo
    set an_repo to app_lazygit_core.ref_set(an_repo, "refs/heads/main", an_b.id).repo
    set an_repo to app_lazygit_core.update_head(an_repo, an_b.id).repo
    expect app_lazygit_core.is_ancestor(an_repo, an_a.id, an_b.id) to be yes
    expect app_lazygit_core.is_ancestor(an_repo, an_b.id, an_a.id) to be no
    expect app_lazygit_core.is_ancestor(an_repo, an_orphan.id, an_b.id) to be no
    set an_bad_plan to app_lazygit_core.plan_rebase(an_repo, an_orphan.id, [{action: "pick", id: an_b.id, message: "", hash: "", line: 1}])
    expect an_bad_plan.ok to be no
    expect contains(an_bad_plan.message, "not an ancestor") to be yes
    set an_bad_run to app_lazygit_core.execute_rebase(an_repo, app_lazygit_core.short_id(an_orphan.id), "pick " + app_lazygit_core.short_id(an_b.id), "", "Ada", 4000)
    expect an_bad_run.ok to be no
    expect contains(an_bad_run.message, "not an ancestor") to be yes
    app_lazygit_core.remove_repo(an_root)
end
test "app-lazygit: space and named keys both stage through the TUI"
    import app_lazygit_core
    set sp_root to "tests/fixtures/wt1"
    set sp_one to "tests/fixtures/wt1/space-one.txt"
    set sp_two to "tests/fixtures/wt1/space-two.txt"
    set sp_keep to "tests/fixtures/wt1/.keep"
    set sp_stale_one to "tests/fixtures/wt1/one.txt"
    set sp_stale_two to "tests/fixtures/wt1/sub-two.txt"
    if files.exists(sp_keep) then
        files.delete(sp_keep)
    end
    if files.exists(sp_one) then
        files.delete(sp_one)
    end
    if files.exists(sp_two) then
        files.delete(sp_two)
    end
    if files.exists(sp_stale_one) then
        files.delete(sp_stale_one)
    end
    if files.exists(sp_stale_two) then
        files.delete(sp_stale_two)
    end
    app_lazygit_core.remove_repo(sp_root)
    set sp_repo to app_lazygit_core.init_repo(sp_root).repo
    files.write(sp_one, "one\n")
    files.write(sp_two, "two\n")
    set sp_repo to app_lazygit_core.load_repo(sp_root).repo
    set sp_state to app_lazygit_core.initial_state(5)
    expect length(app_lazygit_core.status_rows(sp_repo)) to be 2
    expect app_lazygit_core.normalize_key(" ") to be "space"
    expect app_lazygit_core.normalize_key("  j  ") to be "j"
    set sp_space to app_lazygit_core.apply_key(sp_repo, sp_state, " ")
    expect sp_space.changed to be yes
    expect length(app_lazygit_core.status(sp_space.repo).staged) to be 1
    set sp_move to app_lazygit_core.apply_key(sp_space.repo, sp_space.state, "j")
    set sp_named to app_lazygit_core.apply_key(sp_move.repo, sp_move.state, "space")
    expect sp_named.changed to be yes
    expect length(app_lazygit_core.status(sp_named.repo).staged) to be 2
    app_lazygit_core.remove_repo(sp_root)
    files.delete(sp_one)
    files.delete(sp_two)
    if not files.exists(sp_keep) then
        files.write(sp_keep, "")
    end
end
test "app-lazygit: path and mode validation blocks traversal and unsupported modes"
    import app_lazygit_core
    set pv_ok to app_lazygit_core.safe_repo_path("  src/a.txt  ")
    expect pv_ok.ok to be yes
    expect pv_ok.path to be "src/a.txt"
    expect app_lazygit_core.safe_repo_path("").ok to be no
    expect app_lazygit_core.safe_repo_path(nothing).ok to be no
    expect app_lazygit_core.safe_repo_path(5).ok to be no
    expect app_lazygit_core.safe_repo_path("/abs").ok to be no
    expect app_lazygit_core.safe_repo_path("dir/").ok to be no
    expect contains(app_lazygit_core.safe_repo_path("../escape").message, "dot segments") to be yes
    expect contains(app_lazygit_core.safe_repo_path("a/../b").message, "dot segments") to be yes
    expect contains(app_lazygit_core.safe_repo_path("./a").message, "dot segments") to be yes
    expect contains(app_lazygit_core.safe_repo_path("a//b").message, "empty segments") to be yes
    expect contains(app_lazygit_core.safe_repo_path("a\\b").message, "forward slashes") to be yes
    expect app_lazygit_core.mode_valid("100644") to be yes
    expect app_lazygit_core.mode_valid("100755") to be yes
    expect app_lazygit_core.mode_valid("120000") to be no
    expect app_lazygit_core.mode_valid("040000") to be no
    expect app_lazygit_core.mode_valid(100644) to be no
    expect app_lazygit_core.tree_entry_valid({path: "a", mode: "120000", id: "abc"}).ok to be no
    expect app_lazygit_core.normalize_tree_entry({path: "a", mode: "120000", id: "abc"}).ok to be no
    set pv_root to "/tmp/app-lazygit-test-path"
    app_lazygit_core.remove_repo(pv_root)
    set pv_repo to app_lazygit_core.init_repo(pv_root).repo
    expect app_lazygit_core.stage_blob(pv_repo, "../escape.txt", "x\n", "100644").ok to be no
    expect app_lazygit_core.stage_blob(pv_repo, "a/../b.txt", "x\n", "100644").ok to be no
    expect app_lazygit_core.stage_blob(pv_repo, "/abs.txt", "x\n", "100644").ok to be no
    expect app_lazygit_core.stage_blob(pv_repo, "a//b.txt", "x\n", "100644").ok to be no
    expect app_lazygit_core.stage_blob(pv_repo, "a.txt", "x\n", "120000").ok to be no
    set pv_trimmed to app_lazygit_core.stage_blob(pv_repo, "  a.txt  ", "x\n", "100644")
    expect pv_trimmed.ok to be yes
    expect pv_trimmed.entry.path to be "a.txt"
    set pv_repo to pv_trimmed.repo
    set pv_exec to app_lazygit_core.stage_blob(pv_repo, "run.sh", "#!/bin/sh\n", "100755")
    expect pv_exec.ok to be yes
    expect pv_exec.entry.mode to be "100755"
    set pv_escape to app_lazygit_core.stage_file(pv_repo, "../escape.txt")
    expect pv_escape.ok to be no
    expect contains(pv_escape.message, "dot segments") to be yes
    set pv_evil_repo to app_lazygit_core.init_repo(pv_root).repo
    set pv_evil_blob to app_lazygit_core.write_blob(pv_evil_repo, "evil\n")
    set pv_evil_repo to pv_evil_blob.repo
    set pv_evil_repo.index to [{path: "../evil.txt", mode: "100644", id: pv_evil_blob.id}]
    set pv_evil_commit to app_lazygit_core.commit_index(pv_evil_repo, "evil", "Ada", 1)
    expect pv_evil_commit.ok to be no
    set pv_bad_mode_repo to app_lazygit_core.init_repo(pv_root).repo
    set pv_bad_mode_blob to app_lazygit_core.write_blob(pv_bad_mode_repo, "mode\n")
    set pv_bad_mode_repo to pv_bad_mode_blob.repo
    set pv_bad_mode_repo.index to [{path: "m.txt", mode: "120000", id: pv_bad_mode_blob.id}]
    expect app_lazygit_core.commit_index(pv_bad_mode_repo, "mode", "Ada", 2).ok to be no
    app_lazygit_core.remove_repo(pv_root)
end
test "app-lazygit: branch names are validated and unmerged branches need force"
    import app_lazygit_core
    expect app_lazygit_core.valid_branch_name("feature/x-1.2").ok to be yes
    expect app_lazygit_core.valid_branch_name("  main  ").name to be "main"
    expect app_lazygit_core.valid_branch_name("").ok to be no
    expect app_lazygit_core.valid_branch_name("bad name").ok to be no
    expect app_lazygit_core.valid_branch_name("-bad").ok to be no
    expect app_lazygit_core.valid_branch_name("/bad").ok to be no
    expect app_lazygit_core.valid_branch_name("bad/").ok to be no
    expect app_lazygit_core.valid_branch_name("a..b").ok to be no
    expect app_lazygit_core.valid_branch_name("a//b").ok to be no
    expect app_lazygit_core.valid_branch_name("a@{b").ok to be no
    expect app_lazygit_core.valid_branch_name("topic.lock").ok to be no
    expect app_lazygit_core.valid_branch_name("topic.").ok to be no
    expect app_lazygit_core.valid_branch_name("a~b").ok to be no
    expect app_lazygit_core.valid_branch_name("a^b").ok to be no
    expect app_lazygit_core.valid_branch_name("a:b").ok to be no
    expect app_lazygit_core.valid_branch_name("a?b").ok to be no
    expect app_lazygit_core.valid_branch_name("a*b").ok to be no
    expect app_lazygit_core.valid_branch_name("a[b").ok to be no
    expect app_lazygit_core.valid_branch_name("a\\b").ok to be no
    set bn_root to "/tmp/app-lazygit-test-unmerged"
    app_lazygit_core.remove_repo(bn_root)
    set bn_repo to app_lazygit_core.init_repo(bn_root).repo
    set bn_blob to app_lazygit_core.write_blob(bn_repo, "u\n")
    set bn_repo to bn_blob.repo
    set bn_tree to app_lazygit_core.write_tree(bn_repo, [{path: "u.txt", mode: "100644", id: bn_blob.id}])
    set bn_repo to bn_tree.repo
    set bn_a to app_lazygit_core.write_commit(bn_repo, bn_tree.id, [], "Ada", "a", 1000)
    set bn_repo to bn_a.repo
    set bn_repo to app_lazygit_core.ref_set(bn_repo, "refs/heads/main", bn_a.id).repo
    set bn_repo to app_lazygit_core.update_head(bn_repo, bn_a.id).repo
    expect app_lazygit_core.create_branch(bn_repo, "a..b").ok to be no
    set bn_repo to app_lazygit_core.create_branch(bn_repo, "side").repo
    set bn_b to app_lazygit_core.write_commit(bn_repo, bn_tree.id, [bn_a.id], "Ada", "b", 2000)
    set bn_repo to bn_b.repo
    set bn_repo to app_lazygit_core.ref_set(bn_repo, "refs/heads/main", bn_b.id).repo
    set bn_repo to app_lazygit_core.update_head(bn_repo, bn_b.id).repo
    set bn_c to app_lazygit_core.write_commit(bn_repo, bn_tree.id, [bn_a.id], "Ada", "c", 3000)
    set bn_repo to bn_c.repo
    set bn_repo to app_lazygit_core.ref_set(bn_repo, "refs/heads/side", bn_c.id).repo
    set bn_unmerged to app_lazygit_core.delete_branch(bn_repo, "side", no)
    expect bn_unmerged.ok to be no
    expect contains(bn_unmerged.message, "not fully merged") to be yes
    set bn_forced to app_lazygit_core.delete_branch(bn_repo, "side", yes)
    expect bn_forced.ok to be yes
    set bn_repo to bn_forced.repo
    expect app_lazygit_core.ref_get(bn_repo, "refs/heads/side").id is nothing to be yes
    set bn_repo to app_lazygit_core.ref_set(bn_repo, "refs/heads/side", bn_c.id).repo
    set bn_merge to app_lazygit_core.write_commit(bn_repo, bn_tree.id, [bn_b.id, bn_c.id], "Ada", "merge", 4000)
    set bn_repo to bn_merge.repo
    set bn_repo to app_lazygit_core.ref_set(bn_repo, "refs/heads/main", bn_merge.id).repo
    set bn_repo to app_lazygit_core.update_head(bn_repo, bn_merge.id).repo
    expect app_lazygit_core.is_reachable(bn_repo, bn_c.id, bn_merge.id) to be yes
    set bn_merged to app_lazygit_core.delete_branch(bn_repo, "side", no)
    expect bn_merged.ok to be yes
    app_lazygit_core.remove_repo(bn_root)
end
test "app-lazygit: rebase todo rejects duplicate commits and the base commit"
    import app_lazygit_core
    set rd_root to "/tmp/app-lazygit-test-todo-guard"
    app_lazygit_core.remove_repo(rd_root)
    set rd_repo to app_lazygit_core.init_repo(rd_root).repo
    set rd_blob to app_lazygit_core.write_blob(rd_repo, "g\n")
    set rd_repo to rd_blob.repo
    set rd_tree to app_lazygit_core.write_tree(rd_repo, [{path: "g.txt", mode: "100644", id: rd_blob.id}])
    set rd_repo to rd_tree.repo
    set rd_a to app_lazygit_core.write_commit(rd_repo, rd_tree.id, [], "Ada", "a", 1000)
    set rd_repo to rd_a.repo
    set rd_b to app_lazygit_core.write_commit(rd_repo, rd_tree.id, [rd_a.id], "Ada", "b", 2000)
    set rd_repo to rd_b.repo
    set rd_c to app_lazygit_core.write_commit(rd_repo, rd_tree.id, [rd_b.id], "Ada", "c", 3000)
    set rd_repo to rd_c.repo
    set rd_repo to app_lazygit_core.ref_set(rd_repo, "refs/heads/main", rd_c.id).repo
    set rd_repo to app_lazygit_core.update_head(rd_repo, rd_c.id).repo
    set rd_dup to app_lazygit_core.plan_rebase(rd_repo, "", [{action: "pick", id: rd_a.id, message: "", hash: "", line: 1}, {action: "pick", id: rd_a.id, message: "", hash: "", line: 2}])
    expect rd_dup.ok to be no
    expect contains(rd_dup.message, "more than once") to be yes
    set rd_base to app_lazygit_core.plan_rebase(rd_repo, app_lazygit_core.short_id(rd_a.id), [{action: "pick", id: rd_a.id, message: "", hash: "", line: 1}])
    expect rd_base.ok to be no
    expect contains(rd_base.message, "base commit") to be yes
    set rd_good to app_lazygit_core.plan_rebase(rd_repo, "", [{action: "pick", id: rd_a.id, message: "", hash: "", line: 1}, {action: "pick", id: rd_b.id, message: "", hash: "", line: 2}])
    expect rd_good.ok to be yes
    expect length(rd_good.groups) to be 2
    set rd_exec to app_lazygit_core.execute_rebase(rd_repo, "", "pick " + app_lazygit_core.short_id(rd_a.id) + "\npick " + app_lazygit_core.short_id(rd_a.id), "", "Ada", 9000)
    expect rd_exec.ok to be no
    expect contains(rd_exec.message, "more than once") to be yes
    app_lazygit_core.remove_repo(rd_root)
end
test "app-lazygit: load rejects corrupt refs and index and normalizes rebase state"
    import app_lazygit_core
    set lc_root to "/tmp/app-lazygit-test-load-guard"
    app_lazygit_core.remove_repo(lc_root)
    set lc_repo to app_lazygit_core.init_repo(lc_root).repo
    set lc_paths to lc_repo.paths
    files.write(lc_paths.refs_path, "[5]")
    set lc_bad_ref to app_lazygit_core.load_repo(lc_root)
    expect lc_bad_ref.ok to be no
    expect contains(lc_bad_ref.message, "Invalid refs file") to be yes
    files.write(lc_paths.refs_path, "[{\"name\": \"refs/heads/main\", \"id\": \"abc\"}, {\"name\": \"refs/heads/main\", \"id\": \"def\"}]")
    set lc_dup_ref to app_lazygit_core.load_repo(lc_root)
    expect lc_dup_ref.ok to be no
    expect contains(lc_dup_ref.message, "duplicate name") to be yes
    files.write(lc_paths.refs_path, "[]")
    files.write(lc_paths.index_path, "[{\"path\": \"a\", \"mode\": \"999999\", \"id\": \"abc\"}]")
    set lc_bad_mode to app_lazygit_core.load_repo(lc_root)
    expect lc_bad_mode.ok to be no
    expect contains(lc_bad_mode.message, "Invalid index file") to be yes
    files.write(lc_paths.index_path, "[{\"path\": \"a\", \"mode\": \"100644\", \"id\": \"abc\"}, {\"path\": \"a\", \"mode\": \"100644\", \"id\": \"def\"}]")
    set lc_dup_index to app_lazygit_core.load_repo(lc_root)
    expect lc_dup_index.ok to be no
    expect contains(lc_dup_index.message, "duplicate path") to be yes
    files.write(lc_paths.index_path, "[]")
    files.write(lc_paths.rebase_path, "[1, 2]")
    set lc_loaded to app_lazygit_core.load_repo(lc_root)
    expect lc_loaded.ok to be yes
    expect lc_loaded.repo.rebase.active to be no
    expect lc_loaded.repo.rebase.paused to be no
    set lc_default to app_lazygit_core.normalize_rebase_state(nothing)
    expect lc_default.active to be no
    expect length(lc_default.mapping) to be 0
    expect length(lc_default.todo) to be 0
    set lc_record to app_lazygit_core.normalize_rebase_state({active: yes, ref: "refs/heads/main", step: 2.9, todo: [], mapping: [], message: "paused"})
    expect lc_record.active to be yes
    expect lc_record.ref to be "refs/heads/main"
    expect lc_record.step to be 2
    expect lc_record.message to be "paused"
    app_lazygit_core.remove_repo(lc_root)
end
test "app-lazygit: fsck flags malformed and duplicate refs and index entries"
    import app_lazygit_core
    set fg_root to "/tmp/app-lazygit-test-fsck-guard"
    app_lazygit_core.remove_repo(fg_root)
    set fg_repo to app_lazygit_core.init_repo(fg_root).repo
    set fg_blob to app_lazygit_core.write_blob(fg_repo, "fg\n")
    set fg_repo to fg_blob.repo
    set fg_tree to app_lazygit_core.write_tree(fg_repo, [{path: "f.txt", mode: "100644", id: fg_blob.id}])
    set fg_repo to fg_tree.repo
    set fg_commit to app_lazygit_core.write_commit(fg_repo, fg_tree.id, [], "Ada", "base", 1000)
    set fg_repo to fg_commit.repo
    set fg_repo to app_lazygit_core.ref_set(fg_repo, "refs/heads/main", fg_commit.id).repo
    set fg_repo to app_lazygit_core.update_head(fg_repo, fg_commit.id).repo
    expect app_lazygit_core.fsck_repo(fg_repo).ok to be yes
    set fg_dup_ref_repo to fg_repo
    set fg_dup_ref_repo.refs to [{name: "refs/heads/main", id: fg_commit.id}, {name: "refs/heads/main", id: fg_commit.id}]
    set fg_dup_ref to app_lazygit_core.fsck_repo(fg_dup_ref_repo)
    expect fg_dup_ref.ok to be no
    expect contains(join(fg_dup_ref.issues, "\n"), "Duplicate ref name") to be yes
    set fg_bad_ref_repo to fg_repo
    set fg_bad_ref_repo.refs to [{name: "refs/heads/main", id: fg_commit.id}, 5]
    set fg_bad_ref to app_lazygit_core.fsck_repo(fg_bad_ref_repo)
    expect fg_bad_ref.ok to be no
    expect contains(join(fg_bad_ref.issues, "\n"), "Invalid ref entry") to be yes
    set fg_dup_index_repo to fg_repo
    set fg_dup_index_repo.index to [{path: "f.txt", mode: "100644", id: fg_blob.id}, {path: "f.txt", mode: "100644", id: fg_blob.id}]
    set fg_dup_index to app_lazygit_core.fsck_repo(fg_dup_index_repo)
    expect fg_dup_index.ok to be no
    expect contains(join(fg_dup_index.issues, "\n"), "Duplicate index path") to be yes
    set fg_bad_todo_repo to fg_repo
    set fg_bad_todo_repo.rebase to {active: yes, ref: "refs/heads/main", original_head: fg_commit.id, base: "", head: fg_commit.id, paused: no, step: 1, mapping: [], todo: [5], message: ""}
    set fg_bad_todo to app_lazygit_core.fsck_repo(fg_bad_todo_repo)
    expect fg_bad_todo.ok to be no
    expect contains(join(fg_bad_todo.issues, "\n"), "Rebase todo entry must be an object") to be yes
    app_lazygit_core.remove_repo(fg_root)
end
test "app-lazygit: TUI windowing keeps the selection visible within page size"
    import app_lazygit_core
    set tw_far to app_lazygit_core.window_range(9, 10, 3)
    expect tw_far.start to be 7
    expect tw_far.finish to be 10
    set tw_mid to app_lazygit_core.window_range(5, 10, 3)
    expect tw_mid.start to be 3
    expect tw_mid.finish to be 6
    set tw_top to app_lazygit_core.window_range(0, 10, 3)
    expect tw_top.start to be 0
    expect tw_top.finish to be 3
    set tw_small to app_lazygit_core.window_range(1, 2, 5)
    expect tw_small.start to be 0
    expect tw_small.finish to be 2
    set tw_empty to app_lazygit_core.window_range(3, 0, 4)
    expect tw_empty.start to be 0
    expect tw_empty.finish to be 0
    set tw_default to app_lazygit_core.window_range(4, 10, 0)
    expect tw_default.start to be 0
    expect tw_default.finish to be 10
    set tw_root to "/tmp/app-lazygit-test-window"
    app_lazygit_core.remove_repo(tw_root)
    set tw_repo to app_lazygit_core.init_repo(tw_root).repo
    set tw_blob to app_lazygit_core.write_blob(tw_repo, "w\n")
    set tw_repo to tw_blob.repo
    set tw_tree to app_lazygit_core.write_tree(tw_repo, [{path: "w.txt", mode: "100644", id: tw_blob.id}])
    set tw_repo to tw_tree.repo
    set tw_parent to nothing
    set tw_subjects to ["alpha", "bravo", "charlie", "delta", "echo", "foxtrot"]
    set tw_time to 1000
    set tw_last to nothing
    for each tw_subject in tw_subjects
        set tw_parents to []
        if tw_parent is not nothing then
            set tw_parents to [tw_parent]
        end
        set tw_written to app_lazygit_core.write_commit(tw_repo, tw_tree.id, tw_parents, "Ada", tw_subject, tw_time)
        set tw_repo to tw_written.repo
        set tw_parent to tw_written.id
        set tw_last to tw_written.id
        set tw_time to tw_time + 1000
    end
    set tw_repo to app_lazygit_core.ref_set(tw_repo, "refs/heads/main", tw_last).repo
    set tw_repo to app_lazygit_core.update_head(tw_repo, tw_last).repo
    set tw_state to app_lazygit_core.initial_state(2)
    set tw_state to app_lazygit_core.set_selected(tw_state, "commits", 5)
    set tw_panel to app_lazygit_core.render_commits_panel(tw_repo, tw_state)
    set tw_panel_text to join(tw_panel, "\n")
    expect contains(tw_panel_text, "bravo") to be yes
    expect contains(tw_panel_text, "alpha") to be yes
    expect contains(tw_panel_text, "foxtrot") to be no
    expect contains(tw_panel_text, "charlie") to be no
    set tw_screen to app_lazygit_core.render_screen(tw_repo, tw_state)
    expect contains(tw_screen, "bravo") to be yes
    expect contains(tw_screen, "foxtrot") to be no
    set tw_g to app_lazygit_core.apply_key(tw_repo, tw_state, "g")
    expect tw_g.state.commit_selected to be 0
    set tw_g_panel to app_lazygit_core.render_commits_panel(tw_g.repo, tw_g.state)
    expect contains(join(tw_g_panel, "\n"), "foxtrot") to be yes
    expect contains(join(tw_g_panel, "\n"), "alpha") to be no
    app_lazygit_core.remove_repo(tw_root)
end
test "app-lazygit: CLI enforces path safety and merge-aware branch deletion"
    import app_lazygit_core
    set cg_root to "tests/fixtures/wt1"
    app_lazygit_core.remove_repo(cg_root)
    set cg_repo to app_lazygit_core.init_repo(cg_root).repo
    set cg_blob to app_lazygit_core.write_blob(cg_repo, "cg\n")
    set cg_repo to cg_blob.repo
    set cg_tree to app_lazygit_core.write_tree(cg_repo, [{path: "cg.txt", mode: "100644", id: cg_blob.id}])
    set cg_repo to cg_tree.repo
    set cg_a to app_lazygit_core.write_commit(cg_repo, cg_tree.id, [], "Ada", "a", 1000)
    set cg_repo to cg_a.repo
    set cg_repo to app_lazygit_core.ref_set(cg_repo, "refs/heads/main", cg_a.id).repo
    set cg_repo to app_lazygit_core.update_head(cg_repo, cg_a.id).repo
    set cg_repo to app_lazygit_core.create_branch(cg_repo, "side").repo
    set cg_b to app_lazygit_core.write_commit(cg_repo, cg_tree.id, [cg_a.id], "Ada", "b", 2000)
    set cg_repo to cg_b.repo
    set cg_repo to app_lazygit_core.ref_set(cg_repo, "refs/heads/main", cg_b.id).repo
    set cg_repo to app_lazygit_core.update_head(cg_repo, cg_b.id).repo
    set cg_c to app_lazygit_core.write_commit(cg_repo, cg_tree.id, [cg_a.id], "Ada", "c", 3000)
    set cg_repo to cg_c.repo
    set cg_repo to app_lazygit_core.ref_set(cg_repo, "refs/heads/side", cg_c.id).repo
    app_lazygit_core.save_repo(cg_repo)
    set cg_traversal to app_lazygit_core.run_cli(app_lazygit_core.parse_args(["--repo", cg_root, "stage", "../escape.txt"]))
    expect cg_traversal.ok to be no
    expect contains(cg_traversal.message, "dot segments") to be yes
    set cg_unmerged to app_lazygit_core.run_cli(app_lazygit_core.parse_args(["--repo", cg_root, "branch-delete", "side"]))
    expect cg_unmerged.ok to be no
    expect contains(cg_unmerged.message, "not fully merged") to be yes
    set cg_forced to app_lazygit_core.run_cli(app_lazygit_core.parse_args(["--repo", cg_root, "branch-delete", "side", "--force"]))
    expect cg_forced.ok to be yes
    expect contains(cg_forced.output, "Deleted branch side") to be yes
    set cg_reloaded to app_lazygit_core.load_repo(cg_root).repo
    expect app_lazygit_core.ref_get(cg_reloaded, "refs/heads/side").id is nothing to be yes
    expect app_lazygit_core.fsck_repo(cg_reloaded).ok to be yes
    app_lazygit_core.remove_repo(cg_root)
end
test "app-lazygit: hidden files and directories are tracked and stage-all includes them"
    import app_lazygit_core
    set hd_root to "tests/fixtures/hidden"
    set hd_env to "tests/fixtures/hidden/.env"
    set hd_ignore to "tests/fixtures/hidden/.gitignore"
    set hd_inner to "tests/fixtures/hidden/.hidden-dir/inner.txt"
    set hd_keep to "tests/fixtures/hidden/.hidden-dir/.keep"
    if files.exists(hd_env) then
        files.delete(hd_env)
    end
    if files.exists(hd_ignore) then
        files.delete(hd_ignore)
    end
    if files.exists(hd_inner) then
        files.delete(hd_inner)
    end
    app_lazygit_core.remove_repo(hd_root)
    set hd_repo to app_lazygit_core.init_repo(hd_root).repo
    files.write(hd_env, "SECRET=1\n")
    files.write(hd_ignore, "*.tmp\n")
    files.write(hd_inner, "hidden\n")
    set hd_repo to app_lazygit_core.load_repo(hd_root).repo
    set hd_status to app_lazygit_core.status(hd_repo)
    expect contains(hd_status.untracked, ".env") to be yes
    expect contains(hd_status.untracked, ".gitignore") to be yes
    expect contains(hd_status.untracked, ".hidden-dir/inner.txt") to be yes
    set hd_explicit to app_lazygit_core.stage_file(hd_repo, ".env")
    expect hd_explicit.ok to be yes
    app_lazygit_core.save_repo(hd_explicit.repo)
    set hd_reloaded to app_lazygit_core.load_repo(hd_root).repo
    set hd_reloaded_status to app_lazygit_core.status(hd_reloaded)
    expect length(hd_reloaded_status.unstaged) to be 0
    expect hd_reloaded_status.staged[0].path to be ".env"
    set hd_all to app_lazygit_core.stage_all(hd_reloaded)
    expect hd_all.ok to be yes
    expect hd_all.count to be 4
    expect app_lazygit_core.index_lookup(hd_all.repo, ".env").id is nothing to be no
    set hd_commit to app_lazygit_core.commit_index(hd_all.repo, "hidden files", "Ada", 1000)
    expect hd_commit.ok to be yes
    app_lazygit_core.save_repo(hd_commit.repo)
    set hd_after to app_lazygit_core.load_repo(hd_root).repo
    expect app_lazygit_core.status(hd_after).clean to be yes
    set hd_restage to app_lazygit_core.stage_all(hd_after)
    expect hd_restage.count to be 4
    expect app_lazygit_core.status(hd_restage.repo).clean to be yes
    app_lazygit_core.remove_repo(hd_root)
    files.delete(hd_env)
    files.delete(hd_ignore)
    files.delete(hd_inner)
    if not files.exists(hd_keep) then
        files.write(hd_keep, "")
    end
end
test "app-lazygit: checkout rejects blobs and resolves short commit ids"
    import app_lazygit_core
    set co_root to "/tmp/app-lazygit-test-checkout-validation"
    app_lazygit_core.remove_repo(co_root)
    set co_repo to app_lazygit_core.init_repo(co_root).repo
    set co_blob to app_lazygit_core.write_blob(co_repo, "checkout\n")
    set co_repo to co_blob.repo
    set co_tree to app_lazygit_core.write_tree(co_repo, [{path: "f.txt", mode: "100644", id: co_blob.id}])
    set co_repo to co_tree.repo
    set co_commit to app_lazygit_core.write_commit(co_repo, co_tree.id, [], "Ada", "checkout base", 1000)
    set co_repo to co_commit.repo
    set co_repo to app_lazygit_core.ref_set(co_repo, "refs/heads/main", co_commit.id).repo
    set co_repo to app_lazygit_core.update_head(co_repo, co_commit.id).repo
    set co_bad_blob to app_lazygit_core.checkout_ref(co_repo, co_blob.id)
    expect co_bad_blob.ok to be no
    expect contains(co_bad_blob.message, "not a commit") to be yes
    expect app_lazygit_core.head_ref(co_repo) to be "refs/heads/main"
    expect app_lazygit_core.fsck_repo(co_repo).ok to be yes
    set co_bad_tree to app_lazygit_core.checkout_ref(co_repo, co_tree.id)
    expect co_bad_tree.ok to be no
    expect app_lazygit_core.fsck_repo(co_repo).ok to be yes
    set co_short to app_lazygit_core.checkout_ref(co_repo, app_lazygit_core.short_id(co_commit.id))
    expect co_short.ok to be yes
    expect app_lazygit_core.head_commit(co_short.repo).id to be co_commit.id
    expect app_lazygit_core.head_ref(co_short.repo) to be co_commit.id
    expect app_lazygit_core.fsck_repo(co_short.repo).ok to be yes
    app_lazygit_core.remove_repo(co_root)
end
test "app-lazygit: recreating an existing branch keeps the original tip"
    import app_lazygit_core
    set rb_root to "/tmp/app-lazygit-test-recreate-branch"
    app_lazygit_core.remove_repo(rb_root)
    set rb_repo to app_lazygit_core.init_repo(rb_root).repo
    set rb_blob to app_lazygit_core.write_blob(rb_repo, "rb\n")
    set rb_repo to rb_blob.repo
    set rb_tree to app_lazygit_core.write_tree(rb_repo, [{path: "rb.txt", mode: "100644", id: rb_blob.id}])
    set rb_repo to rb_tree.repo
    set rb_a to app_lazygit_core.write_commit(rb_repo, rb_tree.id, [], "Ada", "a", 1000)
    set rb_repo to rb_a.repo
    set rb_b to app_lazygit_core.write_commit(rb_repo, rb_tree.id, [rb_a.id], "Ada", "b", 2000)
    set rb_repo to rb_b.repo
    set rb_repo to app_lazygit_core.ref_set(rb_repo, "refs/heads/main", rb_b.id).repo
    set rb_repo to app_lazygit_core.update_head(rb_repo, rb_b.id).repo
    set rb_feature to app_lazygit_core.create_branch(rb_repo, "feature")
    expect rb_feature.ok to be yes
    set rb_repo to rb_feature.repo
    set rb_repo to app_lazygit_core.update_head(rb_repo, rb_a.id).repo
    set rb_again to app_lazygit_core.create_branch(rb_repo, "feature")
    expect rb_again.ok to be no
    expect contains(rb_again.message, "already exists") to be yes
    expect app_lazygit_core.ref_get(rb_again.repo, "refs/heads/feature").id to be rb_b.id
    expect app_lazygit_core.fsck_repo(rb_again.repo).ok to be yes
    app_lazygit_core.remove_repo(rb_root)
end
test "app-lazygit: metadata read and init write failures return structured errors"
    import app_lazygit_core
    set mi_root to "tests/fixtures/meta-io"
    set mi_loaded to app_lazygit_core.load_repo(mi_root)
    expect mi_loaded.ok to be no
    expect contains(mi_loaded.message, "Cannot read head file") to be yes
    set mi_blocker to "tests/fixtures/meta-io/blocker"
    if files.exists(mi_blocker) then
        files.delete(mi_blocker)
    end
    files.write(mi_blocker, "not a directory\n")
    set mi_bad_root to "tests/fixtures/meta-io/blocker/repo"
    set mi_init to app_lazygit_core.init_repo(mi_bad_root)
    expect mi_init.ok to be no
    expect contains(mi_init.message, "Cannot initialize repository") to be yes
    files.delete(mi_blocker)
end
test "app-lazygit: TUI restages disk edits and refresh reloads the work tree"
    import app_lazygit_core
    set sr_root to "tests/fixtures/wt1"
    set sr_file to "tests/fixtures/wt1/rescan.txt"
    set sr_keep to "tests/fixtures/wt1/.keep"
    set sr_extra_one to "tests/fixtures/wt1/one.txt"
    set sr_extra_two to "tests/fixtures/wt1/sub-two.txt"
    set sr_space_one to "tests/fixtures/wt1/space-one.txt"
    set sr_space_two to "tests/fixtures/wt1/space-two.txt"
    if files.exists(sr_keep) then
        files.delete(sr_keep)
    end
    if files.exists(sr_file) then
        files.delete(sr_file)
    end
    if files.exists(sr_extra_one) then
        files.delete(sr_extra_one)
    end
    if files.exists(sr_extra_two) then
        files.delete(sr_extra_two)
    end
    if files.exists(sr_space_one) then
        files.delete(sr_space_one)
    end
    if files.exists(sr_space_two) then
        files.delete(sr_space_two)
    end
    app_lazygit_core.remove_repo(sr_root)
    set sr_repo to app_lazygit_core.init_repo(sr_root).repo
    files.write(sr_file, "one\n")
    set sr_repo to app_lazygit_core.load_repo(sr_root).repo
    set sr_repo to app_lazygit_core.stage_file(sr_repo, "rescan.txt").repo
    set sr_commit to app_lazygit_core.commit_index(sr_repo, "rescan base", "Ada", 1000)
    set sr_repo to sr_commit.repo
    app_lazygit_core.save_repo(sr_repo)
    set sr_repo to app_lazygit_core.load_repo(sr_root).repo
    files.write(sr_file, "two\n")
    set sr_state to app_lazygit_core.initial_state(5)
    set sr_stage to app_lazygit_core.apply_key(sr_repo, sr_state, " ")
    expect sr_stage.changed to be yes
    expect app_lazygit_core.index_lookup(sr_stage.repo, "rescan.txt").id to be app_lazygit_core.blob_id_for("two\n")
    app_lazygit_core.save_repo(sr_stage.repo)
    set sr_refresh to app_lazygit_core.apply_key(sr_stage.repo, sr_stage.state, "r")
    expect contains(sr_refresh.state.message, "Refreshed") to be yes
    expect app_lazygit_core.index_lookup(sr_refresh.repo, "rescan.txt").id to be app_lazygit_core.blob_id_for("two\n")
    expect length(app_lazygit_core.status(sr_refresh.repo).unstaged) to be 0
    expect app_lazygit_core.status_rows(sr_refresh.repo)[0].kind to be "staged"
    files.write(sr_file, "three\n")
    set sr_refresh_two to app_lazygit_core.apply_key(sr_refresh.repo, sr_refresh.state, "r")
    expect app_lazygit_core.status(sr_refresh_two.repo).unstaged[0].change to be "modified"
    expect app_lazygit_core.index_lookup(sr_refresh_two.repo, "rescan.txt").id to be app_lazygit_core.blob_id_for("two\n")
    app_lazygit_core.remove_repo(sr_root)
    files.delete(sr_file)
    if not files.exists(sr_keep) then
        files.write(sr_keep, "")
    end
end
test "app-lazygit: diff scrolling is wired and bare stage commands show usage"
    import app_lazygit_core
    set df_root to "tests/fixtures/diff"
    set df_file to "tests/fixtures/diff/big.txt"
    set df_keep to "tests/fixtures/diff/.keep"
    if files.exists(df_keep) then
        files.delete(df_keep)
    end
    if files.exists(df_file) then
        files.delete(df_file)
    end
    set df_old to []
    set df_new to []
    set df_idx to 1
    while df_idx <= 20
        set df_number to to_text(df_idx)
        if df_idx < 10 then
            set df_number to "0" + df_number
        end
        set df_old to push(df_old, "old-line-" + df_number)
        set df_new to push(df_new, "new-line-" + df_number)
        set df_idx to df_idx + 1
    end
    app_lazygit_core.remove_repo(df_root)
    set df_repo to app_lazygit_core.init_repo(df_root).repo
    files.write(df_file, join(df_old, "\n") + "\n")
    set df_repo to app_lazygit_core.load_repo(df_root).repo
    set df_stage to app_lazygit_core.stage_file(df_repo, "big.txt")
    set df_repo to df_stage.repo
    set df_commit to app_lazygit_core.commit_index(df_repo, "diff base", "Ada", 1000)
    set df_repo to df_commit.repo
    app_lazygit_core.save_repo(df_repo)
    set df_repo to app_lazygit_core.load_repo(df_root).repo
    files.write(df_file, join(df_new, "\n") + "\n")
    set df_repo to app_lazygit_core.load_repo(df_root).repo
    set df_diff to app_lazygit_core.diff_for_path(df_repo, "big.txt")
    expect length(df_diff) to be 40
    set df_state to app_lazygit_core.initial_state(10)
    set df_view to app_lazygit_core.render_status_panel(df_repo, df_state)
    set df_view_text to join(df_view, "\n")
    expect contains(df_view_text, "+ new-line-05") to be yes
    set df_scrolled to app_lazygit_core.initial_state(10)
    set df_scrolled.diff_scroll to 20
    set df_scroll_view to app_lazygit_core.render_status_panel(df_repo, df_scrolled)
    set df_scroll_text to join(df_scroll_view, "\n")
    expect contains(df_scroll_text, "+ new-line-11") to be yes
    expect contains(df_scroll_text, "+ new-line-05") to be no
    set df_key_down to app_lazygit_core.apply_key(df_repo, df_state, "]")
    expect df_key_down.state.diff_scroll to be 10
    set df_key_up to app_lazygit_core.apply_key(df_key_down.repo, df_key_down.state, "[")
    expect df_key_up.state.diff_scroll to be 0
    set df_bare_stage to app_lazygit_core.apply_line(df_repo, df_state, "stage")
    expect df_bare_stage.changed to be no
    expect contains(df_bare_stage.state.message, "Stage needs a path") to be yes
    set df_bare_unstage to app_lazygit_core.apply_line(df_repo, df_state, "unstage")
    expect df_bare_unstage.changed to be no
    expect contains(df_bare_unstage.state.message, "Unstage needs a path") to be yes
    app_lazygit_core.remove_repo(df_root)
    files.delete(df_file)
    if not files.exists(df_keep) then
        files.write(df_keep, "")
    end
end
test "app-lazygit: unstage validates paths on the module and CLI"
    import app_lazygit_core
    set us_root to "/tmp/app-lazygit-test-unstage-safe"
    app_lazygit_core.remove_repo(us_root)
    set us_repo to app_lazygit_core.init_repo(us_root).repo
    set us_stage to app_lazygit_core.stage_blob(us_repo, "a.txt", "a\n", "100644")
    expect us_stage.ok to be yes
    set us_repo to us_stage.repo
    set us_bad to app_lazygit_core.unstage_path(us_repo, "../escape.txt")
    expect us_bad.ok to be no
    expect contains(us_bad.message, "dot segments") to be yes
    expect length(us_repo.index) to be 1
    set us_saved to app_lazygit_core.save_repo(us_repo)
    expect us_saved.ok to be yes
    set us_opts to app_lazygit_core.parse_args(["unstage", "../escape.txt", "--repo", us_root])
    set us_cli to app_lazygit_core.run_cli(us_opts)
    expect us_cli.ok to be no
    expect contains(us_cli.message, "dot segments") to be yes
    set us_ok to app_lazygit_core.unstage_path(us_repo, "  a.txt  ")
    expect us_ok.ok to be yes
    expect us_ok.path to be "a.txt"
    expect length(us_ok.repo.index) to be 0
    app_lazygit_core.remove_repo(us_root)
end
test "app-lazygit: rebase rejects commits outside the first-parent range"
    import app_lazygit_core
    set rr_root to "/tmp/app-lazygit-test-range"
    app_lazygit_core.remove_repo(rr_root)
    set rr_repo to app_lazygit_core.init_repo(rr_root).repo
    set rr_blob to app_lazygit_core.write_blob(rr_repo, "rr\n")
    set rr_repo to rr_blob.repo
    set rr_tree to app_lazygit_core.write_tree(rr_repo, [{path: "rr.txt", mode: "100644", id: rr_blob.id}])
    set rr_repo to rr_tree.repo
    set rr_a to app_lazygit_core.write_commit(rr_repo, rr_tree.id, [], "Ada", "a", 1000)
    set rr_repo to rr_a.repo
    set rr_b to app_lazygit_core.write_commit(rr_repo, rr_tree.id, [rr_a.id], "Ada", "b", 2000)
    set rr_repo to rr_b.repo
    set rr_orphan to app_lazygit_core.write_commit(rr_repo, rr_tree.id, [], "Ada", "orphan", 1500)
    set rr_repo to rr_orphan.repo
    set rr_repo to app_lazygit_core.ref_set(rr_repo, "refs/heads/main", rr_b.id).repo
    set rr_repo to app_lazygit_core.update_head(rr_repo, rr_b.id).repo
    set rr_bad_plan to app_lazygit_core.plan_rebase(rr_repo, "", [{action: "pick", id: rr_orphan.id, message: "", hash: "", line: 1}])
    expect rr_bad_plan.ok to be no
    expect contains(rr_bad_plan.message, "first-parent history") to be yes
    set rr_bad_run to app_lazygit_core.execute_rebase(rr_repo, "", "pick " + app_lazygit_core.short_id(rr_orphan.id), "", "Ada", 4000)
    expect rr_bad_run.ok to be no
    expect contains(rr_bad_run.message, "first-parent history") to be yes
    set rr_good_todo to "pick " + app_lazygit_core.short_id(rr_a.id) + "\npick " + app_lazygit_core.short_id(rr_b.id)
    set rr_good to app_lazygit_core.execute_rebase(rr_repo, "", rr_good_todo, "", "Ada", 5000)
    expect rr_good.ok to be yes
    expect rr_good.complete to be yes
    set rr_head to app_lazygit_core.read_commit(rr_good.repo, app_lazygit_core.head_commit(rr_good.repo).id)
    expect app_lazygit_core.first_line(rr_head.commit.message) to be "b"
    app_lazygit_core.remove_repo(rr_root)
end
test "app-lazygit: branch names reject dotted and locked path components"
    import app_lazygit_core
    expect app_lazygit_core.valid_branch_name("release/1.0").ok to be yes
    expect app_lazygit_core.valid_branch_name("user@host").ok to be yes
    expect app_lazygit_core.valid_branch_name("@").ok to be no
    expect app_lazygit_core.valid_branch_name(".hidden").ok to be no
    expect app_lazygit_core.valid_branch_name("dir/.hidden").ok to be no
    expect app_lazygit_core.valid_branch_name("dir/topic.lock").ok to be no
    expect app_lazygit_core.valid_branch_name("topic/.lock").ok to be no
    expect app_lazygit_core.valid_branch_name("feature/x.").ok to be no
    expect app_lazygit_core.valid_branch_name("a\nb").ok to be no
    expect app_lazygit_core.valid_branch_name("a\rb").ok to be no
end
test "app-lazygit: scroll window clamps bounds for the diff viewport"
    import app_lazygit_core
    set sw_top to app_lazygit_core.scroll_window(0, 40, 10)
    expect sw_top.start to be 0
    expect sw_top.finish to be 10
    set sw_mid to app_lazygit_core.scroll_window(20, 40, 10)
    expect sw_mid.start to be 20
    expect sw_mid.finish to be 30
    set sw_negative to app_lazygit_core.scroll_window(-5, 40, 10)
    expect sw_negative.start to be 0
    expect sw_negative.finish to be 10
    set sw_over to app_lazygit_core.scroll_window(100, 40, 10)
    expect sw_over.start to be 30
    expect sw_over.finish to be 40
    set sw_small to app_lazygit_core.scroll_window(4, 3, 10)
    expect sw_small.start to be 0
    expect sw_small.finish to be 3
    set sw_empty to app_lazygit_core.scroll_window(2, 0, 10)
    expect sw_empty.start to be 0
    expect sw_empty.finish to be 0
    set sw_none to app_lazygit_core.scroll_window(nothing, 40, 10)
    expect sw_none.start to be 0
    expect sw_none.finish to be 10
end
