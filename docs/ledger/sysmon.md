# sysmon findings ledger

This file records sysmon-specific `[BLOCKED_BY_CORE]` items. The shared
`docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md` carries the cross-app index and mirrors
these sysmon blockers.

| ID | Status | Target | Summary |
|---|---|---|---|
| SYS-001 | [BLOCKED_BY_CORE] | sysmon / core stdin | Redblue exposes line-oriented `input()` but no raw single-key reader or explicit EOF signal, so the TUI waits for Enter and treats a blank line as quit. |
| SYS-002 | [BLOCKED_BY_CORE] | sysmon / stdlib terminal | No terminal-size, ioctl, or resize API exists, so sysmon uses a fixed page size. |
| SYS-003 | [BLOCKED_BY_CORE] | sysmon / stdlib process | No portable process enumeration/control API exists, so sysmon reads Linux `/proc` directly. |
| SYS-004 | [BLOCKED_BY_CORE] | sysmon / stdlib files | No `fsync`/`fdatasync` API exists. Checkpoints use a temp-file rename and recover from process crashes, but power-loss durability depends on OS writeback. |
| SYS-005 | [BLOCKED_BY_CORE] | sysmon / core concurrency | `files.create_exclusive` and `files.try_lock` exist and are used for lock claims plus a reclamation/release guard, but core still exposes no descriptor-bound atomic compare-and-unlink/rename, threads, async tasks, timers, select, or poll API. An uncooperative path swap can still race lock operations and sampling remains synchronous. |
| SYS-006 | [BLOCKED_BY_CORE] | sysmon / CLI exit status | No process-exit/status API exists. The CLI validates flags and prints descriptive `Error: ...` messages, but automation must inspect stderr for failure. |
| SYS-007 | [RESOLVED] | sysmon / stdlib files | `path.lstat`, `path.realpath`, and `path.same_file` exist and are used to reject symlink parents/final symlinks and irregular files, check resolved identity around opens, and canonicalize collision checks. No numeric mode/nlink/hardlink-creation or directory-fd `openat`/`O_NOFOLLOW`/descriptor-`fstat` API exists, so a same-directory path-swap window remains (SYS-005). |
| SYS-008 | [BLOCKED_BY_CORE] | sysmon / stdlib files | `path.list(directory)` returns a fully materialized list; sysmon bounds processed PID entries and per-process IO but cannot bound the initial directory listing allocation on an untrusted proc root because core exposes no lazy directory iterator. |
| SYS-009 | [BLOCKED_BY_CORE] | sysmon / stdlib files | `files.next_line` allocates a whole line before the post-line byte cap can reject it, and core exposes no bounded chunk/line reader or descriptor `fstat`/`O_NOFOLLOW` open. sysmon checks path kind/size/realpath before and after open and caps bytes/lines, but a same-path swap or giant single line can still allocate before rejection. |
| SYS-010 | [BLOCKED_BY_CORE][RELEASE_BLOCKER] | sysmon / stdlib files | No `openat`/`O_NOFOLLOW`/`O_NONBLOCK`/descriptor `fstat`/`renameat` API exists. Directory validation and listing pin the parent through `files.open_lines` + `/proc/self/fd/N` and verify same-file identity, and reads bind the opened descriptor before/after use, but path-based create/rename mutations and a FIFO swapped in before the blocking final path open retain documented races until descriptor-relative no-follow/nonblocking syscalls are exposed. `path_race_capabilities()` reports `release_blocker: yes`, `release_blocked: yes`, `release_ready: no`, and `release_blocker_id: "SYS-010"` so the final-open FIFO race is explicitly release-blocked rather than silently accepted. |
| SYS-011 | [BLOCKED_BY_CORE] | sysmon / stdlib files | No multi-file transactional rename/fsync primitive exists. Checkpoint/backup publication now writes replay state under the replay-state lock before renaming the staged file and rolls the prior state back if the rename fails, so handled failures never leave an untracked published file; a process crash between the state commit and rename can still leave the replay generation one step ahead, which fails closed on read until recovery. |
| SYS-012 | [BLOCKED_BY_CORE] | sysmon / stdlib files | `path.lstat` exposes only `kind`/`size`/`is_symlink` and no numeric `uid`/`mode`/`gid`, and core has no `chmod`/`fchown` API. sysmon validates owner and mode bits whenever a runtime exposes them (rejecting foreign owners, group/other permissions, and special bits) and fails closed on malformed metadata, but cannot inspect or tighten a pre-existing key file on the current runtime; key trust therefore relies on a private HOME and mode-0600 creation with restrictive umask. |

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
`tests/sysmon_resilience_test.rbl`.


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

