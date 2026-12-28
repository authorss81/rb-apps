# app-kv

An embedded, single-process ACID key-value store written in pure Redblue. Every
mutation is appended to a checksummed write-ahead log (WAL) before it is applied
in memory, so a process crash can be recovered by replaying the log. Committed
versions are retained in memory for MVCC snapshots, and a validated online
backup can be taken while writes continue. Checksums are unkeyed SHA-256 by
default (corruption and optimistic protection, not authentication); setting the
`APP_KV_HMAC_KEY` environment variable switches record, backup-body, and backup
manifest checksums to HMAC-SHA256.

## Features

- Text keys and text values, including empty values and values containing
  newlines, tabs, quotes, and Unicode.
- Append-only WAL with one checksum per record; checksums are SHA-256 unless
  `APP_KV_HMAC_KEY` is set, in which case domain-separated HMAC-SHA256 is used.
- Atomic multi-key transactions committed as one checksummed batch record.
- Crash recovery that parses each nonblank line independently, drops torn,
  corrupt, unsupported, or non-increasing records with a `dropped` count, and
  salvages later valid records. Valid sequence gaps are preserved without
  rewriting; repair is triggered only when invalid lines, a UTF-8 BOM, CRLF line
  endings, or an unterminated tail are observed. Repair rewrites only the valid
  lines atomically. A UTF-8 BOM and CRLF line endings are also normalized during
  replay.
- Read-only WAL integrity inspection (`check`) that never repairs or truncates,
  and read-only CLI commands that open without repair.
- Automatic prefix scans and deterministic, key-sorted listings.
- Atomic `append` and `rename` operations, prefix counts, and aliases for common
  commands (`set`, `exists`, `move`, `info`).
- Optional cooperative writer lease with bounded PID/session/heartbeat fields,
  PID liveness, heartbeat age, stale-owner reclamation, and session-checked
  release. Corrupt, symlinked, oversized, or foreign locks are rejected rather
  than silently deleted.
- MVCC version chains with immutable, consistent snapshots and historical reads
  by committed sequence number.
- Snapshot-isolated transactions with read-your-own-write views and
  first-committer-wins write conflict detection revalidated immediately before
  append.
- WAL compaction that rewrites only the live key set and preserves MVCC
  visibility through a monotonically increasing compaction epoch.
- Online backup with a self-describing manifest (`gapped` flag and optional
  `manifest_mac` under a key), backup inspection, and atomic restore.
- Atomic file replacement via unique exclusive-created temporary siblings,
  readback verification, and rename; internal fixed `.tmp`/`.compact` names are
  never used as working files, and symlink targets are refused.
- Line-oriented CLI for scripting and manual inspection, with non-zero process
  exit status on command or argument failure.

## Layout

- `src/app-kv.rb` - store, WAL, recovery, MVCC, transactions, compaction,
  backup/restore, writer lease, and CLI.
- `src/app-kv.rbl` - canonical Redblue entry point for new runs.
- `tests/app-kv_test.rb` - core WAL, recovery, transaction, compaction, and CLI
  tests.
- `tests/app-kv_mvcc_test.rb` - snapshot isolation, historical reads, version
  chains, and conflict detection tests.
- `tests/app-kv_backup_test.rb` - online backup, manifest validation, restore,
  and backup CLI tests.
- `tests/app-kv_slice3_test.rbl` (mirrored as `.rb`) - BOM/CRLF recovery,
  integrity checks, CLI completeness, lease behavior, and edge-case tests.
- `tests/app-kv_slice3_hardening_test.rbl` (mirrored as `.rb`) - strict
  compaction-epoch validation, internal temp-path alias protection,
  snapshot/version bounds, WAL integrity edge cases, CLI argument coverage,
  lease validation, and transaction write-set conflicts.
- `tests/app-kv_slice5_hardening_test.rbl` (mirrored as `.rb`) - lease payload
  and PID validation, deterministic helper edge cases, temporary-file cleanup
  after rename failures, manifest creation-time/count/sequence validation,
  empty-path option parsing, aged lease reclamation, and CLI alias coverage.
