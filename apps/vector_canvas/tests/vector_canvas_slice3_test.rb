// Vector Canvas Slice 3 tests: id hygiene, id/label renames, resizing,
// copying, clearing, graph ordering, lock inspection, CLI aliases, and
// additional parser and recovery edge cases.

test "explicit node ids are sanitized and bounded"
    import VectorCanvas
    set doc to VectorCanvas.new_document("Ids")
    set doc to VectorCanvas.add_node_id(doc, "bad id!", "Box", 0, 0)
    expect doc.nodes[0].id to be "bad_id_"
    set long to ""
    set i to 0
    while i < 90
        set long to long + "a"
        set i to i + 1
    end
    set doc to VectorCanvas.add_node_id(doc, long, "Long", 10, 0)
    expect length(doc.nodes[1].id) to be 64
    set doc to VectorCanvas.add_node_id(doc, "  ", "Generated", 20, 0)
    expect doc.nodes[2].id to be "n1"
end

test "sanitized ids survive a serialize and parse round trip"
    import VectorCanvas
    set doc to VectorCanvas.new_document("Round Trip")
    set doc to VectorCanvas.add_node_id(doc, "a b", "Alpha", 0, 0)
    set doc to VectorCanvas.add_node_id(doc, "c-d", "Beta", 20, 0)
    set doc to VectorCanvas.connect(doc, "a_b", "c-d", "go")
    set text to VectorCanvas.serialize(doc)
    expect contains(text, "node a_b 0 0 Alpha") to be yes
    set parsed to VectorCanvas.parse(text)
    expect parsed.nodes[0].id to be "a_b"
    expect parsed.edges[0].source to be "a_b"
    expect VectorCanvas.serialize(parsed) to be text
end

test "rename_node_id updates every incident edge"
    import VectorCanvas
    set doc to VectorCanvas.new_document("Rename")
    set doc to VectorCanvas.add_node(doc, "A", 0, 0)
    set doc to VectorCanvas.add_node(doc, "B", 20, 0)
    set doc to VectorCanvas.connect(doc, "n1", "n2", "go")
    set result to VectorCanvas.rename_node_id(doc, "n1", "start")
    expect result.ok to be yes
    expect VectorCanvas.find_node(result.doc, "n1") is nothing to be yes
    expect VectorCanvas.find_node(result.doc, "start").label to be "A"
    expect result.doc.edges[0].source to be "start"
    expect result.doc.edges[0].target to be "n2"
    set missing to VectorCanvas.rename_node_id(result.doc, "nope", "x")
    expect missing.ok to be no
    expect contains(missing.error, "Unknown node") to be yes
    set conflict to VectorCanvas.rename_node_id(result.doc, "start", "n2")
    expect conflict.ok to be no
    expect contains(conflict.error, "already exists") to be yes
end

test "rename_node_id rejects an empty target id without changing the document"
    import VectorCanvas
    set doc to VectorCanvas.new_document("Rename")
    set doc to VectorCanvas.add_node_id(doc, "a", "A", 0, 0)
    set result to VectorCanvas.rename_node_id(doc, "a", "")
    expect result.ok to be no
    expect VectorCanvas.find_node(result.doc, "a").label to be "A"
end

test "relabel_edge sanitizes its label and reports unknown edges"
    import VectorCanvas
    set doc to VectorCanvas.new_document("Edges")
    set doc to VectorCanvas.add_node(doc, "A", 0, 0)
    set doc to VectorCanvas.add_node(doc, "B", 20, 0)
    set doc to VectorCanvas.connect(doc, "n1", "n2", "old")
    set result to VectorCanvas.relabel_edge(doc, "e1", "retry\nnow")
    expect result.ok to be yes
    expect result.doc.edges[0].label to be "retry now"
    set missing to VectorCanvas.relabel_edge(result.doc, "e9", "x")
    expect missing.ok to be no
    expect contains(missing.error, "Unknown edge") to be yes
end

