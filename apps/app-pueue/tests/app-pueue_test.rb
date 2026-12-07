test "empty state has deterministic daemon defaults"
    import AppPueue
    set t1_state to AppPueue.empty_state(0)
    expect t1_state.format to be "app-pueue-state"
    expect t1_state.version to be 1
    expect t1_state.next_id to be 1
    expect t1_state.next_log_seq to be 1
    expect t1_state.default_group to be "default"
    expect t1_state.paused to be no
    expect length(t1_state.tasks) to be 0
    expect length(t1_state.groups) to be 1
    expect t1_state.groups[0].name to be "default"
    expect t1_state.groups[0].parallel to be 1
    expect t1_state.groups[0].paused to be no
    expect t1_state.max_tasks to be 100000
    expect t1_state.max_log_entries to be 5000
    expect t1_state.max_log_chars to be 1048576
    expect t1_state.stats.added to be 0
    expect AppPueue.group_names(t1_state) to be ["default"]
end
test "state save and load round trip preserves tasks logs groups and counters"
    import AppPueue
    set t2_path to "tests/.pueue_roundtrip.json"
    if files.exists(t2_path) then
        files.delete(t2_path)
    end
    set t2_state to AppPueue.empty_state(0)
    set t2_state to AppPueue.add_group(t2_state, "workers", 2, 5).state
    set t2_added to AppPueue.add_task(t2_state, {command: "printf hello", group: "workers", priority: 3, label: "first", cwd: "/tmp", now: 10}, 10)
    expect t2_added.ok to be yes
    set t2_state to t2_added.state
    set t2_state to AppPueue.append_log(t2_state, 1, "stdout", "hello\n", 11).state
    set t2_saved to AppPueue.save_state(t2_state, t2_path)
    expect t2_saved.ok to be yes
    expect t2_saved.bytes > 0 to be yes
    expect length(t2_saved.checksum) to be 64
    expect files.exists(t2_path + ".tmp") to be no
    set t2_loaded to AppPueue.load_state(t2_path)
    expect t2_loaded.ok to be yes
    expect t2_loaded.missing to be no
    expect t2_loaded.state.next_id to be 2
    expect t2_loaded.state.next_log_seq to be 2
    expect length(t2_loaded.state.groups) to be 2
    expect t2_loaded.state.tasks[0].command to be "printf hello"
    expect t2_loaded.state.tasks[0].priority to be 3
    expect t2_loaded.state.tasks[0].cwd to be "/tmp"
    expect AppPueue.log_text(t2_loaded.state, 1) to be "hello\n"
    files.delete(t2_path)
end
test "add_task validates commands groups and dependencies"
    import AppPueue
    set t3_state to AppPueue.empty_state(0)
    expect AppPueue.add_task(t3_state, {}, 1).ok to be no
    expect AppPueue.add_task(t3_state, {command: "   "}, 1).ok to be no
    expect AppPueue.add_task(t3_state, {command: "true", group: "missing"}, 1).ok to be no
    expect AppPueue.add_task(t3_state, {command: "true", dependencies: [99]}, 1).ok to be no
    expect AppPueue.add_task(t3_state, {command: "true", dependencies: ["x"]}, 1).ok to be no
    set t3_one to AppPueue.add_task(t3_state, {command: "job one", priority: "7", label: "lab", cwd: "/work"}, 10)
    expect t3_one.ok to be yes
    expect t3_one.id to be 1
    expect t3_one.task.status to be "queued"
    expect t3_one.task.priority to be 7
    expect t3_one.task.label to be "lab"
    expect t3_one.task.cwd to be "/work"
    expect t3_one.task.created to be 10
    expect t3_one.task.attempts to be 0
    expect t3_one.task.logs to be []
    set t3_two to AppPueue.add_task(t3_one.state, {command: "job two", paused: yes, dependencies: [1, 1]}, 11)
    expect t3_two.ok to be yes
    expect t3_two.id to be 2
    expect t3_two.task.status to be "paused"
    expect t3_two.task.dependencies to be [1]
    expect t3_two.state.next_id to be 3
    expect t3_two.state.stats.added to be 2
    set t3_limited to AppPueue.empty_state(0)
    set t3_limited.max_tasks to 1
    set t3_limited to AppPueue.add_task(t3_limited, {command: "one"}, 1).state
    expect AppPueue.add_task(t3_limited, {command: "two"}, 2).ok to be no
end
test "find replace remove and clean respect dependencies"
    import AppPueue
    set t4_state to AppPueue.empty_state(0)
    set t4_state to AppPueue.add_task(t4_state, {command: "first"}, 1).state
    set t4_state to AppPueue.add_task(t4_state, {command: "second", dependencies: [1]}, 2).state
    set t4_state to AppPueue.add_task(t4_state, {command: "third"}, 3).state
    set t4_task to AppPueue.find_task(t4_state, 1)
    expect t4_task.command to be "first"
    expect AppPueue.find_task(t4_state, 99) to be nothing
    set t4_task.message to "edited"
    set t4_state to AppPueue.replace_task(t4_state, t4_task)
    expect AppPueue.find_task(t4_state, 1).message to be "edited"
    expect AppPueue.remove_task(t4_state, 1, no, 4).ok to be no
    expect AppPueue.remove_task(t4_state, 3, no, 4).ok to be yes
    expect AppPueue.find_task(AppPueue.remove_task(t4_state, 3, no, 4).state, 3) to be nothing
    set t4_started to AppPueue.tick(t4_state, 5)
    expect length(t4_started.dispatches) to be 1
    expect AppPueue.remove_task(t4_started.state, 1, no, 6).ok to be no
    set t4_forced to AppPueue.remove_task(t4_started.state, 1, yes, 6)
    expect t4_forced.ok to be yes
    expect AppPueue.find_task(t4_forced.state, 2).dependencies to be []
    set t4_clean_state to AppPueue.empty_state(0)
    set t4_clean_state to AppPueue.add_task(t4_clean_state, {command: "a"}, 1).state
    set t4_clean_state to AppPueue.add_task(t4_clean_state, {command: "b", dependencies: [1]}, 2).state
    set t4_clean_state to AppPueue.add_task(t4_clean_state, {command: "c"}, 3).state
    set t4_clean_state to AppPueue.set_group_parallel(t4_clean_state, "default", 3, 4).state
    set t4_clean_state to AppPueue.complete_task(AppPueue.tick(t4_clean_state, 5).state, 3, 0, 6).state
    set t4_clean_one to AppPueue.clean_tasks(t4_clean_state, no, 7)
    expect t4_clean_one.removed to be [3]
    expect length(t4_clean_one.state.tasks) to be 2
    expect AppPueue.clean_tasks(t4_clean_one.state, no, 7).removed to be []
end
test "groups add set pause resume and remove with force"
    import AppPueue
    set t5_state to AppPueue.empty_state(0)
    expect AppPueue.add_group(t5_state, "bad name", 2, 1).ok to be no
    expect AppPueue.add_group(t5_state, "", 2, 1).ok to be no
    set t5_added to AppPueue.add_group(t5_state, "workers", 2, 5)
    expect t5_added.ok to be yes
    expect t5_added.group.name to be "workers"
    expect t5_added.group.parallel to be 2
    set t5_state to t5_added.state
    expect AppPueue.add_group(t5_state, "workers", 3, 6).ok to be no
    set t5_state to AppPueue.set_group_parallel(t5_state, "workers", 4, 7).state
    expect AppPueue.find_group(t5_state, "workers").parallel to be 4
    expect AppPueue.set_group_parallel(t5_state, "nope", 4, 7).ok to be no
    set t5_state to AppPueue.add_task(t5_state, {command: "work", group: "workers"}, 8).state
    set t5_paused to AppPueue.pause_group(t5_state, "workers", 9)
    expect t5_paused.ok to be yes
    expect t5_paused.group.paused to be yes
    expect length(AppPueue.tick(t5_paused.state, 10).dispatches) to be 0
    set t5_resumed to AppPueue.resume_group(t5_paused.state, "workers", 11)
    expect t5_resumed.ok to be yes
    expect length(AppPueue.tick(t5_resumed.state, 12).dispatches) to be 1
    expect AppPueue.remove_group(t5_resumed.state, "workers", no, 13).ok to be no
    set t5_removed to AppPueue.remove_group(t5_resumed.state, "workers", yes, 14)
    expect t5_removed.ok to be yes
    expect AppPueue.find_group(t5_removed.state, "workers") to be nothing
    expect length(t5_removed.state.tasks) to be 0
    expect AppPueue.remove_group(t5_removed.state, "default", yes, 15).ok to be no
    expect AppPueue.remove_group(t5_removed.state, "missing", yes, 15).ok to be no
    set t5_summary to AppPueue.group_summaries(t5_removed.state)
    expect length(t5_summary) to be 1
    expect t5_summary[0].name to be "default"
end
test "tick starts by priority respects parallel slots and global pause"
    import AppPueue
    set t6_state to AppPueue.empty_state(0)
    set t6_state to AppPueue.set_group_parallel(t6_state, "default", 2, 1).state
    set t6_state to AppPueue.add_task(t6_state, {command: "low", priority: 1}, 10).state
    set t6_state to AppPueue.add_task(t6_state, {command: "high one", priority: 10}, 11).state
    set t6_state to AppPueue.add_task(t6_state, {command: "high two", priority: 10}, 12).state
    set t6_state to AppPueue.add_task(t6_state, {command: "later", priority: 5}, 13).state
    set t6_tick to AppPueue.tick(t6_state, 20)
    expect t6_tick.ok to be yes
    expect length(t6_tick.dispatches) to be 2
    expect t6_tick.dispatches[0].id to be 2
    expect t6_tick.dispatches[1].id to be 3
    expect t6_tick.dispatches[0].worker to be 0
    expect t6_tick.dispatches[1].worker to be 1
    expect AppPueue.find_task(t6_tick.state, 2).status to be "running"
    expect AppPueue.find_task(t6_tick.state, 1).status to be "queued"
    set t6_more to AppPueue.tick(t6_tick.state, 21)
    expect length(t6_more.dispatches) to be 0
    set t6_freed to AppPueue.complete_task(t6_more.state, 2, 0, 22)
    expect t6_freed.ok to be yes
    set t6_next to AppPueue.tick(t6_freed.state, 23)
    expect length(t6_next.dispatches) to be 1
    expect t6_next.dispatches[0].id to be 4
    expect t6_next.dispatches[0].worker to be 0
    set t6_freed_two to AppPueue.complete_task(t6_next.state, 4, 0, 24)
    set t6_paused to AppPueue.pause_all(t6_freed_two.state, 25)
    expect t6_paused.state.paused to be yes
    expect length(AppPueue.tick(t6_paused.state, 26).dispatches) to be 0
    set t6_resumed to AppPueue.resume_all(t6_paused.state, 27)
    expect t6_resumed.state.paused to be no
    expect length(AppPueue.tick(t6_resumed.state, 28).dispatches) to be 1
