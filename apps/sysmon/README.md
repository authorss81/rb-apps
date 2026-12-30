# sysmon

A pure-Redblue system monitor TUI for Linux. It samples the `/proc` filesystem
and renders CPU load, memory pressure, and a navigable process table with ANSI
terminal output.

## Features

- Aggregate CPU usage from `/proc/stat`, measured as the busy delta between two
  samples.
- Memory usage from `/proc/meminfo`, using `MemAvailable` when the kernel
  provides it and falling back to `MemFree`, with cache and swap-pressure
  breakdowns.
- Load averages, running/total task counts, and uptime from `/proc/loadavg` and
  `/proc/uptime`.
- Process list from `/proc/<pid>/{stat,status,cmdline}`, including PID, state,
  resident memory, thread count, UID, and the full command line.
- Per-process CPU percentage from `/proc/<pid>/stat` tick deltas, scaled by the
  number of online CPUs. Baselines record each process start time, so a reused
  PID cannot inherit the previous owner's ticks and report a false CPU spike.
- Keyboard-driven navigation, paging, sorting, and help inside the terminal;
  only `r` takes a fresh sample, so navigation and help re-render cached data.
- `/proc`-derived and state text is sanitized before rendering: C0/C1 controls,
  terminal escapes, bidi overrides, line/paragraph separators, and zero-width
  characters are replaced, and column fitting uses grapheme-aware terminal-cell
  display width for CJK, combining marks, regional-indicator flag pairs, and
  emoji skin-tone modifiers so the table cannot be spoofed or broken.
- One-shot text, JSON, and CSV output for scripts and health checks; CSV fields
  that start with formula characters (`=`, `+`, `-`, `@`) are prefixed with an
  apostrophe to neutralize spreadsheet formula injection.
- Rolling CPU/memory history persisted as an HMAC-authenticated checkpoint,
  with a resumable process baseline so per-process CPU is meaningful across runs.
- Single-instance locking so two monitors cannot write the same checkpoint,
  including owner heartbeats, session-checked release, and age-based stale
  detection for wedged owners; `--lock-stale-age=N` exposes the takeover limit
  to the CLI.
- Degraded-mode collection: missing or malformed `/proc` files produce a
  zeroed snapshot plus a warning instead of crashing the monitor.
- Process filtering by name, command, or PID, plus state and UID filters, an
  exclusion pattern that hides noisy processes, and a row limit for focused
  views and scripted one-shot output.
- Crash recovery: the previous good checkpoint is kept as `FILE.bak`; a corrupt,
  tampered, or old primary is quarantined and restored from the backup, and if
  both are unusable the monitor starts fresh. Quarantine files are uniquely
  named and pruned, and `--repair` restores a good backup on demand. A valid
  primary is never replaced when its backup cannot be refreshed.
- Checkpoints reject out-of-order samples, so resumed rolling windows stay
  chronologically consistent. New samples are clamped to the newest retained
  epoch, so a system clock step backwards during a run cannot poison the next
  load, and every checkpoint is schema-validated before it is written.
- Checkpoints tolerate a UTF-8 BOM and CRLF line endings, so files copied from
  editors or other platforms still load without a false corruption report.
- Rolling history summaries (sample count and CPU/memory min/avg/max) appear in
  the TUI trend section.
- CLI completeness guards: conflicting output formats (`--json` with `--csv`),
  non-integer `--uid` values, and a `--lock` that aliases the checkpoint backup
  are rejected with descriptive errors before any collector runs.
- Lock heartbeats are monotonic under clock skew, and lock writes use a unique
  temporary file so a stale `.tmp` never blocks or corrupts ownership. Lock
  payloads with a blank session are rejected and reclaimed as stale.

## Requirements

- Linux with a mounted `/proc`.
- Redblue 0.4.3 (`rb` on `PATH`). The project manifest targets language 0.2.0.

## Run

From `apps/sysmon`:

```sh
rb run src/sysmon.rb
rb run src/sysmon.rb --once
rb run src/sysmon.rb --json
rb run src/sysmon.rb --interval=2
rb run src/sysmon.rb --history state.ckpt
rb run src/sysmon.rb --persist --sort=mem
rb run src/sysmon.rb --once --filter=python --limit=10
rb run src/sysmon.rb --once --exclude=kworker --state=R --uid=0
rb run src/sysmon.rb --once --csv --top=20
rb run src/sysmon.rb --repair --history state.ckpt
rb run src/sysmon.rb --persist --lock-stale-age=300
rb run src/sysmon.rb --dump-config --sort=threads
```

