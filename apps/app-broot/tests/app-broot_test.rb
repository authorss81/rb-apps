test "fuzzy matching is case-insensitive and prefers boundaries"
    import app_broot_core
    set direct to app_broot_core.br_fuzzy_match("main", "main.rb")
    expect direct.matched to be yes
    expect direct.score > 0 to be yes
    set scattered to app_broot_core.br_fuzzy_match("main", "m_a_i_n.rb")
    expect scattered.matched to be yes
    expect direct.score > scattered.score to be yes
    expect app_broot_core.br_fuzzy_match("MAIN", "main.rb").matched to be yes
    expect app_broot_core.br_fuzzy_match("xyz", "main.rb").matched to be no
    expect app_broot_core.br_fuzzy_match("", "anything").matched to be yes
end

test "scan hides dotfiles by default and sorts directories first"
    import app_broot_core
    set hidden_off to app_broot_core.br_scan_directory("tests/fixtures/tree", {show_hidden: no})
    expect hidden_off.ok to be yes
    set names_off to []
    for each entry in hidden_off.entries
        set names_off to push(names_off, entry.name)
    end
    expect names_off[0] to be "data"
    expect names_off[1] to be "docs"
    expect app_broot_core.br_list_has(names_off, ".hidden") to be no
    set hidden_on to app_broot_core.br_scan_directory("tests/fixtures/tree", {show_hidden: yes})
    set names_on to []
    for each entry in hidden_on.entries
        set names_on to push(names_on, entry.name)
    end
    expect app_broot_core.br_list_has(names_on, ".hidden") to be yes
end

test "missing directories report an error instead of throwing"
    import app_broot_core
    set scan to app_broot_core.br_scan_directory("tests/fixtures/tree" + "/no-such-dir", {show_hidden: no})
    expect scan.ok to be no
    expect scan.error to be "unreadable or not a directory"
    set options to app_broot_core.br_default_options()
    set state to app_broot_core.br_initial_state("tests/fixtures/tree", options)
    set opened to app_broot_core.br_open_path(state, "tests/fixtures/tree" + "/no-such-dir")
    expect length(opened.columns) to be 2
    expect opened.columns[1].loaded to be no
    expect text.contains(opened.message, "cannot read") to be yes
end

test "navigation opens a nested column and goes back"
    import app_broot_core
    set state to app_broot_core.br_initial_state("tests/fixtures/tree", app_broot_core.br_default_options())
    set state to app_broot_core.br_move(state, 1)
    set state to app_broot_core.br_open_selected(state)
    expect length(state.columns) to be 2
    expect state.focus to be 1
    expect text.contains(state.columns[1].path, "/docs") to be yes
    set state to app_broot_core.br_go_back(state)
    expect state.focus to be 0
end

test "filter narrows a column and resize preserves the selected path"
    import app_broot_core
    set state to app_broot_core.br_initial_state("tests/fixtures/tree", app_broot_core.br_default_options())
    set filtered to app_broot_core.br_set_filter(state, "doc")
    expect app_broot_core.br_column_count(filtered.columns[0]) to be 1
    expect filtered.columns[0].filtered[0].name to be "docs"
    set before to app_broot_core.br_selected_entry(filtered)
    set resized to app_broot_core.br_resize(filtered, 64, 10)
    set after to app_broot_core.br_selected_entry(resized)
    expect resized.width to be 64
    expect resized.height to be 10
    expect after.path to be before.path
end

test "fuzzy path open reaches a nested file"
    import app_broot_core
    set state to app_broot_core.br_initial_state("tests/fixtures/tree", app_broot_core.br_default_options())
    set opened to app_broot_core.br_fuzzy_open(state, "src/mod/alpha_module")
    expect length(opened.columns) to be 3
    expect opened.focus to be 2
    expect text.contains(opened.columns[1].path, "/src") to be yes
    expect text.contains(opened.columns[2].path, "/modules") to be yes
    expect text.contains(opened.message, "alpha_module") to be yes
    set missing to app_broot_core.br_fuzzy_open(state, "src/does-not-exist")
    expect text.contains(missing.message, "no fuzzy match") to be yes
end

test "marks and target paths use the selection first"
    import app_broot_core
    set state to app_broot_core.br_initial_state("tests/fixtures/tree", app_broot_core.br_default_options())
    set marked to app_broot_core.br_mark_all(state)
    expect length(marked.selection) to be 5
    expect length(app_broot_core.br_target_paths(marked)) to be 5
    set cleared to app_broot_core.br_clear_marks(marked)
    expect length(cleared.selection) to be 0
    set targets to app_broot_core.br_target_paths(cleared)
    expect length(targets) to be 1
    expect text.contains(targets[0], "/data") to be yes
end

