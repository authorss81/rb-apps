# app-miller

A CSV/TSV/JSON record processor with chainable verbs. Inputs are buffered by
the core file reader, and non-sorting verbs walk the in-memory row list once.
The implementation is pure Redblue. Every table is a header list plus row lists, so
field order is stable and duplicate CSV headers survive a passthrough instead of
collapsing into a map.

## Usage

```sh
rb run src/app-miller.rbl [options] verb [verb-options] [then verb ...] [FILE]
```

Examples:

```sh
rb run src/app-miller.rbl cut -f name,city then sort -f name data.csv
rb run src/app-miller.rbl cut -f name,score --ojson data.csv
rb run src/app-miller.rbl put -e 'total = a + b' then cut -f id,total data.csv
rb run src/app-miller.rbl --itsv --ocsv cut -f id,value data.tsv
```

`FILE` may be omitted or `-` to read standard input. `-o -` is the output
equivalent: it writes the rendered result to standard output and never creates
a file named `-`. Use `--` to treat remaining arguments as literal input paths,
including names that look like verbs or options (`-- sort`).

## Verbs

- `cut -f a,b` keeps named columns, 1-based indexes, ranges (`2-4`, `2-`,
  `4-2`) and `*`. Repeated names and duplicate headers are preserved. `select`
  is an alias. `-x/--exclude` removes columns instead.
- `sort -f a,b` performs a stable multi-key sort. `-r/--reverse` reverses the
  comparison; `-n/--numeric` forces numeric comparison; numeric values are
  detected automatically when every non-empty key is a number. `--ignore-case`
  folds ASCII case for text keys. Under numeric sort, null/empty keys order
  first and non-numeric values (including a literal `NaN` string) fail with a
  record diagnostic; non-finite numeric values cannot enter from JSON/CSV.
  Under text sort, null renders as empty text and all keys order bytewise.
- `put -e 'a = b + c'` evaluates assignments per record. Expressions support
  field names or `$name`, `+ - * / %` (including unary `+`/`-`), dotted string
  concatenation, parentheses, comparisons, `and`/`or`, boolean-to-number
  coercion in arithmetic, and `int`, `number`, `string`, `upper`, `lower`,
  `trim`, `length`, `abs`, `floor`, `ceil`, `round`, `concat`, `substr`,
  `replace`, `coalesce` and lazy `if`.

Multiple verbs are separated by `then`. Known verbs also start the next stage
when the current stage is complete. Global `--cut`, `--sort-by` and `--put`
aliases add a stage for simple invocations.

## Comparison and coercion rules

`put` comparison and arithmetic use explicit, deterministic cross-type rules:

- Numbers, booleans (`true`/`false` as `1`/`0`) and finite numeric text form one
  ordered numeric domain for `==`, `!=`, `<`, `<=`, `>`, `>=` and `+ - * / %`.
  For example, `1 == "1"` and `"2" < "10"` are true, and `"02" == "2"` is true.
- Two non-numeric text values compare bytewise; mixed text/number ordering (for
  example `1 < "abc"`) fails with a diagnostic instead of silently falling back
  to textual order. Equality involving unrelated types is false.
- Conditions in `if`, `and`, `or` and unary `!` require booleans, numbers or
  finite numeric text; non-numeric text such as `"false"` or a `note` column
  fails with a diagnostic instead of being treated as truthy by non-empty
  string length. Empty text, `nothing` and false are false.
- Malformed numeric literals such as `1.2.3`, `1e2.3` and `123abc` are rejected
  by the tokenizer instead of being split into multiple tokens.
- Non-finite numeric results and exactness-lossy numeric literals fail closed.
- `int()`/`integer()` truncate toward zero (`int(-3.9)` is `-3`) while `floor()`,
  `ceil()` and `round()` round in their named direction (`round` half away
  from zero). `substr(s, start, n)` indexes characters from 0 and treats a
  negative `start` as an offset from the end of the text, so multibyte text is
  never split mid-codepoint.
- Use `string()` or `number()` when an explicit conversion is wanted.

## Formats and types

- `--icsv --itsv --ijson --ijsonl` select the input format; the matching `--o*`
  flags select output. `--format csv|tsv|json|jsonl` sets both. Without a flag
  the extension is used, then the content is sniffed.
- CSV and TSV cells get numeric inference by default (`--no-infer` disables it).
  `--type NAME:int|number|bool|string|json` (repeatable) or
  `--types a:int,b:number` applies explicit annotations before verbs run.
- JSON input may be an array of objects or one object per line (`--ijsonl`).
  Field order is first-seen order across records; missing keys become null in
  JSON and empty cells in CSV.
