# app-goaccess

`app-goaccess` is a pure-Redblue real-time web log analyzer with an interactive
terminal dashboard and a self-contained HTML dashboard. It parses Apache/Nginx
combined, common, and virtual-host access logs, aggregates the panels users
expect from GoAccess, and refreshes as the log grows.

The analyzer follows the proven GoAccess (MIT) panel model but is an original
Redblue implementation with no third-party dependencies and no network access.

## Features

- Apache/Nginx log parsing for the combined (exactly 9 fields), common (exactly
  7 fields), and vhost formats (7, 8, or 9 fields after the vhost token).
- Quoted-field tokenizer that understands escaped quotes, spaces inside fields,
  and bracketed timestamps.
- Request parsing into method, target, path, query, and protocol, including
  percent-decoding, dot-segment normalization, and absolute-form URLs.
- General statistics: total, valid, and invalid requests, bandwidth, unique
  visitors, unique files, static files, 404 URLs, referrers, user agents, and
  hosts.
- Panels for visitors by date, requests by date, hosts, requested files, static
  files, 404 URLs, referrers, referring sites, user agents, browsers, operating
  systems, status codes, methods, MIME types, and the hourly distribution.
- Browser, operating system, crawler/bot, MIME, and static-asset classifiers.
- Unique-visitor counting per group using the client host.
- Interactive TUI with panel navigation, paging, sorting, pause, help, and
  live refresh of an appended log file.
- Plain-text reports, JSON output, and a responsive dark HTML dashboard with
  per-panel share bars and optional auto-refresh.
- A `--serve` line stream that rewrites the HTML dashboard as log lines arrive,
  feeding only new lines into the running accumulator.
- A `--follow` tailer that consumes only new complete log lines, rebuilds after
  rotation or truncation, and persists an atomic encrypted authenticated
  checkpoint so a restart resumes exactly where it stopped.
- Prometheus metrics in the text exposition format for counters, panel rows, and
  tailer/checkpoint health, ready for a node_exporter textfile collector.
- Deterministic unit and integration tests with an access-log fixture.

## Layout

```
apps/app-goaccess/
  README.md
  rb.toml
  redblue.manifest
  src/app-goaccess.rbl                 entry point
  src/modules/goaccess_core.rbl        parser, accumulator, tailer, metrics, TUI, HTML and CLI
  src/modules/goaccess_tables.rbl      generated 256x256 byte XOR lookup table for the KDF
  modules/                            symlink used by imports from the app root
  tests/app-goaccess_test.rbl          unit and integration tests
  tests/fixtures/access.log           sample combined access log
```

## Requirements

- Redblue 0.8.x (`rb` on `PATH`). The manifest targets language `0.2.0`.
- A plain-text Apache/Nginx access log.

## Run

From `apps/app-goaccess`:

```sh
# Interactive terminal dashboard (re-reads the log each refresh)
rb run src/app-goaccess.rbl --log tests/fixtures/access.log
rb run src/app-goaccess.rbl --log tests/fixtures/access.log --interval=2

# One-shot plain-text and JSON reports
rb run src/app-goaccess.rbl --log tests/fixtures/access.log --report
rb run src/app-goaccess.rbl --log tests/fixtures/access.log --json

# Write a standalone HTML dashboard
rb run src/app-goaccess.rbl --log tests/fixtures/access.log --html dashboard.html

# Serve a prevalidated regular-file stdin stream and refresh the HTML dashboard.
# Pipes/FIFOs/special devices are rejected because core lacks a bounded line
# reader; use --follow for live tailing of a regular log file.
rb run src/app-goaccess.rbl --serve --out dashboard.html < /var/log/nginx/access.log

# Tail a log file with incremental aggregation, checkpointing and metrics
rb run src/app-goaccess.rbl --log /var/log/nginx/access.log --follow \
  --html dashboard.html --checkpoint access.ckpt --metrics access.prom --interval 2

# Write Prometheus metrics for a one-shot analysis
rb run src/app-goaccess.rbl --log tests/fixtures/access.log --metrics access.prom
```

### Streaming tailer and authenticated atomic checkpoints (owner-only 0600, non-durable)

`--follow` re-reads the log each `--interval` seconds, but it only feeds **new
complete lines** into the running accumulator; already-consumed lines are never
re-parsed. A trailing partial line is held back until its newline arrives. A
one-shot `--report`/`--json`/`--html` analysis of a static log still reads a
final line that lacks a trailing newline; only the incremental tailer holds it
back.

