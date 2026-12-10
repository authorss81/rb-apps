# app-lsp findings ledger

This file records app-lsp-specific `[BLOCKED_BY_CORE]` items. The shared
`docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md` remains the cross-app index and is not
edited by the app-lsp slice.

| ID | Status | Target | Summary |
|---|---|---|---|
| LSP-001 | [BLOCKED_BY_CORE] | app-lsp / core stdin | Redblue exposes line-oriented `input()` but no raw byte or single-byte stdin reader. The live daemon therefore requires a newline after each frame body, and the recoverable frame report can parse exact in-memory frames but cannot read a non-newline-terminated live frame. |
| LSP-002 | [BLOCKED_BY_CORE] | app-lsp / stdlib output | No newline-free stdout writer exists. `console.log` flushes but appends a newline, so the live daemon cannot emit an exact byte-for-byte LSP frame stream and adds one blank line after each frame. |
| LSP-003 | [BLOCKED_BY_CORE] | app-lsp / stdlib files | No `fsync`/`fdatasync` or explicit flush API exists. State snapshots use a unique temporary sibling followed by an atomic rename and keep a `.bak` copy of the previous valid snapshot, which recovers from process crashes, but the write cannot be forced to stable storage before success, so power-loss durability depends on the operating system writeback policy. |
| LSP-004 | [BLOCKED_BY_CORE] | app-lsp / core concurrency | No thread, async task, timer, select, poll, file-locking, or atomic exclusive-create API exists. The request queue and cancellation scheduler are deterministic and cooperative: frames are staged, `$/cancelRequest` is recorded, and pending entries are drained synchronously. Two processes can still write the same state path concurrently. |
| LSP-005 | [BLOCKED_BY_CORE] | app-lsp / CLI exit status | Redblue exposes no process-exit or status-code API. `run_command` returns `{ok: no, error: ...}` for bad flags, missing files, corrupt snapshots, and stream faults, and `main` prints `Error: ...`, but the process still exits 0. |
| LSP-006 | [BLOCKED_BY_CORE] | app-lsp / stdlib files | No directory-creation API exists. The parent directory of a `--state` snapshot must already exist; a missing parent is reported as a `persist-failed` stream error and the in-memory document state is preserved. |
| LSP-007 | [BLOCKED_BY_CORE] | app-lsp / stdlib files | No `stat`, file-size, pre-read limit, or streaming-read API exists. Snapshot loading reads the whole file before enforcing the 8 MiB state cap, and frame parsing operates on already-buffered text. |
| LSP-008 | [BLOCKED_BY_CORE] | app-lsp / stdlib crypto | No keyed MAC or HMAC API exists. Persisted state carries an unkeyed SHA-256 checksum, so accidental corruption and version mismatches are rejected, but an attacker who can rewrite the file can recompute the digest and forge a state that passes verification. |
| LSP-009 | [BLOCKED_BY_CORE] | app-lsp / core bytes and text | LSP positions are UTF-16 code-unit offsets, while Redblue string indexing counts code points. Definition, completion, and word lookup are exact for ASCII and BMP text but need client-side position mapping for characters outside the Basic Multilingual Plane. |
| LSP-010 | [BLOCKED_BY_CORE] | app-lsp / core stdin | `input()` has no explicit EOF signal distinct from an empty line. The live daemon treats a read error as EOF and otherwise depends on the line-oriented protocol; it cannot observe a half-written frame that lacks a trailing newline. |

## Slice 2 notes

Slice 2 added checksummed state snapshots with atomic temporary-file renames
and `.bak` recovery, a lossless frame report that classifies incomplete
headers, invalid `Content-Length`, oversized frames, and truncated bodies while
resynchronizing to the next frame, a bounded duplicate-rejecting request queue,
`$/cancelRequest` tracking, cancellation-aware scheduled streaming, definition
and completion helpers, incremental counters, and a complete testable CLI.
No new core APIs were required; the snapshot, queue, and CLI layers inherit
LSP-003 through LSP-010.