end
test "dependencies wait for success and are skipped after failure"
    import AppPueue
    set t7_state to AppPueue.empty_state(0)
    set t7_state to AppPueue.add_task(t7_state, {command: "base"}, 1).state
    set t7_state to AppPueue.add_task(t7_state, {command: "child", dependencies: [1]}, 2).state
    set t7_first to AppPueue.tick(t7_state, 10)
    expect length(t7_first.dispatches) to be 1
    expect t7_first.dispatches[0].id to be 1
    set t7_waiting to AppPueue.tick(t7_first.state, 11)
    expect length(t7_waiting.dispatches) to be 0
    set t7_done to AppPueue.complete_task(t7_waiting.state, 1, 0, 12)
    set t7_child to AppPueue.tick(t7_done.state, 13)
    expect length(t7_child.dispatches) to be 1
    expect t7_child.dispatches[0].id to be 2
    set t7_fail_state to AppPueue.empty_state(0)
    set t7_fail_state to AppPueue.add_task(t7_fail_state, {command: "bad"}, 20).state
    set t7_fail_state to AppPueue.add_task(t7_fail_state, {command: "blocked", dependencies: [1]}, 21).state
    set t7_fail_state to AppPueue.add_task(t7_fail_state, {command: "transitive", dependencies: [2]}, 22).state
    set t7_bad_tick to AppPueue.tick(t7_fail_state, 23)
    set t7_bad_done to AppPueue.complete_task(t7_bad_tick.state, 1, 9, 24)
    set t7_skipped to AppPueue.tick(t7_bad_done.state, 25)
    expect length(t7_skipped.dispatches) to be 0
    expect AppPueue.find_task(t7_skipped.state, 2).status to be "skipped"
    expect AppPueue.find_task(t7_skipped.state, 3).status to be "skipped"
    expect contains(AppPueue.find_task(t7_skipped.state, 2).message, "Dependency task 1") to be yes
    expect t7_skipped.state.stats.skipped to be 2
end
test "log streaming appends reads follows and keeps task attribution"
    import AppPueue
    set t8_state to AppPueue.empty_state(0)
    set t8_state to AppPueue.add_task(t8_state, {command: "log job"}, 1).state
    set t8_state to AppPueue.add_task(t8_state, {command: "second job"}, 2).state
    set t8_first to AppPueue.append_log(t8_state, 1, "stdout", "hello\n", 10)
    expect t8_first.seq to be 1
    set t8_state to AppPueue.append_log(t8_first.state, 1, "stderr", "warn\n", 11).state
    set t8_state to AppPueue.append_log(t8_state, 2, "stdout", "other", 12).state
    expect AppPueue.append_log(t8_state, 1, "bogus", "x", 13).ok to be no
    expect AppPueue.append_log(t8_state, 99, "stdout", "x", 13).ok to be no
    expect AppPueue.log_text(t8_state, 1) to be "hello\nwarn\n"
    set t8_one to AppPueue.read_log(t8_state, 1, 0, 1)
    expect t8_one.ok to be yes
    expect length(t8_one.entries) to be 1
    expect t8_one.entries[0].stream to be "stdout"
    expect t8_one.entries[0].text to be "hello\n"
    expect t8_one.next_cursor to be 1
    expect t8_one.truncated to be no
    set t8_two to AppPueue.read_log(t8_state, 1, t8_one.next_cursor, 10)
    expect length(t8_two.entries) to be 1
    expect t8_two.entries[0].seq to be 2
    expect t8_two.entries[0].stream to be "stderr"
    expect t8_two.next_cursor to be 2
    set t8_follow to AppPueue.follow_logs(t8_state, 0, 10)
    expect length(t8_follow.entries) to be 3
    expect t8_follow.entries[0].task to be 1
    expect t8_follow.entries[1].task to be 1
    expect t8_follow.entries[2].task to be 2
    expect t8_follow.next_cursor to be 3
    set t8_later to AppPueue.follow_logs(t8_state, 2, 10)
    expect length(t8_later.entries) to be 1
    expect t8_later.entries[0].seq to be 3
end
test "log caps drop oldest entries and report truncation"
    import AppPueue
    set t9_state to AppPueue.empty_state(0)
    set t9_state.max_log_entries to 2
    set t9_state to AppPueue.add_task(t9_state, {command: "cap"}, 1).state
    set t9_state to AppPueue.append_log(t9_state, 1, "stdout", "a", 2).state
    set t9_state to AppPueue.append_log(t9_state, 1, "stdout", "b", 3).state
    set t9_state to AppPueue.append_log(t9_state, 1, "stdout", "c", 4).state
    set t9_task to AppPueue.find_task(t9_state, 1)
    expect length(t9_task.logs) to be 2
    expect t9_task.logs[0].seq to be 2
    expect t9_task.logs[1].seq to be 3
    expect t9_task.log_dropped to be 1
    expect t9_task.log_truncated to be yes
    set t9_stale to AppPueue.read_log(t9_state, 1, 0, 10)
    expect t9_stale.truncated to be yes
    expect length(t9_stale.entries) to be 2
    set t9_fresh to AppPueue.read_log(t9_state, 1, 1, 10)
    expect t9_fresh.truncated to be no
    set t9_chars to AppPueue.empty_state(0)
    set t9_chars.max_log_chars to 5
    set t9_chars to AppPueue.add_task(t9_chars, {command: "chars"}, 1).state
    set t9_chars to AppPueue.append_log(t9_chars, 1, "stdout", "abcdef", 2).state
    expect length(AppPueue.find_task(t9_chars, 1).logs) to be 0
    expect AppPueue.read_log(t9_chars, 1, 0, 10).truncated to be yes
end
test "completion pause resume restart fail and kill update lifecycle fields"
    import AppPueue
    set t10_state to AppPueue.empty_state(0)
    set t10_state to AppPueue.add_task(t10_state, {command: "life"}, 1).state
    set t10_tick to AppPueue.tick(t10_state, 2)
    set t10_state to t10_tick.state
    expect AppPueue.find_task(t10_state, 1).status to be "running"
    set t10_paused to AppPueue.pause_task(t10_state, 1, 3)
    expect t10_paused.ok to be yes
    expect t10_paused.task.status to be "paused"
    expect t10_paused.task.worker to be 0
    expect length(AppPueue.tick(t10_paused.state, 4).dispatches) to be 0
    set t10_resumed to AppPueue.resume_task(t10_paused.state, 1, 5)
    expect t10_resumed.task.status to be "running"
    set t10_done to AppPueue.complete_task(t10_resumed.state, 1, 0, 6)
    expect t10_done.task.status to be "success"
    expect t10_done.task.exit_code to be 0
    expect t10_done.task.worker to be nothing
    expect t10_done.state.stats.succeeded to be 1
    expect AppPueue.complete_task(t10_done.state, 1, 0, 7).ok to be no
    set t10_fail_state to AppPueue.empty_state(0)
    set t10_fail_state to AppPueue.add_task(t10_fail_state, {command: "fail me"}, 10).state
    set t10_fail_state to AppPueue.tick(t10_fail_state, 11).state
    set t10_failed to AppPueue.fail_task(t10_fail_state, 1, "bad exit", 12)
    expect t10_failed.task.status to be "failed"
    expect t10_failed.task.message to be "bad exit"
    expect t10_failed.state.stats.failed to be 1
    set t10_kill_state to AppPueue.empty_state(0)
    set t10_kill_state to AppPueue.add_task(t10_kill_state, {command: "kill queued"}, 20).state
    set t10_killed to AppPueue.kill_task(t10_kill_state, 1, 21)
    expect t10_killed.task.status to be "killed"
    expect t10_killed.state.stats.killed to be 1
    expect AppPueue.kill_task(t10_killed.state, 1, 22).ok to be no
    set t10_all_state to AppPueue.empty_state(0)
    set t10_all_state to AppPueue.add_task(t10_all_state, {command: "one"}, 30).state
    set t10_all_state to AppPueue.add_task(t10_all_state, {command: "two"}, 31).state
    set t10_all to AppPueue.kill_all(t10_all_state, 32)
    expect length(t10_all.killed) to be 2
    expect t10_all.state.stats.killed to be 2
    set t10_restart to AppPueue.restart_task(t10_all.state, 1, {clear_logs: yes}, 33)
    expect t10_restart.ok to be yes
    expect t10_restart.task.status to be "queued"
    expect t10_restart.task.worker to be nothing
    expect t10_restart.state.stats.restarted to be 1
    set t10_pause_q to AppPueue.pause_task(t10_restart.state, 1, 34)
    expect t10_pause_q.task.status to be "paused"
    set t10_resume_q to AppPueue.resume_task(t10_pause_q.state, 1, 35)
    expect t10_resume_q.task.status to be "queued"
