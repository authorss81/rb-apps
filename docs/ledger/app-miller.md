# app-miller ledger

## [BLOCKED_BY_CORE] Pre-read file size metadata and input kind identity

Redblue v0.17 path.lstat exposes only kind/size/is_symlink, and files.size is
absent. app-miller now fails closed on every input lstat error or missing
kind/size: named inputs must be regular files with a known non-negative size
within the 16 MiB cap before files.read runs. Anonymous stdin pipes are
rejected before reading together with sockets, named FIFOs, and unverifiable
stream targets: core exposes no read deadline or cancellation, so a pipe
writer that never writes or closes would block forever even under the 16 MiB
cap (MILLER-001). Regular redirected stdin files and `/dev/null` are supported
and prechecked by size. Before and after the read the lstat
signature (kind, size, symlink state, plus any future device/inode/ctime fields
exposed by core) must match and the returned byte length must equal the
pre-read size, so a path swap that changes metadata is rejected as "input
changed during read". When core reports no dev/inode/ctime identity, a second
independent read must return identical bytes and still-valid metadata (stable
content snapshot), otherwise the read fails closed. Residual: there is still no
fd-bound no-follow open/fstat or chunked read, so a consistently-swapped
same-metadata file or growing regular file can allocate before the post-read
cap rejects it; closing that needs openat/O_NOFOLLOW + fstat + bounded chunk
reads.

## [BLOCKED_BY_CORE] Path-based TOCTOU gap and descriptor-pinned fallback

Core exposes no `openat`/dirfd-relative no-follow open, no `fstat` on an open
handle, no fd identity/dev/inode fields on `path.lstat`, no no-follow rename,
and no chunked read. Validation cannot be purely descriptor-bound under that
core. Production named paths therefore use a Linux procfs descriptor-pinned
parent fallback when `path.lstat` omits owner/mode metadata (MILLER-005):
`files.open_lines` pins each ancestor directory as a live file descriptor,
`/proc/self/fd/<dirfd>/<leaf>` addresses children relative to that pinned
inode, and reads/creates/renames/deletes are performed through the pinned
descriptor path instead of re-resolving the user path. Intermediate directory
handles are opened through their already-pinned parent and verified with
`path.lstat` + `path.same_file`; the final input leaf is checked with pre/post
lstat and post-open `path.same_file` before reading through the opened
descriptor target. Output staging creates an exclusive sibling inside the
pinned parent, verifies it, and renames it over the target inside the pinned
parent, so a parent-path swap after pinning cannot redirect create/rename.
When procfs is unavailable, production fails closed with the strict
trusted-directory diagnostic. Supplying a metadata seam keeps the strict
ancestor ownership/mode checks (no fallback bypass).

Residual core limits: final-leaf read open still follows a symlink because
core has no `O_NOFOLLOW` flag; the post-open lstat + `path.same_file` check
rejects a symlink/device/oversized swap but cannot prove fd dev/ino identity
against a pre-open metadata snapshot. Same-size in-place regular-file content
changes remain a normal write race, and unnamed stdin/growing files allocate
before post-read caps. Callers must still keep named paths in directories
untrusted same-user writers cannot modify or sandbox those writers.
`mi_input_trusted_directory_contract()` and
`mi_output_trusted_directory_contract()` report `descriptor_bound: no`,
`descriptor_pinned_parent_fallback: yes`,
`production_fallback: "procfs-dirfd-pinned-parent"`, `race_free: no`, and
`identity_bound_cleanup: yes`. Staging cleanup uses
`mi_remove_temp_file_quiet`, which only deletes a `.am-miller-tmp-*` regular
file after matching its captured metadata signature and full staged content
and rechecking immediately before unlink; wrong signature/content, signatures
over 1024 characters, files whose metadata size exceeds the 16 MiB output cap
(rejected before reading), and non-temp or marker-prefixed names are left
untouched.

## [BLOCKED_BY_CORE] Chunked file reads

`files.read` and `files.lines` materialise a whole file (or its full line
list) before the program can inspect it. app-miller keeps the processing stage
incremental: non-sorting verbs walk rows once, reuse the row list, and never
build a second table unless a verb must change shape. A genuinely bounded
memory streaming reader needs a core `files.open`/chunk iterator (or an
offset-aware `files.read`); without it the input line list is the floor.
`--stream`/`--no-stream` were removed rather than accepted as misleading no-op
flags; they now fail as unknown options.

## [BLOCKED_BY_CORE] No-follow rename/open and fsync (O_EXCL staging is available)

Redblue v0.17 exposes `path.lstat` and `files.create_exclusive` but not
`files.openat`/dirfd-relative no-follow opens, a no-follow rename, `readlink`,
`files.realpath`, or `fsync`. app-miller therefore:

- rejects absolute paths, `..` traversal segments, backslashes, drive prefixes,
  C0/C1 controls, and Unicode line/paragraph separators, bidi overrides, and
  invisible format controls (U+2028/U+2029, U+202A-U+202E, U+2066-U+2069,
  U+FEFF and related Cf characters) in output paths, and sanitizes path text
  in diagnostics;
- rejects symlinked targets and every ancestor component by walking each path
  prefix with fail-closed `path.lstat` (`is_symlink`/`kind`), including
  grandparent directories;
- stages output with `files.create_exclusive` (`O_EXCL|O_CREAT`), which never
  follows or overwrites an existing file or symlink at the chosen unique
  sibling name, retries on name collision, verifies temp content, revalidates
  parent/target symlinks immediately before rename, and removes only its own
  temp file on failure;
- refuses existing symlink, directory, and non-regular output destinations
  before staging; a final-component symlink is rejected rather than followed,
  and the final rename replaces only an absent or regular-file destination.

