# app-tldr

`app-tldr` is a pure-Redblue, offline tldr cheatsheet browser. It reads bundled
Markdown pages, resolves the best page for a command on the requested platform
and language, and renders examples with optional ANSI placeholder highlighting.
A checksummed index cache keeps repeat lookups fast, and corrupt cache files are
quarantined and rebuilt automatically.

## Features

- Fuzzy command search with exact and prefix matches ranked ahead of scattered
  subsequence matches, plus bounded typo-tolerant matching for swapped or
  mistyped characters.
- Deterministic page variants: platform and language are resolved in a fixed
  order, with `common/en` as the final fallback. Regional languages such as
  `pt_BR` fall back to their base language (`pt`) before English.
- Platform aliases for common spellings such as `macos`/`darwin` to `osx` and
  `win32` to `windows`.
- Language variants through `pages.<language>/...` directories or a
  `command.<language>.md` filename suffix, with `-` and `_` region spellings
  normalized to a canonical key.
- Markdown page parsing for titles, `>` descriptions, and `- description`
  examples with backtick commands.
- Plain-text rendering by default, with `{{placeholder}}` highlighting when
  color is explicitly enabled.
- A single-line checksummed cache (`<sha256> <json>`) written through a unique
  temporary file and an atomic rename. The checksum detects accidental
  corruption, not a deliberate forgery, so cache content is sanitized exactly
  like page content.
- Control-sequence sanitization for page titles, descriptions, examples, command
  names, source paths, search results, JSON output and error messages, including
  C0 controls (except tab/newline), DEL, and the C1 range `U+0080`-`U+009F`.
- The previous good cache is kept as `FILE.bak`; a corrupt primary is renamed to
  `FILE.corrupt.<token>` and replaced from the backup or a fresh page walk.
- Cache metadata is validated strictly: the stored count must equal the page
  list length, and `app_version`, `generated_at`, `epoch`, and `root` must have
  the expected types. Interrupted temporary files are ignored and same-token
  retries are cleaned before the atomic swap.
- JSON output for pages, search results, lists, and index statistics.
- Bounded page walks that reject symlinked directories, detect directory cycles,
  cap directory/file/entry counts, bound per-directory fan-out and cumulative
  serialized index bytes, reject oversized pages, and refuse to cache a partial
  index.
- Deterministic tests that use fixed page fixtures and temporary cache paths.

## Requirements

- Redblue 0.15.0 or newer (`rb` on `PATH`). The manifest targets language `0.2.0`.
- No network access and no third-party dependencies.

## Run

From `apps/app-tldr`:

```sh
rb run src/app-tldr.rb tar
rb run src/app-tldr.rb --platform linux --language fr tar
rb run src/app-tldr.rb --search git
rb run src/app-tldr.rb --list
rb run src/app-tldr.rb --index
rb run src/app-tldr.rb --no-cache --json alpha
rb run src/app-tldr.rb --pages tests/fixtures/pages --cache /tmp/tldr.index alpha
```

The default pages directory is `pages` and the default cache is `.tldr.index`,
both relative to the current working directory. Use `--no-cache` to walk pages
directly without writing an index.

## Options

| Option | Meaning |
|---|---|
| `--pages DIR` | bundled Markdown pages directory (default `pages`) |
| `--cache FILE` | checksummed index cache (default `.tldr.index`) |
| `--rebuild` | rebuild the index even when the cache is valid |
| `--no-cache` | read pages directly without a cache file |
| `--platform NAME` | target platform: `common`, `linux`, `osx`, `windows`, ... |
| `--language LANG` | preferred page language (default `en`) |
| `--search QUERY` | rank fuzzy command matches |
| `--list [QUERY]` | list commands, optionally filtered |
| `--limit N` | cap search or list results |
| `--index`, `--stats` | show index statistics |
| `--json` | print pages or matches as JSON |
| `--show-source` | include the page path in rendered output |
| `--color[=MODE]` | `auto`, `always`, or `never`; bare `--color` means always |
| `--no-color` | disable ANSI color |
| `--tty` / `--no-tty` | override color auto-detection |
| `--help`, `-h` | show help |
| `--version`, `-V` | show the version |

