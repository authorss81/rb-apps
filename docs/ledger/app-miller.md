# app-miller ledger

## [BLOCKED_BY_CORE] Pre-read file size metadata (`files.size` / `fstat`)

Redblue v0.17 does not expose `files.size` (calling it fails with
"Module 'files' has no function 'size'"), so `mi_precheck_input_size` cannot
reject an oversized regular file from metadata before `files.read` loads it.
The helper catches the missing API and falls back safely; every oversized file
is still rejected with the bounded `input is too large` diagnostic by the
post-read UTF-8 byte cap before CSV/JSON parsing or rendering begins. Real
pre-read rejection needs a core size/stat call or chunked reader.

## [BLOCKED_BY_CORE] Chunked file reads

`files.read` and `files.lines` materialise a whole file (or its full line
list) before the program can inspect it. app-miller keeps the processing stage
incremental: non-sorting verbs walk rows once, reuse the row list, and never
build a second table unless a verb must change shape. A genuinely bounded
memory streaming reader needs a core `files.open`/chunk iterator (or an
offset-aware `files.read`); without it the input line list is the floor.
`--stream`/`--no-stream` were removed rather than accepted as misleading no-op
flags; they now fail as unknown options.

## [BLOCKED_BY_CORE] lstat/readlink/realpath, exclusive create/no-follow rename, and fsync

Redblue v0.16 exposes `files.write`, `files.read`, `files.exists`, `files.delete`
and `files.rename`, but not `files.lstat`, `files.readlink`, `files.realpath`,
an `O_EXCL` create or `openat`/no-follow open, a no-replace/no-follow rename, or
a directory `fsync` handle (`files.lstat`/`files.realpath` calls fail with
"Module 'files' has no function ..."). app-miller therefore:

- rejects absolute paths, `..` traversal segments, backslashes, drive prefixes,
  and control characters in output paths, and sanitizes path text in
  diagnostics;
- writes output to a unique sibling temporary file whose name includes 128 bits
  from `uuid.generate()` mixed with a SHA-256 of time/counter entropy, and
  rechecks parent listing, existence, and symlink probes before writing and
  again before rename; failures remove the temporary file and preserve any
  existing target;
- renames the temporary file over the target, so a final-component symlink
  entry is replaced rather than followed;
- uses best-effort parent/component symlink probing to reject detectable
  symlinked directories.

The core `files.write` cannot atomically create-exclusive (`O_EXCL`), so a
same-user attacker who can write the destination directory could still race
the temporary filename between the pre-write existence check and `files.write`;
the unpredictable sibling name, repeated pre/post-write checks, and temporary
content read-back verification mitigate but do not eliminate that TOCTOU
race. Likewise, final-component symlink metadata checks
and crash-durable directory fsync require core `lstat`/`readlink`/`realpath`,
exclusive-create/no-follow open/rename, and a file/directory sync primitive.
Callers should still sandbox untrusted callers and select trusted output
directories.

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
  diagnostic, and unrelated types compare unequal.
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