- `tests/app-kv_slice6_edge_test.rbl` - stale-state reconciliation for
  concurrent handles, lease heartbeat refresh, blank lease-option and path
  rejection, empty snapshot/identifier boundaries, restore safety, and
  compaction path validation.
- `tests/app-kv_slice7_hardening_test.rbl` (mirrored as `.rb`) - batch-write
  validation, WAL helper failure paths, temporary-path/removal safety,
  same-sequence history rebasing, version/batch helper coverage, direct
  transaction conflict checks, internal lease validation, and CLI entry-point
  behavior.
- `tests/app-kv_slice8_edge_test.rbl` (mirrored as `.rb`) - CLI version-history
  rendering and aliases, snapshot/transaction boundary rejection, same-length
  WAL replacement conflict detection, lease heartbeat/release failure paths,
  duplicate-sequence persistence and restore safety, and helper/header/path
  boundary coverage.
- `tests/app-kv_slice9_edge_test.rbl` (mirrored as `.rb`) - malformed
  store/snapshot/transaction records fail closed, record and operation shape
  validation, blank CLI identifiers and unreadable stores, corrupt lease
  recovery, and path/manifest helper boundaries.
- `tests/app-kv_review_hardening_test.rbl` - structural validator rejection,
  snapshot/operation helper boundaries, atomic rewrite validation, and malformed
  transaction non-mutation.
- `tests/app-kv_review_round2_hardening_test.rbl` - mid-WAL corruption salvage,
  read-only CLI non-repair, symlink refusal, unique atomic temp writes, stale
  backup synchronization, gapped backup histories and manifest tamper checks,
  HMAC/constant-time primitives, lease bounds/future timestamp/corrupt-file
  handling, read-your-own-write transactions, commit revalidation, structural
  validators, and CLI lease/exit-code lifecycle.
- `redblue.manifest` / `rb.toml` - project metadata.

## Run

From `apps/app-kv`:

```sh
rb run src/app-kv.rbl put greeting hello
rb run src/app-kv.rbl append greeting !
rb run src/app-kv.rbl get greeting
rb run src/app-kv.rbl keys
rb run src/app-kv.rbl list
rb run src/app-kv.rbl scan user:
rb run src/app-kv.rbl count user:
rb run src/app-kv.rbl rename greeting welcome
rb run src/app-kv.rbl stats
rb run src/app-kv.rbl check
rb run src/app-kv.rbl snapshot
rb run src/app-kv.rbl compact
rb run src/app-kv.rbl backup /tmp/app-kv.bak
rb run src/app-kv.rbl backup-info /tmp/app-kv.bak
rb run src/app-kv.rbl restore /tmp/app-kv.bak
```

The default store is `.app-kv.wal` in the current directory. Choose another path
with `--db`/`-f` (separate or attached as `--db=PATH`/`-f=PATH`) before the
command:

```sh
rb run src/app-kv.rbl --db /tmp/example.wal put greeting hello
rb run src/app-kv.rbl --db=/tmp/example.wal --lock /tmp/example.wal.lock put greeting hello
```

`--lock PATH` enables the cooperative writer lease. `--lock-stale-age SECONDS`
allows a live but silent owner to be reclaimed after its heartbeat ages out, and
`--no-lock` disables the lease. The lease is advisory because Redblue exposes no
OS-level file locking.

## CLI commands

