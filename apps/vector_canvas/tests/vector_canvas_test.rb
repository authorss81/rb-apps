// Vector Canvas tests: document editing, hit testing, ASCII rendering,
// SVG export, the text format, and the file-backed CLI.

test "new document starts empty with default counters"
    import VectorCanvas
    set doc to VectorCanvas.new_document("Flow")
    expect doc.title to be "Flow"
    expect doc.nodes to be []
    expect doc.edges to be []
    expect doc.next_node to be 1
    expect doc.next_edge to be 1
    set untitled to VectorCanvas.new_document("   ")
    expect untitled.title to be "Untitled"
end

test "add node assigns ids and sizes boxes to their labels"
    import VectorCanvas
    set doc to VectorCanvas.new_document("Flow")
    set doc to VectorCanvas.add_node(doc, "Start", 0, 0)
    expect length(doc.nodes) to be 1
    expect doc.nodes[0].id to be "n1"
    expect doc.nodes[0].label to be "Start"
    expect doc.nodes[0].x to be 0
    expect doc.nodes[0].y to be 0
    expect doc.nodes[0].width to be 9
    expect doc.nodes[0].height to be 3
    expect doc.next_node to be 2
    set doc to VectorCanvas.add_node(doc, "A", "12", "4")
    expect doc.nodes[1].id to be "n2"
    expect doc.nodes[1].x to be 12
    expect doc.nodes[1].y to be 4
    expect doc.nodes[1].width to be 7
end

test "add node sanitizes multiline and tab labels"
    import VectorCanvas
    set doc to VectorCanvas.new_document("Flow")
    set doc to VectorCanvas.add_node(doc, " A\nB\tC ", 0, 0)
    expect doc.nodes[0].label to be "A B C"
    expect doc.nodes[0].width to be 9
end

test "explicit ids can be added and replaced without collisions"
    import VectorCanvas
    set doc to VectorCanvas.new_document("Flow")
    set doc to VectorCanvas.add_node_id(doc, "n1", "First", 0, 0)
    expect doc.nodes[0].id to be "n1"
    expect doc.next_node to be 2
    set doc to VectorCanvas.add_node(doc, "Second", 10, 0)
    expect doc.nodes[1].id to be "n2"
    set doc to VectorCanvas.add_node_id(doc, "n1", "Renamed", 1, 1)
    expect length(doc.nodes) to be 2
    expect doc.nodes[0].label to be "Renamed"
    expect doc.nodes[0].x to be 1
    set doc to VectorCanvas.add_node_id(doc, "start", "S", 0, 0)
    set doc to VectorCanvas.add_node(doc, "T", 0, 10)
    expect doc.nodes[length(doc.nodes) - 1].id to be "n3"
end

test "find node and find edge report misses as nothing"
    import VectorCanvas
    set doc to VectorCanvas.new_document("Flow")
    set doc to VectorCanvas.add_node(doc, "A", 0, 0)
    set doc to VectorCanvas.add_node(doc, "B", 20, 0)
    set doc to VectorCanvas.connect(doc, "n1", "n2", "go")
    expect VectorCanvas.find_node(doc, "n1").label to be "A"
    expect VectorCanvas.find_node(doc, "nope") is nothing to be yes
    expect VectorCanvas.find_edge(doc, "e1").source to be "n1"
    expect VectorCanvas.find_edge(doc, "nope") is nothing to be yes
    expect VectorCanvas.node_index(doc, "n2") to be 1
    expect VectorCanvas.node_index(doc, "nope") to be -1
    expect VectorCanvas.edge_index(doc, "e1") to be 0
    expect VectorCanvas.edge_index(doc, "nope") to be -1
end

test "node_at hit tests the grid and prefers the topmost node"
    import VectorCanvas
    set doc to VectorCanvas.new_document("Flow")
    set doc to VectorCanvas.add_node(doc, "A", 0, 0)
    set doc to VectorCanvas.add_node(doc, "B", 15, 0)
    expect VectorCanvas.node_at(doc, 0, 0).id to be "n1"
    expect VectorCanvas.node_at(doc, 6, 2).id to be "n1"
    expect VectorCanvas.node_at(doc, 7, 0) is nothing to be yes
    expect VectorCanvas.node_at(doc, 15, 1).id to be "n2"
    expect VectorCanvas.node_at(doc, 0, 3) is nothing to be yes
    set overlap to VectorCanvas.add_node(doc, "C", 0, 0)
    expect VectorCanvas.node_at(overlap, 1, 1).id to be "n3"
