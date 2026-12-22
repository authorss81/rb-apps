# btop-rb ledger

## [BLOCKED_BY_CORE] Raw terminal input / key events
- Impact: interactive controls are line-oriented (`input()` + Enter); no raw single-keypress mode, key-up events, or non-blocking poll.
- Workaround: command-per-line navigation; blank line/EOF quits.

## [BLOCKED_BY_CORE] Terminal size detection
- Impact: cannot auto-fit panels to the current terminal.
- Workaround: `--width`/`--page-size` CLI options with safe clamping.

## [BLOCKED_BY_CORE] Portable process/resource metrics API
- Impact: metrics are collected by parsing Linux `/proc` directly.
- Workaround: `/proc` parsers with defensive degraded-mode handling and `--proc-root` for fixtures/mounted proc trees.

## [BLOCKED_BY_CORE] Filesystem durability, metadata, and bounded-read primitives
- Impact: no `fsync`/directory-sync API; `path.lstat` in Redblue 0.17 exposes only `kind`/`size`/`is_symlink` (the code captures inode/dev/uid/gid/mode/mtime when a future runtime exposes them, but they are unavailable today); there is no `O_NOFOLLOW`/open-at-fd read or append, no chunked/bounded-read API, no descriptor identity/stat call, and `files.rename` has no rename-no-replace variant. `path.lstat` + `files.create_exclusive` let btop-rb reject symlinked/non-directory parent components, final symlinks and dangling symlinks, FIFOs/devices/directories, pre-check size before reading, post-read re-check kind/symlink/size, mandatory matching non-empty SHA-256 content-digest binding to the consumed text for ordinary file reads, and optional inode/dev/uid/gid/mode/mtime consistency only when both sides expose the same metadata field, and prevent temp-name/lock symlink clobbering, but a hostile writer can still swap a path between `lstat` and `files.read`/`files.append`/`files.delete` or replace a renamed target; because the digest is a hash-of-path re-read rather than descriptor identity, a transient swap between the post-read relstat/digest check and consumer open can still pass (explicit residual TOCTOU window), and while `remove_file_quiet`/`remove_file_quiet_expected` detach through an exclusive sibling and verify the expected shape/content digest before deleting (preserving mismatches), a path-level swap before the detach rename remains possible. Both `read_text_status_limited` and `path_stat_status` still call whole-file `files.read` after an `lstat` size check (with post-read cap/digest verification), so a file that grows after the pre-check can allocate before rejection, and a special file swapped into the path after preflight can still block without a non-blocking no-follow fd read. Atomic rename+checksum verifies staged content and reduces process-crash windows but cannot guarantee power-loss writeback, close the lstat/read TOCTOU window, or replace `files.rename` with a no-replace primitive. This is a formal release blocker (BTOP-010).
- Workaround: shared `read_text_status_limited` reader with symlinked/non-directory parent-component `path.lstat` walk that fails closed on every lstat error except explicit ENOENT, final-component symlink/non-regular rejection, leaf-refusal fail-closed on unknown lstat errors, `path.lstat` regular-file/size pre-check and post-read kind/symlink/size shape comparison, mandatory matching non-empty digest binding to the consumed text for ordinary (non-volatile) state/proc reads, and optional inode/dev/uid/gid/mode/mtime consistency only when both sides expose the same field (volatile proc records remain shape-only), pre- and post-read byte caps (invalid/NaN/non-positive limits fail closed to rejection), NUL/binary and empty-file rejection, exact 11-field `/proc/stat` row validation, saturated near-`MAX_FINITE` `cpu_usage` idle sums, parser-tracked meminfo presence flags (`has_mem_total`/`has_mem_free`/`has_mem_available`) that cannot be spoofed by raw substrings, stat-bound repair preflight without `files.exists` check-then-use, `files.create_exclusive` exclusive temp siblings + staged read validation + rename, strict valid-payload managed-file checks, checksum validation, rolling `.bak`, quarantine/prune of corrupt files, bounded JSON depth/node pre-scan, full U+E0000..U+E007F tag stripping, bounded combining/zero-width truncation, shared path validation, and fullwidth CSV formula guards. No secret/environment API exists for keyed checkpoint integrity either, so checkpoints are explicitly documented and reported as untrusted input whose unkeyed checksums detect corruption only. Residual gaps are recorded as BTOP-006/BTOP-007/BTOP-010 in this app ledger. **Release is formally BLOCKED on BTOP-010 until Redblue core exposes descriptor-bound/no-follow bounded I/O (`openat`/`O_NOFOLLOW`, `read_bounded`, `fstat`, `unlink_at`); path-based mitigations cannot close the TOCTOU/symlink-swap and unbounded-growth windows.**

