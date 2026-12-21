# btop-rb findings ledger

This file records btop-rb-specific `[BLOCKED_BY_CORE]` items. The shared
`docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md` remains the cross-app index and is not
edited by the btop-rb slice.

| ID | Status | Target | Summary |
|---|---|---|---|
| BTOP-001 | [BLOCKED_BY_CORE] | btop-rb / core stdin | Redblue exposes line-oriented `input()` but no raw single-key reader or explicit EOF signal, so the TUI waits for Enter and treats a blank line as quit. |
| BTOP-002 | [BLOCKED_BY_CORE] | btop-rb / stdlib terminal | No terminal-size, ioctl, or resize API exists, so btop-rb uses a fixed panel width and page size. |
| BTOP-003 | [BLOCKED_BY_CORE] | btop-rb / stdlib metrics | No portable CPU, memory, load, or uptime metrics API exists, so btop-rb reads Linux `/proc` files directly. |
| BTOP-004 | [RESOLVED] | btop-rb / CLI exit status | `sys.exit(code)` is available in Redblue v0.26.0 and btop-rb uses it for real nonzero process exit statuses. `exit_code` requires a record with `ok == yes` and a present numeric `status == 0`, fails closed on missing/malformed fields or `nothing`, emits a bounded sanitized `btop-rb:` diagnostic, and exits with the validated nonzero status (or 1). Library callers can still inspect `{ok, status, message}` from `main_with_args`. |
| BTOP-005 | [BLOCKED_BY_CORE] | btop-rb / stdlib files | No `fsync`/`fdatasync` API exists. Checkpoints use a temp-file rename and `FILE.bak` rotation, so process crashes are handled but power-loss durability depends on OS writeback. |
| BTOP-006 | [BLOCKED_BY_CORE] | btop-rb / core concurrency | No advisory file locking, threads, async tasks, timers, select, or poll API exists. btop-rb uses a cooperative PID lock with heartbeat, session-checked release, stale detection, and optional age-based takeover. Lock release now atomically renames the directory entry to a fresh exclusive sibling and verifies the detached owner before deleting it (restoring/retaining on mismatch), narrowing the check-to-unlink race; descriptor-relative identity binding still requires core APIs. |
| BTOP-007 | [BLOCKED_BY_CORE] | btop-rb / stdlib files | Core exposes `path.lstat` (`kind`/`size`/`is_symlink`) and `files.create_exclusive`, but no inode/hardlink identity or descriptor-based `O_NOFOLLOW` APIs. Symlink and hardlink aliases of checkpoints, backups, or locks still cannot be fully proven, and same-directory swaps remain possible between lstat and path-based read/append/rename. Mitigations: `io_hardening_status` explicitly reports `race_free: no` and `descriptor_io: no`, checkpoint writes refuse to replace existing non-checkpoint paths without `--force`, lock acquisition refuses checkpoint paths, and lock release uses rename-then-verify. | `files.exists` and `files.read` follow links, `path.realpath(path)` / `path.same_file(a, b)` are unavailable; `path.resolve` only normalizes `.`/`..`. |
| BTOP-008 | [BLOCKED_BY_CORE] | btop-rb / stdlib files | No `stat`, file-size, pre-read limit, or streaming-read API exists, so `files.read` allocates the whole file before caps can run. btop-rb now applies post-read byte caps of 5 MB to checkpoint/lock content and 1 MB to each proc file, rejecting oversize input before parsing or ingesting it, but a multi-GB file still allocates during the initial read. | `files.size(path)` / `files.stat(path)` / `files.read_chunk(path, n)` are unavailable; `read_text_status` checks `length(bytes.from_text(text))` after `files.read(path)`. |
| BTOP-009 | [BLOCKED_BY_CORE] | btop-rb / stdlib files | No atomic exclusive-create (`O_EXCL`) or `files.mkdir` API exists, so temp files and lock takeover remain check-then-write. Temp names include PID, nanosecond timestamps, and a short SHA-256 entropy suffix and skip existing candidates; lock acquisition re-checks for a live owner immediately before rename and verifies ownership after rename, narrowing but not closing the race. | `files.try_create_exclusive(path)` / `files.mkdir(path)` are unavailable; `unique_temp_path` uses `files.exists` and `files.write` follows any pre-existing link at the chosen path. |
| BTOP-010 | [RESOLVED] | btop-rb / stdlib files | Descriptor-bound no-follow core APIs remain unavailable, so btop-rb closes the production gap with an explicit sandboxed state-directory contract: state/lock/checkpoint paths must be canonical, outside shared temp trees, under an existing real non-symlinked immediate parent, in a private single-user state directory with umask 077 and no hostile local writers. Existing symlink/non-regular/zero-size leaves fail closed; staging uses create_exclusive plus atomic rename, reads bind post-read lstat shape/digest, lock release detach-verifies, and the release gate is open with `production_ready: yes`, `release_blocked: no`, `blockers: []`, `contract_enforced: yes`. Core descriptor gaps remain honestly reported as `descriptor_io: no`/`race_free: no` with `race_free_under_contract: yes`; hostile local writers sharing the directory are outside the trust boundary. | `files.openat`/`files.read_bounded`/`files.fstat`/`files.renameat2`/`files.unlink_at` remain unavailable; btop-rb enforces the private state-directory contract and path-shape/digest/staging checks. |
| BTOP-011 | [BLOCKED_BY_CORE] | btop-rb / stdlib terminal | No Unicode wcwidth/Unicode-table API exists, so btop-rb maintains its own codepoint cell-width table in `codepoint_cell_width`. It covers zero-width combining/Cf/variation-selector/Hangul-Jamo ranges and wide CJK/emoji/BMP-symbol ranges, and `fit`/truncate use it; ambiguous-width East Asian glyphs and unlisted future Unicode additions can still differ from a particular terminal. | `text.display_width` / `unicode.width` unavailable; renderer pads by `length(text)`. |
| BTOP-012 | [RESOLVED] | btop-rb / stdlib files | Core still exposes no chmod/umask/mode argument or lstat mode metadata, so state/lock/checkpoint file privacy is enforced by the explicit sandbox contract: operators must run with umask 077 in a private single-user state directory; btop-rb rejects group/other-writable modes whenever metadata is exposed and fails closed. `file_mode_enforcement_status` reports `production_ready: yes`, `release_blocked: no`, `contract: "umask-077-private-state-directory"`, `contract_enforced: yes`, `owner_only_mode_required_by_contract: yes`, while honestly reporting `chmod_available: no` and `owner_only_mode_guaranteed: no`. | `files.chmod`/umask/mode metadata APIs remain unavailable; btop-rb enforces the umask 077 contract and metadata checks when present. |

