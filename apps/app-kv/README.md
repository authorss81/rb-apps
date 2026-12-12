# app-kv

An embedded, single-process ACID key-value store written in pure Redblue. Every
mutation is appended to a checksummed write-ahead log (WAL) before it is applied
in memory, so a process crash can be recovered by replaying the log. Committed
versions are retained in memory for MVCC snapshots, and a validated online
backup can be taken while writes continue.

## Features

- Text keys and text values, including empty values and values containing
  newlines, tabs, quotes, and Unicode.
- Append-only WAL with one SHA-256 checksum per record.
- Atomic multi-key transactions committed as one checksummed batch record.
- Crash recovery that stops at the first torn, corrupt, or out-of-sequence
  record and repairs the log so later appends remain recoverable. A UTF-8 BOM
  on the first record and CRLF line endings are normalized during replay.
- Read-only WAL integrity inspection (`check`) that never repairs or truncates.
- Automatic prefix scans and deterministic, key-sorted listings.
- Atomic `append` and `rename` operations, prefix counts, and aliases for common
  commands (`set`, `exists`, `move`, `info`).
- Optional cooperative writer lease with PID liveness, heartbeat age, stale
  owner reclamation, and session-checked release.
- MVCC version chains with immutable, consistent snapshots and historical reads
  by committed sequence number.
- Snapshot-isolated transactions with first-committer-wins write conflict
  detection.
- WAL compaction that rewrites only the live key set and preserves MVCC
  visibility through a monotonically increasing compaction epoch.
- Online backup with a self-describing, checksummed manifest, backup inspection,
  and atomic restore.
- Line-oriented CLI for scripting and manual inspection.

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
- `tests/app-kv_slice10_edge_test.rbl` - direct store-state, snapshot, and
  transaction validator coverage, non-text record-line rejection, blank backup
  source rejection, CLI numeric/empty-read boundaries, and stale concurrent
  handle rebasing across reopens.
