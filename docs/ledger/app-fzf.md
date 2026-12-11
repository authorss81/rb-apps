# app-fzf ledger

## Status
- Existing implementation verified; all tests pass via `rb test` and `../ops-core/verify.sh app-fzf .`.
- Added acceptance coverage for deterministic ranking, multi-select output/exit status, preview cursor update + cleanup bookkeeping, and 100k lazy first-paint path.

## [BLOCKED_BY_CORE]
- No raw TTY size/read/alternate-screen/process-exec APIs in Redblue core stdlib: interactive mode is line-oriented by default (`--tui raw` polls keys), uses fixed width/height, and ANSI escape sequences for alternate screen. Preview/execute/reload commands cannot spawn real child processes; `fz_preview_begin/cleanup` provides deterministic cleanup bookkeeping and generation tracking only.
- No stdin+TTY split for interactive candidate/key input: `--input -` is supported in `--filter` mode but rejected for interactive mode (FZF-006).
- No process exit-code API: CLI reports `status`/`exit_code` in result records and prints errors, but cannot force host process exit status.
- No fsync/advisory lock/symlink identity APIs: safe writes use temp+rename+read-back verification and `.bak` snapshots; directory walking uses depth/ancestor guards instead of inode identity.

## Notes
- 100k-line handling is covered by lazy materialization (bounded initial page + overscan) rather than wall-clock timing in unit tests to keep CI deterministic.
