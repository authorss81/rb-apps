# app-restic ledger

## Status
- Existing `app-restic` implementation inspected and preserved.
- Production-hardening pass added targeted tests for round-trip metadata/history preservation, incremental deduplication, lock contention, and interrupted-upload detection/resume.

## Core limitations (pre-existing, not newly introduced)

- `[BLOCKED_BY_CORE] RESTIC-APP-001` No directory-creation API: local repository directories and nested restore targets must already exist.
- `[BLOCKED_BY_CORE] RESTIC-APP-002` No binary-safe file reader: backup uses text/UTF-8 readable content via `files.read`; invalid UTF-8/binary files are refused.
- `[BLOCKED_BY_CORE] RESTIC-APP-003` Network API exposes request bodies only (no status/headers/DELETE verb); remote delete uses POST convention and empty body treated as missing.
- `[BLOCKED_BY_CORE] RESTIC-APP-004` Remote listing requires a mirror store; prune/remove on remote-only stores is limited without mirror.
- `[BLOCKED_BY_CORE] RESTIC-APP-005` Advisory locks are JSON records with stale-PID reclaim (no atomic exclusive-create/kernel file lock API), so a narrow race remains between inspect and write.
- `[BLOCKED_BY_CORE] RESTIC-APP-006` S3 signing headers cannot be set by network API; S3 endpoints require a signing gateway/mirror.
- `[BLOCKED_BY_CORE] RESTIC-APP-007` File mode/mtime/owner are not read automatically from filesystem; callers must supply metadata records to preserve them.
- `[BLOCKED_BY_CORE] RESTIC-APP-008` No streaming file IO/chunking from disk handles; chunking operates on in-memory bytes/text, bounded by pack assembly but not true zero-copy streaming.
- `[BLOCKED_BY_CORE] RESTIC-APP-009` No native directory-fd openat/renameat/unlinkat, O_NOFOLLOW mutation, or no-replace rename API: staged local/restore writes pin the destination directory through `/proc/self/fd/N` and stage/verify/rename relative to that descriptor, with post-commit verification; residual procfs dependency, path-based delete/original-path revalidation micro-window, and no atomic no-replace/no-follow rename.
- `[BLOCKED_BY_CORE] RESTIC-APP-010` No portable native OS CSPRNG API: `random_hex()` bounds requested lengths to 1-256 characters, draws from Linux `/proc/sys/kernel/random/uuid`, and fails closed (empty output) when that entropy source is unavailable, so master keys, nonces, and lock tokens never fall back to predictable UUID/clock material.
- `[BLOCKED_BY_CORE] RESTIC-APP-011` No native bounded/chunk descriptor read API: local source and repository reads enforce pre-read `lstat` size caps, pinned descriptor identity checks, and stream lines through `files.open_lines`/`files.next_line` with app-level byte caps, exact LF/CRLF reconstruction, and post-read length/identity verification; residual core limits are that `next_line` allocates a whole line before app-level checking (huge single line) and CRLF fallback `files.read` can allocate before post-read rejection if a file grows after the size check.

## Notes
- Shared `docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md` records review-hardening core gaps as `RESTIC-004` (portable process identity/liveness), `RESTIC-005` (no-follow/handle-based file reads), `RESTIC-006` (remote conditional writes), `RESTIC-007` (unbounded remote response buffering), and `RESTIC-008` (no directory-fd delete/rename mutation primitives).
- Final adversarial review pass: `random_hex` rejects non-finite, fractional, zero, negative, and oversized counts; `lock_acquire_with_token` fails closed on non-text/empty/malformed CSPRNG tokens without evaluating `length` on non-text values; production CLI KDF minimum is 10,000 iterations; `restore_snapshot` snapshots existing destinations, refuses directory/symlink destinations, and rolls back committed files on staged write failure; `pin_directory_fd` refuses symlink/non-directory paths; `restore_delete_committed` performs descriptor-pinned, symlink-checked rollback deletion.
