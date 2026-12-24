# app-git findings ledger

This file records app-git-specific `[BLOCKED_BY_CORE]` items. The shared
`docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md` remains the cross-app index and mirrors
the app-git core blockers.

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
| GIT-009 | [BLOCKED_BY_CORE] | app-git / stdlib files | No symlink-creation or chmod API exists. Checkout rejects `120000` symlink and `100755` executable entries during whole-tree preflight so neither a link target nor an executable bit is silently lost, and keeps executable `100755` mode representable in trees/indexes. |
| GIT-010 | [BLOCKED_BY_CORE] | app-git / stdlib files | Core exposes path-based `path.lstat`, `path.realpath`, `path.same_file`, `files.open_lines`, `files.create_exclusive`, `files.read`, `files.delete`, and `files.rename` but no direct no-follow open handle, `openat`/`renameat`/`unlinkat`, directory-descriptor API, ownership/permission metadata, or handle-based `fstat`/read API. Metadata writes, checkout create/rename/unlink and lock quarantine rename/delete/restore anchor operations to verified parent directory descriptors obtained from `files.open_lines` and addressed through Linux `/proc/self/fd/N`. Regular/status reads reject kernel pseudo-file paths (`/proc`, `/sys`, `/dev`), revalidate the path immediately before open, open a handle, verify the opened descriptor's `/proc/self/fd/N` canonical-realpath and same-file identity before and after reading descriptor bytes, and fail closed on substitution or size mismatch. Because core still lacks `O_NOFOLLOW`/handle `fstat`, an open-time special-file/no-follow residual remains; repository roots are trusted only via an allowlist under the canonical working directory plus an explicit private single-user root operator contract because uid/gid/mode checks are unavailable, and capability reports remain `race_free: no`, `production_ready: no`, `release_blocked: yes`, `blocked_by_core: yes`. |
| GIT-011 | [BLOCKED_BY_CORE] | app-git / core concurrency | Core exposes no process-spawn, thread, signal, or shared-memory coordination primitives, so tests can exercise static symlink/non-regular fixtures and document the check-to-syscall TOCTOU window, but cannot deterministically run a concurrent attacker-loop race against path-based operations. The residual runtime race remains documented under GIT-010 and the capability report states `race_free: no`. |
| GIT-012 | [BLOCKED_BY_CORE] | app-git / core boolean operators | `and` and `or` evaluate both operands eagerly (no short-circuiting), so `while i < length(xs) and xs[i] ...` raises an out-of-bounds error at the final iteration and `ok is yes and result.obj.type ...` dereferences `nothing` on failure. app-git restructures bounds-guarded indexing and nullable record dereferences into nested control flow; callers cannot rely on short-circuit semantics as in other languages. |
| GIT-013 | [BLOCKED_BY_CORE] | app-git / stdlib files | Core exposes no `fsync`/directory sync, no atomic multi-file rename/generation pointer primitive, and no crash-safe compare-and-swap file operation. Restore stages canonical payloads and publishes a content-hashed journal that `open_repo()` uses to roll forward or reject tampered staging after process crashes, but power-loss durability of the journal and staged files and atomic switching of all repository metadata remain OS-writeback dependent. |
| GIT-014 | [BLOCKED_BY_CORE] | app-git / core constant-time primitives | Core exposes no bitwise operators, branchless select/conditional-move, constant-time byte-list equality, or constant-time memory primitive. `constant_time_text_equal()` converts bounded inputs to fixed 256-byte blocks using native NUL padding and folds validation/type/length flags into the accumulator before running a fixed comparison loop with no data-dependent branches, but input validation branches and block construction remain language/runtime timing residual. Oversized/malformed/non-text inputs are rejected (including multibyte inputs over 256 bytes) without truncating to a shared prefix and without short-circuiting the 256-byte comparison loop. | Bitwise ops, branchless select, and constant-time equality/memory APIs are unavailable; app-git compares fixed-length byte lists with arithmetic accumulation and documents the validation-branch residual. |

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
read-back verification error. A deterministic fault-injection seam exercised rollback at every metadata
stage during that review pass; the seam was later removed from production
exports by the review-23 hardening pass and rollback is now exercised through
real symlink fixtures.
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

