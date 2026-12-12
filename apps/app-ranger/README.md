# app-ranger

A keyboard-driven terminal file manager written in pure Redblue. It renders
parent, current and preview panes; navigates with vim keys; toggles hidden
files; previews text files and directory contents; and performs copy, move and
delete operations behind an explicit confirmation step.

## Layout

- `src/app-ranger.rbl` - entry point.
- `src/modules/app_ranger_core.rbl` - filesystem model, preview worker,
  renderer, input dispatcher, safe file-operation planner and CLI.
- `tests/app-ranger_test.rbl` - deterministic unit and integration tests.
- `tests/fixtures/tree/` - fixed directory tree used by tests.
- `modules -> src/modules` and `tests/modules -> ../src/modules` - import links.

## Usage

```sh
rb run src/app-ranger.rbl
rb run src/app-ranger.rbl --root tests/fixtures/tree --hidden
rb run src/app-ranger.rbl --once
rb run src/app-ranger.rbl --json
rb test
```

## Keys and commands

The TUI reads one command per line. The same dispatcher is available to tests
through `app_ranger_core.apply_command`.

| Input | Action |
| --- | --- |
| `j` / `k` | Move down / up. |
| `g` / `G` | Select first / last entry. |
| `h` / `p` / `parent` | Open the parent directory. |
| `l` / `enter` / `open` | Enter the selected directory. |
| `.` / `hidden` | Toggle dotfiles in all panes. |
| `copy DEST` | Plan a copy into `DEST`; asks for confirmation. |
| `move DEST` | Plan a move into `DEST`; asks for confirmation. |
| `delete` / `rm` | Plan a delete; asks for confirmation. |
| `yes` / `no` | Confirm or cancel the pending operation. |
| `resize W H` | Simulate a terminal resize. |
| `refresh` / `r` | Rescan the current directory. |
| `preview` | Refresh the preview worker result. |
| `?` / `help` | Toggle the help line. |
| `q` / `quit` | Quit. |

Copy, move and delete plans reject missing sources, existing targets, same-path
targets, moving a directory into itself, and deleting the current directory or
root. Failed moves are rolled back, failed copies remove the partial targets,
and failed deletes report that permanent deletion cannot be rolled back.

## Core limitations

Redblue exposes no raw key events, terminal-size query, threads, asynchronous
execution, directory-creation API, or streaming reads. app-ranger therefore:

- reads commands one per line and uses `--width`/`--height` plus `resize`;
- runs the preview worker cooperatively rather than on a thread;
- cannot create directories, so directory copy is reported as
  `[BLOCKED_BY_CORE]` rather than emulated unsafely;
- reads whole files before applying preview line and width caps.

These gaps are recorded in `docs/ledger/app-ranger.md`.
