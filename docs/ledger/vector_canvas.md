# vector_canvas findings ledger

This file records vector_canvas-specific `[BLOCKED_BY_CORE]` items. The shared
`docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md` remains the cross-app index and is not
edited by the vector_canvas slice.

| ID | Status | Target | Summary |
|---|---|---|---|
| VC-001 | [BLOCKED_BY_CORE] | vector_canvas / stdlib files | No `fsync`, `fdatasync`, or explicit flush API exists. Diagram saves are written to a unique temporary sibling and atomically renamed, so an interrupted command leaves the previous diagram intact, but the rename cannot be forced to stable storage before success; power-loss durability depends on the operating system writeback policy. |
| VC-002 | [BLOCKED_BY_CORE] | vector_canvas / core concurrency | `files.create_exclusive` and `path.lstat` are available and vector_canvas uses them for cooperative lock creation, stale-lock detach, and exclusive restore, but core exposes no advisory `flock`, owner-checked atomic unlock/CAS, or descriptor-relative unlink. Two processes can still race between stale validation and rename/delete if a hostile writer shares the lock directory; vector_canvas detaches via unique tombstone, verifies the detached payload against the live owner, restores with exclusive create, and re-verifies before deletion. |
| VC-003 | [BLOCKED_BY_CORE] | vector_canvas / CLI exit status | Redblue exposes no process-exit or status-code API. The CLI validates commands, paths, ids, coordinates, backups, and recovery state and prints descriptive `Error: ...` diagnostics, but a failed run still exits 0, so automation must inspect stderr or call `run` and check `ok`. |
| VC-004 | [BLOCKED_BY_CORE] | vector_canvas / stdlib files | `path.lstat`, `path.realpath`, `path.readlink`, and `path.same_file` exist and are used to reject symlinks and revalidate parent/path state around reads, writes, and lock operations. Core still exposes no descriptor-relative no-follow open (`openat`/`O_NOFOLLOW`), handle `fstat`/inode identity, or atomic compare-and-swap rename, so an active path or parent-directory swap between validation and `files.read`/`files.create_exclusive`/`files.rename`/`files.delete` can still redirect I/O before post-checks fail closed; a FIFO outside the rejected `/dev`, `/proc`, and `/sys` trees can still block if swapped into the path after the lstat pre-check. |
| VC-005 | [BLOCKED_BY_CORE] | vector_canvas / stdlib files | No directory-creation API is exposed. Diagram, backup, lock, and quarantine paths must have existing parent directories; a missing parent makes the atomic write and lock acquisition fail with a descriptive error instead of creating nested folders. |
| VC-006 | [BLOCKED_BY_CORE] | vector_canvas / stdlib files | `path.lstat` supplies kind/size/is-symlink metadata, so `load_document` rejects oversized files before reading and revalidates size/kind/realpath after reading; labels, node dimensions, coordinates, and rendered canvas cells are also bounded. Core still exposes no streaming or byte-limited read API, so `files.read` materializes the whole file before the post-read cap can reject a file that grew or was swapped after the lstat pre-check. |
| VC-007 | [BLOCKED_BY_CORE] | vector_canvas / stdlib process | No portable process-id or process-liveness API is exposed. `current_pid` reads Linux `/proc/self/stat` and returns `0` when `/proc` is unavailable, while lock staleness probes `/proc/<pid>`; on non-Linux hosts or restricted containers the lock degrades to a best-effort file and logs a warning instead of proving ownership. |
| VC-008 | [BLOCKED_BY_CORE] | vector_canvas / stdlib files | `path.list` returns a fully materialized directory name list with no streaming iterator or pagination. Before listing, `vc_directory_names_bounded` rejects missing/non-directory targets, caller-controlled symlink directories, and directories whose reported `lstat.size` metadata already exceeds `MAX_DIRECTORY_METADATA_BYTES` (ext4/XFS-style filesystems), and snapshot/orphan scans keep only a bounded candidate window in memory before sorting and compacting during iteration. On filesystems that do not report meaningful directory sizes, the core list call can still materialize every entry before the post-list cap runs. |
| VC-009 | [BLOCKED_BY_CORE] | vector_canvas / stdlib files | Core exposes no no-replace/exchange rename (`renameat2(RENAME_NOREPLACE)` or equivalent). Atomic rollback now removes only owned bytes and recreates previous content with `files.create_exclusive` (no overwrite-capable rename), and quarantine copies readable sources into an exclusive destination; remaining detach/quarantine moves target fresh 128-bit sibling names with no pre-created placeholder, but a hostile directory watcher can still race a preclaim between the absence check and `files.rename` because the rename itself is overwrite-capable. |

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