The app-git path-safety hardening pass records one additional core blocker:
GIT-010 `[BLOCKED_BY_CORE]` — Core exposes `path.lstat`, `path.realpath`,
`path.same_file`, `files.create_exclusive`, `files.read`, `files.delete`, and
`files.rename` but no no-follow open handle, `openat`/`renameat`/`unlinkat`,
directory-relative descriptors, or handle-based `fstat`/read API. app-git
rejects symlinks and non-regular files before and after metadata reads, pins
each path's canonical `realpath` and parent-directory same-file identity before
reads, exclusive staging, canonical-path renames and deletes, verifies
regular-file size/content and parent identity before and after, and re-checks
lstat/same-file/ancestor state immediately before each syscall. Read paths
(lock/index/object/indexed reads) also fail closed on observable pre/post
lstat, canonical identity, or size/content changes. A local attacker who swaps
a path, parent directory, or leaf symlink in the remaining check-to-syscall
window can still redirect a path-based read, rename, or unlink before the
post-check runs because Redblue has no descriptor-anchored no-follow
operations. Full closure requires a no-follow open plus handle `fstat`/read API
and anchored `renameat`/`unlinkat`.

The review-13 hardening pass removes the duplicated module source: the single
canonical implementation lives at `src/modules/AppGit.rb` and `modules/AppGit.rb`
is a symlink to it, the legacy `.rb` test suite is ported to
`tests/app-git_test.rbl`, and the lower JSON preflight budget (4 MiB) rejects
oversized ref/index/bundle payloads before interpreted scans. Object-id checks
now validate the hex alphabet natively, and leases carrying the synthetic
fallback pid are treated as live/unknown with no start marker so stale or
forced reclaim can never evict them. These checks reuse existing text, regex,
JSON, file, list, hashing, and time APIs and add no new `[BLOCKED_BY_CORE]`
entries; the synthetic pid remains a placeholder under GIT-004.

The review-17 hardening pass removes the remaining generated Unicode NFC regex
preflights (`\pM+` alternations) and validates NFC with a linear UTF-8 scanner
over the canonical decomposition/composition and combining-class tables,
caching combining classes and decompositions per call; long starter segments
are still bounded by `MAX_NFC_SEGMENT_CP` and validated incrementally so
adversarial combining-mark floods cannot trigger regex backtracking or
quadratic list copies. Ancestor walks retain explicit fail-closed exits at
their depth caps (`proc_path_ancestors_safe` returns unsafe, `path_ancestor_unsafe`
returns unsafe, and `parent_directories` appends an empty failure marker), and
review17 tests a >4096-component path. Temp staging verification and atomic
write post-commit readback now use the bounded regular-file reader instead of
raw `files.read`, so pre/post symlink, canonical identity, ancestor, size and
content checks apply there too; the residual check-to-syscall race remains
documented under GIT-010. Direct character-indexed `text.slice` sites across
host/path/identity/object-index/proc-stat/CLI prefix parsing are covered with
multibyte boundary tests without changing working behavior.

The same pass audits the remaining raw metadata/lock/quarantine reads used by
lock release, forced lock removal, repository removal rollback, and bundle text
helpers, routing them through bounded regular-file reads so symlink,
non-regular-file, ancestor, and size limits apply there as well; review17 also
exercises object-store index healing, invalid object rejection, ref/index/tree
mutation validation, and symlinked-store refusal to confirm existing tests are
not masking failure paths.

Review 19 closed the remaining lock and ref-resolution review findings without
removing existing behavior. Lock acquisition already used
`files.create_exclusive`; the stale "cooperative lock (no O_EXCL)" comment was
corrected and `lock_protocol_capabilities()` now reports the real protocol
(`exclusive_create: yes`, `token_readback: yes`, `owner_checked_release: yes`,
`advisory_flock: no`, `blocker: GIT-004`). The advisory-lock gap is core-level:
`flock`/`fcntl` is unavailable, so a non-cooperating writer that ignores the
lock file cannot be excluded, but cooperating processes can no longer both
publish a lock. `resolve_ref` now detects a short name that matches both
`refs/heads/<name>` and `refs/tags/<name>` and fails closed with an explicit
ambiguity error instead of silently preferring the branch. Post-command global
option validation is now command-option-aware: values consumed by `-m`,
`--text`, `--target`/`-C`, `--entry`, `-n`/`--max-count`, `-p`, `--author`,
`--time`, `--tree`, `-d`/`-D`, `-m`/`--move`, and `--branch` may spell a global
option (for example `commit -m --repo`) while a genuine misplaced global option
is still rejected. Atomic writes additionally require the staged temp file to
live in the pinned destination parent. The residual check-to-rename window is
unchanged and remains GIT-010; `path_write_capabilities()` reports
`dirfd_rename: no` and `race_free: no` instead of claiming otherwise.

