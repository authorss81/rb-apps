# spreadsheet findings ledger

This file records spreadsheet-specific `[BLOCKED_BY_CORE]` items. The shared
`docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md` remains the cross-app index and is not
edited by the spreadsheet slice.

| ID | Status | Target | Summary |
|---|---|---|---|
| SS-001 | [BLOCKED_BY_CORE] | spreadsheet / stdlib files | No `fsync`, `fdatasync`, or explicit flush API exists. Workbook saves and CSV exports write a unique temporary sibling and rename it into place, so an interrupted process leaves the previous file intact, but the rename cannot be forced to stable storage before success; power-loss durability depends on the operating system writeback policy. |
| SS-002 | [BLOCKED_BY_CORE] | spreadsheet / core concurrency | No file-locking, advisory-lock, atomic exclusive-create (`O_EXCL`), compare-and-swap, or thread API exists. `save_workbook_locked` uses a cooperative single-line `<file>.lock` JSON payload with pid, session token, epoch, heartbeat, and `/proc` start marker, reclaims stale locks by heartbeat/epoch age and dead or recycled owners, rejects same-pid session hijacks, verifies its token after acquisition, requires a non-empty session token on every release, and re-reads/re-checks the owner before deleting. Because `files.exists` + `files.append`/`files.rename`/`files.delete` cannot be made atomic, two processes can still race between the stale/owner check and delete or lock write, and the lock file cannot be created with `O_EXCL`; adversarial interleaving tests cover the observable checks while true atomic lock contention remains blocked. |
| SS-003 | [BLOCKED_BY_CORE] | spreadsheet / CLI exit status | Redblue exposes no process-exit or status-code API. `main` validates flags, assignments, paths, and persistence conflicts and prints descriptive `Error: ...` diagnostics, but a failed run still exits 0, so scripts must inspect stderr or call the returned result helpers. |
| SS-004 | [BLOCKED_BY_CORE] | spreadsheet / stdlib files | No `lstat`, `readlink`, `realpath`, inode, or hardlink-identity API is exposed. The CLI rejects lexical aliases across input, save, and export paths by normalized path comparison, but a symlink or hardlink that names the same file is still undetectable. |
| SS-005 | [BLOCKED_BY_CORE] | spreadsheet / stdlib files | No `stat`, file-type, pre-read size, chunked-read, `lstat`, `readlink`, or modification-time API exists. Workbook/CSV reads and atomic-write rollback reads check byte caps only after `files.read` has buffered the whole file, so a large sparse file, FIFO, or symlink to a device can still allocate or block before the cap; tests validate the exact post-read byte boundary and rollback preservation rather than claiming bounded I/O. Known special trees (`/dev`, `/proc`, `/sys`) and directories are rejected before reading, and lock reads are capped after reading. |
| SS-006 | [BLOCKED_BY_CORE] | spreadsheet / stdlib files | No directory-creation API exists (`files.mkdir` / `files.mkdir_all`). Workbook saves, CSV exports, backups, quarantines, and lock files require their parent directory to exist; the CLI reports a descriptive `Error: ...` instead of creating nested folders. Tests use existing directories when exercising unreadable lock paths. |
| SS-007 | [BLOCKED_BY_CORE] | spreadsheet / core stdin | Redblue exposes line-oriented `input()` but no raw or single-key terminal event API, so the TUI is a line-oriented command loop that waits for Enter rather than reacting to individual keypresses or rendering live on every keystroke. |
| SS-008 | [BLOCKED_BY_CORE] | spreadsheet / stdlib process | No portable process-id, liveness, or process-start-time API is exposed. `workbook_pid` and `workbook_pid_alive` read Linux `/proc/self/stat` and `/proc/<pid>`; on hosts without `/proc` (macOS/BSD/Windows) the app uses a per-process random fallback PID (stable within the process, never the shared sentinel `1`) and conservatively treats PIDs as alive so locks are not instantly stolen, relying on heartbeat/epoch staleness. Where `/proc/<pid>/stat` is available, the start-time field is recorded in the lock payload to detect PID reuse. | `process.pid()` / `process.alive(pid)` / `process.start_time(pid)` are unavailable; the app reads `/proc` files directly. | authorss81/redblue |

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

Slice 5 review hardening did not require new core features. It rewrote CSV
parsing as a linear offset-based character scanner with a `MAX_CELL_INPUT`
field cap, capped rollback/verification reads in atomic writes at
`MAX_WORKBOOK_BYTES` (or the content size for larger CSV exports), replaced the
quadratic multi-round graph sort with a linear Kahn topological builder that
does not silently collapse large formula sheets at `MAX_GRAPH_WORK`, added a
constant-time text/digest comparison helper for integrity and session checks,
made `save_workbook_checked` use the locked save path, hardened lock payloads
with heartbeat and `/proc` start markers plus same-PID session verification,
made PID liveness conservative outside `/proc`, and rejected non-ASCII
references before slicing. Deterministic regression tests cover oversized
existing files, non-ASCII refs, linear wide CSV parsing and field caps, session
hijack prevention, PID-reuse markers, clock-skew/heartbeat staleness, locked
compare-and-swap conflicts, and special-tree rejection. The `SS-001`..`SS-008`
core blockers remain; true `O_EXCL` locking, mtime heartbeats, and FIFO/symlink
file-type checks still require the listed core APIs.

Review-fix hardening for slice 6 did not require new core features. It tightened
A1 reference anchoring so `$` is accepted only before column letters or before
row digits (rejecting trailing or doubled anchors), rejected NUL/ESC/other
control and non-ASCII CSV delimiters while keeping tab support, counted export
delimiters and row newlines in the byte budget, escaped `|` as `¦` in rendered
cells to prevent table-layout injection, preserved whitespace-only cells through
workbook save/load, validated workbook payloads in `copy_workbook_file`, made
CLI parse errors take precedence over `--version`/`--help`, stripped a leading
script-name argument before parsing, added a JSON nesting-depth cap, and reduced
duplicate cell detection to a hash map. Deterministic tests cover each fix.
Canonical symlink/hardlink identity (`SS-004`), stat-first bounded streaming
(`SS-005`), and atomic exclusive-create locking (`SS-002`) remain blocked by the
core APIs documented above.

Final edge hardening did not require new core features. It clamped negative
counts in `drop_last_n`, fixed `csv_codepoint_first` to decode only the first
UTF-8 sequence instead of using the total byte length (so multi-character text
no longer mis-decodes its first codepoint), rejected non-text assignments
without throwing, and made duplicate-index cell updates deterministic with the
last update winning. Deterministic tests cover these fixes plus remaining
uncovered helper boundaries. The `SS-001`..`SS-008` core blockers remain
unchanged.
| SS-009 | [BLOCKED_BY_CORE] | spreadsheet / stdlib crypto | No keyed HMAC or signature API is exposed. Workbook `integrity` is an unkeyed SHA-256 checksum strictly for accidental-corruption detection and optimistic compare-and-swap; anyone who can rewrite a workbook can recompute it, so it is not tamper protection. The README and ledger state this limitation explicitly instead of framing the field as a trust boundary. | `crypto.hmac_sha256(key, text)` / `signature.create(key, text)` are unavailable; `workbook_integrity` calls `hash.sha256(json.stringify(core))` and validation recomputes the same public hash with constant-time comparison. | authorss81/redblue |
