# sysmon findings ledger

This file records sysmon-specific `[BLOCKED_BY_CORE]` items. The shared
`docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md` remains the cross-app index and is not
edited by the sysmon slice.

| ID | Status | Target | Summary |
|---|---|---|---|
| SYS-001 | [BLOCKED_BY_CORE] | sysmon / core stdin | Redblue exposes line-oriented `input()` but no raw single-key reader or explicit EOF signal, so the TUI waits for Enter and treats a blank line as quit. |
| SYS-002 | [BLOCKED_BY_CORE] | sysmon / stdlib terminal | No terminal-size, ioctl, or resize API exists, so sysmon uses a fixed page size. |
| SYS-003 | [BLOCKED_BY_CORE] | sysmon / stdlib process | No portable process enumeration/control API exists, so sysmon reads Linux `/proc` directly. |
| SYS-004 | [BLOCKED_BY_CORE] | sysmon / stdlib files | No `fsync`/`fdatasync` API exists. Checkpoints use a temp-file rename and recover from process crashes, but power-loss durability depends on OS writeback. |
| SYS-005 | [BLOCKED_BY_CORE] | sysmon / core concurrency | No file locking, atomic exclusive-create, threads, async tasks, timers, select, or poll API exists. sysmon uses a cooperative PID lock that reclaims stale owners and records the remaining check/rename race. |
| SYS-006 | [BLOCKED_BY_CORE] | sysmon / CLI exit status | No process-exit/status API exists. The CLI validates flags and prints descriptive `Error: ...` messages, but automation must inspect stderr for failure. |
| SYS-007 | [BLOCKED_BY_CORE] | sysmon / stdlib files | No `lstat`, `readlink`, `realpath`, inode, or hardlink-identity API exists, so sysmon cannot detect a symlink or hardlink that makes the lock and checkpoint the same file. Lexical aliases are rejected with normalized absolute paths, but canonical file identity remains unavailable. |

Slice 2 hardening did not require new core features: load/uptime/swap parsing,
checkpoint schema validation, trailing-data rejection, temp-file cleanup, CLI
format aliases, sort synonyms, and lock/checkpoint collision checks are all
implemented with existing Redblue text, record, JSON, hashing, and file APIs.
Checkpoint rotation to `FILE.bak`, backup restoration after primary corruption,
oversized-line rejection, deeper envelope/config validation, process
name/command/PID filtering, and row limits use the same existing APIs; the
backup copy inherits the SYS-004 and SYS-005 durability and locking limits.

Slice 3 hardening also used only existing core APIs: extended sort keys,
state/UID filters, CSV output, effective-config dumping, chronological
checkpoint validation, history summaries, unique quarantine names, quarantine
pruning, on-demand backup repair, lock payload validation, session-checked
release, owner heartbeats, and age-based stale detection. No new
`[BLOCKED_BY_CORE]` items were introduced. Heartbeats and age-based staleness
still inherit the SYS-005 cooperative-lock race, and backup repair inherits the
SYS-004 durability limit.
