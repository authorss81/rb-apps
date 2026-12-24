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
- SHA-256 chunk ids and cross-snapshot deduplication.
- PBKDF2-HMAC-SHA256 password key derivation with a per-repository salt and
  iteration count. Both the CLI `init` path and library `init_repo` require
  iterations between 10000 and 100000 (default 100000); there is no weak-KDF
  escape hatch. Deterministic low-iteration repositories in tests are created
  by an isolated test fixture module outside `src/`.
- HMAC-SHA256 keystream encryption with encrypt-then-MAC authentication for
  config keys, chunks, and snapshots.
- Snapshot listing, restore, integrity checks, `find`, `diff`, `stats`,
  `forget`, and unreferenced-chunk `prune`. Restore re-verifies every
  decrypted chunk id and size before writing and rejects absolute or `..`
  traversal paths, so tampered repositories fail cleanly instead of producing
  corrupt or out-of-tree output.
- Bounded-cryptographic-input hardening: OS random draws fail closed and
  requested random hex lengths are capped at 256 characters; lock-release and
  ownership tokens are compared without early-exit equality; local source and
  repository reads pin descriptors through `/proc/self/fd`, stream capped
  lines, reconstruct LF/CRLF content exactly, and reject oversized or changed
  files; multi-file restore decrypts, authenticates, size-checks, and
  UTF-8-validates every file before writing any destination, snapshots prior
  destination bytes, and rolls back committed files if a later staged write
  fails; staged local and restore commits stage, verify, and rename relative
  to a pinned destination directory descriptor.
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
- Dry-run backups, excludes, tags, parent snapshots, caller-supplied file
  metadata, and host/time metadata.
- Local repositories as an existing directory or as a flat file prefix.
- Remote repositories over HTTP/S3-compatible object URLs with a deterministic
  mirror transport for tests.

## Layout

- `src/app-restic.rb` - crypto, chunking, store backends, repository lifecycle,
  snapshots, CLI, and module API.
- `modules/AppRestic.rb` and `src/modules/AppRestic.rb` - import links so
  `import AppRestic` resolves from the project root and from `src/`.
- `tests/app-restic_test.rb` - deterministic unit and integration tests.
- `tests/app-restic_extra_test.rbl` - production-hardening coverage for
  repeated-file/incremental deduplication, integrity-driven repair, snapshot
  metadata validation, upload conflicts, and forced lock recovery.
- `tests/fixtures/restore/` - pre-created restore target fixture.
- `redblue.manifest` / `rb.toml` - project metadata.

## Run

From `apps/app-restic`:

```sh
rb run src/app-restic.rb --repo tests/restic_demo --password secret init
rb run src/app-restic.rb --repo tests/restic_demo --password secret backup README.md
rb run src/app-restic.rb --repo tests/restic_demo --password secret snapshots
rb run src/app-restic.rb --repo tests/restic_demo --password secret ls <snapshot-id>
rb run src/app-restic.rb --repo tests/restic_demo --password secret restore <snapshot-id> --target tests/fixtures/restore
rb run src/app-restic.rb --repo tests/restic_demo --password secret check
rb run src/app-restic.rb --repo tests/restic_demo --password secret stats
rb run src/app-restic.rb --repo tests/restic_demo --password secret forget <snapshot-id> --prune
```

Use `--password-file FILE` instead of `--password` to read a password from a
file. `--help` prints full usage.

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
supported.

## CLI commands

| Command | Description |
| --- | --- |
| `init [--iterations N] [--salt HEX] [--master-key HEX] [--created SECONDS]` | Create a repository. |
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
    iterations: 2048,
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

## Limitations

- No directory-creation API: local repository directories and nested restore
  targets must already exist. Flat prefix repositories avoid this for storage.
- No native binary-safe, bounded, or no-follow reader: local reads require
  `/proc/self/fd` descriptor pinning and line streaming, a single huge line can
  still allocate before the app cap runs, and invalid UTF-8 files are rejected.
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
`RESTIC-APP-001` through `RESTIC-011`; the older shared summary entries
remain `RESTIC-001` through `RESTIC-008`.

## Test

From `apps/app-restic`:

```sh
rb test
```

The suite covers PBKDF2 determinism, authenticated encryption and tamper
rejection, chunking, init/open, deduplication, encrypted-at-rest storage,
snapshot restore/stats/check/ls, corruption detection, forget/prune, diff/find,
excludes, dry runs, remote mirror transport, URI handling, the CLI, pack
integrity and tamper detection, index-checksum tamper detection, key-mismatch
reporting, lock contention/stale reclaim, interrupted upload resume, metadata
round-trips, orphan-pack pruning, repeated-file and incremental
deduplication, tampered chunk/pack repair, strict snapshot metadata
validation, upload conflicts, and forced lock recovery.
