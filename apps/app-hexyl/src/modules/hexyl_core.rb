module Hexyl
    constant HX_APP_NAME to "app-hexyl"
    constant HX_APP_VERSION to "0.1.0"
    constant HX_RESET to "[0m"
    constant HX_NULL_COLOR to "[2;37m"
    constant HX_CONTROL_COLOR to "[1;35m"
    constant HX_WHITESPACE_COLOR to "[1;34m"
    constant HX_ASCII_COLOR to "[32m"
    constant HX_NON_ASCII_COLOR to "[1;33m"
    constant HX_INVALID_COLOR to "[1;31m"
    constant HX_OFFSET_COLOR to "[2;37m"
    constant HX_BORDER_COLOR to "[2m"
    constant HX_DEFAULT_BYTES_PER_LINE to 16
    constant HX_DEFAULT_PAGE_LINES to 16
    constant HX_MAX_PAGE_LINES to 10000
    constant HX_MAX_BYTES_PER_LINE to 64
    constant HX_DEFAULT_OFFSET_WIDTH to 8
    constant HX_DECIMAL_OFFSET_WIDTH to 10
    constant HX_HEX_DIGITS to "0123456789abcdef"
    constant HX_HEX_DIGITS_UPPER to "0123456789ABCDEF"
    to option(options, name, fallback)
        if not is_record(options) then
            give back fallback
        end
        set opt_wanted to text.lowercase(to_text(name))
        for each opt_key in keys(options)
            if text.lowercase(to_text(opt_key)) is opt_wanted then
                set opt_value to collections.field(options, opt_key)
                if opt_value is not nothing then
                    give back opt_value
                end
            end
        end
        give back fallback
    end
    to default_options()
        give back {offset: 0, offset_explicit: no, view_length: -1, bytes_per_line: HX_DEFAULT_BYTES_PER_LINE, group_size: 1, base: 16, offset_width: -1, offset_width_explicit: no, color: no, show_ascii: yes, uppercase: no, page_lines: HX_DEFAULT_PAGE_LINES, page: -1, page_set: no, interactive: no, legend: no, path: "", help: no, version: no, error: nothing}
    end
    to clamp_number(value, low, high)
        set cln_value to value
        if cln_value < low then
            set cln_value to low
        end
        if cln_value > high then
            set cln_value to high
        end
        give back cln_value
    end
    to number_at_least(value, low)
        if not is_number(value) then
            give back no
        end
        if value < low then
            give back no
        end
        give back yes
    end
    to number_in_range(value, low, high)
        if not is_number(value) then
            give back no
        end
        if value < low or value > high then
            give back no
        end
        give back yes
    end
    to repeat_text(value, count)
        set rpt_out to ""
        set rpt_i to 0
        while rpt_i < count
            set rpt_out to rpt_out + value
            set rpt_i to rpt_i + 1
        end
        give back rpt_out
    end
    to pad_left(value, width, filler)
        set pdl_text to to_text(value)
        if length(pdl_text) >= width then
            give back pdl_text
        end
        give back repeat_text(filler, width - length(pdl_text)) + pdl_text
    end
    to text_slice(value, start, count)
        if not is_text(value) then
            give back ""
        end
        set tsl_start to start
        if tsl_start < 0 then
            set tsl_start to 0
        end
        if tsl_start > length(value) then
            set tsl_start to length(value)
        end
        set tsl_count to count
        if tsl_count < 0 then
            set tsl_count to 0
        end
        if tsl_start + tsl_count > length(value) then
            set tsl_count to length(value) - tsl_start
        end
        if tsl_count <= 0 then
            give back ""
        end
        give back text.slice(value, tsl_start, tsl_count)
    end
    to parse_uint(raw)
        if not is_text(raw) then
            if is_number(raw) then
                if raw < 0 then
                    give back nothing
                end
                give back floor(raw)
            end
            give back nothing
        end
        set pun_clean to text.lowercase(text.trim(raw))
        set pun_clean to text.replace(pun_clean, "_", "")
        if pun_clean is "" then
            give back nothing
        end
        if text.starts_with(pun_clean, "-") then
            give back nothing
        end
        set pun_base to 10
        if text.starts_with(pun_clean, "0x") then
            set pun_base to 16
            set pun_clean to text_slice(pun_clean, 2, length(pun_clean) - 2)
        else if text.starts_with(pun_clean, "0o") then
            set pun_base to 8
            set pun_clean to text_slice(pun_clean, 2, length(pun_clean) - 2)
        else if text.starts_with(pun_clean, "0b") then
            set pun_base to 2
            set pun_clean to text_slice(pun_clean, 2, length(pun_clean) - 2)
        else if text.ends_with(pun_clean, "h") then
            set pun_base to 16
            set pun_clean to text_slice(pun_clean, 0, length(pun_clean) - 1)
        end
        if pun_clean is "" then
            give back nothing
        end
        set pun_multiplier to 1
        if pun_base is 10 then
            set pun_last to text_slice(pun_clean, length(pun_clean) - 1, 1)
            if pun_last is "k" then
                set pun_multiplier to 1024
                set pun_clean to text_slice(pun_clean, 0, length(pun_clean) - 1)
            else if pun_last is "m" then
                set pun_multiplier to 1048576
                set pun_clean to text_slice(pun_clean, 0, length(pun_clean) - 1)
            else if pun_last is "g" then
                set pun_multiplier to 1073741824
                set pun_clean to text_slice(pun_clean, 0, length(pun_clean) - 1)
            end
        end
        if pun_clean is "" then
            give back nothing
        end
        set pun_digits to "0123456789"
        if pun_base is 16 then
            set pun_digits to HX_HEX_DIGITS
        else if pun_base is 8 then
            set pun_digits to "01234567"
        else if pun_base is 2 then
            set pun_digits to "01"
        end
        set pun_value to 0
        set pun_i to 0
        while pun_i < length(pun_clean)
            set pun_digit to text.index_of(pun_digits, text_slice(pun_clean, pun_i, 1))
            if pun_digit is nothing then
                give back nothing
            end
            set pun_value to pun_value * pun_base + pun_digit
            set pun_i to pun_i + 1
        end
        give back pun_value * pun_multiplier
    end
    to parse_offset(raw)
        give back parse_uint(raw)
    end
    to normalize_options(options)
        set nop_out to default_options()
        if not is_record(options) then
            set nop_out.offset_width to HX_DEFAULT_OFFSET_WIDTH
            give back nop_out
        end
        set nop_base to option(options, "base", nop_out.base)
        if is_number(nop_base) then
            if floor(nop_base) is 10 then
                set nop_out.base to 10
            else
                set nop_out.base to 16
            end
        else if text.lowercase(to_text(nop_base)) is "dec" or text.lowercase(to_text(nop_base)) is "decimal" or text.lowercase(to_text(nop_base)) is "10" then
            set nop_out.base to 10
        else
            set nop_out.base to 16
        end
        set nop_offset to option(options, "offset", nop_out.offset)
        if is_number(nop_offset) then
            set nop_out.offset to floor(nop_offset)
        else
            set nop_parsed_offset to parse_offset(nop_offset)
            if nop_parsed_offset is not nothing then
                set nop_out.offset to nop_parsed_offset
            end
        end
        if nop_out.offset < 0 then
            set nop_out.offset to 0
        end
        set nop_offset_explicit to option(options, "offset_explicit", nop_out.offset_explicit)
        if nop_offset_explicit is yes or nop_offset_explicit is no then
            set nop_out.offset_explicit to nop_offset_explicit
        end
        set nop_page_set to option(options, "page_set", nop_out.page_set)
        if nop_page_set is yes or nop_page_set is no then
            set nop_out.page_set to nop_page_set
        end
        set nop_view to option(options, "view_length", nothing)
        if nop_view is nothing then
            set nop_view to option(options, "length", nothing)
        end
        if nop_view is not nothing then
            if is_number(nop_view) then
                set nop_out.view_length to floor(nop_view)
            else if text.lowercase(to_text(nop_view)) is "all" or text.lowercase(to_text(nop_view)) is "rest" then
                set nop_out.view_length to -1
            else
                set nop_parsed_view to parse_offset(nop_view)
                if nop_parsed_view is not nothing then
                    set nop_out.view_length to nop_parsed_view
                end
            end
        end
        set nop_bytes to option(options, "bytes_per_line", nothing)
        if nop_bytes is nothing then
            set nop_bytes to option(options, "bytes", nothing)
        end
        if nop_bytes is nothing then
            set nop_bytes to option(options, "width", nothing)
        end
        if nop_bytes is not nothing then
            set nop_parsed_bytes to parse_uint(nop_bytes)
            if nop_parsed_bytes is not nothing then
                set nop_out.bytes_per_line to clamp_number(nop_parsed_bytes, 1, HX_MAX_BYTES_PER_LINE)
            end
        end
        set nop_group to option(options, "group_size", nothing)
        if nop_group is nothing then
            set nop_group to option(options, "group", nothing)
        end
        if nop_group is not nothing then
            set nop_parsed_group to parse_uint(nop_group)
            if nop_parsed_group is not nothing then
                set nop_out.group_size to clamp_number(nop_parsed_group, 1, nop_out.bytes_per_line)
            end
        end
        set nop_width to option(options, "offset_width", nothing)
        set nop_width_valid to no
        set nop_out.offset_width_explicit to no
        if nop_width is not nothing then
            set nop_parsed_width to parse_uint(nop_width)
            if nop_parsed_width is not nothing then
                set nop_out.offset_width to clamp_number(nop_parsed_width, 1, 32)
                set nop_width_valid to yes
                set nop_out.offset_width_explicit to yes
            end
        end
        if nop_width_valid is no then
            if nop_out.base is 10 then
                set nop_out.offset_width to HX_DECIMAL_OFFSET_WIDTH
            else
                set nop_out.offset_width to HX_DEFAULT_OFFSET_WIDTH
            end
        end
        set nop_color to option(options, "color", nop_out.color)
        if nop_color is yes or nop_color is no then
            set nop_out.color to nop_color
        end
        set nop_ascii to option(options, "show_ascii", nothing)
        if nop_ascii is nothing then
            set nop_ascii to option(options, "ascii", nothing)
        end
        if nop_ascii is yes or nop_ascii is no then
            set nop_out.show_ascii to nop_ascii
        end
        set nop_upper to option(options, "uppercase", nop_out.uppercase)
        if nop_upper is yes or nop_upper is no then
            set nop_out.uppercase to nop_upper
        end
        set nop_lines to option(options, "page_lines", nothing)
        if nop_lines is nothing then
            set nop_lines to option(options, "lines", nothing)
        end
        if nop_lines is nothing then
            set nop_lines to nop_out.page_lines
        end
        if is_number(nop_lines) then
            set nop_out.page_lines to clamp_number(floor(nop_lines), 1, HX_MAX_PAGE_LINES)
        else
            set nop_parsed_lines to parse_uint(nop_lines)
            if nop_parsed_lines is not nothing then
                set nop_out.page_lines to clamp_number(nop_parsed_lines, 1, HX_MAX_PAGE_LINES)
            end
        end
        set nop_page to option(options, "page", nop_out.page)
        if is_number(nop_page) then
            set nop_out.page to floor(nop_page)
        end
        set nop_interactive to option(options, "interactive", nop_out.interactive)
        if nop_interactive is yes or nop_interactive is no then
            set nop_out.interactive to nop_interactive
        end
        set nop_legend to option(options, "legend", nop_out.legend)
        if nop_legend is yes or nop_legend is no then
            set nop_out.legend to nop_legend
        end
        set nop_path to option(options, "path", nop_out.path)
        if is_text(nop_path) then
            set nop_out.path to nop_path
        end
        set nop_help to option(options, "help", nop_out.help)
        if nop_help is yes or nop_help is no then
            set nop_out.help to nop_help
        end
        set nop_version to option(options, "version", nop_out.version)
        if nop_version is yes or nop_version is no then
            set nop_out.version to nop_version
        end
        give back nop_out
    end
    to to_radix(value, base, width, uppercase)
        set rad_value to floor(value)
        if rad_value < 0 then
            set rad_value to 0
        end
        set rad_base to 16
        if base is 2 or base is 8 or base is 10 or base is 16 then
            set rad_base to base
        end
        set rad_digits to HX_HEX_DIGITS
        if uppercase is yes then
            set rad_digits to HX_HEX_DIGITS_UPPER
        end
        set rad_out to ""
        if rad_value is 0 then
            set rad_out to "0"
        else
            set rad_working to rad_value
            while rad_working > 0
                set rad_digit to rad_working % rad_base
                set rad_out to text_slice(rad_digits, rad_digit, 1) + rad_out
                set rad_working to floor(rad_working / rad_base)
            end
        end
        while length(rad_out) < width
            set rad_out to "0" + rad_out
        end
        give back rad_out
    end
    to format_offset(value, base, width, uppercase)
        set fof_base to 16
        if base is 10 then
            set fof_base to 10
        end
        give back to_radix(value, fof_base, width, uppercase)
    end
    to byte_value(value)
        if not is_number(value) then
            give back nothing
        end
        set byv_value to floor(value)
        if byv_value < 0 or byv_value > 255 then
            give back nothing
        end
        give back byv_value
    end
    to byte_hex(value, uppercase)
        set byh_value to byte_value(value)
        if byh_value is nothing then
            give back "??"
        end
        give back to_radix(byh_value, 16, 2, uppercase)
    end
    to bytes_from(value)
        if is_list(value) then
            set byf_out to []
            for each byf_item in value
                set byf_out to push(byf_out, byf_item)
            end
            give back byf_out
        end
        if is_text(value) then
            give back bytes_from_text(value)
        end
        give back []
    end
    to byte_at(values, index)
        if not is_list(values) then
            give back nothing
        end
        if index < 0 or index >= length(values) then
            give back nothing
        end
        give back values[index]
    end
    to slice_bytes(values, offset, count)
        set sby_values to values
        if not is_list(sby_values) then
            set sby_values to bytes_from(sby_values)
        end
        set sby_total to length(sby_values)
        set sby_start to clamp_number(offset, 0, sby_total)
        set sby_count to count
        if sby_count < 0 then
            set sby_count to sby_total - sby_start
        end
        if sby_start + sby_count > sby_total then
            set sby_count to sby_total - sby_start
        end
        set sby_out to []
        set sby_i to 0
        while sby_i < sby_count
            set sby_out to push(sby_out, sby_values[sby_start + sby_i])
            set sby_i to sby_i + 1
        end
        give back sby_out
    end
    to byte_class(value)
        set byc_value to byte_value(value)
        if byc_value is nothing then
            give back "invalid"
        end
        if byc_value is 0 then
            give back "null"
        end
        if byc_value is 9 or byc_value is 10 or byc_value is 11 or byc_value is 12 or byc_value is 13 or byc_value is 32 then
            give back "whitespace"
        end
        if byc_value < 32 or byc_value is 127 then
            give back "control"
        end
        if byc_value < 127 then
            give back "ascii"
        end
        give back "non_ascii"
    end
    to classify_byte(value)
        give back byte_class(value)
    end
    to class_color(name)
        set clc_name to text.lowercase(to_text(name))
        if clc_name is "null" then
            give back HX_NULL_COLOR
        end
        if clc_name is "control" then
            give back HX_CONTROL_COLOR
        end
        if clc_name is "whitespace" then
            give back HX_WHITESPACE_COLOR
        end
        if clc_name is "ascii" then
            give back HX_ASCII_COLOR
        end
        if clc_name is "non_ascii" then
            give back HX_NON_ASCII_COLOR
        end
        if clc_name is "invalid" then
            give back HX_INVALID_COLOR
        end
        give back ""
    end
    to color_for_byte(value)
        give back class_color(byte_class(value))
    end
    to colorize(value, color, enabled)
        if enabled is not yes then
            give back to_text(value)
        end
        if color is "" then
            give back to_text(value)
        end
        give back color + to_text(value) + HX_RESET
    end
    to ascii_char(value)
        set asc_value to byte_value(value)
        if asc_value is nothing then
            give back "."
        end
        if asc_value < 32 or asc_value > 126 then
            give back "."
        end
        give back bytes.text([asc_value])
    end
    to ascii_text(values)
        set ast_out to ""
        set ast_values to values
        if not is_list(ast_values) then
            set ast_values to bytes_from(ast_values)
        end
        for each ast_value in ast_values
            set ast_out to ast_out + ascii_char(ast_value)
        end
        give back ast_out
    end
    to render_line(values, offset, options)
        set rl_opts to normalize_options(options)
        set rl_values to values
        if not is_list(rl_values) then
            set rl_values to bytes_from(rl_values)
        end
        set rl_bpl to rl_opts.bytes_per_line
        set rl_group to rl_opts.group_size
        if rl_group < 1 then
            set rl_group to 1
        end
        if rl_group > rl_bpl then
            set rl_group to rl_bpl
        end
        set rl_offset_text to format_offset(offset, rl_opts.base, rl_opts.offset_width, rl_opts.uppercase)
        set rl_line to colorize(rl_offset_text, HX_OFFSET_COLOR, rl_opts.color) + "  "
        set rl_hex to ""
        set rl_i to 0
        while rl_i < rl_bpl
            if rl_i > 0 then
                if rl_group > 1 and rl_i % rl_group is 0 then
                    set rl_hex to rl_hex + "  "
                else
                    set rl_hex to rl_hex + " "
                end
            end
            set rl_byte to byte_at(rl_values, rl_i)
            if rl_byte is nothing then
                set rl_hex to rl_hex + "  "
            else
                set rl_hex to rl_hex + colorize(byte_hex(rl_byte, rl_opts.uppercase), color_for_byte(rl_byte), rl_opts.color)
            end
            set rl_i to rl_i + 1
        end
        set rl_line to rl_line + rl_hex
        if rl_opts.show_ascii is yes then
            set rl_border to colorize("|", HX_BORDER_COLOR, rl_opts.color)
            set rl_panel to ""
            set rl_j to 0
            while rl_j < rl_bpl
                set rl_panel_byte to byte_at(rl_values, rl_j)
                if rl_panel_byte is nothing then
                    set rl_panel to rl_panel + " "
                else
                    set rl_panel to rl_panel + colorize(ascii_char(rl_panel_byte), color_for_byte(rl_panel_byte), rl_opts.color)
                end
                set rl_j to rl_j + 1
            end
            set rl_line to rl_line + "  " + rl_border + rl_panel + rl_border
        end
        give back rl_line
    end
    to render_dump(data, options)
        set rd_opts to normalize_options(options)
        set rd_data to bytes_from(data)
        set rd_total to length(rd_data)
        set rd_start to clamp_number(rd_opts.offset, 0, rd_total)
        set rd_count to rd_total - rd_start
        if rd_opts.view_length >= 0 and rd_count > rd_opts.view_length then
            set rd_count to rd_opts.view_length
        end
        set rd_selected to slice_bytes(rd_data, rd_start, rd_count)
        set rd_lines to []
        set rd_i to 0
        while rd_i < length(rd_selected)
            set rd_line to render_line(slice_bytes(rd_selected, rd_i, rd_opts.bytes_per_line), rd_start + rd_i, rd_opts)
            set rd_lines to push(rd_lines, rd_line)
            set rd_i to rd_i + rd_opts.bytes_per_line
        end
        give back text.join(rd_lines, "\n")
    end
    to render(data, options)
        give back render_dump(data, options)
    end
    to hex_dump(data, options)
        give back render_dump(data, options)
    end
    to legend(options)
        set lgn_opts to normalize_options(options)
        set lgn_items to ["null", "whitespace", "control", "ascii", "non_ascii", "invalid"]
        set lgn_parts to []
        for each lgn_item in lgn_items
            set lgn_parts to push(lgn_parts, colorize(lgn_item, class_color(lgn_item), lgn_opts.color))
        end
        give back "legend: " + text.join(lgn_parts, "  ")
    end
    to session_page_bytes(session)
        if not is_record(session) then
            give back HX_DEFAULT_BYTES_PER_LINE * HX_DEFAULT_PAGE_LINES
        end
        set spb_bytes to option(session, "page_bytes", nothing)
        if not is_number(spb_bytes) or spb_bytes < 1 then
            set spb_bpl to option(session, "bytes_per_line", HX_DEFAULT_BYTES_PER_LINE)
            set spb_lines to option(session, "page_lines", HX_DEFAULT_PAGE_LINES)
            if not is_number(spb_bpl) or spb_bpl < 1 then
                set spb_bpl to HX_DEFAULT_BYTES_PER_LINE
            end
            if not is_number(spb_lines) or spb_lines < 1 then
                set spb_lines to HX_DEFAULT_PAGE_LINES
            end
            set spb_bytes to floor(spb_bpl) * floor(spb_lines)
        end
        set spb_bytes to floor(spb_bytes)
        set spb_view to option(session, "view_length", -1)
        if is_number(spb_view) and spb_view >= 0 and spb_view < spb_bytes then
            set spb_bytes to floor(spb_view)
        end
        if spb_bytes < 1 then
            set spb_bytes to 1
        end
        give back spb_bytes
    end
    to session_position(session)
        set spo_data to option(session, "data", [])
        set spo_total to 0
        if is_list(spo_data) then
            set spo_total to length(spo_data)
        else
            set spo_data to bytes_from(spo_data)
            set spo_total to length(spo_data)
        end
        set spo_page_bytes to session_page_bytes(session)
        set spo_pages to 0
        if spo_total > 0 then
            set spo_pages to floor((spo_total - 1) / spo_page_bytes) + 1
        end
        set spo_page to 0
        if spo_total > 0 then
            set spo_page to floor(option(session, "offset", 0) / spo_page_bytes)
            if spo_page > spo_pages - 1 then
                set spo_page to spo_pages - 1
            end
        end
        give back {offset: option(session, "offset", 0), total: spo_total, page: spo_page, pages: spo_pages, page_bytes: spo_page_bytes}
    end
    to session_view(session)
        set sv_length to session_page_bytes(session)
        set sv_data to option(session, "data", [])
        give back slice_bytes(sv_data, option(session, "offset", 0), sv_length)
    end
    to session_goto(session, offset)
        set sgo_session to session
        set sgo_data to option(sgo_session, "data", [])
        if not is_list(sgo_data) then
            set sgo_data to bytes_from(sgo_data)
            set sgo_session.data to sgo_data
        end
        set sgo_total to length(sgo_data)
        set sgo_offset to offset
        if not is_number(sgo_offset) then
            set sgo_parsed to parse_offset(sgo_offset)
            if sgo_parsed is nothing then
                set sgo_offset to 0
            else
                set sgo_offset to sgo_parsed
            end
        end
        set sgo_session.offset to clamp_number(floor(sgo_offset), 0, sgo_total)
        set sgo_session.message to ""
        give back sgo_session
    end
    to session_page(session, page)
        set spg_session to session
        set spg_position to session_position(spg_session)
        set spg_requested to page
        if not is_number(spg_requested) then
            set spg_parsed to parse_uint(spg_requested)
            if spg_parsed is nothing then
                set spg_requested to 0
            else
                set spg_requested to spg_parsed
            end
        end
        set spg_page to floor(spg_requested)
        if spg_page < 0 then
            set spg_page to 0
        end
        if spg_position.pages > 0 and spg_page > spg_position.pages - 1 then
            set spg_page to spg_position.pages - 1
        end
        if spg_position.pages is 0 then
            set spg_page to 0
        end
        set spg_session.offset to spg_page * spg_position.page_bytes
        if spg_session.offset > spg_position.total then
            set spg_session.offset to spg_position.total
        end
        set spg_session.message to ""
        give back spg_session
    end
    to session_next(session)
        set snx_session to session
        set snx_position to session_position(snx_session)
        set snx_page_bytes to snx_position.page_bytes
        set snx_total to snx_position.total
        if snx_total <= 0 then
            set snx_session.offset to 0
            set snx_session.message to ""
            give back snx_session
        end
        set snx_last to floor((snx_total - 1) / snx_page_bytes) * snx_page_bytes
        set snx_offset to option(snx_session, "offset", 0)
        if snx_offset >= snx_total then
            set snx_session.offset to snx_offset
        else
            set snx_session.offset to clamp_number(snx_offset + snx_page_bytes, 0, snx_last)
        end
        set snx_session.message to ""
        give back snx_session
    end
    to session_prev(session)
        set spr_session to session
        set spr_position to session_position(spr_session)
        set spr_page_bytes to spr_position.page_bytes
        set spr_total to spr_position.total
        if spr_total <= 0 then
            set spr_session.offset to 0
            set spr_session.message to ""
            give back spr_session
        end
        set spr_last to floor((spr_total - 1) / spr_page_bytes) * spr_page_bytes
        set spr_offset to option(spr_session, "offset", 0)
        if spr_offset >= spr_total then
            set spr_session.offset to spr_last
        else
            set spr_session.offset to clamp_number(spr_offset - spr_page_bytes, 0, spr_last)
        end
        set spr_session.message to ""
        give back spr_session
    end
    to session_last(session)
        set sls_position to session_position(session)
        if sls_position.pages is 0 then
            give back session_page(session, 0)
        end
        give back session_page(session, sls_position.pages - 1)
    end
    to session_render(session)
        set srn_length to session_page_bytes(session)
        set srn_options to {offset: option(session, "offset", 0), view_length: srn_length, bytes_per_line: option(session, "bytes_per_line", HX_DEFAULT_BYTES_PER_LINE), group_size: option(session, "group_size", 1), base: option(session, "base", 16), offset_width: option(session, "offset_width", HX_DEFAULT_OFFSET_WIDTH), color: option(session, "color", no), show_ascii: option(session, "show_ascii", yes), uppercase: option(session, "uppercase", no)}
        give back render_dump(option(session, "data", []), srn_options)
    end
    to session_summary(session)
        set ssm_position to session_position(session)
        set ssm_offset to format_offset(ssm_position.offset, option(session, "base", 16), option(session, "offset_width", HX_DEFAULT_OFFSET_WIDTH), option(session, "uppercase", no))
        set ssm_end to ssm_position.offset + ssm_position.page_bytes
        if ssm_end > ssm_position.total then
            set ssm_end to ssm_position.total
        end
        set ssm_pages to to_text(ssm_position.pages)
        set ssm_page to "0"
        if ssm_position.pages > 0 then
            set ssm_page to to_text(ssm_position.page + 1)
        end
        give back "offset " + ssm_offset + "  bytes " + to_text(ssm_position.offset) + "-" + to_text(ssm_end) + " of " + to_text(ssm_position.total) + "  page " + ssm_page + "/" + ssm_pages
    end
    to new_session(data, options)
        set ns_opts to normalize_options(options)
        set ns_data to bytes_from(data)
        set ns_total to length(ns_data)
        set ns_offset to ns_opts.offset
        if ns_opts.page >= 0 and ns_opts.offset_explicit is no then
            set ns_stride to ns_opts.bytes_per_line * ns_opts.page_lines
            if ns_opts.view_length >= 0 and ns_opts.view_length < ns_stride then
                set ns_stride to ns_opts.view_length
            end
            if ns_stride < 1 then
                set ns_stride to 1
            end
            set ns_offset to ns_opts.page * ns_stride
        end
        set ns_session to {data: ns_data, offset: clamp_number(ns_offset, 0, ns_total), bytes_per_line: ns_opts.bytes_per_line, group_size: ns_opts.group_size, base: ns_opts.base, offset_width: ns_opts.offset_width, offset_width_explicit: ns_opts.offset_width_explicit, color: ns_opts.color, show_ascii: ns_opts.show_ascii, uppercase: ns_opts.uppercase, page_lines: ns_opts.page_lines, page_bytes: ns_opts.bytes_per_line * ns_opts.page_lines, view_length: ns_opts.view_length, running: yes, message: "", history: []}
        set ns_session.message to ""
        if ns_opts.page >= 0 and ns_opts.offset_explicit is no then
            set ns_session to session_page(ns_session, ns_opts.page)
        end
        give back ns_session
    end
    to split_words(value)
        set sw_normalized to text.replace(to_text(value), "\t", " ")
        set sw_normalized to text.replace(sw_normalized, "\r", " ")
        set sw_normalized to text.replace(sw_normalized, "\n", " ")
        set sw_out to []
        for each sw_part in text.split(sw_normalized, " ")
            if sw_part is not "" then
                set sw_out to push(sw_out, sw_part)
            end
        end
        give back sw_out
    end
    to command_help()
        set cmh_lines to ["commands:", "  n, next, down        show the next page", "  p, prev, up          show the previous page", "  g, top, home         jump to the first page", "  G, end, bottom       jump to the last page", "  goto OFFSET          jump to a byte offset (0x, 0o, 0b or decimal)", "  line N               jump to line N (zero based)", "  page N               jump to page N (zero based)", "  bytes N              set bytes per line", "  group N              set the byte group size", "  length N|all         limit the visible bytes", "  ascii [on|off]       toggle the ASCII panel", "  color [on|off]       toggle ANSI byte colors", "  base hex|dec         choose the offset base", "  help, ?              show this help", "  q, quit, exit        leave the viewer"]
        give back text.join(cmh_lines, "\n")
    end
    to execute_command(session, line)
        set exc_session to session
        set exc_words to split_words(line)
        if length(exc_words) is 0 then
            set exc_session.message to ""
            give back exc_session
        end
        set exc_cmd to exc_words[0]
        set exc_lower to text.lowercase(exc_cmd)
        set exc_arg to ""
        if length(exc_words) > 1 then
            set exc_arg to exc_words[1]
        end
        if exc_cmd is "G" or exc_lower is "end" or exc_lower is "bottom" or exc_lower is "last" then
            set exc_session to session_last(exc_session)
            set exc_session.message to session_summary(exc_session)
            give back exc_session
        end
        if exc_lower is "g" or exc_lower is "top" or exc_lower is "home" or exc_lower is "first" then
            set exc_session to session_goto(exc_session, 0)
            set exc_session.message to session_summary(exc_session)
            give back exc_session
        end
        if exc_lower is "q" or exc_lower is "quit" or exc_lower is "exit" then
            set exc_session.running to no
            set exc_session.message to "bye"
            give back exc_session
        end
        if exc_lower is "n" or exc_lower is "next" or exc_lower is "down" or exc_lower is "pagedown" or exc_lower is "]" then
            set exc_session to session_next(exc_session)
            set exc_session.message to session_summary(exc_session)
            give back exc_session
        end
        if exc_lower is "p" or exc_lower is "prev" or exc_lower is "previous" or exc_lower is "up" or exc_lower is "pageup" or exc_lower is "[" then
            set exc_session to session_prev(exc_session)
            set exc_session.message to session_summary(exc_session)
            give back exc_session
        end
        if exc_lower is "goto" or exc_lower is "offset" or exc_lower is "seek" then
            set exc_target to parse_offset(exc_arg)
            if exc_target is nothing then
                set exc_session.message to "goto needs a byte offset"
            else
                set exc_session to session_goto(exc_session, exc_target)
                set exc_session.message to session_summary(exc_session)
            end
            give back exc_session
        end
        if text.starts_with(exc_cmd, "@") then
            set exc_target to parse_offset(text_slice(exc_cmd, 1, length(exc_cmd) - 1))
            if exc_target is nothing then
                set exc_session.message to "goto needs a byte offset"
            else
                set exc_session to session_goto(exc_session, exc_target)
                set exc_session.message to session_summary(exc_session)
            end
            give back exc_session
        end
        if exc_lower is "line" then
            set exc_target to parse_offset(exc_arg)
            if exc_target is nothing then
                set exc_session.message to "line needs a line number"
            else
                set exc_session to session_goto(exc_session, exc_target * option(exc_session, "bytes_per_line", HX_DEFAULT_BYTES_PER_LINE))
                set exc_session.message to session_summary(exc_session)
            end
            give back exc_session
        end
        if exc_lower is "page" then
            set exc_target to parse_offset(exc_arg)
            if exc_target is nothing then
                set exc_session.message to "page needs a page number"
            else
                set exc_session to session_page(exc_session, exc_target)
                set exc_session.message to session_summary(exc_session)
            end
            give back exc_session
        end
        if exc_lower is "bytes" or exc_lower is "width" then
            set exc_target to parse_uint(exc_arg)
            if not number_in_range(exc_target, 1, HX_MAX_BYTES_PER_LINE) then
                set exc_session.message to "bytes needs a number from 1 to " + to_text(HX_MAX_BYTES_PER_LINE)
            else
                set exc_session.bytes_per_line to exc_target
                if exc_session.group_size > exc_target then
                    set exc_session.group_size to exc_target
                end
                set exc_session.page_bytes to exc_session.bytes_per_line * option(exc_session, "page_lines", HX_DEFAULT_PAGE_LINES)
                set exc_session.message to "bytes per line set to " + to_text(exc_target)
            end
            give back exc_session
        end
        if exc_lower is "group" then
            set exc_target to parse_uint(exc_arg)
            if not number_in_range(exc_target, 1, option(exc_session, "bytes_per_line", HX_DEFAULT_BYTES_PER_LINE)) then
                set exc_session.message to "group needs a number from 1 to the bytes per line"
            else
                set exc_session.group_size to exc_target
                set exc_session.message to "group size set to " + to_text(exc_target)
            end
            give back exc_session
        end
        if exc_lower is "length" then
            if text.lowercase(exc_arg) is "all" or exc_arg is "-1" then
                set exc_session.view_length to -1
                set exc_session.message to "length set to all"
            else
                set exc_target to parse_offset(exc_arg)
                if not number_at_least(exc_target, 1) then
                    set exc_session.message to "length needs a positive number or all"
                else
                    set exc_session.view_length to exc_target
                    set exc_session.message to "length set to " + to_text(exc_target)
                end
            end
            give back exc_session
        end
        if exc_lower is "ascii" then
            if exc_arg is "" then
                if option(exc_session, "show_ascii", yes) is yes then
                    set exc_session.show_ascii to no
                else
                    set exc_session.show_ascii to yes
                end
            else if text.lowercase(exc_arg) is "on" or text.lowercase(exc_arg) is "yes" or text.lowercase(exc_arg) is "1" then
                set exc_session.show_ascii to yes
            else if text.lowercase(exc_arg) is "off" or text.lowercase(exc_arg) is "no" or text.lowercase(exc_arg) is "0" then
                set exc_session.show_ascii to no
            else
                set exc_session.message to "ascii needs on or off"
                give back exc_session
            end
            set exc_session.message to "ascii panel " + to_text(exc_session.show_ascii)
            give back exc_session
        end
        if exc_lower is "color" or exc_lower is "colour" then
            if exc_arg is "" then
                if option(exc_session, "color", no) is yes then
                    set exc_session.color to no
                else
                    set exc_session.color to yes
                end
            else if text.lowercase(exc_arg) is "on" or text.lowercase(exc_arg) is "yes" or text.lowercase(exc_arg) is "1" then
                set exc_session.color to yes
            else if text.lowercase(exc_arg) is "off" or text.lowercase(exc_arg) is "no" or text.lowercase(exc_arg) is "0" then
                set exc_session.color to no
            else
                set exc_session.message to "color needs on or off"
                give back exc_session
            end
            set exc_session.message to "color " + to_text(exc_session.color)
            give back exc_session
        end
        if exc_lower is "base" then
            if text.lowercase(exc_arg) is "hex" or exc_arg is "16" then
                set exc_session.base to 16
                if option(exc_session, "offset_width_explicit", no) is no then
                    set exc_session.offset_width to HX_DEFAULT_OFFSET_WIDTH
                end
                set exc_session.message to "base set to hex"
            else if text.lowercase(exc_arg) is "dec" or text.lowercase(exc_arg) is "decimal" or exc_arg is "10" then
                set exc_session.base to 10
                if option(exc_session, "offset_width_explicit", no) is no then
                    set exc_session.offset_width to HX_DECIMAL_OFFSET_WIDTH
                end
                set exc_session.message to "base set to decimal"
            else
                set exc_session.message to "base needs hex or dec"
            end
            give back exc_session
        end
        if exc_lower is "help" or exc_cmd is "?" then
            set exc_session.message to command_help()
            give back exc_session
        end
        if exc_lower is "legend" then
            set exc_session.message to legend(exc_session)
            give back exc_session
        end
        set exc_direct to parse_offset(exc_cmd)
        if exc_direct is not nothing then
            set exc_session to session_goto(exc_session, exc_direct)
            set exc_session.message to session_summary(exc_session)
            give back exc_session
        end
        set exc_session.message to "unknown command: " + exc_cmd
        give back exc_session
    end
    to interactive(session)
        set int_session to session
        while int_session.running is yes
            if int_session.message is not "" then
                say int_session.message
            end
            set int_session.message to ""
            say session_render(int_session)
            say session_summary(int_session)
            set int_line to input()
            if int_line is "" then
                set int_session.running to no
            else
                set int_session to execute_command(int_session, int_line)
            end
        end
        give back int_session
    end
    to split_option(argument)
        set sop_sep to text.index_of(argument, "=")
        if sop_sep is nothing then
            give back {name: argument, value: "", has_value: no}
        end
        give back {name: text_slice(argument, 0, sop_sep), value: text_slice(argument, sop_sep + 1, length(argument) - sop_sep - 1), has_value: yes}
    end
    to parse_args(arguments)
        set par_options to default_options()
        set par_paths to []
        set par_stop to no
        set par_offset_explicit to no
        set par_i to 0
        while par_i < length(arguments)
            set par_arg to arguments[par_i]
            if par_stop is yes then
                set par_paths to push(par_paths, par_arg)
                set par_i to par_i + 1
            else if par_arg is "--" then
                set par_stop to yes
                set par_i to par_i + 1
            else if par_arg is "-" then
                set par_paths to push(par_paths, par_arg)
                set par_i to par_i + 1
            else if par_arg is "--help" or par_arg is "-h" then
                set par_options.help to yes
                set par_i to par_i + 1
            else if par_arg is "--version" or par_arg is "-V" then
                set par_options.version to yes
                set par_i to par_i + 1
            else if par_arg is "--color" then
                set par_options.color to yes
                set par_i to par_i + 1
            else if par_arg is "--no-color" then
                set par_options.color to no
                set par_i to par_i + 1
            else if par_arg is "--ascii" then
                set par_options.show_ascii to yes
                set par_i to par_i + 1
            else if par_arg is "--no-ascii" then
                set par_options.show_ascii to no
                set par_i to par_i + 1
            else if par_arg is "--uppercase" then
                set par_options.uppercase to yes
                set par_i to par_i + 1
            else if par_arg is "--lowercase" then
                set par_options.uppercase to no
                set par_i to par_i + 1
            else if par_arg is "--decimal" then
                set par_options.base to 10
                set par_i to par_i + 1
            else if par_arg is "--hex" then
                set par_options.base to 16
                set par_i to par_i + 1
            else if par_arg is "--interactive" or par_arg is "-i" then
                set par_options.interactive to yes
                set par_i to par_i + 1
            else if par_arg is "--legend" then
                set par_options.legend to yes
                set par_i to par_i + 1
            else if text.starts_with(par_arg, "-") then
                set par_pair to split_option(par_arg)
                set par_name to par_pair.name
                set par_value to par_pair.value
                set par_has to par_pair.has_value
                set par_needs to par_name is "--offset" or par_name is "-o" or par_name is "--length" or par_name is "-l" or par_name is "--bytes" or par_name is "-b" or par_name is "--width" or par_name is "--group" or par_name is "-g" or par_name is "--lines" or par_name is "--page" or par_name is "-p" or par_name is "--base" or par_name is "--offset-width"
                if par_needs is no then
                    set par_options.error to "Unknown option: " + par_name
                    give back par_options
                end
                if par_has is no then
                    if par_i + 1 >= length(arguments) then
                        set par_options.error to par_name + " needs a value."
                        give back par_options
                    end
                    set par_value to arguments[par_i + 1]
                    set par_i to par_i + 2
                else
                    set par_i to par_i + 1
                end
                if par_name is "--offset" or par_name is "-o" then
                    set par_target to parse_offset(par_value)
                    if par_target is nothing then
                        set par_options.error to "invalid offset: " + par_value
                        give back par_options
                    end
                    set par_options.offset to par_target
                    set par_offset_explicit to yes
                else if par_name is "--length" or par_name is "-l" then
                    if text.lowercase(par_value) is "all" or text.lowercase(par_value) is "rest" then
                        set par_options.view_length to -1
                    else
                        set par_target to parse_offset(par_value)
                        if not number_at_least(par_target, 1) then
                            set par_options.error to "invalid length: " + par_value
                            give back par_options
                        end
                        set par_options.view_length to par_target
                    end
                else if par_name is "--bytes" or par_name is "-b" or par_name is "--width" then
                    set par_target to parse_uint(par_value)
                    if not number_in_range(par_target, 1, HX_MAX_BYTES_PER_LINE) then
                        set par_options.error to "bytes per line must be from 1 to " + to_text(HX_MAX_BYTES_PER_LINE)
                        give back par_options
                    end
                    set par_options.bytes_per_line to par_target
                else if par_name is "--group" or par_name is "-g" then
                    set par_target to parse_uint(par_value)
                    if not number_at_least(par_target, 1) then
                        set par_options.error to "group size must be at least 1"
                        give back par_options
                    end
                    set par_options.group_size to par_target
                else if par_name is "--lines" then
                    set par_target to parse_uint(par_value)
                    if not number_at_least(par_target, 1) then
                        set par_options.error to "lines must be at least 1"
                        give back par_options
                    end
                    if par_target > HX_MAX_PAGE_LINES then
                        set par_target to HX_MAX_PAGE_LINES
                    end
                    set par_options.page_lines to par_target
                else if par_name is "--page" or par_name is "-p" then
                    set par_target to parse_uint(par_value)
                    if par_target is nothing then
                        set par_options.error to "invalid page: " + par_value
                        give back par_options
                    end
                    set par_options.page to par_target
                    set par_options.page_set to yes
                else if par_name is "--base" then
                    if text.lowercase(par_value) is "hex" or par_value is "16" then
                        set par_options.base to 16
                    else if text.lowercase(par_value) is "dec" or text.lowercase(par_value) is "decimal" or par_value is "10" then
                        set par_options.base to 10
                    else
                        set par_options.error to "base must be hex or dec"
                        give back par_options
                    end
                else if par_name is "--offset-width" then
                    set par_target to parse_uint(par_value)
                    if not number_in_range(par_target, 1, 32) then
                        set par_options.error to "offset width must be from 1 to 32"
                        give back par_options
                    end
                    set par_options.offset_width to par_target
                end
            else
                set par_paths to push(par_paths, par_arg)
                set par_i to par_i + 1
            end
        end
        if par_options.group_size > par_options.bytes_per_line then
            set par_options.group_size to par_options.bytes_per_line
        end
        set par_options.offset_explicit to par_offset_explicit
        if par_options.page >= 0 and par_offset_explicit is no then
            set par_page_stride to par_options.bytes_per_line * par_options.page_lines
            if par_options.view_length >= 0 and par_options.view_length < par_page_stride then
                set par_page_stride to par_options.view_length
            end
            if par_page_stride < 1 then
                set par_page_stride to 1
            end
            set par_options.offset to par_options.page * par_page_stride
        end
        if length(par_paths) > 1 then
            set par_options.error to "Only one input file is supported."
            give back par_options
        end
        if length(par_paths) is 1 then
            set par_options.path to par_paths[0]
        end
        if par_options.interactive is yes and par_options.path is "-" then
            set par_options.error to "Interactive mode cannot read commands and file data from '-' at the same time."
            give back par_options
        end
        give back par_options
    end
    to usage()
        set usg_lines to [HX_APP_NAME + " " + HX_APP_VERSION + " - hex viewer with byte classes, an ASCII panel and offset navigation", "", "Usage:", "  rb run src/app-hexyl.rb [options] FILE", "", "Options:", "  -o, --offset N       start at N bytes (0x, 0o, 0b or decimal)", "  -l, --length N       show at most N bytes (all shows the rest)", "  -b, --bytes N        bytes per line (1-64, default 16)", "  -g, --group N        group size inside a line (default 1)", "  -p, --page N         start at zero-based page N", "      --lines N        lines per interactive page (default 16)", "      --base hex|dec   offset base (default hex)", "      --offset-width N zero padding for offsets", "      --ascii          show the ASCII panel (default)", "      --no-ascii       hide the ASCII panel", "      --color          enable ANSI byte-class colors", "      --no-color       disable ANSI colors (default)", "      --uppercase      print hexadecimal digits in uppercase", "      --lowercase      print hexadecimal digits in lowercase (default)", "      --interactive    read navigation commands from standard input", "      --legend         print the byte-class legend", "  -h, --help           show this help", "  -V, --version        show the version", "", "Byte classes: null, whitespace, control, ascii, non_ascii, invalid.", "Use FILE '-' to read standard input as UTF-8 text (not with --interactive).", "Offsets accept 0x, 0o, 0b, trailing h, underscores and k/M/G suffixes."]
        give back text.join(usg_lines, "\n")
    end
    to read_input(path)
        set rin_path to to_text(path)
        if rin_path is "" then
            give back {ok: no, data: [], text: "", message: "No input file given. Try --help."}
        end
        if rin_path is "-" then
            set rin_path to "/dev/stdin"
        end
        if files.exists(rin_path) is no then
            give back {ok: no, data: [], text: "", message: "No such file or directory: " + rin_path}
        end
        set rin_text to ""
        try
            set rin_text to files.read(rin_path)
        catch error of Error rin_problem
            give back {ok: no, data: [], text: "", message: "Cannot read " + rin_path + ": " + rin_problem.message}
        end
        give back {ok: yes, data: bytes_from_text(rin_text), text: rin_text, message: ""}
    end
    to run(arguments)
        set run_options to parse_args(arguments)
        if run_options.error is not nothing then
            give back {ok: no, output: "", message: run_options.error}
        end
        if run_options.help is yes then
            give back {ok: yes, output: usage(), message: ""}
        end
        if run_options.version is yes then
            give back {ok: yes, output: HX_APP_NAME + " " + HX_APP_VERSION, message: ""}
        end
        set run_loaded to read_input(run_options.path)
        if run_loaded.ok is no then
            give back {ok: no, output: "", message: run_loaded.message}
        end
        set run_session to new_session(run_loaded.data, run_options)
        set run_options.offset to option(run_session, "offset", run_options.offset)
        if run_options.interactive is yes then
            interactive(run_session)
            give back {ok: yes, output: "", message: ""}
        end
        set run_output to render_dump(run_loaded.data, run_options)
        if run_options.legend is yes then
            give back {ok: yes, output: legend(run_options) + "\n" + run_output, message: ""}
        end
        give back {ok: yes, output: run_output, message: ""}
    end
    to main(arguments)
        set man_result to run(arguments)
        if man_result.ok is yes then
            if man_result.output is not "" then
                say man_result.output
            end
        else
            console.error("Error: " + man_result.message)
        end
        give back nothing
    end
    export all
end
