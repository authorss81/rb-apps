# csv_inspector

Inspect CSV files from the command line: select columns, filter rows, sort,
limit output, deduplicate, and print per-column statistics. The Slice 2
hardening adds delimiter detection, lenient/strict parsing, JSON and CSV output,
crash-safe snapshots, a cooperative single-writer lock, and edge-case tests.

## Usage

```sh
rb run src/main.rb <file.csv> [options]
rb run src/main.rb --load snapshot.json [options]
```

Options accept both `--flag value` and `--flag=value` forms, and a snapshot can
be loaded without a CSV path. Use `--` before a filename that starts with `-`.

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
| `--max-width n` | Cap each rendered column width (minimum 4). |
| `--delimiter c` | `auto` (default), `comma`, `tab`, `semicolon`, `pipe`, or a single character. |
| `--no-header` | Treat the first record as data and generate `column_1`, `column_2`, ... headers. |
| `--output text\|json\|csv` | Select the output format. `--json` and `--csv` are aliases. |
| `--sanitize-csv` | Prefix spreadsheet formula cells (`=`, `+`, `-`, `@`, tab, carriage return) with an apostrophe on CSV export. |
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
endings, handles quoted delimiters, escaped quotes (`""`), and embedded newlines,
and skips blank records. Headers are trimmed; blank and duplicate headers are
normalized to unique names such as `column_1` and `name_2`. Ragged rows are
padded to the widest record. `--strict` turns a ragged row into a descriptive
failure; lenient mode collects the same diagnostics and continues. `--errors`
prints those diagnostics. Display text replaces C0 controls (including ESC and
BEL), DEL, C1 controls, bidirectional overrides, and other separator characters
with a space or drops them so terminal escape sequences cannot reach the
terminal; CSV output quotes fields and optionally neutralizes spreadsheet
formulas with `--sanitize-csv`.

`--delimiter auto` scores comma, semicolon, tab, and pipe candidates on the first
50 non-blank records, preferring the delimiter that produces the most multi-field
records and the widest consistent shape, so a ragged comma file is not mistaken
for a single-column file.

## Snapshots and persistence

`--save FILE` normalizes the table to a rectangular text shape, serializes it as
JSON, prefixes it with a SHA-256 checksum, writes a unique temporary file (PID,
time, and counter), and renames it over `FILE`. Before replacing an existing
snapshot, the previous content is copied to `FILE.bak` through its own unique
temporary file only when the existing main file is itself a valid snapshot, so a
corrupt main file cannot overwrite the last known-good backup. `--no-backup`
keeps an existing backup untouched, and a failed save removes its temporary
files instead of leaving debris. The writer never reuses a fixed `FILE.tmp`
name, so a planted symlink at that name is not followed, and an existing
candidate path is skipped rather than overwritten.

On load, the checksum, version, application name, table shape, metadata types,
`source_hash`, and trailing-data rules are validated. headers must be unique,
non-blank text; `saved_at`, `source`, `delimiter`, and `app_version` must be text
when present; `has_header` must be a boolean; `options` must be an object; and a
`source_hash` must be a 64-character hexadecimal digest. Every row must be a list
of text cells whose width matches the header count, a zero-column table cannot
carry rows, and rows that are not rectangular are rejected before rendering. If
the main file is corrupt, it is quarantined as `FILE.corrupt.<epoch>` (with
nanosecond and counter suffixes when that name is already taken), `FILE.bak` is
tried, and a warning is printed when the backup is used. A missing main file also
falls back to `FILE.bak`. `--no-recover` disables both fallback and quarantine so
an operator can inspect the damaged file, and the default `--recover` restores
the old behavior. Only files that look like snapshots (64 hex characters, a
space, and a snapshot-shaped body) are quarantined; `--load` never renames an
arbitrary non-snapshot file. Snapshots preserve headers, rows, source path,
delimiter, header mode, and a JSON summary of the options used to create them.
The checksum is an unkeyed SHA-256: it detects accidental corruption but not
deliberate forgery (see the ledger).