## [BLOCKED_BY_CORE] Advisory file locking
- Impact: no advisory `flock`, owner-checked atomic unlock, no-follow append, or rename-no-replace for lock compaction. Lock acquisition rejects symlink/dangling-symlink/non-regular lock paths via `path.lstat`, creates only through `files.create_exclusive`, and retires stale/non-regular/version-mismatched locks by exclusive temp reservation, rename, owner verification, and delete before creating a fresh exclusive lock; there is no `files.append` path. Legacy append-ordered logs are still readable for compatibility, but acquisition never appends and never overwrites a live lock by rename. The remaining gap is a hostile non-cooperating writer racing the lstat-to-create/retire path, swapping the lock path after preflight; release stays read-check-rename-verify-delete. Residual gaps are recorded as BTOP-009 in this app ledger.
- Workaround: `path.lstat` symlink/non-regular lock-path rejection, `files.create_exclusive` atomic create-only lock acquisition (no append/overwrite), legacy strict-schema (`app`, `version`, `heartbeat`, `beats`, PID/session) log compatibility with heartbeat aging, stale/dead-owner detection, host-`/proc` start-time/boot-id identity checks, untrusted custom `--proc-root` identity separation, root-aware session-checked release, and explicit age-based takeover.
- Process-exit status (`BTOP-004`) is resolved: Redblue v0.26.0 exposes `sys.exit(code)`, and `exit_code` validates `ok == yes` plus a present numeric `status == 0`, fails closed on missing/malformed fields or `nothing`, emits a bounded sanitized diagnostic, and exits with the validated nonzero status (or 1). TUI heartbeats are gated on `use_lock == yes` and confirmed lock ownership, and cleanup/check-state runs after lock acquisition/verification.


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

Slice 25-28 review hardening: content-digest consistency when present and
mandatory digest binding for ordinary state reads, volatile-proc exemption handled before metadata binding
with one-sided-flag rejection, fail-closed invalid read limits and post-read
byte cap/digest verification, fail-closed lstat error handling in
`path_parent_has_symlink` and `path_leaf_refusal`, parser-tracked meminfo
presence flags replacing raw substring checks, an importable `btop_entry`
module exercised by tests for real import-to-exit-code behavior, and adversarial
tests for invalid limits, ENOTDIR lstat failures, leaf symlinks, volatile
half-flag pairs, and spoofed meminfo lines. Release remains formally blocked on
BTOP-010 (descriptor-bound/no-follow bounded state I/O unavailable in core).

Slice 29 review hardening: `/proc/stat` row names are now validated inside
`parse_cpu_line` itself (aggregate `cpu` or `cpu<1-4 digits>` only, otherwise
the row is marked invalid), out-of-range/fractional numeric CLI options append
explicit option errors instead of only being silently clamped (while still
clamping the effective config defensively), checkpoint reads refuse final
symlink/dangling/uninspectable leaves before `files.exists`, and checkpoint
renames revalidate parent directories and the destination leaf immediately
before `files.rename`. Keyed checkpoint authentication and race-free
descriptor-relative I/O remain [BLOCKED_BY_CORE] (BTOP-006/BTOP-007/BTOP-010):
Redblue exposes no owner/mode/inode stat, keyed-secret store, or
`openat`/`O_NOFOLLOW` primitives.


Slice 30 review hardening: removed the lock append path entirely in favor of
`files.create_exclusive`-only acquisition after owner-checked retirement of
stale/non-regular locks (legacy append logs remain readable for compatibility);
converted `split_words` to bounded byte scanning; made `has_negative_number`
detect negative numeric tokens regardless of padded token length; added
grapheme-cluster width/truncation for ZWJ emoji sequences and regional-indicator
flags while preserving bounded leading combining marks; detached
`add_option_error` copies so shared option records are not alias-mutated; and
pinned `digits_to_number` padded-token rejection. Descriptor-bound no-follow
I/O remains formally [BLOCKED_BY_CORE] (BTOP-006/BTOP-007/BTOP-009/BTOP-010).