The review-20 hardening pass records the remaining filesystem boundary gap
under the existing GIT-010 `[BLOCKED_BY_CORE]` entry: core still has no
fd/dir-relative no-follow primitives (`openat`/`openat2`, `renameat`,
`unlinkat`, handle `fstat`), so path-based read/delete/create/rename cannot
close a swap-and-restore TOCTOU race by themselves. The bounded read, proc
read, temp cleanup, verified temp staging, and atomic write helpers revalidate
lstat/realpath/parent identity, size, and staged content around each
path-based effect; temporary injected boundary-swap test seams were removed
from production exports by the review-23 pass, and tests use real
symlink/non-regular fixtures while the capability record reports
`race_free: no` with explicit `dirfd_read`/`dirfd_delete`/`dirfd_rename`/
`no_follow_open` negatives.
CLI option parsing now honors `--` uniformly in post-command global-option
validation, `hash-object`, `gc`, `bundle`, and `restore` (and lock
classification agrees for `hash-object`/`gc`/`branch`/`tag`), so filenames
such as `--repo=file`, `--stale-lock-age=10`, and `-C` after `--` are command
data. Public `main_result`, `run_command_ex`, `run_command`, and
`command_requires_lock` validate malformed argv (nil, scalar, mixed-type
tokens) and return structured errors or fail-safe mutating classification
instead of throwing; `normalize_command_result` and lock-release failure paths
return fresh records instead of mutating caller-owned inputs.

The review-23 hardening pass removes all destructive fault-injection hooks and
`*_injected` exports from the production module: bounded reads, proc reads,
temp cleanup, verified temp staging, atomic write, repository removal, and
bundle restore now expose only production paths with no selector-driven
writes/deletes. Existing tests were rewritten to exercise the real production
paths using symlink/non-regular fixtures (including rollback through the
symlinked `bundle-rollback` refs fixture). Lock classification now shares the
`parse_hash_object_args` option model with `cli_hash_object` and fails closed
(`yes`) for malformed argv, unknown commands, and unknown options on
mutating-capable commands, so option aliases or parser drift cannot bypass the
repository lock. The path-based swap-and-restore TOCTOU residual remains
`[BLOCKED_BY_CORE]` under GIT-010, and the absence of concurrency primitives
for a real attacker-loop race test is recorded under GIT-011; the capability
report continues to state `race_free: no`.

The review-25 hardening pass closes the remaining review findings without
removing behavior. `parse_uint_text()` now accepts only canonical ASCII
decimal text (no signs, whitespace, leading zeros, exponents, fractional or
full-width digits) with a 16-digit bound before any numeric conversion, and
`proc_stat_pid()`/`proc_stat_start_time()`/`current_pid()` validate canonical
bounded values before use. Object-index offsets/lengths are range-checked
before arithmetic or byte slicing in both JSON and text forms. Tree validation
now enforces canonical sorted entry order and set-level duplicate/casefold/
path-prefix collisions in `object_valid()`, `tree_body()`, `write_tree()`,
`read_tree()` and `flatten_tree()`. CLI sanitizers validate text and cap types
with finite non-negative whole-number caps, defined zero output, and clamping
above `MAX_SANITIZE_CAP`. Repository metadata paths fail closed when a supplied
root exists but is not a non-symlink directory; ownership/permission checks
remain blocked by core lstat exposing only kind/size/is_symlink, and the
descriptor-level swap-and-restore TOCTOU and non-cooperating writer lock gaps
remain documented under GIT-010 and GIT-004 with `race_free: no`,
`owner_check: no` and `permission_check: no` in the capability report.
Adversarial end-to-end tests cover U+061C/U+13430 format controls, malformed
numeric index/proc records, duplicate/colliding/unsorted trees and symlink
swapping fixtures.