test "preview injection renders sanitized output and records the hook"
    import app_broot_core
    set target to "tests/fixtures/tree" + "/src/main.txt"
    set outcome to {ok: yes, stdout: "alpha" + bytes.text([27]) + "[31mred\nbeta", stderr: "", elapsed: 0.25, exit_code: 0}
    set preview to app_broot_core.br_preview_execute(target, app_broot_core.br_default_hooks()[1], {preview_timeout: 2, preview_lines: 10}, outcome)
    expect preview.status to be "ok"
    expect text.contains(preview.text, "alpha") to be yes
    expect text.contains(preview.text, "beta") to be yes
    expect text.contains(preview.text, bytes.text([27])) to be no
    expect text.contains(preview.hook, target) to be yes
end

test "preview timeout and failures are bounded"
    import app_broot_core
    set target to "tests/fixtures/tree" + "/src/main.txt"
    set hook to app_broot_core.br_default_hooks()[1]
    set slow to app_broot_core.br_preview_execute(target, hook, {preview_timeout: 1, preview_lines: 10}, {ok: yes, stdout: "late", stderr: "", elapsed: 4, exit_code: 0})
    expect slow.status to be "timeout"
    expect slow.timed_out to be yes
    set failed to app_broot_core.br_preview_execute(target, hook, {preview_timeout: 1, preview_lines: 10}, {ok: no, stdout: "", stderr: "cannot render\nmore", elapsed: 0.1, exit_code: 2})
    expect failed.status to be "error"
    expect text.contains(failed.lines[0], "cannot render") to be yes
    expect text.contains(failed.lines[0], "more") to be no
    set unavailable to app_broot_core.br_preview_execute(target, hook, {preview_timeout: 1}, nothing)
    expect unavailable.status to be "unavailable"
end

test "safe preview reader caps lines and sanitizes control bytes"
    import app_broot_core
    set preview to app_broot_core.br_read_preview_file("tests/fixtures/tree" + "/src/main.txt", {preview_lines: 2, preview_width: 80})
    expect preview.status to be "ok"
    expect preview.hook to be "safe-reader"
    expect text.contains(preview.text, "alpha") to be yes
    expect text.contains(preview.text, "beta") to be yes
    expect text.contains(preview.text, "gamma") to be no
    set missing to app_broot_core.br_read_preview_file("tests/fixtures/tree" + "/missing.txt", {preview_lines: 2})
    expect missing.status to be "error"
end

test "state preview uses injected captures"
    import app_broot_core
    set state to app_broot_core.br_initial_state("tests/fixtures/tree", app_broot_core.br_default_options())
    set state to app_broot_core.br_last(state)
    set target to "tests/fixtures/tree/README.md"
    set state.captures to [{path: target, outcome: {ok: yes, stdout: "captured\nvalue", stderr: "", elapsed: 0.01, exit_code: 0}}]
    set state to app_broot_core.br_refresh_preview(state)
    expect state.preview.status to be "ok"
    expect text.contains(state.preview.text, "captured") to be yes
    expect state.stats.previews to be 1
end

test "rename plan rejects existing targets and duplicate targets"
    import app_broot_core
    set source to "tests/fixtures/tree/data/test_rename_conflict.txt"
    set existing to "tests/fixtures/tree/data/existing_target.txt"
    set second to "tests/fixtures/tree/data/test_rename_second.txt"
    set cleanup_paths to [source, existing, second]
    for each cleanup_path in cleanup_paths
        if files.exists(cleanup_path) is yes then
            try
                files.delete(cleanup_path)
            catch cleanup_problem
                set cleanup_problem to nothing
            end
        end
    end
    files.write(source, "source\n")
    files.write(existing, "existing\n")
    set conflict to app_broot_core.br_rename_plan([source], "test_rename_conflict", "existing_target")
    expect conflict.ok to be no
    expect length(conflict.errors) to be 1
    expect text.contains(conflict.errors[0], "target already exists") to be yes
    files.write(second, "second\n")
    set duplicate to app_broot_core.br_rename_plan([source, second], "test_rename_.*", "same.txt")
    expect duplicate.ok to be no
    expect length(duplicate.errors) to be 2
    for each cleanup_path in cleanup_paths
        if files.exists(cleanup_path) is yes then
            try
                files.delete(cleanup_path)
            catch cleanup_problem
                set cleanup_problem to nothing
            end
        end
    end
end

