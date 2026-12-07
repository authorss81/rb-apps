# app-broot

A deterministic Miller-column file browser with lazy directory loading, fuzzy
path navigation, a preview pane, multi-selection, conflict-checked bulk rename,
trash-aware delete, and an undo journal, written in pure Redblue.

Directory scans and all browser mutations are pure functions over explicit
records so they can be tested without a terminal. The interactive loop is
line-oriented because Redblue 0.15 exposes no raw key or terminal-size API.

## Core limitations

Redblue 0.15 has no process-execution, thread, asynchronous filesystem, or
directory-creation API. app-broot therefore:

- accepts preview outcomes from an injected capture file or direct test record
  instead of launching preview subprocesses itself;
- treats live preview as unavailable when no injected outcome is supplied;
- requires preview, trash, and journal directories to exist before use;
- uses fixed width and height values that can be changed with `--width`,
  `--height`, or the `resize W H` command;
- rejects known special preview paths (`/dev`, `/proc`, `/sys`) and paths
  outside the browsed root, but cannot detect a final-component symlink or cap
  a read before it happens because Redblue exposes no `lstat`/`realpath`/size
  or streaming read API.

These limitations are recorded as `[BLOCKED_BY_CORE]` in
`docs/ledger/app-broot.md`.

## Features

- Miller columns with directory-first, case-insensitive ordering.
- Hidden-file filtering with `--hidden`.
- Lazy pending scans and refresh without losing the selected entry.
- Fuzzy filtering for the active column.
- Fuzzy nested path opening such as `f src/mod/alpha`.
- Multi-selection with mark, mark-all, clear-marks, and selection-first target
  resolution.
- Timeout-bounded, output-capped, control-character-sanitized preview outcomes.
- Safe local text preview fallback for files without a captured outcome.
- Rename plans that reject invalid names, cross-directory targets, existing
  targets, and duplicate targets before applying any rename.
- Rollback if a rename or trash move fails partway through.
- Trash-aware delete with unique timestamped targets.
- JSON undo journal for renames and trash moves, with last-applied undo.
- Deterministic `--once`, `--json`, and line-oriented interactive modes.

## Layout

- `src/app-broot.rb` - entry point that imports and runs the core module.
- `src/modules/app_broot_core.rb` - scanning, navigation, preview, rename,
  delete, journal, rendering, commands, and CLI.
- `modules -> src/modules` - import link used by the CLI and tests.
- `tests/app-broot_test.rb` - deterministic unit and integration tests.
- `tests/fixtures/tree/` - fixed directory tree used by tests.
- `tests/modules -> ../src/modules` - import link used by `rb test`.
- `rb.toml` / `redblue.manifest` - project metadata.

## Usage

From `apps/app-broot`:

```sh
rb run src/app-broot.rb
rb run src/app-broot.rb --root tests/fixtures/tree --hidden
rb run src/app-broot.rb --once --root tests/fixtures/tree
rb run src/app-broot.rb --json --root tests/fixtures/tree
rb run src/app-broot.rb --preview-capture captures.json --root tests/fixtures/tree
rb test
```

## Options

| Option | Description |
| --- | --- |
| `--root PATH` | Directory to browse. Defaults to `.`. |
| `--width N` | Fixed terminal width, 20-400. |
| `--height N` | Fixed terminal height, 5-200. |
| `--page-size N` | Rows per column, 1-200. |
| `--preview` / `--no-preview` | Enable or disable the preview pane. |
| `--preview-timeout S` | Preview budget in seconds, 0.1-3600. |
| `--preview-lines N` | Maximum preview lines, 1-500. |
| `--preview-capture FILE` | JSON list of `{path, outcome}` records. |
| `--trash-dir PATH` | Existing directory used for trash-aware delete. |
| `--journal PATH` | Undo journal path. Defaults to `ROOT/.app-broot-journal.json`. |
| `--hidden` / `--no-hidden` | Show or hide dotfiles. |
| `--once` | Print one rendered frame and exit. |
| `--json` | Print one JSON state and exit. Implies `--once`. |
| `-h, --help` | Print usage. |
| `-V, --version` | Print the version. |

## Interactive commands

The TUI reads one command per line and waits for Enter.

| Input | Action |
| --- | --- |
| `j` / `down` / `next` | Move down. |
| `k` / `up` / `prev` | Move up. |
| `g` / `home` / `first` | Move to the first entry. |
| `end` / `last` | Move to the last entry. |
| `l` / `right` / `open` / `enter` | Open the selected directory or refresh the file preview. |
| `l QUERY` / `enter QUERY` | Fuzzy-open a nested path. |
| `h` / `left` / `back` | Go back one column, or clear the active filter at the first column. |
| `p` / `parent` | Open the parent directory. |
| `/TEXT` or `filter TEXT` | Fuzzy-filter the active column. |
| `clear-filter` | Clear the active filter. |
| `f QUERY` / `find QUERY` | Fuzzy-open a nested path. |
| `space` / `mark` / `toggle` | Toggle a mark. |
| `a` / `mark-all` / `select-all` | Mark every visible entry. |
| `clear-marks` / `unmark-all` | Clear all marks. |
| `preview` | Refresh the preview pane. |
| `r` / `refresh` / `reload` | Rescan the active column and refresh preview. |
| `rename PATTERN REPLACEMENT` | Bulk-rename marked entries, or the selected entry. |
| `delete` / `trash` / `rm` | Move targets to `--trash-dir`, or delete them if none is set. |
| `u` / `undo` | Undo the last journaled rename or trash move. |
| `resize W H` | Change the simulated terminal size. |
| `journal PATH` | Change the journal path for this session. |
| `trash-dir PATH` | Change the trash directory for this session. |
| `?` / `help` | Toggle the help line. |
| `q` / `quit` / `exit` | Quit. A blank line also quits. |

## Preview captures

A capture file is a JSON list of records with a `path` and an `outcome`. The
outcome may contain `ok`, `stdout`, `stderr`, `elapsed`, `exit_code`, and
`timed_out`. Captured output is capped at 500 lines, 160 columns, and 64 KiB,
and all control bytes except newlines are sanitized before rendering.

Without a capture, regular files are read directly with the same caps and
sanitization; directories show an open hint. Preview reads reject known special
paths and lexically outside-root paths, and the journal is bounded by entry
count and serialized byte size. A final-component symlink cannot be
distinguished from a regular file, and the read cap is applied after the whole
file is read; both gaps are [BLOCKED_BY_CORE] as BROOT-005. Live subprocess
execution is the only preview mode that is blocked by the Redblue core API.