The review-24 hardening pass routes every exported serialization entry point
through the strict validators: `tree_body()` validates each mode/id/name with
`tree_entry_valid()` before emitting canonical bytes, and `commit_body()`
validates tree/parent SHA ids, identities and messages through `object_valid()`
before hashing or payload construction. Commit messages now use
`MAX_COMMIT_MESSAGE_BYTES` at the serializer boundary, and `format_identity()`
rejects fractional timestamps instead of silently flooring them. CLI
sanitization decodes complete UTF-8 code points and replaces C0/C1/DEL,
invalid sequences, Unicode format controls and bidi marks, closing the
first-byte-only escape that let U+009B/U+009D and bidi text reach a terminal.
Work-tree scanning now pins the root and each child directory/file with
canonical realpath plus parent snapshots, classifies each entry from one
`lstat`, requires canonical children to remain exact siblings under the pinned
parent, and revalidates snapshots after listing and reading. Ignored entries
share the `MAX_SCAN_FILES` budget and have an independent `MAX_SCAN_IGNORED`
cap, while warnings are bounded by `MAX_SCAN_WARNINGS`. The path-based
check-to-syscall residual remains `[BLOCKED_BY_CORE]` under GIT-010 because
core still exposes no no-follow descriptor or anchored directory operations.

Further review passes (25-29) close the remaining parser, Unicode and boundary
gaps without removing existing behavior. `parse_uint_text()` and all CLI
numeric options accept only canonical ASCII decimal text with safe-integer
bounds before conversion; JSON preflight rejects BOM prefixes, raw controls,
duplicate or escaped-equivalent keys, non-finite/huge numbers, truncated
documents and oversized bundle records linearly; bounded readers and
`text_exceeds_bytes()` fail closed for NaN, Infinity, negative, fractional or
non-number caps and validate the real UTF-8 byte stream. Unicode handling uses
a total table-driven NFC implementation with canonical combining-class
ordering, Hangul L/V/T composition and cached decomposition classes, so long
mark/jamo floods normalize linearly while the full invisible/variation-selector
set is rejected in names, refs, identities, locks and CLI output. Constant-time
token comparison pads both operands to a fixed 256-byte buffer before a fixed
iteration loop, and CLI sanitizer output is bounded by exact code-point caps.
These changes use existing text, JSON, file, hashing, list and time APIs and add
no new `[BLOCKED_BY_CORE]` entries beyond GIT-001 through GIT-011.

The final slice3 requeue regression pass canonicalizes `join_path()` so a
relative join strips redundant leading separators from its right operand and
never emits an embedded `//` segment that could defeat exact canonical path
comparisons, and adds direct regression coverage for nil/non-text path helpers,
UTF-8 byte-offset slicing, canonical safe-integer caps, `--` lock classification,
and structured `main_result` errors. These use existing text, file, list and
number APIs and add no new `[BLOCKED_BY_CORE]` entries.

The review-35 hardening pass fixes default `checkout(repo, id, nothing)` and
`restore_tree()` for absolute repository roots by recognizing the work-tree
root before absolute-target rejection; scopes `checkout_external()`
authorization to an explicit call parameter instead of mutating the
caller-owned repo record, so later plain checkout/restore calls stay confined;
and makes `safe_external_target_path()` return and checkout consume the
validated canonical `realpath` (with raw-to-canonical same-file verification)
rather than the raw CWD-relative spelling. Checkout stale-file deletion now
pins parent identity before/after removal, and the write path re-verifies
parent, canonical destination, and staged temp identity immediately before
`files.rename`. The residual pre-syscall check-to-use swap window still cannot
be eliminated with path-based `files.delete`/`files.rename`; core exposes no
dirfd-relative `openat`/`unlinkat`/`renameat` or `O_NOFOLLOW` primitives, so
full closure remains `[BLOCKED_BY_CORE]` under GIT-010.

The app-fix-189 requeue regression pass fixes a core-semantics flaw in
`bundle_checks_errors()`: `while bce_end < length(bce_sorted) and
bce_sorted[bce_end].key is bce_key` relied on short-circuit `and`, which
Redblue does not provide, and threw an out-of-bounds error on the final group
of every bundle reference check. The loop now guards indexing with an outer
bounds loop and explicit `break`, and `verify_repo()` nested checks avoid
eager `obj` dereferences after `read_object_lenient` failures. This is recorded
as GIT-012 `[BLOCKED_BY_CORE]`; regression tests cover empty, leading,
trailing, and mixed reference groups plus end-to-end bundle validation.

