# vector_canvas

A small ASCII/Box diagram editor and SVG flowchart exporter written in pure
Redblue. Diagrams are plain text files, so they are easy to diff, edit, and keep
in version control.

## Features

- Create, move, rename, resize, and remove labelled boxes on a character grid.
- Connect boxes with directed arrows, including labelled edges and self loops.
- Render a deterministic ASCII/Box diagram.
- Export the same diagram as a standalone SVG flowchart.
- Load and save a simple line-oriented diagram format.
- Validate, summarize, duplicate, re-id, relabel, retitle, copy, back up, and
  restore diagrams.
- Detect cycles and print a deterministic topological order for DAG flows.
- Write atomically through unique temporary siblings, keep `.bak` copies, and
  quarantine corrupt files before recovering them.
- Use a cooperative per-file lock with stale-owner reclamation so concurrent
  commands do not silently overwrite each other, and inspect it with
  `lock-status`.
- Bound labels, node sizes, coordinates, and rendered canvas size to keep
  hostile or accidental input from exhausting memory.

## Usage

Run from this directory:

```sh
rb run src/main.rb <command> [arguments]
```

| Command | Description |
| --- | --- |
| `render <diagram.txt>` | Print the ASCII/Box rendering. |
| `svg <diagram.txt> [out.svg]` | Write SVG to a file, or print it when no path is given. |
| `init <diagram.txt> [title]` | Create a new diagram file. |
| `add <diagram.txt> <label> <x> <y>` | Add a box and print its generated id. |
| `move <diagram.txt> <id> <x> <y>` | Move a box to a new grid position. |
| `resize <diagram.txt> <id> <width> <height>` | Resize a box, clamped to safe limits. |
| `rename <diagram.txt> <id> <label>` | Rename a box and resize it to fit. |
| `rename-id <diagram.txt> <old id> <new id>` | Change a box id and update its edges. |
| `remove <diagram.txt> <id>` | Remove a box and every edge touching it. |
| `connect <diagram.txt> <from> <to> [label]` | Add a directed edge. |
| `disconnect <diagram.txt> <edge-id>` | Remove an edge. |
| `label-edge <diagram.txt> <edge-id> <label>` | Replace an edge label. |
| `clear <diagram.txt> [title]` | Remove every box and edge. |
| `copy <source> <destination>` | Atomically copy a diagram. |
| `list <diagram.txt>` | Show the title, boxes, and edges. |
| `title <diagram.txt> <new title>` | Replace the diagram title. |
| `duplicate <diagram.txt> <id> <x> <y> [label]` | Clone a box at a new position. |
| `validate <diagram.txt>` | Report structural problems without writing. |
| `stats <diagram.txt>` | Show node, edge, self-loop, and canvas counts. |
| `topo <diagram.txt>` | Print a topological order or report a cycle. |
| `backup <diagram.txt>` | Copy the diagram to `<diagram.txt>.bak`. |
| `restore <diagram.txt>` | Restore the diagram from its `.bak` copy. |
| `recover <diagram.txt>` | Quarantine a corrupt diagram and restore or recreate it. |
| `lock-status <diagram.txt>` | Report the cooperative lock owner and staleness. |
| `snapshot <diagram.txt> [keep]` | Write a timestamped `<diagram.txt>.bak.<time>` snapshot and prune older ones (default keep 5). |
| `snapshots <diagram.txt>` | List the saved snapshots for a diagram, oldest first. |
| `restore-snapshot <diagram.txt> <latest|oldest|index|name>` | Restore a snapshot and back up the current file first. |
| `diff <left.txt> <right.txt>` | Report title, node, edge, position and size differences. |
| `fingerprint <diagram.txt>` | Print a deterministic digest for integrity checks and change detection. |
| `gc <diagram.txt>` | Remove temporary writer files whose owning process is gone. |
| `version` | Print the application version. |
| `help [command]` | Print the command reference, optionally for one command. |

