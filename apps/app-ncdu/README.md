# app-ncdu

A pure-Redblue disk-usage explorer inspired by `ncdu`. It scans a directory
tree, totals each directory, and shows the biggest entries first with
human-readable sizes, percentage bars, and drill-down navigation.

## Features

- Incremental scanner state machine with an explicit walk stack, plus
  `tui_open_incremental`/`tui_pump` for live progress before the tree finishes.
- Bounded event queue (`--queue-limit`) so a renderer can consume partial
  results without letting memory grow with the tree.
- Per-directory sizes sorted descending with UTF-8 byte sizes, percentages,
  and proportional bars.
- TUI drill-down with arrow keys, `enter`/`l`, and `left`/`h` navigation.
- `--one-file-system` traversal guards using `/proc/self/mounts` or a supplied
  mount table; boundary directories are shown but not descended into.
- Confirmed deletion (`d` then `y`) of a file or directory followed by a rescan
  of the parent. Deletion first tries a safe unlink so a directory symlink is
  removed without walking its target. Paths that are empty, contain `..`, point
  at the scan root, or resolve outside the scanned tree are refused before any
  filesystem call.
- Scans can be cancelled cooperatively (`scanner_cancel`) without raising, which
  releases queued work and lets an interactive caller stop a large walk.
- Permission-denied and read failures become warnings in the node tree and the
  footer instead of aborting the scan.
- Repeatable `--exclude` globs (`*` and `?`) skip matching files, names, or path
  fragments while keeping the rest of the scan intact.
- Repeated directory signatures and ancestor paths stop symlink-style loops.
- Terminal resize events (`resize WIDTH HEIGHT`) preserve the selected path and
  clip every rendered line to the new width.
- JSON output and a deterministic one-frame mode for scripts and tests.

## Usage

From `apps/app-ncdu`:

```sh
rb run src/app-ncdu.rbl --once tests/fixtures/tree
rb run src/app-ncdu.rbl --json tests/fixtures/tree
rb run src/app-ncdu.rbl --tui tests/fixtures/tree
rb run src/app-ncdu.rbl --one-file-system --once /var
rb run src/app-ncdu.rbl --keys down,right,left,r tests/fixtures/tree
```

Without `--tui` the command prints one frame and exits, which keeps automated
runs safe. `--keys` replays a comma-separated key list without a terminal.

## Options

| Option | Description |
| --- | --- |
| `-x, --one-file-system` | Do not descend across mount boundaries. |
| `--mount-table FILE` | Mount table text or a file path used by `--one-file-system`. |
| `-j, --concurrency N` | Bounded traversal policy, clamped to 1-32. |
| `--queue-limit N` | Scanner event queue capacity. |
| `--max-depth N` | Maximum traversal depth, clamped to 1-128. |
| `--no-hidden` | Hide dotfiles (included by default, like ncdu). |
| `-X, --exclude PATTERN` | Skip entries matching a `*`/`?` glob (repeatable). |
| `--bars` / `--no-bars` | Show or hide percentage bars. |
| `--bar-width N` | Bar width in characters. |
| `--min-size N` | Hide entries smaller than N bytes. |
| `--width N`, `--height N` | Initial terminal size. |
| `--tui` | Start the interactive line-oriented TUI. |
| `--once` | Render one frame and exit. |
| `--keys LIST` | Replay comma-separated keys without a terminal. |
| `--json` | Emit the scan as JSON. |
| `-h, --help`, `-V, --version` | Help and version. |

## Keys

`up`/`down` or `k`/`j` move, `right`/`enter`/`l` drill into a directory,
`left`/`h` go back, `d` asks to delete the selected entry, `y` confirms,
`n` cancels, `r` rescans, `resize WIDTH HEIGHT` simulates a terminal resize,
and `q` quits.

Redblue has no threads, raw terminal, `stat`/`lstat`, or `readlink` API. The
scanner therefore runs cooperatively and input is line-oriented. These gaps and
their workarounds are recorded in `docs/ledger/app-ncdu.md`.