Both `rb run src/sysmon.rbl` (canonical) and `rb run src/sysmon.rb` (legacy
path) start the same implementation. Both entry files are self-contained
bundles of `src/modules/sysmon_core.rb` with no bare module import, so an
earlier module search path cannot shadow the core and execute arbitrary code.
Regenerate them with `rb bundle` after editing the module, removing the
trailing `import sysmon_core` line. The main test suite and the mirrored
resilience suite both pin both bundled entry points byte-for-byte against
`src/modules/sysmon_core.rb` and require every `.rbl` test to have a
byte-identical `.rb` mirror, so any drift fails `rb test` and the delta
verification gate. Each test file also runs a no-import preflight that verifies
`modules` and `tests/modules` are symlinks to `src/modules` before other tests
import the module.

`--once` prints one snapshot. `--json` prints the same snapshot as JSON.
`--format=json` is an alias for `--json`; `--format=text` forces one-shot text
output; `--csv` and `--format=csv` print a CSV process table. `--interval=N`
sets the seconds between samples (fractions are allowed).
`--history FILE` (or `--checkpoint FILE`) persists rolling samples and the
process baseline. `--persist` uses `.sysmon.ckpt`; `--no-history` disables
persistence; `--reset-history` discards the saved file and its backup first;
`--repair` restores the checkpoint from `FILE.bak` when the primary is invalid;
it requires the acquired single-instance lock and is rejected when combined
with `--no-lock`.
`--filter=PATTERN` (or `-F`) keeps processes whose name, command, or PID matches
case-insensitively; `--exclude=PATTERN` (or `-x`) hides matching processes and
composes with the include filter; `--state=S,R` (or `-S`) keeps the listed
process states;
`--uid=N` (or `-u`) keeps one owner; `--limit=N`, `--top=N`, or `-n` caps
visible rows. `--sort`, `--page-size`, `--capacity`, `--proc-root`, `--lock`,
`--lock-stale-age=N`, `--no-lock`, `--no-color`, `--max-refreshes`,
`--dump-config`, `--version`, and `--help` are also available.
`--lock-stale-age=N` reclaims a lock whose live owner has not sent a heartbeat
for more than `N` seconds (0 disables takeover). `--sort` accepts `cpu`,
`mem`/`memory`/`rss`, `pid`, `name`/`command`, `threads`, `state`, `ppid`, and
`uid`. Options accept both `--flag=value` and `--flag value` forms.

## Persistence and concurrency

When history is enabled, sysmon writes a single-line checkpoint containing the
history window, the last collection baseline, and session counters. The file is
a domain-separated HMAC-SHA-256 frame (`sysmon-ckpt-v2 <tag> <json>`), using
`SYSMON_HISTORY_KEY` when present and non-empty in `/proc/self/environ`, or a
64-character lowercase hex key in `$HOME/.sysmon_checkpoint_key` when the
environment variable is unset. The key file is created with private mode `0600`
through an exclusive create when absent; an existing key path must be a regular,
non-symlink file containing exactly one 64-character lowercase hex key. Legacy
unkeyed SHA-256 lines remain readable only through the direct compatibility
parser and are rejected by checkpoint loading. Redblue exposes no numeric mode
or owner check on an existing key file, which is recorded in the findings
ledger with the other path-metadata limits. The checkpoint is written atomically
through a unique exclusive temporary file and rename; a failed write removes
its temporary file.
Before replacing an existing checkpoint the previous good copy is written to
`FILE.bak`. On startup the keyed tag, version, app name, envelope fields,
capacity bounds, finite/integer sample and baseline records, configuration, and
chronological sample order are validated.
Oversized checkpoint lines and trailing data after the checkpoint line are
rejected; authenticated checkpoint bodies are also bounded-depth scanned before
JSON parsing so deeply nested frames fail closed. A leading UTF-8 BOM and CRLF line endings are normalized before the
keyed integrity tag is verified, so portable/edited copies load cleanly. A corrupt,
tampered, or structurally invalid primary is renamed to a uniquely named
`FILE.corrupt.<epoch>` file; if a valid backup exists it is restored, and if
both copies are unusable a fresh history is started, so corruption never blocks
the monitor. Quarantine files beyond the newest five are pruned. `--repair` can
restore a valid backup over a corrupt primary on demand. An explicit
`--capacity=N` overrides the window loaded from an existing checkpoint and trims
older samples to fit; omitting it preserves the persisted capacity. Before any
write the in-memory payload is checked against the same schema the loader
enforces, so a faulty baseline or sample is rejected instead of replacing a
good checkpoint. Appended samples also clamp their epoch to the newest retained
sample, keeping the window chronological across a backwards clock step. The
resumable baseline stores each process start time so CPU deltas are not
misattributed after PID reuse. If the final save fails, the TUI prints a warning
before exiting so an unwritable history path is not mistaken for a successful
save.