test "resize CLI command sets and clamps dimensions"
    import VectorCanvas
    set path to "tests/.vc3_resize.txt"
    VectorCanvas.run(["init", path, "Resize"])
    VectorCanvas.run(["add", path, "Box", "0", "0"])
    set resized to VectorCanvas.run(["resize", path, "n1", "12", "5"])
    expect resized.ok to be yes
    expect contains(resized.output, "12x5") to be yes
    set loaded to VectorCanvas.load_document(path)
    expect loaded.doc.nodes[0].width to be 12
    expect loaded.doc.nodes[0].height to be 5
    set clamped to VectorCanvas.run(["resize", path, "n1", "99999999", "99999999"])
    expect clamped.ok to be yes
    expect contains(clamped.output, "4096x4096") to be yes
    expect VectorCanvas.run(["resize", path, "n1", "wide", "2"]).error to be "resize needs whole-number <width> <height>."
    expect VectorCanvas.run(["resize", path, "nope", "8", "4"]).error to be "Unknown node: nope"
    expect VectorCanvas.run(["resize", path]).error to be "resize needs <file> <id> <width> <height>."
    expect files.exists(path + ".lock") to be no
    files.delete(path)
end

test "clear removes every node and edge but keeps the title"
    import VectorCanvas
    set path to "tests/.vc3_clear.txt"
    VectorCanvas.run(["init", path, "Keep Me"])
    VectorCanvas.run(["add", path, "A", "0", "0"])
    VectorCanvas.run(["add", path, "B", "20", "0"])
    VectorCanvas.run(["connect", path, "n1", "n2", "go"])
    set cleared to VectorCanvas.run(["clear", path])
    expect cleared.ok to be yes
    set loaded to VectorCanvas.load_document(path)
    expect length(loaded.doc.nodes) to be 0
    expect length(loaded.doc.edges) to be 0
    expect loaded.doc.title to be "Keep Me"
    VectorCanvas.run(["clear", path, "Fresh Title"])
    set retitled to VectorCanvas.load_document(path)
    expect retitled.doc.title to be "Fresh Title"
    expect VectorCanvas.run(["clear"]).error to be "clear needs a file path."
    files.delete(path)
end

test "copy atomically duplicates a diagram and refuses unsafe targets"
    import VectorCanvas
    set source to "tests/.vc3_copy_source.txt"
    set destination to "tests/.vc3_copy_dest.txt"
    VectorCanvas.run(["init", source, "Copied"])
    VectorCanvas.run(["add", source, "Start", "0", "0"])
    VectorCanvas.run(["add", source, "End", "20", "0"])
    VectorCanvas.run(["connect", source, "n1", "n2", "go"])
    set copied to VectorCanvas.run(["copy", source, destination])
    expect copied.ok to be yes
    expect files.exists(destination) to be yes
    set loaded to VectorCanvas.load_document(destination)
    expect loaded.doc.title to be "Copied"
    expect length(loaded.doc.nodes) to be 2
    expect loaded.doc.edges[0].label to be "go"
    expect VectorCanvas.run(["copy", "tests/.vc3_missing_source.txt", destination]).ok to be no
    expect VectorCanvas.run(["copy", source, source]).ok to be no
    expect VectorCanvas.run(["copy"]).error to be "copy needs <source> <destination>."
    expect files.exists(destination + ".lock") to be no
    files.delete(source)
    files.delete(destination)
end

test "CLI aliases map onto the canonical commands"
    import VectorCanvas
    set path to "tests/.vc3_aliases.txt"
    expect VectorCanvas.run(["new", path, "Alias Flow"]).ok to be yes
    set added to VectorCanvas.run(["add", path, "One", "0", "0"])
    expect added.ok to be yes
    VectorCanvas.run(["add", path, "Two", "20", "0"])
    set moved to VectorCanvas.run(["mv", path, "n1", "4", "4"])
    expect moved.ok to be yes
    set renamed to VectorCanvas.run(["relabel", path, "n1", "Uno"])
    expect renamed.ok to be yes
    set listed to VectorCanvas.run(["ls", path])
    expect contains(listed.output, "Uno") to be yes
    set shown to VectorCanvas.run(["cat", path])
    expect contains(shown.output, "| Uno |") to be yes
    set checked to VectorCanvas.run(["check", path])
    expect contains(checked.output, "Valid diagram") to be yes
    set ordered to VectorCanvas.run(["order", path])
    expect ordered.ok to be yes
    set removed to VectorCanvas.run(["del", path, "n1"])
    expect removed.ok to be yes
    set after to VectorCanvas.load_document(path)
    expect length(after.doc.nodes) to be 1
    files.delete(path)
end

test "help accepts a command name and falls back for unknown names"
    import VectorCanvas
    set detailed to VectorCanvas.run(["help", "resize"])
    expect detailed.ok to be yes
    expect contains(detailed.output, "resize <diagram.txt>") to be yes
    set unknown to VectorCanvas.run(["help", "no-such-command"])
    expect unknown.ok to be yes
    expect contains(unknown.output, "Usage:") to be yes
