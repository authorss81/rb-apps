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

Slice 3 completion added no new core blockers. Three core semantics shaped the
work and are recorded here for future slices: (1) functions in an imported
module must be defined before they are called, so helpers used by checkpoint
and lock code are ordered topologically; (2) variables are dynamically scoped
across calls, so each function keeps a unique local-name prefix to avoid
clobbering a caller's parameters (for example `proc_file` now uses `pf_base`
and `unique_temp_path` uses `utp_base`); and (3) `files.lines` can preserve a
UTF-8 BOM or trailing carriage return, so checkpoint reads normalize both before
verifying the checksum. The new behavior (BOM/CRLF tolerance, conflicting
format detection, integer-only `--uid`, lock/backup collision rejection,
monotonic heartbeats, and unique lock temporary files) is covered by
`tests/sysmon_hardening_test.rbl`.


Resilience hardening added no new `[BLOCKED_BY_CORE]` items. PID-reuse-safe CPU
attribution uses the `starttime` field already present in `/proc/<pid>/stat`;
monotonic history epochs and pre-write checkpoint validation reuse the existing
JSON, hashing, and file APIs; and `--lock-stale-age=N` exposes the existing
age-based lock probe through the CLI. Two more core semantics shaped the
layout: `.rbl` files cannot be imported as modules, so the shared
implementation stays in `src/modules/sysmon_core.rb` while
`src/sysmon.rbl` is the canonical executable entry; and `rb test`
auto-discovery walks `*_test.rb` files only, so the canonical
`tests/sysmon_resilience_test.rbl` has a byte-identical `.rb` mirror to ensure
the normal test command exercises the same assertions, while
`rb test <file>.rbl` still runs the canonical file directly. Age-based takeover continues to inherit
the SYS-005 cooperative-lock race, and pre-write validation inherits the SYS-004
durability limit.

Slice 3 CLI completeness added `--exclude`/`-x` process hiding without new
`[BLOCKED_BY_CORE]` items. It reuses the existing case-insensitive name,
command, and PID matcher, composes with `--filter`/`--state`/`--uid`, and is
covered by deterministic view-model, parser, rendering, and `--dump-config`
assertions in `tests/sysmon_test.rb`.

Final Slice 3 edge hardening added no new `[BLOCKED_BY_CORE]` items. Checkpoint
writes now refuse to replace a valid primary when its `FILE.bak` rollback copy
cannot be refreshed, so a transient backup failure cannot silently remove the
only good recovery point; a corrupt or missing primary is still replaced. Lock
payloads with a blank session are treated as invalid and reclaimed like other
stale locks. Checkpoint and backup writers now use call-unique local names
(`bc_`/`wcp_`) to avoid Redblue's dynamic-scope clobbering across nested calls.
These behaviors, plus persistence ordering, missing-primary/corrupt-backup
recovery, healthy-primary repair, one-shot format completeness, and malformed
state/fractional option rejection, are covered by
`tests/sysmon_slice3_edge_test.rbl`.
The new edge-case file is mirrored as `.rb` because `rb test` only
auto-discovers `*_test.rb`; `ops-core/verify.sh` runs both the canonical `.rbl`
and the mirror. A checked-in directory fixture occupies a checkpoint backup
path so the backup-refresh failure branch is exercised deterministically.
