# app-rsync-lite ledger

## Status
- Existing implementation preserved and verified (`rb test` / `ops-core/verify.sh app-rsync-lite` pass).

## [BLOCKED_BY_CORE]
- No `files.mkdir`/recursive directory creation API: real directory creation requires injected `mkdir` hook; planner emits directory ops.
- No `files.chmod`/mode metadata API: mode preservation/updates require injected `chmod` hook and/or metadata provider; planner emits chmod ops.
- No `path.readlink`/symlink creation API: symlink targets cannot be read and true symlinks cannot be created; apply falls back to copying link target as regular file when source exists, or requires injected `symlink` hook.
- No `stat`/`lstat` metadata API (mtime/size/mode/inode): filesystem scan cannot observe real mtime/mode/symlink identity; engine supports injected metadata/provider and checksum-based comparison for correctness.

## Notes
- Resumable state is stored as JSON (`--state`, default destination `.rsync-lite-state.json`); dry-run does not write state.
- Trailing slash source semantics, exclude glob rules, dry-run planning, delete protection, and summary reporting are covered by tests.