| Command | Description |
| --- | --- |
| `put KEY VALUE...` | Store a value (alias `set`). |
| `append KEY VALUE...` | Append text to a value, creating it if needed. |
| `get KEY` | Print a value or fail when the key is missing. |
| `getat KEY SEQ` | Print a key as of a committed sequence number. |
| `delete KEY` | Delete a key; deleting a missing key is harmless. |
| `rename OLD NEW` | Atomically move a value (alias `move`). |
| `has KEY` | Print `yes` or `no` (alias `exists`). |
| `keys [PREFIX]` | List matching keys in sorted order. |
| `list [PREFIX]` | List matching `key = value` entries. |
| `scan PREFIX` | List entries whose keys start with `PREFIX`. |
| `count [PREFIX]` | Print the number of matching keys. |
| `versions KEY` | List the MVCC versions of a key in commit order. |
| `snapshot` | Show the current snapshot sequence, epoch, and key count. |
| `stats` | Show key count, WAL record count, sequence, epoch, bytes, and recovery state (alias `info`). |
| `check` | Validate the WAL and report whether repair is needed without modifying it. |
| `compact` | Rewrite the WAL with only the live key set. |
| `recover` | Open the store, replay the WAL, and report any repair. |
| `backup PATH` | Write a consistent online backup. |
| `backup-info PATH` | Validate a backup and print its manifest summary. |
| `restore PATH` | Atomically restore a backup into the configured store. |
| `lock-info [PATH]` | Show a cooperative writer lease state. |
| `version` | Print the app-kv version. |
| `txn --put KEY VALUE ... --delete KEY ...` | Commit a batch atomically. |
| `help` | Show usage. |

`help`, `version`, `check`, `lock-info`, `backup-info`, unknown commands, and
commands with missing or malformed arguments are handled without opening the
live store, so they cannot repair or truncate a corrupt WAL. Read-only commands
(`get`, `has`/`exists`, `count`, `keys`, `scan`, `list`, `stats`/`info`,
`versions`, `snapshot`, `getat`/`get-at`) use a non-repairing open; they report
salvaged records from a corrupt WAL without modifying it. `check` inspects the
WAL read-only and reports `needs_repair`; write/recover/compact/transaction
paths use the repairing open. The CLI entry points return exit code `0` on
success and `1` on argument/command failure via `sys.exit`, and `main` /
`main_result` expose the same outcome for in-process callers.

## Module API

```redblue
import AppKv

set opened to AppKv.open_store("data.wal")
if opened.ok is no then
    console.error(opened.message)
else
    set state to opened.state

    set stored to AppKv.put(state, "user:1", "Ada")
    set state to stored.state

    set found to AppKv.get(state, "user:1")
    say found.value

    set snap to AppKv.snapshot(state).snapshot
    set historical to AppKv.snapshot_at(state, 1).snapshot

    set tx to AppKv.begin_transaction(state).tx
    set tx to AppKv.tx_put(tx, "user:2", "Grace").tx
    set tx to AppKv.tx_delete(tx, "user:1").tx
    set committed to AppKv.commit(tx)
    if committed.conflict is yes then
        say committed.message
    else
        set state to committed.state
    end

    set backup to AppKv.backup(state, "data.bak")
    set restored to AppKv.restore("data.bak", "restored.wal")

    set summary to AppKv.stats(state)
    say "keys: " + to_text(summary.keys)
end
```

Important functions:

| Function | Result |
| --- | --- |
| `version()` | app-kv version string. |
| `open_store(path)` | repairing open: `{ok, state, repaired, dropped, records, needs_repair, message}` |
| `open_store_readonly(path)` | non-repairing open with the same result shape |
| `load_store(path, allow_repair)` | internal open implementation used by both opens |
| `check_store(path)` | read-only `{ok, exists, records, next_seq, dropped, epoch, keys, bytes, terminated, normalized, needs_repair, message}` |
| `rewrite_wal(path, lines)` | atomically replace the WAL with canonical LF-terminated lines |
| `write_atomic_file(path, content, tag)` | unique exclusive temp + readback + rename writer; refuses symlink targets |
| `integrity_key()` / `process_env(name)` | optional `APP_KV_HMAC_KEY` from `/proc/self/environ` |
| `checksum_text(text)` / `hmac_sha256_hex(key, message)` | keyed HMAC-SHA256 or unkeyed SHA-256 integrity helper |
| `constant_time_equal(left, right)` | pure-Redblue fixed-length-safe comparison for digests |
| `is_finite_number(value)` / `is_whole_number(value)` | numeric shape guards |
| `command_exit_code(result)` | `0` for `ok: yes`, otherwise `1` |
| `main_result(arguments)` / `main(arguments)` | CLI result record / printing-compatible wrapper |
| `put(state, key, value)` | `{ok, state, message}` |
| `append_value(state, key, suffix)` | `{ok, state, existed, value, message}` |
| `get(state, key)` | `{ok, found, value, message}` |
| `delete(state, key)` | `{ok, state, existed, message}` |
| `rename_key(state, old_key, new_key)` | `{ok, state, existed, message}` |
| `key_exists(state, key)` | `yes` or `no` |
| `key_list(state)` | sorted list of keys |
| `entry_list(state)` | sorted list of `{key, value}` records |
| `scan(state, prefix)` | sorted list of matching `{key, value}` records |
| `version_list(state, key)` | ordered list of `{seq, op, value}` versions |
| `snapshot(state)` | `{ok, snapshot, message}` at the latest committed sequence |
| `snapshot_at(state, seq)` | `{ok, snapshot, message}` at a bounded historical sequence |
| `snapshot_get(snapshot, key)` | `{ok, found, value, message}` |
| `snapshot_has(snapshot, key)` | `yes` or `no` |
| `snapshot_key_list(snapshot)` | sorted keys visible in the snapshot |
| `snapshot_entry_list(snapshot)` | sorted `{key, value}` records in the snapshot |
| `snapshot_scan(snapshot, prefix)` | sorted matching records in the snapshot |
| `snapshot_stats(snapshot)` | `{ok, seq, epoch, keys, path, created, message}` |
| `begin_transaction(state)` | `{ok, tx, message}` with a fixed read snapshot |
| `tx_get(tx, key)` | `{ok, found, value, message}` from the read snapshot |
| `tx_has(tx, key)` | `yes` or `no` |
| `tx_keys(tx)` | sorted keys visible to the transaction |
| `tx_entries(tx)` | sorted `{key, value}` records visible to the transaction |
| `tx_scan(tx, prefix)` | sorted matching records visible to the transaction |
| `tx_put(tx, key, value)` | `{ok, tx, message}` |
| `tx_delete(tx, key)` | `{ok, tx, message}` |
| `tx_append(tx, key, suffix)` | `{ok, tx, existed, message}` considering pending writes |
| `tx_rename(tx, old_key, new_key)` | `{ok, tx, existed, message}` considering pending writes |
| `commit(tx)` | `{ok, state, applied, conflict, message}` |
| `rollback(tx)` | `{ok, state, message}` |
| `compact(state)` | `{ok, state, before_records, after_records, message}` |
| `backup(state, path)` | `{ok, backup_path, seq, records, keys, bytes, checksum, message}` |
| `read_backup(path)` | `{ok, header, records, lines, entries, versions, message}` |
| `backup_info(path)` | `{ok, path, seq, records, keys, created, checksum, source, message}` |
| `restore(backup_path, target_path)` | `{ok, state, restored, seq, records, keys, message}` |
| `stats(state)` | `{ok, keys, records, next_seq, epoch, repaired, dropped, recovered, path, bytes, message}` |
| `current_pid(root)` | OS process id read from `root/self/stat`, or `0`. |
| `default_lock_path(db_path)` | `db_path + ".lock"` or `""`. |
| `lock_payload(pid, session)` | a fresh lease payload record. |
| `lock_valid(owner)` | `yes` or `no` for a lease payload. |
| `read_lock(path)` | `{ok, owner, message}` without reclaiming. |
| `lock_status(path, root)` | `{ok, path, locked, stale, owner, message}`. |
| `acquire_lock(path, pid, session, root)` | `{ok, acquired, stale, owner, message}`. |
| `acquire_lock_aged(path, pid, session, root, max_age)` | same, reclaiming a heartbeat older than `max_age`. |
| `heartbeat_lock(path, pid, session)` | `{ok, refreshed, owner, message}` refreshing the matching owner. |
| `release_lock(path, pid)` | `{ok, message}` when owned by `pid`. |
| `release_lock_session(path, pid, session)` | `{ok, released, message}` when both match. |
| `run_command_locked(path, args, lock_path, stale_age)` | run a CLI command inside the lease. |

