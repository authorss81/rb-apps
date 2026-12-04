# csv_inspector

Inspect CSV files from the command line: select columns, filter rows, sort, limit output, and print per-column statistics.

## Usage

```sh
rb run src/main.rb <file.csv> [options]
```

## Options

| Option | Description |
| --- | --- |
| `--columns a,b` | Show only the named columns. |
| `--filter col op val` | Keep rows where `col` matches `op` and `val`. Repeatable. |
| `--sort col` | Sort rows by `col`. |
| `--desc` | Sort descending. |
| `--asc` | Sort ascending. |
| `--limit n` | Show at most `n` rows. |
| `--stats` | Append a statistics summary. |
| `--max-width n` | Cap each rendered column width (minimum 4). |
| `--help` | Print usage. |

Supported filter operators: `equals`, `not equals`, `contains`, `starts with`, `ends with`, `greater than`, `less than`, `greater than or equal to`, `less than or equal to`, `empty`, `not empty`.

## Examples

```sh
rb run src/main.rb people.csv --columns name,age --sort age --desc --limit 5
rb run src/main.rb people.csv --filter city equals Paris --stats
rb run src/main.rb people.csv --filter age ">" 30 --max-width 12
```

## Tests

Run from this directory:

```sh
rb test tests/csv_inspector_test.rb
```
