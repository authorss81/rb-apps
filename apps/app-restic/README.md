# app-restic

An encrypted, deduplicated backup CLI written in pure Redblue. It follows the
proven restic model: content-defined chunking, content-addressed chunk ids,
per-repository master keys protected by a password-derived key, authenticated
encryption for every stored object, and append-only snapshots that reference
deduplicated chunks.

Repositories can be local files or HTTP endpoints. The implementation is
intentionally self-contained and does not interoperate byte-for-byte with the
upstream restic repository format.

## Features

- Content-defined chunking with a rolling hash (`min` 512, `max` 4096, divisor
  1024, window 48 by default).
- Repository-keyed HMAC-SHA256 chunk ids and cross-snapshot deduplication.
- PBKDF2-HMAC-SHA256 password key derivation with a per-repository salt and
  iteration count. Both the CLI `init` path and library `init_repo` require
  iterations between 100000 and 600000 (default 600000); production
  `open_repo` rejects configs below 100000 or above 600000 as
  `config_corrupt`. Production
  repository APIs (`init_repo`, `open_repo`, `derive_key`) provide no weak-KDF
  escape hatch;
  the isolated test fixture `AppResticTestFixture.derive_key_test` helper
  accepts only test-floor rounds and is never accepted by production config creation or opening.
  Deterministic low-iteration repositories in tests are created and opened
  through the isolated test fixture module outside `src/`
  (`AppResticTestFixture`).
- HMAC-SHA256 keystream encryption with encrypt-then-MAC authentication for
  config keys, chunks, and snapshots. Production entry points (`init_repo`,
  `open_repo`, and CLI crypto commands) fail closed with `crypto_unaudited`
  unless the explicit unsafe test-only boundary is opted into
  (`unsafe_unaudited_crypto: yes` / `--unsafe-unaudited-crypto`); all-zero,
  periodic, and low-diversity master keys are rejected.

### Versioned crypto threat model (`app-restic-crypto:v2`)

The token construction and known-answer vectors remain frozen and self-contained;
the format does not interoperate byte-for-byte with upstream restic. Container
format version 1 is explicitly bound to crypto construction
`app-restic-crypto:v2`; config records carry both `version` and
`crypto_format`, and every parser rejects mismatched pairs. The v2 boundary
raises the production KDF policy to 100,000-600,000 PBKDF2-HMAC-SHA256
iterations with a 600,000 default, and weak/oversized configs fail closed
before derivation. Its threat model is: offline attackers who
observe repository ciphertext may attempt bit forgery, truncation, cross-object
transplant, cross-key decryption, or nonce-reuse keystream recovery, but must
not be able to forge or decrypt without the master key. Every stored token is
authenticated encrypt-then-MAC over the effective nonce and ciphertext
(identity-bound tags for chunks/snapshots/packs), rejects malformed/canonical
base64, zero nonces, truncated tokens, and cross-key opens; the effective
stream nonce binds a master-derived nonce subkey, caller nonce, plaintext
length, and plaintext bytes with HMAC-SHA256 so reusing a caller nonce with
different plaintext never repeats keystream. The KDF requires
100,000-600,000 PBKDF2-HMAC-SHA256 iterations (default 600,000).