`state` values are immutable records. Every mutation returns a new `state`; use
the returned state for later calls. `scan`, `snapshot_scan`, and `tx_scan`
require a text prefix; a non-text prefix returns an empty list rather than
broadening the scan to every key.

## WAL format

Each line is:

```text
<checksum-hex> <json-record>
```

The checksum covers the exact JSON payload that follows the single space. With
no `APP_KV_HMAC_KEY` it is `hash_sha256(payload)`; with a key it is
`HMAC-SHA256(key, "app-kv:v1:" + payload)`. Unkeyed checksums detect accidental
corruption and optimistic tampering but are not authentication because anyone
who can write the file can recompute them. A record is one of:

```json
{"v": 1, "op": "put", "seq": 1, "key": "a", "value": "1", "gen": 0}
{"v": 1, "op": "delete", "seq": 2, "key": "a", "gen": 0}
{"v": 1, "op": "batch", "seq": 3, "ops": [{"op": "put", "key": "b", "value": "2"}, {"op": "delete", "key": "a"}], "gen": 0}
```

A batch is one WAL line, so a transaction is either completely present and valid
or completely absent. Sequence numbers are strictly increasing; normally they
are contiguous from `1`, but recovery preserves valid gaps left by dropped
corruption and sets `next_seq` to the last valid sequence plus one. A new WAL
starts at sequence `1`. The optional `gen` field records the compaction epoch;
when present it must be a non-negative whole number, and replay keeps the
largest value it sees, which lets a transaction detect that the WAL was
compacted after it began. Compaction resets the sequence because it rewrites a
self-contained snapshot as one batch record.

## MVCC and snapshots

Replay and every mutation maintain an ordered version chain per key. Each
version records its commit sequence, operation, and value. A snapshot captures a
materialized copy of the key set visible at a sequence, so it stays stable even
as the live store is changed or compacted.

`snapshot(state)` captures the latest committed sequence. `snapshot_at(state,
seq)` reconstructs the view at a historical sequence from the retained version
chains; a sequence below `0` is clamped to empty and a sequence past the end is
clamped to the latest commit. A snapshot reads never observe uncommitted work.

Transactions also capture a read snapshot and a read sequence. Reads through
`tx_get`, `tx_has`, `tx_keys`, `tx_entries`, and `tx_scan` reflect the
transaction's pending operations (read-your-own-write) over that fixed view;
`tx_append` and `tx_rename` likewise see pending writes. On commit the store
reopens the current WAL, rejects the commit if the store was compacted or reset
after the transaction began, rejects it with `conflict: yes` if any key in the
write set changed after the transaction's read sequence, and revalidates
conflicts immediately before appending the batch record. This is
first-committer-wins snapshot isolation: non-overlapping transactions can commit
without losing each other's writes.

## Online backup and restore

`backup(state, path)` first synchronizes the supplied state against the WAL so
a stale handle cannot capture an older committed view, then serializes the
retained committed history behind a manifest. Writes to the live store continue
normally, and the source WAL is never modified or truncated. The backup is
written to a unique exclusive-created temporary sibling, read back for
verification, and renamed into place, so a crash during backup leaves any
previous backup intact.

The first line is a JSON manifest:

```json
{"format": "app-kv-backup", "v": 1, "source": "data.wal", "seq": 4, "records": 4, "keys": 2, "created": 1700000000, "body_sha256": "...", "gapped": false}
```