The CLI rejects conflicting output formats, non-integer `--uid` filters, and a
lock path that aliases either the checkpoint or its `FILE.bak` backup, so a run
cannot silently destroy the durable copy it is about to write.

A lock file (`FILE.lock` by default) records the owner PID, session, process
start time when readable, start/heartbeat epochs, version, and heartbeat count.
It is claimed with `files.create_exclusive`; a live owner blocks a second
monitor with a descriptive error, and a stale lock whose PID is absent or whose
`/proc/<pid>/stat` start time no longer matches is reclaimed. Stale reclamation
and release take an exclusive `.reclaim` sidecar guard, re-read and verify the
lock under the guard, and move it to a tombstone before deletion; invalid lock
payloads fail closed instead of being released. Lock payloads are strictly
validated, owner releases are session-checked, heartbeats refresh the lock while
the monitor runs, and heartbeat timestamps never move backwards if the system
clock steps back. `lock_stale_aged` and `--lock-stale-age=N` can reclaim a
live-but-wedged owner whose heartbeat is older than the caller-supplied limit; a
fresh live owner still blocks normally. `--reset-history` also requires an
acquired lock and validates both primary and backup paths before deleting.
Redblue still has no descriptor-bound compare-and-unlink/rename, advisory file
lock, thread, or `fsync` API, so an uncooperative path swap can race lock
operations and power-loss durability depends on the OS writeback policy; both
are recorded in the findings ledger (SYS-005/SYS-008).

## Keys

| Key | Action |
|---|---|
| `j` / `down` | select the next process |
| `k` / `up` | select the previous process |
| `next` / `pgdn` | move down one page |
| `prev` / `pgup` | move up one page |
| `g` / `home` | select the first process |
| `end` | select the last process |
| `s` | cycle sorting: CPU, memory, PID, name |
| `h` / `?` | toggle the help panel |
| `c` | clear the status message |
| `r` | take a fresh sample |
| `q` / blank line | quit (a blank line is also end-of-input) |

The Redblue core exposes line-oriented `input()` rather than raw key events, so
each key command is followed by `Enter`. EOF is only observable as an empty
line, so a blank line quits instead of triggering an endless refresh loop; use
`r` to take a fresh sample. The limitation is recorded in
`docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md` (SYS-001).

## Layout

- `src/sysmon.rbl` — canonical self-contained bundled entry point that starts
  the CLI without a bare module import.
- `src/sysmon.rb` — legacy self-contained bundled entry point with the same
  behavior.
- `src/modules/sysmon_core.rb` — `/proc` parsers, collectors, view model,
  history/checkpoint and lock handling, navigation state, and renderer.
- `tests/sysmon_test.rb` — deterministic fixed-fixture unit, collector, render,
  persistence, and lock tests.
- `tests/sysmon_resilience_test.rbl` — Slice 3 resilience tests for PID-reuse
  CPU attribution, monotonic history epochs, pre-write checkpoint validation,
  and age-based lock takeover, plus the review's adversarial regression suite:
  BOM/CRLF checkpoint tolerance, output-format conflicts, strict `--uid`
  validation, lock/backup collision rejection, clock-skew-safe heartbeats,
  backup repair after encoding normalization, traversal/symlink and
  oversized-read rejection, lock fail-closed/guard/PID-reuse behavior, keyed
  checkpoint forgery/tamper and strict validation, malformed UTF-8 and
  expanded format-control rejection, Unicode/display-width sanitization, CSV
  formula neutralization, sort-only JSON output, and non-mutating failed
  saves/samples. A parity test verifies both self-contained bundle bytes and
  every `.rbl` test's `.rb` mirror stay byte-identical to their sources;
  `tests/sysmon_resilience_test.rb` mirrors the file so `rb test` discovery
  runs the same assertions.
- `tests/sysmon_slice3_edge_test.rbl` — persistence ordering, corrupt-backup
  recovery with a missing primary, backup-refresh protection for a healthy
  primary, repair of a healthy primary, blank-session lock rejection, one-shot
  format completeness including deterministic `run_once` text/JSON/CSV output
  assertions, and CLI edge validation; a `.rb` mirror lets the normal
  `rb test` discovery run the same assertions.
