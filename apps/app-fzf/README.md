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
  the same stream without a raw TTY (`FZF-006`);
- has no threads or worker API, so `--workers` is accepted as a validated
  compatibility hint that produces a deterministic batch plan while filtering
  stays serial; use `--chunk-size` for explicit bounded batches;
- has no `fsync` or advisory file-lock API, so safe writes use a temporary
  sibling plus `files.rename`, read-back verification, and `.bak` snapshots;
  concurrent writers remain last-writer-wins.

These limitations are recorded in `docs/ledger/app-fzf.md` and indexed in
`docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md`.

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
- `--read0` NUL-delimited candidates with embedded newlines, `--exact` literal
  matching, and explicit `--case-sensitive`/`--ignore-case`/`--smart-case`.
- `--header-lines`, `--tac`, `--unique`, `--no-sort`, `--chunk-size`, and a
  validated `--workers` compatibility hint with a deterministic batch plan.
- `--cycle` cursor wrapping at the top and bottom of the match list.
- `--expect` keys that print the pressed key before the query and selection.
- Persistent query history (`--history`, `--history-limit`) with consecutive
  duplicate suppression, backup recovery, verification, repair, clear, export,
  and import actions.
- `--ignore-missing` input skipping, `--max-input-bytes` resource guards, and
  `--limit`/`--max-results` output limits.
- Safe output and history writes with atomic temp-file replacement, read-back
  verification, `--backup` snapshots, and `--output -` for stdout.

## Layout

- `src/app-fzf.rb` - entry point that imports and runs the core module.
- `src/modules/app_fzf_core.rb` - matching, filtering, preview, selection, TUI,
  bindings, and CLI.
- `modules -> src/modules` - import link used by tests and the CLI.
- `tests/app-fzf_test.rb` - deterministic unit and integration tests.
- `tests/app-fzf_hardening_test.rbl` - edge-case, persistence, and hardening
  tests.
- `tests/app-fzf_slice3_test.rbl` - history recovery, atomic writes, batching,
  limits, and error-recovery tests.
- `tests/app-fzf_slice3_hardening_test.rbl` - template-injection, unsafe-history,
  and zero-page navigation regression tests.
- `tests/app-fzf_production_hardening_test.rbl` - unique input, cycling cursor,
  and bounded-input production-guard tests.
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
printf 'a\0b\nc\0' | rb run src/app-fzf.rb --filter '' --read0 --print0 --input -
rb run src/app-fzf.rb --input files.txt --history .fzf_history --backup --output picked.txt
rb run src/app-fzf.rb --input files.txt --expect ctrl-y --header-lines 1 --tac
rb run src/app-fzf.rb --filter 'app' --input files.txt --limit 20
rb run src/app-fzf.rb --history .fzf_history --history-verify
rb run src/app-fzf.rb --history .fzf_history --repair-history
rb run src/app-fzf.rb --history .fzf_history --history-import old_history.txt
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
| `-o, --output FILE` | Write the result to `FILE`, or `-` for stdout. |
| `--backup` / `--no-backup` | Keep a `.bak` copy of the previous output and history file. |
| `--read0` / `--no-read0` | Read NUL-delimited candidates; newlines stay inside records. |
| `-e, --exact` / `--no-exact` | Treat fuzzy terms as literal substring matches. |
| `--case-sensitive` / `--ignore-case` / `--smart-case` | Select the matching case mode. |
| `--no-sort` | Keep input order instead of ranking by score. |
| `--cycle` / `--no-cycle` | Wrap cursor movement at the top and bottom, or clamp at the edges. |
| `--unique` / `--no-unique` | Drop duplicate candidates after header extraction, keeping the first occurrence. |
| `--tac` | Reverse the candidate list after headers are removed and duplicates are dropped. |
| `--header-lines N` | Remove the first `N` candidates and expose them as the header. |
| `--expect LIST` | Comma-separated keys that accept and print before the result. |
| `--history FILE` | Load and append accepted queries in `FILE`. |
| `--history-limit N` | Maximum history entries, at most 10000 (default 1000). |
| `--history-verify` | Verify the plain-text history file and exit. |
| `--history-clear` | Clear the history file and its backup, then exit. |
| `--history-export` | Print the history file, or write it with `--output`, then exit. |
| `--history-import FILE` | Merge another plain-text history file into `--history FILE`, then exit. |
| `--repair-history` | Drop invalid history lines and rewrite the file with a backup. |
| `--ignore-missing` / `--no-ignore-missing` | Skip unreadable input files instead of failing the run. |
| `--max-input-bytes N` | Reject or skip an input source larger than `N` bytes; `0` disables the guard. |
| `--limit N` / `--max-results N` | Print at most `N` matches after ordering. |
| `--chunk-size N` | Filter in deterministic batches of `N` candidates. |
| `-j, --workers N` | Validated worker hint between 1 and 64 that derives a deterministic batch plan; results stay serial and identical. |
| `-h, --help` | Print usage. |
| `-V, -v, --version` | Print the version. |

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