Residual limits and formal restriction for this boundary: the construction is
implemented in pure Redblue rather than an audited native AEAD or KDF library,
has a public fixed config `CHECK_NONCE`, and uses deterministic data-derived
convergent nonces for content-addressed storage (so equal plaintext/nonce/
master pairs are intentionally identical). It is restricted to the versioned
`app-restic-crypto:v2` container format with per-repository random master keys
and authenticated encrypt-then-MAC tokens; it must not be exposed or reused as
a general-purpose AEAD/KDF API, and standard AEAD nonce-misuse resistance and
third-party cryptographic audit are not claimed (`crypto_boundary_status()`
reports `audited: no`, `restricted_domain: yes`, and the `RESTIC-011` core
blocker). A future v3 format boundary must migrate to vetted native AEAD/KDF
primitives when core exposes them; token construction and known-answer vectors
remain frozen for compatibility. Cross-implementation vectors independently
computed with Python `hashlib`/`hmac` cover HMAC-SHA256, PBKDF2-HMAC-SHA256,
subkey derivation, effective nonce derivation, keystream ciphertext, tag,
identity-bound tag, and frozen sealed tokens in
`tests/app-restic_review_round18_hardening_test.rbl` and
`tests/app-restic_review_round19_adversarial_test.rbl`. Production `init_repo`,
`open_repo`, and CLI commands fail closed with code `crypto_unaudited` unless
callers explicitly opt into the unsafe test-only boundary via
`unsafe_unaudited_crypto: yes` or `--unsafe-unaudited-crypto`; tests cover
forgery, truncation, ciphertext/tag swap, identity/key confusion, nonce reuse,
malformed tokens, weak master keys, and the production gate, along with
constant-time API fail-closed behavior, secret-lifecycle status, and hardened
KDF floor/ceiling rejection/acceptance. Redblue immutable strings and lack of secure
zeroization/mlock remain explicitly reported by `secret_lifecycle_status()` and
core blockers `RESTIC-012`/`RESTIC-013`; CLI password references are dropped as
soon as unlock completes and diagnostics never include password material.
- Snapshot listing, restore, integrity checks, `find`, `diff`, `stats`,
  `forget`, and unreferenced-chunk `prune`. Restore re-verifies every
  decrypted chunk id and size before writing, rejects absolute or `..`
  traversal paths, and rejects canonical parent/child destination conflicts in
  preflight before touching any destination, so tampered repositories fail
  cleanly instead of producing corrupt or out-of-tree output. Post-commit
  readback verification uses `committed_read_matches()` and rejects truncated
  or oversized reads even when text prefixes match. Filesystem lstat errors are
  classified by structured `error_kind` plus parent directory listing
  inspection (not error-message substrings); symlink predicates fail closed
  (`yes`) on malformed/unreadable/unknown-error paths.
- Bounded-cryptographic-input hardening: OS random draws fail closed and
  requested random hex lengths are capped at 256 characters; authentication
  checks use fixed-length non-early-exit comparisons that enforce the expected
  MAC/key-id/token length before comparing; local source and repository reads
  pin descriptors through `/proc/self/fd`, stream capped lines, run a bounded preflight scan that aborts before
  materializing or copying bytes beyond expected/max, reconstruct
  LF/CRLF/lone-CR content exactly, and for ambiguous endings copy only from the
  pinned descriptor into a private CSPRNG-named exclusive temp, pin and unlink
  that temp, verify its exact size, read only the pinned private descriptor,
  and reject oversized or changed files; excludes are applied before
  directory descent/accounting so pruned subtrees cannot trip entry or
  directory caps; valid UTF-8 filenames are accepted with lowercase/NFD
  canonical collision keys; multi-file restore decrypts, authenticates,
  size-checks, and UTF-8-validates every file before writing any destination,
  snapshots prior destination bytes, and restores those prior bytes if a
  staged overwrite fails post-rename verification; staged local and restore
  commits stage, verify, and rename relative to a pinned destination directory
  descriptor.
- Master-key CLI hardening: `init` rejects raw `--master-key`/`--master-key=`
  arguments because they expose key material in process argv; use
  `--master-key-file FILE` (bounded local read, trailing newline stripped,
  even-length 64-character hex required, and all-zero/periodic/low-diversity
  keys rejected). Backup source collection and snapshot
  loading/restore reject canonical parent/child path conflicts before reading
  or writing files, and malformed/lone-surrogate snapshot JSON fails closed
  with a controlled error.
- Strict option and token boundaries: option-taking APIs validate that options
  are either omitted (`nothing`) or a record whose keys are allowlisted for
  that operation; unknown keys and non-record values fail closed before lock
  or repository writes, and non-boolean safety flags such as `dry_run` never
  silently default to live execution. Public `open` and all repository chunk,
  pack, snapshot, check, restore, and `cat` paths require identity-bound
  sealed tokens; legacy unbound byte-token fallbacks are rejected. Direct
  path-segment validation rejects both backslashes and quotes in addition to
  Windows-reserved names, trailing dots/spaces, and traversal segments.
- Encrypted, content-addressed pack objects assembled with a bounded
  `--pack-size` buffer in addition to per-chunk objects. `check` and `prune`
  cross-check each pack's decrypted chunk list against its index record, so
  neither side is trusted on its own.
- Incremental backups re-verify existing chunk objects and packs before
  reusing them for deduplication. Missing, tampered, or key-mismatched
  objects are re-sealed or rewritten instead of being trusted.
