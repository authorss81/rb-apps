# app-bandwhich findings ledger

This file records app-bandwhich-specific `[BLOCKED_BY_CORE]` items. The shared
`docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md` remains the cross-app index and is not
edited by this slice.

| ID | Status | Target | Summary | Workaround |
| --- | --- | --- | --- | --- |
| BW-001 | [BLOCKED_BY_CORE] | app-bandwhich / stdlib network | No packet capture, raw socket, BPF, or sniffing API is exposed, so live capture cannot read individual packets. | Live Linux mode reads `/proc/net/dev`, the `/proc/net/{tcp,tcp6,udp,udp6}` tables, and `/proc/<pid>/fdinfo`, then estimates per-process and per-connection rates from interface byte deltas. A classic pcap replay path decodes Ethernet, raw IP, Linux SLL/SLL2, VLAN, IPv4, IPv6, TCP, UDP, and ICMP frames for deterministic Linux/macOS captures. |
| BW-002 | [BLOCKED_BY_CORE] | app-bandwhich / stdlib files | No readlink or realpath API is exposed, so socket ownership cannot follow `/proc/<pid>/fd/<fd>` links. | Ownership is resolved by parsing the `ino:` line from `/proc/<pid>/fdinfo/<fd>` and matching it to the socket inode reported by the kernel network tables. |
| BW-003 | [BLOCKED_BY_CORE] | app-bandwhich / core stdin | Redblue exposes line-oriented `input()` but no raw or single-key terminal event API, and EOF is only observable as an empty line. | The TUI reads one command per line and waits for Enter; `q` or an empty line exits so Ctrl-D and `</dev/null` terminate cleanly. Prefix commands (`/TEXT`, `:host`, `:sort`, `:history`, `:dns`) provide filtering and sorting without single-key input. |
| BW-004 | [BLOCKED_BY_CORE] | app-bandwhich / stdlib terminal | No terminal-size, ioctl, or resize-signal API is available. | The renderer uses a fixed, configurable page size and bounded column widths; it cannot reflow to the current window height or width during a resize. |
| BW-005 | [BLOCKED_BY_CORE] | app-bandwhich / stdlib process | No portable socket, connection, or process enumeration API is exposed. | Live collection parses Linux `/proc`; platform detection reports `linux`, `macos`, or `unknown`, and `--diagnose` explains missing sources and recovery steps. On non-Linux hosts the pcap replay path remains available. |
| BW-006 | [BLOCKED_BY_CORE] | app-bandwhich / core concurrency | No thread, async-task, timer, select, or poll API is exposed, so DNS resolution cannot run on a background worker while packet capture continues. | A bounded, deduplicating DNS queue is advanced cooperatively on each sample and resolves from the hosts file plus cache with positive and negative TTLs, so lookups never block capture and pending work is capped. |
