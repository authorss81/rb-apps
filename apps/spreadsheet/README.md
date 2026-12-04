# spreadsheet

A pure-Redblue spreadsheet with a sparse grid model, a topological formula
evaluator, a line-oriented terminal UI, and CSV import/export.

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
  truncation, and control-character sanitizing.
- CSV import/export with quoting for commas, quotes, and newlines, plus an
  option to export formulas instead of computed values.
- Line-oriented TUI for navigation, editing, importing, exporting, and
  rendering.

## Layout

- `src/spreadsheet.rb` — grid model, evaluator, renderer, TUI, and CLI.
- `src/main.rb` — entry point that calls `Spreadsheet.main(sys.argv())`.
- `modules/Spreadsheet.rb` and `src/modules/Spreadsheet.rb` — import links so
  `import Spreadsheet` resolves from the project root and from `src/`.
- `tests/spreadsheet_test.rb` — unit and integration coverage for references,
  tokenizing, evaluation, dependency ordering, cycles, functions, CSV,
  rendering, TUI state, and argument parsing.
- `redblue.manifest` / `rb.toml` — project metadata.

## Run

From `apps/spreadsheet`:

```sh
rb run src/spreadsheet.rb
rb run src/spreadsheet.rb data.csv
rb run src/spreadsheet.rb data.csv --interactive
rb run src/spreadsheet.rb --set 'A1=5' --set 'A2=6' --set 'A3==SUM(A1:A2)' --export out.csv
```

## CLI options

| Option | Description |
| --- | --- |
| `--interactive`, `-i` | Open the line-oriented TUI. |
| `--set REF=VALUE` | Set a cell before rendering or exporting. Repeatable. |
| `--export FILE` | Write the sheet to a CSV file. |
| `--width N` | Number of columns to render (default 6). |
| `--height N` | Number of rows to render (default 10). |
| `--help`, `-h` | Show usage. |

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

Supported functions: `SUM`, `AVERAGE`/`AVG`, `MIN`, `MAX`, `PRODUCT`,
`COUNT`, `COUNTA`, `ABS`, `ROUND`, `FLOOR`, `CEIL`/`CEILING`, `SQRT`,
`POWER`/`POW`, `MOD`, `LEN`, `UPPER`, `LOWER`, `TRIM`,
`CONCAT`/`CONCATENATE`, `LEFT`, `RIGHT`, `MID`, `AND`, `OR`, `NOT`, `IF`,
`IFERROR`, `ISBLANK`, `TRUE`, and `FALSE`.

Error values include `#DIV/0!`, `#VALUE!`, `#NUM!`, `#NAME?`, `#CYCLE!`, and
`#PARSE!`.

## TUI commands

```text
up / down / left / right    move one cell
move up|down|left|right N   move N cells
goto A1                     jump to a reference
set VALUE                   set the selected cell
clear                       clear the selected cell
import FILE                 replace the sheet from CSV
export FILE                 write the sheet to CSV
render                      show the current grid
help / ?                    show command help
quit / exit / q             leave the TUI
```

The Redblue core exposes line-oriented `input()`, so each TUI command is
followed by `Enter`.

## Test

From `apps/spreadsheet`:

```sh
rb test
```

The suite is deterministic and writes only temporary CSV files under `tests/`,
which it removes afterward.
