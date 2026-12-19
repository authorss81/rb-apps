module MarkdownInline

    to safe_slice(f0_value, f0_start, f0_count)
        if is_text(f0_value) is no then
            give back ""
        end
        set f0_total to length(f0_value)
        set f0_safe_start to f0_start
        if f0_safe_start < 0 then
            set f0_safe_start to 0
        end
        if f0_safe_start > f0_total then
            set f0_safe_start to f0_total
        end
        set f0_safe_count to f0_count
        if f0_safe_count < 0 then
            set f0_safe_count to 0
        end
        if f0_safe_start + f0_safe_count > f0_total then
            set f0_safe_count to f0_total - f0_safe_start
        end
        give back text.slice(f0_value, f0_safe_start, f0_safe_count)
    end

    to find_from(f1_haystack, f1_needle, f1_start)
        if is_text(f1_haystack) is no or is_text(f1_needle) is no then
            give back nothing
        end
        if f1_needle is "" then
            give back nothing
        end
        if f1_start < 0 then
            set f1_start to 0
        end
        if f1_start >= length(f1_haystack) then
            give back nothing
        end
        set f1_tail to MarkdownInline.safe_slice(f1_haystack, f1_start, length(f1_haystack) - f1_start)
        set f1_found to text.index_of(f1_tail, f1_needle)
        if f1_found is nothing then
            give back nothing
        end
        give back f1_start + f1_found
    end

    to is_escaped_at(f1_source, f1_index)
        if is_text(f1_source) is no then
            give back no
        end
        if f1_index <= 0 then
            give back no
        end
        set ie_odd to no
        set ie_i to f1_index - 1
        while ie_i >= 0 and MarkdownInline.safe_slice(f1_source, ie_i, 1) is "\\"
            if ie_odd is yes then
                set ie_odd to no
            else
                set ie_odd to yes
            end
            set ie_i to ie_i - 1
        end
        give back ie_odd
    end

    to find_unescaped(f1_haystack, f1_needle, f1_start)
        if is_text(f1_haystack) is no or is_text(f1_needle) is no then
            give back nothing
        end
        if f1_needle is "" then
            give back nothing
        end
        set fu_i to f1_start
        if fu_i < 0 then
            set fu_i to 0
        end
        while fu_i < length(f1_haystack)
            if MarkdownInline.safe_slice(f1_haystack, fu_i, length(f1_needle)) is f1_needle then
                if MarkdownInline.is_escaped_at(f1_haystack, fu_i) is no then
                    give back fu_i
                end
                set fu_i to fu_i + 1
            else
                set fu_i to fu_i + 1
            end
        end
        give back nothing
    end

    to opens_emphasis(oe_source, oe_index, oe_length)
        if is_text(oe_source) is no then
            give back no
        end
        if oe_index < 0 or oe_length <= 0 then
            give back no
        end
        set oe_next to oe_index + oe_length
        if oe_next >= length(oe_source) then
            give back no
        end
        set oe_ch to MarkdownInline.safe_slice(oe_source, oe_next, 1)
        if oe_ch is " " or oe_ch is "\t" or oe_ch is "\n" then
            give back no
        end
        give back yes
    end

    to add_text(f2_nodes, f2_buffer)
        if f2_buffer is "" then
            give back f2_nodes
        end
        give back push(f2_nodes, {type: "text", text: f2_buffer})
    end

    to backtick_run(bt_source, bt_start)
        if is_text(bt_source) is no then
            give back 0
        end
        if bt_start < 0 or bt_start >= length(bt_source) then
            give back 0
        end
        set bt_count to 0
        while bt_start + bt_count < length(bt_source) and MarkdownInline.safe_slice(bt_source, bt_start + bt_count, 1) is "`"
            set bt_count to bt_count + 1
        end
        give back bt_count
    end

    to find_code_close(bt_source, bt_start, bt_run)
        if is_text(bt_source) is no then
            give back nothing
        end
        if bt_start < 0 or bt_run <= 0 then
            give back nothing
        end
        set bt_i to bt_start
        while bt_i < length(bt_source)
            if MarkdownInline.safe_slice(bt_source, bt_i, 1) is "`" then
                set bt_count to MarkdownInline.backtick_run(bt_source, bt_i)
                if bt_count is bt_run then
                    give back bt_i
                end
                set bt_i to bt_i + bt_count
            else
                set bt_i to bt_i + 1
            end
        end
        give back nothing
    end

    to code_span_text(bt_value)
        if is_text(bt_value) is no then
            give back ""
        end
        set bt_text to text.replace(bt_value, "\n", " ")
        if starts_with(bt_text, " ") and ends_with(bt_text, " ") and trim(bt_text) is not "" then
            set bt_text to MarkdownInline.safe_slice(bt_text, 1, length(bt_text) - 2)
        end
        give back bt_text
    end

    to find_link_paren(f3_source, f3_start)
        if is_text(f3_source) is no then
            give back nothing
        end
        if f3_start < 0 then
            give back nothing
        end
        set f3_depth to 1
        set f3_i to f3_start
        while f3_i < length(f3_source)
            set f3_ch to MarkdownInline.safe_slice(f3_source, f3_i, 1)
            if f3_ch is "\\" then
                set f3_i to f3_i + 2
            else if f3_ch is "(" then
                set f3_depth to f3_depth + 1
                set f3_i to f3_i + 1
            else if f3_ch is ")" then
                set f3_depth to f3_depth - 1
                if f3_depth is 0 then
                    give back f3_i
                end
                set f3_i to f3_i + 1
            else
                set f3_i to f3_i + 1
            end
        end
        give back nothing
    end

    to parse_link(f3_source, f3_open_index, f3_image)
        if is_text(f3_source) is no or f3_open_index < 0 then
            give back {ok: no, node: nothing, next: 0}
        end
        set f3_label_end to MarkdownInline.find_unescaped(f3_source, "]", f3_open_index + 1)
        if f3_label_end is nothing then
            give back {ok: no, node: nothing, next: f3_open_index + 1}
        end
        if f3_label_end + 1 >= length(f3_source) then
            give back {ok: no, node: nothing, next: f3_open_index + 1}
        end
        if MarkdownInline.safe_slice(f3_source, f3_label_end + 1, 1) is not "(" then
            give back {ok: no, node: nothing, next: f3_open_index + 1}
        end
        set f3_url_end to MarkdownInline.find_link_paren(f3_source, f3_label_end + 2)
        if f3_url_end is nothing then
            give back {ok: no, node: nothing, next: f3_open_index + 1}
        end
        set f3_label to MarkdownInline.safe_slice(f3_source, f3_open_index + 1, f3_label_end - f3_open_index - 1)
        set f3_target to trim(MarkdownInline.safe_slice(f3_source, f3_label_end + 2, f3_url_end - f3_label_end - 2))
        set f3_location to f3_target
        set f3_title to nothing
        set f3_angle_close to nothing
        if starts_with(f3_target, "<") then
            set f3_angle_close to text.index_of(f3_target, ">")
        end
        if f3_angle_close is not nothing then
            set f3_location to MarkdownInline.safe_slice(f3_target, 1, f3_angle_close - 1)
            set f3_rest to trim(MarkdownInline.safe_slice(f3_target, f3_angle_close + 1, length(f3_target) - f3_angle_close - 1))
            if length(f3_rest) >= 2 then
                set f3_first_char to MarkdownInline.safe_slice(f3_rest, 0, 1)
                set f3_last_char to MarkdownInline.safe_slice(f3_rest, length(f3_rest) - 1, 1)
                if (f3_first_char is "\"" and f3_last_char is "\"") or (f3_first_char is "'" and f3_last_char is "'") then
                    set f3_title to MarkdownInline.safe_slice(f3_rest, 1, length(f3_rest) - 2)
                end
            end
        else
            set f3_space_at to text.index_of(f3_target, " ")
            if f3_space_at is not nothing then
                set f3_location to trim(MarkdownInline.safe_slice(f3_target, 0, f3_space_at))
                set f3_rest to trim(MarkdownInline.safe_slice(f3_target, f3_space_at + 1, length(f3_target) - f3_space_at - 1))
                if length(f3_rest) >= 2 then
                    set f3_first_char to MarkdownInline.safe_slice(f3_rest, 0, 1)
                    set f3_last_char to MarkdownInline.safe_slice(f3_rest, length(f3_rest) - 1, 1)
                    if (f3_first_char is "\"" and f3_last_char is "\"") or (f3_first_char is "'" and f3_last_char is "'") then
                        set f3_title to MarkdownInline.safe_slice(f3_rest, 1, length(f3_rest) - 2)
                    end
                end
            end
        end
        if f3_image is yes then
            set f3_alt to MarkdownInline.plain(MarkdownInline.parse_simple(f3_label))
            set f3_node to {type: "image", alt: f3_alt, src: f3_location, title: f3_title}
        else
            set f3_node to {type: "link", text: f3_label, href: f3_location, title: f3_title, children: MarkdownInline.parse_simple(f3_label)}
        end
        give back {ok: yes, node: f3_node, next: f3_url_end + 1}
    end

    to autolink_at(al_source, al_open_index)
        if is_text(al_source) is no or al_open_index < 0 then
            give back {ok: no, node: nothing, next: 0}
        end
        set al_close_index to MarkdownInline.find_from(al_source, ">", al_open_index + 1)
        if al_close_index is nothing then
            give back {ok: no, node: nothing, next: al_open_index + 1}
        end
        set al_inside to MarkdownInline.safe_slice(al_source, al_open_index + 1, al_close_index - al_open_index - 1)
        if al_inside is "" then
            give back {ok: no, node: nothing, next: al_open_index + 1}
        end
        if text.index_of(al_inside, " ") is not nothing or text.index_of(al_inside, "\t") is not nothing or text.index_of(al_inside, "\n") is not nothing then
            give back {ok: no, node: nothing, next: al_open_index + 1}
        end
        set al_lowered to lowercase(al_inside)
        if starts_with(al_lowered, "http://") or starts_with(al_lowered, "https://") then
            give back {ok: yes, node: {type: "link", text: al_inside, href: al_inside, title: nothing, children: [{type: "text", text: al_inside}]}, next: al_close_index + 1}
        end
        if starts_with(al_lowered, "mailto:") and length(al_inside) > 7 then
            set al_address to MarkdownInline.safe_slice(al_inside, 7, length(al_inside) - 7)
            give back {ok: yes, node: {type: "link", text: al_address, href: al_inside, title: nothing, children: [{type: "text", text: al_address}]}, next: al_close_index + 1}
        end
        if text.index_of(al_inside, "@") is not nothing and text.index_of(al_inside, ".") is not nothing and starts_with(al_inside, "@") is no then
            give back {ok: yes, node: {type: "link", text: al_inside, href: "mailto:" + al_inside, title: nothing, children: [{type: "text", text: al_inside}]}, next: al_close_index + 1}
        end
        give back {ok: no, node: nothing, next: al_open_index + 1}
    end

    to flush_frames(fl_frames)
        if fl_frames is nothing then
            give back []
        end
        set fl_work to fl_frames
        if length(fl_work) is 0 then
            give back []
        end
        while length(fl_work) > 1
            set fl_top_index to length(fl_work) - 1
            set fl_frame to fl_work[fl_top_index]
            set fl_frame.nodes to MarkdownInline.add_text(fl_frame.nodes, fl_frame.buffer)
            set fl_frame.buffer to ""
            set fl_parent to fl_work[fl_top_index - 1]
            if fl_frame.close is not "" then
                set fl_parent.nodes to push(fl_parent.nodes, {type: "text", text: fl_frame.close})
            end
            for each fl_child in fl_frame.nodes
                set fl_parent.nodes to push(fl_parent.nodes, fl_child)
            end
            set fl_work to MarkdownInline.set_last(MarkdownInline.drop_last(fl_work), fl_parent)
        end
        set fl_root to fl_work[0]
        set fl_root.nodes to MarkdownInline.add_text(fl_root.nodes, fl_root.buffer)
        give back fl_root.nodes
    end

    to parse(f4_source)
        if is_text(f4_source) is no then
            give back []
        end
        set ip_frames to []
        set ip_frames to push(ip_frames, {kind: "root", close: "", nodes: [], buffer: ""})
        set ip_i to 0
        set ip_total to length(f4_source)
        while ip_i < ip_total
            set ip_frame to ip_frames[length(ip_frames) - 1]
            set ip_closed to no
            if ip_frame.close is not "" then
                if MarkdownInline.safe_slice(f4_source, ip_i, length(ip_frame.close)) is ip_frame.close then
                    set ip_frame.nodes to MarkdownInline.add_text(ip_frame.nodes, ip_frame.buffer)
                    set ip_frame.buffer to ""
                    set ip_frames to MarkdownInline.drop_last(ip_frames)
                    set ip_parent to ip_frames[length(ip_frames) - 1]
                    set ip_node to {type: ip_frame.kind, children: ip_frame.nodes}
                    if ip_frame.kind is "strong_em" then
                        set ip_node to {type: "strong", children: [{type: "em", children: ip_frame.nodes}]}
                    end
                    set ip_parent.nodes to push(ip_parent.nodes, ip_node)
                    set ip_frames to MarkdownInline.set_last(ip_frames, ip_parent)
                    set ip_i to ip_i + length(ip_frame.close)
                    set ip_closed to yes
                end
            end
            if ip_closed is no then
                set ip_frame to ip_frames[length(ip_frames) - 1]
                set ip_pushed to no
                set ip_ch to MarkdownInline.safe_slice(f4_source, ip_i, 1)
                if ip_ch is "\\" then
                    if ip_i + 1 < ip_total then
                        set ip_frame.buffer to ip_frame.buffer + MarkdownInline.safe_slice(f4_source, ip_i + 1, 1)
                        set ip_i to ip_i + 2
                    else
                        set ip_frame.buffer to ip_frame.buffer + ip_ch
                        set ip_i to ip_i + 1
                    end
                else if ip_ch is "<" then
                    set ip_auto to MarkdownInline.autolink_at(f4_source, ip_i)
                    if ip_auto.ok is yes then
                        set ip_frame.nodes to MarkdownInline.add_text(ip_frame.nodes, ip_frame.buffer)
                        set ip_frame.buffer to ""
                        set ip_frame.nodes to push(ip_frame.nodes, ip_auto.node)
                        set ip_i to ip_auto.next
                    else
                        set ip_frame.buffer to ip_frame.buffer + ip_ch
                        set ip_i to ip_i + 1
                    end
                else if ip_ch is "`" then
                    set ip_run to MarkdownInline.backtick_run(f4_source, ip_i)
                    set ip_close_at to MarkdownInline.find_code_close(f4_source, ip_i + ip_run, ip_run)
                    if ip_close_at is nothing then
                        set ip_frame.buffer to ip_frame.buffer + MarkdownInline.safe_slice(f4_source, ip_i, ip_run)
                        set ip_i to ip_i + ip_run
                    else
                        set ip_code_text to MarkdownInline.safe_slice(f4_source, ip_i + ip_run, ip_close_at - ip_i - ip_run)
                        set ip_frame.nodes to MarkdownInline.add_text(ip_frame.nodes, ip_frame.buffer)
                        set ip_frame.buffer to ""
                        set ip_frame.nodes to push(ip_frame.nodes, {type: "code", text: MarkdownInline.code_span_text(ip_code_text)})
                        set ip_i to ip_close_at + ip_run
                    end
                else if ip_ch is "!" and ip_i + 1 < ip_total and MarkdownInline.safe_slice(f4_source, ip_i + 1, 1) is "[" then
                    set ip_parsed to MarkdownInline.parse_link(f4_source, ip_i + 1, yes)
                    if ip_parsed.ok is yes then
                        set ip_frame.nodes to MarkdownInline.add_text(ip_frame.nodes, ip_frame.buffer)
                        set ip_frame.buffer to ""
                        set ip_frame.nodes to push(ip_frame.nodes, ip_parsed.node)
                        set ip_i to ip_parsed.next
                    else
                        set ip_frame.buffer to ip_frame.buffer + ip_ch
                        set ip_i to ip_i + 1
                    end
                else if ip_ch is "[" then
                    set ip_parsed to MarkdownInline.parse_link(f4_source, ip_i, no)
                    if ip_parsed.ok is yes then
                        set ip_frame.nodes to MarkdownInline.add_text(ip_frame.nodes, ip_frame.buffer)
                        set ip_frame.buffer to ""
                        set ip_frame.nodes to push(ip_frame.nodes, ip_parsed.node)
                        set ip_i to ip_parsed.next
                    else
                        set ip_frame.buffer to ip_frame.buffer + ip_ch
                        set ip_i to ip_i + 1
                    end
                else if MarkdownInline.safe_slice(f4_source, ip_i, 2) is "~~" then
                    set ip_strike_close to MarkdownInline.find_unescaped(f4_source, "~~", ip_i + 2)
                    if ip_strike_close is nothing or ip_strike_close is ip_i + 2 or MarkdownInline.opens_emphasis(f4_source, ip_i, 2) is no then
                        set ip_frame.buffer to ip_frame.buffer + "~~"
                        set ip_i to ip_i + 2
                    else
                        set ip_frame.nodes to MarkdownInline.add_text(ip_frame.nodes, ip_frame.buffer)
                        set ip_frame.buffer to ""
                        set ip_frames to MarkdownInline.set_last(ip_frames, ip_frame)
                        set ip_frames to push(ip_frames, {kind: "del", close: "~~", nodes: [], buffer: ""})
                        set ip_i to ip_i + 2
                        set ip_pushed to yes
                    end
                else if MarkdownInline.safe_slice(f4_source, ip_i, 3) is "***" then
                    set ip_close_at to MarkdownInline.find_unescaped(f4_source, "***", ip_i + 3)
                    if ip_close_at is nothing or ip_close_at is ip_i + 3 or MarkdownInline.opens_emphasis(f4_source, ip_i, 3) is no then
                        set ip_frame.buffer to ip_frame.buffer + "***"
                        set ip_i to ip_i + 3
                    else
                        set ip_frame.nodes to MarkdownInline.add_text(ip_frame.nodes, ip_frame.buffer)
                        set ip_frame.buffer to ""
                        set ip_frames to MarkdownInline.set_last(ip_frames, ip_frame)
                        set ip_frames to push(ip_frames, {kind: "strong_em", close: "***", nodes: [], buffer: ""})
                        set ip_i to ip_i + 3
                        set ip_pushed to yes
                    end
                else if MarkdownInline.safe_slice(f4_source, ip_i, 2) is "**" then
                    set ip_close_at to MarkdownInline.find_unescaped(f4_source, "**", ip_i + 2)
                    if ip_close_at is nothing or ip_close_at is ip_i + 2 or MarkdownInline.opens_emphasis(f4_source, ip_i, 2) is no then
                        set ip_frame.buffer to ip_frame.buffer + "**"
                        set ip_i to ip_i + 2
                    else
                        set ip_frame.nodes to MarkdownInline.add_text(ip_frame.nodes, ip_frame.buffer)
                        set ip_frame.buffer to ""
                        set ip_frames to MarkdownInline.set_last(ip_frames, ip_frame)
                        set ip_frames to push(ip_frames, {kind: "strong", close: "**", nodes: [], buffer: ""})
                        set ip_i to ip_i + 2
                        set ip_pushed to yes
                    end
                else if ip_ch is "*" or ip_ch is "_" then
                    set ip_close_at to MarkdownInline.find_unescaped(f4_source, ip_ch, ip_i + 1)
                    if ip_close_at is nothing or ip_close_at is ip_i + 1 or MarkdownInline.opens_emphasis(f4_source, ip_i, 1) is no then
                        set ip_frame.buffer to ip_frame.buffer + ip_ch
                        set ip_i to ip_i + 1
                    else
                        set ip_frame.nodes to MarkdownInline.add_text(ip_frame.nodes, ip_frame.buffer)
                        set ip_frame.buffer to ""
                        set ip_frames to MarkdownInline.set_last(ip_frames, ip_frame)
                        set ip_frames to push(ip_frames, {kind: "em", close: ip_ch, nodes: [], buffer: ""})
                        set ip_i to ip_i + 1
                        set ip_pushed to yes
                    end
                else
                    set ip_frame.buffer to ip_frame.buffer + ip_ch
                    set ip_i to ip_i + 1
                end
                if ip_pushed is no then
                    set ip_frames to MarkdownInline.set_last(ip_frames, ip_frame)
                end
            end
        end
        give back MarkdownInline.flush_frames(ip_frames)
    end

    to parse_simple(is_source)
        if is_text(is_source) is no then
            give back []
        end
        set is_frames to []
        set is_frames to push(is_frames, {kind: "root", close: "", nodes: [], buffer: ""})
        set is_i to 0
        set is_total to length(is_source)
        while is_i < is_total
            set is_frame to is_frames[length(is_frames) - 1]
            set is_closed to no
            if is_frame.close is not "" then
                if MarkdownInline.safe_slice(is_source, is_i, length(is_frame.close)) is is_frame.close then
                    set is_frame.nodes to MarkdownInline.add_text(is_frame.nodes, is_frame.buffer)
                    set is_frame.buffer to ""
                    set is_frames to MarkdownInline.drop_last(is_frames)
                    set is_parent to is_frames[length(is_frames) - 1]
                    set is_node to {type: is_frame.kind, children: is_frame.nodes}
                    if is_frame.kind is "strong_em" then
                        set is_node to {type: "strong", children: [{type: "em", children: is_frame.nodes}]}
                    end
                    set is_parent.nodes to push(is_parent.nodes, is_node)
                    set is_frames to MarkdownInline.set_last(is_frames, is_parent)
                    set is_i to is_i + length(is_frame.close)
                    set is_closed to yes
                end
            end
            if is_closed is no then
                set is_frame to is_frames[length(is_frames) - 1]
                set is_pushed to no
                set is_ch to MarkdownInline.safe_slice(is_source, is_i, 1)
                if is_ch is "\\" then
                    if is_i + 1 < is_total then
                        set is_frame.buffer to is_frame.buffer + MarkdownInline.safe_slice(is_source, is_i + 1, 1)
                        set is_i to is_i + 2
                    else
                        set is_frame.buffer to is_frame.buffer + is_ch
                        set is_i to is_i + 1
                    end
                else if is_ch is "<" then
                    set is_auto to MarkdownInline.autolink_at(is_source, is_i)
                    if is_auto.ok is yes then
                        set is_frame.nodes to MarkdownInline.add_text(is_frame.nodes, is_frame.buffer)
                        set is_frame.buffer to ""
                        set is_frame.nodes to push(is_frame.nodes, is_auto.node)
                        set is_i to is_auto.next
                    else
                        set is_frame.buffer to is_frame.buffer + is_ch
                        set is_i to is_i + 1
                    end
                else if is_ch is "`" then
                    set is_run to MarkdownInline.backtick_run(is_source, is_i)
                    set is_close_at to MarkdownInline.find_code_close(is_source, is_i + is_run, is_run)
                    if is_close_at is nothing then
                        set is_frame.buffer to is_frame.buffer + MarkdownInline.safe_slice(is_source, is_i, is_run)
                        set is_i to is_i + is_run
                    else
                        set is_code_text to MarkdownInline.safe_slice(is_source, is_i + is_run, is_close_at - is_i - is_run)
                        set is_frame.nodes to MarkdownInline.add_text(is_frame.nodes, is_frame.buffer)
                        set is_frame.buffer to ""
                        set is_frame.nodes to push(is_frame.nodes, {type: "code", text: MarkdownInline.code_span_text(is_code_text)})
                        set is_i to is_close_at + is_run
                    end
                else if MarkdownInline.safe_slice(is_source, is_i, 2) is "~~" then
                    set is_strike_close to MarkdownInline.find_unescaped(is_source, "~~", is_i + 2)
                    if is_strike_close is nothing or is_strike_close is is_i + 2 or MarkdownInline.opens_emphasis(is_source, is_i, 2) is no then
                        set is_frame.buffer to is_frame.buffer + "~~"
                        set is_i to is_i + 2
                    else
                        set is_frame.nodes to MarkdownInline.add_text(is_frame.nodes, is_frame.buffer)
                        set is_frame.buffer to ""
                        set is_frames to MarkdownInline.set_last(is_frames, is_frame)
                        set is_frames to push(is_frames, {kind: "del", close: "~~", nodes: [], buffer: ""})
                        set is_i to is_i + 2
                        set is_pushed to yes
                    end
                else if MarkdownInline.safe_slice(is_source, is_i, 3) is "***" then
                    set is_close_at to MarkdownInline.find_unescaped(is_source, "***", is_i + 3)
                    if is_close_at is nothing or is_close_at is is_i + 3 or MarkdownInline.opens_emphasis(is_source, is_i, 3) is no then
                        set is_frame.buffer to is_frame.buffer + "***"
                        set is_i to is_i + 3
                    else
                        set is_frame.nodes to MarkdownInline.add_text(is_frame.nodes, is_frame.buffer)
                        set is_frame.buffer to ""
                        set is_frames to MarkdownInline.set_last(is_frames, is_frame)
                        set is_frames to push(is_frames, {kind: "strong_em", close: "***", nodes: [], buffer: ""})
                        set is_i to is_i + 3
                        set is_pushed to yes
                    end
                else if MarkdownInline.safe_slice(is_source, is_i, 2) is "**" then
                    set is_close_at to MarkdownInline.find_unescaped(is_source, "**", is_i + 2)
                    if is_close_at is nothing or is_close_at is is_i + 2 or MarkdownInline.opens_emphasis(is_source, is_i, 2) is no then
                        set is_frame.buffer to is_frame.buffer + "**"
                        set is_i to is_i + 2
                    else
                        set is_frame.nodes to MarkdownInline.add_text(is_frame.nodes, is_frame.buffer)
                        set is_frame.buffer to ""
                        set is_frames to MarkdownInline.set_last(is_frames, is_frame)
                        set is_frames to push(is_frames, {kind: "strong", close: "**", nodes: [], buffer: ""})
                        set is_i to is_i + 2
                        set is_pushed to yes
                    end
                else if is_ch is "*" or is_ch is "_" then
                    set is_close_at to MarkdownInline.find_unescaped(is_source, is_ch, is_i + 1)
                    if is_close_at is nothing or is_close_at is is_i + 1 or MarkdownInline.opens_emphasis(is_source, is_i, 1) is no then
                        set is_frame.buffer to is_frame.buffer + is_ch
                        set is_i to is_i + 1
                    else
                        set is_frame.nodes to MarkdownInline.add_text(is_frame.nodes, is_frame.buffer)
                        set is_frame.buffer to ""
                        set is_frames to MarkdownInline.set_last(is_frames, is_frame)
                        set is_frames to push(is_frames, {kind: "em", close: is_ch, nodes: [], buffer: ""})
                        set is_i to is_i + 1
                        set is_pushed to yes
                    end
                else
                    set is_frame.buffer to is_frame.buffer + is_ch
                    set is_i to is_i + 1
                end
                if is_pushed is no then
                    set is_frames to MarkdownInline.set_last(is_frames, is_frame)
                end
            end
        end
        give back MarkdownInline.flush_frames(is_frames)
    end

    to escape_html(f5_value)
        set f5_escaped to text.replace(to_text(f5_value), "&", "&amp;")
        set f5_escaped to text.replace(f5_escaped, "<", "&lt;")
        set f5_escaped to text.replace(f5_escaped, ">", "&gt;")
        set f5_escaped to text.replace(f5_escaped, "\"", "&quot;")
        set f5_escaped to text.replace(f5_escaped, "'", "&#39;")
        give back f5_escaped
    end


    to set_last(items, value)
        if items is nothing then
            give back [value]
        end
        set sl_output to []
        set sl_i to 0
        while sl_i < length(items) - 1
            set sl_output to push(sl_output, items[sl_i])
            set sl_i to sl_i + 1
        end
        set sl_output to push(sl_output, value)
        give back sl_output
    end

    to drop_last(items)
        if items is nothing then
            give back []
        end
        set id_output to []
        set id_i to 0
        while id_i < length(items) - 1
            set id_output to push(id_output, items[id_i])
            set id_i to id_i + 1
        end
        give back id_output
    end

    to push_children(work, children)
        if work is nothing then
            set work to []
        end
        if children is nothing then
            give back work
        end
        set ic_i to length(children) - 1
        while ic_i >= 0
            set work to push(work, {kind: "node", node: children[ic_i]})
            set ic_i to ic_i - 1
        end
        give back work
    end

    to url_scheme(us_value)
        if is_text(us_value) is no then
            give back ""
        end
        set us_scheme to ""
        set us_i to 0
        while us_i < length(us_value)
            set us_ch to MarkdownInline.safe_slice(us_value, us_i, 1)
            if us_ch is ":" then
                give back lowercase(us_scheme)
            end
            if us_ch is " " or us_ch is "\t" or us_ch is "\n" or us_ch is "\r" then
                set us_i to us_i + 1
            else if text.index_of("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789+-.", us_ch) is nothing then
                give back ""
            else
                set us_scheme to us_scheme + us_ch
                set us_i to us_i + 1
            end
        end
        give back ""
    end

    to safe_url(su_value)
        if is_text(su_value) is no then
            give back ""
        end
        set su_trimmed to trim(su_value)
        set su_scheme to MarkdownInline.url_scheme(su_trimmed)
        if su_scheme is "" or su_scheme is "http" or su_scheme is "https" or su_scheme is "mailto" or su_scheme is "ftp" or su_scheme is "tel" then
            give back su_trimmed
        end
        give back "#"
    end

    to render(f6_nodes)
        if f6_nodes is nothing then
            give back ""
        end
        set ir_work to []
        set ir_i to length(f6_nodes) - 1
        while ir_i >= 0
            set ir_work to push(ir_work, {kind: "node", node: f6_nodes[ir_i]})
            set ir_i to ir_i - 1
        end
        set ir_output to ""
        while length(ir_work) > 0
            set ir_item to ir_work[length(ir_work) - 1]
            set ir_work to MarkdownInline.drop_last(ir_work)
            if ir_item.kind is "html" then
                set ir_output to ir_output + ir_item.value
            else
                set ir_node to ir_item.node
                if ir_node.type is "text" then
                    set ir_output to ir_output + MarkdownInline.escape_html(ir_node.text)
                else if ir_node.type is "strong" then
                    set ir_output to ir_output + "<strong>"
                    set ir_work to push(ir_work, {kind: "html", value: "</strong>"})
                    set ir_work to MarkdownInline.push_children(ir_work, ir_node.children)
                else if ir_node.type is "em" then
                    set ir_output to ir_output + "<em>"
                    set ir_work to push(ir_work, {kind: "html", value: "</em>"})
                    set ir_work to MarkdownInline.push_children(ir_work, ir_node.children)
                else if ir_node.type is "del" then
                    set ir_output to ir_output + "<del>"
                    set ir_work to push(ir_work, {kind: "html", value: "</del>"})
                    set ir_work to MarkdownInline.push_children(ir_work, ir_node.children)
                else if ir_node.type is "code" then
                    set ir_output to ir_output + "<code>" + MarkdownInline.escape_html(ir_node.text) + "</code>"
                else if ir_node.type is "link" then
                    set ir_output to ir_output + "<a href=\"" + MarkdownInline.escape_html(MarkdownInline.safe_url(ir_node.href)) + "\""
                    if ir_node.title is not nothing then
                        set ir_output to ir_output + " title=\"" + MarkdownInline.escape_html(ir_node.title) + "\""
                    end
                    set ir_output to ir_output + ">"
                    set ir_work to push(ir_work, {kind: "html", value: "</a>"})
                    set ir_work to MarkdownInline.push_children(ir_work, ir_node.children)
                else if ir_node.type is "image" then
                    set ir_output to ir_output + "<img src=\"" + MarkdownInline.escape_html(MarkdownInline.safe_url(ir_node.src)) + "\" alt=\"" + MarkdownInline.escape_html(ir_node.alt) + "\""
                    if ir_node.title is not nothing then
                        set ir_output to ir_output + " title=\"" + MarkdownInline.escape_html(ir_node.title) + "\""
                    end
                    set ir_output to ir_output + ">"
                end
            end
        end
        give back ir_output
    end

    to plain(f7_nodes)
        if f7_nodes is nothing then
            give back ""
        end
        set il_work to []
        set il_i to length(f7_nodes) - 1
        while il_i >= 0
            set il_work to push(il_work, {kind: "node", node: f7_nodes[il_i]})
            set il_i to il_i - 1
        end
        set il_output to ""
        while length(il_work) > 0
            set il_item to il_work[length(il_work) - 1]
            set il_work to MarkdownInline.drop_last(il_work)
            set il_node to il_item.node
            if il_node.type is "text" then
                set il_output to il_output + il_node.text
            else if il_node.type is "strong" then
                set il_work to MarkdownInline.push_children(il_work, il_node.children)
            else if il_node.type is "em" then
                set il_work to MarkdownInline.push_children(il_work, il_node.children)
            else if il_node.type is "del" then
                set il_work to MarkdownInline.push_children(il_work, il_node.children)
            else if il_node.type is "code" then
                set il_output to il_output + il_node.text
            else if il_node.type is "link" then
                set il_work to MarkdownInline.push_children(il_work, il_node.children)
            else if il_node.type is "image" then
                set il_output to il_output + il_node.alt
            end
        end
        give back il_output
    end

    export all
end