Slice 32 review hardening: added `split_words_status` so tokenizer
byte/token/length truncation is reported and every `/proc` parser
(`parse_loadavg`, `parse_uptime`, `parse_cpu_line`, `parse_meminfo`,
`collect_snapshot_from`) fails closed instead of consuming partial token
streams; enforced `CORE_MAX_PROC_BYTES` and exact 5-field rows in
`parse_loadavg`; validated history core IDs (`cpu[0-9]{1,4}`, distinct padded names
preserved, exact duplicates dropped) and
0..100 history values at update boundaries; bounded the display sanitizer's
character-to-byte conversion to chunked byte-budget reads; made
`bounded_counter_increment` fail closed to 0 on non-finite numeric input; and
made `read_text_status_limited` reject non-volatile regular files with zero or
negative size (no trustworthy pre-read bound without a chunked-read API).
Descriptor-less bounded reads remain formally [BLOCKED_BY_CORE]
(BTOP-008/BTOP-010).

Slice 33 review hardening: display sanitization/control checks now preserve
U+200D ZWJ only inside well-formed emoji pictograph clusters (lone, leading,
trailing and non-emoji ZWJ still become `?`/report controls); explicit
`MemAvailable: 0` is preserved instead of falling back to `MemFree`; the
filesystem root `/` is normalized and accepted as a proc root while
empty, control-character, backslash, and traversal roots fail closed;
argv parsing caps both argument count (512) and aggregate argument characters
(65536) before option cloning; and tests cover final-component symlink refusal
for history and lock writes. Descriptor-bound `O_NOFOLLOW`/`fstat`/`openat` I/O
remains formally [BLOCKED_BY_CORE] (BTOP-006/BTOP-007/BTOP-010).

Slice 34 review hardening: `paths_collide` now fails closed (returns collision)
when either operand is non-text or `path.resolve` fails instead of falling back
to raw-string comparison; path validation rejects paths with more than 32
components (the per-path validated-parent cache introduced here was removed as
dead/global-mutable state in slice 41, leaving uncached repeated ancestor
validation); configured proc roots now drive
volatile pseudo-file classification and PID/session identity end-to-end
(including root-aware `path_stat_status_for_root`,
`read_text_status_limited_for_root`, `is_volatile_kernel_path_for_root`,
`temp_identity_tokens_for_root`, and root-derived `current_pid` while keeping
host `/proc` identity checks strict); `read_text_status_limited` rejects all
non-finite limits including `+Infinity` and NaN; `text_chars`/`text_bytes`
helper units document and route character-slice versus byte-budget arithmetic;
`base_name("/")` empty results are guarded before quarantine/temp concatenation;
render-boundary fields (`uptime.text`, `time_text`, `proc_root`) are sanitized
and character/byte bounded unconditionally with lazy duration formatting; and
`remove_file_quiet` performs a best-effort post-delete re-lstat with tests
asserting post-delete lstat absence. Capability-report literal assertions in
slice tests were replaced with observable behavioural checks. Descriptor-bound
no-follow I/O and unlink remain formally [BLOCKED_BY_CORE]
(BTOP-006/BTOP-007/BTOP-010).

Slice 40 review hardening: `sanitize_csv_text` now neutralizes formula-leading
cells and quotes/doubles CSV delimiters itself (with `csv_escape` delegating to
it without double escaping); core control checks fail closed on non-text input
matching `BtopState`; `bounded_errors_list` always emits the overflow
marker on truncation even when every scanned entry is rejected; removed the
duplicate `path_valid` definition and dead backslash renormalization in
`path_parent_has_symlink`; `proc_identity` treats Linux dead states `X`/`x` as
not alive; `truncate_text_bytes` pre-caps characters to limit+1 before byte
materialization and bounds its binary search to that prefix; and custom
`--proc-root` trees are no longer given the volatile kernel-path exemption, so
they require size preflight and content-digest binding rather than bypassing
digest checks. Descriptor-bound/no-follow state/lock TOCTOU and whole-file
`files.read` allocation races remain formally [BLOCKED_BY_CORE]
(BTOP-006/BTOP-007/BTOP-009/BTOP-010); capability status continues to report
`race_free: no`.

