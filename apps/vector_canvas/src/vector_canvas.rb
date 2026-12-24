// vector_canvas - a small ASCII/Box diagram editor and SVG flowchart exporter.
//
// A document is a plain record with a title, a list of box nodes and a list of
// directed edges. Nodes are positioned on a character grid. Rendering the same
// model twice always produces the same ASCII art or SVG markup.
module VectorCanvas

    constant MIN_NODE_WIDTH to 7
    constant NODE_HEIGHT to 3
    constant CELL_SIZE to 40
    constant APP_NAME to "vector_canvas"
    constant APP_VERSION to "0.2.0"
    constant LOCK_SUFFIX to ".lock"
    constant BACKUP_SUFFIX to ".bak"
    constant SNAPSHOT_SUFFIX to ".bak."
    constant TEMP_INFIX to ".tmp."
    constant DEFAULT_SNAPSHOT_COUNT to 5
    constant MAX_SNAPSHOT_COUNT to 100
    constant LOCK_STALE_SECONDS to 300
    constant MAX_LABEL_CHARS to 4096
    constant MAX_NODE_DIMENSION to 4096
    constant MAX_COORD to 1000000
    constant MAX_NODES to 4096
    constant MAX_EDGES to 8192
    constant MAX_LINES to 20000
    constant MAX_ID_CHARS to 64
    constant MAX_ID_SEQUENCE to 1000000000
    constant MAX_CANVAS_WIDTH to 4096
    constant MAX_CANVAS_HEIGHT to 4096
    constant MAX_CANVAS_CELLS to 1000000
    constant MAX_DRAW_CELLS to 2000000
    constant CELL_KEY_BASE to 4000000
    constant MAX_FILE_BYTES to 8388608
    constant MAX_LINE_CHARS to 16384
    constant MAX_WARNING_TOKEN to 80
    constant MAX_WARNINGS to 100
    constant MAX_SNAPSHOT_SCAN to 2048
    constant MAX_POINTS to 100000

    // ---- small shared helpers -------------------------------------------
    to smaller(f0_left, f0_right)
        if f0_left < f0_right then
            give back f0_left
        end
        give back f0_right
    end

    to larger(f1_left, f1_right)
        if f1_left > f1_right then
            give back f1_left
        end
        give back f1_right
    end

    // Reject NaN and infinities while keeping finite whole numbers (including
    // values beyond the exact-integer range) available to clamp helpers.
    to is_finite_number(f2n_value)
        if not is_number(f2n_value) then
            give back no
        end
        if f2n_value is not f2n_value then
            give back no
        end
        if f2n_value > 1e308 or f2n_value < -1e308 then
            give back no
        end
        give back yes
    end

    to to_int_or(f2_value, f2_fallback)
        if is_finite_number(f2_value) is yes then
            set f2_floor to floor(f2_value)
            if is_finite_number(f2_floor) is yes then
                give back f2_floor
            end
            give back f2_fallback
        end
        if is_text(f2_value) then
            set f2_clean to trim(f2_value)
            set f2_result to f2_fallback
            try
                set f2_result to floor(to_number(f2_clean))
                if is_finite_number(f2_result) is no then
                    set f2_result to f2_fallback
                end
            catch f2_number_error
                // Whole numbers beyond the finite float range would otherwise
                // collapse to the fallback. Saturate them instead so range
                // checks still clamp huge coordinates to their proper bound.
                if f2_clean is not "" then
                    if regex.is_match(f2_clean, "^-?[0-9]+$") is yes then
                        if starts_with(f2_clean, "-") then
                            give back -9007199254740992
                        end
                        give back 9007199254740992
                    end
                end
                set f2_result to f2_fallback
            end
            give back f2_result
        end
        give back f2_fallback
    end

    to is_not_empty(f2a_value)
        give back f2a_value is not ""
    end

    // Return the longest prefix whose UTF-8 encoding fits in limit bytes.
    // Used to bound hostile text without splitting multi-byte characters.
    to vc_truncate_text_bytes(value, limit)
        set ttb_text to to_text(value)
        if is_finite_number(limit) is no then
            give back ""
        end
        set ttb_limit to floor(limit)
        if ttb_limit <= 0 then
            give back ""
        end
        if length(bytes.from_text(ttb_text)) <= ttb_limit then
            give back ttb_text
        end
        set ttb_low to 0
        set ttb_high to length(ttb_text)
        if ttb_high > ttb_limit then
            set ttb_high to ttb_limit
        end
        while ttb_low < ttb_high
            set ttb_mid to floor((ttb_low + ttb_high + 1) / 2)
            if length(bytes.from_text(text.slice(ttb_text, 0, ttb_mid))) <= ttb_limit then
                set ttb_low to ttb_mid
            else
                set ttb_high to ttb_mid - 1
            end
        end
        give back text.slice(ttb_text, 0, ttb_low)
    end

    // Trim a byte list back to the last complete UTF-8 sequence so byte
    // truncation of a long line never splits a multi-byte character.
    to vc_trim_utf8_bytes(value)
        if not is_list(value) then
            give back []
        end
        set tub_n to length(value)
        if tub_n <= 0 then
            give back value
        end
        set tub_i to tub_n - 1
        set tub_cont to 0
        while tub_i >= 0 and tub_cont < 3 and value[tub_i] >= 128 and value[tub_i] <= 191
            set tub_cont to tub_cont + 1
            set tub_i to tub_i - 1
        end
        if tub_i < 0 then
            give back value
        end
        set tub_lead to value[tub_i]
        set tub_need to 1
        if tub_lead >= 194 and tub_lead <= 223 then
            set tub_need to 2
        else if tub_lead >= 224 and tub_lead <= 239 then
            set tub_need to 3
        else if tub_lead >= 240 and tub_lead <= 244 then
            set tub_need to 4
        end
        if tub_need > 1 and tub_n - tub_i < tub_need then
            give back take(value, tub_i)
        end
        give back value
    end

    to clamp_coord(f2b_value, f2b_fallback)
        set f2b_clean to to_int_or(f2b_value, f2b_fallback)
        if f2b_clean < -MAX_COORD then
            give back -MAX_COORD
        end
        if f2b_clean > MAX_COORD then
            give back MAX_COORD
        end
        give back f2b_clean
    end

    to clamp_dimension(f2c_value, f2c_fallback)
        set f2c_clean to to_int_or(f2c_value, f2c_fallback)
        if f2c_clean < 1 then
            give back f2c_fallback
        end
        if f2c_clean > MAX_NODE_DIMENSION then
            give back MAX_NODE_DIMENSION
        end
        give back f2c_clean
    end

    // Keep generated-id counters inside the exactly representable integer
    // range. A hostile diagram can carry an id such as "n1000000000000000000000";
    // bumping that float by one never changes it, so the allocator would spin
    // forever trying to escape an id it can never reach. Normalising the
    // counter to a small safe value guarantees forward progress.
    to safe_sequence(f2d_value, f2d_fallback)
        set f2d_number to to_int_or(f2d_value, f2d_fallback)
        if f2d_number < 1 then
            give back f2d_fallback
        end
        if f2d_number > MAX_ID_SEQUENCE then
            give back f2d_fallback
        end
        give back floor(f2d_number)
    end

    to spaces(f3_count)
        if is_finite_number(f3_count) is no then
            give back ""
        end
        set f3_count to floor(f3_count)
        if f3_count <= 0 then
            give back ""
        end
        if f3_count > MAX_DRAW_CELLS then
            give back ""
        end
        // Linear-time construction: avoid repeated immutable-string
        // concatenation for large grids and labels.
        give back text.pad("", f3_count, " ")
    end

    to trim_right(f4_value)
        set f4_out to to_text(f4_value)
        set f4_end to length(f4_out)
        while f4_end > 0
            if text.slice(f4_out, f4_end - 1, 1) is not " " then
                break
            end
            set f4_end to f4_end - 1
        end
        if f4_end is length(f4_out) then
            give back f4_out
        end
        give back text.slice(f4_out, 0, f4_end)
    end

    // Remove C0 controls, DEL, the UTF-8 encoded C1 range (U+0080..U+009F),
    // and the XML-invalid noncharacters U+FFFE/U+FFFF so labels cannot inject
    // terminal escape sequences or break the SVG document.
    // Remove C0 controls, DEL, C1 controls, XML-invalid U+FFFE/U+FFFF, and
    // replace malformed UTF-8 (including encoded surrogates) with U+FFFD so
    // labels cannot inject terminal escapes or invalid XML.
    to strip_control_chars(f5a_value)
        set f5a_raw to bytes.from_text(to_text(f5a_value))
        set f5a_out to []
        set f5a_i to 0
        set f5a_n to length(f5a_raw)
        while f5a_i < f5a_n
            set f5a_b0 to f5a_raw[f5a_i]
            set f5a_size to 0
            set f5a_valid to no
            set f5a_cp to 0
            if f5a_b0 <= 127 then
                set f5a_size to 1
                set f5a_valid to yes
                set f5a_cp to f5a_b0
            else if f5a_b0 >= 194 and f5a_b0 <= 223 then
                if f5a_i + 1 < f5a_n then
                    set f5a_b1 to f5a_raw[f5a_i + 1]
                    if f5a_b1 >= 128 and f5a_b1 <= 191 then
                        set f5a_size to 2
                        set f5a_valid to yes
                        set f5a_cp to (f5a_b0 - 192) * 64 + (f5a_b1 - 128)
                    end
                end
            else if f5a_b0 >= 224 and f5a_b0 <= 239 then
                if f5a_i + 2 < f5a_n then
                    set f5a_b1 to f5a_raw[f5a_i + 1]
                    set f5a_b2 to f5a_raw[f5a_i + 2]
                    set f5a_b1_ok to f5a_b1 >= 128 and f5a_b1 <= 191
                    if f5a_b0 is 224 then
                        set f5a_b1_ok to f5a_b1 >= 160 and f5a_b1 <= 191
                    else if f5a_b0 is 237 then
                        set f5a_b1_ok to f5a_b1 >= 128 and f5a_b1 <= 159
                    end
                    if f5a_b1_ok is yes and f5a_b2 >= 128 and f5a_b2 <= 191 then
                        set f5a_size to 3
                        set f5a_valid to yes
                        set f5a_cp to (f5a_b0 - 224) * 4096 + (f5a_b1 - 128) * 64 + (f5a_b2 - 128)
                    end
                end
            else if f5a_b0 >= 240 and f5a_b0 <= 244 then
                if f5a_i + 3 < f5a_n then
                    set f5a_b1 to f5a_raw[f5a_i + 1]
                    set f5a_b2 to f5a_raw[f5a_i + 2]
                    set f5a_b3 to f5a_raw[f5a_i + 3]
                    set f5a_b1_ok to f5a_b1 >= 128 and f5a_b1 <= 191
                    if f5a_b0 is 240 then
                        set f5a_b1_ok to f5a_b1 >= 144 and f5a_b1 <= 191
                    else if f5a_b0 is 244 then
                        set f5a_b1_ok to f5a_b1 >= 128 and f5a_b1 <= 143
                    end
                    if f5a_b1_ok is yes and f5a_b2 >= 128 and f5a_b2 <= 191 and f5a_b3 >= 128 and f5a_b3 <= 191 then
                        set f5a_size to 4
                        set f5a_valid to yes
                        set f5a_cp to (f5a_b0 - 240) * 262144 + (f5a_b1 - 128) * 4096 + (f5a_b2 - 128) * 64 + (f5a_b3 - 128)
                    end
                end
            end
            if f5a_valid is no then
                set f5a_out to push(f5a_out, 239)
                set f5a_out to push(f5a_out, 191)
                set f5a_out to push(f5a_out, 189)
                set f5a_i to f5a_i + 1
            else
                set f5a_drop to no
                if f5a_cp < 32 or f5a_cp is 127 then
                    set f5a_drop to yes
                else if f5a_cp >= 128 and f5a_cp <= 159 then
                    set f5a_drop to yes
                else if f5a_cp >= 64976 and f5a_cp <= 64991 then
                    set f5a_drop to yes
                else if f5a_cp % 65536 >= 65534 then
                    set f5a_drop to yes
                else if f5a_cp is 1564 then
                    // U+061C ARABIC LETTER MARK (bidi control)
                    set f5a_drop to yes
                else if f5a_cp is 8206 or f5a_cp is 8207 then
                    // U+200E LRM / U+200F RLM (bidi controls)
                    set f5a_drop to yes
                else if f5a_cp >= 8234 and f5a_cp <= 8238 then
                    // U+202A..U+202E bidi embedding/override/isolate controls
                    set f5a_drop to yes
                else if f5a_cp is 8232 or f5a_cp is 8233 then
                    // U+2028 LINE SEPARATOR / U+2029 PARAGRAPH SEPARATOR
                    set f5a_drop to yes
                else if f5a_cp >= 8294 and f5a_cp <= 8297 then
                    // U+2066..U+2069 bidi isolate controls
                    set f5a_drop to yes
                else if f5a_cp is 173 then
                    // U+00AD SOFT HYPHEN (invisible format character)
                    set f5a_drop to yes
                else if f5a_cp is 847 then
                    // U+034F COMBINING GRAPHEME JOINER
                    set f5a_drop to yes
                else if f5a_cp is 6158 then
                    // U+180E MONGOLIAN VOWEL SEPARATOR
                    set f5a_drop to yes
                else if f5a_cp >= 8203 and f5a_cp <= 8207 then
                    // U+200B..U+200F zero-width and bidi marks
                    set f5a_drop to yes
                else if f5a_cp >= 8288 and f5a_cp <= 8303 then
                    // U+2060..U+206F invisible format controls
                    set f5a_drop to yes
                else if f5a_cp >= 65024 and f5a_cp <= 65039 then
                    // U+FE00..U+FE0F variation selectors
                    set f5a_drop to yes
                else if f5a_cp is 65279 then
                    // U+FEFF ZERO WIDTH NO-BREAK SPACE / BOM
                    set f5a_drop to yes
                else if f5a_cp >= 65529 and f5a_cp <= 65531 then
                    // U+FFF9..U+FFFB interlinear annotation controls
                    set f5a_drop to yes
                else if f5a_cp >= 917504 and f5a_cp <= 917631 then
                    // U+E0000..U+E007F Unicode tag characters
                    set f5a_drop to yes
                else if f5a_cp >= 917760 and f5a_cp <= 917999 then
                    // U+E0100..U+E01EF variation selectors supplement
                    set f5a_drop to yes
                end
                if f5a_drop is no then
                    set f5a_k to 0
                    while f5a_k < f5a_size
                        set f5a_out to push(f5a_out, f5a_raw[f5a_i + f5a_k])
                        set f5a_k to f5a_k + 1
                    end
                end
                set f5a_i to f5a_i + f5a_size
            end
        end
        give back bytes.text(f5a_out)
    end

    to sanitize_label(f5_value)
        if f5_value is nothing then
            give back ""
        end
        set f5_out to to_text(f5_value)
        set f5_out to text.replace(f5_out, "\r", " ")
        set f5_out to text.replace(f5_out, "\n", " ")
        set f5_out to text.replace(f5_out, "\t", " ")
        set f5_out to strip_control_chars(f5_out)
        set f5_out to trim(f5_out)
        if length(f5_out) > MAX_LABEL_CHARS then
            set f5_out to trim(text.slice(f5_out, 0, MAX_LABEL_CHARS))
        end
        give back f5_out
    end

    to vc_cli_line(value)
        set vcl_out to to_text(value)
        set vcl_out to text.replace(vcl_out, "\r", " ")
        set vcl_out to text.replace(vcl_out, "\n", " ")
        set vcl_out to text.replace(vcl_out, "\t", " ")
        give back strip_control_chars(vcl_out)
    end

    to add_parse_warning(items, message)
        if not is_list(items) then
            give back []
        end
        if length(items) >= MAX_WARNINGS then
            if length(items) is MAX_WARNINGS then
                give back push(items, "additional warnings suppressed")
            end
            give back items
        end
        give back push(items, message)
    end

    to pad_left_text(value, width, fill)
        set plt_out to to_text(value)
        set plt_fill to to_text(fill)
        if length(plt_fill) < 1 then
            set plt_fill to "0"
        end
        if is_finite_number(width) is no then
            give back plt_out
        end
        set plt_width to floor(width)
        if plt_width <= 0 then
            give back plt_out
        end
        if plt_width > MAX_DRAW_CELLS then
            set plt_width to MAX_DRAW_CELLS
        end
        if length(plt_out) >= plt_width then
            give back plt_out
        end
        set plt_needed to plt_width - length(plt_out)
        set plt_char to text.slice(plt_fill, 0, 1)
        set plt_chunks to []
        set plt_remaining to plt_needed
        while plt_remaining > 0
            set plt_piece to plt_remaining
            if plt_piece > 1000000 then
                set plt_piece to 1000000
            end
            set plt_chunks to push(plt_chunks, text.pad("", plt_piece, plt_char))
            set plt_remaining to plt_remaining - plt_piece
        end
        give back text.join(plt_chunks, "") + plt_out
    end

    to sanitize_id(f5b_value)
        if f5b_value is nothing then
            give back ""
        end
        set f5b_out to trim(strip_control_chars(to_text(f5b_value)))
        if length(f5b_out) > MAX_ID_CHARS then
            set f5b_out to text.slice(f5b_out, 0, MAX_ID_CHARS)
        end
        set f5b_out to regex.replace(f5b_out, "[^A-Za-z0-9_-]", "_")
        if f5b_out is "_" then
            set f5b_out to ""
        end
        give back f5b_out
    end

    to is_valid_id_text(f5b2_value)
        if not is_text(f5b2_value) then
            give back no
        end
        if length(f5b2_value) < 1 or length(f5b2_value) > MAX_ID_CHARS then
            give back no
        end
        if regex.is_match(f5b2_value, "^[A-Za-z0-9_-]+$") is no then
            give back no
        end
        if sanitize_id(f5b2_value) is not f5b2_value then
            give back no
        end
        give back yes
    end

    to warning_token(f5b3_value)
        set f5b3_text to to_text(f5b3_value)
        set f5b3_clean to trim(strip_control_chars(f5b3_text))
        if length(f5b3_clean) > MAX_WARNING_TOKEN then
            set f5b3_clean to text.slice(f5b3_clean, 0, MAX_WARNING_TOKEN) + "..."
        end
        give back f5b3_clean
    end

    to is_integer_text(f5c_value)
        if not is_text(f5c_value) then
            give back no
        end
        set f5c_clean to trim(f5c_value)
        if f5c_clean is "" then
            give back no
        end
        give back regex.is_match(f5c_clean, "^-?[0-9]+$")
    end

    to utf8_char_list(f5d_value)
        set f5d_raw to bytes.from_text(to_text(f5d_value))
        set f5d_out to []
        set f5d_i to 0
        set f5d_replacement to bytes.text([239, 191, 189])
        while f5d_i < length(f5d_raw)
            set f5d_b0 to f5d_raw[f5d_i]
            set f5d_size to 0
            set f5d_valid to no
            if f5d_b0 <= 127 then
                set f5d_size to 1
                set f5d_valid to yes
            else if f5d_b0 >= 194 and f5d_b0 <= 223 then
                if f5d_i + 1 < length(f5d_raw) then
                    set f5d_b1 to f5d_raw[f5d_i + 1]
                    if f5d_b1 >= 128 and f5d_b1 <= 191 then
                        set f5d_size to 2
                        set f5d_valid to yes
                    end
                end
            else if f5d_b0 >= 224 and f5d_b0 <= 239 then
                if f5d_i + 2 < length(f5d_raw) then
                    set f5d_b1 to f5d_raw[f5d_i + 1]
                    set f5d_b2 to f5d_raw[f5d_i + 2]
                    set f5d_b1_ok to f5d_b1 >= 128 and f5d_b1 <= 191
                    if f5d_b0 is 224 then
                        set f5d_b1_ok to f5d_b1 >= 160 and f5d_b1 <= 191
                    else if f5d_b0 is 237 then
                        set f5d_b1_ok to f5d_b1 >= 128 and f5d_b1 <= 159
                    end
                    if f5d_b1_ok is yes and f5d_b2 >= 128 and f5d_b2 <= 191 then
                        set f5d_size to 3
                        set f5d_valid to yes
                    end
                end
            else if f5d_b0 >= 240 and f5d_b0 <= 244 then
                if f5d_i + 3 < length(f5d_raw) then
                    set f5d_b1 to f5d_raw[f5d_i + 1]
                    set f5d_b2 to f5d_raw[f5d_i + 2]
                    set f5d_b3 to f5d_raw[f5d_i + 3]
                    set f5d_b1_ok to f5d_b1 >= 128 and f5d_b1 <= 191
                    if f5d_b0 is 240 then
                        set f5d_b1_ok to f5d_b1 >= 144 and f5d_b1 <= 191
                    else if f5d_b0 is 244 then
                        set f5d_b1_ok to f5d_b1 >= 128 and f5d_b1 <= 143
                    end
                    if f5d_b1_ok is yes and f5d_b2 >= 128 and f5d_b2 <= 191 and f5d_b3 >= 128 and f5d_b3 <= 191 then
                        set f5d_size to 4
                        set f5d_valid to yes
                    end
                end
            end
            if f5d_valid is yes then
                set f5d_chunk to []
                set f5d_k to 0
                while f5d_k < f5d_size
                    set f5d_chunk to push(f5d_chunk, f5d_raw[f5d_i + f5d_k])
                    set f5d_k to f5d_k + 1
                end
                try
                    set f5d_out to push(f5d_out, bytes.text(f5d_chunk))
                catch f5d_text_error
                    set f5d_out to push(f5d_out, f5d_replacement)
                end
                set f5d_i to f5d_i + f5d_size
            else
                set f5d_out to push(f5d_out, f5d_replacement)
                set f5d_i to f5d_i + 1
            end
        end
        give back f5d_out
    end

    to codepoint_of_char(f5e_value)
        set f5e_text to to_text(f5e_value)
        set f5e_chars to utf8_char_list(f5e_text)
        if length(f5e_chars) is not 1 then
            give back 0
        end
        if f5e_chars[0] is not f5e_text then
            give back 0
        end
        set f5e_raw to bytes.from_text(f5e_text)
        set f5e_n to length(f5e_raw)
        if f5e_n <= 0 then
            give back 0
        end
        set f5e_b0 to f5e_raw[0]
        if f5e_n is 1 then
            if f5e_b0 > 127 then
                give back 0
            end
            give back f5e_b0
        end
        if f5e_b0 >= 194 and f5e_b0 <= 223 and f5e_n is 2 then
            give back f5e_b0 % 32 * 64 + f5e_raw[1] % 64
        end
        if f5e_b0 >= 224 and f5e_b0 <= 239 and f5e_n is 3 then
            give back f5e_b0 % 16 * 4096 + f5e_raw[1] % 64 * 64 + f5e_raw[2] % 64
        end
        if f5e_b0 >= 240 and f5e_b0 <= 244 and f5e_n is 4 then
            give back f5e_b0 % 8 * 262144 + f5e_raw[1] % 64 * 4096 + f5e_raw[2] % 64 * 64 + f5e_raw[3] % 64
        end
        give back 0
    end

    to is_combining_codepoint(f5f_cp)
        if not is_number(f5f_cp) then
            give back no
        end
        if f5f_cp >= 768 and f5f_cp <= 879 then
            give back yes
        end
        if f5f_cp >= 1155 and f5f_cp <= 1161 then
            give back yes
        end
        if f5f_cp >= 1425 and f5f_cp <= 1469 then
            give back yes
        end
        if f5f_cp >= 1471 and f5f_cp <= 1471 then
            give back yes
        end
        if f5f_cp >= 1473 and f5f_cp <= 1474 then
            give back yes
        end
        if f5f_cp >= 1476 and f5f_cp <= 1477 then
            give back yes
        end
        if f5f_cp >= 1479 and f5f_cp <= 1479 then
            give back yes
        end
        if f5f_cp >= 1552 and f5f_cp <= 1562 then
            give back yes
        end
        if f5f_cp >= 1611 and f5f_cp <= 1631 then
            give back yes
        end
        if f5f_cp >= 1648 and f5f_cp <= 1648 then
            give back yes
        end
        if f5f_cp >= 1750 and f5f_cp <= 1756 then
            give back yes
        end
        if f5f_cp >= 1759 and f5f_cp <= 1764 then
            give back yes
        end
        if f5f_cp >= 1767 and f5f_cp <= 1768 then
            give back yes
        end
        if f5f_cp >= 1770 and f5f_cp <= 1773 then
            give back yes
        end
        if f5f_cp >= 1809 and f5f_cp <= 1809 then
            give back yes
        end
        if f5f_cp >= 1840 and f5f_cp <= 1866 then
            give back yes
        end
        if f5f_cp >= 1958 and f5f_cp <= 1968 then
            give back yes
        end
        if f5f_cp >= 2027 and f5f_cp <= 2035 then
            give back yes
        end
        if f5f_cp >= 2045 and f5f_cp <= 2045 then
            give back yes
        end
        if f5f_cp >= 2070 and f5f_cp <= 2073 then
            give back yes
        end
        if f5f_cp >= 2075 and f5f_cp <= 2083 then
            give back yes
        end
        if f5f_cp >= 2085 and f5f_cp <= 2087 then
            give back yes
        end
        if f5f_cp >= 2089 and f5f_cp <= 2093 then
            give back yes
        end
        if f5f_cp >= 2137 and f5f_cp <= 2139 then
            give back yes
        end
        if f5f_cp >= 2200 and f5f_cp <= 2207 then
            give back yes
        end
        if f5f_cp >= 2250 and f5f_cp <= 2273 then
            give back yes
        end
        if f5f_cp >= 2275 and f5f_cp <= 2303 then
            give back yes
        end
        if f5f_cp >= 2304 and f5f_cp <= 2307 then
            give back yes
        end
        if f5f_cp >= 2364 and f5f_cp <= 2364 then
            give back yes
        end
        if f5f_cp >= 2366 and f5f_cp <= 2383 then
            give back yes
        end
        if f5f_cp >= 2385 and f5f_cp <= 2391 then
            give back yes
        end
        if f5f_cp >= 2402 and f5f_cp <= 2403 then
            give back yes
        end
        if f5f_cp >= 2433 and f5f_cp <= 2435 then
            give back yes
        end
        if f5f_cp >= 2492 and f5f_cp <= 2492 then
            give back yes
        end
        if f5f_cp >= 2494 and f5f_cp <= 2500 then
            give back yes
        end
        if f5f_cp >= 2503 and f5f_cp <= 2504 then
            give back yes
        end
        if f5f_cp >= 2507 and f5f_cp <= 2509 then
            give back yes
        end
        if f5f_cp >= 2519 and f5f_cp <= 2519 then
            give back yes
        end
        if f5f_cp >= 2530 and f5f_cp <= 2531 then
            give back yes
        end
        if f5f_cp >= 2561 and f5f_cp <= 2563 then
            give back yes
        end
        if f5f_cp >= 2620 and f5f_cp <= 2620 then
            give back yes
        end
        if f5f_cp >= 2622 and f5f_cp <= 2626 then
            give back yes
        end
        if f5f_cp >= 2631 and f5f_cp <= 2632 then
            give back yes
        end
        if f5f_cp >= 2635 and f5f_cp <= 2637 then
            give back yes
        end
        if f5f_cp >= 2641 and f5f_cp <= 2641 then
            give back yes
        end
        if f5f_cp >= 2672 and f5f_cp <= 2673 then
            give back yes
        end
        if f5f_cp >= 2677 and f5f_cp <= 2677 then
            give back yes
        end
        if f5f_cp >= 2689 and f5f_cp <= 2691 then
            give back yes
        end
        if f5f_cp >= 2748 and f5f_cp <= 2748 then
            give back yes
        end
        if f5f_cp >= 2750 and f5f_cp <= 2757 then
            give back yes
        end
        if f5f_cp >= 2759 and f5f_cp <= 2761 then
            give back yes
        end
        if f5f_cp >= 2763 and f5f_cp <= 2765 then
            give back yes
        end
        if f5f_cp >= 2786 and f5f_cp <= 2787 then
            give back yes
        end
        if f5f_cp >= 2810 and f5f_cp <= 2815 then
            give back yes
        end
        if f5f_cp >= 2817 and f5f_cp <= 2817 then
            give back yes
        end
        if f5f_cp >= 2819 and f5f_cp <= 2819 then
            give back yes
        end
        if f5f_cp >= 2821 and f5f_cp <= 2828 then
            give back yes
        end
        if f5f_cp >= 2831 and f5f_cp <= 2832 then
            give back yes
        end
        if f5f_cp >= 2835 and f5f_cp <= 2835 then
            give back yes
        end
        if f5f_cp >= 2837 and f5f_cp <= 2837 then
            give back yes
        end
        if f5f_cp >= 2856 and f5f_cp <= 2856 then
            give back yes
        end
        if f5f_cp >= 2858 and f5f_cp <= 2864 then
            give back yes
        end
        if f5f_cp >= 2866 and f5f_cp <= 2867 then
            give back yes
        end
        if f5f_cp >= 2869 and f5f_cp <= 2873 then
            give back yes
        end
        if f5f_cp >= 2876 and f5f_cp <= 2876 then
            give back yes
        end
        if f5f_cp >= 2878 and f5f_cp <= 2884 then
            give back yes
        end
        if f5f_cp >= 2887 and f5f_cp <= 2888 then
            give back yes
        end
        if f5f_cp >= 2891 and f5f_cp <= 2893 then
            give back yes
        end
        if f5f_cp >= 2901 and f5f_cp <= 2903 then
            give back yes
        end
        if f5f_cp >= 2908 and f5f_cp <= 2909 then
            give back yes
        end
        if f5f_cp >= 2911 and f5f_cp <= 2915 then
            give back yes
        end
        if f5f_cp >= 2918 and f5f_cp <= 2927 then
            give back yes
        end
        if f5f_cp >= 2946 and f5f_cp <= 2946 then
            give back yes
        end
        if f5f_cp >= 2948 and f5f_cp <= 2948 then
            give back yes
        end
        if f5f_cp >= 2951 and f5f_cp <= 2954 then
            give back yes
        end
        if f5f_cp >= 2958 and f5f_cp <= 2960 then
            give back yes
        end
        if f5f_cp >= 2962 and f5f_cp <= 2965 then
            give back yes
        end
        if f5f_cp >= 2969 and f5f_cp <= 2970 then
            give back yes
        end
        if f5f_cp >= 2972 and f5f_cp <= 2972 then
            give back yes
        end
        if f5f_cp >= 2974 and f5f_cp <= 2975 then
            give back yes
        end
        if f5f_cp >= 2979 and f5f_cp <= 2980 then
            give back yes
        end
        if f5f_cp >= 2984 and f5f_cp <= 2986 then
            give back yes
        end
        if f5f_cp >= 2990 and f5f_cp <= 3001 then
            give back yes
        end
        if f5f_cp >= 3006 and f5f_cp <= 3010 then
            give back yes
        end
        if f5f_cp >= 3014 and f5f_cp <= 3016 then
            give back yes
        end
        if f5f_cp >= 3018 and f5f_cp <= 3021 then
            give back yes
        end
        if f5f_cp >= 3024 and f5f_cp <= 3024 then
            give back yes
        end
        if f5f_cp >= 3031 and f5f_cp <= 3031 then
            give back yes
        end
        if f5f_cp >= 3072 and f5f_cp <= 3072 then
            give back yes
        end
        if f5f_cp >= 3073 and f5f_cp <= 3073 then
            give back yes
        end
        if f5f_cp >= 3076 and f5f_cp <= 3076 then
            give back yes
        end
        if f5f_cp >= 3134 and f5f_cp <= 3136 then
            give back yes
        end
        if f5f_cp >= 3137 and f5f_cp <= 3140 then
            give back yes
        end
        if f5f_cp >= 3142 and f5f_cp <= 3144 then
            give back yes
        end
        if f5f_cp >= 3146 and f5f_cp <= 3149 then
            give back yes
        end
        if f5f_cp >= 3157 and f5f_cp <= 3158 then
            give back yes
        end
        if f5f_cp >= 3170 and f5f_cp <= 3171 then
            give back yes
        end
        if f5f_cp >= 3201 and f5f_cp <= 3201 then
            give back yes
        end
        if f5f_cp >= 3202 and f5f_cp <= 3203 then
            give back yes
        end
        if f5f_cp >= 3260 and f5f_cp <= 3260 then
            give back yes
        end
        if f5f_cp >= 3262 and f5f_cp <= 3268 then
            give back yes
        end
        if f5f_cp >= 3270 and f5f_cp <= 3272 then
            give back yes
        end
        if f5f_cp >= 3274 and f5f_cp <= 3277 then
            give back yes
        end
        if f5f_cp >= 3285 and f5f_cp <= 3286 then
            give back yes
        end
        if f5f_cp >= 3298 and f5f_cp <= 3299 then
            give back yes
        end
        if f5f_cp >= 3328 and f5f_cp <= 3331 then
            give back yes
        end
        if f5f_cp >= 3387 and f5f_cp <= 3388 then
            give back yes
        end
        if f5f_cp >= 3390 and f5f_cp <= 3396 then
            give back yes
        end
        if f5f_cp >= 3398 and f5f_cp <= 3400 then
            give back yes
        end
        if f5f_cp >= 3402 and f5f_cp <= 3405 then
            give back yes
        end
        if f5f_cp >= 3415 and f5f_cp <= 3415 then
            give back yes
        end
        if f5f_cp >= 3426 and f5f_cp <= 3427 then
            give back yes
        end
        if f5f_cp >= 3458 and f5f_cp <= 3459 then
            give back yes
        end
        if f5f_cp >= 3530 and f5f_cp <= 3530 then
            give back yes
        end
        if f5f_cp >= 3535 and f5f_cp <= 3540 then
            give back yes
        end
        if f5f_cp >= 3542 and f5f_cp <= 3542 then
            give back yes
        end
        if f5f_cp >= 3544 and f5f_cp <= 3551 then
            give back yes
        end
        if f5f_cp >= 3570 and f5f_cp <= 3571 then
            give back yes
        end
        if f5f_cp >= 3633 and f5f_cp <= 3633 then
            give back yes
        end
        if f5f_cp >= 3636 and f5f_cp <= 3642 then
            give back yes
        end
        if f5f_cp >= 3655 and f5f_cp <= 3662 then
            give back yes
        end
        if f5f_cp >= 3761 and f5f_cp <= 3761 then
            give back yes
        end
        if f5f_cp >= 3764 and f5f_cp <= 3769 then
            give back yes
        end
        if f5f_cp >= 3771 and f5f_cp <= 3772 then
            give back yes
        end
        if f5f_cp >= 3784 and f5f_cp <= 3789 then
            give back yes
        end
        if f5f_cp >= 3864 and f5f_cp <= 3865 then
            give back yes
        end
        if f5f_cp >= 3893 and f5f_cp <= 3893 then
            give back yes
        end
        if f5f_cp >= 3895 and f5f_cp <= 3895 then
            give back yes
        end
        if f5f_cp >= 3897 and f5f_cp <= 3897 then
            give back yes
        end
        if f5f_cp >= 3953 and f5f_cp <= 3972 then
            give back yes
        end
        if f5f_cp >= 3974 and f5f_cp <= 3975 then
            give back yes
        end
        if f5f_cp >= 3981 and f5f_cp <= 3991 then
            give back yes
        end
        if f5f_cp >= 3993 and f5f_cp <= 4028 then
            give back yes
        end
        if f5f_cp >= 4038 and f5f_cp <= 4038 then
            give back yes
        end
        if f5f_cp >= 4141 and f5f_cp <= 4144 then
            give back yes
        end
        if f5f_cp >= 4146 and f5f_cp <= 4151 then
            give back yes
        end
        if f5f_cp >= 4153 and f5f_cp <= 4154 then
            give back yes
        end
        if f5f_cp >= 4157 and f5f_cp <= 4158 then
            give back yes
        end
        if f5f_cp >= 4184 and f5f_cp <= 4185 then
            give back yes
        end
        if f5f_cp >= 4190 and f5f_cp <= 4192 then
            give back yes
        end
        if f5f_cp >= 4209 and f5f_cp <= 4212 then
            give back yes
        end
        if f5f_cp >= 4226 and f5f_cp <= 4226 then
            give back yes
        end
        if f5f_cp >= 4229 and f5f_cp <= 4230 then
            give back yes
        end
        if f5f_cp >= 4237 and f5f_cp <= 4237 then
            give back yes
        end
        if f5f_cp >= 4253 and f5f_cp <= 4253 then
            give back yes
        end
        if f5f_cp >= 4957 and f5f_cp <= 4959 then
            give back yes
        end
        if f5f_cp >= 5906 and f5f_cp <= 5908 then
            give back yes
        end
        if f5f_cp >= 5938 and f5f_cp <= 5940 then
            give back yes
        end
        if f5f_cp >= 5970 and f5f_cp <= 5971 then
            give back yes
        end
        if f5f_cp >= 6002 and f5f_cp <= 6003 then
            give back yes
        end
        if f5f_cp >= 6068 and f5f_cp <= 6099 then
            give back yes
        end
        if f5f_cp >= 6109 and f5f_cp <= 6109 then
            give back yes
        end
        if f5f_cp >= 6155 and f5f_cp <= 6157 then
            give back yes
        end
        if f5f_cp >= 6277 and f5f_cp <= 6278 then
            give back yes
        end
        if f5f_cp >= 6313 and f5f_cp <= 6313 then
            give back yes
        end
        if f5f_cp >= 6432 and f5f_cp <= 6434 then
            give back yes
        end
        if f5f_cp >= 6439 and f5f_cp <= 6440 then
            give back yes
        end
        if f5f_cp >= 6450 and f5f_cp <= 6450 then
            give back yes
        end
        if f5f_cp >= 6457 and f5f_cp <= 6459 then
            give back yes
        end
        if f5f_cp >= 6679 and f5f_cp <= 6680 then
            give back yes
        end
        if f5f_cp >= 6683 and f5f_cp <= 6683 then
            give back yes
        end
        if f5f_cp >= 6742 and f5f_cp <= 6742 then
            give back yes
        end
        if f5f_cp >= 6744 and f5f_cp <= 6750 then
            give back yes
        end
        if f5f_cp >= 6752 and f5f_cp <= 6752 then
            give back yes
        end
        if f5f_cp >= 6754 and f5f_cp <= 6754 then
            give back yes
        end
        if f5f_cp >= 6757 and f5f_cp <= 6764 then
            give back yes
        end
        if f5f_cp >= 6771 and f5f_cp <= 6780 then
            give back yes
        end
        if f5f_cp >= 6783 and f5f_cp <= 6783 then
            give back yes
        end
        if f5f_cp >= 6912 and f5f_cp <= 6915 then
            give back yes
        end
        if f5f_cp >= 6964 and f5f_cp <= 6964 then
            give back yes
        end
        if f5f_cp >= 6966 and f5f_cp <= 6970 then
            give back yes
        end
        if f5f_cp >= 6972 and f5f_cp <= 6972 then
            give back yes
        end
        if f5f_cp >= 6978 and f5f_cp <= 6978 then
            give back yes
        end
        if f5f_cp >= 7019 and f5f_cp <= 7027 then
            give back yes
        end
        if f5f_cp >= 7040 and f5f_cp <= 7041 then
            give back yes
        end
        if f5f_cp >= 7074 and f5f_cp <= 7077 then
            give back yes
        end
        if f5f_cp >= 7080 and f5f_cp <= 7081 then
            give back yes
        end
        if f5f_cp >= 7083 and f5f_cp <= 7085 then
            give back yes
        end
        if f5f_cp >= 7142 and f5f_cp <= 7142 then
            give back yes
        end
        if f5f_cp >= 7144 and f5f_cp <= 7145 then
            give back yes
        end
        if f5f_cp >= 7149 and f5f_cp <= 7149 then
            give back yes
        end
        if f5f_cp >= 7151 and f5f_cp <= 7153 then
            give back yes
        end
        if f5f_cp >= 7212 and f5f_cp <= 7219 then
            give back yes
        end
        if f5f_cp >= 7222 and f5f_cp <= 7223 then
            give back yes
        end
        if f5f_cp >= 7376 and f5f_cp <= 7378 then
            give back yes
        end
        if f5f_cp >= 7380 and f5f_cp <= 7392 then
            give back yes
        end
        if f5f_cp >= 7394 and f5f_cp <= 7400 then
            give back yes
        end
        if f5f_cp >= 7405 and f5f_cp <= 7405 then
            give back yes
        end
        if f5f_cp >= 7412 and f5f_cp <= 7412 then
            give back yes
        end
        if f5f_cp >= 7416 and f5f_cp <= 7417 then
            give back yes
        end
        if f5f_cp >= 7616 and f5f_cp <= 7679 then
            give back yes
        end
        if f5f_cp >= 8203 and f5f_cp <= 8207 then
            give back yes
        end
        if f5f_cp >= 8234 and f5f_cp <= 8238 then
            give back yes
        end
        if f5f_cp >= 8288 and f5f_cp <= 8292 then
            give back yes
        end
        if f5f_cp >= 8294 and f5f_cp <= 8303 then
            give back yes
        end
        if f5f_cp >= 8400 and f5f_cp <= 8432 then
            give back yes
        end
        if f5f_cp >= 11503 and f5f_cp <= 11505 then
            give back yes
        end
        if f5f_cp >= 11647 and f5f_cp <= 11647 then
            give back yes
        end
        if f5f_cp >= 11744 and f5f_cp <= 11775 then
            give back yes
        end
        if f5f_cp >= 12330 and f5f_cp <= 12333 then
            give back yes
        end
        if f5f_cp >= 12334 and f5f_cp <= 12335 then
            give back yes
        end
        if f5f_cp >= 12441 and f5f_cp <= 12442 then
            give back yes
        end
        if f5f_cp >= 42607 and f5f_cp <= 42610 then
            give back yes
        end
        if f5f_cp >= 42612 and f5f_cp <= 42621 then
            give back yes
        end
        if f5f_cp >= 42654 and f5f_cp <= 42655 then
            give back yes
        end
        if f5f_cp >= 42736 and f5f_cp <= 42737 then
            give back yes
        end
        if f5f_cp >= 43010 and f5f_cp <= 43010 then
            give back yes
        end
        if f5f_cp >= 43014 and f5f_cp <= 43014 then
            give back yes
        end
        if f5f_cp >= 43019 and f5f_cp <= 43019 then
            give back yes
        end
        if f5f_cp >= 43045 and f5f_cp <= 43046 then
            give back yes
        end
        if f5f_cp >= 43052 and f5f_cp <= 43052 then
            give back yes
        end
        if f5f_cp >= 43204 and f5f_cp <= 43205 then
            give back yes
        end
        if f5f_cp >= 43232 and f5f_cp <= 43249 then
            give back yes
        end
        if f5f_cp >= 43263 and f5f_cp <= 43263 then
            give back yes
        end
        if f5f_cp >= 43302 and f5f_cp <= 43309 then
            give back yes
        end
        if f5f_cp >= 43335 and f5f_cp <= 43345 then
            give back yes
        end
        if f5f_cp >= 43392 and f5f_cp <= 43394 then
            give back yes
        end
        if f5f_cp >= 43443 and f5f_cp <= 43443 then
            give back yes
        end
        if f5f_cp >= 43446 and f5f_cp <= 43449 then
            give back yes
        end
        if f5f_cp >= 43452 and f5f_cp <= 43453 then
            give back yes
        end
        if f5f_cp >= 43493 and f5f_cp <= 43493 then
            give back yes
        end
        if f5f_cp >= 43561 and f5f_cp <= 43566 then
            give back yes
        end
        if f5f_cp >= 43569 and f5f_cp <= 43570 then
            give back yes
        end
        if f5f_cp >= 43573 and f5f_cp <= 43574 then
            give back yes
        end
        if f5f_cp >= 43587 and f5f_cp <= 43587 then
            give back yes
        end
        if f5f_cp >= 43596 and f5f_cp <= 43596 then
            give back yes
        end
        if f5f_cp >= 43600 and f5f_cp <= 43600 then
            give back yes
        end
        if f5f_cp >= 43696 and f5f_cp <= 43696 then
            give back yes
        end
        if f5f_cp >= 43698 and f5f_cp <= 43700 then
            give back yes
        end
        if f5f_cp >= 43703 and f5f_cp <= 43704 then
            give back yes
        end
        if f5f_cp >= 43710 and f5f_cp <= 43711 then
            give back yes
        end
        if f5f_cp >= 43713 and f5f_cp <= 43713 then
            give back yes
        end
        if f5f_cp >= 43756 and f5f_cp <= 43757 then
            give back yes
        end
        if f5f_cp >= 43766 and f5f_cp <= 43766 then
            give back yes
        end
        if f5f_cp >= 44005 and f5f_cp <= 44005 then
            give back yes
        end
        if f5f_cp >= 44008 and f5f_cp <= 44008 then
            give back yes
        end
        if f5f_cp >= 44013 and f5f_cp <= 44013 then
            give back yes
        end
        if f5f_cp >= 64286 and f5f_cp <= 64286 then
            give back yes
        end
        if f5f_cp >= 65024 and f5f_cp <= 65039 then
            give back yes
        end
        if f5f_cp >= 65056 and f5f_cp <= 65071 then
            give back yes
        end
        if f5f_cp >= 65438 and f5f_cp <= 65439 then
            give back yes
        end
        if f5f_cp >= 66045 and f5f_cp <= 66045 then
            give back yes
        end
        if f5f_cp >= 66272 and f5f_cp <= 66272 then
            give back yes
        end
        if f5f_cp >= 66422 and f5f_cp <= 66426 then
            give back yes
        end
        if f5f_cp >= 68097 and f5f_cp <= 68099 then
            give back yes
        end
        if f5f_cp >= 68101 and f5f_cp <= 68102 then
            give back yes
        end
        if f5f_cp >= 68108 and f5f_cp <= 68111 then
            give back yes
        end
        if f5f_cp >= 68152 and f5f_cp <= 68154 then
            give back yes
        end
        if f5f_cp >= 68159 and f5f_cp <= 68159 then
            give back yes
        end
        if f5f_cp >= 68325 and f5f_cp <= 68326 then
            give back yes
        end
        if f5f_cp >= 68900 and f5f_cp <= 68903 then
            give back yes
        end
        if f5f_cp >= 69291 and f5f_cp <= 69292 then
            give back yes
        end
        if f5f_cp >= 69373 and f5f_cp <= 69375 then
            give back yes
        end
        if f5f_cp >= 69446 and f5f_cp <= 69456 then
            give back yes
        end
        if f5f_cp >= 69506 and f5f_cp <= 69509 then
            give back yes
        end
        if f5f_cp >= 69633 and f5f_cp <= 69633 then
            give back yes
        end
        if f5f_cp >= 69688 and f5f_cp <= 69702 then
            give back yes
        end
        if f5f_cp >= 69744 and f5f_cp <= 69744 then
            give back yes
        end
        if f5f_cp >= 69747 and f5f_cp <= 69748 then
            give back yes
        end
        if f5f_cp >= 69759 and f5f_cp <= 69759 then
            give back yes
        end
        if f5f_cp >= 69817 and f5f_cp <= 69818 then
            give back yes
        end
        if f5f_cp >= 69888 and f5f_cp <= 69890 then
            give back yes
        end
        if f5f_cp >= 69927 and f5f_cp <= 69931 then
            give back yes
        end
        if f5f_cp >= 69933 and f5f_cp <= 69940 then
            give back yes
        end
        if f5f_cp >= 70003 and f5f_cp <= 70003 then
            give back yes
        end
        if f5f_cp >= 70016 and f5f_cp <= 70017 then
            give back yes
        end
        if f5f_cp >= 70070 and f5f_cp <= 70078 then
            give back yes
        end
        if f5f_cp >= 70089 and f5f_cp <= 70092 then
            give back yes
        end
        if f5f_cp >= 70191 and f5f_cp <= 70193 then
            give back yes
        end
        if f5f_cp >= 70196 and f5f_cp <= 70196 then
            give back yes
        end
        if f5f_cp >= 70198 and f5f_cp <= 70199 then
            give back yes
        end
        if f5f_cp >= 70206 and f5f_cp <= 70206 then
            give back yes
        end
        if f5f_cp >= 70209 and f5f_cp <= 70209 then
            give back yes
        end
        if f5f_cp >= 70367 and f5f_cp <= 70367 then
            give back yes
        end
        if f5f_cp >= 70371 and f5f_cp <= 70378 then
            give back yes
        end
        if f5f_cp >= 70400 and f5f_cp <= 70401 then
            give back yes
        end
        if f5f_cp >= 70459 and f5f_cp <= 70460 then
            give back yes
        end
        if f5f_cp >= 70462 and f5f_cp <= 70464 then
            give back yes
        end
        if f5f_cp >= 70487 and f5f_cp <= 70487 then
            give back yes
        end
        if f5f_cp >= 70502 and f5f_cp <= 70508 then
            give back yes
        end
        if f5f_cp >= 70512 and f5f_cp <= 70516 then
            give back yes
        end
        if f5f_cp >= 70712 and f5f_cp <= 70719 then
            give back yes
        end
        if f5f_cp >= 70722 and f5f_cp <= 70724 then
            give back yes
        end
        if f5f_cp >= 70726 and f5f_cp <= 70726 then
            give back yes
        end
        if f5f_cp >= 70750 and f5f_cp <= 70750 then
            give back yes
        end
        if f5f_cp >= 70832 and f5f_cp <= 70832 then
            give back yes
        end
        if f5f_cp >= 70835 and f5f_cp <= 70840 then
            give back yes
        end
        if f5f_cp >= 70842 and f5f_cp <= 70842 then
            give back yes
        end
        if f5f_cp >= 70845 and f5f_cp <= 70845 then
            give back yes
        end
        if f5f_cp >= 70847 and f5f_cp <= 70848 then
            give back yes
        end
        if f5f_cp >= 70850 and f5f_cp <= 70851 then
            give back yes
        end
        if f5f_cp >= 71087 and f5f_cp <= 71087 then
            give back yes
        end
        if f5f_cp >= 71090 and f5f_cp <= 71093 then
            give back yes
        end
        if f5f_cp >= 71100 and f5f_cp <= 71101 then
            give back yes
        end
        if f5f_cp >= 71103 and f5f_cp <= 71104 then
            give back yes
        end
        if f5f_cp >= 71132 and f5f_cp <= 71133 then
            give back yes
        end
        if f5f_cp >= 71219 and f5f_cp <= 71226 then
            give back yes
        end
        if f5f_cp >= 71229 and f5f_cp <= 71229 then
            give back yes
        end
        if f5f_cp >= 71231 and f5f_cp <= 71232 then
            give back yes
        end
        if f5f_cp >= 71339 and f5f_cp <= 71339 then
            give back yes
        end
        if f5f_cp >= 71341 and f5f_cp <= 71341 then
            give back yes
        end
        if f5f_cp >= 71344 and f5f_cp <= 71349 then
            give back yes
        end
        if f5f_cp >= 71351 and f5f_cp <= 71351 then
            give back yes
        end
        if f5f_cp >= 71453 and f5f_cp <= 71453 then
            give back yes
        end
        if f5f_cp >= 71455 and f5f_cp <= 71455 then
            give back yes
        end
        if f5f_cp >= 71458 and f5f_cp <= 71461 then
            give back yes
        end
        if f5f_cp >= 71463 and f5f_cp <= 71467 then
            give back yes
        end
        if f5f_cp >= 71724 and f5f_cp <= 71724 then
            give back yes
        end
        if f5f_cp >= 71727 and f5f_cp <= 71735 then
            give back yes
        end
        if f5f_cp >= 71737 and f5f_cp <= 71738 then
            give back yes
        end
        if f5f_cp >= 71984 and f5f_cp <= 71984 then
            give back yes
        end
        if f5f_cp >= 71995 and f5f_cp <= 71998 then
            give back yes
        end
        if f5f_cp >= 72000 and f5f_cp <= 72000 then
            give back yes
        end
        if f5f_cp >= 72002 and f5f_cp <= 72003 then
            give back yes
        end
        if f5f_cp >= 72145 and f5f_cp <= 72145 then
            give back yes
        end
        if f5f_cp >= 72148 and f5f_cp <= 72151 then
            give back yes
        end
        if f5f_cp >= 72154 and f5f_cp <= 72155 then
            give back yes
        end
        if f5f_cp >= 72160 and f5f_cp <= 72160 then
            give back yes
        end
        if f5f_cp >= 72164 and f5f_cp <= 72164 then
            give back yes
        end
        if f5f_cp >= 72193 and f5f_cp <= 72198 then
            give back yes
        end
        if f5f_cp >= 72202 and f5f_cp <= 72202 then
            give back yes
        end
        if f5f_cp >= 72243 and f5f_cp <= 72249 then
            give back yes
        end
        if f5f_cp >= 72251 and f5f_cp <= 72254 then
            give back yes
        end
        if f5f_cp >= 72263 and f5f_cp <= 72263 then
            give back yes
        end
        if f5f_cp >= 72273 and f5f_cp <= 72278 then
            give back yes
        end
        if f5f_cp >= 72281 and f5f_cp <= 72283 then
            give back yes
        end
        if f5f_cp >= 72330 and f5f_cp <= 72342 then
            give back yes
        end
        if f5f_cp >= 72344 and f5f_cp <= 72345 then
            give back yes
        end
        if f5f_cp >= 72752 and f5f_cp <= 72758 then
            give back yes
        end
        if f5f_cp >= 72760 and f5f_cp <= 72765 then
            give back yes
        end
        if f5f_cp >= 72767 and f5f_cp <= 72767 then
            give back yes
        end
        if f5f_cp >= 72850 and f5f_cp <= 72871 then
            give back yes
        end
        if f5f_cp >= 72874 and f5f_cp <= 72880 then
            give back yes
        end
        if f5f_cp >= 72882 and f5f_cp <= 72883 then
            give back yes
        end
        if f5f_cp >= 72885 and f5f_cp <= 72886 then
            give back yes
        end
        if f5f_cp >= 73009 and f5f_cp <= 73014 then
            give back yes
        end
        if f5f_cp >= 73018 and f5f_cp <= 73018 then
            give back yes
        end
        if f5f_cp >= 73020 and f5f_cp <= 73021 then
            give back yes
        end
        if f5f_cp >= 73023 and f5f_cp <= 73029 then
            give back yes
        end
        if f5f_cp >= 73031 and f5f_cp <= 73031 then
            give back yes
        end
        if f5f_cp >= 73098 and f5f_cp <= 73102 then
            give back yes
        end
        if f5f_cp >= 73104 and f5f_cp <= 73105 then
            give back yes
        end
        if f5f_cp >= 73107 and f5f_cp <= 73110 then
            give back yes
        end
        if f5f_cp >= 73111 and f5f_cp <= 73111 then
            give back yes
        end
        if f5f_cp >= 73459 and f5f_cp <= 73462 then
            give back yes
        end
        if f5f_cp >= 73472 and f5f_cp <= 73473 then
            give back yes
        end
        if f5f_cp >= 73526 and f5f_cp <= 73530 then
            give back yes
        end
        if f5f_cp >= 73536 and f5f_cp <= 73536 then
            give back yes
        end
        if f5f_cp >= 73538 and f5f_cp <= 73538 then
            give back yes
        end
        if f5f_cp >= 73562 and f5f_cp <= 73562 then
            give back yes
        end
        if f5f_cp >= 73648 and f5f_cp <= 73648 then
            give back yes
        end
        if f5f_cp >= 78912 and f5f_cp <= 78912 then
            give back yes
        end
        if f5f_cp >= 78919 and f5f_cp <= 78933 then
            give back yes
        end
        if f5f_cp >= 90398 and f5f_cp <= 90415 then
            give back yes
        end
        if f5f_cp >= 92160 and f5f_cp <= 92160 then
            give back yes
        end
        if f5f_cp >= 119143 and f5f_cp <= 119145 then
            give back yes
        end
        if f5f_cp >= 119163 and f5f_cp <= 119170 then
            give back yes
        end
        if f5f_cp >= 119173 and f5f_cp <= 119179 then
            give back yes
        end
        if f5f_cp >= 119210 and f5f_cp <= 119213 then
            give back yes
        end
        if f5f_cp >= 119362 and f5f_cp <= 119364 then
            give back yes
        end
        if f5f_cp >= 917760 and f5f_cp <= 917999 then
            give back yes
        end
        give back no
    end

    to is_wide_codepoint(f5g_cp)
        if not is_number(f5g_cp) then
            give back no
        end
        if f5g_cp >= 4352 and f5g_cp <= 4447 then
            give back yes
        end
        if f5g_cp >= 9001 and f5g_cp <= 9002 then
            give back yes
        end
        if f5g_cp >= 11904 and f5g_cp <= 12350 then
            give back yes
        end
        if f5g_cp >= 12353 and f5g_cp <= 13311 then
            give back yes
        end
        if f5g_cp >= 13312 and f5g_cp <= 19903 then
            give back yes
        end
        if f5g_cp >= 19968 and f5g_cp <= 40959 then
            give back yes
        end
        if f5g_cp >= 40960 and f5g_cp <= 42191 then
            give back yes
        end
        if f5g_cp >= 43360 and f5g_cp <= 43391 then
            give back yes
        end
        if f5g_cp >= 44032 and f5g_cp <= 55215 then
            give back yes
        end
        if f5g_cp >= 63744 and f5g_cp <= 64255 then
            give back yes
        end
        if f5g_cp >= 65040 and f5g_cp <= 65049 then
            give back yes
        end
        if f5g_cp >= 65072 and f5g_cp <= 65103 then
            give back yes
        end
        if f5g_cp >= 65280 and f5g_cp <= 65376 then
            give back yes
        end
        if f5g_cp >= 65504 and f5g_cp <= 65510 then
            give back yes
        end
        if f5g_cp >= 126976 and f5g_cp <= 127231 then
            give back yes
        end
        if f5g_cp >= 127232 and f5g_cp <= 127487 then
            give back yes
        end
        if f5g_cp >= 127744 and f5g_cp <= 128511 then
            give back yes
        end
        if f5g_cp >= 128512 and f5g_cp <= 128767 then
            give back yes
        end
        if f5g_cp >= 128768 and f5g_cp <= 129023 then
            give back yes
        end
        if f5g_cp >= 129024 and f5g_cp <= 129279 then
            give back yes
        end
        if f5g_cp >= 129280 and f5g_cp <= 129535 then
            give back yes
        end
        if f5g_cp >= 129536 and f5g_cp <= 129791 then
            give back yes
        end
        if f5g_cp >= 131072 and f5g_cp <= 262141 then
            give back yes
        end
        give back no
    end

    to char_display_width(f5h_value)
        set f5h_cp to codepoint_of_char(f5h_value)
        if f5h_cp is 0 then
            give back 0
        end
        if f5h_cp < 32 or (f5h_cp >= 127 and f5h_cp < 160) then
            give back 0
        end
        if is_combining_codepoint(f5h_cp) is yes then
            give back 0
        end
        if is_wide_codepoint(f5h_cp) is yes then
            give back 2
        end
        give back 1
    end

    to list_replace(f8_items, f8_index, f8_value)
        set f8_out to []
        if not is_list(f8_items) then
            give back f8_out
        end
        set f8_i to 0
        for each f8_item in f8_items
            if f8_i is f8_index then
                set f8_out to push(f8_out, f8_value)
            else
                set f8_out to push(f8_out, f8_item)
            end
            set f8_i to f8_i + 1
        end
        give back f8_out
    end

    to display_chunks(f5i_value)
        set f5i_out to []
        for each f5i_char in utf8_char_list(f5i_value)
            set f5i_width to char_display_width(f5i_char)
            if f5i_width is 0 then
                if length(f5i_out) > 0 then
                    set f5i_last to f5i_out[length(f5i_out) - 1]
                    set f5i_out to list_replace(f5i_out, length(f5i_out) - 1, {text: f5i_last.text + f5i_char, width: f5i_last.width})
                else
                    set f5i_out to push(f5i_out, {text: f5i_char, width: 0})
                end
            else
                set f5i_merged to no
                if length(f5i_out) > 0 then
                    if f5i_out[length(f5i_out) - 1].width is 0 then
                        set f5i_last to f5i_out[length(f5i_out) - 1]
                        set f5i_out to list_replace(f5i_out, length(f5i_out) - 1, {text: f5i_last.text + f5i_char, width: f5i_width})
                        set f5i_merged to yes
                    end
                end
                if f5i_merged is no then
                    set f5i_out to push(f5i_out, {text: f5i_char, width: f5i_width})
                end
            end
        end
        give back f5i_out
    end

    to text_display_width(f5j_value)
        set f5j_total to 0
        for each f5j_chunk in display_chunks(f5j_value)
            set f5j_total to f5j_total + f5j_chunk.width
        end
        give back f5j_total
    end

    to split_ws(f6_value)
        set f6_normalized to text.replace(to_text(f6_value), "\t", " ")
        set f6_normalized to text.replace(f6_normalized, "\r", " ")
        set f6_normalized to text.replace(f6_normalized, "\n", " ")
        if length(f6_normalized) > MAX_LINE_CHARS then
            set f6_normalized to text.slice(f6_normalized, 0, MAX_LINE_CHARS)
        end
        set f6_parts to text.split(f6_normalized, " ")
        set f6_out to []
        for each f6_part in f6_parts
            if f6_part is not "" then
                set f6_out to push(f6_out, f6_part)
            end
        end
        give back f6_out
    end

    to join_range(f7_words, f7_start, f7_stop)
        set f7_out to []
        if not is_list(f7_words) then
            give back ""
        end
        if not is_finite_number(f7_start) or not is_finite_number(f7_stop) then
            give back ""
        end
        set f7_start to floor(f7_start)
        set f7_stop to floor(f7_stop)
        set f7_i to 0
        while f7_i < length(f7_words) and f7_i < f7_stop
            if f7_i >= f7_start then
                set f7_out to push(f7_out, f7_words[f7_i])
            end
            set f7_i to f7_i + 1
        end
        give back text.join(f7_out, " ")
    end

    to list_without_last(f9_items)
        set f9_out to []
        if not is_list(f9_items) then
            give back f9_out
        end
        set f9_i to 0
        for each f9_item in f9_items
            if f9_i < length(f9_items) - 1 then
                set f9_out to push(f9_out, f9_item)
            end
            set f9_i to f9_i + 1
        end
        give back f9_out
    end

    to center_text(f10_value, f10_width)
        if is_finite_number(f10_width) is no then
            give back ""
        end
        set f10_width to floor(f10_width)
        if f10_width <= 0 then
            give back ""
        end
        set f10_chunks to display_chunks(to_text(f10_value))
        set f10_kept to []
        set f10_used to 0
        set f10_i to 0
        while f10_i < length(f10_chunks)
            set f10_chunk to f10_chunks[f10_i]
            if f10_used + f10_chunk.width > f10_width then
                set f10_i to length(f10_chunks)
            else
                set f10_kept to push(f10_kept, f10_chunk.text)
                set f10_used to f10_used + f10_chunk.width
                set f10_i to f10_i + 1
            end
        end
        set f10_padding to f10_width - f10_used
        set f10_left to floor(f10_padding / 2)
        set f10_right to f10_padding - f10_left
        give back spaces(f10_left) + text.join(f10_kept, "") + spaces(f10_right)
    end

    // ---- document model --------------------------------------------------
    to new_document(f11_title)
        set f11_clean_title to sanitize_label(f11_title)
        if f11_clean_title is "" then
            set f11_clean_title to "Untitled"
        end
        give back {title: f11_clean_title, nodes: [], edges: [], next_node: 1, next_edge: 1}
    end

    to vc_text_field(value)
        if is_text(value) then
            if length(value) > MAX_LABEL_CHARS then
                give back text.slice(value, 0, MAX_LABEL_CHARS)
            end
            give back value
        end
        give back ""
    end

    to vc_node_record(item)
        if not is_record(item) then
            give back nothing
        end
        set nn_id to sanitize_id(vc_text_field(item.id))
        set nn_label to sanitize_label(vc_text_field(item.label))
        set nn_x to 0
        set nn_y to 0
        set nn_width to MIN_NODE_WIDTH
        set nn_height to NODE_HEIGHT
        if is_finite_number(item.x) is yes then
            set nn_x to clamp_coord(item.x, 0)
        end
        if is_finite_number(item.y) is yes then
            set nn_y to clamp_coord(item.y, 0)
        end
        if is_finite_number(item.width) is yes then
            set nn_width to clamp_dimension(item.width, MIN_NODE_WIDTH)
        end
        if is_finite_number(item.height) is yes then
            set nn_height to clamp_dimension(item.height, NODE_HEIGHT)
        end
        give back {id: nn_id, label: nn_label, x: nn_x, y: nn_y, width: nn_width, height: nn_height}
    end

    to vc_edge_record(item)
        if not is_record(item) then
            give back nothing
        end
        give back {
            id: sanitize_id(vc_text_field(item.id)),
            source: sanitize_id(vc_text_field(item.source)),
            target: sanitize_id(vc_text_field(item.target)),
            label: sanitize_label(vc_text_field(item.label))
        }
    end

    to vc_as_document(value)
        if not is_record(value) then
            give back new_document("Untitled")
        end
        if not is_list(value.nodes) or not is_list(value.edges) then
            give back new_document("Untitled")
        end
        set va_title to sanitize_label(vc_text_field(value.title))
        if va_title is "" then
            set va_title to "Untitled"
        end
        set va_nodes to []
        for each va_node in value.nodes
            set va_clean_node to vc_node_record(va_node)
            if va_clean_node is not nothing then
                if is_valid_id_text(va_clean_node.id) is yes and length(va_nodes) < MAX_NODES then
                    set va_nodes to push(va_nodes, va_clean_node)
                end
            end
        end
        set va_edges to []
        set va_seen_edges to collections.defaultdict(0)
        set va_edge_seq to 1
        for each va_edge in value.edges
            set va_clean_edge to vc_edge_record(va_edge)
            if va_clean_edge is not nothing then
                if is_valid_id_text(va_clean_edge.id) is yes and is_valid_id_text(va_clean_edge.source) is yes and is_valid_id_text(va_clean_edge.target) is yes then
                    set va_edge_slot to collections.get(va_seen_edges, va_clean_edge.id)
                    if va_edge_slot.value is 0 then
                        if length(va_edges) < MAX_EDGES then
                            set va_edges to push(va_edges, va_clean_edge)
                        end
                        set va_seen_edges to collections.put(va_edge_slot.dict, va_clean_edge.id, 1)
                    else
                        // Preserve duplicate edge records (diff treats edges as a
                        // multiset) but give later copies a collision-free ID.
                        set va_new_edge to nothing
                        while va_new_edge is nothing and va_edge_seq <= MAX_EDGES * 2
                            set va_candidate to "e" + to_text(va_edge_seq)
                            set va_edge_seq to va_edge_seq + 1
                            if is_valid_id_text(va_candidate) is yes and collections.get(va_seen_edges, va_candidate).value is 0 then
                                set va_new_edge to {id: va_candidate, source: va_clean_edge.source, target: va_clean_edge.target, label: va_clean_edge.label}
                            end
                        end
                        if va_new_edge is not nothing then
                            if length(va_edges) < MAX_EDGES then
                                set va_seen_new_slot to collections.get(va_seen_edges, va_new_edge.id)
                                set va_seen_edges to collections.put(va_seen_new_slot.dict, va_new_edge.id, 1)
                                set va_edges to push(va_edges, va_new_edge)
                            end
                        end
                        set va_seen_edges to collections.put(va_edge_slot.dict, va_clean_edge.id, va_edge_slot.value + 1)
                    end
                end
            end
        end
        give back {title: va_title, nodes: va_nodes, edges: va_edges, next_node: to_int_or(value.next_node, 1), next_edge: to_int_or(value.next_edge, 1)}
    end

    to node_width_for(f12_label)
        set f12_width to text_display_width(sanitize_label(f12_label)) + 4
        if f12_width < MIN_NODE_WIDTH then
            set f12_width to MIN_NODE_WIDTH
        end
        if f12_width > MAX_NODE_DIMENSION then
            set f12_width to MAX_NODE_DIMENSION
        end
        give back f12_width
    end

    to node_index(f13_doc, f13_id)
        if not is_record(f13_doc) then
            give back -1
        end
        if not is_list(f13_doc.nodes) then
            give back -1
        end
        set f13_i to 0
        for each f13_node in f13_doc.nodes
            if is_record(f13_node) and is_text(f13_node.id) and f13_node.id is f13_id then
                give back f13_i
            end
            set f13_i to f13_i + 1
        end
        give back -1
    end

    to edge_index(f14_doc, f14_id)
        if not is_record(f14_doc) then
            give back -1
        end
        if not is_list(f14_doc.edges) then
            give back -1
        end
        set f14_i to 0
        for each f14_edge in f14_doc.edges
            if is_record(f14_edge) and is_text(f14_edge.id) and f14_edge.id is f14_id then
                give back f14_i
            end
            set f14_i to f14_i + 1
        end
        give back -1
    end

    to find_node(f15_doc, f15_id)
        set f15_index to node_index(f15_doc, f15_id)
        if f15_index < 0 then
            give back nothing
        end
        give back f15_doc.nodes[f15_index]
    end

    to find_edge(f16_doc, f16_id)
        set f16_index to edge_index(f16_doc, f16_id)
        if f16_index < 0 then
            give back nothing
        end
        give back f16_doc.edges[f16_index]
    end

    to node_map(f16a_doc)
        set f16a_doc to vc_as_document(f16a_doc)
        set f16a_map to collections.defaultdict(nothing)
        for each f16a_node in f16a_doc.nodes
            if is_record(f16a_node) and is_text(f16a_node.id) then
                set f16a_slot to collections.get(f16a_map, f16a_node.id)
                set f16a_map to collections.put(f16a_slot.dict, f16a_node.id, f16a_node)
            end
        end
        give back f16a_map
    end

    to node_from_map(f16b_map, f16b_id)
        if not is_record(f16b_map) then
            give back nothing
        end
        set f16b_slot to collections.get(f16b_map, f16b_id)
        give back f16b_slot.value
    end

    to node_at(f17_doc, f17_x, f17_y)
        if not is_record(f17_doc) then
            give back nothing
        end
        if not is_list(f17_doc.nodes) then
            give back nothing
        end
        if is_finite_number(f17_x) is no or is_finite_number(f17_y) is no then
            give back nothing
        end
        if f17_x < -MAX_COORD or f17_x > MAX_COORD or f17_y < -MAX_COORD or f17_y > MAX_COORD then
            give back nothing
        end
        set f17_doc to vc_as_document(f17_doc)
        set f17_i to length(f17_doc.nodes) - 1
        while f17_i >= 0
            set f17_node to f17_doc.nodes[f17_i]
            if f17_x >= f17_node.x and f17_x < f17_node.x + f17_node.width and f17_y >= f17_node.y and f17_y < f17_node.y + f17_node.height then
                give back f17_node
            end
            set f17_i to f17_i - 1
        end
        give back nothing
    end

    to node_center(f18_node)
        if not is_record(f18_node) then
            give back {x: 0, y: 0}
        end
        set f18_x to 0
        set f18_y to 0
        set f18_width to 0
        set f18_height to 0
        if is_finite_number(f18_node.x) is yes then
            set f18_x to f18_node.x
        end
        if is_finite_number(f18_node.y) is yes then
            set f18_y to f18_node.y
        end
        if is_finite_number(f18_node.width) is yes then
            set f18_width to f18_node.width
        end
        if is_finite_number(f18_node.height) is yes then
            set f18_height to f18_node.height
        end
        give back {x: f18_x + floor(f18_width / 2), y: f18_y + floor(f18_height / 2)}
    end

    to bump_next(f19_current, f19_id, f19_prefix)
        set f19_safe to safe_sequence(f19_current, 1)
        set f19_rest to ""
        if starts_with(f19_id, f19_prefix) then
            set f19_rest to text.slice(f19_id, length(f19_prefix), length(f19_id) - length(f19_prefix))
        end
        if f19_rest is not "" and regex.is_match(f19_rest, "^[0-9]+$") then
            try
                set f19_number to to_number(f19_rest)
                if f19_number >= f19_safe and f19_number < MAX_ID_SEQUENCE then
                    give back floor(f19_number) + 1
                end
            catch f19_number_error
                give back f19_safe
            end
        end
        give back f19_safe
    end

    to fresh_node_id(f20_doc)
        set f20_number to safe_sequence(f20_doc.next_node, 1)
        set f20_candidate to "n" + to_text(f20_number)
        set f20_attempt to 0
        while node_index(f20_doc, f20_candidate) >= 0 and f20_attempt <= MAX_NODES
            set f20_number to f20_number + 1
            if f20_number > MAX_ID_SEQUENCE then
                set f20_number to 1
            end
            set f20_candidate to "n" + to_text(f20_number)
            set f20_attempt to f20_attempt + 1
        end
        give back {id: f20_candidate, next: f20_number + 1}
    end

    to fresh_edge_id(f21_doc)
        set f21_number to safe_sequence(f21_doc.next_edge, 1)
        set f21_candidate to "e" + to_text(f21_number)
        set f21_attempt to 0
        while edge_index(f21_doc, f21_candidate) >= 0 and f21_attempt <= MAX_EDGES
            set f21_number to f21_number + 1
            if f21_number > MAX_ID_SEQUENCE then
                set f21_number to 1
            end
            set f21_candidate to "e" + to_text(f21_number)
            set f21_attempt to f21_attempt + 1
        end
        give back {id: f21_candidate, next: f21_number + 1}
    end

    to add_node(f22_doc, f22_label, f22_x, f22_y)
        set f22_doc to vc_as_document(f22_doc)
        if length(f22_doc.nodes) >= MAX_NODES then
            give back f22_doc
        end
        set f22_fresh to fresh_node_id(f22_doc)
        set f22_clean_label to sanitize_label(f22_label)
        set f22_node to {
            id: f22_fresh.id,
            label: f22_clean_label,
            x: clamp_coord(f22_x, 0),
            y: clamp_coord(f22_y, 0),
            width: node_width_for(f22_clean_label),
            height: NODE_HEIGHT
        }
        give back {title: f22_doc.title, nodes: push(f22_doc.nodes, f22_node), edges: f22_doc.edges, next_node: f22_fresh.next, next_edge: f22_doc.next_edge}
    end

    to add_node_id(f23_doc, f23_id, f23_label, f23_x, f23_y)
        set f23_doc to vc_as_document(f23_doc)
        set f23_raw_id to trim(to_text(f23_id))
        set f23_clean_id to sanitize_id(f23_id)
        if f23_clean_id is "" then
            give back add_node(f23_doc, f23_label, f23_x, f23_y)
        end
        set f23_clean_label to sanitize_label(f23_label)
        set f23_node to {
            id: f23_clean_id,
            label: f23_clean_label,
            x: clamp_coord(f23_x, 0),
            y: clamp_coord(f23_y, 0),
            width: node_width_for(f23_clean_label),
            height: NODE_HEIGHT
        }
        set f23_index to node_index(f23_doc, f23_clean_id)
        if f23_index >= 0 then
            // Exact ids keep the documented replace-on-existing-id behavior.
            // A distinct raw id that merely sanitizes or truncates to the same
            // value must not silently overwrite an existing node.
            if f23_raw_id is not f23_clean_id then
                give back f23_doc
            end
            give back {title: f23_doc.title, nodes: list_replace(f23_doc.nodes, f23_index, f23_node), edges: f23_doc.edges, next_node: f23_doc.next_node, next_edge: f23_doc.next_edge}
        end
        if length(f23_doc.nodes) >= MAX_NODES then
            give back f23_doc
        end
        give back {title: f23_doc.title, nodes: push(f23_doc.nodes, f23_node), edges: f23_doc.edges, next_node: bump_next(f23_doc.next_node, f23_clean_id, "n"), next_edge: f23_doc.next_edge}
    end

    to replace_node(f24_doc, f24_id, f24_replacement)
        set f24_doc to vc_as_document(f24_doc)
        set f24_index to node_index(f24_doc, f24_id)
        if f24_index < 0 then
            give back f24_doc
        end
        give back {title: f24_doc.title, nodes: list_replace(f24_doc.nodes, f24_index, f24_replacement), edges: f24_doc.edges, next_node: f24_doc.next_node, next_edge: f24_doc.next_edge}
    end

    to move_node(f25_doc, f25_id, f25_x, f25_y)
        set f25_doc to vc_as_document(f25_doc)
        set f25_node to find_node(f25_doc, f25_id)
        if f25_node is nothing then
            give back f25_doc
        end
        set f25_moved to {id: f25_node.id, label: f25_node.label, x: clamp_coord(f25_x, f25_node.x), y: clamp_coord(f25_y, f25_node.y), width: f25_node.width, height: f25_node.height}
        give back replace_node(f25_doc, f25_id, f25_moved)
    end

    to move_node_by(f26_doc, f26_id, f26_dx, f26_dy)
        set f26_doc to vc_as_document(f26_doc)
        set f26_node to find_node(f26_doc, f26_id)
        if f26_node is nothing then
            give back f26_doc
        end
        set f26_new_x to clamp_coord(clamp_coord(f26_node.x, 0) + clamp_coord(f26_dx, 0), 0)
        set f26_new_y to clamp_coord(clamp_coord(f26_node.y, 0) + clamp_coord(f26_dy, 0), 0)
        give back move_node(f26_doc, f26_id, f26_new_x, f26_new_y)
    end

    to rename_node(f27_doc, f27_id, f27_label)
        set f27_doc to vc_as_document(f27_doc)
        set f27_node to find_node(f27_doc, f27_id)
        if f27_node is nothing then
            give back f27_doc
        end
        set f27_clean_label to sanitize_label(f27_label)
        set f27_renamed to {id: f27_node.id, label: f27_clean_label, x: f27_node.x, y: f27_node.y, width: node_width_for(f27_clean_label), height: f27_node.height}
        give back replace_node(f27_doc, f27_id, f27_renamed)
    end

    to resize_node(f28_doc, f28_id, f28_width, f28_height)
        set f28_doc to vc_as_document(f28_doc)
        set f28_node to find_node(f28_doc, f28_id)
        if f28_node is nothing then
            give back f28_doc
        end
        set f28_new_width to larger(MIN_NODE_WIDTH, clamp_dimension(f28_width, f28_node.width))
        set f28_new_height to larger(NODE_HEIGHT, clamp_dimension(f28_height, f28_node.height))
        set f28_resized to {id: f28_node.id, label: f28_node.label, x: f28_node.x, y: f28_node.y, width: f28_new_width, height: f28_new_height}
        give back replace_node(f28_doc, f28_id, f28_resized)
    end

    to remove_node(f29_doc, f29_id)
        set f29_doc to vc_as_document(f29_doc)
        set f29_nodes to []
        for each f29_node in f29_doc.nodes
            if f29_node.id is not f29_id then
                set f29_nodes to push(f29_nodes, f29_node)
            end
        end
        set f29_edges to []
        for each f29_edge in f29_doc.edges
            if f29_edge.source is not f29_id and f29_edge.target is not f29_id then
                set f29_edges to push(f29_edges, f29_edge)
            end
        end
        give back {title: f29_doc.title, nodes: f29_nodes, edges: f29_edges, next_node: f29_doc.next_node, next_edge: f29_doc.next_edge}
    end

    to connect(f30_doc, f30_from_id, f30_to_id, f30_label)
        set f30_doc to vc_as_document(f30_doc)
        if length(f30_doc.edges) >= MAX_EDGES then
            give back f30_doc
        end
        if find_node(f30_doc, f30_from_id) is nothing then
            give back f30_doc
        end
        if find_node(f30_doc, f30_to_id) is nothing then
            give back f30_doc
        end
        set f30_fresh to fresh_edge_id(f30_doc)
        set f30_edge to {id: f30_fresh.id, source: f30_from_id, target: f30_to_id, label: sanitize_label(f30_label)}
        give back {title: f30_doc.title, nodes: f30_doc.nodes, edges: push(f30_doc.edges, f30_edge), next_node: f30_doc.next_node, next_edge: f30_fresh.next}
    end

    to disconnect(f31_doc, f31_edge_id)
        set f31_doc to vc_as_document(f31_doc)
        set f31_edges to []
        for each f31_edge in f31_doc.edges
            if f31_edge.id is not f31_edge_id then
                set f31_edges to push(f31_edges, f31_edge)
            end
        end
        give back {title: f31_doc.title, nodes: f31_doc.nodes, edges: f31_edges, next_node: f31_doc.next_node, next_edge: f31_doc.next_edge}
    end

    to neighbors(f32_doc, f32_id)
        set f32_out to []
        if not is_record(f32_doc) then
            give back f32_out
        end
        if not is_list(f32_doc.edges) then
            give back f32_out
        end
        for each f32_edge in f32_doc.edges
            if is_record(f32_edge) and is_text(f32_edge.source) and is_text(f32_edge.target) then
                if f32_edge.source is f32_id and not (f32_edge.target is in f32_out) then
                    set f32_out to push(f32_out, f32_edge.target)
                end
                if f32_edge.target is f32_id and not (f32_edge.source is in f32_out) then
                    set f32_out to push(f32_out, f32_edge.source)
                end
            end
        end
        give back f32_out
    end

    // ---- geometry --------------------------------------------------------
    to simplify_points(smp_points)
        set smp_unique to []
        if not is_list(smp_points) then
            give back smp_unique
        end
        for each smp_point in smp_points
            if is_record(smp_point) is yes then
                if is_finite_number(smp_point.x) is yes and is_finite_number(smp_point.y) is yes then
                    if length(smp_unique) is 0 then
                        set smp_unique to push(smp_unique, smp_point)
                    else
                        set smp_last to smp_unique[length(smp_unique) - 1]
                        if smp_point.x is not smp_last.x or smp_point.y is not smp_last.y then
                            set smp_unique to push(smp_unique, smp_point)
                        end
                    end
                end
            end
        end
        if length(smp_unique) <= 2 then
            give back smp_unique
        end
        set smp_result to [smp_unique[0]]
        set smp_i to 1
        while smp_i < length(smp_unique) - 1
            set smp_a to smp_result[length(smp_result) - 1]
            set smp_b to smp_unique[smp_i]
            set smp_c to smp_unique[smp_i + 1]
            set smp_same_x to smp_a.x is smp_b.x and smp_b.x is smp_c.x
            set smp_same_y to smp_a.y is smp_b.y and smp_b.y is smp_c.y
            if not smp_same_x and not smp_same_y then
                set smp_result to push(smp_result, smp_b)
            end
            set smp_i to smp_i + 1
        end
        set smp_result to push(smp_result, smp_unique[length(smp_unique) - 1])
        give back smp_result
    end

    to edge_path_map(f33_doc, f33_edge, f33_map)
        if not is_record(f33_edge) then
            give back []
        end
        if not is_record(f33_map) then
            set f33_map to node_map(f33_doc)
        end
        if not is_text(f33_edge.source) or not is_text(f33_edge.target) then
            give back []
        end
        set f33_source_raw to node_from_map(f33_map, f33_edge.source)
        set f33_target_raw to node_from_map(f33_map, f33_edge.target)
        if f33_source_raw is nothing or f33_target_raw is nothing then
            give back []
        end
        set f33_source to vc_node_record(f33_source_raw)
        set f33_target to vc_node_record(f33_target_raw)
        if f33_source is nothing or f33_target is nothing then
            give back []
        end
        if not is_text(f33_source.id) or not is_text(f33_target.id) then
            give back []
        end
        if f33_source.id is f33_target.id then
            set f33_right to f33_source.x + f33_source.width
            set f33_bottom to f33_source.y + f33_source.height
            set f33_center to node_center(f33_source)
            give back simplify_points([
                {x: f33_right, y: f33_center.y},
                {x: f33_right + 2, y: f33_center.y},
                {x: f33_right + 2, y: f33_bottom + 1},
                {x: f33_center.x, y: f33_bottom + 1},
                {x: f33_center.x, y: f33_bottom}
            ])
        end
        set f33_source_center to node_center(f33_source)
        set f33_target_center to node_center(f33_target)
        if f33_target.x >= f33_source.x + f33_source.width then
            set f33_start_x to f33_source.x + f33_source.width
            set f33_start_y to f33_source_center.y
            set f33_end_x to f33_target.x - 1
            set f33_end_y to f33_target_center.y
            set f33_axis to "horizontal"
        else if f33_source.x >= f33_target.x + f33_target.width then
            set f33_start_x to f33_source.x - 1
            set f33_start_y to f33_source_center.y
            set f33_end_x to f33_target.x + f33_target.width
            set f33_end_y to f33_target_center.y
            set f33_axis to "horizontal"
        else if f33_target.y >= f33_source.y + f33_source.height then
            set f33_start_x to f33_source_center.x
            set f33_start_y to f33_source.y + f33_source.height
            set f33_end_x to f33_target_center.x
            set f33_end_y to f33_target.y - 1
            set f33_axis to "vertical"
        else
            set f33_start_x to f33_source_center.x
            set f33_start_y to f33_source.y - 1
            set f33_end_x to f33_target_center.x
            set f33_end_y to f33_target.y + f33_target.height
            set f33_axis to "vertical"
        end
        if f33_axis is "horizontal" then
            set f33_middle_x to floor((f33_start_x + f33_end_x) / 2)
            give back simplify_points([
                {x: f33_start_x, y: f33_start_y},
                {x: f33_middle_x, y: f33_start_y},
                {x: f33_middle_x, y: f33_end_y},
                {x: f33_end_x, y: f33_end_y}
            ])
        end
        set f33_middle_y to floor((f33_start_y + f33_end_y) / 2)
        give back simplify_points([
            {x: f33_start_x, y: f33_start_y},
            {x: f33_start_x, y: f33_middle_y},
            {x: f33_end_x, y: f33_middle_y},
            {x: f33_end_x, y: f33_end_y}
        ])
    end

    to edge_path(f33_doc, f33_edge)
        give back edge_path_map(f33_doc, f33_edge, node_map(f33_doc))
    end

    to arrow_for(f34_points)
        if not is_list(f34_points) then
            give back ">"
        end
        if length(f34_points) < 2 then
            give back ">"
        end
        set f34_before to f34_points[length(f34_points) - 2]
        set f34_after to f34_points[length(f34_points) - 1]
        if not is_record(f34_before) or not is_record(f34_after) then
            give back ">"
        end
        if is_finite_number(f34_before.x) is no or is_finite_number(f34_before.y) is no or is_finite_number(f34_after.x) is no or is_finite_number(f34_after.y) is no then
            give back ">"
        end
        if f34_before.y is f34_after.y then
            if f34_after.x > f34_before.x then
                give back ">"
            end
            give back "<"
        end
        if f34_after.y > f34_before.y then
            give back "v"
        end
        give back "^"
    end

    to canvas_bounds_map(f35_doc, f35_map)
        set f35_doc to vc_as_document(f35_doc)
        if not is_record(f35_map) then
            set f35_map to node_map(f35_doc)
        end
        set f35_min_x to 0
        set f35_min_y to 0
        set f35_max_x to 0
        set f35_max_y to 0
        for each f35_node in f35_doc.nodes
            set f35_min_x to smaller(f35_min_x, f35_node.x)
            set f35_min_y to smaller(f35_min_y, f35_node.y)
            set f35_max_x to larger(f35_max_x, f35_node.x + f35_node.width)
            set f35_max_y to larger(f35_max_y, f35_node.y + f35_node.height)
        end
        for each f35_edge in f35_doc.edges
            for each f35_point in edge_path_map(f35_doc, f35_edge, f35_map)
                set f35_min_x to smaller(f35_min_x, f35_point.x)
                set f35_min_y to smaller(f35_min_y, f35_point.y)
                set f35_max_x to larger(f35_max_x, f35_point.x + 1)
                set f35_max_y to larger(f35_max_y, f35_point.y + 1)
            end
        end
        set f35_offset_x to 0
        if f35_min_x < 0 then
            set f35_offset_x to -f35_min_x
        end
        set f35_offset_y to 0
        if f35_min_y < 0 then
            set f35_offset_y to -f35_min_y
        end
        set f35_width to f35_max_x + f35_offset_x + 1
        set f35_height to f35_max_y + f35_offset_y + 1
        if f35_width < 1 then
            set f35_width to 1
        end
        if f35_height < 1 then
            set f35_height to 1
        end
        give back {min_x: f35_min_x, min_y: f35_min_y, max_x: f35_max_x, max_y: f35_max_y, offset_x: f35_offset_x, offset_y: f35_offset_y, width: f35_width, height: f35_height}
    end

    // ---- ASCII rendering -------------------------------------------------

    to canvas_bounds(f35_doc)
        give back canvas_bounds_map(f35_doc, node_map(f35_doc))
    end

    to blank_grid(f36_width, f36_height)
        if is_finite_number(f36_width) is no or is_finite_number(f36_height) is no then
            give back []
        end
        set f36_width to floor(f36_width)
        set f36_height to floor(f36_height)
        if f36_width <= 0 or f36_height <= 0 then
            give back []
        end
        if f36_width > MAX_CANVAS_WIDTH or f36_height > MAX_CANVAS_HEIGHT then
            give back []
        end
        if f36_width * f36_height > MAX_CANVAS_CELLS then
            give back []
        end
        // Build one blank row in linear time and share the immutable string.
        set f36_blank to spaces(f36_width)
        if length(f36_blank) is not f36_width then
            give back []
        end
        set f36_rows to []
        set f36_y to 0
        while f36_y < f36_height
            set f36_rows to push(f36_rows, f36_blank)
            set f36_y to f36_y + 1
        end
        give back f36_rows
    end

    // Expand a row into one record per display column. Wide characters own a
    // lead cell plus continuation cells so writes can safely replace or split
    // them without corrupting the row width.
    to display_cells(f37d_value)
        set f37d_out to []
        for each f37d_chunk in display_chunks(f37d_value)
            if f37d_chunk.width <= 0 then
                if length(f37d_out) > 0 then
                    set f37d_last_index to length(f37d_out) - 1
                    set f37d_last to f37d_out[f37d_last_index]
                    set f37d_out to list_replace(f37d_out, f37d_last_index, {text: f37d_last.text + f37d_chunk.text, width: f37d_last.width, cont: f37d_last.cont})
                else
                    set f37d_out to push(f37d_out, {text: f37d_chunk.text, width: 0, cont: no})
                end
            else if f37d_chunk.width is 1 then
                set f37d_out to push(f37d_out, {text: f37d_chunk.text, width: 1, cont: no})
            else
                set f37d_out to push(f37d_out, {text: f37d_chunk.text, width: f37d_chunk.width, cont: no})
                set f37d_k to 1
                while f37d_k < f37d_chunk.width
                    set f37d_out to push(f37d_out, {text: "", width: 0, cont: yes})
                    set f37d_k to f37d_k + 1
                end
            end
        end
        give back f37d_out
    end

    to cells_to_text(f37e_cells)
        set f37e_parts to []
        if not is_list(f37e_cells) then
            give back ""
        end
        for each f37e_cell in f37e_cells
            if is_record(f37e_cell) then
                if is_text(f37e_cell.text) then
                    if f37e_cell.text is not "" then
                        set f37e_parts to push(f37e_parts, f37e_cell.text)
                    end
                end
            end
        end
        give back text.join(f37e_parts, "")
    end

    // Replace display columns [start, stop) with replacement, materialising
    // any wide character that straddles a boundary into two spaces.
    to display_replace_range(f37f_value, f37f_start, f37f_stop, f37f_replacement)
        if is_finite_number(f37f_start) is no or is_finite_number(f37f_stop) is no then
            give back f37f_value
        end
        set f37f_start to floor(f37f_start)
        set f37f_stop to floor(f37f_stop)
        set f37f_cells to display_cells(f37f_value)
        set f37f_width to length(f37f_cells)
        if f37f_start < 0 then
            set f37f_start to 0
        end
        if f37f_start > f37f_width then
            set f37f_start to f37f_width
        end
        if f37f_stop > f37f_width then
            set f37f_stop to f37f_width
        end
        if f37f_stop < f37f_start then
            set f37f_stop to f37f_start
        end
        set f37f_i to 0
        while f37f_i < f37f_width
            set f37f_cell to f37f_cells[f37f_i]
            if f37f_cell.cont is no and f37f_cell.width > 1 then
                set f37f_span to floor(f37f_cell.width)
                if f37f_i < f37f_stop and f37f_i + f37f_span > f37f_start then
                    if f37f_i < f37f_start or f37f_i + f37f_span > f37f_stop then
                        set f37f_k to f37f_i
                        while f37f_k < f37f_i + f37f_span and f37f_k < f37f_width
                            set f37f_cells to list_replace(f37f_cells, f37f_k, {text: " ", width: 1, cont: no})
                            set f37f_k to f37f_k + 1
                        end
                    end
                end
                set f37f_i to f37f_i + f37f_span
            else
                set f37f_i to f37f_i + 1
            end
        end
        set f37f_out to []
        set f37f_i to 0
        while f37f_i < f37f_start
            set f37f_out to push(f37f_out, f37f_cells[f37f_i])
            set f37f_i to f37f_i + 1
        end
        for each f37f_rep in display_cells(f37f_replacement)
            set f37f_out to push(f37f_out, f37f_rep)
        end
        set f37f_i to f37f_stop
        while f37f_i < f37f_width
            set f37f_out to push(f37f_out, f37f_cells[f37f_i])
            set f37f_i to f37f_i + 1
        end
        give back cells_to_text(f37f_out)
    end

    to rows_set(f37_rows, f37_x, f37_y, f37_ch)
        if not is_list(f37_rows) or is_finite_number(f37_x) is no or is_finite_number(f37_y) is no then
            give back f37_rows
        end
        set f37_x to floor(f37_x)
        set f37_y to floor(f37_y)
        if f37_y < 0 or f37_y >= length(f37_rows) then
            give back f37_rows
        end
        set f37_row to to_text(f37_rows[f37_y])
        set f37_row_width to text_display_width(f37_row)
        if f37_x < 0 or f37_x >= f37_row_width then
            give back f37_rows
        end
        set f37_ch_text to to_text(f37_ch)
        set f37_ch_width to text_display_width(f37_ch_text)
        if f37_ch_width < 1 then
            give back f37_rows
        end
        if f37_x + f37_ch_width > f37_row_width then
            give back f37_rows
        end
        set f37_updated to display_replace_range(f37_row, f37_x, f37_x + f37_ch_width, f37_ch_text)
        give back list_replace(f37_rows, f37_y, f37_updated)
    end

    // Return the substring that occupies display columns [start, stop). It
    // walks display chunks so double-width characters never shift the slice.
    to text_slice_display(f37a_value, f37a_start, f37a_stop)
        if is_finite_number(f37a_start) is no or is_finite_number(f37a_stop) is no then
            give back ""
        end
        set f37a_start to floor(f37a_start)
        set f37a_stop to floor(f37a_stop)
        set f37a_out to ""
        set f37a_col to 0
        for each f37a_chunk in display_chunks(f37a_value)
            set f37a_chunk_start to f37a_col
            set f37a_chunk_end to f37a_col + f37a_chunk.width
            if f37a_chunk.width > 0 then
                if f37a_chunk_start >= f37a_start and f37a_chunk_end <= f37a_stop then
                    set f37a_out to f37a_out + f37a_chunk.text
                end
            else if f37a_start < f37a_stop and f37a_chunk_start >= f37a_start and f37a_chunk_start < f37a_stop then
                // A zero-width combining chunk only belongs to a non-empty
                // slice that actually contains its column.
                set f37a_out to f37a_out + f37a_chunk.text
            end
            set f37a_col to f37a_chunk_end
        end
        give back f37a_out
    end

    to point_is_finite(pt)
        if not is_record(pt) then
            give back no
        end
        if is_finite_number(pt.x) is no or is_finite_number(pt.y) is no then
            give back no
        end
        if pt.x < -MAX_COORD or pt.x > MAX_COORD or pt.y < -MAX_COORD or pt.y > MAX_COORD then
            give back no
        end
        give back yes
    end

    to path_work_budget(points)
        if not is_list(points) then
            give back 0
        end
        set pwb_total to length(points)
        if pwb_total > MAX_DRAW_CELLS then
            give back -1
        end
        set pwb_i to 0
        while pwb_i < length(points) - 1
            set pwb_a to points[pwb_i]
            set pwb_b to points[pwb_i + 1]
            if point_is_finite(pwb_a) is yes and point_is_finite(pwb_b) is yes then
                set pwb_dx to floor(pwb_b.x) - floor(pwb_a.x)
                if pwb_dx < 0 then
                    set pwb_dx to -pwb_dx
                end
                set pwb_dy to floor(pwb_b.y) - floor(pwb_a.y)
                if pwb_dy < 0 then
                    set pwb_dy to -pwb_dy
                end
                if pwb_dx is 0 or pwb_dy is 0 then
                    set pwb_total to pwb_total + pwb_dx + pwb_dy + 1
                    if pwb_total > MAX_DRAW_CELLS then
                        give back -1
                    end
                end
            end
            set pwb_i to pwb_i + 1
        end
        give back pwb_total
    end

    to draw_segment(f38_rows, f38_start, f38_finish)
        if not is_list(f38_rows) or point_is_finite(f38_start) is no or point_is_finite(f38_finish) is no then
            give back f38_rows
        end
        set f38_sx to floor(f38_start.x)
        set f38_sy to floor(f38_start.y)
        set f38_fx to floor(f38_finish.x)
        set f38_fy to floor(f38_finish.y)
        if f38_sy is f38_fy then
            if f38_sy < 0 or f38_sy >= length(f38_rows) then
                give back f38_rows
            end
            set f38_row to to_text(f38_rows[f38_sy])
            set f38_row_width to text_display_width(f38_row)
            set f38_first to smaller(f38_sx, f38_fx)
            set f38_last to larger(f38_sx, f38_fx)
            if f38_last - f38_first > MAX_DRAW_CELLS then
                give back f38_rows
            end
            if f38_first < 0 then
                set f38_first to 0
            end
            if f38_last >= f38_row_width then
                set f38_last to f38_row_width - 1
            end
            if f38_first <= f38_last then
                set f38_dashes to text.pad("", f38_last - f38_first + 1, "-")
                set f38_updated to display_replace_range(f38_row, f38_first, f38_last + 1, f38_dashes)
                set f38_rows to list_replace(f38_rows, f38_sy, f38_updated)
            end
            give back f38_rows
        end
        if f38_sx is f38_fx then
            if f38_sy < 0 or f38_sy >= length(f38_rows) then
                give back f38_rows
            end
            set f38_x_width to text_display_width(f38_rows[f38_sy])
            if f38_sx < 0 or f38_sx >= f38_x_width then
                give back f38_rows
            end
            set f38_first to smaller(f38_sy, f38_fy)
            set f38_last to larger(f38_sy, f38_fy)
            if f38_last - f38_first > MAX_DRAW_CELLS then
                give back f38_rows
            end
            if f38_first < 0 then
                set f38_first to 0
            end
            if f38_last >= length(f38_rows) then
                set f38_last to length(f38_rows) - 1
            end
            set f38_y to f38_first
            while f38_y <= f38_last
                set f38_rows to rows_set(f38_rows, f38_sx, f38_y, "|")
                set f38_y to f38_y + 1
            end
        end
        give back f38_rows
    end

    to draw_path(f39_rows, f39_points, f39_arrow)
        if not is_list(f39_points) then
            give back f39_rows
        end
        if length(f39_points) < 1 or length(f39_points) > MAX_POINTS then
            give back f39_rows
        end
        if path_work_budget(f39_points) < 0 then
            give back f39_rows
        end
        set f39_i to 0
        while f39_i < length(f39_points) - 1
            set f39_rows to draw_segment(f39_rows, f39_points[f39_i], f39_points[f39_i + 1])
            set f39_i to f39_i + 1
        end
        set f39_i to 1
        while f39_i < length(f39_points) - 1
            if point_is_finite(f39_points[f39_i]) is yes then
                set f39_rows to rows_set(f39_rows, f39_points[f39_i].x, f39_points[f39_i].y, "+")
            end
            set f39_i to f39_i + 1
        end
        set f39_last to f39_points[length(f39_points) - 1]
        if point_is_finite(f39_last) is yes then
            set f39_rows to rows_set(f39_rows, f39_last.x, f39_last.y, f39_arrow)
        end
        give back f39_rows
    end

    to draw_box(f40_rows, f40_node, f40_offset_x, f40_offset_y)
        if not is_record(f40_node) or not is_list(f40_rows) then
            give back f40_rows
        end
        if is_finite_number(f40_node.x) is no or is_finite_number(f40_node.y) is no or is_finite_number(f40_node.width) is no or is_finite_number(f40_node.height) is no then
            give back f40_rows
        end
        if is_finite_number(f40_offset_x) is no or is_finite_number(f40_offset_y) is no then
            give back f40_rows
        end
        if f40_node.x < -MAX_COORD or f40_node.x > MAX_COORD or f40_node.y < -MAX_COORD or f40_node.y > MAX_COORD then
            give back f40_rows
        end
        if f40_offset_x < -MAX_COORD or f40_offset_x > MAX_COORD or f40_offset_y < -MAX_COORD or f40_offset_y > MAX_COORD then
            give back f40_rows
        end
        set f40_width to floor(f40_node.width)
        set f40_height to floor(f40_node.height)
        if f40_width <= 0 or f40_height <= 0 then
            give back f40_rows
        end
        if f40_width > MAX_NODE_DIMENSION or f40_height > MAX_NODE_DIMENSION then
            give back f40_rows
        end
        if f40_width * f40_height > MAX_DRAW_CELLS then
            give back f40_rows
        end
        set f40_left to floor(f40_node.x + f40_offset_x)
        set f40_top to floor(f40_node.y + f40_offset_y)
        set f40_top_pattern to "+"
        set f40_fill_pattern to "|"
        if f40_width >= 2 then
            set f40_top_pattern to "+" + text.pad("", f40_width - 2, "-") + "+"
            set f40_fill_pattern to "|" + text.pad("", f40_width - 2, " ") + "|"
        end
        set f40_label to center_text(sanitize_label(f40_node.label), f40_width - 2)
        set f40_middle_y to f40_top + floor(f40_height / 2)
        set f40_y to f40_top
        if f40_y < 0 then
            set f40_y to 0
        end
        set f40_y_end to f40_top + f40_height
        if f40_y_end > length(f40_rows) then
            set f40_y_end to length(f40_rows)
        end
        while f40_y < f40_y_end
            set f40_row to to_text(f40_rows[f40_y])
            set f40_row_width to text_display_width(f40_row)
            set f40_vis_start to larger(f40_left, 0)
            set f40_vis_stop to smaller(f40_left + f40_width, f40_row_width)
            if f40_vis_start < f40_vis_stop then
                set f40_rel_start to f40_vis_start - f40_left
                set f40_rel_stop to f40_vis_stop - f40_left
                set f40_rel_y to f40_y - f40_top
                set f40_piece to f40_fill_pattern
                if f40_rel_y is 0 then
                    set f40_piece to f40_top_pattern
                else if f40_rel_y is f40_height - 1 then
                    set f40_piece to "+" + text.pad("", f40_width - 2, "-") + "+"
                    if f40_width < 2 then
                        set f40_piece to "+"
                    end
                end
                set f40_clip to text_slice_display(f40_piece, f40_rel_start, f40_rel_stop)
                set f40_updated to display_replace_range(f40_row, f40_vis_start, f40_vis_stop, f40_clip)
                if f40_y is f40_middle_y then
                    if f40_left + 1 >= 0 and f40_left + f40_width - 1 <= f40_row_width then
                        set f40_updated to display_replace_range(f40_updated, f40_left + 1, f40_left + f40_width - 1, f40_label)
                    end
                end
                set f40_rows to list_replace(f40_rows, f40_y, f40_updated)
            end
            set f40_y to f40_y + 1
        end
        give back f40_rows
    end

    to canvas_renderable(f41a_bounds)
        if not is_record(f41a_bounds) then
            give back no
        end
        if is_finite_number(f41a_bounds.width) is no or is_finite_number(f41a_bounds.height) is no then
            give back no
        end
        if f41a_bounds.width <= 0 or f41a_bounds.height <= 0 then
            give back no
        end
        if f41a_bounds.width > MAX_CANVAS_WIDTH or f41a_bounds.height > MAX_CANVAS_HEIGHT then
            give back no
        end
        if f41a_bounds.width * f41a_bounds.height > MAX_CANVAS_CELLS then
            give back no
        end
        give back yes
    end

    to cell_list_overflowed(cells)
        if not is_list(cells) or length(cells) is 0 then
            give back no
        end
        set clo_last to cells[length(cells) - 1]
        if is_record(clo_last) and clo_last.overflow is yes then
            give back yes
        end
        give back no
    end

    to cell_mark_overflow(cells)
        if not is_list(cells) then
            give back cells
        end
        if cell_list_overflowed(cells) is yes then
            give back cells
        end
        give back push(cells, {overflow: yes})
    end

    to cell_add(f41b_cells, f41b_x, f41b_y, f41b_ch, f41b_width, f41b_layer)
        if not is_list(f41b_cells) then
            give back f41b_cells
        end
        if cell_list_overflowed(f41b_cells) is yes then
            give back f41b_cells
        end
        if is_finite_number(f41b_x) is no or is_finite_number(f41b_y) is no then
            give back f41b_cells
        end
        if is_finite_number(f41b_width) is no or is_finite_number(f41b_layer) is no then
            give back f41b_cells
        end
        if f41b_x < -MAX_COORD or f41b_x > MAX_COORD or f41b_y < -MAX_COORD or f41b_y > MAX_COORD then
            give back f41b_cells
        end
        set f41b_x to floor(f41b_x)
        set f41b_y to floor(f41b_y)
        set f41b_width to floor(f41b_width)
        set f41b_layer to floor(f41b_layer)
        if f41b_layer < -100 or f41b_layer > 100 then
            give back f41b_cells
        end
        if length(f41b_cells) >= MAX_DRAW_CELLS then
            give back cell_mark_overflow(f41b_cells)
        end
        set f41b_key to (f41b_y * CELL_KEY_BASE + f41b_x) * 256 + (100 - f41b_layer)
        give back push(f41b_cells, {x: f41b_x, y: f41b_y, ch: f41b_ch, width: f41b_width, key: f41b_key})
    end

    to segment_cells(f41c_cells, f41c_start, f41c_finish, f41c_layer)
        set f41c_out to f41c_cells
        if not is_list(f41c_out) or point_is_finite(f41c_start) is no or point_is_finite(f41c_finish) is no then
            give back f41c_out
        end
        if cell_list_overflowed(f41c_out) is yes then
            give back f41c_out
        end
        if is_finite_number(f41c_layer) is no then
            give back f41c_out
        end
        set f41c_sx to floor(f41c_start.x)
        set f41c_sy to floor(f41c_start.y)
        set f41c_fx to floor(f41c_finish.x)
        set f41c_fy to floor(f41c_finish.y)
        if f41c_sy is f41c_fy then
            set f41c_first to smaller(f41c_sx, f41c_fx)
            set f41c_last to larger(f41c_sx, f41c_fx)
            if f41c_last - f41c_first > MAX_DRAW_CELLS then
                give back cell_mark_overflow(f41c_out)
            end
            set f41c_x to f41c_first
            while f41c_x <= f41c_last and cell_list_overflowed(f41c_out) is no
                set f41c_out to cell_add(f41c_out, f41c_x, f41c_sy, "-", 1, f41c_layer)
                set f41c_x to f41c_x + 1
            end
            give back f41c_out
        end
        if f41c_sx is f41c_fx then
            set f41c_first to smaller(f41c_sy, f41c_fy)
            set f41c_last to larger(f41c_sy, f41c_fy)
            if f41c_last - f41c_first > MAX_DRAW_CELLS then
                give back cell_mark_overflow(f41c_out)
            end
            set f41c_y to f41c_first
            while f41c_y <= f41c_last and cell_list_overflowed(f41c_out) is no
                set f41c_out to cell_add(f41c_out, f41c_sx, f41c_y, "|", 1, f41c_layer)
                set f41c_y to f41c_y + 1
            end
        end
        give back f41c_out
    end

    to path_cells(f41d_cells, f41d_points, f41d_arrow, f41d_layer)
        set f41d_out to f41d_cells
        if not is_list(f41d_points) or not is_list(f41d_out) then
            give back f41d_out
        end
        if cell_list_overflowed(f41d_out) is yes then
            give back f41d_out
        end
        if length(f41d_points) < 1 or length(f41d_points) > MAX_POINTS then
            give back f41d_out
        end
        if path_work_budget(f41d_points) < 0 then
            give back cell_mark_overflow(f41d_out)
        end
        set f41d_i to 0
        while f41d_i < length(f41d_points) - 1 and cell_list_overflowed(f41d_out) is no
            set f41d_out to segment_cells(f41d_out, f41d_points[f41d_i], f41d_points[f41d_i + 1], f41d_layer)
            set f41d_i to f41d_i + 1
        end
        if cell_list_overflowed(f41d_out) is yes then
            give back f41d_out
        end
        set f41d_i to 1
        while f41d_i < length(f41d_points) - 1 and cell_list_overflowed(f41d_out) is no
            if point_is_finite(f41d_points[f41d_i]) is yes then
                set f41d_out to cell_add(f41d_out, f41d_points[f41d_i].x, f41d_points[f41d_i].y, "+", 1, f41d_layer + 1)
            end
            set f41d_i to f41d_i + 1
        end
        if cell_list_overflowed(f41d_out) is yes then
            give back f41d_out
        end
        set f41d_last to f41d_points[length(f41d_points) - 1]
        if point_is_finite(f41d_last) is yes then
            set f41d_out to cell_add(f41d_out, f41d_last.x, f41d_last.y, f41d_arrow, 1, f41d_layer + 2)
        end
        give back f41d_out
    end

    to box_cells(f41e_cells, f41e_node, f41e_offset_x, f41e_offset_y)
        set f41e_out to f41e_cells
        if not is_record(f41e_node) or not is_list(f41e_out) then
            give back f41e_out
        end
        if cell_list_overflowed(f41e_out) is yes then
            give back f41e_out
        end
        if is_finite_number(f41e_node.x) is no or is_finite_number(f41e_node.y) is no or is_finite_number(f41e_node.width) is no or is_finite_number(f41e_node.height) is no then
            give back f41e_out
        end
        if is_finite_number(f41e_offset_x) is no or is_finite_number(f41e_offset_y) is no then
            give back f41e_out
        end
        if f41e_node.x < -MAX_COORD or f41e_node.x > MAX_COORD or f41e_node.y < -MAX_COORD or f41e_node.y > MAX_COORD then
            give back f41e_out
        end
        if f41e_offset_x < -MAX_COORD or f41e_offset_x > MAX_COORD or f41e_offset_y < -MAX_COORD or f41e_offset_y > MAX_COORD then
            give back f41e_out
        end
        set f41e_width to floor(f41e_node.width)
        set f41e_height to floor(f41e_node.height)
        if f41e_width <= 0 or f41e_height <= 0 then
            give back f41e_out
        end
        if f41e_width > MAX_NODE_DIMENSION or f41e_height > MAX_NODE_DIMENSION then
            give back f41e_out
        end
        if f41e_width * f41e_height > MAX_DRAW_CELLS then
            give back cell_mark_overflow(f41e_out)
        end
        set f41e_left to floor(f41e_node.x + f41e_offset_x)
        set f41e_top to floor(f41e_node.y + f41e_offset_y)
        set f41e_x to 0
        while f41e_x < f41e_width and cell_list_overflowed(f41e_out) is no
            set f41e_edge to "-"
            if f41e_x is 0 or f41e_x is f41e_width - 1 then
                set f41e_edge to "+"
            end
            set f41e_out to cell_add(f41e_out, f41e_left + f41e_x, f41e_top, f41e_edge, 1, 20)
            set f41e_out to cell_add(f41e_out, f41e_left + f41e_x, f41e_top + f41e_height - 1, f41e_edge, 1, 20)
            set f41e_x to f41e_x + 1
        end
        set f41e_y to 1
        while f41e_y < f41e_height - 1 and cell_list_overflowed(f41e_out) is no
            set f41e_out to cell_add(f41e_out, f41e_left, f41e_top + f41e_y, "|", 1, 20)
            set f41e_out to cell_add(f41e_out, f41e_left + f41e_width - 1, f41e_top + f41e_y, "|", 1, 20)
            set f41e_x to 1
            while f41e_x < f41e_width - 1 and cell_list_overflowed(f41e_out) is no
                set f41e_out to cell_add(f41e_out, f41e_left + f41e_x, f41e_top + f41e_y, " ", 1, 21)
                set f41e_x to f41e_x + 1
            end
            set f41e_y to f41e_y + 1
        end
        set f41e_label to center_text(sanitize_label(f41e_node.label), f41e_width - 2)
        set f41e_middle_y to f41e_top + floor(f41e_height / 2)
        set f41e_offset to 0
        for each f41e_chunk in display_chunks(f41e_label)
            if f41e_chunk.width > 0 then
                set f41e_out to cell_add(f41e_out, f41e_left + 1 + f41e_offset, f41e_middle_y, f41e_chunk.text, f41e_chunk.width, 22)
                set f41e_offset to f41e_offset + f41e_chunk.width
            end
        end
        give back f41e_out
    end

    to row_from_chunks(f41f_chunks)
        if not is_list(f41f_chunks) then
            give back ""
        end
        give back trim_right(text.join(f41f_chunks, ""))
    end

    to render_ascii(f41_doc)
        if not is_record(f41_doc) then
            give back ""
        end
        if not is_list(f41_doc.nodes) or not is_list(f41_doc.edges) then
            give back ""
        end
        if length(f41_doc.nodes) is 0 and length(f41_doc.edges) is 0 then
            give back ""
        end
        set f41_doc to vc_as_document(f41_doc)
        if length(f41_doc.nodes) is 0 and length(f41_doc.edges) is 0 then
            give back ""
        end
        set f41_map to node_map(f41_doc)
        set f41_bounds to canvas_bounds_map(f41_doc, f41_map)
        if canvas_renderable(f41_bounds) is no then
            give back ""
        end
        set f41_cells to []
        for each f41_edge in f41_doc.edges
            set f41_points to edge_path_map(f41_doc, f41_edge, f41_map)
            if length(f41_points) >= 2 then
                set f41_translated to []
                for each f41_point in f41_points
                    set f41_translated to push(f41_translated, {x: f41_point.x + f41_bounds.offset_x, y: f41_point.y + f41_bounds.offset_y})
                end
                set f41_cells to path_cells(f41_cells, f41_translated, arrow_for(f41_translated), 10)
                if cell_list_overflowed(f41_cells) is yes then
                    give back ""
                end
            end
        end
        for each f41_node in f41_doc.nodes
            set f41_cells to box_cells(f41_cells, f41_node, f41_bounds.offset_x, f41_bounds.offset_y)
            if cell_list_overflowed(f41_cells) is yes then
                give back ""
            end
        end
        set f41_cells to sort(f41_cells, "key")
        set f41_lines to []
        set f41_current_y to -1
        set f41_cursor to 0
        set f41_chunks to []
        for each f41_cell in f41_cells
            if f41_cell.y is not f41_current_y then
                if f41_current_y >= 0 then
                    set f41_lines to push(f41_lines, row_from_chunks(f41_chunks))
                end
                set f41_gap to f41_current_y + 1
                while f41_gap < f41_cell.y
                    set f41_lines to push(f41_lines, "")
                    set f41_gap to f41_gap + 1
                end
                set f41_current_y to f41_cell.y
                set f41_cursor to 0
                set f41_chunks to []
            end
            if f41_cell.x >= f41_cursor then
                if f41_cell.x > f41_cursor then
                    set f41_chunks to push(f41_chunks, spaces(f41_cell.x - f41_cursor))
                end
                set f41_chunks to push(f41_chunks, f41_cell.ch)
                set f41_cursor to f41_cell.x + f41_cell.width
            end
        end
        if f41_current_y >= 0 then
            set f41_lines to push(f41_lines, row_from_chunks(f41_chunks))
        end
        set f41_done to no
        while length(f41_lines) > 0 and f41_done is no
            set f41_last_index to length(f41_lines) - 1
            if trim(f41_lines[f41_last_index]) is "" then
                set f41_lines to list_without_last(f41_lines)
            else
                set f41_done to yes
            end
        end
        give back text.join(f41_lines, "\n")
    end

    // ---- SVG export ------------------------------------------------------
    to escape_xml(f42_value)
        set f42_out to strip_control_chars(to_text(f42_value))
        set f42_out to text.replace(f42_out, "&", "&amp;")
        set f42_out to text.replace(f42_out, "<", "&lt;")
        set f42_out to text.replace(f42_out, ">", "&gt;")
        set f42_out to text.replace(f42_out, "\"", "&quot;")
        set f42_out to text.replace(f42_out, "'", "&apos;")
        give back f42_out
    end

    to path_midpoint(f43_points)
        if not is_list(f43_points) then
            give back {x: 0, y: 0}
        end
        if length(f43_points) is 0 then
            give back {x: 0, y: 0}
        end
        give back f43_points[floor(length(f43_points) / 2)]
    end

    to svg_point(f44_point, f44_offset_x, f44_offset_y)
        if not is_record(f44_point) then
            give back "0,0"
        end
        if is_finite_number(f44_point.x) is no or is_finite_number(f44_point.y) is no or is_finite_number(f44_offset_x) is no or is_finite_number(f44_offset_y) is no then
            give back "0,0"
        end
        give back to_text((f44_point.x + f44_offset_x) * CELL_SIZE) + "," + to_text((f44_point.y + f44_offset_y) * CELL_SIZE)
    end

    to to_svg(f45_doc)
        if not is_record(f45_doc) then
            give back ""
        end
        if not is_list(f45_doc.nodes) or not is_list(f45_doc.edges) then
            give back ""
        end
        set f45_doc to vc_as_document(f45_doc)
        set f45_map to node_map(f45_doc)
        set f45_bounds to canvas_bounds_map(f45_doc, f45_map)
        if canvas_renderable(f45_bounds) is no then
            give back ""
        end
        set f45_width to f45_bounds.width * CELL_SIZE
        set f45_height to f45_bounds.height * CELL_SIZE
        set f45_lines to []
        set f45_lines to push(f45_lines, "<?xml version=\"1.0\" encoding=\"UTF-8\"?>")
        set f45_lines to push(f45_lines, "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"" + to_text(f45_width) + "\" height=\"" + to_text(f45_height) + "\" viewBox=\"0 0 " + to_text(f45_width) + " " + to_text(f45_height) + "\">")
        set f45_lines to push(f45_lines, "  <defs>")
        set f45_lines to push(f45_lines, "    <marker id=\"arrow\" markerWidth=\"10\" markerHeight=\"7\" refX=\"9\" refY=\"3.5\" orient=\"auto\" markerUnits=\"strokeWidth\">")
        set f45_lines to push(f45_lines, "      <polygon points=\"0 0, 10 3.5, 0 7\" fill=\"#334155\"/>")
        set f45_lines to push(f45_lines, "    </marker>")
        set f45_lines to push(f45_lines, "  </defs>")
        for each f45_edge in f45_doc.edges
            set f45_points to edge_path_map(f45_doc, f45_edge, f45_map)
            if length(f45_points) >= 2 then
                set f45_coordinates to []
                for each f45_point in f45_points
                    set f45_coordinates to push(f45_coordinates, svg_point(f45_point, f45_bounds.offset_x, f45_bounds.offset_y))
                end
                set f45_lines to push(f45_lines, "  <polyline points=\"" + text.join(f45_coordinates, " ") + "\" fill=\"none\" stroke=\"#334155\" stroke-width=\"2\" marker-end=\"url(#arrow)\"/>")
                if f45_edge.label is not "" then
                    set f45_middle to path_midpoint(f45_points)
                    set f45_label_x to (f45_middle.x + f45_bounds.offset_x) * CELL_SIZE
                    set f45_label_y to (f45_middle.y + f45_bounds.offset_y) * CELL_SIZE - 6
                    set f45_lines to push(f45_lines, "  <text x=\"" + to_text(f45_label_x) + "\" y=\"" + to_text(f45_label_y) + "\" text-anchor=\"middle\" font-family=\"sans-serif\" font-size=\"12\" fill=\"#475569\">" + escape_xml(f45_edge.label) + "</text>")
                end
            end
        end
        for each f45_node in f45_doc.nodes
            set f45_x to (f45_node.x + f45_bounds.offset_x) * CELL_SIZE
            set f45_y to (f45_node.y + f45_bounds.offset_y) * CELL_SIZE
            set f45_box_width to f45_node.width * CELL_SIZE
            set f45_box_height to f45_node.height * CELL_SIZE
            set f45_center_x to f45_x + floor(f45_box_width / 2)
            set f45_center_y to f45_y + floor(f45_box_height / 2)
            set f45_lines to push(f45_lines, "  <rect x=\"" + to_text(f45_x) + "\" y=\"" + to_text(f45_y) + "\" width=\"" + to_text(f45_box_width) + "\" height=\"" + to_text(f45_box_height) + "\" rx=\"6\" fill=\"#eef2ff\" stroke=\"#334155\" stroke-width=\"2\"/>")
            set f45_lines to push(f45_lines, "  <text x=\"" + to_text(f45_center_x) + "\" y=\"" + to_text(f45_center_y) + "\" text-anchor=\"middle\" dominant-baseline=\"middle\" font-family=\"sans-serif\" font-size=\"14\" fill=\"#0f172a\">" + escape_xml(f45_node.label) + "</text>")
        end
        set f45_lines to push(f45_lines, "</svg>")
        give back text.join(f45_lines, "\n")
    end

    // ---- text document format -------------------------------------------
    to serialize(f46_doc)
        set f46_doc to vc_as_document(f46_doc)
        set f46_title to sanitize_label(f46_doc.title)
        if f46_title is "" then
            set f46_title to "Untitled"
        end
        set f46_lines to ["title " + f46_title]
        set f46_seen_node_ids to collections.defaultdict(0)
        for each f46_node in f46_doc.nodes
            set f46_node_id to sanitize_id(f46_node.id)
            if is_valid_id_text(f46_node_id) is yes then
                set f46_node_slot to collections.get(f46_seen_node_ids, f46_node_id)
                if f46_node_slot.value is 0 then
                    set f46_seen_node_ids to collections.put(f46_node_slot.dict, f46_node_id, 1)
                    set f46_node_label to sanitize_label(f46_node.label)
                    set f46_node_line to "node " + f46_node_id + " " + to_text(f46_node.x) + " " + to_text(f46_node.y)
                    if f46_node_label is not "" then
                        set f46_node_line to f46_node_line + " " + f46_node_label
                    end
                    set f46_lines to push(f46_lines, f46_node_line)
                    if f46_node.width is not node_width_for(f46_node_label) or f46_node.height is not NODE_HEIGHT then
                        set f46_lines to push(f46_lines, "size " + f46_node_id + " " + to_text(f46_node.width) + " " + to_text(f46_node.height))
                    end
                end
            end
        end
        for each f46_edge in f46_doc.edges
            set f46_edge_source to sanitize_id(f46_edge.source)
            set f46_edge_target to sanitize_id(f46_edge.target)
            if is_valid_id_text(f46_edge_source) is yes and is_valid_id_text(f46_edge_target) is yes then
                set f46_edge_line to "edge " + f46_edge_source + " " + f46_edge_target
                if f46_edge.label is not "" then
                    set f46_edge_line to f46_edge_line + " " + sanitize_label(f46_edge.label)
                end
                set f46_lines to push(f46_lines, f46_edge_line)
            end
        end
        give back text.join(f46_lines, "\n")
    end

    to vc_split_parse_lines(value)
        set vspl_text to to_text(value)
        if vspl_text is "" then
            give back {lines: [], too_many: no}
        end
        // Scan bytes incrementally so newline floods stop at MAX_LINES without
        // allocating millions of line entries via an unbounded split.
        set vspl_bytes to bytes.from_text(vspl_text)
        set vspl_max_bytes to MAX_LINE_CHARS * 4 + 4
        set vspl_lines to []
        set vspl_current to []
        set vspl_too_many to no
        set vspl_i to 0
        set vspl_n to length(vspl_bytes)
        while vspl_i < vspl_n and vspl_too_many is no
            set vspl_b to vspl_bytes[vspl_i]
            if vspl_b is 10 then
                set vspl_lines to push(vspl_lines, bytes.text(vc_trim_utf8_bytes(vspl_current)))
                set vspl_current to []
                if length(vspl_lines) >= MAX_LINES then
                    // A newline always leaves at least a trailing line behind.
                    set vspl_too_many to yes
                end
            else if length(vspl_current) < vspl_max_bytes then
                set vspl_current to push(vspl_current, vspl_b)
            end
            set vspl_i to vspl_i + 1
        end
        if vspl_too_many is no then
            set vspl_lines to push(vspl_lines, bytes.text(vc_trim_utf8_bytes(vspl_current)))
        end
        give back {lines: vspl_lines, too_many: vspl_too_many}
    end

    to parse_report(f47_value)
        set f47_text to to_text(f47_value)
        set f47_bom to bytes.text([239, 187, 191])
        if starts_with(f47_text, f47_bom) then
            set f47_text to text.slice(f47_text, 1, length(f47_text) - 1)
        end
        set f47_doc to new_document("Untitled")
        set f47_pending_nodes to []
        set f47_pending_edges to []
        set f47_sizes to collections.defaultdict(nothing)
        set f47_warnings to []
        set f47_recognized to 0
        set f47_content to 0
        set f47_line_number to 0
        if length(bytes.from_text(f47_text)) > MAX_FILE_BYTES then
            set f47_warnings to add_parse_warning(f47_warnings, "input is larger than " + to_text(MAX_FILE_BYTES) + " bytes; ignoring the rest")
            set f47_text to vc_truncate_text_bytes(f47_text, MAX_FILE_BYTES)
        end
        set f47_scan to vc_split_parse_lines(f47_text)
        set f47_lines to f47_scan.lines
        if f47_scan.too_many is yes then
            set f47_warnings to add_parse_warning(f47_warnings, "line " + to_text(MAX_LINES + 1) + ": too many lines; ignoring the rest")
        end
        set f47_line_index to 0
        while f47_line_index < length(f47_lines)
            set f47_line_number to f47_line_index + 1
            if f47_line_number > MAX_LINES then
                set f47_line_index to length(f47_lines)
            else
                set f47_clean to trim(f47_lines[f47_line_index])
                if length(f47_clean) > MAX_LINE_CHARS then
                    set f47_clean to text.slice(f47_clean, 0, MAX_LINE_CHARS)
                    set f47_warnings to add_parse_warning(f47_warnings, "line " + to_text(f47_line_number) + ": line is too long; truncated")
                end
                if f47_clean is not "" and not starts_with(f47_clean, "#") then
                    set f47_content to f47_content + 1
                    set f47_words to split_ws(f47_clean)
                    if length(f47_words) > 0 then
                        set f47_keyword to lowercase(f47_words[0])
                        if f47_keyword is "title" then
                            set f47_recognized to f47_recognized + 1
                            set f47_title to join_range(f47_words, 1, length(f47_words))
                            if f47_title is not "" then
                                set f47_clean_title to sanitize_label(f47_title)
                                if f47_clean_title is "" then
                                    set f47_clean_title to "Untitled"
                                end
                                set f47_doc to {title: f47_clean_title, nodes: f47_doc.nodes, edges: f47_doc.edges, next_node: f47_doc.next_node, next_edge: f47_doc.next_edge}
                            end
                        else if f47_keyword is "node" then
                            if length(f47_words) >= 4 then
                                set f47_raw_id to f47_words[1]
                                if is_valid_id_text(f47_raw_id) is no then
                                    set f47_warnings to add_parse_warning(f47_warnings, "line " + to_text(f47_line_number) + ": node id is invalid; skipping node")
                                else if length(f47_pending_nodes) >= MAX_NODES then
                                    set f47_warnings to add_parse_warning(f47_warnings, "line " + to_text(f47_line_number) + ": too many nodes; ignoring extra node")
                                else
                                    set f47_recognized to f47_recognized + 1
                                    set f47_x to 0
                                    set f47_y to 0
                                    if is_integer_text(f47_words[2]) is yes then
                                        set f47_x to clamp_coord(f47_words[2], 0)
                                    else
                                        set f47_warnings to add_parse_warning(f47_warnings, "line " + to_text(f47_line_number) + ": invalid x coordinate " + warning_token(f47_words[2]) + "; using 0")
                                    end
                                    if is_integer_text(f47_words[3]) is yes then
                                        set f47_y to clamp_coord(f47_words[3], 0)
                                    else
                                        set f47_warnings to add_parse_warning(f47_warnings, "line " + to_text(f47_line_number) + ": invalid y coordinate " + warning_token(f47_words[3]) + "; using 0")
                                    end
                                    set f47_pending_nodes to push(f47_pending_nodes, {
                                        id: f47_raw_id,
                                        x: f47_x,
                                        y: f47_y,
                                        label: join_range(f47_words, 4, length(f47_words)),
                                        line: f47_line_number
                                    })
                                end
                            else
                                set f47_warnings to add_parse_warning(f47_warnings, "line " + to_text(f47_line_number) + ": node needs <id> <x> <y> [label]")
                            end
                        else if f47_keyword is "size" then
                            if length(f47_words) >= 4 then
                                set f47_size_id to f47_words[1]
                                if is_valid_id_text(f47_size_id) is no then
                                    set f47_warnings to add_parse_warning(f47_warnings, "line " + to_text(f47_line_number) + ": size id is invalid; ignoring size")
                                else if is_integer_text(f47_words[2]) is no or is_integer_text(f47_words[3]) is no then
                                    set f47_warnings to add_parse_warning(f47_warnings, "line " + to_text(f47_line_number) + ": size needs whole-number <width> <height>")
                                else
                                    set f47_size_slot to collections.get(f47_sizes, f47_size_id)
                                    set f47_sizes to collections.put(f47_size_slot.dict, f47_size_id, {width: to_int_or(f47_words[2], 0), height: to_int_or(f47_words[3], 0), line: f47_line_number})
                                end
                            else
                                set f47_warnings to add_parse_warning(f47_warnings, "line " + to_text(f47_line_number) + ": size needs <id> <width> <height>")
                            end
                        else if f47_keyword is "edge" then
                            if length(f47_words) >= 3 then
                                if is_valid_id_text(f47_words[1]) is no then
                                    set f47_warnings to add_parse_warning(f47_warnings, "line " + to_text(f47_line_number) + ": edge source id is invalid (" + warning_token(f47_words[1]) + "); skipping edge")
                                else if is_valid_id_text(f47_words[2]) is no then
                                    set f47_warnings to add_parse_warning(f47_warnings, "line " + to_text(f47_line_number) + ": edge target id is invalid (" + warning_token(f47_words[2]) + "); skipping edge")
                                else if length(f47_pending_edges) >= MAX_EDGES then
                                    set f47_warnings to add_parse_warning(f47_warnings, "line " + to_text(f47_line_number) + ": too many edges; ignoring extra edge")
                                else
                                    set f47_recognized to f47_recognized + 1
                                    set f47_pending_edges to push(f47_pending_edges, {
                                        source: f47_words[1],
                                        target: f47_words[2],
                                        label: join_range(f47_words, 3, length(f47_words)),
                                        line: f47_line_number
                                    })
                                end
                            else
                                set f47_warnings to add_parse_warning(f47_warnings, "line " + to_text(f47_line_number) + ": edge needs <from> <to> [label]")
                            end
                        else
                            set f47_warnings to add_parse_warning(f47_warnings, "line " + to_text(f47_line_number) + ": unknown directive " + warning_token(f47_words[0]))
                        end
                    end
                end
                set f47_line_index to f47_line_index + 1
            end
        end
        set f47_seen to collections.defaultdict(0)
        set f47_nodes to []
        set f47_next_node to 1
        for each f47_node in f47_pending_nodes
            set f47_slot to collections.get(f47_seen, f47_node.id)
            if f47_slot.value > 0 then
                set f47_warnings to add_parse_warning(f47_warnings, "line " + to_text(f47_node.line) + ": duplicate node id " + f47_node.id + "; keeping the first definition")
            else
                set f47_label to sanitize_label(f47_node.label)
                set f47_width to node_width_for(f47_label)
                set f47_height to NODE_HEIGHT
                set f47_size_slot to collections.get(f47_sizes, f47_node.id)
                if f47_size_slot.value is not nothing then
                    set f47_width to larger(MIN_NODE_WIDTH, clamp_dimension(f47_size_slot.value.width, f47_width))
                    set f47_height to larger(NODE_HEIGHT, clamp_dimension(f47_size_slot.value.height, f47_height))
                end
                set f47_nodes to push(f47_nodes, {
                    id: f47_node.id,
                    label: f47_label,
                    x: f47_node.x,
                    y: f47_node.y,
                    width: f47_width,
                    height: f47_height
                })
                set f47_next_node to bump_next(f47_next_node, f47_node.id, "n")
            end
            set f47_seen to collections.put(f47_slot.dict, f47_node.id, f47_slot.value + 1)
        end
        set f47_edges to []
        set f47_next_edge to 1
        for each f47_edge in f47_pending_edges
            if collections.get(f47_seen, f47_edge.source).value is 0 or collections.get(f47_seen, f47_edge.target).value is 0 then
                set f47_warnings to add_parse_warning(f47_warnings, "line " + to_text(f47_edge.line) + ": edge " + f47_edge.source + " -> " + f47_edge.target + ": unknown node")
            else
                set f47_edges to push(f47_edges, {
                    id: "e" + to_text(f47_next_edge),
                    source: f47_edge.source,
                    target: f47_edge.target,
                    label: sanitize_label(f47_edge.label)
                })
                set f47_next_edge to f47_next_edge + 1
            end
        end
        set f47_final to {title: f47_doc.title, nodes: f47_nodes, edges: f47_edges, next_node: f47_next_node, next_edge: f47_next_edge}
        give back {doc: f47_final, warnings: f47_warnings, recognized: f47_recognized, content: f47_content, error: ""}
    end

    // A file with no recognized directives is blank/corrupt even when it
    // contains only whitespace or comments; backup/snapshot/recovery treat it
    // as untrusted rather than as a canonical empty document.
    to vc_report_is_blank(report)
        if not is_record(report) then
            give back yes
        end
        if is_finite_number(report.recognized) and report.recognized > 0 then
            give back no
        end
        give back yes
    end

    to vc_text_is_blank_diagram(value)
        set vbd_read to vc_read_text_status(value)
        if vbd_read.ok is no then
            give back yes
        end
        set vbd_report to parse_report(vbd_read.text)
        give back vc_report_is_blank(vbd_report)
    end

    to parse(f47_value)
        give back parse_report(f47_value).doc
    end

    to set_document_title(doc, title)
        set sdt_doc to vc_as_document(doc)
        set sdt_clean to sanitize_label(title)
        if sdt_clean is "" then
            set sdt_clean to "Untitled"
        end
        give back {title: sdt_clean, nodes: sdt_doc.nodes, edges: sdt_doc.edges, next_node: sdt_doc.next_node, next_edge: sdt_doc.next_edge}
    end

    to duplicate_node(doc, id, x, y, label)
        set dn_base to vc_as_document(doc)
        set dn_source to find_node(dn_base, id)
        if dn_source is nothing then
            give back {doc: dn_base, node: nothing}
        end
        set dn_label to sanitize_label(label)
        if dn_label is "" then
            set dn_label to dn_source.label
        end
        set dn_doc to add_node(dn_base, dn_label, x, y)
        if length(dn_doc.nodes) is length(dn_base.nodes) then
            give back {doc: dn_base, node: nothing}
        end
        give back {doc: dn_doc, node: dn_doc.nodes[length(dn_doc.nodes) - 1]}
    end

    to rename_node_id(doc, old_id, new_id)
        set doc to vc_as_document(doc)
        set rni_old to trim(to_text(old_id))
        set rni_new to sanitize_id(new_id)
        if find_node(doc, rni_old) is nothing then
            give back {doc: doc, ok: no, error: "Unknown node: " + rni_old}
        end
        if rni_new is "" then
            give back {doc: doc, ok: no, error: "New node id is empty."}
        end
        if rni_new is rni_old then
            give back {doc: doc, ok: yes, error: ""}
        end
        if find_node(doc, rni_new) is not nothing then
            give back {doc: doc, ok: no, error: "Node id already exists: " + rni_new}
        end
        set rni_nodes to []
        for each rni_node in doc.nodes
            if rni_node.id is rni_old then
                set rni_nodes to push(rni_nodes, {id: rni_new, label: rni_node.label, x: rni_node.x, y: rni_node.y, width: rni_node.width, height: rni_node.height})
            else
                set rni_nodes to push(rni_nodes, rni_node)
            end
        end
        set rni_edges to []
        for each rni_edge in doc.edges
            set rni_source to rni_edge.source
            if rni_source is rni_old then
                set rni_source to rni_new
            end
            set rni_target to rni_edge.target
            if rni_target is rni_old then
                set rni_target to rni_new
            end
            set rni_edges to push(rni_edges, {id: rni_edge.id, source: rni_source, target: rni_target, label: rni_edge.label})
        end
        set rni_doc to {title: doc.title, nodes: rni_nodes, edges: rni_edges, next_node: bump_next(doc.next_node, rni_new, "n"), next_edge: doc.next_edge}
        give back {doc: rni_doc, ok: yes, error: ""}
    end

    to relabel_edge(doc, edge_id, label)
        set doc to vc_as_document(doc)
        set rle_index to edge_index(doc, edge_id)
        if rle_index < 0 then
            give back {doc: doc, ok: no, error: "Unknown edge: " + to_text(edge_id)}
        end
        set rle_old to doc.edges[rle_index]
        set rle_new to {id: rle_old.id, source: rle_old.source, target: rle_old.target, label: sanitize_label(label)}
        give back {doc: {title: doc.title, nodes: doc.nodes, edges: list_replace(doc.edges, rle_index, rle_new), next_node: doc.next_node, next_edge: doc.next_edge}, ok: yes, error: ""}
    end

    to clear_document(doc)
        set cd_doc to vc_as_document(doc)
        give back {title: cd_doc.title, nodes: [], edges: [], next_node: 1, next_edge: 1}
    end

    to topological_order(doc)
        set doc to vc_as_document(doc)
        // Prebuild presence, indegree and adjacency maps so ordering stays
        // linear in V+E instead of rescanning all edges and nodes per pop.
        set tpo_present to collections.defaultdict(no)
        set tpo_indegree to collections.defaultdict(0)
        set tpo_adjacency to collections.defaultdict(nothing)
        set tpo_unique to 0
        for each tpo_node in doc.nodes
            set tpo_p_slot to collections.get(tpo_present, tpo_node.id)
            if tpo_p_slot.value is no then
                set tpo_unique to tpo_unique + 1
            end
            set tpo_present to collections.put(tpo_p_slot.dict, tpo_node.id, yes)
            set tpo_i_slot to collections.get(tpo_indegree, tpo_node.id)
            set tpo_indegree to collections.put(tpo_i_slot.dict, tpo_node.id, 0)
        end
        for each tpo_edge in doc.edges
            if collections.get(tpo_present, tpo_edge.source).value is yes and collections.get(tpo_present, tpo_edge.target).value is yes then
                set tpo_slot to collections.get(tpo_indegree, tpo_edge.target)
                set tpo_indegree to collections.put(tpo_slot.dict, tpo_edge.target, tpo_slot.value + 1)
                set tpo_a_slot to collections.get(tpo_adjacency, tpo_edge.source)
                set tpo_targets to []
                if is_list(tpo_a_slot.value) then
                    set tpo_targets to tpo_a_slot.value
                end
                set tpo_adjacency to collections.put(tpo_a_slot.dict, tpo_edge.source, push(tpo_targets, tpo_edge.target))
            end
        end
        set tpo_queue to []
        for each tpo_node in doc.nodes
            if collections.get(tpo_indegree, tpo_node.id).value is 0 then
                set tpo_queue to push(tpo_queue, tpo_node.id)
            end
        end
        set tpo_order to []
        set tpo_seen to collections.defaultdict(no)
        set tpo_i to 0
        while tpo_i < length(tpo_queue)
            set tpo_id to tpo_queue[tpo_i]
            if collections.get(tpo_seen, tpo_id).value is no then
                set tpo_seen_slot to collections.get(tpo_seen, tpo_id)
                set tpo_seen to collections.put(tpo_seen_slot.dict, tpo_id, yes)
                set tpo_order to push(tpo_order, tpo_id)
                set tpo_targets_now to collections.get(tpo_adjacency, tpo_id).value
                if is_list(tpo_targets_now) then
                    for each tpo_target in tpo_targets_now
                        set tpo_slot to collections.get(tpo_indegree, tpo_target)
                        set tpo_remaining to tpo_slot.value - 1
                        set tpo_indegree to collections.put(tpo_slot.dict, tpo_target, tpo_remaining)
                        if tpo_remaining is 0 then
                            set tpo_queue to push(tpo_queue, tpo_target)
                        end
                    end
                end
            end
            set tpo_i to tpo_i + 1
        end
        if length(tpo_order) < tpo_unique then
            set tpo_remaining_ids to []
            set tpo_reported to collections.defaultdict(no)
            for each tpo_node in doc.nodes
                set tpo_r_slot to collections.get(tpo_reported, tpo_node.id)
                if collections.get(tpo_seen, tpo_node.id).value is no and tpo_r_slot.value is no then
                    set tpo_reported to collections.put(tpo_r_slot.dict, tpo_node.id, yes)
                    set tpo_remaining_ids to push(tpo_remaining_ids, tpo_node.id)
                end
            end
            give back {ok: no, order: tpo_order, cycle: tpo_remaining_ids}
        end
        give back {ok: yes, order: tpo_order, cycle: []}
    end

    to validate_document(doc)
        if not is_record(doc) then
            give back ["document is not a record"]
        end
        set vd_issues to []
        set vd_raw_nodes to []
        if is_list(doc.nodes) then
            set vd_raw_nodes to doc.nodes
        end
        set vd_raw_edges to []
        if is_list(doc.edges) then
            set vd_raw_edges to doc.edges
        end
        // Geometry issues are reported against raw values before
        // normalization clamps them.
        for each vd_raw_node in vd_raw_nodes
            if is_record(vd_raw_node) then
                set vd_raw_id to warning_token(vd_raw_node.id)
                set vd_bad_number to no
                for each vd_raw_field in [vd_raw_node.x, vd_raw_node.y, vd_raw_node.width, vd_raw_node.height]
                    if is_finite_number(vd_raw_field) is no then
                        set vd_bad_number to yes
                    end
                end
                if vd_bad_number is yes then
                    set vd_issues to push(vd_issues, "node " + vd_raw_id + " has a non-finite or invalid number")
                end
                if is_finite_number(vd_raw_node.x) is yes and is_finite_number(vd_raw_node.y) is yes then
                    if vd_raw_node.x < -MAX_COORD or vd_raw_node.x > MAX_COORD or vd_raw_node.y < -MAX_COORD or vd_raw_node.y > MAX_COORD then
                        set vd_issues to push(vd_issues, "node " + vd_raw_id + " is outside the supported coordinate range")
                    end
                end
                if is_finite_number(vd_raw_node.width) is yes and is_finite_number(vd_raw_node.height) is yes then
                    if vd_raw_node.width < MIN_NODE_WIDTH or vd_raw_node.height < NODE_HEIGHT then
                        set vd_issues to push(vd_issues, "node " + vd_raw_id + " is smaller than the minimum box size")
                    end
                    if vd_raw_node.width > MAX_NODE_DIMENSION or vd_raw_node.height > MAX_NODE_DIMENSION then
                        set vd_issues to push(vd_issues, "node " + vd_raw_id + " is larger than the maximum box size")
                    end
                end
            end
        end
        // Validate ids/labels and canonical duplicate ids directly against
        // raw records so normalized-out entries are still reported.
        set vd_seen to collections.defaultdict(0)
        for each vd_raw_node in vd_raw_nodes
            if is_record(vd_raw_node) then
                set vd_node to vc_node_record(vd_raw_node)
                if vd_node is not nothing then
                    set vd_node_id to warning_token(vc_text_field(vd_raw_node.id))
                    if is_valid_id_text(vc_text_field(vd_raw_node.id)) is no then
                        set vd_issues to push(vd_issues, "node " + vd_node_id + " has an invalid id")
                    end
                    if sanitize_label(vc_text_field(vd_raw_node.label)) is "" then
                        set vd_issues to push(vd_issues, "node " + vd_node_id + " has an empty label")
                    end
                    if vd_node.id is not "" then
                        set vd_slot to collections.get(vd_seen, vd_node.id)
                        if vd_slot.value > 0 then
                            set vd_issues to push(vd_issues, "duplicate node id " + vd_node.id)
                        end
                        set vd_seen to collections.put(vd_slot.dict, vd_node.id, vd_slot.value + 1)
                    end
                end
            end
        end
        set vd_edges_seen to collections.defaultdict(0)
        for each vd_raw_edge in vd_raw_edges
            if is_record(vd_raw_edge) then
                set vd_edge to vc_edge_record(vd_raw_edge)
                if vd_edge is not nothing then
                    set vd_raw_edge_id to vc_text_field(vd_raw_edge.id)
                    set vd_edge_id to warning_token(vd_raw_edge_id)
                    if is_valid_id_text(vd_raw_edge_id) is no then
                        set vd_issues to push(vd_issues, "edge " + vd_edge_id + " has an invalid id")
                    end
                    if vd_edge.id is not "" then
                        set vd_edge_slot to collections.get(vd_edges_seen, vd_edge.id)
                        if vd_edge_slot.value > 0 then
                            set vd_issues to push(vd_issues, "duplicate edge id " + vd_edge.id)
                        end
                        set vd_edges_seen to collections.put(vd_edge_slot.dict, vd_edge.id, vd_edge_slot.value + 1)
                    end
                    set vd_raw_source to vc_text_field(vd_raw_edge.source)
                    set vd_raw_target to vc_text_field(vd_raw_edge.target)
                    if trim(vd_raw_source) is "" or trim(vd_raw_target) is "" then
                        set vd_issues to push(vd_issues, "edge " + vd_edge_id + " has an empty endpoint")
                    else
                        if is_valid_id_text(vd_raw_source) is no then
                            set vd_issues to push(vd_issues, "edge " + vd_edge_id + " has an invalid source id")
                        end
                        if is_valid_id_text(vd_raw_target) is no then
                            set vd_issues to push(vd_issues, "edge " + vd_edge_id + " has an invalid target id")
                        end
                    end
                    if vd_edge.source is "" or collections.get(vd_seen, vd_edge.source).value is 0 then
                        set vd_issues to push(vd_issues, "edge " + vd_edge_id + " has unknown source " + vd_edge.source)
                    end
                    if vd_edge.target is "" or collections.get(vd_seen, vd_edge.target).value is 0 then
                        set vd_issues to push(vd_issues, "edge " + vd_edge_id + " has unknown target " + vd_edge.target)
                    end
                end
            end
        end
        give back vd_issues
    end

    to stats_document(doc)
        set doc to vc_as_document(doc)
        set sd_bounds to canvas_bounds(doc)
        set sd_lines to [
            "title: " + doc.title,
            "nodes: " + to_text(length(doc.nodes)),
            "edges: " + to_text(length(doc.edges)),
            "canvas: " + to_text(sd_bounds.width) + "x" + to_text(sd_bounds.height)
        ]
        if length(doc.nodes) > 0 then
            set sd_self_loops to 0
            for each sd_edge in doc.edges
                if sd_edge.source is sd_edge.target then
                    set sd_self_loops to sd_self_loops + 1
                end
            end
            set sd_lines to push(sd_lines, "self-loops: " + to_text(sd_self_loops))
        end
        give back text.join(sd_lines, "\n")
    end

    // ---- deterministic fingerprints and document comparison -------------
    to digest_hex8(value)
        set dh_number to to_int_or(value, 0)
        if dh_number < 0 then
            set dh_number to 0
        end
        set dh_digits to "0123456789abcdef"
        set dh_out to ""
        set dh_i to 0
        while dh_i < 8
            set dh_digit to dh_number % 16
            set dh_out to text.slice(dh_digits, dh_digit, 1) + dh_out
            set dh_number to floor(dh_number / 16)
            set dh_i to dh_i + 1
        end
        give back dh_out
    end

    // Domain-separated SHA-256 over the serialized document. The explicit
    // prefix keeps vector_canvas digests from colliding with hashes of the
    // bare document text used elsewhere.
    to digest_text(value)
        give back lowercase(hash.sha256("vector_canvas:digest:v1:" + to_text(value)))
    end

    to document_digest(doc)
        give back "vc-" + digest_text(serialize(doc))
    end

    to edge_signature(edge)
        if not is_record(edge) then
            give back ""
        end
        set es_source to vc_text_field(edge.source)
        set es_target to vc_text_field(edge.target)
        set es_label to vc_text_field(edge.label)
        if es_label is not "" then
            set es_label to " [" + es_label + "]"
        end
        give back es_source + " -> " + es_target + es_label
    end

    to diff_documents(left, right)
        set left to vc_as_document(left)
        set right to vc_as_document(right)
        set dd_lines to []
        set dd_added_nodes to 0
        set dd_removed_nodes to 0
        set dd_changed_nodes to 0
        set dd_added_edges to 0
        set dd_removed_edges to 0
        if left.title is not right.title then
            set dd_lines to push(dd_lines, "title ~ " + left.title + " -> " + right.title)
        end
        set dd_left_map to node_map(left)
        set dd_right_map to node_map(right)
        for each dd_ln in left.nodes
            set dd_rn to node_from_map(dd_right_map, dd_ln.id)
            if dd_rn is nothing then
                set dd_removed_nodes to dd_removed_nodes + 1
                set dd_lines to push(dd_lines, "node - " + dd_ln.id + " " + dd_ln.label)
            else
                set dd_mark to no
                if dd_ln.label is not dd_rn.label then
                    set dd_mark to yes
                    set dd_lines to push(dd_lines, "node ~ " + dd_ln.id + " label: " + dd_ln.label + " -> " + dd_rn.label)
                end
                if dd_ln.x is not dd_rn.x or dd_ln.y is not dd_rn.y then
                    set dd_mark to yes
                    set dd_lines to push(dd_lines, "node ~ " + dd_ln.id + " position: " + to_text(dd_ln.x) + "," + to_text(dd_ln.y) + " -> " + to_text(dd_rn.x) + "," + to_text(dd_rn.y))
                end
                if dd_ln.width is not dd_rn.width or dd_ln.height is not dd_rn.height then
                    set dd_mark to yes
                    set dd_lines to push(dd_lines, "node ~ " + dd_ln.id + " size: " + to_text(dd_ln.width) + "x" + to_text(dd_ln.height) + " -> " + to_text(dd_rn.width) + "x" + to_text(dd_rn.height))
                end
                if dd_mark is yes then
                    set dd_changed_nodes to dd_changed_nodes + 1
                end
            end
        end
        for each dd_rn in right.nodes
            if node_from_map(dd_left_map, dd_rn.id) is nothing then
                set dd_added_nodes to dd_added_nodes + 1
                set dd_lines to push(dd_lines, "node + " + dd_rn.id + " " + dd_rn.label)
            end
        end
        set dd_right_counts to collections.defaultdict(0)
        for each dd_re in right.edges
            set dd_sig to edge_signature(dd_re)
            set dd_slot to collections.get(dd_right_counts, dd_sig)
            set dd_right_counts to collections.put(dd_slot.dict, dd_sig, dd_slot.value + 1)
        end
        for each dd_le in left.edges
            set dd_sig to edge_signature(dd_le)
            set dd_slot to collections.get(dd_right_counts, dd_sig)
            if dd_slot.value > 0 then
                set dd_right_counts to collections.put(dd_slot.dict, dd_sig, dd_slot.value - 1)
            else
                set dd_removed_edges to dd_removed_edges + 1
                set dd_lines to push(dd_lines, "edge - " + dd_sig)
            end
        end
        set dd_left_counts to collections.defaultdict(0)
        for each dd_le in left.edges
            set dd_sig to edge_signature(dd_le)
            set dd_slot to collections.get(dd_left_counts, dd_sig)
            set dd_left_counts to collections.put(dd_slot.dict, dd_sig, dd_slot.value + 1)
        end
        for each dd_re in right.edges
            set dd_sig to edge_signature(dd_re)
            set dd_slot to collections.get(dd_left_counts, dd_sig)
            if dd_slot.value > 0 then
                set dd_left_counts to collections.put(dd_slot.dict, dd_sig, dd_slot.value - 1)
            else
                set dd_added_edges to dd_added_edges + 1
                set dd_lines to push(dd_lines, "edge + " + dd_sig)
            end
        end
        give back {
            ok: yes,
            lines: dd_lines,
            changes: length(dd_lines),
            added_nodes: dd_added_nodes,
            removed_nodes: dd_removed_nodes,
            changed_nodes: dd_changed_nodes,
            added_edges: dd_added_edges,
            removed_edges: dd_removed_edges
        }
    end

    // ---- file helpers ----------------------------------------------------
    to vc_is_blank_text(value)
        if not is_text(value) then
            give back yes
        end
        give back trim(value) is ""
    end

    to vc_path_is_directory(value)
        if not is_text(value) then
            give back no
        end
        if files.exists(value) is no then
            give back no
        end
        try
            path.list(value)
            give back yes
        catch error
            give back no
        end
    end

    to vc_path_is_special_device(value)
        if not is_text(value) then
            give back no
        end
        set vc_resolved to to_text(path.normalize(value))
        try
            set vc_resolved to to_text(path.resolve(value))
        catch error
            set vc_resolved to to_text(path.normalize(value))
        end
        if vc_resolved is "/dev" or starts_with(vc_resolved, "/dev/") then
            give back yes
        end
        if vc_resolved is "/proc" or starts_with(vc_resolved, "/proc/") then
            give back yes
        end
        if vc_resolved is "/sys" or starts_with(vc_resolved, "/sys/") then
            give back yes
        end
        give back no
    end

    to vc_same_path(left, right)
        if not is_text(left) or not is_text(right) then
            give back no
        end
        set vs_left to to_text(path.normalize(left))
        set vs_right to to_text(path.normalize(right))
        try
            set vs_left to to_text(path.resolve(left))
            set vs_right to to_text(path.resolve(right))
        catch error
            set vs_left to to_text(path.normalize(left))
            set vs_right to to_text(path.normalize(right))
        end
        give back vs_left is vs_right
    end

    to vc_realpath_safe(value)
        if not is_text(value) or value is "" then
            give back ""
        end
        try
            give back to_text(path.realpath(value))
        catch rp_error
            give back ""
        end
    end

    to vc_real_parent_safe(value)
        if not is_text(value) or value is "" then
            give back ""
        end
        set vrp_raw to path.parent(value)
        if vrp_raw is nothing then
            give back vc_realpath_safe(".")
        end
        set vrp_parent to to_text(vrp_raw)
        if vrp_parent is "" then
            set vrp_parent to "."
        end
        give back vc_realpath_safe(vrp_parent)
    end

    to vc_path_lstat_safe(value)
        if not is_text(value) or value is "" then
            give back nothing
        end
        try
            set vls_stat to path.lstat(value)
            if is_record(vls_stat) then
                give back vls_stat
            end
        catch vls_error
            give back nothing
        end
        give back nothing
    end

    to vc_stat_is_regular(stat)
        if not is_record(stat) then
            give back no
        end
        if stat.is_symlink is yes or stat.kind is "symlink" then
            give back no
        end
        if stat.kind is not "file" then
            give back no
        end
        give back yes
    end

    to vc_path_appears_symlink(value)
        set vas_stat to vc_path_lstat_safe(value)
        if vas_stat is nothing then
            give back no
        end
        if vas_stat.is_symlink is yes or vas_stat.kind is "symlink" then
            give back yes
        end
        give back no
    end

    to vc_path_has_unsafe_ancestor(value)
        if not is_text(value) or value is "" then
            give back no
        end
        set vha_current to value
        set vha_steps to 0
        while vha_steps < 4097
            set vha_steps to vha_steps + 1
            set vha_parent_raw to path.parent(vha_current)
            if vha_parent_raw is nothing then
                give back no
            end
            set vha_parent to to_text(vha_parent_raw)
            if vha_parent is "" or vha_parent is "." or vha_parent is vha_current then
                give back no
            end
            set vha_stat to vc_path_lstat_safe(vha_parent)
            if vha_stat is not nothing then
                if vha_stat.is_symlink is yes or vha_stat.kind is "symlink" then
                    give back yes
                end
                if is_text(vha_stat.kind) and vha_stat.kind is not "directory" then
                    give back yes
                end
            end
            if vha_parent is "/" then
                give back no
            end
            set vha_current to vha_parent
        end
        give back yes
    end

    // Inner read primitive with an optional deterministic test hook that can
    // swap the path after its initial lstat (probe_path/probe_replacement).
    to vc_read_text_status_probe(value, probe_path, probe_replacement)
        if not is_text(value) or value is "" then
            give back {ok: no, text: "", message: "path is not valid text"}
        end
        if vc_path_has_unsafe_ancestor(value) is yes then
            give back {ok: no, text: "", message: "refusing to read through a symlinked ancestor: " + value}
        end
        set vrt_stat to vc_path_lstat_safe(value)
        if vrt_stat is nothing then
            give back {ok: no, text: "", message: "file does not exist or cannot be inspected: " + value}
        end
        if vrt_stat.is_symlink is yes or vrt_stat.kind is "symlink" then
            give back {ok: no, text: "", message: "refusing to read symbolic link: " + value}
        end
        if vc_stat_is_regular(vrt_stat) is no then
            give back {ok: no, text: "", message: "path is not a regular file: " + value}
        end
        if not is_number(vrt_stat.size) or vrt_stat.size < 0 then
            give back {ok: no, text: "", message: "file size is unavailable: " + value}
        end
        if vrt_stat.size > MAX_FILE_BYTES then
            give back {ok: no, text: "", message: "file exceeds " + to_text(MAX_FILE_BYTES) + " bytes: " + value}
        end
        set vrt_real to vc_realpath_safe(value)
        if vrt_real is "" then
            give back {ok: no, text: "", message: "cannot resolve path safely: " + value}
        end
        if is_text(probe_path) and probe_path is not "" and is_text(probe_replacement) and probe_replacement is not "" then
            try
                files.rename(probe_replacement, probe_path)
            catch vrt_hook_error
            end
        end
        set vrt_text to ""
        try
            set vrt_text to files.read(value)
        catch error of Error problem
            give back {ok: no, text: "", message: to_text(problem.message)}
        end
        if length(bytes.from_text(vrt_text)) > MAX_FILE_BYTES then
            give back {ok: no, text: "", message: "file exceeds " + to_text(MAX_FILE_BYTES) + " bytes: " + value}
        end
        if vc_path_has_unsafe_ancestor(value) is yes then
            give back {ok: no, text: "", message: "path became unsafe while being read: " + value}
        end
        set vrt_stat_after to vc_path_lstat_safe(value)
        if vc_stat_is_regular(vrt_stat_after) is no then
            give back {ok: no, text: "", message: "path is no longer a regular file: " + value}
        end
        if is_number(vrt_stat_after.size) and is_number(vrt_stat.size) and vrt_stat_after.size is not vrt_stat.size then
            give back {ok: no, text: "", message: "file changed while being read: " + value}
        end
        if is_number(vrt_stat_after.size) and vrt_stat_after.size > MAX_FILE_BYTES then
            give back {ok: no, text: "", message: "file exceeds " + to_text(MAX_FILE_BYTES) + " bytes: " + value}
        end
        if vc_realpath_safe(value) is not vrt_real then
            give back {ok: no, text: "", message: "path changed while being read: " + value}
        end
        give back {ok: yes, text: vrt_text, message: ""}
    end

    to vc_read_text_status(value)
        give back vc_read_text_status_probe(value, "", "")
    end

    to vc_remove_quiet(value)
        if not is_text(value) then
            give back nothing
        end
        if trim(value) is "" then
            give back nothing
        end
        if vc_path_lstat_safe(value) is nothing then
            give back nothing
        end
        if vc_path_appears_symlink(value) is yes or vc_path_has_unsafe_ancestor(value) is yes then
            give back nothing
        end
        set vrq_stat to vc_path_lstat_safe(value)
        if vc_stat_is_regular(vrq_stat) is no then
            give back nothing
        end
        try
            files.delete(value)
        catch error
            give back nothing
        end
        give back nothing
    end

    to vc_proc_root(root)
        set vc_clean to "/proc"
        if is_text(root) then
            set vc_clean to trim(root)
            if vc_clean is "" then
                set vc_clean to "/proc"
            end
        end
        while length(vc_clean) > 1 and text.ends_with(vc_clean, "/")
            set vc_clean to text.slice(vc_clean, 0, length(vc_clean) - 1)
        end
        give back vc_clean
    end

    to vc_proc_file(root, name)
        set vc_base to vc_proc_root(root)
        set vc_name to to_text(name)
        if vc_base is "/" then
            give back "/" + vc_name
        end
        give back vc_base + "/" + vc_name
    end

    to current_pid()
        set cp_text to ""
        try
            set cp_text to files.read(vc_proc_file("/proc", "self/stat"))
        catch cp_error
            give back 0
        end
        set cp_words to filter(text.split(cp_text, " "), is_not_empty)
        if length(cp_words) > 0 then
            set cp_pid to to_int_or(cp_words[0], 0)
            if cp_pid > 0 then
                give back cp_pid
            end
        end
        give back 0
    end

    to pid_alive(pid, root)
        set pa_number to to_int_or(pid, 0)
        if pa_number <= 0 then
            give back no
        end
        give back files.exists(vc_proc_file(root, to_text(pa_number)))
    end

    to unique_temp_path(value, suffix)
        if not is_text(value) or vc_is_blank_text(value) or not is_text(suffix) then
            give back nothing
        end
        set utp_now to time.now()
        set utp_pid to current_pid()
        set utp_base to value + suffix + "." + to_text(utp_pid) + "." + to_text(utp_now.seconds) + "." + to_text(utp_now.nanoseconds)
        set utp_candidate to utp_base
        set utp_attempt to 0
        while (files.exists(utp_candidate) or vc_path_lstat_safe(utp_candidate) is not nothing) and utp_attempt < 100
            set utp_attempt to utp_attempt + 1
            set utp_candidate to utp_base + "-" + to_text(utp_attempt)
        end
        if files.exists(utp_candidate) or vc_path_lstat_safe(utp_candidate) is not nothing then
            give back nothing
        end
        give back utp_candidate
    end

    to vc_parent_of(value)
        set vpo_raw to path.parent(to_text(value))
        if vpo_raw is nothing then
            give back "."
        end
        set vpo_parent to to_text(vpo_raw)
        if vpo_parent is "" then
            give back "."
        end
        give back vpo_parent
    end

    // Inner atomic-write primitive with an optional deterministic test hook
    // that can swap the destination parent directory before the final rename.
    to write_text_atomic_probe(value, body, hook_stage, hook_parent, hook_hold, hook_link)
        if vc_is_blank_text(value) then
            give back {ok: no, error: "no diagram path given"}
        end
        set wta_body to to_text(body)
        if length(bytes.from_text(wta_body)) > MAX_FILE_BYTES then
            give back {ok: no, error: "cannot write " + to_text(value) + ": content is too large"}
        end
        set wta_dest_stat to vc_path_lstat_safe(value)
        if wta_dest_stat is not nothing then
            if wta_dest_stat.is_symlink is yes or wta_dest_stat.kind is "symlink" then
                give back {ok: no, error: "cannot write " + to_text(value) + ": path is a symbolic link"}
            end
            if is_text(wta_dest_stat.kind) and wta_dest_stat.kind is "directory" then
                give back {ok: no, error: "cannot write " + to_text(value) + ": path is a directory"}
            end
            if vc_stat_is_regular(wta_dest_stat) is no then
                give back {ok: no, error: "cannot write " + to_text(value) + ": path is not a regular file"}
            end
        end
        set wta_parent to vc_parent_of(value)
        set wta_parent_stat to vc_path_lstat_safe(wta_parent)
        if wta_parent_stat is not nothing then
            if wta_parent_stat.is_symlink is yes or wta_parent_stat.kind is "symlink" then
                give back {ok: no, error: "cannot write " + to_text(value) + ": parent is a symbolic link"}
            end
            if is_text(wta_parent_stat.kind) and wta_parent_stat.kind is not "directory" then
                give back {ok: no, error: "cannot write " + to_text(value) + ": parent is not a directory"}
            end
        end
        if vc_path_has_unsafe_ancestor(value) is yes then
            give back {ok: no, error: "cannot write " + to_text(value) + ": path has a symlinked ancestor"}
        end
        set wta_parent_real to vc_real_parent_safe(value)
        if wta_parent_real is "" then
            give back {ok: no, error: "cannot write " + to_text(value) + ": parent directory is unavailable"}
        end
        set wta_base_temp to unique_temp_path(value, ".tmp")
        if wta_base_temp is nothing then
            give back {ok: no, error: "cannot write " + to_text(value) + ": no unique temporary path available"}
        end
        set wta_created to no
        set wta_temporary to wta_base_temp
        set wta_attempt to 0
        set wta_create_message to ""
        while wta_attempt < 8 and wta_created is no
            if wta_attempt > 0 then
                set wta_temporary to wta_base_temp + "-r" + to_text(wta_attempt)
            end
            if vc_path_lstat_safe(wta_temporary) is nothing then
                try
                    if files.create_exclusive(wta_temporary, wta_body) is yes then
                        set wta_created to yes
                    end
                catch error of Error problem
                    set wta_create_message to to_text(problem.message)
                end
            end
            set wta_attempt to wta_attempt + 1
        end
        if wta_created is no then
            set wta_reason to "temporary path is not available"
            if wta_create_message is not "" then
                set wta_reason to wta_create_message
            end
            give back {ok: no, error: "cannot write " + to_text(value) + ": " + wta_reason}
        end
        if vc_real_parent_safe(wta_temporary) is not wta_parent_real then
            vc_remove_quiet(wta_temporary)
            give back {ok: no, error: "cannot write " + to_text(value) + ": parent directory changed during write"}
        end
        set wta_temp_stat to vc_path_lstat_safe(wta_temporary)
        if vc_stat_is_regular(wta_temp_stat) is no then
            vc_remove_quiet(wta_temporary)
            give back {ok: no, error: "cannot write " + to_text(value) + ": temporary path is not a regular file"}
        end
        set wta_staged to ""
        try
            set wta_staged to files.read(wta_temporary)
        catch error of Error problem
            vc_remove_quiet(wta_temporary)
            give back {ok: no, error: "cannot write " + to_text(value) + ": cannot verify temporary file: " + to_text(problem.message)}
        end
        if wta_staged is not wta_body then
            vc_remove_quiet(wta_temporary)
            give back {ok: no, error: "cannot write " + to_text(value) + ": staged content verification failed"}
        end
        if is_text(hook_stage) and hook_stage is "before-rename" and is_text(hook_parent) and hook_parent is not "" then
            try
                if is_text(hook_hold) and hook_hold is not "" then
                    files.rename(hook_parent, hook_hold)
                end
                if is_text(hook_link) and hook_link is not "" then
                    files.rename(hook_link, hook_parent)
                end
            catch wta_hook_error
            end
        end
        set wta_dest_recheck to vc_path_lstat_safe(value)
        if wta_dest_recheck is not nothing then
            if vc_stat_is_regular(wta_dest_recheck) is no then
                vc_remove_quiet(wta_temporary)
                give back {ok: no, error: "cannot write " + to_text(value) + ": destination became non-regular"}
            end
        end
        if vc_path_has_unsafe_ancestor(value) is yes then
            vc_remove_quiet(wta_temporary)
            give back {ok: no, error: "cannot write " + to_text(value) + ": path became unsafe before rename"}
        end
        set wta_parent_recheck to vc_real_parent_safe(value)
        if wta_parent_recheck is not wta_parent_real then
            vc_remove_quiet(wta_temporary)
            give back {ok: no, error: "cannot write " + to_text(value) + ": parent directory changed before rename"}
        end
        if vc_real_parent_safe(wta_temporary) is not wta_parent_real then
            vc_remove_quiet(wta_temporary)
            give back {ok: no, error: "cannot write " + to_text(value) + ": temporary path left its parent directory"}
        end
        try
            files.rename(wta_temporary, value)
        catch error of Error problem
            vc_remove_quiet(wta_temporary)
            give back {ok: no, error: "cannot write " + to_text(value) + ": " + to_text(problem.message)}
        end
        if vc_path_has_unsafe_ancestor(value) is yes then
            give back {ok: no, error: "cannot write " + to_text(value) + ": parent became unsafe after rename"}
        end
        if vc_real_parent_safe(value) is not wta_parent_real then
            give back {ok: no, error: "cannot write " + to_text(value) + ": parent directory changed during rename"}
        end
        set wta_final_stat to vc_path_lstat_safe(value)
        if vc_stat_is_regular(wta_final_stat) is no then
            give back {ok: no, error: "cannot write " + to_text(value) + ": destination is not a regular file after rename"}
        end
        set wta_final_text to ""
        try
            set wta_final_text to files.read(value)
        catch error of Error problem
            give back {ok: no, error: "cannot write " + to_text(value) + ": cannot verify written file: " + to_text(problem.message)}
        end
        if wta_final_text is not wta_body then
            give back {ok: no, error: "cannot write " + to_text(value) + ": written file verification failed"}
        end
        if vc_real_parent_safe(value) is not wta_parent_real then
            give back {ok: no, error: "cannot write " + to_text(value) + ": parent directory changed after verification"}
        end
        give back {ok: yes, error: ""}
    end

    to write_text_atomic(value, body)
        give back write_text_atomic_probe(value, body, "", "", "", "")
    end

    // Create a brand-new file exclusively (O_EXCL) after path-safety checks.
    // Used for snapshots so concurrent creators never overwrite each other.
    to vc_write_text_exclusive(value, body)
        if vc_is_blank_text(value) then
            give back {ok: no, error: "no path given", conflict: no}
        end
        set wte_body to to_text(body)
        if length(bytes.from_text(wte_body)) > MAX_FILE_BYTES then
            give back {ok: no, error: "cannot write " + to_text(value) + ": content is too large", conflict: no}
        end
        if vc_path_lstat_safe(value) is not nothing or files.exists(value) is yes then
            give back {ok: no, error: "cannot write " + to_text(value) + ": path already exists", conflict: yes}
        end
        set wte_parent to vc_parent_of(value)
        set wte_parent_stat to vc_path_lstat_safe(wte_parent)
        if wte_parent_stat is not nothing then
            if wte_parent_stat.is_symlink is yes or wte_parent_stat.kind is "symlink" then
                give back {ok: no, error: "cannot write " + to_text(value) + ": parent is a symbolic link", conflict: no}
            end
            if is_text(wte_parent_stat.kind) and wte_parent_stat.kind is not "directory" then
                give back {ok: no, error: "cannot write " + to_text(value) + ": parent is not a directory", conflict: no}
            end
        end
        if vc_path_has_unsafe_ancestor(value) is yes then
            give back {ok: no, error: "cannot write " + to_text(value) + ": path has a symlinked ancestor", conflict: no}
        end
        set wte_parent_real to vc_real_parent_safe(value)
        if wte_parent_real is "" then
            give back {ok: no, error: "cannot write " + to_text(value) + ": parent directory is unavailable", conflict: no}
        end
        set wte_created to no
        set wte_message to ""
        try
            if files.create_exclusive(value, wte_body) is yes then
                set wte_created to yes
            end
        catch error of Error problem
            set wte_message to to_text(problem.message)
        end
        if wte_created is no then
            set wte_reason to "cannot create file exclusively"
            if wte_message is not "" then
                set wte_reason to wte_message
            end
            give back {ok: no, error: "cannot write " + to_text(value) + ": " + wte_reason, conflict: yes}
        end
        if vc_path_has_unsafe_ancestor(value) is yes or vc_real_parent_safe(value) is not wte_parent_real then
            vc_remove_quiet(value)
            give back {ok: no, error: "cannot write " + to_text(value) + ": parent directory changed during create", conflict: no}
        end
        set wte_stat to vc_path_lstat_safe(value)
        if vc_stat_is_regular(wte_stat) is no then
            vc_remove_quiet(value)
            give back {ok: no, error: "cannot write " + to_text(value) + ": created path is not a regular file", conflict: no}
        end
        set wte_read to ""
        try
            set wte_read to files.read(value)
        catch error of Error problem
            vc_remove_quiet(value)
            give back {ok: no, error: "cannot write " + to_text(value) + ": cannot verify created file: " + to_text(problem.message), conflict: no}
        end
        if wte_read is not wte_body then
            vc_remove_quiet(value)
            give back {ok: no, error: "cannot write " + to_text(value) + ": created file verification failed", conflict: no}
        end
        give back {ok: yes, error: "", conflict: no}
    end

    to load_document(f48_path)
        if vc_is_blank_text(f48_path) then
            give back {ok: no, kind: "missing", doc: new_document("Untitled"), error: "No such file: " + to_text(f48_path), warnings: []}
        end
        if files.exists(f48_path) is no then
            give back {ok: no, kind: "missing", doc: new_document("Untitled"), error: "No such file: " + to_text(f48_path), warnings: []}
        end
        if vc_path_is_directory(f48_path) is yes then
            give back {ok: no, kind: "io", doc: new_document("Untitled"), error: "Cannot read diagram: path is a directory", warnings: []}
        end
        if vc_path_is_special_device(f48_path) is yes then
            give back {ok: no, kind: "io", doc: new_document("Untitled"), error: "Cannot read diagram: path is not a regular file", warnings: []}
        end
        set f48_read to vc_read_text_status(f48_path)
        if f48_read.ok is no then
            give back {ok: no, kind: "io", doc: new_document("Untitled"), error: "Cannot read diagram: " + f48_read.message, warnings: []}
        end
        set f48_report to parse_report(f48_read.text)
        if f48_report.recognized is 0 and f48_report.content > 0 then
            give back {ok: no, kind: "parse", doc: new_document("Untitled"), error: "Cannot read diagram: no valid title, node, or edge lines", warnings: f48_report.warnings}
        end
        give back {ok: yes, kind: "", doc: f48_report.doc, error: "", warnings: f48_report.warnings}
    end

    to save_document(f49_path, f49_doc)
        give back write_text_atomic(f49_path, serialize(f49_doc))
    end

    to backup_document(path)
        if vc_is_blank_text(path) then
            give back {ok: no, path: "", error: "no diagram path given"}
        end
        if files.exists(path) is no then
            give back {ok: yes, path: "", error: ""}
        end
        if vc_path_is_directory(path) is yes then
            give back {ok: no, path: "", error: "cannot back up diagram: path is a directory"}
        end
        if vc_path_is_special_device(path) is yes then
            give back {ok: no, path: "", error: "cannot back up diagram: path is not a regular file"}
        end
        set bd_read to vc_read_text_status(path)
        if bd_read.ok is no then
            give back {ok: no, path: "", error: "cannot back up diagram: " + bd_read.message}
        end
        set bd_report to parse_report(bd_read.text)
        if vc_report_is_blank(bd_report) is yes then
            give back {ok: no, path: "", error: "cannot back up diagram: existing file is not a valid diagram"}
        end
        set bd_destination to path + BACKUP_SUFFIX
        set bd_written to write_text_atomic(bd_destination, bd_read.text)
        if bd_written.ok is no then
            give back {ok: no, path: "", error: bd_written.error}
        end
        give back {ok: yes, path: bd_destination, error: ""}
    end

    to save_document_with_backup(path, doc)
        set sdb_backup to backup_document(path)
        if sdb_backup.ok is no then
            give back {ok: no, error: sdb_backup.error, backup: ""}
        end
        set sdb_saved to save_document(path, doc)
        if sdb_saved.ok is no then
            give back {ok: no, error: sdb_saved.error, backup: sdb_backup.path}
        end
        give back {ok: yes, error: "", backup: sdb_backup.path}
    end

    // ---- versioned snapshots and orphan cleanup -------------------------
    to copy_document(source, destination)
        if vc_is_blank_text(source) then
            give back {ok: no, error: "no source diagram path given", warnings: []}
        end
        if vc_is_blank_text(destination) then
            give back {ok: no, error: "no destination diagram path given", warnings: []}
        end
        if vc_same_path(source, destination) is yes then
            give back {ok: no, error: "source and destination are the same path", warnings: []}
        end
        set cpy_loaded to load_document(source)
        if cpy_loaded.ok is no then
            give back {ok: no, error: cpy_loaded.error, warnings: cpy_loaded.warnings}
        end
        set cpy_saved to save_document(destination, cpy_loaded.doc)
        if cpy_saved.ok is no then
            give back {ok: no, error: cpy_saved.error, warnings: cpy_loaded.warnings}
        end
        give back {ok: yes, error: "", warnings: cpy_loaded.warnings}
    end

    to snapshot_stamp()
        set sst_now to time.now()
        give back to_text(sst_now.seconds) + "-" + text.pad(to_text(sst_now.nanoseconds), 9, "0")
    end

    to snapshot_prefix(value)
        give back path.filename(to_text(value)) + SNAPSHOT_SUFFIX
    end

    to vc_join_child(parent, name)
        set jc_parent to to_text(parent)
        set jc_name to to_text(name)
        if jc_parent is "" or jc_parent is "." then
            give back jc_name
        end
        if text.ends_with(jc_parent, "/") then
            give back jc_parent + jc_name
        end
        give back jc_parent + "/" + jc_name
    end

    to snapshot_parent(value)
        set spn_raw to path.parent(to_text(value))
        if spn_raw is nothing then
            give back "."
        end
        set spn_parent to to_text(spn_raw)
        if spn_parent is "" then
            give back "."
        end
        give back spn_parent
    end

    to list_snapshots(value)
        set lsn_base to snapshot_prefix(value)
        set lsn_parent to snapshot_parent(value)
        set lsn_out to []
        set lsn_names to []
        try
            set lsn_names to path.list(lsn_parent)
        catch lsn_list_error
            set lsn_names to []
        end
        set lsn_entries to []
        for each lsn_name in lsn_names
            if starts_with(lsn_name, lsn_base) then
                set lsn_rest to text.slice(lsn_name, length(lsn_base), length(lsn_name) - length(lsn_base))
                if regex.is_match(lsn_rest, "^[0-9]{1,15}-[0-9]{1,12}(-[0-9]{1,9})?$") then
                    set lsn_parts to text.split(lsn_rest, "-")
                    set lsn_seconds to to_int_or(lsn_parts[0], 0)
                    set lsn_nanos to to_int_or(lsn_parts[1], 0)
                    set lsn_attempt to 0
                    if length(lsn_parts) > 2 then
                        set lsn_attempt to to_int_or(lsn_parts[2], 0)
                    end
                    set lsn_entry_path to vc_join_child(lsn_parent, lsn_name)
                    if vc_stat_is_regular(vc_path_lstat_safe(lsn_entry_path)) is yes then
                        set lsn_sort_key to pad_left_text(lsn_seconds, 15, "0") + "-" + pad_left_text(lsn_nanos, 12, "0") + "-" + pad_left_text(lsn_attempt, 9, "0")
                        set lsn_entries to push(lsn_entries, {
                            path: lsn_entry_path,
                            rest: lsn_rest,
                            seconds: lsn_seconds,
                            nanos: lsn_nanos,
                            attempt: lsn_attempt,
                            sort_key: lsn_sort_key
                        })
                    end
                end
            end
        end
        set lsn_sorted to sort(lsn_entries, "sort_key")
        if length(lsn_sorted) > MAX_SNAPSHOT_SCAN then
            set lsn_sorted to skip(lsn_sorted, length(lsn_sorted) - MAX_SNAPSHOT_SCAN)
        end
        for each lsn_entry in lsn_sorted
            set lsn_out to push(lsn_out, lsn_entry.path)
        end
        give back lsn_out
    end

    to unique_snapshot_path(value)
        if vc_is_blank_text(value) then
            give back ""
        end
        set usn_now to time.now()
        set usn_seconds to to_int_or(usn_now.seconds, 0)
        set usn_nanos to to_int_or(usn_now.nanoseconds, 0)
        if usn_nanos < 0 then
            set usn_nanos to 0
        end
        if usn_nanos > 999999999 then
            set usn_nanos to usn_nanos % 1000000000
        end
        set usn_attempt to 0
        set usn_existing to list_snapshots(value)
        if length(usn_existing) > 0 then
            set usn_last to usn_existing[length(usn_existing) - 1]
            set usn_base_prefix to snapshot_prefix(value)
            set usn_last_name to to_text(path.filename(usn_last))
            if starts_with(usn_last_name, usn_base_prefix) then
                set usn_last_rest to text.slice(usn_last_name, length(usn_base_prefix), length(usn_last_name) - length(usn_base_prefix))
                set usn_last_parts to text.split(usn_last_rest, "-")
                if length(usn_last_parts) >= 2 then
                    set usn_last_seconds to to_int_or(usn_last_parts[0], 0)
                    set usn_last_nanos to to_int_or(usn_last_parts[1], 0)
                    set usn_last_attempt to 0
                    if length(usn_last_parts) > 2 then
                        set usn_last_attempt to to_int_or(usn_last_parts[2], 0)
                    end
                    set usn_older_or_equal to no
                    if usn_seconds < usn_last_seconds then
                        set usn_older_or_equal to yes
                    else if usn_seconds is usn_last_seconds and usn_nanos < usn_last_nanos then
                        set usn_older_or_equal to yes
                    else if usn_seconds is usn_last_seconds and usn_nanos is usn_last_nanos and usn_attempt <= usn_last_attempt then
                        set usn_older_or_equal to yes
                    end
                    if usn_older_or_equal is yes then
                        set usn_seconds to usn_last_seconds
                        set usn_nanos to usn_last_nanos
                        set usn_attempt to usn_last_attempt + 1
                    end
                end
            end
        end
        set usn_stamp to to_text(usn_seconds) + "-" + text.pad(to_text(usn_nanos), 9, "0")
        set usn_base to to_text(value) + SNAPSHOT_SUFFIX + usn_stamp
        set usn_candidate to usn_base
        if usn_attempt > 0 then
            set usn_candidate to usn_base + "-" + to_text(usn_attempt)
        end
        while vc_path_lstat_safe(usn_candidate) is not nothing and usn_attempt < 100
            set usn_attempt to usn_attempt + 1
            set usn_candidate to usn_base + "-" + to_text(usn_attempt)
        end
        if vc_path_lstat_safe(usn_candidate) is not nothing then
            give back ""
        end
        give back usn_candidate
    end

    to prune_snapshots(value, keep)
        set prn_keep to to_int_or(keep, DEFAULT_SNAPSHOT_COUNT)
        if prn_keep < 1 then
            set prn_keep to 1
        end
        if prn_keep > MAX_SNAPSHOT_COUNT then
            set prn_keep to MAX_SNAPSHOT_COUNT
        end
        set prn_names to list_snapshots(value)
        set prn_remove to length(prn_names) - prn_keep
        set prn_removed to 0
        set prn_skipped to 0
        set prn_i to 0
        while prn_i < prn_remove
            set prn_target to prn_names[prn_i]
            if vc_stat_is_regular(vc_path_lstat_safe(prn_target)) is yes and vc_path_has_unsafe_ancestor(prn_target) is no then
                try
                    files.delete(prn_target)
                    set prn_removed to prn_removed + 1
                catch prn_delete_error
                    set prn_skipped to prn_skipped + 1
                end
            else
                set prn_skipped to prn_skipped + 1
            end
            set prn_i to prn_i + 1
        end
        give back {removed: prn_removed, skipped: prn_skipped}
    end

    to snapshot_document(value, keep)
        if vc_is_blank_text(value) then
            give back {ok: no, path: "", pruned: 0, skipped: 0, error: "no diagram path given"}
        end
        if files.exists(value) is no then
            give back {ok: no, path: "", pruned: 0, skipped: 0, error: "No such file: " + to_text(value)}
        end
        if vc_path_is_directory(value) is yes then
            give back {ok: no, path: "", pruned: 0, skipped: 0, error: "cannot snapshot diagram: path is a directory"}
        end
        if vc_path_is_special_device(value) is yes then
            give back {ok: no, path: "", pruned: 0, skipped: 0, error: "cannot snapshot diagram: path is not a regular file"}
        end
        set snp_read to vc_read_text_status(value)
        if snp_read.ok is no then
            give back {ok: no, path: "", pruned: 0, skipped: 0, error: "cannot snapshot diagram: " + snp_read.message}
        end
        set snp_report to parse_report(snp_read.text)
        if vc_report_is_blank(snp_report) is yes then
            give back {ok: no, path: "", pruned: 0, skipped: 0, error: "cannot snapshot diagram: existing file is not a valid diagram"}
        end
        set snp_path to ""
        set snp_written to {ok: no, error: "cannot snapshot diagram: no unique snapshot path available", conflict: no}
        set snp_attempt to 0
        while snp_attempt < 16 and snp_written.ok is no
            set snp_candidate to unique_snapshot_path(value)
            if snp_candidate is "" then
                set snp_written to {ok: no, error: "cannot snapshot diagram: no unique snapshot path available", conflict: no}
            else
                set snp_path to snp_candidate
                set snp_written to vc_write_text_exclusive(snp_path, snp_read.text)
                if snp_written.ok is no and snp_written.conflict is no then
                    set snp_attempt to 16
                end
            end
            set snp_attempt to snp_attempt + 1
        end
        if snp_written.ok is no then
            give back {ok: no, path: "", pruned: 0, skipped: 0, error: snp_written.error}
        end
        set snp_pruned to prune_snapshots(value, keep)
        give back {ok: yes, path: snp_path, pruned: snp_pruned.removed, skipped: snp_pruned.skipped, error: ""}
    end

    to snapshot_basename(value)
        give back path.filename(to_text(value))
    end

    // Resolve a user-supplied snapshot selector to one of the snapshot files
    // that belong to this diagram. Accepts an exact path, a basename, an
    // integer index (oldest first), or the words "latest"/"newest"/"oldest".
    to resolve_snapshot(value, requested)
        set rs_names to list_snapshots(value)
        if length(rs_names) is 0 then
            give back ""
        end
        set rs_want to trim(to_text(requested))
        set rs_lower to lowercase(rs_want)
        if rs_lower is "latest" or rs_lower is "newest" then
            give back rs_names[length(rs_names) - 1]
        end
        if rs_lower is "oldest" then
            give back rs_names[0]
        end
        for each rs_name in rs_names
            if rs_name is rs_want or snapshot_basename(rs_name) is rs_want or vc_same_path(rs_name, rs_want) is yes then
                give back rs_name
            end
        end
        if is_integer_text(rs_want) is yes then
            set rs_index to to_int_or(rs_want, 0)
            if rs_index >= 0 and rs_index < length(rs_names) then
                give back rs_names[rs_index]
            end
        end
        give back ""
    end

    to restore_snapshot(value, requested)
        if vc_is_blank_text(value) then
            give back {ok: no, path: "", backup: "", error: "no diagram path given", warnings: []}
        end
        if files.exists(value) is no then
            give back {ok: no, path: "", backup: "", error: "No such file: " + to_text(value), warnings: []}
        end
        if vc_path_is_directory(value) is yes then
            give back {ok: no, path: "", backup: "", error: "cannot restore snapshot: path is a directory", warnings: []}
        end
        if vc_is_blank_text(requested) then
            give back {ok: no, path: "", backup: "", error: "no snapshot selector given", warnings: []}
        end
        set rss_path to resolve_snapshot(value, requested)
        if rss_path is "" then
            give back {ok: no, path: "", backup: "", error: "Unknown snapshot: " + to_text(requested), warnings: []}
        end
        set rss_loaded to load_document(rss_path)
        if rss_loaded.ok is no then
            give back {ok: no, path: rss_path, backup: "", error: "Cannot restore snapshot: " + rss_loaded.error, warnings: rss_loaded.warnings}
        end
        if files.exists(value) is yes and vc_text_is_blank_diagram(value) is yes then
            // The current file is empty/corrupt: do not let it overwrite a
            // good backup. Restore directly and leave any existing backup
            // untouched.
            set rss_direct to save_document(value, rss_loaded.doc)
            if rss_direct.ok is no then
                give back {ok: no, path: rss_path, backup: "", error: rss_direct.error, warnings: rss_loaded.warnings}
            end
            give back {ok: yes, path: rss_path, backup: "", error: "", warnings: rss_loaded.warnings}
        end
        set rss_saved to save_document_with_backup(value, rss_loaded.doc)
        if rss_saved.ok is no then
            give back {ok: no, path: rss_path, backup: rss_saved.backup, error: rss_saved.error, warnings: rss_loaded.warnings}
        end
        give back {ok: yes, path: rss_path, backup: rss_saved.backup, error: "", warnings: rss_loaded.warnings}
    end

    to temp_owner_pid(name, prefix)
        if not is_text(name) or not is_text(prefix) then
            give back 0
        end
        if length(name) <= length(prefix) or starts_with(name, prefix) is no then
            give back 0
        end
        set top_rest to text.slice(name, length(prefix), length(name) - length(prefix))
        set top_parts to text.split(top_rest, ".")
        if length(top_parts) is 0 then
            give back 0
        end
        give back to_int_or(top_parts[0], 0)
    end

    to gc_orphans(value, root)
        if vc_is_blank_text(value) then
            give back {ok: no, removed: 0, kept: 0, inspected: 0, error: "no diagram path given"}
        end
        set gco_parent to snapshot_parent(value)
        set gco_prefix to path.filename(to_text(value)) + TEMP_INFIX
        set gco_names to []
        try
            set gco_names to path.list(gco_parent)
        catch gco_list_error
            set gco_names to []
        end
        set gco_matches to []
        for each gco_name in gco_names
            if starts_with(gco_name, gco_prefix) then
                set gco_rest to text.slice(gco_name, length(gco_prefix), length(gco_name) - length(gco_prefix))
                if regex.is_match(gco_rest, "^[0-9]+\\.[0-9]+\\.[0-9]+(-[0-9]+)?$") then
                    set gco_matches to push(gco_matches, {name: gco_name})
                end
            end
        end
        set gco_sorted to sort(gco_matches, "name")
        if length(gco_sorted) > MAX_SNAPSHOT_SCAN then
            set gco_sorted to take(gco_sorted, MAX_SNAPSHOT_SCAN)
        end
        set gco_removed to 0
        set gco_kept to 0
        set gco_inspected to 0
        for each gco_match in gco_sorted
            set gco_name to gco_match.name
            set gco_inspected to gco_inspected + 1
            set gco_pid to temp_owner_pid(gco_name, gco_prefix)
            if gco_pid > 0 and pid_alive(gco_pid, root) is no then
                set gco_full to vc_join_child(gco_parent, gco_name)
                set gco_stat to vc_path_lstat_safe(gco_full)
                if vc_stat_is_regular(gco_stat) is yes and vc_path_has_unsafe_ancestor(gco_full) is no then
                    try
                        files.delete(gco_full)
                        set gco_removed to gco_removed + 1
                    catch gco_delete_error
                        set gco_kept to gco_kept + 1
                    end
                else
                    set gco_kept to gco_kept + 1
                end
            else
                set gco_kept to gco_kept + 1
            end
        end
        give back {ok: yes, removed: gco_removed, kept: gco_kept, inspected: gco_inspected, error: ""}
    end

    to unique_quarantine_path(path)
        if vc_is_blank_text(path) then
            give back ""
        end
        set uqp_now to time.now()
        set uqp_base to path + ".corrupt." + to_text(uqp_now.seconds) + "-" + to_text(uqp_now.nanoseconds)
        set uqp_candidate to uqp_base
        set uqp_attempt to 0
        while vc_path_lstat_safe(uqp_candidate) is not nothing and uqp_attempt < 100
            set uqp_attempt to uqp_attempt + 1
            set uqp_candidate to uqp_base + "-" + to_text(uqp_attempt)
        end
        if vc_path_lstat_safe(uqp_candidate) is not nothing then
            give back ""
        end
        give back uqp_candidate
    end

    to quarantine_document(path)
        if vc_is_blank_text(path) then
            give back ""
        end
        if files.exists(path) is no and vc_path_lstat_safe(path) is nothing then
            give back ""
        end
        if vc_path_appears_symlink(path) is yes then
            give back ""
        end
        if vc_path_is_directory(path) is yes then
            give back ""
        end
        if vc_path_is_special_device(path) is yes then
            give back ""
        end
        set qd_stat to vc_path_lstat_safe(path)
        if vc_stat_is_regular(qd_stat) is no then
            give back ""
        end
        if vc_path_has_unsafe_ancestor(path) is yes then
            give back ""
        end
        set qd_destination to unique_quarantine_path(path)
        if qd_destination is "" then
            give back ""
        end
        try
            files.rename(path, qd_destination)
        catch error
            give back ""
        end
        give back qd_destination
    end

    to load_or_recover_document(path)
        set lor_primary to load_document(path)
        if lor_primary.ok is yes then
            set lor_check to vc_read_text_status(path)
            if lor_check.ok is yes and vc_report_is_blank(parse_report(lor_check.text)) is yes then
                set lor_primary to {ok: no, kind: "parse", doc: new_document("Untitled"), error: "Cannot read diagram: no valid title, node, or edge lines", warnings: lor_check.warnings}
            else
                give back {ok: yes, doc: lor_primary.doc, recovered: no, source: "primary", quarantine: "", backup_quarantine: "", backup: "", message: "", warnings: lor_primary.warnings}
            end
        end
        set lor_recoverable to no
        if lor_primary.kind is "parse" then
            set lor_recoverable to yes
        end
        if lor_primary.kind is "io" and vc_stat_is_regular(vc_path_lstat_safe(path)) is yes and vc_path_is_directory(path) is no and vc_path_is_special_device(path) is no and vc_path_appears_symlink(path) is no then
            set lor_recoverable to yes
        end
        if lor_recoverable is no then
            give back {ok: no, doc: new_document("Untitled"), recovered: no, source: "", quarantine: "", backup_quarantine: "", backup: path + BACKUP_SUFFIX, message: lor_primary.error, warnings: lor_primary.warnings}
        end
        set lor_quarantine to quarantine_document(path)
        if lor_quarantine is "" then
            give back {ok: no, doc: new_document("Untitled"), recovered: no, source: "", quarantine: "", backup_quarantine: "", backup: path + BACKUP_SUFFIX, message: lor_primary.error + " (cannot quarantine the corrupt diagram)", warnings: lor_primary.warnings}
        end
        set lor_backup_path to path + BACKUP_SUFFIX
        set lor_backup to load_document(lor_backup_path)
        if lor_backup.ok is yes and vc_text_is_blank_diagram(lor_backup_path) is yes then
            set lor_backup to {ok: no, kind: "parse", doc: new_document("Untitled"), error: "Cannot read diagram backup: no valid title, node, or edge lines", warnings: lor_backup.warnings}
        end
        if lor_backup.ok is yes then
            set lor_restored to save_document(path, lor_backup.doc)
            if lor_restored.ok is yes then
                give back {ok: yes, doc: lor_backup.doc, recovered: yes, source: "backup", quarantine: lor_quarantine, backup_quarantine: "", backup: lor_backup_path, message: "recovered from backup", warnings: lor_backup.warnings}
            end
            give back {ok: no, doc: new_document("Untitled"), recovered: no, source: "backup", quarantine: lor_quarantine, backup_quarantine: "", backup: lor_backup_path, message: "recovered a backup but cannot restore the diagram: " + lor_restored.error, warnings: lor_primary.warnings}
        end
        set lor_backup_quarantine to ""
        if vc_stat_is_regular(vc_path_lstat_safe(lor_backup_path)) is yes and vc_path_is_directory(lor_backup_path) is no and vc_path_is_special_device(lor_backup_path) is no and vc_path_appears_symlink(lor_backup_path) is no then
            set lor_backup_quarantine to quarantine_document(lor_backup_path)
        end
        set lor_fresh to new_document("Untitled")
        set lor_fresh_saved to save_document(path, lor_fresh)
        if lor_fresh_saved.ok is no then
            give back {ok: no, doc: new_document("Untitled"), recovered: no, source: "quarantine", quarantine: lor_quarantine, backup_quarantine: lor_backup_quarantine, backup: lor_backup_path, message: lor_primary.error + " (quarantined but cannot write a fresh diagram: " + lor_fresh_saved.error + ")", warnings: lor_primary.warnings}
        end
        give back {ok: yes, doc: lor_fresh, recovered: yes, source: "quarantine", quarantine: lor_quarantine, backup_quarantine: lor_backup_quarantine, backup: lor_backup_path, message: lor_primary.error, warnings: lor_primary.warnings}
    end

    // ---- cooperative locking --------------------------------------------
    to default_lock_path(value)
        if vc_is_blank_text(value) then
            give back ""
        end
        give back value + LOCK_SUFFIX
    end

    to new_session(pid)
        set ns_now to time.now()
        give back to_text(pid) + "-" + to_text(ns_now.seconds) + "-" + to_text(ns_now.nanoseconds)
    end

    to vc_proc_start_token(pid, root)
        set pst_pid to to_int_or(pid, 0)
        if pst_pid <= 0 then
            give back ""
        end
        set pst_line to ""
        try
            set pst_line to files.read(vc_proc_file(root, to_text(pst_pid) + "/stat"))
        catch pst_error
            give back ""
        end
        set pst_close to text.last_index_of(pst_line, ")")
        if pst_close is nothing then
            give back ""
        end
        set pst_rest to text.slice(pst_line, pst_close + 1, length(pst_line) - pst_close - 1)
        set pst_words to split_ws(pst_rest)
        // Fields after comm: state(0) ... starttime(19).
        if length(pst_words) > 19 then
            give back pst_words[19]
        end
        give back ""
    end

    to vc_lock_owner_valid(owner)
        if not is_record(owner) then
            give back no
        end
        if not is_text(owner.app) or owner.app is not APP_NAME then
            give back no
        end
        if not is_finite_number(owner.pid) then
            give back no
        end
        if owner.pid < 0 or floor(owner.pid) is not owner.pid or owner.pid > 2147483647 then
            give back no
        end
        // PID 0 is used by legacy unknown-owner locks (epoch timeout), but PID 1
        // is init and can never be a live vector_canvas writer; forged locks
        // naming init would otherwise block forever.
        if owner.pid is 1 then
            give back no
        end
        if not is_text(owner.session) or trim(owner.session) is "" then
            give back no
        end
        if not is_finite_number(owner.epoch) or owner.epoch <= 0 then
            give back no
        end
        if owner.proc_start is not nothing and not is_text(owner.proc_start) then
            give back no
        end
        give back yes
    end

    to lock_payload(pid, session)
        set lp_now to time.now().seconds
        give back {pid: pid, session: session, epoch: lp_now, started_at: time.format(lp_now, "%Y-%m-%d %H:%M:%S"), app: APP_NAME, version: APP_VERSION, proc_start: vc_proc_start_token(pid, "/proc"), nonce: to_text(random())}
    end

    to read_lock(path)
        set rl_read to vc_read_text_status(path)
        if rl_read.ok is no then
            give back {ok: no, owner: nothing, message: rl_read.message}
        end
        set rl_owner to nothing
        try
            set rl_owner to json.parse(trim(rl_read.text))
        catch error
            give back {ok: no, owner: nothing, message: "lock is not valid JSON"}
        end
        if not is_record(rl_owner) then
            give back {ok: no, owner: nothing, message: "lock payload is not an object"}
        end
        if vc_lock_owner_valid(rl_owner) is no then
            give back {ok: no, owner: nothing, message: "lock payload is malformed or forged"}
        end
        give back {ok: yes, owner: rl_owner, message: ""}
    end

    to lock_epoch_recent(value, now)
        set ler_epoch to to_int_or(value, 0)
        if ler_epoch <= 0 then
            give back no
        end
        if ler_epoch > now + LOCK_STALE_SECONDS then
            give back no
        end
        if now - ler_epoch <= LOCK_STALE_SECONDS then
            give back yes
        end
        give back no
    end

    to lock_stale(path, root)
        set ls_current to read_lock(path)
        if ls_current.ok is no then
            give back yes
        end
        set ls_owner_pid to to_int_or(ls_current.owner.pid, 0)
        if ls_owner_pid > 0 then
            // A recorded live owner keeps its lock regardless of wall-clock
            // age; only dead owners (or reused PIDs) are reclaimable. Unknown
            // owners without a usable PID fall back to the epoch timeout.
            if is_text(ls_current.owner.proc_start) and ls_current.owner.proc_start is not "" then
                set ls_start_now to vc_proc_start_token(ls_owner_pid, root)
                if ls_start_now is not "" and ls_start_now is not ls_current.owner.proc_start then
                    give back yes
                end
            end
            if pid_alive(ls_owner_pid, root) is yes then
                give back no
            end
            give back yes
        end
        if lock_epoch_recent(ls_current.owner.epoch, time.now().seconds) is yes then
            give back no
        end
        give back yes
    end

    // Move a stale/corrupt lock aside with an atomic rename before deleting
    // it, so two reclaimers cannot unlink each other's fresh lock.
    to vc_reclaim_stale_lock(lock_path, root)
        set rs_tomb to unique_temp_path(lock_path, ".stale")
        if rs_tomb is nothing then
            give back no
        end
        set rs_before_stat to vc_path_lstat_safe(lock_path)
        if vc_stat_is_regular(rs_before_stat) is no then
            give back no
        end
        try
            files.rename(lock_path, rs_tomb)
        catch rs_rename_error
            give back no
        end
        if vc_stat_is_regular(vc_path_lstat_safe(rs_tomb)) is no then
            if vc_path_lstat_safe(lock_path) is nothing then
                try
                    files.rename(rs_tomb, lock_path)
                catch rs_restore_nonregular_error
                    give back no
                end
            end
            give back no
        end
        set rs_detached to read_lock(rs_tomb)
        if rs_detached.ok is yes and lock_stale(rs_tomb, root) is no then
            // A concurrent acquirer replaced the lock just before our rename;
            // put the live lock back rather than discarding it.
            if vc_path_lstat_safe(lock_path) is nothing then
                try
                    files.rename(rs_tomb, lock_path)
                catch rs_restore_error
                    give back no
                end
            end
            give back no
        end
        vc_remove_quiet(rs_tomb)
        give back yes
    end

    to acquire_lock(path, pid, session, root)
        if vc_is_blank_text(path) then
            give back {ok: no, acquired: no, stale: no, owner: nothing, message: "no lock path given"}
        end
        set al_stale to no
        set al_done to no
        set al_result to nothing
        set al_attempt to 0
        set al_payload to lock_payload(pid, session)
        set al_payload_text to json.stringify(al_payload) + "\n"
        while al_attempt < 4 and al_done is no
            set al_attempt to al_attempt + 1
            set al_should_create to yes
            set al_existing_stat to vc_path_lstat_safe(path)
            if al_existing_stat is not nothing then
                if vc_stat_is_regular(al_existing_stat) is no then
                    set al_result to {ok: no, acquired: no, stale: no, owner: nothing, message: "lock path is not a regular file: " + to_text(path)}
                    set al_done to yes
                    set al_should_create to no
                else
                    set al_current to read_lock(path)
                    if al_current.ok is yes then
                        set al_owner_pid to to_int_or(al_current.owner.pid, 0)
                        if al_owner_pid > 0 then
                            if al_owner_pid is pid then
                                if to_text(al_current.owner.session) is to_text(session) then
                                    set al_result to {ok: yes, acquired: yes, stale: no, owner: al_current.owner, message: ""}
                                    set al_done to yes
                                    set al_should_create to no
                                else if lock_stale(path, root) is yes then
                                    // Same numeric PID but a mismatched process start
                                    // token: the PID was recycled or the payload forged.
                                    set al_stale to yes
                                else
                                    set al_result to {ok: no, acquired: no, stale: no, owner: al_current.owner, message: "another vector_canvas command is already using " + to_text(path) + " (pid " + to_text(al_owner_pid) + ")"}
                                    set al_done to yes
                                    set al_should_create to no
                                end
                            else if pid_alive(al_owner_pid, root) is yes then
                                set al_result to {ok: no, acquired: no, stale: no, owner: al_current.owner, message: "another vector_canvas command is already using " + to_text(path) + " (pid " + to_text(al_owner_pid) + ")"}
                                set al_done to yes
                                set al_should_create to no
                            else
                                set al_stale to yes
                            end
                        else
                            if lock_stale(path, root) is no then
                                set al_result to {ok: no, acquired: no, stale: no, owner: al_current.owner, message: "diagram lock " + to_text(path) + " is held by an unknown process"}
                                set al_done to yes
                                set al_should_create to no
                            else
                                set al_stale to yes
                            end
                        end
                    else
                        set al_stale to yes
                    end
                end
                if al_should_create is yes then
                    if vc_path_has_unsafe_ancestor(path) is yes then
                        set al_result to {ok: no, acquired: no, stale: al_stale, owner: nothing, message: "cannot use lock path through a symlinked ancestor: " + to_text(path)}
                        set al_done to yes
                        set al_should_create to no
                    else
                        set al_reclaimed to vc_reclaim_stale_lock(path, root)
                        if vc_path_lstat_safe(path) is not nothing then
                            set al_result to {ok: no, acquired: no, stale: al_stale, owner: nothing, message: "cannot reclaim stale lock " + to_text(path)}
                            set al_done to yes
                            set al_should_create to no
                        end
                    end
                end
            end
            if al_should_create is yes and vc_path_has_unsafe_ancestor(path) is yes then
                set al_result to {ok: no, acquired: no, stale: al_stale, owner: nothing, message: "cannot use lock path through a symlinked ancestor: " + to_text(path)}
                set al_done to yes
                set al_should_create to no
            end
            if al_should_create is yes then
                set al_created to no
                set al_create_message to ""
                try
                    if files.create_exclusive(path, al_payload_text) is yes then
                        set al_created to yes
                    end
                catch error of Error problem
                    set al_create_message to to_text(problem.message)
                end
                if al_created is yes then
                    set al_verify_stat to vc_path_lstat_safe(path)
                    if vc_stat_is_regular(al_verify_stat) is no then
                        set al_result to {ok: no, acquired: no, stale: al_stale, owner: al_payload, message: "lock " + to_text(path) + " is not a regular file after creation"}
                        set al_done to yes
                    else
                        set al_verify to read_lock(path)
                        if al_verify.ok is no then
                            set al_result to {ok: no, acquired: no, stale: al_stale, owner: al_payload, message: "lock " + to_text(path) + " could not be verified after writing"}
                            set al_done to yes
                        else if to_text(al_verify.owner.session) is not to_text(session) or to_int_or(al_verify.owner.pid, 0) is not pid then
                            set al_result to {ok: no, acquired: no, stale: al_stale, owner: al_verify.owner, message: "lock " + to_text(path) + " was taken by another process while acquiring it"}
                            set al_done to yes
                        else
                            set al_result to {ok: yes, acquired: yes, stale: al_stale, owner: al_payload, message: ""}
                            set al_done to yes
                        end
                    end
                else
                    if al_attempt >= 4 then
                        set al_reason to "another vector_canvas command is already using " + to_text(path)
                        if al_create_message is not "" then
                            set al_reason to al_create_message
                        end
                        set al_result to {ok: no, acquired: no, stale: al_stale, owner: nothing, message: al_reason}
                        set al_done to yes
                    end
                end
            end
        end
        if al_result is nothing then
            give back {ok: no, acquired: no, stale: al_stale, owner: nothing, message: "cannot acquire lock " + to_text(path)}
        end
        give back al_result
    end

    to release_lock(path, pid, session)
        if vc_is_blank_text(path) then
            give back {ok: no, message: "no lock path given"}
        end
        set rel_stat to vc_path_lstat_safe(path)
        if rel_stat is nothing then
            give back {ok: yes, message: ""}
        end
        if vc_stat_is_regular(rel_stat) is no then
            give back {ok: no, message: "refusing to remove non-regular lock " + to_text(path)}
        end
        if vc_path_has_unsafe_ancestor(path) is yes then
            give back {ok: no, message: "refusing to remove lock through a symlinked ancestor: " + to_text(path)}
        end
        set rel_current to read_lock(path)
        if rel_current.ok is yes then
            set rel_owner_pid to to_int_or(rel_current.owner.pid, 0)
            if rel_owner_pid > 0 and rel_owner_pid is not pid then
                give back {ok: no, message: "lock is owned by pid " + to_text(rel_owner_pid)}
            end
            if session is not nothing then
                if to_text(rel_current.owner.session) is not to_text(session) then
                    give back {ok: no, message: "lock is owned by another session (pid " + to_text(rel_owner_pid) + ")"}
                end
            end
        else if session is not nothing then
            give back {ok: no, message: "cannot verify lock owner before release: " + rel_current.message}
        end
        set rel_recheck_stat to vc_path_lstat_safe(path)
        if rel_recheck_stat is nothing then
            give back {ok: yes, message: ""}
        end
        if vc_stat_is_regular(rel_recheck_stat) is no then
            give back {ok: no, message: "refusing to remove non-regular lock " + to_text(path)}
        end
        if vc_path_has_unsafe_ancestor(path) is yes then
            give back {ok: no, message: "refusing to remove lock through a symlinked ancestor: " + to_text(path)}
        end
        if rel_current.ok is yes then
            set rel_verify to read_lock(path)
            if rel_verify.ok is no then
                give back {ok: no, message: "cannot verify lock owner before release: " + rel_verify.message}
            end
            set rel_verify_pid to to_int_or(rel_verify.owner.pid, 0)
            if to_text(rel_verify.owner.session) is not to_text(rel_current.owner.session) or rel_verify_pid is not to_int_or(rel_current.owner.pid, 0) then
                give back {ok: no, message: "lock owner changed before release"}
            end
        end
        set rel_detach to unique_temp_path(path, ".release")
        if rel_detach is nothing then
            give back {ok: no, message: "cannot allocate a lock release path for " + to_text(path)}
        end
        try
            files.rename(path, rel_detach)
        catch error of Error problem
            if vc_path_lstat_safe(path) is nothing then
                give back {ok: yes, message: ""}
            end
            give back {ok: no, message: "cannot remove lock " + to_text(path) + ": " + to_text(problem.message)}
        end
        set rel_detach_stat to vc_path_lstat_safe(rel_detach)
        if vc_stat_is_regular(rel_detach_stat) is no then
            give back {ok: no, message: "refusing to remove non-regular lock " + to_text(path)}
        end
        set rel_detached to read_lock(rel_detach)
        set rel_matches to no
        if rel_current.ok is yes then
            if rel_detached.ok is yes and to_text(rel_detached.owner.session) is to_text(rel_current.owner.session) and to_int_or(rel_detached.owner.pid, 0) is to_int_or(rel_current.owner.pid, 0) and to_text(rel_detached.owner.epoch) is to_text(rel_current.owner.epoch) then
                set rel_matches to yes
                if is_text(rel_detached.owner.nonce) and is_text(rel_current.owner.nonce) and rel_detached.owner.nonce is not rel_current.owner.nonce then
                    set rel_matches to no
                end
                if is_text(rel_detached.owner.proc_start) and is_text(rel_current.owner.proc_start) and rel_detached.owner.proc_start is not rel_current.owner.proc_start then
                    set rel_matches to no
                end
            end
        else
            // Corrupt lock with no session filter was already allowed to release.
            set rel_matches to yes
        end
        if rel_matches is yes then
            vc_remove_quiet(rel_detach)
            give back {ok: yes, message: ""}
        end
        if vc_path_lstat_safe(path) is nothing then
            try
                files.rename(rel_detach, path)
            catch rel_restore_error
                give back {ok: no, message: "lock owner changed before release and the lock could not be restored"}
            end
        end
        give back {ok: no, message: "lock owner changed before release"}
    end

    to lock_status(path, root)
        if vc_is_blank_text(path) then
            give back {exists: no, ok: no, stale: no, owner: nothing, message: "no lock path given"}
        end
        set lks_stat to vc_path_lstat_safe(path)
        if lks_stat is nothing then
            give back {exists: no, ok: yes, stale: no, owner: nothing, message: ""}
        end
        if lks_stat.is_symlink is yes or lks_stat.kind is "symlink" then
            give back {exists: yes, ok: no, stale: no, owner: nothing, message: "lock path is a symbolic link"}
        end
        if vc_stat_is_regular(lks_stat) is no then
            give back {exists: yes, ok: no, stale: no, owner: nothing, message: "lock path is not a regular file"}
        end
        set lks_current to read_lock(path)
        if lks_current.ok is no then
            give back {exists: yes, ok: yes, stale: yes, owner: nothing, message: lks_current.message}
        end
        set lks_stale to lock_stale(path, root)
        give back {exists: yes, ok: yes, stale: lks_stale, owner: lks_current.owner, message: ""}
    end

    // ---- command line ----------------------------------------------------
    to canonical_command(value)
        set cc_name to lowercase(trim(to_text(value)))
        if cc_name is "new" then
            give back "init"
        end
        if cc_name is "mv" then
            give back "move"
        end
        if cc_name is "rm" or cc_name is "del" or cc_name is "delete" then
            give back "remove"
        end
        if cc_name is "ls" then
            give back "list"
        end
        if cc_name is "cat" or cc_name is "show" then
            give back "render"
        end
        if cc_name is "check" then
            give back "validate"
        end
        if cc_name is "export" then
            give back "svg"
        end
        if cc_name is "relabel" or cc_name is "set-label" then
            give back "rename"
        end
        if cc_name is "rename-id" or cc_name is "node-id" or cc_name is "reid" then
            give back "rename-id"
        end
        if cc_name is "label-edge" or cc_name is "relabel-edge" or cc_name is "edge-label" then
            give back "label-edge"
        end
        if cc_name is "order" or cc_name is "toposort" then
            give back "topo"
        end
        if cc_name is "savepoint" then
            give back "snapshot"
        end
        if cc_name is "cleanup" or cc_name is "prune-temp" then
            give back "gc"
        end
        if cc_name is "history" or cc_name is "snapshot-list" or cc_name is "snap-list" then
            give back "snapshots"
        end
        if cc_name is "rollback" or cc_name is "restore-version" then
            give back "restore-snapshot"
        end
        if cc_name is "compare" then
            give back "diff"
        end
        if cc_name is "digest" or cc_name is "checksum" then
            give back "fingerprint"
        end
        give back cc_name
    end

    to command_help(value)
        set ch_name to canonical_command(value)
        if ch_name is "render" then
            give back "render <diagram.txt> - print the ASCII/Box rendering"
        end
        if ch_name is "svg" then
            give back "svg <diagram.txt> [out.svg] - write or print SVG"
        end
        if ch_name is "init" then
            give back "init <diagram.txt> [title] - create a new diagram"
        end
        if ch_name is "add" then
            give back "add <diagram.txt> <label> <x> <y> - add a labelled box"
        end
        if ch_name is "move" then
            give back "move <diagram.txt> <id> <x> <y> - move a box"
        end
        if ch_name is "resize" then
            give back "resize <diagram.txt> <id> <width> <height> - resize a box"
        end
        if ch_name is "rename" then
            give back "rename <diagram.txt> <id> <label> - rename and resize a box"
        end
        if ch_name is "rename-id" then
            give back "rename-id <diagram.txt> <old id> <new id> - change a box id"
        end
        if ch_name is "remove" then
            give back "remove <diagram.txt> <id> - remove a box and its edges"
        end
        if ch_name is "connect" then
            give back "connect <diagram.txt> <from> <to> [label] - add an edge"
        end
        if ch_name is "disconnect" then
            give back "disconnect <diagram.txt> <edge-id> - remove an edge"
        end
        if ch_name is "label-edge" then
            give back "label-edge <diagram.txt> <edge-id> <label> - relabel an edge"
        end
        if ch_name is "clear" then
            give back "clear <diagram.txt> [title] - remove every box and edge"
        end
        if ch_name is "copy" then
            give back "copy <source> <destination> - copy a diagram atomically"
        end
        if ch_name is "list" then
            give back "list <diagram.txt> - show the title, boxes and edges"
        end
        if ch_name is "title" then
            give back "title <diagram.txt> <new title> - replace the diagram title"
        end
        if ch_name is "duplicate" then
            give back "duplicate <diagram.txt> <id> <x> <y> [label] - clone a box"
        end
        if ch_name is "validate" then
            give back "validate <diagram.txt> - report structural problems"
        end
        if ch_name is "stats" then
            give back "stats <diagram.txt> - show node, edge and canvas counts"
        end
        if ch_name is "topo" then
            give back "topo <diagram.txt> - show a topological order or cycle"
        end
        if ch_name is "backup" then
            give back "backup <diagram.txt> - copy the diagram to <diagram.txt>.bak"
        end
        if ch_name is "restore" then
            give back "restore <diagram.txt> - restore the diagram from its .bak copy"
        end
        if ch_name is "recover" then
            give back "recover <diagram.txt> - quarantine corruption and recover"
        end
        if ch_name is "lock-status" then
            give back "lock-status <diagram.txt> - report the cooperative lock state"
        end
        if ch_name is "snapshot" then
            give back "snapshot <diagram.txt> [keep] - write a versioned .bak snapshot and prune old ones"
        end
        if ch_name is "snapshots" then
            give back "snapshots <diagram.txt> - list saved snapshots, oldest first"
        end
        if ch_name is "restore-snapshot" then
            give back "restore-snapshot <diagram.txt> <latest|oldest|index|name> - restore a snapshot and back up the current file"
        end
        if ch_name is "diff" then
            give back "diff <left.txt> <right.txt> - report node, edge, title and geometry changes"
        end
        if ch_name is "fingerprint" then
            give back "fingerprint <diagram.txt> - print a deterministic document digest"
        end
        if ch_name is "gc" then
            give back "gc <diagram.txt> - remove temporary files left by dead writers"
        end
        if ch_name is "version" then
            give back "version - print the application version"
        end
        if ch_name is "help" then
            give back "help [command] - print the command reference"
        end
        give back ""
    end

    to usage()
        set f50_lines to [
            "vector_canvas - ASCII/Box diagram editor and SVG flowchart exporter",
            "",
            "Usage:",
            "  rb run src/main.rb render <diagram.txt>",
            "  rb run src/main.rb svg <diagram.txt> [out.svg]",
            "  rb run src/main.rb init <diagram.txt> [title]",
            "  rb run src/main.rb add <diagram.txt> <label> <x> <y>",
            "  rb run src/main.rb move <diagram.txt> <id> <x> <y>",
            "  rb run src/main.rb resize <diagram.txt> <id> <width> <height>",
            "  rb run src/main.rb rename <diagram.txt> <id> <label>",
            "  rb run src/main.rb rename-id <diagram.txt> <old id> <new id>",
            "  rb run src/main.rb remove <diagram.txt> <id>",
            "  rb run src/main.rb connect <diagram.txt> <from> <to> [label]",
            "  rb run src/main.rb disconnect <diagram.txt> <edge-id>",
            "  rb run src/main.rb label-edge <diagram.txt> <edge-id> <label>",
            "  rb run src/main.rb clear <diagram.txt> [title]",
            "  rb run src/main.rb copy <source> <destination>",
            "  rb run src/main.rb list <diagram.txt>",
            "  rb run src/main.rb title <diagram.txt> <new title>",
            "  rb run src/main.rb duplicate <diagram.txt> <id> <x> <y> [label]",
            "  rb run src/main.rb validate <diagram.txt>",
            "  rb run src/main.rb stats <diagram.txt>",
            "  rb run src/main.rb topo <diagram.txt>",
            "  rb run src/main.rb backup <diagram.txt>",
            "  rb run src/main.rb restore <diagram.txt>",
            "  rb run src/main.rb recover <diagram.txt>",
            "  rb run src/main.rb lock-status <diagram.txt>",
            "  rb run src/main.rb snapshot <diagram.txt> [keep]",
            "  rb run src/main.rb snapshots <diagram.txt>",
            "  rb run src/main.rb restore-snapshot <diagram.txt> <latest|oldest|index|name>",
            "  rb run src/main.rb diff <left.txt> <right.txt>",
            "  rb run src/main.rb fingerprint <diagram.txt>",
            "  rb run src/main.rb gc <diagram.txt>",
            "  rb run src/main.rb version",
            "  rb run src/main.rb help [command]",
            "",
            "Aliases:",
            "  new=init, mv=move, rm/del=remove, ls=list, cat/show=render,",
            "  check=validate, export=svg, relabel=rename, order/toposort=topo,",
            "  savepoint=snapshot, cleanup/prune-temp=gc, history/snapshot-list=snapshots,",
            "  rollback/restore-version=restore-snapshot, compare=diff, digest/checksum=fingerprint.",
            "",
            "Global flags:",
            "  --help, -h        Print this reference.",
            "  --version, -V     Print the application version.",
            "  --               End option parsing before a command.",
            "",
            "Diagram format:",
            "  title <title>",
            "  node <id> <x> <y> <label>",
            "  edge <from-id> <to-id> [label]"
        ]
        give back text.join(f50_lines, "\n")
    end

    to ok_result(f51_output)
        give back {ok: yes, output: f51_output, error: "", warnings: []}
    end

    to error_result(f52_message)
        give back {ok: no, output: "", error: vc_cli_line(f52_message), warnings: []}
    end

    to list_document(f53_doc)
        set f53_doc to vc_as_document(f53_doc)
        set f53_title to sanitize_label(f53_doc.title)
        if f53_title is "" then
            set f53_title to "Untitled"
        end
        set f53_lines to ["title: " + f53_title]
        if length(f53_doc.nodes) is 0 and length(f53_doc.edges) is 0 then
            set f53_lines to push(f53_lines, "(empty diagram)")
        end
        for each f53_node in f53_doc.nodes
            set f53_lines to push(f53_lines, "node " + sanitize_id(f53_node.id) + " (" + to_text(f53_node.x) + "," + to_text(f53_node.y) + ") " + sanitize_label(f53_node.label))
        end
        for each f53_edge in f53_doc.edges
            set f53_suffix to ""
            set f53_edge_label to sanitize_label(f53_edge.label)
            if f53_edge_label is not "" then
                set f53_suffix to " [" + f53_edge_label + "]"
            end
            set f53_lines to push(f53_lines, "edge " + sanitize_id(f53_edge.id) + ": " + sanitize_id(f53_edge.source) + " -> " + sanitize_id(f53_edge.target) + f53_suffix)
        end
        give back text.join(f53_lines, "\n")
    end

    to vc_text_arguments(value)
        set vta_out to []
        if is_list(value) then
            for each vta_item in value
                if is_text(vta_item) then
                    set vta_out to push(vta_out, vta_item)
                else
                    try
                        set vta_out to push(vta_out, to_text(vta_item))
                    catch vta_text_error
                        set vta_out to push(vta_out, "")
                    end
                end
            end
        end
        give back vta_out
    end

    to run_unlocked_inner(f54_arguments)
        set f54_arguments to vc_text_arguments(f54_arguments)
        if length(f54_arguments) is 0 then
            give back error_result("No command given.")
        end
        set f54_raw to lowercase(f54_arguments[0])
        if f54_raw is "version" or f54_raw is "--version" or f54_raw is "-v" or f54_raw is "-V" then
            give back ok_result(APP_NAME + " " + APP_VERSION)
        end
        if f54_raw is "help" or f54_raw is "--help" or f54_raw is "-h" then
            if length(f54_arguments) > 1 then
                set f54_detail to command_help(f54_arguments[1])
                if f54_detail is not "" then
                    give back ok_result(usage() + "\n\n" + f54_detail)
                end
            end
            give back ok_result(usage())
        end
        set f54_command to canonical_command(f54_arguments[0])
        if f54_command is "init" then
            if length(f54_arguments) < 2 then
                give back error_result("init needs a file path.")
            end
            set f54_title to "Untitled"
            if length(f54_arguments) > 2 then
                set f54_title to join_range(f54_arguments, 2, length(f54_arguments))
            end
            set f54_saved to save_document(f54_arguments[1], new_document(f54_title))
            if f54_saved.ok is no then
                give back error_result(f54_saved.error)
            end
            give back ok_result("Created " + f54_arguments[1])
        end
        if f54_command is "render" then
            if length(f54_arguments) < 2 then
                give back error_result("render needs a file path.")
            end
            set f54_loaded to load_document(f54_arguments[1])
            if f54_loaded.ok is no then
                give back error_result(f54_loaded.error)
            end
            set f54_report to ok_result(render_ascii(f54_loaded.doc))
            set f54_report.warnings to f54_loaded.warnings
            give back f54_report
        end
        if f54_command is "svg" then
            if length(f54_arguments) < 2 then
                give back error_result("svg needs a file path.")
            end
            set f54_loaded to load_document(f54_arguments[1])
            if f54_loaded.ok is no then
                give back error_result(f54_loaded.error)
            end
            set f54_markup to to_svg(f54_loaded.doc)
            if f54_markup is "" and (length(f54_loaded.doc.nodes) > 0 or length(f54_loaded.doc.edges) > 0) then
                give back error_result("diagram is too large to export as SVG")
            end
            if length(f54_arguments) > 2 then
                if vc_same_path(f54_arguments[1], f54_arguments[2]) is yes then
                    give back error_result("svg output must not overwrite the input diagram")
                end
                set f54_saved to write_text_atomic(f54_arguments[2], f54_markup)
                if f54_saved.ok is no then
                    give back error_result(f54_saved.error)
                end
                set f54_report to ok_result("Wrote " + f54_arguments[2])
                set f54_report.warnings to f54_loaded.warnings
                give back f54_report
            end
            set f54_report to ok_result(f54_markup)
            set f54_report.warnings to f54_loaded.warnings
            give back f54_report
        end
        if f54_command is "list" then
            if length(f54_arguments) < 2 then
                give back error_result("list needs a file path.")
            end
            set f54_loaded to load_document(f54_arguments[1])
            if f54_loaded.ok is no then
                give back error_result(f54_loaded.error)
            end
            set f54_report to ok_result(list_document(f54_loaded.doc))
            set f54_report.warnings to f54_loaded.warnings
            give back f54_report
        end
        if f54_command is "add" then
            if length(f54_arguments) < 5 then
                give back error_result("add needs <file> <label> <x> <y>.")
            end
            set f54_loaded to load_document(f54_arguments[1])
            if f54_loaded.ok is no then
                give back error_result(f54_loaded.error)
            end
            set f54_label to join_range(f54_arguments, 2, length(f54_arguments) - 2)
            set f54_doc to add_node(f54_loaded.doc, f54_label, f54_arguments[length(f54_arguments) - 2], f54_arguments[length(f54_arguments) - 1])
            if length(f54_doc.nodes) is length(f54_loaded.doc.nodes) then
                give back error_result("Diagram already has the maximum number of nodes.")
            end
            set f54_added to f54_doc.nodes[length(f54_doc.nodes) - 1]
            set f54_saved to save_document(f54_arguments[1], f54_doc)
            if f54_saved.ok is no then
                give back error_result(f54_saved.error)
            end
            give back ok_result("Added " + f54_added.id + ": " + f54_added.label)
        end
        if f54_command is "move" then
            if length(f54_arguments) < 5 then
                give back error_result("move needs <file> <id> <x> <y>.")
            end
            set f54_loaded to load_document(f54_arguments[1])
            if f54_loaded.ok is no then
                give back error_result(f54_loaded.error)
            end
            if find_node(f54_loaded.doc, f54_arguments[2]) is nothing then
                give back error_result("Unknown node: " + f54_arguments[2])
            end
            set f54_doc to move_node(f54_loaded.doc, f54_arguments[2], f54_arguments[3], f54_arguments[4])
            set f54_saved to save_document(f54_arguments[1], f54_doc)
            if f54_saved.ok is no then
                give back error_result(f54_saved.error)
            end
            give back ok_result("Moved " + f54_arguments[2])
        end
        if f54_command is "rename" then
            if length(f54_arguments) < 4 then
                give back error_result("rename needs <file> <id> <label>.")
            end
            set f54_loaded to load_document(f54_arguments[1])
            if f54_loaded.ok is no then
                give back error_result(f54_loaded.error)
            end
            if find_node(f54_loaded.doc, f54_arguments[2]) is nothing then
                give back error_result("Unknown node: " + f54_arguments[2])
            end
            set f54_label to join_range(f54_arguments, 3, length(f54_arguments))
            set f54_doc to rename_node(f54_loaded.doc, f54_arguments[2], f54_label)
            set f54_saved to save_document(f54_arguments[1], f54_doc)
            if f54_saved.ok is no then
                give back error_result(f54_saved.error)
            end
            give back ok_result("Renamed " + f54_arguments[2])
        end
        if f54_command is "remove" then
            if length(f54_arguments) < 3 then
                give back error_result("remove needs <file> <id>.")
            end
            set f54_loaded to load_document(f54_arguments[1])
            if f54_loaded.ok is no then
                give back error_result(f54_loaded.error)
            end
            if find_node(f54_loaded.doc, f54_arguments[2]) is nothing then
                give back error_result("Unknown node: " + f54_arguments[2])
            end
            set f54_doc to remove_node(f54_loaded.doc, f54_arguments[2])
            set f54_saved to save_document(f54_arguments[1], f54_doc)
            if f54_saved.ok is no then
                give back error_result(f54_saved.error)
            end
            give back ok_result("Removed " + f54_arguments[2])
        end
        if f54_command is "resize" then
            if length(f54_arguments) < 5 then
                give back error_result("resize needs <file> <id> <width> <height>.")
            end
            if is_integer_text(f54_arguments[3]) is no or is_integer_text(f54_arguments[4]) is no then
                give back error_result("resize needs whole-number <width> <height>.")
            end
            set f54_loaded to load_document(f54_arguments[1])
            if f54_loaded.ok is no then
                give back error_result(f54_loaded.error)
            end
            if find_node(f54_loaded.doc, f54_arguments[2]) is nothing then
                give back error_result("Unknown node: " + f54_arguments[2])
            end
            set f54_doc to resize_node(f54_loaded.doc, f54_arguments[2], f54_arguments[3], f54_arguments[4])
            set f54_saved to save_document(f54_arguments[1], f54_doc)
            if f54_saved.ok is no then
                give back error_result(f54_saved.error)
            end
            set f54_resized to find_node(f54_doc, f54_arguments[2])
            give back ok_result("Resized " + f54_arguments[2] + " to " + to_text(f54_resized.width) + "x" + to_text(f54_resized.height))
        end
        if f54_command is "rename-id" then
            if length(f54_arguments) < 4 then
                give back error_result("rename-id needs <file> <old id> <new id>.")
            end
            set f54_loaded to load_document(f54_arguments[1])
            if f54_loaded.ok is no then
                give back error_result(f54_loaded.error)
            end
            set f54_renamed to rename_node_id(f54_loaded.doc, f54_arguments[2], f54_arguments[3])
            if f54_renamed.ok is no then
                give back error_result(f54_renamed.error)
            end
            set f54_saved to save_document(f54_arguments[1], f54_renamed.doc)
            if f54_saved.ok is no then
                give back error_result(f54_saved.error)
            end
            set f54_new_node to find_node(f54_renamed.doc, sanitize_id(f54_arguments[3]))
            give back ok_result("Renamed node " + f54_arguments[2] + " to " + f54_new_node.id)
        end
        if f54_command is "label-edge" then
            if length(f54_arguments) < 4 then
                give back error_result("label-edge needs <file> <edge-id> <label>.")
            end
            set f54_loaded to load_document(f54_arguments[1])
            if f54_loaded.ok is no then
                give back error_result(f54_loaded.error)
            end
            set f54_label to join_range(f54_arguments, 3, length(f54_arguments))
            set f54_relabeled to relabel_edge(f54_loaded.doc, f54_arguments[2], f54_label)
            if f54_relabeled.ok is no then
                give back error_result(f54_relabeled.error)
            end
            set f54_saved to save_document(f54_arguments[1], f54_relabeled.doc)
            if f54_saved.ok is no then
                give back error_result(f54_saved.error)
            end
            give back ok_result("Relabeled edge " + f54_arguments[2])
        end
        if f54_command is "clear" then
            if length(f54_arguments) < 2 then
                give back error_result("clear needs a file path.")
            end
            set f54_loaded to load_document(f54_arguments[1])
            if f54_loaded.ok is no then
                give back error_result(f54_loaded.error)
            end
            set f54_doc to clear_document(f54_loaded.doc)
            if length(f54_arguments) > 2 then
                set f54_doc to set_document_title(f54_doc, join_range(f54_arguments, 2, length(f54_arguments)))
            end
            set f54_saved to save_document(f54_arguments[1], f54_doc)
            if f54_saved.ok is no then
                give back error_result(f54_saved.error)
            end
            give back ok_result("Cleared " + f54_arguments[1])
        end
        if f54_command is "copy" then
            if length(f54_arguments) < 3 then
                give back error_result("copy needs <source> <destination>.")
            end
            set f54_copied to copy_document(f54_arguments[1], f54_arguments[2])
            if f54_copied.ok is no then
                give back error_result(f54_copied.error)
            end
            set f54_report to ok_result("Copied " + f54_arguments[1] + " to " + f54_arguments[2])
            set f54_report.warnings to f54_copied.warnings
            give back f54_report
        end
        if f54_command is "connect" then
            if length(f54_arguments) < 4 then
                give back error_result("connect needs <file> <from> <to> [label].")
            end
            set f54_loaded to load_document(f54_arguments[1])
            if f54_loaded.ok is no then
                give back error_result(f54_loaded.error)
            end
            if find_node(f54_loaded.doc, f54_arguments[2]) is nothing then
                give back error_result("Unknown node: " + f54_arguments[2])
            end
            if find_node(f54_loaded.doc, f54_arguments[3]) is nothing then
                give back error_result("Unknown node: " + f54_arguments[3])
            end
            set f54_label to join_range(f54_arguments, 4, length(f54_arguments))
            set f54_doc to connect(f54_loaded.doc, f54_arguments[2], f54_arguments[3], f54_label)
            if length(f54_doc.edges) is length(f54_loaded.doc.edges) then
                give back error_result("Diagram already has the maximum number of edges.")
            end
            set f54_added to f54_doc.edges[length(f54_doc.edges) - 1]
            set f54_saved to save_document(f54_arguments[1], f54_doc)
            if f54_saved.ok is no then
                give back error_result(f54_saved.error)
            end
            give back ok_result("Connected " + f54_arguments[2] + " -> " + f54_arguments[3] + " as " + f54_added.id)
        end
        if f54_command is "disconnect" then
            if length(f54_arguments) < 3 then
                give back error_result("disconnect needs <file> <edge-id>.")
            end
            set f54_loaded to load_document(f54_arguments[1])
            if f54_loaded.ok is no then
                give back error_result(f54_loaded.error)
            end
            if find_edge(f54_loaded.doc, f54_arguments[2]) is nothing then
                give back error_result("Unknown edge: " + f54_arguments[2])
            end
            set f54_doc to disconnect(f54_loaded.doc, f54_arguments[2])
            set f54_saved to save_document(f54_arguments[1], f54_doc)
            if f54_saved.ok is no then
                give back error_result(f54_saved.error)
            end
            give back ok_result("Disconnected " + f54_arguments[2])
        end
        if f54_command is "title" then
            if length(f54_arguments) < 3 then
                give back error_result("title needs <file> <new title>.")
            end
            set f54_loaded to load_document(f54_arguments[1])
            if f54_loaded.ok is no then
                give back error_result(f54_loaded.error)
            end
            set f54_title to join_range(f54_arguments, 2, length(f54_arguments))
            set f54_doc to set_document_title(f54_loaded.doc, f54_title)
            set f54_saved to save_document(f54_arguments[1], f54_doc)
            if f54_saved.ok is no then
                give back error_result(f54_saved.error)
            end
            give back ok_result("Title set to " + f54_doc.title)
        end
        if f54_command is "duplicate" then
            if length(f54_arguments) < 5 then
                give back error_result("duplicate needs <file> <id> <x> <y> [label].")
            end
            set f54_loaded to load_document(f54_arguments[1])
            if f54_loaded.ok is no then
                give back error_result(f54_loaded.error)
            end
            if find_node(f54_loaded.doc, f54_arguments[2]) is nothing then
                give back error_result("Unknown node: " + f54_arguments[2])
            end
            set f54_label to join_range(f54_arguments, 5, length(f54_arguments))
            set f54_duplicated to duplicate_node(f54_loaded.doc, f54_arguments[2], f54_arguments[3], f54_arguments[4], f54_label)
            if f54_duplicated.node is nothing then
                give back error_result("Diagram already has the maximum number of nodes.")
            end
            set f54_saved to save_document(f54_arguments[1], f54_duplicated.doc)
            if f54_saved.ok is no then
                give back error_result(f54_saved.error)
            end
            give back ok_result("Duplicated " + f54_arguments[2] + " as " + f54_duplicated.node.id)
        end
        if f54_command is "validate" then
            if length(f54_arguments) < 2 then
                give back error_result("validate needs a file path.")
            end
            set f54_loaded to load_document(f54_arguments[1])
            if f54_loaded.ok is no then
                give back error_result(f54_loaded.error)
            end
            set f54_issues to validate_document(f54_loaded.doc)
            if length(f54_issues) is 0 then
                set f54_report to ok_result("Valid diagram: " + to_text(length(f54_loaded.doc.nodes)) + " node(s), " + to_text(length(f54_loaded.doc.edges)) + " edge(s)")
                set f54_report.warnings to f54_loaded.warnings
                give back f54_report
            end
            set f54_lines to ["Diagram has " + to_text(length(f54_issues)) + " issue(s):"]
            for each f54_issue in f54_issues
                set f54_lines to push(f54_lines, "warning: " + f54_issue)
            end
            set f54_report to ok_result(text.join(f54_lines, "\n"))
            set f54_report.warnings to chain(f54_loaded.warnings, f54_issues)
            give back f54_report
        end
        if f54_command is "stats" then
            if length(f54_arguments) < 2 then
                give back error_result("stats needs a file path.")
            end
            set f54_loaded to load_document(f54_arguments[1])
            if f54_loaded.ok is no then
                give back error_result(f54_loaded.error)
            end
            set f54_report to ok_result(stats_document(f54_loaded.doc))
            set f54_report.warnings to f54_loaded.warnings
            give back f54_report
        end
        if f54_command is "topo" then
            if length(f54_arguments) < 2 then
                give back error_result("topo needs a file path.")
            end
            set f54_loaded to load_document(f54_arguments[1])
            if f54_loaded.ok is no then
                give back error_result(f54_loaded.error)
            end
            set f54_order to topological_order(f54_loaded.doc)
            if f54_order.ok is no then
                give back error_result("Diagram has a cycle involving: " + text.join(f54_order.cycle, ", "))
            end
            if length(f54_order.order) is 0 then
                give back ok_result("(empty diagram)")
            end
            give back ok_result(text.join(f54_order.order, " -> "))
        end
        if f54_command is "lock-status" then
            if length(f54_arguments) < 2 then
                give back error_result("lock-status needs a file path.")
            end
            set f54_lock_path to default_lock_path(f54_arguments[1])
            set f54_status to lock_status(f54_lock_path, "/proc")
            if f54_status.ok is no then
                give back error_result(f54_status.message)
            end
            if f54_status.exists is no then
                give back ok_result("No lock for " + f54_arguments[1])
            end
            if f54_status.owner is nothing then
                give back ok_result("Lock " + f54_lock_path + " is unreadable and reclaimable")
            end
            set f54_label to "Lock " + vc_cli_line(f54_lock_path) + " held by pid " + to_text(f54_status.owner.pid) + " session " + vc_cli_line(f54_status.owner.session)
            if f54_status.stale is yes then
                set f54_label to f54_label + " (stale)"
            else
                set f54_label to f54_label + " (live)"
            end
            give back ok_result(f54_label)
        end
        if f54_command is "snapshot" then
            if length(f54_arguments) < 2 then
                give back error_result("snapshot needs a file path.")
            end
            set f54_keep to DEFAULT_SNAPSHOT_COUNT
            if length(f54_arguments) > 2 then
                if is_integer_text(f54_arguments[2]) is no then
                    give back error_result("snapshot needs a whole-number keep count.")
                end
                set f54_keep to to_int_or(f54_arguments[2], DEFAULT_SNAPSHOT_COUNT)
            end
            set f54_snapshot to snapshot_document(f54_arguments[1], f54_keep)
            if f54_snapshot.ok is no then
                give back error_result(f54_snapshot.error)
            end
            give back ok_result("Snapshot " + vc_cli_line(f54_snapshot.path) + " (" + to_text(f54_snapshot.pruned) + " pruned)")
        end
        if f54_command is "snapshots" then
            if length(f54_arguments) < 2 then
                give back error_result("snapshots needs a file path.")
            end
            set f54_snap_names to list_snapshots(f54_arguments[1])
            if length(f54_snap_names) is 0 then
                give back ok_result("(no snapshots for " + f54_arguments[1] + ")")
            end
            give back ok_result(text.join(f54_snap_names, "\n"))
        end
        if f54_command is "restore-snapshot" then
            if length(f54_arguments) < 3 then
                give back error_result("restore-snapshot needs <file> <snapshot>.")
            end
            set f54_restore_snap to restore_snapshot(f54_arguments[1], f54_arguments[2])
            if f54_restore_snap.ok is no then
                give back error_result(f54_restore_snap.error)
            end
            set f54_message to "Restored " + f54_arguments[1] + " from " + f54_restore_snap.path
            if f54_restore_snap.backup is not "" then
                set f54_message to f54_message + " (previous state in " + f54_restore_snap.backup + ")"
            end
            set f54_report to ok_result(f54_message)
            set f54_report.warnings to f54_restore_snap.warnings
            give back f54_report
        end
        if f54_command is "diff" then
            if length(f54_arguments) < 3 then
                give back error_result("diff needs <left> <right>.")
            end
            set f54_diff_left to load_document(f54_arguments[1])
            if f54_diff_left.ok is no then
                give back error_result(f54_diff_left.error)
            end
            set f54_diff_right to load_document(f54_arguments[2])
            if f54_diff_right.ok is no then
                give back error_result(f54_diff_right.error)
            end
            set f54_difference to diff_documents(f54_diff_left.doc, f54_diff_right.doc)
            if f54_difference.changes is 0 then
                set f54_report to ok_result("No differences.")
            else
                set f54_report to ok_result(text.join(f54_difference.lines, "\n"))
            end
            set f54_report.warnings to chain(f54_diff_left.warnings, f54_diff_right.warnings)
            give back f54_report
        end
        if f54_command is "fingerprint" then
            if length(f54_arguments) < 2 then
                give back error_result("fingerprint needs a file path.")
            end
            set f54_fp to load_document(f54_arguments[1])
            if f54_fp.ok is no then
                give back error_result(f54_fp.error)
            end
            set f54_fp_line to "fingerprint " + document_digest(f54_fp.doc) + " nodes " + to_text(length(f54_fp.doc.nodes)) + " edges " + to_text(length(f54_fp.doc.edges))
            set f54_report to ok_result(f54_fp_line)
            set f54_report.warnings to f54_fp.warnings
            give back f54_report
        end
        if f54_command is "gc" then
            if length(f54_arguments) < 2 then
                give back error_result("gc needs a file path.")
            end
            set f54_gc to gc_orphans(f54_arguments[1], "/proc")
            if f54_gc.ok is no then
                give back error_result(f54_gc.error)
            end
            give back ok_result("Removed " + to_text(f54_gc.removed) + " orphan temporary file(s); kept " + to_text(f54_gc.kept))
        end
        if f54_command is "backup" then
            if length(f54_arguments) < 2 then
                give back error_result("backup needs a file path.")
            end
            if files.exists(f54_arguments[1]) is no then
                give back error_result("No such file: " + f54_arguments[1])
            end
            set f54_backed to backup_document(f54_arguments[1])
            if f54_backed.ok is no then
                give back error_result(f54_backed.error)
            end
            give back ok_result("Backed up to " + f54_backed.path)
        end
        if f54_command is "restore" then
            if length(f54_arguments) < 2 then
                give back error_result("restore needs a file path.")
            end
            set f54_backup_path to f54_arguments[1] + BACKUP_SUFFIX
            if files.exists(f54_backup_path) is no then
                give back error_result("No backup found: " + f54_backup_path)
            end
            set f54_backup to load_document(f54_backup_path)
            if f54_backup.ok is no then
                give back error_result("Cannot restore: " + f54_backup.error)
            end
            set f54_saved to save_document(f54_arguments[1], f54_backup.doc)
            if f54_saved.ok is no then
                give back error_result(f54_saved.error)
            end
            give back ok_result("Restored " + f54_arguments[1] + " from " + f54_backup_path)
        end
        if f54_command is "recover" then
            if length(f54_arguments) < 2 then
                give back error_result("recover needs a file path.")
            end
            set f54_recovered to load_or_recover_document(f54_arguments[1])
            if f54_recovered.ok is no then
                give back error_result(f54_recovered.message)
            end
            if f54_recovered.recovered is no then
                give back ok_result("Diagram is intact: " + f54_arguments[1])
            end
            set f54_message to "Recovered " + f54_arguments[1]
            if f54_recovered.source is "backup" then
                set f54_message to f54_message + " from " + f54_recovered.backup
            end
            if f54_recovered.quarantine is not "" then
                set f54_message to f54_message + " (quarantined to " + f54_recovered.quarantine + ")"
            end
            set f54_report to ok_result(f54_message)
            set f54_report.warnings to f54_recovered.warnings
            give back f54_report
        end
        give back error_result("Unknown command: " + f54_arguments[0])
    end

    to run_unlocked(f54_arguments)
        set ru_result to run_unlocked_inner(f54_arguments)
        if not is_record(ru_result) then
            give back error_result("Unexpected failure")
        end
        set ru_output_lines to text.split(to_text(ru_result.output), "\n")
        set ru_clean_lines to []
        for each ru_line in ru_output_lines
            set ru_clean_lines to push(ru_clean_lines, vc_cli_line(ru_line))
        end
        set ru_warnings_clean to []
        if is_list(ru_result.warnings) then
            for each ru_warning in ru_result.warnings
                set ru_warnings_clean to push(ru_warnings_clean, vc_cli_line(ru_warning))
            end
        end
        give back {
            ok: ru_result.ok,
            output: text.join(ru_clean_lines, "\n"),
            error: vc_cli_line(ru_result.error),
            warnings: ru_warnings_clean
        }
    end

    to run(f54_arguments)
        if not is_list(f54_arguments) then
            give back error_result("No command given.")
        end
        set rv_args to vc_text_arguments(f54_arguments)
        if length(rv_args) is 0 then
            give back error_result("No command given.")
        end
        if rv_args[0] is "--" then
            set rv_args to skip(rv_args, 1)
        end
        if length(rv_args) is 0 then
            give back error_result("No command given.")
        end
        set rv_command to lowercase(rv_args[0])
        if rv_command is "version" or rv_command is "--version" or rv_command is "-V" or rv_command is "-v" then
            give back ok_result(APP_NAME + " " + APP_VERSION)
        end
        set rv_command to canonical_command(rv_args[0])
        set rv_mutating to no
        if rv_command is in ["init", "add", "move", "resize", "rename", "rename-id", "remove", "connect", "disconnect", "label-edge", "clear", "copy", "title", "duplicate", "backup", "recover", "restore", "snapshot", "restore-snapshot", "gc"] then
            set rv_mutating to yes
        end
        if rv_mutating is no or length(rv_args) < 2 then
            give back run_unlocked(rv_args)
        end
        set rv_path to to_text(rv_args[1])
        set rv_lock_target to rv_path
        if rv_command is "copy" and length(rv_args) > 2 then
            set rv_lock_target to to_text(rv_args[2])
        end
        set rv_pid to current_pid()
        set rv_session to new_session(rv_pid)
        set rv_lock_path to default_lock_path(rv_lock_target)
        set rv_acquired to acquire_lock(rv_lock_path, rv_pid, rv_session, "/proc")
        if rv_acquired.ok is no then
            give back error_result(rv_acquired.message)
        end
        set rv_warnings to []
        set rv_probe_source to yes
        if rv_command is "copy" or rv_command is "recover" or rv_command is "restore" or rv_command is "backup" or rv_command is "snapshot" or rv_command is "gc" then
            set rv_probe_source to no
        end
        if rv_probe_source is yes and files.exists(rv_path) is yes then
            set rv_probe to load_document(rv_path)
            if rv_probe.ok is no and rv_probe.kind is "parse" then
                set rv_recovery to load_or_recover_document(rv_path)
                if rv_recovery.ok is no then
                    release_lock(rv_lock_path, rv_pid, rv_session)
                    give back error_result(rv_recovery.message)
                end
                set rv_advisory to "Recovered from a corrupt diagram."
                if rv_recovery.quarantine is not "" then
                    set rv_advisory to rv_advisory + " Backup saved to " + rv_recovery.quarantine + "."
                end
                if rv_recovery.source is "backup" then
                    set rv_advisory to rv_advisory + " Restored from " + rv_recovery.backup + "."
                end
                set rv_warnings to push(rv_warnings, rv_advisory)
            end
            if rv_probe.ok is yes then
                set rv_warnings to chain(rv_warnings, rv_probe.warnings)
            end
        end
        set rv_result to {ok: no, output: "", error: "", warnings: []}
        try
            set rv_result to run_unlocked(rv_args)
        catch error of Error rv_problem
            set rv_result to error_result("Unexpected failure: " + to_text(rv_problem.message))
        end
        set rv_released to release_lock(rv_lock_path, rv_pid, rv_session)
        if rv_released.ok is no then
            set rv_warnings to push(rv_warnings, rv_released.message)
        end
        set rv_result.warnings to chain(rv_warnings, rv_result.warnings)
        give back rv_result
    end

    to main(f55_arguments)
        set f55_result to run(f55_arguments)
        if f55_result.ok is no then
            console.error("Error: " + f55_result.error)
            for each f55_warning in f55_result.warnings
                console.error("Warning: " + f55_warning)
            end
            give back nothing
        end
        if f55_result.output is not "" then
            say f55_result.output
        end
        for each f55_warning in f55_result.warnings
            console.error("Warning: " + f55_warning)
        end
        give back nothing
    end

    export all
end