Residual: the core API still lacks `openat`/dirfd-relative no-follow open and
rename and `fsync`, so a same-user attacker with destination-directory write
access can still swap a parent directory between validation and
`files.rename` and redirect the final rename. Callers should still sandbox
untrusted writers and select trusted output directories.

## [BLOCKED_BY_CORE] No directory-creation API for test fixtures

`files.mkdir` / `files.mkdir_all` are not exposed by core, so the test suite
cannot create `tests/fixtures/tmp` at runtime. The directory is committed with a
`.keep` marker and tests write only unique files beneath it, cleaning each
fixture up in `finally`. Production code likewise requires output parent
directories to exist and reports a bounded write failure instead of creating
them.

## Design notes

- Sorting is the only buffering verb; it uses a stable bottom-up merge sort and
  reports the record number when `--numeric` meets a non-numeric value.
- CSV rows are list-aligned with a separate header list so duplicate headers do
  not collapse. JSON output disambiguates duplicates as `name_2`, `name_3`.
- Ragged rows use `--ragged=error` by default and report both the data record
  number and the physical source line.
- CSV/TSV export neutralizes spreadsheet formula prefixes (`=`, `+`, `-`, `@`,
  tab, CR, LF) on text cells by default; `--no-csv-escape`/`--raw-csv` is an
  explicit opt-out for trusted pipelines. Numeric cells are never prefixed.
- `put` conditions (`if`, `and`, `or`, unary `!`) require booleans, finite
  numbers or finite numeric text; non-numeric text and non-finite values fail
  with a diagnostic instead of being treated as truthy. Malformed numeric
  literals like `1.2.3`, `1e2.3` and `123abc` are rejected by the tokenizer.
  Numeric field references `$1`, `${1}` and `${a b}` resolve
  deterministically, and non-finite numeric cells fail closed in expressions.
- `put` comparisons use an explicit numeric domain for numbers, booleans and
  finite numeric text; mixed text/number ordering fails with an actionable
  diagnostic, and unrelated types compare unequal. String comparisons and
  equality charge materialised and compared UTF-8 bytes against the evaluator
  work budget, including failed comparison operations.
- Duplicate CSV headers survive projections and JSON output keeps keys globally
  collision-free (`x`, `x`, `x_2` becomes `x`, `x_2`, `x_2_2`; `x`, `x_2`, `x`
  becomes `x`, `x_2`, `x_3`).
- Input/output byte caps, 100,000 cell/record/JSON value caps, JSON depth,
  lexical JSON number syntax, exact-number and safe-integer validation fail
  closed before unbounded buffering, and diagnostics are
  control-character-escaped and truncated. CSV inputs with more than 262,144
  quote marks or more than 262,144 physical line breaks are rejected before
  CR normalization or text.split line amplification; the record precheck
  scanner tracks field-start quote state exactly like mi_collect_rows and
  rejects malformed bare quotes/trailing quote text instead of hiding newlines.
  `sort` caps buffered input
  at 100,000 records / 100,000 cells (aligned with the parser table caps) and
  caps comparison work at 2,000,000 key comparisons with a separate 16 MiB
  compared-byte cap; each comparison also costs 4 work units against an
  aggregate sort work budget (128 MiB) with per-record (1 MiB) and aggregate
  (64 MiB) key-scan budgets; `put`
  enforces table-wide value, byte, and evaluator-step budgets. Delimiter
  validation rejects ASCII letters and digits in addition to quotes, controls,
  separators and format characters, preventing ambiguous splits such as
  `-d 1`. All field, record, table, and output limits
  compare UTF-8 byte lengths rather than character counts. Known unbounded
  input devices, directories, and detectable symlink inputs are rejected
  before reading; input lstat failures and unknown sizes fail closed, and
  pre/post lstat metadata signatures reject swaps that change size/kind,
  while `files.read` still materialises a path before post-read caps until
  core exposes no-follow fd opens and chunked reads.
- **MILLER-003** `[BLOCKED_BY_CORE]`: no `chmod`, `umask`, or mode
  argument on `files.create_exclusive`/`files.write` is available, and
  `path.lstat` exposes no `mode` field, so atomic output staging files
  inherit the process umask and their permissions cannot be verified.
  `mi_check_output_mode_private` and `mi_output_mode_policy` now fail closed
  on unavailable, invalid, non-finite, fractional, negative, or unsafe mode
  metadata; only a verified private mode (numeric `mode` with no group/other
  access bits) may pass. A refusal removes the staging file without replacing
  the target and surfaces `mode_verified: no` with a "cannot verify output
  permissions" message on write/command results. On this platform
  `path.lstat` omits `mode`, so normal atomic named outputs are refused by
  design until core exposes mode metadata or a chmod/umask/mode API.
- Stdin reads apply `mi_precheck_stream_input_size` against `/dev/stdin`
  before reading: redirected regular files over the 16 MiB cap are rejected
  before allocation, while anonymous pipes (no read deadline; MILLER-001),
  sockets, named FIFOs, and other non-regular targets fail closed. UTF-8 byte caps are
  measured in bounded character chunks so multibyte input/output cannot
  amplify memory before rejection; diagnostic sanitization clamps `max` to
  `MI_MAX_ERROR_CHARS` and size-gates collections before `to_text`; comparison
  checks length before encoding. The legacy `am_compare_decorated_rows`
  wrapper fails closed through a runtime assert on comparator errors or
  budget exhaustion instead of silently returning `0`.

## Review hardening (app-fix-190 follow-up)

- Exponent text is validated by a bounded digit scan
  (`mi_exponent_digits_within_range` / `mi_number_exponent_problem`) instead
  of `to_number` on arbitrary text: `mi_parse_number_text`,
  `mi_decimal_canonical_is_integral`, `mi_decimal_canonical_abs_digits` and
  `me_decimal_from_value` all reject exponents above `MI_MAX_DECIMAL_EXPONENT`
  without numeric conversion, so `1e10001`-style input fails before overflow
  behavior can be observed.
