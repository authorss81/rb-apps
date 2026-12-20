# app-git findings ledger

This file records app-git-specific `[BLOCKED_BY_CORE]` items. The shared
`docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md` remains the cross-app index and is not
edited by the app-git slice.

| ID | Status | Target | Summary |
|---|---|---|---|
| GIT-001 | [BLOCKED_BY_CORE] | app-git / stdlib files | No `files.mkdir` or recursive directory-creation API exists. `init` and `checkout` require the repository root and checkout target directory to exist, and tests create only files inside existing fixtures. |
| GIT-002 | [BLOCKED_BY_CORE] | app-git / stdlib crypto | No SHA-1 or zlib deflate/inflate API exists. app-git uses SHA-256 content ids and an uncompressed JSON-lines object database, so repositories are not byte-compatible with standard Git. |
| GIT-003 | [BLOCKED_BY_CORE] | app-git / stdlib files | No `fsync`, `fdatasync`, or explicit flush API exists. Object appends and atomic metadata rewrites recover from torn records after a process crash, but a successful call cannot force data to stable storage, so power-loss durability depends on OS writeback policy. |
| GIT-004 | [BLOCKED_BY_CORE] | app-git / core concurrency | Core exposes `files.create_exclusive`/`files.try_lock` but no portable pid/liveness API or atomic compare-and-unlink primitive. The cooperative lock now installs its payload with `files.create_exclusive`, detects dead/aged owners when `/proc` is available, and uses a positive placeholder pid with token-based ownership on non-Linux hosts, but stale takeover and refresh still have a check-then-unlink/rewrite window against concurrent writers. |
| GIT-005 | [BLOCKED_BY_CORE] | app-git / stdlib files | No binary-safe reader exists. Work-tree scanning calls `files.read` and therefore supports UTF-8 text blobs only; binary or invalid-UTF-8 files are reported as errors instead of being preserved byte-for-byte. |
| GIT-006 | [BLOCKED_BY_CORE] | app-git / CLI exit status | No process-exit or status-code API exists. `run_command` returns `{ok: no, message: ...}` and `main` prints a descriptive `Error: ...`, but the process still exits 0, so automation must inspect stderr or the result record. |
| GIT-007 | [BLOCKED_BY_CORE] | app-git / stdlib files | Core exposes `path.lstat`, `path.readlink`, `path.realpath`, and `path.same_file`, but no `openat`/directory-descriptor `O_NOFOLLOW` API. Symlink checks are now non-mutating `path.lstat` checks and detect dangling and absolute symlinks, but a check-then-open/rename race remains against concurrent filesystem changes and hardlink aliases still need `path.same_file` normalization. |
| GIT-008 | [BLOCKED_BY_CORE] | app-git / stdlib files | `path.lstat` exposes size and type, so repository metadata, object database/index, lock, bundle, checkout and work-tree reads now reject oversized or symlinked files before `files.read`; there is still no streaming/chunked read or fd-based open, so a file growing after the preflight check can still be fully read into memory before the post-read byte cap rejects it. |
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

The resumed hardening pass rejects full Unicode invisible/format characters,
combining marks, and non-NFC names at every tree/index/ref/HEAD/checkout
boundary, validates `/proc/<pid>/stat` from the last `)` so process names with
parentheses cannot forge a live lock owner, and makes bundle metadata reads
fail closed on symlinked or missing state. Tree-pointing tags now resolve to
their canonical tree id in `ls-tree` and `diff`, index paths and ids enforce
the same colon/length/control/NFC limits as tree entries, and `remove_repo`
rejects non-text or blank roots. These checks reuse existing text, JSON,
record, list, file, hashing, and time APIs and add GIT-009 for symlink
creation/chmod absence; absolute symlinks and hardlink aliases remain covered
by GIT-007, and no new core blockers were introduced beyond that entry.

A record-bound pass closes a silent data-loss path: `write_object` now rejects
an object whose serialized record exceeds `MAX_OBJECT_RECORD_BYTES` or would
push the database past `MAX_OBJECT_DB_BYTES`, because readers already skip such
records as corrupt and the previous code still reported success. Bundle
validation rejects oversized object records and non-text/oversized/control-laden
ref ids before restore writes them directly, and commit tree/parent ids are
bounded to the same `MAX_OBJECT_ID_BYTES` limit as tree and index entries.
These checks reuse existing text, JSON, record, list, file, hashing, and time
APIs and add no new `[BLOCKED_BY_CORE]` entries.

