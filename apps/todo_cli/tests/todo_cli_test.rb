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
test "parse_list_args reads search sort direction and limit"
    import TodoCli
    set parsed to TodoCli.parse_list_args(["--all", "--search", "Milk", "--sort", "due", "--reverse", "--limit", "5"])
    expect parsed.ok to be yes
    expect parsed.status to be "all"
    expect parsed.search to be "Milk"
    expect parsed.sort_field to be "due"
    expect parsed.descending to be yes
    expect parsed.limit to be 5
end
test "parse_list_args rejects malformed search sort and limit options"
    import TodoCli
    set missing_search to TodoCli.parse_list_args(["--search"])
    expect missing_search.ok to be no
    expect contains(missing_search.message, "needs a value") to be yes
    set blank_search to TodoCli.parse_list_args(["--search="])
    expect blank_search.ok to be no
    set missing_sort to TodoCli.parse_list_args(["--sort"])
    expect missing_sort.ok to be no
    expect contains(missing_sort.message, "needs a field") to be yes
    set bad_sort to TodoCli.parse_list_args(["--sort", "colour"])
    expect bad_sort.ok to be no
    expect contains(bad_sort.message, "Unknown sort field") to be yes
    set missing_limit to TodoCli.parse_list_args(["--limit"])
    expect missing_limit.ok to be no
    expect contains(missing_limit.message, "needs a number") to be yes
    set bad_limit to TodoCli.parse_list_args(["--limit", "-2"])
    expect bad_limit.ok to be no
    expect contains(bad_limit.message, "non-negative") to be yes
    set bad_limit_text to TodoCli.parse_list_args(["--limit=two"])
    expect bad_limit_text.ok to be no
end
test "search_tasks matches titles and tags case-insensitively"
    import TodoCli
    set store to TodoCli.empty_store()
    set store to TodoCli.add_task(store, "Buy Milk", ["Home"], nothing, 1)
    set store to TodoCli.add_task(store, "Write report", ["Work"], nothing, 2)
    set by_title to TodoCli.search_tasks(store.tasks, "milk")
    expect length(by_title) to be 1
    expect by_title[0].title to be "Buy Milk"
    set by_tag to TodoCli.search_tasks(store.tasks, "WORK")
    expect length(by_tag) to be 1
    expect by_tag[0].title to be "Write report"
    expect length(TodoCli.search_tasks(store.tasks, "")) to be 2
    expect length(TodoCli.search_tasks(store.tasks, "missing")) to be 0
end
test "sort_tasks orders tasks by every supported field"
    import TodoCli
    set now to 1800000000
    set store to TodoCli.empty_store()
    set store to TodoCli.add_task(store, "beta", [], TodoCli.parse_deadline("2027-02-01").value, 20)
    set store to TodoCli.add_task(store, "Alpha", [], nothing, 10)
    set store to TodoCli.add_task(store, "gamma", [], TodoCli.parse_deadline("2027-01-16").value, 30)
    set store to TodoCli.complete_task(store, 1, now)
    set by_title to TodoCli.sort_tasks(store.tasks, "title", no)
    expect by_title[0].title to be "Alpha"
    expect by_title[1].title to be "beta"
    expect by_title[2].title to be "gamma"
    set by_created to TodoCli.sort_tasks(store.tasks, "created", no)
    expect by_created[0].id to be 2
    expect by_created[2].id to be 3
    set by_due to TodoCli.sort_tasks(store.tasks, "due", no)
    expect by_due[0].id to be 3
    expect by_due[1].id to be 1
    expect by_due[2].id to be 2
    set by_status to TodoCli.sort_tasks(store.tasks, "status", no)
    expect by_status[0].done to be no
    expect by_status[2].done to be yes
    set reversed to TodoCli.sort_tasks(store.tasks, "id", yes)
    expect reversed[0].id to be 3
    expect reversed[2].id to be 1
end
test "select_tasks combines search tag sort and limit"
    import TodoCli
    set now to 1800000000
    set store to TodoCli.empty_store()
    set store to TodoCli.add_task(store, "Ship release", ["work"], nothing, 1)
    set store to TodoCli.add_task(store, "Ship docs", ["work"], nothing, 2)
    set store to TodoCli.add_task(store, "Buy coffee", ["home"], nothing, 3)
    set parsed to TodoCli.parse_list_args(["--all", "--tag", "work", "--search", "ship", "--sort", "id", "--reverse", "--limit", "1"])
    set selected to TodoCli.select_tasks(store, parsed, now)
    expect length(selected) to be 1
    expect selected[0].title to be "Ship docs"
end
test "sanitize_display replaces control bytes and keeps printable text"
    import TodoCli
    set hostile to "a\nb\tc" + bytes.text([27]) + "d" + bytes.text([127])
    expect TodoCli.sanitize_display(hostile) to be "a b c d"
    expect TodoCli.sanitize_display("plain title") to be "plain title"
end
test "format_task sanitizes hostile titles and tags"
    import TodoCli
    set now to 1800000000
    set task to {id: 1, title: "line one\nline two", done: no, tags: ["a" + bytes.text([27]) + "b"], created: 1, deadline: nothing, completed: nothing}
    set line to TodoCli.format_task(task, now)
    expect contains(line, "line one line two") to be yes
    expect contains(line, "a b") to be yes
    expect contains(line, bytes.text([27])) to be no
end
test "save_store writes atomically and cleans its temporary file"
    import TodoCli
    set path to "tests/.todo_cli_atomic.json"
    set prefix to ".todo_cli_atomic.json.tmp."
    if files.exists(path) then
        files.delete(path)
    end
    set names_before to path.list("tests")
    for each name_before in names_before
        if starts_with(name_before, prefix) then
            files.delete("tests/" + name_before)
        end
    end
    set store to TodoCli.add_task(TodoCli.empty_store(), "Atomic", ["safe"], nothing, 10)
    set saved to TodoCli.save_store(path, store)
    expect saved.ok to be yes
    expect files.exists(path) to be yes
    set names_after to path.list("tests")
    set leftovers to 0
    for each name_after in names_after
        if starts_with(name_after, prefix) then
            set leftovers to leftovers + 1
        end
    end
    expect leftovers to be 0
    set loaded to TodoCli.load_store(path)
    expect loaded.ok to be yes
    expect loaded.store.tasks[0].title to be "Atomic"
    files.delete(path)
end
test "save_store rejects an empty path and reports write failures"
    import TodoCli
    set missing_path to TodoCli.save_store("", TodoCli.empty_store())
    expect missing_path.ok to be no
    expect contains(missing_path.message, "no store path") to be yes
    set bad_path to TodoCli.save_store("tests/.todo_cli_missing_dir/store.json", TodoCli.empty_store())
    expect bad_path.ok to be no
    expect contains(bad_path.message, "cannot write task store") to be yes
end
test "load_store rejects JSON that is not an object"
    import TodoCli
    set path to "tests/.todo_cli_wrong_root.json"
    files.write(path, "[1, 2, 3]")
    set loaded to TodoCli.load_store(path)
    expect loaded.ok to be no
    expect contains(loaded.message, "expected a JSON object") to be yes
    files.write(path, "\"just text\"")
    set scalar to TodoCli.load_store(path)
    expect scalar.ok to be no
    files.delete(path)
end
test "load_or_recover_store quarantines a corrupt store"
    import TodoCli
    set path to "tests/.todo_cli_recover.json"
    files.write(path, "{broken")
    set recovered to TodoCli.load_or_recover_store(path)
    expect recovered.ok to be yes
    expect recovered.recovered to be yes
    expect recovered.fresh to be yes
    expect recovered.backup is not "" to be yes
    expect files.exists(recovered.backup) to be yes
    expect files.exists(path) to be no
    expect recovered.store.tasks to be []
    files.delete(recovered.backup)
end
test "load_or_recover_store keeps a valid store unchanged"
    import TodoCli
    set path to "tests/.todo_cli_recover_valid.json"
    if files.exists(path) then
        files.delete(path)
    end
    set store to TodoCli.add_task(TodoCli.empty_store(), "Keep", [], nothing, 1)
    TodoCli.save_store(path, store)
    set recovered to TodoCli.load_or_recover_store(path)
    expect recovered.ok to be yes
    expect recovered.recovered to be no
    expect recovered.fresh to be no
    expect recovered.backup to be ""
    expect recovered.store.tasks[0].title to be "Keep"
    files.delete(path)