Slice 41 round-2 review hardening: each top-level helper now has a single
owning module (core delegating wrappers for `utf8_sequence_length`,
`utf8_valid_at`, `is_format_control_at`, `decode_utf8_at`,
`path_has_traversal`, `path_is_safe`, and `decimal_token_exceeds_safe` removed;
core call sites use qualified `BtopState.*` with local imports); the divergent
control predicate is split into `display_has_control_chars` (emoji-ZWJ display
policy) and `BtopState.state_has_control_chars` (strict input policy) with
explicit qualification at every call site; `sorted_slot_insert` fast append now
returns a detached list; `stat_identity_matches` was removed and
`stat_identity_consistent` requires a matching non-empty content digest plus
shape equality for ordinary files, comparing optional metadata only when both
sides expose the same field, with the digest-only hash-of-path re-read and
residual TOCTOU window explicitly documented in `io_hardening_status` (no
mandatory inode/dev claim remains); UTF-8 tail cuts in
`bytes_to_text_safe_status` are marked truncated and propagated by
`split_lines_status`/`split_words_status`; dead helpers (`is_not_empty`,
`is_digits`, `is_unsafe_control_byte`, `text_is_simple_ascii`,
`clone_list_without_last`), the dead global path-validation cache, and the
`constant_time_equal` alias were removed; numeric grammar now rejects leading
`+`; and CSV handling uses one sanitizer that trims leading Unicode
whitespace/format controls before control neutralization, formula guards, and
quoting, with `csv_escape` as a thin alias. Tests added in slice 41 cover
non-mutating insertion, deterministic display-vs-strict policies, UTF-8 tail
truncation propagation, single-sanitizer behavior, removed symbols, and
digest-bound stat consistency. Descriptor-bound/no-follow state/lock TOCTOU and
whole-file `files.read` allocation races remain formally [BLOCKED_BY_CORE]
(BTOP-006/BTOP-007/BTOP-009/BTOP-010); capability status continues to report
`race_free: no` and `content_digest_bound: yes` with the explicit residual
message.

Slice 46-47 review hardening: display/width/control-scan helpers pre-cap
character and UTF-8 byte materialization before `bytes.from_text`, failing
closed on oversized inputs while keeping exact-cap ASCII behavior; one-shot
collection never sleeps for long intervals and sanitizes delay bounds;
snapshot collection records wall-clock start/end epochs, validates reading
shape/monotonicity, compares before/after content digests for custom
`/proc`-style fixture roots, cross-validates aggregate vs per-core CPU
invariants, and degrades with explicit reasons on clock regression,
generation split, or invalid counters (with pure deterministic seam
helpers); state/checkpoint/lock/temp operations enforce a shared-temp and
unsafe-parent path policy (canonical lexical checks, symlink rejection,
owner-only non-group/world-writable parent metadata policy when exposed,
rejecting `/tmp`, `/var/tmp`, `/dev/shm`, `/run/lock` and aliases) and
report the policy through `state_path_policy_status`,
`checkpoint_trust_status`, and `io_hardening_status`. Descriptor-relative
no-follow I/O, per-file generation snapshots, and a monotonic clock API
remain formally [BLOCKED_BY_CORE] (BTOP-010); residual TOCTOU and volatile
`/proc` cross-read races remain documented.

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


Slice 53 review hardening: public `/proc` parsers (`parse_meminfo`,
`parse_loadavg`, `parse_uptime`) now enforce the character and UTF-8 byte cap
through a bounded chunked helper before any full byte-list materialization;
combining musical marks (U+1D165..U+1D169, U+1D16D..U+1D172 and related
ranges) and halfwidth voiced/semi-voiced marks U+FF9E..U+FF9F are classified
zero-width before wide ranges so panel/render cell counts stay aligned; and
capability reports explicitly mark `production_ready: no`,
`release_blocked: yes`, `blocker: BTOP-010` with BTOP-010 also recorded as
`[BLOCKED_BY_CORE]` in the repository findings ledger. New adversarial tests
cover oversized/multibyte parser inputs, combining-mark render alignment,
symlink/hostile-path refusal, concurrent lock replacement preservation,
malformed UTF-8, and CSV formula payloads.

