# app-miniserve findings ledger

This file records app-miniserve-specific `[BLOCKED_BY_CORE]` items. The shared
`docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md` remains the cross-app index and is not
edited by this slice.

| ID | Status | Target | Summary |
|---|---|---|---|
| MS-001 | [BLOCKED_BY_CORE] | app-miniserve / core networking | Redblue exposes no TCP listener, socket accept loop, or network server API. The binary implements HTTP parsing and serialization over stdin/stdout and is intended to run behind a front proxy or supervisor that owns the socket. |
| MS-002 | [BLOCKED_BY_CORE] | app-miniserve / core TLS | No TLS server/termination API exists. app-miniserve validates PEM framing and base64, certificate DER structure, private-key parsing, certificate/key public-key matching, certificate validity dates, and min/max TLS version policy; it also parses ClientHello records for SNI/supported versions and emits HTTPS redirects. It cannot verify a certificate chain or complete a TLS handshake itself. |
| MS-003 | [BLOCKED_BY_CORE] | app-miniserve / stdlib files | No recursive directory creation API exists. Uploads require an existing destination directory, and the test fixtures create directories ahead of time. |
| MS-004 | [BLOCKED_BY_CORE] | app-miniserve / stdlib files | No `lstat`, `readlink`, inode, `realpath`, or symlink-target API exists. Directory-listing and static resolution reject directory symlinks when the link is observable through path listings, but a final-component file symlink is indistinguishable from a regular file. `files.read` and static serving follow such a link, `files.write` writes through it during upload, and `files.delete` removes the symlink itself while leaving its target intact. Tests document read-through and write-through behavior; there is also no symlink-creation API, so DELETE-through-symlink cannot be created in an automated regression. |
| MS-005 | [BLOCKED_BY_CORE] | app-miniserve / stdlib files | No filesystem stat API exists. File sizes are measured by reading the file and counting bytes, directory detection uses `path.list`, and directory entries report size `-1`. Listings compute sizes only while the visible entry count is within `listing_size_limit` (default 128), so large directories avoid per-entry full-file reads, but an individual large file still requires a full read to display its size. |
| MS-006 | [BLOCKED_BY_CORE] | app-miniserve / CLI exit status | No process-exit/status API exists. The CLI prints descriptive `Error: ...` messages on stderr, so automation must inspect stderr to detect failure. |
| MS-007 | [BLOCKED_BY_CORE] | app-miniserve / core concurrency | No file locking, exclusive create, threads, async tasks, timers, select, or poll API exists. Concurrent uploads to the same path are last-writer-wins and stdin serving is synchronous. Pipelined stdin requests are capped by `max_requests` to bound work per drain, but wall-clock idle and per-request timeouts cannot be enforced between blocking `input()` calls. |
| MS-008 | [BLOCKED_BY_CORE] | app-miniserve / stdlib output | No newline-free stdout writer exists. The `--serve` adapter writes serialized responses with `console.log`, which appends one extra newline after each response body, so exact HTTP byte streams require a front proxy or supervisor to normalize the output. |
| MS-009 | [BLOCKED_BY_CORE] | app-miniserve / stdlib files | No `fsync`/`fdatasync` or explicit flush API exists. An upload reports `201` or `204` after `files.write`, but the write cannot be forced to stable storage before the response is sent, so power-loss durability depends on the operating system's writeback policy. |
| MS-010 | [BLOCKED_BY_CORE] | app-miniserve / core bytes | Redblue text and the files API are UTF-8-only and expose no binary-safe byte-string type. Byte ranges over non-UTF-8 assets, or ranges that split a multibyte character, are computed over decoded text and cannot be served byte-for-byte. |
| MS-011 | [BLOCKED_BY_CORE] | app-miniserve / stdlib files | No `fsync`/`fdatasync` or explicit flush API exists. Atomic uploads, config writes, journal repairs, and lock replacements use a unique sibling `.ms-tmp-*` file followed by `files.rename`, which recovers from process crashes, but no write can be forced to stable storage before success. Power-loss durability depends on the operating system writeback policy, and an interrupted rename can leave a `.ms-tmp-*` file that `--recover` removes later. |
| MS-012 | [BLOCKED_BY_CORE] | app-miniserve / core concurrency | No exclusive-create, file-locking, thread, async, select, or poll API exists. `--lock FILE` writes a checksummed PID/token record, probes `/proc/<pid>` for liveness, reclaims stale owners, and re-reads its token after the rename to detect the common race. Two processes can still pass the stale check and write the lock concurrently, and journal appends are best-effort without an inter-process lock. |
| MS-013 | [BLOCKED_BY_CORE] | app-miniserve / stdlib crypto | No keyed MAC or HMAC API is exposed. Config files and journals carry an unkeyed SHA-256 checksum, so accidental corruption, truncation, and version mismatches are rejected; `--journal-verify`, `--journal-repair`, and `--journal-compact` re-check every record, but an attacker who can rewrite a state file can recompute the digest and forge a record that passes verification. |

## Slice 3 additions

Slice 3 adds production-hardening operations without new core blockers:

- A durable access journal with `json`, `common`, and `combined` formats,
  size-based rotation with numeric backups, bounded memory retention,
  missing-primary recovery from `FILE.1`, corrupt-line repair with a `.bak`,
  and access-log check/summary/rotate/repair CLI modes.
- Checksummed server-state snapshots with atomic writes, bounded counters,
  `.bak` rollback recovery, and check/repair CLI modes.
- A bounded cooperative scheduler that queues complete requests in FIFO order,
  enforces concurrency and queue limits, and retries only idempotent jobs with
  transient `500`/`502`/`503`/`504` responses.
- A deterministic circuit breaker with closed/open/half-open states and an
  injected clock, plus `process_request_recovering`, `serve_text_recovering`,
  and `serve_text_collect` recovery helpers.
- CLI introspection for effective defaults and breaker state.
- Deterministic resilience controls: a fractional-refill token-bucket limiter,
  a TTL/entry-capped idempotency replay cache, and a graceful-shutdown guard
  that bounds active work and reports drain completion. These use injected
  clocks and existing hashing/text/record/list APIs.

These features use existing text, record, list, JSON, hashing, time, random,
and file APIs. They do not remove any earlier feature or change the
`[BLOCKED_BY_CORE]` findings above; cooperative scheduling remains in-process
because MS-012 records the missing thread, async, select, and file-lock APIs.

The HTTP, upload, listing, range, conditional-request, response,
decoded-path safety, `OPTIONS`, `Expect`, connection-policy, and TLS
redirect-validation features are implemented with existing Redblue text,
record, list, JSON, hashing, and file APIs and do not require new core
features. Persistence, atomic rename, checksummed journals, config envelopes,
best-effort single-instance locks, and stale temporary-file recovery are also
implemented within the existing file, hashing, time, and random APIs; their
remaining durability and exclusivity limits are recorded above.
