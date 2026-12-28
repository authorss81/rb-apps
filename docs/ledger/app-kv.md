# app-kv findings ledger

This file records app-kv-specific `[BLOCKED_BY_CORE]` items. The shared
`docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md` remains the cross-app index and is not
edited by the app-kv slice.

| ID | Status | Target | Summary |
|---|---|---|---|
| KV-001 | [BLOCKED_BY_CORE] | app-kv / stdlib files | No `fsync`/`fdatasync` or directory flush API exists. Every WAL record is checksummed and staged rewrites/backups/restores use unique exclusive temp files with readback and atomic rename, but append and rename cannot be forced to stable storage before success, so power-loss durability depends on OS writeback. |
| KV-002 | [BLOCKED_BY_CORE] | app-kv / core concurrency | `files.create_exclusive` is used for unique temp files, locks, and `.reclaim` guards, but no OS advisory lock, atomic compare-and-delete/inode-checked unlink, no-replace rename, or conditional append exists. `--lock PATH` provides an advisory lease with bounded PID/session/heartbeat fields, stale reclamation under a reclaim guard and tombstone revalidation, and session-checked release, yet a check-then-rename/append race remains and it cannot replace a real OS file lock. |
| KV-003 | [RESOLVED] | app-kv / CLI exit status | The runtime exposes `import sys; sys.exit(code)`. `main_result` returns `{ok, exit_code, output, message, result}` and the canonical `.rbl`/`.rb` entry points call `sys.exit(exit_code)` on failure, so failed commands exit non-zero and successful ones exit 0; `command_exit_code` exposes the same in-process. |
| KV-004 | [BLOCKED_BY_CORE] | app-kv / stdlib files | `path.lstat` is available and direct symlink/non-regular targets are rejected for WALs, backups, restores, atomic writers, and locks; backup/restore also reject lexical aliases. No no-follow `openat`/`O_NOFOLLOW`, descriptor-bound `fstat`, or descriptor-relative rename/unlink exists, so parent-directory swap TOCTOU windows and hardlink aliases remain unresolved. |
| KV-005 | [BLOCKED_BY_CORE] | app-kv / stdlib crypto | No native HMAC-SHA256, constant-time compare, or environment API exists. `APP_KV_HMAC_KEY` is read from Linux `/proc/self/environ`; HMAC-SHA256 is implemented in pure Redblue with SHA-256, unkeyed mode is documented as corruption/optimistic protection only, and keyed-mode tests require a host environment. |
| KV-006 | [BLOCKED_BY_CORE] | app-kv / test harness processes | No process spawn/fork/exec/shell API or hardlink/symlink creation API exists in tests. Symlink rejection uses the repository's existing module symlink, lease races are approximated in-process, and actual `sys.exit` codes are verified by host shell runs rather than in-test subprocesses. |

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
rejects backup/restore paths that collide with legacy `.tmp`/`.compact` aliases,
and adds edge-case coverage for snapshot/version bounds, WAL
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

The review round-2 hardening pass adds keyed HMAC-SHA256 record/backup
integrity via `APP_KV_HMAC_KEY` (logged under KV-005), unique exclusive temp
writes with readback verification, non-repairing read-only opens, salvage
recovery across invalid mid-WAL records while preserving valid sequence gaps,
stricter manifest/lease/numeric shape validation, corrupt/foreign lock
preservation on failed release, read-your-own-write transaction views, and real
CLI exit statuses via `sys.exit` (resolving KV-003). `tests/app-kv_review_round2_hardening_test.rbl`
covers these paths; true multi-process races and hardlink fixtures remain
host-harness items (KV-006), and fsync/flock/no-follow gaps remain core blockers
(KV-001, KV-002, KV-004).

The adversarial hardening pass keeps the core blockers above unchanged while
tightening every path that can be checked in pure Redblue: `/proc/self/stat`
PID parsing tolerates spaces and parentheses in the command name, duplicate
JSON object keys are rejected for WAL records, locks, and backup manifests,
version-table keys and nested version entries are validated, sequence/epoch
overflow fails closed, batch operation/value totals and WAL/backup/record size
bounds are enforced, symlink ancestors are rejected before path readers, lock
reclamation revalidates raw content and recovers stale `.reclaim` guards whose
owner is dead, stale-session live leases can be reclaimed only with an explicit
stale age, restore commands accept exactly one path and validate the backup
once, and CLI output escapes all C0/DEL controls. `tests/app-kv_adversarial_hardening_test.rbl`
exercises these cases. True fsync durability (KV-001), kernel flock/atomic
compare-delete (KV-002), descriptor-relative no-follow operations and hardlink
alias detection (KV-004), native keyed crypto (KV-005), and real multi-process
race/symlink/hardlink fixtures (KV-006) remain host/kernel blockers rather than
claims made by the tests.