Redblue requires imported functions to be defined before use and dynamically
scopes locals across calls, so hardening helpers use unique prefixes
(`hstate_`, `hstats_`, `hrecord_`, `hcancelled_`, `hatomic_`, `hparse_`,
`serve_stream_`, `queue_`, `drain_`, `definition_`, `completion_`, `word_`,
`parse_`, and `run_`). The canonical entry is `src/app-lsp.rbl`; the
production module remains `src/app-lsp.rb` with identical import links at
`modules/AppLsp.rb` and `src/modules/AppLsp.rb`. The original `.rb` test file is
preserved and the new hardening suite lives at
`tests/app-lsp_test.rbl`.

Additional edge-case hardening keeps malformed framing from reaching the JSON
layer: header names are case-insensitive with optional pre-colon whitespace,
`Content-Length` must be a non-negative decimal integer, conflicting duplicate
lengths are rejected, and an oversized frame resynchronizes to the next valid
frame. The CLI now supports `--` end-of-options and reports a missing option
value instead of consuming the next flag. State saves enforce the same 8 MiB
cap as state loads before replacing the primary or backup snapshot.

## Slice 2 hardening follow-up (this run)

- Preserved all existing `src/` and `tests/` files and kept both original
  `.rb` and `.rbl` test suites passing.
- Advertised `definitionProvider`, `completionProvider`, and `hoverProvider` in
  `initialize` capabilities (matching the already-implemented handlers).
- Implemented `textDocument/hover` symbol lookup (returns symbol detail/name or
  `null`) instead of a hardcoded null-only response.
- Rejected non-exit/shutdown requests after `shutdown` with `-32600` to match
  LSP lifecycle expectations while still allowing `exit`.
- Added edge-case tests covering hover/definition/completion over framed
  requests, post-shutdown rejection, scheduled persist failures, mixed frame
  separators with incomplete tails, restore-missing-state/max-frame-bytes CLI
  errors, queue drain limits/cancel-without-id, case-insensitive workspace
  symbol search, and unknown-doc navigation safety.
- Synced `src/app-lsp.rb` to module import copies (`modules/AppLsp.rb`,
  `src/modules/AppLsp.rb`) so root and src imports resolve identically.
- Verification: `rb test` passes for both test files; `../ops-core/verify.sh
  app-lsp` exits 0 (2 test files).

## Malformed-input and envelope hardening (this run)

- Fixed a class of wrong-type crashes caused by Redblue evaluating both sides
  of `and`/`or`: `save_state(nothing, ...)`, `load_state(nothing)`,
  `parse_frames_report(text, nothing)`, and similar calls used to reach `trim`
  or numeric comparisons with a non-text/non-number value. The affected paths
  now use nested `htext_present`/`hnumber_at_least` guards and return
  descriptive `{ok: no, ...}` results.
- Added safe defaults for the public text, framing, document-store, navigation,
  and CLI helpers so `nothing`, records, lists, and malformed options cannot
  raise from `analyze_source`, `parse_frames`, `parse_content_length`,
  `byte_length`, `render_messages`, `find_document`, `put_document`,
  `remove_document`, `offset_for_position`, `apply_edit`, `parse_args`,
  `drain_queue`, or the stream drivers.
- Enforced the JSON-RPC envelope before dispatch: absent or non-`2.0`
  `jsonrpc`, non-string/non-number ids, and params that are neither objects nor
  arrays now return `-32600` or `-32602` and increment the error counter without
  disturbing server state.
- Request queueing and cancellation now reject ids that are not strings or
  numbers, matching LSP id types.
- Added tests for missing-primary backup recovery, guarded malformed-value
  calls, strict envelope errors, and malformed CLI argument containers.
- No new core APIs were required and no new `[BLOCKED_BY_CORE]` items were
  added. Verification: `rb test` passes 56 tests across both test files;
  `ops-core/verify.sh app-lsp target-repo` exits 0 (2 test files).