test "rename apply refreshes state and undo restores the source"
    import app_broot_core
    set source to "tests/fixtures/tree/data/test_rename_apply.txt"
    set target to "tests/fixtures/tree/data/renamed_apply.txt"
    set journal to "tests/fixtures/tree/data/test_rename_apply_journal.json"
    set cleanup_paths to [source, target, journal, journal + ".tmp"]
    for each cleanup_path in cleanup_paths
        if files.exists(cleanup_path) is yes then
            try
                files.delete(cleanup_path)
            catch cleanup_problem
                set cleanup_problem to nothing
            end
        end
    end
    files.write(source, "rename me\n")
    set state to app_broot_core.br_initial_state("tests/fixtures/tree", app_broot_core.br_default_options())
    set state.journal_path to journal
    set plan to app_broot_core.br_rename_plan([source], "test_rename_apply", "renamed_apply")
    expect plan.ok to be yes
    set applied to app_broot_core.br_apply_rename_plan(state, plan)
    expect applied.ok to be yes
    expect applied.saved to be yes
    expect files.exists(target) to be yes
    expect files.exists(source) to be no
    expect text.contains(applied.message, "renamed 1 entry") to be yes
    set undone to app_broot_core.br_undo_last(applied.state)
    expect undone.ok to be yes
    expect files.exists(source) to be yes
    expect files.exists(target) to be no
    for each cleanup_path in cleanup_paths
        if files.exists(cleanup_path) is yes then
            try
                files.delete(cleanup_path)
            catch cleanup_problem
                set cleanup_problem to nothing
            end
        end
    end
end

test "trash delete moves a file and undo brings it back"
    import app_broot_core
    set source to "tests/fixtures/tree/data/test_trash_delete.txt"
    set trash to "tests/fixtures/tree/data/trash"
    set journal to "tests/fixtures/tree/data/test_trash_journal.json"
    set trash_target to "tests/fixtures/tree/data/trash/123-test_trash_delete.txt"
    set cleanup_paths to [source, trash_target, journal, journal + ".tmp"]
    for each cleanup_path in cleanup_paths
        if files.exists(cleanup_path) is yes then
            try
                files.delete(cleanup_path)
            catch cleanup_problem
                set cleanup_problem to nothing
            end
        end
    end
    files.write(source, "trash me\n")
    set state to app_broot_core.br_initial_state("tests/fixtures/tree", app_broot_core.br_default_options())
    set state.journal_path to journal
    set plan to app_broot_core.br_delete_plan([source], {trash_dir: trash, stamp: 123})
    expect plan.ok to be yes
    expect plan.mode to be "trash"
    expect text.contains(plan.items[0].target, "123-test_trash_delete.txt") to be yes
    set applied to app_broot_core.br_apply_delete_plan(state, plan)
    expect applied.ok to be yes
    expect files.exists(source) to be no
    expect files.exists(plan.items[0].target) to be yes
    set undone to app_broot_core.br_undo_last(applied.state)
    expect undone.ok to be yes
    expect files.exists(source) to be yes
    expect files.exists(plan.items[0].target) to be no
    for each cleanup_path in cleanup_paths
        if files.exists(cleanup_path) is yes then
            try
                files.delete(cleanup_path)
            catch cleanup_problem
                set cleanup_problem to nothing
            end
        end
    end
end

test "permanent delete cannot be undone"
    import app_broot_core
    set source to "tests/fixtures/tree/data/test_permanent_delete.txt"
    set journal to "tests/fixtures/tree/data/test_permanent_journal.json"
    set cleanup_paths to [source, journal, journal + ".tmp"]
    for each cleanup_path in cleanup_paths
        if files.exists(cleanup_path) is yes then
            try
                files.delete(cleanup_path)
            catch cleanup_problem
                set cleanup_problem to nothing
            end
        end
    end
    files.write(source, "delete me\n")
    set state to app_broot_core.br_initial_state("tests/fixtures/tree", app_broot_core.br_default_options())
    set state.journal_path to journal
    set plan to app_broot_core.br_delete_plan([source], {trash_dir: "", stamp: 1})
    expect plan.ok to be yes
    expect plan.mode to be "delete"
    set applied to app_broot_core.br_apply_delete_plan(state, plan)
    expect applied.ok to be yes
    expect files.exists(source) to be no
    set undone to app_broot_core.br_undo_last(applied.state)
    expect undone.ok to be no
    expect text.contains(undone.message, "cannot be undone") to be yes
    for each cleanup_path in cleanup_paths
        if files.exists(cleanup_path) is yes then
            try
                files.delete(cleanup_path)
            catch cleanup_problem
                set cleanup_problem to nothing
            end
        end
    end
end

