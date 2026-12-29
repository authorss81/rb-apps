# csv_inspector findings ledger

This file records csv_inspector-specific `[BLOCKED_BY_CORE]` items. The shared
`docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md` is the cross-app index; CSV-008,
CSV-009, and CSV-010 are recorded there as well.

| ID | Status | Target | Summary |
|---|---|---|---|
| CSV-001 | [BLOCKED_BY_CORE] | csv_inspector / stdlib files | No `fsync` or `fdatasync` API exists. Snapshots are written to a temporary path and renamed over the target, which is atomic against concurrent readers and other processes on the same filesystem, but the command cannot force the data or directory entry to stable storage before returning. A power loss immediately after `--save` can therefore lose the new snapshot even though it was observed successfully. |
| CSV-002 | [BLOCKED_BY_CORE] | csv_inspector / OS locking | No advisory file-lock (`flock`, `fcntl`), compare-and-swap, or conditional-unlink/rename primitive exists. Lock creation uses `files.create_exclusive`, so concurrent fresh writers cannot both create a lock, and malformed or partial locks are refused rather than reclaimed. Release and stale reclamation rename the lock to a unique tombstone, verify the detached owner PID/session/start against the expected owner, and restore the tombstone if it changed instead of deleting a replacement lock. A residual race remains between the owner read and rename-to-tombstone: another process can still replace the lock in that window, and strict atomic mutual exclusion is unavailable without conditional unlink/CAS. |
| CSV-003 | [BLOCKED_BY_CORE] | csv_inspector / core concurrency | No thread, async task, spawn, timer, select, poll, signal, or channel API exists. Recovery, backup rotation, and the lock retry path are synchronous; blocking file I/O cannot be interrupted, and concurrent saves must be serialized by separate processes through the cooperative lock. |
| CSV-004 | [RESOLVED] | csv_inspector / CLI exit status | Redblue exposes `import sys; sys.exit(code)`. `run_cli`/`main` return `{ok, exit_code, message, output}` with `exit_code` 0 on success and 1 on failure, and both `src/main.rbl`/`src/main.rb` call `sys.exit(main_result.exit_code)` on non-success, so failed reads, parses, loads, and saves exit nonzero while `--version`/`--help` and successful commands exit 0. |
| CSV-005 | [BLOCKED_BY_CORE] | csv_inspector / PID liveness | No portable process-liveness, `kill(pid, 0)`, or `/proc` API exists. `current_pid` and stale-owner detection rely on Linux `/proc/<pid>`, and lock owners record the process start time read from `/proc/<pid>/stat` to mitigate PID reuse. On platforms without readable `/proc`, a live owner cannot be detected and its lock is treated as stale. |
| CSV-006 | [BLOCKED_BY_CORE] | csv_inspector / stdlib files | No `O_NOFOLLOW`/`fstat` open flags, byte-stream/offset reader, or pre-admission descriptor are exposed, and `files.read` returns decoded UTF-8 text for the whole payload. Bounded readers pre/post `path.lstat`, reject symlinks and non-regular files and reported sizes over the cap, open a handle with `files.open_lines`, bind it through `/proc/self/fd/N` and `path.readlink`, read the payload from that descriptor path, and recheck realpath/`path.same_file`/kind/size and post-read byte length. This closes swap-and-restore after open, but an open-time symlink/FIFO/device swap can still block or follow before verification, and growth during the read is fully allocated before the cap check. |
| CSV-007 | [BLOCKED_BY_CORE] | csv_inspector / stdlib files | No directory-listing metadata, mtime, or collision-proof unique-name reserve API exists beyond `path.list` and timestamps. Quarantined snapshots start at `FILE.corrupt.<epoch>` and fall back to `FILE.corrupt.<epoch>.<nanoseconds>` with counter suffixes when names are occupied, so recoveries do not overwrite each other; old quarantine files must still be cleaned by name matching rather than inspected by age or type. |
| CSV-008 | [BLOCKED_BY_CORE] | csv_inspector / stdlib files | No `O_NOFOLLOW`/`fstat` open flags, descriptor-relative unlink/CAS, or conditional rename/unlink API is exposed. `path.lstat`, `path.resolve`, `path.realpath`, `path.same_file`, `path.readlink`, `/proc/self/fd` listing, `files.open_lines`, `files.close`, and `files.create_exclusive` are available and used: snapshot/backup temp files are reserved exclusively, snapshot/lock reads reject symlinks and non-regular files and bind the opened descriptor before reading via `/proc/self/fd/N`, lock release/reclaim verify detached tombstone ownership, and alias checks combine canonical realpath keys with `path.same_file` (including `.bak` against input/load paths). Residual races remain at open-time without `O_NOFOLLOW`/`fstat` and between owner verification and path-based tombstone rename/delete; aliases to paths that do not exist yet rely on the existing parent's realpath. |
| CSV-009 | [BLOCKED_BY_CORE] | csv_inspector / stdlib crypto | No keyed MAC or HMAC API is exposed. Snapshots carry an unkeyed SHA-256 checksum and a `source_hash` of the table, and loading verifies both, so accidental corruption and stale-table mismatches are detected. An attacker who can rewrite the snapshot can recompute both digests, so the format cannot authenticate authorship or detect deliberate forgery. | `crypto.hmac_sha256(key, text)` is unavailable; csv_inspector calls `hash_sha256` over the serialized payload and over `json.stringify(table)` and compares the stored values. |
| CSV-010 | [BLOCKED_BY_CORE] | csv_inspector / test harness processes | No process-spawn/fork/exec/shell or thread/async API exists in tests, so in-app tests cannot launch genuine concurrent `rb` processes for true lock contention/reclaim races or a live pathname-swap TOCTOU race. Tests approximate contention with unique live owner sessions and bounded waits, reject the existing symlink fixture and non-regular paths, and check `run_cli` failure `exit_code` metadata; host shell runs verify the entry-point `sys.exit` statuses. | `process.spawn` / `exec` / `fork` / `shell` and thread APIs are unavailable; csv_inspector tests use same-process lock sessions, the repository symlink fixture, and `run_cli` result metadata. | authorss81/redblue |

Delimiter detection and validation, quoted-field parsing and quote-error
diagnostics for every delimiter, BOM/CRLF/lone-CR handling, header
normalization, `skip_blank`/`report_ragged` options, ragged-row padding and
diagnostics, strict mode, case-insensitive filters with malformed-spec
tolerance, exact decimal comparison and deterministic mixed numeric/text
sorting, numeric statistics (signs, leading zeros, scientific notation,
non-finite text exclusion, values above `2^53`), unique/offset/limit/column
composition, text/JSON/CSV rendering with UTF-8-aware terminal-control and bidi
sanitization, CSV formula neutralization after Unicode/zero-width prefixes,
size/depth/count bounds on input, snapshots, locks, JSON, and filters,
checksum/version/shape/metadata/options/filter/source-hash/trailing-data
snapshot validation, uppercase checksum acceptance, duplicate-header and
zero-width-row rejection, non-snapshot load preservation, exclusively reserved
unique snapshot/backup temp files, backup validation from captured content,
recovery with `--no-recover` override, sparse large-magnitude statistics, and
incremental record/column/parse-error scanner budgets, filter/stats work
budgets, kernel non-finite numeric exclusion, saved-option normalization,
oversize snapshot prechecks, `.bak` alias rejection, descriptor-bound bounded
reads, and lock ownership, start-time, session, malformed-lock, tombstone, and
alias checks are implemented with existing Redblue text, list, record, JSON,
path, file, uuid, time, and hashing APIs and do not require new core features.