end

test "node center rounds down on the grid"
    import VectorCanvas
    set doc to VectorCanvas.new_document("Flow")
    set doc to VectorCanvas.add_node(doc, "A", 2, 4)
    set center to VectorCanvas.node_center(doc.nodes[0])
    expect center.x to be 5
    expect center.y to be 5
end

test "move and move by reposition nodes"
    import VectorCanvas
    set doc to VectorCanvas.new_document("Flow")
    set doc to VectorCanvas.add_node(doc, "A", 0, 0)
    set doc to VectorCanvas.move_node(doc, "n1", 4, 6)
    expect doc.nodes[0].x to be 4
    expect doc.nodes[0].y to be 6
    set doc to VectorCanvas.move_node_by(doc, "n1", 2, -1)
    expect doc.nodes[0].x to be 6
    expect doc.nodes[0].y to be 5
    set unchanged to VectorCanvas.move_node(doc, "missing", 1, 1)
    expect unchanged.nodes[0].x to be 6
end

test "rename resizes the box and resize clamps to the minimum"
    import VectorCanvas
    set doc to VectorCanvas.new_document("Flow")
    set doc to VectorCanvas.add_node(doc, "A", 0, 0)
    set doc to VectorCanvas.rename_node(doc, "n1", "Hello")
    expect doc.nodes[0].label to be "Hello"
    expect doc.nodes[0].width to be 9
    set doc to VectorCanvas.resize_node(doc, "n1", 4, 1)
    expect doc.nodes[0].width to be 7
    expect doc.nodes[0].height to be 3
    set doc to VectorCanvas.resize_node(doc, "n1", 20, 5)
    expect doc.nodes[0].width to be 20
    expect doc.nodes[0].height to be 5
end

test "connect creates directed edges and disconnect removes them"
    import VectorCanvas
    set doc to VectorCanvas.new_document("Flow")
    set doc to VectorCanvas.add_node(doc, "A", 0, 0)
    set doc to VectorCanvas.add_node(doc, "B", 20, 0)
    set doc to VectorCanvas.connect(doc, "n1", "n2", "yes")
    expect length(doc.edges) to be 1
    expect doc.edges[0].id to be "e1"
    expect doc.edges[0].source to be "n1"
    expect doc.edges[0].target to be "n2"
    expect doc.edges[0].label to be "yes"
    expect doc.next_edge to be 2
    set doc to VectorCanvas.connect(doc, "n2", "n1", "")
    expect doc.edges[1].id to be "e2"
    set doc to VectorCanvas.disconnect(doc, "e1")
    expect length(doc.edges) to be 1
    expect doc.edges[0].id to be "e2"
    expect VectorCanvas.find_edge(doc, "e1") is nothing to be yes
end

test "connect ignores unknown nodes"
    import VectorCanvas
    set doc to VectorCanvas.new_document("Flow")
    set doc to VectorCanvas.add_node(doc, "A", 0, 0)
    set doc to VectorCanvas.connect(doc, "n1", "missing", "")
    expect length(doc.edges) to be 0
    set doc to VectorCanvas.connect(doc, "missing", "n1", "")
    expect length(doc.edges) to be 0
end

test "remove node also removes every incident edge"
    import VectorCanvas
    set doc to VectorCanvas.new_document("Flow")
    set doc to VectorCanvas.add_node(doc, "A", 0, 0)
    set doc to VectorCanvas.add_node(doc, "B", 20, 0)
    set doc to VectorCanvas.add_node(doc, "C", 40, 0)
    set doc to VectorCanvas.connect(doc, "n1", "n2", "")
    set doc to VectorCanvas.connect(doc, "n2", "n3", "")
    set doc to VectorCanvas.connect(doc, "n3", "n1", "")
    set doc to VectorCanvas.remove_node(doc, "n2")
    expect length(doc.nodes) to be 2
    expect length(doc.edges) to be 1
    expect doc.edges[0].source to be "n3"
    expect doc.edges[0].target to be "n1"
end