end
test "persistence rejects tampering and can recover a corrupt file"
    import AppPueue
    set t11_path to "tests/.pueue_corrupt.json"
    set t11_backup to t11_path + ".corrupt"
    if files.exists(t11_path) then
        files.delete(t11_path)
    end
    if files.exists(t11_backup) then
        files.delete(t11_backup)
    end
    set t11_state to AppPueue.empty_state(0)
    set t11_state to AppPueue.add_task(t11_state, {command: "persist"}, 1).state
    expect AppPueue.save_state(t11_state, t11_path).ok to be yes
    expect AppPueue.load_state(t11_path).ok to be yes
    set t11_text to files.read(t11_path)
    set t11_first to text.slice(t11_text, 0, 1)
    set t11_replacement to "0"
    if t11_first is "0" then
        set t11_replacement to "1"
    end
    set t11_tampered to t11_replacement + text.slice(t11_text, 1, length(t11_text) - 1)
    expect t11_tampered is not t11_text to be yes
    files.write(t11_path, t11_tampered)
    expect AppPueue.load_state(t11_path).ok to be no
    expect AppPueue.open_daemon({path: t11_path, now: 5}).ok to be no
    set t11_recovered to AppPueue.open_daemon({path: t11_path, now: 6, recover: yes})
    expect t11_recovered.ok to be yes
    expect t11_recovered.repaired to be yes
    expect files.exists(t11_backup) to be yes
    expect length(t11_recovered.state.tasks) to be 0
    files.write(t11_path, "not a state file")
    expect AppPueue.load_state(t11_path).ok to be no
    set t11_reset to AppPueue.open_daemon({path: t11_path, now: 7, reset: yes})
    expect t11_reset.ok to be yes
    expect t11_reset.created to be yes
    expect files.exists(t11_path) to be yes
    if files.exists(t11_backup) then
        files.delete(t11_backup)
    end
    files.delete(t11_path)
    set t11_missing to AppPueue.load_state(t11_path)
    expect t11_missing.ok to be no
    expect t11_missing.missing to be yes
    set t11_opened to AppPueue.open_daemon({path: t11_path, now: 8})
    expect t11_opened.ok to be yes
    expect t11_opened.created to be yes
    expect files.exists(t11_path) to be yes
    files.delete(t11_path)
    expect AppPueue.save_state(t11_state, "").ok to be no
    expect AppPueue.load_state("").ok to be no
end
test "protocol request and line handlers cover queue lifecycle"
    import AppPueue
    set t12_state to AppPueue.empty_state(0)
    set t12_add to AppPueue.handle_request(t12_state, {action: "add", command: "echo hi", priority: 2}, 10)
    expect t12_add.ok to be yes
    expect t12_add.response.ok to be yes
    expect t12_add.response.data.id to be 1
    expect t12_add.response.data.status to be "queued"
    set t12_state to t12_add.state
    set t12_list to AppPueue.handle_request(t12_state, {action: "list"}, 11)
    expect length(t12_list.response.data) to be 1
    set t12_tick to AppPueue.handle_request(t12_state, {action: "tick"}, 12)
    expect length(t12_tick.response.data) to be 1
    expect t12_tick.response.data[0].id to be 1
    set t12_state to t12_tick.state
    set t12_output to AppPueue.handle_request(t12_state, {action: "output", id: 1, stream: "stdout", text: "hello"}, 13)
    expect t12_output.response.data.seq to be 1
    set t12_state to t12_output.state
    set t12_log to AppPueue.handle_request(t12_state, {action: "log", id: 1, cursor: 0}, 14)
    expect t12_log.response.data.text to be "hello"
    expect t12_log.response.data.next_cursor to be 1
    set t12_finish to AppPueue.handle_request(t12_state, {action: "finish", id: 1, exit_code: 0}, 15)
    expect t12_finish.response.data.status to be "success"
    set t12_state to t12_finish.state
    set t12_status_text to AppPueue.handle_request(t12_state, {action: "status", id: "1"}, 16)
    expect t12_status_text.response.data.status to be "success"
    set t12_follow to AppPueue.handle_request(t12_state, {action: "follow", cursor: 0}, 16)
    expect length(t12_follow.response.data.entries) to be 1
    set t12_groups to AppPueue.handle_request(t12_state, {action: "groups"}, 17)
    expect length(t12_groups.response.data) to be 1
    set t12_stats to AppPueue.handle_request(t12_state, {action: "stats"}, 18)
    expect t12_stats.response.data.success to be 1
    set t12_version to AppPueue.handle_request(t12_state, {action: "version"}, 19)
    expect t12_version.response.data.version to be "0.1.0"
    set t12_help to AppPueue.handle_request(t12_state, {action: "help"}, 19)
    expect contains(t12_help.response.data, "daemon-backed") to be yes
    set t12_group_add to AppPueue.handle_request(t12_state, {action: "group_add", name: "proto", parallel: 2}, 19)
    expect t12_group_add.response.data.name to be "proto"
    set t12_state to t12_group_add.state
    set t12_group_parallel to AppPueue.handle_request(t12_state, {action: "group_parallel", name: "proto", parallel: 3}, 19)
    expect t12_group_parallel.response.data.parallel to be 3
    set t12_group_pause to AppPueue.handle_request(t12_group_parallel.state, {action: "group_pause", name: "proto"}, 19)
    expect t12_group_pause.response.data.paused to be yes
    set t12_group_resume to AppPueue.handle_request(t12_group_pause.state, {action: "group_resume", name: "proto"}, 19)
    expect t12_group_resume.response.data.paused to be no
    set t12_group_remove to AppPueue.handle_request(t12_group_resume.state, {action: "group_remove", name: "proto"}, 19)
    expect t12_group_remove.response.data.removed to be 0
    set t12_state to t12_group_remove.state
    set t12_unknown to AppPueue.handle_request(t12_state, {action: "nope"}, 20)
    expect t12_unknown.ok to be no
    expect t12_unknown.response.ok to be no
    set t12_bad_json to AppPueue.handle_line(t12_state, "not json", 21)
    expect t12_bad_json.ok to be no
    expect contains(t12_bad_json.output, "\"ok\": false") to be yes
    set t12_line to AppPueue.handle_line(t12_state, json.stringify({action: "add", command: "line job"}), 22)
    expect t12_line.ok to be yes
    expect json.parse(t12_line.output).data.id to be 2
    set t12_kill_all to AppPueue.handle_request(t12_line.state, {action: "kill"}, 23)
    expect t12_kill_all.ok to be yes
    expect length(t12_kill_all.response.data.killed) to be 1
    set t12_paused to AppPueue.handle_request(t12_kill_all.state, {action: "pause"}, 24)
    expect t12_paused.state.paused to be yes
    set t12_resumed to AppPueue.handle_request(t12_paused.state, {action: "resume"}, 25)
    expect t12_resumed.state.paused to be no
end
test "CLI commands persist state parse options and print deterministic output"
    import AppPueue
    set t13_path to "tests/.pueue_cli.json"
    if files.exists(t13_path) then
        files.delete(t13_path)
    end
    set t13_add to AppPueue.run_command(t13_path, ["add", "echo", "one", "--priority", "4", "--label", "cli"], 10)
    expect t13_add.ok to be yes
    expect contains(t13_add.output, "Added task 1") to be yes
    set t13_add_after to AppPueue.run_command(t13_path, ["add", "echo", "two", "--after", "1"], 11)
    expect t13_add_after.ok to be yes
    set t13_list to AppPueue.run_command(t13_path, ["list"], 12)
    expect t13_list.ok to be yes
    expect contains(t13_list.output, "echo one") to be yes
    expect contains(t13_list.output, "echo two") to be yes
    set t13_tick to AppPueue.run_command(t13_path, ["tick"], 13)
    expect length(t13_tick.state.tasks) to be 2
    expect contains(t13_tick.output, "Started task 1") to be yes
    set t13_output to AppPueue.run_command(t13_path, ["output", "1", "hello", "--stream", "stdout"], 14)
    expect t13_output.ok to be yes
    set t13_finish to AppPueue.run_command(t13_path, ["finish", "1", "0"], 15)
    expect contains(t13_finish.output, "success") to be yes
    set t13_second_tick to AppPueue.run_command(t13_path, ["tick"], 16)
    expect contains(t13_second_tick.output, "Started task 2") to be yes
    set t13_log to AppPueue.run_command(t13_path, ["log", "1"], 17)
    expect t13_log.output to be "hello"
    set t13_follow to AppPueue.run_command(t13_path, ["follow", "--json"], 18)
    expect length(json.parse(t13_follow.output).entries) to be 1
    set t13_groups to AppPueue.run_command(t13_path, ["groups", "--json"], 19)
    expect length(json.parse(t13_groups.output)) to be 1
    set t13_group_add to AppPueue.run_command(t13_path, ["group", "add", "workers", "2"], 20)
    expect t13_group_add.ok to be yes
    set t13_group_parallel to AppPueue.run_command(t13_path, ["group", "parallel", "workers", "3"], 21)
    expect t13_group_parallel.ok to be yes
    set t13_group_pause to AppPueue.run_command(t13_path, ["group", "pause", "workers"], 22)
    expect t13_group_pause.ok to be yes
    set t13_group_resume to AppPueue.run_command(t13_path, ["group", "resume", "workers"], 23)
    expect t13_group_resume.ok to be yes
    set t13_group_remove to AppPueue.run_command(t13_path, ["group", "remove", "workers"], 24)
    expect t13_group_remove.ok to be yes
    set t13_stats to AppPueue.run_command(t13_path, ["stats", "--json"], 25)
    expect json.parse(t13_stats.output).success to be 1
    set t13_help to AppPueue.run_command(t13_path, ["help"], 26)
    expect contains(t13_help.output, "daemon-backed") to be yes
    set t13_version to AppPueue.run_command(t13_path, ["version"], 27)
    expect t13_version.output to be "app-pueue 0.1.0"
    set t13_unknown to AppPueue.run_command(t13_path, ["nope"], 28)
    expect t13_unknown.ok to be no
    set t13_pure to AppPueue.run_command(AppPueue.empty_state(0), ["add", "--", "echo", "--flag", "value"], 30)
    expect t13_pure.ok to be yes
    expect t13_pure.state.tasks[0].command to be "echo --flag value"
    set t13_now_override to AppPueue.run_command(AppPueue.empty_state(0), ["add", "clock", "--now", "99"], 1)
    expect t13_now_override.state.tasks[0].created to be 99
    files.delete(t13_path)