The app-fix-189 review-37..40 closure passes harden lock and checkout
transactions further: `refresh_lock()` now quarantines the existing lease and
reinstalls with exclusive-create plus token read-back, restoring the previous
lease on contention so a concurrent owner cannot be clobbered; stale takeover
compares the complete owner record via `lock_status_same_owner()` including
nested owner token/start fields and rejects missing/empty or non-canonical
start markers; `lock_status_with_proc()` validates non-text proc roots;
`restore_checkout_path()` and stale-file restoration re-pin parent and ancestor
identity around writes/unlinks; checkout refuses to overwrite untracked
work-tree files; whitespace in absolute paths is no longer trimmed away
(`strip_trailing_path_slashes()` strips only `/`); lock-token comparison keeps a
fixed iteration count for out-of-domain inputs; and caller-controlled ref text
in diagnostics is sanitized. Hot ASCII paths skip Unicode normalization scans
without changing non-ASCII behavior. The residual path-based check-to-syscall
race remains documented under GIT-004/GIT-010 `[BLOCKED_BY_CORE]`.

The review-40 follow-up closes the remaining findings honestly. Every lock
quarantine rename, restore, and deletion now passes an explicit
`lock_path_mutation_gate()` requiring a trusted non-shared repository root,
lock-namespace containment, non-symlinked leaf/ancestors, and pinned parent
plus full ancestor-chain snapshots revalidated before and after the path
syscall; the capability records (`path_write_capabilities()`,
`lock_protocol_capabilities()`, and `lock_path_mutation_capabilities()`) retain
the explicit threat model and `race_free: no` / `blocker: "GIT-010"` residual.
`lock_status_same_owner()` validates canonical owner records (including
legacy tokenless leases while requiring top-level/nested token presence and
value to agree) and compares every field plus both tokens through fixed-bound
comparisons without secret-dependent early exits. JSON bare-document
preflight now exhaustively tokenizes instead of stripping unknown characters,
rejecting mixed-case/malformed non-finite tokens and malformed literals with
the same linear bounds; `has_combining_mark()` fails closed on malformed UTF-8
and non-text inputs; `unicode_combining_class()` rejects NaN, Infinity,
fractional, and out-of-range code points before table lookup. The review-40
regression test uses behavioral assertions rather than source-text greps, and
all 74 app-git test files pass `ops-core/verify.sh app-git`.

The review-41 closure addresses the remaining bundle/parser/transaction
findings. `validate_bundle_text()` now rejects blank, whitespace-padded and
non-canonical object records, requires canonical field shapes for refs and
index entries, guards every parsed ref/index field with explicit text/type
checks (including index `type` vs mode consistency), and emits canonical
metadata structures; `restore_bundle_text_unlocked()` stages canonical
objects/refs/HEAD/index payloads, publishes a bounded restore journal with
content hashes, and rolls forward or validates staged payloads on
`open_repo()` so a process interrupted mid-restore cannot expose mixed
metadata generations. `commit_body()` rejects any explicit `type` that is not
`nothing` or `"commit"` (including non-text values), `parse_uint_text()`/
`parse_uint_text_bounded()` cap input length before accumulation, and
`run_command_ex()` preserves the command's actual `changed`/`applied` values
when lock release fails. The review-41 regression test covers canonical
bundle restore, malformed bundle field types, non-text commit types, bounded
numeric input, and interrupted restore journal roll-forward/tamper rejection.

Journal recovery assumes `atomic_write_text()`'s rename-based replacement is
visible after a process crash; guaranteeing power-loss durability of the
journal, staged payloads, and final rename ordering requires `fsync`/directory
sync and atomic multi-file generation switching that core does not expose.
That residual is recorded as `[BLOCKED_BY_CORE]` under GIT-013.

The review-42 hardening pass closes the remaining parser property-access and
journal edge cases. `parse_uint_text_limited()` now checks character length,
byte length, canonical alphabet/leading-zero shape, per-digit overflow and the
caller bound before each multiply/add, so huge leading-zero or decimal argv
strings fail closed before accumulation; `parse_uint_text_bounded()` delegates
to the same bound-aware path. Nested bundle validation now separates
`is_record`/`is_text` guards from field access for tree entries, tree entry ids,
canonical object and payload helpers, so malformed JSON records return invalid
bundle errors instead of throwing, and restore-journal validation splits
record/field checks before touching entry keys or hashes. Restore recovery also
accepts a target whose content already matches the journal hash even when its
staged copy is gone, while a missing stage for an unapplied target fails open
closed. Review-42 regression tests cover malformed nested bundle/journal records,
duplicate and escaped metadata JSON, oversized/overflowing decimal inputs,
partial journal recovery, and preservation of command `changed`/`applied`
values on lock-release failure. `ops-core/verify.sh app-git` passes all 76
test files.