test "neighbors reports both edge directions without duplicates"
    import VectorCanvas
    set doc to VectorCanvas.new_document("Flow")
    set doc to VectorCanvas.add_node(doc, "A", 0, 0)
    set doc to VectorCanvas.add_node(doc, "B", 20, 0)
    set doc to VectorCanvas.add_node(doc, "C", 40, 0)
    set doc to VectorCanvas.connect(doc, "n1", "n2", "")
    set doc to VectorCanvas.connect(doc, "n3", "n1", "")
    set doc to VectorCanvas.connect(doc, "n1", "n2", "")
    expect VectorCanvas.neighbors(doc, "n1") to be ["n2", "n3"]
    expect VectorCanvas.neighbors(doc, "n3") to be ["n1"]
    expect VectorCanvas.neighbors(doc, "nope") to be []
end

test "render ascii draws a single box"
    import VectorCanvas
    set doc to VectorCanvas.new_document("Flow")
    set doc to VectorCanvas.add_node(doc, "Start", 0, 0)
    expect VectorCanvas.render_ascii(doc) to be "+-------+\n| Start |\n+-------+"
end

test "render ascii draws a horizontal arrow"
    import VectorCanvas
    set doc to VectorCanvas.new_document("Flow")
    set doc to VectorCanvas.add_node(doc, "A", 0, 0)
    set doc to VectorCanvas.add_node(doc, "B", 15, 0)
    set doc to VectorCanvas.connect(doc, "n1", "n2", "")
    expect VectorCanvas.render_ascii(doc) to be "+-----+        +-----+\n|  A  |------->|  B  |\n+-----+        +-----+"
end

test "render ascii draws a vertical arrow"
    import VectorCanvas
    set doc to VectorCanvas.new_document("Flow")
    set doc to VectorCanvas.add_node(doc, "A", 0, 0)
    set doc to VectorCanvas.add_node(doc, "B", 0, 5)
    set doc to VectorCanvas.connect(doc, "n1", "n2", "")
    expect VectorCanvas.render_ascii(doc) to be "+-----+\n|  A  |\n+-----+\n   |\n   v\n+-----+\n|  B  |\n+-----+"
end

test "render ascii routes a diagonal arrow with a bend"
    import VectorCanvas
    set doc to VectorCanvas.new_document("Flow")
    set doc to VectorCanvas.add_node(doc, "A", 0, 0)
    set doc to VectorCanvas.add_node(doc, "B", 20, 8)
    set doc to VectorCanvas.connect(doc, "n1", "n2", "")
    set art to VectorCanvas.render_ascii(doc)
    expect contains(art, "+-----+") to be yes
    expect contains(art, "|  A  |") to be yes
    expect contains(art, "|  B  |") to be yes
    expect contains(art, ">") to be yes
    expect contains(art, "+") to be yes
end

test "render ascii supports a self loop"
    import VectorCanvas
    set doc to VectorCanvas.new_document("Flow")
    set doc to VectorCanvas.add_node(doc, "Loop", 0, 0)
    set doc to VectorCanvas.connect(doc, "n1", "n1", "")
    set art to VectorCanvas.render_ascii(doc)
    expect contains(art, "| Loop |") to be yes
    expect contains(art, "^") to be yes
end

test "render ascii is empty for an empty document"
    import VectorCanvas
    set doc to VectorCanvas.new_document("Flow")
    expect VectorCanvas.render_ascii(doc) to be ""
end

test "resized boxes keep their label centered"
    import VectorCanvas
    set doc to VectorCanvas.new_document("Flow")
    set doc to VectorCanvas.add_node(doc, "Hi", 0, 0)
    set doc to VectorCanvas.resize_node(doc, "n1", 11, 5)
    set art to VectorCanvas.render_ascii(doc)
    expect contains(art, "+---------+") to be yes
    expect contains(art, "|   Hi    |") to be yes
end

test "escape xml protects markup characters"
    import VectorCanvas
    expect VectorCanvas.escape_xml("a & b < c > d \"e\" 'f'") to be "a &amp; b &lt; c &gt; d &quot;e&quot; &apos;f&apos;"
    expect VectorCanvas.escape_xml("plain") to be "plain"
end

