# app-lazygit

A terminal Git-style TUI for staging, commit graphs, branches, and interactive
rebase, written in pure Redblue. It combines a content-addressed object store
with a line-oriented TUI and a scriptable CLI.

Redblue does not expose SHA-1, zlib, raw key events, or terminal-size queries,
so app-lazygit uses SHA-256 object ids, an uncompressed JSON-lines object
database, and a line-oriented interface. Repositories are self-contained and
deterministic but are not byte-compatible with standard Git. The limitations
are recorded in `docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md`.

## Features

- Content-addressed blobs, trees, and commits with SHA-256 ids and deduplication.
- Index/work-tree status with staged, unstaged, and untracked paths.
- Stage/unstage by path, stage everything, unstage to HEAD, and commit.
- Amend the tip commit while preserving its parents.
- Branch creation, checkout, deletion, HEAD protection, and `--force` detach.
- Branch renaming through `branch --move`, updating HEAD when the checked-out
  branch moves and rejecting missing sources, invalid names, and existing
  targets without changing refs.
- Machine-readable `status --porcelain` output with staged/work-tree columns
  and `??` untracked paths.
- Git-style branch-name validation, including rejected dotted components,
  `@`, `.lock` components, and control characters; deletion refuses branches
  whose tip is not reachable from HEAD unless `--force` is supplied, and merge
  parents count as merged.
- Path containment: absolute paths, `..`/`.` segments, empty segments, and
  backslashes are rejected before a path is joined to the work tree for both
  staging and unstaging, and only regular/executable file modes
  (`100644`/`100755`) are accepted.
- Commit graph with lane prefixes, branch labels, merge parents, and JSON output.
- Interactive rebase planner with `pick`, `reword`, `edit`, `squash`, `fixup`,
  and `drop`; paused `edit` steps support `continue` and `abort`.
- Rebase rejects a base that is not on the first-parent history of HEAD, a todo
  that repeats a commit, a todo that includes the base commit itself, and any
  todo commit outside the first-parent range being rewritten. Paused edits
  resume against the original tip so later todo entries remain valid.
- Repository integrity checking (`fsck`) for objects, refs, HEAD, index, and
  paused rebase state, including duplicate ref names/index paths and malformed
  entries.
- Metadata loading rejects corrupt or duplicate refs and index entries with a
  descriptive error, normalizes missing rebase fields to an inactive state, and
  can repair or recover corrupt object databases from quarantined records and
  refreshed `.bak` snapshots.
- Transactional metadata saves through temporary files and renames, with a
  preflight validation pass that refuses duplicate objects, invalid object ids,
  dangling tree/commit/parent references, refs outside `refs/` or pointing at
  missing commits, index entries without blobs, malformed refs/index entries,
  and missing detached-HEAD targets before touching disk; rollback restores
  originals when a later write fails and `.bak` copies are refreshed after every
  successful save.
- Recovery restores both corrupt and entirely missing metadata files from
  validated `.bak` snapshots, then verifies the result with `fsck`.
- Manual `backup` refreshes `.bak` copies only from valid primaries, so a
  corrupt live file can never overwrite a good snapshot, and `backups` reports
  primary/backup presence and validation state.
- Lightweight tags under `refs/tags/`, including list/create/delete, tag-name
  validation, prefix target resolution, tag checkout as a detached commit, and
  reachability retention during `gc`.
- Index/work-tree removal with `rm` and `--cached` plus `reset` for one path or
  the whole index, all using the same path-containment checks as staging.
- A cooperative repository lock records pid, token, and timestamp; stale or
  dead-owner locks can be reclaimed, and `lock`/`unlock` plus the token-checked
  `lock-acquire`, `lock-refresh`, and `lock-release` commands expose the full
  lock lifecycle.
- Object database maintenance with reachability-based `gc`, object inspection,
  revision resolution, path diffs, index listing, and object counts.
- Line-oriented TUI panels for status, commits, branches, and rebase, with
  page-sized windows that keep the selected row visible and a bounded diff
  viewport that scrolls one page at a time without overshooting the file.
- CLI commands for init, status, log/graph, object inspection, stage, unstage,
  commit, amend, branches, checkout, todo, rebase, fsck, repair, recover, gc,
  locking, and a one-frame TUI.

