# app-miller ledger

## [BLOCKED_BY_CORE] Pre-read file size metadata and input kind identity

Redblue v0.17 path.lstat exposes only kind/size/is_symlink, and files.size may
be absent. app-miller uses path.lstat to reject non-regular named inputs
(FIFOs, sockets, devices) before reading and uses lstat size as a pre-read
oversize hint when files.size is unavailable; the post-read 16 MiB UTF-8 byte
cap remains the authoritative limit. Residual: there is no fd-bound stat or
no-follow open, so a path can be swapped after the kind check, an anonymous
stdin pipe cannot be size-capped, and a growing regular file can still allocate
before the post-read cap rejects it. Closing this needs chunked reads or
open-by-descriptor metadata.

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
- rejects symlinked components and targets with `path.lstat`
  (`is_symlink`/`kind`) plus best-effort parent listing probes;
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
  quote marks are rejected before CR normalization. `sort` caps buffered input
  at 10,000 records / 100,000 cells; `put` enforces table-wide value, byte,
  and evaluator-step budgets. All field, record, table, and output limits
  compare UTF-8 byte lengths rather than character counts. Known unbounded
  input devices, directories, and detectable symlink inputs are rejected
  before reading; `files.read` still materialises a path before post-read caps
  until core exposes file-size or chunked reads.