- `tests/fixtures/proc/` — a deterministic `/proc` tree (`stat`, `meminfo`,
  `loadavg`, `uptime`, and process entries) used by collector, history, lock,
  and recovery tests.
- `redblue.manifest` — project name, version, and language range used by `rb`.
- `rb.toml` — package metadata for repository tooling.
- `modules` and `tests/modules` — links to `src/modules` so the source entry and
  the test harness import the same implementation under Redblue's import rules.

## Test

From `apps/sysmon`:

```sh
rb test
```

The suite covers CPU and memory parsing, fixture-based `stat`/`status`/`cmdline`
and collector parsing, percentage math, formatting, sorting, navigation bounds,
rendering, argument parsing, and deterministic `/proc` fixtures. Slice 2 adds malformed-token and
negative-field hardening, fixture-root collection, degraded/missing-root
handling, bounded history windows and resumable baselines, checkpoint round
trips, integrity/tamper/version rejection, sample/capacity/config validation,
trailing-data rejection, corrupt-checkpoint quarantine, atomic-write temp-file
cleanup, previous-checkpoint backup creation and restoration, oversized-line
rejection, deep envelope/config schema validation, single-instance lock
conflicts and stale-lock recovery, expanded long/short CLI forms, format
aliases, sort synonyms, process name/command/PID filtering, row limits, option
clamping and validation, lock/checkpoint collision rejection, load/uptime/swap
parsing, and no-color trend rendering. Slice 3 adds extended sort keys, state
and UID filters, include/exclude process filtering, CSV output, effective-config
dumping, chronological checkpoint validation, history summaries, unique
quarantine names, quarantine pruning, on-demand backup repair, lock payload
validation, session-checked release, owner heartbeats, and age-based stale
detection. Review hardening adds bounded descriptor reads with path/identity
rechecks, symlink-parent rejection, lock reclaim guards and PID start-time
checks, HMAC-framed authenticated checkpoints with finite/integer validation,
Unicode/display-width sanitization, CSV formula neutralization, and
non-mutating checkpoint/sample helpers. Residual core gaps (bounded line
reads, fd-conditional compare/unlink, fsync, and streaming directory listing)
are recorded in the findings ledger (SYS-005/SYS-008/SYS-009/SYS-010); public
display sanitization and slicing cap input/width/codepoint work and accumulate
through lists plus `text.join`, failed bounded reads expose and commit attempted
budget usage, and sysmon still
guards oversized proc roots before listing, rejects malformed process stat
records, revalidates process starttime after status/cmdline reads, bounds all
numeric parsing to safe integers, validates control/length/traversal on every
path helper, caps self-fd discovery, and marks snapshots degraded when process
collection records errors or hits limits. It does not sleep or depend on live
`/proc` values or specific host processes.
`tests/sysmon_resilience_test.rbl` (mirrored as `.rb` for discovery) covers
Slice 3 completion and PID-reuse-safe CPU attribution through baseline start
times, monotonic epochs after a clock step backwards, rejection of invalid
checkpoints before they are written, `--lock-stale-age` parsing and clamping,
reclaiming an aged live lock while a fresh live owner still blocks, UTF-8 BOM
and CRLF checkpoint loading, conflicting `--json`/`--csv` rejection,
integer-only `--uid` validation, lock aliasing of the checkpoint backup,
monotonic heartbeats under clock skew, unique lock temporary files, backup
repair followed by reload, bounded-read and cmdline limit rejection, strict
ASCII digit/PID validation, typed ENOENT classification, malformed UTF-8 and
format-control rejection, keyed checkpoint forgery/tamper/truncation/replay
rejection, checkpoint key-file validation, constant-time HMAC vectors,
exclusive-stage and lock-guard behavior, fd pinning, and exact bundle/mirror
parity.
`tests/sysmon_slice3_edge_test.rbl` (mirrored as `.rb` for discovery) adds
regression coverage for checkpoint backup ordering, recovery when only a
corrupt backup remains, backup-refresh protection that preserves a healthy
primary, repair leaving a healthy primary untouched, blank-session lock
rejection, one-shot output format completeness including deterministic
`run_once` output for text, JSON, and CSV, and malformed state/fractional
option rejection.


## Notes

The collector intentionally reads `/proc` directly because the Redblue standard
library does not expose a process or terminal-control API. This keeps the app
dependency-free, but makes it Linux-specific. Raw single-key input, terminal
size detection, a portable process API, `fsync`, file locking, threads, and a
process-exit status API are logged as upstream core gaps.