test "svg export contains a document frame boxes arrows and labels"
    import VectorCanvas
    import vector_canvas_xml_support
    set doc to VectorCanvas.new_document("Flow")
    set doc to VectorCanvas.add_node(doc, "A & B", 0, 0)
    set doc to VectorCanvas.add_node(doc, "End", 20, 0)
    set doc to VectorCanvas.connect(doc, "n1", "n2", "yes")
    set markup to VectorCanvas.to_svg(doc)
    set parsed to vector_canvas_xml_support.check(markup)
    expect parsed.ok to be yes
    expect parsed.root to be "svg"
    expect vector_canvas_xml_support.xc_has_attr(parsed.attrs, "svg", "xmlns", "http://www.w3.org/2000/svg") to be yes
    expect vector_canvas_xml_support.xc_has_attr(parsed.attrs, "polyline", "marker-end", "url(#arrow)") to be yes
    expect contains(parsed.texts, "A & B") to be yes
    expect contains(parsed.texts, "End") to be yes
    expect contains(parsed.texts, "yes") to be yes
end

test "svg export sizes the canvas in cells"
    import VectorCanvas
    import vector_canvas_xml_support
    set doc to VectorCanvas.new_document("Flow")
    set doc to VectorCanvas.add_node(doc, "A", 0, 0)
    set markup to VectorCanvas.to_svg(doc)
    set parsed to vector_canvas_xml_support.check(markup)
    expect parsed.ok to be yes
    expect vector_canvas_xml_support.xc_has_attr(parsed.attrs, "svg", "width", "320") to be yes
    expect vector_canvas_xml_support.xc_has_attr(parsed.attrs, "svg", "height", "160") to be yes
    expect vector_canvas_xml_support.xc_has_attr(parsed.attrs, "svg", "viewBox", "0 0 320 160") to be yes
end

test "svg adversarial labels stay XML-safe and structurally valid"
    import VectorCanvas
    import vector_canvas_xml_support
    set payload to "A \"quote\" <tag attr=\"x\"> &amp; &lt; ]]> 'single' & \" onload=\"evil\""
    set edge_payload to "edge \" <b>&amp;</b>"
    set doc to VectorCanvas.new_document("Flow")
    set doc to VectorCanvas.add_node_id(doc, "n1", payload, 0, 0)
    set doc to VectorCanvas.add_node_id(doc, "n2", "End", 20, 0)
    set doc to VectorCanvas.connect(doc, "n1", "n2", edge_payload)
    set markup to VectorCanvas.to_svg(doc)
    expect markup is not "" to be yes
    expect contains(markup, "<tag") to be no
    expect contains(markup, "<b>") to be no
    set parsed to vector_canvas_xml_support.check(markup)
    expect parsed.ok to be yes
    expect parsed.root to be "svg"
    expect contains(parsed.texts, VectorCanvas.sanitize_label(payload)) to be yes
    expect contains(parsed.texts, VectorCanvas.sanitize_label(edge_payload)) to be yes
    set injected to no
    for each pair in parsed.attrs
        if pair.name is "onload" or pair.name is "attr" or pair.name is "b" then
            set injected to yes
        end
    end
    expect injected to be no
    // The checker must reject malformed XML rather than accepting substrings.
    set bad_markup to [
        "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n<svg width=\"1\" width=\"2\"></svg>",
        "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n<svg><text>A &unknown; B</text></svg>",
        "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n<svg><text>A &amp</text></svg>",
        "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n<svg><text>raw <tag></text></svg>",
        "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n<svg><text x=\"unterminated></text></svg>",
        "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n<svg></g></svg>",
        "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n<svg><g></svg>"
    ]
    for each sample in bad_markup
        expect vector_canvas_xml_support.check(sample).ok to be no
    end
    set prefix to ".vc_adversarial_svg_" + to_text(VectorCanvas.current_pid())
    set bad_svg_path to "tests/" + prefix + ".svg"
    try
        if files.exists(bad_svg_path) then
            files.delete(bad_svg_path)
        end
        set failed to VectorCanvas.run(["svg", "tests/fixtures/hardening/malformed_utf8.txt", bad_svg_path])
        expect failed.ok to be no
        expect files.exists(bad_svg_path) to be no
    finally
        for each name in path.list("tests")
            if starts_with(name, prefix) then
                files.delete("tests/" + name)
            end
        end
    end
end

