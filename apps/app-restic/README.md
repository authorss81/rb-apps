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
  iteration count.
- HMAC-SHA256 keystream encryption with encrypt-then-MAC authentication for
  config keys, chunks, and snapshots.
- Snapshot listing, restore, integrity checks, `find`, `diff`, `stats`,
  `forget`, and unreferenced-chunk `prune`.
- Dry-run backups, excludes, tags, parent snapshots, and host/time metadata.
- Local repositories as an existing directory or as a flat file prefix.
- Remote repositories over HTTP with a deterministic mirror transport for tests.

## Layout

- `src/app-restic.rb` - crypto, chunking, store backends, repository lifecycle,
  snapshots, CLI, and module API.
- `modules/AppRestic.rb` and `src/modules/AppRestic.rb` - import links so
  `import AppRestic` resolves from the project root and from `src/`.
- `tests/app-restic_test.rb` - deterministic unit and integration tests.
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

For remote stores, objects are read with `network.get(URL/key)` and written with
`network.post(URL/key, body)`. Deletion uses `network.post(URL/delete/key, "")`.
`open_remote_store(base, mirror_uri)` attaches a local mirror so remote
operations are deterministic in tests; without a mirror, listing and clearing a
remote repository are not supported.

## CLI commands

| Command | Description |
| --- | --- |
| `init [--iterations N] [--salt HEX] [--master-key HEX] [--created SECONDS]` | Create a repository. |
| `backup PATH... [--tag TAG] [--host NAME] [--time SECONDS] [--parent ID] [--exclude TEXT] [--dry-run]` | Snapshot files and directories. |
| `snapshots` | List snapshots by time. |
| `ls SNAPSHOT` | List files and sizes in a snapshot. |
| `restore SNAPSHOT --target DIR [--flat]` | Restore a snapshot; `--flat` drops directory prefixes. |
| `check` | Verify chunk decryption, ids, sizes, snapshots, and references. |
| `forget SNAPSHOT [--prune] [--keep-file]` | Remove a snapshot from the list and delete it unless `--keep-file`. |
| `prune` | Delete chunks not referenced by any snapshot. |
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
| `backup(repo, sources, options)` | `{ok, repo, snapshot, summary, errors, message}` |
| `list_snapshots(repo)` | `{ok, snapshots, message}` |
| `load_snapshot(repo, id)` | `{ok, id, snapshot, message}` |
| `restore_snapshot(repo, id, target, options)` | `{ok, restored, errors, message}` |
| `check_repo(repo)` | `{ok, chunks, snapshots, errors, message}` |
| `prune_repo(repo)` | `{ok, repo, removed, kept, message}` |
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
- `index` - plaintext mapping of chunk id to size. Chunk contents are encrypted.
- `snapshots` - plaintext list of snapshot ids. Snapshot documents are
  encrypted.
- `chunk-<sha256>` - encrypted, authenticated chunk data.
- `snapshot-<id>` - encrypted snapshot metadata and file/chunk references.

Snapshot ids are SHA-256 digests of the canonical snapshot fields. Each chunk
and snapshot uses a deterministic nonce derived from its id, which makes test
vectors stable; the master key supplies per-repository confidentiality and
authentication.

## Limitations

- No directory-creation API: local repository directories and nested restore
  targets must already exist. Flat prefix repositories avoid this for storage.
- No binary-safe file reader: backup uses `files.read`, so invalid UTF-8 files
  are rejected.
- The network API exposes request bodies only, with no status, headers, or
  DELETE verb. Remote object lookup treats an empty body as missing, and delete
  uses the `delete/<key>` POST convention.
- Remote listing requires a mirror store; `prune` and `remove_repo` therefore
  need a local or mirrored repository.
- The store is single-process; Redblue has no file-locking API.

Core limitations are recorded in `docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md` as
`RESTIC-001`, `RESTIC-002`, and `RESTIC-003`.

## Test

From `apps/app-restic`:

```sh
rb test
```

The suite covers PBKDF2 determinism, authenticated encryption and tamper
rejection, chunking, init/open, deduplication, encrypted-at-rest storage,
snapshot restore/stats/check/ls, corruption detection, forget/prune, diff/find,
excludes, dry runs, remote mirror transport, URI handling, and the CLI.
