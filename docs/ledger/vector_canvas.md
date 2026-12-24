# vector_canvas findings ledger

This file records vector_canvas-specific `[BLOCKED_BY_CORE]` items. The shared
`docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md` remains the cross-app index and is not
edited by the vector_canvas slice.

| ID | Status | Target | Summary |
|---|---|---|---|
| VC-001 | [BLOCKED_BY_CORE] | vector_canvas / stdlib files | No `fsync`, `fdatasync`, or explicit flush API exists. Diagram saves are written to a unique temporary sibling and atomically renamed, so an interrupted command leaves the previous diagram intact, but the rename cannot be forced to stable storage before success; power-loss durability depends on the operating system writeback policy. |
| VC-002 | [BLOCKED_BY_CORE] | vector_canvas / core concurrency | No file-locking, atomic exclusive-create, thread, async, timer, select, or poll API exists. vector_canvas uses a cooperative `<diagram>.lock` file and reclaims locks whose owner PID is no longer alive (or whose unknown-owner epoch is older than the stale timeout), but two processes can still race between the stale check and the atomic rename. |
| VC-003 | [BLOCKED_BY_CORE] | vector_canvas / CLI exit status | Redblue exposes no process-exit or status-code API. The CLI validates commands, paths, ids, coordinates, backups, and recovery state and prints descriptive `Error: ...` diagnostics, but a failed run still exits 0, so automation must inspect stderr or call `run` and check `ok`. |
| VC-004 | [BLOCKED_BY_CORE] | vector_canvas / stdlib files | No `stat`, `lstat`, `readlink`, `realpath`, inode, or hardlink-identity API is exposed. Paths inside `/dev`, `/proc`, and `/sys` are rejected and directories are detected with `path.list`, but an arbitrary FIFO outside those trees is indistinguishable from a regular file and `files.read` blocks until a writer appears; a symlink or hardlink that names the same file as a lock or backup also remains undetectable. |
| VC-005 | [BLOCKED_BY_CORE] | vector_canvas / stdlib files | No directory-creation API is exposed. Diagram, backup, lock, and quarantine paths must have existing parent directories; a missing parent makes the atomic write and lock acquisition fail with a descriptive error instead of creating nested folders. |
| VC-006 | [BLOCKED_BY_CORE] | vector_canvas / stdlib files | No `stat`, file-size, or streaming-read API exists, so `load_document` must read the whole file before it can classify or validate the content. Labels, node dimensions, coordinates, and rendered canvas cells are bounded after reading, but an extremely large regular file is still allocated before those bounds apply. |
| VC-007 | [BLOCKED_BY_CORE] | vector_canvas / stdlib process | No portable process-id or process-liveness API is exposed. `current_pid` reads Linux `/proc/self/stat` and returns `0` when `/proc` is unavailable, while lock staleness probes `/proc/<pid>`; on non-Linux hosts or restricted containers the lock degrades to a best-effort file and logs a warning instead of proving ownership. |

Slice 2 hardening did not require new core features: atomic temporary-file
writes, `.bak` backups, corrupt-file quarantine and restore, a two-pass parser
that allows forward edge references, UTF-8 BOM tolerance, structural validation,
statistics, duplication, retitling, strict end-of-options and version flags,
cooperative PID-aware locks with stale-owner reclamation, bounded labels and
node sizes, coordinate clamping, and an oversized-canvas guard all use existing
Redblue text, record, regex, time, JSON, and file APIs.

Slice 3 hardening also required no new core features. It added id sanitization
for explicit and renamed nodes, edge relabeling, atomic whole-document copy,
document clearing, a deterministic topological-order/cycle detector,
`lock-status` inspection, CRLF/BOM and duplicate-size parser coverage,
unreadable-regular-file recovery through the existing quarantine/backup path,
stricter validation (invalid ids, duplicate edge ids, empty endpoints), command
help, filename-independent command aliases, and guaranteed lock release after
unexpected failures. All of it builds on the same existing stdlib surface.

The slice 2 persistence follow-up also required no new core features. It added
bounded timestamped snapshots (`snapshot <diagram> [keep]`) with oldest-first
pruning, orphan temporary-file reclamation (`gc <diagram>`) that consults the
recorded owner PID before deleting a writer sibling, and corrupt-backup
quarantine during recovery so a bad `.bak` cannot poison later recoveries.
Snapshots use the same unique temporary sibling and atomic rename path as
diagram saves, and the maintenance commands participate in the cooperative
lock so they cannot race a mutating command on the same diagram.

The slice 4 hardening pass also required no new core features. It added a
deterministic document fingerprint (`fingerprint`, `digest`, `checksum`) built
from two bounded polynomial accumulators over the serialized UTF-8 document, a
read-only structural diff (`diff`, `compare`) that compares node ids, labels,
positions, sizes and the multiset of labelled edges, snapshot discovery
(`snapshots`, `history`) that lists only the versioned copies belonging to a
diagram, and snapshot rollback (`restore-snapshot`, `rollback`) with exact path,
basename, index, `latest` and `oldest` selectors. Rollback uses the existing
atomic save-with-backup path so the current diagram is preserved in `.bak`
before any restoration, and it participates in the same cooperative lock as
other mutating commands.

The final slice 2 review pass also required no new core features. It tightened
lock staleness so a recorded live owner keeps its lock regardless of wall-clock
age (the epoch timeout now applies only to unknown owners), made display
slicing ignore zero-width marks outside non-empty ranges, guarded the cell text
helper against malformed cell lists, and refused quarantine renames through
symlinked ancestors.

The slice 5 hardening pass also required no new core features. It bounds
generated id allocation so huge numeric ids from a hostile file cannot stall on
floating-point precision, rejects duplicate node definitions while warning,
strips XML-invalid `U+FFFE`/`U+FFFF` code points, handles wide and combining
characters when centering box labels, normalizes every line-break character in
`split_ws`, caps diagram growth at the documented node/edge limits, and
reorders helper definitions so externally invoked public functions never
reference a function compiled later in the module. Remaining durability and
metadata limits (no fsync, exclusive create, stat/inode, chmod, or exit status)
are the existing VC-001 through VC-007 entries above.
