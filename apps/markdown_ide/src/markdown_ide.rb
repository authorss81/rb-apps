import MarkdownInline
import MarkdownParser
import MarkdownHtml
import MarkdownEditor
import MarkdownStore

module MarkdownIde

    constant MI_MAX_REPEAT_BYTES to 16777216
    constant MI_TERMINAL_LINE_PATTERN to "[\u0000-\u001f\u007f-\u009f\u00ad\u061c\u180e\u200b-\u200f\u2028\u2029\u202a-\u202e\u2060-\u206f\ufeff]"
    constant MI_TERMINAL_TEXT_PATTERN to "[\u0000-\u0008\u000b-\u001f\u007f-\u009f\u00ad\u061c\u180e\u200b-\u200f\u2028\u2029\u202a-\u202e\u2060-\u206f\ufeff]"
    constant MI_MAX_RENDER_LINES to 100000
    constant MI_MAX_RENDER_TABLE_CELLS to 100000
    constant MI_MAX_RENDER_BYTES to 16777216
    constant MI_RENDER_MARKER to "... (output truncated)"

    to render_text_bytes(rt_value)
        if is_text(rt_value) is no then
            give back 0
        end
        // Reject oversized character counts before UTF-8 byte conversion.
        if length(rt_value) > MI_MAX_RENDER_BYTES then
            give back MI_MAX_RENDER_BYTES + 1
        end
        if length(rt_value) is 0 then
            give back 0
        end
        try
            if regex.is_match(rt_value, "[^\u0000-\u007f]") is no then
                give back length(rt_value)
            end
        catch error
        end
        try
            give back length(bytes.from_text(rt_value))
        catch error
            give back MI_MAX_RENDER_BYTES + 1
        end
    end

    to render_new_budget()
        give back {lines: [], bytes: 0, truncated: no}
    end

    to render_budget_add(rb_state, rb_line)
        if is_record(rb_state) is no then
            set rb_state to MarkdownIde.render_new_budget()
        end
        if type_of(rb_state.lines) is not "list" then
            set rb_state.lines to []
        end
        if rb_state.truncated is yes then
            give back rb_state
        end
        set rb_text to rb_line
        if is_text(rb_text) is no then
            if rb_text is nothing then
                set rb_text to ""
            else
                try
                    set rb_text to to_text(rb_text)
                catch error
                    set rb_text to ""
                end
            end
        end
        set rb_used to rb_state.bytes
        set rb_used_checked to MarkdownIde.finite_or_nothing(rb_used)
        if rb_used_checked is nothing then
            set rb_used to 0
        else if rb_used_checked < 0 then
            set rb_used to 0
        else
            set rb_used to floor(rb_used_checked)
        end
        set rb_size to MarkdownIde.render_text_bytes(rb_text)
        if rb_size < 0 or rb_size > MI_MAX_RENDER_BYTES then
            set rb_state.truncated to yes
            set rb_state.bytes to rb_used
            give back rb_state
        end
        set rb_ascii to no
        try
            if regex.is_match(rb_text, "[^\u0000-\u007f]") is no then
                set rb_ascii to yes
            end
        catch error
            set rb_ascii to no
        end
        // Account embedded line breaks against the same line/byte budget as
        // independently added lines so multiline editor, preview and HTML
        // payloads can never exceed MI_MAX_RENDER_LINES physical lines.
        set rb_parts to [rb_text]
        try
            if text.index_of(rb_text, "\n") is not nothing then
                set rb_parts to text.split(rb_text, "\n")
            end
        catch error
            set rb_parts to [rb_text]
        end
        set rb_lines to rb_state.lines
        set rb_truncated to no
        set rb_index to 0
        while rb_index < length(rb_parts)
            if rb_truncated is yes then
                break
            end
            set rb_part to rb_parts[rb_index]
            if is_text(rb_part) is no then
                set rb_part to ""
            end
            set rb_part_size to MarkdownIde.render_text_bytes(rb_part)
            if rb_ascii is yes then
                set rb_part_size to length(rb_part)
            end
            if rb_part_size < 0 or rb_part_size > MI_MAX_RENDER_BYTES then
                set rb_truncated to yes
                break
            end
            if length(rb_lines) >= MI_MAX_RENDER_LINES or rb_used + rb_part_size + 1 > MI_MAX_RENDER_BYTES - 64 then
                set rb_truncated to yes
                break
            end
            append("rb_lines", rb_part)
            set rb_used to rb_used + rb_part_size + 1
            set rb_index to rb_index + 1
        end
        set rb_state.lines to rb_lines
        if rb_truncated is yes then
            set rb_state.truncated to yes
        end
        set rb_state.bytes to rb_used
        give back rb_state
    end

    to render_budget_finish(rb_state)
        if is_record(rb_state) is no then
            give back ""
        end
        set rb_lines to []
        if type_of(rb_state.lines) is "list" then
            set rb_lines to rb_state.lines
        end
        set rb_has_embedded to no
        for each rb_raw_line in rb_lines
            if is_text(rb_raw_line) is yes then
                try
                    if text.index_of(rb_raw_line, "\n") is not nothing then
                        set rb_has_embedded to yes
                        break
                    end
                catch error
                end
            end
        end
        if rb_has_embedded is no and length(rb_lines) <= MI_MAX_RENDER_LINES then
            if rb_state.truncated is yes then
                // Reserve one line slot for the truncation marker so the
                // finished render never exceeds MI_MAX_RENDER_LINES lines.
                set rb_content to MarkdownIde.render_items(rb_lines, MI_MAX_RENDER_LINES - 1)
                set rb_tail to rb_content
                append("rb_tail", MI_RENDER_MARKER)
                give back join(rb_tail, "\n")
            end
            give back join(rb_lines, "\n")
        end
        // Re-account every entry through the line/byte budget so embedded
        // newlines or oversized direct inputs are also bounded.
        set rb_flat to MarkdownIde.render_new_budget()
        for each rb_raw_line in rb_lines
            if rb_flat.truncated is yes then
                break
            end
            set rb_flat to MarkdownIde.render_budget_add(rb_flat, rb_raw_line)
        end
        if rb_state.truncated is yes then
            set rb_flat.truncated to yes
        end
        set rb_lines to rb_flat.lines
        if rb_flat.truncated is yes then
            set rb_content to MarkdownIde.render_items(rb_lines, MI_MAX_RENDER_LINES - 1)
            set rb_tail to rb_content
            append("rb_tail", MI_RENDER_MARKER)
            give back join(rb_tail, "\n")
        end
        give back join(rb_lines, "\n")
    end

    to render_bound_lines(rbl_lines)
        import MarkdownEditor
        set rbl_output to []
        set rbl_used to 0
        set rbl_truncated to no
        if type_of(rbl_lines) is not "list" then
            give back {lines: rbl_output, truncated: no}
        end
        if length(rbl_lines) > MI_MAX_RENDER_LINES then
            set rbl_truncated to yes
        end
        for each rbl_line in MarkdownIde.render_items(rbl_lines, MI_MAX_RENDER_LINES)
            set rbl_text to MarkdownEditor.safe_text(rbl_line)
            set rbl_size to MarkdownIde.render_text_bytes(rbl_text)
            if rbl_used + rbl_size + 1 > MI_MAX_RENDER_BYTES - 64 then
                set rbl_truncated to yes
                break
            end
            append("rbl_output", rbl_text)
            set rbl_used to rbl_used + rbl_size + 1
        end
        give back {lines: rbl_output, truncated: rbl_truncated}
    end

    to render_push(rp_lines, rp_line)
        set rp_copy to []
        if type_of(rp_lines) is "list" then
            set rp_copy to MarkdownIde.render_items(rp_lines, MI_MAX_RENDER_LINES)
        end
        if length(rp_copy) < MI_MAX_RENDER_LINES then
            append("rp_copy", rp_line)
        end
        give back rp_copy
    end

    to render_items(ri_value, ri_limit)
        set ri_output to []
        if type_of(ri_value) is not "list" then
            give back ri_output
        end
        set ri_limit_value to MarkdownIde.finite_or_nothing(ri_limit)
        if ri_limit_value is nothing then
            give back ri_output
        end
        if ri_limit_value < 0 then
            give back ri_output
        end
        set ri_limit_value to floor(ri_limit_value)
        set ri_index to 0
        while ri_index < length(ri_value) and ri_index < ri_limit_value
            append("ri_output", ri_value[ri_index])
            set ri_index to ri_index + 1
        end
        give back ri_output
    end

    to render_items_limited(ri_value, ri_limit)
        set ri_output to MarkdownIde.render_items(ri_value, ri_limit)
        set ri_truncated to no
        if type_of(ri_value) is "list" then
            set ri_limit_value to MarkdownIde.finite_or_nothing(ri_limit)
            if ri_limit_value is nothing then
                set ri_limit_value to 0
            else if ri_limit_value < 0 then
                set ri_limit_value to 0
            else
                set ri_limit_value to floor(ri_limit_value)
            end
            if length(ri_value) > ri_limit_value then
                set ri_truncated to yes
            end
        end
        give back {items: ri_output, truncated: ri_truncated}
    end

    to render_block_lines(rbl_text, rbl_limit)
        set rbl_output to []
        if is_text(rbl_text) is no then
            give back rbl_output
        end
        set rbl_limit_value to MarkdownIde.finite_or_nothing(rbl_limit)
        if rbl_limit_value is nothing then
            give back rbl_output
        end
        if rbl_limit_value < 0 then
            give back rbl_output
        end
        set rbl_limit_value to floor(rbl_limit_value)
        set rbl_size to MarkdownIde.render_text_bytes(rbl_text)
        if rbl_size < 0 or rbl_size > MI_MAX_RENDER_BYTES then
            give back ["... (content truncated)"]
        end
        set rbl_line_count to 0
        try
            set rbl_line_count to text.count(rbl_text, "\n") + 1
        catch error
            set rbl_line_count to 0
        end
        if rbl_line_count > rbl_limit_value then
            give back ["... (content truncated)"]
        end
        try
            give back text.split(rbl_text, "\n")
        catch error
            give back ["... (content truncated)"]
        end
    end

    to render_text_exceeds_lines(rtl_text, rtl_limit)
        if is_text(rtl_text) is no then
            give back no
        end
        set rtl_limit_value to MarkdownIde.finite_or_nothing(rtl_limit)
        if rtl_limit_value is nothing then
            give back yes
        end
        if rtl_limit_value < 0 then
            give back yes
        end
        set rtl_size to MarkdownIde.render_text_bytes(rtl_text)
        if rtl_size < 0 or rtl_size > MI_MAX_RENDER_BYTES then
            give back yes
        end
        try
            set rtl_count to text.count(rtl_text, "\n") + 1
        catch error
            give back yes
        end
        give back rtl_count > floor(rtl_limit_value)
    end

    to finite_or_nothing(fv_value)
        if is_number(fv_value) is no then
            give back nothing
        end
        if fv_value is not fv_value then
            give back nothing
        end
        if fv_value > 9007199254740991 or fv_value < -9007199254740991 then
            give back nothing
        end
        give back fv_value
    end

    to safe_slice(f0_value, f0_start, f0_count)
        import MarkdownInline
        import MarkdownParser
        import MarkdownHtml
        import MarkdownEditor
        if is_text(f0_value) is no then
            give back ""
        end
        set f0_start_value to MarkdownIde.finite_or_nothing(f0_start)
        set f0_count_value to MarkdownIde.finite_or_nothing(f0_count)
        if f0_start_value is nothing or f0_count_value is nothing then
            give back ""
        end
        set f0_start to f0_start_value
        set f0_count to f0_count_value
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
        set f0_sliced to ""
        try
            set f0_sliced to text.slice(f0_value, f0_safe_start, f0_safe_count)
        catch error
            give back ""
        end
        // Validate only the bounded slice instead of round-tripping the whole
        // source text through UTF-8 byte conversion.
        if MarkdownIde.terminal_text_valid(f0_sliced) is no then
            give back ""
        end
        give back f0_sliced
    end

    to repeat_text(f1_value, f1_count)
        import MarkdownInline
        import MarkdownParser
        import MarkdownHtml
        import MarkdownEditor
        if is_text(f1_value) is no then
            give back ""
        end
        if MarkdownIde.finite_or_nothing(f1_count) is nothing then
            give back ""
        end
        if f1_count < 0 or f1_count > 100000 then
            give back ""
        end
        set f1_count to floor(f1_count)
        if f1_count is 0 or f1_value is "" then
            give back ""
        end
        set f1_unit_size to 0
        try
            set f1_unit_size to length(bytes.from_text(f1_value))
        catch error
            give back ""
        end
        if f1_unit_size > MI_MAX_REPEAT_BYTES then
            give back ""
        end
        if f1_unit_size * f1_count > MI_MAX_REPEAT_BYTES then
            give back ""
        end
        // Binary exponentiation keeps concatenation work logarithmic while the
        // byte budget above guarantees the result stays bounded.
        set f1_output to ""
        set f1_chunk to f1_value
        set f1_remaining to f1_count
        while f1_remaining > 0
            if f1_remaining - floor(f1_remaining / 2) * 2 is 1 then
                set f1_output to f1_output + f1_chunk
            end
            set f1_remaining to floor(f1_remaining / 2)
            if f1_remaining > 0 then
                set f1_chunk to f1_chunk + f1_chunk
            end
        end
        give back f1_output
    end

    to terminal_text_valid(tv_value)
        if is_text(tv_value) is no then
            give back no
        end
        if MarkdownIde.render_text_bytes(tv_value) > MI_MAX_RENDER_BYTES then
            give back no
        end
        try
            if regex.is_match(tv_value, "[^\u0000-\u007f]") is no then
                give back yes
            end
        catch error
        end
        try
            if bytes.text(bytes.from_text(tv_value)) is not tv_value then
                give back no
            end
        catch error
            give back no
        end
        give back yes
    end

    to terminal_line(tl_value)
        if is_text(tl_value) is no then
            if tl_value is nothing then
                set tl_value to ""
            else
                try
                    set tl_value to to_text(tl_value)
                catch error
                    set tl_value to ""
                end
            end
        end
        if MarkdownIde.render_text_bytes(tl_value) > MI_MAX_RENDER_BYTES then
            give back ""
        end
        if MarkdownIde.terminal_text_valid(tl_value) is no then
            give back ""
        end
        try
            if regex.is_match(tl_value, MI_TERMINAL_LINE_PATTERN) is no then
                give back tl_value
            end
            give back regex.replace(tl_value, MI_TERMINAL_LINE_PATTERN, "")
        catch error
            give back ""
        end
    end

    to terminal_text(tt_value)
        if is_text(tt_value) is no then
            if tt_value is nothing then
                set tt_value to ""
            else
                try
                    set tt_value to to_text(tt_value)
                catch error
                    set tt_value to ""
                end
            end
        end
        if MarkdownIde.render_text_bytes(tt_value) > MI_MAX_RENDER_BYTES then
            give back ""
        end
        if MarkdownIde.terminal_text_valid(tt_value) is no then
            give back ""
        end
        try
            if regex.is_match(tt_value, MI_TERMINAL_TEXT_PATTERN) is no then
                give back tt_value
            end
            give back regex.replace(tt_value, MI_TERMINAL_TEXT_PATTERN, "")
        catch error
            give back ""
        end
    end

    to render_outline(f2_document)
        import MarkdownInline
        import MarkdownParser
        import MarkdownHtml
        import MarkdownEditor
        set f2_out to MarkdownIde.render_new_budget()
        set f2_outline to []
        set f2_heading_total to 0
        set f2_source_truncated to no
        if is_record(f2_document) is yes then
            if type_of(f2_document.outline) is "list" then
                set f2_heading_total to length(f2_document.outline)
                set f2_outline_result to MarkdownIde.render_items_limited(f2_document.outline, MI_MAX_RENDER_LINES)
                set f2_outline to f2_outline_result.items
                if f2_outline_result.truncated is yes then
                    set f2_source_truncated to yes
                end
            end
        end
        set f2_out to MarkdownIde.render_budget_add(f2_out, "OUTLINE (" + to_text(f2_heading_total) + " headings)")
        if f2_heading_total is 0 then
            set f2_out to MarkdownIde.render_budget_add(f2_out, "  (no headings)")
        else
            for each f2_heading in f2_outline
                if f2_out.truncated is yes then
                    break
                end
                if is_record(f2_heading) is yes then
                    set f2_level to 1
                    if is_number(f2_heading.level) is yes then
                        if f2_heading.level is f2_heading.level and f2_heading.level >= 1 and f2_heading.level <= 6 then
                            set f2_level to floor(f2_heading.level)
                        end
                    end
                    set f2_indent to MarkdownIde.repeat_text("  ", f2_level - 1)
                    set f2_line_text to MarkdownIde.terminal_line(f2_heading.line)
                    if f2_line_text is "" then
                        set f2_line_text to "0"
                    end
                    set f2_out to MarkdownIde.render_budget_add(f2_out, f2_indent + "#" + to_text(f2_level) + " " + MarkdownIde.terminal_line(f2_heading.text) + "  (line " + f2_line_text + ")")
                end
            end
        end
        if f2_source_truncated is yes then
            set f2_out.truncated to yes
        end
        give back MarkdownIde.render_budget_finish(f2_out)
    end

    to render_work_guarded(rwg_limit, rwg_callback)
        import MarkdownInline
        MarkdownInline.work_begin(rwg_limit)
        set rwg_result to nothing
        try
            set rwg_result to rwg_callback()
        finally
            MarkdownInline.work_end()
        end
        give back rwg_result
    end

    to render_preview(f3_document)
        import MarkdownInline
        MarkdownInline.work_begin(1000000)
        set f3_preview_result to ""
        try
            set f3_preview_result to MarkdownIde.render_preview_inner(f3_document)
        catch error
            set f3_preview_result to "PREVIEW\n(render error)"
        finally
            MarkdownInline.work_end()
        end
        give back f3_preview_result
    end

    to render_preview_inner(f3_document)
        import MarkdownInline
        import MarkdownParser
        import MarkdownHtml
        import MarkdownEditor
        set f3_out to MarkdownIde.render_new_budget()
        set f3_out to MarkdownIde.render_budget_add(f3_out, "PREVIEW")
        if is_record(f3_document) is no then
            set f3_out to MarkdownIde.render_budget_add(f3_out, "(empty document)")
            give back MarkdownIde.render_budget_finish(f3_out)
        end
        if type_of(f3_document.blocks) is not "list" then
            set f3_out to MarkdownIde.render_budget_add(f3_out, "(empty document)")
            give back MarkdownIde.render_budget_finish(f3_out)
        end
        if length(f3_document.blocks) is 0 then
            set f3_out to MarkdownIde.render_budget_add(f3_out, "(empty document)")
            give back MarkdownIde.render_budget_finish(f3_out)
        end
        set f3_source_truncated to no
        set f3_blocks_result to MarkdownIde.render_items_limited(f3_document.blocks, MI_MAX_RENDER_LINES)
        if f3_blocks_result.truncated is yes then
            set f3_source_truncated to yes
        end
        set f3_aggregate_items to 0
        for each f3_block in f3_blocks_result.items
                    if f3_out.truncated is yes then
                        break
                    end
            if is_record(f3_block) is no then
                set f3_block to {type: "unknown"}
            end
            if f3_block.type is "heading" then
                set f3_level to 1
                if is_number(f3_block.level) is yes then
                    if f3_block.level is f3_block.level and f3_block.level >= 1 and f3_block.level <= 6 then
                        set f3_level to floor(f3_block.level)
                    end
                end
                set f3_out to MarkdownIde.render_budget_add(f3_out, MarkdownIde.repeat_text("#", f3_level) + " " + MarkdownIde.terminal_line(f3_block.text))
            else if f3_block.type is "paragraph" then
                set f3_out to MarkdownIde.render_budget_add(f3_out, MarkdownIde.terminal_line(f3_block.text))
            else if f3_block.type is "code" then
                set f3_language to MarkdownIde.terminal_line(f3_block.language)
                if f3_language is not "" then
                    set f3_out to MarkdownIde.render_budget_add(f3_out, "```" + f3_language)
                else
                    set f3_out to MarkdownIde.render_budget_add(f3_out, "```")
                end
                if is_text(f3_block.text) is yes then
                    if MarkdownIde.render_text_exceeds_lines(f3_block.text, MI_MAX_RENDER_LINES) is yes then
                        set f3_source_truncated to yes
                    end
                    for each f3_code_line in MarkdownIde.render_block_lines(f3_block.text, MI_MAX_RENDER_LINES)
                    if f3_out.truncated is yes then
                        break
                    end
                        set f3_out to MarkdownIde.render_budget_add(f3_out, MarkdownIde.terminal_line(f3_code_line))
                    end
                end
                set f3_out to MarkdownIde.render_budget_add(f3_out, "```")
            else if f3_block.type is "blockquote" then
                if is_text(f3_block.text) is yes then
                    if MarkdownIde.render_text_exceeds_lines(f3_block.text, MI_MAX_RENDER_LINES) is yes then
                        set f3_source_truncated to yes
                    end
                    for each f3_quote_line in MarkdownIde.render_block_lines(f3_block.text, MI_MAX_RENDER_LINES)
                    if f3_out.truncated is yes then
                        break
                    end
                        set f3_out to MarkdownIde.render_budget_add(f3_out, "> " + MarkdownIde.terminal_line(f3_quote_line))
                    end
                end
            else if f3_block.type is "list" then
                set f3_number to 1
                if is_number(f3_block.start) is yes then
                    if f3_block.start is f3_block.start and f3_block.start >= -9007199254740991 and f3_block.start <= 9007199254740991 then
                        set f3_number to floor(f3_block.start)
                    end
                end
                set f3_items to []
                set f3_items_truncated to no
                if type_of(f3_block.items) is "list" then
                    set f3_item_room to MI_MAX_RENDER_TABLE_CELLS - f3_aggregate_items
                    if f3_item_room < 0 then
                        set f3_item_room to 0
                    end
                    set f3_item_limit to MI_MAX_RENDER_LINES
                    if f3_item_room < f3_item_limit then
                        set f3_item_limit to f3_item_room
                    end
                    if length(f3_block.items) > f3_item_limit then
                        set f3_items_truncated to yes
                    end
                    set f3_items to MarkdownIde.render_items(f3_block.items, f3_item_limit)
                end
                if f3_block.ordered is yes and length(f3_items) > 0 then
                    // Keep every rendered ordered-list number inside the exact
                    // integer range instead of incrementing past 2^53 - 1.
                    set f3_max_start to 9007199254740991 - (length(f3_items) - 1)
                    if f3_number > f3_max_start then
                        set f3_number to f3_max_start
                    end
                end
                for each f3_item in f3_items
                    if f3_out.truncated is yes then
                        break
                    end
                    if f3_aggregate_items >= MI_MAX_RENDER_TABLE_CELLS then
                        set f3_items_truncated to yes
                        break
                    end
                    if MarkdownInline.work_charge(1) is no or MarkdownInline.work_failed() is yes then
                        set f3_items_truncated to yes
                        break
                    end
                    set f3_aggregate_items to f3_aggregate_items + 1
                    if is_record(f3_item) is no then
                        set f3_items_truncated to yes
                        break
                    end
                    if f3_block.ordered is yes then
                        set f3_out to MarkdownIde.render_budget_add(f3_out, to_text(f3_number) + ". " + MarkdownIde.terminal_line(f3_item.text))
                        if f3_number < 9007199254740991 then
                            set f3_number to f3_number + 1
                        end
                    else
                        set f3_out to MarkdownIde.render_budget_add(f3_out, "- " + MarkdownIde.terminal_line(f3_item.text))
                    end
                end
                if f3_items_truncated is yes then
                    set f3_out.truncated to yes
                end
            else if f3_block.type is "table" then
                set f3_header_cells to []
                set f3_cell_count to 0
                set f3_cell_bytes to 0
                set f3_table_truncated to no
                if type_of(f3_block.header) is "list" then
                    if length(f3_block.header) > MI_MAX_RENDER_LINES then
                        set f3_table_truncated to yes
                    else
                        for each f3_cell in MarkdownIde.render_items(f3_block.header, MI_MAX_RENDER_LINES)
                            if f3_out.truncated is yes then
                                break
                            end
                            if f3_cell_count >= MI_MAX_RENDER_TABLE_CELLS then
                                set f3_table_truncated to yes
                                break
                            end
                            if MarkdownInline.work_failed() is yes then
                                set f3_table_truncated to yes
                                break
                            end
                            set f3_remaining to MI_MAX_RENDER_BYTES - 64 - f3_cell_bytes
                            if f3_remaining < 0 then
                                set f3_remaining to 0
                            end
                            set f3_cell_result to MarkdownInline.plain_limited_result(f3_cell, f3_remaining)
                            if is_record(f3_cell_result) is no or f3_cell_result.ok is no or MarkdownInline.work_failed() is yes then
                                set f3_table_truncated to yes
                                break
                            end
                            set f3_plain to f3_cell_result.text
                            set f3_cell_size to MarkdownIde.render_text_bytes(f3_plain) + 3
                            if f3_cell_bytes + f3_cell_size > MI_MAX_RENDER_BYTES - 64 then
                                set f3_table_truncated to yes
                                break
                            end
                            set f3_cell_bytes to f3_cell_bytes + f3_cell_size
                            append("f3_header_cells", MarkdownIde.terminal_line(f3_plain))
                            set f3_cell_count to f3_cell_count + 1
                        end
                    end
                    if f3_out.truncated is yes then
                        set f3_table_truncated to yes
                    end
                end
                set f3_out to MarkdownIde.render_budget_add(f3_out, "| " + join(f3_header_cells, " | ") + " |")
                set f3_aligns to []
                if type_of(f3_block.aligns) is "list" and f3_table_truncated is no then
                    if length(f3_block.aligns) > MI_MAX_RENDER_LINES then
                        set f3_table_truncated to yes
                    else
                        for each f3_align in MarkdownIde.render_items(f3_block.aligns, MI_MAX_RENDER_LINES)
                            if f3_out.truncated is yes then
                                break
                            end
                            if f3_cell_count >= MI_MAX_RENDER_TABLE_CELLS then
                                set f3_table_truncated to yes
                                break
                            end
                            if MarkdownInline.work_charge(1) is no or MarkdownInline.work_failed() is yes then
                                set f3_table_truncated to yes
                                break
                            end
                            if is_text(f3_align) is yes then
                                set f3_align_bytes to MarkdownIde.render_text_bytes(f3_align)
                                if f3_align_bytes < 0 or f3_align_bytes > MI_MAX_RENDER_BYTES then
                                    set f3_table_truncated to yes
                                    break
                                end
                            end
                            set f3_align_text to MarkdownIde.terminal_line(f3_align)
                            if is_text(f3_align) is no and f3_align is not nothing and f3_align_text is "" then
                                set f3_table_truncated to yes
                                break
                            end
                            set f3_cell_size to MarkdownIde.render_text_bytes(f3_align_text)
                            if f3_cell_size < 0 or f3_cell_size > MI_MAX_RENDER_BYTES then
                                set f3_table_truncated to yes
                                break
                            end
                            set f3_cell_size to f3_cell_size + 3
                            if f3_cell_bytes + f3_cell_size > MI_MAX_RENDER_BYTES - 64 then
                                set f3_table_truncated to yes
                                break
                            end
                            set f3_cell_bytes to f3_cell_bytes + f3_cell_size
                            append("f3_aligns", f3_align_text)
                            set f3_cell_count to f3_cell_count + 1
                        end
                    end
                end
                set f3_out to MarkdownIde.render_budget_add(f3_out, "| " + join(f3_aligns, " | ") + " |")
                if type_of(f3_block.rows) is "list" and f3_table_truncated is no then
                    if length(f3_block.rows) > MI_MAX_RENDER_LINES then
                        set f3_table_truncated to yes
                    else
                        for each f3_row in MarkdownIde.render_items(f3_block.rows, MI_MAX_RENDER_LINES)
                            if f3_out.truncated is yes then
                                break
                            end
                            set f3_row_cells to []
                            if type_of(f3_row) is "list" then
                                if length(f3_row) > MI_MAX_RENDER_LINES then
                                    set f3_table_truncated to yes
                                else
                                    for each f3_cell in MarkdownIde.render_items(f3_row, MI_MAX_RENDER_LINES)
                                        if f3_out.truncated is yes then
                                            break
                                        end
                                        if f3_cell_count >= MI_MAX_RENDER_TABLE_CELLS then
                                            set f3_table_truncated to yes
                                            break
                                        end
                                        if MarkdownInline.work_failed() is yes then
                                            set f3_table_truncated to yes
                                            break
                                        end
                                        set f3_remaining to MI_MAX_RENDER_BYTES - 64 - f3_cell_bytes
                                        if f3_remaining < 0 then
                                            set f3_remaining to 0
                                        end
                                        set f3_cell_result to MarkdownInline.plain_limited_result(f3_cell, f3_remaining)
                                        if is_record(f3_cell_result) is no or f3_cell_result.ok is no or MarkdownInline.work_failed() is yes then
                                            set f3_table_truncated to yes
                                            break
                                        end
                                        set f3_plain to f3_cell_result.text
                                        set f3_cell_size to MarkdownIde.render_text_bytes(f3_plain) + 3
                                        if f3_cell_bytes + f3_cell_size > MI_MAX_RENDER_BYTES - 64 then
                                            set f3_table_truncated to yes
                                            break
                                        end
                                        set f3_row_text to MarkdownIde.terminal_line(f3_plain)
                                        set f3_row_size to MarkdownIde.render_text_bytes(f3_row_text) + 3
                                        if f3_cell_bytes + f3_row_size > MI_MAX_RENDER_BYTES - 64 then
                                            set f3_table_truncated to yes
                                            break
                                        end
                                        set f3_cell_bytes to f3_cell_bytes + f3_row_size
                                        append("f3_row_cells", f3_row_text)
                                        set f3_cell_count to f3_cell_count + 1
                                    end
                                end
                            end
                            if f3_table_truncated is yes then
                                break
                            end
                            set f3_out to MarkdownIde.render_budget_add(f3_out, "| " + join(f3_row_cells, " | ") + " |")
                        end
                    end
                    if f3_out.truncated is yes then
                        set f3_table_truncated to yes
                    end
                end
                if f3_table_truncated is yes then
                    set f3_out to MarkdownIde.render_budget_add(f3_out, "... (table truncated)")
                end
            else if f3_block.type is "hr" then
                set f3_out to MarkdownIde.render_budget_add(f3_out, "---")
            end
            set f3_out to MarkdownIde.render_budget_add(f3_out, "")
        end
        if f3_source_truncated is yes then
            set f3_out.truncated to yes
        end
        set f3_finished to MarkdownIde.render_budget_finish(f3_out)
        give back f3_finished
    end

    to editor_heading(f4_state)
        import MarkdownInline
        import MarkdownParser
        import MarkdownHtml
        import MarkdownEditor
        if is_record(f4_state) is no then
            give back "markdown_ide  (untitled)  line 1, col 1"
        end
        set f4_path_text to "(untitled)"
        if f4_state.path is not nothing then
            set f4_path_text to MarkdownIde.terminal_line(f4_state.path)
        end
        set f4_dirty_text to ""
        if f4_state.dirty is yes then
            set f4_dirty_text to "  [modified]"
        end
        set f4_line to 0
        if MarkdownIde.finite_or_nothing(f4_state.cursor_line) is not nothing then
            set f4_line to floor(f4_state.cursor_line)
            if f4_line < 0 then
                set f4_line to 0
            end
            if f4_line > 9007199254740990 then
                set f4_line to 9007199254740990
            end
        end
        set f4_col to 0
        if MarkdownIde.finite_or_nothing(f4_state.cursor_col) is not nothing then
            set f4_col to floor(f4_state.cursor_col)
            if f4_col < 0 then
                set f4_col to 0
            end
            if f4_col > 9007199254740990 then
                set f4_col to 9007199254740990
            end
        end
        give back "markdown_ide  " + f4_path_text + "  line " + to_text(f4_line + 1) + ", col " + to_text(f4_col + 1) + f4_dirty_text
    end

    to render_editor(f5_state)
        import MarkdownInline
        import MarkdownParser
        import MarkdownHtml
        import MarkdownEditor
        if is_record(f5_state) is no then
            set f5_state to MarkdownEditor.new_editor("", nothing)
        end
        if type_of(f5_state.lines) is not "list" then
            set f5_state to MarkdownEditor.new_editor("", nothing)
        end
        // Render from a detached bounded view: sanitizing lines and clamping
        // the cursor must never rewrite the caller's editor state, and aliased
        // oversized lines must not amplify parsing into unbounded memory.
        set f5_bounded to MarkdownIde.render_bound_lines(f5_state.lines)
        set f5_view to {lines: f5_bounded.lines, cursor_line: f5_state.cursor_line, cursor_col: f5_state.cursor_col, path: f5_state.path, dirty: f5_state.dirty, message: f5_state.message, baseline_kind: f5_state.baseline_kind, baseline_hash: f5_state.baseline_hash, ends_with_newline: f5_state.ends_with_newline}
        set f5_clean_lines to []
        for each f5_line in f5_view.lines
            append("f5_clean_lines", MarkdownEditor.safe_text(f5_line))
        end
        set f5_view.lines to f5_clean_lines
        set f5_view to MarkdownEditor.clamp_column(f5_view)
        set f5_document to MarkdownEditor.editor_document(f5_view)
        set f5_out to MarkdownIde.render_new_budget()
        set f5_out to MarkdownIde.render_budget_add(f5_out, MarkdownIde.editor_heading(f5_view))
        set f5_out to MarkdownIde.render_budget_add(f5_out, "EDITOR")
        set f5_index to 0
        while f5_index < length(f5_view.lines)
            if f5_out.truncated is yes then
                break
            end
            set f5_marker to " "
            if f5_index is f5_view.cursor_line then
                set f5_marker to ">"
            end
            set f5_number to text.pad(to_text(f5_index + 1), 4, " ")
            set f5_out to MarkdownIde.render_budget_add(f5_out, f5_marker + " " + f5_number + " | " + MarkdownIde.terminal_line(f5_view.lines[f5_index]))
            set f5_index to f5_index + 1
        end
        set f5_message_text to ""
        if is_text(f5_view.message) is yes then
            set f5_message_text to MarkdownIde.terminal_line(f5_view.message)
        end
        if f5_message_text is not "" then
            set f5_out to MarkdownIde.render_budget_add(f5_out, "STATUS: " + f5_message_text)
        end
        set f5_out to MarkdownIde.render_budget_add(f5_out, "")
        set f5_outline_text to MarkdownIde.render_outline(f5_document)
        for each f5_outline_line in MarkdownIde.render_block_lines(f5_outline_text, MI_MAX_RENDER_LINES)
            if f5_out.truncated is yes then
                break
            end
            set f5_out to MarkdownIde.render_budget_add(f5_out, f5_outline_line)
        end
        if f5_bounded.truncated is yes then
            set f5_out.truncated to yes
        end
        give back MarkdownIde.render_budget_finish(f5_out)
    end

    to render_screen(f6_state)
        import MarkdownInline
        import MarkdownParser
        import MarkdownHtml
        import MarkdownEditor
        if is_record(f6_state) is no then
            set f6_state to MarkdownEditor.new_editor("", nothing)
        end
        if type_of(f6_state.lines) is not "list" then
            set f6_state to MarkdownEditor.new_editor("", nothing)
        end
        set f6_view to f6_state
        set f6_bounded to MarkdownIde.render_bound_lines(f6_state.lines)
        set f6_state_lines to f6_bounded.lines
        set f6_document to MarkdownEditor.editor_document({lines: f6_state_lines, cursor_line: f6_state.cursor_line, cursor_col: f6_state.cursor_col, ends_with_newline: f6_state.ends_with_newline})
        set f6_html_result to MarkdownHtml.render_fragment_result(f6_document)
        set f6_html to ""
        if f6_html_result.ok is yes then
            set f6_html to MarkdownIde.terminal_text(f6_html_result.html)
        else
            set f6_html to "[HTML PREVIEW ERROR: " + MarkdownIde.terminal_text(f6_html_result.error) + "]"
        end
        set f6_out to MarkdownIde.render_new_budget()
        set f6_out to MarkdownIde.render_budget_add(f6_out, MarkdownIde.render_editor(f6_state))
        set f6_out to MarkdownIde.render_budget_add(f6_out, "")
        set f6_out to MarkdownIde.render_budget_add(f6_out, "HTML PREVIEW")
        set f6_out to MarkdownIde.render_budget_add(f6_out, f6_html)
        if f6_bounded.truncated is yes then
            set f6_out.truncated to yes
        end
        give back MarkdownIde.render_budget_finish(f6_out)
    end

    to usage()
        import MarkdownInline
        import MarkdownParser
        import MarkdownHtml
        import MarkdownEditor
        set f7_lines to []
        append("f7_lines", "markdown_ide - live terminal markdown editor with an AST outline and HTML preview")
        append("f7_lines", "")
        append("f7_lines", "Usage:")
        append("f7_lines", "  rb run src/main.rb [FILE]              open the live line editor")
        append("f7_lines", "  rb run src/main.rb --outline FILE      print the heading outline")
        append("f7_lines", "  rb run src/main.rb --html FILE         print a full HTML document")
        append("f7_lines", "  rb run src/main.rb --preview FILE      print the terminal preview")
        append("f7_lines", "  rb run src/main.rb --check FILE        parse and summarise FILE")
        append("f7_lines", "  rb run src/main.rb --init FILE [TITLE] create a new markdown file")
        append("f7_lines", "  rb run src/main.rb --set-line FILE N TEXT")
        append("f7_lines", "  rb run src/main.rb --delete-line FILE N")
        append("f7_lines", "  rb run src/main.rb --append FILE TEXT")
        append("f7_lines", "  rb run src/main.rb --insert FILE N COL TEXT")
        append("f7_lines", "  rb run src/main.rb --get-line FILE N    print line N")
        append("f7_lines", "  rb run src/main.rb --verify FILE        validate FILE and print a parse summary")
        append("f7_lines", "  rb run src/main.rb --hash FILE          print the SHA-256 content hash")
        append("f7_lines", "  rb run src/main.rb --backup FILE        copy FILE to FILE.bak atomically")
        append("f7_lines", "  rb run src/main.rb --recover FILE       restore FILE from FILE.bak when needed")
        append("f7_lines", "  rb run src/main.rb --session-save FILE [SESSION]")
        append("f7_lines", "  rb run src/main.rb --session-load SESSION")
        append("f7_lines", "  rb run src/main.rb --session-clear SESSION")
        append("f7_lines", "  rb run src/main.rb --session-restore SESSION")
        append("f7_lines", "  rb run src/main.rb --stats FILE        report lines, words, chars and blocks")
        append("f7_lines", "  rb run src/main.rb --search FILE TEXT  print matching lines with positions")
        append("f7_lines", "  rb run src/main.rb --replace FILE FROM TO")
        append("f7_lines", "  rb run src/main.rb --restore FILE      restore FILE from FILE.bak")
        append("f7_lines", "  rb run src/main.rb --lock-status FILE  show the advisory lock state")
        append("f7_lines", "  rb run src/main.rb --lock-acquire FILE [SESSION]  take the advisory lock")
        append("f7_lines", "  rb run src/main.rb --lock-refresh FILE [SESSION]  renew the advisory lock")
        append("f7_lines", "  rb run src/main.rb --lock-release FILE [SESSION]  release the advisory lock")
        append("f7_lines", "  rb run src/main.rb --lock-remove-stale FILE        remove only a stale lock")
        append("f7_lines", "  rb run src/main.rb --clean FILE        remove stale locks and temp files")
        append("f7_lines", "  rb run src/main.rb -- FILE              open a file whose name starts with '-'")
        append("f7_lines", "  rb run src/main.rb --version            show the version")
        append("f7_lines", "  rb run src/main.rb --help              show this help")
        append("f7_lines", "")
        append("f7_lines", "Live editor commands:")
        append("f7_lines", "  text                  insert text and start a new line")
        append("f7_lines", "  :insert TEXT          insert TEXT at the cursor")
        append("f7_lines", "  :append TEXT          append TEXT to the current line")
        append("f7_lines", "  :set TEXT             replace the current line")
        append("f7_lines", "  :open TEXT            open a new line below")
        append("f7_lines", "  :delete               delete the current line")
        append("f7_lines", "  :goto N [COL]         move the cursor")
        append("f7_lines", "  :outline              print the AST outline")
        append("f7_lines", "  :preview              print the terminal preview")
        append("f7_lines", "  :html                 print the HTML preview")
        append("f7_lines", "  :w [FILE]             save the document atomically")
        append("f7_lines", "  :verify               validate the document and show its hash")
        append("f7_lines", "  :backup               copy the document to FILE.bak")
        append("f7_lines", "  :stats                show document line, word and block counts")
        append("f7_lines", "  :search TEXT          find TEXT in the document")
        append("f7_lines", "  :replace FROM TO      replace every FROM with TO")
        append("f7_lines", "  :duplicate            duplicate the current line")
        append("f7_lines", "  :move-up / :move-down reorder the current line")
        append("f7_lines", "  :indent [PREFIX]      prefix the current line (default two spaces)")
        append("f7_lines", "  :dedent [N]           remove up to N leading spaces")
        append("f7_lines", "  :trim                 strip trailing whitespace from every line")
        append("f7_lines", "  :lock                 show the advisory lock state")
        append("f7_lines", "  :clean                remove stale locks and temporary files")
        append("f7_lines", "  :recover              restore the document from FILE.bak when needed")
        append("f7_lines", "  :session [FILE]       persist the editor session")
        append("f7_lines", "  :restore FILE         load a persisted session")
        append("f7_lines", "  :o FILE               open FILE")
        append("f7_lines", "  :q / :q!              quit (refuses unsaved changes unless forced)")
        append("f7_lines", "  :wq                   save and quit")
        append("f7_lines", "")
        append("f7_lines", "The core exposes line-oriented input only, so each live command is entered")
        append("f7_lines", "followed by Enter instead of being handled as a raw keypress.")
        give back join(f7_lines, "\n")
    end

    to ok_result(f8_output, f8_changed)
        import MarkdownInline
        import MarkdownParser
        import MarkdownHtml
        import MarkdownEditor
        give back {ok: yes, output: MarkdownIde.terminal_text(f8_output), message: "", changed: f8_changed, interactive: no, state: nothing, quit: no}
    end

    to info_result(ir_state, ir_output, ir_changed)
        import MarkdownInline
        import MarkdownParser
        import MarkdownHtml
        import MarkdownEditor
        set ir_result to MarkdownIde.ok_result(ir_output, ir_changed)
        set ir_result.state to ir_state
        give back ir_result
    end

    to mutation_snapshot(ms_state)
        import MarkdownInline
        import MarkdownParser
        import MarkdownHtml
        import MarkdownEditor
        if is_record(ms_state) is no then
            give back {ok: no, text: "", cursor_line: -1, cursor_col: -1, ends_with_newline: no, path: nothing}
        end
        give back {
            ok: ms_state.ok,
            text: MarkdownEditor.text_of(ms_state),
            cursor_line: ms_state.cursor_line,
            cursor_col: ms_state.cursor_col,
            ends_with_newline: ms_state.ends_with_newline,
            path: ms_state.path
        }
    end

    to mutation_snapshot_changed(ms_before, ms_after)
        import MarkdownEditor
        if is_record(ms_before) is no or is_record(ms_after) is no then
            give back no
        end
        if ms_before.ok is not ms_after.ok then
            give back yes
        end
        if ms_before.text is not MarkdownEditor.text_of(ms_after) then
            give back yes
        end
        if ms_before.cursor_line is not ms_after.cursor_line then
            give back yes
        end
        if ms_before.cursor_col is not ms_after.cursor_col then
            give back yes
        end
        if ms_before.ends_with_newline is not ms_after.ends_with_newline then
            give back yes
        end
        if ms_before.path is not ms_after.path then
            give back yes
        end
        give back no
    end

    to editor_mutation_result(em_state, em_message, em_changed)
        if is_record(em_state) is yes then
            set em_error_flag to no
            if em_state.ok is no then
                set em_error_flag to yes
            end
            if is_text(em_state.error_code) is yes then
                if em_state.error_code is not "" and em_state.error_code is not "no_matches" and em_state.error_code is not "nothing_to_replace" then
                    set em_error_flag to yes
                end
            end
            if em_error_flag is yes then
                set em_error_message to em_message
                if is_text(em_state.message) is yes and em_state.message is not "" then
                    set em_error_message to em_state.message
                end
                set em_error to MarkdownIde.error_result(em_error_message)
                set em_error.state to em_state
                give back em_error
            end
        end
        set em_result to MarkdownIde.ok_result(em_message, em_changed)
        set em_result.state to em_state
        give back em_result
    end

    to error_result(f9_message)
        import MarkdownInline
        import MarkdownParser
        import MarkdownHtml
        import MarkdownEditor
        give back {ok: no, output: "", message: MarkdownIde.terminal_line(f9_message), changed: no, interactive: no, state: nothing, quit: no}
    end

    to interactive_result(f10_state)
        import MarkdownInline
        import MarkdownParser
        import MarkdownHtml
        import MarkdownEditor
        give back {ok: yes, output: "", message: "", changed: no, interactive: yes, state: f10_state, quit: no}
    end

    to parse_int(f11_value)
        import MarkdownInline
        import MarkdownParser
        import MarkdownHtml
        import MarkdownEditor
        if f11_value is nothing then
            give back nothing
        end
        set f11_source to f11_value
        if is_text(f11_value) is no then
            try
                set f11_source to to_text(f11_value)
            catch error
                give back nothing
            end
        end
        if is_text(f11_source) is no then
            give back nothing
        end
        if length(f11_source) > 4096 then
            give back nothing
        end
        if MarkdownIde.terminal_text_valid(f11_source) is no then
            give back nothing
        end
        set f11_text to ""
        try
            set f11_text to trim(f11_source)
        catch error
            give back nothing
        end
        if f11_text is "" then
            give back nothing
        end
        // Reject length before per-character slicing/validation so hostile
        // huge non-ASCII inputs never trigger a full UTF-8 round-trip.
        if length(f11_text) > 17 then
            give back nothing
        end
        set f11_start to 0
        set f11_first to MarkdownIde.safe_slice(f11_text, 0, 1)
        if f11_first is "-" or f11_first is "+" then
            set f11_start to 1
        end
        if f11_start >= length(f11_text) then
            give back nothing
        end
        if length(f11_text) - f11_start > 16 then
            give back nothing
        end
        set f11_i to f11_start
        while f11_i < length(f11_text)
            set f11_ch to MarkdownIde.safe_slice(f11_text, f11_i, 1)
            if f11_ch is "" then
                give back nothing
            end
            if text.index_of("0123456789", f11_ch) is nothing then
                give back nothing
            end
            set f11_i to f11_i + 1
        end
        set f11_number to nothing
        try
            set f11_number to to_number(f11_text)
        catch error
            give back nothing
        end
        if is_number(f11_number) is no then
            give back nothing
        end
        if f11_number is not f11_number then
            give back nothing
        end
        if floor(f11_number) is not f11_number then
            give back nothing
        end
        if f11_number > 9007199254740991 or f11_number < -9007199254740991 then
            give back nothing
        end
        give back f11_number
    end

    to command_text_code(ct_value)
        import MarkdownInline
        import MarkdownParser
        import MarkdownHtml
        import MarkdownEditor
        if is_text(ct_value) is no then
            give back "invalid_text"
        end
        set ct_utf8 to MarkdownInline.utf8_bounded_code(ct_value, MI_MAX_RENDER_BYTES)
        if ct_utf8 is not "" then
            give back ct_utf8
        end
        try
            if text.index_of(ct_value, bytes.text([0])) is not nothing then
                give back "nul"
            end
        catch error
            give back "invalid_utf8"
        end
        give back ""
    end

    to split_words(f12_value)
        import MarkdownInline
        import MarkdownParser
        import MarkdownHtml
        import MarkdownEditor
        if is_text(f12_value) is no then
            give back []
        end
        if MarkdownIde.command_text_code(f12_value) is not "" then
            give back []
        end
        set f12_output to []
        try
            set f12_normalized to text.replace(f12_value, "\t", " ")
            for each f12_part in text.split(trim(f12_normalized), " ")
                if f12_part is not "" then
                    append("f12_output", f12_part)
                end
            end
        catch error
            give back []
        end
        give back f12_output
    end

    to command_name(f13_value)
        import MarkdownInline
        import MarkdownParser
        import MarkdownHtml
        import MarkdownEditor
        if is_text(f13_value) is no then
            give back ""
        end
        if MarkdownIde.command_text_code(f13_value) is not "" then
            give back ""
        end
        try
            set f13_trimmed to trim(f13_value)
            set f13_space_at to text.index_of(f13_trimmed, " ")
            set f13_tab_at to text.index_of(f13_trimmed, "\t")
            if f13_space_at is nothing then
                set f13_space_at to f13_tab_at
            else if f13_tab_at is not nothing then
                if f13_tab_at < f13_space_at then
                    set f13_space_at to f13_tab_at
                end
            end
            if f13_space_at is nothing then
                give back lowercase(f13_trimmed)
            end
            give back lowercase(MarkdownIde.safe_slice(f13_trimmed, 0, f13_space_at))
        catch error
            give back ""
        end
    end

    to command_argument(f14_value)
        import MarkdownInline
        import MarkdownParser
        import MarkdownHtml
        import MarkdownEditor
        if is_text(f14_value) is no then
            give back ""
        end
        if MarkdownIde.command_text_code(f14_value) is not "" then
            give back ""
        end
        try
            set f14_trimmed to trim(f14_value)
            set f14_space_at to text.index_of(f14_trimmed, " ")
            set f14_tab_at to text.index_of(f14_trimmed, "\t")
            if f14_space_at is nothing then
                set f14_space_at to f14_tab_at
            else if f14_tab_at is not nothing then
                if f14_tab_at < f14_space_at then
                    set f14_space_at to f14_tab_at
                end
            end
            if f14_space_at is nothing then
                give back ""
            end
            give back trim(MarkdownIde.safe_slice(f14_trimmed, f14_space_at + 1, length(f14_trimmed) - f14_space_at - 1))
        catch error
            give back ""
        end
    end

    to apply_command(f15_state, f15_value)
        import MarkdownInline
        import MarkdownParser
        import MarkdownHtml
        import MarkdownEditor
        import MarkdownStore
        if is_record(f15_state) is no then
            give back MarkdownIde.error_result("invalid editor state.")
        end
        if is_text(f15_value) is no then
            give back MarkdownIde.error_result("command must be text.")
        end
        set f15_text_code to MarkdownIde.command_text_code(f15_value)
        if f15_text_code is "nul" then
            give back MarkdownIde.error_result("command contains NUL bytes.")
        end
        if f15_text_code is "too_large" then
            set f15_large_error to MarkdownIde.error_result("command is too large.")
            set f15_large_error.state to f15_state
            give back f15_large_error
        end
        if f15_text_code is not "" then
            give back MarkdownIde.error_result("command is not valid UTF-8 text.")
        end
        try
            set f15_command to trim(f15_value)
        catch error
            give back MarkdownIde.error_result("command is not valid UTF-8 text.")
        end
        if starts_with(f15_command, ":") then
            set f15_body to trim(MarkdownIde.safe_slice(f15_command, 1, length(f15_command) - 1))
            set f15_name to MarkdownIde.command_name(f15_body)
            set f15_argument to MarkdownIde.command_argument(f15_body)
            if f15_name is "help" then
                give back MarkdownIde.info_result(f15_state, MarkdownIde.usage(), no)
            end
            if f15_name is "outline" then
                give back MarkdownIde.info_result(f15_state, MarkdownIde.render_outline(MarkdownEditor.editor_document(f15_state)), no)
            end
            if f15_name is "preview" then
                give back MarkdownIde.info_result(f15_state, MarkdownIde.render_preview(MarkdownEditor.editor_document(f15_state)), no)
            end
            if f15_name is "html" then
                set f15_html_result to MarkdownEditor.editor_html_result(f15_state, nothing)
                if is_record(f15_html_result) is no or f15_html_result.ok is no then
                    set f15_html_error to "HTML rendering failed"
                    if is_record(f15_html_result) is yes and is_text(f15_html_result.error) is yes and f15_html_result.error is not "" then
                        set f15_html_error to f15_html_result.error
                    end
                    set f15_html_failed to MarkdownIde.error_result(f15_html_error)
                    set f15_html_failed.state to f15_state
                    give back f15_html_failed
                end
                give back MarkdownIde.info_result(f15_state, f15_html_result.html, no)
            end
            if f15_name is "status" then
                give back MarkdownIde.info_result(f15_state, MarkdownIde.render_editor(f15_state), no)
            end
            if f15_name is "stats" then
                set f15_stats to MarkdownIde.state_stats(f15_state)
                set f15_stats_text to to_text(f15_stats.lines) + " lines, " + to_text(f15_stats.words) + " words, " + to_text(f15_stats.characters) + " chars, " + to_text(f15_stats.blocks) + " blocks, " + to_text(f15_stats.headings) + " headings"
                if f15_state.path is not nothing then
                    set f15_stats_text to f15_stats_text + ", " + MarkdownStore.document_hash(MarkdownEditor.text_of(f15_state))
                end
                give back MarkdownIde.info_result(f15_state, f15_stats_text, no)
            end
            if f15_name is "search" then
                if f15_argument is "" then
                    give back MarkdownIde.error_result(":search needs text.")
                end
                set f15_search_result to MarkdownEditor.find_matches_result(f15_state, f15_argument)
                if f15_search_result.ok is no then
                    give back MarkdownIde.error_result("Search failed: " + f15_search_result.error)
                end
                set f15_search_path to "(untitled)"
                if f15_state.path is not nothing then
                    set f15_search_path to to_text(f15_state.path)
                end
                set f15_search_output to MarkdownIde.search_text_output(f15_search_path, f15_search_result.matches, f15_argument)
                if f15_search_result.truncated is yes then
                    set f15_search_output to f15_search_output + "\n... (search results truncated at 10000 matches)"
                end
                give back MarkdownIde.info_result(f15_state, f15_search_output, no)
            end
            if f15_name is "replace" then
                if f15_argument is "" then
                    give back MarkdownIde.error_result(":replace needs text to find.")
                end
                set f15_before to MarkdownIde.mutation_snapshot(f15_state)
                set f15_replace_parts to MarkdownIde.split_first(f15_argument)
                set f15_replace_result to MarkdownEditor.replace_all_text_result(f15_state, f15_replace_parts.first, f15_replace_parts.rest)
                if f15_replace_result.ok is no then
                    set f15_replace_error to MarkdownIde.error_result(f15_replace_result.error)
                    set f15_replace_error.state to f15_replace_result.state
                    give back f15_replace_error
                end
                set f15_state to f15_replace_result.state
                give back MarkdownIde.editor_mutation_result(f15_state, f15_state.message, MarkdownIde.mutation_snapshot_changed(f15_before, f15_state))
            end
            if f15_name is "duplicate" then
                set f15_before to MarkdownIde.mutation_snapshot(f15_state)
                set f15_state to MarkdownEditor.duplicate_line(f15_state)
                give back MarkdownIde.editor_mutation_result(f15_state, "Duplicated line.", MarkdownIde.mutation_snapshot_changed(f15_before, f15_state))
            end
            if f15_name is "move-up" then
                set f15_before to MarkdownIde.mutation_snapshot(f15_state)
                set f15_state to MarkdownEditor.move_line_up(f15_state)
                give back MarkdownIde.editor_mutation_result(f15_state, "Moved line up.", MarkdownIde.mutation_snapshot_changed(f15_before, f15_state))
            end
            if f15_name is "move-down" then
                set f15_before to MarkdownIde.mutation_snapshot(f15_state)
                set f15_state to MarkdownEditor.move_line_down(f15_state)
                give back MarkdownIde.editor_mutation_result(f15_state, "Moved line down.", MarkdownIde.mutation_snapshot_changed(f15_before, f15_state))
            end
            if f15_name is "indent" then
                set f15_indent_prefix to f15_argument
                if f15_indent_prefix is "" then
                    set f15_indent_prefix to "  "
                end
                set f15_before to MarkdownIde.mutation_snapshot(f15_state)
                set f15_state to MarkdownEditor.indent_line(f15_state, f15_indent_prefix)
                give back MarkdownIde.editor_mutation_result(f15_state, "Indented line.", MarkdownIde.mutation_snapshot_changed(f15_before, f15_state))
            end
            if f15_name is "dedent" then
                set f15_dedent_count to 1
                if f15_argument is not "" then
                    set f15_parsed_dedent to MarkdownIde.parse_int(f15_argument)
                    if f15_parsed_dedent is nothing then
                        give back MarkdownIde.error_result(":dedent needs a positive whole number.")
                    end
                    if f15_parsed_dedent < 1 then
                        give back MarkdownIde.error_result(":dedent needs a positive whole number.")
                    end
                    set f15_dedent_count to f15_parsed_dedent
                end
                set f15_before to MarkdownIde.mutation_snapshot(f15_state)
                set f15_state to MarkdownEditor.dedent_line(f15_state, f15_dedent_count)
                give back MarkdownIde.editor_mutation_result(f15_state, "Dedented line.", MarkdownIde.mutation_snapshot_changed(f15_before, f15_state))
            end
            if f15_name is "trim" then
                set f15_before to MarkdownIde.mutation_snapshot(f15_state)
                set f15_state to MarkdownEditor.trim_trailing_whitespace(f15_state)
                give back MarkdownIde.editor_mutation_result(f15_state, f15_state.message, MarkdownIde.mutation_snapshot_changed(f15_before, f15_state))
            end
            if f15_name is "lock" then
                if f15_state.path is nothing then
                    give back MarkdownIde.error_result(":lock needs a saved document.")
                end
                set f15_lock_status to MarkdownStore.lock_status(f15_state.path)
                if f15_lock_status.ok is no then
                    give back MarkdownIde.error_result(f15_lock_status.error)
                end
                if f15_lock_status.present is no then
                    give back MarkdownIde.info_result(f15_state, "No lock file.", no)
                end
                set f15_lock_word to "live"
                if f15_lock_status.stale is yes then
                    set f15_lock_word to "stale"
                end
                give back MarkdownIde.info_result(f15_state, "Lock " + f15_lock_status.lock_path + " is " + f15_lock_word + ".", no)
            end
            if f15_name is "clean" then
                if f15_state.path is nothing then
                    give back MarkdownIde.error_result(":clean needs a saved document.")
                end
                set f15_clean to MarkdownIde.clean_file(f15_state.path)
                if f15_clean.ok is no then
                    set f15_clean_error to MarkdownIde.error_result(f15_clean.message)
                    set f15_clean_error.state to f15_state
                    give back f15_clean_error
                end
                set f15_result to MarkdownIde.ok_result(f15_clean.output, no)
                set f15_result.state to f15_state
                give back f15_result
            end
            if f15_name is "recover" then
                if f15_state.path is nothing then
                    give back MarkdownIde.error_result(":recover needs a saved document.")
                end
                if f15_state.dirty is yes then
                    give back MarkdownIde.error_result("Save or discard changes before :recover.")
                end
                set f15_recovered to MarkdownStore.load_document_with_recovery(f15_state.path)
                if f15_recovered.ok is no then
                    give back MarkdownIde.error_result(f15_recovered.error)
                end
                set f15_state to MarkdownEditor.new_editor(f15_recovered.text, f15_state.path)
                set f15_state.message to "Recovered from backup"
                set f15_result to MarkdownIde.ok_result("Recovered " + to_text(f15_state.path) + " from backup.", yes)
                set f15_result.state to f15_state
                give back f15_result
            end
            if f15_name is "goto" then
                set f15_parts to MarkdownIde.split_words(f15_argument)
                if length(f15_parts) is 0 then
                    give back MarkdownIde.error_result(":goto needs a line number.")
                end
                set f15_line_number to MarkdownIde.parse_int(f15_parts[0])
                if f15_line_number is nothing then
                    give back MarkdownIde.error_result(":goto needs a whole line number.")
                end
                if f15_line_number < 1 then
                    give back MarkdownIde.error_result(":goto needs a positive line number.")
                end
                set f15_column_number to 1
                if length(f15_parts) > 1 then
                    set f15_parsed_col to MarkdownIde.parse_int(f15_parts[1])
                    if f15_parsed_col is nothing then
                        give back MarkdownIde.error_result(":goto needs a whole column number.")
                    end
                    if f15_parsed_col < 1 then
                        give back MarkdownIde.error_result(":goto needs a positive column number.")
                    end
                    set f15_column_number to f15_parsed_col
                end
                set f15_moved to MarkdownEditor.goto_position(f15_state, f15_line_number, f15_column_number)
                if is_record(f15_moved) is yes and f15_moved.ok is no then
                    set f15_goto_message to "Cannot move cursor."
                    if is_text(f15_moved.message) is yes and f15_moved.message is not "" then
                        set f15_goto_message to f15_moved.message
                    end
                    set f15_goto_error to MarkdownIde.error_result(f15_goto_message)
                    set f15_goto_error.state to f15_moved
                    give back f15_goto_error
                end
                set f15_state to f15_moved
                set f15_state.message to "Moved cursor"
                set f15_result to MarkdownIde.ok_result("", no)
                set f15_result.state to f15_state
                give back f15_result
            end
            if f15_name is "delete" then
                set f15_before to MarkdownIde.mutation_snapshot(f15_state)
                set f15_state to MarkdownEditor.delete_line(f15_state)
                give back MarkdownIde.editor_mutation_result(f15_state, "Deleted line " + to_text(f15_state.cursor_line + 1) + ".", MarkdownIde.mutation_snapshot_changed(f15_before, f15_state))
            end
            if f15_name is "set" then
                set f15_before to MarkdownIde.mutation_snapshot(f15_state)
                set f15_state to MarkdownEditor.set_current_line(f15_state, f15_argument)
                give back MarkdownIde.editor_mutation_result(f15_state, "", MarkdownIde.mutation_snapshot_changed(f15_before, f15_state))
            end
            if f15_name is "insert" then
                set f15_before to MarkdownIde.mutation_snapshot(f15_state)
                set f15_state to MarkdownEditor.insert_text(f15_state, f15_argument)
                give back MarkdownIde.editor_mutation_result(f15_state, "", MarkdownIde.mutation_snapshot_changed(f15_before, f15_state))
            end
            if f15_name is "append" then
                set f15_before to MarkdownIde.mutation_snapshot(f15_state)
                set f15_state to MarkdownEditor.move_line_end(f15_state)
                set f15_state to MarkdownEditor.insert_text(f15_state, f15_argument)
                give back MarkdownIde.editor_mutation_result(f15_state, "", MarkdownIde.mutation_snapshot_changed(f15_before, f15_state))
            end
            if f15_name is "open" then
                set f15_before to MarkdownIde.mutation_snapshot(f15_state)
                set f15_state to MarkdownEditor.open_line_below(f15_state, f15_argument)
                give back MarkdownIde.editor_mutation_result(f15_state, "", MarkdownIde.mutation_snapshot_changed(f15_before, f15_state))
            end
            if f15_name is "clear" then
                set f15_before to MarkdownIde.mutation_snapshot(f15_state)
                set f15_state to MarkdownEditor.replace_text(f15_state, "")
                give back MarkdownIde.editor_mutation_result(f15_state, "Cleared document.", MarkdownIde.mutation_snapshot_changed(f15_before, f15_state))
            end
            if f15_name is "verify" then
                if f15_state.path is nothing then
                    give back MarkdownIde.error_result(":verify needs a saved document.")
                end
                set f15_checked to MarkdownStore.verify_document(f15_state.path)
                if f15_checked.ok is no then
                    give back MarkdownIde.error_result(f15_checked.error)
                end
                give back MarkdownIde.info_result(f15_state, to_text(f15_checked.lines) + " lines, " + to_text(f15_checked.blocks) + " blocks, " + to_text(f15_checked.headings) + " headings, " + f15_checked.hash, no)
            end
            if f15_name is "backup" then
                if f15_state.path is nothing then
                    give back MarkdownIde.error_result(":backup needs a saved document.")
                end
                set f15_backed to MarkdownStore.backup_document(f15_state.path)
                if f15_backed.ok is no then
                    give back MarkdownIde.error_result(f15_backed.error)
                end
                if f15_backed.path is "" then
                    give back MarkdownIde.error_result("No document to back up.")
                end
                give back MarkdownIde.info_result(f15_state, "Backed up to " + f15_backed.path + ".", no)
            end
            if f15_name is "session" then
                set f15_target to f15_argument
                if f15_target is "" then
                    set f15_target to MarkdownStore.default_session_path(f15_state.path)
                end
                if f15_target is "" then
                    give back MarkdownIde.error_result(":session needs a path for an untitled document.")
                end
                set f15_saved_session to MarkdownStore.save_session_locked(f15_state, f15_target, {backup: yes})
                if f15_saved_session.ok is no then
                    give back MarkdownIde.error_result(f15_saved_session.error)
                end
                set f15_session_message to "Saved session " + f15_target + "."
                if f15_saved_session.released is no then
                    set f15_session_warning to f15_saved_session.warning
                    if is_text(f15_session_warning) is no then
                        set f15_session_warning to "session lock was not released"
                    else if trim(f15_session_warning) is "" then
                        set f15_session_warning to "session lock was not released"
                    end
                    set f15_session_message to f15_session_message + " Warning: " + f15_session_warning
                end
                give back MarkdownIde.info_result(f15_state, f15_session_message, no)
            end
            if f15_name is "restore" then
                if f15_argument is "" then
                    give back MarkdownIde.error_result(":restore needs a session path.")
                end
                if f15_state.dirty is yes then
                    give back MarkdownIde.error_result("Save or discard changes before :restore.")
                end
                set f15_loaded_session to MarkdownStore.load_session_with_recovery(f15_argument)
                if f15_loaded_session.ok is no then
                    give back MarkdownIde.error_result(f15_loaded_session.error)
                end
                if is_record(f15_loaded_session.state) is no then
                    give back MarkdownIde.error_result("Loaded session has no editor state.")
                end
                if MarkdownEditor.editor_state_problem(f15_loaded_session.state) is not "" then
                    give back MarkdownIde.error_result("Loaded session state is not valid.")
                end
                set f15_restore_message to "Loaded session " + f15_argument + "."
                if f15_loaded_session.recovered is yes then
                    set f15_restore_message to f15_restore_message + " Recovered from backup."
                end
                set f15_result to MarkdownIde.ok_result(f15_restore_message, no)
                set f15_result.state to f15_loaded_session.state
                give back f15_result
            end
            if f15_name is "w" or f15_name is "write" or f15_name is "save" then
                set f15_target to nothing
                if f15_argument is not "" then
                    set f15_target to f15_argument
                end
                set f15_was_dirty to f15_state.dirty
                set f15_before_path to f15_state.path
                set f15_saved to MarkdownStore.save_editor_locked(f15_state, {path: f15_target})
                if f15_saved.ok is no then
                    give back MarkdownIde.error_result(f15_saved.error)
                end
                set f15_save_changed to no
                if f15_was_dirty is yes or f15_before_path is not f15_saved.state.path then
                    set f15_save_changed to yes
                end
                set f15_result to MarkdownIde.ok_result("Saved " + to_text(f15_saved.state.path) + ".", f15_save_changed)
                set f15_result.state to f15_saved.state
                give back f15_result
            end
            if f15_name is "wq" then
                set f15_target to nothing
                if f15_argument is not "" then
                    set f15_target to f15_argument
                end
                set f15_was_dirty to f15_state.dirty
                set f15_before_path to f15_state.path
                set f15_saved to MarkdownStore.save_editor_locked(f15_state, {path: f15_target})
                if f15_saved.ok is no then
                    give back MarkdownIde.error_result(f15_saved.error)
                end
                set f15_save_changed to no
                if f15_was_dirty is yes or f15_before_path is not f15_saved.state.path then
                    set f15_save_changed to yes
                end
                set f15_result to MarkdownIde.ok_result("Saved " + to_text(f15_saved.state.path) + ".", f15_save_changed)
                set f15_result.state to f15_saved.state
                set f15_result.quit to yes
                give back f15_result
            end
            if f15_name is "o" or f15_name is "open-file" or f15_name is "e" then
                if f15_argument is "" then
                    give back MarkdownIde.error_result(":o needs a file path.")
                end
                if f15_state.dirty is yes then
                    give back MarkdownIde.error_result("Save or discard changes before :o.")
                end
                set f15_loaded to MarkdownEditor.open_file(f15_argument)
                if f15_loaded.ok is no then
                    give back MarkdownIde.error_result(f15_loaded.message)
                end
                set f15_result to MarkdownIde.ok_result("Opened " + f15_argument + ".", no)
                set f15_result.state to f15_loaded.state
                give back f15_result
            end
            if f15_name is "q" or f15_name is "quit" then
                if f15_state.dirty is yes then
                    give back MarkdownIde.error_result("Unsaved changes. Use :w or :q!.")
                end
                give back {ok: yes, output: "", message: "", changed: no, interactive: no, state: f15_state, quit: yes}
            end
            if f15_name is "q!" then
                give back {ok: yes, output: "", message: "", changed: no, interactive: no, state: f15_state, quit: yes}
            end
            give back MarkdownIde.error_result("Unknown command: :" + f15_name)
        end
        set f15_before to MarkdownIde.mutation_snapshot(f15_state)
        if f15_command is "" then
            set f15_state to MarkdownEditor.insert_newline(f15_state)
        else
            set f15_state to MarkdownEditor.insert_text(f15_state, f15_command)
            set f15_state to MarkdownEditor.insert_newline(f15_state)
        end
        give back MarkdownIde.editor_mutation_result(f15_state, "", MarkdownIde.mutation_snapshot_changed(f15_before, f15_state))
    end

    to load_for_display(f16_path)
        import MarkdownInline
        import MarkdownParser
        import MarkdownHtml
        import MarkdownEditor
        import MarkdownStore
        set f16_loaded to MarkdownStore.load_document(f16_path)
        if f16_loaded.ok is no then
            give back {ok: no, document: nothing, state: nothing, message: f16_loaded.error}
        end
        set f16_state to MarkdownEditor.new_editor(f16_loaded.text, f16_path)
        set f16_document to MarkdownEditor.editor_document(f16_state)
        give back {ok: yes, document: f16_document, state: f16_state, message: ""}
    end

    to check_text(f17_path, f17_document)
        import MarkdownInline
        import MarkdownParser
        import MarkdownHtml
        import MarkdownEditor
        set f17_path_text to ""
        if is_text(f17_path) is yes then
            if MarkdownIde.terminal_text_valid(f17_path) is yes then
                set f17_path_text to f17_path
            end
        else if f17_path is not nothing then
            try
                set f17_path_text to to_text(f17_path)
            catch error
                set f17_path_text to ""
            end
        else
            set f17_path_text to "nothing"
        end
        set f17_lines to 0
        set f17_blocks to 0
        set f17_headings to 0
        if is_record(f17_document) is yes then
            if is_number(f17_document.line_count) is yes and f17_document.line_count is f17_document.line_count then
                if f17_document.line_count >= 0 and f17_document.line_count <= 9007199254740991 then
                    set f17_lines to floor(f17_document.line_count)
                end
            end
            if type_of(f17_document.blocks) is "list" then
                set f17_blocks to length(f17_document.blocks)
            end
            if type_of(f17_document.outline) is "list" then
                set f17_headings to length(f17_document.outline)
            end
        end
        give back f17_path_text + ": " + to_text(f17_lines) + " lines, " + to_text(f17_blocks) + " blocks, " + to_text(f17_headings) + " headings"
    end

    to require_path(f18_arguments)
        import MarkdownInline
        import MarkdownParser
        import MarkdownHtml
        import MarkdownEditor
        if f18_arguments is nothing then
            give back nothing
        end
        if length(f18_arguments) < 2 then
            give back nothing
        end
        if is_text(f18_arguments[1]) is no then
            give back nothing
        end
        if trim(f18_arguments[1]) is "" then
            give back nothing
        end
        give back f18_arguments[1]
    end

    to append_to_file(f19_path, f19_value)
        import MarkdownInline
        import MarkdownParser
        import MarkdownHtml
        import MarkdownEditor
        import MarkdownStore
        if is_text(f19_value) is no then
            give back MarkdownIde.error_result("append needs text.")
        end
        set f19_loaded to MarkdownStore.load_document(f19_path)
        set f19_state to nothing
        set f19_expected to nothing
        set f19_create_only to no
        if f19_loaded.ok is yes then
            set f19_state to MarkdownEditor.new_editor(f19_loaded.text, f19_path)
            set f19_expected to f19_loaded.hash
        else if f19_loaded.kind is "missing" then
            set f19_state to MarkdownEditor.new_editor("", f19_path)
            set f19_create_only to yes
        else
            give back MarkdownIde.error_result(f19_loaded.error)
        end
        set f19_before to MarkdownEditor.text_of(f19_state)
        set f19_state.cursor_line to length(f19_state.lines) - 1
        set f19_state.cursor_col to length(f19_state.lines[f19_state.cursor_line])
        if f19_before is not "" then
            set f19_state to MarkdownEditor.insert_newline(f19_state)
            if f19_state.ok is no or (is_text(f19_state.error_code) is yes and f19_state.error_code is not "") then
                give back MarkdownIde.error_result(f19_state.message)
            end
        end
        set f19_state to MarkdownEditor.insert_text(f19_state, f19_value)
        if f19_state.ok is no then
            give back MarkdownIde.error_result(f19_state.message)
        end
        if is_text(f19_state.error_code) is yes and f19_state.error_code is not "" then
            give back MarkdownIde.error_result(f19_state.message)
        end
        set f19_text to MarkdownEditor.text_of(f19_state)
        if f19_text is f19_before then
            give back MarkdownIde.ok_result("No changes to " + f19_path + ".", no)
        end
        set f19_saved to MarkdownStore.save_document_locked(f19_path, f19_text, {expected_hash: f19_expected, create_only: f19_create_only})
        if f19_saved.ok is no then
            give back MarkdownIde.error_result(f19_saved.error)
        end
        give back MarkdownIde.ok_result("Appended to " + f19_path + ".", yes)
    end

    to verify_file(vf_path)
        import MarkdownStore
        import MarkdownParser
        import MarkdownEditor
        set vf_checked to MarkdownStore.verify_document(vf_path)
        if vf_checked.ok is no then
            give back MarkdownIde.error_result(vf_checked.error)
        end
        give back MarkdownIde.ok_result(vf_path + ": " + to_text(vf_checked.lines) + " lines, " + to_text(vf_checked.blocks) + " blocks, " + to_text(vf_checked.headings) + " headings, " + vf_checked.hash, no)
    end

    to hash_file(hf_path)
        import MarkdownStore
        import MarkdownParser
        import MarkdownEditor
        set hf_loaded to MarkdownStore.load_document(hf_path)
        if hf_loaded.ok is no then
            give back MarkdownIde.error_result(hf_loaded.error)
        end
        give back MarkdownIde.ok_result(hf_loaded.hash, no)
    end

    to backup_file(bf_path)
        import MarkdownStore
        import MarkdownParser
        import MarkdownEditor
        set bf_backed to MarkdownStore.backup_document(bf_path)
        if bf_backed.ok is no then
            give back MarkdownIde.error_result(bf_backed.error)
        end
        if bf_backed.path is "" then
            give back MarkdownIde.error_result("No document to back up: " + bf_path)
        end
        give back MarkdownIde.ok_result("Backed up " + bf_path + " to " + bf_backed.path + ".", no)
    end

    to recover_file(rf_path)
        import MarkdownStore
        import MarkdownParser
        import MarkdownEditor
        set rf_recovered to MarkdownStore.load_document_with_recovery(rf_path)
        if rf_recovered.ok is no then
            give back MarkdownIde.error_result(rf_recovered.error)
        end
        if rf_recovered.recovered is yes then
            give back MarkdownIde.ok_result("Recovered " + rf_path + " from backup.", yes)
        end
        give back MarkdownIde.ok_result("No recovery needed for " + rf_path + ".", no)
    end

    to split_first(sf_value)
        if is_text(sf_value) is no then
            give back {first: "", rest: ""}
        end
        set sf_trimmed to trim(sf_value)
        set sf_space_at to text.index_of(sf_trimmed, " ")
        set sf_tab_at to text.index_of(sf_trimmed, "\t")
        if sf_space_at is nothing then
            set sf_space_at to sf_tab_at
        else if sf_tab_at is not nothing then
            if sf_tab_at < sf_space_at then
                set sf_space_at to sf_tab_at
            end
        end
        if sf_space_at is nothing then
            give back {first: sf_trimmed, rest: ""}
        end
        give back {first: MarkdownIde.safe_slice(sf_trimmed, 0, sf_space_at), rest: trim(MarkdownIde.safe_slice(sf_trimmed, sf_space_at + 1, length(sf_trimmed) - sf_space_at - 1))}
    end

    to state_stats(st_state)
        import MarkdownEditor
        if is_record(st_state) is no then
            give back {lines: 0, words: 0, characters: 0, blocks: 0, headings: 0}
        end
        set st_document to MarkdownEditor.editor_document(st_state)
        give back {lines: MarkdownEditor.line_count(st_state), words: MarkdownEditor.word_count(st_state), characters: MarkdownEditor.character_count(st_state), blocks: length(st_document.blocks), headings: length(st_document.outline)}
    end

    to stats_file(sf2_path)
        import MarkdownStore
        set sf2_stats to MarkdownStore.document_stats(sf2_path)
        if sf2_stats.ok is no then
            give back MarkdownIde.error_result(sf2_stats.error)
        end
        give back MarkdownIde.ok_result(sf2_path + ": " + to_text(sf2_stats.lines) + " lines, " + to_text(sf2_stats.words) + " words, " + to_text(sf2_stats.characters) + " chars, " + to_text(sf2_stats.bytes) + " bytes, " + to_text(sf2_stats.blocks) + " blocks, " + to_text(sf2_stats.headings) + " headings, " + sf2_stats.hash, no)
    end

    to search_text_output(se_path, se_matches, se_query)
        if type_of(se_matches) is not "list" then
            set se_matches to []
        end
        set se_path_text to MarkdownIde.terminal_line(se_path)
        set se_query_text to MarkdownIde.terminal_line(se_query)
        if length(se_matches) is 0 then
            set se_empty to MarkdownIde.render_new_budget()
            set se_empty to MarkdownIde.render_budget_add(se_empty, se_path_text + ": no matches for " + se_query_text)
            give back MarkdownIde.render_budget_finish(se_empty)
        end
        set se_out to MarkdownIde.render_new_budget()
        set se_out to MarkdownIde.render_budget_add(se_out, se_path_text + ": " + to_text(length(se_matches)) + " match(es) for " + se_query_text)
        for each se_match in MarkdownIde.render_items(se_matches, MI_MAX_RENDER_LINES)
            if se_out.truncated is yes then
                break
            end
            if is_record(se_match) is no then
                set se_match to {line: 0, column: 0, text: ""}
            end
            set se_line to 0
            if is_number(se_match.line) is yes and se_match.line is se_match.line then
                if se_match.line >= -9007199254740991 and se_match.line <= 9007199254740991 then
                    set se_line to floor(se_match.line)
                end
            end
            set se_column to 0
            if is_number(se_match.column) is yes and se_match.column is se_match.column then
                if se_match.column >= -9007199254740991 and se_match.column <= 9007199254740991 then
                    set se_column to floor(se_match.column)
                end
            end
            set se_match_text to ""
            if is_text(se_match.text) is yes then
                set se_match_text to se_match.text
            else if se_match.text is not nothing then
                try
                    set se_match_text to to_text(se_match.text)
                catch error
                    set se_match_text to ""
                end
            end
            set se_out to MarkdownIde.render_budget_add(se_out, to_text(se_line + 1) + ":" + to_text(se_column + 1) + ": " + se_match_text)
        end
        give back MarkdownIde.render_budget_finish(se_out)
    end

    to search_file(sf3_path, sf3_query)
        import MarkdownStore
        import MarkdownEditor
        set sf3_text_code to MarkdownIde.command_text_code(sf3_query)
        if sf3_text_code is "nul" then
            give back MarkdownIde.error_result("search query contains NUL bytes.")
        end
        if sf3_text_code is "too_large" then
            give back MarkdownIde.error_result("search query is too large.")
        end
        if sf3_text_code is not "" then
            give back MarkdownIde.error_result("search query is not valid UTF-8 text.")
        end
        set sf3_query_text to sf3_query
        set sf3_trimmed to ""
        try
            set sf3_trimmed to trim(sf3_query_text)
        catch error
            give back MarkdownIde.error_result("search query is not valid UTF-8 text.")
        end
        if sf3_trimmed is "" then
            give back MarkdownIde.error_result("search needs a query.")
        end
        set sf3_loaded to MarkdownStore.load_document(sf3_path)
        if sf3_loaded.ok is no then
            give back MarkdownIde.error_result(sf3_loaded.error)
        end
        set sf3_state to MarkdownEditor.new_editor(sf3_loaded.text, sf3_path)
        if sf3_state.ok is no then
            set sf3_problem to "cannot search document"
            if is_text(sf3_state.message) is yes then
                if trim(sf3_state.message) is not "" then
                    set sf3_problem to sf3_state.message
                end
            end
            give back MarkdownIde.error_result(sf3_problem)
        end
        set sf3_result to MarkdownEditor.find_matches_result(sf3_state, sf3_query_text)
        if sf3_result.ok is no then
            give back MarkdownIde.error_result("Search failed: " + sf3_result.error)
        end
        set sf3_output to MarkdownIde.search_text_output(sf3_path, sf3_result.matches, sf3_query_text)
        if sf3_result.truncated is yes then
            set sf3_output to sf3_output + "\n... (search results truncated at 10000 matches)"
        end
        give back MarkdownIde.ok_result(sf3_output, no)
    end

    to replace_file(rf2_path, rf2_from, rf2_to)
        import MarkdownStore
        import MarkdownEditor
        if is_text(rf2_from) is no or is_text(rf2_to) is no then
            give back MarkdownIde.error_result("replace needs text to find and replacement text.")
        end
        if rf2_from is "" then
            give back MarkdownIde.error_result("replace needs text to find.")
        end
        if rf2_from is rf2_to then
            give back MarkdownIde.ok_result(rf2_path + ": no matches for " + rf2_from, no)
        end
        set rf2_loaded to MarkdownStore.load_document(rf2_path)
        if rf2_loaded.ok is no then
            give back MarkdownIde.error_result(rf2_loaded.error)
        end
        set rf2_state to MarkdownEditor.new_editor(rf2_loaded.text, rf2_path)
        set rf2_state to MarkdownEditor.replace_all_text(rf2_state, rf2_from, rf2_to)
        if rf2_state.ok is no then
            give back MarkdownIde.error_result(rf2_state.message)
        end
        if rf2_state.error_code is "no_matches" or rf2_state.error_code is "nothing_to_replace" then
            give back MarkdownIde.ok_result(rf2_path + ": no matches for " + rf2_from, no)
        end
        if is_text(rf2_state.error_code) is yes and rf2_state.error_code is not "" then
            give back MarkdownIde.error_result(rf2_state.message)
        end
        set rf2_text to MarkdownEditor.text_of(rf2_state)
        if rf2_text is rf2_loaded.text then
            give back MarkdownIde.ok_result(rf2_path + ": no matches for " + rf2_from, no)
        end
        set rf2_saved to MarkdownStore.save_document_locked(rf2_path, rf2_text, {expected_hash: rf2_loaded.hash, backup: yes})
        if rf2_saved.ok is no then
            give back MarkdownIde.error_result(rf2_saved.error)
        end
        give back MarkdownIde.ok_result(rf2_path + ": replaced " + rf2_from + " with " + rf2_to, yes)
    end

    to restore_file(rs2_path)
        import MarkdownStore
        set rs2_restored to MarkdownStore.restore_backup(rs2_path)
        if rs2_restored.ok is no then
            give back MarkdownIde.error_result(rs2_restored.error)
        end
        give back MarkdownIde.ok_result("Restored " + rs2_path + " from " + rs2_restored.backup + ".", yes)
    end

    to lock_status_file(ls2_path)
        import MarkdownStore
        set ls2_status to MarkdownStore.lock_status(ls2_path)
        if ls2_status.ok is no then
            give back MarkdownIde.error_result(ls2_status.error)
        end
        if ls2_status.present is no then
            give back MarkdownIde.ok_result(ls2_path + ": no lock file.", no)
        end
        set ls2_stale_text to "live"
        if ls2_status.stale is yes then
            set ls2_stale_text to "stale"
        end
        give back MarkdownIde.ok_result(ls2_path + ": lock " + ls2_status.lock_path + " is " + ls2_stale_text + ".", no)
    end

    to lock_session_argument(lsa_value, lsa_allow_missing)
        import MarkdownStore
        if lsa_value is nothing then
            if lsa_allow_missing is yes then
                give back {ok: yes, missing: yes, text: "", error: ""}
            end
            give back {ok: no, missing: no, text: "", error: "invalid lock session"}
        end
        if is_text(lsa_value) is no then
            give back {ok: no, missing: no, text: "", error: "invalid lock session"}
        end
        set lsa_text to lsa_value
        set lsa_trimmed to ""
        try
            set lsa_trimmed to trim(lsa_text)
        catch error
            give back {ok: no, missing: no, text: "", error: "invalid lock session"}
        end
        if lsa_trimmed is "" then
            if lsa_allow_missing is yes then
                give back {ok: yes, missing: yes, text: "", error: ""}
            end
            give back {ok: no, missing: no, text: "", error: "invalid lock session"}
        end
        if MarkdownStore.path_text_invalid(lsa_text) is yes then
            give back {ok: no, missing: no, text: "", error: "invalid lock session"}
        end
        give back {ok: yes, missing: no, text: lsa_text, error: ""}
    end

    to lock_acquire_file(la2_path, la2_session)
        import MarkdownStore
        set la2_session_result to MarkdownIde.lock_session_argument(la2_session, yes)
        if is_record(la2_session_result) is no or la2_session_result.ok is no then
            give back MarkdownIde.error_result("cannot acquire lock: invalid lock session token")
        end
        set la2_lock_path to MarkdownStore.default_lock_path(la2_path)
        set la2_pid to MarkdownStore.current_pid()
        set la2_token to nothing
        if la2_session_result.missing is no then
            set la2_token to la2_session_result.text
        end
        if la2_token is nothing then
            set la2_token to MarkdownStore.fresh_token("lock-" + to_text(la2_pid))
        end
        if is_text(la2_token) is no then
            give back MarkdownIde.error_result("cannot acquire lock: secure lock token unavailable")
        end
        set la2_token_trimmed to ""
        set la2_token_ok to no
        try
            set la2_token_trimmed to trim(la2_token)
            if la2_token_trimmed is not "" and MarkdownStore.path_text_invalid(la2_token) is no then
                set la2_token_ok to yes
            end
        catch error
            set la2_token_ok to no
        end
        if la2_token_ok is no then
            give back MarkdownIde.error_result("cannot acquire lock: secure lock token unavailable")
        end
        set la2_acquired to MarkdownStore.acquire_lock(la2_lock_path, la2_pid, la2_token)
        if la2_acquired.ok is no then
            give back MarkdownIde.error_result(la2_acquired.error)
        end
        set la2_text to "Acquired lock " + la2_lock_path + " as " + to_text(la2_token) + "."
        if la2_acquired.stale is yes then
            set la2_text to la2_text + " Reclaimed a stale lock."
        end
        give back MarkdownIde.ok_result(la2_text, no)
    end

    to lock_refresh_file(lr2_path, lr2_session)
        import MarkdownStore
        set lr2_session_result to MarkdownIde.lock_session_argument(lr2_session, yes)
        if is_record(lr2_session_result) is no or lr2_session_result.ok is no then
            give back MarkdownIde.error_result("cannot refresh lock: invalid lock session")
        end
        set lr2_lock_path to MarkdownStore.default_lock_path(lr2_path)
        set lr2_pid to MarkdownStore.current_pid()
        set lr2_token to nothing
        if lr2_session_result.missing is no then
            set lr2_token to lr2_session_result.text
        end
        set lr2_refreshed to MarkdownStore.refresh_lock(lr2_lock_path, lr2_pid, lr2_token)
        if lr2_refreshed.ok is no then
            give back MarkdownIde.error_result(lr2_refreshed.error)
        end
        give back MarkdownIde.ok_result("Refreshed lock " + lr2_lock_path + ".", no)
    end

    to lock_release_file(lrel_path, lrel_session)
        import MarkdownStore
        set lrel_session_result to MarkdownIde.lock_session_argument(lrel_session, yes)
        if is_record(lrel_session_result) is no or lrel_session_result.ok is no then
            give back MarkdownIde.error_result("cannot release lock: invalid lock session")
        end
        set lrel_lock_path to MarkdownStore.default_lock_path(lrel_path)
        set lrel_pid to MarkdownStore.current_pid()
        set lrel_token to nothing
        if lrel_session_result.missing is no then
            set lrel_token to lrel_session_result.text
        end
        set lrel_released to MarkdownStore.release_lock_token(lrel_lock_path, lrel_pid, lrel_token)
        if lrel_released.ok is no then
            give back MarkdownIde.error_result(lrel_released.error)
        end
        give back MarkdownIde.ok_result("Released lock " + lrel_lock_path + ".", no)
    end

    to lock_remove_stale_file(lrs2_path)
        import MarkdownStore
        set lrs2_removed to MarkdownStore.remove_stale_lock(lrs2_path)
        if lrs2_removed.ok is no then
            give back MarkdownIde.error_result(lrs2_removed.error)
        end
        if lrs2_removed.removed is yes then
            give back MarkdownIde.ok_result("Removed stale lock for " + lrs2_path + ".", no)
        end
        give back MarkdownIde.ok_result("No stale lock for " + lrs2_path + ".", no)
    end

    to clean_file(cl2_path)
        import MarkdownStore
        set cl2_temporary to MarkdownStore.cleanup_temporary_files(cl2_path)
        if cl2_temporary.ok is no then
            give back MarkdownIde.error_result(cl2_temporary.error)
        end
        set cl2_lock to MarkdownStore.remove_stale_lock(cl2_path)
        if cl2_lock.ok is no then
            give back MarkdownIde.error_result(cl2_lock.error)
        end
        set cl2_lock_text to "no stale lock"
        if cl2_lock.removed is yes then
            set cl2_lock_text to "removed stale lock"
        end
        give back MarkdownIde.ok_result("Cleaned " + cl2_path + ": " + to_text(cl2_temporary.removed) + " temporary file(s), " + cl2_lock_text + ".", no)
    end

    to session_clear_file(sc2_path)
        import MarkdownStore
        set sc2_cleared to MarkdownStore.clear_session(sc2_path)
        if sc2_cleared.ok is no then
            give back MarkdownIde.error_result(sc2_cleared.error)
        end
        give back MarkdownIde.ok_result("Cleared session " + sc2_path + " (" + to_text(sc2_cleared.removed) + " file(s)).", no)
    end

    to session_restore_file(sr2_path)
        import MarkdownStore
        set sr2_restored to MarkdownStore.session_restore_backup(sr2_path)
        if sr2_restored.ok is no then
            give back MarkdownIde.error_result(sr2_restored.error)
        end
        give back MarkdownIde.ok_result("Restored session " + sr2_path + " from " + sr2_restored.backup + ".", no)
    end

    to get_line_file(gl_path, gl_line)
        import MarkdownStore
        import MarkdownParser
        import MarkdownEditor
        set gl_number to MarkdownIde.parse_int(gl_line)
        if gl_number is nothing then
            give back MarkdownIde.error_result("Line number must be a whole number.")
        end
        if gl_number < 1 then
            give back MarkdownIde.error_result("Line number must be at least 1.")
        end
        set gl_loaded to MarkdownStore.load_document(gl_path)
        if gl_loaded.ok is no then
            give back MarkdownIde.error_result(gl_loaded.error)
        end
        set gl_state to MarkdownEditor.new_editor(gl_loaded.text, gl_path)
        if gl_number > length(gl_state.lines) then
            give back MarkdownIde.error_result("Line " + to_text(gl_number) + " is out of range (file has " + to_text(length(gl_state.lines)) + " lines).")
        end
        give back MarkdownIde.ok_result(gl_state.lines[gl_number - 1], no)
    end

    to session_save_file(ssf_path, ssf_session)
        import MarkdownStore
        import MarkdownParser
        import MarkdownEditor
        set ssf_target to nothing
        if ssf_session is nothing then
            set ssf_target to MarkdownStore.default_session_path(ssf_path)
        else
            if is_text(ssf_session) is no then
                give back MarkdownIde.error_result("session path is not valid text.")
            end
            set ssf_session_text to ssf_session
            set ssf_session_trimmed to ""
            try
                set ssf_session_trimmed to trim(ssf_session_text)
            catch error
                give back MarkdownIde.error_result("session path is not valid text.")
            end
            if ssf_session_trimmed is "" then
                set ssf_target to MarkdownStore.default_session_path(ssf_path)
            else if MarkdownStore.path_text_invalid(ssf_session_text) is yes then
                give back MarkdownIde.error_result("cannot save session: invalid session path")
            else
                set ssf_target to ssf_session_text
            end
        end
        if is_text(ssf_target) is no or ssf_target is "" then
            give back MarkdownIde.error_result("no session path given")
        end
        set ssf_loaded to MarkdownStore.load_document(ssf_path)
        if ssf_loaded.ok is no then
            give back MarkdownIde.error_result(ssf_loaded.error)
        end
        set ssf_state to MarkdownEditor.new_editor(ssf_loaded.text, ssf_path)
        set ssf_saved to MarkdownStore.save_session_locked(ssf_state, ssf_target, {backup: yes})
        if ssf_saved.ok is no then
            give back MarkdownIde.error_result(ssf_saved.error)
        end
        give back MarkdownIde.ok_result("Saved session " + ssf_target + ".", no)
    end

    to session_load_file(slf_path)
        import MarkdownStore
        import MarkdownParser
        import MarkdownEditor
        set slf_loaded to MarkdownStore.load_session_with_recovery(slf_path)
        if slf_loaded.ok is no then
            give back MarkdownIde.error_result(slf_loaded.error)
        end
        set slf_header to "SESSION " + slf_path
        if slf_loaded.recovered is yes then
            set slf_header to slf_header + " (recovered from backup)"
        end
        give back MarkdownIde.ok_result(slf_header + "\n" + MarkdownIde.render_screen(slf_loaded.state), no)
    end

    to run(f20_arguments)
        import MarkdownInline
        import MarkdownParser
        import MarkdownHtml
        import MarkdownEditor
        import MarkdownStore
        if type_of(f20_arguments) is not "list" then
            give back MarkdownIde.error_result("arguments must be a list.")
        end
        if length(f20_arguments) is 0 then
            give back MarkdownIde.ok_result(MarkdownIde.usage(), no)
        end
        set f20_command to f20_arguments[0]
        if is_text(f20_command) is no then
            give back MarkdownIde.error_result("Unknown option or file path must be text.")
        end
        if f20_command is "--help" or f20_command is "-h" or f20_command is "help" then
            give back MarkdownIde.ok_result(MarkdownIde.usage(), no)
        end
        if f20_command is "--version" then
            give back MarkdownIde.ok_result("markdown_ide 0.1.0", no)
        end
        if f20_command is "--" then
            if length(f20_arguments) < 2 then
                give back MarkdownIde.error_result("-- needs a file path.")
            end
            set f20_loaded to MarkdownEditor.open_file(f20_arguments[1])
            if f20_loaded.ok is no then
                give back MarkdownIde.error_result(f20_loaded.message)
            end
            give back MarkdownIde.interactive_result(f20_loaded.state)
        end
        if f20_command is "--init" then
            set f20_path to MarkdownIde.require_path(f20_arguments)
            if f20_path is nothing then
                give back MarkdownIde.error_result("--init needs a file path.")
            end
            if MarkdownStore.path_text_invalid(f20_path) is yes then
                give back MarkdownIde.error_result("invalid file path: " + MarkdownStore.display_path(f20_path))
            end
            set f20_title to trim(join(skip(f20_arguments, 2), " "))
            if f20_title is "" then
                set f20_title to "Untitled"
            end
            set f20_created to MarkdownStore.save_document_locked(f20_path, "# " + f20_title + "\n", {create_only: yes})
            if f20_created.ok is no then
                if f20_created.code is "already_exists" then
                    give back MarkdownIde.error_result("File already exists: " + MarkdownStore.display_path(f20_path))
                end
                give back MarkdownIde.error_result(f20_created.error)
            end
            give back MarkdownIde.ok_result("Created " + f20_path + ".", yes)
        end
        if f20_command is "--outline" or f20_command is "--html" or f20_command is "--preview" or f20_command is "--check" then
            set f20_path to MarkdownIde.require_path(f20_arguments)
            if f20_path is nothing then
                give back MarkdownIde.error_result(f20_command + " needs a file path.")
            end
            set f20_loaded to MarkdownIde.load_for_display(f20_path)
            if f20_loaded.ok is no then
                give back MarkdownIde.error_result(f20_loaded.message)
            end
            if f20_command is "--outline" then
                give back MarkdownIde.ok_result(MarkdownIde.render_outline(f20_loaded.document), no)
            end
            if f20_command is "--html" then
                set f20_html_result to MarkdownHtml.render_document_result(f20_loaded.document, nothing)
                if is_record(f20_html_result) is no or f20_html_result.ok is no then
                    set f20_html_error to "HTML rendering failed"
                    if is_record(f20_html_result) is yes and is_text(f20_html_result.error) is yes and f20_html_result.error is not "" then
                        set f20_html_error to f20_html_result.error
                    end
                    give back MarkdownIde.error_result(f20_html_error)
                end
                give back MarkdownIde.ok_result(f20_html_result.html, no)
            end
            if f20_command is "--preview" then
                give back MarkdownIde.ok_result(MarkdownIde.render_preview(f20_loaded.document), no)
            end
            give back MarkdownIde.ok_result(MarkdownIde.check_text(f20_path, f20_loaded.document), no)
        end
        if f20_command is "--set-line" or f20_command is "--delete-line" then
            set f20_path to MarkdownIde.require_path(f20_arguments)
            if f20_path is nothing or length(f20_arguments) < 3 then
                give back MarkdownIde.error_result(f20_command + " needs a file path and a line number.")
            end
            if f20_command is "--set-line" and length(f20_arguments) < 4 then
                give back MarkdownIde.error_result("--set-line needs a file path, line number and text.")
            end
            set f20_line_number to MarkdownIde.parse_int(f20_arguments[2])
            if f20_line_number is nothing then
                give back MarkdownIde.error_result("Line number must be a whole number.")
            end
            if f20_line_number < 1 then
                give back MarkdownIde.error_result("Line number must be at least 1.")
            end
            set f20_document to MarkdownStore.load_document(f20_path)
            if f20_document.ok is no then
                give back MarkdownIde.error_result(f20_document.error)
            end
            set f20_state to MarkdownEditor.new_editor(f20_document.text, f20_path)
            if f20_line_number > length(f20_state.lines) then
                give back MarkdownIde.error_result("Line " + to_text(f20_line_number) + " is out of range (file has " + to_text(length(f20_state.lines)) + " lines).")
            end
            set f20_state to MarkdownEditor.goto_line(f20_state, f20_line_number)
            set f20_before to MarkdownIde.mutation_snapshot(f20_state)
            if f20_command is "--set-line" then
                set f20_text_value to join(skip(f20_arguments, 3), " ")
                set f20_state to MarkdownEditor.set_current_line(f20_state, f20_text_value)
            else
                set f20_state to MarkdownEditor.delete_line(f20_state)
            end
            set f20_mutation to MarkdownIde.editor_mutation_result(f20_state, f20_state.message, MarkdownIde.mutation_snapshot_changed(f20_before, f20_state))
            if f20_mutation.ok is no then
                give back MarkdownIde.error_result(f20_mutation.message)
            end
            set f20_state to f20_mutation.state
            set f20_text to MarkdownEditor.text_of(f20_state)
            if f20_text is f20_document.text then
                give back MarkdownIde.ok_result("No changes to " + f20_path + ".", no)
            end
            set f20_saved to MarkdownStore.save_document_locked(f20_path, f20_text, {expected_hash: f20_document.hash})
            if f20_saved.ok is no then
                give back MarkdownIde.error_result(f20_saved.error)
            end
            give back MarkdownIde.ok_result("Updated " + f20_path + ".", yes)
        end
        if f20_command is "--append" then
            set f20_path to MarkdownIde.require_path(f20_arguments)
            if f20_path is nothing or length(f20_arguments) < 3 then
                give back MarkdownIde.error_result("--append needs a file path and text.")
            end
            give back MarkdownIde.append_to_file(f20_path, join(skip(f20_arguments, 2), " "))
        end
        if f20_command is "--insert" then
            set f20_path to MarkdownIde.require_path(f20_arguments)
            if f20_path is nothing or length(f20_arguments) < 5 then
                give back MarkdownIde.error_result("--insert needs a file path, line, column and text.")
            end
            set f20_line_number to MarkdownIde.parse_int(f20_arguments[2])
            set f20_column_number to MarkdownIde.parse_int(f20_arguments[3])
            if f20_line_number is nothing or f20_column_number is nothing then
                give back MarkdownIde.error_result("Line and column must be whole numbers.")
            end
            if f20_line_number < 1 or f20_column_number < 1 then
                give back MarkdownIde.error_result("Line and column must be at least 1.")
            end
            set f20_document to MarkdownStore.load_document(f20_path)
            if f20_document.ok is no then
                give back MarkdownIde.error_result(f20_document.error)
            end
            set f20_state to MarkdownEditor.new_editor(f20_document.text, f20_path)
            if f20_line_number > length(f20_state.lines) then
                give back MarkdownIde.error_result("Line " + to_text(f20_line_number) + " is out of range (file has " + to_text(length(f20_state.lines)) + " lines).")
            end
            if f20_column_number > length(f20_state.lines[f20_line_number - 1]) + 1 then
                give back MarkdownIde.error_result("Column " + to_text(f20_column_number) + " is out of range for line " + to_text(f20_line_number) + ".")
            end
            set f20_state to MarkdownEditor.goto_position(f20_state, f20_line_number, f20_column_number)
            set f20_before to MarkdownIde.mutation_snapshot(f20_state)
            set f20_state to MarkdownEditor.insert_text(f20_state, join(skip(f20_arguments, 4), " "))
            set f20_mutation to MarkdownIde.editor_mutation_result(f20_state, f20_state.message, MarkdownIde.mutation_snapshot_changed(f20_before, f20_state))
            if f20_mutation.ok is no then
                give back MarkdownIde.error_result(f20_mutation.message)
            end
            set f20_state to f20_mutation.state
            set f20_text to MarkdownEditor.text_of(f20_state)
            if f20_text is f20_document.text then
                give back MarkdownIde.ok_result("No changes to " + f20_path + ".", no)
            end
            set f20_saved to MarkdownStore.save_document_locked(f20_path, f20_text, {expected_hash: f20_document.hash})
            if f20_saved.ok is no then
                give back MarkdownIde.error_result(f20_saved.error)
            end
            give back MarkdownIde.ok_result("Updated " + f20_path + ".", yes)
        end
        if f20_command is "--get-line" then
            set f20_path to MarkdownIde.require_path(f20_arguments)
            if f20_path is nothing or length(f20_arguments) < 3 then
                give back MarkdownIde.error_result("--get-line needs a file path and a line number.")
            end
            give back MarkdownIde.get_line_file(f20_path, f20_arguments[2])
        end
        if f20_command is "--verify" or f20_command is "--hash" or f20_command is "--backup" or f20_command is "--recover" then
            set f20_path to MarkdownIde.require_path(f20_arguments)
            if f20_path is nothing then
                give back MarkdownIde.error_result(f20_command + " needs a file path.")
            end
            if f20_command is "--verify" then
                give back MarkdownIde.verify_file(f20_path)
            end
            if f20_command is "--hash" then
                give back MarkdownIde.hash_file(f20_path)
            end
            if f20_command is "--backup" then
                give back MarkdownIde.backup_file(f20_path)
            end
            give back MarkdownIde.recover_file(f20_path)
        end
        if f20_command is "--session-save" then
            set f20_path to MarkdownIde.require_path(f20_arguments)
            if f20_path is nothing then
                give back MarkdownIde.error_result("--session-save needs a file path.")
            end
            set f20_session_path to nothing
            if length(f20_arguments) > 2 then
                set f20_session_path to f20_arguments[2]
            end
            give back MarkdownIde.session_save_file(f20_path, f20_session_path)
        end
        if f20_command is "--session-load" then
            set f20_session_path to MarkdownIde.require_path(f20_arguments)
            if f20_session_path is nothing then
                give back MarkdownIde.error_result("--session-load needs a session path.")
            end
            give back MarkdownIde.session_load_file(f20_session_path)
        end
        if f20_command is "--session-clear" then
            set f20_session_path to MarkdownIde.require_path(f20_arguments)
            if f20_session_path is nothing then
                give back MarkdownIde.error_result("--session-clear needs a session path.")
            end
            give back MarkdownIde.session_clear_file(f20_session_path)
        end
        if f20_command is "--session-restore" then
            set f20_session_path to MarkdownIde.require_path(f20_arguments)
            if f20_session_path is nothing then
                give back MarkdownIde.error_result("--session-restore needs a session path.")
            end
            give back MarkdownIde.session_restore_file(f20_session_path)
        end
        if f20_command is "--stats" then
            set f20_path to MarkdownIde.require_path(f20_arguments)
            if f20_path is nothing then
                give back MarkdownIde.error_result("--stats needs a file path.")
            end
            give back MarkdownIde.stats_file(f20_path)
        end
        if f20_command is "--search" then
            set f20_path to MarkdownIde.require_path(f20_arguments)
            if f20_path is nothing or length(f20_arguments) < 3 then
                give back MarkdownIde.error_result("--search needs a file path and text.")
            end
            give back MarkdownIde.search_file(f20_path, join(skip(f20_arguments, 2), " "))
        end
        if f20_command is "--replace" then
            set f20_path to MarkdownIde.require_path(f20_arguments)
            if f20_path is nothing or length(f20_arguments) < 4 then
                give back MarkdownIde.error_result("--replace needs a file path, text to find and replacement text.")
            end
            give back MarkdownIde.replace_file(f20_path, f20_arguments[2], join(skip(f20_arguments, 3), " "))
        end
        if f20_command is "--restore" then
            set f20_path to MarkdownIde.require_path(f20_arguments)
            if f20_path is nothing then
                give back MarkdownIde.error_result("--restore needs a file path.")
            end
            give back MarkdownIde.restore_file(f20_path)
        end
        if f20_command is "--lock-status" then
            set f20_path to MarkdownIde.require_path(f20_arguments)
            if f20_path is nothing then
                give back MarkdownIde.error_result("--lock-status needs a file path.")
            end
            give back MarkdownIde.lock_status_file(f20_path)
        end
        if f20_command is "--lock-acquire" then
            set f20_path to MarkdownIde.require_path(f20_arguments)
            if f20_path is nothing then
                give back MarkdownIde.error_result("--lock-acquire needs a file path.")
            end
            set f20_session_id to nothing
            if length(f20_arguments) > 2 then
                set f20_session_id to f20_arguments[2]
            end
            give back MarkdownIde.lock_acquire_file(f20_path, f20_session_id)
        end
        if f20_command is "--lock-refresh" then
            set f20_path to MarkdownIde.require_path(f20_arguments)
            if f20_path is nothing then
                give back MarkdownIde.error_result("--lock-refresh needs a file path.")
            end
            set f20_session_id to nothing
            if length(f20_arguments) > 2 then
                set f20_session_id to f20_arguments[2]
            end
            give back MarkdownIde.lock_refresh_file(f20_path, f20_session_id)
        end
        if f20_command is "--lock-release" then
            set f20_path to MarkdownIde.require_path(f20_arguments)
            if f20_path is nothing then
                give back MarkdownIde.error_result("--lock-release needs a file path.")
            end
            set f20_session_id to nothing
            if length(f20_arguments) > 2 then
                set f20_session_id to f20_arguments[2]
            end
            give back MarkdownIde.lock_release_file(f20_path, f20_session_id)
        end
        if f20_command is "--lock-remove-stale" then
            set f20_path to MarkdownIde.require_path(f20_arguments)
            if f20_path is nothing then
                give back MarkdownIde.error_result("--lock-remove-stale needs a file path.")
            end
            give back MarkdownIde.lock_remove_stale_file(f20_path)
        end
        if f20_command is "--clean" then
            set f20_path to MarkdownIde.require_path(f20_arguments)
            if f20_path is nothing then
                give back MarkdownIde.error_result("--clean needs a file path.")
            end
            give back MarkdownIde.clean_file(f20_path)
        end
        if starts_with(f20_command, "-") then
            give back MarkdownIde.error_result("Unknown option: " + f20_command)
        end
        set f20_loaded to MarkdownEditor.open_file(f20_command)
        if f20_loaded.ok is no then
            give back MarkdownIde.error_result(f20_loaded.message)
        end
        give back MarkdownIde.interactive_result(f20_loaded.state)
    end

    to run_live(f21_path)
        import MarkdownInline
        import MarkdownParser
        import MarkdownHtml
        import MarkdownEditor
        set f21_loaded to MarkdownEditor.open_file(f21_path)
        if f21_loaded.ok is no then
            console.error("Error: " + f21_loaded.message)
            give back nothing
        end
        set f21_state to f21_loaded.state
        say "markdown_ide live editor. Type text, or :help for commands."
        set f21_running to yes
        while f21_running is yes
            say MarkdownIde.render_screen(f21_state)
            print "> "
            set f21_line to ""
            try
                set f21_line to input()
            catch error
                set f21_line to ":q"
            end
            set f21_result to MarkdownIde.apply_command(f21_state, f21_line)
            if f21_result.ok is no then
                say "Error: " + f21_result.message
            else if f21_result.output is not "" then
                say f21_result.output
            end
            if f21_result.state is not nothing then
                set f21_state to f21_result.state
            end
            if f21_result.quit is yes then
                set f21_running to no
            end
        end
        say "Goodbye."
        give back nothing
    end

    to main(f22_arguments)
        import MarkdownInline
        import MarkdownParser
        import MarkdownHtml
        import MarkdownEditor
        set f22_result to MarkdownIde.run(f22_arguments)
        if f22_result.ok is no then
            console.error("Error: " + f22_result.message)
            give back nothing
        end
        if f22_result.interactive is yes then
            MarkdownIde.run_live(f22_result.state.path)
            give back nothing
        end
        if f22_result.output is not "" then
            say f22_result.output
        end
        give back nothing
    end

    export all
end