After each refresh the full accumulator (counters, unique-visitor sets, and
every panel group) is written to the checkpoint atomically:

1. the payload is serialised to JSON (schema `version: 1`, checked
   exactly by the loader; `v3-encrypted` is the KDF/envelope format tag, not a
   schema version bump), encrypted, and written in the `v3-encrypted` format
   (`<64-hex hmac> <32-hex per-checkpoint salt> <hex ciphertext>`). A
   pure-Redblue domain-separated PBKDF2-HMAC-SHA-256 KDF (50000 iterations,
   capped by the interpreter step budget, using a precomputed byte XOR table)
   derives a master key for the configured key and a fresh random 128-bit salt;
   HMAC-SHA-256 domain separation derives dedicated stream and MAC subkeys.
   The JSON bytes are encrypted with an HMAC-SHA-256 counter-mode keystream
   (XOR table) and authenticated encrypt-then-MAC over the salt and
   ciphertext with HMAC-SHA-256, so the file exposes neither plaintext JSON nor
   sensitive payload fields. The random salt prevents cross-checkpoint
   precomputation and makes identical payloads produce different ciphertexts
   and tags. Legacy fixed-salt v1 checkpoints (`<64-hex hmac> <json>`) and
   plaintext `v2-salted` checkpoints are rejected fail-closed so an attacker
   cannot downgrade to plaintext or the static-salt derivation; all loads
   require the `v3-encrypted` envelope. `--checkpoint-key`
   and `--checkpoint-key=...` on the command line are refused because argv
   secrets leak through process listings and shell history; keys are accepted
   only from
   `--checkpoint-key-file`, `GOACCESS_CHECKPOINT_KEY`,
   `GOACCESS_CHECKPOINT_KEY_FILE`, or `GOACCESS_CHECKPOINT_KEY_FD` (a
   readable regular file descriptor inherited by the process). Key-file and
   environment-FD delivery require strict observed owner-only `0600` plus
   current-process ownership metadata before and after the bounded snapshot
   read (plus descriptor target/size revalidation after reading); missing
   mode/uid metadata, wrong ownership, wrong mode, or an FD target change all
   fail closed. Explicit keys
   must be generated-material shaped: 64 to 4096 lowercase hex characters
   (256-bit+ material matching `checkpoint_generate_key()` output; surrounding
   ASCII spaces are preserved verbatim). Passphrases are rejected because
   only generated high-entropy keys are accepted and no secret-strength
   guarantee is claimed for the interpreter-bounded KDF;
   periodic/repeated patterns, sequential byte runs, and degenerate
   low-entropy hex material are rejected using linear-time KMP
   prefix-function periodicity detection and single-pass byte statistics
   (at least 12 distinct bytes and 3.5 bits/byte). Trailing CR/LF is stripped
   from key files (key files are capped at 8192 bytes), and short, empty,
   oversized, passphrase-shaped, or low-entropy keys fail closed.
   `checkpoint_generate_key()` produces a random 64-hex-character key from
   kernel UUID entropy. Checkpoint
   writes and reads always fail closed when no valid key is configured (there
   is no silent unkeyed SHA-256 fallback, and the explicit `*_keyed` helpers
   also reject empty, short, or weak keys). Prefer key files or descriptors
   over `GOACCESS_CHECKPOINT_KEY`, because environment values can be exposed
   to other local processes when strict metadata is available; keys are never
   echoed in error or status messages;
2. a persistent sidecar lock marker (`FILE.lock`) serialises writers and is
   created in owner-only mode via exclusive private-file priming; if private
   mode cannot be proven the acquisition fails closed (no umask-inherited
   fallback). The marker is never
   unlinked on completion of a successful save while active, avoiding the
   classic lock-unlink race where a second writer locks a fresh inode while
   the first still holds the old one; the owning process is re-entrant, and a
   marker whose recorded owner process is dead is reclaimed by pinning its
   inode, re-reading and re-verifying it, atomically renaming it to a unique
   sibling tombstone, verifying the moved inode identity, and deleting only
   that verified tombstone. Any failed save after lock acquisition verifies
   and removes its own lock marker so other writers are not blocked until
   process death. While holding the lock, a save whose offset trails a valid
   existing checkpoint is rejected as stale instead of rolling state
   backward. Lock ownership uses strict four-field metadata
   (`goaccess-lock-v2 <pid> <start> <64-lowercase-hex-nonce>`), parsed
   comm-safely from `/proc/<pid>/stat` with bounded canonical numeric tokens;
   malformed or missing metadata and unreadable process identity fail closed
   as held, while a valid owner with a dead PID or mismatched start time
   (PID reuse) is reclaimable;
   temporary, backup, tombstone, and quarantine names use cryptographic random
   tokens instead of `math.random`. Output, metrics, HTML, checkpoint, lock,
   temporary, and backup paths are rejected when their canonical path or file
   identity aliases the input log or another protected artifact;