Review hardening added no new code paths requiring unavailable core APIs beyond the
logged SYS-005/SYS-007/SYS-008/SYS-009 limits. The implementation now uses
bounded descriptor reads with post-open size/path rechecks, symlink-parent
rejection, exclusive lock guards plus `/proc/<pid>/stat` starttime identity,
keyed HMAC-SHA-256 framed checkpoints (`SYSMON_HISTORY_KEY` or a validated
64-hex `$HOME/.sysmon_checkpoint_key` created with mode 0600) with fixed-length
byte comparison and strict finite/integer validation, malformed-UTF-8 and
expanded format-control rejection, terminal-cell-aware Unicode sanitization,
CSV formula neutralization, typed ENOENT classification, deterministic
fixture-based collector tests, and self-contained bundled entrypoints (no bare
module import that could be shadowed). Adversarial regressions live in
`tests/sysmon_resilience_test.rbl` and its byte-identical `.rb` mirror, including
wrong-key/forged/truncated/replayed checkpoints, corrupt/symlink/directory key
paths, invalid read limits and budgets, strict digit/PID inputs, display-width
sentinel behavior, pre-created candidate/symlink paths, lock contention and
stale guards, fd pinning after deletion, exact bundle/mirror parity, and
deterministic `run_once` text/JSON/CSV output. Two limitations remain inherent
to the core: pre-existing key files cannot be checked for numeric mode or
ownership because lstat exposes no mode/nlink metadata (SYS-007), and true
multi-process race/spawn tests cannot be written without process/thread APIs,
so race coverage uses same-process contention, pre-created artifacts, and
deleted-path/fd checks (SYS-005).


Slice 4 hardening regenerates both self-contained entry bundles from
`src/modules/sysmon_core.rb`, verifies bundle parity and test-mirror parity,
carries the adversarial hardening suite into the auto-discovered mirrored
resilience suite, revalidates `/proc/<pid>/stat` starttime after status/cmdline
reads, rejects malformed stat records, validates proc roots before listing,
caps fd enumeration, validates path text/traversal in every path helper, bounds
numeric parsing to `MAX_SAFE_INTEGER`, and marks snapshots degraded when
process collection reports errors, truncation, budget or limit hits. The
`path.list` full-materialization and `files.next_line` whole-line allocation
limits remain SYS-008/SYS-009 core blockers, with root-size rejection and
pre-copy character caps reducing exposure.


Review hardening slice (app-fix-201) added SYS-010 for the residual
descriptor-relative mutation/open gap: `openat`/`O_NOFOLLOW`/`O_NONBLOCK`/
`renameat`/descriptor `fstat` are unavailable, so path validation and directory
listings pin the parent directory via `files.open_lines` + `/proc/self/fd/N`
with same-file identity rechecks, read paths revalidate the final regular-file
identity immediately before opening, bind the pinned descriptor, and reject any
observable swap; unsafe anchors fail closed. A FIFO swapped into the final
component before core's blocking path open can still block inside core until
non-blocking/no-follow open primitives exist; `path_race_capabilities()`
reports this residual explicitly. Path text validation rejects C0/DEL/C1
controls and malformed UTF-8 using raw-byte validation before trimming,
non-ASCII key/path slicing uses codepoint-safe splitting, display
sanitization/slicing cap input bytes/cells, emitted codepoints and combining
mark floods, and accumulate with list + `text.join` instead of quadratic string
concatenation. Failed bounded-read/process attempts now expose and commit
attempted byte/entry consumption so repeated failing reads drain the snapshot
budget instead of bypassing it. The backup-blocked edge test is serialized with
a sleep instead of a busy spin, backed by a tracked non-empty blocker fixture,
and uses per-run temp names for control-byte path checks so parallel test runs
cannot collide. The legacy `.rbl`-only hardening file was folded into the
mirrored resilience suite so default `rb test` discovery executes it and the
bundle/mirror parity test no longer needs exemptions.