When `APP_KV_HMAC_KEY` is set, the manifest also carries `manifest_mac` over the
canonical manifest fields; a keyed reader rejects a missing or mismatching MAC.
The rest of the file is the normal checksummed WAL history through the captured
sequence. `read_backup` validates the manifest shape, non-negative whole-number
sequence/counts/creation time, body checksum (and MAC when keyed), every record
checksum, sequence order (`gapped: true` permits strictly increasing gaps while
`gapped: false` requires contiguous numbering from `1`), the final sequence, and
the manifest's record and key counts before returning any records. Symlink and
non-regular backup paths are rejected. `backup_info` exposes the validated
summary without restoring.

`restore(backup_path, target_path)` validates the backup, writes the WAL history
through the same unique-temp atomic writer, and reopens the restored store. The
restored store keeps the original version history, so historical snapshots and
`snapshot_at` continue to work. Restoring over an existing target replaces it.

Both `backup` and `restore` compare lexically normalized paths and reject a
backup path that aliases the live WAL, or a restore source that aliases the
target, including `.`/`..` segments, duplicate separators, and trailing slashes.
They also reject legacy `.tmp`/`.compact` alias collisions for compatibility;
actual temporary writer names are unique and exclusive-created. Direct symlink
targets are rejected via `path.lstat` before reads, writes, and renames, but
canonical hardlink/parent-symlink identity still depends on core no-follow APIs
(see ledger KV-004/KV-005).

## Recovery and compaction

On open, the store parses every nonblank line independently with BOM/CRLF
normalization. A line is applied only after its checksum and shape are valid and
its sequence number is strictly greater than the last applied sequence. Invalid,
checksum-bad, unsupported, or non-increasing records are dropped and counted in
`dropped`; valid later records are still salvaged, and valid gaps in the sequence
are preserved without rewriting. A whitespace-only line is ignored. The repaired
WAL always ends with a newline: if the file is non-empty but its final byte is
not `\n` (for example after an export stripped it, or a crash persisted all
bytes but not the terminator), the valid lines are rewritten with a trailing
newline. A UTF-8 BOM at the start of the file and CRLF line endings are stripped
before checksum validation and the WAL is rewritten with canonical LF records.
Whenever anything was dropped or normalized, the valid lines are written to a
unique exclusive temp file, verified by readback, and atomically renamed over the
WAL, so the next append cannot sit behind a corrupt record.

Read-only opens (`open_store_readonly`), `check_store(path)`, and read-only CLI
commands never repair or rewrite the WAL, so inspection and reads leave corrupt
files byte-for-byte intact. `open_store(path)` and write/recover CLI paths
repair when needed and report `repaired`/`dropped`/`records`.

`compact` writes the live key set as one batch record through the unique-temp
atomic writer and renames it over the WAL. It also collapses the version chains
to the live values and increments the compaction epoch. When the live store is
empty but history or an epoch still needs to be preserved, compaction writes an
empty batch marker so the epoch survives a reopen; a pristine empty store
compacts to an empty file. A crash before the rename leaves the old WAL intact.
Existing materialized snapshots remain readable after compaction, while
transactions begun before the compaction are rejected on commit.

## ACID notes

- **Atomicity**: a single mutation is one record; a transaction is one batch
  record. Recovery never applies half a record or half a transaction. Rewrites,
  compaction, backup, restore, and lock heartbeat/atomic updates stage a unique
  `files.create_exclusive` temporary sibling, verify its content, and use
  `files.rename` so readers see old or new contents, never a partial file; failed
  staged writes are cleaned up.
- **Consistency**: every replayed record is validated before it is applied, keys
  must be non-empty text, values must be text, and numeric fields must be finite
  non-negative whole numbers within the safe range. Unkeyed SHA-256 detects
  corruption/tampering; set `APP_KV_HMAC_KEY` for HMAC-SHA256 authenticated
  records, backup bodies, and manifest MACs (unkeyed mode is not authentication).
- **Isolation**: transactions read a fixed MVCC snapshot with
  read-your-own-write views over pending operations, buffer operations until
  `commit`, and use first-committer-wins conflict detection. A commit reopens
  the WAL, detects compaction/reset/history changes, and revalidates conflicts
  immediately before appending. The store is designed for one writer per
  process.
