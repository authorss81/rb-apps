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
- CSV import/export with quoting for delimiters, quotes, and newlines, plus an
  option to export formulas instead of computed values. The delimiter is
  configurable through `--delimiter` (for example `;`, `|`, or tab) and through
  the TUI `delimiter` argument; both paths use the same RFC-4180-style quoting,
  BOM stripping, and CRLF handling as the default comma format. Text values
  that begin with spreadsheet-formula prefixes (`=`, `+`, `-`, `@`, tab, CR, LF)
  after optional leading whitespace or Unicode bidi/format controls
  (U+061C, U+180E, U+200B–U+200F, U+2028–U+202E, U+2060–U+206F, U+FEFF,
  U+FFF9–U+FFFB, tag characters) are neutralized on export to reduce CSV
  formula-injection risk, and rendered/status/terminal output replaces those
  controls with spaces while preserving line breaks. Imports strip a UTF-8 BOM,
  tolerate CRLF rows, and reject payloads above the size cap before parsing.
- CLI validation rejects conflicting inputs, including a CSV path combined with
  `--load`, `--recover` without `--load`, `--backup` without `--save`,
  `--expect-integrity` without `--save`, and input/save/export paths that alias
  the same file after normalization. `--` ends option parsing so paths that
  begin with `-` remain usable, and `--width`/`--height` reject non-integer,
  non-positive, blank, or out-of-range values instead of silently falling back.
  `--delimiter` must be exactly one safe character, is rejected for quotes and
  line breaks, and requires a CSV input or `--export`. Blank paths supplied to
  `--load`, `--save`, or `--export` (including `--option=` forms) are rejected
  during argument parsing instead of failing later during I/O.
  `--verify` is read-only, so it is rejected when combined with mutating options
  such as `--save`, `--export`, `--backup`, `--recover`, `--set`,
  `--sheet-name`, `--interactive`, or `--expect-integrity`.
- `--verify` validates a workbook or CSV, prints dimensions, used range, cell
  count, and (for workbooks) the integrity hash, then exits without writing. The
  same summary is available inside the TUI through `verify FILE`.
- Optimistic concurrency: `--expect-integrity HASH` refuses to save when the
  target workbook changed since it was loaded, and the same check is available
  through `save_workbook_checked`, `save_workbook_locked`, and the TUI
  `save FILE [backup] [expect HASH] [timeout N]` form. Every lock release
  requires the owning session token and re-verifies the owner before deletion;
  unauthenticated `release_workbook_lock` fails closed, and non-`/proc`
  fallback PIDs are stable per process instead of a shared sentinel. The TUI
  save timeout uses the same 0–60 second bound as `--lock-timeout`, and unknown
  save, import, or export options are rejected instead of being silently
  ignored.
- Numeric literals and arithmetic that overflow the core numeric range become
  `#NUM!` instead of crashing evaluation; division or modulo by zero becomes
  `#DIV/0!`, and extreme `ROUND` digit counts preserve large finite magnitudes
  (for example `ROUND(1e308,-20)` stays `1e308`) while returning `0` or `#NUM!`
  for directional overflows. Formula-produced text and rendered output enforce
  byte budgets (`MAX_FORMULA_TEXT_BYTES` / `MAX_RENDER_BYTES`) so concatenations
  and oversized render requests fail or cap deterministically.
- Native JSON workbooks with formula-preserving inputs, deterministic cell
  ordering, a SHA-256 integrity hash strictly for accidental-corruption
  detection (unkeyed and not tamper resistance; keyed HMAC/signature APIs are
  unavailable), atomic replacement, backups, and corruption recovery. Integrity
  reads recompute and verify the hash instead of trusting only the stored
  field, so a workbook whose contents changed under a stale hash is rejected
  before an optimistic save can overwrite it. Every atomic write is read back
  and compared with the requested text, so a short or corrupted write is
  reported instead of being accepted as durable. Before serializing, saves
  validate the sheet's declared dimensions, cell coordinates, cell input types,
  and duplicate-cell keys, so an inconsistent in-memory sheet cannot replace a
  good workbook with an unloadable file.
- Worksheet names are validated on save and load (non-blank, bounded length,
  no line breaks), and `--sheet-name` or the TUI `name` command can rename a
  sheet before it is persisted.
- Single-writer locking with live-owner detection, stale-lock reclamation, and
  session-token release verification, so concurrent saves cannot silently
  overwrite each other and a process cannot delete a lock it no longer owns.
  Release fails closed for unreadable locks or payloads without a valid owner
  pid, while acquisitions still reclaim provably stale locks. `--lock-timeout`
  optionally waits for a live owner to release instead of failing immediately;
  non-retryable lock errors such as a directory or special-file lock path fail
  fast instead of spinning until the timeout. Session tokens include the
  process id, epoch seconds, and nanoseconds, so successive saves in the same
  second cannot collide. Lock payloads include a heartbeat timestamp and, when
  Linux `/proc` is available, a process start marker to detect PID reuse; a
  same-PID acquisition with a different session token is refused instead of
  hijacking the live lock; release requires and rechecks the session token
  before deleting. On hosts without `/proc`, a stable per-process random
  fallback PID (never the shared sentinel `1`) is used, PID liveness is
  conservative, and staleness falls back to the heartbeat/epoch. Non-ASCII
  references are rejected before ASCII slicing, and integrity/session digest
  comparisons avoid early-exit string equality.
