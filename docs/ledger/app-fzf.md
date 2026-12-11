# app-fzf ledger

## Status
- Existing implementation verified; all tests pass via `rb test` and `ops-core/verify.sh app-fzf target-repo`.
- Added acceptance coverage for deterministic ranking, multi-select output/exit status, preview cursor update + cleanup bookkeeping, and 100k lazy first-paint path.
- Slice 1 (app-105) adds streaming candidate input with a bounded history limit, preview-command placeholder expansion and generation-tracked stale-output rejection, redraw coalescing, resize invalidation, control-character sanitization, and non-TTY stream output.

## [BLOCKED_BY_CORE]
- No raw TTY size/read/alternate-screen/process-exec APIs in Redblue core stdlib: interactive mode is line-oriented by default (`--tui raw` polls keys), uses fixed width/height, and ANSI escape sequences for alternate screen. Preview/execute/reload commands cannot spawn real child processes; `fz_preview_begin/cleanup` provides deterministic cleanup bookkeeping and generation tracking only.
- No stdin+TTY split for interactive candidate/key input: `--input -` is supported in `--filter` mode and `--stream` non-interactive mode but rejected for interactive mode (FZF-006).
- No TTY detection (`isatty`) or terminal-size query: stream mode is selected explicitly or by injected input, and resize handling is deterministic input to `fz_stream_resize` rather than an OS signal query.
- No programmatic shell/process execution API: preview commands are expanded and returned as request strings; output application/interrupt/cleanup are deterministic state transitions, not child-process control.
- No process exit-code API: CLI reports `status`/`exit_code` in result records and prints errors, but cannot force host process exit status.
- No fsync/advisory lock/symlink identity APIs: safe writes use temp+rename+read-back verification and `.bak` snapshots; directory walking uses depth/ancestor guards instead of inode identity.

## Notes
- 100k-line handling is covered by lazy materialization (bounded initial page + overscan) rather than wall-clock timing in unit tests to keep CI deterministic.
