# spreadsheet

A pure-Redblue spreadsheet with a sparse grid model, a topological formula
evaluator, a line-oriented terminal UI, CSV import/export, and a durable native
workbook format.

## Features

- Sparse grid of row/column cells with A1-style references (`A1`, `AA10`),
  absolute references (`$A$1`), and rectangular ranges (`A1:B10`).
- Formula parser with operator precedence, parentheses, unary signs,
  comparisons, concatenation, string literals, booleans, references, and
  function calls.
- Topological recalculation so forward references resolve and dependents update
  when their inputs change. Self references and dependency cycles become
  `#CYCLE!` without blocking unrelated formulas.
- Functions for aggregation, math, text, logic, and error handling.
- Deterministic rendering with cursor highlighting, scrolling, column sizing,
  truncation, and control-character sanitizing (including ESC/C0/C1 bytes).
- CSV import/export with quoting for commas, quotes, and newlines, plus an
  option to export formulas instead of computed values. Text values that begin
  with spreadsheet-formula prefixes (`=`, `+`, `-`, `@`, tab, CR, LF) after
  optional leading whitespace are neutralized on export to reduce CSV
  formula-injection risk. Imports strip a UTF-8 BOM, tolerate CRLF rows, and
  reject payloads above the size cap before parsing.
- CLI validation rejects conflicting inputs, including a CSV path combined with
  `--load`, `--recover` without `--load`, `--backup` without `--save`,
  `--expect-integrity` without `--save`, and input/save/export paths that alias
  the same file after normalization. `--` ends option parsing so paths that
  begin with `-` remain usable, and `--width`/`--height` reject non-integer,
  non-positive, blank, or out-of-range values instead of silently falling back.
- `--verify` validates a workbook or CSV, prints dimensions, used range, cell
  count, and (for workbooks) the integrity hash, then exits without writing.
- Optimistic concurrency: `--expect-integrity HASH` refuses to save when the
  target workbook changed since it was loaded, and the same check is available
  through `save_workbook_checked` and `save_workbook_locked`.
- Numeric literals and arithmetic that overflow the core numeric range become
  `#NUM!` instead of crashing evaluation; division or modulo by zero becomes
  `#DIV/0!`, and absurd `ROUND` digit counts are clamped.
- Native JSON workbooks with formula-preserving inputs, deterministic cell
  ordering, a SHA-256 integrity hash for corruption detection (not tamper
  resistance), atomic replacement, backups, and corruption recovery. Integrity
  reads recompute and verify the hash instead of trusting only the stored
  field, so a workbook whose contents changed under a stale hash is rejected
  before an optimistic save can overwrite it.
- Single-writer locking with live-owner detection, stale-lock reclamation, and
  session-token release verification, so concurrent saves cannot silently
  overwrite each other and a process cannot delete a lock it no longer owns.
  Release fails closed for unreadable locks or payloads without a valid owner
  pid, while acquisitions still reclaim provably stale locks.
- Line-oriented TUI for navigation, editing, workbook save/load/recover,
  CSV import/export, and rendering.

## Layout

- `src/spreadsheet.rb` — grid model, evaluator, renderer, TUI, and CLI.
- `src/spreadsheet.rbl` — canonical Redblue entry point that calls
  `Spreadsheet.main(sys.argv())`.
- `src/main.rb` — legacy entry point that calls `Spreadsheet.main(sys.argv())`.
- `modules/Spreadsheet.rb` and `src/modules/Spreadsheet.rb` — import links so
  `import Spreadsheet` resolves from the project root and from `src/`.
- `tests/spreadsheet_test.rb` — unit and integration coverage for references,
  tokenizing, evaluation, dependency ordering, cycles, functions, CSV,
  rendering, TUI state, and argument parsing.
- `tests/spreadsheet_hardening_test.rb` — persistence, integrity, recovery,
  backup, lock, atomic-write, CSV-status, and CLI edge-case coverage.
- `tests/spreadsheet_slice3_test.rb` — Slice 3 coverage for CLI conflict
  validation, normalized path aliases, CSV BOM/CRLF/size limits, cell and
  formula caps, TUI clamping, and lock release after a failed save.
- `tests/spreadsheet_slice4_test.rb` — Slice 4 coverage for numeric overflow
  and division-by-zero errors, oversized references, bare-range values,
  newline injection, export area caps, stale/oversized/special lock paths, and
  long dependency chains.
- `tests/spreadsheet_slice3_persistence_test.rbl` — persistence and
  concurrency hardening coverage for integrity validation, optimistic saves,
  session-token lock release, recovery integrity, `--verify`, end-of-options
  parsing, TUI workbook commands, and whitespace-prefixed CSV injection.
- `tests/spreadsheet_slice4_hardening_test.rbl` — Slice 4 follow-up coverage for
  directional rounding, median, type predicates, content-verified integrity
  reads, fail-closed lock release, malformed expected hashes, missing-primary
  backup diagnostics, and bounded CLI dimensions. Its `.rb` mirror keeps
  default `rb test` discovery complete.
- `redblue.manifest` / `rb.toml` — project metadata.

## Run

From `apps/spreadsheet`:

