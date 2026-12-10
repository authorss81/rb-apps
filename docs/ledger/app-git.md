# app-git findings ledger

This file records app-git-specific `[BLOCKED_BY_CORE]` items. The shared
`docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md` remains the cross-app index and is not
edited by the app-git slice.

| ID | Status | Target | Summary |
|---|---|---|---|
| GIT-001 | [BLOCKED_BY_CORE] | app-git / stdlib files | No `files.mkdir` or recursive directory-creation API exists. `init` and `checkout` require the repository root and checkout target directory to exist, and tests create only files inside existing fixtures. |
| GIT-002 | [BLOCKED_BY_CORE] | app-git / stdlib crypto | No SHA-1 or zlib deflate/inflate API exists. app-git uses SHA-256 content ids and an uncompressed JSON-lines object database, so repositories are not byte-compatible with standard Git. |
| GIT-003 | [BLOCKED_BY_CORE] | app-git / stdlib files | No `fsync`, `fdatasync`, or explicit flush API exists. Object appends and atomic metadata rewrites recover from torn records after a process crash, but a successful call cannot force data to stable storage, so power-loss durability depends on OS writeback policy. |
| GIT-004 | [BLOCKED_BY_CORE] | app-git / core concurrency | No atomic exclusive-create, file-locking, thread, or async API exists. The cooperative lock records a JSON owner with pid and time, detects stale and unreadable locks, and can reclaim aged leases, but a check-then-rename race remains between two processes. |
| GIT-005 | [BLOCKED_BY_CORE] | app-git / stdlib files | No binary-safe reader or `stat`/size API exists. Work-tree scanning calls `files.read` and therefore supports UTF-8 text blobs only; binary or invalid-UTF-8 files are reported as errors instead of being preserved byte-for-byte. |
| GIT-006 | [BLOCKED_BY_CORE] | app-git / CLI exit status | No process-exit or status-code API exists. `run_command` returns `{ok: no, message: ...}` and `main` prints a descriptive `Error: ...`, but the process still exits 0, so automation must inspect stderr or the result record. |

Slice 2 hardening added no new core-language blockers beyond these existing
file, crypto, concurrency, and exit-status gaps. Repair, durable rewrite
ordering, validated indexes, tree-depth limits, control-character rejection,
stale-lock reclamation, and the expanded CLI use only existing Redblue text,
record, JSON, hashing, time, and file APIs.

One core semantic shaped the implementation: a function in an imported module
must be defined before it is called directly, so `build_tree`, `atomic_write_text`,
`index_entry_valid`, the CLI helpers, and `run_command_ex` are ordered before
their callers.


Slice 2 hardening also added deep object-reference verification to `fsck`,
reachability-based `gc`, lightweight `refs/tags/*` support, and automatic
reclaim of locks whose owner pid is no longer alive. These use only existing
Redblue text, record, JSON, hashing, time, file, and list APIs, so they add no
new `[BLOCKED_BY_CORE]` entries beyond GIT-001 through GIT-006.

Further edge-case hardening detects duplicate object records in `fsck`, rejects
branch refs and detached HEAD values that do not name commits, prevalidates a
whole checkout before writing any file, and makes branch/tag name collisions
explicit. Mutating repair commands now honour the cooperative lock, while
read-only listings remain lock-free, and read-only CLI commands reject
unexpected arguments. All of this uses existing Redblue APIs and adds no new
core blockers.

Slice 3 hardening adds token-owned repository leases, lease refresh, safe
release, portable JSON bundles with preflight validation and rollback, index
staging (`add`, `rm`, `reset`), transactional checkout rollback, and the
`log --oneline`, `branch --show-current`, `ls-tree --name-only`,
`rev-parse --abbrev-ref`, and `count-objects` CLI forms. Bundle restore and
checkout rollback keep an in-memory copy of the previous metadata and rewrite it
if a later write fails, so they use only existing text, JSON, file, hashing, and
list APIs. They add no new `[BLOCKED_BY_CORE]` entries beyond GIT-001 through
GIT-006; true multi-file atomic commits and exclusive file creation remain
blocked by GIT-003 and GIT-004, and the token protocol narrows but does not
eliminate the documented create race.