- JSON output uses stable object key order. Duplicate CSV headers are emitted
  as `name`, `name_2`, `name_3` in JSON because JSON keys are unique.
- JSON nesting deeper than 64 levels, values failing exact finite-number
  parsing, and inputs exceeding the byte/cell/record limits fail with a bounded
  diagnostic rather than truncating or panicking.

## CSV edge cases and safe export

- RFC-4180 quoting: delimiters, embedded newlines, CRLF and doubled quotes all
  round-trip, including CRLF inside quoted fields.
- Spreadsheet formula injection is neutralized by default: text cells beginning
  with `=`, `+`, `-`, `@`, tab, CR or LF are prefixed with `'` when rendering
  CSV/TSV. Numeric cells are never prefixed. `--csv-escape` explicitly enables
  this default, while `--no-csv-escape` (alias `--raw-csv`) opts out for trusted
  machine-to-machine pipelines. Formula escaping applies to headers and data
  cells alike.
- `--ragged=error` (default) rejects a width mismatch with the data record
  number and physical line. `--ragged=pad` pads short rows and rejects extra
  fields; `--ragged=truncate` pads short rows and drops extra fields.
- `-d/--delimiter` accepts one UTF-8 character but rejects quotes, controls
  other than tab, line/format separators and ASCII letters or digits, because
  those collide with ordinary cell text and numeric inference (for example
  `-d 1` splitting `2.53` into `2.5` and `3`).
- Unterminated quotes, bare quotes inside unquoted fields, and text after a
  closing quote report the record and line instead of panicking or silently
  accepting a row that other CSV consumers may parse differently.
- A leading UTF-8 BOM is stripped before quote tracking, so BOM-prefixed quoted
  fields still preserve embedded CRLF. Trailing blank lines are ignored, while
  interior blank lines remain an empty record that width checks reject.
- `-n/--no-headers` treats input as headerless and omits the output header;
  generated names are `column_1`, `column_2`, and so on.

## Output safety and trust boundary

`-o FILE` writes through a unique sibling temporary file and renames it over the
target only after the complete content and size checks succeed. Failures remove
the temporary file and preserve any existing target. Output paths must be
non-empty, relative, and free of control characters, backslashes, drive
prefixes, and `..` path segments. Absolute and traversal output paths are
rejected (there is currently no absolute-path allowlist). Every target and
ancestor component is checked for symlink entries through a no-follow
`path.lstat` walk (including grandparent symlinks), and staging files are
created exclusively with `files.create_exclusive` (`O_EXCL|O_CREAT`). The temporary
output is verified and revalidated immediately before rename, and the atomic
rename replaces a symlink entry itself rather than writing through it. Redblue
does not expose dirfd-relative no-follow open/rename or `fsync`, so a same-user
attacker with write access to the destination directory could still swap a
parent component between validation and rename; the input precheck/metadata
signature and post-read revalidation are likewise path-based, so a named input
path can still be swapped between lstat validation and `files.read`. This
path-based TOCTOU limitation for both named inputs and named outputs is
recorded as `[BLOCKED_BY_CORE]` in `docs/ledger/app-miller.md`; callers must
treat named paths as trusted or sandbox untrusted writers until core exposes
descriptor-bound no-follow open/fstat/fd-relative rename APIs.

**Threat-model contract.** The path guards above are advisory checks, not an
isolation boundary. app-miller promises fail-closed rejection of symlinks,
non-regular inputs, oversized files, and metadata changes it can observe, but
it cannot pin validation to the later `files.read`/`files.rename` without
descriptor APIs. Treat named input and output paths as trusted: place them in
directories that untrusted same-user writers cannot modify, or sandbox those
writers. Do not relax the guards on the assumption that they close the race.

Redblue exposes no `chmod`, `umask`, or mode argument, so staging files inherit
the process umask. app-miller fails closed whenever lstat metadata reports
group/world mode bits, is invalid, or omits `mode` entirely: only a verified
private mode (no group/other access bits) may pass, and any refusal removes
its temporary file without replacing the target. When lstat omits `mode`,
app-miller verifies the process umask from `/proc/self/status` and accepts only
a mask that strips all group and other access bits (for example `077`).
Because this platform's `path.lstat` exposes no `mode` field, under the default
`022` umask normal atomic named-output writes (`-o`) are refused with a
"cannot verify output permissions" diagnostic and the result reports
`mode_verified: no`; running with a restrictive umask such as `077` enables
named atomic output. Callers remain responsible for choosing trusted output
directories and for sandboxing untrusted inputs; app-miller is not a sandbox
and does not prevent reading files the process is allowed to read.

Diagnostics are single-line, control-character-escaped and truncated to a
bounded length, so untrusted field or path bytes cannot forge log lines or
inject terminal escapes.

