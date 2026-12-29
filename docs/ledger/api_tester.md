# api_tester findings ledger

This file records api_tester-specific `[BLOCKED_BY_CORE]` items. The shared
`docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md` is the cross-app index and now mirrors
the API-003 through API-014 entries below.

| ID | Status | Target | Summary |
|---|---|---|---|
| API-001 | [BLOCKED_BY_CORE] | api_tester / stdlib network | `network.get` and `network.post` return only the response body. Status codes, status text, headers, content type, and the final URL are not exposed, so api_tester can format and assert on bodies but cannot report or assert HTTP metadata. |
| API-002 | [BLOCKED_BY_CORE] | api_tester / stdlib network | The network API exposes only GET and POST and accepts no request headers, timeout, redirect, TLS, authentication, or other method options. api_tester validates those fields as out of scope instead of sending them. |
| API-003 | [BLOCKED_BY_CORE] | api_tester / core concurrency | No thread, async task, timer, select, poll, file-locking, or atomic exclusive-create API is exposed. `--concurrency` plans deterministic batches but executes requests serially, retry backoff sleeps synchronously through the injected sleeper, and the history lock is a best-effort PID file that can still race between the stale check and the atomic rename. |
| API-004 | [BLOCKED_BY_CORE] | api_tester / stdlib files | The files API has no `fsync`/`fdatasync` or explicit flush call. Reports, baselines, history, and lock files use a temporary sibling followed by an atomic rename, which recovers from process crashes, but the rename cannot be forced to stable storage before success, so power-loss durability depends on the operating system writeback policy. |
| API-005 | [BLOCKED_BY_CORE] | api_tester / CLI exit status | Redblue exposes no process-exit or status-code API. The CLI validates flags, paths, formats, counts, delays, and baseline updates and prints descriptive `Error: ...` diagnostics, but a failed run still exits 0, so automation must inspect stderr or call `run_cli` and check `ok`. |
| API-006 | [BLOCKED_BY_CORE] | api_tester / stdlib files | No `stat`, modification-time, `lstat`, `readlink`, `realpath`, inode, or hardlink-identity API is exposed. Lock staleness therefore uses the recorded PID and Linux `/proc/<pid>` liveness instead of lock mtime, and the CLI cannot detect a symlink or hardlink that makes the history, report, baseline, or lock path name the same file. |
| API-007 | [BLOCKED_BY_CORE] | api_tester / stdlib files | No directory-creation API is exposed. Output, history, baseline, and lock paths must have existing parent directories; `files.write` reports a failure that api_tester now surfaces as a hard run failure for requested output, history, and baseline persistence. |
| API-008 | [BLOCKED_BY_CORE] | api_tester / core numeric and JSON | Core JSON parsing and `to_number` use IEEE-754 doubles, so integers above 2^53 lose precision. `9007199254740993` parses as `9007199254740992`, so an `equals` assertion can pass against the wrong literal and `greater than` can report false. The limitation is documented with a regression test pending exact integer/decimal support in core. |
| API-009 | [BLOCKED_BY_CORE] | api_tester / stdlib files | No `stat`, file-size, pre-read limit, or streaming-read API is exposed. State loads read the whole baseline/report/history before api_tester enforces its 8 MiB file cap, 64 KiB history-line cap, and 10,000-line history cap, so the caps prevent oversized parsing but not the initial allocation. |
| API-011 | [BLOCKED_BY_CORE] | api_tester / core environment | No process-environment API is exposed. `API_TESTER_HISTORY_KEY` is read by parsing `/proc/self/environ`, which is Linux-specific; on other hosts or restricted containers the history checksum silently falls back to the unkeyed SHA-256 form. |
| API-010 | [BLOCKED_BY_CORE] | api_tester / stdlib process | No portable process-id or process-liveness API is exposed. `current_pid()` reads Linux `/proc/self/stat` and returns `0` when `/proc` is unavailable; the lock tests skip the live-owner assertion when PID identity is unavailable instead of assuming the runner is not PID 1. |
| API-012 | [BLOCKED_BY_CORE] | api_tester / stdlib network | No DNS-resolution or redirect-control API is exposed. `validate_url` rejects literal private/local IPv4, IPv6, and hostname forms lexically, including bracketed and numeric forms, but it cannot resolve hostnames to A/AAAA records, pin the resolved address, detect DNS rebinding or IDN mapping, or revalidate HTTP redirect targets before `network.get`/`network.post` follows them. |
| API-013 | [BLOCKED_BY_CORE] | api_tester / stdlib network | `network.get` and `network.post` buffer the complete response and expose no timeout, cancellation, or streaming byte-limit option. `default_transport` bounds the returned body after the call, but a slow or unbounded remote response can still hang or allocate before that bound applies. |
| API-014 | [BLOCKED_BY_CORE] | api_tester / stdlib files | No atomic `openat`/`O_NOFOLLOW`/directory-fd or descriptor-`fstat` API is exposed. `read_pinned_text_limited` rejects symlink components, non-regular files, oversized files, size/path changes, and invalid UTF-8/NUL content, and pins the opened descriptor identity through Linux `/proc/self/fd` before and after reading, but without no-follow open flags and directory-fd traversal a local writer can still swap a same-size regular file in the pre-open window on a host without `/proc` or under active attack. |

