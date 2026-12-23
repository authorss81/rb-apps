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

## Notes
- Shared `docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md` records review-hardening core gaps as `RESTIC-004` (portable process identity/liveness), `RESTIC-005` (no-follow/handle-based file reads), and `RESTIC-006` (remote conditional writes).
