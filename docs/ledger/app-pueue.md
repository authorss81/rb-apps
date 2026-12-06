# app-pueue findings ledger

This file records app-pueue-specific `[BLOCKED_BY_CORE]` items. The shared
`docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md` remains the cross-app index and is not
edited by this slice.

| ID | Status | Target | Summary |
| --- | --- | --- | --- |
| PUEUE-001 | [BLOCKED_BY_CORE] | app-pueue / process execution | Redblue v0.12 exposes no process spawn/exec, shell invocation, stdin/stdout/stderr pipe, child pid, signal, wait, or child exit-status API. app-pueue cannot run shell commands itself or capture their output. Instead `tick` returns deterministic dispatch records, an external worker runs each command, and the worker feeds bytes back through `output`/`append_log` and completion through `finish`/`fail`. | No `process.spawn`, `process.exec`, `process.pipe`, `process.wait`, `process.signal`, or equivalent exists. The queue, dependency graph, worker slots, log stream, group limits, and lifecycle are fully modeled; only the OS child process is external. |
| PUEUE-002 | [BLOCKED_BY_CORE] | app-pueue / daemon and IPC | Redblue has no daemonize, fork, background process, Unix-domain socket, TCP listener/connect, accept, file lock, or signal handler API. app-pueue cannot stay resident or accept live client connections. It persists a checksummed state file with temp-file rename and exposes `handle_request`/`handle_line` as a deterministic JSON request adapter for a future socket or process host. | No `daemonize`, `fork`, `socket.listen`, `socket.connect`, `socket.accept`, `flock`, or signal APIs exist. Callers load state with `open_daemon`, pass a request record or JSON line to `handle_request`/`handle_line`, receive an updated state plus JSON response, and save through `save_state`. |
| PUEUE-003 | [BLOCKED_BY_CORE] | app-pueue / concurrency and timers | Redblue has no threads, async tasks, event loop, select/poll, sleep, or timer API. app-pueue cannot run several workers concurrently or wake itself on a schedule. Scheduling is synchronous and explicit: `tick(now)` resolves blocked tasks and starts as many eligible tasks as each group's parallel limit allows, with the injected clock driving all timestamps. | No thread, async/await, event-loop, `select`/`poll`, `sleep`, or timer APIs exist. External hosts may call `tick`, `output`, and `finish` from their own loop; ordering and worker-slot assignment remain deterministic for the same inputs. |
| PUEUE-004 | [BLOCKED_BY_CORE] | app-pueue / durable storage | Redblue has `files.write` and `files.rename` but no `fsync`, directory fsync, advisory lock, or atomic multi-writer transaction API. app-pueue can make reads detect torn or tampered snapshots through SHA-256 plus strict format/version validation and can replace files by temp-file rename, but it cannot guarantee power-loss durability or safe concurrent daemon writers. | No `fsync`, `fdatasync`, directory sync, or file-locking API exists. The state file uses `<sha256> <json>` and `<path>.tmp` -> `<path>` rename; one writer at a time is assumed. `open_daemon({recover: true})` preserves a corrupt file as `<path>.corrupt` and starts fresh. |

No additional core features were needed for priority scheduling, dependency
resolution, group parallelism, pause/resume/kill/restart semantics, bounded log
streaming with cursors, checksum validation, the JSON protocol, or the CLI. They
use existing Redblue record, list, text, JSON, math, hash, regex, file, and time
APIs.
