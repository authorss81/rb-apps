# app-miller

A streaming CSV/TSV/JSON record processor with chainable verbs. The
implementation is pure Redblue. Every table is a header list plus row lists, so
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

`FILE` may be omitted or `-` to read standard input.

## Verbs

- `cut -f a,b` keeps named columns, 1-based indexes, ranges (`2-4`, `2-`, `4-2`)
  and `*`. Repeated names and duplicate headers are preserved. `select` is an
  alias. `-x/--exclude` removes columns instead.
- `sort -f a,b` performs a stable multi-key sort. `-r/--reverse` reverses the
  comparison; `-n/--numeric` forces numeric comparison; numeric values are
  detected automatically when every non-empty key is a number. `--ignore-case`
  folds ASCII case for text keys.
- `put -e 'a = b + c'` evaluates assignments per record. Expressions support
  field names or `$name`, `+ - * / %` (including unary `+`/`-`), dotted string
  concatenation, parentheses, comparisons, `and`/`or`, boolean-to-number
  coercion in arithmetic, and `int`, `number`, `string`, `upper`, `lower`,
  `trim`, `length`, `abs`, `floor`, `ceil`, `round`, `concat`, `substr`,
  `replace`, `coalesce` and lazy `if`.

Multiple verbs are separated by `then`. Known verbs also start the next stage
when the current stage is complete. Global `--cut`, `--sort-by` and `--put`
aliases add a stage for simple invocations.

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

## CSV edge cases

- RFC-4180 quoting: delimiters, embedded newlines, CRLF and doubled quotes all
  round-trip.
- `--ragged=error` (default) rejects a width mismatch with the data record
  number and physical line. `--ragged=pad` pads short rows and rejects extra
  fields; `--ragged=truncate` pads short rows and drops extra fields.
- Unterminated quotes and text after a closing quote report the record and line
  instead of panicking.
- `-n/--no-headers` treats input as headerless and omits the output header;
  generated names are `column_1`, `column_2`, and so on.

## Streaming

`cut`, `select` and `put` walk rows once and do not copy the table unless a verb
changes its shape. Only `sort` buffers. The core runtime currently exposes
`files.read`/`files.lines`, which materialise the input file, so truly bounded
memory chunked I/O is recorded as `[BLOCKED_BY_CORE]` in
`docs/ledger/app-miller.md`. `--stream`/`--no-stream` are accepted so callers can
state their intent.

## Verification

```sh
cd apps/app-miller && rb test
ops-core/verify.sh app-miller ../target-repo
```
