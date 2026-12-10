# app-markdown

Render Markdown files to HTML fragments with a pure-Redblue CommonMark-style parser.

## Usage

```sh
rb run src/main.rb <file.md>
rb run src/main.rb render <file.md> [--output <file.html>] [--standalone] [--safe]
rb run src/main.rb build --source <dir> --output <dir> [options]
rb run src/main.rb outline <file.md>
rb run src/main.rb toc <file.md>
rb run src/main.rb doc-status|doc-hash|doc-load|doc-backup|doc-recover <file.md>
rb run src/main.rb doc-save <file.md> --text <value> [--expected <hash>]
rb run src/main.rb --help
```

The rendered HTML fragment is written to standard output unless `--output` is
given. Builds are incremental when caching is enabled.

### Build options

- `--source`, `--input`, `--source-dir`: directory of Markdown files.
- `--output`, `--out`, `--output-dir`: directory for generated HTML.
- `--cache` / `--no-cache`: enable or disable the build cache (default on).
- `--cache-file`: explicit cache path.
- `--cache-backup` / `--no-cache-backup`: keep a sealed backup (default on).
- `--lock` / `--no-lock`: hold an advisory build lock.
- `--lock-file`: explicit lock path.
- `--prune`: remove outputs whose sources disappeared from the cache.
- `--flat`: write every output directly into the output directory.
- `--lenient` / `--strict`: continue past bad sources or abort on them.
- `--max-bytes`: reject sources larger than the given byte limit.
- `--max-files`: reject a build whose discovered source count exceeds the limit
  (default 10000). This guards against pointing `--source` at a huge tree by
  mistake.
- `--max-depth`: limit directory traversal depth below the source root
  (default 64; `0` scans only the root). Deeper subtrees are ignored.
- `--include-hidden` / `--no-hidden`: include dotfiles and dot-directories in
  discovery, or ignore them (default).
- `--fail-empty` / `--allow-empty`: fail when discovery finds no Markdown
  sources, or report an empty build as success (default).
- `--safe` / `--unsafe`: escape raw HTML and block non-web URL schemes, or
  restore raw rendering (default).
- `--dry-run`: report the work without writing outputs or the cache, including
  how many stale outputs `--prune` would remove.
- `--report-json`: print the build result as JSON.

The cache and lock files are part of the build's reserved path set. A build
fails before writing anything when `--cache-file` or `--lock-file` would
overwrite a Markdown source or a planned HTML output, and when the lock path is
the cache path itself. A cache path that is a directory is also rejected up
front.

Builds map each source to one output path. If two sources would write the same
output (for example `a.md` and `a.markdown`, or nested files under `--flat`),
a strict build fails before writing and a lenient build keeps the first
deterministic source while reporting the collision as an error.

A strict build also checks every planned output's parent directory before it
writes anything. If a nested source would need an output directory that does
not exist, the build fails without producing a partial output tree and suggests
creating the directory or using `--flat`. A lenient build records the write
failure and keeps processing the remaining sources.

### Document and page options

- `--standalone`: render a complete HTML5 document instead of a fragment.
- `--title`, `--lang`, `--css`, `--style`: control document metadata.
- `--toc` / `--no-toc`: include a heading table of contents (default off).
- `--ids` / `--no-ids`: add deterministic heading anchors (default on).
- `--safe` / `--sanitize`: escape raw HTML blocks and inline HTML, and replace
  `javascript:`, `data:`, `vbscript:` and `file:` destinations with `#`.
- `--max-bytes`: reject a rendered source or a saved document larger than the
  given byte limit (default 16 MiB). `doc-save` also uses it to bound
  `--text-file` before reading.
- `--text`, `--text-file`: document content for `doc-save`.
- `--expected`: compare-and-swap hash for `doc-save`.
- `--backup`: keep a `*.bak` copy when saving a document.
- `--recover`: restore a document from its backup with `doc-load`.

`outline` prints the heading structure as JSON with level, text and unique
slug. `toc` prints a nested HTML table of contents that links to those slugs.

Options accept both `--name value` and `--name=value`. `--` ends option
parsing, and a bare positional path still renders a file for compatibility.

### Maintenance commands

```sh
rb run src/main.rb version
rb run src/main.rb cache-status|--cache-file <path>
rb run src/main.rb cache-health|--cache-file <path>
rb run src/main.rb cache-verify|--cache-file <path>
rb run src/main.rb cache-backup|--cache-file <path>
rb run src/main.rb cache-restore|--cache-file <path>
rb run src/main.rb cache-repair|--cache-file <path>
rb run src/main.rb cache-quarantine|--cache-file <path>
rb run src/main.rb clean|--cache-file <path> [--lock-file <path>]
rb run src/main.rb lock-status|--lock-file <path>
rb run src/main.rb lock-acquire|lock-refresh|lock-release|--lock-file <path> [--session <id>]
rb run src/main.rb lock-remove-stale|--lock-file <path>
rb run src/main.rb doc-restore|doc-quarantine <file.md>
```

`cache-verify` reports cached outputs that are present, missing, or fail their
recorded checksum. `cache-backup` seals the current cache into `*.bak` and
`cache-restore` copies a valid `*.bak` back over the primary cache.
`doc-restore` copies a document's `*.bak` back over the primary file, while
`doc-quarantine` moves an unreadable document aside as `*.corrupt.*`.
`doc-save` uses an atomic write, optionally with a backup or an expected hash,
and `doc-recover` restores a document from its `*.bak` copy.
An explicit empty `--text=` truncates a document, and `--backup` composes with
`--expected` so a compare-and-swap save still preserves the previous version.
Every maintenance command accepts `--help`.

Locks can be inspected and managed from the CLI. `lock-acquire` takes an
advisory lock (reclaiming stale owners), `lock-refresh` renews the current
process's lock, and `lock-release` removes it. Pass `--session` to acquire with
a stable identifier and to require that same identifier when refreshing or
releasing. `lock-remove-stale` only removes a lock whose owner is no longer
alive or whose epoch has expired.

Documents and caches are written through temporary files and atomic renames.
Cache payloads are sealed with a checksum; corrupt caches can be backed up,
recovered from `*.bak`, quarantined as `*.corrupt`, or repaired. Locks record a
PID, session and epoch, and stale locks are reclaimed automatically. When a PID
is reused, a lock with an expired epoch is reclaimed even if the session string
differs; a fresh live session still blocks a competing acquire.
`clean` removes the cache, its backup and quarantine files, temporary write
siblings, and the derived lock, including timestamped `*.corrupt.*` and
`*.tmp.*` artifacts left by earlier interrupted runs. `cache-status` and
`cache-verify` accept `--report-json` for machine-readable diagnostics.

## Supported syntax

- Paragraphs, soft breaks, and hard breaks.
- ATX and setext headings.
- Emphasis, strong emphasis, inline code spans, and escaped punctuation.
- Fenced and indented code blocks.
- Block quotes, including nested and lazily continued quotes.
- Tight and loose ordered and unordered lists, including nested lists.
- Inline links, reference links, images, URI autolinks, and email autolinks.
- HTML blocks, inline HTML, comments, and character entities.
- Thematic breaks.

## Example

Input:

```markdown
# Hello

> **Markdown** in Redblue

- one
- two
```

Output:

```html
<h1>Hello</h1>
<blockquote>
<p><strong>Markdown</strong> in Redblue</p>
</blockquote>
<ul>
<li>one</li>
<li>two</li>
</ul>
```

## Tests

Run from this directory:

```sh
rb test
```