test "serialize and parse round trip the whole document"
    import VectorCanvas
    set doc to VectorCanvas.new_document("My Flow")
    set doc to VectorCanvas.add_node_id(doc, "start", "Start", 0, 0)
    set doc to VectorCanvas.add_node_id(doc, "end", "End", 20, 10)
    set doc to VectorCanvas.connect(doc, "start", "end", "yes")
    set text to VectorCanvas.serialize(doc)
    expect contains(text, "title My Flow") to be yes
    expect contains(text, "node start 0 0 Start") to be yes
    expect contains(text, "edge start end yes") to be yes
    set parsed to VectorCanvas.parse(text)
    expect parsed.title to be "My Flow"
    expect length(parsed.nodes) to be 2
    expect parsed.nodes[0].id to be "start"
    expect parsed.nodes[1].label to be "End"
    expect parsed.edges[0].source to be "start"
    expect parsed.edges[0].target to be "end"
    expect parsed.edges[0].label to be "yes"
    expect VectorCanvas.render_ascii(parsed) to be VectorCanvas.render_ascii(doc)
    expect VectorCanvas.serialize(parsed) to be text
end

test "parse ignores comments and blank lines and keeps spaced labels"
    import VectorCanvas
    set text to "# a comment\n\ntitle Demo\nnode a 1 2 Hello World\nnode b 30 2 End\nedge a b next step\n"
    set doc to VectorCanvas.parse(text)
    expect doc.title to be "Demo"
    expect length(doc.nodes) to be 2
    expect doc.nodes[0].label to be "Hello World"
    expect doc.nodes[0].x to be 1
    expect doc.nodes[0].y to be 2
    expect doc.nodes[1].label to be "End"
    expect doc.edges[0].label to be "next step"
end

test "parse skips incomplete node and edge lines"
    import VectorCanvas
    set doc to VectorCanvas.parse("title T\nnode broken 1\nedge onlyone\n")
    expect doc.title to be "T"
    expect length(doc.nodes) to be 0
    expect length(doc.edges) to be 0
end

test "usage names every command and the diagram format"
    import VectorCanvas
    set help to VectorCanvas.usage()
    set commands to [
        "render", "svg", "init", "add", "move", "resize", "rename",
        "rename-id", "remove", "connect", "disconnect", "label-edge",
        "clear", "copy", "list", "title", "duplicate", "validate", "stats",
        "topo", "backup", "restore", "recover", "lock-status", "snapshot",
        "snapshots", "restore-snapshot", "diff", "fingerprint", "gc",
        "version", "help"
    ]
    for each command in commands
        expect contains(help, command) to be yes
        expect VectorCanvas.command_help(command) is not "" to be yes
    end
    set aliases to [
        "new", "mv", "rm", "del", "delete", "ls", "cat", "show", "check",
        "export", "relabel", "set-label", "rename-id", "node-id", "reid",
        "relabel-edge", "edge-label", "order", "toposort", "savepoint",
        "cleanup", "prune-temp", "history", "snapshot-list", "snap-list",
        "rollback", "restore-version", "compare", "digest", "checksum"
    ]
    for each alias in aliases
        expect contains(help, alias) to be yes
        expect VectorCanvas.command_help(alias) is not "" to be yes
    end
    expect VectorCanvas.canonical_command("snapshot") to be "snapshot"
    expect VectorCanvas.canonical_command("savepoint") to be "snapshot"
    expect VectorCanvas.canonical_command("lock-status") to be "lock-status"
    expect VectorCanvas.canonical_command("recover") to be "recover"
    expect VectorCanvas.canonical_command("diff") to be "diff"
    expect VectorCanvas.canonical_command("compare") to be "diff"
    expect VectorCanvas.canonical_command("fingerprint") to be "fingerprint"
    expect VectorCanvas.canonical_command("digest") to be "fingerprint"
    expect VectorCanvas.canonical_command("checksum") to be "fingerprint"
    expect VectorCanvas.canonical_command("gc") to be "gc"
    expect VectorCanvas.canonical_command("cleanup") to be "gc"
    expect VectorCanvas.canonical_command("prune-temp") to be "gc"
    expect VectorCanvas.canonical_command("rename-id") to be "rename-id"
    expect VectorCanvas.canonical_command("node-id") to be "rename-id"
    expect VectorCanvas.canonical_command("reid") to be "rename-id"
    expect VectorCanvas.canonical_command("label-edge") to be "label-edge"
    expect VectorCanvas.canonical_command("relabel-edge") to be "label-edge"
    expect VectorCanvas.canonical_command("edge-label") to be "label-edge"
    expect VectorCanvas.canonical_command("snapshots") to be "snapshots"
    expect VectorCanvas.canonical_command("history") to be "snapshots"
    expect VectorCanvas.canonical_command("snapshot-list") to be "snapshots"
    expect VectorCanvas.canonical_command("snap-list") to be "snapshots"
    expect VectorCanvas.canonical_command("restore-snapshot") to be "restore-snapshot"
    expect VectorCanvas.canonical_command("rollback") to be "restore-snapshot"
    expect VectorCanvas.canonical_command("restore-version") to be "restore-snapshot"
    expect VectorCanvas.canonical_command("recover") to be "recover"
    expect VectorCanvas.canonical_command("lock-status") to be "lock-status"
    expect VectorCanvas.canonical_command("diff") to be "diff"
    expect VectorCanvas.canonical_command("fingerprint") to be "fingerprint"
    expect contains(help, "node <id> <x> <y> <label>") to be yes