The app-fix-189 review-43 closure addresses the remaining checkout and
validator findings. Non-root checkout targets (including `--target`
subdirectories and explicit external targets inside the work tree) are mapped
to their canonical work-tree-relative index prefix before overwrite
authorization, so differing untracked files under subdirectories are protected
and external targets without an owning index refuse conflicting overwrites.
Stale tracked-file deletion now fails closed before any work-tree or metadata
mutation because core exposes no descriptor-relative `unlinkat`/`O_NOFOLLOW`
primitive (GIT-010); tests assert the refusal and that the stale file and
metadata remain intact. Exported tree-entry validators use bounded
`text_exceeds_bytes()` checks with an O(1) character-count lower bound before
any `bytes_from_text` allocation, so oversized names and ids fail closed
without materializing byte lists. The checkout temp-install rename retains
pre/post pinned parent, ancestor-chain, destination and staged-temp identity
checks; true dirfd-relative `renameat`/`openat` closure remains unavailable in
core and is documented under GIT-010 `[BLOCKED_BY_CORE]`.

The app-fix-189 review-44/45 closure keeps the review-43 fixes and closes the
remaining exported-validator ordering and checkout-install trust gaps. Exported
`tree_entry_valid()`/`validate_tree_entry_strict()` now reject oversized names
and ids through bounded `text_exceeds_bytes()` checks before any trim or byte
conversion. At that review stage checkout stale tracked-file deletion was
fail-closed before any work-tree or metadata mutation because core exposes no
direct `unlinkat`/`O_NOFOLLOW` primitive (GIT-010); this was superseded by the
descriptor-anchored unlink/rename implementation in the review-46 closure below.
Checkout installation added an explicit `checkout_path_mutation_gate()` that
refuses targets outside an existing non-symlink directory under a trusted,
non-shared root and revalidates parent and full ancestor-chain identity; the
review-44/45 tests originally asserted the fail-closed gate and prefixed
non-root target protection. The review-46 closure updates those tests to assert
descriptor-anchored deletion and symlink/shared-root security properties
directly.

The app-fix-189 review-46 closure replaces the path-based metadata/checkout
write window with descriptor-anchored operations. `atomic_write_text_impl`,
checkout stale-file deletion, checkout installation, and anchored `remove_if_exists`
open the verified parent directory through `files.open_lines` and address child
entries via the stable `/proc/self/fd/N` directory descriptor; create_exclusive,
rename, unlink and readback therefore resolve relative to the pinned kernel
descriptor and reject symlinked leaves/ancestors and non-canonical directory
spellings, failing closed when descriptor inspection is unavailable. Checkout
stale tracked deletion is now functional and journaled for rollback rather than
permanently refusing deletions. `constant_time_text_equal()` rejects inputs by
character length before any `bytes_from_text()` materialization, and
`bundle_objects_string_oversized()` performs a bounded key-aware scan that
ignores textual `"objects"` inside string values and nested keys while still
reporting oversized top-level object records. The review-44/45 tests were
updated to assert actual deletion and symlink/shared-root security properties
instead of blocker-accepting capability flags; the new review-46 regression
suite covers huge constant-time inputs, key-aware oversized-bundle diagnostics,
and descriptor-anchored unlink refusal for symlink leaves. Path-based reads and
lock-quarantine mutation gates retain their documented GIT-010 residual.


The app-fix-189 review-49 closure eliminates the fixed shared-temp prefix
denylist in favor of an allowlist requiring repository roots to resolve
strictly beneath the canonical current working directory, rejecting arbitrary
outside roots not named in the old prefix list (ownership/mode checks remain
`[BLOCKED_BY_CORE]` under GIT-010). Regular and status file reads now open a
handle through `files.open_lines`, verify the descriptor's live
`/proc/self/fd/N` canonical-realpath and same-file identity against the pinned
pre-read path before reading descriptor bytes, and fail closed on substitution;
remaining open-time `O_NOFOLLOW`/handle-`fstat` gaps remain honestly documented
with `race_free: no`, `production_ready: no`, `release_blocked: yes`, and
`blocked_by_core: yes` under GIT-010. JSON preflight now counts commas, colons
and bracket delimiters into bounded structural-token budgets before bare-token
splitting or `to_number()`, rejecting multi-megabyte flat numeric arrays and
object floods without millions of numeric conversions. The review-49
adversarial tests cover non-denylisted outside roots, descriptor-verified read
substitution/symlink rejection, honest blocked capability fields, and flat
numeric array/object token-budget rejection.

