# app-duf core findings ledger

## [BLOCKED_BY_CORE] Parallel filesystem worker pool and syscall metadata

- Redblue has no thread/async worker API, so traversal is a cooperative bounded
  worker state machine (`worker_count`, capped at 32) rather than OS threads.
- Redblue has no `stat(2)`/`lstat(2)` (`st_blocks`, `st_ino`, `st_dev`, sparse
  detection, permission bits, symlink target inspection). The scanner exposes
  injectable `metadata`, `list_directory` and `read_file` hooks; apparent sizes
  use UTF-8 byte counts and allocated sizes fall back to block metadata or the
  apparent size. The CLI works on real trees for apparent sizes and detects
  symlink/on-disk cycles via resolved paths; allocated-size and hard-link
  deduplication fidelity requires injected metadata.
- Redblue has no raw terminal mode/alternate screen API, so `--tui` renders
  deterministic plain-text frames from an explicit key state machine without
  emitting terminal escape sequences; terminal corruption is therefore
  impossible and `q` quits cleanly.