Slice 2 hardening did not require new core features: atomic report/baseline
writes with `.bak` rotation, checksummed JSON-lines history, corrupt-report
quarantine and backup recovery, flaky-request detection, baseline comparison,
best-effort stale-lock takeover, request-level retry overrides, filtering by
name/URL/tag, batch planning, `--max-requests`, `--fail-fast`, `--dry-run`,
TAP/JUnit output, and BOM-tolerant loading are all implemented with existing
Redblue text, record, JSON, hashing, time, regular-expression, and file APIs.

The review-hardening pass also added stable baseline keys (request name, method,
URL, or explicit id with duplicate occurrence as the tiebreaker), comparison
markers in JSON/TAP/JUnit/output, hard failures for requested persistence
errors, lexical path-alias rejection across suite/output/history/baseline/lock
siblings, keyed state lookups, state/history size caps, text-only http/https URL
validation, and environment-independent lock tests. The backup, lock, history,
numeric, pre-read, and canonical-file-identity guarantees inherit the API-003
through API-011 limits above.

The follow-up review-hardening pass added bounded suite loading (8 MiB and
100,000 requests), projected-size history pruning with per-line and line-count
caps, overlong-line tolerance, unique temporary siblings, keyed history
checksums through `API_TESTER_HISTORY_KEY`, tolerant recovery failure reporting,
C1/U+2028/U+2029 URL rejection, URL redaction in reports/lists/history, bounded
pretty-printing, control-character sanitization in every output format, exact
case-sensitive record path lookup before synthetic `length`/`size` aliases, and
delegation of `ApiTester.run_suite` to the production `ApiRunner`. The
environment lookup and pre-read/full-read limits inherit API-009 and API-011.

Slice 3 hardening added no new `[BLOCKED_BY_CORE]` entries. Configurable history
retention (`--history-limit`), explicit and automatic history repair, primary
report restoration after `.bak` recovery, report-shape validation, the
`--fail-empty` selection policy, deterministic batch-size reporting, and the
`not matches`, `in`, and `not in` assertion operators are implemented with the
existing Redblue text, record, list, JSON, hashing, time, regular-expression,
and file APIs. The durability, concurrency, locking, canonical-file-identity,
numeric-precision, pre-read-size, process-liveness, and exit-status limits
recorded as API-003 through API-010 still apply to these features.

Slice 3 also wired the existing history statistics helper into a read-only
`--history-summary` action (text or JSON) so operators can inspect run counts,
pass rates, and flaky request names without executing a suite. It uses the same
checksummed history loader and therefore inherits the API-009 pre-read cap.

The Slice 3 completion pass added stricter URL authority checks (missing host,
unclosed or empty bracketed IPv6 hosts, extra colons, non-numeric and
out-of-range ports, and backslashes), quoted assertion path keys with dots and
escaped quotes, integer/float type aliases, CRLF-tolerant history loading,
constant-time checksum comparison, run-scoped deterministic flaky detection,
strict text request ids, and `--history-summary --repair-history` repair before
reporting. These use only existing Redblue APIs and added no new
`[BLOCKED_BY_CORE]` entries; the API-003 through API-011 limits remain.

The Slice 3 persistence pass added standalone `--repair-history` execution,
JSON `--list` output with the existing redaction path, `--history-summary
--history-limit` windowing plus attempt/retry/dry-run/regression statistics,
strict baseline policies (`--fail-on-regression`, `--fail-on-baseline-change`,
and `--strict-baseline`), and history backup recovery that restores a missing or
completely corrupt primary from `.bak` before an append or repair. These use
only existing Redblue text, record, list, JSON, hashing, time, and file APIs and
added no new `[BLOCKED_BY_CORE]` entries. The durability, concurrency, locking,
canonical-file-identity, numeric-precision, pre-read-size, process-liveness, and
exit-status limits recorded as API-003 through API-011 still apply.

The adversarial review round added summary-aware URL/id redaction, sanitized
CLI warning/error diagnostics, output-side pretty-print bounds, a 1 MiB
response-body cap with explicit truncation markers, 8 MiB report/baseline write
guards, bounded recovery/repair for over-limit history backups, and
content/path/time/PID-digest temporary and quarantine names that skip existing
candidates. These use only existing Redblue text, list, record, JSON, hashing,
time, regular-expression, and file APIs and add no new `[BLOCKED_BY_CORE]`
entries. The check-then-write temporary-file race and symlink/hardlink identity
limitations remain governed by API-003 and API-006; initial full-read allocation
remains governed by API-009.

The Slice 3 CLI-completion pass added a standalone `--history-clear` action that
atomically empties the primary history and removes its `.bak` copy, `--output`
support for the list, history-summary, repair, and clear actions, complete
error-report schemas for malformed suites, and bracketed-IPv6 redaction inside
free-form text. These use only existing Redblue text, record, list, JSON,
hashing, time, and file APIs and add no new `[BLOCKED_BY_CORE]` entries. The
durability, concurrency, locking, canonical-file-identity, numeric-precision,
pre-read-size, process-liveness, and exit-status limits recorded as API-003
through API-011 still apply.