3. before staging, the process umask is read from `/proc/self/status` and must
   mask the other-write bit (for example `0022`, `0077`, or `0002` under the
   private-directory contract); an unreadable, malformed, or unobserved umask
   fails closed rather than claiming success or creating a 0666-derived
   replacement. Every checkpoint, sidecar lock, quarantine, and temporary file
   is created in owner-only `0600` mode using Linux exclusive private-file
   priming (`files.copy("/proc/self/mem", path)` creates the destination with
   owner-only permissions before failing, then the string write API populates
   that inode). Private creation reserves the leaf through a pinned parent
   directory descriptor, pins the reserved inode with `/proc/self/fd/N`,
   verifies parent/leaf/inode identity, and performs priming, write, and
   readback exclusively through that pinned descriptor rather than writing
   sensitive bytes by pathname, so a leaf-swap/symlink race between proof and
   write cannot redirect checkpoint or lock contents to another inode; if procfs priming is unavailable private creation fails closed
   instead of falling back to a umask-inherited `create_exclusive` file, and
   the status reports `mode_enforced: yes`, `mode_preserved: yes`,
   `private_file_creation:
   "exclusive-reserve-plus-0600-proc-self-mem-priming"`,
   `checkpoint_file_mode: "0600"`, `mode_metadata_available: no`,
   `private_file_fallback: no`, and `private_file_fail_closed: yes`. No existing-target
   mode or content is copied: the private random sibling temporary is created
   exclusively, written through a pinned descriptor, verified as a regular
   file with exact size and matching readback, and then committed with a single
   same-directory atomic rename through the pinned parent descriptor. This
   keeps checkpoint payloads owner-only even under a typical `022` umask. A
   POSIX rename atomically replaces any existing target, so a crash or failure
   cannot leave the target absent and no move-aside backup window exists;
   oversized targets are still replaced without whole-file copies and the
   installed path/identity/size is rechecked. Symlink, non-regular and
   read-only targets are rejected, the pre-rename path/identity is rechecked
   fail-closed, and uncommitted temporary siblings are cleaned up. The save path fails closed for shared temporary roots (`/tmp`,
   `/var/tmp`, `/dev/shm`, `/run/lock`) and symlinked paths, and rejects
   group/other-readable/writable/executable parent-directory metadata whenever
   the runtime exposes numeric mode metadata (requiring an owner-only `0700`
   contract). Because current core `path.lstat` exposes no mode field,
   production cannot inspect the directory mode through the normal API;
   checkpoints must live in an operator-private directory and callers may
   pass metadata to `checkpoint_path_contract_with_meta`.
   `checkpoint_hardening_status()` and `checkpoint_path_contract()` report the
   explicit reduced threat model
   (`operator-private-directory-no-hostile-local-writer`) and
   `contract_enforced: yes`, `race_free_under_contract: yes` under that
   reduced contract, but fail closed on readiness: `production_safe: no`,
   `production_ready: no`, `release_blocked: yes`, with explicit `blockers`
   for missing directory owner/mode metadata, `openat`/`O_NOFOLLOW`, `fsync`,
   and `renameat2`, plus the residual TOCTOU-prone path contract. They also
   report `hostile_directory_safe: no`, `durable: no`, `race_free: no`,
   `fsync_available: no`, `renameat_available: no`, `nofollow_open_available:
   no`, `mode_copy_used: no`, `mode_enforced: yes`, `mode_preserved: yes`,
   `private_file_creation: "exclusive-reserve-plus-0600-proc-self-mem-priming"`,
   `checkpoint_file_mode: "0600"`, and `mode_metadata_available: no`.
   Checkpoint cryptography is reported with its reduced threat model and
   remaining core blockers:
   `crypto_algorithm: "pbkdf2-hmac-sha256-v3-per-checkpoint-salt-etm-stream"`,
   `envelope_format: "v3-encrypted"`, `kdf_iterations: 50000`,
   `kdf_cache_max_entries: 256`, `kdf_cache_keyed_by_digest: yes`,
   `kdf_cache_cleanup: "checkpoint_crypto_cache_clear and CLI-exit purge"`,
   `nonce_reuse_rejection: yes`, `nonce_registry_max_entries: 4096`,
   `legacy_fixed_salt_read_compat: no`,
   `legacy_fixed_salt_load_accepted: no`, `encryption_at_rest: yes`,
   `authenticated_encryption: yes`, `encryption_algorithm:
   "hmac-sha256-counter-keystream-with-hmac-sha256-encrypt-then-mac"`,
   `authentication_claim:
   "hmac-sha256-authenticated-encryption-at-rest-over-v3-encrypted-checkpoint; ciphertext-protects-confidentiality-and-tag-protects-integrity"`,
   `mode_verification_policy: "require-exact-owner-only-0600-plus-ownership-when-exposed; fail-closed-when-existing-mode-is-unverifiable; fresh-creation-requires-actual-proc-self-mem-copy-priming"`,
   `native_crypto_available: no`, `aead_available: no`,
   `crypto_release_blocked: yes`, with explicit `crypto_blockers` for missing
   native PBKDF2/HMAC/AEAD primitives, interpreter side channels, and the
   interpreter-bounded iteration count requiring generated high-entropy keys
   and owner-only `0600` private storage. Hostile or shared directories and
   unaudited pure-Redblue crypto remain explicitly outside the production
   trust boundary.