test "journal save and load round trip"
    import app_broot_core
    set journal to "tests/fixtures/tree/data/test_roundtrip_journal.json"
    set cleanup_paths to [journal, journal + ".tmp"]
    for each cleanup_path in cleanup_paths
        if files.exists(cleanup_path) is yes then
            try
                files.delete(cleanup_path)
            catch cleanup_problem
                set cleanup_problem to nothing
            end
        end
    end
    set entries to [app_broot_core.br_journal_record("rename", "tests/fixtures/tree/data/a.txt", "tests/fixtures/tree/data/b.txt", "applied")]
    expect app_broot_core.br_save_journal(journal, entries) to be yes
    set loaded to app_broot_core.br_load_journal(journal)
    expect length(loaded) to be 1
    expect loaded[0].operation to be "rename"
    expect loaded[0].status to be "applied"
    expect length(app_broot_core.br_load_journal("")) to be 0
    for each cleanup_path in cleanup_paths
        if files.exists(cleanup_path) is yes then
            try
                files.delete(cleanup_path)
            catch cleanup_problem
                set cleanup_problem to nothing
            end
        end
    end
end

test "argument parsing clamps values and reports unknown options"
    import app_broot_core
    set parsed to app_broot_core.br_parse_args(["--root", "tests/fixtures/tree", "--width", "10", "--height", "999", "--preview-lines", "5", "--hidden"])
    expect parsed.width to be 20
    expect parsed.height to be 200
    expect parsed.preview_lines to be 5
    expect parsed.show_hidden to be yes
    expect length(parsed.errors) to be 0
    expect text.contains(parsed.journal, ".app-broot-journal.json") to be yes
    set bad to app_broot_core.br_parse_args(["--width", "nope", "--bogus"])
    expect length(bad.errors) to be 2
    expect text.contains(bad.errors[0], "invalid value for --width") to be yes
    expect text.contains(bad.errors[1], "unknown option") to be yes
end

test "command loop filters, navigates, resizes and quits"
    import app_broot_core
    set state to app_broot_core.br_initial_state("tests/fixtures/tree", app_broot_core.br_default_options())
    set filtered to app_broot_core.br_apply_command(state, "/doc")
    expect filtered.quit to be no
    expect app_broot_core.br_column_count(filtered.state.columns[0]) to be 1
    set opened to app_broot_core.br_apply_command(filtered.state, "l")
    expect opened.state.focus to be 1
    set resized to app_broot_core.br_apply_command(opened.state, "resize 70 12")
    expect resized.state.width to be 70
    expect resized.state.height to be 12
    set help to app_broot_core.br_apply_command(resized.state, "?")
    expect help.state.show_help to be yes
    set quit to app_broot_core.br_apply_command(help.state, "")
    expect quit.quit to be yes
    expect quit.state.running to be no
end

test "render and JSON expose stable state without control bytes"
    import app_broot_core
    set state to app_broot_core.br_initial_state("tests/fixtures/tree", app_broot_core.br_default_options())
    set state to app_broot_core.br_refresh_preview(state)
    set screen to app_broot_core.br_render(state)
    expect text.contains(screen, "app-broot 0.1.0") to be yes
    expect text.contains(screen, "root tests/fixtures/tree") to be yes
    expect text.contains(screen, "data/") to be yes
    expect text.contains(screen, bytes.text([27])) to be no
    set payload to json.parse(app_broot_core.br_state_json(state))
    expect payload.app to be "app-broot"
    expect payload.version to be "0.1.0"
    expect length(payload.columns) to be 1
    expect payload.columns[0].count to be 5
    expect payload.preview.status to be "directory"
end

test "rename remaps marked selection so a later delete targets the new path"
    import app_broot_core
    set source to "tests/fixtures/tree/data/test_rename_selection.txt"
    set target to "tests/fixtures/tree/data/renamed_selection.txt"
    set journal to "tests/fixtures/tree/data/test_rename_selection_journal.json"
    set trash to "tests/fixtures/tree/data/trash"
    set trash_target to to_text(path.join(trash, "555-renamed_selection.txt"))
    set cleanup_paths to [source, target, journal, trash_target]
    for each cleanup_path in cleanup_paths
        if files.exists(cleanup_path) is yes then
            try
                files.delete(cleanup_path)
            catch cleanup_problem
                set cleanup_problem to nothing
            end
        end
    end
    files.write(source, "selection rename\n")
    set state to app_broot_core.br_initial_state("tests/fixtures/tree", app_broot_core.br_default_options())
    set state.journal_path to journal
    set state.selection to [source]
    set plan to app_broot_core.br_rename_plan([source], "test_rename_selection", "renamed_selection")
    set applied to app_broot_core.br_apply_rename_plan(state, plan)
    expect applied.ok to be yes
    expect length(applied.state.selection) to be 1
    expect applied.state.selection[0] to be target
    expect app_broot_core.br_list_has(applied.state.selection, source) to be no
    set delete_plan to app_broot_core.br_delete_plan(app_broot_core.br_target_paths(applied.state), {trash_dir: trash, stamp: 555})
    set deleted to app_broot_core.br_apply_delete_plan(applied.state, delete_plan)
    expect deleted.ok to be yes
    expect files.exists(target) to be no
    expect files.exists(trash_target) to be yes
    for each cleanup_path in cleanup_paths
        if files.exists(cleanup_path) is yes then
            try
                files.delete(cleanup_path)
            catch cleanup_problem
                set cleanup_problem to nothing
            end
        end
    end