- `mi_infer_value`'s fast signed-integer path enforces `MI_MAX_SAFE_INTEGER`
  explicitly in addition to the 15-significant-digit cutoff as defense in
  depth. Boundary tokens (`1e9999`, `1e10000`, `1e309`, `2^53`, `2^53+1`,
  `NaN`, `0x10`, `1_000`, `.5`, `5.`, `-0`, `-`) stay text or parse exactly as
  documented and are covered by tests.
- Concatenation (`+` text branch, `.` and `concat()`) routes through
  `me_concat_projected_bytes`, which proves the joined byte count fits
  `ME_MAX_VALUE_BYTES` before allocation. Tests reject oversized intermediate
  chains (`600 KiB . 600 KiB`, `400 KiB . 400 KiB . 400 KiB`, `concat`) and
  accept an under-limit join.
- Added deterministic coverage for lone-CR inputs, unterminated quoted fields
  at EOF/line/escape boundaries, NUL guards in CSV/JSON/JSONL, 4-byte emoji
  and combining marks in headers/cells, `U+FFFD` handling, invalid UTF-8 file
  input (`tests/fixtures/invalid_utf8.csv`), non-ASCII single-character
  delimiters vs. combining clusters/format controls, `{}` empty JSON object
  rows, duplicate JSON keys, nesting-depth rejection, and `if()` truthiness
  parity between `me_truthy_checked` and the legacy `me_truthy` wrapper for
  empty text, numeric text, `NaN` text, lists, records, booleans and `-0`.
  Ignore-case sort is documented/tested as ASCII-only folding with bytewise
  comparison and stable input-order tie-breaking; `upper`/`lower` remain
  Unicode length-changing and are verified not to be used by sort.
- Stdin descriptor aliases (`""`, `/dev/stdin`, `/proc/self/fd/0`,
  `/dev/fd/0`, and the resolved `mi_stdin_path()`) are normalized through
  `mi_is_stdin_descriptor_alias` for both `mi_precheck_stream_input_size` and
  `mi_read_input_text`, so explicit `/dev/fd/0` or `/proc/self/fd/0` cannot
  fall into the named-path symlink branch. Tests inject a controlled regular
  file through `mi_precheck_stream_input_size_with_target`,
  `mi_read_input_text_with_stdin`, and `am_run_command_with_stdin` instead of
  depending on ambient process stdin.
- Exported `am_record_has_string` and `am_record_has_bool` return `no` for
  non-record records or non-text keys instead of raising from `keys()`.
  Symlink-parent output refusal uses the committed
  `tests/fixtures/symlink_outdir` fixture and asserts the fixture is a symlink
  before proving the write is refused.
- `mi_validate_render` now uses `mi_encoded_field_bytes`,
  `mi_encoded_row_bytes` and `mi_json_object_bytes` to compute the exact
  rendered UTF-8 size without joining escaped rows, so adversarial cells
  cannot force a doubled 16 MiB buffer during validation. Redundant giant
  boundary cases were consolidated while keeping exact CSV/JSON cap, ragged,
  record-count and escaping coverage; the full suite completes inside the
  nightly sweep's 180-second per-app budget.
- `am_apply_put` no longer returns the caller's record from its empty-input
  fast path: even with zero rows and zero headers it builds an independent
  table, so a later chain stage cannot append headers or rows into the source
  table through aliasing. Chained `put` stages therefore keep computed fields
  and their values visible to subsequent stages and to the final writer.
- Nightly sweep regression (`tests/app-miller_test.rbl`: `put adds computed
  fields updates existing fields and chains`): `"n" . string(total)` now keeps
  the literal prefix (`n5`, `n9`) instead of collapsing it to the numeric
  suffix (`55`, `99`). The dot operator checks that concatenation produced
  text, and a dedicated chained-stage test proves later `put` calls can consume
  the computed label (`n5,N5-10`).
- `mi_sanitize_headers_unique` disambiguates only sanitization-induced header
  collisions in CSV/TSV output (`a\u202Eb` and `a\u2066b` become `a?b` and
  `a?b_2`) while preserving genuine duplicate headers verbatim; repeated raw
  headers keep the same assigned spelling, and literal suffix names are
  skipped so the rendered CSV/TSV headers match the JSON key disambiguation.

- Explicit provenance flags (`input_set`, `fields_set`, `exclude_set`,
  `expression_set`) distinguish unset defaults from explicitly supplied empty
  tokens. CLI literals after `--`, `--input=`, empty positional inputs, empty
  field/exclude/expression specs, empty type annotations, and extra empty
  positionals are rejected with actionable diagnostics instead of falling back
  to stdin or being skipped; non-empty manually built programmatic verb records
  retain a compatibility fallback while explicit empties fail validation.
- Exported parser helpers fail closed on empty or oversized input:
  `am_split_spec` enforces `AM_MAX_SPEC_PARTS` (16,384 exactly allowed,
  16,385 rejected) and `AM_MAX_FIELD_SPEC_BYTES` (262,144 UTF-8 bytes),
  `am_unescape_token` enforces `AM_MAX_SPEC_TOKEN_BYTES` (262,144 UTF-8
  bytes), and `am_type_pair` enforces `AM_MAX_TYPE_SPEC_BYTES` (65,536 UTF-8
  bytes). Multibyte inputs are rejected by byte length before parsing growth.
- Validation-to-open races are covered deterministically through
  `mi_read_input_text_with_reader` and the production
  `mi_read_input_text_pinned_with_hook` seam: symlink swaps, different-size
  leaf replacements, same-size content swaps, growing content, and deletion
  between validation and read all fail closed with metadata/content
  revalidation diagnostics. Remaining core descriptor limitations and the
  procfs fallback are documented as MILLER-001/002/005/006.