end
test "quarantine_store ignores missing and empty paths"
    import TodoCli
    expect TodoCli.quarantine_store("") to be ""
    expect TodoCli.quarantine_store("tests/.todo_cli_missing_quarantine.json") to be ""
end
test "run_command recovers from a corrupt store with a warning"
    import TodoCli
    set path to "tests/.todo_cli_run_recover.json"
    files.write(path, "{not valid json")
    set result to TodoCli.run_command(path, ["add", "Recovered", "--tag", "safe"], 1800000000)
    expect result.ok to be yes
    expect result.changed to be yes
    expect result.output to be "Added #1: Recovered"
    expect length(result.warnings) to be 1
    expect contains(result.warnings[0], "Recovered from a corrupt task store") to be yes
    set loaded to TodoCli.load_store(path)
    expect loaded.ok to be yes
    expect loaded.store.tasks[0].title to be "Recovered"
    if files.exists(path) then
        files.delete(path)
    end
    if files.exists(path + ".lock") then
        files.delete(path + ".lock")
    end
    set names to path.list("tests")
    for each name in names
        if starts_with(name, ".todo_cli_run_recover.json.corrupt.") then
            files.delete("tests/" + name)
        end
    end
end
test "run_command cleans up its cooperative lock file"
    import TodoCli
    set path to "tests/.todo_cli_run_lock_clean.json"
    set prefix to ".todo_cli_run_lock_clean.json.lock.tmp."
    if files.exists(path) then
        files.delete(path)
    end
    set names_before to path.list("tests")
    for each name_before in names_before
        if starts_with(name_before, prefix) then
            files.delete("tests/" + name_before)
        end
    end
    TodoCli.run_command(path, ["add", "Locked"], 1800000000)
    expect files.exists(path + ".lock") to be no
    set names_after to path.list("tests")
    set leftovers to 0
    for each name_after in names_after
        if starts_with(name_after, prefix) then
            set leftovers to leftovers + 1
        end
    end
    expect leftovers to be 0
    files.delete(path)
end
test "acquire_lock blocks a live owner and release removes it"
    import TodoCli
    set path to "tests/.todo_cli_lock_live.lock"
    if files.exists(path) then
        files.delete(path)
    end
    set pid to TodoCli.current_pid()
    set acquired to TodoCli.acquire_lock(path, pid, "one", "/proc")
    expect acquired.ok to be yes
    expect files.exists(path) to be yes
    set blocked to TodoCli.acquire_lock(path, pid + 1, "two", "/proc")
    expect blocked.ok to be no
    expect contains(blocked.message, "already using") to be yes
    set released to TodoCli.release_lock(path, pid)
    expect released.ok to be yes
    expect files.exists(path) to be no
end
test "stale and corrupt locks are reclaimed safely"
    import TodoCli
    set path to "tests/.todo_cli_lock_stale.lock"
    files.write(path, json.stringify({pid: 999999, session: "dead", epoch: time.now().seconds, app: "todo_cli", version: "0.2.0"}))
    set pid to TodoCli.current_pid()
    set acquired to TodoCli.acquire_lock(path, pid, "new", "/proc")
    expect acquired.ok to be yes
    expect acquired.stale to be yes
    TodoCli.release_lock(path, pid)
    files.write(path, "not json")
    set corrupt to TodoCli.acquire_lock(path, pid, "new", "/proc")
    expect corrupt.ok to be yes
    expect corrupt.stale to be yes
    TodoCli.release_lock(path, pid)
end
test "release_lock refuses to remove another owner's lock"
    import TodoCli
    set path to "tests/.todo_cli_lock_owner.lock"
    set pid to TodoCli.current_pid()
    files.write(path, json.stringify({pid: pid + 1, session: "other", epoch: time.now().seconds, app: "todo_cli", version: "0.2.0"}))
    set released to TodoCli.release_lock(path, pid)
    expect released.ok to be no
    expect contains(released.message, "owned by pid") to be yes
    expect files.exists(path) to be yes
    files.delete(path)
end
test "parse_cli_options extracts global flags and reports a missing file value"
    import TodoCli
    set parsed to TodoCli.parse_cli_options(["--file", "alt.json", "--json", "--quiet", "--no-lock", "list", "--all"])
    expect parsed.ok to be yes
    expect parsed.options.file to be "alt.json"
    expect parsed.options.json to be yes
    expect parsed.options.quiet to be yes
    expect parsed.options.lock to be no
    expect parsed.args to be ["list", "--all"]
    set equals_form to TodoCli.parse_cli_options(["--file=other.json", "stats"])
    expect equals_form.options.file to be "other.json"
    expect equals_form.args to be ["stats"]
    set missing to TodoCli.parse_cli_options(["--file"])
    expect missing.ok to be no
    expect contains(missing.message, "--file needs a path") to be yes
    set blank to TodoCli.parse_cli_options(["--file="])
    expect blank.ok to be no
end
test "run_command honors an inline --file override"
    import TodoCli
    set path_a to "tests/.todo_cli_override_a.json"
    set path_b to "tests/.todo_cli_override_b.json"
    if files.exists(path_a) then
        files.delete(path_a)
    end
    if files.exists(path_b) then
        files.delete(path_b)
    end
    TodoCli.run_command(path_a, ["add", "From A"], 1800000000)
    set listed to TodoCli.run_command(path_b, ["--file", path_a, "list"], 1800000000)
    expect listed.ok to be yes
    expect contains(listed.output, "From A") to be yes
    files.delete(path_a)
end
test "run_command json output covers list show stats tags and version"
    import TodoCli
    set path to "tests/.todo_cli_run_json.json"
    if files.exists(path) then
        files.delete(path)
    end
    TodoCli.run_command(path, ["add", "Json task", "--tag", "work"], 1800000000)
    set listed to TodoCli.run_command(path, ["list", "--json"], 1800000000)
    expect listed.ok to be yes
    set list_data to json.parse(listed.output)
    expect list_data.count to be 1
    expect list_data.tasks[0].title to be "Json task"
    set shown to TodoCli.run_command(path, ["show", "1", "--json"], 1800000000)
    set show_data to json.parse(shown.output)
    expect show_data.title to be "Json task"
    set stats to TodoCli.run_command(path, ["stats", "--json"], 1800000000)
    set stats_data to json.parse(stats.output)
    expect stats_data.total to be 1
    expect stats_data.pending to be 1
    set tags to TodoCli.run_command(path, ["tags", "--json"], 1800000000)
    set tags_data to json.parse(tags.output)
    expect tags_data.tags to be ["work"]
    set version to TodoCli.run_command(path, ["version", "--json"], 1800000000)
    set version_data to json.parse(version.output)
    expect version_data.name to be "todo_cli"
    expect version_data.version to be "0.2.0"
    files.delete(path)
end
test "run_command search sort limit export and version text"
    import TodoCli
    set path to "tests/.todo_cli_run_search.json"
    if files.exists(path) then
        files.delete(path)
    end
    TodoCli.run_command(path, ["add", "Zebra", "--tag", "work"], 1800000000)
    TodoCli.run_command(path, ["add", "Apple", "--tag", "home"], 1800000000)
    TodoCli.run_command(path, ["add", "Apricot", "--tag", "work"], 1800000000)
    set found to TodoCli.run_command(path, ["search", "ap"], 1800000000)
    expect contains(found.output, "#2 Apple") to be yes
    expect contains(found.output, "#3 Apricot") to be yes
    expect contains(found.output, "#1 Zebra") to be no
    set ordered to TodoCli.run_command(path, ["list", "--all", "--sort", "title", "--limit", "2"], 1800000000)
    expect text.index_of(ordered.output, "#2 Apple") < text.index_of(ordered.output, "#3 Apricot") to be yes
    expect contains(ordered.output, "#1 Zebra") to be no
    set version to TodoCli.run_command(path, ["version"], 1800000000)
    expect version.output to be "todo_cli 0.2.0"
    set exported to TodoCli.run_command(path, ["export"], 1800000000)
    set export_data to json.parse(exported.output)
    expect length(export_data.tasks) to be 3
    set export_path to "tests/.todo_cli_exported.json"
    set written to TodoCli.run_command(path, ["export", export_path], 1800000000)
    expect written.ok to be yes
    expect files.exists(export_path) to be yes
    set loaded_export to TodoCli.load_store(export_path)
    expect length(loaded_export.store.tasks) to be 3
    files.delete(export_path)
    set json_written to TodoCli.run_command(path, ["--json", "export", export_path], 1800000000)
    expect json_written.ok to be yes
    expect files.exists(export_path) to be yes
    set json_data to json.parse(json_written.output)
    expect json_data.path to be export_path
    expect json_data.count to be 3
    expect length(json_data.store.tasks) to be 3
    files.delete(export_path)
    files.delete(path)
