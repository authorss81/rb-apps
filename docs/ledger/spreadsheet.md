# spreadsheet findings ledger

This file records spreadsheet-specific `[BLOCKED_BY_CORE]` items. The shared
`docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md` remains the cross-app index and is not
edited by the spreadsheet slice.

| ID | Status | Target | Summary |
|---|---|---|---|
| SS-001 | [BLOCKED_BY_CORE] | spreadsheet / stdlib files | No `fsync`, `fdatasync`, or explicit flush API exists. Workbook saves and CSV exports write a unique temporary sibling and rename it into place, so an interrupted process leaves the previous file intact, but the rename cannot be forced to stable storage before success; power-loss durability depends on the operating system writeback policy. |
| SS-002 | [BLOCKED_BY_CORE] | spreadsheet / core concurrency | No file-locking, advisory-lock, or atomic exclusive-create API exists. `save_workbook_locked` uses a cooperative `<file>.lock` containing the PID, session, and epoch, and reclaims locks whose owner is dead or whose unknown-owner epoch is older than `LOCK_STALE_SECONDS`; two processes can still race between the stale check and the atomic rename. |
| SS-003 | [BLOCKED_BY_CORE] | spreadsheet / CLI exit status | Redblue exposes no process-exit or status-code API. `main` validates flags, assignments, paths, and persistence conflicts and prints descriptive `Error: ...` diagnostics, but a failed run still exits 0, so scripts must inspect stderr or call the returned result helpers. |
| SS-004 | [BLOCKED_BY_CORE] | spreadsheet / stdlib files | No `lstat`, `readlink`, `realpath`, inode, or hardlink-identity API is exposed. The CLI rejects lexical aliases across input, save, and export paths by normalized path comparison, but a symlink or hardlink that names the same file is still undetectable. |
| SS-005 | [BLOCKED_BY_CORE] | spreadsheet / stdlib files | No `stat`, file-type, or modification-time API exists. Workbook and CSV reads reject directories and known special trees (`/dev`, `/proc`, `/sys`) and cap payloads after reading, but an arbitrary FIFO outside those trees is indistinguishable from a regular file and `files.read` blocks until a writer appears. Lock staleness uses the recorded epoch and PID liveness instead of lock mtime. |
| SS-006 | [BLOCKED_BY_CORE] | spreadsheet / stdlib files | No directory-creation API exists (`files.mkdir` / `files.mkdir_all`). Workbook saves, CSV exports, backups, quarantines, and lock files require their parent directory to exist; the CLI reports a descriptive `Error: ...` instead of creating nested folders. Tests use existing directories when exercising unreadable lock paths. |
| SS-007 | [BLOCKED_BY_CORE] | spreadsheet / core stdin | Redblue exposes line-oriented `input()` but no raw or single-key terminal event API, so the TUI is a line-oriented command loop that waits for Enter rather than reacting to individual keypresses or rendering live on every keystroke. |

Slice 3 hardening did not require new core features. The delivery fixed
definition-order forward references, restored CSV imports to a usable default
grid while preserving tight workbook dimensions, made unreadable/directory lock
paths fail closed, rejected conflicting CLI persistence paths by normalized
alias, stripped a UTF-8 BOM on CSV import, clamped TUI `goto` to sheet bounds,
rejected negative move counts, converted overflowing numeric literals to
`#NUM!` instead of crashing, and added deterministic edge-case tests for CSV
size limits, cell and formula length caps, version classification, and
lock release after a failed save.

Slice 4 hardening also did not require new core features. It bounded
recalculation and export work with `MAX_GRAPH_WORK` and `MAX_EXPORT_CELLS`,
made arithmetic overflow and domain errors return `#NUM!`/`#DIV/0!`, rejected
bare-range scalar results with `#VALUE!`, capped reference letter/digit length,
neutralized LF-prefixed CSV text, treated oversized or ancient-epoch locks as
stale while still honoring live owners, and moved the former `.rbl` slice test
to `.rb` so `rb test` discovers it.