- **Concurrency**: `--lock PATH` enables an advisory cooperative writer lease.
  A lease records bounded owner PID, session, heartbeat, and heartbeat count
  fields; future timestamps, oversized/symlinked/corrupt files, and foreign
  owners are rejected. Stale owners (dead PID, invalid payload, or aged
  heartbeat) are reclaimed under an exclusive `.reclaim` guard using a unique
  tombstone and revalidation; `heartbeat_lock` updates only the matching session
  atomically; release detaches and revalidates ownership, restoring the lock if
  it changed instead of deleting a foreign/corrupt lock. Mutating calls
  reconcile their state against the WAL before appending, so a stale handle
  rebases onto the latest committed sequence instead of writing a duplicate
  record. Because Redblue exposes no OS advisory lock, no-replace rename, or
  atomic conditional append, a small check-then-rename/append race remains for
  cross-process writers.
- **Durability**: the WAL is appended before the in-memory state changes. The
  Redblue standard library does not expose `fsync`/`fdatasync` or directory
  flush, so durability against sudden power loss relies on the operating system's
  writeback policy even though staged rewrites use readback verification and
  atomic rename. This and the remaining no-follow/conditional-append gaps are
  recorded in `docs/ledger/app-kv.md` and the shared findings ledger.

## Tests

From `apps/app-kv`:

```sh
rb test
```

The suite covers WAL encoding, checksum rejection, malformed records, missing
files, put/get/delete, overwrite, empty values, sorted keys and scans, Unicode and
newline values, transactions, rollback, torn batch records, torn tails,
unterminated WAL tails, whitespace-only tails, corrupt middle records, sequence
gaps, WALs that do not start at sequence one, invalid store paths, compaction
(including a store emptied by deletes), statistics, validation, the CLI (including
missing `--db` values and empty transactions), MVCC snapshot stability,
historical reads (including negative sequences), transaction conflict detection,
compaction epochs, online backups, malformed manifests, manifest and body
tampering, forged manifest counts and sequence gaps, filesystem failures during
backup and restore, empty and compacted-empty backup/restore round trips, restore,
and backup/restore round trips.

The Slice 3 suite adds global option parsing (`--db=PATH`, `-f=PATH`,
`--lock=PATH`, `--lock-stale-age`, `--no-lock`), version reporting, BOM and CRLF
recovery and read-only `check`/`check_store` integrity reporting, append/rename
with MVCC-visible batches, transaction append/rename including pending writes,
WAL reset conflict detection, cooperative lease acquisition/reentrancy/stale
reclamation/session release, lease-protected CLI commands, BOM-tolerant backup
reads, stricter manifest validation, and directory/missing-parent path failures
without partial files.

The Slice 3 hardening suite adds rejection of malformed compaction epochs
(non-numeric, negative, fractional) while still accepting absent/null epochs,
backup/restore collisions with legacy `.tmp`/`.compact` path aliases, delete
of missing keys, empty append suffixes, Unicode and spaced keys, snapshot and
version clamping at zero and past the end, BOM-only and duplicate-sequence WALs,
unsupported versions and zero sequences, read-only command argument coverage,
malformed writer-lease payloads and paths, and write-set conflicts for delete
and rename transactions.

The Slice 5 hardening suite adds strict lease payload/PID validation, direct
coverage of deterministic helper functions and their malformed inputs,
temporary-file cleanup when rewrite, backup, or compaction renames fail,
manifest creation-time validation, empty and whitespace-only store option
rejection, aged lease reclamation, and the remaining CLI aliases.

The Slice 8 edge suite adds non-empty CLI `versions` output and command-alias
coverage, snapshot and transaction helper rejection at invalid boundaries,
same-length WAL replacement conflict detection, lease heartbeat and
session-checked release failures, duplicate-sequence recovery and read-only
check behavior, restore source/target validation and safety, and direct helper,
header, path, and backup-input boundary checks.