end
test "log export and formatted reports remain deterministic"
    import AppPueue
    set t14_path to "tests/.pueue_export.log"
    if files.exists(t14_path) then
        files.delete(t14_path)
    end
    set t14_state to AppPueue.empty_state(0)
    set t14_state to AppPueue.add_task(t14_state, {command: "unicode", priority: 2}, 1).state
    set t14_state to AppPueue.append_log(t14_state, 1, "stdout", "héllo\n", 2).state
    set t14_state to AppPueue.append_log(t14_state, 1, "stderr", "wörld\n", 3).state
    set t14_export to AppPueue.export_log(t14_state, 1, t14_path, 4)
    expect t14_export.ok to be yes
    expect files.read(t14_path) to be "héllo\nwörld\n"
    expect files.exists(t14_path) to be yes
    set t14_table to AppPueue.format_task_table(AppPueue.list_tasks(t14_state, {}))
    expect contains(t14_table, "ID") to be yes
    expect contains(t14_table, "unicode") to be yes
    expect contains(t14_table, "queued") to be yes
    set t14_group_line to AppPueue.format_group_line(AppPueue.group_summaries(t14_state)[0])
    expect contains(t14_group_line, "default") to be yes
    expect contains(t14_group_line, "parallel=1") to be yes
    set t14_summary to AppPueue.state_summary(t14_state)
    expect t14_summary.format to be "app-pueue-state"
    expect t14_summary.stats.tasks to be 1
    expect t14_summary.stats.log_entries to be 2
    set t14_logs to AppPueue.format_log_entries(AppPueue.read_log(t14_state, 1, 0, 10).entries)
    expect contains(t14_logs, "[stdout] héllo") to be yes
    expect contains(t14_logs, "[stderr] wörld") to be yes
    expect AppPueue.export_log(t14_state, 99, t14_path, 5).ok to be no
    expect AppPueue.export_log(t14_state, 1, "", 5).ok to be no
    files.delete(t14_path)
end
test "unicode multi-line logs survive save load and streaming"
    import AppPueue
    set t15_path to "tests/.pueue_unicode.json"
    if files.exists(t15_path) then
        files.delete(t15_path)
    end
    set t15_state to AppPueue.empty_state(0)
    set t15_state to AppPueue.add_task(t15_state, {command: "unicode"}, 1).state
    set t15_text to "line one\nline two\ttab é \"quote\"\n"
    set t15_state to AppPueue.append_log(t15_state, 1, "stdout", t15_text, 2).state
    expect AppPueue.save_state(t15_state, t15_path).ok to be yes
    set t15_loaded to AppPueue.load_state(t15_path)
    expect t15_loaded.ok to be yes
    expect AppPueue.log_text(t15_loaded.state, 1) to be t15_text
    set t15_entries to AppPueue.read_log(t15_loaded.state, 1, 0, 10).entries
    expect length(t15_entries) to be 1
    expect t15_entries[0].text to be t15_text
    expect t15_loaded.state.stats.log_chars to be length(bytes.from_text(t15_text))
    files.delete(t15_path)
end
test "daemon status opens a missing state and reports summaries"
    import AppPueue
    set t16_path to "tests/.pueue_status.json"
    if files.exists(t16_path) then
        files.delete(t16_path)
    end
    set t16_status to AppPueue.daemon_status(t16_path)
    expect t16_status.ok to be yes
    expect t16_status.created to be yes
    expect t16_status.summary.stats.tasks to be 0
    expect files.exists(t16_path) to be yes
    set t16_opened to AppPueue.open_daemon({path: t16_path, now: 10, parallel: 3, max_log_entries: 7})
    expect t16_opened.ok to be yes
    expect t16_opened.created to be no
    expect t16_opened.state.groups[0].parallel to be 3
    expect t16_opened.state.max_log_entries to be 7
    set t16_status_two to AppPueue.daemon_status(t16_path)
    expect t16_status_two.ok to be yes
    expect t16_status_two.created to be no
    files.delete(t16_path)
end
test "normalize_state repairs partial persisted records"
    import AppPueue
    set t17_partial to {format: "app-pueue-state", version: 1, next_id: 4, next_log_seq: 3, tasks: [{id: 7, command: "partial", group: "default", status: "queued", priority: 2, created: 1, enqueued: 1}], groups: [{name: "default", parallel: 2}]}
    set t17_state to AppPueue.normalize_state(t17_partial)
    expect t17_state.default_group to be "default"
    expect t17_state.paused to be no
    expect t17_state.max_tasks to be 100000
    expect t17_state.max_log_entries to be 5000
    expect t17_state.max_log_chars to be 1048576
    expect t17_state.stats.added to be 0
    expect t17_state.stats.log_chars to be 0
    expect t17_state.groups[0].paused to be no
    expect t17_state.groups[0].created to be 0
    expect t17_state.tasks[0].dependencies to be []
    expect t17_state.tasks[0].logs to be []
    expect t17_state.tasks[0].log_chars to be 0
    expect t17_state.tasks[0].attempts to be 0
    expect t17_state.tasks[0].label to be ""
    expect t17_state.tasks[0].cwd to be ""
    expect t17_state.tasks[0].env to be {}
    expect t17_state.tasks[0].message to be ""
    expect t17_state.tasks[0].worker to be nothing
    expect t17_state.created to be 0
    expect t17_state.updated to be 0
end
test "run_command rejects malformed arguments without touching the daemon"
    import AppPueue
    set t18_result to AppPueue.run_command(AppPueue.empty_state(0), "not a list", 1)
    expect t18_result.ok to be no
    expect contains(t18_result.message, "Arguments must be a list") to be yes
    set t18_path to "tests/.pueue_badargs.json"
    if files.exists(t18_path) then
        files.delete(t18_path)
    end
    set t18_file_result to AppPueue.run_command(t18_path, 42, 1)
    expect t18_file_result.ok to be no
    expect files.exists(t18_path) to be no
    set t18_help to AppPueue.run_command(t18_path, ["help"], 1)
    expect t18_help.ok to be yes
    expect files.exists(t18_path) to be no
    set t18_version to AppPueue.run_command(t18_path, ["version"], 1)
    expect t18_version.ok to be yes
    expect files.exists(t18_path) to be no
end
test "CLI lifecycle status pause resume kill restart remove clean save"
    import AppPueue
    set t19_path to "tests/.pueue_lifecycle.json"
    set t19_save to "tests/.pueue_lifecycle_saved.json"
    if files.exists(t19_path) then
        files.delete(t19_path)
    end
    if files.exists(t19_save) then
        files.delete(t19_save)
    end
    set t19_add to AppPueue.run_command(t19_path, ["add", "life"], 1)
    expect t19_add.ok to be yes
    set t19_tick to AppPueue.run_command(t19_path, ["tick"], 2)
    expect t19_tick.ok to be yes
    set t19_status to AppPueue.run_command(t19_path, ["status", "1", "--json"], 3)
    expect json.parse(t19_status.output).status to be "running"
    set t19_pause to AppPueue.run_command(t19_path, ["pause", "1"], 4)
    expect t19_pause.ok to be yes
    expect AppPueue.load_state(t19_path).state.tasks[0].status to be "paused"
    set t19_resume to AppPueue.run_command(t19_path, ["resume", "1"], 5)
    expect t19_resume.ok to be yes
    expect AppPueue.load_state(t19_path).state.tasks[0].status to be "running"
    set t19_finish to AppPueue.run_command(t19_path, ["finish", "1", "0"], 6)
    expect t19_finish.ok to be yes
    set t19_restart to AppPueue.run_command(t19_path, ["restart", "1", "--clear-logs"], 7)
    expect t19_restart.ok to be yes
    expect AppPueue.load_state(t19_path).state.tasks[0].status to be "queued"
    set t19_remove to AppPueue.run_command(t19_path, ["remove", "1"], 8)
    expect t19_remove.ok to be yes
    set t19_add_kill to AppPueue.run_command(t19_path, ["add", "kill me"], 9)
    set t19_tick_kill to AppPueue.run_command(t19_path, ["tick"], 10)
    set t19_kill to AppPueue.run_command(t19_path, ["kill", "2"], 11)
    expect t19_kill.ok to be yes
    expect AppPueue.load_state(t19_path).state.tasks[0].status to be "killed"
    set t19_add_fail to AppPueue.run_command(t19_path, ["add", "fail me"], 12)
    set t19_tick_fail to AppPueue.run_command(t19_path, ["tick"], 13)
    set t19_fail to AppPueue.run_command(t19_path, ["fail", "3", "bad", "reason"], 14)
    expect t19_fail.ok to be yes
    expect AppPueue.load_state(t19_path).state.tasks[1].status to be "failed"
    set t19_saved to AppPueue.run_command(t19_path, ["save", t19_save], 15)
    expect t19_saved.ok to be yes
    expect AppPueue.load_state(t19_save).ok to be yes
    set t19_clean to AppPueue.run_command(t19_path, ["clean"], 16)
    expect t19_clean.ok to be yes
    expect length(AppPueue.load_state(t19_path).state.tasks) to be 0
    set t19_add_pause_all to AppPueue.run_command(t19_path, ["add", "paused queue"], 17)
    set t19_pause_all to AppPueue.run_command(t19_path, ["pause", "all"], 18)
    expect t19_pause_all.ok to be yes
    expect AppPueue.load_state(t19_path).state.paused to be yes
    set t19_start_all to AppPueue.run_command(t19_path, ["start", "all"], 19)
    expect t19_start_all.ok to be yes
    expect AppPueue.load_state(t19_path).state.paused to be no
    set t19_kill_all to AppPueue.run_command(t19_path, ["kill", "all"], 20)
    expect t19_kill_all.ok to be yes
    expect AppPueue.load_state(t19_path).state.tasks[0].status to be "killed"
    files.delete(t19_path)
    files.delete(t19_save)
