# app-git

A small, content-addressable Git-style object store written in pure Redblue. It
stores blobs, trees, and commits, keeps named refs and a HEAD, walks first-parent
history, compares a work tree with HEAD, and checks commits out into an existing
directory.

The implementation uses SHA-256 content ids and an append-only JSON-lines object
database. It is intentionally not byte-compatible with standard Git because
Redblue does not expose SHA-1 or zlib compression.

## Features

- Deterministic SHA-256 ids for blobs, trees, and commits.
- Deduplicated append-only object storage with content verification on read.
- Canonical, name-sorted trees with nested path support.
- Commits with a tree, zero or more parents, author/committer identity, message,
  and timestamp.
- Named refs under `refs/heads/*`, detached HEAD support, branch creation, and
  first-parent history.
- Work-tree commits that build a tree from the filesystem and update HEAD.
- `status` reporting modified, missing, and untracked paths, with a
  `--porcelain` machine-readable mode.
- Checkout of a commit or tree into an existing directory. Every entry is
  validated before any file is written, so a broken tree cannot leave a partial
  checkout behind. The default checkout refuses to overwrite uncommitted tracked
  modifications or delete dirty stale tracked files; calls that explicitly
  intend to discard them must use `checkout_force()`/`checkout_external_force()`
  or the CLI `--force`/`-f` flag.
- Crash recovery: `repair` and `fsck --repair` drop torn or corrupt object
  records, remove duplicate records, and keep every valid object.
- Deep `fsck` verification of tree entries, commit trees and parents, duplicate
  object records, duplicate or out-of-tree ref names, HEAD, and index entries,
  including object-type matching for tree entries, index entries, branch refs,
  and detached HEAD.
- `gc` (also `prune`) removes objects unreachable from refs, HEAD, and the
  index. `gc --dry-run` reports what would be removed without writing.
- Lightweight tags under `refs/tags/*` with creation, listing, resolution, and
  deletion, duplicate-name protection, and no shadowing of branch or exact
  object-id resolution.
- Branch creation and renaming reject duplicate names, same-name renames are
  safe no-ops, the current branch cannot be deleted, and creating a branch
  (including with `checkout -b`) requires a commit target so a tree or blob
  can never become a branch tip.
- A repository lock with a JSON owner record, per-acquisition owner tokens,
  stale-lease detection, dead-owner recovery, lease refresh, safe release, and
  `--stale-lock-age` automatic reclaim. All mutating commands, including
  `repair` and `fsck --repair`, honour the lock; read-only commands such as
  `branch --list`, `tag --list`, and plain `fsck` stay lock-free. A process can
  only release or refresh the exact lease it acquired, so a reclaiming writer is
  never unlocked by the previous owner. Acquisition installs the lease with
  `files.create_exclusive` (O_CREAT|O_EXCL), reads the installed lease back, and
  fails clearly unless its own token is present, so two cooperating writers
  cannot both acquire and a mutating command never reports success while running
  without its own lock. Lock parsing fails closed when the owner token or
  process start marker is missing, empty or malformed, so stale reclaim and
  forced unlock require complete ownership proof. Core exposes no
  `flock`/`fcntl` advisory lock, so a process that ignores the lock file is out
  of scope (GIT-004).
- Portable JSON bundles (`bundle`/`restore`) that capture objects, refs, HEAD,
  and the index. Restore validates every object, ref, HEAD, and index entry
  before writing, including deep tree/commit reference checks, type matching for
  branch refs, detached HEAD, and index modes, refuses non-empty repositories
  unless `--force` is strictly the boolean `yes`, and rolls back already-written
  metadata if a later write fails. Empty repositories round-trip through an
  unborn `refs/heads/*` HEAD, bundle versions must match exactly, and malformed
  HEAD ref names are rejected instead of being installed.
- Index staging with `add`, `rm`, and `reset`, including `add --all` work-tree
  reconciliation and `rm --cached` index-only removal. `add` also accepts
  directories recursively, `./name` forms, trailing slashes, and `.`/`./` as
  whole-tree reconciliation, while still rejecting `..` escapes. Index paths are
  validated as canonical relative paths: absolute paths, empty or dot segments,
  control characters, and duplicate entries are rejected, while ordinary names
  such as `notes..txt` remain valid. `rm` preflights every directory collision
  before deleting anything, so a bad path cannot leave the work tree half-removed.
