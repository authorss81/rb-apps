# app-fzf

A deterministic fuzzy finder with a preview pane, multi-select, query filters,
configurable bindings, and both an interactive line-oriented TUI and a scriptable
filter mode, written in pure Redblue.

The matcher ranks subsequence matches with boundary, first-character,
consecutive, and gap bonuses. The TUI and all matching/preview/selection layers
are pure functions, so they can be tested without a terminal.

## Core limitations

Redblue does not expose raw key events, terminal-size queries, or a programmatic
shell/process execution API. app-fzf therefore:

- reads one command or key name per line and waits for Enter;
- treats a blank line or end-of-input as abort, because Redblue reports EOF as
  an empty line;
- uses a fixed width and height, configurable with `--width` and `--height`;
- expands `execute`/`reload` bindings into a shell command string and returns
  that string instead of running the command in-process;
- supports `--input -` for stdin candidates in `--filter` mode, but interactive
  mode rejects stdin candidates because it cannot read keys and candidates from
  the same stream without a raw TTY (`FZF-006`).

These limitations are recorded in `docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md`.

## Features

- Case-insensitive subsequence matching unless the query contains uppercase.
- Boundary, consecutive-character, first-character, and gap-aware scoring.
- Query terms with `!`/`-` negation, quoted exact phrases, `^prefix`, `$suffix`,
  and `^exact$` matching.
- Highlighted match positions with optional ANSI color.
- Stable input-order results for empty and negative-only queries.
- Score, input-order, and reverse sort modes.
- File preview with line numbers, `path:line` start positions, offsets, and
  directory listings.
- Multi-select, select-all, clear-selection, and single-select mode.
- Configurable bindings for execute, reload, preview, navigation, selection,
  sort, query, accept, and abort actions.
- Scriptable `--filter` mode, `--print-query`, NUL-separated output, and
  `--output FILE`.

## Layout

- `src/app-fzf.rb` - entry point that imports and runs the core module.
- `src/modules/app_fzf_core.rb` - matching, filtering, preview, selection, TUI,
  bindings, and CLI.
- `modules -> src/modules` - import link used by tests and the CLI.
- `tests/app-fzf_test.rb` - deterministic unit and integration tests.
- `rb.toml` / `redblue.manifest` - project metadata.

## Usage

From `apps/app-fzf`:

```sh
rb run src/app-fzf.rb --input files.txt
rb run src/app-fzf.rb --filter 'app ^src !test' --input files.txt
rb run src/app-fzf.rb --input files.txt --bind 'ctrl-y:execute(echo {+})'
rb run src/app-fzf.rb --input files.txt --preview-lines 20 --preview-offset 5
rb run src/app-fzf.rb --input files.txt --print-query --output selected.txt
find . -type f | rb run src/app-fzf.rb --filter 'app ^src !test' --input -
```

## Options

| Option | Description |
| --- | --- |
| `-i, --input FILE` | Read candidates from `FILE`, or `-` for stdin in `--filter` mode. Positional files also work. |
| `-q, --query TEXT` | Start with an initial query. |
| `-f, --filter TEXT` | Print matches without opening the TUI. |
| `-b, --bind SPEC` | Add a key binding. Repeatable. |
| `-m, --multi` | Allow multiple selections (default). |
| `--no-multi` | Replace the selection on each toggle. |
| `--preview` | Show the preview pane (default). |
| `--no-preview` | Hide the preview pane. |
| `--preview-lines N` | Number of preview lines, maximum 10000. |
| `--preview-offset N` | Start the preview at line `N`. |
| `--header TEXT` | Header shown above the query. |
| `--prompt TEXT` | Prompt prefix. |
| `--width N` | Fixed TUI width, minimum 20, maximum 10000. |
| `--height N` | Fixed TUI height, minimum 5, maximum 10000. |
| `--color` / `--no-color` | Enable or disable ANSI match highlighting. |
| `--print-query` | Print the query before the selection. |
| `--print0` | Separate output items with NUL. |
| `--select-all` | Start with every match selected. |
| `-o, --output FILE` | Write the result to `FILE`. |
| `-h, --help` | Print usage. |
| `-v, --version` | Print the version. |