end

test "lock_status reports missing, stale, live and corrupt locks"
    import VectorCanvas
    set path to "tests/.vc3_lock_status.lock"
    if files.exists(path) then
        files.delete(path)
    end
    set missing to VectorCanvas.lock_status(path, "/proc")
    expect missing.exists to be no
    expect missing.ok to be yes
    files.write(path, "not json")
    set corrupt to VectorCanvas.lock_status(path, "/proc")
    expect corrupt.exists to be yes
    expect corrupt.stale to be yes
    expect corrupt.owner is nothing to be yes
    files.write(path, json.stringify({pid: 999999, session: "dead", epoch: time.now().seconds, app: "vector_canvas", version: "0.2.0"}))
    set stale to VectorCanvas.lock_status(path, "/proc")
    expect stale.stale to be yes
    set pid to VectorCanvas.current_pid()
    set acquired to VectorCanvas.acquire_lock(path, pid, "live", "/proc")
    expect acquired.ok to be yes
    set live to VectorCanvas.lock_status(path, "/proc")
    expect live.exists to be yes
    expect live.owner.pid to be pid
    expect live.stale to be no
    VectorCanvas.release_lock(path, pid)
    set after to VectorCanvas.lock_status(path, "/proc")
    expect after.exists to be no
end

test "lock-status CLI reports the cooperative lock state"
    import VectorCanvas
    set path to "tests/.vc3_cli_lock.txt"
    VectorCanvas.run(["init", path, "Lock Status"])
    set none to VectorCanvas.run(["lock-status", path])
    expect none.ok to be yes
    expect contains(none.output, "No lock") to be yes
    set pid to VectorCanvas.current_pid()
    set acquired to VectorCanvas.acquire_lock(path + ".lock", pid, "cli", "/proc")
    expect acquired.ok to be yes
    set live to VectorCanvas.run(["lock-status", path])
    expect live.ok to be yes
    expect contains(live.output, "pid") to be yes
    expect contains(live.output, "live") to be yes
    VectorCanvas.release_lock(path + ".lock", pid)
    expect VectorCanvas.run(["lock-status"]).error to be "lock-status needs a file path."
    files.delete(path)
end

test "topological_order orders a DAG and detects cycles"
    import VectorCanvas
    set doc to VectorCanvas.new_document("Order")
    set doc to VectorCanvas.add_node_id(doc, "a", "A", 0, 0)
    set doc to VectorCanvas.add_node_id(doc, "b", "B", 20, 0)
    set doc to VectorCanvas.add_node_id(doc, "c", "C", 40, 0)
    set doc to VectorCanvas.connect(doc, "a", "b", "")
    set doc to VectorCanvas.connect(doc, "b", "c", "")
    set order to VectorCanvas.topological_order(doc)
    expect order.ok to be yes
    expect order.order to be ["a", "b", "c"]
    set cyclic to VectorCanvas.connect(doc, "c", "a", "")
    set cycle to VectorCanvas.topological_order(cyclic)
    expect cycle.ok to be no
    expect (length(cycle.cycle) > 0) to be yes
    set self_loop to VectorCanvas.connect(doc, "a", "a", "")
    expect VectorCanvas.topological_order(self_loop).ok to be no
    set empty to VectorCanvas.new_document("Empty")
    set empty_order to VectorCanvas.topological_order(empty)
    expect empty_order.ok to be yes
    expect empty_order.order to be []
end

test "topo CLI prints an order and rejects cycles"
    import VectorCanvas
    set path to "tests/.vc3_topo.txt"
    files.write(path, "title T\nnode a 0 0 A\nnode b 20 0 B\nedge a b go\n")
    set ordered to VectorCanvas.run(["topo", path])
    expect ordered.ok to be yes
    expect contains(ordered.output, "a -> b") to be yes
    files.write(path, "title T\nnode a 0 0 A\nedge a a loop\n")
    set cyclic to VectorCanvas.run(["topo", path])
    expect cyclic.ok to be no
    expect contains(cyclic.error, "cycle") to be yes
    expect VectorCanvas.run(["topo"]).error to be "topo needs a file path."
    files.delete(path)
end

