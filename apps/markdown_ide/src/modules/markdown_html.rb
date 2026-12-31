module MarkdownHtml

    // Reentrant state lives in a closure captured by a module constant.
    // Every state transition is applied atomically inside one closure call;
    // no read-modify-write pair is split across helper calls.
    to hb_state_new()
        set hbst to {
            depth: 0,
            work_used: 0,
            work_limit: 0,
            rows_used: 0,
            rows_limit: 0,
            failed: no,
            error_code: "",
            truncated: no
        }
        give back to(op, a, b)
            if op is 1 then
                give back hbst.depth
            end
            if op is 2 then
                give back hbst.work_used
            end
            if op is 3 then
                give back hbst.work_limit
            end
            if op is 4 then
                give back hbst.rows_used
            end
            if op is 5 then
                give back hbst.rows_limit
            end
            if op is 6 then
                give back hbst.failed
            end
            if op is 7 then
                give back hbst.error_code
            end
            if op is 8 then
                give back hbst.truncated
            end
            if op is 9 then
                if hbst.depth <= 0 then
                    set hbst.depth to 0
                    set hbst.work_used to 0
                    set hbst.work_limit to MAX_HTML_WORK
                    set hbst.rows_used to 0
                    set hbst.rows_limit to MAX_HTML_TABLE_ROWS_TOTAL
                    set hbst.failed to no
                    set hbst.error_code to ""
                    set hbst.truncated to no
                    if is_number(a) is yes then
                        if a is a and a > 0 and a <= 9007199254740991 then
                            set hbst.work_limit to floor(a)
                        end
                    end
                    if is_number(b) is yes then
                        if b is b and b > 0 and b <= 9007199254740991 then
                            set hbst.rows_limit to floor(b)
                        end
                    end
                end
                set hbst.depth to hbst.depth + 1
                give back 0
            end
            if op is 10 then
                if hbst.depth > 0 then
                    set hbst.depth to hbst.depth - 1
                end
                if hbst.depth <= 0 then
                    set hbst.depth to 0
                    set hbst.work_used to 0
                    set hbst.work_limit to 0
                    set hbst.rows_used to 0
                    set hbst.rows_limit to 0
                    set hbst.failed to no
                    set hbst.error_code to ""
                    set hbst.truncated to no
                end
                give back 0
            end
            if op is 11 then
                if hbst.depth > 0 then
                    set hbst.failed to yes
                    if is_text(a) is yes and a is not "" and hbst.error_code is "" then
                        set hbst.error_code to a
                    end
                    if b is yes then
                        set hbst.truncated to yes
                    end
                end
                give back 0
            end
            if op is 12 then
                if hbst.depth <= 0 then
                    give back no
                end
                if hbst.failed is yes then
                    give back no
                end
                if is_number(a) is no then
                    set hbst.failed to yes
                    set hbst.truncated to yes
                    if hbst.error_code is "" then
                        set hbst.error_code to "truncated"
                    end
                    set hbst.work_used to hbst.work_limit + 1
                    give back no
                end
                if a is not a or a < 1 or a > 9007199254740991 or a < -9007199254740991 or floor(a) is not a then
                    set hbst.failed to yes
                    set hbst.truncated to yes
                    if hbst.error_code is "" then
                        set hbst.error_code to "truncated"
                    end
                    set hbst.work_used to hbst.work_limit + 1
                    give back no
                end
                set add to floor(a)
                if add < 1 or add > hbst.work_limit or hbst.work_used > hbst.work_limit - add then
                    set hbst.work_used to hbst.work_limit + 1
                    set hbst.failed to yes
                    set hbst.truncated to yes
                    if hbst.error_code is "" then
                        set hbst.error_code to "truncated"
                    end
                    give back no
                end
                set hbst.work_used to hbst.work_used + add
                give back yes
            end
            if op is 13 then
                if hbst.depth <= 0 then
                    give back no
                end
                if hbst.failed is yes then
                    give back no
                end
                if is_number(a) is no then
                    set hbst.failed to yes
                    set hbst.truncated to yes
                    if hbst.error_code is "" then
                        set hbst.error_code to "truncated"
                    end
                    set hbst.rows_used to hbst.rows_limit + 1
                    give back no
                end
                if a is not a or a < 1 or a > 9007199254740991 or a < -9007199254740991 or floor(a) is not a then
                    set hbst.failed to yes
                    set hbst.truncated to yes
                    if hbst.error_code is "" then
                        set hbst.error_code to "truncated"
                    end
                    set hbst.rows_used to hbst.rows_limit + 1
                    give back no
                end
                set add to floor(a)
                if add < 1 or add > hbst.rows_limit or hbst.rows_used > hbst.rows_limit - add then
                    set hbst.rows_used to hbst.rows_limit + 1
                    set hbst.failed to yes
                    set hbst.truncated to yes
                    if hbst.error_code is "" then
                        set hbst.error_code to "truncated"
                    end
                    give back no
                end
                set hbst.rows_used to hbst.rows_used + add
                give back yes
            end
            give back 0
        end
    end

    constant HB_STATE to hb_state_new()

    to hb_state_depth_get()
        give back HB_STATE(1, 0, 0)
    end
    to hb_state_work_used_get()
        give back HB_STATE(2, 0, 0)
    end
    to hb_state_work_limit_get()
        give back HB_STATE(3, 0, 0)
    end
    to hb_state_rows_used_get()
        give back HB_STATE(4, 0, 0)
    end
    to hb_state_rows_limit_get()
        give back HB_STATE(5, 0, 0)
    end
    to hb_state_failed_get()
        give back HB_STATE(6, 0, 0)
    end
    to hb_state_error_code_get()
        give back HB_STATE(7, 0, 0)
    end
    to hb_state_truncated_get()
        give back HB_STATE(8, 0, 0)
    end


    constant MAX_HTML_BLOCKS to 50000
    constant MAX_HTML_ITEMS to 50000
    constant MAX_HTML_TABLE_ROWS to 100000
    constant MAX_HTML_TABLE_CELLS to 256
    constant MAX_HTML_TABLE_CELLS_TOTAL to 100000
    constant MAX_HTML_OUTPUT_BYTES to 16777216
    constant MAX_HTML_WORK to 2000000
    constant MAX_HTML_TABLE_ROWS_TOTAL to 300000
    constant MAX_TITLE_HEADINGS to 256
    constant MAX_TITLE_BYTES to 4096


    to html_begin(hb_work_arg, hb_rows_arg)
        HB_STATE(9, hb_work_arg, hb_rows_arg)
    end

    to html_end()
        HB_STATE(10, 0, 0)
    end

    to html_active()
        give back HB_STATE(1, 0, 0) > 0
    end

    to html_failed()
        give back HB_STATE(6, 0, 0)
    end

    to html_mark_failed_with(code, trunc)
        HB_STATE(11, code, trunc)
    end

    to html_mark_failed()
        MarkdownHtml.html_mark_failed_with("render_failed", no)
    end

    to html_mark_truncated()
        MarkdownHtml.html_mark_failed_with("truncated", yes)
    end

    to html_error_code()
        if HB_STATE(6, 0, 0) is no then
            give back ""
        end
        if HB_STATE(7, 0, 0) is "" then
            give back "render_failed"
        end
        give back HB_STATE(7, 0, 0)
    end

    to html_truncated()
        give back HB_STATE(8, 0, 0)
    end

    to html_charge(hc_cost)
        give back HB_STATE(12, hc_cost, 0)
    end

    to html_charge_rows(hr_count)
        give back HB_STATE(13, hr_count, 0)
    end

    to cap_items(ci_value, ci_limit)
        set ci_output to []
        if type_of(ci_value) is not "list" then
            give back ci_output
        end
        if is_number(ci_limit) is no then
            give back ci_output
        end
        if ci_limit is not ci_limit or ci_limit <= 0 then
            give back ci_output
        end
        if ci_limit > 100000 then
            set ci_limit to 100000
        end
        set ci_limit to floor(ci_limit)
        if length(ci_value) > ci_limit then
            MarkdownHtml.html_mark_truncated()
        end
        set ci_index to 0
        while ci_index < length(ci_value) and ci_index < ci_limit
            append("ci_output", ci_value[ci_index])
            set ci_index to ci_index + 1
        end
        give back ci_output
    end

    to field_text(ft_value)
        set ft_text to ""
        if is_text(ft_value) is yes then
            set ft_text to ft_value
        else if ft_value is nothing then
            give back ""
        else
            try
                set ft_text to to_text(ft_value)
            catch error
                give back ""
            end
        end
        // Valid UTF-8 bytes are never fewer than the character count, so an
        // oversized character count is rejected before any byte conversion.
        if length(ft_text) > MAX_HTML_OUTPUT_BYTES then
            MarkdownHtml.html_mark_truncated()
            give back ""
        end
        try
            if regex.is_match(ft_text, "[^\u0000-\u007f]") is no then
                if length(ft_text) > MAX_HTML_OUTPUT_BYTES then
                    MarkdownHtml.html_mark_truncated()
                    give back ""
                end
                give back ft_text
            end
        catch error
        end
        try
            set ft_encoded to bytes.from_text(ft_text)
            if bytes.text(ft_encoded) is not ft_text then
                give back ""
            end
            if length(ft_encoded) > MAX_HTML_OUTPUT_BYTES then
                MarkdownHtml.html_mark_truncated()
                give back ""
            end
        catch error
            give back ""
        end
        give back ft_text
    end

    to escape_bounded_text(ebt_value)
        import MarkdownInline
        if is_text(ebt_value) is no then
            give back ""
        end
        set ebt_bound to MarkdownInline.escaped_byte_upper_bound(ebt_value)
        if ebt_bound > MAX_HTML_OUTPUT_BYTES then
            MarkdownHtml.html_mark_truncated()
            give back ""
        end
        give back MarkdownInline.escape_html(ebt_value)
    end

    to escaped_field_html(efh_value)
        set efh_text to MarkdownHtml.field_text(efh_value)
        give back MarkdownHtml.escape_bounded_text(efh_text)
    end

    to text_byte_size(tb_value)
        if is_text(tb_value) is no then
            give back MAX_HTML_OUTPUT_BYTES + 1
        end
        if length(tb_value) > MAX_HTML_OUTPUT_BYTES then
            give back MAX_HTML_OUTPUT_BYTES + 1
        end
        try
            if regex.is_match(tb_value, "[^\u0000-\u007f]") is no then
                give back length(tb_value)
            end
        catch error
        end
        try
            set tb_encoded to bytes.from_text(tb_value)
            if bytes.text(tb_encoded) is not tb_value then
                give back MAX_HTML_OUTPUT_BYTES + 1
            end
            give back length(tb_encoded)
        catch error
            give back MAX_HTML_OUTPUT_BYTES + 1
        end
    end

    to alignment_attr(aa_value)
        set aa_text to MarkdownHtml.field_text(aa_value)
        if aa_text is "left" or aa_text is "center" or aa_text is "right" then
            give back " style=\"text-align:" + aa_text + "\""
        end
        give back ""
    end

    to safe_render(sr_nodes)
        import MarkdownInline
        set sr_outer to no
        if MarkdownInline.render_active() is no then
            MarkdownInline.render_begin(MarkdownInline.render_default_limit())
            set sr_outer to yes
        end
        try
            set sr_output to MarkdownInline.render(sr_nodes)
            if MarkdownInline.render_failed() is yes then
                MarkdownHtml.html_mark_failed()
            end
            give back sr_output
        catch error
            MarkdownHtml.html_mark_failed()
            give back ""
        finally
            if sr_outer is yes then
                MarkdownInline.render_end()
            end
        end
    end

    to render_block(f0_block)
        import MarkdownInline
        set fb_outer_html to no
        if MarkdownHtml.html_active() is no then
            MarkdownHtml.html_begin(MAX_HTML_WORK, MAX_HTML_TABLE_ROWS_TOTAL)
            set fb_outer_html to yes
        end
        set fb_outer_inline to no
        if MarkdownInline.render_active() is no then
            MarkdownInline.render_begin(MarkdownInline.render_default_limit())
            set fb_outer_inline to yes
        end
        try
            give back MarkdownHtml.render_block_checked(f0_block)
        finally
            if fb_outer_inline is yes then
                MarkdownInline.render_end()
            end
            if fb_outer_html is yes then
                MarkdownHtml.html_end()
            end
        end
    end

    to known_block_type(kb_type)
        if kb_type is "heading" or kb_type is "paragraph" or kb_type is "code" or kb_type is "blockquote" or kb_type is "list" or kb_type is "table" or kb_type is "hr" then
            give back yes
        end
        give back no
    end

    to render_block_checked(f0_block)
        import MarkdownInline
        if MarkdownHtml.html_active() is yes then
            give back MarkdownHtml.render_block_checked_inner(f0_block)
        end
        MarkdownHtml.html_begin(MAX_HTML_WORK, MAX_HTML_TABLE_ROWS_TOTAL)
        set f0_outer_result to ""
        try
            set f0_outer_result to MarkdownHtml.render_block_checked_inner(f0_block)
        finally
            MarkdownHtml.html_end()
        end
        give back f0_outer_result
    end

    to render_block_checked_inner(f0_block)
        import MarkdownInline
        try
            set f0_output to MarkdownHtml.render_block_inner(f0_block)
            if MarkdownHtml.html_failed() is yes or MarkdownInline.render_failed() is yes then
                give back ""
            end
            if is_text(f0_output) is no then
                MarkdownHtml.html_mark_failed_with("invalid_output", no)
                give back ""
            end
            if MarkdownHtml.text_byte_size(f0_output) > MAX_HTML_OUTPUT_BYTES then
                MarkdownHtml.html_mark_truncated()
                give back ""
            end
            give back f0_output
        catch error
            MarkdownHtml.html_mark_failed_with("render_failed", no)
            give back ""
        end
    end

    to render_block_inner(f0_block)
        if MarkdownHtml.html_active() is yes then
            give back MarkdownHtml.render_block_inner_active(f0_block)
        end
        MarkdownHtml.html_begin(MAX_HTML_WORK, MAX_HTML_TABLE_ROWS_TOTAL)
        set f0_outer_result to ""
        try
            set f0_outer_result to MarkdownHtml.render_block_inner_active(f0_block)
        finally
            MarkdownHtml.html_end()
        end
        give back f0_outer_result
    end

    to render_block_inner_active(f0_block)
        import MarkdownInline
        import MarkdownParser
        if f0_block is nothing or is_record(f0_block) is no then
            MarkdownHtml.html_mark_failed_with("invalid_block", no)
            give back ""
        end
        if f0_block.type is "heading" then
            set f0_level to 1
            if is_number(f0_block.level) is yes then
                if f0_block.level is f0_block.level then
                    if f0_block.level >= 1 and f0_block.level <= 6 then
                        set f0_level to floor(f0_block.level)
                    end
                end
            end
            set f0_tag to "h" + to_text(f0_level)
            set f0_slug to MarkdownHtml.escaped_field_html(f0_block.slug)
            if f0_slug is "" then
                // Never emit an empty id. A missing/escaped-away slug fails
                // closed unless escaping already marked the render truncated.
                if MarkdownHtml.html_failed() is no and MarkdownHtml.html_truncated() is no then
                    MarkdownHtml.html_mark_failed_with("invalid_block", no)
                end
                give back ""
            end
            give back "<" + f0_tag + " id=\"" + f0_slug + "\">" + MarkdownHtml.safe_render(f0_block.inlines) + "</" + f0_tag + ">"
        end
        if f0_block.type is "paragraph" then
            give back "<p>" + MarkdownHtml.safe_render(f0_block.inlines) + "</p>"
        end
        if f0_block.type is "code" then
            set f0_class_attr to ""
            set f0_language to MarkdownHtml.field_text(f0_block.language)
            if f0_language is not "" then
                set f0_language_html to MarkdownHtml.escape_bounded_text(f0_language)
                set f0_class_attr to " class=\"language-" + f0_language_html + "\""
            end
            set f0_code_text to MarkdownHtml.field_text(f0_block.text)
            set f0_code_html to MarkdownHtml.escape_bounded_text(f0_code_text)
            give back "<pre><code" + f0_class_attr + ">" + f0_code_html + "</code></pre>"
        end
        if f0_block.type is "blockquote" then
            give back "<blockquote><p>" + MarkdownHtml.safe_render(f0_block.inlines) + "</p></blockquote>"
        end
        if f0_block.type is "list" then
            set f0_tag to "ul"
            set f0_start_attr to ""
            if f0_block.ordered is yes then
                set f0_tag to "ol"
                if is_number(f0_block.start) is yes then
                    if f0_block.start is f0_block.start and f0_block.start >= -9007199254740991 and f0_block.start <= 9007199254740991 then
                        set f0_start_value to floor(f0_block.start)
                        if f0_start_value is not 1 then
                            set f0_start_attr to " start=\"" + MarkdownInline.escape_html(to_text(f0_start_value)) + "\""
                        end
                    end
                end
            end
            set f0_item_parts to []
            set f0_list_len to 0
            if type_of(f0_block.items) is "list" then
                set f0_items_len to length(f0_block.items)
                if f0_items_len > MAX_HTML_ITEMS then
                    MarkdownHtml.html_mark_truncated()
                    give back ""
                end
                if f0_items_len > 0 then
                    if MarkdownHtml.html_charge(f0_items_len) is no then
                        give back ""
                    end
                end
                set f0_inline_limit to MarkdownInline.render_default_limit()
                if MarkdownHtml.block_inline_node_count(f0_block, f0_inline_limit) > f0_inline_limit then
                    MarkdownHtml.html_mark_truncated()
                    give back ""
                end
                for each f0_item in MarkdownHtml.cap_items(f0_block.items, MAX_HTML_ITEMS)
                    if is_record(f0_item) is yes then
                        set f0_item_html to "<li>" + MarkdownHtml.safe_render(f0_item.inlines) + "</li>"
                        set f0_list_len to f0_list_len + MarkdownHtml.text_byte_size(f0_item_html)
                        if f0_list_len > MAX_HTML_OUTPUT_BYTES then
                            MarkdownHtml.html_mark_truncated()
                            give back ""
                        end
                        append("f0_item_parts", f0_item_html)
                    end
                end
            end
            give back "<" + f0_tag + f0_start_attr + ">" + join(f0_item_parts, "") + "</" + f0_tag + ">"
        end
        if f0_block.type is "table" then
            set f0_header_len to 0
            if type_of(f0_block.header) is "list" then
                set f0_header_len to length(f0_block.header)
            end
            set f0_row_count to 0
            if type_of(f0_block.rows) is "list" then
                set f0_row_count to length(f0_block.rows)
            end
            if f0_header_len > MAX_HTML_TABLE_CELLS or f0_row_count > MAX_HTML_TABLE_ROWS then
                MarkdownHtml.html_mark_truncated()
                give back ""
            end
            if f0_row_count > 0 then
                if MarkdownHtml.html_charge(f0_row_count) is no then
                    give back ""
                end
            end
            set f0_total_cells to f0_header_len
            if type_of(f0_block.rows) is "list" then
                for each f0_pre_row in f0_block.rows
                    set f0_row_len to 0
                    if type_of(f0_pre_row) is "list" then
                        set f0_row_len to length(f0_pre_row)
                    end
                    if f0_row_len > MAX_HTML_TABLE_CELLS then
                        MarkdownHtml.html_mark_truncated()
                        give back ""
                    end
                    if f0_total_cells + f0_row_len > MAX_HTML_TABLE_CELLS_TOTAL then
                        MarkdownHtml.html_mark_truncated()
                        give back ""
                    end
                    set f0_total_cells to f0_total_cells + f0_row_len
                end
            end
            if f0_header_len + f0_total_cells > 0 then
                if MarkdownHtml.html_charge(f0_header_len + f0_total_cells) is no then
                    give back ""
                end
            end
            if f0_row_count > 0 then
                if MarkdownHtml.html_charge_rows(f0_row_count) is no then
                    give back ""
                end
            end
            set f0_aligns to []
            if type_of(f0_block.aligns) is "list" then
                if length(f0_block.aligns) > MAX_HTML_TABLE_CELLS then
                    MarkdownHtml.html_mark_truncated()
                    give back ""
                end
                set f0_aligns to MarkdownHtml.cap_items(f0_block.aligns, MAX_HTML_TABLE_CELLS)
            end
            set f0_header_parts to []
            set f0_col to 0
            set f0_table_len to 64
            if type_of(f0_block.header) is "list" then
                for each f0_cell in f0_block.header
                    set f0_align_html to ""
                    if f0_col < length(f0_aligns) then
                        set f0_align_html to MarkdownHtml.alignment_attr(f0_aligns[f0_col])
                    end
                    set f0_cell_html to "<th" + f0_align_html + ">" + MarkdownHtml.safe_render(f0_cell) + "</th>"
                    set f0_table_len to f0_table_len + MarkdownHtml.text_byte_size(f0_cell_html)
                    if f0_table_len > MAX_HTML_OUTPUT_BYTES then
                        MarkdownHtml.html_mark_truncated()
                        give back ""
                    end
                    append("f0_header_parts", f0_cell_html)
                    set f0_col to f0_col + 1
                end
            end
            set f0_body_parts to []
            if type_of(f0_block.rows) is "list" then
                for each f0_row in f0_block.rows
                    set f0_row_parts to []
                    set f0_col to 0
                    if type_of(f0_row) is "list" then
                        for each f0_cell in f0_row
                            set f0_align_html to ""
                            if f0_col < length(f0_aligns) then
                                set f0_align_html to MarkdownHtml.alignment_attr(f0_aligns[f0_col])
                            end
                            set f0_cell_html to "<td" + f0_align_html + ">" + MarkdownHtml.safe_render(f0_cell) + "</td>"
                            set f0_table_len to f0_table_len + MarkdownHtml.text_byte_size(f0_cell_html)
                            if f0_table_len > MAX_HTML_OUTPUT_BYTES then
                                MarkdownHtml.html_mark_truncated()
                                give back ""
                            end
                            append("f0_row_parts", f0_cell_html)
                            set f0_col to f0_col + 1
                        end
                    end
                    set f0_row_html to "<tr>" + join(f0_row_parts, "") + "</tr>"
                    set f0_table_len to f0_table_len + MarkdownHtml.text_byte_size(f0_row_html)
                    if f0_table_len > MAX_HTML_OUTPUT_BYTES then
                        MarkdownHtml.html_mark_truncated()
                        give back ""
                    end
                    append("f0_body_parts", f0_row_html)
                end
            end
            set f0_table_html to "<table><thead><tr>" + join(f0_header_parts, "") + "</tr></thead><tbody>" + join(f0_body_parts, "") + "</tbody></table>"
            if MarkdownHtml.text_byte_size(f0_table_html) > MAX_HTML_OUTPUT_BYTES then
                MarkdownHtml.html_mark_truncated()
                give back ""
            end
            give back f0_table_html
        end
        if f0_block.type is "hr" then
            give back "<hr>"
        end
        MarkdownHtml.html_mark_failed_with("unknown_block", no)
        give back ""
    end

    to block_inline_node_count(bic_block, bic_remaining)
        if MarkdownHtml.html_active() is no then
            MarkdownHtml.html_begin(MAX_HTML_WORK, MAX_HTML_TABLE_ROWS_TOTAL)
            set bic_outer_result to 0
            try
                set bic_outer_result to MarkdownHtml.block_inline_node_count(bic_block, bic_remaining)
            finally
                MarkdownHtml.html_end()
            end
            give back bic_outer_result
        end
        if bic_block is nothing or is_record(bic_block) is no then
            give back 0
        end
        if is_number(bic_remaining) is no then
            give back 0
        end
        if bic_remaining is not bic_remaining or bic_remaining < 0 then
            give back 0
        end
        if bic_remaining > 9007199254740991 then
            set bic_remaining to 9007199254740991
        end
        set bic_remaining to floor(bic_remaining)
        set bic_type to ""
        if is_text(bic_block.type) is yes then
            set bic_type to bic_block.type
        end
        if bic_type is "heading" or bic_type is "paragraph" or bic_type is "blockquote" then
            if type_of(bic_block.inlines) is not "list" then
                give back 0
            end
            if length(bic_block.inlines) > bic_remaining then
                give back bic_remaining + 1
            end
            give back length(bic_block.inlines)
        end
        if bic_type is "list" then
            if type_of(bic_block.items) is not "list" then
                give back 0
            end
            set bic_total to 0
            set bic_i to 0
            set bic_items_len to length(bic_block.items)
            if bic_items_len > MAX_HTML_ITEMS then
                set bic_items_len to MAX_HTML_ITEMS
            end
            // Charge item inspection before the loop so aliased list records
            // cannot force repeated uncharged scans across many blocks.
            if bic_items_len > 0 then
                if MarkdownHtml.html_charge(bic_items_len) is no then
                    give back bic_remaining + 1
                end
            end
            while bic_i < bic_items_len
                set bic_item to bic_block.items[bic_i]
                if is_record(bic_item) is yes then
                    if type_of(bic_item.inlines) is "list" then
                        set bic_len to length(bic_item.inlines)
                        if bic_len > bic_remaining - bic_total then
                            give back bic_remaining + 1
                        end
                        set bic_total to bic_total + bic_len
                    end
                end
                set bic_i to bic_i + 1
            end
            give back bic_total
        end
        // Table cells are already bounded by the aggregate cell preflight;
        // leave their inline-node accounting to the shared render budget.
        give back 0
    end

    to block_table_cells(btc_block, btc_limit)
        // Validate the caller-supplied limit before any comparison or +1
        // arithmetic; invalid limits fail closed above every legal total.
        if is_number(btc_limit) is no then
            give back MAX_HTML_TABLE_CELLS_TOTAL + 1
        end
        if btc_limit is not btc_limit then
            give back MAX_HTML_TABLE_CELLS_TOTAL + 1
        end
        if btc_limit < 0 or btc_limit > 9007199254740991 then
            give back MAX_HTML_TABLE_CELLS_TOTAL + 1
        end
        if floor(btc_limit) is not btc_limit then
            give back MAX_HTML_TABLE_CELLS_TOTAL + 1
        end
        set btc_limit to floor(btc_limit)
        if MarkdownHtml.html_active() is yes then
            give back MarkdownHtml.block_table_cells_inner(btc_block, btc_limit)
        end
        MarkdownHtml.html_begin(MAX_HTML_WORK, MAX_HTML_TABLE_ROWS_TOTAL)
        set btc_outer_result to 0
        try
            set btc_outer_result to MarkdownHtml.block_table_cells_inner(btc_block, btc_limit)
        finally
            MarkdownHtml.html_end()
        end
        give back btc_outer_result
    end

    to block_table_cells_inner(btc_block, btc_limit)
        if btc_block is nothing or is_record(btc_block) is no then
            give back 0
        end
        if btc_block.type is not "table" then
            give back 0
        end
        set btc_total to 0
        if type_of(btc_block.header) is "list" then
            if length(btc_block.header) > btc_limit then
                give back btc_limit + 1
            end
            set btc_total to length(btc_block.header)
        end
        if type_of(btc_block.rows) is "list" then
            set btc_rows_len to length(btc_block.rows)
            if btc_rows_len > MAX_HTML_TABLE_ROWS then
                if btc_limit < 0 then
                    give back 0
                end
                give back btc_limit + 1
            end
            if btc_rows_len > 0 then
                if MarkdownHtml.html_charge(btc_rows_len) is no then
                    if btc_limit < 0 then
                        give back 0
                    end
                    give back btc_limit + 1
                end
            end
            set btc_row_count to 0
            for each btc_row in btc_block.rows
                set btc_row_count to btc_row_count + 1
                if btc_total > btc_limit then
                    give back btc_limit + 1
                end
                set btc_row_len to 0
                if type_of(btc_row) is "list" then
                    set btc_row_len to length(btc_row)
                end
                if btc_total + btc_row_len > btc_limit then
                    give back btc_limit + 1
                end
                set btc_total to btc_total + btc_row_len
            end
        end
        give back btc_total
    end

    to render_fragment_result(f1_value)
        import MarkdownInline
        import MarkdownParser
        set fr_document to f1_value
        if is_text(f1_value) is yes then
            set fr_parsed to nothing
            set fr_parse_failed to no
            try
                set fr_parsed to MarkdownParser.parse(f1_value)
            catch error
                set fr_parse_failed to yes
            end
            if fr_parse_failed is yes or is_record(fr_parsed) is no then
                give back {ok: no, html: "", error: "cannot render invalid markdown", error_code: "invalid_document", truncated: no}
            end
            if fr_parsed.ok is no then
                set fr_code to "invalid_document"
                if is_text(fr_parsed.code) is yes and fr_parsed.code is not "" then
                    set fr_code to fr_parsed.code
                end
                give back {ok: no, html: "", error: "cannot render invalid markdown", error_code: fr_code, truncated: no}
            end
            set fr_document to fr_parsed
        else if is_record(f1_value) is yes then
            if f1_value.ok is no then
                set fr_code to "invalid_document"
                if is_text(f1_value.code) is yes and f1_value.code is not "" then
                    set fr_code to f1_value.code
                end
                give back {ok: no, html: "", error: "cannot render invalid document", error_code: fr_code, truncated: no}
            end
        end
        if fr_document is nothing then
            give back {ok: no, html: "", error: "invalid document for rendering", error_code: "invalid_input", truncated: no}
        end
        if is_record(fr_document) is no then
            give back {ok: no, html: "", error: "invalid document for rendering", error_code: "invalid_input", truncated: no}
        end
        if type_of(fr_document.blocks) is not "list" then
            give back {ok: no, html: "", error: "invalid document for rendering", error_code: "invalid_input", truncated: no}
        end
        set fr_outer_html to no
        if MarkdownHtml.html_active() is no then
            MarkdownHtml.html_begin(MAX_HTML_WORK, MAX_HTML_TABLE_ROWS_TOTAL)
            set fr_outer_html to yes
        end
        set fr_outer_inline to no
        if MarkdownInline.render_active() is no then
            MarkdownInline.render_begin(MarkdownInline.render_default_limit())
            set fr_outer_inline to yes
        end
        set fr_output to ""
        set fr_caught to no
        set fr_failed to no
        set fr_code to ""
        set fr_truncated to no
        try
            try
                set fr_output to MarkdownHtml.render_fragment_core(fr_document)
            catch error
                set fr_caught to yes
            end
            if MarkdownHtml.html_failed() is yes or MarkdownInline.render_failed() is yes or fr_caught is yes then
                set fr_failed to yes
            end
            set fr_code to MarkdownHtml.html_error_code()
            set fr_truncated to MarkdownHtml.html_truncated()
            if fr_caught is yes and fr_code is "" then
                set fr_code to "render_failed"
            end
        finally
            if fr_outer_inline is yes then
                MarkdownInline.render_end()
            end
            if fr_outer_html is yes then
                MarkdownHtml.html_end()
            end
        end
        if fr_failed is yes then
            if fr_code is "" then
                set fr_code to "render_failed"
            end
        else if fr_truncated is yes then
            set fr_failed to yes
            set fr_code to "truncated"
        end
        if fr_failed is yes then
            set fr_error to "HTML rendering failed"
            if fr_code is "truncated" then
                set fr_error to "HTML rendering exceeded its size or work budget"
            else if fr_code is "budget_exhausted" then
                set fr_error to "HTML rendering exceeded its size or work budget"
            else if fr_code is "unknown_block" then
                set fr_error to "document contains an unsupported block"
            else if fr_code is "invalid_block" then
                set fr_error to "document contains an invalid block"
            end
            give back {ok: no, html: "", error: fr_error, error_code: fr_code, truncated: fr_truncated}
        end
        if is_text(fr_output) is no then
            give back {ok: no, html: "", error: "HTML renderer produced invalid output", error_code: "invalid_output", truncated: no}
        end
        give back {ok: yes, html: fr_output, error: "", error_code: "", truncated: no}
    end

    to render_fragment(f1_value)
        try
            give back MarkdownHtml.render_fragment_inner(f1_value)
        catch error
            give back ""
        end
    end

    to render_fragment_inner(f1_value)
        set ff_result to MarkdownHtml.render_fragment_result(f1_value)
        if is_record(ff_result) is yes and ff_result.ok is yes and is_text(ff_result.html) is yes then
            give back ff_result.html
        end
        give back ""
    end

    to render_fragment_core(f1_value)
        if MarkdownHtml.html_active() is yes then
            give back MarkdownHtml.render_fragment_core_active(f1_value)
        end
        MarkdownHtml.html_begin(MAX_HTML_WORK, MAX_HTML_TABLE_ROWS_TOTAL)
        set f1_outer_result to ""
        try
            set f1_outer_result to MarkdownHtml.render_fragment_core_active(f1_value)
        finally
            MarkdownHtml.html_end()
        end
        give back f1_outer_result
    end

    to render_fragment_core_active(f1_value)
        import MarkdownInline
        import MarkdownParser
        set f1_document to f1_value
        if is_text(f1_value) then
            set f1_document to MarkdownParser.parse(f1_value)
        end
        if f1_document is nothing or is_record(f1_document) is no then
            MarkdownHtml.html_mark_failed_with("invalid_input", no)
            give back ""
        end
        if f1_document.ok is no then
            set f1_parse_code to "invalid_document"
            if is_text(f1_document.code) is yes and f1_document.code is not "" then
                set f1_parse_code to f1_document.code
            end
            MarkdownHtml.html_mark_failed_with(f1_parse_code, no)
            give back ""
        end
        if type_of(f1_document.blocks) is not "list" then
            MarkdownHtml.html_mark_failed_with("invalid_input", no)
            give back ""
        end
        set f1_parts to []
        set f1_total_len to 0
        set f1_total_cells to 0
        if length(f1_document.blocks) > MAX_HTML_BLOCKS then
            MarkdownHtml.html_mark_truncated()
            give back ""
        end
        set f1_blocks to MarkdownHtml.cap_items(f1_document.blocks, MAX_HTML_BLOCKS)
        set f1_block_cost to length(f1_blocks) * 2
        if f1_block_cost > 0 then
            if MarkdownHtml.html_charge(f1_block_cost) is no then
                give back ""
            end
        end
        // Preflight every block before emitting any HTML so aliased tables
        // cannot repeatedly scan rows during incremental rendering. Count
        // aggregate rows up front as well; a fragment cannot exceed the
        // cross-table row budget even when every block aliases one table.
        set f1_preflight_rows to 0
        set f1_inline_used to 0
        set f1_inline_limit to MarkdownInline.render_default_limit()
        for each f1_block in f1_blocks
            if is_record(f1_block) is yes then
                if f1_block.type is "table" then
                    if type_of(f1_block.rows) is "list" then
                        set f1_preflight_rows to f1_preflight_rows + length(f1_block.rows)
                        if f1_preflight_rows > MAX_HTML_TABLE_ROWS_TOTAL then
                            MarkdownHtml.html_mark_truncated()
                            give back ""
                        end
                    end
                end
            end
            set f1_block_cells to MarkdownHtml.block_table_cells(f1_block, MAX_HTML_TABLE_CELLS_TOTAL - f1_total_cells)
            if MarkdownHtml.html_failed() is yes then
                give back ""
            end
            if f1_block_cells > MAX_HTML_TABLE_CELLS_TOTAL - f1_total_cells then
                MarkdownHtml.html_mark_truncated()
                give back ""
            end
            set f1_total_cells to f1_total_cells + f1_block_cells
            // Bound aliased inline node lists across blocks up front so many
            // blocks sharing one inline list cannot force repeated rendering
            // before the shared inline render budget finally trips.
            set f1_block_inline to MarkdownHtml.block_inline_node_count(f1_block, f1_inline_limit - f1_inline_used)
            if f1_block_inline > f1_inline_limit - f1_inline_used then
                MarkdownHtml.html_mark_truncated()
                give back ""
            end
            set f1_inline_used to f1_inline_used + f1_block_inline
        end
        for each f1_block in f1_blocks
            if is_record(f1_block) is no then
                MarkdownHtml.html_mark_failed_with("invalid_block", no)
                give back ""
            end
            if MarkdownHtml.known_block_type(f1_block.type) is no then
                MarkdownHtml.html_mark_failed_with("unknown_block", no)
                give back ""
            end
            set f1_rendered to MarkdownHtml.render_block(f1_block)
            if MarkdownHtml.html_failed() is yes or MarkdownInline.render_failed() is yes then
                give back ""
            end
            if f1_rendered is "" then
                MarkdownHtml.html_mark_failed_with("render_failed", no)
                give back ""
            end
            set f1_rendered_bytes to MarkdownHtml.text_byte_size(f1_rendered)
            if f1_total_len + f1_rendered_bytes > MAX_HTML_OUTPUT_BYTES then
                MarkdownHtml.html_mark_truncated()
                give back ""
            end
            set f1_total_len to f1_total_len + f1_rendered_bytes + 1
            append("f1_parts", f1_rendered)
        end
        set f1_output to join(f1_parts, "\n")
        if MarkdownHtml.text_byte_size(f1_output) > MAX_HTML_OUTPUT_BYTES then
            MarkdownHtml.html_mark_truncated()
            give back ""
        end
        give back f1_output
    end

    to explicit_title_text(et_value)
        import MarkdownInline
        set et_text to MarkdownHtml.field_text(et_value)
        if et_text is "" then
            give back ""
        end
        if MarkdownInline.has_control_char(et_text) is yes then
            give back ""
        end
        give back et_text
    end

    to title_field_text(tf_value)
        import MarkdownInline
        set tf_text to ""
        if is_text(tf_value) is yes then
            set tf_text to tf_value
        else if tf_value is nothing then
            give back ""
        else
            try
                set tf_text to to_text(tf_value)
            catch error
                give back ""
            end
        end
        if length(tf_text) > MAX_TITLE_BYTES then
            MarkdownHtml.html_mark_truncated()
            give back ""
        end
        set tf_checked to MarkdownHtml.field_text(tf_text)
        if tf_checked is "" then
            give back ""
        end
        if MarkdownInline.has_control_char(tf_checked) is yes then
            give back ""
        end
        if text.index_of(tf_checked, bytes.text([0])) is not nothing then
            give back ""
        end
        if MarkdownHtml.text_byte_size(tf_checked) > MAX_TITLE_BYTES then
            MarkdownHtml.html_mark_truncated()
            give back ""
        end
        give back tf_checked
    end

    to document_title(f2_document)
        import MarkdownInline
        import MarkdownParser
        if f2_document is nothing or is_record(f2_document) is no then
            give back "Markdown"
        end
        if type_of(f2_document.outline) is not "list" then
            give back "Markdown"
        end
        // Scan at most MAX_TITLE_HEADINGS entries in one pass and cap each
        // candidate title's size, charging the shared HTML budget when active.
        set f2_fallback to ""
        set f2_count to length(f2_document.outline)
        if f2_count > MAX_TITLE_HEADINGS then
            set f2_count to MAX_TITLE_HEADINGS
        end
        set f2_index to 0
        while f2_index < f2_count
            if MarkdownHtml.html_active() is yes then
                if MarkdownHtml.html_charge(1) is no then
                    break
                end
            end
            set f2_heading to f2_document.outline[f2_index]
            if is_record(f2_heading) is yes then
                set f2_text to MarkdownHtml.title_field_text(f2_heading.text)
                if trim(f2_text) is not "" then
                    if f2_heading.level is 1 then
                        give back f2_text
                    end
                    if f2_fallback is "" then
                        set f2_fallback to f2_text
                    end
                end
            end
            set f2_index to f2_index + 1
        end
        if f2_fallback is not "" then
            give back f2_fallback
        end
        give back "Markdown"
    end

    to fallback_document_html()
        give back "<!DOCTYPE html>\n<html lang=\"en\"><head><meta charset=\"utf-8\"><title>Markdown</title></head><body><main></main></body></html>"
    end

    to fallback_document_with_title(fbt_title, fbt_document)
        import MarkdownInline
        if is_text(fbt_title) is yes then
            if MarkdownHtml.text_byte_size(fbt_title) > MAX_HTML_OUTPUT_BYTES then
                give back MarkdownHtml.fallback_document_html()
            end
        end
        set fbt_page_title to MarkdownHtml.explicit_title_text(fbt_title)
        if trim(fbt_page_title) is "" then
            set fbt_page_title to MarkdownHtml.document_title(fbt_document)
        end
        if MarkdownInline.escaped_byte_upper_bound(fbt_page_title) > MAX_HTML_OUTPUT_BYTES then
            give back MarkdownHtml.fallback_document_html()
        end
        set fbt_escaped_title to MarkdownInline.escape_html(fbt_page_title)
        if fbt_escaped_title is "" then
            set fbt_escaped_title to "Markdown"
        end
        set fbt_lines to []
        append("fbt_lines", "<!DOCTYPE html>")
        append("fbt_lines", "<html lang=\"en\">")
        append("fbt_lines", "<head>")
        append("fbt_lines", "<meta charset=\"utf-8\">")
        append("fbt_lines", "<meta name=\"viewport\" content=\"width=device-width, initial-scale=1\">")
        append("fbt_lines", "<title>" + fbt_escaped_title + "</title>")
        append("fbt_lines", "</head>")
        append("fbt_lines", "<body>")
        append("fbt_lines", "<main>")
        append("fbt_lines", "</main>")
        append("fbt_lines", "</body>")
        append("fbt_lines", "</html>")
        set fbt_output to join(fbt_lines, "\n")
        if MarkdownHtml.text_byte_size(fbt_output) > MAX_HTML_OUTPUT_BYTES then
            give back MarkdownHtml.fallback_document_html()
        end
        give back fbt_output
    end

    to render_document_result(f3_value, f3_title)
        try
            give back MarkdownHtml.render_document_result_inner(f3_value, f3_title)
        catch error
            give back {ok: no, html: MarkdownHtml.fallback_document_html(), error: "cannot render HTML document", error_code: "render_failed", truncated: no}
        end
    end

    to render_document_result_inner(f3_value, f3_title)
        import MarkdownInline
        import MarkdownParser
        if is_text(f3_title) is yes then
            if MarkdownHtml.text_byte_size(f3_title) > MAX_HTML_OUTPUT_BYTES then
                give back {ok: no, html: MarkdownHtml.fallback_document_html(), error: "rendered HTML document is too large", error_code: "too_large", truncated: yes}
            end
        end
        set rd_document to f3_value
        if is_text(f3_value) is yes then
            set rd_parsed to MarkdownParser.parse(f3_value)
            if is_record(rd_parsed) is no then
                give back {ok: no, html: MarkdownHtml.fallback_document_with_title(f3_title, nothing), error: "cannot render invalid markdown document", error_code: "invalid_document", truncated: no}
            end
            if rd_parsed.ok is no then
                set rd_code to "invalid_document"
                if is_text(rd_parsed.code) is yes and rd_parsed.code is not "" then
                    set rd_code to rd_parsed.code
                end
                give back {ok: no, html: MarkdownHtml.fallback_document_with_title(f3_title, nothing), error: "cannot render invalid markdown document", error_code: rd_code, truncated: no}
            end
            set rd_document to rd_parsed
        else if is_record(f3_value) is yes then
            if f3_value.ok is no then
                set rd_code to "invalid_document"
                if is_text(f3_value.code) is yes and f3_value.code is not "" then
                    set rd_code to f3_value.code
                end
                give back {ok: no, html: MarkdownHtml.fallback_document_with_title(f3_title, nothing), error: "cannot render invalid document", error_code: rd_code, truncated: no}
            end
        end
        if rd_document is nothing then
            give back {ok: no, html: MarkdownHtml.fallback_document_with_title(f3_title, nothing), error: "invalid document for rendering", error_code: "invalid_input", truncated: no}
        end
        if is_record(rd_document) is no then
            give back {ok: no, html: MarkdownHtml.fallback_document_with_title(f3_title, nothing), error: "invalid document for rendering", error_code: "invalid_input", truncated: no}
        end
        if type_of(rd_document.blocks) is not "list" then
            give back {ok: no, html: MarkdownHtml.fallback_document_with_title(f3_title, nothing), error: "invalid document for rendering", error_code: "invalid_input", truncated: no}
        end
        set rd_page_title to MarkdownHtml.explicit_title_text(f3_title)
        if trim(rd_page_title) is "" then
            set rd_page_title to MarkdownHtml.document_title(rd_document)
        end
        if MarkdownInline.escaped_byte_upper_bound(rd_page_title) > MAX_HTML_OUTPUT_BYTES then
            give back {ok: no, html: MarkdownHtml.fallback_document_html(), error: "rendered HTML document is too large", error_code: "too_large", truncated: yes}
        end
        set rd_fragment_result to MarkdownHtml.render_fragment_result(rd_document)
        if rd_fragment_result.ok is no then
            give back {ok: no, html: MarkdownHtml.fallback_document_with_title(rd_page_title, rd_document), error: rd_fragment_result.error, error_code: rd_fragment_result.error_code, truncated: rd_fragment_result.truncated}
        end
        set rd_lines to []
        append("rd_lines", "<!DOCTYPE html>")
        append("rd_lines", "<html lang=\"en\">")
        append("rd_lines", "<head>")
        append("rd_lines", "<meta charset=\"utf-8\">")
        append("rd_lines", "<meta name=\"viewport\" content=\"width=device-width, initial-scale=1\">")
        append("rd_lines", "<title>" + MarkdownInline.escape_html(rd_page_title) + "</title>")
        append("rd_lines", "<style>body{font-family:system-ui,sans-serif;max-width:52rem;margin:2rem auto;padding:0 1rem;line-height:1.55;color:#1f2328}pre{background:#f6f8fa;padding:1rem;overflow:auto;border-radius:6px}code{font-family:ui-monospace,monospace}blockquote{border-left:4px solid #d0d7de;margin:0;padding-left:1rem;color:#57606a}table{border-collapse:collapse}td,th{border:1px solid #d0d7de;padding:.35rem .6rem}</style>")
        append("rd_lines", "</head>")
        append("rd_lines", "<body>")
        append("rd_lines", "<main>")
        if rd_fragment_result.html is not "" then
            append("rd_lines", rd_fragment_result.html)
        end
        append("rd_lines", "</main>")
        append("rd_lines", "</body>")
        append("rd_lines", "</html>")
        set rd_output to join(rd_lines, "\n")
        if MarkdownHtml.text_byte_size(rd_output) > MAX_HTML_OUTPUT_BYTES then
            give back {ok: no, html: MarkdownHtml.fallback_document_html(), error: "rendered HTML document is too large", error_code: "too_large", truncated: yes}
        end
        give back {ok: yes, html: rd_output, error: "", error_code: "", truncated: no}
    end

    to render_document(f3_value, f3_title)
        try
            give back MarkdownHtml.render_document_inner(f3_value, f3_title)
        catch error
            give back "<!DOCTYPE html>\n<html lang=\"en\"><head><meta charset=\"utf-8\"><title>Markdown</title></head><body><main></main></body></html>"
        end
    end

    to render_document_inner(f3_value, f3_title)
        set f3_result to MarkdownHtml.render_document_result_inner(f3_value, f3_title)
        if is_record(f3_result) is yes then
            if is_text(f3_result.html) is yes and f3_result.html is not "" then
                give back f3_result.html
            end
        end
        give back MarkdownHtml.fallback_document_html()
    end

    to to_html(f4_value, f4_title)
        import MarkdownInline
        import MarkdownParser
        give back MarkdownHtml.render_document(f4_value, f4_title)
    end

    export all
end
