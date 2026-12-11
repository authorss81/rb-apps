# app-ripgrep

A pure-Redblue recursive search tool inspired by `ripgrep`. It walks files and
directories, applies gitignore-aware filtering, matches regular expressions
with smart-case handling, and prints deterministic, optionally context-decorated
results.

The implementation lives in `src/modules/ripgrep_core.rbl` and uses only the
Redblue path, file, byte, text, regex, list, and collection APIs. Match scanning
is kept separate from output assembly: each file produces an ordered scan
result, and the assembler can sort those results by path and offset before
rendering rows.

## Features

- Recursive regex search with `--fixed-strings`, `--word-regexp`,
  `--ignore-case`, `--case-sensitive`, and smart-case defaults.
- Gitignore-aware traversal for `.gitignore`, `.ignore`, `.rgignore`, and
  repository `.git/info/exclude` entries, including nested rules, anchored
  patterns, directory-only rules, and negations.
- `--hidden`, `--no-ignore`, `--no-ignore-vcs`, `--glob`, `--max-depth`, and
  deterministic `--sort path` traversal.
- Context output with overlapping groups merged and a `--` separator between
  distant groups.
- Binary detection for NUL bytes and excessive control characters. Binary files
  are skipped by default, reported with `--binary`, and searched in text mode
  with `--text`.
- CRLF-aware line splitting; returned text never retains the trailing carriage
  return and offsets point at the start of each logical line.
- `--max-count` stops scanning each file after the requested number of matching
  lines. `--files-with-matches` stops at the first match in each file.
- Bounded cooperative worker planning with stable batches; sorted output is
  byte-identical for different `--threads` values.
- Per-path diagnostics for missing or unreadable roots while sibling matches are
  still returned.

## Usage

From `apps/app-ripgrep`:

```sh
rb run src/app-ripgrep.rbl target .
rb run src/app-ripgrep.rbl --sort path --threads 4 'Alpha|beta' tests/fixtures/tree
rb run src/app-ripgrep.rbl -C 2 --hidden 'func\s+' src
rb run src/app-ripgrep.rbl --glob '*.{rb,rbl}' --glob '!vendor/**' 'TODO' .
rb run src/app-ripgrep.rbl -l --sort path 'pattern' .
rb run src/app-ripgrep.rbl --max-count 1 -n 'error' logs
```

The first positional argument is the pattern unless `--regexp`/`-e` is used.
Remaining positionals are search paths and default to `.`.

## Options

| Option | Description |
| --- | --- |
| `-i, --ignore-case` | Always ignore case. |
| `-s, --case-sensitive` | Never ignore case. |
| `-S, --smart-case` | Ignore case unless the pattern contains uppercase letters. |
| `-F, --fixed-strings` | Treat the pattern as a literal string. |
| `-w, --word-regexp` | Require word boundaries around the match. |
| `-e, --regexp PATTERN` | Provide the pattern explicitly. |
| `--hidden` | Include hidden files and directories. |
| `--no-ignore` | Do not read ignore files. |
| `--no-ignore-vcs` | Ignore `.gitignore` but keep `.ignore` and `.rgignore`. |
| `-g, --glob GLOB` | Include or exclude files; prefix with `!` to exclude. |
| `--max-depth N` | Limit directory descent. |
| `-m, --max-count N` | Stop each file after N matching lines. |
| `-l, --files-with-matches` | Print only files containing a match. |
| `--files-without-match` | Print only files without a match. |
| `-c, --count` | Print a per-file match count. |
| `-A, --after-context N` | Print N trailing context lines. |
| `-B, --before-context N` | Print N leading context lines. |
| `-C, --context N` | Print N lines before and after. |
| `-n, --no-line-number` | Toggle line-number prefixes. |
| `--heading` | Group matches under their file path. |
| `--sort path` | Emit deterministic path/offset order. |
| `-j, --threads N` | Set the cooperative worker count (1-256). |
| `-q, --quiet` | Stop after the first match. |
| `--binary` | Report binary files instead of searching them. |
| `-a, --text` | Search binary files as text. |
| `-h, --help` | Show help. |
| `-V, --version` | Show the version. |

## Testing

```sh
rb test tests/app-ripgrep_test.rbl
```

The tests cover argument parsing, smart case, ignore rules, globs, CRLF and
invalid UTF-8 handling, binary modes, max-count short-circuits, context merging,
worker-count stability, missing/unreadable directories, and ordered output.

## Core limitations

See `docs/ledger/app-ripgrep.md`. The current Redblue runtime has no public
byte-oriented file-read primitive, so invalid UTF-8 files are classified as
binary; `--text` reports a decode error instead of decoding replacement bytes.
Native OS threads are also unavailable, so worker counts drive deterministic
cooperative batching rather than parallel threads.