Slice 3 follow-up hardening also did not require new core features. It validates
the `sha256:` integrity field shape before use, exposes the loaded integrity on
load and recovery results, adds optimistic concurrency through
`save_workbook_checked`, `save_workbook_locked({expected_integrity: ...})`, and
`--expect-integrity`, makes lock release verify the session token so a process
cannot delete a replacement owner's lock, adds `--verify` summaries and strict
`--width`/`--height` validation, supports `--` end-of-options parsing, adds TUI
`load`/`recover`/`save` commands, and neutralizes CSV formula text with leading
whitespace. The existing `SS-001`..`SS-007` core blockers remain unchanged.

Slice 4 follow-up hardening also did not require new core features. It made
integrity reads recompute and verify the workbook hash before an optimistic
save, so stale-hash content tampering becomes a conflict rather than a
successful overwrite; made lock release fail closed for unreadable payloads and
locks without a valid owner pid or required session token; rejected malformed
or blank expected-integrity values before acquiring/writing; bounded CLI
`--width`/`--height` to the maximum sheet dimensions; reported backup failures
when a missing primary cannot be restored; and added `ROUNDUP`, `ROUNDDOWN`,
`MEDIAN`, `ISNUMBER`, `ISTEXT`, and `ISERROR` with overflow/domain-safe
edge-case tests. The existing `SS-001`..`SS-007` core blockers remain
unchanged.

Slice 2 hardening also did not require new core features. It added read-back
verification for every atomic write so a short or corrupted write is rejected
instead of reported as saved, validated worksheet names on save and load
(non-blank, bounded length, no line breaks) with `--sheet-name` and a TUI
`name` command, exposed formula-preserving CSV export through
`--export-formulas` and `export FILE formulas`, and added an optional
`--lock-timeout` that waits for a live writer before failing. It also prints
quarantine paths during `--recover` and adds deterministic edge-case tests for
these paths. The existing `SS-001`..`SS-007` core blockers remain unchanged.

Slice 2 follow-up hardening also did not require new core features. It added a
`workbook_sheet_error` preflight so every save validates declared dimensions,
cell coordinate types and ranges, cell input text, and duplicate cell keys
before serializing, which prevents an inconsistent in-memory sheet from
replacing a good workbook. It also rejects `--verify` when combined with
mutating options (`--save`, `--export`, `--backup`, `--recover`, `--set`,
`--sheet-name`, `--interactive`, `--expect-integrity`, or `--lock-timeout`)
instead of silently ignoring them, and adds deterministic coverage for
BOM-prefixed workbook loads, multiline quoted CSV round trips, and invalid-save
no-overwrite behavior. The existing `SS-001`..`SS-007` core blockers remain
unchanged.

Slice 2 CLI-completeness follow-up also did not require new core features. It
makes `acquire_workbook_lock_wait` retry only errors that another owner can
actually resolve, so directory, special-file, and temporary-path failures fail
fast instead of spinning until the timeout. Locked-save session tokens now
include nanoseconds as well as the pid and epoch, so two saves in the same
second cannot share an identity. The TUI gains read-only `verify FILE`
summaries and `save FILE [backup] [expect HASH]` optimistic concurrency with
malformed-hash rejection, conflict reporting, and lock release on refusal. The
existing `SS-001`..`SS-007` core blockers remain unchanged.

Slice 2 CLI-completeness hardening did not require new core features. It rejects
blank `--load`, `--save`, `--export`, and positional CSV paths during argument
parsing so configuration errors surface before any file I/O. TUI `save` now
accepts the same bounded `timeout N` wait as `--lock-timeout`, and unknown
`save`, `import`, or `export` option words are reported instead of being silently
ignored, which prevents a typo such as `save book.json expected HASH` from
bypassing optimistic concurrency. Atomic writes also read back and verify the
temporary file before renaming it into place, so a short or corrupted temporary
write cannot replace an existing good workbook or CSV export. The existing
`SS-001`..`SS-007` core blockers remain unchanged.