The checkpoint payload omits in-memory dedupe maps; loading reconstructs both
list and group membership indexes from the validated lists/groups so resumed
tailers handle repeated hosts, paths and visitors without duplication. The
JSON payload is encrypted at rest with authenticated encrypt-then-MAC inside
the owner-only `0600` checkpoint inode, so raw files do not contain log paths,
hosts, URLs, user agents, or JSON field names; wrong keys, swapped salts,
modified ciphertexts, and legacy plaintext envelopes fail closed. This remains
a pure-Redblue construction without native AEAD/KDF primitives inside the
documented reduced private-directory threat model.
Log and checkpoint reads stream lines with a line-count ceiling, enforce the
65,536-byte per-line ceiling inside the read loop (checkpoint JSON gets its
bounded checkpoint line allowance), and count newline separators toward the
byte budget, bounding empty-line amplification and over-budget allocation.
Log reads recover per line from oversized records: an over-ceiling log line is
skipped and counted in `read_log_lines(...).dropped_oversized`, and later valid
lines are still returned. Checkpoint, lock, and key-file reads remain
fail-closed on an over-ceiling record. Invalid UTF-8 remains an explicit
runtime boundary: Redblue exposes only UTF-8-strict text streams and discards
the stream position after the first malformed byte, so log reads apply an
explicit sanitized-prefix fallback: valid records already read are preserved
and returned, the stream stops at the first malformed record with
`dropped_malformed` incremented, `truncated: yes`, and
`policy: "sanitized-prefix-fallback-at-malformed-record"` instead of aborting
the entire analysis. Checkpoint, lock, and key-file reads still fail closed on
invalid UTF-8, and callers that need records after the malformed byte should
sanitize/rewrite the log first. They also pin parent directories and
open descriptors through `/proc/self/fd` when procfs is available, verifying
descriptor/file identity and size before and during reads. When `/proc/self/fd` is available but pinning, descriptor
discovery, or identity verification fails, reads and writes fail closed; on
non-Linux or restricted-proc environments where `/proc/self/fd` is genuinely
unavailable, the app falls back to canonical-path checks under the same
private-directory contract (reported by
`checkpoint_hardening_status().runtime_anchoring_available` and the residual
diagnostic). Redblue exposes no `openat`/`O_NOFOLLOW`/`fstat(handle)`
primitives that would replace descriptor anchoring.

Parser lines reject raw LF/CR anywhere in the input before trimming, so
leading, trailing, or embedded newlines can never be trimmed away or merged
into a record; CRLF log-file aggregation strips exactly one terminal CR at the
line-splitting boundary. Request lines reject tab/other whitespace control
separators and leading, trailing, or repeated spaces, require exactly
`method SP request-target SP protocol` with a case-sensitive known uppercase
HTTP method and supported `HTTP/x.y` protocol (protocol-less forms such as
`GET /only` and extra-token forms such as `GET /a extra HTTP/1.1` are
rejected; literal spaces are retained only when reconstructing documented
malformed percent escapes such as `/a% 1b`), and timestamps require an
explicit numeric timezone offset. Request paths canonicalize repeated
percent-encoding through eight bounded decode passes, then reject any still
valid residual `%HH` escape (not only separators or dots) so a deeper nested
escape cannot be resolved differently by a downstream decoder.
Referrer-site extraction uses the URL authority only, stripping path, query,
fragment, and any `user@` userinfo. Aggregation uses hash-indexed membership
maps for per-group visitor sets (including `group_visit`) and unique lists so
growing a group to large visitor cardinality is not quadratic.

