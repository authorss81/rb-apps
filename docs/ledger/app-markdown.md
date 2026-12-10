# app-markdown Slice 2 & 3 Ledger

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

## Slice 3 additions

- Cache backup and explicit restore commands (`cache-backup`, `cache-restore`)
  with checksum verification of the restored primary.
- Document rollback and isolation commands (`doc-restore`, `doc-quarantine`) plus
  store-level `restore_document_backup` and `quarantine_document` helpers.
- Full advisory-lock CLI lifecycle (`lock-acquire`, `lock-refresh`,
  `lock-release`, `lock-remove-stale`) with `--session` ownership checks.
- Same-PID lock re-acquisition now requires the matching session, so a second
  in-process build cannot silently steal an active lock.
- Single-file incremental builds, cache backup recovery and prune containment
  tests; pruning never deletes an output outside the configured build root.
- Additional parser edge-case coverage for invalid numeric entities, duplicate
  reference definitions, unclosed fences, angle-bracket destinations, autolinks
  and empty list items.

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
- [BLOCKED_BY_CORE] Exclusive lock creation: the standard library exposes no
  `O_CREAT | O_EXCL` or equivalent atomic create-if-absent primitive. The
  advisory lock uses a temporary file, rename and session verification to narrow
  the window and reject same-process stealing, but two processes that both
  observe a missing lock can still race before either rename completes.

## Slice 4 additions

- Build `--max-files` guard (default 10000) rejects a source tree whose
  discovered Markdown count exceeds the limit before planning or writing.
- Strict builds now preflight every planned output parent directory and fail
  before writing any output when a nested directory is missing, preventing a
  partial build tree; lenient builds record the write failure and continue.
- `clean` now removes timestamped `*.corrupt.*` quarantine copies, `*.tmp.*`
  temporary write siblings, the fixed cache/backup/corrupt files and the derived
  lock in one pass, while leaving unrelated files untouched.
- `cache-status`/`cache-health` and `cache-verify` accept `--report-json` for
  machine-readable diagnostics alongside their existing human messages.
- Cache verification now treats a missing or empty `output_hash` as a mismatch
  instead of silently accepting an unverifiable cached output.
- Slice 4 tests cover the source-count guard, fail-fast nested output preflight,
  lenient recovery, artifact cleanup containment, JSON cache diagnostics and
  malformed cache hashes.

## Core limitations (Slice 4)

- [BLOCKED_BY_CORE] Directory creation: the files API exposes read, write,
  append, copy, rename, delete, exists and list but no `mkdir`/`mkdir_all`.
  Nested non-flat builds therefore cannot create missing output subdirectories;
  a strict build reports the missing directory up front and suggests `--flat`
  or a pre-created directory instead of producing a partial tree.

## Slice 5 additions

- Build discovery now accepts `--max-depth` (default 64; `0` scans only the
  source root), `--include-hidden`/`--no-hidden` to opt into or exclude dotfiles
  and dot-directories, and `--fail-empty`/`--allow-empty` to turn an empty
  source tree into an actionable error.
- `render` accepts `--max-bytes`, enforcing the same byte limit for stdout,
  `--output`, and `--standalone` rendering before any file is written.
- Slice 5 tests cover traversal depth, hidden-source opt-in, empty-build guards,
  render byte limits, automatic rebuilding of deleted or tampered cached
  outputs, cache recovery from a corrupt primary, and tolerant cache loading
  that drops malformed records while rejecting tampered seals.

## Slice 3 resilience additions

- Builds now reserve their cache and lock paths. A build fails before any write
  when `--cache-file` or `--lock-file` would overwrite a source or a planned
  output, when the lock path equals the cache path, or when the cache path is a
  directory.
- Dry-run pruning now reports how many stale outputs `--prune` would remove
  while leaving both outputs and the cache untouched.
- Document saves enforce the configurable byte limit before writing or creating
  a backup, and `doc-save --max-bytes` also bounds `--text-file` reads. Limited
  checked and backup save helpers are available at the store level.
- An expired lock owned by the current PID is reclaimed even when the recorded
  session differs, while a fresh live same-PID session still blocks competing
  acquisition.
- Slice 3 resilience tests cover cache/lock path collisions, cache-directory
  rejection, expired same-PID lock reclamation, document save byte limits, and
  dry-run prune reporting.
