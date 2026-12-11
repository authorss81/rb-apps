# app-fd

A pure-Redblue filesystem finder inspired by `fd`. It walks one or more roots,
matches entries by regular expression or glob, applies type, size, depth, and
ignore filters, and prints deterministic results.

The implementation is self-contained in `src/modules/fd_core.rb` and uses only
existing Redblue path, file, text, regex, list, and time APIs.

## Features

- Regex, fixed-string, and glob matching with smart-case handling, POSIX
  character classes such as `[[:alpha:]]`, and nested brace alternatives.
- Full-path matching, hidden entries, and safely loaded
  `.gitignore`/`.ignore`/`.fdignore` files, repository
  `.git/info/exclude` rules, and injected global ignore files. Explicit
  `--hidden` and `--no-ignore` overrides bypass ignore filtering.
- Type filters for files, directories, symlinks, empty entries, and
  executables where the runtime can identify them.
- Size filters with `+`, `-`, and byte units.
- Depth, result-count, extension, and case-sensitive exclude filters.
- Absolute paths, NUL-separated output, and deterministic path/name/size/depth
  sorting.
- Cycle-aware traversal that does not follow symlinked directories by default,
  deduplicates each detected cycle, and keeps a bounded depth and link-only
  ancestor signatures.
- `--exec` and `--exec-batch` command batches with fd-style placeholders.
- Bounded cooperative worker pool that streams unsorted matches immediately
  and preserves deterministic ordering when `--sort` is requested.
- Clear per-entry diagnostics for permission failures, broken links, special
  paths, and search roots that disappear during traversal while still emitting
  every match already found.
- Deterministic tests and fixture trees under `tests/fixtures/`.

## Usage

From `apps/app-fd`:

```sh
rb run src/app-fd.rb
rb run src/app-fd.rb '\.rb$' src
rb run src/app-fd.rb --glob '*.txt' tests/fixtures/tree
rb run src/app-fd.rb --hidden --glob '*.tmp' .
rb run src/app-fd.rb --type directory --max-depth 2 .
rb run src/app-fd.rb --size +1k --sort path .
rb run src/app-fd.rb --exclude build --exclude '*.log' .
rb run src/app-fd.rb --print0 --glob '*.rb' . > files.list
```

The pattern is a regular expression unless `--glob` or `--fixed-strings` is
given. Without an explicit pattern, every visible entry is reported. Paths
default to `.`. Use `--` before a pattern or path that starts with `-`.

## Options

| Option | Description |
| --- | --- |
| `-g, --glob` | Interpret the pattern as a glob. |
| `-F, --fixed-strings` | Interpret the pattern as a literal string. |
| `--regex` | Use regular-expression matching (the default). |
| `--full-path` | Match the whole path instead of the basename. |
| `-i, --ignore-case` | Always ignore case. |
| `-s, --case-sensitive` | Never ignore case. |
| `--smart-case` | Ignore case unless the pattern contains uppercase. |
| `-H, --hidden` | Include hidden entries and bypass ignore files. |
| `-I, --no-ignore` | Do not read ignore files without including hidden entries. |
| `--no-ignore-vcs` | Do not read `.gitignore`; keep `.ignore` and `.fdignore`. |
| `-u, --unrestricted` | Include hidden entries and disable ignore files. |
| `-E, --exclude GLOB` | Exclude matching names or paths. Repeatable. |
| `--exclude-from FILE` | Read additional excludes from a file. |
| `-t, --type TYPE` | Match `file`, `directory`, `symlink`, `empty`, or `executable`. Repeatable. |
| `-e, --extension EXT` | Match an extension; a leading dot is accepted. Repeatable. |
| `-S, --size SPEC` | Size filter such as `+1k`, `-10M`, or `0`. |
| `--min-size N` | Minimum file size (non-negative; no `+`/`-` comparator). |
| `--max-size N` | Maximum file size (non-negative; no `+`/`-` comparator). |
| `--changed-within T` | Include entries changed within a duration or after a date. |
| `--changed-before T` | Include entries changed before a duration or date. |
| `-d, --max-depth N` | Do not descend deeper than N levels. |
| `--min-depth N` | Report only entries at least N levels deep. |
| `--exact-depth N` | Report only entries exactly N levels deep. |
| `--max-results N` | Limit reported results. |
| `-L, --follow` | Follow detected symlinked directories; detection is heuristic. |
| `-a, --absolute-path` | Print absolute paths. |
| `-0, --print0` | Separate output records with NUL bytes. |
| `--strip-cwd-prefix` | Remove the leading `./` from relative results. |
| `-j, --threads N` | Bounded cooperative worker count (1-256); sorted output stays deterministic. |
| `--sort FIELD` | Sort by `path`, `name`, `size`, `time`, `newest`, `oldest`, or `depth`. |
| `--color`, `--no-color` | Accepted for compatibility; output remains plain text. |
| `--now SECONDS` | Inject the clock used by time filters. |
| `-x, --exec CMD...` | Build one command per result. |
| `-X, --exec-batch CMD...` | Build one command containing every result. |
| `-h, --help` | Show help. |
| `-V, --version` | Show the version. |