Value options accept both `--flag=value` and `--flag value` forms.

## Page layout

Pages are Markdown files below the configured root. A simple bundled tree looks
like this:

```text
pages/
  common/
    tar.md
  linux/
    ip.md
  osx/
    open.md
  pages.fr/
    common/
      tar.md
```

The parser derives the command, platform, and language from the relative path.
It also accepts a language suffix such as `pages/linux/beta.fr.md`. The lookup
order is:

1. requested platform + requested language
2. requested platform + English
3. common + requested language
4. common + English

The first match wins. A missing page reports an error and a ranked suggestion
list when one is available.

## Cache and recovery

The cache is one line containing the SHA-256 of the JSON body, a space, the JSON
body, and a trailing newline. Before replacing an existing cache, a valid copy
is written to `FILE.bak`. Writes use a unique temporary path
(`FILE.tmp.<token>`) and an atomic rename, so concurrent writers cannot share a
temporary filename.

On startup a corrupt, truncated, oversized, or structurally invalid cache is
renamed to `FILE.corrupt.<token>`. A valid backup is restored when available;
otherwise the pages are walked again. Oversized indexes and trailing data are
rejected. The cache stores the canonical absolute pages root, so changing
`--pages` (or running the same relative path from another directory) triggers a
rebuild instead of returning stale pages from a different tree. A cache is never
accepted when its pages directory is missing.

Treat the cache as untrusted input. Its SHA-256 checksum detects accidental
corruption, not tampering: anyone who can write the cache can recompute it. Page
`title` and `description` fields must be text, and all cache fields are
sanitized before they are returned or displayed, including C0/C1 controls. A
repository that ships a cache should rebuild with `--rebuild` or bypass it with
`--no-cache`.

If a fresh index is built but the cache cannot be written (for example because
it exceeds the size limit or its parent directory is missing), the CLI still
serves the freshly built index and prints a warning. A page walk that hits an
unreadable path, a directory cycle, a symlinked directory, a size limit, or the
depth/file/directory budget fails instead of caching a partial page set.

## Core limitations

Redblue currently exposes no process-exit, TTY-detection, file-locking, fsync,
or process-execution API. As a result:

- `--color=auto` deliberately falls back to plain text unless `--tty` is given,
  because stdout cannot be probed for terminal support or `NO_COLOR`/`TERM`
  without an environment API.
- A missing page returns `exit_code: 1` in the result record and prints an
  error. The CLI entry point deliberately triggers a documented assertion when
  the result is not successful, so the process exits nonzero (always status 1)
  even though Redblue exposes no API for choosing an arbitrary status code.
- Cache writes use unique temporary files and atomic renames, but there is no
  cross-process lock or fsync guarantee.
- No `lstat`, `readlink`, `realpath`, or `stat` API exists. Symlinked directories
  are rejected by listing probes and walk budgets, but a final-component file
  symlink (for example `pages/common/leak.md -> /etc/hostname`) cannot be
  distinguished from a regular file and would be followed.
- There is no pre-read size or streaming API. Page and cache size limits are
  enforced after the file is read, so a very large file can still consume
  memory before it is rejected.
- There is no pager or shell execution; output is printed directly.

These gaps are recorded in `docs/ledger/app-tldr.md` with
`[BLOCKED_BY_CORE]`.

## Tests

From `apps/app-tldr`:

```sh
rb test
```

The tests cover page identity parsing (including parent-directory segments),
deterministic index ordering, variant resolution and regional-language
fallbacks, fuzzy ranking and typo tolerance, Markdown parsing, rendering and
color/TTY modes, control-sequence (C0/C1) sanitization from pages and forged
caches, non-text cache fields, strict cache metadata and count validation,
checksum validation, canonical cache roots, missing roots, cache recovery,
backup restoration, refused cache writes, repeated and interleaved atomic
writes, stale temporary files, walk errors, symlinked directories, depth and
entry/queue budgets, cumulative index-size rejection, token and query bounds,
option parsing (including numeric overflow), large page sets, and CLI behavior.
