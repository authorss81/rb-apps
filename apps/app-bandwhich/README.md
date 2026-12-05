# app-bandwhich

A pure-Redblue terminal bandwidth monitor for Linux. It samples the kernel
network tables and the `/proc` filesystem, then renders per-interface,
per-process, and per-connection usage with an ANSI terminal UI.

## Features

- Real interface throughput from `/proc/net/dev`, measured as byte deltas
  between two samples.
- TCP and UDP connection inventory from `/proc/net/tcp`, `/proc/net/tcp6`,
  `/proc/net/udp`, and `/proc/net/udp6`.
- Socket-to-process ownership by matching socket inodes against
  `/proc/<pid>/fdinfo/<fd>`, with process names from `/proc/<pid>/comm` and a
  `/proc/<pid>/cmdline` fallback.
- Per-process and per-connection rate views. Rates are estimated by attributing
  each interface's byte delta to the sockets owned by the process, weighted by
  the kernel socket queue depth.
- IPv4, IPv6, and IPv4-mapped IPv6 endpoint formatting, including little-endian
  kernel address decoding and zero-run compression.
- Keyboard-driven navigation, paging, sorting, pause, help, and an idle/all
  connection toggle.
- One-shot text and JSON reports for scripts, health checks, and tests.
- No third-party dependencies and no network access.

## Requirements

- Linux with a mounted `/proc`.
- Redblue 0.8.x (`rb` on `PATH`). The manifest targets language `0.2.0`.

## Run

From `apps/app-bandwhich`:

```sh
rb run src/app-bandwhich.rb
rb run src/app-bandwhich.rb --once
rb run src/app-bandwhich.rb --json
rb run src/app-bandwhich.rb --connections
rb run src/app-bandwhich.rb --all
rb run src/app-bandwhich.rb --interval=2
rb run src/app-bandwhich.rb --page-size=8
```

`--once` prints one report. `--json` prints the same report as JSON.
`--interval=N` sets the seconds between samples (fractions are allowed).
`--connections` starts on the connection panel, and `--all` includes idle or
unowned connections instead of filtering them out.

## Keys

| Key | Action |
|---|---|
| `tab` / `t` | switch between the process and connection panels |
| `j` / `down` | select the next row |
| `k` / `up` | select the previous row |
| `next` / `pgdn` | move down one page |
| `prev` / `pgup` | move up one page |
| `g` / `home` | select the first row |
| `end` | select the last row |
| `s` | cycle the sort field for the current panel |
| `a` | show or hide idle connections |
| `p` | pause or resume sampling |
| `h` / `?` | toggle the help panel |
| `c` | clear the status message |
| `r` / `Enter` | take a fresh sample |
| `q` | quit |

The Redblue core exposes line-oriented `input()` rather than raw key events, so
each key command is followed by `Enter`. The limitation is recorded in
`docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md`.

## How rates are measured

The kernel exposes cumulative byte counters per network interface in
`/proc/net/dev`, but it does not publish cumulative bytes per socket in
`/proc/net/*`. app-bandwhich therefore reports real interface throughput and
derives per-process and per-connection shares from the sockets each process
owns. A connection's share is weighted by its current send and receive queue
depth, so busy sockets receive a larger portion of the interface delta than
idle ones. This is an estimate, not a packet-capture measurement; raw packet
sniffing is logged as a core limitation.

Loopback sockets are attributed to the loopback interface and all other sockets
to the remaining interfaces. Connections without an owning process are still
listed when `--all` is enabled but do not contribute to process totals.

## Layout

- `src/app-bandwhich.rb` — entry point; imports the core and starts the CLI.
- `src/modules/bandwhich_core.rb` — `/proc` parsers, socket ownership,
  rate estimation, report model, navigation state, renderer, and CLI.
- `tests/app-bandwhich_test.rb` — fixed-fixture parser, address, rate, state,
  rendering, and CLI tests plus live `/proc` integration tests.
- `redblue.manifest` — project name, version, and language range used by `rb`.
- `rb.toml` — package metadata for repository tooling.
- `modules` and `tests/modules` — links to `src/modules` so the entry point and
  the test harness import the same implementation under Redblue's import rules.

## Test

From `apps/app-bandwhich`:

```sh
rb test
```

The suite covers net-device and socket-table parsing, IPv4 and IPv6 address
decoding, descriptor inode discovery, socket ownership helpers, active and
loopback classification, interface delta math, weighted rate attribution,
process aggregation, formatting, sorting, navigation, rendering, argument
parsing, and live `/proc` collection. The live tests assert types and ranges
rather than machine-specific traffic values.

## Notes

The collector intentionally reads `/proc` directly because the Redblue standard
library does not expose a socket, packet-capture, process, or terminal-control
API. This keeps the app dependency-free but makes it Linux-specific. Raw packet
capture, readlink, single-key input, terminal size detection, and portable
process enumeration are logged as upstream core gaps in
`docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md`.
