// Vector Canvas review hardening regression tests: total serialization/diff
// budgets, combining-mark width tables in the Unicode gap shortcut ranges,
// capped graph helpers, and rejection of unforged /proc/self/fd child paths.

test "serialize refuses documents over the file budget"
    import VectorCanvas
    set emoji to bytes.text([240, 159, 152, 128])
    set big_label to text.pad("", 4096, emoji)
    set nodes to []
    set i to 0
    while i < 521
        set nodes to push(nodes, {
            id: "n" + to_text(i + 1),
            label: big_label,
            x: 0,
            y: 0,
            width: 8196,
            height: 3
        })
        set i to i + 1
    end
    set oversized to {title: "Oversized", nodes: nodes, edges: [], next_node: 522, next_edge: 1}
    expect VectorCanvas.serialize(oversized) to be ""
end

test "save_document refuses oversized documents without creating a file"
    import VectorCanvas
    set emoji to bytes.text([240, 159, 152, 128])
    set big_label to text.pad("", 4096, emoji)
    set nodes to []
    set i to 0
    while i < 521
        set nodes to push(nodes, {id: "n" + to_text(i + 1), label: big_label, x: 0, y: 0, width: 8196, height: 3})
        set i to i + 1
    end
    set oversized to {title: "Oversized", nodes: nodes, edges: [], next_node: 522, next_edge: 1}
    set path to "tests/.vc_review_oversize.txt"
    if files.exists(path) then
        files.delete(path)
    end
    try
        set saved to VectorCanvas.save_document(path, oversized)
        expect saved.ok to be no
        expect contains(saved.error, "too large") to be yes
        expect files.exists(path) to be no
    finally
        if files.exists(path) then
            files.delete(path)
        end
    end
end

test "parse_report warns before truncating input over the file budget"
    import VectorCanvas
    set blocks to []
    while length(blocks) < 8
        set blocks to push(blocks, text.pad("", 1000000, "x"))
    end
    set huge_input to "title Huge\n" + text.join(blocks, "") + text.pad("", 388609, "x")
    set report to VectorCanvas.parse_report(huge_input)
    expect contains(text.join(report.warnings, " | "), "larger than") to be yes
end

test "combining marks inside the Unicode gap shortcut report zero width"
    import VectorCanvas
    set mark to bytes.text([240, 157, 168, 128])
    set supplement_mark to bytes.text([243, 160, 132, 128])
    expect VectorCanvas.codepoint_display_width(121344) to be 0
    expect VectorCanvas.codepoint_display_width(124140) to be 0
    expect VectorCanvas.codepoint_display_width(917760) to be 0
    expect VectorCanvas.text_display_width("A" + mark) to be 1
    expect VectorCanvas.text_display_width("A" + supplement_mark) to be 1
    set label to "AAAAAAAAAA" + mark
    expect VectorCanvas.text_display_width(label) to be 10
    expect VectorCanvas.node_width_for(label) to be 14
end

test "fresh node ids normalize capped raw documents"
    import VectorCanvas
    set nodes to []
    set i to 0
    while i < 4100
        set nodes to push(nodes, {id: "n" + to_text(i + 1), label: "N", x: 0, y: 0, width: 7, height: 3})
        set i to i + 1
    end
    set raw_nodes to {title: "Raw", nodes: nodes, edges: [], next_node: 1, next_edge: 1}
    set fresh_node to VectorCanvas.fresh_node_id(raw_nodes)
    expect fresh_node.id to be "n4097"
    expect fresh_node.next to be 4098
    expect VectorCanvas.find_node(raw_nodes, fresh_node.id) is nothing to be yes
end

test "fresh edge ids normalize capped raw documents"
    import VectorCanvas
    set edges to []
    set j to 0
    while j < 8300
        set edges to push(edges, {
            id: "e" + to_text(j + 1),
            source: "n1",
            target: "n2",
            label: ""
        })
        set j to j + 1
    end
    set raw_edges to {title: "Raw", nodes: [], edges: edges, next_node: 1, next_edge: 1}
    set fresh_edge to VectorCanvas.fresh_edge_id(raw_edges)
    expect fresh_edge.id to be "e8193"
    expect fresh_edge.next to be 8194
end

test "lookup helpers normalize malformed records before matching"
    import VectorCanvas
    set raw to {
        title: "Raw",
        nodes: [{id: "a", label: "A", x: "bad", y: 0, width: -1, height: "bad"}],
        edges: [{id: "e1", source: "a", target: "a", label: 5}],
        next_node: 1,
        next_edge: 1
    }
    expect VectorCanvas.node_index(raw, "a") to be 0
    expect VectorCanvas.edge_index(raw, "e1") to be 0
    expect VectorCanvas.find_node(raw, "a").width to be 7
    expect VectorCanvas.find_edge(raw, "e1").label to be ""
    expect VectorCanvas.find_node(raw, "missing") is nothing to be yes
    expect VectorCanvas.find_edge(raw, "missing") is nothing to be yes
end

test "large box rendering fails closed within the draw budget"
    import VectorCanvas
    set doc to {
        title: "LargeBox",
        nodes: [{id: "big", label: "Big", x: 0, y: 0, width: 4096, height: 4096}],
        edges: [],
        next_node: 2,
        next_edge: 1
    }
    expect VectorCanvas.render_ascii(doc) to be ""
    expect VectorCanvas.to_svg(doc) to be ""
end

test "forged proc fd child paths are rejected at public boundaries"
    import VectorCanvas
    set forged to "/proc/self/fd/0/leaf.txt"
    expect VectorCanvas.vc_is_proc_fd_child_path(forged) to be no
    expect VectorCanvas.vc_path_is_forbidden_input(forged) to be yes
    expect VectorCanvas.vc_pin_exact_fd(forged, "/etc/passwd", no).ok to be no
    expect VectorCanvas.vc_read_anchored_regular(forged).ok to be no
    expect VectorCanvas.vc_verify_anchored_text(forged, "") to be no
    expect VectorCanvas.write_text_atomic(forged, "payload").ok to be no
    expect VectorCanvas.load_document(forged).ok to be no
    expect VectorCanvas.vc_pin_dir_fd(forged).ok to be no
end
