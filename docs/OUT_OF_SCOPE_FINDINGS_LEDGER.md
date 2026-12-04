# Out-of-Scope Findings & Upstream Core Blockers Ledger

Entries logged here follow `AGENTS.md` Section "Out-of-Scope Findings & Defect Protocol"
and `docs/FUTURE_ROADMAP_AND_DEFERRED.md` Section 31.1 (`[BLOCKED_BY_CORE]` / `[COMPILER_REGRESSION]`).

| ID | Status | Target Component | Summary | Reproduction Snippet | Upstream Link |
|---|---|---|---|---|---|
| SYS-001 | [BLOCKED_BY_CORE] | sysmon / core stdin | Redblue exposes line-oriented `input()` but no raw or single-key terminal event API. The sysmon TUI must read a command line and wait for Enter instead of reacting to individual keypresses. | `set key to input()` then compare the whole line; no `console.read_key` equivalent exists. | authorss81/redblue |
| SYS-002 | [BLOCKED_BY_CORE] | sysmon / stdlib terminal | No terminal-size, ioctl, or resize-signal API is available, so sysmon uses a fixed page size and cannot adapt its table to the current window height or width. | `terminal.size()` / `terminal.columns()` are unavailable; the TUI hard-codes its page size. | authorss81/redblue |
| SYS-003 | [BLOCKED_BY_CORE] | sysmon / stdlib process | No portable process enumeration or process-control API is exposed. sysmon reads Linux `/proc` directly, which makes the app Linux-specific. | `process.list()` and `process.info(pid)` are unavailable; sysmon calls `files.read("/proc/<pid>/stat")`. | authorss81/redblue |