Because Redblue exposes no `fsync`, the final rename is atomic with respect to
other processes but cannot be forced to stable storage before the command
returns; power-loss durability depends on the operating system's writeback
policy.

## Concurrency

Saving uses a cooperative single-writer lock (default `SNAPSHOT.lock`). The lock
records the owner PID, session, start time, application, and version. A second
writer fails with a clear diagnostic while the owner is alive; a stale owner is
reclaimed. `--lock FILE` overrides the path and `--no-lock` disables locking.
`--lock-timeout` and `--lock-poll` retry acquisition for a bounded time before
reporting the live owner. The lock path must not alias the snapshot, its `.bak`,
or the input/source path, and a failed release prints a warning. Lock files are
written through a unique temporary file and renamed into place; a failed lock or
snapshot rename removes its temporary file.

Redblue has no advisory file lock, atomic exclusive-create, thread, or select
API, so a race remains between the stale-owner check and the rename. The
limitation is tracked as `[BLOCKED_BY_CORE]` in `docs/ledger/csv_inspector.md`.

## Statistics

For every column the stats table reports total, present, and missing values,
numeric count, distinct count, minimum, maximum, sum, mean, median, population
variance, population standard deviation, and the most common value. Numeric text
accepts signs, decimals, leading zeros, and scientific notation. Values such as
`NaN` and `Infinity` are counted as present text but not as numbers. Very large
finite magnitudes (above roughly `1e150`) use a scaled computation so `sum`,
`mean`, median, and dispersion do not overflow; if even the scaled sum is not
representable, that field is reported as missing rather than crashing.

## Tests

Run from this directory:

```sh
rb test
```

The original suite covers parsing, normalization, column selection, filtering,
sorting, stats, rendering, argument parsing, and file loading. The hardening
suite adds delimiter detection, quoted delimiters, CR/CRLF/BOM handling,
lenient/strict ragged rows, numeric edge cases, transform composition, CSV/JSON
output round trips, snapshot save/load/backup/quarantine/version rejection,
cooperative lock contention and stale reclamation, CLI equals forms, and
end-to-end command runs. The regression suite adds overflow stats, 500 duplicate
headers, 3,000-row sorting, 30,000-row unique reduction, whole-row separator
collisions, space delimiters, fractional limits, non-text parsing, formula
sanitization, non-snapshot load preservation, symlinked temp resistance, lock
aliasing rejection, source-hash verification, and output assertions for CLI
paths. The slice 3 suite adds snapshot normalization and rectangular-shape
validation, last-known-good backup preservation, `--no-backup` behavior, unique
quarantine names, temporary-file cleanup after failed saves and locks, bounded
lock waiting with stale reclamation, snapshot option metadata, and CLI coverage
for the new flags. The slice 3 hardening suite adds metadata-type and duplicate
header rejection, `--no-recover` fallback control, session-aware lock release,
and count/round-trip checks for delimited and Unicode input.

## Redblue core limitations

- No `fsync`/`fdatasync`, so snapshot durability depends on OS writeback.
- No advisory file lock, atomic exclusive-create, thread, async, timer, select,
  or poll API, so the lock is cooperative and recovery runs synchronously.
- No process-exit/status API, so failures print `Error: ...` and return
  `{ok: no}` from `run_cli` but the process still exits 0.
- No `lstat`, `readlink`, `realpath`, or atomic exclusive-create (`O_EXCL`) API,
  so snapshot temp names are unpredictable and existing paths are skipped but a
  race remains between the existence check and the write.
- No keyed MAC/HMAC API, so snapshot checksums detect corruption but not forgery.
- PID liveness uses Linux `/proc`; on platforms without `/proc` the lock treats
  owners as stale and cannot detect a live one.

These limitations are recorded in `docs/ledger/csv_inspector.md`.
