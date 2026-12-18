# rb-redis

`rb-redis` is a pure-Redblue RESP2 key-value engine packaged as an embeddable,
deterministic multi-client library. It parses the Redis wire protocol, keeps an
in-memory keyspace, and multiplexes independent connection buffers through
`accept`, `data`, `close`, `eof`, `tick`, and `shutdown` events. It does not
bind a TCP port: Redblue exposes no server-socket API, so production use is
either in-process embedding through `dispatch_event`/`feed_client` or a
transport adapter supplied by the host. It must not be presented as a live
network daemon.

Slice 2 focuses on concurrent client handling and production hardening:
checksummed snapshot persistence, append-only replay, optimistic transactions,
and a complete CLI. The event loop is pure user-space state, so tests can
interleave commands from many clients without a real network and without
timing-dependent sleeps.

## Features

- RESP2 command parser for multibulk arrays, bulk strings, simple strings,
  integers, null bulks, inline commands, quoted arguments, and pipelined input.
- Incremental parsing: a partial frame stays buffered until the rest arrives.
- Independent per-client input and output buffers with configurable input and
  output buffer limits.
- Connection admission control with a configurable maximum client count and
  rejected-connection accounting.
- Graceful `eof`/`half_close` draining, whole-server `shutdown` that flushes
  every queued reply, and idle-client reaping driven by `tick` events.
- Shared keyspace across all clients, automatic client ids, explicit closes,
  and clean rejection of data for disconnected clients.
- Deterministic event loop that records a transcript of replies by event step
  and client id.
- Virtual TCP listener table with host, port, backlog, per-listener connection
  limits, a pending accept queue, and accepted/rejected accounting. Real socket
  binding still reports `[BLOCKED_BY_CORE]` (`REDIS-001`).
- Readiness planner that reports readable, writable, closing, and
  pending-accept descriptors, mirroring what `select`/`poll` would expose.
- Fair service loop with per-client command budgets and partial output writes,
  so a busy client cannot starve its peers or hold an unbounded write buffer.
- String commands: `SET`, `SETEX`, `PSETEX`, `GET`, `GETSET`, `GETDEL`,
  `SETNX`, `APPEND`, `STRLEN`, `MGET`, `MSET`, `DEL`, `EXISTS`, `TYPE`,
  `KEYS`, `DBSIZE`, and `FLUSHDB`.
- Counter commands: `INCR`, `DECR`, `INCRBY`, and `DECRBY`, including integer
  validation errors.
- Connection commands: `PING`, `ECHO`, `CLIENT ID`, `CLIENT GETNAME`,
  `CLIENT SETNAME`, `CLIENT LIST`, `CLIENT INFO`, `CLIENT KILL`, `COMMAND`
  (`COUNT`, `INFO`, `DOCS`), `INFO`, `SELECT`, and `QUIT`.
- Redis-compatible globbing in `KEYS` with `*`, `?`, bracket classes
  (`[abc]`, `[^abc]`, `[a-z]`), and backslash escaping.
- Checksummed snapshots (`SNAPSHOT_FORMAT`) with atomic temporary-file
  replacement, `.bak` rotation, corrupt-primary recovery, duplicate-key
  warnings, safe empty-store round trips, constant-time checksum comparison,
  size/entry/clock/deadline validation bounds, and an optional keyed integrity
  mode (`snapshot_key` / `--snapshot-key`). Unkeyed mode remains a
  corruption-only SHA-256 checksum; keyed mode writes
  `integrity: "hmac-sha256-v1"` with a `keyed-sha256-v1` profile marker and
  refuses mismatched or missing keys.
- Append-only persistence: RESP command logs replay deterministically and
  recover from truncated tails, while `aof_rewrite` produces a compact log
  from the current keyspace.
- Automatic append-only mode (`CONFIG SET appendonly yes`) logs every
  successful write command, including writes committed by `EXEC`, while
  skipping reads, failed writes, and aborted transactions. Relative expiry
  arguments are rewritten to absolute `EXAT`/`PXAT`/`EXPIREAT`/`PEXPIREAT`
  deadlines before logging, so a delayed restart cannot extend TTLs.