- Snapshot loading rejects malformed parent ids and file records whose chunk
  sizes do not add up to the recorded file size, so `check`, `restore`, and
  `prune` cannot rely on inconsistent cached metadata.
- Resumable pack uploads. A durable `upload-meta-<id>` journal records every
  part hash; an interrupted upload is resumed from verified parts, and an
  incomplete upload is reported as `partial_upload` instead of being mistaken
  for a complete pack.
- Crash-safe index and snapshot-list commits through pending objects and atomic
  renames, with generation counters and SHA-256 checksums. `check` re-reads the
  on-disk index/snapshot list instead of trusting a cached in-memory record.
- Advisory repository locks with owner, PID, host, time, and release token.
  Live foreign lock holders produce `lock_contention`; stale PIDs are
  reclaimable; a mismatched release token is refused.
- Actionable result codes such as `key_mismatch`, `tampered_pack`,
  `partial_upload`, `lock_contention`, and `index_tampered`.
- Excludes use documented substring containment semantics (`--exclude token`
  skips `mytoken.txt`). Dry-run backups, excludes, tags, parent snapshots, caller-supplied file
  metadata, and host/time metadata.
- Local repositories as an existing directory or as a flat file prefix.
- Remote repositories over HTTP/S3-compatible object URLs with a deterministic
  mirror transport for tests.

## Layout

- `src/app-restic.rb` - thin CLI entrypoint that imports `AppRestic` and
  dispatches `main_result`; it contains no module definitions.
- `src/modules/AppRestic.rb` - canonical module implementation (crypto,
  chunking, store backends, repository lifecycle, snapshots, CLI command
  dispatch, and module API), guarded by a source-size test.
- `src/modules/AppResticTables.rb` - generated data-only module holding the
  large XOR and Unicode lookup tables outside the production module body.
- `modules/AppRestic.rb`, `modules/AppResticTables.rb`, and
  `src/modules/AppRestic.rb` - import links/layout so `import AppRestic`
  resolves from the project root and from `src/` without duplicate definitions.
- `tests/app-restic_test.rb` - deterministic unit and integration tests.
- `tests/app-restic_extra_test.rbl` - production-hardening coverage for
  repeated-file/incremental deduplication, integrity-driven repair, snapshot
  metadata validation, upload conflicts, and forced lock recovery.
- `tests/fixtures/restore/` - pre-created restore target fixture.
- `redblue.manifest` / `rb.toml` - project metadata.

## Run

From `apps/app-restic`:

```sh
rb run src/app-restic.rb --repo tests/restic_demo --password-file secret.txt init
rb run src/app-restic.rb --repo tests/restic_demo --password-file secret.txt backup README.md
rb run src/app-restic.rb --repo tests/restic_demo --password-file secret.txt snapshots
rb run src/app-restic.rb --repo tests/restic_demo --password-file secret.txt ls <snapshot-id>
rb run src/app-restic.rb --repo tests/restic_demo --password-file secret.txt restore <snapshot-id> --target tests/fixtures/restore
rb run src/app-restic.rb --repo tests/restic_demo --password-file secret.txt check
rb run src/app-restic.rb --repo tests/restic_demo --password-file secret.txt stats
rb run src/app-restic.rb --repo tests/restic_demo --password-file secret.txt forget <snapshot-id> --prune
```

Pass the repository password with `--password-file FILE`; raw `--password`/`-p`
flags are rejected because they expose secrets in process argv. Password-file
contents preserve whitespace and strip only one trailing line ending.
`--help` prints full usage.

## Repository URIs

| Form | Meaning |
| --- | --- |
| `DIR` or `local:DIR` | Existing directory: keys are written as files inside it. |
| `PREFIX` or `local:PREFIX` | Missing path: keys are written beside it as `PREFIX-config`, `PREFIX-chunk-<id>`, and so on. |
| `remote:http://host/repo` | HTTP base URL without an extra scheme prefix. |
| `http://host/repo` | HTTP base URL. |
| `s3://bucket/prefix` | S3 object URL (`https://bucket.s3.amazonaws.com/prefix`). Signing is delegated to an S3 gateway or mirror. |
| `s3+http://host/bucket` | Unencrypted S3-compatible endpoint. |
| `s3+https://host/bucket` | TLS S3-compatible endpoint. |

