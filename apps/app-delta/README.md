# app-delta

A delta-style git diff pager written in pure Redblue. It reads a unified diff
from a file or standard input and renders it as either a two-column
side-by-side view or a single unified view, with line gutters, word-level
change emphasis, optional syntax highlighting, hunk/file navigation, and a raw
byte-preserving passthrough mode.

The implementation is split into small modules:

- `src/modules/app_delta_util.rb` provides text, terminal, colour, theme,
  language detection, sanitising, and highlighting helpers.
- `src/modules/app_delta_diff.rb` parses unified diffs, validates hunk ranges,
  records renames/new/deleted/binary files and CRLF input, and owns navigation
  state.
- `src/modules/app_delta_render.rb` renders styled file headers, unified rows,
  side-by-side rows, word emphasis, paging windows, and the interactive viewer.
- `src/modules/app_delta_stream.rbl` consumes diff lines incrementally with a
  bounded change buffer, so streaming memory follows the viewport block rather
  than the full patch size.
- `src/modules/app_delta_cli.rb` parses options, loads input, decides the
  layout and colour profile, and wires the process together.

## Layout

```
apps/app-delta/
  README.md
  rb.toml
  redblue.manifest
  src/app-delta.rbl                 canonical entry point
  src/app-delta.rb                  entry point for older .rb tooling
  src/modules/app_delta_util.rb     text, themes, ANSI, languages, highlighting
  src/modules/app_delta_diff.rb     unified diff parser and navigation
  src/modules/app_delta_render.rb   unified/side-by-side rendering and pager
  src/modules/app_delta_stream.rbl  bounded incremental diff renderer
  src/modules/app_delta_cli.rb      option parsing, input loading, main
  modules/                          symlink used by imports from the app root
  tests/app-delta_test.rbl          slice 1 rendering and streaming tests
  tests/app-delta_test.rb           deterministic unit and integration tests
  docs/ledger/app-delta.md          core limitations for this app
```

## Usage

From `apps/app-delta`:

```sh
# Read a saved diff
rb run src/app-delta.rb changes.diff

# Read git output from stdin
git diff | rb run src/app-delta.rb

# Force two columns at a fixed width
rb run src/app-delta.rb --side-by-side --width 90 changes.diff

# Force a single column with a theme
rb run src/app-delta.rb --unified --theme monokai changes.diff

# Preserve the input exactly for another program
git diff | rb run src/app-delta.rb --raw > changes.diff

# Print a plain, unpaged unified diff for scripts
git diff | rb run src/app-delta.rb --unified --color=never --paging=never
```

With no path argument the app reads standard input. A path of `-` also reads
standard input. Standard input is loaded as one textual diff, then parsed as a
unified diff.

When stdout is not a terminal, `--mode auto` chooses unified, plain output.
When stdout is a terminal and the width is at least 80 columns, `auto` chooses
side-by-side. Explicit `--side-by-side`, `--unified`, `--mode`, `--color`, and
`--paging` options override detection.

## Options

| Option | Description |
| --- | --- |
| `-s`, `--side-by-side` | Render two columns. |
| `-u`, `--unified` | Render a single unified column. |
| `--mode LAYOUT` | `auto` (default), `side`, or `unified`. |
| `--width N` | Total output width (default `100`). |
| `--theme NAME` | `auto` (default), `ansi-dark`, `ansi-light`, `monokai`, `dracula`, `solarized-dark`, `solarized-light`, `github`, or `github-light`. |
| `--color[=MODE]` | `auto`, `always`, `never`, `16`, `256`, or `truecolor`. |
| `--paging[=MODE]` | `auto`, `always`, or `never`. |
| `--rows N` | Viewer rows per page (default `24`). |
| `--tabs N` | Expand tabs to `N` columns (default `4`, maximum `16`). |
| `--raw` | Print the input diff byte-for-byte with no rendering or ANSI. |
| `--no-highlight` | Disable syntax highlighting while keeping file/hunk styling. |
| `--line-numbers[=MODE]` | Show `both` (default), `old`, or `new` gutters, or `none`. |
| `--no-line-numbers` | Hide both line-number gutters. |
| `--stream[=MODE]` | `auto`, `always`, or `never` bounded incremental rendering. |
| `--file N` | Start the interactive viewer at 1-based file `N`. |
| `--hunk N` | Start the interactive viewer at 1-based hunk `N`. |
| `--max-bytes N` | Refuse inputs larger than `N` bytes (default `67108864`). |
| `--tty`, `--no-tty` | Override terminal detection. |
| `--list-themes` | Print the supported theme names. |
| `-h`, `--help` | Show help. |
| `-V`, `--version` | Show the version. |

Long options that take a value accept both `--name value` and `--name=value`.
`--color` and `--paging` accept an optional value and default to `auto` when
given alone.

## Viewer keys

The interactive viewer reads one command line at a time because Redblue
exposes line-oriented input rather than raw key events.

| Input | Action |
| --- | --- |
| `j`, `n`, `]` | Next hunk |
| `k`, `p`, `[` | Previous hunk |
| `f` | Next file |
| `b` | Previous file |
| `g` | First hunk |
| `G` | Last hunk |
| `space` | Next page |
| `q` | Quit cleanly |

## Diff support

The parser accepts `diff --git` diffs and plain `---`/`+++` unified diffs, and
handles:

- multiple files in one input;
- `@@ -old,count +new,count @@ section` hunk headers, including implicit
  counts of `1`;
- context, added, removed, and `\ No newline at end of file` lines;
- `rename from`/`rename to`, `similarity index`, `new file mode`, and
  `deleted file mode` headers;
- `Binary files ... differ` sections and `GIT binary patch` markers;
- combined `diff --cc`/`diff --combined` headers and `@@@` multi-parent hunks;
- CRLF input, preserved exactly in `--raw` mode and parsed without stray `\r`
  characters in rendered rows;
- `/dev/null` new and deleted paths;
- unknown diff metadata lines, which are ignored without corrupting the hunk
  iterator.

Renderers show old and new line numbers, `+`/`-` markers, file status, hunk
counts, add/delete totals, renames, CRLF detection, and binary notices.
Side-by-side rows pair removed and added lines in order, falling back to blank
cells when either side is longer.

Word-level emphasis compares removed and added text and reverses only the
changed middle span when the strings share a common prefix and suffix.

## Themes and colour

Colours are selected from the eight built-in palettes. Terminals that advertise
truecolor get 24-bit sequences. The `256` and `16` modes fall back to indexed
palettes, and `--color=never` (or a non-terminal with `auto`) emits no ANSI.

`auto` theme selection honours `DELTA_THEME`/`BAT_THEME` names and picks a dark
or light ANSI palette from `COLORFGBG`.

## Input limits and safety

Inputs above `--max-bytes` are rejected before parsing. Files that look binary
(NUL bytes, invalid text, or oversized control-character runs) are refused with
a descriptive error instead of being rendered. Diff text is sanitised so
embedded control characters cannot inject terminal escapes.

## Testing

From `apps/app-delta`:

```sh
rb test tests/app-delta_test.rb
```

The tests cover parsing, line numbering, renames, deletions, binary notices,
CRLF handling, word spans, unified and side-by-side rendering, navigation,
paging, themes, colour profiles, raw mode, option validation, and CLI input
loading. They do not require a real terminal or a live git repository.

Core-language limitations are recorded in `docs/ledger/app-delta.md`.
