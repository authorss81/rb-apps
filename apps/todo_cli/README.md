# todo_cli

A small, readable task manager for the terminal. Tasks are stored as JSON, can be
tagged, and may have deadlines. Slice 3 hardens crash-safe persistence with a
guarded rotating backup, a lock wait with configurable timeout and poll
interval, backup/restore/check commands, corrupt-store recovery, search/sort/limit,
JSON output, strict version and numeric validation, end-of-options parsing,
idempotent no-op handling for repeated mutations, dry-run validation, store
import/merge, bulk tag renaming, and task duplication.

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
| `duplicate <id>` / `clone <id>` | Clone a task as a new pending task. |
| `list [options]` | List tasks. Defaults to pending tasks. |
| `search <text>` | Search every title and tag, case-insensitively. |
| `show <id>` | Show one task. |
| `done <id>` | Mark a task complete. |
| `undo <id>` | Reopen a completed task. |
| `edit <id> <title...>` | Rename a task. |
| `tag <id> <tag...>` | Add one or more tags. |
| `untag <id> <tag>` | Remove a tag. |
| `retag <old> <new>` | Rename a tag on every task that carries it. |
| `due <id> <date\|none>` | Set or clear a deadline. |
| `remove <id>` | Delete a task. |
| `clear` | Delete all completed tasks. |
| `tags` | List all tags in use. |
| `stats` | Show total, pending, done, overdue, and tag counts. |
| `import FILE [--replace]` | Merge tasks from a JSON store, or replace the current store. |
| `export [FILE]` | Print the store as JSON, or write it to `FILE`. |
| `backup [FILE]` | Copy the store to `FILE`, or to `<store>.bak` by default. |
| `restore [FILE]` | Replace the store from `FILE`, or from `<store>.bak` by default. |
| `check` / `doctor` | Validate the store and report whether a usable backup exists. |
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
  `tags`, `export`, `backup`, `restore`, `check`, and `version`.
- `--quiet` / `-q` suppresses normal output.
- `--dry-run` validates and runs a mutation against an in-memory store without
  saving it, so scripts can preview changes safely. It also refuses
  `export FILE`; use plain `export` to preview JSON without writing a file.
  `backup FILE` and `restore` support dry-run previews without writing.
- `--no-lock` skips the cooperative lock for an intentional read-only or
  recovery operation.
- `--lock-timeout SECONDS` waits up to `SECONDS` (capped at 5) for a busy store
  lock; the default is 0, which fails immediately.
- `--lock-poll SECONDS` sets the delay between lock attempts while waiting.
- `--backup` re-enables backup rotation (the default).
- `--no-backup` keeps the existing `<store>.bak` unchanged when saving.
- `--` ends option parsing, so titles, tags, and searches may begin with `-`.
  For example: `add -- --looks-like-a-flag`, `edit 1 -- -new title`, or
  `search -- -needle`.

Repeated mutations are idempotent: marking an already-pending task as undone,
adding tags a task already has, or removing a tag it does not have reports the
no-op without rewriting the store.

Dates use `YYYY-MM-DD`. Datetimes such as `2026-12-10 09:30:00` are also accepted.
A deadline is overdue once its day has passed; tasks due within the next 24 hours
are marked `due soon`.

`import FILE` validates the source store, appends its tasks, and assigns fresh
IDs when they would collide with existing tasks while preserving titles, tags,
deadlines, completion state, and timestamps. `import --replace FILE` swaps the
whole store. A corrupt or missing import source is reported without being
quarantined or modifying the current store. Combine `import` with `--dry-run`
to preview the merge before writing it.

Successful saves rotate the previous valid store into `<store>.bak` before the
new store is moved into place. If the current store is corrupt, rotation is
skipped so an older known-good backup is never replaced by damaged data.
`backup [FILE]` makes an explicit copy, `restore [FILE]` replaces the store and
keeps the source backup intact, and `check` reports whether the main store and
backup are readable. Restore always validates its source before changing the
current store.

Store and import paths must be regular files. Directories and known special
trees such as `/dev`, `/proc`, and `/sys` are rejected before reading so devices
like `/dev/zero` cannot hang the CLI or exhaust memory. Redblue has no `stat`
or file-type call, so an arbitrary FIFO outside those trees cannot be detected
and should not be passed as a store or import path.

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
are reassigned. A missing or empty store is treated as an empty task list, and a
leading UTF-8 byte order mark is tolerated. A store whose `tasks` field is
present but is not a list is treated as corrupt.
Stores declaring a version newer than 1 are rejected and left untouched instead
of being silently downgraded. Stored titles and tags are sanitized for terminal
control, C1, and bidi characters before they are printed, while ordinary
multibyte Unicode text is preserved.

Writes go to a unique temporary sibling file and are moved into place with an
atomic rename, so an interrupted command leaves the previous store intact and
concurrent writers never share the same temporary path. Before the new store is
written, the previous valid store is copied to `<store>.bak` through another
unique temporary sibling. Each command takes a cooperative lock at
`<store>.lock` while it reads, modifies, and saves the store; stale locks from
dead processes and corrupt lock files are reclaimed, and `--lock-timeout` /
`--lock-poll` control how long a command waits for a live owner.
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
lets tests import the module from the project root. Slice 3 regression tests live
in `tests/todo_cli_slice3_test.rbl`.