end
test "list json supports filtering and bad options still fail"
    import TodoCli
    set path to "tests/.todo_cli_run_json_filters.json"
    if files.exists(path) then
        files.delete(path)
    end
    TodoCli.run_command(path, ["add", "Done task", "--tag", "work"], 1800000000)
    TodoCli.run_command(path, ["add", "Open task", "--tag", "work"], 1800000000)
    TodoCli.run_command(path, ["done", "1"], 1800000000)
    set done_list to TodoCli.run_command(path, ["list", "--done", "--json"], 1800000000)
    set done_data to json.parse(done_list.output)
    expect done_data.count to be 1
    expect done_data.tasks[0].title to be "Done task"
    set bad to TodoCli.run_command(path, ["list", "--sort", "colour"], 1800000000)
    expect bad.ok to be no
    expect contains(bad.message, "Unknown sort field") to be yes
    files.delete(path)
end
test "parse_deadline handles whitespace and uppercase none"
    import TodoCli
    expect TodoCli.parse_deadline("  NONE  ").value to be nothing
    expect TodoCli.parse_deadline("   ").value to be nothing
    set spaced to TodoCli.parse_deadline("  2027-01-16  ")
    expect spaced.ok to be yes
    expect time.format(spaced.value, "%Y-%m-%d") to be "2027-01-16"
end

test "normalize_store repairs out-of-range timestamps and format_task stays safe"
    import TodoCli
    set raw to {tasks: [{id: 1, title: "Huge", deadline: 1e308, completed: -1e20, created: 1e308}, {id: 2, title: "Negative", deadline: -1e20, completed: 1e308, created: -1e20}]}
    set store to TodoCli.normalize_store(raw)
    expect store.tasks[0].deadline to be nothing
    expect store.tasks[0].completed to be nothing
    expect store.tasks[0].created to be 0
    expect store.tasks[1].deadline to be nothing
    expect store.tasks[1].completed to be nothing
    expect store.tasks[1].created to be 0
    set task to {id: 9, title: "Crafted", done: yes, tags: [], created: 0, deadline: 1e308, completed: 1e308}
    set line to TodoCli.format_task(task, 1800000000)
    expect contains(line, "[x] #9 Crafted") to be yes
    expect contains(line, "due:") to be no
    expect contains(line, "done:") to be no
end
test "same-day deadlines are due soon rather than overdue"
    import TodoCli
    set now to time.unix(time.parse("2027-01-15 08:00:00"))
    set store to TodoCli.empty_store()
    set store to TodoCli.add_task(store, "Today", [], TodoCli.parse_deadline("2027-01-15").value, 1)
    set store to TodoCli.add_task(store, "Yesterday", [], TodoCli.parse_deadline("2027-01-14").value, 2)
    set store to TodoCli.add_task(store, "Tomorrow", [], TodoCli.parse_deadline("2027-01-16").value, 3)
    expect TodoCli.is_overdue(TodoCli.find_task(store, 1), now) to be no
    expect TodoCli.is_due_soon(TodoCli.find_task(store, 1), now) to be yes
    expect TodoCli.is_overdue(TodoCli.find_task(store, 2), now) to be yes
    expect TodoCli.is_due_soon(TodoCli.find_task(store, 2), now) to be no
    expect TodoCli.is_overdue(TodoCli.find_task(store, 3), now) to be no
    expect TodoCli.is_due_soon(TodoCli.find_task(store, 3), now) to be yes
    set late_today to time.unix(time.parse("2027-01-15 23:59:59"))
    expect TodoCli.is_overdue(TodoCli.find_task(store, 1), late_today) to be no
    set next_day to time.unix(time.parse("2027-01-16 00:00:00"))
    expect TodoCli.is_overdue(TodoCli.find_task(store, 1), next_day) to be yes
end
test "sanitize_display strips C1 and bidi controls"
    import TodoCli
    set c1 to bytes.text([194, 128])
    set bidi to bytes.text([226, 128, 174])
    set lrm to bytes.text([226, 128, 142])
    set hostile to "a" + c1 + "b" + bidi + "c" + lrm + "d"
    expect TodoCli.sanitize_display(hostile) to be "abcd"
    expect contains(TodoCli.sanitize_display(hostile), c1) to be no
    expect contains(TodoCli.sanitize_display(hostile), bidi) to be no
end
test "tags and mutation messages sanitize stored titles and tags"
    import TodoCli
    set path to "tests/.todo_cli_hostile_messages.json"
    if files.exists(path) then
        files.delete(path)
    end
    set esc to bytes.text([27])
    set c1 to bytes.text([194, 128])
    set bidi to bytes.text([226, 128, 174])
    set hostile_title to "Evil" + esc + "[31m" + bidi + "task" + c1
    set hostile_tag to "bad" + esc + "tag" + c1
    set raw to {version: 1, next_id: 2, tasks: [{id: 1, title: hostile_title, done: no, tags: [hostile_tag], created: 1, deadline: nothing, completed: nothing}]}
    files.write(path, json.stringify(raw))
    set tags_result to TodoCli.run_command(path, ["tags"], 1800000000)
    expect tags_result.ok to be yes
    expect contains(tags_result.output, esc) to be no
    expect contains(tags_result.output, c1) to be no
    expect contains(tags_result.output, bidi) to be no
    set done_result to TodoCli.run_command(path, ["done", "1"], 1800000000)
    expect done_result.ok to be yes
    expect contains(done_result.output, "Evil") to be yes
    expect contains(done_result.output, esc) to be no
    expect contains(done_result.output, c1) to be no
    expect contains(done_result.output, bidi) to be no
    set remove_result to TodoCli.run_command(path, ["remove", "1"], 1800000000)
    expect remove_result.ok to be yes
    expect contains(remove_result.output, "Evil") to be yes
    expect contains(remove_result.output, esc) to be no
    expect contains(remove_result.output, c1) to be no
    expect contains(remove_result.output, bidi) to be no
    if files.exists(path) then
        files.delete(path)
    end
    if files.exists(path + ".lock") then
        files.delete(path + ".lock")
    end
end
test "load_store treats a present non-list tasks field as schema corruption"
    import TodoCli
    set path to "tests/.todo_cli_non_list_tasks.json"
    files.write(path, "{\"tasks\": null}")
    set loaded to TodoCli.load_store(path)
    expect loaded.ok to be no
    expect loaded.kind to be "schema"
    expect contains(loaded.message, "tasks must be a list") to be yes
    files.write(path, "{\"tasks\": {}}")
    set object_loaded to TodoCli.load_store(path)
    expect object_loaded.ok to be no
    expect object_loaded.kind to be "schema"
    set recovered to TodoCli.load_or_recover_store(path)
    expect recovered.ok to be yes
    expect recovered.recovered to be yes
    expect recovered.backup is not "" to be yes
    expect files.exists(path) to be no
    files.delete(recovered.backup)
    files.write(path, "{\"version\": 1}")
    set missing_tasks to TodoCli.load_store(path)
    expect missing_tasks.ok to be yes
    expect missing_tasks.store.tasks to be []
    files.delete(path)
end
test "load_or_recover_store never quarantines a directory or read error"
    import TodoCli
    set recovered to TodoCli.load_or_recover_store("tests")
    expect recovered.ok to be no
    expect recovered.recovered to be no
    expect recovered.backup to be ""
    expect files.exists("tests") to be yes
end
test "quarantine_store creates unique backup names"
    import TodoCli
    set path to "tests/.todo_cli_unique_quarantine.json"
    files.write(path, "{first")
    set first to TodoCli.quarantine_store(path)
    files.write(path, "{second")
    set second to TodoCli.quarantine_store(path)
    expect first is not second to be yes
    expect files.exists(first) to be yes
    expect files.exists(second) to be yes
    files.delete(first)
    files.delete(second)