Aliases: `new`=`init`, `mv`=`move`, `rm`/`del`=`remove`, `ls`=`list`,
`cat`/`show`=`render`, `check`=`validate`, `export`=`svg`,
`relabel`=`rename`, `order`/`toposort`=`topo`, `savepoint`=`snapshot`,
`cleanup`/`prune-temp`=`gc`, `history`/`snapshot-list`=`snapshots`,
`rollback`/`restore-version`=`restore-snapshot`, `compare`=`diff`, and
`digest`/`checksum`=`fingerprint`.

A leading `--` ends option parsing, so a command name can be stated literally.
`--version`/`-V` print the version and `--help`/`-h` print the reference.

## Diagram format

```text
title Release Flow
node start 0 0 Start
node check 25 0 Check
node done 25 8 Done
edge start check yes
edge check done no
```

`node` lines are `<id> <x> <y> <label>`. `edge` lines are
`<from-id> <to-id> [label]`. Blank lines and lines beginning with `#` are
ignored. Labels may contain spaces. A UTF-8 byte order mark is tolerated, and
edge lines may appear before the node lines they reference.

## Reliability

- Saves are written to a unique temporary sibling and atomically renamed, so a
  failed write leaves the previous diagram intact and no `*.tmp.*` files behind.
- Mutating commands take a cooperative `<diagram.txt>.lock` file. Locks owned by
  dead processes or unknown owners older than five minutes are reclaimed.
- Corrupt diagrams (files with content but no valid `title`, `node`, or `edge`
  line) are quarantined to `<diagram.txt>.corrupt.<seconds>-<nanos>`. If a
  `.bak` copy is valid it is restored; otherwise a corrupt `.bak` is also
  quarantined and a fresh empty diagram is written so the command can continue.
  Unreadable regular files are recovered the same way, while directories and
  special devices are refused.
- `snapshot` keeps bounded, timestamped history next to a diagram without
  touching the single `.bak` used by `backup`/`restore`, and it prunes the
  oldest snapshots down to the requested keep count.
- `gc` reclaims `*.tmp.*` writer files left behind when a process dies mid-save,
  using the recorded owner pid to avoid deleting a live writer's temporary
  file.
- `snapshots` lists only the versioned copies that belong to a diagram, and
  `restore-snapshot` accepts `latest`, `oldest`, an index, a basename, or an
  exact path. Restoring first copies the current diagram to `.bak`.
- `fingerprint` hashes the canonical serialized document (two independent
  polynomial accumulators over its UTF-8 bytes), so equal diagrams always get
  equal digests and formatting-only differences do not create false changes.
- `diff` compares node ids, labels, positions and sizes plus the multiset of
  labelled edges, so it stays deterministic even when edge ids are regenerated.
- Explicit node ids are trimmed, control-stripped, bounded, and restricted to
  `[A-Za-z0-9_-]` before they are stored, so every id can round-trip through
  the text format. Renaming an id rewrites all incident edges.
- Duplicate node ids in a diagram file keep the first definition and emit a
  warning. Generated id counters are clamped into the exact integer range, so
  a huge numeric id in a hostile file cannot stall id allocation.
- Wide and combining characters are measured as display cells when centering
  labels, and XML-invalid `U+FFFE`/`U+FFFF` code points are stripped before SVG
  export.
- `load_document` and `save_document` reject directories and known special
  device trees instead of reading or writing them.
- `lock-status` reports whether a lock is absent, corrupt, stale, or live with
  its owner pid and session. A failed mutating command always releases its
  cooperative lock, including unexpected runtime failures.

## Example

```sh
rb run src/main.rb init flow.txt "Release Flow"
rb run src/main.rb add flow.txt Start 0 0
rb run src/main.rb add flow.txt Check 25 0
rb run src/main.rb add flow.txt Done 25 8
rb run src/main.rb connect flow.txt n1 n2 yes
rb run src/main.rb connect flow.txt n2 n3 no
rb run src/main.rb render flow.txt
rb run src/main.rb svg flow.txt flow.svg
```

The ASCII rendering looks like this:

```text
+-------+                +-------+
| Start |--------------->| Check |
+-------+                +-------+
                             |
                             v
                         +------+
                         | Done |
                         +------+
```

## Tests

Run from this directory:

```sh
rb test
```