- Object and ref names reject every control byte, not only newline and tab, and
  duplicate ref records are surfaced by `fsck` instead of being silently
  resolved to the first entry. Author and committer identity fields enforce the
  same NFC, invisible/bidi-control and boundary-combining-mark policy as paths
  and refs so persisted commit headers cannot spoof display.
- Transactional checkout: every target is validated before writing, directory
  collisions are rejected up front, and a write failure restores overwritten
  files and removes newly created ones. `checkout -b BRANCH` creates and
  switches to a branch, rolling the branch and HEAD back if the checkout fails.
- Staged commits with `commit --staged` (also `--index`), which builds a commit
  from the saved index instead of rescanning the work tree.
- `diff` between commits, trees, or the work tree, with `--name-only` and
  `--name-status` modes, and `rev-list` traversal with `--count`, `-n`, and
  `--max-count` limits.
- A line-oriented CLI for scripting and manual inspection, including
  `log --oneline`, `branch --show-current`, `ls-tree --name-only`,
  `rev-parse --abbrev-ref`, and `count-objects`, with strict operand validation
  for `cat-file` and both `-n=`/`--max-count=` limits on `rev-list`. History,
  `diff`, `cat-file`, and `ls-tree` also accept branch, tag, and `HEAD` names
  directly. `commit --staged` validates that every saved index object exists and
  matches its mode before writing history, so a corrupted index cannot create a
  dangling commit.
- Empty-repository reads (`status`, `log`, `diff`, `refs`, `fsck`, and
  `count-objects`) stay coherent before the first commit, and malformed or
  dead-owner locks are reported and recoverable without touching valid data.

## Layout

- `src/app-git.rb` - single canonical Redblue entry point; invokes the CLI and
  turns a failed result into a nonzero process status via a non-spoofable
  boolean assertion.
- `src/app-git.rbl` - compatibility symlink to `src/app-git.rb` for existing
  `.rbl` runner invocations; there is only one entry-point implementation.
- `src/modules/AppGit.rb` - single canonical source for the full object store,
  trees, commits, refs, HEAD, checkout, status, history, repair, locking, and
  CLI module. `modules/AppGit.rb` is a symlink to it so `import AppGit` resolves
  from both the project root and `src/` without a duplicate implementation.
- `tests/app-git_test.rbl` - deterministic unit and integration tests.
- `tests/app-git_hardening_test.rbl` - persistence, repair, locking, CLI
  completeness, and edge-case tests.
- `tests/app-git_slice2_test.rbl` - deep integrity, duplicate detection,
  garbage collection, dead lock recovery, tags, checkout preflight, branch/tag
  name guards, and further CLI edge-case tests.
- `tests/app-git_slice2_hardening_extra_test.rbl` - whole-byte control
  character rejection, canonical index path checks, duplicate index entries,
  deep bundle reference validation, duplicate/out-of-tree ref detection, and
  `init` arity.
- `tests/app-git_slice3_test.rbl` - lock tokens and lease refresh, bundle
  export/restore validation and rollback, index staging, checkout collision
  preflight, and the expanded CLI surface.
- `tests/app-git_slice3_hardening_edgecases_test.rbl` - diff/rev-list,
  `commit --staged`, `checkout -b` rollback, empty-repository reads,
  torn-database repair/gc, lock recovery, and ref/HEAD/index corruption tests.
- `tests/app-git_slice3_concurrency_bundle_test.rbl` - on-disk lease ownership
  verification, aged-lease reclaim through the CLI, and bundle type validation
  for branch refs, detached HEAD, and index entries.
- `tests/app-git_slice3_production_hardening_test.rbl` - empty-repository
  bundle round-trips, strict bundle versions and HEAD refs, `cat-file` operand
  checks, non-commit branch guards, `rev-list -n=` limits, fsck HEAD typing,
  and transactional `rm` preflight.
- `tests/app-git_slice3_ref_resolution_edgecases_test.rbl` - branch/tag/HEAD
  resolution for history, diff, cat-file, and ls-tree; staged-index object
  validation; and recursive/dot-path `add` staging.
- `tests/app-git_slice2_requeue_edges_test.rbl` - direct reachability/gc,
  index list editing, command-result helper, `version`/`usage`/`main`, wrong
  object-type read, invalid ref/HEAD write, diff specifier, and empty-bundle
  edge cases.
- `tests/app-git_resume_hardening_test.rbl` - dangling/relative symlink
  detection, repository metadata name rejection, strict padded-HEAD bundle
  validation, and symlink-safe `rm`.
