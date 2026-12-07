# app-pueue

`app-pueue` is a pure-Redblue task queue in the style of
[`Nukesor/pueue`](https://github.com/Nukesor/pueue) (MIT). It keeps a durable
queue of shell commands, schedules them across named groups with independent
parallel-worker limits, tracks dependencies, and streams stdout, stderr, and
system log entries.

The queue daemon, worker hand-off, log stream, persistence, and request protocol
are modeled as deterministic text-in/text-out values. No live process, thread,
socket, or signal API is required.

## Why there is no live daemon or process spawn

Redblue v0.12 exposes no process spawn, shell execution, pipe, thread, timer,
daemonize, Unix/TCP socket, file lock, or fsync API. See
[`docs/ledger/app-pueue.md`](../../docs/ledger/app-pueue.md) for the recorded
core gaps.

This app therefore splits the work the way a real daemon would:

- `tick` advances the queue and returns one dispatch record per task that would
  start (`id`, `command`, `group`, `worker` slot, `cwd`, `env`, and the current
  log cursor); `tick --limit N` caps the number of starts for backpressure;
- an external worker runs each command and sends bytes back through `output`;
- the worker reports completion through `finish` (or `fail`);
- `log`, `follow`, and `--json` expose the same stream a socket client would
  read;
- `save_state` / `load_state` persist through a checksummed temp-file rename.

A future process, socket, or thread adapter only needs to call the same model
functions. The scheduling, dependency, group, and log semantics do not change.

## Layout

```
apps/app-pueue/
  README.md
  rb.toml
  redblue.manifest
  src/app-pueue.rb                 module AppPueue: models, protocol and CLI
  src/modules/AppPueue.rb          import link used by rb test
  modules/AppPueue.rb              import link used by the app root
  tests/app-pueue_test.rb          deterministic unit, persistence, CLI and protocol tests
```

## Usage

Run from `apps/app-pueue`:

```sh
# Queue work (priority is higher-first; dependencies use --after)
rb run src/app-pueue.rb add "make build" --priority 5 --label build
rb run src/app-pueue.rb add "make test" --after 1
rb run src/app-pueue.rb add "deploy" --group release

# Add a group and give it two worker slots
rb run src/app-pueue.rb group add release 2

# Start eligible tasks and inspect the dispatches
rb run src/app-pueue.rb tick

# Feed worker output and completion back into the queue
rb run src/app-pueue.rb output 1 "compiling\n"
rb run src/app-pueue.rb finish 1 0

# Read and follow the merged, sequence-ordered log stream
rb run src/app-pueue.rb log 1
rb run src/app-pueue.rb follow --cursor 0 --json

# Inspect and administer
rb run src/app-pueue.rb list
rb run src/app-pueue.rb status 1 --json
rb run src/app-pueue.rb stats --json
rb run src/app-pueue.rb pause all
rb run src/app-pueue.rb start all
rb run src/app-pueue.rb kill 2
rb run src/app-pueue.rb restart 2 --clear-logs
rb run src/app-pueue.rb remove 2
rb run src/app-pueue.rb clean
rb run src/app-pueue.rb save backup.json
```

Global options: `--state FILE`, `--now SECONDS`, `--json`, `--force`, and `--`.
`--now` injects the clock so tests and scripts are deterministic. `--` stops
option parsing so command flags pass through to the queued command.

The default state file is `.app-pueue.json` in the current directory.

## Commands

| Command | Behavior |
| --- | --- |
| `add COMMAND... [--group G] [--priority N] [--after ID[,ID]] [--label L] [--cwd DIR] [--paused]` | Enqueue a command. Missing dependency ids are rejected. |
| `list [--group G] [--status S] [--json]` | List tasks by id with status, group, priority, and command. |
| `status [ID] [--json]` | Show a task detail or the daemon/group summary. |
| `log ID [--cursor N] [--limit N] [--json]` | Read a task log after a sequence cursor. |
| `follow [--cursor N] [--limit N] [--json]` | Read the merged log stream across tasks. |
| `tick` / `run [--limit N] [--json]` | Start eligible tasks up to each group's parallel limit (and at most `N` this call) and return dispatches. |
| `output ID [TEXT] [--stream stdout\|stderr\|system]` | Append worker output. |
| `finish ID EXIT_CODE` / `done` | Mark a running or paused task successful/failed by the required exit code. |
| `fail ID [REASON...]` | Mark a non-terminal task failed with a message. |
| `start [all\|ID]` / `resume` | Resume the queue or a paused task. |
| `pause [all\|ID]` | Pause the queue or a task. A paused running task keeps its worker slot. |
| `kill [all\|ID]` | Kill non-terminal tasks. |
| `restart ID [--clear-logs] [--paused] [--force]` | Return a task to the queue (force is required while running). |
| `remove ID [--force]` | Remove a task; force also clears it from dependent lists. |
| `clean [--force]` | Remove terminal tasks that no queued task still depends on. |
| `groups [--json]` | Show group parallelism, active slots, queue counts, and pause state. |
| `group list` | Show group summaries. |
| `group add NAME [PARALLEL]` | Create a group with clamped parallel workers. |
| `group remove NAME [--force]` | Remove a group; force removes its tasks. The default group is protected. |
| `group parallel NAME N` | Change a group's worker limit. |
| `group pause NAME` / `group resume NAME` | Pause or resume dispatch for a group. |
| `stats [--json]` | Show queue and lifetime counters. |
| `save [FILE]` | Write a checksummed state snapshot. |
| `help` / `version` | Print usage or the version string. |

## Scheduling and dependencies

- Eligible tasks are selected by highest `priority`, then lowest task id.
- A group dispatches only while its paused flag is off, the daemon is not
  globally paused, a free worker slot exists, and every dependency is
  `success`.
- Missing, failed, killed, or skipped dependencies mark a queued task
  `skipped` and copy the dependency reason into its message.
- Skipping resolves transitively before the next dispatch.
- Worker slots are deterministic integers from `0` to `parallel - 1`.
- A paused task occupies its existing worker slot until resumed or finished.
- The default group always exists and cannot be removed.

## Log stream

Each log entry has a global monotonic `seq`, the task id, the stream name, the
text, and the injected timestamp. `log` reads entries after a cursor; `follow`
merges all task logs in `seq` order. A `next_cursor` is returned for polling.

The state keeps at most `max_log_entries` and `max_log_chars` (defaults: 5000
entries and 1 MiB), dropping oldest entries first. Dropped entries increase
`log_dropped` and set `log_truncated`; a stale cursor is reported as
`truncated: true`.

## Persistence

State files are one line of `<sha256> <json-payload>`. Writes go to
`<path>.tmp` and are moved into place with `files.rename`. Loads verify the
checksum, format marker, version, task/group list shapes, and id counters.
`open_daemon({recover: true})` keeps the corrupt file as `<path>.corrupt` and
writes a fresh state.

The SHA-256 digest is an unkeyed checksum. It detects accidental corruption and
torn writes, but it does not provide adversarial tamper detection: anyone who
can write the state file can also recompute the digest. Protect the file with
filesystem permissions when hostile local writers are in scope. Device and
virtual paths (`/dev`, `/proc`, `/sys`) are refused, and oversized snapshots
are rejected before decoding.

## Tests

```sh
cd apps/app-pueue
rb test
```

The suite covers defaults, add/validation, priority dispatch, parallel slots,
global and per-group pause, dependencies and transitive skips, log streaming and
caps, lifecycle transitions, checksum corruption and recovery, the JSON request
protocol, CLI persistence, Unicode logs, and deterministic formatting. It also
covers duplicate-id repair, bounded dependency/group counts, negative limits,
control-character sanitization, remote save-path confinement, required exit
codes, record-request size limits, and device/oversized state-file rejection.
