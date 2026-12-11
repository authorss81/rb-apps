// app-bat core: a cat-compatible file pager with extension/shebang language
// detection, a small deterministic syntax highlighter, line ranges, a git
// change gutter computed in-process, binary safeguards, and ANSI themes with
// truecolor/256/16-colour fallbacks.
//
// All analysis, highlighting, diffing, option parsing, and rendering helpers
// are pure functions.  The entry point only wires them to the filesystem and
// process environment.
module AppBat

    constant APP_NAME to "app-bat"
    constant APP_VERSION to "1.0.0"
    constant NUL to bytes.text([0])
    constant RESET to "\u001b[0m"
    constant DEFAULT_TABS to 4
    constant MAX_TABS to 16
    constant DEFAULT_ROWS to 24
    constant DEFAULT_MAX_BYTES to 67108864
    constant STREAM_PROBE_BYTES to 65536
    constant STREAM_CHUNK to 900000
    constant STREAM_EOF_BLANKS to 4096
    constant MAX_RANGE to 9007199254740991
    constant MAX_DIGITS to 16
    constant MAX_DIFF_LINES to 2000
    constant MAX_DIFF_CELLS to 1000000
    constant MAX_WALK to 64
    constant MAX_APPGIT_DEPTH to 64

    constant IDENT_START to "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ_$"
    constant IDENT_CHARS to "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ_$0123456789"
    constant DIGITS to "0123456789"
    constant OPERATORS to "+-*/%=<>!&|^~?:"
    constant PUNCTUATION to "(){}[],.;@#"

    // ---- Small shared helpers ------------------------------------------------

    to bat_text(value)
        if value is nothing then
            give back ""
        end
        give back to_text(value)
    end

    to bat_byte_size(value)
        give back length(bytes.from_text(bat_text(value)))
    end

    to bat_utf8_codepoint(value)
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

    to bat_unsafe_codepoint(value)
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

    to bat_sanitize(value)
        set sa_text to bat_text(value)
        set sa_parts to []
        set sa_index to 0
        while sa_index < length(sa_text)
            set sa_char to text.slice(sa_text, sa_index, 1)
            if bat_unsafe_codepoint(bat_utf8_codepoint(bytes.from_text(sa_char))) is yes then
                append("sa_parts", "?")
            else
                append("sa_parts", sa_char)
            end
            set sa_index to sa_index + 1
        end
        give back text.join(sa_parts, "")
    end

    to bat_is_blank(value)
        if not is_text(value) then
            give back yes
        end
        give back text.trim(value) is ""
    end

    to bat_strip_bom(value)
        set sb_text to bat_text(value)
        if text.starts_with(sb_text, "\uFEFF") then
            give back text.slice(sb_text, 1, length(sb_text) - 1)
        end
        give back sb_text
    end

    to bat_slice(value, start, count)
        set sl_value to bat_text(value)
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

    to bat_clamp(value, low, high)
        if value < low then
            give back low
        end
        if value > high then
            give back high
        end
        give back value
    end

    to bat_contains(values, wanted)
        for each cnt_value in values
            if cnt_value is wanted then
                give back yes
            end
        end
        give back no
    end

    to bat_contains_ci(values, word)
        set ci_word to text.lowercase(bat_text(word))
        for each ci_value in values
            if text.lowercase(bat_text(ci_value)) is ci_word then
                give back yes
            end
        end
        give back no
    end

    to bat_drop_last(values)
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

    to bat_starts_at(value, index, prefix)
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

    // Byte cursors avoid text.slice copying the whole line suffix at each
    // offset, so scanning and token extraction stay linear on hostile lines.
    to bat_bytes_text(data, start, finish)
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
        set bt_count to bt_end - bt_start
        if bt_count is 1 then
            give back bytes.text([data[bt_start]])
        end
        if bt_count is 2 then
            give back bytes.text([data[bt_start], data[bt_start + 1]])
        end
        if bt_count is 3 then
            give back bytes.text([data[bt_start], data[bt_start + 1], data[bt_start + 2]])
        end
        if bt_count is 4 then
            give back bytes.text([data[bt_start], data[bt_start + 1], data[bt_start + 2], data[bt_start + 3]])
        end
        if bt_count is 5 then
            give back bytes.text([data[bt_start], data[bt_start + 1], data[bt_start + 2], data[bt_start + 3], data[bt_start + 4]])
        end
        if bt_count is 6 then
            give back bytes.text([data[bt_start], data[bt_start + 1], data[bt_start + 2], data[bt_start + 3], data[bt_start + 4], data[bt_start + 5]])
        end
        set bt_parts to []
        set bt_index to bt_start
        while bt_index < bt_end
            append("bt_parts", data[bt_index])
            set bt_index to bt_index + 1
        end
        give back bytes.text(bt_parts)
    end

    to bat_bytes_char(data, index)
        if index < 0 or index >= length(data) then
            give back ""
        end
        give back bytes.text([data[index]])
    end

    to bat_bytes_starts_pre(data, index, prefix)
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
        if bsp_size is 1 then
            give back data[index] is prefix[0]
        end
        if bsp_size is 2 then
            if data[index] is not prefix[0] then
                give back no
            end
            give back data[index + 1] is prefix[1]
        end
        if bsp_size is 3 then
            if data[index] is not prefix[0] then
                give back no
            end
            if data[index + 1] is not prefix[1] then
                give back no
            end
            give back data[index + 2] is prefix[2]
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

    to bat_bytes_starts_at(data, index, prefix)
        give back bat_bytes_starts_pre(data, index, bytes.from_text(bat_text(prefix)))
    end

    to bat_bytes_find_pre(data, start, needle)
        set bfp_size to length(needle)
        set bfp_at to start
        if bfp_at < 0 then
            set bfp_at to 0
        end
        if bfp_size is 0 then
            give back nothing
        end
        if bfp_size is 1 then
            while bfp_at < length(data)
                if data[bfp_at] is needle[0] then
                    give back bfp_at
                end
                set bfp_at to bfp_at + 1
            end
            give back nothing
        end
        if bfp_size is 2 then
            while bfp_at + 1 < length(data)
                if data[bfp_at] is needle[0] and data[bfp_at + 1] is needle[1] then
                    give back bfp_at
                end
                set bfp_at to bfp_at + 1
            end
            give back nothing
        end
        if bfp_size is 3 then
            while bfp_at + 2 < length(data)
                if data[bfp_at] is needle[0] and data[bfp_at + 1] is needle[1] and data[bfp_at + 2] is needle[2] then
                    give back bfp_at
                end
                set bfp_at to bfp_at + 1
            end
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

    to bat_bytes_find_after(data, start, needle)
        give back bat_bytes_find_pre(data, start, bytes.from_text(bat_text(needle)))
    end

    to bat_find_after(value, start, needle)
        give back bat_bytes_find_after(bytes.from_text(bat_text(value)), start, needle)
    end

    to bat_is_digit(character)
        if length(character) is not 1 then
            give back no
        end
        give back text.contains(DIGITS, character)
    end

    to bat_digit_value(value)
        set dv_text to text.trim(bat_text(value))
        if dv_text is "" then
            give back nothing
        end
        set dv_index to 0
        while dv_index < length(dv_text)
            if not bat_is_digit(text.slice(dv_text, dv_index, 1)) then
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
        if length(dv_digits) > MAX_DIGITS then
            give back MAX_RANGE
        end
        give back to_number(dv_digits)
    end

    to bat_is_ident_start(character)
        if length(character) is not 1 then
            give back no
        end
        give back text.contains(IDENT_START, character)
    end

    to bat_is_ident_char(character)
        if length(character) is not 1 then
            give back no
        end
        give back text.contains(IDENT_CHARS, character)
    end

    to bat_is_operator(character)
        if length(character) is not 1 then
            give back no
        end
        give back text.contains(OPERATORS, character)
    end

    to bat_is_punctuation(character)
        if length(character) is not 1 then
            give back no
        end
        give back text.contains(PUNCTUATION, character)
    end

    to bat_repeat_space(count)
        set rs_out to ""
        set rs_index to 0
        while rs_index < count
            set rs_out to rs_out + " "
            set rs_index to rs_index + 1
        end
        give back rs_out
    end

    // ---- Environment, terminal and colour profile ----------------------------

    to bat_read_env(name)
        set re_content to ""
        try
            set re_content to files.read("/proc/self/environ")
        catch error
            give back ""
        end
        for each re_entry in text.split(re_content, NUL)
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

    to bat_env()
        give back {term: bat_read_env("TERM"), colorterm: bat_read_env("COLORTERM"), colorfgbg: bat_read_env("COLORFGBG"), bat_theme: bat_read_env("BAT_THEME"), no_color: bat_read_env("NO_COLOR"), force_color: bat_read_env("FORCE_COLOR"), home: bat_read_env("HOME")}
    end

    to bat_parse_octal(value)
        set po_text to text.trim(bat_text(value))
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

    to bat_fdinfo_is_tty(fdinfo)
        if not is_text(fdinfo) then
            give back no
        end
        for each fi_line in text.split(fdinfo, "\n")
            if text.starts_with(fi_line, "flags:") then
                set fi_raw to text.trim(text.slice(fi_line, 6, length(fi_line) - 6))
                set fi_number to bat_parse_octal(fi_raw)
                if fi_number is nothing then
                    give back no
                end
                give back fi_number % 4 is 2
            end
        end
        give back no
    end

    to bat_stdout_is_tty()
        try
            give back bat_fdinfo_is_tty(files.read("/proc/self/fdinfo/1"))
        catch error
            give back no
        end
    end

    to bat_resolve_tty(mode)
        set rt_mode to text.lowercase(text.trim(bat_text(mode)))
        if rt_mode is "yes" or rt_mode is "true" or rt_mode is "1" then
            give back yes
        end
        if rt_mode is "no" or rt_mode is "false" or rt_mode is "0" then
            give back no
        end
        give back bat_stdout_is_tty()
    end

    to bat_color_profile(mode, env, tty)
        set cp_mode to text.lowercase(text.trim(bat_text(mode)))
        if cp_mode is "never" then
            give back "none"
        end
        if env.no_color is not "" and env.no_color is not "0" then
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
            set cp_auto_term to text.lowercase(bat_text(env.term))
            if cp_auto_term is "dumb" then
                if env.force_color is "" or env.force_color is "0" then
                    give back "none"
                end
            end
        end
        set cp_colorterm to text.lowercase(bat_text(env.colorterm))
        set cp_term to text.lowercase(bat_text(env.term))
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

    to bat_paging_enabled(mode, tty)
        set pg_mode to text.lowercase(text.trim(bat_text(mode)))
        if pg_mode is "never" then
            give back no
        end
        if pg_mode is "always" then
            give back yes
        end
        give back tty
    end

    // ---- Themes and ANSI -----------------------------------------------------

    to bat_rgb(red, green, blue)
        give back {r: red, g: green, b: blue, bold: no, dim: no, italic: no, underline: no}
    end

    to bat_style(red, green, blue, bold, dim, italic, underline)
        give back {r: red, g: green, b: blue, bold: bold, dim: dim, italic: italic, underline: underline}
    end

    to bat_style_bold(rgb)
        give back {r: rgb.r, g: rgb.g, b: rgb.b, bold: yes, dim: rgb.dim, italic: rgb.italic, underline: rgb.underline}
    end

    to bat_known_theme(name)
        give back name is "ansi-dark" or name is "ansi-light" or name is "monokai" or name is "dracula" or name is "solarized-dark" or name is "solarized-light" or name is "github" or name is "github-light"
    end

    to bat_theme_names()
        give back ["ansi-dark", "ansi-light", "monokai", "dracula", "solarized-dark", "solarized-light", "github", "github-light"]
    end

    to bat_detect_theme(env)
        set dt_env_theme to text.lowercase(text.trim(bat_text(env.bat_theme)))
        if bat_known_theme(dt_env_theme) is yes then
            give back dt_env_theme
        end
        set dt_fgbg to bat_text(env.colorfgbg)
        if dt_fgbg is not "" then
            set dt_parts to text.split(dt_fgbg, ";")
            if length(dt_parts) >= 2 then
                set dt_bg to text.trim(to_text(dt_parts[length(dt_parts) - 1]))
                set dt_bg_value to bat_digit_value(dt_bg)
                if dt_bg_value is not nothing then
                    if dt_bg_value >= 7 then
                        give back "ansi-light"
                    end
                    give back "ansi-dark"
                end
            end
        end
        set dt_term to text.lowercase(bat_text(env.term))
        if text.contains(dt_term, "light") or text.contains(dt_term, "day") then
            give back "ansi-light"
        end
        give back "ansi-dark"
    end

    to bat_resolve_theme(name, env)
        set rt_name to text.lowercase(text.trim(bat_text(name)))
        if rt_name is "" or rt_name is "auto" then
            give back bat_detect_theme(env)
        end
        if bat_known_theme(rt_name) is yes then
            give back rt_name
        end
        give back bat_detect_theme(env)
    end

    to bat_theme_palette(name)
        if name is "ansi-light" then
            give back {keyword: bat_style(0, 92, 197, yes, no, no, no), string: bat_style(0, 128, 0, no, no, no, no), comment: bat_style(128, 128, 128, no, no, yes, no), number: bat_style(9, 134, 88, no, no, no, no), type: bat_style(38, 139, 210, no, no, no, no), function: bat_style(121, 93, 163, no, no, no, no), operator: bat_style(50, 50, 50, no, no, no, no), punctuation: bat_style(80, 80, 80, no, no, no, no), variable: bat_style(50, 50, 50, no, no, no, no), cnst: bat_style(203, 75, 22, yes, no, no, no), tag: bat_style(0, 92, 197, yes, no, no, no), attribute: bat_style(121, 93, 163, no, no, no, no), heading: bat_style(0, 92, 197, yes, no, no, no), link: bat_style(38, 139, 210, no, no, no, yes), code: bat_style(0, 128, 0, no, no, no, no), added: bat_style(0, 128, 0, no, no, no, no), removed: bat_style(200, 40, 40, no, no, no, no), modified: bat_style(160, 100, 0, no, no, no, no), plain: bat_style(50, 50, 50, no, no, no, no), accent: bat_style(0, 92, 197, yes, no, no, no), muted: bat_style(128, 128, 128, no, no, no, no)}
        end
        if name is "monokai" then
            give back {keyword: bat_style(249, 38, 114, yes, no, no, no), string: bat_style(230, 219, 116, no, no, no, no), comment: bat_style(117, 113, 94, no, no, yes, no), number: bat_style(174, 129, 255, no, no, no, no), type: bat_style(102, 217, 239, no, no, no, no), function: bat_style(166, 226, 46, no, no, no, no), operator: bat_style(249, 38, 114, no, no, no, no), punctuation: bat_style(248, 248, 242, no, no, no, no), variable: bat_style(248, 248, 242, no, no, no, no), cnst: bat_style(174, 129, 255, yes, no, no, no), tag: bat_style(249, 38, 114, no, no, no, no), attribute: bat_style(166, 226, 46, no, no, no, no), heading: bat_style(230, 219, 116, yes, no, no, no), link: bat_style(102, 217, 239, no, no, no, yes), code: bat_style(230, 219, 116, no, no, no, no), added: bat_style(166, 226, 46, no, no, no, no), removed: bat_style(249, 38, 114, no, no, no, no), modified: bat_style(253, 151, 31, no, no, no, no), plain: bat_style(248, 248, 242, no, no, no, no), accent: bat_style(249, 38, 114, yes, no, no, no), muted: bat_style(117, 113, 94, no, no, no, no)}
        end
        if name is "dracula" then
            give back {keyword: bat_style(255, 121, 198, yes, no, no, no), string: bat_style(241, 250, 140, no, no, no, no), comment: bat_style(98, 114, 164, no, no, yes, no), number: bat_style(189, 147, 249, no, no, no, no), type: bat_style(139, 233, 253, no, no, no, no), function: bat_style(80, 250, 123, no, no, no, no), operator: bat_style(255, 121, 198, no, no, no, no), punctuation: bat_style(248, 248, 242, no, no, no, no), variable: bat_style(248, 248, 242, no, no, no, no), cnst: bat_style(189, 147, 249, yes, no, no, no), tag: bat_style(255, 121, 198, no, no, no, no), attribute: bat_style(80, 250, 123, no, no, no, no), heading: bat_style(241, 250, 140, yes, no, no, no), link: bat_style(139, 233, 253, no, no, no, yes), code: bat_style(241, 250, 140, no, no, no, no), added: bat_style(80, 250, 123, no, no, no, no), removed: bat_style(255, 85, 85, no, no, no, no), modified: bat_style(255, 184, 108, no, no, no, no), plain: bat_style(248, 248, 242, no, no, no, no), accent: bat_style(255, 121, 198, yes, no, no, no), muted: bat_style(98, 114, 164, no, no, no, no)}
        end
        if name is "solarized-light" then
            give back {keyword: bat_style(38, 139, 210, yes, no, no, no), string: bat_style(133, 153, 0, no, no, no, no), comment: bat_style(147, 161, 161, no, no, yes, no), number: bat_style(211, 54, 130, no, no, no, no), type: bat_style(181, 137, 0, no, no, no, no), function: bat_style(38, 139, 210, no, no, no, no), operator: bat_style(101, 123, 131, no, no, no, no), punctuation: bat_style(88, 110, 117, no, no, no, no), variable: bat_style(88, 110, 117, no, no, no, no), cnst: bat_style(211, 54, 130, yes, no, no, no), tag: bat_style(38, 139, 210, no, no, no, no), attribute: bat_style(181, 137, 0, no, no, no, no), heading: bat_style(38, 139, 210, yes, no, no, no), link: bat_style(38, 139, 210, no, no, no, yes), code: bat_style(133, 153, 0, no, no, no, no), added: bat_style(133, 153, 0, no, no, no, no), removed: bat_style(220, 50, 47, no, no, no, no), modified: bat_style(181, 137, 0, no, no, no, no), plain: bat_style(88, 110, 117, no, no, no, no), accent: bat_style(38, 139, 210, yes, no, no, no), muted: bat_style(147, 161, 161, no, no, no, no)}
        end
        if name is "solarized-dark" then
            give back {keyword: bat_style(38, 139, 210, yes, no, no, no), string: bat_style(133, 153, 0, no, no, no, no), comment: bat_style(88, 110, 117, no, no, yes, no), number: bat_style(211, 54, 130, no, no, no, no), type: bat_style(181, 137, 0, no, no, no, no), function: bat_style(38, 139, 210, no, no, no, no), operator: bat_style(147, 161, 161, no, no, no, no), punctuation: bat_style(147, 161, 161, no, no, no, no), variable: bat_style(147, 161, 161, no, no, no, no), cnst: bat_style(211, 54, 130, yes, no, no, no), tag: bat_style(38, 139, 210, no, no, no, no), attribute: bat_style(181, 137, 0, no, no, no, no), heading: bat_style(38, 139, 210, yes, no, no, no), link: bat_style(38, 139, 210, no, no, no, yes), code: bat_style(133, 153, 0, no, no, no, no), added: bat_style(133, 153, 0, no, no, no, no), removed: bat_style(220, 50, 47, no, no, no, no), modified: bat_style(181, 137, 0, no, no, no, no), plain: bat_style(147, 161, 161, no, no, no, no), accent: bat_style(38, 139, 210, yes, no, no, no), muted: bat_style(88, 110, 117, no, no, no, no)}
        end
        if name is "github" or name is "github-light" then
            give back {keyword: bat_style(207, 34, 46, yes, no, no, no), string: bat_style(10, 48, 105, no, no, no, no), comment: bat_style(106, 115, 125, no, no, yes, no), number: bat_style(5, 80, 174, no, no, no, no), type: bat_style(149, 56, 0, no, no, no, no), function: bat_style(130, 80, 223, no, no, no, no), operator: bat_style(207, 34, 46, no, no, no, no), punctuation: bat_style(31, 35, 40, no, no, no, no), variable: bat_style(31, 35, 40, no, no, no, no), cnst: bat_style(5, 80, 174, yes, no, no, no), tag: bat_style(17, 99, 41, no, no, no, no), attribute: bat_style(130, 80, 223, no, no, no, no), heading: bat_style(5, 80, 174, yes, no, no, no), link: bat_style(5, 80, 174, no, no, no, yes), code: bat_style(10, 48, 105, no, no, no, no), added: bat_style(17, 99, 41, no, no, no, no), removed: bat_style(207, 34, 46, no, no, no, no), modified: bat_style(154, 103, 0, no, no, no, no), plain: bat_style(31, 35, 40, no, no, no, no), accent: bat_style(5, 80, 174, yes, no, no, no), muted: bat_style(106, 115, 125, no, no, no, no)}
        end
        give back {keyword: bat_style(86, 156, 214, yes, no, no, no), string: bat_style(106, 153, 85, no, no, no, no), comment: bat_style(128, 128, 128, no, no, yes, no), number: bat_style(181, 206, 168, no, no, no, no), type: bat_style(78, 201, 176, no, no, no, no), function: bat_style(220, 220, 170, no, no, no, no), operator: bat_style(212, 212, 212, no, no, no, no), punctuation: bat_style(212, 212, 212, no, no, no, no), variable: bat_style(156, 220, 254, no, no, no, no), cnst: bat_style(100, 200, 255, yes, no, no, no), tag: bat_style(86, 156, 214, no, no, no, no), attribute: bat_style(156, 220, 254, no, no, no, no), heading: bat_style(220, 220, 170, yes, no, no, no), link: bat_style(86, 156, 214, no, no, no, yes), code: bat_style(106, 153, 85, no, no, no, no), added: bat_style(106, 153, 85, no, no, no, no), removed: bat_style(244, 71, 71, no, no, no, no), modified: bat_style(229, 192, 123, no, no, no, no), plain: bat_style(212, 212, 212, no, no, no, no), accent: bat_style(86, 156, 214, yes, no, no, no), muted: bat_style(128, 128, 128, no, no, no, no)}
    end

    to bat_theme_style(theme, token)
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

    to bat_rgb_cube(value)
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

    to bat_ansi256_index(style)
        set a2_r to bat_rgb_cube(style.r)
        set a2_g to bat_rgb_cube(style.g)
        set a2_b to bat_rgb_cube(style.b)
        give back 16 + a2_r * 36 + a2_g * 6 + a2_b
    end

    to bat_ansi16_palette()
        give back [{code: "30", r: 0, g: 0, b: 0}, {code: "31", r: 128, g: 0, b: 0}, {code: "32", r: 0, g: 128, b: 0}, {code: "33", r: 128, g: 128, b: 0}, {code: "34", r: 0, g: 0, b: 128}, {code: "35", r: 128, g: 0, b: 128}, {code: "36", r: 0, g: 128, b: 128}, {code: "37", r: 192, g: 192, b: 192}, {code: "90", r: 128, g: 128, b: 128}, {code: "91", r: 255, g: 0, b: 0}, {code: "92", r: 0, g: 255, b: 0}, {code: "93", r: 255, g: 255, b: 0}, {code: "94", r: 0, g: 0, b: 255}, {code: "95", r: 255, g: 0, b: 255}, {code: "96", r: 0, g: 255, b: 255}, {code: "97", r: 255, g: 255, b: 255}]
    end

    to bat_ansi16_code(style)
        set a1_best to "37"
        set a1_distance to 1000000000
        for each a1_color in bat_ansi16_palette()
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

    to bat_ansi(style, profile)
        if profile is "none" then
            give back ""
        end
        set an_parts to []
        if profile is "truecolor" then
            append("an_parts", "38;2;" + to_text(style.r) + ";" + to_text(style.g) + ";" + to_text(style.b))
        else if profile is "ansi256" then
            append("an_parts", "38;5;" + to_text(bat_ansi256_index(style)))
        else
            append("an_parts", bat_ansi16_code(style))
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

    // ---- Language definitions ----------------------------------------------

    to bat_lang(name, extensions, filenames, line_comments, blocks, keywords, types, constants)
        give back {name: name, extensions: extensions, filenames: filenames, line_comments: line_comments, blocks: blocks, keywords: keywords, types: types, constants: constants}
    end

    to bat_block(open_text, close_text)
        give back {open: open_text, close: close_text}
    end

    to bat_languages()
        give back [
            bat_lang("Redblue", ["rb"], [], ["//"], [bat_block("/*", "*/")], ["module", "constant", "to", "set", "give", "back", "if", "then", "else", "end", "while", "for", "each", "in", "return", "try", "catch", "error", "of", "import", "export", "all", "say", "print", "test", "expect", "is", "not", "and", "or", "yes", "no", "nothing", "push", "pop", "length", "give back"], ["Error"], ["yes", "no", "nothing"]),
            bat_lang("Python", ["py", "pyw", "pyi"], [], ["#"], [], ["and", "as", "assert", "async", "await", "break", "class", "continue", "def", "del", "elif", "else", "except", "finally", "for", "from", "global", "if", "import", "in", "is", "lambda", "nonlocal", "not", "or", "pass", "raise", "return", "try", "while", "with", "yield"], ["int", "str", "float", "bool", "list", "dict", "tuple", "set", "bytes", "object", "Exception", "ValueError", "TypeError", "NoneType"], ["True", "False", "None", "self", "cls"]),
            bat_lang("JavaScript", ["js", "jsx", "mjs", "cjs"], [], ["//"], [bat_block("/*", "*/")], ["async", "await", "break", "case", "catch", "class", "const", "continue", "debugger", "default", "delete", "do", "else", "export", "extends", "finally", "for", "from", "function", "if", "import", "in", "instanceof", "let", "new", "of", "return", "static", "super", "switch", "this", "throw", "try", "typeof", "var", "void", "while", "with", "yield"], ["Array", "Object", "String", "Number", "Boolean", "Promise", "Map", "Set", "Date", "RegExp", "Error"], ["true", "false", "null", "undefined", "NaN", "Infinity"]),
            bat_lang("TypeScript", ["ts", "tsx", "mts", "cts"], [], ["//"], [bat_block("/*", "*/")], ["abstract", "any", "as", "async", "await", "break", "case", "catch", "class", "const", "continue", "declare", "default", "delete", "do", "else", "enum", "export", "extends", "finally", "for", "from", "function", "if", "implements", "import", "in", "instanceof", "interface", "keyof", "let", "module", "namespace", "new", "of", "private", "protected", "public", "readonly", "return", "static", "super", "switch", "this", "throw", "try", "type", "typeof", "var", "void", "while", "yield"], ["Array", "Object", "String", "Number", "Boolean", "Promise", "Map", "Set", "Date", "RegExp", "Error", "Partial", "Record"], ["true", "false", "null", "undefined", "NaN", "Infinity"]),
            bat_lang("Rust", ["rs"], [], ["//"], [bat_block("/*", "*/")], ["as", "async", "await", "break", "const", "continue", "crate", "dyn", "else", "enum", "extern", "fn", "for", "if", "impl", "in", "let", "loop", "match", "mod", "move", "mut", "pub", "ref", "return", "self", "Self", "static", "struct", "super", "trait", "type", "unsafe", "use", "where", "while"], ["i8", "i16", "i32", "i64", "i128", "u8", "u16", "u32", "u64", "u128", "isize", "usize", "f32", "f64", "bool", "char", "str", "String", "Vec", "Option", "Result", "Box", "Rc", "Arc"], ["true", "false", "None", "Some", "Ok", "Err"]),
            bat_lang("Go", ["go"], [], ["//"], [bat_block("/*", "*/")], ["break", "case", "chan", "const", "continue", "default", "defer", "else", "fallthrough", "for", "func", "go", "goto", "if", "import", "interface", "map", "package", "range", "return", "select", "struct", "switch", "type", "var"], ["bool", "byte", "complex64", "complex128", "error", "float32", "float64", "int", "int8", "int16", "int32", "int64", "rune", "string", "uint", "uint8", "uint16", "uint32", "uint64", "uintptr"], ["true", "false", "nil", "iota"]),
            bat_lang("C", ["c", "h"], [], ["//"], [bat_block("/*", "*/")], ["auto", "break", "case", "const", "continue", "default", "do", "else", "enum", "extern", "for", "goto", "if", "inline", "register", "restrict", "return", "sizeof", "static", "struct", "switch", "typedef", "union", "volatile", "while"], ["char", "double", "float", "int", "long", "short", "signed", "unsigned", "void", "size_t", "ssize_t", "FILE"], ["NULL", "true", "false"]),
            bat_lang("C++", ["cc", "cpp", "cxx", "c++", "hh", "hpp", "hxx", "h++"], [], ["//"], [bat_block("/*", "*/")], ["alignas", "alignof", "auto", "break", "case", "catch", "class", "const", "constexpr", "continue", "decltype", "default", "delete", "do", "else", "enum", "explicit", "export", "extern", "for", "friend", "goto", "if", "inline", "mutable", "namespace", "new", "noexcept", "operator", "private", "protected", "public", "return", "sizeof", "static", "struct", "switch", "template", "throw", "try", "typedef", "typename", "union", "using", "virtual", "volatile", "while"], ["bool", "char", "double", "float", "int", "long", "short", "signed", "unsigned", "void", "string", "vector", "map", "set", "unique_ptr", "shared_ptr", "size_t"], ["nullptr", "true", "false", "NULL"]),
            bat_lang("Java", ["java"], [], ["//"], [bat_block("/*", "*/")], ["abstract", "assert", "break", "case", "catch", "class", "const", "continue", "default", "do", "else", "enum", "extends", "final", "finally", "for", "goto", "if", "implements", "import", "instanceof", "interface", "native", "new", "package", "private", "protected", "public", "return", "static", "strictfp", "super", "switch", "synchronized", "this", "throw", "throws", "transient", "try", "volatile", "while"], ["boolean", "byte", "char", "double", "float", "int", "long", "short", "void", "String", "Object", "List", "Map", "Set"], ["true", "false", "null"]),
            bat_lang("C#", ["cs"], [], ["//"], [bat_block("/*", "*/")], ["abstract", "as", "async", "await", "base", "break", "case", "catch", "class", "const", "continue", "default", "delegate", "do", "else", "enum", "event", "explicit", "extern", "finally", "for", "foreach", "goto", "if", "implicit", "in", "interface", "internal", "is", "lock", "namespace", "new", "operator", "out", "override", "params", "private", "protected", "public", "readonly", "ref", "return", "sealed", "static", "struct", "switch", "this", "throw", "try", "typeof", "using", "virtual", "volatile", "while"], ["bool", "byte", "char", "decimal", "double", "float", "int", "long", "object", "sbyte", "short", "string", "uint", "ulong", "ushort", "void", "List", "Dictionary"], ["true", "false", "null"]),
            bat_lang("Shell", ["sh", "bash", "zsh", "ksh", "fish"], [".bashrc", ".zshrc", ".profile"], ["#"], [], ["case", "do", "done", "elif", "else", "esac", "fi", "for", "function", "if", "in", "select", "then", "until", "while", "local", "readonly", "export", "return", "exit", "source", "alias", "set", "unset", "shift", "trap", "eval", "exec"], [], ["true", "false"]),
            bat_lang("JSON", ["json", "jsonl", "geojson"], [], [], [], [], [], ["true", "false", "null"]),
            bat_lang("YAML", ["yml", "yaml"], [], ["#"], [], ["true", "false", "null", "yes", "no", "on", "off"], [], ["true", "false", "null"]),
            bat_lang("TOML", ["toml"], [], ["#"], [], ["true", "false"], [], ["true", "false"]),
            bat_lang("INI", ["ini", "cfg", "conf"], [], [";", "#"], [], [], [], []),
            bat_lang("HTML", ["html", "htm", "xhtml"], [], [], [bat_block("<!--", "-->")], [], [], []),
            bat_lang("XML", ["xml", "svg", "xsl", "xslt", "plist"], [], [], [bat_block("<!--", "-->")], [], [], []),
            bat_lang("CSS", ["css"], [], [], [bat_block("/*", "*/")], ["important", "media", "supports", "keyframes", "from", "to"], [], []),
            bat_lang("SCSS", ["scss", "sass", "less"], [], ["//"], [bat_block("/*", "*/")], ["import", "mixin", "include", "extend", "function", "return", "if", "else", "each", "for", "while"], [], []),
            bat_lang("Markdown", ["md", "markdown", "mdx"], [], [], [bat_block("<!--", "-->")], [], [], []),
            bat_lang("SQL", ["sql"], [], ["--"], [bat_block("/*", "*/")], ["select", "from", "where", "insert", "into", "values", "update", "set", "delete", "create", "table", "drop", "alter", "join", "left", "right", "inner", "outer", "on", "group", "by", "order", "having", "limit", "offset", "union", "all", "distinct", "as", "and", "or", "not", "null", "is", "in", "like", "between", "case", "when", "then", "else", "end"], ["int", "integer", "text", "varchar", "char", "boolean", "date", "timestamp", "numeric", "real"], ["true", "false", "null"]),
            bat_lang("PHP", ["php", "phtml"], [], ["//", "#"], [bat_block("/*", "*/")], ["abstract", "and", "array", "as", "break", "callable", "case", "catch", "class", "clone", "const", "continue", "declare", "default", "do", "echo", "else", "elseif", "empty", "enddeclare", "endfor", "endforeach", "endif", "endswitch", "endwhile", "extends", "final", "finally", "for", "foreach", "function", "global", "goto", "if", "implements", "include", "include_once", "instanceof", "insteadof", "interface", "isset", "list", "namespace", "new", "or", "print", "private", "protected", "public", "require", "require_once", "return", "static", "switch", "throw", "trait", "try", "unset", "use", "var", "while", "xor", "yield"], ["bool", "int", "float", "string", "array", "object", "callable", "iterable", "void", "mixed"], ["true", "false", "null", "TRUE", "FALSE", "NULL"]),
            bat_lang("Ruby", ["rake", "gemspec"], ["Gemfile", "Rakefile", "Guardfile", "Capfile"], ["#"], [bat_block("=begin", "=end")], ["alias", "and", "begin", "break", "case", "class", "def", "defined", "do", "else", "elsif", "end", "ensure", "false", "for", "if", "in", "module", "next", "nil", "not", "or", "redo", "rescue", "retry", "return", "self", "super", "then", "true", "undef", "unless", "until", "when", "while", "yield"], ["Array", "Hash", "String", "Integer", "Float", "Symbol", "Proc", "Object"], ["true", "false", "nil", "self"]),
            bat_lang("Lua", ["lua"], [], ["--"], [bat_block("--[[", "]]")], ["and", "break", "do", "else", "elseif", "end", "false", "for", "function", "goto", "if", "in", "local", "nil", "not", "or", "repeat", "return", "then", "true", "until", "while"], [], ["true", "false", "nil"]),
            bat_lang("Perl", ["pl", "pm"], [], ["#"], [], ["my", "our", "local", "sub", "package", "use", "require", "if", "elsif", "else", "unless", "while", "until", "for", "foreach", "last", "next", "redo", "return", "die", "eval"], [], ["undef", "true", "false"]),
            bat_lang("Haskell", ["hs", "lhs"], [], ["--"], [bat_block("{-", "-}")], ["case", "class", "data", "default", "deriving", "do", "else", "if", "import", "in", "infix", "instance", "let", "module", "newtype", "of", "then", "type", "where"], ["Int", "Integer", "Float", "Double", "Bool", "Char", "String", "Maybe", "Either", "IO"], ["True", "False", "Nothing", "Just"]),
            bat_lang("Dockerfile", [], ["Dockerfile", "Containerfile"], ["#"], [], ["FROM", "RUN", "CMD", "LABEL", "EXPOSE", "ENV", "ADD", "COPY", "ENTRYPOINT", "VOLUME", "USER", "WORKDIR", "ARG", "ONBUILD", "STOPSIGNAL", "HEALTHCHECK", "SHELL"], [], []),
            bat_lang("Makefile", ["mk", "mak"], ["Makefile", "makefile", "GNUmakefile"], ["#"], [], ["include", "define", "endef", "ifdef", "ifndef", "ifeq", "ifneq", "else", "endif", "export", "unexport", "override", "vpath"], [], []),
            bat_lang("Plain Text", ["txt", "log", "text"], [], [], [], [], [], [])
        ]
    end

    to bat_language_aliases()
        give back [{alias: "shellscript", name: "Shell"}, {alias: "sh", name: "Shell"}, {alias: "js", name: "JavaScript"}, {alias: "ts", name: "TypeScript"}, {alias: "csharp", name: "C#"}, {alias: "cplusplus", name: "C++"}, {alias: "cpp", name: "C++"}, {alias: "golang", name: "Go"}, {alias: "rb", name: "Redblue"}, {alias: "py", name: "Python"}, {alias: "yml", name: "YAML"}, {alias: "md", name: "Markdown"}, {alias: "docker", name: "Dockerfile"}, {alias: "make", name: "Makefile"}, {alias: "text", name: "Plain Text"}]
    end

    to bat_language_by_name(name)
        set bn_wanted to text.lowercase(text.trim(bat_text(name)))
        for each bn_language in bat_languages()
            if text.lowercase(bn_language.name) is bn_wanted then
                give back bn_language
            end
        end
        for each bn_alias in bat_language_aliases()
            if bn_alias.alias is bn_wanted then
                for each bn_language in bat_languages()
                    if bn_language.name is bn_alias.name then
                        give back bn_language
                    end
                end
            end
        end
        give back nothing
    end

    to bat_language_for_filename(filename)
        set lf_name to text.lowercase(bat_text(path.filename(bat_text(filename))))
        for each lf_language in bat_languages()
            for each lf_candidate in lf_language.filenames
                if text.lowercase(lf_candidate) is lf_name then
                    give back lf_language
                end
            end
        end
        give back nothing
    end

    to bat_language_for_extension(extension)
        set le_ext to text.lowercase(text.trim(bat_text(extension)))
        if text.starts_with(le_ext, ".") then
            set le_ext to text.slice(le_ext, 1, length(le_ext) - 1)
        end
        if le_ext is "" then
            give back nothing
        end
        for each le_language in bat_languages()
            for each le_candidate in le_language.extensions
                if text.lowercase(le_candidate) is le_ext then
                    give back le_language
                end
            end
        end
        give back nothing
    end

    to bat_shebang_command(first_line)
        set sc_line to text.replace(bat_text(first_line), "\t", " ")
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
        set sc_command to path.filename(bat_text(sc_words[0]))
        if text.lowercase(sc_command) is "env" or text.lowercase(sc_command) is "busybox" then
            set sc_index to 1
            set sc_command to ""
            while sc_index < length(sc_words)
                set sc_word to bat_text(sc_words[sc_index])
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

    to bat_shebang_match(command, base)
        if command is base then
            give back yes
        end
        if text.starts_with(command, base) then
            set sm_next to text.slice(command, length(base), 1)
            if bat_is_digit(sm_next) or sm_next is "." then
                give back yes
            end
        end
        give back no
    end

    to bat_shebang_is_any(command, bases)
        for each sba_base in bases
            if bat_shebang_match(command, sba_base) then
                give back yes
            end
        end
        give back no
    end

    to bat_language_from_shebang(first_line)
        set sb_line to text.lowercase(bat_text(first_line))
        if not text.starts_with(sb_line, "#!") then
            give back nothing
        end
        set sb_command to bat_shebang_command(sb_line)
        if sb_command is "" then
            give back nothing
        end
        if bat_shebang_match(sb_command, "python") then
            give back bat_language_by_name("Python")
        end
        if sb_command is "ts-node" or sb_command is "tsx" then
            give back bat_language_by_name("TypeScript")
        end
        if bat_shebang_is_any(sb_command, ["bash", "zsh", "ksh", "fish", "dash", "ash", "csh", "tcsh", "sh", "pwsh", "powershell"]) then
            give back bat_language_by_name("Shell")
        end
        if bat_shebang_match(sb_command, "ruby") then
            give back bat_language_by_name("Ruby")
        end
        if bat_shebang_match(sb_command, "node") or sb_command is "nodejs" or bat_shebang_match(sb_command, "deno") or bat_shebang_match(sb_command, "bun") then
            give back bat_language_by_name("JavaScript")
        end
        if bat_shebang_match(sb_command, "perl") then
            give back bat_language_by_name("Perl")
        end
        if bat_shebang_match(sb_command, "php") then
            give back bat_language_by_name("PHP")
        end
        if bat_shebang_match(sb_command, "lua") then
            give back bat_language_by_name("Lua")
        end
        if text.ends_with(sb_command, "awk") then
            give back bat_language_by_name("Shell")
        end
        if bat_shebang_match(sb_command, "runhaskell") or bat_shebang_match(sb_command, "runghc") then
            give back bat_language_by_name("Haskell")
        end
        give back nothing
    end

    to bat_language_for_path(filename, first_line)
        set lp_named to bat_language_for_filename(filename)
        if lp_named is not nothing then
            give back lp_named
        end
        set lp_ext to path.extension(bat_text(filename))
        set lp_by_ext to bat_language_for_extension(lp_ext)
        set lp_shebang to bat_language_from_shebang(first_line)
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
        give back bat_language_by_name("Plain Text")
    end

    // ---- Line ranges --------------------------------------------------------

    to bat_positive_int(value)
        set pi_text to text.trim(bat_text(value))
        if pi_text is "" then
            give back nothing
        end
        if text.starts_with(pi_text, "+") then
            set pi_text to text.slice(pi_text, 1, length(pi_text) - 1)
        end
        if pi_text is "" then
            give back nothing
        end
        set pi_number to bat_digit_value(pi_text)
        if pi_number is nothing then
            give back nothing
        end
        if pi_number < 1 then
            give back nothing
        end
        if pi_number > MAX_RANGE then
            set pi_number to MAX_RANGE
        end
        give back math.floor(pi_number)
    end

    to bat_parse_range(value)
        set pr_text to text.trim(bat_text(value))
        if pr_text is "" then
            give back {ok: no, start: 0, finish: 0, message: "empty line range"}
        end
        set pr_colon to text.index_of(pr_text, ":")
        if pr_colon is nothing then
            set pr_one to bat_positive_int(pr_text)
            if pr_one is nothing then
                give back {ok: no, start: 0, finish: 0, message: "invalid line range: " + bat_sanitize(pr_text)}
            end
            give back {ok: yes, start: pr_one, finish: pr_one, message: ""}
        end
        set pr_left to text.slice(pr_text, 0, pr_colon)
        set pr_right to text.slice(pr_text, pr_colon + 1, length(pr_text) - pr_colon - 1)
        set pr_start to 1
        set pr_finish to MAX_RANGE
        if not bat_is_blank(pr_left) then
            set pr_start to bat_positive_int(pr_left)
            if pr_start is nothing then
                give back {ok: no, start: 0, finish: 0, message: "invalid line range: " + bat_sanitize(pr_text)}
            end
        end
        if not bat_is_blank(pr_right) then
            set pr_finish to bat_positive_int(pr_right)
            if pr_finish is nothing then
                give back {ok: no, start: 0, finish: 0, message: "invalid line range: " + bat_sanitize(pr_text)}
            end
        end
        if pr_finish < pr_start then
            give back {ok: no, start: 0, finish: 0, message: "line range ends before it starts: " + bat_sanitize(pr_text)}
        end
        give back {ok: yes, start: pr_start, finish: pr_finish, message: ""}
    end

    to bat_merge_ranges(ranges)
        if length(ranges) is 0 then
            give back []
        end
        set mr_sorted to sort(ranges, "start")
        set mr_out to []
        for each mr_range in mr_sorted
            if length(mr_out) is 0 then
                append("mr_out", {start: mr_range.start, finish: mr_range.finish})
            else
                set mr_last to mr_out[length(mr_out) - 1]
                if mr_range.start <= mr_last.finish + 1 then
                    set mr_out to bat_drop_last(mr_out)
                    set mr_new_finish to mr_last.finish
                    if mr_range.finish > mr_new_finish then
                        set mr_new_finish to mr_range.finish
                    end
                    append("mr_out", {start: mr_last.start, finish: mr_new_finish})
                else
                    append("mr_out", {start: mr_range.start, finish: mr_range.finish})
                end
            end
        end
        give back mr_out
    end

    to bat_in_ranges(number, ranges)
        if length(ranges) is 0 then
            give back yes
        end
        for each ir_range in ranges
            if number >= ir_range.start and number <= ir_range.finish then
                give back yes
            end
        end
        give back no
    end

    to bat_select_lines(lines, ranges)
        set sl_out to []
        if length(ranges) is 0 then
            set sl_index to 0
            while sl_index < length(lines)
                append("sl_out", {number: sl_index + 1, text: lines[sl_index]})
                set sl_index to sl_index + 1
            end
            give back sl_out
        end
        set sl_index to 0
        while sl_index < length(lines)
            set sl_number to sl_index + 1
            if bat_in_ranges(sl_number, ranges) then
                append("sl_out", {number: sl_number, text: lines[sl_index]})
            end
            set sl_index to sl_index + 1
        end
        give back sl_out
    end

    // ---- Diff and git gutter ------------------------------------------------

    to bat_split_lines(content)
        set sp_clean to text.replace(bat_text(content), "\r\n", "\n")
        set sp_clean to text.replace(sp_clean, "\r", "\n")
        set sp_parts to text.split(sp_clean, "\n")
        if length(sp_parts) > 0 then
            if sp_parts[length(sp_parts) - 1] is "" then
                set sp_parts to bat_drop_last(sp_parts)
            end
        end
        give back sp_parts
    end

    to bat_diff_fallback(old_lines, new_lines)
        set df_statuses to []
        set df_removed to []
        set df_removed_after to 0
        set df_added to 0
        set df_modified to 0
        if length(new_lines) is 0 then
            set df_removed_after to length(old_lines)
            give back {statuses: df_statuses, removed: df_removed, removed_after: df_removed_after, added: df_added, removed_count: length(old_lines), modified: df_modified, ok: no, message: "file is too large for an exact diff"}
        end
        set df_index to 0
        while df_index < length(new_lines)
            if length(old_lines) is 0 then
                append("df_statuses", "added")
                set df_added to df_added + 1
            else
                append("df_statuses", "modified")
                set df_modified to df_modified + 1
            end
            append("df_removed", 0)
            set df_index to df_index + 1
        end
        give back {statuses: df_statuses, removed: df_removed, removed_after: df_removed_after, added: df_added, removed_count: length(old_lines), modified: df_modified, ok: no, message: "file is too large for an exact diff"}
    end

    to bat_diff_gutter(old_lines, new_lines)
        if not is_list(old_lines) or not is_list(new_lines) then
            give back {statuses: [], removed: [], added: 0, removed_count: 0, modified: 0, ok: no, message: "diff needs two lists of lines"}
        end
        set dg_n to length(old_lines)
        set dg_m to length(new_lines)
        if dg_n > MAX_DIFF_LINES or dg_m > MAX_DIFF_LINES or dg_n * dg_m > MAX_DIFF_CELLS then
            give back bat_diff_fallback(old_lines, new_lines)
        end
        set dg_dp to []
        set dg_j to 0
        set dg_first to []
        while dg_j <= dg_m
            append("dg_first", 0)
            set dg_j to dg_j + 1
        end
        append("dg_dp", dg_first)
        set dg_i to 1
        while dg_i <= dg_n
            set dg_prev to dg_dp[dg_i - 1]
            set dg_row to []
            set dg_j to 0
            while dg_j <= dg_m
                if dg_j is 0 then
                    append("dg_row", 0)
                else if old_lines[dg_i - 1] is new_lines[dg_j - 1] then
                    append("dg_row", dg_prev[dg_j - 1] + 1)
                else
                    set dg_up to dg_prev[dg_j]
                    set dg_left to dg_row[dg_j - 1]
                    if dg_up >= dg_left then
                        append("dg_row", dg_up)
                    else
                        append("dg_row", dg_left)
                    end
                end
                set dg_j to dg_j + 1
            end
            append("dg_dp", dg_row)
            set dg_i to dg_i + 1
        end
        set dg_ops to []
        set dg_i to dg_n
        set dg_j to dg_m
        while dg_i > 0 or dg_j > 0
            set dg_same to no
            if dg_i > 0 then
                if dg_j > 0 then
                    if old_lines[dg_i - 1] is new_lines[dg_j - 1] then
                        set dg_same to yes
                    end
                end
            end
            if dg_same is yes then
                append("dg_ops", {kind: "same", old_index: dg_i - 1, new_index: dg_j - 1})
                set dg_i to dg_i - 1
                set dg_j to dg_j - 1
            else
                set dg_take_add to no
                if dg_j > 0 then
                    if dg_i is 0 then
                        set dg_take_add to yes
                    else if dg_dp[dg_i][dg_j - 1] >= dg_dp[dg_i - 1][dg_j] then
                        set dg_take_add to yes
                    end
                end
                if dg_take_add is yes then
                    append("dg_ops", {kind: "add", old_index: dg_i, new_index: dg_j - 1})
                    set dg_j to dg_j - 1
                else
                    append("dg_ops", {kind: "del", old_index: dg_i - 1, new_index: dg_j})
                    set dg_i to dg_i - 1
                end
            end
        end
        set dg_ops to reverse(dg_ops)
        set dg_statuses to []
        set dg_removed to []
        set dg_added to 0
        set dg_modified to 0
        set dg_removed_count to 0
        set dg_pending_removed to 0
        set dg_removed_after to 0
        set dg_pos to 0
        while dg_pos < length(dg_ops)
            if dg_ops[dg_pos].kind is "same" then
                append("dg_statuses", "same")
                append("dg_removed", dg_pending_removed)
                set dg_removed_count to dg_removed_count + dg_pending_removed
                set dg_pending_removed to 0
                set dg_pos to dg_pos + 1
            else
                set dg_old_run to []
                set dg_new_run to []
                set dg_grouping to yes
                while dg_grouping is yes
                    if dg_pos >= length(dg_ops) then
                        set dg_grouping to no
                    else if dg_ops[dg_pos].kind is "same" then
                        set dg_grouping to no
                    else
                        if dg_ops[dg_pos].kind is "add" then
                            append("dg_new_run", dg_ops[dg_pos].new_index)
                        else
                            append("dg_old_run", dg_ops[dg_pos].old_index)
                        end
                        set dg_pos to dg_pos + 1
                    end
                end
                set dg_pairs to length(dg_old_run)
                if length(dg_new_run) < dg_pairs then
                    set dg_pairs to length(dg_new_run)
                end
                set dg_old_left to length(dg_old_run) - dg_pairs
                set dg_run_index to 0
                while dg_run_index < length(dg_new_run)
                    if dg_run_index < dg_pairs then
                        append("dg_statuses", "modified")
                        set dg_modified to dg_modified + 1
                    else
                        append("dg_statuses", "added")
                        set dg_added to dg_added + 1
                    end
                    set dg_line_removed to 0
                    if dg_run_index is 0 then
                        set dg_line_removed to dg_line_removed + dg_pending_removed
                        set dg_pending_removed to 0
                    end
                    if dg_run_index is length(dg_new_run) - 1 then
                        set dg_line_removed to dg_line_removed + dg_old_left
                    end
                    append("dg_removed", dg_line_removed)
                    set dg_removed_count to dg_removed_count + dg_line_removed
                    set dg_run_index to dg_run_index + 1
                end
                if length(dg_new_run) is 0 then
                    set dg_pending_removed to dg_pending_removed + dg_old_left
                end
            end
        end
        if dg_pending_removed > 0 then
            set dg_removed_after to dg_pending_removed
            set dg_removed_count to dg_removed_count + dg_pending_removed
            set dg_pending_removed to 0
        end
        give back {statuses: dg_statuses, removed: dg_removed, removed_after: dg_removed_after, added: dg_added, removed_count: dg_removed_count, modified: dg_modified, ok: yes, message: ""}
    end

    to bat_gutter_mark(status, removed_count)
        if removed_count > 0 then
            if status is "added" then
                give back "+"
            end
            if status is "modified" then
                give back "~"
            end
            give back "-"
        end
        if status is "added" then
            give back "+"
        end
        if status is "modified" then
            give back "~"
        end
        if status is "removed" then
            give back "-"
        end
        give back " "
    end

    to bat_gutter_style(status)
        if status is "added" then
            give back "added"
        end
        if status is "modified" then
            give back "modified"
        end
        if status is "removed" then
            give back "removed"
        end
        give back "muted"
    end

    // ---- app-git text store and baseline loading ----------------------------

    to bat_appgit_paths(root)
        give back {objects: to_text(path.join(root, ".app-git-objects")), refs: to_text(path.join(root, ".app-git-refs")), head: to_text(path.join(root, ".app-git-head"))}
    end

    to bat_read_capped(read_path, max_bytes, label)
        set rc_label to bat_text(label)
        try
            set rc_content to files.read(read_path)
        catch error of Error rc_problem
            give back {ok: no, content: "", too_large: no, message: "cannot read " + rc_label + ": " + bat_text(rc_problem.message)}
        end
        set rc_size to bat_byte_size(rc_content)
        if max_bytes > 0 and rc_size > max_bytes then
            give back {ok: no, content: "", too_large: yes, message: rc_label + " is " + to_text(rc_size) + " bytes, above the " + to_text(max_bytes) + " byte limit"}
        end
        give back {ok: yes, content: rc_content, too_large: no, message: ""}
    end

    to bat_appgit_object_in(content, object_id)
        for each ag_line in text.split(bat_text(content), "\n")
            if text.trim(ag_line) is not "" then
                set ag_space to text.index_of(ag_line, " ")
                if ag_space is not nothing then
                    set ag_id to text.slice(ag_line, 0, ag_space)
                    if ag_id is object_id then
                        try
                            give back json.parse(text.slice(ag_line, ag_space + 1, length(ag_line) - ag_space - 1))
                        catch error
                            give back nothing
                        end
                    end
                end
            end
        end
        give back nothing
    end

    to bat_appgit_object_limited(root, object_id, max_bytes)
        set ag_paths to bat_appgit_paths(root)
        if not files.exists(ag_paths.objects) then
            give back nothing
        end
        set ag_read to bat_read_capped(ag_paths.objects, max_bytes, "git object store")
        if ag_read.ok is no then
            give back nothing
        end
        give back bat_appgit_object_in(ag_read.content, object_id)
    end

    to bat_appgit_object(root, object_id)
        give back bat_appgit_object_limited(root, object_id, DEFAULT_MAX_BYTES)
    end

    to bat_appgit_head_id_in(head_content, refs_content)
        set ah_target to text.trim(bat_text(head_content))
        if ah_target is "" then
            give back nothing
        end
        if not text.starts_with(ah_target, "refs/") then
            give back ah_target
        end
        try
            set ah_refs to json.parse(bat_text(refs_content))
            if not is_list(ah_refs) then
                give back nothing
            end
            for each ah_ref in ah_refs
                if is_record(ah_ref) then
                    if is_text(ah_ref.name) and is_text(ah_ref.id) then
                        if ah_ref.name is ah_target then
                            give back ah_ref.id
                        end
                    end
                end
            end
        catch error
            give back nothing
        end
        give back nothing
    end

    to bat_appgit_head_id_limited(root, max_bytes)
        set ah_paths to bat_appgit_paths(root)
        set ah_head to bat_read_capped(ah_paths.head, max_bytes, "git head")
        if ah_head.ok is no then
            give back nothing
        end
        set ah_target to text.trim(ah_head.content)
        if ah_target is "" then
            give back nothing
        end
        if not text.starts_with(ah_target, "refs/") then
            give back ah_target
        end
        set ah_refs to bat_read_capped(ah_paths.refs, max_bytes, "git refs")
        if ah_refs.ok is no then
            give back nothing
        end
        give back bat_appgit_head_id_in(ah_head.content, ah_refs.content)
    end

    to bat_appgit_head_id(root)
        give back bat_appgit_head_id_limited(root, DEFAULT_MAX_BYTES)
    end

    to bat_relative_to(root, file_path)
        set rr_root to to_text(path.resolve(root))
        set rr_file to to_text(path.resolve(file_path))
        if rr_file is rr_root then
            give back ""
        end
        set rr_prefix to rr_root
        if not text.ends_with(rr_prefix, "/") then
            set rr_prefix to rr_prefix + "/"
        end
        if text.starts_with(rr_file, rr_prefix) then
            give back text.slice(rr_file, length(rr_prefix), length(rr_file) - length(rr_prefix))
        end
        give back nothing
    end

    to bat_appgit_lookup_in(content, tree_id, parts, index)
        if not is_text(tree_id) or not is_list(parts) then
            give back nothing
        end
        if index >= MAX_APPGIT_DEPTH then
            give back nothing
        end
        set al_object to bat_appgit_object_in(content, tree_id)
        if al_object is nothing then
            give back nothing
        end
        if not is_record(al_object) then
            give back nothing
        end
        if index >= length(parts) then
            if al_object.type is "blob" and is_text(al_object.content) then
                give back al_object.content
            end
            give back nothing
        end
        if not is_list(al_object.entries) then
            give back nothing
        end
        for each al_entry in al_object.entries
            if is_record(al_entry) then
                if is_text(al_entry.name) and is_text(al_entry.id) then
                    if al_entry.name is parts[index] then
                        if index is length(parts) - 1 then
                            if al_entry.mode is "40000" or al_entry.mode is "040000" then
                                give back nothing
                            end
                            set al_blob to bat_appgit_object_in(content, al_entry.id)
                            if al_blob is not nothing then
                                if is_record(al_blob) then
                                    if al_blob.type is "blob" and is_text(al_blob.content) then
                                        give back al_blob.content
                                    end
                                end
                            end
                            give back nothing
                        end
                        give back bat_appgit_lookup_in(content, al_entry.id, parts, index + 1)
                    end
                end
            end
        end
        give back nothing
    end

    to bat_appgit_lookup_limited(root, tree_id, parts, index, max_bytes)
        set al_paths to bat_appgit_paths(root)
        if not files.exists(al_paths.objects) then
            give back nothing
        end
        set al_read to bat_read_capped(al_paths.objects, max_bytes, "git object store")
        if al_read.ok is no then
            give back nothing
        end
        give back bat_appgit_lookup_in(al_read.content, tree_id, parts, index)
    end

    to bat_appgit_lookup(root, tree_id, parts, index)
        give back bat_appgit_lookup_limited(root, tree_id, parts, index, DEFAULT_MAX_BYTES)
    end

    to bat_appgit_baseline_limited(root, file_path, max_bytes)
        set ab_relative to bat_relative_to(root, file_path)
        if ab_relative is nothing or ab_relative is "" then
            give back {ok: no, content: "", message: "file is outside the repository"}
        end
        set ab_head to bat_appgit_head_id_limited(root, max_bytes)
        if ab_head is nothing then
            give back {ok: no, content: "", message: "repository has no HEAD commit"}
        end
        set ab_paths to bat_appgit_paths(root)
        set ab_store to bat_read_capped(ab_paths.objects, max_bytes, "git object store")
        if ab_store.ok is no then
            give back {ok: no, content: "", message: ab_store.message}
        end
        set ab_commit to bat_appgit_object_in(ab_store.content, ab_head)
        set ab_bad_commit to no
        if ab_commit is nothing then
            set ab_bad_commit to yes
        else if not is_record(ab_commit) then
            set ab_bad_commit to yes
        else if ab_commit.type is not "commit" then
            set ab_bad_commit to yes
        end
        if ab_bad_commit is yes then
            give back {ok: no, content: "", message: "cannot read HEAD commit"}
        end
        if not is_text(ab_commit.tree) then
            give back {ok: no, content: "", message: "cannot read HEAD commit"}
        end
        set ab_parts to text.split(ab_relative, "/")
        set ab_content to bat_appgit_lookup_in(ab_store.content, ab_commit.tree, ab_parts, 0)
        if ab_content is nothing then
            give back {ok: no, content: "", message: "file is not tracked at HEAD"}
        end
        give back {ok: yes, content: ab_content, message: ""}
    end

    to bat_appgit_baseline(root, file_path)
        give back bat_appgit_baseline_limited(root, file_path, DEFAULT_MAX_BYTES)
    end

    to bat_find_git_root(file_path)
        set fg_current to to_text(path.resolve(file_path))
        set fg_depth to 0
        while fg_current is not nothing and fg_depth < MAX_WALK
            set fg_appgit to path.join(fg_current, ".app-git-objects")
            if files.exists(fg_appgit) then
                give back {ok: yes, root: fg_current, kind: "app-git", message: ""}
            end
            set fg_git to path.join(fg_current, ".git")
            if files.exists(fg_git) then
                give back {ok: yes, root: fg_current, kind: "git", message: ""}
            end
            set fg_next to path.parent(fg_current)
            if fg_next is nothing or fg_next is fg_current then
                give back {ok: no, root: "", kind: "", message: "no git repository found"}
            end
            set fg_current to fg_next
            set fg_depth to fg_depth + 1
        end
        give back {ok: no, root: "", kind: "", message: "no git repository found"}
    end

    to bat_load_baseline(file_path, options)
        if options.diff_base is not nothing then
            set lb_base to bat_read_capped(options.diff_base, options.max_bytes, "diff base")
            if lb_base.ok is no then
                give back {ok: no, content: "", source: "diff-base", message: lb_base.message}
            end
            give back {ok: yes, content: lb_base.content, source: "diff-base", message: ""}
        end
        if options.git is no then
            give back {ok: no, content: "", source: "", message: "git gutter disabled"}
        end
        if file_path is "-" then
            give back {ok: no, content: "", source: "", message: "stdin has no git baseline"}
        end
        set lb_root to bat_find_git_root(file_path)
        if lb_root.ok is no then
            give back {ok: no, content: "", source: "", message: lb_root.message}
        end
        if lb_root.kind is "app-git" then
            set lb_appgit to bat_appgit_baseline_limited(lb_root.root, file_path, options.max_bytes)
            if lb_appgit.ok is yes then
                give back {ok: yes, content: lb_appgit.content, source: "app-git", message: ""}
            end
            give back {ok: no, content: "", source: "app-git", message: lb_appgit.message}
        end
        give back {ok: no, content: "", source: "git", message: "standard Git objects need a binary/zlib reader"}
    end

    to bat_needs_baseline(options)
        give back options.style_changes is yes
    end

    // ---- Syntax highlighter -------------------------------------------------

    to bat_find_block_start(line, index, language)
        for each fb_block in language.blocks
            if bat_starts_at(line, index, fb_block.open) then
                give back fb_block
            end
        end
        give back nothing
    end

    to bat_match_line_comment(line, index, language)
        for each ml_prefix in language.line_comments
            if bat_starts_at(line, index, ml_prefix) then
                give back ml_prefix
            end
        end
        give back nothing
    end

    to bat_bytes_find_block_start(data, index, language)
        for each bfb_block in language.blocks
            if bat_bytes_starts_at(data, index, bfb_block.open) then
                give back bfb_block
            end
        end
        give back nothing
    end

    to bat_bytes_match_line_comment(data, index, language)
        for each bml_prefix in language.line_comments
            if bat_bytes_starts_at(data, index, bml_prefix) then
                give back bml_prefix
            end
        end
        give back nothing
    end

    to bat_bytes_next_nonspace(data, index)
        set bnn_at to index
        while bnn_at < length(data)
            set bnn_ch to bat_bytes_char(data, bnn_at)
            if bnn_ch is not " " and bnn_ch is not "\t" then
                give back bnn_ch
            end
            set bnn_at to bnn_at + 1
        end
        give back ""
    end

    to bat_scan_string_bytes(data, index, quote)
        set bss_start to index
        set bss_at to index + 1
        set bss_escaped to no
        while bss_at < length(data)
            set bss_ch to bat_bytes_char(data, bss_at)
            if bss_escaped is yes then
                set bss_escaped to no
            else if bss_ch is "\\" then
                set bss_escaped to yes
            else if bss_ch is quote then
                set bss_at to bss_at + 1
                give back {text: bat_bytes_text(data, bss_start, bss_at), index: bss_at}
            end
            set bss_at to bss_at + 1
        end
        give back {text: bat_bytes_text(data, bss_start, length(data)), index: length(data)}
    end

    to bat_classify_word(word, language, next_char)
        if bat_contains_ci(language.keywords, word) then
            give back "keyword"
        end
        if bat_contains_ci(language.constants, word) then
            give back "constant"
        end
        if bat_contains_ci(language.types, word) then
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

    to bat_key_language(language)
        give back language.name is "YAML" or language.name is "TOML" or language.name is "INI" or language.name is "CSS" or language.name is "SCSS" or language.name is "JSON"
    end

    to bat_next_nonspace(line, index)
        set nn_at to index
        while nn_at < length(line)
            set nn_ch to text.slice(line, nn_at, 1)
            if nn_ch is not " " and nn_ch is not "\t" then
                give back nn_ch
            end
            set nn_at to nn_at + 1
        end
        give back ""
    end

    to bat_scan_string(line, index, quote)
        set ss_start to index
        set ss_at to index + 1
        set ss_escaped to no
        while ss_at < length(line)
            set ss_ch to text.slice(line, ss_at, 1)
            if ss_escaped is yes then
                set ss_escaped to no
            else if ss_ch is "\\" then
                set ss_escaped to yes
            else if ss_ch is quote then
                set ss_at to ss_at + 1
                give back {text: text.slice(line, ss_start, ss_at - ss_start), index: ss_at}
            end
            set ss_at to ss_at + 1
        end
        give back {text: text.slice(line, ss_start, length(line) - ss_start), index: length(line)}
    end

    to bat_highlight_generic(line, language, state)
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
                set hg_pos to bat_bytes_find_after(hg_data, hg_at, hg_close)
                if hg_pos is nothing then
                    append("hg_tokens", {text: bat_bytes_text(hg_data, hg_at, hg_size), style: "string"})
                    set hg_at to hg_size
                else
                    set hg_end to hg_pos + bat_byte_size(hg_close)
                    append("hg_tokens", {text: bat_bytes_text(hg_data, hg_at, hg_end), style: "string"})
                    set hg_at to hg_end
                    set hg_state.quote to nothing
                end
            else if hg_state.block is not nothing then
                set hg_close to hg_state.block.close
                set hg_pos to bat_bytes_find_after(hg_data, hg_at, hg_close)
                if hg_pos is nothing then
                    append("hg_tokens", {text: bat_bytes_text(hg_data, hg_at, hg_size), style: "comment"})
                    set hg_at to hg_size
                else
                    set hg_end to hg_pos + bat_byte_size(hg_close)
                    append("hg_tokens", {text: bat_bytes_text(hg_data, hg_at, hg_end), style: "comment"})
                    set hg_at to hg_end
                    set hg_state.block to nothing
                end
            else
                set hg_ch to bat_bytes_char(hg_data, hg_at)
                set hg_line_hit to no
                for each hg_lp in hg_line_prefixes
                    if bat_bytes_starts_pre(hg_data, hg_at, hg_lp) then
                        set hg_line_hit to yes
                        break
                    end
                end
                if hg_line_hit is yes then
                    append("hg_tokens", {text: bat_bytes_text(hg_data, hg_at, hg_size), style: "comment"})
                    set hg_at to hg_size
                else
                    set hg_block_entry to nothing
                    for each hg_bp in hg_block_entries
                        if bat_bytes_starts_pre(hg_data, hg_at, hg_bp.open) then
                            set hg_block_entry to hg_bp
                            break
                        end
                    end
                    if hg_block_entry is not nothing then
                        set hg_block to hg_block_entry.block
                        set hg_pos to bat_bytes_find_pre(hg_data, hg_at + length(hg_block_entry.open), hg_block_entry.close)
                        if hg_pos is nothing then
                            append("hg_tokens", {text: bat_bytes_text(hg_data, hg_at, hg_size), style: "comment"})
                            set hg_state.block to hg_block
                            set hg_at to hg_size
                        else
                            set hg_end to hg_pos + length(hg_block_entry.close)
                            append("hg_tokens", {text: bat_bytes_text(hg_data, hg_at, hg_end), style: "comment"})
                            set hg_at to hg_end
                        end
                    else if (hg_ch is "\"" or hg_ch is "'") and (bat_bytes_starts_pre(hg_data, hg_at, hg_triple_double) or bat_bytes_starts_pre(hg_data, hg_at, hg_triple_single)) then
                        set hg_delim_bytes to hg_triple_single
                        if hg_ch is "\"" then
                            set hg_delim_bytes to hg_triple_double
                        end
                        set hg_delim to bat_bytes_text(hg_data, hg_at, hg_at + 3)
                        set hg_pos to bat_bytes_find_pre(hg_data, hg_at + 3, hg_delim_bytes)
                        if hg_pos is nothing then
                            append("hg_tokens", {text: bat_bytes_text(hg_data, hg_at, hg_size), style: "string"})
                            set hg_state.quote to hg_delim
                            set hg_at to hg_size
                        else
                            set hg_end to hg_pos + 3
                            append("hg_tokens", {text: bat_bytes_text(hg_data, hg_at, hg_end), style: "string"})
                            set hg_at to hg_end
                        end
                    else if hg_ch is "\"" or hg_ch is "'" or hg_ch is "`" then
                        set hg_string to bat_scan_string_bytes(hg_data, hg_at, hg_ch)
                        set hg_style to "string"
                        if language.name is "JSON" then
                            set hg_after to bat_bytes_next_nonspace(hg_data, hg_string.index)
                            if hg_after is ":" then
                                set hg_style to "attribute"
                            end
                        end
                        append("hg_tokens", {text: hg_string.text, style: hg_style})
                        set hg_at to hg_string.index
                    else if bat_is_digit(hg_ch) then
                        set hg_j to hg_at + 1
                        while hg_j < hg_size
                            set hg_dch to bat_bytes_char(hg_data, hg_j)
                            if bat_is_ident_char(hg_dch) or hg_dch is "." or hg_dch is "+" or hg_dch is "-" then
                                set hg_j to hg_j + 1
                            else
                                break
                            end
                        end
                        append("hg_tokens", {text: bat_bytes_text(hg_data, hg_at, hg_j), style: "number"})
                        set hg_at to hg_j
                    else if bat_is_ident_start(hg_ch) then
                        set hg_j to hg_at + 1
                        while hg_j < hg_size
                            if bat_is_ident_char(bat_bytes_char(hg_data, hg_j)) then
                                set hg_j to hg_j + 1
                            else
                                break
                            end
                        end
                        set hg_word to bat_bytes_text(hg_data, hg_at, hg_j)
                        set hg_next to bat_bytes_next_nonspace(hg_data, hg_j)
                        set hg_style to bat_classify_word(hg_word, language, hg_next)
                        if bat_key_language(language) is yes then
                            if hg_next is ":" or hg_next is "=" then
                                set hg_style to "attribute"
                            end
                        end
                        append("hg_tokens", {text: hg_word, style: hg_style})
                        set hg_at to hg_j
                    else if bat_is_operator(hg_ch) then
                        append("hg_tokens", {text: hg_ch, style: "operator"})
                        set hg_at to hg_at + 1
                    else if bat_is_punctuation(hg_ch) then
                        append("hg_tokens", {text: hg_ch, style: "punctuation"})
                        set hg_at to hg_at + 1
                    else if hg_ch is " " or hg_ch is "\t" then
                        set hg_j to hg_at + 1
                        while hg_j < hg_size
                            set hg_ws to bat_bytes_char(hg_data, hg_j)
                            if hg_ws is " " or hg_ws is "\t" then
                                set hg_j to hg_j + 1
                            else
                                break
                            end
                        end
                        append("hg_tokens", {text: bat_bytes_text(hg_data, hg_at, hg_j), style: "plain"})
                        set hg_at to hg_j
                    else
                        append("hg_tokens", {text: hg_ch, style: "plain"})
                        set hg_at to hg_at + 1
                    end
                end
            end
        end
        give back {tokens: hg_tokens, state: hg_state}
    end

    to bat_markdown_heading(trimmed)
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

    to bat_highlight_markdown(line, state)
        set hm_tokens to []
        set hm_trimmed to text.trim(line)
        if bat_markdown_heading(hm_trimmed) is yes then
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
            set hm_ch to bat_bytes_char(hm_data, hm_at)
            if hm_ch is "`" then
                set hm_pos to bat_bytes_find_pre(hm_data, hm_at + 1, hm_tick)
                if hm_pos is nothing then
                    append("hm_tokens", {text: bat_bytes_text(hm_data, hm_at, hm_size), style: "code"})
                    set hm_at to hm_size
                else
                    set hm_end to hm_pos + 1
                    append("hm_tokens", {text: bat_bytes_text(hm_data, hm_at, hm_end), style: "code"})
                    set hm_at to hm_end
                end
            else if hm_ch is "[" then
                if hm_no_link is yes then
                    append("hm_tokens", {text: hm_ch, style: "plain"})
                    set hm_at to hm_at + 1
                else
                    set hm_close to bat_bytes_find_pre(hm_data, hm_at, hm_link_mid)
                    if hm_close is not nothing then
                        set hm_end_pos to bat_bytes_find_pre(hm_data, hm_close + 2, hm_link_end)
                        if hm_end_pos is not nothing then
                            set hm_end to hm_end_pos + 1
                            append("hm_tokens", {text: bat_bytes_text(hm_data, hm_at, hm_end), style: "link"})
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
                    set hm_scan to bat_bytes_char(hm_data, hm_j)
                    if hm_scan is "`" or hm_scan is "[" then
                        break
                    end
                    set hm_j to hm_j + 1
                end
                if hm_j is hm_at then
                    set hm_j to hm_at + 1
                end
                append("hm_tokens", {text: bat_bytes_text(hm_data, hm_at, hm_j), style: "plain"})
                set hm_at to hm_j
            end
        end
        give back {tokens: hm_tokens, state: state}
    end

    to bat_highlight_tag_bytes(data, index)
        set ht_tokens to []
        set ht_at to index
        append("ht_tokens", {text: "<", style: "punctuation"})
        set ht_at to ht_at + 1
        if ht_at < length(data) then
            set ht_mark to bat_bytes_char(data, ht_at)
            if ht_mark is "/" or ht_mark is "!" or ht_mark is "?" then
                append("ht_tokens", {text: ht_mark, style: "punctuation"})
                set ht_at to ht_at + 1
            end
        end
        set ht_seen_name to no
        while ht_at < length(data)
            set ht_ch to bat_bytes_char(data, ht_at)
            if ht_ch is ">" then
                append("ht_tokens", {text: ">", style: "punctuation"})
                set ht_at to ht_at + 1
                give back {tokens: ht_tokens, index: ht_at}
            else if ht_ch is "\"" or ht_ch is "'" then
                set ht_string to bat_scan_string_bytes(data, ht_at, ht_ch)
                append("ht_tokens", {text: ht_string.text, style: "string"})
                set ht_at to ht_string.index
            else if bat_is_ident_start(ht_ch) then
                set ht_j to ht_at + 1
                set ht_scanning to yes
                while ht_scanning is yes
                    if ht_j >= length(data) then
                        set ht_scanning to no
                    else if not bat_is_ident_char(bat_bytes_char(data, ht_j)) then
                        set ht_scanning to no
                    else
                        set ht_j to ht_j + 1
                    end
                end
                set ht_word to bat_bytes_text(data, ht_at, ht_j)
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
                    set ht_ws to bat_bytes_char(data, ht_j)
                    if ht_ws is " " or ht_ws is "\t" then
                        set ht_j to ht_j + 1
                    else
                        break
                    end
                end
                append("ht_tokens", {text: bat_bytes_text(data, ht_at, ht_j), style: "plain"})
                set ht_at to ht_j
            else
                append("ht_tokens", {text: ht_ch, style: "punctuation"})
                set ht_at to ht_at + 1
            end
        end
        give back {tokens: ht_tokens, index: ht_at}
    end

    to bat_highlight_tag(line, index)
        give back bat_highlight_tag_bytes(bytes.from_text(line), index)
    end

    to bat_highlight_tag_line(line, language, state)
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
                set hl_pos to bat_bytes_find_after(hl_data, hl_at, hl_close)
                if hl_pos is nothing then
                    append("hl_tokens", {text: bat_bytes_text(hl_data, hl_at, hl_size), style: "comment"})
                    set hl_at to hl_size
                else
                    set hl_end to hl_pos + bat_byte_size(hl_close)
                    append("hl_tokens", {text: bat_bytes_text(hl_data, hl_at, hl_end), style: "comment"})
                    set hl_at to hl_end
                    set hl_state.block to nothing
                end
            else if bat_bytes_starts_pre(hl_data, hl_at, hl_comment_open) then
                set hl_pos to bat_bytes_find_pre(hl_data, hl_at + 4, hl_comment_close)
                if hl_pos is nothing then
                    append("hl_tokens", {text: bat_bytes_text(hl_data, hl_at, hl_size), style: "comment"})
                    set hl_state.block to bat_block("<!--", "-->")
                    set hl_at to hl_size
                else
                    set hl_end to hl_pos + 3
                    append("hl_tokens", {text: bat_bytes_text(hl_data, hl_at, hl_end), style: "comment"})
                    set hl_at to hl_end
                end
            else if bat_bytes_char(hl_data, hl_at) is "<" then
                set hl_tag to bat_highlight_tag_bytes(hl_data, hl_at)
                for each hl_token in hl_tag.tokens
                    append("hl_tokens", hl_token)
                end
                set hl_at to hl_tag.index
            else if bat_bytes_char(hl_data, hl_at) is "&" then
                if hl_no_entity is yes then
                    append("hl_tokens", {text: "&", style: "constant"})
                    set hl_at to hl_at + 1
                else
                    set hl_pos to bat_bytes_find_pre(hl_data, hl_at, hl_semicolon)
                    if hl_pos is nothing then
                        set hl_no_entity to yes
                        append("hl_tokens", {text: "&", style: "constant"})
                        set hl_at to hl_at + 1
                    else
                        set hl_end to hl_pos + 1
                        append("hl_tokens", {text: bat_bytes_text(hl_data, hl_at, hl_end), style: "constant"})
                        set hl_at to hl_end
                    end
                end
            else
                set hl_j to hl_at
                while hl_j < hl_size
                    set hl_ch to bat_bytes_char(hl_data, hl_j)
                    if hl_ch is "<" or hl_ch is "&" then
                        break
                    end
                    set hl_j to hl_j + 1
                end
                if hl_j is hl_at then
                    set hl_j to hl_at + 1
                end
                append("hl_tokens", {text: bat_bytes_text(hl_data, hl_at, hl_j), style: "plain"})
                set hl_at to hl_j
            end
        end
        give back {tokens: hl_tokens, state: hl_state}
    end

    to bat_initial_highlight_state()
        give back {block: nothing, quote: nothing}
    end

    to bat_highlight_line(line, language, state)
        if language is nothing then
            give back {tokens: [{text: line, style: "plain"}], state: state}
        end
        if language.name is "Markdown" then
            give back bat_highlight_markdown(line, state)
        end
        if language.name is "HTML" or language.name is "XML" then
            give back bat_highlight_tag_line(line, language, state)
        end
        give back bat_highlight_generic(line, language, state)
    end

    // ---- Sanitising and rendering -------------------------------------------

    to bat_expand_tabs(value, tab_size)
        set et_text to bat_text(value)
        set et_size to tab_size
        if et_size < 1 then
            set et_size to 1
        end
        if et_size > MAX_TABS then
            set et_size to MAX_TABS
        end
        set et_out to ""
        set et_column to 0
        set et_index to 0
        while et_index < length(et_text)
            set et_char to text.slice(et_text, et_index, 1)
            if et_char is "\t" then
                set et_spaces to et_size - et_column % et_size
                set et_out to et_out + bat_repeat_space(et_spaces)
                set et_column to et_column + et_spaces
            else
                set et_out to et_out + et_char
                set et_column to et_column + 1
            end
            set et_index to et_index + 1
        end
        give back et_out
    end

    to bat_render_tokens(tokens, theme, profile)
        set rt_out to ""
        for each rt_token in tokens
            if profile is "none" or rt_token.style is "plain" or rt_token.style is "" then
                set rt_out to rt_out + rt_token.text
            else
                set rt_out to rt_out + bat_ansi(bat_theme_style(theme, rt_token.style), profile) + rt_token.text + RESET
            end
        end
        give back rt_out
    end

    to bat_prefix(number, options, gutter_status, removed_count, number_width, theme, profile)
        set pr_out to ""
        if options.style_changes is yes then
            set pr_mark to bat_gutter_mark(gutter_status, removed_count)
            if profile is "none" then
                set pr_out to pr_out + pr_mark + " "
            else
                set pr_out to pr_out + bat_ansi(bat_theme_style(theme, bat_gutter_style(gutter_status)), profile) + pr_mark + RESET + " "
            end
        end
        if options.style_number is yes then
            set pr_label to text.align(to_text(number), number_width, "right")
            if profile is "none" then
                set pr_out to pr_out + pr_label + " "
            else
                set pr_out to pr_out + bat_ansi(bat_theme_style(theme, "muted"), profile) + pr_label + RESET + " "
            end
        end
        give back pr_out
    end

    to bat_render_file(file, options, language, theme, profile, baseline)
        set rf_lines to bat_split_lines(file.content)
        set rf_ranges to options.ranges
        set rf_selected to bat_select_lines(rf_lines, rf_ranges)
        set rf_gutter to nothing
        if options.style_changes is yes and baseline.ok is yes then
            set rf_gutter to bat_diff_gutter(bat_split_lines(baseline.content), rf_lines)
        end
        set rf_max_number to 1
        if length(rf_selected) > 0 then
            set rf_max_number to rf_selected[length(rf_selected) - 1].number
        end
        set rf_number_width to length(to_text(rf_max_number))
        if rf_number_width < 3 then
            set rf_number_width to 3
        end
        set rf_out to []
        set rf_state to bat_initial_highlight_state()
        set rf_last_number to length(rf_lines)
        if length(rf_ranges) > 0 then
            set rf_last_number to 0
            for each rf_range in rf_ranges
                if rf_range.finish > rf_last_number then
                    set rf_last_number to rf_range.finish
                end
            end
            if rf_last_number > length(rf_lines) then
                set rf_last_number to length(rf_lines)
            end
        end
        set rf_index to 0
        while rf_index < length(rf_lines)
            set rf_number to rf_index + 1
            if rf_number > rf_last_number then
                set rf_index to length(rf_lines)
            else if bat_in_ranges(rf_number, rf_ranges) is yes then
                set rf_expanded to bat_expand_tabs(bat_sanitize(rf_lines[rf_index]), options.tabs)
                set rf_highlighted to bat_highlight_line(rf_expanded, language, rf_state)
                set rf_state to rf_highlighted.state
                set rf_status to "same"
                set rf_removed to 0
                if rf_gutter is not nothing then
                    if rf_index < length(rf_gutter.statuses) then
                        set rf_status to rf_gutter.statuses[rf_index]
                        set rf_removed to rf_gutter.removed[rf_index]
                    end
                end
                set rf_prefix to ""
                if options.style_changes is yes or options.style_number is yes then
                    set rf_prefix to bat_prefix(rf_number, options, rf_status, rf_removed, rf_number_width, theme, profile)
                end
                set rf_body to bat_render_tokens(rf_highlighted.tokens, theme, profile)
                set rf_is_highlight to bat_contains(options.highlight_lines, rf_number)
                if rf_is_highlight is yes and profile is not "none" then
                    set rf_body to "\u001b[7m" + rf_body + RESET
                end
                append("rf_out", rf_prefix + rf_body)
                set rf_index to rf_index + 1
            else
                set rf_scanned to bat_highlight_line(rf_lines[rf_index], language, rf_state)
                set rf_state to rf_scanned.state
                set rf_index to rf_index + 1
            end
        end
        give back {ok: yes, lines: rf_out, count: length(rf_selected), message: ""}
    end

    to bat_pages(lines, rows)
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

    to bat_run_pager(lines, rows)
        set rp_pages to bat_pages(lines, rows)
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
                if text.lowercase(text.trim(rp_answer)) is "q" then
                    set rp_index to length(rp_pages)
                end
            end
        end
        give back nothing
    end

    // ---- Binary files and bounded loading -----------------------------------

    to bat_bmp_header(mk_bytes)
        if length(mk_bytes) < 14 then
            give back no
        end
        if mk_bytes[0] is not 66 or mk_bytes[1] is not 77 then
            give back no
        end
        if mk_bytes[6] is not 0 or mk_bytes[7] is not 0 then
            give back no
        end
        if length(mk_bytes) >= 18 then
            set bmp_dib to mk_bytes[14] + mk_bytes[15] * 256 + mk_bytes[16] * 65536 + mk_bytes[17] * 16777216
            if bmp_dib < 12 or bmp_dib > 124 then
                give back no
            end
        end
        give back yes
    end

    to bat_magic_kind(content)
        set mk_text to bat_text(content)
        if text.starts_with(mk_text, "%PDF-") then
            give back "PDF"
        end
        if text.starts_with(mk_text, "GIF87a") or text.starts_with(mk_text, "GIF89a") then
            give back "GIF"
        end
        if text.starts_with(mk_text, "\u007fELF") then
            give back "ELF"
        end
        if text.starts_with(mk_text, "PK\u0003\u0004") then
            give back "ZIP"
        end
        if text.starts_with(mk_text, "BM") then
            set mk_bytes to bytes.from_text(mk_text)
            if bat_bmp_header(mk_bytes) is yes then
                give back "BMP"
            end
        end
        if text.starts_with(mk_text, "II*\u0000") or text.starts_with(mk_text, "MM\u0000*") then
            give back "TIFF"
        end
        if text.starts_with(mk_text, "RIFF") and bat_slice(mk_text, 8, 4) is "WEBP" then
            give back "WebP"
        end
        if text.starts_with(mk_text, "SQLite format 3") then
            give back "SQLite"
        end
        if text.starts_with(mk_text, "Rar!\u001a\u0007") then
            give back "RAR"
        end
        if text.starts_with(mk_text, "BZh") then
            if length(mk_text) >= 4 then
                if text.contains("123456789", text.slice(mk_text, 3, 1)) then
                    give back "bzip2"
                end
            end
        end
        give back ""
    end

    to bat_binary_check(content)
        set bc_text to bat_text(content)
        set bc_bytes to bytes.from_text(bc_text)
        set bc_size to length(bc_bytes)
        set bc_magic to bat_magic_kind(bc_text)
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
        if bc_magic is not "" then
            give back {binary: yes, size: bc_size, controls: bc_control, reason: bc_magic}
        end
        if text.contains(bc_text, NUL) then
            give back {binary: yes, size: bc_size, controls: bc_size, reason: "NUL byte"}
        end
        if bc_size > 0 and bc_control * 20 > bc_size then
            give back {binary: yes, size: bc_size, controls: bc_control, reason: "control characters"}
        end
        give back {binary: no, size: bc_size, controls: bc_control, reason: ""}
    end

    to bat_binary_summary(file_path, check)
        set bs_size to check.size
        set bs_kind to check.reason
        if bs_kind is "" then
            set bs_kind to "binary data"
        end
        give back "Binary file " + bat_sanitize(file_path) + " (" + to_text(bs_size) + " bytes, " + bs_kind + ") not shown; use --force-text to display it"
    end

    to bat_load_input(file_path, options)
        if file_path is not "-" then
            if files.exists(file_path) is no then
                give back {ok: no, path: file_path, content: "", lines: [], size: 0, binary: no, too_large: no, message: "no such file: " + bat_sanitize(file_path)}
            end
        end
        set li_content to ""
        try
            if file_path is "-" then
                set li_content to files.read("/dev/stdin")
            else
                set li_content to files.read(file_path)
            end
        catch error of Error li_problem
            set li_problem_text to text.lowercase(bat_text(li_problem.message))
            if text.contains(li_problem_text, "utf-8") or text.contains(li_problem_text, "utf8") then
                give back {ok: no, path: file_path, content: "", lines: [], size: 0, binary: yes, too_large: no, message: "binary file " + bat_sanitize(file_path) + " is not valid UTF-8 and was not shown"}
            end
            give back {ok: no, path: file_path, content: "", lines: [], size: 0, binary: no, too_large: no, message: "cannot read " + bat_sanitize(file_path) + ": " + bat_sanitize(li_problem.message)}
        end
        set li_check to bat_binary_check(li_content)
        if li_check.binary is yes and options.force_text is no then
            give back {ok: no, path: file_path, content: "", lines: [], size: li_check.size, binary: yes, too_large: no, message: bat_binary_summary(file_path, li_check)}
        end
        if options.max_bytes > 0 and li_check.size > options.max_bytes then
            give back {ok: no, path: file_path, content: "", lines: [], size: li_check.size, binary: no, too_large: yes, message: "File " + bat_sanitize(file_path) + " is " + to_text(li_check.size) + " bytes, above the " + to_text(options.max_bytes) + " byte limit; use --max-bytes to raise it"}
        end
        set li_clean to bat_strip_bom(li_content)
        give back {ok: yes, path: file_path, content: li_clean, lines: bat_split_lines(li_clean), size: li_check.size, binary: li_check.binary, too_large: no, message: ""}
    end

    // ---- Incremental stdin rendering ----------------------------------------

    to bat_stream_strip_cr(value)
        set sc_text to bat_text(value)
        if text.ends_with(sc_text, "\r") then
            give back text.slice(sc_text, 0, length(sc_text) - 1)
        end
        give back sc_text
    end

    to bat_stream_new(options, language, theme, profile)
        give back {options: options, language: language, theme: theme, profile: profile, detected: no, number: 0, number_width: 3, highlight: bat_initial_highlight_state(), selected: 0, phase: "probe", probe_lines: [], probe_text: "", probe_bytes: 0, bytes: 0, binary: no, summary: ""}
    end

    to bat_stream_render_line(state, raw_line)
        set sr_line to bat_stream_strip_cr(raw_line)
        set sr_number to state.number + 1
        set state.number to sr_number
        set sr_width to length(to_text(sr_number))
        if sr_width < 3 then
            set sr_width to 3
        end
        set state.number_width to sr_width
        set state.bytes to state.bytes + bat_byte_size(sr_line) + 1
        if state.detected is no then
            if state.language is nothing then
                if state.options.language is not nothing then
                    set state.language to bat_language_by_name(state.options.language)
                else
                    set sr_detected to bat_language_for_path("-", sr_line)
                    if sr_detected is not nothing then
                        if sr_detected.name is "Plain Text" then
                            set sr_detected to nothing
                        end
                    end
                    set state.language to sr_detected
                end
            end
            set state.detected to yes
        end
        set sr_expanded to bat_expand_tabs(bat_sanitize(sr_line), state.options.tabs)
        set sr_highlighted to bat_highlight_line(sr_expanded, state.language, state.highlight)
        set state.highlight to sr_highlighted.state
        if bat_in_ranges(sr_number, state.options.ranges) is no then
            give back {emit: no, text: "", state: state}
        end
        set state.selected to state.selected + 1
        set sr_prefix to ""
        if state.options.style_changes is yes or state.options.style_number is yes then
            set sr_prefix to bat_prefix(sr_number, state.options, "same", 0, state.number_width, state.theme, state.profile)
        end
        set sr_body to bat_render_tokens(sr_highlighted.tokens, state.theme, state.profile)
        if bat_contains(state.options.highlight_lines, sr_number) is yes and state.profile is not "none" then
            set sr_body to "\u001b[7m" + sr_body + RESET
        end
        give back {emit: yes, text: sr_prefix + sr_body, state: state}
    end

    to bat_stream_flush_probe(state)
        set fp_texts to []
        for each fp_line in state.probe_lines
            set fp_result to bat_stream_render_line(state, fp_line)
            if fp_result.emit is yes then
                append("fp_texts", fp_result.text)
            end
            set state to fp_result.state
        end
        set state.probe_lines to []
        set state.probe_text to ""
        set state.phase to "stream"
        give back {emit: length(fp_texts) > 0, texts: fp_texts, state: state}
    end

    to bat_stream_invalid_utf8(state)
        set state.binary to yes
        if state.options.force_text is yes then
            set state.summary to "Binary file <stdin> is not valid UTF-8 and cannot be displayed"
        else
            set state.summary to "Binary file <stdin> (invalid UTF-8) not shown; use --force to display it"
        end
        set state.phase to "done"
        give back state
    end

    to bat_stream_binary(state, raw_line)
        set sb_size to state.bytes + bat_byte_size(bat_stream_strip_cr(raw_line)) + 1
        set sb_check to bat_binary_check(raw_line)
        set sb_kind to sb_check.reason
        if sb_kind is "" then
            set sb_kind to "binary data"
        end
        set state.binary to yes
        set state.summary to "Binary file <stdin> (" + to_text(sb_size) + " bytes, " + sb_kind + ") not shown; use --force to display it"
        set state.phase to "done"
        give back state
    end

    to bat_stream_fast_text(state, raw_line)
        if state.profile is not "none" then
            give back no
        end
        if state.options.style_number is yes or state.options.style_changes is yes then
            give back no
        end
        if length(state.options.ranges) > 0 or length(state.options.highlight_lines) > 0 then
            give back no
        end
        if state.language is not nothing then
            if state.language.name is not "Plain Text" then
                give back no
            end
        end
        if text.contains(raw_line, "\t") then
            give back no
        end
        if text.contains(raw_line, "\r") then
            give back no
        end
        if text.contains(raw_line, NUL) then
            give back no
        end
        // Fast-path only pure ASCII text.  Non-ASCII lines fall through to the
        // sanitising/highlighting path so bidi and zero-width controls are
        // still replaced before they reach the terminal.
        if length(bytes.from_text(raw_line)) is not length(raw_line) then
            give back no
        end
        if regex_is_match(raw_line, "[\u0000-\u0008\u000b\u000c\u000e-\u001f\u007f]") is yes then
            give back no
        end
        give back yes
    end

    to bat_stream_feed(state, raw_line)
        if state.phase is "done" then
            give back {emit: no, texts: [], state: state}
        end
        if state.phase is "probe" then
            if state.options.force_text is no then
                set pp_check to bat_binary_check(raw_line)
                if pp_check.binary is yes then
                    set state to bat_stream_binary(state, raw_line)
                    give back {emit: no, texts: [], state: state}
                end
            end
            set state.probe_lines to push(state.probe_lines, bat_stream_strip_cr(raw_line))
            set state.probe_text to state.probe_text + bat_stream_strip_cr(raw_line) + "\n"
            set state.probe_bytes to state.probe_bytes + bat_byte_size(raw_line) + 1
            if state.probe_bytes >= STREAM_PROBE_BYTES then
                give back bat_stream_flush_probe(state)
            end
            give back {emit: no, texts: [], state: state}
        end
        set ff_line to bat_stream_strip_cr(raw_line)
        if state.detected is yes and bat_stream_fast_text(state, ff_line) is yes then
            set state.number to state.number + 1
            set state.bytes to state.bytes + length(ff_line) + 1
            give back {emit: yes, texts: [ff_line], state: state}
        end
        if state.options.force_text is no then
            set ff_check to bat_binary_check(raw_line)
            if ff_check.binary is yes then
                set state to bat_stream_binary(state, raw_line)
                give back {emit: no, texts: [], state: state}
            end
        end
        set ff_result to bat_stream_render_line(state, raw_line)
        set ff_texts to []
        if ff_result.emit is yes then
            append("ff_texts", ff_result.text)
        end
        give back {emit: ff_result.emit, texts: ff_texts, state: ff_result.state}
    end

    to bat_stream_finish(state)
        if state.binary is yes or state.phase is "done" then
            give back {emit: no, texts: [], state: state}
        end
        if state.phase is "probe" then
            give back bat_stream_flush_probe(state)
        end
        give back {emit: no, texts: [], state: state}
    end

    to bat_stream_stdin(options, theme, profile, first_output)
        set si_state to bat_stream_new(options, nothing, theme, profile)
        set si_had_error to no
        if options.style_header is yes then
            if first_output is no then
                console.log("")
            end
            if profile is "none" then
                console.log("File: -")
            else
                console.log(bat_ansi(bat_theme_style(theme, "accent"), profile) + "File: -" + RESET)
            end
        else if first_output is no then
            console.log("")
        end
        set si_blank_run to 0
        set si_done to no
        set si_outer to yes
        while si_outer is yes
            set si_inner to 0
            while si_inner < STREAM_CHUNK and si_done is no
                set si_read_ok to yes
                set si_raw to ""
                set si_read_error to ""
                try
                    set si_raw to input()
                catch error of Error si_problem
                    set si_read_ok to no
                    set si_read_error to text.lowercase(bat_text(si_problem.message))
                end
                if si_read_ok is no then
                    set si_done to yes
                    if text.contains(si_read_error, "utf-8") or text.contains(si_read_error, "utf8") then
                        set si_state to bat_stream_invalid_utf8(si_state)
                        console.error(bat_sanitize(si_state.summary))
                        if options.force_text is yes or options.binary is "refuse" then
                            set si_had_error to yes
                        end
                    else if si_blank_run >= STREAM_EOF_BLANKS then
                        set si_had_error to no
                    else
                        set si_had_error to yes
                    end
                else if si_raw is "" then
                    set si_blank_run to si_blank_run + 1
                    if si_blank_run >= STREAM_EOF_BLANKS then
                        set si_done to yes
                    end
                else
                    set si_flush to 0
                    while si_flush < si_blank_run
                        set si_fed to bat_stream_feed(si_state, "")
                        set si_state to si_fed.state
                        if si_state.binary is yes then
                            console.error(bat_sanitize(si_state.summary))
                            if options.binary is "refuse" then
                                set si_had_error to yes
                            end
                            set si_done to yes
                            set si_flush to si_blank_run
                        else
                            for each si_blank_text in si_fed.texts
                                console.log(si_blank_text)
                            end
                            set si_flush to si_flush + 1
                        end
                    end
                    set si_blank_run to 0
                    if si_done is no then
                        if si_state.phase is "stream" and si_state.detected is yes and bat_stream_fast_text(si_state, si_raw) is yes then
                            set si_state.number to si_state.number + 1
                            set si_state.bytes to si_state.bytes + length(si_raw) + 1
                            console.log(si_raw)
                        else
                            set si_fed to bat_stream_feed(si_state, si_raw)
                            set si_state to si_fed.state
                            if si_state.binary is yes then
                                console.error(bat_sanitize(si_state.summary))
                                if options.binary is "refuse" then
                                    set si_had_error to yes
                                end
                                set si_done to yes
                            else
                                for each si_text in si_fed.texts
                                    console.log(si_text)
                                end
                            end
                        end
                    end
                end
                set si_inner to si_inner + 1
            end
            if si_done is yes then
                set si_outer to no
            end
        end
        if si_state.binary is no then
            set si_finish to bat_stream_finish(si_state)
            set si_state to si_finish.state
            for each si_tail in si_finish.texts
                console.log(si_tail)
            end
        end
        if si_had_error is yes then
            give back {ok: no, status: 1, message: "cannot read standard input", first_output: no, bytes: si_state.bytes, selected: si_state.selected}
        end
        give back {ok: yes, status: 0, message: "", first_output: no, bytes: si_state.bytes, selected: si_state.selected}
    end

    // ---- Command line --------------------------------------------------------

    to bat_default_options()
        give back {help: no, version: no, list_languages: no, list_themes: no, paths: [], language: nothing, ranges: [], highlight_lines: [], theme: "auto", color: "auto", paging: "auto", tabs: DEFAULT_TABS, rows: DEFAULT_ROWS, binary: "summary", max_bytes: DEFAULT_MAX_BYTES, git: yes, diff_base: nothing, tty: "auto", force_text: no, style_explicit: no, style_number: no, style_changes: no, style_header: no, plain: no, errors: []}
    end

    to bat_add_range(options, value)
        for each ar_part in text.split(bat_text(value), ",")
            if text.trim(ar_part) is not "" then
                set ar_parsed to bat_parse_range(ar_part)
                if ar_parsed.ok is yes then
                    set options.ranges to push(options.ranges, {start: ar_parsed.start, finish: ar_parsed.finish})
                else
                    set options.errors to push(options.errors, ar_parsed.message)
                end
            end
        end
        give back options
    end

    to bat_add_highlight(options, value)
        set ah_number to bat_positive_int(value)
        if ah_number is nothing then
            set options.errors to push(options.errors, "invalid highlight line: " + bat_sanitize(bat_text(value)))
        else
            set options.highlight_lines to push(options.highlight_lines, ah_number)
        end
        give back options
    end

    to bat_apply_style(options, style_text)
        set sty_value to text.lowercase(text.trim(bat_text(style_text)))
        if sty_value is "auto" then
            give back options
        end
        set options.style_explicit to yes
        if sty_value is "plain" or sty_value is "none" then
            set options.style_number to no
            set options.style_changes to no
            set options.style_header to no
            give back options
        end
        if sty_value is "full" then
            set options.style_number to yes
            set options.style_changes to yes
            set options.style_header to yes
            give back options
        end
        for each sty_part in text.split(sty_value, ",")
            set sty_name to text.trim(sty_part)
            if sty_name is "numbers" or sty_name is "number" then
                set options.style_number to yes
            else if sty_name is "changes" or sty_name is "change" then
                set options.style_changes to yes
            else if sty_name is "header" then
                set options.style_header to yes
            else if sty_name is "grid" then
                set options.style_changes to yes
            else if sty_name is not "" then
                set options.errors to push(options.errors, "unknown style: " + bat_sanitize(sty_name))
            end
        end
        give back options
    end

    to bat_apply_tty_defaults(options, tty)
        if options.style_explicit is yes then
            give back options
        end
        if tty is yes then
            set options.style_number to yes
            set options.style_changes to yes
            set options.style_header to yes
        else
            set options.style_number to no
            set options.style_changes to no
            set options.style_header to no
        end
        give back options
    end

    to bat_looks_like_path(token)
        set lp_token to bat_text(token)
        if lp_token is "-" then
            give back yes
        end
        if text.starts_with(lp_token, "-") then
            give back no
        end
        if text.contains(lp_token, "/") or text.contains(lp_token, "\\") or text.contains(lp_token, ".") then
            give back yes
        end
        if files.exists(lp_token) then
            give back yes
        end
        give back no
    end

    to bat_parse_args(arguments)
        set pa_options to bat_default_options()
        set pa_index to 0
        set pa_end_options to no
        while pa_index < length(arguments)
            set pa_argument to to_text(arguments[pa_index])
            if pa_end_options is yes then
                set pa_options.paths to push(pa_options.paths, pa_argument)
                set pa_index to pa_index + 1
            else if pa_argument is "--" then
                set pa_end_options to yes
                set pa_index to pa_index + 1
            else if pa_argument is "-h" or pa_argument is "--help" then
                set pa_options.help to yes
                set pa_index to pa_index + 1
            else if pa_argument is "-V" or pa_argument is "--version" then
                set pa_options.version to yes
                set pa_index to pa_index + 1
            else if pa_argument is "--list-languages" then
                set pa_options.list_languages to yes
                set pa_index to pa_index + 1
            else if pa_argument is "--list-themes" then
                set pa_options.list_themes to yes
                set pa_index to pa_index + 1
            else if pa_argument is "-n" or pa_argument is "--number" or pa_argument is "--line-numbers" then
                set pa_options.style_explicit to yes
                set pa_options.style_number to yes
                set pa_index to pa_index + 1
            else if pa_argument is "-p" or pa_argument is "--plain" or pa_argument is "--no-color" then
                set pa_options.plain to yes
                set pa_options.style_explicit to yes
                set pa_options.style_number to no
                set pa_options.style_changes to no
                set pa_options.style_header to no
                set pa_options.color to "never"
                set pa_options.paging to "never"
                set pa_index to pa_index + 1
            else if text.starts_with(pa_argument, "--style=") then
                set pa_options to bat_apply_style(pa_options, text.slice(pa_argument, 8, length(pa_argument) - 8))
                set pa_index to pa_index + 1
            else if pa_argument is "--style" then
                if pa_index + 1 >= length(arguments) then
                    set pa_options.errors to push(pa_options.errors, "--style needs a value")
                    set pa_index to pa_index + 1
                else
                    set pa_options to bat_apply_style(pa_options, arguments[pa_index + 1])
                    set pa_index to pa_index + 2
                end
            else if pa_argument is "--color" then
                if pa_index + 1 < length(arguments) then
                    set pc_mode to text.lowercase(to_text(arguments[pa_index + 1]))
                    if pc_mode is "auto" or pc_mode is "always" or pc_mode is "never" or pc_mode is "16" or pc_mode is "256" or pc_mode is "truecolor" then
                        set pa_options.color to pc_mode
                        set pa_index to pa_index + 2
                    else
                        set pa_options.color to "always"
                        set pa_index to pa_index + 1
                    end
                else
                    set pa_options.color to "always"
                    set pa_index to pa_index + 1
                end
            else if text.starts_with(pa_argument, "--color=") then
                set pa_options.color to text.lowercase(text.slice(pa_argument, 8, length(pa_argument) - 8))
                set pa_index to pa_index + 1
            else if pa_argument is "--theme" then
                if pa_index + 1 >= length(arguments) then
                    set pa_options.errors to push(pa_options.errors, "--theme needs a value")
                    set pa_index to pa_index + 1
                else
                    set pa_options.theme to arguments[pa_index + 1]
                    set pa_index to pa_index + 2
                end
            else if text.starts_with(pa_argument, "--theme=") then
                set pa_options.theme to text.slice(pa_argument, 8, length(pa_argument) - 8)
                set pa_index to pa_index + 1
            else if pa_argument is "-l" or pa_argument is "--language" then
                if pa_index + 1 >= length(arguments) then
                    set pa_options.errors to push(pa_options.errors, "--language needs a value")
                    set pa_index to pa_index + 1
                else
                    set pa_options.language to arguments[pa_index + 1]
                    set pa_index to pa_index + 2
                end
            else if text.starts_with(pa_argument, "--language=") then
                set pa_options.language to text.slice(pa_argument, 11, length(pa_argument) - 11)
                set pa_index to pa_index + 1
            else if pa_argument is "-r" or pa_argument is "--line-range" then
                if pa_index + 1 >= length(arguments) then
                    set pa_options.errors to push(pa_options.errors, "--line-range needs a value")
                    set pa_index to pa_index + 1
                else
                    set pa_options to bat_add_range(pa_options, arguments[pa_index + 1])
                    set pa_index to pa_index + 2
                end
            else if text.starts_with(pa_argument, "--line-range=") then
                set pa_options to bat_add_range(pa_options, text.slice(pa_argument, 13, length(pa_argument) - 13))
                set pa_index to pa_index + 1
            else if pa_argument is "-H" or pa_argument is "--highlight-line" then
                if pa_index + 1 >= length(arguments) then
                    set pa_options.errors to push(pa_options.errors, "--highlight-line needs a value")
                    set pa_index to pa_index + 1
                else
                    set pa_options to bat_add_highlight(pa_options, arguments[pa_index + 1])
                    set pa_index to pa_index + 2
                end
            else if text.starts_with(pa_argument, "--highlight-line=") then
                set pa_options to bat_add_highlight(pa_options, text.slice(pa_argument, 17, length(pa_argument) - 17))
                set pa_index to pa_index + 1
            else if pa_argument is "--paging" then
                if pa_index + 1 < length(arguments) then
                    set pp_mode to text.lowercase(text.trim(to_text(arguments[pa_index + 1])))
                    if pp_mode is "auto" or pp_mode is "always" or pp_mode is "never" then
                        set pa_options.paging to pp_mode
                        set pa_index to pa_index + 2
                    else if text.starts_with(pp_mode, "-") and pp_mode is not "-" then
                        set pa_options.paging to "always"
                        set pa_index to pa_index + 1
                    else if bat_looks_like_path(arguments[pa_index + 1]) is yes then
                        set pa_options.paging to "always"
                        set pa_index to pa_index + 1
                    else
                        set pa_options.errors to push(pa_options.errors, "invalid paging mode: " + bat_sanitize(to_text(arguments[pa_index + 1])))
                        set pa_options.paging to "always"
                        set pa_index to pa_index + 2
                    end
                else
                    set pa_options.paging to "always"
                    set pa_index to pa_index + 1
                end
            else if text.starts_with(pa_argument, "--paging=") then
                set pa_options.paging to text.lowercase(text.slice(pa_argument, 9, length(pa_argument) - 9))
                set pa_index to pa_index + 1
            else if pa_argument is "--tabs" then
                if pa_index + 1 >= length(arguments) then
                    set pa_options.errors to push(pa_options.errors, "--tabs needs a value")
                    set pa_index to pa_index + 1
                else
                    set pa_tabs to bat_positive_int(arguments[pa_index + 1])
                    if pa_tabs is nothing then
                        set pa_options.errors to push(pa_options.errors, "--tabs must be 1-" + to_text(MAX_TABS))
                    else if pa_tabs > MAX_TABS then
                        set pa_options.errors to push(pa_options.errors, "--tabs must be 1-" + to_text(MAX_TABS))
                    else
                        set pa_options.tabs to pa_tabs
                    end
                    set pa_index to pa_index + 2
                end
            else if text.starts_with(pa_argument, "--tabs=") then
                set pa_tabs to bat_positive_int(text.slice(pa_argument, 7, length(pa_argument) - 7))
                if pa_tabs is nothing then
                    set pa_options.errors to push(pa_options.errors, "--tabs must be 1-" + to_text(MAX_TABS))
                else if pa_tabs > MAX_TABS then
                    set pa_options.errors to push(pa_options.errors, "--tabs must be 1-" + to_text(MAX_TABS))
                else
                    set pa_options.tabs to pa_tabs
                end
                set pa_index to pa_index + 1
            else if pa_argument is "--rows" then
                if pa_index + 1 >= length(arguments) then
                    set pa_options.errors to push(pa_options.errors, "--rows needs a value")
                    set pa_index to pa_index + 1
                else
                    set pa_rows to bat_positive_int(arguments[pa_index + 1])
                    if pa_rows is nothing then
                        set pa_options.errors to push(pa_options.errors, "--rows needs a positive number")
                    else
                        set pa_options.rows to pa_rows
                    end
                    set pa_index to pa_index + 2
                end
            else if text.starts_with(pa_argument, "--rows=") then
                set pa_rows to bat_positive_int(text.slice(pa_argument, 7, length(pa_argument) - 7))
                if pa_rows is nothing then
                    set pa_options.errors to push(pa_options.errors, "--rows needs a positive number")
                else
                    set pa_options.rows to pa_rows
                end
                set pa_index to pa_index + 1
            else if pa_argument is "--binary" then
                if pa_index + 1 >= length(arguments) then
                    set pa_options.errors to push(pa_options.errors, "--binary needs summary, refuse or text")
                    set pa_index to pa_index + 1
                else
                    set pa_options.binary to text.lowercase(arguments[pa_index + 1])
                    set pa_index to pa_index + 2
                end
            else if text.starts_with(pa_argument, "--binary=") then
                set pa_options.binary to text.lowercase(text.slice(pa_argument, 9, length(pa_argument) - 9))
                set pa_index to pa_index + 1
            else if pa_argument is "--max-bytes" then
                if pa_index + 1 >= length(arguments) then
                    set pa_options.errors to push(pa_options.errors, "--max-bytes needs a value")
                    set pa_index to pa_index + 1
                else
                    set pa_max to bat_positive_int(arguments[pa_index + 1])
                    if pa_max is nothing then
                        set pa_options.errors to push(pa_options.errors, "--max-bytes needs a positive number")
                    else
                        set pa_options.max_bytes to pa_max
                    end
                    set pa_index to pa_index + 2
                end
            else if text.starts_with(pa_argument, "--max-bytes=") then
                set pa_max to bat_positive_int(text.slice(pa_argument, 12, length(pa_argument) - 12))
                if pa_max is nothing then
                    set pa_options.errors to push(pa_options.errors, "--max-bytes needs a positive number")
                else
                    set pa_options.max_bytes to pa_max
                end
                set pa_index to pa_index + 1
            else if pa_argument is "--git" then
                set pa_options.git to yes
                set pa_index to pa_index + 1
            else if pa_argument is "--no-git" then
                set pa_options.git to no
                set pa_index to pa_index + 1
            else if pa_argument is "--diff-base" then
                if pa_index + 1 >= length(arguments) then
                    set pa_options.errors to push(pa_options.errors, "--diff-base needs a value")
                    set pa_index to pa_index + 1
                else
                    set pa_options.diff_base to arguments[pa_index + 1]
                    set pa_index to pa_index + 2
                end
            else if text.starts_with(pa_argument, "--diff-base=") then
                set pa_options.diff_base to text.slice(pa_argument, 12, length(pa_argument) - 12)
                set pa_index to pa_index + 1
            else if pa_argument is "--tty" then
                set pa_options.tty to "yes"
                set pa_index to pa_index + 1
            else if pa_argument is "--no-tty" then
                set pa_options.tty to "no"
                set pa_index to pa_index + 1
            else if pa_argument is "--force-text" or pa_argument is "--force" then
                set pa_options.force_text to yes
                set pa_index to pa_index + 1
            else if text.starts_with(pa_argument, "-") and pa_argument is not "-" then
                set pa_options.errors to push(pa_options.errors, "unknown option: " + bat_sanitize(pa_argument))
                set pa_index to pa_index + 1
            else
                set pa_options.paths to push(pa_options.paths, pa_argument)
                set pa_index to pa_index + 1
            end
        end
        if pa_options.color is not "auto" and pa_options.color is not "always" and pa_options.color is not "never" and pa_options.color is not "16" and pa_options.color is not "256" and pa_options.color is not "truecolor" then
            set pa_options.errors to push(pa_options.errors, "invalid color mode: " + bat_sanitize(pa_options.color))
        end
        if pa_options.paging is not "auto" and pa_options.paging is not "always" and pa_options.paging is not "never" then
            set pa_options.errors to push(pa_options.errors, "invalid paging mode: " + bat_sanitize(pa_options.paging))
        end
        if pa_options.binary is not "summary" and pa_options.binary is not "refuse" and pa_options.binary is not "text" then
            set pa_options.errors to push(pa_options.errors, "invalid binary mode: " + bat_sanitize(pa_options.binary))
        end
        if pa_options.binary is "text" then
            set pa_options.force_text to yes
        end
        if pa_options.language is not nothing then
            if bat_language_by_name(pa_options.language) is nothing then
                set pa_options.errors to push(pa_options.errors, "unknown language: " + bat_sanitize(to_text(pa_options.language)))
            end
        end
        if pa_options.theme is not nothing and text.lowercase(text.trim(to_text(pa_options.theme))) is not "auto" then
            if bat_known_theme(text.lowercase(text.trim(to_text(pa_options.theme)))) is no then
                set pa_options.errors to push(pa_options.errors, "unknown theme: " + bat_sanitize(to_text(pa_options.theme)))
            end
        end
        set pa_options.ranges to bat_merge_ranges(pa_options.ranges)
        give back pa_options
    end

    // ---- Help, diagnostics and entry point ----------------------------------

    to bat_help_text()
        give back APP_NAME + " " + APP_VERSION + " - syntax-highlighted file pager with line ranges and a git change gutter\n\nUsage:\n  rb run src/app-bat.rb [options] FILE...\n  rb run src/app-bat.rb - [options] < input\n  command | rb run src/app-bat.rb -\n\nOptions:\n  -n, --number, --line-numbers   show line numbers\n      --style LIST               full, plain, numbers, changes, header or none\n      --theme NAME               auto (default), ansi-dark, ansi-light, monokai,\n                                 dracula, solarized-dark, solarized-light, github\n      --color[=MODE]             auto, always, never, 16, 256 or truecolor\n      --paging[=MODE]            auto, always or never\n  -l, --language NAME            override language detection\n  -r, --line-range A:B           show only lines A through B (repeatable, comma lists allowed)\n  -H, --highlight-line N         reverse-highlight line N (repeatable)\n      --tabs N                   expand tabs to N columns (default 4, max 16)\n      --rows N                   pager rows per page (default 24)\n      --git, --no-git            enable or disable the git change gutter\n      --diff-base FILE           compare against an explicit text baseline\n      --binary MODE              summary (default), refuse or text\n      --force-text, --force      display files that look binary\n      --max-bytes N              refuse files larger than N bytes (default 67108864)\n      --tty, --no-tty            override terminal detection\n      --list-languages           print supported languages\n      --list-themes              print supported themes\n  -p, --plain, --no-color        plain, unpaged output with no decorations\n  -h, --help                     show this help\n  -V, --version                  show the version\n\nInteractive paging prints a prompt between pages.  A blank line continues and\nq quits.  When stdout is not a terminal the app never pages and auto colour is\ndisabled, so piped output is byte-for-byte plain text.  See\nREADME.md and docs/ledger/app-bat.md for the core limitations."
    end

    to bat_main(arguments)
        set mn_env to bat_env()
        set mn_options to bat_parse_args(arguments)
        if mn_options.help is yes then
            say bat_help_text()
            give back {ok: yes, status: 0, message: ""}
        end
        if mn_options.version is yes then
            say APP_NAME + " " + APP_VERSION
            give back {ok: yes, status: 0, message: ""}
        end
        if mn_options.list_languages is yes then
            for each mn_language in bat_languages()
                say mn_language.name + "  " + text.join(mn_language.extensions, ",")
            end
            give back {ok: yes, status: 0, message: ""}
        end
        if mn_options.list_themes is yes then
            for each mn_theme in bat_theme_names()
                say mn_theme
            end
            give back {ok: yes, status: 0, message: ""}
        end
        if length(mn_options.errors) > 0 then
            for each mn_problem in mn_options.errors
                console.error("Error: " + bat_sanitize(mn_problem))
            end
            console.error("Try '" + APP_NAME + " --help' for usage.")
            give back {ok: no, status: 2, message: "invalid command line"}
        end
        set mn_tty to bat_resolve_tty(mn_options.tty)
        set mn_options to bat_apply_tty_defaults(mn_options, mn_tty)
        set mn_profile to bat_color_profile(mn_options.color, mn_env, mn_tty)
        set mn_theme_name to bat_resolve_theme(mn_options.theme, mn_env)
        set mn_theme to bat_theme_palette(mn_theme_name)
        set mn_paging to bat_paging_enabled(mn_options.paging, mn_tty)
        set mn_paths to mn_options.paths
        if length(mn_paths) is 0 then
            set mn_paths to ["-"]
        end
        set mn_had_error to no
        set mn_first_output to yes
        for each mn_path in mn_paths
            if mn_path is "-" then
                set mn_stream to bat_stream_stdin(mn_options, mn_theme, mn_profile, mn_first_output)
                if mn_stream.ok is no then
                    set mn_had_error to yes
                end
                set mn_first_output to mn_stream.first_output
            else
            set mn_loaded to bat_load_input(mn_path, mn_options)
            if mn_loaded.ok is no then
                if mn_loaded.binary is yes or mn_loaded.too_large is yes then
                    console.error(bat_sanitize(mn_loaded.message))
                    if mn_loaded.too_large is yes or mn_options.binary is "refuse" then
                        set mn_had_error to yes
                    else if mn_loaded.binary is yes and (mn_options.binary is "text" or mn_options.force_text is yes) then
                        set mn_had_error to yes
                    end
                else
                    console.error("Error: " + bat_sanitize(mn_loaded.message))
                    set mn_had_error to yes
                end
            else
                set mn_first_line to ""
                if length(mn_loaded.lines) > 0 then
                    set mn_first_line to mn_loaded.lines[0]
                end
                set mn_language to nothing
                if mn_options.language is not nothing then
                    set mn_language to bat_language_by_name(mn_options.language)
                end
                if mn_language is nothing then
                    set mn_language to bat_language_for_path(mn_path, mn_first_line)
                end
                set mn_baseline to {ok: no, content: "", source: "", message: ""}
                if bat_needs_baseline(mn_options) is yes then
                    set mn_baseline to bat_load_baseline(mn_path, mn_options)
                    if mn_baseline.ok is no and mn_options.diff_base is not nothing then
                        console.error(bat_sanitize(mn_baseline.message))
                        set mn_had_error to yes
                    end
                end
                set mn_rendered to bat_render_file(mn_loaded, mn_options, mn_language, mn_theme, mn_profile, mn_baseline)
                set mn_output to []
                if mn_options.style_header is yes then
                    if mn_first_output is no then
                        append("mn_output", "")
                    end
                    if mn_profile is "none" then
                        append("mn_output", "File: " + bat_sanitize(mn_path))
                    else
                        append("mn_output", bat_ansi(bat_theme_style(mn_theme, "accent"), mn_profile) + "File: " + bat_sanitize(mn_path) + RESET)
                    end
                else if mn_first_output is no then
                    append("mn_output", "")
                end
                for each mn_line in mn_rendered.lines
                    append("mn_output", mn_line)
                end
                if mn_paging is yes then
                    bat_run_pager(mn_output, mn_options.rows)
                else if length(mn_output) > 0 then
                    say text.join(mn_output, "\n")
                end
                set mn_first_output to no
            end
            end
        end
        if mn_had_error is yes then
            give back {ok: no, status: 1, message: "one or more files could not be read"}
        end
        give back {ok: yes, status: 0, message: ""}
    end

    export all
end
