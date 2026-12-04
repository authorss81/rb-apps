# todo_cli

A small, readable task manager for the terminal. Tasks are stored as JSON, can be
tagged, and may have deadlines.

## Run

From `apps/todo_cli`:

```sh
rb run src/todo_cli.rb add "Buy milk" --tag home --due 2026-12-10
rb run src/todo_cli.rb list
rb run src/todo_cli.rb done 1
rb run src/todo_cli.rb list --all
```

The default store is `.todo_cli.json` in the current directory. Use `--file` or
`-f` before the command to choose another file:

```sh
rb run src/todo_cli.rb --file /tmp/tasks.json add "Write report" --tag work
```

## Commands

| Command | Description |
| --- | --- |
| `add <title...> [--tag TAG]... [--due DATE]` | Add a task. |
| `list [options]` | List tasks. Defaults to pending tasks. |
| `show <id>` | Show one task. |
| `done <id>` | Mark a task complete. |
| `undo <id>` | Reopen a completed task. |
| `edit <id> <title...>` | Rename a task. |
| `tag <id> <tag...>` | Add one or more tags. |
| `untag <id> <tag>` | Remove a tag. |
| `due <id> <date\|none>` | Set or clear a deadline. |
| `remove <id>` | Delete a task. |
| `clear` | Delete all completed tasks. |
| `tags` | List all tags in use. |
| `stats` | Show total, pending, done, overdue, and tag counts. |
| `help` | Show usage. |

List options:

- `--all`, `--pending`, `--done` choose a status.
- `--tag TAG` filters by tag.
- `--overdue` shows only overdue tasks.
- `--due DATE` shows tasks due on or before `DATE`.

Dates use `YYYY-MM-DD`. Datetimes such as `2026-12-10 09:30:00` are also accepted.
A deadline is overdue once its day has passed; tasks due within the next 24 hours
are marked `due soon`.

## Store format

The store is a single JSON object:

```json
{
  "version": 1,
  "next_id": 2,
  "tasks": [
    {
      "id": 1,
      "title": "Buy milk",
      "done": false,
      "tags": ["home"],
      "created": 1796401971,
      "deadline": 1796860800,
      "completed": null
    }
  ]
}
```

Timestamps are Unix seconds. Missing or malformed fields are repaired when a
store is loaded; duplicate task IDs are reassigned. A missing or empty store is
treated as an empty task list.

## Tests

Run the deterministic test suite from this directory:

```sh
rb test
```

The implementation lives in `src/todo_cli.rb`. The `modules/TodoCli.rb` symlink
lets tests import the module from the project root.