end
test "tick batch limit provides bounded dispatch backpressure"
    import AppPueue
    set ta_state to AppPueue.empty_state(0)
    set ta_state to AppPueue.set_group_parallel(ta_state, "default", 3, 1).state
    set ta_state to AppPueue.add_task(ta_state, {command: "a", priority: 9}, 1).state
    set ta_state to AppPueue.add_task(ta_state, {command: "b", priority: 8}, 1).state
    set ta_state to AppPueue.add_task(ta_state, {command: "c", priority: 7}, 1).state
    set ta_one to AppPueue.tick_internal(ta_state, 2, 2)
    expect length(ta_one.dispatches) to be 2
    expect AppPueue.find_task(ta_one.state, 1).status to be "running"
    expect AppPueue.find_task(ta_one.state, 2).status to be "running"
    expect AppPueue.find_task(ta_one.state, 3).status to be "queued"
    expect ta_one.state.stats.started to be 2
    set ta_rest to AppPueue.tick(ta_one.state, 3)
    expect length(ta_rest.dispatches) to be 1
    expect ta_rest.dispatches[0].id to be 3
    expect length(AppPueue.tick(ta_rest.state, 4).dispatches) to be 0
end
test "groups dispatch independently with per-group worker slots"
    import AppPueue
    set tb_state to AppPueue.empty_state(0)
    set tb_state to AppPueue.set_group_parallel(tb_state, "default", 1, 1).state
    set tb_state to AppPueue.add_group(tb_state, "batch", 2, 1).state
    set tb_state to AppPueue.add_task(tb_state, {command: "d1"}, 2).state
    set tb_state to AppPueue.add_task(tb_state, {command: "b1", group: "batch"}, 3).state
    set tb_state to AppPueue.add_task(tb_state, {command: "b2", group: "batch"}, 4).state
    set tb_state to AppPueue.add_task(tb_state, {command: "d2"}, 5).state
    set tb_tick to AppPueue.tick(tb_state, 6)
    expect length(tb_tick.dispatches) to be 3
    set tb_pause to AppPueue.pause_group(tb_tick.state, "batch", 7)
    expect length(AppPueue.tick(tb_pause.state, 8).dispatches) to be 0
    set tb_done to AppPueue.complete_task(tb_pause.state, 1, 0, 9)
    set tb_third to AppPueue.tick(tb_done.state, 10)
    expect length(tb_third.dispatches) to be 1
    expect tb_third.dispatches[0].id to be 4
    expect tb_third.dispatches[0].worker to be 0
    set tb_summary to AppPueue.group_summaries(tb_third.state)
    expect length(tb_summary) to be 2
    expect tb_summary[0].name to be "batch"
    expect tb_summary[1].name to be "default"
end
test "persistence preserves pause flags lifecycle dependencies and logs"
    import AppPueue
    set tc_path to "tests/.pueue_preserve.json"
    if files.exists(tc_path) then
        files.delete(tc_path)
    end
    set tc_state to AppPueue.empty_state(0)
    set tc_state to AppPueue.add_group(tc_state, "g", 2, 1).state
    set tc_state to AppPueue.add_task(tc_state, {command: "one"}, 2).state
    set tc_state to AppPueue.add_task(tc_state, {command: "two", dependencies: [1], group: "g"}, 3).state
    set tc_state to AppPueue.tick(tc_state, 4).state
    set tc_state to AppPueue.append_log(tc_state, 1, "stderr", "boom\n", 5).state
    set tc_state to AppPueue.fail_task(tc_state, 1, "bad", 6).state
    set tc_state to AppPueue.pause_all(tc_state, 7).state
    set tc_state to AppPueue.pause_group(tc_state, "g", 8).state
    expect AppPueue.save_state(tc_state, tc_path).ok to be yes
    set tc_loaded to AppPueue.load_state(tc_path)
    expect tc_loaded.ok to be yes
    expect tc_loaded.state.paused to be yes
    expect AppPueue.find_group(tc_loaded.state, "g").paused to be yes
    set tc_one to AppPueue.find_task(tc_loaded.state, 1)
    expect tc_one.status to be "failed"
    expect tc_one.finished to be 6
    expect tc_one.attempts to be 1
    expect tc_one.worker to be nothing
    expect tc_one.exit_code to be nothing
    expect AppPueue.find_task(tc_loaded.state, 2).dependencies to be [1]
    expect AppPueue.log_text(tc_loaded.state, 1) to be "boom\n"
    expect AppPueue.find_task(tc_loaded.state, 1).log_chars to be 5
    expect AppPueue.find_task(tc_loaded.state, 1).last_log_seq to be 1
    expect tc_loaded.state.next_log_seq to be 2
    files.delete(tc_path)
end
test "path guards reject non-text and empty values"
    import AppPueue
    set td_state to AppPueue.empty_state(0)
    set td_state to AppPueue.add_task(td_state, {command: "x"}, 1).state
    expect AppPueue.save_state(td_state, 42).ok to be no
    expect AppPueue.save_state(td_state, nothing).ok to be no
    expect AppPueue.load_state(42).ok to be no
    expect AppPueue.load_state(nothing).ok to be no
    expect AppPueue.export_log(td_state, 1, 42, 2).ok to be no
    expect AppPueue.export_log(td_state, 1, nothing, 2).ok to be no
    expect AppPueue.export_log(td_state, 1, "", 2).ok to be no
end
test "CLI start pause kill without target act on all tasks"
    import AppPueue
    set te_path to "tests/.pueue_all.json"
    if files.exists(te_path) then
        files.delete(te_path)
    end
    set te_add to AppPueue.run_command(te_path, ["add", "one"], 1)
    expect te_add.ok to be yes
    set te_pause to AppPueue.run_command(te_path, ["pause"], 2)
    expect te_pause.ok to be yes
    expect AppPueue.load_state(te_path).state.paused to be yes
    set te_start to AppPueue.run_command(te_path, ["start"], 3)
    expect te_start.ok to be yes
    expect AppPueue.load_state(te_path).state.paused to be no
    set te_kill to AppPueue.run_command(te_path, ["kill"], 4)
    expect te_kill.ok to be yes
    expect AppPueue.load_state(te_path).state.tasks[0].status to be "killed"
    files.delete(te_path)
end
test "CLI and protocol tick limit bound dispatches"
    import AppPueue
    set tf_path to "tests/.pueue_limit.json"
    if files.exists(tf_path) then
        files.delete(tf_path)
    end
    set tf_state to AppPueue.empty_state(0)
    set tf_state to AppPueue.set_group_parallel(tf_state, "default", 3, 1).state
    set tf_state to AppPueue.add_task(tf_state, {command: "a"}, 1).state
    set tf_state to AppPueue.add_task(tf_state, {command: "b"}, 1).state
    set tf_state to AppPueue.add_task(tf_state, {command: "c"}, 1).state
    expect AppPueue.save_state(tf_state, tf_path).ok to be yes
    set tf_cli to AppPueue.run_command(tf_path, ["tick", "--limit", "1"], 2)
    expect tf_cli.ok to be yes
    expect AppPueue.load_state(tf_path).state.stats.started to be 1
    set tf_proto_state to AppPueue.empty_state(0)
    set tf_proto_state to AppPueue.set_group_parallel(tf_proto_state, "default", 3, 1).state
    set tf_proto_state to AppPueue.add_task(tf_proto_state, {command: "a"}, 1).state
    set tf_proto_state to AppPueue.add_task(tf_proto_state, {command: "b"}, 1).state
    set tf_proto to AppPueue.handle_request(tf_proto_state, {action: "tick", limit: 1}, 2)
    expect length(tf_proto.response.data) to be 1
    expect tf_proto.state.stats.started to be 1
    files.delete(tf_path)
end
test "group parallel clamps to safe bounds"
    import AppPueue
    set tg_state to AppPueue.empty_state(0)
    set tg_zero to AppPueue.set_group_parallel(tg_state, "default", 0, 1)
    expect tg_zero.group.parallel to be 1
    set tg_huge to AppPueue.set_group_parallel(tg_state, "default", 999999, 1)
    expect tg_huge.group.parallel to be 1024
    set tg_add to AppPueue.add_group(tg_state, "x", 0, 1)
    expect tg_add.group.parallel to be 1
    set tg_negative to AppPueue.set_group_parallel(tg_state, "default", -5, 1)
    expect tg_negative.group.parallel to be 1
end
test "dependency validation bounds huge lists and deduplicates"
    import AppPueue
    set bd_state to AppPueue.empty_state(0)
    set bd_state to AppPueue.add_task(bd_state, {command: "base"}, 1).state
    set bd_dedup to AppPueue.add_task(bd_state, {command: "child", dependencies: [1, 1, 1]}, 2)
    expect bd_dedup.ok to be yes
    expect bd_dedup.task.dependencies to be [1]
    set bd_many to []
    set bd_i to 0
    while bd_i < 1001
        set bd_many to push(bd_many, 1)
        set bd_i to bd_i + 1
    end
    set bd_rejected to AppPueue.add_task(bd_state, {command: "too many", dependencies: bd_many}, 3)
    expect bd_rejected.ok to be no
    expect contains(bd_rejected.message, "Too many dependencies") to be yes
    expect length(bd_rejected.state.tasks) to be 1