Execution placeholders are `{}` and `{path}` for the full path, `{/}` and
`{basename}` for the basename, `{//}` and `{dir}` for the parent directory,
`{.}` for the path without its final extension, `{/.}` and `{stem}` for the
basename without its final extension. Commands without a placeholder get the
matching path appended, matching fd's `-x` and `-X` behavior.

## Output and exit status

Results are printed one per line in traversal order unless `--sort` is given.
When a target is `.` or starts with `./`, relative results keep the `./` prefix
so option-like names such as `-rf` stay unambiguous; `--strip-cwd-prefix`
removes that prefix. In line mode, filenames containing newline, carriage
return, tab, or backslash are escaped as `\n`, `\r`, `\t`, and `\\`, and
other control bytes are escaped as `\xHH` (or `\u00HH` for C1 controls) so
each record stays on one line. `--print0` emits raw paths separated by NUL
bytes and writes no trailing newline. Diagnostics go to stderr through `main`
and the returned result carries `ok`, `exit_code`, `results`, `errors`, and
`options`.

Invalid options, invalid patterns, and missing values return exit code `2`
without performing a walk. Missing paths, unreadable directories, special
`/dev`, `/proc`, and `/sys` paths, and cycle guards are reported as errors and
set the result exit code to `1` while other roots continue. A root that
disappears during traversal is reported as `search root disappeared during
traversal` after every match found so far has been emitted. Explicit root files
honor `--min-depth`, `--max-depth`, and `--exact-depth`, and ignored or excluded
entries are filtered before any size read. Redblue cannot change the process
exit status, so callers should inspect the returned `exit_code` or `ok`.

## Known runtime limits

Redblue does not expose process spawning, so `--exec` and `--exec-batch` build
deterministic batches and run them only through an injected runner. Without a
runner they report a blocked result with exit code `127`. The CLI accepts the
options but cannot spawn a process on its own.

There is no `stat`, `lstat`, `readlink`, `realpath`, mtime, executable-bit,
thread, or binary-read API. Time filters therefore match only metadata supplied
through injection; real files have unknown mtimes and are excluded by time
filters. File sizes come from `files.read` plus `bytes.from_text`, so binary or
invalid-UTF-8 files cannot be sized and are not reported as empty. Directory
symlinks are detected with a `path/..` listing probe and are not followed unless
`--follow` is given. The probe cannot detect ordinary file symlinks, dangling
links are detected only through `files.exists`, and a directory link to a
sibling with the same parent can evade the probe. Ignore files that are
directories or detectable directory symlinks are skipped instead of being read;
a file symlink to a special file can still block `files.read` because there is
no way to detect it first. Cycle detection for followed
links uses ancestor listing signatures, so a followed link whose listing
exactly matches an ancestor can be reported as a cycle even when it is not one;
ordinary non-link directories are never truncated by that heuristic. Special
`/dev`, `/proc`, and `/sys` paths are not read, but FIFOs, devices, and huge
files elsewhere cannot be distinguished from regular files without `stat` or a
streaming reader. Size specs above `2^53 - 1` are rejected instead of being
silently rounded. These limits are recorded as `[BLOCKED_BY_CORE]` in
`docs/ledger/app-fd.md` and `docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md`.

## Development

```sh
rb test
rb lint src/modules/fd_core.rb
rb format --check src/modules/fd_core.rb
```

Tests use the committed fixture trees under `tests/fixtures/` and exercise the
pure parsers and matchers directly, along with search integration, ignore
handling, global ignore injection, cycle deduplication, worker-batch planning,
streaming callbacks, disappeared roots, sorting across worker counts, and
executable batch construction.