- Procfs synthetic stream targets (`pipe:`, `socket:`, `anon_inode:`) are
  classified and returned unchanged by `mi_resolve_stream_target_with_ops`
  before relative-path joining; injected resolver tests cover each prefix.
- Diagnostic record-key and collection text sizing accepts only text keys and
  measures UTF-8 bytes with `mi_utf8_byte_length_bounded`, reserving worst-case
  JSON/control escape expansion (6 output bytes per input byte plus the quote
  envelope) before any `to_text` coercion; non-text, malformed, or oversized
  keys/values fail closed under the diagnostic budget. Permission/security
  tests use injected mode/umask-status fixtures and exact output/error
  assertions instead of host-umask branching or substring checks.
- Output-permission tests exercise the real staging writer through explicit
  mode/umask seams (`mi_output_mode_policy_with_umask`,
  `mi_write_file_atomic_with_policy`), proving refusal leaves no staging or
  target change and allowed private modes write successfully without
  host-umask-dependent branching.
- Raw-text regex and substring operations are wrapped in checked fail-closed
  helpers (`mi_regex_is_match_checked`, `mi_regex_match_checked`,
  `mi_text_contains_checked`, `mi_text_count_checked`,
  `mi_printable_ascii_counts_checked`). Table validation, serialized/encoded
  and JSON byte estimators, field formula checks, sort byte length, sniffing,
  BOM/CR stripping, and NUL detection now return typed errors or fail closed
  on malformed UTF-8 instead of raising uncaught runtime errors.
- `mi_read_stream_lines` now validates every direct path through
  `mi_precheck_stream_input_size` / `mi_stream_input_metadata_precheck` before
  `files.open_lines`: `/dev/zero`, FIFOs/other non-regular kinds, symlinks,
  missing paths, and oversized no-newline files fail closed without blocking,
  and a pre/post metadata signature rejects files changed during line reading.
  Tests cover direct calls for `/dev/zero`, FIFO-kind metadata classification,
  and a greater-than-16-MiB single-line file.
- Both `mi_read_stream_lines` and `mi_read_stream_lines_from_list` enforce
  `MI_MAX_PHYSICAL_LINES` (262,144) while streaming, rejecting newline or
  empty-line floods before appending another list entry, even when total bytes
  stay well below 16 MiB. Limit-injection seams
  (`mi_read_stream_lines_with_line_limit` /
  `mi_read_stream_lines_from_list_with_line_limit`) keep the production
  default unchanged while deterministically testing the exact boundary and
  above-cap newline/empty-line file floods through the production reader.
- Atomic temporary cleanup is identity- and content-bound via
  `mi_remove_temp_file_quiet(path, signature, content)`; the writer records
  the exclusive-create metadata signature and refuses to unlink replaced
  entries, wrong content, symlink ancestors, oversized signatures or metadata
  sizes, or non-`.am-miller-tmp-*`/marker-prefixed names. Named output
  destinations are preflighted through `mi_validate_output_destination` (also
  used by the injected writer seam) and existing non-regular targets are
  rejected by `mi_output_target_metadata_problem` before staging.
  Expression evaluation charges field-value and truthiness work, enforces
  final text size bounds, and rejects fractional budgets.
  `mi_output_trusted_directory_contract()` and
  `mi_io_security_capabilities()` surface the explicit trusted-directory
  contract and honestly report that descriptor-bound race closure remains
  `[BLOCKED_BY_CORE]`.
- Expression header/field-name matching validates bounded UTF-8 before any raw
  `length`, slice, or comparison: `me_header_matches_name`,
  `me_field_index`, and `me_field_reference_is_safe` fail closed
  (`no` / `-1`) on malformed, non-text, or oversized names instead of leaking
  raw runtime errors.
- Verb-graph validation checks each `after` field's list type, per-verb stage
  cap (`AM_MAX_VERBS`), and remaining total graph node budget
  (`AM_MAX_VERB_GRAPH_NODES`) before pushing children onto the traversal stack,
  so oversized or shared-branching `after` graphs fail closed without
  materializing a large stack or recursing exponentially.
- Adversarial tests cover malformed/non-text/oversized UTF-8 header and
  field-name handling, oversized/shared-branching `after` graphs, and runtime
  enforcement of the path-safety policy (symlink targets/parents, directory
  outputs, traversal/absolute/control/non-text paths, and non-regular inputs).
  Runtime directory-trust enforcement remains `[BLOCKED_BY_CORE]` as MILLER-005
  in this ledger because `path.lstat` lacks owner/mode metadata and core has
  no descriptor-relative I/O.

## Review follow-up: pre-create permission gate, full candidate cleanup, output runtime trusted-directory gate

- Atomic output permissions are now preflighted before any staging file is
  created (`mi_write_file_atomic_with_policy` calls
  `mi_output_mode_policy_with_umask` before staging). A permissive or
  unverifiable umask/mode refuses before `files.create_exclusive`, so no
  `0644` payload-bearing temporary file is briefly exposed and no cleanup is
  needed for that refusal path. Core still has no mode argument/chmod
  (MILLER-003), so preflight proves the inherited mode will be private and the
  post-create lstat/content checks remain defense in depth.
- Candidate staging is centralized in `mi_stage_atomic_candidate`. Signature
  capture failure, invalid signature records, and exceptions thrown after the
  exclusive create all invoke `mi_discard_temp_candidate_quiet` on the just
  created candidate, eliminating the permanent payload leak from the previous
  false branch while still refusing symlink/special paths.
