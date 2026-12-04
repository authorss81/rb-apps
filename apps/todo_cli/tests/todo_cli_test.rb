test "empty store starts at version one with no tasks"
    import TodoCli
    set store to TodoCli.empty_store()
    expect store.version to be 1
    expect store.next_id to be 1
    expect store.tasks to be []
end
test "tags are trimmed lowercased deduplicated and filtered"
    import TodoCli
    set tags to TodoCli.normalize_tags([" Home ", "home", "", "  ", "Work", 7, "WORK"])
    expect tags to be ["home", "work"]
end
test "add_task assigns ids in order and keeps task fields"
    import TodoCli
    set store to TodoCli.empty_store()
    set store to TodoCli.add_task(store, "Buy milk", ["Home"], nothing, 1700000000)
    set store to TodoCli.add_task(store, "Write report", ["work"], nothing, 1700000010)
    expect store.next_id to be 3
    expect length(store.tasks) to be 2
    expect store.tasks[0].id to be 1
    expect store.tasks[0].title to be "Buy milk"
    expect store.tasks[0].done to be no
    expect store.tasks[0].tags to be ["home"]
    expect store.tasks[0].created to be 1700000000
    expect store.tasks[1].id to be 2
    expect store.tasks[1].title to be "Write report"
end
test "add_task normalizes tags and stores a deadline"
    import TodoCli
    set due to TodoCli.parse_deadline("2027-01-16").value
    set store to TodoCli.add_task(TodoCli.empty_store(), "Pay bill", [" Bills ", "bills"], due, 1700000000)
    expect store.tasks[0].tags to be ["bills"]
    expect store.tasks[0].deadline to be due
end
test "find_task answers nothing for an unknown id"
    import TodoCli
    set store to TodoCli.add_task(TodoCli.empty_store(), "Only task", [], nothing, 1)
    expect TodoCli.find_task(store, 1).title to be "Only task"
    expect TodoCli.find_task(store, 99) to be nothing
end
test "complete_task sets done and completion time"
    import TodoCli
    set store to TodoCli.add_task(TodoCli.empty_store(), "Finish it", ["work"], nothing, 100)
    set store to TodoCli.complete_task(store, 1, 200)
    set task to TodoCli.find_task(store, 1)
    expect task.done to be yes
    expect task.completed to be 200
    expect task.title to be "Finish it"
    expect task.tags to be ["work"]
end
test "completing a done task does not replace its completion time"
    import TodoCli
    set store to TodoCli.add_task(TodoCli.empty_store(), "Finish it", [], nothing, 100)
    set store to TodoCli.complete_task(store, 1, 200)
    set store to TodoCli.complete_task(store, 1, 300)
    expect TodoCli.find_task(store, 1).completed to be 200
end
test "reopen_task clears done and completion time"
    import TodoCli
    set store to TodoCli.add_task(TodoCli.empty_store(), "Finish it", [], nothing, 100)
    set store to TodoCli.complete_task(store, 1, 200)
    set store to TodoCli.reopen_task(store, 1)
    set task to TodoCli.find_task(store, 1)
    expect task.done to be no
    expect task.completed to be nothing
end
test "rename_task changes only the title"
    import TodoCli
    set store to TodoCli.add_task(TodoCli.empty_store(), "Old title", ["x"], nothing, 100)
    set store to TodoCli.rename_task(store, 1, "New title")
    set task to TodoCli.find_task(store, 1)
    expect task.title to be "New title"
    expect task.tags to be ["x"]
    expect task.created to be 100
end
test "add_task_tags merges and deduplicates tags"
    import TodoCli
    set store to TodoCli.add_task(TodoCli.empty_store(), "Task", ["home"], nothing, 100)
    set store to TodoCli.add_task_tags(store, 1, ["Work", "HOME", "urgent"])
    expect TodoCli.find_task(store, 1).tags to be ["home", "work", "urgent"]
end
test "remove_task_tag removes only the named tag"
    import TodoCli
    set store to TodoCli.add_task(TodoCli.empty_store(), "Task", ["home", "work"], nothing, 100)
    set store to TodoCli.remove_task_tag(store, 1, "HOME")
    expect TodoCli.find_task(store, 1).tags to be ["work"]
