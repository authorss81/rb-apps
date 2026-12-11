# rb-express findings ledger

This file records rb-express-specific `[BLOCKED_BY_CORE]` items. The shared
`docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md` remains the cross-app index and is not
edited by the rb-express hardening slices.

| ID | Status | Target | Summary |
|---|---|---|---|
| RBX-001 | [BLOCKED_BY_CORE] | rb-express / stdlib network | No TCP listener, bind, accept, or connection-socket API is exposed. rb-express implements HTTP/1.1 parsing, routing, streaming body parsing, CORS, structured errors, and a stdin/stdout request adapter, but it cannot bind a port and answer live clients. |
| RBX-002 | [BLOCKED_BY_CORE] | rb-express / stdlib output | No newline-free stdout writer exists. The `--serve` adapter writes each serialized response with `console.log`, which appends one extra newline after the body. |
| RBX-003 | [BLOCKED_BY_CORE] | rb-express / CLI exit status | No process-exit or status-code API is exposed. `run_command` returns `{ok: no, message: ...}` and `main` prints a descriptive `Error: ...` diagnostic, but the process still exits 0, so automation must inspect stderr or the returned record. |
| RBX-004 | [BLOCKED_BY_CORE] | rb-express / core stdin | No raw byte or single-byte stdin reader is exposed. `--serve` reads `/dev/stdin` directly where available to preserve CRLF bodies, but falls back to line-oriented `input()`, which strips `\r` and re-joins with `\n`. |
| RBX-005 | [BLOCKED_BY_CORE] | rb-express / stdlib files | No `fsync`, `fdatasync`, or explicit flush API exists. Snapshots and journals are checksummed and written through temporary siblings plus atomic rename or append, which recover from process crashes, but the write cannot be forced to stable storage before success, so power-loss durability depends on OS writeback. |
| RBX-006 | [BLOCKED_BY_CORE] | rb-express / core concurrency | No threads, async tasks, timers, select/poll, file locking, or atomic exclusive-create API exists. Admission, priorities, deadlines, and cancellation are modeled by a deterministic single-process scheduler over an injected clock, and two processes can still interleave writes to the same state or journal paths. |

## Slice 2 hardening notes

Slice 2 added checksummed application snapshots, atomic save with a rotated
backup, snapshot verification/repair, checksummed journal append/verify/repair/
compaction, resilient replay, snapshot-plus-journal recovery, a bounded
priority/deadline scheduler with client cancellation, and CLI commands for the
new persistence and scheduler paths. None of this required a new core API; the
implementation uses the existing text, record, list, JSON, hashing, and file
APIs. Durability is still bounded by RBX-005, real listener/threading limits
remain RBX-001/RBX-002/RBX-006, and CLI failures still exit 0 under RBX-003.

`ExpressScheduler.restore` is a pure deserializer: it sanitizes hostile
snapshot fields and preserves the persisted inflight/waiting split so recovery
is deterministic. Promotion happens on an explicit scheduling event such as
`finish`, `cancel`, `cancel_client`, `tick`, `set_concurrency`, or when new work
is admitted. Rejected admissions consume a ticket id so ticket numbers remain
monotonic even when the waiting queue is full.

`tests/rb-express_slice2_cli_test.rbl` covers CLI help/routes/scheduler
diagnostics, configuration validation, request replay with journal and state
persistence, snapshot and journal repair, journal compaction, recovery, and
malformed persistence inputs. The scheduler and store suites cover admission,
priority, deadlines, cancellation, snapshot round-trips, corruption, and
recovery.