end
test "normalize_state repairs duplicate ids without reusing seen ids"
    import AppPueue
    set di_partial to {format: "app-pueue-state", version: 1, next_id: 2, next_log_seq: 1, default_group: "default", paused: no, groups: [{name: "default", parallel: 1}], tasks: [{id: 1, command: "a"}, {id: 2, command: "b"}, {id: 2, command: "c"}], max_tasks: 100000, max_log_entries: 5000, max_log_chars: 1048576, stats: {}, created: 0, updated: 0}
    set di_state to AppPueue.normalize_state(di_partial)
    expect length(di_state.tasks) to be 3
    expect di_state.tasks[0].id to be 1
    expect di_state.tasks[1].id to be 2
    expect di_state.tasks[2].id to be 3
    expect di_state.tasks[2].command to be "c"
    expect di_state.next_id to be 4
    set di_reserved to {format: "app-pueue-state", version: 1, next_id: 2, next_log_seq: 1, default_group: "default", paused: no, groups: [{name: "default", parallel: 1}], tasks: [{id: 1, command: "a"}, {id: 2, command: "b"}, {id: 2, command: "c"}, {id: 3, command: "d"}], max_tasks: 100000, max_log_entries: 5000, max_log_chars: 1048576, stats: {}, created: 0, updated: 0}
    set di_state_two to AppPueue.normalize_state(di_reserved)
    expect length(di_state_two.tasks) to be 4
    expect di_state_two.tasks[0].id to be 1
    expect di_state_two.tasks[1].id to be 2
    expect di_state_two.tasks[2].id to be 3
    expect di_state_two.tasks[2].command to be "d"
    expect di_state_two.tasks[3].id to be 4
    expect di_state_two.tasks[3].command to be "c"
    expect di_state_two.next_id to be 5
end
test "group creation is bounded"
    import AppPueue
    set gc_state to AppPueue.empty_state(0)
    set gc_i to 0
    while gc_i < 1025
        set gc_state to AppPueue.add_group(gc_state, "g" + to_text(gc_i), 1, 1).state
        set gc_i to gc_i + 1
    end
    expect length(gc_state.groups) to be 1024
    set gc_overflow to AppPueue.add_group(gc_state, "overflow", 1, 2)
    expect gc_overflow.ok to be no
    expect contains(gc_overflow.message, "Group limit") to be yes
end
test "negative limits fail closed for logs follow and ticks"
    import AppPueue
    set nl_state to AppPueue.empty_state(0)
    set nl_state to AppPueue.set_group_parallel(nl_state, "default", 5, 1).state
    set nl_state to AppPueue.add_task(nl_state, {command: "a"}, 1).state
    set nl_state to AppPueue.add_task(nl_state, {command: "b"}, 1).state
    set nl_state to AppPueue.append_log(nl_state, 1, "stdout", "x", 2).state
    expect length(AppPueue.read_log(nl_state, 1, 0, -1).entries) to be 0
    expect length(AppPueue.follow_logs(nl_state, 0, -1).entries) to be 0
    set nl_tick to AppPueue.tick_internal(nl_state, 2, -1)
    expect length(nl_tick.dispatches) to be 0
    expect AppPueue.find_task(nl_tick.state, 1).status to be "queued"
    set nl_cli to AppPueue.run_command(nl_state, ["tick", "--limit", "-1"], 3)
    expect nl_cli.ok to be yes
    expect nl_cli.state.stats.started to be 0
    set nl_proto to AppPueue.handle_request(nl_state, {action: "tick", limit: -1}, 4)
    expect length(nl_proto.response.data) to be 0
    set nl_log to AppPueue.run_command(nl_state, ["log", "1", "--limit", "-1"], 5)
    expect nl_log.output to be ""
    set nl_follow to AppPueue.run_command(nl_state, ["follow", "--limit", "-1"], 6)
    expect nl_follow.output to be ""
end
test "control characters are sanitized in terminal output"
    import AppPueue
    set cc_state to AppPueue.empty_state(0)
    set cc_esc to bytes.text([27])
    set cc_nul to bytes.text([0])
    set cc_bidi to bytes.text([226, 128, 174])
    set cc_bad to "run" + cc_esc + "[31mred" + cc_nul + "done" + cc_bidi
    set cc_added to AppPueue.add_task(cc_state, {command: cc_bad}, 1)
    expect cc_added.ok to be yes
    set cc_list to AppPueue.run_command(cc_added.state, ["list"], 2)
    expect contains(cc_list.output, cc_esc) to be no
    expect contains(cc_list.output, cc_nul) to be no
    expect contains(cc_list.output, cc_bidi) to be no
    expect contains(cc_list.output, "run") to be yes
    set cc_logged to AppPueue.append_log(cc_added.state, 1, "stdout", "line" + cc_esc + "[2J" + cc_nul + "\n", 3)
    expect cc_logged.ok to be yes
    set cc_log to AppPueue.run_command(cc_logged.state, ["log", "1"], 4)
    expect contains(cc_log.output, cc_esc) to be no
    expect contains(cc_log.output, cc_nul) to be no
    set cc_follow to AppPueue.run_command(cc_logged.state, ["follow"], 5)
    expect contains(cc_follow.output, cc_esc) to be no
    set cc_add_cli to AppPueue.run_command(cc_added.state, ["add", cc_bad], 6)
    expect contains(cc_add_cli.output, cc_esc) to be no
end
test "remote save paths are confined to the working directory"
    import AppPueue
    set sp_state to AppPueue.empty_state(0)
    set sp_state to AppPueue.add_task(sp_state, {command: "save"}, 1).state
    set sp_abs to "/tmp/opencode/pueue_proto_escape.json"
    if files.exists(sp_abs) then
        files.delete(sp_abs)
    end
    expect AppPueue.handle_request(sp_state, {action: "save", path: sp_abs}, 2).ok to be no
    expect AppPueue.handle_request(sp_state, {action: "save", path: "../pueue_proto_escape.json"}, 2).ok to be no
    expect AppPueue.handle_request(sp_state, {action: "save", path: "/dev/null"}, 2).ok to be no
    expect files.exists(sp_abs) to be no
    set sp_rel to "tests/.pueue_proto_save.json"
    if files.exists(sp_rel) then
        files.delete(sp_rel)
    end
    set sp_ok to AppPueue.handle_request(sp_state, {action: "save", path: sp_rel}, 3)
    expect sp_ok.ok to be yes
    expect files.exists(sp_rel) to be yes
    files.delete(sp_rel)
end
test "finish requires an explicit exit code and defaults fail-closed"
    import AppPueue
    set ec_state to AppPueue.empty_state(0)
    set ec_state to AppPueue.add_task(ec_state, {command: "x"}, 1).state
    set ec_state to AppPueue.tick(ec_state, 2).state
    set ec_proto to AppPueue.handle_request(ec_state, {action: "finish", id: 1}, 3)
    expect ec_proto.ok to be no
    expect contains(ec_proto.message, "exit_code") to be yes
    expect AppPueue.find_task(ec_proto.state, 1).status to be "running"
    set ec_cli to AppPueue.run_command(ec_state, ["finish", "1"], 3)
    expect ec_cli.ok to be no
    expect AppPueue.find_task(ec_cli.state, 1).status to be "running"
    set ec_direct to AppPueue.complete_task(ec_state, 1, nothing, 3)
    expect ec_direct.task.status to be "failed"
    expect ec_direct.task.exit_code to be 1
end
test "record requests cannot bypass command and log size limits"
    import AppPueue
    set rl_state to AppPueue.empty_state(0)
    set rl_state to AppPueue.add_task(rl_state, {command: "ok"}, 1).state
    set rl_huge to text.pad("", 1000000, "a") + text.pad("", 80000, "a")
    set rl_add to AppPueue.handle_request(rl_state, {action: "add", command: rl_huge}, 2)
    expect rl_add.ok to be no
    expect length(rl_add.state.tasks) to be 1
    set rl_out to AppPueue.handle_request(rl_state, {action: "output", id: 1, text: rl_huge}, 2)
    expect rl_out.ok to be no
    expect length(AppPueue.find_task(rl_out.state, 1).logs) to be 0
end
test "state loading rejects devices and oversized files"
    import AppPueue
    set sf_dev to AppPueue.load_state("/dev/zero")
    expect sf_dev.ok to be no
    expect contains(sf_dev.message, "device") to be yes
    set sf_proc to AppPueue.load_state("/proc/self/environ")
    expect sf_proc.ok to be no
    set sf_path to "tests/.pueue_too_big.json"
    if files.exists(sf_path) then
        files.delete(sf_path)
    end
    set sf_text to ""
    set sf_i to 0
    while sf_i < 17
        set sf_text to sf_text + text.pad("", 1000000, "a")
        set sf_i to sf_i + 1
    end
    files.write(sf_path, sf_text)
    set sf_big to AppPueue.load_state(sf_path)
    expect sf_big.ok to be no
    expect contains(sf_big.message, "too large") to be yes
    files.delete(sf_path)
end
test "automatic retries requeue failed exits until the budget is exhausted"
    import AppPueue
    set tr_state to AppPueue.empty_state(0)
    set tr_added to AppPueue.add_task(tr_state, {command: "flaky", max_retries: 2}, 1)
    expect tr_added.ok to be yes
    expect tr_added.task.max_retries to be 2
    expect tr_added.task.retries to be 0
    set tr_state to tr_added.state
    set tr_tick to AppPueue.tick(tr_state, 2)
    expect length(tr_tick.dispatches) to be 1
    set tr_first to AppPueue.complete_task(tr_tick.state, 1, 7, 3)
    expect tr_first.ok to be yes
    expect tr_first.retried to be yes
    expect tr_first.task.status to be "queued"
    expect tr_first.task.retries to be 1
    expect tr_first.task.last_exit_code to be 7
    expect tr_first.task.exit_code to be nothing
    expect tr_first.task.worker to be nothing
    expect tr_first.state.stats.retried to be 1
    set tr_second_tick to AppPueue.tick(tr_first.state, 4)
    expect length(tr_second_tick.dispatches) to be 1
    set tr_second to AppPueue.complete_task(tr_second_tick.state, 1, 8, 5)
    expect tr_second.retried to be yes
    expect tr_second.task.retries to be 2
    set tr_third_tick to AppPueue.tick(tr_second.state, 6)
    set tr_third to AppPueue.complete_task(tr_third_tick.state, 1, 9, 7)
    expect tr_third.retried to be no
    expect tr_third.task.status to be "failed"
    expect tr_third.task.exit_code to be 9
    expect tr_third.task.retries to be 2
    expect tr_third.state.stats.retried to be 2
    expect tr_third.state.stats.failed to be 1