The Slice 3 export/verify pass added a read-only `--history-verify` action that
reports valid, invalid, oversized, and total line counts plus byte size without
rewriting the file, and a `--history-export` action that windows the newest
entries with `--history-limit`, supports `--redact-urls`, and emits canonical
checksummed JSONL (or a JSON array with `--format json`) that round-trips
through the history loader. Both actions honor `--output` and are mutually
exclusive with each other and the clear, summary, and repair actions. These use
only existing Redblue text, record, list, JSON, hashing, time, regular
expression, and file APIs and add no new `[BLOCKED_BY_CORE]` entries. The
durability, concurrency, locking, canonical-file-identity, numeric-precision,
pre-read-size, process-liveness, and exit-status limits recorded as API-003
through API-011 still apply.

The Slice 3 history-import pass added a standalone `--history-import PATH`
action that merges checksummed JSONL produced by `--history-export` or a plain
JSON array into the active history. Import runs under the same history PID lock,
restores a missing primary from `.bak` before merging, re-checksums every
accepted entry, skips corrupt, non-object, and oversized candidates, reports
imported/invalid/dropped counts, and applies `--history-limit` to the combined
file. It honors `--output` and is mutually exclusive with the clear, summary,
repair, export, and verify actions. These use only existing Redblue text,
record, list, JSON, hashing, time, regular-expression, and file APIs and add no
new `[BLOCKED_BY_CORE]` entries. The durability, concurrency, locking,
canonical-file-identity, numeric-precision, pre-read-size, process-liveness, and
exit-status limits recorded as API-003 through API-011 still apply.

The Slice 3 backup-salvage pass relaxed recovery so a partially corrupt `.bak`
is salvaged instead of rejected when the primary is missing, unreadable, or
fully corrupt. Valid backup entries are restored and damaged lines are dropped,
with `repaired` counts carried through load, append, import, and standalone
repair. The same pass redacts URL values inside tags, reports attempt, retry,
dry-run, and regression totals in the history summary text, and tolerates a
UTF-8 BOM on JSON response bodies for assertions and pretty-printing. These use
only existing Redblue text, record, list, JSON, hashing, time, and file APIs and
add no new `[BLOCKED_BY_CORE]` entries. The durability, concurrency, locking,
canonical-file-identity, numeric-precision, pre-read-size, process-liveness, and
exit-status limits recorded as API-003 through API-011 still apply.

The Slice 3 defaults/failure-threshold pass added suite-level `defaults`
(`retries`, `retry_delay`, `tags`, `assertions`) that merge into request objects
with per-request overrides, plus a `--max-failures N` stop policy alongside
`--fail-fast`. Invalid default types fail before scheduling, and the report
exposes the configured threshold. These use only existing Redblue text, record,
list, JSON, and numeric APIs and add no new `[BLOCKED_BY_CORE]` entries. The
durability, concurrency, locking, canonical-file-identity, numeric-precision,
pre-read-size, process-liveness, and exit-status limits recorded as API-003
through API-011 still apply.

The Slice 3 review-hardening pass made assertion `equals` strict by value type
(with explicit `coerced equals`/`coerced not equals` operators for legacy loose
matching), made `all_passed` and non-list `summarize` inputs fail closed, rejected
nested/repeated regex quantifiers, alternation inside quantified groups,
quantified empty groups, oversized quantifier bounds, backreferences,
lookaround, and malformed quantifiers before `regex.is_match`, rejected
percent-encoded URL hosts, pinned regular-file reads through an
identity-checked descriptor path, rejected symlinks/non-regular/oversized files,
added aggregate clone node/byte budgets with shared pre-cloned suite default
assertions, fixed malformed credential URL redaction, and made history checksum
resolution fail closed with explicit diagnostics when the environment source is
unreadable or the configured key is blank. True DNS/AAAA resolution and redirect
revalidation remain blocked by API-012; unbounded response buffering and missing
network timeouts remain blocked by API-013 (api_tester is explicitly
not production-ready for untrusted network targets until core adds timeouts and
streaming limits); Linux-only `/proc/self/environ` key resolution remains
blocked by API-011; descriptor-level no-follow reads remain blocked by API-014.

The Slice 4 review-hardening pass tightened history framing and assertion output
accounting. History lines now strip only a single trailing CR as a canonical
CRLF terminator, reject any remaining raw CR before checksum verification, and
require canonical `<64-hex-hmac><space><JSON-object>` framing so embedded CR
bytes are never normalized away before HMAC verification (history load, verify,
snapshot, append, and import all share this path). Assertion bounding now uses a
single per-request serialized-output budget, reserves room for one explicit
budget-exceeded result, bounds failure display strings and structured JSON
previews without repeatedly stringifying or full-body slicing, and caps
path/operator/message/actual/expected on every result. These changes use only
existing Redblue text, bytes, JSON, hashing, time, and file APIs and add no new
`[BLOCKED_BY_CORE]` entries; API-003 through API-014 still apply.
