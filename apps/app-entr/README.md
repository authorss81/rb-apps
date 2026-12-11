# app-entr

`app-entr` is a pure-Redblue file-change watcher in the spirit of
[`eradman/entr`](https://github.com/eradman/entr) (ISC) and
[`cespare/reflex`](https://github.com/cespare/reflex) (MIT). It reads
newline-delimited paths from stdin, watches their contents, coalesces rapid
writes with a debounce window, and reruns a command through a single-child
supervisor that forwards shutdown signals to the child's process group.

## Layout

```
apps/app-entr/
  README.md
  rb.toml
  redblue.manifest
  src/app-entr.rbl                 entry point
  src/modules/entr_watch.rbl       path parsing, fingerprints, debounce
  src/modules/entr_supervisor.rbl  child lifecycle, signals, reaping
  src/modules/app_entr_core.rbl    options, engine glue and CLI
  tests/app-entr_test.rbl          deterministic unit and integration tests
```

## Usage

```sh
printf '%s\n' src/a.rbl src/b.rbl |
  rb run src/app-entr.rbl --debounce 0.25 -- make test
```

Paths may also be the positional command; `--` is safest when the command has
its own flags. Blank lines, duplicate paths, trailing slashes and CRLF input are
normalized. The default debounce is 0.25 seconds; pass `--debounce SECONDS` to
change it. `--poll-interval` controls how often the watch set is scanned,
`--grace` controls SIGKILL escalation, `--run-initial` runs before the first
change, `--once` exits after the first run, and `--max-runs N` bounds the
session.

## Behavior

- A modification event is a SHA-256 change in a watched file's content.
  Unchanged rescans are silent and do not consume a run.
- Rapid writes update one pending record. A run is claimed only after the last
  write has been quiet for the debounce window, so a burst produces one run.
- A deleted path stays in the watch set. When it is recreated the scanner emits
  a `created` event and the watch resumes without rebuilding the set.
- Changes that arrive while a child is running are queued. They are not lost
  and they do not start a second child; the next run waits for the child to
  finish and for the debounce window.
- A failed command is recorded and does not retry by itself. A new modification
  is required, which prevents a failing build from spinning forever.
- Starting while a child is active is refused instead of leaking a process.
  SIGINT, SIGTERM, SIGQUIT and SIGHUP are forwarded to the child and its process
  group. If the child ignores a shutdown signal, the supervisor escalates to
  SIGKILL after the grace period, records `orphan_prevented`, and reaps it.

## Library API

The watch and supervisor layers take injected clocks and outcomes, so tests do
not need sleeps or live processes:

```redblue
import app_entr_core
set options to app_entr_core.ae_parse_args(["--debounce", "0.2", "--", "make"])
set engine to app_entr_core.ae_engine_new_at(["src/a.rbl"], options, 100)
set tick to app_entr_core.ae_engine_tick(engine, 100.3, {outcomes: [{exit_code: 0}]})
```

A host adapter supplies a runner function through `ae_engine_tick` or uses
`ae_engine_start` plus `ae_engine_finish` for asynchronous children. Call
`ae_engine_shutdown(engine, "SIGTERM", now)` from the host signal handler and
`ae_engine_reap` after the grace period. `ae_engine_summary` exposes counters,
the active child, forwarded signals and reap history.

## Core limitation

Redblue v0.16 exposes no process-spawn, shell-exec, pipe, wait, signal-handler,
stat/mtime, inotify/kqueue or process-exit API. The supervisor state machine,
signal forwarding, grace escalation, watch polling and debounce engine are
fully implemented and tested, but the CLI cannot launch a real child; it uses a
blocked runner and reports that result. Open-reference consumers inject a
runner. The exact gaps are recorded as `[BLOCKED_BY_CORE]` in
[`docs/ledger/app-entr.md`](../../docs/ledger/app-entr.md).

## Verification

```sh
cd apps/app-entr && rb test
ops-core/verify.sh app-entr target-repo
```