- The trusted-directory contract is no longer documentation-only:
  `mi_trusted_directory_problem` walks every output ancestor (including `.`)
  fail-closed and `mi_trusted_directory_metadata_problem` rejects symlinks,
  non-directories, invalid/unavailable owner-mode metadata, foreign owners
  (other than root), and group/world-writable directories. Because core
  `path.lstat` exposes only kind/size/is_symlink and lacks dirfd-relative
  no-follow open/rename/unlink (MILLER-005 `[BLOCKED_BY_CORE]`), production
  named-output writes now fail closed at runtime with a "cannot verify trusted
  directory" diagnostic before creating a staging file, instead of relying on
  the caller to honor a documented contract. Capability helpers report
  `output_trusted_directory_contract_enforced: yes` /
  `named_path_outputs_gated_runtime: yes` and `ancestor_metadata_available: no`;
  named-input trust checks are now also enforced fail-closed in production (see
  latest follow-up), and general flags report `runtime_trusted_directory_check:
  yes`, `named_path_writes_gated_runtime: yes`,
  `input_trusted_directory_contract_enforced: yes`, and
  `production_use_gated: yes`. Tests cover pre-create refusals,
  signature/throw cleanup, pure metadata ownership/mode policy, and runtime
  path refusal.

## Review follow-up: deep ancestor cap, unified symlink probes, identity pairing, decoder bounds, real writer seam

- `mi_trusted_directory_problem` now rejects paths with more than 256
  components before walking and fails closed if the 256-level ancestor walk is
  exhausted before reaching `"."` or `"/"`; it no longer validates only a
  truncated prefix of deep relative paths.
- `mi_path_appears_symlink` adds an independent `path.readlink` probe so final
  component symlinks are still detected on platforms where `lstat` follows
  links. Both `mi_precheck_input_size` and `mi_precheck_stream_input_size` now
  combine `mi_path_has_symlink_component` with `mi_path_appears_symlink`, and
  testable stat seams prove the symlink fixtures are rejected even when forced
  metadata reports a regular file.
- `mi_input_metadata_signature` sets `identity_verified=yes` only with a
  coherent validated `(dev|device)` AND `(inode|ino)` pair, or validated
  `ctime_seconds` + `ctime_nanoseconds` pair. Single fields, conflicting
  aliases, invalid types/ranges, and low-resolution partial metadata return
  `identity_verified=no`.
- `me_decode_string_bounded` now validates `len` as a finite non-negative
  integer within the expression cap, bounds input UTF-8 bytes before scanning,
  verifies `len` against actual text length, and bounds decode work/parts.
- `mi_write_file_atomic_with_seams` / `mi_trusted_directory_problem_with_meta`
  expose pure metadata seams so tests execute the real staging, permission
  verification, content/signature rechecks, and atomic rename path with
  synthetic trusted-directory metadata, plus refusal branches and cleanup.

## Review follow-up: descriptor-gap hardening, safe metadata validation, adversarial swaps

- Named-input prechecks (`mi_precheck_input_size_with_stat_and_trust` and
  `mi_precheck_stream_input_size_with_stat_and_trust`) now enforce the same
  trusted-directory metadata policy as outputs whenever metadata is available
  or supplied, including missing owner/mode, foreign owner, group/world
  writable ancestors, symlinks, and excessive depth. Core `path.lstat` omits
  uid/gid/mode on this runtime, so production named inputs now fail closed
  under the documented trusted-directory contract instead of remaining
  advisory (MILLER-005). Named outputs already fail closed at runtime when
  owner/mode metadata is unavailable, and now also reject a symlink target or
  temp entry swapped in after staging before the pre-rename revalidation.
- All metadata kind/signature conversions validate bounded UTF-8 text or
  finite integers before any `to_text`/policy comparison.
  `mi_trusted_directory_metadata_problem`, `mi_trusted_directory_problem_with_meta`,
  `mi_input_metadata_signature_with_stat`, `mi_output_target_metadata_problem`,
  `mi_stream_input_metadata_precheck`, and `mi_input_kind_problem` reject
  hostile non-text/collection/oversized kind and signature fields without
  coercion; `mi_record_field` rejects non-records, non-text or oversized field
  names, and hostile field lookups safely.
- Deterministic adversarial seams (`mi_read_input_text_with_reader_and_trust`,
  `mi_precheck_*_with_stat_and_trust`, and
  `mi_write_file_atomic_with_seams_and_hook`) exercise real post-precheck
  swaps without wall-clock races: input path swapped to a committed symlink
  during read, output target swapped to a symlink before rename, and trusted
  ancestor metadata becoming group/world-writable between staging and final
  revalidation; all fail closed and remove only the staged temp file.
- Core descriptor-bound no-follow open/fstat/rename/unlink and ancestor
  owner/mode metadata remain `[BLOCKED_BY_CORE]` (MILLER-001/002/005). app-miller
  does not claim race freedom against a same-user writer with write access to
  a path component; callers must place named paths in trusted directories.

## Review follow-up: fail-closed input capability and bounded argument/header scans

- The named-input trusted-directory contract now reports `enforced: yes`,
  `production_use_gated: yes`, `runtime_trusted_directory_check: yes`, and
  `advisory: no` (with explicit MILLER-005 `BLOCKED_BY_CORE` wording) because
  production `path.lstat` supplies no owner/mode metadata, so unconditional
  checks fail closed instead of downgrading. Capability helpers report
  `input_trusted_directory_contract_enforced: yes`,
  `output_trusted_directory_contract_enforced: yes`,
  `named_path_outputs_gated_runtime: yes`, `named_path_writes_gated_runtime:
  yes`, `runtime_trusted_directory_check: yes`, and `production_use_gated: yes`.
- CLI argument parsing validates each argument as bounded UTF-8 text before
  option splitting or scanning; exported option/format helpers guard raw
  `length`/`starts_with`/`lowercase`/`ends_with` with bounded byte checks.