end
test "fail_task honors the retry budget and restart resets retry counters"
    import AppPueue
    set fr_state to AppPueue.empty_state(0)
    set fr_added to AppPueue.add_task(fr_state, {command: "fail job", max_retries: 1}, 1)
    set fr_state to fr_added.state
    set fr_tick to AppPueue.tick(fr_state, 2)
    set fr_first to AppPueue.fail_task(fr_tick.state, 1, "worker crashed", 3)
    expect fr_first.ok to be yes
    expect fr_first.retried to be yes
    expect fr_first.task.status to be "queued"
    expect fr_first.task.retries to be 1
    expect contains(fr_first.task.message, "retry 1/1") to be yes
    set fr_second_tick to AppPueue.tick(fr_first.state, 4)
    set fr_second to AppPueue.fail_task(fr_second_tick.state, 1, "worker crashed", 5)
    expect fr_second.retried to be no
    expect fr_second.task.status to be "failed"
    expect fr_second.task.message to be "worker crashed"
    set fr_restart to AppPueue.restart_task(fr_second.state, 1, {}, 6)
    expect fr_restart.ok to be yes
    expect fr_restart.task.status to be "queued"
    expect fr_restart.task.retries to be 0
    expect fr_restart.task.max_retries to be 1
    set fr_clamped to AppPueue.add_task(fr_state, {command: "clamp", max_retries: 9999}, 7)
    expect fr_clamped.task.max_retries to be 100
end
test "dependency cycles are skipped instead of hanging in the queue"
    import AppPueue
    set cy_partial to {format: "app-pueue-state", version: 1, next_id: 5, next_log_seq: 1, default_group: "default", paused: no, groups: [{name: "default", parallel: 2}], tasks: [{id: 1, command: "a", status: "queued", dependencies: [2]}, {id: 2, command: "b", status: "queued", dependencies: [1]}, {id: 3, command: "c", status: "queued", dependencies: [1]}, {id: 4, command: "ready", status: "queued"}], max_tasks: 100000, max_log_entries: 5000, max_log_chars: 1048576, stats: {}, created: 0, updated: 0}
    set cy_state to AppPueue.normalize_state(cy_partial)
    set cy_tick to AppPueue.tick(cy_state, 10)
    expect length(cy_tick.dispatches) to be 1
    expect cy_tick.dispatches[0].id to be 4
    expect AppPueue.find_task(cy_tick.state, 1).status to be "skipped"
    expect AppPueue.find_task(cy_tick.state, 2).status to be "skipped"
    expect AppPueue.find_task(cy_tick.state, 3).status to be "skipped"
    expect contains(AppPueue.find_task(cy_tick.state, 1).message, "cycle") to be yes
    expect cy_tick.state.stats.skipped to be 3
    set cy_again to AppPueue.tick(cy_tick.state, 11)
    expect length(cy_again.dispatches) to be 0
    expect cy_again.state.stats.skipped to be 3
end
test "task metadata validation rejects unsafe environment and oversized fields"
    import AppPueue
    set mv_state to AppPueue.empty_state(0)
    expect AppPueue.add_task(mv_state, {command: "x", env: [1]}, 1).ok to be no
    expect AppPueue.add_task(mv_state, {command: "x", env: {A: 1}}, 1).ok to be no
    expect AppPueue.add_task(mv_state, {command: "x", env: {A: "one", B: "two"}}, 1).ok to be yes
    expect AppPueue.add_task(mv_state, {command: "x", label: text.pad("", 257, "l")}, 1).ok to be no
    expect AppPueue.add_task(mv_state, {command: "x", cwd: text.pad("", 4097, "c")}, 1).ok to be no
    set mv_negative to AppPueue.add_task(mv_state, {command: "x", max_retries: -4}, 1)
    expect mv_negative.ok to be yes
    expect mv_negative.task.max_retries to be 0
end
test "list supports filters sorting and pagination"
    import AppPueue
    set lp_state to AppPueue.empty_state(0)
    set lp_state to AppPueue.add_task(lp_state, {command: "p9", priority: 9}, 1).state
    set lp_state to AppPueue.add_task(lp_state, {command: "p1", priority: 1}, 2).state
    set lp_state to AppPueue.add_task(lp_state, {command: "p5", priority: 5}, 3).state
    set lp_state to AppPueue.add_task(lp_state, {command: "p3", priority: 3}, 4).state
    expect length(AppPueue.list_tasks(lp_state, {})) to be 4
    set lp_page to AppPueue.list_tasks(lp_state, {offset: 1, limit: 2})
    expect length(lp_page) to be 2
    expect lp_page[0].id to be 2
    expect lp_page[1].id to be 3
    set lp_sorted to AppPueue.list_tasks(lp_state, {sort: "priority", limit: 2})
    expect lp_sorted[0].id to be 2
    expect lp_sorted[1].id to be 4
    set lp_bad_sort to AppPueue.list_tasks(lp_state, {sort: "bogus", limit: 1})
    expect lp_bad_sort[0].id to be 1
    set lp_cli to AppPueue.run_command(lp_state, ["list", "--sort", "priority", "--offset", "1", "--limit", "1", "--json"], 5)
    expect json.parse(lp_cli.output)[0].id to be 4
end
test "retry fields survive normalization persistence and the CLI"
    import AppPueue
    set rp_path to "tests/.pueue_retries.json"
    if files.exists(rp_path) then
        files.delete(rp_path)
    end
    set rp_state to AppPueue.empty_state(0)
    set rp_state to AppPueue.add_task(rp_state, {command: "retry me", max_retries: 3}, 1).state
    set rp_state to AppPueue.tick(rp_state, 2).state
    set rp_state to AppPueue.complete_task(rp_state, 1, 5, 3).state
    expect AppPueue.save_state(rp_state, rp_path).ok to be yes
    set rp_loaded to AppPueue.load_state(rp_path)
    expect rp_loaded.ok to be yes
    set rp_task to AppPueue.find_task(rp_loaded.state, 1)
    expect rp_task.status to be "queued"
    expect rp_task.max_retries to be 3
    expect rp_task.retries to be 1
    expect rp_task.last_exit_code to be 5
    expect rp_task.exit_code to be nothing
    expect rp_loaded.state.stats.retried to be 1
    set rp_cli to AppPueue.run_command(rp_path, ["add", "cli retry", "--retries", "2", "--json"], 4)
    expect rp_cli.ok to be yes
    expect json.parse(rp_cli.output).max_retries to be 2
    files.delete(rp_path)
end
test "protocol finish uses the retry budget before reporting success"
    import AppPueue
    set pr_state to AppPueue.empty_state(0)
    set pr_add to AppPueue.handle_request(pr_state, {action: "add", command: "proto retry", max_retries: 1}, 1)
    expect pr_add.response.ok to be yes
    set pr_state to pr_add.state
    set pr_tick to AppPueue.handle_request(pr_state, {action: "tick"}, 2)
    set pr_state to pr_tick.state
    set pr_first to AppPueue.handle_request(pr_state, {action: "finish", id: 1, exit_code: 2}, 3)
    expect pr_first.ok to be yes
    expect pr_first.response.data.status to be "queued"
    expect pr_first.response.data.retries to be 1
    expect pr_first.response.data.last_exit_code to be 2
    set pr_second_tick to AppPueue.handle_request(pr_first.state, {action: "tick"}, 4)
    set pr_second to AppPueue.handle_request(pr_second_tick.state, {action: "finish", id: 1, exit_code: 0}, 5)
    expect pr_second.response.data.status to be "success"
    expect pr_second.response.data.retries to be 1
end
test "sanitize_display keeps utf8 characters whole across the flush boundary"
    import AppPueue
    set ub_emoji to bytes.text([240, 159, 152, 128])
    set ub_text to text.pad("", 255, "a") + "é" + ub_emoji
    set ub_clean to AppPueue.sanitize_display(ub_text)
    expect ub_clean to be ub_text
    expect length(bytes.from_text(ub_clean)) to be 261
    set ub_wide to text.pad("", 255, "a") + "é" + ub_emoji + "é"
    set ub_wide_clean to AppPueue.sanitize_display(ub_wide)
    expect ub_wide_clean to be ub_wide
    expect length(bytes.from_text(ub_wide_clean)) to be 263
end
test "follow caps limits and reports truncation for stale cursors"
    import AppPueue
    set fl_state to AppPueue.empty_state(0)
    set fl_logs to []
    set fl_i to 1
    while fl_i <= 5100
        set fl_logs to push(fl_logs, {seq: fl_i, stream: "stdout", text: "l" + to_text(fl_i), at: fl_i})
        set fl_i to fl_i + 1
    end
    set fl_state.tasks to [{id: 1, command: "logs", group: "default", status: "queued", dependencies: [], logs: fl_logs}]
    set fl_norm to AppPueue.normalize_state(fl_state)
    set fl_task to fl_norm.tasks[0]
    expect length(fl_task.logs) to be 5000
    expect fl_task.logs[0].seq to be 101
    expect fl_task.logs[4999].seq to be 5100
    expect fl_task.log_dropped to be 100
    expect fl_task.log_truncated to be yes
    set fl_all to AppPueue.follow_logs(fl_norm, 0, 0)
    expect length(fl_all.entries) to be 5000
    expect fl_all.entries[0].seq to be 101
    expect fl_all.entries[4999].seq to be 5100
    expect fl_all.next_cursor to be 5100
    expect fl_all.truncated to be yes
    expect fl_all.dropped to be 100
    expect fl_all.first_seq to be 101
    expect fl_all.last_seq to be 5100
    set fl_huge to AppPueue.follow_logs(fl_norm, 0, 999999)
    expect length(fl_huge.entries) to be 5000
    set fl_stale to AppPueue.follow_logs(fl_norm, 50, 10)
    expect fl_stale.truncated to be yes
    expect fl_stale.entries[0].seq to be 101
    expect length(fl_stale.entries) to be 10