App-fix-201 review fixes close the session/lock/replay regressions: the legacy
`release_lock(path, pid)` wrapper now requires a caller-supplied owning session
and never trusts the session read from the lock file, `new_session()` draws its
ownership token from `secure_random_hex()` and fails closed if entropy is
unavailable, lock identity requires `/proc/<pid>/stat` starttime so legacy and
same-PID/reused-PID locks are reclaimable instead of blocking forever, replay
state parsing bounds JSON depth before parsing both wrapper and body, copied
checkpoints on untracked paths are rejected, the 4096-entry state table fails
closed on overflow, stale timed orphan `.reclaim` guards recover while legacy
marker-only guards still fail closed, and replay-state/key paths reject an
unset, root, or relative `HOME`/`SYSMON_HISTORY_KEY_FILE` so secrets and state
are never anchored to an untrusted CWD. Adversarial regressions for these
cases live in `tests/sysmon_slice3_edge_test.rbl` and its byte-identical `.rb`
mirror. The pre-existing key-file mode/ownership check remains impossible
because `path.lstat` exposes no numeric mode/nlink metadata (SYS-007), and the
final-component blocking-open swap remains recorded as SYS-010 pending core
`openat`/`O_NOFOLLOW`/`O_NONBLOCK`/descriptor `fstat`.


App-fix-201 review fixes close the remaining review findings without
removing working behavior. Display width is now grapheme-aware across
`text_display_width`, `sanitize_display`, and `slice_display_width`: regional
indicator pairs count as one two-cell flag instead of two glyphs of four cells,
and emoji skin-tone modifiers render zero-width on their base. Every unchecked
`bytes.from_text` in the checkpoint, lock, replay-state, and path validators
now routes through the fail-closed byte-length helpers and catch pattern.
Token splitting scans bounded chunks under a token/character cap and fails
closed on delimiter floods or oversized tokens, and `parse_loadavg` parses its
`running/total` pair with the same bounded helper instead of splitting an
uncapped token. Directory listing still inherits the `path.list`
materialization limit recorded as SYS-008 because core exposes no lazy
directory iterator, but it now caps requested entries, rejects oversized
directory metadata, and keeps anchored identity/post-listing rechecks.
`parse_process_stat` enforces the line byte limit before trimming or scanning
with `index_of`/`last_index_of`. `same_process_identity` and `baseline_valid`
accept the valid nonnegative kernel starttime value `0` while continuing to
reject negative, fractional, missing, and malformed values.

Replay-state publication is now ordered under the replay-state lock: the new
generation is durably written before the staged checkpoint/backup rename, the
prior replay state is restored if the rename fails, and every failure path
removes the actual generated `.tmp.<pid>...`/`.restore...` staged path. The
fake directory-target test was replaced by one that observes the real staged
path and proves its cleanup after a failed rename, plus a guarded replay-lock
failure test proving no checkpoint is published and no staging suffix remains.
The FIFO-swap blocking residual remains documented as SYS-010, and the
cross-file crash window under SYS-011 requires a core rename-transaction or
crash-journal primitive.