end

test "journal save failure rolls the rename back instead of claiming success"
    import app_broot_core
    set source to "tests/fixtures/tree/data/test_unwritable_journal_source.txt"
    set target to "tests/fixtures/tree/data/test_unwritable_journal_target.txt"
    set journal to "tests/fixtures/tree/data/no-such-journal-dir/journal.json"
    set cleanup_paths to [source, target]
    for each cleanup_path in cleanup_paths
        if files.exists(cleanup_path) is yes then
            try
                files.delete(cleanup_path)
            catch cleanup_problem
                set cleanup_problem to nothing
            end
        end
    end
    files.write(source, "journal failure\n")
    set state to app_broot_core.br_initial_state("tests/fixtures/tree", app_broot_core.br_default_options())
    set state.journal_path to journal
    set plan to app_broot_core.br_rename_plan([source], "test_unwritable_journal_source", "test_unwritable_journal_target")
    set applied to app_broot_core.br_apply_rename_plan(state, plan)
    expect applied.ok to be no
    expect applied.saved to be no
    expect applied.rolled_back to be yes
    expect text.contains(applied.message, "journal save failed") to be yes
    expect files.exists(source) to be yes
    expect files.exists(target) to be no
    for each cleanup_path in cleanup_paths
        if files.exists(cleanup_path) is yes then
            try
                files.delete(cleanup_path)
            catch cleanup_problem
                set cleanup_problem to nothing
            end
        end
    end
end

test "forced rename rollback failure is reported instead of hidden"
    import app_broot_core
    set first to "tests/fixtures/tree/data/test_rollback_first.txt"
    set shared to "tests/fixtures/tree/data/test_rollback_shared.txt"
    set third to "tests/fixtures/tree/data/test_rollback_third.txt"
    set missing to "tests/fixtures/tree/data/test_rollback_missing.txt"
    set cleanup_paths to [first, shared, third, missing]
    for each cleanup_path in cleanup_paths
        if files.exists(cleanup_path) is yes then
            try
                files.delete(cleanup_path)
            catch cleanup_problem
                set cleanup_problem to nothing
            end
        end
    end
    files.write(first, "first\n")
    files.write(third, "third\n")
    set plan to {ok: yes, items: [{source: first, target: shared, name: "first", new_name: "shared", changed: yes, ok: yes, error: ""}, {source: third, target: shared, name: "third", new_name: "shared", changed: yes, ok: yes, error: ""}, {source: missing, target: "tests/fixtures/tree/data/test_rollback_never.txt", name: "missing", new_name: "never", changed: yes, ok: yes, error: ""}], errors: [], directory: "tests/fixtures/tree/data", changed_count: 3, conflict_count: 0}
    set state to app_broot_core.br_initial_state("tests/fixtures/tree", app_broot_core.br_default_options())
    set state.journal_path to "tests/fixtures/tree/data/test_rollback_journal.json"
    set applied to app_broot_core.br_apply_rename_plan(state, plan)
    expect applied.ok to be no
    expect applied.rolled_back to be no
    expect length(applied.rollback_failures) to be 1
    expect text.contains(applied.message, "rollback failed") to be yes
    expect text.contains(applied.message, "manual recovery") to be yes
    for each cleanup_path in cleanup_paths
        if files.exists(cleanup_path) is yes then
            try
                files.delete(cleanup_path)
            catch cleanup_problem
                set cleanup_problem to nothing
            end
        end
    end
    if files.exists("tests/fixtures/tree/data/test_rollback_journal.json") is yes then
        try
            files.delete("tests/fixtures/tree/data/test_rollback_journal.json")
        catch cleanup_problem
            set cleanup_problem to nothing
        end
    end
end

