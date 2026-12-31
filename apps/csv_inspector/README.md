# csv_inspector

Inspect CSV files from the command line: select columns, filter rows, sort,
limit output, deduplicate, and print per-column statistics. The hardening work
adds delimiter detection, lenient/strict parsing, JSON and CSV output, bounded
reads, crash-safe snapshots, a cooperative single-writer lock, terminal-safe
output sanitization, exact large-number comparison, and adversarial tests.

## Usage

```sh
rb run src/main.rb <file.csv> [options]
rb run src/main.rb --load snapshot.json [options]
```

Options accept both `--flag value` and `--flag=value` forms, and a snapshot can
be loaded without a CSV path. `--opt=value` expansion is context-aware, so
filenames, option values, and filter operators containing `=` are preserved. Use
`--` before a filename that starts with `-` (including names containing `=`).
Numeric options are validated instead of silently coerced: `--limit`,
`--offset`, and `--max-width` require finite integers, and invalid values report
an error. `--max-width` is clamped to `4..4096`; values below 4 become 4.

## Options

| Option | Description |
| --- | --- |
| `--columns a,b` | Show only the named columns. |
| `--filter col op val` | Keep rows where `col` matches `op` and `val`. Repeatable. |
| `--sort col` | Sort rows by `col`. |
| `--desc` | Sort descending. |
| `--asc` | Sort ascending. |
| `--limit n` | Show at most `n` rows. |
| `--offset n` | Skip the first `n` rows after filtering and sorting. |
| `--unique col` | Keep the first row for each value in `col` (whole-row when omitted). |
| `--stats` | Append a statistics summary. |
| `--max-width n` | Cap each rendered column width (minimum 4, maximum 4096). |
| `--delimiter c` | `auto` (default), `comma`, `tab`, `semicolon`, `pipe`, or one printable ASCII character other than `"` and controls. |
| `--no-header` | Treat the first record as data and generate `column_1`, `column_2`, ... headers. |
| `--output text\|json\|csv` | Select the output format. `--json` and `--csv` are aliases. |
| `--sanitize-csv` | Prefix spreadsheet formula cells with an apostrophe on CSV export, including cells whose first non-ignorable character is `=`, `+`, `-`, or `@` after Unicode whitespace/zero-width prefixes. |
| `--count` | Print only the number of rows. |
| `--errors` | Print parse errors instead of the table. |
| `--strict` | Fail when a data row has the wrong number of fields. |
| `--save FILE` | Write a checksummed snapshot of the parsed table. |
| `--load FILE` | Read a snapshot instead of a CSV file. |
| `--lock FILE` | Lock path used while saving (default `FILE.lock`). |
| `--no-lock` | Skip the cooperative lock when saving. |
| `--lock-timeout s` | Wait up to `s` seconds for the save lock (default 0). |
| `--lock-poll s` | Seconds between lock attempts while waiting (default 0.05). |
| `--no-backup` | Keep the existing `FILE.bak` instead of rotating in the current snapshot. |
| `--backup` | Re-enable backup rotation (the default). |
| `--no-recover` | Fail on a corrupt snapshot instead of using `FILE.bak` or quarantining the main file. |
| `--recover` | Enable automatic backup recovery (the default). |
| `--help` | Print usage. |
| `--version` | Print the application version. |

Supported filter operators: `equals`, `not equals`, `contains`, `starts with`,
`ends with`, `greater than`, `less than`, `greater than or equal to`, `less than
or equal to`, `empty`, `not empty`. Symbolic and short aliases such as `=`,
`!=`, `>`, `>=`, `<`, `<=`, `gt`, `gte`, `lt`, and `lte` are also accepted.

## Examples

```sh
rb run src/main.rb people.csv --columns name,age --sort age --desc --limit 5
rb run src/main.rb people.csv --filter city equals Paris --stats
rb run src/main.rb people.csv --filter age ">" 30 --max-width 12
rb run src/main.rb export.dat --delimiter ";" --unique email --json
rb run src/main.rb data.csv --no-header --output csv
rb run src/main.rb people.csv --save people.snapshot --count
rb run src/main.rb --load people.snapshot --filter age ">" 30 --stats
```