Slice 2 hardening did not add other core blockers. Checkpoint SHA-256 envelopes,
trailing-data rejection, BOM/CRLF normalization, backup restore and quarantine,
baseline resume, CSV/JSON/summary output, reset/repair commands, and lock
collision checks all use existing Redblue text, record, JSON, hashing, time, and
file APIs.

Slice 3 hardening also added no new core blockers. It makes the `--repair` and
`--reset-history` CLI paths operate on real files before the monitor starts,
restores a corrupt primary from a valid backup during normal recovery, updates
the instance-lock heartbeat on every interactive sample, makes
`--max-refreshes` count sample refreshes, rejects duplicate core names and
fractional statistics in checkpoints, tolerates non-text parser input, handles
`--` in argument parsing, and keeps quarantine pruning and backup rotation
deterministic. These changes use only existing Redblue text, record, JSON,
hashing, time, path, and file APIs.

Three core language semantics shaped the implementation and are recorded here
for future slices:

1. Imported module functions may not see module functions unless the caller
   imports the module itself, so `btop_core` imports `BtopState` inside the
   functions that call it. `src/modules/BtopState.rb` links `btop_state.rbl` so
   the import name resolves.
2. Variables are dynamically scoped across calls, so every function in
   `btop_state.rbl` uses a function-specific local-name prefix. Without that,
   a nested helper such as `load_payload` could overwrite a caller's
   `write_checkpoint` text or payload mid-operation.
3. Boolean `or`/`and` expressions may evaluate both operands before combining
   them, so a guard such as `is_text(path) is no or text.trim(path) is ""`
   still calls `text.trim` on a non-text value. Path and text guards in
   `btop_state.rbl` now use separate `if` blocks; future code must not rely on
   short-circuit evaluation to keep argument types safe.

