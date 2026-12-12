# app-fzf

A deterministic fuzzy finder with a preview pane, multi-select, query filters,
configurable bindings, and both an interactive line-oriented TUI and a scriptable
filter mode, written in pure Redblue.

The matcher ranks subsequence matches with boundary, first-character,
consecutive, and gap bonuses. The TUI and all matching/preview/selection layers
are pure functions, so they can be tested without a terminal.

## Core limitations

Redblue v0.16.1 exposes raw key polling through `tui.poll_key`, but not
terminal-size queries, TTY detection, a dedicated alternate-screen API, or a
programmatic shell/process execution API. app-fzf therefore:

- reads one command or key name per line by default and waits for Enter;
- offers `--tui raw` (or `--raw`) for single-key polling, with a short poll
  sleep and coalescing of queued keys governed by `--debounce`;
- maps `--tui auto` to line mode because TTY detection is unavailable, and raw
  mode uses ANSI escape sequences rather than a terminal builtin for
  alternate-screen entry and exit;
- treats a blank line or end-of-input as abort in line mode, because Redblue
  reports EOF as an empty line;
- uses a fixed width and height, configurable with `--width` and `--height`;
- expands `execute`/`reload` bindings into a shell command string and returns
  that string instead of running the command in-process;
- supports `--input -` for stdin candidates in `--filter` mode and for
  non-interactive streaming with `--stream`/`--non-interactive`, but interactive
  mode rejects stdin candidates because it cannot read keys and candidates from
  the same stream without a raw TTY (`FZF-006`);
- has no threads or worker API, so `--workers` is accepted as a validated
  compatibility hint that produces a deterministic batch plan while filtering
  stays serial; use `--chunk-size` for explicit bounded batches;
- has no `fsync` or advisory file-lock API, so safe writes use a temporary
  sibling plus `files.rename`, read-back verification, and `.bak` snapshots;
  concurrent writers remain last-writer-wins;
- has no `lstat`, symlink, `realpath`, or inode API, so walked directory cycles
  are bounded by a depth limit and an ancestor-listing guard rather than true
  file identity;
- cannot set the host process exit code, but returns `status`/`exit_code` on the
  result record (`match` = 0, `no-match` = 1, `error` = 2).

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
- Recursive directory walking with repeatable roots, configurable depth,
  hidden-file and directory inclusion, glob exclusions, sorted candidates, and
  automatic walking when an input path is a directory.
- Raw single-key input mode with debounce coalescing, ANSI alternate-screen
  entry/exit, preview-generation tracking, and cleanup bookkeeping.
- Streaming candidate input with a configurable bounded history
  (`--candidate-limit`), incremental filtering, multi-select output, and
  redraw coalescing (`--redraw-ms`); terminal resize invalidates preview output.
- Preview-command protocol with `{}`/`{r}`/`{q}`/`{qr}`/`{+}`/`{n}`/`{index}`
  placeholders, shell quoting, generation-tracked stale-output rejection, and
  interrupt/cleanup handling.
- Screen-text sanitization that replaces control characters so candidates,
  queries, headers, and preview output cannot inject terminal escape sequences.
- Result records carry `status` and `exit_code` fields for match, no-match, and
  error outcomes, plus lazy page materialization for large candidate sets.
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
  duplicate suppression, backup recovery, verification, repair, recover, clear,
  export, and import actions.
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
- `tests/app-fzf_slice3_production_test.rbl` - large-input chunk/worker ranking
  parity, recover CLI action, persistence, import, and degenerate batch tests.
- `tests/app-fzf_edge_test.rbl` - fast/full scoring parity, true subsequence
  semantics above the lazy threshold, lazy first/last bindings, and maximum
  result selection.
- `tests/app-fzf_slice1_streaming_test.rbl` - preview protocol expansion,
  stale-output rejection, control-character sanitization, bounded streaming
  candidates, multi-select, redraw coalescing, and resize behavior.
- `tests/app-fzf_slice3_edge_cases_test.rbl` - slice 3 hardening coverage for
  helper boundaries, lazy materialization, ANSI fitting, glob/walk helpers,
  preview/history internals, argv validation, matching internals, bindings,
  atomic writes, CLI status codes, persistence, import failures, and file
  collisions.
