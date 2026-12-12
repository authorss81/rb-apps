# app-httpd findings ledger

This file records app-httpd-specific `[BLOCKED_BY_CORE]` items.  The shared
`docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md` remains the cross-app index.

| ID | Status | Target | Summary |
|---|---|---|---|
| HTTPD-001 | [BLOCKED_BY_CORE] | app-httpd / stdlib network | No TCP listener, bind, accept, or socket-server API exists. app-httpd parses HTTP/1.1, routes, serves static files, and provides a stdin/stdout adapter, but cannot bind a port and answer live clients. |
| HTTPD-002 | [BLOCKED_BY_CORE] | app-httpd / stdlib output | No newline-free stdout writer exists. `--serve` writes each response with `console.log`, which appends one extra newline after the body. |
| HTTPD-003 | [BLOCKED_BY_CORE] | app-httpd / stdlib files | No `stat` or modification-time API exists. Static conditional requests use SHA-256 content `ETag`s and `If-None-Match` instead of `Last-Modified`/`If-Modified-Since`. |
| HTTPD-004 | [BLOCKED_BY_CORE] | app-httpd / core concurrency | No select, poll, timer, or readiness API exists. Connection timeouts are advanced deterministically with an injected clock, and the scheduler is cooperative rather than a background worker pool. |
| HTTPD-005 | [BLOCKED_BY_CORE] | app-httpd / core bytes and files | Redblue text and files are UTF-8-only. Byte ranges are computed over decoded text, so non-UTF-8 assets or ranges that split a multibyte character cannot be served byte-for-byte. |
| HTTPD-006 | [BLOCKED_BY_CORE] | app-httpd / stdlib files | No `lstat`, `readlink`, `realpath`, or `is_symlink` API exists. Final-component file symlinks cannot be distinguished from regular files, although symlinked roots and directory components are rejected when observable. |
| HTTPD-007 | [BLOCKED_BY_CORE] | app-httpd / CLI exit status | No process-exit or status-code API exists. `run_command` returns `{ok: no, message: ...}` and `main` prints `Error: ...`, but the process still exits 0. |
| HTTPD-008 | [BLOCKED_BY_CORE] | app-httpd / core concurrency | The blocking stdin `--serve` loop has no nonblocking read, select, poll, or background timer. Wall-clock idle time cannot be measured between `input()` calls, so `--idle-timeout` is rejected by `--serve`; library callers use `connection_advance` with an explicit clock. |
| HTTPD-009 | [BLOCKED_BY_CORE] | app-httpd / stdlib files | No `fsync`/`fdatasync` exists. Access-journal appends and state writes use temporary files plus rename or append, which recover from crashes but not necessarily from power loss. |
| HTTPD-010 | [BLOCKED_BY_CORE] | app-httpd / core concurrency | No threads, async tasks, file locking, exclusive create, select, or poll exist. The scheduler is bounded but single-threaded, and concurrent processes can interleave access-log rotation or state replacement. |
| HTTPD-011 | [BLOCKED_BY_CORE] | app-httpd / stdlib files | No `stat`, size, pre-read limit, or streaming read exists. Access-log verification/loading and state verification read the whole file before applying per-line or envelope caps. |
| HTTPD-012 | [BLOCKED_BY_CORE] | app-httpd / stdlib files | No directory-creation API exists. Access-log and state parent directories must already exist; missing parents produce a descriptive write failure. |
| HTTPD-013 | [BLOCKED_BY_CORE] | app-httpd / stdlib crypto | No keyed MAC/HMAC exists. Connection state uses an unkeyed SHA-256 checksum, which detects accidental corruption but not deliberate forgery. |
| HTTPD-014 | [BLOCKED_BY_CORE] | app-httpd / core stdin | No explicit EOF API exists. Hardened `--serve` treats blank reads as end-of-stream heuristics, so it cannot distinguish an intentional blank line in an incomplete request from EOF or emit a final `408` for a truncated request. |

## Slice 3 notes