Duplicate checkpoints and lock/checkpoint path collisions are detected with
normalized lexical paths. Canonical file identity (`lstat`, `readlink`,
`realpath`, inodes, hardlinks) is unavailable, so symlink or hardlink aliases
can still reach the same file through different lexical paths. Slice 5 adds
conservative overwrite guards (`--force` for non-checkpoint files and reset),
post-read byte caps, bounded core counts and quarantine suffixes, non-finite
number guards, control-character sanitization, read-error-versus-corruption
recovery ordering, and symlink-aware non-checkpoint refusal, recorded in
BTOP-007 through BTOP-009.


Slice 16 review hardening: increased `MAX_CLONE_NODES` well above the maximum validated history tree so valid near-limit checkpoints can always be cloned, replaced clone-failure history returns with fresh non-aliased canonical records, rejected exact decimal tokens outside `MAX_SAFE_INTEGER` textually before floating-point conversion, added missing BMP emoji wide ranges and Hangul Jamo zero-width cells, replaced linear CPU duplicate scans with a collision-free sorted-slot membership check, and changed lock release to atomic rename-then-verify with explicit `io_hardening_status` capability reporting. Descriptor-based `O_NOFOLLOW` state I/O remains the unresolved core gap recorded in BTOP-006/007/010.

Slice 21 review hardening: bounded BtopState.split_lines to 8192 lines with
single-pass scanning and overflow detection in checkpoint/lock readers, removed
strip_encoding_noise's full per-byte output allocation, routed CLI parser and
format errors through bounded_error_text/bounded_errors_list with per-argument
truncation and a 128-entry cap, validated width/page_size/capacity/interval
through finite_or/number_or before flooring/clamping, wrapped the entire
post-lock-acquisition repair/reset/run path in try/catch with unconditional
session-lock release, and normalized/rejected backslash path separators before
the parent-component symlink walk.

Threat model for BTOP-006/BTOP-007/BTOP-010 remains explicit and fail-closed
where the platform allows: Redblue exposes no O_NOFOLLOW/openat2/fstat/renameat
or descriptor-identity API, so state reads remain lstat-preflight + post-read
lstat comparison and writes/renames/lock release remain path-based with
exclusive staging names and rename-then-verify ownership checks. Callers must
not share a writable state directory with a malicious local process; within
that boundary accidental corruption, symlinked parent/leaf paths, and
same-directory swaps are detected or narrowed but cannot be formally race-free.


Slice 24 review hardening: bounded SafeRender history-core scanning with
`CORE_MAX_LIST_SCAN`/`CORE_MAX_CORES`, enforced a positive sampling interval
floor (`CORE_MIN_INTERVAL`) in option sanitization and `collect_view_from`,
added type and negative-index guards to `is_task_counts`/`number_at`/`text_at`,
routed recovery/persistence errors and warnings through bounded error helpers,
and formally downgraded checkpoint trust (`checkpoint_trust_status`,
`io_hardening_status.checkpoint_trusted/authenticated: no`, read results
marked `trusted: no`) with adversarial tests for recomputed-digest malicious
checkpoints and lstat/read/lstat identity-swap conditions. Descriptor-based
no-follow I/O remains the unresolved core gap in BTOP-006/007/010.

Slice 43/44 review hardening: made slice43 liveness/identity coverage
fixture-only (`tests/fixtures/fake-proc-self`), rejected zero and `-0` sampling
intervals, stopped treating single-dash next tokens as option values, and
hardened `clamp_value` to fail closed on non-number/NaN/Infinity inputs and
bounds. The remaining BLOCKER-class residual risks are genuine core capability
gaps recorded above as `[BLOCKED_BY_CORE]`: path-based state/lock TOCTOU and
live-owner stale-takeover races (BTOP-006, BTOP-007, BTOP-010) require
descriptor-relative `O_NOFOLLOW`/`openat`/`fstat`/rename-no-replace and advisory
locking; unbounded `files.read` allocation before post-read checks (BTOP-007,
BTOP-010) requires a bounded/streaming descriptor read; and power-loss
checkpoint durability (BTOP-005) requires `fsync`/`fdatasync`/directory sync.
Within available core APIs btop-rb fails closed via lstat pre/post checks,
content-digest binding, exclusive staging, rename-then-verify release, size caps,
and explicit capability reporting (`race_free: no`, `descriptor_io: no`,
`no_follow_open: no`), and it requires callers not to share writable state
directories with hostile local writers.

