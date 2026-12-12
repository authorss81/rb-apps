// app-hexyl core: a deterministic hex viewer with colored byte classes, an
// ASCII panel, offset/page navigation, plain and JSON renderers, and a
// line-oriented terminal interface. All rendering, classification, parsing,
// and navigation helpers are pure functions so they can be tested without a
// terminal or a real file.
import hexyl_store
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
    constant MAX_GROUP_SIZE to 64
    constant DEFAULT_STORE to ".hexyl-bookmarks.json"
    constant HEX_DIGITS to "0123456789abcdef"
    constant DEFAULT_BORDER to "ascii"
    constant DEFAULT_CHUNK_SIZE to 4096
    constant MAX_CHUNK_SIZE to 1048576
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
        set hx_is_byte__ib_number to math.floor(value)
        if hx_is_byte__ib_number < 0 then
            give back no
        end
        if hx_is_byte__ib_number > 255 then
            give back no
        end
        give back yes
    end
    to hx_fit(value, width)
        if is_text(value) is no or is_number(width) is no then
            give back ""
        end
        set width to math.floor(width)
        if width <= 0 then
            give back ""
        end
        if length(value) >= width then
            give back text.slice(value, 0, width)
        end
        give back text.align(value, width, "left")
    end
    to hx_split_words(value)
        if is_text(value) is no then
            give back []
        end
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
    to hx_hex_byte_case(value, uppercase)
        set hx_hex_byte_case__hc_text to hx_hex_byte(value)
        if uppercase is yes then
            give back text.uppercase(hx_hex_byte_case__hc_text)
        end
        give back hx_hex_byte_case__hc_text
    end
    to hx_hex_digit_count(value)
        if is_number(value) is no then
            give back 1
        end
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
        if is_number(size) is no then
            give back OFFSET_DIGITS
        end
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
        if is_number(width) is no then
            set width to OFFSET_DIGITS
        end
        set width to math.floor(width)
        if width <= 0 then
            give back ""
        end
        set hx_hex_offset__ho_number to 0
        if is_number(value) is yes then
            set hx_hex_offset__ho_number to value
        end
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
    to hx_hex_offset_case(value, width, uppercase)
        set hx_hex_offset_case__oc_text to hx_hex_offset(value, width)
        if uppercase is yes then
            give back text.uppercase(hx_hex_offset_case__oc_text)
        end
        give back hx_hex_offset_case__oc_text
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
    to hx_resolve_offset(value, current)
        set hx_resolve_offset__ro_parsed to hx_parse_offset(value)
        if hx_resolve_offset__ro_parsed is nothing then
            give back nothing
        end
        set hx_resolve_offset__ro_clean to text.trim(to_text(value))
        if text.starts_with(hx_resolve_offset__ro_clean, "+") or text.starts_with(hx_resolve_offset__ro_clean, "-") then
            give back current + hx_resolve_offset__ro_parsed
        end
        give back hx_resolve_offset__ro_parsed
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
    to hx_is_hex_text(value)
        if is_text(value) is no or value is "" then
            give back no
        end
        set hx_is_hex_text__ht_index to 0
        while hx_is_hex_text__ht_index < length(value)
            set hx_is_hex_text__ht_char to text.lowercase(text.slice(value, hx_is_hex_text__ht_index, 1))
            if text.index_of(HEX_DIGITS, hx_is_hex_text__ht_char) is nothing then
                give back no
            end
            set hx_is_hex_text__ht_index to hx_is_hex_text__ht_index + 1
        end
        give back yes
    end
    to hx_parse_hex_dump(source)
        if is_text(source) is no then
            give back {ok: no, data: [], message: "hex dump must be text", lines: 0, skipped: 0}
        end
        set hx_parse_hex_dump__pd_out to []
        set hx_parse_hex_dump__pd_lines to 0
        set hx_parse_hex_dump__pd_skipped to 0
        for each hx_parse_hex_dump__pd_raw_line in text.split(source, "\n")
            set hx_parse_hex_dump__pd_line to text.trim(hx_parse_hex_dump__pd_raw_line)
            if hx_parse_hex_dump__pd_line is not "" then
                set hx_parse_hex_dump__pd_bar to text.index_of(hx_parse_hex_dump__pd_line, "|")
                if hx_parse_hex_dump__pd_bar is not nothing then
                    set hx_parse_hex_dump__pd_line to text.slice(hx_parse_hex_dump__pd_line, 0, hx_parse_hex_dump__pd_bar)
                end
                set hx_parse_hex_dump__pd_compact_colon to no
                set hx_parse_hex_dump__pd_colon_at to text.index_of(hx_parse_hex_dump__pd_line, ":")
                if hx_parse_hex_dump__pd_colon_at is not nothing then
                    set hx_parse_hex_dump__pd_prefix to text.slice(hx_parse_hex_dump__pd_line, 0, hx_parse_hex_dump__pd_colon_at)
                    if hx_is_hex_text(hx_parse_hex_dump__pd_prefix) is yes and length(hx_parse_hex_dump__pd_prefix) >= 4 then
                        set hx_parse_hex_dump__pd_remainder to text.trim(text.slice(hx_parse_hex_dump__pd_line, hx_parse_hex_dump__pd_colon_at + 1, length(hx_parse_hex_dump__pd_line) - hx_parse_hex_dump__pd_colon_at - 1))
                        set hx_parse_hex_dump__pd_line to hx_parse_hex_dump__pd_prefix + " " + hx_parse_hex_dump__pd_remainder
                        set hx_parse_hex_dump__pd_line to text.trim(hx_parse_hex_dump__pd_line)
                        set hx_parse_hex_dump__pd_compact_colon to yes
                    end
                end
                set hx_parse_hex_dump__pd_tokens to hx_split_words(hx_parse_hex_dump__pd_line)
                if length(hx_parse_hex_dump__pd_tokens) > 0 then
                    set hx_parse_hex_dump__pd_first to hx_parse_hex_dump__pd_tokens[0]
                    set hx_parse_hex_dump__pd_offset_text to hx_parse_hex_dump__pd_first
                    set hx_parse_hex_dump__pd_colon to hx_parse_hex_dump__pd_compact_colon
                    if text.ends_with(hx_parse_hex_dump__pd_offset_text, ":") then
                        set hx_parse_hex_dump__pd_offset_text to text.slice(hx_parse_hex_dump__pd_offset_text, 0, length(hx_parse_hex_dump__pd_offset_text) - 1)
                        set hx_parse_hex_dump__pd_colon to yes
                    end
                    set hx_parse_hex_dump__pd_is_offset to no
                    if hx_parse_hex_dump__pd_colon is yes then
                        if hx_is_hex_text(hx_parse_hex_dump__pd_offset_text) is yes then
                            set hx_parse_hex_dump__pd_is_offset to yes
                        end
                    else if length(hx_parse_hex_dump__pd_tokens) > 1 and length(hx_parse_hex_dump__pd_offset_text) >= 6 then
                        if hx_is_hex_text(hx_parse_hex_dump__pd_offset_text) is yes then
                            set hx_parse_hex_dump__pd_is_offset to yes
                        end
                    end
                    if hx_parse_hex_dump__pd_is_offset is yes then
                        if hx_parse_hex_dump__pd_bar is nothing then
                            if hx_parse_hex_dump__pd_colon is yes then
                                set hx_parse_hex_dump__pd_ascii to text.index_of(hx_parse_hex_dump__pd_line, "  ")
                                if hx_parse_hex_dump__pd_ascii is not nothing then
                                    set hx_parse_hex_dump__pd_line to text.slice(hx_parse_hex_dump__pd_line, 0, hx_parse_hex_dump__pd_ascii)
                                    set hx_parse_hex_dump__pd_tokens to hx_split_words(hx_parse_hex_dump__pd_line)
                                end
                            end
                            set hx_parse_hex_dump__pd_gt to text.index_of(hx_parse_hex_dump__pd_line, ">")
                            if hx_parse_hex_dump__pd_gt is not nothing then
                                set hx_parse_hex_dump__pd_line to text.slice(hx_parse_hex_dump__pd_line, 0, hx_parse_hex_dump__pd_gt)
                                set hx_parse_hex_dump__pd_tokens to hx_split_words(hx_parse_hex_dump__pd_line)
                            end
                        end
                        set hx_parse_hex_dump__pd_tokens to skip(hx_parse_hex_dump__pd_tokens, 1)
                    end
                end
                set hx_parse_hex_dump__pd_line_bytes to 0
                for each hx_parse_hex_dump__pd_token in hx_parse_hex_dump__pd_tokens
                    if hx_parse_hex_dump__pd_token is not "*" then
                        set hx_parse_hex_dump__pd_clean to hx_parse_hex_dump__pd_token
                        if text.starts_with(text.lowercase(hx_parse_hex_dump__pd_clean), "0x") then
                            set hx_parse_hex_dump__pd_clean to text.slice(hx_parse_hex_dump__pd_clean, 2, length(hx_parse_hex_dump__pd_clean) - 2)
                        end
                        set hx_parse_hex_dump__pd_bytes to hx_parse_hex_pattern(hx_parse_hex_dump__pd_clean)
                        if hx_parse_hex_dump__pd_bytes is nothing then
                            set hx_parse_hex_dump__pd_skipped to hx_parse_hex_dump__pd_skipped + 1
                        else
                            for each hx_parse_hex_dump__pd_byte in hx_parse_hex_dump__pd_bytes
                                set hx_parse_hex_dump__pd_out to push(hx_parse_hex_dump__pd_out, hx_parse_hex_dump__pd_byte)
                                set hx_parse_hex_dump__pd_line_bytes to hx_parse_hex_dump__pd_line_bytes + 1
                            end
                        end
                    end
                end
                if hx_parse_hex_dump__pd_line_bytes > 0 then
                    set hx_parse_hex_dump__pd_lines to hx_parse_hex_dump__pd_lines + 1
                end
            end
        end
        if length(hx_parse_hex_dump__pd_out) is 0 then
            give back {ok: no, data: [], message: "no hex bytes found", lines: hx_parse_hex_dump__pd_lines, skipped: hx_parse_hex_dump__pd_skipped}
        end
        give back {ok: yes, data: hx_parse_hex_dump__pd_out, message: "decoded " + to_text(length(hx_parse_hex_dump__pd_out)) + " byte(s)", lines: hx_parse_hex_dump__pd_lines, skipped: hx_parse_hex_dump__pd_skipped}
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
        set offset to math.floor(offset)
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
        if is_number(size) is no then
            give back 0
        end
        if size <= 0 then
            give back 0
        end
        if is_number(value) is no then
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
        if is_number(rows) is no then
            give back 0
        end
        if is_number(width) is no then
            give back 0
        end
        if rows <= 0 then
            give back 0
        end
        if width <= 0 then
            give back 0
        end
        give back math.floor(rows) * math.floor(width)
    end
    to hx_page_count(size, rows, width)
        if is_number(size) is no then
            give back 0
        end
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
        if is_number(size) is no then
            give back 0
        end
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
        if is_number(size) is no then
            give back 0
        end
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
        if is_number(offset) is no or is_number(size) is no then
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
        if is_number(offset) is no then
            give back 0
        end
        set hx_prev_page_offset__pp_bytes to hx_page_bytes(rows, width)
        give back hx_clamp_offset(offset - hx_prev_page_offset__pp_bytes, size)
    end
    to hx_line_down_offset(offset, size, width)
        if is_number(offset) is no or is_number(width) is no then
            give back hx_clamp_offset(offset, size)
        end
        give back hx_clamp_offset(offset + width, size)
    end
    to hx_line_up_offset(offset, size, width)
        if is_number(offset) is no or is_number(width) is no then
            give back hx_clamp_offset(offset, size)
        end
        give back hx_clamp_offset(offset - width, size)
    end
    // ---- Row, page, and JSON rendering -----------------------------------
    to hx_byte_or_nothing(data, index, finish)
        if is_list(data) is no or is_number(index) is no or is_number(finish) is no then
            give back nothing
        end
        set index to math.floor(index)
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
    // ---- Border styles and chunked byte sources --------------------------
    to hx_normalize_border(value)
        if is_text(value) is no then
            give back nothing
        end
        set hx_normalize_border__nb_text to text.lowercase(text.trim(value))
        if hx_normalize_border__nb_text is "" or hx_normalize_border__nb_text is "ascii" or hx_normalize_border__nb_text is "pipe" or hx_normalize_border__nb_text is "default" or hx_normalize_border__nb_text is "on" then
            give back "ascii"
        end
        if hx_normalize_border__nb_text is "unicode" or hx_normalize_border__nb_text is "utf8" or hx_normalize_border__nb_text is "box" or hx_normalize_border__nb_text is "line" then
            give back "unicode"
        end
        if hx_normalize_border__nb_text is "none" or hx_normalize_border__nb_text is "off" or hx_normalize_border__nb_text is "plain" or hx_normalize_border__nb_text is "0" then
            give back "none"
        end
        give back nothing
    end
    to hx_border_mark(value)
        set hx_border_mark__bm_style to hx_normalize_border(value)
        if hx_border_mark__bm_style is "none" then
            give back ""
        end
        if hx_border_mark__bm_style is "unicode" then
            give back bytes.text([226, 148, 130])
        end
        give back "|"
    end
    to hx_sidebar_text(value, border, content)
        set hx_sidebar_text__st_mark to hx_border_mark(border)
        if hx_sidebar_text__st_mark is "" then
            give back value + "  " + content
        end
        give back value + "  " + hx_sidebar_text__st_mark + content + hx_sidebar_text__st_mark
    end
    to hx_view_border(view)
        set hx_view_border__vb_style to DEFAULT_BORDER
        if is_record(view) is yes then
            set hx_view_border__vb_seen to nothing
            try
                set hx_view_border__vb_seen to hx_normalize_border(view.border)
            catch error of Error hx_view_border__vb_problem
                set hx_view_border__vb_seen to nothing
            end
            if hx_view_border__vb_seen is not nothing then
                set hx_view_border__vb_style to hx_view_border__vb_seen
            end
        end
        give back hx_view_border__vb_style
    end
    to hx_state_border(state)
        set hx_state_border__sb_style to DEFAULT_BORDER
        if is_record(state) is yes then
            set hx_state_border__sb_seen to nothing
            try
                set hx_state_border__sb_seen to hx_normalize_border(state.border)
            catch error of Error hx_state_border__sb_problem
                set hx_state_border__sb_seen to nothing
            end
            if hx_state_border__sb_seen is not nothing then
                set hx_state_border__sb_style to hx_state_border__sb_seen
            end
        end
        give back hx_state_border__sb_style
    end
    to hx_chunk_size(value)
        if is_number(value) is no then
            give back DEFAULT_CHUNK_SIZE
        end
        set hx_chunk_size__cs_number to math.floor(value)
        if hx_chunk_size__cs_number < 1 then
            give back DEFAULT_CHUNK_SIZE
        end
        if hx_chunk_size__cs_number > MAX_CHUNK_SIZE then
            give back MAX_CHUNK_SIZE
        end
        give back hx_chunk_size__cs_number
    end
    to hx_read_chunk(data, index, chunk_size)
        set hx_read_chunk__rc_step to hx_chunk_size(chunk_size)
        if is_list(data) is no then
            give back {ok: no, index: 0, offset: 0, size: 0, request_size: hx_read_chunk__rc_step, short: yes, eof: yes, data: []}
        end
        if is_number(index) is no then
            give back {ok: no, index: 0, offset: 0, size: 0, request_size: hx_read_chunk__rc_step, short: yes, eof: yes, data: []}
        end
        set hx_read_chunk__rc_index to math.floor(index)
        if hx_read_chunk__rc_index < 0 then
            give back {ok: no, index: 0, offset: 0, size: 0, request_size: hx_read_chunk__rc_step, short: yes, eof: yes, data: []}
        end
        set hx_read_chunk__rc_size to length(data)
        set hx_read_chunk__rc_offset to hx_read_chunk__rc_index * hx_read_chunk__rc_step
        if hx_read_chunk__rc_offset > hx_read_chunk__rc_size then
            set hx_read_chunk__rc_offset to hx_read_chunk__rc_size
        end
        set hx_read_chunk__rc_count to hx_read_chunk__rc_step
        if hx_read_chunk__rc_size - hx_read_chunk__rc_offset < hx_read_chunk__rc_count then
            set hx_read_chunk__rc_count to hx_read_chunk__rc_size - hx_read_chunk__rc_offset
        end
        if hx_read_chunk__rc_count < 0 then
            set hx_read_chunk__rc_count to 0
        end
        set hx_read_chunk__rc_data to []
        set hx_read_chunk__rc_at to 0
        while hx_read_chunk__rc_at < hx_read_chunk__rc_count
            set hx_read_chunk__rc_data to push(hx_read_chunk__rc_data, data[hx_read_chunk__rc_offset + hx_read_chunk__rc_at])
            set hx_read_chunk__rc_at to hx_read_chunk__rc_at + 1
        end
        give back {ok: yes, index: hx_read_chunk__rc_index, offset: hx_read_chunk__rc_offset, size: hx_read_chunk__rc_count, request_size: hx_read_chunk__rc_step, short: hx_read_chunk__rc_count < hx_read_chunk__rc_step, eof: hx_read_chunk__rc_offset + hx_read_chunk__rc_count >= hx_read_chunk__rc_size, data: hx_read_chunk__rc_data}
    end
    to hx_chunk_data(data, chunk_size)
        set hx_chunk_data__cd_chunks to []
        if is_list(data) is no then
            give back hx_chunk_data__cd_chunks
        end
        set hx_chunk_data__cd_step to hx_chunk_size(chunk_size)
        set hx_chunk_data__cd_offset to 0
        while hx_chunk_data__cd_offset < length(data)
            set hx_chunk_data__cd_chunk to hx_read_chunk(data, math.floor(hx_chunk_data__cd_offset / hx_chunk_data__cd_step), hx_chunk_data__cd_step)
            if hx_chunk_data__cd_chunk.size <= 0 then
                break
            end
            set hx_chunk_data__cd_chunks to push(hx_chunk_data__cd_chunks, hx_chunk_data__cd_chunk)
            set hx_chunk_data__cd_offset to hx_chunk_data__cd_chunk.offset + hx_chunk_data__cd_chunk.size
        end
        give back hx_chunk_data__cd_chunks
    end
    to hx_window_bounds(data, offset, length_value)
        set hx_window_bounds__wb_size to 0
        if is_list(data) is yes then
            set hx_window_bounds__wb_size to length(data)
        end
        set hx_window_bounds__wb_start to 0
        if is_number(offset) is yes then
            if offset > 0 then
                set hx_window_bounds__wb_start to math.floor(offset)
            end
        end
        if hx_window_bounds__wb_start > hx_window_bounds__wb_size then
            set hx_window_bounds__wb_start to hx_window_bounds__wb_size
        end
        set hx_window_bounds__wb_finish to hx_window_bounds__wb_size
        if is_number(length_value) is yes then
            set hx_window_bounds__wb_want to math.floor(length_value)
            if hx_window_bounds__wb_want < 0 then
                set hx_window_bounds__wb_want to 0
            end
            set hx_window_bounds__wb_finish to hx_window_bounds__wb_start + hx_window_bounds__wb_want
            if hx_window_bounds__wb_finish > hx_window_bounds__wb_size then
                set hx_window_bounds__wb_finish to hx_window_bounds__wb_size
            end
        end
        give back {start: hx_window_bounds__wb_start, finish: hx_window_bounds__wb_finish, size: hx_window_bounds__wb_size}
    end
    to hx_collect_window(data, offset, length_value, chunk_size)
        set hx_collect_window__cw_bounds to hx_window_bounds(data, offset, length_value)
        set hx_collect_window__cw_step to hx_chunk_size(chunk_size)
        set hx_collect_window__cw_data to []
        set hx_collect_window__cw_chunks to 0
        set hx_collect_window__cw_short to no
        set hx_collect_window__cw_cursor to hx_collect_window__cw_bounds.start
        while hx_collect_window__cw_cursor < hx_collect_window__cw_bounds.finish
            set hx_collect_window__cw_chunk to hx_read_chunk(data, math.floor(hx_collect_window__cw_cursor / hx_collect_window__cw_step), hx_collect_window__cw_step)
            if hx_collect_window__cw_chunk.ok is no or hx_collect_window__cw_chunk.size <= 0 then
                break
            end
            set hx_collect_window__cw_chunks to hx_collect_window__cw_chunks + 1
            if hx_collect_window__cw_chunk.short is yes then
                set hx_collect_window__cw_short to yes
            end
            set hx_collect_window__cw_chunk_end to hx_collect_window__cw_chunk.offset + hx_collect_window__cw_chunk.size
            set hx_collect_window__cw_to to hx_collect_window__cw_bounds.finish
            if hx_collect_window__cw_to > hx_collect_window__cw_chunk_end then
                set hx_collect_window__cw_to to hx_collect_window__cw_chunk_end
            end
            set hx_collect_window__cw_at to hx_collect_window__cw_cursor
            while hx_collect_window__cw_at < hx_collect_window__cw_to
                set hx_collect_window__cw_data to push(hx_collect_window__cw_data, hx_collect_window__cw_chunk.data[hx_collect_window__cw_at - hx_collect_window__cw_chunk.offset])
                set hx_collect_window__cw_at to hx_collect_window__cw_at + 1
            end
            set hx_collect_window__cw_cursor to hx_collect_window__cw_to
        end
        give back {ok: yes, data: hx_collect_window__cw_data, offset: hx_collect_window__cw_bounds.start, size: length(hx_collect_window__cw_data), source_size: hx_collect_window__cw_bounds.size, chunks: hx_collect_window__cw_chunks, short: hx_collect_window__cw_short, message: ""}
    end
    to hx_default_view()
        give back {uppercase: no, group_size: GROUP_SIZE, show_ascii: yes, squeeze: no, border: DEFAULT_BORDER}
    end
    to hx_view_from_state(state)
        give back {uppercase: state.uppercase, group_size: state.group_size, show_ascii: state.show_ascii, squeeze: state.squeeze, border: hx_state_border(state)}
    end
    to hx_view_is_default(view)
        if is_record(view) is no then
            give back no
        end
        if view.uppercase is no and view.group_size is GROUP_SIZE and view.show_ascii is yes and view.squeeze is no and hx_view_border(view) is DEFAULT_BORDER then
            give back yes
        end
        give back no
    end
    to hx_cell_in_match(index, match, match_length)
        if is_number(index) is no or is_number(match) is no or is_number(match_length) is no then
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
    to hx_render_line(data, offset, width, use_color, finish)
        give back hx_render_line_range(data, offset, width, use_color, finish, nothing, 0)
    end
    to hx_render_line_view(data, offset, width, use_color, finish, match, match_length, view)
        set hx_render_line_view__lv_cells to []
        set hx_render_line_view__lv_ascii to []
        set hx_render_line_view__lv_index to 0
        while hx_render_line_view__lv_index < width
            set hx_render_line_view__lv_value to hx_byte_or_nothing(data, offset + hx_render_line_view__lv_index, finish)
            if hx_render_line_view__lv_value is nothing then
                set hx_render_line_view__lv_cells to push(hx_render_line_view__lv_cells, "  ")
                set hx_render_line_view__lv_ascii to push(hx_render_line_view__lv_ascii, " ")
            else
                set hx_render_line_view__lv_class to hx_byte_class(hx_render_line_view__lv_value)
                set hx_render_line_view__lv_hex to hx_hex_byte_case(hx_render_line_view__lv_value, view.uppercase)
                set hx_render_line_view__lv_char to hx_printable(hx_render_line_view__lv_value)
                set hx_render_line_view__lv_hit to hx_cell_in_match(offset + hx_render_line_view__lv_index, match, match_length)
                set hx_render_line_view__lv_hex to hx_style_cell(hx_render_line_view__lv_hex, hx_render_line_view__lv_class, use_color, hx_render_line_view__lv_hit)
                set hx_render_line_view__lv_char to hx_style_cell(hx_render_line_view__lv_char, hx_render_line_view__lv_class, use_color, hx_render_line_view__lv_hit)
                set hx_render_line_view__lv_cells to push(hx_render_line_view__lv_cells, hx_render_line_view__lv_hex)
                set hx_render_line_view__lv_ascii to push(hx_render_line_view__lv_ascii, hx_render_line_view__lv_char)
            end
            if view.group_size > 0 then
                if (hx_render_line_view__lv_index + 1) % view.group_size is 0 and hx_render_line_view__lv_index + 1 < width then
                    set hx_render_line_view__lv_cells to push(hx_render_line_view__lv_cells, "")
                end
            end
            set hx_render_line_view__lv_index to hx_render_line_view__lv_index + 1
        end
        set hx_render_line_view__lv_text to hx_hex_offset_case(offset, hx_offset_field_width(length(data)), view.uppercase) + "  " + text.join(hx_render_line_view__lv_cells, " ")
        if view.show_ascii is yes then
            set hx_render_line_view__lv_text to hx_sidebar_text(hx_render_line_view__lv_text, hx_view_border(view), text.join(hx_render_line_view__lv_ascii, ""))
        end
        give back hx_render_line_view__lv_text
    end
    // ---- Bounded streaming and pager integration -------------------------
    // These helpers render a window one row at a time. Each row copies at most
    // one chunk-sized slice, so the pager and --stream paths never build a
    // second full copy of the input window.
    to hx_stream_finish(state)
        if is_number(state.size) is no then
            give back 0
        end
        if state.limit is nothing then
            give back state.size
        end
        if is_number(state.limit) is no then
            give back state.size
        end
        if is_number(state.offset) is no then
            give back 0
        end
        set hx_stream_finish__sf_finish to state.offset + state.limit
        if hx_stream_finish__sf_finish > state.size then
            set hx_stream_finish__sf_finish to state.size
        end
        if hx_stream_finish__sf_finish < state.offset then
            set hx_stream_finish__sf_finish to state.offset
        end
        give back hx_stream_finish__sf_finish
    end
    to hx_stream_byte_at(data, source_size, offset, finish, index, row)
        if is_number(source_size) is no or is_number(offset) is no or is_number(finish) is no or is_number(index) is no then
            give back nothing
        end
        if is_record(row) is no then
            give back nothing
        end
        set hx_stream_byte_at__sba_at to offset + index
        if hx_stream_byte_at__sba_at >= source_size then
            give back nothing
        end
        if hx_stream_byte_at__sba_at >= finish then
            give back nothing
        end
        if is_list(row.data) is no then
            give back nothing
        end
        set hx_stream_byte_at__sba_relative to hx_stream_byte_at__sba_at - row.offset
        if hx_stream_byte_at__sba_relative < 0 then
            give back nothing
        end
        if hx_stream_byte_at__sba_relative >= length(row.data) then
            give back nothing
        end
        give back row.data[hx_stream_byte_at__sba_relative]
    end
    to hx_stream_render_row(data, offset, width, use_color, finish, match, match_length, view, source_size, chunk_size)
        set hx_stream_render_row__sr_row to hx_collect_window(data, offset, width, chunk_size)
        set hx_stream_render_row__sr_cells to []
        set hx_stream_render_row__sr_ascii to []
        set hx_stream_render_row__sr_index to 0
        while hx_stream_render_row__sr_index < width
            set hx_stream_render_row__sr_value to hx_stream_byte_at(data, source_size, offset, finish, hx_stream_render_row__sr_index, hx_stream_render_row__sr_row)
            if hx_stream_render_row__sr_value is nothing then
                set hx_stream_render_row__sr_cells to push(hx_stream_render_row__sr_cells, "  ")
                set hx_stream_render_row__sr_ascii to push(hx_stream_render_row__sr_ascii, " ")
            else
                set hx_stream_render_row__sr_class to hx_byte_class(hx_stream_render_row__sr_value)
                set hx_stream_render_row__sr_hex to hx_hex_byte_case(hx_stream_render_row__sr_value, view.uppercase)
                set hx_stream_render_row__sr_char to hx_printable(hx_stream_render_row__sr_value)
                set hx_stream_render_row__sr_hit to hx_cell_in_match(offset + hx_stream_render_row__sr_index, match, match_length)
                set hx_stream_render_row__sr_hex to hx_style_cell(hx_stream_render_row__sr_hex, hx_stream_render_row__sr_class, use_color, hx_stream_render_row__sr_hit)
                set hx_stream_render_row__sr_char to hx_style_cell(hx_stream_render_row__sr_char, hx_stream_render_row__sr_class, use_color, hx_stream_render_row__sr_hit)
                set hx_stream_render_row__sr_cells to push(hx_stream_render_row__sr_cells, hx_stream_render_row__sr_hex)
                set hx_stream_render_row__sr_ascii to push(hx_stream_render_row__sr_ascii, hx_stream_render_row__sr_char)
            end
            if view.group_size > 0 then
                if (hx_stream_render_row__sr_index + 1) % view.group_size is 0 and hx_stream_render_row__sr_index + 1 < width then
                    set hx_stream_render_row__sr_cells to push(hx_stream_render_row__sr_cells, "")
                end
            end
            set hx_stream_render_row__sr_index to hx_stream_render_row__sr_index + 1
        end
        set hx_stream_render_row__sr_text to hx_hex_offset_case(offset, hx_offset_field_width(source_size), view.uppercase) + "  " + text.join(hx_stream_render_row__sr_cells, " ")
        if view.show_ascii is yes then
            set hx_stream_render_row__sr_text to hx_sidebar_text(hx_stream_render_row__sr_text, hx_view_border(view), text.join(hx_stream_render_row__sr_ascii, ""))
        end
        give back hx_stream_render_row__sr_text
    end
    to hx_stream_lines(data, offset, rows, width, use_color, finish, match, match_length, view, source_size, chunk_size)
        set hx_stream_lines__sl_lines to []
        if is_list(data) is no then
            give back hx_stream_lines__sl_lines
        end
        if is_number(rows) is no then
            give back hx_stream_lines__sl_lines
        end
        if is_number(width) is no then
            give back hx_stream_lines__sl_lines
        end
        set hx_stream_lines__sl_rows to math.floor(rows)
        set hx_stream_lines__sl_width to math.floor(width)
        if hx_stream_lines__sl_rows < 1 or hx_stream_lines__sl_width < 1 then
            give back hx_stream_lines__sl_lines
        end
        set hx_stream_lines__sl_size to source_size
        if is_number(hx_stream_lines__sl_size) is no then
            set hx_stream_lines__sl_size to length(data)
        end
        set hx_stream_lines__sl_finish to finish
        if is_number(hx_stream_lines__sl_finish) is no then
            set hx_stream_lines__sl_finish to hx_stream_lines__sl_size
        end
        set hx_stream_lines__sl_row to 0
        while hx_stream_lines__sl_row < hx_stream_lines__sl_rows
            set hx_stream_lines__sl_line_offset to offset + hx_stream_lines__sl_row * hx_stream_lines__sl_width
            if hx_stream_lines__sl_line_offset >= hx_stream_lines__sl_size then
                break
            end
            if hx_stream_lines__sl_line_offset >= hx_stream_lines__sl_finish then
                break
            end
            set hx_stream_lines__sl_lines to push(hx_stream_lines__sl_lines, hx_stream_render_row(data, hx_stream_lines__sl_line_offset, hx_stream_lines__sl_width, use_color, hx_stream_lines__sl_finish, match, match_length, view, hx_stream_lines__sl_size, chunk_size))
            set hx_stream_lines__sl_row to hx_stream_lines__sl_row + 1
        end
        give back hx_stream_lines__sl_lines
    end
    to hx_stream_page_lines(state, offset)
        set hx_stream_page_lines__spl_view to hx_view_from_state(state)
        give back hx_stream_lines(state.data, offset, state.rows, state.width, state.use_color, hx_stream_finish(state), state.search_match, state.search_length, hx_stream_page_lines__spl_view, state.size, state.chunk_size)
    end
    to hx_render_stream(state)
        set hx_render_stream__rs_lines to []
        if is_list(state.data) is no then
            give back ""
        end
        set hx_render_stream__rs_finish to hx_stream_finish(state)
        set hx_render_stream__rs_width to state.width
        if is_number(hx_render_stream__rs_width) is no then
            set hx_render_stream__rs_width to DEFAULT_WIDTH
        end
        set hx_render_stream__rs_width to math.floor(hx_render_stream__rs_width)
        if hx_render_stream__rs_width < 1 then
            set hx_render_stream__rs_width to DEFAULT_WIDTH
        end
        set hx_render_stream__rs_view to hx_view_from_state(state)
        set hx_render_stream__rs_offset to state.offset
        while hx_render_stream__rs_offset < state.size and hx_render_stream__rs_offset < hx_render_stream__rs_finish
            set hx_render_stream__rs_rows to hx_stream_lines(state.data, hx_render_stream__rs_offset, 1, hx_render_stream__rs_width, state.use_color, hx_render_stream__rs_finish, state.search_match, state.search_length, hx_render_stream__rs_view, state.size, state.chunk_size)
            if length(hx_render_stream__rs_rows) is 0 then
                break
            end
            for each hx_render_stream__rs_line in hx_render_stream__rs_rows
                set hx_render_stream__rs_lines to push(hx_render_stream__rs_lines, hx_render_stream__rs_line)
            end
            set hx_render_stream__rs_offset to hx_render_stream__rs_offset + hx_render_stream__rs_width
        end
        give back text.join(hx_render_stream__rs_lines, "\n")
    end
    to hx_copy_state(state)
        give back {path: state.path, data: state.data, size: state.size, offset: state.offset, width: state.width, rows: state.rows, use_color: state.use_color, color_mode: state.color_mode, limit: state.limit, message: state.message, running: state.running, show_help: state.show_help, search: state.search, search_hex: state.search_hex, search_kind: state.search_kind, search_length: state.search_length, search_match: state.search_match, uppercase: state.uppercase, group_size: state.group_size, show_ascii: state.show_ascii, squeeze: state.squeeze, border: hx_state_border(state), chunk_size: state.chunk_size, store_file: state.store_file, store: state.store, store_digest: state.store_digest}
    end
    to hx_pager_page_state(state, offset, finish)
        set hx_pager_page_state__ps_page to hx_copy_state(state)
        set hx_pager_page_state__ps_page.offset to offset
        set hx_pager_page_state__ps_step to 1
        if is_number(state.rows) is yes and is_number(state.width) is yes then
            set hx_pager_page_state__ps_step to state.rows * state.width
        else if is_number(state.width) is yes then
            set hx_pager_page_state__ps_step to state.width
        end
        set hx_pager_page_state__ps_step to math.floor(hx_pager_page_state__ps_step)
        if hx_pager_page_state__ps_step < 1 then
            set hx_pager_page_state__ps_step to 1
        end
        set hx_pager_page_state__ps_page.limit to finish - offset
        if hx_pager_page_state__ps_page.limit > hx_pager_page_state__ps_step then
            set hx_pager_page_state__ps_page.limit to hx_pager_page_state__ps_step
        end
        if hx_pager_page_state__ps_page.limit < 0 then
            set hx_pager_page_state__ps_page.limit to 0
        end
        give back hx_pager_page_state__ps_page
    end
    to hx_rows_equal(data, left, right, count)
        if is_list(data) is no or is_number(left) is no or is_number(right) is no or is_number(count) is no then
            give back no
        end
        set left to math.floor(left)
        set right to math.floor(right)
        set count to math.floor(count)
        if count < 0 or left < 0 or right < 0 then
            give back no
        end
        if left + count > length(data) or right + count > length(data) then
            give back no
        end
        set hx_rows_equal__re_index to 0
        while hx_rows_equal__re_index < count
            if data[left + hx_rows_equal__re_index] is not data[right + hx_rows_equal__re_index] then
                give back no
            end
            set hx_rows_equal__re_index to hx_rows_equal__re_index + 1
        end
        give back yes
    end
    to hx_render_row(data, offset, width)
        give back hx_render_line(data, offset, width, no, length(data))
    end
    to hx_render_colored_row(data, offset, width)
        give back hx_render_line(data, offset, width, yes, length(data))
    end
    to hx_column_header_sized(width, offset_width)
        if is_number(width) is no then
            set width to 0
        end
        set width to math.floor(width)
        if width < 0 then
            set width to 0
        end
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
    to hx_column_header_view(width, offset_width, view)
        if is_number(width) is no then
            set width to 0
        end
        set width to math.floor(width)
        if width < 0 then
            set width to 0
        end
        if is_record(view) is no then
            set view to hx_default_view()
        end
        set hx_column_header_view__cv_cells to []
        set hx_column_header_view__cv_index to 0
        while hx_column_header_view__cv_index < width
            set hx_column_header_view__cv_cells to push(hx_column_header_view__cv_cells, hx_hex_byte_case(hx_column_header_view__cv_index, view.uppercase))
            if view.group_size > 0 then
                if (hx_column_header_view__cv_index + 1) % view.group_size is 0 and hx_column_header_view__cv_index + 1 < width then
                    set hx_column_header_view__cv_cells to push(hx_column_header_view__cv_cells, "")
                end
            end
            set hx_column_header_view__cv_index to hx_column_header_view__cv_index + 1
        end
        set hx_column_header_view__cv_text to hx_fit("Offset", offset_width) + "  " + text.join(hx_column_header_view__cv_cells, " ")
        if view.show_ascii is yes then
            set hx_column_header_view__cv_text to hx_sidebar_text(hx_column_header_view__cv_text, hx_view_border(view), hx_fit("ASCII", width))
        end
        give back hx_column_header_view__cv_text
    end
    to hx_column_header(width)
        give back hx_column_header_sized(width, OFFSET_DIGITS)
    end
    to hx_page_slice(data, offset, rows, width, use_color, finish, match, match_length)
        if is_number(rows) is no or is_number(width) is no then
            give back []
        end
        set rows to math.floor(rows)
        set width to math.floor(width)
        if rows < 1 or width < 1 then
            give back []
        end
        if is_number(offset) is no then
            give back []
        end
        if is_number(finish) is no then
            set finish to length(data)
        end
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
    to hx_page_slice_view(data, offset, rows, width, use_color, finish, match, match_length, view)
        if is_number(rows) is no or is_number(width) is no then
            give back []
        end
        set rows to math.floor(rows)
        set width to math.floor(width)
        if rows < 1 or width < 1 then
            give back []
        end
        if is_number(offset) is no then
            give back []
        end
        if is_number(finish) is no then
            set finish to length(data)
        end
        if is_record(view) is no then
            set view to hx_default_view()
        end
        set hx_page_slice_view__pv_lines to []
        set hx_page_slice_view__pv_row to 0
        set hx_page_slice_view__pv_last to offset
        set hx_page_slice_view__pv_squeezing to no
        while hx_page_slice_view__pv_row < rows
            set hx_page_slice_view__pv_line_offset to offset + hx_page_slice_view__pv_row * width
            if hx_page_slice_view__pv_line_offset >= length(data) then
                break
            end
            if hx_page_slice_view__pv_line_offset >= finish then
                break
            end
            set hx_page_slice_view__pv_can_squeeze to no
            if view.squeeze is yes and hx_page_slice_view__pv_row > 0 then
                if hx_page_slice_view__pv_line_offset + width <= finish and hx_page_slice_view__pv_line_offset + width <= length(data) then
                    if hx_page_slice_view__pv_last + width <= length(data) then
                        set hx_page_slice_view__pv_can_squeeze to yes
                    end
                end
            end
            if hx_page_slice_view__pv_can_squeeze is yes and hx_rows_equal(data, hx_page_slice_view__pv_line_offset, hx_page_slice_view__pv_last, width) is yes then
                if hx_page_slice_view__pv_squeezing is no then
                    set hx_page_slice_view__pv_lines to push(hx_page_slice_view__pv_lines, "*")
                    set hx_page_slice_view__pv_squeezing to yes
                end
            else
                set hx_page_slice_view__pv_squeezing to no
                set hx_page_slice_view__pv_lines to push(hx_page_slice_view__pv_lines, hx_render_line_view(data, hx_page_slice_view__pv_line_offset, width, use_color, finish, match, match_length, view))
                set hx_page_slice_view__pv_last to hx_page_slice_view__pv_line_offset
            end
            set hx_page_slice_view__pv_row to hx_page_slice_view__pv_row + 1
        end
        give back hx_page_slice_view__pv_lines
    end
    to hx_render_page_lines(data, offset, rows, width, use_color, finish)
        give back hx_page_slice(data, offset, rows, width, use_color, finish, nothing, 0)
    end
    to hx_render_page(data, offset, rows, width, use_color)
        give back text.join(hx_render_page_lines(data, offset, rows, width, use_color, length(data)), "\n")
    end
    // ---- Viewer state ----------------------------------------------------
    to hx_default_options()
        give back {path: nothing, offset: 0, length: nothing, width: DEFAULT_WIDTH, rows: DEFAULT_ROWS, color: "auto", json: no, interactive: no, help: no, version: no, search: nothing, search_hex: nothing, uppercase: no, group_size: GROUP_SIZE, show_ascii: yes, squeeze: no, border: DEFAULT_BORDER, chunk_size: DEFAULT_CHUNK_SIZE, store_file: nothing, bookmark: nothing, goto_bookmark: nothing, list_bookmarks: no, save_session: no, restore_session: no, reverse: no, output: nothing, stats: no, check_store: no, repair_store: no, prune_store: no, merge_store: nothing, hex_input: nothing, pager: no, stream: no, errors: []}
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
        if is_number(state.size) is no then
            give back 0
        end
        if state.limit is nothing then
            give back state.size
        end
        if is_number(state.limit) is no then
            give back state.size
        end
        if is_number(state.offset) is no then
            give back 0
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
        import hexyl_store
        set hx_initial_state__is_use_color to no
        if options.color is "always" then
            set hx_initial_state__is_use_color to yes
        end
        set hx_initial_state__is_kind to "text"
        if options.search_hex is not nothing then
            set hx_initial_state__is_kind to "hex"
        end
        set hx_initial_state__is_state to {path: options.path, data: data, size: length(data), offset: hx_clamp_offset(options.offset, length(data)), width: options.width, rows: options.rows, use_color: hx_initial_state__is_use_color, color_mode: options.color, limit: options.length, message: "", running: yes, show_help: no, search: options.search, search_hex: options.search_hex, search_kind: hx_initial_state__is_kind, search_length: 0, search_match: nothing, uppercase: options.uppercase, group_size: options.group_size, show_ascii: options.show_ascii, squeeze: options.squeeze, border: hx_state_border(options), chunk_size: hx_chunk_size(options.chunk_size), store_file: options.store_file, store: hexyl_store.hs_default(), store_digest: ""}
        if options.store_file is not nothing then
            set hx_initial_state__is_loaded to hexyl_store.hs_store_read(to_text(options.store_file))
            if hx_initial_state__is_loaded.ok is yes then
                set hx_initial_state__is_state.store to hx_initial_state__is_loaded.store
                if hx_initial_state__is_loaded.fresh is not yes then
                    set hx_initial_state__is_state.store_digest to hexyl_store.hs_store_digest(hx_initial_state__is_loaded.store)
                end
            end
        end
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
        set hx_render_screen__rs_view to hx_view_from_state(state)
        set hx_render_screen__rs_lines to push(hx_render_screen__rs_lines, hx_column_header_view(state.width, hx_offset_field_width(state.size), hx_render_screen__rs_view))
        set hx_render_screen__rs_body to hx_page_slice_view(state.data, state.offset, state.rows, state.width, state.use_color, hx_visible_finish(state), state.search_match, state.search_length, hx_render_screen__rs_view)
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
    to hx_pager_pages(state)
        set hx_pager_pages__pp_pages to []
        if is_list(state.data) is no then
            give back hx_pager_pages__pp_pages
        end
        set hx_pager_pages__pp_finish to hx_visible_finish(state)
        set hx_pager_pages__pp_offset to state.offset
        if hx_pager_pages__pp_finish <= hx_pager_pages__pp_offset then
            give back push(hx_pager_pages__pp_pages, hx_render_screen(state))
        end
        set hx_pager_pages__pp_step to 1
        if is_number(state.rows) is yes and is_number(state.width) is yes then
            set hx_pager_pages__pp_step to state.rows * state.width
        else if is_number(state.width) is yes then
            set hx_pager_pages__pp_step to state.width
        end
        set hx_pager_pages__pp_step to math.floor(hx_pager_pages__pp_step)
        if hx_pager_pages__pp_step < 1 then
            set hx_pager_pages__pp_step to 1
        end
        while hx_pager_pages__pp_offset < hx_pager_pages__pp_finish
            set hx_pager_pages__pp_page to hx_pager_page_state(state, hx_pager_pages__pp_offset, hx_pager_pages__pp_finish)
            set hx_pager_pages__pp_pages to push(hx_pager_pages__pp_pages, hx_render_screen(hx_pager_pages__pp_page))
            set hx_pager_pages__pp_previous to hx_pager_pages__pp_offset
            set hx_pager_pages__pp_offset to hx_pager_pages__pp_offset + hx_pager_pages__pp_step
            if hx_pager_pages__pp_offset <= hx_pager_pages__pp_previous then
                break
            end
        end
        give back hx_pager_pages__pp_pages
    end
    to hx_render_pager(state)
        give back text.join(hx_pager_pages(state), bytes.text([12]))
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
                    set hx_render_json__rj_cells to push(hx_render_json__rj_cells, hx_hex_byte_case(hx_render_json__rj_value, state.uppercase))
                    set hx_render_json__rj_classes to push(hx_render_json__rj_classes, hx_byte_class(hx_render_json__rj_value))
                    set hx_render_json__rj_ascii to hx_render_json__rj_ascii + hx_printable(hx_render_json__rj_value)
                end
                set hx_render_json__rj_index to hx_render_json__rj_index + 1
            end
            set hx_render_json__rj_lines to push(hx_render_json__rj_lines, {offset: hx_render_json__rj_line_offset, hex: text.join(hx_render_json__rj_cells, " "), ascii: hx_render_json__rj_ascii, classes: hx_render_json__rj_classes})
            set hx_render_json__rj_row to hx_render_json__rj_row + 1
        end
        give back {path: state.path, size: state.size, offset: state.offset, width: state.width, rows: state.rows, limit: state.limit, page: hx_current_page(state.offset, state.size, state.rows, state.width), pages: hx_page_count(state.size, state.rows, state.width), search_kind: state.search_kind, search: state.search, search_hex: state.search_hex, search_match: state.search_match, search_length: state.search_length, uppercase: state.uppercase, group_size: state.group_size, show_ascii: state.show_ascii, squeeze: state.squeeze, digest: hash.sha256(state.data), lines: hx_render_json__rj_lines}
    end
    // ---- Statistics ------------------------------------------------------
    to hx_byte_class_counts(data)
        set hx_byte_class_counts__cc_counts to {nul: 0, control: 0, whitespace: 0, printable: 0, high: 0, invalid: 0, total: 0}
        if is_list(data) is no then
            give back hx_byte_class_counts__cc_counts
        end
        for each hx_byte_class_counts__cc_value in data
            set hx_byte_class_counts__cc_class to hx_byte_class(hx_byte_class_counts__cc_value)
            if hx_byte_class_counts__cc_class is "nul" then
                set hx_byte_class_counts__cc_counts.nul to hx_byte_class_counts__cc_counts.nul + 1
            else if hx_byte_class_counts__cc_class is "control" then
                set hx_byte_class_counts__cc_counts.control to hx_byte_class_counts__cc_counts.control + 1
            else if hx_byte_class_counts__cc_class is "whitespace" then
                set hx_byte_class_counts__cc_counts.whitespace to hx_byte_class_counts__cc_counts.whitespace + 1
            else if hx_byte_class_counts__cc_class is "printable" then
                set hx_byte_class_counts__cc_counts.printable to hx_byte_class_counts__cc_counts.printable + 1
            else if hx_byte_class_counts__cc_class is "high" then
                set hx_byte_class_counts__cc_counts.high to hx_byte_class_counts__cc_counts.high + 1
            else
                set hx_byte_class_counts__cc_counts.invalid to hx_byte_class_counts__cc_counts.invalid + 1
            end
            set hx_byte_class_counts__cc_counts.total to hx_byte_class_counts__cc_counts.total + 1
        end
        give back hx_byte_class_counts__cc_counts
    end
    to hx_stats(state)
        import hexyl_store
        set hx_stats__st_counts to hx_byte_class_counts(state.data)
        set hx_stats__st_bookmarks to []
        set hx_stats__st_view to nothing
        if state.path is not nothing then
            set hx_stats__st_bookmarks to hexyl_store.hs_bookmarks_for(state.store, state.path)
            set hx_stats__st_view to hexyl_store.hs_view_get(state.store, state.path)
        end
        set hx_stats__st_session to no
        if hx_stats__st_view is not nothing then
            set hx_stats__st_session to yes
        end
        give back {path: state.path, size: state.size, offset: state.offset, width: state.width, rows: state.rows, page: hx_current_page(state.offset, state.size, state.rows, state.width), pages: hx_page_count(state.size, state.rows, state.width), digest: hash.sha256(state.data), classes: hx_stats__st_counts, bookmarks: length(hx_stats__st_bookmarks), session: hx_stats__st_session}
    end
    to hx_render_stats(state)
        set hx_render_stats__rs_stats to hx_stats(state)
        set hx_render_stats__rs_path to "-"
        if hx_render_stats__rs_stats.path is not nothing then
            set hx_render_stats__rs_path to hx_sanitize(to_text(hx_render_stats__rs_stats.path))
        end
        set hx_render_stats__rs_lines to []
        set hx_render_stats__rs_lines to push(hx_render_stats__rs_lines, "path: " + hx_render_stats__rs_path)
        set hx_render_stats__rs_lines to push(hx_render_stats__rs_lines, "size: " + to_text(hx_render_stats__rs_stats.size) + " byte(s)")
        set hx_render_stats__rs_lines to push(hx_render_stats__rs_lines, "page: " + to_text(hx_render_stats__rs_stats.page) + "/" + to_text(hx_render_stats__rs_stats.pages) + "  width " + to_text(hx_render_stats__rs_stats.width) + "  rows " + to_text(hx_render_stats__rs_stats.rows) + "  offset " + hx_hex_offset(hx_render_stats__rs_stats.offset, hx_offset_field_width(hx_render_stats__rs_stats.size)))
        set hx_render_stats__rs_lines to push(hx_render_stats__rs_lines, "digest: " + hx_render_stats__rs_stats.digest)
        set hx_render_stats__rs_lines to push(hx_render_stats__rs_lines, "classes: nul " + to_text(hx_render_stats__rs_stats.classes.nul) + "  control " + to_text(hx_render_stats__rs_stats.classes.control) + "  whitespace " + to_text(hx_render_stats__rs_stats.classes.whitespace) + "  printable " + to_text(hx_render_stats__rs_stats.classes.printable) + "  high " + to_text(hx_render_stats__rs_stats.classes.high))
        set hx_render_stats__rs_lines to push(hx_render_stats__rs_lines, "bookmarks: " + to_text(hx_render_stats__rs_stats.bookmarks) + "  session: " + to_text(hx_render_stats__rs_stats.session))
        give back text.join(hx_render_stats__rs_lines, "\n")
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
    to hx_load_window(path, offset, length_value, chunk_size)
        set hx_load_window__lw_loaded to hx_load_file(path)
        if hx_load_window__lw_loaded.ok is no then
            give back {ok: no, path: path, data: [], offset: 0, size: 0, source_size: 0, chunks: 0, short: yes, message: hx_load_window__lw_loaded.message}
        end
        set hx_load_window__lw_window to hx_collect_window(hx_load_window__lw_loaded.data, offset, length_value, chunk_size)
        give back {ok: hx_load_window__lw_window.ok, path: path, data: hx_load_window__lw_window.data, offset: hx_load_window__lw_window.offset, size: hx_load_window__lw_window.size, source_size: hx_load_window__lw_window.source_size, chunks: hx_load_window__lw_window.chunks, short: hx_load_window__lw_window.short, message: hx_load_window__lw_window.message}
    end
    to hx_load_hex_dump(path)
        set hx_load_hex_dump__lh_content to ""
        if path is nothing then
            give back {ok: no, path: path, data: [], size: 0, message: "no hex dump path was provided", lines: 0, skipped: 0}
        end
        try
            if path is "-" then
                set hx_load_hex_dump__lh_content to files.read("/dev/stdin")
            else
                set hx_load_hex_dump__lh_content to files.read(path)
            end
        catch error of Error hx_load_hex_dump__lh_problem
            give back {ok: no, path: path, data: [], size: 0, message: "cannot read hex dump " + hx_sanitize(to_text(path)) + ": " + hx_sanitize(to_text(hx_load_hex_dump__lh_problem.message)), lines: 0, skipped: 0}
        end
        set hx_load_hex_dump__lh_parsed to hx_parse_hex_dump(hx_load_hex_dump__lh_content)
        if hx_load_hex_dump__lh_parsed.ok is no then
            give back {ok: no, path: path, data: [], size: 0, message: hx_load_hex_dump__lh_parsed.message, lines: hx_load_hex_dump__lh_parsed.lines, skipped: hx_load_hex_dump__lh_parsed.skipped}
        end
        give back {ok: yes, path: path, data: hx_load_hex_dump__lh_parsed.data, size: length(hx_load_hex_dump__lh_parsed.data), message: hx_load_hex_dump__lh_parsed.message, lines: hx_load_hex_dump__lh_parsed.lines, skipped: hx_load_hex_dump__lh_parsed.skipped}
    end
    to hx_page_message(state)
        if state.size <= 0 then
            give back "empty file"
        end
        give back "page " + to_text(hx_current_page(state.offset, state.size, state.rows, state.width)) + "/" + to_text(hx_page_count(state.size, state.rows, state.width)) + "  offset " + hx_hex_offset(state.offset, hx_offset_field_width(state.size))
    end
    to hx_store_path(options)
        if options.store_file is nothing then
            give back DEFAULT_STORE
        end
        if to_text(options.store_file) is "" then
            give back DEFAULT_STORE
        end
        give back to_text(options.store_file)
    end
    to hx_persist_store(state)
        import hexyl_store
        set hx_persist_store__ps_path to DEFAULT_STORE
        if state.store_file is not nothing and to_text(state.store_file) is not "" then
            set hx_persist_store__ps_path to to_text(state.store_file)
        end
        give back hexyl_store.hs_store_write_cas(hx_persist_store__ps_path, state.store_digest, state.store)
    end
    to hx_bookmark_summary(entries)
        set hx_bookmark_summary__bs_parts to []
        if is_list(entries) is no then
            give back ""
        end
        for each hx_bookmark_summary__bs_entry in entries
            set hx_bookmark_summary__bs_parts to push(hx_bookmark_summary__bs_parts, hx_bookmark_summary__bs_entry.name + "@" + hx_hex_offset(hx_bookmark_summary__bs_entry.offset, OFFSET_DIGITS))
        end
        give back text.join(hx_bookmark_summary__bs_parts, ", ")
    end
    to hx_merge_store(state, source_path)
        import hexyl_store
        if source_path is nothing or is_text(source_path) is no or to_text(source_path) is "" then
            give back {ok: no, state: state, message: "merge-store needs a store path"}
        end
        set hx_merge_store__ms_exists to no
        try
            set hx_merge_store__ms_exists to files.exists(to_text(source_path))
        catch error of Error hx_merge_store__ms_probe_problem
            set hx_merge_store__ms_exists to no
        end
        if hx_merge_store__ms_exists is no then
            give back {ok: no, state: state, message: "cannot read " + hx_sanitize(to_text(source_path)) + ": store file does not exist"}
        end
        set hx_merge_store__ms_source to hexyl_store.hs_store_read(to_text(source_path))
        if hx_merge_store__ms_source.ok is no then
            give back {ok: no, state: state, message: "cannot read " + hx_sanitize(to_text(source_path)) + ": " + hx_sanitize(hx_merge_store__ms_source.message)}
        end
        set hx_merge_store__ms_next to hx_copy_state(state)
        set hx_merge_store__ms_next.store to hexyl_store.hs_store_merge(state.store, hx_merge_store__ms_source.store)
        set hx_merge_store__ms_written to hx_persist_store(hx_merge_store__ms_next)
        if hx_merge_store__ms_written.ok is no then
            give back {ok: no, state: state, message: "cannot persist merged store: " + hx_sanitize(hx_merge_store__ms_written.message)}
        end
        set hx_merge_store__ms_next.store to hx_merge_store__ms_written.store
        set hx_merge_store__ms_next.store_digest to hx_merge_store__ms_written.digest
        set hx_merge_store__ms_counts to hexyl_store.hs_store_counts(hx_merge_store__ms_next.store)
        give back {ok: yes, state: hx_merge_store__ms_next, message: "merged store: " + to_text(hx_merge_store__ms_counts.bookmarks) + " bookmark(s), " + to_text(hx_merge_store__ms_counts.views) + " view(s)"}
    end
    to hx_prune_store(options)
        import hexyl_store
        set hx_prune_store__pr_path to hx_store_path(options)
        set hx_prune_store__pr_read to hexyl_store.hs_store_read(hx_prune_store__pr_path)
        if hx_prune_store__pr_read.ok is no then
            console.error("Error: " + hx_sanitize(hx_prune_store__pr_read.message))
            give back {ok: no, path: hx_prune_store__pr_path, message: hx_prune_store__pr_read.message}
        end
        if hx_prune_store__pr_read.fresh is yes then
            say "store " + hx_sanitize(hx_prune_store__pr_path) + ": no saved state"
            give back {ok: yes, path: hx_prune_store__pr_path, fresh: yes, removed: 0, kept: 0, paths: 0}
        end
        set hx_prune_store__pr_paths to hexyl_store.hs_store_paths(hx_prune_store__pr_read.store)
        set hx_prune_store__pr_missing to []
        for each hx_prune_store__pr_entry in hx_prune_store__pr_paths
            set hx_prune_store__pr_exists to no
            try
                set hx_prune_store__pr_exists to files.exists(hx_prune_store__pr_entry)
            catch error of Error hx_prune_store__pr_probe_problem
                set hx_prune_store__pr_exists to no
            end
            if hx_prune_store__pr_exists is no then
                set hx_prune_store__pr_missing to push(hx_prune_store__pr_missing, hx_prune_store__pr_entry)
            end
        end
        set hx_prune_store__pr_kept to length(hx_prune_store__pr_paths) - length(hx_prune_store__pr_missing)
        set hx_prune_store__pr_recovered to no
        if hx_prune_store__pr_read.recovered is yes then
            set hx_prune_store__pr_recovered to yes
        end
        if length(hx_prune_store__pr_missing) is 0 and hx_prune_store__pr_recovered is no then
            say "store " + hx_sanitize(hx_prune_store__pr_path) + ": nothing to prune (" + to_text(hx_prune_store__pr_kept) + " path(s) present)"
            give back {ok: yes, path: hx_prune_store__pr_path, fresh: no, recovered: no, removed: 0, kept: hx_prune_store__pr_kept, paths: length(hx_prune_store__pr_paths)}
        end
        set hx_prune_store__pr_next to hexyl_store.hs_store_remove_paths(hx_prune_store__pr_read.store, hx_prune_store__pr_missing)
        set hx_prune_store__pr_counts to hexyl_store.hs_store_counts(hx_prune_store__pr_next)
        set hx_prune_store__pr_expected to hexyl_store.hs_store_digest(hx_prune_store__pr_read.store)
        set hx_prune_store__pr_written to hexyl_store.hs_store_write_cas(hx_prune_store__pr_path, hx_prune_store__pr_expected, hx_prune_store__pr_next)
        if hx_prune_store__pr_written.ok is no then
            console.error("Error: " + hx_sanitize(hx_prune_store__pr_written.message))
            give back {ok: no, path: hx_prune_store__pr_path, message: hx_prune_store__pr_written.message}
        end
        if length(hx_prune_store__pr_missing) is 0 then
            say "repaired " + hx_sanitize(hx_prune_store__pr_path) + ": rewrote recovered store (" + to_text(hx_prune_store__pr_counts.bookmarks) + " bookmark(s), " + to_text(hx_prune_store__pr_counts.views) + " view(s))"
            give back {ok: yes, path: hx_prune_store__pr_path, fresh: no, recovered: yes, repaired: yes, removed: 0, kept: hx_prune_store__pr_kept, paths: length(hx_prune_store__pr_paths), bookmarks: hx_prune_store__pr_counts.bookmarks, views: hx_prune_store__pr_counts.views}
        end
        say "pruned " + hx_sanitize(hx_prune_store__pr_path) + ": removed " + to_text(length(hx_prune_store__pr_missing)) + " missing path(s), kept " + to_text(hx_prune_store__pr_kept) + " (" + to_text(hx_prune_store__pr_counts.bookmarks) + " bookmark(s), " + to_text(hx_prune_store__pr_counts.views) + " view(s))"
        give back {ok: yes, path: hx_prune_store__pr_path, fresh: no, recovered: hx_prune_store__pr_recovered, removed: length(hx_prune_store__pr_missing), kept: hx_prune_store__pr_kept, paths: length(hx_prune_store__pr_paths), bookmarks: hx_prune_store__pr_counts.bookmarks, views: hx_prune_store__pr_counts.views}
    end
    to hx_store_report(options, repair)
        import hexyl_store
        set hx_store_report__sr_path to hx_store_path(options)
        set hx_store_report__sr_read to hexyl_store.hs_store_read(hx_store_report__sr_path)
        if hx_store_report__sr_read.ok is no then
            console.error("Error: " + hx_sanitize(hx_store_report__sr_read.message))
            give back {ok: no, path: hx_store_report__sr_path, message: hx_store_report__sr_read.message}
        end
        set hx_store_report__sr_counts to hexyl_store.hs_store_counts(hx_store_report__sr_read.store)
        if hx_store_report__sr_read.fresh is yes then
            say "store " + hx_sanitize(hx_store_report__sr_path) + ": no saved state"
            give back {ok: yes, path: hx_store_report__sr_path, fresh: yes, recovered: no, bookmarks: 0, views: 0, repaired: no}
        end
        set hx_store_report__sr_recovered to no
        if hx_store_report__sr_read.recovered is yes then
            set hx_store_report__sr_recovered to yes
        end
        say "store " + hx_sanitize(hx_store_report__sr_path) + ": " + to_text(hx_store_report__sr_counts.bookmarks) + " bookmark(s), " + to_text(hx_store_report__sr_counts.views) + " view(s), " + to_text(hx_store_report__sr_read.skipped) + " skipped"
        if hx_store_report__sr_recovered is yes then
            set hx_store_report__sr_detail to "recovered state"
            if hx_store_report__sr_read.backup is yes then
                set hx_store_report__sr_detail to "recovered from backup"
            end
            say "  " + hx_store_report__sr_detail + ": " + hx_sanitize(hx_store_report__sr_read.message)
        end
        if repair is no then
            give back {ok: yes, path: hx_store_report__sr_path, fresh: no, recovered: hx_store_report__sr_recovered, bookmarks: hx_store_report__sr_counts.bookmarks, views: hx_store_report__sr_counts.views, repaired: no}
        end
        set hx_store_report__sr_written to hexyl_store.hs_store_write(hx_store_report__sr_path, hx_store_report__sr_read.store)
        if hx_store_report__sr_written.ok is no then
            console.error("Error: " + hx_sanitize(hx_store_report__sr_written.message))
            give back {ok: no, path: hx_store_report__sr_path, message: hx_store_report__sr_written.message}
        end
        say "repaired " + hx_sanitize(hx_store_report__sr_path) + ": rewrote compacted store"
        give back {ok: yes, path: hx_store_report__sr_path, fresh: no, recovered: hx_store_report__sr_recovered, bookmarks: hx_store_report__sr_counts.bookmarks, views: hx_store_report__sr_counts.views, repaired: yes}
    end
    to hx_reload_state(state)
        set hx_reload_state__rs_next to hx_copy_state(state)
        set hx_reload_state__rs_loaded to hx_load_file(state.path)
        if hx_reload_state__rs_loaded.ok is no then
            set hx_reload_state__rs_next.message to hx_reload_state__rs_loaded.message
            give back hx_reload_state__rs_next
        end
        set hx_reload_state__rs_next.data to hx_reload_state__rs_loaded.data
        set hx_reload_state__rs_next.size to length(hx_reload_state__rs_loaded.data)
        set hx_reload_state__rs_next.offset to hx_clamp_offset(state.offset, hx_reload_state__rs_next.size)
        set hx_reload_state__rs_next.search_match to nothing
        set hx_reload_state__rs_next.search_length to 0
        set hx_reload_state__rs_next.message to "reloaded " + to_text(hx_reload_state__rs_next.size) + " bytes"
        if state.search is not nothing or state.search_hex is not nothing then
            set hx_reload_state__rs_result to hx_run_search(hx_reload_state__rs_next, state.search_kind, yes, nothing)
            set hx_reload_state__rs_next.offset to hx_reload_state__rs_result.offset
            set hx_reload_state__rs_next.search to hx_reload_state__rs_result.search
            set hx_reload_state__rs_next.search_hex to hx_reload_state__rs_result.search_hex
            set hx_reload_state__rs_next.search_kind to hx_reload_state__rs_result.search_kind
            set hx_reload_state__rs_next.search_length to hx_reload_state__rs_result.search_length
            set hx_reload_state__rs_next.search_match to hx_reload_state__rs_result.search_match
            set hx_reload_state__rs_next.message to hx_reload_state__rs_next.message + "; " + hx_reload_state__rs_result.message
        end
        give back hx_reload_state__rs_next
    end
    to hx_apply_command(state, line)
        import hexyl_store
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
                set hx_apply_command__ac_parsed to hx_resolve_offset(hx_apply_command__ac_value, state.offset)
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
            set hx_apply_command__ac_state to hx_reload_state(state)
        else if hx_apply_command__ac_command is "r" or hx_apply_command__ac_command is "refresh" then
            set hx_apply_command__ac_state to hx_reload_state(state)
            if text.starts_with(to_text(hx_apply_command__ac_state.message), "cannot read") is no then
                set hx_apply_command__ac_state.message to "refreshed"
            end
        else if hx_apply_command__ac_command is "h" or hx_apply_command__ac_command is "help" or hx_apply_command__ac_command is "?" then
            set hx_apply_command__ac_state.show_help to hx_toggle(state.show_help)
            if hx_apply_command__ac_state.show_help is yes then
                set hx_apply_command__ac_state.message to "help on"
            else
                set hx_apply_command__ac_state.message to "help off"
            end
        else if hx_apply_command__ac_command is "uppercase" or hx_apply_command__ac_command is "upper" then
            set hx_apply_command__ac_state.uppercase to yes
            set hx_apply_command__ac_state.message to "uppercase on"
        else if hx_apply_command__ac_command is "lowercase" or hx_apply_command__ac_command is "lower" then
            set hx_apply_command__ac_state.uppercase to no
            set hx_apply_command__ac_state.message to "uppercase off"
        else if hx_apply_command__ac_command is "group" or hx_apply_command__ac_command is "group-size" then
            set hx_apply_command__ac_parsed to hx_parse_bounded(hx_apply_command__ac_value, 0, MAX_GROUP_SIZE)
            if hx_apply_command__ac_parsed is nothing then
                set hx_apply_command__ac_state.message to "group size must be 0-" + to_text(MAX_GROUP_SIZE)
            else
                set hx_apply_command__ac_state.group_size to hx_apply_command__ac_parsed
                set hx_apply_command__ac_state.message to "group size " + to_text(hx_apply_command__ac_parsed)
            end
        else if hx_apply_command__ac_command is "ascii" then
            set hx_apply_command__ac_state.show_ascii to yes
            set hx_apply_command__ac_state.message to "ascii on"
        else if hx_apply_command__ac_command is "no-ascii" or hx_apply_command__ac_command is "hex-only" then
            set hx_apply_command__ac_state.show_ascii to no
            set hx_apply_command__ac_state.message to "ascii off"
        else if hx_apply_command__ac_command is "squeeze" then
            set hx_apply_command__ac_state.squeeze to yes
            set hx_apply_command__ac_state.message to "squeeze on"
        else if hx_apply_command__ac_command is "no-squeeze" then
            set hx_apply_command__ac_state.squeeze to no
            set hx_apply_command__ac_state.message to "squeeze off"
        else if hx_apply_command__ac_command is "border" then
            set hx_apply_command__ac_border to hx_normalize_border(hx_apply_command__ac_value)
            if hx_apply_command__ac_border is nothing then
                set hx_apply_command__ac_state.message to "border must be ascii, unicode, or none"
            else
                set hx_apply_command__ac_state.border to hx_apply_command__ac_border
                set hx_apply_command__ac_state.message to "border " + hx_apply_command__ac_border
            end
        else if hx_apply_command__ac_command is "no-border" then
            set hx_apply_command__ac_state.border to "none"
            set hx_apply_command__ac_state.message to "border none"
        else if hx_apply_command__ac_command is "bookmark" then
            if hx_apply_command__ac_value is nothing then
                set hx_apply_command__ac_state.message to "bookmark needs a name"
            else
                set hx_apply_command__ac_result to hexyl_store.hs_bookmark_set(state.store, state.path, hx_apply_command__ac_value, state.offset, 0)
                if hx_apply_command__ac_result.ok is no then
                    set hx_apply_command__ac_state.message to hx_sanitize(hx_apply_command__ac_result.message)
                else
                    set hx_apply_command__ac_state.store to hx_apply_command__ac_result.store
                    set hx_apply_command__ac_state.message to hx_sanitize(hx_apply_command__ac_result.message)
                    set hx_apply_command__ac_persist to hx_persist_store(hx_apply_command__ac_state)
                    if hx_apply_command__ac_persist.ok is no then
                        set hx_apply_command__ac_state.message to hx_apply_command__ac_state.message + " (" + hx_sanitize(hx_apply_command__ac_persist.message) + ")"
                    else
                        set hx_apply_command__ac_state.store to hx_apply_command__ac_persist.store
                        set hx_apply_command__ac_state.store_digest to hx_apply_command__ac_persist.digest
                    end
                end
            end
        else if hx_apply_command__ac_command is "bookmarks" or hx_apply_command__ac_command is "list-bookmarks" then
            set hx_apply_command__ac_entries to hexyl_store.hs_bookmarks_for(state.store, state.path)
            if length(hx_apply_command__ac_entries) is 0 then
                set hx_apply_command__ac_state.message to "no bookmarks for " + hx_sanitize(to_text(state.path))
            else
                set hx_apply_command__ac_state.message to "bookmarks: " + hx_bookmark_summary(hx_apply_command__ac_entries)
            end
        else if hx_apply_command__ac_command is "delete-bookmark" or hx_apply_command__ac_command is "unbookmark" then
            if hx_apply_command__ac_value is nothing then
                set hx_apply_command__ac_state.message to "delete-bookmark needs a name"
            else
                set hx_apply_command__ac_result to hexyl_store.hs_bookmark_remove(state.store, state.path, hx_apply_command__ac_value)
                set hx_apply_command__ac_state.message to hx_sanitize(hx_apply_command__ac_result.message)
                if hx_apply_command__ac_result.ok is yes then
                    set hx_apply_command__ac_state.store to hx_apply_command__ac_result.store
                    set hx_apply_command__ac_persist to hx_persist_store(hx_apply_command__ac_state)
                    if hx_apply_command__ac_persist.ok is no then
                        set hx_apply_command__ac_state.message to hx_apply_command__ac_state.message + " (" + hx_sanitize(hx_apply_command__ac_persist.message) + ")"
                    else
                        set hx_apply_command__ac_state.store to hx_apply_command__ac_persist.store
                        set hx_apply_command__ac_state.store_digest to hx_apply_command__ac_persist.digest
                    end
                end
            end
        else if hx_apply_command__ac_command is "goto-bookmark" then
            if hx_apply_command__ac_value is nothing then
                set hx_apply_command__ac_state.message to "goto-bookmark needs a name"
            else
                set hx_apply_command__ac_bookmark_offset to hexyl_store.hs_bookmark_get(state.store, state.path, hx_apply_command__ac_value)
                if hx_apply_command__ac_bookmark_offset is nothing then
                    set hx_apply_command__ac_state.message to "no bookmark named " + hx_sanitize(to_text(hx_apply_command__ac_value))
                else
                    set hx_apply_command__ac_state.offset to hx_clamp_offset(hx_apply_command__ac_bookmark_offset, state.size)
                    set hx_apply_command__ac_state.message to "bookmark " + hx_sanitize(to_text(hx_apply_command__ac_value)) + " at " + hx_hex_offset(hx_apply_command__ac_state.offset, OFFSET_DIGITS)
                end
            end
        else if hx_apply_command__ac_command is "merge-store" then
            if hx_apply_command__ac_value_tail is nothing then
                set hx_apply_command__ac_state.message to "merge-store needs a store path"
            else
                set hx_apply_command__ac_merged to hx_merge_store(hx_apply_command__ac_state, hx_apply_command__ac_value_tail)
                if hx_apply_command__ac_merged.ok is no then
                    set hx_apply_command__ac_state.message to hx_sanitize(hx_apply_command__ac_merged.message)
                else
                    set hx_apply_command__ac_state to hx_apply_command__ac_merged.state
                    set hx_apply_command__ac_state.message to hx_sanitize(hx_apply_command__ac_merged.message)
                end
            end
        else if hx_apply_command__ac_command is "save-session" then
            set hx_apply_command__ac_result to hexyl_store.hs_view_set(state.store, state.path, state.offset, state.width, state.rows, state.color_mode, 0)
            set hx_apply_command__ac_state.message to hx_sanitize(hx_apply_command__ac_result.message)
            if hx_apply_command__ac_result.ok is yes then
                set hx_apply_command__ac_state.store to hx_apply_command__ac_result.store
                set hx_apply_command__ac_persist to hx_persist_store(hx_apply_command__ac_state)
                if hx_apply_command__ac_persist.ok is no then
                    set hx_apply_command__ac_state.message to hx_apply_command__ac_state.message + " (" + hx_sanitize(hx_apply_command__ac_persist.message) + ")"
                else
                    set hx_apply_command__ac_state.store to hx_apply_command__ac_persist.store
                    set hx_apply_command__ac_state.store_digest to hx_apply_command__ac_persist.digest
                end
            end
        else if hx_apply_command__ac_command is "restore-session" then
            set hx_apply_command__ac_view to hexyl_store.hs_view_get(state.store, state.path)
            if hx_apply_command__ac_view is nothing then
                set hx_apply_command__ac_state.message to "no saved session for " + hx_sanitize(to_text(state.path))
            else
                set hx_apply_command__ac_state.offset to hx_clamp_offset(hx_apply_command__ac_view.offset, state.size)
                set hx_apply_command__ac_state.width to hx_apply_command__ac_view.width
                set hx_apply_command__ac_state.rows to hx_apply_command__ac_view.rows
                set hx_apply_command__ac_state.color_mode to hx_apply_command__ac_view.color
                if hx_apply_command__ac_view.color is "always" then
                    set hx_apply_command__ac_state.use_color to yes
                else
                    set hx_apply_command__ac_state.use_color to no
                end
                set hx_apply_command__ac_state.message to "restored session at " + hx_hex_offset(hx_apply_command__ac_state.offset, OFFSET_DIGITS)
            end
        else
            set hx_apply_command__ac_parsed to hx_resolve_offset(hx_apply_command__ac_raw, state.offset)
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
            else if hx_parse_args__pa_argument is "--uppercase" or hx_parse_args__pa_argument is "-u" then
                set hx_parse_args__pa_options.uppercase to yes
                set hx_parse_args__pa_index to hx_parse_args__pa_index + 1
            else if hx_parse_args__pa_argument is "--lowercase" then
                set hx_parse_args__pa_options.uppercase to no
                set hx_parse_args__pa_index to hx_parse_args__pa_index + 1
            else if hx_parse_args__pa_argument is "--group-size" or hx_parse_args__pa_argument is "--group" then
                if hx_parse_args__pa_index + 1 >= length(arguments) then
                    set hx_parse_args__pa_errors to push(hx_parse_args__pa_errors, "--group-size needs a value")
                    set hx_parse_args__pa_index to hx_parse_args__pa_index + 1
                else
                    set hx_parse_args__pa_parsed to hx_parse_bounded(arguments[hx_parse_args__pa_index + 1], 0, MAX_GROUP_SIZE)
                    if hx_parse_args__pa_parsed is nothing then
                        set hx_parse_args__pa_errors to push(hx_parse_args__pa_errors, "--group-size must be 0-" + to_text(MAX_GROUP_SIZE))
                    else
                        set hx_parse_args__pa_options.group_size to hx_parse_args__pa_parsed
                    end
                    set hx_parse_args__pa_index to hx_parse_args__pa_index + 2
                end
            else if text.starts_with(hx_parse_args__pa_argument, "--group-size=") then
                set hx_parse_args__pa_parsed to hx_parse_bounded(text.slice(hx_parse_args__pa_argument, 13, length(hx_parse_args__pa_argument) - 13), 0, MAX_GROUP_SIZE)
                if hx_parse_args__pa_parsed is nothing then
                    set hx_parse_args__pa_errors to push(hx_parse_args__pa_errors, "--group-size must be 0-" + to_text(MAX_GROUP_SIZE))
                else
                    set hx_parse_args__pa_options.group_size to hx_parse_args__pa_parsed
                end
                set hx_parse_args__pa_index to hx_parse_args__pa_index + 1
            else if text.starts_with(hx_parse_args__pa_argument, "--group=") then
                set hx_parse_args__pa_parsed to hx_parse_bounded(text.slice(hx_parse_args__pa_argument, 8, length(hx_parse_args__pa_argument) - 8), 0, MAX_GROUP_SIZE)
                if hx_parse_args__pa_parsed is nothing then
                    set hx_parse_args__pa_errors to push(hx_parse_args__pa_errors, "--group-size must be 0-" + to_text(MAX_GROUP_SIZE))
                else
                    set hx_parse_args__pa_options.group_size to hx_parse_args__pa_parsed
                end
                set hx_parse_args__pa_index to hx_parse_args__pa_index + 1
            else if hx_parse_args__pa_argument is "--no-ascii" or hx_parse_args__pa_argument is "--hex-only" then
                set hx_parse_args__pa_options.show_ascii to no
                set hx_parse_args__pa_index to hx_parse_args__pa_index + 1
            else if hx_parse_args__pa_argument is "--ascii" then
                set hx_parse_args__pa_options.show_ascii to yes
                set hx_parse_args__pa_index to hx_parse_args__pa_index + 1
            else if hx_parse_args__pa_argument is "--squeeze" then
                set hx_parse_args__pa_options.squeeze to yes
                set hx_parse_args__pa_index to hx_parse_args__pa_index + 1
            else if hx_parse_args__pa_argument is "--no-squeeze" then
                set hx_parse_args__pa_options.squeeze to no
                set hx_parse_args__pa_index to hx_parse_args__pa_index + 1
            else if hx_parse_args__pa_argument is "--pager" or hx_parse_args__pa_argument is "--no-pager" or text.starts_with(hx_parse_args__pa_argument, "--pager=") or hx_parse_args__pa_argument is "--stream" or hx_parse_args__pa_argument is "--no-stream" then
                if hx_parse_args__pa_argument is "--pager" or hx_parse_args__pa_argument is "--stream" then
                    if hx_parse_args__pa_argument is "--pager" then
                        set hx_parse_args__pa_options.pager to yes
                    else
                        set hx_parse_args__pa_options.stream to yes
                    end
                else if hx_parse_args__pa_argument is "--no-pager" or hx_parse_args__pa_argument is "--no-stream" then
                    if hx_parse_args__pa_argument is "--no-pager" then
                        set hx_parse_args__pa_options.pager to no
                    else
                        set hx_parse_args__pa_options.stream to no
                    end
                else
                    set hx_parse_args__pa_pager_mode to text.lowercase(text.trim(text.slice(hx_parse_args__pa_argument, 8, length(hx_parse_args__pa_argument) - 8)))
                    if hx_parse_args__pa_pager_mode is "no" or hx_parse_args__pa_pager_mode is "never" or hx_parse_args__pa_pager_mode is "off" or hx_parse_args__pa_pager_mode is "false" then
                        set hx_parse_args__pa_options.pager to no
                    else
                        set hx_parse_args__pa_options.pager to yes
                    end
                end
                set hx_parse_args__pa_index to hx_parse_args__pa_index + 1
            else if hx_parse_args__pa_argument is "--border" or hx_parse_args__pa_argument is "--no-border" or text.starts_with(hx_parse_args__pa_argument, "--border=") then
                set hx_parse_args__pa_border_text to nothing
                if hx_parse_args__pa_argument is "--no-border" then
                    set hx_parse_args__pa_border_text to "none"
                    set hx_parse_args__pa_index to hx_parse_args__pa_index + 1
                else if hx_parse_args__pa_argument is "--border" then
                    if hx_parse_args__pa_index + 1 >= length(arguments) then
                        set hx_parse_args__pa_errors to push(hx_parse_args__pa_errors, "--border needs a value")
                        set hx_parse_args__pa_index to hx_parse_args__pa_index + 1
                    else
                        set hx_parse_args__pa_border_text to arguments[hx_parse_args__pa_index + 1]
                        set hx_parse_args__pa_index to hx_parse_args__pa_index + 2
                    end
                else
                    set hx_parse_args__pa_border_text to text.slice(hx_parse_args__pa_argument, 9, length(hx_parse_args__pa_argument) - 9)
                    set hx_parse_args__pa_index to hx_parse_args__pa_index + 1
                end
                if hx_parse_args__pa_border_text is not nothing then
                    set hx_parse_args__pa_border to hx_normalize_border(hx_parse_args__pa_border_text)
                    if hx_parse_args__pa_border is nothing then
                        set hx_parse_args__pa_errors to push(hx_parse_args__pa_errors, "invalid border style: " + hx_sanitize(to_text(hx_parse_args__pa_border_text)) + " (expected ascii, unicode, or none)")
                    else
                        set hx_parse_args__pa_options.border to hx_parse_args__pa_border
                    end
                end
            else if hx_parse_args__pa_argument is "--chunk-size" or hx_parse_args__pa_argument is "--buffer-size" or text.starts_with(hx_parse_args__pa_argument, "--chunk-size=") or text.starts_with(hx_parse_args__pa_argument, "--buffer-size=") then
                set hx_parse_args__pa_chunk_text to nothing
                if hx_parse_args__pa_argument is "--chunk-size" or hx_parse_args__pa_argument is "--buffer-size" then
                    if hx_parse_args__pa_index + 1 >= length(arguments) then
                        set hx_parse_args__pa_errors to push(hx_parse_args__pa_errors, hx_parse_args__pa_argument + " needs a value")
                        set hx_parse_args__pa_index to hx_parse_args__pa_index + 1
                    else
                        set hx_parse_args__pa_chunk_text to arguments[hx_parse_args__pa_index + 1]
                        set hx_parse_args__pa_index to hx_parse_args__pa_index + 2
                    end
                else if text.starts_with(hx_parse_args__pa_argument, "--chunk-size=") then
                    set hx_parse_args__pa_chunk_text to text.slice(hx_parse_args__pa_argument, 13, length(hx_parse_args__pa_argument) - 13)
                    set hx_parse_args__pa_index to hx_parse_args__pa_index + 1
                else
                    set hx_parse_args__pa_chunk_text to text.slice(hx_parse_args__pa_argument, 14, length(hx_parse_args__pa_argument) - 14)
                    set hx_parse_args__pa_index to hx_parse_args__pa_index + 1
                end
                if hx_parse_args__pa_chunk_text is not nothing then
                    set hx_parse_args__pa_chunk to hx_parse_bounded(hx_parse_args__pa_chunk_text, 1, MAX_CHUNK_SIZE)
                    if hx_parse_args__pa_chunk is nothing then
                        set hx_parse_args__pa_errors to push(hx_parse_args__pa_errors, "--chunk-size must be 1-" + to_text(MAX_CHUNK_SIZE))
                    else
                        set hx_parse_args__pa_options.chunk_size to hx_parse_args__pa_chunk
                    end
                end
            else if hx_parse_args__pa_argument is "--store" or hx_parse_args__pa_argument is "--bookmark-file" then
                if hx_parse_args__pa_index + 1 >= length(arguments) then
                    set hx_parse_args__pa_errors to push(hx_parse_args__pa_errors, hx_parse_args__pa_argument + " needs a value")
                    set hx_parse_args__pa_index to hx_parse_args__pa_index + 1
                else
                    set hx_parse_args__pa_store to arguments[hx_parse_args__pa_index + 1]
                    if hx_parse_args__pa_store is "" then
                        set hx_parse_args__pa_errors to push(hx_parse_args__pa_errors, hx_parse_args__pa_argument + " needs a non-empty path")
                    else
                        set hx_parse_args__pa_options.store_file to hx_parse_args__pa_store
                    end
                    set hx_parse_args__pa_index to hx_parse_args__pa_index + 2
                end
            else if text.starts_with(hx_parse_args__pa_argument, "--store=") then
                set hx_parse_args__pa_store to text.slice(hx_parse_args__pa_argument, 8, length(hx_parse_args__pa_argument) - 8)
                if hx_parse_args__pa_store is "" then
                    set hx_parse_args__pa_errors to push(hx_parse_args__pa_errors, "--store needs a non-empty path")
                else
                    set hx_parse_args__pa_options.store_file to hx_parse_args__pa_store
                end
                set hx_parse_args__pa_index to hx_parse_args__pa_index + 1
            else if text.starts_with(hx_parse_args__pa_argument, "--bookmark-file=") then
                set hx_parse_args__pa_store to text.slice(hx_parse_args__pa_argument, 16, length(hx_parse_args__pa_argument) - 16)
                if hx_parse_args__pa_store is "" then
                    set hx_parse_args__pa_errors to push(hx_parse_args__pa_errors, "--bookmark-file needs a non-empty path")
                else
                    set hx_parse_args__pa_options.store_file to hx_parse_args__pa_store
                end
                set hx_parse_args__pa_index to hx_parse_args__pa_index + 1
            else if hx_parse_args__pa_argument is "--bookmark" then
                if hx_parse_args__pa_index + 1 >= length(arguments) then
                    set hx_parse_args__pa_errors to push(hx_parse_args__pa_errors, "--bookmark needs a name")
                    set hx_parse_args__pa_index to hx_parse_args__pa_index + 1
                else
                    set hx_parse_args__pa_name to arguments[hx_parse_args__pa_index + 1]
                    if hx_parse_args__pa_name is "" then
                        set hx_parse_args__pa_errors to push(hx_parse_args__pa_errors, "--bookmark needs a non-empty name")
                    else
                        set hx_parse_args__pa_options.bookmark to hx_parse_args__pa_name
                    end
                    set hx_parse_args__pa_index to hx_parse_args__pa_index + 2
                end
            else if text.starts_with(hx_parse_args__pa_argument, "--bookmark=") then
                set hx_parse_args__pa_name to text.slice(hx_parse_args__pa_argument, 11, length(hx_parse_args__pa_argument) - 11)
                if hx_parse_args__pa_name is "" then
                    set hx_parse_args__pa_errors to push(hx_parse_args__pa_errors, "--bookmark needs a non-empty name")
                else
                    set hx_parse_args__pa_options.bookmark to hx_parse_args__pa_name
                end
                set hx_parse_args__pa_index to hx_parse_args__pa_index + 1
            else if hx_parse_args__pa_argument is "--goto-bookmark" then
                if hx_parse_args__pa_index + 1 >= length(arguments) then
                    set hx_parse_args__pa_errors to push(hx_parse_args__pa_errors, "--goto-bookmark needs a name")
                    set hx_parse_args__pa_index to hx_parse_args__pa_index + 1
                else
                    set hx_parse_args__pa_name to arguments[hx_parse_args__pa_index + 1]
                    if hx_parse_args__pa_name is "" then
                        set hx_parse_args__pa_errors to push(hx_parse_args__pa_errors, "--goto-bookmark needs a non-empty name")
                    else
                        set hx_parse_args__pa_options.goto_bookmark to hx_parse_args__pa_name
                    end
                    set hx_parse_args__pa_index to hx_parse_args__pa_index + 2
                end
            else if text.starts_with(hx_parse_args__pa_argument, "--goto-bookmark=") then
                set hx_parse_args__pa_name to text.slice(hx_parse_args__pa_argument, 16, length(hx_parse_args__pa_argument) - 16)
                if hx_parse_args__pa_name is "" then
                    set hx_parse_args__pa_errors to push(hx_parse_args__pa_errors, "--goto-bookmark needs a non-empty name")
                else
                    set hx_parse_args__pa_options.goto_bookmark to hx_parse_args__pa_name
                end
                set hx_parse_args__pa_index to hx_parse_args__pa_index + 1
            else if hx_parse_args__pa_argument is "--list-bookmarks" or hx_parse_args__pa_argument is "--bookmarks" then
                set hx_parse_args__pa_options.list_bookmarks to yes
                set hx_parse_args__pa_index to hx_parse_args__pa_index + 1
            else if hx_parse_args__pa_argument is "--stats" then
                set hx_parse_args__pa_options.stats to yes
                set hx_parse_args__pa_index to hx_parse_args__pa_index + 1
            else if hx_parse_args__pa_argument is "--check-store" or hx_parse_args__pa_argument is "--verify-store" then
                set hx_parse_args__pa_options.check_store to yes
                set hx_parse_args__pa_index to hx_parse_args__pa_index + 1
            else if hx_parse_args__pa_argument is "--repair-store" then
                set hx_parse_args__pa_options.repair_store to yes
                set hx_parse_args__pa_index to hx_parse_args__pa_index + 1
            else if hx_parse_args__pa_argument is "--prune-store" or hx_parse_args__pa_argument is "--gc-store" then
                set hx_parse_args__pa_options.prune_store to yes
                set hx_parse_args__pa_index to hx_parse_args__pa_index + 1
            else if hx_parse_args__pa_argument is "--merge-store" then
                if hx_parse_args__pa_index + 1 >= length(arguments) then
                    set hx_parse_args__pa_errors to push(hx_parse_args__pa_errors, "--merge-store needs a value")
                    set hx_parse_args__pa_index to hx_parse_args__pa_index + 1
                else
                    set hx_parse_args__pa_merge to arguments[hx_parse_args__pa_index + 1]
                    if hx_parse_args__pa_merge is "" then
                        set hx_parse_args__pa_errors to push(hx_parse_args__pa_errors, "--merge-store needs a non-empty path")
                    else
                        set hx_parse_args__pa_options.merge_store to hx_parse_args__pa_merge
                    end
                    set hx_parse_args__pa_index to hx_parse_args__pa_index + 2
                end
            else if text.starts_with(hx_parse_args__pa_argument, "--merge-store=") then
                set hx_parse_args__pa_merge to text.slice(hx_parse_args__pa_argument, 14, length(hx_parse_args__pa_argument) - 14)
                if hx_parse_args__pa_merge is "" then
                    set hx_parse_args__pa_errors to push(hx_parse_args__pa_errors, "--merge-store needs a non-empty path")
                else
                    set hx_parse_args__pa_options.merge_store to hx_parse_args__pa_merge
                end
                set hx_parse_args__pa_index to hx_parse_args__pa_index + 1
            else if hx_parse_args__pa_argument is "--from-hex" or hx_parse_args__pa_argument is "--hex-input" then
                if hx_parse_args__pa_index + 1 >= length(arguments) then
                    set hx_parse_args__pa_errors to push(hx_parse_args__pa_errors, hx_parse_args__pa_argument + " needs a value")
                    set hx_parse_args__pa_index to hx_parse_args__pa_index + 1
                else
                    set hx_parse_args__pa_hex to arguments[hx_parse_args__pa_index + 1]
                    if hx_parse_args__pa_hex is "" then
                        set hx_parse_args__pa_errors to push(hx_parse_args__pa_errors, hx_parse_args__pa_argument + " needs a non-empty path")
                    else
                        set hx_parse_args__pa_options.hex_input to hx_parse_args__pa_hex
                    end
                    set hx_parse_args__pa_index to hx_parse_args__pa_index + 2
                end
            else if text.starts_with(hx_parse_args__pa_argument, "--from-hex=") then
                set hx_parse_args__pa_hex to text.slice(hx_parse_args__pa_argument, 11, length(hx_parse_args__pa_argument) - 11)
                if hx_parse_args__pa_hex is "" then
                    set hx_parse_args__pa_errors to push(hx_parse_args__pa_errors, "--from-hex needs a non-empty path")
                else
                    set hx_parse_args__pa_options.hex_input to hx_parse_args__pa_hex
                end
                set hx_parse_args__pa_index to hx_parse_args__pa_index + 1
            else if text.starts_with(hx_parse_args__pa_argument, "--hex-input=") then
                set hx_parse_args__pa_hex to text.slice(hx_parse_args__pa_argument, 12, length(hx_parse_args__pa_argument) - 12)
                if hx_parse_args__pa_hex is "" then
                    set hx_parse_args__pa_errors to push(hx_parse_args__pa_errors, "--hex-input needs a non-empty path")
                else
                    set hx_parse_args__pa_options.hex_input to hx_parse_args__pa_hex
                end
                set hx_parse_args__pa_index to hx_parse_args__pa_index + 1
            else if hx_parse_args__pa_argument is "--save-session" then
                set hx_parse_args__pa_options.save_session to yes
                set hx_parse_args__pa_index to hx_parse_args__pa_index + 1
            else if hx_parse_args__pa_argument is "--restore-session" then
                set hx_parse_args__pa_options.restore_session to yes
                set hx_parse_args__pa_index to hx_parse_args__pa_index + 1
            else if hx_parse_args__pa_argument is "--reverse" then
                set hx_parse_args__pa_options.reverse to yes
                set hx_parse_args__pa_index to hx_parse_args__pa_index + 1
            else if hx_parse_args__pa_argument is "--output" or hx_parse_args__pa_argument is "-O" then
                if hx_parse_args__pa_index + 1 >= length(arguments) then
                    set hx_parse_args__pa_errors to push(hx_parse_args__pa_errors, "--output needs a value")
                    set hx_parse_args__pa_index to hx_parse_args__pa_index + 1
                else
                    set hx_parse_args__pa_output to arguments[hx_parse_args__pa_index + 1]
                    if hx_parse_args__pa_output is "" then
                        set hx_parse_args__pa_errors to push(hx_parse_args__pa_errors, "--output needs a non-empty path")
                    else
                        set hx_parse_args__pa_options.output to hx_parse_args__pa_output
                    end
                    set hx_parse_args__pa_index to hx_parse_args__pa_index + 2
                end
            else if text.starts_with(hx_parse_args__pa_argument, "--output=") then
                set hx_parse_args__pa_output to text.slice(hx_parse_args__pa_argument, 9, length(hx_parse_args__pa_argument) - 9)
                if hx_parse_args__pa_output is "" then
                    set hx_parse_args__pa_errors to push(hx_parse_args__pa_errors, "--output needs a non-empty path")
                else
                    set hx_parse_args__pa_options.output to hx_parse_args__pa_output
                end
                set hx_parse_args__pa_index to hx_parse_args__pa_index + 1
            else if hx_parse_args__pa_argument is "--offset" or hx_parse_args__pa_argument is "-o" or hx_parse_args__pa_argument is "--skip" or hx_parse_args__pa_argument is "--seek" then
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
            else if text.starts_with(hx_parse_args__pa_argument, "--offset=") or text.starts_with(hx_parse_args__pa_argument, "--skip=") or text.starts_with(hx_parse_args__pa_argument, "--seek=") then
                set hx_parse_args__pa_separator to text.index_of(hx_parse_args__pa_argument, "=")
                set hx_parse_args__pa_parsed to hx_parse_bounded(text.slice(hx_parse_args__pa_argument, hx_parse_args__pa_separator + 1, length(hx_parse_args__pa_argument) - hx_parse_args__pa_separator - 1), 0, MAX_OFFSET)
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
            else if hx_parse_args__pa_argument is "--width" or hx_parse_args__pa_argument is "-w" or hx_parse_args__pa_argument is "--columns" or hx_parse_args__pa_argument is "--cols" then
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
            else if text.starts_with(hx_parse_args__pa_argument, "--columns=") or text.starts_with(hx_parse_args__pa_argument, "--cols=") then
                set hx_parse_args__pa_separator to text.index_of(hx_parse_args__pa_argument, "=")
                set hx_parse_args__pa_parsed to hx_parse_bounded(text.slice(hx_parse_args__pa_argument, hx_parse_args__pa_separator + 1, length(hx_parse_args__pa_argument) - hx_parse_args__pa_separator - 1), 1, MAX_WIDTH)
                if hx_parse_args__pa_parsed is nothing then
                    set hx_parse_args__pa_errors to push(hx_parse_args__pa_errors, "--columns must be 1-" + to_text(MAX_WIDTH))
                else
                    set hx_parse_args__pa_options.width to hx_parse_args__pa_parsed
                end
                set hx_parse_args__pa_index to hx_parse_args__pa_index + 1
            else if hx_parse_args__pa_argument is "--rows" or hx_parse_args__pa_argument is "-r" or hx_parse_args__pa_argument is "--lines" or hx_parse_args__pa_argument is "--height" then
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
            else if text.starts_with(hx_parse_args__pa_argument, "--lines=") or text.starts_with(hx_parse_args__pa_argument, "--height=") then
                set hx_parse_args__pa_separator to text.index_of(hx_parse_args__pa_argument, "=")
                set hx_parse_args__pa_parsed to hx_parse_bounded(text.slice(hx_parse_args__pa_argument, hx_parse_args__pa_separator + 1, length(hx_parse_args__pa_argument) - hx_parse_args__pa_separator - 1), 1, MAX_ROWS)
                if hx_parse_args__pa_parsed is nothing then
                    set hx_parse_args__pa_errors to push(hx_parse_args__pa_errors, "--lines must be 1-" + to_text(MAX_ROWS))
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
        if hx_parse_args__pa_options.bookmark is not nothing and hx_parse_args__pa_options.goto_bookmark is not nothing then
            set hx_parse_args__pa_errors to push(hx_parse_args__pa_errors, "use either --bookmark or --goto-bookmark, not both")
        end
        if hx_parse_args__pa_options.reverse is yes and hx_parse_args__pa_options.json is yes then
            set hx_parse_args__pa_errors to push(hx_parse_args__pa_errors, "use either --reverse or --json, not both")
        end
        if hx_parse_args__pa_options.reverse is yes and hx_parse_args__pa_options.interactive is yes then
            set hx_parse_args__pa_errors to push(hx_parse_args__pa_errors, "use either --reverse or --interactive, not both")
        end
        if hx_parse_args__pa_options.output is not nothing and hx_parse_args__pa_options.reverse is no then
            set hx_parse_args__pa_errors to push(hx_parse_args__pa_errors, "--output requires --reverse")
        end
        if hx_parse_args__pa_options.stats is yes and hx_parse_args__pa_options.reverse is yes then
            set hx_parse_args__pa_errors to push(hx_parse_args__pa_errors, "use either --stats or --reverse, not both")
        end
        if hx_parse_args__pa_options.stats is yes and hx_parse_args__pa_options.interactive is yes then
            set hx_parse_args__pa_errors to push(hx_parse_args__pa_errors, "use either --stats or --interactive, not both")
        end
        if hx_parse_args__pa_options.check_store is yes or hx_parse_args__pa_options.repair_store is yes then
            if hx_parse_args__pa_options.check_store is yes and hx_parse_args__pa_options.repair_store is yes then
                set hx_parse_args__pa_errors to push(hx_parse_args__pa_errors, "use either --check-store or --repair-store, not both")
            end
            if hx_parse_args__pa_options.json is yes or hx_parse_args__pa_options.interactive is yes or hx_parse_args__pa_options.reverse is yes or hx_parse_args__pa_options.stats is yes then
                set hx_parse_args__pa_errors to push(hx_parse_args__pa_errors, "--check-store and --repair-store cannot be combined with view output modes")
            end
            if hx_parse_args__pa_options.merge_store is not nothing then
                set hx_parse_args__pa_errors to push(hx_parse_args__pa_errors, "--check-store and --repair-store cannot be combined with --merge-store")
            end
            if hx_parse_args__pa_options.bookmark is not nothing or hx_parse_args__pa_options.goto_bookmark is not nothing or hx_parse_args__pa_options.save_session is yes or hx_parse_args__pa_options.restore_session is yes or hx_parse_args__pa_options.hex_input is not nothing then
                set hx_parse_args__pa_errors to push(hx_parse_args__pa_errors, "--check-store and --repair-store cannot be combined with bookmark, session, or hex-input options")
            end
        end
        if hx_parse_args__pa_options.prune_store is yes then
            if hx_parse_args__pa_options.check_store is yes or hx_parse_args__pa_options.repair_store is yes then
                set hx_parse_args__pa_errors to push(hx_parse_args__pa_errors, "use either --prune-store, --check-store or --repair-store, not more than one")
            end
            if hx_parse_args__pa_options.json is yes or hx_parse_args__pa_options.interactive is yes or hx_parse_args__pa_options.reverse is yes or hx_parse_args__pa_options.stats is yes then
                set hx_parse_args__pa_errors to push(hx_parse_args__pa_errors, "--prune-store cannot be combined with view output modes")
            end
            if hx_parse_args__pa_options.merge_store is not nothing then
                set hx_parse_args__pa_errors to push(hx_parse_args__pa_errors, "--prune-store cannot be combined with --merge-store")
            end
            if hx_parse_args__pa_options.list_bookmarks is yes then
                set hx_parse_args__pa_errors to push(hx_parse_args__pa_errors, "--prune-store cannot be combined with --list-bookmarks")
            end
            if hx_parse_args__pa_options.bookmark is not nothing or hx_parse_args__pa_options.goto_bookmark is not nothing or hx_parse_args__pa_options.save_session is yes or hx_parse_args__pa_options.restore_session is yes or hx_parse_args__pa_options.hex_input is not nothing then
                set hx_parse_args__pa_errors to push(hx_parse_args__pa_errors, "--prune-store cannot be combined with bookmark, session, or hex-input options")
            end
        end
        if hx_parse_args__pa_options.merge_store is not nothing and hx_parse_args__pa_options.list_bookmarks is yes then
            set hx_parse_args__pa_errors to push(hx_parse_args__pa_errors, "use either --merge-store or --list-bookmarks, not both")
        end
        if hx_parse_args__pa_options.list_bookmarks is yes then
            if hx_parse_args__pa_options.check_store is yes or hx_parse_args__pa_options.repair_store is yes then
                set hx_parse_args__pa_errors to push(hx_parse_args__pa_errors, "--list-bookmarks cannot be combined with store maintenance modes")
            end
            if hx_parse_args__pa_options.stats is yes or hx_parse_args__pa_options.json is yes or hx_parse_args__pa_options.reverse is yes or hx_parse_args__pa_options.interactive is yes then
                set hx_parse_args__pa_errors to push(hx_parse_args__pa_errors, "--list-bookmarks cannot be combined with view output modes")
            end
            if hx_parse_args__pa_options.bookmark is not nothing or hx_parse_args__pa_options.goto_bookmark is not nothing or hx_parse_args__pa_options.save_session is yes or hx_parse_args__pa_options.restore_session is yes or hx_parse_args__pa_options.hex_input is not nothing then
                set hx_parse_args__pa_errors to push(hx_parse_args__pa_errors, "--list-bookmarks cannot be combined with bookmark, session, or hex-input options")
            end
        end
        if length(hx_parse_args__pa_positional) > 1 then
            set hx_parse_args__pa_errors to push(hx_parse_args__pa_errors, "expected a single file path, got " + to_text(length(hx_parse_args__pa_positional)))
        end
        if length(hx_parse_args__pa_positional) is 0 then
            if hx_parse_args__pa_options.help is no and hx_parse_args__pa_options.version is no and hx_parse_args__pa_options.list_bookmarks is no and hx_parse_args__pa_options.check_store is no and hx_parse_args__pa_options.repair_store is no and hx_parse_args__pa_options.prune_store is no and hx_parse_args__pa_options.merge_store is nothing and hx_parse_args__pa_options.hex_input is nothing then
                set hx_parse_args__pa_options.path to "-"
            end
        else
            set hx_parse_args__pa_options.path to hx_parse_args__pa_positional[0]
        end
        if hx_parse_args__pa_options.path is nothing and hx_parse_args__pa_options.hex_input is not nothing then
            set hx_parse_args__pa_options.path to hx_parse_args__pa_options.hex_input
        end
        if hx_parse_args__pa_options.path is nothing and hx_parse_args__pa_options.list_bookmarks is yes then
            set hx_parse_args__pa_options.path to "-"
        end
        if length(hx_parse_args__pa_positional) is 0 and hx_parse_args__pa_options.merge_store is nothing and hx_parse_args__pa_options.prune_store is no and hx_parse_args__pa_options.check_store is no and hx_parse_args__pa_options.repair_store is no and (hx_parse_args__pa_options.bookmark is not nothing or hx_parse_args__pa_options.goto_bookmark is not nothing) then
            set hx_parse_args__pa_errors to push(hx_parse_args__pa_errors, "--bookmark and --goto-bookmark require a FILE")
        end
        if hx_parse_args__pa_options.merge_store is not nothing and hx_parse_args__pa_options.path is nothing then
            if hx_parse_args__pa_options.stats is yes or hx_parse_args__pa_options.json is yes or hx_parse_args__pa_options.reverse is yes or hx_parse_args__pa_options.interactive is yes then
                set hx_parse_args__pa_errors to push(hx_parse_args__pa_errors, "--merge-store without FILE cannot be combined with view output modes")
            end
            if hx_parse_args__pa_options.bookmark is not nothing or hx_parse_args__pa_options.goto_bookmark is not nothing or hx_parse_args__pa_options.save_session is yes or hx_parse_args__pa_options.restore_session is yes then
                set hx_parse_args__pa_errors to push(hx_parse_args__pa_errors, "--merge-store without FILE cannot be combined with bookmark or session options")
            end
        end
        set hx_parse_args__pa_options.errors to hx_parse_args__pa_errors
        give back hx_parse_args__pa_options
    end
    // ---- Help and entry point --------------------------------------------
    to hx_help_text()
        give back APP_NAME + " " + APP_VERSION + " - hex viewer with colored byte classes, an ASCII panel and offset navigation\n\nUsage:\n  rb run src/app-hexyl.rb [options] FILE\n  rb run src/app-hexyl.rb -i [options] FILE\n  rb run src/app-hexyl.rb - [options] < input\n\nOptions:\n  -o, --offset N        start at byte offset N (decimal, 0x hex, 0b binary, 0o octal)\n  -l, --length N        show at most N bytes from the offset\n  -w, --width N         bytes per line, 1-" + to_text(MAX_WIDTH) + " (default " + to_text(DEFAULT_WIDTH) + ")\n      --columns N       alias for --width (--cols is also accepted)\n  -r, --rows N          rows per page, 1-" + to_text(MAX_ROWS) + " (default " + to_text(DEFAULT_ROWS) + ")\n      --lines N         alias for --rows (--height is also accepted)\n  -s, --search TEXT     jump to the first occurrence of UTF-8 text\n      --find TEXT       alias for --search\n  -x, --search-hex HEX  jump to a byte pattern such as \"41 42\" or 0x4142\n      --find-hex HEX    alias for --search-hex\n      --color[=MODE]    color mode: auto, always, or never\n      --no-color        disable ANSI byte coloring (same as --color=never)\n      --plain           print plain text with no ANSI escapes\n  -i, --interactive     start the line-oriented viewer (each key needs Enter)\n      --json            print the visible page as JSON\n  -u, --uppercase       render hex digits in uppercase\n      --lowercase       render hex digits in lowercase\n      --group-size N    group bytes in the hex panel, 0 disables grouping\n      --ascii           show the ASCII panel (default)\n      --no-ascii        hide the ASCII panel\n      --squeeze         collapse repeated rows into '*'\n      --no-squeeze      show every row\n      --pager           emit every page as a form-feed stream for a pager\n      --no-pager        print only the selected page (default)\n      --stream          stream the whole window as rows without page headers\n      --border STYLE    ASCII-panel frame: ascii, unicode, or none\n      --no-border       hide the ASCII-panel frame\n      --chunk-size N    byte-window chunk size, 1-" + to_text(MAX_CHUNK_SIZE) + " (default " + to_text(DEFAULT_CHUNK_SIZE) + ")\n      --store PATH      bookmark and session store file (default " + DEFAULT_STORE + ")\n      --bookmark NAME   save the current offset as NAME\n      --goto-bookmark N jump to a saved bookmark\n      --list-bookmarks  list saved bookmarks for FILE (--bookmarks is an alias)\n      --save-session    save the current view for FILE\n      --restore-session restore the saved view for FILE\n      --merge-store P   union bookmarks and sessions from another store P\n      --check-store     validate the bookmark store and report recovery (FILE optional)\n      --repair-store    recovery-check and rewrite a compacted bookmark store (FILE optional)\n      --prune-store     drop bookmarks and sessions whose files no longer exist\n      --from-hex PATH   decode a hex dump from PATH instead of raw bytes\n      --stats           print file and store statistics instead of a page (--json for JSON)\n      --reverse         dump all bytes as hex instead of a page\n  -O, --output PATH     write --reverse output to PATH instead of stdout\n  -h, --help            show this help\n  -V, --version         show the version\n\nKeys in interactive mode:\n  n/next, p/prev        page down or up\n  j/down, k/up          scroll one line\n  g/home, G/end         first or last page\n  g OFFSET, :OFFSET     jump to a decimal or 0x offset\n  g +N, g -N            jump forward or backward from the current offset\n  s/find TEXT           find the next text match (wraps at the end)\n  x/find-hex HEX        find the next hex byte pattern\n  S/find-prev           find the previous match; find-next repeats\n  width N, rows N       change the layout\n  color on|off|auto     toggle byte coloring\n  uppercase, lowercase  toggle uppercase hex digits\n  group N               group the hex panel (0 disables)\n  ascii, no-ascii       toggle the ASCII panel\n  squeeze, no-squeeze   toggle collapsing repeated rows\n  border STYLE          set the ASCII-panel frame (ascii, unicode, none)\n  no-border             hide the ASCII-panel frame\n  bookmark NAME         save the current offset as NAME\n  bookmarks             list saved bookmarks\n  delete-bookmark NAME  forget a saved bookmark\n  goto-bookmark NAME    jump to a saved bookmark\n  save-session          save the current view\n  restore-session       restore the saved view\n  merge-store PATH      union bookmarks and sessions from another store\n  reload, refresh       re-read the file or refresh the status\n  h/help/?, q/quit      toggle help or quit (a blank line also quits)\n\nByte classes: NUL red, control yellow, whitespace blue, printable green,\nhigh bytes magenta. Without a tty-detection API --color=auto renders plain\ntext; pass --color or --color=always to force ANSI colors. Redblue reads text\nas UTF-8, so files that are not valid UTF-8 are rejected with an error.\nSee docs/ledger/app-hexyl.md for the tracked core limitations."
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
    to hx_render_reverse(state)
        set hx_render_reverse__rr_view to hx_view_from_state(state)
        set hx_render_reverse__rr_lines to []
        if is_list(state.data) is no then
            give back ""
        end
        set hx_render_reverse__rr_size to length(state.data)
        if hx_render_reverse__rr_size <= 0 then
            give back ""
        end
        set hx_render_reverse__rr_page_width to state.width
        if is_number(hx_render_reverse__rr_page_width) is no then
            set hx_render_reverse__rr_page_width to DEFAULT_WIDTH
        end
        set hx_render_reverse__rr_page_width to math.floor(hx_render_reverse__rr_page_width)
        if hx_render_reverse__rr_page_width < 1 then
            set hx_render_reverse__rr_page_width to DEFAULT_WIDTH
        end
        set hx_render_reverse__rr_offset to 0
        while hx_render_reverse__rr_offset < hx_render_reverse__rr_size
            set hx_render_reverse__rr_width to hx_render_reverse__rr_page_width
            if hx_render_reverse__rr_size - hx_render_reverse__rr_offset < hx_render_reverse__rr_width then
                set hx_render_reverse__rr_width to hx_render_reverse__rr_size - hx_render_reverse__rr_offset
            end
            set hx_render_reverse__rr_lines to push(hx_render_reverse__rr_lines, hx_render_line_view(state.data, hx_render_reverse__rr_offset, hx_render_reverse__rr_width, no, hx_render_reverse__rr_size, nothing, 0, hx_render_reverse__rr_view))
            set hx_render_reverse__rr_offset to hx_render_reverse__rr_offset + hx_render_reverse__rr_width
        end
        give back text.join(hx_render_reverse__rr_lines, "\n")
    end
    to hx_write_bytes(path, data)
        if path is nothing or path is "" or path is "-" or path is "/dev/stdout" then
            print data
            give back {ok: yes, message: ""}
        end
        try
            bytes.write(to_text(path), bytes.from_text(data))
        catch error of Error hx_write_bytes__wb_problem
            give back {ok: no, message: "cannot write " + hx_sanitize(to_text(path)) + ": " + hx_sanitize(to_text(hx_write_bytes__wb_problem.message))}
        end
        give back {ok: yes, message: ""}
    end
    to hx_list_bookmarks(options)
        import hexyl_store
        set hx_list_bookmarks__lb_read to hexyl_store.hs_store_read(hx_store_path(options))
        if hx_list_bookmarks__lb_read.ok is no then
            console.error("Error: " + hx_sanitize(hx_list_bookmarks__lb_read.message))
            give back nothing
        end
        if options.path is nothing then
            set hx_list_bookmarks__lb_entries to hexyl_store.hs_all_bookmarks(hx_list_bookmarks__lb_read.store)
            if length(hx_list_bookmarks__lb_entries) is 0 then
                say "no bookmarks in " + hx_store_path(options)
                give back nothing
            end
            for each hx_list_bookmarks__lb_entry in hx_list_bookmarks__lb_entries
                say hx_sanitize(hx_list_bookmarks__lb_entry.path) + ": " + hx_sanitize(hx_list_bookmarks__lb_entry.name) + "@" + hx_hex_offset(hx_list_bookmarks__lb_entry.offset, OFFSET_DIGITS)
            end
            give back nothing
        end
        set hx_list_bookmarks__lb_for to hexyl_store.hs_bookmarks_for(hx_list_bookmarks__lb_read.store, options.path)
        if length(hx_list_bookmarks__lb_for) is 0 then
            say "no bookmarks for " + hx_sanitize(to_text(options.path))
            give back nothing
        end
        for each hx_list_bookmarks__lb_match in hx_list_bookmarks__lb_for
            say hx_sanitize(hx_list_bookmarks__lb_match.name) + "@" + hx_hex_offset(hx_list_bookmarks__lb_match.offset, OFFSET_DIGITS)
        end
        give back nothing
    end
    to main(main_arguments)
        import hexyl_store
        set main_options to hx_parse_args(main_arguments)
        if main_options.help is yes then
            say hx_help_text()
            give back nothing
        end
        if main_options.version is yes then
            say APP_NAME + " " + APP_VERSION
            give back nothing
        end
        if main_options.path is nothing and main_options.list_bookmarks is no and main_options.check_store is no and main_options.repair_store is no and main_options.prune_store is no and main_options.merge_store is nothing and main_options.hex_input is nothing then
            set main_options.path to "-"
        end
        if length(main_options.errors) > 0 then
            for each main_problem in main_options.errors
                console.error("Error: " + main_problem)
            end
            console.error("Try '" + APP_NAME + " --help' for usage.")
            give back nothing
        end
        if main_options.list_bookmarks is yes then
            hx_list_bookmarks(main_options)
            give back nothing
        end
        if main_options.check_store is yes or main_options.repair_store is yes then
            hx_store_report(main_options, main_options.repair_store)
            give back nothing
        end
        if main_options.prune_store is yes then
            hx_prune_store(main_options)
            give back nothing
        end
        if main_options.merge_store is not nothing and main_options.path is nothing then
            set main_store_state to hx_initial_state(main_options, [])
            set main_store_merged to hx_merge_store(main_store_state, main_options.merge_store)
            if main_store_merged.ok is no then
                console.error("Error: " + hx_sanitize(main_store_merged.message))
                give back nothing
            end
            say hx_sanitize(main_store_merged.message)
            give back nothing
        end
        set main_loaded to hx_load_file(main_options.path)
        if main_options.hex_input is not nothing then
            set main_loaded to hx_load_hex_dump(main_options.hex_input)
        end
        if main_loaded.ok is no then
            console.error("Error: " + main_loaded.message)
            give back nothing
        end
        set main_state to hx_initial_state(main_options, main_loaded.data)
        if main_options.hex_input is not nothing then
            set main_state.message to hx_sanitize(main_loaded.message)
        end
        set main_store_read to hexyl_store.hs_store_read(hx_store_path(main_options))
        if main_store_read.ok is yes then
            set main_state.store to main_store_read.store
            if main_store_read.fresh is not yes then
                set main_state.store_digest to hexyl_store.hs_store_digest(main_store_read.store)
            end
        end
        if main_options.merge_store is not nothing then
            set main_merged to hx_merge_store(main_state, main_options.merge_store)
            if main_merged.ok is no then
                console.error("Error: " + hx_sanitize(main_merged.message))
                give back nothing
            end
            set main_state to main_merged.state
            set main_state.message to hx_sanitize(main_merged.message)
        end
        if main_options.restore_session is yes then
            set main_view to hexyl_store.hs_view_get(main_state.store, main_state.path)
            if main_view is not nothing then
                set main_state.offset to hx_clamp_offset(main_view.offset, main_state.size)
                set main_state.width to main_view.width
                set main_state.rows to main_view.rows
                set main_state.color_mode to main_view.color
                if main_view.color is "always" then
                    set main_state.use_color to yes
                else
                    set main_state.use_color to no
                end
            end
        end
        if main_options.goto_bookmark is not nothing then
            set main_bookmark_offset to hexyl_store.hs_bookmark_get(main_state.store, main_state.path, main_options.goto_bookmark)
            if main_bookmark_offset is nothing then
                console.error("Error: no bookmark named " + hx_sanitize(to_text(main_options.goto_bookmark)))
                give back nothing
            end
            set main_state.offset to hx_clamp_offset(main_bookmark_offset, main_state.size)
        end
        if main_options.bookmark is not nothing then
            set main_bookmark_set to hexyl_store.hs_bookmark_set(main_state.store, main_state.path, main_options.bookmark, main_state.offset, 0)
            if main_bookmark_set.ok is no then
                console.error("Error: " + hx_sanitize(main_bookmark_set.message))
                give back nothing
            end
            set main_state.store to main_bookmark_set.store
            set main_bookmark_persist to hx_persist_store(main_state)
            if main_bookmark_persist.ok is no then
                console.error("Error: " + hx_sanitize(main_bookmark_persist.message))
                give back nothing
            end
            set main_state.store to main_bookmark_persist.store
            set main_state.store_digest to main_bookmark_persist.digest
        end
        if main_options.save_session is yes then
            set main_view_saved to hexyl_store.hs_view_set(main_state.store, main_state.path, main_state.offset, main_state.width, main_state.rows, main_state.color_mode, 0)
            set main_state.store to main_view_saved.store
            set main_view_persist to hx_persist_store(main_state)
            if main_view_persist.ok is no then
                console.error("Error: " + hx_sanitize(main_view_persist.message))
                give back nothing
            end
            set main_state.store to main_view_persist.store
            set main_state.store_digest to main_view_persist.digest
        end
        if main_options.stats is yes then
            if main_options.json is yes then
                say hx_json_escape_unsafe(json.stringify(hx_stats(main_state)))
            else
                say hx_render_stats(main_state)
            end
            give back nothing
        end
        if main_options.reverse is yes then
            set main_reverse_written to hx_write_bytes(main_options.output, hx_render_reverse(main_state) + "\n")
            if main_reverse_written.ok is no then
                console.error("Error: " + hx_sanitize(main_reverse_written.message))
            end
            give back nothing
        end
        if main_options.json is yes then
            say hx_json_escape_unsafe(json.stringify(hx_render_json(main_state)))
            give back nothing
        end
        if main_options.pager is yes then
            set main_finish to hx_visible_finish(main_state)
            set main_offset to main_state.offset
            set main_step to 1
            if is_number(main_state.rows) is yes and is_number(main_state.width) is yes then
                set main_step to main_state.rows * main_state.width
            end
            set main_step to math.floor(main_step)
            if main_step < 1 then
                set main_step to 1
            end
            set main_first_page to yes
            while main_offset < main_finish
                set main_page to hx_pager_page_state(main_state, main_offset, main_finish)
                if main_first_page is no then
                    print bytes.text([12])
                end
                say hx_render_screen(main_page)
                set main_first_page to no
                set main_previous to main_offset
                set main_offset to main_offset + main_step
                if main_offset <= main_previous then
                    break
                end
            end
            give back nothing
        end
        if main_options.stream is yes then
            set main_stream_finish to hx_stream_finish(main_state)
            set main_stream_width to main_state.width
            if is_number(main_stream_width) is no then
                set main_stream_width to DEFAULT_WIDTH
            end
            set main_stream_width to math.floor(main_stream_width)
            if main_stream_width < 1 then
                set main_stream_width to DEFAULT_WIDTH
            end
            set main_stream_offset to main_state.offset
            set main_stream_view to hx_view_from_state(main_state)
            while main_stream_offset < main_state.size and main_stream_offset < main_stream_finish
                set main_stream_rows to hx_stream_lines(main_state.data, main_stream_offset, 1, main_stream_width, main_state.use_color, main_stream_finish, main_state.search_match, main_state.search_length, main_stream_view, main_state.size, main_state.chunk_size)
                if length(main_stream_rows) is 0 then
                    break
                end
                for each main_stream_line in main_stream_rows
                    say main_stream_line
                end
                set main_stream_offset to main_stream_offset + main_stream_width
            end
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