end
test "normalize_store handles huge duplicate ids without looping"
    import TodoCli
    set raw to {tasks: [{id: 9007199254740991, title: "Max"}, {id: 9007199254740991, title: "Max twin"}, {id: 1, title: "One"}, {id: -4, title: "Negative"}, {id: 1.5, title: "Fraction"}]}
    set store to TodoCli.normalize_store(raw)
    expect length(store.tasks) to be 5
    expect store.tasks[0].id to be 9007199254740991
    expect store.tasks[1].id is not store.tasks[0].id to be yes
    expect store.tasks[2].id is not store.tasks[1].id to be yes
    expect store.tasks[3].id is not store.tasks[2].id to be yes
    expect store.tasks[4].id is not store.tasks[3].id to be yes
    expect store.next_id > 0 to be yes
    expect store.next_id is not store.tasks[0].id to be yes
end
test "sort_tasks scales to thousands of tasks"
    import TodoCli
    set tasks to []
    set index to 0
    while index < 3000
        set tasks to push(tasks, {id: index + 1, title: "Task " + to_text(2999 - index), done: no, tags: [], created: index, deadline: nothing, completed: nothing})
        set index to index + 1
    end
    set by_title to TodoCli.sort_tasks(tasks, "title", no)
    expect length(by_title) to be 3000
    expect by_title[0].title to be "Task 0"
    set by_id to TodoCli.sort_tasks(tasks, "id", no)
    expect by_id[0].id to be 1
    expect by_id[2999].id to be 3000
    set reversed to TodoCli.sort_tasks(tasks, "id", yes)
    expect reversed[0].id to be 3000
    expect reversed[2999].id to be 1
end
test "blank tag values and blank due values are rejected"
    import TodoCli
    set add_blank to TodoCli.parse_add_args(["Task", "--tag="])
    expect add_blank.ok to be no
    expect contains(add_blank.message, "--tag needs a value") to be yes
    set add_space to TodoCli.parse_add_args(["Task", "--tag", "   "])
    expect add_space.ok to be no
    set list_blank to TodoCli.parse_list_args(["--tag="])
    expect list_blank.ok to be no
    expect contains(list_blank.message, "--tag needs a value") to be yes
    set list_space to TodoCli.parse_list_args(["--tag", "   "])
    expect list_space.ok to be no
    set add_due to TodoCli.parse_add_args(["Task", "--due="])
    expect add_due.ok to be no
    expect contains(add_due.message, "--due needs a date") to be yes
end
test "due rejects a blank value but none still clears it"
    import TodoCli
    set path to "tests/.todo_cli_due_blank.json"
    if files.exists(path) then
        files.delete(path)
    end
    TodoCli.run_command(path, ["add", "Task", "--due", "2027-01-16"], 1800000000)
    set blank to TodoCli.run_command(path, ["due", "1", ""], 1800000000)
    expect blank.ok to be no
    expect contains(blank.message, "due needs a date") to be yes
    expect TodoCli.find_task(TodoCli.load_store(path).store, 1).deadline is not nothing to be yes
    set cleared to TodoCli.run_command(path, ["due", "1", "none"], 1800000000)
    expect cleared.ok to be yes
    expect TodoCli.find_task(TodoCli.load_store(path).store, 1).deadline to be nothing
    files.delete(path)
end
test "parse_positive_id rejects decimal and exponent spellings"
    import TodoCli
    expect TodoCli.parse_positive_id("1.0").ok to be no
    expect TodoCli.parse_positive_id("1e3").ok to be no
    expect TodoCli.parse_positive_id(" 12 ").ok to be yes
    expect TodoCli.parse_positive_id(" 12 ").value to be 12
end
test "save_store cleans its temporary file when the final rename fails"
    import TodoCli
    set prefix to "tests.tmp."
    set names_before to path.list(".")
    for each name_before in names_before
        if starts_with(name_before, prefix) then
            files.delete(name_before)
        end
    end
    set saved to TodoCli.save_store("tests", TodoCli.empty_store())
    expect saved.ok to be no
    expect contains(saved.message, "cannot write task store") to be yes
    set names_after to path.list(".")
    set leftovers to 0
    for each name_after in names_after
        if starts_with(name_after, prefix) then
            set leftovers to leftovers + 1
        end
    end
    expect leftovers to be 0
    expect files.exists("tests") to be yes
end
test "far-future unknown-owner lock epochs are treated as stale"
    import TodoCli
    set path to "tests/.todo_cli_lock_future.lock"
    set pid to TodoCli.current_pid()
    files.write(path, json.stringify({pid: 0, session: "future", epoch: time.now().seconds + 999999999, app: "todo_cli", version: "0.2.0"}))
    set acquired to TodoCli.acquire_lock(path, pid, "new", "/proc")
    expect acquired.ok to be yes
    expect acquired.stale to be yes
    TodoCli.release_lock(path, pid)
    files.write(path, json.stringify({pid: 0, session: "recent", epoch: time.now().seconds, app: "todo_cli", version: "0.2.0"}))
    set blocked to TodoCli.acquire_lock(path, pid, "new", "/proc")
    expect blocked.ok to be no
    expect contains(blocked.message, "unknown process") to be yes
    files.delete(path)
end
test "sanitize_display preserves multibyte unicode while removing controls"
    import TodoCli
    set unicode to "ĀĐ中éΩ"
    expect TodoCli.sanitize_display(unicode) to be unicode
    set c1 to bytes.text([194, 128])
    set bidi to bytes.text([226, 128, 174])
    set hostile to "Ā" + c1 + "Đ" + bidi + "中"
    expect TodoCli.sanitize_display(hostile) to be "ĀĐ中"
    set line to TodoCli.format_task({id: 1, title: unicode, done: no, tags: ["ĀĐ"], created: 1, deadline: nothing, completed: nothing}, 1800000000)
    expect contains(line, unicode) to be yes
    expect contains(line, "tags: ĀĐ") to be yes
end
test "numeric parsers reject values beyond the safe task id range"
    import TodoCli
    set huge_id to TodoCli.parse_positive_id("9007199254740992")
    expect huge_id.ok to be no
    expect contains(huge_id.message, "too large") to be yes
    set max_id to TodoCli.parse_positive_id("9007199254740991")
    expect max_id.ok to be yes
    expect max_id.value to be 9007199254740991
    set huge_limit to TodoCli.parse_limit("9007199254740992")
    expect huge_limit.ok to be no
    expect contains(huge_limit.message, "too large") to be yes
    set zero_limit to TodoCli.parse_limit("0")
    expect zero_limit.ok to be yes
    expect zero_limit.value to be 0
end
test "add_task wraps safely at the maximum task id and repairs a bad next id"
    import TodoCli
    set max_id to 9007199254740991
    set store to {version: 1, next_id: max_id, tasks: [{id: max_id, title: "Max", done: no, tags: [], created: 1, deadline: nothing, completed: nothing}]}
    set store to TodoCli.add_task(store, "Wrap", [], nothing, 2)
    expect store.tasks[1].id to be 1
    expect store.next_id to be 2
    expect store.next_id is not store.tasks[1].id to be yes
    set broken to {version: 1, next_id: "bad", tasks: [{id: 1, title: "One", done: no, tags: [], created: 1, deadline: nothing, completed: nothing}]}
    set broken to TodoCli.add_task(broken, "Fallback", [], nothing, 2)
    expect broken.tasks[1].id to be 2
    expect broken.next_id to be 3
end
test "load_store rejects unsupported store versions without quarantining"
    import TodoCli
    set path to "tests/.todo_cli_version.json"
    files.write(path, json.stringify({version: 2, tasks: []}))
    set loaded to TodoCli.load_store(path)
    expect loaded.ok to be no
    expect loaded.kind to be "version"
    expect contains(loaded.message, "unsupported store version 2") to be yes
    set recovered to TodoCli.load_or_recover_store(path)
    expect recovered.ok to be no
    expect recovered.recovered to be no
    expect files.exists(path) to be yes
    expect contains(recovered.message, "left untouched") to be yes
    files.write(path, json.stringify({version: "one", tasks: []}))
    set malformed to TodoCli.load_store(path)
    expect malformed.ok to be yes
    expect malformed.store.version to be 1
    expect malformed.store.tasks to be []
    files.write(path, json.stringify({version: 0, tasks: []}))
    set legacy to TodoCli.load_store(path)
    expect legacy.ok to be yes
    expect legacy.store.tasks to be []
    files.write(path, json.stringify({version: -3, tasks: []}))
    set negative to TodoCli.load_store(path)
    expect negative.ok to be yes
    files.delete(path)
