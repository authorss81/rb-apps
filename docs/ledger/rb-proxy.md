# rb-proxy findings ledger

This file records rb-proxy-specific `[BLOCKED_BY_CORE]` items. The shared
`docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md` remains the cross-app index and is not
edited by the rb-proxy hardening slice.

| ID | Status | Target | Summary |
|---|---|---|---|
| PROXY-001 | [BLOCKED_BY_CORE] | rb-proxy / stdlib network | No TCP listener, bind, accept, or raw socket API is exposed. `rb-proxy` implements request parsing, routing, health planning, forwarding, and a WebSocket tunnel state machine, but it cannot bind a port or proxy live connections; it is driven by parsed requests and deterministic events. |
| PROXY-002 | [BLOCKED_BY_CORE] | rb-proxy / core operators and crypto | Redblue exposes no bitwise AND/OR/XOR/shift operators and no SHA-1 function. `rb-proxy` implements SHA-1 in pure Redblue with 4-bit lookup tables and 32-bit arithmetic so it can derive `Sec-WebSocket-Accept`; the implementation passes published vectors but cannot use native bitwise instructions. |
| PROXY-003 | [BLOCKED_BY_CORE] | rb-proxy / core concurrency | No threads, async tasks, futures, mutexes, or blocking queues exist. `max_inflight`, `queue_limit`, FIFO promotion, and cancellation are therefore implemented as a deterministic ticket scheduler over request ids; real concurrent request execution and race handling remain impossible. |
| PROXY-004 | [BLOCKED_BY_CORE] | rb-proxy / stdlib files | No `fsync`, `fdatasync`, or explicit flush API exists. Snapshots are checksummed, written to `.tmp`, rotated to `.bak`, and renamed into place, and journals append checksummed records, but the final write cannot be forced to stable storage before success. Power-loss durability still depends on OS writeback. |
| PROXY-005 | [BLOCKED_BY_CORE] | rb-proxy / CLI exit status | No process-exit or status API exists. `run_command` returns `{ok: no, message: ...}` and `main` prints the failure, but the process still exits 0, so automation must inspect the returned record or stderr. |

Slice 2 hardening added no blocked item for snapshot encoding, journal replay,
scheduler promotion, or failover selection; those use existing text, record,
JSON, hashing, and file APIs. Three core semantics shaped the code:
functions in an imported module must be defined before they are called, every
function keeps a unique `set` prefix because names share one module namespace,
and `and`/`or` evaluate both operands, so record-property and `trim` guards are
written as nested `if` blocks.

The canonical new entry is `src/rb-proxy.rbl`; the implementation remains in
the importable `src/rb-proxy.rb` module. Legacy `.rb` tests and the new `.rbl`
hardening tests are both run by `ops-core/verify.sh`.

Slice 3 hardening added no new blocked item. Snapshot verification and repair,
journal verification/repair/compaction, resilient journal replay and recovery,
priority and deadline-aware tickets, deadline expiry, and client-wide
cancellation are all expressed with the existing text, record, JSON, hashing,
time, and file APIs. Durability is still bounded by PROXY-004 (no `fsync`), and
real listener/threading limits remain PROXY-001/PROXY-003. The new
`src/rb-proxy.rbl` tests exist as `.rbl` sources plus `.rb` mirrors so both
`rb test` discovery paths exercise them.

A later Slice 2 edge pass added no new blocked item. `journal_append` now
drops a torn, non-decoding final record before writing the next checksummed
record (a valid unterminated record is merely normalized), so a crashed append
can no longer leave an invalid mid-file record that `journal_repair` would
discard together with newer data. Configuration loading now normalizes blank
health path/method fields to their defaults, matching snapshot decoding.
`tests/rb-proxy_slice2_edge_test.rbl` covers torn-tail recovery, corrupt
primary rotation while saving, configuration normalization, scheduler shrinking
under load, and malformed CLI/journal input. Durability is still bounded by
PROXY-004 and the lack of a live listener/threads by PROXY-001/PROXY-003.

A later Slice 3 recovery edge pass added no new blocked item. `journal_verify`
now classifies a newline-terminated corrupt final record as invalid instead of
truncated, while a torn unterminated tail remains truncated; both paths still
repair to the valid prefix. Snapshot decoding now trims the health path exactly
like `apply_config`, so hostile whitespace in a checksummed payload cannot leak
into health-check URLs. `tests/rb-proxy_slice3_recovery_edge_test.rbl` covers
that classification, missing-primary backup repair, hostile snapshot metadata,
multibyte torn journal tails, waiting-only deadline expiry, client cancellation
ordering, and CLI recovery aliases and failures. Durability remains bounded by
PROXY-004, and the listener/threading gaps remain PROXY-001/PROXY-003.

A later Slice 2 framing and CLI edge pass added no new blocked item. Request
parsing now rejects non-token methods and header names, obsolete line folding,
non-decimal `Content-Length` values (including signs and exponent notation),
unsupported or repeated transfer codings, and chunk data that is not followed
by a complete CRLF/LF terminator; LF-only chunked framing remains supported.
The CLI now exposes `--remove-upstream`, `--activate`, `--deactivate`, and
`--reset-health`, each accepting a numeric id or URL and composing in argument
order. `tests/rb-proxy_slice2_http_framing_test.rbl` covers those framing and
lifecycle paths. Durability remains bounded by PROXY-004, and the listener and
real-threading gaps remain PROXY-001/PROXY-003.

A later Slice 2 CLI completeness pass added no new blocked item. Upstream
lifecycle commands now persist their mutation whenever `--save` is present,
including when the final flag is `--list-upstreams`, `--stats`, or another
report. `find_upstream` resolves a numeric id, a numeric string, an exact URL,
or a canonical scheme/host/port/base-path URL, so `--remove-upstream` and the
activation flags work with the same URL spelling used by configuration.
`apply_config` promotes queued admission tickets when the effective
`max_inflight` rises, matching `set_concurrency`. `tests/rb-proxy_slice2_completeness_test.rbl`
covers those paths plus invalid CLI method tokens. Durability remains bounded
by PROXY-004, and the listener and real-threading gaps remain
PROXY-001/PROXY-003.