test "validate reports invalid ids duplicate edges and empty endpoints"
    import VectorCanvas
    set doc to {
        title: "Issues",
        nodes: [{id: "bad id", label: "B", x: 0, y: 0, width: 7, height: 3}],
        edges: [
            {id: "e1", source: "bad id", target: "", label: ""},
            {id: "e1", source: "bad id", target: "", label: ""}
        ],
        next_node: 1,
        next_edge: 3
    }
    set issues to VectorCanvas.validate_document(doc)
    set joined to text.join(issues, " | ")
    expect contains(joined, "invalid id") to be yes
    expect contains(joined, "duplicate edge id") to be yes
    expect contains(joined, "empty endpoint") to be yes
end

test "parse accepts CRLF input and a BOM"
    import VectorCanvas
    set text to bytes.text([239, 187, 191]) + "title CRLF\r\nnode a 0 0 A\r\nnode b 20 0 B\r\nedge a b go\r\n"
    set doc to VectorCanvas.parse(text)
    expect doc.title to be "CRLF"
    expect length(doc.nodes) to be 2
    expect doc.nodes[1].label to be "B"
    expect doc.edges[0].label to be "go"
end

test "the last size directive wins and may precede its node"
    import VectorCanvas
    set doc to VectorCanvas.parse("title Size\nsize a 12 5\nnode a 0 0 A\nsize a 20 6\n")
    expect doc.nodes[0].width to be 20
    expect doc.nodes[0].height to be 6
end

test "invalid coordinates are clamped and reported as warnings"
    import VectorCanvas
    set report to VectorCanvas.parse_report("title T\nnode a nope -5 A\n")
    expect length(report.doc.nodes) to be 1
    expect report.doc.nodes[0].x to be 0
    expect report.doc.nodes[0].y to be -5
    expect (length(report.warnings) >= 1) to be yes
    expect contains(text.join(report.warnings, " | "), "invalid x coordinate") to be yes
end

test "run rejects non-list arguments and handles uppercase commands"
    import VectorCanvas
    expect VectorCanvas.run(nothing).error to be "No command given."
    expect VectorCanvas.run("render").error to be "No command given."
    expect VectorCanvas.run(["VERSION"]).output to be "vector_canvas 0.2.0"
    expect VectorCanvas.run(["--", "--version"]).output to be "vector_canvas 0.2.0"
end

test "new mutating commands release their lock after failures"
    import VectorCanvas
    set path to "tests/.vc3_lock_cleanup.txt"
    VectorCanvas.run(["init", path, "Locks"])
    VectorCanvas.run(["add", path, "A", "0", "0"])
    set bad_rename to VectorCanvas.run(["rename-id", path, "nope", "x"])
    expect bad_rename.ok to be no
    expect files.exists(path + ".lock") to be no
    set bad_label to VectorCanvas.run(["label-edge", path, "e9", "x"])
    expect bad_label.ok to be no
    expect files.exists(path + ".lock") to be no
    set bad_copy to VectorCanvas.run(["copy", "tests/.vc3_no_source.txt", path])
    expect bad_copy.ok to be no
    expect files.exists(path + ".lock") to be no
    files.delete(path)
end

test "stats reports an empty canvas deterministically"
    import VectorCanvas
    set stats to VectorCanvas.stats_document(VectorCanvas.new_document("Empty"))
    expect contains(stats, "nodes: 0") to be yes
    expect contains(stats, "edges: 0") to be yes
    expect contains(stats, "canvas: 1x1") to be yes
end

test "sanitized id collisions are rejected without overwriting nodes"
    import VectorCanvas
    set doc to VectorCanvas.new_document("Collisions")
    set doc to VectorCanvas.add_node_id(doc, "a!b", "First", 0, 0)
    expect doc.nodes[0].id to be "a_b"
    set doc to VectorCanvas.add_node_id(doc, "a?b", "Second", 10, 0)
    expect length(doc.nodes) to be 1
    expect doc.nodes[0].label to be "First"
    set prefix to ""
    set i to 0
    while i < 70
        set prefix to prefix + "p"
        set i to i + 1
    end
    set long_doc to VectorCanvas.new_document("Long")
    set long_doc to VectorCanvas.add_node_id(long_doc, prefix + "one", "Long One", 0, 0)
    set long_doc to VectorCanvas.add_node_id(long_doc, prefix + "two", "Long Two", 10, 0)
    expect length(long_doc.nodes) to be 1
    expect long_doc.nodes[0].label to be "Long One"
    set replaced to VectorCanvas.add_node_id(doc, "a_b", "Replaced", 2, 2)
    expect length(replaced.nodes) to be 1
    expect replaced.nodes[0].label to be "Replaced"
end