The app-fix-189 review-50 closure hardens regular-file reads further without
claiming unavailable core guarantees. All ordinary anchored/regular read paths
now reject kernel pseudo-file trees (`/proc`, `/sys`, `/dev`) by logical and
resolved path, revalidate symlink/ancestor/regularity/size/identity immediately
before the path-based open, and verify the opened descriptor's live
`/proc/self/fd/N` identity, regularity and exact size after reading as well as
before; substitution or size mismatch fails closed with no payload returned.
Explicit CSPRNG and `/proc/<pid>/stat` process readers remain separate bounded
paths. `repository_trust_contract()` and capability records now expose
`read_pre_open_validation`, `read_post_read_identity_check`,
`kernel_pseudo_file_rejected`, `owner_permission_metadata_available: no`,
`private_root_contract_required: yes`, and fail-closed trust-decision fields
while keeping `owner_check: no`, `permission_check: no`, `race_free: no`,
`production_ready: no`, `release_blocked: yes`, `blocked_by_core: yes`,
`blocker: "GIT-010"`, and `core_blockers: ["GIT-004", "GIT-010"]` honest.
The review-50 adversarial tests cover pseudo-file read refusal, mismatched
descriptor realpath/size/symlink substitution, non-cooperating lock/guard
tampering and symlink write refusal, plus outside/shared/proc root trust
refusals; remaining `O_NOFOLLOW`/`fstat`/uid-gid-mode and kernel-lock gaps stay
documented under GIT-010/GIT-004 `[BLOCKED_BY_CORE]`.

The app-fix-189 review-51 closure addresses the remaining four review
findings. Work-tree scanning now performs descriptor-anchored directory
traversal and file reads through pinned `/proc/self/fd/N` directory handles
(`descriptor_child_dir_open()` / `descriptor_anchored_file_read()`), rejecting
symlinked leaves and ancestors before any bytes are returned instead of
rescanning pathnames. Default checkout preflight compares existing tracked
content against the old index blob and refuses to overwrite uncommitted tracked
modifications or delete dirty stale tracked files; explicit force paths
(`checkout_force()`, `checkout_external_force()`, `restore_tree_force()`, and
CLI `--force`/`-f`) are required to discard them. Lock parsing fails closed when
token or start ownership proof is missing, empty or malformed, and stale
reclaim/forced unlock require complete ownership proof. Exported
`codepoint_in_ranges()` validates every range row (sorted numeric finite
bounded scalar pairs) before indexing, and Unicode decomposition/NFC helpers
validate scalar code points and shapes so malformed inputs fail closed without
exceptions. The review-51 regression suite covers symlink scan refusal and
normal descriptor-anchored reads, dirty checkout/stale deletion refusal plus
force behavior, missing/empty lock proof rejection and valid dead-owner
reclaim, malformed range rows/code points/finite checks, and malformed NFC code
point lists. Remaining no-follow/fstat/uid-gid-mode, advisory-lock and
fsync/multi-file atomicity gaps stay documented honestly under GIT-004,
GIT-010 and GIT-013 with `production_ready: no`, `release_blocked: yes`, and
`blocked_by_core: yes`.

The app-fix-189 review-53 closure confines `hash-object` absolute path inputs
to the canonical repository work tree. Symlinked, missing, pseudo-file and
non-regular absolute inputs keep descriptive diagnostics (including the
existing `/dev/null` `non-regular` rejection), regular files outside the
canonical root are refused without being read or stored in `-w` mode, and
in-tree absolute paths are validated through the same safe-target/descriptor
read path as relative inputs. Constant-time token comparison was rebuilt on a
bounded text-block helper: accepted inputs are padded to exact 256-byte blocks
with native `text.pad` plus one `bytes_from_text` conversion, and non-text,
malformed, over-256-character or over-256-byte inputs are rejected without
prefix truncation and still run the complete 256-byte comparison loop; the
validation-branch residual is recorded as GIT-014 `[BLOCKED_BY_CORE]` because
core exposes no bitwise/branchless/constant-time primitives. Ordinary bounded
regular-file reads now pin the canonical parent directory descriptor and open
the leaf via `/proc/self/fd/N/<name>` before descriptor identity/size
verification, and capabilities/trust contract expose
`read_parent_descriptor_anchored: yes` while keeping
`read_open_nofollow: no`, `read_fstat_available: no`,
`owner_permission_metadata_available: no`, `race_free: no`,
`production_ready: no`, `release_blocked: yes`, `blocked_by_core: yes`, and
`blocker: "GIT-010"` honest under GIT-004/GIT-010. The review-53 regression
suite covers in-tree and outside absolute `hash-object`, `/dev/null`
rejection, 256/257-byte and multibyte token boundaries without prefix
truncation, malformed/non-text inputs, parent-descriptor anchored reads, and
honest capability/trust-contract fields.

