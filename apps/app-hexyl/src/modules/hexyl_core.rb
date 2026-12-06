// app-hexyl core: a deterministic hex viewer with colored byte classes, an
// ASCII panel, offset/page navigation, plain and JSON renderers, and a
// line-oriented terminal interface. All rendering, classification, parsing,
// and navigation helpers are pure functions so they can be tested without a
// terminal or a real file.
module Hexyl
    constant APP_NAME to "app-hexyl"
    constant APP_VERSION to "0.1.0"
    constant DEFAULT_WIDTH to 16
    constant DEFAULT_ROWS to 16
    constant MAX_WIDTH to 64
    constant MAX_ROWS to 200
    constant OFFSET_DIGITS to 8
    constant MAX_OFFSET to 9007199254740991
    constant GROUP_SIZE to 8
    constant HEX_DIGITS to "0123456789abcdef"
    // ---- Small shared helpers --------------------------------------------
    to hx_utf8_codepoint(value)
        if is_list(value) is no then
            give back 0
        end
        set hx_utf8_codepoint__uc_count to length(value)
        if hx_utf8_codepoint__uc_count <= 0 then
            give back 0
        end
        set hx_utf8_codepoint__uc_first to value[0]
        if hx_utf8_codepoint__uc_count is 1 then
            give back hx_utf8_codepoint__uc_first
        end
        if hx_utf8_codepoint__uc_count is 2 then
            give back hx_utf8_codepoint__uc_first % 32 * 64 + value[1] % 64
        end
        if hx_utf8_codepoint__uc_count is 3 then
            give back hx_utf8_codepoint__uc_first % 16 * 4096 + value[1] % 64 * 64 + value[2] % 64
        end
        if hx_utf8_codepoint__uc_count is 4 then
            give back hx_utf8_codepoint__uc_first % 8 * 262144 + value[1] % 64 * 4096 + value[2] % 64 * 64 + value[3] % 64
        end
        give back 0
    end
    to hx_is_unsafe_codepoint(value)
        if is_number(value) is no then
            give back yes
        end
        set hx_is_unsafe_codepoint__ic_code to math.floor(value)
        if hx_is_unsafe_codepoint__ic_code < 32 then
            give back yes
        end
        if hx_is_unsafe_codepoint__ic_code is 127 then
            give back yes
        end
        if hx_is_unsafe_codepoint__ic_code >= 128 and hx_is_unsafe_codepoint__ic_code <= 159 then
            give back yes
        end
        if hx_is_unsafe_codepoint__ic_code is 173 then
            give back yes
        end
        if hx_is_unsafe_codepoint__ic_code is 1564 then
            give back yes
        end
        if hx_is_unsafe_codepoint__ic_code >= 8203 and hx_is_unsafe_codepoint__ic_code <= 8207 then
            give back yes
        end
        if hx_is_unsafe_codepoint__ic_code >= 8232 and hx_is_unsafe_codepoint__ic_code <= 8238 then
            give back yes
        end
        if hx_is_unsafe_codepoint__ic_code >= 8288 and hx_is_unsafe_codepoint__ic_code <= 8297 then
            give back yes
        end
        if hx_is_unsafe_codepoint__ic_code is 65279 then
            give back yes
        end
        if hx_is_unsafe_codepoint__ic_code >= 65529 and hx_is_unsafe_codepoint__ic_code <= 65531 then
            give back yes
        end
        give back no
    end
    to hx_sanitize(value)
        set hx_sanitize__sn_text to to_text(value)
        set hx_sanitize__sn_parts to []
        set hx_sanitize__sn_index to 0
        while hx_sanitize__sn_index < length(hx_sanitize__sn_text)
            set hx_sanitize__sn_char to text.slice(hx_sanitize__sn_text, hx_sanitize__sn_index, 1)
            set hx_sanitize__sn_code to hx_utf8_codepoint(bytes.from_text(hx_sanitize__sn_char))
            if hx_is_unsafe_codepoint(hx_sanitize__sn_code) is yes then
                set hx_sanitize__sn_parts to push(hx_sanitize__sn_parts, "?")
            else
                set hx_sanitize__sn_parts to push(hx_sanitize__sn_parts, hx_sanitize__sn_char)
            end
            set hx_sanitize__sn_index to hx_sanitize__sn_index + 1
        end
        give back text.join(hx_sanitize__sn_parts, "")
    end
    to hx_is_byte(value)
        if is_number(value) is no then
            give back no
        end
        if value < 0 then
            give back no
        end
        if value > 255 then
            give back no
        end
        give back yes
    end
    to hx_fit(value, width)
        if width <= 0 then
            give back ""
        end
        if length(value) >= width then
            give back text.slice(value, 0, width)
        end
        give back text.align(value, width, "left")
    end
    to hx_split_words(value)
        set hx_split_words__sw_normalized to text.replace(value, "\t", " ")
        set hx_split_words__sw_normalized to text.replace(hx_split_words__sw_normalized, "\r", " ")
        set hx_split_words__sw_normalized to text.replace(hx_split_words__sw_normalized, "\n", " ")
        set hx_split_words__sw_result to []
        for each hx_split_words__sw_part in text.split(hx_split_words__sw_normalized, " ")
            if hx_split_words__sw_part is not "" then
                set hx_split_words__sw_result to push(hx_split_words__sw_result, hx_split_words__sw_part)
            end
        end
        give back hx_split_words__sw_result
    end
    to hx_unescape_char(char)
        if char is "n" then
            give back "\n"
        end
        if char is "t" then
            give back "\t"
        end
        if char is "r" then
            give back "\r"
        end
        give back char
    end
    to hx_split_quoted(value)
        set hx_split_quoted__sq_result to []
        set hx_split_quoted__sq_parts to []
        set hx_split_quoted__sq_quote to ""
        set hx_split_quoted__sq_escaped to no
        set hx_split_quoted__sq_started to no
        set hx_split_quoted__sq_index to 0
        while hx_split_quoted__sq_index < length(value)
            set hx_split_quoted__sq_char to text.slice(value, hx_split_quoted__sq_index, 1)
            if hx_split_quoted__sq_escaped is yes then
                set hx_split_quoted__sq_parts to push(hx_split_quoted__sq_parts, hx_unescape_char(hx_split_quoted__sq_char))
                set hx_split_quoted__sq_escaped to no
                set hx_split_quoted__sq_started to yes
            else if hx_split_quoted__sq_char is "\\" then
                set hx_split_quoted__sq_escaped to yes
                set hx_split_quoted__sq_started to yes
            else if hx_split_quoted__sq_quote is not "" then
                if hx_split_quoted__sq_char is hx_split_quoted__sq_quote then
                    set hx_split_quoted__sq_quote to ""
                else
                    set hx_split_quoted__sq_parts to push(hx_split_quoted__sq_parts, hx_split_quoted__sq_char)
                end
            else if hx_split_quoted__sq_char is "\"" or hx_split_quoted__sq_char is "'" then
                set hx_split_quoted__sq_quote to hx_split_quoted__sq_char
                set hx_split_quoted__sq_started to yes
            else if hx_split_quoted__sq_char is " " or hx_split_quoted__sq_char is "\t" or hx_split_quoted__sq_char is "\r" or hx_split_quoted__sq_char is "\n" then
                if hx_split_quoted__sq_started is yes then
                    set hx_split_quoted__sq_result to push(hx_split_quoted__sq_result, text.join(hx_split_quoted__sq_parts, ""))
                    set hx_split_quoted__sq_parts to []
                    set hx_split_quoted__sq_started to no
                end
            else
                set hx_split_quoted__sq_parts to push(hx_split_quoted__sq_parts, hx_split_quoted__sq_char)
                set hx_split_quoted__sq_started to yes
            end
            set hx_split_quoted__sq_index to hx_split_quoted__sq_index + 1
        end
        if hx_split_quoted__sq_escaped is yes then
            set hx_split_quoted__sq_parts to push(hx_split_quoted__sq_parts, "\\")
            set hx_split_quoted__sq_started to yes
        end
        if hx_split_quoted__sq_started is yes then
            set hx_split_quoted__sq_result to push(hx_split_quoted__sq_result, text.join(hx_split_quoted__sq_parts, ""))
        end
        give back hx_split_quoted__sq_result
    end
    // ---- Byte classification and formatting ------------------------------
    to hx_byte_class(value)
        if hx_is_byte(value) is no then
            give back "invalid"
        end
        set hx_byte_class__bc_number to math.floor(value)
        if hx_byte_class__bc_number is 0 then
            give back "nul"
        end
        if hx_byte_class__bc_number is 9 or hx_byte_class__bc_number is 10 or hx_byte_class__bc_number is 13 or hx_byte_class__bc_number is 32 then
            give back "whitespace"
        end
        if hx_byte_class__bc_number < 32 or hx_byte_class__bc_number is 127 then
            give back "control"
        end
        if hx_byte_class__bc_number < 127 then
            give back "printable"
        end
        give back "high"
    end
    to hx_class_code(class_name)
        if class_name is "nul" then
            give back "91"
        end
        if class_name is "control" then
            give back "93"
        end
        if class_name is "whitespace" then
            give back "94"
        end
        if class_name is "printable" then
            give back "92"
        end
        if class_name is "high" then
            give back "95"
        end
        give back "0"
    end
    to hx_class_label(class_name)
        if class_name is "nul" then
            give back "NUL"
        end
        if class_name is "control" then
            give back "CTL"
        end
        if class_name is "whitespace" then
            give back "WS"
        end
        if class_name is "printable" then
            give back "TXT"
        end
        if class_name is "high" then
            give back "HI"
        end
        give back "??"
    end
    to hx_ansi(code)
        give back bytes.text([27]) + "[" + to_text(code) + "m"
    end
    to hx_colorize(value, class_name)
        give back hx_ansi(hx_class_code(class_name)) + value + hx_ansi(0)
    end
    to hx_hex_byte(value)
        if hx_is_byte(value) is no then
            give back "??"
        end
        set hx_hex_byte__hb_number to math.floor(value)
        set hx_hex_byte__hb_high to math.floor(hx_hex_byte__hb_number / 16)
        set hx_hex_byte__hb_low to hx_hex_byte__hb_number - hx_hex_byte__hb_high * 16
        give back text.slice(HEX_DIGITS, hx_hex_byte__hb_high, 1) + text.slice(HEX_DIGITS, hx_hex_byte__hb_low, 1)
    end
    to hx_hex_digit_count(value)
        set hx_hex_digit_count__dc_number to math.floor(value)
        if hx_hex_digit_count__dc_number < 0 then
            set hx_hex_digit_count__dc_number to 0
        end
        set hx_hex_digit_count__dc_count to 1
        while hx_hex_digit_count__dc_number >= 16
            set hx_hex_digit_count__dc_number to math.floor(hx_hex_digit_count__dc_number / 16)
            set hx_hex_digit_count__dc_count to hx_hex_digit_count__dc_count + 1
        end
        give back hx_hex_digit_count__dc_count
    end
    to hx_offset_field_width(size)
        if size <= 0 then
            give back OFFSET_DIGITS
        end
        set hx_offset_field_width__ofw_needed to hx_hex_digit_count(size)
        if hx_offset_field_width__ofw_needed < OFFSET_DIGITS then
            give back OFFSET_DIGITS
        end
        give back hx_offset_field_width__ofw_needed
    end
    to hx_hex_offset(value, width)
        if width <= 0 then
            give back ""
        end
        set hx_hex_offset__ho_number to value
        if hx_hex_offset__ho_number < 0 then
            set hx_hex_offset__ho_number to 0
        end
        set hx_hex_offset__ho_width to width
        set hx_hex_offset__ho_needed to hx_hex_digit_count(hx_hex_offset__ho_number)
        if hx_hex_offset__ho_needed > hx_hex_offset__ho_width then
            set hx_hex_offset__ho_width to hx_hex_offset__ho_needed
        end
        set hx_hex_offset__ho_text to ""
        set hx_hex_offset__ho_index to 0
        while hx_hex_offset__ho_index < hx_hex_offset__ho_width
            set hx_hex_offset__ho_digit to math.floor(hx_hex_offset__ho_number) % 16
            set hx_hex_offset__ho_text to text.slice(HEX_DIGITS, hx_hex_offset__ho_digit, 1) + hx_hex_offset__ho_text
            set hx_hex_offset__ho_number to math.floor(hx_hex_offset__ho_number / 16)
            set hx_hex_offset__ho_index to hx_hex_offset__ho_index + 1
        end
        give back hx_hex_offset__ho_text
    end
    to hx_json_escape_unsafe(value)
        set hx_json_escape_unsafe__ju_text to to_text(value)
        set hx_json_escape_unsafe__ju_parts to []
        set hx_json_escape_unsafe__ju_index to 0
        while hx_json_escape_unsafe__ju_index < length(hx_json_escape_unsafe__ju_text)
            set hx_json_escape_unsafe__ju_char to text.slice(hx_json_escape_unsafe__ju_text, hx_json_escape_unsafe__ju_index, 1)
            set hx_json_escape_unsafe__ju_code to hx_utf8_codepoint(bytes.from_text(hx_json_escape_unsafe__ju_char))
            if hx_is_unsafe_codepoint(hx_json_escape_unsafe__ju_code) is yes then
                set hx_json_escape_unsafe__ju_parts to push(hx_json_escape_unsafe__ju_parts, "\\u" + hx_hex_offset(hx_json_escape_unsafe__ju_code, 4))
            else
                set hx_json_escape_unsafe__ju_parts to push(hx_json_escape_unsafe__ju_parts, hx_json_escape_unsafe__ju_char)
            end
            set hx_json_escape_unsafe__ju_index to hx_json_escape_unsafe__ju_index + 1
        end
        give back text.join(hx_json_escape_unsafe__ju_parts, "")
    end
    to hx_is_printable(value)
        if hx_is_byte(value) is no then
            give back no
        end
        set hx_is_printable__ip_number to math.floor(value)
        if hx_is_printable__ip_number >= 32 and hx_is_printable__ip_number <= 126 then
            give back yes
        end
        give back no
    end
    to hx_printable(value)
        if hx_is_printable(value) is no then
            give back "."
        end
        give back bytes.text([math.floor(value)])
    end
    // ---- Parsing ---------------------------------------------------------
    to hx_parse_offset(value)
        if is_text(value) is no then
            give back nothing
        end
        set hx_parse_offset__po_clean to text.trim(value)
        if hx_parse_offset__po_clean is "" then
            give back nothing
        end
        set hx_parse_offset__po_negative to no
        if text.starts_with(hx_parse_offset__po_clean, "-") then
            set hx_parse_offset__po_negative to yes
            set hx_parse_offset__po_clean to text.slice(hx_parse_offset__po_clean, 1, length(hx_parse_offset__po_clean) - 1)
        else if text.starts_with(hx_parse_offset__po_clean, "+") then
            set hx_parse_offset__po_clean to text.slice(hx_parse_offset__po_clean, 1, length(hx_parse_offset__po_clean) - 1)
        end
        set hx_parse_offset__po_base to 10
        set hx_parse_offset__po_digits to "0123456789abcdef"
        set hx_parse_offset__po_lower to text.lowercase(hx_parse_offset__po_clean)
        if text.starts_with(hx_parse_offset__po_lower, "0x") then
            set hx_parse_offset__po_base to 16
            set hx_parse_offset__po_clean to text.slice(hx_parse_offset__po_clean, 2, length(hx_parse_offset__po_clean) - 2)
        else if text.starts_with(hx_parse_offset__po_lower, "0b") then
            set hx_parse_offset__po_base to 2
            set hx_parse_offset__po_digits to "01"
            set hx_parse_offset__po_clean to text.slice(hx_parse_offset__po_clean, 2, length(hx_parse_offset__po_clean) - 2)
        else if text.starts_with(hx_parse_offset__po_lower, "0o") then
            set hx_parse_offset__po_base to 8
            set hx_parse_offset__po_digits to "01234567"
            set hx_parse_offset__po_clean to text.slice(hx_parse_offset__po_clean, 2, length(hx_parse_offset__po_clean) - 2)
        end
        if hx_parse_offset__po_clean is "" then
            give back nothing
        end
        set hx_parse_offset__po_joined_parts to []
        set hx_parse_offset__po_seen_digit to no
        set hx_parse_offset__po_prev_underscore to no
        set hx_parse_offset__po_scan to 0
        while hx_parse_offset__po_scan < length(hx_parse_offset__po_clean)
            set hx_parse_offset__po_scan_char to text.slice(hx_parse_offset__po_clean, hx_parse_offset__po_scan, 1)
            if hx_parse_offset__po_scan_char is "_" then
                if hx_parse_offset__po_seen_digit is no or hx_parse_offset__po_prev_underscore is yes then
                    give back nothing
                end
                set hx_parse_offset__po_prev_underscore to yes
            else
                set hx_parse_offset__po_joined_parts to push(hx_parse_offset__po_joined_parts, hx_parse_offset__po_scan_char)
                set hx_parse_offset__po_seen_digit to yes
                set hx_parse_offset__po_prev_underscore to no
            end
            set hx_parse_offset__po_scan to hx_parse_offset__po_scan + 1
        end
        if hx_parse_offset__po_prev_underscore is yes then
            give back nothing
        end
        set hx_parse_offset__po_clean to text.join(hx_parse_offset__po_joined_parts, "")
        set hx_parse_offset__po_total to 0
        set hx_parse_offset__po_index to 0
        while hx_parse_offset__po_index < length(hx_parse_offset__po_clean)
            set hx_parse_offset__po_char to text.lowercase(text.slice(hx_parse_offset__po_clean, hx_parse_offset__po_index, 1))
            set hx_parse_offset__po_digit to text.index_of(hx_parse_offset__po_digits, hx_parse_offset__po_char)
            if hx_parse_offset__po_digit is nothing then
                give back nothing
            end
            if hx_parse_offset__po_digit >= hx_parse_offset__po_base then
                give back nothing
            end
            if hx_parse_offset__po_total > math.floor((MAX_OFFSET - hx_parse_offset__po_digit) / hx_parse_offset__po_base) then
                give back nothing
            end
            set hx_parse_offset__po_total to hx_parse_offset__po_total * hx_parse_offset__po_base + hx_parse_offset__po_digit
            set hx_parse_offset__po_index to hx_parse_offset__po_index + 1
        end
        if hx_parse_offset__po_negative is yes then
            set hx_parse_offset__po_total to 0 - hx_parse_offset__po_total
        end
        give back hx_parse_offset__po_total
    end
    to hx_parse_bounded(value, low, high)
        set hx_parse_bounded__pb_number to hx_parse_offset(value)
        if hx_parse_bounded__pb_number is nothing then
            give back nothing
        end
        set hx_parse_bounded__pb_number to math.floor(hx_parse_bounded__pb_number)
        if hx_parse_bounded__pb_number < low then
            give back nothing
        end
        if hx_parse_bounded__pb_number > high then
            give back nothing
        end
        give back hx_parse_bounded__pb_number
    end
    to hx_parse_hex_pattern(value)
        if is_text(value) is no then
            give back nothing
        end
        set hx_parse_hex_pattern__hp_text to text.lowercase(text.trim(value))
        if hx_parse_hex_pattern__hp_text is "" then
            give back nothing
        end
        set hx_parse_hex_pattern__hp_text to text.replace(hx_parse_hex_pattern__hp_text, ":", " ")
        set hx_parse_hex_pattern__hp_text to text.replace(hx_parse_hex_pattern__hp_text, ",", " ")
        set hx_parse_hex_pattern__hp_text to text.replace(hx_parse_hex_pattern__hp_text, "-", " ")
        set hx_parse_hex_pattern__hp_text to text.replace(hx_parse_hex_pattern__hp_text, "_", " ")
        set hx_parse_hex_pattern__hp_tokens to hx_split_words(hx_parse_hex_pattern__hp_text)
        set hx_parse_hex_pattern__hp_out to []
        for each hx_parse_hex_pattern__hp_token in hx_parse_hex_pattern__hp_tokens
            set hx_parse_hex_pattern__hp_token to hx_parse_hex_pattern__hp_token
            if text.starts_with(hx_parse_hex_pattern__hp_token, "0x") then
                set hx_parse_hex_pattern__hp_token to text.slice(hx_parse_hex_pattern__hp_token, 2, length(hx_parse_hex_pattern__hp_token) - 2)
            end
            if hx_parse_hex_pattern__hp_token is "" then
                give back nothing
            end
            if length(hx_parse_hex_pattern__hp_token) % 2 is not 0 then
                if length(hx_parse_hex_pattern__hp_token) is 1 then
                    set hx_parse_hex_pattern__hp_token to "0" + hx_parse_hex_pattern__hp_token
                else
                    give back nothing
                end
            end
            set hx_parse_hex_pattern__hp_index to 0
            while hx_parse_hex_pattern__hp_index < length(hx_parse_hex_pattern__hp_token)
                set hx_parse_hex_pattern__hp_high to text.index_of(HEX_DIGITS, text.slice(hx_parse_hex_pattern__hp_token, hx_parse_hex_pattern__hp_index, 1))
                set hx_parse_hex_pattern__hp_low to text.index_of(HEX_DIGITS, text.slice(hx_parse_hex_pattern__hp_token, hx_parse_hex_pattern__hp_index + 1, 1))
                if hx_parse_hex_pattern__hp_high is nothing or hx_parse_hex_pattern__hp_low is nothing then
                    give back nothing
                end
                set hx_parse_hex_pattern__hp_out to push(hx_parse_hex_pattern__hp_out, hx_parse_hex_pattern__hp_high * 16 + hx_parse_hex_pattern__hp_low)
                set hx_parse_hex_pattern__hp_index to hx_parse_hex_pattern__hp_index + 2
            end
        end
        if length(hx_parse_hex_pattern__hp_out) is 0 then
            give back nothing
        end
        give back hx_parse_hex_pattern__hp_out
    end
    to hx_match_at(data, offset, needle)
        if is_list(data) is no or is_list(needle) is no then
            give back no
        end
        if is_number(offset) is no then
            give back no
        end
        if offset < 0 then
            give back no
        end
        if offset + length(needle) > length(data) then
            give back no
        end
        set hx_match_at__ma_index to 0
        while hx_match_at__ma_index < length(needle)
            if data[offset + hx_match_at__ma_index] is not needle[hx_match_at__ma_index] then
                give back no
            end
            set hx_match_at__ma_index to hx_match_at__ma_index + 1
        end
        give back yes
    end
    to hx_find_bytes(data, needle, start, wrap)
        if is_list(data) is no or is_list(needle) is no then
            give back nothing
        end
        if is_number(start) is no then
            give back nothing
        end
        set hx_find_bytes__fb_size to length(data)
        set hx_find_bytes__fb_count to length(needle)
        if hx_find_bytes__fb_count <= 0 or hx_find_bytes__fb_size <= 0 then
            give back nothing
        end
        if hx_find_bytes__fb_count > hx_find_bytes__fb_size then
            give back nothing
        end
        set hx_find_bytes__fb_start to math.floor(start)
        set hx_find_bytes__fb_position to hx_find_bytes__fb_start
        if hx_find_bytes__fb_position < 0 then
            set hx_find_bytes__fb_position to 0
            set hx_find_bytes__fb_start to 0
        end
        if hx_find_bytes__fb_position >= hx_find_bytes__fb_size then
            if wrap is yes then
                set hx_find_bytes__fb_position to 0
                set hx_find_bytes__fb_start to 0
            else
                give back nothing
            end
        end
        while hx_find_bytes__fb_position + hx_find_bytes__fb_count <= hx_find_bytes__fb_size
            if hx_match_at(data, hx_find_bytes__fb_position, needle) is yes then
                give back hx_find_bytes__fb_position
            end
            set hx_find_bytes__fb_position to hx_find_bytes__fb_position + 1
        end
        if wrap is no then
            give back nothing
        end
        set hx_find_bytes__fb_position to 0
        while hx_find_bytes__fb_position < hx_find_bytes__fb_start
            if hx_find_bytes__fb_position + hx_find_bytes__fb_count > hx_find_bytes__fb_size then
                break
            end
            if hx_match_at(data, hx_find_bytes__fb_position, needle) is yes then
                give back hx_find_bytes__fb_position
            end
            set hx_find_bytes__fb_position to hx_find_bytes__fb_position + 1
        end
        give back nothing
    end
    to hx_find_previous(data, needle, start, wrap)
        if is_list(data) is no or is_list(needle) is no then
            give back nothing
        end
        if is_number(start) is no then
            give back nothing
        end
        set hx_find_previous__fp_size to length(data)
        set hx_find_previous__fp_count to length(needle)
        if hx_find_previous__fp_count <= 0 or hx_find_previous__fp_size <= 0 then
            give back nothing
        end
        if hx_find_previous__fp_count > hx_find_previous__fp_size then
            give back nothing
        end
        set hx_find_previous__fp_upper to math.floor(start) - 1
        if hx_find_previous__fp_upper > hx_find_previous__fp_size - hx_find_previous__fp_count then
            set hx_find_previous__fp_upper to hx_find_previous__fp_size - hx_find_previous__fp_count
        end
        if hx_find_previous__fp_upper < 0 then
            if wrap is no then
                give back nothing
            end
            set hx_find_previous__fp_upper to hx_find_previous__fp_size - hx_find_previous__fp_count
        end
        set hx_find_previous__fp_position to hx_find_previous__fp_upper
        while hx_find_previous__fp_position >= 0
            if hx_match_at(data, hx_find_previous__fp_position, needle) is yes then
                give back hx_find_previous__fp_position
            end
            set hx_find_previous__fp_position to hx_find_previous__fp_position - 1
        end
        if wrap is no then
            give back nothing
        end
        set hx_find_previous__fp_position to hx_find_previous__fp_size - hx_find_previous__fp_count
        while hx_find_previous__fp_position > hx_find_previous__fp_upper
            if hx_match_at(data, hx_find_previous__fp_position, needle) is yes then
                give back hx_find_previous__fp_position
            end
            set hx_find_previous__fp_position to hx_find_previous__fp_position - 1
        end
        give back nothing
    end
    // ---- Navigation ------------------------------------------------------
    to hx_clamp_offset(value, size)
        if size <= 0 then
            give back 0
        end
        if value < 0 then
            give back 0
        end
        if value >= size then
            give back size - 1
        end
        give back math.floor(value)
    end
    to hx_page_bytes(rows, width)
        if rows <= 0 then
            give back 0
        end
        if width <= 0 then
            give back 0
        end
        give back rows * width
    end
    to hx_page_count(size, rows, width)
        if size <= 0 then
            give back 0
        end
        set hx_page_count__pc_bytes to hx_page_bytes(rows, width)
        if hx_page_count__pc_bytes <= 0 then
            give back 0
        end
        give back math.ceil(size / hx_page_count__pc_bytes)
    end
    to hx_current_page(offset, size, rows, width)
        if size <= 0 then
            give back 0
        end
        set hx_current_page__cp_bytes to hx_page_bytes(rows, width)
        if hx_current_page__cp_bytes <= 0 then
            give back 0
        end
        give back math.floor(hx_clamp_offset(offset, size) / hx_current_page__cp_bytes) + 1
    end
    to hx_last_page_offset(size, rows, width)
        if size <= 0 then
            give back 0
        end
        set hx_last_page_offset__lp_bytes to hx_page_bytes(rows, width)
        if hx_last_page_offset__lp_bytes <= 0 then
            give back 0
        end
        give back math.floor((size - 1) / hx_last_page_offset__lp_bytes) * hx_last_page_offset__lp_bytes
    end
    to hx_next_page_offset(offset, size, rows, width)
        set hx_next_page_offset__np_bytes to hx_page_bytes(rows, width)
        if hx_next_page_offset__np_bytes <= 0 then
            give back hx_clamp_offset(offset, size)
        end
        set hx_next_page_offset__np_target to offset + hx_next_page_offset__np_bytes
        set hx_next_page_offset__np_last to hx_last_page_offset(size, rows, width)
        if hx_next_page_offset__np_target >= size then
            set hx_next_page_offset__np_target to hx_next_page_offset__np_last
        end
        if hx_next_page_offset__np_target > hx_next_page_offset__np_last then
            set hx_next_page_offset__np_target to hx_next_page_offset__np_last
        end
        give back hx_clamp_offset(hx_next_page_offset__np_target, size)
    end
    to hx_prev_page_offset(offset, size, rows, width)
        set hx_prev_page_offset__pp_bytes to hx_page_bytes(rows, width)
        give back hx_clamp_offset(offset - hx_prev_page_offset__pp_bytes, size)
    end
    to hx_line_down_offset(offset, size, width)
        give back hx_clamp_offset(offset + width, size)
    end
    to hx_line_up_offset(offset, size, width)
        give back hx_clamp_offset(offset - width, size)
    end
    // ---- Row, page, and JSON rendering -----------------------------------
    to hx_byte_or_nothing(data, index, finish)
        if index < 0 then
            give back nothing
        end
        if index >= length(data) then
            give back nothing
        end
        if index >= finish then
            give back nothing
        end
        give back data[index]
    end
    to hx_render_line(data, offset, width, use_color, finish)
        give back hx_render_line_range(data, offset, width, use_color, finish, nothing, 0)
    end
    to hx_cell_in_match(index, match, match_length)
        if match is nothing then
            give back no
        end
        if match_length <= 0 then
            give back no
        end
        if index < match then
            give back no
        end
        if index >= match + match_length then
            give back no
        end
        give back yes
    end
    to hx_style_cell(value, class_name, use_color, highlighted)
        if use_color is no then
            give back value
        end
        set hx_style_cell__sc_styled to hx_colorize(value, class_name)
        if highlighted is no then
            give back hx_style_cell__sc_styled
        end
        give back hx_ansi(7) + hx_style_cell__sc_styled + hx_ansi(27)
    end
    to hx_render_line_range(data, offset, width, use_color, finish, match, match_length)
        set hx_render_line_range__rl_cells to []
        set hx_render_line_range__rl_ascii to []
        set hx_render_line_range__rl_index to 0
        while hx_render_line_range__rl_index < width
            set hx_render_line_range__rl_value to hx_byte_or_nothing(data, offset + hx_render_line_range__rl_index, finish)
            if hx_render_line_range__rl_value is nothing then
                set hx_render_line_range__rl_cells to push(hx_render_line_range__rl_cells, "  ")
                set hx_render_line_range__rl_ascii to push(hx_render_line_range__rl_ascii, " ")
            else
                set hx_render_line_range__rl_class to hx_byte_class(hx_render_line_range__rl_value)
                set hx_render_line_range__rl_hex to hx_hex_byte(hx_render_line_range__rl_value)
                set hx_render_line_range__rl_char to hx_printable(hx_render_line_range__rl_value)
                set hx_render_line_range__rl_hit to hx_cell_in_match(offset + hx_render_line_range__rl_index, match, match_length)
                set hx_render_line_range__rl_hex to hx_style_cell(hx_render_line_range__rl_hex, hx_render_line_range__rl_class, use_color, hx_render_line_range__rl_hit)
                set hx_render_line_range__rl_char to hx_style_cell(hx_render_line_range__rl_char, hx_render_line_range__rl_class, use_color, hx_render_line_range__rl_hit)
                set hx_render_line_range__rl_cells to push(hx_render_line_range__rl_cells, hx_render_line_range__rl_hex)
                set hx_render_line_range__rl_ascii to push(hx_render_line_range__rl_ascii, hx_render_line_range__rl_char)
            end
            if (hx_render_line_range__rl_index + 1) % GROUP_SIZE is 0 and hx_render_line_range__rl_index + 1 < width then
                set hx_render_line_range__rl_cells to push(hx_render_line_range__rl_cells, "")
            end
            set hx_render_line_range__rl_index to hx_render_line_range__rl_index + 1
        end
        give back hx_hex_offset(offset, hx_offset_field_width(length(data))) + "  " + text.join(hx_render_line_range__rl_cells, " ") + "  |" + text.join(hx_render_line_range__rl_ascii, "") + "|"
    end
    to hx_render_row(data, offset, width)
        give back hx_render_line(data, offset, width, no, length(data))
    end
    to hx_render_colored_row(data, offset, width)
        give back hx_render_line(data, offset, width, yes, length(data))
    end
    to hx_column_header_sized(width, offset_width)
        set hx_column_header_sized__chs_cells to []
        set hx_column_header_sized__chs_index to 0
        while hx_column_header_sized__chs_index < width
            set hx_column_header_sized__chs_cells to push(hx_column_header_sized__chs_cells, hx_hex_byte(hx_column_header_sized__chs_index))
            if (hx_column_header_sized__chs_index + 1) % GROUP_SIZE is 0 and hx_column_header_sized__chs_index + 1 < width then
                set hx_column_header_sized__chs_cells to push(hx_column_header_sized__chs_cells, "")
            end
            set hx_column_header_sized__chs_index to hx_column_header_sized__chs_index + 1
        end
        give back hx_fit("Offset", offset_width) + "  " + text.join(hx_column_header_sized__chs_cells, " ") + "  |" + hx_fit("ASCII", width) + "|"
    end
    to hx_column_header(width)
        give back hx_column_header_sized(width, OFFSET_DIGITS)
    end
    to hx_page_slice(data, offset, rows, width, use_color, finish, match, match_length)
        set hx_page_slice__ps_lines to []
        set hx_page_slice__ps_row to 0
        while hx_page_slice__ps_row < rows
            set hx_page_slice__ps_line_offset to offset + hx_page_slice__ps_row * width
            if hx_page_slice__ps_line_offset >= length(data) then
                break
            end
            if hx_page_slice__ps_line_offset >= finish then
                break
            end
            set hx_page_slice__ps_lines to push(hx_page_slice__ps_lines, hx_render_line_range(data, hx_page_slice__ps_line_offset, width, use_color, finish, match, match_length))
            set hx_page_slice__ps_row to hx_page_slice__ps_row + 1
        end
        give back hx_page_slice__ps_lines
    end
    to hx_render_page_lines(data, offset, rows, width, use_color, finish)
        give back hx_page_slice(data, offset, rows, width, use_color, finish, nothing, 0)
    end
    to hx_render_page(data, offset, rows, width, use_color)
        give back text.join(hx_render_page_lines(data, offset, rows, width, use_color, length(data)), "\n")
    end
    // ---- Viewer state ----------------------------------------------------
    to hx_default_options()
        give back {path: nothing, offset: 0, length: nothing, width: DEFAULT_WIDTH, rows: DEFAULT_ROWS, color: "auto", json: no, interactive: no, help: no, version: no, search: nothing, search_hex: nothing, errors: []}
    end
    to hx_copy_state(state)
        give back {path: state.path, data: state.data, size: state.size, offset: state.offset, width: state.width, rows: state.rows, use_color: state.use_color, color_mode: state.color_mode, limit: state.limit, message: state.message, running: state.running, show_help: state.show_help, search: state.search, search_hex: state.search_hex, search_kind: state.search_kind, search_length: state.search_length, search_match: state.search_match}
    end
    to hx_state_needle(state)
        if state.search_kind is "hex" then
            if state.search_hex is nothing then
                give back nothing
            end
            give back hx_parse_hex_pattern(to_text(state.search_hex))
        end
        if state.search is nothing then
            give back nothing
        end
        if to_text(state.search) is "" then
            give back nothing
        end
        give back bytes.from_text(to_text(state.search))
    end
    to hx_state_pattern(state)
        if state.search_kind is "hex" then
            give back to_text(state.search_hex)
        end
        give back to_text(state.search)
    end
    to hx_found_message(found, count, size)
        give back "found " + to_text(count) + " byte(s) at " + hx_hex_offset(found, hx_offset_field_width(size))
    end
    to hx_missing_message(kind, pattern)
        if kind is "hex" then
            give back "hex pattern not found: " + hx_sanitize(to_text(pattern))
        end
        give back "text not found: " + hx_sanitize(to_text(pattern))
    end
    to hx_visible_finish(state)
        if state.limit is nothing then
            give back state.size
        end
        set hx_visible_finish__vf_finish to state.offset + state.limit
        if hx_visible_finish__vf_finish > state.size then
            set hx_visible_finish__vf_finish to state.size
        end
        if hx_visible_finish__vf_finish < state.offset then
            set hx_visible_finish__vf_finish to state.offset
        end
        give back hx_visible_finish__vf_finish
    end
    to hx_initial_state(options, data)
        set hx_initial_state__is_use_color to no
        if options.color is "always" then
            set hx_initial_state__is_use_color to yes
        end
        set hx_initial_state__is_kind to "text"
        if options.search_hex is not nothing then
            set hx_initial_state__is_kind to "hex"
        end
        set hx_initial_state__is_state to {path: options.path, data: data, size: length(data), offset: hx_clamp_offset(options.offset, length(data)), width: options.width, rows: options.rows, use_color: hx_initial_state__is_use_color, color_mode: options.color, limit: options.length, message: "", running: yes, show_help: no, search: options.search, search_hex: options.search_hex, search_kind: hx_initial_state__is_kind, search_length: 0, search_match: nothing}
        if options.search is not nothing or options.search_hex is not nothing then
            set hx_initial_state__is_needle to hx_state_needle(hx_initial_state__is_state)
            if hx_initial_state__is_needle is nothing then
                set hx_initial_state__is_state.message to "invalid search pattern"
            else
                set hx_initial_state__is_match to hx_find_bytes(data, hx_initial_state__is_needle, hx_initial_state__is_state.offset, no)
                if hx_initial_state__is_match is nothing then
                    set hx_initial_state__is_state.message to hx_missing_message(hx_initial_state__is_kind, hx_state_pattern(hx_initial_state__is_state))
                else
                    set hx_initial_state__is_state.offset to hx_initial_state__is_match
                    set hx_initial_state__is_state.search_match to hx_initial_state__is_match
                    set hx_initial_state__is_state.search_length to length(hx_initial_state__is_needle)
                    set hx_initial_state__is_state.message to hx_found_message(hx_initial_state__is_match, length(hx_initial_state__is_needle), hx_initial_state__is_state.size)
                end
            end
        end
        give back hx_initial_state__is_state
    end
    to hx_header(state)
        set hx_header__hd_path to "-"
        if state.path is not nothing then
            set hx_header__hd_path to hx_sanitize(to_text(state.path))
        end
        set hx_header__hd_page to hx_current_page(state.offset, state.size, state.rows, state.width)
        set hx_header__hd_pages to hx_page_count(state.size, state.rows, state.width)
        give back APP_NAME + " " + APP_VERSION + "  " + hx_header__hd_path + "  " + to_text(state.size) + " bytes  offset " + hx_hex_offset(state.offset, hx_offset_field_width(state.size)) + "  page " + to_text(hx_header__hd_page) + "/" + to_text(hx_header__hd_pages)
    end
    to hx_footer(state)
        if state.size <= 0 then
            if state.message is "" or state.message is "empty file" then
                give back "empty file"
            end
            give back "empty file  " + hx_sanitize(to_text(state.message))
        end
        set hx_footer__ft_finish to hx_visible_finish(state)
        set hx_footer__ft_last to hx_footer__ft_finish - 1
        if hx_footer__ft_last < state.offset then
            set hx_footer__ft_last to state.offset
        end
        set hx_footer__ft_hint to hx_sanitize(to_text(state.message))
        if hx_footer__ft_hint is "" then
            set hx_footer__ft_hint to "[n]ext [p]rev [s]earch [g]oto [q]uit"
        end
        give back "bytes " + to_text(state.offset) + "-" + to_text(hx_footer__ft_last) + " of " + to_text(state.size) + "  " + hx_footer__ft_hint
    end
    to hx_help_lines()
        give back ["Keys: n/next page down, p/prev page up, j/k scroll one line", "      g/home first, G/end last, g OFFSET or :OFFSET jump", "      s/find TEXT or x/find-hex HEX find next; S/find-prev goes back", "      find-next repeats, width N, rows N, color on|off|auto, reload", "      h/? toggle help, q/blank line quit (each command needs Enter)"]
    end
    to hx_legend(use_color)
        set hx_legend__lg_parts to []
        for each hx_legend__lg_class in ["nul", "control", "whitespace", "printable", "high"]
            set hx_legend__lg_label to hx_class_label(hx_legend__lg_class)
            if use_color is yes then
                set hx_legend__lg_label to hx_colorize(hx_legend__lg_label, hx_legend__lg_class)
            end
            set hx_legend__lg_parts to push(hx_legend__lg_parts, hx_legend__lg_label)
        end
        give back "classes: " + text.join(hx_legend__lg_parts, " ")
    end
    to hx_render_screen(state)
        set hx_render_screen__rs_lines to []
        set hx_render_screen__rs_lines to push(hx_render_screen__rs_lines, hx_header(state))
        set hx_render_screen__rs_lines to push(hx_render_screen__rs_lines, hx_column_header_sized(state.width, hx_offset_field_width(state.size)))
        set hx_render_screen__rs_body to hx_page_slice(state.data, state.offset, state.rows, state.width, state.use_color, hx_visible_finish(state), state.search_match, state.search_length)
        if length(hx_render_screen__rs_body) is 0 then
            if state.size is 0 then
                set hx_render_screen__rs_lines to push(hx_render_screen__rs_lines, "(empty file)")
            else
                set hx_render_screen__rs_lines to push(hx_render_screen__rs_lines, "(no bytes in the selected range)")
            end
        else
            for each hx_render_screen__rs_line in hx_render_screen__rs_body
                set hx_render_screen__rs_lines to push(hx_render_screen__rs_lines, hx_render_screen__rs_line)
            end
        end
        set hx_render_screen__rs_lines to push(hx_render_screen__rs_lines, "")
        if state.show_help is yes then
            for each hx_render_screen__rs_help in hx_help_lines()
                set hx_render_screen__rs_lines to push(hx_render_screen__rs_lines, hx_render_screen__rs_help)
            end
            set hx_render_screen__rs_lines to push(hx_render_screen__rs_lines, hx_legend(state.use_color))
        end
        set hx_render_screen__rs_lines to push(hx_render_screen__rs_lines, hx_footer(state))
        give back text.join(hx_render_screen__rs_lines, "\n")
    end
    to hx_render_json(state)
        set hx_render_json__rj_lines to []
        set hx_render_json__rj_finish to hx_visible_finish(state)
        set hx_render_json__rj_row to 0
        while hx_render_json__rj_row < state.rows
            set hx_render_json__rj_line_offset to state.offset + hx_render_json__rj_row * state.width
            if hx_render_json__rj_line_offset >= state.size then
                break
            end
            if hx_render_json__rj_line_offset >= hx_render_json__rj_finish then
                break
            end
            set hx_render_json__rj_cells to []
            set hx_render_json__rj_classes to []
            set hx_render_json__rj_ascii to ""
            set hx_render_json__rj_index to 0
            while hx_render_json__rj_index < state.width
                set hx_render_json__rj_value to hx_byte_or_nothing(state.data, hx_render_json__rj_line_offset + hx_render_json__rj_index, hx_render_json__rj_finish)
                if hx_render_json__rj_value is nothing then
                    set hx_render_json__rj_cells to push(hx_render_json__rj_cells, "  ")
                    set hx_render_json__rj_classes to push(hx_render_json__rj_classes, "padding")
                    set hx_render_json__rj_ascii to hx_render_json__rj_ascii + " "
                else
                    set hx_render_json__rj_cells to push(hx_render_json__rj_cells, hx_hex_byte(hx_render_json__rj_value))
                    set hx_render_json__rj_classes to push(hx_render_json__rj_classes, hx_byte_class(hx_render_json__rj_value))
                    set hx_render_json__rj_ascii to hx_render_json__rj_ascii + hx_printable(hx_render_json__rj_value)
                end
                set hx_render_json__rj_index to hx_render_json__rj_index + 1
            end
            set hx_render_json__rj_lines to push(hx_render_json__rj_lines, {offset: hx_render_json__rj_line_offset, hex: text.join(hx_render_json__rj_cells, " "), ascii: hx_render_json__rj_ascii, classes: hx_render_json__rj_classes})
            set hx_render_json__rj_row to hx_render_json__rj_row + 1
        end
        give back {path: state.path, size: state.size, offset: state.offset, width: state.width, rows: state.rows, limit: state.limit, page: hx_current_page(state.offset, state.size, state.rows, state.width), pages: hx_page_count(state.size, state.rows, state.width), search_kind: state.search_kind, search: state.search, search_hex: state.search_hex, search_match: state.search_match, search_length: state.search_length, lines: hx_render_json__rj_lines}
    end
    // ---- Command handling ------------------------------------------------
    to hx_toggle(value)
        if value is yes then
            give back no
        end
        give back yes
    end
    to hx_run_search(state, kind, forward, pattern)
        set hx_run_search__rs_kind to kind
        if hx_run_search__rs_kind is nothing then
            set hx_run_search__rs_kind to state.search_kind
        end
        if hx_run_search__rs_kind is not "hex" then
            set hx_run_search__rs_kind to "text"
        end
        set hx_run_search__rs_pattern to pattern
        if hx_run_search__rs_pattern is nothing then
            if hx_run_search__rs_kind is "hex" then
                set hx_run_search__rs_pattern to state.search_hex
            else
                set hx_run_search__rs_pattern to state.search
            end
        end
        if hx_run_search__rs_pattern is nothing then
            if hx_run_search__rs_kind is "hex" then
                give back {offset: state.offset, search: state.search, search_hex: state.search_hex, search_kind: state.search_kind, search_length: state.search_length, search_match: state.search_match, message: "find-hex needs a hex pattern"}
            end
            give back {offset: state.offset, search: state.search, search_hex: state.search_hex, search_kind: state.search_kind, search_length: state.search_length, search_match: state.search_match, message: "find needs a text pattern"}
        end
        set hx_run_search__rs_pattern_text to to_text(hx_run_search__rs_pattern)
        set hx_run_search__rs_needle to nothing
        if hx_run_search__rs_kind is "hex" then
            set hx_run_search__rs_needle to hx_parse_hex_pattern(hx_run_search__rs_pattern_text)
        else if hx_run_search__rs_pattern_text is not "" then
            set hx_run_search__rs_needle to bytes.from_text(hx_run_search__rs_pattern_text)
        end
        if hx_run_search__rs_needle is nothing then
            if hx_run_search__rs_kind is "hex" then
                give back {offset: state.offset, search: state.search, search_hex: state.search_hex, search_kind: state.search_kind, search_length: state.search_length, search_match: state.search_match, message: "invalid hex pattern: " + hx_sanitize(hx_run_search__rs_pattern_text)}
            end
            give back {offset: state.offset, search: state.search, search_hex: state.search_hex, search_kind: state.search_kind, search_length: state.search_length, search_match: state.search_match, message: "invalid text pattern"}
        end
        set hx_run_search__rs_start to state.offset
        if state.search_match is not nothing and state.search_match is state.offset then
            if forward is yes then
                if state.search_length > 0 then
                    set hx_run_search__rs_start to state.offset + state.search_length
                else
                    set hx_run_search__rs_start to state.offset + 1
                end
            end
        end
        set hx_run_search__rs_match to nothing
        if forward is yes then
            set hx_run_search__rs_match to hx_find_bytes(state.data, hx_run_search__rs_needle, hx_run_search__rs_start, yes)
        else
            set hx_run_search__rs_match to hx_find_previous(state.data, hx_run_search__rs_needle, hx_run_search__rs_start, yes)
        end
        set hx_run_search__rs_search to state.search
        set hx_run_search__rs_search_hex to state.search_hex
        if hx_run_search__rs_kind is "hex" then
            set hx_run_search__rs_search_hex to hx_run_search__rs_pattern_text
        else
            set hx_run_search__rs_search to hx_run_search__rs_pattern_text
        end
        if hx_run_search__rs_match is nothing then
            give back {offset: state.offset, search: hx_run_search__rs_search, search_hex: hx_run_search__rs_search_hex, search_kind: hx_run_search__rs_kind, search_length: length(hx_run_search__rs_needle), search_match: nothing, message: hx_missing_message(hx_run_search__rs_kind, hx_run_search__rs_pattern_text)}
        end
        give back {offset: hx_run_search__rs_match, search: hx_run_search__rs_search, search_hex: hx_run_search__rs_search_hex, search_kind: hx_run_search__rs_kind, search_length: length(hx_run_search__rs_needle), search_match: hx_run_search__rs_match, message: hx_found_message(hx_run_search__rs_match, length(hx_run_search__rs_needle), state.size)}
    end
    // ---- File access -----------------------------------------------------
    to hx_load_file(path)
        set hx_load_file__lf_content to ""
        if path is nothing then
            give back {ok: no, path: path, data: [], size: 0, message: "no file path was provided"}
        end
        try
            if path is "-" then
                set hx_load_file__lf_content to files.read("/dev/stdin")
            else
                set hx_load_file__lf_content to files.read(path)
            end
        catch error of Error hx_load_file__lf_problem
            give back {ok: no, path: path, data: [], size: 0, message: "cannot read " + hx_sanitize(to_text(path)) + ": " + hx_sanitize(to_text(hx_load_file__lf_problem.message))}
        end
        set hx_load_file__lf_data to bytes.from_text(hx_load_file__lf_content)
        give back {ok: yes, path: path, data: hx_load_file__lf_data, size: length(hx_load_file__lf_data), message: ""}
    end
    to hx_page_message(state)
        if state.size <= 0 then
            give back "empty file"
        end
        give back "page " + to_text(hx_current_page(state.offset, state.size, state.rows, state.width)) + "/" + to_text(hx_page_count(state.size, state.rows, state.width)) + "  offset " + hx_hex_offset(state.offset, hx_offset_field_width(state.size))
    end
    to hx_apply_command(state, line)
        set hx_apply_command__ac_state to hx_copy_state(state)
        set hx_apply_command__ac_output to nothing
        set hx_apply_command__ac_quit to no
        set hx_apply_command__ac_trimmed to text.trim(line)
        if hx_apply_command__ac_trimmed is "" then
            set hx_apply_command__ac_state.running to no
            set hx_apply_command__ac_quit to yes
            give back {state: hx_apply_command__ac_state, output: hx_apply_command__ac_output, quit: hx_apply_command__ac_quit}
        end
        set hx_apply_command__ac_words to hx_split_quoted(hx_apply_command__ac_trimmed)
        set hx_apply_command__ac_raw to hx_apply_command__ac_words[0]
        if text.starts_with(hx_apply_command__ac_raw, ":") then
            set hx_apply_command__ac_raw to text.slice(hx_apply_command__ac_raw, 1, length(hx_apply_command__ac_raw) - 1)
        end
        set hx_apply_command__ac_command to text.lowercase(hx_apply_command__ac_raw)
        if hx_apply_command__ac_raw is "G" then
            set hx_apply_command__ac_command to "end"
        else if hx_apply_command__ac_raw is "S" then
            set hx_apply_command__ac_command to "find-prev"
        end
        set hx_apply_command__ac_value to nothing
        set hx_apply_command__ac_value_tail to nothing
        if length(hx_apply_command__ac_words) > 1 then
            set hx_apply_command__ac_value to hx_apply_command__ac_words[1]
            set hx_apply_command__ac_value_tail to text.join(skip(hx_apply_command__ac_words, 1), " ")
        end
        if hx_apply_command__ac_command is "q" or hx_apply_command__ac_command is "quit" or hx_apply_command__ac_command is "exit" then
            set hx_apply_command__ac_state.running to no
            set hx_apply_command__ac_quit to yes
        else if hx_apply_command__ac_command is "n" or hx_apply_command__ac_command is "next" or hx_apply_command__ac_command is "pgdn" or hx_apply_command__ac_command is "pagedown" or hx_apply_command__ac_command is "page-down" then
            set hx_apply_command__ac_state.offset to hx_next_page_offset(state.offset, state.size, state.rows, state.width)
            set hx_apply_command__ac_state.message to hx_page_message(hx_apply_command__ac_state)
        else if hx_apply_command__ac_command is "p" or hx_apply_command__ac_command is "prev" or hx_apply_command__ac_command is "previous" or hx_apply_command__ac_command is "pgup" or hx_apply_command__ac_command is "pageup" or hx_apply_command__ac_command is "page-up" then
            set hx_apply_command__ac_state.offset to hx_prev_page_offset(state.offset, state.size, state.rows, state.width)
            set hx_apply_command__ac_state.message to hx_page_message(hx_apply_command__ac_state)
        else if hx_apply_command__ac_command is "j" or hx_apply_command__ac_command is "down" or hx_apply_command__ac_command is "line-down" then
            set hx_apply_command__ac_state.offset to hx_line_down_offset(state.offset, state.size, state.width)
            set hx_apply_command__ac_state.message to hx_page_message(hx_apply_command__ac_state)
        else if hx_apply_command__ac_command is "k" or hx_apply_command__ac_command is "up" or hx_apply_command__ac_command is "line-up" then
            set hx_apply_command__ac_state.offset to hx_line_up_offset(state.offset, state.size, state.width)
            set hx_apply_command__ac_state.message to hx_page_message(hx_apply_command__ac_state)
        else if hx_apply_command__ac_command is "g" or hx_apply_command__ac_command is "goto" or hx_apply_command__ac_command is "offset" then
            if hx_apply_command__ac_value is nothing then
                set hx_apply_command__ac_state.offset to 0
                set hx_apply_command__ac_state.message to "start of file"
            else
                set hx_apply_command__ac_parsed to hx_parse_offset(hx_apply_command__ac_value)
                if hx_apply_command__ac_parsed is nothing then
                    set hx_apply_command__ac_state.message to "invalid offset: " + hx_sanitize(to_text(hx_apply_command__ac_value))
                else
                    set hx_apply_command__ac_state.offset to hx_clamp_offset(hx_apply_command__ac_parsed, state.size)
                    set hx_apply_command__ac_state.message to "offset " + hx_hex_offset(hx_apply_command__ac_state.offset, OFFSET_DIGITS)
                end
            end
        else if hx_apply_command__ac_command is "home" or hx_apply_command__ac_command is "first" or hx_apply_command__ac_command is "top" or hx_apply_command__ac_command is "begin" then
            set hx_apply_command__ac_state.offset to 0
            set hx_apply_command__ac_state.message to "start of file"
        else if hx_apply_command__ac_command is "end" or hx_apply_command__ac_command is "last" or hx_apply_command__ac_command is "bottom" then
            set hx_apply_command__ac_state.offset to hx_last_page_offset(state.size, state.rows, state.width)
            set hx_apply_command__ac_state.message to hx_page_message(hx_apply_command__ac_state)
        else if hx_apply_command__ac_command is "width" then
            set hx_apply_command__ac_parsed to hx_parse_bounded(hx_apply_command__ac_value, 1, MAX_WIDTH)
            if hx_apply_command__ac_parsed is nothing then
                set hx_apply_command__ac_state.message to "width must be 1-" + to_text(MAX_WIDTH)
            else
                set hx_apply_command__ac_state.width to hx_apply_command__ac_parsed
                set hx_apply_command__ac_state.offset to hx_clamp_offset(state.offset, state.size)
                set hx_apply_command__ac_state.message to "width " + to_text(hx_apply_command__ac_parsed)
            end
        else if hx_apply_command__ac_command is "rows" or hx_apply_command__ac_command is "height" then
            set hx_apply_command__ac_parsed to hx_parse_bounded(hx_apply_command__ac_value, 1, MAX_ROWS)
            if hx_apply_command__ac_parsed is nothing then
                set hx_apply_command__ac_state.message to "rows must be 1-" + to_text(MAX_ROWS)
            else
                set hx_apply_command__ac_state.rows to hx_apply_command__ac_parsed
                set hx_apply_command__ac_state.offset to hx_clamp_offset(state.offset, state.size)
                set hx_apply_command__ac_state.message to "rows " + to_text(hx_apply_command__ac_parsed)
            end
        else if hx_apply_command__ac_command is "color" or hx_apply_command__ac_command is "colour" then
            set hx_apply_command__ac_mode to "auto"
            if hx_apply_command__ac_value is not nothing then
                set hx_apply_command__ac_mode to text.lowercase(hx_apply_command__ac_value)
            end
            if hx_apply_command__ac_mode is "on" or hx_apply_command__ac_mode is "yes" or hx_apply_command__ac_mode is "always" then
                set hx_apply_command__ac_state.use_color to yes
                set hx_apply_command__ac_state.color_mode to "always"
                set hx_apply_command__ac_state.message to "color on"
            else if hx_apply_command__ac_mode is "off" or hx_apply_command__ac_mode is "no" or hx_apply_command__ac_mode is "never" then
                set hx_apply_command__ac_state.use_color to no
                set hx_apply_command__ac_state.color_mode to "never"
                set hx_apply_command__ac_state.message to "color off"
            else if hx_apply_command__ac_mode is "auto" then
                set hx_apply_command__ac_state.use_color to no
                set hx_apply_command__ac_state.color_mode to "auto"
                set hx_apply_command__ac_state.message to "color auto (plain without tty detection)"
            else
                set hx_apply_command__ac_state.message to "color must be on, off, or auto"
            end
        else if hx_apply_command__ac_command is "find" or hx_apply_command__ac_command is "search" or hx_apply_command__ac_command is "s" or hx_apply_command__ac_command is "find-next" or hx_apply_command__ac_command is "search-next" then
            if hx_apply_command__ac_value_tail is nothing then
                set hx_apply_command__ac_result to hx_run_search(hx_apply_command__ac_state, nothing, yes, nothing)
            else
                set hx_apply_command__ac_result to hx_run_search(hx_apply_command__ac_state, "text", yes, hx_apply_command__ac_value_tail)
            end
            set hx_apply_command__ac_state.offset to hx_apply_command__ac_result.offset
            set hx_apply_command__ac_state.search to hx_apply_command__ac_result.search
            set hx_apply_command__ac_state.search_hex to hx_apply_command__ac_result.search_hex
            set hx_apply_command__ac_state.search_kind to hx_apply_command__ac_result.search_kind
            set hx_apply_command__ac_state.search_length to hx_apply_command__ac_result.search_length
            set hx_apply_command__ac_state.search_match to hx_apply_command__ac_result.search_match
            set hx_apply_command__ac_state.message to hx_apply_command__ac_result.message
        else if hx_apply_command__ac_command is "find-hex" or hx_apply_command__ac_command is "hex" or hx_apply_command__ac_command is "x" or hx_apply_command__ac_command is "find-bytes" then
            if hx_apply_command__ac_value_tail is nothing then
                set hx_apply_command__ac_result to hx_run_search(hx_apply_command__ac_state, "hex", yes, nothing)
            else
                set hx_apply_command__ac_result to hx_run_search(hx_apply_command__ac_state, "hex", yes, hx_apply_command__ac_value_tail)
            end
            set hx_apply_command__ac_state.offset to hx_apply_command__ac_result.offset
            set hx_apply_command__ac_state.search to hx_apply_command__ac_result.search
            set hx_apply_command__ac_state.search_hex to hx_apply_command__ac_result.search_hex
            set hx_apply_command__ac_state.search_kind to hx_apply_command__ac_result.search_kind
            set hx_apply_command__ac_state.search_length to hx_apply_command__ac_result.search_length
            set hx_apply_command__ac_state.search_match to hx_apply_command__ac_result.search_match
            set hx_apply_command__ac_state.message to hx_apply_command__ac_result.message
        else if hx_apply_command__ac_command is "find-prev" or hx_apply_command__ac_command is "search-prev" or hx_apply_command__ac_command is "find-previous" then
            if hx_apply_command__ac_value_tail is nothing then
                set hx_apply_command__ac_result to hx_run_search(hx_apply_command__ac_state, nothing, no, nothing)
            else
                set hx_apply_command__ac_result to hx_run_search(hx_apply_command__ac_state, "text", no, hx_apply_command__ac_value_tail)
            end
            set hx_apply_command__ac_state.offset to hx_apply_command__ac_result.offset
            set hx_apply_command__ac_state.search to hx_apply_command__ac_result.search
            set hx_apply_command__ac_state.search_hex to hx_apply_command__ac_result.search_hex
            set hx_apply_command__ac_state.search_kind to hx_apply_command__ac_result.search_kind
            set hx_apply_command__ac_state.search_length to hx_apply_command__ac_result.search_length
            set hx_apply_command__ac_state.search_match to hx_apply_command__ac_result.search_match
            set hx_apply_command__ac_state.message to hx_apply_command__ac_result.message
        else if hx_apply_command__ac_command is "find-hex-prev" or hx_apply_command__ac_command is "hex-prev" then
            if hx_apply_command__ac_value_tail is nothing then
                set hx_apply_command__ac_result to hx_run_search(hx_apply_command__ac_state, "hex", no, nothing)
            else
                set hx_apply_command__ac_result to hx_run_search(hx_apply_command__ac_state, "hex", no, hx_apply_command__ac_value_tail)
            end
            set hx_apply_command__ac_state.offset to hx_apply_command__ac_result.offset
            set hx_apply_command__ac_state.search to hx_apply_command__ac_result.search
            set hx_apply_command__ac_state.search_hex to hx_apply_command__ac_result.search_hex
            set hx_apply_command__ac_state.search_kind to hx_apply_command__ac_result.search_kind
            set hx_apply_command__ac_state.search_length to hx_apply_command__ac_result.search_length
            set hx_apply_command__ac_state.search_match to hx_apply_command__ac_result.search_match
            set hx_apply_command__ac_state.message to hx_apply_command__ac_result.message
        else if hx_apply_command__ac_command is "reload" then
            set hx_apply_command__ac_reloaded to hx_load_file(state.path)
            if hx_apply_command__ac_reloaded.ok is no then
                set hx_apply_command__ac_state.message to hx_apply_command__ac_reloaded.message
            else
                set hx_apply_command__ac_state.data to hx_apply_command__ac_reloaded.data
                set hx_apply_command__ac_state.size to length(hx_apply_command__ac_reloaded.data)
                set hx_apply_command__ac_state.offset to hx_clamp_offset(state.offset, hx_apply_command__ac_state.size)
                set hx_apply_command__ac_state.message to "reloaded " + to_text(hx_apply_command__ac_state.size) + " bytes"
            end
        else if hx_apply_command__ac_command is "r" or hx_apply_command__ac_command is "refresh" then
            set hx_apply_command__ac_state.message to "refreshed"
        else if hx_apply_command__ac_command is "h" or hx_apply_command__ac_command is "help" or hx_apply_command__ac_command is "?" then
            set hx_apply_command__ac_state.show_help to hx_toggle(state.show_help)
            if hx_apply_command__ac_state.show_help is yes then
                set hx_apply_command__ac_state.message to "help on"
            else
                set hx_apply_command__ac_state.message to "help off"
            end
        else
            set hx_apply_command__ac_parsed to hx_parse_offset(hx_apply_command__ac_raw)
            if hx_apply_command__ac_parsed is not nothing then
                set hx_apply_command__ac_state.offset to hx_clamp_offset(hx_apply_command__ac_parsed, state.size)
                set hx_apply_command__ac_state.message to "offset " + hx_hex_offset(hx_apply_command__ac_state.offset, OFFSET_DIGITS)
            else
                set hx_apply_command__ac_state.message to "unknown command: " + hx_sanitize(to_text(hx_apply_command__ac_raw))
            end
        end
        give back {state: hx_apply_command__ac_state, output: hx_apply_command__ac_output, quit: hx_apply_command__ac_quit}
    end
    // ---- Argument parsing ------------------------------------------------
    to hx_parse_args(arguments)
        set hx_parse_args__pa_options to hx_default_options()
        set hx_parse_args__pa_errors to []
        set hx_parse_args__pa_positional to []
        set hx_parse_args__pa_index to 0
        set hx_parse_args__pa_stopped to no
        while hx_parse_args__pa_index < length(arguments)
            set hx_parse_args__pa_argument to arguments[hx_parse_args__pa_index]
            if hx_parse_args__pa_stopped is yes then
                set hx_parse_args__pa_positional to push(hx_parse_args__pa_positional, hx_parse_args__pa_argument)
                set hx_parse_args__pa_index to hx_parse_args__pa_index + 1
            else if hx_parse_args__pa_argument is "--" then
                set hx_parse_args__pa_stopped to yes
                set hx_parse_args__pa_index to hx_parse_args__pa_index + 1
            else if hx_parse_args__pa_argument is "--help" or hx_parse_args__pa_argument is "-h" then
                set hx_parse_args__pa_options.help to yes
                set hx_parse_args__pa_index to hx_parse_args__pa_index + 1
            else if hx_parse_args__pa_argument is "--version" or hx_parse_args__pa_argument is "-V" then
                set hx_parse_args__pa_options.version to yes
                set hx_parse_args__pa_index to hx_parse_args__pa_index + 1
            else if hx_parse_args__pa_argument is "--json" then
                set hx_parse_args__pa_options.json to yes
                set hx_parse_args__pa_index to hx_parse_args__pa_index + 1
            else if hx_parse_args__pa_argument is "--interactive" or hx_parse_args__pa_argument is "-i" or hx_parse_args__pa_argument is "--tui" then
                set hx_parse_args__pa_options.interactive to yes
                set hx_parse_args__pa_index to hx_parse_args__pa_index + 1
            else if hx_parse_args__pa_argument is "--no-color" or hx_parse_args__pa_argument is "--plain" then
                set hx_parse_args__pa_options.color to "never"
                set hx_parse_args__pa_index to hx_parse_args__pa_index + 1
            else if hx_parse_args__pa_argument is "--color" then
                set hx_parse_args__pa_options.color to "always"
                set hx_parse_args__pa_index to hx_parse_args__pa_index + 1
            else if text.starts_with(hx_parse_args__pa_argument, "--color=") then
                set hx_parse_args__pa_mode to text.lowercase(text.trim(text.slice(hx_parse_args__pa_argument, 8, length(hx_parse_args__pa_argument) - 8)))
                if hx_parse_args__pa_mode is "auto" or hx_parse_args__pa_mode is "always" or hx_parse_args__pa_mode is "never" then
                    set hx_parse_args__pa_options.color to hx_parse_args__pa_mode
                else
                    set hx_parse_args__pa_errors to push(hx_parse_args__pa_errors, "invalid color mode: " + hx_sanitize(to_text(hx_parse_args__pa_mode)) + " (expected auto, always, or never)")
                end
                set hx_parse_args__pa_index to hx_parse_args__pa_index + 1
            else if hx_parse_args__pa_argument is "--offset" or hx_parse_args__pa_argument is "-o" then
                if hx_parse_args__pa_index + 1 >= length(arguments) then
                    set hx_parse_args__pa_errors to push(hx_parse_args__pa_errors, "--offset needs a value")
                    set hx_parse_args__pa_index to hx_parse_args__pa_index + 1
                else
                    set hx_parse_args__pa_parsed to hx_parse_bounded(arguments[hx_parse_args__pa_index + 1], 0, MAX_OFFSET)
                    if hx_parse_args__pa_parsed is nothing then
                        set hx_parse_args__pa_errors to push(hx_parse_args__pa_errors, "--offset needs a non-negative number")
                    else
                        set hx_parse_args__pa_options.offset to hx_parse_args__pa_parsed
                    end
                    set hx_parse_args__pa_index to hx_parse_args__pa_index + 2
                end
            else if text.starts_with(hx_parse_args__pa_argument, "--offset=") then
                set hx_parse_args__pa_parsed to hx_parse_bounded(text.slice(hx_parse_args__pa_argument, 9, length(hx_parse_args__pa_argument) - 9), 0, MAX_OFFSET)
                if hx_parse_args__pa_parsed is nothing then
                    set hx_parse_args__pa_errors to push(hx_parse_args__pa_errors, "--offset needs a non-negative number")
                else
                    set hx_parse_args__pa_options.offset to hx_parse_args__pa_parsed
                end
                set hx_parse_args__pa_index to hx_parse_args__pa_index + 1
            else if hx_parse_args__pa_argument is "--length" or hx_parse_args__pa_argument is "-l" then
                if hx_parse_args__pa_index + 1 >= length(arguments) then
                    set hx_parse_args__pa_errors to push(hx_parse_args__pa_errors, "--length needs a value")
                    set hx_parse_args__pa_index to hx_parse_args__pa_index + 1
                else
                    set hx_parse_args__pa_parsed to hx_parse_bounded(arguments[hx_parse_args__pa_index + 1], 1, MAX_OFFSET)
                    if hx_parse_args__pa_parsed is nothing then
                        set hx_parse_args__pa_errors to push(hx_parse_args__pa_errors, "--length needs a positive number")
                    else
                        set hx_parse_args__pa_options.length to hx_parse_args__pa_parsed
                    end
                    set hx_parse_args__pa_index to hx_parse_args__pa_index + 2
                end
            else if text.starts_with(hx_parse_args__pa_argument, "--length=") then
                set hx_parse_args__pa_parsed to hx_parse_bounded(text.slice(hx_parse_args__pa_argument, 9, length(hx_parse_args__pa_argument) - 9), 1, MAX_OFFSET)
                if hx_parse_args__pa_parsed is nothing then
                    set hx_parse_args__pa_errors to push(hx_parse_args__pa_errors, "--length needs a positive number")
                else
                    set hx_parse_args__pa_options.length to hx_parse_args__pa_parsed
                end
                set hx_parse_args__pa_index to hx_parse_args__pa_index + 1
            else if hx_parse_args__pa_argument is "--search" or hx_parse_args__pa_argument is "--find" or hx_parse_args__pa_argument is "-s" then
                if hx_parse_args__pa_index + 1 >= length(arguments) then
                    set hx_parse_args__pa_errors to push(hx_parse_args__pa_errors, hx_parse_args__pa_argument + " needs a text value")
                    set hx_parse_args__pa_index to hx_parse_args__pa_index + 1
                else
                    set hx_parse_args__pa_search to arguments[hx_parse_args__pa_index + 1]
                    if hx_parse_args__pa_search is "" then
                        set hx_parse_args__pa_errors to push(hx_parse_args__pa_errors, hx_parse_args__pa_argument + " needs a non-empty text value")
                    else
                        set hx_parse_args__pa_options.search to hx_parse_args__pa_search
                    end
                    set hx_parse_args__pa_index to hx_parse_args__pa_index + 2
                end
            else if text.starts_with(hx_parse_args__pa_argument, "--search=") then
                set hx_parse_args__pa_search to text.slice(hx_parse_args__pa_argument, 9, length(hx_parse_args__pa_argument) - 9)
                if hx_parse_args__pa_search is "" then
                    set hx_parse_args__pa_errors to push(hx_parse_args__pa_errors, "--search needs a non-empty text value")
                else
                    set hx_parse_args__pa_options.search to hx_parse_args__pa_search
                end
                set hx_parse_args__pa_index to hx_parse_args__pa_index + 1
            else if text.starts_with(hx_parse_args__pa_argument, "--find=") then
                set hx_parse_args__pa_search to text.slice(hx_parse_args__pa_argument, 7, length(hx_parse_args__pa_argument) - 7)
                if hx_parse_args__pa_search is "" then
                    set hx_parse_args__pa_errors to push(hx_parse_args__pa_errors, "--find needs a non-empty text value")
                else
                    set hx_parse_args__pa_options.search to hx_parse_args__pa_search
                end
                set hx_parse_args__pa_index to hx_parse_args__pa_index + 1
            else if hx_parse_args__pa_argument is "--search-hex" or hx_parse_args__pa_argument is "--find-hex" or hx_parse_args__pa_argument is "-x" then
                if hx_parse_args__pa_index + 1 >= length(arguments) then
                    set hx_parse_args__pa_errors to push(hx_parse_args__pa_errors, hx_parse_args__pa_argument + " needs a hex pattern")
                    set hx_parse_args__pa_index to hx_parse_args__pa_index + 1
                else
                    set hx_parse_args__pa_search to arguments[hx_parse_args__pa_index + 1]
                    if hx_parse_hex_pattern(hx_parse_args__pa_search) is nothing then
                        set hx_parse_args__pa_errors to push(hx_parse_args__pa_errors, "invalid hex pattern: " + hx_sanitize(hx_parse_args__pa_search))
                    else
                        set hx_parse_args__pa_options.search_hex to hx_parse_args__pa_search
                    end
                    set hx_parse_args__pa_index to hx_parse_args__pa_index + 2
                end
            else if text.starts_with(hx_parse_args__pa_argument, "--search-hex=") then
                set hx_parse_args__pa_search to text.slice(hx_parse_args__pa_argument, 13, length(hx_parse_args__pa_argument) - 13)
                if hx_parse_hex_pattern(hx_parse_args__pa_search) is nothing then
                    set hx_parse_args__pa_errors to push(hx_parse_args__pa_errors, "invalid hex pattern: " + hx_sanitize(hx_parse_args__pa_search))
                else
                    set hx_parse_args__pa_options.search_hex to hx_parse_args__pa_search
                end
                set hx_parse_args__pa_index to hx_parse_args__pa_index + 1
            else if text.starts_with(hx_parse_args__pa_argument, "--find-hex=") then
                set hx_parse_args__pa_search to text.slice(hx_parse_args__pa_argument, 11, length(hx_parse_args__pa_argument) - 11)
                if hx_parse_hex_pattern(hx_parse_args__pa_search) is nothing then
                    set hx_parse_args__pa_errors to push(hx_parse_args__pa_errors, "invalid hex pattern: " + hx_sanitize(hx_parse_args__pa_search))
                else
                    set hx_parse_args__pa_options.search_hex to hx_parse_args__pa_search
                end
                set hx_parse_args__pa_index to hx_parse_args__pa_index + 1
            else if hx_parse_args__pa_argument is "--width" or hx_parse_args__pa_argument is "-w" then
                if hx_parse_args__pa_index + 1 >= length(arguments) then
                    set hx_parse_args__pa_errors to push(hx_parse_args__pa_errors, "--width needs a value")
                    set hx_parse_args__pa_index to hx_parse_args__pa_index + 1
                else
                    set hx_parse_args__pa_parsed to hx_parse_bounded(arguments[hx_parse_args__pa_index + 1], 1, MAX_WIDTH)
                    if hx_parse_args__pa_parsed is nothing then
                        set hx_parse_args__pa_errors to push(hx_parse_args__pa_errors, "--width must be 1-" + to_text(MAX_WIDTH))
                    else
                        set hx_parse_args__pa_options.width to hx_parse_args__pa_parsed
                    end
                    set hx_parse_args__pa_index to hx_parse_args__pa_index + 2
                end
            else if text.starts_with(hx_parse_args__pa_argument, "--width=") then
                set hx_parse_args__pa_parsed to hx_parse_bounded(text.slice(hx_parse_args__pa_argument, 8, length(hx_parse_args__pa_argument) - 8), 1, MAX_WIDTH)
                if hx_parse_args__pa_parsed is nothing then
                    set hx_parse_args__pa_errors to push(hx_parse_args__pa_errors, "--width must be 1-" + to_text(MAX_WIDTH))
                else
                    set hx_parse_args__pa_options.width to hx_parse_args__pa_parsed
                end
                set hx_parse_args__pa_index to hx_parse_args__pa_index + 1
            else if hx_parse_args__pa_argument is "--rows" or hx_parse_args__pa_argument is "-r" then
                if hx_parse_args__pa_index + 1 >= length(arguments) then
                    set hx_parse_args__pa_errors to push(hx_parse_args__pa_errors, "--rows needs a value")
                    set hx_parse_args__pa_index to hx_parse_args__pa_index + 1
                else
                    set hx_parse_args__pa_parsed to hx_parse_bounded(arguments[hx_parse_args__pa_index + 1], 1, MAX_ROWS)
                    if hx_parse_args__pa_parsed is nothing then
                        set hx_parse_args__pa_errors to push(hx_parse_args__pa_errors, "--rows must be 1-" + to_text(MAX_ROWS))
                    else
                        set hx_parse_args__pa_options.rows to hx_parse_args__pa_parsed
                    end
                    set hx_parse_args__pa_index to hx_parse_args__pa_index + 2
                end
            else if text.starts_with(hx_parse_args__pa_argument, "--rows=") then
                set hx_parse_args__pa_parsed to hx_parse_bounded(text.slice(hx_parse_args__pa_argument, 7, length(hx_parse_args__pa_argument) - 7), 1, MAX_ROWS)
                if hx_parse_args__pa_parsed is nothing then
                    set hx_parse_args__pa_errors to push(hx_parse_args__pa_errors, "--rows must be 1-" + to_text(MAX_ROWS))
                else
                    set hx_parse_args__pa_options.rows to hx_parse_args__pa_parsed
                end
                set hx_parse_args__pa_index to hx_parse_args__pa_index + 1
            else if text.starts_with(hx_parse_args__pa_argument, "-") and hx_parse_args__pa_argument is not "-" then
                set hx_parse_args__pa_errors to push(hx_parse_args__pa_errors, "unknown option: " + hx_sanitize(to_text(hx_parse_args__pa_argument)))
                set hx_parse_args__pa_index to hx_parse_args__pa_index + 1
            else
                set hx_parse_args__pa_positional to push(hx_parse_args__pa_positional, hx_parse_args__pa_argument)
                set hx_parse_args__pa_index to hx_parse_args__pa_index + 1
            end
        end
        if hx_parse_args__pa_options.search is not nothing and hx_parse_args__pa_options.search_hex is not nothing then
            set hx_parse_args__pa_errors to push(hx_parse_args__pa_errors, "use either --search or --search-hex, not both")
        end
        if length(hx_parse_args__pa_positional) > 1 then
            set hx_parse_args__pa_errors to push(hx_parse_args__pa_errors, "expected a single file path, got " + to_text(length(hx_parse_args__pa_positional)))
        end
        if length(hx_parse_args__pa_positional) is 0 then
            if hx_parse_args__pa_options.help is no and hx_parse_args__pa_options.version is no then
                set hx_parse_args__pa_errors to push(hx_parse_args__pa_errors, "missing FILE argument")
            end
        else
            set hx_parse_args__pa_options.path to hx_parse_args__pa_positional[0]
        end
        set hx_parse_args__pa_options.errors to hx_parse_args__pa_errors
        give back hx_parse_args__pa_options
    end
    // ---- Help and entry point --------------------------------------------
    to hx_help_text()
        give back APP_NAME + " " + APP_VERSION + " - hex viewer with colored byte classes, an ASCII panel and offset navigation\n\nUsage:\n  rb run src/app-hexyl.rb [options] FILE\n  rb run src/app-hexyl.rb -i [options] FILE\n  rb run src/app-hexyl.rb - [options] < input\n\nOptions:\n  -o, --offset N        start at byte offset N (decimal, 0x hex, 0b binary, 0o octal)\n  -l, --length N        show at most N bytes from the offset\n  -w, --width N         bytes per line, 1-" + to_text(MAX_WIDTH) + " (default " + to_text(DEFAULT_WIDTH) + ")\n  -r, --rows N          rows per page, 1-" + to_text(MAX_ROWS) + " (default " + to_text(DEFAULT_ROWS) + ")\n  -s, --search TEXT     jump to the first occurrence of UTF-8 text\n      --find TEXT       alias for --search\n  -x, --search-hex HEX  jump to a byte pattern such as \"41 42\" or 0x4142\n      --find-hex HEX    alias for --search-hex\n      --color[=MODE]    color mode: auto, always, or never\n      --no-color        disable ANSI byte coloring (same as --color=never)\n      --plain           print plain text with no ANSI escapes\n  -i, --interactive     start the line-oriented viewer (each key needs Enter)\n      --json            print the visible page as JSON\n  -h, --help            show this help\n  -V, --version         show the version\n\nKeys in interactive mode:\n  n/next, p/prev        page down or up\n  j/down, k/up          scroll one line\n  g/home, G/end         first or last page\n  g OFFSET, :OFFSET     jump to a decimal or 0x offset\n  s/find TEXT           find the next text match (wraps at the end)\n  x/find-hex HEX        find the next hex byte pattern\n  S/find-prev           find the previous match; find-next repeats\n  width N, rows N       change the layout\n  color on|off|auto     toggle byte coloring\n  reload, refresh       re-read the file or refresh the status\n  h/help/?, q/quit      toggle help or quit (a blank line also quits)\n\nByte classes: NUL red, control yellow, whitespace blue, printable green,\nhigh bytes magenta. Without a tty-detection API --color=auto renders plain\ntext; pass --color or --color=always to force ANSI colors. Redblue reads text\nas UTF-8, so files that are not valid UTF-8 are rejected with an error.\nSee docs/ledger/app-hexyl.md for the tracked core limitations."
    end
    to hx_run_tui(state)
        while state.running is yes
            say hx_render_screen(state)
            print "> "
            set hx_run_tui__rt_line to ""
            try
                set hx_run_tui__rt_line to input()
            catch error of Error hx_run_tui__rt_problem
                set hx_run_tui__rt_line to "q"
            end
            set hx_run_tui__rt_outcome to hx_apply_command(state, hx_run_tui__rt_line)
            set state to hx_run_tui__rt_outcome.state
            if hx_run_tui__rt_outcome.output is not nothing then
                say hx_run_tui__rt_outcome.output
            end
            if hx_run_tui__rt_outcome.quit is yes then
                set state.running to no
            end
        end
        say "Goodbye."
        give back nothing
    end
    to main(main_arguments)
        set main_options to hx_parse_args(main_arguments)
        if main_options.help is yes then
            say hx_help_text()
            give back nothing
        end
        if main_options.version is yes then
            say APP_NAME + " " + APP_VERSION
            give back nothing
        end
        if length(main_options.errors) > 0 then
            for each main_problem in main_options.errors
                console.error("Error: " + main_problem)
            end
            console.error("Try '" + APP_NAME + " --help' for usage.")
            give back nothing
        end
        set main_loaded to hx_load_file(main_options.path)
        if main_loaded.ok is no then
            console.error("Error: " + main_loaded.message)
            give back nothing
        end
        set main_state to hx_initial_state(main_options, main_loaded.data)
        if main_options.json is yes then
            say hx_json_escape_unsafe(json.stringify(hx_render_json(main_state)))
            give back nothing
        end
        if main_options.interactive is no then
            say hx_render_screen(main_state)
            give back nothing
        end
        hx_run_tui(main_state)
        give back nothing
    end
    export all
end