Placeholders are expanded in a single pass, so item or query text that happens
to look like `{q}`, `{1}`, or another token is inserted literally and never
re-expanded. Unknown or unterminated placeholders are preserved verbatim.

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

## Hardening

- Records are split after the whole input is read, so `--read0` preserves an
  embedded newline and empty records, while line mode trims one trailing newline.
- `--chunk-size` filters bounded batches and then applies the same ranking or
  input-order sort, so chunked and whole results are identical. `--workers`
  derives deterministic balanced batches, and serial, chunked, and worker-derived
  results match exactly.
- Accepted queries are recorded in `--history` only when non-empty and
  single-line; embedded newlines, carriage returns, NUL bytes, and oversized
  entries are rejected without touching the file. Consecutive duplicates are
  skipped and the oldest entries are dropped past the limit.
- History maintenance is plain-text and deterministic: `--history-verify` reports
  corrupt NUL or oversized lines, `--repair-history` drops them with a `.bak`,
  and recovery restores a missing or unusable primary from `.bak` before append.
- `--history-export` and `--history-import` round-trip plain query lines, while
  `--history-clear` empties the file and removes its snapshot.
- Output and history writes use a temporary sibling followed by `files.rename`.
  The result is read back for verification; if verification fails, the previous
  content is restored and `--backup` snapshots it first. Temporary sidecars are
  cleaned up even when a backup snapshot cannot be finalized.
- `--unique` drops duplicate candidates after header extraction and before
  `--tac`, so first-occurrence order is stable and header lines are untouched.
- `--cycle` wraps cursor movement with modulo semantics for single steps and
  page moves; `--no-cycle` keeps the original clamping behavior.
- `--max-input-bytes` reads each source once, measures its UTF-8 byte size, and
  fails in strict mode or records a warning and skipped source with
  `--ignore-missing`; `0` disables the guard.
- `--ignore-missing` records skipped input paths while strict mode still fails.
- `--limit`/`--max-results` truncate after ranking or input-order ordering.
- Invalid values (negative counts, worker counts outside 1..64, oversized
  limits, missing option values, and conflicting history actions) fail before
  any files are written.
- `--expect` keys short-circuit the bindings and are emitted as the first
  output line, followed by the query when `--print-query` is set.

## Tests

Run from this directory:

```sh
rb test
```

The suite covers matching, query parsing, filtering, sorting, highlighting,
preview rendering, selection state, key handling, binding expansion, CLI parsing,
output files, and TUI rendering. The hardening suite adds NUL-delimited records,
exact/case modes, chunked filtering, header/tac handling, history limits, safe
writes with backups, expect keys, and option validation. The Slice 3 suite adds
history verify/repair/recover/clear/export/import, atomic sidecar writes,
worker-derived batching, output limits, ignore-missing recovery, and history CLI
actions. The Slice 3 hardening suite adds single-pass placeholder expansion,
unsafe-history rejection, and zero-page navigation regressions. The production
hardening suite adds unique-input ordering, cycling cursor wraps, and bounded
input-byte rejection/skip behavior.