## Slice 2 hardening follow-up (auto-remediated run)

- Verified the existing server, persistence, scheduler, and CLI with
  `ops-core/verify.sh app-lsp`; all previously shipped files and tests were
  preserved and continued to pass.
- Fixed a double-counting defect in the `received` counter: `open_document`,
  `change_document`, `save_document`, and `close_document` each incremented it
  and then `handle_request` incremented it again, so one `didOpen`/`didChange`/
  `didSave`/`didClose` notification counted as two receipts. Dispatch now owns
  the counter and every handled message increments it exactly once, including
  stale edits and ignored notifications.
- Implemented the previously documented-but-dead `restarted` counter. The new
  `mark_restarted(state)` helper bumps it, and the daemon `--restore` and CLI
  `--serve --restore` paths adopt a snapshot through it. Diagnostics such as
  `--state-info` still load snapshots without pretending a restart occurred.
- Completed the CLI surface with inline `--option=value` forms for
  `--check=`, `--outline=`, `--serve=`, and `--frame-report=`, and added the
  `--frame-report FILE` command, which prints a JSON summary of decoded frame
  counts and framing faults (missing headers, oversized frames, truncated
  bodies) without executing any message.
- Added `processed` to the hardened stream result so callers can distinguish
  successfully decoded/handled frames from rejected ones.
- Added `tests/app-lsp_hardening_test.rbl` covering exactly-once receipt
  accounting, restart counter persistence, CLI restore counter bumps, inline
  CLI values, frame-report fault classification/resynchronization, hardened
  stream processed counts, and recovery counter semantics.
- No new core APIs were required and no new `[BLOCKED_BY_CORE]` items were
  added; this slice inherits LSP-001 through LSP-010. Verification:
  `ops-core/verify.sh app-lsp` exits 0 (4 test files).

## Persistence and concurrency completion (this run)

- Extended state snapshots to include the cooperative scheduler's `pending`
  queue and `cancelled` id keys. Loading recomputes id keys and sequence
  numbers, drops non-record entries, invalid ids, duplicates, and the existing
  256-entry bound is enforced, so hand-edited or stale snapshots cannot poison
  dispatch. Cancellation keys are filtered to unique text values.
- `state_info` and `--state-info` now report persisted `pending` and
  `cancelled` counts so operators can inspect recovered scheduler state.
- A request-form `$/cancelRequest` (with an id) now receives a standard JSON-RPC
  `null` result instead of silently producing no response.
- Added `tests/app-lsp_production_test.rbl` covering queue/cancellation
  round-trips and drain after restart, `--state-info` queue counts, cancel
  request acknowledgements, persisted-entry sanitisation, framing header case
  and separator edge cases, whole-word reference boundaries, and CRLF-safe
  incremental edits.
- No new core APIs were required; the new snapshot fields inherit LSP-003,
  LSP-004, and LSP-008. Verification: `rb test` passes 93 tests across five
  test files and `ops-core/verify.sh app-lsp target-repo` exits 0.

## Reliability hardening follow-up (this run)

- Preserved every existing `src/`, module-link, and test file. Fixed four
  remaining edge cases found by probing the shipped implementation.
- Snapshot writes now persist their own `stats.persisted` increment: the
  hardened, scheduled, and live stdio drivers bump the counter before writing
  and roll it back when the write fails. Previously a reloaded snapshot was
  always one persisted write behind the live state, and the CLI `--verbose`
  summary exposed the inconsistency.
- Frame-report resynchronization now recognizes `Content-Length` headers with
  optional horizontal whitespace before the colon and case-insensitive names,
  matching the main header parser. A malformed frame followed by a valid
  `Content-Length : N` frame is decoded instead of abandoned.
- `find_word` and `count_word` reject an empty needle instead of calling
  `text.index_of` with an empty string, which raised `RuntimeError`; these were
  the last unguarded public text helpers.