end
test "end-of-options marker allows dash-prefixed titles tags and searches"
    import TodoCli
    set path to "tests/.todo_cli_end_of_options.json"
    if files.exists(path) then
        files.delete(path)
    end
    set now to 1800000000
    set added to TodoCli.run_command(path, ["add", "--", "--help", "-v"], now)
    expect added.ok to be yes
    expect added.output to be "Added #1: --help -v"
    set edited to TodoCli.run_command(path, ["edit", "1", "--", "-new", "title"], now)
    expect edited.ok to be yes
    expect edited.output to be "Renamed #1: -new title"
    set tagged to TodoCli.run_command(path, ["tag", "1", "--", "-odd"], now)
    expect tagged.ok to be yes
    expect tagged.output to be "Tagged #1: -odd"
    set found to TodoCli.run_command(path, ["search", "--", "-new"], now)
    expect found.ok to be yes
    expect contains(found.output, "-new title") to be yes
    set literal_file to TodoCli.run_command(path, ["add", "--", "--file", "literal.json"], now)
    expect literal_file.ok to be yes
    expect literal_file.output to be "Added #2: --file literal.json"
    expect files.exists("literal.json") to be no
    set bad_list to TodoCli.run_command(path, ["list", "--", "--all"], now)
    expect bad_list.ok to be no
    expect contains(bad_list.message, "Unexpected argument") to be yes
    set plain_list to TodoCli.run_command(path, ["list", "--"], now)
    expect plain_list.ok to be yes
    set parsed_default to TodoCli.parse_list_args(["--"])
    expect parsed_default.ok to be yes
    expect parsed_default.status to be "pending"
    files.delete(path)
    if files.exists(path + ".lock") then
        files.delete(path + ".lock")
    end
end
test "idempotent mutations report no-op without rewriting the store"
    import TodoCli
    set path to "tests/.todo_cli_idempotent.json"
    if files.exists(path) then
        files.delete(path)
    end
    set now to 1800000000
    TodoCli.run_command(path, ["add", "Task", "--tag", "home"], now)
    set undo to TodoCli.run_command(path, ["undo", "1"], now)
    expect undo.ok to be yes
    expect undo.changed to be no
    expect undo.output to be "Task #1 is already pending."
    set tag_again to TodoCli.run_command(path, ["tag", "1", "HOME"], now)
    expect tag_again.ok to be yes
    expect tag_again.changed to be no
    expect contains(tag_again.output, "already has tag") to be yes
    set untag_missing to TodoCli.run_command(path, ["untag", "1", "work"], now)
    expect untag_missing.ok to be yes
    expect untag_missing.changed to be no
    expect contains(untag_missing.output, "does not have tag") to be yes
    set untag_blank to TodoCli.run_command(path, ["untag", "1", ""], now)
    expect untag_blank.ok to be no
    expect contains(untag_blank.message, "non-empty tag") to be yes
    set loaded to TodoCli.load_store(path)
    expect loaded.store.tasks[0].tags to be ["home"]
    files.delete(path)
    if files.exists(path + ".lock") then
        files.delete(path + ".lock")
    end
end
test "stats json exposes both the tag list and the tag count"
    import TodoCli
    set path to "tests/.todo_cli_stats_tags.json"
    if files.exists(path) then
        files.delete(path)
    end
    TodoCli.run_command(path, ["add", "One", "--tag", "work", "--tag", "home"], 1800000000)
    set stats to TodoCli.run_command(path, ["stats", "--json"], 1800000000)
    set data to json.parse(stats.output)
    expect data.tag_count to be 2
    expect data.tags to be ["home", "work"]
    files.delete(path)
    if files.exists(path + ".lock") then
        files.delete(path + ".lock")
    end
end
test "save_store uses unique temporary siblings and leaves none behind"
    import TodoCli
    set path to "tests/.todo_cli_unique_temp.json"
    if files.exists(path) then
        files.delete(path)
    end
    set prefix to ".todo_cli_unique_temp.json.tmp."
    set names_before to path.list("tests")
    for each name_before in names_before
        if starts_with(name_before, prefix) then
            files.delete("tests/" + name_before)
        end
    end
    TodoCli.save_store(path, TodoCli.add_task(TodoCli.empty_store(), "One", [], nothing, 1))
    TodoCli.save_store(path, TodoCli.add_task(TodoCli.empty_store(), "Two", [], nothing, 2))
    set names_after to path.list("tests")
    set leftover to 0
    for each name_after in names_after
        if starts_with(name_after, prefix) then
            set leftover to leftover + 1
        end
    end
    expect leftover to be 0
    expect TodoCli.load_store(path).store.tasks[0].title to be "Two"
    files.delete(path)
end
test "failed store reads and writes still release the cooperative lock"
    import TodoCli
    set lock_path to "tests.lock"
    if files.exists(lock_path) then
        files.delete(lock_path)
    end
    set read_error to TodoCli.run_command("tests", ["add", "Nope"], 1800000000)
    expect read_error.ok to be no
    expect contains(read_error.message, "directory") to be yes
    expect files.exists(lock_path) to be no
    set write_path to "tests/.todo_cli_write_error.json"
    if files.exists(write_path) then
        files.delete(write_path)
    end
    if files.exists(write_path + ".lock") then
        files.delete(write_path + ".lock")
    end
    TodoCli.run_command(write_path, ["add", "Keep"], 1800000000)
    set write_error to TodoCli.run_command(write_path, ["export", "tests"], 1800000000)
    expect write_error.ok to be no
    expect contains(write_error.message, "cannot write task store") to be yes
    expect files.exists(write_path + ".lock") to be no
    expect length(TodoCli.load_store(write_path).store.tasks) to be 1
    files.delete(write_path)
end
test "locks with valid JSON but malformed owner fields are reclaimed"
    import TodoCli
    set path to "tests/.todo_cli_lock_shapes.lock"
    set pid to TodoCli.current_pid()
    files.write(path, "{}")
    set empty_owner to TodoCli.acquire_lock(path, pid, "new", "/proc")
    expect empty_owner.ok to be yes
    expect empty_owner.stale to be yes
    TodoCli.release_lock(path, pid)
    files.write(path, json.stringify({pid: "nope", session: "x", epoch: "later", owner: {}}))
    set bad_types to TodoCli.acquire_lock(path, pid, "new", "/proc")
    expect bad_types.ok to be yes
    expect bad_types.stale to be yes
    TodoCli.release_lock(path, pid)
    files.write(path, "[1, 2, 3]")
    set list_payload to TodoCli.acquire_lock(path, pid, "new", "/proc")
    expect list_payload.ok to be yes
    expect list_payload.stale to be yes
    TodoCli.release_lock(path, pid)
end
test "load_store accepts a UTF-8 byte order mark before the JSON object"
    import TodoCli
    set path to "tests/.todo_cli_bom.json"
    set bom to bytes.text([239, 187, 191])
    set payload to json.stringify({version: 1, next_id: 2, tasks: [{id: 1, title: "Bom", done: no, tags: [], created: 1, deadline: nothing, completed: nothing}]})
    files.write(path, bom + payload)
    set loaded to TodoCli.load_store(path)
    expect loaded.ok to be yes
    expect loaded.store.tasks[0].title to be "Bom"
    files.delete(path)
end
test "add wraps safely when next_id is at the maximum"
    import TodoCli
    set path to "tests/.todo_cli_max_id.json"
    if files.exists(path) then
        files.delete(path)
    end
    files.write(path, json.stringify({version: 1, next_id: 9007199254740991, tasks: []}))
    set result to TodoCli.run_command(path, ["add", "Last"], 1800000000)
    expect result.ok to be yes
    expect result.output to be "Added #9007199254740991: Last"
    set loaded to TodoCli.load_store(path)
    expect loaded.store.tasks[0].id to be 9007199254740991
    expect loaded.store.next_id to be 1
    files.delete(path)
    if files.exists(path + ".lock") then
        files.delete(path + ".lock")
    end