```sh
rb run src/main.rb
rb run src/main.rb data.csv
rb run src/main.rb data.csv --interactive
rb run src/main.rb --set 'A1=5' --set 'A2=6' --set 'A3==SUM(A1:A2)' --export out.csv
rb run src/main.rb data.csv --set 'C2==A2*B2' --save book.json --backup
rb run src/main.rb --load book.json --recover --export out.csv
rb run src/main.rb --load book.json --verify
rb run src/main.rb --load book.json --save next.json --expect-integrity 'sha256:...'
```

## CLI options

| Option | Description |
| --- | --- |
| `--interactive`, `-i` | Open the line-oriented TUI. |
| `--set REF=VALUE` | Set a cell before rendering or exporting. Repeatable. |
| `--export FILE` | Write the sheet to a CSV file atomically. |
| `--load FILE` | Load a native workbook instead of a CSV file. |
| `--save FILE` | Save a native workbook atomically. |
| `--backup` | Keep the previous workbook as `FILE.bak` when saving. |
| `--recover` | Quarantine a corrupt workbook and restore it from `FILE.bak`. |
| `--expect-integrity H` | Refuse to save unless the workbook hash still matches `H`. |
| `--verify` | Validate the input and print a summary without writing. |
| `--width N` | Number of columns to render (default 6). |
| `--height N` | Number of rows to render (default 10). |
| `--` | Treat all remaining arguments as paths. |
| `--version`, `-V` | Show the spreadsheet version. |
| `--help`, `-h` | Show usage. |

## Persistence and recovery

Native workbooks are JSON documents with a format marker, version, sheet name,
dimensions, sorted cell inputs, and a `sha256:` integrity hash. The hash is
used for accidental-corruption detection only; it is not a keyed MAC. Saves
write to a unique temporary file and rename it into place, so a crash cannot
leave a partially written workbook. `--save --backup` validates the existing
primary before copying it to `FILE.bak`, so a corrupt primary does not replace
the last good backup.

`--load --recover` classifies missing, empty, malformed, schema-invalid,
unsupported-version, and integrity-mismatched files. A recoverable corrupt file
is moved aside as `FILE.corrupt.<timestamp>` and the backup is validated before
it replaces the primary file. Missing primaries are restored from a valid
backup when one exists, and a missing primary with an unusable backup reports
both the missing primary and the backup failure.

Workbook and CSV reads reject directories/special device paths and enforce size
limits. Native saves take a `FILE.lock` file containing the process id,
session, and timestamp. A lock held by a live process is never stolen, but
locks with an ancient epoch, dead owners, unreadable payloads, or payloads
larger than `MAX_LOCK_BYTES` are reclaimed automatically. The lock is always
released after the save, even when writing fails, and release verifies the
recorded session token so a process cannot delete a lock that a replacement
owner created.

Loads expose the workbook integrity hash. Passing that hash back through
`--expect-integrity` (or the `expected_integrity` save option) implements
optimistic concurrency: if another writer changed the file between load and
save, the save is refused with a conflict instead of overwriting newer data.
Malformed integrity fields are classified as `integrity` failures, expected
hashes are shape-checked before a write is attempted, and workbook reads
recompute the same hash as the writer so stale-hash tampering is a conflict.

## Formulas

Formulas start with `=`. Examples:

```text
=A1+B1
=SUM(A1:A10)
=AVERAGE(B1:B4)
=IF(C1>0, "yes", "no")
=ROUND(A1*B1, 2)
=CONCAT(A1, " - ", B1)
```

Supported functions: `SUM`, `AVERAGE`/`AVG`, `MIN`, `MAX`, `MEDIAN`,
`PRODUCT`, `COUNT`, `COUNTA`, `ABS`, `ROUND`, `ROUNDUP`, `ROUNDDOWN`,
`FLOOR`, `CEIL`/`CEILING`, `SQRT`, `POWER`/`POW`, `MOD`, `LEN`, `UPPER`,
`LOWER`, `TRIM`, `CONCAT`/`CONCATENATE`, `LEFT`, `RIGHT`, `MID`, `AND`, `OR`,
`NOT`, `IF`, `IFERROR`, `ISBLANK`, `ISNUMBER`, `ISTEXT`, `ISERROR`, `TRUE`,
and `FALSE`.

Error values include `#DIV/0!`, `#VALUE!`, `#NUM!`, `#NAME?`, `#CYCLE!`, and
`#PARSE!`.

## TUI commands

```text
up / down / left / right    move one cell
move up|down|left|right N   move N cells
goto A1                     jump to a reference
set VALUE                   set the selected cell
clear                       clear the selected cell
load FILE                   load a native workbook
recover FILE                quarantine a corrupt workbook and restore its backup
save FILE [backup]          save a native workbook atomically
import FILE                 replace the sheet from CSV
export FILE                 write the sheet to CSV
render                      show the current grid
help / ?                    show command help
quit / exit / q             leave the TUI
```

The Redblue core exposes line-oriented `input()`, so each TUI command is
followed by `Enter`. `goto` clamps references outside the sheet to the nearest
valid cell, and negative move counts are rejected instead of reversing
direction.

## Test

From `apps/spreadsheet`:

```sh
rb test
```

The suite is deterministic and writes only temporary workbook, CSV, backup, and
lock files under `tests/`, which it removes afterward.