end

test "run reports usage errors"
    import VectorCanvas
    expect VectorCanvas.run([]).error to be "No command given."
    expect VectorCanvas.run(["render"]).error to be "render needs a file path."
    expect VectorCanvas.run(["svg"]).error to be "svg needs a file path."
    expect VectorCanvas.run(["init"]).error to be "init needs a file path."
    expect VectorCanvas.run(["add"]).error to be "add needs <file> <label> <x> <y>."
    expect VectorCanvas.run(["bogus"]).error to be "Unknown command: bogus"
    expect VectorCanvas.run(["help"]).ok to be yes
    expect VectorCanvas.run(["render", "missing.txt"]).ok to be no
end

test "run edits a file and exports ascii and svg"
    import VectorCanvas
    import vector_canvas_xml_support
    set prefix to ".vc_test_cli_" + to_text(VectorCanvas.current_pid()) + "_" + VectorCanvas.vc_secure_token()
    set path to "tests/" + prefix + ".txt"
    set svg_path to "tests/" + prefix + ".svg"
    try
        set created to VectorCanvas.run(["init", path, "CLI Flow"])
        expect created.ok to be yes
        expect contains(created.output, "Created") to be yes
        set added to VectorCanvas.run(["add", path, "Start", "0", "0"])
        expect added.ok to be yes
        expect contains(added.output, "n1") to be yes
        set added to VectorCanvas.run(["add", path, "Finish", "20", "8"])
        expect added.ok to be yes
        set connected to VectorCanvas.run(["connect", path, "n1", "n2", "go"])
        expect connected.ok to be yes
        expect contains(connected.output, "e1") to be yes
        set listed to VectorCanvas.run(["list", path])
        expect listed.ok to be yes
        expect contains(listed.output, "CLI Flow") to be yes
        expect contains(listed.output, "Start") to be yes
        expect contains(listed.output, "->") to be yes
        set rendered to VectorCanvas.run(["render", path])
        expect rendered.ok to be yes
        expect contains(rendered.output, "| Start |") to be yes
        expect contains(rendered.output, "| Finish |") to be yes
        expect contains(rendered.output, ">") to be yes
        set exported to VectorCanvas.run(["svg", path, svg_path])
        expect exported.ok to be yes
        expect files.exists(svg_path) to be yes
        set markup to files.read(svg_path)
        set parsed to vector_canvas_xml_support.check(markup)
        expect parsed.ok to be yes
        expect parsed.root to be "svg"
        expect contains(parsed.texts, "CLI") to be no
        expect contains(parsed.texts, "Start") to be yes
        set moved to VectorCanvas.run(["move", path, "n1", "2", "2"])
        expect moved.ok to be yes
        set renamed to VectorCanvas.run(["rename", path, "n1", "Begin Here"])
        expect renamed.ok to be yes
        set loaded to VectorCanvas.load_document(path)
        expect loaded.ok to be yes
        expect loaded.doc.nodes[0].x to be 2
        expect loaded.doc.nodes[0].label to be "Begin Here"
        set removed to VectorCanvas.run(["remove", path, "n1"])
        expect removed.ok to be yes
        set after to VectorCanvas.load_document(path)
        expect length(after.doc.nodes) to be 1
        expect length(after.doc.edges) to be 0
        set disconnected to VectorCanvas.run(["disconnect", path, "e1"])
        expect disconnected.ok to be no
    finally
        for each name in path.list("tests")
            if starts_with(name, prefix) then
                files.delete("tests/" + name)
            end
        end
    end