The slice 2 review hardening pass added malformed-UTF-8 sanitizing byte/text
helpers, required validated process-start tokens for live positive-PID locks so
forged locks naming long-lived processes are reclaimable, made live-lock restore
during reclaim use exclusive creation instead of clobbering a fresh lock, bounded
SVG output to `MAX_SVG_BYTES` on both file and stdout paths, and normalized huge
finite coordinates by clamping instead of falling back. Two filesystem races
remain `[BLOCKED_BY_CORE]` under VC-004 and VC-006: without directory-fd /
`openat` / `O_NOFOLLOW` / atomic no-replace rename APIs a path can still be
swapped between validation and `files.read`/`files.rename`, and without a
streaming/read-cap API `files.read` must materialize a file before its byte
limit is rechecked. Lock reclaim can also still suffer the narrow race between
the stale check and moving the lock aside because no compare-and-swap or
no-replace rename primitive exists (VC-002).

The final resumed review pass removed all production test-probe hooks and
rewrote their tests against public path-safety behavior, tightened writer
identity (`vc_proc_is_vector_canvas_writer`) so unrelated Redblue processes and
daemons cannot keep forged locks alive, bounded snapshot/orphan candidate
accumulation before sorting, and enforced BOTH `MAX_LINE_CHARS` (16,384
characters) and `MAX_LINE_BYTES` (16,384 UTF-8 bytes) at valid character
boundaries. Quarantine now copies the source into an O_EXCL-created destination
and removes the verified source instead of renaming over a reservation
placeholder; stale-lock detach and anchored removal use fresh absent tombstones
without pre-created overwrite targets. It also added edge/failure coverage for
every previously untested exported helper and regression tests for unrelated
live-daemon locks and probe-hook absence. Directory enumeration itself still
relies on `path.list` materializing names (VC-008), and low-level rename/cap
races remain the documented core limits above because core exposes no
no-replace rename or descriptor-relative unlink primitive.

The slice 12 hardening pass also required no new core features. It added
edge-case and failure coverage for every remaining exported helper (secure
token generation, display widths, SVG coordinate clamping, parse-line clipping
and collection, virtual-prefix checks, exact text-list membership, fd linking
and identity, exact descriptor pinning, bounded pinned reads, exclusive
reservations, anchored removal, process/document matching, lexical path
normalization, and lock payloads). It fixed two compile-order defects where
public helpers called module functions defined later (`vc_remove_quiet` ->
`vc_remove_anchored_regular` and `vc_proc_cmdline_matches_document` ->
`vc_abs_lexical_path`), guarded non-finite and out-of-range inputs in
`codepoint_display_width` and `vc_svg_coord`, made `vc_clip_parse_line_text`
fail closed on non-text input, and split `is nothing or <stat>.kind` checks in
the descriptor-pin helpers so a vanished file fails cleanly rather than raising
a property-access error.

The slice 13 review hardening pass also required no new core features. It made
secure token generation validate RFC 4122 version-4 UUID structure and fail
closed before any lock payload, reservation, restore, quarantine, or atomic
write mutation; rejected legacy PID-0 forged lock payloads and non-object
owners; validated lock payloads before creating a lock; replaced substring
process/document matching with exact NUL-delimited argv path resolution against
the target process working directory; tightened writer identity to exact
`vector_canvas` directory segments; fixed snapshot nanosecond padding with
left padding; replaced full byte materialization in parser size prechecks with
chunked bounded conversion; rejected fractional or non-finite pinned read
sizes; routed anchored removal through the detach-and-verify path; and stopped
atomic-write failure cleanup from deleting a temporary name won by another
process. New tests use PID-suffixed paths for parallel-run hermeticity. Atomic
no-replace rename and descriptor-relative unlink still depend on core APIs
documented under VC-002 and VC-004.