- `tests/app-git_final_hardening_test.rbl` - Unicode invisibles/marks/NFC
  name boundaries, fail-closed bundle metadata reads, `/proc` stat parsing
  with parenthesized process names, and branch rename HEAD retargeting.
- `tests/app-git_resumed_fixes_test.rbl` - tree-pointing tag resolution in
  `ls-tree`/`diff`, index path/id validation parity with trees, and blank-root
  `remove_repo` safety.
- `tests/app-git_record_bounds_test.rbl` - oversized object records are
  rejected before append (database stays readable), bundle restore rejects
  oversized records, and commit/bundle ref ids obey tree-entry length and
  control-character limits.
- `tests/app-git_review3_fix_test.rbl` - Unicode/case-insensitive tree and
  index collisions, Windows device/8.3 alias rejection, bundle ref/index
  bounds, malformed HEAD fail-closed rollback, submodule checkout refusal,
  and public mutator lock ownership/reclamation.
- `tests/app-git_review4_fix_test.rbl` - padded HEAD rejection across runtime
  and `fsck`, index-aware `status` staging, bounded commit timestamps,
  top-level `commit`/`reset` leases, and atomic `init` rollback.
- `tests/app-git_review5_hardening_test.rbl` - strict UTF-8 text validation,
  bounded ref names, Unicode fold-collision rejection, fail-closed object
  serialization, symlink-safe temp staging, and lock liveness reporting.
- `tests/app-git_fix189_review_findings_test.rbl` - adversarial bounded/depth
  JSON parsing, escaped blob round-trips, oversized lock quarantine restoration,
  true NFC acceptance of normalized Indic names, and full Unicode case-folding
  collision rejection.
- `tests/app-git_review6_fix_test.rbl` - CSPRNG lock tokens and constant-time
  comparisons, strict ref/HEAD/tree/commit-message schema validation that
  rejects terminal control injection, and reverse-order bundle restore
  rollback including a failed write after its rename side effect.
- `tests/app-git_main_result_test.rbl` - structured `main_result` CLI option
  parsing, failure results, and the historical nothing-returning `main` API.
