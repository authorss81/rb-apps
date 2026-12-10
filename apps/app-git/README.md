# app-git

A small, content-addressable Git-style object store written in pure Redblue. It
stores blobs, trees, and commits, keeps named refs and a HEAD, walks first-parent
history, compares a work tree with HEAD, and checks commits out into an existing
directory.

The implementation uses SHA-256 content ids and an append-only JSON-lines object
database. It is intentionally not byte-compatible with standard Git because
Redblue does not expose SHA-1 or zlib compression.

## Features

- Deterministic SHA-256 ids for blobs, trees, and commits.
- Deduplicated append-only object storage with content verification on read.
- Canonical, name-sorted trees with nested path support.
- Commits with a tree, zero or more parents, author/committer identity, message,
  and timestamp.
- Named refs under `refs/heads/*`, detached HEAD support, branch creation, and
  first-parent history.
- Work-tree commits that build a tree from the filesystem and update HEAD.
- `status` reporting modified, missing, and untracked paths.
- Checkout of a commit or tree into an existing directory.
- A line-oriented CLI for scripting and manual inspection.

## Layout

- `src/app-git.rb` - object store, trees, commits, refs, HEAD, checkout, status,
  history, and CLI.
- `modules/AppGit.rb` and `src/modules/AppGit.rb` - import links so
  `import AppGit` resolves from the project root and from `src/`.
- `tests/app-git_test.rb` - deterministic unit and integration tests.
- `tests/fixtures/` - work-tree, checkout, and repository fixtures.
- `redblue.manifest` / `rb.toml` - project metadata.

## Run

From `apps/app-git`:

```sh
rb run src/app-git.rb init .
rb run src/app-git.rb hash-object -w README.md
rb run src/app-git.rb cat-file -p <blob-id>
rb run src/app-git.rb write-tree --entry 100644 README.md <blob-id>
rb run src/app-git.rb ls-tree -r <tree-id>
rb run src/app-git.rb commit -m "Initial commit" --author "Ada <ada@example.test>"
rb run src/app-git.rb log
rb run src/app-git.rb status
rb run src/app-git.rb checkout <commit-id> --target /tmp/checkout
```

Use `--repo DIR` or `-C DIR` before the command to choose the repository root.
When the root is an existing directory, metadata is stored inside it as
`.app-git-objects`, `.app-git-refs`, `.app-git-head`, and `.app-git-index`. When
the root does not exist yet, the same names are used as a path prefix.

The repository root and any checkout target must already exist because Redblue
has no directory-creation API.

## CLI commands

| Command | Description |
| --- | --- |
| `init [DIR]` | Create the repository metadata files. |
| `hash-object [-w] [--text TEXT] FILE` | Hash a file or literal text as a blob, optionally storing it. |
| `cat-file [-t\|-s\|-p] ID` | Show an object's type, size, or formatted content. |
| `write-tree [--entry MODE NAME ID]...` | Build and store a tree from entries. |
| `ls-tree [-r] ID` | List a tree, recursively with `-r`. |
| `commit-tree TREE [-p PARENT]... -m MESSAGE [--author WHO] [--time SECONDS]` | Create a commit without moving HEAD. |
| `commit -m MESSAGE [--author WHO] [--time SECONDS] [--tree ID]` | Commit the work tree and move HEAD. |
| `log [ID]` | Show first-parent history from HEAD or `ID`. |
| `checkout ID [--target DIR]` | Write a commit or tree into an existing directory. |
| `status` | Compare HEAD with the work tree. |
| `stats` | Show object database counts. |
| `fsck` | Verify object database and metadata integrity. |
| `unlock` | Remove a stale repository lock file. |
| `refs` | List refs and HEAD. |
| `branch [NAME]` | List branches or create one at HEAD. |
| `rev-parse NAME` | Resolve a ref, branch, HEAD, or object id. |
| `help` | Show usage. |

## Module API

```redblue
import AppGit

set opened to AppGit.init("repo")
if opened.ok is no then
    console.error(opened.message)
else
    set repo to opened.repo

    set blob to AppGit.write_blob(repo, "hello\n")
    set tree to AppGit.write_tree_from_files(repo, [
        {path: "hello.txt", content: "hello\n"}
    ])
    set commit to AppGit.write_commit(repo, tree.id, [], "Ada <ada@example.test>", "first", 1000)
    AppGit.update_head(repo, commit.id)

    set status to AppGit.status(repo)
    set history to AppGit.history(repo, nothing)
    set checked_out to AppGit.checkout(repo, commit.id, "checkout")
end
```

Important functions:

| Function | Result |
| --- | --- |
| `init(root)` | `{ok, repo, created, message}` |
| `open_repo(root)` | `{ok, repo, message}` |
| `remove_repo(root)` | Deletes repository metadata files. |
| `write_blob(repo, content)` | `{ok, id, size, created, message}` |
| `read_blob(repo, id)` | `{ok, id, content, message}` |
| `write_tree(repo, entries)` | `{ok, id, entries, created, message}` |
| `read_tree(repo, id)` | `{ok, id, entries, message}` |
| `write_tree_from_files(repo, files)` | `{ok, id, entries, blobs, message}` |
| `write_tree_from_paths(repo, entries)` | `{ok, id, entries, message}` |
| `flatten_tree(repo, id)` | `{ok, id, entries, message}` |
| `write_commit(repo, tree, parents, author, message, timestamp)` | `{ok, id, commit, created, message}` |
| `read_commit(repo, id)` | `{ok, id, commit, message}` |
| `commit(repo, message, author, timestamp)` | Commits the work tree and updates HEAD. |
| `checkout(repo, id, target)` | `{ok, id, target, files, paths, entries, message}` |
| `history(repo, start)` | `{ok, commits, message}` |
| `status(repo)` | `{ok, head, changed, missing, untracked, clean, message}` |
| `ref_get`, `ref_set`, `ref_delete`, `list_refs` | Read and mutate named refs. |
| `resolve_ref`, `head_ref`, `head_commit`, `set_head`, `update_head` | Resolve and move HEAD. |
| `read_index`, `write_index` | Read or replace the index file. |
| `run_command(root, arguments)` | Run a CLI command and return `{ok, output, message, changed}`. |

`repo` values are records containing `root`, `work_tree`, `base`,
`objects_path`, `refs_path`, `head_path`, and `index_path`.

## Object model

Objects are serialized as canonical text, hashed with SHA-256, and stored as one
JSON line per object:

```text
<sha256-id> <json-object>
```

- A blob is `{type: "blob", content: TEXT}`.
- A tree is `{type: "tree", entries: [{mode, name, id}, ...]}`.
- A commit is `{type: "commit", tree, parents, author, committer, message}`.

Tree entries are sorted by name. Reading an object recomputes its id and rejects
the object if the stored id does not match its content.

## Limitations

- Standard Git interoperability is not possible without SHA-1 and zlib support.
- Directory creation is not available; `init` and `checkout` require their target
  directories to exist.
- The store is intended for a single process. Redblue has no file-locking API.

These core limitations are recorded in
`docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md` as `GIT-001` and `GIT-002`.