## Parsing and recovery

The parser strips a UTF-8 byte order mark, accepts LF, CRLF, and lone-CR line
endings, handles quoted delimiters, escaped quotes (`""`), and embedded newlines
for every delimiter, and skips blank records by default (`skip_blank: no` keeps
them). Headers are trimmed; blank and duplicate headers are normalized to unique
names such as `column_1` and `name_2`. Ragged rows are padded to the widest
record. The scanner reports unclosed quotes, unexpected quotes inside unquoted
fields, and data after a closing quote; `--strict` rejects ragged rows and parse
errors with a descriptive failure, while lenient mode collects diagnostics and
continues (`report_ragged: no` suppresses ragged-row diagnostics). `--errors`
prints those diagnostics with terminal controls escaped. The sanitizer validates
UTF-8 byte sequences, drops invalid sequences and observed controls including C0
(ESC/BEL), DEL, C1, `U+061C`, bidi/section/zero-width controls, `U+FEFF`,
`U+FFF9`-`U+FFFB`, and layout separators as appropriate for each output. Display
text keeps single-line layout; CSV and JSON outputs sanitize controls while
preserving layout characters, then CSV quotes fields and optionally neutralizes
spreadsheet formulas with `--sanitize-csv` (`--no-sanitize-csv` exports cells
raw except for the structural escaping). CSV formula neutralization handles
Unicode whitespace and zero-width prefixes before `=`, `+`, `-`, and `@`.

The scanners enforce record, column, and parse-error limits incrementally, so a
row flood, very wide record, or malformed-quote flood is rejected before full
expansion. Bounded file reads stream lines through a pinned descriptor and then
verify the streamed lines reconstruct the pinned descriptor's exact raw content
for LF, CRLF, or lone-CR layouts at every file size (including files over
8 MiB), so same-size in-place mutations that produce a torn or mismatched
stream fail closed; mixed/ambiguous endings are rejected. Path alias checks
canonicalize dot segments, Windows drive and UNC paths (case-insensitively)
across platforms while preserving host case sensitivity for POSIX paths. `--delimiter auto` scores comma, semicolon, tab, and pipe candidates on the first
50 non-blank records, preferring the delimiter that produces the most multi-field
records and the widest consistent shape, so a ragged comma file is not mistaken
for a single-column file. Delimiter values that are empty, multi-byte or multibyte,
quotes, or control characters (including NUL) are rejected.

## Snapshots and persistence

`--save FILE` normalizes the table to a rectangular text shape, serializes it as
JSON, and writes a snapshot authenticated by default. The default snapshot APIs
(`save_snapshot`, `load_snapshot`, `read_snapshot_file`,
`load_or_recover_snapshot`, `format_snapshot`, `parse_snapshot_text`,
`parse_snapshot_line`, and their checked variants) require a non-empty
`CSV_INSPECTOR_SNAPSHOT_KEY`; when the key is absent they fail closed, and a
present-but-empty key is rejected as an invalid key configuration. Callers that
intentionally want checksum-only snapshots must use the explicit `*_unkeyed`
helpers or CLI `--allow-unkeyed-snapshot`; those snapshots are clearly marked
untrusted and integrity-only. Keyed snapshots use a pure-Redblue HMAC-SHA256
tag over the JSON body. Snapshot writes reserve a unique temporary file with
`files.create_exclusive` (PID, time, nanoseconds, counter, and UUID) and rename
it over `FILE`. Lock release and stale reclamation also reserve their unique
tombstone path with `files.create_exclusive` before renaming the detached lock
onto it, eliminating the previous check-then-use tombstone selection window. The key is never written into
the snapshot; the HMAC implementation is pure Redblue over `hash_sha256` and
byte arrays. The reserved file is never followed if a candidate already exists
as a symlink or file. Before replacing an existing snapshot, the previous content
is captured once, validated from that captured text (including checksum and
`source_hash`), and copied to `FILE.bak` through its own exclusively reserved
temporary file only when the existing main file is itself a valid snapshot, so a
corrupt or tampered main file cannot overwrite the last known-good backup.
`--no-backup` keeps an existing backup untouched, and a failed save removes its
temporary files instead of leaving debris. Snapshot size, row, column, cell,
width, and cell-length limits are checked before backup rotation or writing, and
oversize API tables are rejected instead of saving a snapshot that cannot be
loaded. Existing snapshot, backup, and lock paths that are symlinks or
non-regular files are refused before writing. `--save FILE` and its `.bak`
backup may not alias the input CSV or `--load` snapshot, and negative `--limit`
or `--offset` values are rejected at CLI parse; API `saved_options` normalize
negative or non-finite numeric metadata before serialization.

