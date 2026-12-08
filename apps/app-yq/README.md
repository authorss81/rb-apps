# app-yq

Multi-format YAML/JSON/XML query engine with jq-style expressions, in-place mutation, and atomic file rewrites.

## Features

- Parse YAML, JSON, and XML into a shared document model.
- Evaluate jq-style path expressions (including `[]`, wildcards, slices like `.[1:3]`, pipes, `select`, constructors, arithmetic/comparisons).
- Mutate documents with assignment/update operators (`=`, `|=`, `+=`, `-=`, `*=`, `/=`, `//=`) and `del(...)`.
- Process multi-document YAML/JSON streams independently; merge or overwrite streams with `--merge` / `--overwrite`.
- In-place edits (`-i`) via same-directory temp file + atomic rename; optional backups (`--backup`, `--backup-suffix`).
- Parse/evaluation errors include line/column diagnostics; missing pure paths return non-zero status.

## Usage

Run from `apps/app-yq`:

```sh
rb run src/app-yq.rb '.a.b' config.yaml
rb run src/app-yq.rb -o json '.items[].name' data.yaml
rb run src/app-yq.rb --input-format xml '.root.name' data.xml
rb run src/app-yq.rb -i '.a.b = 2' config.yaml
rb run src/app-yq.rb --merge '.' a.yaml b.yaml
rb run src/app-yq.rb -s 'length' docs.yaml
```

Options: `-i/--inplace`, `-o/--output-format`, `--input-format`, `-j/-y/-x`, `--merge`, `--overwrite`, `--backup`, `--backup-suffix`, `-r/--raw-output`, `-s/--slurp`, `-n/--null-input`, `-e/--exit-status`, `-N/--no-doc-separators`, `-h/--help`, `-V/--version`.

## Notes

- In-place writes copy the original to a temp file in the same directory before rename to preserve file mode where the platform copy does.
- XML is projected as records (`+@attr` for attributes, `+content` for mixed text); repeated child elements become lists.
- Redblue has no process-exit API; the CLI returns status in its result record and prints diagnostics to stderr.

## Development

```sh
rb test
```
