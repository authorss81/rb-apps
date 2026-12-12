# app-ssg

A small, deterministic static site generator written in pure Redblue. It reads
Markdown files with optional YAML-style frontmatter, renders them to clean HTML,
and wraps each page in a template.

## Features

- Markdown blocks: headings, paragraphs, block quotes, nested lists, fenced and
  indented code, thematic breaks, setext headings and hard line breaks.
- Inline Markdown: emphasis, strong emphasis, code spans, escapes, links,
  images, autolinks and HTML escaping.
- Frontmatter values: text, quoted text, numbers, booleans, null/nothing, inline
  lists and block lists. Comments and CRLF input are supported.
- Templates: escaped `{{ value }}` and raw `{{{ value }}}` interpolation,
  nested lookups, `{% if %}`, `{% else %}`, `{% for %}`, `{% include %}` and
  `{# comments #}`.
- Template expressions: comparisons, `and`, `or`, `not`, `in`, parentheses and
  filters such as `upper`, `lower`, `trim`, `escape`, `length`, `default`,
  `join`, `first`, `last` and `reverse`.
- Page defaults derived from filenames: title, slug, date, output path and URL.
- Page metadata: automatic excerpts from the first body paragraph plus
  `word_count` and `reading_time` (200 words per minute). Authored `excerpt`
  values are preserved.
- Draft filtering, per-page layouts, site values and deterministic slug-sorted
  output.
- Taxonomy pages for `tags` and `categories` (or custom frontmatter fields),
  with flat or nested output and safe fallbacks when directories are missing.
  Terms that slugify to the same value are merged and each page is counted once.
- RSS 2.0 feeds and XML sitemaps with absolute URLs, XML escaping, date
  formatting, draft filtering, repeated-location deduplication and deterministic
  ordering. Feed items without a URL are skipped.
- Incremental rebuilds backed by a JSON cache: unchanged pages are skipped,
  changed pages are rebuilt, deleted pages and pages that become drafts can be
  pruned from the output, and tampered or missing outputs are rebuilt. Malformed
  cache records are ignored instead of failing the build.
- Dependency-tracked watch mode that hashes content, layouts, partials and site
  configuration, then reports changed files and affected sources.
- Persistence hardening: the cache is written atomically and sealed with a
  SHA-256 checksum. With `--cache-backup` a `.bak` copy is kept, and corrupt,
  truncated or empty primary caches are transparently recovered from the
  backup. Malformed, stale-version or checksum-mismatched caches are ignored
  instead of crashing the build, and corrupt primaries are never copied over a
  good backup. `cache_health`/`cache-status` report primary and backup state,
  `cache_quarantine` preserves an unreadable cache as a `.corrupt` file before
  recovery, and `cache_repair`/`cache-repair` restore a corrupt primary from a
  good backup in one step.
- Concurrency hardening: `--lock` guards a build with an advisory lock file.
  Live owners block competing builds, while stale, dead-process, malformed or
  abandoned locks are reclaimed safely. Locks carry a session id, can be
  refreshed with `lock_refresh`, and are only released by the owning
  pid/session pair. Refreshes update the heartbeat while preserving the
  original acquisition time. Locks are released even when a build fails, and
  page, artifact and cache writes are atomic.
- Error recovery and safety: `--lenient` keeps building valid pages when one
  source file is malformed, and unsafe output paths that escape the output
  directory are rejected. `clean` removes generated outputs, custom feed,
  sitemap and lock files, and cache state without touching content or deleting
  cache entries that point outside the output directory.
- CLI completeness: `version`, `clean`, `cache-status`, `cache-repair`,
  `lock-status`,
  command-level `--help`, `--name=value` options (including explicit boolean
  values such as `--drafts=no` and `--no-cache=false`) and descriptive
  validation errors for unknown flags, missing values (even when followed by
  another flag) and invalid numbers.

## Layout

- `src/app-ssg.rbl` - canonical pure-Redblue entry point.
- `src/app-ssg.rb` - frontmatter parser, Markdown renderer, template engine,
  site builder, persistence/concurrency helpers and CLI.
- `tests/app-ssg_test.rb` - deterministic unit and integration tests.
- `tests/app-ssg_hardening_test.rbl` - persistence, locking, recovery, CLI and
  edge-case tests.
- `tests/app-ssg_edge_cases_test.rbl` - recovery, cleanup safety, missing-value
  validation and path-traversal edge cases.
- `tests/app-ssg_slice3_test.rbl` - page metadata, cache health/quarantine, lock
  heartbeat/session ownership and status-command tests.
- `tests/app-ssg_slice3_edge_test.rbl` - draft-to-pruned-output transitions,
  full cache checksum coverage, atomic replacement and clean-preview edges.
- `tests/app-ssg_slice3_integrity_test.rbl` - sealed saves, backup rotation,
  recoverable-cache CLI reporting, watch pruning and stale-lock build recovery.
- `tests/app-ssg_production_test.rbl` - explicit boolean CLI values, cache
  health/repair integration, backup recovery during builds, external state
  cleanup and unknown-owner locking tests.
- `tests/app-ssg_slice3_resilience_test.rbl` - heartbeat timestamp retention,
  cache record normalization, persistence failure handling, missing-primary
  recovery, quarantine of empty/truncated caches, CLI alias coverage and
  repeated atomic replacement tests.
- `tests/app-ssg_public_api_edge_test.rbl` - edge-case and failure coverage for
  every public helper not exercised directly by the other suites, including
  malformed expressions, empty maps, taxonomy fallbacks, cache/artifact
  replacement, watch aliases and CLI option errors.