On load, the checksum (uppercase or lowercase hex), version, application name,
table shape, metadata types, `source_hash`, options shape, and trailing-data
rules are validated. Headers must be unique, non-blank text; `saved_at`,
`source`, `delimiter`, and `app_version` must be text when present; `has_header`,
boolean options, `sanitize_csv`, and related flags must be booleans;
`options.filters` must be a list of objects with text `column`, optional text
`operator`, and scalar `value`; numeric options must be finite with
non-negative integral `limit`/`offset` (at most `1,000,000`) and `max_width`
(at most `4,096`; `snapshot_options_checked` clamps larger widths to `4,096`);
and `source_hash` is required and must be a 64-character hexadecimal digest. Every row must be a list
of text cells whose width matches the header count, a zero-column table cannot
carry rows, and rows that are not rectangular are rejected before rendering.
Snapshot sizes, depth, record/column/cell counts, and JSON node counts are
bounded. If the main file is corrupt, it is quarantined as
`FILE.corrupt.<epoch>` (with nanosecond and counter suffixes when that name is
already taken); the quarantine destination is reserved atomically with
`files.create_exclusive`, which writes the copied bytes and fails if the name
exists, so concurrent recoveries cannot overwrite one another. After writing
the quarantine copy, the source is re-read through the bounded reader and
compared with the copied bytes and size before deletion; any mismatch or delete
failure removes the reserved copy and leaves the source untouched. `FILE.bak`
is tried, and a warning is printed when the backup is used. A missing main file
also falls back to `FILE.bak`. `--no-recover` disables
both fallback and quarantine so an operator can inspect the damaged file, and the
default `--recover` restores the old behavior. Only files that look like
snapshots (64 hex characters, a space, and a snapshot-shaped body) are
quarantined; `--load` never renames an arbitrary non-snapshot file. Snapshots
preserve headers, rows, source path, delimiter, header mode, and a JSON summary
of the options used to create them. When `CSV_INSPECTOR_SNAPSHOT_KEY` is set,
`process_env` streams `/proc/self/environ` line-by-line with per-line and
aggregate byte limits (1 MiB, 4096 entries, 256-character variable names), and
snapshots are authenticated with pure-Redblue domain-separated HMAC-SHA256 tags
(`authenticated: yes`, `trust: keyed-hmac`, `hmac-sha256`); keys longer than
64 bytes follow the RFC 2104 SHA-256 key-hashing path. Snapshot key material
must be valid UTF-8, control-free, 16-4096 UTF-8 bytes, and the same policy is
enforced by every keyed checksum, table-hash, HMAC, save, load, parse, and
policy helper. Without a key the default
snapshot APIs fail closed instead of silently degrading to unkeyed SHA-256; the
explicit `*_unkeyed` helpers and metadata `allow_unkeyed: yes` (CLI
`--allow-unkeyed-snapshot`) opt into deterministic checksum-only snapshots, which
carry public SHA-256 checksum and `source_hash` digests and are explicitly marked
untrusted (`authenticated: no`, `integrity_only: yes`), detecting accidental
corruption and stale-table mismatches but not deliberate forgery. Explicit
`*_with_key` helpers (`format_snapshot_with_key`, `load_snapshot_with_key`,
`snapshot_security_policy_with_key`, `snapshot_checksum_with_key`,
`snapshot_table_hash_with_key`) let callers and tests exercise keyed mode
without environment mutation, and forged/unkeyed bodies fail checksum or
table-hash verification in keyed mode. Snapshot shape validation enforces row
width, unique non-blank text headers, row/column/cell budgets, per-cell length
limits, and cumulative UTF-8 byte budgets including header bytes before
accepting API tables. HMAC and checksum inputs are bounded by UTF-8 byte length
before hashing, and digest comparisons validate and compare fixed 64-byte hex
digests without early exit; `secure_text_equal` is a bounded 4096-character
compatibility helper that hashes both inputs before a fixed-size digest
comparison and is not an authentication primitive. Native core HMAC, bounded
line reads, and atomic key lookup remain unavailable (see the ledger).

