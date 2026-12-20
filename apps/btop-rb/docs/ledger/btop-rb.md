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
- Impact: no `fsync`/directory-sync API; `path.lstat` in Redblue 0.17 exposes only `kind`/`size`/`is_symlink` (the code captures inode/dev/uid/gid/mode/mtime when a future runtime exposes them, but they are unavailable today); there is no `O_NOFOLLOW`/open-at-fd read or append, no chunked/bounded-read API, no descriptor identity/stat call, and `files.rename` has no rename-no-replace variant. `path.lstat` + `files.create_exclusive` let btop-rb reject symlinked/non-directory parent components, final symlinks and dangling symlinks, FIFOs/devices/directories, pre-check size before reading, post-read re-check kind/symlink/size plus mandatory inode/dev identity checks when a runtime exposes them, optional uid/gid/mode/mtime consistency when present, and bounded SHA-256 content-digest binding for ordinary file reads, and prevent temp-name/lock symlink clobbering, but a hostile writer can still swap a path between `lstat` and `files.read`/`files.append`/`files.delete` or replace a renamed target; because the digest probe is also a separate path read, a transient swap between probe and consume can still pass, and `remove_file_quiet` can delete a swapped target. Both `read_text_status_limited` and `path_stat_status` still call whole-file `files.read` after an `lstat` size check (with post-read cap/digest verification), so a file that grows after the pre-check can allocate before rejection, and a special file swapped into the path after preflight can still block without a non-blocking no-follow fd read. Atomic rename+checksum verifies staged content and reduces process-crash windows but cannot guarantee power-loss writeback, close the lstat/read TOCTOU window, or replace `files.rename` with a no-replace primitive. This is a formal release blocker (BTOP-010).
- Workaround: shared `read_text_status_limited` reader with symlinked/non-directory parent-component `path.lstat` walk that fails closed on every lstat error except explicit ENOENT, final-component symlink/non-regular rejection, leaf-refusal fail-closed on unknown lstat errors, `path.lstat` regular-file/size pre-check and post-read kind/symlink/size plus inode/dev/uid/gid/mode/mtime identity comparison with mandatory inode/dev identity when present, optional metadata consistency, and mandatory non-empty digest binding to the consumed text for ordinary (non-volatile) state/proc reads, pre- and post-read byte caps (invalid/NaN/non-positive limits fail closed to rejection), NUL/binary and empty-file rejection, exact 11-field `/proc/stat` row validation, saturated near-`MAX_FINITE` `cpu_usage` idle sums, parser-tracked meminfo presence flags (`has_mem_total`/`has_mem_free`/`has_mem_available`) that cannot be spoofed by raw substrings, pre-`files.exists` path validation in repair, `files.create_exclusive` exclusive temp siblings + staged read validation + rename, strict valid-payload managed-file checks, checksum validation, rolling `.bak`, quarantine/prune of corrupt files, bounded JSON depth/node pre-scan, full U+E0000..U+E007F tag stripping, bounded combining/zero-width truncation, shared path validation, and fullwidth CSV formula guards. No secret/environment API exists for keyed checkpoint integrity either, so checkpoints are explicitly documented and reported as untrusted input whose unkeyed checksums detect corruption only. Residual gaps are recorded as BTOP-006/BTOP-007/BTOP-010 in this app ledger. **Release is formally BLOCKED on BTOP-010 until Redblue core exposes descriptor-bound/no-follow bounded I/O (`openat`/`O_NOFOLLOW`, `read_bounded`, `fstat`, `unlink_at`); path-based mitigations cannot close the TOCTOU/symlink-swap and unbounded-growth windows.**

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