- CLI `--aof FILE` reuses that same write filter for `--command`,
  `--command-file`, and `--events` runs: only replies that actually changed
  the keyspace reach the log, reads and failed writes are skipped, and
  relative expiry options are normalized exactly as in automatic mode.
  `--appendonly no` replays an existing log without appending new writes.
- AOF verification and repair (`aof_verify`, `aof_repair`) detect truncated or
  corrupt frames, preserve the original file as `FILE.bak`, and retain the
  valid prefix for recovery.
- Runtime configuration with `CONFIG GET`, `CONFIG SET`, and
  `CONFIG RESETSTAT`, key introspection with `COMMAND GETKEYS`, and Redis
  client metadata through `CLIENT SETINFO LIB-NAME`/`LIB-VER`.
- Optional authentication with `AUTH` (single password or `AUTH default PW`)
  and `CONFIG SET requirepass PW` / `--requirepass PW`. Servers are open by
  default; when a password is configured, every command except `AUTH` and
  `QUIT` (including `PING`, `PING <payload>`, admin and persistence commands,
  and queued `EXEC` equivalents) requires an authenticated client and otherwise
  returns `-NOAUTH Authentication required.`. Password and snapshot MAC checks
  reject empty or whitespace-only secrets at configuration time instead of
  silently disabling auth/integrity, reject empty inputs at comparison time,
  compare full 256-bit SHA-256 digests in constant time independent of input
  length, and never reflect attacker-controlled payloads before authentication.
  `CONFIG GET requirepass` and `--print-config` return `******` instead of the
  shared secret, so an authenticated client cannot recover the password.
- Atomic persistence writes use randomized unique temporary siblings and
  re-check symlink targets before rename; the first snapshot save rewrites any
  stale `.bak` generation so corrupt-primary recovery cannot resurrect unrelated
  data. Filesystem probe errors fail closed instead of disabling containment.
- Safe relative persistence paths: `CONFIG SET dbfilename`/`appendfilename`,
  explicit `SAVE`/`BGSAVE`/`BGREWRITEAOF` arguments, snapshot/AOF helpers, and
  CLI `--load`/`--save`/`--aof` reject absolute paths, `~`, backslashes,
  control characters, empty segments, and `.`/`..` traversal segments. Relative
  paths such as `tests/data.snapshot` remain supported.
- Bounded strings: `CONFIG SET max-value-size N` and CLI `--max-value-size N`
  configure the maximum string value size (default 1 MiB, capped at
  `MAX_STRING_SIZE`). `SET`, `SETEX`, `PSETEX`, `GETSET`, `SETNX`, `MSET`,
  `APPEND`, and `SETRANGE` enforce the limit before mutating state.
- Protocol hardening: RESP error messages strip CR/LF and control characters
  and are capped at `MAX_INLINE_LENGTH`, live commands reject null bulk
  arguments (as do AOF/replay frames), inline commands cap token length and
  argument count, glob commands share a per-command step budget, each `data`
  event runs a bounded number of commands (`DEFAULT_MAX_COMMANDS`), bulk
  payloads are framed byte-exactly for multibyte text, and integer/TTL/deadline
  arithmetic uses exact decimal-string helpers at int64 boundaries with
  safe-integer clock clamping.
- AOF append failures roll back the in-memory mutation; transactional `EXEC`
  also restores the AOF file contents and in-memory state when logging fails.
- Persistence commands `SAVE`, `BGSAVE`, `LASTSAVE`, and `BGREWRITEAOF`, plus
  `INFO` persistence counters. Snapshots also carry the logical clock.
- Optimistic concurrency with `WATCH`/`UNWATCH`, per-key version tracking, and
  `MULTI`/`EXEC`/`DISCARD` transactions that abort atomically on conflict.
- CLI event replay from JSON for reproducible multi-client scripts, plus
  `--load`, `--save`, `--aof`, `--appendonly`, `--print-config`,
  `--verify-aof`, `--repair-aof`, `--verify-snapshot`, `--max-input`,
  `--max-output`, `--max-clients`, `--idle-timeout`, `--now`, and
  `--version`.

## Layout

