# app-miller ledger

## [BLOCKED_BY_CORE] Pre-read file size metadata and input kind identity

Redblue v0.17 path.lstat exposes only kind/size/is_symlink, and files.size is
absent. app-miller now fails closed on every input lstat error or missing
kind/size: named inputs must be regular files with a known non-negative size
within the 16 MiB cap before files.read runs. Anonymous stdin pipes are read
incrementally with `files.open_lines`/`files.next_line` under the aggregate
16 MiB cap; sockets, named FIFOs, and unverifiable stream targets are rejected
before reading. Core exposes no read deadline, so a stalled pipe can still
block (MILLER-001). Redirected regular stdin files or `/dev/null` are
prechecked by size. Before and after the read the lstat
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

## [BLOCKED_BY_CORE] Path-based TOCTOU gap for named inputs and outputs

All named-file validation in app-miller is path-based, not descriptor-bound.
`path.lstat`, symlink-component/listing probes, `files.size`-style checks and
the pre/post metadata signature all re-resolve the same path that
`files.read` later resolves; output validation and the immediate pre-rename
recheck similarly re-resolve parent components while the staging file was
created with `files.create_exclusive` and is renamed with `files.rename`.
Core exposes no `openat`/dirfd-relative no-follow open, no `fstat` on an open
handle, no fd identity/dev/inode binding, no no-follow rename, and no chunked
read. Consequently a local same-user attacker with write access to a path
component can swap a named input between the precheck/signature and
`files.read` (for example to a FIFO/device/oversized/symlink target), or swap
a parent component between output validation and `files.rename`. app-miller
fails closed on lstat/read errors, rejects known unbounded devices, symlinks,
directories and non-regular inputs, revalidates post-read metadata and byte
caps, stages outputs with `O_EXCL`, verifies staged content and revalidates
parents/targets immediately before rename, but these narrow rather than close
the race. Until core exposes descriptor-bound no-follow open/fstat/fd-relative
rename (MILLER-001, MILLER-002) callers must treat named paths as trusted
inputs/outputs and sandbox untrusted writers.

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
- renames the temporary file over the target, so a final-component symlink
  entry is replaced rather than followed.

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
  before allocation, anonymous pipes stream incrementally through bounded
  `files.open_lines`/`next_line` under the same cap (no deadline; MILLER-001),
  and sockets, named FIFOs, and other non-regular targets fail closed. UTF-8 byte caps are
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
  `mi_read_input_text_with_reader`: same-size content swaps, growing content,
  and deletion between validation and read all fail closed with metadata/content
  revalidation diagnostics. Remaining descriptor-bound TOCTOU gaps stay
  `[BLOCKED_BY_CORE]` in the root ledger as MILLER-001 and MILLER-002.