test "safe preview reader sanitizes control bytes, NUL and long lines"
    import app_broot_core
    set target to "tests/fixtures/tree/data/test_control_preview.bin"
    if files.exists(target) is yes then
        try
            files.delete(target)
        catch cleanup_problem
            set cleanup_problem to nothing
        end
    end
    set long_line to app_broot_core.br_repeat("x", 300)
    set content to "alpha" + bytes.text([27]) + "[31mred" + bytes.text([0]) + "end\nbeta\tgamma\n" + long_line + "\n"
    bytes.write(target, bytes.from_text(content))
    set capped to app_broot_core.br_read_preview_file(target, {preview_lines: 2, preview_width: 20})
    expect capped.status to be "ok"
    expect text.contains(capped.text, bytes.text([27])) to be no
    expect text.contains(capped.text, bytes.text([0])) to be no
    expect text.contains(capped.text, "?") to be yes
    expect text.contains(capped.text, "[preview truncated]") to be yes
    set full to app_broot_core.br_read_preview_file(target, {preview_lines: 10, preview_width: 20})
    expect full.status to be "ok"
    expect text.contains(full.text, "...") to be yes
    expect text.contains(full.text, "beta gamma") to be yes
    try
        files.delete(target)
    catch cleanup_problem
        set cleanup_problem to nothing
    end
end

test "extensionless files are classified and previewed as files"
    import app_broot_core
    set target to "tests/fixtures/tree/data/test_no_extension"
    if files.exists(target) is yes then
        try
            files.delete(target)
        catch cleanup_problem
            set cleanup_problem to nothing
        end
    end
    files.write(target, "extensionless content\n")
    set preview to app_broot_core.br_read_preview_file(target, {preview_lines: 5})
    expect preview.status to be "ok"
    expect text.contains(preview.text, "extensionless") to be yes
    set scan to app_broot_core.br_scan_directory("tests/fixtures/tree/data", {show_hidden: no})
    set found_kind to ""
    for each entry in scan.entries
        if entry.name is "test_no_extension" then
            set found_kind to entry.kind
        end
    end
    expect found_kind to be "file"
    try
        files.delete(target)
    catch cleanup_problem
        set cleanup_problem to nothing
    end
end

test "fuzzy open selects the matched file when its directory has many files"
    import app_broot_core
    set state to app_broot_core.br_initial_state("tests/fixtures/tree", app_broot_core.br_default_options())
    set opened to app_broot_core.br_fuzzy_open(state, "docs/readme")
    expect length(opened.columns) to be 2
    set selected to app_broot_core.br_selected_entry(opened)
    expect selected.name to be "readme.txt"
    expect text.contains(opened.preview.path, "readme.txt") to be yes
    expect opened.preview.status to be "ok"
    set guide to app_broot_core.br_fuzzy_open(state, "docs/guide")
    set guide_selected to app_broot_core.br_selected_entry(guide)
    expect guide_selected.name to be "guide.md"
    expect text.contains(guide.preview.path, "guide.md") to be yes
end

test "malformed journal entries are ignored and traversal undo is refused"
    import app_broot_core
    set malformed_journal to "tests/fixtures/tree/data/test_malformed_journal.json"
    set traversal_journal to "tests/fixtures/tree/data/test_traversal_journal.json"
    set traversal_target to "tests/fixtures/tree/data/test_traversal_target.txt"
    set traversal_source to "tests/fixtures/outside_undo_source.txt"
    set cleanup_paths to [malformed_journal, traversal_journal, traversal_target]
    for each cleanup_path in cleanup_paths
        if files.exists(cleanup_path) is yes then
            try
                files.delete(cleanup_path)
            catch cleanup_problem
                set cleanup_problem to nothing
            end
        end
    end
    set bad_payload to {version: 1, app: "app-broot", entries: [42, "text", {operation: 1, source: 2, target: 3, status: "applied"}, {operation: "rename", source: "a", target: "b", status: "unknown"}, {operation: "explode", source: "a", target: "b", status: "applied"}]}
    files.write(malformed_journal, json.stringify(bad_payload) + "\n")
    expect length(app_broot_core.br_load_journal(malformed_journal)) to be 0
    files.write(traversal_target, "target\n")
    set traversal_payload to {version: 1, app: "app-broot", entries: [{operation: "rename", source: traversal_source, target: traversal_target, status: "applied", at: 1}]}
    files.write(traversal_journal, json.stringify(traversal_payload) + "\n")
    set state to app_broot_core.br_initial_state("tests/fixtures/tree", app_broot_core.br_default_options())
    set state.journal_path to traversal_journal
    set undone to app_broot_core.br_undo_last(state)
    expect undone.ok to be no
    expect text.contains(undone.message, "outside the browse root") to be yes
    expect files.exists(traversal_target) to be yes
    for each cleanup_path in cleanup_paths
        if files.exists(cleanup_path) is yes then
            try
                files.delete(cleanup_path)
            catch cleanup_problem
                set cleanup_problem to nothing
            end
        end
    end
end