```text
apps/rb-redis/
  README.md
  rb.toml
  redblue.manifest
  src/modules/RbRedis.rbl             canonical entry point for new runs
  src/modules/RbRedis.rb              protocol, store, persistence, transactions, event loop, CLI
  src/modules/RbRedis.rb           mirror of src/modules/RbRedis.rb for `rb test` (keep in sync)
  src/src/modules/RbRedis.rb       mirror of src/modules/RbRedis.rb for `src/` imports (keep in sync)
  tests/rb-redis_test.rb       deterministic unit and integration tests
  tests/rb-redis_slice2_hardening_test.rbl
                               persistence, transaction, and CLI edge cases
  tests/rb-redis_slice2_features_test.rbl
                               TTL, SET options, SCAN, range, rename, and
                               snapshot/AOF expiry round-trip coverage
  tests/rb-redis_slice2_edgecases_test.rbl
                               option parsing, malformed numeric arguments,
                               and restored-server client admission edges
  tests/rb-redis_edge_test.rbl additional atomic-write, recovery, metadata,
                               and CLI boundary edge cases
  tests/rb-redis_slice2_recovery_edge_test.rbl
                               int64 boundaries, conditional expiry modes,
                               malformed RESP, multibyte snapshots, AOF repair
                               prefixes, TTL-preserving mutations, and CLI limits
  tests/rb-redis_slice3_hardening_test.rbl
                               automatic AOF, verify/repair, CONFIG,
                               CLIENT SETINFO, COMMAND GETKEYS, and CLI modes
  tests/rb-redis_slice3_edge_test.rbl
                               SETEX/PSETEX, absolute AOF deadlines, delayed
                               restart expiry, and mixed durable writes
  tests/rb-redis_slice3_final_hardening_test.rbl
                               multibyte AOF byte offsets, truncated whitespace
                               tails, expiry overflow rejection, and keyless
                               FLUSHALL metadata
  tests/rb-redis_slice2_cli_durability_test.rbl
                               CLI write-only AOF logging for commands, command
                               files, and events, replay-only mode, relative
                               expiry normalization, event error recovery, and
                               clean-log repair idempotence
  tests/rb-redis_hardening_adversarial_test.rbl
                               CRLF error injection, AUTH/admin gating, path
                               traversal rejection, value-size limits, command
                               budgets, multibyte framing/ranges, keyed snapshot
                               integrity and bounds, AOF rollback, and int64
                               arithmetic boundaries
```

## Run

From `apps/rb-redis`:

```sh
rb run src/modules/RbRedis.rb --help
rb run src/modules/RbRedis.rb --command PING
rb run src/modules/RbRedis.rb --events events.json
rb run src/modules/RbRedis.rb --listen 6379
```

`--command TEXT` accepts either one shell argument or several. A single
argument is parsed as inline command text; two or more arguments are encoded
directly as one RESP multibulk command, so spaces and empty values are
preserved. Repeating `--command` pipelines several commands against one server:

```sh
rb run src/modules/RbRedis.rb --command SET greeting "hello world"
rb run src/modules/RbRedis.rb --command SET blank ""
rb run src/modules/RbRedis.rb --command SET greeting "hello world" --command GET greeting
```

Each invocation starts a fresh in-memory server, so separate invocations do not
share state. Use an event file to script a sequence of commands against one
server.

## Event files

An event file is a JSON list. `accept` creates a connection, `data` feeds bytes
to one client, `close` removes it, `eof` drains queued replies and closes
gracefully, `tick` advances the logical clock and reaps idle clients, and
`shutdown` flushes every client and stops accepting connections. `client` is
optional for `accept`; when omitted the server assigns the next id. Any event
may carry a numeric `now` field, which becomes the server clock for that event.

```json
[
  {"kind": "accept", "client": 1},
  {"kind": "accept", "client": 2},
  {"kind": "data", "client": 1, "data": "SET greeting hello\r\nPING\r\n"},
  {"kind": "data", "client": 2, "data": "GET greeting\r\n"},
  {"kind": "tick", "now": 30},
  {"kind": "eof", "client": 1}
]
```

Replay prints every queued reply in event order. The output is the raw RESP
stream, so the two successful commands in the example produce:

```text
+OK\r\n+PONG\r\n$5\r\nhello\r\n
```

Unknown event kinds, duplicate accepts, malformed protocol data, and data for
missing clients are reported as errors without stopping the rest of the script.
Each error names the failing event step, and the CLI still prints the partial
RESP output produced before the failure. Redblue has no process-exit API, so the
CLI prints a diagnostic but cannot return a non-zero exit code (see `REDIS-003`).

