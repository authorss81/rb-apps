# pass_manager findings ledger

This file records pass_manager-specific `[BLOCKED_BY_CORE]` items. The shared
`docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md` cross-app index mirrors the pass_manager
blockers as PM-001 through PM-010.

| ID | Status | Target | Summary |
| --- | --- | --- | --- |
| PM-001 | [BLOCKED_BY_CORE] | pass_manager / stdlib files | No `fsync`, `fdatasync`, or explicit file-flush API exists. Vault writes use a unique temporary sibling followed by an atomic rename, so an interrupted command leaves the previous vault intact, but the rename cannot be forced to stable storage before success; power-loss durability depends on the operating system writeback policy. |
| PM-002 | [BLOCKED_BY_CORE] | pass_manager / core concurrency | Core exposes `files.create_exclusive` (used for atomic cooperative lock creation), but no advisory file locks, atomic compare-and-delete, inode-checked unlink, threads, async tasks, timers, select, or poll APIs exist. pass_manager creates locks with `O_EXCL` semantics and blocks live owners even in the same PID, reclaiming only dead or stale locks; a hostile writer with lock-directory access can still race the recheck-to-delete window because core cannot unlink by inode and no kernel file lock exists. |
| PM-003 | [BLOCKED_BY_CORE] | pass_manager / CLI exit status | Redblue exposes no process-exit or status-code API. The CLI validates flags, lengths, seeds, passwords, entry fields, vault schemas, and recovery state and prints descriptive `Error: ...` diagnostics, but a failed run still exits 0, so scripts must inspect stderr or call `run_command` and check `ok`. |
| PM-004 | [BLOCKED_BY_CORE] | pass_manager / core memory | No memory-locking, guarded allocation, or explicit secure-zeroization API exists. Derived keys, decrypted entries, and CLI password arguments live in ordinary Redblue values and can be copied or written to swap by the runtime; pass_manager avoids logging secrets but cannot guarantee they are erased from memory after use. |
| PM-005 | [BLOCKED_BY_CORE] | pass_manager / stdlib files | `path.lstat` supplies kind/size/is-symlink and `path.realpath` resolves existing paths, so pass_manager now rejects symlinks, directories, devices/FIFOs by kind, and oversized files before bounded reads, then revalidates kind/size/realpath after reading. Core still exposes no numeric mode/permission field, `chmod`, `umask`, inode/hardlink identity, no-follow open handle, or descriptor-relative open/rename/unlink, so a same-user attacker can still swap a path between precheck and `files.read`/`rename`, and vault/backup/temp/quarantine files inherit the process umask and cannot be verified as owner-only (see PM-010). |
| PM-006 | [BLOCKED_BY_CORE] | pass_manager / stdin | Redblue exposes line-oriented `input()` but no hidden or raw terminal input API. The CLI therefore accepts the master password through `--password` or `--password-file`; it cannot prompt without echoing the password, so shell history, process arguments, and password-file contents remain disclosure risks. |
| PM-007 | [BLOCKED_BY_CORE] | pass_manager / KDF work factor | The HMAC-SHA256 key-derivation loop is implemented in pure Redblue and consumes the interpreter step budget before reaching a modern PBKDF2 work factor. Benchmarks on this runtime took about 2.8s for 3000 rounds, 4.7s for 5000, and 9.3s for 10000, while 20000 rounds aborted at the 32,000,000-step budget. `derive_key` refuses rounds above 4096 and returns an empty key rather than hanging, so the default and maximum are capped at 4096. Reaching roughly 600,000 PBKDF2 rounds, or using a native constant-time KDF, requires core or stdlib support. |
| PM-008 | [BLOCKED_BY_CORE] | pass_manager / stdlib files | `path.lstat` provides kind/size/is-symlink metadata so the 8 MiB vault/import ceilings (plus a 4 MiB aggregate token budget and 512 KiB per-token cap enforced before decoding), the 4098-character password-file ceiling, and lock-size ceiling are rejected before `files.read`; symlinks, directories, and non-regular kinds such as FIFOs/devices are rejected pre-read and revalidated post-read. Core still exposes no streaming/partial-read API or no-follow open handle and `files.read(path)` re-resolves the path, so a path swapped between precheck and read can still block or allocate before the post-read failure and size cap; full closure requires chunked reads or handle-bound `fstat`. |
| PM-009 | [BLOCKED_BY_CORE] | pass_manager / cooperative lock | `.lock` payloads now use the same lstat-bounded regular-file read path as vaults (`MAX_LOCK_CHARS`), and symlink, directory, special-device, and oversized lock paths are refused before reading. Core still lacks a no-follow open/descriptor read and portable process-identity/start-time or monotonic clock APIs, so the precheck-to-read swap remains possible and lock liveness relies on Linux `/proc`. |
| PM-010 | [BLOCKED_BY_CORE] | pass_manager / stdlib files | `path.lstat` exposes only kind/size/is-symlink, and `files.create_exclusive` / `files.write` / `files.rename` expose no mode or `chmod` option, so vault, backup, temporary, and quarantine files inherit the process umask and pass_manager cannot set or verify `0600` permissions. Core also has no `fsync`/directory-flush API (PM-001), so atomic rename provides crash consistency but not guaranteed stable-storage durability. |

