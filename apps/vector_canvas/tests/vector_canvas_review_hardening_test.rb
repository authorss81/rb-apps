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
        append("nodes", {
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

test "document digest fails closed when serialization exceeds the budget"
    import VectorCanvas
    set emoji to bytes.text([240, 159, 152, 128])
    set big_label to text.pad("", 4096, emoji)
    set nodes to []
    set i to 0
    while i < 521
        append("nodes", {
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
    set empty_placeholder to "vc-" + VectorCanvas.digest_text("")
    set unsized_digest to VectorCanvas.document_digest(oversized)
    expect unsized_digest to be ""
    expect unsized_digest is not empty_placeholder to be yes
    set normal to VectorCanvas.new_document("Normal")
    expect starts_with(VectorCanvas.document_digest(normal), "vc-") to be yes
end

test "malformed oversized node and edge lists are scanned only within raw caps"
    import VectorCanvas
    set invalid_nodes to json.parse("[" + text.replace(text.pad("", 8999, ","), ",", "0,") + "0]")
    set late_node to {id: "late", label: "Late", x: 0, y: 0, width: 7, height: 3}
    set oversized_nodes to push(invalid_nodes, late_node)
    set raw_nodes to {title: "Hostile", nodes: oversized_nodes, edges: [], next_node: 1, next_edge: 1}
    set normalized_nodes to VectorCanvas.vc_as_document(raw_nodes)
    expect length(normalized_nodes.nodes) to be 0
    set keep_node to {id: "n1", label: "Keep", x: 0, y: 0, width: 7, height: 3}
    set mixed_nodes to push(oversized_nodes, keep_node)
    set raw_mixed to {title: "Hostile", nodes: mixed_nodes, edges: [], next_node: 1, next_edge: 1}
    expect length(VectorCanvas.vc_as_document(raw_mixed).nodes) to be 0

    set invalid_edges to json.parse("[" + text.replace(text.pad("", 16999, ","), ",", "0,") + "0]")
    set late_edge to {id: "elate", source: "n1", target: "n1", label: "late"}
    set oversized_edges to push(invalid_edges, late_edge)
    set raw_edges to {title: "Hostile", nodes: [keep_node], edges: oversized_edges, next_node: 2, next_edge: 1}
    set normalized_edges to VectorCanvas.vc_as_document(raw_edges)
    expect length(normalized_edges.nodes) to be 1
    expect length(normalized_edges.edges) to be 0
    set mixed_edges to push(oversized_edges, {id: "e1", source: "n1", target: "n1", label: "ok"})
    set raw_mixed_edges to {title: "Hostile", nodes: [keep_node], edges: mixed_edges, next_node: 2, next_edge: 1}
    expect length(VectorCanvas.vc_as_document(raw_mixed_edges).edges) to be 0
    expect VectorCanvas.vc_raw_document_overflow(raw_mixed_edges) to be yes
    // All public serialization/rendering boundaries stay bounded on the
    // hostile raw document; a valid record hidden past the raw inspection
    // window fails serialization closed instead of being silently dropped.
    expect VectorCanvas.serialize(raw_mixed_edges) to be ""
    expect VectorCanvas.render_ascii(raw_mixed_edges) is not "" to be yes
    expect VectorCanvas.to_svg(raw_mixed_edges) is not "" to be yes
    expect VectorCanvas.stats_document(raw_mixed_edges) is not "" to be yes
    expect VectorCanvas.topological_order(raw_mixed_edges).ok to be yes
    expect VectorCanvas.diff_documents(raw_mixed_edges, raw_mixed_edges).ok to be yes
end

test "save_document refuses oversized documents without creating a file"
    import VectorCanvas
    set emoji to bytes.text([240, 159, 152, 128])
    set big_label to text.pad("", 4096, emoji)
    set nodes to []
    set i to 0
    while i < 521
        append("nodes", {id: "n" + to_text(i + 1), label: big_label, x: 0, y: 0, width: 8196, height: 3})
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
        append("nodes", {id: "n" + to_text(i + 1), label: "N", x: 0, y: 0, width: 7, height: 3})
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
        append("edges", {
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

test "valid node count over MAX_NODES fails serialization digest and save closed"
    import VectorCanvas
    set nodes to []
    set i to 0
    while i < 4097
        append("nodes", {id: "n" + to_text(i + 1), label: "N", x: 0, y: 0, width: 7, height: 3})
        set i to i + 1
    end
    set doc to {title: "TooManyNodes", nodes: nodes, edges: [], next_node: 4098, next_edge: 1}
    set normalized to VectorCanvas.vc_as_document(doc)
    expect VectorCanvas.vc_raw_document_overflow(doc) to be yes
    expect length(normalized.nodes) to be 4096
    expect VectorCanvas.serialize(doc) to be ""
    expect VectorCanvas.document_digest(doc) to be ""
    set path to "tests/.vc_review_node_cap.txt"
    if files.exists(path) then
        files.delete(path)
    end
    try
        set saved to VectorCanvas.save_document(path, doc)
        expect saved.ok to be no
        expect contains(saved.error, "too large") to be yes
        expect files.exists(path) to be no
    finally
        if files.exists(path) then
            files.delete(path)
        end
    end
end

test "valid edge count over MAX_EDGES fails serialization digest and save closed"
    import VectorCanvas
    set edges to []
    set i to 0
    while i < 8193
        append("edges", {id: "e" + to_text(i + 1), source: "a", target: "b", label: ""})
        set i to i + 1
    end
    set doc to {title: "TooManyEdges", nodes: [{id: "a", label: "A", x: 0, y: 0, width: 7, height: 3}, {id: "b", label: "B", x: 20, y: 0, width: 7, height: 3}], edges: edges, next_node: 3, next_edge: 8194}
    set normalized to VectorCanvas.vc_as_document(doc)
    expect VectorCanvas.vc_raw_document_overflow(doc) to be yes
    expect length(normalized.edges) to be 8192
    expect VectorCanvas.serialize(doc) to be ""
    expect VectorCanvas.document_digest(doc) to be ""
    set path to "tests/.vc_review_edge_cap.txt"
    if files.exists(path) then
        files.delete(path)
    end
    try
        set saved to VectorCanvas.save_document(path, doc)
        expect saved.ok to be no
        expect contains(saved.error, "too large") to be yes
        expect files.exists(path) to be no
    finally
        if files.exists(path) then
            files.delete(path)
        end
    end
end

test "bucket hash secret keyed spread defeats crafted legacy collisions"
    import VectorCanvas
    set legacy_bucket to 0
    set crafted to []
    set candidate to 0
    while length(crafted) < 48
        set key to "legacy-collision-" + to_text(candidate)
        set digest to hash.sha256(key)
        set digest_bytes to hex.decode(text.slice(digest, 0, 8))
        set old_bucket to digest_bytes[3] % 64
        if length(crafted) is 0 then
            set legacy_bucket to old_bucket
        end
        if old_bucket is legacy_bucket then
            set crafted to push(crafted, key)
        end
        set candidate to candidate + 1
    end
    set spread to []
    set map to VectorCanvas.vc_bucket_map_new()
    for each key in crafted
        set bucket to VectorCanvas.vc_bucket_hash(key, 64)
        if contains(spread, bucket) is no then
            set spread to push(spread, bucket)
        end
        set map to VectorCanvas.vc_bucket_map_put(map, key, key)
    end
    expect (length(spread) > 8) to be yes
    expect map.size to be 48
    for each key in crafted
        expect VectorCanvas.vc_bucket_map_get(map, key).value to be key
    end
end

test "zero-width combining replacements preserve exact display column width"
    import VectorCanvas
    set combining to bytes.text([204, 129])
    set replaced to VectorCanvas.display_replace_range("|     |", 1, 6, combining)
    expect replaced to be "|" + combining + "     |"
    expect VectorCanvas.text_display_width(replaced) to be 7
    set only_cells to VectorCanvas.display_cells(combining)
    expect VectorCanvas.cells_to_text(only_cells) to be combining
    expect VectorCanvas.vc_cells_display_width(only_cells) to be 0
    set mixed_cells to VectorCanvas.display_cells("a" + combining + "日")
    expect length(mixed_cells) to be 3
    expect VectorCanvas.vc_cells_display_width(mixed_cells) to be 3
    expect VectorCanvas.cells_to_text(mixed_cells) to be "a" + combining + "日"
    set rows to ["abc"]
    set updated_rows to VectorCanvas.rows_set(rows, 1, 0, combining)
    expect VectorCanvas.text_display_width(updated_rows[0]) to be 3
    expect contains(updated_rows[0], combining) to be yes
    set box_rows to VectorCanvas.blank_grid(10, 3)
    set boxed to VectorCanvas.draw_box(box_rows, {x: 0, y: 0, width: 10, height: 3, label: combining}, 0, 0)
    expect VectorCanvas.text_display_width(boxed[0]) to be 10
    expect VectorCanvas.text_display_width(boxed[1]) to be 10
    expect VectorCanvas.text_display_width(boxed[2]) to be 10
    expect contains(boxed[1], combining) to be yes
end