## Persistence

Snapshots are checksummed text records: a SHA-256 digest, one space, the JSON
payload, and a trailing newline. `save_snapshot` writes a temporary file and
renames it into place, rotating the previous snapshot to `PATH.bak`. If the
primary file is corrupt, `load_snapshot` transparently falls back to the backup
and reports `recovered` as `yes`. A snapshot stores the full keyspace and the
logical clock, so replay after a restart keeps idle-time accounting stable.

Paths are sandboxed to safe relative paths (see Features); absolute paths,
traversal segments, malformed paths, and detected symlink components are
rejected before any read or write, with best-effort lstat/realpath and
parent-listing probes (`REDIS-007`). Persistence reads apply size caps before
decoding and check post-read byte length (`REDIS-008`); writes use a temporary
file plus rename.
Decoding rejects snapshots larger than 4 MiB or with more than 10,000 entries,
validates int64 deadline and safe clock ranges, and compares checksums in
constant time. Setting `snapshot_key` (or CLI `--snapshot-key`) enables
`hmac-sha256-v1` integrity; a keyed snapshot requires the matching key and an
unkeyed snapshot cannot be loaded by a keyed server. Because Redblue exposes no
working native HMAC API (`REDIS-006`), `hmac_sha256` is implemented in pure
Redblue over `hash_sha256` with ipad/opad blocks and computes the MAC over the
`rb-redis-snapshot-v1:` domain prefix plus the encoded payload body.

```sh
rb run src/modules/RbRedis.rbl --command SET greeting hello --save data.snapshot
rb run src/modules/RbRedis.rbl --load data.snapshot --command GET greeting
rb run src/modules/RbRedis.rbl --aof data.aof --appendonly yes --command SET counter 1
rb run src/modules/RbRedis.rbl --verify-aof data.aof
rb run src/modules/RbRedis.rbl --repair-aof data.aof
rb run src/modules/RbRedis.rbl --verify-snapshot data.snapshot --snapshot-key secret
rb run src/modules/RbRedis.rbl --print-config --max-clients 64 --idle-timeout 30
rb run src/modules/RbRedis.rbl --command CONFIG GET requirepass --requirepass secret
```

Append-only files are raw RESP command frames. `aof_replay` applies every
complete frame and tolerates a truncated final frame (reporting `recovered`),
while a malformed frame stops replay and returns `ok` as `no`. Whitespace
between frames is ignored as a no-op consistently by `aof_verify`,
`aof_replay`, and `aof_repair`; a whitespace-only tail is reported as a
truncated tail. `aof_rewrite` writes one `SET` per live key through a temporary
file and rename using a linear chunk join. Snapshot loads enforce the
configured key, store-byte, and value-size limits, and WATCH conflicts fail
closed if its key version is evicted.

`--appendonly yes` enables server-level write logging. Every accepted write is
appended after it succeeds, so failed commands and aborted `EXEC` blocks never
pollute the log. `aof_verify` reports frame counts, the valid byte prefix, and
whether the tail is truncated or corrupt. `aof_repair` writes the valid prefix
back through a temporary file and keeps the original as `FILE.bak`, making a
damaged log safe to recover without losing the evidence. `CONFIG SET
appendfilename PATH` and `CONFIG SET appendonly yes` expose the same controls
to RESP clients at runtime.

Transactions use per-key version numbers. `WATCH` records the current version,
`MULTI` queues commands with `+QUEUED`, and `EXEC` returns `*-1` without
applying anything if any watched key changed. Commands queued inside a
transaction return their individual replies inside the `EXEC` array, so an
error in one queued command does not corrupt the others.

## Module API

```redblue
import RbRedis

set server to RbRedis.new_server(0)
set accepted to RbRedis.accept_client(server, 1)
set server to accepted.server

set fed to RbRedis.feed_client(server, 1, "SET greeting hello\r\nGET greeting\r\n")
set server to fed.server

set taken to RbRedis.take_output(server, 1)
say taken.data
```

Important functions:

| Function | Result |
| --- | --- |
| `new_server(marker)` | empty server state with default limits |
| `configure_server(server, options)` | validate and apply `max_input`, `max_output`, `max_clients`, `idle_timeout`, `max_value_size`, `requirepass`/`auth_password`, and `snapshot_key` |
| `accept_client(server, id)` | `{ok, server, client, message}` with admission control |
| `close_client(server, id)` | `{ok, server, client, message}` immediate close |
| `request_close(server, id)` | mark a client closing so queued output flushes first |
| `feed_client(server, id, data)` | `{ok, server, executed, errors, message}` |
| `drain_client(server, id)` | parses all complete buffered commands |
| `take_output(server, id)` | `{server, data, message}` and clears one buffer |
| `collect_output(server)` | `{server, chunks}` for every non-empty buffer |
| `execute_text(server, id, data)` | feed plus take-output convenience |
| `dispatch_event(server, event)` | handle one accept/data/close/eof/tick/shutdown event |
| `run_events(server, events)` | `{ok, server, processed, transcript, errors}` |
| `shutdown_server(server)` | mark every client closing and reject future accepts |
| `new_listener(port, options)` | listener record with host, backlog, limits, and an empty accept queue |
| `bind_listener(server, port, options)` | validate and register a virtual listener (`blocked_by_core` for real sockets) |
| `listener_find(server, id)` | listener record or `nothing` |
| `listener_line(listener)` | one-line listener description for diagnostics |
| `close_listener(server, id)` | mark a listener closed and drop its pending accepts |
| `enqueue_connection(server, listener, peer)` | queue a pending TCP connection under the listener backlog |
| `accept_pending(server, listener)` | admit queued connections subject to client and listener limits |
| `readiness(server)` | `{readers, writers, closing, listeners}` descriptor sets |
| `drain_client_budget(server, id, max_commands)` | parse at most `max_commands` buffered commands |
| `take_output_chunk(server, id, max_bytes)` | flush up to `max_bytes` and keep the unsent tail |
| `service_once(server, options)` | one fair accept/read/write round with budgets |
| `run_loop(server, options)` | repeat `service_once` until the server is idle or a round makes no progress |
| `reap_idle_clients(server)` | close clients idle past `idle_timeout` at the current clock |
| `version_get(server, key)` | current optimistic version of one key |
| `snapshot_encode(server)` | checksummed snapshot text and entry count |
| `snapshot_decode(text)` | validate an unkeyed snapshot and return `{ok, store, clock, duplicates, skipped, message}` |
| `snapshot_decode_keyed(text, key)` | validate a keyed or unkeyed snapshot with an optional integrity key |
| `save_snapshot(server, path)` | atomic snapshot write with `.bak` rotation |
| `load_snapshot(server, path)` | restore a snapshot, falling back to `.bak` when the primary is corrupt |
| `aof_append(path, command)` | append one RESP command frame to an append-only file |
| `aof_rewrite(server, path)` | atomically replace an append-only file with the current keyspace |
| `aof_replay(server, path)` | replay complete frames and recover a truncated tail |
| `snapshot_verify(path)` / `snapshot_verify_keyed(path, key)` | validate a snapshot checksum and payload without loading it |
| `aof_verify(path)` | report frame count, valid byte prefix, truncation, and corruption |
| `aof_repair(path)` | keep the valid prefix and preserve the original as `PATH.bak` |
| `aof_log_command(server, command)` | append a successful write when automatic AOF is enabled |
| `aof_normalize_write(clock, command)` | rewrite relative expiry options to absolute deadlines before logging |
| `command_is_write(name)` | whether a command mutates the keyspace |
| `config_get(server, name)` / `config_set(server, name, value)` | read and validate runtime configuration |
| `command_keys(command)` | key arguments for `COMMAND GETKEYS` |
| `parse_command(raw)` | `{ok, need_more, consumed, command, message}` |
| `encode_simple(text)` | RESP simple string |
| `encode_error(text)` | RESP error |
| `encode_integer(number)` | RESP integer |
| `encode_bulk(text)` | RESP bulk string, or null bulk for `nothing` |
| `encode_array(values)` | RESP array of bulk strings |
| `glob_match(pattern, text)` | `yes` or `no` |
| `listener_supported(marker)` | reports whether a TCP listener exists |
| `listen(port)` | blocked-by-core listener result |
| `run_command(arguments)` | CLI result `{ok, output, message, ...}` |

Server state is a value. Every event returns a new server record; keep the
returned value for later calls.

## RESP examples