end
test "set_task_deadline sets and clears a deadline"
    import TodoCli
    set due to TodoCli.parse_deadline("2027-01-16").value
    set store to TodoCli.add_task(TodoCli.empty_store(), "Task", [], nothing, 100)
    set store to TodoCli.set_task_deadline(store, 1, due)
    expect TodoCli.find_task(store, 1).deadline to be due
    set store to TodoCli.set_task_deadline(store, 1, nothing)
    expect TodoCli.find_task(store, 1).deadline to be nothing
end
test "remove_task deletes one task and leaves the rest"
    import TodoCli
    set store to TodoCli.empty_store()
    set store to TodoCli.add_task(store, "One", [], nothing, 1)
    set store to TodoCli.add_task(store, "Two", [], nothing, 2)
    set store to TodoCli.add_task(store, "Three", [], nothing, 3)
    set store to TodoCli.remove_task(store, 2)
    expect length(store.tasks) to be 2
    expect store.tasks[0].title to be "One"
    expect store.tasks[1].title to be "Three"
end
test "clear_completed removes only completed tasks"
    import TodoCli
    set store to TodoCli.empty_store()
    set store to TodoCli.add_task(store, "Done", [], nothing, 1)
    set store to TodoCli.add_task(store, "Pending", [], nothing, 2)
    set store to TodoCli.complete_task(store, 1, 3)
    set store to TodoCli.clear_completed(store)
    expect length(store.tasks) to be 1
    expect store.tasks[0].title to be "Pending"
end
test "overdue and due soon are based on the deadline and done state"
    import TodoCli
    set now to 1800000000
    set store to TodoCli.empty_store()
    set store to TodoCli.add_task(store, "Overdue", [], TodoCli.parse_deadline("2027-01-14").value, 1)
    set store to TodoCli.add_task(store, "Soon", [], TodoCli.parse_deadline("2027-01-16").value, 2)
    set store to TodoCli.add_task(store, "Later", [], TodoCli.parse_deadline("2027-02-01").value, 3)
    set store to TodoCli.add_task(store, "No due", [], nothing, 4)
    expect TodoCli.is_overdue(TodoCli.find_task(store, 1), now) to be yes
    expect TodoCli.is_due_soon(TodoCli.find_task(store, 1), now) to be no
    expect TodoCli.is_overdue(TodoCli.find_task(store, 2), now) to be no
    expect TodoCli.is_due_soon(TodoCli.find_task(store, 2), now) to be yes
    expect TodoCli.is_overdue(TodoCli.find_task(store, 3), now) to be no
    expect TodoCli.is_due_soon(TodoCli.find_task(store, 3), now) to be no
    expect TodoCli.is_overdue(TodoCli.find_task(store, 4), now) to be no
    set store to TodoCli.complete_task(store, 1, now)
    expect TodoCli.is_overdue(TodoCli.find_task(store, 1), now) to be no
end
test "query_tasks filters by status"
    import TodoCli
    set now to 1800000000
    set store to TodoCli.empty_store()
    set store to TodoCli.add_task(store, "One", [], nothing, 1)
    set store to TodoCli.add_task(store, "Two", [], nothing, 2)
    set store to TodoCli.complete_task(store, 1, now)
    expect length(TodoCli.query_tasks(store, "pending", nothing, no, nothing, now)) to be 1
    expect TodoCli.query_tasks(store, "pending", nothing, no, nothing, now)[0].title to be "Two"
    expect length(TodoCli.query_tasks(store, "done", nothing, no, nothing, now)) to be 1
    expect TodoCli.query_tasks(store, "done", nothing, no, nothing, now)[0].title to be "One"
    expect length(TodoCli.query_tasks(store, "all", nothing, no, nothing, now)) to be 2
end
test "query_tasks filters by tag"
    import TodoCli
    set now to 1800000000
    set store to TodoCli.empty_store()
    set store to TodoCli.add_task(store, "Home task", ["home"], nothing, 1)
    set store to TodoCli.add_task(store, "Work task", ["work"], nothing, 2)
    set found to TodoCli.query_tasks(store, "all", "WORK", no, nothing, now)
    expect length(found) to be 1
    expect found[0].title to be "Work task"