- `tests/app-fzf_recovery_edge_test.rbl` - recovery coverage for degenerate
  terminal heights, raw-key collection, filter-output separators, usage/version
  text, finished interactive loops, `fz_main`, clamped slices, unsigned parsing,
  missing operands, history snapshot/recover/clear/export failures, unwritable
  writes, argv conflicts, missing inputs, batch scheduling, and safe-write
  cleanup.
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
rb run src/app-fzf.rb --filter '' --walk . --walk-depth 4 --exclude '*.log'
rb run src/app-fzf.rb --walk src --walk-hidden --walk-dirs --tui raw --debounce 40
rb run src/app-fzf.rb --history .fzf_history --history-verify
rb run src/app-fzf.rb --history .fzf_history --repair-history
rb run src/app-fzf.rb --history .fzf_history --history-import old_history.txt
rb run src/app-fzf.rb --stream --candidate-limit 5000 --redraw-ms 50 --filter app --input -
rb run src/app-fzf.rb --stream --preview-command 'bat --color=always {r}' --filter app --input files.txt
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
| `--preview-offset N` | Start the preview at line `N`, at most 10000. |
| `--preview-command CMD` / `--preview-cmd CMD` | Expand `CMD` placeholders into a preview-command request; output is applied only for the current generation/item. |
| `--candidate-limit N` / `--candidate-history-limit N` | Keep at most `N` recent streaming candidates; `0` keeps all (default 0). Aliases: `--stream-limit`, `--memory-limit`. |
| `--redraw-ms N` | Coalesce streaming redraws to at most one per `N` milliseconds (default 30). |
| `--stream` / `--non-interactive` / `--no-tui` | Filter candidates read from stdin without a TUI. |
| `--no-stream` / `--interactive` | Disable non-interactive stream mode. |
| `--header TEXT` | Header shown above the query. |
| `--prompt TEXT` | Prompt prefix. |
| `--width N` | Fixed TUI width, minimum 20, maximum 10000. |
| `--height N` | Fixed TUI height, minimum 5, maximum 10000. |
| `-d, --walk DIR` | Walk `DIR` recursively and use each file path as a candidate. Repeatable; aliases: `--walk-dir`, `--input-dir`, `--dir`. |
| `--walk-depth N` / `--max-depth N` | Stop descending after `N` directory levels (default 64; `0` restores the default). |
| `--walk-hidden` / `--hidden` | Include dot-files and dot-directories while walking. |
| `--walk-dirs` / `--dirs` | Include directory paths as candidates. |
| `--exclude GLOB` / `--walk-exclude GLOB` | Skip walked names or relative paths matching `GLOB`. Repeatable. |
| `--tui MODE` | `line` (default), `raw` single-key polling, or `auto` (currently line mode). |
| `--raw` / `--line` | Shorthand for `--tui raw` or `--tui line`. |
| `--debounce N` / `--debounce-ms N` | Coalesce queued raw keys for `N` milliseconds (default 30). |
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
| `--recover-history` | Restore a missing or corrupt `--history FILE` from its `.bak` snapshot, then exit. |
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

In the default line mode, the TUI reads one line at a time: press Enter after
each key name or command. Raw mode (`--tui raw`) polls single keys instead,
coalesces queued input according to `--debounce`, and treats Enter/Escape as
accept/abort.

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
  results match exactly, including candidate sets above the lazy threshold where
  the bounded fast scorer is selected once for the whole input instead of per
  chunk. The fast scorer preserves full subsequence semantics and produces the
  same scores as the full scorer while skipping per-match position tracking.
- Accepted queries are recorded in `--history` only when non-empty and
  single-line; embedded newlines, carriage returns, NUL bytes, and oversized
  entries are rejected without touching the file. Consecutive duplicates are
  skipped and the oldest entries are dropped past the limit.
- History maintenance is plain-text and deterministic: `--history-verify` reports
  corrupt NUL or oversized lines, `--repair-history` drops them with a `.bak`,
  `--recover-history` restores a missing or unusable primary from `.bak`, and
  recovery also runs before each append.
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
- Walked candidates are returned in sorted path order. Hidden names are skipped
  unless `--walk-hidden` is set; `--exclude` matches either the basename or the
  root-relative path; `--walk-depth` bounds descent. Directory cycles and repeat
  symlink targets are skipped with an ancestor-listing guard plus resolved-path
  tracking.
- `--walk-dirs` adds each directory before its children, and passing a directory
  as a positional input (or through `--input`) automatically walks it.
- Filter results expose `status`/`exit_code` on the result record, and large
  candidate lists materialize only the first page plus overscan.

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
input-byte rejection/skip behavior. The completion suite adds sorted walker
discovery, depth/hidden/exclude/directory controls, automatic directory input,
extended option validation, result-status mapping, debounce and alternate-screen
helpers, preview cleanup, and lazy materialization. The Slice 3 production suite
adds chunk/worker ranking parity above the lazy threshold, the recover-history CLI
action, empty-file persistence, invalid import recovery, and degenerate batch
planning. The edge suite adds fast/full scoring parity, true subsequence
semantics above the lazy threshold, lazy first/last bindings, and maximum-result
selection on lazy states. The recovery edge suite adds coverage for degenerate
heights, raw-key collection, output separators, finished loops, `fz_main`,
clamped ranges, malformed unsigned values, missing operands, history recovery
failures, unwritable writes, argv conflicts, missing inputs, batch planning, and
safe-write cleanup.