Inline commands are accepted:

```text
PING
SET greeting hello
GET greeting
```

Equivalent multibulk command:

```text
*3\r\n$3\r\nSET\r\n$8\r\ngreeting\r\n$5\r\nhello\r\n
```

Responses use standard RESP2 encoding, including byte-length bulk headers:

```text
+OK\r\n
$5\r\nhello\r\n
:1\r\n
$-1\r\n
```

Pipelined commands in one `data` event are parsed in order. A command split
across multiple `data` events is retained in that client's input buffer until
its frame is complete.

## Multi-client behavior

Each connection has its own input buffer, output buffer, name, counters, and
closing flag. All connections share one keyspace, so a write from client 1 is
visible to client 2 on its next command. Replies are queued per client and are
never mixed into another client's buffer.

The event loop is cooperative and deterministic: it processes events in the
order supplied, drains every complete command available to a client, then
collects output. This makes multi-client tests reproducible without threads,
select loops, or timing races.

Production-hardening controls are all deterministic value state. `max_clients`
rejects new connections once full, `max_output` closes a client that produces
too much queued output, `idle_timeout` reaps clients whose last activity is old
at the current event clock, and `shutdown` performs a final flush before the
server refuses further accepts. `CLIENT LIST`, `CLIENT INFO`, and `CLIENT KILL`
expose and manage the same connection table.

The concurrent transport layer is modeled explicitly so the event loop can be
exercised without a kernel socket. `bind_listener` registers a listener with a
backlog and optional per-listener connection limit, `enqueue_connection` feeds
pending peers, and `accept_pending` admits them in FIFO order while respecting
`max_clients`. `readiness` reports which clients have buffered input, which
have queued output, which are closing, and which listeners have pending
accepts. `service_once` performs one fair round: accept pending peers, drain a
bounded number of commands per readable client, then write a bounded number of
bytes per writable client. `run_loop` repeats that round until the server is
idle or no further progress is possible, so partial frames and stalled writers
cannot spin forever.

## Tests

From `apps/rb-redis`:

```sh
rb test
```

The suite covers RESP encoding and parsing, every incomplete-prefix boundary,
malformed frames, string and counter commands, globbing classes and escaping,
multi-client shared state, independent output buffers, partial and pipelined
commands, automatic client ids, duplicate and orphan handling, event
transcripts, input buffer limits, clean `QUIT`, metadata commands, admission
control, output backpressure, idle reaping, graceful `eof` and `shutdown`,
client management, case-insensitive `CLIENT KILL`, integer limit validation,
listener capability, and the CLI event replay path including partial-output
diagnostics. Slice 2 adds coverage for virtual listener validation and
lifecycle, FIFO accept queues, backlog and per-listener connection limits,
readiness descriptor sets, budgeted draining, partial output writes, fair
`service_once` rounds, and `run_loop` progress and stall handling.

The hardening suite additionally covers checksummed snapshot round trips,
checksum and JSON corruption, atomic save rotation, corrupt-primary backup
recovery, empty and missing snapshots, post-save dirty accounting,
`SAVE`/`BGSAVE`/`LASTSAVE`/`BGREWRITEAOF`, append-only replay, truncated AOF
recovery, AOF rewrite, CLI load/save/AOF/limit options, queued transactions,
nested and stray transaction errors, transaction error elements, per-client
isolation across disconnects, and `WATCH` conflicts for creation, deletion,
flush, and multi-client interleaving. The edge suite adds atomic
`GETSET`/`GETDEL`/`SETNX` behavior, WATCH version consistency after AOF replay,
well-formed `EXEC` arrays when `QUIT` is queued, command metadata for unknown
names, snapshot fallback when both copies are corrupt, uppercase checksums,
empty-store AOF rewrite, corrupt-prefix AOF replay, explicit persistence paths,
and CLI `--snapshot`/numeric option boundaries.

Slice 3 adds automatic append-only logging, transaction-aware AOF durability,
failed-write filtering, AOF verification and repair with backups, snapshot
verification, live `CONFIG GET/SET/RESETSTAT` coverage that preserves durable
settings across a stats reset, `COMMAND GETKEYS`, `CLIENT SETINFO` metadata
validation, and the `--appendonly`, `--print-config`, `--verify-aof`,
`--repair-aof`, and `--verify-snapshot` CLI modes.

