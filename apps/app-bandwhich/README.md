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
- Keyboard-driven navigation, paging, sorting, live filtering, pause, help,
  and an idle/all connection toggle.
- Classic pcap replay for Ethernet, raw IP, Linux SLL/SLL2, and loopback
  captures, including VLAN, IPv4, IPv6, TCP, UDP, and ICMP decoding. Replayed
  TCP flags derive connection states such as `SYN_SENT`, `SYN_RECV`, `RESET`,
  and `CLOSING` instead of reporting every flow as established.
- A bounded, deduplicating DNS queue with positive and negative TTLs. Lookups
  advance cooperatively between samples and never block capture. Expired
  entries are pruned on every refresh so the cache cannot grow stale.
- Bounded short-lived connection history with TTL and entry caps so retired
  sockets remain visible without unbounded memory growth. Duplicate live rows
  are merged and retired sockets can reactivate without losing their totals.
- A bounded least-recently-used connection cache keyed by protocol, endpoints,
  inode, and pid. Sockets that vanish between scans are retired; the least
  recently touched row is evicted once `--max-connections` is reached.
- A stable `--snapshot json` schema (`app-bandwhich.snapshot/v1`) for scripting,
  with kernel and attributed byte totals plus a reconciliation block. It emits
  empty arrays and zero totals with exit status 0 when no sockets are visible.
- Interface add/remove/counter-reset detection with automatic rate recovery.
- Capture diagnostics that classify permission failures and suggest a recovery.
- Strict `/etc/hosts` parsing that validates IPv4 and compressed IPv6 forms
  before adding a name mapping.
- Sorting that tolerates null or mixed row values through the live capture
  instead of raising a comparison error.
- CLI options accept both `--flag=value` and `--flag value`, ignore invalid
  numbers, and allow zero interval/history bounds for deterministic runs.
- One-shot text and JSON reports for scripts, health checks, and tests.
- No third-party dependencies and no network access.

## Requirements

- Linux with a mounted `/proc`.
- Redblue 0.8.x (`rb` on `PATH`). The manifest targets language `0.2.0`.

## Run

From `apps/app-bandwhich`:

```sh
rb run src/app-bandwhich.rbl
rb run src/app-bandwhich.rbl --once
rb run src/app-bandwhich.rbl --json
rb run src/app-bandwhich.rbl --snapshot json
rb run src/app-bandwhich.rbl --snapshot text
rb run src/app-bandwhich.rbl --auto --frames=5
rb run src/app-bandwhich.rbl --connections
rb run src/app-bandwhich.rbl --all
rb run src/app-bandwhich.rbl --interval=2
rb run src/app-bandwhich.rbl --page-size=8
rb run src/app-bandwhich.rbl --filter=ssh --sort=upload
rb run src/app-bandwhich.rbl --host=example --no-dns
rb run src/app-bandwhich.rbl --pcap=capture.pcap --local=10.0.0.2
rb run src/app-bandwhich.rbl --diagnose
```

`src/app-bandwhich.rbl` is the canonical entry point; `src/app-bandwhich.rb`
remains as a compatible legacy entry. `--once` prints one report. `--json`
prints the same report as JSON. `--snapshot json` prints the stable
`app-bandwhich.snapshot/v1` schema for scripts and exits 0 even when the kernel
tables contain no sockets. `--snapshot text` renders the same totals, process
and connection data as a human-readable report. `--auto --frames=N` renders a fixed number of
fixed-interval live frames without waiting for input. `--interval=N` sets the
seconds between samples (fractions are allowed). `--connections` starts on the
connection panel, and `--all` includes idle or unowned connections instead of
filtering them out. `--filter`, `--host`, and `--sort` set the initial view;
`--history-ttl` and `--max-connections` bound retained short-lived rows.
`--pcap` replays a capture and `--local` marks local addresses for direction.
`--diagnose` prints capture source health and permission recovery steps. Value
options can be written as `--interval=2` or `--interval 2`; a missing value does
not swallow the following flag.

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
| `/TEXT` | filter the current panel as you type |
| `:host HOST` | filter connections by resolved host or remote address |
| `:sort FIELD` | jump to a sort field such as `rx_rate`, `tx_rate`, `host`, or `process` |
| `:history` | show or hide retained short-lived connections |
| `:dns` | toggle hostname resolution |
| `:clear` / `x` | clear filters and host filters |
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

`--snapshot json` reconciles the attributed connection totals against the
kernel interface deltas in `totals` and `reconciliation`. The documented
tolerance is 5% of the larger kernel direction or 4096 bytes, whichever is
greater. Attribution can be lower than the kernel when sockets have no visible
owner or when queue weights are stale, and the snapshot reports
`reconciliation.within_tolerance` rather than hiding the difference.

## Failure behavior

When the required `/proc/net/dev`, `/proc/net/tcp`, or `/proc/net/udp` sources
are missing or unreadable, the CLI prints a diagnostic naming the source and
suggests running on Linux with `/proc` mounted or replaying a capture with
`--pcap`. It exits non-zero through the entry-point assertion instead of
panicking. Sockets disappearing between refreshes are normal: the LRU and
history keep their totals and mark them inactive for the next scan.

## Layout

- `src/app-bandwhich.rbl` — canonical entry point; imports the core and starts
  the CLI. `src/app-bandwhich.rb` remains as a compatible legacy entry.
- `src/modules/bandwhich_core.rb` — `/proc` parsers, socket ownership,
  rate estimation, report model, navigation state, renderer, and CLI.
- `src/modules/bandwhich_protocol.rbl` — packet, pcap, DNS queue, connection
  history, interface-change, permission, sorting, and filtering helpers.
- `src/modules/bandwhich_testkit.rbl` — deterministic packet and pcap fixtures.
- `tests/app-bandwhich_test.rbl` — canonical fixed-fixture parser, address,
  pcap linktype, DNS, history, state, rendering, and CLI tests plus live
  `/proc` integration tests. `tests/app-bandwhich_test.rb` keeps the original
  compatibility suite.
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
parsing, Ethernet/SLL/SLL2/raw pcap decoding, DNS queue bounds, history caps,
permission classification, missing-field sorting fallbacks, and live `/proc`
collection. `tests/app-bandwhich_edge_test.rbl` adds malformed IPv6 host
validation, duplicate-flow merging, zero-bound CLI handling, separated option
values, null-safe sorting, truncated transport headers, and empty pcap
regression coverage. The live tests assert types and ranges rather than
machine-specific traffic values. `tests/app-bandwhich_lru_snapshot_test.rbl`
adds LRU bound and eviction checks, snapshot schema/reconciliation assertions,
no-socket snapshots, /proc diagnostics, guarded `--snapshot` parsing, socket
disappearance between scans, and flicker-free repaint coverage.

## Notes

The collector intentionally reads `/proc` directly because the Redblue standard
library does not expose a socket, packet-capture, process, or terminal-control
API. This keeps the app dependency-free but makes live collection
Linux-specific; the pcap replay path also accepts macOS-style captures. Raw
packet capture, readlink, single-key input, terminal size detection, portable
process enumeration, and true background DNS are logged as upstream core gaps
in `docs/ledger/app-bandwhich.md` and the shared
`docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md`.