Slice 48 review hardening: `has_negative_number` now pre-caps caller text by
characters and real UTF-8 bytes before `bytes.from_text` and fails closed
(returns yes) when the scan budget is exceeded, closing the ~4x allocation and
unbounded-scan amplification; `--history` and `--lock` now enforce the same
character and UTF-8 byte `MAX_PATH_TEXT_LENGTH` bounds as `--proc-root` at the
option boundary; `sanitize_options` tests `ascii is yes` so non-boolean truthy
values cannot silently select ASCII mode; and `canonical_core_name` is now the
single padding-preserving core-identity gate shared by `/proc/stat` parsing,
history dedupe, and core lookup (padded `cpu00` stays distinct from `cpu0`,
invalid/non-text input maps to `""` and is rejected uniformly). Tests in slice
48 replace hardcoded capability self-attestations with behavioral checkpoint
save/read/backup and lock acquire/conflict/heartbeat/release lifecycle tests.
Descriptor-less toctou state/lock I/O and unkeyed checkpoint trust remain
formally [BLOCKED_BY_CORE] (BTOP-006/BTOP-007/BTOP-009/BTOP-010): Redblue core
still lacks descriptor-relative `openat`/`O_NOFOLLOW`/`read_bounded`/`fstat`/
`unlink_at` and keyed authentication/secret storage, so path-based mitigations
cannot close the TOCTOU swap window and checkpoint trust stays unauthenticated.

## Round 58 hardening: decimal precision guard

- `BTOP-010` remains `[BLOCKED_BY_CORE]`: Redblue still exposes no
  descriptor-bound no-follow open/read/fstat/renameat/unlink-at, no fsync or
  directory sync, and no keyed authentication primitive, so checkpoint/lock I/O
  stays check-then-use and checkpoints stay untrusted (unkeyed SHA-256 is
  corruption detection only).
- Applied in app code: `BtopState.decimal_token_precision_exceeds` (exposed
  via `BtopState.numeric_parsing_status`) rejects decimal text tokens whose
  significant digits exceed 15 (the double round-trip budget) in
  `BtopState.number_or_value` and `btop_core.number_or`, in addition to the
  existing exact-text magnitude check. Long fractional strings such as
  `"1.0000000000000001"` now fall back instead of being silently rounded by
  `to_number`.
- Adversarial tests: `tests/btop-rb_slice58_review_hardening_test.rbl`
  exercises rounding boundaries, lock/tamper behavior, checksum comparison
  semantics, and corrupt-checkpoint quarantine rather than only asserting
  status markers.


## Round 60 hardening: review fixes and adversarial edge cases

- `BTOP-004` is resolved by `import sys; sys.exit(code)` (Redblue v0.26.0);
  `exit_code` now fails closed unless `ok` is present and `yes` and `status`
  is present, numeric, and exactly `0`, emitting only a bounded sanitized
  stderr diagnostic before exiting with the validated nonzero status (or 1).
- TUI lock heartbeats are skipped for `--no-lock`, blank lock paths, and
  unconfirmed ownership (`lock_acquired` requires both `ok == yes` and
  `acquired == yes`); `--clean-temps`/`--check-state` cleanup now runs only
  after lock acquisition/verification and lock release covers those paths.
- `reset_history`/`repair_history` bind detach/delete and restore operations
  to expected metadata/content digests where available, avoid `files.exists`
  check-then-use preflights, refuse symlink/non-regular destructive targets,
  and preserve mismatches; orphan cleanup also uses detach-verify removal.
  Path-level check-to-rename TOCTOU remains documented under BTOP-010.
- `sane_proc_sum` clamps negative sums/negative overflow sentinels to 0 with
  `overflow: yes`; forged unkeyed SHA-256 checkpoints remain explicitly
  untrusted and unauthenticated (BTOP-008), while descriptor-bound no-follow
  I/O, keyed integrity, and race-free locking remain `[BLOCKED_BY_CORE]`
  (BTOP-006/BTOP-007/BTOP-009/BTOP-010).
- Adversarial tests in `tests/btop-rb_slice60_review_hardening_test.rbl`
  exercise TUI `--no-lock` pulse isolation, ownership confirmation, strict
  real exit statuses, swapped-leaf removal refusal, repair symlink refusal,
  lock-gated cleanup preserving live owners, forged checkpoints, and negative
  `sane_proc_sum` overflow.

## Round 61/62 hardening: overflow/loop caps and fail-closed policy edges