end
test "query_tasks filters overdue tasks"
    import TodoCli
    set now to 1800000000
    set store to TodoCli.empty_store()
    set store to TodoCli.add_task(store, "Late", [], TodoCli.parse_deadline("2027-01-14").value, 1)
    set store to TodoCli.add_task(store, "Soon", [], TodoCli.parse_deadline("2027-01-16").value, 2)
    set found to TodoCli.query_tasks(store, "pending", nothing, yes, nothing, now)
    expect length(found) to be 1
    expect found[0].title to be "Late"
end
test "query_tasks filters by due cutoff"
    import TodoCli
    set now to 1800000000
    set store to TodoCli.empty_store()
    set store to TodoCli.add_task(store, "Before", [], TodoCli.parse_deadline("2027-01-14").value, 1)
    set store to TodoCli.add_task(store, "Same day", [], TodoCli.parse_deadline("2027-01-16").value, 2)
    set store to TodoCli.add_task(store, "After", [], TodoCli.parse_deadline("2027-01-17").value, 3)
    set cutoff to TodoCli.parse_deadline("2027-01-16").value + TodoCli.day_seconds()
    set found to TodoCli.query_tasks(store, "pending", nothing, no, cutoff, now)
    expect length(found) to be 2
    expect found[0].title to be "Before"
    expect found[1].title to be "Same day"
end
test "all_tags answers unique sorted tags"
    import TodoCli
    set store to TodoCli.empty_store()
    set store to TodoCli.add_task(store, "One", ["work", "home"], nothing, 1)
    set store to TodoCli.add_task(store, "Two", ["home", "urgent"], nothing, 2)
    expect TodoCli.all_tags(store) to be ["home", "urgent", "work"]
end
test "parse_deadline reads dates datetimes none and invalid text"
    import TodoCli
    set date to TodoCli.parse_deadline("2027-01-16")
    expect date.ok to be yes
    expect time.format(date.value, "%Y-%m-%d") to be "2027-01-16"
    set stamp to TodoCli.parse_deadline("2027-01-16 12:30:00")
    expect stamp.ok to be yes
    expect time.format(stamp.value, "%Y-%m-%d %H:%M:%S") to be "2027-01-16 12:30:00"
    expect TodoCli.parse_deadline("none").value to be nothing
    expect TodoCli.parse_deadline("").value to be nothing
    set bad to TodoCli.parse_deadline("not-a-date")
    expect bad.ok to be no
    expect contains(bad.message, "Cannot read deadline") to be yes
end
test "parse_positive_id accepts whole positive numbers only"
    import TodoCli
    expect TodoCli.parse_positive_id("12").ok to be yes
    expect TodoCli.parse_positive_id("12").value to be 12
    expect TodoCli.parse_positive_id("0").ok to be no
    expect TodoCli.parse_positive_id("-3").ok to be no
    expect TodoCli.parse_positive_id("2.5").ok to be no
    expect TodoCli.parse_positive_id("abc").ok to be no
end
test "parse_add_args joins title words and reads tag and due options"
    import TodoCli
    set parsed to TodoCli.parse_add_args(["Buy", "milk", "--tag", "Home", "--tag=Errands", "--due", "2027-01-16"])
    expect parsed.ok to be yes
    expect parsed.title to be "Buy milk"
    expect parsed.tags to be ["home", "errands"]
    expect time.format(parsed.deadline, "%Y-%m-%d") to be "2027-01-16"
end
test "parse_add_args rejects a missing title and unknown option"
    import TodoCli
    set empty to TodoCli.parse_add_args(["--tag", "home"])
    expect empty.ok to be no
    expect contains(empty.message, "title") to be yes
    set unknown to TodoCli.parse_add_args(["Task", "--wat"])
    expect unknown.ok to be no
    expect contains(unknown.message, "Unknown option") to be yes
end
test "parse_list_args defaults to pending and reads filters"
    import TodoCli
    set default to TodoCli.parse_list_args([])
    expect default.status to be "pending"
    expect default.tag to be nothing
    expect default.overdue to be no
    expect default.due_before to be nothing
    set parsed to TodoCli.parse_list_args(["--all", "--tag", "Work", "--overdue", "--due", "2027-01-16"])
    expect parsed.status to be "all"
    expect parsed.tag to be "Work"
    expect parsed.overdue to be yes
    expect time.format(parsed.due_before - TodoCli.day_seconds(), "%Y-%m-%d") to be "2027-01-16"