- Header/name matching and field-map construction measure UTF-8 bytes with
  `mi_utf8_byte_length_bounded` before comparing length or inserting map keys,
  and `me_decimal_operand_error` uses the same bounded byte measurement instead
  of raw character length.
- Regression tests cover oversized/multibyte arguments, option-like/format
  helpers, header matching and field resolution maps, decimal operand errors,
  and the revised capability/contract flags.

## Review follow-up: named-input fail-closed gate, path validation, overflow and scan bounds

- **Named-input trust boundary closed fail-closed.** `mi_precheck_input_size_with_stat_and_trust`
  and `mi_precheck_stream_input_size_with_stat_and_trust` now run the
  trusted-directory ancestor walk unconditionally (including redirected stdin
  regular files); passing no metadata seam uses production `path.lstat` and
  refuses with a "cannot verify trusted directory" / `BLOCKED_BY_CORE MILLER-005`
  diagnostic when uid/mode metadata is unavailable. Production CLI entry
  points (`run_command`/`main`) never inject a test seam, so named inputs fail
  closed on this runtime. Deterministic trust-aware test wrappers
  (`am_test_run_command`, `am_test_run_command_with_writer`,
  `am_test_run_command_with_stdin`, `am_run_command_with_writer`,
  `am_run_command_with_stdin`) and `miller_io` `*_and_trust` readers route
  existing behavior tests through synthetic trusted-directory metadata without
  weakening the production path. New tests cover production refusal,
  adversarial symlink swap during read, ancestor metadata turning into a
  symlink mid-walk, and untampered seam success.
- **Arithmetic overflow tests now exercise evaluator-level rejection.**
  Parser-rejected `1e308`/`1e300` expressions were replaced with
  parser-accepted operands (`9007199254740991 + 1`, `1e15 * 1e15`,
  `9007199254740991 * 2`, `0 - 9007199254740991 - 1`) asserting `ok is no`
  with empty output; unary overflow is exercised through parsed `x = -a` with
  an injected out-of-range operand, while `-(-9007199254740991)` and
  `abs(-9007199254740991)` are verified as valid exact max-safe boundaries.
- **Per-character scans are bounded.** `me_field_reference_is_safe` now caps
  UTF-8 bytes and loop steps at `ME_MAX_EXPR_LENGTH` (4096), and the exported
  spec parsers (`am_split_spec`, `am_unescape_token`, `am_type_pair`) enforce
  an explicit `AM_MAX_SPEC_SCAN_STEPS` (262,144) step ceiling in addition to
  their byte caps.
- **Input path validation is independent and cross-platform.**
  `mi_path_validate_input` now directly rejects `..` traversal, backslashes
  and mixed separators, UNC/double-slash paths, drive prefixes/ADS colons,
  percent-encoded traversal/control sequences, and NUL/control/format text;
  `am_validate_named_input_path` delegates to this single boundary (the
  duplicated POSIX-only loop was removed). Direct tests cover `..\\`,
  mixed-separator traversal, drive/UNC forms, encoded sequences, and controls.
- **Test hygiene.** Temporary `tests/fixtures/tmp/am_run_*` artifacts were
  removed and every test fixture write is cleaned up in `finally`; full
  `rb test` passes 317 tests leaving only the committed `.keep`.

## Review follow-up: bounded resolver/trusted-dir seams and direct record lookup

- `mi_resolve_stream_target_with_ops` now bounds the initial path and every
  injected `realpath`/`readlink` result as valid UTF-8 within
  `MI_MAX_PATH_CHARS` before `starts_with`, joins, or return, and bounds the
  joined relative target too; oversized seam outputs fail closed to `""`.
- `mi_trusted_directory_problem_with_meta` now enforces the path byte/UTF-8 cap
  before `text.split`, guards the split in try/catch, and retains the
  256-component walk guard.
- `am_record_has_string`, `am_record_has_bool`, `am_record_has_field`,
  `mi_record_field`, `mi_number_field_or_zero`, `mi_record_has_field`, and
  decorated-row structure checks use direct `collections.field` lookups wrapped
  in try/catch instead of scanning `keys(record)`, so hostile huge records do
  not force key-list materialization for single-field access.
- Remaining option/verb validation still needs a key count to reject unknown
  fields and enforce `AM_MAX_OPTION_KEYS`/`AM_MAX_VERB_KEYS`. Core exposes only
  whole-record `keys()`/`values()` with no bounded key-count or cursor API
  (`[BLOCKED_BY_CORE]` MILLER-006); a programmatic record with millions of
  fields must still materialize its key list once before the cap rejects it.

## Round 2 review follow-up: production fallback, bounded seams, and MILLER-006

- Production named inputs and outputs no longer rely solely on injected test
  metadata: when `path.lstat` omits uid/mode, a procfs dirfd-pinned parent
  fallback pins each ancestor via `files.open_lines`, derives
  `/proc/self/fd/<n>` paths, verifies intermediate directories with
  `path.lstat` + `path.same_file`, and performs open/lstat/read/create/rename/
  delete relative to the pinned descriptor with post-open identity checks.
  Metadata seams still enforce strict trusted-directory rules, and the fallback
  fails closed when procfs is unavailable. A production-mode test with no
  injected metadata seam covers `mi_precheck_input_size`, `mi_read_input_text`,
  `app_miller.run_command`, symlink refusal, and the pinned output writer
  (permission policy still requires private mode/umask because core has no
  chmod, MILLER-003). Deterministic pinned-read hook tests cover symlink and
  different-size regular leaf swaps.
- `mi_resolve_stream_target_with_ops` bounds/validates every hop as UTF-8
  within `MI_MAX_PATH_CHARS` before `starts_with`/join and wraps raw path/text
  operations in try/catch; oversized/multibyte probes are tested.
- `mi_trusted_directory_problem_with_meta` bounds UTF-8 bytes before
  `text.split`, wraps split errors, and caps component depth; direct huge/
  malformed path tests are present.
