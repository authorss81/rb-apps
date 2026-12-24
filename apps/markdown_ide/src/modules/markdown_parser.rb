
module MarkdownParser

    to safe_slice(f0_value, f0_start, f0_count)
        import MarkdownInline
        if is_text(f0_value) is no then
            give back ""
        end
        if is_number(f0_start) is no or is_number(f0_count) is no then
            give back ""
        end
        if f0_start is not f0_start or f0_count is not f0_count then
            give back ""
        end
        set f0_total to length(f0_value)
        set f0_safe_start to 0
        if f0_start > f0_total then
            set f0_safe_start to f0_total
        else if f0_start > 0 then
            set f0_safe_start to floor(f0_start)
        end
        set f0_safe_count to f0_total
        if f0_count > f0_total then
            set f0_safe_count to f0_total
        else if f0_count > 0 then
            set f0_safe_count to floor(f0_count)
        else
            set f0_safe_count to 0
        end
        if f0_safe_start + f0_safe_count > f0_total then
            set f0_safe_count to f0_total - f0_safe_start
        end
        give back text.slice(f0_value, f0_safe_start, f0_safe_count)
    end

    to normalize(f1_value)
        import MarkdownInline
        if is_text(f1_value) is no then
            give back ""
        end
        set f1_normalized to text.replace(f1_value, "\r\n", "\n")
        set f1_normalized to text.replace(f1_normalized, "\r", "\n")
        give back f1_normalized
    end

    to trim_left(f2_value)
        import MarkdownInline
        if is_text(f2_value) is no then
            give back ""
        end
        set f2_i to 0
        while f2_i < length(f2_value)
            set f2_ch to MarkdownParser.safe_slice(f2_value, f2_i, 1)
            if f2_ch is " " or f2_ch is "\t" then
                set f2_i to f2_i + 1
            else
                break
            end
        end
        give back MarkdownParser.safe_slice(f2_value, f2_i, length(f2_value) - f2_i)
    end

    to trim_right(f3_value)
        import MarkdownInline
        if is_text(f3_value) is no then
            give back ""
        end
        set f3_i to length(f3_value)
        while f3_i > 0
            set f3_ch to MarkdownParser.safe_slice(f3_value, f3_i - 1, 1)
            if f3_ch is " " or f3_ch is "\t" then
                set f3_i to f3_i - 1
            else
                break
            end
        end
        give back MarkdownParser.safe_slice(f3_value, 0, f3_i)
    end

    to is_blank(f4_value)
        import MarkdownInline
        if is_text(f4_value) is no then
            give back yes
        end
        give back trim(f4_value) is ""
    end

    to starts_with_whitespace(f5_value)
        import MarkdownInline
        if is_text(f5_value) is no then
            give back no
        end
        if length(f5_value) is 0 then
            give back no
        end
        set f5_ch to MarkdownParser.safe_slice(f5_value, 0, 1)
        give back f5_ch is " " or f5_ch is "\t"
    end

    to heading_info(f6_value)
        import MarkdownInline
        set f6_clean to MarkdownParser.trim_left(f6_value)
        set f6_count to 0
        while f6_count < length(f6_clean) and MarkdownParser.safe_slice(f6_clean, f6_count, 1) is "#"
            set f6_count to f6_count + 1
        end
        if f6_count is 0 or f6_count > 6 then
            give back {ok: no, level: 0, text: ""}
        end
        if f6_count < length(f6_clean) then
            set f6_next_char to MarkdownParser.safe_slice(f6_clean, f6_count, 1)
            if f6_next_char is not " " and f6_next_char is not "\t" then
                give back {ok: no, level: 0, text: ""}
            end
        end
        set f6_body to trim(MarkdownParser.safe_slice(f6_clean, f6_count, length(f6_clean) - f6_count))
        while ends_with(f6_body, "#")
            set f6_run to 0
            set f6_scan to length(f6_body) - 1
            while f6_scan >= 0 and MarkdownParser.safe_slice(f6_body, f6_scan, 1) is "#"
                set f6_run to f6_run + 1
                set f6_scan to f6_scan - 1
            end
            if f6_run is length(f6_body) then
                set f6_body to ""
                break
            end
            set f6_previous to MarkdownParser.safe_slice(f6_body, length(f6_body) - f6_run - 1, 1)
            if f6_previous is " " or f6_previous is "\t" then
                set f6_body to MarkdownParser.trim_right(MarkdownParser.safe_slice(f6_body, 0, length(f6_body) - f6_run))
            else
                break
            end
        end
        give back {ok: yes, level: f6_count, text: f6_body}
    end

    to compact(f7_value)
        import MarkdownInline
        if is_text(f7_value) is no then
            give back ""
        end
        set f7_output to ""
        set f7_i to 0
        while f7_i < length(f7_value)
            set f7_ch to MarkdownParser.safe_slice(f7_value, f7_i, 1)
            if f7_ch is not " " and f7_ch is not "\t" then
                set f7_output to f7_output + f7_ch
            end
            set f7_i to f7_i + 1
        end
        give back f7_output
    end

    to thematic_break(f8_value)
        import MarkdownInline
        set f8_clean to MarkdownParser.compact(f8_value)
        if length(f8_clean) < 3 then
            give back no
        end
        set f8_first_char to MarkdownParser.safe_slice(f8_clean, 0, 1)
        if f8_first_char is not "-" and f8_first_char is not "*" and f8_first_char is not "_" then
            give back no
        end
        set f8_i to 1
        while f8_i < length(f8_clean)
            if MarkdownParser.safe_slice(f8_clean, f8_i, 1) is not f8_first_char then
                give back no
            end
            set f8_i to f8_i + 1
        end
        give back yes
    end

    to setext_level(f9_value)
        import MarkdownInline
        set f9_clean to MarkdownParser.compact(f9_value)
        if length(f9_clean) is 0 then
            give back 0
        end
        set f9_first_char to MarkdownParser.safe_slice(f9_clean, 0, 1)
        if f9_first_char is not "=" and f9_first_char is not "-" then
            give back 0
        end
        set f9_i to 1
        while f9_i < length(f9_clean)
            if MarkdownParser.safe_slice(f9_clean, f9_i, 1) is not f9_first_char then
                give back 0
            end
            set f9_i to f9_i + 1
        end
        if f9_first_char is "=" then
            give back 1
        end
        give back 2
    end

    to fence_info(f10_value)
        import MarkdownInline
        set f10_clean to MarkdownParser.trim_left(f10_value)
        if length(f10_clean) < 3 then
            give back {ok: no, marker: "", char: "", length: 0, language: ""}
        end
        set f10_char to MarkdownParser.safe_slice(f10_clean, 0, 1)
        if f10_char is not "`" and f10_char is not "~" then
            give back {ok: no, marker: "", char: "", length: 0, language: ""}
        end
        set f10_count to 0
        while f10_count < length(f10_clean) and MarkdownParser.safe_slice(f10_clean, f10_count, 1) is f10_char
            set f10_count to f10_count + 1
        end
        if f10_count < 3 then
            give back {ok: no, marker: "", char: "", length: 0, language: ""}
        end
        set f10_rest to MarkdownParser.safe_slice(f10_clean, f10_count, length(f10_clean) - f10_count)
        if f10_char is "`" and text.index_of(f10_rest, "`") is not nothing then
            give back {ok: no, marker: "", char: "", length: 0, language: ""}
        end
        set f10_marker to MarkdownParser.safe_slice(f10_clean, 0, f10_count)
        set f10_language to trim(f10_rest)
        give back {ok: yes, marker: f10_marker, char: f10_char, length: f10_count, language: f10_language}
    end

    to is_fence_close(f11_value, f11_marker)
        import MarkdownInline
        set f11_clean to MarkdownParser.trim_left(f11_value)
        if length(f11_clean) is 0 or length(f11_marker) is 0 then
            give back no
        end
        set f11_char to MarkdownParser.safe_slice(f11_marker, 0, 1)
        if MarkdownParser.safe_slice(f11_clean, 0, 1) is not f11_char then
            give back no
        end
        set f11_count to 0
        while f11_count < length(f11_clean) and MarkdownParser.safe_slice(f11_clean, f11_count, 1) is f11_char
            set f11_count to f11_count + 1
        end
        if f11_count < length(f11_marker) then
            give back no
        end
        set f11_rest to trim(MarkdownParser.safe_slice(f11_clean, f11_count, length(f11_clean) - f11_count))
        give back f11_rest is ""
    end

    to blockquote_info(f12_value)
        import MarkdownInline
        set f12_clean to MarkdownParser.trim_left(f12_value)
        if length(f12_clean) is 0 then
            give back {ok: no, text: ""}
        end
        if MarkdownParser.safe_slice(f12_clean, 0, 1) is not ">" then
            give back {ok: no, text: ""}
        end
        set f12_body to MarkdownParser.safe_slice(f12_clean, 1, length(f12_clean) - 1)
        if starts_with(f12_body, " ") or starts_with(f12_body, "\t") then
            set f12_body to MarkdownParser.safe_slice(f12_body, 1, length(f12_body) - 1)
        end
        give back {ok: yes, text: f12_body}
    end

    to list_info(f13_value)
        import MarkdownInline
        set f13_clean to MarkdownParser.trim_left(f13_value)
        if length(f13_clean) is 0 then
            give back {ok: no, ordered: no, start: 1, text: ""}
        end
        set f13_first_char to MarkdownParser.safe_slice(f13_clean, 0, 1)
        if f13_first_char is "-" or f13_first_char is "*" or f13_first_char is "+" then
            if length(f13_clean) > 1 then
                set f13_next_char to MarkdownParser.safe_slice(f13_clean, 1, 1)
                if f13_next_char is " " or f13_next_char is "\t" then
                    set f13_body to trim(MarkdownParser.safe_slice(f13_clean, 1, length(f13_clean) - 1))
                    give back {ok: yes, ordered: no, start: 1, text: f13_body}
                end
            end
            give back {ok: no, ordered: no, start: 1, text: ""}
        end
        set f13_digits to ""
        set f13_i to 0
        while f13_i < length(f13_clean)
            set f13_ch to MarkdownParser.safe_slice(f13_clean, f13_i, 1)
            if f13_ch is "0" or f13_ch is "1" or f13_ch is "2" or f13_ch is "3" or f13_ch is "4" or f13_ch is "5" or f13_ch is "6" or f13_ch is "7" or f13_ch is "8" or f13_ch is "9" then
                set f13_digits to f13_digits + f13_ch
                set f13_i to f13_i + 1
            else
                break
            end
        end
        if f13_digits is "" then
            give back {ok: no, ordered: no, start: 1, text: ""}
        end
        if length(f13_digits) > 9 then
            give back {ok: no, ordered: no, start: 1, text: ""}
        end
        if f13_i >= length(f13_clean) then
            give back {ok: no, ordered: no, start: 1, text: ""}
        end
        set f13_delimiter to MarkdownParser.safe_slice(f13_clean, f13_i, 1)
        if f13_delimiter is not "." and f13_delimiter is not ")" then
            give back {ok: no, ordered: no, start: 1, text: ""}
        end
        if f13_i + 1 < length(f13_clean) then
            set f13_next_char to MarkdownParser.safe_slice(f13_clean, f13_i + 1, 1)
            if f13_next_char is not " " and f13_next_char is not "\t" then
                give back {ok: no, ordered: no, start: 1, text: ""}
            end
        end
        set f13_start_number to 1
        try
            set f13_start_number to to_number(f13_digits)
        catch error
            set f13_start_number to 1
        end
        set f13_body to ""
        if f13_i + 1 < length(f13_clean) then
            set f13_body to trim(MarkdownParser.safe_slice(f13_clean, f13_i + 1, length(f13_clean) - f13_i - 1))
        end
        give back {ok: yes, ordered: yes, start: f13_start_number, text: f13_body}
    end

    to list_without_first(f13_items)
        import MarkdownInline
        set f13_output to []
        set f13_i to 1
        while f13_i < length(f13_items)
            set f13_output to push(f13_output, f13_items[f13_i])
            set f13_i to f13_i + 1
        end
        give back f13_output
    end

    to list_without_last(f14_items)
        import MarkdownInline
        set f14_output to []
        set f14_i to 0
        while f14_i < length(f14_items) - 1
            set f14_output to push(f14_output, f14_items[f14_i])
            set f14_i to f14_i + 1
        end
        give back f14_output
    end

    to table_split_row(t15_value)
        import MarkdownInline
        if is_text(t15_value) is no then
            give back {ok: no, cells: []}
        end
        set t15_clean to trim(t15_value)
        if t15_clean is "" then
            give back {ok: no, cells: []}
        end
        set t15_cells to []
        set t15_buffer to ""
        set t15_i to 0
        while t15_i < length(t15_clean)
            set t15_ch to MarkdownParser.safe_slice(t15_clean, t15_i, 1)
            if t15_ch is "\\" and t15_i + 1 < length(t15_clean) and MarkdownParser.safe_slice(t15_clean, t15_i + 1, 1) is "|" then
                set t15_buffer to t15_buffer + "|"
                set t15_i to t15_i + 2
            else if t15_ch is "|" then
                set t15_cells to push(t15_cells, trim(t15_buffer))
                set t15_buffer to ""
                set t15_i to t15_i + 1
            else
                set t15_buffer to t15_buffer + t15_ch
                set t15_i to t15_i + 1
            end
        end
        set t15_cells to push(t15_cells, trim(t15_buffer))
        if starts_with(t15_clean, "|") and length(t15_cells) > 0 and t15_cells[0] is "" then
            set t15_cells to MarkdownParser.list_without_first(t15_cells)
        end
        if ends_with(t15_clean, "|") and length(t15_cells) > 0 and t15_cells[length(t15_cells) - 1] is "" then
            set t15_cells to MarkdownParser.list_without_last(t15_cells)
        end
        if length(t15_cells) is 0 then
            give back {ok: no, cells: []}
        end
        give back {ok: yes, cells: t15_cells}
    end

    to table_align_cell(t16_value)
        import MarkdownInline
        if is_text(t16_value) is no then
            give back nothing
        end
        set t16_clean to trim(t16_value)
        if length(t16_clean) < 1 then
            give back nothing
        end
        set t16_left to no
        set t16_right to no
        set t16_start to 0
        set t16_end to length(t16_clean)
        if MarkdownParser.safe_slice(t16_clean, 0, 1) is ":" then
            set t16_left to yes
            set t16_start to 1
        end
        if t16_end > t16_start and MarkdownParser.safe_slice(t16_clean, t16_end - 1, 1) is ":" then
            set t16_right to yes
            set t16_end to t16_end - 1
        end
        if t16_end - t16_start < 1 then
            give back nothing
        end
        set t16_i to t16_start
        while t16_i < t16_end
            if MarkdownParser.safe_slice(t16_clean, t16_i, 1) is not "-" then
                give back nothing
            end
            set t16_i to t16_i + 1
        end
        if t16_left is yes and t16_right is yes then
            give back "center"
        end
        if t16_left is yes then
            give back "left"
        end
        if t16_right is yes then
            give back "right"
        end
        give back ""
    end

    to table_delimiter(t17_value)
        import MarkdownInline
        set t17_parts to MarkdownParser.table_split_row(t17_value)
        if t17_parts.ok is no then
            give back {ok: no, aligns: []}
        end
        set t17_aligns to []
        for each t17_cell in t17_parts.cells
            set t17_align to MarkdownParser.table_align_cell(t17_cell)
            if t17_align is nothing then
                give back {ok: no, aligns: []}
            end
            set t17_aligns to push(t17_aligns, t17_align)
        end
        give back {ok: yes, aligns: t17_aligns}
    end

    to table_line_candidate(t18_value)
        import MarkdownInline
        if is_text(t18_value) is no then
            give back no
        end
        give back text.index_of(t18_value, "|") is not nothing
    end

    to table_pad_cells(t19_cells, t19_count)
        import MarkdownInline
        if t19_cells is nothing then
            set t19_cells to []
        end
        set t19_output to []
        set t19_i to 0
        while t19_i < t19_count
            if t19_i < length(t19_cells) then
                set t19_output to push(t19_output, t19_cells[t19_i])
            else
                set t19_output to push(t19_output, "")
            end
            set t19_i to t19_i + 1
        end
        give back t19_output
    end

    to table_info(t20_lines, t20_index)
        import MarkdownInline
        if t20_lines is nothing then
            give back {ok: no, block: nothing, next: t20_index}
        end
        if t20_index < 0 or t20_index + 1 >= length(t20_lines) then
            give back {ok: no, block: nothing, next: t20_index}
        end
        set t20_header_line to t20_lines[t20_index]
        set t20_delimiter_line to t20_lines[t20_index + 1]
        if MarkdownParser.table_line_candidate(t20_header_line) is no and MarkdownParser.table_line_candidate(t20_delimiter_line) is no then
            give back {ok: no, block: nothing, next: t20_index}
        end
        set t20_header to MarkdownParser.table_split_row(t20_header_line)
        set t20_delimiter to MarkdownParser.table_delimiter(t20_delimiter_line)
        if t20_header.ok is no or t20_delimiter.ok is no then
            give back {ok: no, block: nothing, next: t20_index}
        end
        set t20_columns to length(t20_header.cells)
        set t20_aligns to MarkdownParser.table_pad_cells(t20_delimiter.aligns, t20_columns)
        set t20_header_inlines to []
        for each t20_cell in MarkdownParser.table_pad_cells(t20_header.cells, t20_columns)
            set t20_header_inlines to push(t20_header_inlines, MarkdownInline.parse(t20_cell))
        end
        set t20_rows to []
        set t20_j to t20_index + 2
        while t20_j < length(t20_lines)
            set t20_row_line to t20_lines[t20_j]
            if MarkdownParser.is_blank(t20_row_line) then
                break
            end
            if MarkdownParser.table_line_candidate(t20_row_line) is no then
                break
            end
            set t20_row to MarkdownParser.table_split_row(t20_row_line)
            if t20_row.ok is no then
                break
            end
            set t20_row_inlines to []
            for each t20_cell in MarkdownParser.table_pad_cells(t20_row.cells, t20_columns)
                set t20_row_inlines to push(t20_row_inlines, MarkdownInline.parse(t20_cell))
            end
            set t20_rows to push(t20_rows, t20_row_inlines)
            set t20_j to t20_j + 1
        end
        set t20_block to {type: "table", line: t20_index + 1, header: t20_header_inlines, aligns: t20_aligns, rows: t20_rows}
        give back {ok: yes, block: t20_block, next: t20_j}
    end

    to starts_block(f21_value)
        import MarkdownInline
        if MarkdownParser.is_blank(f21_value) then
            give back yes
        end
        if MarkdownParser.heading_info(f21_value).ok is yes then
            give back yes
        end
        if MarkdownParser.fence_info(f21_value).ok is yes then
            give back yes
        end
        if MarkdownParser.blockquote_info(f21_value).ok is yes then
            give back yes
        end
        if MarkdownParser.list_info(f21_value).ok is yes then
            give back yes
        end
        if MarkdownParser.thematic_break(f21_value) then
            give back yes
        end
        if MarkdownParser.setext_level(f21_value) > 0 then
            give back yes
        end
        give back no
    end

    to list_set(f15_items, f15_index, f15_value)
        import MarkdownInline
        if f15_items is nothing then
            set f15_items to []
        end
        set f15_output to []
        set f15_i to 0
        while f15_i < length(f15_items)
            if f15_i is f15_index then
                set f15_output to push(f15_output, f15_value)
            else
                set f15_output to push(f15_output, f15_items[f15_i])
            end
            set f15_i to f15_i + 1
        end
        give back f15_output
    end

    to parse_list(f16_lines, f16_start_index, f16_ordered, f16_start_number)
        import MarkdownInline
        if f16_lines is nothing then
            set f16_lines to []
        end
        set f16_items to []
        set f16_i to f16_start_index
        while f16_i < length(f16_lines)
            set f16_line to f16_lines[f16_i]
            if MarkdownParser.is_blank(f16_line) then
                break
            end
            set f16_info to MarkdownParser.list_info(f16_line)
            if f16_info.ok is yes and f16_info.ordered is f16_ordered then
                set f16_items to push(f16_items, {text: f16_info.text, inlines: MarkdownInline.parse(f16_info.text)})
                set f16_i to f16_i + 1
            else if length(f16_items) > 0 and MarkdownParser.starts_with_whitespace(f16_line) then
                set f16_last_item to f16_items[length(f16_items) - 1]
                set f16_merged to trim(f16_last_item.text + " " + trim(f16_line))
                set f16_items to MarkdownParser.list_set(f16_items, length(f16_items) - 1, {text: f16_merged, inlines: MarkdownInline.parse(f16_merged)})
                set f16_i to f16_i + 1
            else
                break
            end
        end
        set f16_block to {type: "list", line: f16_start_index + 1, ordered: f16_ordered, start: f16_start_number, items: f16_items}
        give back {block: f16_block, next: f16_i}
    end

    to slugify(f17_value)
        import MarkdownInline
        if is_text(f17_value) is no then
            give back "section"
        end
        set f17_lowered to lowercase(f17_value)
        set f17_output to ""
        set f17_pending_dash to no
        set f17_i to 0
        while f17_i < length(f17_lowered)
            set f17_ch to MarkdownParser.safe_slice(f17_lowered, f17_i, 1)
            if regex.is_match(f17_ch, "^[a-z0-9]$") then
                if f17_pending_dash is yes and f17_output is not "" then
                    set f17_output to f17_output + "-"
                end
                set f17_output to f17_output + f17_ch
                set f17_pending_dash to no
            else if f17_ch is " " or f17_ch is "-" or f17_ch is "_" then
                set f17_pending_dash to yes
            end
            set f17_i to f17_i + 1
        end
        if f17_output is "" then
            set f17_output to "section"
        end
        give back f17_output
    end

    to unique_slug(f18_value, f18_used)
        import MarkdownInline
        if f18_used is nothing then
            set f18_used to []
        end
        set f18_base to MarkdownParser.slugify(f18_value)
        set f18_candidate to f18_base
        set f18_suffix to 2
        while f18_candidate is in f18_used
            set f18_candidate to f18_base + "-" + to_text(f18_suffix)
            set f18_suffix to f18_suffix + 1
        end
        give back f18_candidate
    end

    to assign_outline(f19_blocks)
        import MarkdownInline
        if type_of(f19_blocks) is not "list" then
            give back {blocks: [], outline: []}
        end
        set f19_output to []
        set f19_outline to []
        set f19_used to []
        for each f19_block in f19_blocks
            if is_record(f19_block) is yes and f19_block.type is "heading" then
                set f19_heading_text to f19_block.text
                if is_text(f19_heading_text) is no then
                    set f19_heading_text to to_text(f19_heading_text)
                end
                set f19_slug to MarkdownParser.unique_slug(f19_heading_text, f19_used)
                set f19_used to push(f19_used, f19_slug)
                set f19_updated to {type: "heading", line: f19_block.line, level: f19_block.level, text: f19_heading_text, inlines: f19_block.inlines, slug: f19_slug}
                set f19_output to push(f19_output, f19_updated)
                set f19_outline to push(f19_outline, {level: f19_block.level, text: f19_heading_text, line: f19_block.line, slug: f19_slug})
            else
                set f19_output to push(f19_output, f19_block)
            end
        end
        give back {blocks: f19_output, outline: f19_outline}
    end

    to parse(f20_value)
        import MarkdownInline
        set f20_normalized to MarkdownParser.normalize(f20_value)
        set f20_lines to text.split(f20_normalized, "\n")
        set f20_blocks to []
        set f20_i to 0
        while f20_i < length(f20_lines)
            set f20_line to f20_lines[f20_i]
            if MarkdownParser.is_blank(f20_line) then
                set f20_i to f20_i + 1
            else
                set f20_fence to MarkdownParser.fence_info(f20_line)
                if f20_fence.ok is yes then
                    set f20_code_lines to []
                    set f20_start_line to f20_i + 1
                    set f20_j to f20_i + 1
                    set f20_closed to no
                    while f20_j < length(f20_lines)
                        if MarkdownParser.is_fence_close(f20_lines[f20_j], f20_fence.marker) then
                            set f20_closed to yes
                            set f20_j to f20_j + 1
                            break
                        end
                        set f20_code_lines to push(f20_code_lines, f20_lines[f20_j])
                        set f20_j to f20_j + 1
                    end
                    set f20_blocks to push(f20_blocks, {type: "code", line: f20_start_line, language: f20_fence.language, text: join(f20_code_lines, "\n"), closed: f20_closed})
                    set f20_i to f20_j
                else
                    set f20_heading to MarkdownParser.heading_info(f20_line)
                    if f20_heading.ok is yes then
                        set f20_blocks to push(f20_blocks, {type: "heading", line: f20_i + 1, level: f20_heading.level, text: f20_heading.text, inlines: MarkdownInline.parse(f20_heading.text), slug: ""})
                        set f20_i to f20_i + 1
                    else if MarkdownParser.thematic_break(f20_line) then
                        set f20_blocks to push(f20_blocks, {type: "hr", line: f20_i + 1})
                        set f20_i to f20_i + 1
                    else if MarkdownParser.table_info(f20_lines, f20_i).ok is yes then
                        set f20_table to MarkdownParser.table_info(f20_lines, f20_i)
                        set f20_blocks to push(f20_blocks, f20_table.block)
                        set f20_i to f20_table.next
                    else
                        set f20_quote to MarkdownParser.blockquote_info(f20_line)
                        if f20_quote.ok is yes then
                            set f20_quote_lines to []
                            set f20_j to f20_i
                            while f20_j < length(f20_lines)
                                set f20_part to MarkdownParser.blockquote_info(f20_lines[f20_j])
                                if f20_part.ok is no then
                                    break
                                end
                                set f20_quote_lines to push(f20_quote_lines, f20_part.text)
                                set f20_j to f20_j + 1
                            end
                            set f20_joined to join(f20_quote_lines, "\n")
                            set f20_blocks to push(f20_blocks, {type: "blockquote", line: f20_i + 1, text: f20_joined, inlines: MarkdownInline.parse(f20_joined)})
                            set f20_i to f20_j
                        else
                            set f20_listed to MarkdownParser.list_info(f20_line)
                            if f20_listed.ok is yes then
                                set f20_parsed_list to MarkdownParser.parse_list(f20_lines, f20_i, f20_listed.ordered, f20_listed.start)
                                set f20_blocks to push(f20_blocks, f20_parsed_list.block)
                                set f20_i to f20_parsed_list.next
                            else
                                set f20_paragraph_lines to []
                                set f20_start_line to f20_i + 1
                                while f20_i < length(f20_lines)
                                    set f20_current to f20_lines[f20_i]
                                    if MarkdownParser.is_blank(f20_current) then
                                        break
                                    end
                                    if length(f20_paragraph_lines) > 0 and MarkdownParser.starts_block(f20_current) then
                                        break
                                    end
                                    set f20_paragraph_lines to push(f20_paragraph_lines, trim(f20_current))
                                    set f20_i to f20_i + 1
                                end
                                if length(f20_paragraph_lines) > 0 then
                                    set f20_is_setext to no
                                    set f20_setext to 0
                                    if f20_i < length(f20_lines) then
                                        set f20_setext to MarkdownParser.setext_level(f20_lines[f20_i])
                                        if f20_setext > 0 then
                                            set f20_is_setext to yes
                                        end
                                    end
                                    if f20_is_setext is yes then
                                        set f20_heading_text to trim(join(f20_paragraph_lines, " "))
                                        set f20_blocks to push(f20_blocks, {type: "heading", line: f20_start_line, level: f20_setext, text: f20_heading_text, inlines: MarkdownInline.parse(f20_heading_text), slug: ""})
                                        set f20_i to f20_i + 1
                                    else
                                        set f20_paragraph_text to trim(join(f20_paragraph_lines, " "))
                                        if f20_paragraph_text is not "" then
                                            set f20_blocks to push(f20_blocks, {type: "paragraph", line: f20_start_line, text: f20_paragraph_text, inlines: MarkdownInline.parse(f20_paragraph_text)})
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
        set f20_assigned to MarkdownParser.assign_outline(f20_blocks)
        set f20_line_count to 0
        if f20_normalized is not "" then
            set f20_line_count to length(f20_lines)
            if f20_line_count > 0 and f20_lines[f20_line_count - 1] is "" then
                set f20_line_count to f20_line_count - 1
            end
        end
        give back {blocks: f20_assigned.blocks, outline: f20_assigned.outline, line_count: f20_line_count}
    end

    to outline_of(f21_value)
        import MarkdownInline
        if is_text(f21_value) then
            give back MarkdownParser.parse(f21_value).outline
        end
        if is_record(f21_value) is no then
            give back []
        end
        if type_of(f21_value.outline) is not "list" then
            give back []
        end
        give back f21_value.outline
    end

    to blocks_of(f22_value)
        import MarkdownInline
        if is_text(f22_value) then
            give back MarkdownParser.parse(f22_value).blocks
        end
        if is_record(f22_value) is no then
            give back []
        end
        if type_of(f22_value.blocks) is not "list" then
            give back []
        end
        give back f22_value.blocks
    end

    to heading_count(f23_value)
        import MarkdownInline
        set f23_outline to MarkdownParser.outline_of(f23_value)
        if f23_outline is nothing then
            give back 0
        end
        give back length(f23_outline)
    end

    export all
end