## Query syntax

| Syntax | Meaning |
| --- | --- |
| `foo` | Fuzzy subsequence match. |
| `!foo`, `-foo` | Exclude candidates containing `foo`. |
| `'two words'` | Exact substring match. |
| `"two words"` | Quoted fuzzy match. |
| `^src` | Prefix match. |
| `main$` | Suffix match. |
| `^exact$` | Whole-string match. |
| `foo\ bar` | Escape a space or separator. |

Multiple positive terms must all match. Negative terms are applied after the
positive terms.

## Interactive keys

The TUI reads one line at a time. Press Enter after each key name or command.

| Input | Action |
| --- | --- |
| `enter` / `return` | Accept the current or selected items. |
| `tab` / `ctrl-t` / `space` | Toggle selection. |
| `ctrl-a` | Select all matches. |
| `ctrl-d` | Clear the selection. |
| `j` / `down` / `ctrl-n` | Move down. |
| `k` / `up` / `ctrl-p` | Move up. |
| `g` / `home` | First match. |
| `end` | Last match. |
| `pgup` / `pgdn` | Page up or down. |
| `backspace` / `ctrl-h` | Delete the previous character. |
| `ctrl-w` | Delete the previous word. |
| `ctrl-u` | Clear the query. |
| `ctrl-r` | Cycle score, input-order, and reverse sort. |
| `ctrl-/` | Toggle the preview pane. |
| `ctrl-e` / `ctrl-y` | Scroll the preview down or up. |
| `?` / `f1` | Toggle help. |
| `q` / `esc` / `ctrl-c` | Abort. |
| blank line / end-of-input | Abort, so `</dev/null` and Ctrl-D exit cleanly. |

Any other line is appended to the query, so a line such as `src app` is valid.

## Bindings

Binding syntax is `KEY:ACTION` or `KEY:ACTION(COMMAND)`:

```sh
--bind 'ctrl-y:execute(echo {+})'
--bind 'ctrl-o:execute(code {})'
--bind 'ctrl-r:reload(find . -type f)'
```

Supported actions: `execute`, `execute-silent`, `reload`, `preview`, `accept`,
`abort`, `toggle-select`, `select-all`, `clear-selection`, `up`, `down`,
`page-up`, `page-down`, `first`, `last`, `toggle-preview`, `toggle-sort`,
`clear-query`, and `print-query`. Unknown bare actions are rejected; commands
must use the `ACTION(COMMAND)` form.

Placeholders in command strings:

| Placeholder | Replacement |
| --- | --- |
| `{}` | Shell-quoted current item. |
| `{r}` | Raw current item. |
| `{+}` | Shell-quoted selected items, or the current item. |
| `{+r}` | Raw selected items, or the current item. |
| `{q}` | Shell-quoted query. |
| `{qr}` | Raw query. |
| `{n}` | Number of target items. |
| `{index}` | Zero-based index of the current result. |
| `{0}` | Same as `{+}`. |
| `{1}` ... `{9}` | Shell-quoted target item by position, or empty. |

Because Redblue has no process-execution API, an execute or reload binding
returns the expanded command string as the app's output. A shell wrapper can
then run it.

## Preview

The preview pane is shown when the configured width is at least 72 columns and
preview is enabled. It supports:

- regular files with line numbers and offsets;
- `path:line` selections that start at the requested line;
- directory listings with a trailing `/` on child directories;
- inline text containing newlines;
- `(empty file)`, `(end of file)`, `(empty directory)`, `(end of directory)`,
  `(end of preview)`, and `(cannot read file)` fallbacks.

## Tests

Run from this directory:

```sh
rb test
```

The suite covers matching, query parsing, filtering, sorting, highlighting,
preview rendering, selection state, key handling, binding expansion, CLI parsing,
output files, and TUI rendering.