Because Redblue exposes no `fsync`, the final rename is atomic with respect to
other processes but cannot be forced to stable storage before the command
returns; power-loss durability depends on the operating system's writeback
policy.

## Concurrency

Saving uses a cooperative single-writer lock (default `SNAPSHOT.lock`). The lock
records the owner PID, unique session token, process start time from
`/proc/<pid>/stat`, application, and version. Lock creation uses
`files.create_exclusive`, so two fresh writers cannot both create the lock, and
a concurrent or malformed lock is reported rather than overwritten. A second
writer fails with a clear diagnostic while the owner is alive; a stale owner is
reclaimed, and malformed or partial lock files are refused rather than
reclaimed. `--lock FILE` overrides the path and `--no-lock` disables locking.
`--lock-timeout` and `--lock-poll` retry acquisition for a bounded time before
reporting the live owner. The lock path must not alias the snapshot, its `.bak`,
or the input/source path (including symlinks, hardlinks via `path.same_file`,
and relative-path aliases); release and stale reclamation verify the owner PID,
session, and start time. A non-regular or symlink lock path is refused, and lock
reads are size-bounded. Release and stale reclamation rename the lock to a unique
tombstone, re-read and verify the detached owner against the expected owner, and
restore the tombstone if it changed rather than deleting a replacement lock.

`path.lstat`, `path.resolve`, `path.realpath`, `path.same_file`, `path.readlink`,
`path.list("/proc/self/fd")`, `files.open_lines`, `files.close`, and
`files.create_exclusive` exist, so the obvious symlink and alias attacks are
blocked, and bounded reads pre/post-check `lstat`, realpath, file kind, size,
and byte length, fail closed when `/proc/self/fd` binding is unavailable, open a
handle, bind it only to the newly opened matching `/proc/self/fd/N` entry via
`path.readlink` and `path.same_file` (never falling back to a pre-existing
descriptor), and stream the payload through a separate handle opened from that
descriptor path using `files.open_lines`/`files.next_line` with a 200,000
physical-line cap and per-line and aggregate byte caps enforced before
appending, plus strict UTF-8 validation. Uniform LF, CRLF, and no-final-newline
separator layouts are reconstructed from streamed lines and the exact byte
footprint; the reader never falls back to whole-file `files.read`, so growth
after the size precheck cannot allocate unbounded data. Layouts with no uniform
reconstruction are rejected as ambiguous/mixed newline endings (the only
two-uniform-layout ambiguity, two lines with two separator bytes: CRLF without a
final newline versus LF with one, resolves deterministically to trailing LF).
Because core cannot read the handle's
own descriptor identity or `fstat` it, an open-time symlink/FIFO/device swap can
still block or redirect before binding, a same-size in-place mutation after open
preserves inode and size and is not detectable, and `files.next_line` allocates
one physical line before the app-level cap can reject it; these remain
`[BLOCKED_BY_CORE]` residuals. Practical reader tests cover exact
CRLF/no-final-newline/LF-streamed reads, ambiguous mixed-newline rejection,
exact byte limits, invalid limits,
missing/symlink/directory/device paths, invalid UTF-8 rejection, all-newline
line-count rejection, and
descriptor-count cleanup under repeated success/failure. Redblue
still has no advisory file lock, conditional unlink/CAS, thread, or select API:
 after a stale owner or release