- CSV parsing uses a linear offset-based scanner with a per-field cap, so
  long quoted fields, CRLF rows, malformed quotes, and wide files are handled
  deterministically without quadratic re-slicing. Atomic writes cap rollback and
  verification reads after `files.read` returns (true stat-first streaming is
  blocked by core), and the topological graph builder uses a linear Kahn pass
  instead of repeatedly re-sorting remaining keys.
- CSV export can emit formula text with `--export-formulas` (or the TUI
  `export FILE formulas` form) while still neutralizing formula-injection
  prefixes.
- Line-oriented TUI for navigation, editing, naming, workbook
  save/load/recover/verify, CSV import/export, and rendering.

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
- `tests/spreadsheet_slice2_hardening_test.rbl` — Slice 2 hardening coverage for
  atomic-write read-back, sheet-name validation, formula-preserving CSV export,
  bounded lock waits with stale-lock reclamation, and the new CLI/TUI flags.
- `tests/spreadsheet_slice2_edge_test.rbl` — Slice 2 follow-up coverage for
  save-time sheet structure validation, BOM-preserving loads, multiline quoted
  CSV round trips, and read-only `--verify` option conflicts.
- `tests/spreadsheet_slice2_csv_dialect_test.rbl` — Slice 2 hardening coverage
  for configurable CSV delimiters: delimiter validation, quoted/CRLF/BOM
  parsing, tab and semicolon round trips, atomic file exports, CLI parsing
  conflicts, and TUI import/export with a delimiter argument.
- `tests/spreadsheet_slice2_hardening_cli_test.rbl` — Slice 2 follow-up coverage
  for non-retryable lock waits, unique nanosecond session tokens, the TUI
  `verify` command, and TUI `save ... expect HASH` optimistic concurrency.
- `tests/spreadsheet_slice2_cli_completeness_test.rbl` — Slice 2 CLI-completeness
  coverage for blank option paths, strict TUI save/import/export option parsing,
  and TUI save timeouts.
- `tests/spreadsheet_slice2_resilience_edge_test.rbl` — Slice 2 resilience
  coverage for CSV parser/quoting edge cases, inline payload caps, malformed
  rounding and move arguments, trimmed integrity hashes, recovery diagnostics,
  stale-lock classification, and workbook shape/helper validation.
- `tests/spreadsheet_slice2_edge_helpers_test.rbl` — Slice 2 helper-edge
  coverage for malformed CSV diagnostics, Unicode/control codepoint
  classification, safe and formula import modes, export status failures,
  literal workbook persistence, work budgets, range bounds, and display or
  strict-integer argument helpers.
- `tests/spreadsheet_slice5_review_hardening_test.rbl` — Slice 5 review
  hardening coverage for bounded atomic-write reads, non-ASCII reference
  rejection, linear wide CSV parsing and field caps, same-PID session-lock
  hijack prevention, PID-reuse and heartbeat staleness, locked compare-and-swap
  conflicts, and special-tree rejection.
- `tests/spreadsheet_slice2_final_edge_test.rbl` — final edge-case coverage for
  helper boundaries, malformed tokenizer inputs, negative drop counts, UTF-8
  codepoint slicing on multi-character text, duplicate cell updates, RPN budget
  exhaustion, literal/CSV modes, workbook read/restore failures, and render
  column clamping.
- `tests/spreadsheet_slice17_uncovered_public_edge_test.rbl` — final edge-case coverage for uncovered public helpers: deque chunk conversion, CSV text builder chunk flattening, numeric literal classification, budgeted strings, frame flags, shunting-yard budgets, formula result byte accounting, and lock/guard unlink and guarded quarantine behavior.
- `redblue.manifest` / `rb.toml` — project metadata.

## Run

From `apps/spreadsheet`:

```sh
rb run src/main.rb
rb run src/main.rb data.csv
rb run src/main.rb data.csv --interactive
rb run src/main.rb --set 'A1=5' --set 'A2=6' --set 'A3==SUM(A1:A2)' --export out.csv
rb run src/main.rb data.csv --set 'C2==A2*B2' --save book.json --backup
rb run src/main.rb data.csv --delimiter ';' --export out.csv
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
| `--export-formulas` | Export formula text instead of computed values. |
| `--delimiter CHAR` | CSV delimiter for import and export (default `,`). |
| `--sheet-name NAME` | Set the worksheet name before saving or rendering. |
| `--load FILE` | Load a native workbook instead of a CSV file. |
| `--save FILE` | Save a native workbook atomically. |
| `--backup` | Keep the previous workbook as `FILE.bak` when saving. |
| `--lock-timeout N` | Wait up to `N` seconds (0–60) for a live save lock. |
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
name TEXT                   rename the worksheet
load FILE                   load a native workbook
recover FILE                quarantine a corrupt workbook and restore its backup
verify FILE                 validate a workbook and report its summary
save FILE [backup] [expect HASH] [timeout N] save a native workbook atomically
import FILE [delimiter CHAR]                 replace the sheet from CSV
export FILE [formulas] [delimiter CHAR]      write the sheet to CSV
render                      show the current grid
help / ?                    show command help
quit / exit / q             leave the TUI
```

The Redblue core exposes line-oriented `input()`, so each TUI command is
followed by `Enter`. Save, import, and export option words are validated
strictly; an unrecognized option reports an error instead of being ignored. `goto` clamps references outside the sheet to the nearest
valid cell, and negative move counts are rejected instead of reversing
direction. An empty line or end-of-input exits the loop cleanly instead of
spinning on a non-interactive stdin.

## Test

From `apps/spreadsheet`:

```sh
rb test
```

The suite is deterministic and writes only temporary workbook, CSV, backup, and
lock files under `tests/`, which it removes afterward.
