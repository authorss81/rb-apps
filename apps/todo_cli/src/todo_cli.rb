module TodoCli
    constant STORE_VERSION to 1
    constant DAY_SECONDS to 86400
    constant DEFAULT_STORE to ".todo_cli.json"
    to empty_store()
        give back {version: STORE_VERSION, next_id: 1, tasks: []}
    end
    to default_store_path()
        give back DEFAULT_STORE
    end
    to day_seconds()
        give back DAY_SECONDS
    end
    to normalize_tags(tags)
        set clean_tags to []
        if not is_list(tags) then
            give back clean_tags
        end
        for each tag in tags
            if is_text(tag) then
                set clean to lowercase(trim(tag))
                if clean is not "" and not (clean is in clean_tags) then
                    set clean_tags to push(clean_tags, clean)
                end
            end
        end
        give back clean_tags
    end
    to normalize_task(raw, fallback_id)
        if not is_record(raw) then
            give back {id: fallback_id, title: "(untitled)", done: no, tags: [], created: 0, deadline: nothing, completed: nothing}
        end
        set id to fallback_id
        if is_number(raw.id) then
            if raw.id > 0 and floor(raw.id) is raw.id then
                set id to raw.id
            end
        end
        set title to "(untitled)"
        if is_text(raw.title) then
            if trim(raw.title) is not "" then
                set title to trim(raw.title)
            end
        end
        set done to no
        if raw.done is yes then
            set done to yes
        end
        set tags to []
        if is_list(raw.tags) then
            set tags to normalize_tags(raw.tags)
        end
        set created to 0
        if is_number(raw.created) then
            set created to raw.created
        end
        set deadline to nothing
        if is_number(raw.deadline) then
            set deadline to raw.deadline
        end
        set completed to nothing
        if is_number(raw.completed) then
            set completed to raw.completed
        end
        give back {id: id, title: title, done: done, tags: tags, created: created, deadline: deadline, completed: completed}
    end
    to normalize_store(raw)
        if not is_record(raw) then
            give back empty_store()
        end
        set tasks to []
        set seen_ids to []
        set max_id to 0
        if is_list(raw.tasks) then
            for each item in raw.tasks
                set task to normalize_task(item, max_id + 1)
                while task.id is in seen_ids
                    set max_id to max_id + 1
                    set task to {id: max_id, title: task.title, done: task.done, tags: task.tags, created: task.created, deadline: task.deadline, completed: task.completed}
                end
                set seen_ids to push(seen_ids, task.id)
                if task.id > max_id then
                    set max_id to task.id
                end
                set tasks to push(tasks, task)
            end
        end
        set next_id to max_id + 1
        if is_number(raw.next_id) then
            if raw.next_id >= next_id and floor(raw.next_id) is raw.next_id then
                set next_id to raw.next_id
            end
        end
        give back {version: STORE_VERSION, next_id: next_id, tasks: tasks}
    end
    to load_store(path)
        if not files.exists(path) then
            give back {ok: yes, store: empty_store(), message: ""}
        end
        set text to ""
        try
            set text to files.read(path)
        catch error of Error problem
            give back {ok: no, store: empty_store(), message: problem.message}
        end
        if trim(text) is "" then
            give back {ok: yes, store: empty_store(), message: ""}
        end
        set raw to nothing
        try
            set raw to json.parse(text)
        catch error of Error problem
            give back {ok: no, store: empty_store(), message: "Cannot read task store: " + problem.message}
        end
        give back {ok: yes, store: normalize_store(raw), message: ""}
    end
    to save_store(path, store)
        try
            files.write(path, json.stringify(store))
            give back {ok: yes, message: ""}
        catch error of Error problem
            give back {ok: no, message: problem.message}
        end
    end
    to task_index(store, id)
        set index to 0
        for each task in store.tasks
            if task.id is id then
                give back index
            end
            set index to index + 1
        end
        give back -1
    end
    to find_task(store, id)
        set index to task_index(store, id)
        if index < 0 then
            give back nothing
        end
        give back store.tasks[index]
    end
    to replace_task(store, id, replacement)
        set index to task_index(store, id)
        if index < 0 then
            give back store
        end
        set tasks to []
        set position to 0
        for each task in store.tasks
            if position is index then
                set tasks to push(tasks, replacement)
            else
                set tasks to push(tasks, task)
            end
            set position to position + 1
        end
        give back {version: store.version, next_id: store.next_id, tasks: tasks}
    end
    to add_task(store, title, tags, deadline, created)
        set clean_title to trim(title)
        if clean_title is "" then
            set clean_title to "(untitled)"
        end
        set task to {id: store.next_id, title: clean_title, done: no, tags: normalize_tags(tags), created: created, deadline: deadline, completed: nothing}
        give back {version: store.version, next_id: store.next_id + 1, tasks: push(store.tasks, task)}
    end
    to complete_task(store, id, now)
        set task to find_task(store, id)
        if task is nothing then
            give back store
        end
        if task.done is yes then
            give back store
        end
        set updated to {id: task.id, title: task.title, done: yes, tags: task.tags, created: task.created, deadline: task.deadline, completed: now}
        give back replace_task(store, id, updated)
    end
    to reopen_task(store, id)
        set task to find_task(store, id)
        if task is nothing then
            give back store
        end
        set updated to {id: task.id, title: task.title, done: no, tags: task.tags, created: task.created, deadline: task.deadline, completed: nothing}
        give back replace_task(store, id, updated)
    end
    to rename_task(store, id, title)
        set task to find_task(store, id)
        if task is nothing then
            give back store
        end
        set clean_title to trim(title)
        if clean_title is "" then
            give back store
        end
        set updated to {id: task.id, title: clean_title, done: task.done, tags: task.tags, created: task.created, deadline: task.deadline, completed: task.completed}
        give back replace_task(store, id, updated)
    end
    to add_task_tags(store, id, tags)
        set task to find_task(store, id)
        if task is nothing then
            give back store
        end
        set updated to {id: task.id, title: task.title, done: task.done, tags: normalize_tags(chain(task.tags, tags)), created: task.created, deadline: task.deadline, completed: task.completed}
        give back replace_task(store, id, updated)
    end
    to remove_task_tag(store, id, tag)
        set task to find_task(store, id)
        if task is nothing then
            give back store
        end
        set clean to lowercase(trim(tag))
        set kept to []
        for each existing in task.tags
            if existing is not clean then
                set kept to push(kept, existing)
            end
        end
        set updated to {id: task.id, title: task.title, done: task.done, tags: kept, created: task.created, deadline: task.deadline, completed: task.completed}
        give back replace_task(store, id, updated)
    end
    to set_task_deadline(store, id, deadline)
        set task to find_task(store, id)
        if task is nothing then
            give back store
        end
        set updated to {id: task.id, title: task.title, done: task.done, tags: task.tags, created: task.created, deadline: deadline, completed: task.completed}
        give back replace_task(store, id, updated)
    end
    to remove_task(store, id)
        if task_index(store, id) < 0 then
            give back store
        end
        set tasks to []
        for each task in store.tasks
            if task.id is not id then
                set tasks to push(tasks, task)
            end
        end
        give back {version: store.version, next_id: store.next_id, tasks: tasks}
    end
    to clear_completed(store)
        set tasks to []
        for each task in store.tasks
            if task.done is no then
                set tasks to push(tasks, task)
            end
        end
        give back {version: store.version, next_id: store.next_id, tasks: tasks}
    end
    to all_tags(store)
        set tags to []
        for each task in store.tasks
            for each tag in task.tags
                if not (tag is in tags) then
                    set tags to push(tags, tag)
                end
            end
        end
        give back sort(tags)
    end
    to is_overdue(task, now)
        if task.done is yes then
            give back no
        end
        if task.deadline is nothing then
            give back no
        end
        give back task.deadline < now
    end
    to is_due_soon(task, now)
        if task.done is yes then
            give back no
        end
        if task.deadline is nothing then
            give back no
        end
        if task.deadline < now then
            give back no
        end
        give back task.deadline < now + DAY_SECONDS
    end
    to matches_status(task, status)
        if status is "all" then
            give back yes
        end
        if status is "done" then
            give back task.done is yes
        end
        give back task.done is no
    end
    to matches_tag(task, tag)
        if tag is nothing then
            give back yes
        end
        give back tag is in task.tags
    end
    to matches_due(task, overdue, due_before, now)
        if overdue is yes then
            if is_overdue(task, now) is no then
                give back no
            end
        end
        if due_before is not nothing then
            if task.deadline is nothing then
                give back no
            end
            if task.deadline >= due_before then
                give back no
            end
        end
        give back yes
    end
    to query_tasks(store, status, tag, overdue, due_before, now)
        set clean_tag to nothing
        if is_text(tag) then
            set clean to lowercase(trim(tag))
            if clean is not "" then
                set clean_tag to clean
            end
        end
        set found to []
        for each task in store.tasks
            if matches_status(task, status) is yes then
                if matches_tag(task, clean_tag) is yes then
                    if matches_due(task, overdue, due_before, now) is yes then
                        set found to push(found, task)
                    end
                end
            end
        end
        give back found
    end
    to format_task(task, now)
        set marker to "[ ]"
        if task.done is yes then
            set marker to "[x]"
        end
        set line to marker + " #" + to_text(task.id) + " " + task.title
        if length(task.tags) > 0 then
            set line to line + "  tags: " + join(task.tags, ",")
        end
        if task.deadline is not nothing then
            set line to line + "  due: " + time.format(task.deadline, "%Y-%m-%d")
            if is_overdue(task, now) is yes then
                set line to line + " (overdue)"
            else if is_due_soon(task, now) is yes then
                set line to line + " (due soon)"
            end
        end
        if task.done is yes then
            if task.completed is not nothing then
                set line to line + "  done: " + time.format(task.completed, "%Y-%m-%d")
            end
        end
        give back line
    end
    to format_tasks(tasks, now)
        if length(tasks) is 0 then
            give back "No tasks."
        end
        set lines to []
        for each task in tasks
            set lines to push(lines, format_task(task, now))
        end
        give back join(lines, "\n")
    end
    to format_stats(store, now)
        set total to length(store.tasks)
        set pending to length(query_tasks(store, "pending", nothing, no, nothing, now))
        set done to length(query_tasks(store, "done", nothing, no, nothing, now))
        set overdue to length(query_tasks(store, "pending", nothing, yes, nothing, now))
        set tags to all_tags(store)
        give back "Total: " + to_text(total) + "\nPending: " + to_text(pending) + "\nDone: " + to_text(done) + "\nOverdue: " + to_text(overdue) + "\nTags: " + to_text(length(tags))
    end
    to parse_number(text)
        try
            set value to to_number(text)
            give back {ok: yes, value: value, message: ""}
        catch error
            give back {ok: no, value: 0, message: "Not a number: " + text}
        end
    end
    to parse_positive_id(text)
        set parsed to parse_number(text)
        if parsed.ok is no then
            give back {ok: no, value: 0, message: "Task id must be a number."}
        end
        set value to parsed.value
        if value < 1 then
            give back {ok: no, value: 0, message: "Task id must be positive."}
        end
        if floor(value) is not value then
            give back {ok: no, value: 0, message: "Task id must be a whole number."}
        end
        give back {ok: yes, value: value, message: ""}
    end
    to parse_deadline(text)
        set clean to trim(text)
        if clean is "" or lowercase(clean) is "none" then
            give back {ok: yes, value: nothing, message: ""}
        end
        try
            set date to time.parse(clean)
            set seconds to time.unix(date)
            give back {ok: yes, value: seconds, message: ""}
        catch error
            give back {ok: no, value: nothing, message: "Cannot read deadline '" + text + "': use YYYY-MM-DD."}
        end
    end
    to parse_add_args(arguments)
        set words to []
        set tags to []
        set deadline to nothing
        set index to 0
        while index < length(arguments)
            set token to arguments[index]
            if token is "--tag" or token is "-t" then
                set index to index + 1
                if index >= length(arguments) then
                    give back {ok: no, title: "", tags: [], deadline: nothing, message: "--tag needs a value."}
                end
                set tags to normalize_tags(chain(tags, [arguments[index]]))
            else if starts_with(token, "--tag=") then
                set raw_tag to text.slice(token, 6, length(token) - 6)
                set tags to normalize_tags(chain(tags, [raw_tag]))
            else if token is "--due" or token is "-d" then
                set index to index + 1
                if index >= length(arguments) then
                    give back {ok: no, title: "", tags: [], deadline: nothing, message: "--due needs a date."}
                end
                set parsed to parse_deadline(arguments[index])
                if parsed.ok is no then
                    give back {ok: no, title: "", tags: [], deadline: nothing, message: parsed.message}
                end
                set deadline to parsed.value
            else if starts_with(token, "--due=") then
                set raw_due to text.slice(token, 6, length(token) - 6)
                set parsed to parse_deadline(raw_due)
                if parsed.ok is no then
                    give back {ok: no, title: "", tags: [], deadline: nothing, message: parsed.message}
                end
                set deadline to parsed.value
            else if starts_with(token, "-") and token is not "-" then
                give back {ok: no, title: "", tags: [], deadline: nothing, message: "Unknown option: " + token}
            else
                set words to push(words, token)
            end
            set index to index + 1
        end
        set title to trim(join(words, " "))
        if title is "" then
            give back {ok: no, title: "", tags: [], deadline: nothing, message: "A task title is required."}
        end
        give back {ok: yes, title: title, tags: tags, deadline: deadline, message: ""}
    end
    to parse_list_args(arguments)
        set status to "pending"
        set tag to nothing
        set overdue to no
        set due_before to nothing
        set index to 0
        while index < length(arguments)
            set token to arguments[index]
            if token is "--all" or token is "-a" then
                set status to "all"
            else if token is "--done" then
                set status to "done"
            else if token is "--pending" then
                set status to "pending"
            else if token is "--overdue" then
                set overdue to yes
            else if token is "--tag" or token is "-t" then
                set index to index + 1
                if index >= length(arguments) then
                    give back {ok: no, status: "pending", tag: nothing, overdue: no, due_before: nothing, message: "--tag needs a value."}
                end
                set tag to arguments[index]
            else if starts_with(token, "--tag=") then
                set tag to text.slice(token, 6, length(token) - 6)
            else if token is "--due" or token is "-d" then
                set index to index + 1
                if index >= length(arguments) then
                    give back {ok: no, status: "pending", tag: nothing, overdue: no, due_before: nothing, message: "--due needs a date."}
                end
                set parsed to parse_deadline(arguments[index])
                if parsed.ok is no then
                    give back {ok: no, status: "pending", tag: nothing, overdue: no, due_before: nothing, message: parsed.message}
                end
                if parsed.value is nothing then
                    give back {ok: no, status: "pending", tag: nothing, overdue: no, due_before: nothing, message: "--due needs a date, not 'none'."}
                end
                set due_before to parsed.value + DAY_SECONDS
            else if starts_with(token, "--due=") then
                set raw_due to text.slice(token, 6, length(token) - 6)
                set parsed to parse_deadline(raw_due)
                if parsed.ok is no then
                    give back {ok: no, status: "pending", tag: nothing, overdue: no, due_before: nothing, message: parsed.message}
                end
                if parsed.value is nothing then
                    give back {ok: no, status: "pending", tag: nothing, overdue: no, due_before: nothing, message: "--due needs a date, not 'none'."}
                end
                set due_before to parsed.value + DAY_SECONDS
            else
                give back {ok: no, status: "pending", tag: nothing, overdue: no, due_before: nothing, message: "Unknown option: " + token}
            end
            set index to index + 1
        end
        give back {ok: yes, status: status, tag: tag, overdue: overdue, due_before: due_before, message: ""}
    end
    to usage()
        give back "todo_cli - a small task manager with tags and deadlines\n\nUsage:\n  rb run src/todo_cli.rb [--file STORE] <command> [options]\n\nCommands:\n  add <title...> [--tag TAG]... [--due DATE]   Add a task\n  list [options]                                List tasks\n  show <id>                                     Show one task\n  done <id>                                     Mark a task done\n  undo <id>                                     Mark a task pending\n  edit <id> <title...>                          Rename a task\n  tag <id> <tag...>                             Add tags\n  untag <id> <tag>                              Remove a tag\n  due <id> <date|none>                          Set or clear a deadline\n  remove <id>                                   Delete a task\n  clear                                         Delete completed tasks\n  tags                                          List all tags\n  stats                                         Show counts\n  help                                          Show this help\n\nList options:\n  --all | --pending | --done   Choose a status (default: pending)\n  --tag TAG                    Only tasks carrying TAG\n  --overdue                    Only overdue tasks\n  --due DATE                   Tasks due on or before DATE\n\nDates are written YYYY-MM-DD. The default store is .todo_cli.json."
    end
    to command_error(store, message)
        give back {ok: no, store: store, output: "", changed: no, message: message}
    end
    to command_success(store, output, changed)
        give back {ok: yes, store: store, output: output, changed: changed, message: ""}
    end
    to dispatch(store, arguments, now)
        if length(arguments) is 0 then
            set tasks to query_tasks(store, "pending", nothing, no, nothing, now)
            give back command_success(store, format_tasks(tasks, now), no)
        end
        set command to lowercase(arguments[0])
        set rest to skip(arguments, 1)
        if command is "help" or command is "--help" or command is "-h" then
            give back command_success(store, usage(), no)
        end
        if command is "add" or command is "new" then
            set parsed to parse_add_args(rest)
            if parsed.ok is no then
                give back command_error(store, parsed.message)
            end
            set updated to add_task(store, parsed.title, parsed.tags, parsed.deadline, now)
            set task to find_task(updated, updated.next_id - 1)
            give back command_success(updated, "Added #" + to_text(task.id) + ": " + task.title, yes)
        end
        if command is "list" or command is "ls" then
            set parsed to parse_list_args(rest)
            if parsed.ok is no then
                give back command_error(store, parsed.message)
            end
            set tasks to query_tasks(store, parsed.status, parsed.tag, parsed.overdue, parsed.due_before, now)
            give back command_success(store, format_tasks(tasks, now), no)
        end
        if command is "show" then
            if length(rest) is 0 then
                give back command_error(store, "show needs a task id.")
            end
            set parsed_id to parse_positive_id(rest[0])
            if parsed_id.ok is no then
                give back command_error(store, parsed_id.message)
            end
            set task to find_task(store, parsed_id.value)
            if task is nothing then
                give back command_error(store, "No task with id " + to_text(parsed_id.value) + ".")
            end
            give back command_success(store, format_task(task, now), no)
        end
        if command is "done" or command is "complete" then
            if length(rest) is 0 then
                give back command_error(store, "done needs a task id.")
            end
            set parsed_id to parse_positive_id(rest[0])
            if parsed_id.ok is no then
                give back command_error(store, parsed_id.message)
            end
            set task to find_task(store, parsed_id.value)
            if task is nothing then
                give back command_error(store, "No task with id " + to_text(parsed_id.value) + ".")
            end
            if task.done is yes then
                give back command_success(store, "Task #" + to_text(task.id) + " is already done.", no)
            end
            set updated to complete_task(store, task.id, now)
            give back command_success(updated, "Completed #" + to_text(task.id) + ": " + task.title, yes)
        end
        if command is "undo" or command is "uncomplete" then
            if length(rest) is 0 then
                give back command_error(store, "undo needs a task id.")
            end
            set parsed_id to parse_positive_id(rest[0])
            if parsed_id.ok is no then
                give back command_error(store, parsed_id.message)
            end
            set task to find_task(store, parsed_id.value)
            if task is nothing then
                give back command_error(store, "No task with id " + to_text(parsed_id.value) + ".")
            end
            set updated to reopen_task(store, task.id)
            give back command_success(updated, "Reopened #" + to_text(task.id) + ": " + task.title, yes)
        end
        if command is "edit" or command is "rename" then
            if length(rest) < 2 then
                give back command_error(store, "edit needs a task id and a new title.")
            end
            set parsed_id to parse_positive_id(rest[0])
            if parsed_id.ok is no then
                give back command_error(store, parsed_id.message)
            end
            set task to find_task(store, parsed_id.value)
            if task is nothing then
                give back command_error(store, "No task with id " + to_text(parsed_id.value) + ".")
            end
            set title to trim(join(skip(rest, 1), " "))
            if title is "" then
                give back command_error(store, "A new title is required.")
            end
            set updated to rename_task(store, task.id, title)
            give back command_success(updated, "Renamed #" + to_text(task.id) + ": " + title, yes)
        end
        if command is "tag" then
            if length(rest) < 2 then
                give back command_error(store, "tag needs a task id and at least one tag.")
            end
            set parsed_id to parse_positive_id(rest[0])
            if parsed_id.ok is no then
                give back command_error(store, parsed_id.message)
            end
            set task to find_task(store, parsed_id.value)
            if task is nothing then
                give back command_error(store, "No task with id " + to_text(parsed_id.value) + ".")
            end
            set tags to normalize_tags(skip(rest, 1))
            if length(tags) is 0 then
                give back command_error(store, "At least one non-empty tag is required.")
            end
            set updated to add_task_tags(store, task.id, tags)
            give back command_success(updated, "Tagged #" + to_text(task.id) + ": " + join(tags, ","), yes)
        end
        if command is "untag" then
            if length(rest) < 2 then
                give back command_error(store, "untag needs a task id and a tag.")
            end
            set parsed_id to parse_positive_id(rest[0])
            if parsed_id.ok is no then
                give back command_error(store, parsed_id.message)
            end
            set task to find_task(store, parsed_id.value)
            if task is nothing then
                give back command_error(store, "No task with id " + to_text(parsed_id.value) + ".")
            end
            set updated to remove_task_tag(store, task.id, rest[1])
            give back command_success(updated, "Removed tag '" + lowercase(trim(rest[1])) + "' from #" + to_text(task.id) + ".", yes)
        end
        if command is "due" or command is "deadline" then
            if length(rest) < 2 then
                give back command_error(store, "due needs a task id and a date or 'none'.")
            end
            set parsed_id to parse_positive_id(rest[0])
            if parsed_id.ok is no then
                give back command_error(store, parsed_id.message)
            end
            set task to find_task(store, parsed_id.value)
            if task is nothing then
                give back command_error(store, "No task with id " + to_text(parsed_id.value) + ".")
            end
            set parsed_due to parse_deadline(rest[1])
            if parsed_due.ok is no then
                give back command_error(store, parsed_due.message)
            end
            set updated to set_task_deadline(store, task.id, parsed_due.value)
            if parsed_due.value is nothing then
                give back command_success(updated, "Cleared deadline for #" + to_text(task.id) + ".", yes)
            end
            give back command_success(updated, "Set deadline for #" + to_text(task.id) + ": " + time.format(parsed_due.value, "%Y-%m-%d"), yes)
        end
        if command is "remove" or command is "delete" or command is "rm" then
            if length(rest) is 0 then
                give back command_error(store, "remove needs a task id.")
            end
            set parsed_id to parse_positive_id(rest[0])
            if parsed_id.ok is no then
                give back command_error(store, parsed_id.message)
            end
            set task to find_task(store, parsed_id.value)
            if task is nothing then
                give back command_error(store, "No task with id " + to_text(parsed_id.value) + ".")
            end
            set updated to remove_task(store, task.id)
            give back command_success(updated, "Removed #" + to_text(task.id) + ": " + task.title, yes)
        end
        if command is "clear" then
            set before to length(store.tasks)
            set updated to clear_completed(store)
            set removed to before - length(updated.tasks)
            give back command_success(updated, "Removed " + to_text(removed) + " completed task(s).", yes)
        end
        if command is "tags" then
            set tags to all_tags(store)
            if length(tags) is 0 then
                give back command_success(store, "No tags.", no)
            end
            give back command_success(store, join(tags, "\n"), no)
        end
        if command is "stats" then
            give back command_success(store, format_stats(store, now), no)
        end
        give back command_error(store, "Unknown command '" + command + "'. Try 'help'.")
    end
    to run_command(store_path, arguments, now)
        set loaded to load_store(store_path)
        if loaded.ok is no then
            give back {ok: no, store: empty_store(), output: "", changed: no, message: loaded.message}
        end
        set result to dispatch(loaded.store, arguments, now)
        if result.ok is yes and result.changed is yes then
            set saved to save_store(store_path, result.store)
            if saved.ok is no then
                give back {ok: no, store: result.store, output: result.output, changed: yes, message: saved.message}
            end
        end
        give back result
    end
    to main(arguments)
        set store_path to default_store_path()
        set args to arguments
        if length(args) >= 2 then
            if args[0] is "--file" or args[0] is "-f" then
                set store_path to args[1]
                set args to skip(args, 2)
            end
        end
        set result to run_command(store_path, args, time.now().seconds)
        if result.ok is yes then
            if result.output is not "" then
                say result.output
            end
        else
            console.error("Error: " + result.message)
        end
    end
    export all
end
TodoCli.main(sys.argv())
