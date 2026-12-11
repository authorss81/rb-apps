import app_delta_util
import app_delta_diff

module app_delta_render

    constant DR_RESET to "\u001b[0m"

    to dr_style(value, token, theme, profile)
        set ds_text to app_delta_util.du_sanitize(value)
        if profile is "none" then
            give back ds_text
        end
        give back app_delta_util.du_ansi(app_delta_util.du_theme_style(theme, token), profile) + ds_text + DR_RESET
    end

    to dr_render_tokens(tokens, theme, profile)
        set rt_parts to []
        for each rt_token in tokens
            set rt_text to rt_token.text
            if profile is "none" then
                append("rt_parts", rt_text)
            else if rt_token.style is "plain" or rt_token.style is "" then
                if rt_token.emph is yes then
                    append("rt_parts", "\u001b[7m" + rt_text + DR_RESET)
                else
                    append("rt_parts", rt_text)
                end
            else
                set rt_styled to app_delta_util.du_ansi(app_delta_util.du_theme_style(theme, rt_token.style), profile) + rt_text + DR_RESET
                if rt_token.emph is yes then
                    set rt_styled to "\u001b[7m" + rt_styled
                end
                append("rt_parts", rt_styled)
            end
        end
        give back text.join(rt_parts, "")
    end

    to dr_split_tokens(tokens, start, finish)
        set st_out to []
        set st_at to 0
        set st_start to start
        set st_finish to finish
        if st_start < 0 then
            set st_start to 0
        end
        if st_finish < st_start then
            set st_finish to st_start
        end
        for each st_token in tokens
            set st_text to st_token.text
            set st_len to length(st_text)
            set st_end to st_at + st_len
            if st_end <= st_start or st_at >= st_finish then
                append("st_out", {text: st_text, style: st_token.style, emph: no})
            else
                if st_at < st_start then
                    append("st_out", {text: text.slice(st_text, 0, st_start - st_at), style: st_token.style, emph: no})
                end
                set st_mid_start to st_at
                if st_start > st_mid_start then
                    set st_mid_start to st_start
                end
                set st_mid_end to st_end
                if st_finish < st_mid_end then
                    set st_mid_end to st_finish
                end
                if st_mid_end > st_mid_start then
                    append("st_out", {text: text.slice(st_text, st_mid_start - st_at, st_mid_end - st_mid_start), style: st_token.style, emph: yes})
                end
                if st_end > st_finish then
                    append("st_out", {text: text.slice(st_text, st_finish - st_at, st_end - st_finish), style: st_token.style, emph: no})
                end
            end
            set st_at to st_end
        end
        give back st_out
    end

    to dr_render_content(text, language, state, span, width, options, theme, profile)
        set rc_display to app_delta_util.du_expand_tabs(app_delta_util.du_sanitize(text), options.tabs)
        if width > 0 then
            set rc_display to app_delta_util.du_fit_text(rc_display, width)
        end
        set rc_span to span
        if rc_span is not nothing then
            set rc_start to rc_span.start
            set rc_finish to rc_span.finish
            if rc_start < 0 then
                set rc_start to 0
            end
            if rc_finish > length(rc_display) then
                set rc_finish to length(rc_display)
            end
            if rc_finish <= rc_start then
                set rc_span to nothing
            else
                set rc_span to {start: rc_start, finish: rc_finish}
            end
        end
        set rc_language to language
        if options.highlight is no then
            set rc_language to nothing
        end
        if rc_language is nothing then
            if rc_span is nothing or profile is "none" then
                give back {rendered: rc_display, state: state, display: rc_display}
            end
        else if rc_language.name is "Plain Text" then
            if rc_span is nothing or profile is "none" then
                give back {rendered: rc_display, state: state, display: rc_display}
            end
        end
        set rc_highlight to app_delta_util.du_highlight_line(rc_display, rc_language, state)
        set rc_tokens to rc_highlight.tokens
        if rc_span is not nothing then
            set rc_tokens to dr_split_tokens(rc_tokens, rc_span.start, rc_span.finish)
        else
            set rc_plain_tokens to []
            for each rc_token in rc_tokens
                append("rc_plain_tokens", {text: rc_token.text, style: rc_token.style, emph: no})
            end
            set rc_tokens to rc_plain_tokens
        end
        give back {rendered: dr_render_tokens(rc_tokens, theme, profile), state: rc_highlight.state, display: rc_display}
    end

    to dr_number_width(maximum)
        set nw_max to maximum
        if nw_max < 1 then
            set nw_max to 1
        end
        give back length(to_text(nw_max))
    end

    to dr_label(number, width)
        if number is nothing then
            give back app_delta_util.du_repeat_space(width)
        end
        give back app_delta_util.du_pad_left(to_text(number), width)
    end

    to dr_line_number_mode(options)
        set nm_mode to text.lowercase(text.trim(app_delta_util.du_text(options.line_numbers)))
        if nm_mode is "none" or nm_mode is "off" or nm_mode is "no" then
            give back "none"
        end
        if nm_mode is "old" or nm_mode is "left" then
            give back "old"
        end
        if nm_mode is "new" or nm_mode is "right" then
            give back "new"
        end
        give back "both"
    end

    to dr_show_old_number(options)
        set so_mode to dr_line_number_mode(options)
        if so_mode is "none" or so_mode is "new" then
            give back no
        end
        give back yes
    end

    to dr_show_new_number(options)
        set sn_mode to dr_line_number_mode(options)
        if sn_mode is "none" or sn_mode is "old" then
            give back no
        end
        give back yes
    end

    to dr_gutter_width(options, old_width, new_width)
        set gw_width to 2
        if dr_show_old_number(options) is yes then
            set gw_width to gw_width + old_width + 1
        end
        if dr_show_new_number(options) is yes then
            set gw_width to gw_width + new_width + 1
        end
        give back gw_width
    end

    to dr_hunk_header(hunk, theme, profile, width)
        set hh_text to hunk.header
        if width > 0 then
            set hh_text to app_delta_util.du_fit_text(hh_text, width)
        end
        give back dr_style(hh_text, "accent", theme, profile)
    end

    to dr_file_header(file, theme, profile, width)
        set fh_path to app_delta_util.du_sanitize(file.display)
        if fh_path is "" then
            set fh_path to "(unknown file)"
        end
        set fh_lines to []
        set fh_title to "=== " + fh_path + " ==="
        if width > 0 then
            set fh_title to app_delta_util.du_fit_text(fh_title, width)
        end
        append("fh_lines", dr_style(fh_title, "accent", theme, profile))
        set fh_meta to app_delta_util.du_sanitize(file.status)
        if file.is_rename is yes and file.rename_from is not "" and file.rename_to is not "" then
            set fh_meta to fh_meta + " | renamed from " + app_delta_util.du_sanitize(file.rename_from) + " to " + app_delta_util.du_sanitize(file.rename_to)
        end
        if file.similarity is not "" then
            set fh_meta to fh_meta + " | similarity " + app_delta_util.du_sanitize(file.similarity)
        end
        if file.is_binary is yes and file.status is not "binary" then
            set fh_meta to fh_meta + " | binary"
        end
        if file.crlf is yes then
            set fh_meta to fh_meta + " | CRLF"
        end
        set fh_meta to fh_meta + " | " + to_text(length(file.hunks)) + " hunk(s) | +" + to_text(file.adds) + " -" + to_text(file.dels)
        if width > 0 then
            set fh_meta to app_delta_util.du_fit_text(fh_meta, width)
        end
        append("fh_lines", dr_style(fh_meta, "muted", theme, profile))
        give back fh_lines
    end

    to dr_binary_lines(file, theme, profile, width)
        set bl_lines to []
        set bl_message to app_delta_util.du_sanitize(file.binary_message)
        if bl_message is "" then
            set bl_message to "Binary file differs"
        end
        if width > 0 then
            set bl_message to app_delta_util.du_fit_text(bl_message, width)
        end
        append("bl_lines", dr_style(bl_message, "modified", theme, profile))
        give back bl_lines
    end

    to dr_unified_line(line, language, state, span, old_width, new_width, options, theme, profile)
        set ul_prefix to ""
        if dr_show_old_number(options) is yes then
            set ul_prefix to ul_prefix + dr_label(line.old_num, old_width) + " "
        end
        if dr_show_new_number(options) is yes then
            set ul_prefix to ul_prefix + dr_label(line.new_num, new_width) + " "
        end
        set ul_content_width to 0
        if options.width > 0 then
            set ul_content_width to options.width - dr_gutter_width(options, old_width, new_width)
            if ul_content_width < 1 then
                set ul_content_width to 1
            end
        end
        set ul_content to dr_render_content(line.text, language, state, span, ul_content_width, options, theme, profile)
        set ul_sign_style to "plain"
        if line.kind is "add" then
            set ul_sign_style to "added"
        else if line.kind is "del" then
            set ul_sign_style to "removed"
        else if line.kind is "no_newline" then
            set ul_sign_style to "muted"
        end
        set ul_sign to dr_style(line.sign, ul_sign_style, theme, profile)
        give back {line: ul_prefix + ul_sign + " " + ul_content.rendered, state: ul_content.state}
    end

    to dr_change_pair_spans(left_text, right_text, options)
        set cp_left to app_delta_util.du_expand_tabs(app_delta_util.du_sanitize(left_text), options.tabs)
        set cp_right to app_delta_util.du_expand_tabs(app_delta_util.du_sanitize(right_text), options.tabs)
        give back app_delta_diff.dd_word_spans(cp_left, cp_right)
    end

    to dr_unified_lines(files, options, theme, profile)
        set uf_out to []
        for each uf_file in files
            for each uf_header in dr_file_header(uf_file, theme, profile, options.width)
                append("uf_out", uf_header)
            end
            if uf_file.is_binary is yes and length(uf_file.hunks) is 0 then
                for each uf_binary in dr_binary_lines(uf_file, theme, profile, options.width)
                    append("uf_out", uf_binary)
                end
            else
                set uf_old_width to dr_number_width(uf_file.old_max)
                set uf_new_width to dr_number_width(uf_file.new_max)
                set uf_state to app_delta_util.du_initial_highlight_state()
                for each uf_hunk in uf_file.hunks
                    append("uf_out", dr_hunk_header(uf_hunk, theme, profile, options.width))
                    set uf_index to 0
                    while uf_index < length(uf_hunk.lines)
                        set uf_line to uf_hunk.lines[uf_index]
                        if uf_line.kind is "del" or uf_line.kind is "add" then
                            set uf_block to []
                            set uf_dels to []
                            set uf_adds to []
                            while uf_index < length(uf_hunk.lines)
                                set uf_scan to uf_hunk.lines[uf_index]
                                if uf_scan.kind is "del" then
                                    append("uf_block", uf_scan)
                                    append("uf_dels", uf_scan)
                                    set uf_index to uf_index + 1
                                else if uf_scan.kind is "add" then
                                    append("uf_block", uf_scan)
                                    append("uf_adds", uf_scan)
                                    set uf_index to uf_index + 1
                                else
                                    break
                                end
                            end
                            set uf_old_spans to []
                            set uf_new_spans to []
                            set uf_pair_count to app_delta_util.du_min(length(uf_dels), length(uf_adds))
                            set uf_pair to 0
                            while uf_pair < uf_pair_count
                                set uf_spans to dr_change_pair_spans(uf_dels[uf_pair].text, uf_adds[uf_pair].text, options)
                                if uf_spans is nothing then
                                    append("uf_old_spans", nothing)
                                    append("uf_new_spans", nothing)
                                else
                                    append("uf_old_spans", uf_spans.old)
                                    append("uf_new_spans", uf_spans.new)
                                end
                                set uf_pair to uf_pair + 1
                            end
                            while length(uf_old_spans) < length(uf_dels)
                                append("uf_old_spans", nothing)
                            end
                            while length(uf_new_spans) < length(uf_adds)
                                append("uf_new_spans", nothing)
                            end
                            set uf_old_at to 0
                            set uf_new_at to 0
                            for each uf_item in uf_block
                                set uf_span to nothing
                                if uf_item.kind is "del" then
                                    set uf_span to uf_old_spans[uf_old_at]
                                    set uf_old_at to uf_old_at + 1
                                else
                                    set uf_span to uf_new_spans[uf_new_at]
                                    set uf_new_at to uf_new_at + 1
                                end
                                set uf_rendered to dr_unified_line(uf_item, uf_file.language, uf_state, uf_span, uf_old_width, uf_new_width, options, theme, profile)
                                append("uf_out", uf_rendered.line)
                                set uf_state to uf_rendered.state
                            end
                        else if uf_line.kind is "no_newline" then
                            set uf_note_indent to dr_gutter_width(options, uf_old_width, uf_new_width)
                            set uf_note_text to app_delta_util.du_sanitize(uf_line.text)
                            if options.width > 0 then
                                set uf_note_width to options.width - uf_note_indent
                                if uf_note_width < 1 then
                                    set uf_note_width to 1
                                end
                                set uf_note_text to app_delta_util.du_fit_text(uf_note_text, uf_note_width)
                            end
                            set uf_note to app_delta_util.du_repeat_space(uf_note_indent) + dr_style(uf_note_text, "muted", theme, profile)
                            append("uf_out", uf_note)
                            set uf_index to uf_index + 1
                        else
                            set uf_rendered to dr_unified_line(uf_line, uf_file.language, uf_state, nothing, uf_old_width, uf_new_width, options, theme, profile)
                            append("uf_out", uf_rendered.line)
                            set uf_state to uf_rendered.state
                            set uf_index to uf_index + 1
                        end
                    end
                end
            end
        end
        give back uf_out
    end

    to dr_side_column(width, old_width, new_width)
        set sc_available to width - old_width - new_width - 5
        if sc_available < 16 then
            give back 0
        end
        give back math.floor(sc_available / 2)
    end

    to dr_side_pair(left_line, right_line, left_span, right_span, file, column, old_width, new_width, left_state, right_state, options, theme, profile)
        set sp_left_rendered to ""
        set sp_left_display to ""
        set sp_left_state to left_state
        if left_line is not nothing then
            set sp_left to dr_render_content(left_line.text, file.language, left_state, left_span, column, options, theme, profile)
            set sp_left_rendered to sp_left.rendered
            set sp_left_display to sp_left.display
            set sp_left_state to sp_left.state
        end
        set sp_right_rendered to ""
        set sp_right_display to ""
        set sp_right_state to right_state
        if right_line is not nothing then
            set sp_right to dr_render_content(right_line.text, file.language, right_state, right_span, column, options, theme, profile)
            set sp_right_rendered to sp_right.rendered
            set sp_right_display to sp_right.display
            set sp_right_state to sp_right.state
        end
        set sp_left_num to nothing
        if left_line is not nothing then
            set sp_left_num to left_line.old_num
        end
        set sp_right_num to nothing
        if right_line is not nothing then
            set sp_right_num to right_line.new_num
        end
        set sp_left_pad to column - app_delta_util.du_display_width(sp_left_display)
        if sp_left_pad < 0 then
            set sp_left_pad to 0
        end
        set sp_right_pad to column - app_delta_util.du_display_width(sp_right_display)
        if sp_right_pad < 0 then
            set sp_right_pad to 0
        end
        set sp_left_prefix to ""
        if dr_show_old_number(options) is yes then
            set sp_left_prefix to dr_label(sp_left_num, old_width) + " "
        end
        set sp_right_prefix to ""
        if dr_show_new_number(options) is yes then
            set sp_right_prefix to dr_label(sp_right_num, new_width) + " "
        end
        set sp_left_cell to sp_left_prefix + sp_left_rendered + app_delta_util.du_repeat_space(sp_left_pad)
        set sp_right_cell to sp_right_prefix + sp_right_rendered + app_delta_util.du_repeat_space(sp_right_pad)
        give back {line: sp_left_cell + " | " + sp_right_cell, left_state: sp_left_state, right_state: sp_right_state}
    end

    to dr_side_lines(files, options, theme, profile)
        set sf_max_old to 1
        set sf_max_new to 1
        set sf_has_hunks to no
        for each sf_check in files
            if length(sf_check.hunks) > 0 then
                set sf_has_hunks to yes
                set sf_check_old to dr_number_width(sf_check.old_max)
                set sf_check_new to dr_number_width(sf_check.new_max)
                if sf_check_old > sf_max_old then
                    set sf_max_old to sf_check_old
                end
                if sf_check_new > sf_max_new then
                    set sf_max_new to sf_check_new
                end
            end
        end
        if sf_has_hunks is yes and dr_side_column(options.width, sf_max_old, sf_max_new) < 8 then
            give back dr_unified_lines(files, options, theme, profile)
        end
        set sf_out to []
        for each sf_file in files
            for each sf_header in dr_file_header(sf_file, theme, profile, options.width)
                append("sf_out", sf_header)
            end
            if sf_file.is_binary is yes and length(sf_file.hunks) is 0 then
                for each sf_binary in dr_binary_lines(sf_file, theme, profile, options.width)
                    append("sf_out", sf_binary)
                end
            else
                set sf_old_width to dr_number_width(sf_file.old_max)
                set sf_new_width to dr_number_width(sf_file.new_max)
                set sf_column to dr_side_column(options.width, sf_old_width, sf_new_width)
                set sf_left_state to app_delta_util.du_initial_highlight_state()
                set sf_right_state to app_delta_util.du_initial_highlight_state()
                for each sf_hunk in sf_file.hunks
                    append("sf_out", dr_hunk_header(sf_hunk, theme, profile, options.width))
                    set sf_index to 0
                    while sf_index < length(sf_hunk.lines)
                        set sf_line to sf_hunk.lines[sf_index]
                        if sf_line.kind is "del" or sf_line.kind is "add" then
                            set sf_dels to []
                            set sf_adds to []
                            while sf_index < length(sf_hunk.lines)
                                set sf_scan to sf_hunk.lines[sf_index]
                                if sf_scan.kind is "del" then
                                    append("sf_dels", sf_scan)
                                    set sf_index to sf_index + 1
                                else if sf_scan.kind is "add" then
                                    append("sf_adds", sf_scan)
                                    set sf_index to sf_index + 1
                                else
                                    break
                                end
                            end
                            set sf_row_count to app_delta_util.du_max(length(sf_dels), length(sf_adds))
                            set sf_row to 0
                            while sf_row < sf_row_count
                                set sf_left_line to nothing
                                set sf_right_line to nothing
                                set sf_left_span to nothing
                                set sf_right_span to nothing
                                if sf_row < length(sf_dels) then
                                    set sf_left_line to sf_dels[sf_row]
                                end
                                if sf_row < length(sf_adds) then
                                    set sf_right_line to sf_adds[sf_row]
                                end
                                if sf_left_line is not nothing and sf_right_line is not nothing then
                                    set sf_spans to dr_change_pair_spans(sf_left_line.text, sf_right_line.text, options)
                                    if sf_spans is not nothing then
                                        set sf_left_span to sf_spans.old
                                        set sf_right_span to sf_spans.new
                                    end
                                end
                                set sf_rendered to dr_side_pair(sf_left_line, sf_right_line, sf_left_span, sf_right_span, sf_file, sf_column, sf_old_width, sf_new_width, sf_left_state, sf_right_state, options, theme, profile)
                                append("sf_out", sf_rendered.line)
                                set sf_left_state to sf_rendered.left_state
                                set sf_right_state to sf_rendered.right_state
                                set sf_row to sf_row + 1
                            end
                        else if sf_line.kind is "no_newline" then
                            set sf_note_text to app_delta_util.du_sanitize(sf_line.text)
                            if options.width > 0 then
                                set sf_note_text to app_delta_util.du_fit_text(sf_note_text, options.width)
                            end
                            append("sf_out", dr_style(sf_note_text, "muted", theme, profile))
                            set sf_index to sf_index + 1
                        else
                            set sf_rendered to dr_side_pair(sf_line, sf_line, nothing, nothing, sf_file, sf_column, sf_old_width, sf_new_width, sf_left_state, sf_right_state, options, theme, profile)
                            append("sf_out", sf_rendered.line)
                            set sf_left_state to sf_rendered.left_state
                            set sf_right_state to sf_rendered.right_state
                            set sf_index to sf_index + 1
                        end
                    end
                end
            end
        end
        give back sf_out
    end

    to dr_render(files, options, theme, profile)
        if options.mode is "side" then
            give back dr_side_lines(files, options, theme, profile)
        end
        give back dr_unified_lines(files, options, theme, profile)
    end

    to dr_pages(lines, rows)
        set pg_size to rows
        if pg_size < 1 then
            set pg_size to 1
        end
        set pg_out to []
        set pg_at to 0
        while pg_at < length(lines)
            set pg_page to []
            set pg_end to pg_at + pg_size
            if pg_end > length(lines) then
                set pg_end to length(lines)
            end
            set pg_index to pg_at
            while pg_index < pg_end
                append("pg_page", lines[pg_index])
                set pg_index to pg_index + 1
            end
            append("pg_out", pg_page)
            set pg_at to pg_end
        end
        give back pg_out
    end

    to dr_pager_should_quit(answer)
        set pq_answer to text.lowercase(app_delta_util.du_text(answer))
        if pq_answer is "" then
            give back yes
        end
        give back text.trim(pq_answer) is "q"
    end

    to dr_run_pager(lines, rows)
        set rp_pages to dr_pages(lines, rows)
        set rp_index to 0
        while rp_index < length(rp_pages)
            say text.join(rp_pages[rp_index], "\n")
            set rp_index to rp_index + 1
            if rp_index < length(rp_pages) then
                say "-- more -- (Enter to continue, q to quit)"
                set rp_answer to ""
                try
                    set rp_answer to input()
                catch error
                    set rp_answer to "q"
                end
                if dr_pager_should_quit(rp_answer) then
                    set rp_index to length(rp_pages)
                end
            end
        end
        give back nothing
    end

    to dr_hunk_offsets(files, lines)
        set ho_offsets to []
        set ho_order to []
        set ho_file to 0
        while ho_file < length(files)
            set ho_hunk to 0
            while ho_hunk < length(files[ho_file].hunks)
                append("ho_order", {file: ho_file, hunk: ho_hunk})
                set ho_hunk to ho_hunk + 1
            end
            set ho_file to ho_file + 1
        end
        set ho_order_at to 0
        set ho_index to 0
        while ho_index < length(lines)
            set ho_visible to app_delta_util.du_strip_ansi(lines[ho_index])
            if text.starts_with(ho_visible, "@@ ") then
                if ho_order_at < length(ho_order) then
                    set ho_entry to ho_order[ho_order_at]
                    append("ho_offsets", {file: ho_entry.file, hunk: ho_entry.hunk, index: ho_index})
                    set ho_order_at to ho_order_at + 1
                end
            end
            set ho_index to ho_index + 1
        end
        give back ho_offsets
    end

    to dr_offset_for(state, offsets)
        for each of_entry in offsets
            if of_entry.file is state.file and of_entry.hunk is state.hunk then
                give back of_entry.index
            end
        end
        give back 0
    end

    to dr_window(lines, start, rows)
        set wn_out to []
        set wn_size to rows
        if wn_size < 1 then
            set wn_size to 1
        end
        set wn_at to start
        if wn_at < 0 then
            set wn_at to 0
        end
        set wn_end to wn_at + wn_size
        if wn_end > length(lines) then
            set wn_end to length(lines)
        end
        while wn_at < wn_end
            append("wn_out", lines[wn_at])
            set wn_at to wn_at + 1
        end
        give back wn_out
    end

    to dr_run_viewer(files, options, theme, profile)
        set rv_lines to dr_render(files, options, theme, profile)
        set rv_offsets to dr_hunk_offsets(files, rv_lines)
        set rv_state to app_delta_diff.dd_first_position(files)
        if options.file_index >= 0 and options.file_index < length(files) then
            set rv_state.file to options.file_index
        end
        if rv_state.file < length(files) then
            if options.hunk_index >= 0 and options.hunk_index < length(files[rv_state.file].hunks) then
                set rv_state.hunk to options.hunk_index
            end
        end
        set rv_scroll to 0
        while rv_state.quit is no
            set rv_start to rv_scroll
            if rv_scroll is 0 then
                set rv_start to dr_offset_for(rv_state, rv_offsets)
            end
            set rv_window to dr_window(rv_lines, rv_start, options.rows)
            if length(rv_window) > 0 then
                say text.join(rv_window, "\n")
            end
            say "-- " + app_delta_diff.dd_position_label(rv_state, files) + " -- j/k hunk, f/b file, g/G ends, space page, q/blank quit"
            set rv_key to ""
            try
                set rv_key to input()
            catch error
                set rv_key to "q"
            end
            if rv_key is "" then
                set rv_state.quit to yes
            else if rv_key is " " then
                set rv_next to rv_start + options.rows
                if rv_next < length(rv_lines) then
                    set rv_scroll to rv_next
                end
            else
                set rv_applied to app_delta_diff.dd_apply_key(rv_state, rv_key, files)
                set rv_state to rv_applied.state
                set rv_scroll to 0
                if rv_applied.status is "quit" then
                    set rv_state.quit to yes
                end
            end
        end
        give back {ok: yes, status: 0, message: ""}
    end

    export all
end
