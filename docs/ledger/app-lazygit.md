# app-lazygit findings ledger

This file records app-lazygit-specific `[BLOCKED_BY_CORE]` items. The shared
`docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md` remains the cross-app index and is not
edited by the app-lazygit slice.

| ID | Status | Target | Summary |
|---|---|---|---|
| LAZYGIT-001 | [BLOCKED_BY_CORE] | app-lazygit / stdlib crypto | No SHA-1 digest or zlib deflate/inflate API exists. app-lazygit uses SHA-256 object ids and an uncompressed JSON-lines object database, so repositories are deterministic and self-contained but not byte-compatible with standard Git. |
| LAZYGIT-002 | [BLOCKED_BY_CORE] | app-lazygit / stdlib input | Input is line-oriented only; no raw key events or key-event API exists. TUI keys and commands must be typed and submitted with Enter, and control keys are entered as names such as `tab` or `backtab`. |
| LAZYGIT-003 | [BLOCKED_BY_CORE] | app-lazygit / stdlib terminal | No terminal-size, ioctl, or resize-signal API exists. The TUI renders at a fixed width and page size and cannot reflow on resize or query terminal rows and columns. |
| LAZYGIT-004 | [BLOCKED_BY_CORE] | app-lazygit / stdlib files | No `files.mkdir`, recursive directory creation, or temp-directory API exists. The repository root and fixture directories must exist before `init`, and tests create files only inside existing directories. |
| LAZYGIT-005 | [BLOCKED_BY_CORE] | app-lazygit / stdlib files | `files.read` is text-only and exposes no byte buffer or raw binary reader. app-lazygit stores UTF-8 text blobs and reports non-UTF-8 or binary content as unsupported instead of preserving arbitrary bytes. |
| LAZYGIT-006 | [BLOCKED_BY_CORE] | app-lazygit / CLI exit status | No process-exit or status-code API exists. `run_cli` returns `{ok: no, message: ...}` and `main` prints a descriptive error, but the process still exits 0, so automation must inspect output or the result record. |
| LAZYGIT-007 | [BLOCKED_BY_CORE] | app-lazygit / stdlib files | No `fsync`, `fdatasync`, or explicit flush API exists. Metadata rewrites and backups are ordered and rolled back on failure, but a successful save cannot force data to stable storage, so power-loss durability depends on OS writeback policy. |
| LAZYGIT-008 | [BLOCKED_BY_CORE] | app-lazygit / core concurrency | No atomic exclusive-create, file-locking, thread, or async API exists. The cooperative `.app-lazygit-lock` stores pid, token, and time and can reclaim stale or dead-owner locks, but a check-then-rename race remains between two processes. |

Slice 2 hardening added no new core-language blockers beyond these existing
crypto, input, terminal, file, exit-status, durability, and concurrency gaps. Atomic writes, backup
recovery, corrupt-record quarantine, cooperative locking, stale-lock
reclamation, reachability-based `gc`, expanded `fsck`, and the additional CLI
commands use only existing Redblue text, record, JSON, hashing, time, file, and
list APIs.

Power-loss durability remains limited by LAZYGIT-007's missing flush/fsync
surface: writes are ordered and rolled back on failure, but a successful call
cannot force data to stable storage. True exclusive-create and process locking
remain unavailable under LAZYGIT-008, so the pid/token/timestamp lock narrows
but does not remove the check-then-rename race between two processes.

One core semantic shaped the implementation: a function in an imported module
must be defined before it is called directly. `atomic_write_text`,
`load_repo_recovering`, the CLI helpers, and `run_cli` are therefore ordered
before their callers.

Slice 3 completion added no new `[BLOCKED_BY_CORE]` items. Save preflight now
validates tree, commit, parent, ref, indexed-blob, and detached-HEAD targets
before touching disk, while still permitting an unborn default branch for
tag-only repositories. Object loading rejects duplicate record ids, and object
metadata validation treats duplicates as repairable so `recover` can quarantine
them. Lock refresh and release remain token-owned and refuse replacement locks.
Backup recovery only restores primaries that validate, leaving invalid copies
untouched. `fsck`, `repair`, and `recover` emit JSON summaries, and `branch
--list`/`-l` lists branches without requiring a name. Coverage lives in
`tests/app-lazygit_slice3_completion_test.rbl`.

Slice 3 persistence hardening added no new `[BLOCKED_BY_CORE]` items. Branch
renames reuse the same ref and HEAD primitives as creation and checkout, so
they preserve commit ids and remain transactional under the cooperative lock.
Porcelain status is computed from the existing index/HEAD/work-tree maps.
Manual `backup` only refreshes `.bak` copies from validated primaries, which
means a corrupt live file cannot clobber a good snapshot; `backups` reports the
resulting state without mutating anything. Coverage lives in
`tests/app-lazygit_slice3_persistence_test.rbl`.