owner is verified, another process can still replace the lock by path between
the check and the rename to tombstone. The tombstone verification catches the
mismatch and restores when possible, but strict atomic mutual exclusion is not
possible without conditional unlink/CAS. The residual race and unavailable
open-time `O_NOFOLLOW`/`fstat` operations are tracked as `[BLOCKED_BY_CORE]` in
`docs/ledger/csv_inspector.md`.

## Statistics

For every column the stats table reports total, present, and missing values,
numeric count, distinct count, minimum, maximum, sum, mean, median, population
variance, population standard deviation, and the most common value. Numeric text
accepts signs, decimals, leading zeros, and scientific notation. Values such as
`NaN` and `Infinity` are counted as present text but not as numbers. Equality,
filtering, sorting, distinct counts, and min/max use an exact decimal
representation, so integers above `2^53` do not collapse. Mixed columns sort
numerics numerically and before text values, and text values lexicographically,
which is transitive and deterministic. Sum, mean, median, and population
variance/stddev use exact decimal arithmetic across the full finite range, so
close large values such as `1e200` and `1e200 + 1` retain their difference.
Numeric keys are parsed once per sort/statistics operation and huge-digit
comparisons are charged against width-aware work budgets; over-budget sorts
fail closed with a clear error and over-budget statistics return `nothing`
instead of pursuing quadratic work. Public decimal helper records are validated
for signs, digits, finite integer exponents, and size limits, `repeat_zero_text`
accepts only bounded finite integer counts, and division rejects divisors above
a safe exact-float bound. When a value cannot be represented or exact arithmetic
is unavailable, the affected statistic is reported as missing rather than
crashing.

## Tests

Run from this directory:

```sh
rb test
```

The original suite covers parsing, normalization, column selection, filtering,
sorting, stats, rendering, argument parsing, and file loading. The hardening
suite adds delimiter detection, quoted delimiters, CR/CRLF/BOM handling,
lenient/strict ragged rows and malformed quote diagnostics, delimiter
validation, numeric edge cases, exact `>2^53` comparison and transitive mixed
sorting, transform composition, CSV/JSON output round trips and terminal-control
sanitization, UTF-8 sanitizer coverage, formula neutralization bypasses,
snapshot save/load/backup/quarantine/version rejection, cooperative lock
contention and stale reclamation, context-aware `--opt=` forms and `--`
operands, invalid numeric CLI validation, `skip_blank`/`report_ragged` API
options, malformed API option validation and fail-closed filter checks, bounded
reader checks, malformed quote/row flood rejection, kernel non-finite number
exclusion, oversize snapshot rejection, `.bak` alias protection, lock wait
contention, and end-to-end command runs. Review and edge hardening suites add
malformed decimal/repeat helper records, huge-digit sort/statistics work-budget
fail-closed checks, exact HMAC vectors including >64-byte keys, bounded
process-environment lookup and keyed snapshot authentication/tamper rejection
via explicit key helpers, unkeyed snapshot semantics, finite JSON budget and
normalization-width validation, deep-copy isolation beyond depth 64, exact
trailing-LF/control preflight accounting, bounded streaming reader
newline/limit/UTF-8/descriptor-cleanup cases, and scalar-table container
rejection. The regression suite adds overflow stats, 500 duplicate
headers, 3,000-row sorting, 30,000-row unique reduction, whole-row separator
collisions, space delimiters, fractional limits, non-text parsing, formula
sanitization, non-snapshot load preservation, symlinked temp resistance, lock
aliasing rejection, source-hash verification, and output assertions for CLI
paths. The slice 3 suite adds snapshot normalization and rectangular-shape
validation, last-known-good backup preservation, `--no-backup` behavior, unique
quarantine names, temporary-file cleanup after failed saves and locks, bounded
lock waiting with stale reclamation, snapshot option metadata, and CLI coverage
for the new flags. The slice 3 hardening suite adds metadata-type and duplicate
header rejection, uppercase checksum and missing-`source_hash` handling, invalid
snapshot option/filter shapes, backup rotation from revalidated captured
content, unique lock sessions, malformed-lock refusal, path aliases via dot
segments/symlinks, `--no-recover` fallback control, and count/round-trip checks
for delimited and Unicode input. The review round 3 suite adds source-integrity
checks (single module/entry point, unique function definitions, consistent
entry scripts), fail-closed parse-option type validation, `--count` parity with
full parsing and malformed/limit/delimiter error handling, structured render
failure results that do not guess from message prefixes, lock start-time and
symlink-detachment checks, explicit unkeyed-snapshot untrusted status, and
bounded-reader lone-CR/descriptor-cleanup edge cases.