- `--verbose` is now implemented rather than only parsed. `run_command` returns
  a deterministic `verbose` summary (command, paths, byte limit, and document,
  message, error, processed, persisted, and stats counters), and `main` writes
  it to stderr for successful and failed commands. `--quiet` still suppresses
  normal stdout output.
- Added `tests/app-lsp_reliability_test.rbl` covering persisted-counter
  agreement across reloads and failed writes, scheduled-stream counters,
  whitespace/case/LF resynchronization, empty needles, verbose success, verbose
  failure, quiet suppression, and stream counter summaries.
- No new core APIs were required and no new `[BLOCKED_BY_CORE]` items were
  added; this slice inherits LSP-001 through LSP-010. Verification:
  `rb test` passes 100 tests across six test files and
  `ops-core/verify.sh app-lsp target-repo` exits 0.

## Slice 3 hardening follow-up (this run)

- Preserved every existing `src/`, module-link, and test file and re-verified
  the shipped persistence, scheduler, recovery, and CLI implementations with
  `ops-core/verify.sh app-lsp`.
- Fixed a scheduled-stream cancellation regression: a valid `$/cancelRequest`
  notification was recorded in the cancellation set but then also dispatched as
  a normal message, inflating the `processed` and notification counters. The
  scheduler now stages cancellation notifications only for their side effect,
  while request-form cancellations (those with a top-level id) are still
  dispatched so they receive their JSON-RPC `null` acknowledgement.
- Kept the scheduled cancellation path idempotent: the pre-staged cancellation
  and the dispatch handler both use `hcancelled_add`, so a request-form cancel
  records exactly one cancellation and one response.
- Synced the fix into `src/modules/AppLsp.rb` and `modules/AppLsp.rb` so root
  and `src/` imports behave identically.
- No new core APIs were required and no new `[BLOCKED_BY_CORE]` items were
  added; this slice inherits LSP-001 through LSP-010. Verification:
  `rb test` passes 101 tests across six test files and
  `ops-core/verify.sh app-lsp target-repo` exits 0.

## Slice 3 edge-case hardening (this run)

- Preserved all existing `src/`, module-link, and test files. Added
  `tests/app-lsp_slice3_test.rbl` and kept the original suites passing.
- Fixed a scheduled-stream persistence gap: a notification-form
  `$/cancelRequest` is staged only for its side effect, so when it was the
  final frame (or the only frame) no later message triggered a snapshot write
  and the cancellation was lost on restart. The scheduler now flushes any
  trailing cancellation state once, with the same `persisted` counter
  accounting and rollback-on-failure semantics as ordinary messages.
- Hardened `drain_queue` against hand-edited/foreign snapshots: pending entries
  that are not records, lack a valid string/number id, or lack a text method
  are dropped and counted as rejected instead of raising a property-access
  error. Field reads now use `hrecord_get` so a missing `params` key is safe.
- Rejected fractional LSP positions and byte counts before they reach
  Redblue list slicing. `word_at_position`, `offset_for_position`, `char_at`,
  and `take_bytes` now require whole numbers, so a client position such as
  `1.5` returns an empty/safe result instead of raising.
- Sanitised counters to non-negative whole numbers on load and when adopting a
  state record. Negative or fractional persisted `received`/`stats` values can
  no longer make summaries or subsequent increments nonsensical.
- Collapsed duplicate persisted document URIs with last-wins semantics,
  matching `put_document`, so outlines, lookups, and references cannot
  double-count one document restored from a hand-edited snapshot.
- Added coverage for malformed queue drains, counter clamping, duplicate
  snapshot documents, trailing scheduled-cancellation persistence (success and
  failed write), fractional positions through a framed request, inline
  `--state=` restore serving, and missing-state recovery CLI errors.
- No new core APIs were required and no new `[BLOCKED_BY_CORE]` items were
  added; this slice inherits LSP-001 through LSP-010. Verification:
  `rb test` passes 109 tests across seven test files and
  `ops-core/verify.sh app-lsp target-repo` exits 0.