The final review-hardening pass verified and completed those guarantees. Lock
validation now requires an RFC 4122 version-4 nonce on every accepted owner
(no legacy payload without a nonce is accepted), validates the process start
token unconditionally, and only treats a live PID as the owner when the
executable/runtime and an exact `/apps/vector_canvas` path boundary match the
current process or target document; `/tmp/vector_canvas/` and unrelated
`rb`/`redblue` processes are rejected. Atomic-write failure formatting never
deletes caller-supplied paths, and temporary cleanup is identity-bound to a
pinned descriptor belonging to the file this writer created. Reservation
paths no longer pre-create over-writeable placeholders for later renames:
detach/restore/release use unpredictable still-absent siblings, exclusive
creation with content verification, and pinned inode checks; foreign names
are left untouched. Additional tests cover legacy locks without nonces,
non-v4 tokens, path-boundary writer identity, swapped-inode cleanup refusal,
mismatched pinned descriptors during anchored removal, and PID-suffixed lock
paths. Atomic no-replace rename, descriptor-relative unlink, and no-follow
open remain impossible with the current core surface and are tracked as
`[BLOCKED_BY_CORE]` in the shared ledger (VC-001 through VC-008).


The slice 27 resumed review pass removed the public atomic-write fault
injection hooks from production code, rewrote atomic-write rollback to avoid
overwrite-capable renames (owned bytes are removed via the pinned detach path
and previous content is recreated with exclusive create), removed quarantine's
verified placeholder rename in favor of moving an unreadable source onto a
fresh CSPRNG-named absent sibling, bounded the public `strip_control_chars` /
`escape_xml` helpers by character and UTF-8 byte caps, added a fail-closed
directory preflight before `path.list`, fixed compile-order dependency of the
anchor registry helpers, and added edge/failure tests for every previously
untested exported helper plus the new caps and race refusal paths. Core still
lacks no-replace rename (VC-004/VC-009) and streaming directory enumeration
(VC-008), so the documented residual races and pre-materialization directory
window remain `[BLOCKED_BY_CORE]`.

The slice 28 resumed review pass tightened the directory preflight before
`path.list`: caller-controlled symlinked directories are refused (only
internal pinned `/proc/self/fd` anchors pass), and directories whose reported
`lstat.size` already exceeds `MAX_DIRECTORY_METADATA_BYTES` fail closed before
enumeration, with boundary tests for the metadata budget and symlink refusal.
Filesystems that omit meaningful directory sizes still hit the documented
VC-008 post-list cap.

The slice 2 requeue hardening pass added fresh boundary and failure-path tests
for numeric saturation, UTF-8 chunk boundaries and malformed byte sequences,
display widths, hostile parse/round-trip input, graph topology, bucket-map and
id allocation wrap, command canonicalization, directory/lock/path validation,
and oversized or conflicting atomic writes. It also closed a pinned-parent
descriptor leak in `write_text_atomic` when no temporary sibling can be
allocated. No new core features were required; the existing VC-001 through
VC-009 `[BLOCKED_BY_CORE]` entries still describe the residual OS-level limits.

The slice 33 review pass closed the remaining TOCTOU and public-boundary
gaps. `write_text_atomic` and `vc_write_text_exclusive` now validate bodies
through `vc_text_bounded` before any `to_text` work (rejecting containers,
records, and oversized text), and `vc_text_to_bytes_safe`, `vc_make_lock_payload`
document fields, and `vc_lock_document_path` fail closed on non-text or
oversized input while preserving the `nothing` document regression. All public
normalization sites route through the bounded exception-isolated helper; no
unguarded `path.normalize` call remains. Atomic staging re-verifies the mutable
temp leaf against its pinned inode immediately before rename, and post-rename
identity/content mismatches now recover through pin-aware cleanup that removes
an attacker-swapped installed leaf and restores previous readable bytes.
`vc_restore_no_replace` cleans up only verified owned destination bytes on
every failure after exclusive creation. SVG edge-label coordinates pass through
`vc_svg_coord` with finite-number guards, capability comparisons use the new
constant-time helper, and writer identification requires the exact canonical
app root with the narrow `rb test` shape and case-sensitive app segments. New
slice 33 tests cover each failure path and boundary. Descriptor-relative
no-replace rename (`renameat2`/`RENAME_NOREPLACE`) and no-follow descriptor
opens remain core gaps already tracked as `[BLOCKED_BY_CORE]` (VC-001..VC-009).
