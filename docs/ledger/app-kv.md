# app-kv findings ledger

This file records app-kv-specific `[BLOCKED_BY_CORE]` items. The shared
`docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md` remains the cross-app index and is not
edited by the app-kv slice.

| ID | Status | Target | Summary |
|---|---|---|---|
| KV-001 | [BLOCKED_BY_CORE] | app-kv / stdlib files | No `fsync`/`fdatasync` or explicit flush API exists. Every WAL record is checksummed and durably ordered in-process, but the append cannot be forced to stable storage before success, so power-loss durability depends on OS writeback. |
| KV-002 | [BLOCKED_BY_CORE] | app-kv / core concurrency | No file-locking, atomic exclusive-create, thread, or async API exists. `--lock PATH` provides an advisory writer lease with PID liveness, heartbeat age, stale-owner reclamation, and session-checked release, but a check-then-rename race remains and it cannot replace a real OS file lock. |
| KV-003 | [BLOCKED_BY_CORE] | app-kv / CLI exit status | No process-exit/status API exists. `run_command` returns `{ok: no, message: ...}` and `main` prints `Error: ...`, but the process still exits 0, so automation must inspect stderr or the result record. |
| KV-004 | [BLOCKED_BY_CORE] | app-kv / stdlib files | No `lstat`, `readlink`, `realpath`, inode, or hardlink-identity API exists. Backup/restore and writer-lease paths reject lexical aliases with normalized path comparison, but a symlink or hardlink naming the same file cannot be detected. |

Slice 3 hardening added no new `[BLOCKED_BY_CORE]` items. BOM/CRLF WAL
normalization, read-only `check_store`, append/rename batches, transaction
append/rename helpers, WAL reset conflict detection, advisory writer leases,
stricter manifest validation, and CLI completeness use only existing Redblue
text, record, JSON, hashing, time, and file APIs. Three core semantics shaped
the implementation: functions in an imported module must be defined before they
are called, dynamic scoping means every function keeps a unique local-name
prefix, and `process` is not a standard namespace, so the PID is read from
`/proc/self/stat` by `current_pid`.

The follow-up hardening pass also added no new `[BLOCKED_BY_CORE]` items. It
validates the optional `gen` compaction epoch as a non-negative whole number,
rejects backup/restore paths that collide with the internal `.tmp`/`.compact`
working files, and adds edge-case coverage for snapshot/version bounds, WAL
integrity, CLI argument handling, writer-lease payload validation, and
transaction delete/rename write-set conflicts using the same existing APIs.

The Slice 8 edge pass added no new `[BLOCKED_BY_CORE]` items. It rejects
non-text/empty restore sources before path-alias checks, detects a same-length
WAL replacement during transaction commit by comparing the retained history
prefix, and adds a `.rbl`/`.rb` mirror covering CLI version history, snapshot
and transaction boundaries, lease heartbeat/release failures, duplicate
sequences, restore safety, and helper/header/path boundaries.

The canonical new entry is `src/app-kv.rbl`; the implementation remains in the
importable `src/app-kv.rb` module. `rb test` auto-discovers `*_test.rb` only, so
the canonical `.rbl` tests have byte-identical `.rb` mirrors; `ops-core/verify.sh`
runs both.

The Slice 9 hardening pass added no new `[BLOCKED_BY_CORE]` items. It makes
malformed store, snapshot, and transaction records fail closed instead of
raising, validates record and operation shapes more strictly, rejects blank CLI
identifiers and unreadable store paths, recovers corrupt writer leases, and
covers path/manifest helper boundaries. The same behavior is exercised by
`tests/app-kv_slice9_edge_test.rbl` and its byte-identical `.rb` mirror.

The Slice 11 hardening pass added no new `[BLOCKED_BY_CORE]` items. It rejects
negative MVCC snapshot sequences, exercises duplicate/gap WAL recovery and
missing terminators, empty-store compaction with stale-handle rebasing, full
backup-manifest field validation, aged/corrupt writer leases, CLI alias and
argument completeness, and Unicode/multiline value persistence. The new
canonical test is `tests/app-kv_slice11_hardening_test.rbl`; `rb test`
discovers it alongside the existing `.rbl` and `.rb` suites.