- `tests/fixtures/` - work-tree, checkout, hardening, and repository fixtures.
- `tests/app-git_scan_lock_edgecases_test.rbl` - non-mutating lstat symlink checks, hidden-path scan warnings, scan depth boundary, oversized lock metadata rejection, non-Linux lock pid fallback, and set-indexed history/rev-list/status/bundle behavior.
- `tests/app-git_slice3_requeue_hardening_test.rbl` - direct edge and failure coverage for exported path, lock, object, tree, commit, ref, index, scan, formatting, bundle, CLI, persistence, and lifecycle helpers.
- `tests/app-git_fix189_hardening_test.rbl` - raw `content_hash` versus framed object-id contract, total path byte caps, unpredictable temp ownership checks, and safe-integer boundaries.
- `tests/app-git_fix189_review2_hardening_test.rbl` - lowercase SHA-256 commit tree/parent ids, complete Unicode format-control rejection, non-regular file rejection for metadata and work-tree reads, and quarantined stale-lock takeover.
- `tests/app-git_fix189_final_test.rbl` - byte-accurate object-index offsets for multibyte records, bounded unique temporary names, and Unicode tree round-trips.
- `tests/app-git_slice5_review_hardening_test.rbl` - Git-compatible `.lock`/dot ref-name rules, atomic `save_refs` validation, duplicate-ref rejection in `load_refs`/fsck, and bundle ref-name validation.
- `tests/app-git_fix189_review13_final_test.rbl` - lowered JSON scan budget rejection, explicit unterminated-string edge cases, synthetic fallback-pid lock non-reclamation, and native object-id validation.
- `tests/app-git_fix189_review17_hardening_test.rbl` - linear table-driven NFC flood hardening, fail-closed ancestor depth caps, multibyte coverage for direct character slices, and bounded read/temp/write residual checks.
- `tests/app-git_fix189_review19_hardening_test.rbl` - exclusive lock publication and owner-checked release, ambiguous branch/tag fail-closed resolution, global-option-looking command values, and symlinked-parent write refusal with capability reporting.
- `tests/app-git_fix189_review24_final_hardening_test.rbl` - complete UTF-8 C1/bidi CLI sanitization, strict exported tree/commit serializers, fractional-identity rejection, and pinned work-tree scans with bounded ignored/warning accumulation.
- `tests/app-git_fix189_review25_hardening_test.rbl` - complete Unicode Cf sanitization/validation, strict numeric parsers for index/proc data, sanitizer cap validation, set-level tree collision/order checks, and adversarial filesystem-boundary coverage.
- `tests/app-git_fix189_review26_hardening_test.rbl` - linear oversized-bundle preflight, exact streaming CLI sanitizer caps, and rollback that preserves missing metadata files.
- `tests/app-git_fix189_review27_hardening_test.rbl` - fail-closed byte limits for invalid/NaN/Infinity caps, explicit option-presence sentinels for empty CLI operands, and strict write-tree token parsing.
- `tests/app-git_fix189_review28_hardening_test.rbl` - strict bounded integer syntax for every CLI numeric option, BOM/control/duplicate-key/non-finite JSON rejection, fixed-iteration token comparison, complete invisible/variation-selector coverage, and object-id syntax.
- `tests/app-git_fix189_review29_hardening_test.rbl` - finite-only byte/size caps, real UTF-8 byte validation, total long-text NFC normalization with Hangul L/V/T composition and linear canonical mark ordering, and padded constant-time token comparison.
- `tests/app-git_fix189_review30_hardening_test.rbl` - confusable separators rejected uniformly in refs/HEAD, external checkout targets isolated from metadata, and bounded namespace handling.
- `tests/app-git_fix189_review31_main_result_lock_test.rbl` - top-level help/version flags reach dispatch and unknown commands fail before repository opening or lock acquisition.
- `tests/app-git_fix189_review32_hardening_test.rbl` - linear quote-split JSON preflight on large floods, unified Windows reserved-name aliases, and non-short-circuiting constant-time token equality.
- `tests/app-git_fix189_review33_hardening_test.rbl` - fail-closed lock reclaim preserves live owners, handles malformed/reused/clock-skewed probe states, and validates lock metadata.
- `tests/app-git_fix189_review34_hardening_test.rbl` - absolute work-tree targets, metadata isolation for subdirectory exports, duplicate parent rejection, and rev-list queue deduplication.
- `tests/app-git_fix189_review35_hardening_test.rbl` - default checkout target accepts absolute roots, external authorization scoped to `checkout_external()`, and pinned stale-removal behavior.
- `tests/app-git_fix189_review36_hardening_test.rbl` - strict bundle format, cumulative work-tree memory budgets, SHA-256 index ids, and flat-index prefix collision rejection.
- `tests/app-git_fix189_review37_hardening_test.rbl` - lock refresh quarantine-and-exclusive-install, checkout rollback ancestor re-pinning, untracked-file protection, and ref diagnostic sanitization.
- `tests/app-git_fix189_review38_hardening_test.rbl` - atomic metadata writes fail closed on post-commit verification failure and restored lock installation pins the full ancestor chain.
- `tests/app-git_fix189_review39_hardening_test.rbl` - malformed-number range predicates fail closed, token comparison keeps a fixed loop, and lock start markers are validated.
- `tests/app-git_fix189_review40_hardening_test.rbl` - stale takeover compares every owner field including nested token with canonical validation, and lock-path mutations pass explicit mutation gates.
- `tests/app-git_fix189_review41_hardening_test.rbl` - bundle restore re-serializes metadata canonically, rejects malformed records, and journals staged payloads for roll-forward recovery.
- `tests/app-git_fix189_review42_hardening_test.rbl` - malformed nested bundle/journal records fail closed without property-access exceptions and integer parsing rejects over-length/overflow inputs.
- `tests/app-git_fix189_review43_hardening_test.rbl` - non-root checkout targets protect conflicting untracked files through their work-tree index prefix, stale deletion uses descriptor-anchored unlink, and exported tree-entry validators bound allocation before byte conversion.
- `tests/app-git_fix189_review44_hardening_test.rbl` - stale tracked deletion removes stale files through descriptor-anchored unlink and updates the work tree/index, and subdirectory plus in-tree external targets enforce prefix-aware untracked-file protection.
- `tests/app-git_fix189_review45_hardening_test.rbl` - checkout path mutation gate rejects shared and symlinked targets, descriptor-anchored writes refuse symlink leaf/ancestor escapes, and exported validators reject oversized multibyte input before byte materialization.
- `tests/app-git_fix189_review46_hardening_test.rbl` - constant-time comparison rejects huge inputs before byte conversion, oversized-bundle key scanning ignores string values and nested keys, and descriptor-anchored unlink refuses symlink leaves.
- `tests/app-git_fix189_review51_hardening_test.rbl` - descriptor-anchored work-tree scanning rejects symlink leaves/ancestors without leaking outside bytes, checkout refuses dirty tracked overwrites and dirty stale deletions unless explicit force is used, lock ownership proof fails closed on missing token/start markers, and exported range/NFC validators reject malformed rows and code points without exceptions.
- `tests/app-git_fix189_review52_hardening_test.rbl` - descriptor-anchored scan/checkout/rollback and lock-proof edge hardening with symlink-swap fixtures and honest core-blocker capability reporting.
- `tests/app-git_fix189_review53_hardening_test.rbl` - absolute `hash-object` paths are confined to the canonical work tree (including `-w`), multibyte constant-time token overflow is rejected without prefix truncation, and ordinary bounded reads open relative to a pinned parent directory descriptor while keeping `O_NOFOLLOW`/`fstat`/owner gaps honestly reported.
- `redblue.manifest` / `rb.toml` - project metadata.