Aggregation and rendering caps are explicit rather than silent: when the line
cap (`100000`), unique list cap, or group-key/visitor membership caps are
exceeded, the stats record carries `truncated: yes` plus `dropped_lines`,
`dropped_rows`, `dropped_groups`, and `dropped_visitors` counters. The same
status and counts are persisted in checkpoints (validated strictly when
`truncated` is not set), and surfaced in JSON, the HTML dashboard, text
reports, Prometheus metrics (`goaccess_stats_truncated` and dropped counters),
and the TUI. Renderers normalize panel rows lazily under a per-panel row budget
(`1000` rows per panel). Row labels are bounded to 2048 bytes; sanitization
never merges distinct raw group keys because aggregation identity is a
SHA-256 digest of the lossless raw key while the display label is sanitized
separately. Clean labels are preserved verbatim unless they already match the
generated-label suffix pattern (detected by full-string suffix length and hex
validation rather than a broken regex quantifier, including already-escaped
`~<hex>!` outputs and repeated trailing `!`); when a label is sanitized,
truncated, or escaped, a digest suffix derived from the complete raw input is
appended, so distinct raw keys and sanitized labels cannot collide and
resubmitting an escaped label is re-escaped rather than returned verbatim.
Raw field identities use a disjoint reserved marker namespace: within-cap
literals that match a generated marker shape are escaped with a
literal-domain digest, oversized values use a raw-domain digest, and non-text
or invalid/zero-cap requests receive deterministic non-empty identities
instead of collapsing to the empty string. Prometheus
label escaping reserves an unambiguous namespace: labels that begin with `!`
are emitted with an extra leading `!` (`!!...`), while overlong labels are
truncated to `!~<escaped prefix>~<full 64-hex sha256 of the complete raw
label>` within the 160-byte cap. Truncated labels therefore cannot collide
with each other or with crafted short labels, and clean labels such as
`label="200"` are emitted unchanged. HTML panel row rendering coerces and
escapes every interpolated label, hit count, visitor count, bandwidth, and
share bar; hostile row records cannot inject markup. A non-empty panel whose
`limit` hides rows (including `limit` 0) emits a visible `Output truncated.`
marker instead of silently returning an empty table.

When the file disappears during rotation, a tailer that already consumed lines
keeps its state, emits `goaccess_tailer_up 0`, warns once, and retries instead of
exiting; only an initial load with no data is fatal. Because core exposes no
offset-read API, follow mode re-reads the log prefix on every refresh; its read
ceiling is 16 MB (below the 50 MB one-shot limit), each refresh sleeps at
least one second and at least one second per 4 MB read (capped at 24 hours),
`--max-refreshes` defaults to a finite `1000` rounds (an explicit `0` or
missing value selects that finite default, and values above `100000` are
clamped to that ceiling), `--max-wall-seconds` bounds total follow wall time
(default `3600`, clamped to `1..86400`; the loop stops before a sleep or round
would exceed the deadline), and `run_follow` enforces a cumulative
`256,000,000`-byte read budget across rounds (returning `code: "work_budget"`
when exhausted). Together these bound sustained re-read amplification. The TUI
uses the same `1..86400` interval clamp for refresh sleeps while preserving an
explicit `--interval 0` as no-sleep interactive mode. `--follow` intervals below one second are raised to one second
even when `--max-refreshes` bounds the loop, so `--interval 0` cannot
busy-spin. Follow rounds that found no new lines skip checkpoint writes and
dashboard/metrics re-rendering, and unchanged prefixes skip rebuilding the
diagnostic rolling lanes and signature.

