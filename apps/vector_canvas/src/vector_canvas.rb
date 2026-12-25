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
    constant MAX_LINE_BYTES to 16384
    // Keep every serialized label comfortably inside MAX_LINE_BYTES even after
    // the longest directive prefix (edge ids, coordinates, separators).
    constant MAX_LABEL_BYTES to MAX_LINE_BYTES - 256
    constant MAX_WARNING_TOKEN to 80
    constant MAX_WARNINGS to 100
    constant MAX_VALIDATION_ISSUES to 100
    constant MAX_DIFF_LINES to 4096
    constant MAX_SNAPSHOT_SCAN to 2048
    constant MAX_DIRECTORY_ENTRIES to MAX_SNAPSHOT_SCAN * 2
    constant MAX_SNAPSHOT_SECONDS to 999999999999999
    constant MAX_LOCK_BYTES to 16384
    constant MAX_LOCK_SESSION_CHARS to 128
    constant MAX_LOCK_FIELD_CHARS to 64
    constant MAX_PROC_START_BYTES to 4096
    constant MAX_CLI_DIAGNOSTIC_CHARS to 256
    constant MAX_POINTS to 100000
    constant MAX_SVG_BYTES to 1048576

    // Module-scope cache for the control-character regex pattern so parsing
    // and rendering thousands of labels does not rebuild it per call.
    set vc_control_pattern_cache to ""
    // Descriptor-backed directory anchors registered by verified pins. Only
    // canonical /proc/self/fd/<N> parent descriptors present here may be used
    // as the parent of an internal anchored child path.
    set vc_active_anchors to []
    // Reusable cell builder used while rendering. Redblue lists are copied by
    // push and by function arguments/returns, so hot render loops append in
    // place through this module-scope builder instead of growing lists with
    // push on every cell.
    set vc_cell_builder to []
    set vc_cell_builder_overflow to no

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
            // A finite value beyond the literal range still satisfies
            // x - x == 0; infinities produce NaN here and are rejected.
            if f2n_value - f2n_value is 0 then
                give back yes
            end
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
    // Walks bounded character chunks once (linear in input size) instead of
    // materializing the full byte encoding of an untrusted string.
    to vc_text_exceeds_byte_limit(value, limit)
        if is_finite_number(limit) is no then
            give back yes
        end
        set tebl_limit to floor(limit)
        if tebl_limit < 0 then
            give back yes
        end
        set tebl_text to to_text(value)
        set tebl_n to length(tebl_text)
        set tebl_off to 0
        set tebl_used to 0
        while tebl_off < tebl_n
            set tebl_take to 4096
            if tebl_off + tebl_take > tebl_n then
                set tebl_take to tebl_n - tebl_off
            end
            set tebl_chunk to text.slice(tebl_text, tebl_off, tebl_take)
            set tebl_bytes to 0
            try
                set tebl_bytes to length(bytes.from_text(tebl_chunk))
            catch tebl_encode_error
                give back yes
            end
            set tebl_used to tebl_used + tebl_bytes
            if tebl_used > tebl_limit then
                give back yes
            end
            set tebl_off to tebl_off + tebl_take
        end
        give back no
    end

    to vc_truncate_text_bytes(value, limit)
        set ttb_text to to_text(value)
        if is_finite_number(limit) is no then
            give back ""
        end
        set ttb_limit to floor(limit)
        if ttb_limit <= 0 then
            give back ""
        end
        set ttb_len to length(ttb_text)
        set ttb_off to 0
        set ttb_used to 0
        while ttb_off < ttb_len
            set ttb_take to 4096
            if ttb_off + ttb_take > ttb_len then
                set ttb_take to ttb_len - ttb_off
            end
            set ttb_chunk to text.slice(ttb_text, ttb_off, ttb_take)
            set ttb_chunk_bytes to []
            try
                set ttb_chunk_bytes to bytes.from_text(ttb_chunk)
            catch ttb_chunk_error
                give back text.slice(ttb_text, 0, ttb_off)
            end
            set ttb_chunk_len to length(ttb_chunk_bytes)
            if ttb_used + ttb_chunk_len <= ttb_limit then
                set ttb_used to ttb_used + ttb_chunk_len
                set ttb_off to ttb_off + ttb_take
            else
                set ttb_remain to ttb_limit - ttb_used
                set ttb_b to 0
                set ttb_keep to 0
                while ttb_b < ttb_chunk_len
                    set ttb_b0 to ttb_chunk_bytes[ttb_b]
                    set ttb_seq to 1
                    if ttb_b0 >= 194 and ttb_b0 <= 223 then
                        set ttb_seq to 2
                    else if ttb_b0 >= 224 and ttb_b0 <= 239 then
                        set ttb_seq to 3
                    else if ttb_b0 >= 240 and ttb_b0 <= 244 then
                        set ttb_seq to 4
                    end
                    if ttb_b + ttb_seq > ttb_remain then
                        break
                    end
                    set ttb_b to ttb_b + ttb_seq
                    set ttb_keep to ttb_keep + 1
                end
                give back text.slice(ttb_text, 0, ttb_off + ttb_keep)
            end
        end
        give back ttb_text
    end

    // Validate one UTF-8 sequence at a byte offset and return its length, or
    // 0 for a continuation byte, overlong form, surrogate, or out-of-range
    // code point.
    to vc_utf8_sequence_size(value, index)
        if not is_list(value) or is_finite_number(index) is no then
            give back 0
        end
        set vus_i to floor(index)
        if vus_i is not index then
            give back 0
        end
        set vus_n to length(value)
        if vus_i < 0 or vus_i >= vus_n then
            give back 0
        end
        set vus_b0 to value[vus_i]
        if not is_number(vus_b0) then
            give back 0
        end
        if floor(vus_b0) is not vus_b0 then
            give back 0
        end
        if vus_b0 < 0 or vus_b0 > 255 then
            give back 0
        end
        if vus_b0 <= 127 then
            give back 1
        end
        set vus_need to 0
        if vus_b0 >= 194 and vus_b0 <= 223 then
            set vus_need to 2
        else if vus_b0 >= 224 and vus_b0 <= 239 then
            set vus_need to 3
        else if vus_b0 >= 240 and vus_b0 <= 244 then
            set vus_need to 4
        else
            give back 0
        end
        if vus_i + vus_need > vus_n then
            give back 0
        end
        set vus_b1 to value[vus_i + 1]
        if not is_number(vus_b1) then
            give back 0
        end
        if floor(vus_b1) is not vus_b1 then
            give back 0
        end
        if vus_b1 < 128 or vus_b1 > 191 then
            give back 0
        end
        if vus_need is 2 then
            give back 2
        end
        if vus_b0 is 224 and vus_b1 < 160 then
            give back 0
        end
        if vus_b0 is 237 and vus_b1 > 159 then
            give back 0
        end
        if vus_b0 is 240 and vus_b1 < 144 then
            give back 0
        end
        if vus_b0 is 244 and vus_b1 > 143 then
            give back 0
        end
        set vus_b2 to value[vus_i + 2]
        if not is_number(vus_b2) then
            give back 0
        end
        if floor(vus_b2) is not vus_b2 then
            give back 0
        end
        if vus_b2 < 128 or vus_b2 > 191 then
            give back 0
        end
        if vus_need is 3 then
            give back 3
        end
        set vus_b3 to value[vus_i + 3]
        if not is_number(vus_b3) then
            give back 0
        end
        if floor(vus_b3) is not vus_b3 then
            give back 0
        end
        if vus_b3 < 128 or vus_b3 > 191 then
            give back 0
        end
        give back 4
    end

    // Trim a byte list back to its longest valid UTF-8 prefix so byte
    // truncation never splits a multi-byte character and malformed input
    // never reaches bytes.text unchecked.
    to vc_trim_utf8_bytes(value)
        if not is_list(value) then
            give back []
        end
        set tub_n to length(value)
        set tub_i to 0
        while tub_i < tub_n
            set tub_size to vc_utf8_sequence_size(value, tub_i)
            if tub_size <= 0 then
                give back take(value, tub_i)
            end
            set tub_i to tub_i + tub_size
        end
        give back value
    end

    // Convert arbitrary bytes to text, replacing each malformed byte with
    // U+FFFD instead of letting the runtime throw.
    to vc_bytes_to_text_safe(value)
        if not is_list(value) then
            give back ""
        end
        set vbt_parts to []
        set vbt_chunk to []
        set vbt_repl to bytes.text([239, 191, 189])
        set vbt_i to 0
        set vbt_n to length(value)
        while vbt_i < vbt_n
            set vbt_size to vc_utf8_sequence_size(value, vbt_i)
            if vbt_size > 0 then
                set vbt_k to 0
                while vbt_k < vbt_size
                    append("vbt_chunk", value[vbt_i + vbt_k])
                    set vbt_k to vbt_k + 1
                end
                set vbt_i to vbt_i + vbt_size
            else
                if length(vbt_chunk) > 0 then
                    try
                        append("vbt_parts", bytes.text(vbt_chunk))
                    catch vbt_flush_error
                        append("vbt_parts", vbt_repl)
                    end
                    set vbt_chunk to []
                end
                append("vbt_parts", vbt_repl)
                set vbt_i to vbt_i + 1
            end
        end
        if length(vbt_chunk) > 0 then
            try
                append("vbt_parts", bytes.text(vbt_chunk))
            catch vbt_tail_error
                append("vbt_parts", vbt_repl)
            end
        end
        give back text.join(vbt_parts, "")
    end

    // Cryptographically generated capability token. Core uuid.generate() is
    // the OS-backed UUID source used for lock nonces and reservation tokens;
    // random() is never used for security-sensitive values.
    to vc_secure_token_valid(token)
        if not is_text(token) then
            give back no
        end
        if length(token) is not 32 then
            give back no
        end
        if regex.is_match(token, "^[0-9a-f]+$") is no then
            give back no
        end
        if text.slice(token, 12, 1) is not "4" then
            give back no
        end
        set vstv_variant to text.slice(token, 16, 1)
        if vstv_variant is not "8" and vstv_variant is not "9" and vstv_variant is not "a" and vstv_variant is not "b" then
            give back no
        end
        give back yes
    end

    to vc_secure_token()
        try
            set vst_raw to lowercase(to_text(uuid.generate()))
            // Only accept RFC 4122 version-4 UUIDs from the OS-backed source.
            // Validate component lengths and hex digits without relying on
            // exact-count regex quantifiers (unsupported by the core engine).
            set vst_parts to text.split(vst_raw, "-")
            if length(vst_parts) is not 5 then
                give back ""
            end
            if length(vst_parts[0]) is not 8 or length(vst_parts[1]) is not 4 or length(vst_parts[2]) is not 4 or length(vst_parts[3]) is not 4 or length(vst_parts[4]) is not 12 then
                give back ""
            end
            for each vst_part in vst_parts
                if regex.is_match(vst_part, "^[0-9a-f]+$") is no then
                    give back ""
                end
            end
            set vst_token to text.replace(vst_raw, "-", "")
            if vc_secure_token_valid(vst_token) is no then
                give back ""
            end
            give back vst_token
        catch vst_error
        end
        give back ""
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
    to vc_control_pattern()
        // Build a single regex matching every code point that must be dropped
        // or replaced. Cache the pattern at module scope; clean labels take
        // this fast path instead of walking every byte on each call.
        if vc_control_pattern_cache is not "" then
            give back vc_control_pattern_cache
        end
        set vcp_lb to bytes.text([123])
        set vcp_rb to bytes.text([125])
        set vcp_hx to "\\x" + vcp_lb
        set vcp_out to "[\\x00-\\x1F\\x7F-\\x9F"
        set vcp_singles to ["AD", "34F", "61C", "180E", "FEFF"]
        for each vcp_single in vcp_singles
            set vcp_out to vcp_out + vcp_hx + vcp_single + vcp_rb
        end
        set vcp_ranges to [
            "200B-200F", "2028-202E", "2060-206F",
            "FE00-FE0F", "FFF9-FFFB", "FDD0-FDEF",
            "FFFE-FFFF", "1FFFE-1FFFF", "2FFFE-2FFFF", "3FFFE-3FFFF",
            "4FFFE-4FFFF", "5FFFE-5FFFF", "6FFFE-6FFFF", "7FFFE-7FFFF",
            "8FFFE-8FFFF", "9FFFE-9FFFF", "AFFFE-AFFFF", "BFFFE-BFFFF",
            "CFFFE-CFFFF", "DFFFE-DFFFF", "E0000-E007F", "E0100-E01EF",
            "EFFFE-EFFFF", "FFFFE-FFFFF", "10FFFE-10FFFF"
        ]
        for each vcp_range in vcp_ranges
            set vcp_bounds to text.split(vcp_range, "-")
            set vcp_out to vcp_out + vcp_hx + vcp_bounds[0] + vcp_rb + "-" + vcp_hx + vcp_bounds[1] + vcp_rb
        end
        set vc_control_pattern_cache to vcp_out + "]"
        give back vc_control_pattern_cache
    end

    to strip_control_chars(f5a_value)
        set f5a_text to to_text(f5a_value)
        set f5a_non_ascii to yes
        try
            set f5a_non_ascii to regex.is_match(f5a_text, "[^ -~]")
        catch f5a_ascii_error
            set f5a_non_ascii to yes
        end
        if f5a_non_ascii is no then
            give back f5a_text
        end
        set f5a_has_control to yes
        try
            set f5a_has_control to regex.is_match(f5a_text, vc_control_pattern())
        catch f5a_pattern_error
            set f5a_has_control to yes
        end
        if f5a_has_control is no then
            give back f5a_text
        end
        set f5a_raw to []
        try
            set f5a_raw to bytes.from_text(f5a_text)
        catch f5a_decode_error
            give back ""
        end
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
                append("f5a_out", 239)
                append("f5a_out", 191)
                append("f5a_out", 189)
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
                        append("f5a_out", f5a_raw[f5a_i + f5a_k])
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
        // Pre-cap untrusted text before replacement/control stripping so a
        // hostile multi-megabyte label cannot force unbounded pre-sanitize work.
        if length(f5_out) > MAX_LABEL_CHARS * 2 then
            set f5_out to text.slice(f5_out, 0, MAX_LABEL_CHARS * 2)
        end
        set f5_out to text.replace(f5_out, "\r", " ")
        set f5_out to text.replace(f5_out, "\n", " ")
        set f5_out to text.replace(f5_out, "\t", " ")
        set f5_out to strip_control_chars(f5_out)
        set f5_out to trim(f5_out)
        if length(f5_out) > MAX_LABEL_CHARS then
            set f5_out to trim(text.slice(f5_out, 0, MAX_LABEL_CHARS))
        end
        if vc_text_exceeds_byte_limit(f5_out, MAX_LABEL_BYTES) is yes then
            set f5_out to trim(vc_truncate_text_bytes(f5_out, MAX_LABEL_BYTES))
        end
        give back f5_out
    end

    // Canonical label serialization: labels are stored verbatim, including
    // repeated internal spaces, with a single escape exception. A label made
    // only of backslashes followed by "e" gains one leading backslash; the
    // one-backslash form "\e" is the explicit empty-label marker. This keeps
    // legacy omitted labels distinct from intentionally empty labels while
    // preserving every other label byte-for-byte without inflating bounded
    // labels.
    to vc_backslash_e_form(value)
        set vbe_text to to_text(value)
        set vbe_len to length(vbe_text)
        if vbe_len < 2 then
            give back no
        end
        if text.slice(vbe_text, vbe_len - 1, 1) is not "e" then
            give back no
        end
        set vbe_i to 0
        while vbe_i < vbe_len - 1
            if text.slice(vbe_text, vbe_i, 1) is not "\\" then
                give back no
            end
            set vbe_i to vbe_i + 1
        end
        give back yes
    end

    to vc_encode_label(value)
        set vel_text to to_text(value)
        if vel_text is "" then
            give back "\\e"
        end
        if vc_backslash_e_form(vel_text) is yes then
            give back "\\" + vel_text
        end
        give back vel_text
    end

    to vc_decode_label(value)
        set vdl_text to to_text(value)
        if vc_backslash_e_form(vdl_text) is no then
            give back vdl_text
        end
        if length(vdl_text) is 2 then
            give back ""
        end
        give back text.slice(vdl_text, 1, length(vdl_text) - 1)
    end

    to vc_is_empty_label_marker(value)
        set velm_text to to_text(value)
        if length(velm_text) is not 2 then
            give back no
        end
        if text.slice(velm_text, 0, 1) is not "\\" then
            give back no
        end
        if text.slice(velm_text, 1, 1) is not "e" then
            give back no
        end
        give back yes
    end

    // Split the first count whitespace-delimited tokens from a directive line
    // and return the untouched remainder so labels retain repeated internal
    // spaces instead of being collapsed by split_ws/join_range.
    to vc_split_directive(value, count)
        set vsdir_text to to_text(value)
        set vsdir_len to length(vsdir_text)
        set vsdir_need to to_int_or(count, 0)
        set vsdir_tokens to []
        set vsdir_i to 0
        while length(vsdir_tokens) < vsdir_need and vsdir_i < vsdir_len
            set vsdir_ch to text.slice(vsdir_text, vsdir_i, 1)
            while vsdir_i < vsdir_len and (vsdir_ch is " " or vsdir_ch is "\t" or vsdir_ch is "\r" or vsdir_ch is "\n")
                set vsdir_i to vsdir_i + 1
                if vsdir_i < vsdir_len then
                    set vsdir_ch to text.slice(vsdir_text, vsdir_i, 1)
                end
            end
            if vsdir_i < vsdir_len then
                set vsdir_start to vsdir_i
                set vsdir_ch to text.slice(vsdir_text, vsdir_i, 1)
                while vsdir_i < vsdir_len and vsdir_ch is not " " and vsdir_ch is not "\t" and vsdir_ch is not "\r" and vsdir_ch is not "\n"
                    set vsdir_i to vsdir_i + 1
                    if vsdir_i < vsdir_len then
                        set vsdir_ch to text.slice(vsdir_text, vsdir_i, 1)
                    end
                end
                set vsdir_tokens to push(vsdir_tokens, text.slice(vsdir_text, vsdir_start, vsdir_i - vsdir_start))
            end
        end
        set vsdir_ch to ""
        while vsdir_i < vsdir_len
            set vsdir_ch to text.slice(vsdir_text, vsdir_i, 1)
            if vsdir_ch is " " or vsdir_ch is "\t" or vsdir_ch is "\r" or vsdir_ch is "\n" then
                set vsdir_i to vsdir_i + 1
            else
                break
            end
        end
        set vsdir_rest to ""
        if vsdir_i < vsdir_len then
            set vsdir_rest to text.slice(vsdir_text, vsdir_i, vsdir_len - vsdir_i)
        end
        give back {tokens: vsdir_tokens, rest: vsdir_rest}
    end

    to vc_text_byte_length_safe(value)
        set vbls_len to -1
        try
            set vbls_len to length(bytes.from_text(to_text(value)))
        catch vbls_error
            set vbls_len to -1
        end
        give back vbls_len
    end

    to vc_cli_line(value)
        set vcl_out to to_text(value)
        set vcl_out to text.replace(vcl_out, "\r", " ")
        set vcl_out to text.replace(vcl_out, "\n", " ")
        set vcl_out to text.replace(vcl_out, "\t", " ")
        give back strip_control_chars(vcl_out)
    end

    // Keep diagnostic and whitespace tokenization bounded before any
    // whole-string replacement or escaping work runs on public input.
    to vc_cli_diagnostic(value)
        set vcd_raw to to_text(value)
        set vcd_truncated to no
        if length(vcd_raw) > MAX_CLI_DIAGNOSTIC_CHARS then
            set vcd_raw to text.slice(vcd_raw, 0, MAX_CLI_DIAGNOSTIC_CHARS)
            set vcd_truncated to yes
        end
        set vcd_text to vc_cli_line(vcd_raw)
        if length(vcd_text) > MAX_CLI_DIAGNOSTIC_CHARS then
            set vcd_text to text.slice(vcd_text, 0, MAX_CLI_DIAGNOSTIC_CHARS)
            set vcd_truncated to yes
        end
        if vcd_truncated is yes then
            give back vcd_text + "..."
        end
        give back vcd_text
    end

    // path.list materializes every directory name before any caller-side cap
    // can run; core exposes no streaming/readdir-with-limit primitive. Every
    // caller passes the tightest bound it can retain, clamps to
    // MAX_DIRECTORY_ENTRIES, and fails closed immediately after listing so no
    // caller sorts, scans, or retains an unbounded candidate set. The residual
    // pre-materialization allocation window remains tracked as
    // [BLOCKED_BY_CORE] VC-008 in docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md.
    to vc_directory_names_bounded(parent, limit)
        if not is_text(parent) or parent is "" then
            give back {ok: no, names: [], error: "invalid directory path"}
        end
        if not is_finite_number(limit) then
            give back {ok: no, names: [], error: "invalid directory entry limit"}
        end
        if limit < 1 then
            give back {ok: no, names: [], error: "invalid directory entry limit"}
        end
        set vdnb_limit to floor(limit)
        if vdnb_limit > MAX_DIRECTORY_ENTRIES then
            set vdnb_limit to MAX_DIRECTORY_ENTRIES
        end
        set vdnb_names to []
        try
            set vdnb_names to path.list(parent)
        catch vdnb_error
            give back {ok: no, names: [], error: "cannot list directory"}
        end
        if not is_list(vdnb_names) then
            give back {ok: no, names: [], error: "cannot list directory"}
        end
        if length(vdnb_names) > vdnb_limit then
            give back {ok: no, names: [], error: "directory has too many entries to scan safely"}
        end
        set vdnb_out to []
        for each vdnb_name in vdnb_names
            if is_text(vdnb_name) then
                set vdnb_out to push(vdnb_out, vdnb_name)
            end
        end
        give back {ok: yes, names: vdnb_out, error: ""}
    end

    to add_parse_warning(items, message)
        if not is_list(items) then
            give back []
        end
        if length(items) >= MAX_WARNINGS then
            give back items
        end
        if length(items) is MAX_WARNINGS - 1 then
            give back push(items, "additional warnings suppressed")
        end
        give back push(items, message)
    end

    to vc_add_validation_issue(items, message)
        if not is_list(items) then
            give back []
        end
        if length(items) >= MAX_VALIDATION_ISSUES then
            give back items
        end
        if length(items) is MAX_VALIDATION_ISSUES - 1 then
            give back push(items, "additional issues suppressed")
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
        set f5b_out to to_text(f5b_value)
        if length(f5b_out) > MAX_ID_CHARS * 4 then
            set f5b_out to text.slice(f5b_out, 0, MAX_ID_CHARS * 4)
        end
        set f5b_out to trim(strip_control_chars(f5b_out))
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
        if length(f5b3_text) > MAX_WARNING_TOKEN * 4 then
            set f5b3_text to text.slice(f5b3_text, 0, MAX_WARNING_TOKEN * 4)
        end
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
        set f5d_raw to []
        try
            set f5d_raw to bytes.from_text(to_text(f5d_value))
        catch f5d_decode_error
            give back []
        end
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
                    append("f5d_chunk", f5d_raw[f5d_i + f5d_k])
                    set f5d_k to f5d_k + 1
                end
                try
                    append("f5d_out", bytes.text(f5d_chunk))
                catch f5d_text_error
                    append("f5d_out", f5d_replacement)
                end
                set f5d_i to f5d_i + f5d_size
            else
                append("f5d_out", f5d_replacement)
                set f5d_i to f5d_i + 1
            end
        end
        give back f5d_out
    end

    to codepoint_of_char(f5e_value)
        set f5e_text to to_text(f5e_value)
        set f5e_raw to []
        try
            set f5e_raw to bytes.from_text(f5e_text)
        catch f5e_encode_error
            give back 0
        end
        set f5e_n to length(f5e_raw)
        if f5e_n <= 0 then
            give back 0
        end
        // Require exactly one complete, well-formed UTF-8 scalar value. This
        // rejects continuation bytes, overlongs, surrogates, and > U+10FFFF
        // before any code-point arithmetic or width classification.
        set f5e_size to vc_utf8_sequence_size(f5e_raw, 0)
        if f5e_size <= 0 or f5e_size is not f5e_n then
            give back 0
        end
        set f5e_b0 to f5e_raw[0]
        if f5e_n is 1 then
            give back f5e_b0
        end
        if f5e_n is 2 then
            give back (f5e_b0 % 32) * 64 + (f5e_raw[1] % 64)
        end
        if f5e_n is 3 then
            give back (f5e_b0 % 16) * 4096 + (f5e_raw[1] % 64) * 64 + (f5e_raw[2] % 64)
        end
        give back (f5e_b0 % 8) * 262144 + (f5e_raw[1] % 64) * 4096 + (f5e_raw[2] % 64) * 64 + (f5e_raw[3] % 64)
    end

    set vc_combining_ranges to [
        768, 879, 1155, 1161, 1425, 1469, 1471, 1471, 1473, 1474, 1476, 1477,
        1479, 1479, 1552, 1562, 1611, 1631, 1648, 1648, 1750, 1756, 1759, 1764,
        1767, 1768, 1770, 1773, 1809, 1809, 1840, 1866, 1958, 1968, 2027, 2035,
        2045, 2045, 2070, 2073, 2075, 2083, 2085, 2087, 2089, 2093, 2137, 2139,
        2199, 2207, 2250, 2273, 2275, 2307, 2362, 2362, 2364, 2364, 2366, 2383,
        2385, 2391, 2402, 2403, 2433, 2435, 2492, 2492, 2494, 2500, 2503, 2504,
        2507, 2509, 2519, 2519, 2530, 2531, 2558, 2558, 2561, 2563, 2620, 2620,
        2622, 2626, 2631, 2632, 2635, 2637, 2641, 2641, 2672, 2673, 2677, 2677,
        2689, 2691, 2748, 2748, 2750, 2757, 2759, 2761, 2763, 2765, 2786, 2787,
        2810, 2815, 2817, 2817, 2819, 2819, 2821, 2828, 2831, 2832, 2835, 2835,
        2837, 2837, 2856, 2856, 2858, 2864, 2866, 2867, 2869, 2873, 2876, 2876,
        2878, 2884, 2887, 2888, 2891, 2893, 2901, 2903, 2908, 2909, 2911, 2915,
        2918, 2927, 2946, 2946, 2948, 2948, 2951, 2954, 2958, 2960, 2962, 2965,
        2969, 2970, 2972, 2972, 2974, 2975, 2979, 2980, 2984, 2986, 2990, 3001,
        3006, 3010, 3014, 3016, 3018, 3021, 3024, 3024, 3031, 3031, 3072, 3073,
        3076, 3076, 3132, 3132, 3134, 3140, 3142, 3144, 3146, 3149, 3157, 3158,
        3170, 3171, 3201, 3203, 3260, 3260, 3262, 3268, 3270, 3272, 3274, 3277,
        3285, 3286, 3298, 3299, 3328, 3331, 3387, 3388, 3390, 3396, 3398, 3400,
        3402, 3405, 3415, 3415, 3426, 3427, 3457, 3459, 3530, 3530, 3535, 3540,
        3542, 3542, 3544, 3551, 3570, 3571, 3633, 3633, 3636, 3642, 3655, 3662,
        3761, 3761, 3764, 3772, 3784, 3790, 3864, 3865, 3893, 3893, 3895, 3895,
        3897, 3897, 3953, 3972, 3974, 3975, 3981, 3991, 3993, 4028, 4038, 4038,
        4141, 4144, 4146, 4151, 4153, 4154, 4157, 4158, 4184, 4185, 4190, 4192,
        4209, 4212, 4226, 4226, 4229, 4230, 4237, 4237, 4253, 4253, 4957, 4959,
        5906, 5908, 5938, 5940, 5970, 5971, 6002, 6003, 6068, 6099, 6109, 6109,
        6155, 6157, 6159, 6159, 6277, 6278, 6313, 6313, 6432, 6434, 6439, 6440,
        6450, 6450, 6457, 6459, 6679, 6680, 6683, 6683, 6742, 6742, 6744, 6750,
        6752, 6752, 6754, 6754, 6757, 6764, 6771, 6780, 6783, 6783, 6832, 6862,
        6912, 6915, 6964, 6964, 6966, 6970, 6972, 6972, 6978, 6978, 7019, 7027,
        7040, 7041, 7074, 7077, 7080, 7081, 7083, 7085, 7142, 7142, 7144, 7145,
        7149, 7149, 7151, 7153, 7212, 7219, 7222, 7223, 7376, 7378, 7380, 7392,
        7394, 7400, 7405, 7405, 7412, 7412, 7416, 7417, 7616, 7679, 8203, 8207,
        8234, 8238, 8288, 8292, 8294, 8303, 8400, 8432, 11503, 11505, 11647, 11647,
        11744, 11775, 12330, 12335, 12441, 12442, 42607, 42610, 42612, 42621, 42654, 42655,
        42736, 42737, 43010, 43010, 43014, 43014, 43019, 43019, 43045, 43046, 43052, 43052,
        43204, 43205, 43232, 43249, 43263, 43263, 43302, 43309, 43335, 43345, 43392, 43394,
        43443, 43443, 43446, 43449, 43452, 43453, 43493, 43493, 43561, 43566, 43569, 43570,
        43573, 43574, 43587, 43587, 43596, 43596, 43600, 43600, 43644, 43644, 43696, 43696,
        43698, 43700, 43703, 43704, 43710, 43711, 43713, 43713, 43756, 43757, 43766, 43766,
        44005, 44005, 44008, 44008, 44013, 44013, 64286, 64286, 65024, 65039, 65056, 65071,
        65438, 65439, 66045, 66045, 66272, 66272, 66422, 66426, 68097, 68099, 68101, 68102,
        68108, 68111, 68152, 68154, 68159, 68159, 68325, 68326, 68900, 68903, 68969, 68973,
        69291, 69292, 69372, 69375, 69446, 69456, 69506, 69509, 69633, 69633, 69688, 69702,
        69744, 69744, 69747, 69748, 69759, 69761, 69811, 69814, 69817, 69818, 69826, 69826,
        69888, 69890, 69927, 69931, 69933, 69940, 70003, 70003, 70016, 70017, 70070, 70078,
        70089, 70092, 70095, 70095, 70191, 70193, 70196, 70196, 70198, 70199, 70206, 70206,
        70209, 70209, 70367, 70367, 70371, 70378, 70400, 70401, 70459, 70460, 70462, 70464,
        70487, 70487, 70502, 70508, 70512, 70516, 70587, 70592, 70606, 70606, 70608, 70608,
        70610, 70610, 70625, 70626, 70712, 70719, 70722, 70724, 70726, 70726, 70750, 70750,
        70832, 70832, 70835, 70840, 70842, 70842, 70845, 70845, 70847, 70848, 70850, 70851,
        71087, 71087, 71090, 71093, 71100, 71101, 71103, 71104, 71132, 71133, 71219, 71226,
        71229, 71229, 71231, 71232, 71339, 71339, 71341, 71341, 71344, 71349, 71351, 71351,
        71453, 71453, 71455, 71455, 71458, 71461, 71463, 71467, 71724, 71724, 71727, 71735,
        71737, 71738, 71984, 71984, 71995, 71998, 72000, 72000, 72002, 72003, 72145, 72145,
        72148, 72151, 72154, 72155, 72160, 72160, 72164, 72164, 72193, 72202, 72243, 72249,
        72251, 72254, 72263, 72263, 72273, 72278, 72281, 72283, 72330, 72342, 72344, 72345,
        72752, 72758, 72760, 72765, 72767, 72767, 72850, 72871, 72874, 72880, 72882, 72883,
        72885, 72886, 73009, 73014, 73018, 73018, 73020, 73021, 73023, 73029, 73031, 73031,
        73098, 73102, 73104, 73105, 73107, 73111, 73459, 73462, 73472, 73473, 73526, 73530,
        73536, 73536, 73538, 73538, 73562, 73562, 73648, 73648, 78912, 78912, 78919, 78933,
        90398, 90415, 92160, 92160, 92912, 92916, 92976, 92982, 94031, 94031, 94095, 94098,
        94180, 94180, 113821, 113822, 118528, 118573, 118576, 118598, 119143, 119145, 119163, 119170,
        119173, 119179, 119210, 119213, 119362, 119364, 121344, 121398, 121403, 121452, 121461, 121461,
        121476, 121476, 121499, 121503, 121505, 121519, 122880, 122886, 122888, 122904, 122907, 122913,
        122915, 122916, 122918, 122922, 123023, 123023, 123184, 123190, 123566, 123566, 123628, 123631,
        124140, 124143, 124398, 124399, 125136, 125142, 125252, 125258, 917760, 917999
    ]
    set vc_wide_ranges to [
        4352, 4447, 9001, 9002, 11904, 12350, 12353, 19903, 19968, 42191, 43360, 43391,
        44032, 55215, 63744, 64255, 65040, 65049, 65072, 65103, 65280, 65376, 65504, 65510,
        126976, 127487, 127744, 129791, 131072, 262141
    ]

    // Sorted-range binary search over the generated Unicode width tables.
    // O(log n) per code point instead of walking a linear branch chain, so
    // hostile non-ASCII labels stay bounded.
    to vc_range_table_contains(table, cp)
        if not is_list(table) or is_finite_number(cp) is no then
            give back no
        end
        set vrtc_count to floor(length(table) / 2)
        set vrtc_lo to 0
        set vrtc_hi to vrtc_count - 1
        while vrtc_lo <= vrtc_hi
            set vrtc_mid to floor((vrtc_lo + vrtc_hi) / 2)
            set vrtc_start to table[vrtc_mid * 2]
            set vrtc_end to table[vrtc_mid * 2 + 1]
            if cp < vrtc_start then
                set vrtc_hi to vrtc_mid - 1
            else if cp > vrtc_end then
                set vrtc_lo to vrtc_mid + 1
            else
                give back yes
            end
        end
        give back no
    end

    to is_combining_codepoint(f5f_cp)
        give back vc_range_table_contains(vc_combining_ranges, f5f_cp)
    end

    to is_wide_codepoint(f5g_cp)
        give back vc_range_table_contains(vc_wide_ranges, f5g_cp)
    end
    to codepoint_display_width(f5h_cp)
        if not is_finite_number(f5h_cp) then
            give back 0
        end
        if f5h_cp <= 0 or f5h_cp > 1114111 then
            give back 0
        end
        if f5h_cp < 32 or (f5h_cp >= 127 and f5h_cp < 160) then
            give back 0
        end
        if f5h_cp < 127 then
            give back 1
        end
        if f5h_cp < 768 then
            give back 1
        end
        if is_combining_codepoint(f5h_cp) is yes then
            give back 0
        end
        // Huge Unicode gaps contain no combining marks once the generated
        // combining table above has ruled them out. Avoid walking the wide
        // table for ordinary CJK and emoji labels.
        if (f5h_cp >= 12444 and f5h_cp <= 42606) or (f5h_cp >= 119365 and f5h_cp <= 917759) then
            if is_wide_codepoint(f5h_cp) is yes then
                give back 2
            end
            give back 1
        end
        if is_wide_codepoint(f5h_cp) is yes then
            give back 2
        end
        give back 1
    end

    to char_display_width(f5h_value)
        give back codepoint_display_width(codepoint_of_char(f5h_value))
    end

    to list_replace(f8_items, f8_index, f8_value)
        set f8_out to []
        if not is_list(f8_items) then
            give back f8_out
        end
        set f8_i to 0
        for each f8_item in f8_items
            if f8_i is f8_index then
                append("f8_out", f8_value)
            else
                append("f8_out", f8_item)
            end
            set f8_i to f8_i + 1
        end
        give back f8_out
    end

    // Return the first index of a value in a list, or -1 when absent. Plain
    // list membership is native, so callers use contains() as the fast path
    // and only scan when they actually need to replace an existing entry.
    to vc_list_index_value(items, target)
        if not is_list(items) then
            give back -1
        end
        set vli_i to 0
        for each vli_item in items
            if vli_item is target then
                give back vli_i
            end
            set vli_i to vli_i + 1
        end
        give back -1
    end

    // Small persistent bucket map used by hot document-graph paths. Redblue
    // lists are value-copied, and collections.put copies its entry list per
    // update; fixed buckets keep updates bounded while preserving the plain
    // value/record semantics used across this module.
    to vc_bucket_hash(key, count)
        set vbh_hash to 0
        if not is_text(key) then
            give back 0
        end
        if not is_number(count) then
            give back 0
        end
        if count <= 0 then
            give back 0
        end
        // Use a domain-separated SHA-256 prefix rather than a weak rolling
        // byte polynomial: crafted ids cannot be lined up into one bucket to
        // turn keyed lookups back into quadratic scans. Decoding one native
        // hex word avoids per-hex-digit text slicing on hot graph lookups.
        try
            set vbh_digest to hash.sha256(key)
            if length(vbh_digest) < 8 then
                give back length(key) % count
            end
            set vbh_bytes to hex.decode(text.slice(vbh_digest, 0, 8))
            if length(vbh_bytes) < 4 then
                give back length(key) % count
            end
            set vbh_hash to vbh_bytes[0] * 16777216 + vbh_bytes[1] * 65536 + vbh_bytes[2] * 256 + vbh_bytes[3]
            give back vbh_hash % count
        catch vbh_error
            give back length(key) % count
        end
    end

    to vc_bucket_map_new()
        set vbm_buckets to []
        set vbm_i to 0
        while vbm_i < 64
            append("vbm_buckets", [])
            set vbm_i to vbm_i + 1
        end
        give back {buckets: vbm_buckets, size: 0}
    end

    to vc_bucket_map_get(mapping, key)
        if not is_record(mapping) then
            give back {found: no, value: nothing}
        end
        if not is_list(mapping.buckets) then
            give back {found: no, value: nothing}
        end
        if length(mapping.buckets) is 0 then
            give back {found: no, value: nothing}
        end
        set vbg_bucket to mapping.buckets[vc_bucket_hash(key, length(mapping.buckets))]
        if not is_list(vbg_bucket) then
            give back {found: no, value: nothing}
        end
        for each vbg_pair in vbg_bucket
            if is_list(vbg_pair) then
                if length(vbg_pair) >= 2 then
                    if vbg_pair[0] is key then
                        give back {found: yes, value: vbg_pair[1]}
                    end
                end
            end
        end
        give back {found: no, value: nothing}
    end

    to vc_bucket_map_put(mapping, key, value)
        if not is_record(mapping) then
            set mapping to vc_bucket_map_new()
        else if not is_list(mapping.buckets) then
            set mapping to vc_bucket_map_new()
        else if length(mapping.buckets) is 0 then
            set mapping to vc_bucket_map_new()
        end
        set vbp_buckets to mapping.buckets
        set vbp_index to vc_bucket_hash(key, length(vbp_buckets))
        set vbp_bucket to vbp_buckets[vbp_index]
        if not is_list(vbp_bucket) then
            set vbp_bucket to []
        end
        set vbp_out to []
        set vbp_found to no
        for each vbp_pair in vbp_bucket
            set vbp_match to no
            if is_list(vbp_pair) then
                if length(vbp_pair) >= 2 then
                    if vbp_pair[0] is key then
                        set vbp_match to yes
                    end
                end
            end
            if vbp_match is yes then
                append("vbp_out", [key, value])
                set vbp_found to yes
            else
                append("vbp_out", vbp_pair)
            end
        end
        if vbp_found is no then
            append("vbp_out", [key, value])
        end
        set vbp_buckets to list_replace(vbp_buckets, vbp_index, vbp_out)
        set vbp_size to mapping.size
        if not is_number(vbp_size) then
            set vbp_size to 0
        end
        if vbp_found is no then
            set vbp_size to vbp_size + 1
        end
        give back {buckets: vbp_buckets, size: vbp_size}
    end

    to vc_bucket_map_adjust(mapping, key, delta)
        set vba_slot to vc_bucket_map_get(mapping, key)
        set vba_current to 0
        if vba_slot.found is yes then
            set vba_current to vba_slot.value
        end
        give back vc_bucket_map_put(mapping, key, vba_current + delta)
    end

    to display_chunks(f5i_value)
        // Decode UTF-8 bytes once and build each chunk incrementally. This is
        // linear in the label length and avoids per-character helper calls on
        // hostile combining-mark labels.
        set f5i_raw to []
        try
            set f5i_raw to bytes.from_text(to_text(f5i_value))
        catch f5i_decode_error
            give back []
        end
        set f5i_n to length(f5i_raw)
        set f5i_out to []
        set f5i_cur_bytes to []
        set f5i_cur_width to 0
        set f5i_has_cur to no
        set f5i_i to 0
        while f5i_i < f5i_n
            set f5i_b0 to f5i_raw[f5i_i]
            set f5i_size to 0
            set f5i_valid to no
            set f5i_cp to 65533
            if f5i_b0 <= 127 then
                set f5i_size to 1
                set f5i_valid to yes
                set f5i_cp to f5i_b0
            else if f5i_b0 >= 194 and f5i_b0 <= 223 then
                if f5i_i + 1 < f5i_n then
                    set f5i_b1 to f5i_raw[f5i_i + 1]
                    if f5i_b1 >= 128 and f5i_b1 <= 191 then
                        set f5i_size to 2
                        set f5i_valid to yes
                        set f5i_cp to (f5i_b0 - 192) * 64 + (f5i_b1 - 128)
                    end
                end
            else if f5i_b0 >= 224 and f5i_b0 <= 239 then
                if f5i_i + 2 < f5i_n then
                    set f5i_b1 to f5i_raw[f5i_i + 1]
                    set f5i_b2 to f5i_raw[f5i_i + 2]
                    set f5i_b1_ok to f5i_b1 >= 128 and f5i_b1 <= 191
                    if f5i_b0 is 224 then
                        set f5i_b1_ok to f5i_b1 >= 160 and f5i_b1 <= 191
                    else if f5i_b0 is 237 then
                        set f5i_b1_ok to f5i_b1 >= 128 and f5i_b1 <= 159
                    end
                    if f5i_b1_ok is yes and f5i_b2 >= 128 and f5i_b2 <= 191 then
                        set f5i_size to 3
                        set f5i_valid to yes
                        set f5i_cp to (f5i_b0 - 224) * 4096 + (f5i_b1 - 128) * 64 + (f5i_b2 - 128)
                    end
                end
            else if f5i_b0 >= 240 and f5i_b0 <= 244 then
                if f5i_i + 3 < f5i_n then
                    set f5i_b1 to f5i_raw[f5i_i + 1]
                    set f5i_b2 to f5i_raw[f5i_i + 2]
                    set f5i_b3 to f5i_raw[f5i_i + 3]
                    set f5i_b1_ok to f5i_b1 >= 128 and f5i_b1 <= 191
                    if f5i_b0 is 240 then
                        set f5i_b1_ok to f5i_b1 >= 144 and f5i_b1 <= 191
                    else if f5i_b0 is 244 then
                        set f5i_b1_ok to f5i_b1 >= 128 and f5i_b1 <= 143
                    end
                    if f5i_b1_ok is yes and f5i_b2 >= 128 and f5i_b2 <= 191 and f5i_b3 >= 128 and f5i_b3 <= 191 then
                        set f5i_size to 4
                        set f5i_valid to yes
                        set f5i_cp to (f5i_b0 - 240) * 262144 + (f5i_b1 - 128) * 4096 + (f5i_b2 - 128) * 64 + (f5i_b3 - 128)
                    end
                end
            end
            // Inline the common display-width cases so hostile labels do not
            // pay for a helper call per code point.
            if f5i_cp < 32 or (f5i_cp >= 127 and f5i_cp < 160) then
                set f5i_width to 0
            else if f5i_cp < 127 then
                set f5i_width to 1
            else if f5i_cp < 768 then
                set f5i_width to 1
            else if f5i_cp >= 768 and f5i_cp <= 879 then
                set f5i_width to 0
            else if is_combining_codepoint(f5i_cp) is yes then
                set f5i_width to 0
            else if (f5i_cp >= 12444 and f5i_cp <= 42606) or (f5i_cp >= 119365 and f5i_cp <= 917759) then
                if is_wide_codepoint(f5i_cp) is yes then
                    set f5i_width to 2
                else
                    set f5i_width to 1
                end
            else if is_wide_codepoint(f5i_cp) is yes then
                set f5i_width to 2
            else
                set f5i_width to 1
            end
            if f5i_width is 0 then
                if f5i_has_cur is no then
                    set f5i_cur_bytes to []
                    set f5i_cur_width to 0
                    set f5i_has_cur to yes
                end
            else
                if f5i_has_cur is yes and f5i_cur_width is 0 then
                    set f5i_cur_width to f5i_width
                else
                    if f5i_has_cur is yes then
                        append("f5i_out", {text: bytes.text(f5i_cur_bytes), width: f5i_cur_width})
                        set f5i_cur_bytes to []
                    end
                    set f5i_cur_width to f5i_width
                    set f5i_has_cur to yes
                end
            end
            if f5i_valid is yes then
                set f5i_k to 0
                while f5i_k < f5i_size
                    append("f5i_cur_bytes", f5i_raw[f5i_i + f5i_k])
                    set f5i_k to f5i_k + 1
                end
                set f5i_i to f5i_i + f5i_size
            else
                append("f5i_cur_bytes", 239)
                append("f5i_cur_bytes", 191)
                append("f5i_cur_bytes", 189)
                set f5i_i to f5i_i + 1
            end
        end
        if f5i_has_cur is yes then
            append("f5i_out", {text: bytes.text(f5i_cur_bytes), width: f5i_cur_width})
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
        set f6_raw to to_text(f6_value)
        if length(f6_raw) > MAX_LINE_CHARS then
            set f6_raw to text.slice(f6_raw, 0, MAX_LINE_CHARS)
        end
        set f6_normalized to text.replace(f6_raw, "\t", " ")
        set f6_normalized to text.replace(f6_normalized, "\r", " ")
        set f6_normalized to text.replace(f6_normalized, "\n", " ")
        set f6_parts to text.split(f6_normalized, " ")
        set f6_out to []
        for each f6_part in f6_parts
            if f6_part is not "" then
                append("f6_out", f6_part)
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
                append("f7_out", f7_words[f7_i])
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
                append("f10_kept", f10_chunk.text)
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
            if length(va_nodes) >= MAX_NODES then
                break
            end
            set va_clean_node to vc_node_record(va_node)
            if va_clean_node is not nothing then
                if is_valid_id_text(va_clean_node.id) is yes then
                    append("va_nodes", va_clean_node)
                end
            end
        end
        set va_edges to []
        set va_seen_ids to vc_bucket_map_new()
        set va_edge_seq to 1
        for each va_edge in value.edges
            if length(va_edges) >= MAX_EDGES then
                break
            end
            set va_clean_edge to vc_edge_record(va_edge)
            if va_clean_edge is not nothing then
                if is_valid_id_text(va_clean_edge.id) is yes and is_valid_id_text(va_clean_edge.source) is yes and is_valid_id_text(va_clean_edge.target) is yes then
                    set va_seen_slot to vc_bucket_map_get(va_seen_ids, va_clean_edge.id)
                    if va_seen_slot.found is no then
                        if length(va_edges) < MAX_EDGES then
                            append("va_edges", va_clean_edge)
                            set va_seen_ids to vc_bucket_map_put(va_seen_ids, va_clean_edge.id, yes)
                        end
                    else
                        // Preserve duplicate edge records (diff treats edges as a
                        // multiset) but give later copies a collision-free ID.
                        // Candidate search is bounded by the total edge budget and
                        // uses keyed membership instead of scanning a growing list.
                        set va_new_edge to nothing
                        while va_new_edge is nothing and va_edge_seq <= MAX_EDGES * 2
                            set va_candidate to "e" + to_text(va_edge_seq)
                            set va_edge_seq to va_edge_seq + 1
                            if is_valid_id_text(va_candidate) is yes and vc_bucket_map_get(va_seen_ids, va_candidate).found is no then
                                set va_new_edge to {id: va_candidate, source: va_clean_edge.source, target: va_clean_edge.target, label: va_clean_edge.label}
                            end
                        end
                        if va_new_edge is not nothing then
                            if length(va_edges) < MAX_EDGES then
                                append("va_edges", va_new_edge)
                                set va_seen_ids to vc_bucket_map_put(va_seen_ids, va_new_edge.id, yes)
                            end
                        end
                    end
                end
            end
        end
        give back {title: va_title, nodes: va_nodes, edges: va_edges, next_node: to_int_or(value.next_node, 1), next_edge: to_int_or(value.next_edge, 1)}
    end

    // Collapse duplicate node ids consistently for every representation
    // boundary (serialize/digest/diff/render/map). The last definition wins,
    // matching node_map, while ids retain their first-seen order. Mutating
    // helpers keep their raw records so no-op calls are unchanged.
    to vc_dedupe_nodes(doc)
        if not is_record(doc) then
            give back new_document("Untitled")
        end
        set vdn_doc to vc_as_document(doc)
        set vdn_order to []
        set vdn_map to vc_bucket_map_new()
        for each vdn_node in vdn_doc.nodes
            if is_record(vdn_node) and is_text(vdn_node.id) then
                if vc_bucket_map_get(vdn_map, vdn_node.id).found is no then
                    append("vdn_order", vdn_node.id)
                end
                set vdn_map to vc_bucket_map_put(vdn_map, vdn_node.id, vdn_node)
            end
        end
        set vdn_nodes to []
        for each vdn_id in vdn_order
            append("vdn_nodes", vc_bucket_map_get(vdn_map, vdn_id).value)
        end
        give back {title: vdn_doc.title, nodes: vdn_nodes, edges: vdn_doc.edges, next_node: vdn_doc.next_node, next_edge: vdn_doc.next_edge}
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
        set f13_doc to vc_as_document(f13_doc)
        set f13_i to 0
        for each f13_node in f13_doc.nodes
            if f13_node.id is f13_id then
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
        set f14_doc to vc_as_document(f14_doc)
        set f14_i to 0
        for each f14_edge in f14_doc.edges
            if f14_edge.id is f14_id then
                give back f14_i
            end
            set f14_i to f14_i + 1
        end
        give back -1
    end

    to find_node(f15_doc, f15_id)
        set f15_doc to vc_as_document(f15_doc)
        set f15_index to node_index(f15_doc, f15_id)
        if f15_index < 0 then
            give back nothing
        end
        // Never hand raw, unnormalized records back to callers: a malformed
        // node injected into a document is still bounded and sanitized here.
        set f15_clean to vc_node_record(f15_doc.nodes[f15_index])
        if f15_clean is nothing or is_valid_id_text(f15_clean.id) is no or f15_clean.id is not f15_id then
            give back nothing
        end
        give back f15_clean
    end

    to find_edge(f16_doc, f16_id)
        set f16_doc to vc_as_document(f16_doc)
        set f16_index to edge_index(f16_doc, f16_id)
        if f16_index < 0 then
            give back nothing
        end
        set f16_clean to vc_edge_record(f16_doc.edges[f16_index])
        if f16_clean is nothing or is_valid_id_text(f16_clean.id) is no or f16_clean.id is not f16_id then
            give back nothing
        end
        give back f16_clean
    end

    to node_map(f16a_doc)
        set f16a_doc to vc_dedupe_nodes(f16a_doc)
        set f16a_map to vc_bucket_map_new()
        set f16a_entries to []
        for each f16a_node in f16a_doc.nodes
            if is_record(f16a_node) and is_text(f16a_node.id) then
                set f16a_map to vc_bucket_map_put(f16a_map, f16a_node.id, f16a_node)
                append("f16a_entries", [f16a_node.id, f16a_node])
            end
        end
        // Preserve the collections-style entries/factory fields for callers
        // that inspected the historical map shape, while node_from_map and
        // hot graph paths use the bucket index.
        give back {entries: f16a_entries, factory: nothing, buckets: f16a_map.buckets, size: f16a_map.size}
    end

    to node_from_map(f16b_map, f16b_id)
        if not is_record(f16b_map) then
            give back nothing
        end
        if is_list(f16b_map.buckets) then
            give back vc_bucket_map_get(f16b_map, f16b_id).value
        end
        set f16b_slot to nothing
        try
            set f16b_slot to collections.get(f16b_map, f16b_id)
        catch f16b_lookup_error
            give back nothing
        end
        if not is_record(f16b_slot) then
            give back nothing
        end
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

    // Extract the positive canonical sequence number from a generated id,
    // or 0 when the id cannot collide with prefix + decimal counter.
    to vc_sequence_number(id, prefix)
        if not is_text(id) or not is_text(prefix) or prefix is "" then
            give back 0
        end
        if starts_with(id, prefix) is no then
            give back 0
        end
        set vsn_rest to text.slice(id, length(prefix), length(id) - length(prefix))
        if vsn_rest is "" or length(vsn_rest) > 10 then
            give back 0
        end
        if is_integer_text(vsn_rest) is no then
            give back 0
        end
        set vsn_num to to_int_or(vsn_rest, 0)
        if vsn_num < 1 or vsn_num > MAX_ID_SEQUENCE then
            give back 0
        end
        if to_text(vsn_num) is not vsn_rest then
            give back 0
        end
        give back vsn_num
    end

    to vc_sorted_first_free(entries, low, high)
        if not is_list(entries) or low > high then
            give back high + 1
        end
        set vsff_candidate to low
        for each vsff_entry in entries
            if is_record(vsff_entry) and is_finite_number(vsff_entry.key) then
                set vsff_key to floor(vsff_entry.key)
                if vsff_key is vsff_candidate then
                    set vsff_candidate to vsff_candidate + 1
                    if vsff_candidate > high then
                        give back high + 1
                    end
                else if vsff_key > vsff_candidate then
                    give back vsff_candidate
                end
            end
        end
        give back vsff_candidate
    end

    to vc_next_sequence_number(prefix, start, occupied_numbers)
        set vnsn_entries to []
        for each vnsn_number in occupied_numbers
            if is_finite_number(vnsn_number) and vnsn_number >= 1 and vnsn_number <= MAX_ID_SEQUENCE then
                append("vnsn_entries", {key: floor(vnsn_number)})
            end
        end
        set vnsn_entries to sort(vnsn_entries, "key")
        set vnsn_start to safe_sequence(start, 1)
        set vnsn_found to vc_sorted_first_free(vnsn_entries, vnsn_start, MAX_ID_SEQUENCE)
        if vnsn_found <= MAX_ID_SEQUENCE then
            give back vnsn_found
        end
        if vnsn_start > 1 then
            set vnsn_wrapped to vc_sorted_first_free(vnsn_entries, 1, vnsn_start - 1)
            if vnsn_wrapped < vnsn_start then
                give back vnsn_wrapped
            end
        end
        give back 0
    end

    to fresh_node_id(f20_doc)
        set f20_doc to vc_as_document(f20_doc)
        set f20_start to safe_sequence(f20_doc.next_node, 1)
        // Collect occupied ids once through keyed membership so allocation is
        // bounded by MAX_NODES without copying or rescanning huge raw lists.
        set f20_occupied to vc_bucket_map_new()
        set f20_numbers to []
        for each f20_node in f20_doc.nodes
            set f20_occupied to vc_bucket_map_put(f20_occupied, f20_node.id, yes)
            set f20_member to vc_sequence_number(f20_node.id, "n")
            if f20_member > 0 then
                append("f20_numbers", f20_member)
            end
        end
        set f20_number to vc_next_sequence_number("n", f20_start, f20_numbers)
        if f20_number < 1 then
            give back {id: "", next: safe_sequence(f20_start + 1, 1)}
        end
        set f20_candidate to "n" + to_text(f20_number)
        // Confirm membership through the same keyed map; the sorted numeric
        // pass only accelerates a contiguous occupied run.
        if vc_bucket_map_get(f20_occupied, f20_candidate).found is yes then
            set f20_number to safe_sequence(f20_number + 1, 1)
            set f20_candidate to "n" + to_text(f20_number)
        end
        give back {id: f20_candidate, next: f20_number + 1}
    end

    to fresh_edge_id(f21_doc)
        set f21_doc to vc_as_document(f21_doc)
        set f21_start to safe_sequence(f21_doc.next_edge, 1)
        set f21_occupied to vc_bucket_map_new()
        set f21_numbers to []
        for each f21_edge in f21_doc.edges
            set f21_occupied to vc_bucket_map_put(f21_occupied, f21_edge.id, yes)
            set f21_member to vc_sequence_number(f21_edge.id, "e")
            if f21_member > 0 then
                append("f21_numbers", f21_member)
            end
        end
        set f21_number to vc_next_sequence_number("e", f21_start, f21_numbers)
        if f21_number < 1 then
            give back {id: "", next: safe_sequence(f21_start + 1, 1)}
        end
        set f21_candidate to "e" + to_text(f21_number)
        if vc_bucket_map_get(f21_occupied, f21_candidate).found is yes then
            set f21_number to safe_sequence(f21_number + 1, 1)
            set f21_candidate to "e" + to_text(f21_number)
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
        set f24_base to vc_as_document(f24_doc)
        set f24_index to node_index(f24_base, f24_id)
        if f24_index < 0 then
            give back f24_base
        end
        set f24_existing to f24_base.nodes[f24_index]
        set f24_clean to vc_node_record(f24_replacement)
        if f24_clean is nothing then
            give back f24_base
        end
        if is_valid_id_text(f24_clean.id) is no then
            give back f24_base
        end
        // Replacing a node may change geometry/label but never its identity:
        // allowing an id swap here would silently orphan incident edges.
        if f24_clean.id is not f24_existing.id then
            give back f24_base
        end
        give back {title: f24_base.title, nodes: list_replace(f24_base.nodes, f24_index, f24_clean), edges: f24_base.edges, next_node: f24_base.next_node, next_edge: f24_base.next_edge}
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
        // Normalize through the same caps as every other public boundary so a
        // programmatic caller cannot hand in an unbounded raw document.
        set f32_doc to vc_as_document(f32_doc)
        set f32_seen to vc_bucket_map_new()
        for each f32_edge in f32_doc.edges
            if is_record(f32_edge) and is_text(f32_edge.source) and is_text(f32_edge.target) then
                if f32_edge.source is f32_id then
                    if vc_bucket_map_get(f32_seen, f32_edge.target).found is no then
                        set f32_seen to vc_bucket_map_put(f32_seen, f32_edge.target, yes)
                        append("f32_out", f32_edge.target)
                    end
                end
                if f32_edge.target is f32_id then
                    if vc_bucket_map_get(f32_seen, f32_edge.source).found is no then
                        set f32_seen to vc_bucket_map_put(f32_seen, f32_edge.source, yes)
                        append("f32_out", f32_edge.source)
                    end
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
            append("f36_rows", f36_blank)
            set f36_y to f36_y + 1
        end
        give back f36_rows
    end

    // Expand a row into one record per display column. Wide characters own a
    // lead cell plus continuation cells so writes can safely replace or split
    // them without corrupting the row width.
    to display_cells(f37d_value)
        set f37d_out to []
        set f37d_has to no
        set f37d_ptext to ""
        set f37d_pwidth to 0
        set f37d_pcont to no
        for each f37d_chunk in display_chunks(f37d_value)
            if f37d_chunk.width <= 0 then
                if f37d_has is yes then
                    set f37d_ptext to f37d_ptext + f37d_chunk.text
                else
                    set f37d_ptext to f37d_chunk.text
                    set f37d_pwidth to 0
                    set f37d_pcont to no
                    set f37d_has to yes
                end
            else if f37d_chunk.width is 1 then
                if f37d_has is yes then
                    append("f37d_out", {text: f37d_ptext, width: f37d_pwidth, cont: f37d_pcont})
                end
                set f37d_ptext to f37d_chunk.text
                set f37d_pwidth to 1
                set f37d_pcont to no
                set f37d_has to yes
            else
                if f37d_has is yes then
                    append("f37d_out", {text: f37d_ptext, width: f37d_pwidth, cont: f37d_pcont})
                end
                append("f37d_out", {text: f37d_chunk.text, width: f37d_chunk.width, cont: no})
                set f37d_k to 1
                while f37d_k < f37d_chunk.width - 1
                    append("f37d_out", {text: "", width: 0, cont: yes})
                    set f37d_k to f37d_k + 1
                end
                set f37d_ptext to ""
                set f37d_pwidth to 0
                set f37d_pcont to yes
                set f37d_has to yes
            end
        end
        if f37d_has is yes then
            append("f37d_out", {text: f37d_ptext, width: f37d_pwidth, cont: f37d_pcont})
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
                        append("f37e_parts", f37e_cell.text)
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
        // Record the (at most two) wide cells that straddle a replacement
        // boundary. Every display column of such a cell is materialised as a
        // space without rebuilding the cell list per column.
        set f37f_cut_starts to []
        set f37f_cut_ends to []
        set f37f_i to 0
        while f37f_i < f37f_width
            set f37f_cell to f37f_cells[f37f_i]
            if is_record(f37f_cell) and f37f_cell.cont is no and f37f_cell.width > 1 then
                set f37f_span to floor(f37f_cell.width)
                if f37f_i < f37f_stop and f37f_i + f37f_span > f37f_start then
                    if f37f_i < f37f_start or f37f_i + f37f_span > f37f_stop then
                        append("f37f_cut_starts", f37f_i)
                        append("f37f_cut_ends", f37f_i + f37f_span)
                    end
                end
                set f37f_i to f37f_i + f37f_span
            else
                set f37f_i to f37f_i + 1
            end
        end
        set f37f_out to []
        set f37f_i to 0
        while f37f_i < f37f_width
            if f37f_i is f37f_start then
                for each f37f_rep in display_cells(f37f_replacement)
                    append("f37f_out", f37f_rep)
                end
            end
            if f37f_i >= f37f_start and f37f_i < f37f_stop then
                set f37f_i to f37f_i + 1
            else
                set f37f_cut to no
                set f37f_c to 0
                while f37f_c < length(f37f_cut_starts)
                    if f37f_i >= f37f_cut_starts[f37f_c] and f37f_i < f37f_cut_ends[f37f_c] then
                        set f37f_cut to yes
                    end
                    set f37f_c to f37f_c + 1
                end
                if f37f_cut is yes then
                    append("f37f_out", {text: " ", width: 1, cont: no})
                else
                    append("f37f_out", f37f_cells[f37f_i])
                end
                set f37f_i to f37f_i + 1
            end
        end
        if f37f_start is f37f_width then
            for each f37f_rep in display_cells(f37f_replacement)
                append("f37f_out", f37f_rep)
            end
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
        set f37a_parts to []
        set f37a_col to 0
        for each f37a_chunk in display_chunks(f37a_value)
            set f37a_chunk_start to f37a_col
            set f37a_chunk_end to f37a_col + f37a_chunk.width
            if f37a_chunk.width > 0 then
                if f37a_chunk_start >= f37a_start and f37a_chunk_end <= f37a_stop then
                    append("f37a_parts", f37a_chunk.text)
                end
            else if f37a_start < f37a_stop and f37a_chunk_start >= f37a_start and f37a_chunk_start < f37a_stop then
                // A zero-width combining chunk only belongs to a non-empty
                // slice that actually contains its column.
                append("f37a_parts", f37a_chunk.text)
            end
            set f37a_col to f37a_chunk_end
        end
        give back text.join(f37a_parts, "")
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
        // Build the updated rows once with append; per-row list_replace copied
        // the whole row list and per-cell list_replace copied whole row cells.
        set f40_out to []
        set f40_y to 0
        while f40_y < length(f40_rows)
            set f40_updated to f40_rows[f40_y]
            if f40_y >= f40_top and f40_y < f40_top + f40_height then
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
                    if f40_height >= 3 and f40_y is f40_middle_y then
                        if f40_left + 1 >= 0 and f40_left + f40_width - 1 <= f40_row_width then
                            set f40_updated to display_replace_range(f40_updated, f40_left + 1, f40_left + f40_width - 1, f40_label)
                        end
                    end
                end
            end
            append("f40_out", f40_updated)
            set f40_y to f40_y + 1
        end
        give back f40_out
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
        if not is_list(cells) then
            give back no
        end
        if length(cells) is 0 then
            give back no
        end
        set clo_last to cells[length(cells) - 1]
        if not is_record(clo_last) then
            give back no
        end
        if clo_last.overflow is yes then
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
        set cmo_out to cells
        append("cmo_out", {overflow: yes})
        give back cmo_out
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
        set f41b_out to f41b_cells
        append("f41b_out", {x: f41b_x, y: f41b_y, ch: f41b_ch, width: f41b_width, key: f41b_key})
        give back f41b_out
    end

    // Module-scope cell builder. Function arguments and push results copy
    // lists, so render loops append through these helpers once and pay only
    // one copy when the finished list is returned.
    to vc_cells_begin(seed)
        if is_list(seed) then
            set vc_cell_builder to seed
        else
            set vc_cell_builder to []
        end
        if length(vc_cell_builder) is 0 then
            set vc_cell_builder_overflow to no
        else
            set vcb_last to vc_cell_builder[length(vc_cell_builder) - 1]
            if is_record(vcb_last) and vcb_last.overflow is yes then
                set vc_cell_builder_overflow to yes
            else
                set vc_cell_builder_overflow to no
            end
        end
        give back nothing
    end

    to vc_cells_finish()
        set vcf_out to vc_cell_builder
        set vc_cell_builder to []
        set vc_cell_builder_overflow to no
        give back vcf_out
    end

    to vc_cells_mark_overflow_builder()
        set vc_cell_builder_overflow to yes
        set vcmb_len to length(vc_cell_builder)
        if vcmb_len is 0 then
            append("vc_cell_builder", {overflow: yes})
        else
            set vcmb_last to vc_cell_builder[vcmb_len - 1]
            if is_record(vcmb_last) is no or vcmb_last.overflow is not yes then
                append("vc_cell_builder", {overflow: yes})
            end
        end
        give back nothing
    end

    to vc_cells_add_checked(x, y, ch, width, layer)
        if vc_cell_builder_overflow is yes then
            give back nothing
        end
        if is_finite_number(x) is no or is_finite_number(y) is no then
            give back nothing
        end
        if is_finite_number(width) is no or is_finite_number(layer) is no then
            give back nothing
        end
        if x < -MAX_COORD or x > MAX_COORD or y < -MAX_COORD or y > MAX_COORD then
            give back nothing
        end
        set vca_x to floor(x)
        set vca_y to floor(y)
        set vca_width to floor(width)
        set vca_layer to floor(layer)
        if vca_layer < -100 or vca_layer > 100 then
            give back nothing
        end
        if length(vc_cell_builder) >= MAX_DRAW_CELLS then
            vc_cells_mark_overflow_builder()
            give back nothing
        end
        set vca_key to (vca_y * CELL_KEY_BASE + vca_x) * 256 + (100 - vca_layer)
        append("vc_cell_builder", {x: vca_x, y: vca_y, ch: ch, width: vca_width, key: vca_key})
        give back nothing
    end

    to vc_segment_cells_append(f41c_start, f41c_finish, f41c_layer)
        if vc_cell_builder_overflow is yes then
            give back nothing
        end
        if point_is_finite(f41c_start) is no or point_is_finite(f41c_finish) is no then
            give back nothing
        end
        if is_finite_number(f41c_layer) is no then
            give back nothing
        end
        set f41c_layer to floor(f41c_layer)
        if f41c_layer < -100 or f41c_layer > 100 then
            give back nothing
        end
        set f41c_sx to floor(f41c_start.x)
        set f41c_sy to floor(f41c_start.y)
        set f41c_fx to floor(f41c_finish.x)
        set f41c_fy to floor(f41c_finish.y)
        if f41c_sy is f41c_fy then
            set f41c_first to smaller(f41c_sx, f41c_fx)
            set f41c_last to larger(f41c_sx, f41c_fx)
            if f41c_last - f41c_first > MAX_DRAW_CELLS then
                vc_cells_mark_overflow_builder()
                give back nothing
            end
            set f41c_x to f41c_first
            while f41c_x <= f41c_last and vc_cell_builder_overflow is no
                if length(vc_cell_builder) >= MAX_DRAW_CELLS then
                    vc_cells_mark_overflow_builder()
                else
                    set f41c_key to (f41c_sy * CELL_KEY_BASE + f41c_x) * 256 + (100 - f41c_layer)
                    append("vc_cell_builder", {x: f41c_x, y: f41c_sy, ch: "-", width: 1, key: f41c_key})
                end
                set f41c_x to f41c_x + 1
            end
            give back nothing
        end
        if f41c_sx is f41c_fx then
            set f41c_first to smaller(f41c_sy, f41c_fy)
            set f41c_last to larger(f41c_sy, f41c_fy)
            if f41c_last - f41c_first > MAX_DRAW_CELLS then
                vc_cells_mark_overflow_builder()
                give back nothing
            end
            set f41c_y to f41c_first
            while f41c_y <= f41c_last and vc_cell_builder_overflow is no
                if length(vc_cell_builder) >= MAX_DRAW_CELLS then
                    vc_cells_mark_overflow_builder()
                else
                    set f41c_key to (f41c_y * CELL_KEY_BASE + f41c_sx) * 256 + (100 - f41c_layer)
                    append("vc_cell_builder", {x: f41c_sx, y: f41c_y, ch: "|", width: 1, key: f41c_key})
                end
                set f41c_y to f41c_y + 1
            end
        end
        give back nothing
    end

    to segment_cells(f41c_cells, f41c_start, f41c_finish, f41c_layer)
        if not is_list(f41c_cells) or point_is_finite(f41c_start) is no or point_is_finite(f41c_finish) is no then
            give back f41c_cells
        end
        if cell_list_overflowed(f41c_cells) is yes then
            give back f41c_cells
        end
        if is_finite_number(f41c_layer) is no then
            give back f41c_cells
        end
        vc_cells_begin(f41c_cells)
        vc_segment_cells_append(f41c_start, f41c_finish, f41c_layer)
        give back vc_cells_finish()
    end

    to vc_path_cells_append(f41d_points, f41d_arrow, f41d_layer)
        if vc_cell_builder_overflow is yes then
            give back nothing
        end
        if path_work_budget(f41d_points) < 0 then
            vc_cells_mark_overflow_builder()
            give back nothing
        end
        set f41d_i to 0
        while f41d_i < length(f41d_points) - 1 and vc_cell_builder_overflow is no
            vc_segment_cells_append(f41d_points[f41d_i], f41d_points[f41d_i + 1], f41d_layer)
            set f41d_i to f41d_i + 1
        end
        if vc_cell_builder_overflow is yes then
            give back nothing
        end
        set f41d_i to 1
        while f41d_i < length(f41d_points) - 1 and vc_cell_builder_overflow is no
            if point_is_finite(f41d_points[f41d_i]) is yes then
                vc_cells_add_checked(f41d_points[f41d_i].x, f41d_points[f41d_i].y, "+", 1, f41d_layer + 1)
            end
            set f41d_i to f41d_i + 1
        end
        if vc_cell_builder_overflow is yes then
            give back nothing
        end
        set f41d_last to f41d_points[length(f41d_points) - 1]
        if point_is_finite(f41d_last) is yes then
            vc_cells_add_checked(f41d_last.x, f41d_last.y, f41d_arrow, 1, f41d_layer + 2)
        end
        give back nothing
    end

    to path_cells(f41d_cells, f41d_points, f41d_arrow, f41d_layer)
        if not is_list(f41d_points) or not is_list(f41d_cells) then
            give back f41d_cells
        end
        if cell_list_overflowed(f41d_cells) is yes then
            give back f41d_cells
        end
        if length(f41d_points) < 1 or length(f41d_points) > MAX_POINTS then
            give back f41d_cells
        end
        vc_cells_begin(f41d_cells)
        vc_path_cells_append(f41d_points, f41d_arrow, f41d_layer)
        give back vc_cells_finish()
    end

    to vc_box_cells_append(f41e_node, f41e_offset_x, f41e_offset_y)
        if vc_cell_builder_overflow is yes then
            give back nothing
        end
        if not is_record(f41e_node) then
            give back nothing
        end
        if is_finite_number(f41e_node.x) is no or is_finite_number(f41e_node.y) is no or is_finite_number(f41e_node.width) is no or is_finite_number(f41e_node.height) is no then
            give back nothing
        end
        if is_finite_number(f41e_offset_x) is no or is_finite_number(f41e_offset_y) is no then
            give back nothing
        end
        if f41e_node.x < -MAX_COORD or f41e_node.x > MAX_COORD or f41e_node.y < -MAX_COORD or f41e_node.y > MAX_COORD then
            give back nothing
        end
        if f41e_offset_x < -MAX_COORD or f41e_offset_x > MAX_COORD or f41e_offset_y < -MAX_COORD or f41e_offset_y > MAX_COORD then
            give back nothing
        end
        set f41e_width to floor(f41e_node.width)
        set f41e_height to floor(f41e_node.height)
        if f41e_width <= 0 or f41e_height <= 0 then
            give back nothing
        end
        if f41e_width > MAX_NODE_DIMENSION or f41e_height > MAX_NODE_DIMENSION then
            give back nothing
        end
        if f41e_width * f41e_height > MAX_DRAW_CELLS then
            vc_cells_mark_overflow_builder()
            give back nothing
        end
        set f41e_left to floor(f41e_node.x + f41e_offset_x)
        set f41e_top to floor(f41e_node.y + f41e_offset_y)
        set f41e_x to 0
        while f41e_x < f41e_width and vc_cell_builder_overflow is no
            set f41e_edge to "-"
            if f41e_x is 0 or f41e_x is f41e_width - 1 then
                set f41e_edge to "+"
            end
            vc_cells_add_checked(f41e_left + f41e_x, f41e_top, f41e_edge, 1, 20)
            vc_cells_add_checked(f41e_left + f41e_x, f41e_top + f41e_height - 1, f41e_edge, 1, 20)
            set f41e_x to f41e_x + 1
        end
        set f41e_y to 1
        while f41e_y < f41e_height - 1 and vc_cell_builder_overflow is no
            vc_cells_add_checked(f41e_left, f41e_top + f41e_y, "|", 1, 20)
            vc_cells_add_checked(f41e_left + f41e_width - 1, f41e_top + f41e_y, "|", 1, 20)
            set f41e_x to 1
            set f41e_row_y to f41e_top + f41e_y
            while f41e_x < f41e_width - 1 and vc_cell_builder_overflow is no
                if length(vc_cell_builder) >= MAX_DRAW_CELLS then
                    vc_cells_mark_overflow_builder()
                else
                    set f41e_key to (f41e_row_y * CELL_KEY_BASE + f41e_left + f41e_x) * 256 + 79
                    append("vc_cell_builder", {x: f41e_left + f41e_x, y: f41e_row_y, ch: " ", width: 1, key: f41e_key})
                end
                set f41e_x to f41e_x + 1
            end
            set f41e_y to f41e_y + 1
        end
        if f41e_height >= 3 and vc_cell_builder_overflow is no then
            set f41e_label to center_text(sanitize_label(f41e_node.label), f41e_width - 2)
            set f41e_middle_y to f41e_top + floor(f41e_height / 2)
            set f41e_offset to 0
            for each f41e_chunk in display_chunks(f41e_label)
                if f41e_chunk.width > 0 then
                    if vc_cell_builder_overflow is no then
                        vc_cells_add_checked(f41e_left + 1 + f41e_offset, f41e_middle_y, f41e_chunk.text, f41e_chunk.width, 22)
                    end
                    set f41e_offset to f41e_offset + f41e_chunk.width
                end
            end
        end
        give back nothing
    end

    to box_cells(f41e_cells, f41e_node, f41e_offset_x, f41e_offset_y)
        if not is_record(f41e_node) or not is_list(f41e_cells) then
            give back f41e_cells
        end
        if cell_list_overflowed(f41e_cells) is yes then
            give back f41e_cells
        end
        vc_cells_begin(f41e_cells)
        vc_box_cells_append(f41e_node, f41e_offset_x, f41e_offset_y)
        give back vc_cells_finish()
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
        set f41_doc to vc_dedupe_nodes(f41_doc)
        if length(f41_doc.nodes) is 0 and length(f41_doc.edges) is 0 then
            give back ""
        end
        set f41_map to node_map(f41_doc)
        set f41_bounds to canvas_bounds_map(f41_doc, f41_map)
        if canvas_renderable(f41_bounds) is no then
            give back ""
        end
        vc_cells_begin([])
        for each f41_edge in f41_doc.edges
            set f41_points to edge_path_map(f41_doc, f41_edge, f41_map)
            if length(f41_points) >= 2 then
                set f41_translated to []
                for each f41_point in f41_points
                    append("f41_translated", {x: f41_point.x + f41_bounds.offset_x, y: f41_point.y + f41_bounds.offset_y})
                end
                set f41_arrow to arrow_for(f41_translated)
                vc_path_cells_append(f41_translated, f41_arrow, 10)
                if vc_cell_builder_overflow is yes then
                    set f41_discard to vc_cells_finish()
                    give back ""
                end
            end
        end
        for each f41_node in f41_doc.nodes
            vc_box_cells_append(f41_node, f41_bounds.offset_x, f41_bounds.offset_y)
            if vc_cell_builder_overflow is yes then
                set f41_discard to vc_cells_finish()
                give back ""
            end
        end
        set f41_cells to vc_cells_finish()
        set f41_cells to sort(f41_cells, "key")
        set f41_lines to []
        set f41_current_y to -1
        set f41_cursor to 0
        set f41_chunks to []
        for each f41_cell in f41_cells
            if f41_cell.y is not f41_current_y then
                if f41_current_y >= 0 then
                    append("f41_lines", row_from_chunks(f41_chunks))
                end
                set f41_gap to f41_current_y + 1
                while f41_gap < f41_cell.y
                    append("f41_lines", "")
                    set f41_gap to f41_gap + 1
                end
                set f41_current_y to f41_cell.y
                set f41_cursor to 0
                set f41_chunks to []
            end
            if f41_cell.x >= f41_cursor then
                if f41_cell.x > f41_cursor then
                    append("f41_chunks", spaces(f41_cell.x - f41_cursor))
                end
                append("f41_chunks", f41_cell.ch)
                set f41_cursor to f41_cell.x + f41_cell.width
            end
        end
        if f41_current_y >= 0 then
            append("f41_lines", row_from_chunks(f41_chunks))
        end
        set f41_keep to length(f41_lines)
        set f41_done to no
        while f41_keep > 0 and f41_done is no
            if trim(f41_lines[f41_keep - 1]) is "" then
                set f41_keep to f41_keep - 1
            else
                set f41_done to yes
            end
        end
        if f41_keep < length(f41_lines) then
            set f41_lines to take(f41_lines, f41_keep)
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

    to vc_svg_coord(value)
        if not is_finite_number(value) then
            give back 0
        end
        if value < -MAX_COORD then
            give back -MAX_COORD
        end
        if value > MAX_COORD then
            give back MAX_COORD
        end
        give back value
    end

    to svg_point(f44_point, f44_offset_x, f44_offset_y)
        if not is_record(f44_point) then
            give back "0,0"
        end
        if is_finite_number(f44_point.x) is no or is_finite_number(f44_point.y) is no or is_finite_number(f44_offset_x) is no or is_finite_number(f44_offset_y) is no then
            give back "0,0"
        end
        // Clamp operands before addition/multiplication so finite huge floats
        // cannot overflow to Infinity and emit invalid SVG coordinates.
        set f44_x to vc_svg_coord(f44_point.x) + vc_svg_coord(f44_offset_x)
        set f44_y to vc_svg_coord(f44_point.y) + vc_svg_coord(f44_offset_y)
        if is_finite_number(f44_x) is no or is_finite_number(f44_y) is no then
            give back "0,0"
        end
        set f44_x to vc_svg_coord(f44_x) * CELL_SIZE
        set f44_y to vc_svg_coord(f44_y) * CELL_SIZE
        if is_finite_number(f44_x) is no or is_finite_number(f44_y) is no then
            give back "0,0"
        end
        give back to_text(f44_x) + "," + to_text(f44_y)
    end

    to svg_push_line(lines, used, line)
        if not is_list(lines) or not is_text(line) then
            give back {ok: no, lines: lines, used: used}
        end
        if is_finite_number(used) is no then
            give back {ok: no, lines: lines, used: used}
        end
        set spl_used to floor(used)
        if spl_used < 0 or spl_used is not used or spl_used >= MAX_SVG_BYTES then
            give back {ok: no, lines: lines, used: used}
        end
        set spl_size to 0
        try
            set spl_size to length(bytes.from_text(line)) + 1
        catch spl_size_error
            give back {ok: no, lines: lines, used: used}
        end
        if spl_used + spl_size > MAX_SVG_BYTES then
            give back {ok: no, lines: lines, used: used}
        end
        give back {ok: yes, lines: push(lines, line), used: spl_used + spl_size}
    end

    to to_svg(f45_doc)
        if not is_record(f45_doc) then
            give back ""
        end
        if not is_list(f45_doc.nodes) or not is_list(f45_doc.edges) then
            give back ""
        end
        set f45_doc to vc_dedupe_nodes(f45_doc)
        set f45_map to node_map(f45_doc)
        set f45_bounds to canvas_bounds_map(f45_doc, f45_map)
        if canvas_renderable(f45_bounds) is no then
            give back ""
        end
        set f45_width to f45_bounds.width * CELL_SIZE
        set f45_height to f45_bounds.height * CELL_SIZE
        set f45_lines to []
        set f45_used to 0
        set f45_seed_lines to [
            "<?xml version=\"1.0\" encoding=\"UTF-8\"?>",
            "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"" + to_text(f45_width) + "\" height=\"" + to_text(f45_height) + "\" viewBox=\"0 0 " + to_text(f45_width) + " " + to_text(f45_height) + "\">",
            "  <defs>",
            "    <marker id=\"arrow\" markerWidth=\"10\" markerHeight=\"7\" refX=\"9\" refY=\"3.5\" orient=\"auto\" markerUnits=\"strokeWidth\">",
            "      <polygon points=\"0 0, 10 3.5, 0 7\" fill=\"#334155\"/>",
            "    </marker>",
            "  </defs>"
        ]
        for each f45_seed in f45_seed_lines
            set f45_added to svg_push_line(f45_lines, f45_used, f45_seed)
            if f45_added.ok is no then
                give back ""
            end
            set f45_lines to f45_added.lines
            set f45_used to f45_added.used
        end
        for each f45_edge in f45_doc.edges
            set f45_points to edge_path_map(f45_doc, f45_edge, f45_map)
            if length(f45_points) >= 2 then
                set f45_coordinates to []
                for each f45_point in f45_points
                    set f45_coordinates to push(f45_coordinates, svg_point(f45_point, f45_bounds.offset_x, f45_bounds.offset_y))
                end
                set f45_line to "  <polyline points=\"" + text.join(f45_coordinates, " ") + "\" fill=\"none\" stroke=\"#334155\" stroke-width=\"2\" marker-end=\"url(#arrow)\"/>"
                set f45_added to svg_push_line(f45_lines, f45_used, f45_line)
                if f45_added.ok is no then
                    give back ""
                end
                set f45_lines to f45_added.lines
                set f45_used to f45_added.used
                if f45_edge.label is not "" then
                    set f45_middle to path_midpoint(f45_points)
                    set f45_label_x to (f45_middle.x + f45_bounds.offset_x) * CELL_SIZE
                    set f45_label_y to (f45_middle.y + f45_bounds.offset_y) * CELL_SIZE - 6
                    set f45_line to "  <text x=\"" + to_text(f45_label_x) + "\" y=\"" + to_text(f45_label_y) + "\" text-anchor=\"middle\" font-family=\"sans-serif\" font-size=\"12\" fill=\"#475569\">" + escape_xml(f45_edge.label) + "</text>"
                    set f45_added to svg_push_line(f45_lines, f45_used, f45_line)
                    if f45_added.ok is no then
                        give back ""
                    end
                    set f45_lines to f45_added.lines
                    set f45_used to f45_added.used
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
            set f45_line to "  <rect x=\"" + to_text(f45_x) + "\" y=\"" + to_text(f45_y) + "\" width=\"" + to_text(f45_box_width) + "\" height=\"" + to_text(f45_box_height) + "\" rx=\"6\" fill=\"#eef2ff\" stroke=\"#334155\" stroke-width=\"2\"/>"
            set f45_added to svg_push_line(f45_lines, f45_used, f45_line)
            if f45_added.ok is no then
                give back ""
            end
            set f45_lines to f45_added.lines
            set f45_used to f45_added.used
            set f45_line to "  <text x=\"" + to_text(f45_center_x) + "\" y=\"" + to_text(f45_center_y) + "\" text-anchor=\"middle\" dominant-baseline=\"middle\" font-family=\"sans-serif\" font-size=\"14\" fill=\"#0f172a\">" + escape_xml(f45_node.label) + "</text>"
            set f45_added to svg_push_line(f45_lines, f45_used, f45_line)
            if f45_added.ok is no then
                give back ""
            end
            set f45_lines to f45_added.lines
            set f45_used to f45_added.used
        end
        set f45_added to svg_push_line(f45_lines, f45_used, "</svg>")
        if f45_added.ok is no then
            give back ""
        end
        set f45_lines to f45_added.lines
        set f45_used to f45_added.used
        give back text.join(f45_lines, "\n")
    end

    // ---- text document format -------------------------------------------
    to vc_serialize_add(lines, used, line)
        if not is_list(lines) or is_finite_number(used) is no or not is_text(line) then
            give back {ok: no, lines: lines, used: used}
        end
        set vsa_size to vc_text_byte_length_safe(line)
        if vsa_size < 0 then
            give back {ok: no, lines: lines, used: used}
        end
        set vsa_sep to 0
        if length(lines) > 0 then
            set vsa_sep to 1
        end
        if used + vsa_sep + vsa_size > MAX_FILE_BYTES then
            give back {ok: no, lines: lines, used: used}
        end
        give back {ok: yes, lines: push(lines, line), used: used + vsa_sep + vsa_size}
    end

    // Reject documents whose unavoidable line bytes already exceed the file
    // budget before computing display widths or encoding every label. This
    // keeps oversized serialization linear and fail-closed without allocating
    // an unbounded output string.
    to vc_serialize_lower_exceeds(doc)
        if not is_record(doc) or not is_list(doc.nodes) or not is_list(doc.edges) then
            give back no
        end
        set vsle_used to 0
        set vsle_title to vc_text_byte_length_safe(doc.title)
        if vsle_title < 0 then
            give back yes
        end
        set vsle_used to 6 + vsle_title
        if vsle_used > MAX_FILE_BYTES then
            give back yes
        end
        for each vsle_node in doc.nodes
            set vsle_id to vc_text_byte_length_safe(vsle_node.id)
            set vsle_label to vc_text_byte_length_safe(vsle_node.label)
            if vsle_id < 0 or vsle_label < 0 then
                give back yes
            end
            // "node " + id + " " + x + " " + y + " " + label, plus the
            // separating newline; x and y each occupy at least one byte.
            set vsle_used to vsle_used + 11 + vsle_id + vsle_label
            if vsle_used > MAX_FILE_BYTES then
                give back yes
            end
        end
        for each vsle_edge in doc.edges
            set vsle_source to vc_text_byte_length_safe(vsle_edge.source)
            set vsle_target to vc_text_byte_length_safe(vsle_edge.target)
            if vsle_source < 0 or vsle_target < 0 then
                give back yes
            end
            set vsle_used to vsle_used + 8 + vsle_source + vsle_target
            if vsle_used > MAX_FILE_BYTES then
                give back yes
            end
        end
        give back no
    end

    to serialize(f46_doc)
        set f46_doc to vc_dedupe_nodes(f46_doc)
        if vc_serialize_lower_exceeds(f46_doc) is yes then
            give back ""
        end
        set f46_title to sanitize_label(f46_doc.title)
        if f46_title is "" then
            set f46_title to "Untitled"
        end
        set f46_lines to []
        set f46_used to 0
        set f46_added to vc_serialize_add(f46_lines, f46_used, "title " + vc_encode_label(f46_title))
        if f46_added.ok is no then
            give back ""
        end
        set f46_lines to f46_added.lines
        set f46_used to f46_added.used
        set f46_seen_node_ids to vc_bucket_map_new()
        for each f46_node in f46_doc.nodes
            set f46_node_id to sanitize_id(f46_node.id)
            if is_valid_id_text(f46_node_id) is yes then
                if vc_bucket_map_get(f46_seen_node_ids, f46_node_id).found is no then
                    set f46_seen_node_ids to vc_bucket_map_put(f46_seen_node_ids, f46_node_id, yes)
                    set f46_node_label to sanitize_label(f46_node.label)
                    set f46_node_line to "node " + f46_node_id + " " + to_text(f46_node.x) + " " + to_text(f46_node.y) + " " + vc_encode_label(f46_node_label)
                    set f46_added to vc_serialize_add(f46_lines, f46_used, f46_node_line)
                    if f46_added.ok is no then
                        give back ""
                    end
                    set f46_lines to f46_added.lines
                    set f46_used to f46_added.used
                    if f46_node.width is not node_width_for(f46_node_label) or f46_node.height is not NODE_HEIGHT then
                        set f46_added to vc_serialize_add(f46_lines, f46_used, "size " + f46_node_id + " " + to_text(f46_node.width) + " " + to_text(f46_node.height))
                        if f46_added.ok is no then
                            give back ""
                        end
                        set f46_lines to f46_added.lines
                        set f46_used to f46_added.used
                    end
                end
            end
        end
        for each f46_edge in f46_doc.edges
            set f46_edge_source to sanitize_id(f46_edge.source)
            set f46_edge_target to sanitize_id(f46_edge.target)
            if is_valid_id_text(f46_edge_source) is yes and is_valid_id_text(f46_edge_target) is yes then
                set f46_edge_line to "edge " + f46_edge_source + " " + f46_edge_target
                set f46_edge_label to sanitize_label(f46_edge.label)
                if f46_edge_label is not "" then
                    set f46_edge_line to f46_edge_line + " " + vc_encode_label(f46_edge_label)
                end
                set f46_added to vc_serialize_add(f46_lines, f46_used, f46_edge_line)
                if f46_added.ok is no then
                    give back ""
                end
                set f46_lines to f46_added.lines
                set f46_used to f46_added.used
            end
        end
        give back text.join(f46_lines, "\n")
    end

    to vc_clip_parse_line_text(value)
        if not is_text(value) then
            give back {line: "", clipped: yes}
        end
        set vcpl_text to value
        set vcpl_clipped to no
        if length(vcpl_text) > MAX_LINE_CHARS then
            set vcpl_text to text.slice(vcpl_text, 0, MAX_LINE_CHARS)
            set vcpl_clipped to yes
        end
        set vcpl_bytes_len to 0
        try
            set vcpl_bytes_len to length(bytes.from_text(vcpl_text))
        catch vcpl_encode_error
            give back {line: "", clipped: yes}
        end
        if vcpl_bytes_len > MAX_LINE_BYTES then
            set vcpl_text to vc_truncate_text_bytes(vcpl_text, MAX_LINE_BYTES)
            set vcpl_clipped to yes
        end
        give back {line: vcpl_text, clipped: vcpl_clipped}
    end

    to vc_collect_parse_lines(raw_lines)
        set vcpl_lines to []
        set vcpl_clipped_lines to []
        set vcpl_index to 0
        while vcpl_index < length(raw_lines)
            set vcpl_clip to vc_clip_parse_line_text(raw_lines[vcpl_index])
            append("vcpl_lines", vcpl_clip.line)
            if vcpl_clip.clipped is yes then
                append("vcpl_clipped_lines", vcpl_index + 1)
            end
            set vcpl_index to vcpl_index + 1
        end
        give back {lines: vcpl_lines, clipped: vcpl_clipped_lines}
    end

    to vc_find_nth_newline_offset(value, target)
        set vcfn_text to to_text(value)
        if is_finite_number(target) is no then
            give back 0
        end
        set vcfn_target to floor(target)
        if vcfn_target <= 0 then
            give back 0
        end
        set vcfn_n to length(vcfn_text)
        set vcfn_off to 0
        set vcfn_count to 0
        while vcfn_off < vcfn_n
            set vcfn_take to 4096
            if vcfn_off + vcfn_take > vcfn_n then
                set vcfn_take to vcfn_n - vcfn_off
            end
            set vcfn_chunk to text.slice(vcfn_text, vcfn_off, vcfn_take)
            set vcfn_chunk_count to length(vcfn_chunk) - length(text.replace(vcfn_chunk, "\n", ""))
            if vcfn_count + vcfn_chunk_count >= vcfn_target then
                set vcfn_need to vcfn_target - vcfn_count
                set vcfn_parts to text.split(vcfn_chunk, "\n")
                set vcfn_pos to 0
                set vcfn_idx to 0
                while vcfn_idx < length(vcfn_parts)
                    set vcfn_pos to vcfn_pos + length(vcfn_parts[vcfn_idx])
                    if vcfn_idx + 1 is vcfn_need then
                        give back vcfn_off + vcfn_pos
                    end
                    set vcfn_pos to vcfn_pos + 1
                    set vcfn_idx to vcfn_idx + 1
                end
                give back vcfn_off + length(vcfn_chunk)
            end
            set vcfn_count to vcfn_count + vcfn_chunk_count
            set vcfn_off to vcfn_off + vcfn_take
        end
        give back vcfn_n
    end

    to vc_split_parse_lines(value)
        set vspl_text to to_text(value)
        if vspl_text is "" then
            give back {lines: [], too_many: no, clipped: []}
        end
        // Self-bound direct callers as well as parse_report: never split or
        // scan more than MAX_FILE_BYTES, keeping malformed-UTF-8 boundaries.
        if vc_text_exceeds_byte_limit(vspl_text, MAX_FILE_BYTES) is yes then
            set vspl_text to vc_truncate_text_bytes(vspl_text, MAX_FILE_BYTES)
        end
        set vspl_newlines to length(vspl_text) - length(text.replace(vspl_text, "\n", ""))
        set vspl_too_many to no
        set vspl_raw_lines to []
        if vspl_newlines < MAX_LINES then
            set vspl_raw_lines to text.split(vspl_text, "\n")
        else
            // Never split an unbounded newline flood. Locate only the
            // MAX_LINES-th newline via monotonic counting and split the
            // bounded prefix before it.
            set vspl_cut to vc_find_nth_newline_offset(vspl_text, MAX_LINES)
            if vspl_newlines > MAX_LINES or vspl_cut < length(vspl_text) - 1 then
                set vspl_too_many to yes
            end
            set vspl_prefix to text.slice(vspl_text, 0, vspl_cut)
            set vspl_raw_lines to text.split(vspl_prefix, "\n")
            if vspl_cut is 0 then
                set vspl_raw_lines to [""]
            end
        end
        set vspl_collected to vc_collect_parse_lines(vspl_raw_lines)
        give back {lines: vspl_collected.lines, too_many: vspl_too_many, clipped: vspl_collected.clipped}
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
        set f47_sizes to vc_bucket_map_new()
        set f47_size_ids to []
        set f47_warnings to []
        set f47_recognized to 0
        set f47_content to 0
        set f47_line_number to 0
        if vc_text_exceeds_byte_limit(f47_text, MAX_FILE_BYTES) is yes then
            set f47_warnings to add_parse_warning(f47_warnings, "input is larger than " + to_text(MAX_FILE_BYTES) + " bytes; ignoring the rest")
            set f47_text to vc_truncate_text_bytes(f47_text, MAX_FILE_BYTES)
        end
        set f47_scan to vc_split_parse_lines(f47_text)
        set f47_lines to f47_scan.lines
        set f47_clipped to f47_scan.clipped
        set f47_clip_index to 0
        if f47_scan.too_many is yes then
            set f47_warnings to add_parse_warning(f47_warnings, "line " + to_text(MAX_LINES + 1) + ": too many lines; ignoring the rest")
        end
        set f47_line_index to 0
        while f47_line_index < length(f47_lines)
            set f47_line_number to f47_line_index + 1
            if f47_line_number > MAX_LINES then
                set f47_line_index to length(f47_lines)
            else
                if f47_clip_index < length(f47_clipped) then
                    if f47_clipped[f47_clip_index] is f47_line_number then
                        set f47_warnings to add_parse_warning(f47_warnings, "line " + to_text(f47_line_number) + ": line is too long; truncated")
                        set f47_clip_index to f47_clip_index + 1
                    end
                end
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
                            set f47_title to vc_decode_label(vc_split_directive(f47_clean, 1).rest)
                            if f47_title is "" then
                                set f47_warnings to add_parse_warning(f47_warnings, "line " + to_text(f47_line_number) + ": title directive needs a title")
                            else
                                set f47_recognized to f47_recognized + 1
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
                                    set f47_node_directive to vc_split_directive(f47_clean, 4)
                                    set f47_raw_node_label to f47_node_directive.rest
                                    append("f47_pending_nodes", {
                                        id: f47_raw_id,
                                        x: f47_x,
                                        y: f47_y,
                                        label: vc_decode_label(f47_raw_node_label),
                                        explicit_empty: vc_is_empty_label_marker(f47_raw_node_label),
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
                                    set f47_size_slot to vc_bucket_map_get(f47_sizes, f47_size_id)
                                    if f47_size_slot.found is yes then
                                        set f47_warnings to add_parse_warning(f47_warnings, "line " + to_text(f47_line_number) + ": repeated size directive for node " + f47_size_id + "; last one wins")
                                    else
                                        append("f47_size_ids", f47_size_id)
                                    end
                                    set f47_sizes to vc_bucket_map_put(f47_sizes, f47_size_id, {width: to_int_or(f47_words[2], 0), height: to_int_or(f47_words[3], 0), line: f47_line_number})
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
                                    set f47_edge_directive to vc_split_directive(f47_clean, 3)
                                    append("f47_pending_edges", {
                                        source: f47_words[1],
                                        target: f47_words[2],
                                        label: vc_decode_label(f47_edge_directive.rest),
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
        // Duplicate node ids use one rule everywhere: warn, keep the last
        // definition, and retain the id's first-seen position (matching
        // vc_dedupe_nodes/node_map/serialize/diff).
        set f47_node_ids to vc_bucket_map_new()
        set f47_node_order to []
        set f47_node_map to vc_bucket_map_new()
        set f47_nodes to []
        set f47_next_node to 1
        for each f47_node in f47_pending_nodes
            set f47_pending_label to sanitize_label(f47_node.label)
            if f47_pending_label is "" then
                if f47_node.explicit_empty is yes then
                    set f47_pending_label to ""
                else
                    set f47_pending_label to f47_node.id
                    set f47_warnings to add_parse_warning(f47_warnings, "line " + to_text(f47_node.line) + ": node " + f47_node.id + " has an empty label; using node id")
                end
            end
            set f47_node to {
                id: f47_node.id,
                label: f47_pending_label,
                x: f47_node.x,
                y: f47_node.y,
                line: f47_node.line
            }
            if vc_bucket_map_get(f47_node_ids, f47_node.id).found is yes then
                set f47_warnings to add_parse_warning(f47_warnings, "line " + to_text(f47_node.line) + ": duplicate node id " + f47_node.id + "; keeping the last definition")
            else
                append("f47_node_order", f47_node.id)
                set f47_node_ids to vc_bucket_map_put(f47_node_ids, f47_node.id, yes)
            end
            set f47_node_map to vc_bucket_map_put(f47_node_map, f47_node.id, f47_node)
        end
        for each f47_id in f47_node_order
            set f47_node to vc_bucket_map_get(f47_node_map, f47_id).value
            set f47_label to sanitize_label(f47_node.label)
            set f47_width to node_width_for(f47_label)
            set f47_height to NODE_HEIGHT
            set f47_size_slot to vc_bucket_map_get(f47_sizes, f47_node.id)
            if f47_size_slot.found is yes then
                set f47_width to larger(MIN_NODE_WIDTH, clamp_dimension(f47_size_slot.value.width, f47_width))
                set f47_height to larger(NODE_HEIGHT, clamp_dimension(f47_size_slot.value.height, f47_height))
            end
            append("f47_nodes", {
                id: f47_node.id,
                label: f47_label,
                x: f47_node.x,
                y: f47_node.y,
                width: f47_width,
                height: f47_height
            })
            set f47_next_node to bump_next(f47_next_node, f47_node.id, "n")
        end
        for each f47_size_id in f47_size_ids
            if vc_bucket_map_get(f47_node_ids, f47_size_id).found is no then
                set f47_size_slot to vc_bucket_map_get(f47_sizes, f47_size_id)
                set f47_warnings to add_parse_warning(f47_warnings, "line " + to_text(f47_size_slot.value.line) + ": size references unknown node " + f47_size_id)
            end
        end
        set f47_edges to []
        set f47_next_edge to 1
        for each f47_edge in f47_pending_edges
            if vc_bucket_map_get(f47_node_ids, f47_edge.source).found is no or vc_bucket_map_get(f47_node_ids, f47_edge.target).found is no then
                set f47_warnings to add_parse_warning(f47_warnings, "line " + to_text(f47_edge.line) + ": edge " + f47_edge.source + " -> " + f47_edge.target + ": unknown node")
            else
                append("f47_edges", {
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

    // Canonical document validity predicate: a document is valid iff the
    // parser recognized at least one non-empty directive. Empty, whitespace,
    // comment-only, BOM-only, and lone-marker files are all blank/corrupt and
    // every load/backup/snapshot/copy/recovery path must agree on this rule.
    to vc_report_is_blank(report)
        if not is_record(report) then
            give back yes
        end
        if is_finite_number(report.recognized) is yes then
            if report.recognized > 0 then
                give back no
            end
        end
        give back yes
    end

    to vc_report_is_valid(report)
        if vc_report_is_blank(report) is yes then
            give back no
        end
        give back yes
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
        // A clone keeps the source box geometry unless the replacement label
        // needs a wider box, so resized boxes duplicate faithfully.
        set dn_index to length(dn_doc.nodes) - 1
        set dn_cloned to dn_doc.nodes[dn_index]
        set dn_width to larger(dn_source.width, node_width_for(dn_label))
        set dn_width to larger(MIN_NODE_WIDTH, clamp_dimension(dn_width, dn_source.width))
        set dn_height to larger(NODE_HEIGHT, clamp_dimension(dn_source.height, NODE_HEIGHT))
        set dn_cloned to {id: dn_cloned.id, label: dn_cloned.label, x: dn_cloned.x, y: dn_cloned.y, width: dn_width, height: dn_height}
        set dn_doc to {title: dn_doc.title, nodes: list_replace(dn_doc.nodes, dn_index, dn_cloned), edges: dn_doc.edges, next_node: dn_doc.next_node, next_edge: dn_doc.next_edge}
        give back {doc: dn_doc, node: dn_cloned}
    end

    to rename_node_id(doc, old_id, new_id)
        set doc to vc_as_document(doc)
        set rni_old to trim(to_text(old_id))
        set rni_new to sanitize_id(new_id)
        if find_node(doc, rni_old) is nothing then
            give back {doc: doc, ok: no, error: "Unknown node: " + warning_token(rni_old)}
        end
        if rni_new is "" then
            give back {doc: doc, ok: no, error: "New node id is empty."}
        end
        if rni_new is rni_old then
            give back {doc: doc, ok: yes, error: ""}
        end
        if find_node(doc, rni_new) is not nothing then
            give back {doc: doc, ok: no, error: "Node id already exists: " + warning_token(rni_new)}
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
            give back {doc: doc, ok: no, error: "Unknown edge: " + warning_token(edge_id)}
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
        set tpo_present to vc_bucket_map_new()
        set tpo_indegree to vc_bucket_map_new()
        set tpo_adjacency to vc_bucket_map_new()
        set tpo_incoming to vc_bucket_map_new()
        set tpo_unique to 0
        for each tpo_node in doc.nodes
            set tpo_p_slot to vc_bucket_map_get(tpo_present, tpo_node.id)
            if tpo_p_slot.found is no then
                set tpo_unique to tpo_unique + 1
            end
            set tpo_present to vc_bucket_map_put(tpo_present, tpo_node.id, yes)
            set tpo_indegree to vc_bucket_map_put(tpo_indegree, tpo_node.id, 0)
        end
        for each tpo_edge in doc.edges
            set tpo_source_slot to vc_bucket_map_get(tpo_present, tpo_edge.source)
            set tpo_target_slot to vc_bucket_map_get(tpo_present, tpo_edge.target)
            set tpo_endpoints_present to no
            if tpo_source_slot.found is yes and tpo_target_slot.found is yes then
                if tpo_source_slot.value is yes and tpo_target_slot.value is yes then
                    set tpo_endpoints_present to yes
                end
            end
            if tpo_endpoints_present is yes then
                set tpo_slot to vc_bucket_map_get(tpo_indegree, tpo_edge.target)
                set tpo_indegree to vc_bucket_map_put(tpo_indegree, tpo_edge.target, tpo_slot.value + 1)
                set tpo_a_slot to vc_bucket_map_get(tpo_adjacency, tpo_edge.source)
                set tpo_targets to []
                if tpo_a_slot.found is yes and is_list(tpo_a_slot.value) then
                    set tpo_targets to tpo_a_slot.value
                end
                set tpo_adjacency to vc_bucket_map_put(tpo_adjacency, tpo_edge.source, push(tpo_targets, tpo_edge.target))
                set tpo_in_slot to vc_bucket_map_get(tpo_incoming, tpo_edge.target)
                set tpo_sources to []
                if tpo_in_slot.found is yes and is_list(tpo_in_slot.value) then
                    set tpo_sources to tpo_in_slot.value
                end
                set tpo_incoming to vc_bucket_map_put(tpo_incoming, tpo_edge.target, push(tpo_sources, tpo_edge.source))
            end
        end
        set tpo_queue to []
        for each tpo_node in doc.nodes
            set tpo_i_slot to vc_bucket_map_get(tpo_indegree, tpo_node.id)
            if tpo_i_slot.found is yes and tpo_i_slot.value is 0 then
                append("tpo_queue", tpo_node.id)
            end
        end
        set tpo_order to []
        set tpo_seen to vc_bucket_map_new()
        set tpo_i to 0
        while tpo_i < length(tpo_queue)
            set tpo_id to tpo_queue[tpo_i]
            set tpo_seen_slot to vc_bucket_map_get(tpo_seen, tpo_id)
            if tpo_seen_slot.found is no or tpo_seen_slot.value is no then
                set tpo_seen to vc_bucket_map_put(tpo_seen, tpo_id, yes)
                append("tpo_order", tpo_id)
                set tpo_a_now_slot to vc_bucket_map_get(tpo_adjacency, tpo_id)
                set tpo_targets_now to []
                if tpo_a_now_slot.found is yes and is_list(tpo_a_now_slot.value) then
                    set tpo_targets_now to tpo_a_now_slot.value
                end
                for each tpo_target in tpo_targets_now
                    set tpo_slot to vc_bucket_map_get(tpo_indegree, tpo_target)
                    set tpo_existing_indegree to 0
                    if tpo_slot.found is yes then
                        set tpo_existing_indegree to tpo_slot.value
                    end
                    set tpo_remaining to tpo_existing_indegree - 1
                    set tpo_indegree to vc_bucket_map_put(tpo_indegree, tpo_target, tpo_remaining)
                    if tpo_remaining is 0 then
                        append("tpo_queue", tpo_target)
                    end
                end
            end
            set tpo_i to tpo_i + 1
        end
        if length(tpo_order) < tpo_unique then
            set tpo_remaining_ids to []
            set tpo_reported to vc_bucket_map_new()
            for each tpo_node in doc.nodes
                set tpo_seen_here to vc_bucket_map_get(tpo_seen, tpo_node.id)
                set tpo_r_slot to vc_bucket_map_get(tpo_reported, tpo_node.id)
                if tpo_seen_here.found is no and tpo_r_slot.found is no then
                    set tpo_reported to vc_bucket_map_put(tpo_reported, tpo_node.id, yes)
                    append("tpo_remaining_ids", tpo_node.id)
                end
            end
            // Kahn leftovers include nodes downstream of a cycle. Follow
            // incoming edges within the leftover subgraph from one leftover
            // node until a vertex repeats; only that repeated segment is an
            // actual cycle, not every unseen node.
            set tpo_cycle to []
            if length(tpo_remaining_ids) > 0 then
                set tpo_cur to tpo_remaining_ids[0]
                set tpo_path to []
                set tpo_pos to vc_bucket_map_new()
                set tpo_guard to 0
                set tpo_cur_pos_slot to vc_bucket_map_get(tpo_pos, tpo_cur)
                while tpo_guard <= tpo_unique
                    if tpo_cur_pos_slot.found is yes then
                        if tpo_cur_pos_slot.value >= 0 then
                            break
                        end
                    end
                    set tpo_guard to tpo_guard + 1
                    set tpo_pos to vc_bucket_map_put(tpo_pos, tpo_cur, length(tpo_path))
                    append("tpo_path", tpo_cur)
                    set tpo_pred to nothing
                    set tpo_in_slot to vc_bucket_map_get(tpo_incoming, tpo_cur)
                    if tpo_in_slot.found is yes and is_list(tpo_in_slot.value) then
                        for each tpo_candidate in tpo_in_slot.value
                            if tpo_pred is nothing then
                                set tpo_cand_seen to vc_bucket_map_get(tpo_seen, tpo_candidate)
                                if tpo_cand_seen.found is no or tpo_cand_seen.value is no then
                                    set tpo_pred to tpo_candidate
                                end
                            end
                        end
                    end
                    if tpo_pred is nothing then
                        break
                    end
                    set tpo_cur to tpo_pred
                    set tpo_cur_pos_slot to vc_bucket_map_get(tpo_pos, tpo_cur)
                end
                set tpo_cycle_start to -1
                set tpo_end_pos_slot to vc_bucket_map_get(tpo_pos, tpo_cur)
                if tpo_end_pos_slot.found is yes then
                    set tpo_cycle_start to tpo_end_pos_slot.value
                end
                if tpo_cycle_start >= 0 then
                    set tpo_cycle_idx to tpo_cycle_start
                    while tpo_cycle_idx < length(tpo_path)
                        append("tpo_cycle", tpo_path[tpo_cycle_idx])
                        set tpo_cycle_idx to tpo_cycle_idx + 1
                    end
                end
            end
            if length(tpo_cycle) is 0 then
                set tpo_cycle to tpo_remaining_ids
            end
            give back {ok: no, order: tpo_order, cycle: tpo_cycle}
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
            set vd_raw_nodes to take(doc.nodes, MAX_NODES)
        end
        set vd_raw_edges to []
        if is_list(doc.edges) then
            set vd_raw_edges to take(doc.edges, MAX_EDGES)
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
                    set vd_issues to vc_add_validation_issue(vd_issues, "node " + vd_raw_id + " has a non-finite or invalid number")
                end
                if is_finite_number(vd_raw_node.x) is yes and is_finite_number(vd_raw_node.y) is yes then
                    if vd_raw_node.x < -MAX_COORD or vd_raw_node.x > MAX_COORD or vd_raw_node.y < -MAX_COORD or vd_raw_node.y > MAX_COORD then
                        set vd_issues to vc_add_validation_issue(vd_issues, "node " + vd_raw_id + " is outside the supported coordinate range")
                    end
                end
                if is_finite_number(vd_raw_node.width) is yes and is_finite_number(vd_raw_node.height) is yes then
                    if vd_raw_node.width < MIN_NODE_WIDTH or vd_raw_node.height < NODE_HEIGHT then
                        set vd_issues to vc_add_validation_issue(vd_issues, "node " + vd_raw_id + " is smaller than the minimum box size")
                    end
                    if vd_raw_node.width > MAX_NODE_DIMENSION or vd_raw_node.height > MAX_NODE_DIMENSION then
                        set vd_issues to vc_add_validation_issue(vd_issues, "node " + vd_raw_id + " is larger than the maximum box size")
                    end
                end
            end
        end
        // Validate ids/labels and canonical duplicate ids directly against
        // raw records so normalized-out entries are still reported.
        set vd_seen to vc_bucket_map_new()
        for each vd_raw_node in vd_raw_nodes
            if is_record(vd_raw_node) then
                set vd_node to vc_node_record(vd_raw_node)
                if vd_node is not nothing then
                    set vd_node_id to warning_token(vc_text_field(vd_raw_node.id))
                    if is_valid_id_text(vc_text_field(vd_raw_node.id)) is no then
                        set vd_issues to vc_add_validation_issue(vd_issues, "node " + vd_node_id + " has an invalid id")
                    end
                    if sanitize_label(vc_text_field(vd_raw_node.label)) is "" then
                        set vd_issues to vc_add_validation_issue(vd_issues, "node " + vd_node_id + " has an empty label")
                    end
                    if vd_node.id is not "" then
                        set vd_seen_slot to vc_bucket_map_get(vd_seen, vd_node.id)
                        set vd_seen_count to 0
                        if vd_seen_slot.found is yes then
                            set vd_seen_count to vd_seen_slot.value
                        end
                        if vd_seen_count > 0 then
                            set vd_issues to vc_add_validation_issue(vd_issues, "duplicate node id " + vd_node.id)
                        end
                        set vd_seen to vc_bucket_map_put(vd_seen, vd_node.id, vd_seen_count + 1)
                    end
                end
            end
        end
        set vd_edges_seen to vc_bucket_map_new()
        for each vd_raw_edge in vd_raw_edges
            if is_record(vd_raw_edge) then
                set vd_edge to vc_edge_record(vd_raw_edge)
                if vd_edge is not nothing then
                    set vd_raw_edge_id to vc_text_field(vd_raw_edge.id)
                    set vd_edge_id to warning_token(vd_raw_edge_id)
                    if is_valid_id_text(vd_raw_edge_id) is no then
                        set vd_issues to vc_add_validation_issue(vd_issues, "edge " + vd_edge_id + " has an invalid id")
                    end
                    if vd_edge.id is not "" then
                        set vd_edge_slot to vc_bucket_map_get(vd_edges_seen, vd_edge.id)
                        set vd_edge_count to 0
                        if vd_edge_slot.found is yes then
                            set vd_edge_count to vd_edge_slot.value
                        end
                        if vd_edge_count > 0 then
                            set vd_issues to vc_add_validation_issue(vd_issues, "duplicate edge id " + vd_edge.id)
                        end
                        set vd_edges_seen to vc_bucket_map_put(vd_edges_seen, vd_edge.id, vd_edge_count + 1)
                    end
                    set vd_raw_source to vc_text_field(vd_raw_edge.source)
                    set vd_raw_target to vc_text_field(vd_raw_edge.target)
                    if trim(vd_raw_source) is "" or trim(vd_raw_target) is "" then
                        set vd_issues to vc_add_validation_issue(vd_issues, "edge " + vd_edge_id + " has an empty endpoint")
                    else
                        if is_valid_id_text(vd_raw_source) is no then
                            set vd_issues to vc_add_validation_issue(vd_issues, "edge " + vd_edge_id + " has an invalid source id")
                        end
                        if is_valid_id_text(vd_raw_target) is no then
                            set vd_issues to vc_add_validation_issue(vd_issues, "edge " + vd_edge_id + " has an invalid target id")
                        end
                    end
                    set vd_source_slot to vc_bucket_map_get(vd_seen, vd_edge.source)
                    if vd_edge.source is "" or vd_source_slot.found is no or vd_source_slot.value is 0 then
                        set vd_issues to vc_add_validation_issue(vd_issues, "edge " + vd_edge_id + " has unknown source " + vd_edge.source)
                    end
                    set vd_target_slot to vc_bucket_map_get(vd_seen, vd_edge.target)
                    if vd_edge.target is "" or vd_target_slot.found is no or vd_target_slot.value is 0 then
                        set vd_issues to vc_add_validation_issue(vd_issues, "edge " + vd_edge_id + " has unknown target " + vd_edge.target)
                    end
                end
            end
        end
        give back vd_issues
    end

    to stats_document(doc)
        set doc to vc_dedupe_nodes(doc)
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

    to vc_diff_bounded_line(value)
        set vdbl_text to to_text(value)
        if length(vdbl_text) > MAX_LINE_CHARS then
            set vdbl_text to text.slice(vdbl_text, 0, MAX_LINE_CHARS)
        end
        if vc_text_exceeds_byte_limit(vdbl_text, MAX_LINE_BYTES) is yes then
            set vdbl_text to vc_truncate_text_bytes(vdbl_text, MAX_LINE_BYTES)
        end
        give back vdbl_text
    end

    to vc_diff_add(lines, used, value)
        if not is_list(lines) or is_finite_number(used) is no then
            give back {ok: no, lines: lines, used: used}
        end
        if length(lines) >= MAX_DIFF_LINES then
            give back {ok: no, lines: lines, used: used}
        end
        set vda_line to vc_diff_bounded_line(value)
        set vda_size to vc_text_byte_length_safe(vda_line)
        if vda_size < 0 then
            give back {ok: no, lines: lines, used: used}
        end
        set vda_sep to 0
        if length(lines) > 0 then
            set vda_sep to 1
        end
        if used + vda_sep + vda_size > MAX_FILE_BYTES - 1024 then
            give back {ok: no, lines: lines, used: used}
        end
        give back {ok: yes, lines: push(lines, vda_line), used: used + vda_sep + vda_size}
    end

    to diff_documents(left, right)
        set left to vc_dedupe_nodes(left)
        set right to vc_dedupe_nodes(right)
        set dd_lines to []
        set dd_used to 0
        set dd_total to 0
        set dd_added_nodes to 0
        set dd_removed_nodes to 0
        set dd_changed_nodes to 0
        set dd_added_edges to 0
        set dd_removed_edges to 0
        if left.title is not right.title then
            set dd_total to dd_total + 1
            if length(dd_lines) < MAX_DIFF_LINES - 1 then
                set dd_added to vc_diff_add(dd_lines, dd_used, "title ~ " + left.title + " -> " + right.title)
                if dd_added.ok is yes then
                    set dd_lines to dd_added.lines
                    set dd_used to dd_added.used
                end
            end
        end
        set dd_left_map to vc_bucket_map_new()
        for each dd_ln in left.nodes
            set dd_left_map to vc_bucket_map_put(dd_left_map, dd_ln.id, dd_ln)
        end
        set dd_right_map to vc_bucket_map_new()
        for each dd_rn in right.nodes
            set dd_right_map to vc_bucket_map_put(dd_right_map, dd_rn.id, dd_rn)
        end
        for each dd_ln in left.nodes
            set dd_rn to node_from_map(dd_right_map, dd_ln.id)
            if dd_rn is nothing then
                set dd_removed_nodes to dd_removed_nodes + 1
                set dd_total to dd_total + 1
                if length(dd_lines) < MAX_DIFF_LINES - 1 then
                    set dd_added to vc_diff_add(dd_lines, dd_used, "node - " + dd_ln.id + " " + dd_ln.label)
                    if dd_added.ok is yes then
                        set dd_lines to dd_added.lines
                        set dd_used to dd_added.used
                    end
                end
            else
                set dd_mark to no
                if dd_ln.label is not dd_rn.label then
                    set dd_mark to yes
                    set dd_total to dd_total + 1
                    if length(dd_lines) < MAX_DIFF_LINES - 1 then
                        set dd_added to vc_diff_add(dd_lines, dd_used, "node ~ " + dd_ln.id + " label: " + dd_ln.label + " -> " + dd_rn.label)
                        if dd_added.ok is yes then
                            set dd_lines to dd_added.lines
                            set dd_used to dd_added.used
                        end
                    end
                end
                if dd_ln.x is not dd_rn.x or dd_ln.y is not dd_rn.y then
                    set dd_mark to yes
                    set dd_total to dd_total + 1
                    if length(dd_lines) < MAX_DIFF_LINES - 1 then
                        set dd_added to vc_diff_add(dd_lines, dd_used, "node ~ " + dd_ln.id + " position: " + to_text(dd_ln.x) + "," + to_text(dd_ln.y) + " -> " + to_text(dd_rn.x) + "," + to_text(dd_rn.y))
                        if dd_added.ok is yes then
                            set dd_lines to dd_added.lines
                            set dd_used to dd_added.used
                        end
                    end
                end
                if dd_ln.width is not dd_rn.width or dd_ln.height is not dd_rn.height then
                    set dd_mark to yes
                    set dd_total to dd_total + 1
                    if length(dd_lines) < MAX_DIFF_LINES - 1 then
                        set dd_added to vc_diff_add(dd_lines, dd_used, "node ~ " + dd_ln.id + " size: " + to_text(dd_ln.width) + "x" + to_text(dd_ln.height) + " -> " + to_text(dd_rn.width) + "x" + to_text(dd_rn.height))
                        if dd_added.ok is yes then
                            set dd_lines to dd_added.lines
                            set dd_used to dd_added.used
                        end
                    end
                end
                if dd_mark is yes then
                    set dd_changed_nodes to dd_changed_nodes + 1
                end
            end
        end
        for each dd_rn in right.nodes
            if node_from_map(dd_left_map, dd_rn.id) is nothing then
                set dd_added_nodes to dd_added_nodes + 1
                set dd_total to dd_total + 1
                if length(dd_lines) < MAX_DIFF_LINES - 1 then
                    set dd_added to vc_diff_add(dd_lines, dd_used, "node + " + dd_rn.id + " " + dd_rn.label)
                    if dd_added.ok is yes then
                        set dd_lines to dd_added.lines
                        set dd_used to dd_added.used
                    end
                end
            end
        end
        set dd_right_counts to vc_bucket_map_new()
        for each dd_re in right.edges
            set dd_sig to edge_signature(dd_re)
            set dd_right_counts to vc_bucket_map_adjust(dd_right_counts, dd_sig, 1)
        end
        for each dd_le in left.edges
            set dd_sig to edge_signature(dd_le)
            set dd_slot to vc_bucket_map_get(dd_right_counts, dd_sig)
            set dd_pair_present to no
            if dd_slot.found is yes then
                if dd_slot.value > 0 then
                    set dd_pair_present to yes
                end
            end
            if dd_pair_present is yes then
                set dd_right_counts to vc_bucket_map_put(dd_right_counts, dd_sig, dd_slot.value - 1)
            else
                set dd_removed_edges to dd_removed_edges + 1
                set dd_total to dd_total + 1
                if length(dd_lines) < MAX_DIFF_LINES - 1 then
                    set dd_added to vc_diff_add(dd_lines, dd_used, "edge - " + dd_sig)
                    if dd_added.ok is yes then
                        set dd_lines to dd_added.lines
                        set dd_used to dd_added.used
                    end
                end
            end
        end
        set dd_left_counts to vc_bucket_map_new()
        for each dd_le in left.edges
            set dd_sig to edge_signature(dd_le)
            set dd_left_counts to vc_bucket_map_adjust(dd_left_counts, dd_sig, 1)
        end
        for each dd_re in right.edges
            set dd_sig to edge_signature(dd_re)
            set dd_slot to vc_bucket_map_get(dd_left_counts, dd_sig)
            set dd_pair_present to no
            if dd_slot.found is yes then
                if dd_slot.value > 0 then
                    set dd_pair_present to yes
                end
            end
            if dd_pair_present is yes then
                set dd_left_counts to vc_bucket_map_put(dd_left_counts, dd_sig, dd_slot.value - 1)
            else
                set dd_added_edges to dd_added_edges + 1
                set dd_total to dd_total + 1
                if length(dd_lines) < MAX_DIFF_LINES - 1 then
                    set dd_added to vc_diff_add(dd_lines, dd_used, "edge + " + dd_sig)
                    if dd_added.ok is yes then
                        set dd_lines to dd_added.lines
                        set dd_used to dd_added.used
                    end
                end
            end
        end
        set dd_truncated to no
        if dd_total > length(dd_lines) then
            set dd_truncated to yes
            if length(dd_lines) < MAX_DIFF_LINES then
                set dd_added to vc_diff_add(dd_lines, dd_used, "additional changes suppressed")
                if dd_added.ok is yes then
                    set dd_lines to dd_added.lines
                    set dd_used to dd_added.used
                end
            end
        end
        give back {
            ok: yes,
            lines: dd_lines,
            changes: dd_total,
            truncated: dd_truncated,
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
        if not is_text(value) or value is "" then
            give back no
        end
        // lstat identifies a real directory without enumerating its entries;
        // path.list here would materialize every name as a side effect of a
        // simple type check.
        set vpd_stat to nothing
        try
            set vpd_stat to path.lstat(value)
        catch vpd_error
            give back no
        end
        if not is_record(vpd_stat) then
            give back no
        end
        if vpd_stat.is_symlink is yes or vpd_stat.kind is "symlink" then
            give back no
        end
        if is_text(vpd_stat.kind) and vpd_stat.kind is "directory" then
            give back yes
        end
        give back no
    end

    to vc_path_is_virtual_prefix(value)
        if not is_text(value) or value is "" then
            give back no
        end
        if value is "/dev" or starts_with(value, "/dev/") then
            give back yes
        end
        if value is "/proc" or starts_with(value, "/proc/") then
            give back yes
        end
        if value is "/sys" or starts_with(value, "/sys/") then
            give back yes
        end
        give back no
    end

    to vc_path_is_special_device(value)
        if not is_text(value) or value is "" then
            give back no
        end
        // Reject any non-regular/non-directory lstat kind (character/block
        // devices, FIFOs, sockets, etc.) even outside the virtual trees.
        set vc_stat to nothing
        try
            set vc_stat to path.lstat(value)
        catch vc_stat_error
            set vc_stat to nothing
        end
        if is_record(vc_stat) then
            if vc_stat.is_symlink is not yes and vc_stat.kind is not "symlink" then
                if is_text(vc_stat.kind) and vc_stat.kind is not "file" and vc_stat.kind is not "directory" then
                    give back yes
                end
            end
        end
        set vc_normalized to to_text(path.normalize(value))
        if vc_path_is_virtual_prefix(vc_normalized) is yes then
            give back yes
        end
        set vc_resolved to vc_normalized
        try
            set vc_resolved to to_text(path.resolve(value))
        catch error
            set vc_resolved to vc_normalized
        end
        if vc_path_is_virtual_prefix(vc_resolved) is yes then
            give back yes
        end
        // An alias (including a symlink) may resolve to a non-regular target
        // outside the virtual trees; reject that target kind as well.
        set vc_target_stat to nothing
        try
            set vc_target_stat to path.lstat(vc_resolved)
        catch vc_target_error
            set vc_target_stat to nothing
        end
        if is_record(vc_target_stat) then
            if vc_target_stat.is_symlink is not yes and vc_target_stat.kind is not "symlink" then
                if is_text(vc_target_stat.kind) and vc_target_stat.kind is not "file" and vc_target_stat.kind is not "directory" then
                    give back yes
                end
            end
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

    to vc_close_handle_quiet(handle)
        if handle is nothing then
            give back no
        end
        try
            files.close(handle)
            give back yes
        catch close_error
            give back no
        end
        give back no
    end

    to vc_leaf_name(value)
        if not is_text(value) or value is "" then
            give back ""
        end
        set vln_base to path.filename(value)
        if vln_base is nothing then
            give back ""
        end
        give back to_text(vln_base)
    end

    // Core exposes path-based file operations rather than openat/O_NOFOLLOW.
    // On Linux, files.open_lines returns a kernel handle whose descriptor is
    // visible as /proc/self/fd/N. Pinning that descriptor anchors all child
    // lookups, creates, reads, and renames to the exact directory or file
    // inode opened here, so a same-user path swap after validation cannot
    // redirect I/O to a symlink or a different parent directory.
    to vc_text_list_has(items, target)
        if not is_list(items) or not is_text(target) then
            give back no
        end
        for each item in items
            if is_text(item) and item is target then
                give back yes
            end
        end
        give back no
    end

    // Only canonical /proc/self/fd/<number> spellings are descriptors. Any
    // other caller-supplied path is rejected instead of being trusted as an
    // open descriptor reference.
    to vc_is_proc_fd_path(fd_path)
        if not is_text(fd_path) then
            give back no
        end
        if starts_with(fd_path, "/proc/self/fd/") is no then
            give back no
        end
        set vpf_leaf to text.slice(fd_path, 14, length(fd_path) - 14)
        if vpf_leaf is "" then
            give back no
        end
        if length(vpf_leaf) > 10 then
            give back no
        end
        if is_integer_text(vpf_leaf) is no then
            give back no
        end
        set vpf_num to to_int_or(vpf_leaf, -1)
        if vpf_num < 0 then
            give back no
        end
        if to_text(vpf_num) is not vpf_leaf then
            give back no
        end
        give back yes
    end

    to vc_fd_identity_info(fd_path)
        if vc_is_proc_fd_path(fd_path) is no then
            give back ""
        end
        set vfi_num to vc_leaf_name(fd_path)
        if vfi_num is "" or is_integer_text(vfi_num) is no then
            give back ""
        end
        set vfi_info to ""
        try
            set vfi_info to files.read("/proc/self/fdinfo/" + vfi_num)
        catch vfi_read_error
            give back ""
        end
        set vfi_ino to ""
        set vfi_mnt to ""
        for each vfi_line in text.split(vfi_info, "\n")
            if starts_with(vfi_line, "ino:") then
                set vfi_ino to trim(text.slice(vfi_line, 4, length(vfi_line) - 4))
            else if starts_with(vfi_line, "mnt_id:") then
                set vfi_mnt to trim(text.slice(vfi_line, 7, length(vfi_line) - 7))
            end
        end
        if vfi_ino is "" or vfi_mnt is "" then
            give back ""
        end
        give back vfi_mnt + ":" + vfi_ino
    end

    to vc_anchor_is_active(fd_path)
        if vc_is_proc_fd_path(fd_path) is no then
            give back no
        end
        set vac_current to vc_fd_identity_info(fd_path)
        if vac_current is "" then
            give back no
        end
        for each vac_record in vc_active_anchors
            if is_record(vac_record) and vac_record.fd_path is fd_path and vac_record.identity is vac_current then
                give back yes
            end
        end
        give back no
    end

    to vc_anchor_register(fd_path, identity)
        if vc_is_proc_fd_path(fd_path) is no or not is_text(identity) or identity is "" then
            give back nothing
        end
        set var_out to []
        set var_replaced to no
        for each var_record in vc_active_anchors
            if is_record(var_record) and var_record.fd_path is fd_path then
                append("var_out", {fd_path: fd_path, identity: identity})
                set var_replaced to yes
            else
                append("var_out", var_record)
            end
        end
        if var_replaced is no then
            append("var_out", {fd_path: fd_path, identity: identity})
        end
        set vc_active_anchors to take(var_out, 256)
        give back nothing
    end

    // A verified anchored child path has exactly the canonical shape
    // /proc/self/fd/<number>/<single-leaf> whose parent descriptor is an
    // actively pinned directory anchor. Caller-supplied descriptor numbers
    // that were never verified by an internal pin are rejected here.
    to vc_is_proc_fd_child_path(value)
        if not is_text(value) then
            give back no
        end
        if starts_with(value, "/proc/self/fd/") is no then
            give back no
        end
        set vpfcp_rest to text.slice(value, 14, length(value) - 14)
        set vpfcp_parts to text.split(vpfcp_rest, "/")
        if length(vpfcp_parts) is not 2 then
            give back no
        end
        if vc_is_proc_fd_path("/proc/self/fd/" + vpfcp_parts[0]) is no then
            give back no
        end
        if vpfcp_parts[1] is "" or vpfcp_parts[1] is "." or vpfcp_parts[1] is ".." then
            give back no
        end
        if vc_anchor_is_active("/proc/self/fd/" + vpfcp_parts[0]) is no then
            give back no
        end
        give back yes
    end

    to vc_path_is_forbidden_input(value)
        if not is_text(value) or value is "" then
            give back no
        end
        set vpfi_norm to to_text(path.normalize(value))
        if vc_path_is_virtual_prefix(vpfi_norm) is no then
            give back no
        end
        if starts_with(vpfi_norm, "/proc/self/fd/") is yes and vc_is_proc_fd_child_path(vpfi_norm) is yes then
            give back no
        end
        give back yes
    end

    to vc_fd_link(fd_path)
        if vc_is_proc_fd_path(fd_path) is no then
            give back ""
        end
        try
            give back to_text(path.readlink(fd_path))
        catch vfl_error
            give back ""
        end
    end

    to vc_fd_candidates(expected_real)
        if not is_text(expected_real) or expected_real is "" then
            give back []
        end
        set vfc_entries to []
        set vfc_listing to vc_directory_names_bounded("/proc/self/fd", MAX_DIRECTORY_ENTRIES)
        if vfc_listing.ok is no then
            give back []
        end
        set vfc_entries to vfc_listing.names
        set vfc_out to []
        for each vfc_entry in vfc_entries
            set vfc_cand to "/proc/self/fd/" + to_text(vfc_entry)
            if vc_fd_link(vfc_cand) is expected_real then
                set vfc_out to push(vfc_out, vfc_cand)
            end
        end
        give back vfc_out
    end

    // Stat the exact inode behind a pinned /proc/self/fd descriptor rather
    // than a mutable public path. Directories can be addressed with a trailing
    // slash; for regular files the descriptor target is resolved and the
    // descriptor identity is rechecked against the same file afterward.
    to vc_pinned_fd_stat(fd_path, expected_real)
        if not is_text(fd_path) or not is_text(expected_real) or expected_real is "" then
            give back nothing
        end
        if vc_is_proc_fd_path(fd_path) is no then
            give back nothing
        end
        if vc_fd_link(fd_path) is not expected_real then
            give back nothing
        end
        set pfs_dir_stat to vc_path_lstat_safe(fd_path + "/")
        if pfs_dir_stat is not nothing then
            if pfs_dir_stat.kind is "directory" then
                give back pfs_dir_stat
            end
        end
        set pfs_real to vc_realpath_safe(fd_path)
        if pfs_real is "" or pfs_real is not expected_real then
            give back nothing
        end
        set pfs_stat to vc_path_lstat_safe(pfs_real)
        if pfs_stat is nothing then
            give back nothing
        end
        try
            if path.same_file(fd_path, pfs_real) is no then
                give back nothing
            end
        catch pfs_same_error
            give back nothing
        end
        give back pfs_stat
    end

    // Open the exact descriptor belonging to the newly opened handle. Never
    // trust descriptor-number disappearance across close/reopen: snapshot the
    // matching descriptors before opening, identify the single newly added
    // descriptor while the returned handle is still open, and verify its
    // identity against the expected canonical file. Concurrent same-inode
    // opens make the delta ambiguous, so fail closed and close our handle.
    to vc_pin_exact_fd(open_path, expected_real, want_dir)
        if not is_text(open_path) or open_path is "" or not is_text(expected_real) or expected_real is "" then
            give back {ok: no, fd_path: "", handle: nothing}
        end
        // Never treat a caller-supplied direct /proc/self/fd/N spelling (or
        // any other virtual-filesystem spelling) as a path to open; anchored
        // child paths /proc/self/fd/N/leaf remain valid only after their
        // pinned parent and opened inode are verified.
        if vc_path_is_forbidden_input(open_path) is yes then
            give back {ok: no, fd_path: "", handle: nothing}
        end
        set pef_before_paths to vc_fd_candidates(expected_real)
        set pef_handle to nothing
        try
            set pef_handle to files.open_lines(open_path)
        catch pef_open_error
            give back {ok: no, fd_path: "", handle: nothing}
        end
        if pef_handle is nothing then
            give back {ok: no, fd_path: "", handle: nothing}
        end
        set pef_after_paths to vc_fd_candidates(expected_real)
        set pef_new to []
        for each pef_cand in pef_after_paths
            if vc_text_list_has(pef_before_paths, pef_cand) is no then
                set pef_new to push(pef_new, pef_cand)
            end
        end
        if length(pef_new) is not 1 then
            vc_close_handle_quiet(pef_handle)
            give back {ok: no, fd_path: "", handle: nothing}
        end
        set pef_exact_path to pef_new[0]
        set pef_exact_info to vc_fd_identity_info(pef_exact_path)
        if pef_exact_info is "" then
            vc_close_handle_quiet(pef_handle)
            give back {ok: no, fd_path: "", handle: nothing}
        end
        if vc_fd_link(pef_exact_path) is not expected_real then
            vc_close_handle_quiet(pef_handle)
            give back {ok: no, fd_path: "", handle: nothing}
        end
        if want_dir is yes then
            set pef_stat to vc_path_lstat_safe(pef_exact_path + "/")
            if pef_stat is nothing then
                vc_close_handle_quiet(pef_handle)
                give back {ok: no, fd_path: "", handle: nothing}
            end
            if pef_stat.kind is not "directory" then
                vc_close_handle_quiet(pef_handle)
                give back {ok: no, fd_path: "", handle: nothing}
            end
        else
            set pef_stat to vc_pinned_fd_stat(pef_exact_path, expected_real)
            if vc_stat_is_regular(pef_stat) is no then
                vc_close_handle_quiet(pef_handle)
                give back {ok: no, fd_path: "", handle: nothing}
            end
        end
        try
            if path.same_file(pef_exact_path, expected_real) is no then
                vc_close_handle_quiet(pef_handle)
                give back {ok: no, fd_path: "", handle: nothing}
            end
        catch pef_same_error
            vc_close_handle_quiet(pef_handle)
            give back {ok: no, fd_path: "", handle: nothing}
        end
        if vc_fd_identity_info(pef_exact_path) is not pef_exact_info then
            vc_close_handle_quiet(pef_handle)
            give back {ok: no, fd_path: "", handle: nothing}
        end
        if want_dir is yes then
            vc_anchor_register(pef_exact_path, pef_exact_info)
        end
        give back {ok: yes, fd_path: pef_exact_path, identity: pef_exact_info, handle: pef_handle}
    end

    // Capture the device/mount + inode identity of a path by pinning an exact
    // descriptor for it and reading /proc/self/fdinfo. path.lstat omits
    // inode/device fields, so this is the identity anchor compared against
    // the descriptor later used for reads.
    to vc_path_identity(value, want_dir)
        if not is_text(value) or value is "" then
            give back ""
        end
        set vpi_real to vc_realpath_safe(value)
        if vpi_real is "" then
            give back ""
        end
        set vpi_pin to vc_pin_exact_fd(value, vpi_real, want_dir)
        if vpi_pin.ok is no then
            give back ""
        end
        set vpi_identity to vpi_pin.identity
        vc_close_handle_quiet(vpi_pin.handle)
        give back vpi_identity
    end

    to vc_pinned_stat_any(fd_path, expected_real)
        set vpsa_real to expected_real
        if not is_text(vpsa_real) or vpsa_real is "" then
            set vpsa_real to vc_fd_link(fd_path)
        end
        if not is_text(vpsa_real) or vpsa_real is "" then
            give back nothing
        end
        give back vc_pinned_fd_stat(fd_path, vpsa_real)
    end

    to vc_pin_dir_fd(dir_path)
        if not is_text(dir_path) or dir_path is "" then
            give back {ok: no, fd_path: "", dir: "", handle: nothing}
        end
        // Never trust caller-supplied /proc/self/fd spellings as directories;
        // every pin starts from a validated filesystem path.
        if vc_path_is_forbidden_input(dir_path) is yes then
            give back {ok: no, fd_path: "", dir: "", handle: nothing}
        end
        // Check the lexical path before canonicalization: resolving both
        // sides makes an ancestor symlink compare equal to its target.
        if vc_path_has_unsafe_ancestor(dir_path) is yes then
            give back {ok: no, fd_path: "", dir: "", handle: nothing}
        end
        set pdf_real to vc_realpath_safe(dir_path)
        if pdf_real is "" then
            give back {ok: no, fd_path: "", dir: "", handle: nothing}
        end
        // Relative paths are allowed when they resolve to their own canonical
        // path without traversing a symlink.
        if vc_same_path(dir_path, pdf_real) is no then
            give back {ok: no, fd_path: "", dir: "", handle: nothing}
        end
        set pdf_self_stat to vc_path_lstat_safe(dir_path)
        if pdf_self_stat is nothing then
            give back {ok: no, fd_path: "", dir: "", handle: nothing}
        end
        if pdf_self_stat.is_symlink is yes or pdf_self_stat.kind is not "directory" then
            give back {ok: no, fd_path: "", dir: "", handle: nothing}
        end
        set pdf_stat to vc_path_lstat_safe(pdf_real)
        if pdf_stat is nothing then
            give back {ok: no, fd_path: "", dir: "", handle: nothing}
        end
        if pdf_stat.kind is not "directory" then
            give back {ok: no, fd_path: "", dir: "", handle: nothing}
        end
        if vc_path_has_unsafe_ancestor(pdf_real) is yes then
            give back {ok: no, fd_path: "", dir: "", handle: nothing}
        end
        // Record the directory inode identity from the validated path and
        // require the pinned directory descriptor to name that exact inode.
        set pdf_identity to vc_path_identity(pdf_real, yes)
        if pdf_identity is "" then
            give back {ok: no, fd_path: "", dir: "", handle: nothing}
        end
        set pdf_stat_after to vc_path_lstat_safe(pdf_real)
        if pdf_stat_after is nothing or pdf_stat_after.kind is not "directory" or pdf_stat_after.is_symlink is yes then
            give back {ok: no, fd_path: "", dir: "", handle: nothing}
        end
        if is_number(pdf_stat.size) and is_number(pdf_stat_after.size) and pdf_stat.size is not pdf_stat_after.size then
            give back {ok: no, fd_path: "", dir: "", handle: nothing}
        end
        set pdf_pin to vc_pin_exact_fd(pdf_real, pdf_real, yes)
        if pdf_pin.ok is no then
            give back {ok: no, fd_path: "", dir: "", handle: nothing}
        end
        if vc_fd_identity_info(pdf_pin.fd_path) is not pdf_identity then
            vc_close_handle_quiet(pdf_pin.handle)
            give back {ok: no, fd_path: "", dir: "", handle: nothing}
        end
        if vc_realpath_safe(pdf_pin.fd_path) is not pdf_real then
            vc_close_handle_quiet(pdf_pin.handle)
            give back {ok: no, fd_path: "", dir: "", handle: nothing}
        end
        give back {ok: yes, fd_path: pdf_pin.fd_path, dir: pdf_real, identity: pdf_identity, handle: pdf_pin.handle}
    end

    // Verify a directory anchor is still valid and points at the same inode
    // before any anchored enumeration or mutation proceeds.
    to vc_dir_anchor_valid(anchor)
        if not is_record(anchor) then
            give back no
        end
        if anchor.ok is not yes then
            give back no
        end
        if not is_text(anchor.fd_path) or vc_is_proc_fd_path(anchor.fd_path) is no then
            give back no
        end
        if not is_text(anchor.dir) or anchor.dir is "" then
            give back no
        end
        if not is_text(anchor.identity) or anchor.identity is "" then
            give back no
        end
        if vc_fd_identity_info(anchor.fd_path) is not anchor.identity then
            give back no
        end
        if vc_fd_link(anchor.fd_path) is not anchor.dir then
            give back no
        end
        set dav_stat to vc_path_lstat_safe(anchor.fd_path + "/")
        if dav_stat is nothing or vc_stat_is_directory_kind(dav_stat) is no then
            give back no
        end
        give back yes
    end

    to vc_stat_is_directory_kind(stat)
        if not is_record(stat) then
            give back no
        end
        if stat.is_symlink is yes or stat.kind is "symlink" then
            give back no
        end
        if stat.kind is "directory" then
            give back yes
        end
        give back no
    end

    // Enumerate a pinned directory through its descriptor and verify the
    // directory identity again after listing. Callers fail closed if the
    // anchor disappears or changes while entries are read.
    to vc_directory_names_anchored(anchor, limit)
        if vc_dir_anchor_valid(anchor) is no then
            give back {ok: no, names: [], error: "cannot verify pinned directory"}
        end
        set dna_listing to vc_directory_names_bounded(anchor.fd_path, limit)
        if dna_listing.ok is no then
            give back dna_listing
        end
        if vc_dir_anchor_valid(anchor) is no then
            give back {ok: no, names: [], error: "pinned directory changed while listing"}
        end
        give back dna_listing
    end

    // Open a validated regular file and pin its exact descriptor, verifying
    // that the opened inode is the expected canonical file before any bytes
    // are read. Reads use /proc/self/fd/N rather than a mutable path spelling.
    to vc_pin_file_fd_checked(anchored_path, expected_real, expected_identity)
        if not is_text(anchored_path) or not is_text(expected_real) or expected_real is "" then
            give back {ok: no, fd_path: "", identity: "", handle: nothing}
        end
        set pff_stat to vc_path_lstat_safe(anchored_path)
        if vc_stat_is_regular(pff_stat) is no then
            give back {ok: no, fd_path: "", identity: "", handle: nothing}
        end
        set pff_pin to vc_pin_exact_fd(anchored_path, expected_real, no)
        if pff_pin.ok is no then
            give back {ok: no, fd_path: "", identity: "", handle: nothing}
        end
        if is_text(expected_identity) and expected_identity is not "" then
            if vc_fd_identity_info(pff_pin.fd_path) is not expected_identity then
                vc_close_handle_quiet(pff_pin.handle)
                give back {ok: no, fd_path: "", identity: "", handle: nothing}
            end
        end
        give back {ok: yes, fd_path: pff_pin.fd_path, identity: pff_pin.identity, handle: pff_pin.handle}
    end

    to vc_pin_file_fd(anchored_path, expected_real)
        set pff2_pin to vc_pin_file_fd_checked(anchored_path, expected_real, "")
        if pff2_pin.ok is no then
            give back {ok: no, fd_path: "", identity: "", handle: nothing}
        end
        give back {ok: yes, fd_path: pff2_pin.fd_path, identity: pff2_pin.identity, handle: pff2_pin.handle}
    end

    // Single bounded line-by-line read from an already pinned descriptor.
    // Before each next_line call the pinned inode size and identity are
    // rechecked so a file that grew past the expected budget is rejected
    // before the line reader allocates it; CRLF fallback reads while the exact
    // handle remains open and verifies identity both before and after.
    to vc_read_pinned_once(fd_path, expected_size, expected_real, expected_identity)
        set rpo_handle to nothing
        try
            set rpo_handle to files.open_lines(fd_path)
        catch rpo_open_error
            give back {ok: no, text: "", message: "cannot open pinned descriptor"}
        end
        if rpo_handle is nothing then
            give back {ok: no, text: "", message: "cannot open pinned descriptor"}
        end
        set rpo_lines to []
        set rpo_total to 0
        set rpo_done to no
        set rpo_failed to no
        set rpo_message to ""
        set rpo_out to {ok: no, text: "", message: "file changed while being read"}
        while rpo_done is no and rpo_failed is no
            // Pre-allocation budget check: reject any growth beyond the
            // expected size or identity change before next_line materializes
            // the next line.
            set rpo_pre_stat to vc_pinned_stat_any(fd_path, expected_real)
            if vc_stat_is_regular(rpo_pre_stat) is no then
                set rpo_failed to yes
                set rpo_message to "path is no longer a regular file"
            else if not is_number(rpo_pre_stat.size) or rpo_pre_stat.size < 0 or rpo_pre_stat.size > MAX_FILE_BYTES or rpo_pre_stat.size > expected_size then
                set rpo_failed to yes
                set rpo_message to "file grew while being read"
            else if vc_fd_identity_info(fd_path) is not expected_identity then
                set rpo_failed to yes
                set rpo_message to "path changed while being read"
            else if rpo_total > expected_size + 1 or rpo_total > MAX_FILE_BYTES + 1 then
                set rpo_failed to yes
                set rpo_message to "file grew while being read"
            end
            if rpo_failed is no then
                set rpo_line to nothing
                try
                    set rpo_line to files.next_line(rpo_handle)
                catch rpo_next_error
                    set rpo_failed to yes
                    set rpo_message to "cannot read pinned descriptor"
                end
                if rpo_failed is no then
                    if rpo_line is nothing then
                        set rpo_done to yes
                    else
                        set rpo_line_text to to_text(rpo_line)
                        set rpo_line_bytes to vc_text_byte_length_safe(rpo_line_text)
                        if rpo_line_bytes < 0 then
                            set rpo_failed to yes
                            set rpo_message to "cannot decode pinned descriptor"
                        else
                            set rpo_total to rpo_total + rpo_line_bytes + 1
                        end
                        if rpo_failed is no and (rpo_line_bytes > MAX_FILE_BYTES or rpo_total > MAX_FILE_BYTES + 1 or rpo_total > expected_size + 1) then
                            set rpo_failed to yes
                            set rpo_message to "file grew while being read"
                        else if length(rpo_lines) >= MAX_LINES then
                            set rpo_failed to yes
                            set rpo_message to "file has too many lines"
                        else
                            set rpo_lines to push(rpo_lines, rpo_line_text)
                        end
                    end
                end
            end
        end
        if rpo_failed is no then
            set rpo_joined to text.join(rpo_lines, "\n")
            set rpo_bytes to vc_text_byte_length_safe(rpo_joined)
            if rpo_bytes < 0 then
                set rpo_failed to yes
                set rpo_message to "cannot decode pinned descriptor"
            else if rpo_bytes is expected_size then
                set rpo_out to {ok: yes, text: rpo_joined, message: ""}
            else if rpo_bytes + 1 is expected_size then
                set rpo_out to {ok: yes, text: rpo_joined + "\n", message: ""}
            else
                // CRLF is the only common reason the normalized join differs.
                // Reconstruct CRLF from the already-bounded lines instead of
                // materializing the file again with an unbounded files.read;
                // reject mixed endings whose exact bytes cannot be verified.
                set rpo_fallback_stat to vc_pinned_stat_any(fd_path, expected_real)
                if vc_stat_is_regular(rpo_fallback_stat) is no then
                    set rpo_failed to yes
                    set rpo_message to "path is no longer a regular file"
                else if vc_fd_identity_info(fd_path) is not expected_identity then
                    set rpo_failed to yes
                    set rpo_message to "path changed while being read"
                else if not is_number(rpo_fallback_stat.size) or rpo_fallback_stat.size is not expected_size or rpo_fallback_stat.size > MAX_FILE_BYTES then
                    set rpo_failed to yes
                    set rpo_message to "file changed while being read"
                else
                    set rpo_crlf_joined to text.join(rpo_lines, "\r\n")
                    set rpo_crlf_bytes to vc_text_byte_length_safe(rpo_crlf_joined)
                    if rpo_crlf_bytes < 0 then
                        set rpo_failed to yes
                        set rpo_message to "cannot decode pinned descriptor"
                    else if rpo_crlf_bytes is expected_size then
                        set rpo_out to {ok: yes, text: rpo_crlf_joined, message: ""}
                    else if rpo_crlf_bytes + 2 is expected_size then
                        set rpo_out to {ok: yes, text: rpo_crlf_joined + "\r\n", message: ""}
                    else
                        set rpo_failed to yes
                        set rpo_message to "file has mixed or changed line endings"
                    end
                end
            end
        end
        vc_close_handle_quiet(rpo_handle)
        if rpo_failed is yes then
            give back {ok: no, text: "", message: rpo_message}
        end
        if rpo_out.ok is no then
            give back rpo_out
        end
        set rpo_out_bytes to vc_text_byte_length_safe(rpo_out.text)
        if rpo_out_bytes < 0 then
            give back {ok: no, text: "", message: "cannot decode pinned descriptor"}
        end
        if rpo_out_bytes > MAX_FILE_BYTES then
            give back {ok: no, text: "", message: "file exceeds " + to_text(MAX_FILE_BYTES) + " bytes"}
        end
        give back rpo_out
    end

    // Bounded pinned read with a stability re-read: a same-inode writer that
    // keeps the file size constant could otherwise interleave bytes between
    // line reads and present a torn mixed document. Two independent bounded
    // reads must agree byte-for-byte while identity and size remain unchanged.
    to vc_read_pinned_bounded(fd_path, expected_size, expected_real)
        if vc_is_proc_fd_path(fd_path) is no then
            give back {ok: no, text: "", message: "invalid pinned descriptor"}
        end
        if is_finite_number(expected_size) is no or floor(expected_size) is not expected_size or expected_size < 0 or expected_size > MAX_FILE_BYTES then
            give back {ok: no, text: "", message: "file size is unavailable or too large"}
        end
        set rpb_identity to vc_fd_identity_info(fd_path)
        if rpb_identity is "" then
            give back {ok: no, text: "", message: "cannot verify pinned descriptor identity"}
        end
        set rpb_first to vc_read_pinned_once(fd_path, expected_size, expected_real, rpb_identity)
        if rpb_first.ok is no then
            give back rpb_first
        end
        set rpb_mid_stat to vc_pinned_stat_any(fd_path, expected_real)
        if vc_stat_is_regular(rpb_mid_stat) is no then
            give back {ok: no, text: "", message: "path is no longer a regular file"}
        end
        if vc_fd_identity_info(fd_path) is not rpb_identity then
            give back {ok: no, text: "", message: "path changed while being read"}
        end
        if not is_number(rpb_mid_stat.size) or rpb_mid_stat.size is not expected_size then
            give back {ok: no, text: "", message: "file changed while being read"}
        end
        set rpb_second to vc_read_pinned_once(fd_path, expected_size, expected_real, rpb_identity)
        if rpb_second.ok is no then
            give back {ok: no, text: "", message: "file changed while being read"}
        end
        set rpb_end_stat to vc_pinned_stat_any(fd_path, expected_real)
        if vc_stat_is_regular(rpb_end_stat) is no then
            give back {ok: no, text: "", message: "path is no longer a regular file"}
        end
        if vc_fd_identity_info(fd_path) is not rpb_identity then
            give back {ok: no, text: "", message: "path changed while being read"}
        end
        if not is_number(rpb_end_stat.size) or rpb_end_stat.size is not expected_size then
            give back {ok: no, text: "", message: "file changed while being read"}
        end
        if rpb_first.text is not rpb_second.text then
            give back {ok: no, text: "", message: "file changed between reads"}
        end
        give back rpb_first
    end

    // Read a pinned regular file with metadata, inode identity, and size
    // checked before and after the bounded read.
    to vc_read_pinned_file_status_checked(fd_path, expected_real, expected_size, expected_identity)
        set rpf_identity_before to vc_fd_identity_info(fd_path)
        if rpf_identity_before is "" then
            give back {ok: no, text: "", message: "cannot verify pinned descriptor identity"}
        end
        if is_text(expected_identity) and expected_identity is not "" and rpf_identity_before is not expected_identity then
            give back {ok: no, text: "", message: "path changed while being read"}
        end
        set rpf_before to vc_pinned_fd_stat(fd_path, expected_real)
        if vc_stat_is_regular(rpf_before) is no then
            give back {ok: no, text: "", message: "path is no longer a regular file"}
        end
        if not is_number(rpf_before.size) or rpf_before.size < 0 then
            give back {ok: no, text: "", message: "file size is unavailable"}
        end
        if rpf_before.size > MAX_FILE_BYTES then
            give back {ok: no, text: "", message: "file exceeds " + to_text(MAX_FILE_BYTES) + " bytes"}
        end
        if expected_size is not nothing then
            if is_finite_number(expected_size) is no or floor(expected_size) is not expected_size or expected_size < 0 then
                give back {ok: no, text: "", message: "file size is unavailable or too large"}
            end
            if expected_size > MAX_FILE_BYTES then
                give back {ok: no, text: "", message: "file size is unavailable or too large"}
            end
            if rpf_before.size is not expected_size then
                give back {ok: no, text: "", message: "file changed while being read"}
            end
        end
        set rpf_bounded to vc_read_pinned_bounded(fd_path, rpf_before.size, expected_real)
        if rpf_bounded.ok is no then
            give back rpf_bounded
        end
        if vc_fd_identity_info(fd_path) is not rpf_identity_before then
            give back {ok: no, text: "", message: "path changed while being read"}
        end
        set rpf_after to vc_pinned_fd_stat(fd_path, expected_real)
        if vc_stat_is_regular(rpf_after) is no then
            give back {ok: no, text: "", message: "path is no longer a regular file"}
        end
        if not is_number(rpf_after.size) or rpf_after.size is not rpf_before.size then
            give back {ok: no, text: "", message: "file changed while being read"}
        end
        if vc_text_byte_length_safe(rpf_bounded.text) > MAX_FILE_BYTES then
            give back {ok: no, text: "", message: "file exceeds " + to_text(MAX_FILE_BYTES) + " bytes"}
        end
        give back {ok: yes, text: rpf_bounded.text, message: ""}
    end

    to vc_read_pinned_file_status(fd_path, expected_real, expected_size)
        give back vc_read_pinned_file_status_checked(fd_path, expected_real, expected_size, "")
    end

    // Read a regular file relative to its pinned parent directory descriptor
    // and through a pinned file descriptor. The opened inode's size is checked
    // before calling files.read, and both identity and size are rechecked
    // afterward, so a path swap or post-lstat growth fails closed.
    to vc_anchored_read(value, expected_real, expected_size)
        set var_display to vc_cli_diagnostic(value)
        set var_parent to vc_real_parent_safe(value)
        set var_leaf to vc_leaf_name(value)
        if var_parent is "" or var_leaf is "" then
            give back {ok: no, text: "", message: "cannot resolve path safely: " + var_display}
        end
        set var_anchor to vc_pin_dir_fd(var_parent)
        if var_anchor.ok is no then
            give back {ok: no, text: "", message: "cannot pin parent directory: " + var_display}
        end
        set var_anchored to var_anchor.fd_path + "/" + var_leaf
        set var_text to ""
        set var_out to {ok: yes, text: "", message: ""}
        set var_stat to vc_path_lstat_safe(var_anchored)
        if vc_stat_is_regular(var_stat) is no then
            set var_out to {ok: no, text: "", message: "path is no longer a regular file: " + var_display}
        end
        set var_identity to ""
        if var_out.ok is yes then
            if not is_number(var_stat.size) or var_stat.size < 0 then
                set var_out to {ok: no, text: "", message: "file size is unavailable: " + var_display}
            else if var_stat.size > MAX_FILE_BYTES then
                set var_out to {ok: no, text: "", message: "file exceeds " + to_text(MAX_FILE_BYTES) + " bytes: " + var_display}
            else if var_stat.size is not expected_size then
                set var_out to {ok: no, text: "", message: "file changed while being read: " + var_display}
            else if vc_realpath_safe(var_anchored) is not expected_real then
                set var_out to {ok: no, text: "", message: "path changed while being read: " + var_display}
            end
        end
        if var_out.ok is yes then
            set var_identity to vc_path_identity(var_anchored, no)
            if var_identity is "" then
                set var_out to {ok: no, text: "", message: "cannot verify file identity: " + var_display}
            end
        end
        set var_pinned to nothing
        if var_out.ok is yes then
            set var_pinned to vc_pin_file_fd_checked(var_anchored, expected_real, var_identity)
            if var_pinned.ok is no then
                set var_out to {ok: no, text: "", message: "path changed while being read: " + var_display}
            end
        end
        if var_out.ok is yes then
            set var_pinned_read to vc_read_pinned_file_status_checked(var_pinned.fd_path, expected_real, expected_size, var_identity)
            if var_pinned_read.ok is no then
                set var_out to {ok: no, text: "", message: vc_cli_diagnostic(var_pinned_read.message) + ": " + var_display}
            else
                set var_text to var_pinned_read.text
            end
        end
        if var_out.ok is yes then
            if vc_fd_identity_info(var_pinned.fd_path) is not var_identity then
                set var_out to {ok: no, text: "", message: "path changed while being read: " + var_display}
            end
        end
        if var_out.ok is yes then
            try
                if path.same_file(var_pinned.fd_path, var_anchored) is no then
                    set var_out to {ok: no, text: "", message: "path changed while being read: " + var_display}
                end
            catch var_same_error
                set var_out to {ok: no, text: "", message: "path changed while being read: " + var_display}
            end
        end
        if var_out.ok is yes then
            set var_out to {ok: yes, text: var_text, message: ""}
        end
        if var_pinned is not nothing then
            vc_close_handle_quiet(var_pinned.handle)
        end
        vc_close_handle_quiet(var_anchor.handle)
        give back var_out
    end

    to vc_read_text_status(value)
        if not is_text(value) or value is "" then
            give back {ok: no, text: "", message: "path is not valid text"}
        end
        set vrt_display to vc_cli_diagnostic(value)
        if vc_path_has_unsafe_ancestor(value) is yes then
            give back {ok: no, text: "", message: "refusing to read through a symlinked ancestor: " + vrt_display}
        end
        set vrt_stat to vc_path_lstat_safe(value)
        if vrt_stat is nothing then
            give back {ok: no, text: "", message: "file does not exist or cannot be inspected: " + vrt_display}
        end
        if vrt_stat.is_symlink is yes or vrt_stat.kind is "symlink" then
            give back {ok: no, text: "", message: "refusing to read symbolic link: " + vrt_display}
        end
        if vc_stat_is_regular(vrt_stat) is no then
            give back {ok: no, text: "", message: "path is not a regular file: " + vrt_display}
        end
        if not is_number(vrt_stat.size) or vrt_stat.size < 0 then
            give back {ok: no, text: "", message: "file size is unavailable: " + vrt_display}
        end
        if vrt_stat.size > MAX_FILE_BYTES then
            give back {ok: no, text: "", message: "file exceeds " + to_text(MAX_FILE_BYTES) + " bytes: " + vrt_display}
        end
        set vrt_real to vc_realpath_safe(value)
        if vrt_real is "" then
            give back {ok: no, text: "", message: "cannot resolve path safely: " + vrt_display}
        end
        set vrt_identity to vc_path_identity(value, no)
        if vrt_identity is "" then
            give back {ok: no, text: "", message: "cannot verify file identity: " + vrt_display}
        end
        set vrt_anchored to vc_anchored_read(value, vrt_real, vrt_stat.size)
        if vrt_anchored.ok is no then
            give back vrt_anchored
        end
        set vrt_text to vrt_anchored.text
        if vc_text_byte_length_safe(vrt_text) > MAX_FILE_BYTES then
            give back {ok: no, text: "", message: "file exceeds " + to_text(MAX_FILE_BYTES) + " bytes: " + vrt_display}
        end
        if vc_path_has_unsafe_ancestor(value) is yes then
            give back {ok: no, text: "", message: "path became unsafe while being read: " + vrt_display}
        end
        set vrt_stat_after to vc_path_lstat_safe(value)
        if vc_stat_is_regular(vrt_stat_after) is no then
            give back {ok: no, text: "", message: "path is no longer a regular file: " + vrt_display}
        end
        if is_number(vrt_stat_after.size) and is_number(vrt_stat.size) and vrt_stat_after.size is not vrt_stat.size then
            give back {ok: no, text: "", message: "file changed while being read: " + vrt_display}
        end
        if is_number(vrt_stat_after.size) and vrt_stat_after.size > MAX_FILE_BYTES then
            give back {ok: no, text: "", message: "file exceeds " + to_text(MAX_FILE_BYTES) + " bytes: " + vrt_display}
        end
        if vc_realpath_safe(value) is not vrt_real then
            give back {ok: no, text: "", message: "path changed while being read: " + vrt_display}
        end
        if vc_path_identity(value, no) is not vrt_identity then
            give back {ok: no, text: "", message: "path changed while being read: " + vrt_display}
        end
        give back {ok: yes, text: vrt_text, message: ""}
    end

    // Distinguish a confirmed small readable file with a blank/corrupt parse
    // from an existing regular file whose read failed or exceeded the size cap.
    // `blank` keeps the legacy predicate used by copy/recovery helpers (missing
    // or non-regular paths count as unusable/blank) while `confirmed` is only
    // yes for a successful bounded read that parsed as blank.
    to vc_blank_diagram_status(value)
        set bds_stat to vc_path_lstat_safe(value)
        set bds_read to vc_read_text_status(value)
        if bds_read.ok is no then
            if vc_stat_is_regular(bds_stat) is yes then
                give back {blank: no, confirmed: no, readable: no, reason: bds_read.message}
            end
            give back {blank: yes, confirmed: no, readable: no, reason: bds_read.message}
        end
        set bds_report to parse_report(bds_read.text)
        set bds_blank to vc_report_is_blank(bds_report)
        give back {blank: bds_blank, confirmed: yes, readable: yes, reason: ""}
    end

    to vc_text_is_blank_diagram(value)
        give back vc_blank_diagram_status(value).blank
    end

    // Read a regular file strictly through a pinned parent descriptor. The
    // resolved canonical path must stay inside the pinned directory, and the
    // opened descriptor must still name the same inode afterward.
    to vc_read_anchored_regular(anchored)
        if not is_text(anchored) or anchored is "" then
            give back {ok: no, text: "", message: "invalid anchored path"}
        end
        if vc_path_is_forbidden_input(anchored) is yes then
            give back {ok: no, text: "", message: "invalid anchored path"}
        end
        set rar_stat to vc_path_lstat_safe(anchored)
        if vc_stat_is_regular(rar_stat) is no then
            give back {ok: no, text: "", message: "path is not a regular file"}
        end
        if not is_number(rar_stat.size) or rar_stat.size < 0 then
            give back {ok: no, text: "", message: "file size is unavailable"}
        end
        if rar_stat.size > MAX_FILE_BYTES then
            give back {ok: no, text: "", message: "file is too large"}
        end
        set rar_real to vc_realpath_safe(anchored)
        if rar_real is "" then
            give back {ok: no, text: "", message: "cannot resolve pinned path"}
        end
        set rar_parent to vc_real_parent_safe(anchored)
        if rar_parent is "" or vc_real_parent_safe(rar_real) is not rar_parent then
            give back {ok: no, text: "", message: "pinned path left its directory"}
        end
        set rar_identity to vc_path_identity(anchored, no)
        if rar_identity is "" then
            give back {ok: no, text: "", message: "cannot verify pinned file identity"}
        end
        set rar_pinned to vc_pin_file_fd_checked(anchored, rar_real, rar_identity)
        if rar_pinned.ok is no then
            give back {ok: no, text: "", message: "cannot pin file descriptor"}
        end
        set rar_text to ""
        set rar_out to {ok: yes, text: "", message: ""}
        set rar_pinned_read to vc_read_pinned_file_status_checked(rar_pinned.fd_path, rar_real, rar_stat.size, rar_identity)
        if rar_pinned_read.ok is no then
            set rar_out to {ok: no, text: "", message: rar_pinned_read.message}
        else
            set rar_text to rar_pinned_read.text
        end
        if rar_out.ok is yes then
            set rar_after to vc_pinned_fd_stat(rar_pinned.fd_path, rar_real)
            if vc_fd_identity_info(rar_pinned.fd_path) is not rar_identity then
                set rar_out to {ok: no, text: "", message: "path changed while reading"}
            else if vc_stat_is_regular(rar_after) is no then
                set rar_out to {ok: no, text: "", message: "path is no longer regular"}
            else if is_number(rar_after.size) and rar_after.size is not rar_stat.size then
                set rar_out to {ok: no, text: "", message: "path changed while reading"}
            else
                try
                    if path.same_file(rar_pinned.fd_path, anchored) is no then
                        set rar_out to {ok: no, text: "", message: "path changed while reading"}
                    end
                catch rar_same_error
                    set rar_out to {ok: no, text: "", message: "path changed while reading"}
                end
            end
        end
        vc_close_handle_quiet(rar_pinned.handle)
        if rar_out.ok is yes then
            set rar_out to {ok: yes, text: rar_text, message: ""}
        end
        give back rar_out
    end

    // Verify an anchored/pinned regular file against already bounded text
    // using the pinned-descriptor bounded reader instead of files.read.
    to vc_verify_anchored_text(anchored, expected_text)
        if not is_text(anchored) or anchored is "" or not is_text(expected_text) then
            give back no
        end
        if vc_path_is_forbidden_input(anchored) is yes then
            give back no
        end
        set vat_expected_size to vc_text_byte_length_safe(expected_text)
        if vat_expected_size < 0 or vat_expected_size > MAX_FILE_BYTES then
            give back no
        end
        set vat_stat to vc_path_lstat_safe(anchored)
        if vc_stat_is_regular(vat_stat) is no then
            give back no
        end
        if not is_number(vat_stat.size) or vat_stat.size is not vat_expected_size then
            give back no
        end
        set vat_read to vc_read_anchored_regular(anchored)
        if vat_read.ok is no then
            give back no
        end
        if vat_read.text is not expected_text then
            give back no
        end
        give back yes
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
        if not is_text(value) or vc_is_blank_text(value) or not is_text(suffix) or vc_is_blank_text(suffix) then
            give back nothing
        end
        // Keep temporary siblings inside the destination directory: reject
        // separators, traversal, and control characters in the caller suffix.
        if regex.is_match(suffix, "^[A-Za-z0-9._-]+$") is no or regex.is_match(suffix, "\\.\\.") is yes then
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

    // Choose a fresh sibling name without pre-creating it. Callers rename
    // directly onto the still-absent name instead of racing a verified
    // reservation placeholder that a third party could swap.
    to vc_unique_anchored_sibling(anchored_base, suffix)
        if not is_text(anchored_base) or anchored_base is "" then
            give back ""
        end
        if not is_text(suffix) or suffix is "" or regex.is_match(suffix, "^[A-Za-z0-9._-]+$") is no or regex.is_match(suffix, "\\.\\.") is yes then
            give back ""
        end
        set uas_try to 0
        while uas_try < 8
            set uas_secret to vc_secure_token()
            if vc_secure_token_valid(uas_secret) is no then
                give back ""
            end
            set uas_leaf to vc_leaf_name(anchored_base) + suffix + "." + to_text(current_pid()) + "." + uas_secret
            set uas_out to vc_parent_of(anchored_base) + "/" + uas_leaf
            if vc_path_lstat_safe(uas_out) is nothing then
                give back uas_out
            end
            set uas_try to uas_try + 1
        end
        give back ""
    end


    // Create a fresh O_EXCL sibling with an authenticated token and verify
    // the created inode through a pinned descriptor. Callers must never
    // rename over this path later; use vc_unique_anchored_sibling for
    // no-precreate rename targets.
    to vc_reserve_exclusive_path(anchored_base, suffix)
        if not is_text(anchored_base) or anchored_base is "" then
            give back {ok: no, path: "", token: ""}
        end
        set rcp_candidate to unique_temp_path(anchored_base, suffix)
        if rcp_candidate is nothing then
            give back {ok: no, path: "", token: ""}
        end
        set rcp_anchored to vc_parent_of(anchored_base) + "/" + vc_leaf_name(rcp_candidate)
        set rcp_secret to vc_secure_token()
        if vc_secure_token_valid(rcp_secret) is no then
            give back {ok: no, path: "", token: ""}
        end
        set rcp_token to "vc-reserved:" + to_text(current_pid()) + ":" + rcp_secret
        set rcp_created to no
        if vc_path_lstat_safe(rcp_anchored) is nothing then
            try
                if files.create_exclusive(rcp_anchored, rcp_token) is yes then
                    set rcp_created to yes
                end
            catch rcp_create_error
                set rcp_created to no
            end
        end
        if rcp_created is no then
            give back {ok: no, path: "", token: ""}
        end
        set rcp_verified to no
        if vc_verify_anchored_text(rcp_anchored, rcp_token) is yes then
            set rcp_verified to yes
        end
        if rcp_verified is no then
            vc_remove_owned_anchored_text(rcp_anchored, rcp_token)
            give back {ok: no, path: "", token: ""}
        end
        give back {ok: yes, path: rcp_anchored, token: rcp_token}
    end

    // Restore a detached entry without any overwrite-capable rename. The
    // destination is created O_EXCL with the pinned source bytes, read back
    // and verified, and only then is the exact pinned source inode removed.
    // A destination that appeared concurrently remains untouched.
    to vc_restore_no_replace(source_anchored, destination_anchored)
        if not is_text(source_anchored) or source_anchored is "" or not is_text(destination_anchored) or destination_anchored is "" then
            give back no
        end
        if vc_path_lstat_safe(destination_anchored) is not nothing then
            give back no
        end
        set rnr_src_stat to vc_path_lstat_safe(source_anchored)
        if vc_stat_is_regular(rnr_src_stat) is no then
            give back no
        end
        set rnr_src_real to vc_realpath_safe(source_anchored)
        if rnr_src_real is "" then
            give back no
        end
        set rnr_src_pin to vc_pin_file_fd(source_anchored, rnr_src_real)
        if rnr_src_pin.ok is no then
            give back no
        end
        set rnr_body to ""
        set rnr_read_ok to no
        if is_finite_number(rnr_src_stat.size) and rnr_src_stat.size >= 0 and rnr_src_stat.size <= MAX_FILE_BYTES then
            set rnr_bounded to vc_read_pinned_file_status_checked(rnr_src_pin.fd_path, rnr_src_real, rnr_src_stat.size, rnr_src_pin.identity)
            if rnr_bounded.ok is yes then
                set rnr_body to rnr_bounded.text
                set rnr_read_ok to yes
            end
        end
        if rnr_read_ok is no then
            vc_close_handle_quiet(rnr_src_pin.handle)
            give back no
        end
        set rnr_created to no
        try
            if files.create_exclusive(destination_anchored, rnr_body) is yes then
                set rnr_created to yes
            end
        catch rnr_create_error
            set rnr_created to no
        end
        if rnr_created is no then
            vc_close_handle_quiet(rnr_src_pin.handle)
            give back no
        end
        set rnr_verified to no
        if vc_verify_anchored_text(destination_anchored, rnr_body) is yes then
            set rnr_verified to yes
        end
        if rnr_verified is no then
            vc_close_handle_quiet(rnr_src_pin.handle)
            give back no
        end
        // Detach the exact pinned source to a still-absent random sibling,
        // verify its inode, then delete only that verified entry.
        set rnr_hold to vc_unique_anchored_sibling(source_anchored, ".restore-src")
        if rnr_hold is "" then
            vc_close_handle_quiet(rnr_src_pin.handle)
            give back no
        end
        set rnr_detached to no
        try
            files.rename(source_anchored, rnr_hold)
            set rnr_detached to yes
        catch rnr_rename_error
            set rnr_detached to no
        end
        if rnr_detached is no then
            vc_close_handle_quiet(rnr_src_pin.handle)
            give back no
        end
        set rnr_removed to no
        if vc_stat_is_regular(vc_path_lstat_safe(rnr_hold)) is yes then
            try
                if path.same_file(rnr_src_pin.fd_path, rnr_hold) is yes then
                    files.delete(rnr_hold)
                    if vc_path_lstat_safe(rnr_hold) is nothing then
                        set rnr_removed to yes
                    end
                end
            catch rnr_delete_error
                set rnr_removed to no
            end
        end
        vc_close_handle_quiet(rnr_src_pin.handle)
        if rnr_removed is no then
            give back no
        end
        give back yes
    end

    // Move a regular file to an unpredictable still-absent sibling and
    // delete only after its pinned inode identity is verified again. No
    // placeholder exists at the rename destination, so rename cannot clobber
    // a pre-created token path; the random 128-bit leaf keeps the remaining
    // absent-name race infeasible without a core renameat2 primitive.
    to vc_remove_anchored_inner_mode(anchored, expected_fd_path, allow_restore)
        if not is_text(anchored) or anchored is "" then
            give back no
        end
        if vc_path_is_forbidden_input(anchored) is yes then
            give back no
        end
        set rmar_stat to vc_path_lstat_safe(anchored)
        if vc_stat_is_regular(rmar_stat) is no then
            give back no
        end
        set rmar_real to vc_realpath_safe(anchored)
        if rmar_real is "" then
            give back no
        end
        set rmar_parent_real to vc_real_parent_safe(anchored)
        if rmar_parent_real is "" or vc_real_parent_safe(rmar_real) is not rmar_parent_real then
            give back no
        end
        set rmar_pinned_path to ""
        set rmar_own_handle to nothing
        if is_text(expected_fd_path) and expected_fd_path is not "" then
            try
                if path.same_file(expected_fd_path, anchored) is no then
                    give back no
                end
            catch rmar_expected_error
                give back no
            end
            set rmar_pinned_path to expected_fd_path
        else
            set rmar_pinned to vc_pin_file_fd(anchored, rmar_real)
            if rmar_pinned.ok is no then
                give back no
            end
            set rmar_pinned_path to rmar_pinned.fd_path
            set rmar_own_handle to rmar_pinned.handle
        end
        set rmar_anchored_hold to vc_unique_anchored_sibling(anchored, ".del")
        if rmar_anchored_hold is "" then
            vc_close_handle_quiet(rmar_own_handle)
            give back no
        end
        try
            files.rename(anchored, rmar_anchored_hold)
        catch rmar_rename_error
            vc_close_handle_quiet(rmar_own_handle)
            give back no
        end
        set rmar_hold_stat to vc_path_lstat_safe(rmar_anchored_hold)
        set rmar_same to no
        if vc_stat_is_regular(rmar_hold_stat) is yes then
            try
                if path.same_file(rmar_pinned_path, rmar_anchored_hold) is yes then
                    set rmar_same to yes
                end
            catch rmar_check_error
                set rmar_same to no
            end
        end
        if rmar_same is no then
            if allow_restore is yes and vc_path_lstat_safe(anchored) is nothing then
                set rmar_restored to vc_restore_no_replace(rmar_anchored_hold, anchored)
            end
            vc_close_handle_quiet(rmar_own_handle)
            give back no
        end
        set rmar_deleted to no
        if vc_stat_is_regular(vc_path_lstat_safe(rmar_anchored_hold)) is yes then
            try
                if path.same_file(rmar_pinned_path, rmar_anchored_hold) is yes then
                    files.delete(rmar_anchored_hold)
                    if vc_path_lstat_safe(rmar_anchored_hold) is nothing then
                        set rmar_deleted to yes
                    end
                end
            catch rmar_final_error
                set rmar_deleted to no
            end
        end
        vc_close_handle_quiet(rmar_own_handle)
        give back rmar_deleted
    end

    to vc_remove_anchored_inner(anchored, expected_fd_path)
        give back vc_remove_anchored_inner_mode(anchored, expected_fd_path, yes)
    end

    // Remove a regular file through the pinned detach path instead of a
    // check-then-unlink on a mutable path spelling, so a leaf swapped between
    // identity validation and deletion cannot be removed by mistake.
    to vc_remove_anchored_simple(anchored)
        give back vc_remove_anchored_inner_mode(anchored, "", yes)
    end

    to vc_remove_anchored_regular(anchored)
        give back vc_remove_anchored_inner_mode(anchored, "", yes)
    end

    to vc_remove_quiet(value)
        if not is_text(value) then
            give back nothing
        end
        if trim(value) is "" then
            give back nothing
        end
        // Public removal never trusts caller-supplied /proc/self/fd paths and
        // never traverses symlinked ancestors.
        if vc_path_is_virtual_prefix(to_text(path.normalize(value))) is yes then
            give back nothing
        end
        if vc_path_has_unsafe_ancestor(value) is yes then
            give back nothing
        end
        set vrq_parent to vc_real_parent_safe(value)
        set vrq_leaf to vc_leaf_name(value)
        if vrq_parent is "" or vrq_leaf is "" then
            give back nothing
        end
        set vrq_anchor to vc_pin_dir_fd(vrq_parent)
        if vrq_anchor.ok is no then
            give back nothing
        end
        set vrq_anchored to vrq_anchor.fd_path + "/" + vrq_leaf
        if vc_stat_is_regular(vc_path_lstat_safe(vrq_anchored)) is yes then
            vc_remove_anchored_regular(vrq_anchored)
        end
        vc_close_handle_quiet(vrq_anchor.handle)
        give back nothing
    end

    // Failure formatting only. Cleanup is the responsibility of the caller
    // that exclusively created and pinned a temporary inode; never unlink a
    // path here because a lost create_exclusive race means that name belongs
    // to another writer.
    to vc_write_atomic_fail(value, anchor, temp_anchored, temp_path, reason)
        if anchor is not nothing then
            vc_close_handle_quiet(anchor.handle)
        end
        give back {ok: no, error: "cannot write " + vc_cli_diagnostic(value) + ": " + vc_cli_diagnostic(reason)}
    end

    to vc_write_atomic_cleanup_owned(temp_anchored, temp_fd_path)
        if not is_text(temp_anchored) or temp_anchored is "" or not is_text(temp_fd_path) or temp_fd_path is "" then
            give back no
        end
        try
            if path.same_file(temp_fd_path, temp_anchored) is yes then
                give back vc_remove_anchored_inner_mode(temp_anchored, temp_fd_path, no)
            end
        catch vc_waco_error
        end
        give back no
    end

    // Remove an exclusively-created anchored path only when its bytes still
    // match the exact content we wrote and the pinned inode can be verified.
    // Cleanup failures leave a foreign replacement untouched.
    to vc_remove_owned_anchored_text(anchored, expected_text)
        if not is_text(anchored) or anchored is "" or not is_text(expected_text) then
            give back no
        end
        set rmo_stat to vc_path_lstat_safe(anchored)
        if vc_stat_is_regular(rmo_stat) is no then
            give back no
        end
        if vc_verify_anchored_text(anchored, expected_text) is no then
            give back no
        end
        set rmo_real to vc_realpath_safe(anchored)
        if rmo_real is "" then
            give back no
        end
        set rmo_pin to vc_pin_file_fd(anchored, rmo_real)
        if rmo_pin.ok is no then
            give back no
        end
        set rmo_removed to no
        if vc_verify_anchored_text(anchored, expected_text) is yes then
            if vc_remove_anchored_inner_mode(anchored, rmo_pin.fd_path, yes) is yes then
                set rmo_removed to yes
            end
        end
        vc_close_handle_quiet(rmo_pin.handle)
        give back rmo_removed
    end

    to write_text_atomic(value, body)
        if vc_is_blank_text(value) then
            give back {ok: no, error: "no diagram path given"}
        end
        set wta_body to to_text(body)
        if vc_text_exceeds_byte_limit(wta_body, MAX_FILE_BYTES) is yes then
            give back {ok: no, error: "cannot write " + vc_cli_diagnostic(value) + ": content is too large"}
        end
        set wta_dest_stat to vc_path_lstat_safe(value)
        if wta_dest_stat is not nothing then
            if wta_dest_stat.is_symlink is yes or wta_dest_stat.kind is "symlink" then
                give back {ok: no, error: "cannot write " + vc_cli_diagnostic(value) + ": path is a symbolic link"}
            end
            if is_text(wta_dest_stat.kind) and wta_dest_stat.kind is "directory" then
                give back {ok: no, error: "cannot write " + vc_cli_diagnostic(value) + ": path is a directory"}
            end
            if vc_stat_is_regular(wta_dest_stat) is no then
                give back {ok: no, error: "cannot write " + vc_cli_diagnostic(value) + ": path is not a regular file"}
            end
        end
        set wta_parent to vc_parent_of(value)
        set wta_parent_stat to vc_path_lstat_safe(wta_parent)
        if wta_parent_stat is not nothing then
            if wta_parent_stat.is_symlink is yes or wta_parent_stat.kind is "symlink" then
                give back {ok: no, error: "cannot write " + vc_cli_diagnostic(value) + ": parent is a symbolic link"}
            end
            if is_text(wta_parent_stat.kind) and wta_parent_stat.kind is not "directory" then
                give back {ok: no, error: "cannot write " + vc_cli_diagnostic(value) + ": parent is not a directory"}
            end
        end
        if vc_path_has_unsafe_ancestor(value) is yes then
            give back {ok: no, error: "cannot write " + vc_cli_diagnostic(value) + ": path has a symlinked ancestor"}
        end
        set wta_parent_real to vc_real_parent_safe(value)
        if wta_parent_real is "" then
            give back {ok: no, error: "cannot write " + vc_cli_diagnostic(value) + ": parent directory is unavailable"}
        end
        set wta_anchor to vc_pin_dir_fd(wta_parent_real)
        if wta_anchor.ok is no then
            give back {ok: no, error: "cannot write " + vc_cli_diagnostic(value) + ": cannot pin parent directory"}
        end
        set wta_leaf to vc_leaf_name(value)
        if wta_leaf is "" then
            vc_close_handle_quiet(wta_anchor.handle)
            give back {ok: no, error: "cannot write " + vc_cli_diagnostic(value) + ": invalid file name"}
        end
        set wta_dest_anchored to wta_anchor.fd_path + "/" + wta_leaf
        set wta_base_temp to unique_temp_path(value, ".tmp")
        if wta_base_temp is nothing then
            give back {ok: no, error: "cannot write " + vc_cli_diagnostic(value) + ": no unique temporary path available"}
        end
        set wta_created to no
        set wta_temporary to wta_base_temp
        set wta_temp_anchored to ""
        set wta_attempt to 0
        set wta_create_message to ""
        while wta_attempt < 8 and wta_created is no
            if wta_attempt > 0 then
                set wta_temporary to wta_base_temp + "-r" + to_text(wta_attempt)
            end
            set wta_temp_anchored to wta_anchor.fd_path + "/" + vc_leaf_name(wta_temporary)
            if vc_path_lstat_safe(wta_temp_anchored) is nothing then
                try
                    if files.create_exclusive(wta_temp_anchored, wta_body) is yes then
                        set wta_created to yes
                    end
                catch error of Error problem
                    set wta_create_message to vc_cli_diagnostic(problem.message)
                end
            end
            set wta_attempt to wta_attempt + 1
        end
        if wta_created is no then
            set wta_reason to "temporary path is not available"
            if wta_create_message is not "" then
                set wta_reason to wta_create_message
            end
            // Never clean up a candidate path we did not exclusively create:
            // another process may have won the name race.
            give back vc_write_atomic_fail(value, wta_anchor, "", "", wta_reason)
        end
        set wta_temp_pin_handle to nothing
        set wta_temp_fd_path to ""
        set wta_temp_real to vc_realpath_safe(wta_temp_anchored)
        if wta_temp_real is not "" then
            set wta_temp_pin to vc_pin_file_fd(wta_temp_anchored, wta_temp_real)
            if wta_temp_pin.ok is yes then
                set wta_temp_fd_path to wta_temp_pin.fd_path
                set wta_temp_pin_handle to wta_temp_pin.handle
            end
        end
        if wta_temp_fd_path is "" then
            vc_remove_owned_anchored_text(wta_temp_anchored, wta_body)
            give back vc_write_atomic_fail(value, wta_anchor, "", "", "cannot pin temporary file")
        end
        if vc_real_parent_safe(wta_temp_anchored) is not wta_parent_real or vc_realpath_safe(wta_anchor.fd_path) is not wta_parent_real then
            vc_write_atomic_cleanup_owned(wta_temp_anchored, wta_temp_fd_path)
            vc_close_handle_quiet(wta_temp_pin_handle)
            give back vc_write_atomic_fail(value, wta_anchor, "", "", "parent directory changed during write")
        end
        set wta_temp_stat to vc_path_lstat_safe(wta_temp_anchored)
        if vc_stat_is_regular(wta_temp_stat) is no then
            vc_write_atomic_cleanup_owned(wta_temp_anchored, wta_temp_fd_path)
            vc_close_handle_quiet(wta_temp_pin_handle)
            give back vc_write_atomic_fail(value, wta_anchor, "", "", "temporary path is not a regular file")
        end
        if is_number(wta_temp_stat.size) and wta_temp_stat.size > MAX_FILE_BYTES then
            vc_write_atomic_cleanup_owned(wta_temp_anchored, wta_temp_fd_path)
            vc_close_handle_quiet(wta_temp_pin_handle)
            give back vc_write_atomic_fail(value, wta_anchor, "", "", "temporary content is too large")
        end
        set wta_staged_read to vc_read_pinned_file_status_checked(wta_temp_fd_path, wta_temp_real, wta_temp_stat.size, wta_temp_pin.identity)
        if wta_staged_read.ok is no then
            vc_write_atomic_cleanup_owned(wta_temp_anchored, wta_temp_fd_path)
            vc_close_handle_quiet(wta_temp_pin_handle)
            give back vc_write_atomic_fail(value, wta_anchor, "", "", "cannot verify temporary file: " + vc_cli_diagnostic(wta_staged_read.message))
        end
        if wta_staged_read.text is not wta_body then
            vc_write_atomic_cleanup_owned(wta_temp_anchored, wta_temp_fd_path)
            vc_close_handle_quiet(wta_temp_pin_handle)
            give back vc_write_atomic_fail(value, wta_anchor, "", "", "staged content verification failed")
        end
        set wta_dest_recheck to vc_path_lstat_safe(wta_dest_anchored)
        if wta_dest_recheck is not nothing then
            if vc_stat_is_regular(wta_dest_recheck) is no then
                vc_write_atomic_cleanup_owned(wta_temp_anchored, wta_temp_fd_path)
                vc_close_handle_quiet(wta_temp_pin_handle)
                give back vc_write_atomic_fail(value, wta_anchor, "", "", "destination became non-regular")
            end
        end
        if vc_path_has_unsafe_ancestor(value) is yes then
            vc_write_atomic_cleanup_owned(wta_temp_anchored, wta_temp_fd_path)
            vc_close_handle_quiet(wta_temp_pin_handle)
            give back vc_write_atomic_fail(value, wta_anchor, "", "", "path became unsafe before rename")
        end
        set wta_parent_recheck to vc_real_parent_safe(value)
        if wta_parent_recheck is not wta_parent_real or vc_realpath_safe(wta_anchor.fd_path) is not wta_parent_real then
            vc_write_atomic_cleanup_owned(wta_temp_anchored, wta_temp_fd_path)
            vc_close_handle_quiet(wta_temp_pin_handle)
            give back vc_write_atomic_fail(value, wta_anchor, "", "", "parent directory changed before rename")
        end
        set wta_temp_parent to vc_real_parent_safe(wta_temp_anchored)
        if wta_temp_parent is not wta_parent_real then
            vc_write_atomic_cleanup_owned(wta_temp_anchored, wta_temp_fd_path)
            vc_close_handle_quiet(wta_temp_pin_handle)
            give back vc_write_atomic_fail(value, wta_anchor, "", "", "temporary path left its parent directory")
        end
        try
            files.rename(wta_temp_anchored, wta_dest_anchored)
        catch error of Error problem
            vc_write_atomic_cleanup_owned(wta_temp_anchored, wta_temp_fd_path)
            vc_close_handle_quiet(wta_temp_pin_handle)
            give back vc_write_atomic_fail(value, wta_anchor, "", "", vc_cli_diagnostic(problem.message))
        end
        vc_close_handle_quiet(wta_temp_pin_handle)
        if vc_path_has_unsafe_ancestor(value) is yes then
            vc_close_handle_quiet(wta_anchor.handle)
            give back {ok: no, error: "cannot write " + vc_cli_diagnostic(value) + ": parent became unsafe after rename"}
        end
        if vc_real_parent_safe(value) is not wta_parent_real or vc_realpath_safe(wta_anchor.fd_path) is not wta_parent_real then
            vc_close_handle_quiet(wta_anchor.handle)
            give back {ok: no, error: "cannot write " + vc_cli_diagnostic(value) + ": parent directory changed during rename"}
        end
        set wta_final_stat to vc_path_lstat_safe(wta_dest_anchored)
        if vc_stat_is_regular(wta_final_stat) is no then
            vc_close_handle_quiet(wta_anchor.handle)
            give back {ok: no, error: "cannot write " + vc_cli_diagnostic(value) + ": destination is not a regular file after rename"}
        end
        if vc_verify_anchored_text(wta_dest_anchored, wta_body) is no then
            vc_close_handle_quiet(wta_anchor.handle)
            give back {ok: no, error: "cannot write " + vc_cli_diagnostic(value) + ": written file verification failed"}
        end
        if vc_real_parent_safe(wta_dest_anchored) is not wta_parent_real then
            vc_close_handle_quiet(wta_anchor.handle)
            give back {ok: no, error: "cannot write " + vc_cli_diagnostic(value) + ": parent directory changed after verification"}
        end
        vc_close_handle_quiet(wta_anchor.handle)
        give back {ok: yes, error: ""}
    end

    // Create a brand-new file exclusively (O_EXCL) after path-safety checks.
    // Used for snapshots so concurrent creators never overwrite each other.
    // The parent directory is pinned as a descriptor and every create, read,
    // stat, and cleanup operation stays anchored to that descriptor.
    to vc_write_text_exclusive(value, body)
        if vc_is_blank_text(value) then
            give back {ok: no, error: "no path given", conflict: no}
        end
        set wte_body to to_text(body)
        if vc_text_exceeds_byte_limit(wte_body, MAX_FILE_BYTES) is yes then
            give back {ok: no, error: "cannot write " + vc_cli_diagnostic(value) + ": content is too large", conflict: no}
        end
        if vc_path_lstat_safe(value) is not nothing or files.exists(value) is yes then
            give back {ok: no, error: "cannot write " + vc_cli_diagnostic(value) + ": path already exists", conflict: yes}
        end
        set wte_parent to vc_parent_of(value)
        set wte_parent_stat to vc_path_lstat_safe(wte_parent)
        if wte_parent_stat is not nothing then
            if wte_parent_stat.is_symlink is yes or wte_parent_stat.kind is "symlink" then
                give back {ok: no, error: "cannot write " + vc_cli_diagnostic(value) + ": parent is a symbolic link", conflict: no}
            end
            if is_text(wte_parent_stat.kind) and wte_parent_stat.kind is not "directory" then
                give back {ok: no, error: "cannot write " + vc_cli_diagnostic(value) + ": parent is not a directory", conflict: no}
            end
        end
        if vc_path_has_unsafe_ancestor(value) is yes then
            give back {ok: no, error: "cannot write " + vc_cli_diagnostic(value) + ": path has a symlinked ancestor", conflict: no}
        end
        set wte_parent_real to vc_real_parent_safe(value)
        if wte_parent_real is "" then
            give back {ok: no, error: "cannot write " + vc_cli_diagnostic(value) + ": parent directory is unavailable", conflict: no}
        end
        set wte_anchor to vc_pin_dir_fd(wte_parent_real)
        if wte_anchor.ok is no then
            give back {ok: no, error: "cannot write " + vc_cli_diagnostic(value) + ": cannot pin parent directory", conflict: no}
        end
        set wte_leaf to vc_leaf_name(value)
        if wte_leaf is "" then
            vc_close_handle_quiet(wte_anchor.handle)
            give back {ok: no, error: "cannot write " + vc_cli_diagnostic(value) + ": invalid file name", conflict: no}
        end
        set wte_anchored to wte_anchor.fd_path + "/" + wte_leaf
        if vc_realpath_safe(wte_anchor.fd_path) is not wte_parent_real then
            vc_close_handle_quiet(wte_anchor.handle)
            give back {ok: no, error: "cannot write " + vc_cli_diagnostic(value) + ": parent directory changed before create", conflict: no}
        end
        if vc_path_lstat_safe(wte_anchored) is not nothing then
            vc_close_handle_quiet(wte_anchor.handle)
            give back {ok: no, error: "cannot write " + vc_cli_diagnostic(value) + ": path already exists", conflict: yes}
        end
        set wte_created to no
        set wte_message to ""
        try
            if files.create_exclusive(wte_anchored, wte_body) is yes then
                set wte_created to yes
            end
        catch error of Error problem
            set wte_message to vc_cli_diagnostic(problem.message)
        end
        if wte_created is no then
            vc_close_handle_quiet(wte_anchor.handle)
            set wte_reason to "cannot create file exclusively"
            if wte_message is not "" then
                set wte_reason to wte_message
            end
            give back {ok: no, error: "cannot write " + vc_cli_diagnostic(value) + ": " + vc_cli_diagnostic(wte_reason), conflict: yes}
        end
        if vc_path_has_unsafe_ancestor(value) is yes or vc_real_parent_safe(value) is not wte_parent_real or vc_realpath_safe(wte_anchor.fd_path) is not wte_parent_real then
            vc_remove_owned_anchored_text(wte_anchored, wte_body)
            vc_close_handle_quiet(wte_anchor.handle)
            give back {ok: no, error: "cannot write " + vc_cli_diagnostic(value) + ": parent directory changed during create", conflict: no}
        end
        set wte_stat to vc_path_lstat_safe(wte_anchored)
        if vc_stat_is_regular(wte_stat) is no then
            vc_remove_owned_anchored_text(wte_anchored, wte_body)
            vc_close_handle_quiet(wte_anchor.handle)
            give back {ok: no, error: "cannot write " + vc_cli_diagnostic(value) + ": created path is not a regular file", conflict: no}
        end
        if vc_verify_anchored_text(wte_anchored, wte_body) is no then
            vc_remove_owned_anchored_text(wte_anchored, wte_body)
            vc_close_handle_quiet(wte_anchor.handle)
            give back {ok: no, error: "cannot write " + vc_cli_diagnostic(value) + ": created file verification failed", conflict: no}
        end
        if vc_real_parent_safe(wte_anchored) is not wte_parent_real or vc_realpath_safe(wte_anchor.fd_path) is not wte_parent_real then
            vc_remove_owned_anchored_text(wte_anchored, wte_body)
            vc_close_handle_quiet(wte_anchor.handle)
            give back {ok: no, error: "cannot write " + vc_cli_diagnostic(value) + ": parent directory changed after verification", conflict: no}
        end
        vc_close_handle_quiet(wte_anchor.handle)
        give back {ok: yes, error: "", conflict: no}
    end

    // Pin and read a regular file exactly once through its parent directory
    // descriptor and a pinned file descriptor. Callers that mutate the file
    // keep the returned descriptors open so validation and mutation act on the
    // same inode rather than reopening a mutable path spelling.
    to vc_pin_regular_source(value)
        if vc_is_blank_text(value) then
            give back {ok: no, kind: "missing", error: "No such file: " + vc_cli_diagnostic(value), anchor: nothing, pinned: nothing, anchored: "", real: "", parent_real: "", leaf: "", identity: "", size: 0, read_ok: no, text: "", read_error: ""}
        end
        set prs_display to vc_cli_diagnostic(value)
        if files.exists(value) is no and vc_path_lstat_safe(value) is nothing then
            give back {ok: no, kind: "missing", error: "No such file: " + prs_display, anchor: nothing, pinned: nothing, anchored: "", real: "", parent_real: "", leaf: "", identity: "", size: 0, read_ok: no, text: "", read_error: ""}
        end
        if vc_path_has_unsafe_ancestor(value) is yes then
            give back {ok: no, kind: "io", error: "refusing to read through a symlinked ancestor: " + prs_display, anchor: nothing, pinned: nothing, anchored: "", real: "", parent_real: "", leaf: "", identity: "", size: 0, read_ok: no, text: "", read_error: ""}
        end
        set prs_stat to vc_path_lstat_safe(value)
        if prs_stat is nothing then
            give back {ok: no, kind: "missing", error: "No such file: " + prs_display, anchor: nothing, pinned: nothing, anchored: "", real: "", parent_real: "", leaf: "", identity: "", size: 0, read_ok: no, text: "", read_error: ""}
        end
        if prs_stat.is_symlink is yes or prs_stat.kind is "symlink" then
            give back {ok: no, kind: "io", error: "Cannot read diagram: refusing to read symbolic link: " + prs_display, anchor: nothing, pinned: nothing, anchored: "", real: "", parent_real: "", leaf: "", identity: "", size: 0, read_ok: no, text: "", read_error: ""}
        end
        if vc_stat_is_directory_kind(prs_stat) is yes then
            give back {ok: no, kind: "io", error: "Cannot read diagram: path is a directory", anchor: nothing, pinned: nothing, anchored: "", real: "", parent_real: "", leaf: "", identity: "", size: 0, read_ok: no, text: "", read_error: ""}
        end
        if vc_stat_is_regular(prs_stat) is no then
            give back {ok: no, kind: "io", error: "Cannot read diagram: path is not a regular file", anchor: nothing, pinned: nothing, anchored: "", real: "", parent_real: "", leaf: "", identity: "", size: 0, read_ok: no, text: "", read_error: ""}
        end
        set prs_real to vc_realpath_safe(value)
        set prs_parent to vc_real_parent_safe(value)
        set prs_leaf to vc_leaf_name(value)
        if prs_real is "" or prs_parent is "" or prs_leaf is "" then
            give back {ok: no, kind: "io", error: "Cannot read diagram: cannot resolve path safely: " + prs_display, anchor: nothing, pinned: nothing, anchored: "", real: "", parent_real: "", leaf: "", identity: "", size: 0, read_ok: no, text: "", read_error: ""}
        end
        if vc_real_parent_safe(prs_real) is not prs_parent then
            give back {ok: no, kind: "io", error: "Cannot read diagram: path left its parent directory: " + prs_display, anchor: nothing, pinned: nothing, anchored: "", real: "", parent_real: "", leaf: "", identity: "", size: 0, read_ok: no, text: "", read_error: ""}
        end
        set prs_anchor to vc_pin_dir_fd(prs_parent)
        if prs_anchor.ok is no then
            give back {ok: no, kind: "io", error: "Cannot read diagram: cannot pin parent directory: " + prs_display, anchor: nothing, pinned: nothing, anchored: "", real: "", parent_real: "", leaf: "", identity: "", size: 0, read_ok: no, text: "", read_error: ""}
        end
        set prs_anchored to prs_anchor.fd_path + "/" + prs_leaf
        set prs_anchored_stat to vc_path_lstat_safe(prs_anchored)
        if vc_stat_is_regular(prs_anchored_stat) is no then
            vc_close_handle_quiet(prs_anchor.handle)
            give back {ok: no, kind: "io", error: "Cannot read diagram: path is no longer a regular file: " + prs_display, anchor: nothing, pinned: nothing, anchored: "", real: "", parent_real: "", leaf: "", identity: "", size: 0, read_ok: no, text: "", read_error: ""}
        end
        set prs_anchored_real to vc_realpath_safe(prs_anchored)
        if prs_anchored_real is not prs_real or vc_real_parent_safe(prs_anchored_real) is not prs_parent then
            vc_close_handle_quiet(prs_anchor.handle)
            give back {ok: no, kind: "io", error: "Cannot read diagram: path changed during validation: " + prs_display, anchor: nothing, pinned: nothing, anchored: "", real: "", parent_real: "", leaf: "", identity: "", size: 0, read_ok: no, text: "", read_error: ""}
        end
        set prs_identity to vc_path_identity(prs_anchored, no)
        if prs_identity is "" then
            vc_close_handle_quiet(prs_anchor.handle)
            give back {ok: no, kind: "io", error: "Cannot read diagram: cannot verify file identity: " + prs_display, anchor: nothing, pinned: nothing, anchored: "", real: "", parent_real: "", leaf: "", identity: "", size: 0, read_ok: no, text: "", read_error: ""}
        end
        set prs_pinned to vc_pin_file_fd_checked(prs_anchored, prs_real, prs_identity)
        if prs_pinned.ok is no then
            vc_close_handle_quiet(prs_anchor.handle)
            give back {ok: no, kind: "io", error: "Cannot read diagram: cannot pin file descriptor: " + prs_display, anchor: nothing, pinned: nothing, anchored: "", real: "", parent_real: "", leaf: "", identity: "", size: 0, read_ok: no, text: "", read_error: ""}
        end
        set prs_size to prs_anchored_stat.size
        set prs_read_ok to no
        set prs_text to ""
        set prs_read_error to ""
        if not is_number(prs_size) or prs_size < 0 then
            set prs_read_error to "file size is unavailable"
        else if prs_size > MAX_FILE_BYTES then
            set prs_read_error to "file exceeds " + to_text(MAX_FILE_BYTES) + " bytes"
        else
            set prs_read to vc_read_pinned_file_status_checked(prs_pinned.fd_path, prs_real, prs_size, prs_identity)
            if prs_read.ok is yes then
                set prs_text to prs_read.text
                set prs_read_ok to yes
            else
                set prs_read_error to prs_read.message
            end
        end
        if vc_dir_anchor_valid(prs_anchor) is no then
            vc_close_handle_quiet(prs_pinned.handle)
            vc_close_handle_quiet(prs_anchor.handle)
            give back {ok: no, kind: "io", error: "Cannot read diagram: pinned directory changed while reading: " + prs_display, anchor: nothing, pinned: nothing, anchored: "", real: "", parent_real: "", leaf: "", identity: "", size: 0, read_ok: no, text: "", read_error: ""}
        end
        give back {ok: yes, kind: "", error: "", anchor: prs_anchor, pinned: prs_pinned, anchored: prs_anchored, real: prs_real, parent_real: prs_parent, leaf: prs_leaf, identity: prs_identity, size: prs_size, read_ok: prs_read_ok, text: prs_text, read_error: prs_read_error}
    end

    to vc_close_source_pin(source)
        if not is_record(source) then
            give back nothing
        end
        if source.pinned is not nothing then
            vc_close_handle_quiet(source.pinned.handle)
        end
        if source.anchor is not nothing then
            vc_close_handle_quiet(source.anchor.handle)
        end
        give back nothing
    end

    to load_document(f48_path)
        if vc_is_blank_text(f48_path) then
            give back {ok: no, kind: "missing", doc: new_document("Untitled"), error: "No such file: " + vc_cli_diagnostic(f48_path), warnings: []}
        end
        if files.exists(f48_path) is no then
            give back {ok: no, kind: "missing", doc: new_document("Untitled"), error: "No such file: " + vc_cli_diagnostic(f48_path), warnings: []}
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
        if vc_report_is_valid(f48_report) is no then
            give back {ok: no, kind: "parse", doc: new_document("Untitled"), error: "Cannot read diagram: no valid title, node, or edge lines", warnings: f48_report.warnings}
        end
        give back {ok: yes, kind: "", doc: f48_report.doc, error: "", warnings: f48_report.warnings}
    end

    to save_document(f49_path, f49_doc)
        set f49_text to serialize(f49_doc)
        if f49_text is "" then
            give back {ok: no, error: "cannot write " + vc_cli_diagnostic(f49_path) + ": serialized diagram is too large"}
        end
        give back write_text_atomic(f49_path, f49_text)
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
        if vc_report_is_valid(bd_report) is no then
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
        // Validate and copy from one pinned read buffer so the source cannot
        // be swapped between validation and the copy operation.
        set cpy_source to vc_pin_regular_source(source)
        if cpy_source.ok is no or cpy_source.read_ok is no then
            vc_close_source_pin(cpy_source)
            give back {ok: no, error: "cannot copy diagram: source file is not a valid diagram", warnings: []}
        end
        set cpy_report to parse_report(cpy_source.text)
        if vc_report_is_valid(cpy_report) is no then
            vc_close_source_pin(cpy_source)
            give back {ok: no, error: "cannot copy diagram: source file is not a valid diagram", warnings: []}
        end
        set cpy_doc to cpy_report.doc
        set cpy_warnings to cpy_report.warnings
        vc_close_source_pin(cpy_source)
        set cpy_saved to save_document(destination, cpy_doc)
        if cpy_saved.ok is no then
            give back {ok: no, error: cpy_saved.error, warnings: cpy_warnings}
        end
        give back {ok: yes, error: "", warnings: cpy_warnings}
    end

    to snapshot_stamp()
        set sst_now to time.now()
        give back to_text(sst_now.seconds) + "-" + pad_left_text(to_int_or(sst_now.nanoseconds, 0), 9, "0")
    end

    to snapshot_prefix(value)
        set sp_prefix_leaf to vc_leaf_name(value)
        if sp_prefix_leaf is "" then
            give back ""
        end
        give back sp_prefix_leaf + SNAPSHOT_SUFFIX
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

    // Snapshot suffix validation without exact-count regex quantifiers, which
    // the core regex engine does not support. Accept only unsigned decimal
    // seconds(1..15) - nanos(1..12) optionally followed by attempt(1..9).
    to vc_snapshot_rest_valid(value)
        if not is_text(value) or value is "" then
            give back no
        end
        set vsrv_parts to text.split(value, "-")
        if length(vsrv_parts) is not 2 and length(vsrv_parts) is not 3 then
            give back no
        end
        for each vsrv_part in vsrv_parts
            if vsrv_part is "" or regex.is_match(vsrv_part, "^[0-9]+$") is no then
                give back no
            end
        end
        if length(vsrv_parts[0]) > 15 then
            give back no
        end
        if length(vsrv_parts[1]) > 12 then
            give back no
        end
        if length(vsrv_parts) > 2 then
            if length(vsrv_parts[2]) > 9 then
                give back no
            end
        end
        give back yes
    end

    to vc_snapshot_entries_anchored(anchor, prefix, parent)
        if vc_is_blank_text(prefix) or not is_text(parent) then
            give back {ok: no, entries: [], error: "invalid snapshot selector"}
        end
        // Filtering happens only after the bounded listing, so the widest
        // accepted directory is MAX_DIRECTORY_ENTRIES while retained entries
        // stay capped at MAX_SNAPSHOT_SCAN below.
        set sea_listing to vc_directory_names_anchored(anchor, MAX_DIRECTORY_ENTRIES)
        if sea_listing.ok is no then
            give back {ok: no, entries: [], error: sea_listing.error}
        end
        set sea_names to sea_listing.names
        set sea_entries to []
        for each sea_name in sea_names
            if is_text(sea_name) and starts_with(sea_name, prefix) then
                set sea_rest to text.slice(sea_name, length(prefix), length(sea_name) - length(prefix))
                if vc_snapshot_rest_valid(sea_rest) is yes then
                    set sea_parts to text.split(sea_rest, "-")
                    set sea_seconds to to_int_or(sea_parts[0], 0)
                    set sea_nanos to to_int_or(sea_parts[1], 0)
                    set sea_attempt to 0
                    if length(sea_parts) > 2 then
                        set sea_attempt to to_int_or(sea_parts[2], 0)
                    end
                    set sea_anchored_path to anchor.fd_path + "/" + sea_name
                    if vc_stat_is_regular(vc_path_lstat_safe(sea_anchored_path)) is yes then
                        set sea_identity to vc_path_identity(sea_anchored_path, no)
                        if sea_identity is not "" then
                            set sea_sort_key to pad_left_text(sea_seconds, 15, "0") + "-" + pad_left_text(sea_nanos, 12, "0") + "-" + pad_left_text(sea_attempt, 9, "0")
                            set sea_entry to {
                                path: vc_join_child(parent, sea_name),
                                leaf: sea_name,
                                anchored: sea_anchored_path,
                                identity: sea_identity,
                                rest: sea_rest,
                                seconds: sea_seconds,
                                nanos: sea_nanos,
                                attempt: sea_attempt,
                                sort_key: sea_sort_key
                            }
                            set sea_entries to push(sea_entries, sea_entry)
                            // Keep only the newest bounded window while scanning so a
                            // directory full of crafted names cannot grow memory or
                            // sort work without bound.
                            if length(sea_entries) >= MAX_SNAPSHOT_SCAN * 2 then
                                set sea_entries to sort(sea_entries, "sort_key")
                                set sea_entries to skip(sea_entries, length(sea_entries) - MAX_SNAPSHOT_SCAN)
                            end
                        end
                    end
                end
            end
        end
        set sea_sorted to sort(sea_entries, "sort_key")
        if length(sea_sorted) > MAX_SNAPSHOT_SCAN then
            set sea_sorted to skip(sea_sorted, length(sea_sorted) - MAX_SNAPSHOT_SCAN)
        end
        if vc_dir_anchor_valid(anchor) is no then
            give back {ok: no, entries: [], error: "pinned directory changed while scanning"}
        end
        give back {ok: yes, entries: sea_sorted, error: ""}
    end

    to list_snapshots(value)
        if vc_is_blank_text(value) then
            give back []
        end
        set lsn_base to snapshot_prefix(value)
        if lsn_base is "" then
            give back []
        end
        set lsn_parent to snapshot_parent(value)
        set lsn_anchor to vc_pin_dir_fd(lsn_parent)
        if lsn_anchor.ok is no then
            give back []
        end
        set lsn_result to vc_snapshot_entries_anchored(lsn_anchor, lsn_base, lsn_parent)
        vc_close_handle_quiet(lsn_anchor.handle)
        if lsn_result.ok is no then
            give back []
        end
        set lsn_out to []
        for each lsn_entry in lsn_result.entries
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
        if usn_seconds < 0 or usn_seconds > MAX_SNAPSHOT_SECONDS then
            give back ""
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
                        if usn_last_attempt >= 999999999 then
                            // The attempt suffix is bounded to 9 digits. Roll
                            // to a fresh timestamp instead of producing an
                            // unlistable 10-digit name that wedges snapshots.
                            if usn_last_seconds >= MAX_SNAPSHOT_SECONDS then
                                give back ""
                            end
                            set usn_seconds to usn_last_seconds + 1
                            set usn_nanos to 0
                            set usn_attempt to 0
                        else
                            set usn_attempt to usn_last_attempt + 1
                        end
                    end
                end
            end
        end
        if usn_seconds < 0 or usn_seconds > MAX_SNAPSHOT_SECONDS then
            give back ""
        end
        if usn_attempt > 999999999 then
            set usn_attempt to 0
        end
        set usn_stamp to to_text(usn_seconds) + "-" + pad_left_text(usn_nanos, 9, "0")
        set usn_base to to_text(value) + SNAPSHOT_SUFFIX + usn_stamp
        set usn_candidate to usn_base
        if usn_attempt > 0 then
            set usn_candidate to usn_base + "-" + to_text(usn_attempt)
        end
        while vc_path_lstat_safe(usn_candidate) is not nothing and usn_attempt < 100
            set usn_attempt to usn_attempt + 1
            if usn_attempt > 999999999 then
                give back ""
            end
            set usn_candidate to usn_base + "-" + to_text(usn_attempt)
        end
        if vc_path_lstat_safe(usn_candidate) is not nothing then
            give back ""
        end
        give back usn_candidate
    end

    to prune_snapshots(value, keep)
        set prn_keep_public to to_int_or(keep, DEFAULT_SNAPSHOT_COUNT)
        if prn_keep_public < 1 then
            set prn_keep_public to 1
        end
        if prn_keep_public > MAX_SNAPSHOT_COUNT then
            set prn_keep_public to MAX_SNAPSHOT_COUNT
        end
        if vc_is_blank_text(value) then
            give back {removed: 0, skipped: 0}
        end
        set prn_prefix_public to snapshot_prefix(value)
        if prn_prefix_public is "" then
            give back {removed: 0, skipped: 0}
        end
        set prn_parent_public to snapshot_parent(value)
        // Pin and enumerate the directory before touching any entry so every
        // deletion stays relative to the same pinned directory inode.
        set prn_anchor_public to vc_pin_dir_fd(prn_parent_public)
        if prn_anchor_public.ok is no then
            give back {removed: 0, skipped: 0}
        end
        set prn_entries_public to vc_snapshot_entries_anchored(prn_anchor_public, prn_prefix_public, prn_parent_public)
        if prn_entries_public.ok is no then
            vc_close_handle_quiet(prn_anchor_public.handle)
            give back {removed: 0, skipped: 0}
        end
        set prn_names_public to prn_entries_public.entries
        set prn_remove_public to length(prn_names_public) - prn_keep_public
        set prn_removed_public to 0
        set prn_skipped_public to 0
        if prn_remove_public > 0 then
            set prn_i_public to 0
            while prn_i_public < prn_remove_public
                set prn_entry_public to prn_names_public[prn_i_public]
                set prn_leaf_public to prn_entry_public.leaf
                set prn_anchored_public to prn_anchor_public.fd_path + "/" + prn_leaf_public
                if prn_leaf_public is not "" and vc_dir_anchor_valid(prn_anchor_public) is yes and vc_stat_is_regular(vc_path_lstat_safe(prn_anchored_public)) is yes then
                    if vc_remove_anchored_regular(prn_anchored_public) is yes then
                        set prn_removed_public to prn_removed_public + 1
                    else
                        set prn_skipped_public to prn_skipped_public + 1
                    end
                else
                    set prn_skipped_public to prn_skipped_public + 1
                end
                set prn_i_public to prn_i_public + 1
            end
        end
        vc_close_handle_quiet(prn_anchor_public.handle)
        give back {removed: prn_removed_public, skipped: prn_skipped_public}
    end

    to snapshot_document(value, keep)
        if vc_is_blank_text(value) then
            give back {ok: no, path: "", pruned: 0, skipped: 0, error: "no diagram path given"}
        end
        if files.exists(value) is no then
            give back {ok: no, path: "", pruned: 0, skipped: 0, error: "No such file: " + vc_cli_diagnostic(value)}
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
        if vc_report_is_valid(snp_report) is no then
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
        give back vc_leaf_name(value)
    end

    // Resolve a user-supplied snapshot selector to one of the snapshot files
    // that belong to this diagram. Accepts an exact path, a basename, an
    // integer index (oldest first), or the words "latest"/"newest"/"oldest".
    to vc_select_snapshot_entry(entries, requested)
        if not is_list(entries) or length(entries) is 0 then
            give back nothing
        end
        set sse_want to trim(to_text(requested))
        set sse_lower to lowercase(sse_want)
        if sse_lower is "latest" or sse_lower is "newest" then
            give back entries[length(entries) - 1]
        end
        if sse_lower is "oldest" then
            give back entries[0]
        end
        for each sse_entry in entries
            if sse_entry.path is sse_want or snapshot_basename(sse_entry.path) is sse_want or vc_same_path(sse_entry.path, sse_want) is yes then
                give back sse_entry
            end
        end
        if is_integer_text(sse_want) is yes then
            set sse_index to to_int_or(sse_want, 0)
            if sse_index >= 0 and sse_index < length(entries) then
                give back entries[sse_index]
            end
        end
        give back nothing
    end

    to vc_resolve_snapshot_pinned(value, requested)
        if vc_is_blank_text(value) then
            give back {ok: no, entry: nothing, path: "", anchor: nothing}
        end
        set rsp_base to snapshot_prefix(value)
        if rsp_base is "" then
            give back {ok: no, entry: nothing, path: "", anchor: nothing}
        end
        set rsp_parent to snapshot_parent(value)
        set rsp_anchor to vc_pin_dir_fd(rsp_parent)
        if rsp_anchor.ok is no then
            give back {ok: no, entry: nothing, path: "", anchor: nothing}
        end
        set rsp_entries to vc_snapshot_entries_anchored(rsp_anchor, rsp_base, rsp_parent)
        if rsp_entries.ok is no then
            vc_close_handle_quiet(rsp_anchor.handle)
            give back {ok: no, entry: nothing, path: "", anchor: nothing}
        end
        set rsp_entry to vc_select_snapshot_entry(rsp_entries.entries, requested)
        if rsp_entry is nothing then
            vc_close_handle_quiet(rsp_anchor.handle)
            give back {ok: no, entry: nothing, path: "", anchor: nothing}
        end
        give back {ok: yes, entry: rsp_entry, path: rsp_entry.path, anchor: rsp_anchor}
    end

    to resolve_snapshot(value, requested)
        set rs_pin to vc_resolve_snapshot_pinned(value, requested)
        if rs_pin.ok is no then
            give back ""
        end
        set rs_path to rs_pin.path
        vc_close_handle_quiet(rs_pin.anchor.handle)
        give back rs_path
    end

    to vc_read_snapshot_entry(anchor, entry)
        if vc_dir_anchor_valid(anchor) is no then
            give back {ok: no, kind: "io", doc: new_document("Untitled"), error: "Cannot read diagram: pinned snapshot directory changed", warnings: []}
        end
        if not is_record(entry) or not is_text(entry.leaf) or entry.leaf is "" or not is_text(entry.identity) or entry.identity is "" then
            give back {ok: no, kind: "io", doc: new_document("Untitled"), error: "Cannot read diagram: invalid snapshot entry", warnings: []}
        end
        set vse_anchored to anchor.fd_path + "/" + entry.leaf
        set vse_stat to vc_path_lstat_safe(vse_anchored)
        if vc_stat_is_regular(vse_stat) is no then
            give back {ok: no, kind: "io", doc: new_document("Untitled"), error: "Cannot read diagram: snapshot is no longer a regular file", warnings: []}
        end
        if not is_number(vse_stat.size) or vse_stat.size < 0 or vse_stat.size > MAX_FILE_BYTES then
            give back {ok: no, kind: "io", doc: new_document("Untitled"), error: "Cannot read diagram: snapshot size is unavailable or too large", warnings: []}
        end
        set vse_real to vc_realpath_safe(vse_anchored)
        if vse_real is "" or vc_real_parent_safe(vse_real) is not anchor.dir then
            give back {ok: no, kind: "io", doc: new_document("Untitled"), error: "Cannot read diagram: snapshot left its pinned directory", warnings: []}
        end
        set vse_pin to vc_pin_file_fd_checked(vse_anchored, vse_real, entry.identity)
        if vse_pin.ok is no then
            give back {ok: no, kind: "io", doc: new_document("Untitled"), error: "Cannot read diagram: snapshot changed before restore", warnings: []}
        end
        set vse_read to vc_read_pinned_file_status_checked(vse_pin.fd_path, vse_real, vse_stat.size, entry.identity)
        set vse_same to no
        if vse_read.ok is yes then
            if vc_dir_anchor_valid(anchor) is yes and vc_fd_identity_info(vse_pin.fd_path) is entry.identity then
                try
                    if path.same_file(vse_pin.fd_path, vse_anchored) is yes and vc_realpath_safe(vse_anchored) is vse_real then
                        set vse_same to yes
                    end
                catch vse_same_error
                    set vse_same to no
                end
            end
        end
        vc_close_handle_quiet(vse_pin.handle)
        if vse_read.ok is no then
            give back {ok: no, kind: "io", doc: new_document("Untitled"), error: "Cannot read diagram: " + vse_read.message, warnings: []}
        end
        if vse_same is no then
            give back {ok: no, kind: "io", doc: new_document("Untitled"), error: "Cannot read diagram: snapshot changed while being read", warnings: []}
        end
        set vse_report to parse_report(vse_read.text)
        if vc_report_is_valid(vse_report) is no then
            give back {ok: no, kind: "parse", doc: new_document("Untitled"), error: "Cannot read diagram: no valid title, node, or edge lines", warnings: vse_report.warnings}
        end
        give back {ok: yes, kind: "", doc: vse_report.doc, error: "", warnings: vse_report.warnings}
    end

    to restore_snapshot(value, requested)
        if vc_is_blank_text(value) then
            give back {ok: no, path: "", backup: "", error: "no diagram path given", warnings: []}
        end
        if files.exists(value) is no then
            give back {ok: no, path: "", backup: "", error: "No such file: " + vc_cli_diagnostic(value), warnings: []}
        end
        if vc_path_is_directory(value) is yes then
            give back {ok: no, path: "", backup: "", error: "cannot restore snapshot: path is a directory", warnings: []}
        end
        if vc_is_blank_text(requested) then
            give back {ok: no, path: "", backup: "", error: "no snapshot selector given", warnings: []}
        end
        set rss_pin to vc_resolve_snapshot_pinned(value, requested)
        if rss_pin.ok is no then
            give back {ok: no, path: "", backup: "", error: "Unknown snapshot: " + vc_cli_diagnostic(requested), warnings: []}
        end
        set rss_path to rss_pin.path
        set rss_loaded to vc_read_snapshot_entry(rss_pin.anchor, rss_pin.entry)
        vc_close_handle_quiet(rss_pin.anchor.handle)
        if rss_loaded.ok is no then
            give back {ok: no, path: rss_path, backup: "", error: "Cannot restore snapshot: " + rss_loaded.error, warnings: rss_loaded.warnings}
        end
        if files.exists(value) is yes then
            set rss_current_stat to vc_path_lstat_safe(value)
            set rss_current_blank to vc_blank_diagram_status(value)
            if vc_stat_is_regular(rss_current_stat) is yes and rss_current_blank.readable is no then
                // The existing regular file could not be read or exceeded the
                // size cap. Never classify it as blank and overwrite it
                // without a backup: abort restore and leave it untouched.
                give back {ok: no, path: rss_path, backup: "", error: "Cannot restore snapshot: current diagram cannot be safely read: " + rss_current_blank.reason, warnings: rss_loaded.warnings}
            end
            if rss_current_blank.confirmed is yes and rss_current_blank.blank is yes then
                // The current file is confirmed empty/corrupt: do not let it
                // overwrite a good backup. Restore directly and leave any
                // existing backup untouched.
                set rss_direct to save_document(value, rss_loaded.doc)
                if rss_direct.ok is no then
                    give back {ok: no, path: rss_path, backup: "", error: rss_direct.error, warnings: rss_loaded.warnings}
                end
                give back {ok: yes, path: rss_path, backup: "", error: "", warnings: rss_loaded.warnings}
            end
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
        set gco_leaf_public to vc_leaf_name(value)
        if gco_leaf_public is "" then
            give back {ok: no, removed: 0, kept: 0, inspected: 0, error: "no diagram path given"}
        end
        set gco_parent_public to snapshot_parent(value)
        set gco_prefix_public to gco_leaf_public + TEMP_INFIX
        // Pin the directory before enumerating and keep all candidate checks
        // and deletions relative to that pinned descriptor.
        set gco_anchor_public to vc_pin_dir_fd(gco_parent_public)
        if gco_anchor_public.ok is no then
            // Pin failed: never enumerate or delete through the untrusted path,
            // but report candidate names as kept for caller compatibility.
            set gco_fallback_kept to 0
            set gco_fallback_listing to vc_directory_names_bounded(gco_parent_public, MAX_DIRECTORY_ENTRIES)
            if gco_fallback_listing.ok is yes then
                for each gco_fallback_name in gco_fallback_listing.names
                    if is_text(gco_fallback_name) and starts_with(gco_fallback_name, gco_prefix_public) then
                        set gco_fallback_rest to text.slice(gco_fallback_name, length(gco_prefix_public), length(gco_fallback_name) - length(gco_prefix_public))
                        if regex.is_match(gco_fallback_rest, "^[0-9]+\\.[0-9]+\\.[0-9]+(-[0-9]+)?$") then
                            set gco_fallback_kept to gco_fallback_kept + 1
                        end
                    end
                end
            end
            give back {ok: no, removed: 0, kept: gco_fallback_kept, inspected: gco_fallback_kept, error: "cannot scan orphan directory " + vc_cli_diagnostic(gco_parent_public) + ": cannot pin directory"}
        end
        set gco_listing_public to vc_directory_names_anchored(gco_anchor_public, MAX_DIRECTORY_ENTRIES)
        if gco_listing_public.ok is no then
            vc_close_handle_quiet(gco_anchor_public.handle)
            give back {ok: no, removed: 0, kept: 0, inspected: 0, error: "cannot scan orphan directory " + vc_cli_diagnostic(gco_parent_public) + ": " + gco_listing_public.error}
        end
        set gco_names_public to gco_listing_public.names
        set gco_matches_public to []
        for each gco_name_public in gco_names_public
            if starts_with(gco_name_public, gco_prefix_public) then
                set gco_rest_public to text.slice(gco_name_public, length(gco_prefix_public), length(gco_name_public) - length(gco_prefix_public))
                if regex.is_match(gco_rest_public, "^[0-9]+\\.[0-9]+\\.[0-9]+(-[0-9]+)?$") then
                    set gco_matches_public to push(gco_matches_public, {name: gco_name_public})
                    // Bound the candidate buffer before sorting so a directory
                    // full of matching names cannot force unbounded sort work.
                    if length(gco_matches_public) >= MAX_SNAPSHOT_SCAN * 2 then
                        set gco_matches_public to sort(gco_matches_public, "name")
                        set gco_matches_public to take(gco_matches_public, MAX_SNAPSHOT_SCAN)
                    end
                end
            end
        end
        set gco_sorted_public to sort(gco_matches_public, "name")
        if length(gco_sorted_public) > MAX_SNAPSHOT_SCAN then
            set gco_sorted_public to take(gco_sorted_public, MAX_SNAPSHOT_SCAN)
        end
        set gco_removed_public to 0
        set gco_kept_public to 0
        set gco_inspected_public to 0
        for each gco_match_public in gco_sorted_public
            set gco_name_public to gco_match_public.name
            set gco_inspected_public to gco_inspected_public + 1
            set gco_pid_public to temp_owner_pid(gco_name_public, gco_prefix_public)
            if gco_pid_public > 0 and pid_alive(gco_pid_public, root) is no then
                if vc_dir_anchor_valid(gco_anchor_public) is yes then
                    set gco_anchored_public to gco_anchor_public.fd_path + "/" + gco_name_public
                    if vc_stat_is_regular(vc_path_lstat_safe(gco_anchored_public)) is yes then
                        if vc_remove_anchored_regular(gco_anchored_public) is yes then
                            set gco_removed_public to gco_removed_public + 1
                        else
                            set gco_kept_public to gco_kept_public + 1
                        end
                    else
                        set gco_kept_public to gco_kept_public + 1
                    end
                else
                    set gco_kept_public to gco_kept_public + 1
                end
            else
                set gco_kept_public to gco_kept_public + 1
            end
        end
        vc_close_handle_quiet(gco_anchor_public.handle)
        give back {ok: yes, removed: gco_removed_public, kept: gco_kept_public, inspected: gco_inspected_public, error: ""}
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

    to vc_quarantine_result_valid(public_path, anchored_path, parent_real)
        if not is_text(public_path) or public_path is "" or not is_text(anchored_path) or anchored_path is "" then
            give back ""
        end
        if vc_path_has_unsafe_ancestor(public_path) is yes then
            give back ""
        end
        if vc_real_parent_safe(public_path) is not parent_real then
            give back ""
        end
        if vc_realpath_safe(public_path) is not public_path then
            give back ""
        end
        if vc_stat_is_regular(vc_path_lstat_safe(public_path)) is no then
            give back ""
        end
        if vc_path_identity(public_path, no) is "" then
            give back ""
        end
        set qrv_same to no
        try
            if path.same_file(public_path, anchored_path) is yes then
                set qrv_same to yes
            end
        catch qrv_same_error
            set qrv_same to no
        end
        if qrv_same is no then
            give back ""
        end
        give back public_path
    end

    // Move an unreadable pinned source to a destination that we exclusively
    // claimed first. The placeholder is created with O_EXCL (so a concurrent
    // destination is never overwritten), authenticated by content and inode
    // identity, and rechecked immediately before the rename; the rename only
    // replaces our own placeholder. If the destination was claimed by a third
    // party in the tiny check-to-rename window, post-rename identity checks
    // still fail closed instead of ever deleting or reporting a foreign file.
    to vc_rename_over_owned_placeholder(source_anchored, dest_anchored, source_fd_path)
        if not is_text(source_anchored) or source_anchored is "" or not is_text(dest_anchored) or dest_anchored is "" then
            give back no
        end
        if not is_text(source_fd_path) or source_fd_path is "" then
            give back no
        end
        if vc_path_lstat_safe(source_anchored) is nothing then
            give back no
        end
        if vc_path_lstat_safe(dest_anchored) is not nothing then
            give back no
        end
        set vrp_secret to vc_secure_token()
        if vc_secure_token_valid(vrp_secret) is no then
            give back no
        end
        set vrp_token to "vc-placeholder:" + to_text(current_pid()) + ":" + vrp_secret
        set vrp_created to no
        try
            if files.create_exclusive(dest_anchored, vrp_token) is yes then
                set vrp_created to yes
            end
        catch vrp_create_error
            set vrp_created to no
        end
        if vrp_created is no then
            give back no
        end
        if vc_verify_anchored_text(dest_anchored, vrp_token) is no then
            vc_remove_owned_anchored_text(dest_anchored, vrp_token)
            give back no
        end
        set vrp_placeholder_identity to vc_path_identity(dest_anchored, no)
        if vrp_placeholder_identity is "" then
            vc_remove_owned_anchored_text(dest_anchored, vrp_token)
            give back no
        end
        set vrp_source_same to no
        try
            if path.same_file(source_fd_path, source_anchored) is yes then
                set vrp_source_same to yes
            end
        catch vrp_source_error
            set vrp_source_same to no
        end
        if vrp_source_same is no then
            vc_remove_owned_anchored_text(dest_anchored, vrp_token)
            give back no
        end
        if vc_verify_anchored_text(dest_anchored, vrp_token) is no or vc_path_identity(dest_anchored, no) is not vrp_placeholder_identity then
            give back no
        end
        set vrp_renamed to no
        try
            files.rename(source_anchored, dest_anchored)
            set vrp_renamed to yes
        catch vrp_rename_error
            set vrp_renamed to no
        end
        if vrp_renamed is no then
            if vc_path_identity(dest_anchored, no) is vrp_placeholder_identity then
                vc_remove_owned_anchored_text(dest_anchored, vrp_token)
            end
            give back no
        end
        set vrp_dest_stat to vc_path_lstat_safe(dest_anchored)
        if vc_stat_is_regular(vrp_dest_stat) is no then
            give back no
        end
        set vrp_moved_same to no
        try
            if path.same_file(source_fd_path, dest_anchored) is yes then
                set vrp_moved_same to yes
            end
        catch vrp_check_error
            set vrp_moved_same to no
        end
        if vrp_moved_same is no then
            give back no
        end
        give back yes
    end

    to vc_quarantine_from_source(path, source)
        if not is_record(source) or source.ok is not yes then
            give back ""
        end
        if source.anchor is nothing or source.pinned is nothing then
            give back ""
        end
        if source.pinned.ok is not yes or source.anchor.ok is not yes then
            give back ""
        end
        set qds_leaf to source.leaf
        set qds_parent_real to source.parent_real
        set qds_source_anchored to source.anchored
        if vc_dir_anchor_valid(source.anchor) is no then
            give back ""
        end
        if vc_real_parent_safe(path) is not qds_parent_real or vc_realpath_safe(source.anchor.fd_path) is not qds_parent_real then
            give back ""
        end
        if vc_stat_is_regular(vc_path_lstat_safe(qds_source_anchored)) is no then
            give back ""
        end
        set qds_source_same to no
        try
            if path.same_file(source.pinned.fd_path, qds_source_anchored) is yes then
                set qds_source_same to yes
            end
        catch qds_same_error
            set qds_source_same to no
        end
        if qds_source_same is no then
            give back ""
        end
        set qds_read_ok to source.read_ok
        set qds_source_text to source.text
        set qds_now to time.now()
        set qds_base_leaf to qds_leaf + ".corrupt." + to_text(qds_now.seconds) + "-" + to_text(qds_now.nanoseconds)
        set qds_attempt to 0
        set qds_result to ""
        set qds_done to no
        while qds_attempt <= 100 and qds_done is no
            set qds_candidate_leaf to qds_base_leaf
            if qds_attempt > 0 then
                set qds_candidate_leaf to qds_base_leaf + "-" + to_text(qds_attempt)
            end
            set qds_dest_anchored to source.anchor.fd_path + "/" + qds_candidate_leaf
            if vc_path_lstat_safe(qds_dest_anchored) is nothing then
                if qds_read_ok is yes then
                    set qds_created to no
                    try
                        if files.create_exclusive(qds_dest_anchored, qds_source_text) is yes then
                            set qds_created to yes
                        end
                    catch qds_create_error
                        set qds_created to no
                    end
                    if qds_created is yes then
                        set qds_verified to no
                        if vc_verify_anchored_text(qds_dest_anchored, qds_source_text) is yes then
                            set qds_verified to yes
                        end
                        if qds_verified is no then
                            vc_remove_owned_anchored_text(qds_dest_anchored, qds_source_text)
                        end
                        if qds_verified is yes and vc_real_parent_safe(path) is qds_parent_real and vc_realpath_safe(source.anchor.fd_path) is qds_parent_real then
                            set qds_remove_same to no
                            try
                                if path.same_file(source.pinned.fd_path, qds_source_anchored) is yes then
                                    set qds_remove_same to yes
                                end
                            catch qds_remove_error
                                set qds_remove_same to no
                            end
                            if qds_remove_same is yes then
                                set qds_deleted to no
                                if vc_remove_anchored_inner(qds_source_anchored, source.pinned.fd_path) is yes then
                                    set qds_deleted to yes
                                end
                                if qds_deleted is yes then
                                    set qds_public_candidate to qds_parent_real + "/" + qds_candidate_leaf
                                    set qds_result to vc_quarantine_result_valid(qds_public_candidate, qds_dest_anchored, qds_parent_real)
                                else
                                    vc_remove_owned_anchored_text(qds_dest_anchored, qds_source_text)
                                end
                            else
                                vc_remove_owned_anchored_text(qds_dest_anchored, qds_source_text)
                            end
                        else
                            vc_remove_owned_anchored_text(qds_dest_anchored, qds_source_text)
                        end
                        set qds_done to yes
                    end
                else
                    set qds_unique_suffix to ".corrupt.unique." + to_text(current_pid())
                    set qds_unique_secret to vc_secure_token()
                    if vc_secure_token_valid(qds_unique_secret) is yes then
                        set qds_unique_suffix to qds_unique_suffix + "." + qds_unique_secret
                        set qds_unique_leaf to qds_leaf + qds_unique_suffix
                        set qds_unique_anchored to source.anchor.fd_path + "/" + qds_unique_leaf
                        set qds_renamed to vc_rename_over_owned_placeholder(qds_source_anchored, qds_unique_anchored, source.pinned.fd_path)
                        if qds_renamed is yes then
                            set qds_dest_stat to vc_path_lstat_safe(qds_unique_anchored)
                            set qds_moved_same to no
                            try
                                if path.same_file(source.pinned.fd_path, qds_unique_anchored) is yes then
                                    set qds_moved_same to yes
                                end
                            catch qds_moved_error
                                set qds_moved_same to no
                            end
                            if vc_stat_is_regular(qds_dest_stat) is yes and qds_moved_same is yes and vc_real_parent_safe(path) is qds_parent_real then
                                set qds_public_candidate to qds_parent_real + "/" + qds_unique_leaf
                                set qds_result to vc_quarantine_result_valid(qds_public_candidate, qds_unique_anchored, qds_parent_real)
                            end
                            set qds_done to yes
                        end
                    end
                end
            end
            set qds_attempt to qds_attempt + 1
        end
        give back qds_result
    end

    to quarantine_document(path)
        if vc_is_blank_text(path) then
            give back ""
        end
        set qd_source to vc_pin_regular_source(path)
        if qd_source.ok is no then
            vc_close_source_pin(qd_source)
            give back ""
        end
        set qd_result to vc_quarantine_from_source(path, qd_source)
        vc_close_source_pin(qd_source)
        give back qd_result
    end

    to load_or_recover_document(path)
        set lor_source to vc_pin_regular_source(path)
        if lor_source.ok is no then
            give back {ok: no, doc: new_document("Untitled"), recovered: no, source: "", quarantine: "", backup_quarantine: "", backup: path + BACKUP_SUFFIX, message: lor_source.error, warnings: []}
        end
        set lor_primary_kind to ""
        set lor_primary_error to ""
        set lor_primary_warnings to []
        set lor_valid to no
        set lor_doc to new_document("Untitled")
        if lor_source.read_ok is no then
            set lor_primary_kind to "io"
            set lor_primary_error to "Cannot read diagram: " + lor_source.read_error
        else
            set lor_report to parse_report(lor_source.text)
            set lor_primary_warnings to lor_report.warnings
            if vc_report_is_valid(lor_report) is no then
                set lor_primary_kind to "parse"
                set lor_primary_error to "Cannot read diagram: no valid title, node, or edge lines"
            else
                set lor_valid to yes
                set lor_doc to lor_report.doc
            end
        end
        if lor_valid is yes then
            vc_close_source_pin(lor_source)
            give back {ok: yes, doc: lor_doc, recovered: no, source: "primary", quarantine: "", backup_quarantine: "", backup: "", message: "", warnings: lor_primary_warnings}
        end
        // Quarantine the exact pinned source inode that failed parse/read.
        set lor_quarantine to vc_quarantine_from_source(path, lor_source)
        vc_close_source_pin(lor_source)
        if lor_quarantine is "" then
            give back {ok: no, doc: new_document("Untitled"), recovered: no, source: "", quarantine: "", backup_quarantine: "", backup: path + BACKUP_SUFFIX, message: lor_primary_error + " (cannot quarantine the corrupt diagram)", warnings: lor_primary_warnings}
        end
        set lor_backup_path to path + BACKUP_SUFFIX
        set lor_backup_source to vc_pin_regular_source(lor_backup_path)
        set lor_backup_ok to no
        set lor_backup_doc to new_document("Untitled")
        set lor_backup_warnings to []
        set lor_backup_error to ""
        set lor_backup_quarantine to ""
        if lor_backup_source.ok is yes then
            if lor_backup_source.read_ok is no then
                set lor_backup_error to "Cannot read diagram backup: " + lor_backup_source.read_error
            else
                set lor_backup_report to parse_report(lor_backup_source.text)
                set lor_backup_warnings to lor_backup_report.warnings
                if vc_report_is_valid(lor_backup_report) is no then
                    set lor_backup_error to "Cannot read diagram backup: no valid title, node, or edge lines"
                else
                    set lor_backup_ok to yes
                    set lor_backup_doc to lor_backup_report.doc
                end
            end
            if lor_backup_ok is no then
                set lor_backup_quarantine to vc_quarantine_from_source(lor_backup_path, lor_backup_source)
            end
        end
        vc_close_source_pin(lor_backup_source)
        if lor_backup_ok is yes then
            set lor_restored to save_document(path, lor_backup_doc)
            if lor_restored.ok is yes then
                give back {ok: yes, doc: lor_backup_doc, recovered: yes, source: "backup", quarantine: lor_quarantine, backup_quarantine: "", backup: lor_backup_path, message: "recovered from backup", warnings: lor_backup_warnings}
            end
            give back {ok: no, doc: new_document("Untitled"), recovered: no, source: "backup", quarantine: lor_quarantine, backup_quarantine: "", backup: lor_backup_path, message: "recovered a backup but cannot restore the diagram: " + lor_restored.error, warnings: lor_primary_warnings}
        end
        set lor_fresh to new_document("Untitled")
        set lor_fresh_saved to save_document(path, lor_fresh)
        if lor_fresh_saved.ok is no then
            give back {ok: no, doc: new_document("Untitled"), recovered: no, source: "quarantine", quarantine: lor_quarantine, backup_quarantine: lor_backup_quarantine, backup: lor_backup_path, message: lor_primary_error + " (quarantined but cannot write a fresh diagram: " + lor_fresh_saved.error + ")", warnings: lor_primary_warnings}
        end
        give back {ok: yes, doc: lor_fresh, recovered: yes, source: "quarantine", quarantine: lor_quarantine, backup_quarantine: lor_backup_quarantine, backup: lor_backup_path, message: lor_primary_error, warnings: lor_primary_warnings}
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

    // Read one procfs stat line with a fixed byte budget. /proc/<pid>/stat is
    // normally generated by the kernel, but callers may pass an untrusted root
    // alongside a PID from lock JSON, so reject oversized or non-regular files
    // before reading a single bounded line.
    to vc_read_proc_stat_line_bounded(pid, root)
        set rpsl_pid to to_int_or(pid, 0)
        if rpsl_pid <= 0 then
            give back ""
        end
        set rpsl_path to vc_proc_file(root, to_text(rpsl_pid) + "/stat")
        set rpsl_stat to vc_path_lstat_safe(rpsl_path)
        if vc_stat_is_regular(rpsl_stat) is no then
            give back ""
        end
        if is_number(rpsl_stat.size) and rpsl_stat.size > MAX_PROC_START_BYTES then
            give back ""
        end
        set rpsl_handle to nothing
        try
            set rpsl_handle to files.open_lines(rpsl_path)
        catch rpsl_open_error
            give back ""
        end
        if rpsl_handle is nothing then
            give back ""
        end
        set rpsl_line to nothing
        try
            set rpsl_line to files.next_line(rpsl_handle)
        catch rpsl_read_error
            set rpsl_line to nothing
        end
        vc_close_handle_quiet(rpsl_handle)
        if rpsl_line is nothing then
            give back ""
        end
        set rpsl_text to to_text(rpsl_line)
        if length(rpsl_text) > MAX_PROC_START_BYTES then
            give back ""
        end
        if vc_text_byte_length_safe(rpsl_text) > MAX_PROC_START_BYTES then
            give back ""
        end
        give back rpsl_text
    end

    to vc_proc_start_token(pid, root)
        set pst_pid to to_int_or(pid, 0)
        if pst_pid <= 0 then
            give back ""
        end
        set pst_line to vc_read_proc_stat_line_bounded(pst_pid, root)
        if pst_line is "" then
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

    // Split a NUL-delimited /proc/<pid>/cmdline into exact argv entries.
    to vc_cmdline_args(raw)
        if not is_text(raw) then
            give back []
        end
        set vca_text to raw
        if vca_text is "" then
            give back []
        end
        set vca_parts to text.split(vca_text, bytes.text([0]))
        set vca_out to []
        for each vca_part in vca_parts
            if vca_part is not "" then
                set vca_out to push(vca_out, vca_part)
            end
        end
        give back vca_out
    end

    // Verify that a live PID really belongs to a vector_canvas writer instead
    // of trusting any unrelated long-lived daemon that a forged lock names.
    to vc_app_path_matches(value)
        if not is_text(value) or value is "" then
            give back no
        end
        set vap_lower to lowercase(to_text(path.normalize(value)))
        set vap_parts to text.split(vap_lower, "/")
        set vap_i to 0
        while vap_i < length(vap_parts) - 1
            if vap_parts[vap_i] is "apps" and vap_parts[vap_i + 1] is "vector_canvas" then
                give back yes
            end
            set vap_i to vap_i + 1
        end
        give back no
    end

    to vc_is_app_root_dir(value)
        if not is_text(value) or value is "" or not is_text(value) then
            give back no
        end
        if vc_app_path_matches(value) is no then
            give back no
        end
        if vc_leaf_name(value) is not "vector_canvas" then
            give back no
        end
        if vc_leaf_name(vc_parent_of(value)) is not "apps" then
            give back no
        end
        set iar_stat to vc_path_lstat_safe(value)
        if iar_stat is nothing or iar_stat.kind is not "directory" or iar_stat.is_symlink is yes then
            give back no
        end
        set iar_main to vc_path_lstat_safe(value + "/src/main.rb")
        set iar_core to vc_path_lstat_safe(value + "/src/vector_canvas.rb")
        if vc_stat_is_regular(iar_main) is no or vc_stat_is_regular(iar_core) is no then
            give back no
        end
        give back yes
    end

    to vc_find_app_root_from(value)
        if not is_text(value) or value is "" then
            give back ""
        end
        set far_real to vc_realpath_safe(value)
        if far_real is "" or starts_with(far_real, "/") is no then
            give back ""
        end
        set far_stat to vc_path_lstat_safe(far_real)
        if far_stat is nothing then
            give back ""
        end
        set far_current to far_real
        if vc_stat_is_regular(far_stat) is yes then
            set far_parent_raw to path.parent(far_real)
            if far_parent_raw is nothing then
                give back ""
            end
            set far_current to to_text(far_parent_raw)
        else if vc_stat_is_directory_kind(far_stat) is no then
            give back ""
        end
        set far_guard to 0
        while far_current is not "" and far_current is not "/" and far_guard < 64
            if vc_is_app_root_dir(far_current) is yes then
                give back far_current
            end
            set far_next_raw to path.parent(far_current)
            if far_next_raw is nothing then
                give back ""
            end
            set far_next to to_text(far_next_raw)
            if far_next is far_current or far_next is "" then
                give back ""
            end
            set far_current to far_next
            set far_guard to far_guard + 1
        end
        give back ""
    end

    // Determine the canonical app root of the currently executing process from
    // its working directory, argv script path, or executable path. Lock-owner
    // identity is anchored to this same root/inode below so a separately
    // planted .../apps/vector_canvas tree cannot impersonate live writers.
    to vc_trusted_app_root()
        set vtar_cwd to vc_realpath_safe(".")
        if vtar_cwd is not "" then
            set vtar_from_cwd to vc_find_app_root_from(vtar_cwd)
            if vtar_from_cwd is not "" then
                give back vtar_from_cwd
            end
        end
        set vtar_cmd_raw to ""
        try
            set vtar_cmd_raw to files.read("/proc/self/cmdline")
        catch vtar_cmd_error
            set vtar_cmd_raw to ""
        end
        if vtar_cmd_raw is not "" then
            set vtar_args to vc_cmdline_args(vtar_cmd_raw)
            for each vtar_arg in vtar_args
                if is_text(vtar_arg) and vtar_arg is not "" and starts_with(vtar_arg, "-") is no then
                    set vtar_cand to vtar_arg
                    if starts_with(vtar_cand, "/") is no and vtar_cwd is not "" then
                        if vtar_cwd is "/" then
                            set vtar_cand to "/" + vtar_cand
                        else
                            set vtar_cand to vtar_cwd + "/" + vtar_cand
                        end
                    end
                    set vtar_from_arg to vc_find_app_root_from(vtar_cand)
                    if vtar_from_arg is not "" then
                        give back vtar_from_arg
                    end
                end
            end
        end
        set vtar_exe to ""
        try
            set vtar_exe to to_text(path.readlink("/proc/self/exe"))
        catch vtar_exe_error
            set vtar_exe to ""
        end
        if vtar_exe is not "" then
            set vtar_from_exe to vc_find_app_root_from(vtar_exe)
            if vtar_from_exe is not "" then
                give back vtar_from_exe
            end
        end
        give back ""
    end

    // Resolve a path to the canonical vector_canvas app directory only when it
    // belongs to the exact currently trusted app root/inode, not a fabricated
    // directory that merely shares the .../apps/vector_canvas suffix.
    to vc_real_app_root(value)
        if not is_text(value) or value is "" then
            give back ""
        end
        set vrar_root to vc_find_app_root_from(value)
        if vrar_root is "" then
            give back ""
        end
        set vrar_trusted to vc_trusted_app_root()
        if vrar_trusted is "" then
            give back ""
        end
        if vrar_root is not vrar_trusted then
            give back ""
        end
        set vrar_root_identity to vc_path_identity(vrar_root, yes)
        set vrar_trusted_identity to vc_path_identity(vrar_trusted, yes)
        if vrar_root_identity is "" or vrar_root_identity is not vrar_trusted_identity then
            give back ""
        end
        give back vrar_root
    end

    to vc_proc_is_vector_canvas_writer(pid, root)
        set vpw_pid to to_int_or(pid, 0)
        if vpw_pid <= 1 then
            give back no
        end
        set vpw_exe to ""
        try
            set vpw_exe to to_text(path.readlink(vc_proc_file(root, to_text(vpw_pid) + "/exe")))
        catch vpw_exe_error
            set vpw_exe to ""
        end
        if vpw_exe is "" then
            give back no
        end
        set vpw_exe_real to vc_realpath_safe(vpw_exe)
        if vpw_exe_real is "" then
            give back no
        end
        set vpw_exe_base to lowercase(vc_leaf_name(vpw_exe_real))
        set vpw_is_redblue to no
        if vpw_exe_base is "rb" or vpw_exe_base is "redblue" then
            set vpw_is_redblue to yes
        end
        // A process whose real executable lives inside a real vector_canvas
        // app tree is a direct app executable.
        if vc_real_app_root(vpw_exe_real) is not "" then
            give back yes
        end
        if vpw_is_redblue is no then
            give back no
        end
        set vpw_cmd_raw to ""
        try
            set vpw_cmd_raw to files.read(vc_proc_file(root, to_text(vpw_pid) + "/cmdline"))
        catch vpw_cmd_error
            give back no
        end
        set vpw_args to vc_cmdline_args(vpw_cmd_raw)
        if length(vpw_args) is 0 then
            give back no
        end
        set vpw_cwd to ""
        try
            set vpw_cwd to lowercase(to_text(path.readlink(vc_proc_file(root, to_text(vpw_pid) + "/cwd"))))
        catch vpw_cwd_error
            set vpw_cwd to ""
        end
        set vpw_cwd_real to ""
        if vpw_cwd is not "" then
            set vpw_cwd_real to vc_realpath_safe(vpw_cwd)
        end
        // Interpreter processes (rb/redblue test or script runs) must execute
        // an existing script path whose canonical realpath sits inside a real
        // vector_canvas app tree. Substring cwd or argv matches alone are never
        // accepted.
        for each vpw_arg in vpw_args
            set vpw_cand to ""
            if starts_with(vpw_arg, "/") is yes then
                set vpw_cand to to_text(path.normalize(vpw_arg))
            else if vpw_cwd_real is not "" then
                set vpw_cand to to_text(path.normalize(vpw_cwd_real + "/" + vpw_arg))
            end
            if vpw_cand is not "" then
                set vpw_cand_real to vc_realpath_safe(vpw_cand)
                if vpw_cand_real is not "" then
                    set vpw_cand_root to vc_real_app_root(vpw_cand_real)
                    if vpw_cand_root is not "" and starts_with(vpw_cand_real, vpw_cand_root + "/") is yes then
                        if vc_stat_is_regular(vc_path_lstat_safe(vpw_cand_real)) is yes then
                            give back yes
                        end
                    end
                end
            end
        end
        give back no
    end

    to vc_abs_lexical_path(value)
        if not is_text(value) or value is "" then
            give back ""
        end
        set valp_norm to to_text(path.normalize(value))
        if starts_with(valp_norm, "/") then
            give back valp_norm
        end
        set valp_cwd to vc_realpath_safe(".")
        if valp_cwd is "" then
            give back valp_norm
        end
        if valp_cwd is "/" then
            give back "/" + valp_norm
        end
        give back valp_cwd + "/" + valp_norm
    end


    to vc_proc_cmdline_matches_document(pid, root, document)
        if not is_text(document) or trim(document) is "" then
            give back no
        end
        set vpm_pid to to_int_or(pid, 0)
        if vpm_pid <= 1 then
            give back no
        end
        set vpm_cmd to ""
        try
            set vpm_cmd to to_text(files.read(vc_proc_file(root, to_text(vpm_pid) + "/cmdline")))
        catch vpm_read_error
            give back no
        end
        set vpm_args to vc_cmdline_args(vpm_cmd)
        if length(vpm_args) is 0 then
            give back no
        end
        set vpm_cwd to ""
        try
            set vpm_cwd to to_text(path.readlink(vc_proc_file(root, to_text(vpm_pid) + "/cwd")))
        catch vpm_cwd_error
            set vpm_cwd to ""
        end
        set vpm_cwd_abs to ""
        if vpm_cwd is not "" then
            set vpm_cwd_abs to vc_abs_lexical_path(vpm_cwd)
        end
        set vpm_variants to [document, vc_abs_lexical_path(document)]
        set vpm_real to vc_realpath_safe(document)
        if vpm_real is not "" then
            set vpm_variants to push(vpm_variants, vpm_real)
        end
        if vpm_cwd_abs is not "" and starts_with(document, "/") is no then
            set vpm_joined to to_text(path.normalize(vpm_cwd_abs + "/" + document))
            set vpm_variants to push(vpm_variants, vpm_joined)
            set vpm_joined_real to vc_realpath_safe(vpm_joined)
            if vpm_joined_real is not "" then
                set vpm_variants to push(vpm_variants, vpm_joined_real)
            end
        end
        for each vpm_arg in vpm_args
            set vpm_arg_variants to [vpm_arg]
            if starts_with(vpm_arg, "/") is yes then
                set vpm_arg_norm to to_text(path.normalize(vpm_arg))
                set vpm_arg_variants to push(vpm_arg_variants, vpm_arg_norm)
                set vpm_arg_real to vc_realpath_safe(vpm_arg_norm)
                if vpm_arg_real is not "" then
                    set vpm_arg_variants to push(vpm_arg_variants, vpm_arg_real)
                end
            else if vpm_cwd_abs is not "" then
                set vpm_arg_joined to to_text(path.normalize(vpm_cwd_abs + "/" + vpm_arg))
                set vpm_arg_variants to push(vpm_arg_variants, vpm_arg_joined)
                set vpm_arg_real to vc_realpath_safe(vpm_arg_joined)
                if vpm_arg_real is not "" then
                    set vpm_arg_variants to push(vpm_arg_variants, vpm_arg_real)
                end
            end
            for each vpm_arg_variant in vpm_arg_variants
                for each vpm_variant in vpm_variants
                    if is_text(vpm_variant) and vpm_variant is not "" and vpm_arg_variant is vpm_variant then
                        give back yes
                    end
                end
            end
        end
        give back no
    end

    to vc_proc_is_vector_canvas_writer_for(pid, root, document)
        if vc_proc_is_vector_canvas_writer(pid, root) is no then
            give back no
        end
        if not is_text(document) or trim(document) is "" then
            give back no
        end
        if vc_proc_cmdline_matches_document(pid, root, document) is yes then
            give back yes
        end
        give back no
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
        if owner.pid <= 0 or floor(owner.pid) is not owner.pid or owner.pid > 2147483647 then
            give back no
        end
        // PID 1 is init and can never be a live vector_canvas writer; forged
        // locks naming init would otherwise block forever. Legacy PID-0
        // payloads are rejected as forged rather than pinned by wall-clock.
        if owner.pid is 1 then
            give back no
        end
        if not is_text(owner.session) or trim(owner.session) is "" then
            give back no
        end
        if length(owner.session) > MAX_LOCK_SESSION_CHARS then
            give back no
        end
        if regex.is_match(owner.session, "^[A-Za-z0-9._:-]+$") is no then
            give back no
        end
        if not is_finite_number(owner.epoch) then
            give back no
        end
        if owner.epoch <= 0 then
            give back no
        end
        if floor(owner.epoch) is not owner.epoch then
            give back no
        end
        // A live PID alone is not proof of ownership: locked files naming a
        // long-lived daemon must also carry that process's start token,
        // otherwise they could never be reclaimed safely.
        if not is_text(owner.proc_start) then
            give back no
        end
        if trim(owner.proc_start) is "" then
            give back no
        end
        if length(owner.proc_start) > MAX_LOCK_FIELD_CHARS then
            give back no
        end
        if is_integer_text(owner.proc_start) is no then
            give back no
        end
        if owner.document is not nothing then
            if not is_text(owner.document) then
                give back no
            end
            if length(owner.document) > 4096 then
                give back no
            end
        end
        // Reject all legacy payloads: every accepted owner must carry the
        // RFC 4122 version-4 nonce generated by vc_secure_token.
        if vc_secure_token_valid(owner.nonce) is no then
            give back no
        end
        give back yes
    end

    to vc_lock_document_path(value)
        if not is_text(value) then
            give back ""
        end
        set vldp_clean to to_text(path.normalize(value))
        if text.ends_with(vldp_clean, LOCK_SUFFIX) and length(vldp_clean) > length(LOCK_SUFFIX) then
            give back text.slice(vldp_clean, 0, length(vldp_clean) - length(LOCK_SUFFIX))
        end
        give back vldp_clean
    end

    to vc_same_document_path(left, right)
        if not is_text(left) or not is_text(right) or left is "" or right is "" then
            give back no
        end
        if vc_abs_lexical_path(left) is vc_abs_lexical_path(right) then
            give back yes
        end
        set vsdp_lreal to vc_realpath_safe(left)
        set vsdp_rreal to vc_realpath_safe(right)
        if vsdp_lreal is not "" and vsdp_rreal is not "" and vsdp_lreal is vsdp_rreal then
            give back yes
        end
        give back no
    end

    to vc_make_lock_payload(pid, session, document)
        set lp_now to time.now().seconds
        set lp_nonce to vc_secure_token()
        if vc_secure_token_valid(lp_nonce) is no then
            // Fail closed: never emit a predictable placeholder nonce.
            give back nothing
        end
        give back {pid: pid, session: session, epoch: lp_now, started_at: time.format(lp_now, "%Y-%m-%d %H:%M:%S"), app: APP_NAME, version: APP_VERSION, proc_start: vc_proc_start_token(pid, "/proc"), nonce: lp_nonce, document: to_text(document)}
    end

    to lock_payload(pid, session)
        give back vc_make_lock_payload(pid, session, "")
    end

    to vc_parse_lock_text(raw)
        if not is_text(raw) then
            give back {ok: no, owner: nothing, message: "lock payload is not text"}
        end
        if vc_text_exceeds_byte_limit(raw, MAX_LOCK_BYTES) is yes then
            give back {ok: no, owner: nothing, message: "lock payload is too large"}
        end
        set plt_text to raw
        set plt_owner to nothing
        try
            set plt_owner to json.parse(trim(plt_text))
        catch plt_error
            give back {ok: no, owner: nothing, message: "lock is not valid JSON"}
        end
        if not is_record(plt_owner) then
            give back {ok: no, owner: nothing, message: "lock payload is not an object"}
        end
        if vc_lock_owner_valid(plt_owner) is no then
            set plt_message to "lock payload is malformed or forged"
            if is_text(plt_owner.session) then
                set plt_message to plt_message + " (session " + vc_cli_diagnostic(plt_owner.session) + ")"
            end
            give back {ok: no, owner: nothing, message: plt_message}
        end
        give back {ok: yes, owner: plt_owner, message: ""}
    end

    to read_lock(path)
        set rl_stat to vc_path_lstat_safe(path)
        if vc_stat_is_regular(rl_stat) is yes then
            if is_number(rl_stat.size) and rl_stat.size > MAX_LOCK_BYTES then
                give back {ok: no, owner: nothing, message: "lock file exceeds " + to_text(MAX_LOCK_BYTES) + " bytes"}
            end
        end
        set rl_read to vc_read_text_status(path)
        if rl_read.ok is no then
            give back {ok: no, owner: nothing, message: rl_read.message}
        end
        give back vc_parse_lock_text(rl_read.text)
    end

    to read_lock_anchored(anchored)
        set rla_stat to vc_path_lstat_safe(anchored)
        if vc_stat_is_regular(rla_stat) is yes then
            if is_number(rla_stat.size) and rla_stat.size > MAX_LOCK_BYTES then
                give back {ok: no, owner: nothing, message: "lock file exceeds " + to_text(MAX_LOCK_BYTES) + " bytes"}
            end
        end
        set rla_read to vc_read_anchored_regular(anchored)
        if rla_read.ok is no then
            give back {ok: no, owner: nothing, message: rla_read.message}
        end
        give back vc_parse_lock_text(rla_read.text)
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

    to vc_lock_owner_stale_for(owner, root, document)
        if vc_lock_owner_valid(owner) is no then
            give back yes
        end
        set los_pid to to_int_or(owner.pid, 0)
        if los_pid > 0 then
            // A recorded live owner keeps its lock only when its process start
            // token proves the PID was not recycled, its executable/cmdline is
            // actually a vector_canvas writer, and it is still alive.
            set los_start_now to vc_proc_start_token(los_pid, root)
            if los_start_now is "" or los_start_now is not to_text(owner.proc_start) then
                give back yes
            end
            if pid_alive(los_pid, root) is yes then
                if vc_proc_is_vector_canvas_writer(los_pid, root) is yes then
                    set los_live_ok to yes
                    if is_text(document) and trim(document) is not "" then
                        if owner.document is not nothing then
                            if not is_text(owner.document) then
                                set los_live_ok to no
                            else if trim(owner.document) is not "" and vc_same_document_path(owner.document, document) is no then
                                set los_live_ok to no
                            end
                        end
                        if los_live_ok is yes and los_pid is not current_pid() then
                            if vc_proc_cmdline_matches_document(los_pid, root, document) is no then
                                set los_live_ok to no
                            end
                        end
                    end
                    if los_live_ok is yes then
                        give back no
                    end
                end
            end
            give back yes
        end
        if lock_epoch_recent(owner.epoch, time.now().seconds) is yes then
            give back no
        end
        give back yes
    end

    to vc_lock_owner_stale(owner, root)
        give back vc_lock_owner_stale_for(owner, root, "")
    end

    to lock_stale(path, root)
        set ls_current to read_lock(path)
        if ls_current.ok is no then
            give back yes
        end
        give back vc_lock_owner_stale_for(ls_current.owner, root, vc_lock_document_path(path))
    end

    // Reserve a fresh sibling name inside an already pinned directory using
    // O_EXCL so a reclaimer/releaser never renames over another file.
    to vc_reserve_anchored_sibling(anchored_base, suffix)
        if not is_text(anchored_base) or anchored_base is "" then
            give back {ok: no, path: "", token: ""}
        end
        set rasb_candidate to unique_temp_path(anchored_base, suffix)
        if rasb_candidate is nothing then
            give back {ok: no, path: "", token: ""}
        end
        set rasb_anchored to vc_parent_of(anchored_base) + "/" + vc_leaf_name(rasb_candidate)
        set rasb_secret to vc_secure_token()
        if vc_secure_token_valid(rasb_secret) is no then
            give back {ok: no, path: "", token: ""}
        end
        set rasb_token to "vc-reserved:" + to_text(current_pid()) + ":" + rasb_secret
        set rasb_created to no
        if vc_path_lstat_safe(rasb_anchored) is nothing then
            try
                if files.create_exclusive(rasb_anchored, rasb_token) is yes then
                    set rasb_created to yes
                end
            catch rasb_create_error
                set rasb_created to no
            end
        end
        if rasb_created is no then
            give back {ok: no, path: "", token: ""}
        end
        set rasb_verified to no
        if vc_verify_anchored_text(rasb_anchored, rasb_token) is yes then
            set rasb_verified to yes
        end
        if rasb_verified is no then
            vc_remove_owned_anchored_text(rasb_anchored, rasb_token)
            give back {ok: no, path: "", token: ""}
        end
        give back {ok: yes, path: rasb_anchored, token: rasb_token}
    end

    to vc_drop_reserved(anchored, token)
        if not is_text(anchored) or anchored is "" or not is_text(token) or token is "" then
            give back no
        end
        set vdr_stat to vc_path_lstat_safe(anchored)
        if vc_stat_is_regular(vdr_stat) is no then
            give back no
        end
        set vdr_real to vc_realpath_safe(anchored)
        if vdr_real is "" then
            give back no
        end
        set vdr_pin to vc_pin_file_fd(anchored, vdr_real)
        if vdr_pin.ok is no then
            give back no
        end
        set vdr_matches to no
        if is_number(vdr_stat.size) and vdr_stat.size >= 0 and vdr_stat.size <= MAX_FILE_BYTES then
            set vdr_bounded to vc_read_pinned_file_status_checked(vdr_pin.fd_path, vdr_real, vdr_stat.size, vdr_pin.identity)
            if vdr_bounded.ok is yes and vdr_bounded.text is token then
                set vdr_matches to yes
            end
        end
        set vdr_removed to no
        if vdr_matches is yes then
            if vc_remove_anchored_inner_mode(anchored, vdr_pin.fd_path, no) is yes then
                set vdr_removed to yes
            end
        end
        vc_close_handle_quiet(vdr_pin.handle)
        give back vdr_removed
    end

    // Move a stale/corrupt lock aside with an atomic rename before deleting
    // it, so two reclaimers cannot unlink each other's fresh lock. Every
    // operation after the rename uses the pinned parent descriptor path.
    to vc_reclaim_stale_lock_anchored(anchor, leaf, root)
        if not is_record(anchor) then
            give back no
        end
        if anchor.ok is not yes then
            give back no
        end
        if not is_text(anchor.fd_path) or anchor.fd_path is "" then
            give back no
        end
        if not is_text(leaf) or leaf is "" then
            give back no
        end
        set rsl_lock_anchored to anchor.fd_path + "/" + leaf
        set rsl_before_stat to vc_path_lstat_safe(rsl_lock_anchored)
        if vc_stat_is_regular(rsl_before_stat) is no then
            give back no
        end
        set rsl_tomb_anchored to vc_unique_anchored_sibling(rsl_lock_anchored, ".stale")
        if rsl_tomb_anchored is "" then
            give back no
        end
        try
            files.rename(rsl_lock_anchored, rsl_tomb_anchored)
        catch rsl_rename_error
            // Never delete a path we did not move; a concurrent owner may
            // have won the absent-name race.
            give back no
        end
        if vc_stat_is_regular(vc_path_lstat_safe(rsl_tomb_anchored)) is no then
            if vc_path_lstat_safe(rsl_lock_anchored) is nothing then
                vc_restore_no_replace(rsl_tomb_anchored, rsl_lock_anchored)
            end
            give back no
        end
        set rsl_detached to read_lock_anchored(rsl_tomb_anchored)
        set rsl_owner_live to no
        set rsl_doc_base to anchor.fd_path
        if is_text(anchor.dir) and anchor.dir is not "" then
            set rsl_doc_base to anchor.dir
        end
        set rsl_document to vc_lock_document_path(rsl_doc_base + "/" + leaf)
        if rsl_detached.ok is yes then
            if vc_lock_owner_stale_for(rsl_detached.owner, root, rsl_document) is no then
                set rsl_owner_live to yes
            end
        end
        if rsl_owner_live is yes then
            // A concurrent acquirer replaced the lock just before our rename;
            // restore the live payload without overwrite so a fresh lock is
            // never clobbered. If the original path was taken, keep the
            // detached live payload intact rather than deleting it.
            if vc_path_lstat_safe(rsl_lock_anchored) is nothing then
                vc_restore_no_replace(rsl_tomb_anchored, rsl_lock_anchored)
            end
            give back no
        end
        if vc_remove_anchored_regular(rsl_tomb_anchored) is no then
            give back no
        end
        give back yes
    end

    to vc_reclaim_stale_lock(lock_path, root)
        if vc_is_blank_text(lock_path) or vc_path_has_unsafe_ancestor(lock_path) is yes then
            give back no
        end
        set rsw_parent to vc_real_parent_safe(lock_path)
        set rsw_leaf to vc_leaf_name(lock_path)
        if rsw_parent is "" or rsw_leaf is "" then
            give back no
        end
        set rsw_anchor to vc_pin_dir_fd(rsw_parent)
        if rsw_anchor.ok is no then
            give back no
        end
        set rsw_result to vc_reclaim_stale_lock_anchored(rsw_anchor, rsw_leaf, root)
        vc_close_handle_quiet(rsw_anchor.handle)
        give back rsw_result
    end

    to acquire_lock(path, pid, session, root)
        if vc_is_blank_text(path) then
            give back {ok: no, acquired: no, stale: no, owner: nothing, message: "no lock path given"}
        end
        if vc_path_has_unsafe_ancestor(path) is yes then
            give back {ok: no, acquired: no, stale: no, owner: nothing, message: "cannot use lock path through a symlinked ancestor: " + vc_cli_diagnostic(path)}
        end
        set al_parent to vc_real_parent_safe(path)
        set al_leaf to vc_leaf_name(path)
        if al_parent is "" or al_leaf is "" then
            give back {ok: no, acquired: no, stale: no, owner: nothing, message: "cannot resolve lock parent: " + vc_cli_diagnostic(path)}
        end
        set al_anchor to vc_pin_dir_fd(al_parent)
        if al_anchor.ok is no then
            give back {ok: no, acquired: no, stale: no, owner: nothing, message: "cannot pin lock parent directory: " + vc_cli_diagnostic(path)}
        end
        set al_anchored to al_anchor.fd_path + "/" + al_leaf
        set al_stale to no
        set al_done to no
        set al_result to nothing
        set al_attempt to 0
        set al_document to vc_lock_document_path(path)
        set al_payload to nothing
        set al_payload_text to ""
        while al_attempt < 4 and al_done is no
            set al_attempt to al_attempt + 1
            set al_should_create to yes
            set al_existing_stat to vc_path_lstat_safe(al_anchored)
            if al_existing_stat is not nothing then
                if vc_stat_is_regular(al_existing_stat) is no then
                    set al_result to {ok: no, acquired: no, stale: no, owner: nothing, message: "lock path is not a regular file: " + vc_cli_diagnostic(path)}
                    set al_done to yes
                    set al_should_create to no
                else
                    set al_current to read_lock_anchored(al_anchored)
                    if al_current.ok is yes then
                        set al_owner_pid to to_int_or(al_current.owner.pid, 0)
                        if al_owner_pid > 0 then
                            if al_owner_pid is pid then
                                if to_text(al_current.owner.session) is to_text(session) then
                                    set al_result to {ok: yes, acquired: yes, stale: no, owner: al_current.owner, message: ""}
                                    set al_done to yes
                                    set al_should_create to no
                                else if vc_lock_owner_stale_for(al_current.owner, root, al_document) is yes then
                                    set al_stale to yes
                                else
                                    set al_result to {ok: no, acquired: no, stale: no, owner: al_current.owner, message: "another vector_canvas command is already using " + vc_cli_diagnostic(path) + " (pid " + to_text(al_owner_pid) + ")"}
                                    set al_done to yes
                                    set al_should_create to no
                                end
                            else if vc_lock_owner_stale_for(al_current.owner, root, al_document) is no then
                                set al_result to {ok: no, acquired: no, stale: no, owner: al_current.owner, message: "another vector_canvas command is already using " + vc_cli_diagnostic(path) + " (pid " + to_text(al_owner_pid) + ")"}
                                set al_done to yes
                                set al_should_create to no
                            else
                                set al_stale to yes
                            end
                        else
                            if vc_lock_owner_stale_for(al_current.owner, root, al_document) is no then
                                set al_result to {ok: no, acquired: no, stale: no, owner: al_current.owner, message: "diagram lock " + vc_cli_diagnostic(path) + " is held by an unknown process"}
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
                    if vc_path_has_unsafe_ancestor(path) is yes or vc_real_parent_safe(path) is not al_parent or vc_realpath_safe(al_anchor.fd_path) is not al_parent then
                        set al_result to {ok: no, acquired: no, stale: al_stale, owner: nothing, message: "cannot use lock path through a swapped or symlinked ancestor: " + vc_cli_diagnostic(path)}
                        set al_done to yes
                        set al_should_create to no
                    else
                        vc_reclaim_stale_lock_anchored(al_anchor, al_leaf, root)
                        if vc_path_lstat_safe(al_anchored) is not nothing then
                            set al_result to {ok: no, acquired: no, stale: al_stale, owner: nothing, message: "cannot reclaim stale lock " + vc_cli_diagnostic(path)}
                            set al_done to yes
                            set al_should_create to no
                        end
                    end
                end
            end
            if al_should_create is yes and (vc_path_has_unsafe_ancestor(path) is yes or vc_real_parent_safe(path) is not al_parent or vc_realpath_safe(al_anchor.fd_path) is not al_parent) then
                set al_result to {ok: no, acquired: no, stale: al_stale, owner: nothing, message: "cannot use lock path through a swapped or symlinked ancestor: " + vc_cli_diagnostic(path)}
                set al_done to yes
                set al_should_create to no
            end
            if al_should_create is yes and al_payload is nothing then
                set al_payload to vc_make_lock_payload(pid, session, al_document)
                if al_payload is nothing or vc_lock_owner_valid(al_payload) is no then
                    set al_result to {ok: no, acquired: no, stale: al_stale, owner: nothing, message: "cannot generate a valid lock payload for " + vc_cli_diagnostic(path)}
                    set al_done to yes
                    set al_should_create to no
                else
                    set al_payload_text to json.stringify(al_payload) + "\n"
                end
            end
            if al_should_create is yes then
                set al_created to no
                set al_create_message to ""
                try
                    if files.create_exclusive(al_anchored, al_payload_text) is yes then
                        set al_created to yes
                    end
                catch error of Error problem
                    set al_create_message to vc_cli_diagnostic(problem.message)
                end
                if al_created is yes then
                    set al_verify_stat to vc_path_lstat_safe(al_anchored)
                    if vc_stat_is_regular(al_verify_stat) is no then
                        set al_result to {ok: no, acquired: no, stale: al_stale, owner: al_payload, message: "lock " + vc_cli_diagnostic(path) + " is not a regular file after creation"}
                        set al_done to yes
                    else
                        set al_verify to read_lock_anchored(al_anchored)
                        if al_verify.ok is no then
                            set al_result to {ok: no, acquired: no, stale: al_stale, owner: al_payload, message: "lock " + vc_cli_diagnostic(path) + " could not be verified after writing"}
                            set al_done to yes
                        else if to_text(al_verify.owner.session) is not to_text(session) or to_int_or(al_verify.owner.pid, 0) is not pid then
                            set al_result to {ok: no, acquired: no, stale: al_stale, owner: al_verify.owner, message: "lock " + vc_cli_diagnostic(path) + " was taken by another process while acquiring it"}
                            set al_done to yes
                        else if is_text(al_payload.nonce) and to_text(al_verify.owner.nonce) is not to_text(al_payload.nonce) then
                            set al_result to {ok: no, acquired: no, stale: al_stale, owner: al_verify.owner, message: "lock " + vc_cli_diagnostic(path) + " was replaced while acquiring it"}
                            set al_done to yes
                        else if vc_real_parent_safe(path) is not al_parent or vc_realpath_safe(al_anchor.fd_path) is not al_parent then
                            set al_recheck_lock to read_lock_anchored(al_anchored)
                            if al_recheck_lock.ok is yes then
                                set al_check_owner to al_recheck_lock.owner
                                if to_text(al_check_owner.session) is to_text(session) and to_int_or(al_check_owner.pid, 0) is pid then
                                    vc_remove_anchored_regular(al_anchored)
                                end
                            end
                            set al_result to {ok: no, acquired: no, stale: al_stale, owner: nothing, message: "lock parent directory changed during acquire: " + vc_cli_diagnostic(path)}
                            set al_done to yes
                        else
                            set al_result to {ok: yes, acquired: yes, stale: al_stale, owner: al_payload, message: ""}
                            set al_done to yes
                        end
                    end
                else
                    if al_attempt >= 4 then
                        set al_reason to "another vector_canvas command is already using " + vc_cli_diagnostic(path)
                        if al_create_message is not "" then
                            set al_reason to al_create_message
                        end
                        set al_result to {ok: no, acquired: no, stale: al_stale, owner: nothing, message: al_reason}
                        set al_done to yes
                    end
                end
            end
        end
        vc_close_handle_quiet(al_anchor.handle)
        if al_result is nothing then
            give back {ok: no, acquired: no, stale: al_stale, owner: nothing, message: "cannot acquire lock " + vc_cli_diagnostic(path)}
        end
        give back al_result
    end

    to release_lock(path, pid, session)
        if vc_is_blank_text(path) then
            give back {ok: no, message: "no lock path given"}
        end
        if vc_path_has_unsafe_ancestor(path) is yes then
            give back {ok: no, message: "refusing to remove lock through a symlinked ancestor: " + vc_cli_diagnostic(path)}
        end
        set rel_parent to vc_real_parent_safe(path)
        set rel_leaf to vc_leaf_name(path)
        if rel_parent is "" or rel_leaf is "" then
            give back {ok: no, message: "cannot resolve lock parent: " + vc_cli_diagnostic(path)}
        end
        set rel_anchor to vc_pin_dir_fd(rel_parent)
        if rel_anchor.ok is no then
            give back {ok: no, message: "cannot pin lock parent directory: " + vc_cli_diagnostic(path)}
        end
        set rel_anchored to rel_anchor.fd_path + "/" + rel_leaf
        set rel_stat to vc_path_lstat_safe(rel_anchored)
        if rel_stat is nothing then
            vc_close_handle_quiet(rel_anchor.handle)
            give back {ok: yes, message: ""}
        end
        if vc_stat_is_regular(rel_stat) is no then
            vc_close_handle_quiet(rel_anchor.handle)
            give back {ok: no, message: "refusing to remove non-regular lock " + vc_cli_diagnostic(path)}
        end
        set rel_current to read_lock_anchored(rel_anchored)
        if rel_current.ok is yes then
            set rel_owner_pid to to_int_or(rel_current.owner.pid, 0)
            if rel_owner_pid > 0 and rel_owner_pid is not pid then
                vc_close_handle_quiet(rel_anchor.handle)
                give back {ok: no, message: "lock is owned by pid " + to_text(rel_owner_pid)}
            end
            if session is not nothing then
                if to_text(rel_current.owner.session) is not to_text(session) then
                    vc_close_handle_quiet(rel_anchor.handle)
                    give back {ok: no, message: "lock is owned by another session (pid " + to_text(rel_owner_pid) + ")"}
                end
            end
        else if session is not nothing then
            vc_close_handle_quiet(rel_anchor.handle)
            give back {ok: no, message: "cannot verify lock owner before release: " + rel_current.message}
        end
        set rel_recheck_stat to vc_path_lstat_safe(rel_anchored)
        if rel_recheck_stat is nothing then
            vc_close_handle_quiet(rel_anchor.handle)
            give back {ok: yes, message: ""}
        end
        if vc_stat_is_regular(rel_recheck_stat) is no then
            vc_close_handle_quiet(rel_anchor.handle)
            give back {ok: no, message: "refusing to remove non-regular lock " + vc_cli_diagnostic(path)}
        end
        if rel_current.ok is yes then
            set rel_verify to read_lock_anchored(rel_anchored)
            if rel_verify.ok is no then
                vc_close_handle_quiet(rel_anchor.handle)
                give back {ok: no, message: "cannot verify lock owner before release: " + rel_verify.message}
            end
            set rel_verify_pid to to_int_or(rel_verify.owner.pid, 0)
            if to_text(rel_verify.owner.session) is not to_text(rel_current.owner.session) or rel_verify_pid is not to_int_or(rel_current.owner.pid, 0) then
                vc_close_handle_quiet(rel_anchor.handle)
                give back {ok: no, message: "lock owner changed before release"}
            end
        end
        set rel_expected_raw_ok to no
        set rel_expected_raw to ""
        if rel_current.ok is no then
            set rel_expected_read to vc_read_anchored_regular(rel_anchored)
            if rel_expected_read.ok is yes then
                set rel_expected_raw to rel_expected_read.text
                set rel_expected_raw_ok to yes
            end
        end
        set rel_detach_anchored to vc_unique_anchored_sibling(rel_anchored, ".release")
        if rel_detach_anchored is "" then
            vc_close_handle_quiet(rel_anchor.handle)
            give back {ok: no, message: "cannot allocate a lock release path for " + vc_cli_diagnostic(path)}
        end
        try
            files.rename(rel_anchored, rel_detach_anchored)
        catch error of Error problem
            vc_close_handle_quiet(rel_anchor.handle)
            if vc_path_lstat_safe(rel_anchored) is nothing then
                give back {ok: yes, message: ""}
            end
            give back {ok: no, message: "cannot remove lock " + vc_cli_diagnostic(path) + ": " + vc_cli_diagnostic(problem.message)}
        end
        set rel_detach_stat to vc_path_lstat_safe(rel_detach_anchored)
        if vc_stat_is_regular(rel_detach_stat) is no then
            if vc_path_lstat_safe(rel_anchored) is nothing then
                vc_restore_no_replace(rel_detach_anchored, rel_anchored)
            end
            vc_close_handle_quiet(rel_anchor.handle)
            give back {ok: no, message: "refusing to remove non-regular lock " + vc_cli_diagnostic(path)}
        end
        set rel_detached to read_lock_anchored(rel_detach_anchored)
        set rel_matches to no
        if rel_current.ok is yes then
            if rel_detached.ok is yes and to_text(rel_detached.owner.session) is to_text(rel_current.owner.session) and to_int_or(rel_detached.owner.pid, 0) is to_int_or(rel_current.owner.pid, 0) and to_text(rel_detached.owner.epoch) is to_text(rel_current.owner.epoch) then
                set rel_matches to yes
                set rel_cur_nonce to ""
                if is_text(rel_current.owner.nonce) then
                    set rel_cur_nonce to rel_current.owner.nonce
                end
                set rel_det_nonce to ""
                if is_text(rel_detached.owner.nonce) then
                    set rel_det_nonce to rel_detached.owner.nonce
                end
                if rel_cur_nonce is not rel_det_nonce then
                    set rel_matches to no
                end
                set rel_cur_start to ""
                if is_text(rel_current.owner.proc_start) then
                    set rel_cur_start to rel_current.owner.proc_start
                end
                set rel_det_start to ""
                if is_text(rel_detached.owner.proc_start) then
                    set rel_det_start to rel_detached.owner.proc_start
                end
                if rel_cur_start is not rel_det_start then
                    set rel_matches to no
                end
            end
        else
            // Corrupt lock with no session filter was already allowed to
            // release, but only when the exact bytes we detached are still the
            // same corrupt payload (not a fresh valid lock created in the gap).
            if rel_expected_raw_ok is yes and rel_detached.ok is no then
                set rel_detached_raw_read to vc_read_anchored_regular(rel_detach_anchored)
                if rel_detached_raw_read.ok is yes and rel_detached_raw_read.text is rel_expected_raw then
                    set rel_matches to yes
                end
            end
        end
        if rel_matches is yes then
            vc_remove_anchored_regular(rel_detach_anchored)
            vc_close_handle_quiet(rel_anchor.handle)
            give back {ok: yes, message: ""}
        end
        set rel_raw to ""
        set rel_raw_read to vc_read_anchored_regular(rel_detach_anchored)
        if rel_raw_read.ok is yes then
            set rel_raw to rel_raw_read.text
        end
        if vc_path_lstat_safe(rel_anchored) is nothing then
            vc_restore_no_replace(rel_detach_anchored, rel_anchored)
        end
        // If the path was taken by another fresh owner, vc_restore_no_replace
        // leaves the detached payload untouched instead of clobbering it.
        vc_close_handle_quiet(rel_anchor.handle)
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
            "  new=init, mv=move, rm/del/delete=remove, ls=list, cat/show=render,",
            "  check=validate, export=svg, relabel/set-label=rename, order/toposort=topo,",
            "  node-id/reid=rename-id, relabel-edge/edge-label=label-edge,",
            "  savepoint=snapshot, cleanup/prune-temp=gc, history/snapshot-list/snap-list=snapshots,",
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
        set f53_doc to vc_dedupe_nodes(f53_doc)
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
                give back error_result("Unknown node: " + warning_token(f54_arguments[2]))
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
                give back error_result("Unknown node: " + warning_token(f54_arguments[2]))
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
                give back error_result("Unknown node: " + warning_token(f54_arguments[2]))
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
                give back error_result("Unknown node: " + warning_token(f54_arguments[2]))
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
                give back error_result("Unknown node: " + warning_token(f54_arguments[2]))
            end
            if find_node(f54_loaded.doc, f54_arguments[3]) is nothing then
                give back error_result("Unknown node: " + warning_token(f54_arguments[3]))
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
                give back error_result("Unknown edge: " + warning_token(f54_arguments[2]))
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
                give back error_result("Unknown node: " + warning_token(f54_arguments[2]))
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
                set f54_unreadable to "Lock " + vc_cli_diagnostic(f54_lock_path) + " is unreadable and reclaimable"
                if to_text(f54_status.message) is not "" then
                    set f54_unreadable to f54_unreadable + ": " + vc_cli_diagnostic(f54_status.message)
                end
                give back ok_result(f54_unreadable)
            end
            set f54_label to "Lock " + vc_cli_diagnostic(f54_lock_path) + " held by pid " + to_text(f54_status.owner.pid) + " session " + vc_cli_diagnostic(f54_status.owner.session)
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
        set ru_result to nothing
        try
            set ru_result to run_unlocked_inner(f54_arguments)
        catch error of Error ru_problem
            set ru_result to error_result("Unexpected failure: " + to_text(ru_problem.message))
        end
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
        if rv_command is "svg" and length(rv_args) < 3 then
            give back run_unlocked(rv_args)
        end
        set rv_mutating to no
        if rv_command is in ["init", "add", "move", "resize", "rename", "rename-id", "remove", "connect", "disconnect", "label-edge", "clear", "copy", "title", "duplicate", "backup", "recover", "restore", "snapshot", "restore-snapshot", "gc", "svg"] then
            set rv_mutating to yes
        end
        if rv_mutating is no or length(rv_args) < 2 then
            give back run_unlocked(rv_args)
        end
        set rv_path to to_text(rv_args[1])
        set rv_lock_target to rv_path
        if rv_command is "svg" and length(rv_args) > 2 then
            set rv_lock_target to to_text(rv_args[2])
        end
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
        set rv_result to {ok: no, output: "", error: "", warnings: []}
        set rv_release_warning to ""
        try
            try
                set rv_probe_failed to no
                if rv_probe_source is yes and files.exists(rv_path) is yes then
                    set rv_probe to load_document(rv_path)
                    if rv_probe.ok is yes then
                        set rv_probe_read to vc_read_text_status(rv_path)
                        if rv_probe_read.ok is yes and vc_report_is_valid(parse_report(rv_probe_read.text)) is no then
                            set rv_probe to {ok: no, kind: "parse", doc: new_document("Untitled"), error: "Cannot read diagram: no valid title, node, or edge lines", warnings: rv_probe.warnings}
                        end
                    end
                    if rv_probe.ok is no and rv_probe.kind is "parse" then
                        set rv_recovery to load_or_recover_document(rv_path)
                        if rv_recovery.ok is no then
                            set rv_result to error_result(rv_recovery.message)
                            set rv_probe_failed to yes
                        else
                            set rv_advisory to "Recovered from a corrupt diagram."
                            if rv_recovery.quarantine is not "" then
                                set rv_advisory to rv_advisory + " Backup saved to " + rv_recovery.quarantine + "."
                            end
                            if rv_recovery.source is "backup" then
                                set rv_advisory to rv_advisory + " Restored from " + rv_recovery.backup + "."
                            end
                            set rv_warnings to push(rv_warnings, rv_advisory)
                        end
                    end
                    if rv_probe_failed is no and rv_probe.ok is yes then
                        set rv_warnings to chain(rv_warnings, rv_probe.warnings)
                    end
                end
                if rv_probe_failed is no then
                    set rv_result to run_unlocked(rv_args)
                end
            catch error of Error rv_problem
                set rv_result to error_result("Unexpected failure: " + to_text(rv_problem.message))
            end
        finally
            try
                set rv_released to release_lock(rv_lock_path, rv_pid, rv_session)
                if rv_released.ok is no then
                    set rv_release_warning to rv_released.message
                end
            catch rv_release_error of Error rv_release_problem
                set rv_release_warning to "Unexpected failure releasing lock: " + to_text(rv_release_problem.message)
            end
        end
        if rv_release_warning is not "" then
            set rv_warnings to push(rv_warnings, rv_release_warning)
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
