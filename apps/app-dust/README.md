# app-dust

A pure-Redblue disk usage analyzer with a tree view, configurable depth
limits, and proportional size bars. It walks one or more paths, totals the
apparent size of every file, and renders the result as a readable tree.

The design is inspired by the `du` + tree style of tools such as dust. Each
directory's size is the sum of its descendants, every file is counted once,
and a depth limit only changes what is displayed, not the totals. Children are
sorted by size by default, so the largest consumers appear first.

## Features

- Recursive directory walk with aggregated file, directory, and byte totals.
- Tree view with ASCII branch connectors and a depth limit.
- Proportional size bars relative to each root's total.
- Human-readable binary sizes from bytes through exabytes.
- Hidden-file, exclude, directory-only, and minimum-size filters.
- Sort by size, file count, or name in either direction.
- JSON output for scripts and dashboards.
- Deterministic tests with a fixed fixture tree.

## Usage

From `apps/app-dust`:

```sh
rb run src/app-dust.rb
rb run src/app-dust.rb tests/fixtures/tree
rb run src/app-dust.rb --depth=2 src tests
rb run src/app-dust.rb --hidden --sort=name tests/fixtures/tree
rb run src/app-dust.rb --exclude=node_modules,dist .
rb run src/app-dust.rb --json --depth=1 .
```

Run from the application directory, or use the full path to the entry file.
Paths default to the current directory. Unknown options, missing values, and
invalid values are reported as errors and stop the run instead of being
silently ignored or treated as a path; use `--` before a target whose name
starts with `-`.

## Options

| Option | Description |
| --- | --- |
| `-d, --depth N` | Show at most N levels below each root. `0` means unlimited. Default `3`. |
| `-a, --hidden, --all` | Include hidden files and directories. |
| `-e, --exclude LIST` | Skip comma-separated names or path fragments. |
| `--dirs-only` | Show directories only. Totals still include files. |
| `--min-size N` | Hide entries smaller than N bytes. Totals are unchanged. |
| `--sort FIELD` | Sort by `size`, `files`, or `name`. Default `size`. |
| `--asc`, `--desc` | Choose ascending or descending order. |
| `--bar-width N` | Size bar width in characters. `0` hides the bar. Default `10`. |
| `--no-bars` | Hide size bars. |
| `--json` | Print the report as JSON instead of a text tree. |
| `-h, --help` | Show help text. |
| `-V, --version` | Show the version. |

Depth counts levels below the root. With `--depth=1` the root and its direct
children are shown; with `--depth=2` grandchildren are shown as well. A depth
limit never changes the byte, file, or directory totals.

## Output

```text
      31 B  [##########]  tree/  (6 files)
|--       22 B  [#######   ]  dir1/  (3 files)
|   |--        8 B  [##        ]  c.txt
|   `--        6 B  [#         ]  deep/  (1 file)
|--        6 B  [#         ]  a.txt
`--        0 B  [          ]  dir2/  (1 file)
```

The bar width is proportional to the root total. A non-empty entry always gets
at least one bar cell, so tiny files remain visible next to large directories.
The summary after the tree reports the overall total, file count, and
directory count.

## How sizes are measured

Redblue's filesystem API exposes `files.read`, `files.exists`, `files.lines`,
and `path.list`, but no `stat` or file-size call. app-dust therefore reads each
file as UTF-8 text and counts `bytes.from_text(text)`, which is exact for valid
UTF-8 files and empty files. Binary or invalid-UTF-8 files cannot be sized
through the current API; they are counted as zero bytes and reported as an
error. Directory metadata is not counted because no `stat` API is available.
These limitations are recorded in `docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md`.

Symlinks are followed by the filesystem helpers. Because Redblue exposes no
`lstat`, `readlink`, or `realpath`, app-dust cannot distinguish a symlink from
a regular file or directory. It guards against runaway traversal with a
lexically resolved ancestor set, a repeated-directory-listing check across the
current branch (excluding the immediate parent), and a hard walk-depth cap of
64 levels. The listing check stops the common case where a link leads back into
an ancestor tree and no longer misclassifies an ordinary child that repeats its
parent's entry names. It can still mark a directory as a cycle when a branch
repeats the exact entry names of an ancestor two or more levels above, and it
cannot discover true file identity, so two different paths to the same file may
still be counted separately. Binary or invalid-UTF-8 files are likewise
reported as zero-byte errors because no binary read API is available.

## Development

```sh
rb test
rb lint src/modules/dust_core.rb
rb format --check src/modules/dust_core.rb
```

The tests use the deterministic fixture trees under `tests/fixtures/` and the
deep `fixtures-deep/` chain that exercises the walk-depth cap; they also
exercise the pure parsing, size-formatting, bar, sorting, rendering, and JSON
helpers directly.
