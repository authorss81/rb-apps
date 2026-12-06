# todo_cli

A small, readable task manager for the terminal. Tasks are stored as JSON, can be
tagged, and may have deadlines. Slice 2 adds crash-safe persistence, a cooperative
single-writer lock, corrupt-store recovery, search/sort/limit, and JSON output.

## Run

From `apps/todo_cli`:

```sh
rb run src/todo_cli.rb add "Buy milk" --tag home --due 2026-12-10
rb run src/todo_cli.rb list
rb run src/todo_cli.rb done 1
rb run src/todo_cli.rb list --all
```

The default store is `.todo_cli.json` in the current directory. Use `--file` or
`-f` before or after the command to choose another file:

```sh
rb run src/todo_cli.rb --file /tmp/tasks.json add "Write report" --tag work
rb run src/todo_cli.rb add "Write report" --file /tmp/tasks.json
```

## Commands

| Command | Description |
| --- | --- |
| `add <title...> [--tag TAG]... [--due DATE]` | Add a task. |
| `list [options]` | List tasks. Defaults to pending tasks. |
| `search <text>` | Search every title and tag, case-insensitively. |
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
| `export [FILE]` | Print the store as JSON, or write it to `FILE`. |
| `version` | Show the version. |
| `help` | Show usage. |

List options:

- `--all`, `--pending`, `--done` choose a status.
- `--tag TAG` filters by tag.
- `--search TEXT` / `-s TEXT` filters by title or tag text.
- `--overdue` shows only overdue tasks.
- `--due DATE` shows tasks due on or before `DATE`.
- `--sort FIELD` sorts by `id`, `title`, `created`, `due`, or `status`.
- `--reverse` / `--desc` reverses the sort.
- `--limit N` / `-n N` keeps at most `N` tasks after filtering.

Global options:

- `--file STORE` / `-f STORE` selects the store file.
- `--json` prints machine-readable output for `list`, `search`, `show`, `stats`,
  `tags`, `export`, and `version`.
- `--quiet` / `-q` suppresses normal output.
- `--no-lock` skips the cooperative lock for an intentional read-only or
  recovery operation.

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
store is loaded; out-of-range timestamps are discarded, and duplicate task IDs
are reassigned. A missing or empty store is treated as an empty task list. A
store whose `tasks` field is present but is not a list is treated as corrupt.
Stored titles and tags are sanitized for terminal control, C1, and bidi
characters before they are printed.

Writes go to a temporary sibling file and are moved into place with an atomic
rename, so an interrupted command leaves the previous store intact. Each command
takes a cooperative lock at `<store>.lock` while it reads, modifies, and saves
the store; stale locks from dead processes and corrupt lock files are reclaimed.
A corrupt store is moved to `<store>.corrupt.<timestamp>` and reported as a
warning instead of being overwritten. Read failures such as permission errors or
a directory path are reported without renaming the path. Because Redblue exposes
no `fsync`, `flock`, or process-exit API, these guarantees are documented in
`docs/ledger/todo_cli.md`.

## Tests

Run the deterministic test suite from this directory:

```sh
rb test
```

The implementation lives in `src/todo_cli.rb`. The `modules/TodoCli.rb` symlink
lets tests import the module from the project root.