- `tests/app-kv_slice11_hardening_test.rbl` - helper and path boundary coverage,
  malformed operation/record/backup-manifest validation, duplicate/gap WAL
  recovery, negative snapshot rejection, empty compaction and stale-handle
  rebasing, lease payload/aged-owner fail-closed behavior, CLI alias
  completeness, and Unicode/multiline persistence.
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
live store, so they cannot repair or truncate a corrupt WAL. `check` inspects
the WAL read-only and reports `needs_repair`; `restore` validates its backup
before replacing the target.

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
| `open_store(path)` | `{ok, state, repaired, dropped, records, message}` |
| `check_store(path)` | read-only `{ok, exists, records, next_seq, dropped, epoch, keys, bytes, terminated, normalized, needs_repair, message}` |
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
<sha256-hex> <json-record>
```

The checksum covers the exact JSON payload that follows the single space. A
record is one of:

```json
{"v": 1, "op": "put", "seq": 1, "key": "a", "value": "1", "gen": 0}
{"v": 1, "op": "delete", "seq": 2, "key": "a", "gen": 0}
{"v": 1, "op": "batch", "seq": 3, "ops": [{"op": "put", "key": "b", "value": "2"}, {"op": "delete", "key": "a"}], "gen": 0}
```

A batch is one WAL line, so a transaction is either completely present and valid
or completely absent. Sequence numbers are contiguous from `1` in the current
file. The optional `gen` field records the compaction epoch; when present it
must be a non-negative whole number, and replay keeps the largest value it sees,
which lets a transaction detect that the WAL was compacted after it began.
Compaction resets the sequence because it rewrites a self-contained snapshot as
one batch record.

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
`tx_get`, `tx_has`, `tx_keys`, `tx_entries`, and `tx_scan` use that fixed view.
On commit the store reopens the current WAL, rejects the commit if the store was
compacted after the transaction began, and rejects it with `conflict: yes` if
any key in the write set changed after the transaction's read sequence. This is
first-committer-wins snapshot isolation: non-overlapping transactions can commit
without losing each other's writes.

## Online backup and restore

`backup(state, path)` serializes the retained committed history behind a
manifest. Writes to the live store continue normally, and the source WAL is
never modified or truncated. The backup is written to a temporary file and
renamed into place, so a crash during backup leaves any previous backup intact.

The first line is a JSON manifest:

```json
{"format": "app-kv-backup", "v": 1, "source": "data.wal", "seq": 4, "records": 4, "keys": 2, "created": 1700000000, "body_sha256": "..."}
```

The rest of the file is the normal checksummed WAL history through the captured
sequence. `read_backup` validates the manifest shape, the body checksum, every
record checksum, contiguous sequence numbers, and the manifest's record and key
counts before returning any records. `backup_info` exposes the validated summary
without restoring.

`restore(backup_path, target_path)` validates the backup, writes the WAL history
to a temporary file, and atomically renames it over the target. The restored
store keeps the original version history, so historical snapshots and
`snapshot_at` continue to work. Restoring over an existing target replaces it.

Both `backup` and `restore` compare lexically normalized paths and reject a
backup path that aliases the live WAL, or a restore source that aliases the
target, including `.`/`..` segments, duplicate separators, and trailing slashes.
They also reject paths that collide with the internal `.tmp`/`.compact` working
files used by repair, compaction, backup, and restore, so a backup can never
overwrite a pending store temp file. Canonical symlink and hardlink identity
requires a core API (see ledger KV-004), so only lexical aliases are detected.

## Recovery and compaction

On open, the store replays records in order. It applies a record only after its
checksum and shape are valid. At the first blank-free invalid record, sequence
gap, or checksum mismatch, replay stops and the invalid suffix is dropped. The
repaired WAL always ends with a newline: if the file is non-empty but its final
byte is not `\n` (for example after an export stripped it, or a crash persisted
all bytes but not the terminator), the valid prefix is rewritten with a trailing
newline. A whitespace-only tail without a newline is normalized the same way, so
the next append can never concatenate two records onto one line. A UTF-8 BOM at
the start of the file and CRLF line endings are stripped before checksum
validation and the WAL is rewritten with canonical LF records. Whenever anything
was dropped or normalized, the valid prefix is written to a temporary file and
atomically renamed over the WAL, so the next append cannot sit behind a corrupt
record.

`check_store(path)` (CLI `check`) performs the same replay inspection without
writing, so operators can detect a torn tail, BOM/CRLF normalization, dropped
records, or a sequence gap before opening the store. `open_store` then repairs
the same condition atomically.

`compact` writes the live key set as one batch record to a temporary file and
renames it over the WAL. It also collapses the version chains to the live values
and increments the compaction epoch. When the live store is empty but history or
an epoch still needs to be preserved, compaction writes an empty batch marker so
the epoch survives a reopen; a pristine empty store compacts to an empty file. A
crash before the rename leaves the old WAL intact. Existing materialized
snapshots remain readable after compaction, while transactions begun before the
compaction are rejected on commit.

## ACID notes

- **Atomicity**: a single mutation is one record; a transaction is one batch
  record. Recovery never applies half a record or half a transaction.
- **Consistency**: every replayed record is validated before it is applied, and
  keys must be non-empty text while values must be text.
- **Isolation**: transactions read a fixed MVCC snapshot, buffer operations
  until `commit`, and use first-committer-wins conflict detection. A commit also
  detects a WAL that was truncated or reset after the transaction read its
  snapshot. The store is designed for one writer per process.
- **Concurrency**: `--lock PATH` enables an advisory cooperative writer lease.
  A lease records the owner PID, session, heartbeat, and heartbeat count; a
  stale owner (dead PID, invalid payload, or aged heartbeat) can be reclaimed,
  and `heartbeat_lock` refreshes the matching session without changing owners.
  Mutating calls reconcile their state against the WAL before appending, so a
  stale handle rebases onto the latest committed sequence instead of writing a
  duplicate record. Because Redblue has no atomic exclusive-create or OS file
  lock, a small check-then-rename race remains for cross-process writers.
- **Durability**: the WAL is appended before the in-memory state changes. The
  Redblue standard library does not expose `fsync`/`fdatasync`, so durability
  against sudden power loss relies on the operating system's writeback policy.
  This and the absence of cross-process file locking are recorded in
  `docs/ledger/app-kv.md` and the shared findings ledger.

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
backup/restore collisions with internal `.tmp`/`.compact` working files, delete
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

The Slice 10 edge suite adds direct coverage for the store-state, snapshot,
transaction, and transaction-view validators; rejection of non-text record
lines, fractional snapshot sequences, malformed transaction snapshots/states,
and blank backup sources; CLI count/scan/lock-info/getat boundary behavior; and
stale concurrent handles rebasing onto the latest committed WAL.