## Redblue core limitations

- No `fsync`/`fdatasync`, so snapshot durability depends on OS writeback.
- No advisory file lock, compare-and-swap, conditional unlink, thread, async,
  timer, select, or poll API. `files.create_exclusive` prevents two fresh writers
  from creating a lock, but stale-lock reclamation still checks then deletes by
  path, so a race remains between the stale-owner check and deletion.
- No `O_NOFOLLOW`/`fstat` open flags or descriptor-relative unlink/CAS, and
  `files.read` buffers a whole payload while `files.next_line` allocates a
  single complete line; there is no handle `fstat` or raw byte-chunk reader.
  Bounded readers use `path.lstat`, `path.realpath`, and `path.same_file`
  before and after opening, fail closed when `/proc/self/fd` is unavailable,
  bind the opened handle only to a newly created matching `/proc/self/fd/N`
  entry (never a pre-existing descriptor), stream line-by-line from the
  descriptor path with a 200,000-line cap and per-line/aggregate byte caps,
  reconstruct uniform LF/CRLF/no-final-newline separator layouts from streamed
  lines and exact byte footprint without any whole-file raw read, and reject
  layouts with no uniform reconstruction as ambiguous/mixed (two-line
  CRLF-no-trailing versus LF-trailing ambiguity resolves deterministically to
  trailing LF); they verify regular-file kind, size, and post-read byte length.
  Open-time symlink/FIFO/device swaps, same-size in-place mutation
  after open, and allocation of an oversized single line remain
  `[BLOCKED_BY_CORE]` residuals. Lock deletion
  and stale reclamation use tombstone rename plus owner re-verification, with
  the check-to-rename race remaining documented.
- No native keyed MAC/HMAC API and no `process.environ` or bounded raw-chunk
  reader. Pure-Redblue HMAC-SHA256 keyed snapshots work when
  `CSV_INSPECTOR_SNAPSHOT_KEY` is set; `/proc/self/environ` is read through
  `files.open_lines`/`files.next_line` with 1 MiB/4096-entry caps, but core still
  allocates the environment's single long line before the app-level cap can
  reject an oversized environment. Unkeyed snapshots are explicitly untrusted.
- No process-spawn/mkfifo/mkdir/symlink API in the Redblue test harness, so
  true multi-process lock contention, FIFO-with-timeout, concurrent
  rename/symlink-swap, and grow-after-open races remain untested in-app and
  documented as `[BLOCKED_BY_CORE]`; writable test artifacts use unique
  UUID-suffixed per-test file paths with cleanup, while the read-only shared
  symlink fixture cannot be recreated per test without core symlink/mkdir APIs.
  In-app tests use in-process owner sessions, the existing symlink fixture,
  practical bounded-reader/descriptor-cleanup checks, and host shell runs for
  CLI exit status (`sys.exit` is used by the entry point; failures exit 1 and
  successful commands exit 0).
- No native keyed MAC/HMAC API or secure external key-management service;
  pure-Redblue keyed snapshots are available only when the caller provides
  `CSV_INSPECTOR_SNAPSHOT_KEY` in the process environment or uses explicit
  `*_with_key` API helpers.
- PID liveness uses Linux `/proc` and `/proc/<pid>/stat` start time; on
  platforms without `/proc` the lock treats owners as stale and cannot detect a
  live one.

These limitations are recorded in `docs/ledger/csv_inspector.md`.
