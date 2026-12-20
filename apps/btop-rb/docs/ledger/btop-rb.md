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
- Impact: no `fsync`/directory-sync API; `path.lstat` in Redblue 0.17 exposes only `kind`/`size`/`is_symlink` (the code captures inode/dev/uid/gid/mode/mtime when a future runtime exposes them, but they are unavailable today); there is no `O_NOFOLLOW`/open-at-fd read or append, no chunked/bounded-read API, no descriptor identity/stat call, and `files.rename` has no rename-no-replace variant. `path.lstat` + `files.create_exclusive` let btop-rb reject symlinked/non-directory parent components, final symlinks and dangling symlinks, FIFOs/devices/directories, pre-check size before reading, post-read re-check kind/symlink/size, mandatory matching non-empty SHA-256 content-digest binding to the consumed text for ordinary file reads, and optional inode/dev/uid/gid/mode/mtime consistency only when both sides expose the same metadata field, and prevent temp-name/lock symlink clobbering, but a hostile writer can still swap a path between `lstat` and `files.read`/`files.append`/`files.delete` or replace a renamed target; because the digest is a hash-of-path re-read rather than descriptor identity, a transient swap between the post-read relstat/digest check and consumer open can still pass (explicit residual TOCTOU window), and `remove_file_quiet` can delete a swapped target. Both `read_text_status_limited` and `path_stat_status` still call whole-file `files.read` after an `lstat` size check (with post-read cap/digest verification), so a file that grows after the pre-check can allocate before rejection, and a special file swapped into the path after preflight can still block without a non-blocking no-follow fd read. Atomic rename+checksum verifies staged content and reduces process-crash windows but cannot guarantee power-loss writeback, close the lstat/read TOCTOU window, or replace `files.rename` with a no-replace primitive. This is a formal release blocker (BTOP-010).
- Workaround: shared `read_text_status_limited` reader with symlinked/non-directory parent-component `path.lstat` walk that fails closed on every lstat error except explicit ENOENT, final-component symlink/non-regular rejection, leaf-refusal fail-closed on unknown lstat errors, `path.lstat` regular-file/size pre-check and post-read kind/symlink/size shape comparison, mandatory matching non-empty digest binding to the consumed text for ordinary (non-volatile) state/proc reads, and optional inode/dev/uid/gid/mode/mtime consistency only when both sides expose the same field (volatile proc records remain shape-only), pre- and post-read byte caps (invalid/NaN/non-positive limits fail closed to rejection), NUL/binary and empty-file rejection, exact 11-field `/proc/stat` row validation, saturated near-`MAX_FINITE` `cpu_usage` idle sums, parser-tracked meminfo presence flags (`has_mem_total`/`has_mem_free`/`has_mem_available`) that cannot be spoofed by raw substrings, pre-`files.exists` path validation in repair, `files.create_exclusive` exclusive temp siblings + staged read validation + rename, strict valid-payload managed-file checks, checksum validation, rolling `.bak`, quarantine/prune of corrupt files, bounded JSON depth/node pre-scan, full U+E0000..U+E007F tag stripping, bounded combining/zero-width truncation, shared path validation, and fullwidth CSV formula guards. No secret/environment API exists for keyed checkpoint integrity either, so checkpoints are explicitly documented and reported as untrusted input whose unkeyed checksums detect corruption only. Residual gaps are recorded as BTOP-006/BTOP-007/BTOP-010 in this app ledger. **Release is formally BLOCKED on BTOP-010 until Redblue core exposes descriptor-bound/no-follow bounded I/O (`openat`/`O_NOFOLLOW`, `read_bounded`, `fstat`, `unlink_at`); path-based mitigations cannot close the TOCTOU/symlink-swap and unbounded-growth windows.**

## [BLOCKED_BY_CORE] Advisory file locking / process-exit status API
- Impact: no process-exit status API, advisory `flock`, owner-checked atomic unlock, no-follow append, or rename-no-replace for lock compaction. Without an exit primitive the CLI cannot return a clean non-zero status: `exit_code` uses a bounded, sanitized `to_number("btop-rb: " + message)` runtime error (no `assert` stack dump) so failed entry-point runs exit non-zero, recorded as BTOP-004 in this app ledger. Lock acquisition rejects symlink/dangling-symlink/non-regular lock paths via `path.lstat`, creates only through `files.create_exclusive`, and retires stale/non-regular/version-mismatched locks by exclusive temp reservation, rename, owner verification, and delete before creating a fresh exclusive lock; there is no `files.append` path. Legacy append-ordered logs are still readable for compatibility, but acquisition never appends and never overwrites a live lock by rename. The remaining gap is a hostile non-cooperating writer racing the lstat-to-create/retire path, swapping the lock path after preflight; release stays read-check-rename-verify-delete. Residual gaps are recorded as BTOP-009 in this app ledger.
- Workaround: `path.lstat` symlink/non-regular lock-path rejection, `files.create_exclusive` atomic create-only lock acquisition (no append/overwrite), legacy strict-schema (`app`, `version`, `heartbeat`, `beats`, PID/session) log compatibility with heartbeat aging, stale/dead-owner detection, host-`/proc` start-time/boot-id identity checks, untrusted custom `--proc-root` identity separation, root-aware session-checked release, and explicit age-based takeover.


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
