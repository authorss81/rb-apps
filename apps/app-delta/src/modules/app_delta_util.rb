module app_delta_util

    constant DU_NUL to bytes.text([0])
    constant DU_MAX_TABS to 16
    constant DU_MAX_RANGE to 9007199254740991
    constant DU_MAX_DIGITS to 16

    constant DU_IDENT_START to "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ_$"
    constant DU_IDENT_CHARS to "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ_$0123456789"
    constant DU_DIGITS to "0123456789"
    constant DU_OPERATORS to "+-*/%=<>!&|^~?:"
    constant DU_PUNCTUATION to "(){}[],.;@#"

    to du_text(value)
        if value is nothing then
            give back ""
        end
        give back to_text(value)
    end

    to du_min(first_value, second_value)
        if first_value < second_value then
            give back first_value
        end
        give back second_value
    end

    to du_max(first_value, second_value)
        if first_value > second_value then
            give back first_value
        end
        give back second_value
    end

    to du_byte_size(value)
        give back length(bytes.from_text(du_text(value)))
    end

    to du_utf8_codepoint(value)
        if is_list(value) is no then
            give back 0
        end
        set uc_count to length(value)
        if uc_count <= 0 then
            give back 0
        end
        set uc_first to value[0]
        if uc_count is 1 then
            give back uc_first
        end
        if uc_count is 2 then
            give back uc_first % 32 * 64 + value[1] % 64
        end
        if uc_count is 3 then
            give back uc_first % 16 * 4096 + value[1] % 64 * 64 + value[2] % 64
        end
        if uc_count is 4 then
            give back uc_first % 8 * 262144 + value[1] % 64 * 4096 + value[2] % 64 * 64 + value[3] % 64
        end
        give back 0
    end

    to du_unsafe_codepoint(value)
        if is_number(value) is no then
            give back yes
        end
        set ucp_code to math.floor(value)
        if ucp_code is 9 then
            give back no
        end
        if ucp_code < 32 then
            give back yes
        end
        if ucp_code is 127 then
            give back yes
        end
        if ucp_code >= 128 and ucp_code <= 159 then
            give back yes
        end
        if ucp_code is 173 or ucp_code is 1564 then
            give back yes
        end
        if ucp_code >= 8203 and ucp_code <= 8207 then
            give back yes
        end
        if ucp_code >= 8232 and ucp_code <= 8238 then
            give back yes
        end
        if ucp_code >= 8288 and ucp_code <= 8297 then
            give back yes
        end
        if ucp_code is 65279 then
            give back yes
        end
        if ucp_code >= 65529 and ucp_code <= 65531 then
            give back yes
        end
        give back no
    end

    to du_sanitize(value)
        set sa_text to du_text(value)
        set sa_bytes to bytes.from_text(sa_text)
        set sa_safe to yes
        set sa_index to 0
        while sa_index < length(sa_bytes)
            set sa_byte to sa_bytes[sa_index]
            if sa_byte >= 128 then
                set sa_safe to no
            else if sa_byte < 32 and sa_byte is not 9 and sa_byte is not 10 and sa_byte is not 13 then
                set sa_safe to no
            else if sa_byte is 127 then
                set sa_safe to no
            end
            if sa_safe is no then
                break
            end
            set sa_index to sa_index + 1
        end
        if sa_safe is yes then
            give back sa_text
        end
        set sa_parts to []
        set sa_index to 0
        while sa_index < length(sa_text)
            set sa_char to text.slice(sa_text, sa_index, 1)
            if du_unsafe_codepoint(du_utf8_codepoint(bytes.from_text(sa_char))) is yes then
                append("sa_parts", "?")
            else
                append("sa_parts", sa_char)
            end
            set sa_index to sa_index + 1
        end
        give back text.join(sa_parts, "")
    end

    to du_is_blank(value)
        if not is_text(value) then
            give back yes
        end
        give back text.trim(value) is ""
    end

    to du_strip_bom(value)
        set sb_text to du_text(value)
        if text.starts_with(sb_text, "\uFEFF") then
            give back text.slice(sb_text, 1, length(sb_text) - 1)
        end
        give back sb_text
    end

    to du_slice(value, start, count)
        set sl_value to du_text(value)
        set sl_origin to start
        if sl_origin < 0 then
            set sl_origin to 0
        end
        if sl_origin > length(sl_value) then
            set sl_origin to length(sl_value)
        end
        set sl_size to count
        if sl_size < 0 then
            set sl_size to 0
        end
        set sl_finish to sl_origin + sl_size
        if sl_finish > length(sl_value) then
            set sl_finish to length(sl_value)
        end
        give back text.slice(sl_value, sl_origin, sl_finish - sl_origin)
    end

    to du_clamp(value, low, high)
        if value < low then
            give back low
        end
        if value > high then
            give back high
        end
        give back value
    end

    to du_contains(values, wanted)
        for each cnt_value in values
            if cnt_value is wanted then
                give back yes
            end
        end
        give back no
    end

    to du_contains_ci(values, word)
        set ci_word to text.lowercase(du_text(word))
        for each ci_value in values
            if text.lowercase(du_text(ci_value)) is ci_word then
                give back yes
            end
        end
        give back no
    end

    to du_drop_last(values)
        set dl_out to []
        if not is_list(values) then
            give back dl_out
        end
        set dl_index to 0
        while dl_index < length(values) - 1
            append("dl_out", values[dl_index])
            set dl_index to dl_index + 1
        end
        give back dl_out
    end

    to du_starts_at(value, index, prefix)
        if index < 0 then
            give back no
        end
        if length(prefix) is 0 then
            give back no
        end
        if index + length(prefix) > length(value) then
            give back no
        end
        give back text.slice(value, index, length(prefix)) is prefix
    end

    to du_bytes_text(data, start, finish)
        set bt_start to start
        set bt_end to finish
        if bt_start < 0 then
            set bt_start to 0
        end
        if bt_end > length(data) then
            set bt_end to length(data)
        end
        if bt_end <= bt_start then
            give back ""
        end
        set bt_parts to []
        set bt_index to bt_start
        while bt_index < bt_end
            append("bt_parts", data[bt_index])
            set bt_index to bt_index + 1
        end
        give back bytes.text(bt_parts)
    end

    to du_utf8_byte_len(data, index)
        if index < 0 or index >= length(data) then
            give back 1
        end
        set ub_byte to data[index]
        if ub_byte < 128 then
            give back 1
        end
        if ub_byte >= 192 and ub_byte < 224 and index + 1 < length(data) then
            give back 2
        end
        if ub_byte >= 224 and ub_byte < 240 and index + 2 < length(data) then
            give back 3
        end
        if ub_byte >= 240 and ub_byte < 248 and index + 3 < length(data) then
            give back 4
        end
        give back 1
    end

    to du_bytes_char(data, index)
        if index < 0 or index >= length(data) then
            give back ""
        end
        set bc_byte to data[index]
        if bc_byte < 128 then
            give back bytes.text([bc_byte])
        end
        set bc_len to du_utf8_byte_len(data, index)
        if bc_len > 1 then
            give back du_bytes_text(data, index, index + bc_len)
        end
        give back "\uFFFD"
    end

    to du_bytes_starts_pre(data, index, prefix)
        set bsp_size to length(prefix)
        if index < 0 then
            give back no
        end
        if bsp_size is 0 then
            give back no
        end
        if index + bsp_size > length(data) then
            give back no
        end
        set bsp_index to 0
        while bsp_index < bsp_size
            if data[index + bsp_index] is not prefix[bsp_index] then
                give back no
            end
            set bsp_index to bsp_index + 1
        end
        give back yes
    end

    to du_bytes_starts_at(data, index, prefix)
        give back du_bytes_starts_pre(data, index, bytes.from_text(du_text(prefix)))
    end

    to du_bytes_find_pre(data, start, needle)
        set bfp_size to length(needle)
        set bfp_at to start
        if bfp_at < 0 then
            set bfp_at to 0
        end
        if bfp_size is 0 then
            give back nothing
        end
        while bfp_at + bfp_size <= length(data)
            set bfp_index to 0
            set bfp_match to yes
            while bfp_index < bfp_size
                if data[bfp_at + bfp_index] is not needle[bfp_index] then
                    set bfp_match to no
                    break
                end
                set bfp_index to bfp_index + 1
            end
            if bfp_match is yes then
                give back bfp_at
            end
            set bfp_at to bfp_at + 1
        end
        give back nothing
    end

    to du_bytes_find_after(data, start, needle)
        give back du_bytes_find_pre(data, start, bytes.from_text(du_text(needle)))
    end

    to du_is_digit(character)
        if length(character) is not 1 then
            give back no
        end
        give back text.contains(DU_DIGITS, character)
    end

    to du_digit_value(value)
        set dv_text to text.trim(du_text(value))
        if dv_text is "" then
            give back nothing
        end
        set dv_index to 0
        while dv_index < length(dv_text)
            if not du_is_digit(text.slice(dv_text, dv_index, 1)) then
                give back nothing
            end
            set dv_index to dv_index + 1
        end
        set dv_start to 0
        while dv_start < length(dv_text)
            if text.slice(dv_text, dv_start, 1) is not "0" then
                break
            end
            set dv_start to dv_start + 1
        end
        set dv_digits to text.slice(dv_text, dv_start, length(dv_text) - dv_start)
        if dv_digits is "" then
            give back 0
        end
        if length(dv_digits) > DU_MAX_DIGITS then
            give back DU_MAX_RANGE
        end
        give back to_number(dv_digits)
    end

    to du_positive_int(value)
        set pi_text to text.trim(du_text(value))
        if pi_text is "" then
            give back nothing
        end
        if text.starts_with(pi_text, "+") then
            set pi_text to text.slice(pi_text, 1, length(pi_text) - 1)
        end
        if pi_text is "" then
            give back nothing
        end
        set pi_number to du_digit_value(pi_text)
        if pi_number is nothing then
            give back nothing
        end
        if pi_number < 1 then
            give back nothing
        end
        if pi_number > DU_MAX_RANGE then
            set pi_number to DU_MAX_RANGE
        end
        give back math.floor(pi_number)
    end

    to du_integer(value)
        set in_text to text.trim(du_text(value))
        if in_text is "" then
            give back nothing
        end
        set in_sign to 1
        if text.starts_with(in_text, "-") then
            set in_sign to -1
            set in_text to text.slice(in_text, 1, length(in_text) - 1)
        else if text.starts_with(in_text, "+") then
            set in_text to text.slice(in_text, 1, length(in_text) - 1)
        end
        set in_number to du_digit_value(in_text)
        if in_number is nothing then
            give back nothing
        end
        give back in_sign * in_number
    end

    to du_is_ident_start(character)
        if length(character) is not 1 then
            give back no
        end
        give back text.contains(DU_IDENT_START, character)
    end

    to du_is_ident_char(character)
        if length(character) is not 1 then
            give back no
        end
        give back text.contains(DU_IDENT_CHARS, character)
    end

    to du_is_operator(character)
        if length(character) is not 1 then
            give back no
        end
        give back text.contains(DU_OPERATORS, character)
    end

    to du_is_punctuation(character)
        if length(character) is not 1 then
            give back no
        end
        give back text.contains(DU_PUNCTUATION, character)
    end

    to du_repeat_space(count)
        set rs_out to ""
        set rs_index to 0
        while rs_index < count
            set rs_out to rs_out + " "
            set rs_index to rs_index + 1
        end
        give back rs_out
    end

    to du_char_display_width(value)
        set cd_code to du_utf8_codepoint(bytes.from_text(du_text(value)))
        if cd_code <= 0 then
            give back 0
        end
        if cd_code >= 768 and cd_code <= 879 then
            give back 0
        end
        if cd_code >= 6832 and cd_code <= 6911 then
            give back 0
        end
        if cd_code >= 7616 and cd_code <= 7679 then
            give back 0
        end
        if cd_code >= 8203 and cd_code <= 8207 then
            give back 0
        end
        if cd_code >= 8232 and cd_code <= 8238 then
            give back 0
        end
        if cd_code >= 8288 and cd_code <= 8297 then
            give back 0
        end
        if cd_code >= 8400 and cd_code <= 8447 then
            give back 0
        end
        if cd_code >= 65024 and cd_code <= 65039 then
            give back 0
        end
        if cd_code >= 65056 and cd_code <= 65071 then
            give back 0
        end
        if cd_code >= 917760 and cd_code <= 917999 then
            give back 0
        end
        if cd_code >= 4352 and cd_code <= 4447 then
            give back 2
        end
        if cd_code >= 8984 and cd_code <= 8987 then
            give back 2
        end
        if cd_code >= 9001 and cd_code <= 9002 then
            give back 2
        end
        if cd_code >= 11904 and cd_code <= 42175 then
            give back 2
        end
        if cd_code >= 44032 and cd_code <= 55203 then
            give back 2
        end
        if cd_code >= 63744 and cd_code <= 64255 then
            give back 2
        end
        if cd_code >= 65040 and cd_code <= 65049 then
            give back 2
        end
        if cd_code >= 65072 and cd_code <= 65103 then
            give back 2
        end
        if cd_code >= 65280 and cd_code <= 65376 then
            give back 2
        end
        if cd_code >= 65504 and cd_code <= 65510 then
            give back 2
        end
        if cd_code >= 126976 and cd_code <= 129791 then
            give back 2
        end
        if cd_code >= 131072 and cd_code <= 262141 then
            give back 2
        end
        give back 1
    end

    to du_display_width(value)
        set dw_text to du_text(value)
        set dw_bytes to bytes.from_text(dw_text)
        set dw_ascii to yes
        set dw_index to 0
        while dw_index < length(dw_bytes)
            set dw_byte to dw_bytes[dw_index]
            if dw_byte is 0 or dw_byte >= 128 then
                set dw_ascii to no
                break
            end
            set dw_index to dw_index + 1
        end
        if dw_ascii is yes then
            give back length(dw_bytes)
        end
        set dw_total to 0
        set dw_index to 0
        while dw_index < length(dw_text)
            set dw_total to dw_total + du_char_display_width(text.slice(dw_text, dw_index, 1))
            set dw_index to dw_index + 1
        end
        give back dw_total
    end

    to du_pad_left(value, width)
        set pl_text to du_text(value)
        set pl_used to du_display_width(pl_text)
        if pl_used >= width then
            give back pl_text
        end
        give back du_repeat_space(width - pl_used) + pl_text
    end

    to du_pad_right(value, width)
        set pr_text to du_text(value)
        set pr_used to du_display_width(pr_text)
        if pr_used >= width then
            give back pr_text
        end
        give back pr_text + du_repeat_space(width - pr_used)
    end

    to du_fit_text(value, width)
        set ft_text to du_text(value)
        if width < 1 then
            give back ""
        end
        set ft_bytes to bytes.from_text(ft_text)
        set ft_ascii to yes
        set ft_scan to 0
        while ft_scan < length(ft_bytes)
            set ft_byte to ft_bytes[ft_scan]
            if ft_byte is 0 or ft_byte >= 128 then
                set ft_ascii to no
                break
            end
            set ft_scan to ft_scan + 1
        end
        if ft_ascii is yes then
            if length(ft_bytes) <= width then
                give back ft_text
            end
            if width is 1 then
                give back "~"
            end
            give back text.slice(ft_text, 0, width - 1) + "~"
        end
        if du_display_width(ft_text) <= width then
            give back ft_text
        end
        if width is 1 then
            give back "~"
        end
        set ft_limit to width - 1
        set ft_parts to []
        set ft_used to 0
        set ft_index to 0
        while ft_index < length(ft_text)
            set ft_char to text.slice(ft_text, ft_index, 1)
            set ft_char_width to du_char_display_width(ft_char)
            if ft_used + ft_char_width > ft_limit then
                break
            end
            append("ft_parts", ft_char)
            set ft_used to ft_used + ft_char_width
            set ft_index to ft_index + 1
        end
        give back text.join(ft_parts, "") + "~"
    end

    to du_strip_ansi(value)
        set an_text to du_text(value)
        set an_parts to []
        set an_index to 0
        while an_index < length(an_text)
            set an_char to text.slice(an_text, an_index, 1)
            if an_char is not "\u001b" then
                append("an_parts", an_char)
                set an_index to an_index + 1
            else
                set an_index to an_index + 1
                if an_index < length(an_text) and text.slice(an_text, an_index, 1) is "[" then
                    set an_index to an_index + 1
                    while an_index < length(an_text)
                        set an_code to text.slice(an_text, an_index, 1)
                        set an_index to an_index + 1
                        if text.contains("0123456789;?", an_code) is no then
                            break
                        end
                    end
                else if an_index < length(an_text) then
                    set an_index to an_index + 1
                end
            end
        end
        give back text.join(an_parts, "")
    end

    to du_split_lines(content)
        set sp_clean to text.replace(du_text(content), "\r\n", "\n")
        set sp_clean to text.replace(sp_clean, "\r", "\n")
        set sp_parts to text.split(sp_clean, "\n")
        if length(sp_parts) > 0 then
            if sp_parts[length(sp_parts) - 1] is "" then
                set sp_parts to du_drop_last(sp_parts)
            end
        end
        give back sp_parts
    end

    to du_expand_tabs(value, tab_size)
        set et_text to du_text(value)
        set et_size to tab_size
        if et_size < 1 then
            set et_size to 1
        end
        if et_size > DU_MAX_TABS then
            set et_size to DU_MAX_TABS
        end
        if text.contains(et_text, "\t") is no then
            give back et_text
        end
        set et_parts to []
        set et_column to 0
        set et_index to 0
        while et_index < length(et_text)
            set et_char to text.slice(et_text, et_index, 1)
            if et_char is "\t" then
                set et_spaces to et_size - et_column % et_size
                append("et_parts", du_repeat_space(et_spaces))
                set et_column to et_column + et_spaces
            else
                append("et_parts", et_char)
                set et_column to et_column + du_char_display_width(et_char)
            end
            set et_index to et_index + 1
        end
        give back text.join(et_parts, "")
    end

    to du_read_env(name)
        set re_content to ""
        try
            set re_content to files.read("/proc/self/environ")
        catch error
            give back ""
        end
        for each re_entry in text.split(re_content, DU_NUL)
            set re_sep to text.index_of(re_entry, "=")
            if re_sep is not nothing then
                set re_key to text.slice(re_entry, 0, re_sep)
                if re_key is name then
                    give back text.slice(re_entry, re_sep + 1, length(re_entry) - re_sep - 1)
                end
            end
        end
        give back ""
    end

    to du_env()
        give back {term: du_read_env("TERM"), colorterm: du_read_env("COLORTERM"), colorfgbg: du_read_env("COLORFGBG"), bat_theme: du_read_env("BAT_THEME"), delta_theme: du_read_env("DELTA_THEME"), no_color: du_read_env("NO_COLOR"), force_color: du_read_env("FORCE_COLOR"), columns: du_read_env("COLUMNS"), home: du_read_env("HOME")}
    end

    to du_parse_octal(value)
        set po_text to text.trim(du_text(value))
        if po_text is "" then
            give back nothing
        end
        if length(po_text) > 30 then
            give back nothing
        end
        set po_number to 0
        set po_index to 0
        while po_index < length(po_text)
            set po_ch to text.slice(po_text, po_index, 1)
            if not text.contains("01234567", po_ch) then
                give back nothing
            end
            set po_number to po_number * 8 + to_number(po_ch)
            set po_index to po_index + 1
        end
        give back po_number
    end

    to du_fdinfo_is_tty(fdinfo)
        if not is_text(fdinfo) then
            give back no
        end
        for each fi_line in text.split(fdinfo, "\n")
            if text.starts_with(fi_line, "flags:") then
                set fi_raw to text.trim(text.slice(fi_line, 6, length(fi_line) - 6))
                set fi_number to du_parse_octal(fi_raw)
                if fi_number is nothing then
                    give back no
                end
                give back fi_number % 4 is 2
            end
        end
        give back no
    end

    to du_stdout_is_tty()
        try
            give back du_fdinfo_is_tty(files.read("/proc/self/fdinfo/1"))
        catch error
            give back no
        end
    end

    to du_resolve_tty(mode)
        set rt_mode to text.lowercase(text.trim(du_text(mode)))
        if rt_mode is "yes" or rt_mode is "true" or rt_mode is "1" then
            give back yes
        end
        if rt_mode is "no" or rt_mode is "false" or rt_mode is "0" then
            give back no
        end
        give back du_stdout_is_tty()
    end

    to du_color_profile(mode, env, tty)
        set cp_mode to text.lowercase(text.trim(du_text(mode)))
        if cp_mode is "never" then
            give back "none"
        end
        if cp_mode is "16" then
            give back "ansi16"
        end
        if cp_mode is "256" then
            give back "ansi256"
        end
        if cp_mode is "truecolor" or cp_mode is "24bit" then
            give back "truecolor"
        end
        if cp_mode is "auto" then
            if env.no_color is not "" and env.no_color is not "0" then
                give back "none"
            end
            if tty is no then
                if env.force_color is "" or env.force_color is "0" then
                    give back "none"
                end
            end
            set cp_auto_term to text.lowercase(du_text(env.term))
            if cp_auto_term is "dumb" then
                if env.force_color is "" or env.force_color is "0" then
                    give back "none"
                end
            end
        end
        set cp_colorterm to text.lowercase(du_text(env.colorterm))
        set cp_term to text.lowercase(du_text(env.term))
        if text.contains(cp_colorterm, "truecolor") or text.contains(cp_colorterm, "24bit") then
            give back "truecolor"
        end
        if text.contains(cp_term, "truecolor") or text.contains(cp_term, "24bit") then
            give back "truecolor"
        end
        if text.contains(cp_term, "256color") or text.contains(cp_colorterm, "256") then
            give back "ansi256"
        end
        give back "ansi16"
    end

    to du_paging_enabled(mode, tty)
        set pg_mode to text.lowercase(text.trim(du_text(mode)))
        if pg_mode is "never" then
            give back no
        end
        if pg_mode is "always" then
            give back yes
        end
        give back tty
    end

    to du_rgb(red, green, blue)
        give back {r: red, g: green, b: blue, bold: no, dim: no, italic: no, underline: no}
    end

    to du_style(red, green, blue, bold, dim, italic, underline)
        give back {r: red, g: green, b: blue, bold: bold, dim: dim, italic: italic, underline: underline}
    end

    to du_known_theme(name)
        give back name is "ansi-dark" or name is "ansi-light" or name is "monokai" or name is "dracula" or name is "solarized-dark" or name is "solarized-light" or name is "github" or name is "github-light"
    end

    to du_theme_names()
        give back ["ansi-dark", "ansi-light", "monokai", "dracula", "solarized-dark", "solarized-light", "github", "github-light"]
    end

    to du_detect_theme(env)
        set dt_env_theme to text.lowercase(text.trim(du_text(env.delta_theme)))
        if du_known_theme(dt_env_theme) is yes then
            give back dt_env_theme
        end
        set dt_bat_theme to text.lowercase(text.trim(du_text(env.bat_theme)))
        if du_known_theme(dt_bat_theme) is yes then
            give back dt_bat_theme
        end
        set dt_fgbg to du_text(env.colorfgbg)
        if dt_fgbg is not "" then
            set dt_parts to text.split(dt_fgbg, ";")
            if length(dt_parts) >= 2 then
                set dt_bg to text.trim(du_text(dt_parts[length(dt_parts) - 1]))
                set dt_bg_value to du_digit_value(dt_bg)
                if dt_bg_value is not nothing then
                    if dt_bg_value >= 7 then
                        give back "ansi-light"
                    end
                    give back "ansi-dark"
                end
            end
        end
        set dt_term to text.lowercase(du_text(env.term))
        if text.contains(dt_term, "light") or text.contains(dt_term, "day") then
            give back "ansi-light"
        end
        give back "ansi-dark"
    end

    to du_resolve_theme(name, env)
        set rt_name to text.lowercase(text.trim(du_text(name)))
        if rt_name is "" or rt_name is "auto" then
            give back du_detect_theme(env)
        end
        if du_known_theme(rt_name) is yes then
            give back rt_name
        end
        give back du_detect_theme(env)
    end

    to du_theme_palette(name)
        if name is "ansi-light" then
            give back {keyword: du_style(0, 92, 197, yes, no, no, no), string: du_style(0, 128, 0, no, no, no, no), comment: du_style(128, 128, 128, no, no, yes, no), number: du_style(9, 134, 88, no, no, no, no), type: du_style(38, 139, 210, no, no, no, no), function: du_style(121, 93, 163, no, no, no, no), operator: du_style(50, 50, 50, no, no, no, no), punctuation: du_style(80, 80, 80, no, no, no, no), variable: du_style(50, 50, 50, no, no, no, no), cnst: du_style(203, 75, 22, yes, no, no, no), tag: du_style(0, 92, 197, yes, no, no, no), attribute: du_style(121, 93, 163, no, no, no, no), heading: du_style(0, 92, 197, yes, no, no, no), link: du_style(38, 139, 210, no, no, no, yes), code: du_style(0, 128, 0, no, no, no, no), added: du_style(0, 128, 0, no, no, no, no), removed: du_style(200, 40, 40, no, no, no, no), modified: du_style(160, 100, 0, no, no, no, no), plain: du_style(50, 50, 50, no, no, no, no), accent: du_style(0, 92, 197, yes, no, no, no), muted: du_style(128, 128, 128, no, no, no, no)}
        end
        if name is "monokai" then
            give back {keyword: du_style(249, 38, 114, yes, no, no, no), string: du_style(230, 219, 116, no, no, no, no), comment: du_style(117, 113, 94, no, no, yes, no), number: du_style(174, 129, 255, no, no, no, no), type: du_style(102, 217, 239, no, no, no, no), function: du_style(166, 226, 46, no, no, no, no), operator: du_style(249, 38, 114, no, no, no, no), punctuation: du_style(248, 248, 242, no, no, no, no), variable: du_style(248, 248, 242, no, no, no, no), cnst: du_style(174, 129, 255, yes, no, no, no), tag: du_style(249, 38, 114, no, no, no, no), attribute: du_style(166, 226, 46, no, no, no, no), heading: du_style(230, 219, 116, yes, no, no, no), link: du_style(102, 217, 239, no, no, no, yes), code: du_style(230, 219, 116, no, no, no, no), added: du_style(166, 226, 46, no, no, no, no), removed: du_style(249, 38, 114, no, no, no, no), modified: du_style(253, 151, 31, no, no, no, no), plain: du_style(248, 248, 242, no, no, no, no), accent: du_style(249, 38, 114, yes, no, no, no), muted: du_style(117, 113, 94, no, no, no, no)}
        end
        if name is "dracula" then
            give back {keyword: du_style(255, 121, 198, yes, no, no, no), string: du_style(241, 250, 140, no, no, no, no), comment: du_style(98, 114, 164, no, no, yes, no), number: du_style(189, 147, 249, no, no, no, no), type: du_style(139, 233, 253, no, no, no, no), function: du_style(80, 250, 123, no, no, no, no), operator: du_style(255, 121, 198, no, no, no, no), punctuation: du_style(248, 248, 242, no, no, no, no), variable: du_style(248, 248, 242, no, no, no, no), cnst: du_style(189, 147, 249, yes, no, no, no), tag: du_style(255, 121, 198, no, no, no, no), attribute: du_style(80, 250, 123, no, no, no, no), heading: du_style(241, 250, 140, yes, no, no, no), link: du_style(139, 233, 253, no, no, no, yes), code: du_style(241, 250, 140, no, no, no, no), added: du_style(80, 250, 123, no, no, no, no), removed: du_style(255, 85, 85, no, no, no, no), modified: du_style(255, 184, 108, no, no, no, no), plain: du_style(248, 248, 242, no, no, no, no), accent: du_style(255, 121, 198, yes, no, no, no), muted: du_style(98, 114, 164, no, no, no, no)}
        end
        if name is "solarized-light" then
            give back {keyword: du_style(38, 139, 210, yes, no, no, no), string: du_style(133, 153, 0, no, no, no, no), comment: du_style(147, 161, 161, no, no, yes, no), number: du_style(211, 54, 130, no, no, no, no), type: du_style(181, 137, 0, no, no, no, no), function: du_style(38, 139, 210, no, no, no, no), operator: du_style(101, 123, 131, no, no, no, no), punctuation: du_style(88, 110, 117, no, no, no, no), variable: du_style(88, 110, 117, no, no, no, no), cnst: du_style(211, 54, 130, yes, no, no, no), tag: du_style(38, 139, 210, no, no, no, no), attribute: du_style(181, 137, 0, no, no, no, no), heading: du_style(38, 139, 210, yes, no, no, no), link: du_style(38, 139, 210, no, no, no, yes), code: du_style(133, 153, 0, no, no, no, no), added: du_style(133, 153, 0, no, no, no, no), removed: du_style(220, 50, 47, no, no, no, no), modified: du_style(181, 137, 0, no, no, no, no), plain: du_style(88, 110, 117, no, no, no, no), accent: du_style(38, 139, 210, yes, no, no, no), muted: du_style(147, 161, 161, no, no, no, no)}
        end
        if name is "solarized-dark" then
            give back {keyword: du_style(38, 139, 210, yes, no, no, no), string: du_style(133, 153, 0, no, no, no, no), comment: du_style(88, 110, 117, no, no, yes, no), number: du_style(211, 54, 130, no, no, no, no), type: du_style(181, 137, 0, no, no, no, no), function: du_style(38, 139, 210, no, no, no, no), operator: du_style(147, 161, 161, no, no, no, no), punctuation: du_style(147, 161, 161, no, no, no, no), variable: du_style(147, 161, 161, no, no, no, no), cnst: du_style(211, 54, 130, yes, no, no, no), tag: du_style(38, 139, 210, no, no, no, no), attribute: du_style(181, 137, 0, no, no, no, no), heading: du_style(38, 139, 210, yes, no, no, no), link: du_style(38, 139, 210, no, no, no, yes), code: du_style(133, 153, 0, no, no, no, no), added: du_style(133, 153, 0, no, no, no, no), removed: du_style(220, 50, 47, no, no, no, no), modified: du_style(181, 137, 0, no, no, no, no), plain: du_style(147, 161, 161, no, no, no, no), accent: du_style(38, 139, 210, yes, no, no, no), muted: du_style(88, 110, 117, no, no, no, no)}
        end
        if name is "github" or name is "github-light" then
            give back {keyword: du_style(207, 34, 46, yes, no, no, no), string: du_style(10, 48, 105, no, no, no, no), comment: du_style(106, 115, 125, no, no, yes, no), number: du_style(5, 80, 174, no, no, no, no), type: du_style(149, 56, 0, no, no, no, no), function: du_style(130, 80, 223, no, no, no, no), operator: du_style(207, 34, 46, no, no, no, no), punctuation: du_style(31, 35, 40, no, no, no, no), variable: du_style(31, 35, 40, no, no, no, no), cnst: du_style(5, 80, 174, yes, no, no, no), tag: du_style(17, 99, 41, no, no, no, no), attribute: du_style(130, 80, 223, no, no, no, no), heading: du_style(5, 80, 174, yes, no, no, no), link: du_style(5, 80, 174, no, no, no, yes), code: du_style(10, 48, 105, no, no, no, no), added: du_style(17, 99, 41, no, no, no, no), removed: du_style(207, 34, 46, no, no, no, no), modified: du_style(154, 103, 0, no, no, no, no), plain: du_style(31, 35, 40, no, no, no, no), accent: du_style(5, 80, 174, yes, no, no, no), muted: du_style(106, 115, 125, no, no, no, no)}
        end
        give back {keyword: du_style(86, 156, 214, yes, no, no, no), string: du_style(106, 153, 85, no, no, no, no), comment: du_style(128, 128, 128, no, no, yes, no), number: du_style(181, 206, 168, no, no, no, no), type: du_style(78, 201, 176, no, no, no, no), function: du_style(220, 220, 170, no, no, no, no), operator: du_style(212, 212, 212, no, no, no, no), punctuation: du_style(212, 212, 212, no, no, no, no), variable: du_style(156, 220, 254, no, no, no, no), cnst: du_style(100, 200, 255, yes, no, no, no), tag: du_style(86, 156, 214, no, no, no, no), attribute: du_style(156, 220, 254, no, no, no, no), heading: du_style(220, 220, 170, yes, no, no, no), link: du_style(86, 156, 214, no, no, no, yes), code: du_style(106, 153, 85, no, no, no, no), added: du_style(106, 153, 85, no, no, no, no), removed: du_style(244, 71, 71, no, no, no, no), modified: du_style(229, 192, 123, no, no, no, no), plain: du_style(212, 212, 212, no, no, no, no), accent: du_style(86, 156, 214, yes, no, no, no), muted: du_style(128, 128, 128, no, no, no, no)}
    end

    to du_theme_style(theme, token)
        if token is "keyword" then
            give back theme.keyword
        end
        if token is "string" then
            give back theme.string
        end
        if token is "comment" then
            give back theme.comment
        end
        if token is "number" then
            give back theme.number
        end
        if token is "type" then
            give back theme.type
        end
        if token is "function" then
            give back theme.function
        end
        if token is "operator" then
            give back theme.operator
        end
        if token is "punctuation" then
            give back theme.punctuation
        end
        if token is "variable" then
            give back theme.variable
        end
        if token is "constant" then
            give back theme.cnst
        end
        if token is "tag" then
            give back theme.tag
        end
        if token is "attribute" then
            give back theme.attribute
        end
        if token is "heading" then
            give back theme.heading
        end
        if token is "link" then
            give back theme.link
        end
        if token is "code" then
            give back theme.code
        end
        if token is "added" then
            give back theme.added
        end
        if token is "removed" then
            give back theme.removed
        end
        if token is "modified" then
            give back theme.modified
        end
        if token is "muted" then
            give back theme.muted
        end
        if token is "accent" then
            give back theme.accent
        end
        give back theme.plain
    end

    to du_rgb_cube(value)
        if value < 48 then
            give back 0
        end
        if value < 115 then
            give back 1
        end
        if value < 155 then
            give back 2
        end
        if value < 195 then
            give back 3
        end
        if value < 235 then
            give back 4
        end
        give back 5
    end

    to du_ansi256_index(style)
        set a2_r to du_rgb_cube(style.r)
        set a2_g to du_rgb_cube(style.g)
        set a2_b to du_rgb_cube(style.b)
        give back 16 + a2_r * 36 + a2_g * 6 + a2_b
    end

    to du_ansi16_palette()
        give back [{code: "30", r: 0, g: 0, b: 0}, {code: "31", r: 128, g: 0, b: 0}, {code: "32", r: 0, g: 128, b: 0}, {code: "33", r: 128, g: 128, b: 0}, {code: "34", r: 0, g: 0, b: 128}, {code: "35", r: 128, g: 0, b: 128}, {code: "36", r: 0, g: 128, b: 128}, {code: "37", r: 192, g: 192, b: 192}, {code: "90", r: 128, g: 128, b: 128}, {code: "91", r: 255, g: 0, b: 0}, {code: "92", r: 0, g: 255, b: 0}, {code: "93", r: 255, g: 255, b: 0}, {code: "94", r: 0, g: 0, b: 255}, {code: "95", r: 255, g: 0, b: 255}, {code: "96", r: 0, g: 255, b: 255}, {code: "97", r: 255, g: 255, b: 255}]
    end

    to du_ansi16_code(style)
        set a1_best to "37"
        set a1_distance to 1000000000
        for each a1_color in du_ansi16_palette()
            set a1_dr to style.r - a1_color.r
            set a1_dg to style.g - a1_color.g
            set a1_db to style.b - a1_color.b
            set a1_distance_now to a1_dr * a1_dr + a1_dg * a1_dg + a1_db * a1_db
            if a1_distance_now < a1_distance then
                set a1_distance to a1_distance_now
                set a1_best to a1_color.code
            end
        end
        give back a1_best
    end

    to du_ansi(style, profile)
        if profile is "none" then
            give back ""
        end
        set an_parts to []
        if profile is "truecolor" then
            append("an_parts", "38;2;" + to_text(style.r) + ";" + to_text(style.g) + ";" + to_text(style.b))
        else if profile is "ansi256" then
            append("an_parts", "38;5;" + to_text(du_ansi256_index(style)))
        else
            append("an_parts", du_ansi16_code(style))
        end
        if style.bold is yes then
            append("an_parts", "1")
        end
        if style.dim is yes then
            append("an_parts", "2")
        end
        if style.italic is yes then
            append("an_parts", "3")
        end
        if style.underline is yes then
            append("an_parts", "4")
        end
        give back "\u001b[" + text.join(an_parts, ";") + "m"
    end

    to du_lang(name, extensions, filenames, line_comments, blocks, keywords, types, constants)
        give back {name: name, extensions: extensions, filenames: filenames, line_comments: line_comments, blocks: blocks, keywords: keywords, types: types, constants: constants}
    end

    to du_block(open_text, close_text)
        give back {open: open_text, close: close_text}
    end

    to du_languages()
        give back [
            du_lang("Redblue", ["rb", "rbl"], [], ["//"], [du_block("/*", "*/")], ["module", "constant", "to", "set", "give", "back", "if", "then", "else", "end", "while", "for", "each", "in", "return", "try", "catch", "error", "of", "import", "export", "all", "say", "print", "test", "expect", "is", "not", "and", "or", "yes", "no", "nothing", "push", "pop", "length"], ["Error"], ["yes", "no", "nothing"]),
            du_lang("Python", ["py", "pyw", "pyi"], [], ["#"], [], ["and", "as", "assert", "async", "await", "break", "class", "continue", "def", "del", "elif", "else", "except", "finally", "for", "from", "global", "if", "import", "in", "is", "lambda", "nonlocal", "not", "or", "pass", "raise", "return", "try", "while", "with", "yield"], ["int", "str", "float", "bool", "list", "dict", "tuple", "set", "bytes", "object", "Exception", "ValueError", "TypeError", "NoneType"], ["True", "False", "None", "self", "cls"]),
            du_lang("JavaScript", ["js", "jsx", "mjs", "cjs"], [], ["//"], [du_block("/*", "*/")], ["async", "await", "break", "case", "catch", "class", "const", "continue", "debugger", "default", "delete", "do", "else", "export", "extends", "finally", "for", "from", "function", "if", "import", "in", "instanceof", "let", "new", "of", "return", "static", "super", "switch", "this", "throw", "try", "typeof", "var", "void", "while", "with", "yield"], ["Array", "Object", "String", "Number", "Boolean", "Promise", "Map", "Set", "Date", "RegExp", "Error"], ["true", "false", "null", "undefined", "NaN", "Infinity"]),
            du_lang("TypeScript", ["ts", "tsx", "mts", "cts"], [], ["//"], [du_block("/*", "*/")], ["abstract", "any", "as", "async", "await", "break", "case", "catch", "class", "const", "continue", "declare", "default", "delete", "do", "else", "enum", "export", "extends", "finally", "for", "from", "function", "if", "implements", "import", "in", "instanceof", "interface", "keyof", "let", "module", "namespace", "new", "of", "private", "protected", "public", "readonly", "return", "static", "super", "switch", "this", "throw", "try", "type", "typeof", "var", "void", "while", "yield"], ["Array", "Object", "String", "Number", "Boolean", "Promise", "Map", "Set", "Date", "RegExp", "Error", "Partial", "Record"], ["true", "false", "null", "undefined", "NaN", "Infinity"]),
            du_lang("Rust", ["rs"], [], ["//"], [du_block("/*", "*/")], ["as", "async", "await", "break", "const", "continue", "crate", "dyn", "else", "enum", "extern", "fn", "for", "if", "impl", "in", "let", "loop", "match", "mod", "move", "mut", "pub", "ref", "return", "self", "Self", "static", "struct", "super", "trait", "type", "unsafe", "use", "where", "while"], ["i8", "i16", "i32", "i64", "i128", "u8", "u16", "u32", "u64", "u128", "isize", "usize", "f32", "f64", "bool", "char", "str", "String", "Vec", "Option", "Result", "Box", "Rc", "Arc"], ["true", "false", "None", "Some", "Ok", "Err"]),
            du_lang("Go", ["go"], [], ["//"], [du_block("/*", "*/")], ["break", "case", "chan", "const", "continue", "default", "defer", "else", "fallthrough", "for", "func", "go", "goto", "if", "import", "interface", "map", "package", "range", "return", "select", "struct", "switch", "type", "var"], ["bool", "byte", "complex64", "complex128", "error", "float32", "float64", "int", "int8", "int16", "int32", "int64", "rune", "string", "uint", "uint8", "uint16", "uint32", "uint64", "uintptr"], ["true", "false", "nil", "iota"]),
            du_lang("C", ["c", "h"], [], ["//"], [du_block("/*", "*/")], ["auto", "break", "case", "const", "continue", "default", "do", "else", "enum", "extern", "for", "goto", "if", "inline", "register", "restrict", "return", "sizeof", "static", "struct", "switch", "typedef", "union", "volatile", "while"], ["char", "double", "float", "int", "long", "short", "signed", "unsigned", "void", "size_t", "ssize_t", "FILE"], ["NULL", "true", "false"]),
            du_lang("C++", ["cc", "cpp", "cxx", "c++", "hh", "hpp", "hxx", "h++"], [], ["//"], [du_block("/*", "*/")], ["alignas", "alignof", "auto", "break", "case", "catch", "class", "const", "constexpr", "continue", "decltype", "default", "delete", "do", "else", "enum", "explicit", "export", "extern", "for", "friend", "goto", "if", "inline", "mutable", "namespace", "new", "noexcept", "operator", "private", "protected", "public", "return", "sizeof", "static", "struct", "switch", "template", "throw", "try", "typedef", "typename", "union", "using", "virtual", "volatile", "while"], ["bool", "char", "double", "float", "int", "long", "short", "signed", "unsigned", "void", "string", "vector", "map", "set", "unique_ptr", "shared_ptr", "size_t"], ["nullptr", "true", "false", "NULL"]),
            du_lang("Java", ["java"], [], ["//"], [du_block("/*", "*/")], ["abstract", "assert", "break", "case", "catch", "class", "const", "continue", "default", "do", "else", "enum", "extends", "final", "finally", "for", "goto", "if", "implements", "import", "instanceof", "interface", "native", "new", "package", "private", "protected", "public", "return", "static", "strictfp", "super", "switch", "synchronized", "this", "throw", "throws", "transient", "try", "volatile", "while"], ["boolean", "byte", "char", "double", "float", "int", "long", "short", "void", "String", "Object", "List", "Map", "Set"], ["true", "false", "null"]),
            du_lang("Shell", ["sh", "bash", "zsh", "ksh", "fish"], [".bashrc", ".zshrc", ".profile"], ["#"], [], ["case", "do", "done", "elif", "else", "esac", "fi", "for", "function", "if", "in", "select", "then", "until", "while", "local", "readonly", "export", "return", "exit", "source", "alias", "set", "unset", "shift", "trap", "eval", "exec"], [], ["true", "false"]),
            du_lang("JSON", ["json", "jsonl", "geojson"], [], [], [], [], [], ["true", "false", "null"]),
            du_lang("YAML", ["yml", "yaml"], [], ["#"], [], ["true", "false", "null", "yes", "no", "on", "off"], [], ["true", "false", "null"]),
            du_lang("TOML", ["toml"], [], ["#"], [], ["true", "false"], [], ["true", "false"]),
            du_lang("HTML", ["html", "htm", "xhtml"], [], [], [du_block("<!--", "-->")], [], [], []),
            du_lang("XML", ["xml", "svg", "xsl", "xslt", "plist"], [], [], [du_block("<!--", "-->")], [], [], []),
            du_lang("CSS", ["css"], [], [], [du_block("/*", "*/")], ["important", "media", "supports", "keyframes", "from", "to"], [], []),
            du_lang("SCSS", ["scss", "sass", "less"], [], ["//"], [du_block("/*", "*/")], ["import", "mixin", "include", "extend", "function", "return", "if", "else", "each", "for", "while"], [], []),
            du_lang("Markdown", ["md", "markdown", "mdx"], [], [], [du_block("<!--", "-->")], [], [], []),
            du_lang("SQL", ["sql"], [], ["--"], [du_block("/*", "*/")], ["select", "from", "where", "insert", "into", "values", "update", "set", "delete", "create", "table", "drop", "alter", "join", "left", "right", "inner", "outer", "on", "group", "by", "order", "having", "limit", "offset", "union", "all", "distinct", "as", "and", "or", "not", "null", "is", "in", "like", "between", "case", "when", "then", "else", "end"], ["int", "integer", "text", "varchar", "char", "boolean", "date", "timestamp", "numeric", "real"], ["true", "false", "null"]),
            du_lang("Ruby", ["rake", "gemspec"], ["Gemfile", "Rakefile", "Guardfile", "Capfile"], ["#"], [du_block("=begin", "=end")], ["alias", "and", "begin", "break", "case", "class", "def", "defined", "do", "else", "elsif", "end", "ensure", "false", "for", "if", "in", "module", "next", "nil", "not", "or", "redo", "rescue", "retry", "return", "self", "super", "then", "true", "undef", "unless", "until", "when", "while", "yield"], ["Array", "Hash", "String", "Integer", "Float", "Symbol", "Proc", "Object"], ["true", "false", "nil", "self"]),
            du_lang("Lua", ["lua"], [], ["--"], [du_block("--[[", "]]")], ["and", "break", "do", "else", "elseif", "end", "false", "for", "function", "goto", "if", "in", "local", "nil", "not", "or", "repeat", "return", "then", "true", "until", "while"], [], ["true", "false", "nil"]),
            du_lang("Dockerfile", [], ["Dockerfile", "Containerfile"], ["#"], [], ["FROM", "RUN", "CMD", "LABEL", "EXPOSE", "ENV", "ADD", "COPY", "ENTRYPOINT", "VOLUME", "USER", "WORKDIR", "ARG", "ONBUILD", "STOPSIGNAL", "HEALTHCHECK", "SHELL"], [], []),
            du_lang("Makefile", ["mk", "mak"], ["Makefile", "makefile", "GNUmakefile"], ["#"], [], ["include", "define", "endef", "ifdef", "ifndef", "ifeq", "ifneq", "else", "endif", "export", "unexport", "override", "vpath"], [], []),
            du_lang("Plain Text", ["txt", "log", "text"], [], [], [], [], [], [])
        ]
    end

    to du_language_aliases()
        give back [{alias: "shellscript", name: "Shell"}, {alias: "sh", name: "Shell"}, {alias: "js", name: "JavaScript"}, {alias: "ts", name: "TypeScript"}, {alias: "cplusplus", name: "C++"}, {alias: "cpp", name: "C++"}, {alias: "golang", name: "Go"}, {alias: "rb", name: "Redblue"}, {alias: "py", name: "Python"}, {alias: "yml", name: "YAML"}, {alias: "md", name: "Markdown"}, {alias: "docker", name: "Dockerfile"}, {alias: "make", name: "Makefile"}, {alias: "text", name: "Plain Text"}]
    end

    to du_language_by_name(name)
        set bn_wanted to text.lowercase(text.trim(du_text(name)))
        for each bn_language in du_languages()
            if text.lowercase(bn_language.name) is bn_wanted then
                give back bn_language
            end
        end
        for each bn_alias in du_language_aliases()
            if bn_alias.alias is bn_wanted then
                for each bn_language in du_languages()
                    if bn_language.name is bn_alias.name then
                        give back bn_language
                    end
                end
            end
        end
        give back nothing
    end

    to du_language_for_filename(filename)
        set lf_name to text.lowercase(du_text(path.filename(du_text(filename))))
        for each lf_language in du_languages()
            for each lf_candidate in lf_language.filenames
                if text.lowercase(lf_candidate) is lf_name then
                    give back lf_language
                end
            end
        end
        give back nothing
    end

    to du_language_for_extension(extension)
        set le_ext to text.lowercase(text.trim(du_text(extension)))
        if text.starts_with(le_ext, ".") then
            set le_ext to text.slice(le_ext, 1, length(le_ext) - 1)
        end
        if le_ext is "" then
            give back nothing
        end
        for each le_language in du_languages()
            for each le_candidate in le_language.extensions
                if text.lowercase(le_candidate) is le_ext then
                    give back le_language
                end
            end
        end
        give back nothing
    end

    to du_shebang_command(first_line)
        set sc_line to text.replace(du_text(first_line), "\t", " ")
        if length(sc_line) > 2 then
            set sc_line to text.slice(sc_line, 2, length(sc_line) - 2)
        else
            set sc_line to ""
        end
        set sc_words to []
        for each sc_part in text.split(sc_line, " ")
            if text.trim(sc_part) is not "" then
                append("sc_words", sc_part)
            end
        end
        if length(sc_words) is 0 then
            give back ""
        end
        set sc_index to 0
        set sc_command to path.filename(du_text(sc_words[0]))
        if text.lowercase(sc_command) is "env" or text.lowercase(sc_command) is "busybox" then
            set sc_index to 1
            set sc_command to ""
            while sc_index < length(sc_words)
                set sc_word to du_text(sc_words[sc_index])
                if text.starts_with(sc_word, "-") or text.contains(sc_word, "=") then
                    set sc_index to sc_index + 1
                else
                    set sc_command to path.filename(sc_word)
                    break
                end
            end
        end
        give back text.lowercase(sc_command)
    end

    to du_shebang_match(command, base)
        if command is base then
            give back yes
        end
        if text.starts_with(command, base) then
            set sm_next to text.slice(command, length(base), 1)
            if du_is_digit(sm_next) or sm_next is "." then
                give back yes
            end
        end
        give back no
    end

    to du_shebang_is_any(command, bases)
        for each sba_base in bases
            if du_shebang_match(command, sba_base) then
                give back yes
            end
        end
        give back no
    end

    to du_language_from_shebang(first_line)
        set sb_line to text.lowercase(du_text(first_line))
        if not text.starts_with(sb_line, "#!") then
            give back nothing
        end
        set sb_command to du_shebang_command(sb_line)
        if sb_command is "" then
            give back nothing
        end
        if du_shebang_match(sb_command, "python") then
            give back du_language_by_name("Python")
        end
        if sb_command is "ts-node" or sb_command is "tsx" then
            give back du_language_by_name("TypeScript")
        end
        if du_shebang_is_any(sb_command, ["bash", "zsh", "ksh", "fish", "dash", "ash", "csh", "tcsh", "sh", "pwsh", "powershell"]) then
            give back du_language_by_name("Shell")
        end
        if du_shebang_match(sb_command, "ruby") then
            give back du_language_by_name("Ruby")
        end
        if du_shebang_match(sb_command, "node") or sb_command is "nodejs" or du_shebang_match(sb_command, "deno") or du_shebang_match(sb_command, "bun") then
            give back du_language_by_name("JavaScript")
        end
        if du_shebang_match(sb_command, "lua") then
            give back du_language_by_name("Lua")
        end
        if text.ends_with(sb_command, "awk") then
            give back du_language_by_name("Shell")
        end
        give back nothing
    end

    to du_language_for_path(filename, first_line)
        set lp_named to du_language_for_filename(filename)
        if lp_named is not nothing then
            give back lp_named
        end
        set lp_ext to path.extension(du_text(filename))
        set lp_by_ext to du_language_for_extension(lp_ext)
        set lp_shebang to du_language_from_shebang(first_line)
        if lp_shebang is not nothing then
            if lp_by_ext is nothing then
                give back lp_shebang
            end
            if text.lowercase(lp_by_ext.name) is "plain text" then
                give back lp_shebang
            end
        end
        if lp_by_ext is not nothing then
            give back lp_by_ext
        end
        if lp_shebang is not nothing then
            give back lp_shebang
        end
        give back du_language_by_name("Plain Text")
    end

    to du_bytes_next_nonspace(data, index)
        set bnn_at to index
        while bnn_at < length(data)
            set bnn_ch to du_bytes_char(data, bnn_at)
            if bnn_ch is not " " and bnn_ch is not "\t" then
                give back bnn_ch
            end
            set bnn_at to bnn_at + du_utf8_byte_len(data, bnn_at)
        end
        give back ""
    end

    to du_scan_string_bytes(data, index, quote)
        set bss_start to index
        set bss_at to index + 1
        set bss_escaped to no
        while bss_at < length(data)
            set bss_ch to du_bytes_char(data, bss_at)
            if bss_escaped is yes then
                set bss_escaped to no
            else if bss_ch is "\\" then
                set bss_escaped to yes
            else if bss_ch is quote then
                set bss_at to bss_at + du_utf8_byte_len(data, bss_at)
                give back {text: du_bytes_text(data, bss_start, bss_at), index: bss_at}
            end
            set bss_at to bss_at + du_utf8_byte_len(data, bss_at)
        end
        give back {text: du_bytes_text(data, bss_start, length(data)), index: length(data)}
    end

    to du_classify_word(word, language, next_char)
        if du_contains_ci(language.keywords, word) then
            give back "keyword"
        end
        if du_contains_ci(language.constants, word) then
            give back "constant"
        end
        if du_contains_ci(language.types, word) then
            give back "type"
        end
        if next_char is "(" then
            give back "function"
        end
        if length(word) > 0 then
            set cw_first to text.slice(word, 0, 1)
            if cw_first is text.uppercase(cw_first) and cw_first is not text.lowercase(cw_first) then
                give back "type"
            end
        end
        give back "variable"
    end

    to du_key_language(language)
        give back language.name is "YAML" or language.name is "TOML" or language.name is "INI" or language.name is "CSS" or language.name is "SCSS" or language.name is "JSON"
    end

    to du_highlight_generic(line, language, state)
        set hg_data to bytes.from_text(line)
        set hg_state to {block: state.block, quote: state.quote}
        set hg_tokens to []
        set hg_line_prefixes to []
        for each hg_lp in language.line_comments
            append("hg_line_prefixes", bytes.from_text(hg_lp))
        end
        set hg_block_entries to []
        for each hg_bp in language.blocks
            append("hg_block_entries", {block: hg_bp, open: bytes.from_text(hg_bp.open), close: bytes.from_text(hg_bp.close)})
        end
        set hg_triple_double to bytes.from_text("\"\"\"")
        set hg_triple_single to bytes.from_text("'''")
        set hg_at to 0
        set hg_size to length(hg_data)
        while hg_at < hg_size
            if hg_state.quote is not nothing then
                set hg_close to hg_state.quote
                set hg_pos to du_bytes_find_after(hg_data, hg_at, hg_close)
                if hg_pos is nothing then
                    append("hg_tokens", {text: du_bytes_text(hg_data, hg_at, hg_size), style: "string"})
                    set hg_at to hg_size
                else
                    set hg_end to hg_pos + du_byte_size(hg_close)
                    append("hg_tokens", {text: du_bytes_text(hg_data, hg_at, hg_end), style: "string"})
                    set hg_at to hg_end
                    set hg_state.quote to nothing
                end
            else if hg_state.block is not nothing then
                set hg_close to hg_state.block.close
                set hg_pos to du_bytes_find_after(hg_data, hg_at, hg_close)
                if hg_pos is nothing then
                    append("hg_tokens", {text: du_bytes_text(hg_data, hg_at, hg_size), style: "comment"})
                    set hg_at to hg_size
                else
                    set hg_end to hg_pos + du_byte_size(hg_close)
                    append("hg_tokens", {text: du_bytes_text(hg_data, hg_at, hg_end), style: "comment"})
                    set hg_at to hg_end
                    set hg_state.block to nothing
                end
            else
                set hg_ch to du_bytes_char(hg_data, hg_at)
                set hg_line_hit to no
                for each hg_lp in hg_line_prefixes
                    if du_bytes_starts_pre(hg_data, hg_at, hg_lp) then
                        set hg_line_hit to yes
                        break
                    end
                end
                if hg_line_hit is yes then
                    append("hg_tokens", {text: du_bytes_text(hg_data, hg_at, hg_size), style: "comment"})
                    set hg_at to hg_size
                else
                    set hg_block_entry to nothing
                    for each hg_bp in hg_block_entries
                        if du_bytes_starts_pre(hg_data, hg_at, hg_bp.open) then
                            set hg_block_entry to hg_bp
                            break
                        end
                    end
                    if hg_block_entry is not nothing then
                        set hg_block to hg_block_entry.block
                        set hg_pos to du_bytes_find_pre(hg_data, hg_at + length(hg_block_entry.open), hg_block_entry.close)
                        if hg_pos is nothing then
                            append("hg_tokens", {text: du_bytes_text(hg_data, hg_at, hg_size), style: "comment"})
                            set hg_state.block to hg_block
                            set hg_at to hg_size
                        else
                            set hg_end to hg_pos + length(hg_block_entry.close)
                            append("hg_tokens", {text: du_bytes_text(hg_data, hg_at, hg_end), style: "comment"})
                            set hg_at to hg_end
                        end
                    else if (hg_ch is "\"" or hg_ch is "'") and (du_bytes_starts_pre(hg_data, hg_at, hg_triple_double) or du_bytes_starts_pre(hg_data, hg_at, hg_triple_single)) then
                        set hg_delim_bytes to hg_triple_single
                        if hg_ch is "\"" then
                            set hg_delim_bytes to hg_triple_double
                        end
                        set hg_delim to du_bytes_text(hg_data, hg_at, hg_at + 3)
                        set hg_pos to du_bytes_find_pre(hg_data, hg_at + 3, hg_delim_bytes)
                        if hg_pos is nothing then
                            append("hg_tokens", {text: du_bytes_text(hg_data, hg_at, hg_size), style: "string"})
                            set hg_state.quote to hg_delim
                            set hg_at to hg_size
                        else
                            set hg_end to hg_pos + 3
                            append("hg_tokens", {text: du_bytes_text(hg_data, hg_at, hg_end), style: "string"})
                            set hg_at to hg_end
                        end
                    else if hg_ch is "\"" or hg_ch is "'" or hg_ch is "`" then
                        set hg_string to du_scan_string_bytes(hg_data, hg_at, hg_ch)
                        set hg_style to "string"
                        if language.name is "JSON" then
                            set hg_after to du_bytes_next_nonspace(hg_data, hg_string.index)
                            if hg_after is ":" then
                                set hg_style to "attribute"
                            end
                        end
                        append("hg_tokens", {text: hg_string.text, style: hg_style})
                        set hg_at to hg_string.index
                    else if du_is_digit(hg_ch) then
                        set hg_j to hg_at + 1
                        while hg_j < hg_size
                            set hg_dch to du_bytes_char(hg_data, hg_j)
                            if du_is_ident_char(hg_dch) or hg_dch is "." or hg_dch is "+" or hg_dch is "-" then
                                set hg_j to hg_j + 1
                            else
                                break
                            end
                        end
                        append("hg_tokens", {text: du_bytes_text(hg_data, hg_at, hg_j), style: "number"})
                        set hg_at to hg_j
                    else if du_is_ident_start(hg_ch) then
                        set hg_j to hg_at + 1
                        while hg_j < hg_size
                            if du_is_ident_char(du_bytes_char(hg_data, hg_j)) then
                                set hg_j to hg_j + 1
                            else
                                break
                            end
                        end
                        set hg_word to du_bytes_text(hg_data, hg_at, hg_j)
                        set hg_next to du_bytes_next_nonspace(hg_data, hg_j)
                        set hg_style to du_classify_word(hg_word, language, hg_next)
                        if du_key_language(language) is yes then
                            if hg_next is ":" or hg_next is "=" then
                                set hg_style to "attribute"
                            end
                        end
                        append("hg_tokens", {text: hg_word, style: hg_style})
                        set hg_at to hg_j
                    else if du_is_operator(hg_ch) then
                        append("hg_tokens", {text: hg_ch, style: "operator"})
                        set hg_at to hg_at + 1
                    else if du_is_punctuation(hg_ch) then
                        append("hg_tokens", {text: hg_ch, style: "punctuation"})
                        set hg_at to hg_at + 1
                    else if hg_ch is " " or hg_ch is "\t" then
                        set hg_j to hg_at + 1
                        while hg_j < hg_size
                            set hg_ws to du_bytes_char(hg_data, hg_j)
                            if hg_ws is " " or hg_ws is "\t" then
                                set hg_j to hg_j + 1
                            else
                                break
                            end
                        end
                        append("hg_tokens", {text: du_bytes_text(hg_data, hg_at, hg_j), style: "plain"})
                        set hg_at to hg_j
                    else
                        append("hg_tokens", {text: hg_ch, style: "plain"})
                        set hg_at to hg_at + du_utf8_byte_len(hg_data, hg_at)
                    end
                end
            end
        end
        give back {tokens: hg_tokens, state: hg_state}
    end

    to du_markdown_heading(trimmed)
        if not text.starts_with(trimmed, "#") then
            give back no
        end
        set mh_at to 0
        set mh_scanning to yes
        while mh_scanning is yes
            if mh_at >= length(trimmed) then
                set mh_scanning to no
            else if text.slice(trimmed, mh_at, 1) is not "#" then
                set mh_scanning to no
            else
                set mh_at to mh_at + 1
            end
        end
        if mh_at > 6 then
            give back no
        end
        if mh_at is length(trimmed) then
            give back yes
        end
        give back text.slice(trimmed, mh_at, 1) is " "
    end

    to du_highlight_markdown(line, state)
        set hm_tokens to []
        set hm_trimmed to text.trim(line)
        if du_markdown_heading(hm_trimmed) is yes then
            append("hm_tokens", {text: line, style: "heading"})
            give back {tokens: hm_tokens, state: state}
        end
        if text.starts_with(hm_trimmed, "```") or text.starts_with(hm_trimmed, "~~~") then
            append("hm_tokens", {text: line, style: "keyword"})
            give back {tokens: hm_tokens, state: state}
        end
        if text.starts_with(hm_trimmed, ">") then
            append("hm_tokens", {text: line, style: "muted"})
            give back {tokens: hm_tokens, state: state}
        end
        set hm_data to bytes.from_text(line)
        set hm_size to length(hm_data)
        set hm_tick to bytes.from_text("`")
        set hm_link_mid to bytes.from_text("](")
        set hm_link_end to bytes.from_text(")")
        set hm_at to 0
        set hm_no_link to no
        while hm_at < hm_size
            set hm_ch to du_bytes_char(hm_data, hm_at)
            if hm_ch is "`" then
                set hm_pos to du_bytes_find_pre(hm_data, hm_at + 1, hm_tick)
                if hm_pos is nothing then
                    append("hm_tokens", {text: du_bytes_text(hm_data, hm_at, hm_size), style: "code"})
                    set hm_at to hm_size
                else
                    set hm_end to hm_pos + 1
                    append("hm_tokens", {text: du_bytes_text(hm_data, hm_at, hm_end), style: "code"})
                    set hm_at to hm_end
                end
            else if hm_ch is "[" then
                if hm_no_link is yes then
                    append("hm_tokens", {text: hm_ch, style: "plain"})
                    set hm_at to hm_at + 1
                else
                    set hm_close to du_bytes_find_pre(hm_data, hm_at, hm_link_mid)
                    if hm_close is not nothing then
                        set hm_end_pos to du_bytes_find_pre(hm_data, hm_close + 2, hm_link_end)
                        if hm_end_pos is not nothing then
                            set hm_end to hm_end_pos + 1
                            append("hm_tokens", {text: du_bytes_text(hm_data, hm_at, hm_end), style: "link"})
                            set hm_at to hm_end
                        else
                            set hm_no_link to yes
                            append("hm_tokens", {text: hm_ch, style: "plain"})
                            set hm_at to hm_at + 1
                        end
                    else
                        set hm_no_link to yes
                        append("hm_tokens", {text: hm_ch, style: "plain"})
                        set hm_at to hm_at + 1
                    end
                end
            else
                set hm_j to hm_at
                while hm_j < hm_size
                    set hm_scan to du_bytes_char(hm_data, hm_j)
                    if hm_scan is "`" or hm_scan is "[" then
                        break
                    end
                    set hm_j to hm_j + du_utf8_byte_len(hm_data, hm_j)
                end
                if hm_j is hm_at then
                    set hm_j to hm_at + du_utf8_byte_len(hm_data, hm_at)
                end
                append("hm_tokens", {text: du_bytes_text(hm_data, hm_at, hm_j), style: "plain"})
                set hm_at to hm_j
            end
        end
        give back {tokens: hm_tokens, state: state}
    end

    to du_highlight_tag_bytes(data, index)
        set ht_tokens to []
        set ht_at to index
        append("ht_tokens", {text: "<", style: "punctuation"})
        set ht_at to ht_at + 1
        if ht_at < length(data) then
            set ht_mark to du_bytes_char(data, ht_at)
            if ht_mark is "/" or ht_mark is "!" or ht_mark is "?" then
                append("ht_tokens", {text: ht_mark, style: "punctuation"})
                set ht_at to ht_at + 1
            end
        end
        set ht_seen_name to no
        while ht_at < length(data)
            set ht_ch to du_bytes_char(data, ht_at)
            if ht_ch is ">" then
                append("ht_tokens", {text: ">", style: "punctuation"})
                set ht_at to ht_at + 1
                give back {tokens: ht_tokens, index: ht_at}
            else if ht_ch is "\"" or ht_ch is "'" then
                set ht_string to du_scan_string_bytes(data, ht_at, ht_ch)
                append("ht_tokens", {text: ht_string.text, style: "string"})
                set ht_at to ht_string.index
            else if du_is_ident_start(ht_ch) then
                set ht_j to ht_at + 1
                set ht_scanning to yes
                while ht_scanning is yes
                    if ht_j >= length(data) then
                        set ht_scanning to no
                    else if not du_is_ident_char(du_bytes_char(data, ht_j)) then
                        set ht_scanning to no
                    else
                        set ht_j to ht_j + 1
                    end
                end
                set ht_word to du_bytes_text(data, ht_at, ht_j)
                if ht_seen_name is no then
                    append("ht_tokens", {text: ht_word, style: "tag"})
                    set ht_seen_name to yes
                else
                    append("ht_tokens", {text: ht_word, style: "attribute"})
                end
                set ht_at to ht_j
            else if ht_ch is "=" then
                append("ht_tokens", {text: "=", style: "operator"})
                set ht_at to ht_at + 1
            else if ht_ch is " " or ht_ch is "\t" then
                set ht_j to ht_at + 1
                while ht_j < length(data)
                    set ht_ws to du_bytes_char(data, ht_j)
                    if ht_ws is " " or ht_ws is "\t" then
                        set ht_j to ht_j + 1
                    else
                        break
                    end
                end
                append("ht_tokens", {text: du_bytes_text(data, ht_at, ht_j), style: "plain"})
                set ht_at to ht_j
            else
                append("ht_tokens", {text: ht_ch, style: "punctuation"})
                set ht_at to ht_at + du_utf8_byte_len(data, ht_at)
            end
        end
        give back {tokens: ht_tokens, index: ht_at}
    end

    to du_highlight_tag_line(line, language, state)
        set hl_data to bytes.from_text(line)
        set hl_size to length(hl_data)
        set hl_comment_open to bytes.from_text("<!--")
        set hl_comment_close to bytes.from_text("-->")
        set hl_semicolon to bytes.from_text(";")
        set hl_state to {block: state.block, quote: state.quote}
        set hl_tokens to []
        set hl_at to 0
        set hl_no_entity to no
        while hl_at < hl_size
            if hl_state.block is not nothing then
                set hl_close to hl_state.block.close
                set hl_pos to du_bytes_find_after(hl_data, hl_at, hl_close)
                if hl_pos is nothing then
                    append("hl_tokens", {text: du_bytes_text(hl_data, hl_at, hl_size), style: "comment"})
                    set hl_at to hl_size
                else
                    set hl_end to hl_pos + du_byte_size(hl_close)
                    append("hl_tokens", {text: du_bytes_text(hl_data, hl_at, hl_end), style: "comment"})
                    set hl_at to hl_end
                    set hl_state.block to nothing
                end
            else if du_bytes_starts_pre(hl_data, hl_at, hl_comment_open) then
                set hl_pos to du_bytes_find_pre(hl_data, hl_at + 4, hl_comment_close)
                if hl_pos is nothing then
                    append("hl_tokens", {text: du_bytes_text(hl_data, hl_at, hl_size), style: "comment"})
                    set hl_state.block to du_block("<!--", "-->")
                    set hl_at to hl_size
                else
                    set hl_end to hl_pos + 3
                    append("hl_tokens", {text: du_bytes_text(hl_data, hl_at, hl_end), style: "comment"})
                    set hl_at to hl_end
                end
            else if du_bytes_char(hl_data, hl_at) is "<" then
                set hl_tag to du_highlight_tag_bytes(hl_data, hl_at)
                for each hl_token in hl_tag.tokens
                    append("hl_tokens", hl_token)
                end
                set hl_at to hl_tag.index
            else if du_bytes_char(hl_data, hl_at) is "&" then
                if hl_no_entity is yes then
                    append("hl_tokens", {text: "&", style: "constant"})
                    set hl_at to hl_at + 1
                else
                    set hl_pos to du_bytes_find_pre(hl_data, hl_at, hl_semicolon)
                    if hl_pos is nothing then
                        set hl_no_entity to yes
                        append("hl_tokens", {text: "&", style: "constant"})
                        set hl_at to hl_at + 1
                    else
                        set hl_end to hl_pos + 1
                        append("hl_tokens", {text: du_bytes_text(hl_data, hl_at, hl_end), style: "constant"})
                        set hl_at to hl_end
                    end
                end
            else
                set hl_j to hl_at
                while hl_j < hl_size
                    set hl_ch to du_bytes_char(hl_data, hl_j)
                    if hl_ch is "<" or hl_ch is "&" then
                        break
                    end
                    set hl_j to hl_j + du_utf8_byte_len(hl_data, hl_j)
                end
                if hl_j is hl_at then
                    set hl_j to hl_at + du_utf8_byte_len(hl_data, hl_at)
                end
                append("hl_tokens", {text: du_bytes_text(hl_data, hl_at, hl_j), style: "plain"})
                set hl_at to hl_j
            end
        end
        give back {tokens: hl_tokens, state: hl_state}
    end

    to du_initial_highlight_state()
        give back {block: nothing, quote: nothing}
    end

    to du_highlight_line(line, language, state)
        if language is nothing then
            give back {tokens: [{text: line, style: "plain"}], state: state}
        end
        if language.name is "Plain Text" then
            give back {tokens: [{text: line, style: "plain"}], state: state}
        end
        if language.name is "Markdown" then
            give back du_highlight_markdown(line, state)
        end
        if language.name is "HTML" or language.name is "XML" then
            give back du_highlight_tag_line(line, language, state)
        end
        give back du_highlight_generic(line, language, state)
    end

    to du_binary_check(content)
        set bc_text to du_text(content)
        set bc_bytes to bytes.from_text(bc_text)
        set bc_size to length(bc_bytes)
        set bc_control to 0
        set bc_index to 0
        while bc_index < bc_size
            set bc_byte to bc_bytes[bc_index]
            if bc_byte < 32 and bc_byte is not 9 and bc_byte is not 10 and bc_byte is not 13 then
                set bc_control to bc_control + 1
            else if bc_byte is 127 then
                set bc_control to bc_control + 1
            end
            set bc_index to bc_index + 1
        end
        if text.contains(bc_text, DU_NUL) then
            give back {binary: yes, size: bc_size, controls: bc_control, reason: "NUL byte"}
        end
        if bc_size > 0 and bc_control * 20 > bc_size then
            give back {binary: yes, size: bc_size, controls: bc_control, reason: "control characters"}
        end
        give back {binary: no, size: bc_size, controls: bc_control, reason: ""}
    end

    export all
end
