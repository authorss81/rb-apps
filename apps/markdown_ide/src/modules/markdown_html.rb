module MarkdownHtml

    constant MAX_HTML_BLOCKS to 50000
    constant MAX_HTML_ITEMS to 50000
    constant MAX_HTML_TABLE_ROWS to 50000
    constant MAX_HTML_TABLE_CELLS to 256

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
        set ci_limit to floor(ci_limit)
        if ci_limit > 100000 then
            set ci_limit to 100000
        end
        set ci_index to 0
        while ci_index < length(ci_value) and ci_index < ci_limit
            set ci_output to push(ci_output, ci_value[ci_index])
            set ci_index to ci_index + 1
        end
        give back ci_output
    end

    to field_text(ft_value)
        if is_text(ft_value) is yes then
            give back ft_value
        end
        if ft_value is nothing then
            give back ""
        end
        try
            give back to_text(ft_value)
        catch error
            give back ""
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
        try
            give back MarkdownInline.render(sr_nodes)
        catch error
            give back ""
        end
    end

    to render_block(f0_block)
        import MarkdownInline
        import MarkdownParser
        if f0_block is nothing or is_record(f0_block) is no then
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
            set f0_slug to MarkdownHtml.field_text(f0_block.slug)
            give back "<" + f0_tag + " id=\"" + MarkdownInline.escape_html(f0_slug) + "\">" + MarkdownHtml.safe_render(f0_block.inlines) + "</" + f0_tag + ">"
        end
        if f0_block.type is "paragraph" then
            give back "<p>" + MarkdownHtml.safe_render(f0_block.inlines) + "</p>"
        end
        if f0_block.type is "code" then
            set f0_class_attr to ""
            set f0_language to MarkdownHtml.field_text(f0_block.language)
            if f0_language is not "" then
                set f0_class_attr to " class=\"language-" + MarkdownInline.escape_html(f0_language) + "\""
            end
            give back "<pre><code" + f0_class_attr + ">" + MarkdownInline.escape_html(MarkdownHtml.field_text(f0_block.text)) + "</code></pre>"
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
            if type_of(f0_block.items) is "list" then
                for each f0_item in MarkdownHtml.cap_items(f0_block.items, MAX_HTML_ITEMS)
                    if is_record(f0_item) is yes then
                        set f0_item_parts to push(f0_item_parts, "<li>" + MarkdownHtml.safe_render(f0_item.inlines) + "</li>")
                    end
                end
            end
            give back "<" + f0_tag + f0_start_attr + ">" + join(f0_item_parts, "") + "</" + f0_tag + ">"
        end
        if f0_block.type is "table" then
            set f0_aligns to []
            if type_of(f0_block.aligns) is "list" then
                set f0_aligns to MarkdownHtml.cap_items(f0_block.aligns, MAX_HTML_TABLE_CELLS)
            end
            set f0_header_parts to []
            set f0_col to 0
            if type_of(f0_block.header) is "list" then
                for each f0_cell in MarkdownHtml.cap_items(f0_block.header, MAX_HTML_TABLE_CELLS)
                    set f0_align_html to ""
                    if f0_col < length(f0_aligns) then
                        set f0_align_html to MarkdownHtml.alignment_attr(f0_aligns[f0_col])
                    end
                    set f0_header_parts to push(f0_header_parts, "<th" + f0_align_html + ">" + MarkdownHtml.safe_render(f0_cell) + "</th>")
                    set f0_col to f0_col + 1
                end
            end
            set f0_body_parts to []
            if type_of(f0_block.rows) is "list" then
                for each f0_row in MarkdownHtml.cap_items(f0_block.rows, MAX_HTML_TABLE_ROWS)
                    set f0_row_parts to []
                    set f0_col to 0
                    if type_of(f0_row) is "list" then
                        for each f0_cell in MarkdownHtml.cap_items(f0_row, MAX_HTML_TABLE_CELLS)
                            set f0_align_html to ""
                            if f0_col < length(f0_aligns) then
                                set f0_align_html to MarkdownHtml.alignment_attr(f0_aligns[f0_col])
                            end
                            set f0_row_parts to push(f0_row_parts, "<td" + f0_align_html + ">" + MarkdownHtml.safe_render(f0_cell) + "</td>")
                            set f0_col to f0_col + 1
                        end
                    end
                    set f0_body_parts to push(f0_body_parts, "<tr>" + join(f0_row_parts, "") + "</tr>")
                end
            end
            give back "<table><thead><tr>" + join(f0_header_parts, "") + "</tr></thead><tbody>" + join(f0_body_parts, "") + "</tbody></table>"
        end
        if f0_block.type is "hr" then
            give back "<hr>"
        end
        give back ""
    end

    to render_fragment(f1_value)
        import MarkdownInline
        import MarkdownParser
        set f1_document to f1_value
        if is_text(f1_value) then
            set f1_document to MarkdownParser.parse(f1_value)
        end
        if f1_document is nothing or is_record(f1_document) is no then
            give back ""
        end
        if type_of(f1_document.blocks) is not "list" then
            give back ""
        end
        set f1_parts to []
        for each f1_block in MarkdownHtml.cap_items(f1_document.blocks, MAX_HTML_BLOCKS)
            set f1_rendered to MarkdownHtml.render_block(f1_block)
            if f1_rendered is not "" then
                set f1_parts to push(f1_parts, f1_rendered)
            end
        end
        give back join(f1_parts, "\n")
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
        for each f2_heading in MarkdownHtml.cap_items(f2_document.outline, MAX_HTML_BLOCKS)
            if is_record(f2_heading) is yes then
                set f2_text to MarkdownHtml.field_text(f2_heading.text)
                if trim(f2_text) is not "" and f2_heading.level is 1 then
                    give back f2_text
                end
            end
        end
        for each f2_heading in MarkdownHtml.cap_items(f2_document.outline, MAX_HTML_BLOCKS)
            if is_record(f2_heading) is yes then
                set f2_text to MarkdownHtml.field_text(f2_heading.text)
                if trim(f2_text) is not "" then
                    give back f2_text
                end
            end
        end
        give back "Markdown"
    end

    to render_document(f3_value, f3_title)
        import MarkdownInline
        import MarkdownParser
        set f3_document to f3_value
        if is_text(f3_value) then
            set f3_document to MarkdownParser.parse(f3_value)
        end
        if f3_document is nothing or is_record(f3_document) is no then
            set f3_document to {blocks: [], outline: []}
        end
        set f3_page_title to MarkdownHtml.field_text(f3_title)
        if trim(f3_page_title) is "" then
            set f3_page_title to MarkdownHtml.document_title(f3_document)
        end
        set f3_lines to []
        set f3_lines to push(f3_lines, "<!DOCTYPE html>")
        set f3_lines to push(f3_lines, "<html lang=\"en\">")
        set f3_lines to push(f3_lines, "<head>")
        set f3_lines to push(f3_lines, "<meta charset=\"utf-8\">")
        set f3_lines to push(f3_lines, "<meta name=\"viewport\" content=\"width=device-width, initial-scale=1\">")
        set f3_lines to push(f3_lines, "<title>" + MarkdownInline.escape_html(f3_page_title) + "</title>")
        set f3_lines to push(f3_lines, "<style>body{font-family:system-ui,sans-serif;max-width:52rem;margin:2rem auto;padding:0 1rem;line-height:1.55;color:#1f2328}pre{background:#f6f8fa;padding:1rem;overflow:auto;border-radius:6px}code{font-family:ui-monospace,monospace}blockquote{border-left:4px solid #d0d7de;margin:0;padding-left:1rem;color:#57606a}table{border-collapse:collapse}td,th{border:1px solid #d0d7de;padding:.35rem .6rem}</style>")
        set f3_lines to push(f3_lines, "</head>")
        set f3_lines to push(f3_lines, "<body>")
        set f3_lines to push(f3_lines, "<main>")
        set f3_fragment to MarkdownHtml.render_fragment(f3_document)
        if f3_fragment is not "" then
            set f3_lines to push(f3_lines, f3_fragment)
        end
        set f3_lines to push(f3_lines, "</main>")
        set f3_lines to push(f3_lines, "</body>")
        set f3_lines to push(f3_lines, "</html>")
        give back join(f3_lines, "\n")
    end

    to to_html(f4_value, f4_title)
        import MarkdownInline
        import MarkdownParser
        give back MarkdownHtml.render_document(f4_value, f4_title)
    end

    export all
end