The review-hardening pass rejects Unicode/case-insensitive path collisions and
Windows device-name variants and 8.3 aliases, bounds bundle ref/index records,
fails closed on malformed or missing HEAD for mutating and validation paths,
rolls back checkout/HEAD changes on failure, refuses submodule entries, and
requires valid non-blank lock tokens for mutation ownership while reclaiming
stale/dead locks. Nested public mutations reuse the acquired lease token, and
a failed lock release is reported rather than hidden. These checks reuse
existing text, JSON, record, list, file, hashing, and time APIs; tokenless
active-lock reclamation and atomic lock/symlink guarantees remain covered by
GIT-004, GIT-007, and GIT-009, so no new blockers were added.

The fourth review pass makes `cli_commit` and `cli_reset` hold one top-level
repository lease across their read/write sequences, rejects surrounding
whitespace and newlines in HEAD for both runtime and `fsck` validation, reports
index-only staged edits and staged new files from `status`, and bounds commit
timestamps to the `time_format` range (`MAX_TIMESTAMP`) with a defensive
formatter fallback. `init` now publishes each metadata file atomically after a
fresh safety check and rolls back files it created if a later step fails, and
the relative-symlink probe no longer skips paths under `/tmp`. Absolute
symlinks, hardlink aliases, exclusive lock creation and true multi-file
transactions remain covered by the existing GIT-003, GIT-004, GIT-007, and
GIT-009 core blockers.

The app-fix-189 review pass derives lock ownership tokens from fresh
`uuid.generate()` CSPRNG entropy mixed with pid/time/path, compares all lease
tokens with a constant-time byte loop, and documents the lease as a
cooperative lock rather than an authentication boundary. Ref names, ref ids,
HEAD targets, tree entries and commit messages now pass centralized strict
schema validators; commit messages allow newline/tab text but reject terminal
escape, C0/C1, bidi and invisible control characters and are byte-bounded.
Bundle restore records each target in its rollback list before writing, restores
in reverse order, and includes the target whose write failed after a rename or
read-back verification error. A deterministic fault-injection seam exercises
rollback at every metadata stage without changing normal restore behavior.
These checks use existing UUID, text, byte, JSON, record, list, file, hashing,
and time APIs and add no new `[BLOCKED_BY_CORE]` entries; cooperative lock races,
symlink primitives, no fsync and true multi-file transactions remain GIT-003,
GIT-004, GIT-007 and GIT-009.

The CLI entry point now calls a structured `main_result` helper while `main`
keeps its historical nothing return, so successful canonical `rb run
src/app-git.rbl` invocations exit cleanly and failed commands raise their
deliberate assertion instead of dereferencing a nothing result on every run.
This reuses existing CLI result and option parsing APIs and adds no new
`[BLOCKED_BY_CORE]` entries.

Over-sized
object reads are now bounded in UTF-8 bytes rather than characters, tree,
commit, index, ref and bundle paths enforce total byte limits, and object-index
offsets are computed from on-disk UTF-8 byte lengths so multibyte records remain
addressable. Commit objects require lowercase 64-hex SHA-256 tree and parent
ids, the invisible-control table covers the remaining Unicode 15.1 `Cf`
format/bidi characters (including Egyptian Hieroglyph format controls and
musical formatting), and non-regular files (symlinks, FIFOs, sockets, devices,
directories) are rejected before metadata or work-tree reads and deletes.
Stale-lock takeover quarantines the previous payload instead of dropping it,
restoring quarantined files never clobbers a new owner, ref names reject dot
components and `.lock` suffixes per Git's `check-ref-format`, and `save_refs`
validates every record atomically. `unique_temp_path` mixes fresh entropy and
bounds its retry loop so temporary names stay unpredictable and finite.

The app-fix-189 final review pass replaces the mutating rename-based symlink
probe with non-mutating `path.lstat` checks (`path_appears_symlink`,
`path_entry_exists`), so repository and checkout paths below symlinked system
ancestors are not renamed or falsely rejected, and absolute/dangling symlinks
are detected directly. Lock payloads normalize unavailable `/proc` pids to a
positive placeholder so non-Linux leases remain valid and releasable, lock
installation uses `files.create_exclusive`, and stale-age reclamation fails
closed when `/proc` liveness probing is unavailable. Work-tree scanning now
warns about ignored hidden paths (for example `.env`), enforces the depth limit
before pushing a child, and counts directories toward the scan entry cap.
Pre-read `path.lstat` size caps guard untrusted reads, and history, rev-list,
status, diff, bundle, object and repair lookups use set-based indexes instead
of quadratic list membership scans.