On startup the checkpoint is loaded, the tag, version, format, and record shape
are validated, and the full consumed prefix is re-hashed with SHA-256 (rolling
lane hashes remain only a fast diagnostic hint). Load failures are
distinguished as `missing`, `corrupt`, `unauthenticated`, `unreadable`, or
`not_checkpoint`; a truly absent checkpoint starts fresh. Authentication
failure, a different log format or log path, a re-hashed prefix that no longer
matches (a rotated or rewritten log), truncation (fewer lines than the
checkpoint offset), or an unreadable/corrupt existing checkpoint fails closed
with an explicit message requiring `--reset-checkpoint`. Reset atomically
quarantines the existing regular checkpoint to a unique verified
`.corrupt-...` sibling and starts fresh. Saves also refuse to overwrite a
corrupt, unauthenticated, unreadable, or arbitrary non-checkpoint file unless
the explicit `--reset-checkpoint` quarantine flag was requested. Display, request-line, and parser text budgets are measured
in UTF-8 bytes and sanitization truncates only on complete code-point
boundaries; absolute-form request targets without a path (for example
`GET http://example.com?x=1`) retain their query on `/`. Because Redblue exposes
no `fsync`, `chmod`/mode metadata, native no-follow open, or `renameat`,
power-loss durability of the final rename depends on the operating system
writeback policy; new private checkpoint/output files are created `0600` via
Linux procfs priming and creation fails closed when private mode cannot be
proven (there is no umask-inherited fallback), existing target modes are
replaced rather than copied, and a narrow path-based leaf-swap/rename race remains around the
pinned descriptor checks despite the operator-private-directory contract;
the single atomic replacement rename has no move-aside backup window, though
the narrow path-based race remains outside the trusted private directory.

### Prometheus metrics

`--metrics FILE` writes the text exposition format. It includes:

- `goaccess_requests_total{result="valid|invalid"}` and
  `goaccess_bandwidth_bytes_total`, held as monotonic lifetime counters on the
  tailer so rotations, truncation, and rebuilds never make them decrease;
- unique visitor/file/static/404/referrer/agent/host gauges;
- `goaccess_panel_{hits,visitors,bandwidth_bytes}` for every panel row, labelled
  by `panel` and `label`, with Prometheus-escaped label values;
- `goaccess_tail_offset_lines`, `goaccess_tail_lines_appended_total`,
  `goaccess_tail_rebuilds_total`, `goaccess_checkpoint_{saves,errors}_total`,
  and `goaccess_tailer_up` for tailer and checkpoint health.

The file can be scraped by a node_exporter textfile collector or served by any
static metrics bridge; app-goaccess itself never opens a network socket.

### Options

Modes are mutually exclusive: `--serve`, `--follow`/`--tail`, and `--tui`/implicit interactive mode cannot be combined. One-shot `--json`, `--report`, `--html`, `--out`, and `--metrics` may be requested together and are all executed in one pass; `--serve` accepts `--out`/`--metrics`, `--follow` accepts `--html`/`--out`/`--metrics`, and `--tui` accepts `--metrics`.

| Option | Meaning |
|---|---|
| `--log FILE` | Access log to analyze. |
| `--format FORMAT` | `combined` (default), `common`, or `vhost`. |
| `--html FILE` | Write the HTML dashboard and exit. |
| `--report` | Print a plain-text report and exit. |
| `--json` | Print the aggregate statistics as JSON and exit. |
| `--tui` | Run the interactive terminal dashboard. |
| `--serve` | Read log lines from a prevalidated regular-file stdin (or `/dev/null` EOF) and rewrite `--out`; pipes, FIFOs, sockets, directories, `/proc`/`/sys` pseudo files, and special devices such as `/dev/zero` are rejected fail-closed; symlinked stdin targets are resolved and validated before opening. |
| `--follow` | Tail `--log` with incremental aggregation and checkpoints. |
| `--out FILE` | HTML output file for one-shot analysis or dashboards refreshed by `--follow` / `--serve`. |
| `--checkpoint FILE` | Checkpoint path for `--follow` (default `FILE.goaccess.ckpt`, or a private `.goaccess-<hash>.ckpt` sibling in the current directory when `FILE` is under a shared temporary root). |
| `--checkpoint-key KEY` | Refused: command-line secrets leak through process listings and shell history. Use `--checkpoint-key-file`, `GOACCESS_CHECKPOINT_KEY_FILE`, `GOACCESS_CHECKPOINT_KEY_FD`, or `GOACCESS_CHECKPOINT_KEY`. Checkpointing fails closed without a valid key. |
| `--checkpoint-key-file FILE` | Read the HMAC key from a regular file (trailing newline stripped). |
| `--reset-checkpoint` | Quarantine an existing corrupt, unauthenticated, or mismatched checkpoint and start a fresh tailer. |
| `--metrics FILE` | Write Prometheus metrics to `FILE`. |
| `--max-refreshes N` | Stop `--follow` after `N` rounds (default `1000`; `0` selects the finite default; clamped to `100000`). |
| `--max-wall-seconds N` | Wall-clock budget for `--follow` (default `3600`, clamped to `0.001..86400`). |
| `--interval N` | Seconds between refreshes (default `1`). |
| `--page-size N` | TUI rows per page (default `15`). |
| `--limit N` | Rows per panel in reports and HTML (default `20`). |
| `--help` | Show usage. |

