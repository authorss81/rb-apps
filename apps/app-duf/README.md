# app-duf

Parallel-style disk-usage analyzer with a treemap TUI, depth-limited summaries,
glob excludes and a stable JSON mode for scripting, implemented in pure Redblue.

## Usage

```sh
rb run src/app-duf.rbl [options] [paths]
rb run src/app-duf.rbl --tui [paths]
rb run src/app-duf.rbl --json [paths]
```

Key options: `--depth N`, `--max-depth N`, `--exclude GLOB`, `--hidden`,
`--dirs-only`, `--min-size N`, `--apparent`, `--allocated`,
`--hard-links count|unique`, `--follow-symlinks`, `--one-file-system`,
`--mount-table FILE`, `--sort FIELD`, `--asc/--desc`, `--bar-width N`,
`--no-bars`, `--width N`, `--height N`, `--json`, `--tui`, `--help`,
`--version`.

TUI keys: `j`/`k` move, `enter`/`right` drill down, `h`/`left` go up,
`s` cycle sort field, `S` reverse, `r` rescan, `q` quit.

## Tests

```sh
rb test
```

The suite uses deterministic fixtures under `tests/fixtures/`, including a
crafted symlink loop and a golden JSON report, plus injectable filesystem
hooks for permission failures, sparse files and hard-link identity.
