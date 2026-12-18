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
| GIT-007 | [BLOCKED_BY_CORE] | app-git / stdlib files | No `lstat`, `readlink`, `realpath`, `is_symlink`, or canonical file-identity API exists. Directory symlinks are detected with a `path/..` listing probe, and relative file symlinks use a best-effort fail-closed rename probe outside the tree that is restored immediately; absolute symlinks and hardlink aliases remain undetectable, and the probe cannot be atomic against concurrent filesystem changes. |
| GIT-008 | [BLOCKED_BY_CORE] | app-git / stdlib files | No pre-read size, `stat`, or streaming-read API exists. Object database and index caps are enforced after `files.read` returns, so a very large or special-file target is fully read into memory before the 64 MiB guard rejects it; symlink refusal and special-file preflight remain bounded by GIT-007. |
| GIT-009 | [BLOCKED_BY_CORE] | app-git / stdlib files | No symlink-creation or chmod API exists. Checkout rejects `120000` symlink entries during whole-tree preflight so a link target is never silently written as a regular file, and keeps executable `100755` mode in the tree/index while writing ordinary work-tree text without changing filesystem permission bits. |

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
staging (`add`, `rm`, `reset`), transactional checkout rollback, staged commits
(`commit --staged`), and the `log --oneline`, `branch --show-current`,
`ls-tree --name-only`, `rev-parse --abbrev-ref`, and `count-objects` CLI forms.
The same slice completes the `diff` and `rev-list` CLI/API surface, including
work-tree, commit, and tree comparisons plus counted and limited traversal, and
`checkout -b BRANCH` with branch/HEAD rollback when a checkout fails. Bundle restore and
checkout rollback keep an in-memory copy of the previous metadata and rewrite it
if a later write fails, so they use only existing text, JSON, file, hashing, and
list APIs. They add no new `[BLOCKED_BY_CORE]` entries beyond GIT-001 through
GIT-006; true multi-file atomic commits and exclusive file creation remain
blocked by GIT-003 and GIT-004, and the token protocol narrows but does not
eliminate the documented create race.

Additional edge-case tests cover empty repositories, malformed and dead-owner
locks, torn-database repair followed by garbage collection, staged-commit
isolation from unstaged work-tree edits, checkout branch rollback, and
ref/HEAD/index corruption recovery. These use the same existing Redblue APIs
and add no new `[BLOCKED_BY_CORE]` entries.

Concurrency hardening now reads an installed lock back after the atomic rename
and reports failure when another writer's token won the race, so a mutating
command cannot claim success while running without its own lease. Bundle
validation additionally checks that `refs/heads/*` and a detached HEAD name
commits and that every index entry's object matches the type implied by its
mode. These checks reuse existing text, JSON, file, hashing, list, and time
APIs and add no new `[BLOCKED_BY_CORE]` entries beyond GIT-001 through GIT-006;
the read-back narrows but does not eliminate the documented cooperative-lock
race, which remains blocked by the lack of an exclusive-create primitive.

A further slice 3 production pass makes empty repositories portable: a bundle
with no objects and no refs may carry an unborn `refs/heads/*` HEAD, while a
non-empty bundle still rejects a HEAD that names no ref. Bundle versions must
match exactly, HEAD ref names are validated, branch creation (including
`checkout -b`) requires a commit target, `fsck` rejects a HEAD ref that points
at a non-commit, `cat-file` rejects extra operands and unknown options,
`rev-list` accepts `-n=`, and `rm` preflights directory collisions before
deleting any file. These checks reuse existing text, JSON, file, hashing, list,
and time APIs and add no new `[BLOCKED_BY_CORE]` entries beyond GIT-001 through
GIT-006.

A further slice 2 hardening pass rejects every control byte (not only newline,
tab, and carriage return) in tree entries, index paths, and branch/tag names,
validates index paths as canonical relative paths with no empty or dot
segments, rejects duplicate entries at index-write time, and keeps ordinary
names that merely contain two dots. `fsck` now reports duplicate ref records
and ref names outside `refs/`, and bundle validation walks every tree and commit
so a bundle cannot restore objects whose internal references are missing or of
the wrong type. These checks use only existing text, byte, JSON, file, list,
and hashing APIs and add no new `[BLOCKED_BY_CORE]` entries beyond GIT-001
through GIT-006.

A final slice 3 CLI-completeness pass resolves branch, tag, and `HEAD` names in
history, `diff`, `cat-file`, and `ls-tree`, validates staged-index objects
before `commit --staged` writes history, and lets `add` stage directories,
`./name` forms, trailing slashes, and `.`/`./` whole-tree reconciliation while
still rejecting `..` escapes. These reuse existing text, record, JSON, file,
hashing, list, and time APIs and add no new `[BLOCKED_BY_CORE]` entries beyond
GIT-001 through GIT-006.

Final review hardening consumes the persisted object index with validated
length/offset records and falls back to a full tolerant or strict scan for
stale or corrupt indexes, bounds `history`, `rev-list`, and `log` traversal
with explicit limits, validates ref/HEAD metadata consistently, and reports
lock-release/removal failures instead of claiming success. Checkout stale-file
pruning is limited to tracked paths inside the repository work tree so
untracked files and external checkout targets are preserved. These checks use
existing text, record, JSON, list, file, hashing, and time APIs and add only
GIT-007 and GIT-008 as new `[BLOCKED_BY_CORE]` entries; atomic exclusive lock
creation remains covered by GIT-004.