end

test "run reports unknown node and edge ids"
    import VectorCanvas
    set prefix to ".vc_test_errors_" + to_text(VectorCanvas.current_pid()) + "_" + VectorCanvas.vc_secure_token()
    set path to "tests/" + prefix + ".txt"
    try
        set init to VectorCanvas.run(["init", path, "Errors"])
        expect init.ok to be yes
        expect VectorCanvas.run(["move", path, "nope", "1", "1"]).error to be "Unknown node: nope"
        expect VectorCanvas.run(["rename", path, "nope", "X"]).error to be "Unknown node: nope"
        expect VectorCanvas.run(["remove", path, "nope"]).error to be "Unknown node: nope"
        expect VectorCanvas.run(["connect", path, "nope", "nope2"]).error to be "Unknown node: nope"
        expect VectorCanvas.run(["disconnect", path, "e9"]).error to be "Unknown edge: e9"
    finally
        for each name in path.list("tests")
            if starts_with(name, prefix) then
                files.delete("tests/" + name)
            end
        end
    end
end

test "svg with output refuses corrupt input without mutating it or bypassing the output lock"
    import VectorCanvas
    set prefix to ".vc_svg_readonly_" + to_text(VectorCanvas.current_pid()) + "_" + VectorCanvas.vc_secure_token()
    set path to "tests/" + prefix + ".txt"
    set backup to path + ".bak"
    set out_path to "tests/" + prefix + ".svg"
    try
        files.write(path, "not a diagram at all\n")
        set backup_doc to VectorCanvas.new_document("Backup")
        set backup_doc to VectorCanvas.add_node(backup_doc, "Saved", 0, 0)
        set backup_text to VectorCanvas.serialize(backup_doc)
        files.write(backup, backup_text)
        set failed to VectorCanvas.run(["svg", path, out_path])
        expect failed.ok to be no
        expect files.read(path) to be "not a diagram at all\n"
        expect files.exists(out_path) to be no
        set quarantined to no
        for each name in path.list("tests")
            if starts_with(name, prefix + ".txt.corrupt.") then
                set quarantined to yes
            end
        end
        expect quarantined to be no

        set valid_path to "tests/" + prefix + "_valid.txt"
        set valid_out to "tests/" + prefix + "_valid.svg"
        set init to VectorCanvas.run(["init", valid_path, "Valid"])
        expect init.ok to be yes
        set pid to VectorCanvas.current_pid()
        set held to VectorCanvas.acquire_lock(valid_out + ".lock", pid, "other-session", "/proc")
        expect held.ok to be yes
        set blocked to VectorCanvas.run(["svg", valid_path, valid_out])
        expect blocked.ok to be no
        expect contains(blocked.error, "already using") to be yes
        expect files.exists(valid_out) to be no
        expect VectorCanvas.release_lock(valid_out + ".lock", pid, "other-session").ok to be yes
    finally
        for each name in path.list("tests")
            if starts_with(name, prefix) then
                files.delete("tests/" + name)
            end
        end
    end
end

test "run recovery warnings sanitize hostile filenames"
    import VectorCanvas
    set prefix to ".vc_warn_"
    set bell to bytes.text([7])
    set escape to bytes.text([27]) + "[31m"
    set c1 to bytes.text([194, 159])
    set bidi to bytes.text([226, 128, 174])
    set path to "tests/" + prefix + to_text(VectorCanvas.current_pid()) + "_" + VectorCanvas.vc_secure_token() + escape + c1 + bidi + ".txt"
    try
        files.write(path, "corrupt diagram\n")
        set added to VectorCanvas.run(["add", path, "Healed", "0", "0"])
        expect added.ok to be yes
        expect (length(added.warnings) > 0) to be yes
        set joined to text.join(added.warnings, " | ")
        expect contains(joined, "Recovered from a corrupt diagram") to be yes
        expect contains(joined, escape) to be no
        expect contains(joined, bell) to be no
        expect contains(joined, c1) to be no
        expect contains(joined, bidi) to be no
    finally
        for each name in path.list("tests")
            if starts_with(name, prefix) then
                files.delete("tests/" + name)
            end
        end
    end
end
