# app-markdown Slice 2 Ledger

## Implemented hardening

- Atomic document and cache writes with temporary files and rename fallback.
- Checksum-sealed incremental cache with `*.bak` recovery, `*.corrupt`
  quarantine, health, repair and output verification.
- Advisory build locks with PID, session and epoch ownership, stale reclaim,
  refresh and token-checked release.
- Lenient and strict builds, byte limits, pruning, flat output and deterministic
  source ordering.
- Heading outline extraction, unique slugs, nested TOC generation, standalone
  HTML5 documents, dry-run builds and JSON build reports.
- Document checkpoints: status, hash, checked save, backup, load and recovery.
- Combined compare-and-swap plus backup saves, and explicit empty `--text=`
  truncation, preserving the previous version on conflict.
- CLI coverage for render/build/cache/lock/document commands and edge cases,
  including `--help` for every maintenance command and strict/lenient byte
  limits for builds.
- Opt-in safe rendering (`--safe`, `--sanitize`, `--no-html`) that escapes raw
  HTML blocks and inline HTML and replaces non-web URL schemes such as
  `javascript:`, `data:`, `vbscript:` and `file:` with `#`, including in
  standalone documents and cached builds.
- Build output collision detection: strict builds fail before writing when two
  sources map to the same output and lenient builds keep the first deterministic
  source while reporting the collision.

## Core limitations

- [BLOCKED_BY_CORE] True parallel builds: the Redblue standard library exposes
  no thread or process-spawn primitive, so builds run sequentially and rely on
  the advisory lock for cross-process safety rather than worker parallelism.
- [BLOCKED_BY_CORE] Watch mode: there is no filesystem event or inotify API, so
  the CLI does not offer a `--watch` rebuild loop.
- [BLOCKED_BY_CORE] Raw standard-input rendering: standard input is
  line-oriented, and no binary-safe stream API is available, so `render` accepts
  file paths instead of a `--stdin` byte stream.
- [BLOCKED_BY_CORE] Explicit fsync: there is no fsync or directory-sync API;
  durability relies on atomic rename semantics where the platform provides them.