Latest app-fix-201 review hardening closes the remaining concrete findings. Key-file checks now validate `stat.uid`/`mode` when exposed and reject foreign/group/other/special metadata; the current runtime metadata gap is logged as SYS-012. `sysmon_trusted_home_text` rejects relative, traversal, trailing-slash, whitespace, control, and format-control HOME/key-file paths, and replay-state/key overrides reject relative or parent-traversal paths. `split_delimited_bounded` validates finite positive integer caps and carries partial multi-character separators across chunk boundaries. `proc_environ_value` scans NUL-delimited `/proc/self/environ` in bounded chunks with entry/byte caps before matching keys. `copy_record` deep-copies via JSON and fails closed instead of aliasing caller records, and `monotonic_sample` never mutates its input. Replay-state tests isolate state/key paths in per-test `/tmp` directories and clean them up. RFC 4231 HMAC-SHA-256 known-answer vectors are explicitly cited, hostile-environment/HOME/separator/key-metadata/large-directory regressions were added, and the FIFO final-component blocking-open residual remains explicitly reported as `fifo_swap_availability_risk` under SYS-010. Directory listing still cannot avoid `path.list` materialization until core provides a lazy iterator (SYS-008), but caps before/after listing and now has oversized-directory truncation/invalid-cap coverage.

Review closeout (app-fix-201): `main()` now delegates to `main_with_args()` so the CLI entrypoint is directly smoke-tested while both generated bundles still end with `sysmon_core.main()`, and tests verify the bundle tail and one-shot/version/error dispatch. Authenticated checkpoints run a chunked bounded-depth JSON scan before `json.parse` (preserving maximum-size payloads while rejecting nesting over 16). Mutating `--repair` requires an acquired single-instance lock: `--repair --no-lock` is rejected at argument parsing, the backward-compatible `repair_history(options)` helper refuses mutation without a lock, and `main` uses `repair_history_with_lock`. Test files start with a no-import preflight asserting the `modules` and `tests/modules` symlinks resolve to the canonical source, and the main test suite independently enforces bundle and `.rbl`/`.rb` mirror byte parity. The SYS-010 final-open FIFO race remains a formal release blocker with explicit capability fields and remains tracked as `[BLOCKED_BY_CORE][RELEASE_BLOCKER]`.

Post-review hardening (app-fix-201): lock/reclaim guards now carry an owner PID/starttime/session plus a per-acquisition CSPRNG fencing token, derive guard staleness from monotonic `/proc/uptime` only (never wall clock), never reclaim a guard with a live recorded owner (including a paused holder) or invalid/future monotonic stamp, and revalidate the fencing token and owner before every guarded rename/release/heartbeat. Lock timestamps (`heartbeat`, `heartbeat_uptime`, `beats`, `started_epoch`, `starttime`) are bounded by `MAX_SAFE_INTEGER`; far-future wall-clock or monotonic stamps beyond the bounded skew cannot block stale takeover, with explicit far-future heartbeat/heartbeat_uptime, wall-clock-jump, invalid-monotonic, live-guard, and stale-reclaim tests. Pre-existing checkpoint key files whose owner/mode metadata cannot be verified now fail closed instead of being trusted when `path.lstat` omits metadata; `checkpoint_key_file_info_valid` rejects unavailable, partial, foreign, or weak metadata while process-created keys remain usable through a bounded in-process cache and explicit environment keys. `split_whitespace_bounded` now validates finite positive integer caps, clamps caps to the shared token/line limits, and rejects oversized input instead of silently truncating, with direct malformed-cap and oversize tests.

Review follow-up (app-fix-201): path byte validation now rejects display-unsafe
Unicode format/bidi controls and noncharacters through the shared
`display_codepoint_safe` table, and path error labels are sanitized before
rendering. `read_text_limited_with` clamps caller byte limits to
`MAX_CHECKPOINT_BYTES` through `read_byte_limit_clamped`, so a huge finite
limit cannot force oversized reads. CPU, memory, and process aggregate math
uses saturating addition/multiplication and delta-based idle accounting to
avoid safe-integer overflow/precision loss, with adversarial maximum-counter
regressions added to the mirrored resilience suite. The CSPRNG test pins the
kernel UUID node and checks independent 64-hex outputs from
`secure_random_hex`.