test "malformed resize commands do not throw"
    import app_broot_core
    set state to app_broot_core.br_initial_state("tests/fixtures/tree", app_broot_core.br_default_options())
    set bad_width to app_broot_core.br_apply_command(state, "resize nope 12")
    expect bad_width.state.width to be 100
    expect text.contains(bad_width.state.message, "numeric") to be yes
    set bad_height to app_broot_core.br_apply_command(state, "resize 60 nope")
    expect bad_height.state.height to be 24
    expect text.contains(bad_height.state.message, "numeric") to be yes
    set missing to app_broot_core.br_apply_command(state, "resize")
    expect text.contains(missing.state.message, "WIDTH HEIGHT") to be yes
    set good to app_broot_core.br_apply_command(state, "resize 70 12")
    expect good.state.width to be 70
    expect good.state.height to be 12
end

test "trash exhaustion refuses the delete instead of overwriting"
    import app_broot_core
    set source to "tests/fixtures/tree/data/test_trash_exhaust.txt"
    set trash to "tests/fixtures/tree/data/trash"
    set occupied to []
    set occupied to push(occupied, to_text(path.join(trash, "123-test_trash_exhaust.txt")))
    set i to 0
    while i < 1000
        set occupied to push(occupied, to_text(path.join(trash, "123-" + to_text(i) + "-test_trash_exhaust.txt")))
        set i to i + 1
    end
    if files.exists(source) is yes then
        try
            files.delete(source)
        catch cleanup_problem
            set cleanup_problem to nothing
        end
    end
    files.write(source, "trash exhaust\n")
    for each occupied_path in occupied
        files.write(occupied_path, "occupied\n")
    end
    set plan to app_broot_core.br_delete_plan([source], {trash_dir: trash, stamp: 123})
    expect plan.ok to be no
    expect plan.items[0].ok to be no
    expect text.contains(plan.items[0].error, "exhausted") to be yes
    expect files.exists(source) to be yes
    try
        files.delete(source)
    catch cleanup_problem
        set cleanup_problem to nothing
    end
    for each occupied_path in occupied
        if files.exists(occupied_path) is yes then
            try
                files.delete(occupied_path)
            catch cleanup_problem
                set cleanup_problem to nothing
            end
        end
    end
end

test "large directory scans remain deterministic"
    import app_broot_core
    set directory to "tests/fixtures/tree/data/large_scan"
    set i to 0
    while i < 120
        files.write(to_text(path.join(directory, "entry_" + to_text(i) + ".txt")), "row " + to_text(i) + "\n")
        set i to i + 1
    end
    set scan to app_broot_core.br_scan_directory(directory, {show_hidden: no})
    expect scan.ok to be yes
    expect length(scan.entries) to be 120
    expect scan.entries[0].name to be "entry_0.txt"
    set i to 0
    while i < 120
        set entry_path to to_text(path.join(directory, "entry_" + to_text(i) + ".txt"))
        if files.exists(entry_path) is yes then
            try
                files.delete(entry_path)
            catch cleanup_problem
                set cleanup_problem to nothing
            end
        end
        set i to i + 1
    end
end

test "unicode and control filenames are scanned without corruption"
    import app_broot_core
    set unicode_path to "tests/fixtures/tree/data/test_unicode_café.txt"
    set control_name to "test_control" + bytes.text([10]) + "name.txt"
    set control_path to to_text(path.join("tests/fixtures/tree/data", control_name))
    set cleanup_paths to [unicode_path, control_path]
    for each cleanup_path in cleanup_paths
        if files.exists(cleanup_path) is yes then
            try
                files.delete(cleanup_path)
            catch cleanup_problem
                set cleanup_problem to nothing
            end
        end
    end
    files.write(unicode_path, "unicode\n")
    files.write(control_path, "control\n")
    set scan to app_broot_core.br_scan_directory("tests/fixtures/tree/data", {show_hidden: no})
    set saw_unicode to no
    set saw_control to no
    for each entry in scan.entries
        if entry.name is "test_unicode_café.txt" then
            set saw_unicode to yes
        end
        if entry.name is control_name then
            set saw_control to yes
        end
    end
    expect saw_unicode to be yes
    expect saw_control to be yes
    set sanitized to app_broot_core.br_sanitize_line(control_name, 0)
    expect text.contains(sanitized, bytes.text([10])) to be no
    expect text.contains(sanitized, " ") to be yes
    expect app_broot_core.br_valid_new_name("test_unicode_café.txt") to be yes
    expect app_broot_core.br_valid_new_name(bytes.text([0]) + "bad") to be no
    expect app_broot_core.br_valid_new_name(control_name) to be no
    for each cleanup_path in cleanup_paths
        if files.exists(cleanup_path) is yes then
            try
                files.delete(cleanup_path)
            catch cleanup_problem
                set cleanup_problem to nothing
            end
        end
    end
end