## Run

From `apps/app-git`:

```sh
rb run src/app-git.rbl init .
rb run src/app-git.rbl hash-object -w README.md
rb run src/app-git.rbl cat-file -p <blob-id>
rb run src/app-git.rbl write-tree --entry 100644 README.md <blob-id>
rb run src/app-git.rbl ls-tree -r <tree-id>
rb run src/app-git.rbl commit -m "Initial commit" --author "Ada <ada@example.test>"
rb run src/app-git.rbl log -n 5
rb run src/app-git.rbl status --porcelain
rb run src/app-git.rbl repair
rb run src/app-git.rbl checkout <commit-id> --target /tmp/checkout
rb run src/app-git.rbl add --all
rb run src/app-git.rbl bundle /tmp/repo.bundle.json
rb run src/app-git.rbl restore /tmp/repo.bundle.json --force
```

Use `--repo DIR` (or `--repo=DIR`) or `-C DIR` before the command to choose the
repository root. Use `--stale-lock-age SECONDS` with a mutating command to
reclaim a lock whose recorded time is older than that many seconds.
When the root is an existing directory, metadata is stored inside it as
`.app-git-objects`, `.app-git-refs`, `.app-git-head`, and `.app-git-index`. When
the root does not exist yet, the same names are appended to it (for example
`<root>.app-git-objects`).

Relative `--target` paths are anchored inside the repository work tree by default; an explicit external checkout directory must be named relative to the caller's working directory with a path containing `/` or (for legacy callers) as an existing directory outside the work tree. Single-segment relative targets such as `sub` always resolve under the work tree and never against the process CWD. Checkout also enforces a cumulative content byte budget before writing.

The repository root and any checkout target must already exist because Redblue
has no directory-creation API.

## CLI commands

| Command | Description |
| --- | --- |
| `init [DIR]` | Create the repository metadata files. |
| `hash-object [-w] [--text TEXT] FILE` | Hash a file or literal text as a blob, optionally storing it. |
| `cat-file [-t\|-s\|-p\|-e] ID` | Show an object's type, size, or formatted content, or check that it exists. |
| `write-tree [--entry MODE NAME ID]...` | Build and store a tree from entries. |
| `ls-tree [-r] [--name-only] ID` | List a tree, recursively with `-r`, or only its names. |
| `ls-files` | List the saved index. |
| `add [-A\|--all] [PATH...]` | Stage work-tree files in the index. |
| `rm [-c\|--cached] PATH...` | Remove paths from the index and optionally the work tree. |
| `reset [PATH...]` | Reset the index from HEAD, or just the named paths. |
| `commit-tree TREE [-p PARENT]... -m MESSAGE [--author WHO] [--time SECONDS]` | Create a commit without moving HEAD. |
| `commit -m MESSAGE [--author WHO] [--time SECONDS] [--tree ID\|--staged]` | Commit the work tree, a supplied tree, or the saved index and move HEAD. |
| `log [ID] [-n COUNT] [--oneline]` | Show first-parent history from HEAD or `ID`, optionally limited or summarized. |
| `rev-list [ID] [-n COUNT] [--count]` | List commits reachable from HEAD or `ID`, optionally counted or limited. |
| `checkout [ID] [-b BRANCH] [--target DIR]` | Write a commit or tree into an existing directory, optionally creating and switching to a branch. |
| `status [--porcelain]` | Compare HEAD with the work tree. |
| `diff [FROM [TO]] [--name-only\|--name-status]` | Compare the work tree with HEAD, or compare two commits/trees. |
| `stats`, `count-objects` | Show object database counts. |
| `fsck [--repair]` | Verify integrity, or repair torn/duplicate object records first. |
| `repair` | Drop corrupt and duplicate object records while keeping valid objects. |
| `gc [--dry-run]` | Remove objects unreachable from refs, HEAD, and the index. |
| `bundle PATH` | Write objects, refs, HEAD, and index to a portable JSON bundle. |
| `restore PATH [--force]` | Validate and restore a portable bundle into the repository. |
| `lock` | Show the lock path, owner pid, token, age, validity, and staleness. |
| `unlock [--force]` | Remove a stale or dead-owner repository lock file; malformed, oversized or tokenless locks require `--force`. |
| `refs` | List refs and HEAD. |
| `branch [NAME]` | List branches or create one at HEAD. |
| `branch -d NAME` | Delete a branch (the current branch is protected). |
| `branch -m OLD NEW` | Rename a branch and retarget HEAD when it named the old branch. |
| `branch --show-current` | Print the current branch name, or nothing when detached. |
| `tag [NAME [ID]]` | List tags or create a lightweight tag at HEAD or `ID`. |
| `tag -d NAME` | Delete a tag. |
| `rev-parse [--short] [--verify] [--abbrev-ref] NAME` | Resolve a ref, branch, HEAD, or object id. |
| `version` | Print the app-git version. |
| `help` | Show usage. |