Remote transport is fail-closed when the core network API cannot provide the
guarantees the repository needs: `network.get` buffers a complete response with
no streaming/size cap, and `network.post` has no conditional create, CAS,
status, or header support. Live remote reads, writes, and deletes are therefore
refused instead of risking unbounded allocation or overwriting another writer's
objects. `open_remote_store(base, mirror_uri)` attaches a local mirror; mirrored
stores perform deterministic local operations and report degraded remote status
(`remote_ok: no`, `degraded: yes`) when the remote endpoint cannot be mutated or
read. Without a mirror, listing and clearing a remote repository are not
supported. Remote host lexical validation (`host_is_safe_remote`/
`valid_remote_base`) is complemented by a DNS-resolution-aware SSRF gate:
`host_resolved_addresses_safe(host, addresses)` requires a non-empty resolution
whose addresses are all public (rejecting loopback, private, link-local,
unique-local, multicast, documentation, and IPv4-mapped IPv6 ranges),
`remote_store_pin_resolution(store, addresses)` records verified public pins,
and `remote_egress_policy()` states that any audited external transport must
resolve once, validate, pin, and connect only to the pinned public address.
Live transport remains disabled because Redblue's network API cannot pin
resolved addresses or supply conditional/CAS headers.

## CLI commands

| Command | Description |
| --- | --- |
| `init [--iterations N] [--salt HEX] [--master-key-file FILE] [--created SECONDS]` | Create a repository. |
| `backup PATH... [--tag TAG] [--host NAME] [--time SECONDS] [--parent ID] [--exclude TEXT] [--dry-run] [--pack-size BYTES] [--part-size BYTES]` | Snapshot files and directories. Pack size bounds memory; part size controls resumable upload granularity (`0` disables part journaling). |
| `snapshots` | List snapshots by time. |
| `ls SNAPSHOT` | List files and sizes in a snapshot. |
| `restore SNAPSHOT --target DIR [--flat]` | Restore a snapshot; `--flat` drops directory prefixes. |
| `check` | Verify chunk and pack decryption, ids, sizes, snapshot references, index/snapshot checksums, key id, lock ownership, incomplete uploads, and leftover pending writes. |
| `forget SNAPSHOT [--prune] [--keep-file]` | Remove a snapshot from the list and delete it unless `--keep-file`. |
| `prune` | Delete chunks and packs not referenced by any snapshot after verifying every referenced pack. |
| `stats` | Show snapshot, file, byte, and chunk totals. |
| `find PATTERN` | Find file paths containing a substring across snapshots. |
| `diff SNAP1 SNAP2` | Show added, removed, and changed paths. |
| `cat chunk ID` / `cat snapshot ID` | Print a decrypted chunk or snapshot as text. |
| `help` | Show usage. |

Local repositories may be an existing directory or a file prefix. Because
Redblue has no `mkdir` API, nested restore targets must already exist, and
binary files that are not valid UTF-8 are refused.

## Module API

```redblue
import AppRestic

set opened_store to AppRestic.store_open("repo-prefix")
set initialized to AppRestic.init_repo(opened_store.store, "secret", {
    salt: "00112233445566778899aabbccddeeff",
    master_key: "0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef",
    iterations: 600000,
    created: 1000
})

set opened to AppRestic.open_repo(opened_store.store, "secret")
set result to AppRestic.backup(opened.repo, ["notes.txt"], {tags: ["daily"], time: 2000})
set restored to AppRestic.restore_snapshot(opened.repo, result.snapshot.id, "tests/fixtures/restore", {})
```

Important functions:

| Function | Result |
| --- | --- |
| `store_open(uri)` | `{ok, store, message}` |
| `open_remote_store(base, mirror)` | `{ok, store, message}` |
| `init_repo(store, password, options)` | `{ok, repo, message}` |
| `open_repo(store, password)` | `{ok, repo, message}` |
| `remove_repo(store)` | Deletes repository objects. |
| `backup(repo, sources, options)` | `{ok, code, repo, snapshot, summary, errors, message}` |
| `write_pack(store, master_key, chunks, options)` | Build and store one encrypted pack; uses the resumable journal when `part_size > 0`. |
| `upload_begin(store, id, pack_key, text, part_size)` | Create a durable upload journal. |
| `upload_write_part(store, id, index, text)` | Write one verified part, skipping it when the existing hash matches. |
| `upload_status(store, id)` | `{present, missing, bad}` for an upload journal. |
| `upload_finish(store, id)` | Assemble and verify a complete upload; returns `partial_upload` when parts are missing. |
| `upload_pack_resumable(store, pack_key, text, part_size, id)` | Resume missing parts and commit the pack. |
| `upload_abort(store, id)` | Delete an upload journal and its parts. |
| `lock_acquire(store, options)`, `lock_guard(store, options)` | Acquire or test the advisory repository lock. |
| `lock_inspect(store, options)`, `lock_release(store, token)`, `lock_force_release(store)` | Inspect staleness and release with token checking. |
| `list_snapshots(repo)` | `{ok, snapshots, message}` |
| `load_snapshot(repo, id)` | `{ok, id, snapshot, message}` |
| `restore_snapshot(repo, id, target, options)` | `{ok, restored, errors, message}` |
| `check_repo(repo)` | `{ok, code, chunks, snapshots, packs, pack_chunks, key_ok, auth_failures, partial_uploads, lock, locked, lock_stale, errors, message}` |
| `prune_repo(repo)` | `{ok, code, repo, removed, kept, removed_packs, kept_packs, message}` |
| `forget_snapshot(repo, id, options)` | `{ok, repo, message}` |
| `stats_repo(repo)` | `{ok, snapshots, files, bytes, chunks, chunk_bytes, repo_id, errors, message}` |
| `diff_snapshots(repo, first, second)` | `{ok, added, removed, changed, message}` |
| `find_files(repo, pattern)` | `{ok, files, errors, message}` |
| `cat_chunk(repo, id)`, `cat_snapshot(repo, id)` | `{ok, value, message}` |
| `run_command(arguments)` | `{ok, output, message}` |

`repo` records contain `store`, `config`, `master_key`, `index`, and
`snapshots`.

## Repository layout

- `config` - salt, iteration count, chunker settings, repo id, and the sealed
  master key plus password check value.
- `index` - checksummed, generation-stamped mapping of chunk id to size and
  pack id to its chunk list. Chunk and pack contents are encrypted.
- `snapshots` - checksummed list of snapshot ids. Snapshot documents are
  encrypted.
- `chunk-<sha256>` - encrypted, authenticated chunk data.
- `pack-<sha256>` - encrypted, authenticated pack containing sealed chunks.
- `upload-meta-<id>` and `upload-part-<id>-<n>` - resumable upload journal and
  verified parts; both are removed after a successful pack commit.
- `lock` - advisory owner/PID/token lock record.
- `*.pending`, `*.pending-<random>` - atomic-commit scratch objects that are
  removed after the final rename.
- `snapshot-<id>` - encrypted snapshot metadata and file/chunk references.

Snapshot ids are SHA-256 digests of the canonical snapshot fields. Each chunk
and snapshot uses a deterministic nonce derived from its id, which makes test
vectors stable; the master key supplies per-repository confidentiality and
authentication.

## Cryptography boundary (format version v2)

`AppRestic.crypto_format_version()` returns `"app-restic-crypto:v2"`. All
crypto in this format is implemented in pure Redblue over the core
`hash.sha256`, `hex`, and `base64` primitives and OS CSPRNG draws; Redblue
currently exposes no native AEAD, HMAC, PBKDF2, or constant-time comparison
API. The v2 construction and policy are:

- PBKDF2-HMAC-SHA256 (32-byte derived key) over password and per-repository
  salt, with new-repository creation floor `MIN_CREATION_ITERATIONS = 600000`
  (`min_creation_iterations()`), legacy read/unlock floor
  `MIN_PRODUCTION_ITERATIONS = 100000` (`min_production_iterations()`), default
  `DEFAULT_ITERATIONS = 600000`, and maximum `MAX_ITERATIONS = 600000`. New
  repository creation through `init_repo` and CLI `init --iterations` requires
  `MIN_CREATION_ITERATIONS = 600000` (up to `MAX_ITERATIONS = 600000`) and
  writes no config below that creation floor, while production
  `open_repo`/validation still accepts legacy
  100000-iteration configs (and rejects below 100000). Config records bind
  container `version: 1` to `crypto_format: "app-restic-crypto:v2"`; production
  `open_repo`, config validation, and the isolated fixture parser reject
  mismatched pairs and enforce the iteration range. Production `open_repo`
  enforces the legacy floor on the config before deriving; only the test-only
  `AppResticTestFixture.derive_key_test` helper or
  `AppResticTestFixture.open_repo_test` in the test namespace may derive/accept
  weak fixtures, and production repository APIs never call them.