end
test "json export escapes terminal control characters"
    import TodoCli
    set path to "tests/.todo_cli_json_controls.json"
    if files.exists(path) then
        files.delete(path)
    end
    set esc to bytes.text([27])
    set c1 to bytes.text([194, 128])
    set bidi to bytes.text([226, 128, 174])
    set title to "Evil" + esc + "[31m" + c1 + bidi + "Task"
    TodoCli.run_command(path, ["add", title], 1800000000)
    set plain to TodoCli.run_command(path, ["export"], 1800000000)
    expect plain.ok to be yes
    expect contains(plain.output, esc) to be no
    expect contains(plain.output, c1) to be no
    expect contains(plain.output, bidi) to be no
    set encoded to TodoCli.run_command(path, ["--json", "export"], 1800000000)
    expect encoded.ok to be yes
    expect contains(encoded.output, esc) to be no
    expect contains(encoded.output, c1) to be no
    expect contains(encoded.output, bidi) to be no
    set data to json.parse(encoded.output)
    expect data.tasks[0].title to be title
    files.delete(path)
    if files.exists(path + ".lock") then
        files.delete(path + ".lock")
    end
end
test "unknown commands and options sanitize pasted controls"
    import TodoCli
    set esc to bytes.text([27])
    set bidi to bytes.text([226, 128, 174])
    set unknown to TodoCli.run_command("tests/.todo_cli_sanitize_unknown.json", ["wat" + esc + bidi], 1800000000)
    expect unknown.ok to be no
    expect contains(unknown.message, esc) to be no
    expect contains(unknown.message, bidi) to be no
    set bad_option to TodoCli.run_command("tests/.todo_cli_sanitize_unknown.json", ["add", "Task", "--bad" + esc + bidi], 1800000000)
    expect bad_option.ok to be no
    expect contains(bad_option.message, esc) to be no
    expect contains(bad_option.message, bidi) to be no
    if files.exists("tests/.todo_cli_sanitize_unknown.json") then
        files.delete("tests/.todo_cli_sanitize_unknown.json")
    end
    if files.exists("tests/.todo_cli_sanitize_unknown.json.lock") then
        files.delete("tests/.todo_cli_sanitize_unknown.json.lock")
    end
end
test "parse_deadline rejects dates outside the supported range"
    import TodoCli
    set low to TodoCli.parse_deadline("0000-01-01")
    expect low.ok to be no
    expect contains(low.message, "out of range") to be yes
    set high to TodoCli.parse_deadline("10000-01-01")
    expect high.ok to be no
    expect TodoCli.parse_deadline("9999-12-31").ok to be yes
end
test "global end-of-options marker before the command is stripped"
    import TodoCli
    set path to "tests/.todo_cli_global_marker.json"
    if files.exists(path) then
        files.delete(path)
    end
    set result to TodoCli.run_command(path, ["--", "version"], 1800000000)
    expect result.ok to be yes
    expect contains(result.output, "0.2.0") to be yes
    if files.exists(path) then
        files.delete(path)
    end
end
test "json search honors end-of-options for dash-prefixed needles"
    import TodoCli
    set path to "tests/.todo_cli_json_search_dash.json"
    if files.exists(path) then
        files.delete(path)
    end
    TodoCli.run_command(path, ["add", "--", "-needle"], 1800000000)
    set found to TodoCli.run_command(path, ["--json", "search", "--", "-needle"], 1800000000)
    expect found.ok to be yes
    set data to json.parse(found.output)
    expect data.count to be 1
    expect data.tasks[0].title to be "-needle"
    files.delete(path)
    if files.exists(path + ".lock") then
        files.delete(path + ".lock")
    end
end
test "commands reject unexpected trailing arguments"
    import TodoCli
    set path to "tests/.todo_cli_extra_args.json"
    if files.exists(path) then
        files.delete(path)
    end
    TodoCli.run_command(path, ["add", "Task"], 1800000000)
    set shown to TodoCli.run_command(path, ["show", "1", "junk"], 1800000000)
    expect shown.ok to be no
    expect contains(shown.message, "exactly one") to be yes
    set cleared to TodoCli.run_command(path, ["clear", "junk"], 1800000000)
    expect cleared.ok to be no
    set exported to TodoCli.run_command(path, ["export", "tests/.a.json", "tests/.b.json"], 1800000000)
    expect exported.ok to be no
    expect files.exists("tests/.a.json") to be no
    expect files.exists("tests/.b.json") to be no
    files.delete(path)
    if files.exists(path + ".lock") then
        files.delete(path + ".lock")
    end
end
test "clear with nothing completed reports no change and leaves the file alone"
    import TodoCli
    set path to "tests/.todo_cli_clear_noop.json"
    if files.exists(path) then
        files.delete(path)
    end
    TodoCli.run_command(path, ["add", "Pending"], 1800000000)
    set original_text to files.read(path)
    set cleared to TodoCli.run_command(path, ["clear"], 1800000000)
    expect cleared.ok to be yes
    expect cleared.changed to be no
    expect cleared.output to be "Removed 0 completed task(s)."
    expect files.read(path) to be original_text
    files.delete(path)
    if files.exists(path + ".lock") then
        files.delete(path + ".lock")
    end
end
test "BOM-only stores load as empty without quarantine"
    import TodoCli
    set path to "tests/.todo_cli_bom_only.json"
    set bom to bytes.text([239, 187, 191])
    files.write(path, bom)
    set loaded to TodoCli.load_store(path)
    expect loaded.ok to be yes
    expect loaded.store.tasks to be []
    expect loaded.store.next_id to be 1
    set recovered to TodoCli.load_or_recover_store(path)
    expect recovered.ok to be yes
    expect recovered.recovered to be no
    expect files.read(path) to be bom
    files.delete(path)
end
test "sanitize_display preserves zero-width joiners and spaces"
    import TodoCli
    set zwsp to bytes.text([226, 128, 139])
    set zwnj to bytes.text([226, 128, 140])
    set zwj to bytes.text([226, 128, 141])
    set value to "a" + zwsp + "b" + zwnj + "c" + zwj + "d"
    expect TodoCli.sanitize_display(value) to be value
end
test "normalize_store assigns unique ids for many duplicate ids"
    import TodoCli
    set tasks to []
    set index to 0
    while index < 300
        set tasks to push(tasks, {id: 7, title: "duplicate " + to_text(index), done: no, tags: [], created: 1, deadline: nothing, completed: nothing})
        set index to index + 1
    end
    set normalized to TodoCli.normalize_store({version: 1, next_id: 7, tasks: tasks})
    expect length(normalized.tasks) to be 300
    set ids to []
    for each task in normalized.tasks
        set ids to push(ids, task.id)
    end
    set sorted_ids to sort(ids)
    set unique to yes
    set previous to nothing
    set first to yes
    for each id in sorted_ids
        if first is no and id is previous then
            set unique to no
        end
        set previous to id
        set first to no
    end
    expect unique to be yes
    expect normalized.tasks[0].id to be 7
    expect normalized.tasks[299].id to be 306
    expect normalized.next_id to be 307
end
test "dry-run validates mutations without touching the store or leaving a lock"
    import TodoCli
    set path to "tests/.todo_cli_dry_run.json"
    if files.exists(path) then
        files.delete(path)
    end
    set added to TodoCli.run_command(path, ["--dry-run", "add", "Ghost"], 1800000000)
    expect added.ok to be yes
    expect added.changed to be yes
    expect added.output to be "Added #1: Ghost"
    expect files.exists(path) to be no
    expect files.exists(path + ".lock") to be no
    TodoCli.run_command(path, ["add", "Real"], 1800000000)
    set original_text to files.read(path)
    set done to TodoCli.run_command(path, ["--dry-run", "done", "1"], 1800000000)
    expect done.ok to be yes
    expect done.changed to be yes
    expect done.output to be "Completed #1: Real"
    expect files.read(path) to be original_text
    set removed to TodoCli.run_command(path, ["--dry-run", "remove", "1"], 1800000000)
    expect removed.ok to be yes
    expect removed.changed to be yes
    expect files.read(path) to be original_text
    set listed to TodoCli.run_command(path, ["list"], 1800000000)
    expect contains(listed.output, "#1 Real") to be yes
    expect files.read(path) to be original_text
    files.delete(path)
    if files.exists(path + ".lock") then
        files.delete(path + ".lock")
    end