### Supported log formats

Combined log format:

```text
127.0.0.1 - frank [10/Oct/2000:13:55:36 -0700] "GET /index.html HTTP/1.0" 200 2326 "http://www.example.com/start.html" "Mozilla/4.08 [en] (Win98; I ;Nav)"
```

Combined records must contain exactly 9 fields (host, ident, user, timestamp,
request, status, bytes, referrer, and user-agent). Common records must contain
exactly 7 fields and drop the referrer and user-agent fields. The vhost format
adds a virtual-host field before the client host and accepts only 7, 8, or 9
record fields after that token (8, 9, or 10 fields total): vhost common, vhost
common with a referrer (user-agent defaults to `-`), or vhost combined. Missing
or extra fields are rejected rather than silently defaulted. Lines that do not
parse are counted as invalid and surfaced as HTML/report warnings.

## Keys

| Key | Action |
|---|---|
| `tab` / `t` / `]` / `right` | next panel |
| `[` / `left` | previous panel |
| `j` / `down` | next row |
| `k` / `up` | previous row |
| `next` / `pgdn` | page down |
| `prev` / `pgup` | page up |
| `g` / `home` | first row |
| `end` | last row |
| `s` | cycle sort: hits, visitors, bandwidth, label |
| `p` | pause or resume refresh |
| `h` / `?` | toggle help |
| `c` | clear the status message |
| `r` / `refresh` | refresh now |
| `q` / blank line | quit (the TUI also treats EOF on `/dev/stdin` such as Ctrl-D as quit) |

## Tests

```sh
rb test
```

The suite covers bounds helpers, timestamp and request parsing, quoted-field
tokenization, combined/common/vhost records, classifier output, grouping
helpers, every aggregation panel, panel sorting and paging, TUI state
transitions, text/JSON/HTML rendering, argument parsing, fixture loading, and
HTML file writing. Slice 2 adds incremental-vs-batch accumulator equivalence,
partial-line holdback, append-only tailing, truncation and rewrite rebuilds,
checkpoint round trips and resume, corruption/version/format rejection,
checkpoint error counters, keyed HMAC acceptance/rejection, stale-writer and
lock rejection, monotonic lifetime counters across rebuilds, transient log
disappearance/reappearance, Prometheus rendering and label escaping, CLI
option/format validation, metrics file writing, raw-backslash parser parity,
empty-line amplification bounds, timestamp/sanitizer hardening including the
UTC `1970` negative-offset rollover rejection, UTF-8 byte-budget boundaries,
absolute-form query parsing, vhost/regex-anchor edge cases, checkpoint
path-contract rejection, follow backoff bounds and finite default refresh
budget, real incremental tailer state/offset/holdback/resume/duplicate/
truncation/checkpoint-continuation tests, per-line oversized-record recovery,
label and raw-identity spoofing/collision resistance, path swap and symlink
adversaries, PBKDF2-HMAC-SHA-256 known-answer vectors, large-key periodicity
and derivation budgets, and large-cardinality group visitor membership.

## Redblue core limitations

The Redblue runtime does not expose a TCP listener, raw single-key input,
terminal-size ioctls, or a file-watch/tail API. As a result:

- The HTML "server" rewrites a dashboard file (or prints one snapshot to stdout)
  for an external static server; it does not bind a port itself.
- The TUI reads a line at a time and waits for Enter instead of reacting to a
  single keypress.
- The TUI uses a fixed page size instead of the current terminal height.
- The tailer re-reads the whole log file each refresh to discover new lines
  (no OS tail/inotify/offset-read API), but it only parses and aggregates the
  new complete lines, so repeated work is bounded by the file I/O.
