# pass_manager findings ledger

This file records pass_manager-specific `[BLOCKED_BY_CORE]` items. The shared
`docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md` remains the cross-app index and is not
edited by the pass_manager slice.

| ID | Status | Target | Summary |
| --- | --- | --- | --- |
| PM-001 | [BLOCKED_BY_CORE] | pass_manager / stdlib files | No `fsync`, `fdatasync`, or explicit file-flush API exists. Vault writes use a unique temporary sibling followed by an atomic rename, so an interrupted command leaves the previous vault intact, but the rename cannot be forced to stable storage before success; power-loss durability depends on the operating system writeback policy. |
| PM-002 | [BLOCKED_BY_CORE] | pass_manager / core concurrency | No file-locking, atomic exclusive-create, thread, async, timer, select, or poll API exists. pass_manager uses a cooperative lock file and reclaims locks whose owner PID is no longer alive (or whose unknown-owner epoch is older than the stale timeout), but two processes can still race between the stale check and the rename. |
| PM-003 | [BLOCKED_BY_CORE] | pass_manager / CLI exit status | Redblue exposes no process-exit or status-code API. The CLI validates flags, lengths, seeds, passwords, entry fields, vault schemas, and recovery state and prints descriptive `Error: ...` diagnostics, but a failed run still exits 0, so scripts must inspect stderr or call `run_command` and check `ok`. |
| PM-004 | [BLOCKED_BY_CORE] | pass_manager / core memory | No memory-locking, guarded allocation, or explicit secure-zeroization API exists. Derived keys, decrypted entries, and CLI password arguments live in ordinary Redblue values and can be copied or written to swap by the runtime; pass_manager avoids logging secrets but cannot guarantee they are erased from memory after use. |
| PM-005 | [BLOCKED_BY_CORE] | pass_manager / stdlib files | No `stat`, `lstat`, inode, hardlink-identity, or permission API is exposed. pass_manager rejects directories and known special device trees and uses atomic sibling renames, but it cannot verify that a vault path is a regular file with restrictive permissions or detect a hardlink alias. |
| PM-006 | [BLOCKED_BY_CORE] | pass_manager / stdin | Redblue exposes line-oriented `input()` but no hidden or raw terminal input API. The CLI therefore accepts the master password through `--password` or `--password-file`; it cannot prompt without echoing the password, so shell history, process arguments, and password-file contents remain disclosure risks. |
| PM-007 | [BLOCKED_BY_CORE] | pass_manager / KDF work factor | The HMAC-SHA256 key-derivation loop is implemented in pure Redblue and consumes the interpreter step budget before reaching a modern PBKDF2 work factor. Benchmarks on this runtime took about 2.8s for 3000 rounds, 4.7s for 5000, and 9.3s for 10000, while 20000 rounds aborted at the 32,000,000-step budget. `derive_key` refuses rounds above 4096 and returns an empty key rather than hanging, so the default and maximum are capped at 4096. Reaching roughly 600,000 PBKDF2 rounds, or using a native constant-time KDF, requires core or stdlib support. |
| PM-008 | [BLOCKED_BY_CORE] | pass_manager / stdlib files | No `stat`, file-size, or streaming/partial-read API is exposed, so the 64 MiB vault read ceiling, the 64 MiB import-file ceiling, and the 4098-character password-file ceiling are enforced after `files.read` has already allocated the whole file. The limits reject oversized payloads before JSON parsing, decryption, or password use, but cannot prevent the initial allocation, and a blocking special file that bypasses the known-device guard could still stall the read. |
| PM-009 | [BLOCKED_BY_CORE] | pass_manager / cooperative lock | The `.lock` payload is read with the same unbounded `files.read` path as vaults. Directory and known special-device lock paths are now rejected before reading, but no `stat` or non-blocking/partial-read API exists to identify a FIFO or bound a regular lock file, so a FIFO or an oversized lock file at `<vault>.lock` can still stall or exhaust memory in `lock_status`/`acquire_lock`, including the passwordless `info` command. |

Slice 2 hardening did not require new core features: schema validation,
constant-work byte comparison, UTF-8 BOM tolerance, atomic temporary-file
writes, previous-vault backups, corrupt-vault quarantine and restore,
unsupported-version refusal, cooperative PID-aware locks, stale-lock reclaim,
structured load errors, entry rename/update/stats/export helpers, complete CLI
dispatch, dry-run validation, strict integer parsing, end-of-options handling,
JSON output, cross-process persistence tests, HMAC-SHA256 DRBG password
generation, rejection sampling, control-character rejection and output
sanitisation, random nonces and salts, SHA-256 vault integrity checks,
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
rejects the remaining zero-width and bidi format characters (U+200C, U+200D,
U+2060-U+206F, U+00AD) in labels; validates `new_vault`/`new_vault_with_salt`
inputs so a bad password, salt, or iteration count returns `nothing` instead of
an unopenable vault; rejects directory and known special-device lock paths
before reading; and folds the previously ignored `.rbl` suite into the
`rb test` discovery set as `pass_manager_slice3_extra_test.rb`. FIFO and
oversized lock files still require core support and are tracked as PM-009.