end
test "import merges tasks reassigns colliding ids and preserves fields"
    import TodoCli
    set path to "tests/.todo_cli_import_target.json"
    set source_path to "tests/.todo_cli_import_source.json"
    if files.exists(path) then
        files.delete(path)
    end
    if files.exists(source_path) then
        files.delete(source_path)
    end
    set now to 1800000000
    TodoCli.run_command(path, ["add", "Current one", "--tag", "home"], now)
    TodoCli.run_command(path, ["add", "Current two"], now)
    set incoming to TodoCli.add_task(TodoCli.empty_store(), "Imported done", ["work"], TodoCli.parse_deadline("2027-01-16").value, 100)
    set incoming to TodoCli.complete_task(incoming, 1, 200)
    set incoming to TodoCli.add_task(incoming, "Imported pending", ["urgent", "WORK"], nothing, 110)
    set saved to TodoCli.save_store(source_path, incoming)
    expect saved.ok to be yes
    set result to TodoCli.run_command(path, ["import", source_path], now)
    expect result.ok to be yes
    expect result.changed to be yes
    expect result.output to be "Imported 2 task(s) from " + source_path + "."
    set loaded to TodoCli.load_store(path)
    expect length(loaded.store.tasks) to be 4
    expect loaded.store.tasks[0].title to be "Current one"
    expect loaded.store.tasks[1].title to be "Current two"
    expect loaded.store.tasks[2].id to be 3
    expect loaded.store.tasks[2].title to be "Imported done"
    expect loaded.store.tasks[2].done to be yes
    expect loaded.store.tasks[2].completed to be 200
    expect loaded.store.tasks[2].tags to be ["work"]
    expect time.format(loaded.store.tasks[2].deadline, "%Y-%m-%d") to be "2027-01-16"
    expect loaded.store.tasks[3].id to be 4
    expect loaded.store.tasks[3].title to be "Imported pending"
    expect loaded.store.tasks[3].done to be no
    expect loaded.store.tasks[3].tags to be ["urgent", "work"]
    expect loaded.store.next_id to be 5
    expect files.exists(source_path) to be yes
    files.delete(path)
    files.delete(source_path)
    if files.exists(path + ".lock") then
        files.delete(path + ".lock")
    end
end
test "import reports missing directories corrupt files and bad arguments"
    import TodoCli
    set path to "tests/.todo_cli_import_errors.json"
    set source_path to "tests/.todo_cli_import_bad_source.json"
    if files.exists(path) then
        files.delete(path)
    end
    if files.exists(source_path) then
        files.delete(source_path)
    end
    set missing to TodoCli.run_command(path, ["import", "tests/.todo_cli_import_absent.json"], 1800000000)
    expect missing.ok to be no
    expect contains(missing.message, "does not exist") to be yes
    set directory to TodoCli.run_command(path, ["import", "tests"], 1800000000)
    expect directory.ok to be no
    expect contains(directory.message, "directory") to be yes
    files.write(source_path, "{not json")
    set corrupt to TodoCli.run_command(path, ["import", source_path], 1800000000)
    expect corrupt.ok to be no
    expect contains(corrupt.message, "Cannot read task store") to be yes
    expect files.exists(source_path) to be yes
    set no_path to TodoCli.run_command(path, ["import"], 1800000000)
    expect no_path.ok to be no
    expect contains(no_path.message, "needs a file path") to be yes
    set extra to TodoCli.run_command(path, ["import", source_path, "junk"], 1800000000)
    expect extra.ok to be no
    expect contains(extra.message, "at most one") to be yes
    set unknown to TodoCli.run_command(path, ["import", "--wat"], 1800000000)
    expect unknown.ok to be no
    expect contains(unknown.message, "Unknown option") to be yes
    expect files.exists(path) to be no
    files.delete(source_path)
end
test "import replace swaps the whole store and dry-run keeps the old one"
    import TodoCli
    set path to "tests/.todo_cli_import_replace.json"
    set source_path to "tests/.todo_cli_import_replace_source.json"
    if files.exists(path) then
        files.delete(path)
    end
    if files.exists(source_path) then
        files.delete(source_path)
    end
    set now to 1800000000
    TodoCli.run_command(path, ["add", "Old task"], now)
    set incoming to TodoCli.add_task(TodoCli.empty_store(), "Only task", ["safe"], nothing, 5)
    TodoCli.save_store(source_path, incoming)
    set preview to TodoCli.run_command(path, ["--dry-run", "import", "--replace", source_path], now)
    expect preview.ok to be yes
    expect preview.changed to be yes
    expect contains(preview.output, "replaced existing tasks") to be yes
    expect length(TodoCli.load_store(path).store.tasks) to be 1
    expect TodoCli.load_store(path).store.tasks[0].title to be "Old task"
    set replaced to TodoCli.run_command(path, ["import", "--replace", source_path], now)
    expect replaced.ok to be yes
    expect replaced.changed to be yes
    expect replaced.output to be "Imported 1 task(s) from " + source_path + " (replaced existing tasks)."
    set loaded to TodoCli.load_store(path)
    expect length(loaded.store.tasks) to be 1
    expect loaded.store.tasks[0].title to be "Only task"
    expect loaded.store.tasks[0].tags to be ["safe"]
    files.delete(path)
    files.delete(source_path)
    if files.exists(path + ".lock") then
        files.delete(path + ".lock")
    end
end
test "import of an empty store is a no-op that leaves the file alone"
    import TodoCli
    set path to "tests/.todo_cli_import_empty.json"
    set source_path to "tests/.todo_cli_import_empty_source.json"
    if files.exists(path) then
        files.delete(path)
    end
    TodoCli.run_command(path, ["add", "Keep"], 1800000000)
    TodoCli.save_store(source_path, TodoCli.empty_store())
    set original_text to files.read(path)
    set result to TodoCli.run_command(path, ["import", source_path], 1800000000)
    expect result.ok to be yes
    expect result.changed to be no
    expect result.output to be "Imported 0 task(s) from " + source_path + "."
    expect files.read(path) to be original_text
    files.delete(path)
    files.delete(source_path)
    if files.exists(path + ".lock") then
        files.delete(path + ".lock")
    end
end
test "parse_import_args supports replace and literal dash paths"
    import TodoCli
    set flagged to TodoCli.parse_import_args(["store.json", "--replace"])
    expect flagged.ok to be yes
    expect flagged.file to be "store.json"
    expect flagged.replace to be yes
    set leading to TodoCli.parse_import_args(["--replace", "store.json"])
    expect leading.ok to be yes
    expect leading.replace to be yes
    set literal to TodoCli.parse_import_args(["--", "--replace"])
    expect literal.ok to be yes
    expect literal.file to be "--replace"
    expect literal.replace to be no
    expect TodoCli.parse_import_args([]).ok to be no
    expect TodoCli.parse_import_args(["a.json", "b.json"]).ok to be no
    set unknown to TodoCli.parse_import_args(["--bad"])
    expect unknown.ok to be no
    expect contains(unknown.message, "Unknown option") to be yes
end
test "retag renames a tag across tasks and avoids duplicates"
    import TodoCli
    set path to "tests/.todo_cli_retag.json"
    if files.exists(path) then
        files.delete(path)
    end
    set now to 1800000000
    TodoCli.run_command(path, ["add", "One", "--tag", "home", "--tag", "work"], now)
    TodoCli.run_command(path, ["add", "Two", "--tag", "home"], now)
    TodoCli.run_command(path, ["add", "Three", "--tag", "work"], now)
    set renamed to TodoCli.run_command(path, ["retag", "HOME", "House"], now)
    expect renamed.ok to be yes
    expect renamed.changed to be yes
    expect renamed.output to be "Renamed tag 'home' to 'house'."
    set loaded to TodoCli.load_store(path)
    expect loaded.store.tasks[0].tags to be ["house", "work"]
    expect loaded.store.tasks[1].tags to be ["house"]
    expect loaded.store.tasks[2].tags to be ["work"]
    set missing to TodoCli.run_command(path, ["retag", "absent", "new"], now)
    expect missing.ok to be yes
    expect missing.changed to be no
    expect missing.output to be "No task has tag 'absent'."
    set same to TodoCli.run_command(path, ["retag", "work", "work"], now)
    expect same.ok to be yes
    expect same.changed to be no
    expect contains(same.output, "already named that") to be yes
    set too_few to TodoCli.run_command(path, ["retag", "work"], now)
    expect too_few.ok to be no
    expect contains(too_few.message, "old tag and a new tag") to be yes
    set too_many to TodoCli.run_command(path, ["retag", "a", "b", "c"], now)
    expect too_many.ok to be no
    expect contains(too_many.message, "exactly") to be yes
    set blank to TodoCli.run_command(path, ["retag", " ", "b"], now)
    expect blank.ok to be no
    expect contains(blank.message, "non-empty old tag") to be yes
    set blank_new to TodoCli.run_command(path, ["retag", "work", " "], now)
    expect blank_new.ok to be no
    expect contains(blank_new.message, "non-empty new tag") to be yes
    files.delete(path)
    if files.exists(path + ".lock") then
        files.delete(path + ".lock")
    end