Slice 3 added durable access journals (`json`, `common`, and `combined`
formats), checksummed connection-state snapshots with backup recovery, a
bounded cooperative scheduler, an idempotent-only retry path, a circuit
breaker, and CLI introspection/repair commands. No new core APIs were needed;
the work inherits HTTPD-009 through HTTPD-014 for durability, concurrency,
pre-read bounds, directory creation, checksum authentication, and EOF
detection. The scheduler is deterministic because Redblue has no threads; a
tick processes at most `max_concurrency` queued jobs in FIFO order, and retries
are re-queued only for idempotent methods (`GET`, `HEAD`, `PUT`, `DELETE`,
`OPTIONS`, `TRACE`) with `500`, `502`, `503`, or `504` responses. The access
journal and connection state use `JSON` plus SHA-256 so they round-trip through
the existing text, hash, and file APIs.

Redblue requires imported functions to be defined before use and dynamically
scopes locals, so the hardening helpers use unique `ah_`, `access_log_`,
`connection_`, `scheduler_`, `breaker_`, `prw_`, and `ssh_` prefixes.  `rb test`
auto-discovers `*_test.rb`, so the canonical
`tests/app-httpd_slice3_test.rbl` has a byte-identical `.rb` mirror; both files
run under `rb test`, and `rb test tests/app-httpd_slice3_test.rbl` runs the
canonical file directly.

Slice 3 edge hardening adds `tests/app-httpd_slice3_edge_test.rbl` (with a
byte-identical `.rb` mirror) and closes a class of wrong-type crashes: Redblue
evaluates both operands of `and`/`or`, so guards such as
`is_text(x) and trim(x) is not ""` still called `trim` on non-text values.
Option records, journal paths, connection snapshots, and recovery results now
use nested checks or the `guard_*` helpers, so `limit_bytes: "x"`,
`clock: nothing`, malformed header/query records, and non-text connection state
are ignored or reported instead of raising. Response serialization also floors
and range-checks the status before emitting the wire line. No new core APIs
were required and no new blockers were added.

A follow-up persistence pass tightened plain-text journal handling:
`access_log_line_valid` now validates `common`/`combined` line shape with a
deterministic regular expression instead of accepting every non-blank line, so
`access_log_verify` and `access_log_repair` can detect and drop corrupt
plain-text entries. `connection_restore` ignores non-boolean `closed`,
`keep_alive`, and `timed_out` fields, and `access_log_append` reports a
non-record journal state instead of raising. Additive coverage lives in
`tests/app-httpd_slice3_persistence_edge_test.rbl` (with a `.rb` mirror) and the
existing hardening test now also has a `.rb` mirror for `rb test` discovery.
These changes use only existing core APIs, so no new `[BLOCKED_BY_CORE]` items
were added.

A final recovery-hardening pass makes the runtime state helpers defensive:
`access_log_normalize`, `breaker_normalize`, and `scheduler_normalize` rebuild a
known-good record from partial or malformed input, so `access_log_append`,
`access_log_stats`, `breaker_allow`, `breaker_record`, `breaker_snapshot`,
`scheduler_submit`, `scheduler_tick`, `scheduler_drain`, and `scheduler_stats`
no longer raise "Cannot access property on non-object" or compare non-numbers
when a caller supplies `nothing` or an empty record. `save_connection_state`
now rejects a non-record connection and still refuses envelopes larger than
`MAX_CONNECTION_STATE_BYTES`. Additive coverage lives in
`tests/app-httpd_slice3_recovery_edge_test.rbl` (with a byte-identical `.rb`
mirror). No new core APIs were required, so no new blockers were added.

The additive edge pass adds `tests/app-httpd_slice3_additive_edge_test.rbl` and
covers the remaining public helpers directly: byte/hex guards, target and query
parsing, ETags and header splitting, request/header line validation, declared
length and chunked decoding boundaries, route/path matching, range parts and
multipart responses, static confinement, line streaming, atomic file helpers,
access-journal normalization/rotation/validation, breaker and scheduler
normalization, demo handlers, file reads, and the stdin adapters. It also fixes
two ordering defects that had been masked by the existing suites:
`ah_tail_list` now stores the `skip` result before returning it, so bounded
tails (default scheduler completion and journal memory caps) no longer become
`nothing`, and the persistent-connection helpers now precede the stdio
adapters, honoring Redblue's define-before-use rule so `serve_stdio_connection`,
`serve_stdio`, and `serve_stdio_hardened` no longer fail with an unknown
`new_connection`/`connection_feed` function. No new core APIs were required.