Slice 3 edge coverage adds `SETEX`/`PSETEX`, absolute-deadline rewriting for
relative expiry writes, delayed-restart expiry behavior, and mixed
`SETEX`/`COPY`/`RENAME`/`DEL` AOF replay.

Slice 3 final hardening makes AOF verification and repair byte-exact for
multibyte keys and values, treats whitespace-only tails as truncated frames,
rejects relative and absolute expiry values that would overflow the int64
millisecond deadline without mutating the key, and teaches `COMMAND GETKEYS`
that `FLUSHALL` is keyless.

Slice 2 CLI durability coverage verifies that `--aof` appends only successful
writes from `--command`, `--command-file`, and `--events` runs, that
`--appendonly no` is replay-only, that relative `EX`/`PX` writes survive a
delayed restart as absolute deadlines, that `run_events` reports every failing
step while continuing to apply valid events, and that repairing an already
clean AOF is a no-op that leaves the original prefix intact.

## Core limitations

Binary safety: Redblue text values are UTF-8 strings and the runtime exposes no
first-class arbitrary-byte string type, so RESP bulk payloads are byte-counted
but must remain valid UTF-8 while stored. `feed_client` validates the UTF-8
round trip and rejects invalid data with a clear error instead of throwing;
non-UTF-8 Redis keys/values require core byte-string support (logged as
`REDIS-009`).

Redblue v0.8.0 exposes HTTP client calls such as `network.get` and
`network.post`, but no TCP bind, listen, accept, socket-readiness, select, or
poll API. `rb-redis` therefore implements the protocol and a complete
multi-client event loop, while `listen(port)` reports a `[BLOCKED_BY_CORE]`
result instead of binding a port. A transport adapter would need core support
to feed real socket events into `dispatch_event`.

Redblue also exposes no thread, async task, timer, or readiness-wait primitive,
so the event loop is driven by scripted events rather than a live kernel event
source. `BGSAVE` and `BGREWRITEAOF` therefore complete the durable write before
replying instead of running on a background thread. Redblue exposes no advisory
file-locking or `fsync` primitive, so automatic append-only logging is
single-process and cannot force the append to stable storage before replying.
No native keyed MAC or HMAC function is usable in Redblue v0.8.0
(`crypto.hmac_sha256` fails with `Unknown function 'bytes_hex'`), so keyed
snapshot integrity uses a pure-Redblue HMAC-SHA256 implementation built from
`hash_sha256` and byte-level XOR. All core gaps are recorded in
`docs/ledger/rb-redis.md` (`REDIS-001` through `REDIS-008`).

## Protocol Limitations and Semantics

- **Binary payloads (REDIS-004)**: Redblue text is UTF-8, so rb-redis stores
  text values only. `feed_client` rejects non-text data with `data is not
  text` and invalid UTF-8 payloads with `binary payloads are not supported:
  rb-redis stores UTF-8 text only (REDIS-004)`. AOF replay, snapshot loading,
  and the CLI reject non-UTF-8 files through `read_file_capped` with the same
  binary-unsupported message, so ingest paths fail consistently rather than
  accepting partially decoded bytes.
- **`RANDOMKEY` entropy**: selection derives 53 bits from a SHA-256 digest
  (13 hex digits plus one parity bit) and rejects out-of-range draws against
  the modulo limit. The nonce advances on every call through a per-server
  monotonic counter, so repeated `RANDOMKEY` calls over a stable keyspace do
  not return a fixed key. This is deterministic and not a cryptographic RNG.
- **`SAVE`/`BGSAVE`/`BGREWRITEAOF` are synchronous**: Redblue has no threads,
  timers, or background jobs (REDIS-002), so these commands block the
  cooperative event loop while writing. Their work is bounded to
  `MAX_SYNC_BACKGROUND_ENTRIES` (250000) entries per call, larger stores are
  refused, and `INFO` reports `bgsave_sync:1` / `aof_rewrite_sync:1` with
  `_in_progress:0` instead of pretending real asynchronous execution.
- **`CONFIG SET` is atomic for multi-pair commands**: all pairs are validated
  and applied in order; if any pair fails, the earlier configuration fields
  (`aof_*`, paths, password, limits, timeouts) are restored before the error
  reply is returned.
