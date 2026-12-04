# app-kv

An embedded, single-process ACID key-value store written in pure Redblue. Every
mutation is appended to a checksummed write-ahead log (WAL) before it is applied
in memory, so a process crash can be recovered by replaying the log.

## Features

- Text keys and text values, including empty values and values containing
  newlines, tabs, quotes, and Unicode.
- Append-only WAL with one SHA-256 checksum per record.
- Atomic multi-key transactions committed as one checksummed batch record.
- Crash recovery that stops at the first torn, corrupt, or out-of-sequence
  record and repairs the log so later appends remain recoverable.
- Automatic prefix scans and deterministic, key-sorted listings.
- WAL compaction that rewrites only the live key set.
- Line-oriented CLI for scripting and manual inspection.

## Layout

- `src/app-kv.rb` - store, WAL, recovery, transactions, compaction, and CLI.
- `modules/AppKv.rb` and `src/modules/AppKv.rb` - import links so
  `import AppKv` resolves from the project root and from `src/`.
- `tests/app-kv_test.rb` - deterministic unit and integration tests.
- `redblue.manifest` / `rb.toml` - project metadata.

## Run

From `apps/app-kv`:

```sh
rb run src/app-kv.rb put greeting hello
rb run src/app-kv.rb get greeting
rb run src/app-kv.rb keys
rb run src/app-kv.rb list
rb run src/app-kv.rb scan user:
rb run src/app-kv.rb stats
rb run src/app-kv.rb compact
```

The default store is `.app-kv.wal` in the current directory. Choose another path
with `--db` or `-f` before the command:

```sh
rb run src/app-kv.rb --db /tmp/example.wal put greeting hello
```

## CLI commands

| Command | Description |
| --- | --- |
| `put KEY VALUE...` | Store a value. |
| `get KEY` | Print a value or fail when the key is missing. |
| `delete KEY` | Delete a key; deleting a missing key is harmless. |
| `has KEY` | Print `yes` or `no`. |
| `keys [PREFIX]` | List matching keys in sorted order. |
| `list [PREFIX]` | List matching `key = value` entries. |
| `scan PREFIX` | List entries whose keys start with `PREFIX`. |
| `stats` | Show key count, WAL record count, sequence, and recovery state. |
| `compact` | Rewrite the WAL with only the live key set. |
| `recover` | Open the store, replay the WAL, and report any repair. |
| `txn --put KEY VALUE ... --delete KEY ...` | Commit a batch atomically. |
| `help` | Show usage. |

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

    set tx to AppKv.begin_transaction(state).tx
    set tx to AppKv.tx_put(tx, "user:2", "Grace").tx
    set tx to AppKv.tx_delete(tx, "user:1").tx
    set committed to AppKv.commit(tx)
    set state to committed.state

    set summary to AppKv.stats(state)
    say "keys: " + to_text(summary.keys)
end
```

Important functions:

| Function | Result |
| --- | --- |
| `open_store(path)` | `{ok, state, repaired, dropped, records, message}` |
| `put(state, key, value)` | `{ok, state, message}` |
| `get(state, key)` | `{ok, found, value, message}` |
| `delete(state, key)` | `{ok, state, existed, message}` |
| `key_exists(state, key)` | `yes` or `no` |
| `key_list(state)` | sorted list of keys |
| `entry_list(state)` | sorted list of `{key, value}` records |
| `scan(state, prefix)` | sorted list of matching `{key, value}` records |
| `begin_transaction(state)` | `{ok, tx, message}` |
| `tx_put(tx, key, value)` | `{ok, tx, message}` |
| `tx_delete(tx, key)` | `{ok, tx, message}` |
| `commit(tx)` | `{ok, state, applied, message}` |
| `rollback(tx)` | `{ok, state, message}` |
| `compact(state)` | `{ok, state, before_records, after_records, message}` |
| `stats(state)` | `{ok, keys, records, next_seq, repaired, dropped, recovered, path, message}` |

`state` values are immutable records. Every mutation returns a new `state`; use
the returned state for later calls.

## WAL format

Each line is:

```text
<sha256-hex> <json-record>
```

The checksum covers the exact JSON payload that follows the single space. A
record is one of:

```json
{"v": 1, "op": "put", "seq": 1, "key": "a", "value": "1"}
{"v": 1, "op": "delete", "seq": 2, "key": "a"}
{"v": 1, "op": "batch", "seq": 3, "ops": [{"op": "put", "key": "b", "value": "2"}, {"op": "delete", "key": "a"}]}
```

A batch is one WAL line, so a transaction is either completely present and valid
or completely absent. Sequence numbers are contiguous from `1` in the current
file. Compaction resets the sequence because it rewrites a self-contained
snapshot as one batch record.

## Recovery and compaction

On open, the store replays records in order. It applies a record only after its
checksum and shape are valid. At the first blank-free invalid record, sequence
gap, or checksum mismatch, replay stops and the invalid suffix is dropped. If
anything was dropped, the valid prefix is written to a temporary file and
atomically renamed over the WAL, so the next append cannot sit behind a corrupt
record.

`compact` writes the live key set as one batch record to a temporary file and
renames it over the WAL. A crash before the rename leaves the old WAL intact.

## ACID notes

- **Atomicity**: a single mutation is one record; a transaction is one batch
  record. Recovery never applies half a record or half a transaction.
- **Consistency**: every replayed record is validated before it is applied, and
  keys must be non-empty text while values must be text.
- **Isolation**: transactions buffer operations until `commit`; uncommitted
  operations are never written or visible. The store is designed for one writer
  per process.
- **Durability**: the WAL is appended before the in-memory state changes. The
  Redblue standard library does not expose `fsync`/`fdatasync`, so durability
  against sudden power loss relies on the operating system's writeback policy.
  This and the absence of cross-process file locking are recorded in
  `docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md`.

## Tests

From `apps/app-kv`:

```sh
rb test
```

The suite covers WAL encoding, checksum rejection, malformed records, missing
files, put/get/delete, overwrite, sorted keys and scans, Unicode and newline
values, transactions, rollback, torn batch records, torn tails, corrupt middle
records, sequence gaps, compaction, statistics, validation, and the CLI.