- Checkpoint writes use an exclusive temp file plus a single direct atomic
  rename under a persistent sidecar lock marker that is verified and released
  on any failed save after acquisition, reject process umasks with other-write
  unmasked (accepting `002` only under the private-directory contract), avoid
  unbounded `files.copy` mode preservation, reject group/other-writable parent
  metadata when exposed, and fail closed for shared temporary directories and
  symlinked paths. The full write transaction (target/temp pinning, random temp
  naming, staging, verification, and commit) runs under `try/finally` cleanup
  so thrown errors close handles and remove verified temporary siblings.
  HTML,
   metrics, and checkpoint outputs all pass through the same output path
   contract and protected-path alias allowlist, so outputs reject shared temp
   roots, symlinks, non-regular files, unanchored parents, and aliases of the
   log or each other; `output_hardening_status()` reports the explicit
   `sandboxed-output-directory` contract (`production_safe: no`,
   `release_blocked: yes`, `race_free: no`, `race_free_under_contract: yes`).
   Cryptography remains pure-Redblue with capped 50000-iteration PBKDF2,
   bounded/cleared digest-keyed KDF cache, fail-closed per-key/salt nonce
   reuse rejection,
   128-bit per-checkpoint salts, HMAC-SHA-256 encrypt-then-MAC authenticated
   encryption, and a byte-difference constant-time compare; core exposes no
   native PBKDF2/AEAD/HMAC or constant-time primitive, so release stays
   explicitly blocked even though checkpoint payloads are encrypted at rest.
   They
   cannot call `fsync`/`chmod`, inspect directory mode bits in production,
   detect world-readable/writable non-temp directories without mode metadata,
   or use no-follow opens/`renameat`; power-loss durability depends on the OS
   writeback policy. New private files are created `0600` via Linux procfs
   priming; if that priming is unavailable, private-file creation fails
   closed with no umask-inherited fallback (the status reports
   `private_file_fallback: no`, `private_file_fail_closed: yes`,
   `mode_enforced: yes`, and `mode_metadata_available: no` because numeric
   mode metadata is not exposed by `path.lstat`). The strict mode proof fails
   closed whenever numeric mode metadata is missing and verifies owner identity
   when `uid` is exposed; only the separate documented non-production
   procfs-priming creation contract can proceed without metadata, and it
   always reports `mode_verified: no` and `production_ready: no`.
   `create_private_exclusive_file_production` and
   `checkpoint_production_mode_gate` hard-fail closed while observed
   mode/ownership metadata is unavailable or the runtime lacks
   `openat`/`O_NOFOLLOW`, `fsync`, and `renameat2`. The JSON structure validator
   rejects duplicate keys, unpaired surrogate escapes, non-finite or oversized
   numbers, raw control bytes, excessive nesting, and trailing data before
   `json.parse` runs. Exported parsing helpers enforce `MAX_LOG_LINE_BYTES`,
   the tokenizer rejects embedded CR/LF inside quoted or bracketed fields, and
   generated raw field identities always fit their configured byte ceiling
   (including caps below 33 bytes).
   `/proc/self/fd` is used for descriptor identity checks (failing
   closed on pin/discovery errors whenever procfs is available) with
   canonical-path fallback only when procfs is unavailable, and a narrow
   path-based leaf-swap race remains around those checks. Checkpoints rely on
   an explicit reduced operator-private-directory threat model and are not safe
   against hostile or shared directories. Follow mode reads are capped at
   16 MB per refresh with byte-paced backoff plus finite refresh and cumulative
   byte budgets because there is no offset-read API. Invalid UTF-8 log bytes
   cannot be skipped by the text-only runtime stream API because it loses the
   stream position at the first malformed record, so log reads preserve the
   already-validated prefix, report `dropped_malformed`/`truncated: yes` with
   the `sanitized-prefix-fallback-at-malformed-record` policy, and stop there;
   checkpoint/key reads fail closed with `invalid_utf8` (oversized records are
   skipped per line for logs). Stdin lines in `--serve` and TUI commands are
   prevalidated before ingestion through the bounded regular-file reader and
   line/count/total-byte budgets; configured output paths are preflighted
   before stdin streaming begins so unwritable/invalid outputs fail fast
   regardless of stdin type. Both streaming paths resolve stdin through
   `/proc/self/fd/0` (or `/dev/stdin`) and fail closed for pipes, FIFOs,
   sockets, directories, symbolic links, special devices, and `/proc`/`/sys`
   pseudo files; `/dev/null` is accepted as an immediate clean EOF. Regular
   redirected files larger than the 50 MB stream ceiling and oversized
   no-newline lines are rejected before TUI/server ingestion begins. Core still
   has no bounded chunked line-reader primitive, so regular-file stdin uses the
   same snapshot-bounded `files.open_lines`/`files.next_line` reader (a line
   over 64 KiB is materialized only within the bounded snapshot and then
   rejected). `--serve` distinguishes EOF from blank lines, ignores blank lines
   instead of treating them as end-of-stream, and only stops at actual
   Ctrl-D/EOF.
- The CLI cannot return a non-zero process exit status, so failed runs print
  `Error: ...` and return an `{ok: no, message: ...}` result but still exit 0.

These limitations are recorded as `[BLOCKED_BY_CORE]` entries in
`docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md`.