end
test "format_task shows state tags deadline and completion"
    import TodoCli
    set now to 1800000000
    set store to TodoCli.add_task(TodoCli.empty_store(), "Buy milk", ["home"], TodoCli.parse_deadline("2027-01-14").value, 1)
    set line to TodoCli.format_task(TodoCli.find_task(store, 1), now)
    expect line to be "[ ] #1 Buy milk  tags: home  due: 2027-01-14 (overdue)"
    set store to TodoCli.complete_task(store, 1, now)
    set line to TodoCli.format_task(TodoCli.find_task(store, 1), now)
    expect contains(line, "[x] #1 Buy milk") to be yes
    expect contains(line, "done: 2027-01-15") to be yes
end
test "format_tasks handles empty and multiple tasks"
    import TodoCli
    expect TodoCli.format_tasks([], 1800000000) to be "No tasks."
    set store to TodoCli.empty_store()
    set store to TodoCli.add_task(store, "One", [], nothing, 1)
    set store to TodoCli.add_task(store, "Two", [], nothing, 2)
    set text to TodoCli.format_tasks(store.tasks, 1800000000)
    expect contains(text, "[ ] #1 One") to be yes
    expect contains(text, "[ ] #2 Two") to be yes
    expect contains(text, "\n") to be yes
end
test "format_stats counts total pending done overdue and tags"
    import TodoCli
    set now to 1800000000
    set store to TodoCli.empty_store()
    set store to TodoCli.add_task(store, "Done", ["work"], nothing, 1)
    set store to TodoCli.add_task(store, "Late", ["home"], TodoCli.parse_deadline("2027-01-14").value, 2)
    set store to TodoCli.complete_task(store, 1, now)
    set text to TodoCli.format_stats(store, now)
    expect contains(text, "Total: 2") to be yes
    expect contains(text, "Pending: 1") to be yes
    expect contains(text, "Done: 1") to be yes
    expect contains(text, "Overdue: 1") to be yes
    expect contains(text, "Tags: 2") to be yes
end
test "normalize_store repairs missing fields and advances next id"
    import TodoCli
    set raw to {version: 1, next_id: 1, tasks: [{id: 3, title: "  Kept  ", done: yes, tags: [" Work ", "work"], created: 10, deadline: 20, completed: 30}, {title: "No id"}, "not a record"]}
    set store to TodoCli.normalize_store(raw)
    expect length(store.tasks) to be 3
    expect store.tasks[0].id to be 3
    expect store.tasks[0].title to be "Kept"
    expect store.tasks[0].tags to be ["work"]
    expect store.tasks[0].done to be yes
    expect store.tasks[1].id to be 4
    expect store.tasks[1].title to be "No id"
    expect store.tasks[2].id to be 5
    expect store.tasks[2].title to be "(untitled)"
    expect store.next_id to be 6
end
test "normalize_store gives duplicate ids a fresh id"
    import TodoCli
    set raw to {tasks: [{id: 1, title: "One"}, {id: 1, title: "Two"}]}
    set store to TodoCli.normalize_store(raw)
    expect store.tasks[0].id to be 1
    expect store.tasks[1].id to be 2
    expect store.next_id to be 3
end
test "load_store treats a missing or empty file as an empty store"
    import TodoCli
    set path to "tests/.todo_cli_load_missing.json"
    if files.exists(path) then
        files.delete(path)
    end
    set loaded to TodoCli.load_store(path)
    expect loaded.ok to be yes
    expect loaded.store.tasks to be []
    files.write(path, "   \n")
    set loaded to TodoCli.load_store(path)
    expect loaded.ok to be yes
    expect loaded.store.tasks to be []
    files.delete(path)
end
test "save_store and load_store round trip a store"
    import TodoCli
    set path to "tests/.todo_cli_round_trip.json"
    if files.exists(path) then
        files.delete(path)
    end
    set store to TodoCli.empty_store()
    set store to TodoCli.add_task(store, "Persist me", ["home"], TodoCli.parse_deadline("2027-01-16").value, 1700000000)
    set store to TodoCli.complete_task(store, 1, 1700000100)
    set saved to TodoCli.save_store(path, store)
    expect saved.ok to be yes
    set loaded to TodoCli.load_store(path)
    expect loaded.ok to be yes
    expect loaded.store.next_id to be 2
    expect loaded.store.tasks[0].title to be "Persist me"
    expect loaded.store.tasks[0].done to be yes
    expect loaded.store.tasks[0].tags to be ["home"]
    expect loaded.store.tasks[0].completed to be 1700000100
    expect time.format(loaded.store.tasks[0].deadline, "%Y-%m-%d") to be "2027-01-16"
    files.delete(path)
