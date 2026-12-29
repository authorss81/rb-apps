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

The default database is `~/.zoxide.db` (falling back to `/run/user/<uid>/.zoxide.db`
when `HOME` is unavailable or fails verification). Pass `--db` to choose another
location inside the verified per-user `HOME` or `/run/user/<uid>` state
directory; shared, system, symlinked, non-regular, and metadata-unverified
paths are rejected. `HOME` is trusted only after directory metadata proves it is
a real non-symlink directory owned by the current UID that group/other cannot
write; a lexical path or environment value alone is never sufficient.

The entry point exits `0` on success, `2` for option/usage errors, and `1` for
other failures, using `sys.exit` with the validated code from `main`.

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
| `--db FILE` | Database path (default `~/.zoxide.db`, `/run/user/<uid>/.zoxide.db` fallback) under the verified per-user state root. |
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

`zi` reads one key or query line at a time. A blank line (or `enter`) accepts
the current match; EOF on a closed stdin cancels. Named control keys are
case-insensitive; single-letter navigation keys are lowercase only so uppercase
`J`, `K`, and `G` remain usable in filter queries.

| Input | Action |
| --- | --- |
| `enter`, `return`, `accept`, `tab`, blank line | Accept the current match. |
| `down`, `j`, `ctrl-n` | Move down. |
| `up`, `k`, `ctrl-p` | Move up. |
| `home`, `g` | First match. |
| `end` | Last match. |
| `backspace`, `ctrl-h` | Delete the last query character. |
| `ctrl-u`, `clear` | Clear the query. |
| `esc`, `escape`, `cancel`, `ctrl-c`, `abort` | Cancel. |
| any other text (including `q` and uppercase `J`/`K`/`G`) | Append to the query. |

Picker queries, keys, key lists, line-mode inputs, and aggregate line-mode
bytes are capped. Terminal control/C1 characters are rejected in input and
escaped in output.

## Database and recovery

Native databases are authenticated with keyed HMAC-SHA-256 and start with
`app-zoxide-db 1 <64-hex-hmac>` followed by a single JSON payload line. The
per-user key lives at `~/.zoxide.key` (or `/run/user/<uid>/.zoxide.key` when
`HOME` is unavailable) and must be a regular non-symlink file outside shared
temporary directories. Key creation and incomplete-key recovery are serialized
with an exclusive key lock; an incomplete key is detached to a unique
tombstone, inspected, and either restored/adopted when valid or replaced only
when still incomplete. Database, lock, quarantine, backup, and key paths reject
directories, symlinks, devices, sensitive `/proc`/`/sys`/system targets,
control characters, shared roots (`/tmp`, `/var/tmp`, `/dev/shm`, `/srv`,
`/opt`, `/mnt`, `/media`, etc.), other users' home directories, and overlong
or non-regular files. Metadata is mandatory and fail-closed: existing keys,
locks, claims, tombstones, temporary files, backups, quarantine files, exports,
and the database must present real regular-file metadata proving current-UID
ownership and owner-only (`0600`) permissions, and their immediate enclosing
directory must present non-symlink directory metadata proving current-UID
ownership with no group/other write bits. Missing or partial `mode`/`uid`
metadata fails closed everywhere; lexical paths, environment `HOME`, or
metadata-less `path.lstat` records are never trusted to authorize state access.
Production
leaves the internal OS-provider seam unset so decisions use real `path.lstat`
and `/proc` metadata; because the Redblue v0.58.2 runtime exposes no `mode` or
`uid` on `path.lstat`, these metadata-gated operations fail closed there until
the runtime exposes metadata. Tests opt into the explicit provider contract
(`zx_test_os_provider_set`/`zx_test_os_provider_default`) to supply
deterministic synthetic metadata, UID, process liveness/start time, clock, and
umask for isolated fixture paths. No `/proc/self/mem` permission-trust
workaround or metadata-less trust path is used.
Stored paths must be absolute and lexically normalized; relative or traversal
paths are rejected from legacy migration, imports, and keyed payloads.

Strict format versioning is enforced: unsupported versions, bad/missing HMACs,
header-stripped JSON, and tampered payloads are rejected as corrupt. Plain-text
legacy zoxide files (`path|rank|timestamp`) are accepted only for explicit
migration and are backed up as `.bak`. Writes go to a unique `.tmp.<token>`
file and are renamed into place; the previous valid file is copied to `.bak`
first. Export is bounded before writing.

On open:

- A valid legacy zoxide database is migrated under the lock and the original is
  kept as `.bak`.
- A corrupt database is moved to `.corrupt.<token>`.
- A valid `.bak` is restored under the lock; otherwise unverified payloads are
  never salvaged and an empty database is rebuilt, with a locked recheck so a
  concurrent valid save is not overwritten.

Concurrent updates use an exclusive-create lock file plus a read-merge-write
cycle. Lock payloads carry `pid`, `token`, process `started` time, and a
`created` timestamp for diagnostics. Staleness depends only on owner liveness
and PID start-time identity: a live process with a matching PID and start time
is never reclaimed because of wall-clock age or lease expiry, a live PID whose
start time differs is stale due to PID reuse, and a dead owner or an
incomplete/truncated lock payload is reclaimable. Stale-lock claims, steals,
releases, and incomplete-key cleanup anchor the opened inode through
`/proc/self/fd`, verify its private metadata and raw bytes, compare-remove via
uniquely bounded tombstones, and restore a detached fresh replacement lock
instead of deleting it. The merge keeps on-disk paths that the writer did not
know about and, when a base snapshot is supplied, adds rank deltas so
concurrent visits to the same path accumulate.

Safety limits bound database/export bytes, entry counts, query bytes, exclusion
patterns, shared aggregate regex/glob compile and match work, picker input and
worst-case copy/match/sort/normalization work, legacy line length, and terminal
output. Exclusion regex compilation draws from one shared aggregate budget
across all patterns; picker construction caps supplied entries at the entry
limit and charges copy/match/sort work before doing it. See
`docs/ledger/app-zoxide.md` and `docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md` for core
API limitations (file mode/owner metadata, `openat`/`O_NOFOLLOW`/`fstat`,
`fsync`, symlink creation fixtures, and process spawning).

## Tests

Run from this directory:

```sh
rb test
```

The suite drives an explicit in-process provider fixture with isolated paths
under `tests/`, synthetic `0600` file/`0700` directory metadata, a fixed UID,
mocked PID liveness/start time, a deterministic clock, and a mock umask, so it
does not depend on ambient host permissions, umask, or `/proc/self/mem`. It
covers frecency, visits, ranking and partial resolution, exclusions, native and
legacy parsing, keyed-HMAC forgery/version/stripped-JSON rejection and strict
byte validation of exported HMAC input bounds, terminal control sanitization,
symlink/directory/sensitive-path rejection, migration, quarantine, backup
recovery, concurrent merges and stale-lock claims with pinned compare-remove
and racing fresh-lock restoration, owner-liveness/PID-start-time staleness
without lease or wall-clock override, key lock contention and incomplete-key
tombstones, relative/traversal path rejection, strict provider-backed metadata
fail-closed behavior, byte, query, aggregate regex, and picker
copy/match/sort budget limits plus the picker entry cap, malformed inputs,
persistent add/remove/import/export, the picker, shell hooks for all three
shells, CLI option parsing, entrypoint wrapping/exit-code mapping and source
wiring, and end-to-end CLI usage.