Slice 54 review hardening: `remove_file_quiet` now reserves an exclusive
sibling, atomically renames the leaf into it, verifies the detached object's
kind/size/content digest against the pre-detach stat, and only then deletes
it; mismatched or non-regular objects are preserved/restored instead of
unlinked blindly. Added behavioural adversarial tests (slice54) for character
device/symlink/directory read refusal without blocking, oversized fixture
caps, forged checkpoints with recomputed unkeyed SHA-256 checksums remaining
untrusted while hostile control/range payloads fail, stale-owner lock
retirement after concurrent replacement, and detach-verify delete cleanup.
Tests that previously asserted capability-report literals were converted to
observable behaviour checks. Descriptor-bound no-follow open/read/fstat/
renameat/unlinkat and keyed integrity remain formally [BLOCKED_BY_CORE]
(BTOP-006/BTOP-007/BTOP-008/BTOP-009/BTOP-010; BTOP-004 process-exit status was
later resolved via `sys.exit`); path-level check-then-rename remains between
preflight and rename, so release stays blocked on BTOP-010.

Slice 55 review hardening: `MAX_STATE_NODES`/`MAX_CLONE_NODES` are aligned at
850,000 (still above 4x the 200,000-sample history bound) and
`json_structure_bounded` now counts JSON values rather than punctuation and
scans 5 MB inputs in bounded chunks so hostile node floods fail cleanly
instead of tripping the interpreter loop cap. Text counters longer than the
32-digit exact window (including inputs past the 65,536-character bounded
scan) now saturate positive to `STATE_MAX_SAFE_INTEGER` and negative to `0`
instead of resetting to `1`, preserving all-zero semantics while fully scanned.
`format_decimal` expands scientific-notation values (huge and tiny magnitudes)
to fixed-point decimal text so no `e`/`E` output leaks into CSV/JSON/render
paths. Effective-UID lookup for the state path policy is now scoped to the
configured proc root and best-effort, failing closed only when parent `uid`
metadata is actually exposed without a verifiable current UID; README state
examples now use an operator-created private `$HOME/.local/state/btop-rb`
directory instead of shared temp paths. New slice55 adversarial tests cover
long-digit counter saturation, fixed-point formatting extremes and rounding,
tightened node-budget alignment and node floods, proc-root-scoped/missing-UID
policy behavior, pipeline save/read with a custom proc root, and README
path-policy consistency. Descriptor-bound no-follow I/O, owner/mode lstat
metadata, keyed checkpoint authentication, and race-free lock semantics remain
formally [BLOCKED_BY_CORE] (BTOP-006/BTOP-007/BTOP-008/BTOP-009/BTOP-010);
release stays blocked on BTOP-010 (BTOP-004 exit status is resolved via
`sys.exit`).


Slice 60 review hardening: `exit_code` now fails closed on missing/non-yes
`ok`, missing/non-numeric/nonzero `status`, and `nothing`, using Redblue's
`sys.exit(code)` for real process statuses with a bounded sanitized stderr
diagnostic (resolving BTOP-004 while keeping BTOP-006/007/008/009/010 as the
genuine `[BLOCKED_BY_CORE]` gaps). `run_tui` pulses locks only when
`use_lock` is yes and confirmed ownership (`lock_owned`) is present, and
`main_with_args` gates `--clean-temps`/`--check-state` cleanup behind lock
acquisition/verification and preserves release on all paths. `reset_history`
and `repair_history` bind destructive remove/quarantine/restore steps to
expected metadata/content digests, avoid `files.exists` check-then-use
preflights, and refuse symlink/non-regular destructive targets; orphan cleanup
uses expected-stat detach-verify removal. `sane_proc_sum` clamps negative
sums and the negative-overflow sentinel to 0 with `overflow: yes`. New
adversarial slice60 tests cover TUI `--no-lock` isolation, lock ownership
confirmation, strict real exit statuses, swapped-leaf removal refusal, repair
symlink refusal, lock-gated cleanup preserving live owners/orphans, forged
unkeyed SHA-256 checkpoints staying untrusted/unauthenticated, and negative
`sane_proc_sum` overflow. Descriptor-bound no-follow I/O, keyed checkpoint
authentication, and race-free advisory locking remain formally
`[BLOCKED_BY_CORE]` (BTOP-006/BTOP-007/BTOP-008/BTOP-009/BTOP-010).