The app-fix-189 review-54 closure anchors lock acquisition and lock status
reads to a pinned, verified parent directory descriptor
(`/proc/self/fd/N/<name>`), rejecting symlinked lock leaves and ancestors
without following them or returning target bytes. The descriptor-relative
acquisition path creates/verifies the installed payload and lock status reads
resolve through the pinned parent; capability and protocol records expose
`lock_acquisition_descriptor_relative: yes` and
`lock_status_descriptor_read: yes` while preserving the honest GIT-010
open-time no-follow/fstat residual and GIT-004 advisory-lock/cooperating-only
limitations (`race_free: no`, `production_ready: no`, `release_blocked: yes`).
If lock acquisition succeeds but leaving the mutation guard fails, the new
rollback path removes only a payload whose token still matches the acquired
token through the pinned quarantine/delete verification, so an acquisition
failure cannot leak our fresh lease or delete another owner's lock. The
review-54 regression suite covers symlink leaf/ancestor refusal for acquisition
and status reads, canonical descriptor-anchored acquisition/status/release,
and rollback cleanup versus foreign-owner preservation.

The app-fix-189 review-55 closure bounds `constant_time_text_block`
normalization to a fixed 257-character native `text.slice` probe before native
256-character padding and a single byte conversion, so oversized attacker
tokens no longer scale validation work with input size. Non-text values are
never stringified, and oversized/multibyte/malformed secrets still fold into
the exact 256-byte zero block and run the full fixed comparison loop. The
language-level type/length branch residual stays documented as GIT-014
`[BLOCKED_BY_CORE]`; the review-55 regression suite covers the zero-block
normalization, 256/257-byte and multibyte boundaries, NUL padding, and
non-text inputs.

The app-fix-189 review-56 closure hardens the guard-failure rollback path so
it validates the acquired token before attempting removal, re-acquires the
cooperative mutation guard to serialize rollback against other cooperating
writers, and tolerates malformed acquisition results without throwing or
disturbing another owner's lease. Descriptor-anchored lock status reads and
descriptor-relative acquisition now wrap pinned `/proc/self/fd/N` operations
in fail-closed error handling that always releases the pinned directory
handle and rolls back an unverified freshly created payload. The review-56
adversarial suite proves token-validated rollback, foreign-owner preservation,
bounded descriptor usage across repeated status/acquire/release cycles, and
constant-time rejection of NUL/newline/Unicode boundary secrets. Core-level
GIT-004, GIT-010 and GIT-014 remain `[BLOCKED_BY_CORE]` and are reported
honestly in capability records.

The app-fix-189 review-57 closure removes blocker-accepting assertions from
the newest review-53/review-54 suites and replaces them with adversarial
proofs of descriptor identity/size substitution refusal, untrusted root
rejection, symlinked lock status/acquisition refusal, malformed/oversized
token rejection without token bytes leaking, and existing-owner preservation
on failed acquisition. Post-install lock verification failures in
`acquire_lock_aged_locked()` now perform owner-token-matched rollback through
`rollback_unverified_acquired_lock_locked()` while the mutation guard is held,
so a failed readback or verification exception cannot leak a fresh lease and
cannot disturb a foreign replacement; a dedicated regression covers matching
token cleanup, foreign-owner preservation and invalid rollback tokens.
Constant-time boundary mutation tests cover first/last-byte differences,
NUL padding and over-domain Unicode secrets. Core-level GIT-004, GIT-010 and
GIT-014 remain documented `[BLOCKED_BY_CORE]` limits rather than completion
gates.