- Single-field helpers (`am_record_has_string`, `am_record_has_bool`,
  `am_record_has_field`, `mi_record_field`, `mi_number_field_or_zero`,
  `mi_record_has_field`, decorated-row checks) use direct `collections.field`
  lookups wrapped in try/catch instead of materializing `keys()`.
- **MILLER-006 `[BLOCKED_BY_CORE]`**: core exposes no bounded record key count
  or lazy/cursor key iterator (`length(record)` rejects, records are not
  iterable, and `keys()` has no limit variant). Verb/options validation still
  calls `keys(record)` once to detect unknown fields, then enforces
  `AM_MAX_VERB_KEYS`/`AM_MAX_OPTION_KEYS` immediately; huge-key-record tests
  (512-key parsed records) verify the caps and direct field access, while full
  pre-materialization capping requires a core API.

## Round 3 review follow-up: token safety, regex subset, pure helpers, deterministic writer tests

- Field/exclude/type tokens now share `miller_io.mi_is_safe_field_char`
  (with `miller_expr.me_is_safe_field_char` delegating to it): raw and
  unescaped characters are checked in `am_split_spec`, `am_unescape_token`,
  `am_type_pair`, verb field/exclude validation, `am_resolve_one_bounded`, and
  direct `am_apply_types` specifications. Controls/NUL/DEL/C1, BOM, bidi
  overrides, line/paragraph separators, malformed UTF-8 and oversized values
  fail closed with sanitized diagnostics, while printable Unicode, combining
  marks and escaped quotes/backslashes remain accepted.
- Programmatic `put` verbs with whitespace-only `expression` now fail
  `am_verb_field_provided`/`am_verb_complete`/validation consistently unless
  explicitly set, matching trimmed-field behavior.
- Checked regex helpers reject any quantified pattern that is not anchored at
  both start (`^`/`\A`) and end (`$`/`\z`), covering single-quantifier
  polynomial ReDoS patterns such as `a+b` and `.*z`; `MI_MAX_REGEX_TEXT_CHARS`
  is lowered to 1 MiB while `mi_text_has_nul` keeps a direct try/catch scan so
  valid 16 MiB input tables/JSON are not misreported as containing NUL.
- Exported stateful helpers preserve caller-owned values via fresh record
  clones plus persistent `push` lists: `am_validation_add_error`,
  `am_handle_synth_option`, `am_flush_verb`, and `am_add_type_spec_option`.
  Tests assert input aliases/lists remain unchanged and large `--type` batches
  stay non-quadratic.
- Host-dependent writer conditionals were split into deterministic seam tests
  (policy refusal, private-mode/trusted-directory success, cleanup, stdout
  empty) plus one platform-gated real-umask assertion; other conditional umask
  branches now inject explicit `/proc/self/status` fixture text. The remaining
  platform-gated assertion was replaced in Round 4 by deterministic
  production-wiring assertions.
- Programmatic huge-key record tests (33 keys) verify `AM_MAX_OPTION_KEYS` and
  `AM_MAX_VERB_KEYS` reject immediately after `keys()` and document
  **MILLER-006** `[BLOCKED_BY_CORE]`; core still has no bounded/lazy key count
  API. TOCTOU residual remains **MILLER-001/002/005** `[BLOCKED_BY_CORE]` with
  procfs descriptor-pinned parent fallback and trusted-directory contract.


## Round 4 review fixes (app-fix-190 completion)

- `mi_trusted_directory_problem_with_meta` validates the full lexical path
  through `mi_path_validate_input`, rejects absolute paths, and then enforces
  the 256-component ancestor cap, so traversal (`..`), backslash, drive/ADS
  colons, control/format text, percent-encoded traversal, and UNC paths cannot
  receive an accepted trusted-directory policy.
- `me_decimal_operand_problem` no longer calls `keys()` on programmatic
  records; direct `mi_record_has_field`/`collections.field` lookups validate
  only the required `digits` and `exp` fields.
- `me_field_index` caps direct header scans at `MI_MAX_FIELDS` (4096) and an
  aggregate `ME_MAX_TEXT_WORK_BYTES` header-byte budget before comparing
  bounded names.
- Delimiter validation rejects `.`, `-`, `+`, backslash, and single quotes in
  addition to quotes/controls/letters/digits, preventing numeric-syntax splits
  such as `2.53` or `-5`.
- `me_decimal_to_plain` computes the exact projected rendered length including
  the optional minus sign and decimal point, allowing the 65,536-character
  boundary and rejecting one character over.
- Tokenization reserves one slot for the EOF sentinel: at most 1023 real tokens
  plus EOF are returned (token list length <= `ME_MAX_TOKENS` = 1024). The
  boundary test asserts the returned list length and EOF sentinel.
- Host-umask-branching command tests were replaced with deterministic
  production-wiring assertions that exercise the real command path, trust
  fallback, and explicit mode seam without accepting either success or refusal.
  The production named-input success path with no injected metadata seam is
  covered directly, while output mode verification remains `[BLOCKED_BY_CORE]`
  MILLER-003 on this runtime.
- Follow-up boundary hardening mirrors percent-encoded traversal/control
  rejection in `mi_path_validate_output`, adds decimal leading/split-boundary
  sign accounting tests at maximum exponent, token-cap tests for multi-character
  operators and spaced identifiers, inclusive 4096-field header-cap coverage,
  delimiter CLI rejection for all numeric/quote/escape characters, and
  no-seam production named-input plus stream-reader success coverage.

## Round 5 review fixes (app-fix-190 completion)

- `am_validation_add_error` now validates that `errors` is a list, sanitizes
  non-text and oversized existing entries into bounded text, caps work at the
  first `AM_MAX_VALIDATION_ERRORS` entries, and always returns a fresh list
  whose joined `; ` text stays within `AM_MAX_VALIDATION_ERROR_BYTES`.