## Module API

```redblue
import AppGit

set opened to AppGit.init("repo")
if opened.ok is no then
    console.error(opened.message)
else
    set repo to opened.repo

    set blob to AppGit.write_blob(repo, "hello\n")
    set tree to AppGit.write_tree_from_files(repo, [
        {path: "hello.txt", content: "hello\n"}
    ])
    set commit to AppGit.write_commit(repo, tree.id, [], "Ada <ada@example.test>", "first", 1000)
    AppGit.update_head(repo, commit.id)

    set status to AppGit.status(repo)
    set history to AppGit.history(repo, nothing)
    set checked_out to AppGit.checkout(repo, commit.id, "checkout")
end
```

Important functions:

| Function | Result |
| --- | --- |
| `init(root)` | `{ok, repo, created, message}` |
| `open_repo(root)` | `{ok, repo, message}` |
| `remove_repo(root)` | Deletes repository metadata files. |
| `write_blob(repo, content)` | `{ok, id, size, created, message}` |
| `read_blob(repo, id)` | `{ok, id, content, message}` |
| `write_tree(repo, entries)` | `{ok, id, entries, created, message}` |
| `read_tree(repo, id)` | `{ok, id, entries, message}` |
| `write_tree_from_files(repo, files)` | `{ok, id, entries, blobs, message}` |
| `write_tree_from_paths(repo, entries)` | `{ok, id, entries, message}` |
| `flatten_tree(repo, id)` | `{ok, id, entries, message}` |
| `write_commit(repo, tree, parents, author, message, timestamp)` | `{ok, id, commit, created, message}` |
| `read_commit(repo, id)` | `{ok, id, commit, message}` |
| `commit(repo, message, author, timestamp)` | Commits the work tree and updates HEAD. |
| `checkout(repo, id, target)` | `{ok, id, target, files, paths, entries, message}` (refuses dirty tracked changes) |
| `checkout_force(repo, id, target)`, `checkout_external_force(repo, id, target)` | Explicitly discard dirty tracked changes during checkout. |
| `restore_tree_force(repo, tree, target)` | Force-restoring wrapper for a tree into an existing target. |
| `history(repo, start)` | `{ok, commits, message}` |
| `rev_list(repo, start, limit)` | `{ok, ids, message}` with commits reachable from `start` (or HEAD). |
| `status(repo)` | `{ok, head, changed, missing, untracked, clean, message}` |
| `diff_work_tree(repo, base)`, `diff_tree_ids(repo, from, to)` | `{ok, entries, added, deleted, modified, base, tip, message}` change summaries. |
| `ref_get`, `ref_set`, `ref_delete`, `list_refs` | Read and mutate named refs. |
| `resolve_ref`, `head_ref`, `head_commit`, `set_head`, `update_head` | Resolve and move HEAD. |
| `read_index`, `write_index` | Read or replace the index file with validated entries. |
| `repair_repo(repo)`, `recover_repo(repo)` | Drop corrupt/duplicate object records and rewrite the database atomically. |
| `verify_repo(repo)` | Deep integrity check of objects, references, refs, HEAD, and index. |
| `collect_reachable(repo)` | Walk refs, HEAD, and index to find every reachable object id. |
| `gc_repo(repo, dry_run)` | Remove unreachable objects, or report them when `dry_run` is `yes`. |
| `lock_status(repo, stale_age)`, `lock_info(repo)` | Inspect the lock owner, token, age, validity, and staleness. |
| `acquire_lock(repo)`, `acquire_lock_aged(repo, stale_age)` | Acquire the cooperative lock, optionally reclaiming an aged lease. Returns the lease `token`. |
| `release_lock_owned(repo, token)`, `refresh_lock(repo, token)` | Safely release or refresh only the exact lease named by `token`. |
| `export_bundle(repo)`, `restore_bundle_text(repo, text, force)` | Serialize or validate-and-restore a portable repository bundle. |
| `index_find`, `index_upsert`, `index_drop` | Look up and edit validated index entry lists. |
| `run_command(root, arguments)` | Run a CLI command and return `{ok, output, message, changed}`. |
| `run_command_ex(root, arguments, stale_age)` | Run a CLI command with an explicit stale-lock reclaim age. |