## Layout

- `src/app-lazygit.rb` - entry point that imports and runs the core module.
- `src/modules/app_lazygit_core.rb` - object store, index, status, graph,
  branches, rebase, TUI, and CLI.
- `modules -> src/modules` - import link used by tests and the CLI.
- `tests/app-lazygit_test.rb` - deterministic unit and integration tests.
- `tests/app-lazygit_slice2_hardening_test.rbl` - persistence, locking,
  repair/recovery, and garbage-collection tests.
- `tests/app-lazygit_slice2_cli_test.rbl` - object, diff, stats, revision, and
  maintenance CLI tests.
- `tests/app-lazygit_slice2_edge_test.rbl` - dead-owner lock reclamation,
  HEAD/index backup recovery, merge-aware gc, and global CLI flag tests.
- `tests/app-lazygit_slice3_hardening_test.rbl` - save preflight validation,
  missing-file backup recovery, tags and tag reachability, rm/reset, bounded
  log output, and explicit lock lifecycle tests.
- `tests/app-lazygit_slice3_completion_test.rbl` - referential preflight,
  duplicate-object load guards, token-safe lock operations, validated backup
  recovery, and JSON output for fsck/repair/recover/branch listing.
- `tests/app-lazygit_slice3_persistence_test.rbl` - branch rename/HEAD
  consistency, porcelain status columns, manual backup safety, and stale-lock
  reclamation tests.
- `rb.toml` / `redblue.manifest` - project metadata.

## Run

From `apps/app-lazygit`:

```sh
rb run src/app-lazygit.rb init .
rb run src/app-lazygit.rb stage README.md
rb run src/app-lazygit.rb commit -m "Add README"
rb run src/app-lazygit.rb status
rb run src/app-lazygit.rb log
rb run src/app-lazygit.rb branches
rb run src/app-lazygit.rb branch feature
rb run src/app-lazygit.rb checkout feature
rb run src/app-lazygit.rb tag v1
rb run src/app-lazygit.rb tags
rb run src/app-lazygit.rb rm --cached README.md
rb run src/app-lazygit.rb reset README.md
rb run src/app-lazygit.rb todo --base <commit>
rb run src/app-lazygit.rb rebase --base <commit>
rb run src/app-lazygit.rb fsck
rb run src/app-lazygit.rb count-objects
rb run src/app-lazygit.rb cat-file HEAD
rb run src/app-lazygit.rb diff README.md
rb run src/app-lazygit.rb log --oneline
rb run src/app-lazygit.rb gc --dry-run
rb run src/app-lazygit.rb lock
rb run src/app-lazygit.rb --once
```

Use `--repo DIR` or `-C DIR` to choose the repository root. When the root is an
existing directory, metadata is stored as `.app-lazygit-objects`,
`.app-lazygit-refs`, `.app-lazygit-head`, `.app-lazygit-index`,
`.app-lazygit-rebase`, and `.app-lazygit-lock`, with `.bak` backups beside the
metadata files. When the root does not exist, the same names are used as a path
prefix. Corrupt object records are written to `*-objects.corrupt.<seconds>`
until `repair` or `recover` resolves the database.

Run the tests with:

```sh
rb test
```

## TUI commands

The interactive TUI reads one line at a time because Redblue exposes
line-oriented input. Press Enter after each key or command.

| Input | Action |
| --- | --- |
| `tab` / `backtab` | Next or previous panel. |
| `j` / `k`, `g` / `G` | Move selection; first/last row. |
| `space` / `s` / `u` | Stage or unstage the selected status row. |
| `a` / `U` | Stage all / unstage all. |
| `C` | Enter commit mode; the next line is the commit message. |
| `R` | Enter rebase mode; add todo lines, then `run`. |
| `commit MSG`, `amend MSG` | Commit or amend directly. |
| `rebase BASE`, `run`, `abort`, `cancel` | Drive interactive rebase. |
| `stage PATH`, `unstage PATH` | Stage or unstage one path. |
| `branch NAME`, `branch-delete NAME`, `checkout NAME` | Manage branches. |
| `fsck`, `continue`, `abort` | Verify integrity or resume/abort a rebase. |
| `r`, `c`, `h` / `?`, `q` | Refresh, clear message, help, quit. |

