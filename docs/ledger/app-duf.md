# app-duf core findings ledger

## [BLOCKED_BY_CORE] Parallel filesystem worker pool and syscall metadata

- Redblue has no thread/async worker API, so traversal is a cooperative bounded
  worker state machine (`worker_count`, capped at 32) rather than OS threads.
- Redblue exposes `path.lstat(path)` for size/kind/symlink probing (used instead
  of full-file reads), but no `st_blocks`, `st_ino`, `st_dev`, sparse detection,
  permission bits or symlink-target inspection. The scanner exposes injectable
  `metadata`, `list_directory` and `read_file` hooks; apparent sizes use
  `path.lstat` size and allocated sizes fall back to block metadata or the
  apparent size. The CLI works on real trees for apparent sizes and detects
  symlink/on-disk cycles via `path.realpath` identity plus resolved paths;
  allocated-size and hard-link deduplication fidelity requires injected metadata.
- Redblue has no raw terminal mode/alternate screen API, so `--tui` renders
  deterministic plain-text frames from an explicit key state machine without
  emitting terminal escape sequences; terminal corruption is therefore
  impossible and `q` quits cleanly.

## [BLOCKED_BY_CORE] Raw terminal key events and non-zero exit status

- Redblue exposes line-oriented `input()` with no explicit EOF event; a blank
  line/EOF is treated as quit so `--tui` exits cleanly under `</dev/null`
  instead of spinning.
- The entry point uses `sys.exit(exit_code)` for non-zero statuses (`2` for
  option errors, `1` for scan/TUI failures), while `main()` returns an
  `{ok, exit_code, status, ...}` record for script callers.

## Hardening notes (post-review)

- Module functions must be defined before they are called inside a Redblue
  module (`bounded_walk_limit` previously referenced `is_finite_number` before
  its definition and raised at runtime); numeric guards are now declared first.
- `format_size` promotes any rendered mantissa >= 1000 into the next unit, so
  sizes never print four-digit prefixes (`1023 kB` renders as `1 MB`), while
  plain byte counts below 1024 stay exact.
- Mount tables require a complete device/mount-point/type record (>= 3 fields)
  and trim blank entries; two-field fragments are ignored as malformed.
- `main()` exits non-zero only for fatal scan failures or option errors.
  Symlink cycles, permission denials, sparse files, hard-link duplicates and
  truncation warnings are reported in the result/JSON stream but still exit 0.
- TUI frames are clamped to `--width`/`--height` (chrome and status message are
  preserved, detail rows are sacrificed) and sanitized, so hostile file names
  cannot corrupt or wrap the terminal; blank/EOF input quits cleanly.
- Helpers that take records/lists (`node_field_value`, `node_before`,
  `merge_text_run`, `merge_node_run`, `tui_rows`, `tui_clamp_selection`,
  `treemap_rows`, `tui_render`, `emit_errors`, `truncate_columns`,
  `safe_mount_point`) tolerate `nothing`, non-records and non-lists.

- Multi-target `--hard-links=unique` shares immutable link state through
  `scan_tree_collect` (records are value-semantic in Redblue), and the scanner
  now propagates the aggregate glob budget across directory frames. `copy_node`
  tolerates records with missing or non-list `children` fields.

## Verification
- `rb test` (in `apps/app-duf`): 79 tests pass.
- `ops-core/verify.sh app-duf target-repo`: pass.