## Limits

Inputs are bounded at 16 MiB (measured in UTF-8 bytes), fields at 262,144
bytes, records at 1,048,576 bytes, JSON depth at 64, and rendered output at
16 MiB. CSV/JSON field and record limits compare UTF-8 byte lengths so
multibyte text cannot exceed a cap by character count. Tables are capped at
100,000 input records, 100,000 cells, and 100,000 JSON values; CSV parsing also
rejects more than 262,144 quote characters before newline normalization.
`sort` additionally caps buffered input at 100,000 records and 100,000 cells
(matching the general table caps), and fails closed when comparison work
exceeds 2,000,000 key comparisons or a separate 16 MiB compared-byte cap,
preventing long shared key prefixes from amplifying CPU while allowing
100,000-row short-key sorts. Each comparison is charged a fixed 4-unit work
cost against the aggregate sort work budget (key validation/encoding plus
comparison units), independent of the compared-byte cap; the aggregate key
scan budget is 64 MiB with a 1 MiB per-record cap. `--ignore-case` keys are
folded in bounded byte chunks and charged against that key-scan work budget
before sorting. Direct validation APIs cap
returned diagnostics at 32 errors / 4 KiB.
Output amplification from `put` expressions is checked before writing,
including table-wide value (100,000) and byte (16 MiB) budgets, plus a
table-wide evaluator work budget. Chains are capped at 32 verbs and each
pipeline has an aggregate row-copy work budget of 1,000,000 cells across all
stages, so repeating `cut`/`put`/`sort` cannot multiply CPU and memory cost.
Output size accounting measures exact UTF-8 encoded bytes, including the
trailing newline added when writing `-o FILE`. Expression source is capped at 4096 UTF-8 bytes and 1024 real tokens
(trailing whitespace after the final token is allowed); expression evaluation
and `put` arithmetic reject integral results outside the safe integer range.
Numeric results are required to be finite and exact.

Known unbounded devices such as `/dev/zero`, `/dev/random`, `/dev/urandom`,
`/dev/full`, and `/dev/mem` are rejected before reading, as are detected
symlink inputs and directories. `path.lstat` kind and size checks reject
non-regular inputs (FIFOs, sockets, devices outside the special roots), fail
closed when metadata is missing or unreadable, and require a known non-negative
size within the input cap before named files are read. Pre/post-read metadata
signatures and the returned byte length must match, so a path swap that changes
kind, size, or symlink state fails as `input changed during read`; when core
lacks dev/inode/ctime identity, a second independent read must return identical
bytes and metadata. Anonymous stdin pipes are read incrementally in bounded
lines via `files.open_lines`/`next_line` under the aggregate 16 MiB cap, while
sockets and other anonymous targets are rejected before reading; core exposes
no read deadline, so a stalled pipe can still block. Expression
evaluation charges byte-sized string work, compared bytes for ordering and
equality, and exact-decimal digit/exponent loop work to the table-wide
evaluator budget, so intermediate amplification inside `replace`/`concat`/
comparison/decimal arithmetic cannot hide behind tiny outputs. UTF-8 caps use
bounded chunk scanning and diagnostics clamp/size-gate values before
serialization. Testing proves these limits fail closed with clear errors.
Residual: core still exposes only whole-file `files.read`, so a growing regular
file or a consistently-swapped same-metadata file can still be materialised
before the post-read 16 MiB cap rejects it; this needs an fd-bound no-follow
open/fstat or chunked-read API and is recorded as `[BLOCKED_BY_CORE]` in
`docs/ledger/app-miller.md`.

## Processing model

`cut`, `select` and `put` walk rows once and do not copy the table unless a verb
changes its shape. Only `sort` buffers. The core runtime currently exposes
`files.read`/`files.lines`, which materialise the input file, so truly bounded
memory chunked I/O is recorded as `[BLOCKED_BY_CORE]` in
`docs/ledger/app-miller.md`. There is no streaming mode: `--stream` and
`--no-stream` are intentionally rejected as unknown options rather than
accepted as no-op intent flags.

## Verification

```sh
cd apps/app-miller && rb test
ops-core/verify.sh app-miller ../target-repo
```

## Stdin and test seams

Standard input accepts the portable descriptor aliases `""`, `-` (when no
literal file named `-` exists), `/dev/stdin`, `/proc/self/fd/0` and `/dev/fd/0`
uniformly during size precheck and read. Embedders and tests can supply a
controlled stdin source without ambient redirection via
`mi_precheck_stream_input_size_with_target`, `mi_read_input_text_with_stdin`,
and `am_run_command_with_stdin`; production CLI paths continue to read the
process descriptor.