test "preview blocks special files and paths outside the browse root"
    import app_broot_core
    set zero to app_broot_core.br_read_preview_file("/dev/zero", {preview_lines: 1})
    expect zero.status to be "blocked"
    expect text.contains(zero.lines[0], "special") to be yes
    set proc_file to app_broot_core.br_read_preview_file("/proc/self/status", {preview_lines: 1})
    expect proc_file.status to be "blocked"
    set outside to app_broot_core.br_read_preview_file("tests/fixtures/tree/../outside-preview.txt", {root: "tests/fixtures/tree", preview_lines: 1})
    expect outside.status to be "blocked"
    expect text.contains(outside.lines[0], "outside the browse root") to be yes
    set missing to app_broot_core.br_read_preview_file("tests/fixtures/tree/missing-preview.txt", {root: "tests/fixtures/tree", preview_lines: 1})
    expect missing.status to be "error"
end

test "split words and pending scan queue helpers are exercised"
    import app_broot_core
    set words to app_broot_core.br_split_words(" alpha" + bytes.text([9]) + "beta" + bytes.text([10]) + " gamma ")
    expect length(words) to be 3
    expect words[0] to be "alpha"
    expect words[1] to be "beta"
    expect words[2] to be "gamma"
    set state to app_broot_core.br_initial_state("tests/fixtures/tree", app_broot_core.br_default_options())
    set state to app_broot_core.br_queue_scan(state, "tests/fixtures/tree/docs")
    set state to app_broot_core.br_queue_scan(state, "tests/fixtures/tree/docs")
    expect length(state.pending) to be 1
    set state to app_broot_core.br_process_pending(state, 1)
    expect length(state.pending) to be 0
    set saw_docs to no
    for each column in state.columns
        if text.contains(column.path, "/docs") then
            set saw_docs to yes
        end
    end
    expect saw_docs to be yes
end

test "journal load and save keep only the newest bounded entries"
    import app_broot_core
    set journal to "tests/fixtures/tree/data/test_journal_cap.json"
    if files.exists(journal) is yes then
        try
            files.delete(journal)
        catch cleanup_problem
            set cleanup_problem to nothing
        end
    end
    set entries to []
    set i to 0
    while i < 5005
        set entries to push(entries, app_broot_core.br_journal_record("rename", "tests/fixtures/tree/data/src_" + to_text(i), "tests/fixtures/tree/data/dst_" + to_text(i), "applied"))
        set i to i + 1
    end
    expect app_broot_core.br_save_journal(journal, entries) to be yes
    set loaded to app_broot_core.br_load_journal(journal)
    expect length(loaded) to be 5000
    expect text.contains(loaded[0].source, "src_5") to be yes
    expect text.contains(loaded[4999].source, "src_5004") to be yes
    set huge to "x"
    set huge_rounds to 0
    while huge_rounds < 21
        set huge to huge + huge
        set huge_rounds to huge_rounds + 1
    end
    files.write(journal, json.stringify({version: 1, app: "app-broot", entries: [{operation: "rename", source: huge, target: "tests/fixtures/tree/data/dst", status: "applied"}]}) + "\n")
    expect length(app_broot_core.br_load_journal(journal)) to be 0
    if files.exists(journal) is yes then
        try
            files.delete(journal)
        catch cleanup_problem
            set cleanup_problem to nothing
        end
    end
end

test "rename keeps the cursor on the renamed entry"
    import app_broot_core
    set source to "tests/fixtures/tree/data/test_selected_rename.txt"
    set target to "tests/fixtures/tree/data/renamed_selected.txt"
    set journal to "tests/fixtures/tree/data/test_selected_rename_journal.json"
    set cleanup_paths to [source, target, journal]
    for each cleanup_path in cleanup_paths
        if files.exists(cleanup_path) is yes then
            try
                files.delete(cleanup_path)
            catch cleanup_problem
                set cleanup_problem to nothing
            end
        end
    end
    files.write(source, "selected rename\n")
    set state to app_broot_core.br_initial_state("tests/fixtures/tree", app_broot_core.br_default_options())
    set state to app_broot_core.br_open_path(state, "tests/fixtures/tree/data")
    set state.journal_path to journal
    set column to state.columns[state.focus]
    set column to app_broot_core.br_column_select_path(column, source, state.page_size)
    set state to app_broot_core.br_put_current_column(state, column)
    set plan to app_broot_core.br_rename_plan([source], "test_selected_rename", "renamed_selected")
    set applied to app_broot_core.br_apply_rename_plan(state, plan)
    expect applied.ok to be yes
    set selected to app_broot_core.br_selected_entry(applied.state)
    expect selected.path to be target
    for each cleanup_path in cleanup_paths
        if files.exists(cleanup_path) is yes then
            try
                files.delete(cleanup_path)
            catch cleanup_problem
                set cleanup_problem to nothing
            end
        end
    end
end
