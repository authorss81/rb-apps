# app-bat

A `cat`-compatible, syntax-highlighted file pager for Redblue, loosely modelled
on `bat`. It prints one or more files with line numbers, a git change gutter,
line ranges, tab expansion, binary safeguards, and ANSI themes that fall back
from truecolor to 256- and 16-colour terminals.

All analysis, highlighting, diffing, option parsing, and rendering live in pure
functions, so the app is deterministic and testable without a terminal, a real
Git repository, or large binary fixtures. The entry point only wires those
functions to the filesystem and process environment.

## Layout

```
apps/app-bat/
  README.md
  rb.toml
  redblue.manifest
  src/app-bat.rbl                   canonical entry point
  src/app-bat.rb                    legacy-compatible entry point
  src/modules/app_bat_core.rb       detection, highlighting, diff, renderer, CLI
  modules/                          symlink used by imports from the app root
  tests/app-bat_test.rb             deterministic unit and integration tests
  docs/ledger/app-bat.md            core limitations for this app
```

## Usage

From `apps/app-bat`:

```sh
# Print a file, styled automatically when stdout is a terminal
rb run src/app-bat.rb FILE

# Force line numbers and a theme in a pipe
rb run src/app-bat.rb -n --theme monokai FILE

# Show only lines 10 through 25
rb run src/app-bat.rb -r 10:25 FILE

# Highlight line 12, then show the whole file
rb run src/app-bat.rb -H 12 FILE

# Compare against an explicit text baseline for the change gutter
rb run src/app-bat.rb --diff-base old.txt FILE

# Plain, unpaged output suitable for scripts
rb run src/app-bat.rb -p FILE

# Read valid UTF-8 from standard input
cat FILE | rb run src/app-bat.rb -
```

## Options

| Option | Description |
| --- | --- |
| `-n`, `--number`, `--line-numbers` | Show line numbers. |
| `--style LIST` | `full`, `plain`, `numbers`, `changes`, `header`, or `none`. |
| `--theme NAME` | `auto` (default), `ansi-dark`, `ansi-light`, `monokai`, `dracula`, `solarized-dark`, `solarized-light`, `github`, or `github-light`. |
| `--color[=MODE]` | `auto`, `always`, `never`, `16`, `256`, or `truecolor`. |
| `--paging[=MODE]` | `auto`, `always`, or `never`. |
| `-l`, `--language NAME` | Override language detection. |
| `-r`, `--line-range A:B` | Show lines `A` through `B` (repeatable, comma lists allowed; either side may be omitted). |
| `-H`, `--highlight-line N` | Reverse-highlight line `N` (repeatable). |
| `--tabs N` | Expand tabs to `N` columns (default 4, max 16). |
| `--rows N` | Pager rows per page (default 24). |
| `--git`, `--no-git` | Enable or disable the change gutter. |
| `--diff-base FILE` | Compare against an explicit text baseline. |
| `--binary MODE` | `summary` (default), `refuse`, or `text`. |
| `--force-text`, `--force` | Display files that look binary. |
| `--max-bytes N` | Refuse files larger than `N` bytes (default 67108864). |
| `--tty`, `--no-tty` | Override terminal detection. |
| `--list-languages` | Print supported languages. |
| `--list-themes` | Print supported themes. |
| `-p`, `--plain`, `--no-color` | Plain, unpaged output with no decorations. |
| `-h`, `--help` | Show help. |
| `-V`, `--version` | Show the version. |

## Behaviour

- **Detection.** Language is chosen from a filename table first, then the file
  extension, then a `#!` shebang, falling back to plain text. Shebang detection
  understands `python`, shell variants (`bash`, `zsh`, `ksh`, `fish`, `dash`,
  `ash`, `csh`, `sh`, `awk`, PowerShell), `ruby`, `node`/`deno`/`bun`,
  `ts-node`/`tsx`, `perl`, `php`, `lua`, and `runhaskell`/`runghc`.
- **Highlighting.** A small deterministic tokenizer covers keywords, types,
  constants, strings (including escaped quotes and multi-line blocks), line and
  block comments, numbers, operators, punctuation, Markdown headings/code, and
  HTML/XML tags and attributes. State carries block comments and multi-line
  strings across lines.
- **Line ranges.** Ranges accept `A`, `A:B`, `:B`, and `A:`, may be repeated and
  comma-separated, and are sorted and coalesced.
- **Change gutter.** The gutter is computed in-process with an LCS diff. It can
  read the `.app-git-*` text store used by `app-git`, or an explicit
  `--diff-base` file. Standard Git's zlib-compressed object files cannot be read
  by Redblue; see the ledger.
- **Binary safety.** Files containing NUL bytes, a high proportion of control
  characters, or common magic headers (PDF, GIF, ELF, ZIP, BMP, TIFF, WebP,
  SQLite, bzip2, RAR) are summarised instead of dumped. Use `--force-text` to
  override. Invalid UTF-8 on stdin is detected before it can reach the
  terminal and is reported as binary; `--force` cannot recover those bytes
  because the runtime's line reader raises before returning them.
- **Bounded memory.** Standard input is rendered line by line through the
  runtime's line reader, so a 200 MiB pipe is not buffered as one string and
  peak memory stays flat. The plain fast path validates each line with bounded
  work, streams it straight through without building a token list, and keeps
  line/byte counters correct. Blank runs are buffered and replayed when real
  content follows, so a run of blank lines shorter than the end-of-file probe
  does not stop the stream. Because the line reader returns the same empty
  string for a blank line and end-of-file, the app treats 4096 consecutive
  empty reads as EOF; trailing blank lines and a genuine run of 4096 or more
  blank lines are therefore indistinguishable from EOF. File arguments still
  use the whole-file reader and are refused above `--max-bytes`; baselines from
  `.app-git-*` and `--diff-base` use the same byte cap before parsing. Exact
  diffs are skipped above line/cell caps and replaced with a safe fallback
  gutter. The runtime's default step budget is 32 million instructions; very
  large streams need `REDBLUE_MAX_STEPS` raised (see the ledger).
- **Terminal behaviour.** Colour and paging default to the terminal state:
  piped output is plain and unpaged, a terminal gets numbers, gutter, header,
  and a `-- more --` pager. `--tty`/`--no-tty` and `--color`/`--paging` override
  this; a bare `--paging` selects `always`. The separated form only consumes a
  value when it is `auto`, `always`, or `never`; a path-like value is kept as an
  input file, while any other separated value is rejected as a paging typo. Use
  `--paging=MODE` when the value is attached. `NO_COLOR` disables ANSI styling
  in every colour mode while keeping line numbers, headers, and gutter marks;
  `FORCE_COLOR` restores automatic colour when `NO_COLOR` is absent, and
  `TERM=dumb` disables auto colour unless forced.
  Output is sanitised so control characters cannot alter the display.

## Testing

From `apps/app-bat`:

```sh
rb test
```

The suite covers helpers, environment and terminal detection, colour profiles,
themes, ANSI fallbacks, language detection, line ranges, the diff gutter, the
app-git baseline reader, highlighters, sanitising, rendering, binary checks,
option parsing, and the CLI entry point.
