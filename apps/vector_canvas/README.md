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
| `rename <diagram.txt> <id> <label>` | Rename a box and resize it to fit. |
| `remove <diagram.txt> <id>` | Remove a box and every edge touching it. |
| `connect <diagram.txt> <from> <to> [label]` | Add a directed edge. |
| `disconnect <diagram.txt> <edge-id>` | Remove an edge. |
| `list <diagram.txt>` | Show the title, boxes, and edges. |
| `help` | Print the command reference. |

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
ignored. Labels may contain spaces.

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
