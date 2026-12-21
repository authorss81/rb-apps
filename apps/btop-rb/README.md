# btop-rb

A pure-Redblue, multi-panel CPU and memory resource monitor for Linux. It
samples the `/proc` filesystem, keeps a rolling history, and renders CPU,
memory, swap, load, and uptime panels with Unicode block sparklines.

## Features

- Rolling sparkline history for aggregate CPU, memory, and swap usage.
- Per-core CPU rows with their own sparklines and paged scrolling.
- Multi-panel layout for CPU, MEM, and SYS (load, tasks, uptime, CPU count).
- Focus cycling, pause/resume, ASCII/block sparkline toggle, and help panel.
- One-shot text, JSON, and CSV output for scripts, tests, and health checks,
  with optional `--summary` history statistics.
- Durable history checkpoints written through a temp-file rename with a SHA-256
  checksum, a `FILE.bak` rollback copy, and automatic recovery when the primary
  checkpoint is missing or corrupt. A valid backup is copied back into the
  primary automatically, and damaged files are quarantined and pruned.
- Stored baselines let a later run resume CPU-delta math instead of starting
  every persisted sparkline from zero.
- Cooperative single-instance PID locking with heartbeat tracking, session
  checked release, stale-owner detection, and optional age-based takeover for a
  live but frozen owner. The interactive loop refreshes the heartbeat on every
  sample, so a long-running monitor does not look frozen while it is active.
  Lock/temp names include PID, nanoseconds, and entropy; Redblue provides
  `path.lstat` and `files.create_exclusive`, which btop-rb uses for
  symlink/non-regular preflight and atomic initial lock/temp creation, but it
  lacks `O_NOFOLLOW`/fd-relative opens and rename-no-replace, so TOCTOU and
  special-file races are narrowed but not fully eliminable (see app ledger
  `docs/ledger/btop-rb.md`; production release is formally blocked on BTOP-010,
  descriptor-bound/no-follow bounded I/O unavailable in core).
- `--repair` is applied before the monitor starts: a corrupt or missing primary
  is restored from `FILE.bak`, while a valid primary is left untouched.
  `--reset-history` requires an explicit `--history FILE` so a mistyped flag
  cannot silently do nothing.
- `--check-state` (alias `--status`) validates the checkpoint, its backup, the
  quarantine count, and the cooperative lock without sampling `/proc`; text or
  JSON output makes it usable from health checks. `--clean-temps` removes only
  temporary files whose writer PID is no longer alive, so a crashed run cannot
  leave unbounded `.tmp.`/`.restore.` debris behind.
- Configurable `--proc-root` so the monitor can read a mounted or fixture proc
  tree instead of hard-coding `/proc`.
- Defensive `/proc` parsing: corrupt counters, malformed or non-finite memory
  fields (`NaN`/`Infinity`), missing files, oversize proc files, and partial
  mounts degrade to zeroes and a visible `DEGRADED` header instead of
  crashing. Core counts are bounded, core names are stripped of control
  characters, and rendered/CSV output is sanitized before display.
- Bounded CLI validation for interval, width, page size, and history capacity,
  with descriptive errors for invalid or unknown options.
- No third-party dependencies and no network access.
- Sparkline levels and panel layout follow the familiar btop conventions, but
  the implementation is original Redblue code.

## Requirements

- Linux with a mounted `/proc`.
- Redblue 0.8.x (`rb` on `PATH`). The manifest targets language `0.2.0`.

## Run

From `apps/btop-rb`:

```sh
mkdir -p "$HOME/.local/state/btop-rb"
STATE_FILE="$HOME/.local/state/btop-rb/btop-rb.ckpt"
rb run src/btop-rb.rbl
rb run src/btop-rb.rbl --once
rb run src/btop-rb.rbl --json
rb run src/btop-rb.rbl --format=csv
rb run src/btop-rb.rbl --ascii
rb run src/btop-rb.rbl --interval=2
rb run src/btop-rb.rbl --width=72 --page-size=8
rb run src/btop-rb.rbl --history="$STATE_FILE"
rb run src/btop-rb.rbl --persist --summary
rb run src/btop-rb.rbl --proc-root=/host/proc
rb run src/btop-rb.rbl --history="$STATE_FILE" --check-state
rb run src/btop-rb.rbl --history="$STATE_FILE" --clean-temps
rb run src/btop-rb.rbl --version
```

State/checkpoint/lock paths are rejected under shared temp directories such as
`/tmp`, `/var/tmp`, `/dev/shm`, and `/run/lock`; the immediate parent directory
must already exist as a real directory (create it with `mkdir -p`, as above).
Because checkpoints use an unkeyed SHA-256 checksum for corruption detection
only, treat them as untrusted input and restrict directory permissions.

`src/btop-rb.rbl` is the canonical entry point; `src/btop-rb.rb` remains as a
compatible entry for older tooling. `--once` prints one snapshot. `--json` and
`--format=csv` print one snapshot in a machine-readable format. `--interval=N`
sets the seconds between samples (fractions are allowed). `--width=N` sets the
panel width, `--page-size=N` sets the visible per-core rows, `--capacity=N` sets
the sparkline history length, and `--proc-root=PATH` selects the proc filesystem
mount. Every value option accepts both `--flag=value` and `--flag value` forms.
A bare `--` ends option parsing; because btop-rb takes no positional arguments,
any trailing value is reported as an error. Invalid values are reported before
the TUI starts, and sizes are clamped to safe bounds.

Persistence and locking flags:

| Flag | Effect |
|---|---|
| `--history=FILE`, `--checkpoint=FILE`, `-H FILE` | persist history in `FILE` |
| `--persist` | use `.btop-rb.ckpt` in the current directory |
| `--no-history` | disable persistence for this run |
| `--reset-history` | delete the primary checkpoint and its backup; requires `--history FILE`, and requires `--force` for non-checkpoint files |
| `--force` | allow replacing/deleting non-checkpoint files during checkpoint writes or reset |
| `--repair` | restore a corrupt or missing primary checkpoint from `FILE.bak` before running |
| `--lock=FILE`, `-L FILE` | use an explicit instance lock path |
| `--no-lock` | bypass the cooperative instance lock |
| `--lock-stale-age=N` | reclaim a live lock whose heartbeat is older than N seconds |
| `--max-refreshes=N` | stop the TUI after N sample refreshes |
| `--summary` | append min/max/average history statistics |
| `--dump-config` | print effective settings as JSON and exit |
| `--check-state`, `--status` | validate checkpoint, backup and lock health, then exit |
| `--clean-temps` | remove orphaned checkpoint/lock temp files from dead writers |

When history is enabled the default lock path is `FILE.lock`. Lock paths that
resolve to the checkpoint or its backup are rejected.

## Keys

| Key | Action |
|---|---|
| `tab` | cycle the focused CPU, MEM, and SYS panels |
| `j` / `down` | scroll the per-core rows down |
| `k` / `up` | scroll the per-core rows up |
| `g` / `home` | jump to the first core row |
| `end` | jump to the last core page |
| `p` | pause or resume sampling |
| `a` | toggle ASCII and block sparklines |
| `h` / `?` | toggle the help panel |
| `c` | clear the status message |
| `r` | take a fresh sample |
| `q` / blank line | quit |

The Redblue core exposes line-oriented `input()` rather than raw key events, so
each key command is followed by `Enter`. An empty line is treated as end of
input and quits, which prevents the TUI from spinning forever when stdin closes.
The limitation is recorded in `docs/ledger/btop-rb.md`; the shared
`docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md` remains the cross-app index and is not
edited by this app slice.

## Layout

- `src/btop-rb.rbl` — canonical entry point; imports the shared entry module
  and starts the CLI.