end
test "state and request size limits reject unreloadable payloads"
    import AppPueue
    set sz_path to "tests/.pueue_huge.json"
    if files.exists(sz_path) then
        files.delete(sz_path)
    end
    set sz_state to AppPueue.empty_state(0)
    set sz_huge to ""
    set sz_i to 0
    while sz_i < 17
        set sz_huge to sz_huge + text.pad("", 1000000, "x")
        set sz_i to sz_i + 1
    end
    set sz_state.extra to sz_huge
    set sz_saved to AppPueue.save_state(sz_state, sz_path)
    expect sz_saved.ok to be no
    expect contains(sz_saved.message, "too large") to be yes
    expect files.exists(sz_path) to be no
    set sz_load_path to "tests/.pueue_huge_load.json"
    files.write(sz_load_path, sz_huge)
    set sz_loaded to AppPueue.load_state(sz_load_path)
    expect sz_loaded.ok to be no
    expect contains(sz_loaded.message, "too large") to be yes
    files.delete(sz_load_path)
    set sz_request_text to text.pad("", 1000000, "x") + text.pad("", 50000, "x")
    set sz_request to AppPueue.handle_request(AppPueue.empty_state(0), sz_request_text, 1)
    expect sz_request.ok to be no
    expect contains(sz_request.message, "too large") to be yes
end
test "save and export paths reject devices and root confinement"
    import AppPueue
    set gp_state to AppPueue.empty_state(0)
    set gp_state to AppPueue.add_task(gp_state, {command: "path"}, 1).state
    expect AppPueue.save_state(gp_state, "/dev/null").ok to be no
    expect AppPueue.open_daemon({path: "/dev/null", now: 1}).ok to be no
    expect AppPueue.export_log(gp_state, 1, "/dev/null", 2).ok to be no
    expect AppPueue.confined_save_path("/dev/null") to be nothing
    expect AppPueue.path_within_base("/tmp/x", "/") to be no
    expect AppPueue.path_within_base("/tmp/x", "/tmp") to be yes
    expect AppPueue.path_within_base("/tmp", "/tmp") to be no
    expect AppPueue.path_within_base("/tmp/x", "/tmp/y") to be no
end
test "normalization reassigns unsafe duplicate ids and resets huge counters"
    import AppPueue
    set nd_state to AppPueue.empty_state(0)
    set nd_state.tasks to [{id: 1, command: "one", group: "default", status: "queued", dependencies: [], logs: []}, {id: 1, command: "dup", group: "default", status: "queued", dependencies: [], logs: []}, {id: 9007199254740992, command: "huge", group: "default", status: "queued", dependencies: [], logs: []}, {id: 9007199254740993, command: "huge two", group: "default", status: "queued", dependencies: [], logs: []}]
    set nd_norm to AppPueue.normalize_state(nd_state)
    expect length(nd_norm.tasks) to be 4
    expect nd_norm.tasks[0].id to be 1
    expect nd_norm.tasks[1].id to be 2
    expect nd_norm.tasks[2].id to be 3
    expect nd_norm.tasks[3].id to be 4
    expect nd_norm.next_id to be 5
    set nd_counter to AppPueue.empty_state(0)
    set nd_counter.next_id to 9007199254740992
    set nd_counter.next_log_seq to 9007199254740992
    set nd_counter_norm to AppPueue.normalize_state(nd_counter)
    expect nd_counter_norm.next_id to be 1
    expect nd_counter_norm.next_log_seq to be 1
end
test "normalization caps dependencies and repairs running workers"
    import AppPueue
    set dc_state to AppPueue.empty_state(0)
    set dc_deps to []
    set dc_i to 1
    while dc_i <= 1500
        set dc_deps to push(dc_deps, dc_i)
        set dc_i to dc_i + 1
    end
    set dc_state.tasks to [{id: 1, command: "deps", group: "default", status: "queued", dependencies: dc_deps, logs: []}]
    set dc_norm to AppPueue.normalize_state(dc_state)
    expect length(dc_norm.tasks[0].dependencies) to be 1000
    expect dc_norm.tasks[0].dependencies[0] to be 1
    expect dc_norm.tasks[0].dependencies[999] to be 1000
    set nw_state to AppPueue.empty_state(0)
    set nw_state.groups to [{name: "default", parallel: 2, paused: no, created: 0}]
    set nw_state.tasks to [{id: 1, command: "high", group: "default", status: "running", worker: 5, dependencies: [], logs: []}, {id: 2, command: "none", group: "default", status: "running", worker: nothing, dependencies: [], logs: []}, {id: 3, command: "ok", group: "default", status: "running", worker: 1, dependencies: [], logs: []}, {id: 4, command: "paused", group: "default", status: "paused", worker: 2, dependencies: [], logs: []}]
    set nw_norm to AppPueue.normalize_state(nw_state)
    expect nw_norm.tasks[0].status to be "queued"
    expect nw_norm.tasks[0].worker to be nothing
    expect nw_norm.tasks[1].status to be "queued"
    expect nw_norm.tasks[1].worker to be nothing
    expect nw_norm.tasks[2].status to be "running"
    expect nw_norm.tasks[2].worker to be 1
    expect nw_norm.tasks[3].status to be "paused"
    expect nw_norm.tasks[3].worker to be nothing
end
test "remove_group force strips dependencies from surviving tasks"
    import AppPueue
    set rg_state to AppPueue.empty_state(0)
    set rg_state to AppPueue.add_group(rg_state, "extra", 1, 1).state
    set rg_state to AppPueue.add_task(rg_state, {command: "grouped", group: "extra"}, 2).state
    set rg_state to AppPueue.add_task(rg_state, {command: "dependent", dependencies: [1]}, 3).state
    set rg_result to AppPueue.remove_group(rg_state, "extra", yes, 4)
    expect rg_result.ok to be yes
    expect AppPueue.find_task(rg_result.state, 1) to be nothing
    expect AppPueue.find_task(rg_result.state, 2).dependencies to be []
end
test "option terminator protects state now and after values"
    import AppPueue
    set op_strip to AppPueue.strip_option(["--", "--state", "evil.json"], "--state")
    expect op_strip.value to be nothing
    expect op_strip.args[0] to be "--"
    expect AppPueue.option_value(["--", "--now", "9"], "--now", 3) to be 3
    set op_added to AppPueue.run_command(AppPueue.empty_state(0), ["add", "--", "--after", "2", "--now", "9"], 5)
    expect op_added.ok to be yes
    expect op_added.state.tasks[0].command to be "--after 2 --now 9"
    expect op_added.state.tasks[0].dependencies to be []
    expect op_added.state.tasks[0].created to be 5
end
test "list rejects negative limits"
    import AppPueue
    set ln_state to AppPueue.empty_state(0)
    set ln_state to AppPueue.add_task(ln_state, {command: "one"}, 1).state
    set ln_state to AppPueue.add_task(ln_state, {command: "two"}, 2).state
    expect length(AppPueue.list_tasks(ln_state, {limit: -1})) to be 0
    set ln_cli to AppPueue.run_command(ln_state, ["list", "--limit", "-1"], 3)
    expect ln_cli.output to be "No tasks."
end
test "record limits cover env fail reasons group names and byte caps"
    import AppPueue
    set rl_state to AppPueue.empty_state(0)
    set rl_env to collections.defaultdict("")
    set rl_i to 1
    while rl_i <= 1025
        set rl_env to collections.put(rl_env, "K" + to_text(rl_i), "v")
        set rl_i to rl_i + 1
    end
    expect AppPueue.add_task(rl_state, {command: "x", env: rl_env}, 1).ok to be no
    set rl_key_env to collections.defaultdict("")
    set rl_key_env to collections.put(rl_key_env, text.pad("", 300, "K"), "v")
    expect AppPueue.add_task(rl_state, {command: "x", env: rl_key_env}, 1).ok to be no
    expect AppPueue.add_group(rl_state, text.pad("", 257, "g"), 1, 1).ok to be no
    expect AppPueue.add_group(rl_state, "ok_group", 1, 1).ok to be yes
    set rl_bytes to text.pad("", 600000, "é")
    set rl_reason to text.pad("", 1000000, "e") + text.pad("", 50000, "e")
    expect AppPueue.add_task(rl_state, {command: rl_bytes}, 1).ok to be no
    set rl_added to AppPueue.add_task(rl_state, {command: "fail"}, 2)
    set rl_tick to AppPueue.tick(rl_added.state, 3)
    expect AppPueue.find_task(rl_tick.state, 1).status to be "running"
    expect AppPueue.fail_task(rl_tick.state, 1, rl_reason, 4).ok to be no
    expect AppPueue.append_log(rl_added.state, 1, "stdout", rl_bytes, 5).ok to be no
    expect AppPueue.append_log(rl_added.state, 1, "stdout", "ok", 5).ok to be yes
end
test "long dependency chains tick once without quadratic cycle work"
    import AppPueue
    set ch_state to AppPueue.empty_state(0)
    set ch_prev to 0
    set ch_i to 1
    while ch_i <= 1200
        set ch_options to {command: "c" + to_text(ch_i)}
        if ch_prev > 0 then
            set ch_options.dependencies to [ch_prev]
        end
        set ch_added to AppPueue.add_task(ch_state, ch_options, ch_i)
        set ch_state to ch_added.state
        set ch_prev to ch_added.id
        set ch_i to ch_i + 1
    end
    set ch_tick to AppPueue.tick(ch_state, 2000)
    expect length(ch_tick.dispatches) to be 1
    expect ch_tick.dispatches[0].id to be 1
    expect AppPueue.find_task(ch_tick.state, 1200).status to be "queued"
    expect ch_tick.state.stats.skipped to be 0
end