- HMAC-SHA256 for config/index/snapshot authentication tags, lock-token
  checks, key-id checks, repository-keyed chunk ids, and the block keystream.
  Sealed tokens are encrypt-then-MAC with a plaintext-derived effective nonce
  (HMAC-SHA256 under the master-derived nonce subkey over caller nonce,
  plaintext length, and plaintext bytes) and 32-byte tag; bytes tokens use the
  explicit default identity `bytes:v1`, and object-sealed variants bind the tag
  to a caller identity. Secret comparisons use
  fixed-length expected-size enforcement (`equal_bytes_fixed` /
  `secure_text_equal_fixed`) before a branchless arithmetic accumulator.
- Not byte-compatible with upstream restic repositories.

Known-answer vectors are frozen in
`tests/app-restic_review_round9_hardening_test.rbl` and backed by independent
reference computation (Python `hmac`/`hashlib.pbkdf2_hmac`) plus frozen
stored-token bytes:

- HMAC-SHA256 key `"key"`, message `"The quick brown fox jumps over the lazy
  dog"` (RFC 4231 case 2) = `f7bc83f430538424b13298e6aa6fb143ef4d59a14946175997479dbc2d1a3cd8`.
- PBKDF2-HMAC-SHA256 `"password"`, salt hex
  `00112233445566778899aabbccddeeff`, 2 iterations, 32 bytes =
  `e8127e60afb449aec7afef58b660368783d928a3a987a85ab41416681b45435c`.
- `seal_bytes_with_nonce(master = 00112233445566778899aabbccddeeff repeated,
  data = "restic crypto vector", nonce = 00112233445566778899aabbccddeeff)` =
  `l2J6lnkohBuEsYAkj5Zyn6a1G7u9Qy8bhsHu9/tkwe/X26RH3UtkKak9YenJ5VB8CIVUvsh8/I4m+UWR1hjT5WJ+BXM=`
  (identical to `seal_with_nonce` for the same text bytes).
- `seal_object_bytes_with_nonce` for the same input and identity `"chunk:a"` =
  `l2J6lnkohBuEsYAkj5Zyn6a1G7u9Qy8bhsHu9/tkwe/X26RH1AYIbCuRKD1vrKb13mbs8Shw5gZWGzvwt5GXq97aZr8=`.

Boundary caveats are tracked as `[BLOCKED_BY_CORE] RESTIC-APP-029`,
`RESTIC-APP-054`, and shared `RESTIC-011`: the pure-Redblue arithmetic/table-
based equality is not backed by a native constant-time primitive, the custom
construction has not received an external cryptographic audit, and production
entry points therefore fail closed behind the explicit unsafe test-only opt-in
boundary. The chunk rolling-hash table now uses exact 32-bit vectors
(`chunk_table_value(0) == 0`) and weak master keys are rejected. Keying, nonce derivation, and frozen token
vectors remain stable; any future primitive/format change requires a new
version id and fresh vectors. Because this construction runs in pure Redblue,
the 100,000-iteration production floor consumes a large share of the default
interpreter step budget; a single production CLI command or `open_repo` fits,
but tests that exercise many production-floor commands are split across files
rather than weakening the KDF.

## Limitations

- No directory-creation API: local repository directories and nested restore
  targets must already exist. Flat prefix repositories avoid this for storage.
- No native binary-safe, bounded, or no-follow reader: local reads require
  `/proc/self/fd` descriptor pinning and line streaming, a single huge line can
  still allocate before the app cap runs, invalid UTF-8 files are rejected,
  and exact mixed-ending fallback runs a bounded line preflight, copies only
  from the pinned source descriptor into a private CSPRNG-named exclusive
  `/tmp` temp, pins and unlinks that temp, verifies its exact size, reads only
  the pinned private descriptor, and preserves exact endings. The residual core
  `files.copy` operation itself has no byte cap/progress callback, so a
  same-inode source that grows during that copy can consume extra temp I/O
  before post-copy size validation rejects it; no raw `files.read` is applied
  to a source pathname. Core lacks a native bounded-byte read API.