Slice 61 review hardening: bounded counter parsing now validates suffixes
beyond the 65,536-character scan window instead of silently truncating (hidden
non-digit/control suffixes fall back, hidden non-zero digits saturate),
`split_lines_bounded` applies the UTF-8 byte cap through `truncate_text_bytes`
before materializing bytes, `csv_escape` quotes semicolon delimiters with
formula neutralization, and blocked capability reports (`io_hardening_status`,
`lock_enforcement_status`, `numeric_parsing_status`, `state_path_policy_status`,
`file_mode_enforcement_status`) return `ok: no` alongside `production_ready:
no` and `release_blocked: yes`. `file_mode_private_check` evaluates exposed
mode bits without claiming core mode support. Descriptor-bound no-follow I/O,
owner/mode lstat metadata, and unkeyed checksum trust remain formally
`[BLOCKED_BY_CORE]` (BTOP-007/BTOP-010/BTOP-011).

Slice 62 review hardening: the malformed-UTF-8 byte fallback loops in
`btop_core.bytes_to_text_safe_status` and
`BtopState.decode_bytes_safe_status`, plus `state_has_control_chars`, are
chunked below the interpreter per-loop iteration ceiling (with inline ASCII and
invalid-lead fast paths) so 1 MB/5 MB hostile inputs return bounded degraded
results. `state_parent_policy_check` fails closed (`unverifiable_parent`) when
kind/mode/uid metadata or a numeric current UID is missing/invalid, while
`state_path_policy_for_root` enforces that strict check whenever real runtime
metadata is exposed and keeps shape-only behavior with the BTOP-010 status gap
reported honestly when core lstat exposes no mode/uid. Relative paths with
separators are anchored to the absolute parent side before symlink walking
(without changing caller-visible component caps), `corruption_digest_equal`
pads/validates by real UTF-8 bytes to the 1,024-byte scan width,
`decimal_token_exceeds_safe`/`decimal_token_precision_exceeds` cap direct input
at `STATE_MAX_NUMBER_TEXT_LENGTH`, `clamp` normalizes inverted bounds, oversized
`display_text_width` fails closed with the `65537` overflow sentinel, and
`format_decimal` preserves huge finite values. Weak assertions in
`btop-rb_test.rb` now exercise the interactive frame helper and `run_once`
output/status, and slice62 adds adversarial regressions for all findings.

Slice 68 review hardening: `decimal_token_precision_exceeds` rejects empty
integer/fraction sides before any slice and replaces eager `and` slice guards
with nested checks; `utf8_sequence_length` validates numeric type, finiteness,
`0..255` byte range, and integrality before comparison; exported
`expand_scientific_decimal` pre-caps character and UTF-8 byte length at
`RENDER_MAX_WIDTH` and fails closed to `0`; checkpoint cloning chunks all
task/child/rebuild loops below the interpreter per-loop ceiling; and state-I/O
capability reports (`io_hardening_status`, `lock_enforcement_status`,
`state_path_policy_status`, `file_mode_enforcement_status`, and
`release_gate_status`) honestly report `production_ready: no`,
`release_blocked: yes`, `contract_enforced: no`, and non-empty `blockers`
(`BTOP-006/007/009/010/012`) instead of a false clean release signal. Slice 68
tests cover malformed decimal tokens, non-numeric/NaN/fractional/out-of-range
UTF-8 byte inputs, multi-megabyte scientific-expansion input, wide/deep clone
and tight budgets, and status consistency with current enforced guarantees.

Slice 69 review hardening: relative path validation anchors every relative path
lexically to the cwd string and walks every original component without calling
`path.resolve` on caller-supplied paths, closing relative symlink-parent
bypasses. JSON structure pre-scan applies the UTF-8 byte budget via bounded
`truncate_text_bytes` before `bytes.from_text`, and text line splitting applies
the same pre-materialization byte cap before encoding; both reject/truncate
astral inputs that fit characters but exceed bytes. Descriptor-bound no-follow
state I/O remains unavailable in core (BTOP-006/007/009/010/012), so release
capability reports stay honestly blocked.