`repo` values are records containing `root`, `work_tree`, `base`,
`objects_path`, `refs_path`, `head_path`, and `index_path`.

## Object model

Objects are serialized as canonical text, hashed with SHA-256, and stored as one
JSON line per object:

```text
<sha256-id> <json-object>
```

- A blob is `{type: "blob", content: TEXT}`.
- A tree is `{type: "tree", entries: [{mode, name, id}, ...]}`.
- A commit is `{type: "commit", tree, parents, author, committer, message}`.

Tree entries are sorted by name. Reading an object recomputes its id and rejects
the object if the stored id does not match its content.

## Mutation API contract

All exported repository mutation entry points acquire or reuse the single
cooperative repository lock through `mutation_begin()` / `mutation_finish()`
(or its current-process variant for `init`), and CLI mutating commands hold one
lease across the whole command. Low-level path helpers (`atomic_write_text`,
`remove_if_exists`, `write_temp_verified`, `temp_cleanup`) remain usable on
ordinary work-tree or temporary paths, but detect repository metadata paths
and fail closed unless the current process owns that repository's cooperative
lock. `mutation_api_contract()` reports this boundary explicitly for module
consumers.

## Limitations

- Standard Git interoperability is not possible without SHA-1 and zlib support.
- Directory creation is not available; `init` and `checkout` require their target
  directories to exist.
- The lock uses `files.create_exclusive` for installation and token read-back
  verification, and reclaims stale or dead-owner leases. Stale takeover,
  refresh and release serialize on the dedicated advisory flock guard and
  quarantine rename/delete/restore execute relative to pinned directory
  descriptors. Lock payload reads open a handle, verify its resolved
  `/proc/self/fd/N` identity against the pinned canonical realpath before
  reading descriptor bytes, and fail closed on substitution with a documented
  open-time no-follow residual. `lock_protocol_capabilities()` reports the
  protocol honestly (`exclusive_create: yes`, `advisory_flock: yes`,
  `lock_quarantine_descriptor_relative: yes`, `path_mutation_race_free: no`,
  `production_ready: no`, `release_blocked: yes`, `blocked_by_core: yes`,
  `blocker: "GIT-004"`).
- Constant-time token comparisons (`constant_time_text_equal()` and the
  lock-owner helpers built on it) pad accepted text into exact 256-byte blocks
  with native NUL padding and run a fixed 256-byte arithmetic comparison loop
  with no content/length/bounds branch. Inputs that are non-text, malformed,
  over 256 characters or over 256 UTF-8 bytes are rejected without truncating a
  longer secret to a shared prefix; type/length validation branches remain a
  language/runtime timing residual documented under GIT-014.