end
test "load_store reports malformed JSON without losing the error"
    import TodoCli
    set path to "tests/.todo_cli_bad_json.json"
    files.write(path, "{this is not json")
    set loaded to TodoCli.load_store(path)
    expect loaded.ok to be no
    expect contains(loaded.message, "Cannot read task store") to be yes
    files.delete(path)
end
test "run_command adds a task and persists it"
    import TodoCli
    set path to "tests/.todo_cli_run_add.json"
    if files.exists(path) then
        files.delete(path)
    end
    set result to TodoCli.run_command(path, ["add", "Buy", "milk", "--tag", "Home", "--due", "2027-01-16"], 1800000000)
    expect result.ok to be yes
    expect result.changed to be yes
    expect result.output to be "Added #1: Buy milk"
    set loaded to TodoCli.load_store(path)
    expect length(loaded.store.tasks) to be 1
    expect loaded.store.tasks[0].tags to be ["home"]
    expect time.format(loaded.store.tasks[0].deadline, "%Y-%m-%d") to be "2027-01-16"
    files.delete(path)
end
test "run_command lists pending tasks by default"
    import TodoCli
    set path to "tests/.todo_cli_run_list.json"
    if files.exists(path) then
        files.delete(path)
    end
    TodoCli.run_command(path, ["add", "One"], 1800000000)
    TodoCli.run_command(path, ["add", "Two"], 1800000000)
    TodoCli.run_command(path, ["done", "1"], 1800000000)
    set result to TodoCli.run_command(path, ["list"], 1800000000)
    expect result.ok to be yes
    expect contains(result.output, "#2 Two") to be yes
    expect contains(result.output, "#1 One") to be no
    set all to TodoCli.run_command(path, ["list", "--all"], 1800000000)
    expect contains(all.output, "#1 One") to be yes
    expect contains(all.output, "#2 Two") to be yes
    files.delete(path)
end
test "run_command handles done undo edit tag untag due show and remove"
    import TodoCli
    set path to "tests/.todo_cli_run_mutations.json"
    if files.exists(path) then
        files.delete(path)
    end
    TodoCli.run_command(path, ["add", "First"], 1800000000)
    set done to TodoCli.run_command(path, ["done", "1"], 1800000000)
    expect done.output to be "Completed #1: First"
    set again to TodoCli.run_command(path, ["done", "1"], 1800000000)
    expect again.output to be "Task #1 is already done."
    set undo to TodoCli.run_command(path, ["undo", "1"], 1800000000)
    expect undo.output to be "Reopened #1: First"
    set edit to TodoCli.run_command(path, ["edit", "1", "Renamed", "task"], 1800000000)
    expect edit.output to be "Renamed #1: Renamed task"
    set tag to TodoCli.run_command(path, ["tag", "1", "Home", "urgent"], 1800000000)
    expect tag.output to be "Tagged #1: home,urgent"
    set untag to TodoCli.run_command(path, ["untag", "1", "home"], 1800000000)
    expect untag.output to be "Removed tag 'home' from #1."
    set due to TodoCli.run_command(path, ["due", "1", "2027-01-16"], 1800000000)
    expect due.output to be "Set deadline for #1: 2027-01-16"
    set show to TodoCli.run_command(path, ["show", "1"], 1800000000)
    expect contains(show.output, "[ ] #1 Renamed task") to be yes
    expect contains(show.output, "tags: urgent") to be yes
    expect contains(show.output, "due: 2027-01-16") to be yes
    set cleared to TodoCli.run_command(path, ["due", "1", "none"], 1800000000)
    expect cleared.output to be "Cleared deadline for #1."
    set removed to TodoCli.run_command(path, ["remove", "1"], 1800000000)
    expect removed.output to be "Removed #1: Renamed task"
    expect length(TodoCli.load_store(path).store.tasks) to be 0
    files.delete(path)
