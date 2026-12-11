# app-entr findings ledger

This file records app-entr-specific `[BLOCKED_BY_CORE]` items. The shared
`docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md` remains the cross-app index and is not
edited by this slice.

| ID | Status | Target | Summary |
| --- | --- | --- | --- |
| ENTR-001 | [BLOCKED_BY_CORE] | app-entr / process execution | Redblue v0.16 exposes no process spawn/exec, shell invocation, stdin/stdout/stderr pipe, child pid, wait, or child exit-status API. The watch engine and child supervisor are complete, but the CLI cannot launch a real command. `ae_engine_tick` accepts an injected runner; a host adapter uses `ae_engine_start`/`ae_engine_finish` for asynchronous children. The CLI's built-in runner returns a descriptive blocked result instead of pretending to run. | No `process.spawn`, `process.exec`, `process.pipe`, `process.wait` or equivalent exists. `ae_invoke_runner` accepts a function or a record of scripted outcomes for deterministic tests. |
| ENTR-002 | [BLOCKED_BY_CORE] | app-entr / file watching | No inotify, kqueue, fsevents, stat, mtime, ctime or inode API is exposed. The watcher polls each path by reading it and comparing a SHA-256 fingerprint. This detects content changes, deletion and recreation, but not metadata-only changes, and it cannot see a write that changes content and changes it back between two scans. | `files.watch(path)` / `files.stat(path).mtime` / `inotify` are unavailable; `watch_fingerprint` calls `files.exists` and `files.read` then `hash.sha256`. |
| ENTR-003 | [BLOCKED_BY_CORE] | app-entr / signals | No signal-handler installation API is exposed, so the CLI cannot catch SIGINT/SIGTERM itself. The supervisor models forwarding to the child and its process group, refuses a second child, escalates to SIGKILL after a grace period and records reaping. A host adapter must call `ae_engine_shutdown` from its own signal handler. | `signal.on("SIGTERM", handler)` / `process.kill(pid, signal)` are unavailable; `sup_signal` records forwarded signals for the host. |
| ENTR-004 | [BLOCKED_BY_CORE] | app-entr / CLI exit status | Redblue exposes no process-exit or status-code API. `ae_main` reports invalid options, missing paths, blocked execution and failed runs through `console.error` and an `{ok: no, message: ...}` result, but the process still exits 0. | `exit(code)` / `process.exit(code)` are unavailable; `ae_main` returns a result yet cannot change the process status. |
| ENTR-005 | [BLOCKED_BY_CORE] | app-entr / core stdin | Redblue exposes line-oriented `input()` but no explicit EOF or raw byte reader. The CLI reads newline-delimited paths and treats an empty line as end-of-input, so a path list cannot contain an intentional blank separator and EOF is inferred rather than observed. | `input()` returns a line without a terminator; `console.eof()` / `stdin.read()` are unavailable, so `ae_read_stdin_paths` stops on the first empty line. |
| ENTR-006 | [BLOCKED_BY_CORE] | app-entr / stdlib files | The files API has no size, stat or streaming-read call, so fingerprinting must read the whole file before hashing it. A very large watched file can consume memory during each scan. A directory-creation API is also absent, so watched paths must have existing parents. | `files.size(path)` / `files.stat(path)` / `files.read_chunk(path, n)` / `files.mkdir_all(path)` are unavailable; `watch_fingerprint` calls `files.read(path)` and `hash.sha256(text)`. |

No additional core features were needed for newline path parsing, duplicate
removal, CRLF handling, debounce windows, pending-burst coalescing, deletion and
recreation tracking, single-child admission control, signal-forwarding records,
process-group targets, bounded supervisor history, grace escalation, run
counters, failure isolation or deterministic engine tests.