- `am_type_pair` fails closed for missing/multiple separators, unseparated
  specs, empty names/kinds, non-text input, and unknown kinds while preserving
  escaped separators in field names.
- `am_test_run_command` delegates to the production `run_command` entry, and
  new black-box production tests cover real named paths, symlink and traversal
  refusals, real `/proc/self/status` umask probing, and both private/accepted
  and open/refused output umask outcomes.
- MILLER-006 remains `[BLOCKED_BY_CORE]`: core still has no bounded record
  key-count or lazy key iterator API, so `am_validate_options` and
  `am_validate_verb` must materialize `keys(record)` once before enforcing
  `AM_MAX_OPTION_KEYS`/`AM_MAX_VERB_KEYS`.

## Round 6 review fixes (app-fix-190 completion)

- `replace` now returns the source unchanged for an empty needle + empty
  replacement only after UTF-8/size validation and work charging, counts
  non-empty-needle occurrences with `text.count` instead of materializing a
  split list, and charges the full empty-needle insertion-loop work
  (`2*chars+1`) before allocating any parts. New adversarial coverage uses a
  100,001-character source with `"b"` replacement that fits the byte cap and
  projected output cap but exceeds `ME_MAX_EVAL_STEPS`; it fails with
  "expression evaluation work budget exceeded", empty value, and charged work
  above the cap.
- Record work/field helpers no longer materialize `keys()`: `me_value_work_steps`
  charges a constant 8 steps per record and `me_record_field`/`mi_record_field`
  use bounded direct `collections.field` lookups with try/catch fallback.
  `am_clone_record_bounded` still calls `keys(record)` once because core lacks
  bounded/lazy key iteration; this is explicitly documented under
  `[BLOCKED_BY_CORE]` MILLER-006 together with the validation call sites.
- Redirected stream-line reads route through
  `mi_read_stream_lines_pinned_guarded`/`mi_read_stream_lines_pinned_with_hook`:
  the parent directory is pinned via procfs, the leaf is revalidated after any
  hook, opened through the pinned descriptor, bound with post-open metadata
  signature + `path.same_file`, consumed from the opened handle, and rechecked
  after reading. Procfs-unavailable hosts fail closed. New adversarial tests
  swap the validated leaf to a symlink and to a different-size regular file
  during the hook and assert fail-closed refusal, fixture restoration, and
  observing-hook success.
- Added an explicit non-seamed production test covering both
  `mi_write_file_atomic` and `run_command -o` with no mode/umask/trust seams,
  branching on the real `mi_process_output_umask_private()` result: refusal
  leaves no target or `.am-miller-tmp-*` sibling, while a private-umask host
  verifies both written outputs and no leaked temporaries.
- Remaining core gaps are accurately `[BLOCKED_BY_CORE]`:
  **MILLER-001/002/005** (core lacks `O_NOFOLLOW`/dirfd-relative no-follow
  final-leaf open/fstat/rename/unlink, descriptor identity, and chunked reads;
  procfs descriptor-pinned parent fallback and trusted-directory contract narrow
  but cannot eliminate path races or bound allocation before post-read caps),
  **MILLER-003** (no `chmod`, umask, mode argument, or lstat mode metadata;
  production output policy depends on host process umask when mode is absent),
  and **MILLER-006** (no bounded record key count or lazy key iterator, so
  `am_validate_options`, `am_validate_verb`, and `am_clone_record_bounded`
  materialize `keys()` once before enforcing key caps). MILLER-004 (no fsync)
  also remains blocked by core.

## Round 7 review fixes (app-fix-190 completion)

- `put` header registration now goes through
  `am_register_put_headers_checked`, which validates every existing header
  with `miller_io.mi_value_text_checked` before inserting it into the
  duplicate-detection map. Programmatically constructed nested/oversized
  headers are rejected with a bounded, sanitized error before `to_text` can
  allocate an unbounded header string. `am_register_put_headers` delegates to
  the checked variant and fails closed with `[]`; `am_apply_put` propagates
  the checked error without mutating the input table.
- New tests cover a 100,000-entry nested header (fail-closed registration and
  `put` refusal without aliasing), non-text scalar headers still registering
  and updating without mutation, and a chained `put -> sort -> put -> cut`
  pipeline preserving computed fields via literal concat prefixes.
- MILLER-001/002/003/004/005/006 remain `[BLOCKED_BY_CORE]` as documented
  above; no new core gap was introduced.

## Round 8 review fixes (app-fix-190 completion)

- Exported checked regex helpers now reject adjacent/stacked quantifiers,
  quantifiers without a preceding atom (including after `^`/`$` and assertion
  escapes), and multi-quantifier anchored overlap patterns such as
  `^a*a*a*a*a*a*a*a*b$` and `^a*a*b$` before any native regex call. The
  single-quantifier badge remains anchored at both ends.
- Added `mi_regex_work_budget_problem` and `MI_MAX_REGEX_WORK_STEPS` (8,388,608):
  both `mi_regex_is_match_checked` and `mi_regex_match_checked` reject any
  `(text_bytes + 1) * (pattern_chars + 1)` product over budget with a typed
  `ok: no` and "regex work budget exceeded" message before invoking `regex.*`;
  an at-cap 1 MiB `^a+$` evaluation stays below budget (~5.2M projected steps).
- New direct-API regression tests cover anchored multi-quantifier patterns,
  stacked/lazy quantifiers, quantifier-without-atom, positive anchored class
  patterns, work-budget rejection through both entry points, and a below-budget
  success path.
- MILLER-001/002/003/004/005/006 remain `[BLOCKED_BY_CORE]` as documented
  above; no new core gap was introduced.