Slice 2 hardening did not require new core features: schema validation,
constant-work byte comparison, UTF-8 BOM tolerance, atomic temporary-file
writes, previous-vault backups, corrupt-vault quarantine and restore,
unsupported-version refusal, cooperative PID-aware locks, stale-lock reclaim,
structured load errors, entry rename/update/stats/export helpers, complete CLI
dispatch, dry-run validation, strict integer parsing, end-of-options handling,
JSON output, cross-process persistence tests, HMAC-SHA256 DRBG password
generation, rejection sampling, control-character rejection and output
sanitisation, random nonces and salts, HMAC-SHA256 vault integrity checks keyed by the check token,
authenticated backup recovery, and bounded iteration/password lengths all use
existing Redblue text, record, JSON, time, math, and file APIs.

Additional hardening in this slice adds case-insensitive search over names, usernames, and
notes; entry duplication; password-strength scoring; weak/reused-password
audits that never return secret values; `--password-file` and
`--new-password-file` input; explicit `restore [FILE] [--force]` with dry-run
and optional authentication; malformed or mismatched decrypted-entry rejection;
and directory/device-path guards for save, backup, copy, and restore. These use
only existing text, list, record, JSON, and file APIs, so no new
`[BLOCKED_BY_CORE]` items were added. `--password-file` reduces shell-history
and process-argument exposure but cannot stop another process with read access
from reading the password file itself; hidden terminal prompting remains
unavailable under PM-006.

Slice 3 hardening adds a bounded `load_vault_limited` read ceiling, per-field entry
limits, a search-query cap, bulk JSON `import` with `--force` and `--dry-run`,
an `info` command that reports metadata, backup presence, and lock ownership
without secrets, recovery of a missing vault from its backup, lexical
source/destination alias guards for backup, copy, and restore, and `lock_status`
inspection for free, held, stale, and malformed locks. These use only existing
text, list, record, JSON, file, time, and math APIs; the only new limitation is
PM-008, because the file-size and streaming-read APIs needed to reject an
oversized file before reading it are still unavailable.

The extra Slice 3 hardening pass adds an optional per-entry `url` field that is
validated, searched, and preserved across add, update, rename, duplicate,
import, export, save, backup, and recovery; `--no-ambiguous` password
generation that removes `0Oo1lI`; password-file directory, device, missing-path,
and size guards; malformed key-derivation input rejection; a post-write lock
session verification to narrow the reclaim race; and entry-order binding in the
integrity check. All of these use existing text, list, record, JSON, file, time,
and math APIs, so no new `[BLOCKED_BY_CORE]` items were added. Password files
inherit PM-008 because their size is checked after the read.

The security review slice closes the plaintext-secret leak in `--json list`,
`--json search`, and `--json update` by emitting only name/username/url
summaries (the password is never serialized, and list/search also omit notes);
rejects control and bidi format characters in labels and all non-name entry
fields (username, password, notes, url), sanitizes summary/export helpers, and
validates new vault inputs. It makes the `integrity` field mandatory on load
while documenting it as structural corruption detection backed by keyed HMAC
authentication; canonicalizes base64 so whitespace, malformed, and
non-canonical padding are rejected by schema validation and `open`; requires a
strict boolean `overwrite` for import; copies HMAC padding keys instead of
mutating caller-owned lists; and scores password strength with exact class
pools (26/26/10/25/distinct-other) and `floor(length * log2(pool))`.

The hardening also rejects zero/negative/fractional KDF rounds, uses atomic
`files.create_exclusive` locks that block a second same-PID session and reclaim
stale locks with a recheck, checks lstat metadata for symlinks/non-regular/oversized
files before bounded reads and post-read, reserves quarantine names exclusively,
uses exclusive-created temp files and rejects symlink destinations, and refuses
blank or non-text restore/recover passwords. Authenticated recovery no longer
falls back to a backup when the primary vault authenticates with a wrong
password, so a stale backup cannot roll back a rotated master password unless
the supplied password matches the backup. Regression coverage lives in
`tests/pass_manager_hardening_test.rb` plus updated existing suites.
Remaining core limits are tracked as PM-005/PM-008/PM-010 (filesystem TOCTOU,
modes, durability) and PM-002/PM-009 (lock and process identity).

| PM-011 | [BLOCKED_BY_CORE] | pass_manager / stdlib crypto | Core exposes only SHA-256 (implemented here with a pure-Redblue HMAC-SHA256 and counter-mode keystream with an HMAC tag), with no standard AEAD (AES-GCM/ChaCha20-Poly1305) or native keyed-MAC/KDF primitive. The vault therefore cannot migrate to audited standard AEAD or a calibrated modern KDF; HMAC authentication and unkeyed structural integrity are documented as a self-contained teaching construction and the work factor remains capped (PM-007). | Native `crypto.aes_gcm`, `crypto.chacha20_poly1305`, `crypto.hmac_sha256`, and `crypto.pbkdf2`/Argon2 APIs are unavailable; pass_manager uses its own RFC-verified HMAC-SHA256 and SHA-256. |