- `tests/app-ssg_slice3_persistence_cli_edges_test.rbl` - clamped helper
  boundaries, delimiter records, unrecoverable cache health, byte-preserving
  quarantine, foreign lock ownership, malformed site values, directory write
  failures and failed builds that must still release their lock.
- `tests/fixtures/` - content, layout and output fixtures used by the tests.
- `redblue.manifest` / `rb.toml` - project metadata.

## Run

From `apps/app-ssg`:

```sh
rb run src/app-ssg.rb build --content content --output public --layout layout.html
rb run src/app-ssg.rb build --cache --taxonomy tags,categories --feed --sitemap --base-url https://example.com
rb run src/app-ssg.rb build --cache --lock
rb run src/app-ssg.rb watch --cache --once
rb run src/app-ssg.rb render content/index.md --layout layout.html
rb run src/app-ssg.rb clean --output public
rb run src/app-ssg.rb cache-status --cache-file public/.ssg-cache.json
rb run src/app-ssg.rb cache-repair --cache-file public/.ssg-cache.json
rb run src/app-ssg.rb lock-status --lock-file public/.ssg-cache.json.lock
rb run src/app-ssg.rb version
rb run src/app-ssg.rb --help
rb test
```

`build` accepts `--content DIR`, `--output DIR`, `--layout FILE`, `--drafts`,
`--dry-run`, `--prune`, `--lenient`, `--partials-dir DIR` and repeated
`--site KEY=VALUE` options. Incremental options are `--cache`,
`--cache-file FILE`, `--cache-path FILE`, `--cache-backup`,
`--no-cache-backup`, `--no-cache-recover` and `--incremental`. Concurrency
options are `--lock`, `--no-lock` and `--lock-file FILE`. Artifact options are
`--artifacts`, `--sitemap [FILE]`, `--feed [FILE]`, `--rss [FILE]`,
`--taxonomy [NAMES]`, `--taxonomy-dir DIR`, `--taxonomy-flat`, `--base-url URL`,
`--feed-title T` and `--feed-description D`. Any option may also be written as
`--name=value`. Feed and sitemap output requires an absolute base URL from
`--base-url` or a `site.url` value; the builder reports a configuration error
instead of emitting relative URLs. `watch` accepts the same build options plus
`--once`, `--iterations N` and `--interval SECONDS`. `render` accepts a Markdown
file and an optional `--layout FILE`. `clean` accepts `--content DIR`,
`--output DIR`, `--cache-file FILE` and `--dry-run`.

The output directory must already exist because Redblue has no directory
creation API; the builder reports a clear error instead of creating it.

## Content

A content file may start with a frontmatter block:

```markdown
---
title: Hello World
date: 2024-01-02
tags: [intro, redblue]
draft: no
---
# Hello

This is **Markdown**.
```

The builder derives `title`, `slug`, `date`, `output` and `url` when they are
missing. Files named like `2024-01-02-first-post.md` take their date from the
filename.

## Template API

The builder exposes these values while rendering a layout:

- `page` - the page frontmatter plus `content`, `slug`, `output`, `url`,
  `source` and `filename`.
- `content` - the rendered Markdown body.
- `site` - values passed through `--site` or the `site` build option.
- `pages` - the list of page records, sorted by slug.

```html
<!doctype html>
<html>
<body>
  <h1>{{ page.title }}</h1>
  {{{ content }}}
  <ul>
    {% for item in pages %}
      <li><a href="{{ item.url }}">{{ item.title }}</a></li>
    {% endfor %}
  </ul>
</body>
</html>
```

## Module API

The builder result also exposes `rebuilt`, `skipped`, `removed`, `artifacts`,
`taxonomy_pages`, `taxonomies`, `dependencies`, `snapshot`, `cache`,
`cache_path`, `cache_message`, `cache_errors`, `cache_recovered`,
`cache_source`, `lock_path` and `lock_stale`. Pages also expose `excerpt`,
`word_count` and `reading_time`. Feed, sitemap and taxonomy helpers
are available directly, for example `AppSsg.render_feed(pages, options)`,
`AppSsg.build_feed(pages, options)`, `AppSsg.render_sitemap(pages, options)`,
`AppSsg.collect_taxonomies(pages, options)` and
`AppSsg.build_taxonomy_pages(pages, options)`. Cache helpers include
`AppSsg.cache_load(path)`, `AppSsg.cache_save(path, cache)`,
`AppSsg.cache_seal(cache)`, `AppSsg.cache_validate(cache)`,
`AppSsg.cache_load_with_recovery(path)`,
`AppSsg.cache_save_with_backup(path, cache)`, `AppSsg.cache_health(path)`,
`AppSsg.cache_quarantine(path)`, `AppSsg.cache_repair(path)` and
`AppSsg.page_fingerprint(...)`. Lock helpers
include `AppSsg.lock_status(path)`, `AppSsg.acquire_lock(path, pid, session)`,
`AppSsg.lock_refresh(path, pid, session)`, `AppSsg.release_lock(path, pid)`,
`AppSsg.release_lock_session(path, pid, session)` and
`AppSsg.cache_lock_path(options)`. Watch helpers include
`AppSsg.watch_tick(options, state)`, `AppSsg.watch_site(options)` and
`AppSsg.affected_sources(changes, dependencies)`.

```redblue
import AppSsg

set parsed to AppSsg.parse_frontmatter("---\ntitle: Hi\n---\n# Body\n")
set html to AppSsg.render_markdown(parsed.body)

set context to AppSsg.map_new(nothing)
set context to AppSsg.map_put(context, "content", html)
set rendered to AppSsg.render_template("{{{ content }}}", context, nothing)

set built to AppSsg.build_site({
    content_dir: "content",
    output_dir: "public",
    layout: "layout.html",
    drafts: no,
    write: yes
})
```