end
test "run_command clears completed tasks"
    import TodoCli
    set path to "tests/.todo_cli_run_clear.json"
    if files.exists(path) then
        files.delete(path)
    end
    TodoCli.run_command(path, ["add", "Done"], 1800000000)
    TodoCli.run_command(path, ["add", "Pending"], 1800000000)
    TodoCli.run_command(path, ["done", "1"], 1800000000)
    set result to TodoCli.run_command(path, ["clear"], 1800000000)
    expect result.output to be "Removed 1 completed task(s)."
    expect length(TodoCli.load_store(path).store.tasks) to be 1
    expect TodoCli.load_store(path).store.tasks[0].title to be "Pending"
    files.delete(path)
end
test "run_command reports stats tags help and unknown commands"
    import TodoCli
    set path to "tests/.todo_cli_run_info.json"
    if files.exists(path) then
        files.delete(path)
    end
    TodoCli.run_command(path, ["add", "One", "--tag", "home"], 1800000000)
    TodoCli.run_command(path, ["add", "Two", "--tag", "work"], 1800000000)
    set stats to TodoCli.run_command(path, ["stats"], 1800000000)
    expect contains(stats.output, "Total: 2") to be yes
    expect contains(stats.output, "Pending: 2") to be yes
    set tags to TodoCli.run_command(path, ["tags"], 1800000000)
    expect tags.output to be "home\nwork"
    set help to TodoCli.run_command(path, ["help"], 1800000000)
    expect contains(help.output, "todo_cli") to be yes
    expect contains(help.output, "add <title...>") to be yes
    set unknown to TodoCli.run_command(path, ["wat"], 1800000000)
    expect unknown.ok to be no
    expect contains(unknown.message, "Unknown command") to be yes
    files.delete(path)
end
test "run_command reports missing task ids and bad options"
    import TodoCli
    set path to "tests/.todo_cli_run_errors.json"
    if files.exists(path) then
        files.delete(path)
    end
    set missing to TodoCli.run_command(path, ["done", "99"], 1800000000)
    expect missing.ok to be no
    expect missing.message to be "No task with id 99."
    set bad_id to TodoCli.run_command(path, ["done", "abc"], 1800000000)
    expect bad_id.ok to be no
    expect contains(bad_id.message, "Task id must be a number") to be yes
    set bad_due to TodoCli.run_command(path, ["add", "Task", "--due", "nope"], 1800000000)
    expect bad_due.ok to be no
    expect contains(bad_due.message, "Cannot read deadline") to be yes
    set bad_list to TodoCli.run_command(path, ["list", "--wat"], 1800000000)
    expect bad_list.ok to be no
    expect contains(bad_list.message, "Unknown option") to be yes
    if files.exists(path) then
        files.delete(path)
    end
end
test "a complete CLI session persists across separate commands"
    import TodoCli
    set path to "tests/.todo_cli_integration.json"
    if files.exists(path) then
        files.delete(path)
    end
    set now to 1800000000
    TodoCli.run_command(path, ["add", "Ship", "release", "--tag", "work", "--due", "2027-01-16"], now)
    TodoCli.run_command(path, ["add", "Buy", "coffee", "--tag", "home"], now)
    TodoCli.run_command(path, ["done", "2"], now)
    set pending to TodoCli.run_command(path, ["list", "--tag", "work"], now)
    expect contains(pending.output, "#1 Ship release") to be yes
    expect contains(pending.output, "due soon") to be yes
    set done to TodoCli.run_command(path, ["list", "--done"], now)
    expect contains(done.output, "#2 Buy coffee") to be yes
    set stats to TodoCli.run_command(path, ["stats"], now)
    expect contains(stats.output, "Total: 2") to be yes
    expect contains(stats.output, "Pending: 1") to be yes
    expect contains(stats.output, "Done: 1") to be yes
    set loaded to TodoCli.load_store(path)
    expect loaded.ok to be yes
    expect length(loaded.store.tasks) to be 2
    expect loaded.store.tasks[0].title to be "Ship release"
    expect loaded.store.tasks[0].tags to be ["work"]
    expect loaded.store.tasks[1].done to be yes
    files.delete(path)
end
