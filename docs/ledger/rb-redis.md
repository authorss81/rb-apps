# rb-redis Findings Ledger

This ledger records missing core/platform functionality discovered while
building and hardening `apps/rb-redis`. It does not modify the shared
`docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md`; the app records its own findings here.

## REDIS-001 - TCP listener, bind, accept, and readiness API

Status: `[BLOCKED_BY_CORE]`

Redblue exposes HTTP client functions but no TCP listen/bind/accept, select,
poll, or epoll readiness API. `rb-redis` therefore implements a complete RESP2
protocol engine and a deterministic multi-client event loop driven by scripted
`accept`/`data`/`close`/`eof`/`tick` events. `bind_listener` models listener
state, backlog, and admission control, while `listen(port)` reports the core
blocker. A real transport adapter needs core socket support before the virtual
event loop can be connected to the kernel.

## REDIS-002 - Threads, async tasks, timers, and readiness waits

Status: `[BLOCKED_BY_CORE]`

Redblue has no thread, async task, timer, or blocking readiness primitive.
The event loop is cooperative and deterministic by design. `BGSAVE` and
`BGREWRITEAOF` therefore complete their durable write synchronously before
replying; they use the Redis reply names for compatibility but cannot run work
in the background until core exposes concurrency.

## REDIS-003 - Process exit status and standard exit API

Status: `[BLOCKED_BY_CORE]`

Redblue has no process-exit API, so the CLI prints diagnostics instead of
returning a non-zero process status when a command or event replay fails. Test
harnesses should inspect `run_command(...).ok` and the returned error fields
rather than relying on the process exit code.

## REDIS-004 - fsync and durable filesystem flush

Status: `[BLOCKED_BY_CORE]`

The Redblue files API provides read, write, append, rename, copy, delete,
exists, and line helpers, but no `fsync` or directory flush. Snapshot and
append-only writes use temporary files plus `rename` to avoid torn files, and
keep a `.bak` snapshot for corrupt-primary recovery, but the process cannot
force the operating system or storage device to persist the rename before the
reply is sent. Full crash-durability guarantees require a core flush API.

## REDIS-005 - Advisory file locking for multi-process append-only writers

Status: `[BLOCKED_BY_CORE]`

Redblue's files API has no `flock`, `fcntl`, lockfile, or compare-and-swap
primitive. Automatic append-only logging is therefore safe only while a single
server process owns a given log. Two processes appending to the same file can
interleave RESP frames, and `aof_repair` cannot coordinate with a live writer.
Cross-process AOF safety needs a core advisory lock or atomic append contract.

## REDIS-006 - Real socket transport for listener events

Status: `[BLOCKED_BY_CORE]`

The virtual listener, pending-accept queue, readiness planner, and fair service
loop are complete, but Redblue still has no TCP bind, listen, accept, select, or
poll primitive. Slice 3 therefore hardens the deterministic event loop and
append-only durability rather than connecting `service_once` to kernel sockets.
This is the same blocker as REDIS-001, recorded again for the Slice 3
transport boundary.