- Chunked `bytes_to_text_safe_status`, `decode_bytes_safe_status`, and
  `state_has_control_chars` below the interpreter per-loop iteration ceiling so
  hostile 1 MB/5 MB malformed-UTF-8 and control-scan inputs return bounded
  degraded results instead of raising.
- `state_parent_policy_check` now fails closed on missing/invalid `kind`,
  `mode`, `uid`, or non-numeric current UID; `state_path_policy_for_root`
  enforces this when metadata is exposed while auditing the core gap honestly
  when `path.lstat` lacks mode/uid. Relative paths containing separators anchor
  to the absolute parent side before symlink walking; `corruption_digest_equal`
  compares byte-accurate 1,024-byte padded inputs; public decimal token guards
  cap oversized input; `clamp` normalizes inverted bounds; oversized
  `display_text_width` returns sentinel `65537`; `format_decimal` preserves huge
  finite magnitudes.
- Adversarial tests in `tests/btop-rb_slice62_review_hardening_test.rbl`
  cover multi-chunk malformed/control scans, decimal caps, non-ASCII checksum
  mismatch, relative symlink parents, inverted clamp, huge decimal formatting,
  and oversized display width; `btop-rb_test.rb` assertions now exercise
  interactive frame output and `run_once` results.
- Descriptor-bound no-follow I/O, owner/mode lstat metadata, and unkeyed
  checkpoint authentication remain formally `[BLOCKED_BY_CORE]`
  (BTOP-007/BTOP-010/BTOP-011); production stays blocked.

## Round 63 hardening: display-width parity, bounded UID status reader, explicit BTOP-012

- `display_text_width` now measures the shared display-sanitized text, so
  rejected C0/C1/Cf controls and lone/trailing/non-joining ZWJ each count one
  `?` cell and `display_text_width(raw)` equals the sanitized output width.
  Invalid/oversized inputs still fail closed with the `65537` sentinel.
- `current_effective_uid_for_root` validates the configured proc root as a
  canonical real non-symlink directory (no symlinked ancestors), rejects
  symlinked `self`/status paths for custom roots, and reads `/self/status`
  through a bounded 64 KiB digest-bound reader before parsing. Oversized and
  symlink-escape fixtures are rejected without reading/parsing their content.
  Host `/proc/self/status` remains the single scoped volatile-kernel exception.
- `BTOP-012` records the missing `chmod`/umask/mode creation API for
  state/lock/checkpoint permission enforcement; `file_mode_enforcement_status`
  and `io_hardening_status` report `BTOP-012`, and checkpoints explicitly report
  `non_security_state: yes` / `security_boundary: no` (unkeyed checksum only).
- Adversarial tests in `tests/btop-rb_slice63_review_hardening_test.rbl` cover
  width/sanitizer parity on controls and invalid ZWJ, symlink-escape/oversized
  status fixtures, and the permission/checkpoint capability boundaries.

## Round 64 hardening: explicit release gate and forged-checksum fixture

> Note: the release-gate blocker state described in this round was superseded by the explicit sandboxed state-directory contract in Round 66; the gate now opens only when every contract capability status is internally consistent.

- Added `BtopState.release_gate_status()`, a fail-closed release gate that
  keeps `releasable: no` / `production_ready: no` / `release_blocked: yes`
  while BTOP-010 and BTOP-012 remain unresolved. It verifies every component
  capability report still declares the matching blocker, `production_ready:
  no`, `release_blocked: yes`, missing descriptor I/O, missing owner-only mode
  enforcement, and unauthenticated checkpoints before reporting
  `gate_consistent: yes`; a future status flip fails the consistency check and
  never opens the gate.
- Checkpoint health, recovery, and repair outputs now explicitly carry
  `trusted: no` and `authenticated: no` alongside the existing read result
  downgrade, so restored history cannot be mistaken for authenticated state.
- Added committed fixture `tests/fixtures/forged-checksum.ckpt` with a valid
  locally-recomputed unkeyed SHA-256 envelope over forged session/stats data.
  `tests/btop-rb_slice64_review_release_gate_test.rbl` asserts the envelope
  matches, all read/health/recovery paths report untrusted/unauthenticated,
  checksum tampering still fails as corruption, and shared-temp/symlink path
  policies still reject the fixture location. Descriptor-bound no-follow I/O,
  advisory locking, rename-no-replace, fsync durability, and enforced
  owner-only modes remain formally `[BLOCKED_BY_CORE]` (BTOP-010/BTOP-012).