- `src/btop-rb.rb` — compatible legacy entry point.
- `src/modules/btop_entry.rbl` — shared importable entry wiring exercised by
  tests for real import-to-exit-code behavior.
- `src/modules/btop_core.rb` — `/proc` parsers, rolling history, sparkline
  scaling, navigation state, panel renderer, persistence orchestration, and CLI.
- `src/modules/btop_state.rbl` — checkpoint encoding/validation, atomic writes,
  backup rotation, quarantine and recovery, history summaries, and cooperative
  PID locks. `src/modules/BtopState.rb` links the module so `import BtopState`
  resolves in both `.rb` and `.rbl` entry points.
- `tests/btop-rb_test.rb` — fixed-fixture parser, history, sparkline, state,
  render, CLI-validation, degraded-mode, and fixture-proc tests plus live
  `/proc` integration tests.
- `tests/btop-rb_slice2_test.rbl` — deterministic checkpoint round-trip,
  corruption/backup recovery, quarantine, baseline resume, lock lifecycle, and
  one-shot persistence tests.
- `tests/btop-rb_slice3_hardening_test.rbl` — non-text parser tolerance,
  uneven-history summaries, self-contained `--repair` and `--reset-history`
  paths, automatic primary restoration, schema tightening, end-of-options CLI
  handling, option normalization, quarantine pruning, malformed-lock rejection,
  backup rotation hygiene, and CSV escaping tests.
- `tests/btop-rb_slice5_hardening_test.rbl` — non-checkpoint clobber
  protection, forced reset, symlink lock/checkpoint guards, bounded quarantine
  and core counts, oversize checkpoint/proc reads, non-finite metrics,
  control-character sanitization, read-error recovery ordering, and
  `--clean-temps` with a fixture `--proc-root`.
- `tests/btop-rb_slice3_state_health_test.rbl` — checkpoint/backup health
  inspection, lock live/stale/invalid diagnostics, state report text/JSON,
  dead-writer orphan cleanup (including live-writer preservation), and the
  `--check-state`/`--clean-temps` CLI tests.
- `tests/btop-rb_slice8_review_fixes_test.rbl`,
  `tests/btop-rb_slice9_review_edge_test.rbl`, and
  `tests/btop-rb_slice10_review_hardening_test.rbl` — safe-integer saturation,
  bounded JSON/display sanitization, bounded parsing and history trimming,
  unique test paths, full Unicode tag-block rejection, bounded combining-mark
  truncation, NUL/directory read rejection, and strict lock claim parsing.
- `tests/fixtures/proc` — deterministic `/proc/stat`, `/proc/meminfo`,
  `/proc/loadavg`, and `/proc/uptime` snapshots used by the collector tests.
- `tests/fixtures/proc-partial`, `proc-corrupt`, `proc-memtotal-only`,
  `proc-malformed-samples`, `proc-empty-load`, `proc-empty-uptime`,
  `proc-short-uptime`, `proc-truncated-loadavg`, `proc-nonnumeric-loadavg`,
  `proc-aggregate-only`, `proc-negative-meminfo`, `proc-negative-cpu`, and
  `proc-long-negative-padded` —
  partial, empty, truncated, aggregate-only, and negative-value proc trees used
  to assert `DEGRADED` handling.
- `tests/fixtures/fake-proc` — numeric PID directories used by the lock tests
  so live-owner, dead-owner, and aged-owner cases stay deterministic.
- `tests/fixtures/proc-nonfinite`, `proc-control`, `proc-many-cores`, and
  `proc-oversize` — non-finite counters, control-character core names, bounded
  core counts, and oversize stat files used by the slice 5 hardening tests.
- `tests/fixtures/symlink-state.ckpt` — a symlinked checkpoint fixture proving
  non-checkpoint overwrite refusal on symlink targets.
- `redblue.manifest` — project name, version, and language range used by `rb`.
- `rb.toml` — package metadata for repository tooling.
- `modules` and `tests/modules` — links to `src/modules` so the entry point and
  the test harness import the same implementation.
