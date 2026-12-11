# app-xsv

Columnar CSV toolkit for selecting, slicing, searching, joining, indexing and
frequency tables. The implementation is pure Redblue and keeps every value as
text so quoting survives a round trip while per-column types are inferred.

## Usage

```sh
rb run src/app-xsv.rbl <command> [arguments] [options]
rb run src/app-xsv.rbl --help
```

Commands:

- `select <columns> <input.csv>` - names, 1-based numbers, ranges (`2-4`), open
  ranges (`2-`), descending ranges (`4-2`) and exclusions (`!name`).
- `slice <input.csv> [--start N] [--length N] [--index N|--row N]`.
- `search <pattern> <input.csv> [--column NAME] [--exact] [--ignore-case] [--invert-match]`.
- `join <key1> <left.csv> <key2> <right.csv> [--left|--right] [--no-case]`.
- `frequency <input.csv> [--column NAME|--select NAME] [--limit N] [--asc]`.
- `index <input.csv> [--index PATH] [--cap N]`.
- `headers <input.csv>` and `count <input.csv>`.

Global options: `-d/--delimiter CHAR`, `--no-headers`, `-o/--output PATH`,
`--index PATH`, `--no-index`, `--cap N` and `--help`.

## CSV behavior

- RFC-4180-style quoting with doubled quotes, embedded delimiters and embedded
  newlines.
- Custom single-character delimiters, UTF-8 BOM, CRLF and blank-line handling.
- Per-column type inference for `integer`, `number`, `boolean`, `text` and
  all-empty columns.
- Malformed rows, unterminated quotes and text after a closing quote return a
  non-zero CLI exit with a physical line-numbered diagnostic instead of a
  parser panic.

## Indexes

`index` writes a durable sidecar at `INPUT.csv.xsvidx` by default. The sidecar
records the source SHA-256 fingerprint, delimiter/header mode, schema, inferred
types and per-column frequency tables. `frequency` uses a complete sidecar
without parsing the CSV again. Stale indexes are ignored. Columns whose
frequency table was truncated by `--cap` keep a bounded top-frequency table,
which serves descending `--limit` queries; unlimited or ascending queries fall
back to a direct scan. Pass `--no-index` to force a direct scan or
`--index PATH` to choose a sidecar.

## Verification

```sh
cd apps/app-xsv && rb test
ops-core/verify.sh app-xsv target-repo
```