## CLI commands

| Command | Description |
| --- | --- |
| `init [DIR]` | Create repository metadata. |
| `status [--json]` | Show staged, unstaged, and untracked paths. |
| `status --porcelain` | Print machine-readable XY status rows. |
| `log` / `graph [--json]` | Render the commit graph. |
| `stage PATH...` | Stage paths from the work tree. |
| `unstage PATH...` | Reset paths back to HEAD. |
| `stage-all` / `unstage-all` | Stage or reset the whole index. |
| `commit -m MESSAGE [--author WHO]` | Commit the staged snapshot. |
| `commit --amend -m MESSAGE` | Replace the tip commit and move HEAD. |
| `branches` / `branch --list` | List branches. |
| `branch NAME` | Create a branch at HEAD. |
| `branch --move OLD NEW` / `branch --move NEW` | Rename a branch or the checked-out branch. |
| `branch-delete NAME [--force]` | Delete a branch, protecting the checked-out one. |
| `tags` / `tag [-l] [NAME [TARGET]]` | List tags or create a tag at HEAD/TARGET. |
| `tag -d NAME` / `tag-delete NAME` | Delete a tag. |
| `show-ref` / `refs` | List all refs. |
| `rm [--cached] PATH...` | Remove paths from the index, and by default the work tree. |
| `reset [PATH...]` | Reset paths or the whole index back to HEAD. |
| `checkout NAME` | Move HEAD to a branch, tag, or commit. |
| `todo [--base ID]` | Print a default rebase todo. |
| `rebase --base ID [--todo FILE]` | Run an interactive rebase. |
| `continue` / `abort` | Resume or abort a paused rebase. |
| `fsck [--json]` | Verify object, ref, index, and rebase integrity. |
| `cat-file` / `show TARGET` | Print an object body by id, prefix, or ref. |
| `rev-parse TARGET [--short]` | Resolve a ref or object prefix to an id. |
| `diff [PATH]` | Show line diffs for one path or all changed paths. |
| `ls-files` / `index [PATH...]` | List indexed paths. |
| `count-objects` / `stats` | Count objects, refs, and index entries. |
| `branch --show-current` | Print the checked-out branch name. |
| `log --oneline [--max-count N]` | Render one line per commit, optionally bounded. |
| `repair [--json]` | Drop corrupt or duplicate object records into quarantine. |
| `recover [--json]` | Restore metadata from backups and repair the object database. |
| `backup [--json]` | Refresh `.bak` copies from valid primary metadata. |
| `backups [--json]` | Report primary and backup presence and validity. |
| `gc [--dry-run]` | Remove unreachable objects; `--dry-run` reports only. |
| `lock` / `unlock` | Inspect or remove the repository lock. |
| `lock-acquire` / `lock-refresh TOKEN` / `lock-release TOKEN` | Acquire, refresh, or token-release the lock. |
| `tui` | Start the terminal interface (default). |
| `help` | Show usage. |

Global options include `--repo`/`-C`, `--repair` (repair before loading),
`--stale-lock-age N` (reclaim older locks), `--dry-run`/`-n`, `--short`,
`--oneline`, `--show-current`, `--cached`, and `--max-count N`.

## Module API

The core module exports all functions. Common entry points include
`init_repo`, `load_repo`, `save_repo`, `validate_repo_for_save`, `stage_file`,
`stage_all`, `unstage_path`, `remove_path`, `commit_index`, `amend_index`,
`build_graph`, `create_branch`, `branch_rename`, `delete_branch`, `list_tags`,
`create_tag`, `delete_tag`, `checkout_ref`, `default_todo`, `execute_rebase`,
`rebase_continue`, `rebase_abort`, `fsck_repo`, `repair_root`,
`restore_missing_backups`, `load_repo_recovering`, `create_backups`,
`backup_status`, `status_porcelain`, `gc_repo`, `acquire_lock`,
`refresh_lock`, `release_lock_owned`, `release_lock`, `initial_state`,
`apply_key`, `apply_line`, `render_screen`, `parse_args`, and `run_cli`.
Helpers such as `first_parent_range`, `plan_rebase_from`, and `scroll_window`
are exported for deterministic testing and embedding.