end
test "retag merges an existing destination tag without duplicating it"
    import TodoCli
    set store to TodoCli.empty_store()
    set store to TodoCli.add_task(store, "Both", ["old", "new"], nothing, 1)
    set store to TodoCli.add_task(store, "Only old", ["old"], nothing, 2)
    set renamed to TodoCli.rename_tag(store, "old", "new")
    expect renamed.tasks[0].tags to be ["new"]
    expect renamed.tasks[1].tags to be ["new"]
    set unchanged to TodoCli.rename_tag(store, "missing", "new")
    expect unchanged.tasks[0].tags to be ["old", "new"]
    set blank to TodoCli.rename_tag(store, "old", "")
    expect blank.tasks[0].tags to be ["old", "new"]
end
test "duplicate clones a task as pending and keeps tags and deadline"
    import TodoCli
    set path to "tests/.todo_cli_duplicate.json"
    if files.exists(path) then
        files.delete(path)
    end
    set now to 1800000000
    TodoCli.run_command(path, ["add", "Original", "--tag", "home", "--due", "2027-01-16"], now)
    TodoCli.run_command(path, ["done", "1"], now)
    set copied to TodoCli.run_command(path, ["duplicate", "1"], now)
    expect copied.ok to be yes
    expect copied.changed to be yes
    expect copied.output to be "Duplicated #1 as #2: Original"
    set loaded to TodoCli.load_store(path)
    expect length(loaded.store.tasks) to be 2
    expect loaded.store.tasks[1].title to be "Original"
    expect loaded.store.tasks[1].done to be no
    expect loaded.store.tasks[1].completed to be nothing
    expect loaded.store.tasks[1].tags to be ["home"]
    expect time.format(loaded.store.tasks[1].deadline, "%Y-%m-%d") to be "2027-01-16"
    expect loaded.store.tasks[1].created to be now
    set cloned to TodoCli.run_command(path, ["clone", "2"], now)
    expect cloned.ok to be yes
    expect contains(cloned.output, "Duplicated #2 as #3") to be yes
    set missing to TodoCli.run_command(path, ["duplicate", "99"], now)
    expect missing.ok to be no
    expect contains(missing.message, "No task with id 99") to be yes
    set extra to TodoCli.run_command(path, ["duplicate", "1", "junk"], now)
    expect extra.ok to be no
    expect contains(extra.message, "exactly one") to be yes
    files.delete(path)
    if files.exists(path + ".lock") then
        files.delete(path + ".lock")
    end
end
test "default cli options include a disabled dry-run flag"
    import TodoCli
    set options to TodoCli.default_cli_options()
    expect options.dry_run to be no
    expect options.lock to be yes
    set parsed to TodoCli.parse_cli_options(["--dry-run", "--no-lock", "list"])
    expect parsed.ok to be yes
    expect parsed.options.dry_run to be yes
    expect parsed.options.lock to be no
    expect parsed.args to be ["list"]
end

test "long hostile titles and tags are sanitized and escaped without rescanning"
    import TodoCli
    set esc to bytes.text([27])
    set c1 to bytes.text([194, 128])
    set bidi to bytes.text([226, 128, 174])
    set chunk to "safe" + esc + bidi + c1 + "text-"
    set parts to []
    set i to 0
    while i < 1000
        set parts to push(parts, chunk)
        set i to i + 1
    end
    set long_text to join(parts, "")
    expect length(long_text) > 10000 to be yes
    set clean to TodoCli.sanitize_display(long_text)
    expect contains(clean, esc) to be no
    expect contains(clean, c1) to be no
    expect contains(clean, bidi) to be no
    expect contains(clean, "safe text-") to be yes
    set encoded to TodoCli.safe_json({title: long_text, tags: [long_text]})
    expect contains(encoded, esc) to be no
    expect contains(encoded, c1) to be no
    expect contains(encoded, bidi) to be no
    set decoded to json.parse(encoded)
    expect decoded.title to be long_text
    expect decoded.tags[0] to be long_text
end
test "long titles and tags survive add list search and export file round trips"
    import TodoCli
    set path to "tests/.todo_cli_long_values.json"
    set export_path to "tests/.todo_cli_long_values_export.json"
    if files.exists(path) then
        files.delete(path)
    end
    if files.exists(export_path) then
        files.delete(export_path)
    end
    set esc to bytes.text([27])
    set c1 to bytes.text([194, 128])
    set bidi to bytes.text([226, 128, 174])
    set chunk to "safe" + esc + bidi + c1 + "text-"
    set parts to []
    set i to 0
    while i < 1000
        set parts to push(parts, chunk)
        set i to i + 1
    end
    set long_text to join(parts, "")
    set now to 1800000000
    set added to TodoCli.run_command(path, ["add", long_text, "--tag", long_text], now)
    expect added.ok to be yes
    set listed to TodoCli.run_command(path, ["list"], now)
    expect listed.ok to be yes
    expect contains(listed.output, esc) to be no
    expect contains(listed.output, c1) to be no
    expect contains(listed.output, bidi) to be no
    set found to TodoCli.run_command(path, ["search", "safe"], now)
    expect found.ok to be yes
    expect contains(found.output, "#1") to be yes
    set written to TodoCli.run_command(path, ["export", export_path], now)
    expect written.ok to be yes
    set export_text to files.read(export_path)
    expect contains(export_text, esc) to be no
    expect contains(export_text, c1) to be no
    expect contains(export_text, bidi) to be no
    set loaded_export to TodoCli.load_store(export_path)
    expect loaded_export.ok to be yes
    expect loaded_export.store.tasks[0].title to be long_text
    expect loaded_export.store.tasks[0].tags[0] to be long_text
    files.delete(path)
    files.delete(export_path)
    if files.exists(path + ".lock") then
        files.delete(path + ".lock")
    end
end
test "dry-run refuses export FILE without creating it"
    import TodoCli
    set path to "tests/.todo_cli_dry_run_export.json"
    set export_path to "tests/.todo_cli_dry_run_export_out.json"
    if files.exists(path) then
        files.delete(path)
    end
    if files.exists(export_path) then
        files.delete(export_path)
    end
    set now to 1800000000
    TodoCli.run_command(path, ["add", "Keep"], now)
    set refused to TodoCli.run_command(path, ["--dry-run", "export", export_path], now)
    expect refused.ok to be no
    expect contains(refused.message, "dry-run") to be yes
    expect files.exists(export_path) to be no
    set json_refused to TodoCli.run_command(path, ["--json", "--dry-run", "export", export_path], now)
    expect json_refused.ok to be no
    expect contains(json_refused.message, "dry-run") to be yes
    expect files.exists(export_path) to be no
    set preview to TodoCli.run_command(path, ["--dry-run", "export"], now)
    expect preview.ok to be yes
    expect contains(preview.output, "Keep") to be yes
    files.delete(path)
    if files.exists(path + ".lock") then
        files.delete(path + ".lock")
    end
end
test "special device paths are rejected instead of being read or written"
    import TodoCli
    set loaded to TodoCli.load_store("/dev/zero")
    expect loaded.ok to be no
    expect contains(loaded.message, "not a regular file") to be yes
    set saved to TodoCli.save_store("/dev/zero", TodoCli.empty_store())
    expect saved.ok to be no
    expect contains(saved.message, "not a regular file") to be yes
    set path to "tests/.todo_cli_special_import.json"
    if files.exists(path) then
        files.delete(path)
    end
    set imported to TodoCli.run_command(path, ["import", "/dev/zero"], 1800000000)
    expect imported.ok to be no
    expect contains(imported.message, "not a regular file") to be yes
    expect files.exists(path) to be no
    if files.exists(path + ".lock") then
        files.delete(path + ".lock")
    end
end