- Unicode path canonicalization uses lowercase plus a finite precomposed
  Latin/Greek NFD table because Redblue exposes no Unicode normalization API;
  valid UTF-8 names are accepted and aliases covered by the table collide
  (NFC/NFD/case), but Unicode normalization aliases outside that table are not
  folded. Invalid UTF-8/control/platform-unsafe segments remain rejected.
- Constant-time comparison is implemented with a branchless arithmetic loop
  after fixed expected-length checks; Redblue has no native constant-time
  primitive or bitwise ops, so interpreter timing/allocation side channels
  remain a documented residual.
- No native directory-fd mutation API: staged writes, exclusive creates, and
  deletes approximate it through `/proc/self/fd/N` with parent identity
  revalidation; procfs is required and no-replace/no-follow renames are
  unavailable.
- The network API exposes request bodies only, with no status, headers, or
  DELETE verb. Remote object lookup treats an empty body as missing, and delete
  uses the `delete/<key>` POST convention.
- Remote listing requires a mirror store; `prune` and `remove_repo` therefore
  need a local or mirrored repository.
- Locks are advisory JSON records with stale-PID reclaim because Redblue has no
  atomic exclusive-create or kernel file-locking API. Two processes can still
  race between inspection and the atomic lock write.
- S3 object URLs are supported, but request signing is delegated to an S3
  gateway or mirror because the network API cannot set SigV4 headers.
- File mode, mtime, and owner are not read automatically; callers can pass a
  `metadata` record (or list of records keyed by `path`) to preserve them.

Core limitations are recorded in `docs/ledger/app-restic.md` as
`RESTIC-APP-001` through `RESTIC-029`; shared summary entries are
`RESTIC-001` through `RESTIC-011`.

## Test

From `apps/app-restic`:

```sh
rb test
```

The suite covers PBKDF2 determinism and frozen HMAC/PBKDF2/seal known-answer
vectors, production weak-KDF rejection with fixture-only test opens,
authenticated encryption and tamper rejection, fixed-length constant-time
comparison length enforcement, chunking, init/open, deduplication,
encrypted-at-rest storage, snapshot restore/stats/check/ls, corruption
detection, forget/prune, diff/find, excludes (including pruned-subtree caps),
dry runs, remote mirror transport, URI handling, the CLI, pack integrity and
tamper detection, index-checksum tamper detection, key-mismatch reporting,
lock contention/stale reclaim, interrupted upload resume, metadata round-trips,
orphan-pack pruning, repeated-file and incremental deduplication, tampered
chunk/pack repair, strict snapshot metadata validation, valid UTF-8 filename
acceptance with canonical collision rejection, bounded exact-read preflight/temp
cleanup, hardened v2 KDF creation/legacy-read floor and ceiling, post-commit oversized-read rejection, restore preflight prefix conflicts, fail-closed lstat/symlink classification, pre-sort directory caps, rollback preserving prior destination bytes, upload conflicts, and forced lock recovery.

## Source collection work bound

`collect_source_files` performs incremental pre-read accounting from declared `lstat` sizes while traversing backup sources and rejects once `MAX_SOURCE_TOTAL_BYTES` is exceeded. Content digests used to detect same-size mutation between collection and backup read are computed only after all path, entry, duplicate, prefix-conflict, and aggregate-size invariants pass, bounding collection-time reads and hashing to the accepted total size. `source_collection_limits()` exposes the configured entry, directory, per-file, and aggregate byte limits.

Production crypto remains explicitly unaudited and fail-closed (`crypto_production_use_allowed() == no`, `crypto_boundary_status().production_ready == no`, `cli_opt_in_safe_for_production == no`); audited native AEAD/KDF/constant-time/zeroization primitives remain blocked by core (`RESTIC-011`, `RESTIC-012`, `RESTIC-013`). The canonical helpers `drop_secret_reference_text`/`drop_secret_reference_bytes` (with deprecated `zeroize_secret_text`/`zeroize_secret_bytes` compatibility aliases) explicitly perform reference drops only, and `secret_lifecycle_status()` reports `reference_drop_helpers_only: yes` plus `canonical_reference_drop_helpers: ["drop_secret_reference_text", "drop_secret_reference_bytes"]`, `erasure_verified: no`, `residual_memory_exposure: yes`, `mlock_supported: no`, and `core_dump_protection: no`.
