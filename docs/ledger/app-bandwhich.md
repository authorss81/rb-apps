# app-bandwhich ledger

## Status
- Production-hardening implementation exists in `src/modules/bandwhich_core.rb` and `src/modules/bandwhich_protocol.rbl`.
- Canonical entry: `src/app-bandwhich.rbl` (`.rb` kept for compatibility).
- Deterministic tests cover parsing, packet/pcap decoding, DNS queue, history bounds, filtering/sorting, interface-change detection, permission diagnostics, rendering, CLI, and live `/proc` integration.
- Replayed TCP captures derive connection state from SYN/ACK/FIN/RST flags, and the bounded DNS cache expires entries on every refresh.
- A bounded LRU cache keys connections by protocol, endpoints, inode, and pid, retires sockets that vanish between scans, and evicts the least recently touched row at `--max-connections`.
- `--snapshot json` emits `app-bandwhich.snapshot/v1` with interfaces, processes, connections, kernel/attributed byte totals, and a 5%-or-4096-byte reconciliation tolerance. It exits 0 with an empty schema when no sockets are visible.
- Missing or unreadable `/proc/net/{dev,tcp,udp}` sources produce a named diagnostic and a non-zero entry-point status instead of a panic.
- The TUI repaints from the cursor home position (`ESC[H`/`ESC[0J`) rather than a full-screen clear, avoiding flicker at the 1s default interval.

## [BLOCKED_BY_CORE]
- Raw packet capture / BPF / AF_PACKET socket API is not available in Redblue stdlib. Live collection uses `/proc/net/dev` and `/proc/net/{tcp,tcp6,udp,udp6}` on Linux; pcap replay is supported for offline/cross-platform capture analysis.
- True asynchronous/background DNS resolver (threads, async IO, or non-blocking reverse DNS syscall) is not available. Hostname resolution is implemented as a bounded, cooperative DNS queue stepped between refreshes using `/etc/hosts` (and injected host maps), so it never blocks capture/sampling.
- `readlink`/symlink target API is not exposed; socket inode ownership is resolved by scanning `/proc/<pid>/fdinfo/*` instead of following `/proc/<pid>/fd/*` symlinks.
- Raw terminal key input / TTY mode control / terminal size API is not exposed. The TUI uses line-oriented `input()` commands and a fixed page size (`--page-size`).
- Portable process/network enumeration APIs are not exposed; live capture is Linux `/proc`-specific (with macOS/pcap replay support for captures).
- No process-exit/status API for CLI wrappers; `rb run` exit code cannot be set to jq-style values (not applicable here, but consistent platform limitation).

## Verification
- `rb test` (in `apps/app-bandwhich`): pass.
- `ops-core/verify.sh app-bandwhich target-repo`: pass.
