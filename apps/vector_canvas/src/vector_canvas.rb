// vector_canvas - a small ASCII/Box diagram editor and SVG flowchart exporter.
//
// A document is a plain record with a title, a list of box nodes and a list of
// directed edges. Nodes are positioned on a character grid. Rendering the same
// model twice always produces the same ASCII art or SVG markup.
module VectorCanvas

    constant MIN_NODE_WIDTH to 7
    constant NODE_HEIGHT to 3
    constant CELL_SIZE to 40

    // ---- small shared helpers -------------------------------------------
    to smaller(f0_left, f0_right)
        if f0_left < f0_right then
            give back f0_left
        end
        give back f0_right
    end

    to larger(f1_left, f1_right)
        if f1_left > f1_right then
            give back f1_left
        end
        give back f1_right
    end

    to to_int_or(f2_value, f2_fallback)
        if is_number(f2_value) then
            give back floor(f2_value)
        end
        if is_text(f2_value) then
            set f2_result to f2_fallback
            try
                set f2_result to floor(to_number(trim(f2_value)))
            catch f2_number_error
                set f2_result to f2_fallback
            end
            give back f2_result
        end
        give back f2_fallback
    end

    to spaces(f3_count)
        set f3_out to ""
        set f3_i to 0
        while f3_i < f3_count
            set f3_out to f3_out + " "
            set f3_i to f3_i + 1
        end
        give back f3_out
    end

    to trim_right(f4_value)
        set f4_out to to_text(f4_value)
        while length(f4_out) > 0 and ends_with(f4_out, " ")
            set f4_out to text.slice(f4_out, 0, length(f4_out) - 1)
        end
        give back f4_out
    end

    to sanitize_label(f5_value)
        if f5_value is nothing then
            give back ""
        end
        set f5_out to to_text(f5_value)
        set f5_out to text.replace(f5_out, "\r", " ")
        set f5_out to text.replace(f5_out, "\n", " ")
        set f5_out to text.replace(f5_out, "\t", " ")
        give back trim(f5_out)
    end

    to split_ws(f6_value)
        set f6_normalized to text.replace(to_text(f6_value), "\t", " ")
        set f6_normalized to text.replace(f6_normalized, "\r", " ")
        set f6_parts to text.split(f6_normalized, " ")
        set f6_out to []
        for each f6_part in f6_parts
            if f6_part is not "" then
                set f6_out to push(f6_out, f6_part)
            end
        end
        give back f6_out
    end

    to join_range(f7_words, f7_start, f7_stop)
        set f7_out to []
        set f7_i to 0
        for each f7_word in f7_words
            if f7_i >= f7_start and f7_i < f7_stop then
                set f7_out to push(f7_out, f7_word)
            end
            set f7_i to f7_i + 1
        end
        give back text.join(f7_out, " ")
    end

    to list_replace(f8_items, f8_index, f8_value)
        set f8_out to []
        set f8_i to 0
        for each f8_item in f8_items
            if f8_i is f8_index then
                set f8_out to push(f8_out, f8_value)
            else
                set f8_out to push(f8_out, f8_item)
            end
            set f8_i to f8_i + 1
        end
        give back f8_out
    end

    to list_without_last(f9_items)
        set f9_out to []
        set f9_i to 0
        for each f9_item in f9_items
            if f9_i < length(f9_items) - 1 then
                set f9_out to push(f9_out, f9_item)
            end
            set f9_i to f9_i + 1
        end
        give back f9_out
    end

    to center_text(f10_value, f10_width)
        if f10_width <= 0 then
            give back ""
        end
        set f10_clean to to_text(f10_value)
        if length(f10_clean) > f10_width then
            set f10_clean to text.slice(f10_clean, 0, f10_width)
        end
        set f10_padding to f10_width - length(f10_clean)
        set f10_left to floor(f10_padding / 2)
        set f10_right to f10_padding - f10_left
        give back spaces(f10_left) + f10_clean + spaces(f10_right)
    end

    // ---- document model --------------------------------------------------
    to new_document(f11_title)
        set f11_clean_title to sanitize_label(f11_title)
        if f11_clean_title is "" then
            set f11_clean_title to "Untitled"
        end
        give back {title: f11_clean_title, nodes: [], edges: [], next_node: 1, next_edge: 1}
    end

    to node_width_for(f12_label)
        set f12_width to length(sanitize_label(f12_label)) + 4
        if f12_width < MIN_NODE_WIDTH then
            set f12_width to MIN_NODE_WIDTH
        end
        give back f12_width
    end

    to node_index(f13_doc, f13_id)
        set f13_i to 0
        for each f13_node in f13_doc.nodes
            if f13_node.id is f13_id then
                give back f13_i
            end
            set f13_i to f13_i + 1
        end
        give back -1
    end

    to edge_index(f14_doc, f14_id)
        set f14_i to 0
        for each f14_edge in f14_doc.edges
            if f14_edge.id is f14_id then
                give back f14_i
            end
            set f14_i to f14_i + 1
        end
        give back -1
    end

    to find_node(f15_doc, f15_id)
        set f15_index to node_index(f15_doc, f15_id)
        if f15_index < 0 then
            give back nothing
        end
        give back f15_doc.nodes[f15_index]
    end

    to find_edge(f16_doc, f16_id)
        set f16_index to edge_index(f16_doc, f16_id)
        if f16_index < 0 then
            give back nothing
        end
        give back f16_doc.edges[f16_index]
    end

    to node_at(f17_doc, f17_x, f17_y)
        set f17_i to length(f17_doc.nodes) - 1
        while f17_i >= 0
            set f17_node to f17_doc.nodes[f17_i]
            if f17_x >= f17_node.x and f17_x < f17_node.x + f17_node.width and f17_y >= f17_node.y and f17_y < f17_node.y + f17_node.height then
                give back f17_node
            end
            set f17_i to f17_i - 1
        end
        give back nothing
    end

    to node_center(f18_node)
        give back {x: f18_node.x + floor(f18_node.width / 2), y: f18_node.y + floor(f18_node.height / 2)}
    end

    to bump_next(f19_current, f19_id, f19_prefix)
        set f19_rest to ""
        if starts_with(f19_id, f19_prefix) then
            set f19_rest to text.slice(f19_id, length(f19_prefix), length(f19_id) - length(f19_prefix))
        end
        if f19_rest is not "" and regex.is_match(f19_rest, "^[0-9]+$") then
            set f19_number to to_number(f19_rest)
            if f19_number >= f19_current then
                give back floor(f19_number) + 1
            end
        end
        give back f19_current
    end

    to fresh_node_id(f20_doc)
        set f20_number to f20_doc.next_node
        set f20_candidate to "n" + to_text(f20_number)
        while node_index(f20_doc, f20_candidate) >= 0
            set f20_number to f20_number + 1
            set f20_candidate to "n" + to_text(f20_number)
        end
        give back {id: f20_candidate, next: f20_number + 1}
    end

    to fresh_edge_id(f21_doc)
        set f21_number to f21_doc.next_edge
        set f21_candidate to "e" + to_text(f21_number)
        while edge_index(f21_doc, f21_candidate) >= 0
            set f21_number to f21_number + 1
            set f21_candidate to "e" + to_text(f21_number)
        end
        give back {id: f21_candidate, next: f21_number + 1}
    end

    to add_node(f22_doc, f22_label, f22_x, f22_y)
        set f22_fresh to fresh_node_id(f22_doc)
        set f22_clean_label to sanitize_label(f22_label)
        set f22_node to {
            id: f22_fresh.id,
            label: f22_clean_label,
            x: to_int_or(f22_x, 0),
            y: to_int_or(f22_y, 0),
            width: node_width_for(f22_clean_label),
            height: NODE_HEIGHT
        }
        give back {title: f22_doc.title, nodes: push(f22_doc.nodes, f22_node), edges: f22_doc.edges, next_node: f22_fresh.next, next_edge: f22_doc.next_edge}
    end

    to add_node_id(f23_doc, f23_id, f23_label, f23_x, f23_y)
        set f23_clean_id to trim(to_text(f23_id))
        if f23_clean_id is "" then
            give back add_node(f23_doc, f23_label, f23_x, f23_y)
        end
        set f23_clean_label to sanitize_label(f23_label)
        set f23_node to {
            id: f23_clean_id,
            label: f23_clean_label,
            x: to_int_or(f23_x, 0),
            y: to_int_or(f23_y, 0),
            width: node_width_for(f23_clean_label),
            height: NODE_HEIGHT
        }
        set f23_index to node_index(f23_doc, f23_clean_id)
        if f23_index >= 0 then
            give back {title: f23_doc.title, nodes: list_replace(f23_doc.nodes, f23_index, f23_node), edges: f23_doc.edges, next_node: f23_doc.next_node, next_edge: f23_doc.next_edge}
        end
        give back {title: f23_doc.title, nodes: push(f23_doc.nodes, f23_node), edges: f23_doc.edges, next_node: bump_next(f23_doc.next_node, f23_clean_id, "n"), next_edge: f23_doc.next_edge}
    end

    to replace_node(f24_doc, f24_id, f24_replacement)
        set f24_index to node_index(f24_doc, f24_id)
        if f24_index < 0 then
            give back f24_doc
        end
        give back {title: f24_doc.title, nodes: list_replace(f24_doc.nodes, f24_index, f24_replacement), edges: f24_doc.edges, next_node: f24_doc.next_node, next_edge: f24_doc.next_edge}
    end

    to move_node(f25_doc, f25_id, f25_x, f25_y)
        set f25_node to find_node(f25_doc, f25_id)
        if f25_node is nothing then
            give back f25_doc
        end
        set f25_moved to {id: f25_node.id, label: f25_node.label, x: to_int_or(f25_x, f25_node.x), y: to_int_or(f25_y, f25_node.y), width: f25_node.width, height: f25_node.height}
        give back replace_node(f25_doc, f25_id, f25_moved)
    end

    to move_node_by(f26_doc, f26_id, f26_dx, f26_dy)
        set f26_node to find_node(f26_doc, f26_id)
        if f26_node is nothing then
            give back f26_doc
        end
        give back move_node(f26_doc, f26_id, f26_node.x + to_int_or(f26_dx, 0), f26_node.y + to_int_or(f26_dy, 0))
    end

    to rename_node(f27_doc, f27_id, f27_label)
        set f27_node to find_node(f27_doc, f27_id)
        if f27_node is nothing then
            give back f27_doc
        end
        set f27_clean_label to sanitize_label(f27_label)
        set f27_renamed to {id: f27_node.id, label: f27_clean_label, x: f27_node.x, y: f27_node.y, width: node_width_for(f27_clean_label), height: f27_node.height}
        give back replace_node(f27_doc, f27_id, f27_renamed)
    end

    to resize_node(f28_doc, f28_id, f28_width, f28_height)
        set f28_node to find_node(f28_doc, f28_id)
        if f28_node is nothing then
            give back f28_doc
        end
        set f28_new_width to larger(MIN_NODE_WIDTH, to_int_or(f28_width, f28_node.width))
        set f28_new_height to larger(NODE_HEIGHT, to_int_or(f28_height, f28_node.height))
        set f28_resized to {id: f28_node.id, label: f28_node.label, x: f28_node.x, y: f28_node.y, width: f28_new_width, height: f28_new_height}
        give back replace_node(f28_doc, f28_id, f28_resized)
    end

    to remove_node(f29_doc, f29_id)
        set f29_nodes to []
        for each f29_node in f29_doc.nodes
            if f29_node.id is not f29_id then
                set f29_nodes to push(f29_nodes, f29_node)
            end
        end
        set f29_edges to []
        for each f29_edge in f29_doc.edges
            if f29_edge.source is not f29_id and f29_edge.target is not f29_id then
                set f29_edges to push(f29_edges, f29_edge)
            end
        end
        give back {title: f29_doc.title, nodes: f29_nodes, edges: f29_edges, next_node: f29_doc.next_node, next_edge: f29_doc.next_edge}
    end

    to connect(f30_doc, f30_from_id, f30_to_id, f30_label)
        if find_node(f30_doc, f30_from_id) is nothing then
            give back f30_doc
        end
        if find_node(f30_doc, f30_to_id) is nothing then
            give back f30_doc
        end
        set f30_fresh to fresh_edge_id(f30_doc)
        set f30_edge to {id: f30_fresh.id, source: f30_from_id, target: f30_to_id, label: sanitize_label(f30_label)}
        give back {title: f30_doc.title, nodes: f30_doc.nodes, edges: push(f30_doc.edges, f30_edge), next_node: f30_doc.next_node, next_edge: f30_fresh.next}
    end

    to disconnect(f31_doc, f31_edge_id)
        set f31_edges to []
        for each f31_edge in f31_doc.edges
            if f31_edge.id is not f31_edge_id then
                set f31_edges to push(f31_edges, f31_edge)
            end
        end
        give back {title: f31_doc.title, nodes: f31_doc.nodes, edges: f31_edges, next_node: f31_doc.next_node, next_edge: f31_doc.next_edge}
    end

    to neighbors(f32_doc, f32_id)
        set f32_out to []
        for each f32_edge in f32_doc.edges
            if f32_edge.source is f32_id and not (f32_edge.target is in f32_out) then
                set f32_out to push(f32_out, f32_edge.target)
            end
            if f32_edge.target is f32_id and not (f32_edge.source is in f32_out) then
                set f32_out to push(f32_out, f32_edge.source)
            end
        end
        give back f32_out
    end

    // ---- geometry --------------------------------------------------------
    to simplify_points(smp_points)
        set smp_unique to []
        for each smp_point in smp_points
            if length(smp_unique) is 0 then
                set smp_unique to push(smp_unique, smp_point)
            else
                set smp_last to smp_unique[length(smp_unique) - 1]
                if smp_point.x is not smp_last.x or smp_point.y is not smp_last.y then
                    set smp_unique to push(smp_unique, smp_point)
                end
            end
        end
        if length(smp_unique) <= 2 then
            give back smp_unique
        end
        set smp_result to [smp_unique[0]]
        set smp_i to 1
        while smp_i < length(smp_unique) - 1
            set smp_a to smp_result[length(smp_result) - 1]
            set smp_b to smp_unique[smp_i]
            set smp_c to smp_unique[smp_i + 1]
            set smp_same_x to smp_a.x is smp_b.x and smp_b.x is smp_c.x
            set smp_same_y to smp_a.y is smp_b.y and smp_b.y is smp_c.y
            if not smp_same_x and not smp_same_y then
                set smp_result to push(smp_result, smp_b)
            end
            set smp_i to smp_i + 1
        end
        set smp_result to push(smp_result, smp_unique[length(smp_unique) - 1])
        give back smp_result
    end

    to edge_path(f33_doc, f33_edge)
        set f33_source to find_node(f33_doc, f33_edge.source)
        set f33_target to find_node(f33_doc, f33_edge.target)
        if f33_source is nothing or f33_target is nothing then
            give back []
        end
        if f33_source.id is f33_target.id then
            set f33_right to f33_source.x + f33_source.width
            set f33_bottom to f33_source.y + f33_source.height
            set f33_center to node_center(f33_source)
            give back simplify_points([
                {x: f33_right, y: f33_center.y},
                {x: f33_right + 2, y: f33_center.y},
                {x: f33_right + 2, y: f33_bottom + 1},
                {x: f33_center.x, y: f33_bottom + 1},
                {x: f33_center.x, y: f33_bottom}
            ])
        end
        set f33_source_center to node_center(f33_source)
        set f33_target_center to node_center(f33_target)
        if f33_target.x >= f33_source.x + f33_source.width then
            set f33_start_x to f33_source.x + f33_source.width
            set f33_start_y to f33_source_center.y
            set f33_end_x to f33_target.x - 1
            set f33_end_y to f33_target_center.y
            set f33_axis to "horizontal"
        else if f33_source.x >= f33_target.x + f33_target.width then
            set f33_start_x to f33_source.x - 1
            set f33_start_y to f33_source_center.y
            set f33_end_x to f33_target.x + f33_target.width
            set f33_end_y to f33_target_center.y
            set f33_axis to "horizontal"
        else if f33_target.y >= f33_source.y + f33_source.height then
            set f33_start_x to f33_source_center.x
            set f33_start_y to f33_source.y + f33_source.height
            set f33_end_x to f33_target_center.x
            set f33_end_y to f33_target.y - 1
            set f33_axis to "vertical"
        else
            set f33_start_x to f33_source_center.x
            set f33_start_y to f33_source.y - 1
            set f33_end_x to f33_target_center.x
            set f33_end_y to f33_target.y + f33_target.height
            set f33_axis to "vertical"
        end
        if f33_axis is "horizontal" then
            set f33_middle_x to floor((f33_start_x + f33_end_x) / 2)
            give back simplify_points([
                {x: f33_start_x, y: f33_start_y},
                {x: f33_middle_x, y: f33_start_y},
                {x: f33_middle_x, y: f33_end_y},
                {x: f33_end_x, y: f33_end_y}
            ])
        end
        set f33_middle_y to floor((f33_start_y + f33_end_y) / 2)
        give back simplify_points([
            {x: f33_start_x, y: f33_start_y},
            {x: f33_start_x, y: f33_middle_y},
            {x: f33_end_x, y: f33_middle_y},
            {x: f33_end_x, y: f33_end_y}
        ])
    end

    to arrow_for(f34_points)
        if length(f34_points) < 2 then
            give back ">"
        end
        set f34_before to f34_points[length(f34_points) - 2]
        set f34_after to f34_points[length(f34_points) - 1]
        if f34_before.y is f34_after.y then
            if f34_after.x > f34_before.x then
                give back ">"
            end
            give back "<"
        end
        if f34_after.y > f34_before.y then
            give back "v"
        end
        give back "^"
    end

    to canvas_bounds(f35_doc)
        set f35_min_x to 0
        set f35_min_y to 0
        set f35_max_x to 0
        set f35_max_y to 0
        for each f35_node in f35_doc.nodes
            set f35_min_x to smaller(f35_min_x, f35_node.x)
            set f35_min_y to smaller(f35_min_y, f35_node.y)
            set f35_max_x to larger(f35_max_x, f35_node.x + f35_node.width)
            set f35_max_y to larger(f35_max_y, f35_node.y + f35_node.height)
        end
        for each f35_edge in f35_doc.edges
            for each f35_point in edge_path(f35_doc, f35_edge)
                set f35_min_x to smaller(f35_min_x, f35_point.x)
                set f35_min_y to smaller(f35_min_y, f35_point.y)
                set f35_max_x to larger(f35_max_x, f35_point.x + 1)
                set f35_max_y to larger(f35_max_y, f35_point.y + 1)
            end
        end
        set f35_offset_x to 0
        if f35_min_x < 0 then
            set f35_offset_x to -f35_min_x
        end
        set f35_offset_y to 0
        if f35_min_y < 0 then
            set f35_offset_y to -f35_min_y
        end
        set f35_width to f35_max_x + f35_offset_x + 1
        set f35_height to f35_max_y + f35_offset_y + 1
        if f35_width < 1 then
            set f35_width to 1
        end
        if f35_height < 1 then
            set f35_height to 1
        end
        give back {min_x: f35_min_x, min_y: f35_min_y, max_x: f35_max_x, max_y: f35_max_y, offset_x: f35_offset_x, offset_y: f35_offset_y, width: f35_width, height: f35_height}
    end

    // ---- ASCII rendering -------------------------------------------------
    to blank_grid(f36_width, f36_height)
        set f36_rows to []
        set f36_y to 0
        while f36_y < f36_height
            set f36_row to ""
            set f36_x to 0
            while f36_x < f36_width
                set f36_row to f36_row + " "
                set f36_x to f36_x + 1
            end
            set f36_rows to push(f36_rows, f36_row)
            set f36_y to f36_y + 1
        end
        give back f36_rows
    end

    to rows_set(f37_rows, f37_x, f37_y, f37_ch)
        if f37_y < 0 or f37_y >= length(f37_rows) then
            give back f37_rows
        end
        set f37_row to f37_rows[f37_y]
        if f37_x < 0 or f37_x >= length(f37_row) then
            give back f37_rows
        end
        set f37_updated to text.slice(f37_row, 0, f37_x) + to_text(f37_ch) + text.slice(f37_row, f37_x + 1, length(f37_row) - f37_x - 1)
        give back list_replace(f37_rows, f37_y, f37_updated)
    end

    to draw_segment(f38_rows, f38_start, f38_finish)
        if f38_start.y is f38_finish.y then
            set f38_first to smaller(f38_start.x, f38_finish.x)
            set f38_last to larger(f38_start.x, f38_finish.x)
            set f38_x to f38_first
            while f38_x <= f38_last
                set f38_rows to rows_set(f38_rows, f38_x, f38_start.y, "-")
                set f38_x to f38_x + 1
            end
            give back f38_rows
        end
        if f38_start.x is f38_finish.x then
            set f38_first to smaller(f38_start.y, f38_finish.y)
            set f38_last to larger(f38_start.y, f38_finish.y)
            set f38_y to f38_first
            while f38_y <= f38_last
                set f38_rows to rows_set(f38_rows, f38_start.x, f38_y, "|")
                set f38_y to f38_y + 1
            end
        end
        give back f38_rows
    end

    to draw_path(f39_rows, f39_points, f39_arrow)
        set f39_i to 0
        while f39_i < length(f39_points) - 1
            set f39_rows to draw_segment(f39_rows, f39_points[f39_i], f39_points[f39_i + 1])
            set f39_i to f39_i + 1
        end
        set f39_i to 1
        while f39_i < length(f39_points) - 1
            set f39_rows to rows_set(f39_rows, f39_points[f39_i].x, f39_points[f39_i].y, "+")
            set f39_i to f39_i + 1
        end
        set f39_last to f39_points[length(f39_points) - 1]
        set f39_rows to rows_set(f39_rows, f39_last.x, f39_last.y, f39_arrow)
        give back f39_rows
    end

    to draw_box(f40_rows, f40_node, f40_offset_x, f40_offset_y)
        set f40_left to f40_node.x + f40_offset_x
        set f40_top to f40_node.y + f40_offset_y
        set f40_width to f40_node.width
        set f40_height to f40_node.height
        set f40_x to 0
        while f40_x < f40_width
            set f40_edge to "-"
            if f40_x is 0 or f40_x is f40_width - 1 then
                set f40_edge to "+"
            end
            set f40_rows to rows_set(f40_rows, f40_left + f40_x, f40_top, f40_edge)
            set f40_rows to rows_set(f40_rows, f40_left + f40_x, f40_top + f40_height - 1, f40_edge)
            set f40_x to f40_x + 1
        end
        set f40_y to 1
        while f40_y < f40_height - 1
            set f40_rows to rows_set(f40_rows, f40_left, f40_top + f40_y, "|")
            set f40_rows to rows_set(f40_rows, f40_left + f40_width - 1, f40_top + f40_y, "|")
            set f40_x to 1
            while f40_x < f40_width - 1
                set f40_rows to rows_set(f40_rows, f40_left + f40_x, f40_top + f40_y, " ")
                set f40_x to f40_x + 1
            end
            set f40_y to f40_y + 1
        end
        set f40_label to center_text(f40_node.label, f40_width - 2)
        set f40_middle_y to f40_top + floor(f40_height / 2)
        set f40_x to 0
        while f40_x < f40_width - 2
            set f40_rows to rows_set(f40_rows, f40_left + 1 + f40_x, f40_middle_y, text.slice(f40_label, f40_x, 1))
            set f40_x to f40_x + 1
        end
        give back f40_rows
    end

    to render_ascii(f41_doc)
        if length(f41_doc.nodes) is 0 and length(f41_doc.edges) is 0 then
            give back ""
        end
        set f41_bounds to canvas_bounds(f41_doc)
        set f41_rows to blank_grid(f41_bounds.width, f41_bounds.height)
        for each f41_edge in f41_doc.edges
            set f41_points to edge_path(f41_doc, f41_edge)
            if length(f41_points) >= 2 then
                set f41_translated to []
                for each f41_point in f41_points
                    set f41_translated to push(f41_translated, {x: f41_point.x + f41_bounds.offset_x, y: f41_point.y + f41_bounds.offset_y})
                end
                set f41_rows to draw_path(f41_rows, f41_translated, arrow_for(f41_translated))
            end
        end
        for each f41_node in f41_doc.nodes
            set f41_rows to draw_box(f41_rows, f41_node, f41_bounds.offset_x, f41_bounds.offset_y)
        end
        set f41_lines to []
        for each f41_row in f41_rows
            set f41_lines to push(f41_lines, trim_right(f41_row))
        end
        set f41_done to no
        while length(f41_lines) > 0 and f41_done is no
            set f41_last_index to length(f41_lines) - 1
            if trim(f41_lines[f41_last_index]) is "" then
                set f41_lines to list_without_last(f41_lines)
            else
                set f41_done to yes
            end
        end
        give back text.join(f41_lines, "\n")
    end

    // ---- SVG export ------------------------------------------------------
    to escape_xml(f42_value)
        set f42_out to to_text(f42_value)
        set f42_out to text.replace(f42_out, "&", "&amp;")
        set f42_out to text.replace(f42_out, "<", "&lt;")
        set f42_out to text.replace(f42_out, ">", "&gt;")
        set f42_out to text.replace(f42_out, "\"", "&quot;")
        set f42_out to text.replace(f42_out, "'", "&apos;")
        give back f42_out
    end

    to path_midpoint(f43_points)
        if length(f43_points) is 0 then
            give back {x: 0, y: 0}
        end
        give back f43_points[floor(length(f43_points) / 2)]
    end

    to svg_point(f44_point, f44_offset_x, f44_offset_y)
        give back to_text((f44_point.x + f44_offset_x) * CELL_SIZE) + "," + to_text((f44_point.y + f44_offset_y) * CELL_SIZE)
    end

    to to_svg(f45_doc)
        set f45_bounds to canvas_bounds(f45_doc)
        set f45_width to f45_bounds.width * CELL_SIZE
        set f45_height to f45_bounds.height * CELL_SIZE
        set f45_lines to []
        set f45_lines to push(f45_lines, "<?xml version=\"1.0\" encoding=\"UTF-8\"?>")
        set f45_lines to push(f45_lines, "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"" + to_text(f45_width) + "\" height=\"" + to_text(f45_height) + "\" viewBox=\"0 0 " + to_text(f45_width) + " " + to_text(f45_height) + "\">")
        set f45_lines to push(f45_lines, "  <defs>")
        set f45_lines to push(f45_lines, "    <marker id=\"arrow\" markerWidth=\"10\" markerHeight=\"7\" refX=\"9\" refY=\"3.5\" orient=\"auto\" markerUnits=\"strokeWidth\">")
        set f45_lines to push(f45_lines, "      <polygon points=\"0 0, 10 3.5, 0 7\" fill=\"#334155\"/>")
        set f45_lines to push(f45_lines, "    </marker>")
        set f45_lines to push(f45_lines, "  </defs>")
        for each f45_edge in f45_doc.edges
            set f45_points to edge_path(f45_doc, f45_edge)
            if length(f45_points) >= 2 then
                set f45_coordinates to []
                for each f45_point in f45_points
                    set f45_coordinates to push(f45_coordinates, svg_point(f45_point, f45_bounds.offset_x, f45_bounds.offset_y))
                end
                set f45_lines to push(f45_lines, "  <polyline points=\"" + text.join(f45_coordinates, " ") + "\" fill=\"none\" stroke=\"#334155\" stroke-width=\"2\" marker-end=\"url(#arrow)\"/>")
                if f45_edge.label is not "" then
                    set f45_middle to path_midpoint(f45_points)
                    set f45_label_x to (f45_middle.x + f45_bounds.offset_x) * CELL_SIZE
                    set f45_label_y to (f45_middle.y + f45_bounds.offset_y) * CELL_SIZE - 6
                    set f45_lines to push(f45_lines, "  <text x=\"" + to_text(f45_label_x) + "\" y=\"" + to_text(f45_label_y) + "\" text-anchor=\"middle\" font-family=\"sans-serif\" font-size=\"12\" fill=\"#475569\">" + escape_xml(f45_edge.label) + "</text>")
                end
            end
        end
        for each f45_node in f45_doc.nodes
            set f45_x to (f45_node.x + f45_bounds.offset_x) * CELL_SIZE
            set f45_y to (f45_node.y + f45_bounds.offset_y) * CELL_SIZE
            set f45_box_width to f45_node.width * CELL_SIZE
            set f45_box_height to f45_node.height * CELL_SIZE
            set f45_center_x to f45_x + floor(f45_box_width / 2)
            set f45_center_y to f45_y + floor(f45_box_height / 2)
            set f45_lines to push(f45_lines, "  <rect x=\"" + to_text(f45_x) + "\" y=\"" + to_text(f45_y) + "\" width=\"" + to_text(f45_box_width) + "\" height=\"" + to_text(f45_box_height) + "\" rx=\"6\" fill=\"#eef2ff\" stroke=\"#334155\" stroke-width=\"2\"/>")
            set f45_lines to push(f45_lines, "  <text x=\"" + to_text(f45_center_x) + "\" y=\"" + to_text(f45_center_y) + "\" text-anchor=\"middle\" dominant-baseline=\"middle\" font-family=\"sans-serif\" font-size=\"14\" fill=\"#0f172a\">" + escape_xml(f45_node.label) + "</text>")
        end
        set f45_lines to push(f45_lines, "</svg>")
        give back text.join(f45_lines, "\n")
    end

    // ---- text document format -------------------------------------------
    to serialize(f46_doc)
        set f46_lines to ["title " + f46_doc.title]
        for each f46_node in f46_doc.nodes
            set f46_lines to push(f46_lines, "node " + f46_node.id + " " + to_text(f46_node.x) + " " + to_text(f46_node.y) + " " + f46_node.label)
        end
        for each f46_edge in f46_doc.edges
            set f46_lines to push(f46_lines, "edge " + f46_edge.source + " " + f46_edge.target + " " + f46_edge.label)
        end
        give back text.join(f46_lines, "\n")
    end

    to parse(f47_value)
        set f47_doc to new_document("Untitled")
        for each f47_line in text.split(to_text(f47_value), "\n")
            set f47_clean to trim(f47_line)
            if f47_clean is not "" and not starts_with(f47_clean, "#") then
                set f47_words to split_ws(f47_clean)
                if length(f47_words) > 0 then
                    set f47_keyword to lowercase(f47_words[0])
                    if f47_keyword is "title" then
                        set f47_title to join_range(f47_words, 1, length(f47_words))
                        if f47_title is not "" then
                            set f47_doc.title to f47_title
                        end
                    else if f47_keyword is "node" then
                        if length(f47_words) >= 5 then
                            set f47_doc to add_node_id(f47_doc, f47_words[1], join_range(f47_words, 4, length(f47_words)), to_int_or(f47_words[2], 0), to_int_or(f47_words[3], 0))
                        end
                    else if f47_keyword is "edge" then
                        if length(f47_words) >= 3 then
                            set f47_doc to connect(f47_doc, f47_words[1], f47_words[2], join_range(f47_words, 3, length(f47_words)))
                        end
                    end
                end
            end
        end
        give back f47_doc
    end

    // ---- file helpers ----------------------------------------------------
    to load_document(f48_path)
        if not files.exists(f48_path) then
            give back {ok: no, doc: new_document("Untitled"), error: "No such file: " + to_text(f48_path)}
        end
        set f48_raw to ""
        try
            set f48_raw to files.read(f48_path)
        catch f48_read_error
            give back {ok: no, doc: new_document("Untitled"), error: to_text(f48_read_error)}
        end
        give back {ok: yes, doc: parse(f48_raw), error: ""}
    end

    to save_document(f49_path, f49_doc)
        try
            files.write(f49_path, serialize(f49_doc))
        catch f49_write_error
            give back {ok: no, error: to_text(f49_write_error)}
        end
        give back {ok: yes, error: ""}
    end

    // ---- command line ----------------------------------------------------
    to usage()
        set f50_lines to [
            "vector_canvas - ASCII/Box diagram editor and SVG flowchart exporter",
            "",
            "Usage:",
            "  rb run src/main.rb render <diagram.txt>",
            "  rb run src/main.rb svg <diagram.txt> [out.svg]",
            "  rb run src/main.rb init <diagram.txt> [title]",
            "  rb run src/main.rb add <diagram.txt> <label> <x> <y>",
            "  rb run src/main.rb move <diagram.txt> <id> <x> <y>",
            "  rb run src/main.rb rename <diagram.txt> <id> <label>",
            "  rb run src/main.rb remove <diagram.txt> <id>",
            "  rb run src/main.rb connect <diagram.txt> <from> <to> [label]",
            "  rb run src/main.rb disconnect <diagram.txt> <edge-id>",
            "  rb run src/main.rb list <diagram.txt>",
            "  rb run src/main.rb help",
            "",
            "Diagram format:",
            "  title <title>",
            "  node <id> <x> <y> <label>",
            "  edge <from-id> <to-id> [label]"
        ]
        give back text.join(f50_lines, "\n")
    end

    to ok_result(f51_output)
        give back {ok: yes, output: f51_output, error: ""}
    end

    to error_result(f52_message)
        give back {ok: no, output: "", error: f52_message}
    end

    to list_document(f53_doc)
        set f53_lines to ["title: " + f53_doc.title]
        if length(f53_doc.nodes) is 0 and length(f53_doc.edges) is 0 then
            set f53_lines to push(f53_lines, "(empty diagram)")
        end
        for each f53_node in f53_doc.nodes
            set f53_lines to push(f53_lines, "node " + f53_node.id + " (" + to_text(f53_node.x) + "," + to_text(f53_node.y) + ") " + f53_node.label)
        end
        for each f53_edge in f53_doc.edges
            set f53_suffix to ""
            if f53_edge.label is not "" then
                set f53_suffix to " [" + f53_edge.label + "]"
            end
            set f53_lines to push(f53_lines, "edge " + f53_edge.id + ": " + f53_edge.source + " -> " + f53_edge.target + f53_suffix)
        end
        give back text.join(f53_lines, "\n")
    end

    to run(f54_arguments)
        if length(f54_arguments) is 0 then
            give back error_result("No command given.")
        end
        set f54_command to lowercase(f54_arguments[0])
        if f54_command is "help" or f54_command is "--help" or f54_command is "-h" then
            give back ok_result(usage())
        end
        if f54_command is "init" then
            if length(f54_arguments) < 2 then
                give back error_result("init needs a file path.")
            end
            set f54_title to "Untitled"
            if length(f54_arguments) > 2 then
                set f54_title to join_range(f54_arguments, 2, length(f54_arguments))
            end
            set f54_saved to save_document(f54_arguments[1], new_document(f54_title))
            if f54_saved.ok is no then
                give back error_result(f54_saved.error)
            end
            give back ok_result("Created " + f54_arguments[1])
        end
        if f54_command is "render" then
            if length(f54_arguments) < 2 then
                give back error_result("render needs a file path.")
            end
            set f54_loaded to load_document(f54_arguments[1])
            if f54_loaded.ok is no then
                give back error_result(f54_loaded.error)
            end
            give back ok_result(render_ascii(f54_loaded.doc))
        end
        if f54_command is "svg" then
            if length(f54_arguments) < 2 then
                give back error_result("svg needs a file path.")
            end
            set f54_loaded to load_document(f54_arguments[1])
            if f54_loaded.ok is no then
                give back error_result(f54_loaded.error)
            end
            set f54_markup to to_svg(f54_loaded.doc)
            if length(f54_arguments) > 2 then
                try
                    files.write(f54_arguments[2], f54_markup)
                catch f54_write_error
                    give back error_result(to_text(f54_write_error))
                end
                give back ok_result("Wrote " + f54_arguments[2])
            end
            give back ok_result(f54_markup)
        end
        if f54_command is "list" then
            if length(f54_arguments) < 2 then
                give back error_result("list needs a file path.")
            end
            set f54_loaded to load_document(f54_arguments[1])
            if f54_loaded.ok is no then
                give back error_result(f54_loaded.error)
            end
            give back ok_result(list_document(f54_loaded.doc))
        end
        if f54_command is "add" then
            if length(f54_arguments) < 5 then
                give back error_result("add needs <file> <label> <x> <y>.")
            end
            set f54_loaded to load_document(f54_arguments[1])
            if f54_loaded.ok is no then
                give back error_result(f54_loaded.error)
            end
            set f54_label to join_range(f54_arguments, 2, length(f54_arguments) - 2)
            set f54_doc to add_node(f54_loaded.doc, f54_label, f54_arguments[length(f54_arguments) - 2], f54_arguments[length(f54_arguments) - 1])
            set f54_added to f54_doc.nodes[length(f54_doc.nodes) - 1]
            set f54_saved to save_document(f54_arguments[1], f54_doc)
            if f54_saved.ok is no then
                give back error_result(f54_saved.error)
            end
            give back ok_result("Added " + f54_added.id + ": " + f54_added.label)
        end
        if f54_command is "move" then
            if length(f54_arguments) < 5 then
                give back error_result("move needs <file> <id> <x> <y>.")
            end
            set f54_loaded to load_document(f54_arguments[1])
            if f54_loaded.ok is no then
                give back error_result(f54_loaded.error)
            end
            if find_node(f54_loaded.doc, f54_arguments[2]) is nothing then
                give back error_result("Unknown node: " + f54_arguments[2])
            end
            set f54_doc to move_node(f54_loaded.doc, f54_arguments[2], f54_arguments[3], f54_arguments[4])
            set f54_saved to save_document(f54_arguments[1], f54_doc)
            if f54_saved.ok is no then
                give back error_result(f54_saved.error)
            end
            give back ok_result("Moved " + f54_arguments[2])
        end
        if f54_command is "rename" then
            if length(f54_arguments) < 4 then
                give back error_result("rename needs <file> <id> <label>.")
            end
            set f54_loaded to load_document(f54_arguments[1])
            if f54_loaded.ok is no then
                give back error_result(f54_loaded.error)
            end
            if find_node(f54_loaded.doc, f54_arguments[2]) is nothing then
                give back error_result("Unknown node: " + f54_arguments[2])
            end
            set f54_label to join_range(f54_arguments, 3, length(f54_arguments))
            set f54_doc to rename_node(f54_loaded.doc, f54_arguments[2], f54_label)
            set f54_saved to save_document(f54_arguments[1], f54_doc)
            if f54_saved.ok is no then
                give back error_result(f54_saved.error)
            end
            give back ok_result("Renamed " + f54_arguments[2])
        end
        if f54_command is "remove" then
            if length(f54_arguments) < 3 then
                give back error_result("remove needs <file> <id>.")
            end
            set f54_loaded to load_document(f54_arguments[1])
            if f54_loaded.ok is no then
                give back error_result(f54_loaded.error)
            end
            if find_node(f54_loaded.doc, f54_arguments[2]) is nothing then
                give back error_result("Unknown node: " + f54_arguments[2])
            end
            set f54_doc to remove_node(f54_loaded.doc, f54_arguments[2])
            set f54_saved to save_document(f54_arguments[1], f54_doc)
            if f54_saved.ok is no then
                give back error_result(f54_saved.error)
            end
            give back ok_result("Removed " + f54_arguments[2])
        end
        if f54_command is "connect" then
            if length(f54_arguments) < 4 then
                give back error_result("connect needs <file> <from> <to> [label].")
            end
            set f54_loaded to load_document(f54_arguments[1])
            if f54_loaded.ok is no then
                give back error_result(f54_loaded.error)
            end
            if find_node(f54_loaded.doc, f54_arguments[2]) is nothing then
                give back error_result("Unknown node: " + f54_arguments[2])
            end
            if find_node(f54_loaded.doc, f54_arguments[3]) is nothing then
                give back error_result("Unknown node: " + f54_arguments[3])
            end
            set f54_label to join_range(f54_arguments, 4, length(f54_arguments))
            set f54_doc to connect(f54_loaded.doc, f54_arguments[2], f54_arguments[3], f54_label)
            set f54_added to f54_doc.edges[length(f54_doc.edges) - 1]
            set f54_saved to save_document(f54_arguments[1], f54_doc)
            if f54_saved.ok is no then
                give back error_result(f54_saved.error)
            end
            give back ok_result("Connected " + f54_arguments[2] + " -> " + f54_arguments[3] + " as " + f54_added.id)
        end
        if f54_command is "disconnect" then
            if length(f54_arguments) < 3 then
                give back error_result("disconnect needs <file> <edge-id>.")
            end
            set f54_loaded to load_document(f54_arguments[1])
            if f54_loaded.ok is no then
                give back error_result(f54_loaded.error)
            end
            if find_edge(f54_loaded.doc, f54_arguments[2]) is nothing then
                give back error_result("Unknown edge: " + f54_arguments[2])
            end
            set f54_doc to disconnect(f54_loaded.doc, f54_arguments[2])
            set f54_saved to save_document(f54_arguments[1], f54_doc)
            if f54_saved.ok is no then
                give back error_result(f54_saved.error)
            end
            give back ok_result("Disconnected " + f54_arguments[2])
        end
        give back error_result("Unknown command: " + f54_arguments[0])
    end

    to main(f55_arguments)
        set f55_result to run(f55_arguments)
        if f55_result.ok is no then
            console.error("Error: " + f55_result.error)
            give back nothing
        end
        if f55_result.output is not "" then
            say f55_result.output
        end
        give back nothing
    end

    export all
end