- Redblue exposes path-based file APIs but no no-follow open handle,
  `openat`/`renameat`/`unlinkat` parameters, or handle-based `fstat`/read API
  (GIT-010). Metadata writes, checkout create/rename/unlink mutations and lock
  quarantine rename/delete/restore pin the verified parent directory with a
  `files.open_lines` directory handle and perform descriptor-relative
  operations through `/proc/self/fd/N`, rejecting symlinked leaves/ancestors
  and requiring canonical directory spelling; if descriptor inspection is
  unavailable these mutations fail closed. Metadata, lock and checkout
  regular-file reads pin the canonical parent directory descriptor and open the
  leaf through `/proc/self/fd/N/<name>`, then verify the live `/proc/self/fd/N`
  identity against the pinned canonical realpath and same-file identity before
  reading descriptor bytes and revalidate after read, so an observable
  symlink/swap cannot redirect the payload and substitution fails closed.
  Regular pipeline reads reject kernel pseudo-file paths (`/proc`, `/sys`,
  `/dev`) except the explicit bounded CSPRNG and `/proc/<pid>/stat` process
  helpers. Core still lacks `O_NOFOLLOW`/handle `fstat` metadata, so an
  open-time special-file/no-follow window remains `[BLOCKED_BY_CORE]` under
  GIT-010; capability records report
  `descriptor_anchored_reads: yes`, `read_parent_descriptor_anchored: yes`,
  `read_pre_open_validation: yes`,
  `read_post_read_identity_check: yes`, `kernel_pseudo_file_rejected: yes`,
  `read_open_nofollow: no`, `race_free: no`, `production_ready: no`,
  `release_blocked: yes`, `blocked_by_core: yes`, and `blocker: "GIT-010"`
  rather than claiming end-to-end production readiness.
- `hash-object` confines absolute inputs to the canonical repository work tree:
  symlinks, missing paths, kernel pseudo-files and non-regular files (for
  example `/dev/null`) are rejected with descriptive diagnostics, regular files
  outside the canonical root are refused without being read or stored, and
  in-tree absolute paths are revalidated and read through the same
  descriptor-verified bounded read path as relative inputs.
- Repository roots are trusted only through an allowlist under the canonical
  current working directory rather than a fixed shared-temp prefix denylist,
  because core exposes no uid/gid/mode ownership or permission primitive.
  Arbitrary outside roots, parent traversals, symlinked roots/ancestors and
  non-directory roots fail closed; capability records report
  `trusted_root_allowlist: yes`, `owner_check: no`, and `permission_check: no`.
  `repository_trust_contract()` documents the explicit private single-user root
  operator contract plus `trust_decisions_fail_closed: yes` while keeping
  `production_ready: no`, `release_blocked: yes`, `blocked_by_core: yes`,
  `blocker: "GIT-010"`, and `core_blockers: ["GIT-004", "GIT-010"]`.
- Object appends and atomic metadata rewrites cannot call `fsync`, so recovery
  handles torn records after a process crash but power-loss durability depends on
  the operating system writeback policy.
- Work-tree scanning reads UTF-8 text; binary or invalid-UTF-8 files are reported
  as errors rather than stored byte-for-byte. Hidden paths are ignored and
  reported in the scan result's `warnings` and `ignored` lists, while common
  repository configuration files (`.gitignore`, `.gitattributes`) are
  explicitly trackable. Tree, index, bundle, scan and checkout cleanup agree
  on that policy, so other hidden paths cannot be tracked invisibly.
- Checkout deletes stale tracked files through descriptor-anchored unlink and
  installs files with descriptor-anchored exclusive staging plus rename; removed
  files are journaled for rollback. Non-root targets protect conflicting
  untracked files using their work-tree index prefix. Checkout also passes a
  fail-closed trusted-target gate (`checkout_path_mutation_gate`) and refuses
  missing, symlinked or shared-root targets, while descriptor anchoring fails
  closed if `/proc/self/fd` descriptor inspection is unavailable. Uncommitted
  tracked modifications and dirty stale tracked deletions are refused unless an
  explicit force entry point or CLI `--force` is used.
- Work-tree scanning traverses directories and reads files through pinned
  directory descriptors rather than pathname rescans, rejecting symlinked
  leaves and ancestors before content can escape the repository. Exported
  `codepoint_in_ranges()` and `unicode_nfc_normalize_cps()` validate every
  input element/range row and fail closed without throwing on malformed data.
- Tree and index names reject platform-reserved device names and trailing dots or
  spaces. Checkout rejects symlink (`120000`) and executable (`100755`) entries
  during preflight because Redblue has no symlink-creation or chmod API, while
  keeping both modes representable in trees and indexes.
- Redblue exposes no process-exit API, so CLI failures are reported through the
  result record and stderr instead of a non-zero process status.

These core limitations are recorded in `docs/ledger/app-git.md`; the shared
ledger records `GIT-001` through `GIT-013`.