Slice 73 review hardening: `release_gate_status()` now fails closed
(`ok: no`, `gate_passed: no`, `release_permitted: no`, `exit_code: 1`) whenever
the state-I/O capability matrix is release-blocked instead of normalizing the
blocked state into a passing `ok: yes` status, and the stale
"BTOP-010 closed under contract" test comments were corrected so every slice
still names BTOP-010 as an open release blocker (the sandboxed state-directory
contract is not runtime-enforced and path-level I/O remains not race-free).
`parse_uptime` now parses the uptime/idle tokens through `strict_decimal_token`
with a distinct `nothing` failure sentinel, returns an explicit `invalid: yes`
zero record for malformed/non-finite/negative/extra-token/oversized input, and
`collect_snapshot_from` degrades with an uptime error when the parsed record is
invalid; `expand_scientific_decimal_status` validates the mantissa and signed
decimal exponent strictly and returns `{ok: no, invalid: yes, value: "0",
reason: ...}` for malformed or out-of-range exponents instead of clamping them
to exponent 0, while `expand_scientific_decimal` keeps its text form (`"0"` on
invalid) and `format_decimal` consumes the status explicitly. Missing aggregate
`/proc/stat` `cpu` rows are rejected via `missing_aggregate: yes` with the
synthesized aggregate marked invalid and reported in snapshot errors instead of
masquerading as a trustworthy total. Slice 73 adds behavioural
release-gate/lock/parser regressions covering the fail-closed gate, cooperative
live-owner lock rejection, malformed uptime sentinels and degraded snapshots,
malformed scientific exponents, and missing-aggregate rejection.

Slice 74 review hardening: CSV leading-blank trimming and formula-trigger
scanning now share one explicit `is_csv_leading_blank_at` predicate covering
Unicode whitespace separators and format controls; NBSP remains trimmed as
leading CSV padding while occupying one terminal cell in
`codepoint_cell_width`/`display_text_width`. `safe_option_scalar` bounds text
option values by characters then real UTF-8 bytes (`MAX_PATH_TEXT_LENGTH`),
returning the schema fallback on overflow so `options_from_schema` and the
clone-exhaustion path cannot stringify unbounded text; the
`option_json_scalar_text` comment now matches start+count `text.slice`
semantics. `state_path_policy_for_root` fails closed with
`unverifiable_parent` when the ancestor walk hits `MAX_STATE_PATH_COMPONENTS`
with unresolved ancestors remaining instead of returning `ok`, and
`quarantine_target` validates every returned candidate (including the normal
suffix branch) through `path_valid` so oversized `.corrupt.<epoch>` names are
rejected before exclusive reservation. Lock and checkpoint read/write paths
were re-reviewed for bounds/leaf-policy gaps; existing caps and fail-closed
checks remain in place. Slice 74 adds behavioural regressions for all fixes
plus boundary/exhaustion tests for NBSP/Unicode CSV blanks, option scalar
char/byte caps, and scientific expansion width/exponent/zero-padding inputs.

Slice 76 review hardening: the production race-injection seam (hardcoded
enable token plus one-shot path replacement hooks inside state/lock I/O) was
removed entirely; boundary behavior is now exercised only through real
filesystem state at the public API. `state_text_within_byte_cap` now clamps
`+Infinity` limits to `MAX_STATE_BYTES` after NaN/negative rejection so a
direct exported call cannot bypass the byte cap. `decimal_token_exceeds_safe`
and `decimal_token_precision_exceeds` now validate the complete decimal token
shape and fail closed on exponent notation, hex, Infinity/NaN and malformed
forms before any split/scan. Slice 76 adds exploit-binding regressions for
symlink/dangling/directory read, exclusive create and lock acquisition,
exclusive-create no-overwrite semantics, owner-checked retire/release, and
finite/clamped byte-cap plus non-decimal magnitude/precision guards. Residual
descriptor-bound no-follow I/O remains [BLOCKED_BY_CORE] (BTOP-006/007/009/010)
and owner-only mode metadata remains BTOP-012.

Slice 77 review hardening: padding derived from `display_text_width` is now
explicitly clamped through `display_padding_width`. The width helper returns
`CORE_MAX_DISPLAY_SANITIZE_BYTES + 1` as an overflow sentinel for
oversized/non-UTF-8-safe input while the sanitizer truncates the same input to
65536 bytes, so an unclamped `width - display_text_width(x)` could go negative
and emit a mis-sized or overlong terminal line. `fit`, `fit_right`,
`panel_rule`, and per-core sparkline row widths all consume the clamped pad
count; the core row width is also bounded to `RENDER_MAX_WIDTH`. Slice 77 adds
behavioural regressions using oversized ASCII/multibyte input that prove the
sentinel yields zero padding, ordinary text still fills the exact requested
width, hostile panel titles cannot widen a rule/line past the requested width,
and control characters never reach rendered output. Descriptor-bound no-follow
I/O and keyed checkpoint authentication remain [BLOCKED_BY_CORE]
(BTOP-006/007/009/010) and owner-only mode metadata remains BTOP-012.