- `docs/ledger/btop-rb.md` — app-local `[BLOCKED_BY_CORE]` record for terminal,
  metrics, filesystem-durability, and concurrency gaps.

## Test

From `apps/btop-rb`:

```sh
rb test
```

The suite covers CPU, memory, load, and uptime parsing, malformed-input
hardening, CPU-delta math, per-core history retention, sparkline level mapping
and windowing, formatting, navigation bounds, scaling, argument validation,
fixture-root collection, degraded-mode rendering, and live `/proc` collection.
Slice 2 tests add checkpoint round-trips, checksum and trailing-data rejection,
BOM/CRLF tolerance, backup restore, double-corruption fallback, quarantine
pruning, baseline resume, lock blocking/stale/aged/heartbeat/error paths,
CSV/JSON/summary output, reset/repair, and unwritable-path handling. Slice 3
tests add non-text and missing-input parser coverage, longest-series summary
math, the real CLI repair/reset paths, automatic primary restore from backup,
duplicate-core and fractional-stat schema rejection, `--` argument handling,
repeated/alias/bounded option parsing, quarantine pruning order, malformed-lock
rejection, backup rotation without temp-file leaks, CSV escaping, checkpoint
and lock health reports, and dead-writer temp cleanup that preserves live
writers. The tests
use fixture proc trees and temporary files and do not sleep on live data or
assert machine-specific values.

## Notes

The collector reads `/proc` directly because Redblue has no portable process or
resource API. Raw single-key input, terminal-size detection, and a portable
metrics API remain upstream core gaps. Redblue v0.26.0 exposes `sys.exit(code)`,
which the entry point uses through `exit_code` for real nonzero CLI exit
statuses (missing/malformed `ok`/`status` fields fail closed). `fsync`,
directory sync, owner/mode/inode identity, descriptor-relative `O_NOFOLLOW`
open/append, bounded pre-read I/O, rename-no-replace, advisory `flock`, and
keyed-integrity secret access are also unavailable; `path.lstat` and
`files.create_exclusive` are available and used for symlink/non-regular
preflight and atomic initial lock/temp creation, but release is formally
blocked on BTOP-010 and BTOP-012 because descriptor-bound/no-follow bounded
I/O, advisory locking, rename-no-replace, enforced owner-only modes, and fsync
durability are required to close the stat/read/append/rename/delete race;
`BtopState.release_gate_status()` enforces a fail-closed release gate while
those blockers remain, durability still depends on OS writeback, checkpoints
are untrusted input (including forged-checksum fixtures) whose unkeyed
checksums detect only accidental corruption (not authentication), and lock
takeover is cooperative. Lock acquisition serializes concurrent startup through `files.create_exclusive`
only: stale or unsafe locks are retired by rename-then-verify and the canonical
path is freshly created, with no `files.append` path (legacy append logs remain
readable). Full tag-character stripping, NUL/binary rejection, bounded
combining-run truncation with grapheme-aware ZWJ/flag width, byte-bounded word
scanning, shared path validation, and extended CSV formula guards harden
parsing and rendering. The bounded unkeyed checksum comparison helper
(`BtopState.checksum_corruption_equal`) is documented as non-security
equality: Redblue interpreter execution and variable-size UTF-8 transcoding
are not timing-safe, so it is used only for bounded unkeyed checksum
comparisons and must not protect secrets or tokens; the historical
`constant_time_equal` alias has been removed. Ordinary non-volatile file reads
are bound by a matching non-empty content digest (hash of a separate path
re-read) plus `kind`/`size`/`is_symlink` shape checks, and compare optional
inode/dev/uid/gid/mode/mtime metadata only when both sides expose the same
field; this leaves an explicitly documented TOCTOU residual between the
post-read relstat and the consumer open.
These gaps are
logged in the app-local `docs/ledger/btop-rb.md`; the shared cross-app ledger is
left unchanged.
