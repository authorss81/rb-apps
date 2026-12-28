# app-zoxide

A frecency-ranked directory jumper written in pure Redblue. It ports the core
zoxide model: every visit increases a directory's rank and refreshes its
timestamp, and queries rank matches by frequency divided by age. Partial path
words resolve to the highest-scoring match, `z` jumps to the best match, and
`zi` provides an interactive picker.

## Features

- Persistent, checksummed database with atomic temporary-file renaming.
- Frecency scoring: `rank` while younger than an hour, then `rank / age_hours`.
- Partial, case-insensitive query matching across all path components.
- Deterministic tie-breaking by recency, rank, and path.
- `add`, `query`/`z`, `zi`, `remove`, `import`, `export`, `list`, `doctor`,
  `init`/`hook`, `help`, and `version` commands.
- Glob and regular-expression exclusions from `--exclude` and `--exclude-file`.
- Shell integration for bash, zsh, and fish, including the configured
  exclusions in the generated `add` hook.
- Legacy zoxide `path|rank|timestamp` databases are detected, migrated, and
  preserved in a `.bak` file.
- Corrupt databases are quarantined as `.corrupt.<token>` and rebuilt from a
  valid backup; unverified payloads are never salvaged.
- Concurrent saves merge with the latest on-disk database. When an operation
  carries its base snapshot, rank increments are applied as deltas so
  simultaneous visits to the same directory are not lost on the happy path.

## Layout

- `src/app-zoxide.rb` - CLI entry point.
- `src/modules/app_zoxide_core.rb` - storage, frecency, matching, picker, shell
  hook generation, and CLI implementation.
- `modules -> src/modules` and `tests/modules -> ../src/modules` - import links.
- `tests/app-zoxide_test.rb` - deterministic unit and integration tests.
- `rb.toml` / `redblue.manifest` - project metadata.

## Usage

From `apps/app-zoxide`:

```sh
rb run src/app-zoxide.rb --db ~/.zoxide.db add /work/repo
rb run src/app-zoxide.rb --db ~/.zoxide.db query repo
rb run src/app-zoxide.rb --db ~/.zoxide.db zi repo
rb run src/app-zoxide.rb --db ~/.zoxide.db --keys down,enter zi
rb run src/app-zoxide.rb --db ~/.zoxide.db --exclude '/tmp/*' add "$PWD"
rb run src/app-zoxide.rb --db ~/.zoxide.db list
rb run src/app-zoxide.rb --db ~/.zoxide.db --json doctor
rb run src/app-zoxide.rb --db ~/.zoxide.db export backup.txt
rb run src/app-zoxide.rb --db ~/.zoxide.db import backup.txt
rb run src/app-zoxide.rb init bash
rb run src/app-zoxide.rb init zsh
rb run src/app-zoxide.rb init fish
```

The default database is `~/.zoxide.db` (falling back to `/tmp/.zoxide.db` when
`HOME` is unavailable). Pass `--db` to choose another location.

## Commands

| Command | Description |
| --- | --- |
| `add [DIR]` | Record a visit to `DIR`, defaulting to the current directory. |
| `query [WORDS...]` | Print the best frecency match. |
| `z [WORDS...]` | Alias for `query`. |
| `zi [WORDS...]` | Pick a match interactively. |
| `remove [DIR]` | Remove a directory from the database. |
| `list [WORDS...]` | Print every match, best first. |
| `import FILE` | Merge a legacy zoxide database into the active database. |
| `export FILE` | Write the active database in legacy `path\|rank\|timestamp` form. |
| `doctor` | Report database health and optionally rebuild a normalized copy. |
| `init [SHELL]` / `hook [SHELL]` | Print integration for `bash`, `zsh`, or `fish`. |

## Options

| Option | Description |
| --- | --- |
| `--db FILE` | Database path (default `~/.zoxide.db`, `/tmp/.zoxide.db` fallback). |
| `--now SECONDS` | Inject a clock for deterministic runs and tests. |
| `--exclude PATTERN` | Exclude a glob or regular expression. Repeatable. |
| `--exclude-file FILE` | Read one exclusion pattern per line, ignoring blanks and `#` comments. |
| `--score N` | Rank increment for `add` (default 1). |
| `--keys LIST` | Comma or space separated picker keys for `zi`. |
| `--pick N` | Select the Nth filtered match without reading stdin. |
| `--list`, `-l` | List all matches instead of only the best one. |
| `--json` | Print machine-readable JSON where applicable. |
| `--no-merge` | Replace the database instead of merging on save. |
| `--rebuild` | Rewrite a normalized database during `doctor`. |
| `--shell NAME` | Shell for `init`/`hook`. |
| `--command NAME` | Safe executable used by generated hooks (default `zoxide`). |
| `--help`, `-h` | Print usage. |
| `--version`, `-V` | Print the version. |

When no command is supplied, arguments are treated as a `query`.

## Picker keys

`zi` reads one key or query line at a time. A blank line cancels, matching the
EOF of a closed stdin.

| Input | Action |
| --- | --- |
| `enter`, `return`, `accept`, `tab` | Accept the current match. |
| `down`, `j`, `ctrl-n` | Move down. |
| `up`, `k`, `ctrl-p` | Move up. |
| `home`, `g` | First match. |
| `end` | Last match. |
| `backspace`, `ctrl-h` | Delete the last query character. |
| `ctrl-u`, `clear` | Clear the query. |
| `esc`, `q`, `ctrl-c`, `abort` | Cancel. |
| any other text | Append to the query. |

## Database and recovery

Native databases start with `app-zoxide-db <version> <sha256>` followed by a
single JSON payload line. Writes go to a unique `.tmp.<token>` file and are
renamed into place; the previous valid file is copied to `.bak` first.

On open:

- A valid legacy zoxide database is migrated and the original is kept as `.bak`.
- A corrupt database is moved to `.corrupt.<token>`.
- A valid `.bak` is restored; otherwise unverified payloads are never salvaged and
  an empty database is rebuilt.

Concurrent updates use an exclusive-create lock file plus a read-merge-write
cycle. The merge keeps on-disk paths that the writer did not know about and,
when a base snapshot is supplied, adds rank deltas so concurrent visits to the
same path accumulate. Stale locks are recovered; lock release verifies the owner
token.

## Tests

Run from this directory:

```sh
rb test
```

The suite covers frecency, visits, ranking and partial resolution, exclusions,
native and legacy parsing, checksum tampering, migration, quarantine, backup
recovery, concurrent merges, persistent add/remove/import/export, the picker,
shell hooks for all three shells, CLI option parsing, and end-to-end CLI usage.