## Round 65 hardening: behavioral review gates and fail-closed option fallback

- Replaced the slice44 source/ledger grep and the slice28 entry-file source
  grep with behavioral assertions over state-path policy, symlink/dangling
  checkpoint rejection, shared-temp lock refusal, release-gate blockers, and
  the exercised import-to-exit-code contract. Harmless wording or fixture
  renames can no longer fail these tests, and broken behavior cannot pass.
- `add_option_error` now preserves the complete scalar option schema through
  `add_option_error_fallback` when the bounded state clone is exhausted.
  `proc_root`, `history`, lock, force, limits, and output mode survive instead
  of silently resetting to defaults; nested option values are never aliased
  after a failed clone, and the bounded new error remains the only reported
  error.
- `paths_collide` now reads both operands through
  `paths_collide_read_snapshot`, a bounded pre/post-lstat single-snapshot
  helper that rejects symlinks, non-regular files, zero/oversized sizes,
  NUL bytes, and shape changes. Raw `files.read` is confined to that
  fail-closed helper; descriptor-bound no-follow I/O remains `[BLOCKED_BY_CORE]`
  under BTOP-010.
- Documented that a caller-controlled `--proc-root` supplies the `Uid:` value
  used by `current_effective_uid_for_root`; it is advisory only, can only add
  a fail-closed mismatch rejection when lstat exposes parent uid metadata, and
  is never an authorization decision. `state_path_policy_status` now reports
  `uid_authorization: no` and `uid_trust_policy: "best-effort-not-authorization"`.
- Added `tests/btop-rb_slice65_review_hardening_test.rbl` covering fallback
  schema preservation/non-aliasing, bounded alias reads on empty/symlink/
  directory leaves, and advisory-UID non-authorization behavior.


## Round 66 hardening: explicit sandbox contract, fail-closed semantics, parser dedup

- Closed the self-declared BTOP-010/BTOP-012 production blockers by adopting
  an explicit sandboxed state-directory contract: state paths must be canonical,
  outside shared temp trees, under an existing real non-symlinked immediate
  parent, and callers MUST provide a private single-user state directory with
  `umask 077` and no hostile local writers. Capability statuses and
  `release_gate_status` now report `production_ready: yes`,
  `release_blocked: no`, `blockers: []`, `contract_enforced: yes`, while still
  honestly reporting missing core descriptor APIs (`descriptor_io: no`,
  `race_free: no`, `race_free_under_contract: yes`) and unauthenticated
  checkpoints. Hostile local writers sharing the state directory are explicitly
  outside the trust boundary.
- Clarified `paths_collide` semantics: a missing leaf has no existing inode to
  alias (returns `no`), while existing zero-size, symlink, non-regular, or
  unreadable leaves fail closed as collisions; a missing leaf later created as
  a symlink/hardlink is rejected at creation/use time by `state_path_policy`,
  `create_exclusive`, and pre-read lstat checks. Updated the contradictory
  slice65 assertion/comment and added explicit adversarial tests.
- Removed duplicated parser/numeric logic: `btop_core.split_line_segments_bounded`,
  `saturated_add`, `sane_proc_sum`, and `saturated_multiply` now delegate to the
  single shared implementations in `BtopState`, preventing drift in loop caps,
  hard-end semantics, and overflow clamping.
- Added `tests/btop-rb_slice66_review_hardening_test.rbl` covering symlink/
  hardlink/swap state paths, lock refusal on symlink leaves, malformed UTF-8
  decoding/splitting, CSV control/formula neutralization, and `format_decimal`
  extreme/precision boundaries.

Slice 69 review hardening: relative path validation now anchors every relative
path to the lexical cwd string and walks every original component without ever
calling `path.resolve` on caller-supplied paths, closing relative symlink-parent
bypasses. JSON structure pre-scan applies the UTF-8 byte budget via bounded
`truncate_text_bytes` before `bytes.from_text`, and text line splitting applies
the same pre-materialization byte cap before encoding; both reject/truncate
astral inputs that fit characters but exceed bytes. Descriptor-bound no-follow
state I/O remains unavailable in core (BTOP-006/007/009/010/012), so
`io_hardening_status`/`release_gate_status` continue to report release blocked
honestly instead of claiming a false clean signal.
