# todo_cli findings ledger

This file records todo_cli-specific `[BLOCKED_BY_CORE]` items. The shared
`docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md` remains the cross-app index and is not
edited by the todo_cli slice.

| ID | Status | Target | Summary |
|---|---|---|---|
| TODO-001 | [BLOCKED_BY_CORE] | todo_cli / stdlib files | No `fsync`, `fdatasync`, or explicit file-flush API exists. Store writes use a temporary sibling followed by an atomic rename, so an interrupted command leaves the previous store intact, but the rename cannot be forced to stable storage before success; power-loss durability depends on the operating system writeback policy. |
| TODO-002 | [BLOCKED_BY_CORE] | todo_cli / core concurrency | No file-locking, atomic exclusive-create, thread, async, timer, select, or poll API exists. todo_cli uses a cooperative lock file and reclaims locks whose owner PID is no longer alive (or whose unknown-owner epoch is older than the stale timeout), but two processes can still race between the stale check and the rename. |
| TODO-003 | [BLOCKED_BY_CORE] | todo_cli / CLI exit status | Redblue exposes no process-exit or status-code API. The CLI validates flags, IDs, dates, sort fields, and limits and prints descriptive `Error: ...` diagnostics, but a failed run still exits 0, so scripts must inspect stderr or call `run_command` and check `ok`. |
| TODO-004 | [BLOCKED_BY_CORE] | todo_cli / stdlib files | No `lstat`, `readlink`, `realpath`, inode, or hardlink-identity API is exposed, so todo_cli cannot detect that the store path and lock path name the same file through a symlink or hardlink. Lexical aliases are not a concern for the default `<store>.lock` suffix, but canonical file identity remains unavailable. |
| TODO-005 | [BLOCKED_BY_CORE] | todo_cli / stdlib files | No `stat` or modification-time API exists. Lock staleness therefore uses the recorded epoch and PID liveness instead of lock-file mtime, and a machine without a readable `/proc` cannot distinguish a live unknown owner from a dead one until the stale timeout expires. |
| TODO-006 | [BLOCKED_BY_CORE] | todo_cli / stdlib files | No `stat`, file-type, `lstat`, or bounded-read API exists. The CLI rejects directories and known special trees (`/dev`, `/proc`, `/sys`) before reading a store or import source, so `/dev/zero` and similar devices cannot exhaust memory. An arbitrary FIFO outside those trees is still indistinguishable from a regular file and `files.read` blocks until a writer appears; there is also no way to cap the size of a regular file before it is read. |

Slice 2 hardening did not require new core features: atomic temp-file renames,
fail-closed unique temporary siblings and quarantine names, checksum-free JSON
schema validation, unsupported store-version refusal, UTF-8 BOM tolerance,
corrupt-store quarantine, cooperative locking, search, stable sorting, limits,
JSON output, escaped file exports, end-of-options parsing, linear-time
Unicode-preserving control-character sanitization, safe task-id wraparound,
idempotent no-op mutations, in-memory `--dry-run` validation (including refusal
to write `export FILE`), collision-free store imports with `--replace`, bulk tag
renaming, task duplication, special-device path rejection, and long-value
edge-case tests are all implemented with existing Redblue text, record, JSON,
time, regular-expression, and file APIs.

Slice 3 hardening adds guarded backup rotation (`<store>.bak`), prevented from
overwriting a known-good backup with a corrupt main, configurable cooperative
lock waiting (`--lock-timeout` / `--lock-poll`), explicit `backup`, `restore`,
and `check`/`doctor` commands, lexical store/lock/backup alias rejection, and
new edge-case tests in `tests/todo_cli_slice3_test.rbl`. These features use the
existing text, list, record, JSON, path, time, file, and process-probing APIs
and require no new core functionality.

The existing limits still apply: TODO-001 means the backup copy and the new
store are renamed into place without a forced `fsync`; TODO-002 means a
cooperative lock wait still cannot close the race between a stale-owner check
and the final rename; TODO-003 means failed commands still exit 0; and TODO-004
through TODO-006 mean canonical file identity, lock mtimes, bounded reads, and
special-file detection remain unavailable beyond the existing lexical and
well-known-path safeguards.
