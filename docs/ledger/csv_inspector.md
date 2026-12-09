# csv_inspector findings ledger

This file records csv_inspector-specific `[BLOCKED_BY_CORE]` items. The shared
`docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md` is the cross-app index; CSV-008 and
CSV-009 are recorded there as well.

| ID | Status | Target | Summary |
|---|---|---|---|
| CSV-001 | [BLOCKED_BY_CORE] | csv_inspector / stdlib files | No `fsync` or `fdatasync` API exists. Snapshots are written to a temporary path and renamed over the target, which is atomic against concurrent readers and other processes on the same filesystem, but the command cannot force the data or directory entry to stable storage before returning. A power loss immediately after `--save` can therefore lose the new snapshot even though it was observed successfully. |
| CSV-002 | [BLOCKED_BY_CORE] | csv_inspector / OS locking | No advisory file-lock (`flock`, `fcntl`), atomic exclusive-create (`O_EXCL`), compare-and-swap, or lock-directory primitive exists. The snapshot writer uses a cooperative JSON lock file with a unique temporary file and rename, so a stale-owner check followed by a write/rename leaves a race between two processes that both observe the same stale owner. The lock protects against ordinary contention but cannot provide strict mutual exclusion. |
| CSV-003 | [BLOCKED_BY_CORE] | csv_inspector / core concurrency | No thread, async task, spawn, timer, select, poll, signal, or channel API exists. Recovery, backup rotation, and the lock retry path are synchronous; blocking file I/O cannot be interrupted, and concurrent saves must be serialized by separate processes through the cooperative lock. |
| CSV-004 | [BLOCKED_BY_CORE] | csv_inspector / CLI exit status | Redblue exposes no process-exit or status-code API. `run_cli` returns `{ok: no, message: ...}` and prints `Error: ...`, but the process still exits 0, so shell scripts and CI jobs must inspect output rather than `$?`. |
| CSV-005 | [BLOCKED_BY_CORE] | csv_inspector / PID liveness | No portable process-liveness, `kill(pid, 0)`, or `/proc` API exists. `current_pid` and stale-owner detection rely on Linux `/proc/<pid>`; on platforms without `/proc`, a live owner cannot be detected and its lock is treated as stale promptly. |
| CSV-006 | [BLOCKED_BY_CORE] | csv_inspector / stdlib files | `files.read` returns decoded UTF-8 text and offers no byte stream, offset read, size, or stat API. Snapshots and CSV input are read whole; an oversized or non-UTF-8 file cannot be streamed or validated by size before allocation, and binary content surfaces as a generic read error rather than a typed file condition. |
| CSV-007 | [BLOCKED_BY_CORE] | csv_inspector / stdlib files | No directory-listing metadata, mtime, or unique-name API exists beyond `path.list`. Quarantined snapshots start from `FILE.corrupt.<epoch>` and fall back to nanosecond and counter suffixes when that name is already occupied, so recoveries no longer overwrite each other; old quarantine files still must be cleaned by name matching rather than inspected by age or type. |
| CSV-008 | [BLOCKED_BY_CORE] | csv_inspector / stdlib files | No `lstat`, `readlink`, `realpath`, or atomic exclusive-create (`O_EXCL`) API is exposed. Snapshot writes use unpredictable temporary names and skip existing candidates instead of the old fixed `FILE.tmp`, which removes the observed symlink-clobber path and never follows a pre-existing `FILE.tmp` link. A race remains between the existence check and `files.write`, so an attacker who can create files in the directory can still win that window; only `O_EXCL` or `lstat`-based checks can close it. The lock-path alias check is likewise lexical, so a symlink or hardlink to the snapshot, backup, or input is not detected. | `files.try_create_exclusive(path)` / `path.lstat(path)` / `path.is_symlink(path)` are unavailable; `save_snapshot` calls `unique_temp_path` and `files.write`, then `files.rename`. |
| CSV-009 | [BLOCKED_BY_CORE] | csv_inspector / stdlib crypto | No keyed MAC or HMAC API is exposed. Snapshots carry an unkeyed SHA-256 checksum and a `source_hash` of the table, and loading verifies both, so accidental corruption and stale-table mismatches are detected. An attacker who can rewrite the snapshot can recompute both digests, so the format cannot authenticate authorship or detect deliberate forgery. | `crypto.hmac_sha256(key, text)` is unavailable; csv_inspector calls `hash_sha256` over the serialized payload and over `json.stringify(table)` and compares the stored values. |

Delimiter detection, quoted-field parsing, BOM/CRLF/lone-CR handling, header
normalization, ragged-row padding and diagnostics, strict mode, case-insensitive
filters, stable sorting, numeric statistics (signs, leading zeros, scientific
notation, non-finite text exclusion), unique/offset/limit/column composition,
text/JSON/CSV rendering, control-character and bidirectional-text sanitization,
CSV formula neutralization, checksum/version/shape/metadata/source-hash/
trailing-data snapshot validation, duplicate-header and zero-width-row
rejection, non-snapshot load preservation, unique snapshot temp names, backup
recovery with `--no-recover` override, sparse large-magnitude statistics, and
lock ownership, session and alias checks are implemented with existing Redblue
text, list, record, JSON, path, file, and hashing APIs and do not require new
core features.
